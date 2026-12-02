// printer-agent/SambaTicketPrint/PrinterCatalog.cs
//
// CHANGELOG
// 2026-11-30: Criado. Catálogo das impressoras instaladas no Windows.
// - ListAsync(): todas as impressoras visíveis para o usuário atual, com o
//   NOME REAL do Windows (é por ele que a impressora é escolhida), a
//   impressora padrão marcada, o driver, a porta e o estado.
// - FindAsync(nome): a impressora com esse nome (sem diferenciar maiúsculas),
//   ou null quando ela foi removida/renomeada.
// - Nomes vêm de System.Drawing.Printing.PrinterSettings.InstalledPrinters; o
//   estado vem do spooler (winspool.drv: OpenPrinter + GetPrinter nível 2,
//   campos Status e Attributes), sem pacote extra.
// - Estado (campo `State`): ready, busy, paper_out, paper_jam, door_open,
//   offline, paused, error, unavailable, no_response.
// - Available = false para: offline, paused, error, unavailable e
//   no_response. Falta de papel, atolamento e porta aberta continuam
//   "disponíveis" (o trabalho fica na fila do spooler até resolver), mas o
//   estado é informado para a tela avisar.
// - Cada consulta tem limite de 4 segundos: impressora de rede fora do ar
//   não trava a API (vira no_response).
// - Limite conhecido: o Windows nem sempre marca como offline uma impressora
//   USB desligada. Nesse caso a falha só aparece na hora de imprimir
//   (TicketPrinter trata o erro do spooler).

using System.Drawing.Printing;
using System.Runtime.InteropServices;

namespace SambaTicketPrint;

/// <summary>Uma impressora instalada no Windows e o estado dela.</summary>
public sealed record PrinterInfo(
    string Name,
    string? Driver,
    string? Port,
    bool IsDefault,
    bool Available,
    string State,
    int StatusCode);

public static class PrinterCatalog
{
    private static readonly TimeSpan QueryTimeout = TimeSpan.FromSeconds(4);

    // PRINTER_STATUS_* (winspool.h)
    private const int StatusPaused = 0x00000001;
    private const int StatusError = 0x00000002;
    private const int StatusPendingDeletion = 0x00000004;
    private const int StatusPaperJam = 0x00000008;
    private const int StatusPaperOut = 0x00000010;
    private const int StatusPaperProblem = 0x00000040;
    private const int StatusOffline = 0x00000080;
    private const int StatusBusy = 0x00000200;
    private const int StatusPrinting = 0x00000400;
    private const int StatusNotAvailable = 0x00001000;
    private const int StatusNoToner = 0x00040000;
    private const int StatusDoorOpen = 0x00400000;
    private const int StatusServerUnknown = 0x00800000;

    // PRINTER_ATTRIBUTE_WORK_OFFLINE (winspool.h)
    private const int AttributeWorkOffline = 0x00000400;

    /// <summary>Todas as impressoras instaladas, em ordem alfabética.</summary>
    public static async Task<IReadOnlyList<PrinterInfo>> ListAsync()
    {
        var names = InstalledNames();
        var defaultName = DefaultName();
        var tasks = names.Select(name => QueryAsync(
            name,
            string.Equals(name, defaultName, StringComparison.OrdinalIgnoreCase)));
        var result = await Task.WhenAll(tasks);
        return result.OrderBy(printer => printer.Name, StringComparer.OrdinalIgnoreCase).ToList();
    }

    /// <summary>A impressora com esse nome, ou null se não está instalada.</summary>
    public static async Task<PrinterInfo?> FindAsync(string name)
    {
        var match = InstalledNames().FirstOrDefault(
            installed => string.Equals(installed, name, StringComparison.OrdinalIgnoreCase));
        if (match == null) return null;
        var isDefault = string.Equals(match, DefaultName(), StringComparison.OrdinalIgnoreCase);
        return await QueryAsync(match, isDefault);
    }

    /// <summary>Nomes reais das impressoras instaladas (lista vazia se a leitura falhar).</summary>
    public static IReadOnlyList<string> InstalledNames()
    {
        try
        {
            return PrinterSettings.InstalledPrinters.Cast<string>().ToList();
        }
        catch (Exception)
        {
            return Array.Empty<string>();
        }
    }

    private static string? DefaultName()
    {
        try
        {
            var settings = new PrinterSettings();
            return settings.IsDefaultPrinter ? settings.PrinterName : null;
        }
        catch (Exception)
        {
            return null;
        }
    }

    private static async Task<PrinterInfo> QueryAsync(string name, bool isDefault)
    {
        try
        {
            return await Task.Run(() => Query(name, isDefault)).WaitAsync(QueryTimeout);
        }
        catch (TimeoutException)
        {
            return new PrinterInfo(name, null, null, isDefault, false, "no_response", 0);
        }
    }

    private static PrinterInfo Query(string name, bool isDefault)
    {
        var handle = IntPtr.Zero;
        var buffer = IntPtr.Zero;
        try
        {
            if (!OpenPrinter(name, out handle, IntPtr.Zero))
            {
                return new PrinterInfo(name, null, null, isDefault, false, "unavailable", 0);
            }

            // Primeira chamada só informa o tamanho do buffer (falha de propósito).
            GetPrinter(handle, 2, IntPtr.Zero, 0, out var needed);
            if (needed <= 0)
            {
                return new PrinterInfo(name, null, null, isDefault, false, "unavailable", 0);
            }

            buffer = Marshal.AllocHGlobal(needed);
            if (!GetPrinter(handle, 2, buffer, needed, out _))
            {
                return new PrinterInfo(name, null, null, isDefault, false, "unavailable", 0);
            }

            var info = Marshal.PtrToStructure<PrinterInfo2>(buffer);
            var (state, available) = Classify(info.Status, info.Attributes);
            return new PrinterInfo(
                name,
                Marshal.PtrToStringUni(info.DriverName),
                Marshal.PtrToStringUni(info.PortName),
                isDefault,
                available,
                state,
                info.Status);
        }
        catch (Exception)
        {
            return new PrinterInfo(name, null, null, isDefault, false, "unavailable", 0);
        }
        finally
        {
            if (buffer != IntPtr.Zero) Marshal.FreeHGlobal(buffer);
            if (handle != IntPtr.Zero) ClosePrinter(handle);
        }
    }

    /// <summary>Traduz Status/Attributes do spooler em estado e disponibilidade.</summary>
    private static (string State, bool Available) Classify(int status, int attributes)
    {
        if ((status & (StatusPendingDeletion | StatusNotAvailable | StatusServerUnknown)) != 0)
            return ("unavailable", false);
        if ((attributes & AttributeWorkOffline) != 0 || (status & StatusOffline) != 0)
            return ("offline", false);
        if ((status & StatusPaused) != 0) return ("paused", false);
        if ((status & StatusError) != 0) return ("error", false);
        if ((status & (StatusPaperOut | StatusPaperProblem | StatusNoToner)) != 0)
            return ("paper_out", true);
        if ((status & StatusPaperJam) != 0) return ("paper_jam", true);
        if ((status & StatusDoorOpen) != 0) return ("door_open", true);
        if ((status & (StatusBusy | StatusPrinting)) != 0) return ("busy", true);
        return ("ready", true);
    }

    // PRINTER_INFO_2W (winspool.h). Os campos de texto são ponteiros (IntPtr) e
    // são lidos com Marshal.PtrToStringUni; os DWORD vêm depois dos 13
    // ponteiros, nesta ordem.
    [StructLayout(LayoutKind.Sequential)]
    private struct PrinterInfo2
    {
        public IntPtr ServerName;
        public IntPtr PrinterName;
        public IntPtr ShareName;
        public IntPtr PortName;
        public IntPtr DriverName;
        public IntPtr Comment;
        public IntPtr Location;
        public IntPtr DevMode;
        public IntPtr SepFile;
        public IntPtr PrintProcessor;
        public IntPtr Datatype;
        public IntPtr Parameters;
        public IntPtr SecurityDescriptor;
        public int Attributes;
        public int Priority;
        public int DefaultPriority;
        public int StartTime;
        public int UntilTime;
        public int Status;
        public int Jobs;
        public int AveragePagesPerMinute;
    }

    [DllImport("winspool.drv", EntryPoint = "OpenPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool OpenPrinter(string printerName, out IntPtr printerHandle, IntPtr defaults);

    [DllImport("winspool.drv", EntryPoint = "GetPrinterW", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool GetPrinter(IntPtr printerHandle, int level, IntPtr printer, int bufferSize, out int bytesNeeded);

    [DllImport("winspool.drv", SetLastError = true)]
    private static extern bool ClosePrinter(IntPtr printerHandle);
}