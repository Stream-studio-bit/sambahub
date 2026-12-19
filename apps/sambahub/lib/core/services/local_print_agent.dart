// lib/core/services/local_print_agent.dart
//
// CHANGELOG
// 2026-11-30: Criado. Ponto de entrada do serviço local de impressão do
// SambaTicket (programa Windows "SambaTicket Impressão", em 127.0.0.1).
// Escolhe, em tempo de compilação, a implementação do navegador
// (local_print_agent_web.dart, com dart:js_interop) ou a vazia das demais
// plataformas (local_print_agent_stub.dart), como kitchen_print_service.dart.
// Quem usa só importa este arquivo:
// - localPrintAgentSupported: true na web.
// - checkLocalPrintAgent({userInitiated}): consulta GET /health. Sem a
//   permissão loopback-network do Chrome, só consulta quando userInitiated é
//   true (clique do usuário); senão devolve permissionNeeded sem chamar a rede.
// - printViaLocalAgent(job): POST /print. Nunca lança; devolve ok ou o erro.
// - downloadLocalPrintInstaller(): baixa o instalador.
// - Tipos e constantes: local_print_agent_models.dart.

export 'local_print_agent_models.dart';
export 'local_print_agent_stub.dart'
    if (dart.library.js_interop) 'local_print_agent_web.dart';