import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// B 站互动视频 `choice_image` 中的组件。
///
/// 该资源是一张固定布局的雪碧图（619x372）：上半部分是标题/长选项横幅，
/// 左下是短选项横幅，中下是目标点。这里只取短选项横幅和目标点，按视频
/// 分辨率缩放，不要用整张图片铺在按钮上。
enum SteinSkinPart { banner, target }

class SteinChoiceSkin extends StatefulWidget {
  const SteinChoiceSkin({
    super.key,
    required this.imageUrl,
    required this.part,
    this.flipHorizontal = false,
    this.fallback,
    this.child,
  });

  final String imageUrl;
  final SteinSkinPart part;
  final bool flipHorizontal;

  /// 图片加载中或失败时显示的内容。
  final Widget? fallback;

  /// 图片加载完成后叠在横幅上的内容（通常是选项文字）。
  final Widget? child;

  @override
  State<SteinChoiceSkin> createState() => _SteinChoiceSkinState();
}

class _SteinChoiceSkinState extends State<SteinChoiceSkin> {
  final ValueNotifier<ui.Image?> _image = ValueNotifier(null);
  ImageStream? _stream;
  ImageStreamListener? _listener;
  String? _url;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant SteinChoiceSkin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _resolve();
    }
  }

  void _resolve() {
    _disposeStream();
    final original = widget.imageUrl.trim();
    if (original.isEmpty) {
      _url = null;
      _image.value = null;
      return;
    }
    final url = original.startsWith('//')
        ? 'https:$original'
        : original.replaceFirst(RegExp(r'^http://'), 'https://');
    _url = url;
    _image.value = null;
    final stream = NetworkImage(
      url,
      headers: const {'Referer': 'https://www.bilibili.com/'},
    ).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (mounted && _url == url) {
          _image.value = info.image;
        }
      },
      onError: (_, _) {
        // 保留 fallback 样式，避免选项完全不可见。
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _disposeStream() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _disposeStream();
    _image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ui.Image?>(
      valueListenable: _image,
      builder: (context, image, _) {
        if (image == null) {
          return widget.fallback ?? const SizedBox.shrink();
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _SteinSkinPainter(
                image: image,
                part: widget.part,
                flipHorizontal: widget.flipHorizontal,
              ),
            ),
            if (widget.child != null) widget.child!,
          ],
        );
      },
    );
  }
}

class _SteinSkinPainter extends CustomPainter {
  const _SteinSkinPainter({
    required this.image,
    required this.part,
    required this.flipHorizontal,
  });

  final ui.Image image;
  final SteinSkinPart part;
  final bool flipHorizontal;

  static const _sheetWidth = 619.0;
  static const _sheetHeight = 372.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final sx = image.width / _sheetWidth;
    final sy = image.height / _sheetHeight;
    final src = switch (part) {
      SteinSkinPart.banner => Rect.fromLTRB(
        3 * sx,
        221 * sy,
        240 * sx,
        366 * sy,
      ),
      SteinSkinPart.target => Rect.fromLTRB(
        250 * sx,
        225 * sy,
        342 * sx,
        317 * sy,
      ),
    };
    final paint = Paint()..filterQuality = FilterQuality.high;
    if (flipHorizontal) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
      canvas.drawImageRect(image, src, Offset.zero & size, paint);
      canvas.restore();
    } else {
      canvas.drawImageRect(image, src, Offset.zero & size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SteinSkinPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.part != part ||
        oldDelegate.flipHorizontal != flipHorizontal;
  }
}
