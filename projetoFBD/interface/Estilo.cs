using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Runtime.InteropServices;

// Aspeto da interface: estilo Pokémon da Nintendo DS (letra em píxeis, grelha, cartões)
static class Estilo
{
    public static readonly Color Vermelho = Color.FromArgb(240, 48, 48);
    public static readonly Color VermelhoEscuro = Color.FromArgb(160, 16, 32);
    public static readonly Color Rosa = Color.FromArgb(255, 160, 168);
    public static readonly Color Contorno = Color.FromArgb(88, 88, 88);
    public static readonly Color Sombra = Color.FromArgb(196, 206, 216);
    public static readonly Color Grelha = Color.FromArgb(214, 214, 218);
    public static readonly Color Preto = Color.FromArgb(14, 14, 16);
    public static readonly Color Carvao = Color.FromArgb(42, 41, 44);
    public static readonly Color Ciano = Color.FromArgb(0, 216, 208);
    public static readonly Color Azul = Color.FromArgb(0, 136, 180);
    public static readonly Color AzulClaro = Color.FromArgb(200, 240, 248);
    public static readonly Color Texto = Color.FromArgb(56, 56, 64);

    static readonly PrivateFontCollection fontes = new();
    static readonly Dictionary<int, Font> cache = new();

    [DllImport("gdi32.dll")]
    static extern IntPtr AddFontMemResourceEx(IntPtr dados, uint tamanho, IntPtr reservado, out uint numero);

    static Estilo()
    {
        // A letra VT323 vai dentro do .exe, não é preciso instalá-la
        using var s = typeof(Estilo).Assembly.GetManifestResourceStream("VT323.ttf");
        if (s == null) return;
        var bytes = new byte[s.Length];
        s.ReadExactly(bytes);
        var mem = Marshal.AllocCoTaskMem(bytes.Length); // tem de existir enquanto a letra for usada
        Marshal.Copy(bytes, 0, mem, bytes.Length);
        fontes.AddMemoryFont(mem, bytes.Length);
        AddFontMemResourceEx(mem, (uint)bytes.Length, IntPtr.Zero, out _);
    }

    public static Font Letra(int px)
    {
        if (!cache.TryGetValue(px, out var f))
            cache[px] = f = fontes.Families.Length > 0
                ? new Font(fontes.Families[0], px, FontStyle.Regular, GraphicsUnit.Pixel)
                : new Font("Consolas", px * 0.75f, FontStyle.Regular, GraphicsUnit.Pixel);
        return f;
    }

    // Texto com a sombra de um píxel dos jogos
    public static void TextoSombra(Graphics g, string texto, int px, Rectangle r, Color cor, Color sombra, TextFormatFlags alinhar)
    {
        var flags = alinhar | TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
        var r2 = r;
        r2.Offset(2, 2);
        TextRenderer.DrawText(g, texto, Letra(px), r2, sombra, flags);
        TextRenderer.DrawText(g, texto, Letra(px), r, cor, flags);
    }

    // Retângulo com os cantos cortados em degrau
    public static void Caixa(Graphics g, Rectangle r, Color cor, int corte = 3)
    {
        using var b = new SolidBrush(cor);
        g.FillRectangle(b, r.X + corte, r.Y, r.Width - 2 * corte, r.Height);
        g.FillRectangle(b, r.X, r.Y + corte, r.Width, r.Height - 2 * corte);
    }

    static readonly string[] pokebola =
    {
        "....KKKK....", "..KKRRRRKK..", ".KRRRRRRRRK.", ".KRWRRRRRRK.", "KRRRRKKRRRRK", "KKKKKWWKKKKK",
        "KWWWKWWKWWWK", "KWWWWKKWWWWK", ".KWWWWWWWWK.", ".KGWWWWWWGK.", "..KKGGGGKK..", "....KKKK...."
    };
    static readonly string[] tabela =
    {
        "KKKKKKKKKKKK", "KRRRRRRRRRRK", "KRRRRRRRRRRK", "KKKKKKKKKKKK", "KWWWKWWKWWWK", "KWWWKWWKWWWK",
        "KKKKKKKKKKKK", "KWWWKWWKWWWK", "KWWWKWWKWWWK", "KKKKKKKKKKKK", "KGGGKGGKGGGK", "KKKKKKKKKKKK"
    };

    public static void Icone(Graphics g, bool bola, int x, int y, int escala)
    {
        var mapa = bola ? pokebola : tabela;
        for (int l = 0; l < mapa.Length; l++)
            for (int c = 0; c < mapa[l].Length; c++)
            {
                if (mapa[l][c] == '.') continue;
                using var b = new SolidBrush(mapa[l][c] switch
                {
                    'R' => bola ? Vermelho : Color.FromArgb(248, 152, 16),
                    'W' => Color.White,
                    'G' => Color.FromArgb(200, 200, 208),
                    _ => Contorno
                });
                g.FillRectangle(b, x + c * escala, y + l * escala, escala, escala);
            }
    }
}

// Separador com o fundo branco quadriculado
class PaginaGrelha : TabPage
{
    public PaginaGrelha(string nome) : base(nome)
    {
        DoubleBuffered = true;
        ResizeRedraw = true;
    }

    protected override void OnPaintBackground(PaintEventArgs e)
    {
        e.Graphics.Clear(Color.White);
        using var p = new Pen(Estilo.Grelha, 2);
        for (int x = 40; x < Width; x += 56) e.Graphics.DrawLine(p, x, 0, x, Height);
        for (int y = 30; y < Height; y += 56) e.Graphics.DrawLine(p, 0, y, Width, y);
    }
}

// Painéis de organização transparentes, para se ver a grelha por trás
class Tabuleiro : TableLayoutPanel
{
    public Tabuleiro()
    {
        SetStyle(ControlStyles.SupportsTransparentBackColor, true);
        DoubleBuffered = true;
        BackColor = Color.Transparent;
        Margin = Padding.Empty;
    }
}

// Cartão branco com contorno, sombra e barra vermelha (em cima ou dos lados)
class Cartao : Panel
{
    const int Sombra = 6, Borda = 3;
    readonly bool lados;
    string titulo;

    public Cartao(string titulo = "", bool lados = false)
    {
        this.titulo = titulo;
        this.lados = lados;
        SetStyle(ControlStyles.SupportsTransparentBackColor | ControlStyles.ResizeRedraw, true);
        DoubleBuffered = true;
        BackColor = Color.Transparent;
        Dock = DockStyle.Fill;
        Margin = new Padding(4, 3, 4, 3);
        int lado = lados ? 24 : 8;
        Padding = new Padding(lado, AlturaTitulo + 6, lado + Sombra, 6 + Sombra);
    }

    int AlturaTitulo => titulo == "" ? 2 : 32;

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        var r = new Rectangle(0, 0, Width - Sombra, Height - Sombra);
        Estilo.Caixa(g, new Rectangle(Sombra, Sombra, r.Width, r.Height), Estilo.Sombra);
        Estilo.Caixa(g, r, Estilo.Contorno);
        r.Inflate(-Borda, -Borda);
        Estilo.Caixa(g, r, Color.White, 2);

        using var verm = new SolidBrush(Estilo.Vermelho);
        using var rosa = new SolidBrush(Estilo.Rosa);
        if (lados)
        {
            g.FillRectangle(verm, r.X, r.Y + 2, 12, r.Height - 4);
            g.FillRectangle(rosa, r.X + 12, r.Y, 3, r.Height);
            g.FillRectangle(verm, r.Right - 12, r.Y + 2, 12, r.Height - 4);
            g.FillRectangle(rosa, r.Right - 15, r.Y, 3, r.Height);
        }
        if (titulo == "") return;
        Estilo.Caixa(g, new Rectangle(r.X, r.Y, r.Width, AlturaTitulo - Borda), Estilo.Vermelho, 2);
        g.FillRectangle(rosa, r.X, r.Y + AlturaTitulo - Borda, r.Width, 3);
        Estilo.Icone(g, true, r.X + 5, r.Y + 3, 2);
        Estilo.TextoSombra(g, titulo, 24, new Rectangle(r.X + 38, r.Y, r.Width - 44, AlturaTitulo - Borda), Color.White, Estilo.VermelhoEscuro, TextFormatFlags.Left);
    }

    public void MudarTitulo(string t)
    {
        titulo = t;
        Invalidate();
    }
}

// Botão preto em forma de pasta; fica azul quando está selecionado ou com o rato por cima
class BotaoDS : Button
{
    readonly bool? bola; // null = sem ícone
    bool rato, selecionado;

    public bool Selecionado
    {
        get => selecionado;
        set { selecionado = value; Invalidate(); }
    }

    public BotaoDS(string texto, int largura, int altura, bool? bola = null)
    {
        this.bola = bola;
        Text = texto;
        Size = new Size(largura, altura);
        Margin = new Padding(4, 4, 6, 4);
        Cursor = Cursors.Hand;
        SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.SupportsTransparentBackColor, true);
        BackColor = Color.Transparent;
    }

    protected override void OnMouseEnter(EventArgs e) { rato = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { rato = false; Invalidate(); base.OnMouseLeave(e); }

    static Point[] Forma(Rectangle r, int aba, int degrau) => new[]
    {
        new Point(r.X, r.Y), new Point(r.X + aba, r.Y), new Point(r.X + aba + degrau, r.Y + degrau),
        new Point(r.Right, r.Y + degrau), new Point(r.Right, r.Bottom), new Point(r.X, r.Bottom)
    };

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaintBackground(e);
        var g = e.Graphics;
        bool ativo = selecionado || rato || Focused;
        int degrau = Height >= 48 ? 8 : 5, aba = Width / 3;
        var fora = new Rectangle(0, 0, Width - 1, Height - 4);

        using (var sombra = new SolidBrush(Estilo.Sombra))
            g.FillRectangle(sombra, 2, Height - 5, Width - 2, 4);
        using (var contorno = new SolidBrush(ativo ? Color.FromArgb(32, 144, 232) : Color.Black))
            g.FillPolygon(contorno, Forma(fora, aba, degrau));
        var meio = Rectangle.Inflate(fora, -2, -2);
        using (var linha = new SolidBrush(ativo ? Color.FromArgb(120, 208, 255) : Color.FromArgb(72, 72, 76)))
            g.FillPolygon(linha, Forma(meio, aba, degrau));
        var dentro = Rectangle.Inflate(fora, -4, -4);
        using (var fundo = new SolidBrush(ativo ? Estilo.Azul : Estilo.Carvao))
            g.FillPolygon(fundo, Forma(dentro, aba, degrau));
        // Reflexo na diagonal
        using (var reflexo = new SolidBrush(ativo ? Estilo.Ciano : Estilo.Preto))
            g.FillPolygon(reflexo, new[]
            {
                new Point(dentro.X, dentro.Y), new Point(dentro.X + aba, dentro.Y),
                new Point(dentro.X + aba + dentro.Height / 2, dentro.Bottom), new Point(dentro.X, dentro.Bottom)
            });

        int x = 0;
        if (bola is bool b)
        {
            Estilo.Icone(g, b, 14, (Height - 40) / 2, 3);
            x = 60;
        }
        Estilo.TextoSombra(g, Text, Height >= 52 ? 28 : 22, new Rectangle(x, degrau / 2, Width - x - 6, Height - 6),
            Color.White, ativo ? Color.FromArgb(0, 80, 120) : Color.FromArgb(96, 96, 100),
            x > 0 ? TextFormatFlags.Left : TextFormatFlags.HorizontalCenter);
    }
}

// Placa com a cor do tipo do Pokémon
class PlacaTipo : Control
{
    public PlacaTipo()
    {
        SetStyle(ControlStyles.SupportsTransparentBackColor | ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true);
        Size = new Size(138, 36);
        Margin = new Padding(4, 3, 4, 3);
        Visible = false;
    }

    public Color Cor { get; private set; } = Color.Gray;

    public void Mostrar(string tipo, Color cor)
    {
        Text = tipo.ToUpper();
        Cor = cor;
        Visible = tipo.Trim() != "";
        Invalidate();
    }

    protected override void OnPaint(PaintEventArgs e) => Desenhar(e.Graphics, ClientRectangle, Text, Cor, 26);

    public static void Desenhar(Graphics g, Rectangle r, string texto, Color cor, int px)
    {
        Estilo.Caixa(g, r, Estilo.Contorno, 2);
        r.Inflate(-2, -2);
        Estilo.Caixa(g, r, ControlPaint.Light(cor, 0.6f), 1);
        Estilo.Caixa(g, new Rectangle(r.X + 2, r.Y + 2, r.Width - 2, r.Height - 2), ControlPaint.Dark(cor, 0.05f), 1);
        Estilo.Caixa(g, Rectangle.Inflate(r, -2, -2), cor, 0);
        Estilo.TextoSombra(g, texto, px, r, Color.White, ControlPaint.Dark(cor, 0.2f), TextFormatFlags.HorizontalCenter);
    }
}

// Barra de estatística aos quadradinhos: vermelha (fraca), amarela, verde e azul (muito forte)
class BarraPixel : Control
{
    int valor;

    public BarraPixel()
    {
        DoubleBuffered = true;
        ResizeRedraw = true;
        Dock = DockStyle.Fill;
    }

    public int Value
    {
        get => valor;
        set { valor = value; Invalidate(); }
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        var g = e.Graphics;
        g.Clear(Color.White);
        int alt = Math.Min(14, Height);
        var r = new Rectangle(0, (Height - alt) / 2, Width, alt);
        Estilo.Caixa(g, r, Estilo.Contorno, 2);
        r.Inflate(-2, -2);
        using var vazio = new SolidBrush(Color.FromArgb(226, 230, 236));
        g.FillRectangle(vazio, r);
        using var cheio = new SolidBrush(valor switch
        {
            < 50 => Color.FromArgb(240, 80, 64),
            < 80 => Color.FromArgb(248, 184, 32),
            < 110 => Color.FromArgb(72, 200, 96),
            _ => Color.FromArgb(0, 168, 208)
        });
        int fim = r.X + r.Width * Math.Min(valor, 255) / 255;
        for (int x = r.X; x < fim; x += 8)
            g.FillRectangle(cheio, x, r.Y, Math.Min(6, fim - x), r.Height);
    }
}

// Linha a tracejado que separa a altura do peso
class LinhaPontos : Control
{
    public LinhaPontos()
    {
        Dock = DockStyle.Fill;
        Margin = Padding.Empty;
        ResizeRedraw = true;
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        using var b = new SolidBrush(Color.FromArgb(152, 176, 200));
        for (int x = 0; x < Width; x += 8) e.Graphics.FillRectangle(b, x, 0, 4, 4);
    }
}
