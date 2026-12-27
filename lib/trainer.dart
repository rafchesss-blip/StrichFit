/// Der Trainer: misst mit der Kamera Gelenkwinkel, zählt, stoppt die Zeit und korrigiert.
///
/// Grundsatz: Kurze Aussetzer und kleine Abweichungen kosten nichts, die Kamera ist nicht perfekt. Wer aber länger aus der Haltung
/// oder aus dem Bild ist, für den wird nicht gezählt. Von selbst wird nie nach Zeit weitergezählt.
library;

import 'dart:math';
import 'dart:ui';

import 'uebungen.dart';

enum P { nase, schulterL, schulterR, ellL, ellR, handL, handR, huefteL, huefteR, knieL, knieR, fussL, fussR }

/// y zeigt nach oben. Es sind nur Punkte drin, bei denen sich die Kamera sicher ist.
typedef Punkte = Map<P, Offset>;

const _l = {Mess.knie: [P.huefteL, P.knieL, P.fussL], Mess.huefte: [P.schulterL, P.huefteL, P.knieL], Mess.ellbogen: [P.schulterL, P.ellL, P.handL], Mess.schulter: [P.huefteL, P.schulterL, P.ellL]};
const _r = {Mess.knie: [P.huefteR, P.knieR, P.fussR], Mess.huefte: [P.schulterR, P.huefteR, P.knieR], Mess.ellbogen: [P.schulterR, P.ellR, P.handR], Mess.schulter: [P.huefteR, P.schulterR, P.ellR]};

double winkel(Offset a, Offset b, Offset c) {
  final d = ((a - b).direction - (c - b).direction).abs() * 180 / pi;
  return d > 180 ? 360 - d : d;
}

/// Der stärker gebeugte Arm oder das stärker gebeugte Bein zählt, beim Heben der höhere Arm.
double? messe(Mess m, Punkte p) {
  final w = [
    for (final s in [_l[m]!, _r[m]!])
      if (s.every(p.containsKey)) winkel(p[s[0]]!, p[s[1]]!, p[s[2]]!)
  ];
  if (w.isEmpty) return null;
  return m == Mess.schulter ? w.reduce(max) : w.reduce(min);
}

Offset? _mitte(Punkte p, P a, P b) => p[a] == null ? p[b] : p[b] == null ? p[a] : (p[a]! + p[b]!) / 2;

/// So sähe die Kamera das Strichmännchen (auch für die Tests)
Punkte figurPunkte(Pose pose, bool vorne) {
  final k = Koerper(pose, vorne);
  return {
    P.nase: k.kopf, P.schulterL: k.schulterN, P.schulterR: k.schulterF, P.ellL: k.ellN, P.ellR: k.ellF, P.handL: k.handN, P.handR: k.handF,
    P.huefteL: k.huefteN, P.huefteR: k.huefteF, P.knieL: k.knieN, P.knieR: k.knieF, P.fussL: k.fussN, P.fussR: k.fussF,
  };
}

/// Von der Seite zählt nur die Körperhälfte, die zur Kamera zeigt. Die verdeckte rät die Erkennung bloß.
Punkte nurSeite(Punkte p, bool links) => {
      for (final MapEntry(:key, :value) in p.entries)
        if (key == P.nase || key.name.endsWith(links ? 'L' : 'R')) key: value
    };

enum Zustand { suche, uebt }

class Trainer {
  final Uebung u;
  final int ziel; // Wiederholungen oder Sekunden
  final void Function(String ansage) sag;
  double _ruhe = 0, _weit = 1, _neigung = 0;
  Trainer(this.u, this.ziel, this.sag) {
    final a = figurPunkte(u.pose(0), u.vorne), b = figurPunkte(u.pose(1), u.vorne);
    if (u.mess case final m?) {
      _ruhe = messe(m, a)!;
      _weit = messe(m, b)!;
    }
    _neigung = _schief(u.halten ? b : a)!;
  }

  /// Zählt die Kamera die Bewegung selbst? Sonst passt sie nur auf, dass jemand mitmacht, und der Takt läuft nach Zeit.
  static bool zaehlt(Uebung u) => u.mess != null && !u.halten;

  Zustand zustand = Zustand.suche;
  int gemacht = 0; // Wiederholungen oder Sekunden
  double gelaufen = 0; // Sekunden, die nach der Uhr zählen
  String? hinweis;

  /// Es wird gerade nicht gezählt, weil niemand zu sehen ist oder die Haltung nicht stimmt.
  bool steht = false;

  /// Das geht schon länger so: Zeit, einen Ausweg anzubieten.
  bool verloren = false;
  double schwelle = .62;
  double? _q, _anfang, _vorher;
  double _seit = 0, _spitze = 0, _obenSeit = 0, _gutSeit = -1, _schlecht = 0, _stehtSeit = 0, _letzte = -99, _hinweisBis = 0;
  bool _oben = false;
  int _gemahnt = 0, _gerufen = 0;
  final Map<String, double> _fehlerSeit = {}, _fehlerGesagt = {};

  /// So lange darf es ungestraft schiefgehen. Im Liegen erkennt die Kamera schlechter.
  double get gnade => u.liegt ? 4 : 2.5;

  /// Neigung des Oberkörpers: 0 = aufrecht, 90 = liegt
  static double? _schief(Punkte p) {
    final s = _mitte(p, P.schulterL, P.schulterR), h = _mitte(p, P.huefteL, P.huefteR);
    if (s == null || h == null) return null;
    return atan2((s.dx - h.dx).abs(), s.dy - h.dy) * 180 / pi;
  }

  static double? _rumpf(Punkte p) {
    final s = _mitte(p, P.schulterL, P.schulterR), h = _mitte(p, P.huefteL, P.huefteR);
    return s == null || h == null ? null : max(1e-6, (s - h).distance);
  }

  /// Hüfte über (+) oder unter (-) der Linie von Schulter zu Fuß, in Rumpflängen
  static double? _durchhang(Punkte p) {
    final s = _mitte(p, P.schulterL, P.schulterR), h = _mitte(p, P.huefteL, P.huefteR), f = _mitte(p, P.fussL, P.fussR);
    if (s == null || h == null || f == null || (s.dx - f.dx).abs() < 1) return null;
    return (h.dy - (f.dy + (s.dy - f.dy) * (h.dx - f.dx) / (s.dx - f.dx))) / _rumpf(p)!;
  }

  /// Fehler in der Ausführung. Was die Kamera nicht sieht, gilt als richtig.
  String? _falsch(Punkte p) {
    switch (u.form) {
      case Form.keine:
        return null;
      case Form.linie:
        final d = _durchhang(p);
        return d == null ? null : d < -.27 ? 'bauch_fest' : d > .42 ? 'huefte_runter' : null;
      case Form.ruhig:
        final n = _schief(p);
        return n != null && (n - _neigung).abs() > 32 ? 'ruhig' : null;
    }
  }

  /// Stimmt die Haltung ungefähr? null: ja
  String? _haltung(Punkte p) {
    if ((_schief(p)! - _neigung).abs() > (zaehlt(u) ? 42 : 50)) return 'position';
    if (!u.halten || u.mess == null) return null;
    final w = messe(u.mess!, p);
    return w != null && (w - _weit).abs() > 42 ? 'position' : null;
  }

  /// Steht jemand im Stehen falsch herum? Nur ein Tipp, daran scheitert der Start nicht.
  String? _dreh(Punkte p) {
    if (_neigung >= 30 || !p.containsKey(P.schulterL) || !p.containsKey(P.schulterR)) return null;
    final breit = (p[P.schulterL]!.dx - p[P.schulterR]!.dx).abs() / _rumpf(p)!;
    return u.vorne && breit < .3 ? 'frontal' : !u.vorne && breit > .75 ? 'seitlich' : null;
  }

  void _ruf(String was, double jetzt, {double abstand = 4}) {
    if (jetzt - _letzte < abstand) return;
    _letzte = jetzt;
    hinweis = was;
    _hinweisBis = jetzt + 3.2;
    sag(was);
  }

  void _neu(double jetzt) {
    _seit = jetzt;
    _spitze = 0;
    _oben = false;
    _gemahnt = 0;
    _q = null;
  }

  /// Bei jedem Kamerabild aufrufen, null = niemand sicher zu sehen. [links]: Die linke Körperseite zeigt zur Kamera. [jetzt] in Sekunden.
  void sieh(Punkte? p, double jetzt, {bool links = true}) {
    if (gemacht >= ziel) return;
    final dt = min(.5, jetzt - (_vorher ?? jetzt));
    _vorher = jetzt;
    if (jetzt > _hinweisBis) hinweis = null;
    _anfang ??= jetzt;
    final voll = p;
    if (p != null && !u.vorne) p = nurSeite(p, links);
    if (p != null && _schief(p) == null) p = null;

    if (zustand == Zustand.suche) return _suche(p, voll, jetzt);

    final wert = p == null || u.mess == null ? null : messe(u.mess!, p);
    final f = p == null || zaehlt(u) && wert == null ? 'nicht_da' : zaehlt(u) ? null : _falsch(p) ?? _haltung(p);
    if (f == null) {
      _schlecht = max(0, _schlecht - 3 * dt);
      if (_gutSeit < 0) _gutSeit = jetzt;
      if (steht) {
        if (jetzt - _gutSeit < .6) return;
        steht = verloren = false;
        _schlecht = 0;
        _gerufen = 0;
        _neu(jetzt);
        _letzte = jetzt;
        hinweis = null;
        sag('wieder_da');
      }
    } else {
      _gutSeit = -1;
      _schlecht += dt;
      if (!steht && _schlecht > gnade) {
        steht = true;
        _stehtSeit = jetzt;
      }
      if (steht) {
        verloren = jetzt - _stehtSeit > 8;
        // Erst öfter, dann immer seltener rufen
        if (jetzt - _letzte > 5.0 * (1 << min(3, _gerufen))) {
          _gerufen++;
          _ruf(f, jetzt, abstand: 0);
        }
        return;
      }
      if (f != 'nicht_da' && _schlecht > 1.2) _ruf(f, jetzt, abstand: 5);
    }
    if (zaehlt(u)) {
      if (f == null) _zaehle(p!, wert!, jetzt);
    } else {
      _laufe(dt);
    }
  }

  void _suche(Punkte? p, Punkte? voll, double jetzt) {
    final lange = jetzt - _anfang!;
    verloren = lange > 12;
    var f = p == null || zaehlt(u) && messe(u.mess!, p) == null ? 'nicht_da' : _haltung(p);
    if (f == null && lange < 7) f = _dreh(voll!);
    if (f != null) {
      _gutSeit = -1;
      if (lange > 3 && jetzt - _letzte > 6.0 * (1 << min(3, _gerufen))) {
        _gerufen++;
        _ruf(f, jetzt, abstand: 0);
      }
      return;
    }
    if (_gutSeit < 0) _gutSeit = jetzt;
    if (jetzt - _gutSeit < .9) return;
    zustand = Zustand.uebt;
    verloren = false;
    _gerufen = 0;
    hinweis = null;
    _neu(jetzt);
    _letzte = jetzt;
    sag('sehe');
  }

  /// Zeit läuft, weil jemand mitmacht
  void _laufe(double dt) {
    final vorher = gelaufen, alt = gemacht;
    gelaufen += dt;
    gemacht = min(ziel, (u.halten ? gelaufen : gelaufen / u.sekunden).floor());
    if (!u.halten && gemacht > alt && gemacht <= 20) sag('zahl_$gemacht');
    if (u.halten && ziel >= 20 && vorher < ziel - 10 && gelaufen >= ziel - 10) sag('noch_10');
  }

  void _zaehle(Punkte p, double wert, double jetzt) {
    final roh = (wert - _ruhe) / (_weit - _ruhe);
    final q = _q = _q == null ? roh : _q! + (roh - _q!) * .55;
    final f = _falsch(p);
    if (f == null) {
      _fehlerSeit.clear();
    } else if (jetzt - (_fehlerSeit[f] ??= jetzt) > 1.5 && jetzt - (_fehlerGesagt[f] ?? -99) > 8 && jetzt - _letzte > 1.8) {
      _fehlerGesagt[f] = jetzt;
      _ruf(f, jetzt, abstand: 0);
    }
    if (_oben) {
      if (q <= min(.38, schwelle * .55)) {
        final dauer = jetzt - _seit;
        if (dauer < .4) return _neu(jetzt); // so schnell ist niemand, die Erkennung hat gezuckt
        gemacht++;
        final schnell = !u.springt && gemacht > 1 && dauer < u.sekunden * .25;
        _neu(jetzt);
        _letzte = jetzt;
        sag(schnell ? 'langsamer' : 'zahl_$gemacht');
        if (schnell) {
          hinweis = 'langsamer';
          _hinweisBis = jetzt + 2.5;
        }
      } else if (jetzt - _obenSeit > 5) {
        _obenSeit = jetzt;
        _ruf('zurueck', jetzt);
      }
      return;
    }
    _spitze = max(_spitze, q);
    if (q >= schwelle) {
      _oben = true;
      _obenSeit = jetzt;
      return;
    }
    if (jetzt - _seit < 5 + _gemahnt * 5) return;
    if (_spitze < .22) {
      verloren = _gemahnt >= 3;
      if (_gemahnt < 3) {
        _gemahnt++;
        _ruf('los', jetzt);
      }
    } else if (_gemahnt < 2) {
      _gemahnt++;
      _ruf(u.mehr, jetzt);
    } else {
      schwelle = max(.35, _spitze * .85); // mehr geht heute nicht, das Erreichte zählt
      _oben = true;
      _obenSeit = jetzt;
      _letzte = -99;
      _ruf('reicht', jetzt);
    }
  }
}
