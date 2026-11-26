-- Tabela 002_slv_catalogo.und_medida_servico: o schema vem da pasta (ADR-0010) e a tabela
-- é o nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada com chave composta: a Bronze acumula uma linha por par serviço e unidade
-- de medida a cada ingestão; aqui fica a de maior dt_ingest de cada par. As duas colunas
-- da chave são filtradas contra nulo e formam a partição. Colunas e tipos da Bronze, só
-- renomeados para snake_case. Sem desempate no row_number: nos dados observados, cada
-- par aparece uma vez por ingestão e não muda de conteúdo entre ingestões.
with
    versionado as (
        select
            "codigoServico" as codigo_servico,
            "siglaUnidadeMedida" as sigla_unidade_medida,
            "nomeUnidadeMedida" as nome_unidade_medida,
            "statusUnidadeMedida" as status_unidade_medida,
            dt_ingest,
            row_number() over (partition by "codigoServico", "siglaUnidadeMedida" order by dt_ingest desc) as nu_versao
        from {{ ref("und_medida_servico") }}
        where "codigoServico" is not null and "siglaUnidadeMedida" is not null
    )

select codigo_servico, sigla_unidade_medida, nome_unidade_medida, status_unidade_medida, dt_ingest
from versionado
where nu_versao = 1
