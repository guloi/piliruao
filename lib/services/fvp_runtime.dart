import 'package:PiliPlus/models/common/fvp_decoder.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:fvp/mdk.dart' as mdk;

/// FVP（libmdk）播放内核的运行时配置。
///
/// 只有设置里开启 FVP 时才注册插件；默认的 media_kit 路径完全不受影响。
/// 渲染目前走 FVP 的 OpenGL/SurfaceTexture 或 tunnel；Vulkan 在这里只作为
/// 硬件解码器使用（FFmpeg hwcontext=vulkan），不是 Vulkan 渲染交换链。
abstract final class FvpRuntime {
  static bool _registered = false;

  /// 固定使用 FVP；保留 getter 让桥接层/守卫逻辑可读。
  static bool get enabled => true;

  /// FVP 的视频解码器优先级。
  ///
  /// Vulkan 解码适合支持 hwcontext=vulkan 的设备；失败会按列表继续回退到
  /// AMediaCodec / 软解，不会因为一个解码器不可用就整段黑屏。
  static List<String> get videoDecoders =>
      switch (FvpDecoder.fromValue(Pref.fvpDecoder)) {
        FvpDecoder.auto => const ['AMediaCodec', 'FFmpeg', 'dav1d'],
        FvpDecoder.mediaCodec => const ['AMediaCodec', 'FFmpeg', 'dav1d'],
        FvpDecoder.vulkan => const [
          'FFmpeg:hwcontext=vulkan:copy=1',
          'AMediaCodec',
          'FFmpeg',
          'dav1d',
        ],
        FvpDecoder.ffmpeg => const ['FFmpeg', 'dav1d'],
      };

  static void ensureRegistered() {
    if (!enabled || _registered) return;
    fvp.registerWith(
      options: {
        'video.decoders': videoDecoders,
        'tunnel': Pref.fvpTunnel,
        'global': {'videoout.hdr': Pref.fvpHdrOutput ? 1 : 0},
      },
    );
    _registered = true;
  }

  /// B 站 CDN 播放所需的请求头（Referer/UA/Cookie）。
  static Future<String> httpHeaders() async {
    var cookieHeader = '';
    try {
      final cookies = await Accounts.main.cookieJar.loadForRequest(
        Uri.parse('https://www.bilibili.com'),
      );
      if (cookies.isNotEmpty) {
        cookieHeader =
            'Cookie: ${cookies.map((e) => '${e.name}=${e.value}').join('; ')}\r\n';
      }
    } catch (_) {}
    return 'Referer: https://www.bilibili.com/\r\n'
        'User-Agent: Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36\r\n'
        '$cookieHeader';
  }

  /// 对已经创建的 FVP 播放器应用当前设置。
  static void applyTo(mdk.Player player) {
    if (!enabled) return;
    player.videoDecoders = videoDecoders;
    applyGlobal();
  }

  static void applyGlobal() {
    if (!enabled) return;
    mdk.setGlobalOption('videoout.hdr', Pref.fvpHdrOutput ? 1 : 0);
  }
}
