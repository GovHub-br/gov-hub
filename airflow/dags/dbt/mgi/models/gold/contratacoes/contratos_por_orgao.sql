-- Gold: contratos_por_orgao — produto de dados (ADR-0006).
--
-- Cruzamento gerado por `make modelo` a partir das chaves conformadas do
-- catálogo: compras_gov.contratos.
--
-- PREENCHER: a pergunta de negócio que esta tabela responde, e a regra de
-- cálculo de cada coluna derivada (ADR-0013).
--
--
-- co_orgao vinha do join com a Silver da UASG, que migrou para o ramo DuckDB
-- (slv_uasg, tag duckdb). Esta Gold roda no PostgreSQL pela mgi_transform_dag, e
-- nada ordena as duas DAGs; por isso o join saiu e co_orgao fica nulo, tipado
-- como texto, até contratações migrar. A coluna continua no contrato porque o
-- dataset do Superset, o recorte de acesso e o relatório mensal a usam: com ela
-- nula, o recorte por órgão não devolve linhas.
with
    contratos as (select * from {{ ref("compras_gov", "contratos") }}),

    cruzado as (select contratos.*, cast(null as varchar) as co_orgao from contratos)

select *
from cruzado
