import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/xray_case.dart';
import '../services/case_storage_service.dart';
import '../services/modality_classifier_service.dart';
import '../services/tflite_service.dart';
import 'tabs/archive_tab.dart';
import 'tabs/diagnosis_report_tab.dart';
import 'tabs/patient_registration_tab.dart';
import 'tabs/upload_enhance_tab.dart';

class MainShellScreen extends StatefulWidget {
  final TfliteService tfliteService;
  final CaseStorageService storageService;

  const MainShellScreen({
    super.key,
    required this.tfliteService,
    required this.storageService,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final ModalityClassifierService _classifierService =
      ModalityClassifierService();

  int _currentTabIndex = 0;
  Uint8List? _draftOriginalBytes;
  Uint8List? _draftEnhancedBytes;
  ModalityClassificationResult? _draftClassification;

  XrayCase? _activeCaseForReport;
  bool _isRunningDiagnosis = false;

  static const List<String> _tabTitles = [
    'رفع وتحسين الأشعة',
    'بيانات المريض والتصنيف',
    'التشخيص والتقرير المفصل',
    'الأرشيف والتخزين',
  ];

  void _handleProceedToPatientForm({
    required Uint8List originalBytes,
    required Uint8List enhancedBytes,
    required ModalityClassificationResult classification,
  }) {
    setState(() {
      _draftOriginalBytes = originalBytes;
      _draftEnhancedBytes = enhancedBytes;
      _draftClassification = classification;
      _currentTabIndex = 1; // الانتقال التلقائي لتابة بيانات المريض
    });
  }

  Future<void> _handleSaveAndRunSpecialist({
    required String patientName,
    required int patientAge,
    required XrayCategory selectedCategory,
    required double classificationConfidence,
  }) async {
    if (_draftOriginalBytes == null || _draftEnhancedBytes == null) return;

    setState(() => _isRunningDiagnosis = true);
    try {
      // 1. حفظ الحالة في التخزين المحلي (تظهر فوراً في آخر حالة مسجلة + الأرشيف)
      final savedCase = await widget.storageService.createAndSaveCase(
        patientName: patientName,
        patientAge: patientAge,
        category: selectedCategory,
        classificationConfidence: classificationConfidence,
        originalBytes: _draftOriginalBytes!,
        enhancedBytes: _draftEnhancedBytes!,
      );

      // 2. توجيه الحالة للموديل المتخصص وتشغيله
      final diagnosis = await widget.tfliteService.diagnoseCase(savedCase);

      // 3. تحديث الحالة بنتائج التشخيص والتقرير المفصل
      final analyzedCase = await widget.storageService.updateCaseDiagnosis(
        caseId: savedCase.id,
        annotatedBytes: diagnosis.annotatedImageBytes,
        findings: diagnosis.findings,
        detailedReport: diagnosis.detailedReport,
        modelUsed: diagnosis.modelUsed,
        inferenceMs: diagnosis.inferenceMs,
      );

      if (!mounted) return;
      setState(() {
        _activeCaseForReport = analyzedCase;
        _draftOriginalBytes = null;
        _draftEnhancedBytes = null;
        _draftClassification = null;
        _currentTabIndex = 2; // الانتقال التلقائي لتابة التشخيص والتقرير
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء تسجيل أو تشخيص الحالة: $e')),
      );
    } finally {
      if (mounted) setState(() => _isRunningDiagnosis = false);
    }
  }

  Future<void> _handleRerunDiagnosis(XrayCase targetCase) async {
    setState(() => _isRunningDiagnosis = true);
    try {
      final diagnosis = await widget.tfliteService.diagnoseCase(targetCase);
      final updated = await widget.storageService.updateCaseDiagnosis(
        caseId: targetCase.id,
        annotatedBytes: diagnosis.annotatedImageBytes,
        findings: diagnosis.findings,
        detailedReport: diagnosis.detailedReport,
        modelUsed: diagnosis.modelUsed,
        inferenceMs: diagnosis.inferenceMs,
      );
      if (!mounted) return;
      setState(() => _activeCaseForReport = updated);
    } finally {
      if (mounted) setState(() => _isRunningDiagnosis = false);
    }
  }

  void _openCaseInReportTab(XrayCase selectedCase) {
    setState(() {
      _activeCaseForReport = selectedCase;
      _currentTabIndex = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeReportCase =
        _activeCaseForReport ?? widget.storageService.latestCase;

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabTitles[_currentTabIndex]),
      ),
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          UploadEnhanceTab(
            storageService: widget.storageService,
            classifierService: _classifierService,
            onProceedToPatientForm: _handleProceedToPatientForm,
            onOpenCaseReport: _openCaseInReportTab,
          ),
          PatientRegistrationTab(
            draftOriginalBytes: _draftOriginalBytes,
            draftEnhancedBytes: _draftEnhancedBytes,
            initialClassification: _draftClassification,
            isRunningDiagnosis: _isRunningDiagnosis,
            onSaveAndRunSpecialist: _handleSaveAndRunSpecialist,
            onGoToUploadTab: () => setState(() => _currentTabIndex = 0),
          ),
          DiagnosisReportTab(
            activeCase: activeReportCase,
            isAnalyzing: _isRunningDiagnosis,
            onRerunDiagnosis: _handleRerunDiagnosis,
          ),
          ArchiveTab(
            storageService: widget.storageService,
            onSelectCase: _openCaseInReportTab,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTabIndex,
        backgroundColor: const Color(0xFF121822),
        indicatorColor:
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
        onDestinationSelected: (index) =>
            setState(() => _currentTabIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.add_photo_alternate_outlined),
            selectedIcon: Icon(Icons.add_photo_alternate),
            label: 'الرفع والتحسين',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_ind_outlined),
            selectedIcon: Icon(Icons.assignment_ind),
            label: 'بيانات المريض',
          ),
          NavigationDestination(
            icon: Icon(Icons.biotech_outlined),
            selectedIcon: Icon(Icons.biotech),
            label: 'التشخيص',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'الأرشيف',
          ),
        ],
      ),
    );
  }
}
