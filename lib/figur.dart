/// Zeichnet das Strichmännchen, seine Geräte und das, was die Kamera erkennt.
library;

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'trainer.dart';
import 'uebungen.dart';

const tartan = Color(0xFFC8432B), kreide = Color(0xFFF7F5F0), tinte = Color(0xFF15171C), gelb = Color(0xFFFFD21F), grau = Color(0xFF6B7079), linie = Color(0xFFDEDAD0);

Paint strich(Color f, double w) => Paint()
  ..color = f
  ..strokeWidth = w
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
Paint fuell(Color f) => Paint()..color = f;

final _rahmen = <String, Rect>{};

/// Platz, den die ganze Bewegung braucht
Rect _platz(Uebung u) => _rahmen[u.id] ??= () {
      var r = const Rect.fromLTRB(-40, 0, 40, 60);
      for (var i = 0; i <= 40; i++) {
        final k = Koerper(u.bei(i / 20), u.vorne);
        for (final o in [k.kopf, k.handN, k.handF, k.fussN, k.fussF, k.ellN, k.knieN, k.knieF, k.huefte]) {
          r = r.expandToInclude(Rect.fromCircle(center: o, radius: 14));
        }
      }
      if (u.id == 'wandliege') r = r.expandToInclude(const Rect.fromLTRB(0, 0, 88, 10));
      if (u.id == 'bandrudern') r = r.expandToInclude(const Rect.fromLTRB(0, 0, 92, 10));
      return Rect.fromLTRB(r.left, 0, r.right, r.bottom);
    }();

class Figur extends CustomPainter {
  final Uebung u;
  final double t; // in Wiederholungen
  final bool dunkel; // auf der roten Bahn: helle Figur
  const Figur(this.u, this.t, {this.dunkel = false});

  @override
  void paint(Canvas c, Size s) {
    final p = _platz(u), f = min(s.width / (p.width + 10), s.height / (p.height + 14));
    final pose = u.bei(t), k = Koerper(pose, u.vorne);
    c.save();
    c.translate(s.width / 2 - p.center.dx * f, s.height - 9 * f);
    c.scale(f, -f);
    final koerper = dunkel ? kreide : tinte, hinten = dunkel ? const Color(0xFFE9B3A6) : const Color(0xFF8D929B);
    final aktiv = dunkel ? gelb : tartan, holz = dunkel ? const Color(0xFF7E2416) : const Color(0xFFB9B4A8);

    c.drawLine(Offset(p.left - 4, -5), Offset(p.right + 4, -5), strich(holz, 2.5));
    if (u.id == 'wandsitz') c.drawRect(const Rect.fromLTRB(-37, -5, -30, 122), fuell(holz));
    if (u.geraet == Geraet.stuhl) {
      c.drawLine(const Offset(-44, 45), const Offset(-5, 45), strich(holz, 5));
      c.drawLine(const Offset(-42, 43), const Offset(-42, -3), strich(holz, 4));
      c.drawLine(const Offset(-8, 43), const Offset(-8, -3), strich(holz, 4));
      c.drawLine(const Offset(-43, 45), const Offset(-47, 84), strich(holz, 4));
    }
    if (u.id == 'wandliege') c.drawRect(const Rect.fromLTRB(79, -5, 86, 178), fuell(holz));
    if (u.id == 'spagathoch' || u.id == 'spagattief') c.drawRect(Rect.fromLTRB(k.handN.dx - 8, -5, k.handN.dx + 10, k.handN.dy - 3), fuell(holz)); // Bücherstapel
    if (u.id == 'spagattief') c.drawRRect(RRect.fromLTRBR(-24, -4, 8, 12, const Radius.circular(6)), fuell(holz)); // Kissen
    if (u.id == 'bandbizeps') c.drawLine(k.fussN, k.handN, strich(dunkel ? kreide : tinte, 2.4));
    if (u.id == 'bandrudern') {
      c.drawLine(const Offset(90, -4), const Offset(90, 130), strich(holz, 5));
      c.drawLine(k.handN, const Offset(90, 108), strich(aktiv, 2.4));
    }

    final m = u.muskeln.firstWhere((m) => m != Muskel.beweglich);
    final beine = {Muskel.beine, Muskel.po, Muskel.ausdauer}.contains(m), arme = {Muskel.arme, Muskel.brust, Muskel.schulter, Muskel.ruecken}.contains(m);
    final mitte = {Muskel.bauch, Muskel.ruecken}.contains(m);
    void glied(Offset a, Offset b, Offset d, Color f, double w) => c.drawPath(Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy)..lineTo(d.dx, d.dy), strich(f, w));

    final fern = u.vorne ? koerper : hinten;
    glied(k.huefteF, k.knieF, k.fussF, beine && u.vorne ? aktiv : fern, 9);
    c.drawLine(k.fussF, k.zehF, strich(fern, 6));
    glied(k.schulterF, k.ellF, k.handF, arme && u.vorne ? aktiv : fern, 7.5);
    if (u.vorne) {
      c.drawLine(k.schulterN, k.schulterF, strich(koerper, 9));
      c.drawLine(k.huefteN, k.huefteF, strich(koerper, 9));
    }
    c.drawLine(k.huefte, k.hals, strich(mitte ? aktiv : koerper, 11));
    c.drawLine(k.hals, k.kopf, strich(koerper, 7));
    glied(k.huefteN, k.knieN, k.fussN, beine ? aktiv : koerper, 9);
    c.drawLine(k.fussN, k.zehN, strich(koerper, 6));
    c.drawCircle(k.kopf, 11, fuell(koerper));
    glied(k.schulterN, k.ellN, k.handN, arme ? aktiv : koerper, 7.5);

    if (u.id == 'bandauf') {
      c.drawLine(k.handN, k.handF, strich(dunkel ? kreide : tinte, 2.4));
    }
    if (u.geraet == Geraet.hanteln) {
      for (final h in u.vorne ? [k.handN, k.handF] : [k.handN]) {
        c.drawLine(h - const Offset(8, 0), h + const Offset(8, 0), strich(holz, 3));
        for (final x in [-8.0, 8.0]) {
          c.drawLine(h + Offset(x, -5), h + Offset(x, 5), strich(dunkel ? tinte : grau, 5));
        }
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Figur alt) => alt.t != t || alt.u != u || alt.dunkel != dunkel;
}

/// Laufbahn mit weißen Linien, auf der die Figur trainiert
class Bahn extends CustomPainter {
  const Bahn();
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, fuell(tartan));
    final flucht = Offset(s.width * .5, -s.height * .25);
    for (var i = -4; i <= 4; i++) {
      final unten = Offset(s.width * (.5 + i * .3), s.height * 1.02);
      c.drawLine(Offset.lerp(flucht, unten, .55)!, unten, strich(kreide.withValues(alpha: .34), 3));
    }
    c.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, s.height), [tartan, tartan.withValues(alpha: 0)], [.3, 1]));
  }

  @override
  bool shouldRepaint(Bahn alt) => false;
}

/// Erkannte Gelenke über dem gespiegelten Kamerabild
class Gelenke extends CustomPainter {
  final Punkte? p;
  final Size bild;
  const Gelenke(this.p, this.bild);
  @override
  void paint(Canvas c, Size s) {
    final p = this.p;
    if (p == null) return;
    Offset o(Offset v) => Offset((1 - v.dx / bild.width) * s.width, -v.dy / bild.height * s.height);
    for (final (a, b) in const [
      (P.schulterL, P.schulterR), (P.huefteL, P.huefteR), (P.schulterL, P.huefteL), (P.schulterR, P.huefteR), (P.schulterL, P.ellL), (P.ellL, P.handL),
      (P.schulterR, P.ellR), (P.ellR, P.handR), (P.huefteL, P.knieL), (P.knieL, P.fussL), (P.huefteR, P.knieR), (P.knieR, P.fussR),
    ]) {
      if (p[a] != null && p[b] != null) c.drawLine(o(p[a]!), o(p[b]!), strich(gelb, 4));
    }
  }

  @override
  bool shouldRepaint(Gelenke alt) => true;
}
