# 🚀 Blueprint: ai_xray_image_enhancer

## 🌳 Directory Tree
```text
=== Directory Tree ===

📁 ai_xray_image_enhancer
├── lib
│   ├── core
│   │   ├── constants
│   │   │   └── app_constants.dart
│   │   └── theme
│   │       └── app_theme.dart
│   ├── screens
│   │   ├── compare_screen.dart
│   │   └── home_screen.dart
│   ├── services
│   │   └── tflite_service.dart
│   ├── utils
│   │   └── image_preprocessor.dart
│   ├── widgets
│   │   └── before_after_slider.dart
│   └── main.dart
├── pubspec.lock
└── pubspec.yaml
```

## 💻 Source Code

### 📄 lib/core/constants/app_constants.dart
```dart
class AppConstants {
  AppConstants._();

  static const String appName = 'X-Ray Fracture Studio';

  // مسار نموذج YOLO11
  static const String modelPath =
      'assets/models/yolo11_fracture_detector.tflite';

  // إعدادات إدخال YOLO11 القياسية (يمكن تعديلها حسب تصدير النموذج)
  static const int inputSize = 640;
  static const int inputChannels = 3;
  static const double confidenceThreshold = 0.35;
  static const double iouThreshold = 0.45;

  // أسماء الفئات (عدّلها لتطابق classes في تدريب YOLO11)
  static const List<String> classLabels = [
    'Fracture',
    'Hairline Fracture',
    'Comminuted Fracture',
    'Dislocation',
  ];

  // إعدادات خوارزمية CLAHE
  static const int claheTileGridSize = 8; // شبكة 8x8 لتحسين التباين الموضعي
  static const double claheClipLimit = 2.5; // حد قص التباين لمنع تضخيم الضوضاء
}

```

### 📄 lib/core/theme/app_theme.dart
```dart
import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color _bgDark = Color(0xFF0A0E14);
  static const Color _surfaceDark = Color(0xFF121822);
  static const Color _cardDark = Color(0xFF18202C);
  static const Color _primaryCyan = Color(0xFF00D4FF);
  static const Color _accentTeal = Color(0xFF10B981);
  static const Color _alertCoral = Color(0xFFFF5A5F);
  static const Color _borderSubtle = Color(0xFF263244);

  static ThemeData get darkTheme {
    final colorScheme = const ColorScheme.dark(
      primary: _primaryCyan,
      onPrimary: Color(0xFF041016),
      secondary: _accentTeal,
      onSecondary: Color(0xFF04140E),
      error: _alertCoral,
      surface: _surfaceDark,
      onSurface: Color(0xFFEAF0F6),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: _bgDark,
      cardTheme: CardThemeData(
        color: _cardDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _borderSubtle),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _bgDark,
        foregroundColor: Color(0xFFEAF0F6),
        elevation: 0,
        centerTitle: true,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryCyan,
          foregroundColor: const Color(0xFF041016),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFEAF0F6),
          side: const BorderSide(color: _borderSubtle),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
```

### 📄 lib/screens/compare_screen.dart
```dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import '../services/tflite_service.dart';
import '../widgets/before_after_slider.dart';

class CompareScreen extends StatefulWidget {
  final Uint8List originalBytes;
  final Uint8List claheBytes;
  final TfliteService tfliteService;

  const CompareScreen({
    super.key,
    required this.originalBytes,
    required this.claheBytes,
    required this.tfliteService,
  });

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  bool _isDetecting = false;
  FractureInferenceResult? _detectionResult;
  int _selectedViewIndex = 0; // 0: مقارنة CLAHE، 1: نتيجة YOLO11 النهائية

  Future<void> _runYoloDetection() async {
    setState(() => _isDetecting = true);
    try {
      final result =
          await widget.tfliteService.detectFractures(widget.claheBytes);
      if (!mounted) return;
      setState(() {
        _detectionResult = result;
        _selectedViewIndex = 1;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ أثناء تشغيل نموذج YOLO11: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isDetecting = false);
      }
    }
  }

  Future<void> _saveCurrentImage() async {
    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        await Gal.requestAccess();
      }
      final bytesToSave = _selectedViewIndex == 1 && _detectionResult != null
          ? _detectionResult!.annotatedImageBytes
          : widget.claheBytes;

      await Gal.putImageBytes(bytesToSave);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ الصورة في المعرض بنجاح.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ الصورة: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDetection = _detectionResult != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مقارنة CLAHE والكشف'),
        actions: [
          IconButton(
            onPressed: _saveCurrentImage,
            icon: const Icon(Icons.save_alt),
            tooltip: 'حفظ الصورة',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // مبدّل العرض بين المقارنة والصورة النهائية من YOLO11
            SegmentedButton<int>(
              segments: [
                const ButtonSegment<int>(
                  value: 0,
                  label: Text('أصلية vs CLAHE'),
                  icon: Icon(Icons.compare),
                ),
                ButtonSegment<int>(
                  value: 1,
                  enabled: hasDetection,
                  label: const Text('نتيجة YOLO11'),
                  icon: const Icon(Icons.biotech),
                ),
              ],
              selected: {_selectedViewIndex},
              onSelectionChanged: (selection) {
                setState(() => _selectedViewIndex = selection.first);
              },
            ),
            const SizedBox(height: 14),

            // منطقة العرض الرئيسية
            Expanded(
              child: _selectedViewIndex == 0
                  ? BeforeAfterSlider(
                      beforeBytes: widget.originalBytes,
                      afterBytes: widget.claheBytes,
                      beforeLabel: 'الأصلية',
                      afterLabel: 'CLAHE',
                    )
                  : Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          _detectionResult!.annotatedImageBytes,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
            ),

            const SizedBox(height: 14),

            // تفاصيل الكشف إذا تم تشغيل YOLO11
            if (hasDetection) ...[
              _DetectionSummaryCard(result: _detectionResult!),
              const SizedBox(height: 12),
            ],

            // زر إرسال الصورة المحسّنة بـ CLAHE إلى نموذج YOLO11
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isDetecting ? null : _runYoloDetection,
                icon: _isDetecting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  _isDetecting
                      ? 'جاري تحليل الصورة عبر YOLO11...'
                      : hasDetection
                          ? 'إعادة تشغيل الكشف على صورة CLAHE'
                          : 'إرسال صورة CLAHE إلى نموذج YOLO11',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetectionSummaryCard extends StatelessWidget {
  final FractureInferenceResult result;

  const _DetectionSummaryCard({required this.result});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'النتائج المكتشفة: ${result.detections.length}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${result.executionBackend} • ${result.inferenceMs} ms',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            if (result.detections.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: result.detections
                    .map(
                      (d) => Chip(
                        label: Text(
                          '${d.label} (${(d.confidence * 100).toStringAsFixed(1)}%)',
                        ),
                      ),
                    )
                    .toList(),
              ),
            ] else ...[
              const SizedBox(height: 6),
              const Text(
                'لم يتم رصد إصابة تتجاوز عتبة الثقة المحددة.',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

```

### 📄 lib/screens/home_screen.dart
```dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/tflite_service.dart';
import '../utils/image_preprocessor.dart';
import 'compare_screen.dart';

class HomeScreen extends StatefulWidget {
  final TfliteService tfliteService;

  const HomeScreen({super.key, required this.tfliteService});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _selectedImageBytes;
  bool _isEnhancing = false;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 100);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _selectedImageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر اختيار الصورة: $e')),
      );
    }
  }

  Future<void> _enhanceWithClaheAndOpenCompare() async {
    final bytes = _selectedImageBytes;
    if (bytes == null) return;

    setState(() => _isEnhancing = true);
    try {
      final claheBytes = ImagePreprocessor.applyClahe(bytes);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CompareScreen(
            originalBytes: bytes,
            claheBytes: claheBytes,
            tfliteService: widget.tfliteService,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تطبيق CLAHE: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isEnhancing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('فحص وتحسين صور الأشعة'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // بطاقة حالة النموذج والـ Delegate
            Card(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.memory,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'محرك التنفيذ: ${widget.tfliteService.activeBackend}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // معاينة الصورة المختارة
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF263244)),
                ),
                child: _selectedImageBytes == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.image_outlined,
                              size: 54, color: Colors.white54),
                          SizedBox(height: 10),
                          Text(
                            'اختر صورة أشعة لبدء تحسين CLAHE',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          _selectedImageBytes!,
                          fit: BoxFit.contain,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),

            // أزرار اختيار الصورة من المعرض أو الكاميرا
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('المعرض'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('الكاميرا'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // زر تحسين وضوح الأشعة عبر CLAHE
            ElevatedButton.icon(
              onPressed: (_selectedImageBytes == null || _isEnhancing)
                  ? null
                  : _enhanceWithClaheAndOpenCompare,
              icon: _isEnhancing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.tune),
              label: Text(
                _isEnhancing
                    ? 'جاري تطبيق CLAHE...'
                    : 'تحسين وضوح الأشعة (CLAHE)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

```

### 📄 lib/services/tflite_service.dart
```dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../core/constants/app_constants.dart';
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

class FractureInferenceResult {
  final Uint8List annotatedImageBytes;
  final List<DetectionBox> detections;
  final String executionBackend;
  final int inferenceMs;

  const FractureInferenceResult({
    required this.annotatedImageBytes,
    required this.detections,
    required this.executionBackend,
    required this.inferenceMs,
  });
}

class TfliteService {
  Interpreter? _interpreter;
  String _activeBackend = 'Not Initialized';

  String get activeBackend => _activeBackend;
  bool get isLoaded => _interpreter != null;

  /// تهيئة النموذج مع تجربة GPU Delegate أولاً ثم الرجوع تلقائياً إلى CPU عند أي تعارض
  Future<void> initialize() async {
    if (_interpreter != null) return;

    // 1. محاولة تفعيل GPU Delegate حسب المنصة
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
        if (kDebugMode) {
          debugPrint('TFLite initialized with Android GPU Delegate');
        }
        return;
      } else if (Platform.isIOS) {
        final metalDelegate = GpuDelegate();
        gpuOptions.addDelegate(metalDelegate);
        _interpreter = await Interpreter.fromAsset(
          AppConstants.modelPath,
          options: gpuOptions,
        );
        _activeBackend = 'iOS Metal GPU Delegate';
        return;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GPU Delegate fallback to CPU due to: $e');
      }
    }

    // 2. الرجوع الآمن إلى CPU
    final threadCount = math.min(4, Platform.numberOfProcessors);
    final cpuOptions = InterpreterOptions()..threads = threadCount;

    _interpreter = await Interpreter.fromAsset(
      AppConstants.modelPath,
      options: cpuOptions,
    );
    _activeBackend = 'CPU ($threadCount threads)';
  }

  Future<FractureInferenceResult> detectFractures(
      Uint8List sourceImageBytes) async {
    if (_interpreter == null) {
      await initialize();
    }

    final sw = Stopwatch()..start();
    final inputTensor = ImagePreprocessor.prepareYoloInput(
      sourceImageBytes,
      targetSize: AppConstants.inputSize,
    );

    final outputTensor = _interpreter!.getOutputTensor(0);
    final outputShape =
        outputTensor.shape; // مثال: [1, 8, 8400] أو [1, 8400, 8]

    final dynamic outputBuffer = _createZeroBuffer(outputShape);
    _interpreter!.run(inputTensor, outputBuffer);

    sw.stop();

    final rawBoxes = _decodeYolo11Output(
      outputBuffer: outputBuffer,
      shape: outputShape,
      confThreshold: AppConstants.confidenceThreshold,
    );

    final filteredBoxes = _applyNms(rawBoxes, AppConstants.iouThreshold);
    final annotatedBytes = _drawDetectionsOnImage(
      sourceImageBytes: sourceImageBytes,
      detections: filteredBoxes,
    );

    return FractureInferenceResult(
      annotatedImageBytes: annotatedBytes,
      detections: filteredBoxes,
      executionBackend: _activeBackend,
      inferenceMs: sw.elapsedMilliseconds,
    );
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
    } else if (shape.length == 2) {
      return List.generate(
        shape[0],
        (_) => List<double>.filled(shape[1], 0.0),
      );
    }
    throw UnsupportedError('شكل مخرجات غير مدعوم حالياً: $shape');
  }

  List<DetectionBox> _decodeYolo11Output({
    required dynamic outputBuffer,
    required List<int> shape,
    required double confThreshold,
  }) {
    final boxes = <DetectionBox>[];
    if (shape.length != 3) return boxes;

    final d1 = shape[1];
    final d2 = shape[2];
    final numClasses = AppConstants.classLabels.length;

    // الحالة القياسية لتصدير YOLO11 غير المدمج معه NMS: [1, 4 + numClasses, numPredictions]
    final isChannelFirst = d1 == (4 + numClasses) || d1 < d2;
    final numPredictions = isChannelFirst ? d2 : d1;
    final numChannels = isChannelFirst ? d1 : d2;
    final actualClasses = math.max(1, numChannels - 4);

    for (int i = 0; i < numPredictions; i++) {
      double cx, cy, w, h;
      if (isChannelFirst) {
        cx = (outputBuffer[0][0][i] as num).toDouble();
        cy = (outputBuffer[0][1][i] as num).toDouble();
        w = (outputBuffer[0][2][i] as num).toDouble();
        h = (outputBuffer[0][3][i] as num).toDouble();
      } else {
        cx = (outputBuffer[0][i][0] as num).toDouble();
        cy = (outputBuffer[0][i][1] as num).toDouble();
        w = (outputBuffer[0][i][2] as num).toDouble();
        h = (outputBuffer[0][i][3] as num).toDouble();
      }

      // بعض تصديرات YOLO تُخرج إحداثيات معيارية 0..1 وأخرى بالبكسل 0..inputSize
      final scaleFactor = (cx <= 1.5 && cy <= 1.5 && w <= 1.5 && h <= 1.5)
          ? 1.0
          : (1.0 / AppConstants.inputSize);

      cx *= scaleFactor;
      cy *= scaleFactor;
      w *= scaleFactor;
      h *= scaleFactor;

      int bestClass = 0;
      double bestScore = 0.0;

      for (int c = 0; c < actualClasses; c++) {
        final rawScore = isChannelFirst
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

      if (bestScore >= confThreshold) {
        final left = (cx - w / 2).clamp(0.0, 1.0);
        final top = (cy - h / 2).clamp(0.0, 1.0);
        final right = (cx + w / 2).clamp(0.0, 1.0);
        final bottom = (cy + h / 2).clamp(0.0, 1.0);

        final label = bestClass < AppConstants.classLabels.length
            ? AppConstants.classLabels[bestClass]
            : 'Finding #$bestClass';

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

    return boxes;
  }

  List<DetectionBox> _applyNms(List<DetectionBox> boxes, double iouThreshold) {
    final sorted = List<DetectionBox>.from(boxes)
      ..sort((a, b) => b.confidence.compareTo(a.confidence));

    final selected = <DetectionBox>[];
    for (final candidate in sorted) {
      bool overlaps = false;
      for (final chosen in selected) {
        if (candidate.classIndex == chosen.classIndex &&
            _iou(candidate, chosen) > iouThreshold) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) {
        selected.add(candidate);
      }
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

  Uint8List _drawDetectionsOnImage({
    required Uint8List sourceImageBytes,
    required List<DetectionBox> detections,
  }) {
    final decoded = img.decodeImage(sourceImageBytes);
    if (decoded == null) return sourceImageBytes;

    final canvas = img.Image.from(decoded);
    final thickness = math.max(2, (canvas.width * 0.004).round());

    for (final box in detections) {
      final x1 = (box.left * canvas.width).round().clamp(0, canvas.width - 1);
      final y1 = (box.top * canvas.height).round().clamp(0, canvas.height - 1);
      final x2 = (box.right * canvas.width).round().clamp(0, canvas.width - 1);
      final y2 =
          (box.bottom * canvas.height).round().clamp(0, canvas.height - 1);

      // رسم مستطيل الكشف بلون بارز
      img.drawRect(
        canvas,
        x1: x1,
        y1: y1,
        x2: x2,
        y2: y2,
        color: img.ColorRgba8(255, 90, 95, 255),
        thickness: thickness,
      );

      // رسم شريط التسمية والنسبة أعلى الصندوق
      final tagText =
          '${box.label} ${(box.confidence * 100).toStringAsFixed(0)}%';
      final labelHeight = 20;
      final labelTop = math.max(0, y1 - labelHeight);
      final labelRight = math.min(canvas.width, x1 + tagText.length * 8 + 8);

      img.fillRect(
        canvas,
        x1: x1,
        y1: labelTop,
        x2: labelRight,
        y2: y1,
        color: img.ColorRgba8(255, 90, 95, 255),
      );

      img.drawString(
        canvas,
        tagText,
        font: img.arial14,
        x: x1 + 4,
        y: labelTop + 3,
        color: img.ColorRgba8(255, 255, 255, 255),
      );
    }

    return Uint8List.fromList(img.encodePng(canvas));
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}

```

### 📄 lib/utils/image_preprocessor.dart
```dart
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../core/constants/app_constants.dart';

class ImagePreprocessor {
  ImagePreprocessor._();

  /// تطبيق خوارزمية CLAHE لتحسين التباين الموضعي على صورة الأشعة مع الحفاظ على الطابع الرمادي/التفاصيل
  static Uint8List applyClahe(
    Uint8List rawBytes, {
    int gridSize = AppConstants.claheTileGridSize,
    double clipLimit = AppConstants.claheClipLimit,
  }) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw ArgumentError('تعذر قراءة بيانات الصورة.');
    }

    final width = decoded.width;
    final height = decoded.height;

    // استخراج قناة الإضاءة (Luminance) من 0..255
    final lum = Uint8List(width * height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final px = decoded.getPixel(x, y);
        final yVal = (0.299 * px.r + 0.587 * px.g + 0.114 * px.b)
            .clamp(0.0, 255.0)
            .round();
        lum[y * width + x] = yVal;
      }
    }

    final tileW = math.max(1, (width / gridSize).ceil());
    final tileH = math.max(1, (height / gridSize).ceil());
    final totalTiles = gridSize * gridSize;

    // بناء جداول التحويل (LUT) لكل بلاطة (Tile) مع Clipping وإعادة توزيع الفائض
    final luts = List.generate(totalTiles, (_) => Uint8List(256));

    for (int ty = 0; ty < gridSize; ty++) {
      final yStart = ty * tileH;
      final yEnd = math.min(height, yStart + tileH);

      for (int tx = 0; tx < gridSize; tx++) {
        final xStart = tx * tileW;
        final xEnd = math.min(width, xStart + tileW);

        final hist = Int32List(256);
        int tilePixels = 0;

        for (int y = yStart; y < yEnd; y++) {
          final rowOffset = y * width;
          for (int x = xStart; x < xEnd; x++) {
            hist[lum[rowOffset + x]]++;
            tilePixels++;
          }
        }

        if (tilePixels == 0) continue;

        final clipLimitCount = math.max(
          1,
          ((clipLimit * tilePixels) / 256.0).round(),
        );

        int excess = 0;
        for (int i = 0; i < 256; i++) {
          if (hist[i] > clipLimitCount) {
            excess += hist[i] - clipLimitCount;
            hist[i] = clipLimitCount;
          }
        }

        final avgInc = excess ~/ 256;
        int rem = excess % 256;
        for (int i = 0; i < 256; i++) {
          hist[i] += avgInc;
          if (i < rem) hist[i]++;
        }

        // حساب CDF وبناء LUT
        int cdf = 0;
        int cdfMin = 0;
        for (int i = 0; i < 256; i++) {
          cdf += hist[i];
          if (cdf > 0 && cdfMin == 0) {
            cdfMin = cdf;
          }
        }

        final denom = math.max(1, tilePixels - cdfMin);
        final lut = luts[ty * gridSize + tx];
        int runningCdf = 0;
        for (int i = 0; i < 256; i++) {
          runningCdf += hist[i];
          final mapped = (((runningCdf - cdfMin) / denom) * 255.0)
              .clamp(0.0, 255.0)
              .round();
          lut[i] = mapped;
        }
      }
    }

    // استيفاء ثنائي خطي (Bilinear Interpolation) بين البلاطات لتجنب المربعات الظاهرة
    final enhanced = img.Image(width: width, height: height, numChannels: 3);
    for (int y = 0; y < height; y++) {
      final gy = (y / tileH) - 0.5;
      final ty0 = gy.floor().clamp(0, gridSize - 1);
      final ty1 = (ty0 + 1).clamp(0, gridSize - 1);
      final wy = (gy - ty0).clamp(0.0, 1.0);

      for (int x = 0; x < width; x++) {
        final gx = (x / tileW) - 0.5;
        final tx0 = gx.floor().clamp(0, gridSize - 1);
        final tx1 = (tx0 + 1).clamp(0, gridSize - 1);
        final wx = (gx - tx0).clamp(0.0, 1.0);

        final v = lum[y * width + x];
        final v00 = luts[ty0 * gridSize + tx0][v];
        final v10 = luts[ty0 * gridSize + tx1][v];
        final v01 = luts[ty1 * gridSize + tx0][v];
        final v11 = luts[ty1 * gridSize + tx1][v];

        final top = v00 * (1 - wx) + v10 * wx;
        final bottom = v01 * (1 - wx) + v11 * wx;
        final finalVal =
            (top * (1 - wy) + bottom * wy).clamp(0.0, 255.0).round();

        enhanced.setPixelRgb(x, y, finalVal, finalVal, finalVal);
      }
    }

    return Uint8List.fromList(img.encodePng(enhanced));
  }

  /// تجهيز الصورة لتصبح مصفوفة [1, inputSize, inputSize, 3] بقيم float32 في المدى [0.0, 1.0]
  static List<List<List<List<double>>>> prepareYoloInput(
    Uint8List imageBytes, {
    int targetSize = AppConstants.inputSize,
  }) {
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) {
      throw ArgumentError('تعذر فك تشفير الصورة لإدخالها إلى النموذج.');
    }

    final resized = img.copyResize(
      decoded,
      width: targetSize,
      height: targetSize,
      interpolation: img.Interpolation.linear,
    );

    return List.generate(
      1,
      (_) => List.generate(
        targetSize,
        (y) => List.generate(
          targetSize,
          (x) {
            final pixel = resized.getPixel(x, y);
            return <double>[
              pixel.r / 255.0,
              pixel.g / 255.0,
              pixel.b / 255.0,
            ];
          },
        ),
      ),
    );
  }
}

```

### 📄 lib/widgets/before_after_slider.dart
```dart
import 'dart:typed_data';
import 'package:flutter/material.dart';

class BeforeAfterSlider extends StatefulWidget {
  final Uint8List beforeBytes;
  final Uint8List afterBytes;
  final String beforeLabel;
  final String afterLabel;

  const BeforeAfterSlider({
    super.key,
    required this.beforeBytes,
    required this.afterBytes,
    this.beforeLabel = 'Original',
    this.afterLabel = 'CLAHE',
  });

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  double _splitFraction = 0.5;

  void _updateSplit(double localX, double width) {
    if (width <= 0) return;
    setState(() {
      _splitFraction = (localX / width).clamp(0.02, 0.98);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final splitX = width * _splitFraction;

        return GestureDetector(
          onHorizontalDragUpdate: (details) =>
              _updateSplit(details.localPosition.dx, width),
          onTapDown: (details) => _updateSplit(details.localPosition.dx, width),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // الصورة المحسّنة (الجزء الأيمن)
                Image.memory(
                  widget.afterBytes,
                  fit: BoxFit.contain,
                ),

                // الصورة الأصلية مقصوصة حتى موضع السحب (الجزء الأيسر)
                ClipRect(
                  clipper: _HorizontalSplitClipper(splitX),
                  child: Image.memory(
                    widget.beforeBytes,
                    fit: BoxFit.contain,
                  ),
                ),

                // الخط الفاصل ومقبض السحب
                Positioned(
                  left: splitX - 1.5,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 3,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                Positioned(
                  left: splitX - 20,
                  top: (height / 2) - 20,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0E14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 2.5,
                      ),
                    ),
                    child: Icon(
                      Icons.code,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),

                // شارات التسمية
                Positioned(
                  top: 12,
                  left: 12,
                  child: _Badge(text: widget.beforeLabel),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: _Badge(
                    text: widget.afterLabel,
                    highlight: true,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HorizontalSplitClipper extends CustomClipper<Rect> {
  final double splitX;

  const _HorizontalSplitClipper(this.splitX);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, splitX, size.height);

  @override
  bool shouldReclip(covariant _HorizontalSplitClipper oldClipper) =>
      oldClipper.splitX != splitX;
}

class _Badge extends StatelessWidget {
  final String text;
  final bool highlight;

  const _Badge({required this.text, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? primary.withValues(alpha: 0.9) : Colors.black54,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: highlight ? const Color(0xFF041016) : Colors.white,
        ),
      ),
    );
  }
}

```

### 📄 lib/main.dart
```dart
import 'package:flutter/material.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'services/tflite_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tfliteService = TfliteService();
  await tfliteService.initialize();

  runApp(XrayEnhancerApp(tfliteService: tfliteService));
}

class XrayEnhancerApp extends StatefulWidget {
  final TfliteService tfliteService;

  const XrayEnhancerApp({super.key, required this.tfliteService});

  @override
  State<XrayEnhancerApp> createState() => _XrayEnhancerAppState();
}

class _XrayEnhancerAppState extends State<XrayEnhancerApp> {
  @override
  void dispose() {
    widget.tfliteService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: HomeScreen(tfliteService: widget.tfliteService),
    );
  }
}

```

### 📄 pubspec.yaml
```yaml
name: ai_xray_image_enhancer
description: On-device X-ray CLAHE enhancement and YOLO11 fracture detection in Flutter.
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.3.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  tflite_flutter: ^0.11.0
  image: ^4.2.0
  image_picker: ^1.1.2
  path_provider: ^2.1.4
  gal: ^2.3.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.0.0

flutter:
  uses-material-design: true
  assets:
    - assets/models/
    - assets/images/
```

