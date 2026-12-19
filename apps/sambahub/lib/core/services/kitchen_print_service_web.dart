// lib/core/services/kitchen_print_service_web.dart
//
// CHANGELOG
// 2026-11-04: Criado (impressão da comanda da cozinha pelo Dashboard).
// Imprime um documento HTML pelo navegador, sem abrir janela nova:
// - Cria um iframe invisível com o HTML (srcdoc), espera o carregamento e chama
//   window.print() do iframe. Só a comanda é impressa, não a página do app (o
//   Flutter Web desenha em canvas, que sairia ruim no papel). O iframe é
//   removido depois de 2 minutos.
// - Fila: comandas são impressas uma de cada vez (o window.print() espera o
//   diálogo ou a impressão silenciosa terminar), com uma pausa curta entre
//   elas, para vários pedidos seguidos não se atropelarem.
// - Impressão sem diálogo: depende do navegador do computador do bar (Chrome
//   aberto com --kiosk-printing e a térmica como impressora padrão). No Android
//   o sistema sempre mostra a janela de impressão.
// - Usa dart:js_interop (tipos de extensão), sem pacotes extras. Devolve true se
//   o comando de impressão foi enviado; o navegador não informa se a impressora
//   imprimiu.

import 'dart:async';
import 'dart:js_interop';

const bool kitchenPrintSupported = true;

@JS('document')
external _Document get _document;

extension type _Document._(JSObject _) implements JSObject {
  external _Element createElement(String tag);
  external _Element? get body;
}

extension type _Element._(JSObject _) implements JSObject {
  external _Style get style;
  external set srcdoc(String value);
  external _Window? get contentWindow;
  external void appendChild(_Element child);
  external void remove();
  external void addEventListener(String type, JSFunction listener);
}

extension type _Style._(JSObject _) implements JSObject {
  external set position(String value);
  external set width(String value);
  external set height(String value);
  external set border(String value);
  external set right(String value);
  external set bottom(String value);
}

extension type _Window._(JSObject _) implements JSObject {
  external void focus();
  external void print();
}

Future<bool> _lastJob = Future<bool>.value(true);

/// Imprime o documento [html]. Os pedidos são enfileirados e impressos em ordem.
Future<bool> printKitchenDocument(String html) {
  final job = _lastJob.then((_) => _print(html));
  _lastJob = job;
  return job;
}

Future<bool> _print(String html) async {
  try {
    final body = _document.body;
    if (body == null) return false;

    final frame = _document.createElement('iframe');
    frame.style.position = 'fixed';
    frame.style.right = '0';
    frame.style.bottom = '0';
    frame.style.width = '0';
    frame.style.height = '0';
    frame.style.border = '0';

    final loaded = Completer<bool>();
    frame.addEventListener(
      'load',
      (() {
        if (loaded.isCompleted) return;
        try {
          final window = frame.contentWindow;
          if (window == null) {
            loaded.complete(false);
            return;
          }
          window.focus();
          window.print();
          loaded.complete(true);
        } catch (_) {
          loaded.complete(false);
        }
      }).toJS,
    );

    frame.srcdoc = html;
    body.appendChild(frame);

    final sent = await loaded.future
        .timeout(const Duration(seconds: 15), onTimeout: () => false);
    Timer(const Duration(minutes: 2), () => frame.remove());

    // Pausa curta para a próxima comanda não atropelar esta.
    await Future<void>.delayed(const Duration(milliseconds: 800));
    return sent;
  } catch (_) {
    return false;
  }
}