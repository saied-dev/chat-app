import 'dart:io' show File;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class VoiceRecording {
  const VoiceRecording({required this.bytes, required this.extension, this.file});
  final Uint8List bytes;
  final String extension;
  final File? file;
}

class AudioRecorderService {
  AudioRecorderService._();
  static final AudioRecorderService instance = AudioRecorderService._();

  final AudioRecorder _recorder = AudioRecorder();
  DateTime? _startedAt;

  bool get isActive => _startedAt != null;

  Duration get elapsed => _startedAt == null ? Duration.zero : DateTime.now().difference(_startedAt!);

  Future<bool> start() async {
    if (isActive) return true; // already recording — no-op instead of restarting
    if (!await _recorder.hasPermission()) return false;

    if (kIsWeb) {
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.opus, bitRate: 64000), path: 'voice.webm');
    } else {
      final dir = await getTemporaryDirectory();
      final recordPath = path.join(dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a');
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000), path: recordPath);
    }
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

  Future<VoiceRecording?> stop() async {
    final result = await _recorder.stop();
    _startedAt = null;
    if (result == null) return null;

    if (kIsWeb) {
      // `result` is a blob: URL for the in-memory recording; fetch its bytes.
      final response = await http.get(Uri.parse(result));
      return VoiceRecording(bytes: response.bodyBytes, extension: 'webm');
    }

    final file = File(result);
    final bytes = await file.readAsBytes();
    return VoiceRecording(bytes: bytes, extension: 'm4a', file: file);
  }

  Future<void> cancel() async {
    await _recorder.cancel();
    _startedAt = null;
  }

  void dispose() {
    _recorder.dispose();
  }
}
