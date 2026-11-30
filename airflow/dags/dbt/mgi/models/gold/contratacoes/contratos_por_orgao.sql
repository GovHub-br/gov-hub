-- Gold: contratos_por_orgao — produto de dados (ADR-0006).
--
-- Cruzamento gerado por `make modelo` a partir das chaves conformadas do
-- catálogo: compras_gov.contratos ⨝ compras_gov.fornecedor.
--
-- PREENCHER: a pergunta de negócio que esta tabela responde, e a regra de
-- cálculo de cada coluna derivada (ADR-0013).
--
-- O cruzamento traz apenas as chaves; as colunas de negócio de cada entidade
-- ficam disponíveis para projetar em: fornecedor.*.
-- ATENÇÃO: o cruzamento com compras_gov.fornecedor usa a ponte nu_ni → nu_cnpj, de confiabilidade total.
--
-- co_orgao vinha do join com a Silver da UASG, que migrou para o ramo DuckDB
-- (slv_uasg, tag duckdb). Esta Gold roda no PostgreSQL pela mgi_transform_dag, e
-- nada ordena as duas DAGs; por isso o join saiu e co_orgao fica nulo, tipado
-- como texto, até contratações migrar. A coluna continua no contrato porque o
-- dataset do Superset, o recorte de acesso e o relatório mensal a usam: com ela
-- nula, o recorte por órgão não devolve linhas.
with
    contratos as (select * from {{ ref("compras_gov", "contratos") }}),
    fornecedor as (select * from {{ ref("compras_gov", "fornecedor") }}),

    cruzado as (
        select contratos.*, cast(null as varchar) as co_orgao, fornecedor.nu_cpf
        from contratos
        -- ponte nu_ni → nu_cnpj (confiabilidade: total)
        -- a derivação só vale onde length(nu_ni) = 14; as demais linhas ficam sem par.
        left join fornecedor on contratos.nu_ni = fornecedor.nu_cnpj
    )

select *
from cruzado
