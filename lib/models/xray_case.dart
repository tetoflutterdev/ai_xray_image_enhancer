import 'package:flutter/material.dart';

enum XrayCategory {
  boneFracture,
  chest,
  tumor,
  spine,
  dental,
}

extension XrayCategoryExt on XrayCategory {
  String get arabicTitle {
    switch (this) {
      case XrayCategory.boneFracture:
        return 'عظام وكسور (Orthopedics)';
      case XrayCategory.chest:
        return 'أشعة الصدر والرئتين (Chest)';
      case XrayCategory.tumor:
        return 'فحص الأورام والكتل (Oncology)';
      case XrayCategory.spine:
        return 'العمود الفقري والمفاصل (Spine)';
      case XrayCategory.dental:
        return 'أشعة الأسنان والفكين (Dental)';
    }
  }

  String get shortLabel {
    switch (this) {
      case XrayCategory.boneFracture:
        return 'عظام وكسور';
      case XrayCategory.chest:
        return 'أشعة صدر';
      case XrayCategory.tumor:
        return 'أورام وكتل';
      case XrayCategory.spine:
        return 'عمود فقري';
      case XrayCategory.dental:
        return 'أسنان';
    }
  }

  String get specialistModelName {
    switch (this) {
      case XrayCategory.boneFracture:
        return 'YOLO11-Fracture Detector';
      case XrayCategory.chest:
        return 'DenseNet121-Chest (18 Pathologies)';
      case XrayCategory.tumor:
        return 'BTXRD-Oncology Lesion Detector';
      case XrayCategory.spine:
        return 'SpineNet-Alignment Analyzer';
      case XrayCategory.dental:
        return 'DentalPanoramic-YOLO';
    }
  }

  IconData get icon {
    switch (this) {
      case XrayCategory.boneFracture:
        return Icons.healing;
      case XrayCategory.chest:
        return Icons.air;
      case XrayCategory.tumor:
        return Icons.biotech;
      case XrayCategory.spine:
        return Icons.accessibility_new;
      case XrayCategory.dental:
        return Icons.medical_services_outlined;
    }
  }

  Color get badgeColor {
    switch (this) {
      case XrayCategory.boneFracture:
        return const Color(0xFF00D4FF);
      case XrayCategory.chest:
        return const Color(0xFF10B981);
      case XrayCategory.tumor:
        return const Color(0xFFFF5A5F);
      case XrayCategory.spine:
        return const Color(0xFFF59E0B);
      case XrayCategory.dental:
        return const Color(0xFFA78BFA);
    }
  }
}

class CaseFinding {
  final String title;
  final String severity;
  final double confidence;
  final String notes;

  const CaseFinding({
    required this.title,
    required this.severity,
    required this.confidence,
    required this.notes,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'severity': severity,
        'confidence': confidence,
        'notes': notes,
      };

  factory CaseFinding.fromJson(Map<String, dynamic> json) => CaseFinding(
        title: json['title'] as String? ?? '',
        severity: json['severity'] as String? ?? 'متوسط',
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
        notes: json['notes'] as String? ?? '',
      );
}

class XrayCase {
  final String id;
  final String patientName;
  final int patientAge;
  final XrayCategory category;
  final double classificationConfidence;
  final String originalImagePath;
  final String enhancedImagePath;
  final String? annotatedImagePath;
  final List<CaseFinding> findings;
  final String detailedReport;
  final bool isAnalyzed;
  final String modelUsed;
  final int inferenceMs;
  final DateTime createdAt;

  const XrayCase({
    required this.id,
    required this.patientName,
    required this.patientAge,
    required this.category,
    required this.classificationConfidence,
    required this.originalImagePath,
    required this.enhancedImagePath,
    this.annotatedImagePath,
    this.findings = const [],
    this.detailedReport = '',
    this.isAnalyzed = false,
    this.modelUsed = '',
    this.inferenceMs = 0,
    required this.createdAt,
  });

  XrayCase copyWith({
    String? patientName,
    int? patientAge,
    XrayCategory? category,
    double? classificationConfidence,
    String? annotatedImagePath,
    List<CaseFinding>? findings,
    String? detailedReport,
    bool? isAnalyzed,
    String? modelUsed,
    int? inferenceMs,
  }) {
    return XrayCase(
      id: id,
      patientName: patientName ?? this.patientName,
      patientAge: patientAge ?? this.patientAge,
      category: category ?? this.category,
      classificationConfidence:
          classificationConfidence ?? this.classificationConfidence,
      originalImagePath: originalImagePath,
      enhancedImagePath: enhancedImagePath,
      annotatedImagePath: annotatedImagePath ?? this.annotatedImagePath,
      findings: findings ?? this.findings,
      detailedReport: detailedReport ?? this.detailedReport,
      isAnalyzed: isAnalyzed ?? this.isAnalyzed,
      modelUsed: modelUsed ?? this.modelUsed,
      inferenceMs: inferenceMs ?? this.inferenceMs,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'patientName': patientName,
        'patientAge': patientAge,
        'category': category.name,
        'classificationConfidence': classificationConfidence,
        'originalImagePath': originalImagePath,
        'enhancedImagePath': enhancedImagePath,
        'annotatedImagePath': annotatedImagePath,
        'findings': findings.map((f) => f.toJson()).toList(),
        'detailedReport': detailedReport,
        'isAnalyzed': isAnalyzed,
        'modelUsed': modelUsed,
        'inferenceMs': inferenceMs,
        'createdAt': createdAt.toIso8601String(),
      };

  factory XrayCase.fromJson(Map<String, dynamic> json) {
    final catName =
        json['category'] as String? ?? XrayCategory.boneFracture.name;
    final category = XrayCategory.values.firstWhere(
      (e) => e.name == catName,
      orElse: () => XrayCategory.boneFracture,
    );

    return XrayCase(
      id: json['id'] as String,
      patientName: json['patientName'] as String? ?? 'مريض غير مسمى',
      patientAge: (json['patientAge'] as num?)?.toInt() ?? 0,
      category: category,
      classificationConfidence:
          (json['classificationConfidence'] as num?)?.toDouble() ?? 0.0,
      originalImagePath: json['originalImagePath'] as String,
      enhancedImagePath: json['enhancedImagePath'] as String,
      annotatedImagePath: json['annotatedImagePath'] as String?,
      findings: (json['findings'] as List<dynamic>? ?? [])
          .map((e) => CaseFinding.fromJson(e as Map<String, dynamic>))
          .toList(),
      detailedReport: json['detailedReport'] as String? ?? '',
      isAnalyzed: json['isAnalyzed'] as bool? ?? false,
      modelUsed: json['modelUsed'] as String? ?? '',
      inferenceMs: (json['inferenceMs'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
