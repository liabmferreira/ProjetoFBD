# Projeto FBD: Pokédex

- `docs/`: diagrama ER (`diagrama_er_corrigido.png`) e esquema relacional (`esquema_relacional_corrigido.png`), de acordo com `ddl.sql`
- `sql/ddl.sql`: criação da base de dados `pokemon_db` e das tabelas
- `sql/dml.sql`: povoamento
- `sql/programacao.sql`: middleware na BD
  - **índices** nas chaves estrangeiras
  - **views** `vw_pokemon_lista` e `vw_movimentos_pokemon`
  - **UDFs** `fn_pesquisar_pokemon` (tabela) e `fn_total_stats` (escalar)
  - **stored procedures** `sp_detalhes_pokemon` (3 result sets), `sp_adicionar_pokemon` (valida e insere) e `sp_remover_pokemon` (transação)
  - **triggers** `trg_pokemon_validar` (número, nome e categoria válidos, stats entre 1 e 255, altura e peso > 0), `trg_max_habilidades` (no máximo 3 por Pokémon) e `trg_evolucao_validar` (uma só cadeia por linha evolutiva, sem ciclos)
- `interface/`: aplicação C# (Windows Forms + MaterialSkin)
  - `Program.cs`: janela e ligação à BD; `Estilo.cs`: aspeto (estilo Pokémon da Nintendo DS); `fontes/`: letra VT323 (licença livre OFL)
  - separador **Pokédex**: usa a UDF de pesquisa e a SP de detalhes; o botão **Adicionar** abre um formulário (`JanelaAdicionar.cs`) que usa a SP `sp_adicionar_pokemon`, e o botão **Remover** pede confirmação e usa a SP `sp_remover_pokemon`
  - separador **Gerir Tabelas**: edita as tabelas diretamente; os triggers validam as alterações. Na tabela `pokemon` só se editam os existentes (não se adicionam nem apagam)

- `sql/p2g2_instalar.sql`: tudo num só ficheiro (tabelas + dados + middleware) para a base de dados `p2g2` no servidor da universidade (`192.168.182.10`)

## Correr

1. Correr `sql/ddl.sql`, depois `sql/dml.sql`, depois `sql/programacao.sql`.
2. Abrir `interface/PokedexFBD.csproj` no Visual Studio (Windows) e correr.
   A ligação à BD está em `ConnStr`, no início do `Program.cs`.
