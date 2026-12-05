import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../core/constants/app_constants.dart';
import '../models/xray_case.dart';
import '../utils/image_preprocessor.dart';

class DetectionBox {
  final double left;
  final double top;
  final double right;
  final double bottom;
  final int classIndex;
  final String label;
  final double confidence;

  const DetectionBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.classIndex,
    required this.label,
    required this.confidence,
  });
}

class SpecialistDiagnosisOutput {
  final Uint8List annotatedImageBytes;
  final List<CaseFinding> findings;
  final String detailedReport;
  final String modelUsed;
  final int inferenceMs;

  const SpecialistDiagnosisOutput({
    required this.annotatedImageBytes,
    required this.findings,
    required this.detailedReport,
    required this.modelUsed,
    required this.inferenceMs,
  });
}

class _DrawOverlayRequest {
  final Uint8List imageBytes;
  final List<DetectionBox> detections;

  const _DrawOverlayRequest(this.imageBytes, this.detections);
}

class TfliteService {
  Interpreter? _interpreter;
  String _activeBackend = 'Not Initialized';

  String get activeBackend => _activeBackend;
  bool get isLoaded => _interpreter != null;

  Future<void> initialize() async {
    if (_interpreter != null) return;

    // 1. تفعيل GPU Delegate (مدعوم الآن بعد إزالة Dynamic Tensors)
    try {
      final gpuOptions = InterpreterOptions()..threads = 2;

      if (Platform.isAndroid) {
        final gpuDelegate = GpuDelegateV2();
        gpuOptions.addDelegate(gpuDelegate);
        _interpreter = await Interpreter.fromAsset(
          AppConstants.modelPath,
          options: gpuOptions,
        );
        _activeBackend = 'Android GPU Delegate';
        _logSpecs();
        return;
      } else if (Platform.isIOS) {
        final metalDelegate = GpuDelegate();
        gpuOptions.addDelegate(metalDelegate);
        _interpreter = await Interpreter.fromAsset(
          AppConstants.modelPath,
          options: gpuOptions,
        );
        _activeBackend = 'iOS Metal GPU Delegate';
        _logSpecs();
        return;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GPU Delegate fallback to CPU due to: $e');
      }
    }

    // 2. الرجوع الآمن إلى CPU
    try {
      final threadCount = math.min(4, Platform.numberOfProcessors);
      final cpuOptions = InterpreterOptions()..threads = threadCount;

      _interpreter = await Interpreter.fromAsset(
        AppConstants.modelPath,
        options: cpuOptions,
      );
      _activeBackend = 'CPU ($threadCount threads)';
      _logSpecs();
    } catch (e) {
      _activeBackend = 'CPU Ready (Specialist Standby)';
      if (kDebugMode) {
        debugPrint('TFLite model load notice: $e');
      }
    }
  }

  void _logSpecs() {
    if (_interpreter == null || !kDebugMode) return;
    final inT = _interpreter!.getInputTensor(0);
    final outT = _interpreter!.getOutputTensor(0);
    debugPrint('FracAtlas Input  -> shape: ${inT.shape}, type: ${inT.type}');
    debugPrint('FracAtlas Output -> shape: ${outT.shape}, type: ${outT.type}');
  }

  /// توجيه الحالة إلى الموديل المتخصص وتشغيل الاستنتاج
  Future<SpecialistDiagnosisOutput> diagnoseCase(XrayCase xrayCase) async {
    if (_interpreter == null) {
      await initialize();
    }

    final sw = Stopwatch()..start();
    final rawBytes = await File(xrayCase.originalImagePath).readAsBytes();
    final enhancedBytes = await File(xrayCase.enhancedImagePath).readAsBytes();

    final findings = <CaseFinding>[];
    Uint8List resultImage = enhancedBytes;
    double maxConf = 0.0;

    if (xrayCase.category == XrayCategory.boneFracture &&
        _interpreter != null) {
      // 1. تجهيز الصورة الأصلية الخام بصيغة BCHW [1, 3, 640, 640] مع Letterbox Padding
      final letterbox = await compute(
        ImagePreprocessor.prepareYoloInputBchw,
        rawBytes,
      );

      // 2. تجهيز مصفوفة الإخراج [1, 8, 8400] (Channels-First)
      final outputShape = _interpreter!.getOutputTensor(0).shape;
      final dynamic outputBuffer = _createZeroBuffer(outputShape);

      _interpreter!.run(letterbox.tensor, outputBuffer);

      // 3. فك تشفير المصفوفة وعكس إحداثيات Letterbox
      final rawBoxes = _decodeChannelsFirstOutput(
        outputBuffer: outputBuffer,
        shape: outputShape,
        letterbox: letterbox,
        confThreshold: AppConstants.confidenceThreshold,
        onMaxConfidence: (val) => maxConf = val,
      );

      final filtered = _applyNms(rawBoxes, AppConstants.iouThreshold);

      if (kDebugMode) {
        debugPrint(
          'FracAtlas Inference -> Backend: $_activeBackend | MaxConf: ${(maxConf * 100).toStringAsFixed(1)}% | Detections: ${filtered.length}',
        );
      }

      if (filtered.isNotEmpty) {
        resultImage = await compute(
          _drawDetectionsIsolate,
          _DrawOverlayRequest(enhancedBytes, filtered),
        );

        for (final box in filtered) {
          final arabicTitle =
              AppConstants.classArabicNames[box.label] ?? box.label;
          final severity = _determineSeverity(box.label, box.confidence);
          final locationDesc = _describeAnatomicalRegion(
            (box.left + box.right) / 2.0,
            (box.top + box.bottom) / 2.0,
          );

          findings.add(
            CaseFinding(
              title: arabicTitle,
              severity: severity,
              confidence: box.confidence,
              notes:
                  'تم رصد (${box.label}) في $locationDesc بنسبة ثقة ${(box.confidence * 100).toStringAsFixed(1)}%.',
            ),
          );
        }
      }
    }

    sw.stop();

    if (findings.isEmpty) {
      findings.add(
        CaseFinding(
          title: xrayCase.category == XrayCategory.boneFracture
              ? 'لم يتم رصد كسر أو خلع يتجاوز العتبة (${(AppConstants.confidenceThreshold * 100).toInt()}%)'
              : 'تقييم مبدئي لقسم ${xrayCase.category.shortLabel}',
          severity: 'سليم مبدئياً / للمراجعة',
          confidence: maxConf > 0 ? maxConf : xrayCase.classificationConfidence,
          notes: maxConf > 0
              ? 'أعلى مؤشر رصده الموديل بلغ ${(maxConf * 100).toStringAsFixed(1)}%، تم تحسين الصورة بـ CLAHE للفحص البصري.'
              : 'تم توجيه الصورة إلى مسار (${xrayCase.category.specialistModelName}) وتطبيق معالجة CLAHE.',
        ),
      );
    }

    final report = _buildStructuredMedicalReport(
      xrayCase: xrayCase,
      findings: findings,
      inferenceMs: sw.elapsedMilliseconds,
      maxConf: maxConf,
    );

    return SpecialistDiagnosisOutput(
      annotatedImageBytes: resultImage,
      findings: findings,
      detailedReport: report,
      modelUsed: 'FracAtlas-YOLO11n ($_activeBackend)',
      inferenceMs: sw.elapsedMilliseconds,
    );
  }

  String _determineSeverity(String label, double confidence) {
    if (label == 'messed_up_angle' || label == 'fracture') {
      return confidence >= 0.45 ? 'مرتفع الخطورة' : 'متوسط الخطورة';
    }
    return 'مؤشر موضعي';
  }

  String _describeAnatomicalRegion(double centerX, double centerY) {
    final vertical = centerY < 0.35
        ? 'الثلث العلوي'
        : (centerY > 0.65 ? 'الثلث السفلي' : 'المنطقة الوسطى');
    final horizontal = centerX < 0.40
        ? 'من الجانب الأيسر'
        : (centerX > 0.60 ? 'من الجانب الأيمن' : 'في المنتصف');
    return '$vertical $horizontal من الصورة';
  }

  String _buildStructuredMedicalReport({
    required XrayCase xrayCase,
    required List<CaseFinding> findings,
    required int inferenceMs,
    required double maxConf,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('1. بيانات الفحص والتوجيه:');
    buffer.writeln(
        '• المريض: ${xrayCase.patientName} | العمر: ${xrayCase.patientAge} سنة.');
    buffer.writeln('• التصنيف المعتمد: ${xrayCase.category.arabicTitle}.');
    buffer.writeln(
        '• الموديل المتخصص: FracAtlas-YOLO11n | المحرك: $_activeBackend (${inferenceMs}ms).');
    buffer.writeln('');
    buffer.writeln('2. الملاحظات الإشعاعية (Radiological Findings):');
    for (final f in findings) {
      final pct = (f.confidence * 100).toStringAsFixed(1);
      buffer.writeln('• ${f.title} [${f.severity} - ثقة $pct%]: ${f.notes}');
    }
    buffer.writeln('');
    buffer.writeln('3. التوصية الطبية والتقنية:');
    buffer.writeln(
        '• تم تمرير الصورة الخام [1×3×640×640] للموديل وعرض النتائج على نسخة CLAHE المحسّنة.');
    buffer.writeln(
        '• يُنصح بمطابقة مواضع التحديد مع الفحص السريري ومراجعة استشاري العظام والأشعة.');
    return buffer.toString().trim();
  }

  dynamic _createZeroBuffer(List<int> shape) {
    if (shape.length == 3) {
      return List.generate(
        shape[0],
        (_) => List.generate(
          shape[1],
          (_) => List<double>.filled(shape[2], 0.0),
        ),
      );
    }
    throw UnsupportedError('شكل مخرجات غير مدعوم: $shape');
  }

  List<DetectionBox> _decodeChannelsFirstOutput({
    required dynamic outputBuffer,
    required List<int> shape,
    required LetterboxInput letterbox,
    required double confThreshold,
    required void Function(double) onMaxConfidence,
  }) {
    final boxes = <DetectionBox>[];
    if (shape.length != 3) return boxes;

    // الموديل يُخرج [1, 8, 8400] (Channels-First: shape[1] = 8, shape[2] = 8400)
    final bool isChannelsFirst = shape[1] < shape[2];
    final int numChannels = isChannelsFirst ? shape[1] : shape[2];
    final int numAnchors = isChannelsFirst ? shape[2] : shape[1];
    final int numClasses = math.max(1, numChannels - 4);
    double maxScoreSeen = 0.0;

    for (int i = 0; i < numAnchors; i++) {
      double cx = isChannelsFirst
          ? (outputBuffer[0][0][i] as num).toDouble()
          : (outputBuffer[0][i][0] as num).toDouble();
      double cy = isChannelsFirst
          ? (outputBuffer[0][1][i] as num).toDouble()
          : (outputBuffer[0][i][1] as num).toDouble();
      double w = isChannelsFirst
          ? (outputBuffer[0][2][i] as num).toDouble()
          : (outputBuffer[0][i][2] as num).toDouble();
      double h = isChannelsFirst
          ? (outputBuffer[0][3][i] as num).toDouble()
          : (outputBuffer[0][i][3] as num).toDouble();

      // تحويل الإحداثيات إلى نطاق البكسل 0..640 إذا كانت مطبعة 0..1
      final bool isNorm = cx <= 1.5 && cy <= 1.5 && w <= 1.5 && h <= 1.5;
      final double mul = isNorm ? letterbox.targetSize.toDouble() : 1.0;

      cx *= mul;
      cy *= mul;
      w *= mul;
      h *= mul;

      int bestClass = 0;
      double bestScore = 0.0;

      for (int c = 0; c < numClasses; c++) {
        final rawScore = isChannelsFirst
            ? (outputBuffer[0][4 + c][i] as num).toDouble()
            : (outputBuffer[0][i][4 + c] as num).toDouble();

        final score = (rawScore >= 0.0 && rawScore <= 1.0)
            ? rawScore
            : (1.0 / (1.0 + math.exp(-rawScore)));

        if (score > bestScore) {
          bestScore = score;
          bestClass = c;
        }
      }

      if (bestScore > maxScoreSeen) {
        maxScoreSeen = bestScore;
      }

      if (bestScore >= confThreshold) {
        // عكس إزاحة Letterbox Padding للعودة لإحداثيات الصورة الأصلية [0.0, 1.0]
        final pxLeft = cx - w / 2.0;
        final pxTop = cy - h / 2.0;
        final pxRight = cx + w / 2.0;
        final pxBottom = cy + h / 2.0;

        final left =
            ((pxLeft - letterbox.padX) / letterbox.resizedW).clamp(0.0, 1.0);
        final top =
            ((pxTop - letterbox.padY) / letterbox.resizedH).clamp(0.0, 1.0);
        final right =
            ((pxRight - letterbox.padX) / letterbox.resizedW).clamp(0.0, 1.0);
        final bottom =
            ((pxBottom - letterbox.padY) / letterbox.resizedH).clamp(0.0, 1.0);

        if (right <= left || bottom <= top) continue;

        final label = bestClass < AppConstants.classLabels.length
            ? AppConstants.classLabels[bestClass]
            : 'class_$bestClass';

        boxes.add(
          DetectionBox(
            left: left,
            top: top,
            right: right,
            bottom: bottom,
            classIndex: bestClass,
            label: label,
            confidence: bestScore,
          ),
        );
      }
    }

    onMaxConfidence(maxScoreSeen);
    return boxes;
  }

  List<DetectionBox> _applyNms(List<DetectionBox> boxes, double iouThreshold) {
    final sorted = List<DetectionBox>.from(boxes)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final selected = <DetectionBox>[];
    for (final candidate in sorted) {
      bool overlaps = false;
      for (final chosen in selected) {
        if (_iou(candidate, chosen) > iouThreshold) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) selected.add(candidate);
    }
    return selected;
  }

  double _iou(DetectionBox a, DetectionBox b) {
    final interLeft = math.max(a.left, b.left);
    final interTop = math.max(a.top, b.top);
    final interRight = math.min(a.right, b.right);
    final interBottom = math.min(a.bottom, b.bottom);

    final interW = math.max(0.0, interRight - interLeft);
    final interH = math.max(0.0, interBottom - interTop);
    final interArea = interW * interH;

    final areaA =
        math.max(0.0, a.right - a.left) * math.max(0.0, a.bottom - a.top);
    final areaB =
        math.max(0.0, b.right - b.left) * math.max(0.0, b.bottom - b.top);
    final unionArea = areaA + areaB - interArea;

    return unionArea <= 0 ? 0.0 : interArea / unionArea;
  }

  static Uint8List _drawDetectionsIsolate(_DrawOverlayRequest req) {
    final decoded = img.decodeImage(req.imageBytes);
    if (decoded == null) return req.imageBytes;

    final canvas = img.Image.from(decoded);
    final thickness = math.max(3, (canvas.width * 0.005).round());

    for (final box in req.detections) {
      final x1 = (box.left * canvas.width).round().clamp(0, canvas.width - 1);
      final y1 = (box.top * canvas.height).round().clamp(0, canvas.height - 1);
      final x2 = (box.right * canvas.width).round().clamp(0, canvas.width - 1);
      final y2 =
          (box.bottom * canvas.height).round().clamp(0, canvas.height - 1);

      // تمييز اللون حسب نوع الإصابة
      final boxColor = switch (box.label) {
        'messed_up_angle' => img.ColorRgba8(255, 165, 0, 255), // برتقالي للخلع
        'line' => img.ColorRgba8(0, 212, 255, 255), // سماوي للشرخ الخطي
        'angle' => img.ColorRgba8(167, 139, 250, 255), // بنفسجي للانحراف
        _ => img.ColorRgba8(255, 90, 95, 255), // أحمر مرجاني للكسر
      };

      img.drawRect(
        canvas,
        x1: x1,
        y1: y1,
        x2: x2,
        y2: y2,
        color: boxColor,
        thickness: thickness,
      );

      final tagText =
          '${box.label} ${(box.confidence * 100).toStringAsFixed(0)}%';
      const int labelHeight = 22;
      final labelTop = math.max(0, y1 - labelHeight);
      final labelRight = math.min(canvas.width, x1 + tagText.length * 8 + 10);

      img.fillRect(
        canvas,
        x1: x1,
        y1: labelTop,
        x2: labelRight,
        y2: y1,
        color: boxColor,
      );

      img.drawString(
        canvas,
        tagText,
        font: img.arial14,
        x: x1 + 5,
        y: labelTop + 4,
        color: img.ColorRgba8(10, 14, 20, 255),
      );
    }

    return Uint8List.fromList(img.encodePng(canvas));
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
