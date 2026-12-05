import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/xray_case.dart';
import '../../services/case_storage_service.dart';

class ArchiveTab extends StatefulWidget {
  final CaseStorageService storageService;
  final void Function(XrayCase selectedCase) onSelectCase;

  const ArchiveTab({
    super.key,
    required this.storageService,
    required this.onSelectCase,
  });

  @override
  State<ArchiveTab> createState() => _ArchiveTabState();
}

class _ArchiveTabState extends State<ArchiveTab> {
  String _searchQuery = '';
  XrayCategory? _filterCategory;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.storageService,
      builder: (context, _) {
        final filtered = widget.storageService.allCases.where((c) {
          final matchesQuery = _searchQuery.isEmpty ||
              c.patientName.toLowerCase().contains(_searchQuery.toLowerCase());
          final matchesCat =
              _filterCategory == null || c.category == _filterCategory;
          return matchesQuery && matchesCat;
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم المريض في الأرشيف...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Theme.of(context).cardTheme.color,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // شريط الفلترة حسب نوع الأشعة
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(
                          'الكل (${widget.storageService.allCases.length})'),
                      selected: _filterCategory == null,
                      onSelected: (_) => setState(() => _filterCategory = null),
                    ),
                  ),
                  ...XrayCategory.values.map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(cat.shortLabel),
                        selected: _filterCategory == cat,
                        onSelected: (_) =>
                            setState(() => _filterCategory = cat),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'لا توجد حالات مطابقة في الأرشيف.',
                        style: TextStyle(color: Colors.white60),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        final imgFile = File(item.enhancedImagePath);
                        final dateStr =
                            '${item.createdAt.year}/${item.createdAt.month.toString().padLeft(2, '0')}/${item.createdAt.day.toString().padLeft(2, '0')}';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(10),
                            onTap: () => widget.onSelectCase(item),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: imgFile.existsSync()
                                  ? Image.file(imgFile,
                                      width: 56, height: 56, fit: BoxFit.cover)
                                  : Container(
                                      width: 56,
                                      height: 56,
                                      color: Colors.black26,
                                      child: const Icon(Icons.image),
                                    ),
                            ),
                            title: Text(
                              item.patientName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${item.patientAge} سنة • ${item.category.shortLabel} • $dateStr',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: IconButton(
                              tooltip: 'حذف من الأرشيف',
                              icon: const Icon(Icons.delete_outline,
                                  color: Color(0xFFFF5A5F)),
                              onPressed: () =>
                                  widget.storageService.deleteCase(item.id),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
