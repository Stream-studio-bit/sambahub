// printer-agent/SambaTicketPrint/Cli.cs
//
// CHANGELOG
// 2026-12-07: Estação do caixa (cashier).
// - --write-config ganha --cashier <nome>: grava a impressora do caixa (pedido
//   completo com valores). Nome vazio limpa; o nome precisa existir no Windows.
// - --test-print aceita --station cashier; o título do teste diz CAIXA.
// 2026-12-03: Modo de impressão e corte nos comandos.
// - --write-config ganha --mode raw|driver e --cut <modo> (full, partial,
//   full-feed, partial-feed, esc-m, none): gravam printMode e cutMode no
//   config.json. Valor inválido: código de saída 1.
// - --test-print passa a usar o modo e o corte do config.json (padrão raw +
//   full, igual ao serviço) e aceita --mode e --cut para testar uma variação
//   sem mexer na configuração. O botão "Testar" do instalador, que roda antes de
//   existir config, usa o padrão: ESC/POS direto com corte.
// 2026-11-30: Criado. Comandos de linha de comando do SambaTicketPrint.exe,
// usados pelo instalador (e para diagnóstico). Sem argumentos o programa
// sobe o serviço (Program.cs); com um argumento que começa com "--" ele
// executa um comando e termina.
// - O programa é WinExe (sem console), então o resultado de cada comando vai
//   para o arquivo indicado em --out (UTF-8 com BOM, que o Inno Setup lê com
//   acentos) e para o código de saída.
// - Comandos:
//     --version
//     --list-printers --out <arquivo>
//         1ª linha: impressora padrão do Windows (vazia se não houver);
//         demais linhas: nome real de cada impressora instalada.
//     --write-config [--kitchen <nome>] [--bar <nome>] [--cashier <nome>]
//                    [--origin <https://...>] [--mode raw|driver] [--cut <modo>]
//         grava o config.json. Nome vazio limpa a impressora da estação. O
//         nome precisa existir no Windows (usa a grafia instalada).
//     --test-print [--station kitchen|bar|cashier|combined] [--printer <nome>]
//                  [--paper 58|80] [--columns <n>] [--mode raw|driver]
//                  [--cut <modo>]
//         imprime a comanda de teste. Sem --printer usa a impressora da
//         estação no config.json; com --printer não precisa de config (botão
//         "Testar impressão" do instalador, antes de gravar).
//   --out <arquivo> vale para todos (mensagem "OK" ou "ERRO codigo: texto").
// - Códigos de saída: 0 ok, 1 uso incorreto, 2 erro interno, 3 impressora
//   não encontrada, 4 falha ao imprimir.
// - A inicialização com o Windows (chave HKCU Run) e o encerramento do
//   processo na atualização/desinstalação ficam por conta do instalador.

using System.Reflection;
using System.Text;

namespace SambaTicketPrint;

public static class Cli
{
    public const int ExitOk = 0;
    public const int ExitUsage = 1;
    public const int ExitError = 2;
    public const int ExitPrinterNotFound = 3;
    public const int ExitPrintFailed = 4;

    /// <summary>Versão do programa (major.minor.build).</summary>
    public static string AppVersion { get; } = ReadVersion();

    /// <summary>true se os argumentos pedem um comando (e não o serviço).</summary>
    public static bool IsCliInvocation(string[] args) =>
        args.Length > 0 && args[0].StartsWith("--", StringComparison.Ordinal);

    /// <summary>Executa o comando e devolve o código de saída.</summary>
    public static async Task<int> RunAsync(string[] args)
    {
        var output = new StringBuilder();
        string? outPath = null;
        int exit;

        try
        {
            if (!TryParse(args, out var command, out var options, out var parseError))
            {
                output.AppendLine($"ERRO usage: {parseError}");
                AppendUsage(output);
                exit = ExitUsage;
            }
            else
            {
                options.TryGetValue("out", out outPath);
                exit = await ExecuteAsync(command, options, output);
            }
        }
        catch (Exception error)
        {
            output.AppendLine($"ERRO internal: {error.GetType().Name}: {error.Message}");
            exit = ExitError;
        }

        if (!string.IsNullOrWhiteSpace(outPath))
        {
            try
            {
                File.WriteAllText(outPath, output.ToString(), new UTF8Encoding(true));
            }
            catch (Exception)
            {
                // Sem como informar: o código de saída já diz o resultado.
            }
        }

        return exit;
    }

    private static async Task<int> ExecuteAsync(
        string command,
        Dictionary<string, string> options,
        StringBuilder output)
    {
        switch (command)
        {
            case "--version":
                output.AppendLine(AppVersion);
                return ExitOk;
            case "--list-printers":
                return await ListPrintersAsync(options, output);
            case "--write-config":
                return WriteConfig(options, output);
            case "--test-print":
                return await TestPrintAsync(options, output);
            default:
                output.AppendLine($"ERRO usage: comando desconhecido ({command}).");
                AppendUsage(output);
                return ExitUsage;
        }
    }

    // -----------------------------------------------------------------------
    // --list-printers
    // -----------------------------------------------------------------------

    private static async Task<int> ListPrintersAsync(
        Dictionary<string, string> options,
        StringBuilder output)
    {
        if (!options.ContainsKey("out") || string.IsNullOrWhiteSpace(options["out"]))
        {
            output.AppendLine("ERRO usage: --list-printers exige --out <arquivo>.");
            return ExitUsage;
        }

        var printers = await PrinterCatalog.ListAsync();
        var defaultName = printers.FirstOrDefault(printer => printer.IsDefault)?.Name;
        output.AppendLine(defaultName ?? string.Empty);
        foreach (var printer in printers) output.AppendLine(printer.Name);
        return ExitOk;
    }

    // -----------------------------------------------------------------------
    // --write-config
    // -----------------------------------------------------------------------

    private static int WriteConfig(Dictionary<string, string> options, StringBuilder output)
    {
        var config = ConfigStore.Load(out _);
        var installed = PrinterCatalog.InstalledNames();

        if (options.TryGetValue("kitchen", out var kitchen))
        {
            if (!ResolvePrinter(kitchen, installed, out var resolved))
            {
                output.AppendLine($"ERRO printer_not_found: {kitchen}");
                return ExitPrinterNotFound;
            }
            config.KitchenPrinter = resolved;
        }

        if (options.TryGetValue("bar", out var bar))
        {
            if (!ResolvePrinter(bar, installed, out var resolved))
            {
                output.AppendLine($"ERRO printer_not_found: {bar}");
                return ExitPrinterNotFound;
            }
            config.BarPrinter = resolved;
        }

        if (options.TryGetValue("cashier", out var cashier))
        {
            if (!ResolvePrinter(cashier, installed, out var resolved))
            {
                output.AppendLine($"ERRO printer_not_found: {cashier}");
                return ExitPrinterNotFound;
            }
            config.CashierPrinter = resolved;
        }

        if (options.TryGetValue("origin", out var rawOrigin))
        {
            var origin = ConfigStore.NormalizeOrigin(rawOrigin);
            if (origin == null)
            {
                output.AppendLine($"ERRO usage: origem inválida ({rawOrigin}).");
                return ExitUsage;
            }
            if (!config.AllowedOrigins.Contains(origin)) config.AllowedOrigins.Add(origin);
        }

        if (options.TryGetValue("mode", out var rawMode))
        {
            var mode = PrintModes.Parse(rawMode);
            if (mode == null)
            {
                output.AppendLine($"ERRO usage: --mode deve ser raw ou driver ({rawMode}).");
                return ExitUsage;
            }
            config.PrintMode = mode;
        }

        if (options.TryGetValue("cut", out var rawCut))
        {
            var cut = CutModes.Parse(rawCut);
            if (cut == null)
            {
                output.AppendLine($"ERRO usage: --cut inválido ({rawCut}). Use full, partial, full-feed, partial-feed, esc-m ou none.");
                return ExitUsage;
            }
            config.CutMode = cut;
        }

        ConfigStore.Save(config);
        output.AppendLine("OK");
        return ExitOk;
    }

    /// <summary>
    /// Nome vazio limpa a impressora (resolved = null). Nome preenchido precisa
    /// existir no Windows; resolved recebe a grafia instalada.
    /// </summary>
    private static bool ResolvePrinter(string? name, IReadOnlyList<string> installed, out string? resolved)
    {
        resolved = null;
        if (string.IsNullOrWhiteSpace(name)) return true;

        var match = installed.FirstOrDefault(
            printer => string.Equals(printer, name.Trim(), StringComparison.OrdinalIgnoreCase));
        if (match == null) return false;

        resolved = match;
        return true;
    }

    // -----------------------------------------------------------------------
    // --test-print
    // -----------------------------------------------------------------------

    private static async Task<int> TestPrintAsync(Dictionary<string, string> options, StringBuilder output)
    {
        var station = Stations.Kitchen;
        if (options.TryGetValue("station", out var rawStation))
        {
            var parsed = Stations.Parse(rawStation);
            if (parsed == null)
            {
                output.AppendLine($"ERRO usage: estação inválida ({rawStation}).");
                return ExitUsage;
            }
            station = parsed;
        }

        var paper = 80;
        if (options.TryGetValue("paper", out var rawPaper)
            && (!int.TryParse(rawPaper, out paper) || paper is not (58 or 80)))
        {
            output.AppendLine("ERRO usage: --paper deve ser 58 ou 80.");
            return ExitUsage;
        }

        var columns = paper == 58 ? 32 : 48;
        if (options.TryGetValue("columns", out var rawColumns)
            && (!int.TryParse(rawColumns, out columns) || columns is < 20 or > 64))
        {
            output.AppendLine("ERRO usage: --columns deve estar entre 20 e 64.");
            return ExitUsage;
        }

        var stored = ConfigStore.Load(out _);

        var printMode = stored.PrintMode;
        if (options.TryGetValue("mode", out var rawMode))
        {
            var parsedMode = PrintModes.Parse(rawMode);
            if (parsedMode == null)
            {
                output.AppendLine($"ERRO usage: --mode deve ser raw ou driver ({rawMode}).");
                return ExitUsage;
            }
            printMode = parsedMode;
        }

        var cutMode = stored.CutMode;
        if (options.TryGetValue("cut", out var rawCut))
        {
            var parsedCut = CutModes.Parse(rawCut);
            if (parsedCut == null)
            {
                output.AppendLine($"ERRO usage: --cut inválido ({rawCut}). Use full, partial, full-feed, partial-feed, esc-m ou none.");
                return ExitUsage;
            }
            cutMode = parsedCut;
        }

        string? printer = null;
        if (options.TryGetValue("printer", out var rawPrinter) && !string.IsNullOrWhiteSpace(rawPrinter))
        {
            printer = rawPrinter.Trim();
        }
        else
        {
            printer = stored.PrinterFor(station);
        }

        if (printer == null)
        {
            output.AppendLine($"ERRO no_printer: a estação {station} não tem impressora configurada.");
            return ExitPrinterNotFound;
        }

        var request = new PrintRequest
        {
            JobId = $"test-{Guid.NewGuid():N}",
            Station = station,
            PaperMm = paper,
            Columns = columns,
            Lines = TicketPrinter.BuildTestLines(StationLabel(station), printer, columns),
        };

        var result = await TicketPrinter.PrintAsync(
            printer,
            request,
            CancellationToken.None,
            new PrintOptions(printMode, cutMode));
        if (result.Ok)
        {
            output.AppendLine("OK");
            return ExitOk;
        }

        output.AppendLine($"ERRO {result.ErrorCode}: {result.Message}");
        return result.ErrorCode == "printer_not_found" ? ExitPrinterNotFound : ExitPrintFailed;
    }

    private static string StationLabel(string station) => station switch
    {
        Stations.Kitchen => "COZINHA",
        Stations.Cashier => "CAIXA",
        Stations.Bar => "COPA",
        _ => "COZINHA + COPA",
    };

    // -----------------------------------------------------------------------
    // Argumentos
    // -----------------------------------------------------------------------

    /// <summary>Lê "--comando --opcao valor --opcao valor ...". Chaves em minúsculas.</summary>
    private static bool TryParse(
        string[] args,
        out string command,
        out Dictionary<string, string> options,
        out string? error)
    {
        command = args[0].ToLowerInvariant();
        options = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        error = null;

        for (var i = 1; i < args.Length; i += 2)
        {
            var key = args[i];
            if (!key.StartsWith("--", StringComparison.Ordinal) || key.Length < 3)
            {
                error = $"opção inesperada ({key}).";
                return false;
            }
            if (i + 1 >= args.Length)
            {
                error = $"a opção {key} está sem valor.";
                return false;
            }
            options[key[2..].ToLowerInvariant()] = args[i + 1];
        }

        return true;
    }

    private static void AppendUsage(StringBuilder output)
    {
        output.AppendLine("Uso:");
        output.AppendLine("  SambaTicketPrint.exe --version");
        output.AppendLine("  SambaTicketPrint.exe --list-printers --out <arquivo>");
        output.AppendLine("  SambaTicketPrint.exe --write-config [--kitchen <nome>] [--bar <nome>] [--cashier <nome>] [--origin <https://...>] [--mode raw|driver] [--cut <modo>]");
        output.AppendLine("  Modos de corte: full, partial, full-feed, partial-feed, esc-m, none.");
        output.AppendLine("  SambaTicketPrint.exe --test-print [--station kitchen|bar|cashier|combined] [--printer <nome>] [--paper 58|80] [--columns <n>] [--mode raw|driver] [--cut <modo>]");
        output.AppendLine("  Todos aceitam --out <arquivo> para gravar a mensagem.");
    }

    private static string ReadVersion()
    {
        var version = Assembly.GetExecutingAssembly().GetName().Version;
        return version == null ? "0.0.0" : $"{version.Major}.{version.Minor}.{version.Build}";
    }
}