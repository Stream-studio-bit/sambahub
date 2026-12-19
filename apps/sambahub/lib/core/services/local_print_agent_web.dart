// lib/core/services/local_print_agent_web.dart
//
// CHANGELOG
// 2026-11-30: Criado. Cliente do serviço local de impressão do SambaTicket
// (programa Windows em 127.0.0.1:47631) para o navegador.
// - Usa fetch() direto via dart:js_interop, sem pacotes: o pacote http não
//   deixa informar targetAddressSpace. Cada chamada leva
//   targetAddressSpace: 'loopback', que o Chrome exige para uma página https
//   falar com http://127.0.0.1 (Local Network Access).
// - Permissão: o Chrome pede a permissão loopback-network UMA vez (por
//   perfil) e só aceita o pedido disparado por um clique. Por isso
//   checkLocalPrintAgent() consulta navigator.permissions antes: com
//   'prompt' e sem userInitiated não chama a rede (devolve permissionNeeded);
//   com 'denied' devolve permissionDenied; com 'granted' (ou se o navegador
//   não informa a permissão) consulta GET /health. O envio da comanda
//   (printViaLocalAgent) nunca dispara o pedido de permissão: sem 'granted'
//   falha na hora com permission_needed e o chamador usa o window.print().
// - Prazos: /health 8 s; /print 25 s (o serviço espera até 20 s pelo spooler).
// - Nunca lança exceção: erros viram LocalPrintAgentStatus.unreachable ou
//   LocalPrintResult.failure, com o texto técnico para o suporte.
// - downloadLocalPrintInstaller(): cria um link temporário com o atributo
//   download e clica nele (o navegador salva o arquivo; o tenant dá duplo
//   clique para instalar).

import 'dart:convert';
import 'dart:js_interop';

import 'local_print_agent_models.dart';

const bool localPrintAgentSupported = true;

// ---------------------------------------------------------------------------
// Interop com o navegador
// ---------------------------------------------------------------------------

@JS('fetch')
external JSPromise<_FetchResponse> _fetch(String url, JSObject init);

@JS('AbortSignal.timeout')
external JSObject _abortAfter(int milliseconds);

@JS('navigator')
external _Navigator get _navigator;

@JS('document')
external _Document get _document;

extension type _FetchResponse._(JSObject _) implements JSObject {
  external int get status;
  external JSPromise<JSAny?> json();
}

extension type _Navigator._(JSObject _) implements JSObject {
  external _Permissions? get permissions;
}

extension type _Permissions._(JSObject _) implements JSObject {
  external JSPromise<_PermissionStatus> query(JSObject descriptor);
}

extension type _PermissionStatus._(JSObject _) implements JSObject {
  external String get state;
}

extension type _Document._(JSObject _) implements JSObject {
  @JS('createElement')
  external _Anchor createAnchor(String tag);
  external _Body? get body;
}

extension type _Body._(JSObject _) implements JSObject {
  external void appendChild(_Anchor child);
}

extension type _Anchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
  external void remove();
}

// ---------------------------------------------------------------------------
// Ajudantes
// ---------------------------------------------------------------------------

/// Estado da permissão loopback-network (granted, prompt, denied) ou null se o
/// navegador não conhece essa permissão.
Future<String?> _loopbackPermission() async {
  try {
    final permissions = _navigator.permissions;
    if (permissions == null) return null;
    final descriptor =
        <String, Object?>{'name': 'loopback-network'}.jsify() as JSObject;
    final status = await permissions.query(descriptor).toDart;
    return status.state;
  } catch (_) {
    return null;
  }
}

JSObject _init({
  required String method,
  required int timeoutMs,
  String? body,
}) {
  final map = <String, Object?>{
    'method': method,
    'cache': 'no-store',
    'targetAddressSpace': 'loopback',
    'signal': _abortAfter(timeoutMs),
  };
  if (body != null) {
    map['headers'] = <String, Object?>{'Content-Type': 'application/json'};
    map['body'] = body;
  }
  return map.jsify() as JSObject;
}

Future<Map<Object?, Object?>?> _readJson(_FetchResponse response) async {
  try {
    final value = (await response.json().toDart).dartify();
    return value is Map ? value : null;
  } catch (_) {
    return null;
  }
}

List<LocalPrintStationStatus> _stationsFrom(Object? raw) {
  if (raw is! List) return const [];
  final result = <LocalPrintStationStatus>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final station = item['station'];
    final printer = item['printer'];
    if (station is! String || printer is! String) continue;
    final state = item['state'];
    result.add(LocalPrintStationStatus(
      station: station,
      printer: printer,
      available: item['available'] == true,
      state: state is String ? state : 'unknown',
    ));
  }
  return result;
}

String _describe(Object error) {
  final text = error.toString();
  return text.length > 160 ? text.substring(0, 160) : text;
}

// ---------------------------------------------------------------------------
// API pública
// ---------------------------------------------------------------------------

/// Verifica o serviço local (GET /health). Com [userInitiated] verdadeiro (um
/// clique do usuário) o Chrome pode mostrar o pedido de permissão.
Future<LocalPrintAgentStatus> checkLocalPrintAgent({
  bool userInitiated = false,
}) async {
  final permission = await _loopbackPermission();

  if (permission == 'denied') {
    return LocalPrintAgentStatus(
      state: LocalPrintAgentState.permissionDenied,
      permission: permission,
    );
  }
  if (permission == 'prompt' && !userInitiated) {
    return LocalPrintAgentStatus(
      state: LocalPrintAgentState.permissionNeeded,
      permission: permission,
    );
  }

  try {
    final response = await _fetch(
      '$localPrintAgentBaseUrl/health',
      _init(method: 'GET', timeoutMs: 8000),
    ).toDart;
    final data = await _readJson(response);

    if (response.status != 200 || data == null || data['ok'] != true) {
      return LocalPrintAgentStatus(
        state: LocalPrintAgentState.unreachable,
        permission: permission,
        error: 'Resposta inesperada do serviço (HTTP ${response.status}).',
      );
    }

    final version = data['version'];
    return LocalPrintAgentStatus(
      state: LocalPrintAgentState.ready,
      version: version is String ? version : null,
      stations: _stationsFrom(data['stations']),
      permission: permission,
    );
  } catch (error) {
    // Depois de um pedido recusado pelo usuário a permissão passa a 'denied'.
    final after = await _loopbackPermission();
    if (after == 'denied') {
      return LocalPrintAgentStatus(
        state: LocalPrintAgentState.permissionDenied,
        permission: after,
      );
    }
    return LocalPrintAgentStatus(
      state: LocalPrintAgentState.unreachable,
      permission: after ?? permission,
      error: _describe(error),
    );
  }
}

/// Envia a comanda ao serviço local (POST /print). Nunca lança.
Future<LocalPrintResult> printViaLocalAgent(LocalPrintJob job) async {
  final permission = await _loopbackPermission();
  if (permission == 'denied' || permission == 'prompt') {
    return LocalPrintResult.failure(
      error: 'permission_needed',
      message: permission == 'denied'
          ? 'O Chrome bloqueou o acesso à impressora local.'
          : 'O Chrome ainda não liberou o acesso à impressora local.',
    );
  }

  try {
    final response = await _fetch(
      '$localPrintAgentBaseUrl/print',
      _init(method: 'POST', timeoutMs: 25000, body: jsonEncode(job.toJson())),
    ).toDart;
    final data = await _readJson(response);

    if (response.status == 200 && data != null && data['ok'] == true) {
      return LocalPrintResult.ok(duplicate: data['duplicate'] == true);
    }

    final code = data?['error'];
    final message = data?['message'];
    return LocalPrintResult.failure(
      error: code is String ? code : 'http_${response.status}',
      message: message is String
          ? message
          : 'Resposta inesperada do serviço (HTTP ${response.status}).',
    );
  } catch (error) {
    return LocalPrintResult.failure(
      error: 'agent_unreachable',
      message: 'Não foi possível falar com o serviço local: ${_describe(error)}',
    );
  }
}

/// Baixa o instalador (SambaTicket Impressão.exe) pelo navegador.
void downloadLocalPrintInstaller() {
  final body = _document.body;
  if (body == null) return;

  final anchor = _document.createAnchor('a');
  anchor.href = localPrintInstallerPath;
  anchor.download = localPrintInstallerFileName;
  body.appendChild(anchor);
  anchor.click();
  anchor.remove();
}