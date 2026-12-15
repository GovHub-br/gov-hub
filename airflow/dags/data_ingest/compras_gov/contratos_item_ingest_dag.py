import logging
from datetime import date, datetime, timedelta
from typing import Any
from zoneinfo import ZoneInfo

from airflow.sdk import dag, task, Param
from airflow.sdk.exceptions import AirflowFailException

from batching import chunked, limit_local
from cliente_compras_gov import ClienteComprasGov
from landing_zone import distinct_raw_values, write_raw, asset_raw

SISTEMA = "compras_gov"
BLOCK_SIZE = 50
FUSO_HORARIO = ZoneInfo("America/Sao_Paulo")
ANO_MINIMO_FRIA = 2023
ANO_CORRENTE = datetime.now(FUSO_HORARIO).year  # lido no parse: só limita o formulário
DIAS_INCREMENTAL = 30  # padrão do modo incremental, o das runs disparadas pelo Asset
MAX_DIAS_JANELA = 365  # a API recusa diferença maior entre as datas (366 → 400)

default_args = {
    "owner": "mgi",
    "queue": "mgi",
    "retries": 3,
    "retry_delay": timedelta(minutes=10),
}


def _get_intervalo(context: dict) -> tuple[str, str]:
    # A janela vem dos params, e não do data_interval: nas runs disparadas pelo Asset
    # do orgao ele chega vazio e a janela saía (D, D), e numa janela digitada na UI em
    # -03 o .date() em UTC passava para o dia seguinte. "Hoje" é a data do run_after em
    # São Paulo: a mesma em todas as tasks e retries da run, ainda que ela passe da
    # meia-noite. A API aceita só AAAA-MM-DD, no máximo 365 dias de diferença entre as
    # datas, e filtra Min <= vigência <= Max + 1 dia. A fria de ano bissexto dá 365.
    # Erro de configuração levanta AirflowFailException, que falha a task sem retry:
    # repetir não muda o conf. dias_incremental não é checado aqui porque o schema do
    # Param (1 a 365) já o valida no trigger.
    params = context["params"]
    dag_run = context["dag_run"]
    referencia = dag_run.run_after or dag_run.logical_date or datetime.now(FUSO_HORARIO)
    hoje = referencia.astimezone(FUSO_HORARIO).date()
    modo = params["modo"]

    if modo == "fria":
        ano = params.get("ano")
        if ano is None:
            raise AirflowFailException(
                'O modo fria exige o parâmetro "ano" (ex.: {"modo": "fria", "ano": 2015}).'
            )
        if not ANO_MINIMO_FRIA <= ano <= hoje.year:
            raise AirflowFailException(
                f"Ano {ano} fora da carga fria: use de {ANO_MINIMO_FRIA} a {hoje.year}."
            )
        return str(date(ano, 1, 1)), str(date(ano, 12, 31))

    if modo == "incremental":
        return str(hoje - timedelta(days=params["dias_incremental"] - 1)), str(hoje)

    raise AirflowFailException(f'Modo "{modo}" inválido: use "incremental" ou "fria".')


@dag(
    dag_id="contratos_item_ingest_dag",
    schedule=[asset_raw(SISTEMA, "orgao")],
    start_date=datetime(2024, 1, 1),
    catchup=False,
    default_args=default_args,
    description="Ingere itens de contratos por órgão da API do Compras.gov.br para compras_gov.raw_contratos_item.",
    tags=["sistema:compras_gov", "dominio:contratos", "orgao:mgi", "camada:raw"],
    params={
        "modo": Param(
            "incremental",
            enum=["incremental", "fria"],
            description=(
                "incremental (padrão, o das runs pelo Asset do orgao): os últimos "
                "dias_incremental dias até hoje. fria: o ano civil inteiro do parâmetro ano."
            ),
        ),
        "ano": Param(
            None,
            type=["null", "integer"],
            minimum=ANO_MINIMO_FRIA,
            maximum=ANO_CORRENTE,
            description=(
                "Só no modo fria, e obrigatório nele: ano civil a carregar, de 1º de "
                f"janeiro a 31 de dezembro ({ANO_MINIMO_FRIA} até o ano corrente)."
            ),
        ),
        "dias_incremental": Param(
            DIAS_INCREMENTAL,
            type="integer",
            minimum=1,
            maximum=MAX_DIAS_JANELA,
            description=(
                "Só no modo incremental: N dias contando hoje (em São Paulo), de hoje "
                "menos (N - 1) dias até hoje."
            ),
        ),
    },
)
def contratos_item_dag() -> None:
    @task
    def get_orgao_blocks() -> list[list[str]]:
        try:
            orgaos = distinct_raw_values(SISTEMA, "orgao", "codigoOrgao")
        except Exception as exc:
            raise RuntimeError(
                "Entidade 'orgao' ainda não está na zona raw. "
                "Execute orgao_ingest_dag antes de contratos_item_ingest_dag."
            ) from exc
        orgaos = limit_local(orgaos, "INGEST_MAX_ORGAOS", "órgãos")
        blocks = chunked(orgaos, BLOCK_SIZE)
        logging.info(
            "Total de órgãos a processar: %s em %s blocos de até %s",
            len(orgaos),
            len(blocks),
            BLOCK_SIZE,
        )
        return blocks

    @task(max_active_tis_per_dag=4)
    def ingest_orgaos(codigos_orgao: list[str], **context: dict) -> dict:
        data_inicial, data_final = _get_intervalo(context)
        params = context["params"]
        if params["modo"] == "fria":
            descricao = f"Modo fria, ano {params['ano']}"
        else:
            descricao = f"Modo incremental, {params['dias_incremental']} dias"
        logging.info("%s: janela %s a %s", descricao, data_inicial, data_final)
        api = ClienteComprasGov()
        total_registros = 0
        api_total = 0

        for codigo_orgao in codigos_orgao:
            registros_orgao = 0
            api_total_orgao = None
            for batch, api_total_orgao in api.iter_pages(
                "/modulo-contratos/2_consultarContratosItem",
                {
                    "codigoOrgao": codigo_orgao,
                    "dataVigenciaInicialMin": data_inicial,
                    "dataVigenciaInicialMax": data_final,
                },
            ):
                write_raw(
                    SISTEMA,
                    "contratos_item",
                    batch,
                    primary_key=[
                        "codigounidadegestora",
                        "numerocontrato",
                        "nifornecedor",
                        "numeroitem",
                        "contratoitemexcluido",
                    ],
                )
                registros_orgao += len(batch)

            if api_total_orgao is None:
                raise RuntimeError(
                    f"A API não retornou uma resposta válida para o órgão {codigo_orgao}."
                )

            logging.info(
                "Órgão %s %s→%s: registros=%s api_total=%s",
                codigo_orgao,
                data_inicial,
                data_final,
                registros_orgao,
                api_total_orgao,
            )
            total_registros += registros_orgao
            # O total da API se repete em cada página: somar uma vez por órgão.
            api_total += api_total_orgao

        return {
            "registros": total_registros,
            "api_total": api_total,
            "orgaos_processados": len(codigos_orgao),
        }

    @task
    def validate(results: Any) -> None:
        total_registros = sum(result["registros"] for result in results)
        api_total = sum(result["api_total"] for result in results)
        total_orgaos = sum(result["orgaos_processados"] for result in results)
        logging.info(
            "Contratos item: órgãos processados=%s, total de registros=%s, api_total=%s",
            total_orgaos,
            total_registros,
            api_total,
        )
        if total_registros != api_total:
            logging.warning(
                "[%s] Divergência: total de registros=%s api_total=%s",
                "/modulo-contratos/2_consultarContratosItem",
                total_registros,
                api_total,
            )
        else:
            logging.info(
                "[%s] Validação OK: total de registros=%s",
                "/modulo-contratos/2_consultarContratosItem",
                total_registros,
            )

    blocks = get_orgao_blocks()
    results = ingest_orgaos.expand(codigos_orgao=blocks)
    validate(results)


contratos_item_dag()
