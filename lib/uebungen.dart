/// Alle Übungen als Bewegung eines Strichmännchens. y zeigt nach oben, 0 ist der Boden, Maße ungefähr in cm.
library;

import 'dart:math';
import 'dart:ui';

enum Muskel { bauch, beine, po, brust, ruecken, schulter, arme, ausdauer, beweglich }

enum Geraet { hanteln, band, stuhl }

enum Mess { knie, huefte, ellbogen, schulter } // Gelenk, an dem die Kamera zählt

enum Form { keine, linie, ruhig } // Bauch und Hüfte in einer Linie / nicht mit dem Rücken schwingen

const rumpf = 50.0, oberarm = 27.0, unterarm = 26.0, schenkel = 42.0;

/// N = nahe Seite (von vorne: links im Bild), F = ferne Seite. Die Zahlen bei Ellbogen und Knie sagen, wohin sie knicken.
class Pose {
  final Offset huefte, schulter, handN, handF, fussN, fussF;
  final Offset? ellbogen, knie, zeh, zehF, kopf; // fest vorgegeben statt berechnet
  final double ellN, ellF, knieN, knieF;
  Pose(this.huefte, this.schulter,
      {required this.handN, Offset? handF, required this.fussN, Offset? fussF, this.ellbogen, this.knie, this.zeh, this.zehF, this.kopf,
      this.ellN = -1, double? ellF, this.knieN = 1, double? knieF})
      : handF = handF ?? handN,
        fussF = fussF ?? fussN,
        ellF = ellF ?? ellN,
        knieF = knieF ?? knieN;
}

class Uebung {
  final String id;
  final Set<Muskel> muskeln; // der erste ist der wichtigste
  final int schwer; // 1 bis 3
  final Geraet? geraet;
  final bool vorne, halten, wechsel, liegt, springt;
  final bool eigen; // nur im Bereich Dehnen, nie von selbst im Trainingsplan
  final int basis; // Wiederholungen oder Sekunden am Anfang
  final double sekunden;
  final Mess? mess;
  final Form form;
  final String mehr; // Ansage, wenn die Bewegung zu klein ist
  final Pose Function(double s) pose; // s von 0 (Ruhe) bis 1 (Ziel). Bei wechsel: -1 bis 1, das Vorzeichen ist die Seite
  const Uebung(this.id, this.muskeln, this.schwer, this.pose,
      {this.geraet, this.vorne = false, this.halten = false, this.wechsel = false, this.liegt = false, this.springt = false, this.eigen = false,
      this.basis = 10, this.sekunden = 3.5, this.mess, this.form = Form.keine, this.mehr = 'tiefer'});

  /// [t] in Wiederholungen
  Pose bei(double t) {
    if (halten) return pose(1);
    final s = hinHer(t % 1);
    return pose(wechsel && t.floor().isOdd ? -s : s);
  }
}

double weich(double a) => a <= 0 ? 0 : a >= 1 ? 1 : a * a * (3 - 2 * a);
double hinHer(double t) => t < .42 ? weich(t / .42) : t < .54 ? 1 : 1 - weich((t - .54) / .42);
Offset _m(Offset a, Offset b, double s) => a + (b - a) * s;
Offset _w(double grad, double l) => Offset(cos(grad * pi / 180), sin(grad * pi / 180)) * l;

/// Knick zwischen [a] und [b]. Gibt (Gelenk, erreichbares Ende) zurück.
(Offset, Offset) beuge(Offset a, Offset b, double l1, double l2, double seite) {
  final roh = b - a, l = roh.distance.clamp((l1 - l2).abs() + 4, l1 + l2 - .2), d = roh.distance < .01 ? const Offset(0, -1) : roh / roh.distance;
  final x = (l1 * l1 - l2 * l2 + l * l) / (2 * l), h = sqrt(max(0, l1 * l1 - x * x));
  return (a + d * x + Offset(-d.dy, d.dx) * h * seite, a + d * l);
}

class Koerper {
  late final Offset huefte, hals, kopf, schulterN, schulterF, huefteN, huefteF, ellN, ellF, handN, handF, knieN, knieF, fussN, fussF, zehN, zehF;
  Koerper(Pose p, bool vorne) {
    final auf = (p.schulter - p.huefte) / (p.schulter - p.huefte).distance;
    huefte = p.huefte;
    hals = huefte + auf * rumpf;
    kopf = p.kopf ?? hals + auf * 19;
    final sb = vorne ? const Offset(17, 0) : Offset.zero, hb = vorne ? const Offset(9, 0) : Offset.zero;
    schulterN = hals - sb;
    schulterF = hals + sb;
    huefteN = huefte - hb;
    huefteF = huefte + hb;
    final an = beuge(schulterN, p.handN, oberarm, unterarm, p.ellN), af = beuge(schulterF, p.handF, oberarm, unterarm, p.ellF);
    ellN = p.ellbogen ?? an.$1;
    handN = p.ellbogen == null ? an.$2 : p.handN;
    ellF = af.$1;
    handF = af.$2;
    final bn = beuge(huefteN, p.fussN, schenkel, schenkel, p.knieN), bf = beuge(huefteF, p.fussF, schenkel, schenkel, p.knieF);
    knieN = p.knie ?? bn.$1;
    knieF = p.knie ?? bf.$1;
    fussN = p.knie == null ? bn.$2 : p.fussN;
    fussF = p.knie == null ? bf.$2 : p.fussF;
    Offset zeh(Offset k, Offset f, double seite) {
      if (vorne) return f + Offset(6 * seite, -2);
      final d = (f - k) / max(.01, (f - k).distance);
      return f + Offset(-d.dy, d.dx) * 11;
    }

    zehN = p.zeh ?? zeh(knieN, fussN, -1);
    zehF = p.zehF ?? p.zeh ?? zeh(knieF, fussF, 1);
  }
}

// ---------- Bausteine der Haltungen ----------
const _steh = Offset(0, 87.7), _stehS = Offset(0, 137.7), _fuss = Offset(0, 4), _hueftHand = Offset(5, 90);

Pose _beugen(double s, {bool gewicht = false}) {
  final h = _m(_steh, const Offset(-26, 52), s), o = _m(_stehS, const Offset(6, 90), s);
  return Pose(h, o, handN: gewicht ? o + const Offset(19, -14) : _m(const Offset(4, 84), const Offset(57, 92), s), fussN: _fuss);
}

Pose _stand(Offset hand, {Offset? hand2, Offset? fuss, double ell = -1}) => Pose(_steh, _stehS, handN: hand, handF: hand2, fussN: fuss ?? _fuss, fussF: _fuss, ellN: ell);

/// Von vorne, beide Seiten gleich
Pose _vorn(Offset hand, {double fuss = 11, double hoch = 87.7, double ell = -1}) => Pose(Offset(0, hoch), Offset(0, hoch + 50),
    handN: Offset(-hand.dx, hand.dy), handF: hand, fussN: Offset(-fuss, 4), fussF: Offset(fuss, 4), ellN: ell, ellF: -ell, knieN: -1, knieF: 1);

/// Gerader Körper vom Fuß bis zur Schulter
(Offset, Offset) _brett(Offset fuss, double schulterHoch, {double beine = 83.75}) {
  final si = (schulterHoch - fuss.dy) / (beine + rumpf), u = Offset(sqrt(1 - si * si), si);
  return (fuss + u * beine, fuss + u * (beine + rumpf));
}

Pose _liegestuetz(double s) {
  final (h, o) = _brett(const Offset(-88, 8), 54 - 22 * s);
  return Pose(h, o, handN: const Offset(40, 3), fussN: const Offset(-88, 8));
}

Pose _ruecken(Offset fussN, Offset fussF, {double rumpfGrad = 180, Offset? hand, Offset? hand2, double ell = -1}) {
  const h = Offset(0, 9);
  final o = h + _w(rumpfGrad, rumpf);
  return Pose(h, o, handN: hand ?? o + const Offset(52.6, -5), handF: hand2 ?? hand, fussN: fussN, fussF: fussF, ellN: ell);
}

/// Ein Bein lang nach vorn, das andere nach hinten. [hoch]: wie hoch das Becken noch über dem Boden ist
Pose _spagat(double hoch, Offset vorn, Offset hinten, {double rumpfGrad = 88, required Offset hand}) {
  final h = Offset(-6, hoch);
  return Pose(h, h + _w(rumpfGrad, rumpf), handN: hand, fussN: vorn, fussF: hinten, zehF: hinten - const Offset(10, 3));
}

Offset _amKopf(double grad) => const Offset(0, 9) + _w(grad, rumpf + 17) + _w(grad - 90, 9);

final List<Uebung> alleUebungen = [
  // ---------- Ausdauer ----------
  Uebung('hampelmann', {Muskel.ausdauer, Muskel.beine, Muskel.schulter}, 1, (s) {
    final h = 87.7 - 4 * s, a = -82 + 160 * s;
    return _vorn(Offset(17, h + 50) + _w(a, 52.5), fuss: 9 + 25 * s, hoch: h, ell: s > .5 ? 1 : -1);
  }, vorne: true, springt: true, basis: 20, sekunden: 1.5, mess: Mess.schulter, mehr: 'hoeher'),
  Uebung('knieheben', {Muskel.ausdauer, Muskel.beine, Muskel.bauch}, 1, (s) {
    final a = s.abs(), hoch = _m(_fuss, const Offset(34, 46), a);
    const vor = Offset(24, 112), rueck = Offset(-14, 92), mitte = Offset(6, 90);
    return Pose(_steh, _stehS, handN: _m(mitte, s > 0 ? rueck : vor, a), handF: _m(mitte, s > 0 ? vor : rueck, a), fussN: s > 0 ? hoch : _fuss, fussF: s > 0 ? _fuss : hoch);
  }, wechsel: true, basis: 20, sekunden: 1.5),
  Uebung('bergsteiger', {Muskel.ausdauer, Muskel.bauch, Muskel.schulter}, 2, (s) {
    const f = Offset(-88, 8);
    final (h0, o) = _brett(f, 54);
    final h = h0 + Offset(0, 3 * s.abs());
    final vor = _m(f, const Offset(-20, 20), s.abs());
    return Pose(h, o, handN: const Offset(40, 3), fussN: s > 0 ? vor : f, fussF: s > 0 ? f : vor);
  }, wechsel: true, liegt: true, basis: 16, sekunden: 1.6),

  Uebung('boxen', {Muskel.ausdauer, Muskel.schulter, Muskel.arme}, 1, (s) {
    const deckung = Offset(20, 128), schlag = Offset(51, 136);
    final a = s.abs(), h = _m(deckung, schlag, a);
    return Pose(const Offset(0, 84), const Offset(4, 134), handN: s > 0 ? h : deckung, handF: s > 0 ? deckung : h, fussN: const Offset(-16, 4), fussF: const Offset(16, 4));
  }, wechsel: true, basis: 20, sekunden: 1.4),
  Uebung('marsch', {Muskel.ausdauer, Muskel.beine}, 1, (s) {
    final a = s.abs(), hoch = _m(_fuss, const Offset(20, 28), a);
    const vor = Offset(20, 104), rueck = Offset(-12, 90), mitte = Offset(6, 88);
    return Pose(_steh, _stehS, handN: _m(mitte, s > 0 ? rueck : vor, a), handF: _m(mitte, s > 0 ? vor : rueck, a), fussN: s > 0 ? hoch : _fuss, fussF: s > 0 ? _fuss : hoch);
  }, wechsel: true, basis: 24, sekunden: 1.8),

  // ---------- Beine und Po ----------
  Uebung('stuhlauf', {Muskel.beine, Muskel.po}, 1, (s) => _beugen(1 - s), geraet: Geraet.stuhl, mess: Mess.knie, mehr: 'hoeher'),
  Uebung('sumo', {Muskel.beine, Muskel.po}, 1, (s) => _vorn(Offset(15, 82 - 26 * s), fuss: 36, hoch: 80 - 26 * s), vorne: true, basis: 12),
  Uebung('eselkick', {Muskel.po, Muskel.beine}, 1, (s) {
    const h = Offset(0, 47), o = Offset(50, 50), boden = Offset(50, 3), knien = Offset(-40, 6);
    final a = s.abs(), bein = _m(knien, const Offset(-52, 78), a);
    return Pose(h, o, handN: boden, fussN: s > 0 ? bein : knien, fussF: s > 0 ? knien : bein);
  }, wechsel: true, liegt: true, basis: 12, sekunden: 3),
  Uebung('einbein', {Muskel.po, Muskel.ruecken, Muskel.beine}, 2, (s) {
    const o = Offset(-50, 8), fuss = Offset(34, 4);
    final a = s.abs(), h = o + _w(1 + 31 * a, rumpf), lang = _m(fuss, h + _w(31, 83), a);
    return Pose(h, o, handN: o + const Offset(52.6, -4), fussN: s > 0 ? lang : fuss, fussF: s > 0 ? fuss : lang, kopf: o + const Offset(-19, 4));
  }, wechsel: true, liegt: true, basis: 10, sekunden: 4),
  Uebung('kniebeuge', {Muskel.beine, Muskel.po}, 1, _beugen, mess: Mess.knie),
  Uebung('goblet', {Muskel.beine, Muskel.po, Muskel.bauch}, 2, (s) => _beugen(s, gewicht: true), geraet: Geraet.hanteln, mess: Mess.knie),
  Uebung('ausfall', {Muskel.beine, Muskel.po}, 2, (s) {
    final a = s.abs(), h = _m(_steh, const Offset(-20, 58), a), hinten = _m(_fuss, const Offset(-58, 9), a);
    return Pose(h, h + const Offset(0, 50), handN: h + const Offset(5, 4), fussN: s > 0 ? hinten : _fuss, fussF: s > 0 ? _fuss : hinten);
  }, wechsel: true, mess: Mess.knie, sekunden: 4),
  Uebung('wandsitz', {Muskel.beine}, 1, (s) => Pose(const Offset(-22, 46), const Offset(-22, 96), handN: const Offset(2, 55), fussN: const Offset(20, 4)),
      halten: true, basis: 20, mess: Mess.knie),
  Uebung('waden', {Muskel.beine}, 1, (s) {
    final h = Offset(0, 9 * s);
    return Pose(_steh + h, _stehS + h, handN: _hueftHand + h, fussN: _fuss + h, zeh: const Offset(11, 2));
  }, basis: 14, sekunden: 3),
  Uebung('beinseit', {Muskel.po, Muskel.beine}, 1, (s) {
    final a = s.abs(), n = _m(const Offset(-9, 4), const Offset(-57, 20), a);
    const steht = Offset(9, 4);
    return Pose(_steh, _stehS, handN: const Offset(-15, 90), handF: const Offset(15, 90), ellF: 1,
        fussN: s > 0 ? n : const Offset(-9, 4), fussF: s > 0 ? steht : Offset(-n.dx, n.dy), knieN: -1, knieF: 1);
  }, vorne: true, wechsel: true, basis: 12, sekunden: 3),
  Uebung('bruecke', {Muskel.po, Muskel.ruecken, Muskel.beine}, 1, (s) {
    const o = Offset(-50, 8);
    return Pose(o + _w(1 + 31 * s, rumpf), o, handN: o + const Offset(52.6, -4), fussN: const Offset(34, 4), kopf: o + const Offset(-19, 4));
  }, liegt: true, basis: 12, mess: Mess.huefte, mehr: 'hoeher'),
  Uebung('kreuzheben', {Muskel.po, Muskel.ruecken, Muskel.beine}, 2, (s) {
    final h = _m(_steh, const Offset(-22, 81), s), o = h + _w(90 - 64 * s, rumpf);
    return Pose(h, o, handN: o + const Offset(3, -52), fussN: _fuss);
  }, geraet: Geraet.hanteln, mess: Mess.huefte, sekunden: 4),

  // ---------- Bauch ----------
  Uebung('plank', {Muskel.bauch, Muskel.ruecken}, 1, (s) {
    final (h, o) = _brett(const Offset(-88, 8), 30);
    return Pose(h, o, handN: Offset(o.dx + 26, 3), handF: Offset(o.dx + 26, 3), ellbogen: Offset(o.dx, 3), fussN: const Offset(-88, 8));
  }, liegt: true, halten: true, basis: 20, form: Form.linie),
  Uebung('seitstuetz', {Muskel.bauch}, 2, (s) {
    final (h, o) = _brett(const Offset(-88, 8), 30);
    return Pose(h, o, handN: Offset(o.dx + 26, 3), handF: o + const Offset(2, 52), ellbogen: Offset(o.dx, 3), fussN: const Offset(-88, 8));
  }, liegt: true, halten: true, basis: 15),
  Uebung('crunch', {Muskel.bauch}, 1, (s) {
    final g = 178 - 30 * s;
    return _ruecken(const Offset(36, 4), const Offset(36, 4), rumpfGrad: g, hand: _amKopf(g));
  }, liegt: true, basis: 12, sekunden: 3),
  Uebung('kaefer', {Muskel.bauch, Muskel.ruecken}, 1, (s) {
    const tisch = Offset(48, 51), arm = Offset(-48, 61);
    final a = s.abs(), bein = _m(tisch, const Offset(81, 18), a), weg = _m(arm, const Offset(-101, 16), a);
    return _ruecken(s > 0 ? bein : tisch, s > 0 ? tisch : bein, hand: s > 0 ? arm : weg, hand2: s > 0 ? weg : arm);
  }, wechsel: true, liegt: true, basis: 12, sekunden: 4),
  Uebung('beinheben', {Muskel.bauch}, 2, (s) {
    final f = const Offset(0, 9) + _w(5 + 77 * s, 83.7);
    return _ruecken(f, f);
  }, liegt: true, sekunden: 4, mess: Mess.huefte, mehr: 'hoeher'),
  Uebung('fahrrad', {Muskel.bauch}, 2, (s) {
    const lang = Offset(80, 24), mitte = Offset(52, 34), nah = Offset(20, 40);
    final v = (s + 1) / 2;
    return _ruecken(v < .5 ? _m(lang, mitte, v * 2) : _m(mitte, nah, v * 2 - 1), v > .5 ? _m(mitte, lang, v * 2 - 1) : _m(nah, mitte, v * 2), rumpfGrad: 150, hand: _amKopf(150));
  }, wechsel: true, liegt: true, basis: 16, sekunden: 2),

  Uebung('boot', {Muskel.bauch}, 2, (s) {
    const h = Offset(0, 9);
    final o = h + _w(122, rumpf);
    return Pose(h, o, handN: o + const Offset(50, -10), fussN: h + _w(33, 83.5));
  }, liegt: true, halten: true, basis: 15),
  Uebung('hohl', {Muskel.bauch}, 3, (s) {
    const h = Offset(0, 9);
    final o = h + _w(160, rumpf);
    return Pose(h, o, handN: o + _w(158, 52), fussN: h + _w(17, 83.5));
  }, liegt: true, halten: true, basis: 15),

  // ---------- Brust, Schultern, Arme ----------
  Uebung('wandliege', {Muskel.brust, Muskel.arme}, 1, (s) {
    final g = 80 - 13 * s, h = _fuss + _w(g, 83.7);
    return Pose(h, h + _w(g, rumpf), handN: const Offset(76, 124), fussN: _fuss);
  }, basis: 12, mess: Mess.ellbogen, mehr: 'weiter'),
  Uebung('engliege', {Muskel.arme, Muskel.brust}, 3, (s) {
    final (h, o) = _brett(const Offset(-88, 8), 54 - 24 * s);
    return Pose(h, o, handN: const Offset(30, 3), fussN: const Offset(-88, 8));
  }, liegt: true, basis: 6, mess: Mess.ellbogen, form: Form.linie),
  Uebung('trizeps', {Muskel.arme}, 2, (s) {
    const e = Offset(5, 164);
    return Pose(_steh, _stehS, ellbogen: e, handN: e + _w(215 - 122 * s, unterarm), handF: e + _w(215 - 122 * s, unterarm), fussN: _fuss);
  }, geraet: Geraet.hanteln, mess: Mess.ellbogen, form: Form.ruhig, mehr: 'hoeher'),
  Uebung('frontheben', {Muskel.schulter}, 2, (s) => _stand(_stehS + _w(-84 + 82 * s, 52)), geraet: Geraet.hanteln, mess: Mess.schulter, form: Form.ruhig, mehr: 'hoeher'),
  Uebung('bandbizeps', {Muskel.arme}, 1, (s) {
    const e = Offset(-2, 111);
    return Pose(_steh, _stehS, handN: e + _w(-80 + 120 * s, unterarm), fussN: _fuss);
  }, geraet: Geraet.band, basis: 12, mess: Mess.ellbogen, form: Form.ruhig, mehr: 'hoeher'),
  Uebung('knieliege', {Muskel.brust, Muskel.arme}, 1, (s) {
    const k = Offset(-42, 5);
    final si = (54 - 22 * s - 5) / 92, u = Offset(sqrt(1 - si * si), si);
    return Pose(k + u * 42, k + u * 92, handN: const Offset(40, 3), knie: k, fussN: const Offset(-76, 29));
  }, liegt: true, mess: Mess.ellbogen),
  Uebung('liegestuetz', {Muskel.brust, Muskel.arme, Muskel.schulter}, 2, _liegestuetz, liegt: true, basis: 8, mess: Mess.ellbogen, form: Form.linie),
  Uebung('dips', {Muskel.arme, Muskel.brust}, 2, (s) {
    final o = Offset(0, 98 - 21 * s);
    return Pose(o + const Offset(8, -49), o, handN: const Offset(-6, 49), fussN: const Offset(68, 4));
  }, geraet: Geraet.stuhl, basis: 8, mess: Mess.ellbogen),
  Uebung('pike', {Muskel.schulter, Muskel.arme}, 3, (s) => Pose(_m(const Offset(-12, 87), const Offset(-2, 75), s), _m(const Offset(22, 48), const Offset(18, 30), s),
      handN: const Offset(43, 3), fussN: const Offset(-40, 8), ellN: 1), liegt: true, basis: 6, mess: Mess.ellbogen),
  Uebung('druecken', {Muskel.schulter, Muskel.arme}, 2, (s) => _vorn(_m(const Offset(39, 150), const Offset(20, 187), s), ell: 1),
      geraet: Geraet.hanteln, vorne: true, mess: Mess.ellbogen, mehr: 'hoeher'),
  Uebung('seitheben', {Muskel.schulter}, 2, (s) => _vorn(const Offset(17, 136) + _w(-82 + 80 * s, 52)),
      geraet: Geraet.hanteln, vorne: true, mess: Mess.schulter, mehr: 'hoeher'),
  Uebung('bizeps', {Muskel.arme}, 1, (s) {
    const o = Offset(0, 136), e = Offset(-2, 109);
    final g = -85 + 125 * s;
    return Pose(_steh, o, handN: e + _w(g, unterarm), fussN: _fuss);
  }, geraet: Geraet.hanteln, basis: 12, mess: Mess.ellbogen, form: Form.ruhig, mehr: 'hoeher'),

  // ---------- Rücken ----------
  Uebung('superman', {Muskel.ruecken, Muskel.po}, 1, (s) => Pose(const Offset(0, 13), Offset(49, 14 + 9 * s), handN: Offset(100, 13 + 20 * s), fussN: Offset(-82, 13 + 17 * s)),
      liegt: true, basis: 10, sekunden: 4),
  Uebung('vierfuessler', {Muskel.ruecken, Muskel.bauch, Muskel.po}, 1, (s) {
    const h = Offset(0, 47), o = Offset(50, 50), boden = Offset(50, 3), knien = Offset(-40, 6);
    final a = s.abs(), arm = _m(boden, const Offset(102, 56), a), bein = _m(knien, const Offset(-83, 51), a);
    return Pose(h, o, handN: s > 0 ? arm : boden, handF: s > 0 ? boden : arm, fussN: s > 0 ? knien : bein, fussF: s > 0 ? bein : knien);
  }, wechsel: true, liegt: true, sekunden: 4),
  Uebung('rudern', {Muskel.ruecken, Muskel.arme}, 2, (s) {
    const o = Offset(25, 109);
    return Pose(const Offset(-18, 84), o, handN: _m(o + const Offset(1, -52), o + const Offset(-17, -25), s), fussN: _fuss);
  }, geraet: Geraet.hanteln, mess: Mess.ellbogen, form: Form.ruhig, mehr: 'hoeher'),
  Uebung('bandrudern', {Muskel.ruecken, Muskel.arme}, 1, (s) => _stand(_m(const Offset(44, 108), const Offset(9, 104), s)),
      geraet: Geraet.band, basis: 12, mess: Mess.ellbogen, form: Form.ruhig, mehr: 'weiter'),
  Uebung('bandauf', {Muskel.ruecken, Muskel.schulter}, 1, (s) => _vorn(_m(const Offset(12, 116), const Offset(66, 128), s)),
      geraet: Geraet.band, vorne: true, basis: 12),

  // ---------- Beweglichkeit ----------
  Uebung('armhoch', {Muskel.beweglich, Muskel.schulter}, 1, (s) => _vorn(const Offset(17, 137.7) + _w(-82 + 165 * s, 52.5), ell: s > .5 ? 1 : -1), vorne: true, basis: 10, sekunden: 5),
  Uebung('seitneige', {Muskel.beweglich, Muskel.bauch}, 1, (s) {
    final o = _steh + _w(90 - 20 * s, rumpf), a = 262 - 180 * s.abs();
    final l = o - const Offset(17, 0) + _w(s > 0 ? a : 262, 52.5), r = o + const Offset(17, 0) + _w(180 - (s > 0 ? 262 : a), 52.5);
    return Pose(_steh, o, handN: l, handF: r, ellN: s > .5 ? 1 : -1, ellF: s < -.5 ? -1 : 1, fussN: const Offset(-14, 4), fussF: const Offset(14, 4), knieN: -1, knieF: 1);
  }, vorne: true, wechsel: true, basis: 10, sekunden: 5),
  Uebung('vorbeuge', {Muskel.beweglich, Muskel.beine, Muskel.ruecken}, 1, (s) {
    const h = Offset(-10, 85);
    final o = h + _w(-58, rumpf);
    return Pose(h, o, handN: Offset(o.dx + 6, 6), ellN: 1, fussN: _fuss);
  }, halten: true, basis: 25),
  Uebung('hueftdehn', {Muskel.beweglich, Muskel.beine, Muskel.po}, 1, (s) {
    const h = Offset(4, 42);
    return Pose(h, h + const Offset(2, 50), handN: const Offset(34, 52), fussN: const Offset(-62, 5), fussF: const Offset(40, 4), zeh: const Offset(-72, 3), zehF: const Offset(51, 3));
  }, halten: true, basis: 25),
  Uebung('kobra', {Muskel.beweglich, Muskel.bauch, Muskel.ruecken}, 1, (s) => Pose(const Offset(0, 9), const Offset(36, 44), handN: const Offset(42, 3), fussN: const Offset(-83, 6)),
      liegt: true, halten: true, basis: 20),
  Uebung('kind', {Muskel.beweglich, Muskel.ruecken}, 1, (s) => Pose(const Offset(-30, 22), const Offset(18, 13), handN: const Offset(69, 3), knie: const Offset(8, 5), fussN: const Offset(-34, 4), zeh: const Offset(-44, 3)),
      liegt: true, halten: true, basis: 30),
  Uebung('beindehn', {Muskel.beweglich, Muskel.beine}, 1, (s) => Pose(const Offset(0, 9), const Offset(30, 49), handN: const Offset(76, 26), fussN: const Offset(83, 6)),
      liegt: true, halten: true, basis: 25),
  Uebung('kniebrust', {Muskel.beweglich, Muskel.ruecken, Muskel.po}, 1, (s) => _ruecken(const Offset(12, 44), const Offset(12, 44), hand: const Offset(-8, 42), ell: -1),
      liegt: true, halten: true, basis: 25),

  // ---------- Weg zum Spagat ----------
  Uebung('halbspagat', {Muskel.beweglich, Muskel.beine}, 1, (s) => _spagat(46, const Offset(67, 6), const Offset(-48, 5), rumpfGrad: 12, hand: const Offset(54, 6)), liegt: true, halten: true, eigen: true, basis: 20),
  Uebung('spagathoch', {Muskel.beweglich, Muskel.beine}, 2, (s) => _spagat(34, const Offset(72, 6), const Offset(-84, 6), hand: const Offset(16, 36)), liegt: true, halten: true, eigen: true, basis: 15),
  Uebung('spagattief', {Muskel.beweglich, Muskel.beine}, 2, (s) => _spagat(19, const Offset(76, 6), const Offset(-88, 6), hand: const Offset(18, 21)), liegt: true, halten: true, eigen: true, basis: 20),
  Uebung('spagat', {Muskel.beweglich, Muskel.beine}, 3, (s) => _spagat(10, const Offset(77, 6), const Offset(-89, 6), hand: const Offset(8, 111)), liegt: true, halten: true, eigen: true, basis: 20),
];

Uebung uebung(String id) => alleUebungen.firstWhere((u) => u.id == id);
