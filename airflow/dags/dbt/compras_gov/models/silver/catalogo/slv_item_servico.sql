-- Tabela 002_slv_catalogo.item_servico: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por serviço a cada ingestão; aqui fica a de
-- maior dt_ingest de cada código. Colunas da Bronze, na mesma ordem, renomeadas para
-- snake_case; data_hora_atualizacao é convertida do texto ISO para timestamp (ver
-- schema.yml). Sem desempate no row_number: nos dados observados, cada serviço aparece
-- uma vez por ingestão e não muda de conteúdo entre ingestões. Nos lotes em que
-- codigoSubclasse e nomeSubclasse vêm todos nulos, o Parquet os grava como INT32; o
-- union_by_name da Bronze os resolve para BIGINT e VARCHAR.
with
    versionado as (
        select
            "codigoSecao" as codigo_secao,
            "nomeSecao" as nome_secao,
            "codigoDivisao" as codigo_divisao,
            "nomeDivisao" as nome_divisao,
            "codigoGrupo" as codigo_grupo,
            "nomeGrupo" as nome_grupo,
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "codigoSubclasse" as codigo_subclasse,
            "nomeSubclasse" as nome_subclasse,
            "codigoServico" as codigo_servico,
            "nomeServico" as nome_servico,
            "codigoCpc" as codigo_cpc,
            "exclusivoCentralCompras" as exclusivo_central_compras,
            "statusServico" as status_servico,
            cast("dataHoraAtualizacao" as timestamp) as data_hora_atualizacao,
            dt_ingest,
            row_number() over (partition by "codigoServico" order by dt_ingest desc) as nu_versao
        from {{ ref("item_servico") }}
        where "codigoServico" is not null
    )

select
    codigo_secao,
    nome_secao,
    codigo_divisao,
    nome_divisao,
    codigo_grupo,
    nome_grupo,
    codigo_classe,
    nome_classe,
    codigo_subclasse,
    nome_subclasse,
    codigo_servico,
    nome_servico,
    codigo_cpc,
    exclusivo_central_compras,
    status_servico,
    data_hora_atualizacao,
    dt_ingest
from versionado
where nu_versao = 1
