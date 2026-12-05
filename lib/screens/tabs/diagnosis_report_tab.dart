import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import '../../models/xray_case.dart';

class DiagnosisReportTab extends StatefulWidget {
  final XrayCase? activeCase;
  final bool isAnalyzing;
  final Future<void> Function(XrayCase xrayCase) onRerunDiagnosis;

  const DiagnosisReportTab({
    super.key,
    required this.activeCase,
    required this.isAnalyzing,
    required this.onRerunDiagnosis,
  });

  @override
  State<DiagnosisReportTab> createState() => _DiagnosisReportTabState();
}

class _DiagnosisReportTabState extends State<DiagnosisReportTab> {
  bool _showEnhancedOnly = false;

  Future<void> _saveImageToGallery(String path) async {
    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) await Gal.requestAccess();
      final bytes = await File(path).readAsBytes();
      await Gal.putImageBytes(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حفظ صورة التقرير في المعرض.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر الحفظ: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentCase = widget.activeCase;
    if (currentCase == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.description_outlined, size: 64, color: Colors.white38),
              SizedBox(height: 14),
              Text(
                'لا توجد حالة نشطة للعرض',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'سجّل حالة من التابة الثانية أو اختر حالة محفوظة من الأرشيف لعرض التقرير المفصل.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
            ],
          ),
        ),
      );
    }

    final displayPath = (!_showEnhancedOnly &&
            currentCase.annotatedImagePath != null &&
            File(currentCase.annotatedImagePath!).existsSync())
        ? currentCase.annotatedImagePath!
        : currentCase.enhancedImagePath;

    final imageFile = File(displayPath);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // شريط بيانات المريض أعلى التقرير
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      currentCase.category.badgeColor.withValues(alpha: 0.2),
                  child: Icon(currentCase.category.icon,
                      color: currentCase.category.badgeColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentCase.patientName,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'العمر: ${currentCase.patientAge} سنة • ${currentCase.category.shortLabel}',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'حفظ الصورة بالمعرض',
                  onPressed: () => _saveImageToGallery(displayPath),
                  icon: const Icon(Icons.save_alt),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // عرض الصورة الإشعاعية
        Container(
          height: 270,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF263244)),
          ),
          child: Stack(
            children: [
              Center(
                child: imageFile.existsSync()
                    ? Image.file(imageFile, fit: BoxFit.contain)
                    : const Icon(Icons.broken_image, size: 48),
              ),
              if (currentCase.annotatedImagePath != null)
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: FilterChip(
                    label: Text(_showEnhancedOnly
                        ? 'عرض نتيجة الكشف'
                        : 'إخفاء مربعات الكشف'),
                    selected: _showEnhancedOnly,
                    onSelected: (v) => setState(() => _showEnhancedOnly = v),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // قسم الأمراض والحالات المكتشفة
        const Text(
          'الأمراض والمؤشرات المكتشفة',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (currentCase.findings.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('لم يتم تشغيل التحليل المتخصص لهذه الحالة بعد.'),
            ),
          )
        else
          ...currentCase.findings.map(
            (f) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.analytics_outlined,
                    color: Color(0xFF00D4FF)),
                title: Text(
                  f.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(f.notes, style: const TextStyle(fontSize: 12)),
                trailing: Chip(
                  label: Text('${(f.confidence * 100).toStringAsFixed(1)}%'),
                ),
              ),
            ),
          ),

        const SizedBox(height: 14),

        // بطاقة التقرير الطبي المفصل
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'التقرير الإشعاعي المفصل',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            TextButton.icon(
              onPressed: currentCase.detailedReport.isEmpty
                  ? null
                  : () {
                      Clipboard.setData(
                          ClipboardData(text: currentCase.detailedReport));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم نسخ التقرير المفصل.')),
                      );
                    },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('نسخ التقرير'),
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              currentCase.detailedReport.isNotEmpty
                  ? currentCase.detailedReport
                  : 'اضغط على زر إعادة التشغيل أدناه لتوليد التقرير المفصل.',
              style: const TextStyle(fontSize: 13.5, height: 1.6),
            ),
          ),
        ),
        const SizedBox(height: 14),

        ElevatedButton.icon(
          onPressed: widget.isAnalyzing
              ? null
              : () => widget.onRerunDiagnosis(currentCase),
          icon: widget.isAnalyzing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh),
          label: Text(
            widget.isAnalyzing
                ? 'جاري تحديث التشخيص والتقرير...'
                : 'إعادة تشغيل الموديل المتخصص',
          ),
        ),
      ],
    );
  }
}
