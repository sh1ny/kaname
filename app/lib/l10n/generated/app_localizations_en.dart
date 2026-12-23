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
  String get settingsAppearanceIntro => 'How Kaname looks on this device.';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeSystemHint =>
      'System follows this device\'s setting.';

  @override
  String get settingsThemeRunOnly => 'It lasts until you close Kaname.';

  @override
  String get settingsKeyboard => 'Keyboard';

  @override
  String get settingsKeyboardIntro => 'The shortcuts that work today.';

  @override
  String get settingsKeyboardAnywhere => 'Anywhere';

  @override
  String get settingsKeyboardOpen => 'Open the search';

  @override
  String get settingsKeyboardClose => 'Close a menu or a question';

  @override
  String get settingsKeyboardSearch => 'In the search';

  @override
  String get settingsKeyboardMove => 'Move through the results';

  @override
  String get settingsKeyboardRun =>
      'Open the marked page or run the marked command';

  @override
  String get settingsKeyboardClear => 'Clear what you typed';

  @override
  String get settingsKeyboardCmd => 'Cmd K';

  @override
  String get settingsKeyboardCtrl => 'Ctrl K';

  @override
  String get settingsKeyboardEsc => 'Escape';

  @override
  String get settingsKeyboardArrows => 'Up or Down';

  @override
  String get settingsKeyboardEnter => 'Enter';

  @override
  String get settingsConnection => 'Server connection';

  @override
  String get settingsConnectionIntro =>
      'The server this app talks to, and the game data it keeps here.';

  @override
  String get settingsDeviceGameData => 'Game data on this device';

  @override
  String get settingsOwnRequests => 'Your EVE requests';

  @override
  String get settingsThisComputer => 'EVE on this computer';

  @override
  String get settingsDesktopIntro =>
      'What this app needs to read your characters from this computer itself.';

  @override
  String get settingsDesktopOnly => 'This page is only in the desktop app';

  @override
  String get settingsDesktopOnlyBody =>
      'It holds what Kaname needs to read characters from that computer. Open Kaname there to use it.';

  @override
  String get settingsStandalone => 'Standalone';

  @override
  String get settingsNoConnection =>
      'This app isn\'t connected to a Kaname server.';

  @override
  String get settingsStandaloneHelp =>
      'It can\'t show anything from a corp. The settings on this device still work.';

  @override
  String get settingsPagesOpen => 'Open Settings pages';

  @override
  String get settingsPagesClose => 'Close Settings pages';

  @override
  String get settingsGroupYou => 'You';

  @override
  String get settingsGroupApp => 'This app';

  @override
  String get settingsBuildOnServer => 'On the server';

  @override
  String get settingsNoServer => 'No server';

  @override
  String get settingsBuildUnknown => 'Not known yet';

  @override
  String get settingsLicenceHint => 'The packages and fonts Kaname uses';

  @override
  String get settingsBundleNewer => 'A newer build';

  @override
  String get settingsBundleWaiting => 'Waiting for the server';

  @override
  String get settingsBundleNone => 'Nothing to download yet';

  @override
  String get settingsBundleServerEmpty =>
      'This server has no game data yet, so the search finds only pages and commands.';

  @override
  String settingsBundleDownloading(int build) {
    return 'Downloading build $build';
  }

  @override
  String get settingsBundleKeepUsing => 'You can go on using Kaname.';

  @override
  String settingsBundleDownloadFailed(int build) {
    return 'Build $build couldn\'t be downloaded.';
  }

  @override
  String settingsBundleDownloadFailedBody(String time) {
    return 'Your connection or the server failed. Kaname tries again at $time.';
  }

  @override
  String settingsBundleRefused(int build) {
    return 'Kaname didn\'t use the download of build $build.';
  }

  @override
  String get settingsBundleDamaged => 'The file was damaged or incomplete.';

  @override
  String settingsBundleKeeps(int build) {
    return 'Build $build stays in use.';
  }

  @override
  String get settingsBundleSearchEmpty =>
      'The search has no game data until a download works.';

  @override
  String settingsBundleRetries(String time) {
    return 'Kaname tries again at $time.';
  }

  @override
  String get settingsBundleIncompatible =>
      'This version of Kaname can\'t read the new game data.';

  @override
  String get settingsBundleUpdate => 'Update the app to get the new one.';

  @override
  String get settingsBundleReload => 'Reload this page to get the new version.';

  @override
  String get settingsBundleLost => 'Server lost';

  @override
  String settingsBundleRetryConnection(String time) {
    return 'Kaname can\'t hear from the server. It tries again at $time.';
  }

  @override
  String get settingsBundleReconnecting => 'Connecting to the server again…';

  @override
  String settingsBundleLastOffered(int build) {
    return 'Build $build, when it last answered';
  }

  @override
  String settingsBundleUnsaved(int build) {
    return 'Build $build isn\'t saved on this device.';
  }

  @override
  String get settingsBundleUnsavedBody =>
      'It works until you close Kaname. Next time Kaname downloads it again.';

  @override
  String settingsBundleNotSaved(int build) {
    return 'Build $build, not saved';
  }

  @override
  String get settingsBundleNoDownload => 'None since Kaname opened';

  @override
  String settingsBundleSavedAt(int build, String time) {
    return 'Build $build, saved $time';
  }

  @override
  String settingsBundleRefusedAt(int build, String time) {
    return 'Build $build refused $time';
  }

  @override
  String settingsBundleFailedAt(int build, String time) {
    return 'Build $build failed $time';
  }

  @override
  String get settingsConnectionConnected => 'Connected';

  @override
  String get settingsConnectionChecking => 'Checking';

  @override
  String get settingsCheckingSpoken => 'Checking the server';

  @override
  String get settingsConnectionUnreachable => 'Can\'t be reached';

  @override
  String get settingsConnectionFailed => 'Kaname couldn\'t reach this server.';

  @override
  String get settingsConnectionFailedBody =>
      'Check your connection, then try again. Pages you have open may show old data.';

  @override
  String get settingsConnectionWeb =>
      'Kaname in this browser always uses this server.';

  @override
  String get settingsConnectionChange =>
      'To use another server, sign out and choose Change on the sign-in page.';

  @override
  String get settingsConnectionDegraded =>
      'Part of this server isn\'t working.';

  @override
  String get settingsConnectionDegradedBody =>
      'Some things may fail until whoever runs it fixes that.';

  @override
  String get settingsAddressInvalid => 'The server address can\'t be used.';

  @override
  String get settingsAddressInvalidBody =>
      'Choose Change on the sign-in page and enter an http or https address.';

  @override
  String settingsCheckedAt(String time) {
    return 'Checked $time';
  }

  @override
  String get settingsRegistration => 'EVE registration';

  @override
  String get settingsRegistrationExplain =>
      'EVE Online answers only applications that are registered with it. Register one for this computer, then paste its client ID here.';

  @override
  String get settingsRegistrationHandoff =>
      'When the client ID is saved, open the character again and choose Move reading to this computer.';

  @override
  String get settingsRegistrationSaved => 'Saved on this computer';

  @override
  String get settingsRegistrationInvalid =>
      'This can\'t be a client ID.\nIt has only letters, digits, hyphens and underscores. Copy it again from your EVE application.';

  @override
  String get settingsRegistrationInUse =>
      'A character on this computer still uses the saved client ID.\nStop that character\'s reading here first. Then save the new one.';

  @override
  String get settingsRegistrationUnconfirmed =>
      'Kaname couldn\'t save the client ID on this computer.\nTry again. If it keeps failing, restart Kaname.';

  @override
  String get settingsReadingHere => 'Reading on this computer';

  @override
  String get settingsReadingStandalone =>
      'Without a Kaname server, this computer asks EVE Online itself. First sign in here as the character, then allow its skills.';

  @override
  String get settingsReadingNeedsRegistration => 'Save the client ID first.';

  @override
  String get settingsReadingNoPilot => 'Nobody is signed in on this computer.';

  @override
  String get settingsReadingNoSkills =>
      'Signed in on this computer. Skills aren\'t allowed yet.';

  @override
  String get settingsReadingApproval =>
      'Approve in your browser, then return here.';

  @override
  String get settingsReadingSkills =>
      'Reading skills from EVE Online. Wait until it has finished.';

  @override
  String get settingsReadingAccount =>
      'To let this computer read a character, open the character there and choose Move reading to this computer.';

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
  String get sdReasonCcp =>
      'The server couldn\'t reach EVE Online\'s download.';

  @override
  String get sdReasonPostgres => 'The server couldn\'t reach its database.';

  @override
  String get sdReasonTimeout => 'It took too long.';

  @override
  String get sdReasonImportRunning => 'Import already running';

  @override
  String get sdReasonFile => 'EVE Online\'s download lacked a required file.';

  @override
  String get sdReasonComparison => 'Comparing the builds failed.';

  @override
  String get sdReasonWorkerStopped => 'The import stopped.';

  @override
  String get sdReasonWorkerNotRunning => 'Worker not running';

  @override
  String get sdReasonRestart => 'The server restarted.';

  @override
  String get sdReasonUnknown => 'Outcome unknown';

  @override
  String get sdReasonConnection => 'Connection lost';

  @override
  String get sdReasonOther => 'The server log says why.';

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
  String sdAdminRollbackTitle(int from, int to) {
    return 'Roll back from build $from to build $to?';
  }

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
  String get sdAdminNoRecord => 'The server has no record of this yet.';

  @override
  String get sdAdminRetryJob => 'Try again';

  @override
  String get sdAdminSending => 'Asking the server…';

  @override
  String get sdAdminStarted => 'Updating. This can take a few minutes.';

  @override
  String get sdAdminWatching => 'Kaname doesn\'t know yet whether this worked.';

  @override
  String get sdAdminOutcomeUnknownWatching =>
      'Outcome unknown, watching the server';

  @override
  String get sdAdminUnknown => 'Kaname couldn\'t find out how this ended.';

  @override
  String get sdAdminEnded => 'Action ended.';

  @override
  String get sdAdminImportRunning =>
      'An import is already running. Try again when it has finished.';

  @override
  String get sdAdminWorkerDown =>
      'The part of the server that imports static data isn\'t running. Restart the server.';

  @override
  String get sdAdminUpdateFailed => 'The update failed.';

  @override
  String get sdAdminRollbackFailed => 'The rollback failed.';

  @override
  String get sdAdminBuildsChanged =>
      'The builds changed. Look at them again before you roll back.';

  @override
  String get sdAdminNoPrevious => 'There is no previous build to go back to.';

  @override
  String get sdAdminRolledBack => 'Rolled back.';

  @override
  String get sdAdminBusy => 'The server is busy. Try again in a moment.';

  @override
  String get sdAdminMalformed =>
      'The server didn\'t accept this. Reload the page and try again.';

  @override
  String get sdAdminSwitched => 'The new build is active.';

  @override
  String get sdAdminUpToDate => 'Static data is up to date.';

  @override
  String get sdAdminHeld => 'A build is held back after a rollback.';

  @override
  String get sdAdminOlder => 'The available build is older.';

  @override
  String get sdAdminStaged => 'A build was imported and waits for Update now.';

  @override
  String get sdInstallSubtitle =>
      'The EVE game data this server gives to every app.';

  @override
  String get sdInstallBuilds => 'Builds';

  @override
  String get sdInstallActive => 'Active';

  @override
  String sdInstallActiveSince(int build, String time) {
    return 'Build $build, since $time';
  }

  @override
  String get sdInstallWaiting => 'Waiting';

  @override
  String sdInstallWaitingBuild(int build) {
    return 'Build $build, imported and ready';
  }

  @override
  String sdInstallPriorHeld(int build) {
    return 'Build $build, held back after a rollback';
  }

  @override
  String sdInstallHeldDetail(int build) {
    return 'Auto-update leaves build $build alone. Update now makes it active again, unless EVE Online has a newer one by then.';
  }

  @override
  String get sdInstallNewerAuto =>
      'Auto-update is on, so a newer build still becomes active by itself.';

  @override
  String get sdInstallNewerManual =>
      'Auto-update is off, so a newer build waits for Update now.';

  @override
  String get sdInstallEveLatest => 'EVE\'s newest';

  @override
  String sdInstallEveChecked(int build, String time) {
    return 'Build $build, checked $time';
  }

  @override
  String get sdInstallLastWork => 'Last work';

  @override
  String get sdInstallCheck => 'Check';

  @override
  String get sdInstallImport => 'Import';

  @override
  String get sdInstallSwitch => 'Switch';

  @override
  String get sdInstallFileCounts => 'Records in each file';

  @override
  String sdInstallCompare(int from, int to) {
    return 'Build $from to build $to, file by file';
  }

  @override
  String get sdInstallEmpty => 'This server has no static data yet.';

  @override
  String get sdInstallEmptyDetail =>
      'Item names and the search stay empty until it has.';

  @override
  String get sdInstallEmptyUpdateDetail =>
      'Item names and the search stay empty until it has. Update now gets the newest build from EVE Online.';

  @override
  String get sdInstallLoading => 'Loading the builds';

  @override
  String get sdInstallLoadFailed => 'Kaname couldn\'t load the builds.';

  @override
  String get sdInstallStuck => 'Work on static data is stuck.';

  @override
  String get sdInstallStuckDetail =>
      'Restart the server. Until then it can\'t update or roll back.';

  @override
  String get sdInstallOtherWork => 'The server is working on static data.';

  @override
  String get sdInstallOtherWorkDetail =>
      'You can update or roll back when it has finished.';

  @override
  String sdAdminSwitchTitle(int from, int to) {
    return 'Switch from build $from to build $to?';
  }

  @override
  String sdAdminRollbackAll(int to) {
    return 'Every app on this server changes to build $to, the older one.';
  }

  @override
  String sdAdminSwitchAll(int to) {
    return 'Every app on this server changes to build $to, the newer one that was held back.';
  }

  @override
  String sdAdminRollbackItems(int from) {
    return 'Items and changes that only build $from has disappear from Kaname.';
  }

  @override
  String sdAdminSwitchItems(int from, int to) {
    return 'Items and changes that only build $to has come back. Anything that only build $from has disappears.';
  }

  @override
  String sdAdminRollbackAuto(int from) {
    return 'Auto-update won\'t bring build $from back. If EVE Online offers a newer build than that, it becomes active by itself.';
  }

  @override
  String get sdAdminSwitchAuto =>
      'Auto-update is on, so a newer build from EVE Online still becomes active by itself.';

  @override
  String sdAdminRollbackManual(int to) {
    return 'Auto-update is off, so build $to stays active until someone presses Update now or switches again.';
  }

  @override
  String get sdAdminAutoUnconfirmed =>
      'Kaname can\'t confirm whether auto-update is on.';

  @override
  String sdAdminRollingBack(int from, int to) {
    return 'Rolling back from build $from to build $to.';
  }

  @override
  String sdAdminSwitching(int from, int to) {
    return 'Switching from build $from to build $to.';
  }

  @override
  String get sdAdminMayLeave => 'You can leave this page. The server goes on.';

  @override
  String get sdAdminWatchDetail =>
      'It keeps asking the server. You can wait here or come back later.';

  @override
  String get sdAdminRetrySafe => 'Trying again is safe. It can\'t run twice.';

  @override
  String get sdAdminCheckBuildsDetail =>
      'Check the builds before you update or roll back again.';

  @override
  String get sdAdminCheckBuilds => 'Check the builds';

  @override
  String sdAdminActiveResult(int build) {
    return 'Build $build is active.';
  }

  @override
  String sdAdminNewestResult(int build) {
    return 'Nothing to update. Build $build is the newest.';
  }

  @override
  String sdAdminOlderResult(int build) {
    return 'EVE Online offers an older build. Build $build stays active.';
  }

  @override
  String sdAdminRolledBackResult(int from, int build) {
    return 'Rolled back from build $from. Build $build is active.';
  }

  @override
  String sdAdminSwitchedResult(int from, int build) {
    return 'Switched from build $from. Build $build is active.';
  }

  @override
  String sdAdminStillActive(int build) {
    return 'Build $build is still active.';
  }

  @override
  String get sdAdminSwitchFailed => 'The switch failed.';

  @override
  String get sdAdminAutoUpdateDetail => 'A new build becomes active by itself.';

  @override
  String get sdAdminSettingSaving => 'Saving…';

  @override
  String get sdAdminSettingSaved => 'Saved';

  @override
  String get sdAdminSettingStillOn => 'Not saved. Auto-update is still on.';

  @override
  String get sdAdminSettingStillOff => 'Not saved. Auto-update is still off.';

  @override
  String get sdAdminSettingRetryMoment => 'Try again in a moment.';

  @override
  String get sdAdminSettingChangedOn =>
      'Another admin changed this. It is on now.';

  @override
  String get sdAdminSettingChangedOff =>
      'Another admin changed this. It is off now.';

  @override
  String get sdAdminSettingUnknownText =>
      'Kaname doesn\'t know whether this was saved.';

  @override
  String get adminAccessWorkContinues =>
      'The work you started on the server goes on.';

  @override
  String get sdReportTitle => 'What changed';

  @override
  String get sdReportBack => 'Back to Static data';

  @override
  String get sdReportLoading => 'Loading the report';

  @override
  String get sdReportUnavailable => 'Kaname couldn\'t load the report.';

  @override
  String get sdReportRetry => 'Try again';

  @override
  String get sdReportNoPrevious => 'Nothing to compare yet';

  @override
  String get sdReportMissing => 'No report was saved';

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
  String get sdReportNoFiles => 'No files differ';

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
  String sdReportCompared(int from, int to) {
    return 'Build $from compared with build $to.';
  }

  @override
  String sdReportComparedActiveTo(int from, int to) {
    return 'Build $from compared with build $to, the active one.';
  }

  @override
  String sdReportComparedActiveFrom(int from, int to) {
    return 'Build $from, the active one, compared with build $to.';
  }

  @override
  String sdReportSameFiles(int from, int to) {
    return 'Build $from and build $to hold the same records.';
  }

  @override
  String get sdReportNextBuild =>
      'There is no previous build. The report comes with the next update.';

  @override
  String get sdReportBuildsWork => 'The builds work all the same.';

  @override
  String get sdReportClose => 'Close';

  @override
  String get sdReportRecords => 'Records';

  @override
  String get sdReportOrganisationRecords =>
      'These records are corporations or alliances. Kaname counts them but doesn\'t list their numbers.';

  @override
  String get sdReportKeysLimited =>
      'Only the first 1,000 record numbers are listed.';

  @override
  String get sdReportSomeKeys => 'Only some record numbers are listed.';

  @override
  String get sdReportFieldsLimited => 'Only some changed fields are listed.';

  @override
  String sdReportRecordCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String sdReportFileSpoken(
    String file,
    String added,
    String removed,
    String changed,
  ) {
    return '$file, $added added, $removed removed, $changed changed.';
  }

  @override
  String sdReportKeys(String kind, int count) {
    return '$kind keys ($count)';
  }

  @override
  String get characterMay => 'Kaname may read';

  @override
  String get characterSkills => 'Skills';

  @override
  String characterLoading(String name) {
    return '$name, loading details';
  }

  @override
  String characterLoadFailed(String name) {
    return 'Kaname couldn\'t load $name\'s details.';
  }

  @override
  String get characterUnsupported =>
      'This Kaname server can\'t show each character\'s permissions yet. It needs an update from whoever runs it.';

  @override
  String get characterRules =>
      'This Kaname hasn\'t chosen which EVE permissions to ask for, so nothing can be allowed or read yet.';

  @override
  String get characterDisabled =>
      'This Kaname server has Skills switched off. It can\'t be allowed or read here.';

  @override
  String get characterStillRemove => 'You can still remove a saved permission.';

  @override
  String characterBlocked(String name) {
    return '$name is blocked on this Kaname server. EVE Online reported a different owner for it at some point.';
  }

  @override
  String get characterCannot =>
      'While it is blocked, Kaname can\'t ask for its permissions, read it or move its reading.';

  @override
  String get characterSoloManaged => 'Managed on this computer, in Settings.';

  @override
  String characterSoloInfo(String name) {
    return 'This computer is set up to read $name on its own, without your Kaname server.';
  }

  @override
  String characterSoloAfter(String name) {
    return 'After that, this computer can read $name only if you move the reading back here.';
  }

  @override
  String characterJoinRefusal(String name) {
    return 'Your Kaname server can\'t take over reading of $name from this computer.';
  }

  @override
  String get characterJoinOffline =>
      'Kaname couldn\'t check this with your Kaname server.';

  @override
  String get characterJoinUnchanged =>
      'Nothing changed. Reading on this computer wasn\'t stopped.';

  @override
  String get characterSoloDisabled =>
      'This Kaname server has Skills switched off.';

  @override
  String get characterSoloRules =>
      'This Kaname hasn\'t chosen which EVE permissions to ask for.';

  @override
  String get characterJoinUnknown =>
      'Kaname couldn\'t confirm that your Kaname server took over.';

  @override
  String get characterJoinRetry =>
      'Try again from here. If it stays like this, Kaname has no way to reset it yet.';

  @override
  String characterJoinPartial(String name) {
    return 'No approval was saved. This computer has stopped reading $name, and your Kaname server now controls it.';
  }

  @override
  String get characterOnComputer => 'On this computer';

  @override
  String characterSoloReads(String name) {
    return 'This computer is set up to read $name on its own.';
  }

  @override
  String characterConflictServer(String name) {
    return 'It can\'t join your Kaname server, because that server already controls reading of $name.';
  }

  @override
  String characterConflictOther(String name) {
    return 'It can\'t join your Kaname server, because another computer already controls reading of $name there.';
  }

  @override
  String get characterConflictReturn =>
      'Only that computer can give the reading back to your Kaname server. Open the Kaname app there.';

  @override
  String get characterSoloStop =>
      'To stop reading here, press Disable solo skills in Settings.';

  @override
  String characterOtherServer(String name) {
    return 'On this computer, $name is set up with another Kaname server.';
  }

  @override
  String get characterOtherHelp =>
      'That can\'t be changed from here. To change that, sign in to the other server with this app first.';

  @override
  String get characterRemoveIndependent =>
      'This deletes only the access saved on your Kaname server. This computer keeps any permission saved here and may go on reading.';

  @override
  String get unlinkIndependent =>
      'It keeps any permission saved here and may go on reading.';

  @override
  String unlinkJoin(String name) {
    return 'This computer has stopped reading $name. A permission may stay saved on your Kaname server. Nobody on this account could use or remove it.';
  }

  @override
  String get characterNever => 'Not allowed. Read skills needs it.';

  @override
  String get characterRequired =>
      'Not allowed. Your Kaname server requires it.';

  @override
  String get characterAllowed => 'Read skills uses it.';

  @override
  String get characterPast => 'Allowed before. It can\'t be used now.';

  @override
  String get characterRenew =>
      'Needs your approval again. Read skills can\'t use it until then.';

  @override
  String get characterConsent =>
      'Saved, but your Kaname server has no current EVE Online approval for reading. Read skills can\'t use it.';

  @override
  String get characterLocalBlocked =>
      'Blocked on this computer. It can\'t be used or allowed again here.';

  @override
  String get characterLocalSaved => 'Saved on this computer.';

  @override
  String characterBlockedHere(String name) {
    return 'Not allowed. It can\'t be allowed while $name is blocked.';
  }

  @override
  String get characterElsewhere => 'Managed on that computer.';

  @override
  String get characterWhileMoving => 'Still saved on your Kaname server.';

  @override
  String get characterNotSaved =>
      'Not saved on your Kaname server. It can\'t be allowed until the move is settled.';

  @override
  String get characterAllow => 'Allow';

  @override
  String get characterAgain => 'Allow again';

  @override
  String get characterRemove => 'Remove';

  @override
  String get characterReadBy => 'Read by';

  @override
  String get characterControl => 'Controlled by';

  @override
  String get characterServer => 'Your Kaname server';

  @override
  String get characterComputer => 'This computer';

  @override
  String get characterComputerOnly => 'This computer only';

  @override
  String get characterOther => 'Another computer';

  @override
  String get characterNobody => 'Nobody yet';

  @override
  String get characterUnfinished => 'Nobody right now';

  @override
  String get characterUnconfirmed => 'Not confirmed';

  @override
  String get characterStart => 'Reading can start when you allow Skills.';

  @override
  String characterServerReads(String name) {
    return 'It reads $name when you press Read skills, on any device where you\'re signed in.';
  }

  @override
  String get characterApp =>
      'To read it on your own computer instead, open the Kaname app there.';

  @override
  String get characterMove => 'Move reading to this computer';

  @override
  String get characterGive => 'Let your Kaname server read it';

  @override
  String characterLocal(String name) {
    return 'Only the app on this computer can read $name, and only it can give the reading back.';
  }

  @override
  String characterRemote(String name) {
    return 'Only that computer can change what Kaname may read for $name, or give the reading back. Open the Kaname app there.';
  }

  @override
  String get characterLost =>
      'If you no longer have that computer, this can\'t be changed yet.';

  @override
  String get characterBlockedRemote =>
      'Nothing can be changed from here. Only that computer can stop its own reading and delete its permission.';

  @override
  String get characterBlockedControl =>
      'You can stop reading and delete the permission here. This computer stays in control.';

  @override
  String characterBlockedGive(String name) {
    return 'You can give the reading back once $name is no longer blocked.';
  }

  @override
  String characterBlockedOnly(String name) {
    return 'It can\'t read $name now. You can give the reading back at once. Your Kaname server then needs your approval on EVE Online.';
  }

  @override
  String get characterParking =>
      'A move to another computer was started and isn\'t finished. It may have been interrupted. Only that computer can continue it.';

  @override
  String get characterLostMove =>
      'If you no longer have that computer, the move can\'t be finished or cancelled yet.';

  @override
  String characterNeeds(String name) {
    return 'It needs your approval on EVE Online before it can read $name.';
  }

  @override
  String get characterUnfinishedHere =>
      'The move to this computer isn\'t finished.';

  @override
  String get characterContinueMove => 'Continue the move';

  @override
  String characterReserved(String name) {
    return 'Nothing is read now, because Skills isn\'t allowed. Your Kaname server can\'t read $name until you give the reading back.';
  }

  @override
  String get characterRegistration =>
      'To read it on this computer, the app first needs a Native SSO client ID.';

  @override
  String get characterEnterId => 'Enter the client ID';

  @override
  String characterTakeUnknown(String name) {
    return 'Kaname couldn\'t confirm the move to this computer. Your Kaname server may still read $name, or it may have stopped.';
  }

  @override
  String characterStopUnknown(String name) {
    return 'Kaname couldn\'t confirm that this computer stopped reading $name. It may still read it, or it may have stopped.';
  }

  @override
  String characterReturnUnknown(String name) {
    return 'This computer has stopped reading $name. Your Kaname server may already have taken over.';
  }

  @override
  String get characterCheck => 'Check again';

  @override
  String get characterEmpty => 'No skills loaded right now.';

  @override
  String get characterRead => 'Read skills';

  @override
  String get characterReread => 'Read again';

  @override
  String get characterReading => 'Reading skills…';

  @override
  String characterStats(String count, String sp) {
    return '$count skills, $sp skill points';
  }

  @override
  String characterUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String characterLast(String time) {
    return 'Last good read $time';
  }

  @override
  String get characterNow => 'just now';

  @override
  String characterMinutes(String minutes) {
    return '$minutes min ago';
  }

  @override
  String get characterReadFailed => 'Skills can\'t be read right now.';

  @override
  String characterTryIn(String minutes) {
    return 'Try again in $minutes minutes.';
  }

  @override
  String get characterTryOne => 'Try again in 1 minute.';

  @override
  String characterApproval(String name) {
    return 'Allow Kaname to read $name\'s skills';
  }

  @override
  String get characterExplain =>
      'EVE Online will ask you to approve reading skills. You can remove it here at any time.';

  @override
  String get characterSwitch =>
      'If EVE Online signs you in as another character, choose Switch character first.';

  @override
  String get characterLater => 'Not now';

  @override
  String get characterEve => 'Allow on EVE Online';

  @override
  String characterWeb(String name) {
    return 'Finish on EVE Online in the other tab. Kaname will notice. Approve as $name.';
  }

  @override
  String characterApproved(String name) {
    return 'Kaname may now read $name\'s skills';
  }

  @override
  String characterCode(String name) {
    return 'Approve in your browser, then enter the code it shows. Approve as $name.';
  }

  @override
  String get characterContinue => 'Continue';

  @override
  String get characterCodeError =>
      'That code doesn\'t match. Copy it again from the browser page.';

  @override
  String characterWrong(String name, String other) {
    return 'That wasn\'t $name. You approved as $other on EVE Online.';
  }

  @override
  String get characterUnnamed => 'another character';

  @override
  String characterHint(String name) {
    return 'On EVE\'s page, choose Switch character, then pick $name.';
  }

  @override
  String characterRetryAs(String name) {
    return 'Try again as $name';
  }

  @override
  String get characterMissing => 'EVE Online left out Skills.';

  @override
  String get characterIncomplete =>
      'Kaname saves an approval only when nothing is missing, so nothing changed.';

  @override
  String get characterCancelled => 'Cancelled.';

  @override
  String get characterUnchanged => 'Nothing changed.';

  @override
  String get characterUnavailable =>
      'EVE Online isn\'t answering. Try again when it\'s back.';

  @override
  String get characterExpired => 'This attempt ended before it finished.';

  @override
  String get characterUnknown => 'Kaname couldn\'t confirm the change.';

  @override
  String characterReloaded(String name) {
    return '$name\'s details have been reloaded. Check what Kaname may read for $name before you try again.';
  }

  @override
  String characterNotLoaded(String name) {
    return '$name\'s details couldn\'t be reloaded either, so Kaname can\'t say whether the approval was saved.';
  }

  @override
  String characterTransferred(String name) {
    return '$name changed EVE accounts, so nothing was granted.';
  }

  @override
  String get characterNewOwner =>
      'It is no longer on this Kaname account and can\'t be added again yet. Its owner must first sign in to Kaname with it.';

  @override
  String characterRefused(String name) {
    return '$name can\'t be given a permission from this account right now. Nothing was granted.';
  }

  @override
  String characterRemoveTitle(String name) {
    return 'Remove Skills from $name?';
  }

  @override
  String characterRemoveInfo(String name) {
    return 'Kaname stops reading $name\'s skills and deletes its access to them. To read them again, you approve it again on EVE Online.';
  }

  @override
  String characterRemoveRequired(String name) {
    return 'Your Kaname server requires this permission. You can still remove it. Read skills then stops working for $name.';
  }

  @override
  String characterStays(String name) {
    return '$name stays on your account.';
  }

  @override
  String get characterRemoveAction => 'Remove Skills';

  @override
  String get characterRemoveParking =>
      'This deletes only the access saved on your Kaname server. The move isn\'t cancelled. The other computer can still finish it.';

  @override
  String get characterRemoveConsent =>
      'Your Kaname server deletes the saved permission. It has no current EVE Online approval for reading.';

  @override
  String characterRemoveBlocked(String name) {
    return 'This computer stops reading $name\'s skills and deletes its permission. It can\'t be allowed again while $name is blocked. This computer stays in control.';
  }

  @override
  String characterRemoveLocal(String name) {
    return 'This computer deletes its saved permission for $name\'s skills. Skills stays blocked here and can\'t be allowed again on this computer. This computer stays in control. You can still give the reading back.';
  }

  @override
  String characterRemoved(String name) {
    return 'Kaname no longer reads $name\'s skills';
  }

  @override
  String get characterRemovedLocal =>
      'Skills permission removed from this computer';

  @override
  String get characterRemovedServer =>
      'Skills permission removed from your Kaname server';

  @override
  String get characterRemoveFailed => 'Kaname couldn\'t remove this.';

  @override
  String characterRemoveUnknown(String name) {
    return 'Kaname couldn\'t confirm the removal. It may still read $name\'s skills.';
  }

  @override
  String get characterParkingUnknown =>
      'Kaname couldn\'t confirm the removal. The permission may still be saved on your Kaname server.';

  @override
  String characterTakeQuestion(String name) {
    return 'Move reading of $name to this computer?';
  }

  @override
  String characterTakeTitle(String name) {
    return 'Move reading of $name to this computer';
  }

  @override
  String characterTakeInfo(String name) {
    return 'Your Kaname server stops reading $name first. You then approve on EVE Online as $name, and this computer can then read it.';
  }

  @override
  String characterTakeCaution(String name) {
    return 'From then on, only the app on this computer can read $name. Moving it back needs this computer. Don\'t wipe it or give it away before you do.';
  }

  @override
  String get characterTake => 'Move reading';

  @override
  String get characterTakeStart => 'Your Kaname server stops reading';

  @override
  String characterApproveAs(String name) {
    return 'You approve on EVE Online as $name';
  }

  @override
  String get characterTakeFinish => 'This computer can read it';

  @override
  String get characterMoving => 'Moving…';

  @override
  String get characterFinish => 'Finish later';

  @override
  String characterFinishMove(String name) {
    return 'Approve on EVE Online and Kaname goes on by itself. Nobody reads $name until you do.';
  }

  @override
  String characterMovePending(String name) {
    return 'Nobody reads $name until the move is finished.';
  }

  @override
  String characterLocalWait(String name) {
    return 'Finish on EVE Online in your browser. Kaname will notice. Approve as $name.';
  }

  @override
  String characterTakeFailed(String name) {
    return 'The move didn\'t go through. This computer didn\'t take over reading of $name.';
  }

  @override
  String get characterTakeCheck =>
      'Try again from this computer. If it stays like this, Kaname has no way to reset it yet.';

  @override
  String characterTakeRefused(String name) {
    return '$name can\'t be moved to this computer right now.';
  }

  @override
  String characterTaken(String name) {
    return 'This computer can now read $name';
  }

  @override
  String characterGiveQuestion(String name) {
    return 'Let your Kaname server read $name?';
  }

  @override
  String characterGiveTitle(String name) {
    return 'Let your Kaname server read $name';
  }

  @override
  String characterGiveInfo(String name) {
    return 'This computer stops reading $name first. Your Kaname server then needs an approval on EVE Online as $name. Until it has one, nobody reads it.';
  }

  @override
  String get characterGiveAction => 'Stop reading here';

  @override
  String get characterGave => 'This computer stopped reading';

  @override
  String get characterGiveFinish => 'Your Kaname server can read it';

  @override
  String get characterGiveUnconfirmed =>
      'Kaname couldn\'t confirm that the reading was given back.';

  @override
  String get characterTryHere => 'Try again from here.';

  @override
  String characterReturned(String name) {
    return 'Your Kaname server can now read $name';
  }

  @override
  String get characterPartial =>
      'No approval was saved. This computer has already given control back to your Kaname server.';

  @override
  String get accessDetails => 'Details';

  @override
  String accessDetailsFor(String name) {
    return 'Details for $name';
  }

  @override
  String get accountTitle => 'Account and characters';

  @override
  String get accountLink =>
      'Your characters, your access and where you\'re signed in';

  @override
  String get accountIntro => 'These characters share one Kaname account.';

  @override
  String get accountOne =>
      'Add your other characters and any of them signs you in here.';

  @override
  String accountMoreFor(String name) {
    return 'More for $name';
  }

  @override
  String get accountMain => 'Main';

  @override
  String get accountBlocked => 'Blocked';

  @override
  String get accountAddHint =>
      'Pick the alt on EVE Online. If EVE signs you in as your main, choose Switch character first.';

  @override
  String get accountAddPrivacy =>
      'Kaname asks for no permissions now. You can allow them later.';

  @override
  String accountAdded(String name) {
    return '$name added';
  }

  @override
  String accountAbsorbed(String name) {
    return '$name added, and its own Kaname account was closed. Any EVE permissions it has stay as they are. Undo takes it off this account but doesn\'t bring that one back.';
  }

  @override
  String get accountUndo => 'Undo';

  @override
  String get accountUndoSpoken => 'Undo available for 8 seconds.';

  @override
  String accountUndoing(String name) {
    return 'Taking $name off your account…';
  }

  @override
  String accountUndone(String name) {
    return '$name is off your account again';
  }

  @override
  String accountRetired(String name) {
    return '$name is off your account again. Its old Kaname account stays closed. Signing in as $name starts a new one.';
  }

  @override
  String accountTooLate(String name) {
    return 'It\'s too late to undo adding $name. Check your characters to see your account as it is now.';
  }

  @override
  String get accountUndoRefused =>
      'Kaname couldn\'t undo that. The server refused it, so it changed nothing. Check your characters to see your account as it is now.';

  @override
  String get accountOpen => 'Open';

  @override
  String get accountOpenPage => 'Open Account and characters';

  @override
  String accountUndoUnknown(String name) {
    return 'Kaname couldn\'t confirm that $name was taken off. Sign in again to see your account as it is now.';
  }

  @override
  String accountAlready(String name) {
    return '$name is already on this account. Nothing changed.';
  }

  @override
  String get accountSwitch =>
      'To add another one, choose Switch character on EVE Online.';

  @override
  String accountElsewhere(String name) {
    return '$name is linked to another Kaname account. Nothing changed.';
  }

  @override
  String accountOwnership(String name) {
    return '$name changed EVE accounts, so it wasn\'t added.';
  }

  @override
  String accountOwnershipHint(String name) {
    return 'Sign in to Kaname as $name once, then add it again.';
  }

  @override
  String get accountAddUnknown =>
      'Kaname couldn\'t confirm the change. Your account has been reloaded.';

  @override
  String get accountBeforeRetry =>
      'Check your characters before you try again.';

  @override
  String get accountAddLost =>
      'Kaname couldn\'t confirm the change. Your characters couldn\'t be reloaded either, so Kaname can\'t say whether one was added.';

  @override
  String accountMainWhy(String organisation, String name) {
    return 'Your main is the name $organisation sees for you. Making $name your main changes neither your access nor who you are signed in as.';
  }

  @override
  String accountMainEffect(String name) {
    return 'Making $name your main changes neither your access nor who you are signed in as.';
  }

  @override
  String get accountMaking => 'Making main…';

  @override
  String accountNewMain(String name) {
    return '$name is your main now';
  }

  @override
  String accountMainRefused(String name) {
    return 'Kaname couldn\'t change your main. It\'s still $name.';
  }

  @override
  String get accountMainUncertain => 'Kaname couldn\'t confirm your new main.';

  @override
  String accountMainOther(String name) {
    return 'Kaname couldn\'t make $name your main.';
  }

  @override
  String accountMainChanged(String name) {
    return 'Your main is $name now.';
  }

  @override
  String accountMainStill(String name) {
    return 'Your main is $name.';
  }

  @override
  String get accountMainGone => 'It is no longer on your account.';

  @override
  String get accountMainUnknown =>
      'Your characters couldn\'t be reloaded either, so Kaname can\'t say who your main is.';

  @override
  String accountMainBlocked(String name) {
    return 'This is your main. Make another character your main first, then you can remove $name.';
  }

  @override
  String accountOnly(String name) {
    return '$name is the only character on your account, so it can\'t be removed.';
  }

  @override
  String accountSelfRemoved(String name) {
    return '$name was removed from the account, so you are signed out here. Signing in as $name would start a new account.';
  }

  @override
  String accountOnlyMember(String name, String organisation) {
    return 'Only $name makes you a member of $organisation. Without it your member status ends.';
  }

  @override
  String get accountMemberEnds => 'Without it your member status ends.';

  @override
  String accountStaysGuest(String name) {
    return 'You stay a guest through $name.';
  }

  @override
  String accountOnlyGuest(String name) {
    return 'Only $name makes you a guest. Without it your guest status ends.';
  }

  @override
  String get accountDeletionInterrupted =>
      'Your sign-in ended. This computer had already deleted its EVE permission for one character. Sign in again to check your characters.';

  @override
  String get accountAdd => 'Add a character';

  @override
  String get accountRemove => 'Remove from account';

  @override
  String accountProgress(String shown, String total) {
    return 'Showing $shown of $total characters';
  }

  @override
  String accountComplete(String total) {
    return 'Showing all $total characters';
  }

  @override
  String accountLegacyTotal(String shown) {
    return 'Showing $shown characters';
  }

  @override
  String accountAppended(String progress) {
    return 'More characters loaded. $progress';
  }

  @override
  String get accountLoading => 'Loading your characters';

  @override
  String get accountPending => 'Loading…';

  @override
  String get accountRestarting => 'Loading your characters again';

  @override
  String get accountPageFailed => 'Kaname couldn\'t load more characters.';

  @override
  String get accountFailed => 'Kaname couldn\'t load your characters.';

  @override
  String get accountUnchanged => 'Nothing changed on your account.';

  @override
  String get accountLegacy =>
      'This Kaname server can\'t show corporations, why you have access or your groups yet. It also has no Undo after you add a character.';

  @override
  String get accountUpgrade => 'It needs an update from whoever runs it.';

  @override
  String get accountUseDetails =>
      'Open a character to see what Kaname may read and who reads it.';

  @override
  String get accountMoved =>
      'Something on your account changed, so the list starts again from the top. A character you saw before may now be further down.';

  @override
  String get accountRestartFailed =>
      'Kaname couldn\'t load the changed list. These cards are from before the change.';

  @override
  String get accountManaged => 'Managed on that computer';

  @override
  String accountBlockedHelp(String name) {
    return '$name is blocked on this Kaname. Ask an admin about it.';
  }

  @override
  String get accountEmpty => 'Nothing yet';

  @override
  String get accountPaused => 'Nothing right now';

  @override
  String accountNeeds(String name) {
    return 'Your Kaname server needs your approval on EVE Online before it can read $name.';
  }

  @override
  String get accountDrift =>
      'Skills needs your approval again, because this Kaname server\'s permission rules have changed.';

  @override
  String accountAllowFor(String name) {
    return 'Allow Skills again for $name';
  }

  @override
  String get accountSaved => 'Still saved on your Kaname server';

  @override
  String get accountMoving =>
      'A move to another computer isn\'t finished. Only that computer can continue it.';

  @override
  String get accountWaiting => 'Waiting for the move';

  @override
  String get accountUnconfirmed =>
      'Kaname couldn\'t confirm the move to this computer.';

  @override
  String accountStopped(String name) {
    return 'This computer has stopped reading $name. Your Kaname server may already have taken over.';
  }

  @override
  String get accountNoSkills =>
      'Nothing is read now, because Skills isn\'t allowed.';

  @override
  String accountRetryFor(String name) {
    return 'Try again for $name';
  }

  @override
  String get accountNoFacts =>
      'Kaname couldn\'t load what it may read, or who reads your characters.';

  @override
  String get accountRenew => 'Needs signing in again';

  @override
  String get accountSignAgain => 'Sign in again';

  @override
  String accountLocalOnly(String name) {
    return 'Only this computer reads $name, so no other device shows this.';
  }

  @override
  String get accountUnknownCorporation => 'Corporation not known yet';

  @override
  String get accountUnknownAlliance => 'Alliance not known yet';

  @override
  String get accountNotSaved => 'Not saved on your Kaname server';

  @override
  String accountStopFailed(String name) {
    return 'Kaname couldn\'t confirm that this computer stopped reading $name.';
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
  String get esiReadNativeSkills => 'Read skills in solo mode';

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
  String get esiDeviceHolder => 'This device holds solo skills access.';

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
  String get ownRequestsIntro =>
      'What Kaname asked EVE Online for your characters in the last seven days.';

  @override
  String get ownRequestsWhen => 'When';

  @override
  String get ownRequestsCharacter => 'Character';

  @override
  String get ownRequestsPurpose => 'What for';

  @override
  String get ownRequestsResult => 'Result';

  @override
  String get ownRequestsSkills => 'Read skills';

  @override
  String get ownRequestsUnnamed => 'A character on your account';

  @override
  String get ownRequestsAnswered => 'Answered';

  @override
  String get ownRequestsNotSent => 'Not sent';

  @override
  String get ownRequestsError => 'Failed';

  @override
  String ownRequestsStatus(int code) {
    return 'EVE Online answered $code';
  }

  @override
  String get ownRequestsNoAnswer => 'No answer';

  @override
  String get ownRequestsUnknownResult => 'Result not known';

  @override
  String get ownRequestsNotSentNote =>
      'Not sent means that Kaname held the request back before it reached EVE Online.';

  @override
  String get ownRequestsOlder => 'Show older requests';

  @override
  String get ownRequestsEnd =>
      'These are all of them. Kaname deletes a request after seven days.';

  @override
  String get ownRequestsLoading => 'Loading your requests';

  @override
  String get ownRequestsEmpty => 'No requests in the last seven days';

  @override
  String get ownRequestsEmptyDetail =>
      'They show here after Kaname reads something for you, such as skills.';

  @override
  String get ownRequestsFailed => 'Kaname couldn\'t load your requests.';

  @override
  String get ownRequestsOlderFailed => 'Kaname couldn\'t load older requests.';

  @override
  String ownRequestsSpoken(
    String time,
    String character,
    String purpose,
    String result,
  ) {
    return '$time, $character, $purpose, $result';
  }

  @override
  String requestToday(String time) {
    return 'Today $time';
  }

  @override
  String requestYesterday(String time) {
    return 'Yesterday $time';
  }

  @override
  String requestOnDate(String date, String time) {
    return '$date $time';
  }

  @override
  String get requestRefresh => 'Refresh';

  @override
  String get requestTryAgain => 'Try again';

  @override
  String get requestBusy => 'Kaname is busy right now. Try again in a moment.';

  @override
  String get requestAffiliation => 'Corporation and alliance of characters';

  @override
  String get requestCorporation => 'Corporation details';

  @override
  String get requestAlliance => 'Alliance details';

  @override
  String get installRequestTotalsIntro =>
      'How often this Kaname asked EVE Online';

  @override
  String get requestTotalsTitle => 'EVE requests';

  @override
  String get requestTotalsIntro =>
      'How often this Kaname asked EVE Online over five full days, counted by kind of request.';

  @override
  String get requestTotalsSkills => 'Skills';

  @override
  String get requestTotalsType => 'Request';

  @override
  String get requestTotalsRequests => 'Requests';

  @override
  String get requestTotalsExplanation =>
      'New totals come out once a day, after midnight EVE time. Requests for private data of a character, such as skills, are left out when only a few accounts made them, so that nobody can be recognised. Requests for public data, such as corporation details, are not limited in this way.';

  @override
  String get requestTotalsEmpty => 'No totals to show';

  @override
  String get requestTotalsEmptyDetail =>
      'The server doesn\'t say why. It may not have counted five full days yet, there may have been no requests in that time, or only a few accounts made private ones.';

  @override
  String get requestTotalsLoading => 'Loading the totals';

  @override
  String get requestTotalsFailed => 'Kaname couldn\'t load the totals.';

  @override
  String requestTotalsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString requests',
      one: '1 request',
    );
    return '$_temp0';
  }

  @override
  String requestTotalsErrors(String count) {
    return '$count failed';
  }

  @override
  String get requestTotalsNoneFailed => 'None failed';

  @override
  String requestTotalsSpoken(String operation, String requests, String failed) {
    return '$operation, $requests, $failed';
  }

  @override
  String get accessTitle => 'Access';

  @override
  String get accessManage => 'Manage access groups';

  @override
  String get accessLegacySearch => 'Access management';

  @override
  String get accessAdministrators => 'Administrators';

  @override
  String get accessCreate => 'Create group';

  @override
  String get accessNoSession => 'Sign in to a secure server to check access.';

  @override
  String get accessGroupName => 'Group name';

  @override
  String get accessArchive => 'Archive group';

  @override
  String get accessMembers => 'Members';

  @override
  String get accessManagers => 'Managers';

  @override
  String get accessRemove => 'Remove';

  @override
  String get accessYour => 'Your access';

  @override
  String accessNamed(String name) {
    return 'Your access in $name';
  }

  @override
  String get accessCoalition => 'your coalition';

  @override
  String get accessNoTree =>
      'This Kaname has no organisation set up yet, so nobody can be a member.';

  @override
  String get accessTreeMissing =>
      'Kaname doesn\'t know the name of its organisation yet.';

  @override
  String accessOutside(String name) {
    return 'Not a member of $name.';
  }

  @override
  String get accessAddKnown =>
      'If you have a character there, add it and your access updates.';

  @override
  String accessJoinNames(String first, String last) {
    return '$first and $last';
  }

  @override
  String accessThrough(String names) {
    return 'through $names.';
  }

  @override
  String accessInCompany(String names, String company) {
    return '$names in $company';
  }

  @override
  String accessSole(String names, String company) {
    return '$names, in $company';
  }

  @override
  String accessBoth(String names, String company) {
    return '$names, both in $company';
  }

  @override
  String accessAll(String names, String company) {
    return '$names, all in $company';
  }

  @override
  String accessOtherCharacters(String count) {
    return '$count more characters';
  }

  @override
  String get accessOtherCharacter => '1 more character';

  @override
  String accessOtherCorporations(String names, String count) {
    return '$names, in $count corporations';
  }

  @override
  String get accessYourGroups => 'Your groups';

  @override
  String accessOtherGroups(String count) {
    return 'and $count more groups';
  }

  @override
  String get accessOtherGroup => 'and 1 more group';

  @override
  String get accessCannotLoad => 'Kaname couldn\'t load your access.';

  @override
  String get accessYou => 'You';

  @override
  String get accessRemoveUnmatched => 'Remove anyway';

  @override
  String get accessRemoving => 'Removing…';

  @override
  String get accessStaticData => 'Manage static data';

  @override
  String get accessSharingPolicy => 'Manage sharing policy';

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
  String get adminAccessChecking => 'Checking what you may open…';

  @override
  String get adminAccessCheckingDetail =>
      'The page opens here as soon as Kaname knows.';

  @override
  String get adminAccessUnavailable =>
      'Kaname couldn\'t check what you may open';

  @override
  String get adminAccessUnavailableDetail =>
      'This page stays closed until it can.';

  @override
  String get adminAccessNeedsHttps =>
      'Admin needs a secure connection (https).';

  @override
  String get adminAccessRetry => 'Try again';

  @override
  String get adminPagesOpen => 'Open Admin pages';

  @override
  String get adminPagesClose => 'Close Admin pages';

  @override
  String get adminAccessDenied => 'You can\'t open this page';

  @override
  String get adminAccessDeniedDetail =>
      'It needs a right that your account doesn\'t have. If you need it, ask an admin of this Kaname.';

  @override
  String get adminAccessRevoked => 'You can\'t open this page any more';

  @override
  String get adminAccessRevokedDetail =>
      'Your rights changed while it was open. If you still need it, ask an admin of this Kaname.';

  @override
  String get installHealthTitle => 'Install health';

  @override
  String get installHealthOpen => 'Open Install health';

  @override
  String get installCheckNow => 'Check now';

  @override
  String get installNoAnswerYet => 'No answer yet';

  @override
  String get installNotKnown => 'Not known';

  @override
  String get installTileMissing => 'Kaname couldn\'t load this.';

  @override
  String get installNoAnswer => 'Kaname got no answer from the server.';

  @override
  String get installNoAnswerDetail =>
      'It may be down, or your connection may be.';

  @override
  String installVersionChecked(String version, String time) {
    return 'Server version $version · Checked $time';
  }

  @override
  String installLastTried(String time) {
    return 'Last tried $time';
  }

  @override
  String installTimeAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minutes ago',
      one: '1 minute ago',
      zero: 'just now',
    );
    return '$_temp0';
  }

  @override
  String installTodayAt(String time) {
    return 'today at $time';
  }

  @override
  String get installCheckedAllFine => 'Checked. Everything is fine.';

  @override
  String installCheckedProblems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Checked. $count problems.',
      one: 'Checked. 1 problem.',
    );
    return '$_temp0';
  }

  @override
  String get installDatabase => 'Database';

  @override
  String get installCache => 'Cache';

  @override
  String get installDatabaseUp => 'The server reaches Postgres.';

  @override
  String get installDatabaseDown =>
      'The server can\'t reach Postgres. Signing in and most pages fail until it can.';

  @override
  String get installCacheUp => 'The server reaches Redis.';

  @override
  String get installCacheDown =>
      'The server can\'t reach Redis. Live updates and background work may stop until it can.';

  @override
  String get installStaticOpen => 'Open Static data';

  @override
  String get installAskStaticAdmin => 'Ask a static-data admin.';

  @override
  String get installNotImported => 'Not imported';

  @override
  String get installNotImportedDetail =>
      'This server has no static data yet. Item names and the search stay empty until it has.';

  @override
  String get installNewerWaiting => 'Newer build waiting';

  @override
  String installNewerWaitingDetail(int active, int waiting) {
    return 'Build $active is active. Build $waiting is ready, and auto-update is off.';
  }

  @override
  String get installLastUpdateFailed => 'Last update failed';

  @override
  String installLastUpdateFailedDetail(int active, String time) {
    return 'Build $active is still active. The last update failed $time.';
  }

  @override
  String get installRestartNeeded => 'Restart needed';

  @override
  String get installStaticStuck =>
      'Work on static data is stuck. Restart the server.';

  @override
  String installBuildAutoOn(int build) {
    return 'Build $build is active. Auto-update is on.';
  }

  @override
  String installBuildAutoOff(int build) {
    return 'Build $build is active. Auto-update is off.';
  }

  @override
  String get installSweepTitle => 'Affiliation check';

  @override
  String get installSweepDisabled => 'Not set up';

  @override
  String get installSweepDisabledDetail =>
      'This server isn\'t set up to look up corporations and alliances. Member states stay as they are, even when someone leaves.';

  @override
  String get installSweepNeeds =>
      'It needs Redis, background jobs and a service secret on the server.';

  @override
  String get installSweepNotRun => 'Not run yet';

  @override
  String get installSweepNotRunDetail =>
      'It hasn\'t run since the server started. It starts by itself and then repeats, as a rule once an hour.';

  @override
  String get installSweepRunning => 'Running';

  @override
  String installSweepRunningDetail(String time) {
    return 'Started $time.';
  }

  @override
  String get installSweepFinished => 'Finished';

  @override
  String installSweepFinishedDetail(String time) {
    return 'Ran $time. It looks up the corporation and alliance of every character, as a rule once an hour.';
  }

  @override
  String get installSweepSkipped => 'Some skipped';

  @override
  String installSweepSkippedDetail(String time) {
    return 'Ran $time, but skipped some characters. They keep the corporation and alliance that Kaname saw last. The next run tries them again.';
  }

  @override
  String get installSweepFailed => 'Failed';

  @override
  String installSweepFailedDetail(String time) {
    return 'The run stopped $time, before the end. Some characters may be up to date, and the others keep what Kaname saw last. The next run starts over.';
  }

  @override
  String get installTreeTitle => 'Organisation tree';

  @override
  String get installTreeSubtitle => 'Which corporations belong to this Kaname.';

  @override
  String get installRulesTitle => 'Member-state rules';

  @override
  String get installRulesSubtitle =>
      'What makes a character a member or a guest.';

  @override
  String get installServerSetting => 'Set on the server';

  @override
  String installServerSettingDetail(String setting) {
    return 'You can read this here but not change it. Whoever runs the server sets it with $setting and restarts Kaname.';
  }

  @override
  String get installTreeAlliance => 'Your organisation is an alliance';

  @override
  String get installTreeAllianceDetail =>
      'Every corporation in the alliance belongs to it.';

  @override
  String get installTreeCorporation => 'Your organisation is a corporation';

  @override
  String get installTreeCorporationDetail =>
      'Only this corporation belongs to it.';

  @override
  String installTreeCoalition(int count) {
    return 'Your organisation is a coalition of $count alliances';
  }

  @override
  String get installTreeCoalitionDetail =>
      'Every corporation in these alliances belongs to it.';

  @override
  String get installTreeMissing => 'No organisation is set';

  @override
  String get installTreeMissingDetail =>
      'Nobody can be a member until whoever runs the server sets one. A guest rule still works without it.';

  @override
  String get installAlliance => 'Alliance';

  @override
  String get installCorporation => 'Corporation';

  @override
  String installWithTicker(String kind, String ticker) {
    return '$kind · $ticker';
  }

  @override
  String get installUnknownAlliance => 'An alliance without a known name';

  @override
  String get installUnknownCorporation => 'A corporation without a known name';

  @override
  String get installNoName =>
      'EVE Online gave no name for it. The setting works all the same.';

  @override
  String get installAlliancePending => 'An alliance';

  @override
  String get installCorporationPending => 'A corporation';

  @override
  String get installNamePendingDetail => 'Its name is still loading.';

  @override
  String get installNamesPending => 'Some names are still loading.';

  @override
  String get installRefreshNames => 'Refresh names';

  @override
  String get installRefreshingNames => 'Refreshing…';

  @override
  String get installNamesFailed => 'Kaname couldn\'t refresh the names.';

  @override
  String get installNamesLoaded => 'All names loaded.';

  @override
  String get installShowMore => 'Show more';

  @override
  String get installMoreLoaded => 'More loaded';

  @override
  String get installMoreFailed => 'Kaname couldn\'t load the rest of the list.';

  @override
  String get installRestartedList =>
      'The settings on the server changed, so the list starts again from the top.';

  @override
  String get installTreeFailed =>
      'Kaname couldn\'t load the organisation tree.';

  @override
  String get installRulesFailed =>
      'Kaname couldn\'t load the member-state rules.';

  @override
  String get installRulesOrder =>
      'Kaname takes the first rule that fits a character, from the top down.';

  @override
  String get installRuleCorporations => 'Corporations';

  @override
  String get installRuleAlliances => 'Alliances';

  @override
  String get installRuleRest => 'The rest of your organisation';

  @override
  String installRuleNumbered(int number, String group) {
    return '$number. $group';
  }

  @override
  String installAnyoneElseIn(String name) {
    return 'Anyone else in $name';
  }

  @override
  String get installAnyoneElseCoalition => 'Anyone else in your coalition';

  @override
  String installAnyOfAlliances(int count) {
    return 'Any of its $count alliances';
  }

  @override
  String get installWholeOrganisation => 'Your whole organisation';

  @override
  String get installEveryoneElse => 'Everyone else';

  @override
  String get installAnyOtherCharacter => 'Any other character';

  @override
  String get installNoRuleFits => 'No rule fits';

  @override
  String get installRuleMember => 'Member';

  @override
  String get installRuleGuest => 'Guest';

  @override
  String get installRuleNeither => 'Neither';

  @override
  String get installOnlyInTreeMember =>
      'Only a character inside your organisation can be a member. For anyone outside it, a rule that says Member gives nothing.';

  @override
  String get installNoRules => 'No rules are set';

  @override
  String get installNoRulesDetail =>
      'Nobody is a member or a guest, not even in your organisation. Access then comes only from groups.';

  @override
  String get installNoTreeNoMembers =>
      'No organisation is set, so nobody can be a member.';

  @override
  String get installGuestStillWorks => 'Guest rules still work.';

  @override
  String get installRuleNoEffect => 'No effect';

  @override
  String installRuleSays(String state) {
    return 'The rule says $state.';
  }

  @override
  String get pageLicences => 'Licences';

  @override
  String get pageChangeReport => 'Game data changes';

  @override
  String get corpCheckingDetail => 'One moment.';

  @override
  String get corpUnavailable => 'Kaname couldn\'t check your access';

  @override
  String get corpUnavailableDetail =>
      'This page opens when the server has confirmed that you may see it.';

  @override
  String get corpOldServer =>
      'This Kaname server can\'t manage groups from this app yet.';

  @override
  String get corpOldServerDetail =>
      'It needs an update from whoever runs it. The groups and what they give stay as they are.';

  @override
  String get corpGone => 'This group isn\'t here';

  @override
  String get corpGoneDetail =>
      'Someone archived it, or the address is wrong. An archived group gives nobody rights.';

  @override
  String get corpNotManaged => 'You can\'t open this group';

  @override
  String get corpNotManagedDetail => 'It\'s gone, or you don\'t manage it.';

  @override
  String get corpReturn => 'Go to Groups and access';

  @override
  String get corpLoading => 'Loading groups';

  @override
  String get corpLoadFailed => 'Kaname couldn\'t load the groups.';

  @override
  String get corpAdminIntro =>
      'A group gives its members rights in Kaname, on top of what every member has.';

  @override
  String get corpDelegateIntro =>
      'The groups you manage. You can add and remove their members.';

  @override
  String get corpAll => 'Every right on this Kaname';

  @override
  String get corpNoRights => 'No rights yet';

  @override
  String get corpNoGroups => 'No groups yet';

  @override
  String get corpNoGroupsDetail =>
      'Make one for each job you want to hand over, such as looking after static data.';

  @override
  String get corpLoadMoreFailed => 'Kaname couldn\'t load more groups.';

  @override
  String corpMoreGroups(String n) {
    return '$n more groups shown.';
  }

  @override
  String corpMorePeople(String n) {
    return '$n more people shown.';
  }

  @override
  String get corpGroup => 'Group';

  @override
  String get corpLoadingGroup => 'Loading the group';

  @override
  String get corpFailedGroup => 'Kaname couldn\'t load this group.';

  @override
  String get corpBack => 'Back to Groups and access';

  @override
  String corpShowAll(String n) {
    return 'Show all $n';
  }

  @override
  String get corpNeither => 'Neither member nor guest';

  @override
  String get corpAdminIntroDetail =>
      'Administrators have every right on this Kaname.';

  @override
  String get corpYouManage => 'You manage this group';

  @override
  String get corpAdminDecides => 'An admin decides what this group may do.';

  @override
  String get corpNoMembers => 'No members';

  @override
  String get corpOneMember => '1 member';

  @override
  String corpMembers(String n) {
    return '$n members';
  }

  @override
  String get corpNoManagers => 'No managers';

  @override
  String get corpOneManager => '1 manager';

  @override
  String corpManagers(String n) {
    return '$n managers';
  }

  @override
  String get corpEmptyMembers => 'Nobody is in this group yet.';

  @override
  String get corpEmptyRights =>
      'This group gives nothing yet. Tick what its members may do.';

  @override
  String get corpEmptyManagers =>
      'No managers. Only access admins can change the members.';

  @override
  String get corpPeopleFailed => 'Kaname couldn\'t load more people.';

  @override
  String get corpUnknown => 'No character name';

  @override
  String get corpUnknownDetail => 'Kaname knows no character of this account';

  @override
  String get corpUnknownSpoken => 'Account without a character name';

  @override
  String get corpHidden => 'No name to show';

  @override
  String get corpHiddenDetail => 'An admin may be able to see who this is.';

  @override
  String get corpHiddenSpoken => 'Member without a name to show';

  @override
  String corpDuplicate(String i, String n) {
    return '$i of $n with this name';
  }

  @override
  String corpPosition(String i, String n) {
    return '$i of $n';
  }

  @override
  String get corpRights => 'What this group may do';

  @override
  String get corpAdminRights => 'What administrators may do';

  @override
  String get corpSharingDetail =>
      'choose what members are asked to share, and who may see it';

  @override
  String get corpSharingSpoken =>
      'Manage sharing policy, choose what members are asked to share, and who may see it';

  @override
  String get corpStaticDetail =>
      'update it, roll it back and set updates to run by themselves';

  @override
  String get corpOnTop => 'Members get this on top of what every member has.';

  @override
  String get corpManagerHelp =>
      'Managers can add and remove members. They see nothing else of this group, and managing it doesn\'t make them members.';

  @override
  String get corpNoSignIn => 'Can\'t sign in to Kaname now';

  @override
  String get corpLoadingMembers => 'Loading members';

  @override
  String get corpFailedMembers => 'Kaname couldn\'t load the members.';

  @override
  String get corpLoadingManagers => 'Loading managers';

  @override
  String get corpFailedManagers => 'Kaname couldn\'t load the managers.';

  @override
  String get corpLoadingAdministrators => 'Loading administrators';

  @override
  String get corpFailedAdministrators =>
      'Kaname couldn\'t load the administrators.';

  @override
  String get corpNew => 'New group';

  @override
  String get corpRename => 'Rename';

  @override
  String corpRenameWhat(String name) {
    return 'Rename $name';
  }

  @override
  String get corpSaveName => 'Save name';

  @override
  String corpRenamed(String name) {
    return 'Renamed to $name.';
  }

  @override
  String get corpBlank => 'Enter a name.';

  @override
  String get corpLong => 'Use at most 80 characters.';

  @override
  String get corpTaken => 'Another group has this name.';

  @override
  String get corpCreating => 'Creating…';

  @override
  String get corpCreatingSpoken => 'Creating the group.';

  @override
  String get corpNotCreated => 'The group wasn\'t created.';

  @override
  String get corpNotRenamed => 'The name wasn\'t changed.';

  @override
  String get corpCouldNot => 'Kaname couldn\'t do it right now.';

  @override
  String corpCreateUnknown(String name) {
    return 'Kaname didn\'t answer, so it isn\'t clear whether $name was created.';
  }

  @override
  String get corpNameUnknown =>
      'Kaname didn\'t answer, so it isn\'t clear whether the new name was saved.';

  @override
  String corpArchiveWhat(String name) {
    return 'Archive $name?';
  }

  @override
  String corpLoseRight(String n, String what) {
    return 'The group lets its $n members $what. That ends, but something else, such as another group, may still give them the same.';
  }

  @override
  String corpLoseOne(String what) {
    return 'The group lets its 1 member $what. That ends, but something else, such as another group, may still give them the same.';
  }

  @override
  String corpLoseManagers(String n) {
    return 'Its $n managers lose the group.';
  }

  @override
  String get corpLoseManager => 'Its 1 manager loses the group.';

  @override
  String get corpPermanent =>
      'The lists of members and managers are deleted. You can\'t undo this, and the group can\'t be opened again.';

  @override
  String get corpArchiving => 'Archiving…';

  @override
  String get corpArchivingSpoken => 'Archiving the group.';

  @override
  String corpNotArchived(String name) {
    return '$name wasn\'t archived.';
  }

  @override
  String get corpArchiveFailed =>
      'Kaname couldn\'t do it right now. The group and its members are as before.';

  @override
  String corpArchiveUnknown(String name) {
    return 'Kaname didn\'t answer, so it isn\'t clear whether $name was archived.';
  }

  @override
  String get corpNoRightsMaybe => 'It may already give nobody rights.';

  @override
  String corpArchived(String name) {
    return '$name was archived.';
  }

  @override
  String get corpRefused => 'The server refused this change.';

  @override
  String corpCurrent(String name) {
    return 'The boxes show what $name may do now.';
  }

  @override
  String get corpFailed => 'Kaname couldn\'t save this.';

  @override
  String get corpEffective => 'The box shows what is in force.';

  @override
  String get corpSaveUnknown =>
      'Kaname didn\'t answer, so it isn\'t clear whether this was saved.';

  @override
  String corpGrantUnknown(String name, String what) {
    return '$name may or may not be able to $what now.';
  }

  @override
  String corpNotKnown(String right) {
    return '$right, not known';
  }

  @override
  String get corpCheckedSaved => 'Checked. The change was saved.';

  @override
  String get corpNotSaved => 'Checked. The change wasn\'t saved.';

  @override
  String get corpCheck => 'Check';

  @override
  String get corpClose => 'Close';

  @override
  String get corpCancel => 'Cancel';

  @override
  String get corpSaved => 'Saved';

  @override
  String get corpSaving => 'Saving…';

  @override
  String get corpAddMember => 'Add a member';

  @override
  String get corpAddManager => 'Add a manager';

  @override
  String get corpAddAdministrator => 'Add an administrator';

  @override
  String get corpFind => 'Find';

  @override
  String get corpFindAgain => 'Find again';

  @override
  String get corpSearchAgain => 'Search again';

  @override
  String get corpAdminHint =>
      'Add people by any of their characters\' names. Kaname adds their whole account, and they keep access whichever character they sign in with.';

  @override
  String get corpManagerHint =>
      'Type a character\'s full name. Capitals don\'t matter. Kaname adds the person\'s whole account, and they keep access whichever character they sign in with.';

  @override
  String get corpShort => 'Type at least three letters.';

  @override
  String get corpFullName => 'Type the character\'s full name.';

  @override
  String get corpSearching => 'Searching…';

  @override
  String get corpFinding => 'Finding…';

  @override
  String get corpSearchFailed => 'Kaname couldn\'t search.';

  @override
  String get corpLimit => 'Too many searches in a short time.';

  @override
  String get corpWait => 'Wait a minute, then try again.';

  @override
  String get corpMain => 'Main';

  @override
  String corpAlt(String name) {
    return 'Alt of $name';
  }

  @override
  String corpFound(String n) {
    return '$n people found.';
  }

  @override
  String get corpOneFound => '1 person found.';

  @override
  String corpExact(String name) {
    return '$name found.';
  }

  @override
  String corpMoreShown(String n) {
    return '$n shown, more people match. Type more letters.';
  }

  @override
  String get corpSameSpoken => 'Some have the same name.';

  @override
  String corpSame(String name) {
    return 'More than one character here is called $name. Not sure who is who? Search for another character of the same person.';
  }

  @override
  String get corpNarrow =>
      'More people match. Type more letters to narrow it down.';

  @override
  String corpNoResult(String query) {
    return 'Nobody on this Kaname matches \"$query\".';
  }

  @override
  String corpNoExact(String query) {
    return 'Nobody on this Kaname is called \"$query\".';
  }

  @override
  String get corpNoResultDetail =>
      'Type a name from the start of a word. The person has to sign in to this Kaname once before you can find them.';

  @override
  String get corpNoExactDetail =>
      'Check the spelling and type the whole name. The person has to sign in to this Kaname once before you can find them.';

  @override
  String corpAmbiguous(String query) {
    return 'Kaname can\'t tell which \"$query\" you mean.';
  }

  @override
  String get corpAmbiguousDetail =>
      'More than one character here has this name, so nobody was added. Type the name of another of their characters, or ask an admin to add them.';

  @override
  String get corpAssigned => 'In this group';

  @override
  String get corpManages => 'Manages this group';

  @override
  String get corpIsAdmin => 'An administrator';

  @override
  String get corpAdd => 'Add';

  @override
  String corpAddWho(String name) {
    return 'Add $name';
  }

  @override
  String get corpAdding => 'Adding…';

  @override
  String corpAddingWho(String name) {
    return 'Adding $name.';
  }

  @override
  String get corpUndo => 'Undo';

  @override
  String corpAdded(String name, String group) {
    return '$name was added to $group.';
  }

  @override
  String corpNowManages(String name, String group) {
    return '$name now manages $group.';
  }

  @override
  String corpNowAdmin(String name) {
    return '$name is now an administrator.';
  }

  @override
  String get corpMoved => 'Nobody was added.';

  @override
  String corpMovedDetail(String name) {
    return '$name changed on this Kaname after you searched. Search again and check who it is now.';
  }

  @override
  String corpNotAdded(String name) {
    return '$name wasn\'t added.';
  }

  @override
  String corpAddUnknown(String name) {
    return 'Kaname didn\'t answer, so it isn\'t clear whether $name was added.';
  }

  @override
  String corpAbsent(String name, String group) {
    return 'Checked. $name isn\'t in $group.';
  }

  @override
  String corpRemoved(String name, String group) {
    return '$name was removed from $group.';
  }

  @override
  String corpNoLonger(String name, String group) {
    return '$name no longer manages $group.';
  }

  @override
  String corpRemoveFailed(String name) {
    return '$name wasn\'t removed.';
  }

  @override
  String corpStill(String group) {
    return 'Kaname couldn\'t do it right now. They still have what $group gives.';
  }

  @override
  String corpRemoveUnknown(String name) {
    return 'Kaname didn\'t answer, so it isn\'t clear whether $name was removed.';
  }

  @override
  String corpMayStill(String group) {
    return 'They may still have what $group gives.';
  }

  @override
  String corpPresent(String name, String group) {
    return 'Checked. $name is still in $group.';
  }

  @override
  String corpAltSpoken(String name) {
    return 'alt of $name';
  }

  @override
  String get corpKeepSecond =>
      'Keep a second administrator on a separate account. The last active one can\'t be removed.';

  @override
  String get corpAdminAction => 'Manage groups and access';

  @override
  String get corpAdminGroups => 'every group, and who is an administrator';

  @override
  String get corpHealth => 'See the health of this install';

  @override
  String get corpHealthDetail =>
      'with the organisation tree and the member-state rules';

  @override
  String get corpTotals => 'See EVE request totals';

  @override
  String get corpTotalsDetail => 'for the whole server, without names';

  @override
  String get corpAdminFixed =>
      'These rights belong to administrators and can\'t be changed here.';

  @override
  String get corpOnlyOne => 'Only one administrator can sign in.';

  @override
  String get corpOnlyOneDetail =>
      'If they lose access, nobody can manage this Kaname. Add a second one on a separate account.';

  @override
  String corpAppoint(String name) {
    return 'Make $name an administrator?';
  }

  @override
  String get corpWhole =>
      'Their whole account gets every right on this Kaname. They can manage all groups and remove other administrators, you too.';

  @override
  String get corpMakeAdmin => 'Make administrator';

  @override
  String get corpChose =>
      'More than one character here has this name. You chose:';

  @override
  String get corpChoseRow =>
      'More than one row in this list has this name. You chose:';

  @override
  String get corpIneligible =>
      'None of their characters can sign in to Kaname now, and an administrator must be able to.';

  @override
  String corpConfirmRemove(String name, String group) {
    return 'Remove $name from $group?';
  }

  @override
  String corpConfirmManager(String name, String group) {
    return 'Remove $name as a manager of $group?';
  }

  @override
  String corpMayManage(String group, String what) {
    return '$group lets its members $what.';
  }

  @override
  String get corpWholeLeaves =>
      'The whole account leaves the group. Something else, such as another group, may still give them the same.';

  @override
  String get corpYouLeave =>
      'Your whole account leaves the group. Something else, such as another group, may still give you the same.';

  @override
  String get corpNoGrant =>
      'The group gives no rights yet. The whole account leaves it.';

  @override
  String get corpNoGrantYou =>
      'The group gives no rights yet. Your whole account leaves it.';

  @override
  String get corpOnlyAccess =>
      'They are neither a member nor a guest. If this group is their only way into Kaname, they can\'t open it any more.';

  @override
  String get corpDelegateWarning =>
      'The whole account leaves the group and gets nothing through it any more. Something else, such as another group, may still give them the same.';

  @override
  String get corpDelegateSelf =>
      'Your whole account leaves the group and gets nothing through it any more. Something else, such as another group, may still give you the same.';

  @override
  String get corpIfOnly =>
      'If this group is their only way into Kaname, they can\'t open it any more.';

  @override
  String get corpYouOnly =>
      'If this group is your only way into Kaname, you can\'t open it any more.';

  @override
  String get corpLoseDelegation =>
      'They can no longer add or remove its members, unless they are also an administrator. If they are also a member, they stay one.';

  @override
  String get corpLoseYourDelegation =>
      'You can no longer add or remove its members, unless you are also an administrator. If you are also a member, you stay one.';

  @override
  String get corpIfDelegation =>
      'If managing this group is their only way into Kaname, they can\'t open it any more.';

  @override
  String get corpIfYourDelegation =>
      'If managing this group is your only way into Kaname, you can\'t open it any more.';

  @override
  String get corpRemoveManager => 'Remove as manager';

  @override
  String get corpAdminCan => 'Administrators can:';

  @override
  String get corpManageAccess => 'manage groups and access';

  @override
  String get corpManageStatic => 'manage static data';

  @override
  String get corpManageSharing => 'manage the sharing policy';

  @override
  String get corpOpenAdmin => 'open the Admin pages';

  @override
  String get corpAdminLeaves =>
      'The whole account leaves the group. Something else, such as another group, may still give them some of this.';

  @override
  String get corpYourself => 'yourself';

  @override
  String get corpSelfWarning =>
      'Administrators have every right on this Kaname. You leave the group at once, but something else, such as another group, may still give you some of its rights. This page closes, and you can\'t add yourself back.';

  @override
  String get corpRemoveSelf => 'Remove myself';

  @override
  String corpRemoving(String name) {
    return 'Removing $name.';
  }

  @override
  String get corpNotResolved =>
      'Kaname doesn\'t know yet whether this person was removed.';

  @override
  String get corpNoAccount => 'Kaname can\'t show whose account this is.';

  @override
  String get corpNoCharacter => 'It knows no character of it.';

  @override
  String get corpGivesNothing => 'The group gives no rights yet.';

  @override
  String get corpOtherGroup =>
      'Something else, such as another group, may still give this account the same.';

  @override
  String get corpCannotReAdd =>
      'You can\'t find it by name, so you can\'t add it back.';

  @override
  String get corpUnknownToYou => 'Kaname can\'t show you who this is.';

  @override
  String get corpMayKnow =>
      'An admin may be able to see it. Ask one first if you aren\'t sure.';

  @override
  String get corpFullToAdd =>
      'To add them back, you need the full name of one of their characters.';

  @override
  String get corpThisMember => 'this member';

  @override
  String get corpThisMemberUpper => 'This member';

  @override
  String get corpThisAccount => 'this account';

  @override
  String get corpThisAccountUpper => 'This account';

  @override
  String get corpRemoveHidden => 'Remove the member without a name to show';

  @override
  String get corpRemoveUnknownAccount =>
      'Remove the account without a character name';

  @override
  String corpRemoveLabel(String name) {
    return 'Remove $name';
  }

  @override
  String corpLast(String name) {
    return '$name is the last active administrator.';
  }

  @override
  String get corpNeedAdmin => 'Without one, nobody could manage this Kaname.';

  @override
  String get corpOthers => 'The others on the list can\'t sign in.';

  @override
  String get corpAppointFirst => 'Add another administrator first.';

  @override
  String get pageAccessManagement => 'Groups and access';

  @override
  String get corpPeople => 'People';

  @override
  String get corpRules => 'Rules';

  @override
  String get pageSharingPolicy => 'Sharing policy';

  @override
  String get sharingIntro =>
      'What this Kaname asks members to share, and who may see it.';

  @override
  String get sharingEdit => 'Edit policy';

  @override
  String get sharingMake => 'Make a policy';

  @override
  String get sharingNone => 'No sharing policy yet';

  @override
  String get sharingNoneDetail =>
      'Kaname asks for no EVE permissions, and nobody sees another member\'s data. Make a policy to choose what members are asked to share.';

  @override
  String get sharingNotice => 'Nobody sees another member\'s data yet';

  @override
  String get sharingNoticeDetail =>
      'Members have to agree first, and this Kaname can\'t ask them yet. Until then, the policy only decides which EVE permissions Kaname asks for.';

  @override
  String sharingVersionSaved(String version, String when) {
    return 'Version $version, saved $when';
  }

  @override
  String sharingVersionImported(String version, String when) {
    return 'Version $version, taken over from this server\'s settings on $when';
  }

  @override
  String get sharingShowHistory => 'Earlier versions';

  @override
  String get sharingHideHistory => 'Hide earlier versions';

  @override
  String get sharingTable => 'The policy';

  @override
  String get sharingColumnKind => 'Kind of data';

  @override
  String get sharingColumnLevel => 'Asked for';

  @override
  String get sharingColumnAudience => 'Who may see it';

  @override
  String get sharingColumnKept => 'Kept for';

  @override
  String get sharingCharacters => 'Characters and alts';

  @override
  String get sharingCharactersDetail => 'Which characters belong to one person';

  @override
  String get sharingCorporation => 'Corporation and alliance';

  @override
  String get sharingCorporationDetail => 'Of each character';

  @override
  String get sharingState => 'Member state and groups';

  @override
  String get sharingStateDetail =>
      'Member or guest, and the groups they are in';

  @override
  String get sharingHistory => 'EVE request history';

  @override
  String get sharingHistoryDetail => 'What Kaname asked EVE for them, and when';

  @override
  String get sharingSkills => 'Skills';

  @override
  String get sharingSkillsDetail =>
      'Trained skills, read from EVE with the pilot\'s permission';

  @override
  String get sharingRequired => 'Required';

  @override
  String get sharingOptional => 'Optional';

  @override
  String get sharingNever => 'Never';

  @override
  String get sharingAdministrators => 'Administrators';

  @override
  String get sharingEveryMember => 'Every member';

  @override
  String get sharingEveryMemberInList => 'every member';

  @override
  String get sharingEveryMemberDetail =>
      'Everyone whose member state is Member. Not guests.';

  @override
  String get sharingOnlyMember => 'Only the member';

  @override
  String get sharingOnlyMemberInList => 'only the member';

  @override
  String sharingListAnd(String first, String last) {
    return '$first, $last';
  }

  @override
  String sharingEqualName(String name, String place, String count) {
    return '$name ($place of $count)';
  }

  @override
  String get sharingCurrentOnly => 'Current only';

  @override
  String sharingDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get sharingNeverShared => 'Never shared';

  @override
  String get sharingNeverSharedDetail =>
      'Signed-in devices and EVE permissions. Only the pilot sees their own.';

  @override
  String get sharingArchivedTag => 'archived';

  @override
  String sharingArchivedName(String name) {
    return '$name (archived)';
  }

  @override
  String get sharingArchivedNote =>
      'An archived group is still named here. Nobody gets access through it.';

  @override
  String get sharingLoading => 'Loading the sharing policy';

  @override
  String get sharingLoadFailed => 'Kaname couldn\'t load the sharing policy.';

  @override
  String get sharingEditTitle => 'Edit the policy';

  @override
  String get sharingEditIntro => 'Nothing changes until you review and save.';

  @override
  String get sharingChangedTag => 'Changed';

  @override
  String sharingLevelOf(String kind) {
    return '$kind, asked for';
  }

  @override
  String get sharingRequiredDetail => 'Every member has to share it.';

  @override
  String get sharingOptionalDetail => 'Each member decides.';

  @override
  String get sharingNeverDetail =>
      'Members aren\'t asked for it, and nobody else sees it.';

  @override
  String get sharingNeverSkills =>
      'Kaname doesn\'t read skills. Pilots can\'t read their own here either.';

  @override
  String get sharingAudience => 'Who may see it, besides the member';

  @override
  String get sharingAddGroup => 'Add a group';

  @override
  String sharingRemoveGroup(String name) {
    return 'Remove $name';
  }

  @override
  String get sharingUnsaved => 'Your changes aren\'t saved yet.';

  @override
  String get sharingUnchanged =>
      'Nothing has changed, so there is nothing to save.';

  @override
  String get sharingReviewChanges => 'Review changes';

  @override
  String sharingPickTitle(String kind) {
    return 'Groups that may see $kind';
  }

  @override
  String get sharingPickDetail =>
      'The group\'s members see it, and its managers can add people to the group.';

  @override
  String sharingPickLimit(String n) {
    return 'You can choose up to $n groups.';
  }

  @override
  String get sharingPickLoading => 'Loading the groups';

  @override
  String get sharingPickFailed => 'Kaname couldn\'t load the groups.';

  @override
  String get sharingPickNoneDetail =>
      'An admin can make groups in Groups and access.';

  @override
  String get sharingShowMore => 'Show more';

  @override
  String get sharingDone => 'Done';

  @override
  String get sharingDiscardTitle => 'Discard your changes?';

  @override
  String get sharingDiscardDetail => 'This only clears the form.';

  @override
  String get sharingKeepEditing => 'Keep editing';

  @override
  String get sharingDiscard => 'Discard changes';

  @override
  String get sharingReviewTitle => 'Save this policy?';

  @override
  String sharingAskedFor(String after) {
    return 'Asked for: $after.';
  }

  @override
  String sharingAskedForWas(String after, String before) {
    return 'Asked for: $after. It was $before.';
  }

  @override
  String sharingSeenBy(String after) {
    return 'Who may see it: $after.';
  }

  @override
  String sharingSeenByWas(String after, String before) {
    return 'Who may see it: $after. It was $before.';
  }

  @override
  String sharingBecomes(String version) {
    return 'It becomes version $version and applies at once. Nobody sees another member\'s data until members can agree.';
  }

  @override
  String get sharingAgain => 'Pilots have to allow Skills again';

  @override
  String get sharingAgainDetail =>
      'Permissions given under another choice stop working. Pilots allow Skills again in Account and characters. A permission that is still saved from an earlier time with this choice works again.';

  @override
  String get sharingStops => 'Kaname stops reading skills';

  @override
  String get sharingStopsDetail =>
      'Nobody can read skills here any more, not even their own. If you change it back later, permissions that are still saved work again.';

  @override
  String get sharingSave => 'Save policy';

  @override
  String get sharingSavingSpoken => 'Saving the policy';

  @override
  String sharingSavedSpoken(String version) {
    return 'Saved. Version $version is in use.';
  }

  @override
  String get sharingNotSaved => 'The policy wasn\'t saved.';

  @override
  String get sharingNotSavedDetail =>
      'Kaname couldn\'t do it right now. Your changes are still here.';

  @override
  String get sharingNotSavedYet => 'The policy isn\'t saved yet.';

  @override
  String get sharingNotSavedYetDetail =>
      'This try failed, but the first one may still arrive. Your changes are still here.';

  @override
  String get sharingNoAnswer =>
      'Kaname didn\'t answer, so it isn\'t clear whether the policy was saved.';

  @override
  String get sharingNoAnswerDetail => 'Check before you try again.';

  @override
  String get sharingChecking => 'Checking…';

  @override
  String get sharingCheckedSaved => 'Checked. The policy was saved.';

  @override
  String get sharingCheckedNotYet => 'Checked. The policy isn\'t saved yet.';

  @override
  String get sharingCheckedNotYetDetail =>
      'The first try may still arrive. You can save again, and it counts only once.';

  @override
  String get sharingConflict => 'The policy has changed';

  @override
  String sharingConflictDetail(String version) {
    return 'Version $version is in use now, and it\'s different from yours.';
  }

  @override
  String get sharingOpenNew => 'Open the new version';

  @override
  String get sharingKeepChanges => 'Keep my changes';

  @override
  String sharingCompared(String version) {
    return 'Compared with version $version:';
  }

  @override
  String sharingGroupsGone(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names were archived, so they\'re no longer in your changes.',
      one: '$names was archived, so it\'s no longer in your changes.',
    );
    return '$_temp0';
  }

  @override
  String sharingGroupsGoneDetail(String kinds) {
    return 'This try saved nothing. Look at $kinds, then review again.';
  }

  @override
  String get sharingVersions => 'Versions';

  @override
  String sharingVersion(String version) {
    return 'Version $version';
  }

  @override
  String get sharingFirst => 'The first policy.';

  @override
  String sharingImported(String level) {
    return 'Taken over from this server\'s settings. Skills was $level, and everything else Never.';
  }

  @override
  String get sharingVersionsLoading => 'Loading versions';

  @override
  String get sharingVersionsFailed =>
      'Kaname couldn\'t load the earlier versions.';

  @override
  String sharingMoreVersions(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n more versions shown.',
      one: '1 more version shown.',
    );
    return '$_temp0';
  }

  @override
  String get navMore => 'More';

  @override
  String get navMoreAreas => 'More areas';

  @override
  String get menuCharacters => 'Your characters';

  @override
  String get menuAll => 'All characters';

  @override
  String get menuAddHint => 'Sign in with another character';

  @override
  String get accountCancelledApproval =>
      'The approval you cancelled can still go through. Wait up to 5 minutes.';

  @override
  String get menuAddBusy => 'Finish the one that is waiting first.';

  @override
  String get menuBrowser => 'Of this browser only';

  @override
  String get menuApp => 'Of this app only';

  @override
  String get menuReadFailed => 'Your characters can\'t be shown right now';

  @override
  String menuLabel(String name) {
    return '$name, character menu';
  }

  @override
  String menuWithCount(String name, String count) {
    return '$name, character menu, $count';
  }

  @override
  String get menuRenewTitle => 'Need signing in again';

  @override
  String get menuRenewOne => '1 character needs signing in';

  @override
  String menuRenewMany(String count) {
    return '$count characters need signing in';
  }

  @override
  String menuRenewSome(String count) {
    return 'At least $count characters need signing in';
  }

  @override
  String get menuRenewAtLeastOne => 'At least 1 character needs signing in';

  @override
  String menuRenewSpoken(String count) {
    return 'at least $count characters need signing in';
  }

  @override
  String get menuRenewSpokenOne => 'at least 1 character needs signing in';

  @override
  String commandSignAgain(String name) {
    return 'Sign in again: $name';
  }

  @override
  String menuRenewAsk(String name) {
    return 'Sign $name in again';
  }

  @override
  String get menuRenewExplain =>
      'EVE Online stopped accepting this character. It will ask you to approve what Kaname had before:';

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
  String get gateLocalDeletionDenied =>
      'Kaname couldn\'t remove the character from your account. This computer has already deleted its EVE permission for it.';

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
  String get nativeStillSaved =>
      'Check your connection and try again. Your sign-in is still saved.';

  @override
  String nativeForgetDesktop(String host) {
    return 'Using another server forgets your sign-in to $host on this computer.';
  }

  @override
  String nativeForgetPhone(String host) {
    return 'Using another server forgets your sign-in to $host on this phone.';
  }

  @override
  String nativeTemporary(String name) {
    return 'Signed in as $name, until you close Kaname.';
  }

  @override
  String nativeTemporaryGuest(String name) {
    return 'Signed in as $name as a guest, until you close Kaname.';
  }

  @override
  String get nativeTemporaryDenied =>
      'This sign-in lasts until you close Kaname.';

  @override
  String get nativeSaved => 'Sign-in saved';

  @override
  String get nativeRetrySave => 'Try saving again';

  @override
  String get nativeStillLocked => 'Kaname still can\'t save it.';

  @override
  String get nativeLockedHelp =>
      'If you were signed in, that sign-in is in there. Unlock the storage, then try again. You can also sign in again now.';

  @override
  String get nativeLockedDesktop =>
      'Kaname can\'t open this computer\'s secure storage.';

  @override
  String get nativeTemporaryDesktop =>
      'Kaname can\'t save your sign-in, because this computer\'s secure storage is locked or missing. You\'ll have to sign in again each time you open Kaname. Nothing on your account changes.';

  @override
  String get nativeLockedPhone =>
      'Kaname can\'t open this phone\'s secure storage.';

  @override
  String get nativeTemporaryPhone =>
      'Kaname can\'t save your sign-in, because this phone\'s secure storage is locked or missing. You\'ll have to sign in again each time you open Kaname. Nothing on your account changes.';

  @override
  String get nativeTemporaryLocal =>
      'Kaname doesn\'t save sign-ins to http://localhost, because that address is only for testing on one device. You\'ll have to sign in again each time you open Kaname. Nothing on your account changes.';

  @override
  String get nativeWait => 'Finish on EVE Online in your browser';

  @override
  String get nativeExpect => 'Kaname will notice when you approve.';

  @override
  String get nativeExpectPhone =>
      'When you approve, the page there brings you back to Kaname.';

  @override
  String get nativeHelp => 'The browser didn\'t hand back to Kaname?';

  @override
  String get nativeReopen => 'Open the page again';

  @override
  String get nativeReopened => 'The page is open in your browser again.';

  @override
  String get nativeLaunch => 'Kaname couldn\'t open your browser.';

  @override
  String get nativeDefault =>
      'Check that this computer has a default browser, then try again.';

  @override
  String get nativeDefaultPhone =>
      'Check that this phone has a default browser, then try again.';

  @override
  String get nativeChecking => 'Checking your sign-in…';

  @override
  String get nativeTimeout => 'Nothing came back from EVE Online';

  @override
  String get nativeApproveHere =>
      'Approve on this computer. Kaname can\'t take an approval made on another one.';

  @override
  String get nativeApprovePhone =>
      'Approve on this phone. Kaname can\'t take an approval made on another device.';

  @override
  String get nativeBusy => 'Kaname is busy right now.';

  @override
  String get nativeOffline => 'Kaname can\'t be reached to sign in.';

  @override
  String get nativeInstead => 'Use a code instead';

  @override
  String get nativeBind => 'The browser can\'t hand back to Kaname here';

  @override
  String get nativeBindHelp =>
      'Something on this computer is in the way. You can sign in with a code from the browser page instead.';

  @override
  String get nativeUpdate =>
      'This Kaname server can\'t sign you in from this app yet.';

  @override
  String get nativeUpdateLink =>
      'This Kaname server can\'t add characters from this app yet.';

  @override
  String get nativeUpdateRenew =>
      'This Kaname server can\'t sign characters in again from this app yet.';

  @override
  String get nativeUpdateAllow =>
      'This Kaname server can\'t add permissions from this app yet.';

  @override
  String get nativeUpdateHelp => 'It needs an update from whoever runs it.';

  @override
  String get nativeFinish =>
      'Finish on EVE Online in your browser. Kaname will notice.';

  @override
  String get nativeFinishPhone =>
      'Finish on EVE Online in your browser. When you approve, the page there brings you back to Kaname.';

  @override
  String nativeAs(String name) {
    return 'Approve as $name. If EVE Online signs you in as another character, choose Switch character first.';
  }

  @override
  String get nativeEarlier => 'That page was from an earlier sign-in.';

  @override
  String get nativeExplain =>
      'Kaname opens EVE Online once more. After you approve, the page shows a code. Copy it and enter it here.';

  @override
  String get nativeExplainPhone =>
      'If the page in your browser shows Open Kaname, press that instead.';

  @override
  String get nativeBack => 'Back';

  @override
  String get nativeEnter =>
      'Approve in your browser, then enter the code it shows.';

  @override
  String get nativeEmpty => 'Enter the code from your browser.';

  @override
  String get nativeMismatch =>
      'That code doesn\'t match. Copy it again from the browser page.';

  @override
  String get nativeEnded => 'This code no longer works';

  @override
  String get nativeValidity =>
      'A code works once, for about 5 minutes. Get a new one, or close this and sign in without a code.';

  @override
  String get nativeFresh => 'Get a new code';

  @override
  String get nativeRetryFinish => 'Kaname can\'t reach the server to finish';

  @override
  String get nativeRetryHelp =>
      'You approved on EVE Online. Check your connection, then try again.';

  @override
  String get nativeUnconfirmed => 'Kaname couldn\'t confirm the sign-in.';

  @override
  String get nativeLostLink => 'The character wasn\'t added.';

  @override
  String get nativeLostGrant => 'The permission wasn\'t granted.';

  @override
  String get nativeForeign => 'This sign-in can\'t finish here.';

  @override
  String get nativeEndedWait => 'This sign-in ended before it finished.';

  @override
  String get nativeRetryRead =>
      'Kaname couldn\'t confirm the change. It couldn\'t reload your account either. Check your account before trying again.';

  @override
  String get nativeUpdateAccountHelp =>
      'It needs an update from whoever runs it. Your characters and permissions stay as they are.';

  @override
  String get nativeEarlierDetail =>
      'Finish in the newest one. Open the page again brings it up.';

  @override
  String get nativeBusyDetail => 'Try again in a moment.';

  @override
  String get nativeForeignDetail =>
      'It was started in Kaname on another device, or it has ended. Nothing changed.';

  @override
  String get nativeCancelled => 'Sign-in cancelled.';

  @override
  String get nativeFailed => 'Kaname couldn\'t finish signing you in.';

  @override
  String get nativeFailedDetail => 'Nothing was saved.';

  @override
  String get nativeEveDown => 'EVE Online\'s sign-in isn\'t answering.';

  @override
  String get nativeEveDownDetail => 'Try again when it\'s back.';

  @override
  String get nativeReloaded => 'Kaname couldn\'t confirm the change.';

  @override
  String get nativeReloadedDetail => 'Your account has been reloaded.';

  @override
  String nativeWrong(String name) {
    return 'That wasn\'t $name.';
  }

  @override
  String nativeWrongDetail(String other) {
    return 'You approved as $other on EVE Online.';
  }

  @override
  String get nativeSignInRetry => 'Sign in and try again.';

  @override
  String get nativeTryAgain => 'Try again.';

  @override
  String get nativeBlockedHelp =>
      'Kaname can’t check for a previous sign-in. Unlock secure storage, then try again before signing in.';

  @override
  String get gateUnreachableBody => 'Check your connection and try again.';

  @override
  String get gateTryAgain => 'Try again';

  @override
  String get gateCheckingAccess => 'Checking your access';

  @override
  String gateChecked(String time) {
    return 'You still have no access. Checked today at $time.';
  }

  @override
  String get gateCheckFailed =>
      'Kaname couldn\'t check your access. You may have it by now. Check again in a moment.';

  @override
  String get gateNoAccessTitle => 'You\'re signed in, but have no access yet';

  @override
  String gateNoAccessBody(String name) {
    return 'Ask your Kaname admin to give you access. They can find you by the name $name.';
  }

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
  String get writeAdded => 'The character you chose is on your account.';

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
