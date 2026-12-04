with
    versionado as (
        select
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "codigoPdm" as codigo_pdm,
            "nomePdm" as nome_pdm,
            "statusPdm" as status_pdm,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoPdm" order by dt_ingest desc) as nu_versao
        from {{ ref("pdm_material") }}
        where "codigoPdm" is not null
    )

select
    codigo_classe,
    codigo_grupo,
    nome_grupo,
    nome_classe,
    codigo_pdm,
    nome_pdm,
    status_pdm,
    data_hora_atualizacao,
    dt_ingest
from versionado
where nu_versao = 1
