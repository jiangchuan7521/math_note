import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// OCR 识别结果。
class OcrOutcome {
  const OcrOutcome({
    required this.text,
    required this.engine,
    required this.elapsedMs,
    this.blockCount = 0,
  });

  final String text;
  final String engine;
  final int elapsedMs;
  final int blockCount;

  bool get isEmpty => text.trim().isEmpty;
}

/// OCR 能力抽象：端上 ML Kit 为默认实现，后续可换云端高精度接口。
abstract class OcrService {
  Future<OcrOutcome> recognize(String imagePath);
  Future<void> dispose();
}

/// Google ML Kit 端上文字识别（支持中文 + 公式中的拉丁字符与数字）。
///
/// 完全离线，不产生流量费用；识别结果会原样留档，便于用户对照图片校对。
class MlKitOcrService implements OcrService {
  TextRecognizer? _recognizer;

  TextRecognizer get _engine =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.chinese);

  @override
  Future<OcrOutcome> recognize(String imagePath) async {
    final stopwatch = Stopwatch()..start();
    final input = InputImage.fromFilePath(imagePath);
    final result = await _engine.processImage(input);
    stopwatch.stop();
    return OcrOutcome(
      text: result.text.trim(),
      engine: 'ML Kit 中文识别（端上）',
      elapsedMs: stopwatch.elapsedMilliseconds,
      blockCount: result.blocks.length,
    );
  }

  @override
  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
