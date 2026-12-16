-- Tabela 002_slv_arp.arp_empenhos_saldo (schema da pasta, ADR-0010; tabela sem a sigla
-- `slv_`, ADR-0023). Database, materialização e a tag `duckdb` vêm de dbt_project.yml.
-- Silver tratada: uma linha por (numero_ata_registro_preco, co_uasg, numero_item,
-- unidade), a da ingestão mais recente. A chave natural é limpa (nenhuma repetição
-- dentro de uma mesma ingestão), então dt_ingest basta para desempatar. As colunas da
-- Bronze seguem com os mesmos tipos, só renomeadas para snake_case, mais duas chaves
-- conformadas de UASG (ADR-0017): co_uasg, a gerenciadora da ata, e co_uasg_unidade, a
-- unidade cujo empenho a linha descreve.
--
-- co_uasg_unidade fica fora do catálogo, que mapeia uma coluna por chave em cada
-- entidade, e a co_uasg já é a gerenciadora. unidade vem como "160362 - NOME": o
-- código é extraído ANTES de normalizar, porque a chave_conformada guarda todos os
-- dígitos do texto ("160362 - 3 BATALHAO" viraria 1603623, sem erro). Fora do formato
-- "6 dígitos - nome" a extração devolve nulo, para uma mudança na API aparecer como
-- chave ausente e não como chave errada.
with
    bronze as (select * from {{ ref("arp_empenhos_saldo") }}),

    extraido as (
        select bronze.*, nullif(regexp_replace("unidade", '^([0-9]{6}) - .*$', '\1'), "unidade") as codigo_unidade
        from bronze
    ),

    conformado as (
        select
            "numeroAtaRegistroPreco" as numero_ata_registro_preco,
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUnidadeGerenciadora"') }} as co_uasg,
            "numeroItem" as numero_item,
            "unidade" as unidade,
            {{ gov_bricks.chave_conformada("co_uasg", "codigo_unidade") }} as co_uasg_unidade,
            "codigoUnidadeGerenciadora" as codigo_unidade_gerenciadora,
            "tipo" as tipo,
            "quantidadeRegistrada" as quantidade_registrada,
            "quantidadeEmpenhada" as quantidade_empenhada,
            "saldoEmpenho" as saldo_empenho,
            -- Quase sempre nula: sem nenhum arquivo preenchido, o Parquet a tipa como
            -- inteiro; com um, o DuckDB a lê como texto. O cast fixa texto nos dois
            -- casos, como a data_hora_inclusao das outras entidades da ARP, até o
            -- ADR-0016 tipar na origem.
            cast("dataHoraInclusao" as varchar) as data_hora_inclusao,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            dt_ingest
        from extraido
    ),

    versionado as (
        select
            conformado.*,
            row_number() over (
                partition by numero_ata_registro_preco, co_uasg, numero_item, unidade order by dt_ingest desc
            ) as nu_versao
        from conformado
        -- Filtra a chave conformada, não a coluna crua: um código sem dígitos vira
        -- nulo na normalização.
        where
            numero_ata_registro_preco is not null
            and co_uasg is not null
            and numero_item is not null
            and unidade is not null
    )

select
    numero_ata_registro_preco,
    co_uasg,
    numero_item,
    unidade,
    co_uasg_unidade,
    codigo_unidade_gerenciadora,
    tipo,
    quantidade_registrada,
    quantidade_empenhada,
    saldo_empenho,
    data_hora_inclusao,
    data_hora_atualizacao,
    dt_ingest
from versionado
where nu_versao = 1
