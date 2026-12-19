// lib/core/services/local_print_agent_models.dart
//
// CHANGELOG
// 2026-12-02: localPrintInstallerFileName passou a ser 'SambaTicket-Impressao.exe',
// o nome real do arquivo que o tenant recebe: o instalador fica numa release do
// GitHub (o Firebase Hosting do plano Spark não aceita .exe) e o GitHub não
// aceita acento nem espaço no nome. O caminho no site continua o mesmo e
// redireciona para a release (firebase.json).
// 2026-11-30: Criado. Tipos e constantes compartilhados pelo serviço local de
// impressão (SambaTicket Impressão, programa Windows em 127.0.0.1). Dart puro,
// sem dependência de navegador; usado por local_print_agent_web.dart e
// local_print_agent_stub.dart. Ver local_print_agent.dart (ponto de entrada).
// - Constantes: porta (a mesma de AgentConfig.DefaultPort no serviço), endereço
//   e caminho do instalador hospedado em web/downloads.
// - LocalPrintAgentState: unsupported (fora do navegador), permissionNeeded
//   (o Chrome ainda vai pedir a permissão de rede local; só um clique do
//   usuário pode disparar o pedido), permissionDenied (bloqueada), unreachable
//   (serviço não instalado/ligado, origem não permitida ou rede) e ready
//   (o serviço respondeu).
// - LocalPrintAgentStatus: estado + versão do serviço + estações com
//   impressora configurada (resposta de GET /health).
// - LocalPrintJob / LocalPrintResult: o pedido e a resposta de POST /print.
//   Códigos de erro vindos do serviço: invalid_json, invalid_station,
//   invalid_request, station_not_configured, printer_not_found,
//   printer_unavailable, busy, timeout, print_failed. Códigos do app:
//   agent_unreachable, permission_needed, unsupported.

/// Porta do serviço local (igual a AgentConfig.DefaultPort do SambaTicketPrint).
const int localPrintAgentPort = 47631;

/// Endereço do serviço local.
const String localPrintAgentBaseUrl = 'http://127.0.0.1:$localPrintAgentPort';

/// Caminho (no próprio site) do instalador hospedado em web/downloads.
const String localPrintInstallerPath = '/downloads/SambaTicket-Impressao.exe';

/// Nome do arquivo que o tenant recebe ao baixar o instalador (igual ao nome do
/// arquivo na release do GitHub, que não aceita acento nem espaço).
const String localPrintInstallerFileName = 'SambaTicket-Impressao.exe';

enum LocalPrintAgentState {
  unsupported,
  permissionNeeded,
  permissionDenied,
  unreachable,
  ready,
}

/// Estação com impressora configurada no serviço (item de /health).
final class LocalPrintStationStatus {
  const LocalPrintStationStatus({
    required this.station,
    required this.printer,
    required this.available,
    required this.state,
  });

  /// 'kitchen' ou 'bar'.
  final String station;

  /// Nome real da impressora no Windows.
  final String printer;

  /// false quando a impressora está offline, pausada, removida, etc.
  final bool available;

  /// ready, busy, paper_out, paper_jam, door_open, offline, paused, error,
  /// unavailable, no_response ou removed.
  final String state;
}

/// Resultado de verificar o serviço local.
final class LocalPrintAgentStatus {
  const LocalPrintAgentStatus({
    required this.state,
    this.version,
    this.stations = const [],
    this.permission,
    this.error,
  });

  final LocalPrintAgentState state;

  /// Versão do SambaTicketPrint.exe (só com state ready).
  final String? version;

  /// Estações com impressora configurada (só com state ready).
  final List<LocalPrintStationStatus> stations;

  /// Estado da permissão loopback-network do Chrome (granted, prompt, denied)
  /// ou null se o navegador não informa.
  final String? permission;

  /// Texto técnico do erro, para o tenant mostrar ao suporte.
  final String? error;

  bool get isReady => state == LocalPrintAgentState.ready;

  /// O serviço respondeu e tem pelo menos uma impressora configurada.
  bool get hasPrinters => isReady && stations.isNotEmpty;

  /// Estado da [station] ('kitchen' ou 'bar') ou null se não configurada.
  LocalPrintStationStatus? stationStatus(String station) {
    for (final item in stations) {
      if (item.station == station) return item;
    }
    return null;
  }
}

/// Uma comanda a imprimir (corpo de POST /print).
final class LocalPrintJob {
  const LocalPrintJob({
    required this.jobId,
    required this.station,
    required this.paperMm,
    required this.columns,
    required this.lines,
  });

  /// Único por comanda E por estação (o serviço ignora repetição em 2 min).
  final String jobId;

  /// 'kitchen', 'bar' ou 'combined'.
  final String station;

  /// 58 ou 80.
  final int paperMm;

  /// 32 (58 mm) ou 48 (80 mm).
  final int columns;

  /// Linhas do estilo texto (kitchen_ticket.dart).
  final List<String> lines;

  Map<String, Object?> toJson() => {
        'jobId': jobId,
        'station': station,
        'paperMm': paperMm,
        'columns': columns,
        'lines': lines,
      };
}

/// Resposta de uma impressão pelo serviço local.
final class LocalPrintResult {
  const LocalPrintResult.ok({this.duplicate = false})
      : ok = true,
        error = null,
        message = null;

  const LocalPrintResult.failure({
    required String this.error,
    required String this.message,
  })  : ok = false,
        duplicate = false;

  final bool ok;

  /// true quando o serviço já tinha impresso esse jobId (não imprimiu de novo).
  final bool duplicate;

  /// Código do erro (ver o cabeçalho deste arquivo).
  final String? error;

  /// Texto do erro para mostrar ao usuário.
  final String? message;
}