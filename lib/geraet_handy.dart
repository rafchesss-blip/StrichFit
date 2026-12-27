library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _kanal = MethodChannel('strichfit');

/// Ruft Android. Fehlt der Kanal (in Tests), passiert nichts.
Future<void> android(String was, [Object? wert]) async {
  try {
    await _kanal.invokeMethod<void>(was, wert);
  } on MissingPluginException {
    debugPrint('kein Kanal: $was');
  } on PlatformException catch (e) {
    debugPrint('$was: $e');
  }
}
