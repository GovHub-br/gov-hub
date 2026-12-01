-- Tabela 002_slv_catalogo.grupo_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por grupo a cada ingestão; aqui fica a de
-- maior dt_ingest de cada código. Colunas da Bronze, na mesma ordem, renomeadas para
-- snake_case; data_hora_atualizacao é convertida do texto ISO para timestamp, e
-- nome_secao, de INTEGER para texto (ver schema.yml). Sem desempate no row_number: nos
-- dados observados, cada grupo aparece uma vez por ingestão e não muda de conteúdo entre
-- ingestões.
with
    versionado as (
        select
            cast("nomeSecao" as varchar) as nome_secao,
            "codigoDivisao" as codigo_divisao,
            "nomeDivisao" as nome_divisao,
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "statusGrupo" as status_grupo,
            cast("dataHoraAtualizacao" as timestamp) as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoGrupo" order by dt_ingest desc) as nu_versao
        from {{ ref("grupo_servico") }}
        where "codigoGrupo" is not null
    )

select
    nome_secao, codigo_divisao, nome_divisao, codigo_grupo, nome_grupo, status_grupo, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
