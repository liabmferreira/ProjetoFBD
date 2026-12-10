USE pokemon_db;
GO

-- evolucao: chave passa a ser (numero_pokedex_anterior, condicao)
ALTER TABLE evolucao DROP CONSTRAINT PK_evolucao;
ALTER TABLE evolucao ADD CONSTRAINT PK_evolucao PRIMARY KEY (numero_pokedex_anterior, condicao);
GO

-- pokemon_movimento: nivel passa a aceitar NULL (TM / evolucao)
ALTER TABLE pokemon_movimento ALTER COLUMN nivel INT NULL;
GO
