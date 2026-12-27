/// Dehnen: entweder locker, oder in sechs kleinen Schritten bis zum Spagat.
///
/// Vorsichtig mit Absicht: Ein Schritt dauert mindestens zwei Wochen und sechs Einheiten, es geht nur weiter, wenn es sich locker anfühlt,
/// zwischen zwei Spagat-Tagen liegt immer ein Tag Abstand, und nach Schmerzen gibt es Pause und einen Schritt zurück.
library;

import 'dart:math';

import 'kalorien.dart';
import 'plan.dart';
import 'uebungen.dart';

enum Dehnziel { locker, spagat }

enum Gefuehl { locker, zieht, schmerz }

const schritte = 6, schrittEinheiten = 6, schrittTage = 14, pauseTage = 3, dehnPause = 12;

class Dehnstand {
  final Dehnziel ziel;
  final int schritt; // 1 bis 6
  final int gut; // ganze Einheiten ohne Schmerzen in diesem Schritt
  final int seit, letzte; // Tag, an dem der Schritt anfing, und letzter Spagat-Tag. 0: noch nie
  final int pauseBis; // ab diesem Tag darf wieder gedehnt werden
  const Dehnstand({this.ziel = Dehnziel.locker, this.schritt = 1, this.gut = 0, this.seit = 0, this.letzte = 0, this.pauseBis = 0});

  Dehnstand mit({Dehnziel? ziel, int? schritt, int? gut, int? seit, int? letzte, int? pauseBis}) => Dehnstand(
      ziel: ziel ?? this.ziel, schritt: schritt ?? this.schritt, gut: gut ?? this.gut, seit: seit ?? this.seit, letzte: letzte ?? this.letzte, pauseBis: pauseBis ?? this.pauseBis);

  bool pausiert(int tag) => tag < pauseBis;

  /// Nicht zwei Tage hintereinander
  bool spagatDran(int tag) => !pausiert(tag) && (letzte == 0 || tag - letzte >= 2);

  int nochEinheiten() => max(0, schrittEinheiten - gut);
  int nochTage(int tag) => seit == 0 ? schrittTage : max(0, schrittTage - (tag - seit));

  /// Der Stand nach einer Einheit. [voll]: nichts übersprungen
  Dehnstand nach(Dehnziel was, Gefuehl g, int tag, int hoechstens, {bool voll = true}) {
    final spagat = was == Dehnziel.spagat;
    if (g == Gefuehl.schmerz) {
      return mit(pauseBis: tag + pauseTage, schritt: spagat ? max(1, schritt - 1) : null, gut: 0, seit: spagat ? tag : null, letzte: spagat ? tag : null);
    }
    if (!spagat) return this;
    final n = mit(gut: gut + (voll ? 1 : 0), seit: seit == 0 ? tag : null, letzte: tag);
    if (voll && g == Gefuehl.locker && schritt < hoechstens && n.nochEinheiten() == 0 && n.nochTage(tag) == 0) return n.mit(schritt: schritt + 1, gut: 0, seit: tag);
    return n;
  }
}

/// Wie weit jemand gehen darf. 0: kein Spagat
int hoechsterSchritt(Profil p) => p.vorsicht ? 0 : p.sanft ? 3 : schritte;

/// Erst aufwärmen, dann dehnen. Übungen, bei denen die Seite wechselt, haben eine gerade Zahl von Sätzen.
List<Aufgabe> dehnEinheit(Dehnziel z, int schritt) => [
      for (final (id, saetze, menge) in [
        ('marsch', 2, 30),
        if (z == Dehnziel.locker) ...[('armhoch', 1, 10), ('seitneige', 1, 10), ('hueftdehn', 2, 25), ('beindehn', 2, 25), ('kobra', 1, 20), ('kind', 1, 30)] else ...[
          ('hueftdehn', schritt < 4 ? 4 : 2, const [20, 25, 30, 30, 30, 30][schritt - 1]),
          if (schritt < 4) ('beindehn', 2, schritt == 1 ? 25 : 30),
          if (schritt == 1) ('kniebrust', 2, 25),
          if (schritt > 1) ('halbspagat', schritt < 5 ? 4 : 2, schritt == 2 ? 20 : 30),
          if (schritt == 4) ('spagathoch', 4, 15),
          if (schritt == 5) ('spagattief', 4, 20),
          if (schritt == 6) ('spagat', 4, 20),
          ('kind', 1, 30),
        ],
      ])
        Aufgabe(uebung(id), saetze, menge)
    ];
