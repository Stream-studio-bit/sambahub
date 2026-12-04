// printer-agent/SambaTicketPrint/TicketPrinter.cs
//
// CHANGELOG
// 2026-12-03: Dois modos de impressão: raw (padrão) e driver.
// - raw: RawPrinter.Print() envia ESC/POS direto à fila da impressora, com o
//   comando de corte (cutMode). Corrige o que apareceu no teste em produção
//   (V320L, 80 mm): pelo desenho do driver os espaços sumiram e a guilhotina não
//   cortou.
// - driver: o desenho em GDI+ de antes (PrintViaDriver), para impressoras que
//   não falam ESC/POS e têm driver gráfico próprio.
// - PrintOptions (printMode e cutMode, vindos do config.json): novo parâmetro
//   OPCIONAL no fim de PrintAsync; sem ele vale raw + corte full. As chamadas
//   antigas continuam compilando. Validação, fila, duplicidade, prazos e códigos
//   de erro inalterados.
// 2026-11-30: Criado. Imprime uma comanda (linhas de texto de colunas fixas,
// as mesmas do estilo "texto" do app) em UMA impressora, escolhida pelo NOME
// REAL do Windows, passando pelo DRIVER (GDI+ / PrintDocument). Como o
// trabalho vai pelo driver, o picote automático configurado no driver
// continua funcionando, igual a quando se imprime de outro programa.
// - Layout: Courier New negrito, uma célula por coluna. Cada caractere é
//   desenhado na sua coluna (x = coluna * largura da célula), então as
//   colunas nunca "derivam" por arredondamento do GDI+. O tamanho da fonte
//   segue a mesma regra do app: largura útil / (colunas * 0,6), com largura
//   útil de 48 mm (papel 58) ou 72 mm (papel 80).
// - Altura: o papel é criado com a altura do conteúdo (margem de cima de 2 mm
//   + linhas + 12 mm de folga para o corte). As linhas em branco do fim são
//   descartadas; a folga é do papel. Se o driver ignorar a altura e usar uma
//   página menor, o texto continua em outra página (sem cortar linhas), mas
//   isso gera um picote a mais: verificar na impressora real.
// - Fila: uma impressão por vez (as comandas não se misturam). Repetição do
//   mesmo jobId na mesma impressora em 2 minutos é ignorada e devolve
//   Duplicate = true, sem imprimir de novo. Se a impressão falha, o jobId é
//   liberado para nova tentativa.
// - Erros devolvidos (ErrorCode): invalid_request, printer_not_found,
//   print_failed, busy, timeout, cancelled. O Print() do .NET só confirma que
//   o trabalho foi ao spooler; papel acabado ou impressora desligada depois
//   disso não são detectáveis aqui.
// - BuildTestLines(): comanda de teste (com régua de colunas) usada pelo
//   instalador e pela rota de teste.

using System.Collections.Concurrent;
using System.Drawing;
using System.Drawing.Printing;
using System.Drawing.Text;
using System.Text;

namespace SambaTicketPrint;

/// <summary>Pedido de impressão recebido pela API.</summary>
public sealed class PrintRequest
{
    /// <summary>Identificador único da comanda (e da estação); evita impressão dupla.</summary>
    public string? JobId { get; set; }

    /// <summary>kitchen, bar ou combined. Usada só no nome do documento.</summary>
    public string? Station { get; set; }

    /// <summary>Largura do papel em mm: 58 ou 80.</summary>
    public int PaperMm { get; set; } = 80;

    /// <summary>Colunas de texto (32 para 58 mm, 48 para 80 mm).</summary>
    public int Columns { get; set; } = 48;

    /// <summary>Linhas já quebradas e alinhadas pelo app.</summary>
    public List<string>? Lines { get; set; }
}

/// <summary>Resultado de uma impressão.</summary>
public sealed record PrintResult(
    bool Ok,
    string? ErrorCode = null,
    string? Message = null,
    bool Duplicate = false);

/// <summary>Como imprimir: modo (raw ou driver) e comando de corte do modo raw.</summary>
public sealed record PrintOptions(string PrintMode, string CutMode)
{
    /// <summary>Padrão: ESC/POS direto, corte total.</summary>
    public static PrintOptions Default { get; } = new(PrintModes.Raw, CutModes.Full);
}

public static class TicketPrinter
{
    private const int MaxLines = 400;
    private const int MaxLineLength = 160;
    private const int MaxJobIdLength = 80;

    private const float TopPadMm = 2f;
    private const float CutPadMm = 12f;
    private const float LineSpacing = 1.2f;

    private static readonly TimeSpan PrintTimeout = TimeSpan.FromSeconds(20);
    private static readonly TimeSpan QueueTimeout = TimeSpan.FromSeconds(30);
    private static readonly TimeSpan DuplicateWindow = TimeSpan.FromMinutes(2);

    private static readonly SemaphoreSlim Gate = new(1, 1);
    private static readonly ConcurrentDictionary<string, DateTimeOffset> Recent = new();

    /// <summary>Imprime [request] na impressora [printerName].</summary>
    public static async Task<PrintResult> PrintAsync(
        string printerName,
        PrintRequest request,
        CancellationToken cancellation = default,
        PrintOptions? options = null)
    {
        var problem = Validate(request, out var lines);
        if (problem != null) return Fail("invalid_request", problem);

        var key = $"{printerName.ToLowerInvariant()}|{request.JobId}";
        if (!TryBegin(key)) return new PrintResult(true, Duplicate: true);

        try
        {
            if (!await Gate.WaitAsync(QueueTimeout, cancellation))
            {
                Forget(key);
                return Fail("busy", "Fila de impressão ocupada.");
            }

            var work = Task.Run(() => PrintNow(printerName, request, lines, options ?? PrintOptions.Default));
            // A fila só é liberada quando o trabalho termina, mesmo se a espera abaixo estourar.
            _ = work.ContinueWith(_ => Gate.Release(), TaskScheduler.Default);

            var result = await work.WaitAsync(PrintTimeout, cancellation);
            if (!result.Ok) Forget(key);
            return result;
        }
        catch (TimeoutException)
        {
            Forget(key);
            return Fail("timeout", "A impressora não respondeu a tempo.");
        }
        catch (OperationCanceledException)
        {
            Forget(key);
            return Fail("cancelled", "Impressão cancelada.");
        }
    }

    /// <summary>Linhas da comanda de teste, em ASCII, com régua de colunas.</summary>
    public static List<string> BuildTestLines(string stationLabel, string printerName, int columns)
    {
        var heavy = new string('=', columns);
        var light = new string('-', columns);
        var lines = new List<string> { heavy };
        lines.Add(Center("SAMBATICKET", columns));
        lines.Add(Center("** TESTE DE IMPRESSAO **", columns));
        lines.Add(heavy);
        lines.Add(string.Empty);
        lines.AddRange(Wrap($"Estacao: {stationLabel}", columns));
        lines.AddRange(Wrap($"Impressora: {printerName}", columns));
        lines.Add($"Hora: {DateTime.Now:HH:mm:ss}");
        lines.Add(light);
        lines.Add($"Regua de colunas ({columns}):");
        lines.Add(Ruler(columns));
        lines.AddRange(Wrap(
            $"Se a regua quebrar em 2 linhas, a impressora imprime menos de {columns} colunas.",
            columns));
        lines.Add(heavy);
        lines.Add(string.Empty);
        return lines;
    }

    // -----------------------------------------------------------------------
    // Validação
    // -----------------------------------------------------------------------

    private static string? Validate(PrintRequest request, out List<string> lines)
    {
        lines = new List<string>();

        if (string.IsNullOrWhiteSpace(request.JobId) || request.JobId.Length > MaxJobIdLength)
            return "jobId ausente ou longo demais.";
        if (request.PaperMm is not (58 or 80))
            return "paperMm deve ser 58 ou 80.";
        if (request.Columns is < 20 or > 64)
            return "columns deve estar entre 20 e 64.";
        if (request.Lines == null || request.Lines.Count == 0)
            return "lines vazio.";
        if (request.Lines.Count > MaxLines)
            return "lines com linhas demais.";

        foreach (var raw in request.Lines)
        {
            if (raw != null && raw.Length > MaxLineLength) return "linha longa demais.";
            lines.Add(CleanLine(raw));
        }

        var last = lines.Count - 1;
        while (last >= 0 && string.IsNullOrWhiteSpace(lines[last])) last--;
        if (last < 0) return "comanda sem texto.";
        lines.RemoveRange(last + 1, lines.Count - last - 1);
        return null;
    }

    private static string CleanLine(string? value)
    {
        if (string.IsNullOrEmpty(value)) return string.Empty;
        var builder = new StringBuilder(value.Length);
        foreach (var ch in value)
        {
            if (ch == '\t') builder.Append(' ');
            else if (!char.IsControl(ch)) builder.Append(ch);
        }
        return builder.ToString().TrimEnd();
    }

    // -----------------------------------------------------------------------
    // Duplicidade
    // -----------------------------------------------------------------------

    private static bool TryBegin(string key)
    {
        var now = DateTimeOffset.UtcNow;
        foreach (var entry in Recent)
        {
            if (now - entry.Value > DuplicateWindow) Recent.TryRemove(entry.Key, out _);
        }
        return Recent.TryAdd(key, now);
    }

    private static void Forget(string key) => Recent.TryRemove(key, out _);

    // -----------------------------------------------------------------------
    // Impressão (GDI+ / driver do Windows)
    // -----------------------------------------------------------------------

    /// <summary>Escolhe o modo de impressão (raw ou driver).</summary>
    private static PrintResult PrintNow(
        string printerName,
        PrintRequest request,
        List<string> lines,
        PrintOptions options)
    {
        if (options.PrintMode == PrintModes.Driver)
        {
            return PrintViaDriver(printerName, request, lines);
        }

        return RawPrinter.Print(printerName, lines, options.CutMode, DocumentName(request));
    }

    /// <summary>Desenha a comanda pelo driver do Windows (GDI+).</summary>
    private static PrintResult PrintViaDriver(string printerName, PrintRequest request, List<string> lines)
    {
        try
        {
            var contentMm = request.PaperMm == 58 ? 48f : 72f;
            var fontPt = contentMm / (request.Columns * 0.6f) * 72f / 25.4f;
            var cell = contentMm / request.Columns * 100f / 25.4f;
            var lineHeight = fontPt * LineSpacing * 100f / 72f;
            var topPad = TopPadMm * 100f / 25.4f;
            var cutPad = CutPadMm * 100f / 25.4f;

            var paperWidth = (int)Math.Round(request.PaperMm / 25.4 * 100);
            var paperHeight = (int)Math.Ceiling(topPad + lines.Count * lineHeight + cutPad);

            using var document = new PrintDocument();
            document.PrinterSettings.PrinterName = printerName;
            if (!document.PrinterSettings.IsValid)
                return Fail("printer_not_found", "Impressora não encontrada no Windows.");

            document.DocumentName = DocumentName(request);
            document.PrintController = new StandardPrintController();
            document.DefaultPageSettings.Margins = new Margins(0, 0, 0, 0);
            document.DefaultPageSettings.PaperSize = new PaperSize("SambaTicket", paperWidth, paperHeight);

            using var font = new Font("Courier New", fontPt, FontStyle.Bold, GraphicsUnit.Point);
            using var format = new StringFormat(StringFormat.GenericTypographic);
            format.FormatFlags |= StringFormatFlags.NoWrap | StringFormatFlags.NoClip;

            var index = 0;
            document.PrintPage += (_, e) =>
            {
                var graphics = e.Graphics!;
                graphics.TextRenderingHint = TextRenderingHint.SingleBitPerPixelGridFit;

                float printableHeight;
                try
                {
                    printableHeight = e.PageSettings.PrintableArea.Height;
                }
                catch (Exception)
                {
                    printableHeight = e.PageBounds.Height;
                }

                var y = topPad;
                while (index < lines.Count)
                {
                    // Sem espaço na página: continua na próxima (y > topPad evita laço infinito).
                    if (y > topPad && y + lineHeight > printableHeight)
                    {
                        e.HasMorePages = true;
                        return;
                    }

                    DrawLine(graphics, lines[index], font, format, cell, request.Columns, y);
                    y += lineHeight;
                    index++;
                }

                e.HasMorePages = false;
            };

            document.Print();
            return new PrintResult(true);
        }
        catch (InvalidPrinterException)
        {
            return Fail("printer_not_found", "Impressora não encontrada no Windows.");
        }
        catch (Exception error)
        {
            var text = error.Message.Length > 200 ? error.Message[..200] : error.Message;
            return Fail("print_failed", $"{error.GetType().Name}: {text}");
        }
    }

    private static void DrawLine(
        Graphics graphics,
        string line,
        Font font,
        StringFormat format,
        float cell,
        int columns,
        float y)
    {
        var column = 0;
        foreach (var rune in line.EnumerateRunes())
        {
            if (column >= columns) break;
            if (!Rune.IsWhiteSpace(rune))
            {
                graphics.DrawString(rune.ToString(), font, Brushes.Black, column * cell, y, format);
            }
            column++;
        }
    }

    private static string DocumentName(PrintRequest request)
    {
        var id = request.JobId ?? string.Empty;
        var tail = id.Length > 12 ? id[^12..] : id;
        var safe = new string(tail.Where(ch => char.IsLetterOrDigit(ch) || ch == '-' || ch == '_').ToArray());
        return $"SambaTicket {request.Station} {safe}".Trim();
    }

    // -----------------------------------------------------------------------
    // Texto da comanda de teste
    // -----------------------------------------------------------------------

    private static string Center(string text, int columns)
    {
        var gap = columns - text.Length;
        return gap <= 0 ? text : new string(' ', gap / 2) + text;
    }

    private static string Ruler(int columns)
    {
        const string digits = "1234567890";
        var builder = new StringBuilder(columns);
        for (var i = 0; i < columns; i++) builder.Append(digits[i % 10]);
        return builder.ToString();
    }

    private static List<string> Wrap(string text, int width)
    {
        var lines = new List<string>();
        var current = string.Empty;
        foreach (var raw in text.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            var word = raw;
            while (word.Length > width)
            {
                if (current.Length > 0)
                {
                    lines.Add(current);
                    current = string.Empty;
                }
                lines.Add(word[..width]);
                word = word[width..];
            }

            if (current.Length == 0) current = word;
            else if (current.Length + 1 + word.Length <= width) current += " " + word;
            else
            {
                lines.Add(current);
                current = word;
            }
        }

        if (current.Length > 0) lines.Add(current);
        if (lines.Count == 0) lines.Add(string.Empty);
        return lines;
    }

    private static PrintResult Fail(string code, string message) => new(false, code, message);
}