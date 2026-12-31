import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

void main(List<String> args) {
  final jobs = (jsonDecode(File(args.first).readAsStringSync()) as List);
  final env = Platform.environment;
  final root = Directory('artifacts/clips').absolute.path;
  sherpa.initBindings(
    env['SHERPA_LIB'] ??
        '${env["HOME"]}/.pub-cache/hosted/pub.dev/sherpa_onnx_macos-2.0.1/macos',
  );
  final dir = env['SUPERTONIC'] ?? '../artifacts/scene-build/voice';
  final kokoro = env['KOKORO'] ?? 'artifacts/kokoro-int8-multi-lang-v1_1';
  for (final zh in [false, true]) {
    final matching = jobs.where((e) => (e['lang'] == 'zh') == zh).toList();
    if (matching.isEmpty) continue;
    final engine = sherpa.OfflineTts(
      sherpa.OfflineTtsConfig(
        model:
            zh
                ? sherpa.OfflineTtsModelConfig(
                  numThreads: 1,
                  kokoro: sherpa.OfflineTtsKokoroModelConfig(
                    model: '$kokoro/model.int8.onnx',
                    tokens: '$kokoro/tokens.txt',
                    voices: '$kokoro/voices.bin',
                    dataDir: '$kokoro/espeak-ng-data',
                    lexicon: '$kokoro/lexicon-us-en.txt,$kokoro/lexicon-zh.txt',
                  ),
                )
                : sherpa.OfflineTtsModelConfig(
                  numThreads: 1,
                  supertonic: sherpa.OfflineTtsSupertonicModelConfig(
                    durationPredictor: '$dir/duration_predictor.int8.onnx',
                    textEncoder: '$dir/text_encoder.int8.onnx',
                    vectorEstimator: '$dir/vector_estimator.int8.onnx',
                    vocoder: '$dir/vocoder.int8.onnx',
                    ttsJson: '$dir/tts.json',
                    unicodeIndexer: '$dir/unicode_indexer.bin',
                    voiceStyle: '$dir/voice.bin',
                  ),
                ),
      ),
    );
    try {
      for (final j in matching) {
        final file = File('$root/${j["key"]}.wav');
        if (file.existsSync()) continue;
        final clip = engine.generateWithConfig(
          text: j['spoken'] ?? j['text'],
          config: sherpa.OfflineTtsGenerationConfig(
            speed: (j['speed'] as num).toDouble(),
            sid: j['voice'],
            numSteps: 8,
            extra: zh ? {} : {'lang': j['lang']},
          ),
        );
        final rate = clip.sampleRate;
        if (clip.samples.isEmpty) throw StateError('Empty take: ${j['text']}');
        final pad = (rate * .55).round(), tail = (rate * .18).round();
        final pcm = ByteData((clip.samples.length + pad + tail) * 2);
        for (int i = 0; i < clip.samples.length; i++) {
          pcm.setInt16(
            (i + pad) * 2,
            (clip.samples[i].clamp(-.98, .98) * 32767).round(),
            Endian.little,
          );
        }
        final tmp = File('${file.path}.$pid.part');
        final out = tmp.openSync(mode: FileMode.write);
        out.writeFromSync(waveHeader(pcm.lengthInBytes, sampleRate: rate));
        out.writeFromSync(pcm.buffer.asUint8List());
        out.closeSync();
        tmp.renameSync(file.path);
        stdout.writeln('${j["key"]} $rate ${clip.samples.length}');
      }
    } finally {
      engine.free();
    }
  }
}

Uint8List waveHeader(int bytes, {required int sampleRate}) {
  final b = ByteData(44);
  void tag(int pos, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(pos + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  b.setUint32(4, bytes + 36, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, sampleRate, Endian.little);
  b.setUint32(28, sampleRate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  b.setUint32(40, bytes, Endian.little);
  return b.buffer.asUint8List();
}
