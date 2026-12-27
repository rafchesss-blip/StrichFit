"""Spricht alle Sätze aus lib/texte.dart mit Piper und schreibt assets/stimme/<sprache>/*.m4a und lib/dauer.g.dart.
Aufruf:  dart run tool/texte.dart > texte.json;  python tool/stimme.py texte.json <Ordner mit den Modellen>
Braucht piper-tts und ffmpeg (Pfad oder Variable FFMPEG)."""
import json, os, pathlib, shutil, subprocess, sys, tempfile, wave
from concurrent.futures import ThreadPoolExecutor
from piper_tts import PiperVoice, SynthesisConfig

# Alle drei Stimmen sind frei: thorsten und dmitri CC0, bryce Public Domain
MODELLE = {"de": "de_DE-thorsten-medium", "ru": "ru_RU-dmitri-medium", "en": "en_US-bryce-medium"}
TON = ("highpass=f=70,acompressor=threshold=-20dB:ratio=4:attack=5:release=80:makeup=4,"
       "alimiter=limit=0.95,aresample=44100,apad=pad_dur=0.08")

texte = json.load(open(sys.argv[1], encoding="utf-8"))
hier = pathlib.Path(__file__).resolve().parent.parent
ziel = hier / "assets/stimme"
shutil.rmtree(ziel, ignore_errors=True)
dauer = {}
with tempfile.TemporaryDirectory() as tmp:
    auftraege = []
    for sprache, saetze in texte.items():
        (ziel / sprache).mkdir(parents=True)
        stimme = PiperVoice.load(f"{sys.argv[2]}/{MODELLE[sprache]}.onnx")
        for name, text in saetze.items():
            wav = f"{tmp}/{sprache}_{name}.wav"
            with wave.open(wav, "wb") as w:
                stimme.synthesize_wav(text, w, syn_config=SynthesisConfig(length_scale=1.06, noise_scale=0.4, noise_w_scale=0.3))
            with wave.open(wav) as w:
                dauer[f"{sprache}/{name}"] = round(w.getnframes() / w.getframerate() + 0.08, 2)
            auftraege.append([os.environ.get("FFMPEG", "ffmpeg"), "-v", "error", "-y", "-i", wav, "-af", TON, "-ac", "1", "-c:a", "aac", "-b:a", "56k", str(ziel / sprache / f"{name}.m4a")])
    with ThreadPoolExecutor(4) as p:
        list(p.map(lambda a: subprocess.run(a, check=True), auftraege))
(hier / "lib/dauer.g.dart").write_text("// Von tool/stimme.py erzeugt: Länge der Ansagen in Sekunden.\nconst dauer = <String, double>{\n"
    + "".join(f"  '{k}': {v},\n" for k, v in dauer.items()) + "};\n", encoding="utf-8")
print(len(dauer), "Ansagen,", round(sum(dauer.values())), "Sekunden")
