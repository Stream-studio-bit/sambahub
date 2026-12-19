// lib/core/services/kitchen_print_service_stub.dart
//
// CHANGELOG
// 2026-11-04: Criado. Implementação vazia para plataformas sem navegador
// (Android/iOS/desktop nativos): a impressão da comanda só existe na versão
// web do app. Ver kitchen_print_service.dart.

const bool kitchenPrintSupported = false;

Future<bool> printKitchenDocument(String html) async => false;