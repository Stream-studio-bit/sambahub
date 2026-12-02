// printer-agent/SambaTicketPrint/AgentLog.cs
//
// CHANGELOG
// 2026-11-30: Criado. Log do serviço em %LOCALAPPDATA%\SambaTicket\agent.log,
// para diagnosticar problemas no computador do tenant (o programa não tem
// console).
// - Uma linha por evento: "2026-11-30 14:03:22 INFO  texto". Níveis: INFO,
//   WARN, ERROR.
// - Rotação: ao passar de 512 KB o arquivo vira agent.log.1 (substitui o
//   anterior), então o log nunca passa de ~1 MB.
// - Nunca lança exceção: se não conseguir gravar (disco cheio, arquivo em uso),
//   segue em silêncio, porque o log não pode derrubar a impressão.
// - Quebras de linha e caracteres de controle viram espaço e cada mensagem é
//   cortada em 500 caracteres, para um valor vindo da rede (origem, jobId)
//   não conseguir forjar linhas no log.
// - O conteúdo das comandas (pedido, cliente) nunca deve ser registrado: só
//   eventos (impressão ok/falha, jobId, estação, impressora, origem recusada).

using System.Text;

namespace SambaTicketPrint;

public static class AgentLog
{
    private const long MaxBytes = 512 * 1024;
    private const int MaxMessageLength = 500;

    private static readonly object Sync = new();

    public static void Info(string message) => Write("INFO", message);

    public static void Warn(string message) => Write("WARN", message);

    public static void Error(string message, Exception? error = null) =>
        Write("ERROR", error == null
            ? message
            : $"{message} ({error.GetType().Name}: {error.Message})");

    private static void Write(string level, string message)
    {
        try
        {
            lock (Sync)
            {
                Directory.CreateDirectory(AgentPaths.DataDir);
                Rotate();
                var line = $"{DateTime.Now:yyyy-MM-dd HH:mm:ss} {level,-5} {Clean(message)}{Environment.NewLine}";
                File.AppendAllText(AgentPaths.LogFile, line, new UTF8Encoding(false));
            }
        }
        catch (Exception)
        {
            // O log nunca pode derrubar o serviço.
        }
    }

    private static void Rotate()
    {
        var file = new FileInfo(AgentPaths.LogFile);
        if (!file.Exists || file.Length < MaxBytes) return;
        File.Move(AgentPaths.LogFile, AgentPaths.LogFile + ".1", overwrite: true);
    }

    private static string Clean(string? value)
    {
        if (string.IsNullOrEmpty(value)) return string.Empty;
        var builder = new StringBuilder(Math.Min(value.Length, MaxMessageLength));
        foreach (var ch in value)
        {
            if (builder.Length >= MaxMessageLength) break;
            builder.Append(char.IsControl(ch) ? ' ' : ch);
        }
        return builder.ToString();
    }
}