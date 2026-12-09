-- Tabela 002_slv_fornecedores.fornecedor_pf (ADR-0010, ADR-0023): fornecedores pessoa física, a
-- versão mais recente de cada pessoa (maior dt_ingest), sem histórico. Pessoa física é a linha sem
-- cnpj e com cpf; a linha sem nenhum documento fica só na Bronze. A pessoa é identificada por (cpf,
-- nomeRazaoSocialFornecedor), porque o cpf vem mascarado na fonte e não a identifica sozinho: duas
-- pessoas com a mesma máscara e o mesmo nome viram uma linha. A linha sem nome sai antes da
-- deduplicação, como a sem cpf, para a chave não ter nulo.
-- Ficam de fora cnpj, nulo em toda pessoa física; as colunas de pessoa jurídica (nome fantasia, CNAE,
-- natureza jurídica e porte), que não vêm preenchidas em pessoa física (observado nos dados locais);
-- e as listas socios e linhasFornecimento, que continuam em JSON na Bronze.
with
    bronze as (
        select
            ativo,
            cpf,
            "nomeRazaoSocialFornecedor",
            "ufSigla",
            "nomeMunicipio",
            "statusHabilitacaoGeral",
            email,
            telefone,
            dt_ingest
        from {{ ref("fornecedor") }}
        where cnpj is null and cpf is not null and "nomeRazaoSocialFornecedor" is not null
    ),

    versionado as (
        select
            bronze.*,
            row_number() over (partition by cpf, "nomeRazaoSocialFornecedor" order by dt_ingest desc) as nu_versao
        from bronze
    )

select
    ativo,
    cpf,
    "nomeRazaoSocialFornecedor" as nome_razao_social_fornecedor,
    "ufSigla" as uf_sigla,
    "nomeMunicipio" as nome_municipio,
    "statusHabilitacaoGeral" as status_habilitacao_geral,
    email,
    telefone,
    dt_ingest
from versionado
where nu_versao = 1
