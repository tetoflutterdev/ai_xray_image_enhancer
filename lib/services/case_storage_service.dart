import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/xray_case.dart';

class CaseStorageService extends ChangeNotifier {
  final List<XrayCase> _cases = [];
  Directory? _baseDir;
  bool _isInitialized = false;

  List<XrayCase> get allCases => List.unmodifiable(_cases);
  XrayCase? get latestCase => _cases.isNotEmpty ? _cases.first : null;
  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    if (_isInitialized) return;
    final docsDir = await getApplicationDocumentsDirectory();
    _baseDir = Directory('${docsDir.path}/xray_cases');
    if (!await _baseDir!.exists()) {
      await _baseDir!.create(recursive: true);
    }

    final indexFile = File('${_baseDir!.path}/cases_index.json');
    if (await indexFile.exists()) {
      try {
        final raw = await indexFile.readAsString();
        final decoded = jsonDecode(raw) as List<dynamic>;
        _cases
          ..clear()
          ..addAll(
            decoded.map((e) => XrayCase.fromJson(e as Map<String, dynamic>)),
          );
        _cases.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error reading cases index: $e');
        }
      }
    }
    _isInitialized = true;
    notifyListeners();
  }

  Future<XrayCase> createAndSaveCase({
    required String patientName,
    required int patientAge,
    required XrayCategory category,
    required double classificationConfidence,
    required Uint8List originalBytes,
    required Uint8List enhancedBytes,
  }) async {
    if (!_isInitialized) await initialize();

    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final caseDir = Directory('${_baseDir!.path}/$id');
    await caseDir.create(recursive: true);

    final origFile = File('${caseDir.path}/original.png');
    final enhFile = File('${caseDir.path}/enhanced_clahe.png');

    await origFile.writeAsBytes(originalBytes, flush: true);
    await enhFile.writeAsBytes(enhancedBytes, flush: true);

    final newCase = XrayCase(
      id: id,
      patientName: patientName.trim(),
      patientAge: patientAge,
      category: category,
      classificationConfidence: classificationConfidence,
      originalImagePath: origFile.path,
      enhancedImagePath: enhFile.path,
      createdAt: DateTime.now(),
    );

    _cases.insert(0, newCase);
    await _persistIndex();
    notifyListeners();
    return newCase;
  }

  Future<XrayCase> updateCaseDiagnosis({
    required String caseId,
    Uint8List? annotatedBytes,
    required List<CaseFinding> findings,
    required String detailedReport,
    required String modelUsed,
    required int inferenceMs,
  }) async {
    final idx = _cases.indexWhere((c) => c.id == caseId);
    if (idx == -1) {
      throw StateError('الحالة المطلوبة غير موجودة في التخزين.');
    }

    final existing = _cases[idx];
    String? annotatedPath = existing.annotatedImagePath;

    if (annotatedBytes != null) {
      final caseDir = Directory('${_baseDir!.path}/$caseId');
      if (!await caseDir.exists()) {
        await caseDir.create(recursive: true);
      }
      final annFile = File('${caseDir.path}/annotated_result.png');
      await annFile.writeAsBytes(annotatedBytes, flush: true);
      annotatedPath = annFile.path;
    }

    final updated = existing.copyWith(
      annotatedImagePath: annotatedPath,
      findings: findings,
      detailedReport: detailedReport,
      isAnalyzed: true,
      modelUsed: modelUsed,
      inferenceMs: inferenceMs,
    );

    _cases[idx] = updated;
    await _persistIndex();
    notifyListeners();
    return updated;
  }

  Future<void> deleteCase(String caseId) async {
    final idx = _cases.indexWhere((c) => c.id == caseId);
    if (idx == -1) return;

    _cases.removeAt(idx);
    final caseDir = Directory('${_baseDir!.path}/$caseId');
    if (await caseDir.exists()) {
      await caseDir.delete(recursive: true);
    }
    await _persistIndex();
    notifyListeners();
  }

  Future<void> _persistIndex() async {
    if (_baseDir == null) return;
    final indexFile = File('${_baseDir!.path}/cases_index.json');
    final payload = jsonEncode(_cases.map((c) => c.toJson()).toList());
    await indexFile.writeAsString(payload, flush: true);
  }
}
