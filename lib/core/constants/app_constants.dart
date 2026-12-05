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
  final bool isInputChannelsFirst;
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
    this.isInputChannelsFirst = true,
    required this.confidenceThreshold,
    this.iouThreshold = 0.45,
    required this.labels,
    required this.arabicDescriptions,
  });
}

class AppConstants {
  AppConstants._();

  static const String appName = 'X-Ray Fracture Studio';

  // موديل المرحلة الأولى (تصنيف نوع الأشعة تلقائياً)
  static const String routerModelPath =
      'assets/models/xray_modality_router.tflite';
  static const int routerInputSize = 224;

  static const double normDivisor = 255.0;

  // إعدادات خوارزمية CLAHE (للعرض البصري فقط)
  static const int claheTileGridSize = 8;
  static const double claheClipLimit = 2.0;

  // سجل الموديلات المتخصصة لكل حالة
  static const Map<XrayCategory, SpecialistModelConfig> specialistConfigs = {
    // 1. العظام والكسور (FracAtlas YOLO11 - جاهز ويعمل لديك)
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

    // 2. أشعة الصدر والرئتين (DenseNet-121 - 18 حالة مرضية)
    XrayCategory.chest: SpecialistModelConfig(
      category: XrayCategory.chest,
      displayName: 'TorchXRayVision-DenseNet121',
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

    // 3. فحص الأورام والكتل العظمية (BTXRD YOLO11)
    XrayCategory.tumor: SpecialistModelConfig(
      category: XrayCategory.tumor,
      displayName: 'BTXRD-Oncology-YOLO11',
      modelPath: 'assets/models/tumor_btxrd_yolo11.tflite',
      taskType: ModelTaskType.yoloDetection,
      inputSize: 640,
      confidenceThreshold: 0.25,
      labels: ['benign_tumor', 'malignant_tumor', 'bone_lesion'],
      arabicDescriptions: {
        'benign_tumor': 'كتلة / ورم حميد محتمل (Benign Tumor)',
        'malignant_tumor': 'آفة ورمية عالية الخطورة (Malignant Tumor)',
        'bone_lesion': 'تآكل أو آفة نسيجية بالعظم (Bone Lesion)',
      },
    ),

    // 4. العمود الفقري والمفاصل (Spine YOLO11)
    XrayCategory.spine: SpecialistModelConfig(
      category: XrayCategory.spine,
      displayName: 'SpineXR-YOLO11',
      modelPath: 'assets/models/spine_yolo11_detector.tflite',
      taskType: ModelTaskType.yoloDetection,
      inputSize: 640,
      confidenceThreshold: 0.25,
      labels: [
        'disc_narrowing',
        'osteophyte',
        'spondylolisthesis',
        'vertebral_fracture',
      ],
      arabicDescriptions: {
        'disc_narrowing': 'ضيق في المسافة الغضروفية بين الفقرات',
        'osteophyte': 'نتوءات عظمية / خشونة فقرات (Osteophyte)',
        'spondylolisthesis': 'انزلاق فقاري (Spondylolisthesis)',
        'vertebral_fracture': 'كسر انضغاطي بالفقرة (Vertebral Fracture)',
      },
    ),

    // 5. أشعة الأسنان والفكين (Dental Panoramic YOLO11)
    XrayCategory.dental: SpecialistModelConfig(
      category: XrayCategory.dental,
      displayName: 'DentalPanoramic-YOLO11',
      modelPath: 'assets/models/dental_yolo11_detector.tflite',
      taskType: ModelTaskType.yoloDetection,
      inputSize: 640,
      confidenceThreshold: 0.25,
      labels: [
        'caries',
        'impacted_tooth',
        'periapical_lesion',
        'root_canal_issue',
      ],
      arabicDescriptions: {
        'caries': 'تسوس عميق بالسن (Dental Caries)',
        'impacted_tooth': 'ضرس / سن مطمور (Impacted Tooth)',
        'periapical_lesion': 'خراج / التهاب ذروي حول الجذر',
        'root_canal_issue': 'مشكلة في حشو العصب / الجذور',
      },
    ),
  };
}
