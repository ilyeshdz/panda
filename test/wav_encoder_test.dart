import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/core/speech/wav_encoder.dart';

void main() {
  test('wraps raw PCM16 bytes in a valid 44-byte RIFF/WAVE header', () {
    final pcm = Uint8List.fromList(List.generate(320, (i) => i % 256));
    final wav = wrapPcm16AsWav(pcm, sampleRate: 16000, channels: 1);

    expect(wav.length, 44 + pcm.length);
    // RIFF
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    // WAVE
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    // fmt 
    expect(String.fromCharCodes(wav.sublist(12, 16)), 'fmt ');
    // data
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');

    final data = ByteData.sublistView(wav);
    expect(data.getUint32(4, Endian.little), 36 + pcm.length);
    expect(data.getUint16(20, Endian.little), 1); // PCM
    expect(data.getUint16(22, Endian.little), 1); // Mono
    expect(data.getUint32(24, Endian.little), 16000);
    expect(data.getUint32(28, Endian.little), 32000);
    expect(data.getUint16(34, Endian.little), 16);
    expect(data.getUint32(40, Endian.little), pcm.length);
    expect(wav.sublist(44), pcm);
  });
}
