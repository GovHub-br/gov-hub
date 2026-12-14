-- Tabela 002_slv_catalogo.natureza_despesa_servico: o schema vem da pasta (ADR-0010) e a
-- tabela é o nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_mgi_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada com chave composta: a Bronze acumula uma linha por par serviço e
-- natureza de despesa a cada ingestão; aqui fica a de maior dt_ingest de cada par. As
-- duas colunas da chave são filtradas contra nulo e formam a partição. Colunas e tipos da
-- Bronze, só renomeados para snake_case. Sem desempate no row_number: a origem pode repetir
-- pares (não observado nos dados locais), e a Silver os deduplica pelo par; nos dados
-- observados, cada par aparece uma vez por ingestão e não muda de conteúdo entre ingestões.
-- co_natureza_despesa é a chave conformada (ADR-0017), ao lado da coluna crua.
with
    versionado as (
        select
            "codigoServico" as codigo_servico,
            "codigoNaturezaDespesa" as codigo_natureza_despesa,
            "nomeNaturezaDespesa" as nome_natureza_despesa,
            "statusNaturezaDespesa" as status_natureza_despesa,
            dt_ingest,
            row_number() over (
                partition by "codigoServico", "codigoNaturezaDespesa" order by dt_ingest desc
            ) as nu_versao
        from {{ ref("natureza_despesa_servico") }}
        where "codigoServico" is not null and "codigoNaturezaDespesa" is not null
    )

select
    codigo_servico,
    codigo_natureza_despesa,
    {{ gov_bricks.chave_conformada("co_natureza_despesa", "codigo_natureza_despesa") }} as co_natureza_despesa,
    nome_natureza_despesa,
    status_natureza_despesa,
    dt_ingest
from versionado
where nu_versao = 1
