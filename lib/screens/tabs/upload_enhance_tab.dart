import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/xray_case.dart';
import '../../services/case_storage_service.dart';
import '../../services/modality_classifier_service.dart';
import '../../utils/image_preprocessor.dart';
import '../../widgets/before_after_slider.dart';

class UploadEnhanceTab extends StatefulWidget {
  final CaseStorageService storageService;
  final ModalityClassifierService classifierService;
  final void Function({
    required Uint8List originalBytes,
    required Uint8List enhancedBytes,
    required ModalityClassificationResult classification,
  }) onProceedToPatientForm;
  final void Function(XrayCase selectedCase) onOpenCaseReport;

  const UploadEnhanceTab({
    super.key,
    required this.storageService,
    required this.classifierService,
    required this.onProceedToPatientForm,
    required this.onOpenCaseReport,
  });

  @override
  State<UploadEnhanceTab> createState() => _UploadEnhanceTabState();
}

class _UploadEnhanceTabState extends State<UploadEnhanceTab> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _originalBytes;
  Uint8List? _enhancedBytes;
  bool _isProcessing = false;

  Future<void> _pickAndEnhanceImage(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 100);
      if (file == null) return;

      setState(() => _isProcessing = true);
      final rawBytes = await file.readAsBytes();
      final claheBytes = await compute(ImagePreprocessor.applyClahe, rawBytes);

      if (!mounted) return;
      setState(() {
        _originalBytes = rawBytes;
        _enhancedBytes = claheBytes;
        _isProcessing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر معالجة الصورة: $e')),
      );
    }
  }

  Future<void> _classifyAndSendToRegistration() async {
    if (_originalBytes == null || _enhancedBytes == null) return;
    setState(() => _isProcessing = true);
    try {
      final classification =
          await widget.classifierService.classifyXrayModality(_originalBytes!);
      if (!mounted) return;
      widget.onProceedToPatientForm(
        originalBytes: _originalBytes!,
        enhancedBytes: _enhancedBytes!,
        classification: classification,
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // منطقة رفع ومعاينة الصورة مع مقارنة CLAHE
        Container(
          height: 310,
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF263244)),
          ),
          child: _isProcessing
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('جاري تحسين وضوح الأشعة وتصنيفها...'),
                  ],
                )
              : (_originalBytes != null && _enhancedBytes != null)
                  ? BeforeAfterSlider(
                      beforeBytes: _originalBytes!,
                      afterBytes: _enhancedBytes!,
                      beforeLabel: 'الأصلية',
                      afterLabel: 'CLAHE محسّنة',
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.cloud_upload_outlined,
                            size: 56, color: Colors.white54),
                        SizedBox(height: 10),
                        Text(
                          'ارفع صورة الأشعة لبدء التحسين التلقائي',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'سيتم تطبيق فلتر CLAHE وتجهيزها لبيانات المريض',
                          style: TextStyle(fontSize: 12, color: Colors.white60),
                        ),
                      ],
                    ),
        ),
        const SizedBox(height: 14),

        // أزرار الرفع من المعرض أو الكاميرا
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isProcessing
                    ? null
                    : () => _pickAndEnhanceImage(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('رفع من المعرض'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isProcessing
                    ? null
                    : () => _pickAndEnhanceImage(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('التقاط بالكاميرا'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // زر الانتقال إلى تابة تسجيل بيانات المريض والتصنيف
        ElevatedButton.icon(
          onPressed: (_enhancedBytes == null || _isProcessing)
              ? null
              : _classifyAndSendToRegistration,
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('متابعة لتسجيل بيانات المريض والتصنيف'),
        ),

        const SizedBox(height: 22),
        const Divider(color: Color(0xFF263244)),
        const SizedBox(height: 10),

        // قسم آخر حالة تم تسجيلها أسفل التابة الأولى
        Row(
          children: [
            Icon(Icons.history, size: 20, color: primary),
            const SizedBox(width: 8),
            const Text(
              'آخر حالة تم تسجيلها',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),

        AnimatedBuilder(
          animation: widget.storageService,
          builder: (context, _) {
            final lastCase = widget.storageService.latestCase;
            if (lastCase == null) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: const [
                      Icon(Icons.folder_open, color: Colors.white54),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'لا توجد حالات مسجلة بعد. ارفع صورة أشعة وسجّل بيانات المريض لتظهر هنا.',
                          style: TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final thumbFile = File(lastCase.enhancedImagePath);
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => widget.onOpenCaseReport(lastCase),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: thumbFile.existsSync()
                            ? Image.file(
                                thumbFile,
                                width: 68,
                                height: 68,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 68,
                                height: 68,
                                color: Colors.black26,
                                child: const Icon(Icons.image),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lastCase.patientName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'العمر: ${lastCase.patientAge} سنة • ${lastCase.category.shortLabel}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white70),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: lastCase.isAnalyzed
                                    ? const Color(0xFF10B981)
                                        .withValues(alpha: 0.18)
                                    : const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                lastCase.isAnalyzed
                                    ? 'تم التشخيص (${lastCase.findings.length} نتائج)'
                                    : 'بانتظار تشغيل التشخيص',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: lastCase.isAnalyzed
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFFF59E0B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios,
                          size: 16, color: Colors.white54),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
