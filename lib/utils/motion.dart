import 'package:PiliPlus/models/common/motion_curve_type.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

/// 动画作用范围，用于设置页分别开关。
enum MotionScope { pageTransition, overlay, widget }

/// 可放在 const 上下文（默认参数、const 组件）中的自适应缓动曲线。
class MotionCurve extends Curve {
  const MotionCurve(this.original, [this.scope = MotionScope.widget, this.reversed = false]);

  final Curve original;
  final MotionScope scope;
  final bool reversed;

  @override
  double transform(double t) =>
      AppMotion.transformCurve(original, scope, t, reversed: reversed);

  @override
  Curve get flipped => MotionCurve(original, scope, !reversed);
}

/// 全局缓动/时长配置的统一入口。
///
/// 配置在启动和设置页修改后读入内存，避免动画每帧读取存储造成卡顿。
abstract final class AppMotion {
  static const dialogDuration = Duration(milliseconds: 150);
  static const sheetDuration = Duration(milliseconds: 250);
  static const sheetReverseDuration = Duration(milliseconds: 200);
  static const menuDuration = Duration(milliseconds: 300);
  static const snackBarDuration = Duration(milliseconds: 250);

  static bool _loaded = false;
  static bool _enabled = true;
  static MotionCurveType _curveType = MotionCurveType.original;
  static double _durationScale = 1.0;
  static bool _pageTransition = true;
  static bool _overlay = true;
  static bool _widget = true;

  /// 重新读取设置；应用启动和修改动画设置后调用。
  static void reload() {
    _enabled = Pref.enableMotionEffects;
    _curveType = Pref.motionCurveType;
    _durationScale = Pref.motionDurationScale;
    _pageTransition = Pref.motionPageTransition;
    _overlay = Pref.motionOverlay;
    _widget = Pref.motionWidget;
    _loaded = true;
  }

  static void _ensure() {
    if (!_loaded) reload();
  }

  static bool get enabled {
    _ensure();
    return _enabled;
  }

  static MotionCurveType get curveType {
    _ensure();
    return _curveType;
  }

  static double get durationScale {
    _ensure();
    return _durationScale;
  }

  static bool _scopeEnabled(MotionScope scope) => switch (scope) {
    MotionScope.pageTransition => _pageTransition,
    MotionScope.overlay => _overlay,
    MotionScope.widget => _widget,
  };

  static bool isScopeEnabled(MotionScope scope) {
    _ensure();
    return _scopeEnabled(scope);
  }

  static bool isActive(MotionScope scope) {
    _ensure();
    return _enabled && _scopeEnabled(scope);
  }

  /// 供 [MotionCurve] 调用的曲线计算，支持反向动画使用反向曲线。
  static double transformCurve(
    Curve original,
    MotionScope scope,
    double t, {
    bool reversed = false,
  }) {
    _ensure();
    if (!_enabled || !_scopeEnabled(scope)) {
      return original.transform(reversed ? 1 - t : t);
    }
    final curve = reversed ? _curveType.reverseCurve : _curveType.curve;
    if (curve != null) {
      return curve.transform(t);
    }
    return original.transform(reversed ? 1 - t : t);
  }

  /// 返回应用全局缓动后的曲线；未启用或选择跟随原曲线时返回 [original]。
  static Curve curve(
    Curve original, [
    MotionScope scope = MotionScope.widget,
  ]) {
    if (!isActive(scope)) return original;
    return _curveType.curve ?? original;
  }

  static Curve reverseCurve(
    Curve original, [
    MotionScope scope = MotionScope.widget,
  ]) {
    if (!isActive(scope)) return original;
    return _curveType.reverseCurve ?? original;
  }

  /// 按全局倍率缩放动画时长；未启用时返回原始时长。
  static Duration duration(
    Duration original, [
    MotionScope scope = MotionScope.widget,
  ]) {
    if (!isActive(scope) || _durationScale == 1.0) return original;
    return Duration(
      microseconds: (original.inMicroseconds * _durationScale).round(),
    );
  }

  /// 全局设置为“跟随原曲线”且倍率为 1 时，弹层样式保持原样。
  static bool get _isNoop =>
      _curveType.curve == null && _durationScale == 1.0;

  /// 页面转场动画使用的曲线动画。
  static Animation<double> pageAnimation(Animation<double> animation) {
    if (!isActive(MotionScope.pageTransition)) return animation;
    final curve = _curveType.curve;
    if (curve == null) return animation;
    return CurveTween(curve: curve).animate(animation);
  }

  static AnimationStyle? dialogStyle(AnimationStyle? base) {
    if (!isActive(MotionScope.overlay) || _isNoop) return base;
    final type = _curveType;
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
    if (!isActive(MotionScope.overlay) || _isNoop) return base;
    final type = _curveType;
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

  static AnimationStyle? snackBarStyle(AnimationStyle? base) {
    if (!isActive(MotionScope.overlay) || _isNoop) return base;
    final type = _curveType;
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
    if (!isActive(MotionScope.overlay) || _isNoop) return base;
    final type = _curveType;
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
