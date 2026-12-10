using MaterialSkin;
using MaterialSkin.Controls;
using Microsoft.Data.SqlClient;
using System.Data;

ApplicationConfiguration.Initialize();
Application.Run(new Janela());

class Janela : MaterialForm
{
    const string ConnStr = "Server=localhost;Database=pokemon_db;Trusted_Connection=True;TrustServerCertificate=True;";

    readonly MaterialComboBox cbTabelas = new() { Width = 250, Hint = "Selecionar Tabela" };
    readonly MaterialTextBox2 txtPesquisa = new() { Width = 300, Hint = "Pesquisar Pokémon por nome..." };
    readonly DataGridView grid = new() { Dock = DockStyle.Fill };
    readonly DataGridView gridPokemon = new() { Dock = DockStyle.Fill, ReadOnly = true, SelectionMode = DataGridViewSelectionMode.FullRowSelect, MultiSelect = false };
    readonly DataGridView gridMov = new() { Dock = DockStyle.Fill, ReadOnly = true, SelectionMode = DataGridViewSelectionMode.FullRowSelect };

    // Controlos do Cartão de Detalhes (Pokédex)
    readonly Label lblNumeroNome = new() { Font = new Font("Segoe UI", 16, FontStyle.Bold), ForeColor = Color.FromArgb(198, 40, 40), AutoSize = true };
    readonly Label lblGeracao = new() { Font = new Font("Segoe UI", 9, FontStyle.Bold), ForeColor = Color.Gray, AutoSize = true };
    readonly Label lblBadgeTipo1 = new() { Font = new Font("Segoe UI", 9, FontStyle.Bold), ForeColor = Color.White, AutoSize = true, Padding = new Padding(10, 4, 10, 4), Margin = new Padding(0, 4, 6, 4) };
    readonly Label lblBadgeTipo2 = new() { Font = new Font("Segoe UI", 9, FontStyle.Bold), ForeColor = Color.White, AutoSize = true, Padding = new Padding(10, 4, 10, 4), Margin = new Padding(0, 4, 0, 4) };
    readonly Label lblInfoFisica = new() { Font = new Font("Segoe UI", 9.5f), ForeColor = Color.FromArgb(66, 66, 66), AutoSize = true, Margin = new Padding(0, 4, 0, 0) };
    readonly Label lblHabilidades = new() { Font = new Font("Segoe UI", 9.5f), ForeColor = Color.FromArgb(40, 40, 40), AutoSize = true, MaximumSize = new Size(380, 0) };
    readonly Label lblEvolucao = new() { Font = new Font("Segoe UI", 9.5f), ForeColor = Color.FromArgb(40, 40, 40), AutoSize = true, MaximumSize = new Size(380, 0), Margin = new Padding(0, 4, 0, 0) };
    readonly Label lblTotalStats = new() { Font = new Font("Segoe UI", 9.5f, FontStyle.Bold), ForeColor = Color.FromArgb(198, 40, 40), AutoSize = true };
    readonly Dictionary<string, (ProgressBar barra, Label valor)> barrasStats = new();

    SqlDataAdapter adapter = null!;
    DataTable tabela = null!;

    public Janela()
    {
        Text = "Pokédex — Base de Dados";
        Width = 1280;
        Height = 760;
        StartPosition = FormStartPosition.CenterScreen;

        var skin = MaterialSkinManager.Instance;
        skin.AddFormToManage(this);
        skin.Theme = MaterialSkinManager.Themes.LIGHT;
        skin.ColorScheme = new ColorScheme(Primary.Red600, Primary.Red800, Primary.Red100, Accent.LightBlue200, TextShade.WHITE);

        cbTabelas.Items.AddRange(new object[]
        {
            "geracao", "tipo", "habilidade", "cadeia_evolutiva", "pokemon", "movimento",
            "evolucao", "pokemon_habilidade", "pokemon_movimento"
        });

        foreach (var g in new[] { grid, gridPokemon, gridMov }) Estilizar(g);

        // --- ABA 1: POKÉDEX ---
        var btnLimpar = new MaterialButton { Text = "Limpar", Type = MaterialButton.MaterialButtonType.Outlined };
        var topoPesquisa = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 68, Padding = new Padding(12, 10, 12, 5) };
        topoPesquisa.Controls.AddRange(new Control[] { txtPesquisa, btnLimpar });

        var divisorPrincipal = new SplitContainer { Dock = DockStyle.Fill, Orientation = Orientation.Vertical, SplitterDistance = 800, Padding = new Padding(10) };
        var divisorEsquerda = new SplitContainer { Dock = DockStyle.Fill, Orientation = Orientation.Horizontal, SplitterDistance = 340 };

        var painelLista = new Panel { Dock = DockStyle.Fill };
        painelLista.Controls.Add(gridPokemon);
        painelLista.Controls.Add(CriarTituloSecao("LISTA DE POKÉMON"));

        var painelMov = new Panel { Dock = DockStyle.Fill };
        painelMov.Controls.Add(gridMov);
        painelMov.Controls.Add(CriarTituloSecao("MOVIMENTOS APRENDIDOS"));

        divisorEsquerda.Panel1.Controls.Add(painelLista);
        divisorEsquerda.Panel2.Controls.Add(painelMov);
        divisorPrincipal.Panel1.Controls.Add(divisorEsquerda);
        divisorPrincipal.Panel2.Controls.Add(CriarCartaoDetalhes());

        var abaPokemon = new TabPage("Pokédex");
        abaPokemon.Controls.Add(divisorPrincipal);
        abaPokemon.Controls.Add(topoPesquisa);

        // --- ABA 2: GESTÃO DE TABELAS ---
        var btnGuardar = new MaterialButton { Text = "Guardar Alterações" };
        var btnRecarregar = new MaterialButton { Text = "Recarregar", Type = MaterialButton.MaterialButtonType.Outlined };
        var topo = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 68, Padding = new Padding(12, 10, 12, 5) };
        topo.Controls.AddRange(new Control[] { cbTabelas, btnGuardar, btnRecarregar });

        var abaTabelas = new TabPage("Gerir Tabelas");
        abaTabelas.Controls.Add(grid);
        abaTabelas.Controls.Add(topo);

        var abas = new MaterialTabControl { Dock = DockStyle.Fill };
        abas.TabPages.Add(abaPokemon);
        abas.TabPages.Add(abaTabelas);
        var seletor = new MaterialTabSelector { Dock = DockStyle.Top, BaseTabControl = abas };

        Controls.Add(abas);
        Controls.Add(seletor);

        // Eventos
        cbTabelas.SelectedIndexChanged += (_, _) => CarregarTabela();
        btnRecarregar.Click += (_, _) => CarregarTabela();
        btnGuardar.Click += (_, _) => Guardar();
        txtPesquisa.TextChanged += (_, _) => Pesquisar();
        btnLimpar.Click += (_, _) => { txtPesquisa.Text = ""; Pesquisar(); };
        gridPokemon.SelectionChanged += (_, _) => AtualizarDetalhesEMovimentos();

        cbTabelas.SelectedIndex = 0;
        Pesquisar();
    }

    static Label CriarTituloSecao(string texto) => new()
    {
        Text = texto,
        Dock = DockStyle.Top,
        Height = 26,
        Font = new Font("Segoe UI", 9, FontStyle.Bold),
        ForeColor = Color.FromArgb(198, 40, 40),
        BackColor = Color.FromArgb(245, 245, 245),
        TextAlign = ContentAlignment.MiddleLeft,
        Padding = new Padding(6, 0, 0, 0)
    };

    Control CriarCartaoDetalhes()
    {
        var card = new MaterialCard
        {
            Dock = DockStyle.Fill,
            Padding = new Padding(18),
            BackColor = Color.White
        };

        var layout = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            FlowDirection = FlowDirection.TopDown,
            WrapContents = false,
            AutoScroll = true
        };

        // Cabeçalho com Geração, Número, Nome, Tipos e Dados Físicos
        var painelBadges = new FlowLayoutPanel { AutoSize = true, FlowDirection = FlowDirection.LeftToRight, Margin = new Padding(0, 6, 0, 4) };
        painelBadges.Controls.AddRange(new Control[] { lblBadgeTipo1, lblBadgeTipo2 });

        layout.Controls.Add(lblGeracao);
        layout.Controls.Add(lblNumeroNome);
        layout.Controls.Add(painelBadges);
        layout.Controls.Add(lblInfoFisica);
        layout.Controls.Add(CriarSeparador());

        // Secção Habilidades e Evolução
        layout.Controls.Add(lblHabilidades);
        layout.Controls.Add(lblEvolucao);
        layout.Controls.Add(CriarSeparador());

        // Secção Estatísticas
        var lblTituloStats = new Label
        {
            Text = "ESTATÍSTICAS BASE",
            Font = new Font("Segoe UI", 9.5f, FontStyle.Bold),
            ForeColor = Color.FromArgb(198, 40, 40),
            AutoSize = true,
            Margin = new Padding(0, 0, 0, 6)
        };
        layout.Controls.Add(lblTituloStats);

        var stats = new[]
        {
            ("hp", "HP"),
            ("ataque", "Ataque"),
            ("defesa", "Defesa"),
            ("ataque_especial", "Atq. Especial"),
            ("defesa_especial", "Def. Especial"),
            ("velocidade", "Velocidade")
        };

        foreach (var (coluna, nomeBonito) in stats)
        {
            var linha = new TableLayoutPanel { Width = 380, Height = 30, ColumnCount = 3, Margin = new Padding(0, 1, 0, 1) };
            linha.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 110));
            linha.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 40));
            linha.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));

            var lblNome = new Label { Text = nomeBonito, Font = new Font("Segoe UI", 9.5f), ForeColor = Color.FromArgb(80, 80, 80), TextAlign = ContentAlignment.MiddleLeft, Dock = DockStyle.Fill };
            var lblVal = new Label { Text = "0", Font = new Font("Segoe UI", 9.5f, FontStyle.Bold), ForeColor = Color.Black, TextAlign = ContentAlignment.MiddleRight, Dock = DockStyle.Fill };
            var barra = new ProgressBar { Maximum = 255, Height = 10, Dock = DockStyle.Fill, Margin = new Padding(8, 9, 0, 9) };

            linha.Controls.Add(lblNome, 0, 0);
            linha.Controls.Add(lblVal, 1, 0);
            linha.Controls.Add(barra, 2, 0);

            barrasStats[coluna] = (barra, lblVal);
            layout.Controls.Add(linha);
        }

        lblTotalStats.Margin = new Padding(0, 10, 0, 0);
        layout.Controls.Add(lblTotalStats);

        card.Controls.Add(layout);
        return card;
    }

    static Panel CriarSeparador() => new() { Width = 380, Height = 1, BackColor = Color.FromArgb(230, 230, 230), Margin = new Padding(0, 12, 0, 12) };

    static Color CorDoTipo(string tipo) => tipo.Trim().ToLower() switch
    {
        "planta" or "erva" or "grass" => Color.FromArgb(120, 200, 80),
        "fogo" or "fire" => Color.FromArgb(240, 128, 48),
        "água" or "agua" or "water" => Color.FromArgb(104, 144, 240),
        "elétrico" or "eletrico" or "electric" => Color.FromArgb(248, 208, 48),
        "veneno" or "venenoso" or "poison" => Color.FromArgb(160, 64, 160),
        "voador" or "flying" => Color.FromArgb(168, 144, 240),
        "inseto" or "bicho" or "bug" => Color.FromArgb(168, 184, 32),
        "normal" => Color.FromArgb(168, 168, 120),
        "terra" or "terrestre" or "ground" => Color.FromArgb(224, 192, 104),
        "pedra" or "rocha" or "rock" => Color.FromArgb(184, 160, 56),
        "lutador" or "luta" or "fighting" => Color.FromArgb(192, 48, 40),
        "psíquico" or "psiquico" or "psychic" => Color.FromArgb(248, 88, 136),
        "gelo" or "ice" => Color.FromArgb(152, 216, 216),
        "fantasma" or "ghost" => Color.FromArgb(112, 88, 152),
        "dragão" or "dragao" or "dragon" => Color.FromArgb(112, 56, 248),
        "aço" or "aco" or "metal" or "steel" => Color.FromArgb(184, 184, 208),
        "sombrio" or "noturno" or "trevas" or "dark" => Color.FromArgb(112, 88, 72),
        "fada" or "fairy" => Color.FromArgb(238, 153, 172),
        _ => Color.FromArgb(110, 110, 110)
    };

    static void Estilizar(DataGridView g)
    {
        g.BorderStyle = BorderStyle.None;
        g.BackgroundColor = Color.White;
        g.RowHeadersVisible = false;
        g.AllowUserToResizeRows = false;
        g.RowTemplate.Height = 32;
        g.ColumnHeadersHeight = 36;
        g.GridColor = Color.FromArgb(238, 238, 238);
        g.CellBorderStyle = DataGridViewCellBorderStyle.SingleHorizontal;
        g.EnableHeadersVisualStyles = false;
        g.ColumnHeadersDefaultCellStyle.BackColor = Color.FromArgb(211, 47, 47);
        g.ColumnHeadersDefaultCellStyle.ForeColor = Color.White;
        g.ColumnHeadersDefaultCellStyle.Font = new Font("Segoe UI", 9.5f, FontStyle.Bold);
        g.ColumnHeadersDefaultCellStyle.SelectionBackColor = Color.FromArgb(211, 47, 47);
        g.DefaultCellStyle.Font = new Font("Segoe UI", 9.5f);
        g.DefaultCellStyle.SelectionBackColor = Color.FromArgb(255, 205, 210);
        g.DefaultCellStyle.SelectionForeColor = Color.Black;
        g.AlternatingRowsDefaultCellStyle.BackColor = Color.FromArgb(250, 250, 250);
        g.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill;
    }

    DataTable Consultar(string sql, params (string, object)[] parametros)
    {
        using var conn = new SqlConnection(ConnStr);
        using var da = new SqlDataAdapter(sql, conn);
        foreach (var (nome, valor) in parametros)
            da.SelectCommand.Parameters.AddWithValue(nome, valor);
        var dt = new DataTable();
        da.Fill(dt);
        return dt;
    }

    void CarregarTabela()
    {
        try
        {
            var conn = new SqlConnection(ConnStr);
            adapter = new SqlDataAdapter($"SELECT * FROM {cbTabelas.SelectedItem}", conn);
            _ = new SqlCommandBuilder(adapter);
            tabela = new DataTable();
            adapter.Fill(tabela);
            grid.DataSource = tabela;
        }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "Erro");
        }
    }

    void Guardar()
    {
        try
        {
            grid.EndEdit();
            adapter.Update(tabela);
            CarregarTabela();
            Pesquisar();
        }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "Erro");
        }
    }

    void Pesquisar()
    {
        try
        {
            gridPokemon.DataSource = Consultar(
                @"SELECT numero_pokedex AS [Nº], nome AS [Nome], tipo_primario AS [Tipo 1], tipo_secundario AS [Tipo 2],
                         geracao_nome AS [Geração], categoria, altura, peso,
                         hp, ataque, defesa, ataque_especial, defesa_especial, velocidade
                  FROM pokemon
                  WHERE nome LIKE @q
                  ORDER BY numero_pokedex",
                ("@q", "%" + txtPesquisa.Text + "%"));

            string[] colunasOcultas = { "categoria", "altura", "peso", "hp", "ataque", "defesa", "ataque_especial", "defesa_especial", "velocidade" };
            foreach (var col in colunasOcultas)
                if (gridPokemon.Columns.Contains(col))
                    gridPokemon.Columns[col].Visible = false;
        }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "Erro");
        }
    }

    void AtualizarDetalhesEMovimentos()
    {
        if (gridPokemon.CurrentRow == null) return;
        var row = gridPokemon.CurrentRow;
        if (row.Cells["Nº"]?.Value is not int id) return;

        string nome = row.Cells["Nome"]?.Value?.ToString() ?? "";
        string t1 = row.Cells["Tipo 1"]?.Value?.ToString() ?? "";
        string t2 = row.Cells["Tipo 2"]?.Value?.ToString() ?? "";
        string geracao = row.Cells["Geração"]?.Value?.ToString() ?? "";
        string categoria = row.Cells["categoria"]?.Value?.ToString() ?? "";
        string altura = row.Cells["altura"]?.Value?.ToString() ?? "0";
        string peso = row.Cells["peso"]?.Value?.ToString() ?? "0";

        // Cabeçalho e Badges de Tipo
        lblGeracao.Text = geracao.ToUpper();
        lblNumeroNome.Text = $"#{id:D3}  {nome.ToUpper()}";
        lblInfoFisica.Text = $"{categoria}  •  Altura: {altura} m  |  Peso: {peso} kg";

        lblBadgeTipo1.Text = t1.ToUpper();
        lblBadgeTipo1.BackColor = CorDoTipo(t1);

        if (string.IsNullOrWhiteSpace(t2))
        {
            lblBadgeTipo2.Visible = false;
        }
        else
        {
            lblBadgeTipo2.Visible = true;
            lblBadgeTipo2.Text = t2.ToUpper();
            lblBadgeTipo2.BackColor = CorDoTipo(t2);
        }

        // Estatísticas e Total (BST)
        int total = 0;
        foreach (var (coluna, (barra, lblVal)) in barrasStats)
        {
            int val = Convert.ToInt32(row.Cells[coluna]?.Value ?? 0);
            total += val;
            barra.Value = Math.Clamp(val, 0, 255);
            lblVal.Text = val.ToString();
        }
        lblTotalStats.Text = $"TOTAL BASE: {total}";

        try
        {
            // Consultar Habilidades do Pokémon
            var dtHab = Consultar(
                @"SELECT h.nome FROM pokemon_habilidade ph
                  JOIN habilidade h ON h.nome = ph.habilidade_nome
                  WHERE ph.numero_pokedex = @id", ("@id", id));

            var listaHab = dtHab.AsEnumerable().Select(r => r["nome"].ToString());
            lblHabilidades.Text = "Habilidades: " + (listaHab.Any() ? string.Join(", ", listaHab) : "Nenhuma registada");

            // Consultar Evoluções do Pokémon
            var dtEvo = Consultar(
                @"SELECT p.nome, e.condicao FROM evolucao e
                  JOIN pokemon p ON p.numero_pokedex = e.numero_pokedex_seguinte
                  WHERE e.numero_pokedex_anterior = @id", ("@id", id));

            if (dtEvo.Rows.Count > 0)
            {
                var evos = dtEvo.AsEnumerable().Select(r => $"{r["nome"]} ({r["condicao"]})");
                lblEvolucao.Text = "Evolui para: " + string.Join(" / ", evos);
            }
            else
            {
                lblEvolucao.Text = "Evolui para: Forma final (não evolui)";
            }

            // Carregar Movimentos
            gridMov.DataSource = Consultar(
                @"SELECT m.nome AS [Movimento], m.tipo_nome AS [Tipo], m.categoria AS [Categoria],
                         m.poder AS [Poder], m.precisao AS [Precisão], pm.nivel AS [Nível], pm.metodo AS [Método]
                  FROM pokemon_movimento pm
                  JOIN movimento m ON m.nome = pm.movimento_nome
                  WHERE pm.numero_pokedex = @id
                  ORDER BY pm.nivel",
                ("@id", id));
        }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "Erro");
        }
    }
}