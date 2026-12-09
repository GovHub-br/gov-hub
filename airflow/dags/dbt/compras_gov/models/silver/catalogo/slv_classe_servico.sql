-- Tabela 002_slv_catalogo.classe_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_mgi_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por classe a cada ingestão; aqui fica a de
-- maior dataHoraAtualizacao de cada código, e o dt_ingest só desempata. Colunas e tipos da Bronze
-- só renomeados para snake_case. O cast vale só para ordenar: a coluna fica com o tipo da Bronze.
-- status_grupo mantém o nome da fonte: o valor varia entre classes do mesmo grupo (ver schema.yml).
with
    versionado as (
        select
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "statusGrupo" as status_grupo,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (
                partition by "codigoClasse" order by cast("dataHoraAtualizacao" as timestamp) desc, dt_ingest desc
            ) as nu_versao
        from {{ ref("classe_servico") }}
        where "codigoClasse" is not null
    )

select codigo_grupo, nome_grupo, codigo_classe, nome_classe, status_grupo, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
