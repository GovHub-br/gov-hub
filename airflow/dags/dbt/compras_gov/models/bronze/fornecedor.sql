-- Bronze de compras_gov.fornecedor (ADR-0022), com uma exceção à receita: socios e
-- linhasFornecimento chegam da raw como STRUCT[], e o DuckDB não grava STRUCT no PostgreSQL
-- anexado ("Composite types in Postgres must be named"). O cast ::json grava as duas listas
-- como JSON, com todos os campos e valores, e funciona com a raw em STRUCT, mista (STRUCT e
-- texto JSON) ou só em texto JSON; to_json faria escape duplo sobre o texto.
select * replace (socios::json as socios, "linhasFornecimento"::json as "linhasFornecimento")
from ({{ gov_bricks.bronze_parquet() }})
