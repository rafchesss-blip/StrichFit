// Malt das App-Symbol:  flutter test tool/symbol_test.dart
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:strichfit/figur.dart';
import 'package:strichfit/uebungen.dart';

Future<void> male(String pfad, int groesse, {required bool grund, required double anteil, bool eckig = false}) async {
  final r = PictureRecorder(), c = Canvas(r), g = groesse.toDouble();
  if (grund) {
    if (!eckig) c.clipRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, g, g), Radius.circular(g * .2)));
    c.drawRect(Rect.fromLTWH(0, 0, g, g), fuell(tartan));
  }
  final k = g * anteil;
  c.translate((g - k) / 2, (g - k) / 2);
  Figur(uebung('ausfall'), .5, dunkel: true).paint(c, Size(k, k));
  final b = await (await r.endRecording().toImage(groesse, groesse)).toByteData(format: ImageByteFormat.png);
  File(pfad).writeAsBytesSync(b!.buffer.asUint8List());
}

void main() => test('Symbol', () async {
      for (final (n, f) in [('mdpi', 1.0), ('hdpi', 1.5), ('xhdpi', 2.0), ('xxhdpi', 3.0), ('xxxhdpi', 4.0)]) {
        final o = 'android/app/src/main/res/mipmap-$n';
        await male('$o/ic_launcher.png', (48 * f).round(), grund: true, anteil: .8);
        await male('$o/ic_launcher_foreground.png', (108 * f).round(), grund: false, anteil: .56);
      }
      for (final g in [180, 192, 512]) {
        await male('web/icons/icon-$g.png', g, grund: true, anteil: .72, eckig: true); // iOS rundet selbst
      }
    });
