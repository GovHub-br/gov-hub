-- Tabela 002_slv_arp.arp: o schema vem da pasta (ADR-0010) e a tabela é o nome do
-- modelo sem a sigla `slv_` (generate_alias_name, ADR-0023). Database, materialização e a
-- tag `duckdb` vêm de dbt_project.yml. A tag leva este nó para a
-- duckdb_<orgao>_transform_dag, no target prod_duckdb, porque a Bronze lê Parquet.
-- Silver tratada: uma linha por (numero_ata_registro_preco, id_compra). As colunas da
-- Bronze seguem com os mesmos tipos, só renomeadas para snake_case, mais as chaves
-- conformadas co_uasg e co_orgao (ADR-0017).
--
-- A Bronze acumula uma linha por ingestão, e a API devolve na MESMA resposta várias
-- linhas da mesma ata: a fonte guarda o histórico de lançamentos, e cada exclusão e
-- reinclusão vira uma linha nova, com a antiga marcada ata_excluido. Desempate, nesta
-- ordem: ingestão mais recente; viva antes de excluída; lançamento mais recente
-- (data_hora_inclusao). Ordenar por data_hora_atualizacao primeiro escolheria errado:
-- na linha excluída ela é a data da exclusão, posterior à da linha viva.
with
    bronze as (select * from {{ ref("arp") }}),

    conformado as (
        select
            "numeroAtaRegistroPreco" as numero_ata_registro_preco,
            "idCompra" as id_compra,
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUnidadeGerenciadora"') }} as co_uasg,
            {{ gov_bricks.chave_conformada("co_orgao", '"codigoOrgao"') }} as co_orgao,
            "codigoUnidadeGerenciadora" as codigo_unidade_gerenciadora,
            "nomeUnidadeGerenciadora" as nome_unidade_gerenciadora,
            "codigoOrgao" as codigo_orgao,
            "nomeOrgao" as nome_orgao,
            "linkAtaPNCP" as link_ata_pncp,
            "linkCompraPNCP" as link_compra_pncp,
            "numeroCompra" as numero_compra,
            "anoCompra" as ano_compra,
            "codigoModalidadeCompra" as codigo_modalidade_compra,
            "nomeModalidadeCompra" as nome_modalidade_compra,
            "dataAssinatura" as data_assinatura,
            "dataVigenciaInicial" as data_vigencia_inicial,
            "dataVigenciaFinal" as data_vigencia_final,
            "valorTotal" as valor_total,
            "statusAta" as status_ata,
            "objeto" as objeto,
            "quantidadeItens" as quantidade_itens,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            "dataHoraInclusao" as data_hora_inclusao,
            "dataHoraExclusao" as data_hora_exclusao,
            "ataExcluido" as ata_excluido,
            "numeroControlePncpAta" as numero_controle_pncp_ata,
            "numeroControlePncpCompra" as numero_controle_pncp_compra,
            dt_ingest
        from bronze
        -- A chave não tem coluna conformada: filtra-se a coluna crua, antes do
        -- partition by, para uma linha sem chave não virar um grupo próprio.
        where "numeroAtaRegistroPreco" is not null and "idCompra" is not null
    ),

    versionado as (
        select
            conformado.*,
            row_number() over (
                partition by numero_ata_registro_preco, id_compra
                order by
                    dt_ingest desc,
                    coalesce(ata_excluido, false) asc,
                    data_hora_inclusao desc nulls last,
                    data_hora_atualizacao desc nulls last
            ) as nu_versao,
            -- Linhas vivas da chave na mesma ingestão. Mais de uma marca a escolha
            -- ambígua: a API devolveu dois lançamentos vivos e o desempate ficou
            -- com o mais recente. Fica visível aqui; o tratamento é da Gold.
            -- O cast evita que o sum() do DuckDB (HUGEINT) vire numeric no PostgreSQL.
            cast(
                sum(case when coalesce(ata_excluido, false) then 0 else 1 end) over (
                    partition by numero_ata_registro_preco, id_compra, dt_ingest
                ) as integer
            ) as qt_linhas_vivas_na_ingestao
        from conformado
    )

select
    numero_ata_registro_preco,
    id_compra,
    co_uasg,
    co_orgao,
    codigo_unidade_gerenciadora,
    nome_unidade_gerenciadora,
    codigo_orgao,
    nome_orgao,
    link_ata_pncp,
    link_compra_pncp,
    numero_compra,
    ano_compra,
    codigo_modalidade_compra,
    nome_modalidade_compra,
    data_assinatura,
    data_vigencia_inicial,
    data_vigencia_final,
    valor_total,
    status_ata,
    objeto,
    quantidade_itens,
    data_hora_atualizacao,
    data_hora_inclusao,
    data_hora_exclusao,
    ata_excluido,
    numero_controle_pncp_ata,
    numero_controle_pncp_compra,
    qt_linhas_vivas_na_ingestao,
    dt_ingest
from versionado
where nu_versao = 1
