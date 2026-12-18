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

  static Future<void> start({required bool microphone}) async {
    await _methods.invokeMethod<String>(
      'startRecording',
      <String, dynamic>{'microphone': microphone},
    );
  }

  static Future<void> pause() => _methods.invokeMethod<void>('pauseRecording');
  static Future<void> resume() => _methods.invokeMethod<void>('resumeRecording');
  static Future<void> stop() => _methods.invokeMethod<void>('stopRecording');
}
