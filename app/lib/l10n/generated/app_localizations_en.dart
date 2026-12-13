// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Kaname';

  @override
  String get navSettings => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get primaryNavigation => 'Main navigation';

  @override
  String get emptySlotBody => 'Nothing here yet.';

  @override
  String get sidebarEmpty => 'No sections yet.';

  @override
  String get sidebarOpen => 'Open sidebar';

  @override
  String get sidebarClose => 'Close sidebar';

  @override
  String get inspectorTitle => 'Inspector';

  @override
  String get inspectorOpen => 'Open inspector';

  @override
  String get inspectorClose => 'Close inspector';

  @override
  String get inspectorEmpty => 'Nothing to inspect yet.';

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String get notFoundBody => 'There is nothing at this address.';

  @override
  String get notFoundHome => 'Go to the start page';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsServer => 'Server';

  @override
  String get settingsAbout => 'About';

  @override
  String get themeChoiceLabel => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeNotSaved => 'Your theme choice was not saved.';

  @override
  String get serverStatusConnected => 'Server connected';

  @override
  String get serverStatusDegraded => 'Server connected with a dependency down';

  @override
  String get serverStatusChecking => 'Checking server';

  @override
  String get serverStatusUnreachable => 'Server unreachable';

  @override
  String get serverStatusNotConfigured => 'No server configured';

  @override
  String get serverStatusInvalid => 'Server address invalid';

  @override
  String get serverInvalidBody => 'The configured server address is invalid.';

  @override
  String get serverUnreachableBody => 'The server could not be reached.';

  @override
  String get serverVersionLabel => 'Version';

  @override
  String get serverPostgresLabel => 'Postgres';

  @override
  String get serverRedisLabel => 'Redis';

  @override
  String get serverDependencyUp => 'Up';

  @override
  String get serverDependencyDown => 'Down';

  @override
  String get serverCheckAgain => 'Check again';

  @override
  String get serverChecking => 'Checking…';

  @override
  String get aboutVersionLabel => 'Version';

  @override
  String get aboutLicences => 'Licences';

  @override
  String get aboutLicencesOpen => 'View licences';

  @override
  String get searchLabel => 'Search';

  @override
  String get searchPlaceholder => 'Search types and systems';

  @override
  String get searchOpen => 'Open search';

  @override
  String get searchClose => 'Close search';

  @override
  String get searchResults => 'Search results';

  @override
  String searchResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
      zero: 'No results',
    );
    return '$_temp0';
  }

  @override
  String get searchNoMatches => 'No matches';

  @override
  String get searchMoreMatches =>
      'More matches exist. Type more to narrow them.';

  @override
  String get searchKindType => 'Type';

  @override
  String get searchKindSolarSystem => 'Solar system';

  @override
  String searchUnnamed(int id) {
    return 'Record $id';
  }

  @override
  String get searchNotLoaded => 'Static data not loaded yet';

  @override
  String get searchReasonStarting =>
      'Starting up. Static data will load in a moment.';

  @override
  String get searchReasonDownloading => 'Static data is downloading.';

  @override
  String get searchReasonNoServer => 'No server is configured.';

  @override
  String get searchReasonUnreachable => 'The server could not be reached.';

  @override
  String get searchReasonServerHasNoBundle =>
      'The server has no static data yet.';

  @override
  String get searchReasonRefused =>
      'The downloaded static data could not be used.';

  @override
  String get searchReasonAppUpdate =>
      'Update the app to load the latest static data.';

  @override
  String get searchNoticeAppUpdate =>
      'Update the app to load the latest static data. Search keeps using the data you have.';

  @override
  String get sdTitle => 'Static data';

  @override
  String get sdAppBundle => 'This app’s bundle';

  @override
  String get sdInUse => 'In use';

  @override
  String get sdAnnounced => 'Announced build';

  @override
  String get sdConnection => 'Connection';

  @override
  String get sdDownload => 'Download';

  @override
  String get sdLastDownload => 'Last download';

  @override
  String get sdDownloadNow => 'Download now';

  @override
  String get sdServer => 'Server status';

  @override
  String get sdNoServer => 'No server configured';

  @override
  String get sdStatusLoading => 'Reading server status…';

  @override
  String get sdStatusUnavailable => 'Server status unavailable';

  @override
  String get sdRefresh => 'Refresh';

  @override
  String get sdOpenReport => 'View change report';

  @override
  String get sdNone => 'None';

  @override
  String sdBuild(int build) {
    return 'Build $build';
  }

  @override
  String get sdAwaitingServer => 'Waiting for the server';

  @override
  String get sdConnected => 'Connected';

  @override
  String sdStreamDown(String time) {
    return 'Server unreachable, retrying at $time';
  }

  @override
  String get sdReconnecting => 'Server unreachable, reconnecting';

  @override
  String get sdAwaitingBundle => 'Waiting for the first bundle';

  @override
  String get sdUpToDate => 'Up to date';

  @override
  String get sdDownloading => 'Downloading';

  @override
  String sdDownloadWait(String time, String reason) {
    return 'Waiting to retry at $time: $reason';
  }

  @override
  String get sdServerNoBundle => 'Server has no bundle yet';

  @override
  String get sdAppUpdate => 'App update needed';

  @override
  String get sdNetworkError => 'network error';

  @override
  String get sdServerError => 'server error';

  @override
  String get sdRefusedBundle => 'bundle refused';

  @override
  String get sdNoneYet => 'None yet';

  @override
  String sdSaving(int build) {
    return 'Build $build in use, saving';
  }

  @override
  String sdStored(int build, String time) {
    return 'Build $build stored at $time';
  }

  @override
  String sdNotSaved(int build) {
    return 'Build $build in use, not saved on this device';
  }

  @override
  String sdDownloadFailed(int build, String time, String reason) {
    return 'Build $build failed at $time: $reason';
  }

  @override
  String sdWithReason(String outcome, String reason) {
    return '$outcome: $reason';
  }

  @override
  String get sdSwitched => 'Switched';

  @override
  String get sdHeld => 'Held build';

  @override
  String get sdOlder => 'Older than the active build';

  @override
  String get sdStaged => 'Staged build';

  @override
  String get sdFailed => 'Failed';

  @override
  String sdAt(String result, String time) {
    return '$result at $time';
  }

  @override
  String get sdRunning => 'Work running';

  @override
  String get sdSucceeded => 'Succeeded';

  @override
  String get sdSkipped => 'Skipped';

  @override
  String get sdSwitchFailed => 'Switch failed';

  @override
  String get sdRolledBack => 'Rolled back';

  @override
  String get sdRollbackFailed => 'Rollback failed';

  @override
  String sdTransition(String outcome, String from, String to) {
    return '$outcome from $from to $to';
  }

  @override
  String get sdWorkerStuck => 'Worker stuck, restart the server';

  @override
  String get sdRecoveryStuck => 'Recovery stuck, restart the server';

  @override
  String get sdStartupStuck => 'Start-up stuck, restart the server';

  @override
  String get sdSettlementStuck => 'Settlement stuck, restart the server';

  @override
  String get sdWork => 'Static-data work';

  @override
  String get sdIdle => 'Idle';

  @override
  String get sdActive => 'Active build';

  @override
  String get sdPrevious => 'Previous build';

  @override
  String sdWaitingToSwitch(int build) {
    return 'Build $build, waiting to be switched to';
  }

  @override
  String get sdAutoUpdate => 'Auto-update';

  @override
  String get sdOn => 'On';

  @override
  String get sdOff => 'Off';

  @override
  String get sdCcpLatest => 'CCP latest';

  @override
  String get sdLastCheck => 'Last check';

  @override
  String get sdLastImport => 'Last import';

  @override
  String get sdImportFileCounts => 'Import file counts';

  @override
  String sdImportCountsCutOff(int count) {
    return 'Only some file counts are shown ($count files total).';
  }

  @override
  String get sdLastSwitch => 'Last switch or rollback';

  @override
  String get sdReasonCcp => 'Could not reach CCP';

  @override
  String get sdReasonPostgres => 'Could not reach the database';

  @override
  String get sdReasonTimeout => 'Timed out';

  @override
  String get sdReasonImportRunning => 'Import already running';

  @override
  String get sdReasonFile => 'A required file was missing';

  @override
  String get sdReasonComparison => 'Comparison failed';

  @override
  String get sdReasonWorkerStopped => 'Worker stopped';

  @override
  String get sdReasonWorkerNotRunning => 'Worker not running';

  @override
  String get sdReasonRestart => 'Server restarted';

  @override
  String get sdReasonUnknown => 'Outcome unknown';

  @override
  String get sdReasonConnection => 'Connection lost';

  @override
  String get sdReasonOther => 'Failed, see the server log';

  @override
  String get sdAdminSignIn =>
      'These actions require permission to manage static data.';

  @override
  String get sdAdminNotConfigured =>
      'Admin actions are not configured on this server.';

  @override
  String get sdAdminSecureRequired => 'Admin actions need a secure connection.';

  @override
  String get sdAdminUpdate => 'Update now';

  @override
  String get sdAdminRollback => 'Roll back';

  @override
  String get sdAdminRollbackTitle => 'Roll back static data?';

  @override
  String sdAdminRollbackQuestion(int build, int active) {
    return 'Make build $build active and hold build $active?';
  }

  @override
  String get sdAdminCancel => 'Cancel';

  @override
  String get sdAdminAutoUpdate => 'Auto-update';

  @override
  String get sdAdminSaving => 'Saving auto-update…';

  @override
  String get sdAdminSettingUnconfirmed => 'Not confirmed';

  @override
  String get sdAdminRetrySetting => 'Retry';

  @override
  String get sdAdminSettingConfirmed => 'Auto-update saved.';

  @override
  String get sdAdminSettingChanged => 'The setting was changed elsewhere';

  @override
  String get sdAdminSettingNotSaved => 'Setting not saved';

  @override
  String get sdAdminWaiting => 'Waiting for the last action.';

  @override
  String get sdAdminNoRecord => 'The server has no record of this action yet.';

  @override
  String get sdAdminRetryJob => 'Try again';

  @override
  String get sdAdminSending => 'Sending action…';

  @override
  String get sdAdminStarted => 'Work running.';

  @override
  String get sdAdminWatching => 'No answer yet, watching the server';

  @override
  String get sdAdminOutcomeUnknownWatching =>
      'Outcome unknown, watching the server';

  @override
  String get sdAdminUnknown => 'Outcome unknown, check the builds';

  @override
  String get sdAdminEnded => 'Action ended.';

  @override
  String get sdAdminImportRunning => 'An import is running.';

  @override
  String get sdAdminWorkerDown => 'The worker is not running.';

  @override
  String get sdAdminUpdateFailed => 'Update failed.';

  @override
  String get sdAdminRollbackFailed => 'Rollback failed.';

  @override
  String get sdAdminBuildsChanged =>
      'The builds changed, check them and try again';

  @override
  String get sdAdminNoPrevious => 'There is no previous build.';

  @override
  String get sdAdminRolledBack => 'Rolled back.';

  @override
  String get sdAdminBusy => 'The server is busy, try again';

  @override
  String get sdAdminMalformed => 'The server could not accept this action.';

  @override
  String get sdAdminSwitched => 'The new build is active.';

  @override
  String get sdAdminUpToDate => 'Static data is up to date.';

  @override
  String get sdAdminHeld => 'The build is held.';

  @override
  String get sdAdminOlder => 'The available build is older.';

  @override
  String get sdAdminStaged => 'The new build is staged.';

  @override
  String get sdReportTitle => 'Change report';

  @override
  String get sdReportBack => 'Back to Settings';

  @override
  String get sdReportLoading => 'Loading the report…';

  @override
  String get sdReportUnavailable => 'The report is unavailable';

  @override
  String get sdReportRetry => 'Try again';

  @override
  String get sdReportNoPrevious => 'No previous build to compare';

  @override
  String get sdReportMissing => 'No report was stored';

  @override
  String get sdReportComparisonFailed => 'The comparison failed';

  @override
  String get sdReportTooLarge => 'The report is too large to show';

  @override
  String get sdReportBuilds => 'Builds';

  @override
  String get sdReportFromBuild => 'Previous build';

  @override
  String get sdReportToBuild => 'Active build';

  @override
  String get sdReportNoFiles => 'No files to show';

  @override
  String get sdReportFileType => 'File';

  @override
  String get sdReportFileBoth => 'In both builds';

  @override
  String get sdReportFileNew => 'New file';

  @override
  String get sdReportFileRemoved => 'Removed file';

  @override
  String get sdReportAdded => 'Added';

  @override
  String get sdReportRemoved => 'Removed';

  @override
  String get sdReportChanged => 'Changed';

  @override
  String get sdReportFields => 'Changed fields';

  @override
  String get sdReportCutOff => 'List cut off';

  @override
  String get sdReportNoKeys => 'No keys to show';

  @override
  String sdReportKeys(String kind, int count) {
    return '$kind keys ($count)';
  }

  @override
  String get esiAccountTitle => 'EVE account';

  @override
  String get esiSignIn => 'Sign in to server';

  @override
  String get esiSignOut => 'Sign out of server';

  @override
  String get esiSecureConnection => 'Server sign-in needs a secure connection.';

  @override
  String get esiOpenBrowser => 'Open EVE sign-in';

  @override
  String get esiFinishSignIn => 'Finish sign-in';

  @override
  String get esiFinishAuthorization => 'Finish authorization';

  @override
  String get esiCompletionCode => 'Code shown in your browser';

  @override
  String get esiBrowserInstruction =>
      'Approve in your browser, then return here.';

  @override
  String get esiCancel => 'Cancel';

  @override
  String get esiAuthorizeServer => 'Authorize server skills access';

  @override
  String get esiAllowOptional => 'Allow optional skills access';

  @override
  String get esiRemoveOptional => 'Remove optional skills access';

  @override
  String get esiReadServerSkills => 'Read skills on server';

  @override
  String get esiReadNativeSkills => 'Read skills in solo mode';

  @override
  String get esiTakeHolder => 'Take holder to this device';

  @override
  String get esiReturnHolder => 'Park device and return holder';

  @override
  String get esiNativeRegistration => 'Native SSO client ID';

  @override
  String get esiSaveRegistration => 'Save client ID';

  @override
  String get esiNativeIdentify => 'Sign in on this device';

  @override
  String get esiNativeAuthorize => 'Allow and authorize solo skills';

  @override
  String get esiNativeDisable => 'Disable solo skills';

  @override
  String get esiNativeUnavailable =>
      'Desktop credential storage is unavailable. Unlock the system keyring and reopen Kaname.';

  @override
  String esiServerPilot(String name) {
    return 'Server: $name';
  }

  @override
  String esiNativePilot(String name) {
    return 'Device: $name';
  }

  @override
  String get esiServerHolder =>
      'The server is assigned to read skills. Access requires authorization.';

  @override
  String get esiDeviceHolder => 'This device holds solo skills access.';

  @override
  String get esiOriginalHolder =>
      'The original device must park before the server can take over.';

  @override
  String get esiHolderPending =>
      'Handoff is pending. Resume on the original device.';

  @override
  String get esiHolderReserved =>
      'The holder is reserved. Complete fresh authorization to read skills.';

  @override
  String get esiUnavailable => 'Kaname could not complete the EVE request.';

  @override
  String get esiCancelled => 'The EVE request was cancelled.';

  @override
  String get esiBlocked =>
      'This account, device, or scope cannot perform the request.';

  @override
  String get esiTakeNotAccepted =>
      'The take did not go through. You can start a new take if the character is free.';

  @override
  String get esiTakeUnconfirmed =>
      'The take is still unconfirmed. Another retry may not settle it.';

  @override
  String get esiSignedOut => 'Sign in again to continue.';

  @override
  String get esiReauthorize =>
      'Authorize skills access again before reading skills.';

  @override
  String get esiSkillsBusy =>
      'Kaname is busy. Try the skills read again shortly.';

  @override
  String get esiRefusedBudget =>
      'EVE’s rate limit does not allow this request yet.';

  @override
  String get esiRefusedStopped =>
      'EVE calls are paused because a request limit was reached.';

  @override
  String get esiRefusedQueueFull => 'The EVE request queue is full.';

  @override
  String get esiRefusedWaitExpired =>
      'This request expired while waiting to be sent.';

  @override
  String get esiRefusedNegativeCached =>
      'EVE recently refused this read or reported it missing.';

  @override
  String get esiRefusedNotDue =>
      'The current EVE data is not due to be refreshed.';

  @override
  String get esiRefusedOutage =>
      'EVE requests are paused while Tranquility is unavailable.';

  @override
  String get esiRefusedStateUnavailable =>
      'Kaname could not confirm a safe slot for this EVE request.';

  @override
  String get esiRefusedCorpBusy =>
      'Another caller is already checking this corporation data.';

  @override
  String get esiRefusedScopeCapacity =>
      'Kaname is tracking too many EVE request limits.';

  @override
  String get esiRefusedRouteConflict =>
      'EVE reported conflicting limits for this request.';

  @override
  String get esiRefusedInvalidContext =>
      'The current request or account could not be used safely.';

  @override
  String get esiRefusedStateRecovering =>
      'One request is already checking this EVE rate limit.';

  @override
  String esiRetryAfter(String date, String time) {
    return 'Retry after $date at $time.';
  }

  @override
  String get esiRetryNow => 'You can try again now.';

  @override
  String esiSkillsResult(int count, int totalSp) {
    return '$count skills, $totalSp skill points';
  }

  @override
  String unlinkTitle(String name) {
    return 'Remove $name from your account?';
  }

  @override
  String get unlinkChecking => 'Checking its EVE permissions…';

  @override
  String unlinkCheckFailed(String name) {
    return 'Kaname couldn\'t check $name\'s EVE permissions. Nothing changed.';
  }

  @override
  String get unlinkClose => 'Close';

  @override
  String unlinkSignOut(String name) {
    return 'Devices signed in as $name are signed out.';
  }

  @override
  String unlinkOtherSignOut(String name) {
    return 'Other devices signed in as $name are signed out too.';
  }

  @override
  String unlinkNew(String name) {
    return '$name can no longer sign in to this account. Signing in as $name starts a new one.';
  }

  @override
  String get unlinkChoice => 'Also remove its EVE permissions';

  @override
  String unlinkDelete(String name) {
    return 'Skills. Your Kaname server deletes its saved permission. Reading $name again needs a new approval on EVE Online.';
  }

  @override
  String unlinkKeep(String name) {
    return 'Skills stays saved on your Kaname server. Nobody on this account can use or remove it. An account that $name joins later can.';
  }

  @override
  String unlinkKeepHere(String name) {
    return 'Skills stays saved on this computer. It may go on reading $name.';
  }

  @override
  String get unlinkConsent =>
      'Skills. Your Kaname server deletes the saved permission. It has no current EVE Online approval for reading.';

  @override
  String unlinkBlocked(String name) {
    return '$name is blocked on this Kaname server. You can remove it, but while it is blocked it can\'t sign in to Kaname or be added to an account again.';
  }

  @override
  String get unlinkBlockedDelete =>
      'Skills. Your Kaname server deletes its saved permission.';

  @override
  String unlinkHere(String name) {
    return 'This computer stays in control of reading $name. To give the reading back, cancel and do that first.';
  }

  @override
  String unlinkHereDelete(String name) {
    return 'Skills. This computer deletes its saved permission and stops reading $name.';
  }

  @override
  String unlinkRemote(String name) {
    return 'Another computer controls reading of $name. It keeps any permission saved there and may go on reading. Kaname can\'t delete that from here.';
  }

  @override
  String get unlinkRemoteHelp =>
      'To delete it, cancel and remove Skills in the Kaname app on that computer first. If you no longer have that computer, this can\'t be changed yet.';

  @override
  String unlinkParking(String name) {
    return 'A move of $name to another computer isn\'t finished. Removing it from your account doesn\'t cancel the move.';
  }

  @override
  String get unlinkParkingDelete =>
      'Skills. This deletes only the access saved on your Kaname server.';

  @override
  String get unlinkTaking =>
      'The move to this computer isn\'t confirmed. A permission may stay saved on your Kaname server. Nobody on this account could use or remove it.';

  @override
  String unlinkStopped(String name) {
    return 'Giving the reading back isn\'t confirmed. This computer has stopped reading $name. A permission may stay saved on your Kaname server. Nobody on this account could use or remove it.';
  }

  @override
  String unlinkStopping(String name) {
    return 'Kaname couldn\'t confirm that this computer stopped reading $name. A permission may stay saved on this computer, and it may go on reading.';
  }

  @override
  String unlinkSettle(String name) {
    return 'To settle the move first, cancel and press Try again in the character\'s details. You can\'t do that once $name is removed.';
  }

  @override
  String unlinkOld(String name) {
    return 'This Kaname server can\'t remove EVE permissions here yet. It keeps any that $name has.';
  }

  @override
  String unlinkSelf(String name, String main) {
    return 'You are signed in as $name. Removing it signs you out here. Sign in again as $main or another character on the account.';
  }

  @override
  String get unlinkSelfAction => 'Remove and sign out';

  @override
  String unlinkAction(String name) {
    return 'Remove $name';
  }

  @override
  String get unlinkBusy => 'Removing…';

  @override
  String unlinkAnnounce(String name) {
    return 'Removing $name';
  }

  @override
  String unlinkDone(String name) {
    return '$name removed from your account.';
  }

  @override
  String unlinkDoneWithAccess(String name) {
    return '$name removed from your account. Its EVE permissions were removed too.';
  }

  @override
  String unlinkFailed(String name) {
    return 'Kaname couldn\'t remove $name. Nothing changed.';
  }

  @override
  String get unlinkStopFailed =>
      'Kaname couldn\'t confirm that this computer deleted its permission. This app didn\'t send the removal. Try again, or clear the choice to send it anyway.';

  @override
  String unlinkPartial(String name) {
    return 'Kaname couldn\'t remove $name from your account. This computer has already deleted its permission.';
  }

  @override
  String unlinkLost(String name) {
    return 'Kaname couldn\'t confirm that $name was removed. Sign in again to see your account as it is now.';
  }

  @override
  String unlinkConditional(String name) {
    return 'If this request went through, it removed $name from your account.';
  }

  @override
  String unlinkConditionalServer(String name) {
    return 'If this request went through, it removed $name from your account and deleted its EVE permissions from your Kaname server.';
  }

  @override
  String get unlinkLocalDone =>
      'This computer has already deleted its permission.';

  @override
  String get esiRosterTitle => 'Linked characters';

  @override
  String esiRosterAccountState(String state) {
    return 'Account state: $state';
  }

  @override
  String get esiRosterMember => 'Member';

  @override
  String get esiRosterGuest => 'Guest';

  @override
  String get esiRosterNone => 'No membership';

  @override
  String esiRosterCorporation(String id) {
    return 'Corporation ID: $id';
  }

  @override
  String esiRosterAlliance(String id) {
    return 'Alliance ID: $id';
  }

  @override
  String get esiRosterNoAlliance => 'No alliance';

  @override
  String get esiRosterAffiliationUnknown => 'Affiliation unknown';

  @override
  String esiRosterAffiliationObserved(String date) {
    return 'Affiliation observed: $date';
  }

  @override
  String esiRosterMain(String name) {
    return 'Main: $name';
  }

  @override
  String esiRosterSigner(String name) {
    return 'Signed in as: $name';
  }

  @override
  String esiRosterBlocked(String name) {
    return '$name (blocked)';
  }

  @override
  String get esiRosterLink => 'Link character';

  @override
  String get esiRosterLinkInstruction =>
      'Use EVE sign-in for the character you want to link, then return here.';

  @override
  String get esiRosterFinishLink => 'Finish linking';

  @override
  String get esiRosterLinked => 'Character linked.';

  @override
  String get esiRosterMakeMain => 'Make main';

  @override
  String get esiRosterUnlink => 'Unlink';

  @override
  String get esiRosterMainRequired =>
      'Select a new main before unlinking this character.';

  @override
  String get esiRosterRefused => 'Kaname did not change the linked characters.';

  @override
  String get esiRosterNext => 'Next characters';

  @override
  String get esiRosterRefresh => 'Refresh characters';

  @override
  String get esiRosterBusy => 'The character list is busy. Try again.';

  @override
  String get esiRosterUnavailable => 'The character list is unavailable.';

  @override
  String get esiRosterRecovery =>
      'Kaname could not confirm the unlink. Revoke the old session, then sign in again to see your characters and call history.';

  @override
  String get esiRosterRevoke => 'Revoke old session';

  @override
  String get esiRosterRevoking => 'Revoking the old session…';

  @override
  String get esiCallLogTitle => 'ESI call log';

  @override
  String get esiCallLogOwn => 'My calls';

  @override
  String get esiCallLogTotals => 'Server totals by route';

  @override
  String get esiCallLogOlder => 'Older calls';

  @override
  String get esiCallLogEmpty => 'No calls in this view.';

  @override
  String get esiCallLogBusy => 'The call log is busy. Try again.';

  @override
  String get esiCallLogUnavailable => 'The call log is unavailable.';

  @override
  String esiCallLogReceipt(String time, String outcome) {
    return '$time · $outcome';
  }

  @override
  String esiCallLogRouteCounts(int total, int errors) {
    return 'Calls: $total · Errors: $errors';
  }

  @override
  String get accessTitle => 'Access';

  @override
  String get accessRefresh => 'Refresh access';

  @override
  String get accessChecking => 'Checking access…';

  @override
  String get accessNoSession => 'Sign in to a secure server to check access.';

  @override
  String get accessUnavailable =>
      'The server could not confirm your access. Refresh access to try again.';

  @override
  String get accessNoGroups => 'You do not manage any access groups.';

  @override
  String get accessEmptyGroupPage => 'No groups on this page.';

  @override
  String get accessNoPermissions => 'No access permissions.';

  @override
  String get accessManage => 'Manage access groups';

  @override
  String get accessGroups => 'Groups';

  @override
  String get accessBackToGroups => 'Back to groups';

  @override
  String get accessAdministrators => 'Administrators';

  @override
  String get accessKeepSecondAdmin =>
      'Keep a second administrator on a separate account. You cannot remove the last active administrator.';

  @override
  String get accessCreate => 'Create group';

  @override
  String get accessEdit => 'Edit group';

  @override
  String get accessGroupName => 'Group name';

  @override
  String get accessRequiredName => 'Enter a group name.';

  @override
  String get accessSave => 'Save group';

  @override
  String get accessArchive => 'Archive group';

  @override
  String accessArchiveWarning(String group) {
    return 'Archive $group? This removes its permissions, members and managers. You cannot undo this.';
  }

  @override
  String get accessMembers => 'Members';

  @override
  String get accessManagers => 'Managers';

  @override
  String get accessNoAssignments => 'No accounts assigned.';

  @override
  String get accessAddMember => 'Add member';

  @override
  String get accessAddManager => 'Add manager';

  @override
  String get accessAppoint => 'Appoint administrator';

  @override
  String get accessRemove => 'Remove';

  @override
  String accessRemoveWarning(String account, String group) {
    return 'Remove $account from $group?';
  }

  @override
  String get accessNextPage => 'Next page';

  @override
  String get accessFirstPage => 'First page';

  @override
  String get accessAccountId => 'Account ID';

  @override
  String get accessCopyId => 'Copy account ID';

  @override
  String get accessInvalidAccountId =>
      'Enter the account ID shown in the pilot’s Settings.';

  @override
  String get accessStaticData => 'Manage static data';

  @override
  String get accessSaved => 'Changes saved.';

  @override
  String get accessBusy => 'The server is busy. Try again.';

  @override
  String get accessInvalid =>
      'The server rejected these values. Check the group name, permissions or account ID.';

  @override
  String get accessNotFound => 'This group or account is no longer available.';

  @override
  String get accessLastAdmin =>
      'You cannot remove the last active administrator.';

  @override
  String get accessUnconfirmed =>
      'The server did not confirm the change. Check the current assignments before trying again.';

  @override
  String get areaToday => 'Today';

  @override
  String get areaPilot => 'Pilot';

  @override
  String get areaMarket => 'Market';

  @override
  String get areaFittings => 'Fittings';

  @override
  String get areaFleet => 'Fleet';

  @override
  String get areaSpace => 'Space';

  @override
  String get areaIndustry => 'Industry';

  @override
  String get areaCorp => 'Corp';

  @override
  String get areaAdmin => 'Admin';

  @override
  String get pageLicences => 'Licences';

  @override
  String get pageChangeReport => 'Game data changes';

  @override
  String get pageAccessManagement => 'Access management';

  @override
  String get navMore => 'More';

  @override
  String get navMoreAreas => 'More areas';

  @override
  String get chipSignIn => 'Sign in';

  @override
  String get chipSignedIn => 'Signed in';

  @override
  String get chipSignOut => 'Sign out';

  @override
  String get chipSignOutBusy => 'An account change is finishing.';

  @override
  String get breadcrumbs => 'Breadcrumbs';

  @override
  String problemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count problems',
      one: '1 problem',
    );
    return '$_temp0';
  }

  @override
  String get problemList => 'Problems';

  @override
  String get problemServerUnreachable => 'The server cannot be reached.';

  @override
  String get problemServerInvalid => 'The server address is not valid.';

  @override
  String get problemServerDegraded =>
      'The server reports a dependency that is down.';

  @override
  String get problemGameDataUpdate =>
      'The game data needs a newer version of the app.';

  @override
  String get problemGameDataRefused =>
      'The game data could not be used, so there is none to search.';

  @override
  String get commandThemeDark => 'Use dark theme';

  @override
  String get commandThemeLight => 'Use light theme';

  @override
  String get commandThemeSystem => 'Follow the system theme';

  @override
  String get commandCheckServer => 'Check the server again';

  @override
  String get commandSynonymsTheme => 'appearance colours colors mode';

  @override
  String get commandSynonymsAccount => 'account character log login logout';

  @override
  String get commandSynonymsServer => 'connection health status';

  @override
  String get paletteGroupPages => 'Pages';

  @override
  String get paletteGroupCommands => 'Commands';

  @override
  String get paletteGroupGameData => 'Game data';

  @override
  String get gateSessionEnded => 'You\'ve been signed out.';

  @override
  String get gateSessionExpiry =>
      'A sign-in ends after 30 days. It can end sooner if you sign it out on another device, or sign in with the same character in more than eight places.';

  @override
  String get sessionsTitle => 'Where you\'re signed in';

  @override
  String get sessionsHelp =>
      'Signing one out only means signing in again there. Every sign-in ends after 30 days.';

  @override
  String get sessionsAlone =>
      'You\'re not signed in anywhere else. Every sign-in ends after 30 days.';

  @override
  String get sessionsLoading => 'Loading where you\'re signed in';

  @override
  String get sessionsFailed => 'Kaname couldn\'t load this list.';

  @override
  String get sessionsTry => 'Try again';

  @override
  String get sessionsCheck => 'Check again';

  @override
  String get sessionsUnsupported =>
      'This Kaname server can\'t list your sign-ins yet.';

  @override
  String get sessionsUpdate =>
      'It needs an update from whoever runs it. You can still sign out here from the character menu.';

  @override
  String get sessionsMore => 'Show more';

  @override
  String get sessionsAdded => 'More sign-ins loaded.';

  @override
  String get sessionsMoreFailed => 'Kaname couldn\'t load more sign-ins.';

  @override
  String get sessionsDuplicates =>
      'Some of these read the same, because Kaname doesn\'t keep computer names. Go by when each was last used.';

  @override
  String get sessionsBrowser => 'This browser';

  @override
  String get sessionsApp => 'This app';

  @override
  String get sessionsUsing => 'In use now';

  @override
  String get sessionsUnknown => 'Browser and system not known';

  @override
  String sessionsUnknownClient(String system) {
    return 'Browser not known, on $system';
  }

  @override
  String sessionsUnknownSystem(String client) {
    return '$client, system not known';
  }

  @override
  String sessionsClient(String client) {
    String _temp0 = intl.Intl.selectLogic(client, {
      'app': 'Kaname app',
      'chrome': 'Chrome',
      'edge': 'Edge',
      'firefox': 'Firefox',
      'safari': 'Safari',
      'opera': 'Opera',
      'other': 'Browser',
    });
    return '$_temp0';
  }

  @override
  String sessionsSystem(String platform) {
    String _temp0 = intl.Intl.selectLogic(platform, {
      'windows': 'Windows',
      'macos': 'macOS',
      'ios': 'iOS',
      'android': 'Android',
      'chromeos': 'ChromeOS',
      'other': 'Linux',
    });
    return '$_temp0';
  }

  @override
  String sessionsDescription(String client, String system) {
    return '$client on $system';
  }

  @override
  String sessionsAs(String character) {
    return 'Signed in as $character';
  }

  @override
  String get sessionsLastUnknown => 'Last use not known';

  @override
  String get sessionsRecent => 'Used just now';

  @override
  String sessionsMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Used $count minutes ago',
      one: 'Used 1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String sessionsHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Used $count hours ago',
      one: 'Used 1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String get sessionsYesterday => 'Used yesterday';

  @override
  String sessionsDate(String day) {
    return 'Used on $day';
  }

  @override
  String sessionsEnds(String day) {
    return 'Ends on $day';
  }

  @override
  String get sessionsWait => 'An account change is finishing.';

  @override
  String get sessionsHere => 'Sign out here';

  @override
  String get sessionsBlocked =>
      'Sign out here, unavailable. An account change is finishing.';

  @override
  String sessionsEnd(String device, String character) {
    return 'Sign out $device, signed in as $character';
  }

  @override
  String get sessionsEnding => 'Signing out…';

  @override
  String sessionsEndingDevice(String device) {
    return 'Signing out $device';
  }

  @override
  String sessionsEnded(String device) {
    return '$device signed out';
  }

  @override
  String get sessionsAlreadyEnded => 'That sign-in had already ended';

  @override
  String get sessionsRefused => 'Kaname couldn\'t sign this one out.';

  @override
  String get sessionsUnconfirmed =>
      'Kaname couldn\'t confirm this sign-out. It may still be signed in.';

  @override
  String get sessionsReplaced =>
      'Another tab signed in again. This page now shows that sign-in.';

  @override
  String get sessionsEverywhere => 'Sign out everywhere else';

  @override
  String get sessionsQuestion => 'Sign out everywhere else?';

  @override
  String get sessionsEveryAccount =>
      'Every other browser and app on your account is signed out, whichever character it used.';

  @override
  String get sessionsStay => 'You stay signed in here.';

  @override
  String get sessionsLater =>
      'Signing in again there undoes it. Anything that signs in after you press stays signed in.';

  @override
  String get sessionsPending => 'Signing out everywhere else…';

  @override
  String get sessionsSuccess => 'Signed out everywhere else';

  @override
  String get sessionsNew => 'Signed out everywhere else.';

  @override
  String sessionsNewOne(String device) {
    return '$device signed in after you pressed, so it stays signed in.';
  }

  @override
  String get sessionsNewSeveral =>
      'Some sign-ins are newer than your press, so they stay signed in.';

  @override
  String get sessionsUnexpectedOne =>
      'If that wasn\'t you, sign it out in the list.';

  @override
  String get sessionsUnexpectedSeveral =>
      'If one wasn\'t you, sign it out in the list.';

  @override
  String get sessionsOthersRefused => 'Kaname couldn\'t sign the others out.';

  @override
  String get sessionsAllRefused =>
      'Kaname couldn\'t sign you out everywhere else.';

  @override
  String get sessionsRefusalDetail =>
      'The server refused it, so it changed nothing.';

  @override
  String get sessionsUnknownResult => 'Kaname couldn\'t confirm this sign-out.';

  @override
  String get sessionsMaybe => 'The others may still be signed in.';

  @override
  String get sessionsMaybeNoList => 'It may or may not have happened.';

  @override
  String get gateSignInGeneric => 'Sign in to Kaname';

  @override
  String get gateSignInToOpen => 'Sign in to open';

  @override
  String get gateSignInButton => 'Sign in with EVE Online';

  @override
  String get gateWaitingNote =>
      'Finish on EVE Online in the other tab. Kaname will notice.';

  @override
  String get gateOpenEve => 'Open EVE Online';

  @override
  String get gateCancel => 'Cancel';

  @override
  String get gateWordsCancelled => 'Sign-in cancelled. Nothing changed.';

  @override
  String get gateWordsFailed =>
      'Kaname couldn\'t finish signing you in. Nothing was saved.';

  @override
  String get gateWordsEveDown =>
      'EVE Online\'s sign-in isn\'t answering. Try again when it\'s back.';

  @override
  String get gateWordsEnded =>
      'This sign-in ended before it finished. Nothing changed.';

  @override
  String get gateWordsNotConfirmed =>
      'Kaname couldn\'t confirm the sign-in. Try again.';

  @override
  String get gateWordsBusy =>
      'Kaname is busy right now. Try again in a moment.';

  @override
  String get gateWordsUnavailable =>
      'Kaname can\'t be reached to sign in. Try again.';

  @override
  String get gateServerLabel => 'Server';

  @override
  String get gateChange => 'Change';

  @override
  String get gateChangeField => 'Server address';

  @override
  String get gateChangeConfirm => 'Use this server';

  @override
  String get gateChangeEmpty => 'Enter a server address.';

  @override
  String get gateChangeInvalid =>
      'That address can\'t be used. Enter an http or https address.';

  @override
  String get gateChangeUnavailable => 'The server can\'t be changed here.';

  @override
  String get gateChangeNotSaved =>
      'The address couldn\'t be saved on this device.';

  @override
  String get gateAddressInvalid =>
      'The server address can\'t be used. Change it to sign in.';

  @override
  String get gateAddressInsecure =>
      'Sign-in needs a secure address (https). Change the server to sign in.';

  @override
  String get gateConfirming => 'Checking your sign-in…';

  @override
  String get gateUnreachableTitle => 'Kaname can\'t be reached';

  @override
  String get gateUnreachableBody => 'Check your connection and try again.';

  @override
  String get gateTryAgain => 'Try again';

  @override
  String get gateNoAccessTitle => 'You\'re signed in, but have no access yet';

  @override
  String get gateNoAccessBody => 'Ask your Kaname admin to give you access.';

  @override
  String get gateSignOutUnconfirmedTitle => 'Sign-out not confirmed';

  @override
  String get gateSignOutUnconfirmedBody =>
      'Kaname couldn\'t confirm that you were signed out. Sign out again to be sure.';

  @override
  String get gateSignOutAgain => 'Sign out again';

  @override
  String get gateSigningOut => 'Signing out…';

  @override
  String get gateRecoveringTitle => 'Finishing an earlier change';

  @override
  String get gateNoticeDismiss => 'Dismiss';

  @override
  String gateSignedInAs(String name) {
    return 'Signed in as $name';
  }

  @override
  String gateSignedInAsGuest(String name) {
    return 'Signed in as $name as a guest';
  }

  @override
  String get gateReplaced => 'Another sign-in in this browser replaced it.';

  @override
  String get writeAdded => 'Character added.';

  @override
  String get writeGranted => 'Skills permission granted.';

  @override
  String get writeNotAdded => 'The character wasn\'t added.';

  @override
  String get writeNotGranted => 'The permission wasn\'t granted.';

  @override
  String get writeOnAnotherAccount =>
      'That character is already on another Kaname account and wasn\'t added.';

  @override
  String get writeOwnershipChangedAdd =>
      'That character changed EVE accounts, so it wasn\'t added.';

  @override
  String get writeOwnershipChangedGrant =>
      'That character changed EVE accounts, so nothing was granted.';

  @override
  String get writeUnconfirmed =>
      'Kaname couldn\'t confirm the change. Your account has been reloaded.';

  @override
  String get writeCancelled => 'Cancelled. Nothing changed.';

  @override
  String get writeFailed => 'Kaname couldn\'t finish. Nothing was saved.';

  @override
  String get writeEveDown =>
      'EVE Online isn\'t answering. Try again when it\'s back.';

  @override
  String get writeEnded =>
      'This attempt ended before it finished. Nothing changed.';

  @override
  String get writeBusy => 'Kaname is busy right now. Try again in a moment.';

  @override
  String get writeUnavailable =>
      'Kaname can\'t be reached to start this. Try again.';
}
