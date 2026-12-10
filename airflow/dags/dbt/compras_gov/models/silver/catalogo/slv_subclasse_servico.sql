-- Tabela 002_slv_catalogo.subclasse_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_mgi_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por subclasse a cada ingestão; aqui fica a de
-- maior dataHoraAtualizacao de cada código, e o dt_ingest só desempata. Colunas e tipos da Bronze
-- só renomeados para snake_case. O cast vale só para ordenar: a coluna fica com o tipo da Bronze.
with
    versionado as (
        select
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "codigoSubclasse" as codigo_subclasse,
            "nomeSubclasse" as nome_subclasse,
            "statusSubclasse" as status_subclasse,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (
                partition by "codigoSubclasse" order by cast("dataHoraAtualizacao" as timestamp) desc, dt_ingest desc
            ) as nu_versao
        from {{ ref("subclasse_servico") }}
        where "codigoSubclasse" is not null
    )

select codigo_classe, nome_classe, codigo_subclasse, nome_subclasse, status_subclasse, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
