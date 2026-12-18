import 'dart:async';
import 'package:flutter/services.dart';

class RecordingService {
  RecordingService._();

  static const MethodChannel _methods = MethodChannel('screenflow/recorder');
  static const EventChannel _events = EventChannel('screenflow/recorder_events');

  static Stream<Map<String, dynamic>> get events =>
      _events.receiveBroadcastStream().map(
        (event) => Map<String, dynamic>.from(event as Map),
      );

  static Future<List<Map<String, dynamic>>> getRecordings() async {
    final result = await _methods.invokeMethod<List<dynamic>>('getRecordings');
    return (result ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  static Future<void> openRecording(String uri) =>
      _methods.invokeMethod<void>('openRecording', <String, dynamic>{'uri': uri});

  static Future<bool> deleteRecording(String uri) async =>
      await _methods.invokeMethod<bool>('deleteRecording', <String, dynamic>{'uri': uri}) ?? false;

  static Future<void> start({required bool microphone}) async {
    await _methods.invokeMethod<String>(
      'startRecording',
      <String, dynamic>{'microphone': microphone},
    );
  }

  static Future<void> captureScreenshot() async {
    await _methods.invokeMethod<String>('captureScreenshot');
  }

  static Future<bool> canDrawOverlays() async =>
      await _methods.invokeMethod<bool>('canDrawOverlays') ?? false;

  static Future<void> requestOverlayPermission() =>
      _methods.invokeMethod<void>('requestOverlayPermission');

  static Future<void> setFloatingControlsEnabled(bool enabled) =>
      _methods.invokeMethod<void>(
        'setFloatingControlsEnabled',
        <String, dynamic>{'enabled': enabled},
      );

  static Future<void> pause() => _methods.invokeMethod<void>('pauseRecording');
  static Future<void> resume() => _methods.invokeMethod<void>('resumeRecording');
  static Future<void> stop() => _methods.invokeMethod<void>('stopRecording');
}
