enum VoiceInputStatus {
  idle,
  downloadingModel,
  recording,
  transcribing,
  error,
}

/// Structured voice error so the UI can give helpful guidance (for example,
/// opening macOS Microphone privacy settings when access is denied).
class VoiceInputException implements Exception {
  const VoiceInputException(
    this.message, {
    this.isPermissionDenied = false,
    this.isNoDevice = false,
  });

  final String message;
  final bool isPermissionDenied;
  final bool isNoDevice;

  @override
  String toString() => message;
}

/// Platform-agnostic interface for 100% local speech-to-text.
abstract class SpeechToTextEngine {
  bool get isSupported;
  Future<bool> isModelDownloaded(String speechModelId);
  Future<void> downloadModel(String speechModelId);
  Future<void> startRecording();
  Future<String> stopAndTranscribe(String speechModelId);
  Future<void> cancelRecording();
  Future<void> dispose();
}
