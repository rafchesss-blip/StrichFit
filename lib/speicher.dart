/// Was sich die App merkt. Alles liegt nur auf dem Handy.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dauer.g.dart';
import 'dehnen.dart';
import 'geraet.dart';
import 'kalorien.dart';
import 'nachrichten.dart';
import 'plan.dart';
import 'texte.dart' as tx;
import 'uebungen.dart';
import 'zeit.dart';

class Speicher extends ChangeNotifier {
  Profil? profil;
  Set<String> aus = {}; // Übungen, die nicht in den Plan sollen
  int fortschritt = 0, start = 0;
  List<int> fertig = []; // Tage mit Training
  bool stimme = true, kamera = true;
  Tageszeiten zeiten = const Tageszeiten();
  bool zeitenGesagt = false, erinnern = false, motivieren = false;
  Dehnstand dehnen = const Dehnstand();
  DateTime Function() jetzt = DateTime.now;
  SharedPreferences? _p;

  /// Der Schritt zum Spagat, höchstens so weit, wie es das Profil erlaubt
  int get schritt => dehnen.schritt.clamp(1, max(1, hoechsterSchritt(profil!)));

  int get heute => tagNummer(jetzt());
  bool get heuteFertig => fertig.contains(heute);
  int get tag => heute - start + 1;
  Art get art => artAm(heute, profil!, start);

  /// Tage am Stück mit Training, heute zählt erst, wenn es geschafft ist.
  int get serie {
    var n = 0;
    for (var d = heuteFertig ? heute : heute - 1; fertig.contains(d); d--) {
      n++;
    }
    return n;
  }

  Future<void> lade() async {
    _p = await SharedPreferences.getInstance();
    final roh = _p!.getString('stand');
    if (roh == null) {
      tx.sprache = max(0, tx.sprachen.indexOf(PlatformDispatcher.instance.locale.languageCode));
      if (!tx.sprachen.contains(PlatformDispatcher.instance.locale.languageCode)) tx.sprache = 2;
      return;
    }
    try {
      final j = jsonDecode(roh) as Map<String, dynamic>;
      tx.sprache = tx.sprachen.indexOf(j['sprache'] as String).clamp(0, tx.sprachen.length - 1);
      profil = _profil(j['profil'] as Map<String, dynamic>);
      aus = {...(j['aus'] as List).cast<String>()};
      fortschritt = j['fortschritt'] as int;
      start = j['start'] as int;
      fertig = (j['fertig'] as List).cast<int>().toList();
      stimme = j['stimme'] as bool;
      kamera = j['kamera'] as bool;
      if (j['zeiten'] case final Map<String, dynamic> z) {
        zeitenGesagt = true;
        zeiten = Tageszeiten(essen: (z['essen'] as List).cast<int>().toList(), schlafen: z['schlafen'] as int, woche: {...(z['woche'] as List).cast<int>()}, ende: {...(z['ende'] as List).cast<int>()});
        erinnern = z['erinnern'] as bool;
        motivieren = z['motivieren'] as bool;
      }
      if (j['dehnen'] case final Map<String, dynamic> d) {
        dehnen = Dehnstand(ziel: Dehnziel.values.byName(d['ziel'] as String), schritt: d['schritt'] as int, gut: d['gut'] as int, seit: d['seit'] as int, letzte: d['letzte'] as int, pauseBis: d['pauseBis'] as int);
      }
    } on Object catch (e) {
      debugPrint('Stand nicht lesbar, fange neu an: $e');
      profil = null;
    }
  }

  void aendere(void Function() was) {
    was();
    notifyListeners();
    final p = profil;
    if (p == null) return;
    planeNachrichten();
    unawaited(_p?.setString('stand', jsonEncode({
      'sprache': tx.sprachen[tx.sprache], 'profil': _map(p), 'aus': [...aus], 'fortschritt': fortschritt, 'start': start,
      'fertig': fertig, 'stimme': stimme, 'kamera': kamera,
      if (zeitenGesagt) 'zeiten': {'essen': zeiten.essen, 'schlafen': zeiten.schlafen, 'woche': [...zeiten.woche], 'ende': [...zeiten.ende], 'erinnern': erinnern, 'motivieren': motivieren},
      'dehnen': {'ziel': dehnen.ziel.name, 'schritt': dehnen.schritt, 'gut': dehnen.gut, 'seit': dehnen.seit, 'letzte': dehnen.letzte, 'pauseBis': dehnen.pauseBis},
    })));
  }

  /// Neues Ziel oder andere Tage: Die Zählung beginnt von vorn.
  void setzeProfil(Profil p) => aendere(() {
        final alt = profil;
        if (alt == null || alt.ziel != p.ziel || alt.tage != p.tage) start = heute;
        if (alt == null || alt.niveau != p.niveau) fortschritt = 0;
        profil = p;
      });

  List<Aufgabe> get plan => einheit(fertig.length, profil!, fortschritt: fortschritt, aus: aus, art: art);

  /// [gefuehl]: 2 zu leicht, 1 genau richtig, -1 zu schwer. true: eine Stufe aufgestiegen.
  bool trainiert(int gefuehl) {
    var auf = false;
    final leicht = art == Art.leicht;
    aendere(() {
      fertig.add(heute);
      // Ein leichter Tag soll leicht sein, das macht den Plan nicht schwerer.
      if (leicht && gefuehl > 0) return;
      fortschritt += gefuehl;
      final p = profil!;
      if (fortschritt >= 8 && p.niveau < 3 && !p.vorsicht) {
        profil = _profil({..._map(p), 'niveau': p.niveau + 1});
        fortschritt = 0;
        auf = true;
      } else if (fortschritt <= -4) {
        if (p.niveau > 1) profil = _profil({..._map(p), 'niveau': p.niveau - 1});
        fortschritt = p.niveau > 1 ? 0 : -4;
      }
    });
    return auf;
  }

  /// Nach dem Dehnen. true: ein Schritt weiter
  bool gedehnt(Dehnziel was, Gefuehl g, {bool voll = true}) {
    final alt = schritt;
    aendere(() => dehnen = dehnen.mit(schritt: alt).nach(was, g, heute, hoechsterSchritt(profil!), voll: voll));
    return schritt > alt;
  }

  /// Gibt Android die Nachrichten der nächsten zwei Wochen. Bei jedem Öffnen und jeder Änderung neu, damit sie zum Stand passen.
  void planeNachrichten() {
    if (kIsWeb || profil == null || !zeitenGesagt) return; // Im Browser geht das ohne eigenen Server nicht.
    android('plane', jsonEncode([for (final n in nachrichten(this)) {'z': n.zeit.millisecondsSinceEpoch, 't': n.titel, 'x': n.text}]));
  }

  /// Spricht eine Ansage und gibt ihre Länge in Sekunden zurück.
  double sprich(String name) {
    if (!stimme) return 0;
    final d = '${tx.sprachen[tx.sprache]}/$name';
    android('sprich', d);
    return dauer[d] ?? 0;
  }
}

Map<String, dynamic> _map(Profil p) => {
      'alter': p.alter, 'groesse': p.groesse, 'gewicht': p.gewicht, 'wunsch': p.wunsch, 'tage': p.tage, 'proWoche': p.proWoche, 'niveau': p.niveau,
      'geschlecht': p.geschlecht.name, 'ziel': p.ziel.name, 'vorsicht': p.vorsicht, 'geraete': [for (final g in p.geraete) g.name], 'fokus': [for (final m in p.fokus) m.name],
    };

Profil _profil(Map<String, dynamic> j) => Profil(
      alter: j['alter'] as int, groesse: j['groesse'] as int, gewicht: j['gewicht'] as int, wunsch: j['wunsch'] as int, tage: j['tage'] as int,
      proWoche: j['proWoche'] as int, niveau: j['niveau'] as int, geschlecht: Geschlecht.values.byName(j['geschlecht'] as String), ziel: Ziel.values.byName(j['ziel'] as String),
      vorsicht: j['vorsicht'] as bool, geraete: {for (final g in j['geraete'] as List) Geraet.values.byName(g as String)}, fokus: {for (final m in j['fokus'] as List) Muskel.values.byName(m as String)},
    );
