/// Schrift, Knöpfe und andere Bausteine der Oberfläche
library;

import 'package:material_ui/material_ui.dart';

import 'figur.dart';
import 'texte.dart';
import 'uebungen.dart';

TextStyle titel(double g, [Color f = tinte]) => TextStyle(fontFamily: 'Titel', fontSize: g, height: 1.12, color: f, fontVariations: const [FontVariation('wght', 600)]);
TextStyle schrift(double g, [Color f = tinte, FontWeight w = FontWeight.w400]) => TextStyle(fontSize: g, height: 1.4, color: f, fontWeight: w);

class Knopf extends StatelessWidget {
  final String text;
  final VoidCallback? tun;
  final Color farbe, schriftfarbe;
  final double hoch;
  const Knopf(this.text, this.tun, {super.key, this.farbe = tinte, this.schriftfarbe = kreide, this.hoch = 60});
  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: tun,
        style: FilledButton.styleFrom(
          backgroundColor: farbe,
          foregroundColor: schriftfarbe,
          minimumSize: Size.fromHeight(hoch),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: titel(hoch * .37, schriftfarbe))),
      );
}

/// Eine Auswahl aus mehreren Möglichkeiten, eine oder mehrere
class Wahl<T> extends StatelessWidget {
  final List<(T, String)> was;
  final bool Function(T) an;
  final void Function(T) tun;
  const Wahl(this.was, this.an, this.tun, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (w, t) in was)
          Semantics(
            selected: an(w),
            button: true,
            child: Material(
              color: an(w) ? tinte : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: an(w) ? tinte : const Color(0xFFB9B4A8))),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => tun(w),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13), child: Text(t, style: schrift(16, an(w) ? kreide : tinte, FontWeight.w600))),
              ),
            ),
          ),
      ]);
}

/// Große Zahl mit Schieber und Tasten für einzelne Schritte
class Regler extends StatelessWidget {
  final String name, einheit;
  final int wert, von, bis, schritt;
  final void Function(int) tun;
  const Regler(this.name, this.einheit, this.wert, this.von, this.bis, this.tun, {super.key, this.schritt = 1});
  @override
  Widget build(BuildContext context) {
    Widget taste(IconData i, String was, int neu) => IconButton(icon: Icon(i), iconSize: 26, color: tinte, tooltip: was, onPressed: neu < von || neu > bis ? null : () => tun(neu));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 5), child: Text(name, style: schrift(16, tinte, FontWeight.w600)))),
        Text('$wert', style: titel(34)),
        Padding(padding: const EdgeInsets.only(left: 5, bottom: 4), child: Text(einheit, style: schrift(16, grau))),
      ]),
      Row(children: [
        taste(Icons.remove, x('weniger'), wert - schritt),
        Expanded(child: Slider(value: wert.toDouble().clamp(von.toDouble(), bis.toDouble()), min: von.toDouble(), max: bis.toDouble(), semanticFormatterCallback: (v) => '${v.round()} $einheit', onChanged: (v) => tun(v.round()))),
        taste(Icons.add, x('mehr'), wert + schritt),
      ]),
    ]);
  }
}

/// Wichtiger Hinweis mit rotem Strich
class Merke extends StatelessWidget {
  final String text;
  final bool stark;
  const Merke(this.text, {super.key, this.stark = false});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        decoration: BoxDecoration(color: stark ? const Color(0xFFFBE3DC) : Colors.white, border: Border(left: BorderSide(color: stark ? tartan : linie, width: 4))),
        child: Text(text, style: schrift(15.5)),
      );
}

/// Das Strichmännchen in Bewegung. Steht still, wenn das Handy weniger Bewegung wünscht.
class Vorturner extends StatefulWidget {
  final Uebung u;
  final bool dunkel;
  const Vorturner(this.u, {super.key, this.dunkel = false});
  @override
  State<Vorturner> createState() => _VorturnerState();
}

class _VorturnerState extends State<Vorturner> with SingleTickerProviderStateMixin {
  late final _uhr = AnimationController.unbounded(vsync: this);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _uhr.value = .5;
    } else if (!_uhr.isAnimating) {
      _uhr.animateTo(100000, duration: Duration(milliseconds: (widget.u.sekunden * 1e8).round()));
    }
  }

  @override
  void dispose() {
    _uhr.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
      child: AnimatedBuilder(animation: _uhr, builder: (_, _) => CustomPaint(size: Size.infinite, painter: Figur(widget.u, _uhr.value, dunkel: widget.dunkel))));
}
