import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../core/constants/app_constants.dart';
import '../models/xray_case.dart';
import '../utils/image_preprocessor.dart';

class ModalityClassificationResult {
  final XrayCategory suggestedCategory;
  final double confidence;
  final String engineNote;

  const ModalityClassificationResult({
    required this.suggestedCategory,
    required this.confidence,
    required this.engineNote,
  });
}

class ModalityClassifierService {
  Interpreter? _routerInterpreter;
  bool _triedLoadingModel = false;

  Future<void> _ensureRouterLoaded() async {
    if (_triedLoadingModel) return;
    _triedLoadingModel = true;

    try {
      final options = InterpreterOptions()
        ..threads = math.min(2, Platform.numberOfProcessors);
      _routerInterpreter = await Interpreter.fromAsset(
        AppConstants.routerModelPath,
        options: options,
      );
      if (kDebugMode) {
        debugPrint('Stage-1 Modality Router TFLite loaded successfully.');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Modality Router using heuristic fallback ($e)');
      }
    }
  }

  Future<ModalityClassificationResult> classifyXrayModality(
    Uint8List imageBytes,
  ) async {
    await _ensureRouterLoaded();

    // 1. إذا كان موديل التوجيه TFLite متوفراً في assets/models/
    if (_routerInterpreter != null) {
      try {
        final input = await compute(
          ImagePreprocessor.prepareClassifierInputBchw,
          TensorPrepareRequest(imageBytes, AppConstants.routerInputSize),
        );

        final outputShape = _routerInterpreter!.getOutputTensor(0).shape;
        final numClasses = outputShape.last;
        final output =
            List.generate(1, (_) => List<double>.filled(numClasses, 0.0));

        _routerInterpreter!.run(input, output);

        final scores = output[0];
        int bestIdx = 0;
        double bestScore = -1e9;
        for (int i = 0; i < scores.length; i++) {
          if (scores[i] > bestScore) {
            bestScore = scores[i];
            bestIdx = i;
          }
        }

        // تحويل Logits إلى Softmax إذا لم تكن مطبعة
        double prob = bestScore;
        if (bestScore < 0.0 || bestScore > 1.0) {
          final exps = scores.map((s) => math.exp(s - bestScore)).toList();
          final sumExp = exps.reduce((a, b) => a + b);
          prob = exps[bestIdx] / sumExp;
        }

        final category = bestIdx < XrayCategory.values.length
            ? XrayCategory.values[bestIdx]
            : XrayCategory.boneFracture;

        return ModalityClassificationResult(
          suggestedCategory: category,
          confidence: prob.clamp(0.0, 1.0),
          engineNote: 'تصنيف آلي عبر Modality-Router TFLite',
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Router inference error, falling back: $e');
        }
      }
    }

    // 2. التحليل الهندسي السريع كبديل آمن لحين إضافة xray_modality_router.tflite
    return compute(_analyzeImageStructureIsolate, imageBytes);
  }

  static ModalityClassificationResult _analyzeImageStructureIsolate(
    Uint8List bytes,
  ) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.boneFracture,
        confidence: 0.75,
        engineNote: 'تصنيف مبدئي (يرجى التأكيد من القائمة)',
      );
    }

    final aspectRatio = decoded.width / decoded.height;
    double sumLum = 0;
    int darkPixels = 0;
    int sampleCount = 0;

    final stepX = (decoded.width / 64).ceil().clamp(1, 32);
    final stepY = (decoded.height / 64).ceil().clamp(1, 32);

    for (int y = 0; y < decoded.height; y += stepY) {
      for (int x = 0; x < decoded.width; x += stepX) {
        final px = decoded.getPixel(x, y);
        final lum = 0.299 * px.r + 0.587 * px.g + 0.114 * px.b;
        sumLum += lum;
        if (lum < 35) darkPixels++;
        sampleCount++;
      }
    }

    final avgLum = sampleCount > 0 ? sumLum / sampleCount : 128.0;
    final darkRatio = sampleCount > 0 ? darkPixels / sampleCount : 0.5;

    if (aspectRatio >= 1.45) {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.dental,
        confidence: 0.84,
        engineNote: 'تصنيف مبدئي (أبعاد بانورامية) — قابل للتعديل من القائمة',
      );
    } else if (aspectRatio >= 0.90 && avgLum > 92 && darkRatio < 0.36) {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.chest,
        confidence: 0.87,
        engineNote: 'تصنيف مبدئي (حقل رئوي عريض) — قابل للتعديل من القائمة',
      );
    } else {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.boneFracture,
        confidence: 0.89,
        engineNote: 'تصنيف مبدئي (هيكل عظمي / أطراف) — قابل للتعديل من القائمة',
      );
    }
  }

  void dispose() {
    _routerInterpreter?.close();
    _routerInterpreter = null;
  }
}
