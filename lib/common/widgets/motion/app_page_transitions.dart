import 'package:PiliPlus/utils/motion.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransition, CupertinoPageTransitionsBuilder;
import 'package:get/get_navigation/src/routes/default_transitions.dart';
import 'package:get/get_navigation/src/routes/shared_axis_transition.dart';
import 'package:get/get_navigation/src/routes/transitions_type.dart'
    show Transition;
import 'package:material_ui/material_ui.dart';

/// 接管所有页面转场的缓动曲线。
///
/// 将 GetX 的 `defaultTransition` 固定为 native，由本 builder 根据
/// `Pref.pageTransition` 复现对应过渡，同时套用全局缓动。
class AppMotionPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppMotionPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final primary = AppMotion.pageAnimation(animation);
    final secondary = AppMotion.pageAnimation(secondaryAnimation);

    switch (Pref.pageTransition) {
      case Transition.native:
        return _nativeBuilder(context).buildTransitions<T>(
          route,
          context,
          primary,
          secondary,
          child,
        );
      case Transition.cupertino || Transition.cupertinoDialog:
        return CupertinoPageTransition(
          primaryRouteAnimation: primary,
          secondaryRouteAnimation: secondary,
          linearTransition: route.popGestureInProgress,
          child: child,
        );
      case Transition.sharedAxis:
        return SharedAxisTransition(
          animation: primary,
          secondaryAnimation: secondary,
          transitionType: SharedAxisTransitionType.horizontal,
          child: child,
        );
      case Transition.leftToRight:
        return SlideLeftTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.downToUp:
        return SlideDownTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.upToDown:
        return SlideTopTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.noTransition:
        return child;
      case Transition.rightToLeft:
        return SlideRightTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.zoom || Transition.topLevel:
        return const ZoomPageTransitionsBuilder().buildTransitions<T>(
          route,
          context,
          primary,
          secondary,
          child,
        );
      case Transition.fadeIn:
        return FadeInTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.rightToLeftWithFade:
        return RightToLeftFadeTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.leftToRightWithFade:
        return LeftToRightFadeTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.size:
        return SizeTransitions.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
      case Transition.fade:
        return const FadeUpwardsPageTransitionsBuilder().buildTransitions<T>(
          route,
          context,
          primary,
          secondary,
          child,
        );
      case Transition.circularReveal:
        return CircularRevealTransition.buildTransitions(
          context,
          primary,
          secondary,
          child,
        );
    }
  }

  PageTransitionsBuilder _nativeBuilder(BuildContext context) {
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.android) {
      return Pref.enablePredictiveBack
          ? const PredictiveBackPageTransitionsBuilder()
          : const ZoomPageTransitionsBuilder();
    }
    // 与 Flutter 在缺少 builder 时的平台回退保持一致：
    // iOS 使用 Cupertino，其余桌面/移动平台使用 Zoom。
    if (platform == TargetPlatform.iOS) {
      return const CupertinoPageTransitionsBuilder();
    }
    return const ZoomPageTransitionsBuilder();
  }
}
