library;

import 'dart:js_interop';

@JS('strich.sprich')
external void _sprich(String pfad);
@JS('strich.still')
external void _still();
@JS('strich.wach')
external void _wach(bool an);

Future<void> android(String was, [Object? wert]) async {
  switch (was) {
    case 'sprich':
      _sprich('assets/assets/stimme/$wert.m4a');
    case 'still':
      _still();
    case 'wach':
      _wach(wert == true);
  }
}
