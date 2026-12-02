// printer-agent/SambaTicketPrint/OriginGuard.cs
//
// CHANGELOG
// 2026-11-30: Criado. Middleware que protege a API local contra chamadas
// indevidas (ele roda antes de qualquer rota).
// - Host: só aceita 127.0.0.1:<porta> e localhost:<porta>. Bloqueia DNS
//   rebinding (um site que aponta o próprio domínio para 127.0.0.1 chega com
//   outro Host e é recusado).
// - Origin: o navegador envia o Origin e a página não consegue forjá-lo. Só
//   passa quem está em allowedOrigins (config.json). Origin ausente (curl,
//   barra de endereço) só é aceito em GET /health, que devolve o mínimo; as
//   demais rotas exigem Origin permitido. Origin "null" (iframe isolado,
//   arquivo local) é recusado.
// - CORS: responde com a origem permitida (nunca "*"), Vary: Origin e o
//   preflight (OPTIONS) com 204. Também devolve
//   Access-Control-Allow-Private-Network quando o navegador pergunta (o
//   Chrome atual usa a permissão Local Network Access, mas isso não atrapalha
//   versões que ainda fazem o preflight de rede privada). Origem recusada não
//   recebe cabeçalho CORS algum.
// - POST só com Content-Type application/json (também obriga o navegador a
//   fazer preflight).
// - Limite de 300 requisições por minuto, contado só depois de Host e Origin
//   válidos, para um site hostil não esgotar o limite do dashboard.
// - Todas as respostas levam Cache-Control: no-store e
//   X-Content-Type-Options: nosniff.
// - O tamanho máximo do corpo é configurado no Kestrel (Program.cs).
// - Rotas leem HttpContext.IsTrustedOrigin() para saber se a chamada veio de
//   uma origem permitida (true) ou é um GET /health sem Origin (false).

namespace SambaTicketPrint;

/// <summary>Opções do middleware.</summary>
public sealed class GuardOptions
{
    /// <summary>Porta em que o serviço escuta (parte do Host aceito).</summary>
    public required int Port { get; init; }

    /// <summary>Origens permitidas, lidas a cada requisição (acompanha o config.json).</summary>
    public required Func<IReadOnlyCollection<string>> AllowedOrigins { get; init; }
}

public sealed class OriginGuard
{
    public const string TrustedKey = "SambaTicket.Trusted";
    public const string OriginKey = "SambaTicket.Origin";

    private const int MaxRequestsPerWindow = 300;
    private static readonly TimeSpan RateWindow = TimeSpan.FromMinutes(1);

    private readonly RequestDelegate _next;
    private readonly GuardOptions _options;
    private readonly HashSet<string> _hosts;

    private readonly object _rateLock = new();
    private DateTimeOffset _windowStart = DateTimeOffset.UtcNow;
    private int _windowCount;

    public OriginGuard(RequestDelegate next, GuardOptions options)
    {
        _next = next;
        _options = options;
        _hosts = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            $"127.0.0.1:{options.Port}",
            $"localhost:{options.Port}",
        };
    }

    public async Task InvokeAsync(HttpContext context)
    {
        var request = context.Request;
        var response = context.Response;

        response.Headers["Cache-Control"] = "no-store";
        response.Headers["X-Content-Type-Options"] = "nosniff";
        response.Headers["Vary"] = "Origin";

        // 1) Host.
        var host = request.Host.Value ?? string.Empty;
        if (!_hosts.Contains(host))
        {
            await Reject(context, StatusCodes.Status403Forbidden, "host_not_allowed");
            return;
        }

        // 2) Origin.
        string? origin = null;
        if (request.Headers.TryGetValue("Origin", out var originValues))
        {
            origin = originValues.Count == 1 ? ConfigStore.NormalizeOrigin(originValues[0]) : null;
            if (origin == null || !IsAllowed(origin))
            {
                await Reject(context, StatusCodes.Status403Forbidden, "origin_not_allowed");
                return;
            }
        }
        else
        {
            var isHealth = HttpMethods.IsGet(request.Method)
                && string.Equals(request.Path.Value, "/health", StringComparison.OrdinalIgnoreCase);
            if (!isHealth)
            {
                await Reject(context, StatusCodes.Status403Forbidden, "origin_required");
                return;
            }
        }

        context.Items[TrustedKey] = origin != null;
        context.Items[OriginKey] = origin;

        // 3) Limite de requisições (só para quem passou em Host e Origin).
        if (!AllowRate())
        {
            response.Headers["Retry-After"] = "10";
            await Reject(context, StatusCodes.Status429TooManyRequests, "rate_limited");
            return;
        }

        // 4) CORS e preflight.
        if (origin != null)
        {
            response.Headers["Access-Control-Allow-Origin"] = origin;
            if (request.Headers.ContainsKey("Access-Control-Request-Private-Network"))
            {
                response.Headers["Access-Control-Allow-Private-Network"] = "true";
            }

            if (HttpMethods.IsOptions(request.Method))
            {
                response.Headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS";
                response.Headers["Access-Control-Allow-Headers"] = "Content-Type";
                response.Headers["Access-Control-Max-Age"] = "600";
                response.StatusCode = StatusCodes.Status204NoContent;
                return;
            }
        }

        // 5) POST só com JSON.
        if (HttpMethods.IsPost(request.Method)
            && !(request.ContentType?.StartsWith("application/json", StringComparison.OrdinalIgnoreCase) ?? false))
        {
            await Reject(context, StatusCodes.Status415UnsupportedMediaType, "unsupported_media_type");
            return;
        }

        await _next(context);
    }

    private bool IsAllowed(string origin)
    {
        foreach (var allowed in _options.AllowedOrigins())
        {
            if (string.Equals(allowed, origin, StringComparison.OrdinalIgnoreCase)) return true;
        }
        return false;
    }

    private bool AllowRate()
    {
        lock (_rateLock)
        {
            var now = DateTimeOffset.UtcNow;
            if (now - _windowStart >= RateWindow)
            {
                _windowStart = now;
                _windowCount = 0;
            }
            _windowCount++;
            return _windowCount <= MaxRequestsPerWindow;
        }
    }

    private static async Task Reject(HttpContext context, int status, string code)
    {
        context.Response.StatusCode = status;
        await context.Response.WriteAsJsonAsync(new { error = code });
    }
}

public static class OriginGuardExtensions
{
    /// <summary>
    /// true: chamada de uma origem permitida (dashboard). false: GET /health sem
    /// Origin (diagnóstico), que só deve receber o mínimo.
    /// </summary>
    public static bool IsTrustedOrigin(this HttpContext context) =>
        context.Items.TryGetValue(OriginGuard.TrustedKey, out var value) && value is true;
}