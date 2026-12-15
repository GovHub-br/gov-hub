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
# Modo incremental: os últimos N dias, contando hoje. A API entrega estes dados com
# cerca de 9 a 11 dias de atraso (medido em 30/11 e 13/12), por isso 14 dias: cada
# registro é lido de 3 a 5 vezes. A sobreposição é segura porque a Silver deduplica.
DIAS_INCREMENTAL = 14
# Modo fria: no máximo 365 dias, contando o primeiro e o último, como nas contratações
# e nos itens, onde uma janela de 366 dias levou HTTP 400 em 14/12: "Período inicial
# e final maior que 365 dias." Aqui o fim é inclusivo e caberia um dia a mais, mas o
# limite igual deixa a mesma conf da fria valer nas três DAGs.
MAX_DIAS_JANELA = 365
ENDPOINT = "/modulo-contratacoes/3_consultarResultadoItensContratacoes_PNCP_14133"
ENTIDADE = "resultado_itens_contratacoes"
PK = ["idcompraitem", "sequencialresultado"]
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
    # A API trata o fim como inclusivo (13/12: a run de 2025-06-02 a 2025-06-02
    # trouxe o dia), então o fim vai sem ajuste.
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
    return str(inicio), str(fim)


@dag(
    dag_id="resultado_itens_contratacoes_ingest_dag",
    schedule="0 4 * * *",
    start_date=datetime(2024, 1, 1),
    catchup=False,
    default_args=default_args,
    description=(
        "Ingere resultados de itens de contratações (PNCP/Lei 14.133) da API do Compras.gov.br para "
        "compras_gov.raw_resultado_itens_contratacoes."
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
def resultado_itens_contratacoes_dag() -> None:
    @task
    def get_page_starts(**context: dict) -> list[int]:
        data_inicial, data_final = _get_intervalo(context)
        api = ClienteComprasGov()
        _, resp = api.request(
            "GET",
            ENDPOINT,
            params={
                "dataResultadoPncpInicial": data_inicial,
                "dataResultadoPncpFinal": data_final,
                "bps": "false",
                "pagina": 1,
                "tamanhoPagina": PAGE_SIZE,
            },
        )
        total = resp.get("totalPaginas", 1) if isinstance(resp, dict) else 1
        logging.info(
            "[%s] %s→%s total_paginas=%s", ENDPOINT, data_inicial, data_final, total
        )
        # Com 0 páginas a lista sairia vazia, o fetch e o validate ficariam SKIPPED e
        # o Asset não seria emitido. Com um bloco, o fetch lê a página 1 vazia e
        # devolve 0.
        return page_starts(max(total, 1), BLOCK_SIZE)

    @task
    def fetch_block(pagina_inicio: int, **context: dict) -> dict:
        data_inicial, data_final = _get_intervalo(context)
        api = ClienteComprasGov()
        ingeridos = 0
        api_total = 0
        for pagina in range(pagina_inicio, pagina_inicio + BLOCK_SIZE):
            time.sleep(1)
            _, resp = api.request(
                "GET",
                ENDPOINT,
                params={
                    "dataResultadoPncpInicial": data_inicial,
                    "dataResultadoPncpFinal": data_final,
                    "bps": "false",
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
                ENTIDADE,
                data,
                primary_key=PK,
            )
            ingeridos += len(data)
            if resp.get("paginasRestantes", 0) == 0:
                break
        return {"ingeridos": ingeridos, "api_total": api_total}

    @task(outlets=[asset_raw(SISTEMA, ENTIDADE)])
    def validate(results: Any) -> None:
        total_ingerido = sum(r["ingeridos"] for r in results)
        api_total = results[0]["api_total"] if results else 0
        if total_ingerido != api_total:
            logging.warning(
                "[%s] Divergência: ingeridos=%s api_total=%s",
                ENDPOINT,
                total_ingerido,
                api_total,
            )
        else:
            logging.info("[%s] Validação OK: ingeridos=%s", ENDPOINT, total_ingerido)

    starts = get_page_starts()
    results = fetch_block.expand(pagina_inicio=starts)
    validate(results)


resultado_itens_contratacoes_dag()
