import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../models/xray_case.dart';
import '../../services/modality_classifier_service.dart';

class PatientRegistrationTab extends StatefulWidget {
  final Uint8List? draftOriginalBytes;
  final Uint8List? draftEnhancedBytes;
  final ModalityClassificationResult? initialClassification;
  final bool isRunningDiagnosis;
  final Future<void> Function({
    required String patientName,
    required int patientAge,
    required XrayCategory selectedCategory,
    required double classificationConfidence,
  }) onSaveAndRunSpecialist;
  final VoidCallback onGoToUploadTab;

  const PatientRegistrationTab({
    super.key,
    required this.draftOriginalBytes,
    required this.draftEnhancedBytes,
    required this.initialClassification,
    required this.isRunningDiagnosis,
    required this.onSaveAndRunSpecialist,
    required this.onGoToUploadTab,
  });

  @override
  State<PatientRegistrationTab> createState() => _PatientRegistrationTabState();
}

class _PatientRegistrationTabState extends State<PatientRegistrationTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  late XrayCategory _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialClassification?.suggestedCategory ??
        XrayCategory.boneFracture;
  }

  @override
  void didUpdateWidget(covariant PatientRegistrationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialClassification != oldWidget.initialClassification &&
        widget.initialClassification != null) {
      _selectedCategory = widget.initialClassification!.suggestedCategory;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameController.text.trim();
    final age = int.parse(_ageController.text.trim());
    final conf = widget.initialClassification?.confidence ?? 0.90;

    await widget.onSaveAndRunSpecialist(
      patientName: name,
      patientAge: age,
      selectedCategory: _selectedCategory,
      classificationConfidence: conf,
    );

    if (mounted) {
      _nameController.clear();
      _ageController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enhancedBytes = widget.draftEnhancedBytes;
    final primary = Theme.of(context).colorScheme.primary;

    if (enhancedBytes == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.assignment_ind_outlined,
                  size: 64, color: Colors.white38),
              const SizedBox(height: 14),
              const Text(
                'لم يتم تجهيز صورة أشعة محسّنة بعد',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                'ارفع صورة الأشعة في التابة الأولى وسيتم تعبئة الصورة والتصنيف تلقائياً هنا.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: widget.onGoToUploadTab,
                icon: const Icon(Icons.upload_file),
                label: const Text('الذهاب لتابة رفع الصور'),
              ),
            ],
          ),
        ),
      );
    }

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // عرض الصورة المحسّنة المعبأة تلقائياً
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'صورة الأشعة المحسّنة (CLAHE)',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'مُعبأة تلقائياً',
                          style: TextStyle(
                              fontSize: 11,
                              color: primary,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 190,
                      width: double.infinity,
                      color: Colors.black,
                      child: Image.memory(enhancedBytes, fit: BoxFit.contain),
                    ),
                  ),
                  if (widget.initialClassification != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome,
                            size: 16, color: Color(0xFF10B981)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${widget.initialClassification!.engineNote} (${(widget.initialClassification!.confidence * 100).toStringAsFixed(0)}%)',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF10B981)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // بطاقة إدخال بيانات المريض وتحديد الحالة من القائمة
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'بيانات المريض وتوجيه الحالة',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),

                  // حقل الاسم
                  TextFormField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'اسم المريض بالكامل',
                      hintText: 'مثال: أحمد محمود علي',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'يرجى إدخال اسم المريض'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  // حقل العمر
                  TextFormField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'العمر (بالسنوات)',
                      hintText: 'مثال: 34',
                      prefixIcon: const Icon(Icons.cake_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'يرجى إدخال العمر';
                      }
                      final parsed = int.tryParse(v.trim());
                      if (parsed == null || parsed <= 0 || parsed > 130) {
                        return 'أدخل عمراً صحيحاً';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // قائمة اختيار الحالة / التخصص لتوجيه الموديل
                  DropdownButtonFormField<XrayCategory>(
                    value: _selectedCategory,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'تصنيف الحالة (توجيه الموديل المتخصص)',
                      prefixIcon: Icon(_selectedCategory.icon,
                          color: _selectedCategory.badgeColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: XrayCategory.values.map((cat) {
                      return DropdownMenuItem<XrayCategory>(
                        value: cat,
                        child: Text(
                          cat.arabicTitle,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedCategory = val);
                      }
                    },
                  ),
                  const SizedBox(height: 10),

                  // توضيح الموديل المتخصص الذي سيعمل بناءً على الاختيار
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF121822),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF263244)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.hub_outlined, size: 18, color: primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'المسار المستهدف: ${_selectedCategory.specialistModelName}',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // زر الحفظ والتشغيل (Run)
          ElevatedButton.icon(
            onPressed: widget.isRunningDiagnosis ? null : _submitForm,
            icon: widget.isRunningDiagnosis
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded),
            label: Text(
              widget.isRunningDiagnosis
                  ? 'جاري تسجيل الحالة وتشغيل الموديل المتخصص...'
                  : 'حفظ الحالة وتشغيل التشخيص (Run)',
            ),
          ),
        ],
      ),
    );
  }
}
