import 'dart:async';

import 'package:PiliPlus/services/fvp_runtime.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/foundation.dart';
import 'package:fvp/mdk.dart' as mdk;
import 'package:media_kit/media_kit.dart' show Player;

/// 保留原播放页 UI、只把视频画面交给 FVP 的桥接层。
///
/// media_kit 继续负责音频、时间轴、倍速、缓冲和原有控制逻辑（`vid=no`，
/// 不创建视频帧）；FVP 只播视频轨并输出 Texture。这样评论、弹幕、分P、
/// 长按倍速等原页面能力不用重写，HDR 视频则走 MDK。
///
/// 视频时钟以 media_kit 的音频时钟为准，定期把 FVP 的进度校正到媒体时钟，
/// 避免两个播放器长时间漂移。
class FvpVideoBridge {
  FvpVideoBridge({
    required this.mediaKit,
    required this.videoUrl,
    required this.startMs,
  });

  final Player mediaKit;
  final String videoUrl;
  final int startMs;

  final ValueNotifier<int?> textureId = ValueNotifier<int?>(null);
  mdk.Player? _fvp;
  Timer? _syncTimer;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<double>? _rateSub;
  bool _disposed = false;

  bool get ready => textureId.value != null;

  double? get aspectRatio {
    final video = _fvp?.mediaInfo.video;
    if (video == null || video.isEmpty) return null;
    var w = video.first.codec.width;
    var h = video.first.codec.height;
    if (w <= 0 || h <= 0) return null;
    if (video.first.rotation == 90 || video.first.rotation == 270) {
      final tmp = w;
      w = h;
      h = tmp;
    }
    return w / h;
  }

  Future<void> init() async {
    FvpRuntime.ensureRegistered();
    FvpRuntime.applyGlobal();
    final player = mdk.Player();
    _fvp = player;
    FvpRuntime.applyTo(player);
    player.setProperty('avformat.headers', await FvpRuntime.httpHeaders());
    player.media = videoUrl;
    // 画面只由 FVP 出，声音仍由 media_kit；把 FVP 自身音量置零。
    player.volume = 0;
    final ret = await player.prepare().timeout(
      const Duration(seconds: 20),
      onTimeout: () => -1,
    );
    if (ret < 0) {
      throw StateError('FVP 视频打开失败（$ret）');
    }
    if (startMs > 0) {
      await player.seek(position: startMs);
    }
    final id = await player
        .updateTexture(tunnel: Pref.fvpTunnel)
        .timeout(const Duration(seconds: 10), onTimeout: () => -1);
    if (id < 0) {
      throw StateError('FVP 视频纹理创建失败');
    }
    textureId.value = id;
    if (mediaKit.state.playing) {
      player.state = mdk.PlaybackState.playing;
    } else {
      player.state = mdk.PlaybackState.paused;
    }
    _playingSub = mediaKit.stream.playing.listen((playing) {
      if (_disposed || _fvp == null) return;
      _fvp!.state = playing
          ? mdk.PlaybackState.playing
          : mdk.PlaybackState.paused;
    });
    _rateSub = mediaKit.stream.rate.listen((rate) {
      if (_disposed || _fvp == null) return;
      _fvp!.playbackRate = rate;
    });
    _syncTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final fvp = _fvp;
      if (_disposed || fvp == null) return;
      final mediaPos = mediaKit.state.position.inMilliseconds;
      final fvpPos = fvp.position;
      if ((mediaPos - fvpPos).abs() > 400) {
        unawaited(fvp.seek(position: mediaPos));
      }
    });
  }

  void dispose() {
    _disposed = true;
    _syncTimer?.cancel();
    _syncTimer = null;
    _playingSub?.cancel();
    _rateSub?.cancel();
    _fvp?.dispose();
    _fvp = null;
    textureId.dispose();
  }
}
