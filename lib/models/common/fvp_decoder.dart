/// FVP（libmdk）的视频解码器选择。
///
/// 所有选项都保留 FFmpeg 软解兜底；Vulkan 是解码后端，不是渲染交换链。
enum FvpDecoder {
  auto('auto', '自动（推荐）', '优先 AMediaCodec，失败回退 FFmpeg / dav1d'),
  mediaCodec(
    'mediacodec',
    'MediaCodec 硬解',
    '只尝试 AMediaCodec，失败再回退 FFmpeg / dav1d',
  ),
  vulkan(
    'vulkan',
    'Vulkan 硬解（实验）',
    'FFmpeg hwcontext=vulkan:copy=1，失败回退 AMediaCodec / 软解；'
        '只改变解码器，不是 Vulkan 渲染',
  ),
  ffmpeg('ffmpeg', 'FFmpeg 软解', '兼容性最好，CPU 占用更高');

  const FvpDecoder(this.value, this.label, this.desc);

  final String value;
  final String label;
  final String desc;

  static FvpDecoder fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => auto);
}
