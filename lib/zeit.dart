/// Schlägt vor, wann man am besten trainiert.
///
/// Für Muskeln und Kraft macht die Uhrzeit nach heutigem Stand kaum einen Unterschied (Grgic 2019, Bruggisser 2023), abends ist
/// man nur etwas stärker. Wichtiger: nicht mit vollem Magen (1 bis 2 Stunden nach einer normalen Mahlzeit) und nicht hart in der
/// letzten Stunde vor dem Schlafen (Stutz 2019). Und möglichst immer zur gleichen Zeit, damit es zur Gewohnheit wird.
library;

import 'dart:math';

import 'plan.dart';

/// Zeitfenster, in denen man Zeit haben kann, in Stunden
const fenster = [(6, 9), (9, 12), (12, 15), (15, 18), (18, 21), (21, 23)];

class Tageszeiten {
  final List<int> essen; // Frühstück, Mittag, Abend in Minuten seit Mitternacht, -1: fällt aus
  final int schlafen; // Minuten, nach Mitternacht über 1440
  final Set<int> woche, ende; // Fenster Montag bis Freitag und am Wochenende
  const Tageszeiten({this.essen = const [450, 750, 1110], this.schlafen = 1380, this.woche = const {3, 4}, this.ende = const {1, 3}});
}

class Vorschlag {
  final int minute;
  final bool passt; // false: Es ging nur mit zu wenig Abstand zu Essen oder Schlaf
  const Vorschlag(this.minute, this.passt);
}

const einheitDauer = 30;

/// Minuten Abstand nach dem Essen
int abstandEssen(Art a) => a == Art.leicht ? 60 : 120;

/// null: keine Zeit angegeben
Vorschlag? besteZeit(Tageszeiten z, {required bool wochenende, Art art = Art.schwer}) {
  Vorschlag? beste;
  var punkte = -1e9;
  for (final f in wochenende ? z.ende : z.woche) {
    final (von, bis) = fenster[f];
    for (var m = von * 60; m + einheitDauer <= bis * 60; m += 15) {
      var gut = true;
      var p = 0.0;
      for (final e in z.essen) {
        if (e < 0) continue;
        final seit = m - e;
        if (seit > -einheitDauer - 15 && seit < abstandEssen(art)) {
          gut = false;
          p -= 100 + (abstandEssen(art) - max(0, seit));
        }
      }
      final vorSchlaf = z.schlafen - m - einheitDauer;
      if (vorSchlaf < 60) {
        gut = false;
        p -= 300 - vorSchlaf;
      }
      p -= (m - 17 * 60).abs() / 60; // nur ein kleiner Vorteil am späten Nachmittag
      if (p > punkte) {
        punkte = p;
        beste = Vorschlag(m, gut);
      }
    }
  }
  return beste;
}

String uhr(int minute) => '${minute ~/ 60 % 24}:${(minute % 60).toString().padLeft(2, '0')}';
