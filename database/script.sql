-- ============================================================
-- ACE - SCRIPT COMPLETO DO BANCO DE DADOS
-- PostgreSQL
-- Schema destinado à criação de um banco novo.
-- ============================================================

BEGIN;

-- ============================================================
-- USUÁRIOS, PAPÉIS E ESCOLAS
-- ============================================================

CREATE TABLE papel (
    cd_papel INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_papel VARCHAR(50) NOT NULL UNIQUE
);

-- ============================================================
-- 2. USUÁRIOS
-- ============================================================

CREATE TABLE usuario (
    cd_usuario INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_usuario VARCHAR(150) NOT NULL,
    ds_email VARCHAR(150) NOT NULL UNIQUE,
    ds_senha VARCHAR(255) NOT NULL,
    path_foto_usuario VARCHAR,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dh_atualizado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE refresh_token (
    cd_refresh_token BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_usuario INTEGER NOT NULL
        REFERENCES usuario(cd_usuario)
        ON DELETE CASCADE,
    ds_token_hash CHAR(64) NOT NULL UNIQUE,
    ds_familia UUID NOT NULL,
    dh_expira_em TIMESTAMPTZ NOT NULL,
    dh_criado_em TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dh_usado_em TIMESTAMPTZ,
    dh_revogado_em TIMESTAMPTZ,
    ds_substituido_por_hash CHAR(64),
    CONSTRAINT ck_refresh_token_hash
        CHECK (ds_token_hash ~ '^[a-f0-9]{64}$'),
    CONSTRAINT ck_refresh_token_substituido
        CHECK (
            ds_substituido_por_hash IS NULL
            OR ds_substituido_por_hash ~ '^[a-f0-9]{64}$'
        )
);

CREATE INDEX idx_refresh_token_usuario
    ON refresh_token(cd_usuario);
CREATE INDEX idx_refresh_token_familia
    ON refresh_token(familia);
CREATE INDEX idx_refresh_token_expira
    ON refresh_token(expira_em);


CREATE TABLE usuario_papel (
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE CASCADE,
    cd_papel INTEGER NOT NULL REFERENCES papel ON DELETE CASCADE,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (cd_usuario, cd_papel)
);

-- ============================================================
-- 3. ESCOLA
-- ============================================================

CREATE TABLE escola (
    cd_escola INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_escola VARCHAR(150) NOT NULL,
    ds_telefone VARCHAR(20),
    ds_cep VARCHAR(9),
    nr_numero VARCHAR(20),
    ds_email VARCHAR(150),
    tp_categoria_administrativa VARCHAR(30) NOT NULL
        CHECK (categoria_administrativa IN (
            'Escola Municipal',
            'Escola Estadual',
            'Particular'
        )),
    path_brasao TEXT,
    dh_criada_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_ativa BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE vinculo_usuario_escola (
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE CASCADE,
    cd_escola INTEGER NOT NULL REFERENCES escola ON DELETE CASCADE,
    cd_papel INTEGER NOT NULL REFERENCES papel ON DELETE RESTRICT,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_usuario, cd_escola, cd_papel)
);

CREATE TABLE importacao_csv (
    id UUID PRIMARY KEY,
    cd_usuario INTEGER NOT NULL REFERENCES usuario(cd_usuario) ON DELETE CASCADE,
    tp_importacao VARCHAR(10) NOT NULL CHECK (tp_importacao IN ('alunos', 'escolas')),
    cd_escola INTEGER REFERENCES escola(cd_escola) ON DELETE CASCADE,
    js_dados JSONB NOT NULL,
    status VARCHAR(10) NOT NULL DEFAULT 'PENDENTE'
        CHECK (status IN ('PENDENTE', 'CONCLUIDA')),
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dh_expira_em TIMESTAMP NOT NULL,
    dh_finalizada_em TIMESTAMP,
    CHECK (
        (tp_importacao = 'alunos' AND cd_escola IS NOT NULL)
        OR (tp_importacao = 'escolas' AND cd_escola IS NULL)
    )
);

CREATE INDEX idx_importacao_csv_usuario_expira
    ON importacao_csv (cd_usuario, expira_em);

-- ============================================================
-- 4. ALUNOS
-- ============================================================

CREATE TABLE aluno (
    cd_aluno INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_usuario INTEGER NOT NULL UNIQUE REFERENCES usuario ON DELETE CASCADE,
    cd_ra VARCHAR(20) NOT NULL UNIQUE,
    dh_nascimento DATE,
    tp_sexo CHAR(1) CHECK (sexo IN ('M', 'F', 'O') OR sexo IS NULL),
    ds_telefone VARCHAR(20),
    ds_cep VARCHAR(9),
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dh_atualizado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE documentos_aluno (
    cd_documentos_aluno INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_aluno INTEGER NOT NULL REFERENCES aluno ON DELETE CASCADE,
    path_rg TEXT,
    path_comprovante_escolar TEXT,
    path_atestado_aptidao_fisica TEXT
);

-- ============================================================
-- ESPORTES, MODALIDADES E FORMATOS
-- ============================================================

CREATE TABLE formato (
    cd_formato INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_formato VARCHAR(30) NOT NULL,
    ds_formato TEXT
);

CREATE TABLE modalidade (
    cd_modalidade INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tp_sexo VARCHAR(5) NOT NULL
        CHECK (tp_sexo IN ('M', 'F', 'MISTO')),
    tp_categoria VARCHAR(10) NOT NULL
        CHECK (tp_categoria IN ('Sub14', 'Sub18', 'MISTO')),
    UNIQUE (tp_sexo, tp_categoria)
);

CREATE TABLE esporte (
    cd_esporte INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_esporte VARCHAR(30) NOT NULL,
    ds_esporte TEXT
);

CREATE TABLE tipo_etapa (
    cd_tipo_etapa INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_tipo_etapa VARCHAR(100) NOT NULL UNIQUE,
    ds_tipo_etapa TEXT
);

-- ============================================================
-- COMPETIÇÕES
-- ============================================================

CREATE TABLE competicao (
    cd_competicao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_competicao VARCHAR(150) NOT NULL,
    cd_criador INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    cd_esporte INTEGER NOT NULL REFERENCES esporte ON DELETE RESTRICT,
    cd_modalidade INTEGER NOT NULL REFERENCES modalidade ON DELETE RESTRICT,
    cd_formato INTEGER NOT NULL REFERENCES formato ON DELETE RESTRICT,
    cd_escola INTEGER REFERENCES escola ON DELETE SET NULL,
    dh_inicio_em TIMESTAMP,
    dh_fim_em TIMESTAMP,
    status VARCHAR(30) NOT NULL DEFAULT 'PLANEJADA'
        CHECK (status IN (
            'PLANEJADA',
            'INSCRICOES',
            'EM_ANDAMENTO',
            'FINALIZADA',
            'CANCELADA'
        )),
    ds_competicao VARCHAR(250),
    tp_visibilidade VARCHAR(10) NOT NULL DEFAULT 'PUBLICA'
        CHECK (tp_visibilidade IN ('PUBLICA', 'PRIVADA')),
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CHECK (
        fim_em IS NULL
        OR inicio_em IS NULL
        OR fim_em >= inicio_em
    )
);

CREATE TABLE arbitro_competicao (
    cd_competicao INTEGER NOT NULL
        REFERENCES competicao ON DELETE CASCADE,
    cd_usuario INTEGER NOT NULL
        REFERENCES usuario ON DELETE CASCADE,
    cd_usuario_vinculador INTEGER NOT NULL
        REFERENCES usuario ON DELETE RESTRICT,
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_competicao, cd_usuario)
);

CREATE INDEX idx_arbitro_competicao_usuario
    ON arbitro_competicao (cd_usuario, cd_competicao);

-- ============================================================
-- TIMES E VÍNCULOS
-- ============================================================

CREATE TABLE time (
    cd_time INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_time VARCHAR(100) NOT NULL,
    cd_esporte INTEGER NOT NULL REFERENCES esporte ON DELETE RESTRICT,
    is_principal BOOLEAN NOT NULL DEFAULT FALSE,
    path_escudo VARCHAR(255),
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dh_atualizado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE funcao_integrante (
    cd_funcao_integrante INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_esporte INTEGER NOT NULL REFERENCES esporte ON DELETE CASCADE,
    nm_funcao VARCHAR(100) NOT NULL,
    ds_funcao TEXT,
    UNIQUE (cd_esporte, nm_funcao)
);

CREATE TABLE vinculo_time_escola (
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE CASCADE,
    cd_escola INTEGER NOT NULL REFERENCES escola ON DELETE CASCADE,
    dh_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_time, cd_escola)
);

CREATE TABLE vinculo_time_integrante (
    cd_vinculo_time_integrante INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    cd_funcao_integrante INTEGER REFERENCES funcao_integrante ON DELETE SET NULL,
    nr_camisa INTEGER CHECK (
        nr_camisa IS NULL OR nr_camisa > 0
    ),
    is_capitao BOOLEAN NOT NULL DEFAULT FALSE,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (cd_time, cd_usuario)
);

CREATE TABLE escalacao_time (
    cd_vinculo_time_integrante INTEGER PRIMARY KEY
        REFERENCES vinculo_time_integrante ON DELETE CASCADE,
    is_titular BOOLEAN NOT NULL DEFAULT FALSE,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE vinculo_tecnico_time (
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (cd_usuario, cd_time)
);

CREATE TABLE responsavel (
    cd_responsavel INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_usuario INTEGER NOT NULL UNIQUE REFERENCES usuario ON DELETE RESTRICT,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE vinculo_time_responsavel (
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    cd_responsavel INTEGER NOT NULL REFERENCES responsavel ON DELETE RESTRICT,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (cd_time, cd_responsavel)
);

-- ============================================================
-- INSCRIÇÕES E PARTICIPANTES DE COMPETIÇÃO
-- ============================================================

CREATE TABLE inscricao_competicao (
    cd_inscricao_competicao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_competicao INTEGER NOT NULL REFERENCES competicao ON DELETE CASCADE,
    dt_inicio_inscricao TIMESTAMP,
    dt_encerramento_inscricao TIMESTAMP,
    CHECK (
        dt_encerramento_inscricao IS NULL
        OR dt_inicio_inscricao IS NULL
        OR dt_encerramento_inscricao >= dt_inicio_inscricao
    )
);

CREATE TABLE vinculo_inscricao_time (
    cd_inscricao_competicao INTEGER NOT NULL
        REFERENCES inscricao_competicao ON DELETE CASCADE,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    dh_inscrito_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (cd_inscricao_competicao, cd_time)
);

-- Snapshot dos participantes no momento da inscrição.
CREATE TABLE participante_competicao (
    cd_competicao INTEGER NOT NULL REFERENCES competicao ON DELETE CASCADE,
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    tp_participante VARCHAR(20) NOT NULL
        CHECK (tp_participante IN ('INTEGRANTE', 'TECNICO', 'RESPONSAVEL')),
    dh_criado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_competicao, cd_usuario, cd_time, tp_participante)
);

-- ============================================================
-- ETAPAS, RODADAS E GRUPOS
-- ============================================================

CREATE TABLE etapa_competicao (
    cd_etapa_competicao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_competicao INTEGER NOT NULL REFERENCES competicao ON DELETE CASCADE,
    cd_tipo_etapa INTEGER NOT NULL REFERENCES tipo_etapa ON DELETE RESTRICT,
    nm_etapa VARCHAR(100) NOT NULL,
    nr_ordem INTEGER NOT NULL CHECK (nr_ordem > 0),
    ds_etapa VARCHAR(250),
    UNIQUE (cd_competicao, nr_ordem),
    UNIQUE (cd_competicao, nm_etapa)
);

CREATE TABLE rodada_competicao (
    cd_rodada INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_etapa_competicao INTEGER NOT NULL
        REFERENCES etapa_competicao ON DELETE CASCADE,
    nr_rodada INTEGER NOT NULL CHECK (nr_rodada > 0),
    nm_rodada VARCHAR(100),
    dh_inicio_em TIMESTAMP,
    dh_fim_em TIMESTAMP,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDENTE'
        CHECK (status IN ('PENDENTE', 'EM_ANDAMENTO', 'FINALIZADA')),
    UNIQUE (cd_etapa_competicao, nr_rodada),

    CHECK (
        dh_fim_em IS NULL
        OR dh_inicio_em IS NULL
        OR dh_fim_em >= dh_inicio_em
    )
);

CREATE TABLE grupo_competicao (
    cd_grupo INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_etapa_competicao INTEGER NOT NULL
        REFERENCES etapa_competicao ON DELETE CASCADE,
    nm_grupo VARCHAR(100) NOT NULL,
    nr_ordem INTEGER CHECK (ordem IS NULL OR nr_ordem > 0),
    UNIQUE (cd_etapa_competicao, nm_grupo)
);

CREATE TABLE vinculo_grupo_time (
    cd_grupo INTEGER NOT NULL REFERENCES grupo_competicao ON DELETE CASCADE,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    PRIMARY KEY (cd_grupo, cd_time)
);

-- ============================================================
-- CLASSIFICAÇÃO
-- ============================================================

CREATE TABLE metrica_classificacao (
    cd_metrica_classificacao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_metrica_classificacao VARCHAR(100) NOT NULL UNIQUE,
    ds_metrica VARCHAR(250)
);

CREATE TABLE configuracao_classificacao (
    cd_configuracao_classificacao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_competicao INTEGER NOT NULL UNIQUE
        REFERENCES competicao ON DELETE CASCADE,
    nm_configuracao_classificao VARCHAR(100) NOT NULL,
    ds_configuracao_classificao VARCHAR(250)
);

CREATE TABLE criterio_classificacao (
    cd_criterio_classificacao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_configuracao_classificacao INTEGER NOT NULL
        REFERENCES configuracao_classificacao ON DELETE CASCADE,
    cd_metrica_classificacao INTEGER NOT NULL
        REFERENCES metrica_classificacao ON DELETE RESTRICT,
    nr_ordem INTEGER NOT NULL CHECK (nr_ordem > 0),
    tp_direcao VARCHAR(4) NOT NULL DEFAULT 'DESC'
        CHECK (direcao IN ('ASC', 'DESC')),
    UNIQUE (cd_configuracao_classificacao, nr_ordem),
    UNIQUE (cd_configuracao_classificacao, cd_metrica_classificacao)
);

CREATE TABLE classificacao_grupo (
    cd_classificacao_grupo INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_grupo INTEGER NOT NULL,
    cd_time INTEGER NOT NULL,
    nr_posicao INTEGER NOT NULL CHECK (nr_posicao > 0),
    dh_atualizado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (cd_grupo, cd_time)
        REFERENCES vinculo_grupo_time (cd_grupo, cd_time)
        ON DELETE CASCADE,

    UNIQUE (cd_grupo, cd_time),
    UNIQUE (cd_grupo, nr_posicao)
);

CREATE TABLE estatistica_classificacao (
    cd_classificacao_grupo INTEGER NOT NULL
        REFERENCES classificacao_grupo ON DELETE CASCADE,
    cd_metrica_classificacao INTEGER NOT NULL
        REFERENCES metrica_classificacao ON DELETE RESTRICT,
    vl_estatistica_classificao NUMERIC(15,3) NOT NULL DEFAULT 0,
    PRIMARY KEY (cd_classificacao_grupo, cd_metrica_classificacao)
);

-- ============================================================
-- CONFRONTOS E ORIGEM DOS PARTICIPANTES
-- ============================================================

CREATE TABLE confronto (
    cd_confronto INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_rodada INTEGER NOT NULL REFERENCES rodada_competicao ON DELETE CASCADE,
    nr_confronto INTEGER NOT NULL CHECK (nr_confronto > 0),
    nm_confronto VARCHAR(100),
    status VARCHAR(30) NOT NULL DEFAULT 'PENDENTE'
        CHECK (status IN (
            'PENDENTE',
            'AGUARDANDO',
            'EM_ANDAMENTO',
            'FINALIZADO',
            'CANCELADO'
        )),
    cd_vencedor INTEGER REFERENCES time ON DELETE SET NULL,
    cd_confronto_anterior_a INTEGER REFERENCES confronto ON DELETE SET NULL,
    cd_confronto_anterior_b INTEGER REFERENCES confronto ON DELETE SET NULL,

    UNIQUE (cd_rodada, nr_confronto),

    CHECK (
        cd_confronto_anterior_a IS NULL
        OR cd_confronto_anterior_a <> cd_confronto
    ),

    CHECK (
        cd_confronto_anterior_b IS NULL
        OR cd_confronto_anterior_b <> cd_confronto
    )
);

CREATE TABLE origem_participante_confronto (
    cd_origem_participante INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tp_origem VARCHAR(30) NOT NULL
        CHECK (tp_origem IN (
            'TIME',
            'CONFRONTO',
            'CLASSIFICACAO_GRUPO',
            'BYE'
        )),
    cd_time INTEGER REFERENCES time ON DELETE CASCADE,
    cd_confronto INTEGER REFERENCES confronto ON DELETE CASCADE,
    cd_classificacao_grupo INTEGER
        REFERENCES classificacao_grupo ON DELETE CASCADE,
    ds_resultado_confronto VARCHAR(20),

    CHECK (
        (
            tp_origem = 'TIME'
            AND cd_time IS NOT NULL
            AND cd_confronto IS NULL
            AND cd_classificacao_grupo IS NULL
            AND ds_resultado_confronto IS NULL
        )
        OR
        (
            tp_origem = 'CONFRONTO'
            AND cd_time IS NULL
            AND cd_confronto IS NOT NULL
            AND cd_classificacao_grupo IS NULL
            AND ds_resultado_confronto IN ('VENCEDOR', 'PERDEDOR')
        )
        OR
        (
            tp_origem = 'CLASSIFICACAO_GRUPO'
            AND cd_time IS NULL
            AND cd_confronto IS NULL
            AND cd_classificacao_grupo IS NOT NULL
            AND ds_resultado_confronto IS NULL
        )
        OR
        (
            tp_origem = 'BYE'
            AND cd_time IS NULL
            AND cd_confronto IS NULL
            AND cd_classificacao_grupo IS NULL
            AND ds_resultado_confronto IS NULL
        )
    )
);

CREATE TABLE confronto_participante (
    cd_confronto INTEGER NOT NULL REFERENCES confronto ON DELETE CASCADE,
    nr_posicao SMALLINT NOT NULL CHECK (nr_posicao IN (1, 2)),
    cd_origem_participante INTEGER NOT NULL
        REFERENCES origem_participante_confronto ON DELETE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDENTE'
        CHECK (status IN (
            'PENDENTE',
            'DEFINIDO',
            'BYE',
            'ELIMINADO',
            'CLASSIFICADO'
        )),
    PRIMARY KEY (cd_confronto, posicao),
    UNIQUE (cd_confronto, cd_origem_participante)
);

-- ============================================================
-- PARTIDAS
-- ============================================================

CREATE TABLE partida (
    cd_partida INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_competicao INTEGER REFERENCES competicao ON DELETE CASCADE,
    cd_confronto INTEGER REFERENCES confronto ON DELETE SET NULL,
    cd_criador INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    cd_esporte INTEGER REFERENCES esporte ON DELETE RESTRICT,
    cd_modalidade INTEGER REFERENCES modalidade ON DELETE RESTRICT,
    tp_visibilidade VARCHAR(10) NOT NULL DEFAULT 'PUBLICA'
        CHECK (tp_visibilidade IN ('PÚBLICA', 'PRIVADA')),
    status VARCHAR(30) NOT NULL DEFAULT 'AGENDADA'
        CHECK (status IN (
            'AGENDADA',
            'EM_ANDAMENTO',
            'FINALIZADA',
            'CANCELADA'
        )),
    dh_inicio_agendado TIMESTAMP,
    ds_motivo_cancelamento VARCHAR(250),
    CHECK (
        cd_confronto IS NULL
        OR cd_competicao IS NOT NULL
    ),
    CHECK (
        (
            cd_competicao IS NULL
            AND cd_esporte IS NOT NULL
            AND cd_modalidade IS NOT NULL
        )
        OR
        (
            cd_competicao IS NOT NULL
            AND cd_esporte IS NULL
            AND cd_modalidade IS NULL
        )
    )
);

-- Informações de realização da partida.
-- O horário agendado permanece em partida.inicio_agendado.
-- Os horários reais ficam separados nesta tabela.
CREATE TABLE info_partida (
    cd_partida INTEGER PRIMARY KEY REFERENCES partida ON DELETE CASCADE,
    dt_partida DATE,
    dh_inicio_em TIMESTAMP,
    dh_fim_em TIMESTAMP,
    local_partida VARCHAR(150),
    ds_observacoes VARCHAR(200),

    CHECK (
        dh_fim_em IS NULL
        OR dh_inicio_em IS NULL
        OR dh_fim_em >= dh_inicio_em
    )
);

CREATE TABLE etapa_partida (
    cd_etapa_partida INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_partida INTEGER NOT NULL REFERENCES partida ON DELETE CASCADE,
    nr_etapa INTEGER NOT NULL CHECK (nr_etapa > 0),
    dh_inicio_em TIMESTAMP,
    dh_fim_em TIMESTAMP,
    UNIQUE (cd_partida, nr_etapa),

    CHECK (
        dh_fim_em IS NULL
        OR dh_inicio_em IS NULL
        OR dh_fim_em >= dh_inicio_em
    )
);

CREATE TABLE resultado_etapa_partida (
    cd_etapa_partida INTEGER NOT NULL
        REFERENCES etapa_partida ON DELETE CASCADE,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    vl_pontuacao INTEGER NOT NULL DEFAULT 0 CHECK (pontuacao >= 0),
    PRIMARY KEY (cd_etapa_partida, cd_time)
);

CREATE TABLE vinculo_partida_time (
    cd_partida INTEGER NOT NULL REFERENCES partida ON DELETE CASCADE,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    fl_mandante BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (cd_partida, cd_time)
);

-- Snapshot dos participantes no momento da partida.
-- Alterações futuras nos vínculos dos times não modificam este histórico.
CREATE TABLE participante_partida (
    cd_partida INTEGER NOT NULL REFERENCES partida ON DELETE CASCADE,
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    ds_origem VARCHAR(20) NOT NULL
        CHECK (origem IN ('INTEGRANTE', 'TECNICO', 'RESPONSAVEL')),
    dt_criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_partida, cd_usuario, cd_time, origem)
);

CREATE TABLE arbitro_partida (
    cd_partida INTEGER NOT NULL REFERENCES partida ON DELETE CASCADE,
    cd_usuario INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    ds_funcao VARCHAR(20) NOT NULL
        CHECK (funcao IN ('PRINCIPAL', 'ASSISTENTE', 'MESARIO')),
    cd_usuario_vinculador INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    dt_criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_partida, cd_usuario)
);

CREATE UNIQUE INDEX idx_arbitro_partida_principal
    ON arbitro_partida (cd_partida)
    WHERE funcao = 'PRINCIPAL';

CREATE INDEX idx_arbitro_partida_usuario
    ON arbitro_partida (cd_usuario, cd_partida);

CREATE TABLE pontuacao_partida (
    cd_pontuacao_partida INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_partida INTEGER NOT NULL REFERENCES partida ON DELETE CASCADE,
    cd_time INTEGER NOT NULL,
    cd_usuario INTEGER REFERENCES aluno (cd_usuario) ON DELETE SET NULL,
    vl_pontos INTEGER NOT NULL CHECK (pontos > 0),
    hr_minuto INTEGER CHECK (minuto IS NULL OR minuto >= 0),
    ds_observacao VARCHAR(200),
    cd_usuario_registrador INTEGER NOT NULL REFERENCES usuario ON DELETE RESTRICT,
    dt_criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (cd_partida, cd_time)
        REFERENCES vinculo_partida_time (cd_partida, cd_time) ON DELETE CASCADE
);

CREATE INDEX idx_pontuacao_partida_eventos
    ON pontuacao_partida (cd_partida, dt_criado_em DESC);

-- Métricas individuais genéricas por esporte (ex.: pontuação, assistências).
CREATE TABLE metrica_atleta (
    cd_metrica_atleta INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_esporte INTEGER NOT NULL REFERENCES esporte ON DELETE CASCADE,
    ds_chave VARCHAR(50) NOT NULL,
    nm_metrica_atleta VARCHAR(100) NOT NULL,
    UNIQUE (cd_esporte, ds_chave),
    UNIQUE (cd_metrica_atleta, cd_esporte)
);

CREATE TABLE estatistica_atleta_partida (
    cd_partida INTEGER NOT NULL REFERENCES partida ON DELETE CASCADE,
    cd_usuario INTEGER NOT NULL REFERENCES aluno (cd_usuario) ON DELETE CASCADE,
    cd_time INTEGER NOT NULL REFERENCES time ON DELETE RESTRICT,
    cd_esporte INTEGER NOT NULL REFERENCES esporte ON DELETE CASCADE,
    cd_metrica_atleta INTEGER NOT NULL,
    vl_estatistico_atleta NUMERIC(15,3) NOT NULL DEFAULT 0 CHECK (valor >= 0),
    dt_atualizado_em TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cd_partida, cd_usuario, cd_time, cd_metrica_atleta),
    FOREIGN KEY (cd_metrica_atleta, cd_esporte)
        REFERENCES metrica_atleta (cd_metrica_atleta, cd_esporte) ON DELETE CASCADE
);

-- ============================================================
-- PENALIDADES
-- ============================================================

CREATE TABLE tipo_penalidade (
    cd_tipo_penalidade INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_tipo_penalidade VARCHAR(100) NOT NULL UNIQUE,
    ds_tipo_penalidade VARCHAR(350),
);

CREATE TABLE penalidade (
    cd_penalidade INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_competicao INTEGER REFERENCES competicao ON DELETE CASCADE,
    cd_partida INTEGER REFERENCES partida ON DELETE CASCADE,
    cd_time INTEGER NOT NULL,
    cd_usuario INTEGER NOT NULL,
    cd_funcao_integrante INTEGER NOT NULL
        REFERENCES funcao_integrante ON DELETE RESTRICT,
    cd_tipo_penalidade INTEGER NOT NULL
        REFERENCES tipo_penalidade ON DELETE RESTRICT,
    ds_penalidade VARCHAR(150),
        minuto INTEGER CHECK (minuto IS NULL OR minuto >= 0),
    vl_penalidade NUMERIC(10,3),
    dt_aplicacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_ativo BOOLEAN NOT NULL DEFAULT TRUE,
        CONSTRAINT penalidade_partida_ou_competicao_check
            CHECK (cd_competicao IS NOT NULL OR cd_partida IS NOT NULL),
        CONSTRAINT penalidade_partida_time_fkey
            FOREIGN KEY (cd_partida, cd_time)
            REFERENCES vinculo_partida_time (cd_partida, cd_time)
            ON DELETE CASCADE,
    FOREIGN KEY (cd_time, cd_usuario)
        REFERENCES vinculo_time_integrante (cd_time, cd_usuario)
        ON DELETE RESTRICT
);

CREATE INDEX idx_penalidade_partida_eventos
        ON penalidade (cd_partida, aplicado_em DESC);

-- ============================================================
-- NOTIFICAÇÕES E CONVITES 
-- ============================================================

CREATE TABLE tipo_notificacao (
    cd_tipo_notificacao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_tipo_notificacao VARCHAR(100) NOT NULL UNIQUE,
    ds_tipo_notificao TEXT
);

CREATE TABLE notificacao (
    cd_notificao INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_tipo_notificacao,
    ds_titulo_notificacao TEXT,
    dt_envio
);

CREATE TABLE tipo_convite (
    cd_tipo_convite INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nm_tipo_convite VARCHAR(100) NOT NULL UNIQUE,
    ds_tipo_convite TEXT
);

CREATE TABLE convite (
    cd_convite INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_tipo_convite,
    cd_remetente,
    cd_destinatario,
    ds_titulo_convite,
    ds_mensagem_convite,
    cd_resposta_convite
);

CREATE TABLE resposta_convite (
    cd_resposta_convite INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_convite,
    fl_aceito BOOLEAN,
    ds_justificativa
);

-- ============================================================
-- ACHADOS E PERDIDOS
-- ============================================================

CREATE TABLE item_perdido_achado (
    cd_item_perdido_achado INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_achador INTEGER,
    loc_encontrado VARCHAR,
    hr_encontrada TIMESTAMP,
    dt_encontro_item TIMESTAMP,
    ds_item,
    path_imagem
);

CREATE TABLE boletim_item_perdido (
    cd_boletim_item_perdido INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cd_requerente INTEGER,
    loc_encontrado VARCHAR,
    hr_encontrada TIMESTAMP,
    dt_encontro_item TIMESTAMP,
    path_imagem
);

CREATE TABLE ds_item_perdido (
    cd_boletim_item_perdido INTEGER,
    ds_marca_item,
    ds_cor_item,
    nm_item,
    tp_item -- (categoria) lapis, caderno, estojo, caneta, livro didático e etc.
);

COMMIT;