/// Welche Benachrichtigungen kommen wann? Höchstens drei am Tag, und weniger, wenn jemand die App länger nicht öffnet.
library;

import 'plan.dart';
import 'speicher.dart';
import 'texte.dart';
import 'zeit.dart';

class Nachricht {
  final DateTime zeit;
  final String titel, text;
  const Nachricht(this.zeit, this.titel, this.text);
}

const motivationen = 16;

List<Nachricht> nachrichten(Speicher s, {int tage = 14}) {
  final p = s.profil!, jetzt = s.jetzt(), l = <Nachricht>[];
  for (var i = 0; i < tage; i++) {
    if (i == 0 && s.heuteFertig) continue;
    final d = DateTime(jetzt.year, jetzt.month, jetzt.day + i), nr = tagNummer(d), art = artAm(nr, p, s.start);
    final v = besteZeit(s.zeiten, wochenende: d.weekday > 5, art: art);
    if (v == null) continue;
    void am(int minute, String titel, String text) {
      final z = DateTime(d.year, d.month, d.day, minute ~/ 60, minute % 60);
      if (z.isAfter(jetzt)) l.add(Nachricht(z, titel, text));
    }

    if (s.erinnern) {
      am(v.minute, x('er_titel'), x('er_${art.name}'));
      final spaeter = v.minute + 120;
      if (i < 3 && spaeter <= s.zeiten.schlafen - 120) am(spaeter, x('noch_titel'), x('noch_text'));
    }
    if (s.motivieren && i < 7) {
      // Ein paar Stunden vor dem Training. Wer früh trainiert, bekommt sie mittags für den nächsten Tag.
      am(v.minute >= 11 * 60 ? v.minute - 150 : 12 * 60 + 30, 'StrichFit', x('mot_${1 + nr % motivationen}'));
    }
  }
  return l..sort((a, b) => a.zeit.compareTo(b.zeit));
}
