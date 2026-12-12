with
    versionado as (
        select
            "codigoItem" as codigo_item,
            "codigoCaracteristica" as codigo_caracteristica,
            "itemSustentavel" as item_sustentavel,
            "statusItem" as status_item,
            "nomeCaracteristica" as nome_caracteristica,
            "statusCaracteristica" as status_caracteristica,
            "codigoValorCaracteristica" as codigo_valor_caracteristica,
            "nomeValorCaracteristica" as nome_valor_caracteristica,
            "statusValorCaracteristica" as status_valor_caracteristica,
            "numeroCaracteristica" as numero_caracteristica,
            "siglaUnidadeMedida" as sigla_unidade_medida,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoItem", "codigoCaracteristica" order by dt_ingest desc) as nu_versao
        from {{ ref("caracteristicas_material") }}
        where "codigoItem" is not null and "codigoCaracteristica" is not null
    )

select
    codigo_item,
    codigo_caracteristica,
    item_sustentavel,
    status_item,
    nome_caracteristica,
    status_caracteristica,
    codigo_valor_caracteristica,
    nome_valor_caracteristica,
    status_valor_caracteristica,
    numero_caracteristica,
    sigla_unidade_medida,
    data_hora_atualizacao,
    dt_ingest
from versionado
where nu_versao = 1
