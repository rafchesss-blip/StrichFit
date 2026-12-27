/// Kamera und Posenerkennung im Browser. Die Arbeit macht web/strich.js mit MediaPipe, alles auf dem Gerät.
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

import 'pose.dart';
import 'trainer.dart';

@JS('strich.kameraAn')
external JSPromise<JSBoolean> _an(int nr, JSFunction bild);
@JS('strich.kameraAus')
external void _aus(int nr);
@JS('strich.vorschau')
external JSObject _video();

/// Nummern der Punkte bei MediaPipe
const _nummern = {
  P.nase: 0,
  P.schulterL: 11, P.schulterR: 12, P.ellL: 13, P.ellR: 14, P.handL: 15, P.handR: 16,
  P.huefteL: 23, P.huefteR: 24, P.knieL: 25, P.knieR: 26, P.fussL: 27, P.fussR: 28,
};

bool _angemeldet = false;
int _zaehler = 0;

class Auge extends ChangeNotifier {
  final int _nr = ++_zaehler;
  Punkte? punkte; // null: niemand sicher zu sehen
  final _seite = Seite();
  int bilder = 0; // zählt jedes ausgewertete Bild
  Size groesse = const Size(3, 4);
  bool _zu = false, bereit = false;
  bool get links => _seite.links;

  Widget vorschau(Widget darauf) => Stack(fit: StackFit.expand, children: [const IgnorePointer(child: HtmlElementView(viewType: 'kamera')), darauf]);

  /// false: keine Kamera oder nicht erlaubt
  Future<bool> oeffne() async {
    if (!_angemeldet) {
      _angemeldet = true;
      ui_web.platformViewRegistry.registerViewFactory('kamera', (int _) => _video());
    }
    try {
      final ok = (await _an(_nr, _bild.toJS).toDart).toDart;
      if (_zu) return false;
      bereit = ok;
      notifyListeners();
      return ok;
    } on Object catch (e) {
      debugPrint('Kamera: $e');
      return false;
    }
  }

  /// [werte]: je Punkt x, y, z, Sicherheit, alles von 0 bis 1. null: niemand da
  void _bild(JSFloat32Array? werte, double breit, double hoch) {
    if (_zu) return;
    groesse = Size(breit, hoch);
    final w = werte?.toDart;
    if (w == null) {
      punkte = null;
    } else {
      final r = {
        for (final MapEntry(:key, value: n) in _nummern.entries) key: (x: w[n * 4] * breit, y: w[n * 4 + 1] * hoch, z: w[n * 4 + 2] * breit, sicher: w[n * 4 + 3].toDouble()),
      };
      _seite.sieh(r);
      punkte = sichere(r, groesse, links: links);
    }
    bilder++;
    notifyListeners();
  }

  @override
  void dispose() {
    _zu = true;
    _aus(_nr);
    super.dispose();
  }
}
