import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:strichfit/dauer.g.dart';
import 'package:strichfit/dehnen.dart';
import 'package:strichfit/kalorien.dart';
import 'package:strichfit/main.dart';
import 'package:strichfit/nachrichten.dart';
import 'package:strichfit/plan.dart';
import 'package:strichfit/speicher.dart';
import 'package:strichfit/teile.dart';
import 'package:strichfit/texte.dart';
import 'package:strichfit/training.dart';
import 'package:strichfit/uebungen.dart';
import 'package:strichfit/zeit.dart';

final bilder = Platform.environment['BILDER']; // Ordner für Bildschirmfotos

Aufgabe dosisFuer(Uebung u) => dosis(u, const Profil(niveau: 3), 0);

void main() {
  final gesagt = <String>[];
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('strichfit'), (r) async {
      if (r.method == 'sprich') gesagt.add(r.arguments as String);
      return null;
    });
    final flutter = File(Platform.resolvedExecutable).parent.path.split('/bin/cache').first;
    Future<void> lade(String name, List<String> pfade) async {
      final l = FontLoader(name);
      for (final p in pfade) {
        l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
      }
      await l.load();
    }

    final o = '$flutter/bin/cache/artifacts/material_fonts';
    await lade('Titel', ['assets/Oswald.ttf']);
    await lade('Roboto', ['Regular', 'Medium', 'Bold'].map((n) => '$o/Roboto-$n.ttf').toList());
    await lade('MaterialIcons', ['$o/MaterialIcons-Regular.otf']);
  });

  Future<Speicher> starte(WidgetTester t, {Profil? p, int lang = 0, double schrift = 1.3, Size g = const Size(360, 640), bool kamera = false}) async {
    t.view.physicalSize = g * 2;
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = schrift;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    gesagt.clear();
    final s = Speicher()..jetzt = () => DateTime(2027, 1, 4, 10);
    await s.lade();
    sprache = lang;
    s.kamera = kamera;
    if (p != null) s.setzeProfil(p);
    await t.pumpWidget(RepaintBoundary(key: const Key('bild'), child: StrichFit(s)));
    await t.pump(const Duration(milliseconds: 50));
    return s;
  }

  Future<void> foto(WidgetTester t, String name) async {
    if (bilder == null) return;
    await t.runAsync(() async {
      final i = await t.renderObject<RenderRepaintBoundary>(find.byKey(const Key('bild'))).toImage(pixelRatio: 1.5);
      File('$bilder/$name.png').writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Future<void> warte(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tippe(WidgetTester t, String text) async {
    final f = find.text(text);
    for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await t.pump();
    }
    await t.ensureVisible(f.first);
    await t.pump();
    await t.tap(f.first);
    await warte(t);
  }

  test('Texte und Stimmen sind vollständig', () {
    for (final u in alleUebungen) {
      for (final a in ['n_', 'a_', 'w_']) {
        expect(texte, contains('$a${u.id}'));
      }
    }
    final code = Directory('lib').listSync().whereType<File>().map((f) => f.readAsStringSync()).join();
    for (final m in RegExp(r"\bx(?:mit)?\('([a-zA-Z_0-9]+)'").allMatches(code)) {
      expect(texte.containsKey(m[1]) || ansagen.containsKey(m[1]), isTrue, reason: m[1]);
    }
    for (final m in RegExp(r"(?:sprich|sag|_ruf)\('([a-z_0-9]+)'").allMatches(code)) {
      expect(ansagen, contains(m[1]));
    }
    expect(ansagen.keys, containsAll({for (final u in alleUebungen) u.mehr}));
    for (final (n, w) in [('h', Hinweis.values), ('z', Ziel.values), ('m', Muskel.values), ('ger', Geraet.values), ('g', Geschlecht.values)]) {
      for (final e in w) {
        expect(texte, contains('${n}_${e.name}'));
      }
    }
    for (final MapEntry(:key, :value) in {...texte, ...ansagen}.entries) {
      Set<String> platz(String s) => RegExp(r'\{\w+\}').allMatches(s).map((m) => m[0]!).toSet();
      expect(platz(value.$1), platz(value.$2), reason: key);
      expect(platz(value.$1), platz(value.$3), reason: key);
    }
    for (final a in Art.values) {
      expect(texte, contains('tag_${a.name}'));
      expect(texte, contains('er_${a.name}'));
    }
    for (var i = 1; i <= motivationen; i++) {
      expect(texte, contains('mot_$i'));
    }
    for (var i = 0; i < sprachen.length; i++) {
      for (final k in gesprochen(i).keys) {
        final n = '${sprachen[i]}/$k';
        expect(dauer[n], greaterThan(.3), reason: n);
        expect(File('assets/stimme/$n.m4a').lengthSync(), greaterThan(1000));
      }
    }
  });

  for (var l = 0; l < sprachen.length; l++) {
    testWidgets('Ganzer Weg in ${sprachNamen[l]} auf kleinem Handy mit großer Schrift', (t) async {
      final s = await starte(t, lang: l);
      await foto(t, '${l}_1');
      await tippe(t, x('weiter_knopf'));
      expect(find.text(x('bitte_antwort')), findsOneWidget);
      await tippe(t, x('nein'));
      await tippe(t, x('weiter_knopf'));
      await tippe(t, x('z_sixpack'));
      for (var i = 0; i < 6; i++) {
        await t.ensureVisible(find.byTooltip(x('weniger')).first);
        await t.tap(find.byTooltip(x('weniger')).first);
        await t.pump();
      }
      await foto(t, '${l}_2');
      await tippe(t, x('weiter_knopf'));
      await tippe(t, x('ger_hanteln'));
      await tippe(t, x('m_bauch'));
      await foto(t, '${l}_3');
      await tippe(t, x('fertig'));
      expect(s.profil!.wunsch, 69);
      expect(s.profil!.geraete, {Geraet.hanteln});
      await foto(t, '${l}_4');
      await tippe(t, x('beste_zeit'));
      await foto(t, '${l}_13');
      await tippe(t, x('frei_woche'));
      await foto(t, '${l}_14');
      await tippe(t, x('speichern'));
      expect((s.zeitenGesagt, s.erinnern, s.motivieren), (true, true, true));
      expect(find.text('17:00'), findsOneWidget);
      await tippe(t, x('essen'));
      expect(find.text(x('min_text')), findsOneWidget);
      await foto(t, '${l}_5');
      await t.pageBack();
      await warte(t);
      await tippe(t, x('uebungen'));
      await foto(t, '${l}_6');
      await tippe(t, x('n_kniebeuge'));
      await foto(t, '${l}_7');
      await t.tap(find.byTooltip(x('zurueck_knopf')).last);
      await warte(t);
      await t.pageBack();
      await warte(t);
      await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
      await warte(t);
      await t.tap(find.byTooltip(x('einstellungen')));
      await warte(t);
      await foto(t, '${l}_8');
      await t.pageBack();
      await warte(t);

      await tippe(t, x('start'));
      final z = t.state<TrainingState>(find.byType(Training));
      final phasen = <Phase>{};
      for (var i = 0; i < 40000 && z.phase != Phase.ende; i++) {
        z.weiter(.1);
        if (phasen.add(z.phase) || i % 50 == 0) await t.pump();
        if (i == 30) await foto(t, '${l}_9');
        if (z.phase == Phase.uebt && z.gemacht == 5 && z.nr == 1 && z.satz == 1) await foto(t, '${l}_10');
      }
      expect(phasen, containsAll([Phase.bereit, Phase.uebt, Phase.pause]));
      await warte(t);
      await foto(t, '${l}_11');
      expect(gesagt, containsAll(['${sprachen[l]}/zahl_5', '${sprachen[l]}/ende']));
      expect(gesagt.every((g) => g.startsWith(sprachen[l]) && dauer.containsKey(g)), isTrue);
      await tippe(t, x('richtig'));
      expect(s.fertig, [s.heute]);
      expect(s.fortschritt, 1);
      expect(find.text(x('heute_fertig')), findsOneWidget);
      expect(nachrichten(s).every((n) => tagNummer(n.zeit) > s.heute), isTrue);

      // Nach einem Neustart ist alles noch da.
      final n = Speicher()..jetzt = s.jetzt;
      await n.lade();
      expect((n.profil!.wunsch, n.fertig.single, n.fortschritt, sprache), (69, s.heute, 1, l));
    });
  }

  testWidgets('Schmerz stoppt, Überspringen und Pause gehen, alle Übungen passen auf den Schirm', (t) async {
    for (var l = 0; l < 3; l++) {
      await starte(t, p: const Profil(niveau: 3), lang: l);
      final s = Speicher()..profil = const Profil(niveau: 3);
      final n = t.state<NavigatorState>(find.byType(Navigator).first);
      n.push(MaterialPageRoute<void>(builder: (_) => Training(s, [for (final u in alleUebungen) dosisFuer(u)], kamera: false)));
      await warte(t);
      final z = t.state<TrainingState>(find.byType(Training));
      z.weiter(1);
      await tippe(t, x('pause_knopf'));
      final vorher = z.t;
      await warte(t);
      expect(z.t, vorher);
      await tippe(t, x('weitermachen'));
      await tippe(t, x('schmerz_knopf'));
      expect(gesagt.last, '${sprachen[l]}/schmerz');
      await foto(t, '${l}_12');
      await tippe(t, x('schmerz_weiter'));
      expect(z.nr, 1);
      while (z.nr < alleUebungen.length - 1) {
        await tippe(t, x('gleich_los'));
        expect(z.phase, Phase.uebt);
        final nr = z.nr;
        await t.tap(find.text(x('ueberspringen'))); // zu früh getippt: nichts passiert
        expect(z.nr, nr);
        z.weiter(2);
        await t.pump();
        await tippe(t, x('ueberspringen'));
      }
      expect(find.byType(Knopf), findsNWidgets(3));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Dehnen: Spagat üben, Schmerz macht Pause, alles bleibt gespeichert', (t) async {
    for (var l = 0; l < 3; l++) {
      final s = await starte(t, p: const Profil(), lang: l);
      await tippe(t, x('dehnen'));
      await foto(t, '${l}_d1');
      await tippe(t, x('dehn_spagat'));
      await foto(t, '${l}_d2');
      s.aendere(() => s.dehnen = s.dehnen.mit(schritt: 4, gut: 5, seit: s.heute - 14, letzte: s.heute - 2));
      await warte(t);
      await foto(t, '${l}_d3');
      await t.tap(find.byType(Knopf).last);
      await warte(t);
      var z = t.state<TrainingState>(find.byType(Training));
      for (var i = 0; i < 20000 && z.phase != Phase.ende; i++) {
        z.weiter(.1);
        if (i % 50 == 0) await t.pump();
        if (z.phase == Phase.uebt && z.u.id == 'spagathoch' && z.gemacht == 5 && z.satz == 1) await foto(t, '${l}_d4');
      }
      await warte(t);
      await foto(t, '${l}_d5');
      await tippe(t, x('dg_locker'));
      expect((s.schritt, s.dehnen.gut, s.fertig.length), (5, 0, 0));
      s.jetzt = () => DateTime(2027, 1, 6, 10);
      s.aendere(() {});
      await t.pump(const Duration(seconds: 7)); // die Meldung unten ist wieder weg
      await warte(t);
      await t.tap(find.byType(Knopf).last);
      await warte(t);
      z = t.state<TrainingState>(find.byType(Training));
      await tippe(t, x('schmerz_knopf'));
      expect(find.text(x('schmerz_weiter')), findsNothing);
      await foto(t, '${l}_d6');
      await tippe(t, x('schmerz_ende'));
      expect((s.schritt, s.dehnen.pausiert(s.heute + 2), s.dehnen.pausiert(s.heute + 3)), (4, true, false));
      expect(find.text(x('dehn_zu')), findsOneWidget);
      await foto(t, '${l}_d7');
      final n = Speicher()..jetzt = s.jetzt;
      await n.lade();
      expect((n.dehnen.ziel, n.dehnen.schritt, n.dehnen.pauseBis), (Dehnziel.spagat, 4, s.dehnen.pauseBis));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Unter 18: kein Abnehmen, kein Wunschgewicht, keine Kalorien', (t) async {
    final s = await starte(t, p: const Profil(alter: 14, groesse: 165, gewicht: 60, ziel: Ziel.sixpack));
    expect(find.textContaining('kcal'), findsNothing);
    await tippe(t, x('essen'));
    expect(find.textContaining('kcal'), findsNothing);
    expect(find.text(x('h_jung')), findsOneWidget);
    await t.pageBack();
    await warte(t);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 900));
    await warte(t);
    await t.tap(find.byTooltip(x('einstellungen')));
    await warte(t);
    await tippe(t, '${x('profil')} / ${x('ziel')}');
    await tippe(t, x('weiter_knopf'));
    expect(find.text(x('z_abnehmen')), findsNothing);
    expect(find.text(x('wunsch')), findsNothing);
    expect(s.profil!.jung, isTrue);
  });

  test('Nachrichten: höchstens drei am Tag, nicht nachts, klingen langsam aus', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Speicher()..jetzt = () => DateTime(2027, 3, 20, 7);
    await s.lade();
    s.setzeProfil(const Profil());
    s
      ..erinnern = true
      ..motivieren = true;
    for (var f = 1; f < 64; f++) {
      s.zeiten = Tageszeiten(woche: {for (var i = 0; i < 6; i++) if (f >> i & 1 == 1) i}, ende: {f % 6});
      final l = nachrichten(s), jeTag = <int, int>{};
      for (final n in l) {
        jeTag.update(tagNummer(n.zeit), (v) => v + 1, ifAbsent: () => 1);
        expect(n.zeit.hour, inInclusiveRange(6, 22));
      }
      expect(jeTag.values.every((n) => n <= 3), isTrue);
      expect(l.where((n) => tagNummer(n.zeit) >= s.heute + 7).length, 7);
    }
    s
      ..erinnern = false
      ..motivieren = false;
    expect(nachrichten(s), isEmpty);
  });

  test('Alter Stand ohne Zeiten bleibt lesbar', () async {
    SharedPreferences.setMockInitialValues({
      'stand': '{"sprache":"de","profil":{"alter":25,"groesse":175,"gewicht":75,"wunsch":70,"tage":84,"proWoche":3,"niveau":1,"geschlecht":"mann","ziel":"sixpack","vorsicht":false,"geraete":["hanteln"],"fokus":["bauch"]},"aus":["plank"],"fortschritt":2,"start":20800,"fertig":[20800],"stimme":true,"kamera":true,"erinnern":7}'
    });
    final s = Speicher();
    await s.lade();
    expect((s.profil!.wunsch, s.fortschritt, s.fertig.single, s.zeitenGesagt), (70, 2, 20800, false));
  });

  test('Fortschritt: rauf nach leichten, runter nach schweren Einheiten', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Speicher();
    await s.lade();
    s.setzeProfil(const Profil());
    s.jetzt = () => DateTime.now().add(const Duration(days: 1)); // leichter Tag
    s.trainiert(2);
    expect(s.fortschritt, 0);
    s.jetzt = DateTime.now;
    expect([for (var i = 0; i < 4; i++) s.trainiert(2)], [false, false, false, true]);
    expect(s.profil!.niveau, 2);
    for (var i = 0; i < 4; i++) {
      s.trainiert(-1);
    }
    expect(s.profil!.niveau, 1);
  });
}
