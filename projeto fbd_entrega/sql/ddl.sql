-- Projeto FBD - Pokedex | Grupo P2G2 | DDL (1.o ficheiro a correr)
-- ATENCAO: comeca por APAGAR as tabelas deste projeto e os dados delas, para instalar tudo de novo.

USE p2g2;
GO
-- Protecao: se a BD ativa nao for a p2g2, nada do resto e executado
IF DB_NAME() <> 'p2g2' SET NOEXEC ON;
GO

/* ======================================================================
   1. APAGAR TUDO
   ====================================================================== */
-- Apaga so os objetos deste projeto (e todos os dados deles!). Correr antes de reinstalar por cima
-- de uma versao antiga, porque as tabelas pokemon e evolucao mudaram
DROP USER IF EXISTS teste_leitor;
DROP USER IF EXISTS teste_editor;
IF DATABASE_PRINCIPAL_ID('pokedex_leitor') IS NOT NULL AND DATABASE_PRINCIPAL_ID('pokedex_editor') IS NOT NULL
    ALTER ROLE pokedex_leitor DROP MEMBER pokedex_editor;
-- Um role com membros nao pode ser apagado: se associaste outros utilizadores, tira-os primeiro
DROP ROLE IF EXISTS pokedex_editor;
DROP ROLE IF EXISTS pokedex_leitor;
GO
DROP PROCEDURE IF EXISTS sp_detalhes_pokemon, sp_adicionar_pokemon, sp_editar_pokemon, sp_remover_pokemon;
DROP TYPE IF EXISTS tt_habilidades;
DROP TYPE IF EXISTS tt_movimentos;
DROP FUNCTION IF EXISTS fn_pesquisar_pokemon, fn_familia_pokemon;
DROP FUNCTION IF EXISTS fn_escapar_like;
DROP VIEW IF EXISTS vw_resumo_tipo, vw_resumo_geracao;
DROP VIEW IF EXISTS vw_pokemon_lista, vw_movimentos_pokemon;
GO
-- Os triggers e os indices saem com as tabelas. A ordem respeita as chaves estrangeiras
DROP TABLE IF EXISTS pokemon_movimento, pokemon_habilidade, evolucao;
DROP TABLE IF EXISTS pokemon, movimento;
DROP TABLE IF EXISTS cadeia_evolutiva, habilidade, tipo, geracao;
DROP FUNCTION IF EXISTS fn_total_stats; -- de uma versao antiga
GO

/* ======================================================================
   2. TABELAS
   ====================================================================== */
-- Geracao: nome (PK), ano
CREATE TABLE geracao (
    nome    VARCHAR(50)  NOT NULL,
    ano     SMALLINT     NOT NULL,
    CONSTRAINT PK_geracao PRIMARY KEY (nome),
    -- O primeiro jogo saiu em 1996
    CONSTRAINT CK_geracao_ano CHECK (ano BETWEEN 1996 AND 2100)
);
GO

-- Tipo: nome (PK)
CREATE TABLE tipo (
    nome    VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_tipo PRIMARY KEY (nome)
);
GO

-- Habilidade: nome (PK), descricao
CREATE TABLE habilidade (
    nome        VARCHAR(50)  NOT NULL,
    descricao   VARCHAR(500) NOT NULL,
    CONSTRAINT PK_habilidade PRIMARY KEY (nome)
);
GO

-- Cadeia evolutiva: id (PK), nome
CREATE TABLE cadeia_evolutiva (
    id      INT           NOT NULL,
    nome    VARCHAR(50)   NOT NULL,
    CONSTRAINT PK_cadeia_evolutiva PRIMARY KEY (id)
);
GO

-- Pokemon: numero_pokedex (PK), nome, altura, peso, categoria,
--          hp, ataque, defesa, ataque_especial, defesa_especial, velocidade
-- FKs: contido -> geracao (1:N, participacao total),
--      tipo primario (1:N, participacao total), tipo secundario (1:N, opcional),
--      pertence -> cadeia_evolutiva (1:N, opcional: NULL se nao tiver familia registada)
CREATE TABLE pokemon (
    numero_pokedex    INT           NOT NULL,
    nome              VARCHAR(50)   NOT NULL,
    altura            DECIMAL(5,2)  NOT NULL,
    peso              DECIMAL(5,2)  NOT NULL,
    categoria         VARCHAR(50)   NOT NULL,
    geracao_nome      VARCHAR(50)   NOT NULL,
    tipo_primario     VARCHAR(50)   NOT NULL,
    tipo_secundario   VARCHAR(50)       NULL,
    hp                INT           NOT NULL,
    ataque            INT           NOT NULL,
    defesa            INT           NOT NULL,
    ataque_especial   INT           NOT NULL,
    defesa_especial   INT           NOT NULL,
    velocidade        INT           NOT NULL,
    cadeia_evolutiva_id INT             NULL,
    CONSTRAINT PK_pokemon PRIMARY KEY (numero_pokedex),
    CONSTRAINT UQ_pokemon_nome UNIQUE (nome),
    CONSTRAINT FK_pokemon_geracao FOREIGN KEY (geracao_nome)
        REFERENCES geracao (nome),
    CONSTRAINT FK_pokemon_tipo_primario FOREIGN KEY (tipo_primario)
        REFERENCES tipo (nome),
    CONSTRAINT FK_pokemon_tipo_secundario FOREIGN KEY (tipo_secundario)
        REFERENCES tipo (nome),
    CONSTRAINT FK_pokemon_cadeia FOREIGN KEY (cadeia_evolutiva_id)
        REFERENCES cadeia_evolutiva (id),
    -- Um Pokemon nao pode ter o mesmo Tipo como primario e secundario
    CONSTRAINT CK_pokemon_tipos CHECK (tipo_secundario IS NULL OR tipo_secundario <> tipo_primario),
    CONSTRAINT CK_pokemon_numero CHECK (numero_pokedex BETWEEN 1 AND 9999),
    CONSTRAINT CK_pokemon_medidas CHECK (altura > 0 AND peso > 0),
    CONSTRAINT CK_pokemon_stats CHECK (hp BETWEEN 1 AND 255 AND ataque BETWEEN 1 AND 255
        AND defesa BETWEEN 1 AND 255 AND ataque_especial BETWEEN 1 AND 255
        AND defesa_especial BETWEEN 1 AND 255 AND velocidade BETWEEN 1 AND 255),
    -- Nao vazios; so letras (com acentos), algarismos (ex.: Porygon2), espaco e . : ' -
    CONSTRAINT CK_pokemon_textos CHECK (LTRIM(nome) <> '' AND LTRIM(categoria) <> ''
        AND nome COLLATE Latin1_General_CI_AS NOT LIKE '%[^a-z0-9 .:''-]%'
        AND categoria COLLATE Latin1_General_CI_AS NOT LIKE '%[^a-z0-9 .:''-]%')
);
GO

-- Movimento: nome (PK), categoria, poder, precisao
-- FK: "e do tipo" -> tipo (1:N, participacao total)
CREATE TABLE movimento (
    nome        VARCHAR(50)   NOT NULL,
    categoria   VARCHAR(30)   NOT NULL,
    poder       INT           NULL,
    precisao    INT           NULL,
    tipo_nome   VARCHAR(50)   NOT NULL,
    CONSTRAINT PK_movimento PRIMARY KEY (nome),
    CONSTRAINT CK_movimento_categoria CHECK (categoria IN ('Physical', 'Special', 'Status')),
    -- NULL: nao se aplica (ex.: movimentos que nao causam dano)
    CONSTRAINT CK_movimento_poder CHECK (poder BETWEEN 1 AND 250),
    CONSTRAINT CK_movimento_precisao CHECK (precisao BETWEEN 1 AND 100),
    CONSTRAINT FK_movimento_tipo FOREIGN KEY (tipo_nome)
        REFERENCES tipo (nome)
);
GO

-- Evolucao: entidade fraca identificada por pokemon ("anterior")
-- A cadeia evolutiva guarda-se no pokemon: aqui dependia so do "anterior" (parte da chave) e violava a 2FN
-- numero_pokedex_seguinte: Pokemon em que evolui
CREATE TABLE evolucao (
    numero_pokedex_anterior  INT           NOT NULL,
    condicao                 VARCHAR(200)  NOT NULL,
    numero_pokedex_seguinte  INT           NOT NULL,
    CONSTRAINT PK_evolucao PRIMARY KEY (numero_pokedex_anterior, condicao),
    CONSTRAINT FK_evolucao_anterior FOREIGN KEY (numero_pokedex_anterior)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    -- sem CASCADE: o SQL Server nao permite dois caminhos de cascade para pokemon
    -- (as evolucoes em que e "seguinte" sao apagadas em sp_remover_pokemon)
    CONSTRAINT FK_evolucao_seguinte FOREIGN KEY (numero_pokedex_seguinte)
        REFERENCES pokemon (numero_pokedex),
    -- Um Pokemon nao pode evoluir para si proprio
    CONSTRAINT CK_evolucao_seguinte CHECK (numero_pokedex_seguinte <> numero_pokedex_anterior)
);
GO

-- "possui": Pokemon (N) <-> Habilidade (M)
CREATE TABLE pokemon_habilidade (
    numero_pokedex    INT          NOT NULL,
    habilidade_nome   VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_pokemon_habilidade PRIMARY KEY (numero_pokedex, habilidade_nome),
    CONSTRAINT FK_ph_pokemon FOREIGN KEY (numero_pokedex)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    CONSTRAINT FK_ph_habilidade FOREIGN KEY (habilidade_nome)
        REFERENCES habilidade (nome)
);
GO

-- "aprende": Pokemon (N) <-> Movimento (M), com atributos nivel e metodo
CREATE TABLE pokemon_movimento (
    numero_pokedex    INT          NOT NULL,
    movimento_nome    VARCHAR(50)  NOT NULL,
    nivel             INT              NULL,
    metodo            VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_pokemon_movimento PRIMARY KEY (numero_pokedex, movimento_nome, metodo),
    CONSTRAINT CK_pm_metodo CHECK (metodo IN ('Level Up', 'TM', 'Evolution')),
    -- nivel obrigatorio em 'Level Up', NULL em 'TM'
    CONSTRAINT CK_pm_nivel CHECK ((nivel IS NULL OR nivel BETWEEN 1 AND 100)
        AND (metodo <> 'Level Up' OR nivel IS NOT NULL)
        AND (metodo <> 'TM' OR nivel IS NULL)),
    CONSTRAINT FK_pm_pokemon FOREIGN KEY (numero_pokedex)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    CONSTRAINT FK_pm_movimento FOREIGN KEY (movimento_nome)
        REFERENCES movimento (nome)
);
GO

SET NOEXEC OFF;
GO
