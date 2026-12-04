import 'package:material_ui/material_ui.dart';

/// The frame's pop-up menus (the character chip's, the problem list), so a
/// frame shortcut can tell whether one is open.
///
/// A menu holds the keyboard from the moment it opens, before its first
/// item takes focus a frame later, so the open state is asked of each
/// menu's [MenuController], not read from where focus is.
final class ShellMenus {
  final _controllers = <MenuController>{};

  /// Whether any registered menu is open.
  bool get anyOpen => _controllers.any((menu) => menu.isOpen);

  /// Adds [menu] until [remove] is called with it.
  void add(MenuController menu) => _controllers.add(menu);

  /// Removes [menu].
  void remove(MenuController menu) => _controllers.remove(menu);

  /// The [ShellMenus] of the frame around [context], if any.
  static ShellMenus? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShellMenuScope>()?.menus;
}

/// Gives the widgets below it the frame's [ShellMenus].
class ShellMenuScope extends InheritedWidget {
  /// Creates the scope for [menus].
  const ShellMenuScope({required this.menus, required super.child, super.key});

  /// The frame's menus.
  final ShellMenus menus;

  @override
  bool updateShouldNotify(ShellMenuScope oldWidget) =>
      !identical(menus, oldWidget.menus);
}

/// Registers a menu's [MenuController] with the frame's [ShellMenus] while
/// the state is mounted.
mixin ShellMenuRegistration<T extends StatefulWidget> on State<T> {
  /// The menu to register.
  MenuController get shellMenu;

  ShellMenus? _menus;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final menus = ShellMenus.maybeOf(context);
    if (identical(menus, _menus)) return;
    _menus?.remove(shellMenu);
    _menus = menus?..add(shellMenu);
  }

  @override
  void dispose() {
    _menus?.remove(shellMenu);
    super.dispose();
  }
}
