import 'speech_engine.dart';
import 'whisper_speech_engine_stub.dart'
    if (dart.library.io) 'whisper_speech_engine_io.dart';

SpeechToTextEngine createSpeechToTextEngine() =>
    createPlatformSpeechToTextEngine();
