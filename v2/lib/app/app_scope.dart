import 'package:material_ui/material_ui.dart';

import 'package:bookmarkhub_android/app/app_container.dart';

/// 应用依赖作用域：组合根只建一次，子树通过它拿到同一批依赖。
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.container,
    required super.child,
  });

  final AppContainer container;

  static AppContainer of(BuildContext context) {
    final AppScope? scope =
        context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this context');
    return scope!.container;
  }

  static AppContainer? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.container;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      oldWidget.container != container;
}
