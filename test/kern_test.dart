import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:strichfit/kalorien.dart';
import 'package:strichfit/plan.dart';
import 'package:strichfit/trainer.dart';
import 'package:strichfit/uebungen.dart';
import 'package:strichfit/zeit.dart';

void main() {
  test('Figuren: nichts im Boden, Hände und Füße erreichbar, keine Sprünge', () {
    for (final u in alleUebungen) {
      Koerper? vor;
      for (var i = 0; i <= 200; i++) {
        final p = u.bei(i / 100), k = Koerper(p, u.vorne);
        for (final (n, o) in [('Hand', k.handN), ('Hand F', k.handF), ('Fuß', k.fussN), ('Fuß F', k.fussF), ('Knie', k.knieN), ('Knie F', k.knieF), ('Ell', k.ellN), ('Ell F', k.ellF), ('Zeh', k.zehN), ('Kopf', k.kopf - const Offset(0, 8))]) {
          expect(o.dy, greaterThan(-5), reason: '${u.id} $n bei $i');
        }
        expect((k.handN - p.handN).distance, lessThan(3), reason: '${u.id} Hand zu weit bei $i');
        expect((k.handF - p.handF).distance, lessThan(3), reason: '${u.id} Hand F zu weit bei $i');
        expect((k.fussN - p.fussN).distance, lessThan(3), reason: '${u.id} Fuß zu weit bei $i');
        expect((k.fussF - p.fussF).distance, lessThan(3), reason: '${u.id} Fuß F zu weit bei $i');
        if (vor != null) {
          for (final (a, b) in [(vor.ellN, k.ellN), (vor.knieN, k.knieN), (vor.knieF, k.knieF), (vor.handN, k.handN)]) {
            expect((a - b).distance, lessThan(12), reason: '${u.id} springt bei $i');
          }
        }
        vor = k;
      }
    }
  });

  test('Kalorien: über alle Menschen nie unter der Grenze, nie zu schnell', () {
    var mitDiaet = 0;
    for (final g in Geschlecht.values) {
      for (final z in Ziel.values) {
        for (var alter = alterMin; alter <= alterMax; alter += 3) {
          for (var cm = groesseMin; cm <= groesseMax; cm += 10) {
            for (var kg = gewichtMin; kg <= gewichtMax; kg += 11) {
              for (final minus in [-10, 0, 3, 15, 60]) {
                for (final tage in [28, 84, 365]) {
                  for (final v in [false, true]) {
                    final p = Profil(alter: alter, groesse: cm, gewicht: kg, wunsch: kg - minus, tage: tage, proWoche: 6, niveau: 3, geschlecht: g, ziel: z, vorsicht: v);
                    final e = essen(p);
                    if (alter < 18 || v) {
                      expect((e.min, e.max, e.eiweissMin, e.fruehestens), (null, null, null, null));
                      expect(e.hinweise, contains(alter < 18 ? Hinweis.jung : Hinweis.vorsicht));
                      continue;
                    }
                    expect(e.min!, greaterThanOrEqualTo(g == Geschlecht.frau ? 1200 : 1500));
                    expect(e.min!, greaterThanOrEqualTo(grundumsatz(p) - 1));
                    expect(e.max!, greaterThan(e.min!));
                    expect(umsatz(p) - e.min!, lessThanOrEqualTo(501));
                    if (p.bmi < 18.5) expect(e.min!, greaterThanOrEqualTo(umsatz(p) - 1), reason: 'keine Diät bei Untergewicht');
                    if (e.fruehestens != null && z != Ziel.muskeln) {
                      mitDiaet++;
                      final weg = kg - max(p.wunsch, p.wunschMin);
                      expect(weg / e.fruehestens! * 7, lessThanOrEqualTo(.51));
                      expect(e.hinweise.contains(Hinweis.zuSchnell), e.fruehestens! > tage);
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
    expect(mitDiaet, greaterThan(1000));
  });

  test('Plan: passt zu Gerät und Niveau, nichts doppelt, wechselt, trainiert alles, Grenzen für die Menge', () {
    for (final z in Ziel.values) {
      for (var n = 1; n <= 3; n++) {
        for (final ger in [<Geraet>{}, {Geraet.hanteln}, {Geraet.band, Geraet.stuhl}, Geraet.values.toSet()]) {
          for (final fokus in [<Muskel>{}, {Muskel.bauch}, Muskel.values.toSet()]) {
            for (final (alter, v) in [(14, false), (30, false), (72, false), (30, true)]) {
              final p = Profil(alter: alter, ziel: z, niveau: n, geraete: ger, fokus: fokus, vorsicht: v, proWoche: 6);
              final dran = <Muskel>{};
              for (var k = 0; k < 12; k++) {
                for (final f in [-3, 0, 40]) {
                  final art = Art.values[(k + f + 3) % 3], l = einheit(k, p, fortschritt: f, art: art);
                  expect(l.length, inInclusiveRange(5, 8));
                  expect(l.map((a) => a.u.id).toSet().length, l.length);
                  for (final a in l) {
                    expect(passt(a.u, p), isTrue);
                    dran.addAll(a.u.muskeln);
                    expect(a.saetze, inInclusiveRange(2, 4));
                    expect(a.menge, a.u.halten ? inInclusiveRange(10, 60) : inInclusiveRange(5, max(20, a.u.basis)));
                    if (p.sanft || art == Art.leicht) expect(a.u.springt, isFalse);
                    if (art == Art.leicht) expect(a.u.schwer, 1);
                  }
                  expect(l.map((a) => a.u.id), isNot(einheit(k + 1, p, art: art).map((a) => a.u.id)));
                }
              }
              expect(dran, containsAll({for (final u in alleUebungen) if (passt(u, p)) u.muskeln.first}.difference({if (p.ziel != Ziel.abnehmen) Muskel.po, if (p.ziel != Ziel.muskeln) Muskel.arme})));
              final woche = [for (var d = 0; d < 14; d++) artAm(20000 + d, p, 20000)];
              expect(woche.where((a) => a != Art.leicht).length, v ? 0 : 2 * p.trainingstage);
              expect(woche, contains(Art.leicht));
              expect(woche.contains(Art.schwer), !v && alter < 65);
            }
          }
        }
      }
    }
    expect(einheit(0, const Profil(), aus: alleUebungen.map((u) => u.id).toSet()), isEmpty);
  });

  test('Beste Zeit: Abstand zu Essen und Schlaf, nur in der freien Zeit', () {
    expect(uhr(besteZeit(const Tageszeiten(), wochenende: false)!.minute), '17:00');
    for (final art in Art.values) {
      for (var f = 1; f < 64; f++) {
        for (var schlaf = 1200; schlaf <= 1620; schlaf += 60) {
          final wahl = {for (var i = 0; i < 6; i++) if (f >> i & 1 == 1) i};
          final z = Tageszeiten(woche: wahl, schlafen: schlaf), v = besteZeit(z, wochenende: false, art: art)!;
          expect(wahl.any((i) => v.minute >= fenster[i].$1 * 60 && v.minute + einheitDauer <= fenster[i].$2 * 60), isTrue);
          if (!v.passt) continue;
          expect(schlaf - v.minute - einheitDauer, greaterThanOrEqualTo(60));
          for (final e in z.essen) {
            expect(v.minute + einheitDauer < e || v.minute >= e + abstandEssen(art), isTrue);
          }
        }
      }
    }
    expect(besteZeit(const Tageszeiten(woche: {}), wochenende: false), isNull);
    expect(besteZeit(const Tageszeiten(woche: {4}, essen: [-1, 1020, 1170]), wochenende: false)!.passt, isFalse);
  });

  group('Trainer', () {
    var z = Random(4);
    setUp(() => z = Random(4));
    (Trainer, List<String>) macht(Uebung u, double sek, Punkte? Function(double t) person, {int ziel = 10, double wackeln = 3, bool links = true}) {
      final gesagt = <String>[], t = Trainer(u, ziel, gesagt.add);
      for (var s = 0.0; s < sek; s += .1) {
        t.sieh(person(s)?.map((k, v) => MapEntry(k, v * 3 + Offset((z.nextDouble() - .5) * 2 * wackeln, (z.nextDouble() - .5) * 2 * wackeln))), s, links: links);
      }
      return (t, gesagt);
    }

    Punkte figur(Uebung u, double s) => figurPunkte(u.bei(s / u.sekunden), u.vorne);

    for (final u in alleUebungen) {
      test('${u.id}: richtig gemacht wird gezählt und nicht getadelt', () {
        final (t, g) = macht(u, u.halten ? 24 : 4 + 11 * u.sekunden, (s) => figur(u, s), ziel: u.halten ? 20 : 10);
        expect(t.gemacht, greaterThanOrEqualTo(u.halten ? 20 : 9), reason: '$g');
        expect(g.where((x) => !x.startsWith('zahl_') && x != 'sehe' && x != 'noch_10'), isEmpty);
      });
      test('${u.id}: niemand im Bild, nichts wird gezählt', () {
        final (t, g) = macht(u, 120, (_) => null);
        expect(t.gemacht, 0);
        expect(g.toSet(), {'nicht_da'});
        expect(g.length, lessThan(9), reason: 'nicht nerven');
        expect(t.verloren, isTrue);
      });
      test('${u.id}: geht mittendrin weg, Zählung hält an und läuft danach weiter', () {
        final (t, g) = macht(u, 40, (s) => s < 8 ? figur(u, s) : null, ziel: 60);
        final stand = t.gemacht;
        expect(t.steht, isTrue);
        expect(t.gelaufen, lessThan(8 + t.gnade));
        expect(g, contains('nicht_da'));
        for (var s = 40.0; s < 60; s += .1) {
          t.sieh(figur(u, s), s);
        }
        expect(g, contains('wieder_da'));
        expect(t.gemacht, greaterThan(stand));
      });
    }

    final k = uebung('kniebeuge'), plank = uebung('plank'), wand = uebung('wandsitz');
    test('Schlechte Erkennung kostet beim Halten keine Zeit', () {
      for (final u in alleUebungen.where((u) => u.halten)) {
        // Ein Drittel der Bilder fehlt ganz, dazu starkes Wackeln
        final aus = Random(7);
        final (t, _) = macht(u, 24, (s) => s > 2 && aus.nextDouble() < .33 ? null : figur(u, s), ziel: 60, wackeln: 9);
        expect(t.gemacht, greaterThanOrEqualTo(21), reason: u.id);
        // Alle 6 Sekunden zwei Sekunden lang nichts
        final (t2, g) = macht(u, 24, (s) => s > 3 && s % 6 > 4 ? null : figur(u, s), ziel: 60);
        expect(t2.gemacht, greaterThanOrEqualTo(21), reason: u.id);
        expect(g, isNot(contains('nicht_da')));
      }
    });
    test('Aufgestanden beim Halten: zählt nicht weiter', () {
      for (final u in [plank, wand]) {
        final (t, g) = macht(u, 40, (s) => s < 6 ? figur(u, s) : figurPunkte(k.pose(0), false), ziel: 60);
        expect(t.gemacht, inInclusiveRange(4, 6 + t.gnade.ceil()), reason: u.id);
        expect(t.steht, isTrue);
        expect(g, contains('position'));
      }
    });
    test('Von der Seite zählt nur die sichtbare Hälfte', () {
      for (final links in [true, false]) {
        // Die verdeckte Seite rät die Kamera: hier völlig falsch
        final (t, g) = macht(k, 2 + 11 * k.sekunden, (s) => figur(k, s).map((n, o) => MapEntry(n, n != P.nase && n.name.endsWith(links ? 'R' : 'L') ? Offset(z.nextDouble() * 80, z.nextDouble() * 80 + 40) : o)), links: links);
        expect(t.gemacht, greaterThanOrEqualTo(9), reason: '$g');
      }
    });
    test('Halbe Kniebeuge: höchstens zweimal «Tiefer», dann zählt es', () {
      final (t, g) = macht(k, 60, (s) => figurPunkte(k.pose(.3 * hinHer(s / 3.5 % 1)), false));
      expect(g.where((x) => x == 'tiefer').length, inInclusiveRange(1, 2));
      expect(g, contains('reicht'));
      expect(t.gemacht, greaterThan(4), reason: '$g');
    });
    test('Durchhängende und zu hohe Hüfte im Plank', () {
      Punkte schief(double y) => figurPunkte(plank.pose(1), false).map((n, o) => MapEntry(n, n == P.huefteL || n == P.huefteR ? o + Offset(0, y) : o));
      var (t, g) = macht(plank, 12, (s) => s < 2 ? figur(plank, s) : schief(-20));
      expect(g, contains('bauch_fest'));
      expect(t.gemacht, lessThan(7));
      (t, g) = macht(plank, 12, (s) => s < 2 ? figur(plank, s) : schief(30));
      expect(g, contains('huefte_runter'));
      expect(t.gemacht, lessThan(7));
    });
    test('Falsch gestellt oder keine Bewegung: sagt es, zählt nicht, bietet Hilfe an', () {
      var (t, g) = macht(k, 5, (_) => figurPunkte(uebung('hampelmann').pose(0), true));
      expect(t.gemacht, 0);
      (t, g) = macht(uebung('liegestuetz'), 40, (_) => figurPunkte(k.pose(0), false));
      expect(g.first, 'position');
      expect((t.gemacht, t.verloren), (0, true));
      (t, g) = macht(k, 80, (_) => figurPunkte(k.pose(0), false));
      expect(g.where((x) => x == 'los').length, 3);
      expect((t.gemacht, t.verloren), (0, true));
    });
  });
}
