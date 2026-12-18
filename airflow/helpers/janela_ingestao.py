"""Janela de datas das DAGs de ingestão que consultam a API por período.

A API limita o intervalo entre as datas, e cada endpoint trata o fim do seu jeito: a
DAG diz quantos dias pede, o limite e se o fim é exclusivo. "Hoje" é a data do
`run_after` em São Paulo, a mesma em todas as tasks e retries da run; o
`data_interval` chega vazio ou com largura zero, e o `.date()` em UTC adiantava o dia
depois das 21h. Os Params ficam na DAG: aqui só entram datas e números.
"""

from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo

from airflow.sdk.exceptions import AirflowFailException

FUSO_HORARIO = ZoneInfo("America/Sao_Paulo")


def hoje_em_sao_paulo(run_after: datetime) -> date:
    """Data do `run_after` em São Paulo."""
    return run_after.astimezone(FUSO_HORARIO).date()


def janela_incremental(hoje: date, *, dias: int, fim_exclusivo: bool) -> tuple[str, str]:
    """Os últimos `dias` dias, contando hoje.

    `dias` não é validado aqui: nas DAGs ele vem de uma constante ou de um Param cujo
    schema já limita o valor.
    """
    return _para_api(hoje - timedelta(days=dias - 1), hoje, fim_exclusivo)


def janela_fria(
    hoje: date, *, inicio: date, fim: date, max_dias: int, fim_exclusivo: bool
) -> tuple[str, str]:
    """De `inicio` a `fim`, com o fim cortado em hoje e até `max_dias` dias contando
    os dois extremos.

    Janela inválida levanta AirflowFailException, que falha a task sem retry: repetir
    não muda o conf da run.
    """
    fim = min(fim, hoje)
    if not inicio <= fim or (fim - inicio).days + 1 > max_dias:
        raise AirflowFailException(
            f"Janela fria {inicio}→{fim} inválida: início <= fim e até "
            f"{max_dias} dias, contando os dois (ano bissexto: duas runs)."
        )
    return _para_api(inicio, fim, fim_exclusivo)


def _para_api(inicio: date, fim: date, fim_exclusivo: bool) -> tuple[str, str]:
    # A API recebe AAAA-MM-DD; com o fim exclusivo, o último dia pedido vai com +1.
    return str(inicio), str(fim + timedelta(days=1) if fim_exclusivo else fim)
