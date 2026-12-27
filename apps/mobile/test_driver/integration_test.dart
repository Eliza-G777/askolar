import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Runs integration_test/ on a phone and keeps the pictures it takes in build/phone-pictures (GitHub offers them for download).
Future<void> main() => integrationDriver(onScreenshot: (name, bytes, [args]) async {
      final f = File('build/phone-pictures/$name.png');
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes);
      return bytes.isNotEmpty;
    });
