import 'package:PiliPlus/models/common/motion_curve_type.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

/// 动画作用范围，用于设置页分别开关。
enum MotionScope { pageTransition, overlay, widget }

/// 可放在 const 上下文（默认参数、const 组件）中的自适应缓动曲线。
class MotionCurve extends Curve {
  const MotionCurve(this.original, [this.scope = MotionScope.widget]);

  final Curve original;
  final MotionScope scope;

  @override
  double transform(double t) => AppMotion.curve(original, scope).transform(t);
}

/// 全局缓动/时长配置的统一入口。
///
/// 关闭全局缓动时所有方法都会返回调用方传入的原始曲线/时长，
/// 因此各组件仍保持自身默认动画。
abstract final class AppMotion {
  static const dialogDuration = Duration(milliseconds: 150);
  static const sheetDuration = Duration(milliseconds: 250);
  static const sheetReverseDuration = Duration(milliseconds: 200);
  static const menuDuration = Duration(milliseconds: 300);

  static bool get enabled => Pref.enableMotionEffects;

  static bool isScopeEnabled(MotionScope scope) => switch (scope) {
    MotionScope.pageTransition => Pref.motionPageTransition,
    MotionScope.overlay => Pref.motionOverlay,
    MotionScope.widget => Pref.motionWidget,
  };

  static bool isActive(MotionScope scope) => enabled && isScopeEnabled(scope);

  static MotionCurveType get curveType => Pref.motionCurveType;

  /// 返回应用全局缓动后的曲线；未启用或选择跟随原曲线时返回 [original]。
  static Curve curve(
    Curve original, [
    MotionScope scope = MotionScope.widget,
  ]) {
    if (!isActive(scope)) return original;
    return curveType.curve ?? original;
  }

  static Curve reverseCurve(
    Curve original, [
    MotionScope scope = MotionScope.widget,
  ]) {
    if (!isActive(scope)) return original;
    return curveType.reverseCurve ?? original;
  }

  /// 按全局倍率缩放动画时长；未启用时返回原始时长。
  static Duration duration(
    Duration original, [
    MotionScope scope = MotionScope.widget,
  ]) {
    if (!isActive(scope)) return original;
    final scale = Pref.motionDurationScale;
    if (scale == 1.0) return original;
    return Duration(
      microseconds: (original.inMicroseconds * scale).round(),
    );
  }

  /// 页面转场动画使用的曲线动画。
  static Animation<double> pageAnimation(Animation<double> animation) {
    if (!isActive(MotionScope.pageTransition)) return animation;
    final curve = curveType.curve;
    if (curve == null) return animation;
    return CurveTween(curve: curve).animate(animation);
  }

  static AnimationStyle? dialogStyle(AnimationStyle? base) {
    if (!isActive(MotionScope.overlay)) return base;
    final type = curveType;
    final baseDuration = base?.duration ?? dialogDuration;
    return AnimationStyle(
      curve: type.curve ?? base?.curve,
      reverseCurve: type.reverseCurve ?? base?.reverseCurve,
      duration: duration(baseDuration, MotionScope.overlay),
      reverseDuration: duration(
        base?.reverseDuration ?? baseDuration,
        MotionScope.overlay,
      ),
    );
  }

  static AnimationStyle? sheetStyle(AnimationStyle? base) {
    if (!isActive(MotionScope.overlay)) return base;
    final type = curveType;
    final baseDuration = base?.duration ?? sheetDuration;
    final baseReverse =
        base?.reverseDuration ??
        (base?.duration == null ? sheetReverseDuration : baseDuration);
    return AnimationStyle(
      curve: type.curve ?? base?.curve,
      reverseCurve: type.reverseCurve ?? base?.reverseCurve,
      duration: duration(baseDuration, MotionScope.overlay),
      reverseDuration: duration(baseReverse, MotionScope.overlay),
    );
  }

  static const snackBarDuration = Duration(milliseconds: 250);

  static AnimationStyle? snackBarStyle(AnimationStyle? base) {
    if (!isActive(MotionScope.overlay)) return base;
    final type = curveType;
    final baseDuration = base?.duration ?? snackBarDuration;
    return AnimationStyle(
      curve: type.curve ?? base?.curve,
      reverseCurve: type.reverseCurve ?? base?.reverseCurve,
      duration: duration(baseDuration, MotionScope.overlay),
      reverseDuration: duration(
        base?.reverseDuration ?? baseDuration,
        MotionScope.overlay,
      ),
    );
  }

  static AnimationStyle? menuStyle(AnimationStyle? base) {
    if (!isActive(MotionScope.overlay)) return base;
    final type = curveType;
    return AnimationStyle(
      curve: type.curve ?? base?.curve,
      reverseCurve: type.reverseCurve ?? base?.reverseCurve,
      duration: duration(
        base?.duration ?? menuDuration,
        MotionScope.overlay,
      ),
      reverseDuration: base?.reverseDuration == null
          ? null
          : duration(base!.reverseDuration!, MotionScope.overlay),
    );
  }

  /// 同步 SmartDialog 自带弹层/Toast 的动画时长（其曲线由插件内部控制）。
  static void applySmartDialogConfig() {
    final time = duration(
      const Duration(milliseconds: 200),
      MotionScope.overlay,
    );
    final toast = SmartDialog.config.toast;
    SmartDialog.config
      ..custom = SmartConfigCustom(animationTime: time)
      ..loading = SmartConfigLoading(animationTime: time)
      ..notify = SmartConfigNotify(animationTime: time)
      ..attach = SmartConfigAttach(animationTime: time)
      ..toast = SmartConfigToast(
        displayType: toast.displayType,
        animationTime: time,
      );
  }
}
