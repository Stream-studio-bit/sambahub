// lib/features/orders/presentation/kitchen_print_settings.dart
//
// CHANGELOG
// 2026-12-07: Terceira estação: Caixa (cashier), pedido completo com valores.
// - KitchenPrintStation ganha cashier ('Caixa'). Gravada na mesma chave
//   kitchen_print_stations; lista antiga sem 'cashier' continua válida (Caixa
//   desligado).
// - O modo "uma comanda só" (combine/combined) passa a considerar SÓ cozinha e
//   copa: o Caixa nunca entra no ticket combinado e imprime o seu próprio
//   cupom. combined só é verdadeiro com cozinha E copa ligadas.
// - Novos: combinableStations (estações ligadas que entram no ticket
//   combinado, na ordem cozinha, copa) e cashierEnabled. enabledStations
//   passa a listar também o Caixa, por último. Demais campos e chaves
//   inalterados.
// 2026-11-23: Modo "uma comanda só".
// - `combine`: quando ligado e com duas ou mais estações ligadas neste
//   aparelho, a comanda junta os itens delas em um único ticket (seções
//   COZINHA e COPA). Desligado (padrão), sai um ticket por estação, como
//   antes. Gravado na hora em que muda, na chave kitchen_print_combine; valor
//   ausente volta para desligado.
// - `combined` (novo): modo efetivo, só verdadeiro quando combine está ligado
//   e há mais de uma estação ligada. Com uma estação só, o ticket é o normal.
// - setCombine(): novo. stations, autoPrint, paper, style, loaded e as chaves
//   anteriores não mudaram.
// 2026-11-15 (2): O aparelho pode ter mais de uma estação ligada.
// - `stations` é o conjunto de estações ligadas neste aparelho (padrão: só
//   cozinha), gravado na chave kitchen_print_stations (lista). Cada janela do
//   Chrome com perfil próprio (--user-data-dir) tem as suas preferências, então
//   um computador com dois atalhos (um por estação) tem duas configurações
//   independentes, cada uma ligada à sua impressora. Com as duas estações
//   ligadas na mesma janela, os dois tickets saem na mesma impressora.
// - Novos: isEnabled(), enabledStations (ordem cozinha, copa) e
//   setStationEnabled(). autoPrint, paper, style, loaded e as chaves anteriores
//   não mudaram.
// 2026-11-15: Estação de impressão por aparelho (Cozinha / Copa).
// - Novo enum KitchenPrintStation (kitchen = Cozinha, bar = Copa) com label,
//   databaseValue, parse() e orderStation (converte para OrderPrintStation).
// 2026-11-13: Estilo da comanda por aparelho.
// - style: KitchenTicketStyle.text (colunas fixas, funciona com qualquer
//   driver; padrão) ou KitchenTicketStyle.graphic (CSS, para driver gráfico do
//   fabricante). Gravado na hora em que muda, na chave kitchen_print_style.
//   Valor ausente ou desconhecido volta para texto.
// - setStyle(): novo. autoPrint, paper, loaded e as chaves anteriores não
//   mudaram.
// 2026-11-04: Criado (impressão da comanda da cozinha pelo Dashboard).
// Preferências de impressão POR APARELHO (shared_preferences, no navegador de
// cada computador): a impressão automática só liga no computador que está ao
// lado da impressora.
// - autoPrint: imprime a comanda sozinho quando um pedido de mesa é pago
//   (padrão: desligado).
// - paper: largura do papel da bobina, 58 ou 80 mm (padrão: 80 mm).
// - loaded: false até a leitura do aparelho terminar; quem decide imprimir
//   deve esperar loaded para não agir com o padrão antes da preferência real.
// Os dois valores são gravados na hora em que mudam.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/kitchen_ticket.dart';
import '../domain/order.dart';

const String _autoKey = 'kitchen_print_auto';
const String _paperKey = 'kitchen_print_paper';
const String _styleKey = 'kitchen_print_style';
const String _stationsKey = 'kitchen_print_stations';
const String _combineKey = 'kitchen_print_combine';

/// Estação de impressão: Cozinha (kitchen), Copa (bar) ou Caixa (cashier, o
/// pedido completo com valores).
enum KitchenPrintStation {
  kitchen('Cozinha', 'kitchen'),
  bar('Copa', 'bar'),
  cashier('Caixa', 'cashier');

  const KitchenPrintStation(this.label, this.databaseValue);

  final String label;
  final String databaseValue;

  /// Valor ausente ou desconhecido volta para cozinha.
  static KitchenPrintStation parse(String? value) => values.firstWhere(
        (station) => station.databaseValue == value,
        orElse: () => KitchenPrintStation.kitchen,
      );

  /// Estação equivalente no modelo de pedido.
  OrderPrintStation get orderStation => OrderPrintStation.parse(databaseValue);
}

final class KitchenPrintSettings {
  const KitchenPrintSettings({
    this.autoPrint = false,
    this.paper = KitchenPaperWidth.mm80,
    this.style = KitchenTicketStyle.text,
    this.stations = const {KitchenPrintStation.kitchen},
    this.combine = false,
    this.loaded = false,
  });

  final bool autoPrint;
  final KitchenPaperWidth paper;
  final KitchenTicketStyle style;

  /// Estações que este computador imprime.
  final Set<KitchenPrintStation> stations;

  /// Preferência "uma comanda só": junta as estações ligadas num ticket.
  final bool combine;

  final bool loaded;

  /// Modo efetivo: só junta quando cozinha E copa estão ligadas (o Caixa nunca
  /// entra no ticket combinado).
  bool get combined => combine && combinableStations.length > 1;

  bool isEnabled(KitchenPrintStation station) => stations.contains(station);

  /// O Caixa (pedido completo com valores) está ligado neste computador.
  bool get cashierEnabled => stations.contains(KitchenPrintStation.cashier);

  /// Estações ligadas, sempre na ordem cozinha, copa, caixa.
  List<KitchenPrintStation> get enabledStations => [
        for (final station in KitchenPrintStation.values)
          if (stations.contains(station)) station,
      ];

  /// Estações ligadas que podem entrar no ticket combinado (cozinha e copa), na
  /// ordem cozinha, copa.
  List<KitchenPrintStation> get combinableStations => [
        for (final station in KitchenPrintStation.values)
          if (station != KitchenPrintStation.cashier &&
              stations.contains(station))
            station,
      ];

  KitchenPrintSettings copyWith({
    bool? autoPrint,
    KitchenPaperWidth? paper,
    KitchenTicketStyle? style,
    Set<KitchenPrintStation>? stations,
    bool? combine,
    bool? loaded,
  }) {
    return KitchenPrintSettings(
      autoPrint: autoPrint ?? this.autoPrint,
      paper: paper ?? this.paper,
      style: style ?? this.style,
      stations: stations ?? this.stations,
      combine: combine ?? this.combine,
      loaded: loaded ?? this.loaded,
    );
  }
}

final kitchenPrintSettingsProvider =
    NotifierProvider<KitchenPrintSettingsController, KitchenPrintSettings>(
  KitchenPrintSettingsController.new,
);

class KitchenPrintSettingsController extends Notifier<KitchenPrintSettings> {
  @override
  KitchenPrintSettings build() {
    unawaited(_load());
    return const KitchenPrintSettings();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_stationsKey);
    final stations = saved == null
        ? const {KitchenPrintStation.kitchen}
        : {
            for (final value in saved)
              if (value == 'kitchen' || value == 'bar' || value == 'cashier')
                KitchenPrintStation.parse(value),
          };
    state = KitchenPrintSettings(
      autoPrint: prefs.getBool(_autoKey) ?? false,
      paper: KitchenPaperWidth.parse(prefs.getString(_paperKey)),
      style: KitchenTicketStyle.parse(prefs.getString(_styleKey)),
      stations: stations,
      combine: prefs.getBool(_combineKey) ?? false,
      loaded: true,
    );
  }

  Future<void> setAutoPrint(bool value) async {
    state = state.copyWith(autoPrint: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoKey, value);
  }

  Future<void> setPaper(KitchenPaperWidth value) async {
    state = state.copyWith(paper: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paperKey, value.name);
  }

  Future<void> setStyle(KitchenTicketStyle value) async {
    state = state.copyWith(style: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_styleKey, value.name);
  }

  /// Liga ou desliga o modo "uma comanda só" neste computador.
  Future<void> setCombine(bool value) async {
    state = state.copyWith(combine: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_combineKey, value);
  }

  /// Liga ou desliga uma estação neste computador.
  Future<void> setStationEnabled(
    KitchenPrintStation station,
    bool enabled,
  ) async {
    final next = {...state.stations};
    if (enabled) {
      next.add(station);
    } else {
      next.remove(station);
    }
    state = state.copyWith(stations: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _stationsKey,
      [for (final item in next) item.databaseValue],
    );
  }
}