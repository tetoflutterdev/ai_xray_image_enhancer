import '../../models/xray_case.dart';

enum ModelTaskType {
  yoloDetection,
  multiLabelClassification,
}

class SpecialistModelConfig {
  final XrayCategory category;
  final String displayName;
  final String modelPath;
  final ModelTaskType taskType;
  final int inputSize;
  final double confidenceThreshold;
  final double iouThreshold;
  final List<String> labels;
  final Map<String, String> arabicDescriptions;

  const SpecialistModelConfig({
    required this.category,
    required this.displayName,
    required this.modelPath,
    required this.taskType,
    required this.inputSize,
    required this.confidenceThreshold,
    this.iouThreshold = 0.45,
    required this.labels,
    required this.arabicDescriptions,
  });
}

class AppConstants {
  AppConstants._();

  static const String appName = 'X-Ray ER Triage Studio';

  // موديل التوجيه الثنائي الاختياري (عظام vs صدر)
  static const String routerModelPath =
      'assets/models/xray_modality_router.tflite';
  static const int routerInputSize = 224;

  static const double normDivisor = 255.0;

  // إعدادات CLAHE للعرض البصري
  static const int claheTileGridSize = 8;
  static const double claheClipLimit = 2.0;

  // سجل الموديلين المعتمدين في الإصدار الثالث
  static const Map<XrayCategory, SpecialistModelConfig> specialistConfigs = {
    XrayCategory.boneFracture: SpecialistModelConfig(
      category: XrayCategory.boneFracture,
      displayName: 'FracAtlas-YOLO11n',
      modelPath: 'assets/models/fracatlas_yolo11_detector.tflite',
      taskType: ModelTaskType.yoloDetection,
      inputSize: 640,
      confidenceThreshold: 0.20,
      labels: ['angle', 'fracture', 'line', 'messed_up_angle'],
      arabicDescriptions: {
        'angle': 'انحراف زاوي في العظمة (Bone Angle)',
        'fracture': 'كسر عظمي واضح (Bone Fracture)',
        'line': 'شرخ خطي دقيق (Hairline Crack)',
        'messed_up_angle': 'خلع / تشوه مفصلي حاد (Severe Dislocation)',
      },
    ),
    XrayCategory.chest: SpecialistModelConfig(
      category: XrayCategory.chest,
      displayName: 'DenseNet121-Chest',
      modelPath: 'assets/models/chest_densenet121.tflite',
      taskType: ModelTaskType.multiLabelClassification,
      inputSize: 224,
      confidenceThreshold: 0.50,
      labels: [
        'Atelectasis',
        'Consolidation',
        'Infiltration',
        'Pneumothorax',
        'Edema',
        'Emphysema',
        'Fibrosis',
        'Effusion',
        'Pneumonia',
        'Pleural_Thickening',
        'Cardiomegaly',
        'Nodule',
        'Mass',
        'Hernia',
        'Lung Lesion',
        'Fracture',
        'Lung Opacity',
        'Enlarged Cardiomediastinum',
      ],
      arabicDescriptions: {
        'Atelectasis': 'انخماص جزئي في الرئة (Atelectasis)',
        'Consolidation': 'تصلب / تكثف رئوي (Consolidation)',
        'Infiltration': 'ارتشاح رئوي (Lung Infiltration)',
        'Pneumothorax': 'استرواح الصدر / هواء بالغشاء البلوري (Pneumothorax)',
        'Edema': 'وذمة رئوية / احتقان سوائل (Pulmonary Edema)',
        'Emphysema': 'نفاخ رئوي (Emphysema)',
        'Fibrosis': 'تليف رئوي (Pulmonary Fibrosis)',
        'Effusion': 'انصباب جنبي / سوائل حول الرئة (Pleural Effusion)',
        'Pneumonia': 'التهاب رئوي (Pneumonia)',
        'Pleural_Thickening': 'تسمك الغشاء الجنبي (Pleural Thickening)',
        'Cardiomegaly': 'تضخم عضلة القلب (Cardiomegaly)',
        'Nodule': 'عقيدة رئوية مشتبهة (Pulmonary Nodule)',
        'Mass': 'كتلة رئوية كبيرة (Pulmonary Mass)',
        'Hernia': 'فتق حجابي (Hiatal Hernia)',
        'Lung Lesion': 'آفة نسيجية بالرئة (Lung Lesion)',
        'Fracture': 'كسر في أضلاع القفص الصدري (Rib Fracture)',
        'Lung Opacity': 'عتامة رئوية (Lung Opacity)',
        'Enlarged Cardiomediastinum': 'اتساع المنصف القلبي',
      },
    ),
  };
}
