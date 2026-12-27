/// Rechnet aus, wie viel man essen darf und wie schnell ein Ziel gesund erreichbar ist.
///
/// Grundumsatz: Mifflin-St Jeor (bei etwa jedem Fünften liegt sie mehr als 10 % daneben, deshalb immer eine Spanne).
/// Abnehmen höchstens etwa 0,5 kg pro Woche, das ist das untere Ende der von der NHLBI genannten 1 bis 2 Pfund.
/// Untergrenze: nie unter dem Grundumsatz und nie unter 1200 (Frauen) oder 1500 kcal (Männer).
/// Unter 18, bei Untergewicht oder mit Vorerkrankung gibt es keine Diät. Jugendlichen rät die US-Kinderärztevereinigung
/// AAP ausdrücklich vom Kalorienzählen zum Abnehmen ab.
library;

import 'dart:math';

import 'uebungen.dart';

enum Geschlecht { frau, mann, divers }

enum Ziel { sixpack, muskeln, abnehmen, fit }

/// Schlüssel für die Texte: h_...
enum Hinweis { jung, vorsicht, untergewicht, zuSchnell, wunschZuTief, schonLeicht, alter, sixpack, muskeln }

const alterMin = 12, alterMax = 90, groesseMin = 130, groesseMax = 220, gewichtMin = 30, gewichtMax = 250, tageMin = 28, tageMax = 365;

class Profil {
  final int alter, groesse, gewicht, wunsch, tage, proWoche, niveau;
  final Geschlecht geschlecht;
  final Ziel ziel;
  final bool vorsicht; // Krankheit, Schwangerschaft, Operation, Essstörung
  final Set<Geraet> geraete;
  final Set<Muskel> fokus;
  const Profil({this.alter = 25, this.groesse = 175, this.gewicht = 75, int? wunsch, this.tage = 84, this.proWoche = 3, this.niveau = 1,
      this.geschlecht = Geschlecht.divers, this.ziel = Ziel.fit, this.vorsicht = false, this.geraete = const {}, this.fokus = const {}})
      : wunsch = wunsch ?? gewicht;

  bool get jung => alter < 18;
  double get bmi => gewicht / pow(groesse / 100, 2);

  /// Kleinstes gesundes Wunschgewicht
  int get wunschMin => (18.5 * pow(groesse / 100, 2)).ceil();
  bool get sanft => vorsicht || alter >= 60 || (!jung && bmi >= 32); // nicht springen
  int get proWocheMax => vorsicht ? 3 : jung || niveau == 1 ? 4 : alter >= 65 ? 5 : 6;
  int get trainingstage => min(proWoche, proWocheMax);
}

class Essen {
  /// null: Es gibt bewusst keine Zahlen
  final int? min, max, eiweissMin, eiweissMax;
  final int? fruehestens; // so viele Tage braucht das Wunschgewicht gesund mindestens
  final Set<Hinweis> hinweise;
  const Essen(this.hinweise, {this.min, this.max, this.eiweissMin, this.eiweissMax, this.fruehestens});
}

double grundumsatz(Profil p) =>
    10.0 * p.gewicht + 6.25 * p.groesse - 5 * p.alter + switch (p.geschlecht) { Geschlecht.mann => 5, Geschlecht.frau => -161, Geschlecht.divers => -78 };

/// Nie weniger essen als das
double untergrenze(Profil p) => max(grundumsatz(p), p.geschlecht == Geschlecht.frau ? 1200 : 1500);

double umsatz(Profil p) => grundumsatz(p) * (1.35 + .04 * p.trainingstage);

const _kcalProKg = 7700;

Essen essen(Profil p) {
  final h = <Hinweis>{if (p.ziel == Ziel.sixpack) Hinweis.sixpack, if (p.ziel == Ziel.muskeln) Hinweis.muskeln};
  if (p.jung) return Essen({Hinweis.jung, ...h, if (p.vorsicht) Hinweis.vorsicht});
  if (p.vorsicht) return Essen({Hinweis.vorsicht, ...h});
  if (p.alter >= 65) h.add(Hinweis.alter);

  final boden = untergrenze(p), alles = max(umsatz(p), boden);
  final w = min(p.gewicht.toDouble(), 30 * pow(p.groesse / 100, 2).toDouble()); // sonst wird es bei Übergewicht zu viel
  Essen gib(double von, double bis, [int? frueh]) {
    final a = (max(von, boden) / 50).ceil() * 50;
    return Essen(h, min: a, max: max((bis / 50).floor() * 50, a + 100), eiweissMin: (w * 1.2).round(), eiweissMax: (w * 1.6).round(), fruehestens: frueh);
  }

  if (p.bmi < 18.5) {
    h.add(Hinweis.untergewicht);
    return gib(alles, alles + 300);
  }
  if (p.ziel == Ziel.muskeln) {
    final kg = max(0, p.wunsch - p.gewicht), frueh = (kg / .25 * 7).ceil(); // schneller wird es vor allem Fett
    if (frueh > p.tage) h.add(Hinweis.zuSchnell);
    return gib(alles, alles + 300, kg > 0 ? frueh : null);
  }
  final willAbnehmen = (p.ziel == Ziel.sixpack || p.ziel == Ziel.abnehmen) && p.wunsch < p.gewicht;
  if (willAbnehmen) {
    final ziel = max(p.wunsch, p.wunschMin);
    if (p.wunsch < p.wunschMin) h.add(Hinweis.wunschZuTief);
    final kg = p.gewicht - ziel, defizit = [500.0, alles * .2, alles - boden].reduce(min);
    if (kg > 0 && defizit >= 100 && !(p.alter >= 65 && p.bmi < 25)) {
      final frueh = (kg * _kcalProKg / defizit).ceil();
      if (frueh > p.tage) h.add(Hinweis.zuSchnell);
      return gib(alles - defizit, alles - min(defizit, kg * _kcalProKg / p.tage), frueh);
    }
    h.add(Hinweis.schonLeicht);
  }
  return gib(alles - 100, alles + 100);
}
