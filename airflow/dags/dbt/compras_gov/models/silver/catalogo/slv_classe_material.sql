with
    versionado as (
        select
            "codigoClasse" as codigo_classe,
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "nomeClasse" as nome_classe,
            "statusClasse" as status_classe,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoClasse" order by dt_ingest desc) as nu_versao
        from {{ ref("classe_material") }}
        where "codigoClasse" is not null
    )

select codigo_classe, codigo_grupo, nome_grupo, nome_classe, status_classe, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
