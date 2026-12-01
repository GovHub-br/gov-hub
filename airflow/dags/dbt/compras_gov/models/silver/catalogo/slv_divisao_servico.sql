-- Tabela 002_slv_catalogo.divisao_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por divisão a cada ingestão; aqui fica a de
-- maior dt_ingest de cada código. Colunas da Bronze, na mesma ordem, renomeadas para
-- snake_case; data_hora_atualizacao é convertida do texto ISO para timestamp (ver
-- schema.yml). Sem desempate no row_number: nos dados observados, cada divisão aparece
-- uma vez por ingestão e não muda de conteúdo entre ingestões.
with
    versionado as (
        select
            "codigoSecao" as codigo_secao,
            "nomeSecao" as nome_secao,
            "codigoDivisao" as codigo_divisao,
            "nomeDivisao" as nome_divisao,
            "statusDivisao" as status_divisao,
            cast("dataHoraAtualizacao" as timestamp) as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoDivisao" order by dt_ingest desc) as nu_versao
        from {{ ref("divisao_servico") }}
        where "codigoDivisao" is not null
    )

select codigo_secao, nome_secao, codigo_divisao, nome_divisao, status_divisao, data_hora_atualizacao, dt_ingest
from versionado
where nu_versao = 1
