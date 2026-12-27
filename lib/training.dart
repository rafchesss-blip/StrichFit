/// Eine Einheit: erklären, üben, Pause. Gezählt wird mit der Kamera oder nach Zeit.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'auge.dart';
import 'dauer.g.dart';
import 'dehnen.dart';
import 'figur.dart';
import 'geraet.dart';
import 'plan.dart';
import 'speicher.dart';
import 'teile.dart';
import 'texte.dart';
import 'trainer.dart';
import 'uebungen.dart';

enum Phase { stellen, bereit, uebt, pause, schmerz, ende }

class Training extends StatefulWidget {
  final Speicher s;
  final List<Aufgabe> plan;
  final bool kamera;
  final Dehnziel? dehnen; // null: normales Training
  const Training(this.s, this.plan, {super.key, required this.kamera, this.dehnen});
  @override
  State<Training> createState() => TrainingState();
}

class TrainingState extends State<Training> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late Phase phase = widget.kamera ? Phase.stellen : Phase.bereit;
  int nr = 0, satz = 1, gemacht = 0;
  double t = 0, dauerPhase = 0; // Zeit in dieser Phase
  bool angehalten = false, mitKamera = false;
  Auge? auge;
  bool keineKamera = false; // nicht erlaubt oder nicht da
  Trainer? trainer;
  double _vorher = 0;
  int _geuebt = 0, _bild = -1, _ohneKamera = -1; // Übung, die auf Wunsch nach Zeit läuft
  bool _voll = true; // nichts übersprungen
  double _blind = 0; // Sekunden ohne neues Kamerabild
  final _queue = <(double, String)>[]; // was wann gesagt wird
  final _figur = ValueNotifier<double>(0);
  late final Ticker _uhr;

  Aufgabe get a => widget.plan[nr];
  Uebung get u => a.u;
  bool get _still => angehalten || phase == Phase.stellen || phase == Phase.schmerz || phase == Phase.ende;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    android('wach', true);
    _uhr = createTicker((d) {
      final jetzt = d.inMicroseconds / 1e6, dt = min(.25, jetzt - _vorher);
      _vorher = jetzt;
      if (!_still) weiter(dt);
    });
    if (widget.kamera) {
      _kameraAn();
    } else {
      _bereit(0);
    }
    _uhr.start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uhr.dispose();
    _figur.dispose();
    auge?.dispose();
    android('still');
    android('wach', false);
    super.dispose();
  }

  Future<void> _kameraAn() async {
    final neu = Auge();
    final ok = await neu.oeffne();
    if (!mounted || !ok || phase == Phase.ende) {
      neu.dispose();
      if (mounted && !ok) setState(() => keineKamera = true);
      if (mounted && auge == null && trainer != null) _nachZeit();
      return;
    }
    setState(() {
      auge?.dispose();
      auge = neu;
      mitKamera = true;
      keineKamera = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || phase == Phase.ende) return;
    if (state == AppLifecycleState.hidden) {
      // Android nimmt Apps im Hintergrund die Kamera weg, deshalb selbst schließen und nachher neu öffnen.
      setState(() {
        angehalten = phase != Phase.stellen;
        auge?.dispose();
        auge = null;
      });
    } else if (state == AppLifecycleState.resumed && widget.kamera && auge == null) {
      _kameraAn();
    }
  }

  double _laenge(String was) => widget.s.stimme ? dauer['${sprachen[sprache]}/$was'] ?? 0 : 0;

  /// Sagt mehrere Sätze nacheinander und gibt zurück, wann der letzte fertig ist.
  double _sage(List<String> was, [double ab = .2]) {
    _queue.clear();
    for (final w in was) {
      _queue.add((ab, w));
      ab += _laenge(w) + .4;
    }
    return ab;
  }

  double get _pause => widget.dehnen != null ? dehnPause.toDouble() : pause(widget.s.profil!, widget.s.art).toDouble();

  bool get _kameraZaehlt => auge != null && nr != _ohneKamera;

  void _bereit(double mindestens, [List<String> vorher = const []]) {
    phase = Phase.bereit;
    satz = 1;
    gemacht = 0;
    t = 0;
    final ende = _sage([...vorher, 'u_${u.id}', if (_kameraZaehlt) u.liegt ? 'stell_boden' : u.vorne ? 'stell_vorne' : 'stell_seite']);
    dauerPhase = max(max(mindestens, ende + 1), widget.s.stimme ? 6 : 15);
  }

  void _uebe() {
    phase = Phase.uebt;
    t = 0;
    gemacht = 0;
    _bild = -1;
    _blind = 0;
    trainer = _kameraZaehlt ? Trainer(u, a.menge, (w) => widget.s.sprich(w)) : null;
    if (trainer == null) _sage(['los_gehts'], 0);
  }

  void _satzFertig() {
    _geuebt++;
    trainer = null;
    if (satz < a.saetze) {
      satz++;
      phase = Phase.pause;
      t = 0;
      dauerPhase = _pause;
      _sage(['pause'], .9);
      _queue.add((dauerPhase - 3, 'bereit'));
    } else if (nr + 1 < widget.plan.length) {
      nr++;
      _bereit(_pause, ['gut_${1 + nr % 3}']);
    } else {
      _ende();
    }
  }

  void _ende() {
    phase = Phase.ende;
    trainer = null;
    auge?.dispose();
    auge = null;
    _queue.clear();
    if (_geuebt == 0) {
      Navigator.pop(context);
    } else {
      widget.s.sprich('ende');
    }
  }

  /// Ein Schritt der Uhr (auch von den Tests gerufen)
  void weiter(double dt) {
    t += dt;
    while (_queue.isNotEmpty && t >= _queue.first.$1) {
      widget.s.sprich(_queue.removeAt(0).$2);
    }
    _figur.value += dt / u.sekunden;
    switch (phase) {
      case Phase.bereit:
        if (t >= dauerPhase) _uebe();
      case Phase.pause:
        if (t >= dauerPhase) _uebe();
      case Phase.uebt:
        _uebt(dt);
      default:
    }
    if (mounted) setState(() {});
  }

  void _uebt(double dt) {
    final tr = trainer;
    if (tr != null) {
      // Ohne Bild wird nicht gezählt. Nach Zeit geht es nur weiter, wenn man es selbst will.
      _blind += dt;
      final k = auge;
      if (k != null && k.bilder != _bild) {
        _bild = k.bilder;
        _blind = 0;
        tr.sieh(k.punkte, t, links: k.links);
        gemacht = tr.gemacht;
      }
      if (!Trainer.zaehlt(u)) _figur.value = tr.gelaufen / u.sekunden;
    } else {
      final zeit = t - 1.5, neu = max(gemacht, zeit < 0 ? 0 : (u.halten ? zeit : zeit / u.sekunden).floor());
      if (neu > gemacht) {
        gemacht = neu;
        if (!u.halten && neu <= 20) widget.s.sprich('zahl_$neu');
        if (u.halten && a.menge >= 20 && neu == a.menge - 10) widget.s.sprich('noch_10');
      }
      if (zeit >= 0) _figur.value = u.halten ? _figur.value : zeit / u.sekunden;
    }
    if (gemacht >= a.menge) _satzFertig();
  }

  void _nachZeit() {
    _ohneKamera = nr;
    trainer = null;
    _nachZeitAb(gemacht);
  }

  /// Rückt die Uhr so, dass nach Zeit genau hier weitergezählt wird.
  void _nachZeitAb(int stand) => t = 1.5 + stand * (u.halten ? 1 : u.sekunden);

  void _halte(bool an) => setState(() {
        angehalten = an;
        if (an) android('still');
      });

  void _ueberspringen() {
    // Der Knopf hieß eben noch «Gleich anfangen»: Wer genau beim Wechsel tippt, will nichts überspringen.
    if (phase == Phase.uebt && t < 1.5) return;
    setState(() {
      android('still');
      angehalten = false;
      trainer = null;
      if (phase == Phase.bereit) {
        _uebe();
      } else if (phase == Phase.pause) {
        _uebe();
      } else {
        _voll = false;
        _naechste();
      }
    });
  }

  void _naechste() {
    if (nr + 1 < widget.plan.length) {
      nr++;
      _bereit(0);
    } else {
      _ende();
    }
  }

  bool get _hell => phase == Phase.stellen || phase == Phase.schmerz;

  Future<void> _raus() async {
    if (_geuebt == 0 || widget.dehnen != null && phase == Phase.schmerz) return Navigator.pop(context);
    _voll = false;
    setState(_ende);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (weg, _) {
          if (!weg && phase != Phase.ende) _raus();
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: _hell ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: _hell ? kreide : tartan,
            body: SafeArea(child: switch (phase) { Phase.stellen => _stellen(), Phase.schmerz => _schmerz(), Phase.ende => _fertig(), _ => _buehne() }),
          ),
        ),
      );

  Widget _seite(String kopf, Widget inhalt, List<Widget> knoepfe) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kopf, style: titel(34)),
          const SizedBox(height: 12),
          Expanded(child: inhalt),
          for (final k in knoepfe) Padding(padding: const EdgeInsets.only(top: 10), child: k),
        ]),
      );

  Widget _bildKamera(Auge k) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ListenableBuilder(
          listenable: k,
          builder: (_, bild) => AspectRatio(aspectRatio: k.groesse.aspectRatio, child: bild),
          child: k.vorschau(ListenableBuilder(listenable: k, builder: (_, _) => CustomPaint(painter: Gelenke(k.punkte == null || u.vorne ? k.punkte : nurSeite(k.punkte!, k.links), k.groesse)))),
        ),
      );

  Widget _stellen() => _seite(
        x('handy_stellen'),
        LayoutBuilder(
          builder: (_, platz) => SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x('handy_text'), style: schrift(17)),
              const SizedBox(height: 14),
              if (keineKamera && auge == null) Merke(x('keine_kamera'), stark: true),
              if (auge case final k? when k.bereit) Center(child: SizedBox(height: max(180, platz.maxHeight * .42), child: _bildKamera(k))),
            ]),
          ),
        ),
        [
          Knopf(x('handy_steht'), () => setState(() => _bereit(0)), farbe: tartan),
          Knopf(x('ohne_kamera'), () => setState(() {
                auge?.dispose();
                auge = null;
                _bereit(0);
              }), farbe: linie, schriftfarbe: tinte, hoch: 50),
        ],
      );

  Widget _schmerz() => _seite(x('schmerz_titel'), SingleChildScrollView(child: Text(x(widget.dehnen == null ? 'schmerz_text' : 'dehn_schmerz'), style: schrift(19))), [
        if (widget.dehnen == null && nr + 1 < widget.plan.length) Knopf(x('schmerz_weiter'), () => setState(_naechste), farbe: linie, schriftfarbe: tinte),
        Knopf(x('schmerz_ende'), _raus, farbe: tartan),
      ]);

  Widget _fertig() {
    void sag(int gefuehl) {
      final auf = widget.s.trainiert(gefuehl), n = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      if (auf) n.showSnackBar(SnackBar(content: Text(xmit('aufgestiegen', {'n': widget.s.profil!.niveau}), style: schrift(17, kreide)), duration: const Duration(seconds: 6)));
    }

    void sagDehnen(Gefuehl g) {
      final auf = widget.s.gedehnt(widget.dehnen!, g, voll: _voll), n = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      final was = auf ? xmit('dehn_auf', {'n': widget.s.schritt}) : g == Gefuehl.schmerz ? x('dehn_schmerz_kurz') : null;
      if (was != null) n.showSnackBar(SnackBar(content: Text(was, style: schrift(17, kreide)), duration: const Duration(seconds: 6)));
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Expanded(child: Vorturner(uebung('hampelmann'), dunkel: true)),
        const SizedBox(height: 14),
        Text(x('ende_titel'), style: titel(52, kreide)),
        const SizedBox(height: 8),
        Text(x(widget.dehnen == null ? 'wie_war' : 'dehn_wie'), style: schrift(18, kreide), textAlign: TextAlign.center),
        const SizedBox(height: 18),
        if (widget.dehnen != null)
          for (final g in Gefuehl.values) Padding(padding: const EdgeInsets.only(bottom: 10), child: Knopf(x('dg_${g.name}'), () => sagDehnen(g), farbe: g == Gefuehl.locker ? gelb : kreide, schriftfarbe: tinte))
        else
          for (final (n, g) in [('leicht', 2), ('richtig', 1), ('schwer', -1)]) Padding(padding: const EdgeInsets.only(bottom: 10), child: Knopf(x(n), () => sag(g), farbe: g == 1 ? gelb : kreide, schriftfarbe: tinte)),
      ]),
    );
  }

  Widget _buehne() {
    final uebt = phase == Phase.uebt, rest = max(0, (dauerPhase - t).ceil());
    final tr = trainer, mahnung = uebt && tr != null ? tr.hinweis : null;
    final sucht = uebt && tr != null && tr.zustand == Zustand.suche, steht = uebt && tr != null && (tr.steht || _blind > 3);
    final hilfe = uebt && tr != null && (tr.verloren || _blind > 8);
    final zeile = mahnung != null
        ? x(mahnung)
        : sucht
            ? x(steht ? 'nicht_da' : u.liegt ? 'stell_boden' : u.vorne ? 'stell_vorne' : 'stell_seite')
            : steht
                ? x('steht')
                : phase == Phase.pause
                ? x('pause')
                : phase == Phase.bereit
                    ? x('a_${u.id}')
                    : x('w_${u.id}');
    return Stack(children: [
      const Positioned.fill(child: CustomPaint(painter: Bahn())),
      Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 14, 0),
          child: Row(children: [
            IconButton(icon: const Icon(Icons.close), color: kreide, iconSize: 28, tooltip: x('beenden'), onPressed: _raus),
            Expanded(
              child: Row(children: [
                for (var i = 0; i < widget.plan.length; i++)
                  Expanded(child: Container(height: 5, margin: const EdgeInsets.symmetric(horizontal: 2), color: i < nr ? gelb : i == nr ? kreide : kreide.withValues(alpha: .35))),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(children: [
            FittedBox(child: Text(x('n_${u.id}'), style: titel(34, kreide))),
            Text(xmit('satz', {'n': satz, 'alle': a.saetze}), style: schrift(16, kreide, FontWeight.w600)),
          ]),
        ),
        Expanded(
          flex: 5,
          child: Stack(children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, !(auge?.bereit ?? false) ? 16 : 126, 4),
                child: ValueListenableBuilder(valueListenable: _figur, builder: (_, f, _) => CustomPaint(size: Size.infinite, painter: Figur(u, f, dunkel: true))),
              ),
            ),
            if (auge case final k? when k.bereit) Positioned(right: 12, top: 8, width: 108, child: _bildKamera(k)),
          ]),
        ),
        Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: FittedBox(
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(uebt ? '$gemacht' : '$rest', style: titel(150, uebt ? (steht || sucht ? kreide.withValues(alpha: .45) : kreide) : gelb).copyWith(height: 1, fontFeatures: const [FontFeature.tabularFigures()])),
                const SizedBox(width: 12),
                Text(uebt ? xmit('von', {'n': a.menge}) + (u.halten ? ' ${x('sekunden')}' : '') : x('sekunden'), style: titel(34, kreide)),
              ]),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          height: 92,
          margin: const EdgeInsets.symmetric(vertical: 10),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          color: mahnung != null || sucht || steht ? gelb : const Color(0xFF8E2A19),
          alignment: Alignment.center,
          child: LayoutBuilder(
            builder: (_, platz) => FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: platz.maxWidth * (zeile.length > 110 ? 1.35 : 1),
                child: Text(zeile, textAlign: TextAlign.center, style: mahnung != null || sucht || steht ? titel(28) : schrift(17, kreide, FontWeight.w500)),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(children: [
            Row(children: [
              Expanded(child: Knopf(x(angehalten ? 'weitermachen' : 'pause_knopf'), () => _halte(!angehalten), farbe: angehalten ? gelb : kreide, schriftfarbe: tinte, hoch: 54)),
              const SizedBox(width: 10),
              if (hilfe) ...[
                Expanded(child: Knopf(x('nach_zeit'), () => setState(_nachZeit), farbe: gelb, schriftfarbe: tinte, hoch: 54)),
                const SizedBox(width: 10),
              ],
              Expanded(child: Knopf(x(uebt ? 'ueberspringen' : 'gleich_los'), _ueberspringen, farbe: kreide, schriftfarbe: tinte, hoch: 54)),
            ]),
            const SizedBox(height: 8),
            Knopf(x('schmerz_knopf'), () => setState(() {
                  phase = Phase.schmerz;
                  angehalten = false;
                  trainer = null;
                  _queue.clear();
                  widget.s.sprich('schmerz');
                  if (widget.dehnen case final z?) widget.s.gedehnt(z, Gefuehl.schmerz);
                }), hoch: 50),
          ]),
        ),
      ]),
    ]);
  }
}
