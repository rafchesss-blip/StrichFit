/// StrichFit: ein strenger Trainer, der zählt, zuschaut und auf gesunde Grenzen achtet.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dehn_seite.dart';
import 'figur.dart';
import 'kalorien.dart';
import 'plan.dart';
import 'profil_seite.dart';
import 'speicher.dart';
import 'teile.dart';
import 'texte.dart';
import 'trainer.dart';
import 'training.dart';
import 'uebungen.dart';
import 'zeiten_seite.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final s = Speicher();
  await s.lade();
  s.planeNachrichten();
  runApp(StrichFit(s));
}

class StrichFit extends StatelessWidget {
  final Speicher s;
  const StrichFit(this.s, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'StrichFit',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: tartan, primary: tartan, surface: kreide, onSurface: tinte),
          scaffoldBackgroundColor: kreide,
          sliderTheme: const SliderThemeData(activeTrackColor: tartan, inactiveTrackColor: linie, thumbColor: tinte),
        ),
        builder: (c, kind) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: kIsWeb ? ColoredBox(color: linie, child: Center(child: SizedBox(width: min(560, MediaQuery.sizeOf(c).width), child: kind))) : kind!),
        home: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: ListenableBuilder(listenable: s, builder: (_, _) => s.profil == null ? ProfilSeite(s, () {}) : Start(s)),
        ),
      );
}

void _oeffne(BuildContext c, Widget seite) => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => seite));

class Start extends StatelessWidget {
  final Speicher s;
  const Start(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = s.profil!, plan = s.plan, e = essen(p);
    final art = s.art, fertig = s.heuteFertig, vorbei = s.tag > p.tage;
    final sekunden = plan.fold(0.0, (n, a) => n + a.saetze * (a.menge * (a.u.halten ? 1 : a.u.sekunden) + pause(p, art)));
    final text = plan.isEmpty
        ? x('plan_leer')
        : fertig
            ? x('heute_fertig')
            : '${x('tag_${art.name}')}\n${xmit('heute_plan', {'n': plan.length, 'min': (sekunden / 60).ceil()})}';
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(
          height: max(430, MediaQuery.sizeOf(context).height * .62),
          child: Stack(children: [
            const Positioned.fill(child: CustomPaint(painter: Bahn())),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(x('z_${p.ziel.name}'), style: titel(32, kreide))),
                    IconButton(icon: const Icon(Icons.settings), color: kreide, iconSize: 28, tooltip: x('einstellungen'), onPressed: () => _oeffne(context, Einstellungen(s))),
                  ]),
                  Text(vorbei ? xmit('ziel_erreicht', {'alle': p.tage}) : xmit('tag_von', {'n': s.tag, 'alle': p.tage}), style: schrift(17, kreide, FontWeight.w600)),
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Vorturner(plan.isEmpty ? uebung('kniebeuge') : plan[min(1, plan.length - 1)].u, dunkel: true))),
                  Text(text, style: schrift(18, kreide, FontWeight.w600)),
                  const SizedBox(height: 12),
                  Knopf(x(fertig ? 'doch' : 'start'), plan.isEmpty ? null : () => _oeffne(context, Training(s, plan, kamera: s.kamera)), farbe: gelb, schriftfarbe: tinte, hoch: 68),
                ]),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _woche(p),
            const SizedBox(height: 6),
            Text('${xmit('geschafft_zahl', {'n': s.fertig.length})}   ${xmit('serie', {'n': s.serie})}', style: schrift(15.5, grau)),
            const SizedBox(height: 16),
            _zeile(context, x('beste_zeit'), zeitHeute(s), ZeitenSeite(s)),
            _zeile(context, x('dehnen'), dehnZeile(s), DehnSeite(s)),
            _zeile(context, x('essen'), e.min == null ? x('ohne_zahlen') : xmit('kcal_spanne', {'min': e.min!, 'max': e.max!}), EssenSeite(s)),
            _zeile(context, x('uebungen'), '${plan.map((a) => x('n_${a.u.id}')).take(3).join(', ')}…', Liste(s)),
          ]),
        ),
      ]),
    );
  }

  Widget _woche(Profil p) {
    final heute = s.jetzt(), montag = DateTime(heute.year, heute.month, heute.day - heute.weekday + 1);
    return Row(children: [
      for (var i = 0; i < 7; i++)
        Expanded(child: () {
          final d = DateTime(montag.year, montag.month, montag.day + i), art = artAm(tagNummer(d), p, s.start), war = s.fertig.contains(tagNummer(d)), dran = tagNummer(d) >= s.start;
          return Column(children: [
            Text(x('wochentage')[i], style: schrift(15, i == heute.weekday - 1 ? tartan : grau, FontWeight.w700)),
            const SizedBox(height: 5),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: war ? tartan : null, shape: BoxShape.circle, border: Border.all(color: war || dran ? tartan : linie, width: 2)),
              // Je mehr Balken, desto härter der Tag
              child: war
                  ? const Icon(Icons.check, color: kreide, size: 20)
                  : !dran
                      ? null
                      : Semantics(
                          label: x('tag_${art.name}'),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            for (var b = 0; b < 3; b++) Container(width: 4, height: 6.0 + 4 * b, margin: const EdgeInsets.fromLTRB(1, 0, 1, 9), color: b <= art.index ? tartan : linie),
                          ]),
                        ),
            ),
          ]);
        }()),
    ]);
  }

  Widget _zeile(BuildContext c, String kopf, String unten, Widget seite) => InkWell(
        onTap: () => _oeffne(c, seite),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: linie, width: 2))),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(kopf, style: schrift(15.5, grau)), Text(unten, style: titel(23), maxLines: 2, overflow: TextOverflow.ellipsis)])),
            const Icon(Icons.chevron_right, size: 30),
          ]),
        ),
      );
}

AppBar _kopf(String t) => AppBar(title: Text(t, style: titel(26, kreide)), backgroundColor: tartan, foregroundColor: kreide);

class EssenSeite extends StatelessWidget {
  final Speicher s;
  const EssenSeite(this.s, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.profil!, e = essen(p);
    Widget zahl(int n, String was, Color f) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [Text('$n', style: titel(68, f)), const SizedBox(width: 8), Text(sprache == 1 ? 'ккал' : 'kcal', style: titel(26, f))]),
            Text(was, style: schrift(17)),
          ]),
        );
    return Scaffold(
      appBar: _kopf(x('essen')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), children: [
          if (e.min != null) ...[
            zahl(e.min!, x('min_text'), tartan),
            zahl(e.max!, x('max_text'), tinte),
            Text(xmit('eiweiss', {'min': e.eiweissMin!, 'max': e.eiweissMax!}), style: schrift(17)),
            if (e.fruehestens != null && !e.hinweise.contains(Hinweis.zuSchnell)) Merke(xmit('frueh', {'tage': e.fruehestens!})),
          ] else
            Text(x('satt'), style: titel(26)),
          for (final h in e.hinweise)
            Merke(xmit('h_${h.name}', {'tage': e.fruehestens ?? 0, 'kg': p.wunschMin}), stark: {Hinweis.zuSchnell, Hinweis.untergewicht, Hinweis.vorsicht}.contains(h)),
          if (e.min != null) Merke(x('geschaetzt')),
          const SizedBox(height: 16),
          Text(x('kein_arzt'), style: schrift(15, grau)),
        ]),
      ),
    );
  }
}

class Liste extends StatefulWidget {
  final Speicher s;
  const Liste(this.s, {super.key});
  @override
  State<Liste> createState() => _ListeState();
}

class _ListeState extends State<Liste> {
  final _auswahl = <String>[];
  Muskel? _nur;

  /// Warum eine Übung nicht im Plan ist, und ob man sie trotzdem machen darf
  (String?, bool) _grund(Uebung u) {
    final p = widget.s.profil!;
    if (p.vorsicht && u.schwer > 1 || u.springt && p.sanft) return (x('gesperrt'), false);
    if (u.geraet != null && !p.geraete.contains(u.geraet)) return (xmit('braucht', {'g': x('ger_${u.geraet!.name}')}), false);
    if (u.schwer > p.niveau) return (xmit('spaeter', {'n': u.schwer}), true);
    return (null, true);
  }

  void _waehle(Uebung u) => setState(() {
        if (_auswahl.remove(u.id)) return;
        if (_auswahl.length >= 8) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(x('zu_viele'), style: schrift(16, kreide))));
          return;
        }
        _auswahl.add(u.id);
      });

  void _zeige(Uebung u) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: kreide,
        builder: (c) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(x('n_${u.id}'), style: titel(30))),
                IconButton(icon: const Icon(Icons.close), iconSize: 30, color: tinte, tooltip: x('zurueck_knopf'), onPressed: () => Navigator.pop(c)),
              ]),
              Text(u.muskeln.map((m) => x('m_${m.name}')).join(', '), style: schrift(16, grau)),
              SizedBox(height: 230, child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Vorturner(u))),
              Text(x('a_${u.id}'), style: schrift(18)),
              Merke(x('w_${u.id}'), stark: true),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Scaffold(
      appBar: _kopf(x('uebungen')),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 12), child: Text(x('liste_text'), style: schrift(16))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Wahl([for (final m in Muskel.values) (m, x('m_${m.name}'))], (m) => _nur == m, (m) => setState(() => _nur = _nur == m ? null : m)),
            ),
            for (final u in alleUebungen)
              if (!u.eigen && (_nur == null || u.muskeln.contains(_nur))) _reihe(s, u),
          ]),
        ),
        if (_auswahl.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Knopf(xmit('auswahl_start', {'n': _auswahl.length}), () {
                final plan = [for (final id in _auswahl) dosis(uebung(id), s.profil!, s.fortschritt)];
                _oeffne(context, Training(s, plan, kamera: s.kamera));
              }, farbe: tartan),
            ),
          ),
      ]),
    );
  }

  Widget _reihe(Speicher s, Uebung u) {
    final (grund, darf) = _grund(u);
    final an = !s.aus.contains(u.id), drin = _auswahl.contains(u.id);
    return InkWell(
      onTap: () => _zeige(u),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: linie))),
        child: Row(children: [
          Opacity(opacity: darf ? 1 : .4, child: SizedBox(width: 74, height: 62, child: CustomPaint(painter: Figur(u, .5)))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x('n_${u.id}'), style: titel(19)),
              Text(grund ?? (an ? [xmit('stufe', {'n': u.schwer}), if (Trainer.zaehlt(u)) x('mit_kamera')].join(', ') : x('aus_text')), style: schrift(14.5, grau)),
            ]),
          ),
          if (grund == null) Semantics(label: x('im_plan'), child: Switch(value: an, activeTrackColor: tartan, onChanged: (v) => s.aendere(() => setState(() => v ? s.aus.remove(u.id) : s.aus.add(u.id))))),
          if (darf) IconButton(icon: Icon(drin ? Icons.check_circle : Icons.add_circle_outline), color: drin ? tartan : tinte, iconSize: 30, tooltip: x('n_${u.id}'), onPressed: () => _waehle(u)),
        ]),
      ),
    );
  }
}

class Einstellungen extends StatelessWidget {
  final Speicher s;
  const Einstellungen(this.s, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (_, _) => Scaffold(
          appBar: _kopf(x('einstellungen')),
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Knopf('${x('profil')} / ${x('ziel')}', () => _oeffne(context, Builder(builder: (c) => ProfilSeite(s, () => Navigator.pop(c))))),
              const SizedBox(height: 24),
              Text(x('sprache'), style: schrift(16, tinte, FontWeight.w600)),
              const SizedBox(height: 10),
              Wahl([for (var i = 0; i < sprachen.length; i++) (i, sprachNamen[i])], (i) => sprache == i, (i) => s.aendere(() => sprache = i)),
              const SizedBox(height: 14),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(x('stimme'), style: schrift(17)), value: s.stimme, onChanged: (v) => s.aendere(() => s.stimme = v)),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(x('kamera'), style: schrift(17)), value: s.kamera, onChanged: (v) => s.aendere(() => s.kamera = v)),
              const SizedBox(height: 14),
              Knopf(x('zeiten'), () => _oeffne(context, ZeitenSeite(s)), farbe: linie, schriftfarbe: tinte),
              const SizedBox(height: 26),
              Text(x('kein_arzt'), style: schrift(15, grau)),
            ]),
          ),
        ),
      );
}
