-- Tabela 002_slv_arp.arp_adesoes_item (schema da pasta, ADR-0010; tabela sem a sigla
-- `slv_`, ADR-0023). Database, materialização e a tag `duckdb` vêm de dbt_project.yml.
-- Silver tratada: uma linha por adesão, (numero_ata_registro_preco, co_uasg,
-- numero_item, unidade_nao_participante, data_aprovacao_analise), a da ingestão mais
-- recente. A data entra na chave porque a mesma unidade adere ao mesmo item em datas e
-- quantidades diferentes; ela pode ser nula, e essas linhas ficam (o row_number
-- agrupa as datas nulas juntas). As colunas da Bronze seguem com os mesmos tipos, só
-- renomeadas para snake_case, mais duas chaves conformadas de UASG (ADR-0017): co_uasg,
-- a gerenciadora da ata, e co_uasg_unidade, a unidade que aderiu.
--
-- co_uasg_unidade fica fora do catálogo, que mapeia uma coluna por chave em cada
-- entidade. unidadeNaoParticipante vem como "156059 - NOME": o código é extraído ANTES
-- de normalizar, porque a chave_conformada guarda todos os dígitos do texto, inclusive
-- os do nome. Fora do formato "6 dígitos - nome" a extração devolve nulo.
with
    bronze as (select * from {{ ref("arp_adesoes_item") }}),

    extraido as (
        select
            bronze.*,
            nullif(
                regexp_replace("unidadeNaoParticipante", '^([0-9]{6}) - .*$', '\1'), "unidadeNaoParticipante"
            ) as codigo_unidade
        from bronze
    ),

    conformado as (
        select
            "numeroAtaRegistroPreco" as numero_ata_registro_preco,
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUnidadeGerenciadora"') }} as co_uasg,
            "numeroItem" as numero_item,
            "unidadeNaoParticipante" as unidade_nao_participante,
            {{ gov_bricks.chave_conformada("co_uasg", "codigo_unidade") }} as co_uasg_unidade,
            "dataAprovacaoAnalise" as data_aprovacao_analise,
            "codigoUnidadeGerenciadora" as codigo_unidade_gerenciadora,
            "numeroAta" as numero_ata,
            "unidadeGerenciadora" as unidade_gerenciadora,
            "quantidadeAprovadaAdesao" as quantidade_aprovada_adesao,
            dt_ingest
        from extraido
    ),

    versionado as (
        select
            conformado.*,
            row_number() over (
                partition by
                    numero_ata_registro_preco, co_uasg, numero_item, unidade_nao_participante, data_aprovacao_analise
                order by dt_ingest desc
            ) as nu_versao
        from conformado
        -- data_aprovacao_analise fica de fora do filtro: as adesões sem data são
        -- mantidas.
        where
            numero_ata_registro_preco is not null
            and co_uasg is not null
            and numero_item is not null
            and unidade_nao_participante is not null
    )

select
    numero_ata_registro_preco,
    co_uasg,
    numero_item,
    unidade_nao_participante,
    co_uasg_unidade,
    data_aprovacao_analise,
    codigo_unidade_gerenciadora,
    numero_ata,
    unidade_gerenciadora,
    quantidade_aprovada_adesao,
    dt_ingest
from versionado
where nu_versao = 1
