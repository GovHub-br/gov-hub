-- Tabela 002_slv_arp.arp_item (schema da pasta, ADR-0010; tabela sem a sigla `slv_`,
-- ADR-0023). Database, materialização e a tag `duckdb` vêm de dbt_project.yml.
-- Silver tratada: uma linha por (numero_ata_registro_preco, co_uasg, numero_item,
-- id_compra, ni_fornecedor). As colunas da Bronze seguem com os mesmos tipos, só
-- renomeadas para snake_case, mais as chaves conformadas co_uasg e nu_ni (ADR-0017).
-- co_uasg entra na chave no lugar da coluna crua; nu_ni não: fornecedor estrangeiro
-- vem com um texto sem dígitos em niFornecedor (ex. "ESTRANGEIRO_<NOME>"), a
-- normalização o torna nulo, e filtrar a chave conformada descartaria o item.
--
-- Mesma regra de desempate da slv_arp: a API devolve na mesma resposta vários
-- lançamentos do mesmo item (exclusões e reinclusões, a antiga com item_excluido).
-- Ingestão mais recente; viva antes de excluída; data_hora_inclusao mais recente.
with
    bronze as (select * from {{ ref("arp_item") }}),

    conformado as (
        select
            "numeroAtaRegistroPreco" as numero_ata_registro_preco,
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUnidadeGerenciadora"') }} as co_uasg,
            "numeroItem" as numero_item,
            "idCompra" as id_compra,
            {{ gov_bricks.chave_conformada("nu_ni", '"niFornecedor"') }} as nu_ni,
            "codigoUnidadeGerenciadora" as codigo_unidade_gerenciadora,
            "nomeUnidadeGerenciadora" as nome_unidade_gerenciadora,
            "niFornecedor" as ni_fornecedor,
            "nomeRazaoSocialFornecedor" as nome_razao_social_fornecedor,
            "classificacaoFornecedor" as classificacao_fornecedor,
            "situacaoSicaf" as situacao_sicaf,
            "numeroCompra" as numero_compra,
            "anoCompra" as ano_compra,
            "codigoModalidadeCompra" as codigo_modalidade_compra,
            "nomeModalidadeCompra" as nome_modalidade_compra,
            "numeroControlePncpCompra" as numero_controle_pncp_compra,
            "numeroControlePncpAta" as numero_controle_pncp_ata,
            "dataAssinatura" as data_assinatura,
            "dataVigenciaInicial" as data_vigencia_inicial,
            "dataVigenciaFinal" as data_vigencia_final,
            "codigoItem" as codigo_item,
            "descricaoItem" as descricao_item,
            "tipoItem" as tipo_item,
            "codigoPdm" as codigo_pdm,
            "nomePdm" as nome_pdm,
            "quantidadeHomologadaItem" as quantidade_homologada_item,
            "quantidadeHomologadaVencedor" as quantidade_homologada_vencedor,
            "quantidadeEmpenhada" as quantidade_empenhada,
            "valorUnitario" as valor_unitario,
            "valorTotal" as valor_total,
            "maximoAdesao" as maximo_adesao,
            "percentualMaiorDesconto" as percentual_maior_desconto,
            "dataHoraInclusao" as data_hora_inclusao,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            "dataHoraExclusao" as data_hora_exclusao,
            "itemExcluido" as item_excluido,
            dt_ingest
        from bronze
    ),

    versionado as (
        select
            conformado.*,
            row_number() over (
                partition by numero_ata_registro_preco, co_uasg, numero_item, id_compra, ni_fornecedor
                order by
                    dt_ingest desc,
                    coalesce(item_excluido, false) asc,
                    data_hora_inclusao desc nulls last,
                    data_hora_atualizacao desc nulls last
            ) as nu_versao,
            -- Linhas vivas da chave na mesma ingestão; mais de uma marca a escolha
            -- ambígua (ver slv_arp). O cast evita o HUGEINT do sum() no DuckDB.
            cast(
                sum(case when coalesce(item_excluido, false) then 0 else 1 end) over (
                    partition by numero_ata_registro_preco, co_uasg, numero_item, id_compra, ni_fornecedor, dt_ingest
                ) as integer
            ) as qt_linhas_vivas_na_ingestao
        from conformado
        -- Filtra co_uasg já normalizada, não a coluna crua: um código sem dígitos
        -- vira nulo na normalização e quebraria o not_null.
        where
            numero_ata_registro_preco is not null
            and co_uasg is not null
            and numero_item is not null
            and id_compra is not null
            and ni_fornecedor is not null
    )

select
    numero_ata_registro_preco,
    co_uasg,
    numero_item,
    id_compra,
    ni_fornecedor,
    nu_ni,
    codigo_unidade_gerenciadora,
    nome_unidade_gerenciadora,
    nome_razao_social_fornecedor,
    classificacao_fornecedor,
    situacao_sicaf,
    numero_compra,
    ano_compra,
    codigo_modalidade_compra,
    nome_modalidade_compra,
    numero_controle_pncp_compra,
    numero_controle_pncp_ata,
    data_assinatura,
    data_vigencia_inicial,
    data_vigencia_final,
    codigo_item,
    descricao_item,
    tipo_item,
    codigo_pdm,
    nome_pdm,
    quantidade_homologada_item,
    quantidade_homologada_vencedor,
    quantidade_empenhada,
    valor_unitario,
    valor_total,
    maximo_adesao,
    percentual_maior_desconto,
    data_hora_inclusao,
    data_hora_atualizacao,
    data_hora_exclusao,
    item_excluido,
    qt_linhas_vivas_na_ingestao,
    dt_ingest
from versionado
where nu_versao = 1
