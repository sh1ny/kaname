import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/logic/connected_access.dart';
import '../../l10n/generated/app_localizations.dart';

/// Resolves a localised label.
typedef ShellLabel = String Function(AppLocalizations l10n);

/// Resolves a list of localised synonyms the search also matches.
typedef ShellSynonyms = List<String> Function(AppLocalizations l10n);

/// Whether a page is listed in the search, given the confirmed access.
typedef PageVisibility = bool Function(ConnectedAccessState access);

/// Where a module registers: a [BuiltInArea], a [DeclaredArea] it declares,
/// or an [AreaById] another module declared.
sealed class AreaRef {
  const AreaRef();

  /// The area's unique id.
  String get id;
}

/// An area's definition: built in or declared.
sealed class AreaDefinition implements AreaRef {}

/// The areas the shell holds in code, in rail order (design D1).
///
/// The task areas come first; [admin] and [settings] sit at the rail's foot.
/// An area shows only once a module registers into it and the person may use
/// it.
enum BuiltInArea implements AreaDefinition {
  /// The day's overview.
  today('today', Icons.today_outlined),

  /// The person's own pilots.
  pilot('pilot', Icons.person_outline),

  /// Markets and orders.
  market('market', Icons.storefront_outlined),

  /// Ship fittings.
  fittings('fittings', Icons.build_outlined),

  /// Fleets.
  fleet('fleet', Icons.groups_outlined),

  /// Maps and space.
  space('space', Icons.public_outlined),

  /// Industry.
  industry('industry', Icons.factory_outlined),

  /// The corporation.
  corp('corp', Icons.apartment_outlined),

  /// Administration, at the foot; each page declares its own capability.
  admin('admin', Icons.admin_panel_settings_outlined, foot: true),

  /// Settings, at the foot.
  settings('settings', Icons.settings_outlined, foot: true);

  const BuiltInArea(this.id, this.icon, {this.foot = false});

  @override
  final String id;

  /// The area's icon in the rail and the bottom bar.
  final IconData icon;

  /// Whether the area sits at the rail's foot, after declared areas.
  final bool foot;

  /// The area's localised label.
  String label(AppLocalizations l10n) => switch (this) {
    today => l10n.areaToday,
    pilot => l10n.areaPilot,
    market => l10n.areaMarket,
    fittings => l10n.areaFittings,
    fleet => l10n.areaFleet,
    space => l10n.areaSpace,
    industry => l10n.areaIndustry,
    corp => l10n.areaCorp,
    admin => l10n.areaAdmin,
    settings => l10n.navSettings,
  };
}

/// An area a module declares for itself (design D9).
final class DeclaredArea extends AreaRef implements AreaDefinition {
  /// Declares an area.
  const DeclaredArea({
    required this.id,
    required this.label,
    required this.icon,
    this.capability,
  });

  @override
  final String id;

  /// The area's localised label.
  final ShellLabel label;

  /// The area's icon in the rail and the bottom bar.
  final IconData icon;

  /// The capability the person needs to see the area, or null for none.
  final String? capability;
}

/// Registers into the area with [id], built in or declared by another
/// module.
final class AreaById extends AreaRef {
  /// Names the area.
  const AreaById(this.id);

  @override
  final String id;
}

/// One page a module brings: an address inside its area.
///
/// [capability] governs the Admin route and its navigation. [visibleWhen]
/// separately filters search, without blocking an ordinary page such as
/// the interim access management destination.
final class ShellPage {
  /// Creates a page.
  const ShellPage({
    required this.id,
    required this.path,
    required this.label,
    required this.builder,
    this.capability,
    this.inSidebar = true,
    this.headingInTopBar = false,
    this.visibleWhen,
    this.listedWhen,
    this.synonyms,
  });

  /// The page's unique id.
  final String id;

  /// The page's unique route path, such as `/settings/licences`, in
  /// canonical form: a leading `/`, no trailing `/`, no empty segment, no
  /// query, no fragment, no route parameter, and the same once parsed as a
  /// URI. The registry refuses any other form.
  final String path;

  /// The page's localised name.
  final ShellLabel label;

  /// Builds the page.
  final WidgetBuilder builder;

  /// The confirmed capability required to open this Admin page, if any.
  final String? capability;

  /// Whether this page is an area landing candidate and an item in its list.
  final bool inSidebar;

  /// Makes the top bar the page heading at phone widths.
  final bool headingInTopBar;

  /// A confirmed access condition for offering this page in lists.
  final PageVisibility? visibleWhen;

  /// A runtime condition for offering this page in lists, not for routing.
  final Provider<bool>? listedWhen;

  /// Other words the search matches the page by.
  final ShellSynonyms? synonyms;
}

/// What a listed command does when chosen.
sealed class CommandAction {
  const CommandAction();
}

/// Shows an account prompt over the current page. The target is the exact
/// displayed authority, never a row index or a name.
final class AccountPrompt extends CommandAction {
  const AccountPrompt(this.target);
  final Object target;
}

/// Opens [location]: chosen like a page (design D12).
final class OpenLocation extends CommandAction {
  /// Creates the action.
  const OpenLocation(this.location, {this.target});

  /// Where the command leads.
  final String location;

  /// Optional exact authority the offer was based on.
  final Object? target;
}

/// Runs [run] at once, against [target], the thing the command was listed
/// for (design D12).
final class RunNow extends CommandAction {
  /// Creates the action.
  const RunNow({required this.target, required this.run});

  /// An opaque key for what the command acts on; the search's highlight
  /// follows it, and it is never shown.
  final Object target;

  /// Runs the command. It completes with a notice for the person when the
  /// command did not do all it should (a theme that was applied but not
  /// stored), or with null.
  final Future<ShellLabel?> Function() run;
}

/// Offers a command's current action, or null when the command does not
/// apply now. It reads state with `ref.watch`, so the list follows it.
typedef CommandOffer = CommandAction? Function(Ref ref);

/// A command the search lists.
final class ShellCommand {
  /// Creates a command.
  const ShellCommand({
    required this.id,
    required this.label,
    required this.offer,
    this.synonyms,
  });

  /// The command's unique id across every module and the shell.
  final String id;

  /// The command's localised name.
  final ShellLabel label;

  /// Other words the search matches the command by.
  final ShellSynonyms? synonyms;

  /// The command's action now, or null when it does not apply.
  final CommandOffer offer;
}

/// One compiled-in module: where it registers, its pages and its commands
/// (design D9).
///
/// C8: there is one search and command field with one result panel; modules
/// add pages and commands to it, never a second search input or panel.
final class ShellModule {
  /// Creates a module.
  const ShellModule({
    required this.id,
    required this.area,
    this.pages = const [],
    this.commands = const [],
  });

  /// The module's unique id.
  final String id;

  /// The area the module registers into or declares.
  final AreaRef area;

  /// The module's pages, in order.
  final List<ShellPage> pages;

  /// The module's search commands.
  final List<ShellCommand> commands;
}

/// One area with registered modules: its pages, in registration order.
final class RegisteredArea {
  RegisteredArea._(this.ref, this.pages, this.commands);

  /// The area's definition.
  final AreaDefinition ref;

  /// Every page registered into the area; the first is its landing page.
  final List<ShellPage> pages;

  /// The commands of the modules registered into the area, in registration
  /// order. The search offers them only while the area is visible.
  final List<ShellCommand> commands;

  /// The area's id.
  String get id => ref.id;

  /// The area's landing page.
  ShellPage get landing => pages.first;

  /// The area's localised label.
  String label(AppLocalizations l10n) => switch (ref) {
    final BuiltInArea area => area.label(l10n),
    DeclaredArea(:final label) => label(l10n),
  };

  /// The area's icon.
  IconData get icon => switch (ref) {
    final BuiltInArea area => area.icon,
    DeclaredArea(:final icon) => icon,
  };

  /// The capability the area needs, or null for none.
  String? get capability => switch (ref) {
    BuiltInArea() => null,
    DeclaredArea(:final capability) => capability,
  };

  /// Whether the current grants allow [page].
  bool allows(ShellPage page, Set<String>? grants) =>
      (capability == null || (grants?.contains(capability) ?? false)) &&
      (page.capability == null || (grants?.contains(page.capability) ?? false));

  /// First usable page shown in the area's list.
  ShellPage? firstAllowed(Set<String>? grants) =>
      pages.where((page) => page.inSidebar && allows(page, grants)).firstOrNull;

  /// Whether the area sits at the rail's foot.
  bool get foot => switch (ref) {
    final BuiltInArea area => area.foot,
    DeclaredArea() => false,
  };
}

/// The addresses the shell owns, which no module page may claim.
const String shellRootPath = '/';

/// The path of the not-found branch.
const String notFoundPath = '/not-found';

/// Every area with a registered module, in rail order, and every command.
///
/// C2: declared areas sort after the built-in task areas and before the foot
/// ([BuiltInArea.admin], [BuiltInArea.settings]), in module registration
/// order; positions are not configurable, so modules cannot fight over them.
///
/// The constructor refuses, with a [StateError] that names the clash, before
/// any screen is built: repeated module, page or command ids; repeated page
/// paths; a page path that is not literal and canonical; a page on `/`,
/// `/not-found` or under `/not-found`; a declared area reusing a built-in or
/// declared id; a module naming an unknown area; and an area whose modules
/// bring no page. The page rule looks at every module of
/// the area together, after all are registered, so order does not matter.
final class AreaRegistry {
  /// Builds the registry from [modules] and the shell's own [shellCommands].
  AreaRegistry({
    required List<ShellModule> modules,
    List<ShellCommand> shellCommands = const [],
  }) : modules = List.unmodifiable(modules),
       shellCommands = List.unmodifiable(shellCommands) {
    final moduleIds = <String>{};
    final pageIds = <String, String>{};
    final paths = <String, String>{};
    final commandOwners = <String, String>{};
    final declared = <String, DeclaredArea>{};
    final builtInIds = {for (final area in BuiltInArea.values) area.id};
    final pagesByArea = <String, List<ShellPage>>{};
    final commandsByArea = <String, List<ShellCommand>>{};
    const shellOwner = 'the shell';
    for (final command in shellCommands) {
      if (commandOwners[command.id] case final owner?) {
        throw StateError(
          'Duplicate command id "${command.id}" from $owner and $shellOwner.',
        );
      }
      commandOwners[command.id] = shellOwner;
    }
    for (final module in modules) {
      if (!moduleIds.add(module.id)) {
        throw StateError('Duplicate module id "${module.id}".');
      }
      switch (module.area) {
        case final DeclaredArea area:
          if (builtInIds.contains(area.id) || declared.containsKey(area.id)) {
            throw StateError(
              'Module "${module.id}" declares area "${area.id}", '
              'whose id is already taken.',
            );
          }
          declared[area.id] = area;
        case BuiltInArea() || AreaById():
          break;
      }
    }
    for (final module in modules) {
      final id = module.area.id;
      if (!builtInIds.contains(id) && !declared.containsKey(id)) {
        throw StateError(
          'Module "${module.id}" registers into the unknown area "$id".',
        );
      }
      final pages = pagesByArea.putIfAbsent(id, () => []);
      final areaCommands = commandsByArea.putIfAbsent(id, () => []);
      for (final page in module.pages) {
        if (pageIds[page.id] case final owner?) {
          throw StateError(
            'Duplicate page id "${page.id}" in modules "$owner" and '
            '"${module.id}".',
          );
        }
        pageIds[page.id] = module.id;
        if (!_canonical(page.path)) {
          throw StateError(
            'Module "${module.id}" gives page "${page.id}" the path '
            '"${page.path}", which is not in canonical form: it must start '
            'with "/", and have no trailing "/", no empty segment, no query, '
            'no fragment, no route parameter, and read the same once parsed '
            'as a URI.',
          );
        }
        if (id == BuiltInArea.admin.id &&
            (page.capability == null ||
                !page.path.startsWith('/${BuiltInArea.admin.id}/'))) {
          throw StateError(
            'Admin page "${page.id}" must declare a capability '
            'and live under /admin/.',
          );
        }
        if (_reserved(page.path)) {
          throw StateError(
            'Module "${module.id}" claims the reserved path "${page.path}".',
          );
        }
        if (paths[page.path] case final owner?) {
          throw StateError(
            'Duplicate page path "${page.path}" in modules "$owner" and '
            '"${module.id}".',
          );
        }
        paths[page.path] = module.id;
        pages.add(page);
      }
      for (final command in module.commands) {
        if (commandOwners[command.id] case final owner?) {
          throw StateError(
            'Duplicate command id "${command.id}" from $owner and '
            'module "${module.id}".',
          );
        }
        commandOwners[command.id] = 'module "${module.id}"';
        areaCommands.add(command);
      }
    }
    for (final MapEntry(key: id, value: pages) in pagesByArea.entries) {
      if (pages.isEmpty) {
        throw StateError('Area "$id" has no page: its modules bring none.');
      }
    }
    final builtIns = [
      for (final area in BuiltInArea.values)
        if (pagesByArea.containsKey(area.id))
          RegisteredArea._(
            area,
            List.unmodifiable(pagesByArea[area.id]!),
            List.unmodifiable(commandsByArea[area.id]!),
          ),
    ];
    areas = List.unmodifiable([
      ...builtIns.where((area) => !area.foot),
      for (final area in declared.values)
        RegisteredArea._(
          area,
          List.unmodifiable(pagesByArea[area.id]!),
          List.unmodifiable(commandsByArea[area.id]!),
        ),
      ...builtIns.where((area) => area.foot),
    ]);
    commands = List.unmodifiable([
      ...shellCommands,
      for (final module in modules) ...module.commands,
    ]);
  }

  /// The modules, in registration order.
  final List<ShellModule> modules;

  /// Every area with a registered module, in rail order. The router's branch
  /// index of an area is its index here.
  late final List<RegisteredArea> areas;

  /// The shell's own commands, which belong to no area.
  final List<ShellCommand> shellCommands;

  /// The shell's commands, then every module's, in registration order.
  late final List<ShellCommand> commands;

  /// The area that holds [path], or null when no page has it.
  RegisteredArea? areaOf(String path) {
    for (final area in areas) {
      for (final page in area.pages) {
        if (page.path == path) return area;
      }
    }
    return null;
  }

  /// The page at exactly [path], or null.
  ShellPage? pageAt(String path) {
    for (final area in areas) {
      for (final page in area.pages) {
        if (page.path == path) return page;
      }
    }
    return null;
  }

  /// Whether [path] is a literal address written the one way the router
  /// matches it, so two spellings of one address (`/settings`, `/settings/`)
  /// never pass as two paths, and no route parameter (`/:name`) can match
  /// another page's address unseen. The path must also read the same once
  /// parsed as a URI, as the router parses it: `/sett%69ngs` is `/settings`.
  static bool _canonical(String path) =>
      path.startsWith('/') &&
      (path == '/' || !path.endsWith('/')) &&
      !path.contains('//') &&
      !path.contains('?') &&
      !path.contains('#') &&
      !path.contains(':') &&
      Uri.tryParse(path)?.path == path;

  static bool _reserved(String path) =>
      path == shellRootPath ||
      path == notFoundPath ||
      path.startsWith('$notFoundPath/');
}
