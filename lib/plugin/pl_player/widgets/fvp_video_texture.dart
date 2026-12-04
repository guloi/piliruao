import 'package:PiliPlus/services/fvp_video_bridge.dart';
import 'package:flutter/widgets.dart';

/// 原播放器里的视频画面：media_kit 负责音频/时间轴，这里只显示 FVP 的视频纹理。
class FvpVideoTexture extends StatelessWidget {
  const FvpVideoTexture({
    super.key,
    required this.bridge,
    this.fit = BoxFit.contain,
  });

  final FvpVideoBridge bridge;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int?>(
      valueListenable: bridge.textureId,
      builder: (context, textureId, _) {
        if (textureId == null || textureId < 0) {
          return const SizedBox.shrink();
        }
        final ratio = bridge.aspectRatio;
        final texture = FittedBox(
          fit: fit,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: ratio ?? 16,
            height: ratio == null ? 9 : 1,
            child: Texture(textureId: textureId),
          ),
        );
        return texture;
      },
    );
  }
}
