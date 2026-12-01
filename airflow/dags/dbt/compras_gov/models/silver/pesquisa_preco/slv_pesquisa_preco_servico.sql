-- Tabela 002_slv_pesquisa_preco.pesquisa_preco_servico: o schema vem da pasta (ADR-0010) e
-- a tabela é o nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por registro a cada ingestão em que ele é
-- retornado; aqui fica a de maior dt_ingest de cada idItemCompra. Colunas e tipos da
-- Bronze, só renomeados para snake_case; nenhum valor é somado nem recalculado. Sem
-- desempate no row_number: nos dados observados, cada idItemCompra aparece uma vez por
-- ingestão e não muda de conteúdo entre ingestões.
with
    versionado as (
        select
            "idCompra" as id_compra,
            "idItemCompra" as id_item_compra,
            "forma",
            "modalidade",
            "criterioJulgamento" as criterio_julgamento,
            "numeroItemCompra" as numero_item_compra,
            "descricaoItem" as descricao_item,
            "codigoItemCatalogo" as codigo_item_catalogo,
            "nomeUnidadeMedida" as nome_unidade_medida,
            "siglaUnidadeMedida" as sigla_unidade_medida,
            "quantidade",
            "precoUnitario" as preco_unitario,
            "percentualMaiorDesconto" as percentual_maior_desconto,
            "niFornecedor" as ni_fornecedor,
            "nomeFornecedor" as nome_fornecedor,
            "codigoUasg" as codigo_uasg,
            "nomeUasg" as nome_uasg,
            "codigoMunicipio" as codigo_municipio,
            "municipio",
            "estado",
            "codigoOrgao" as codigo_orgao,
            "nomeOrgao" as nome_orgao,
            "poder",
            "esfera",
            "dataCompra" as data_compra,
            "dataHoraAtualizacaoCompra" as data_hora_atualizacao_compra,
            "dataHoraAtualizacaoItem" as data_hora_atualizacao_item,
            "dataResultado" as data_resultado,
            "dataHoraAtualizacaoUasg" as data_hora_atualizacao_uasg,
            "objetoCompra" as objeto_compra,
            "descricaoDetalhadaItem" as descricao_detalhada_item,
            "dataAtualizacaoFato" as data_atualizacao_fato,
            dt_ingest,
            row_number() over (partition by "idItemCompra" order by dt_ingest desc) as nu_versao
        from {{ ref("pesquisa_preco_servico") }}
        where "idItemCompra" is not null
    )

select
    id_compra,
    id_item_compra,
    forma,
    modalidade,
    criterio_julgamento,
    numero_item_compra,
    descricao_item,
    codigo_item_catalogo,
    nome_unidade_medida,
    sigla_unidade_medida,
    quantidade,
    preco_unitario,
    percentual_maior_desconto,
    ni_fornecedor,
    nome_fornecedor,
    codigo_uasg,
    nome_uasg,
    codigo_municipio,
    municipio,
    estado,
    codigo_orgao,
    nome_orgao,
    poder,
    esfera,
    data_compra,
    data_hora_atualizacao_compra,
    data_hora_atualizacao_item,
    data_resultado,
    data_hora_atualizacao_uasg,
    objeto_compra,
    descricao_detalhada_item,
    data_atualizacao_fato,
    dt_ingest
from versionado
where nu_versao = 1
