// lib/features/dashboard/presentation/local_print_agent_prompt.dart
//
// CHANGELOG
// 2026-12-07 (2): Cartão com o serviço conectado ganha "Reinstalar / trocar
//   impressoras": baixa o instalador de novo (para atualizar o serviço ou
//   escolher outras impressoras) sem o tenant depender de link enviado pelo
//   suporte.
// 2026-12-07: _stationLabel reconhece o Caixa (cashier).
// 2026-12-02: O texto "O instalador foi baixado. Abra o arquivo ..." passou a
// usar localPrintInstallerFileName (SambaTicket-Impressao.exe, o nome real do
// arquivo baixado) em vez de um nome escrito à mão ("SambaTicket
// Impressão.exe"), que não batia com o arquivo na pasta Downloads.
// 2026-11-30: Criado. Telas do serviço local de impressão (SambaTicket
// Impressão) no dashboard.
// - LocalPrintAgentGate: widget invisível. Quando o dashboard abre (ou seja,
//   depois do login) num navegador Windows e o serviço NÃO está pronto com
//   impressoras, mostra UMA vez o aviso "Configurar Impressora" (botão
//   "Configurar Impressão"). Não aparece se o serviço já está configurado, fora
//   do Windows ou se o usuário marcou "Não mostrar mais neste computador"
//   (shared_preferences, chave local_print_agent_hide_prompt). "Agora não" vale
//   até recarregar a página.
// - O aviso baixa o instalador (o navegador não consegue executar um .exe: o
//   usuário abre o arquivo baixado com duplo clique), explica os passos e traz
//   "Já instalei — conectar", o clique que deixa o Chrome pedir a permissão de
//   rede local. Mostra um DIAGNÓSTICO em texto (estado, permissão, versão, erro)
//   para o tenant tirar print e enviar ao suporte.
// - LocalPrintAgentStatusCard: cartão fixo na área de impressão: estado da
//   conexão, impressora e situação de cada estação, botões "Configurar
//   Impressão" e "Conectar", e o resultado da última impressão
//   (kitchenPrintReport), com o erro e o código quando falha.
// - Só usa Material e os tokens de tema do app; o estado vem de
//   localPrintAgentStatusProvider (local_print_agent_controller.dart).

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/kitchen_print_dispatch.dart';
import '../../../core/services/local_print_agent.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../orders/presentation/local_print_agent_controller.dart';

const String _hideKey = 'local_print_agent_hide_prompt';

/// true no navegador (web) rodando em Windows: o único lugar em que o
/// instalador serve.
bool get _isWindowsWeb =>
    kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

/// O aviso automático já foi tratado nesta abertura da página.
bool _promptHandledThisSession = false;

String _stationLabel(String station) => switch (station) {
      'bar' => 'Copa',
      'cashier' => 'Caixa',
      _ => 'Cozinha',
    };

String _stationStateLabel(String state) => switch (state) {
      'ready' => 'pronta',
      'busy' => 'ocupada',
      'paper_out' => 'sem papel',
      'paper_jam' => 'papel atolado',
      'door_open' => 'tampa aberta',
      'offline' => 'offline',
      'paused' => 'pausada',
      'error' => 'com erro',
      'removed' => 'não encontrada no Windows',
      'no_response' => 'sem resposta',
      'unavailable' => 'indisponível',
      _ => state,
    };

String _two(int value) => value.toString().padLeft(2, '0');

String _time(DateTime value) => '${_two(value.hour)}:${_two(value.minute)}';

/// Texto principal do aviso conforme o estado do serviço.
String _headline(LocalPrintAgentStatus? status) {
  if (status == null) return 'Verificando a impressora local...';
  switch (status.state) {
    case LocalPrintAgentState.unsupported:
      return 'Este recurso só funciona no navegador do computador.';
    case LocalPrintAgentState.permissionNeeded:
      return 'O Chrome ainda não liberou o acesso à impressora local. '
          'Clique em "Já instalei — conectar" e, no aviso do Chrome, '
          'escolha Permitir.';
    case LocalPrintAgentState.permissionDenied:
      return 'O Chrome bloqueou o acesso à impressora local. Clique no '
          'cadeado ao lado do endereço do site, abra as configurações do site, '
          'procure a permissão de rede local (ou dispositivos de loopback), '
          'escolha Permitir e recarregue a página.';
    case LocalPrintAgentState.unreachable:
      return 'Não encontrei o SambaTicket Impressão neste computador. Instale '
          'pelo botão "Configurar Impressão". Se você já instalou, abra o '
          'atalho SambaTicket da área de trabalho.';
    case LocalPrintAgentState.ready:
      return status.stations.isEmpty
          ? 'O serviço está instalado, mas nenhuma impressora foi escolhida. '
              'Abra o instalador de novo e escolha as impressoras.'
          : 'Impressora local conectada.';
  }
}

/// Linha de diagnóstico (para o tenant fotografar e enviar ao suporte).
String _diagnostic(LocalPrintAgentStatus? status) {
  if (status == null) return 'Diagnóstico: verificando...';
  return 'Diagnóstico: estado=${status.state.name}; '
      'permissão=${status.permission ?? 'desconhecida'}; '
      'versão=${status.version ?? '-'}; '
      'erro=${status.error ?? '-'}';
}

// ---------------------------------------------------------------------------
// Aviso "Configurar Impressora"
// ---------------------------------------------------------------------------

/// Abre o aviso "Configurar Impressora".
Future<void> showLocalPrintAgentDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _LocalPrintAgentDialog(),
  );
}

/// Widget invisível: mostra o aviso uma vez, ao abrir o dashboard, quando o
/// serviço local ainda não está pronto neste computador Windows.
class LocalPrintAgentGate extends ConsumerStatefulWidget {
  const LocalPrintAgentGate({super.key});

  @override
  ConsumerState<LocalPrintAgentGate> createState() =>
      _LocalPrintAgentGateState();
}

class _LocalPrintAgentGateState extends ConsumerState<LocalPrintAgentGate> {
  bool _showing = false;

  bool get _eligible => localPrintAgentSupported && _isWindowsWeb;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_eligible) return;
      final current = ref.read(localPrintAgentStatusProvider);
      if (current != null) unawaited(_maybeShow(current));
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_eligible) {
      ref.listen<LocalPrintAgentStatus?>(localPrintAgentStatusProvider,
          (previous, next) {
        if (next != null) unawaited(_maybeShow(next));
      });
    }
    return const SizedBox.shrink();
  }

  Future<void> _maybeShow(LocalPrintAgentStatus status) async {
    if (_promptHandledThisSession || _showing) return;
    if (status.hasPrinters || status.state == LocalPrintAgentState.unsupported) {
      return;
    }

    _showing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_hideKey) == true) {
        _promptHandledThisSession = true;
        return;
      }
      if (!mounted) return;
      _promptHandledThisSession = true;
      await showLocalPrintAgentDialog(context);
    } finally {
      _showing = false;
    }
  }
}

class _LocalPrintAgentDialog extends ConsumerStatefulWidget {
  const _LocalPrintAgentDialog();

  @override
  ConsumerState<_LocalPrintAgentDialog> createState() =>
      _LocalPrintAgentDialogState();
}

class _LocalPrintAgentDialogState
    extends ConsumerState<_LocalPrintAgentDialog> {
  bool _downloaded = false;
  bool _connecting = false;

  Future<void> _connect() async {
    setState(() => _connecting = true);
    try {
      await ref
          .read(localPrintAgentStatusProvider.notifier)
          .refresh(userInitiated: true);
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _hideForever() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideKey, true);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(localPrintAgentStatusProvider);
    final ready = status?.hasPrinters ?? false;
    final bodyStyle = AppTypography.textTheme.bodyMedium;
    final mutedStyle = AppTypography.textTheme.bodySmall?.copyWith(
      color: AppColors.muted,
    );

    return AlertDialog(
      title: const Text('Configurar Impressora'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (ready) ...[
                Text(
                  'Tudo certo! As comandas serão enviadas direto para as '
                  'impressoras abaixo, com o corte automático do papel.',
                  style: bodyStyle,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final item in status!.stations)
                  Text(
                    '${_stationLabel(item.station)}: ${item.printer} '
                    '(${_stationStateLabel(item.state)})',
                    style: bodyStyle?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: item.available
                          ? null
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
              ] else ...[
                Text(
                  'Para imprimir as comandas da cozinha e da copa direto nas '
                  'impressoras do Windows, com o corte automático do papel, '
                  'instale o SambaTicket Impressão neste computador.',
                  style: bodyStyle,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '1. Clique em "Configurar Impressão" para baixar o '
                  'instalador. Se o Chrome perguntar, escolha Manter.\n'
                  '2. Abra o arquivo baixado (duplo clique). Se o Windows '
                  'mostrar "O Windows protegeu o computador", clique em "Mais '
                  'informações" e depois em "Executar assim mesmo".\n'
                  '3. Escolha a impressora da cozinha e a da copa, clique em '
                  '"Testar" em cada uma e conclua.\n'
                  '4. O SambaTicket abre numa janela própria: entre com seu '
                  'login e, quando o Chrome pedir acesso à rede local, clique '
                  'em Permitir.',
                  style: bodyStyle,
                ),
                if (_downloaded) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'O instalador foi baixado. Abra o arquivo '
                    '"$localPrintInstallerFileName" na barra de downloads do '
                    'Chrome ou na pasta Downloads.',
                    style: bodyStyle?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.wine,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                Text(_headline(status), style: bodyStyle),
              ],
              const SizedBox(height: AppSpacing.sm),
              SelectableText(_diagnostic(status), style: mutedStyle),
            ],
          ),
        ),
      ),
      actionsOverflowButtonSpacing: AppSpacing.xs,
      actions: [
        if (ready)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          )
        else ...[
          TextButton(
            onPressed: () => unawaited(_hideForever()),
            child: const Text('Não mostrar mais neste computador'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Agora não'),
          ),
          OutlinedButton(
            onPressed: _connecting ? null : () => unawaited(_connect()),
            child: _connecting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Já instalei — conectar'),
          ),
          FilledButton(
            onPressed: () {
              downloadLocalPrintInstaller();
              setState(() => _downloaded = true);
            },
            child: const Text('Configurar Impressão'),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Cartão de status na área de impressão
// ---------------------------------------------------------------------------

/// Estado da impressora local e resultado da última impressão. Só aparece na
/// web, em Windows ou quando o serviço já está conectado.
class LocalPrintAgentStatusCard extends ConsumerWidget {
  const LocalPrintAgentStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!localPrintAgentSupported) return const SizedBox.shrink();

    final status = ref.watch(localPrintAgentStatusProvider);
    if (!_isWindowsWeb && !(status?.isReady ?? false)) {
      return const SizedBox.shrink();
    }

    final ready = status?.hasPrinters ?? false;
    final errorColor = Theme.of(context).colorScheme.error;
    final bodyStyle = AppTypography.textTheme.bodyMedium;
    final mutedStyle = AppTypography.textTheme.bodySmall?.copyWith(
      color: AppColors.muted,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                ready ? Icons.print_rounded : Icons.print_disabled_outlined,
                size: 20,
                color: ready ? AppColors.wine : AppColors.muted,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  ready
                      ? 'Impressora local conectada'
                      : 'Impressora local não conectada',
                  style: bodyStyle?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (ready) ...[
            const SizedBox(height: AppSpacing.xs),
            for (final item in status!.stations)
              Text(
                '${_stationLabel(item.station)}: ${item.printer} '
                '(${_stationStateLabel(item.state)})',
                style: bodyStyle?.copyWith(
                  color: item.available ? null : errorColor,
                ),
              ),
            if (status.version != null)
              Text('Versão ${status.version}', style: mutedStyle),
          ] else ...[
            const SizedBox(height: AppSpacing.xs),
            Text(_headline(status), style: bodyStyle),
            const SizedBox(height: AppSpacing.xs),
            SelectableText(_diagnostic(status), style: mutedStyle),
          ],
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (!ready)
                FilledButton.tonalIcon(
                  onPressed: () => unawaited(showLocalPrintAgentDialog(context)),
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Configurar Impressão'),
                ),
              if (ready)
                TextButton.icon(
                  onPressed: downloadLocalPrintInstaller,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Reinstalar / trocar impressoras'),
                ),
              TextButton.icon(
                onPressed: () => unawaited(ref
                    .read(localPrintAgentStatusProvider.notifier)
                    .refresh(userInitiated: true)),
                icon: const Icon(Icons.sync_rounded),
                label: Text(ready ? 'Verificar agora' : 'Conectar'),
              ),
            ],
          ),
          ValueListenableBuilder<KitchenPrintReport?>(
            valueListenable: kitchenPrintReport,
            builder: (context, report, _) {
              if (report == null) return const SizedBox.shrink();
              final problem = !report.ok || report.fallbackUsed;
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: SelectableText(
                  'Última comanda (${_time(report.at)}): ${report.summary}',
                  style: AppTypography.textTheme.bodySmall?.copyWith(
                    color: problem ? errorColor : AppColors.muted,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}