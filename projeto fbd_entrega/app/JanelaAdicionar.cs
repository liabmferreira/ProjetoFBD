using System.Data;

// Cadeia evolutiva na lista do formulário (Id a null = nenhuma)
record Cadeia(int? Id, string Nome)
{
    public override string ToString() => Nome;
}

// Dados de um Pokémon existente, para o formulário abrir em modo de edição
record DadosPokemon(DataRow Pokemon, DataTable Habilidades, DataTable Movimentos);

// Formulário para adicionar ou editar um Pokémon (SP sp_adicionar_pokemon e sp_editar_pokemon)
class JanelaAdicionar : Form
{
    const string SemTipo = "(nenhum)";

    // Os limites dos campos são largos de propósito: um valor fora das regras é recusado
    // pela base de dados com uma mensagem, em vez de ser corrigido sem aviso
    readonly NumericUpDown numero = CriarNumero(0, 99999, 1);
    readonly TextBox nome = CriarTexto("Ex.: Pikachu");
    readonly TextBox categoria = CriarTexto("Ex.: Mouse");
    readonly ComboBox geracao = CriarLista();
    readonly ComboBox tipo1 = CriarLista();
    readonly ComboBox tipo2 = CriarLista();
    readonly ComboBox cadeia = CriarLista();
    readonly NumericUpDown altura = CriarNumero(0, 999.99m, 1, 2);
    readonly NumericUpDown peso = CriarNumero(0, 999.99m, 10, 2);
    readonly (string parametro, string titulo, NumericUpDown campo)[] stats =
    {
        ("@hp", "HP", CriarNumero(0, 9999, 50)),
        ("@ataque", "Ataque", CriarNumero(0, 9999, 50)),
        ("@defesa", "Defesa", CriarNumero(0, 9999, 50)),
        ("@ataque_especial", "Atq. Especial", CriarNumero(0, 9999, 50)),
        ("@defesa_especial", "Def. Especial", CriarNumero(0, 9999, 50)),
        ("@velocidade", "Velocidade", CriarNumero(0, 9999, 50))
    };
    readonly CheckedListBox habilidades = new()
    {
        Dock = DockStyle.Fill, CheckOnClick = true, IntegralHeight = false, BorderStyle = BorderStyle.None,
        Font = Estilo.Letra(20), ForeColor = Estilo.Texto, BackColor = Color.White
    };
    readonly DataGridView movimentos = new()
    {
        Dock = DockStyle.Fill, BorderStyle = BorderStyle.None, BackgroundColor = Color.White, GridColor = Estilo.Grelha,
        RowHeadersWidth = 26, AllowUserToResizeRows = false, EditMode = DataGridViewEditMode.EditOnEnter,
        AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill
    };
    readonly Action<(string, object)[]> gravar;

    public int NumeroGravado { get; private set; }

    public JanelaAdicionar(IEnumerable<string> geracoes, IEnumerable<string> tipos, IEnumerable<Cadeia> cadeias,
        IEnumerable<string> nomesHabilidades, IEnumerable<string> nomesMovimentos, int proximoNumero, Action<(string, object)[]> gravar,
        DadosPokemon? atual = null)
    {
        this.gravar = gravar;
        Text = atual == null ? "Adicionar Pokémon" : "Editar Pokémon";
        ClientSize = new Size(1080, 560);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        StartPosition = FormStartPosition.CenterParent;
        MaximizeBox = MinimizeBox = ShowInTaskbar = false;
        BackColor = Color.White;

        geracao.Items.AddRange(geracoes.ToArray());
        tipo1.Items.AddRange(tipos.ToArray());
        tipo2.Items.Add(SemTipo);
        tipo2.Items.AddRange(tipos.ToArray());
        tipo2.SelectedIndex = 0;
        cadeia.Items.Add(new Cadeia(null, "(nenhuma)"));
        cadeia.Items.AddRange(cadeias.ToArray());
        cadeia.SelectedIndex = 0;
        habilidades.Items.AddRange(nomesHabilidades.ToArray());
        PrepararMovimentos(nomesMovimentos.ToArray());
        numero.Value = Math.Clamp(proximoNumero, 1, 9999);
        if (atual != null) Preencher(atual);

        var dados = CriarCampos(new (string, Control)[]
        {
            ("Número", numero), ("Nome", nome), ("Categoria", categoria), ("Geração", geracao),
            ("Tipo 1", tipo1), ("Tipo 2", tipo2), ("Altura (m)", altura), ("Peso (kg)", peso), ("Cadeia", cadeia)
        }, 9);
        var cartaoDados = new Cartao(atual == null ? "NOVO POKÉMON" : "EDITAR POKÉMON");
        cartaoDados.Controls.Add(dados);

        // Com 9 linhas também aqui, os campos ficam alinhados com os do lado esquerdo
        var cartaoStats = new Cartao("ESTATÍSTICAS BASE");
        cartaoStats.Controls.Add(CriarCampos(stats.Select(s => (s.titulo, (Control)s.campo)).ToArray(), 9));

        var cartaoHabilidades = new Cartao("HABILIDADES (ATÉ 3)");
        cartaoHabilidades.Controls.Add(habilidades);
        var cartaoMovimentos = new Cartao("MOVIMENTOS");
        cartaoMovimentos.Controls.Add(movimentos);
        var direita = new Tabuleiro { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2 };
        direita.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        direita.RowStyles.Add(new RowStyle(SizeType.Percent, 45));
        direita.RowStyles.Add(new RowStyle(SizeType.Percent, 55));
        direita.Controls.Add(cartaoHabilidades, 0, 0);
        direita.Controls.Add(cartaoMovimentos, 0, 1);

        var btnAdicionar = new BotaoDS(atual == null ? "ADICIONAR" : "GUARDAR", 160, 48);
        var btnCancelar = new BotaoDS("CANCELAR", 160, 48) { DialogResult = DialogResult.Cancel };
        btnAdicionar.Click += (_, _) => Gravar();
        AcceptButton = btnAdicionar;
        CancelButton = btnCancelar;

        var botoes = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft, Margin = Padding.Empty };
        botoes.Controls.AddRange(new Control[] { btnAdicionar, btnCancelar });

        var tudo = new Tabuleiro { Dock = DockStyle.Fill, ColumnCount = 3, RowCount = 2, Padding = new Padding(8) };
        tudo.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 36));
        tudo.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 25));
        tudo.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 39));
        tudo.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        tudo.RowStyles.Add(new RowStyle(SizeType.Absolute, 58));
        tudo.Controls.Add(cartaoDados, 0, 0);
        tudo.Controls.Add(cartaoStats, 1, 0);
        tudo.Controls.Add(direita, 2, 0);
        tudo.Controls.Add(botoes, 0, 1);
        tudo.SetColumnSpan(botoes, 3);
        Controls.Add(tudo);

        ActiveControl = nome;
    }

    void PrepararMovimentos(string[] nomes)
    {
        var colNome = new DataGridViewComboBoxColumn { Name = "Movimento", FillWeight = 50, FlatStyle = FlatStyle.Flat };
        colNome.Items.AddRange(nomes);
        var colMetodo = new DataGridViewComboBoxColumn { Name = "Método", FillWeight = 32, FlatStyle = FlatStyle.Flat };
        colMetodo.Items.AddRange("Level Up", "TM", "Evolution");
        var colNivel = new DataGridViewTextBoxColumn { Name = "Nível", FillWeight = 18, ValueType = typeof(int) };
        movimentos.Columns.AddRange(colNome, colMetodo, colNivel);
        movimentos.DefaultCellStyle.Font = movimentos.ColumnHeadersDefaultCellStyle.Font = Estilo.Letra(18);
        movimentos.DefaultCellStyle.ForeColor = Estilo.Texto;
        movimentos.RowTemplate.Height = 28;
        movimentos.DataError += (_, e) =>
        {
            MessageBox.Show(this, "O nível tem de ser um número.", "Erro");
            e.Cancel = true;
        };
    }

    // Modo de edição: mostra os valores atuais. O número identifica o Pokémon, por isso não se altera
    void Preencher(DadosPokemon atual)
    {
        var p = atual.Pokemon;
        numero.Value = (int)p["numero_pokedex"];
        numero.Enabled = false;
        nome.Text = p["nome"].ToString();
        categoria.Text = p["categoria"].ToString();
        altura.Value = (decimal)p["altura"];
        peso.Value = (decimal)p["peso"];
        foreach (var (parametro, _, campo) in stats) campo.Value = (int)p[parametro[1..]]; // "@hp" -> coluna "hp"

        // FindStringExact ignora maiúsculas e minúsculas, tal como o SQL Server
        geracao.SelectedIndex = geracao.FindStringExact(p["geracao_nome"].ToString());
        tipo1.SelectedIndex = tipo1.FindStringExact(p["tipo_primario"].ToString());
        if (p["tipo_secundario"] is string segundo) tipo2.SelectedIndex = tipo2.FindStringExact(segundo);
        if (p["cadeia_evolutiva_id"] is int id)
            cadeia.SelectedItem = cadeia.Items.Cast<Cadeia>().First(c => c.Id == id);

        foreach (DataRow h in atual.Habilidades.Rows)
        {
            int i = habilidades.FindStringExact(h["nome"].ToString()!);
            if (i >= 0) habilidades.SetItemChecked(i, true);
        }

        var metodos = ((DataGridViewComboBoxColumn)movimentos.Columns["Método"]!).Items.Cast<string>().ToArray();
        foreach (DataRow m in atual.Movimentos.Rows)
        {
            string metodo = metodos.First(x => x.Equals(m["Método"].ToString(), StringComparison.OrdinalIgnoreCase));
            movimentos.Rows.Add(m["Movimento"], metodo, m["Nível"] is int nivel ? nivel : null);
        }
    }

    // Tabelas com as mesmas colunas dos tipos tt_habilidades e tt_movimentos
    DataTable LerHabilidades()
    {
        var t = new DataTable();
        t.Columns.Add("nome", typeof(string));
        foreach (var h in habilidades.CheckedItems) t.Rows.Add(h);
        return t;
    }

    // Devolve null se faltar o movimento ou o método em alguma linha
    DataTable? LerMovimentos()
    {
        var t = new DataTable();
        t.Columns.Add("nome", typeof(string));
        t.Columns.Add("nivel", typeof(int));
        t.Columns.Add("metodo", typeof(string));
        foreach (DataGridViewRow linha in movimentos.Rows)
        {
            if (linha.IsNewRow) continue;
            object? mov = linha.Cells["Movimento"].Value, metodo = linha.Cells["Método"].Value, nivel = linha.Cells["Nível"].Value;
            if (mov == null && metodo == null && (nivel is null or DBNull)) continue; // linha vazia
            if (mov == null || metodo == null) return null;
            t.Rows.Add(mov, nivel ?? DBNull.Value, metodo);
        }
        return t;
    }

    void Gravar()
    {
        if (nome.Text.Trim() == "" || categoria.Text.Trim() == "" || geracao.SelectedItem == null || tipo1.SelectedItem == null)
        {
            MessageBox.Show(this, "Preenche o nome, a categoria, a geração e o tipo 1.", "Faltam dados");
            return;
        }

        if (!movimentos.EndEdit()) return; // há um valor inválido, já avisado
        var listaMovimentos = LerMovimentos();
        if (listaMovimentos == null)
        {
            MessageBox.Show(this, "Escolhe o movimento e o método em todas as linhas dos movimentos.", "Faltam dados");
            return;
        }

        var parametros = new List<(string, object)>
        {
            ("@numero", (int)numero.Value),
            ("@nome", nome.Text.Trim()),
            ("@categoria", categoria.Text.Trim()),
            ("@geracao", geracao.SelectedItem),
            ("@tipo_primario", tipo1.SelectedItem),
            ("@tipo_secundario", tipo2.SelectedIndex <= 0 ? DBNull.Value : tipo2.SelectedItem!),
            ("@altura", altura.Value),
            ("@peso", peso.Value),
            ("@cadeia", (object?)((Cadeia)cadeia.SelectedItem!).Id ?? DBNull.Value),
            ("@habilidades", LerHabilidades()),
            ("@movimentos", listaMovimentos)
        };
        parametros.AddRange(stats.Select(s => (s.parametro, (object)(int)s.campo.Value)));

        try
        {
            gravar(parametros.ToArray());
            NumeroGravado = (int)numero.Value;
            DialogResult = DialogResult.OK;
        }
        catch (Exception ex)
        {
            // A janela fica aberta para se poder corrigir
            MessageBox.Show(this, Janela.MensagemErro(ex), "Erro");
        }
    }

    static Tabuleiro CriarCampos((string titulo, Control campo)[] campos, int linhas)
    {
        var t = new Tabuleiro { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = linhas };
        t.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 145));
        t.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        for (int i = 0; i < linhas; i++) t.RowStyles.Add(new RowStyle(SizeType.Percent, 100f / linhas));
        for (int i = 0; i < campos.Length; i++)
        {
            t.Controls.Add(new Label
            {
                Text = campos[i].titulo, Dock = DockStyle.Fill, Margin = Padding.Empty, Font = Estilo.Letra(22),
                ForeColor = Estilo.Texto, BackColor = Color.White, TextAlign = ContentAlignment.MiddleLeft
            }, 0, i);
            t.Controls.Add(campos[i].campo, 1, i);
        }
        return t;
    }

    static TextBox CriarTexto(string exemplo) => new()
    {
        Anchor = AnchorStyles.Left | AnchorStyles.Right, Margin = new Padding(0, 0, 4, 0), MaxLength = 50,
        BorderStyle = BorderStyle.FixedSingle, PlaceholderText = exemplo, Font = Estilo.Letra(22), ForeColor = Estilo.Texto
    };

    static ComboBox CriarLista() => new()
    {
        Anchor = AnchorStyles.Left | AnchorStyles.Right, Margin = new Padding(0, 0, 4, 0),
        DropDownStyle = ComboBoxStyle.DropDownList, Font = Estilo.Letra(22), ForeColor = Estilo.Texto
    };

    static NumericUpDown CriarNumero(decimal min, decimal max, decimal valor, int casas = 0) => new()
    {
        Anchor = AnchorStyles.Left | AnchorStyles.Right, Margin = new Padding(0, 0, 4, 0), Minimum = min, Maximum = max,
        Value = valor, DecimalPlaces = casas, BorderStyle = BorderStyle.FixedSingle, Font = Estilo.Letra(22), ForeColor = Estilo.Texto
    };
}
