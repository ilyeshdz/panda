import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import 'speech_engine.dart';
import 'wav_encoder.dart';

SpeechToTextEngine createPlatformSpeechToTextEngine() => WhisperSpeechEngine();

/// On-device speech-to-text powered by `record` + `whisper_ggml` (`whisper.cpp`).
///
/// Uses `AudioEncoder.pcm16bits` on Apple platforms to bypass CoreAudio's
/// `AVAudioFile` error `2003334207` (`'wht?'`) triggered by `AudioEncoder.wav`
/// with 16 kHz mono settings on macOS. Raw PCM16 samples are wrapped in a
/// standard 44-byte RIFF/WAVE header right before Whisper transcription, and
/// all temporary audio files are deleted immediately afterwards.
class WhisperSpeechEngine implements SpeechToTextEngine {
  WhisperSpeechEngine({
    AudioRecorder? recorder,
    WhisperController? controller,
  }) : _recorder = recorder ?? AudioRecorder(),
       _controller = controller ?? WhisperController();

  final AudioRecorder _recorder;
  final WhisperController _controller;
  String? _activePcmPath;

  @override
  bool get isSupported =>
      Platform.isMacOS ||
      Platform.isLinux ||
      Platform.isWindows ||
      Platform.isIOS ||
      Platform.isAndroid;

  WhisperModel _mapModel(String speechModelId) {
    return switch (speechModelId) {
      'whisper-tiny' => WhisperModel.tiny,
      'whisper-small' => WhisperModel.small,
      'whisper-medium' => WhisperModel.medium,
      'whisper-large' => WhisperModel.large,
      _ => WhisperModel.base,
    };
  }

  @override
  Future<bool> isModelDownloaded(String speechModelId) async {
    if (!isSupported) return false;
    final path = await _controller.getPath(_mapModel(speechModelId));
    final file = File(path);
    return await file.exists() && await file.length() > 1024;
  }

  @override
  Future<void> downloadModel(String speechModelId) async {
    await _controller.downloadModel(_mapModel(speechModelId));
  }

  @override
  Future<void> startRecording() async {
    final permitted = await _recorder.hasPermission(request: true);
    if (!permitted) {
      throw const VoiceInputException(
        'Microphone access is turned off for Panda. Enable it in System Settings → Privacy & Security → Microphone.',
        isPermissionDenied: true,
      );
    }

    if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
      try {
        final devices = await _recorder.listInputDevices();
        if (devices.isEmpty) {
          throw const VoiceInputException(
            'No microphone was detected. Connect a microphone and try again.',
            isNoDevice: true,
          );
        }
      } on VoiceInputException {
        rethrow;
      } catch (_) {}
    }

    final tempDir = await getTemporaryDirectory();
    if (!await tempDir.exists()) {
      await tempDir.create(recursive: true);
    }
    final pcmPath = p.join(
      tempDir.path,
      'panda_voice_${DateTime.now().millisecondsSinceEpoch}.pcm',
    );
    _activePcmPath = pcmPath;

    try {
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
        ),
        path: pcmPath,
      );
    } catch (error) {
      _activePcmPath = null;
      final message = error.toString().toLowerCase();
      if (message.contains('permission') || message.contains('denied')) {
        throw const VoiceInputException(
          'Microphone access is turned off for Panda. Enable it in System Settings → Privacy & Security → Microphone.',
          isPermissionDenied: true,
        );
      }
      throw VoiceInputException(
        'Could not start audio recording. Check your input device and try again. ($error)',
      );
    }
  }

  @override
  Future<String> stopAndTranscribe(String speechModelId) async {
    final pcmPath = await _recorder.stop() ?? _activePcmPath;
    _activePcmPath = null;
    if (pcmPath == null) return '';

    final pcmFile = File(pcmPath);
    final wavPath = pcmPath.replaceAll(RegExp(r'\.pcm$'), '.wav');
    final wavFile = File(wavPath == pcmPath ? '$pcmPath.wav' : wavPath);

    try {
      if (!await pcmFile.exists()) return '';
      final pcmBytes = await pcmFile.readAsBytes();
      if (pcmBytes.length < 3200) {
        // Less than ~0.1s of audio captured.
        return '';
      }

      final wavBytes = wrapPcm16AsWav(pcmBytes, sampleRate: 16000, channels: 1);
      await wavFile.writeAsBytes(wavBytes, flush: true);

      final result = await _controller.transcribe(
        model: _mapModel(speechModelId),
        audioPath: wavFile.path,
        lang: 'auto',
      );
      return result?.transcription.text.trim() ?? '';
    } finally {
      // Remove both raw PCM and temporary WAV immediately for privacy.
      for (final file in [pcmFile, wavFile]) {
        if (await file.exists()) {
          try {
            await file.delete();
          } catch (_) {}
        }
      }
    }
  }

  @override
  Future<void> cancelRecording() async {
    final path = _activePcmPath;
    _activePcmPath = null;
    try {
      await _recorder.cancel();
    } catch (_) {}
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
    }
  }

  @override
  Future<void> dispose() async {
    await cancelRecording();
    await _recorder.dispose();
  }
}
