// Changelog:
// 2026-12-07: Terceira estação de impressão: cashier (Caixa), pedido completo.
// - OrderPrintStation ganha cashier (databaseValue 'cashier', label 'Caixa') e
//   parse() reconhece 'cashier'. Nenhum item vem do banco com essa estação
//   (order_items.print_station continua só kitchen ou bar): ela existe só para
//   reservar e imprimir o pedido inteiro.
// - SambaOrder.itemsForStation(cashier) devolve TODOS os itens do pedido; para
//   kitchen e bar continua filtrando por order_items.print_station.
// - Demais campos, getters e fromMap inalterados.
// Changelog:
// 2026-11-15: Estação de impressão (COZINHA/COPA).
// - Novo enum OrderPrintStation (kitchen = Cozinha, bar = Copa) com
//   databaseValue, label e parse(): 'bar' vira bar; qualquer outro valor
//   (nulo, vazio, desconhecido) vira kitchen.
// - OrderItemSummary passou a carregar printStation (obrigatório, lido de
//   order_items.print_station), catalogProductId, catalogProductOptionId,
//   optionLabel e addons (order_items.addons, lista de mapas; qualquer outro
//   tipo vira lista vazia). Valores do snapshot gravado na criação do pedido;
//   a impressão não consulta o catálogo.
// - SambaOrder.itemsForStation(station): itens do pedido da estação informada.
// - printedAt e isPrinted mantidos apenas por compatibilidade com pedidos
//   antigos (metadata.kitchen_printed_at); não decidem o claim por estação.
// - Demais campos, getters e fromMap inalterados.
// Changelog:
// 2026-11-14 (2): Comanda por mesa. Novo campo tabId, lido de orders.tab_id
// (migration 20261114000050; nulo em todo pedido fora da comanda) e o getter
// isInTab. O construtor ganha `this.tabId` opcional (chamadas existentes
// continuam válidas) e fromMap lê `tab_id`; o payload do Realtime já traz a
// coluna. Nada mais alterado: isPaid, isAccepted, isDelivered, isReady e demais
// getters seguem iguais.
// Changelog:
// 2026-11-14: Pedido sem pagamento online (payment_mode on_site do bar).
// - Novos status possíveis em orders.status: 'pending_confirmation' (pedido
//   enviado, aguardando o comerciante aceitar) e 'confirmed' (aceito, em
//   preparo, ainda não pago). 'paid' continua sendo o pagamento (online, ou
//   manual no balcão). Sem campo novo no construtor; nada do que existia mudou.
// - Novos getters: isPendingConfirmation, isConfirmed, isAccepted (confirmed
//   ou paid: a casa já aceitou o pedido) e paymentMode / isPayOnSite, lidos de
//   metadata['payment_mode'] (snapshot gravado por create-bar-order na criação;
//   ausente = pedido do fluxo online, como todos os anteriores).
// - isPaid inalterado (status == 'paid'): quem precisa de "pago" continua
//   usando isPaid; quem precisa de "a casa já aceitou" usa isAccepted.
// Changelog:
// 2026-11-04: Impressão da comanda da cozinha. Adicionados printedAt e
// isPrinted, lidos de metadata['kitchen_printed_at'] (gravado por
// fn_claim_bar_order_print quando a comanda é impressa). Sem campo novo no
// construtor; nada mais alterado.
// Changelog:
// 2026-11-01: Pedido pronto do bar. Adicionados readyAt e isReady, lidos de
// metadata['ready_at'] (gravado por fn_set_bar_order_ready; o painel
// eletrônico exibe os pedidos prontos e ainda não entregues). orders.status
// continua 'paid' e a entrega continua sendo só a de deliveredAt (leitura do
// QR no check-in). Sem campo novo no construtor. Nada mais alterado.
// Changelog:
// 2026-10-21: Entrega do pedido de bar.
// - Adicionados deliveredAt e isDelivered em SambaOrder, lidos de
//   metadata['delivered_at'] (gravado por fn_redeem_bar_order ao entregar o
//   pedido; orders.status continua 'paid'). Sem campo novo no construtor: o
//   metadata já é preenchido por fromMap e vem no payload do Realtime.
// - Nenhuma outra lógica alterada.
// Changelog:
// 2026-10-19: Suporte a pedidos de mesa (channel = 'on_site') para a
// notificação sonora do Dashboard.
// - Adicionados os campos channel (default 'ticket', para registros antigos
//   ou payloads sem a coluna), pickupCode (nullable) e metadata (default
//   mapa vazio) em SambaOrder.
// - Adicionado o getter isOnSite (channel == 'on_site').
// - Adicionado _metadataAsMap(): aceita null ou Map (jsonb do PostgREST) e
//   sempre devolve Map<String, dynamic>; qualquer outro tipo vira mapa vazio.
// - campaign_id, customer_name, customer_email e customer_phone passaram a
//   tolerar null em fromMap (fallback para string vazia), pois pedidos de
//   mesa podem não ter campanha nem dados de cliente. Tipos públicos dos
//   campos mantidos como String.
// - Nenhum status novo; lógica de itens, transações e pagamento preservada.
// 2026-09-29: Corrigido pedidos não aparecendo em "Pedidos". Causa
// comprovada: payment_transactions tem UNIQUE (order_id), então o PostgREST
// trata a relação orders -> payment_transactions como 1:1 e devolve o embed
// como OBJETO (Map), não como lista. SambaOrder.fromMap fazia
// `map['payment_transactions'] as List<dynamic>?`, o que lançava TypeError
// para todos os pedidos, e o AsyncValue.guard do controller derrubava a
// lista inteira (o _ErrorState da tela engole a exceção, por isso silencioso).
// - Adicionado _embedAsMapList(): aceita null, List ou Map e sempre devolve
//   List<Map<String, dynamic>>. Usado em order_items e payment_transactions
//   (order_items é 1:N e continua vindo como lista, mas o helper protege
//   contra mudança futura de constraint).
// - Nenhuma outra lógica alterada; modelos e campos públicos preservados.
// 2026-09-18: Item 10 (Orders) — adicionado OrderTransactionSummary e campo
// transactions em SambaOrder, populados a partir do join payment_transactions
// (id, provider, status, amount, paid_at, refunded_at — todos campos já
// existentes na tabela). Necessário para exibir a "transação vinculada ao
// pedido" exigida pelo item 10.

/// Normaliza um embed do PostgREST: relação 1:N vem como lista, 1:1 (FK com
/// UNIQUE) vem como objeto único, e ausência vem como null.
List<Map<String, dynamic>> _embedAsMapList(Object? value) {
  if (value == null) return const [];
  if (value is Map) return [Map<String, dynamic>.from(value)];
  if (value is List) {
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }
  return const [];
}

/// Normaliza uma coluna jsonb do PostgREST: null ou qualquer valor que não
/// seja objeto vira mapa vazio.
Map<String, dynamic> _metadataAsMap(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

/// Estação de impressão de um item do pedido: kitchen = COZINHA, bar = COPA.
enum OrderPrintStation {
  kitchen,
  bar,
  cashier;

  String get databaseValue => switch (this) {
        OrderPrintStation.kitchen => 'kitchen',
        OrderPrintStation.bar => 'bar',
        OrderPrintStation.cashier => 'cashier',
      };

  String get label => switch (this) {
        OrderPrintStation.kitchen => 'Cozinha',
        OrderPrintStation.bar => 'Copa',
        OrderPrintStation.cashier => 'Caixa',
      };

  static OrderPrintStation parse(Object? value) {
    return switch (value) {
      'bar' => OrderPrintStation.bar,
      'cashier' => OrderPrintStation.cashier,
      _ => OrderPrintStation.kitchen,
    };
  }
}

class OrderItemSummary {
  const OrderItemSummary({
    required this.id,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.printStation,
    this.catalogProductId,
    this.catalogProductOptionId,
    this.optionLabel,
    this.addons = const [],
  });

  final String id;
  final String productName;
  final int quantity;
  final String unitPrice;
  final String totalPrice;

  /// Estação de impressão gravada no item na criação do pedido
  /// (order_items.print_station).
  final OrderPrintStation printStation;
  final String? catalogProductId;
  final String? catalogProductOptionId;
  final String? optionLabel;

  /// Snapshot dos acompanhamentos do item (order_items.addons).
  final List<Map<String, dynamic>> addons;

  factory OrderItemSummary.fromMap(Map<String, dynamic> map) {
    return OrderItemSummary(
      id: map['id'] as String,
      productName: map['product_name'] as String,
      quantity: map['quantity'] as int,
      unitPrice: map['unit_price'].toString(),
      totalPrice: map['total_price'].toString(),
      printStation: OrderPrintStation.parse(map['print_station']),
      catalogProductId: map['catalog_product_id'] as String?,
      catalogProductOptionId: map['catalog_product_option_id'] as String?,
      optionLabel: map['option_label'] as String?,
      addons: map['addons'] is List
          ? (map['addons'] as List)
              .whereType<Map>()
              .map((value) => Map<String, dynamic>.from(value))
              .toList(growable: false)
          : const [],
    );
  }
}

class OrderTransactionSummary {
  const OrderTransactionSummary({
    required this.id,
    required this.provider,
    required this.status,
    required this.amount,
    this.paidAt,
    this.refundedAt,
  });

  final String id;
  final String provider;
  final String status;
  final String amount;
  final DateTime? paidAt;
  final DateTime? refundedAt;

  factory OrderTransactionSummary.fromMap(Map<String, dynamic> map) {
    return OrderTransactionSummary(
      id: map['id'] as String,
      provider: map['provider'] as String,
      status: map['status'] as String,
      amount: map['amount'].toString(),
      paidAt: map['paid_at'] == null
          ? null
          : DateTime.tryParse(map['paid_at'].toString()),
      refundedAt: map['refunded_at'] == null
          ? null
          : DateTime.tryParse(map['refunded_at'].toString()),
    );
  }
}

class SambaOrder {
  const SambaOrder({
    required this.id,
    required this.campaignId,
    required this.customerName,
    required this.customerEmail,
    required this.customerPhone,
    required this.status,
    required this.grossAmount,
    required this.createdAt,
    this.paidAt,
    this.items = const [],
    this.transactions = const [],
    this.channel = 'ticket',
    this.pickupCode,
    this.metadata = const <String, dynamic>{},
    this.tabId,
  });

  final String id;
  final String campaignId;
  final String customerName;
  final String customerEmail;
  final String customerPhone;
  final String status;
  final String grossAmount;
  final DateTime createdAt;
  final DateTime? paidAt;
  final List<OrderItemSummary> items;
  final List<OrderTransactionSummary> transactions;
  final String channel;
  final String? pickupCode;
  final Map<String, dynamic> metadata;

  /// Comanda da mesa a que o pedido pertence (orders.tab_id); nulo fora da
  /// comanda.
  final String? tabId;

  bool get isPaid => status == 'paid';

  /// Pedido enviado sem pagamento, aguardando o comerciante aceitar.
  bool get isPendingConfirmation => status == 'pending_confirmation';

  /// Pedido aceito pelo comerciante, ainda não pago.
  bool get isConfirmed => status == 'confirmed';

  /// A casa já aceitou o pedido (aceito ou pago).
  bool get isAccepted => isConfirmed || isPaid;

  /// Modo de pagamento com que o pedido nasceu (metadata.payment_mode);
  /// nulo em pedido anterior ao modo on_site.
  String? get paymentMode {
    final value = metadata['payment_mode'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// Pedido do modo sem pagamento online (pagamento no local).
  bool get isPayOnSite => paymentMode == 'on_site';

  bool get isOnSite => channel == 'on_site';

  /// Pedido somado à comanda de uma mesa (pago e entregue pela comanda, não
  /// pelo QR do pedido).
  bool get isInTab => tabId != null && tabId!.isNotEmpty;

  /// Itens do pedido que pertencem à [station] (order_items.print_station).
  /// A estação cashier (Caixa) imprime o pedido completo: devolve todos os itens.
  List<OrderItemSummary> itemsForStation(OrderPrintStation station) {
    if (station == OrderPrintStation.cashier) return items;
    return items
        .where((item) => item.printStation == station)
        .toList(growable: false);
  }

  /// Momento em que o pedido do bar foi entregue (metadata.delivered_at).
  DateTime? get deliveredAt {
    final value = metadata['delivered_at'];
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  bool get isDelivered => deliveredAt != null;

  /// Momento em que o pedido do bar foi marcado como pronto (metadata.ready_at).
  DateTime? get readyAt {
    final value = metadata['ready_at'];
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  bool get isReady => readyAt != null;

  /// Momento em que a comanda da cozinha foi impressa
  /// (metadata.kitchen_printed_at, gravado por fn_claim_bar_order_print).
  /// Mantido por compatibilidade com pedidos antigos; não decide o claim por
  /// estação.
  DateTime? get printedAt {
    final value = metadata['kitchen_printed_at'];
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  bool get isPrinted => printedAt != null;

  factory SambaOrder.fromMap(Map<String, dynamic> map) {
    return SambaOrder(
      id: map['id'] as String,
      campaignId: (map['campaign_id'] as String?) ?? '',
      customerName: (map['customer_name'] as String?) ?? '',
      customerEmail: (map['customer_email'] as String?) ?? '',
      customerPhone: (map['customer_phone'] as String?) ?? '',
      status: map['status'] as String,
      grossAmount: map['gross_amount'].toString(),
      createdAt: DateTime.parse(map['created_at'].toString()),
      paidAt: map['paid_at'] == null
          ? null
          : DateTime.tryParse(map['paid_at'].toString()),
      items: _embedAsMapList(map['order_items'])
          .map(OrderItemSummary.fromMap)
          .toList(growable: false),
      transactions: _embedAsMapList(map['payment_transactions'])
          .map(OrderTransactionSummary.fromMap)
          .toList(growable: false),
      channel: (map['channel'] as String?) ?? 'ticket',
      pickupCode: map['pickup_code'] as String?,
      metadata: _metadataAsMap(map['metadata']),
      tabId: map['tab_id'] as String?,
    );
  }
}