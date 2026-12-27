/// Macht aus den Rohpunkten der Erkennung (ML Kit auf Android, MediaPipe im Browser) das, womit der Trainer rechnet.
library;

import 'dart:ui';

import 'trainer.dart';

/// Ein erkannter Punkt im Bild, y nach unten. [z] ist kleiner, je näher er an der Kamera ist. [sicher] von 0 bis 1.
typedef Roh = ({double x, double y, double z, double sicher});

/// Größer als 0: Die linke Seite ist näher an der Kamera und besser zu sehen.
double naehe(Map<P, Roh> r) {
  double wert(List<P> l) => l.fold(0, (s, t) => s + (r[t]?.sicher ?? 0));
  double tiefe(P t) => r[t]?.z ?? 0;
  const links = [P.schulterL, P.ellL, P.huefteL, P.knieL, P.fussL], rechts = [P.schulterR, P.ellR, P.huefteR, P.knieR, P.fussR];
  final s = r[P.schulterL], h = r[P.huefteL];
  final rumpf = s == null || h == null ? 1.0 : (Offset(s.x, s.y) - Offset(h.x, h.y)).distance.clamp(1.0, 1e6);
  final z = (tiefe(P.schulterR) + tiefe(P.huefteR) - tiefe(P.schulterL) - tiefe(P.huefteL)) / rumpf;
  return wert(links) - wert(rechts) + z.clamp(-1.5, 1.5);
}

/// Nur Punkte, bei denen sich die Erkennung sicher ist und die im Bild liegen: Was abgeschnitten ist, rät sie nur.
/// null, wenn Schulter und Hüfte nicht klar zu sehen sind. Sonst hält sie auch mal einen Stuhl für einen Menschen.
/// y zeigt danach nach oben.
Punkte? sichere(Map<P, Roh> r, Size bild, {bool links = true}) {
  final s = r[links ? P.schulterL : P.schulterR], h = r[links ? P.huefteL : P.huefteR];
  if (s == null || h == null || s.sicher + h.sicher < 1.5) return null;
  if ((Offset(s.x, s.y) - Offset(h.x, h.y)).distance < bild.shortestSide * .07) return null;
  return {
    for (final MapEntry(:key, value: m) in r.entries)
      if (m.sicher > .5 && (Offset.zero & bild).contains(Offset(m.x, m.y))) key: Offset(m.x, -m.y),
  };
}

/// Merkt sich über mehrere Bilder, welche Körperseite zur Kamera zeigt.
class Seite {
  double _wert = 0;
  bool links = true;
  void sieh(Map<P, Roh> r) {
    _wert = _wert * .8 + naehe(r) * .2;
    if (_wert.abs() > .15) links = _wert > 0; // nicht bei jedem Bild hin und her
  }
}
