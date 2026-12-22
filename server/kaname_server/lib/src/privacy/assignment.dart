part of 'privacy_scope.dart';

/// An admission the capability gate issued for one operation (design D9).
///
/// Only the gate's permit implements it; its account is the live signer's
/// Kaname account, never a claimed target.
abstract interface class AssignmentPermit {
  /// The Kaname account of the signing session.
  int get accountId;
}

/// What an assignment reply may show its reader (design D9).
enum AssignmentAuthority {
  /// A delegated manager of the selected group.
  manager,

  /// An access administrator.
  administrator,
}

/// What a command's reference may do, once opened.
typedef AssignmentIntent = ({
  bool admin,
  int group,
  GroupRole role,
  bool add,
  String reference,
});

/// The character an Add, Check or Remove names, from an opened selection.
///
/// Only [AssignmentCommand.run] makes one, after the selection opened under
/// the session's reference key.
final class AssignmentTarget {
  const AssignmentTarget._({
    required this.row,
    required this.account,
    required this.character,
    required this.proof,
    required this.legacy,
  });

  /// The identity row (Add, Check) or the assignment row (Remove).
  final int row;

  /// The account the selection named.
  final int account;

  /// The character's EVE number, for an Add or Check selection.
  final int? character;

  /// The sealed ownership generation, membership revision and name digest.
  final String? proof;

  /// Whether the selection predates the membership revision (design D13).
  ///
  /// Such a selection finds an existing assignment and nothing else.
  final bool legacy;
}

/// An opaque key bound to one live session, for sealing controls,
/// selections and cursors (design D8).
///
/// It has no public member. [AssignmentAdmission.reference] makes one from
/// the per-session secret, and [AssignmentCommand.run] and [AssignmentScope]
/// are the only code that uses it.
final class ReferenceContext {
  ReferenceContext._(this._session, ByteData bytes)
    : _key = SecretKey(Uint8List.sublistView(bytes)),
      _digest = Hmac(
        sha256,
        Hmac(
          sha256,
          Uint8List.sublistView(bytes),
        ).convert(utf8.encode('group-digest-v1')).bytes,
      );

  static final _cipher = AesGcm.with256bits();
  final int _session;
  final SecretKey _key;
  final Hmac _digest;

  List<int> _scope(String purpose) => utf8.encode('1:$_session:$purpose');

  Future<String> _seal(String purpose, String fields) async {
    final box = await _cipher.encrypt(
      utf8.encode(fields),
      secretKey: _key,
      aad: _scope(purpose),
    );
    return base64UrlEncode(box.concatenation());
  }

  Future<String?> _open(String purpose, String encoded) async {
    if (encoded.length > 1024) return null;
    try {
      final bytes = base64Url.decode(encoded);
      final nonce = _cipher.nonceLength;
      final mac = _cipher.macAlgorithm.macLength;
      if (bytes.length <= nonce + mac || base64UrlEncode(bytes) != encoded) {
        return null;
      }
      return utf8.decode(
        await _cipher.decrypt(
          SecretBox.fromConcatenation(
            bytes,
            nonceLength: nonce,
            macLength: mac,
            copy: false,
          ),
          secretKey: _key,
          aad: _scope(purpose),
        ),
      );
    } on FormatException {
      return null;
    } on SecretBoxAuthenticationError {
      return null;
    }
  }

  String _digestOf(String purpose) =>
      _digest.convert(_scope(purpose)).toString();
}

/// The preliminary reference admission of an assignment operation.
abstract final class AssignmentAdmission {
  /// Finds or creates the exact live session's reference key.
  ///
  /// [permit] is the gate's admission for this operation, held by the caller
  /// inside [tx]. A concurrent insert can win after the first statement's
  /// snapshot, so the row is read back under read committed. Throws a
  /// [FormatException] when the session ended.
  static Future<ReferenceContext> reference(
    Session session,
    Transaction tx,
    AssignmentPermit permit,
  ) async {
    final id = int.parse(session.authenticated!.authId);
    Future<GroupSessionRow?> read() => GroupSessionRow.db.findFirstRow(
      session,
      transaction: tx,
      where: (t) => t.sessionId.equals(id),
    );
    var row = await read();
    if (row == null) {
      final key = await ReferenceContext._cipher.newSecretKey();
      await session.db.unsafeExecute(
        '''
        INSERT INTO access_group_session ("sessionId", secret)
        VALUES (@id, decode(@secret, 'base64'))
        ON CONFLICT ("sessionId") DO NOTHING
      ''',
        parameters: QueryParameters.named({
          'id': id,
          'secret': base64Encode(await key.extractBytes()),
        }),
        transaction: tx,
      );
      row = await read();
    }
    if (row == null) throw const FormatException('Session ended');
    return ReferenceContext._(id, row.secret);
  }
}

/// What the viewer's role may see of an assignment reply (design D9).
///
/// Made only with an admission's permit. It offers the fields the
/// `groups-and-capabilities` requirements give each role and no others: a
/// manager gets names, portraits, positions among equal names, own-row flags,
/// controls and the member count; an administrator also gets the main, member
/// state, eligibility and the manager or active-administrator count. There is
/// no accessor for affiliation, account numbers or a whole-query total.
final class AssignmentScope {
  AssignmentScope._(this.account, this.authority, this._context);

  /// The viewer's account.
  final int account;

  /// The role the replies are built for.
  final AssignmentAuthority authority;

  final ReferenceContext _context;

  bool get _admin => authority == AssignmentAuthority.administrator;

  /// Seals [fields] under [purpose] for this session.
  Future<String> seal(String purpose, String fields) =>
      _context._seal(purpose, fields);

  /// Opens a reference sealed under [purpose] for this session.
  Future<String?> open(String purpose, String encoded) =>
      _context._open(purpose, encoded);

  /// A stable, session-private identifier. Never accepted as a command.
  String digest(String purpose) => _context._digestOf(purpose);

  /// Reads the command revision in the same snapshot as the displayed data.
  Future<String> revision(Session session, Transaction tx) async {
    final row = await session.db.unsafeQuery(
      'SELECT revision FROM access_group_session WHERE "sessionId"=@session',
      parameters: QueryParameters.named({'session': _context._session}),
      transaction: tx,
    );
    return row.single.single.toString();
  }

  /// Builds the reply parts a command shows next to its outcome, inside the
  /// command's own transaction (design D8).
  ///
  /// [build] reads through [open] and makes its values with this scope's
  /// builders. This is the only way to make an [AssignmentProjection], which
  /// is tied to this scope: [Delivery.assignment] releases it for this scope
  /// and no other. Throws a [StateError] when [open] is closed.
  Future<AssignmentProjection> project(
    Opener open,
    Future<({AccessStatus status, GroupPerson? person, AccessGroup? group})>
    Function(Opener open)
    build,
  ) async {
    open._check();
    final built = await build(open);
    return AssignmentProjection._(
      this,
      built.status,
      built.person,
      built.group,
    );
  }

  /// One search hit; the account facts go only to an administrator.
  GroupMatch match({
    required String name,
    required String portrait,
    required bool assigned,
    String? selection,
    String? main,
    bool? isMain,
    MemberState? state,
    int? position,
    int? equalNames,
  }) => GroupMatch(
    name: name,
    portrait: portrait,
    assigned: assigned,
    selection: selection,
    main: _admin ? main : null,
    isMain: _admin ? isMain : null,
    state: _admin ? state : null,
    position: _admin ? position : null,
    equalNames: _admin ? equalNames : null,
  );

  /// One displayed assignment; the account facts go only to an administrator.
  GroupPerson person({
    required String key,
    required bool own,
    required String? name,
    required String? portrait,
    required int? position,
    required int? equalNames,
    required String remove,
    MemberState? state,
    bool? eligible,
  }) => GroupPerson(
    key: key,
    own: own,
    name: name,
    portrait: portrait,
    position: position,
    equalNames: equalNames,
    account: _admin && state != null && eligible != null
        ? GroupAccount(state: state, eligible: eligible)
        : null,
    remove: remove,
  );

  /// One group row or receipt; only an administrator sees the grants and the
  /// manager or active-administrator count.
  AccessGroup group({
    required String id,
    required String label,
    required bool isProtected,
    required int memberCount,
    List<String>? grants,
    int? managerCount,
    int? activeAdmins,
  }) => AccessGroup(
    id: id,
    label: label,
    isProtected: isProtected,
    memberCount: memberCount,
    grants: _admin ? grants : null,
    managerCount: _admin ? managerCount : null,
    activeAdmins: _admin ? activeAdmins : null,
  );
}

/// The parts of a mutation reply that come from the command's own snapshot
/// (design D8): the pinned person and the committed group receipt.
///
/// Only [AssignmentScope.project] makes one. It holds no accessor: its
/// values leave only through [Delivery.assignment].
final class AssignmentProjection {
  AssignmentProjection._(this._scope, this.status, this._person, this._group);

  final AssignmentScope _scope;
  final GroupPerson? _person;
  final AccessGroup? _group;

  /// The status the projection's read came to.
  final AccessStatus status;

  /// Whether the projection found the pinned person.
  bool get foundPerson => _person != null;
}

/// How an assignment run ended, with the scope that built its values.
///
/// The caller delivers it after the transaction: [Delivery.assignment] with
/// [scope], [outcome] and [reply].
final class AssignmentEnded<M> {
  AssignmentEnded._(this.scope, RunEnd<M> end)
    : outcome = end.value,
      committed = end is Committed<M>,
      reply = end is Committed<M> ? end.reply : null;

  /// The scope the run's values were built with.
  final AssignmentScope scope;

  /// The outcome the run reached.
  final M outcome;

  /// Whether the run kept its writes; an abort rolled them back.
  final bool committed;

  /// The projection the run built, when it asked for one.
  final AssignmentProjection? reply;
}

/// Makes the [AssignmentScope] of one admission.
abstract final class AssignmentScopes {
  /// The scope for [permit]'s holder reading as [authority].
  static AssignmentScope forAssignment(
    AssignmentPermit permit,
    AssignmentAuthority authority,
    ReferenceContext context,
  ) => AssignmentScope._(permit.accountId, authority, context);
}

/// Why [AssignmentCommand.run] did not reach the callback.
enum AssignmentRefusal {
  /// The selection did not open under the session's key.
  undecodable,

  /// The locks found the acting session gone.
  lockedOut,
}

/// What [AssignmentCommand.run] came to.
sealed class AssignmentRun<A> {
  const AssignmentRun._();
}

/// The command stopped before the callback.
final class AssignmentRefused<A> extends AssignmentRun<A> {
  const AssignmentRefused._(this.refusal) : super._();

  /// Why it stopped.
  final AssignmentRefusal refusal;
}

/// The command ran its admission; [admitted] is the admission's result.
final class AssignmentRan<A> extends AssignmentRun<A> {
  const AssignmentRan._(this.admitted, {required this.wrote}) : super._();

  /// The admission's result.
  final A admitted;

  /// Whether the run passed its [Opener.beginWrite] mark, so a failure of
  /// the commit that follows is "not confirmed", not "unavailable".
  final bool wrote;
}

/// The one sequence an assignment command runs (design D8).
abstract final class AssignmentCommand {
  /// Runs a command inside the caller's [transaction].
  ///
  /// [lock] gets an [Opener] on that transaction, which it uses only until it
  /// returns. [permit] is the preliminary reference admission. In order, this
  /// 1. opens [selection] with [context], when there is one;
  /// 2. calls [lock], which takes the existing locks in today's order:
  ///    the character, the accounts, then the acting session and the group.
  ///    It returns what it locked, or `null` when the acting session is gone;
  /// 3. calls [admit], which repeats the authoritative admission under those
  ///    locks and calls the function it is given with the fresh permit and
  ///    whether it was the administrator capability;
  /// 4. only then builds the [AssignmentScope] and calls [run] with an
  ///    [Opener], in a savepoint of the transaction.
  ///
  /// [run] ends with [commit] or [abort]. An abort rolls the run's writes
  /// back; either way the outcome is released through [AssignmentEnded].
  /// A fault inside [run] rolls the savepoint back and is thrown as an
  /// [InternalRunFailed] that says whether [Opener.beginWrite] was reached.
  ///
  /// If the delegation or session is revoked while the command waited for
  /// its locks, step 3 refuses and [run] is never called.
  static Future<AssignmentRun<A>> run<A, L, M, P extends AssignmentPermit>({
    required Session session,
    required Transaction transaction,
    required P permit,
    required ReferenceContext context,
    required AssignmentIntent? selection,
    required Future<L?> Function(Opener open, AssignmentTarget? target) lock,
    required Future<A> Function(
      Future<AssignmentEnded<M>> Function(P permit, bool admin) run,
    )
    admit,
    required Future<RunEnd<M>> Function(
      Opener open,
      P permit,
      AssignmentScope scope,
      AssignmentTarget? target,
      L locked,
    )
    run,
  }) async {
    final target = selection == null ? null : await _decode(context, selection);
    if (selection != null && target == null) {
      return const AssignmentRefused._(AssignmentRefusal.undecodable);
    }
    final locked = await _locking(session, transaction, lock, target);
    if (locked == null) {
      return const AssignmentRefused._(AssignmentRefusal.lockedOut);
    }
    var wrote = false;
    Future<AssignmentEnded<M>> body(P fresh, bool admin) async {
      final scope = AssignmentScopes.forAssignment(
        fresh,
        admin ? AssignmentAuthority.administrator : AssignmentAuthority.manager,
        context,
      );
      final open = Opener._(session, transaction);
      final savepoint = await transaction.createSavepoint();
      try {
        final end = await run(open, fresh, scope, target, locked);
        wrote = open._wrote;
        if (end is Aborted<M>) {
          await savepoint.rollback();
        } else {
          await savepoint.release();
        }
        return AssignmentEnded._(scope, end);
      } on Object catch (error) {
        wrote = open._wrote;
        session.log(
          'assignment command: run failed '
          '(${_category(error).name}, ${error.runtimeType})',
          level: LogLevel.warning,
        );
        // The run's writes go even when the caller catches the fault and
        // commits; a database fault also leaves the transaction usable. A
        // failed rollback still reports whether the write had begun, and the
        // fault ends the caller's transaction.
        try {
          await savepoint.rollback();
        } on Object catch (rollback) {
          session.log(
            'assignment command: rollback failed '
            '(${_category(rollback).name}, ${rollback.runtimeType})',
            level: LogLevel.warning,
          );
        }
        throw InternalRunFailed(afterWrite: wrote);
      } finally {
        open._close();
      }
    }

    final admitted = await admit(body);
    return AssignmentRan._(admitted, wrote: wrote);
  }

  static Future<L?> _locking<L>(
    Session session,
    Transaction transaction,
    Future<L?> Function(Opener open, AssignmentTarget? target) lock,
    AssignmentTarget? target,
  ) async {
    final open = Opener._(session, transaction);
    try {
      return await lock(open, target);
    } finally {
      open._close();
    }
  }

  /// The character number a selection names, before any lock is taken.
  ///
  /// Locks are taken on the character the selection names, so the caller's
  /// [AssignmentCommand.run] `lock` hook reads it from the target.
  static Future<AssignmentTarget?> _decode(
    ReferenceContext context,
    AssignmentIntent intent,
  ) async {
    final scope = '${intent.admin}:${intent.group}:${intent.role.name}';
    if (!intent.add) {
      final text = await context._open('remove:$scope', intent.reference);
      return switch (text?.split(':')) {
        [final row, final account] => AssignmentTarget._(
          row: int.parse(row),
          account: int.parse(account),
          character: null,
          proof: null,
          legacy: false,
        ),
        _ => null,
      };
    }
    final current = await context._open('add.v2:$scope', intent.reference);
    if (current != null) {
      return switch (current.split(':')) {
        [
          final identity,
          final account,
          final character,
          final owner,
          final revision,
          final hash,
        ] =>
          AssignmentTarget._(
            row: int.parse(identity),
            account: int.parse(account),
            character: int.parse(character),
            proof: '$owner:$revision:$hash',
            legacy: false,
          ),
        _ => null,
      };
    }
    // A selection from before the membership revision opens only far enough
    // to find an existing assignment; its old revision is never compared.
    final old = await context._open('add:$scope', intent.reference);
    return switch (old?.split(':')) {
      [final identity, final account, final character, _, _, _] =>
        AssignmentTarget._(
          row: int.parse(identity),
          account: int.parse(account),
          character: int.parse(character),
          proof: null,
          legacy: true,
        ),
      _ => null,
    };
  }
}

/// Seals a new Add selection (design D13).
///
/// [fields] are the identity, account, character, ownership generation,
/// membership revision and name digest. The `add.v2:` purpose says the
/// selection holds a membership revision.
extension AssignmentSelections on AssignmentScope {
  /// Seals an Add selection for [role] in [group].
  Future<String> sealAdd({
    required bool admin,
    required int group,
    required GroupRole role,
    required String fields,
  }) => seal('add.v2:$admin:$group:${role.name}', fields);
}
