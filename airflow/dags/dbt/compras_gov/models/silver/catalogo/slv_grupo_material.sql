with
    versionado as (
        select
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "statusGrupo" as status_grupo,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoGrupo" order by dt_ingest desc) as nu_versao
        from {{ ref("grupo_material") }}
        where "codigoGrupo" is not null
    )

select codigo_grupo, nome_grupo, status_grupo, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
