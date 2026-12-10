IF DB_ID('pokemon_db') IS NULL CREATE DATABASE pokemon_db;
GO
USE pokemon_db;
GO


-- Geracao: nome (PK), ano
CREATE TABLE geracao (
    nome    VARCHAR(50)  NOT NULL,
    ano     SMALLINT     NOT NULL,
    CONSTRAINT PK_geracao PRIMARY KEY (nome)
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
--      tipo primario (1:N, participacao total), tipo secundario (1:N, opcional)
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
    CONSTRAINT PK_pokemon PRIMARY KEY (numero_pokedex),
    CONSTRAINT FK_pokemon_geracao FOREIGN KEY (geracao_nome)
        REFERENCES geracao (nome),
    CONSTRAINT FK_pokemon_tipo_primario FOREIGN KEY (tipo_primario)
        REFERENCES tipo (nome),
    CONSTRAINT FK_pokemon_tipo_secundario FOREIGN KEY (tipo_secundario)
        REFERENCES tipo (nome),
    -- Um Pokemon nao pode ter o mesmo Tipo como primario e secundario
    CONSTRAINT CK_pokemon_tipos CHECK (tipo_secundario IS NULL OR tipo_secundario <> tipo_primario)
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
    CONSTRAINT FK_movimento_tipo FOREIGN KEY (tipo_nome)
        REFERENCES tipo (nome)
);
GO

-- Evolucao: liga dois Pokemon (anterior -> seguinte)
-- FK total para cadeia_evolutiva (relacao "pertence")
-- PK (anterior, seguinte): o mesmo par so aparece uma vez, mas um Pokemon
-- pode ter varias evolucoes (ex: Eevee)
CREATE TABLE evolucao (
    numero_pokedex_anterior  INT           NOT NULL,
    numero_pokedex_seguinte  INT           NOT NULL,
    cadeia_evolutiva_id      INT           NOT NULL,
    condicao                 VARCHAR(200)  NOT NULL,
    CONSTRAINT PK_evolucao PRIMARY KEY (numero_pokedex_anterior, numero_pokedex_seguinte),
    CONSTRAINT FK_evolucao_anterior FOREIGN KEY (numero_pokedex_anterior)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    -- sem CASCADE: o SQL Server nao deixa ter dois caminhos de cascade
    -- da mesma tabela (pokemon) para a mesma tabela (evolucao)
    CONSTRAINT FK_evolucao_seguinte FOREIGN KEY (numero_pokedex_seguinte)
        REFERENCES pokemon (numero_pokedex),
    CONSTRAINT FK_evolucao_cadeia FOREIGN KEY (cadeia_evolutiva_id)
        REFERENCES cadeia_evolutiva (id),
    -- um Pokemon nao pode evoluir para si proprio
    CONSTRAINT CK_evolucao_diferentes CHECK (numero_pokedex_anterior <> numero_pokedex_seguinte)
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
    CONSTRAINT FK_pm_pokemon FOREIGN KEY (numero_pokedex)
        REFERENCES pokemon (numero_pokedex) ON DELETE CASCADE,
    CONSTRAINT FK_pm_movimento FOREIGN KEY (movimento_nome)
        REFERENCES movimento (nome)
);
GO
