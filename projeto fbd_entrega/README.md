# Pokédex: projeto de Fundamentos de Bases de Dados

**Grupo P2G2**

Uma Pokédex é um catálogo de Pokémon. Este projeto guarda-o numa base de dados relacional em SQL Server, com uma aplicação Windows em C# para o consultar e gerir. Quem valida os dados é a base de dados, não a aplicação.

> As alterações mais recentes estão descritas na secção [Melhorias de 19 de dezembro](#melhorias-de-19-de-dezembro).

## O que está nesta pasta

| Ficheiro | Conteúdo |
|---|---|
| `sql/` | Scripts da base de dados: `ddl.sql`, `dml.sql` e `programacao.sql` |
| `app/` | Código da aplicação em C# (Windows Forms) |
| `Relatorio_Pokedex.pdf` | Relatório |
| `Apresentacao_Pokedex_8min.pdf` | Slides da apresentação |
| `ddl_2026-12-19.diff` | Alterações ao DDL feitas em 19/12, comentadas |

## Base de dados

São 9 tabelas, com 1316 registos:

- **`pokemon`**: número, nome, categoria, medidas, estatísticas, geração, tipos e cadeia evolutiva
- **`geracao`**, **`tipo`**, **`habilidade`**, **`movimento`** e **`cadeia_evolutiva`**
- **`evolucao`**: entidade fraca, identificada pelo Pokémon anterior e pela condição
- **`pokemon_habilidade`** e **`pokemon_movimento`**: relações N:M; a segunda guarda também o método e o nível

São três scripts, que se correm por esta ordem:

| Script | O que faz |
|---|---|
| `ddl.sql` | Apaga a versão anterior e cria as tabelas, as chaves e as restrições `CHECK` |
| `dml.sql` | Insere os dados |
| `programacao.sql` | Índices, views, funções, stored procedures, triggers e permissões. No fim, 27 testes automáticos e a medição dos índices, que não alteram os dados |

Regras garantidas pela base de dados, por exemplo:

- estatísticas entre 1 e 255, e dois tipos sempre diferentes (`CHECK`)
- no máximo 3 habilidades por Pokémon (trigger)
- evoluções só entre Pokémon da mesma cadeia e sem ciclos (trigger)

## Aplicação

- **Pokédex**: pesquisa por nome, tipo e geração, e mostra a ficha completa. Também permite adicionar, editar e remover Pokémon.
- **Tabelas**: edita as tabelas diretamente. Guardar usa uma transação: ou grava tudo ou nada.
- **Resumo**: estatísticas por tipo e por geração.

Os valores são enviados como parâmetros, o que evita SQL injection.

## Instalar e correr

1. Na base de dados `p2g2`, correr `sql/ddl.sql`, `sql/dml.sql` e `sql/programacao.sql`, por esta ordem. O primeiro **apaga os dados do projeto** que já lá estiverem. O último mostra o resultado dos testes.
2. Em `app/Program.cs`, pôr o utilizador e a password na `ConnStr`.
3. Abrir `app/PokedexFBD.csproj` no Visual Studio, em Windows, e correr. É preciso o .NET 8 e acesso ao servidor das aulas.

---

## Melhorias de 19 de dezembro

**O que está nesta secção foi feito em 19 de dezembro de 2026**, a partir da versão de 16 de dezembro. São os quatro pontos que a primeira versão dos slides indicava como "O que melhorávamos". O relatório e os slides já descrevem a versão atual; as capturas de ecrã e o vídeo mostram a de 16 de dezembro.

| O que estava por melhorar | O que foi feito |
|---|---|
| Mais Pokémon: hoje há 80, de 6 gerações | 133 Pokémon, de 9 gerações |
| Escolher habilidades e movimentos logo ao adicionar | O formulário Adicionar já o permite, e grava tudo de uma vez |
| Guardar a cadeia evolutiva no Pokémon e eliminar a redundância | `cadeia_evolutiva_id` passou de `evolucao` para `pokemon` |
| Utilizadores com permissões diferentes | Dois roles: `pokedex_leitor` e `pokedex_editor` |

### 1. Mais Pokémon

- Entraram 50 Pokémon novos e as gerações Alola, Galar e Paldea. A linha do Porygon (3 Pokémon) já estava nos scripts da entrega, mas não era instalada por causa do erro descrito em baixo.
- Ao todo são 1316 registos (antes eram 724).
- Medidas, estatísticas, habilidades e movimentos dos 50 novos vêm da [PokéAPI](https://pokeapi.co).
- Estão no fim de `sql/dml.sql`, separados dos dados antigos por um comentário.

### 2. Habilidades e movimentos ao adicionar

- O formulário tem agora uma lista de habilidades, uma tabela de movimentos (com método e nível) e a cadeia evolutiva.
- `sp_adicionar_pokemon` recebe as duas listas em parâmetros do tipo tabela (`tt_habilidades` e `tt_movimentos`).
- A procedure usa uma transação: se uma habilidade ou um movimento for recusado, o Pokémon também não é gravado.
- As regras continuam na base de dados: o máximo de 3 habilidades é do trigger e o nível obrigatório em Level Up é de um `CHECK`.

### 3. Cadeia evolutiva sem redundância

- **Antes:** a chave de `evolucao` é anterior + condição, mas a cadeia dependia só do anterior. Era uma dependência parcial, que violava a 2FN. O Eevee, por exemplo, repetia a mesma cadeia em 8 linhas.
- **Agora:** cada Pokémon guarda a sua cadeia uma única vez. Fica a `NULL` se não tiver família registada.
- `trg_evolucao_validar` confirma que os dois Pokémon de uma evolução são da mesma cadeia. O trigger novo, `trg_pokemon_cadeia`, impede mudar a cadeia de um Pokémon que ainda tem evoluções.
- `fn_familia_pokemon` ficou mais simples e dá as mesmas famílias que antes.
- As alterações ao DDL estão em `ddl_2026-12-19.diff`.

### 4. Permissões

| | `pokedex_leitor` | `pokedex_editor` |
|---|---|---|
| Pesquisar e ver fichas e resumos | sim | sim |
| Adicionar e remover Pokémon | não | sim, só pelas stored procedures |
| Editar tabelas | não | sim |

- Quem recusa é a base de dados. A aplicação só esconde os botões Adicionar, Remover e Guardar a quem não os pode usar.
- O script cria dois utilizadores de teste sem login. Para experimentar:

```sql
EXECUTE AS USER = 'teste_leitor';
SELECT * FROM vw_pokemon_lista;  -- funciona
DELETE FROM evolucao;            -- recusado
REVERT;
```

### 5. Editar, testes e medição dos índices (20 de dezembro)

- O botão **Editar** abre o formulário já preenchido. `sp_editar_pokemon` atualiza o Pokémon e substitui as habilidades e os movimentos, numa transação.
- O fim de `programacao.sql` corre 27 testes das regras e desfaz sempre as alterações.
- A última secção mede as páginas lidas com 200 000 linhas geradas: de 943 para 7 em `pokemon_movimento` e de 721 para 3 em `evolucao`.

### Erro corrigido

Em `sql/dml.sql`, o Leavanny estava repetido. A chave primária recusava a instrução inteira e a tabela `pokemon` ficava vazia.

### O que foi testado

- Instalação completa num SQL Server 2025 de teste, de raiz e por cima da versão anterior.
- As regras novas, as permissões dos dois roles e a chamada à procedure a partir de C#.
- A aplicação compila sem erros nem avisos. **O aspeto do formulário novo ainda não foi visto a correr no Windows.**
