-- Tabela 002_slv_catalogo.subclasse_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por subclasse a cada ingestão; aqui fica a de
-- maior dt_ingest de cada código. Colunas da Bronze, na mesma ordem, renomeadas para
-- snake_case; data_hora_atualizacao é convertida do texto ISO para timestamp (ver
-- schema.yml). Sem desempate no row_number: nos dados observados, cada subclasse aparece
-- uma vez por ingestão e não muda de conteúdo entre ingestões.
with
    versionado as (
        select
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "codigoSubclasse" as codigo_subclasse,
            "nomeSubclasse" as nome_subclasse,
            "statusSubclasse" as status_subclasse,
            cast("dataHoraAtualizacao" as timestamp) as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoSubclasse" order by dt_ingest desc) as nu_versao
        from {{ ref("subclasse_servico") }}
        where "codigoSubclasse" is not null
    )

select codigo_classe, nome_classe, codigo_subclasse, nome_subclasse, status_subclasse, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
