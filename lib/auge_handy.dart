/// Kamera und Posenerkennung (ML Kit). Alles bleibt auf dem Handy: Die App hat keine Internet-Erlaubnis,
/// Bilder werden nur im Speicher ausgewertet und nie abgelegt.
library;

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'pose.dart';
import 'trainer.dart';

const _namen = {
  P.nase: PoseLandmarkType.nose,
  P.schulterL: PoseLandmarkType.leftShoulder, P.schulterR: PoseLandmarkType.rightShoulder,
  P.ellL: PoseLandmarkType.leftElbow, P.ellR: PoseLandmarkType.rightElbow,
  P.handL: PoseLandmarkType.leftWrist, P.handR: PoseLandmarkType.rightWrist,
  P.huefteL: PoseLandmarkType.leftHip, P.huefteR: PoseLandmarkType.rightHip,
  P.knieL: PoseLandmarkType.leftKnee, P.knieR: PoseLandmarkType.rightKnee,
  P.fussL: PoseLandmarkType.leftAnkle, P.fussR: PoseLandmarkType.rightAnkle,
};

class Auge extends ChangeNotifier {
  CameraController? kamera;
  Punkte? punkte; // null: niemand sicher zu sehen
  final _seite = Seite();
  int _langsam = 0;
  bool _genau = true;
  int bilder = 0; // zählt jedes ausgewertete Bild
  Size groesse = const Size(3, 4); // aufrecht
  PoseDetector? _erkenner;
  bool _beschaeftigt = false, _zu = false;

  bool get links => _seite.links;
  bool get bereit => kamera != null;

  /// Das Kamerabild, gespiegelt, mit [darauf] darüber
  Widget vorschau(Widget darauf) => CameraPreview(kamera!, child: darauf);

  /// false: keine Kamera oder nicht erlaubt
  Future<bool> oeffne() async {
    if (_zu) return false;
    try {
      final alle = await availableCameras();
      if (alle.isEmpty) return false;
      final c = alle.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => alle.first);
      final k = CameraController(c, ResolutionPreset.medium, enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
      await k.initialize();
      if (_zu) {
        await k.dispose();
        return false;
      }
      _erkenner ??= PoseDetector(options: PoseDetectorOptions(model: PoseDetectionModel.accurate));
      final dreh = InputImageRotationValue.fromRawValue(c.sensorOrientation) ?? InputImageRotation.rotation0deg;
      await k.startImageStream((b) => _bild(b, dreh));
      kamera = k;
      notifyListeners();
      return true;
    } on CameraException catch (e) {
      debugPrint('Kamera: $e');
      return false;
    } on PlatformException catch (e) {
      debugPrint('Kamera: $e');
      return false;
    }
  }

  Future<void> _bild(CameraImage b, InputImageRotation dreh) async {
    if (_beschaeftigt || _zu) return;
    _beschaeftigt = true;
    final uhr = Stopwatch()..start();
    try {
      final quer = dreh == InputImageRotation.rotation90deg || dreh == InputImageRotation.rotation270deg;
      final w = b.width.toDouble(), h = b.height.toDouble();
      final posen = await _erkenner!.processImage(InputImage.fromBytes(
          bytes: b.planes.first.bytes,
          metadata: InputImageMetadata(size: Size(w, h), rotation: dreh, format: InputImageFormat.nv21, bytesPerRow: b.planes.first.bytesPerRow)));
      if (_zu) return;
      groesse = quer ? Size(h, w) : Size(w, h);
      if (posen.isEmpty) {
        punkte = null;
      } else {
        final r = {
          for (final MapEntry(:key, :value) in _namen.entries)
            if (posen.first.landmarks[value] case final m?) key: (x: m.x, y: m.y, z: m.z, sicher: m.likelihood),
        };
        _seite.sieh(r);
        punkte = sichere(r, groesse, links: links);
      }
      // Das genaue Modell ist für ältere Handys zu langsam, dann lieber das schnelle.
      if (_genau && bilder > 5) {
        _langsam = uhr.elapsedMilliseconds > 220 ? _langsam + 1 : 0;
        if (_langsam > 12) {
          _genau = false;
          final alt = _erkenner;
          _erkenner = PoseDetector(options: PoseDetectorOptions());
          await alt?.close();
        }
      }
      bilder++;
      notifyListeners();
    } on PlatformException catch (e) {
      debugPrint('Pose: $e');
    } finally {
      _beschaeftigt = false;
    }
  }

  Future<void> schliesse() async {
    final k = kamera;
    kamera = null;
    punkte = null;
    if (!_zu) notifyListeners();
    await k?.dispose();
  }

  @override
  void dispose() {
    _zu = true;
    unawaited(schliesse());
    unawaited(_erkenner?.close());
    super.dispose();
  }
}
