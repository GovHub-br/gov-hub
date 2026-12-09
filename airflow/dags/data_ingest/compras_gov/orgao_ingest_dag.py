import logging
import time
from datetime import datetime, timedelta
from typing import Any
from zoneinfo import ZoneInfo

from airflow.sdk import dag, get_current_context, task

from batching import page_starts
from cliente_compras_gov import ClienteComprasGov
from landing_zone import asset_raw, write_raw

SISTEMA = "compras_gov"
PAGE_SIZE = 500
BLOCK_SIZE = 15

ENDPOINT = "/modulo-uasg/2_consultarOrgao"
# Ativos e inativos: UASG e ARP citam órgãos inativos (ex. 38768), que sem isso
# ficariam sem par na slv_orgao. A API exige `statusOrgao` (sem ele, 404), então
# são duas consultas. O status atual de cada código é o do registro mais recente
# por dt_ingest, como no item_servico.
STATUS = {"ativos": {"statusOrgao": "true"}, "inativos": {"statusOrgao": "false"}}
ENTIDADE = "orgao"
PK = ["codigoorgao"]

default_args = {
    "owner": "mgi",
    "queue": "mgi",
    "retries": 3,
    "retry_delay": timedelta(minutes=5),
}


@dag(
    dag_id="orgao_ingest_dag",
    schedule="0 1 * * *",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    default_args=default_args,
    description="Ingere órgãos, ativos e inativos, da API do Compras.gov.br para a zona raw.",
    tags=["sistema:compras_gov", "camada:raw", "dominio:organizacional"],
)
def orgao_dag() -> None:
    @task
    def get_page_starts(filtro: dict) -> list[int]:
        api = ClienteComprasGov()
        _, resp = api.request(
            "GET", ENDPOINT, params={**filtro, "pagina": 1, "tamanhoPagina": PAGE_SIZE}
        )
        total = resp.get("totalPaginas", 1) if isinstance(resp, dict) else 1
        logging.info("[%s] %s: total de páginas: %s", ENDPOINT, filtro, total)
        return page_starts(total, BLOCK_SIZE)

    @task(max_active_tis_per_dag=1)
    def fetch_block(pagina_inicio: int, filtro: dict) -> dict:
        api = ClienteComprasGov()
        total_registros = 0
        # None distingue resposta sem total de uma consulta válida vazia.
        api_total = None
        for pagina in range(pagina_inicio, pagina_inicio + BLOCK_SIZE):
            time.sleep(3)
            _, resp = api.request(
                "GET",
                ENDPOINT,
                params={**filtro, "pagina": pagina, "tamanhoPagina": PAGE_SIZE},
            )
            if not isinstance(resp, dict):
                api_total = None
                break
            api_total = resp.get("totalRegistros")
            if api_total is None:
                break
            data = [r for r in resp.get("resultado", []) if r is not None]
            if not data:
                break
            write_raw(
                SISTEMA,
                ENTIDADE,
                data,
                primary_key=PK,
            )
            total_registros += len(data)
            if resp.get("paginasRestantes", 0) == 0:
                break
        if api_total is None:
            raise RuntimeError(
                f"[{ENDPOINT}] A API não retornou resposta válida: "
                f"{filtro}, página={pagina}."
            )
        return {"registros": total_registros, "api_total": api_total}

    @task
    def validate(results: Any, filtro: dict) -> None:
        results = list(results)
        total_registros = sum(result["registros"] for result in results)
        if not results or any(result["api_total"] is None for result in results):
            raise RuntimeError(
                f"[{ENDPOINT}] {filtro}: a API não retornou um total válido."
            )
        api_total = results[0]["api_total"]
        if total_registros != api_total:
            raise RuntimeError(
                f"[{ENDPOINT}] {filtro}: resposta incompleta: "
                f"gravados={total_registros}, api_total={api_total}."
            )
        else:
            logging.info(
                "[%s] %s: validação OK: total de registros=%s",
                ENDPOINT,
                filtro,
                total_registros,
            )

    # Só roda depois das duas validações: avisa contratos, contratos_item e a
    # duckdb_<orgao>_transform_dag que a raw tem ativos e inativos completos.
    @task(outlets=[asset_raw(SISTEMA, ENTIDADE)])
    def avisar_raw_completa() -> None:
        logging.info("[%s] Raw de %s completa.", ENDPOINT, ENTIDADE)

    @task.short_circuit
    def eh_domingo() -> bool:
        """Retorna True se a execução for de domingo, no horário de São Paulo."""
        dag_run = get_current_context()["dag_run"]
        data = dag_run.logical_date or dag_run.run_after
        return data.astimezone(ZoneInfo("America/Sao_Paulo")).weekday() == 6

    @task(outlets=[asset_raw(SISTEMA, "orgao_semanal")])
    def end() -> None:
        pass

    validacoes = []
    for status, filtro in STATUS.items():
        starts = get_page_starts.override(task_id=f"get_page_starts_{status}")(filtro)
        results = (
            fetch_block.override(task_id=f"fetch_block_{status}")
            .partial(filtro=filtro)
            .expand(pagina_inicio=starts)
        )
        validacoes.append(
            validate.override(task_id=f"validate_{status}")(results, filtro)
        )
    validacoes >> avisar_raw_completa() >> eh_domingo() >> end()


orgao_dag()
