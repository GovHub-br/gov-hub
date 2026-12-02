-- Tabela 002_slv_fornecedores.fornecedor_socio (ADR-0010, ADR-0023): um sócio por linha, aberto da
-- lista socios (JSON) da Bronze, na versão mais recente de cada cnpj, sem histórico. A versão é
-- escolhida como no pai (slv_fornecedor): sem cnpj nulo, maior dt_ingest. posicao é a ordem do
-- sócio na lista da fonte, que não dá chave ao sócio.
-- from_json_strict com esquema explícito: o from_json comum transforma em nulo, sem erro, campo de
-- tipo divergente, campo ausente ou chave com outra caixa. numeroParticipacaoAcionaria é tipado no
-- esquema como DECIMAL(9,6): o texto do JSON vira decimal exato, e valor não numérico ou de 1000 para
-- cima reprova a consulta. dataHoraDesvinculacao é lido como texto para não perder data em texto nem
-- número grande. Esta Silver abre só uma lista: dois unnest de listas diferentes no mesmo SELECT
-- pareariam o item i de uma com o item i da outra.
with
    bronze as (select cnpj, socios, dt_ingest from {{ ref("fornecedor") }} where cnpj is not null),

    versionado as (
        select cnpj, socios, row_number() over (partition by cnpj order by dt_ingest desc) as nu_versao from bronze
    ),

    lista as (
        select
            cnpj,
            from_json_strict(
                socios,
                '[{"nome": "VARCHAR", "tipoPessoa": "VARCHAR", "numeroParticipacaoAcionaria": "DECIMAL(9,6)", "dataHoraDesvinculacao": "VARCHAR"}]'
            ) as socios
        from versionado
        where nu_versao = 1
    ),

    -- Os dois unnest percorrem a mesma lista: posicao e socio andam juntos.
    aberto as (select cnpj, unnest(generate_series(1, len(socios))) as posicao, unnest(socios) as socio from lista)

select
    cnpj,
    posicao,
    socio.nome as nome,
    socio."tipoPessoa" as tipo_pessoa,
    socio."numeroParticipacaoAcionaria" as numero_participacao_acionaria,
    socio."dataHoraDesvinculacao" as data_hora_desvinculacao
from aberto
