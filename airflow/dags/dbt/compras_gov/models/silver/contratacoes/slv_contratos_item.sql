-- Tabela 002_slv_contratacoes.contratos_item: o schema vem da pasta (ADR-0010) e a tabela é
-- o nome do modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). É a mesma tabela
-- física da Silver legada que lia a raw relacional. Database, materialização e a tag
-- `duckdb` vêm de dbt_project.yml.
-- Silver tratada: a Bronze acumula uma linha por item a cada ingestão; aqui fica a de maior
-- dt_ingest de cada unidade gestora, número de contrato, fornecedor e número do item.
-- Colunas e tipos da Bronze, só renomeados para snake_case. Sem desempate no row_number:
-- nos dados observados, cada chave aparece uma vez por ingestão. O indicador de exclusão
-- do item fica como atributo, sem filtro. Sem chave conformada: ela ainda não funciona no
-- DuckDB (AGENTS.md, "Novo modelo dbt"), e quem reativar a Gold conforma lá.
with
    versionado as (
        select
            "codigoOrgao" as codigo_orgao,
            "codigoUnidadeGestora" as codigo_unidade_gestora,
            "codigoUnidadeGestoraOrigemContrato" as codigo_unidade_gestora_origem_contrato,
            "codigoUnidadeRealizadoraCompra" as codigo_unidade_realizadora_compra,
            "codigoModalidadeCompra" as codigo_modalidade_compra,
            "numeroContrato" as numero_contrato,
            "niFornecedor" as ni_fornecedor,
            "nomeRazaoSocialFornecedor" as nome_razao_social_fornecedor,
            "processo" as processo,
            "dataVigenciaInicial" as data_vigencia_inicial,
            "dataVigenciaFinal" as data_vigencia_final,
            "valorGlobal" as valor_global,
            "tipoItem" as tipo_item,
            "codigoItem" as codigo_item,
            -- Nome corrigido em relação à fonte, que grava descricaoIitem.
            "descricaoIitem" as descricao_item,
            "quantidadeItem" as quantidade_item,
            "valorUnitarioItem" as valor_unitario_item,
            "valorTotalItem" as valor_total_item,
            "dataHoraInclusao" as data_hora_inclusao,
            "numeroControlePncpContrato" as numero_controle_pncp_contrato,
            "idCompra" as id_compra,
            "dataHoraExclusaoContrato" as data_hora_exclusao_contrato,
            "contratoExcluido" as contrato_excluido,
            "nomeOrgao" as nome_orgao,
            "nomeUnidadeGestora" as nome_unidade_gestora,
            "nomeUnidadeGestoraOrigemContrato" as nome_unidade_gestora_origem_contrato,
            "nomeUnidadeRealizadoraCompra" as nome_unidade_realizadora_compra,
            "nomeModalidadeCompra" as nome_modalidade_compra,
            "numeroCompra" as numero_compra,
            "dataHoraExclusaoItem" as data_hora_exclusao_item,
            "contratoItemExcluido" as contrato_item_excluido,
            "numeroItem" as numero_item,
            "esfera" as esfera,
            "poder" as poder,
            "numeroControlePncpCompra" as numero_controle_pncp_compra,
            dt_ingest,
            row_number() over (
                partition by "codigoUnidadeGestora", "numeroContrato", "niFornecedor", "numeroItem"
                order by dt_ingest desc
            ) as nu_versao
        from {{ ref("contratos_item") }}
        where
            "codigoUnidadeGestora" is not null
            and "numeroContrato" is not null
            and "niFornecedor" is not null
            and "numeroItem" is not null
    )

select
    codigo_orgao,
    codigo_unidade_gestora,
    codigo_unidade_gestora_origem_contrato,
    codigo_unidade_realizadora_compra,
    codigo_modalidade_compra,
    numero_contrato,
    ni_fornecedor,
    nome_razao_social_fornecedor,
    processo,
    data_vigencia_inicial,
    data_vigencia_final,
    valor_global,
    tipo_item,
    codigo_item,
    descricao_item,
    quantidade_item,
    valor_unitario_item,
    valor_total_item,
    data_hora_inclusao,
    numero_controle_pncp_contrato,
    id_compra,
    data_hora_exclusao_contrato,
    contrato_excluido,
    nome_orgao,
    nome_unidade_gestora,
    nome_unidade_gestora_origem_contrato,
    nome_unidade_realizadora_compra,
    nome_modalidade_compra,
    numero_compra,
    data_hora_exclusao_item,
    contrato_item_excluido,
    numero_item,
    esfera,
    poder,
    numero_controle_pncp_compra,
    dt_ingest
from versionado
where nu_versao = 1
