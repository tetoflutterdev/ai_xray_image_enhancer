import 'dart:typed_data';
import 'package:flutter/material.dart';

class BeforeAfterSlider extends StatefulWidget {
  final Uint8List beforeBytes;
  final Uint8List afterBytes;
  final String beforeLabel;
  final String afterLabel;

  const BeforeAfterSlider({
    super.key,
    required this.beforeBytes,
    required this.afterBytes,
    this.beforeLabel = 'Original',
    this.afterLabel = 'CLAHE',
  });

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  double _splitFraction = 0.5;

  void _updateSplit(double localX, double width) {
    if (width <= 0) return;
    setState(() {
      _splitFraction = (localX / width).clamp(0.02, 0.98);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final splitX = width * _splitFraction;

        return GestureDetector(
          onHorizontalDragUpdate: (details) =>
              _updateSplit(details.localPosition.dx, width),
          onTapDown: (details) => _updateSplit(details.localPosition.dx, width),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // الصورة المحسّنة (الجزء الأيمن)
                Image.memory(
                  widget.afterBytes,
                  fit: BoxFit.contain,
                ),

                // الصورة الأصلية مقصوصة حتى موضع السحب (الجزء الأيسر)
                ClipRect(
                  clipper: _HorizontalSplitClipper(splitX),
                  child: Image.memory(
                    widget.beforeBytes,
                    fit: BoxFit.contain,
                  ),
                ),

                // الخط الفاصل ومقبض السحب
                Positioned(
                  left: splitX - 1.5,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 3,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                Positioned(
                  left: splitX - 20,
                  top: (height / 2) - 20,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0E14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary,
                        width: 2.5,
                      ),
                    ),
                    child: Icon(
                      Icons.compare_arrows,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),

                // شارات التسمية
                Positioned(
                  top: 12,
                  left: 12,
                  child: _Badge(text: widget.beforeLabel),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: _Badge(
                    text: widget.afterLabel,
                    highlight: true,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HorizontalSplitClipper extends CustomClipper<Rect> {
  final double splitX;

  const _HorizontalSplitClipper(this.splitX);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, splitX, size.height);

  @override
  bool shouldReclip(covariant _HorizontalSplitClipper oldClipper) =>
      oldClipper.splitX != splitX;
}

class _Badge extends StatelessWidget {
  final String text;
  final bool highlight;

  const _Badge({required this.text, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? primary.withValues(alpha: 0.9) : Colors.black54,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: highlight ? const Color(0xFF041016) : Colors.white,
        ),
      ),
    );
  }
}
