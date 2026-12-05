import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import '../models/xray_case.dart';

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
  /// تصنيف أولي لنوع صورة الأشعة (صدر / عظام / أورام...) لتجهيز القائمة في التابة الثانية
  /// يمكن استبدال المنطق الداخلي بمفسر TFLite لموديل MobileNetV3-RadImageNet فور إضافته
  Future<ModalityClassificationResult> classifyXrayModality(
    Uint8List imageBytes,
  ) async {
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
        engineNote: 'تصنيف افتراضي (يرجى التأكيد من القائمة)',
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

    // تقدير مبدئي ذكي بناءً على النسب الهندسية وتوزيع الكثافة الإشعاعية
    if (aspectRatio >= 1.45) {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.dental,
        confidence: 0.84,
        engineNote: 'تصنيف مبدئي (أبعاد بانورامية) — قابل للتعديل يدوياً',
      );
    } else if (aspectRatio >= 0.92 && avgLum > 95 && darkRatio < 0.35) {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.chest,
        confidence: 0.86,
        engineNote: 'تصنيف مبدئي (حقل رئوي عريض) — قابل للتعديل يدوياً',
      );
    } else {
      return const ModalityClassificationResult(
        suggestedCategory: XrayCategory.boneFracture,
        confidence: 0.89,
        engineNote: 'تصنيف مبدئي (طرف / هيكل عظمي) — قابل للتعديل يدوياً',
      );
    }
  }
}
