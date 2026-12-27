/// Fragt, wann man isst, schläft und Zeit hat, und zeigt daraus die beste Trainingszeit.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'figur.dart';
import 'geraet.dart';
import 'plan.dart';
import 'speicher.dart';
import 'teile.dart';
import 'texte.dart';
import 'zeit.dart';

class ZeitenSeite extends StatefulWidget {
  final Speicher s;
  const ZeitenSeite(this.s, {super.key});
  @override
  State<ZeitenSeite> createState() => _ZeitenSeiteState();
}

class _ZeitenSeiteState extends State<ZeitenSeite> {
  late final List<int> essen = [...widget.s.zeiten.essen];
  late int schlafen = widget.s.zeiten.schlafen;
  late final Set<int> woche = {...widget.s.zeiten.woche}, ende = {...widget.s.zeiten.ende};
  // Beim ersten Mal vorgeschlagen, gespeichert wird erst mit dem Knopf.
  late bool erinnern = widget.s.erinnern || !widget.s.zeitenGesagt, motivieren = widget.s.motivieren || !widget.s.zeitenGesagt;

  Tageszeiten get _neu => Tageszeiten(essen: essen, schlafen: schlafen, woche: woche, ende: ende);

  void _fertig() {
    final s = widget.s;
    s.aendere(() {
      s
        ..zeitenGesagt = true
        ..zeiten = _neu
        ..erinnern = erinnern
        ..motivieren = motivieren;
    });
    if (erinnern || motivieren) android('erlaube');
    Navigator.pop(context);
  }

  Widget _uhr(String name, int wert, int von, int bis, void Function(int) tun, {int? wieder}) {
    final aus = wert < 0;
    Widget taste(IconData i, String was, int neu) => IconButton(icon: Icon(i), iconSize: 26, color: tinte, tooltip: '$name: $was', onPressed: aus || neu < von || neu > bis ? null : () => setState(() => tun(neu)));
    return Row(children: [
      Expanded(child: Text(name, style: schrift(16, aus ? grau : tinte, FontWeight.w600))),
      taste(Icons.remove, x('frueher'), wert - 30),
      SizedBox(width: 66, child: FittedBox(fit: BoxFit.scaleDown, child: Text(aus ? '–' : uhr(wert), style: titel(26, aus ? grau : tinte)))),
      taste(Icons.add, x('spaeter_uhr'), wert + 30),
      if (wieder != null) Semantics(label: name, child: Switch(value: !aus, activeTrackColor: tartan, onChanged: (v) => setState(() => tun(v ? wieder : -1)))),
    ]);
  }

  Widget _frage(String t) => Padding(padding: const EdgeInsets.only(top: 26, bottom: 10), child: Text(t, style: schrift(16, tinte, FontWeight.w600)));
  Widget _fenster(Set<int> wahl) => Wahl([for (var i = 0; i < fenster.length; i++) (i, '${fenster[i].$1}–${fenster[i].$2}')], wahl.contains, (i) => setState(() => wahl.remove(i) || wahl.add(i)));

  @override
  Widget build(BuildContext context) {
    final w = besteZeit(_neu, wochenende: false), e = besteZeit(_neu, wochenende: true);
    Widget zeit(String tage, Vorschlag? v) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tage, style: schrift(15.5, kreide)),
            Text(v == null ? '–' : uhr(v.minute), style: titel(50, gelb)),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(x('zeiten'), style: titel(26, kreide)), backgroundColor: tartan, foregroundColor: kreide),
      body: Column(children: [
        Container(
          color: tartan,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Row(children: [zeit(x('mo_fr'), w), zeit(x('sa_so'), e)]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (w == null && e == null) Merke(x('keine_zeit'), stark: true) else if (!(w?.passt ?? true) || !(e?.passt ?? true)) Merke(x('zeit_knapp'), stark: true),
              _frage(x('wann_essen')),
              _uhr(x('fruehstueck'), essen[0], 240, 690, (v) => essen[0] = v, wieder: 450),
              _uhr(x('mittag'), essen[1], 660, 960, (v) => essen[1] = v, wieder: 750),
              _uhr(x('abendessen'), essen[2], 960, 1380, (v) => essen[2] = v, wieder: 1110),
              const SizedBox(height: 14),
              _uhr(x('schlafen'), schlafen, 1200, 1620, (v) => schlafen = v),
              _frage(x('frei_woche')),
              _fenster(woche),
              _frage(x('frei_ende')),
              _fenster(ende),
              Merke(x('zeit_warum')),
              const SizedBox(height: 14),
              if (kIsWeb) Merke(x('web_nachricht')) else ...[
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(x('erinnern'), style: schrift(17)), value: erinnern, onChanged: (v) => setState(() => erinnern = v)),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(x('motivieren'), style: schrift(17)), value: motivieren, onChanged: (v) => setState(() => motivieren = v)),
              ],
            ]),
          ),
        ),
        SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 12), child: Knopf(x('speichern'), _fertig))),
      ]),
    );
  }
}

/// Beste Zeit heute, als Text für die Startseite
String zeitHeute(Speicher s) {
  final v = besteZeit(s.zeiten, wochenende: s.jetzt().weekday > 5, art: artAm(s.heute, s.profil!, s.start));
  return !s.zeitenGesagt ? x('zeit_fragen') : v == null ? '–' : uhr(v.minute);
}
