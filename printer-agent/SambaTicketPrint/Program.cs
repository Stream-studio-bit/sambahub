// printer-agent/SambaTicketPrint/Program.cs
//
// CHANGELOG
// 2026-12-03 (3): Modo de impressão e corte vindos do config.json.
// - /print lê printMode (raw ou driver) e cutMode do config.json a cada comanda
//   (o ConfigCache relê o arquivo quando ele muda, sem reiniciar) e os passa ao
//   TicketPrinter por PrintOptions. O padrão é raw com corte full.
// - agent.log: a linha de início e as de impressão (ok e falha) trazem
//   mode=... cut=..., para diagnosticar por que um cupom não cortou.
// - GET /health (origem permitida) devolve também printMode e cutMode.
// - Contrato de /print e códigos de erro inalterados.
// 2026-11-30 (2): Corrigido o aviso ASP0016 do build. As rotas /health e /print
// eram lambdas (HttpContext) => Task<IResult>, que o ASP.NET trata como
// RequestDelegate e DESCARTA o IResult: a resposta sairia vazia, sem JSON.
// Agora são Func<HttpContext, Task<IResult>> tipados, e o resultado é escrito
// na resposta. Nada mais mudou.
// 2026-11-30: Criado. Ponto de entrada do SambaTicketPrint.exe.
// - Com argumento "--comando" executa o comando de Cli.cs e termina. Sem
//   argumentos sobe o serviço local.
// - Instância única por usuário do Windows (mutex Local\SambaTicketPrint.Agent):
//   uma segunda abertura (ex.: reinício do atalho) encerra em silêncio.
// - Kestrel só em 127.0.0.1:<porta> (porta do config.json, padrão 47631), sem
//   cabeçalho Server e com corpo máximo de 256 KB.
// - config.json é relido sozinho quando o arquivo muda (ConfigCache): trocar
//   impressora ou origem permitida não exige reiniciar. A porta só muda ao
//   reiniciar.
// - Pipeline: registro de recusas (403/415/429 no agent.log) -> OriginGuard
//   (Host, Origin, CORS, limite) -> tratamento de erros (mantém os cabeçalhos
//   CORS na resposta de erro) -> rotas.
// - Rotas (JSON, campos em camelCase):
//   GET /health
//     Sem Origin (diagnóstico): {ok, version}.
//     Origem permitida: {ok, version, port, stations:[{station, printer,
//     available, state}]}, só das estações com impressora configurada; o
//     dashboard usa para ligar as estações e mostrar o status.
//   GET /printers
//     {ok, printers:[{name, driver, port, isDefault, available, state,
//     statusCode}]}
//   POST /print   corpo: {jobId, station, paperMm, columns, lines[]}
//     200 {ok:true, duplicate, station, printer}
//     400 invalid_json | invalid_station | invalid_request
//     409 station_not_configured | printer_not_found | printer_unavailable
//     503 busy | 504 timeout | 500 print_failed
//     Erros: {ok:false, error, message, state?}. Em qualquer erro o dashboard
//     deve cair no window.print() (a comanda já foi reservada no banco).
//   O jobId deve ser único por comanda E por estação: a repetição na mesma
//   impressora em 2 minutos é ignorada (duplicate:true).
// - Não há rota de teste: o teste do instalador usa o comando --test-print e o
//   do dashboard usa /print com a comanda de teste.
// - O agent.log recebe só eventos (iniciou, imprimiu, falhou, recusou). Nunca o
//   conteúdo da comanda.

using System.Net;
using System.Text.Json;

namespace SambaTicketPrint;

public static class Program
{
    private const string MutexName = @"Local\SambaTicketPrint.Agent";
    private const long MaxBodyBytes = 256 * 1024;

    public static async Task<int> Main(string[] args)
    {
        if (Cli.IsCliInvocation(args)) return await Cli.RunAsync(args);

        using var instance = new Mutex(true, MutexName, out var isFirstInstance);
        if (!isFirstInstance)
        {
            AgentLog.Info("Já existe uma instância em execução; esta foi encerrada.");
            return 0;
        }

        var config = ConfigStore.Load(out var startupProblem);
        if (startupProblem != null) AgentLog.Warn(startupProblem);
        var cache = new ConfigCache(config);

        try
        {
            var builder = WebApplication.CreateBuilder(new WebApplicationOptions
            {
                ContentRootPath = AppContext.BaseDirectory,
            });
            builder.Logging.ClearProviders();
            builder.WebHost.ConfigureKestrel(options =>
            {
                options.AddServerHeader = false;
                options.Limits.MaxRequestBodySize = MaxBodyBytes;
                options.Listen(IPAddress.Loopback, config.Port);
            });

            var app = builder.Build();

            app.Use(async (context, next) =>
            {
                await next(context);
                var status = context.Response.StatusCode;
                if (status is 403 or 415 or 429)
                {
                    AgentLog.Warn(
                        $"Recusada {context.Request.Method} {context.Request.Path} -> {status} "
                        + $"(origin={context.Request.Headers["Origin"]}, host={context.Request.Host})");
                }
            });

            app.UseMiddleware<OriginGuard>(new GuardOptions
            {
                Port = config.Port,
                AllowedOrigins = () => cache.Get().AllowedOrigins,
            });

            app.Use(async (context, next) =>
            {
                try
                {
                    await next(context);
                }
                catch (BadHttpRequestException bad)
                {
                    if (!context.Response.HasStarted)
                    {
                        context.Response.StatusCode = bad.StatusCode;
                        await context.Response.WriteAsJsonAsync(new { ok = false, error = "bad_request" });
                    }
                }
                catch (OperationCanceledException)
                {
                    // O navegador desistiu da chamada; nada a responder.
                }
                catch (Exception error)
                {
                    AgentLog.Error($"Erro em {context.Request.Method} {context.Request.Path}.", error);
                    if (!context.Response.HasStarted)
                    {
                        context.Response.StatusCode = StatusCodes.Status500InternalServerError;
                        await context.Response.WriteAsJsonAsync(new { ok = false, error = "internal_error" });
                    }
                }
            });

            // Func tipado (e não lambda solta): uma lambda (HttpContext) => Task<IResult>
            // vira RequestDelegate e o IResult seria descartado (resposta vazia).
            Func<HttpContext, Task<IResult>> health = context => HealthAsync(context, cache);
            Func<HttpContext, Task<IResult>> print = context => PrintAsync(context, cache);

            app.MapGet("/health", health);
            app.MapGet("/printers", PrintersAsync);
            app.MapPost("/print", print);

            AgentLog.Info(
                $"Iniciado v{Cli.AppVersion} em 127.0.0.1:{config.Port} "
                + $"(modo={config.PrintMode}, corte={config.CutMode}).");
            await app.RunAsync();
            AgentLog.Info("Encerrado.");
            return 0;
        }
        catch (Exception error)
        {
            AgentLog.Error($"Falha ao iniciar ou executar o serviço (porta {config.Port} ocupada?).", error);
            return 2;
        }
    }

    // -----------------------------------------------------------------------
    // Rotas
    // -----------------------------------------------------------------------

    private static async Task<IResult> HealthAsync(HttpContext context, ConfigCache cache)
    {
        if (!context.IsTrustedOrigin())
        {
            return Results.Json(new { ok = true, version = Cli.AppVersion });
        }

        var config = cache.Get();
        var tasks = config.ConfiguredStations.Select(async station =>
        {
            var name = config.PrinterFor(station)!;
            var info = await PrinterCatalog.FindAsync(name);
            return new StationStatus(station, name, info?.Available ?? false, info?.State ?? "removed");
        });
        var stations = await Task.WhenAll(tasks);

        return Results.Json(new
        {
            ok = true,
            version = Cli.AppVersion,
            port = config.Port,
            printMode = config.PrintMode,
            cutMode = config.CutMode,
            stations,
        });
    }

    private static async Task<IResult> PrintersAsync()
    {
        var printers = await PrinterCatalog.ListAsync();
        return Results.Json(new { ok = true, printers });
    }

    private static async Task<IResult> PrintAsync(HttpContext context, ConfigCache cache)
    {
        PrintRequest? request;
        try
        {
            request = await context.Request.ReadFromJsonAsync<PrintRequest>(context.RequestAborted);
        }
        catch (JsonException)
        {
            return Fail(400, "invalid_json", "JSON inválido.");
        }

        if (request == null) return Fail(400, "invalid_json", "Corpo vazio.");

        var station = Stations.Parse(request.Station);
        if (station == null) return Fail(400, "invalid_station", "Estação inválida.");
        request.Station = station;

        var config = cache.Get();
        var printer = config.PrinterFor(station);
        if (printer == null)
        {
            return Fail(409, "station_not_configured", "A estação não tem impressora configurada.");
        }

        var info = await PrinterCatalog.FindAsync(printer);
        if (info == null)
        {
            AgentLog.Warn($"Impressora não encontrada: station={station} printer={printer}");
            return Fail(409, "printer_not_found", "Impressora não encontrada no Windows.");
        }

        if (!info.Available)
        {
            AgentLog.Warn($"Impressora indisponível: station={station} printer={printer} state={info.State}");
            return Fail(409, "printer_unavailable", $"Impressora indisponível ({info.State}).", info.State);
        }

        var options = new PrintOptions(config.PrintMode, config.CutMode);
        var result = await TicketPrinter.PrintAsync(
            printer,
            request,
            context.RequestAborted,
            options);
        var origin = context.Items[OriginGuard.OriginKey] as string;

        if (result.Ok)
        {
            AgentLog.Info(
                $"Impressão {(result.Duplicate ? "repetida (ignorada)" : "enviada")}: "
                + $"station={station} printer={printer} job={request.JobId} origin={origin} "
                + $"mode={options.PrintMode} cut={options.CutMode}");
            return Results.Json(new { ok = true, duplicate = result.Duplicate, station, printer });
        }

        AgentLog.Warn(
            $"Impressão falhou ({result.ErrorCode}): station={station} printer={printer} "
            + $"job={request.JobId} origin={origin} mode={options.PrintMode} cut={options.CutMode} "
            + $"{result.Message}");

        var status = result.ErrorCode switch
        {
            "invalid_request" => 400,
            "printer_not_found" => 409,
            "busy" => 503,
            "timeout" => 504,
            "cancelled" => 499,
            _ => 500,
        };
        return Fail(status, result.ErrorCode ?? "print_failed", result.Message ?? "Falha ao imprimir.");
    }

    private static IResult Fail(int status, string code, string message, string? state = null) =>
        Results.Json(new { ok = false, error = code, message, state }, statusCode: status);
}

/// <summary>Estado de uma estação com impressora configurada (resposta de /health).</summary>
public sealed record StationStatus(string Station, string Printer, bool Available, string State);

/// <summary>Mantém o config.json em memória e o relê quando o arquivo muda.</summary>
public sealed class ConfigCache
{
    private readonly object _lock = new();
    private AgentConfig _config;
    private DateTime _stamp;

    public ConfigCache(AgentConfig initial)
    {
        _config = initial;
        _stamp = CurrentStamp();
    }

    public AgentConfig Get()
    {
        lock (_lock)
        {
            var stamp = CurrentStamp();
            if (stamp != _stamp)
            {
                _config = ConfigStore.Load(out var problem);
                _stamp = stamp;
                if (problem != null) AgentLog.Warn(problem);
                else AgentLog.Info("config.json recarregado.");
            }
            return _config;
        }
    }

    private static DateTime CurrentStamp() =>
        File.Exists(AgentPaths.ConfigFile)
            ? File.GetLastWriteTimeUtc(AgentPaths.ConfigFile)
            : DateTime.MinValue;
}