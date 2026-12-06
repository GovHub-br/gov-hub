with
    versionado as (
        select
            "codigoPdm" as codigo_pdm,
            "codigoNaturezaDespesa" as codigo_natureza_despesa,
            "nomeNaturezaDespesa" as nome_natureza_despesa,
            "statusNaturezaDespesa" as status_natureza_despesa,
            dt_ingest,
            row_number() over (partition by "codigoPdm", "codigoNaturezaDespesa" order by dt_ingest desc) as nu_versao
        from {{ ref("natureza_despesa_material") }}
        where "codigoPdm" is not null and "codigoNaturezaDespesa" is not null
    )

select
    codigo_pdm,
    codigo_natureza_despesa,
    {{ gov_bricks.chave_conformada("co_natureza_despesa", "codigo_natureza_despesa") }} as co_natureza_despesa,
    nome_natureza_despesa,
    status_natureza_despesa,
    dt_ingest
from versionado
where nu_versao = 1
