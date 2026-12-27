# StrichFit

Eine App fürs Training zu Hause, für Android und als Web-App für iPhone, iPad und Mac. Ein Strichmännchen macht die Übung vor, ein strenger Trainer zählt mit,
und über die Frontkamera sieht er bei vielen Übungen, ob du tief genug gehst. Auf Deutsch, Russisch und Englisch.

- 54 Übungen für Bauch, Beine, Po, Brust, Rücken, Schultern, Arme, Ausdauer und Beweglichkeit. Ohne Geräte oder mit Hanteln, Gummiband und Stuhl.
- Du gibst Alter, Größe, Gewicht, Ziel und Zeitraum an. Daraus entsteht ein Plan, der nach deinem Feedback schwerer oder leichter wird.
- Jeden Tag ein Training: mal leicht mit Dehnen, mal normal, mal hart.
- Die App schlägt eine Trainingszeit vor, passend zu Essen, Schlaf und freier Zeit, und erinnert daran.
- Die Kamera zählt nur, wenn du wirklich mitmachst. Kurze Aussetzer der Erkennung kosten nichts.
- Dehnen: locker für jeden Tag oder in sechs kleinen Schritten bis zum Spagat.
- Du kannst Übungen aus dem Plan nehmen oder dir ein eigenes Training zusammenstellen.
- Kalorien pro Tag als Minimum und Maximum, dazu ab wann dein Ziel gesund erreichbar ist.
- Kein Konto, keine Werbung. Kamerabilder werden nur auf dem Gerät ausgewertet und nicht gespeichert. Die Android-App hat keine Internet-Erlaubnis.

## Installieren

**Android:** `StrichFit.apk` bei den [Releases](https://github.com/rafchesss-blip/StrichFit/releases/latest) laden und öffnen.

**iPhone und iPad:** <https://rafchesss-blip.github.io/StrichFit/> in Safari öffnen, auf „Teilen“ und dann „Zum Home-Bildschirm“ tippen.
Beim Training die Kamera erlauben. Benachrichtigungen gibt es in der Web-App nicht.

**StrichFit ersetzt keinen Arzt.** Bei Krankheit, Schwangerschaft, nach einer Operation oder bei Schmerzen bitte erst ärztlich abklären.

## Grenzen, die fest eingebaut sind

| Was | Grenze |
| --- | --- |
| Kalorien-Minimum | nie unter dem Grundumsatz, nie unter 1200 kcal (Frauen) oder 1500 kcal (Männer, keine Angabe) |
| Defizit | höchstens 500 kcal und höchstens 20 % des Tagesbedarfs, also höchstens etwa 0,5 kg pro Woche |
| Wunschgewicht | nicht unter BMI 18,5 |
| Unter 18, krank, schwanger, Essstörung | keine Kalorien-Zahlen, kein Wunschgewicht, kein Abnehm-Ziel |
| Ab 60, mit Vorerkrankung, starkes Übergewicht | keine Sprünge |
| Training | höchstens 6 anstrengende Tage pro Woche, dazwischen leichte. Höchstens 8 Übungen und 4 Sätze |
| Spagat | jeder Schritt mindestens 2 Wochen und 6 Einheiten, nie zwei Tage hintereinander, nach Schmerzen 3 Tage Pause und ein Schritt zurück. Ab 60 oder bei starkem Übergewicht nur bis zum halben Spagat, mit Vorerkrankung gar nicht |
| Benachrichtigungen | höchstens 3 am Tag, nur wenn eingeschaltet |

Der Grundumsatz kommt aus der Formel von Mifflin und St Jeor (1990). Sie liegt bei manchen Menschen mehr als 10 % daneben, die Werte sind also Schätzungen.
Das Tempo beim Abnehmen folgt dem unteren Ende der Empfehlung der NHLBI (1 bis 2 Pfund pro Woche). Bei Jugendlichen rät die
American Academy of Pediatrics (2016) von Diäten ab, deshalb gibt es dort keine Zahlen.
Die Rechnung steht in `lib/kalorien.dart`, die Tests prüfen sie über alle erlaubten Eingaben.

## Trainingszeit

Für Muskeln und Kraft macht die Uhrzeit kaum einen Unterschied ([Grgic 2019](https://www.bib.irb.hr/1022575), [Bruggisser 2023](https://pmc.ncbi.nlm.nih.gov/articles/PMC10198889/)).
Die App hält deshalb vor allem Abstand: 2 Stunden nach dem Essen (leichte Tage 1 Stunde) und 1 Stunde vor dem Schlafen
([Stutz 2019](https://pubmed.ncbi.nlm.nih.gov/30374942/)). Die Rechnung steht in `lib/zeit.dart`.

## Dehnen

Jede Dehnung wird 15 bis 30 Sekunden gehalten, nach dem Aufwärmen und nur bis zu einem leichten Ziehen ([ACSM](https://www.acsm.org/blog-detail/acsm-certified-blog/2021/03/18/stretching-and-flexibility-guidelines-update)).
Mehr als etwa 10 Minuten pro Woche brachten in einer großen Auswertung keinen weiteren Gewinn ([Ingram 2024](https://pubmed.ncbi.nlm.nih.gov/39614059/)), deshalb sind die Einheiten kurz.
Die Wartezeiten zwischen den Schritten sind vorsichtig gewählt und nicht aus einer Studie. Sie stehen in `lib/dehnen.dart`.

## Bauen

Mit Flutter 3.50 oder neuer:

    flutter pub get
    flutter test
    flutter build apk --release --target-platform android-arm,android-arm64

Web-Version:

    flutter build web --release --no-web-resources-cdn --base-href /StrichFit/

MediaPipe möchte Nutzungsdaten an Google schicken. Die Content-Security-Policy in `web/index.html` blockiert das, bitte nicht lockern.

Code-Verkleinerung (R8) ist in `android/app/build.gradle.kts` absichtlich aus, sonst stürzt ML Kit beim Start ab.

## Neue Übung oder Sprache

- Übung: in `lib/uebungen.dart` eintragen, in `lib/texte.dart` Name (`n_`), Anleitung (`a_`) und Warnung (`w_`) ergänzen, dann die Stimmen neu erzeugen.
- Sprache: in `lib/texte.dart` eine Spalte und in `tool/stimme.py` eine Stimme ergänzen.
- Stimmen erzeugen: `dart run tool/texte.dart > texte.json`, danach `python tool/stimme.py texte.json <Ordner mit Piper-Modellen>`.
- App-Symbol: `flutter test tool/symbol_test.dart`

## Fremde Teile

- Schrift Oswald, SIL Open Font License (`assets/OFL.txt`)
- Stimmen mit [Piper](https://github.com/OHF-Voice/piper1-gpl) erzeugt: thorsten (CC0), dmitri (CC0), bryce (Public Domain)
- Schrift Roboto (`assets/Roboto_LICENSE.txt`)
- Posenerkennung: Google ML Kit auf Android, [MediaPipe](https://github.com/google-ai-edge/mediapipe) im Browser (Apache 2.0, `web/pose/LICENSE`)
