// lib/features/orders/domain/kitchen_ticket.dart
//
// CHANGELOG
// 2026-12-07: Cupom do Caixa e título de categoria.
// - Estação cashier (Caixa): imprime o pedido COMPLETO com valores: cada item
//   com quantidade, nome, opção, acompanhamentos e valor da linha (com o valor
//   unitário quando a quantidade passa de 1), TOTAL DE ITENS, SUBTOTAL, o
//   TOTAL do pedido e a situação do pagamento (PAGO, A PAGAR NO BALCAO...).
//   Se o total do pedido difere da soma dos itens, mostra a diferença como
//   TAXAS/AJUSTES ou DESCONTO, em vez de esconder. O Caixa sempre usa o estilo
//   texto (o estilo gráfico não tem valores) e nunca entra no ticket combinado:
//   _sectionsOf descarta o Caixa quando há mais de uma estação.
// - Título de categoria: novo parâmetro opcional categoryNames (id do produto
//   -> nome da categoria) nos builders de HTML e de linhas. Com ele, os itens
//   (cozinha, copa e caixa) saem agrupados por categoria, cada grupo com a
//   linha [CATEGORIA] antes dos itens; itens sem categoria conhecida ficam sem
//   título. Sem o parâmetro (ou vazio) o resultado é idêntico ao anterior. O
//   estilo gráfico continua sem categoria.
// - A comanda de teste ganhou preços e categorias de exemplo.
// - Assinaturas anteriores continuam válidas (só parâmetros opcionais novos).
// 2026-11-30: Linhas do estilo texto para o serviço local de impressão.
// - Novos buildKitchenCombinedTicketLines() e buildKitchenTestTicketLines():
//   devolvem as MESMAS linhas de colunas fixas (estilo texto) que vão dentro
//   do <pre> do HTML, para o app mandá-las ao serviço local do Windows
//   (SambaTicket Impressão), que imprime pelo driver da impressora da
//   estação. O layout continua definido só aqui.
// - Refatoração sem mudar resultado: a escolha das seções (uma por estação com
//   itens) virou _sectionsOf() e o pedido de exemplo virou _testSampleOrder(),
//   usados pelos builders de HTML e de linhas. Assinaturas, HTML gerado,
//   estilos, colunas e regras anteriores inalterados.
// 2026-11-23: Comanda com várias estações (modo "uma comanda só").
// - Novo buildKitchenCombinedTicketHtml(stations: [...]): um único documento
//   com os itens de várias estações. Cada estação com itens vira uma seção
//   (** COZINHA **, ** COPA **) abaixo dos dados do pedido, com o cabeçalho
//   ** COMANDA **, e há um total geral no fim. Estação sem itens não gera
//   seção, estação repetida é ignorada e, se nenhuma estação tem itens,
//   devolve null.
// - Com uma única estação com itens o ticket é o mesmo de antes (cabeçalho
//   COZINHA ou COPA, "QTD ITEM"): buildKitchenTicketHtml() agora chama o novo
//   builder com uma estação e a assinatura não mudou.
// - buildKitchenTestTicketHtml() ganhou `stations` (opcional): com duas
//   estações imprime o teste combinado ("Estacao: COZINHA + COPA").
// - Estilos texto e gráfico, colunas, régua, escape HTML, corte e demais
//   regras inalterados. As chamadas atuais continuam compilando.
// 2026-11-15: Comanda por estação (COZINHA / COPA).
// - buildKitchenTicketHtml() ganhou o parâmetro obrigatório `station`
//   (OrderPrintStation) e agora devolve String? : imprime somente
//   order.itemsForStation(station) e devolve null quando a estação não tem
//   itens (nada a imprimir). Os chamadores devem tratar o null.
// - Todo o ticket usa só os itens da estação: total de unidades, lista de
//   produtos, verificação de pedido vazio, layout texto e layout gráfico.
// - O cabeçalho mostra COZINHA ou COPA no lugar de COMANDA.
// - Cada item mostra "2x Produto", a linha de opção (item.optionLabel) e a
//   linha de acompanhamentos (item.addons), sempre do snapshot gravado em
//   order_items; o catálogo não é consultado na impressão. O nome de cada
//   acompanhamento é lido de addon['label'] (ou, na falta, 'name').
// - No estilo texto os rótulos novos são só ASCII ("Opcao:",
//   "Acompanhamentos:"), seguindo a regra do estilo texto; no gráfico saem
//   com acento.
// - buildKitchenTestTicketHtml() ganhou o parâmetro opcional `station`
//   (padrão: cozinha); a impressão de teste mostra a estação e usa itens de
//   exemplo nas duas estações, com opção e acompanhamentos.
// - KitchenPaperWidth, KitchenTicketStyle, colunas, escape HTML, número do
//   pedido, mesa/ponto e horário inalterados.
// 2026-11-13: Dois estilos de comanda, escolhidos por aparelho (sem depender
// do nome nem do modelo da impressora):
// - KitchenTicketStyle.text (padrão): texto em colunas fixas dentro de um
//   <pre> monoespaçado (32 colunas em 58 mm, 48 em 80 mm). Não depende de CSS,
//   então sai igual com o driver "Generic / Text Only" ou com o driver do
//   fabricante. Mesa em destaque (letras espaçadas entre separadores), nome do
//   cliente, número do pedido com data e hora, itens em "QTD / ITEM" com
//   quebra de linha recuada e total de itens.
// - KitchenTicketStyle.graphic: o layout em CSS anterior (caixa da mesa,
//   fontes por largura), para quem usa o driver gráfico do fabricante.
// - No estilo texto, o texto fixo é só ASCII (sem acento) e só vira maiúsculo
//   o que não tem acento: na impressão de teste o "Ã" maiúsculo saiu errado.
// - A impressão de teste ganha uma régua de colunas (1234567890...) para
//   conferir quantas colunas a impressora realmente imprime.
// - KitchenPaperWidth ganhou columns (32 / 48). buildKitchenTicketHtml() e
//   buildKitchenTestTicketHtml() ganharam o parâmetro opcional style (padrão:
//   texto); as chamadas atuais continuam compilando. Nada mais alterado.
// 2026-11-04: Criado (impressão da comanda da cozinha pelo Dashboard).
// Gera o HTML da comanda de um pedido do bar para impressora térmica de 58 ou
// 80 mm (driver do Windows/Android, impressão pelo navegador). Função pura,
// sem dependências de Flutter:
// - buildKitchenTicketHtml(): mesa em destaque (metadata.point_label), nome do
//   cliente, hora do pagamento, número curto do pedido (6 últimos caracteres
//   do id) e os itens em letras grandes ("2x Cerveja"), com o total de
//   unidades. Preto sobre branco, sem imagens, e uma folga no fim para o corte.
// - Só o que a cozinha precisa para preparar: NÃO imprime e-mail, telefone nem
//   o código de retirada (que é a prova de entrega).
// - Todo texto vem escapado (HtmlEscape), então nome ou produto com "<" ou "&"
//   não quebram a comanda.
// - KitchenPaperWidth: 58 mm (área útil ~48 mm) ou 80 mm (~72 mm); o tamanho
//   das fontes acompanha a largura.
// - buildKitchenTestTicketHtml(): comanda de exemplo para "Testar impressão".

import 'dart:convert';

import 'order.dart';

enum KitchenPaperWidth {
  mm58(58, 48, 32),
  mm80(80, 72, 48);

  const KitchenPaperWidth(this.paperMm, this.contentMm, this.columns);

  /// Largura do papel da bobina.
  final int paperMm;

  /// Largura útil de impressão (descontadas as margens do mecanismo).
  final int contentMm;

  /// Colunas de texto monoespaçado que cabem na largura útil (estilo texto).
  final int columns;

  String get label => '$paperMm mm';

  static KitchenPaperWidth parse(String? value) => values.firstWhere(
        (paper) => paper.name == value,
        orElse: () => KitchenPaperWidth.mm80,
      );
}

/// Como a comanda é desenhada.
/// - text: colunas fixas em fonte monoespaçada; funciona com qualquer driver.
/// - graphic: CSS (caixa, fontes grandes); exige driver gráfico do fabricante.
enum KitchenTicketStyle {
  text('Texto'),
  graphic('Gráfico');

  const KitchenTicketStyle(this.label);

  final String label;

  static KitchenTicketStyle parse(String? value) => values.firstWhere(
        (style) => style.name == value,
        orElse: () => KitchenTicketStyle.text,
      );
}

const HtmlEscape _escape = HtmlEscape();

/// Altura em branco no fim da comanda para o corte não ficar colado (mm).
const int _cutPadMm = 12;

/// Linhas em branco no fim do estilo texto (somam-se a _cutPadMm).
const int _cutMarginLines = 4;

String _two(int value) => value.toString().padLeft(2, '0');

String _clock(DateTime value) {
  final local = value.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

String _shortDate(DateTime value) {
  final local = value.toLocal();
  return '${_two(local.day)}/${_two(local.month)}/${_two(local.year % 100)}';
}

/// Número curto para a cozinha e o balcão se entenderem: 6 últimos
/// caracteres do id do pedido, em maiúsculas.
String kitchenOrderNumber(SambaOrder order) {
  final compact = order.id.replaceAll('-', '').toUpperCase();
  return compact.length <= 6 ? compact : compact.substring(compact.length - 6);
}

String _pointLabel(SambaOrder order) {
  final label = order.metadata['point_label'];
  if (label is String && label.trim().isNotEmpty) return label.trim();
  return 'Retirar no bar';
}

/// Cabeçalho da comanda da estação: COZINHA ou COPA.
String _stationTitle(OrderPrintStation station) => switch (station) {
      OrderPrintStation.kitchen => 'COZINHA',
      OrderPrintStation.bar => 'COPA',
      OrderPrintStation.cashier => 'CAIXA',
    };

/// Opção escolhida no item (snapshot order_items.option_label), ou null.
String? _optionOf(OrderItemSummary item) {
  final value = item.optionLabel;
  if (value == null) return null;
  final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  return cleaned.isEmpty ? null : cleaned;
}

/// Nomes dos acompanhamentos do item (snapshot order_items.addons), na ordem
/// gravada. Lê 'label' e, na falta, 'name'.
List<String> _addonNamesOf(OrderItemSummary item) {
  final names = <String>[];
  for (final addon in item.addons) {
    final raw = addon['label'] ?? addon['name'];
    if (raw is! String) continue;
    final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isNotEmpty) names.add(cleaned);
  }
  return names;
}

/// Valor em centavos a partir do texto do banco ("39.90"); null se inválido.
int? _centsOf(String raw) {
  final value = double.tryParse(raw.trim().replaceAll(',', '.'));
  return value == null ? null : (value * 100).round();
}

/// "R$ 1.234,50".
String _brl(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  final grouped = (abs ~/ 100)
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (match) => '.');
  return '${negative ? '-' : ''}R\$ $grouped,${_two(abs % 100)}';
}

/// Valor do banco em reais; se não for número, mostra o texto como veio.
String _moneyOf(String raw) {
  final cents = _centsOf(raw);
  return cents == null ? 'R\$ ${raw.trim()}' : _brl(cents);
}

/// Situação do pagamento para o cupom do Caixa.
String _paymentLabel(SambaOrder order) {
  if (order.isPaid) return 'PAGO';
  if (order.isConfirmed) {
    return order.isPayOnSite ? 'A PAGAR NO BALCAO' : 'A PAGAR';
  }
  if (order.isPendingConfirmation) return 'AGUARDANDO CONFIRMACAO';
  return order.status.replaceAll(RegExp(r'\s+'), ' ').trim().toUpperCase();
}

/// Nome da categoria do item (por id do produto), ou null se não conhecida.
String? _categoryOf(OrderItemSummary item, Map<String, String> categoryNames) {
  final id = item.catalogProductId;
  if (id == null) return null;
  final name = categoryNames[id];
  if (name == null) return null;
  final cleaned = name.replaceAll(RegExp(r'\s+'), ' ').trim();
  return cleaned.isEmpty ? null : cleaned;
}

/// Itens de uma categoria (null = sem categoria conhecida).
final class _CategoryGroup {
  const _CategoryGroup(this.category, this.items);

  final String? category;
  final List<OrderItemSummary> items;
}

/// Agrupa os itens por categoria, na ordem em que cada categoria aparece
/// primeiro; dentro do grupo, a ordem original. Sem nenhuma categoria
/// conhecida devolve um grupo só (sem título), como antes.
List<_CategoryGroup> _groupByCategory(
  List<OrderItemSummary> items,
  Map<String, String> categoryNames,
) {
  final order = <String?>[];
  final byCategory = <String?, List<OrderItemSummary>>{};
  for (final item in items) {
    final category = _categoryOf(item, categoryNames);
    if (!byCategory.containsKey(category)) {
      order.add(category);
      byCategory[category] = <OrderItemSummary>[];
    }
    byCategory[category]!.add(item);
  }
  return [
    for (final category in order) _CategoryGroup(category, byCategory[category]!),
  ];
}

/// Uma estação da comanda e os itens dela.
final class _TicketSection {
  const _TicketSection(this.station, this.items);

  final OrderPrintStation station;
  final List<OrderItemSummary> items;
}

/// Total de unidades de todas as seções.
int _unitsOf(Iterable<_TicketSection> sections) => sections.fold<int>(
      0,
      (sum, section) =>
          sum +
          section.items.fold<int>(0, (inner, item) => inner + item.quantity),
    );

/// "Cozinha e Copa" (título do documento).
String _sectionsLabel(List<_TicketSection> sections) =>
    sections.map((section) => section.station.label).join(' e ');

/// "COZINHA + COPA" (linha de estações do ticket de teste).
String _sectionsTitle(List<_TicketSection> sections) =>
    sections.map((section) => _stationTitle(section.station)).join(' + ');

/// Seções da comanda: uma por estação com itens, na ordem recebida. Estação
/// repetida é ignorada e estação sem itens não gera seção.
List<_TicketSection> _sectionsOf(
  SambaOrder order,
  List<OrderPrintStation> stations,
) {
  final sections = <_TicketSection>[];
  final seen = <OrderPrintStation>{};
  // O Caixa imprime o pedido completo e nunca se mistura com outras estações.
  final effective = stations.length > 1
      ? stations.where((station) => station != OrderPrintStation.cashier)
      : stations;
  for (final station in effective) {
    if (!seen.add(station)) continue;
    final items = order.itemsForStation(station);
    if (items.isNotEmpty) sections.add(_TicketSection(station, items));
  }
  return sections;
}

/// HTML completo (um documento) da comanda da [station], pronto para
/// imprimir. Devolve null quando o pedido não tem itens dessa estação.
String? buildKitchenTicketHtml({
  required SambaOrder order,
  required String tenantName,
  required KitchenPaperWidth paper,
  required OrderPrintStation station,
  DateTime? printedAt,
  bool isTest = false,
  KitchenTicketStyle style = KitchenTicketStyle.text,
  Map<String, String> categoryNames = const {},
}) =>
    buildKitchenCombinedTicketHtml(
      order: order,
      tenantName: tenantName,
      paper: paper,
      stations: [station],
      printedAt: printedAt,
      isTest: isTest,
      style: style,
      categoryNames: categoryNames,
    );

/// HTML completo de UMA comanda com os itens de várias [stations], na ordem
/// recebida. Cada estação com itens vira uma seção; com uma só estação com
/// itens, o resultado é o ticket normal dessa estação. Devolve null quando
/// nenhuma das estações tem itens no pedido.
String? buildKitchenCombinedTicketHtml({
  required SambaOrder order,
  required String tenantName,
  required KitchenPaperWidth paper,
  required List<OrderPrintStation> stations,
  DateTime? printedAt,
  bool isTest = false,
  KitchenTicketStyle style = KitchenTicketStyle.text,
  Map<String, String> categoryNames = const {},
}) {
  final sections = _sectionsOf(order, stations);
  if (sections.isEmpty) return null;

  final now = printedAt ?? DateTime.now();
  // O Caixa só existe no estilo texto (o gráfico não tem valores).
  final effectiveStyle =
      sections.any((section) => section.station == OrderPrintStation.cashier)
          ? KitchenTicketStyle.text
          : style;
  return switch (effectiveStyle) {
    KitchenTicketStyle.text => _buildTextHtml(
        order: order,
        sections: sections,
        tenantName: tenantName,
        paper: paper,
        now: now,
        isTest: isTest,
        categoryNames: categoryNames,
      ),
    KitchenTicketStyle.graphic => _buildGraphicHtml(
        order: order,
        sections: sections,
        tenantName: tenantName,
        paper: paper,
        now: now,
        isTest: isTest,
      ),
  };
}

/// Linhas (colunas fixas, estilo texto) da comanda com os itens das
/// [stations]: as mesmas que buildKitchenCombinedTicketHtml(style: text) coloca
/// no <pre>. É o que o serviço local de impressão do Windows recebe. Devolve
/// null quando nenhuma das estações tem itens no pedido. Passe o mesmo
/// [printedAt] usado no HTML para os dois ficarem com o mesmo horário.
List<String>? buildKitchenCombinedTicketLines({
  required SambaOrder order,
  required String tenantName,
  required KitchenPaperWidth paper,
  required List<OrderPrintStation> stations,
  DateTime? printedAt,
  bool isTest = false,
  Map<String, String> categoryNames = const {},
}) {
  final sections = _sectionsOf(order, stations);
  if (sections.isEmpty) return null;

  return _textTicketLines(
    order: order,
    sections: sections,
    tenantName: tenantName,
    paper: paper,
    now: printedAt ?? DateTime.now(),
    isTest: isTest,
    categoryNames: categoryNames,
  );
}

// ---------------------------------------------------------------------------
// Estilo texto (colunas fixas)
// ---------------------------------------------------------------------------

String _clean(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

bool _isAscii(String value) => value.codeUnits.every((unit) => unit < 128);

/// Maiúsculas só quando o texto não tem acento (o "Ã" maiúsculo saiu errado
/// no papel); com acento, mantém como veio.
String _headline(String value) => _isAscii(value) ? value.toUpperCase() : value;

/// Quebra [text] em linhas de no máximo [width] caracteres, por palavra;
/// palavra maior que a linha é cortada.
List<String> _wrap(String text, int width) {
  final lines = <String>[];
  var current = '';
  for (var word in text.split(' ')) {
    if (word.isEmpty) continue;
    while (word.length > width) {
      if (current.isNotEmpty) {
        lines.add(current);
        current = '';
      }
      lines.add(word.substring(0, width));
      word = word.substring(width);
    }
    if (current.isEmpty) {
      current = word;
    } else if (current.length + 1 + word.length <= width) {
      current = '$current $word';
    } else {
      lines.add(current);
      current = word;
    }
  }
  if (current.isNotEmpty) lines.add(current);
  return lines.isEmpty ? <String>[''] : lines;
}

String _center(String line, int cols) {
  final gap = cols - line.length;
  return gap <= 0 ? line : '${' ' * (gap ~/ 2)}$line';
}

List<String> _centered(String text, int cols) =>
    _wrap(text, cols).map((line) => _center(line, cols)).toList();

/// "Cliente: Maria Souza"; se passar da linha, a continuação fica recuada.
List<String> _labelled(String label, String value, int cols) {
  final indent = ' ' * label.length;
  final chunks = _wrap(value, cols - label.length);
  return [
    for (var i = 0; i < chunks.length; i++)
      '${i == 0 ? label : indent}${chunks[i]}',
  ];
}

/// [left] colado à esquerda e [right] à direita; se não couber, [right] vai
/// para a linha de baixo, alinhado à direita.
List<String> _leftRight(String left, String right, int cols) {
  final gap = cols - left.length - right.length;
  if (gap >= 1) return ['$left${' ' * gap}$right'];
  final pad = cols - right.length;
  return [left, pad <= 0 ? right : '${' ' * pad}$right'];
}

/// "MESA 12" -> "M E S A   1 2": ocupa mais largura que o texto normal, já que
/// o tamanho da fonte não muda no estilo texto.
String _spaced(String value) => value
    .split(' ')
    .where((word) => word.isNotEmpty)
    .map((word) => word.runes.map(String.fromCharCode).join(' '))
    .join('   ');

List<String> _tableLines(String label, int cols) {
  final spaced = _spaced(label);
  // Centraliza direto: _wrap colapsaria os espaços triplos entre palavras.
  return spaced.length <= cols
      ? <String>[_center(spaced, cols)]
      : _centered(label, cols);
}

String _ruler(int cols) {
  const digits = '1234567890';
  return List<String>.generate(cols, (i) => digits[i % 10]).join();
}

/// Linhas dos itens: "2x Produto", com opção e acompanhamentos recuados. Com
/// [categoryNames], os itens saem agrupados sob a linha [CATEGORIA].
List<String> _itemLines(
  List<OrderItemSummary> items,
  int cols, [
  Map<String, String> categoryNames = const {},
]) {
  if (items.isEmpty) return <String>['(sem itens)'];
  final lines = <String>[];
  for (final group in _groupByCategory(items, categoryNames)) {
    final category = group.category;
    if (category != null) {
      lines.addAll(_wrap('[${_headline(category)}]', cols));
    }
    for (final item in group.items) {
      final qty = '${item.quantity}x';
      final prefix = qty.length >= 5 ? '$qty ' : qty.padRight(5);
      final chunks = _wrap(_clean(item.productName), cols - prefix.length);
      for (var i = 0; i < chunks.length; i++) {
        final lead = i == 0 ? prefix : ' ' * prefix.length;
        lines.add('$lead${chunks[i]}');
      }

      final detailIndent = ' ' * prefix.length;
      final option = _optionOf(item);
      if (option != null) {
        lines.addAll(_labelled('Opcao: ', option, cols - prefix.length)
            .map((line) => '$detailIndent$line'));
      }
      final addons = _addonNamesOf(item);
      if (addons.isNotEmpty) {
        lines.addAll(_labelled(
                'Acompanhamentos: ', addons.join(', '), cols - prefix.length)
            .map((line) => '$detailIndent$line'));
      }
    }
  }
  return lines;
}

/// Linhas dos itens do cupom do Caixa: como _itemLines, com o valor da linha à
/// direita (e o valor unitário abaixo quando a quantidade passa de 1).
List<String> _cashierItemLines(
  List<OrderItemSummary> items,
  int cols, [
  Map<String, String> categoryNames = const {},
]) {
  if (items.isEmpty) return <String>['(sem itens)'];
  final lines = <String>[];
  for (final group in _groupByCategory(items, categoryNames)) {
    final category = group.category;
    if (category != null) {
      lines.addAll(_wrap('[${_headline(category)}]', cols));
    }
    for (final item in group.items) {
      final qty = '${item.quantity}x';
      final prefix = qty.length >= 5 ? '$qty ' : qty.padRight(5);
      final total = _moneyOf(item.totalPrice);
      final chunks = _wrap(
        _clean(item.productName),
        cols - prefix.length - total.length - 1,
      );
      for (var i = 0; i < chunks.length; i++) {
        final lead = i == 0 ? prefix : ' ' * prefix.length;
        if (i == chunks.length - 1) {
          lines.addAll(_leftRight('$lead${chunks[i]}', total, cols));
        } else {
          lines.add('$lead${chunks[i]}');
        }
      }

      final detailIndent = ' ' * prefix.length;
      if (item.quantity > 1) {
        lines.add('$detailIndent${_moneyOf(item.unitPrice)} cada');
      }
      final option = _optionOf(item);
      if (option != null) {
        lines.addAll(_labelled('Opcao: ', option, cols - prefix.length)
            .map((line) => '$detailIndent$line'));
      }
      final addons = _addonNamesOf(item);
      if (addons.isNotEmpty) {
        lines.addAll(_labelled(
                'Acompanhamentos: ', addons.join(', '), cols - prefix.length)
            .map((line) => '$detailIndent$line'));
      }
    }
  }
  return lines;
}

/// Soma do pedido para o cupom do Caixa: SUBTOTAL (soma dos itens) e a
/// diferença para o total do pedido (TAXAS/AJUSTES ou DESCONTO) só quando os
/// dois não batem, o TOTAL e a situação do pagamento.
List<String> _cashierTotals(
  SambaOrder order,
  List<OrderItemSummary> items,
  int cols,
) {
  var itemsCents = 0;
  var itemsOk = true;
  for (final item in items) {
    final cents = _centsOf(item.totalPrice);
    if (cents == null) {
      itemsOk = false;
    } else {
      itemsCents += cents;
    }
  }
  final grossCents = _centsOf(order.grossAmount);

  final lines = <String>[];
  if (itemsOk && grossCents != null) {
    if (grossCents != itemsCents) {
      lines.addAll(_leftRight('SUBTOTAL', _brl(itemsCents), cols));
      lines.addAll(_leftRight(
        grossCents > itemsCents ? 'TAXAS/AJUSTES' : 'DESCONTO',
        _brl((grossCents - itemsCents).abs()),
        cols,
      ));
    }
    lines.addAll(_leftRight('TOTAL', _brl(grossCents), cols));
  } else if (itemsOk) {
    lines.addAll(_leftRight('TOTAL', _brl(itemsCents), cols));
  } else if (grossCents != null) {
    lines.addAll(_leftRight('TOTAL', _brl(grossCents), cols));
  }
  lines.addAll(_wrap('PAGAMENTO: ${_paymentLabel(order)}', cols));
  return lines;
}

List<String> _textTicketLines({
  required SambaOrder order,
  required List<_TicketSection> sections,
  required String tenantName,
  required KitchenPaperWidth paper,
  required DateTime now,
  required bool isTest,
  Map<String, String> categoryNames = const {},
}) {
  final cols = paper.columns;
  final heavy = '=' * cols;
  final light = '-' * cols;
  final orderedAt = order.paidAt ?? order.createdAt;
  final customer = _clean(order.customerName);
  final units = _unitsOf(sections);
  final combined = sections.length > 1;
  final isCashier =
      !combined && sections.first.station == OrderPrintStation.cashier;
  final title = combined ? 'COMANDA' : _stationTitle(sections.first.station);

  final lines = <String>[];

  if (isTest) {
    lines
      ..addAll(_centered('** TESTE DE IMPRESSAO **', cols))
      ..addAll(_centered('Estacao: ${_sectionsTitle(sections)}', cols))
      ..add(light);
  }

  lines
    ..add(heavy)
    ..addAll(_centered(_headline(_clean(tenantName)), cols))
    ..addAll(_centered('** $title **', cols))
    ..add(heavy)
    ..add('')
    ..addAll(_tableLines(_headline(_clean(_pointLabel(order))), cols))
    ..add('');

  if (customer.isNotEmpty) {
    lines.addAll(_labelled('Cliente: ', customer, cols));
  }
  lines.addAll(_leftRight(
    'Pedido:  #${kitchenOrderNumber(order)}',
    '${_shortDate(orderedAt)} ${_clock(orderedAt)}',
    cols,
  ));

  if (combined) {
    // Uma seção por estação: o separador pesado e o título abrem cada uma.
    for (final section in sections) {
      lines
        ..add(heavy)
        ..addAll(_centered('** ${_stationTitle(section.station)} **', cols))
        ..add(light)
        ..addAll(_itemLines(section.items, cols, categoryNames));
    }
  } else if (isCashier) {
    lines
      ..add(light)
      ..addAll(_leftRight('QTD  ITEM', 'VALOR', cols))
      ..add(light)
      ..addAll(_cashierItemLines(sections.first.items, cols, categoryNames));
  } else {
    lines
      ..add(light)
      ..add('QTD  ITEM')
      ..add(light)
      ..addAll(_itemLines(sections.first.items, cols, categoryNames));
  }

  lines
    ..add(light)
    ..add('TOTAL DE ITENS: $units');
  if (isCashier) {
    lines.addAll(_cashierTotals(order, sections.first.items, cols));
  }
  lines
    ..add(heavy)
    ..addAll(_centered('Impresso: ${_clock(now)}', cols));

  if (isTest) {
    lines
      ..add('')
      ..add('Regua de colunas ($cols):')
      ..add(_ruler(cols))
      ..addAll(_wrap('Se a regua quebrar em 2 linhas, a impressora imprime '
          'menos de $cols colunas.', cols));
  }

  lines.addAll(List<String>.filled(_cutMarginLines, ' '));
  return lines;
}

String _buildTextHtml({
  required SambaOrder order,
  required List<_TicketSection> sections,
  required String tenantName,
  required KitchenPaperWidth paper,
  required DateTime now,
  required bool isTest,
  Map<String, String> categoryNames = const {},
}) {
  String e(String value) => _escape.convert(value);

  final lines = _textTicketLines(
    order: order,
    sections: sections,
    tenantName: tenantName,
    paper: paper,
    now: now,
    isTest: isTest,
    categoryNames: categoryNames,
  );

  // Fonte monoespaçada com largura de caractere de 0,6 em: o tamanho que faz
  // as colunas ocuparem exatamente a largura útil do papel.
  final fontMm = paper.contentMm / (paper.columns * 0.6);

  final out = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="pt-BR"><head><meta charset="utf-8">')
    ..writeln(
        '<title>${e(_sectionsLabel(sections))} ${e(kitchenOrderNumber(order))}</title>')
    ..writeln('<style>')
    ..writeln('@page { size: ${paper.paperMm}mm auto; margin: 0; }')
    ..writeln('html, body { margin: 0; padding: 0; background: #fff; color: #000; }')
    ..writeln('body { width: ${paper.contentMm}mm; padding: 2mm 1mm 0 1mm; }')
    ..writeln(
        'pre { margin: 0; font-family: "Courier New", Courier, monospace; font-size: ${fontMm.toStringAsFixed(3)}mm; line-height: 1.3; font-weight: 700; white-space: pre; }')
    ..writeln('.pad { height: ${_cutPadMm}mm; }')
    ..writeln('</style></head><body>')
    ..writeln('<pre>${e(lines.join('\n'))}</pre>')
    ..writeln('<div class="pad"></div>')
    ..writeln('</body></html>');

  return out.toString();
}

// ---------------------------------------------------------------------------
// Estilo gráfico (CSS) - layout anterior
// ---------------------------------------------------------------------------

String _buildGraphicHtml({
  required SambaOrder order,
  required List<_TicketSection> sections,
  required String tenantName,
  required KitchenPaperWidth paper,
  required DateTime now,
  required bool isTest,
}) {
  String e(String value) => _escape.convert(value);

  final wide = paper == KitchenPaperWidth.mm80;
  final base = wide ? 12 : 10.5;
  final itemSize = wide ? 16 : 13;
  final detailSize = wide ? 13 : 11;
  final tableSize = wide ? 30 : 22;
  final nameSize = wide ? 18 : 15;
  final houseSize = wide ? 15 : 12;

  final orderedAt = order.paidAt ?? order.createdAt;
  final customer = order.customerName.trim();
  final units = _unitsOf(sections);
  final combined = sections.length > 1;
  final title = combined ? 'COMANDA' : _stationTitle(sections.first.station);

  final out = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="pt-BR"><head><meta charset="utf-8">')
    ..writeln(
        '<title>${e(_sectionsLabel(sections))} ${e(kitchenOrderNumber(order))}</title>')
    ..writeln('<style>')
    ..writeln('@page { size: ${paper.paperMm}mm auto; margin: 0; }')
    ..writeln('html, body { margin: 0; padding: 0; background: #fff; color: #000; }')
    ..writeln(
        'body { width: ${paper.contentMm}mm; padding: 2mm 1mm 0 1mm; font-family: Arial, Helvetica, sans-serif; font-size: ${base}pt; line-height: 1.25; }')
    ..writeln('.c { text-align: center; }')
    ..writeln('.house { font-size: ${houseSize}pt; font-weight: 700; }')
    ..writeln('.tag { font-size: ${base}pt; letter-spacing: 2px; margin-top: 1mm; }')
    ..writeln(
        '.table { font-size: ${tableSize}pt; font-weight: 900; text-align: center; border: 2px solid #000; padding: 2mm 1mm; margin: 2mm 0; word-wrap: break-word; }')
    ..writeln('.name { font-size: ${nameSize}pt; font-weight: 700; text-align: center; word-wrap: break-word; }')
    ..writeln('.meta { text-align: center; margin-top: 1mm; }')
    ..writeln('hr { border: 0; border-top: 1px dashed #000; margin: 2mm 0; }')
    ..writeln(
        '.sect { font-size: ${itemSize}pt; font-weight: 900; text-align: center; letter-spacing: 2px; border-top: 2px solid #000; border-bottom: 1px solid #000; padding: 1mm 0; margin: 2mm 0 1mm; }')
    ..writeln('.item { font-size: ${itemSize}pt; font-weight: 700; margin: 1.5mm 0; word-wrap: break-word; }')
    ..writeln('.q { display: inline-block; min-width: 9mm; }')
    ..writeln('.detail { font-size: ${detailSize}pt; font-weight: 700; margin: 0 0 0 9mm; word-wrap: break-word; }')
    ..writeln('.total { text-align: right; font-weight: 700; }')
    ..writeln('.test { text-align: center; font-weight: 900; border: 1px solid #000; padding: 1mm; margin-bottom: 2mm; }')
    ..writeln('.foot { text-align: center; font-size: ${base - 2}pt; margin-top: 2mm; }')
    ..writeln('.pad { height: ${_cutPadMm}mm; }')
    ..writeln('</style></head><body>');

  if (isTest) {
    out.writeln(
        '<div class="test">TESTE DE IMPRESSÃO · ${e(_sectionsTitle(sections))}</div>');
  }

  out
    ..writeln('<div class="c house">${e(tenantName)}</div>')
    ..writeln('<div class="c tag">${e(title)}</div>')
    ..writeln('<div class="table">${e(_pointLabel(order))}</div>');

  if (customer.isNotEmpty) {
    out.writeln('<div class="name">${e(customer)}</div>');
  }
  out.writeln(
      '<div class="meta">Pedido #${e(kitchenOrderNumber(order))} · ${_clock(orderedAt)}</div>');

  void writeItems(List<OrderItemSummary> items) {
    if (items.isEmpty) {
      out.writeln('<div class="item">(sem itens)</div>');
      return;
    }
    for (final item in items) {
      out.writeln(
          '<div class="item"><span class="q">${item.quantity}x</span> ${e(item.productName)}</div>');
      final option = _optionOf(item);
      if (option != null) {
        out.writeln('<div class="detail">Opção: ${e(option)}</div>');
      }
      final addons = _addonNamesOf(item);
      if (addons.isNotEmpty) {
        out.writeln(
            '<div class="detail">Acompanhamentos: ${e(addons.join(', '))}</div>');
      }
    }
  }

  if (combined) {
    for (final section in sections) {
      out.writeln(
          '<div class="sect">${e(_stationTitle(section.station))}</div>');
      writeItems(section.items);
    }
  } else {
    out.writeln('<hr>');
    writeItems(sections.first.items);
  }

  out
    ..writeln('<hr>')
    ..writeln('<div class="total">${units == 1 ? '1 item' : '$units itens'}</div>')
    ..writeln('<div class="foot">Impresso às ${_clock(now)}</div>')
    ..writeln('<div class="pad"></div>')
    ..writeln('</body></html>');

  return out.toString();
}

/// Comanda de exemplo para o botão "Testar impressão". Sem [stations], usa a
/// [station] atual do computador; com várias [stations], imprime o teste
/// combinado (uma comanda só). O pedido de exemplo tem itens nas duas
/// estações.
String buildKitchenTestTicketHtml({
  required String tenantName,
  required KitchenPaperWidth paper,
  OrderPrintStation station = OrderPrintStation.kitchen,
  List<OrderPrintStation>? stations,
  KitchenTicketStyle style = KitchenTicketStyle.text,
}) {
  final sample = _testSampleOrder();
  return buildKitchenCombinedTicketHtml(
        order: sample,
        tenantName: tenantName,
        paper: paper,
        stations: stations == null || stations.isEmpty ? [station] : stations,
        isTest: true,
        style: style,
        categoryNames: _testCategoryNames,
      ) ??
      '';
}

/// Categorias do pedido de exemplo (id do produto -> categoria).
const Map<String, String> _testCategoryNames = {
  'teste-cerveja': 'Cervejas',
  'teste-batata': 'Porcoes',
};

/// Pedido de exemplo (itens nas duas estações) usado nas comandas de teste.
SambaOrder _testSampleOrder() {
  return SambaOrder(
    id: '00000000-0000-0000-0000-0000000TESTE1',
    campaignId: '',
    customerName: 'Maria Souza',
    customerEmail: '',
    customerPhone: '',
    status: 'paid',
    grossAmount: '63.90',
    createdAt: DateTime.now(),
    items: const [
      OrderItemSummary(
        id: 'a',
        productName: 'Cerveja long neck',
        quantity: 2,
        unitPrice: '12.50',
        totalPrice: '25.00',
        printStation: OrderPrintStation.bar,
        catalogProductId: 'teste-cerveja',
      ),
      OrderItemSummary(
        id: 'b',
        productName: 'Porção de batata frita',
        quantity: 1,
        unitPrice: '38.90',
        totalPrice: '38.90',
        printStation: OrderPrintStation.kitchen,
        catalogProductId: 'teste-batata',
        optionLabel: 'Grande',
        addons: [
          {'label': 'Bacon'},
          {'label': 'Cheddar'},
        ],
      ),
    ],
    channel: 'on_site',
    metadata: const {'point_label': 'Mesa 12'},
  );
}

/// Linhas (estilo texto) da comanda de teste para o serviço local de impressão.
/// Mesmos parâmetros de buildKitchenTestTicketHtml, sem o estilo (as linhas são
/// sempre do estilo texto).
List<String> buildKitchenTestTicketLines({
  required String tenantName,
  required KitchenPaperWidth paper,
  OrderPrintStation station = OrderPrintStation.kitchen,
  List<OrderPrintStation>? stations,
}) {
  return buildKitchenCombinedTicketLines(
        order: _testSampleOrder(),
        tenantName: tenantName,
        paper: paper,
        stations: stations == null || stations.isEmpty ? [station] : stations,
        isTest: true,
        categoryNames: _testCategoryNames,
      ) ??
      const <String>[];
}