-- Tabela 002_slv_fornecedores.fornecedor_linha_fornecimento (ADR-0010, ADR-0023): uma linha de
-- fornecimento por linha, aberta da lista linhasFornecimento (JSON) da Bronze, na versão mais
-- recente de cada cnpj, sem histórico. A versão é escolhida como no pai (slv_fornecedor): sem cnpj
-- nulo, maior dt_ingest.
-- from_json_strict com esquema explícito: o from_json comum transforma em nulo, sem erro, campo de
-- tipo divergente, campo ausente ou chave com outra caixa. codigoCatmat e codigoCatser são tipados
-- no esquema como BIGINT, o tipo dos códigos no catálogo: texto não numérico reprova a consulta.
-- Esta Silver abre só uma lista: dois unnest de listas diferentes no mesmo SELECT pareariam o item i
-- de uma com o item i da outra.
with
    bronze as (select cnpj, "linhasFornecimento", dt_ingest from {{ ref("fornecedor") }} where cnpj is not null),

    versionado as (
        select cnpj, "linhasFornecimento", row_number() over (partition by cnpj order by dt_ingest desc) as nu_versao
        from bronze
    ),

    lista as (
        select
            cnpj,
            from_json_strict(
                "linhasFornecimento", '[{"codigoCatmat": "BIGINT", "codigoCatser": "BIGINT", "descricao": "VARCHAR"}]'
            ) as linhas
        from versionado
        where nu_versao = 1
    ),

    aberto as (select cnpj, unnest(linhas) as linha from lista)

select cnpj, linha."codigoCatmat" as codigo_catmat, linha."codigoCatser" as codigo_catser, linha.descricao as descricao
from aberto
