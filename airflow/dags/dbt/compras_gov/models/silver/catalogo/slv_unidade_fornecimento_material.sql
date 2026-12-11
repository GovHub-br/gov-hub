-- A chave é a posição (codigoPdm, numeroSequencialUnidadeFornecimento), mas a
-- API devolve na mesma resposta versões antigas da posição, que podem mudar de
-- sigla, nome, medida e capacidade. No mesmo lote, todas têm o mesmo dt_ingest.
-- Por isso a versão vigente sai da dataHoraAtualizacao, e o dt_ingest só
-- desempata entre lotes. O cast vale só para ordenar: a coluna fica com o tipo
-- da Bronze.
with
    versionado as (
        select
            "codigoPdm" as codigo_pdm,
            "numeroSequencialUnidadeFornecimento" as numero_sequencial_unidade_fornecimento,
            "siglaUnidadeFornecimento" as sigla_unidade_fornecimento,
            "nomeUnidadeFornecimento" as nome_unidade_fornecimento,
            "descricaoUnidadeFornecimento" as descricao_unidade_fornecimento,
            "siglaUnidadeMedida" as sigla_unidade_medida,
            "capacidadeUnidadeFornecimento" as capacidade_unidade_fornecimento,
            "statusUnidadeFornecimentoPdm" as status_unidade_fornecimento_pdm,
            "statusUnidadeFornecimento" as status_unidade_fornecimento,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (
                partition by "codigoPdm", "numeroSequencialUnidadeFornecimento"
                order by cast("dataHoraAtualizacao" as timestamp) desc, dt_ingest desc
            ) as nu_versao
        from {{ ref("unidade_fornecimento_material") }}
        where "codigoPdm" is not null and "numeroSequencialUnidadeFornecimento" is not null
    )

select
    codigo_pdm,
    numero_sequencial_unidade_fornecimento,
    sigla_unidade_fornecimento,
    nome_unidade_fornecimento,
    descricao_unidade_fornecimento,
    sigla_unidade_medida,
    capacidade_unidade_fornecimento,
    status_unidade_fornecimento_pdm,
    status_unidade_fornecimento,
    data_hora_atualizacao,
    dt_ingest
from versionado
where nu_versao = 1
