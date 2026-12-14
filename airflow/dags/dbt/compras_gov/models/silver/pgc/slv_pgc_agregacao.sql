-- Tabela 002_slv_pgc.pgc_agregacao: o schema vem da pasta (ADR-0010) e a tabela é o nome
-- do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database, materialização e
-- a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_mgi_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por órgão e ano a cada consulta (as runs se
-- repetem, e o retry de uma task consulta o bloco de novo); aqui fica a de maior dt_ingest
-- de cada nu_cnpj e ano. Colunas e tipos da Bronze, só renomeados para snake_case, na ordem
-- do Parquet, mais a chave conformada nu_cnpj (ADR-0017), que também é a da deduplicação.
-- Sem desempate no row_number: nos dados observados, cada órgão e ano tem um único conteúdo
-- e nenhum dt_ingest repetido.
with
    conformado as (
        select
            {{ gov_bricks.chave_conformada("nu_cnpj", "orgao") }} as nu_cnpj,
            orgao,
            ano,
            poder,
            esfera,
            "dataHoraPublicacaoPncp" as data_hora_publicacao_pncp,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            "quantidadeTotalItens" as quantidade_total_itens,
            "valorTotalEstimado" as valor_total_estimado,
            dt_ingest
        from {{ ref("pgc_agregacao") }}
    ),

    versionado as (
        select conformado.*, row_number() over (partition by nu_cnpj, ano order by dt_ingest desc) as nu_versao
        from conformado
        where nu_cnpj is not null and ano is not null
    )

select
    nu_cnpj,
    orgao,
    ano,
    poder,
    esfera,
    data_hora_publicacao_pncp,
    data_hora_atualizacao,
    quantidade_total_itens,
    valor_total_estimado,
    dt_ingest
from versionado
where nu_versao = 1
