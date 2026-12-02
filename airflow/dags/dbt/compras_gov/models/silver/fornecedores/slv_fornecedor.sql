-- Tabela 002_slv_fornecedores.fornecedor (ADR-0010, ADR-0023): a versão mais recente de cada
-- cnpj (maior dt_ingest), sem histórico. Só pessoa jurídica: a linha sem cnpj (pessoa física ou
-- sem documento) sai antes da deduplicação. Ficam de fora as listas socios e linhasFornecimento,
-- que continuam em JSON na Bronze, e cpf, que não vem preenchido em nenhuma linha com cnpj
-- (observado nos dados locais).
-- Tipagem (ADR-0006): codigo_cnae volta a texto de 7 dígitos, porque a fonte manda inteiro e perde
-- o zero à esquerda; status_habilitacao_geral vira booleano. Valor fora do esperado reprova o modelo
-- por error() (DuckDB), que não repete o valor na mensagem, em vez de virar nulo.
with
    bronze as (
        select
            ativo,
            cnpj,
            "nomeRazaoSocialFornecedor",
            "nomeFantasia",
            "ufSigla",
            "nomeMunicipio",
            "codigoCnae",
            "nomeCnae",
            "naturezaJuridicaCodigoRFB",
            "naturezaJuridicaNome",
            "porteEmpresaId",
            "porteEmpresaNome",
            "statusHabilitacaoGeral",
            email,
            telefone,
            dt_ingest
        from {{ ref("fornecedor") }}
        where cnpj is not null
    ),

    versionado as (
        select bronze.*, row_number() over (partition by cnpj order by dt_ingest desc) as nu_versao from bronze
    )

select
    ativo,
    cnpj,
    "nomeRazaoSocialFornecedor" as nome_razao_social_fornecedor,
    "nomeFantasia" as nome_fantasia,
    "ufSigla" as uf_sigla,
    "nomeMunicipio" as nome_municipio,
    case
        when "codigoCnae" not between 0 and 9999999
        then error('codigo_cnae negativo ou com mais de 7 digitos')
        else lpad(cast("codigoCnae" as varchar), 7, '0')
    end as codigo_cnae,
    "nomeCnae" as nome_cnae,
    "naturezaJuridicaCodigoRFB" as natureza_juridica_codigo_rfb,
    "naturezaJuridicaNome" as natureza_juridica_nome,
    "porteEmpresaId" as porte_empresa_id,
    "porteEmpresaNome" as porte_empresa_nome,
    case
        when "statusHabilitacaoGeral" is null
        then null
        when "statusHabilitacaoGeral" = 'Sim'
        then true
        when "statusHabilitacaoGeral" = 'Não'
        then false
        else error('status_habilitacao_geral diferente de Sim e Não')
    end as status_habilitacao_geral,
    email,
    telefone,
    dt_ingest
from versionado
where nu_versao = 1
