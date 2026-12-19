// lib/core/services/local_print_agent_stub.dart
//
// CHANGELOG
// 2026-11-30: Criado. Implementação vazia para plataformas sem navegador
// (Android/iOS/desktop nativos): o serviço local de impressão do Windows só é
// acessível pela versão web do app. Ver local_print_agent.dart.

import 'local_print_agent_models.dart';

const bool localPrintAgentSupported = false;

Future<LocalPrintAgentStatus> checkLocalPrintAgent({
  bool userInitiated = false,
}) async =>
    const LocalPrintAgentStatus(state: LocalPrintAgentState.unsupported);

Future<LocalPrintResult> printViaLocalAgent(LocalPrintJob job) async =>
    const LocalPrintResult.failure(
      error: 'unsupported',
      message: 'O serviço local de impressão só existe na versão web.',
    );

void downloadLocalPrintInstaller() {}