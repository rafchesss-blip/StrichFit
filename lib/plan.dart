/// Stellt aus Profil und bisherigem Training die nächste Einheit zusammen. Trainiert wird jeden Tag, aber nicht jeden Tag gleich hart.
library;

import 'dart:math';

import 'kalorien.dart';
import 'uebungen.dart';

int tagNummer(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

enum Art { leicht, mittel, schwer }

/// Die anstrengenden Tage liegen gleichmäßig verteilt, abwechselnd mittel und schwer. Dazwischen ist es leicht:
/// Fachgesellschaften raten, denselben Muskel erst nach etwa 48 Stunden wieder hart zu belasten.
Art artAm(int tag, Profil p, [int start = 0]) {
  final n = tag - start, w = p.trainingstage;
  if (p.vorsicht || n * w % 7 >= w) return Art.leicht;
  return (n * w ~/ 7).isOdd && p.alter < 65 ? Art.schwer : Art.mittel;
}

class Aufgabe {
  final Uebung u;
  final int saetze, menge; // Wiederholungen oder Sekunden
  const Aufgabe(this.u, this.saetze, this.menge);
}

bool passt(Uebung u, Profil p) =>
    !u.eigen && (u.geraet == null || p.geraete.contains(u.geraet)) && u.schwer <= (p.vorsicht ? 1 : p.niveau) && !(u.springt && p.sanft);

/// [fortschritt] wächst mit jeder Einheit, die nicht zu schwer war.
Aufgabe dosis(Uebung u, Profil p, int fortschritt, [Art art = Art.mittel]) {
  if (art == Art.leicht || u.muskeln.first == Muskel.beweglich) return Aufgabe(u, 2, u.basis);
  final saetze = p.vorsicht ? 2 : min(4, p.niveau + (art == Art.schwer ? 2 : 1));
  final f = (p.vorsicht ? min(0, fortschritt) : fortschritt) + (art == Art.schwer ? 2 : 0);
  // Übungen unter dem eigenen Niveau dürfen etwas länger sein
  final leicht = max(0, p.niveau - u.schwer);
  return Aufgabe(u, saetze, u.halten ? (u.basis + 5 * f + 10 * leicht).clamp(10, 60) : (u.basis + f + 3 * leicht).clamp(5, max(20, u.basis)));
}

/// Sekunden zwischen den Sätzen
int pause(Profil p, [Art art = Art.mittel]) => art == Art.leicht ? 20 : p.ziel == Ziel.muskeln ? 60 : 40;

List<Aufgabe> einheit(int nummer, Profil p, {int fortschritt = 0, Set<String> aus = const {}, Art art = Art.mittel}) {
  final sanft = art == Art.leicht;
  final frei = alleUebungen.where((u) => passt(u, p) && !aus.contains(u.id) && !(sanft && (u.schwer > 1 || u.springt))).toList();
  final nimm = <Uebung>[];
  void eine(Muskel m, [int versatz = 0]) {
    // Erst die, die genau darauf zielen, dann alle anderen, die den Muskel auch treffen.
    final l = frei.where((u) => u.muskeln.first == m && !nimm.contains(u)).toList();
    if (l.isEmpty) l.addAll(frei.where((u) => u.muskeln.contains(m) && !nimm.contains(u)));
    if (l.isEmpty) l.addAll(frei.where((u) => !nimm.contains(u)));
    if (l.isNotEmpty) nimm.add(l[(nummer + versatz) % l.length]);
  }

  eine(Muskel.ausdauer);
  if (sanft) {
    eine(nummer.isEven ? Muskel.ruecken : Muskel.bauch);
    for (var i = 0; i < 4; i++) {
      eine(Muskel.beweglich, i);
    }
  } else {
    eine(Muskel.beine);
    eine(nummer.isEven ? Muskel.brust : Muskel.schulter);
    eine(Muskel.ruecken);
    eine(Muskel.bauch);
    switch (p.ziel) {
      case Ziel.sixpack:
        eine(Muskel.bauch, 1);
      case Ziel.muskeln:
        eine(Muskel.arme);
      case Ziel.abnehmen:
        eine(Muskel.po);
      case Ziel.fit:
    }
    final f = p.fokus.toList()..sort((a, b) => a.index - b.index);
    for (var i = 0; i < min(p.ziel == Ziel.fit ? 2 : 1, f.length); i++) {
      eine(f[(nummer + i) % f.length], i + 1);
    }
    eine(Muskel.beweglich); // zum Runterkommen
  }
  // Aufwärmen, dann im Stehen, dann am Boden, zuletzt dehnen
  final rest = nimm.skip(1);
  bool dehnt(Uebung u) => u.muskeln.first == Muskel.beweglich;
  return [
    for (final u in [
      ...nimm.take(1),
      ...rest.where((u) => !dehnt(u) && !u.liegt), ...rest.where((u) => !dehnt(u) && u.liegt),
      ...rest.where((u) => dehnt(u) && !u.liegt), ...rest.where((u) => dehnt(u) && u.liegt),
    ])
      dosis(u, p, fortschritt, art)
  ];
}
