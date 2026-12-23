import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/sharing_policy.dart';
import '../logic/sharing_rules.dart';
import 'sharing_parts.dart';
import 'sharing_table.dart';
import 'sharing_words.dart';

/// The earlier versions and what each one changed.
final class SharingHistoryView extends ConsumerStatefulWidget {
  /// Creates the list.
  const SharingHistoryView(this.history, {required this.stacked, super.key});

  /// The listed versions.
  final SharingHistoryShown history;

  /// Whether the changes stand under the version and not beside it.
  final bool stacked;

  @override
  ConsumerState<SharingHistoryView> createState() => _SharingHistoryViewState();
}

class _SharingHistoryViewState extends ConsumerState<SharingHistoryView> {
  final _heading = FocusNode(skipTraversal: true);
  final _new = FocusNode(skipTraversal: true);
  final _retry = FocusNode();

  /// The first version of the part that Show more brought.
  int? _first;

  @override
  void initState() {
    super.initState();
    _focus(widget.history.failed ? _retry : _heading);
  }

  @override
  void didUpdateWidget(SharingHistoryView old) {
    super.didUpdateWidget(old);
    final before = old.history, after = widget.history;
    if (after.loading) return;
    if (after.versions.length > before.versions.length) {
      _first = before.versions.isEmpty ? null : before.versions.length;
      if (_first != null) _focus(_new);
      if (_first == null && before.failed) _focus(_heading);
    } else if (after.failed && !before.failed) {
      _focus(_retry);
    }
  }

  void _focus(FocusNode node) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !(node.context?.mounted ?? false)) return;
        node.requestFocus();
        Scrollable.ensureVisible(node.context!);
      });

  @override
  void dispose() {
    _heading.dispose();
    _new.dispose();
    _retry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final history = widget.history;
    final reader = ref.read(sharingHistoryProvider.notifier);
    final versions = history.versions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: SharingEnds(
            start: Focus(
              focusNode: _heading,
              child: Semantics(
                header: true,
                child: Text(l.sharingVersions, style: EmberType.uiHeading),
              ),
            ),
            end: SharingLink(l.sharingHideHistory, onPressed: reader.hide),
          ),
        ),
        if (versions.isNotEmpty)
          SharingPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, version) in versions.indexed)
                  _row(context, l, version, i),
              ],
            ),
          ),
        if (history.loading && !history.failed)
          versions.isEmpty
              ? SharingSkeleton(l.sharingVersionsLoading, rows: 2)
              : SharingLoadingLine(l.sharingVersionsLoading),
        if (history.failed)
          SharingBanner(
            tone: SharingTone.error,
            live: true,
            title: l.sharingVersionsFailed,
            action: l.requestTryAgain,
            actionFocus: _retry,
            run: reader.more,
          ),
        if (history.previous != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton(
              onPressed: reader.more,
              child: Text(l.sharingShowMore),
            ),
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    AppLocalizations l,
    SharingPolicyVersion version,
    int index,
  ) {
    final before = widget.history.before(index);
    final names = widget.history.names;
    final head = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.sharingVersion('${version.version}'),
          style: sharingStrong(context),
        ),
        Text(sharingTime(l, version.createdAt), style: sharingMuted(context)),
      ],
    );
    final imported = version.source == SharingPolicySource.imported;
    final changes = imported
        ? Text(
            l.sharingImported(
              version.rules.of(SharingKind.skills).level.label(l),
            ),
            style: sharingQuiet(context),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              if (before == null)
                Text(l.sharingFirst, style: sharingQuiet(context)),
              SharingChanges(
                sharingChanges(before?.rules, version.rules),
                names,
              ),
            ],
          );
    final first = index == _first;
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: index == widget.history.versions.length - 1
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: EmberColors.of(context).hairline),
              ),
            ),
      child: widget.stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [head, changes],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [
                SizedBox(width: 190, child: head),
                Expanded(child: changes),
              ],
            ),
    );
    return sharingArrived(
      first
          ? l.sharingMoreVersions(widget.history.versions.length - index)
          : null,
      Focus(
        focusNode: first ? _new : null,
        skipTraversal: true,
        canRequestFocus: first,
        child: MergeSemantics(child: row),
      ),
    );
  }
}
