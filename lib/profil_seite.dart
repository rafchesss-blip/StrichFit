/// Fragt in drei Schritten alles ab, was für Plan und Kalorien nötig ist.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'figur.dart';
import 'kalorien.dart';
import 'speicher.dart';
import 'teile.dart';
import 'texte.dart';
import 'uebungen.dart';

class ProfilSeite extends StatefulWidget {
  final Speicher s;
  final VoidCallback fertig;
  const ProfilSeite(this.s, this.fertig, {super.key});
  @override
  State<ProfilSeite> createState() => _ProfilSeiteState();
}

class _ProfilSeiteState extends State<ProfilSeite> {
  late final Profil _alt = widget.s.profil ?? const Profil();
  late int alter = _alt.alter, groesse = _alt.groesse, gewicht = _alt.gewicht, wunsch = _alt.wunsch, tage = _alt.tage, proWoche = _alt.proWoche, niveau = _alt.niveau;
  late Geschlecht geschlecht = _alt.geschlecht;
  late Ziel ziel = _alt.ziel;
  late bool? vorsicht = widget.s.profil?.vorsicht; // null: noch nicht beantwortet
  late final Set<Geraet> geraete = {..._alt.geraete};
  late final Set<Muskel> fokus = {..._alt.fokus};
  int schritt = 0;
  bool mahnen = false;
  final _rolle = ScrollController();

  @override
  void dispose() {
    _rolle.dispose();
    super.dispose();
  }

  Profil get _roh => Profil(alter: alter, groesse: groesse, gewicht: gewicht, tage: tage, proWoche: proWoche, niveau: niveau, geschlecht: geschlecht, ziel: ziel, vorsicht: vorsicht ?? false, geraete: geraete, fokus: fokus);
  bool get _ohneZahlen => _roh.jung || _roh.vorsicht;

  /// Erlaubter Bereich für das Wunschgewicht, null wenn es keins gibt
  (int, int)? get _bereich {
    if (_ohneZahlen || ziel == Ziel.fit) return null;
    if (ziel == Ziel.muskeln) return (gewicht, min(gewichtMax, gewicht + 15));
    return gewicht > _roh.wunschMin ? (_roh.wunschMin, gewicht) : null;
  }

  Profil get _neu {
    final b = _bereich;
    return Profil(
        alter: alter, groesse: groesse, gewicht: gewicht, wunsch: b == null ? gewicht : wunsch.clamp(b.$1, b.$2), tage: tage, proWoche: min(proWoche, _roh.proWocheMax),
        niveau: niveau, geschlecht: geschlecht, ziel: ziel, vorsicht: vorsicht ?? false, geraete: {...geraete}, fokus: {...fokus});
  }

  void _weiter() {
    if (schritt == 0 && vorsicht == null) {
      setState(() => mahnen = true);
      // Zur Frage rollen, damit man sieht, was fehlt
      _rolle.animateTo(_rolle.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      return;
    }
    if (schritt == 0 && _ohneZahlen && ziel == Ziel.abnehmen) ziel = Ziel.fit;
    if (schritt == 2) {
      widget.s.setzeProfil(_neu);
      return widget.fertig();
    }
    setState(() => schritt++);
    _rolle.jumpTo(0);
  }

  void _zurueck() {
    if (schritt == 0) return widget.fertig();
    setState(() => schritt--);
    _rolle.jumpTo(0);
  }

  Widget _frage(String t) => Padding(padding: const EdgeInsets.only(top: 24, bottom: 10), child: Text(t, style: schrift(16, tinte, FontWeight.w600)));

  List<Widget> _ueberDich() => [
        _frage(x('sprache')),
        Wahl([for (var i = 0; i < sprachen.length; i++) (i, sprachNamen[i])], (i) => sprache == i, (i) => widget.s.aendere(() => setState(() => sprache = i))),
        const SizedBox(height: 22),
        Regler(x('alter'), x('jahre'), alter, alterMin, alterMax, (v) => setState(() => alter = v)),
        Regler(x('groesse'), x('cm'), groesse, groesseMin, groesseMax, (v) => setState(() => groesse = v)),
        Regler(x('gewicht'), x('kg'), gewicht, gewichtMin, gewichtMax, (v) => setState(() => gewicht = v)),
        _frage(x('geschlecht')),
        Wahl([(Geschlecht.frau, x('g_frau')), (Geschlecht.mann, x('g_mann')), (Geschlecht.divers, x('g_divers'))], (g) => geschlecht == g, (g) => setState(() => geschlecht = g)),
        _frage(x('vorsicht_frage')),
        Wahl([(true, x('ja')), (false, x('nein'))], (v) => vorsicht == v, (v) => setState(() {
              vorsicht = v;
              mahnen = false;
            })),
        if (vorsicht ?? false) Merke(x('h_vorsicht'), stark: true),
      ];

  List<Widget> _ziel() {
    final p = _neu, e = essen(p), b = _bereich;
    final zeigen = [Hinweis.jung, Hinweis.untergewicht, Hinweis.schonLeicht, Hinweis.alter].where(e.hinweise.contains);
    return [
      const SizedBox(height: 18),
      Wahl([for (final z in Ziel.values) if (z != Ziel.abnehmen || !_ohneZahlen) (z, x('z_${z.name}'))], (z) => ziel == z, (z) => setState(() {
            ziel = z;
            wunsch = gewicht;
          })),
      const SizedBox(height: 24),
      if (b != null) ...[
        Regler(x('wunsch'), x('kg'), p.wunsch, b.$1, b.$2, (v) => setState(() => wunsch = v)),
        if (ziel != Ziel.muskeln && p.wunsch == b.$1 && p.wunsch < gewicht) Merke(xmit('h_wunschZuTief', {'kg': b.$1})),
        const SizedBox(height: 14),
      ],
      Regler(x('wie_lange'), x('tage'), tage, tageMin, tageMax, (v) => setState(() => tage = v), schritt: 7),
      if (e.hinweise.contains(Hinweis.zuSchnell))
        Merke(xmit('h_zuSchnell', {'tage': e.fruehestens!}), stark: true)
      else if (e.fruehestens != null)
        Merke(xmit('frueh', {'tage': e.fruehestens!})),
      for (final h in zeigen) Merke(x('h_${h.name}'), stark: h == Hinweis.untergewicht),
      const SizedBox(height: 14),
      Regler(x('pro_woche'), x('mal'), p.proWoche, 2, p.proWocheMax, (v) => setState(() => proWoche = v)),
    ];
  }

  List<Widget> _training() => [
        _frage(x('niveau')),
        Wahl([for (var i = 1; i <= 3; i++) (i, x('n_$i'))], (i) => niveau == i, (i) => setState(() => niveau = i)),
        _frage(x('geraete')),
        Wahl([for (final g in Geraet.values) (g, x('ger_${g.name}'))], geraete.contains, (g) => setState(() => geraete.remove(g) || geraete.add(g))),
        _frage(x('fokus')),
        Wahl([for (final m in Muskel.values.where((m) => m != Muskel.beweglich)) (m, x('m_${m.name}'))], fokus.contains, (m) => setState(() => fokus.remove(m) || fokus.add(m))),
      ];

  @override
  Widget build(BuildContext context) {
    final neu = widget.s.profil == null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (weg, _) {
        if (!weg && (schritt > 0 || !neu)) _zurueck();
      },
      child: Scaffold(
        body: Column(children: [
          Container(
            color: tartan,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(schritt == 0 ? x(neu ? 'willkommen' : 'ueber_dich') : schritt == 1 ? x('ziel') : x('training'), style: titel(34, kreide)),
                  const SizedBox(height: 16),
                  Row(children: [
                    for (var i = 0; i < 3; i++) Expanded(child: Container(height: 5, margin: EdgeInsets.only(right: i < 2 ? 6 : 0), color: i <= schritt ? gelb : kreide.withValues(alpha: .35))),
                  ]),
                ]),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: _rolle,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: SizedBox(
                width: double.infinity,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: switch (schritt) { 0 => _ueberDich(), 1 => _ziel(), _ => _training() }),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(children: [
                if (mahnen) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(x('bitte_antwort'), style: schrift(16, tartan, FontWeight.w600))),
                Row(children: [
                  if (schritt > 0 || !neu) ...[
                    Expanded(child: Knopf(x('zurueck_knopf'), _zurueck, farbe: linie, schriftfarbe: tinte)),
                    const SizedBox(width: 10),
                  ],
                  Expanded(flex: 2, child: Knopf(x(schritt == 2 ? 'fertig' : 'weiter_knopf'), _weiter)),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
