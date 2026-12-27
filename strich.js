// Was der Browser für StrichFit tut: Kamera, Posenerkennung (MediaPipe), Ton, wacher Bildschirm.
(() => {
  'use strict';
  const warte = (ms) => new Promise((r) => setTimeout(r, ms));

  // ---------- Ton ----------
  // iPhones spielen Ton nur nach einem Tippen. Ein einmal so gestarteter Spieler darf danach von selbst weiterreden.
  const spieler = new Audio();
  spieler.preload = 'auto';
  const stille = 'data:audio/wav;base64,UklGRiYAAABXQVZFZm10IBAAAAABAAEAQB8AAIA+AAACABAAZGF0YQIAAAAAAA==';
  let frei = false;
  const oeffne = () => {
    if (frei) return;
    frei = true;
    if (!spieler.src) spieler.src = stille;
    spieler.play().catch(() => { frei = false; });
  };
  for (const e of ['touchend', 'click']) addEventListener(e, oeffne, { capture: true, passive: true });

  // ---------- Kamera ----------
  let strom = null, nummer = 0, augen = null;
  const quelle = document.createElement('video');
  for (const [k, v] of Object.entries({ muted: '', playsinline: '', autoplay: '' })) quelle.setAttribute(k, v);
  quelle.muted = true;
  // Muss auf der Seite sein, sonst hält Safari das Video an.
  quelle.style.cssText = 'position:fixed;left:0;top:0;width:2px;height:2px;opacity:.01;pointer-events:none';

  async function erkenner(modell) {
    const { FilesetResolver, PoseLandmarker } = await import(new URL('pose/vision_bundle.mjs', document.baseURI).href);
    const pfad = (n) => new URL('pose/' + n, document.baseURI).href;
    void FilesetResolver;
    return PoseLandmarker.createFromOptions(
      { wasmLoaderPath: pfad('vision_wasm_internal.js'), wasmBinaryPath: pfad('vision_wasm_internal.wasm') },
      { baseOptions: { modelAssetPath: pfad(modell), delegate: 'CPU' }, runningMode: 'VIDEO', numPoses: 1, minPoseDetectionConfidence: 0.6, minPosePresenceConfidence: 0.6 });
  }

  function halteAn() {
    strom?.getTracks().forEach((t) => t.stop());
    strom = null;
    quelle.srcObject = null;
  }

  async function schau(nr, bild) {
    let zuletzt = -1, langsam = 0, genau = true;
    while (nr === nummer) {
      await warte(30);
      if (nr !== nummer || document.hidden || quelle.readyState < 2 || quelle.currentTime === zuletzt) continue;
      zuletzt = quelle.currentTime;
      const start = performance.now();
      let p = null;
      try {
        p = augen.detectForVideo(quelle, start).landmarks[0];
      } catch (e) {
        console.warn('Pose', e);
        await warte(500);
        continue;
      }
      let werte = null;
      if (p) {
        werte = new Float32Array(p.length * 4);
        p.forEach((o, i) => werte.set([o.x, o.y, o.z, o.visibility ?? 0], i * 4));
      }
      bild(werte, quelle.videoWidth, quelle.videoHeight);
      // Das genaue Modell ist für ältere Geräte zu langsam.
      const dauer = performance.now() - start;
      langsam = dauer > 160 ? langsam + 1 : 0;
      if (genau && langsam > 12) {
        genau = false;
        const alt = augen;
        augen = await erkenner('pose_lite.task');
        alt.close();
      }
      await warte(Math.max(0, 70 - dauer)); // die Oberfläche braucht auch Zeit
    }
  }

  let wacher = null, wachSein = false;
  async function weck() {
    try {
      if (wachSein && !document.hidden) wacher = await navigator.wakeLock?.request('screen');
    } catch (e) {
      console.info('Bildschirm bleibt nicht an', e);
    }
  }
  document.addEventListener('visibilitychange', weck);

  window.strich = {
    sprich(pfad) {
      spieler.src = new URL(pfad, document.baseURI).href;
      spieler.play().catch((e) => console.info('Ton', e.name));
    },
    still() { spieler.pause(); },
    wach(an) {
      wachSein = an;
      if (an) weck();
      else { wacher?.release(); wacher = null; }
    },
    async kameraAn(nr, bild) {
      nummer = nr;
      halteAn();
      try {
        const neu = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: 'user', width: { ideal: 640 }, height: { ideal: 480 } } });
        if (nr !== nummer) { neu.getTracks().forEach((t) => t.stop()); return false; }
        strom = neu;
        if (!quelle.isConnected) document.body.append(quelle);
        quelle.srcObject = neu;
        await quelle.play();
        augen ??= await erkenner('pose_full.task');
        if (nr !== nummer) return false;
        schau(nr, bild);
        return true;
      } catch (e) {
        console.warn('Kamera', e);
        if (nr === nummer) halteAn();
        return false;
      }
    },
    kameraAus(nr) {
      if (nr !== nummer) return;
      nummer = 0;
      halteAn();
    },
    vorschau() {
      const v = document.createElement('video');
      v.muted = true;
      v.autoplay = true;
      v.playsInline = true;
      v.style.cssText = 'width:100%;height:100%;object-fit:cover;transform:scaleX(-1);pointer-events:none';
      v.srcObject = strom;
      v.play().catch(() => {});
      return v;
    },
  };

  // Beim zweiten Mal geht es auch ohne Netz.
  if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch((e) => console.info('offline', e));
})();
