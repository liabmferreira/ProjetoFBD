using System.Data;

// Formulário para adicionar um Pokémon (grava através da SP sp_adicionar_pokemon)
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
    readonly Action<(string, object)[]> gravar;

    public int NumeroAdicionado { get; private set; }

    public JanelaAdicionar(IEnumerable<string> geracoes, IEnumerable<string> tipos, int proximoNumero, Action<(string, object)[]> gravar)
    {
        this.gravar = gravar;
        Text = "Adicionar Pokémon";
        ClientSize = new Size(720, 500);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        StartPosition = FormStartPosition.CenterParent;
        MaximizeBox = MinimizeBox = ShowInTaskbar = false;
        BackColor = Color.White;

        geracao.Items.AddRange(geracoes.ToArray());
        tipo1.Items.AddRange(tipos.ToArray());
        tipo2.Items.Add(SemTipo);
        tipo2.Items.AddRange(tipos.ToArray());
        tipo2.SelectedIndex = 0;
        numero.Value = Math.Clamp(proximoNumero, 1, 9999);

        var dados = CriarCampos(new (string, Control)[]
        {
            ("Número", numero), ("Nome", nome), ("Categoria", categoria), ("Geração", geracao),
            ("Tipo 1", tipo1), ("Tipo 2", tipo2), ("Altura (m)", altura), ("Peso (kg)", peso)
        }, 8);
        var cartaoDados = new Cartao("NOVO POKÉMON");
        cartaoDados.Controls.Add(dados);

        // Com 8 linhas também aqui, os campos ficam alinhados com os do lado esquerdo
        var cartaoStats = new Cartao("ESTATÍSTICAS BASE");
        cartaoStats.Controls.Add(CriarCampos(stats.Select(s => (s.titulo, (Control)s.campo)).ToArray(), 8));

        var btnAdicionar = new BotaoDS("ADICIONAR", 160, 48);
        var btnCancelar = new BotaoDS("CANCELAR", 160, 48) { DialogResult = DialogResult.Cancel };
        btnAdicionar.Click += (_, _) => Adicionar();
        AcceptButton = btnAdicionar;
        CancelButton = btnCancelar;

        var botoes = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft, Margin = Padding.Empty };
        botoes.Controls.AddRange(new Control[] { btnAdicionar, btnCancelar });

        var tudo = new Tabuleiro { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 2, Padding = new Padding(8) };
        tudo.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 56));
        tudo.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 44));
        tudo.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        tudo.RowStyles.Add(new RowStyle(SizeType.Absolute, 58));
        tudo.Controls.Add(cartaoDados, 0, 0);
        tudo.Controls.Add(cartaoStats, 1, 0);
        tudo.Controls.Add(botoes, 0, 1);
        tudo.SetColumnSpan(botoes, 2);
        Controls.Add(tudo);

        // O nome não aceita algarismos (texto colado é recusado pelo trigger trg_pokemon_validar)
        nome.KeyPress += (_, e) => e.Handled = char.IsDigit(e.KeyChar);

        ActiveControl = nome;
    }

    void Adicionar()
    {
        if (nome.Text.Trim() == "" || categoria.Text.Trim() == "" || geracao.SelectedItem == null || tipo1.SelectedItem == null)
        {
            MessageBox.Show(this, "Preenche o nome, a categoria, a geração e o tipo 1.", "Faltam dados");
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
            ("@peso", peso.Value)
        };
        parametros.AddRange(stats.Select(s => (s.parametro, (object)(int)s.campo.Value)));

        try
        {
            gravar(parametros.ToArray());
            NumeroAdicionado = (int)numero.Value;
            DialogResult = DialogResult.OK;
        }
        catch (Exception ex)
        {
            // A janela fica aberta para se poder corrigir
            MessageBox.Show(this, ex.Message, "Erro");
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
