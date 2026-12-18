-- Tabela 002_slv_arp.arp_adesoes_item (schema da pasta, ADR-0010; tabela sem a sigla
-- `slv_`, ADR-0023). Database, materialização e a tag `duckdb` vêm de dbt_project.yml.
-- Silver tratada: as adesões da ingestão mais recente de cada (numero_ata_registro_preco,
-- co_uasg, numero_item, unidade_nao_participante, data_aprovacao_analise). A data entra
-- na chave porque a mesma unidade adere ao mesmo item em datas e quantidades
-- diferentes; ela pode ser nula, e essas linhas ficam.
--
-- Recorte por ingestão, não row_number: se a chave se repetir dentro de uma mesma
-- ingestão (o caso provável é a data nula, que o partition by agrupa num balde só),
-- todas as linhas ficam, porque escolher uma descartaria quantidade_aprovada_adesao,
-- que é medida, e mudaria a soma sem aviso. qt_linhas_mesma_chave_na_ingestao deixa a
-- repetição visível para a Gold, como a qt_linhas_iguais_na_ingestao da
-- slv_arp_unidades_item. Nos dados locais (dezembro de 2026) ela é sempre 1.
--
-- As colunas da Bronze seguem com os mesmos tipos, só renomeadas para snake_case, mais
-- duas chaves conformadas de UASG (ADR-0017): co_uasg, a gerenciadora da ata, e
-- co_uasg_unidade, a unidade que aderiu.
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

    recortado as (
        select
            conformado.*,
            max(dt_ingest) over (
                partition by
                    numero_ata_registro_preco, co_uasg, numero_item, unidade_nao_participante, data_aprovacao_analise
            ) as dt_ingest_mais_recente
        from conformado
        -- data_aprovacao_analise fica de fora do filtro: as adesões sem data são
        -- mantidas.
        where
            numero_ata_registro_preco is not null
            and co_uasg is not null
            and numero_item is not null
            and unidade_nao_participante is not null
    ),

    contado as (
        select
            recortado.*,
            -- Linhas com a mesma chave nesta ingestão, ela inclusa. partition by trata
            -- nulos como iguais, que é o que se quer para a data. integer, como a
            -- qt_linhas_iguais_na_ingestao da slv_arp_unidades_item.
            cast(
                count(*) over (
                    partition by
                        numero_ata_registro_preco,
                        co_uasg,
                        numero_item,
                        unidade_nao_participante,
                        data_aprovacao_analise,
                        dt_ingest
                ) as integer
            ) as qt_linhas_mesma_chave_na_ingestao
        from recortado
        where dt_ingest = dt_ingest_mais_recente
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
    qt_linhas_mesma_chave_na_ingestao,
    dt_ingest
from contado
