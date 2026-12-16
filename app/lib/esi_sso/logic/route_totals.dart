import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../access_control/logic/connected_access.dart';
import '../../admin/admin_paths.dart';
import '../data/call_log_client.dart';
import '../data/session_credential.dart';
import 'account.dart';
import 'call_log.dart';

/// The released totals for one protected Admin visit.
sealed class RouteTotalsState {
  const RouteTotalsState();
}

/// There is no confirmed totals grant for the visible page.
final class RouteTotalsHidden extends RouteTotalsState {
  const RouteTotalsHidden();
}

/// The current visit is waiting for its released window.
final class RouteTotalsLoading extends RouteTotalsState {
  const RouteTotalsLoading();
}

/// A confirmed release. An empty list does not explain why it is empty.
final class RouteTotalsReady extends RouteTotalsState {
  const RouteTotalsReady(this.rows);

  final List<EsiRouteCount> rows;
}

/// No usable release arrived for this visit.
final class RouteTotalsFailed extends RouteTotalsState {
  const RouteTotalsFailed({required this.busy});

  final bool busy;
}

typedef _TotalsVisit = ({
  CallLogAccess reader,
  AccessReady access,
  int membership,
});

final _totalsVisitProvider = Provider<_TotalsVisit?>((ref) {
  if (!ref.watch(
        connectedAccessVisibilityProvider.select(
          (path) => path == routeTotalsPath,
        ),
      ) ||
      ref.watch(membershipReadSuspendedProvider)) {
    return null;
  }
  final reader = ref.watch(callLogAccessProvider);
  final access = ref.watch(connectedAccessProvider);
  if (reader == null ||
      access is! AccessReady ||
      !access.allows(esiRouteTotalsPermission)) {
    return null;
  }
  return (
    reader: reader,
    access: access,
    membership: ref.watch(membershipEpochProvider),
  );
});

/// Reads only the server's released totals, independently of private history.
final routeTotalsProvider =
    NotifierProvider<RouteTotalsNotifier, RouteTotalsState>(
      RouteTotalsNotifier.new,
    );

/// Drops both displayed rows and outstanding replies when admission changes.
final class RouteTotalsNotifier extends Notifier<RouteTotalsState> {
  int _request = 0;

  @override
  RouteTotalsState build() {
    final request = ++_request;
    final visit = ref.watch(_totalsVisitProvider);
    if (visit == null) return const RouteTotalsHidden();
    scheduleMicrotask(() {
      if (_current(visit, request)) unawaited(_read(visit, request));
    });
    return const RouteTotalsLoading();
  }

  /// Retries one failed read, without changing its release filters.
  Future<void> retry() async {
    final visit = ref.read(_totalsVisitProvider);
    if (visit == null || state is! RouteTotalsFailed) return;
    final request = ++_request;
    state = const RouteTotalsLoading();
    await _read(visit, request);
  }

  bool _current(_TotalsVisit visit, int request) =>
      ref.mounted &&
      _request == request &&
      ref.read(_totalsVisitProvider) == visit;

  Future<void> _read(_TotalsVisit visit, int request) async {
    EsiRouteCountPage? page;
    var checkSession = false;
    try {
      page = await visit.reader.totals();
    } on ServerpodClientHttpException catch (error) {
      checkSession =
          sessionRefusalOf(error.statusCode) == SessionRefusal.checkSession;
    } on Object {
      // Do not display transport diagnostics on the protected page.
    }
    if (!_current(visit, request)) return;
    if (page?.status == 'denied') {
      ref.read(connectedAccessProvider.notifier).refuse(visit.access);
      return;
    }
    state = switch (page) {
      EsiRouteCountPage(status: 'ok', :final rows) => RouteTotalsReady(rows),
      _ => RouteTotalsFailed(busy: page?.status == 'busy'),
    };
    if (checkSession) {
      if (ref.read(connectedAccountSessionProvider) case final session?) {
        unawaited(ref.read(accountProvider.notifier).checkSession(session));
      }
    }
  }
}
