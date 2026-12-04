// printer-agent/SambaTicketPrint/RawPrinter.cs
//
// CHANGELOG
// 2026-12-03 (2): O avanço antes do corte passou de 5 para 6 linhas (full,
// partial e esc-m). É o mesmo método padrão da biblioteca python-escpos (avança
// 6 linhas e envia GS V 0 ou GS V 1; confirmado na documentação do projeto) e
// garante que a última linha impressa passe da lâmina antes do corte.
// 2026-12-03: Criado. Impressão em modo BRUTO (ESC/POS) direto na fila do
// Windows, sem passar pelo desenho do driver.
// - Motivo (evidência do teste em produção, impressora V320L, 80 mm, ESC/POS):
//   pelo caminho do driver (GDI) os espaços sumiram de todas as linhas
//   ("QUIOSQUEBOMTEMPERO", "Cliente:ViniciusBernardoPedido:#...") e a
//   guilhotina não cortou. O driver instalado ignora a posição de cada
//   caractere e não tem comando de corte. Em modo bruto a própria impressora
//   imprime as colunas com a fonte dela e recebe o comando de corte.
// - Conteúdo enviado: ESC @ (inicializa), as linhas em ASCII (sem acentos: não
//   depende de tabela de caracteres da impressora) cada uma com LF, e o corte.
//   Fonte A padrão: 48 colunas em 80 mm e 32 em 58 mm, as mesmas colunas que o
//   app já usa.
// - Corte (CutModes), configurável porque varia entre modelos:
//     full          GS V 0     corte total  (padrão; avança 6 linhas antes)
//     partial       GS V 1     corte parcial (avança 6 linhas antes)
//     full-feed     GS V 65 0  avança até a guilhotina e corta total
//     partial-feed  GS V 66 0  avança até a guilhotina e corta parcial
//     esc-m         ESC m      corte parcial de modelos antigos
//     none          só avança 3 linhas, sem cortar
// - Envio: winspool com datatype RAW (OpenPrinter, StartDocPrinter, WritePrinter,
//   EndDocPrinter). O Windows aceita o trabalho no spooler; papel acabado ou
//   impressora desligada depois disso não são detectáveis aqui.
// - Erros devolvidos: printer_not_found (nome inválido no Windows) e
//   print_failed (com o código e o texto do erro do Windows).
// - A tabela de caracteres NÃO é trocada de propósito: acentos viram a letra
//   sem acento. Se o tenant quiser acentuação, uma versão futura envia ESC t
//   com a tabela do modelo.

using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

namespace SambaTicketPrint;

/// <summary>Comandos de corte aceitos (valor de "cutMode" no config.json).</summary>
public static class CutModes
{
    public const string Full = "full";
    public const string Partial = "partial";
    public const string FullFeed = "full-feed";
    public const string PartialFeed = "partial-feed";
    public const string EscM = "esc-m";
    public const string None = "none";

    /// <summary>Modo normalizado, ou null se não for um dos aceitos.</summary>
    public static string? Parse(string? value) =>
        value?.Trim().ToLowerInvariant() switch
        {
            Full => Full,
            Partial => Partial,
            FullFeed => FullFeed,
            PartialFeed => PartialFeed,
            EscM => EscM,
            None => None,
            _ => null,
        };
}

public static class RawPrinter
{
    private const int ErrorInvalidPrinterName = 1801;

    // Letras acentuadas -> letra simples.
    private const string AccentedLetters =
        "ÀÁÂÃÄÅàáâãäåÇçÈÉÊËèéêëÌÍÎÏìíîïÑñÒÓÔÕÖòóôõöÙÚÛÜùúûüÝýÿ";

    private const string PlainLetters =
        "AAAAAAaaaaaaCcEEEEeeeeIIIIiiiiNnOOOOOoooooUUUUuuuuYyy";

    /// <summary>Monta o ESC/POS da comanda e envia à impressora em modo bruto.</summary>
    public static PrintResult Print(
        string printerName,
        IReadOnlyList<string> lines,
        string cutMode,
        string documentName)
    {
        var data = BuildEscPos(lines, cutMode);
        return Send(printerName, data, documentName);
    }

    /// <summary>Bytes ESC/POS da comanda (público para teste).</summary>
    public static byte[] BuildEscPos(IReadOnlyList<string> lines, string cutMode)
    {
        var bytes = new List<byte>(lines.Count * 50 + 32);

        // ESC @ : inicializa a impressora (apaga formatação de um trabalho anterior).
        bytes.AddRange(new byte[] { 0x1B, 0x40 });

        foreach (var line in lines)
        {
            bytes.AddRange(Encoding.ASCII.GetBytes(ToAscii(line)));
            bytes.Add(0x0A);
        }

        AppendCut(bytes, cutMode);
        return bytes.ToArray();
    }

    // -----------------------------------------------------------------------
    // Corte
    // -----------------------------------------------------------------------

    private static void AppendCut(List<byte> bytes, string cutMode)
    {
        switch (cutMode)
        {
            case CutModes.None:
                Feed(bytes, 3);
                break;
            case CutModes.Partial:
                Feed(bytes, 6);
                bytes.AddRange(new byte[] { 0x1D, 0x56, 0x01 });
                break;
            case CutModes.FullFeed:
                bytes.AddRange(new byte[] { 0x1D, 0x56, 0x41, 0x00 });
                break;
            case CutModes.PartialFeed:
                bytes.AddRange(new byte[] { 0x1D, 0x56, 0x42, 0x00 });
                break;
            case CutModes.EscM:
                Feed(bytes, 6);
                bytes.AddRange(new byte[] { 0x1B, 0x6D });
                break;
            default: // full
                Feed(bytes, 6);
                bytes.AddRange(new byte[] { 0x1D, 0x56, 0x00 });
                break;
        }
    }

    /// <summary>ESC d n : imprime o que está no buffer e avança n linhas.</summary>
    private static void Feed(List<byte> bytes, byte lines)
    {
        bytes.AddRange(new byte[] { 0x1B, 0x64, lines });
    }

    // -----------------------------------------------------------------------
    // Texto
    // -----------------------------------------------------------------------

    /// <summary>
    /// Troca letras acentuadas pela letra simples e símbolos comuns por ASCII;
    /// o que sobrar fora de ASCII vira '?'. Sem string.Normalize, que depende
    /// da globalização (o programa roda em modo invariável).
    /// </summary>
    private static string ToAscii(string value)
    {
        var builder = new StringBuilder(value.Length);
        foreach (var ch in value)
        {
            if (ch < 0x80)
            {
                builder.Append(ch);
                continue;
            }

            var index = AccentedLetters.IndexOf(ch);
            if (index >= 0)
            {
                builder.Append(PlainLetters[index]);
                continue;
            }

            switch (ch)
            {
                case 'º': builder.Append('o'); break;
                case 'ª': builder.Append('a'); break;
                case '–':
                case '—': builder.Append('-'); break;
                case '‘':
                case '’': builder.Append('\''); break;
                case '“':
                case '”': builder.Append('"'); break;
                case '…': builder.Append("..."); break;
                case '×': builder.Append('x'); break;
                case '\u00A0': builder.Append(' '); break;
                default: builder.Append('?'); break;
            }
        }
        return builder.ToString();
    }

    // -----------------------------------------------------------------------
    // Envio ao spooler (winspool, datatype RAW)
    // -----------------------------------------------------------------------

    private static PrintResult Send(string printerName, byte[] data, string documentName)
    {
        var handle = IntPtr.Zero;
        var documentStarted = false;
        var pageStarted = false;

        try
        {
            if (!OpenPrinter(printerName, out handle, IntPtr.Zero))
            {
                return Win32Failure(Marshal.GetLastWin32Error());
            }

            var info = new DocInfo1
            {
                DocName = documentName,
                OutputFile = null,
                DataType = "RAW",
            };

            if (StartDocPrinter(handle, 1, ref info) == 0)
            {
                return Win32Failure(Marshal.GetLastWin32Error());
            }
            documentStarted = true;

            if (!StartPagePrinter(handle))
            {
                return Win32Failure(Marshal.GetLastWin32Error());
            }
            pageStarted = true;

            if (!WritePrinter(handle, data, data.Length, out var written))
            {
                return Win32Failure(Marshal.GetLastWin32Error());
            }
            if (written != data.Length)
            {
                return new PrintResult(
                    false,
                    "print_failed",
                    $"O Windows aceitou só {written} de {data.Length} bytes.");
            }

            return new PrintResult(true);
        }
        catch (Exception error)
        {
            return new PrintResult(false, "print_failed", $"{error.GetType().Name}: {error.Message}");
        }
        finally
        {
            if (pageStarted) EndPagePrinter(handle);
            if (documentStarted) EndDocPrinter(handle);
            if (handle != IntPtr.Zero) ClosePrinter(handle);
        }
    }

    private static PrintResult Win32Failure(int code)
    {
        var text = new Win32Exception(code).Message;
        return code == ErrorInvalidPrinterName
            ? new PrintResult(false, "printer_not_found", "Impressora não encontrada no Windows.")
            : new PrintResult(false, "print_failed", $"Erro {code} do Windows: {text}");
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct DocInfo1
    {
        [MarshalAs(UnmanagedType.LPWStr)]
        public string DocName;

        [MarshalAs(UnmanagedType.LPWStr)]
        public string? OutputFile;

        [MarshalAs(UnmanagedType.LPWStr)]
        public string DataType;
    }

    [DllImport("winspool.drv", EntryPoint = "OpenPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool OpenPrinter(string printerName, out IntPtr printerHandle, IntPtr defaults);

    [DllImport("winspool.drv", EntryPoint = "StartDocPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern int StartDocPrinter(IntPtr printerHandle, int level, ref DocInfo1 documentInfo);

    [DllImport("winspool.drv", SetLastError = true)]
    private static extern bool StartPagePrinter(IntPtr printerHandle);

    [DllImport("winspool.drv", SetLastError = true)]
    private static extern bool WritePrinter(IntPtr printerHandle, [In] byte[] buffer, int count, out int written);

    [DllImport("winspool.drv", SetLastError = true)]
    private static extern bool EndPagePrinter(IntPtr printerHandle);

    [DllImport("winspool.drv", SetLastError = true)]
    private static extern bool EndDocPrinter(IntPtr printerHandle);

    [DllImport("winspool.drv", SetLastError = true)]
    private static extern bool ClosePrinter(IntPtr printerHandle);
}