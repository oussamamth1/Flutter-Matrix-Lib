import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:permission_handler/permission_handler.dart';

class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();

  String? _path;
  bool _starting = false;

  /// ---------------------------
  /// PERMISSION
  /// ---------------------------
  Future<bool> hasPermission() async {

    final status = await Permission.microphone.request();

    if (status.isGranted) {
      debugPrint('[REC] Microphone permission granted');
      return true;
    }

    if (status.isPermanentlyDenied) {
      debugPrint('[REC] Microphone permanently denied → opening settings');
      await openAppSettings();
    }

    debugPrint('[REC] Microphone permission denied');
    return false;
  }

  /// ---------------------------
  /// START RECORDING
  /// ---------------------------
  Future<void> start() async {
    if (_starting) return;

    final alreadyRecording = await _safeIsRecording();
    if (alreadyRecording) {
      debugPrint('[REC] Already recording — ignoring start()');
      return;
    }

    if (!await hasPermission()) return;

    try {
      _starting = true;

      final dir = await getTemporaryDirectory();
      _path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      debugPrint('[REC] Starting recording → $_path');

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
        ),
        path: _path!,
      );

      // Small Android stabilization delay
      await Future.delayed(const Duration(milliseconds: 120));
    } catch (e) {
      debugPrint('[REC] start() ERROR: $e');
      rethrow;
    } finally {
      _starting = false;
    }
  }

  /// ---------------------------
  /// STOP RECORDING
  /// ---------------------------
  Future<String?> stop() async {
    try {
      final recording = await _safeIsRecording();
      if (!recording) {
        debugPrint('[REC] stop() ignored — not recording');
        return null;
      }

      final path = await _recorder.stop();

      debugPrint('[REC] Stopped recording → $path');

      return path ?? _path;
    } catch (e) {
      debugPrint('[REC] stop() ERROR: $e');
      return null;
    }
  }

  /// ---------------------------
  /// CANCEL RECORDING
  /// ---------------------------
  Future<void> cancel() async {
    try {
      final recording = await _safeIsRecording();
      if (!recording) return;

      debugPrint('[REC] Cancel recording');

      await _recorder.cancel();
    } catch (e) {
      debugPrint('[REC] cancel() ERROR: $e');
    }
  }

  /// ---------------------------
  /// STATE
  /// ---------------------------
  Future<bool> isRecording() => _safeIsRecording();

  Future<bool> _safeIsRecording() async {
    try {
      return await _recorder.isRecording();
    } catch (_) {
      // Prevent MissingPluginException crash
      return false;
    }
  }

  /// ---------------------------
  /// DISPOSE
  /// ---------------------------
  Future<void> dispose() async {
    try {
      final recording = await _safeIsRecording();
      if (recording) {
        await _recorder.stop();
      }
    } catch (_) {}

    await _recorder.dispose();
    debugPrint('[REC] Disposed');
  }
}
