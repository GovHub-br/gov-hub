with
    versionado as (
        select
            "codigoItem" as codigo_item,
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "codigoPdm" as codigo_pdm,
            "nomePdm" as nome_pdm,
            "descricaoItem" as descricao_item,
            "statusItem" as status_item,
            "itemSustentavel" as item_sustentavel,
            codigo_ncm,
            descricao_ncm,
            aplica_margem_preferencia,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoItem" order by dt_ingest desc) as nu_versao
        from {{ ref("item_material") }}
        where "codigoItem" is not null
    )

select
    codigo_item,
    codigo_grupo,
    nome_grupo,
    codigo_classe,
    nome_classe,
    codigo_pdm,
    nome_pdm,
    descricao_item,
    status_item,
    item_sustentavel,
    codigo_ncm,
    descricao_ncm,
    aplica_margem_preferencia,
    data_hora_atualizacao,
    dt_ingest
from versionado
where nu_versao = 1
