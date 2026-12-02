-- Tabela 002_slv_contratacoes.contratos: o schema vem da pasta (ADR-0010) e a tabela é o
-- nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). É a mesma tabela
-- física da Silver legada que lia a raw relacional. Database e materialização vêm de
-- dbt_project.yml, e a tag `duckdb` também, mas por modelo: a contratos_item legada
-- continua nesta pasta e lê um source relacional no PostgreSQL.
-- Silver tratada: a Bronze acumula uma linha por contrato a cada ingestão; aqui fica a de
-- maior dt_ingest de cada unidade gestora, número de contrato e fornecedor. Colunas e
-- tipos da Bronze, só renomeados para snake_case, salvo os casts do select final. Sem
-- desempate no row_number: nos dados observados, cada chave aparece uma vez por ingestão.
-- Sem chave conformada: ela ainda não funciona no DuckDB (AGENTS.md, "Novo modelo dbt"), e
-- quem reativar a Gold conforma lá. Nos lotes em que uma coluna vem toda nula, o Parquet a
-- grava como INT32 e o union_by_name da Bronze a lê como INTEGER, até que algum lote a
-- preencha. O cast explícito mantém estável o tipo dessas colunas na Silver.
with
    versionado as (
        select
            "codigoOrgao" as codigo_orgao,
            "nomeOrgao" as nome_orgao,
            "codigoUnidadeGestora" as codigo_unidade_gestora,
            "nomeUnidadeGestora" as nome_unidade_gestora,
            "codigoUnidadeGestoraOrigemContrato" as codigo_unidade_gestora_origem_contrato,
            "nomeUnidadeGestoraOrigemContrato" as nome_unidade_gestora_origem_contrato,
            "receitaDespesa" as receita_despesa,
            "numeroContrato" as numero_contrato,
            "codigoUnidadeRealizadoraCompra" as codigo_unidade_realizadora_compra,
            "nomeUnidadeRealizadoraCompra" as nome_unidade_realizadora_compra,
            "numeroCompra" as numero_compra,
            "codigoModalidadeCompra" as codigo_modalidade_compra,
            "nomeModalidadeCompra" as nome_modalidade_compra,
            "codigoTipo" as codigo_tipo,
            "nomeTipo" as nome_tipo,
            "codigoCategoria" as codigo_categoria,
            "nomeCategoria" as nome_categoria,
            "codigoSubcategoria" as codigo_subcategoria,
            "nomeSubcategoria" as nome_subcategoria,
            "niFornecedor" as ni_fornecedor,
            "nomeRazaoSocialFornecedor" as nome_razao_social_fornecedor,
            "processo" as processo,
            "objeto" as objeto,
            "informacoesComplementares" as informacoes_complementares,
            "dataVigenciaInicial" as data_vigencia_inicial,
            "dataVigenciaFinal" as data_vigencia_final,
            "valorGlobal" as valor_global,
            "numeroParcelas" as numero_parcelas,
            "valorParcela" as valor_parcela,
            "valorAcumulado" as valor_acumulado,
            "totalDespesasAcessorias" as total_despesas_acessorias,
            "dataHoraInclusao" as data_hora_inclusao,
            "numeroControlePncpContrato" as numero_controle_pncp_contrato,
            "numeroControlePncpCompra" as numero_controle_pncp_compra,
            "idCompra" as id_compra,
            "dataHoraExclusao" as data_hora_exclusao,
            "contratoExcluido" as contrato_excluido,
            "unidadesRequisitantes" as unidades_requisitantes,
            dt_ingest,
            row_number() over (
                partition by "codigoUnidadeGestora", "numeroContrato", "niFornecedor" order by dt_ingest desc
            ) as nu_versao
        from {{ ref("contratos") }}
        where "codigoUnidadeGestora" is not null and "numeroContrato" is not null and "niFornecedor" is not null
    )

select
    codigo_orgao,
    nome_orgao,
    codigo_unidade_gestora,
    nome_unidade_gestora,
    codigo_unidade_gestora_origem_contrato,
    nome_unidade_gestora_origem_contrato,
    receita_despesa,
    numero_contrato,
    codigo_unidade_realizadora_compra,
    nome_unidade_realizadora_compra,
    numero_compra,
    codigo_modalidade_compra,
    nome_modalidade_compra,
    codigo_tipo,
    nome_tipo,
    codigo_categoria,
    nome_categoria,
    cast(codigo_subcategoria as varchar) as codigo_subcategoria,
    cast(nome_subcategoria as varchar) as nome_subcategoria,
    ni_fornecedor,
    nome_razao_social_fornecedor,
    processo,
    objeto,
    informacoes_complementares,
    data_vigencia_inicial,
    data_vigencia_final,
    valor_global,
    numero_parcelas,
    valor_parcela,
    valor_acumulado,
    cast(total_despesas_acessorias as double) as total_despesas_acessorias,
    data_hora_inclusao,
    numero_controle_pncp_contrato,
    numero_controle_pncp_compra,
    id_compra,
    cast(data_hora_exclusao as varchar) as data_hora_exclusao,
    contrato_excluido,
    cast(unidades_requisitantes as varchar) as unidades_requisitantes,
    dt_ingest
from versionado
where nu_versao = 1
