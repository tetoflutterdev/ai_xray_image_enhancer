import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../core/constants/app_constants.dart';

class LetterboxInput {
  final List<List<List<List<double>>>> tensor;
  final int targetSize;
  final int resizedW;
  final int resizedH;
  final int padX;
  final int padY;

  const LetterboxInput({
    required this.tensor,
    required this.targetSize,
    required this.resizedW,
    required this.resizedH,
    required this.padX,
    required this.padY,
  });
}

class TensorPrepareRequest {
  final Uint8List imageBytes;
  final int targetSize;

  const TensorPrepareRequest(this.imageBytes, this.targetSize);
}

class ImagePreprocessor {
  ImagePreprocessor._();

  /// تطبيق خوارزمية CLAHE للعرض البصري للمستخدم فقط
  static Uint8List applyClahe(Uint8List rawBytes) {
    const int gridSize = AppConstants.claheTileGridSize;
    const double clipLimit = AppConstants.claheClipLimit;

    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw ArgumentError('تعذر قراءة بيانات الصورة.');
    }

    final width = decoded.width;
    final height = decoded.height;

    final lum = Uint8List(width * height);
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final px = decoded.getPixel(x, y);
        final yVal = (0.299 * px.r + 0.587 * px.g + 0.114 * px.b)
            .clamp(0.0, 255.0)
            .round();
        lum[y * width + x] = yVal;
      }
    }

    final tileW = math.max(1, (width / gridSize).ceil());
    final tileH = math.max(1, (height / gridSize).ceil());
    final totalTiles = gridSize * gridSize;
    final luts = List.generate(totalTiles, (_) => Uint8List(256));

    for (int ty = 0; ty < gridSize; ty++) {
      final yStart = ty * tileH;
      final yEnd = math.min(height, yStart + tileH);

      for (int tx = 0; tx < gridSize; tx++) {
        final xStart = tx * tileW;
        final xEnd = math.min(width, xStart + tileW);

        final hist = Int32List(256);
        int tilePixels = 0;

        for (int y = yStart; y < yEnd; y++) {
          final rowOffset = y * width;
          for (int x = xStart; x < xEnd; x++) {
            hist[lum[rowOffset + x]]++;
            tilePixels++;
          }
        }

        if (tilePixels == 0) continue;

        final clipLimitCount = math.max(
          1,
          ((clipLimit * tilePixels) / 256.0).round(),
        );

        int excess = 0;
        for (int i = 0; i < 256; i++) {
          if (hist[i] > clipLimitCount) {
            excess += hist[i] - clipLimitCount;
            hist[i] = clipLimitCount;
          }
        }

        final avgInc = excess ~/ 256;
        final int rem = excess % 256;
        for (int i = 0; i < 256; i++) {
          hist[i] += avgInc;
          if (i < rem) hist[i]++;
        }

        int cdf = 0;
        int cdfMin = 0;
        for (int i = 0; i < 256; i++) {
          cdf += hist[i];
          if (cdf > 0 && cdfMin == 0) {
            cdfMin = cdf;
          }
        }

        final denom = math.max(1, tilePixels - cdfMin);
        final lut = luts[ty * gridSize + tx];
        int runningCdf = 0;
        for (int i = 0; i < 256; i++) {
          runningCdf += hist[i];
          final mapped = (((runningCdf - cdfMin) / denom) * 255.0)
              .clamp(0.0, 255.0)
              .round();
          lut[i] = mapped;
        }
      }
    }

    final enhanced = img.Image(width: width, height: height, numChannels: 3);
    for (int y = 0; y < height; y++) {
      final gy = (y / tileH) - 0.5;
      final ty0 = gy.floor().clamp(0, gridSize - 1);
      final ty1 = (ty0 + 1).clamp(0, gridSize - 1);
      final wy = (gy - ty0).clamp(0.0, 1.0);

      for (int x = 0; x < width; x++) {
        final gx = (x / tileW) - 0.5;
        final tx0 = gx.floor().clamp(0, gridSize - 1);
        final tx1 = (tx0 + 1).clamp(0, gridSize - 1);
        final wx = (gx - tx0).clamp(0.0, 1.0);

        final v = lum[y * width + x];
        final v00 = luts[ty0 * gridSize + tx0][v];
        final v10 = luts[ty0 * gridSize + tx1][v];
        final v01 = luts[ty1 * gridSize + tx0][v];
        final v11 = luts[ty1 * gridSize + tx1][v];

        final top = v00 * (1 - wx) + v10 * wx;
        final bottom = v01 * (1 - wx) + v11 * wx;
        final finalVal =
            (top * (1 - wy) + bottom * wy).clamp(0.0, 255.0).round();

        enhanced.setPixelRgb(x, y, finalVal, finalVal, finalVal);
      }
    }

    return Uint8List.fromList(img.encodePng(enhanced));
  }

  /// تجهيز الصورة بصيغة BCHW [1, 3, targetSize, targetSize] مع Letterbox Padding لموديلات YOLO
  static LetterboxInput prepareYoloInputBchw(TensorPrepareRequest req) {
    final int targetSize = req.targetSize;
    const double divisor = AppConstants.normDivisor;

    final decoded = img.decodeImage(req.imageBytes);
    if (decoded == null) {
      throw ArgumentError('تعذر فك تشفير الصورة.');
    }

    final origW = decoded.width;
    final origH = decoded.height;
    final double scale = math.min(targetSize / origW, targetSize / origH);
    final int newW = math.max(1, (origW * scale).round());
    final int newH = math.max(1, (origH * scale).round());
    final int padX = ((targetSize - newW) / 2.0).round();
    final int padY = ((targetSize - newH) / 2.0).round();

    final resized = img.copyResize(
      decoded,
      width: newW,
      height: newH,
      interpolation: img.Interpolation.linear,
    );

    final canvas =
        img.Image(width: targetSize, height: targetSize, numChannels: 3);
    img.fill(canvas, color: img.ColorRgb8(114, 114, 114));
    img.compositeImage(canvas, resized, dstX: padX, dstY: padY);

    final tensor = List.generate(
      1,
      (_) => List.generate(
        3,
        (c) => List.generate(
          targetSize,
          (y) => List.generate(
            targetSize,
            (x) {
              final pixel = canvas.getPixel(x, y);
              final num channelVal =
                  c == 0 ? pixel.r : (c == 1 ? pixel.g : pixel.b);
              return channelVal / divisor;
            },
          ),
        ),
      ),
    );

    return LetterboxInput(
      tensor: tensor,
      targetSize: targetSize,
      resizedW: newW,
      resizedH: newH,
      padX: padX,
      padY: padY,
    );
  }

  /// تجهيز الصورة بصيغة BCHW [1, 3, 224, 224] لموديلات التصنيف (DenseNet121 / Router)
  static List<List<List<List<double>>>> prepareClassifierInputBchw(
    TensorPrepareRequest req,
  ) {
    final int targetSize = req.targetSize;
    const double divisor = AppConstants.normDivisor;

    final decoded = img.decodeImage(req.imageBytes);
    if (decoded == null) {
      throw ArgumentError('تعذر فك تشفير الصورة.');
    }

    final resized = img.copyResize(
      decoded,
      width: targetSize,
      height: targetSize,
      interpolation: img.Interpolation.linear,
    );

    return List.generate(
      1,
      (_) => List.generate(
        3,
        (c) => List.generate(
          targetSize,
          (y) => List.generate(
            targetSize,
            (x) {
              final pixel = resized.getPixel(x, y);
              final num channelVal =
                  c == 0 ? pixel.r : (c == 1 ? pixel.g : pixel.b);
              return channelVal / divisor;
            },
          ),
        ),
      ),
    );
  }
}
