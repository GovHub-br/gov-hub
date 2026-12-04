-- Tabela 002_slv_contratacoes.itens_contratacoes: o schema vem da pasta (ADR-0010) e a
-- tabela é o nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database,
-- materialização e a tag `duckdb` (por modelo, porque as Silvers legadas contratos e
-- contratos_item dividem a pasta e seguem no PostgreSQL) vêm de dbt_project.yml.
-- Silver tratada: fica uma linha por item da contratação no PNCP (numeroControlePNCPCompra
-- e numeroItemPncp), a versão mais recente. A ordem começa por dataAtualizacaoPncp, e não
-- por dt_ingest, porque a API devolve duas versões do mesmo item na mesma ingestão (antes
-- e depois do resultado) e o dt_ingest é carimbado por página: a versão antiga pode vir
-- numa página gravada depois. O dt_ingest só desempata versões com a mesma
-- dataAtualizacaoPncp, um texto AAAA-MM-DDTHH:MM:SS que ordena como data; o nulls last
-- deixa explícito que uma versão sem data não vence. A chave não é o idCompraItem: o mesmo
-- idCompraItem aparece em duas contratações do PNCP. Colunas e tipos da Bronze, só
-- renomeados para snake_case, na ordem do Parquet.
with
    versionado as (
        select
            "idCompra" as id_compra,
            "idCompraItem" as id_compra_item,
            "idContratacaoPNCP" as id_contratacao_pncp,
            "unidadeOrgaoCodigoUnidade" as unidade_orgao_codigo_unidade,
            "orgaoEntidadeCnpj" as orgao_entidade_cnpj,
            "numeroItemPncp" as numero_item_pncp,
            "numeroItemCompra" as numero_item_compra,
            "numeroGrupo" as numero_grupo,
            "descricaoResumida" as descricao_resumida,
            "materialOuServico" as material_ou_servico,
            "materialOuServicoNome" as material_ou_servico_nome,
            "codigoClasse" as codigo_classe,
            "codigoGrupo" as codigo_grupo,
            "codItemCatalogo" as cod_item_catalogo,
            -- Única exceção ao snake_case automático: a fonte grava o nome todo em
            -- minúsculas, e o snake_case o manteria colado.
            "descricaodetalhada" as descricao_detalhada,
            "unidadeMedida" as unidade_medida,
            "orcamentoSigiloso" as orcamento_sigiloso,
            "itemCategoriaIdPncp" as item_categoria_id_pncp,
            "itemCategoriaNome" as item_categoria_nome,
            "criterioJulgamentoIdPncp" as criterio_julgamento_id_pncp,
            "criterioJulgamentoNome" as criterio_julgamento_nome,
            "situacaoCompraItem" as situacao_compra_item,
            "situacaoCompraItemNome" as situacao_compra_item_nome,
            "tipoBeneficio" as tipo_beneficio,
            "tipoBeneficioNome" as tipo_beneficio_nome,
            "incentivoProdutivoBasico" as incentivo_produtivo_basico,
            "quantidade",
            "valorUnitarioEstimado" as valor_unitario_estimado,
            "valorTotal" as valor_total,
            "temResultado" as tem_resultado,
            "codFornecedor" as cod_fornecedor,
            "nomeFornecedor" as nome_fornecedor,
            "quantidadeResultado" as quantidade_resultado,
            "valorUnitarioResultado" as valor_unitario_resultado,
            "valorTotalResultado" as valor_total_resultado,
            "dataInclusaoPncp" as data_inclusao_pncp,
            "dataAtualizacaoPncp" as data_atualizacao_pncp,
            "dataResultado" as data_resultado,
            "margemPreferenciaNormal" as margem_preferencia_normal,
            "percentualMargemPreferenciaNormal" as percentual_margem_preferencia_normal,
            "margemPreferenciaAdicional" as margem_preferencia_adicional,
            "percentualMargemPreferenciaAdicional" as percentual_margem_preferencia_adicional,
            "codigoNCM" as codigo_ncm,
            "descricaoNCM" as descricao_ncm,
            "numeroControlePNCPCompra" as numero_controle_pncp_compra,
            "codigoPdm" as codigo_pdm,
            "nomePdm" as nome_pdm,
            dt_ingest,
            row_number() over (
                partition by "numeroControlePNCPCompra", "numeroItemPncp"
                order by "dataAtualizacaoPncp" desc nulls last, dt_ingest desc
            ) as nu_versao
        from {{ ref("itens_contratacoes") }}
        where "numeroControlePNCPCompra" is not null and "numeroItemPncp" is not null
    )

select
    id_compra,
    id_compra_item,
    id_contratacao_pncp,
    unidade_orgao_codigo_unidade,
    orgao_entidade_cnpj,
    numero_item_pncp,
    numero_item_compra,
    numero_grupo,
    descricao_resumida,
    material_ou_servico,
    material_ou_servico_nome,
    codigo_classe,
    codigo_grupo,
    cod_item_catalogo,
    descricao_detalhada,
    unidade_medida,
    orcamento_sigiloso,
    item_categoria_id_pncp,
    item_categoria_nome,
    criterio_julgamento_id_pncp,
    criterio_julgamento_nome,
    situacao_compra_item,
    situacao_compra_item_nome,
    tipo_beneficio,
    tipo_beneficio_nome,
    incentivo_produtivo_basico,
    quantidade,
    valor_unitario_estimado,
    valor_total,
    tem_resultado,
    cod_fornecedor,
    nome_fornecedor,
    quantidade_resultado,
    valor_unitario_resultado,
    valor_total_resultado,
    data_inclusao_pncp,
    data_atualizacao_pncp,
    data_resultado,
    margem_preferencia_normal,
    percentual_margem_preferencia_normal,
    margem_preferencia_adicional,
    percentual_margem_preferencia_adicional,
    codigo_ncm,
    descricao_ncm,
    numero_controle_pncp_compra,
    codigo_pdm,
    nome_pdm,
    dt_ingest
from versionado
where nu_versao = 1
