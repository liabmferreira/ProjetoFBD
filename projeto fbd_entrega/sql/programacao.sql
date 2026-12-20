-- Projeto FBD - Pokedex | Grupo P2G2 | Programacao (3.o ficheiro a correr)
-- Indices, views, funcoes, stored procedures, triggers e permissoes. No fim, testes automaticos e
-- medicao dos indices, que nao alteram os dados. Pode ser corrido varias vezes.

USE p2g2;
GO
-- Protecao: se a BD ativa nao for a p2g2, nada do resto e executado
IF DB_NAME() <> 'p2g2' SET NOEXEC ON;
GO

/* ======================================================================
   1. INDICES
   ====================================================================== */
-- Indices nas chaves estrangeiras (usadas nos JOINs e pesquisas)
-- pokemon.nome nao precisa de indice: a restricao UQ_pokemon_nome ja cria um
DROP INDEX IF EXISTS IX_pokemon_nome            ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_tipo_primario   ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_geracao         ON pokemon;
DROP INDEX IF EXISTS IX_pm_movimento            ON pokemon_movimento;
DROP INDEX IF EXISTS IX_ph_habilidade           ON pokemon_habilidade;
DROP INDEX IF EXISTS IX_pokemon_cadeia          ON pokemon;
DROP INDEX IF EXISTS IX_pokemon_tipo_secundario ON pokemon;
DROP INDEX IF EXISTS IX_movimento_tipo          ON movimento;
DROP INDEX IF EXISTS IX_evolucao_seguinte       ON evolucao;
GO
CREATE INDEX IX_pokemon_tipo_primario ON pokemon (tipo_primario);
CREATE INDEX IX_pokemon_geracao       ON pokemon (geracao_nome);
CREATE INDEX IX_pm_movimento          ON pokemon_movimento (movimento_nome);
CREATE INDEX IX_ph_habilidade         ON pokemon_habilidade (habilidade_nome);
CREATE INDEX IX_pokemon_cadeia        ON pokemon (cadeia_evolutiva_id);
CREATE INDEX IX_pokemon_tipo_secundario ON pokemon (tipo_secundario);
CREATE INDEX IX_movimento_tipo        ON movimento (tipo_nome);
CREATE INDEX IX_evolucao_seguinte     ON evolucao (numero_pokedex_seguinte);
GO

/* ======================================================================
   2. VIEWS
   ====================================================================== */
-- Lista de Pokemon com os nomes de coluna usados na interface.
-- O total e calculado aqui, por isso nunca fica desatualizado
CREATE OR ALTER VIEW vw_pokemon_lista AS
SELECT numero_pokedex AS [Nº], nome AS [Nome], tipo_primario AS [Tipo 1], tipo_secundario AS [Tipo 2],
       geracao_nome AS [Geração], categoria, altura, peso,
       hp, ataque, defesa, ataque_especial, defesa_especial, velocidade,
       hp + ataque + defesa + ataque_especial + defesa_especial + velocidade AS [Total]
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

-- Resumo por tipo. Um Pokemon com dois tipos conta nos dois; LEFT JOIN mantem os tipos sem Pokemon
CREATE OR ALTER VIEW vw_resumo_tipo AS
SELECT t.nome AS [Tipo], COUNT(p.[Nº]) AS [Pokémon],
       CAST(AVG(1.0 * p.[Total]) AS DECIMAL(5,1)) AS [Média], MAX(p.[Total]) AS [Máximo]
FROM tipo t
LEFT JOIN vw_pokemon_lista p ON t.nome IN (p.[Tipo 1], p.[Tipo 2])
GROUP BY t.nome;
GO

-- Resumo por geracao
CREATE OR ALTER VIEW vw_resumo_geracao AS
SELECT g.nome AS [Geração], g.ano AS [Ano], COUNT(p.[Nº]) AS [Pokémon],
       CAST(AVG(1.0 * p.[Total]) AS DECIMAL(5,1)) AS [Média], MAX(p.[Total]) AS [Máximo]
FROM geracao g
LEFT JOIN vw_pokemon_lista p ON p.[Geração] = g.nome
GROUP BY g.nome, g.ano;
GO

/* ======================================================================
   3. FUNCOES (UDF)
   ====================================================================== */
-- Escalar: faz com que % _ e [ sejam procurados como texto, e nao como caracteres especiais do LIKE
CREATE OR ALTER FUNCTION fn_escapar_like (@texto VARCHAR(50))
RETURNS VARCHAR(150) AS
BEGIN
    RETURN REPLACE(REPLACE(REPLACE(@texto, '[', '[[]'), '%', '[%]'), '_', '[_]');
END
GO

-- Pesquisa de Pokemon por nome, tipo e geracao. Um parametro a NULL nao filtra
CREATE OR ALTER FUNCTION fn_pesquisar_pokemon (@texto VARCHAR(50), @tipo VARCHAR(50), @geracao VARCHAR(50))
RETURNS TABLE AS RETURN
    SELECT * FROM vw_pokemon_lista
    WHERE [Nome] LIKE '%' + dbo.fn_escapar_like(ISNULL(@texto, '')) + '%'
      AND (@tipo IS NULL OR @tipo IN ([Tipo 1], [Tipo 2]))
      AND (@geracao IS NULL OR [Geração] = @geracao);
GO

-- Familia de um Pokemon: todos os que estao na mesma cadeia evolutiva (vazia se nao tiver cadeia)
CREATE OR ALTER FUNCTION fn_familia_pokemon (@numero INT)
RETURNS TABLE AS RETURN
    SELECT p.numero_pokedex, p.nome
    FROM pokemon eu
    JOIN pokemon p ON p.cadeia_evolutiva_id = eu.cadeia_evolutiva_id
    WHERE eu.numero_pokedex = @numero;
GO

/* ======================================================================
   4. STORED PROCEDURES
   ====================================================================== */
-- Detalhes de um Pokemon: 4 result sets (habilidades, evolucoes, movimentos, familia)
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
    ORDER BY CASE WHEN [Nível] IS NULL THEN 1 ELSE 0 END, [Nível]; -- os que nao tem nivel ficam no fim

    SELECT nome FROM fn_familia_pokemon(@numero) ORDER BY numero_pokedex;
END
GO

-- Tipos de tabela: permitem passar varias habilidades e movimentos numa so chamada.
-- As SP usam-nos, por isso tem de sair primeiro para o script poder ser corrido outra vez
DROP PROCEDURE IF EXISTS sp_adicionar_pokemon, sp_editar_pokemon;
DROP TYPE IF EXISTS tt_habilidades;
DROP TYPE IF EXISTS tt_movimentos;
GO
CREATE TYPE tt_habilidades AS TABLE (nome VARCHAR(50) NOT NULL);
GO
CREATE TYPE tt_movimentos AS TABLE (nome VARCHAR(50) NOT NULL, nivel INT NULL, metodo VARCHAR(50) NOT NULL);
GO

-- Adiciona um Pokemon com as suas habilidades e movimentos, numa transacao: ou entra tudo ou nada.
-- O maximo de 3 habilidades e garantido por trg_max_habilidades; nivel e metodo, pelos CHECK. Os limites dos valores (numero, medidas, estatisticas) sao garantidos pelos CHECK da tabela
-- Os textos tem 200 caracteres para o excesso ser recusado aqui, em vez de cortado sem aviso
CREATE OR ALTER PROCEDURE sp_adicionar_pokemon
    @numero INT, @nome VARCHAR(200), @categoria VARCHAR(200), @geracao VARCHAR(50),
    @tipo_primario VARCHAR(50), @tipo_secundario VARCHAR(50) = NULL,
    @altura DECIMAL(5,2), @peso DECIMAL(5,2),
    @hp INT, @ataque INT, @defesa INT, @ataque_especial INT, @defesa_especial INT, @velocidade INT,
    @cadeia INT = NULL,
    @habilidades tt_habilidades READONLY, @movimentos tt_movimentos READONLY -- vazias se nao forem indicadas
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON; -- qualquer erro desfaz a transacao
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
    IF @cadeia IS NOT NULL AND NOT EXISTS (SELECT 1 FROM cadeia_evolutiva WHERE id = @cadeia)
        THROW 50003, N'Essa cadeia evolutiva não existe.', 1;

    BEGIN TRANSACTION;
    INSERT INTO pokemon (numero_pokedex, nome, altura, peso, categoria, geracao_nome, tipo_primario, tipo_secundario,
                         hp, ataque, defesa, ataque_especial, defesa_especial, velocidade, cadeia_evolutiva_id)
    VALUES (@numero, @nome, @altura, @peso, @categoria, @geracao, @tipo_primario, @tipo_secundario,
            @hp, @ataque, @defesa, @ataque_especial, @defesa_especial, @velocidade, @cadeia);

    INSERT INTO pokemon_habilidade (numero_pokedex, habilidade_nome)
    SELECT @numero, nome FROM @habilidades;

    INSERT INTO pokemon_movimento (numero_pokedex, movimento_nome, nivel, metodo)
    SELECT @numero, nome, nivel, metodo FROM @movimentos;
    COMMIT;
END
GO

-- Edita um Pokemon (o numero identifica-o e nao muda) e substitui as suas habilidades e movimentos, numa transacao.
-- Os valores invalidos sao recusados pelos CHECK, pelas chaves estrangeiras e pelos triggers
CREATE OR ALTER PROCEDURE sp_editar_pokemon
    @numero INT, @nome VARCHAR(200), @categoria VARCHAR(200), @geracao VARCHAR(50),
    @tipo_primario VARCHAR(50), @tipo_secundario VARCHAR(50) = NULL,
    @altura DECIMAL(5,2), @peso DECIMAL(5,2),
    @hp INT, @ataque INT, @defesa INT, @ataque_especial INT, @defesa_especial INT, @velocidade INT,
    @cadeia INT = NULL,
    @habilidades tt_habilidades READONLY, @movimentos tt_movimentos READONLY -- se vierem vazias, ficam sem nenhum
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET @nome = LTRIM(RTRIM(@nome));
    SET @categoria = LTRIM(RTRIM(@categoria));

    IF EXISTS (SELECT 1 FROM pokemon WHERE nome = @nome AND numero_pokedex <> @numero)
        THROW 50003, N'Já existe um Pokémon com esse nome.', 1;

    BEGIN TRANSACTION;
    UPDATE pokemon
    SET nome = @nome, categoria = @categoria, geracao_nome = @geracao,
        tipo_primario = @tipo_primario, tipo_secundario = @tipo_secundario, altura = @altura, peso = @peso,
        hp = @hp, ataque = @ataque, defesa = @defesa, ataque_especial = @ataque_especial,
        defesa_especial = @defesa_especial, velocidade = @velocidade, cadeia_evolutiva_id = @cadeia
    WHERE numero_pokedex = @numero;
    IF @@ROWCOUNT = 0
        THROW 50001, N'Pokémon não encontrado.', 1;

    DELETE FROM pokemon_habilidade WHERE numero_pokedex = @numero;
    INSERT INTO pokemon_habilidade (numero_pokedex, habilidade_nome)
    SELECT @numero, nome FROM @habilidades;

    DELETE FROM pokemon_movimento WHERE numero_pokedex = @numero;
    INSERT INTO pokemon_movimento (numero_pokedex, movimento_nome, nivel, metodo)
    SELECT @numero, nome, nivel, metodo FROM @movimentos;
    COMMIT;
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

/* ======================================================================
   5. TRIGGERS
   ====================================================================== */
-- So para regras que dependem de outras linhas; as que olham para uma so linha sao CHECK (ddl.sql)
DROP TRIGGER IF EXISTS trg_pokemon_validar;
DROP FUNCTION IF EXISTS fn_total_stats;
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

-- Evolucoes coerentes: os dois Pokemon sao da mesma cadeia e nao ha ciclos
CREATE OR ALTER TRIGGER trg_evolucao_validar ON evolucao AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) RETURN;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN pokemon a ON a.numero_pokedex = i.numero_pokedex_anterior
               JOIN pokemon s ON s.numero_pokedex = i.numero_pokedex_seguinte
               WHERE a.cadeia_evolutiva_id IS NULL OR s.cadeia_evolutiva_id IS NULL
                  OR a.cadeia_evolutiva_id <> s.cadeia_evolutiva_id)
        THROW 50002, N'Os dois Pokémon da evolução têm de pertencer à mesma cadeia evolutiva.', 1;

    -- Segue as evolucoes a partir do "seguinte": se voltar ao "anterior", ha um ciclo.
    -- O passo limita a procura, para um ciclo que nao passe pelo inicio nao a tornar infinita
    DECLARE @ciclo BIT = 0;
    WITH caminho AS (
        SELECT numero_pokedex_anterior AS inicio, numero_pokedex_seguinte AS atual, 1 AS passo
        FROM inserted
        UNION ALL
        SELECT c.inicio, e.numero_pokedex_seguinte, c.passo + 1
        FROM caminho c
        JOIN evolucao e ON e.numero_pokedex_anterior = c.atual
        WHERE c.atual <> c.inicio AND c.passo < 50
    )
    SELECT @ciclo = 1 FROM caminho WHERE atual = inicio;
    IF @ciclo = 1
        THROW 50002, N'Esta evolução criaria um ciclo.', 1;
END
GO

-- A mesma regra do lado do pokemon: mudar-lhe a cadeia nao pode separa-lo das suas evolucoes
CREATE OR ALTER TRIGGER trg_pokemon_cadeia ON pokemon AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(cadeia_evolutiva_id) RETURN;

    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN evolucao e ON i.numero_pokedex IN (e.numero_pokedex_anterior, e.numero_pokedex_seguinte)
               JOIN pokemon a ON a.numero_pokedex = e.numero_pokedex_anterior
               JOIN pokemon s ON s.numero_pokedex = e.numero_pokedex_seguinte
               WHERE a.cadeia_evolutiva_id IS NULL OR s.cadeia_evolutiva_id IS NULL
                  OR a.cadeia_evolutiva_id <> s.cadeia_evolutiva_id)
        THROW 50002, N'Este Pokémon tem evoluções na cadeia atual. Apaga-as primeiro para poder mudar a cadeia.', 1;
END
GO

/* ======================================================================
   6. PERMISSOES
   ====================================================================== */
-- Dois papeis (roles). Podem ser atribuidos a qualquer utilizador da base de dados:
--   pokedex_leitor: so consulta
--   pokedex_editor: consulta, adiciona, edita e remove
-- Pode ser corrido varias vezes. Precisa de permissao para criar roles e utilizadores (ex.: db_owner)
IF DATABASE_PRINCIPAL_ID('pokedex_leitor') IS NULL CREATE ROLE pokedex_leitor;
IF DATABASE_PRINCIPAL_ID('pokedex_editor') IS NULL CREATE ROLE pokedex_editor;
GO

-- Leitor
GRANT SELECT ON geracao TO pokedex_leitor;
GRANT SELECT ON tipo TO pokedex_leitor;
GRANT SELECT ON habilidade TO pokedex_leitor;
GRANT SELECT ON cadeia_evolutiva TO pokedex_leitor;
GRANT SELECT ON movimento TO pokedex_leitor;
GRANT SELECT ON evolucao TO pokedex_leitor;
GRANT SELECT ON pokemon_habilidade TO pokedex_leitor;
GRANT SELECT ON pokemon_movimento TO pokedex_leitor;
GRANT SELECT ON pokemon TO pokedex_leitor;
GRANT SELECT ON vw_pokemon_lista TO pokedex_leitor;
GRANT SELECT ON vw_movimentos_pokemon TO pokedex_leitor;
GRANT SELECT ON vw_resumo_tipo TO pokedex_leitor;
GRANT SELECT ON vw_resumo_geracao TO pokedex_leitor;
GRANT SELECT ON fn_pesquisar_pokemon TO pokedex_leitor;
GRANT SELECT ON fn_familia_pokemon TO pokedex_leitor;
GRANT EXECUTE ON sp_detalhes_pokemon TO pokedex_leitor;
GO

-- Editor: tudo o que o leitor pode, mais as alteracoes
ALTER ROLE pokedex_leitor ADD MEMBER pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON geracao TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON tipo TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON habilidade TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON cadeia_evolutiva TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON movimento TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON evolucao TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON pokemon_habilidade TO pokedex_editor;
GRANT INSERT, UPDATE, DELETE ON pokemon_movimento TO pokedex_editor;
-- Na tabela pokemon so edita: adicionar e remover faz-se pelas stored procedures
GRANT UPDATE ON pokemon TO pokedex_editor;
GRANT EXECUTE ON sp_adicionar_pokemon TO pokedex_editor;
GRANT EXECUTE ON sp_editar_pokemon TO pokedex_editor;
GRANT EXECUTE ON sp_remover_pokemon TO pokedex_editor;
GRANT EXECUTE ON TYPE::tt_habilidades TO pokedex_editor;
GRANT EXECUTE ON TYPE::tt_movimentos TO pokedex_editor;
GO

-- Utilizadores de teste, sem login: servem para experimentar com EXECUTE AS
IF DATABASE_PRINCIPAL_ID('teste_leitor') IS NULL CREATE USER teste_leitor WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID('teste_editor') IS NULL CREATE USER teste_editor WITHOUT LOGIN;
ALTER ROLE pokedex_leitor ADD MEMBER teste_leitor;
ALTER ROLE pokedex_editor ADD MEMBER teste_editor;
GO

-- Experimentar (o DELETE tem de ser recusado):
--   EXECUTE AS USER = 'teste_leitor';
--   SELECT * FROM vw_pokemon_lista;
--   DELETE FROM evolucao;
--   REVERT;
--
-- Para a aplicacao entrar como leitor e preciso um login (criado por um administrador do servidor)
-- e por esse utilizador na ConnStr do Program.cs:
--   CREATE LOGIN pokedex_consulta WITH PASSWORD = '...';
--   CREATE USER pokedex_consulta FOR LOGIN pokedex_consulta;
--   ALTER ROLE pokedex_leitor ADD MEMBER pokedex_consulta;
GO

/* ======================================================================
   7. TESTES AUTOMATICOS
   ====================================================================== */
-- Correr como dono da base de dados (usa EXECUTE AS).
-- Cada teste corre numa transacao que e sempre desfeita: os dados ficam como estavam.

SET NOCOUNT ON;
DROP PROCEDURE IF EXISTS #testar;
DROP TABLE IF EXISTS #resultados;
CREATE TABLE #resultados (id INT IDENTITY PRIMARY KEY, resultado VARCHAR(6), teste NVARCHAR(100), mensagem NVARCHAR(300));
GO

-- @esperado: parte da mensagem de erro que deve aparecer; NULL se a instrucao deve ser aceite
CREATE PROCEDURE #testar @teste NVARCHAR(100), @sql NVARCHAR(MAX), @esperado NVARCHAR(100) = NULL AS
BEGIN
    DECLARE @erro NVARCHAR(300) = NULL;
    BEGIN TRY
        BEGIN TRANSACTION;
        EXEC (@sql);
    END TRY
    BEGIN CATCH
        SET @erro = LEFT(ERROR_MESSAGE(), 300);
    END CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;

    INSERT INTO #resultados (resultado, teste, mensagem)
    VALUES (CASE WHEN (@esperado IS NULL AND @erro IS NULL) OR CHARINDEX(@esperado, @erro) > 0 THEN 'OK' ELSE 'FALHOU' END,
            @teste, ISNULL(@erro, N'(aceite)'));
END
GO

/* CHECK e chaves */
EXEC #testar N'HP 300', N'UPDATE pokemon SET hp = 300 WHERE numero_pokedex = 6', N'CK_pokemon_stats';
EXEC #testar N'Dois tipos iguais', N'UPDATE pokemon SET tipo_secundario = tipo_primario WHERE numero_pokedex = 6', N'CK_pokemon_tipos';
EXEC #testar N'Nome repetido', N'UPDATE pokemon SET nome = ''Bulbasaur'' WHERE numero_pokedex = 6', N'UQ_pokemon_nome';
EXEC #testar N'Tipo que não existe', N'UPDATE pokemon SET tipo_primario = ''Nada'' WHERE numero_pokedex = 6', N'FK_pokemon_tipo_primario';
EXEC #testar N'Poder negativo', N'UPDATE movimento SET poder = -50 WHERE nome = ''Surf''', N'CK_movimento_poder';
EXEC #testar N'Evoluir para si próprio', N'INSERT INTO evolucao (numero_pokedex_anterior, condicao, numero_pokedex_seguinte) VALUES (3, ''teste'', 3)', N'CK_evolucao_seguinte';

/* Triggers */
EXEC #testar N'Ciclo: Venusaur para Bulbasaur', N'INSERT INTO evolucao (numero_pokedex_anterior, condicao, numero_pokedex_seguinte) VALUES (3, ''teste'', 1)', N'ciclo';
EXEC #testar N'Evolução entre cadeias diferentes', N'INSERT INTO evolucao (numero_pokedex_anterior, condicao, numero_pokedex_seguinte) VALUES (3, ''teste'', 4)', N'mesma cadeia';
EXEC #testar N'Mudar a cadeia de quem tem evoluções', N'UPDATE pokemon SET cadeia_evolutiva_id = NULL WHERE numero_pokedex = 3', N'Apaga-as primeiro';
EXEC #testar N'Mais de 3 habilidades', N'INSERT INTO pokemon_habilidade SELECT TOP 4 1, nome FROM habilidade
    WHERE nome NOT IN (SELECT habilidade_nome FROM pokemon_habilidade WHERE numero_pokedex = 1)', N'mais de 3 habilidades';

/* Stored procedures. O THROW no fim de alguns testes confirma o resultado */
DECLARE @dados NVARCHAR(MAX) = N'
    DECLARE @h tt_habilidades, @m tt_movimentos;
    INSERT INTO @h SELECT TOP (@NH@) nome FROM habilidade ORDER BY nome;
    INSERT INTO @m VALUES (''Surf'', @NIVEL@, ''@METODO@'');
    EXEC @SP@ @numero = @NUM@, @nome = ''@NOME@'', @categoria = ''Teste'', @geracao = ''Kanto'', @tipo_primario = ''Fire'',
         @altura = 1, @peso = 1, @hp = 50, @ataque = 50, @defesa = 50, @ataque_especial = 50, @defesa_especial = 50,
         @velocidade = 50, @cadeia = @CADEIA@, @habilidades = @h, @movimentos = @m;';
DECLARE @novo NVARCHAR(MAX) = REPLACE(REPLACE(REPLACE(@dados, '@SP@', 'sp_adicionar_pokemon'), '@NUM@', '9999'), '@CADEIA@', 'NULL');
DECLARE @editar NVARCHAR(MAX) = REPLACE(REPLACE(@dados, '@SP@', 'sp_editar_pokemon'), '@CADEIA@', '(CADEIA)');
DECLARE @sql NVARCHAR(MAX);

SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@novo, '@NH@', '3'), '@NIVEL@', 'NULL'), '@METODO@', 'TM'), '@NOME@', 'Teste') + N'
    IF (SELECT COUNT(*) FROM pokemon_habilidade WHERE numero_pokedex = 9999) <> 3
       OR NOT EXISTS (SELECT 1 FROM pokemon_movimento WHERE numero_pokedex = 9999) THROW 50009, ''Faltam dados'', 1;';
EXEC #testar N'Adicionar com 3 habilidades e 1 movimento', @sql;
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@novo, '@NH@', '4'), '@NIVEL@', 'NULL'), '@METODO@', 'TM'), '@NOME@', 'Teste');
EXEC #testar N'Adicionar com 4 habilidades', @sql, N'mais de 3 habilidades';
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@novo, '@NH@', '1'), '@NIVEL@', 'NULL'), '@METODO@', 'Level Up'), '@NOME@', 'Teste');
EXEC #testar N'Adicionar: Level Up sem nível', @sql, N'CK_pm_nivel';
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@novo, '@NH@', '1'), '@NIVEL@', 'NULL'), '@METODO@', 'TM'), '@NOME@', 'Pikachu');
EXEC #testar N'Adicionar com nome repetido', @sql, N'Já existe um Pokémon com esse nome';

-- O Pikachu (25) mantem a sua cadeia, exceto no teste que a tenta tirar
DECLARE @cadeia NVARCHAR(20) = ISNULL((SELECT CAST(cadeia_evolutiva_id AS NVARCHAR(20)) FROM pokemon WHERE numero_pokedex = 25), N'NULL');
SET @editar = REPLACE(REPLACE(@editar, '@NIVEL@', 'NULL'), '@METODO@', 'TM');
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@editar, '(CADEIA)', @cadeia), '@NUM@', '25'), '@NH@', '2'), '@NOME@', 'Teste') + N'
    IF NOT EXISTS (SELECT 1 FROM pokemon WHERE numero_pokedex = 25 AND nome = ''Teste'' AND tipo_primario = ''Fire'')
       OR (SELECT COUNT(*) FROM pokemon_habilidade WHERE numero_pokedex = 25) <> 2
       OR (SELECT COUNT(*) FROM pokemon_movimento WHERE numero_pokedex = 25) <> 1 THROW 50009, ''Dados errados'', 1;';
EXEC #testar N'Editar: dados, habilidades e movimentos', @sql;
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@editar, '(CADEIA)', @cadeia), '@NUM@', '25'), '@NH@', '4'), '@NOME@', 'Teste');
EXEC #testar N'Editar com 4 habilidades', @sql, N'mais de 3 habilidades';
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@editar, '(CADEIA)', @cadeia), '@NUM@', '25'), '@NH@', '1'), '@NOME@', 'Charizard');
EXEC #testar N'Editar para um nome repetido', @sql, N'Já existe um Pokémon com esse nome';
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@editar, '(CADEIA)', 'NULL'), '@NUM@', '25'), '@NH@', '1'), '@NOME@', 'Teste');
EXEC #testar N'Editar: tirar a cadeia a quem tem evoluções', @sql, N'Apaga-as primeiro';
SET @sql = REPLACE(REPLACE(REPLACE(REPLACE(@editar, '(CADEIA)', 'NULL'), '@NUM@', '9998'), '@NH@', '1'), '@NOME@', 'Teste');
EXEC #testar N'Editar um Pokémon que não existe', @sql, N'não encontrado';

EXEC #testar N'Remover o Ivysaur e o que depende dele', N'EXEC sp_remover_pokemon 2;
    IF EXISTS (SELECT 1 FROM evolucao WHERE 2 IN (numero_pokedex_anterior, numero_pokedex_seguinte))
       OR EXISTS (SELECT 1 FROM pokemon_movimento WHERE numero_pokedex = 2) THROW 50009, ''Ficaram dados'', 1;';
EXEC #testar N'Remover um Pokémon que não existe', N'EXEC sp_remover_pokemon 9998', N'não encontrado';

/* Pesquisa */
EXEC #testar N'Pesquisar por % não devolve tudo', N'IF EXISTS (SELECT 1 FROM fn_pesquisar_pokemon(''%'', NULL, NULL)) THROW 50009, ''Devolveu linhas'', 1;';

/* Permissoes */
EXEC #testar N'Leitor consulta', N'EXECUTE AS USER = ''teste_leitor''; DECLARE @n INT = (SELECT COUNT(*) FROM vw_pokemon_lista);';
EXEC #testar N'Leitor apaga evoluções', N'EXECUTE AS USER = ''teste_leitor''; DELETE FROM evolucao;', N'DELETE permission';
EXEC #testar N'Leitor remove um Pokémon', N'EXECUTE AS USER = ''teste_leitor''; EXEC sp_remover_pokemon 1;', N'EXECUTE permission';
EXEC #testar N'Editor remove pela procedure', N'EXECUTE AS USER = ''teste_editor''; EXEC sp_remover_pokemon 1;';
EXEC #testar N'Editor apaga diretamente', N'EXECUTE AS USER = ''teste_editor''; DELETE FROM pokemon WHERE numero_pokedex = 1;', N'DELETE permission';
GO

SELECT resultado, teste, mensagem FROM #resultados ORDER BY id;
SELECT SUM(CASE WHEN resultado = 'OK' THEN 1 ELSE 0 END) AS passaram, COUNT(*) AS total FROM #resultados;
DROP PROCEDURE #testar;
DROP TABLE #resultados;
GO

/* ======================================================================
   8. DESEMPENHO DOS INDICES
   ====================================================================== */
-- Nao altera a base de dados: usa copias temporarias, com 200 000 linhas geradas.
-- Ver no separador Messages as "logical reads" (paginas lidas) de cada consulta, sem e com indice.

SET NOCOUNT ON;
DROP TABLE IF EXISTS #movimentos, #evolucoes;

CREATE TABLE #movimentos (numero_pokedex INT, movimento_nome VARCHAR(50), metodo VARCHAR(50), nivel INT,
    PRIMARY KEY (numero_pokedex, movimento_nome, metodo));
CREATE TABLE #evolucoes (numero_pokedex_anterior INT, condicao VARCHAR(200), numero_pokedex_seguinte INT NOT NULL,
    PRIMARY KEY (numero_pokedex_anterior, condicao));

-- 1000 nomes de movimento e 200 000 Pokemon ficticios
WITH n AS (SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_columns a CROSS JOIN sys.all_columns b)
INSERT INTO #movimentos SELECT i, CONCAT('Movimento ', i % 1000), 'TM', NULL FROM n;
WITH n AS (SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i FROM sys.all_columns a CROSS JOIN sys.all_columns b)
INSERT INTO #evolucoes SELECT i, 'Nivel 16', i + 1 FROM n;
GO

PRINT '--- SEM INDICE ---';
SET STATISTICS IO ON;
SELECT COUNT(*) AS quem_aprende FROM #movimentos WHERE movimento_nome = 'Movimento 7';
SELECT numero_pokedex_anterior FROM #evolucoes WHERE numero_pokedex_seguinte = 5000;
SET STATISTICS IO OFF;
GO

-- Os mesmos indices que em pokemon_movimento e evolucao
CREATE INDEX IX_pm_movimento       ON #movimentos (movimento_nome);
CREATE INDEX IX_evolucao_seguinte  ON #evolucoes (numero_pokedex_seguinte);
GO

PRINT '--- COM INDICE ---';
SET STATISTICS IO ON;
SELECT COUNT(*) AS quem_aprende FROM #movimentos WHERE movimento_nome = 'Movimento 7';
SELECT numero_pokedex_anterior FROM #evolucoes WHERE numero_pokedex_seguinte = 5000;
SET STATISTICS IO OFF;
GO

DROP TABLE #movimentos, #evolucoes;
GO

SET NOEXEC OFF;
GO
