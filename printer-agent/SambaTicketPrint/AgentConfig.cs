// printer-agent/SambaTicketPrint/AgentConfig.cs
//
// CHANGELOG
// 2026-12-07: Terceira estação: cashier (Caixa), que imprime o pedido completo
// com valores e soma.
// - Stations.Cashier = "cashier"; aceita em Parse (API e linha de comando).
// - cashierPrinter no config.json: nome real da impressora do caixa. Arquivo
//   antigo sem o campo continua valendo (a estação fica sem impressora).
// - ConfiguredStations lista, nesta ordem: kitchen, bar, cashier. PrinterFor
//   ("cashier") devolve só a impressora do caixa. A estação combined NÃO usa a
//   do caixa: segue sendo cozinha e, na falta dela, copa.
// 2026-12-03: Novos campos printMode e cutMode no config.json.
// - printMode: "raw" (padrão) envia ESC/POS direto à fila da impressora
//   (RawPrinter.cs), com o comando de corte; "driver" desenha pelo driver do
//   Windows (TicketPrinter, GDI). O padrão passou a ser raw porque, no teste em
//   produção (V320L, 80 mm), o caminho do driver perdeu os espaços e não cortou.
// - cutMode: comando de corte do modo raw (CutModes: full, partial, full-feed,
//   partial-feed, esc-m, none). Padrão: full.
// - Arquivo antigo sem esses campos continua valendo: ganha os padrões. Valor
//   desconhecido volta ao padrão. version continua 1 (mudança só aditiva).
// 2026-11-30: Criado. Configuração do serviço local de impressão.
// - AgentPaths: pasta de dados do serviço (%LOCALAPPDATA%\SambaTicket), com
//   config.json e agent.log. Por usuário, sem exigir administrador.
// - Stations: nomes das estações aceitas na API: kitchen (Cozinha), bar (Copa)
//   e combined ("uma comanda só"). Os valores kitchen e bar são os mesmos de
//   KitchenPrintStation.databaseValue no app Flutter.
// - AgentConfig: porta, impressora da cozinha, impressora da copa e origens
//   permitidas (CORS). A impressora é guardada pelo NOME REAL do Windows.
//   A estação combined usa a impressora da cozinha (e, se ela não existir,
//   a da copa).
// - ConfigStore: Load() nunca lança exceção (arquivo ausente ou inválido volta
//   ao padrão e informa o problema); Save() grava de forma atômica (arquivo
//   temporário + troca), para uma queda de energia não deixar o JSON pela
//   metade.
// - Origens: só https, ou http em localhost/127.0.0.1 (desenvolvimento). A
//   origem de produção https://sambaticket.web.app sempre existe na lista.
//   Domínios próprios de tenants entram em allowedOrigins.

using System.Text.Json;
using System.Text.Json.Serialization;

namespace SambaTicketPrint;

/// <summary>Caminhos de dados do serviço (por usuário do Windows).</summary>
public static class AgentPaths
{
    public static string DataDir { get; } = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "SambaTicket");

    public static string ConfigFile => Path.Combine(DataDir, "config.json");

    public static string LogFile => Path.Combine(DataDir, "agent.log");
}

/// <summary>Estações de impressão aceitas pela API.</summary>
public static class Stations
{
    public const string Kitchen = "kitchen";
    public const string Bar = "bar";
    public const string Combined = "combined";
    public const string Cashier = "cashier";

    /// <summary>Estação normalizada, ou null se o valor não for aceito.</summary>
    public static string? Parse(string? value) =>
        value?.Trim().ToLowerInvariant() switch
        {
            Kitchen => Kitchen,
            Bar => Bar,
            Combined => Combined,
            Cashier => Cashier,
            _ => null,
        };
}

/// <summary>Modos de impressão aceitos (valor de "printMode" no config.json).</summary>
public static class PrintModes
{
    public const string Raw = "raw";
    public const string Driver = "driver";

    /// <summary>Modo normalizado, ou null se o valor não for aceito.</summary>
    public static string? Parse(string? value) =>
        value?.Trim().ToLowerInvariant() switch
        {
            Raw => Raw,
            Driver => Driver,
            _ => null,
        };
}

/// <summary>Conteúdo do config.json.</summary>
public sealed class AgentConfig
{
    public const int DefaultPort = 47631;
    public const string DefaultOrigin = "https://sambaticket.web.app";

    public int Version { get; set; } = 1;

    public int Port { get; set; } = DefaultPort;

    /// <summary>Nome real da impressora da cozinha no Windows.</summary>
    public string? KitchenPrinter { get; set; }

    /// <summary>Nome real da impressora da copa no Windows.</summary>
    public string? BarPrinter { get; set; }

    /// <summary>Nome real da impressora do caixa (pedido completo) no Windows.</summary>
    public string? CashierPrinter { get; set; }

    /// <summary>raw (ESC/POS direto, padrão) ou driver (desenho pelo driver).</summary>
    public string PrintMode { get; set; } = PrintModes.Raw;

    /// <summary>Comando de corte do modo raw (ver CutModes). Padrão: full.</summary>
    public string CutMode { get; set; } = CutModes.Full;

    /// <summary>Origens (https://dominio) autorizadas a chamar a API.</summary>
    public List<string> AllowedOrigins { get; set; } = new() { DefaultOrigin };

    /// <summary>Estações que têm impressora configurada (ordem: cozinha, copa).</summary>
    [JsonIgnore]
    public IReadOnlyList<string> ConfiguredStations
    {
        get
        {
            var list = new List<string>(2);
            if (!string.IsNullOrWhiteSpace(KitchenPrinter)) list.Add(Stations.Kitchen);
            if (!string.IsNullOrWhiteSpace(BarPrinter)) list.Add(Stations.Bar);
            if (!string.IsNullOrWhiteSpace(CashierPrinter)) list.Add(Stations.Cashier);
            return list;
        }
    }

    /// <summary>
    /// Impressora da estação, ou null se não houver. combined usa a da cozinha
    /// e, na falta dela, a da copa.
    /// </summary>
    public string? PrinterFor(string station) => station switch
    {
        Stations.Kitchen => Clean(KitchenPrinter),
        Stations.Bar => Clean(BarPrinter),
        Stations.Cashier => Clean(CashierPrinter),
        Stations.Combined => Clean(KitchenPrinter) ?? Clean(BarPrinter),
        _ => null,
    };

    private static string? Clean(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}

/// <summary>Leitura e gravação do config.json.</summary>
public static class ConfigStore
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        WriteIndented = true,
        ReadCommentHandling = JsonCommentHandling.Skip,
        AllowTrailingCommas = true,
    };

    /// <summary>
    /// Lê o config.json. Nunca lança: se o arquivo não existir devolve o padrão
    /// (problem = null); se estiver inválido devolve o padrão e descreve o
    /// problema em [problem].
    /// </summary>
    public static AgentConfig Load(out string? problem)
    {
        problem = null;
        try
        {
            if (File.Exists(AgentPaths.ConfigFile))
            {
                var text = File.ReadAllText(AgentPaths.ConfigFile);
                var config = JsonSerializer.Deserialize<AgentConfig>(text, JsonOptions);
                if (config != null) return Normalize(config);
                problem = "config.json vazio";
            }
        }
        catch (Exception error)
        {
            problem = $"config.json inválido ({error.GetType().Name})";
        }

        return Normalize(new AgentConfig());
    }

    /// <summary>Grava o config.json de forma atômica (arquivo temporário + troca).</summary>
    public static void Save(AgentConfig config)
    {
        Directory.CreateDirectory(AgentPaths.DataDir);
        var normalized = Normalize(config);
        var temp = AgentPaths.ConfigFile + ".tmp";
        File.WriteAllText(temp, JsonSerializer.Serialize(normalized, JsonOptions));
        File.Move(temp, AgentPaths.ConfigFile, overwrite: true);
    }

    /// <summary>
    /// Origem no formato do cabeçalho Origin (esquema://host[:porta], minúscula),
    /// ou null se não for aceita: só https, ou http em localhost/127.0.0.1.
    /// </summary>
    public static string? NormalizeOrigin(string? value)
    {
        if (string.IsNullOrWhiteSpace(value)) return null;
        if (!Uri.TryCreate(value.Trim(), UriKind.Absolute, out var uri)) return null;
        if (!string.IsNullOrEmpty(uri.UserInfo)) return null;

        var isLocal = uri.Host is "localhost" or "127.0.0.1";
        var secure = uri.Scheme == Uri.UriSchemeHttps;
        var plainLocal = uri.Scheme == Uri.UriSchemeHttp && isLocal;
        if (!secure && !plainLocal) return null;

        return uri.GetLeftPart(UriPartial.Authority).ToLowerInvariant();
    }

    private static AgentConfig Normalize(AgentConfig config)
    {
        config.Version = 1;
        if (config.Port is < 1024 or > 65535) config.Port = AgentConfig.DefaultPort;

        config.KitchenPrinter = Trimmed(config.KitchenPrinter);
        config.BarPrinter = Trimmed(config.BarPrinter);
        config.CashierPrinter = Trimmed(config.CashierPrinter);
        config.PrintMode = PrintModes.Parse(config.PrintMode) ?? PrintModes.Raw;
        config.CutMode = CutModes.Parse(config.CutMode) ?? CutModes.Full;

        var origins = new List<string> { AgentConfig.DefaultOrigin };
        foreach (var raw in config.AllowedOrigins ?? new List<string>())
        {
            var origin = NormalizeOrigin(raw);
            if (origin != null && !origins.Contains(origin)) origins.Add(origin);
        }
        config.AllowedOrigins = origins;

        return config;
    }

    private static string? Trimmed(string? value) =>
        string.IsNullOrWhiteSpace(value) ? null : value.Trim();
}