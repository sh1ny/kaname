import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:material_ui/material_ui.dart';

/// A stateful widget that counts taps, to prove a subtree stays mounted.
class StateProbe extends StatefulWidget {
  /// Creates a probe.
  const StateProbe({super.key});

  @override
  State<StateProbe> createState() => StateProbeState();
}

/// The probe's state, compared by identity across layout changes.
class StateProbeState extends State<StateProbe> {
  /// How many times the probe was tapped.
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    key: const Key('probe.tap'),
    onTap: () => setState(() => taps++),
    child: Center(child: Text('probe $taps')),
  );
}

/// A test area, declared by a test module, whose page is at `/<id>`.
ShellModule testAreaModule(
  String id,
  String label, {
  WidgetBuilder? builder,
  String? capability,
}) => ShellModule(
  id: 'test.$id',
  area: DeclaredArea(
    id: id,
    label: (_) => label,
    icon: Icons.circle_outlined,
    capability: capability,
  ),
  pages: [
    ShellPage(
      id: id,
      path: '/$id',
      label: (_) => label,
      builder: builder ?? (_) => Center(child: Text('$label page')),
    ),
  ],
);

/// Settings plus a Home test area, registered first, whose page is a
/// [StateProbe]: two areas to switch between.
List<ShellModule> probeModules() => [
  testAreaModule('home', 'Home', builder: (_) => const StateProbe()),
  settingsModule,
];

/// Three test areas (Home, Personal, Organisation), then Settings: four
/// destinations in rail order.
List<ShellModule> fourAreaModules() => [
  testAreaModule('home', 'Home'),
  testAreaModule('personal', 'Personal'),
  testAreaModule('organisation', 'Organisation'),
  settingsModule,
];
