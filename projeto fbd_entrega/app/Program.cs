using MaterialSkin;
using MaterialSkin.Controls;
using Microsoft.Data.SqlClient;
using System.Data;

ApplicationConfiguration.Initialize();
Application.Run(new Janela());

class Janela : MaterialForm
{
    // LIGAÇÃO À BASE DE DADOS: alterar aqui o utilizador (User Id) e a password
    const string ConnStr = "Server=192.168.182.10;Database=p2g2;User Id=p2g2;Password=ESCREVER_PASSWORD;TrustServerCertificate=True;";

    readonly ComboBox cbTabelas = new() { Dock = DockStyle.Fill, DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, Font = Estilo.Letra(22), ForeColor = Estilo.Texto, BackColor = Color.White };
    readonly TextBox txtPesquisa = new() { AutoSize = false, Dock = DockStyle.Fill, BorderStyle = BorderStyle.None, PlaceholderText = "Pesquisar Pokémon por nome...", Font = Estilo.Letra(24), ForeColor = Estilo.Texto };
    readonly ComboBox cbTipo = CriarFiltro();
    readonly ComboBox cbGeracao = CriarFiltro();
    readonly DataGridView gridTipos = new() { Dock = DockStyle.Fill, ReadOnly = true, AllowUserToAddRows = false, SelectionMode = DataGridViewSelectionMode.FullRowSelect };
    readonly DataGridView gridGeracoes = new() { Dock = DockStyle.Fill, ReadOnly = true, AllowUserToAddRows = false, SelectionMode = DataGridViewSelectionMode.FullRowSelect };
    readonly DataGridView grid = new() { Dock = DockStyle.Fill };
    readonly DataGridView gridPokemon = new() { Dock = DockStyle.Fill, ReadOnly = true, AllowUserToAddRows = false, SelectionMode = DataGridViewSelectionMode.FullRowSelect, MultiSelect = false };
    readonly DataGridView gridMov = new() { Dock = DockStyle.Fill, ReadOnly = true, AllowUserToAddRows = false, SelectionMode = DataGridViewSelectionMode.FullRowSelect };

    // Controlos do Cartão de Detalhes (Pokédex)
    readonly Cartao cartaoNome = new("Nome");
    readonly Label lblCategoria = CriarLabel(22, ContentAlignment.MiddleCenter);
    readonly PlacaTipo placaTipo1 = new();
    readonly PlacaTipo placaTipo2 = new();
    readonly Label lblGeracao = CriarLabel(22, ContentAlignment.MiddleCenter);
    readonly Label lblAltura = CriarLabel(24, ContentAlignment.MiddleLeft);
    readonly Label lblPeso = CriarLabel(24, ContentAlignment.MiddleLeft);
    readonly Label lblHabilidades = CriarLabel(20, ContentAlignment.MiddleLeft);
    readonly Label lblEvolucao = CriarLabel(20, ContentAlignment.MiddleLeft);
    readonly Label lblFamilia = CriarLabel(20, ContentAlignment.MiddleLeft);
    readonly Label lblTotalStats = CriarLabel(24, ContentAlignment.MiddleRight);
    readonly Dictionary<string, (BarraPixel barra, Label valor)> barrasStats = new();

    DataTable tabela = null!;
    string nomeTabela = "";
    bool aCarregarFiltros;

    // O que o utilizador da ConnStr pode fazer (roles pokedex_leitor e pokedex_editor, em programacao.sql)
    bool podeEditar = true;

    public Janela()
    {
        Text = "Pokédex — Base de Dados";
        var ecra = Screen.PrimaryScreen?.WorkingArea.Size ?? new Size(1280, 800);
        Size = new Size(Math.Min(1280, ecra.Width), Math.Min(820, ecra.Height));
        MinimumSize = new Size(1000, 680);
        StartPosition = FormStartPosition.CenterScreen;

        var skin = MaterialSkinManager.Instance;
        skin.EnforceBackcolorOnAllComponents = false; // as cores são as de Estilo.cs
        skin.AddFormToManage(this);
        skin.Theme = MaterialSkinManager.Themes.LIGHT;
        skin.ColorScheme = new ColorScheme(Primary.Red600, Primary.Grey900, Primary.Red100, Accent.LightBlue200, TextShade.WHITE);

        cbTabelas.Items.AddRange(new object[]
        {
            "geracao", "tipo", "habilidade", "cadeia_evolutiva", "pokemon", "movimento",
            "evolucao", "pokemon_habilidade", "pokemon_movimento"
        });

        foreach (var g in new[] { grid, gridPokemon, gridMov, gridTipos, gridGeracoes }) Estilizar(g);

        // --- ABA 1: POKÉDEX ---
        var btnLimpar = new BotaoDS("LIMPAR", 100, 48);
        var caixaPesquisa = new Cartao { Padding = new Padding(14, 8, 18, 10) };
        caixaPesquisa.Controls.Add(txtPesquisa);

        var btnAdicionar = new BotaoDS("ADICIONAR", 130, 48);
        var btnRemover = new BotaoDS("REMOVER", 120, 48);
        var btnEditar = new BotaoDS("EDITAR", 120, 48);

        var topoPesquisa = CriarTabuleiro(new[] { -100, 110, 140, 130 }, new[] { -100 });
        topoPesquisa.Controls.Add(caixaPesquisa, 0, 0);
        topoPesquisa.Controls.Add(btnLimpar, 1, 0);
        topoPesquisa.Controls.Add(btnAdicionar, 2, 0);
        topoPesquisa.Controls.Add(btnRemover, 3, 0);

        var caixaTipo = new Cartao { Padding = new Padding(10, 6, 14, 10) };
        caixaTipo.Controls.Add(cbTipo);
        var caixaGeracao = new Cartao { Padding = new Padding(10, 6, 14, 10) };
        caixaGeracao.Controls.Add(cbGeracao);
        var filtros = CriarTabuleiro(new[] { -50, -50, 130 }, new[] { -100 });
        filtros.Controls.Add(caixaTipo, 0, 0);
        filtros.Controls.Add(caixaGeracao, 1, 0);
        filtros.Controls.Add(btnEditar, 2, 0);

        var cartaoLista = new Cartao("LISTA DE POKÉMON");
        cartaoLista.Controls.Add(gridPokemon);
        var cartaoMov = new Cartao("MOVIMENTOS APRENDIDOS", lados: true);
        cartaoMov.Controls.Add(gridMov);

        var esquerda = CriarTabuleiro(new[] { -100 }, new[] { 60, 60, -60, -40 });
        esquerda.Controls.Add(topoPesquisa, 0, 0);
        esquerda.Controls.Add(filtros, 0, 1);
        esquerda.Controls.Add(cartaoLista, 0, 2);
        esquerda.Controls.Add(cartaoMov, 0, 3);

        var principal = CriarTabuleiro(new[] { -62, -38 }, new[] { -100 });
        principal.Padding = new Padding(8, 6, 8, 4);
        principal.Controls.Add(esquerda, 0, 0);
        principal.Controls.Add(CriarCartaoDetalhes(), 1, 0);

        var abaPokemon = new PaginaGrelha("Pokédex");
        abaPokemon.Controls.Add(principal);

        // --- ABA 2: GESTÃO DE TABELAS ---
        var btnGuardar = new BotaoDS("GUARDAR", 150, 48);
        var btnRecarregar = new BotaoDS("RECARREGAR", 160, 48);
        var caixaTabelas = new Cartao { Padding = new Padding(10, 8, 14, 10) };
        caixaTabelas.Controls.Add(cbTabelas);

        var topo = CriarTabuleiro(new[] { 300, 160, 170, -100 }, new[] { -100 });
        topo.Controls.Add(caixaTabelas, 0, 0);
        topo.Controls.Add(btnGuardar, 1, 0);
        topo.Controls.Add(btnRecarregar, 2, 0);

        var cartaoTabela = new Cartao("GERIR TABELAS");
        cartaoTabela.Controls.Add(grid);

        var gestao = CriarTabuleiro(new[] { -100 }, new[] { 60, -100 });
        gestao.Padding = new Padding(8, 6, 8, 4);
        gestao.Controls.Add(topo, 0, 0);
        gestao.Controls.Add(cartaoTabela, 0, 1);

        var abaTabelas = new PaginaGrelha("Gerir Tabelas");
        abaTabelas.Controls.Add(gestao);

        // --- ABA 3: RESUMO ---
        var cartaoTipos = new Cartao("ESTATÍSTICAS POR TIPO");
        cartaoTipos.Controls.Add(gridTipos);
        var cartaoGeracoes = new Cartao("ESTATÍSTICAS POR GERAÇÃO");
        cartaoGeracoes.Controls.Add(gridGeracoes);
        var resumo = CriarTabuleiro(new[] { -50, -50 }, new[] { -100 });
        resumo.Padding = new Padding(8, 6, 8, 4);
        resumo.Controls.Add(cartaoTipos, 0, 0);
        resumo.Controls.Add(cartaoGeracoes, 1, 0);
        var abaResumo = new PaginaGrelha("Resumo");
        abaResumo.Controls.Add(resumo);

        // --- MENU ---
        var abas = new MaterialTabControl { Dock = DockStyle.Fill };
        abas.TabPages.Add(abaPokemon);
        abas.TabPages.Add(abaTabelas);
        abas.TabPages.Add(abaResumo);

        var menuPokedex = new BotaoDS("POKÉDEX", 220, 56, bola: true) { Selecionado = true };
        var menuTabelas = new BotaoDS("TABELAS", 220, 56, bola: false);
        var menuResumo = new BotaoDS("RESUMO", 220, 56, bola: false);
        var menu = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 64, Padding = new Padding(8, 0, 0, 0), BackColor = Color.FromArgb(226, 226, 230) };
        menu.Controls.AddRange(new Control[] { menuPokedex, menuTabelas, menuResumo });

        Controls.Add(abas);
        Controls.Add(menu);

        menuPokedex.Click += (_, _) => abas.SelectedIndex = 0;
        menuTabelas.Click += (_, _) => abas.SelectedIndex = 1;
        menuResumo.Click += (_, _) => abas.SelectedIndex = 2;
        abas.SelectedIndexChanged += (_, _) =>
        {
            menuPokedex.Selecionado = abas.SelectedIndex == 0;
            menuTabelas.Selecionado = abas.SelectedIndex == 1;
            menuResumo.Selecionado = abas.SelectedIndex == 2;
            if (abas.SelectedIndex == 2) CarregarResumo();
        };

        // Eventos
        cbTabelas.SelectedIndexChanged += (_, _) => CarregarTabela();
        btnRecarregar.Click += (_, _) => CarregarTabela();
        btnGuardar.Click += (_, _) => Guardar();
        txtPesquisa.TextChanged += (_, _) => Pesquisar();
        cbTipo.SelectedIndexChanged += (_, _) => { if (!aCarregarFiltros) Pesquisar(); };
        cbGeracao.SelectedIndexChanged += (_, _) => { if (!aCarregarFiltros) Pesquisar(); };
        btnLimpar.Click += (_, _) => { LimparFiltros(); Pesquisar(); };
        btnAdicionar.Click += (_, _) => AbrirFormulario();
        btnEditar.Click += (_, _) => EditarPokemon();
        grid.DataError += (_, e) =>
        {
            // Ex.: letras numa coluna de números
            MessageBox.Show(this, $"Valor inválido na coluna {grid.Columns[e.ColumnIndex].Name}.", "Erro");
            e.Cancel = true;
        };
        btnRemover.Click += (_, _) => RemoverPokemon();
        gridPokemon.SelectionChanged += (_, _) => AtualizarDetalhesEMovimentos();

        LerPermissoes();
        btnAdicionar.Visible = btnEditar.Visible = btnRemover.Visible = btnGuardar.Visible = podeEditar;
        if (!podeEditar) Text += " (só consulta)";

        cbTabelas.SelectedIndex = 0;
        CarregarFiltros();
        Pesquisar();
    }

    // Cabeçalho vermelho por cima da barra de título do MaterialForm
    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        var g = e.Graphics;
        using var vermelho = new SolidBrush(Estilo.Vermelho);
        using var escuro = new SolidBrush(Estilo.VermelhoEscuro);
        using var linha = new SolidBrush(Estilo.Preto);
        g.FillRectangle(vermelho, 0, 24, Width, 40);
        g.FillRectangle(escuro, 0, 24, 10, 40);
        g.FillRectangle(escuro, Width - 10, 24, 10, 40);
        g.FillRectangle(linha, 0, 60, Width, 4);
        Estilo.Icone(g, true, 18, 26, 2);
        Estilo.TextoSombra(g, "POKÉDEX", 34, new Rectangle(52, 24, 400, 36), Color.White, Estilo.VermelhoEscuro, TextFormatFlags.Left);
    }

    static Label CriarLabel(int px, ContentAlignment alinhar) => new()
    {
        Dock = DockStyle.Fill,
        Margin = Padding.Empty,
        Font = Estilo.Letra(px),
        ForeColor = Estilo.Texto,
        BackColor = Color.White,
        TextAlign = alinhar,
        AutoEllipsis = true,
        UseMnemonic = false
    };

    static ComboBox CriarFiltro() => new() { Dock = DockStyle.Fill, DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, Font = Estilo.Letra(22), ForeColor = Estilo.Texto, BackColor = Color.White };

    // Medidas positivas são píxeis, negativas são percentagens
    static Tabuleiro CriarTabuleiro(int[] colunas, int[] linhas)
    {
        var t = new Tabuleiro { Dock = DockStyle.Fill, ColumnCount = colunas.Length, RowCount = linhas.Length };
        foreach (int c in colunas) t.ColumnStyles.Add(new ColumnStyle(c < 0 ? SizeType.Percent : SizeType.Absolute, Math.Abs(c)));
        foreach (int l in linhas) t.RowStyles.Add(new RowStyle(l < 0 ? SizeType.Percent : SizeType.Absolute, Math.Abs(l)));
        return t;
    }

    Control CriarCartaoDetalhes()
    {
        // Nome e categoria
        cartaoNome.Controls.Add(lblCategoria);

        // Tipos
        var tipos = CriarTabuleiro(new[] { -50, -50 }, new[] { -100 });
        placaTipo1.Dock = placaTipo2.Dock = DockStyle.Fill;
        tipos.Controls.Add(placaTipo1, 0, 0);
        tipos.Controls.Add(placaTipo2, 1, 0);

        // Geração, altura e peso
        var cartaoGeracao = new Cartao();
        cartaoGeracao.Controls.Add(lblGeracao);
        var medidas = CriarTabuleiro(new[] { -100 }, new[] { -50, 4, -50 });
        medidas.Controls.Add(lblAltura, 0, 0);
        medidas.Controls.Add(new LinhaPontos(), 0, 1);
        medidas.Controls.Add(lblPeso, 0, 2);
        var cartaoMedidas = new Cartao();
        cartaoMedidas.Controls.Add(medidas);
        var fisico = CriarTabuleiro(new[] { -42, -58 }, new[] { -100 });
        fisico.Controls.Add(cartaoGeracao, 0, 0);
        fisico.Controls.Add(cartaoMedidas, 1, 0);

        // Habilidades e evolução
        var textos = CriarTabuleiro(new[] { -100 }, new[] { -33, -33, -34 });
        textos.Controls.Add(lblHabilidades, 0, 0);
        textos.Controls.Add(lblEvolucao, 0, 1);
        textos.Controls.Add(lblFamilia, 0, 2);
        var cartaoTextos = new Cartao(lados: true);
        cartaoTextos.Controls.Add(textos);

        // Estatísticas
        var stats = new[]
        {
            ("hp", "HP"),
            ("ataque", "Ataque"),
            ("defesa", "Defesa"),
            ("ataque_especial", "Atq. Especial"),
            ("defesa_especial", "Def. Especial"),
            ("velocidade", "Velocidade")
        };
        var linhas = CriarTabuleiro(new[] { 130, 40, -100 }, Enumerable.Repeat(-10, stats.Length + 1).ToArray());
        for (int i = 0; i < stats.Length; i++)
        {
            var (coluna, nomeBonito) = stats[i];
            var lblNome = CriarLabel(20, ContentAlignment.MiddleLeft);
            lblNome.Text = nomeBonito;
            var lblVal = CriarLabel(20, ContentAlignment.MiddleRight);
            lblVal.Text = "0";
            var barra = new BarraPixel { Margin = new Padding(8, 0, 2, 0) };
            linhas.Controls.Add(lblNome, 0, i);
            linhas.Controls.Add(lblVal, 1, i);
            linhas.Controls.Add(barra, 2, i);
            barrasStats[coluna] = (barra, lblVal);
        }
        lblTotalStats.ForeColor = Estilo.Vermelho;
        linhas.Controls.Add(lblTotalStats, 0, stats.Length);
        linhas.SetColumnSpan(lblTotalStats, 3);
        var cartaoStats = new Cartao("ESTATÍSTICAS BASE");
        cartaoStats.Controls.Add(linhas);

        var tudo = CriarTabuleiro(new[] { -100 }, new[] { 80, 44, 94, 120, -100 });
        tudo.Controls.Add(cartaoNome, 0, 0);
        tudo.Controls.Add(tipos, 0, 1);
        tudo.Controls.Add(fisico, 0, 2);
        tudo.Controls.Add(cartaoTextos, 0, 3);
        tudo.Controls.Add(cartaoStats, 0, 4);
        return tudo;
    }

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
        g.RowTemplate.Height = 30;
        g.ColumnHeadersHeightSizeMode = DataGridViewColumnHeadersHeightSizeMode.DisableResizing;
        g.ColumnHeadersHeight = 32;
        g.GridColor = Estilo.Grelha;
        g.CellBorderStyle = DataGridViewCellBorderStyle.SingleHorizontal;
        g.ColumnHeadersBorderStyle = DataGridViewHeaderBorderStyle.None;
        g.EnableHeadersVisualStyles = false;
        g.ColumnHeadersDefaultCellStyle.BackColor = Estilo.Carvao;
        g.ColumnHeadersDefaultCellStyle.ForeColor = Color.White;
        g.ColumnHeadersDefaultCellStyle.Font = Estilo.Letra(20);
        g.ColumnHeadersDefaultCellStyle.SelectionBackColor = Estilo.Carvao;
        g.DefaultCellStyle.Font = Estilo.Letra(20);
        g.DefaultCellStyle.ForeColor = Estilo.Texto;
        g.DefaultCellStyle.SelectionBackColor = Estilo.AzulClaro;
        g.DefaultCellStyle.SelectionForeColor = Color.Black;
        g.AlternatingRowsDefaultCellStyle.BackColor = Color.FromArgb(247, 248, 250);
        g.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill;
        g.CellPainting += PintarTipo;
    }

    // Nas colunas de tipo, mostra uma placa com a cor do tipo em vez do texto
    static void PintarTipo(object? sender, DataGridViewCellPaintingEventArgs e)
    {
        if (e.RowIndex < 0 || e.ColumnIndex < 0 || e.Graphics == null) return;
        if (((DataGridView)sender!).Columns[e.ColumnIndex].Name is not ("Tipo 1" or "Tipo 2" or "Tipo")) return;
        string tipo = e.Value?.ToString() ?? "";
        if (tipo == "") return;
        e.PaintBackground(e.CellBounds, (e.State & DataGridViewElementStates.Selected) != 0);
        var r = new Rectangle(e.CellBounds.X + 2, e.CellBounds.Y + 3, Math.Min(e.CellBounds.Width - 6, 100), e.CellBounds.Height - 7);
        PlacaTipo.Desenhar(e.Graphics, r, tipo.ToUpper(), CorDoTipo(tipo), 19);
        e.Handled = true;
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

    // Executa uma stored procedure e devolve todos os result sets
    DataSet Procedimento(string nome, params (string, object)[] parametros)
    {
        using var conn = new SqlConnection(ConnStr);
        using var da = new SqlDataAdapter(nome, conn);
        da.SelectCommand.CommandType = CommandType.StoredProcedure;
        foreach (var (param, valor) in parametros)
            da.SelectCommand.Parameters.AddWithValue(param, valor);
        var ds = new DataSet();
        da.Fill(ds);
        return ds;
    }

    // O servidor identifica a restrição violada pelo nome; aqui traduz-se para uma mensagem legível.
    // Os erros dos triggers e das stored procedures (THROW) já trazem a sua mensagem
    static readonly (string restricao, string mensagem)[] mensagens =
    {
        ("CK_pokemon_numero", "O número tem de estar entre 1 e 9999."),
        ("CK_pokemon_medidas", "A altura e o peso têm de ser maiores que 0."),
        ("CK_pokemon_stats", "As estatísticas têm de estar entre 1 e 255."),
        ("CK_pokemon_textos", "O nome e a categoria não podem ficar vazios e só podem ter letras, números, espaços e . : ' -"),
        ("CK_pokemon_tipos", "Os dois tipos têm de ser diferentes."),
        ("UQ_pokemon_nome", "Já existe um Pokémon com esse nome."),
        ("CK_movimento_categoria", "A categoria do movimento tem de ser Physical, Special ou Status."),
        ("CK_movimento_poder", "O poder tem de estar entre 1 e 250, ou vazio se não se aplicar."),
        ("CK_movimento_precisao", "A precisão tem de estar entre 1 e 100, ou vazia se não se aplicar."),
        ("CK_geracao_ano", "O ano da geração tem de estar entre 1996 e 2100."),
        ("CK_evolucao_seguinte", "Um Pokémon não pode evoluir para si próprio."),
        ("CK_pm_metodo", "O método tem de ser Level Up, TM ou Evolution."),
        ("CK_pm_nivel", "O nível (1 a 100) é obrigatório em Level Up e tem de ficar vazio em TM."),
        ("PK_pokemon_habilidade", "Esse Pokémon já tem essa habilidade."),
        ("PK_pokemon_movimento", "Esse Pokémon já tem esse movimento com o mesmo método."),
        ("PK_", "Já existe um registo com essa chave."),
        ("FK_", "Esse valor não existe na tabela relacionada, ou ainda está a ser usado noutra tabela.")
    };

    public static string MensagemErro(Exception ex)
    {
        if (ex is SqlException { Number: 229 }) return "Este utilizador não tem permissão para fazer isso.";
        // 547: CHECK ou chave estrangeira; 2601 e 2627: valor repetido
        if (ex is SqlException { Number: 547 or 2601 or 2627 })
            foreach (var (restricao, mensagem) in mensagens)
                if (ex.Message.Contains(restricao)) return mensagem;
        return ex.Message;
    }

    // Esconder os botões é só para a interface ser clara: quem recusa as alterações é a base de dados
    void LerPermissoes()
    {
        try
        {
            podeEditar = (int)Consultar("SELECT ISNULL(HAS_PERMS_BY_NAME('dbo.sp_adicionar_pokemon', 'OBJECT', 'EXECUTE'), 0) AS p").Rows[0]["p"] == 1;
        }
        catch (SqlException)
        {
            // Sem ligação: o erro aparece a seguir, ao carregar os dados
        }
    }

    void CarregarTabela()
    {
        try
        {
            string nome = cbTabelas.SelectedItem!.ToString()!; // vem da lista fixa, não de texto do utilizador
            tabela = Consultar($"SELECT * FROM {nome}");
            nomeTabela = nome;
            grid.DataSource = tabela;

            // Aqui só se editam os Pokémon existentes: para adicionar e remover há botões no separador Pokédex
            bool fixa = nome == "pokemon";
            grid.ReadOnly = !podeEditar;
            grid.AllowUserToAddRows = podeEditar && !fixa;
            grid.AllowUserToDeleteRows = podeEditar && !fixa;
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
        }
    }

    void Guardar()
    {
        try
        {
            grid.EndEdit();
            BindingContext![tabela].EndCurrentEdit();
            GravarAlteracoes(ConnStr, nomeTabela, tabela);
            CarregarTabela();
            CarregarFiltros();
            Pesquisar();
        }
        catch (Exception ex)
        {
            // As alterações continuam na grelha, para se poder corrigir e guardar outra vez
            MessageBox.Show(MensagemErro(ex) + "\n\nNenhuma alteração foi guardada.", "Erro");
        }
    }

    // Uma só transação: ou se gravam todas as linhas alteradas ou nenhuma
    static void GravarAlteracoes(string ligacao, string nome, DataTable dados)
    {
        using var conn = new SqlConnection(ligacao);
        conn.Open();
        using var transacao = conn.BeginTransaction();
        using var da = new SqlDataAdapter(new SqlCommand($"SELECT * FROM {nome}", conn, transacao));
        using var comandos = new SqlCommandBuilder(da);
        da.AcceptChangesDuringUpdate = false; // se falhar, as linhas continuam marcadas como alteradas
        da.Update(dados);
        transacao.Commit();
    }

    // Preenche as listas de tipos e gerações, mantendo a escolha atual
    void CarregarFiltros()
    {
        aCarregarFiltros = true;
        try
        {
            Preencher(cbTipo, "Todos os tipos", Consultar("SELECT nome FROM tipo ORDER BY nome"));
            Preencher(cbGeracao, "Todas as gerações", Consultar("SELECT nome FROM geracao ORDER BY ano"));
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
        }
        finally
        {
            aCarregarFiltros = false;
        }
    }

    static void Preencher(ComboBox cb, string todos, DataTable nomes)
    {
        var escolha = cb.SelectedItem;
        cb.Items.Clear();
        cb.Items.Add(todos);
        foreach (DataRow r in nomes.Rows) cb.Items.Add(r["nome"]);
        cb.SelectedIndex = escolha == null ? 0 : Math.Max(0, cb.Items.IndexOf(escolha));
    }

    void LimparFiltros()
    {
        aCarregarFiltros = true;
        txtPesquisa.Text = "";
        if (cbTipo.Items.Count > 0) cbTipo.SelectedIndex = 0;
        if (cbGeracao.Items.Count > 0) cbGeracao.SelectedIndex = 0;
        aCarregarFiltros = false;
    }

    // A primeira opção das listas é "todos": não filtra
    static object Filtro(ComboBox cb) => cb.SelectedIndex <= 0 ? DBNull.Value : cb.SelectedItem!;

    void CarregarResumo()
    {
        try
        {
            gridTipos.DataSource = Consultar("SELECT * FROM vw_resumo_tipo ORDER BY [Pokémon] DESC, [Tipo]");
            gridGeracoes.DataSource = Consultar("SELECT * FROM vw_resumo_geracao ORDER BY [Ano]");
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
        }
    }

    void Pesquisar()
    {
        try
        {
            // UDF fn_pesquisar_pokemon (usa a view vw_pokemon_lista)
            gridPokemon.DataSource = Consultar(
                "SELECT * FROM fn_pesquisar_pokemon(@q, @tipo, @geracao) ORDER BY [Nº]",
                ("@q", txtPesquisa.Text), ("@tipo", Filtro(cbTipo)), ("@geracao", Filtro(cbGeracao)));

            string[] colunasOcultas = { "categoria", "altura", "peso", "hp", "ataque", "defesa", "ataque_especial", "defesa_especial", "velocidade" };
            foreach (var col in colunasOcultas)
                if (gridPokemon.Columns.Contains(col))
                    gridPokemon.Columns[col].Visible = false;
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
        }
    }

    // Abre o formulário em modo de edição com o Pokémon escolhido na lista
    void EditarPokemon()
    {
        if (gridPokemon.CurrentRow?.Cells["Nº"].Value is int id) AbrirFormulario(id);
    }

    // Sem número, adiciona (sp_adicionar_pokemon); com número, edita esse Pokémon (sp_editar_pokemon)
    void AbrirFormulario(int? editar = null)
    {
        try
        {
            static IEnumerable<string> Nomes(DataTable t) => t.AsEnumerable().Select(r => r["nome"].ToString()!);
            var geracoes = Nomes(Consultar("SELECT nome FROM geracao ORDER BY ano"));
            var tipos = Nomes(Consultar("SELECT nome FROM tipo ORDER BY nome"));
            int proximo = (int)Consultar("SELECT ISNULL(MAX(numero_pokedex), 0) + 1 AS n FROM pokemon").Rows[0]["n"];

            var habilidades = Nomes(Consultar("SELECT nome FROM habilidade ORDER BY nome"));
            var movimentos = Nomes(Consultar("SELECT nome FROM movimento ORDER BY nome"));
            var cadeias = Consultar("SELECT id, nome FROM cadeia_evolutiva ORDER BY nome").AsEnumerable()
                .Select(r => new Cadeia((int)r["id"], r["nome"].ToString()!));

            DadosPokemon? atual = null;
            if (editar is int id)
            {
                var pokemon = Consultar("SELECT * FROM pokemon WHERE numero_pokedex = @numero", ("@numero", id));
                if (pokemon.Rows.Count == 0)
                {
                    MessageBox.Show(this, "Esse Pokémon já não existe.", "Erro");
                    Pesquisar();
                    return;
                }
                var detalhes = Procedimento("sp_detalhes_pokemon", ("@numero", id));
                atual = new DadosPokemon(pokemon.Rows[0], detalhes.Tables[0], detalhes.Tables[2]);
            }

            string sp = editar == null ? "sp_adicionar_pokemon" : "sp_editar_pokemon";
            using var janela = new JanelaAdicionar(geracoes, tipos, cadeias, habilidades, movimentos, proximo, p => Procedimento(sp, p), atual);
            if (janela.ShowDialog(this) != DialogResult.OK) return;

            // Mostra o Pokémon gravado na lista
            LimparFiltros();
            Pesquisar();
            foreach (DataGridViewRow linha in gridPokemon.Rows)
                if (linha.Cells["Nº"].Value is int n && n == janela.NumeroGravado)
                {
                    gridPokemon.CurrentCell = linha.Cells["Nº"];
                    AtualizarDetalhesEMovimentos();
                    break;
                }

            // Atualiza o separador Tabelas, se não houver lá alterações por guardar
            if (tabela?.GetChanges() == null) CarregarTabela();
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
        }
    }

    // Pede confirmação; a SP sp_remover_pokemon apaga o Pokémon e tudo o que depende dele
    void RemoverPokemon()
    {
        if (gridPokemon.CurrentRow?.Cells["Nº"].Value is not int id) return;
        string nome = gridPokemon.CurrentRow.Cells["Nome"].Value?.ToString() ?? "";

        var resposta = MessageBox.Show(this,
            $"Remover o {nome} (Nº{id:D3})?\n\nAs habilidades, os movimentos e as evoluções dele também são apagados. Não dá para desfazer.",
            "Remover Pokémon", MessageBoxButtons.YesNo, MessageBoxIcon.Warning, MessageBoxDefaultButton.Button2);
        if (resposta != DialogResult.Yes) return;

        try
        {
            Procedimento("sp_remover_pokemon", ("@numero", id));
            LimparFiltros();
            Pesquisar();
            AtualizarDetalhesEMovimentos();
            if (tabela?.GetChanges() == null) CarregarTabela();
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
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
        lblGeracao.Text = geracao;
        cartaoNome.MudarTitulo($"Nº{id:D3}  {nome.ToUpper()}");
        lblCategoria.Text = categoria;
        lblAltura.Text = $" ALT   {altura} m";
        lblPeso.Text = $" PESO  {peso} kg";
        placaTipo1.Mostrar(t1, CorDoTipo(t1));
        placaTipo2.Mostrar(t2, CorDoTipo(t2));

        // Estatísticas (o Total é calculado na view vw_pokemon_lista)
        foreach (var (coluna, (barra, lblVal)) in barrasStats)
        {
            int val = Convert.ToInt32(row.Cells[coluna]?.Value ?? 0);
            barra.Value = Math.Clamp(val, 0, 255);
            lblVal.Text = val.ToString();
        }
        lblTotalStats.Text = $"TOTAL BASE: {row.Cells["Total"]?.Value}";

        try
        {
            // SP sp_detalhes_pokemon: [0] habilidades, [1] evoluções, [2] movimentos, [3] família
            var detalhes = Procedimento("sp_detalhes_pokemon", ("@numero", id));
            var dtHab = detalhes.Tables[0];
            var dtEvo = detalhes.Tables[1];

            var listaHab = dtHab.AsEnumerable().Select(r => r["nome"].ToString());
            lblHabilidades.Text = "Habilidades: " + (listaHab.Any() ? string.Join(", ", listaHab) : "Nenhuma registada");

            if (dtEvo.Rows.Count > 0)
            {
                var evos = dtEvo.AsEnumerable().Select(r => $"{r["nome"]} ({r["condicao"]})");
                lblEvolucao.Text = "Evolui para: " + string.Join(" / ", evos);
            }
            else
            {
                lblEvolucao.Text = detalhes.Tables[3].Rows.Count > 1 ? "Evolui para: Forma final (não evolui)" : "Evolui para: Sem evoluções registadas";
            }

            var familia = detalhes.Tables[3].AsEnumerable().Select(r => r["nome"].ToString());
            lblFamilia.Text = "Família: " + (familia.Any() ? string.Join(", ", familia) : "-");

            gridMov.DataSource = detalhes.Tables[2];
            gridMov.Columns["Movimento"]!.FillWeight = 140; // nomes compridos, como Flamethrower
        }
        catch (Exception ex)
        {
            MessageBox.Show(MensagemErro(ex), "Erro");
        }
    }
}