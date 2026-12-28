import 'speech_engine.dart';

SpeechToTextEngine createPlatformSpeechToTextEngine() => _WebSpeechStub();

class _WebSpeechStub implements SpeechToTextEngine {
  @override
  bool get isSupported => false;

  @override
  Future<bool> isModelDownloaded(String speechModelId) async => false;

  @override
  Future<void> downloadModel(String speechModelId) async {
    throw UnsupportedError(
      'Offline Whisper voice input is available on desktop and mobile apps.',
    );
  }

  @override
  Future<void> startRecording() async {
    throw UnsupportedError(
      'Offline Whisper voice input is available on desktop and mobile apps.',
    );
  }

  @override
  Future<String> stopAndTranscribe(String speechModelId) async => '';

  @override
  Future<void> cancelRecording() async {}

  @override
  Future<void> dispose() async {}
}
