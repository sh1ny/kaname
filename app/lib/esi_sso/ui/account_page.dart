import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../logic/account.dart';
import '../logic/account_actions.dart';
import '../logic/account_destination.dart';
import '../logic/character_access.dart';
import '../logic/member_roster.dart';
import '../logic/session_platform.dart';
import '../logic/sign_in.dart';
import 'account_access.dart';
import 'account_actions.dart';
import 'account_character_card.dart';
import 'character_details.dart';
import 'character_unlink_dialog.dart';
import 'gate_page.dart';
import 'member_roster_panel.dart';
import 'sessions_section.dart';
import 'sign_in_keys.dart';

/// The branch stays mounted offstage. The private page must not.
final class AccountPage extends StatelessWidget {
  const AccountPage({super.key});
  @override
  Widget build(BuildContext context) {
    final delegate = GoRouter.of(context).routerDelegate;
    return ListenableBuilder(
      listenable: delegate,
      builder: (context, _) {
        final uri = delegate.currentConfiguration.uri;
        return uri.path != accountPath
            ? const SizedBox.shrink()
            : _AccountVisit(devices: uri.fragment == 'devices');
      },
    );
  }
}

final class _AccountVisit extends ConsumerWidget {
  const _AccountVisit({required this.devices});
  final bool devices;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer = ref.watch(connectedAccountBindingProvider);
    if (viewer == null) return const SizedBox.shrink();
    final side = MediaQuery.sizeOf(context).width < 600
        ? EmberSpace.lg
        : EmberSpace.xxl;
    return LayoutBuilder(
      builder: (context, constraints) {
        final end = max(side, constraints.maxWidth - side - 1120);
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsetsDirectional.fromSTEB(side, 32, end, 0),
              sliver: AccountCharacters(
                key: ObjectKey(viewer),
                addressed: devices,
              ),
            ),
            SliverPadding(
              padding: EdgeInsetsDirectional.fromSTEB(
                side,
                0,
                end,
                EmberSpace.xxl,
              ),
              sliver: SliverToBoxAdapter(
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: SessionsSection(addressed: devices),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The character section owns focus, transient navigation and the extra pages.
final class AccountCharacters extends ConsumerStatefulWidget {
  const AccountCharacters({super.key, this.addressed = false});

  /// The devices section takes the opening focus instead of the title.
  final bool addressed;
  @override
  ConsumerState<AccountCharacters> createState() => _AccountCharactersState();
}

final class _AccountCharactersState extends ConsumerState<AccountCharacters> {
  final _heading = FocusNode(skipTraversal: true);
  final _notice = FocusNode(skipTraversal: true);
  final _more = FocusNode();
  final _code = TextEditingController();
  final _firstNew = GlobalKey();
  int? _newRow;
  Timer? _timer;
  bool _announce = false;
  bool _unsupported = false;
  MemberRosterNotifier? _reader;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _consume();
    });
  }

  @override
  void dispose() {
    final reader = _reader;
    if (reader != null) scheduleMicrotask(reader.leave);
    _heading.dispose();
    _notice.dispose();
    _more.dispose();
    _code.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _consume() {
    final request = ref.read(accountDestinationProvider.notifier).take();
    if (request != null) {
      unawaited(_open(request.character, renew: request.renew));
    }
  }

  Future<void> _open(MemberCharacter item, {bool renew = false}) async {
    await showCharacterDetails(
      context,
      item,
      registration: ref.read(registrationFocusProvider),
      renew: renew,
    );
    if (mounted) _heading.requestFocus();
  }

  void _focus(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || node.context == null) return;
      node.requestFocus();
      unawaited(Scrollable.ensureVisible(node.context!, alignment: 0.2));
    });
  }

  void _changed(MemberRosterState? previous, MemberRosterState next) {
    _timer?.cancel();
    _timer = null;
    _announce = false;
    if (next is MemberRosterLoading) {
      _loading();
      return;
    }
    if (next is! MemberRosterReady) return;
    if (next.replaced && previous is MemberRosterReady && !previous.replaced) {
      _newRow = null;
      _focus(_notice);
      return;
    }
    if (previous is MemberRosterReady &&
        (previous.loading || previous.rebuilding) &&
        !next.loading &&
        !next.rebuilding) {
      if (next.stale || next.moreFailed) {
        _focus(_more);
        return;
      }
      if (previous.page.characters.length < next.page.characters.length) {
        _newRow = previous.page.characters.length;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final child = _firstNew.currentContext;
          if (!mounted || child == null) return;
          final focus = Focus.maybeOf(child);
          focus?.requestFocus();
          unawaited(Scrollable.ensureVisible(child, alignment: 0.1));
        });
      }
    }
  }

  void _loading() {
    _timer ??= Timer(const Duration(seconds: 1), () {
      if (mounted) setState(() => _announce = true);
    });
  }

  Future<void> _retry() async {
    await _reader!.refresh();
    if (mounted && ref.read(memberRosterProvider) is MemberRosterReady) {
      _focus(_heading);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    if (account.connected == null) return const SliverToBoxAdapter();
    final state = ref.watch(memberRosterProvider);
    _reader = ref.read(memberRosterProvider.notifier);
    final legacy = !account.connected!.pilot.orderedAccount;
    final registration = ref.watch(registrationFocusProvider);
    final ready = state is MemberRosterReady ? state : null;
    final batch = ready?.ordered;
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    final idle = account is AccountIdle;
    ref.listen(accountDestinationProvider, (_, next) {
      if (next != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _consume();
        });
      }
    });
    ref.listen(memberRosterProvider, _changed);
    if (legacy) {
      ref.listen(characterAccessProvider, (_, view) {
        if (!_unsupported && view.result == AccessResult.unsupported) {
          setState(() => _unsupported = true);
        }
      });
    }
    ref.listen(accountProvider, (_, next) {
      if (next is AccountIdle) _code.clear();
    });
    if (state is MemberRosterLoading) _loading();
    final busy = ref.watch(signInProvider);
    final tracked = busy.attempt;
    final writing = busy.starting || tracked != null;
    final web = ref.watch(webSessionPlatformProvider) != null;
    final notifier = ref.read(accountProvider.notifier);
    final complete = batch?.next == null;
    final count = batch?.characters.length ?? 0;
    final total = batch?.total ?? 0;
    final progress = complete
        ? l.accountComplete('$total')
        : l.accountProgress('$count', '$total');
    final missing =
        batch != null && batch.characters.every((r) => r.reading == null);
    final policy = batch?.characters
        .map((row) => row.reading?.policy)
        .nonNulls
        .firstOrNull;
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: EmberSpace.lg,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: EmberSpace.md,
                runSpacing: EmberSpace.md,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Focus(
                        focusNode: _heading,
                        autofocus: !widget.addressed,
                        child: Semantics(
                          key: const ValueKey('account-heading'),
                          header: true,
                          child: Text(
                            l.accountTitle,
                            style: EmberType.headline.copyWith(color: c.ink),
                          ),
                        ),
                      ),
                      if (ready != null)
                        Text(
                          total == 1 ? l.accountOne : l.accountIntro,
                          style: EmberType.body.copyWith(color: c.inkSecondary),
                        ),
                    ],
                  ),
                  if (ready != null && idle)
                    OutlinedButton.icon(
                      key: SignInKeys.addCharacter,
                      icon: const Icon(Icons.add),
                      label: Text(l.accountAdd),
                      onPressed: writing
                          ? null
                          : () => showAccountAdd(context, ref),
                    ),
                ],
              ),
              if (account case AccountBrowser(attempt: final attempt)
                  when attempt.linking) ...[
                Text(l.esiRosterLinkInstruction),
                if (account.notice != AccountNotice.none)
                  AccountNoticeLine(account.notice, browser: true),
                Wrap(
                  children: [
                    FilledButton(
                      onPressed: () => launchUrl(
                        attempt.url,
                        mode: LaunchMode.externalApplication,
                      ),
                      child: Text(l.esiOpenBrowser),
                    ),
                    TextButton(
                      onPressed: notifier.cancel,
                      child: Text(l.esiCancel),
                    ),
                  ],
                ),
                if (!kIsWeb)
                  TextField(
                    controller: _code,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: l.esiCompletionCode),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(
                    onPressed: () => notifier.complete(
                      code: kIsWeb ? null : _code.text.trim(),
                    ),
                    child: Text(l.esiRosterFinishLink),
                  ),
                ),
              ],
              if (web && tracked != null && ready != null && idle)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    tracked.shown ? l.menuAddBusy : l.accountCancelledApproval,
                  ),
                ),
              if (web &&
                  tracked != null &&
                  tracked.shown &&
                  tracked.onPermission == null)
                WaitingNote(
                  onOpen: () => ref
                      .read(windowOpenerProvider)
                      .open()
                      ?.navigate(tracked.attempt.url),
                  onCancel: ref.read(signInProvider.notifier).cancel,
                ),
              if (account
                  case AccountIdle(
                    rosterAction: true,
                    unknownLink: false,
                    addition: null,
                    :final notice,
                  )
                  when notice != AccountNotice.none)
                AccountNoticeLine(notice, browser: false),
              if (account case AccountIdle(unconfirmedRemoval: final effect?))
                UnconfirmedRemoval(effect),
              if (legacy) ...[
                if (ready != null) ...[
                  Text(l.accountLegacy),
                  Text(
                    _unsupported
                        ? l.accountUpgrade
                        : '${l.accountUpgrade} ${l.accountUseDetails}',
                  ),
                  Text(l.accountLegacyTotal('${ready.page.characters.length}')),
                ],
                MemberRosterPanel(
                  canEdit: idle && !writing,
                  registration: registration,
                ),
              ] else if (state is MemberRosterLoading)
                Semantics(
                  liveRegion: true,
                  label: _announce ? l.accountLoading : null,
                  child: Container(height: 116, color: c.panel),
                )
              else if (state is MemberRosterFailed) ...[
                Semantics(liveRegion: true, child: Text(l.accountFailed)),
                if (account is AccountIdle &&
                    !account.rosterAction &&
                    account.unconfirmedRemoval == null &&
                    account.removed == null &&
                    ref.watch(accountMessagesProvider) == null)
                  Text(l.accountUnchanged),
                _retryButton(l),
              ] else if (ready != null && batch != null) ...[
                if (ready.replaced)
                  Focus(
                    focusNode: _notice,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(l.accountMoved),
                    ),
                  ),
                if (ready.stale)
                  Semantics(
                    liveRegion: true,
                    child: Text(l.accountRestartFailed),
                  ),
                if (missing) ...[
                  Semantics(liveRegion: true, child: Text(l.accountNoFacts)),
                  _retryButton(l),
                ] else if (policy == 'unavailable')
                  Text('${l.characterSoloRules} ${l.accountRules}')
                else if (policy == 'disabled')
                  Text(l.characterDisabled),
              ],
            ],
          ),
        ),
        if (!legacy && ready != null && batch != null)
          SliverPadding(
            padding: const EdgeInsets.only(top: EmberSpace.lg),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final columns =
                    ((constraints.crossAxisExtent + gap) / (260 + gap))
                        .floor()
                        .clamp(1, 4);
                return SliverList.builder(
                  itemCount: (count + columns - 1) ~/ columns,
                  itemBuilder: (context, row) => Padding(
                    padding: EdgeInsets.only(top: row == 0 ? 0 : gap),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: gap,
                      children: [
                        for (
                          var i = row * columns;
                          i < (row + 1) * columns;
                          i++
                        )
                          if (i < count)
                            Expanded(
                              key: ValueKey(batch.characters[i].characterId),
                              child: AccountCharacterCard(
                                item: batch.characters[i],
                                role: ready.page.characters[i],
                                view: ready,
                                showFailure: !missing,
                                entry: i == _newRow ? _firstNew : null,
                              ),
                            )
                          else
                            const Spacer(),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: EmberSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: EmberSpace.lg,
              children: [
                if (!legacy && ready != null && batch != null) ...[
                  if (ready.moreFailed)
                    Semantics(
                      liveRegion: true,
                      child: Text(l.accountPageFailed),
                    ),
                  if (total > 50 || ready.stale)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: EmberSpace.md,
                      children: [
                        if (!ready.stale)
                          Semantics(
                            liveRegion: true,
                            label: ready.rebuilding
                                ? l.accountRestarting
                                : _newRow != null
                                ? l.accountAppended(progress)
                                : progress,
                            excludeSemantics: true,
                            child: Text(progress),
                          ),
                        if (!complete || ready.stale)
                          OutlinedButton(
                            focusNode: _more,
                            onPressed: () => _reader!.next(),
                            child: Text(
                              ready.stale || ready.moreFailed
                                  ? l.sessionsTry
                                  : ready.loading || ready.rebuilding
                                  ? l.accountPending
                                  : l.sessionsMore,
                            ),
                          ),
                      ],
                    ),
                ],
                const AccountAccess(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _retryButton(AppLocalizations l) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: OutlinedButton(onPressed: _retry, child: Text(l.sessionsTry)),
  );
}
