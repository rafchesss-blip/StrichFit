/// Kamera und Posenerkennung: auf Android mit ML Kit, im Browser (iPhone, iPad, Mac) mit MediaPipe
library;

export 'auge_handy.dart' if (dart.library.js_interop) 'auge_web.dart';
