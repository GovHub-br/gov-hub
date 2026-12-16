-- Tabela 002_slv_pgc.pgc_detalhe: schema pela pasta (ADR-0010), nome sem a sigla `slv_`
-- (ADR-0023); database, materialização e a tag `duckdb` vêm de dbt_project.yml.
-- Silver tratada: uma linha por item planejado. Une duas Bronzes porque são o mesmo dado da
-- API, consultado por órgão (pgc_detalhe) e por código de catálogo (pgc_detalhe_catalogo).
-- O catálogo não alcança item sem classe de material ou grupo de serviço, mas traz itens de
-- CNPJs fora do cadastro de órgãos, que a consulta por órgão não alcança.
-- O CNPJ fica fora da chave: o mesmo item aparece ora com um CNPJ, ora com outro (em geral
-- matriz e filial), e incluí-lo contaria o item duas vezes. nu_cnpj (ADR-0017) é o da versão
-- mantida.
-- A versão mantida é a de datas de atualização mais recentes, e não a de maior dt_ingest:
-- a API devolve várias versões do mesmo item na mesma carga, em páginas diferentes, e
-- dt_ingest só diz qual página foi lida por último. Ele desempata versões de mesmas datas;
-- o status fica por último porque há linhas que só diferem nele. As datas são texto ISO 8601
-- sem fuso, que ordena certo como texto.
with
    unido as (
        select
            "codigoUasg" as codigo_uasg,
            "nomeUasg" as nome_uasg,
            orgao,
            "numeroArtefato" as numero_artefato,
            "anoArtefato" as ano_artefato,
            "codigoEstadoArtefato" as codigo_estado_artefato,
            "codigoCategoriaArtefato" as codigo_categoria_artefato,
            "descricaoArtefato" as descricao_artefato,
            "codigoTipoArtefato" as codigo_tipo_artefato,
            "ordemDfd" as ordem_dfd,
            "descricaoObjetoDfd" as descricao_objeto_dfd,
            "nivelPrioridadeDfd" as nivel_prioridade_dfd,
            "dataPrevistaFormalizacaoDemanda" as data_prevista_formalizacao_demanda,
            "codigoAreaDfd" as codigo_area_dfd,
            "tipoItem" as tipo_item,
            "itemSustentavel" as item_sustentavel,
            "codigoGrupoMaterial" as codigo_grupo_material,
            "nomeGrupoMaterial" as nome_grupo_material,
            "codigoClasseMaterial" as codigo_classe_material,
            "nomeClasseMaterial" as nome_classe_material,
            "codigoPdmMaterial" as codigo_pdm_material,
            "nomePdmMaterial" as nome_pdm_material,
            "codigoSecaoServico" as codigo_secao_servico,
            "nomeSecaoServico" as nome_secao_servico,
            "codigoDivisaoServico" as codigo_divisao_servico,
            "nomeDivisaoServico" as nome_divisao_servico,
            "codigoGrupoServico" as codigo_grupo_servico,
            "nomeGrupoServico" as nome_grupo_servico,
            "codigoClasseServico" as codigo_classe_servico,
            "nomeClasseServico" as nome_classe_servico,
            "codigoSubclasseServico" as codigo_subclasse_servico,
            "nomeSubclasseServico" as nome_subclasse_servico,
            "codigoItemCatalogo" as codigo_item_catalogo,
            "descricaoItemCatalogo" as descricao_item_catalogo,
            "siglaUnidadeFornecimento" as sigla_unidade_fornecimento,
            "nomeUnidadeFornecimento" as nome_unidade_fornecimento,
            "quantidadeItem" as quantidade_item,
            "valorUnitarioItem" as valor_unitario_item,
            "valorTotalItem" as valor_total_item,
            "tituloProjetoCompra" as titulo_projeto_compra,
            "descricaoProjetoCompra" as descricao_projeto_compra,
            "anoPcaProjetoCompra" as ano_pca_projeto_compra,
            "dataInicioProcessoCompra" as data_inicio_processo_compra,
            "dataFimProcessoCompra" as data_fim_processo_compra,
            "duracaoProcessoCompra" as duracao_processo_compra,
            "numeroItemPncp" as numero_item_pncp,
            "statusContratacaoExecucao" as status_contratacao_execucao,
            "dataHoraPublicacaoPncp" as data_hora_publicacao_pncp,
            "dataHoraAtualizacaoArtefato" as data_hora_atualizacao_artefato,
            "dataHoraAtualizacaoProjetoCompra" as data_hora_atualizacao_projeto_compra,
            "dataHoraAtualizacaoDfd" as data_hora_atualizacao_dfd,
            "dataHoraAtualizacaoItem" as data_hora_atualizacao_item,
            dt_ingest,
            'orgao' as fonte
        from {{ ref("pgc_detalhe") }}
        union all
        select
            "codigoUasg" as codigo_uasg,
            "nomeUasg" as nome_uasg,
            orgao,
            "numeroArtefato" as numero_artefato,
            "anoArtefato" as ano_artefato,
            "codigoEstadoArtefato" as codigo_estado_artefato,
            "codigoCategoriaArtefato" as codigo_categoria_artefato,
            "descricaoArtefato" as descricao_artefato,
            "codigoTipoArtefato" as codigo_tipo_artefato,
            "ordemDfd" as ordem_dfd,
            "descricaoObjetoDfd" as descricao_objeto_dfd,
            "nivelPrioridadeDfd" as nivel_prioridade_dfd,
            "dataPrevistaFormalizacaoDemanda" as data_prevista_formalizacao_demanda,
            "codigoAreaDfd" as codigo_area_dfd,
            "tipoItem" as tipo_item,
            "itemSustentavel" as item_sustentavel,
            "codigoGrupoMaterial" as codigo_grupo_material,
            "nomeGrupoMaterial" as nome_grupo_material,
            "codigoClasseMaterial" as codigo_classe_material,
            "nomeClasseMaterial" as nome_classe_material,
            "codigoPdmMaterial" as codigo_pdm_material,
            "nomePdmMaterial" as nome_pdm_material,
            "codigoSecaoServico" as codigo_secao_servico,
            "nomeSecaoServico" as nome_secao_servico,
            "codigoDivisaoServico" as codigo_divisao_servico,
            "nomeDivisaoServico" as nome_divisao_servico,
            "codigoGrupoServico" as codigo_grupo_servico,
            "nomeGrupoServico" as nome_grupo_servico,
            "codigoClasseServico" as codigo_classe_servico,
            "nomeClasseServico" as nome_classe_servico,
            "codigoSubclasseServico" as codigo_subclasse_servico,
            "nomeSubclasseServico" as nome_subclasse_servico,
            "codigoItemCatalogo" as codigo_item_catalogo,
            "descricaoItemCatalogo" as descricao_item_catalogo,
            "siglaUnidadeFornecimento" as sigla_unidade_fornecimento,
            "nomeUnidadeFornecimento" as nome_unidade_fornecimento,
            "quantidadeItem" as quantidade_item,
            "valorUnitarioItem" as valor_unitario_item,
            "valorTotalItem" as valor_total_item,
            "tituloProjetoCompra" as titulo_projeto_compra,
            "descricaoProjetoCompra" as descricao_projeto_compra,
            "anoPcaProjetoCompra" as ano_pca_projeto_compra,
            "dataInicioProcessoCompra" as data_inicio_processo_compra,
            "dataFimProcessoCompra" as data_fim_processo_compra,
            "duracaoProcessoCompra" as duracao_processo_compra,
            "numeroItemPncp" as numero_item_pncp,
            "statusContratacaoExecucao" as status_contratacao_execucao,
            "dataHoraPublicacaoPncp" as data_hora_publicacao_pncp,
            "dataHoraAtualizacaoArtefato" as data_hora_atualizacao_artefato,
            "dataHoraAtualizacaoProjetoCompra" as data_hora_atualizacao_projeto_compra,
            "dataHoraAtualizacaoDfd" as data_hora_atualizacao_dfd,
            "dataHoraAtualizacaoItem" as data_hora_atualizacao_item,
            dt_ingest,
            'catalogo' as fonte
        from {{ ref("pgc_detalhe_catalogo") }}
    ),

    versionado as (
        select
            unido.*,
            {{ gov_bricks.chave_conformada("nu_cnpj", "orgao") }} as nu_cnpj,
            -- Olham todas as versões do item, não só a mantida.
            bool_or(fonte = 'orgao') over (
                partition by codigo_uasg, numero_artefato, ano_artefato, ordem_dfd, numero_item_pncp
            ) as consultado_por_orgao,
            bool_or(fonte = 'catalogo') over (
                partition by codigo_uasg, numero_artefato, ano_artefato, ordem_dfd, numero_item_pncp
            ) as consultado_por_catalogo,
            row_number() over (
                partition by codigo_uasg, numero_artefato, ano_artefato, ordem_dfd, numero_item_pncp
                order by
                    data_hora_atualizacao_projeto_compra desc nulls last,
                    data_hora_atualizacao_item desc nulls last,
                    data_hora_atualizacao_dfd desc nulls last,
                    data_hora_atualizacao_artefato desc nulls last,
                    dt_ingest desc,
                    status_contratacao_execucao desc nulls last
            ) as nu_versao
        from unido
        -- ordem_dfd não é filtrada: a API devolve alguns itens sem ela.
        where
            codigo_uasg is not null
            and numero_artefato is not null
            and ano_artefato is not null
            and numero_item_pncp is not null
    )

select
    nu_cnpj,
    codigo_uasg,
    nome_uasg,
    orgao,
    numero_artefato,
    ano_artefato,
    codigo_estado_artefato,
    codigo_categoria_artefato,
    descricao_artefato,
    codigo_tipo_artefato,
    ordem_dfd,
    descricao_objeto_dfd,
    nivel_prioridade_dfd,
    data_prevista_formalizacao_demanda,
    codigo_area_dfd,
    tipo_item,
    item_sustentavel,
    codigo_grupo_material,
    nome_grupo_material,
    codigo_classe_material,
    nome_classe_material,
    codigo_pdm_material,
    nome_pdm_material,
    codigo_secao_servico,
    nome_secao_servico,
    codigo_divisao_servico,
    nome_divisao_servico,
    codigo_grupo_servico,
    nome_grupo_servico,
    codigo_classe_servico,
    nome_classe_servico,
    codigo_subclasse_servico,
    nome_subclasse_servico,
    codigo_item_catalogo,
    descricao_item_catalogo,
    sigla_unidade_fornecimento,
    nome_unidade_fornecimento,
    quantidade_item,
    valor_unitario_item,
    valor_total_item,
    titulo_projeto_compra,
    descricao_projeto_compra,
    ano_pca_projeto_compra,
    data_inicio_processo_compra,
    data_fim_processo_compra,
    duracao_processo_compra,
    numero_item_pncp,
    status_contratacao_execucao,
    data_hora_publicacao_pncp,
    data_hora_atualizacao_artefato,
    data_hora_atualizacao_projeto_compra,
    data_hora_atualizacao_dfd,
    data_hora_atualizacao_item,
    consultado_por_orgao,
    consultado_por_catalogo,
    dt_ingest
from versionado
where nu_versao = 1
