// lib/core/services/kitchen_print_dispatch.dart
//
// CHANGELOG
// 2026-12-07: KitchenPrintReport.stationLabel reconhece o Caixa (cashier).
// 2026-11-30: Criado. Função única de impressão da comanda: tenta o serviço
// local de impressão do Windows (SambaTicket Impressão) e, se não der, usa o
// window.print() do navegador (printKitchenDocument), como sempre foi.
// - printKitchenTicket(): recebe o HTML (fallback) e as linhas do estilo texto
//   (serviço local). Usa o serviço local só quando: o app roda na web, há
//   linhas (estilo texto), o último status do serviço está ready e a impressora
//   da estação está disponível. Se o serviço recusar ou falhar, imprime o HTML
//   pelo navegador NA MESMA chamada: a reserva (claim) da comanda no servidor já
//   foi consumida e uma falha não pode perder a impressão.
// - Devolve true quando a comanda foi enviada (pelo serviço ou pelo navegador),
//   o mesmo contrato de printKitchenDocument; nunca lança.
// - Estilo gráfico (sem linhas): vai direto para o navegador.
// - O serviço ignora o mesmo jobId por 2 minutos: kitchenPrintJobId() gera um
//   id estável por comanda e estação (repetição segura) e, com unique, um id
//   novo (reimpressão e teste, que precisam sair de novo).
// - kitchenPrintReport: o último resultado (para a tela mostrar "enviada pelo
//   serviço local" ou o erro e o código, que o tenant pode fotografar). Só
//   guarda estação, código e mensagem do erro; nunca o conteúdo da comanda.

import 'package:flutter/foundation.dart';

import 'kitchen_print_service.dart';
import 'local_print_agent.dart';

/// Resultado da última impressão tentada neste aparelho.
final class KitchenPrintReport {
  const KitchenPrintReport({
    required this.at,
    required this.station,
    required this.ok,
    required this.viaAgent,
    this.fallbackUsed = false,
    this.errorCode,
    this.message,
  });

  final DateTime at;

  /// 'kitchen', 'bar' ou 'combined'.
  final String station;

  /// A comanda foi enviada (pelo serviço local ou pelo navegador).
  final bool ok;

  /// Foi enviada pelo serviço local.
  final bool viaAgent;

  /// O serviço local falhou e o navegador foi usado no lugar.
  final bool fallbackUsed;

  /// Código do erro do serviço local (ex.: printer_unavailable), se houve.
  final String? errorCode;

  /// Texto do erro, se houve.
  final String? message;

  String get stationLabel => switch (station) {
        'bar' => 'Copa',
        'cashier' => 'Caixa',
        'combined' => 'Cozinha + Copa',
        _ => 'Cozinha',
      };

  /// Frase curta para a tela.
  String get summary {
    if (ok && viaAgent) {
      return '$stationLabel: comanda enviada pelo serviço local.';
    }
    if (ok && fallbackUsed) {
      return '$stationLabel: o serviço local falhou '
          '(${errorCode ?? 'erro'}: ${message ?? 'sem detalhe'}). '
          'A comanda foi enviada pelo navegador (impressora padrão do Windows).';
    }
    if (ok) return '$stationLabel: comanda enviada pelo navegador.';
    if (fallbackUsed) {
      return '$stationLabel: falha ao imprimir. Serviço local: '
          '${errorCode ?? 'erro'}: ${message ?? 'sem detalhe'}. '
          'O navegador também não enviou a impressão.';
    }
    return '$stationLabel: falha ao imprimir. '
        '${message ?? 'O navegador não enviou a impressão.'}';
  }
}

/// Último resultado de impressão deste aparelho (null antes da primeira).
final ValueNotifier<KitchenPrintReport?> kitchenPrintReport =
    ValueNotifier<KitchenPrintReport?>(null);

/// Id do trabalho de impressão: estável por comanda e estação (o serviço ignora
/// a repetição em 2 minutos). Com [unique] ganha um sufixo novo, para
/// reimpressão e teste saírem de novo.
String kitchenPrintJobId({
  required String orderId,
  required String station,
  bool unique = false,
}) {
  final base = '$orderId-$station';
  return unique ? '$base-${DateTime.now().millisecondsSinceEpoch}' : base;
}

/// true quando a impressora da [station] ('kitchen', 'bar' ou 'combined') está
/// disponível no serviço local, segundo o último [agent] conhecido. A estação
/// combined usa a impressora da cozinha e, na falta dela, a da copa.
bool _agentCanPrint(LocalPrintAgentStatus? agent, String station) {
  if (agent == null || !agent.isReady) return false;
  final target = station == 'combined'
      ? (agent.stationStatus('kitchen') ?? agent.stationStatus('bar'))
      : agent.stationStatus(station);
  return target != null && target.available;
}

/// Imprime a comanda: serviço local do Windows quando possível, senão o
/// navegador. [html] é o documento do fallback; [lines] são as linhas do estilo
/// texto (null no estilo gráfico). Devolve true se a comanda foi enviada.
Future<bool> printKitchenTicket({
  required String html,
  required List<String>? lines,
  required String station,
  required String jobId,
  required int paperMm,
  required int columns,
  LocalPrintAgentStatus? agent,
}) async {
  try {
    final textLines = lines;
    if (localPrintAgentSupported &&
        textLines != null &&
        textLines.isNotEmpty &&
        _agentCanPrint(agent, station)) {
      final result = await printViaLocalAgent(LocalPrintJob(
        jobId: jobId,
        station: station,
        paperMm: paperMm,
        columns: columns,
        lines: textLines,
      ));
      if (result.ok) {
        kitchenPrintReport.value = KitchenPrintReport(
          at: DateTime.now(),
          station: station,
          ok: true,
          viaAgent: true,
        );
        return true;
      }

      // O serviço falhou: o navegador imprime agora (a reserva já foi usada).
      final sent = await printKitchenDocument(html);
      kitchenPrintReport.value = KitchenPrintReport(
        at: DateTime.now(),
        station: station,
        ok: sent,
        viaAgent: false,
        fallbackUsed: true,
        errorCode: result.error,
        message: result.message,
      );
      return sent;
    }

    final sent = await printKitchenDocument(html);
    kitchenPrintReport.value = KitchenPrintReport(
      at: DateTime.now(),
      station: station,
      ok: sent,
      viaAgent: false,
      message: sent ? null : 'O navegador não enviou a impressão.',
    );
    return sent;
  } catch (error) {
    kitchenPrintReport.value = KitchenPrintReport(
      at: DateTime.now(),
      station: station,
      ok: false,
      viaAgent: false,
      message: 'Erro inesperado (${error.runtimeType}).',
    );
    return false;
  }
}