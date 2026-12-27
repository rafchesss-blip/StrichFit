/// Dehnen auswählen und starten
library;

import 'package:material_ui/material_ui.dart';

import 'dehnen.dart';
import 'figur.dart';
import 'speicher.dart';
import 'teile.dart';
import 'texte.dart';
import 'training.dart';

String dehnZeile(Speicher s) => s.dehnen.ziel == Dehnziel.spagat && hoechsterSchritt(s.profil!) > 0 ? xmit('dehn_stand', {'n': s.schritt, 'alle': schritte}) : x('dehn_neu');

class DehnSeite extends StatelessWidget {
  final Speicher s;
  const DehnSeite(this.s, {super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: s, builder: (c, _) => _seite(c));

  Widget _seite(BuildContext context) {
    final p = s.profil!, d = s.dehnen, hoch = hoechsterSchritt(p), spagat = d.ziel == Dehnziel.spagat && hoch > 0;
    final pause = d.pausiert(s.heute), dran = spagat && d.spagatDran(s.heute);
    final was = dran ? Dehnziel.spagat : Dehnziel.locker, plan = dehnEinheit(was, s.schritt);
    final zeig = spagat ? dehnEinheit(Dehnziel.spagat, s.schritt).reversed.skip(1).first.u : plan[3].u;
    final sekunden = plan.fold(0.0, (n, a) => n + a.saetze * (a.menge * (a.u.halten ? 1 : a.u.sekunden) + dehnPause));
    final einheiten = d.nochEinheiten(), tage = d.nochTage(s.heute);
    return Scaffold(
      appBar: AppBar(title: Text(x('dehnen'), style: titel(26, kreide)), backgroundColor: tartan, foregroundColor: kreide),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
              Wahl([(Dehnziel.locker, x('dehn_locker')), if (hoch > 0) (Dehnziel.spagat, x('dehn_spagat'))], (z) => z == (spagat ? Dehnziel.spagat : Dehnziel.locker), (z) => s.aendere(() => s.dehnen = d.mit(ziel: z))),
              if (pause)
                Merke(xmit('dehn_pause', {'t': d.pauseBis - s.heute}), stark: true)
              else if (spagat && !dran)
                Merke(x('dehn_abstand')),
              SizedBox(height: 190, child: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Vorturner(zeig))),
              if (spagat) ...[
                Text(xmit('dehn_schritt', {'n': s.schritt, 'alle': schritte}), style: titel(28)),
                const SizedBox(height: 10),
                Row(children: [
                  for (var i = 1; i <= schritte; i++) Expanded(child: Container(height: 7, margin: const EdgeInsets.only(right: 4), color: i < s.schritt ? tartan : i == s.schritt ? gelb : linie)),
                ]),
                const SizedBox(height: 10),
                Text(x('ds_${s.schritt}'), style: schrift(17)),
                if (!pause) Merke(s.schritt == schritte
                    ? x('dehn_ziel')
                    : s.schritt >= hoch
                        ? x('dehn_grenze')
                        : einheiten == 0 && tage == 0
                            ? x('dehn_bereit')
                            : xmit('dehn_noch', {'e': einheiten, 't': tage})),
              ] else
                Text(x('dehn_locker_text'), style: schrift(17)),
              Merke(x('dehn_regeln'), stark: true),
              if (spagat) Merke(x('dehn_ehrlich')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Knopf(
              pause ? x('dehn_zu') : xmit(dran ? 'dehn_start_spagat' : 'dehn_start', {'min': (sekunden / 60).ceil()}),
              pause ? null : () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => Training(s, plan, kamera: s.kamera, dehnen: was))),
              farbe: tartan,
            ),
          ),
        ]),
      ),
    );
  }
}
