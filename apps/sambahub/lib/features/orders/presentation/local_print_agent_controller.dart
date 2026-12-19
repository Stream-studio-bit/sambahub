// lib/features/orders/presentation/local_print_agent_controller.dart
//
// CHANGELOG
// 2026-11-30: Criado. Estado do serviço local de impressão (SambaTicket
// Impressão) neste computador, para o dashboard.
// - localPrintAgentStatusProvider: último LocalPrintAgentStatus conhecido
//   (null enquanto a primeira verificação não termina). Verifica sozinho ao ser
//   lido e a cada 30 segundos. Sem a permissão do Chrome, a verificação
//   silenciosa não toca na rede (permissionNeeded); só refresh(userInitiated:
//   true), chamado por um clique, pode fazer o Chrome pedir a permissão.
// - Quem imprime (dashboard_page.dart) lê este estado e o repassa a
//   printKitchenTicket(agent: ...).
// - Primeira conexão com impressoras configuradas: liga neste aparelho as
//   estações que o serviço tem (kitchen, bar), desliga as que ele não tem e
//   liga a comanda automática. Só acontece UMA vez por navegador/perfil
//   (shared_preferences, chave local_print_agent_synced), para o tenant não
//   configurar nada à mão e para ajustes feitos depois não serem desfeitos. Se
//   as preferências de impressão ainda não carregaram, tenta de novo na
//   próxima verificação.
// - Fora da web (localPrintAgentSupported falso) o estado fica fixo em
//   unsupported e nenhuma verificação é feita.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/local_print_agent.dart';
import 'kitchen_print_settings.dart';

const String _syncedKey = 'local_print_agent_synced';
const Duration _pollEvery = Duration(seconds: 30);

const LocalPrintAgentStatus _unsupported =
    LocalPrintAgentStatus(state: LocalPrintAgentState.unsupported);

final localPrintAgentStatusProvider =
    NotifierProvider<LocalPrintAgentController, LocalPrintAgentStatus?>(
  LocalPrintAgentController.new,
);

class LocalPrintAgentController extends Notifier<LocalPrintAgentStatus?> {
  Timer? _timer;
  bool _checking = false;

  @override
  LocalPrintAgentStatus? build() {
    if (!localPrintAgentSupported) return _unsupported;

    ref.onDispose(() => _timer?.cancel());
    _timer = Timer.periodic(_pollEvery, (_) => unawaited(refresh()));
    unawaited(refresh());
    return null;
  }

  /// Verifica o serviço agora. [userInitiated] só deve ser true quando a chamada
  /// vem de um clique do usuário (é o que permite o Chrome pedir a permissão).
  Future<LocalPrintAgentStatus> refresh({bool userInitiated = false}) async {
    if (!localPrintAgentSupported) return _unsupported;
    if (_checking && !userInitiated) return state ?? _unsupported;

    _checking = true;
    try {
      final status = await checkLocalPrintAgent(userInitiated: userInitiated);
      state = status;
      if (status.hasPrinters) await _syncSettings(status);
      return status;
    } finally {
      _checking = false;
    }
  }

  /// Primeira conexão: ajusta estações e comanda automática deste aparelho
  /// conforme as impressoras configuradas no serviço.
  Future<void> _syncSettings(LocalPrintAgentStatus status) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_syncedKey) == true) return;

    final settings = ref.read(kitchenPrintSettingsProvider);
    if (!settings.loaded) return;

    final notifier = ref.read(kitchenPrintSettingsProvider.notifier);
    for (final station in KitchenPrintStation.values) {
      final configured = status.stationStatus(station.databaseValue) != null;
      await notifier.setStationEnabled(station, configured);
    }
    await notifier.setAutoPrint(true);
    await prefs.setBool(_syncedKey, true);
  }
}