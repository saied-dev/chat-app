import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioRecorderService {
  AudioRecorderService._();
  static final AudioRecorderService instance = AudioRecorderService._();

  final AudioRecorder _recorder = AudioRecorder();
  DateTime? _startedAt;

  bool get isActive => _startedAt != null;

  Duration get elapsed => _startedAt == null ? Duration.zero : DateTime.now().difference(_startedAt!);

  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final recordPath = path.join(dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a');
    await _recorder.start(
      const RecordConfig(bitRate: 64000),
      path: recordPath,
    );
    _startedAt = DateTime.now();
    return true;
  }


  Stream<double> amplitudeStream() {
    return _recorder.onAmplitudeChanged(const Duration(milliseconds: 150)).map((amp) {
      const floorDb = -45.0;
      final clamped = amp.current.clamp(floorDb, 0.0);
      return (clamped - floorDb) / -floorDb;
    });
  }

  Future<File?> stop() async {
    final path = await _recorder.stop();
    _startedAt = null;
    if (path == null) return null;
    return File(path);
  }

  Future<void> cancel() async {
    await _recorder.cancel();
    _startedAt = null;
  }

  void dispose() {
    _recorder.dispose();
  }
}
