class AppConstants {
  AppConstants._();

  static const String appName = 'X-Ray Fracture Studio';

  // مسار نموذج FracAtlas YOLO11 المحوّل (Static Shapes - Float32)
  static const String modelPath =
      'assets/models/fracatlas_yolo11_detector.tflite';

  // مواصفات الإدخال الفعلية: [1, 3, 640, 640] - BCHW - Float32 - RGB - [0.0, 1.0]
  static const int inputSize = 640;
  static const int inputChannels = 3;
  static const bool isInputChannelsFirst = true;
  static const double normDivisor = 255.0;

  // مواصفات الإخراج الفعلية: [1, 8, 8400] -> Channels-First [1, 4 + nc, 8400]
  static const int numAnchors = 8400;
  static const int numClasses = 4;
  static const double confidenceThreshold = 0.20;
  static const double iouThreshold = 0.45;

  // الفئات الـ 4 المطابقة لملف fracatlas_labels.txt
  static const List<String> classLabels = [
    'angle',
    'fracture',
    'line',
    'messed_up_angle',
  ];

  // الترجمة والوصف الطبي لكل فئة في التقرير
  static const Map<String, String> classArabicNames = {
    'angle': 'انحراف زاوي في العظمة (Bone Angle)',
    'fracture': 'كسر عظمي واضح (Bone Fracture)',
    'line': 'شرخ خطي دقيق (Hairline Crack)',
    'messed_up_angle': 'خلع / تشوه مفصلي حاد (Severe Dislocation)',
  };

  // إعدادات خوارزمية CLAHE (للعرض البصري فقط)
  static const int claheTileGridSize = 8;
  static const double claheClipLimit = 2.0;
}
