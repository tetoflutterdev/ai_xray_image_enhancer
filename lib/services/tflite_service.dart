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
  Interpreter? _activeInterpreter;
  XrayCategory? _loadedCategory;
  String _activeBackend = 'Standby';

  String get activeBackend => _activeBackend;

  Future<void> initialize() async {
    await _loadModelForCategory(XrayCategory.boneFracture);
  }

  /// يحمّل الموديل المطلوب ويُحرر الموديل السابق من الـ RAM للحفاظ على سرعة التابلت
  Future<Interpreter?> _loadModelForCategory(XrayCategory category) async {
    if (_activeInterpreter != null && _loadedCategory == category) {
      return _activeInterpreter;
    }

    _activeInterpreter?.close();
    _activeInterpreter = null;
    _loadedCategory = null;

    final config = AppConstants.specialistConfigs[category];
    if (config == null) return null;

    // 1. محاولة GPU Delegate
    try {
      final gpuOptions = InterpreterOptions()..threads = 2;
      if (Platform.isAndroid) {
        gpuOptions.addDelegate(GpuDelegateV2());
        _activeInterpreter = await Interpreter.fromAsset(
          config.modelPath,
          options: gpuOptions,
        );
        _loadedCategory = category;
        _activeBackend = 'Android GPU Delegate';
        return _activeInterpreter;
      } else if (Platform.isIOS) {
        gpuOptions.addDelegate(GpuDelegate());
        _activeInterpreter = await Interpreter.fromAsset(
          config.modelPath,
          options: gpuOptions,
        );
        _loadedCategory = category;
        _activeBackend = 'iOS Metal GPU Delegate';
        return _activeInterpreter;
      }
    } catch (_) {}

    // 2. الرجوع الآمن إلى CPU
    try {
      final threads = math.min(4, Platform.numberOfProcessors);
      final cpuOptions = InterpreterOptions()..threads = threads;
      _activeInterpreter = await Interpreter.fromAsset(
        config.modelPath,
        options: cpuOptions,
      );
      _loadedCategory = category;
      _activeBackend = 'CPU ($threads threads)';
      return _activeInterpreter;
    } catch (_) {
      _activeBackend = 'بانتظار ملف الموديل';
      return null;
    }
  }

  Future<SpecialistDiagnosisOutput> diagnoseCase(XrayCase xrayCase) async {
    final sw = Stopwatch()..start();
    final config = AppConstants.specialistConfigs[xrayCase.category]!;
    final interpreter = await _loadModelForCategory(xrayCase.category);

    final rawBytes = await File(xrayCase.originalImagePath).readAsBytes();
    final enhancedBytes = await File(xrayCase.enhancedImagePath).readAsBytes();

    final findings = <CaseFinding>[];
    Uint8List resultImage = enhancedBytes;
    double maxConf = 0.0;

    if (interpreter != null) {
      if (config.taskType == ModelTaskType.yoloDetection) {
        final letterbox = await compute(
          ImagePreprocessor.prepareYoloInputBchw,
          TensorPrepareRequest(rawBytes, config.inputSize),
        );

        final outputShape = interpreter.getOutputTensor(0).shape;
        final dynamic outputBuffer = _create3DBuffer(outputShape);
        interpreter.run(letterbox.tensor, outputBuffer);

        final rawBoxes = _decodeYoloChannelsFirst(
          outputBuffer: outputBuffer,
          shape: outputShape,
          letterbox: letterbox,
          config: config,
          onMaxConfidence: (val) => maxConf = val,
        );

        final filtered = _applyNms(rawBoxes, config.iouThreshold);

        if (filtered.isNotEmpty) {
          resultImage = await compute(
            _drawDetectionsIsolate,
            _DrawOverlayRequest(enhancedBytes, filtered),
          );

          for (final box in filtered) {
            final arabicTitle =
                config.arabicDescriptions[box.label] ?? box.label;
            final region = _describeAnatomicalRegion(
              (box.left + box.right) / 2.0,
              (box.top + box.bottom) / 2.0,
            );
            findings.add(
              CaseFinding(
                title: arabicTitle,
                severity:
                    box.confidence >= 0.45 ? 'مرتفع الخطورة' : 'متوسط الخطورة',
                confidence: box.confidence,
                notes:
                    'تم رصد (${box.label}) في $region بنسبة ثقة ${(box.confidence * 100).toStringAsFixed(1)}%.',
              ),
            );
          }
        }
      } else {
        // موديل أشعة الصدر DenseNet121 -> [1, 3, 224, 224] -> [1, 18]
        final inputTensor = await compute(
          ImagePreprocessor.prepareClassifierInputBchw,
          TensorPrepareRequest(rawBytes, config.inputSize),
        );

        final outputShape = interpreter.getOutputTensor(0).shape;
        final numClasses = outputShape.last;
        final outputBuffer =
            List.generate(1, (_) => List<double>.filled(numClasses, 0.0));

        interpreter.run(inputTensor, outputBuffer);

        final probs = outputBuffer[0];
        final rankedIndices = List<int>.generate(probs.length, (i) => i)
          ..sort((a, b) => probs[b].compareTo(probs[a]));

        if (rankedIndices.isNotEmpty) {
          maxConf = probs[rankedIndices.first];
        }

        for (final idx in rankedIndices) {
          final score = probs[idx];
          if (score < config.confidenceThreshold) continue;
          if (idx >= config.labels.length) continue;

          final rawLabel = config.labels[idx];
          final arabicTitle = config.arabicDescriptions[rawLabel] ?? rawLabel;

          findings.add(
            CaseFinding(
              title: arabicTitle,
              severity: score >= 0.72
                  ? 'مؤشر قوي'
                  : (score >= 0.58 ? 'متوسط الاحتمالية' : 'مشتبه به'),
              confidence: score,
              notes:
                  'مؤشرات إشعاعية متوافقة مع ($rawLabel) بنسبة احتمال ${(score * 100).toStringAsFixed(1)}%.',
            ),
          );
        }
      }
    }

    sw.stop();

    if (findings.isEmpty) {
      final isMissing = interpreter == null;
      findings.add(
        CaseFinding(
          title: isMissing
              ? 'بانتظار وضع ملف الموديل المتخصص'
              : 'لم يتم رصد مؤشرات تتجاوز العتبة (${(config.confidenceThreshold * 100).toInt()}%)',
          severity: isMissing ? 'وضع الاستعداد' : 'سليم مبدئياً',
          confidence: maxConf > 0 ? maxConf : xrayCase.classificationConfidence,
          notes: isMissing
              ? 'يرجى إضافة (${config.modelPath}) لتفعيل الفحص الآلي لهذا القسم.'
              : 'أعلى مؤشر سجله (${config.displayName}) بلغ ${(maxConf * 100).toStringAsFixed(1)}%.',
        ),
      );
    }

    final report = _buildReport(
      xrayCase: xrayCase,
      config: config,
      findings: findings,
      inferenceMs: sw.elapsedMilliseconds,
      isModelLoaded: interpreter != null,
    );

    return SpecialistDiagnosisOutput(
      annotatedImageBytes: resultImage,
      findings: findings,
      detailedReport: report,
      modelUsed: '${config.displayName} ($_activeBackend)',
      inferenceMs: sw.elapsedMilliseconds,
    );
  }

  String _buildReport({
    required XrayCase xrayCase,
    required SpecialistModelConfig config,
    required List<CaseFinding> findings,
    required int inferenceMs,
    required bool isModelLoaded,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('1. بيانات المريض والتوجيه:');
    buffer.writeln(
        '• المريض: ${xrayCase.patientName} | العمر: ${xrayCase.patientAge} سنة.');
    buffer.writeln('• القسم: ${xrayCase.category.arabicTitle}.');
    buffer.writeln(
        '• الموديل: ${config.displayName} | المحرك: $_activeBackend (${inferenceMs}ms).');
    buffer.writeln('');
    buffer.writeln('2. الملاحظات الإشعاعية:');
    for (final f in findings) {
      final pct = (f.confidence * 100).toStringAsFixed(1);
      buffer.writeln('• ${f.title} [${f.severity} - $pct%]: ${f.notes}');
    }
    buffer.writeln('');
    buffer.writeln('3. التوصية الطبية:');
    if (!isModelLoaded) {
      buffer.writeln('• تنبيه: الملف (${config.modelPath}) غير مضاف بعد.');
    }
    buffer.writeln(xrayCase.category == XrayCategory.boneFracture
        ? '• يُوصى بمطابقة مواضع التحديد مع الفحص السريري وتقييم أخصائي العظام.'
        : '• يُوصى بمطابقة نتائج الصدر مع الأعراض التنفسية ونسبة الأكسجين والفحص السريري.');
    return buffer.toString().trim();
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

  dynamic _create3DBuffer(List<int> shape) {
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

  List<DetectionBox> _decodeYoloChannelsFirst({
    required dynamic outputBuffer,
    required List<int> shape,
    required LetterboxInput letterbox,
    required SpecialistModelConfig config,
    required void Function(double) onMaxConfidence,
  }) {
    final boxes = <DetectionBox>[];
    if (shape.length != 3) return boxes;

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

      if (bestScore > maxScoreSeen) maxScoreSeen = bestScore;

      if (bestScore >= config.confidenceThreshold) {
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

        final label = bestClass < config.labels.length
            ? config.labels[bestClass]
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

      final boxColor = switch (box.label) {
        'messed_up_angle' => img.ColorRgba8(255, 165, 0, 255),
        'line' => img.ColorRgba8(0, 212, 255, 255),
        'angle' => img.ColorRgba8(167, 139, 250, 255),
        _ => img.ColorRgba8(255, 90, 95, 255),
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
    _activeInterpreter?.close();
    _activeInterpreter = null;
  }
}
