/// A short lesson recorded with the phone's camera. It is kept in the teacher's own private folder, and students see it only once the
/// teacher says so. The database decides who may record and for which lecture.
library;

import 'dart:async';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';
import 'services.dart';

/// Long enough to explain one idea, short enough to send on a slow network (about 8 MB a minute).
const maxLessonSeconds = 300;
const maxLessonBytes = 300 * 1024 * 1024;

bool canRecordLessons(Profile? u) => const {'tutor', 'teacher', 'educator', 'admin'}.contains(u?.role);

typedef LessonPlace = ({String id, String title, String course});
typedef Recording = ({Uint8List bytes, String mime, int seconds});

/// A random (version 4) id: the file's name in the private folder.
String newFileId([Random? from]) {
  final r = from ?? Random.secure(), b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// The camera, or a pretend one in the sample version and in tests.
abstract class LessonCamera {
  /// Throws [CameraRefused] when the person said no, or when there is no camera.
  Future<void> open();
  bool get isOpen;
  bool get canFlip;
  Future<void> flip();
  Widget preview();
  Future<void> start();
  Future<({Uint8List bytes, String mime})> stop();
  Future<void> close();
}

class CameraRefused implements Exception {
  const CameraRefused({this.none = false});
  final bool none;
}

class PhoneCamera implements LessonCamera {
  CameraController? _c;
  List<CameraDescription> _all = const [];
  bool _front = true;
  @override
  bool get isOpen => _c?.value.isInitialized ?? false;
  @override
  bool get canFlip => _all.map((c) => c.lensDirection).toSet().length > 1;

  @override
  Future<void> open() async {
    try {
      if (_all.isEmpty) _all = await availableCameras();
      if (_all.isEmpty) throw const CameraRefused(none: true);
      final want = _front ? CameraLensDirection.front : CameraLensDirection.back;
      final c = CameraController(_all.firstWhere((x) => x.lensDirection == want, orElse: () => _all.first), ResolutionPreset.medium, videoBitrate: 1000000, audioBitrate: 64000);
      _c = c;
      await c.initialize();
    } on CameraException catch (_) {
      await close();
      throw const CameraRefused();
    }
  }

  @override
  Future<void> flip() async {
    _front = !_front;
    await close();
    await open();
  }

  @override
  Widget preview() => _c == null ? const SizedBox.shrink() : CameraPreview(_c!);
  @override
  Future<void> start() async => _c!.startVideoRecording();
  @override
  Future<({Uint8List bytes, String mime})> stop() async {
    final f = await _c!.stopVideoRecording();
    // a browser makes webm, a phone makes mp4
    return (bytes: await f.readAsBytes(), mime: (f.mimeType ?? '').contains('webm') || (kIsWeb && f.mimeType == null) ? 'video/webm' : 'video/mp4');
  }

  @override
  Future<void> close() async {
    final c = _c;
    _c = null;
    await c?.dispose();
  }
}

class PretendCamera implements LessonCamera {
  PretendCamera({this.refuse = false});
  bool refuse;
  bool _open = false;
  int flips = 0;
  @override
  bool get isOpen => _open;
  @override
  bool get canFlip => true;
  @override
  Future<void> open() async {
    if (refuse) throw const CameraRefused();
    _open = true;
  }

  @override
  Future<void> flip() async => flips++;
  @override
  Widget preview() => const ColoredBox(color: Color(0xFF1B2A4A), child: Center(child: Icon(Icons.videocam_outlined, size: 56, color: Color(0xFFB9C6E4))));
  @override
  Future<void> start() async {}
  @override
  Future<({Uint8List bytes, String mime})> stop() async => (bytes: Uint8List.fromList(List.filled(1024, 1)), mime: 'video/mp4');
  @override
  Future<void> close() async => _open = false;
}

abstract class LessonRecordings {
  bool get isDemo;
  /// The lectures of my own courses.
  Future<List<LessonPlace>> places(Profile who);
  /// Sends the video to my private folder and returns its id. Students do not see it yet.
  Future<({String id, String path})> keep(Profile who, Recording r, {required String title, String? lesson});
  Future<void> show(String id, bool on);
  Future<void> remove(String id);
  /// An address that opens this video for an hour; null in the sample version.
  Future<Uri?> watch(String path);
}

class LiveLessonRecordings implements LessonRecordings {
  static const _bucket = 'studio-files';
  SupabaseClient get _c => Supabase.instance.client;
  @override
  bool get isDemo => false;

  @override
  Future<List<LessonPlace>> places(Profile who) async {
    final rows = await _c.from('courses').select('title,lessons(id,title,position)').or('created_by.eq.${who.id},tutor_id.eq.${who.id}').order('title', ascending: true).limit(60).timeout(const Duration(seconds: 30));
    return [
      for (final r in rows)
        for (final l in [...(r['lessons'] as List? ?? const [])]..sort((a, b) => ((a['position'] as num?) ?? 0).compareTo((b['position'] as num?) ?? 0))) (id: '${l['id']}', title: '${l['title']}', course: '${r['title']}'),
    ];
  }

  Future<T> _say<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw ActionFailure(e.message);
    }
  }

  @override
  Future<({String id, String path})> keep(Profile who, Recording r, {required String title, String? lesson}) async {
    final path = '${who.id}/${newFileId()}.${r.mime == 'video/webm' ? 'webm' : 'mp4'}';
    await _c.storage.from(_bucket).uploadBinary(path, r.bytes, fileOptions: FileOptions(contentType: r.mime));
    try {
      final id = await _say(() => _c.rpc('register_file', params: {
            'p_kind': 'solo', 'p_path': path, 'p_mime': r.mime, 'p_size': r.bytes.length, 'p_seconds': r.seconds, 'p_title': title, 'p_lesson': lesson, 'p_trim_start': 0, 'p_trim_end': null,
          }));
      return (id: '$id', path: path);
    } catch (_) {
      // nothing is left lying in the folder without a name
      try { await _c.storage.from(_bucket).remove([path]); } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> show(String id, bool on) => _say(() async => _c.rpc('set_file_published', params: {'p_id': id, 'p_published': on}));
  @override
  Future<void> remove(String id) => _say(() async => _c.rpc('delete_file', params: {'p_id': id}));
  @override
  Future<Uri?> watch(String path) async => Uri.parse(await _c.storage.from(_bucket).createSignedUrl(path, 3600));
}

class DemoLessonRecordings implements LessonRecordings {
  final kept = <String, ({String title, String? lesson, int seconds, bool shown})>{};
  @override
  bool get isDemo => true;
  @override
  Future<List<LessonPlace>> places(Profile who) async => const [
        (id: 'dl1', title: 'Why ice floats', course: 'Demo: Chemistry you can see'),
        (id: 'dl2', title: 'Acids at home', course: 'Demo: Chemistry you can see'),
      ];
  @override
  Future<({String id, String path})> keep(Profile who, Recording r, {required String title, String? lesson}) async {
    final id = 'rec-${kept.length + 1}';
    kept[id] = (title: title, lesson: lesson, seconds: r.seconds, shown: false);
    return (id: id, path: '${who.id}/$id.mp4');
  }

  @override
  Future<void> show(String id, bool on) async {
    final k = kept[id];
    if (k == null) throw const ActionFailure('File not found');
    kept[id] = (title: k.title, lesson: k.lesson, seconds: k.seconds, shown: on);
  }

  @override
  Future<void> remove(String id) async => kept.remove(id);
  @override
  Future<Uri?> watch(String path) async => null;
}

final _demo = DemoLessonRecordings();
LessonRecordings lessonRecordings() => AppConfig.live ? LiveLessonRecordings() : _demo;
LessonCamera lessonCamera() => AppConfig.live ? PhoneCamera() : PretendCamera();
