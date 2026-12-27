import 'package:flutter_test/flutter_test.dart';
import 'package:strichfit/dehnen.dart';
import 'package:strichfit/kalorien.dart';
import 'package:strichfit/plan.dart';
import 'package:strichfit/texte.dart';
import 'package:strichfit/uebungen.dart';

void main() {
  test('Spagat: kein Schritt unter zwei Wochen, nie zwei Tage hintereinander', () {
    var d = const Dehnstand(ziel: Dehnziel.spagat);
    final auf = <int>[1000];
    for (var tag = 1000; tag < 1400; tag++) {
      if (!d.spagatDran(tag)) continue;
      expect(d.letzte == 0 || tag - d.letzte >= 2, isTrue);
      final n = d.nach(Dehnziel.spagat, Gefuehl.locker, tag, schritte);
      expect(n.schritt - d.schritt, inInclusiveRange(0, 1));
      if (n.schritt > d.schritt) auf.add(tag);
      d = n;
    }
    expect(d.schritt, schritte);
    expect(auf.length, schritte);
    for (var i = 1; i < auf.length; i++) {
      expect(auf[i] - auf[i - 1], greaterThanOrEqualTo(schrittTage));
    }
    expect(auf.last - auf.first, greaterThanOrEqualTo(70)); // die versprochenen 10 Wochen
  });

  test('Nur wenn es locker war, geht es weiter. Abgebrochene Einheiten zählen nicht', () {
    for (final (g, voll) in [(Gefuehl.zieht, true), (Gefuehl.locker, false)]) {
      var d = const Dehnstand(ziel: Dehnziel.spagat);
      for (var tag = 1000; tag < 1200; tag += 2) {
        d = d.nach(Dehnziel.spagat, g, tag, schritte, voll: voll);
      }
      expect(d.schritt, 1);
    }
  });

  test('Schmerzen: drei Tage Pause und ein Schritt zurück', () {
    const d = Dehnstand(ziel: Dehnziel.spagat, schritt: 4, gut: 5, seit: 990, letzte: 998);
    final n = d.nach(Dehnziel.spagat, Gefuehl.schmerz, 1000, schritte);
    expect((n.schritt, n.gut, n.seit), (3, 0, 1000));
    expect([for (var t = 1000; t < 1006; t++) n.pausiert(t)], [true, true, true, false, false, false]);
    expect(n.spagatDran(1002), isFalse);
    expect(n.spagatDran(1003), isTrue);
    final l = d.nach(Dehnziel.locker, Gefuehl.schmerz, 1000, schritte);
    expect((l.schritt, l.pausiert(1002)), (4, true));
    expect(const Dehnstand().nach(Dehnziel.spagat, Gefuehl.schmerz, 5, schritte).schritt, 1);
  });

  test('Grenzen: krank kein Spagat, ab 60 nur bis zum halben', () {
    expect(hoechsterSchritt(const Profil(vorsicht: true)), 0);
    expect(hoechsterSchritt(const Profil(alter: 60)), 3);
    expect(hoechsterSchritt(const Profil()), schritte);
    for (var n = 1; n <= 3; n++) {
      expect(dehnEinheit(Dehnziel.spagat, n).any((a) => a.u.id.startsWith('spagat')), isFalse);
    }
    var d = const Dehnstand(ziel: Dehnziel.spagat);
    for (var tag = 1000; tag < 1300; tag += 2) {
      d = d.nach(Dehnziel.spagat, Gefuehl.locker, tag, 3);
    }
    expect(d.schritt, 3);
  });

  test('Einheiten: erst aufwärmen, beide Seiten gleich oft, nicht zu lang', () {
    const seiten = {'hueftdehn', 'halbspagat', 'spagathoch', 'spagattief', 'spagat'};
    for (final z in Dehnziel.values) {
      for (var n = 1; n <= schritte; n++) {
        final l = dehnEinheit(z, n);
        expect(l.first.u.muskeln, contains(Muskel.ausdauer));
        for (final a in l) {
          if (seiten.contains(a.u.id)) expect(a.saetze.isEven, isTrue, reason: a.u.id);
          if (a.u.halten) expect(a.menge, inInclusiveRange(10, 30));
        }
        expect(l.fold(0.0, (s, a) => s + a.saetze * (a.menge * (a.u.halten ? 1 : a.u.sekunden) + dehnPause)) / 60, inInclusiveRange(5, 11));
        expect(texte, contains('ds_$n'));
      }
    }
    for (final g in Gefuehl.values) {
      expect(texte, contains('dg_${g.name}'));
    }
    // Der Spagat kommt nie von selbst in den normalen Plan.
    for (final u in alleUebungen.where((u) => u.eigen)) {
      expect(passt(u, const Profil(niveau: 3)), isFalse);
    }
  });
}
