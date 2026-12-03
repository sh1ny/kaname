import 'package:flutter/widgets.dart';

/// Keys that name the shell's controls, so tests and focus code can find them.
abstract final class ShellKeys {
  /// The top bar's inspector toggle.
  static const Key inspectorToggle = Key('shell.inspectorToggle');

  /// The inspector's own close control.
  static const Key inspectorClose = Key('shell.inspectorClose');

  /// The narrow top bar's sidebar drawer toggle.
  static const Key drawerToggle = Key('shell.drawerToggle');

  /// The scrim behind the inspector sheet.
  static const Key inspectorScrim = Key('shell.inspectorScrim');

  /// The scrim behind the sidebar drawer.
  static const Key drawerScrim = Key('shell.drawerScrim');

  /// The focus scope of the main column, the fallback when focus loses its
  /// opener.
  static const Key mainFocus = Key('shell.mainFocus');

  /// The rail item of the area with [id].
  static Key rail(String id) => Key('shell.rail.$id');

  /// The bottom-bar item of the area with [id].
  static Key bar(String id) => Key('shell.bar.$id');

  /// The bottom bar's More item.
  static const Key barMore = Key('shell.bar.more');

  /// The sheet that More opens.
  static const Key moreSheet = Key('shell.moreSheet');

  /// The item of the area with [id] in More's sheet.
  static Key more(String id) => Key('shell.more.$id');

  /// The character chip in the top bar.
  static const Key chip = Key('shell.chip');

  /// The Settings item of the chip's menu.
  static const Key chipSettings = Key('shell.chip.settings');

  /// The Sign out item of the chip's menu.
  static const Key chipSignOut = Key('shell.chip.signOut');

  /// The breadcrumb at [index], the area first.
  static Key crumb(int index) => Key('shell.crumb.$index');

  /// The current page's name in the narrow top bar.
  static const Key pageTitle = Key('shell.pageTitle');

  /// The status bar's problem count, which opens the list of problems.
  static const Key problemCount = Key('shell.problemCount');

  /// The entry of the problem with [id] in the status bar's list.
  static Key problem(String id) => Key('shell.problem.$id');
}
