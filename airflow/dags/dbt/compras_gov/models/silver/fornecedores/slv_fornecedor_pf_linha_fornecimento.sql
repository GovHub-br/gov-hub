-- Tabela 002_slv_fornecedores.fornecedor_pf_linha_fornecimento (ADR-0010, ADR-0023): uma linha de
-- fornecimento de pessoa física por linha, aberta da lista linhasFornecimento (JSON) da Bronze, na
-- versão mais recente de cada pessoa, sem histórico. A versão é escolhida como no pai
-- (slv_fornecedor_pf): sem cnpj, com cpf e com nome, maior dt_ingest por (cpf,
-- nomeRazaoSocialFornecedor).
-- from_json_strict com esquema explícito: o from_json comum transforma em nulo, sem erro, campo de
-- tipo divergente, campo ausente ou chave com outra caixa. Os três campos são lidos como VARCHAR, o
-- tipo deles na raw. Esta Silver abre só uma lista: dois unnest de listas diferentes no mesmo SELECT
-- pareariam o item i de uma com o item i da outra.
with
    bronze as (
        select cpf, "nomeRazaoSocialFornecedor", "linhasFornecimento", dt_ingest
        from {{ ref("fornecedor") }}
        where cnpj is null and cpf is not null and "nomeRazaoSocialFornecedor" is not null
    ),

    versionado as (
        select
            cpf,
            "nomeRazaoSocialFornecedor",
            "linhasFornecimento",
            row_number() over (partition by cpf, "nomeRazaoSocialFornecedor" order by dt_ingest desc) as nu_versao
        from bronze
    ),

    lista as (
        select
            cpf,
            "nomeRazaoSocialFornecedor",
            from_json_strict(
                "linhasFornecimento", '[{"codigoCatmat": "VARCHAR", "codigoCatser": "VARCHAR", "descricao": "VARCHAR"}]'
            ) as linhas
        from versionado
        where nu_versao = 1
    ),

    aberto as (select cpf, "nomeRazaoSocialFornecedor", unnest(linhas) as linha from lista)

select
    cpf,
    "nomeRazaoSocialFornecedor" as nome_razao_social_fornecedor,
    linha."codigoCatmat" as codigo_catmat,
    linha."codigoCatser" as codigo_catser,
    linha.descricao as descricao
from aberto
