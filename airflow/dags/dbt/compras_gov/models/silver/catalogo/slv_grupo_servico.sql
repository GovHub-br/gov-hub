-- Tabela 002_slv_catalogo.grupo_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_mgi_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por grupo a cada ingestão; aqui fica a de
-- maior dataHoraAtualizacao de cada código, e o dt_ingest só desempata. Colunas e tipos da Bronze
-- só renomeados para snake_case. O cast vale só para ordenar: a coluna fica com o tipo da Bronze.
with
    versionado as (
        select
            "nomeSecao" as nome_secao,
            "codigoDivisao" as codigo_divisao,
            "nomeDivisao" as nome_divisao,
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "statusGrupo" as status_grupo,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest,
            row_number() over (
                partition by "codigoGrupo" order by cast("dataHoraAtualizacao" as timestamp) desc, dt_ingest desc
            ) as nu_versao
        from {{ ref("grupo_servico") }}
        where "codigoGrupo" is not null
    )

select
    nome_secao, codigo_divisao, nome_divisao, codigo_grupo, nome_grupo, status_grupo, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
