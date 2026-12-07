-- Schema derivado da pasta (002_slv_organizacional, ADR-0010); database, materialização e a
-- tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: um registro por UASG. A Bronze acumula uma linha por ingestão,
-- então mantém-se a mais recente de cada código (dt_ingest). As colunas da Bronze
-- seguem com os mesmos tipos, só renomeadas para snake_case, mais as chaves
-- conformadas co_uasg e co_orgao (ADR-0017): co_uasg identifica a UASG, e co_orgao
-- liga a UASG ao órgão (slv_orgao).
with
    bronze as (select * from {{ ref("uasg") }}),

    conformado as (
        select
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUasg"') }} as co_uasg,
            {{ gov_bricks.chave_conformada("co_orgao", '"codigoOrgao"') }} as co_orgao,
            "codigoUasg" as codigo_uasg,
            "nomeUasg" as nome_uasg,
            "usoSisg" as uso_sisg,
            "adesaoSiasg" as adesao_siasg,
            "siglaUf" as sigla_uf,
            "codigoMunicipio" as codigo_municipio,
            "codigoMunicipioIbge" as codigo_municipio_ibge,
            "nomeMunicipioIbge" as nome_municipio_ibge,
            "codigoUnidadePolo" as codigo_unidade_polo,
            "nomeUnidadePolo" as nome_unidade_polo,
            "codigoUnidadeEspelho" as codigo_unidade_espelho,
            "nomeUnidadeEspelho" as nome_unidade_espelho,
            "uasgCadastradora" as uasg_cadastradora,
            "cnpjCpfUasg" as cnpj_cpf_uasg,
            "codigoOrgao" as codigo_orgao,
            "cnpjCpfOrgao" as cnpj_cpf_orgao,
            "cnpjCpfOrgaoVinculado" as cnpj_cpf_orgao_vinculado,
            "cnpjCpfOrgaoSuperior" as cnpj_cpf_orgao_superior,
            "codigoSiorg" as codigo_siorg,
            "statusUasg" as status_uasg,
            "dataImplantacaoSidec" as data_implantacao_sidec,
            "dataHoraMovimento" as data_hora_movimento,
            dt_ingest
        from bronze
    ),

    versionado as (
        select conformado.*, row_number() over (partition by co_uasg order by dt_ingest desc) as nu_versao
        from conformado
        -- Filtra a chave já normalizada, não a coluna crua: um código sem dígitos
        -- vira co_uasg nulo e quebraria o not_null.
        where co_uasg is not null
    )

select
    co_uasg,
    co_orgao,
    codigo_uasg,
    nome_uasg,
    uso_sisg,
    adesao_siasg,
    sigla_uf,
    codigo_municipio,
    codigo_municipio_ibge,
    nome_municipio_ibge,
    codigo_unidade_polo,
    nome_unidade_polo,
    codigo_unidade_espelho,
    nome_unidade_espelho,
    uasg_cadastradora,
    cnpj_cpf_uasg,
    codigo_orgao,
    cnpj_cpf_orgao,
    cnpj_cpf_orgao_vinculado,
    cnpj_cpf_orgao_superior,
    codigo_siorg,
    status_uasg,
    data_implantacao_sidec,
    data_hora_movimento,
    dt_ingest
from versionado
where nu_versao = 1
