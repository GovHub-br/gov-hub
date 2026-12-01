-- Tabela 002_slv_pesquisa_preco.pesquisa_preco_material: o schema vem da pasta (ADR-0010) e
-- a tabela é o nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: a Bronze acumula uma linha por registro a cada ingestão em que ele é
-- retornado; aqui fica a de maior dt_ingest de cada idItemCompra (não confundir com
-- idCompraItem, outra coluna). Colunas e tipos da Bronze, só renomeados para snake_case;
-- nenhum valor é somado nem recalculado. Sem desempate no row_number: nos dados
-- observados, cada idItemCompra aparece uma vez por ingestão e não muda de conteúdo entre
-- ingestões. nomeUnidadeMedida vem nula em todos os lotes observados: o Parquet a grava
-- como Null e o union_by_name da Bronze a lê como INTEGER. siglaUnidadeMedida vem toda
-- nula em parte dos lotes, e a união a resolve para VARCHAR.
with
    versionado as (
        select
            "idCompra" as id_compra,
            "dataCompra" as data_compra,
            "forma",
            "modalidade",
            "dataHoraAtualizacaoCompra" as data_hora_atualizacao_compra,
            "idItemCompra" as id_item_compra,
            "numeroItemCompra" as numero_item_compra,
            "niFornecedor" as ni_fornecedor,
            "codigoItemCatalogo" as codigo_item_catalogo,
            "quantidade",
            "precoUnitario" as preco_unitario,
            "descricaoItem" as descricao_item,
            "siglaUnidadeFornecimento" as sigla_unidade_fornecimento,
            "nomeUnidadeFornecimento" as nome_unidade_fornecimento,
            "capacidadeUnidadeFornecimento" as capacidade_unidade_fornecimento,
            "siglaUnidadeMedida" as sigla_unidade_medida,
            "nomeUnidadeMedida" as nome_unidade_medida,
            "criterioJulgamento" as criterio_julgamento,
            "percentualMaiorDesconto" as percentual_maior_desconto,
            "nomeFornecedor" as nome_fornecedor,
            "marca",
            "dataResultado" as data_resultado,
            "dataHoraAtualizacaoItem" as data_hora_atualizacao_item,
            "codigoUasg" as codigo_uasg,
            "nomeUasg" as nome_uasg,
            "codigoOrgao" as codigo_orgao,
            "nomeOrgao" as nome_orgao,
            "estado",
            "codigoMunicipio" as codigo_municipio,
            "municipio",
            "poder",
            "esfera",
            "dataHoraAtualizacaoUasg" as data_hora_atualizacao_uasg,
            "codigoClasse" as codigo_classe,
            "nomeClasse" as nome_classe,
            "idCompraItem" as id_compra_item,
            "objetoCompra" as objeto_compra,
            "descricaoDetalhadaItem" as descricao_detalhada_item,
            "dataAtualizacaoFato" as data_atualizacao_fato,
            "codigoPdm" as codigo_pdm,
            "nomePdm" as nome_pdm,
            dt_ingest,
            row_number() over (partition by "idItemCompra" order by dt_ingest desc) as nu_versao
        from {{ ref("pesquisa_preco_material") }}
        where "idItemCompra" is not null
    )

select
    id_compra,
    data_compra,
    forma,
    modalidade,
    data_hora_atualizacao_compra,
    id_item_compra,
    numero_item_compra,
    ni_fornecedor,
    codigo_item_catalogo,
    quantidade,
    preco_unitario,
    descricao_item,
    sigla_unidade_fornecimento,
    nome_unidade_fornecimento,
    capacidade_unidade_fornecimento,
    sigla_unidade_medida,
    nome_unidade_medida,
    criterio_julgamento,
    percentual_maior_desconto,
    nome_fornecedor,
    marca,
    data_resultado,
    data_hora_atualizacao_item,
    codigo_uasg,
    nome_uasg,
    codigo_orgao,
    nome_orgao,
    estado,
    codigo_municipio,
    municipio,
    poder,
    esfera,
    data_hora_atualizacao_uasg,
    codigo_classe,
    nome_classe,
    id_compra_item,
    objeto_compra,
    descricao_detalhada_item,
    data_atualizacao_fato,
    codigo_pdm,
    nome_pdm,
    dt_ingest
from versionado
where nu_versao = 1
