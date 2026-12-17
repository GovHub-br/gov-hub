-- Tabela 002_slv_arp.arp_unidades_item (schema da pasta, ADR-0010; tabela sem a sigla
-- `slv_`, ADR-0023). Database, materialização e a tag `duckdb` vêm de dbt_project.yml.
--
-- Sem chave natural: a API devolve, para o mesmo item, linhas da mesma unidade que só
-- diferem em quantidade_registrada, e linhas inteiramente iguais. Por isso o recorte
-- não é por linha, e sim por item: todas as linhas da ingestão mais recente de cada
-- (numero_ata_registro_preco, co_uasg, numero_item). A arp_detalhes_ingest_dag grava
-- uma vez por bloco, então as linhas de um item numa ingestão saem todas com o mesmo
-- dt_ingest e formam a resposta inteira da API para ele.
--
-- Sem distinct: não há como saber se as linhas iguais são duplicação da API ou
-- registros legítimos com os mesmos valores, e tirá-las mudaria a soma de
-- quantidade_registrada. qt_linhas_iguais_na_ingestao as deixa visíveis para a Gold.
--
-- Duas chaves conformadas de UASG (ADR-0017): co_uasg, a gerenciadora da ata, e
-- co_uasg_unidade, a unidade vinculada ao item. A segunda fica fora do catálogo, que
-- mapeia uma coluna por chave em cada entidade. codigoUnidade já vem só com o código,
-- sem nome, então não há extração como nos empenhos e nas adesões.
with
    bronze as (select * from {{ ref("arp_unidades_item") }}),

    conformado as (
        select
            "numeroAtaRegistroPreco" as numero_ata_registro_preco,
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUnidadeGerenciadora"') }} as co_uasg,
            "numeroItem" as numero_item,
            "codigoUnidadeGerenciadora" as codigo_unidade_gerenciadora,
            "numeroAta" as numero_ata,
            "unidadeGerenciadora" as unidade_gerenciadora,
            "codigoUnidade" as codigo_unidade,
            {{ gov_bricks.chave_conformada("co_uasg", '"codigoUnidade"') }} as co_uasg_unidade,
            "nomeUnidade" as nome_unidade,
            "tipoUnidade" as tipo_unidade,
            "codigoPdm" as codigo_pdm,
            "descricaoItem" as descricao_item,
            "fornecedor" as fornecedor,
            "quantidadeRegistrada" as quantidade_registrada,
            "saldoAdesoes" as saldo_adesoes,
            "saldoRemanejamentoEmpenho" as saldo_remanejamento_empenho,
            "qtdLimiteAdesao" as qtd_limite_adesao,
            "qtdLimiteInformadoCompra" as qtd_limite_informado_compra,
            "aceitaAdesao" as aceita_adesao,
            "dataHoraInclusao" as data_hora_inclusao,
            "dataHoraAtualizacao" as data_hora_atualizacao,
            -- Nula na raw local: sem nenhum arquivo preenchido, o Parquet a tipa como
            -- inteiro; com um, o DuckDB a lê como texto. O cast fixa texto nos dois
            -- casos, como a data_hora_exclusao da ata e do item, até o ADR-0016.
            cast("dataHoraExclusao" as varchar) as data_hora_exclusao,
            dt_ingest
        from bronze
    ),

    recortado as (
        select
            conformado.*,
            max(dt_ingest) over (partition by numero_ata_registro_preco, co_uasg, numero_item) as dt_ingest_mais_recente
        from conformado
        -- Filtra a chave conformada do recorte, não a coluna crua.
        where numero_ata_registro_preco is not null and co_uasg is not null and numero_item is not null
    ),

    contado as (
        select
            recortado.*,
            -- Linhas idênticas a esta (todas as colunas da Bronze) na mesma ingestão,
            -- ela inclusa. partition by trata nulos como iguais, que é o que se quer.
            -- integer, como a qt_linhas_vivas_na_ingestao da slv_arp.
            cast(
                count(*) over (
                    partition by
                        numero_ata_registro_preco,
                        codigo_unidade_gerenciadora,
                        numero_item,
                        numero_ata,
                        unidade_gerenciadora,
                        codigo_unidade,
                        nome_unidade,
                        tipo_unidade,
                        codigo_pdm,
                        descricao_item,
                        fornecedor,
                        quantidade_registrada,
                        saldo_adesoes,
                        saldo_remanejamento_empenho,
                        qtd_limite_adesao,
                        qtd_limite_informado_compra,
                        aceita_adesao,
                        data_hora_inclusao,
                        data_hora_atualizacao,
                        data_hora_exclusao,
                        dt_ingest
                ) as integer
            ) as qt_linhas_iguais_na_ingestao
        from recortado
        where dt_ingest = dt_ingest_mais_recente
    )

select
    numero_ata_registro_preco,
    co_uasg,
    numero_item,
    codigo_unidade_gerenciadora,
    numero_ata,
    unidade_gerenciadora,
    codigo_unidade,
    co_uasg_unidade,
    nome_unidade,
    tipo_unidade,
    codigo_pdm,
    descricao_item,
    fornecedor,
    quantidade_registrada,
    saldo_adesoes,
    saldo_remanejamento_empenho,
    qtd_limite_adesao,
    qtd_limite_informado_compra,
    aceita_adesao,
    data_hora_inclusao,
    data_hora_atualizacao,
    data_hora_exclusao,
    qt_linhas_iguais_na_ingestao,
    dt_ingest
from contado
