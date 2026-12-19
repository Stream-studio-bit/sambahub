// lib/core/services/kitchen_print_service.dart
//
// CHANGELOG
// 2026-11-04: Criado (impressão da comanda da cozinha pelo Dashboard). Ponto
// de entrada único da impressão: escolhe, em tempo de compilação, a
// implementação do navegador (kitchen_print_service_web.dart, com
// dart:js_interop) ou a vazia das demais plataformas
// (kitchen_print_service_stub.dart). Quem usa só importa este arquivo:
// - kitchenPrintSupported: true na web.
// - printKitchenDocument(html): imprime o documento HTML e devolve true se o
//   comando de impressão foi enviado ao navegador (o navegador não informa se
//   a impressora realmente imprimiu).

export 'kitchen_print_service_stub.dart'
    if (dart.library.js_interop) 'kitchen_print_service_web.dart';