import logging
import time
from datetime import date, datetime, timedelta
from typing import Any
from zoneinfo import ZoneInfo

from airflow.sdk import Param, dag, task
from airflow.sdk.exceptions import AirflowFailException

from batching import page_starts
from cliente_compras_gov import ClienteComprasGov
from landing_zone import asset_raw, write_raw

SISTEMA = "compras_gov"
PAGE_SIZE = 500
BLOCK_SIZE = 15
MODALIDADES = [3, 5, 6, 7]  # Concorrência Eletrônica, Pregão, Dispensa, Inexigibilidade
# Modo incremental: os últimos N dias, contando hoje. A API entrega as contratações
# com 1 a 3 dias de atraso (medido em 29/11 e 30/11), então cada registro é lido de
# 4 a 6 vezes. A sobreposição é segura porque a Silver deduplica.
DIAS_INCREMENTAL = 7
# Modo fria: no máximo 365 dias, contando o primeiro e o último. Em 14/12, uma
# janela de 366 dias levou HTTP 400: "Período inicial e final maior que 365 dias."
MAX_DIAS_JANELA = 365

default_args = {
    "owner": "mgi",
    "queue": "mgi",
    "retries": 3,
    "retry_delay": timedelta(minutes=5),
}


def _get_intervalo(context: dict) -> tuple[str, str]:
    # A janela não vem do data_interval: com o schedule em cron ele tem largura zero
    # (início == fim == hora da run), e a run agendada pedia à API só o próprio dia,
    # que às 4h vinha com 0 páginas. "Hoje" é a data do run_after em São Paulo, a
    # mesma em todas as tasks e retries da run, para o fetch ler as páginas que o
    # get_page_starts contou. A data já sai em São Paulo: o .date() em UTC adiantava
    # o dia nas runs disparadas depois das 21h.
    # A API trata o fim como exclusivo (14/12: a consulta de 26/11 a 27/11 não trouxe
    # nada de 27/11), então o fim vai com +1 dia.
    hoje = context["dag_run"].run_after.astimezone(ZoneInfo("America/Sao_Paulo")).date()
    if context["params"]["modo"] == "fria":
        inicio_txt = context["params"]["data_inicio"]
        fim_txt = context["params"]["data_fim"]
        if not inicio_txt or not fim_txt:
            raise AirflowFailException(
                "O modo fria pede data_inicio e data_fim (AAAA-MM-DD)."
            )
        inicio = date.fromisoformat(inicio_txt)
        fim = min(date.fromisoformat(fim_txt), hoje)
        if not inicio <= fim or (fim - inicio).days + 1 > MAX_DIAS_JANELA:
            raise AirflowFailException(
                f"Janela fria {inicio}→{fim} inválida: início <= fim e até "
                f"{MAX_DIAS_JANELA} dias, contando os dois (ano bissexto: duas runs)."
            )
    else:
        inicio, fim = hoje - timedelta(days=DIAS_INCREMENTAL - 1), hoje
    return str(inicio), str(fim + timedelta(days=1))


@dag(
    dag_id="contratacoes_ingest_dag",
    schedule="0 4 * * *",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    default_args=default_args,
    description=(
        "Ingere contratações públicas (PNCP/Lei 14.133) por modalidade da API do Compras.gov.br para "
        "compras_gov.raw_contratacoes."
    ),
    tags=["sistema:compras_gov", "dominio:contratacoes", "orgao:mgi"],
    params={
        "modo": Param(
            "incremental",
            enum=["incremental", "fria"],
            description="Modo de execução do DAG: incremental ou fria",
        ),
        "data_inicio": Param(
            None,
            type=["null", "string"],
            format="date",
            description="Modo fria: primeiro dia da carga (AAAA-MM-DD), incluído.",
        ),
        "data_fim": Param(
            None,
            type=["null", "string"],
            format="date",
            description=(
                "Modo fria: último dia da carga (AAAA-MM-DD), incluído. Até 365 dias contando "
                "os dois; ano bissexto pede duas runs. Depois de hoje, vale hoje."
            ),
        ),
    },
)
def contratacoes_dag() -> None:
    @task
    def get_page_starts_contratacoes(modalidade: int, **context: dict) -> list[int]:
        data_inicial, data_final = _get_intervalo(context)
        api = ClienteComprasGov()
        _, resp = api.request(
            "GET",
            "/modulo-contratacoes/1_consultarContratacoes_PNCP_14133",
            params={
                "dataPublicacaoPncpInicial": data_inicial,
                "dataPublicacaoPncpFinal": data_final,
                "codigoModalidade": modalidade,
                "pagina": 1,
                "tamanhoPagina": PAGE_SIZE,
            },
        )
        total = resp.get("totalPaginas", 1) if isinstance(resp, dict) else 1
        logging.info(
            "[contratacoes] modalidade=%s %s→%s total_paginas=%s",
            modalidade,
            data_inicial,
            data_final,
            total,
        )
        # Com 0 páginas a lista sairia vazia, o fetch desta modalidade ficaria SKIPPED,
        # e o skip desceria pela cadeia m3 → m7 até a task do Asset, sem consultar as
        # modalidades seguintes. Com um bloco, o fetch lê a página 1 vazia e devolve 0.
        return page_starts(max(total, 1), BLOCK_SIZE)

    @task
    def fetch_block_contratacoes(
        pagina_inicio: int, modalidade: int, **context: dict
    ) -> dict:
        data_inicial, data_final = _get_intervalo(context)
        api = ClienteComprasGov()
        ingeridos = 0
        api_total = 0
        for pagina in range(pagina_inicio, pagina_inicio + BLOCK_SIZE):
            time.sleep(1)
            _, resp = api.request(
                "GET",
                "/modulo-contratacoes/1_consultarContratacoes_PNCP_14133",
                params={
                    "dataPublicacaoPncpInicial": data_inicial,
                    "dataPublicacaoPncpFinal": data_final,
                    "codigoModalidade": modalidade,
                    "pagina": pagina,
                    "tamanhoPagina": PAGE_SIZE,
                },
            )
            if not isinstance(resp, dict):
                break
            data = [r for r in resp.get("resultado", []) if r is not None]
            api_total = resp.get("totalRegistros", 0)
            if not data:
                break
            write_raw(
                SISTEMA,
                "contratacoes",
                data,
                primary_key=["idcompra"],
            )
            ingeridos += len(data)
            if resp.get("paginasRestantes", 0) == 0:
                break
        return {"ingeridos": ingeridos, "api_total": api_total}

    @task
    def validate_contratacoes(results: Any, modalidade: int) -> dict[str, int]:
        total_ingerido = sum(r["ingeridos"] for r in results)
        api_total = results[0]["api_total"] if results else 0
        if total_ingerido != api_total:
            logging.warning(
                "[contratacoes] modalidade=%s Divergência: ingeridos=%s api_total=%s",
                modalidade,
                total_ingerido,
                api_total,
            )
        else:
            logging.info(
                "[contratacoes] modalidade=%s Validação OK: ingeridos=%s",
                modalidade,
                total_ingerido,
            )
        return {
            "modalidade": modalidade,
            "ingeridos": total_ingerido,
            "api_total": api_total,
        }

    @task(outlets=[asset_raw(SISTEMA, "contratacoes")])
    def log_total_contratacoes(totais: list[dict[str, int]], **context: dict) -> None:
        data_inicial, data_final = _get_intervalo(context)
        resumo = "\n".join(
            f"modalidade={r['modalidade']} ingeridos={r['ingeridos']} "
            f"api_total={r['api_total']} "
            f"status={'OK' if r['ingeridos'] == r['api_total'] else 'DIVERGENTE'}"
            for r in totais
        )
        logging.info(
            "[contratacoes] Resumo %s→%s\n%s\ntotal_ingerido=%s",
            data_inicial,
            data_final,
            resumo,
            sum(r["ingeridos"] for r in totais),
        )

    # Modalidades sequenciais: m3 → m5 → m6 → m7
    prev_val = None
    totais = []
    for modalidade in MODALIDADES:
        starts = get_page_starts_contratacoes.override(
            task_id=f"get_page_starts_m{modalidade}"
        )(modalidade=modalidade)
        results = (
            fetch_block_contratacoes.override(task_id=f"fetch_block_m{modalidade}")
            .partial(modalidade=modalidade)
            .expand(pagina_inicio=starts)
        )
        val = validate_contratacoes.override(task_id=f"validate_m{modalidade}")(
            results=results, modalidade=modalidade
        )

        if prev_val is not None:
            prev_val >> starts
        prev_val = val
        totais.append(val)

    # O Airflow resolve o XComArg para os resultados antes de executar a task.
    log_total_contratacoes(totais)  # ty: ignore[invalid-argument-type]


contratacoes_dag()
