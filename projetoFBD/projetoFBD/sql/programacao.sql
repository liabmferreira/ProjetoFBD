-- Projeto FBD - Pokedex | Middleware: indices, views, UDFs, stored procedures e triggers
-- Correr depois de ddl.sql e dml.sql. Pode ser corrido varias vezes.

USE pokemon_db;
GO

/* ============================ INDICES ============================ */
-- Indices nas chaves estrangeiras (usadas nos JOINs e pesquisas)
-- pokemon.nome nao precisa de indice: a restricao UQ_pokemon_nome ja cria um
DROP INDEX IF EXISTS IX_pokemon_nome            ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_tipo_primario   ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_geracao         ON pokemon;
DROP INDEX IF EXISTS IX_pm_movimento            ON pokemon_movimento;
DROP INDEX IF EXISTS IX_ph_habilidade           ON pokemon_habilidade;
DROP INDEX IF EXISTS IX_evolucao_cadeia         ON evolucao;
DROP INDEX IF EXISTS IX_pokemon_tipo_secundario ON pokemon;
DROP INDEX IF EXISTS IX_movimento_tipo          ON movimento;
DROP INDEX IF EXISTS IX_evolucao_seguinte       ON evolucao;
GO
CREATE INDEX IX_pokemon_tipo_primario ON pokemon (tipo_primario);
CREATE INDEX IX_pokemon_geracao       ON pokemon (geracao_nome);
CREATE INDEX IX_pm_movimento          ON pokemon_movimento (movimento_nome);
CREATE INDEX IX_ph_habilidade         ON pokemon_habilidade (habilidade_nome);
CREATE INDEX IX_evolucao_cadeia       ON evolucao (cadeia_evolutiva_id);
CREATE INDEX IX_pokemon_tipo_secundario ON pokemon (tipo_secundario);
CREATE INDEX IX_movimento_tipo        ON movimento (tipo_nome);
CREATE INDEX IX_evolucao_seguinte     ON evolucao (numero_pokedex_seguinte);
GO

/* ============================= VIEWS ============================= */
-- Total de estatisticas base de um Pokemon (funcao escalar)
CREATE OR ALTER FUNCTION fn_total_stats (@numero INT)
RETURNS INT AS
BEGIN
    RETURN (SELECT hp + ataque + defesa + ataque_especial + defesa_especial + velocidade
            FROM pokemon WHERE numero_pokedex = @numero);
END
GO

-- Lista de Pokemon com os nomes de coluna usados na interface
CREATE OR ALTER VIEW vw_pokemon_lista AS
SELECT numero_pokedex AS [Nº], nome AS [Nome], tipo_primario AS [Tipo 1], tipo_secundario AS [Tipo 2],
       geracao_nome AS [Geração], categoria, altura, peso,
       hp, ataque, defesa, ataque_especial, defesa_especial, velocidade,
       dbo.fn_total_stats(numero_pokedex) AS [Total]
FROM pokemon;
GO

-- Movimentos aprendidos por cada Pokemon
CREATE OR ALTER VIEW vw_movimentos_pokemon AS
SELECT pm.numero_pokedex,
       m.nome AS [Movimento], m.tipo_nome AS [Tipo], m.categoria AS [Categoria],
       m.poder AS [Poder], m.precisao AS [Precisão], pm.nivel AS [Nível], pm.metodo AS [Método]
FROM pokemon_movimento pm
JOIN movimento m ON m.nome = pm.movimento_nome;
GO

/* ============================= UDFs ============================== */
-- Pesquisa de Pokemon por nome (inline table-valued function)
CREATE OR ALTER FUNCTION fn_pesquisar_pokemon (@texto VARCHAR(50))
RETURNS TABLE AS RETURN
    SELECT * FROM vw_pokemon_lista
    WHERE [Nome] LIKE '%' + ISNULL(@texto, '') + '%';
GO


/* ====================== STORED PROCEDURES ======================= */
-- Detalhes de um Pokemon: 3 result sets (habilidades, evolucoes, movimentos)
CREATE OR ALTER PROCEDURE sp_detalhes_pokemon @numero INT AS
BEGIN
    SET NOCOUNT ON;

    SELECT h.nome, h.descricao
    FROM pokemon_habilidade ph
    JOIN habilidade h ON h.nome = ph.habilidade_nome
    WHERE ph.numero_pokedex = @numero;

    SELECT p.nome, e.condicao
    FROM evolucao e
    JOIN pokemon p ON p.numero_pokedex = e.numero_pokedex_seguinte
    WHERE e.numero_pokedex_anterior = @numero;

    SELECT [Movimento], [Tipo], [Categoria], [Poder], [Precisão], [Nível], [Método]
    FROM vw_movimentos_pokemon
    WHERE numero_pokedex = @numero
    ORDER BY [Nível];
END
GO

-- Adiciona um Pokemon. O resto dos valores (nome, medidas, estatisticas) e validado em trg_pokemon_validar
-- Os textos tem 200 caracteres para o excesso ser recusado aqui, em vez de cortado sem aviso
CREATE OR ALTER PROCEDURE sp_adicionar_pokemon
    @numero INT, @nome VARCHAR(200), @categoria VARCHAR(200), @geracao VARCHAR(50),
    @tipo_primario VARCHAR(50), @tipo_secundario VARCHAR(50) = NULL,
    @altura DECIMAL(5,2), @peso DECIMAL(5,2),
    @hp INT, @ataque INT, @defesa INT, @ataque_especial INT, @defesa_especial INT, @velocidade INT
AS
BEGIN
    SET NOCOUNT ON;
    SET @nome = LTRIM(RTRIM(@nome));
    SET @categoria = LTRIM(RTRIM(@categoria));

    IF ISNULL(@nome, '') = '' OR ISNULL(@categoria, '') = ''
        THROW 50003, N'O nome e a categoria não podem ficar vazios.', 1;
    IF LEN(@nome) > 50 OR LEN(@categoria) > 50
        THROW 50003, N'O nome e a categoria têm no máximo 50 caracteres.', 1;
    IF NOT EXISTS (SELECT 1 FROM geracao WHERE nome = @geracao)
        THROW 50003, N'Essa geração não existe.', 1;
    IF NOT EXISTS (SELECT 1 FROM tipo WHERE nome = @tipo_primario)
       OR (@tipo_secundario IS NOT NULL AND NOT EXISTS (SELECT 1 FROM tipo WHERE nome = @tipo_secundario))
        THROW 50003, N'Esse tipo não existe.', 1;
    IF EXISTS (SELECT 1 FROM pokemon WHERE numero_pokedex = @numero)
        THROW 50003, N'Já existe um Pokémon com esse número.', 1;
    IF EXISTS (SELECT 1 FROM pokemon WHERE nome = @nome)
        THROW 50003, N'Já existe um Pokémon com esse nome.', 1;
    IF @tipo_secundario = @tipo_primario
        THROW 50003, N'Os dois tipos têm de ser diferentes.', 1;

    INSERT INTO pokemon (numero_pokedex, nome, altura, peso, categoria, geracao_nome, tipo_primario, tipo_secundario,
                         hp, ataque, defesa, ataque_especial, defesa_especial, velocidade)
    VALUES (@numero, @nome, @altura, @peso, @categoria, @geracao, @tipo_primario, @tipo_secundario,
            @hp, @ataque, @defesa, @ataque_especial, @defesa_especial, @velocidade);
END
GO

-- Apaga um Pokemon. As evolucoes em que e "seguinte" sao apagadas aqui;
-- habilidades, movimentos e evolucoes em que e "anterior" saem por ON DELETE CASCADE
CREATE OR ALTER PROCEDURE sp_remover_pokemon @numero INT AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRANSACTION;
        DELETE FROM evolucao WHERE numero_pokedex_seguinte = @numero;
        DELETE FROM pokemon  WHERE numero_pokedex = @numero;
        IF @@ROWCOUNT = 0
            THROW 50001, N'Pokémon não encontrado.', 1;
    COMMIT;
END
GO

/* ============================ TRIGGERS =========================== */
-- Valida os dados de um Pokemon inserido/alterado
CREATE OR ALTER TRIGGER trg_pokemon_validar ON pokemon AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted WHERE numero_pokedex NOT BETWEEN 1 AND 9999)
        THROW 50002, N'O número tem de estar entre 1 e 9999.', 1;
    IF EXISTS (SELECT 1 FROM inserted WHERE LTRIM(RTRIM(nome)) = '' OR LTRIM(RTRIM(categoria)) = '')
        THROW 50002, N'O nome e a categoria não podem ficar vazios.', 1;
    -- So letras (com acentos), espaco e . : ' - (a categoria tambem pode ter numeros)
    IF EXISTS (SELECT 1 FROM inserted WHERE nome LIKE '%[0-9]%')
        THROW 50002, N'O nome não pode ter números.', 1;
    IF EXISTS (SELECT 1 FROM inserted
               WHERE nome COLLATE Latin1_General_CI_AS LIKE '%[^a-z0-9 .:''-]%'
                  OR categoria COLLATE Latin1_General_CI_AS LIKE '%[^a-z0-9 .:''-]%')
        THROW 50002, N'O nome e a categoria só podem ter letras, espaços e . : '' - (a categoria também aceita números)', 1;
    IF EXISTS (SELECT 1 FROM inserted WHERE altura <= 0 OR peso <= 0)
        THROW 50002, N'A altura e o peso têm de ser maiores que 0.', 1;
    IF EXISTS (SELECT 1 FROM inserted
               WHERE hp NOT BETWEEN 1 AND 255 OR ataque NOT BETWEEN 1 AND 255
                  OR defesa NOT BETWEEN 1 AND 255 OR ataque_especial NOT BETWEEN 1 AND 255
                  OR defesa_especial NOT BETWEEN 1 AND 255 OR velocidade NOT BETWEEN 1 AND 255)
        THROW 50002, N'As estatísticas têm de estar entre 1 e 255.', 1;
END
GO

-- Um Pokemon tem no maximo 3 habilidades
CREATE OR ALTER TRIGGER trg_max_habilidades ON pokemon_habilidade AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM pokemon_habilidade
               WHERE numero_pokedex IN (SELECT numero_pokedex FROM inserted)
               GROUP BY numero_pokedex HAVING COUNT(*) > 3)
        THROW 50002, N'Um Pokémon não pode ter mais de 3 habilidades.', 1;
END
GO

-- Evolucoes coerentes: uma linha evolutiva pertence a uma so cadeia e nao tem ciclos
CREATE OR ALTER TRIGGER trg_evolucao_validar ON evolucao AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    -- Evolucoes com um Pokemon em comum tem de estar na mesma cadeia
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN evolucao e
                 ON e.numero_pokedex_anterior IN (i.numero_pokedex_anterior, i.numero_pokedex_seguinte)
                 OR e.numero_pokedex_seguinte IN (i.numero_pokedex_anterior, i.numero_pokedex_seguinte)
               WHERE e.cadeia_evolutiva_id <> i.cadeia_evolutiva_id)
        THROW 50002, N'Um Pokémon não pode pertencer a mais de uma cadeia evolutiva.', 1;

    -- Segue as evolucoes a partir do "seguinte": se voltar ao "anterior", ha um ciclo
    DECLARE @ciclo BIT = 0;
    WITH caminho AS (
        SELECT numero_pokedex_anterior AS inicio, numero_pokedex_seguinte AS atual
        FROM inserted
        UNION ALL
        SELECT c.inicio, e.numero_pokedex_seguinte
        FROM caminho c
        JOIN evolucao e ON e.numero_pokedex_anterior = c.atual
        WHERE c.atual <> c.inicio
    )
    SELECT @ciclo = 1 FROM caminho WHERE atual = inicio;
    IF @ciclo = 1
        THROW 50002, N'Esta evolução criaria um ciclo.', 1;
END
GO
