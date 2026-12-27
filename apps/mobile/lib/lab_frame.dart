/// Where a packed lab's page runs: the phone's own web view in the app, a closed frame in the browser preview.
library;

export 'lab_frame_app.dart' if (dart.library.js_interop) 'lab_frame_web.dart';
