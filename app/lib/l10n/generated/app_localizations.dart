import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// The app's name, shown in the window or browser tab title.
  ///
  /// In en, this message translates to:
  /// **'Kaname'**
  String get appTitle;

  /// Label of the Settings destination.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Title of the Settings screen.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Screen-reader name of the rail.
  ///
  /// In en, this message translates to:
  /// **'Main navigation'**
  String get primaryNavigation;

  /// Body of an empty module slot's empty state.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get emptySlotBody;

  /// Empty state inside the contextual sidebar.
  ///
  /// In en, this message translates to:
  /// **'No sections yet.'**
  String get sidebarEmpty;

  /// Label of the control that opens the sidebar drawer on narrow windows.
  ///
  /// In en, this message translates to:
  /// **'Open sidebar'**
  String get sidebarOpen;

  /// Label of the scrim that closes the sidebar drawer.
  ///
  /// In en, this message translates to:
  /// **'Close sidebar'**
  String get sidebarClose;

  /// Title of the inspector panel.
  ///
  /// In en, this message translates to:
  /// **'Inspector'**
  String get inspectorTitle;

  /// Label of the top-bar toggle while the inspector is closed.
  ///
  /// In en, this message translates to:
  /// **'Open inspector'**
  String get inspectorOpen;

  /// Label of the inspector's close control and of its scrim.
  ///
  /// In en, this message translates to:
  /// **'Close inspector'**
  String get inspectorClose;

  /// Empty state inside the inspector.
  ///
  /// In en, this message translates to:
  /// **'Nothing to inspect yet.'**
  String get inspectorEmpty;

  /// Title of the not-found state.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get notFoundTitle;

  /// Body of the not-found state.
  ///
  /// In en, this message translates to:
  /// **'There is nothing at this address.'**
  String get notFoundBody;

  /// Label of the control that leads from the not-found state to the start page.
  ///
  /// In en, this message translates to:
  /// **'Go to the start page'**
  String get notFoundHome;

  /// Heading of the Appearance section of Settings.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsAppearanceIntro.
  ///
  /// In en, this message translates to:
  /// **'How Kaname looks on this device.'**
  String get settingsAppearanceIntro;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsThemeSystemHint.
  ///
  /// In en, this message translates to:
  /// **'System follows this device\'s setting.'**
  String get settingsThemeSystemHint;

  /// No description provided for @settingsThemeRunOnly.
  ///
  /// In en, this message translates to:
  /// **'It lasts until you close Kaname.'**
  String get settingsThemeRunOnly;

  /// No description provided for @settingsKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get settingsKeyboard;

  /// No description provided for @settingsKeyboardIntro.
  ///
  /// In en, this message translates to:
  /// **'The shortcuts that work today.'**
  String get settingsKeyboardIntro;

  /// No description provided for @settingsKeyboardAnywhere.
  ///
  /// In en, this message translates to:
  /// **'Anywhere'**
  String get settingsKeyboardAnywhere;

  /// No description provided for @settingsKeyboardOpen.
  ///
  /// In en, this message translates to:
  /// **'Open the search'**
  String get settingsKeyboardOpen;

  /// No description provided for @settingsKeyboardClose.
  ///
  /// In en, this message translates to:
  /// **'Close a menu or a question'**
  String get settingsKeyboardClose;

  /// No description provided for @settingsKeyboardSearch.
  ///
  /// In en, this message translates to:
  /// **'In the search'**
  String get settingsKeyboardSearch;

  /// No description provided for @settingsKeyboardMove.
  ///
  /// In en, this message translates to:
  /// **'Move through the results'**
  String get settingsKeyboardMove;

  /// No description provided for @settingsKeyboardRun.
  ///
  /// In en, this message translates to:
  /// **'Open the marked page or run the marked command'**
  String get settingsKeyboardRun;

  /// No description provided for @settingsKeyboardClear.
  ///
  /// In en, this message translates to:
  /// **'Clear what you typed'**
  String get settingsKeyboardClear;

  /// No description provided for @settingsKeyboardCmd.
  ///
  /// In en, this message translates to:
  /// **'Cmd K'**
  String get settingsKeyboardCmd;

  /// No description provided for @settingsKeyboardCtrl.
  ///
  /// In en, this message translates to:
  /// **'Ctrl K'**
  String get settingsKeyboardCtrl;

  /// No description provided for @settingsKeyboardEsc.
  ///
  /// In en, this message translates to:
  /// **'Escape'**
  String get settingsKeyboardEsc;

  /// No description provided for @settingsKeyboardArrows.
  ///
  /// In en, this message translates to:
  /// **'Up or Down'**
  String get settingsKeyboardArrows;

  /// No description provided for @settingsKeyboardEnter.
  ///
  /// In en, this message translates to:
  /// **'Enter'**
  String get settingsKeyboardEnter;

  /// No description provided for @settingsConnection.
  ///
  /// In en, this message translates to:
  /// **'Server connection'**
  String get settingsConnection;

  /// No description provided for @settingsConnectionIntro.
  ///
  /// In en, this message translates to:
  /// **'The server this app talks to, and the game data it keeps here.'**
  String get settingsConnectionIntro;

  /// No description provided for @settingsDeviceGameData.
  ///
  /// In en, this message translates to:
  /// **'Game data on this device'**
  String get settingsDeviceGameData;

  /// No description provided for @settingsOwnRequests.
  ///
  /// In en, this message translates to:
  /// **'Your EVE requests'**
  String get settingsOwnRequests;

  /// No description provided for @settingsThisComputer.
  ///
  /// In en, this message translates to:
  /// **'EVE on this computer'**
  String get settingsThisComputer;

  /// No description provided for @settingsDesktopIntro.
  ///
  /// In en, this message translates to:
  /// **'What this app needs to read your characters from this computer itself.'**
  String get settingsDesktopIntro;

  /// No description provided for @settingsDesktopOnly.
  ///
  /// In en, this message translates to:
  /// **'This page is only in the desktop app'**
  String get settingsDesktopOnly;

  /// No description provided for @settingsDesktopOnlyBody.
  ///
  /// In en, this message translates to:
  /// **'It holds what Kaname needs to read characters from that computer. Open Kaname there to use it.'**
  String get settingsDesktopOnlyBody;

  /// No description provided for @settingsStandalone.
  ///
  /// In en, this message translates to:
  /// **'Standalone'**
  String get settingsStandalone;

  /// No description provided for @settingsNoConnection.
  ///
  /// In en, this message translates to:
  /// **'This app isn\'t connected to a Kaname server.'**
  String get settingsNoConnection;

  /// No description provided for @settingsStandaloneHelp.
  ///
  /// In en, this message translates to:
  /// **'It can\'t show anything from a corp. The settings on this device still work.'**
  String get settingsStandaloneHelp;

  /// No description provided for @settingsPagesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Settings pages'**
  String get settingsPagesOpen;

  /// No description provided for @settingsPagesClose.
  ///
  /// In en, this message translates to:
  /// **'Close Settings pages'**
  String get settingsPagesClose;

  /// No description provided for @settingsGroupYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get settingsGroupYou;

  /// No description provided for @settingsGroupApp.
  ///
  /// In en, this message translates to:
  /// **'This app'**
  String get settingsGroupApp;

  /// No description provided for @settingsBuildOnServer.
  ///
  /// In en, this message translates to:
  /// **'On the server'**
  String get settingsBuildOnServer;

  /// No description provided for @settingsNoServer.
  ///
  /// In en, this message translates to:
  /// **'No server'**
  String get settingsNoServer;

  /// No description provided for @settingsBuildUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not known yet'**
  String get settingsBuildUnknown;

  /// No description provided for @settingsLicenceHint.
  ///
  /// In en, this message translates to:
  /// **'The packages and fonts Kaname uses'**
  String get settingsLicenceHint;

  /// No description provided for @settingsBundleNewer.
  ///
  /// In en, this message translates to:
  /// **'A newer build'**
  String get settingsBundleNewer;

  /// No description provided for @settingsBundleWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the server'**
  String get settingsBundleWaiting;

  /// No description provided for @settingsBundleNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing to download yet'**
  String get settingsBundleNone;

  /// No description provided for @settingsBundleServerEmpty.
  ///
  /// In en, this message translates to:
  /// **'This server has no game data yet, so the search finds only pages and commands.'**
  String get settingsBundleServerEmpty;

  /// No description provided for @settingsBundleDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading build {build}'**
  String settingsBundleDownloading(int build);

  /// No description provided for @settingsBundleKeepUsing.
  ///
  /// In en, this message translates to:
  /// **'You can go on using Kaname.'**
  String get settingsBundleKeepUsing;

  /// No description provided for @settingsBundleDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Build {build} couldn\'t be downloaded.'**
  String settingsBundleDownloadFailed(int build);

  /// No description provided for @settingsBundleDownloadFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Your connection or the server failed. Kaname tries again at {time}.'**
  String settingsBundleDownloadFailedBody(String time);

  /// No description provided for @settingsBundleRefused.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t use the download of build {build}.'**
  String settingsBundleRefused(int build);

  /// No description provided for @settingsBundleDamaged.
  ///
  /// In en, this message translates to:
  /// **'The file was damaged or incomplete.'**
  String get settingsBundleDamaged;

  /// No description provided for @settingsBundleKeeps.
  ///
  /// In en, this message translates to:
  /// **'Build {build} stays in use.'**
  String settingsBundleKeeps(int build);

  /// No description provided for @settingsBundleSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'The search has no game data until a download works.'**
  String get settingsBundleSearchEmpty;

  /// No description provided for @settingsBundleRetries.
  ///
  /// In en, this message translates to:
  /// **'Kaname tries again at {time}.'**
  String settingsBundleRetries(String time);

  /// No description provided for @settingsBundleIncompatible.
  ///
  /// In en, this message translates to:
  /// **'This version of Kaname can\'t read the new game data.'**
  String get settingsBundleIncompatible;

  /// No description provided for @settingsBundleUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update the app to get the new one.'**
  String get settingsBundleUpdate;

  /// No description provided for @settingsBundleReload.
  ///
  /// In en, this message translates to:
  /// **'Reload this page to get the new version.'**
  String get settingsBundleReload;

  /// No description provided for @settingsBundleLost.
  ///
  /// In en, this message translates to:
  /// **'Server lost'**
  String get settingsBundleLost;

  /// No description provided for @settingsBundleRetryConnection.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t hear from the server. It tries again at {time}.'**
  String settingsBundleRetryConnection(String time);

  /// No description provided for @settingsBundleReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to the server again…'**
  String get settingsBundleReconnecting;

  /// No description provided for @settingsBundleLastOffered.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, when it last answered'**
  String settingsBundleLastOffered(int build);

  /// No description provided for @settingsBundleUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Build {build} isn\'t saved on this device.'**
  String settingsBundleUnsaved(int build);

  /// No description provided for @settingsBundleUnsavedBody.
  ///
  /// In en, this message translates to:
  /// **'It works until you close Kaname. Next time Kaname downloads it again.'**
  String get settingsBundleUnsavedBody;

  /// No description provided for @settingsBundleNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, not saved'**
  String settingsBundleNotSaved(int build);

  /// No description provided for @settingsBundleNoDownload.
  ///
  /// In en, this message translates to:
  /// **'None since Kaname opened'**
  String get settingsBundleNoDownload;

  /// No description provided for @settingsBundleSavedAt.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, saved {time}'**
  String settingsBundleSavedAt(int build, String time);

  /// No description provided for @settingsBundleRefusedAt.
  ///
  /// In en, this message translates to:
  /// **'Build {build} refused {time}'**
  String settingsBundleRefusedAt(int build, String time);

  /// No description provided for @settingsBundleFailedAt.
  ///
  /// In en, this message translates to:
  /// **'Build {build} failed {time}'**
  String settingsBundleFailedAt(int build, String time);

  /// No description provided for @settingsConnectionConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get settingsConnectionConnected;

  /// No description provided for @settingsConnectionChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking'**
  String get settingsConnectionChecking;

  /// No description provided for @settingsCheckingSpoken.
  ///
  /// In en, this message translates to:
  /// **'Checking the server'**
  String get settingsCheckingSpoken;

  /// No description provided for @settingsConnectionUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be reached'**
  String get settingsConnectionUnreachable;

  /// No description provided for @settingsConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t reach this server.'**
  String get settingsConnectionFailed;

  /// No description provided for @settingsConnectionFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection, then try again. Pages you have open may show old data.'**
  String get settingsConnectionFailedBody;

  /// No description provided for @settingsConnectionWeb.
  ///
  /// In en, this message translates to:
  /// **'Kaname in this browser always uses this server.'**
  String get settingsConnectionWeb;

  /// No description provided for @settingsConnectionChange.
  ///
  /// In en, this message translates to:
  /// **'To use another server, sign out and choose Change on the sign-in page.'**
  String get settingsConnectionChange;

  /// No description provided for @settingsConnectionDegraded.
  ///
  /// In en, this message translates to:
  /// **'Part of this server isn\'t working.'**
  String get settingsConnectionDegraded;

  /// No description provided for @settingsConnectionDegradedBody.
  ///
  /// In en, this message translates to:
  /// **'Some things may fail until whoever runs it fixes that.'**
  String get settingsConnectionDegradedBody;

  /// No description provided for @settingsAddressInvalid.
  ///
  /// In en, this message translates to:
  /// **'The server address can\'t be used.'**
  String get settingsAddressInvalid;

  /// No description provided for @settingsAddressInvalidBody.
  ///
  /// In en, this message translates to:
  /// **'Choose Change on the sign-in page and enter an http or https address.'**
  String get settingsAddressInvalidBody;

  /// No description provided for @settingsCheckedAt.
  ///
  /// In en, this message translates to:
  /// **'Checked {time}'**
  String settingsCheckedAt(String time);

  /// No description provided for @settingsRegistration.
  ///
  /// In en, this message translates to:
  /// **'EVE registration'**
  String get settingsRegistration;

  /// No description provided for @settingsRegistrationExplain.
  ///
  /// In en, this message translates to:
  /// **'EVE Online answers only applications that are registered with it. Register one for this computer, then paste its client ID here.'**
  String get settingsRegistrationExplain;

  /// No description provided for @settingsRegistrationHandoff.
  ///
  /// In en, this message translates to:
  /// **'When the client ID is saved, open the character again and choose Move reading to this computer.'**
  String get settingsRegistrationHandoff;

  /// No description provided for @settingsRegistrationSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this computer'**
  String get settingsRegistrationSaved;

  /// No description provided for @settingsRegistrationInvalid.
  ///
  /// In en, this message translates to:
  /// **'This can\'t be a client ID.\nIt has only letters, digits, hyphens and underscores. Copy it again from your EVE application.'**
  String get settingsRegistrationInvalid;

  /// No description provided for @settingsRegistrationInUse.
  ///
  /// In en, this message translates to:
  /// **'A character on this computer still uses the saved client ID.\nStop that character\'s reading here first. Then save the new one.'**
  String get settingsRegistrationInUse;

  /// No description provided for @settingsRegistrationUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t save the client ID on this computer.\nTry again. If it keeps failing, restart Kaname.'**
  String get settingsRegistrationUnconfirmed;

  /// No description provided for @settingsReadingHere.
  ///
  /// In en, this message translates to:
  /// **'Reading on this computer'**
  String get settingsReadingHere;

  /// No description provided for @settingsReadingStandalone.
  ///
  /// In en, this message translates to:
  /// **'Without a Kaname server, this computer asks EVE Online itself. First sign in here as the character, then allow its skills.'**
  String get settingsReadingStandalone;

  /// No description provided for @settingsReadingNeedsRegistration.
  ///
  /// In en, this message translates to:
  /// **'Save the client ID first.'**
  String get settingsReadingNeedsRegistration;

  /// No description provided for @settingsReadingNoPilot.
  ///
  /// In en, this message translates to:
  /// **'Nobody is signed in on this computer.'**
  String get settingsReadingNoPilot;

  /// No description provided for @settingsReadingNoSkills.
  ///
  /// In en, this message translates to:
  /// **'Signed in on this computer. Skills aren\'t allowed yet.'**
  String get settingsReadingNoSkills;

  /// No description provided for @settingsReadingApproval.
  ///
  /// In en, this message translates to:
  /// **'Approve in your browser, then return here.'**
  String get settingsReadingApproval;

  /// No description provided for @settingsReadingSkills.
  ///
  /// In en, this message translates to:
  /// **'Reading skills from EVE Online. Wait until it has finished.'**
  String get settingsReadingSkills;

  /// No description provided for @settingsReadingAccount.
  ///
  /// In en, this message translates to:
  /// **'To let this computer read a character, open the character there and choose Move reading to this computer.'**
  String get settingsReadingAccount;

  /// Heading of the Server section of Settings.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get settingsServer;

  /// Heading of the About section of Settings.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// Screen-reader name of the System, Dark or Light control.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeChoiceLabel;

  /// Theme choice that follows the operating system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// Theme choice that is always dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Theme choice that is always light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// Message shown when the theme choice could not be stored; it still applies until the app closes.
  ///
  /// In en, this message translates to:
  /// **'Your theme choice was not saved.'**
  String get themeNotSaved;

  /// Status bar text: the server answered and its dependencies are up.
  ///
  /// In en, this message translates to:
  /// **'Server connected'**
  String get serverStatusConnected;

  /// Status bar text: the server answered but Postgres or Redis is down.
  ///
  /// In en, this message translates to:
  /// **'Server connected with a dependency down'**
  String get serverStatusDegraded;

  /// Status bar text: a health check is running.
  ///
  /// In en, this message translates to:
  /// **'Checking server'**
  String get serverStatusChecking;

  /// Status bar text: the health check failed or timed out.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable'**
  String get serverStatusUnreachable;

  /// Status bar and Settings text: the build has no server address.
  ///
  /// In en, this message translates to:
  /// **'No server configured'**
  String get serverStatusNotConfigured;

  /// Status bar text: the configured server address is not a valid http or https URL.
  ///
  /// In en, this message translates to:
  /// **'Server address invalid'**
  String get serverStatusInvalid;

  /// Settings text: the configured server address is not an absolute http or https URL.
  ///
  /// In en, this message translates to:
  /// **'The configured server address is invalid.'**
  String get serverInvalidBody;

  /// Settings text: the health check failed or timed out. Shows no technical detail.
  ///
  /// In en, this message translates to:
  /// **'The server could not be reached.'**
  String get serverUnreachableBody;

  /// Label of the server version in Settings.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get serverVersionLabel;

  /// Label of the Postgres status in Settings.
  ///
  /// In en, this message translates to:
  /// **'Postgres'**
  String get serverPostgresLabel;

  /// Label of the Redis status in Settings.
  ///
  /// In en, this message translates to:
  /// **'Redis'**
  String get serverRedisLabel;

  /// Status of a server dependency that is working.
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get serverDependencyUp;

  /// Status of a server dependency that is not working.
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get serverDependencyDown;

  /// Label of the control that asks the server for its health again.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get serverCheckAgain;

  /// Label of the check-again control while a check is running.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get serverChecking;

  /// Label of the app version in About.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get aboutVersionLabel;

  /// Label of the About row that opens the licence page.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get aboutLicences;

  /// Label of the control that opens the licence page.
  ///
  /// In en, this message translates to:
  /// **'View licences'**
  String get aboutLicencesOpen;

  /// Screen-reader name of the quick search field.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get searchLabel;

  /// Hint inside the quick search field.
  ///
  /// In en, this message translates to:
  /// **'Search types and systems'**
  String get searchPlaceholder;

  /// Label of the top-bar button that opens the full-width search on narrow windows.
  ///
  /// In en, this message translates to:
  /// **'Open search'**
  String get searchOpen;

  /// Label of the control that closes the full-width search.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get searchClose;

  /// Screen-reader name of the list of search results.
  ///
  /// In en, this message translates to:
  /// **'Search results'**
  String get searchResults;

  /// Screen-reader announcement of how many results the search found.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No results} =1{1 result} other{{count} results}}'**
  String searchResultCount(int count);

  /// Shown when a search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get searchNoMatches;

  /// Note under a full result list: more records matched than are shown.
  ///
  /// In en, this message translates to:
  /// **'More matches exist. Type more to narrow them.'**
  String get searchMoreMatches;

  /// Kind label of a search result that is an item type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get searchKindType;

  /// Kind label of a search result that is a solar system.
  ///
  /// In en, this message translates to:
  /// **'Solar system'**
  String get searchKindSolarSystem;

  /// Name shown for a search result that has no English name.
  ///
  /// In en, this message translates to:
  /// **'Record {id}'**
  String searchUnnamed(int id);

  /// Heading of the search panel when the app holds no static data bundle.
  ///
  /// In en, this message translates to:
  /// **'Static data not loaded yet'**
  String get searchNotLoaded;

  /// Why there is no static data: the app is still starting.
  ///
  /// In en, this message translates to:
  /// **'Starting up. Static data will load in a moment.'**
  String get searchReasonStarting;

  /// Why there is no static data: a bundle is being fetched.
  ///
  /// In en, this message translates to:
  /// **'Static data is downloading.'**
  String get searchReasonDownloading;

  /// Why there is no static data: the build has no server address.
  ///
  /// In en, this message translates to:
  /// **'No server is configured.'**
  String get searchReasonNoServer;

  /// Why there is no static data: the server did not answer. Shows no technical detail.
  ///
  /// In en, this message translates to:
  /// **'The server could not be reached.'**
  String get searchReasonUnreachable;

  /// Why there is no static data: the server has not built a bundle.
  ///
  /// In en, this message translates to:
  /// **'The server has no static data yet.'**
  String get searchReasonServerHasNoBundle;

  /// Why there is no static data: the downloaded bundle failed its checks.
  ///
  /// In en, this message translates to:
  /// **'The downloaded static data could not be used.'**
  String get searchReasonRefused;

  /// Why there is no static data: the server's bundle format is newer than this app reads.
  ///
  /// In en, this message translates to:
  /// **'Update the app to load the latest static data.'**
  String get searchReasonAppUpdate;

  /// Notice beside results when the server's bundle format is newer than this app reads.
  ///
  /// In en, this message translates to:
  /// **'Update the app to load the latest static data. Search keeps using the data you have.'**
  String get searchNoticeAppUpdate;

  /// Static data Settings label or message: Static data.
  ///
  /// In en, this message translates to:
  /// **'Static data'**
  String get sdTitle;

  /// Static data Settings label or message: This app’s bundle.
  ///
  /// In en, this message translates to:
  /// **'This app’s bundle'**
  String get sdAppBundle;

  /// Static data Settings label or message: In use.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get sdInUse;

  /// Static data Settings label or message: Announced build.
  ///
  /// In en, this message translates to:
  /// **'Announced build'**
  String get sdAnnounced;

  /// Static data Settings label or message: Connection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get sdConnection;

  /// Static data Settings label or message: Download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get sdDownload;

  /// Static data Settings label or message: Last download.
  ///
  /// In en, this message translates to:
  /// **'Last download'**
  String get sdLastDownload;

  /// Static data Settings label or message: Download now.
  ///
  /// In en, this message translates to:
  /// **'Download now'**
  String get sdDownloadNow;

  /// Static data Settings label or message: Server status.
  ///
  /// In en, this message translates to:
  /// **'Server status'**
  String get sdServer;

  /// Static data Settings label or message: No server configured.
  ///
  /// In en, this message translates to:
  /// **'No server configured'**
  String get sdNoServer;

  /// Static data Settings label or message: Reading server status….
  ///
  /// In en, this message translates to:
  /// **'Reading server status…'**
  String get sdStatusLoading;

  /// Static data Settings label or message: Server status unavailable.
  ///
  /// In en, this message translates to:
  /// **'Server status unavailable'**
  String get sdStatusUnavailable;

  /// Static data Settings label or message: Refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get sdRefresh;

  /// Static data Settings label or message: View change report.
  ///
  /// In en, this message translates to:
  /// **'View change report'**
  String get sdOpenReport;

  /// Static data Settings label or message: None.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get sdNone;

  /// Static data Settings label or message: Build build.
  ///
  /// In en, this message translates to:
  /// **'Build {build}'**
  String sdBuild(int build);

  /// Static data Settings label or message: Waiting for the server.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the server'**
  String get sdAwaitingServer;

  /// Static data Settings label or message: Connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get sdConnected;

  /// Static data Settings label or message: Server unreachable, retrying at time.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable, retrying at {time}'**
  String sdStreamDown(String time);

  /// Static data Settings label or message: Server unreachable, reconnecting.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable, reconnecting'**
  String get sdReconnecting;

  /// Static data Settings label or message: Waiting for the first bundle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the first bundle'**
  String get sdAwaitingBundle;

  /// Static data Settings label or message: Up to date.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get sdUpToDate;

  /// Static data Settings label or message: Downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get sdDownloading;

  /// Static data Settings label or message: Waiting to retry at time: reason.
  ///
  /// In en, this message translates to:
  /// **'Waiting to retry at {time}: {reason}'**
  String sdDownloadWait(String time, String reason);

  /// Static data Settings label or message: Server has no bundle yet.
  ///
  /// In en, this message translates to:
  /// **'Server has no bundle yet'**
  String get sdServerNoBundle;

  /// Static data Settings label or message: App update needed.
  ///
  /// In en, this message translates to:
  /// **'App update needed'**
  String get sdAppUpdate;

  /// Static data Settings label or message: network error.
  ///
  /// In en, this message translates to:
  /// **'network error'**
  String get sdNetworkError;

  /// Static data Settings label or message: server error.
  ///
  /// In en, this message translates to:
  /// **'server error'**
  String get sdServerError;

  /// Static data Settings label or message: bundle refused.
  ///
  /// In en, this message translates to:
  /// **'bundle refused'**
  String get sdRefusedBundle;

  /// Static data Settings label or message: None yet.
  ///
  /// In en, this message translates to:
  /// **'None yet'**
  String get sdNoneYet;

  /// Static data Settings label or message: Build build in use, saving.
  ///
  /// In en, this message translates to:
  /// **'Build {build} in use, saving'**
  String sdSaving(int build);

  /// Static data Settings label or message: Build build stored at time.
  ///
  /// In en, this message translates to:
  /// **'Build {build} stored at {time}'**
  String sdStored(int build, String time);

  /// Static data Settings label or message: Build build in use, not saved on this device.
  ///
  /// In en, this message translates to:
  /// **'Build {build} in use, not saved on this device'**
  String sdNotSaved(int build);

  /// Static data Settings label or message: Build build failed at time: reason.
  ///
  /// In en, this message translates to:
  /// **'Build {build} failed at {time}: {reason}'**
  String sdDownloadFailed(int build, String time, String reason);

  /// Static data Settings label or message: outcome: reason.
  ///
  /// In en, this message translates to:
  /// **'{outcome}: {reason}'**
  String sdWithReason(String outcome, String reason);

  /// Static data Settings label or message: Switched.
  ///
  /// In en, this message translates to:
  /// **'Switched'**
  String get sdSwitched;

  /// Static data Settings label or message: Held build.
  ///
  /// In en, this message translates to:
  /// **'Held build'**
  String get sdHeld;

  /// Static data Settings label or message: Older than the active build.
  ///
  /// In en, this message translates to:
  /// **'Older than the active build'**
  String get sdOlder;

  /// Static data Settings label or message: Staged build.
  ///
  /// In en, this message translates to:
  /// **'Staged build'**
  String get sdStaged;

  /// Static data Settings label or message: Failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get sdFailed;

  /// Static data Settings label or message: result at time.
  ///
  /// In en, this message translates to:
  /// **'{result} at {time}'**
  String sdAt(String result, String time);

  /// Static data Settings label or message: Work running.
  ///
  /// In en, this message translates to:
  /// **'Work running'**
  String get sdRunning;

  /// Static data Settings label or message: Succeeded.
  ///
  /// In en, this message translates to:
  /// **'Succeeded'**
  String get sdSucceeded;

  /// Static data Settings label or message: Skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get sdSkipped;

  /// Static data Settings label or message: Switch failed.
  ///
  /// In en, this message translates to:
  /// **'Switch failed'**
  String get sdSwitchFailed;

  /// Static data Settings label or message: Rolled back.
  ///
  /// In en, this message translates to:
  /// **'Rolled back'**
  String get sdRolledBack;

  /// Static data Settings label or message: Rollback failed.
  ///
  /// In en, this message translates to:
  /// **'Rollback failed'**
  String get sdRollbackFailed;

  /// Static data Settings label or message: outcome from from to to.
  ///
  /// In en, this message translates to:
  /// **'{outcome} from {from} to {to}'**
  String sdTransition(String outcome, String from, String to);

  /// Static data Settings label or message: Worker stuck, restart the server.
  ///
  /// In en, this message translates to:
  /// **'Worker stuck, restart the server'**
  String get sdWorkerStuck;

  /// Static data Settings label or message: Recovery stuck, restart the server.
  ///
  /// In en, this message translates to:
  /// **'Recovery stuck, restart the server'**
  String get sdRecoveryStuck;

  /// Static data Settings label or message: Start-up stuck, restart the server.
  ///
  /// In en, this message translates to:
  /// **'Start-up stuck, restart the server'**
  String get sdStartupStuck;

  /// Static data Settings label or message: Settlement stuck, restart the server.
  ///
  /// In en, this message translates to:
  /// **'Settlement stuck, restart the server'**
  String get sdSettlementStuck;

  /// Static data Settings label or message: Static-data work.
  ///
  /// In en, this message translates to:
  /// **'Static-data work'**
  String get sdWork;

  /// Static data Settings label or message: Idle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get sdIdle;

  /// Static data Settings label or message: Active build.
  ///
  /// In en, this message translates to:
  /// **'Active build'**
  String get sdActive;

  /// Static data Settings label or message: Previous build.
  ///
  /// In en, this message translates to:
  /// **'Previous build'**
  String get sdPrevious;

  /// Static data Settings label or message: Build build, waiting to be switched to.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, waiting to be switched to'**
  String sdWaitingToSwitch(int build);

  /// Static data Settings label or message: Auto-update.
  ///
  /// In en, this message translates to:
  /// **'Auto-update'**
  String get sdAutoUpdate;

  /// Static data Settings label or message: On.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get sdOn;

  /// Static data Settings label or message: Off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get sdOff;

  /// Static data Settings label or message: CCP latest.
  ///
  /// In en, this message translates to:
  /// **'CCP latest'**
  String get sdCcpLatest;

  /// Static data Settings label or message: Last check.
  ///
  /// In en, this message translates to:
  /// **'Last check'**
  String get sdLastCheck;

  /// Static data Settings label or message: Last import.
  ///
  /// In en, this message translates to:
  /// **'Last import'**
  String get sdLastImport;

  /// Heading above record counts for the files in the latest import.
  ///
  /// In en, this message translates to:
  /// **'Import file counts'**
  String get sdImportFileCounts;

  /// Static data Settings label or message: Only some file counts are shown (count files total)..
  ///
  /// In en, this message translates to:
  /// **'Only some file counts are shown ({count} files total).'**
  String sdImportCountsCutOff(int count);

  /// Static data Settings label or message: Last switch or rollback.
  ///
  /// In en, this message translates to:
  /// **'Last switch or rollback'**
  String get sdLastSwitch;

  /// Static data Settings label or message: Could not reach CCP.
  ///
  /// In en, this message translates to:
  /// **'The server couldn\'t reach EVE Online\'s download.'**
  String get sdReasonCcp;

  /// Static data Settings label or message: Could not reach the database.
  ///
  /// In en, this message translates to:
  /// **'The server couldn\'t reach its database.'**
  String get sdReasonPostgres;

  /// Static data Settings label or message: Timed out.
  ///
  /// In en, this message translates to:
  /// **'It took too long.'**
  String get sdReasonTimeout;

  /// Static data Settings label or message: Import already running.
  ///
  /// In en, this message translates to:
  /// **'Import already running'**
  String get sdReasonImportRunning;

  /// Static data Settings label or message: A required file was missing.
  ///
  /// In en, this message translates to:
  /// **'EVE Online\'s download lacked a required file.'**
  String get sdReasonFile;

  /// Static data Settings label or message: Comparison failed.
  ///
  /// In en, this message translates to:
  /// **'Comparing the builds failed.'**
  String get sdReasonComparison;

  /// Static data Settings label or message: Worker stopped.
  ///
  /// In en, this message translates to:
  /// **'The import stopped.'**
  String get sdReasonWorkerStopped;

  /// Static data Settings label or message: Worker not running.
  ///
  /// In en, this message translates to:
  /// **'Worker not running'**
  String get sdReasonWorkerNotRunning;

  /// Static data Settings label or message: Server restarted.
  ///
  /// In en, this message translates to:
  /// **'The server restarted.'**
  String get sdReasonRestart;

  /// Static data Settings label or message: Outcome unknown.
  ///
  /// In en, this message translates to:
  /// **'Outcome unknown'**
  String get sdReasonUnknown;

  /// Static data Settings label or message: Connection lost.
  ///
  /// In en, this message translates to:
  /// **'Connection lost'**
  String get sdReasonConnection;

  /// Public fallback for a failure whose details stay in the server log.
  ///
  /// In en, this message translates to:
  /// **'The server log says why.'**
  String get sdReasonOther;

  /// Static-data mutations require a confirmed capability.
  ///
  /// In en, this message translates to:
  /// **'These actions require permission to manage static data.'**
  String get sdAdminSignIn;

  /// No administrators are configured for static-data actions.
  ///
  /// In en, this message translates to:
  /// **'Admin actions are not configured on this server.'**
  String get sdAdminNotConfigured;

  /// The connection cannot safely carry an authenticated session.
  ///
  /// In en, this message translates to:
  /// **'Admin actions need a secure connection.'**
  String get sdAdminSecureRequired;

  /// Start a static-data update.
  ///
  /// In en, this message translates to:
  /// **'Update now'**
  String get sdAdminUpdate;

  /// Roll back to the previous build.
  ///
  /// In en, this message translates to:
  /// **'Roll back'**
  String get sdAdminRollback;

  /// No description provided for @sdAdminRollbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Roll back from build {from} to build {to}?'**
  String sdAdminRollbackTitle(int from, int to);

  /// Confirmation naming the build to restore and the build to hold.
  ///
  /// In en, this message translates to:
  /// **'Make build {build} active and hold build {active}?'**
  String sdAdminRollbackQuestion(int build, int active);

  /// Cancel the rollback confirmation.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get sdAdminCancel;

  /// Label for the server auto-update switch.
  ///
  /// In en, this message translates to:
  /// **'Auto-update'**
  String get sdAdminAutoUpdate;

  /// The auto-update setting is being saved.
  ///
  /// In en, this message translates to:
  /// **'Saving auto-update…'**
  String get sdAdminSaving;

  /// The auto-update write has an unknown outcome.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed'**
  String get sdAdminSettingUnconfirmed;

  /// Retry the same auto-update write.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get sdAdminRetrySetting;

  /// The setting was saved.
  ///
  /// In en, this message translates to:
  /// **'Auto-update saved.'**
  String get sdAdminSettingConfirmed;

  /// The setting changed since it was displayed.
  ///
  /// In en, this message translates to:
  /// **'The setting was changed elsewhere'**
  String get sdAdminSettingChanged;

  /// The setting write failed.
  ///
  /// In en, this message translates to:
  /// **'Setting not saved'**
  String get sdAdminSettingNotSaved;

  /// A previous admin action is still pending or followed.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the last action.'**
  String get sdAdminWaiting;

  /// Public job lookup has not found the operation.
  ///
  /// In en, this message translates to:
  /// **'The server has no record of this yet.'**
  String get sdAdminNoRecord;

  /// Resend the same action with its original ID.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get sdAdminRetryJob;

  /// An admin action is being sent.
  ///
  /// In en, this message translates to:
  /// **'Asking the server…'**
  String get sdAdminSending;

  /// The server started the action.
  ///
  /// In en, this message translates to:
  /// **'Updating. This can take a few minutes.'**
  String get sdAdminStarted;

  /// Following an action whose answer is uncertain.
  ///
  /// In en, this message translates to:
  /// **'Kaname doesn\'t know yet whether this worked.'**
  String get sdAdminWatching;

  /// The rollback outcome is unknown, but the app is still watching the operation.
  ///
  /// In en, this message translates to:
  /// **'Outcome unknown, watching the server'**
  String get sdAdminOutcomeUnknownWatching;

  /// Following expired without a terminal outcome.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t find out how this ended.'**
  String get sdAdminUnknown;

  /// An action ended.
  ///
  /// In en, this message translates to:
  /// **'Action ended.'**
  String get sdAdminEnded;

  /// An action was refused because an import is running.
  ///
  /// In en, this message translates to:
  /// **'An import is already running. Try again when it has finished.'**
  String get sdAdminImportRunning;

  /// The server worker is unavailable.
  ///
  /// In en, this message translates to:
  /// **'The part of the server that imports static data isn\'t running. Restart the server.'**
  String get sdAdminWorkerDown;

  /// The update failed.
  ///
  /// In en, this message translates to:
  /// **'The update failed.'**
  String get sdAdminUpdateFailed;

  /// The rollback failed.
  ///
  /// In en, this message translates to:
  /// **'The rollback failed.'**
  String get sdAdminRollbackFailed;

  /// The rollback confirmation was stale.
  ///
  /// In en, this message translates to:
  /// **'The builds changed. Look at them again before you roll back.'**
  String get sdAdminBuildsChanged;

  /// There is no build to roll back to.
  ///
  /// In en, this message translates to:
  /// **'There is no previous build to go back to.'**
  String get sdAdminNoPrevious;

  /// The rollback completed.
  ///
  /// In en, this message translates to:
  /// **'Rolled back.'**
  String get sdAdminRolledBack;

  /// The server refused a busy admin action.
  ///
  /// In en, this message translates to:
  /// **'The server is busy. Try again in a moment.'**
  String get sdAdminBusy;

  /// The server rejected a malformed action.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t accept this. Reload the page and try again.'**
  String get sdAdminMalformed;

  /// The update switched builds.
  ///
  /// In en, this message translates to:
  /// **'The new build is active.'**
  String get sdAdminSwitched;

  /// The update found no newer build.
  ///
  /// In en, this message translates to:
  /// **'Static data is up to date.'**
  String get sdAdminUpToDate;

  /// The update held the build.
  ///
  /// In en, this message translates to:
  /// **'A build is held back after a rollback.'**
  String get sdAdminHeld;

  /// The update found an older build.
  ///
  /// In en, this message translates to:
  /// **'The available build is older.'**
  String get sdAdminOlder;

  /// The update staged a build.
  ///
  /// In en, this message translates to:
  /// **'A build was imported and waits for Update now.'**
  String get sdAdminStaged;

  /// No description provided for @sdInstallSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The EVE game data this server gives to every app.'**
  String get sdInstallSubtitle;

  /// No description provided for @sdInstallBuilds.
  ///
  /// In en, this message translates to:
  /// **'Builds'**
  String get sdInstallBuilds;

  /// No description provided for @sdInstallActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get sdInstallActive;

  /// No description provided for @sdInstallActiveSince.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, since {time}'**
  String sdInstallActiveSince(int build, String time);

  /// No description provided for @sdInstallWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get sdInstallWaiting;

  /// No description provided for @sdInstallWaitingBuild.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, imported and ready'**
  String sdInstallWaitingBuild(int build);

  /// No description provided for @sdInstallPriorHeld.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, held back after a rollback'**
  String sdInstallPriorHeld(int build);

  /// No description provided for @sdInstallHeldDetail.
  ///
  /// In en, this message translates to:
  /// **'Auto-update leaves build {build} alone. Update now makes it active again, unless EVE Online has a newer one by then.'**
  String sdInstallHeldDetail(int build);

  /// No description provided for @sdInstallNewerAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto-update is on, so a newer build still becomes active by itself.'**
  String get sdInstallNewerAuto;

  /// No description provided for @sdInstallNewerManual.
  ///
  /// In en, this message translates to:
  /// **'Auto-update is off, so a newer build waits for Update now.'**
  String get sdInstallNewerManual;

  /// No description provided for @sdInstallEveLatest.
  ///
  /// In en, this message translates to:
  /// **'EVE\'s newest'**
  String get sdInstallEveLatest;

  /// No description provided for @sdInstallEveChecked.
  ///
  /// In en, this message translates to:
  /// **'Build {build}, checked {time}'**
  String sdInstallEveChecked(int build, String time);

  /// No description provided for @sdInstallLastWork.
  ///
  /// In en, this message translates to:
  /// **'Last work'**
  String get sdInstallLastWork;

  /// No description provided for @sdInstallCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get sdInstallCheck;

  /// No description provided for @sdInstallImport.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get sdInstallImport;

  /// No description provided for @sdInstallSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get sdInstallSwitch;

  /// No description provided for @sdInstallFileCounts.
  ///
  /// In en, this message translates to:
  /// **'Records in each file'**
  String get sdInstallFileCounts;

  /// No description provided for @sdInstallCompare.
  ///
  /// In en, this message translates to:
  /// **'Build {from} to build {to}, file by file'**
  String sdInstallCompare(int from, int to);

  /// No description provided for @sdInstallEmpty.
  ///
  /// In en, this message translates to:
  /// **'This server has no static data yet.'**
  String get sdInstallEmpty;

  /// No description provided for @sdInstallEmptyDetail.
  ///
  /// In en, this message translates to:
  /// **'Item names and the search stay empty until it has.'**
  String get sdInstallEmptyDetail;

  /// Empty install notice when Update now is offered.
  ///
  /// In en, this message translates to:
  /// **'Item names and the search stay empty until it has. Update now gets the newest build from EVE Online.'**
  String get sdInstallEmptyUpdateDetail;

  /// No description provided for @sdInstallLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading the builds'**
  String get sdInstallLoading;

  /// No description provided for @sdInstallLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the builds.'**
  String get sdInstallLoadFailed;

  /// No description provided for @sdInstallStuck.
  ///
  /// In en, this message translates to:
  /// **'Work on static data is stuck.'**
  String get sdInstallStuck;

  /// No description provided for @sdInstallStuckDetail.
  ///
  /// In en, this message translates to:
  /// **'Restart the server. Until then it can\'t update or roll back.'**
  String get sdInstallStuckDetail;

  /// No description provided for @sdInstallOtherWork.
  ///
  /// In en, this message translates to:
  /// **'The server is working on static data.'**
  String get sdInstallOtherWork;

  /// No description provided for @sdInstallOtherWorkDetail.
  ///
  /// In en, this message translates to:
  /// **'You can update or roll back when it has finished.'**
  String get sdInstallOtherWorkDetail;

  /// No description provided for @sdAdminSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch from build {from} to build {to}?'**
  String sdAdminSwitchTitle(int from, int to);

  /// No description provided for @sdAdminRollbackAll.
  ///
  /// In en, this message translates to:
  /// **'Every app on this server changes to build {to}, the older one.'**
  String sdAdminRollbackAll(int to);

  /// No description provided for @sdAdminSwitchAll.
  ///
  /// In en, this message translates to:
  /// **'Every app on this server changes to build {to}, the newer one that was held back.'**
  String sdAdminSwitchAll(int to);

  /// No description provided for @sdAdminRollbackItems.
  ///
  /// In en, this message translates to:
  /// **'Items and changes that only build {from} has disappear from Kaname.'**
  String sdAdminRollbackItems(int from);

  /// No description provided for @sdAdminSwitchItems.
  ///
  /// In en, this message translates to:
  /// **'Items and changes that only build {to} has come back. Anything that only build {from} has disappears.'**
  String sdAdminSwitchItems(int from, int to);

  /// No description provided for @sdAdminRollbackAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto-update won\'t bring build {from} back. If EVE Online offers a newer build than that, it becomes active by itself.'**
  String sdAdminRollbackAuto(int from);

  /// No description provided for @sdAdminSwitchAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto-update is on, so a newer build from EVE Online still becomes active by itself.'**
  String get sdAdminSwitchAuto;

  /// No description provided for @sdAdminRollbackManual.
  ///
  /// In en, this message translates to:
  /// **'Auto-update is off, so build {to} stays active until someone presses Update now or switches again.'**
  String sdAdminRollbackManual(int to);

  /// No description provided for @sdAdminAutoUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t confirm whether auto-update is on.'**
  String get sdAdminAutoUnconfirmed;

  /// No description provided for @sdAdminRollingBack.
  ///
  /// In en, this message translates to:
  /// **'Rolling back from build {from} to build {to}.'**
  String sdAdminRollingBack(int from, int to);

  /// No description provided for @sdAdminSwitching.
  ///
  /// In en, this message translates to:
  /// **'Switching from build {from} to build {to}.'**
  String sdAdminSwitching(int from, int to);

  /// No description provided for @sdAdminMayLeave.
  ///
  /// In en, this message translates to:
  /// **'You can leave this page. The server goes on.'**
  String get sdAdminMayLeave;

  /// No description provided for @sdAdminWatchDetail.
  ///
  /// In en, this message translates to:
  /// **'It keeps asking the server. You can wait here or come back later.'**
  String get sdAdminWatchDetail;

  /// No description provided for @sdAdminRetrySafe.
  ///
  /// In en, this message translates to:
  /// **'Trying again is safe. It can\'t run twice.'**
  String get sdAdminRetrySafe;

  /// No description provided for @sdAdminCheckBuildsDetail.
  ///
  /// In en, this message translates to:
  /// **'Check the builds before you update or roll back again.'**
  String get sdAdminCheckBuildsDetail;

  /// No description provided for @sdAdminCheckBuilds.
  ///
  /// In en, this message translates to:
  /// **'Check the builds'**
  String get sdAdminCheckBuilds;

  /// No description provided for @sdAdminActiveResult.
  ///
  /// In en, this message translates to:
  /// **'Build {build} is active.'**
  String sdAdminActiveResult(int build);

  /// No description provided for @sdAdminNewestResult.
  ///
  /// In en, this message translates to:
  /// **'Nothing to update. Build {build} is the newest.'**
  String sdAdminNewestResult(int build);

  /// No description provided for @sdAdminOlderResult.
  ///
  /// In en, this message translates to:
  /// **'EVE Online offers an older build. Build {build} stays active.'**
  String sdAdminOlderResult(int build);

  /// No description provided for @sdAdminRolledBackResult.
  ///
  /// In en, this message translates to:
  /// **'Rolled back from build {from}. Build {build} is active.'**
  String sdAdminRolledBackResult(int from, int build);

  /// No description provided for @sdAdminSwitchedResult.
  ///
  /// In en, this message translates to:
  /// **'Switched from build {from}. Build {build} is active.'**
  String sdAdminSwitchedResult(int from, int build);

  /// No description provided for @sdAdminStillActive.
  ///
  /// In en, this message translates to:
  /// **'Build {build} is still active.'**
  String sdAdminStillActive(int build);

  /// No description provided for @sdAdminSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'The switch failed.'**
  String get sdAdminSwitchFailed;

  /// No description provided for @sdAdminAutoUpdateDetail.
  ///
  /// In en, this message translates to:
  /// **'A new build becomes active by itself.'**
  String get sdAdminAutoUpdateDetail;

  /// No description provided for @sdAdminSettingSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get sdAdminSettingSaving;

  /// No description provided for @sdAdminSettingSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get sdAdminSettingSaved;

  /// No description provided for @sdAdminSettingStillOn.
  ///
  /// In en, this message translates to:
  /// **'Not saved. Auto-update is still on.'**
  String get sdAdminSettingStillOn;

  /// No description provided for @sdAdminSettingStillOff.
  ///
  /// In en, this message translates to:
  /// **'Not saved. Auto-update is still off.'**
  String get sdAdminSettingStillOff;

  /// No description provided for @sdAdminSettingRetryMoment.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment.'**
  String get sdAdminSettingRetryMoment;

  /// No description provided for @sdAdminSettingChangedOn.
  ///
  /// In en, this message translates to:
  /// **'Another admin changed this. It is on now.'**
  String get sdAdminSettingChangedOn;

  /// No description provided for @sdAdminSettingChangedOff.
  ///
  /// In en, this message translates to:
  /// **'Another admin changed this. It is off now.'**
  String get sdAdminSettingChangedOff;

  /// No description provided for @sdAdminSettingUnknownText.
  ///
  /// In en, this message translates to:
  /// **'Kaname doesn\'t know whether this was saved.'**
  String get sdAdminSettingUnknownText;

  /// No description provided for @adminAccessWorkContinues.
  ///
  /// In en, this message translates to:
  /// **'The work you started on the server goes on.'**
  String get adminAccessWorkContinues;

  /// Title of the static data change report page.
  ///
  /// In en, this message translates to:
  /// **'What changed'**
  String get sdReportTitle;

  /// Back control on the change report page.
  ///
  /// In en, this message translates to:
  /// **'Back to Static data'**
  String get sdReportBack;

  /// Shown while the change report is loading.
  ///
  /// In en, this message translates to:
  /// **'Loading the report'**
  String get sdReportLoading;

  /// Shown when a report request fails or is busy.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the report.'**
  String get sdReportUnavailable;

  /// Retries a change report request.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get sdReportRetry;

  /// No previous static data build exists.
  ///
  /// In en, this message translates to:
  /// **'Nothing to compare yet'**
  String get sdReportNoPrevious;

  /// The change report was not stored.
  ///
  /// In en, this message translates to:
  /// **'No report was saved'**
  String get sdReportMissing;

  /// The static data comparison failed.
  ///
  /// In en, this message translates to:
  /// **'The comparison failed'**
  String get sdReportComparisonFailed;

  /// The report exceeds the server size limit.
  ///
  /// In en, this message translates to:
  /// **'The report is too large to show'**
  String get sdReportTooLarge;

  /// Heading for the two compared builds.
  ///
  /// In en, this message translates to:
  /// **'Builds'**
  String get sdReportBuilds;

  /// The older build in the comparison.
  ///
  /// In en, this message translates to:
  /// **'Previous build'**
  String get sdReportFromBuild;

  /// The newer build in the comparison.
  ///
  /// In en, this message translates to:
  /// **'Active build'**
  String get sdReportToBuild;

  /// The report contains no files.
  ///
  /// In en, this message translates to:
  /// **'No files differ'**
  String get sdReportNoFiles;

  /// Label for the file comparison type.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get sdReportFileType;

  /// A file is present in both builds.
  ///
  /// In en, this message translates to:
  /// **'In both builds'**
  String get sdReportFileBoth;

  /// A file was added in the new build.
  ///
  /// In en, this message translates to:
  /// **'New file'**
  String get sdReportFileNew;

  /// A file was removed in the new build.
  ///
  /// In en, this message translates to:
  /// **'Removed file'**
  String get sdReportFileRemoved;

  /// Added records count and key list label.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get sdReportAdded;

  /// Removed records count and key list label.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get sdReportRemoved;

  /// Changed records count and key list label.
  ///
  /// In en, this message translates to:
  /// **'Changed'**
  String get sdReportChanged;

  /// Changed field count and list heading.
  ///
  /// In en, this message translates to:
  /// **'Changed fields'**
  String get sdReportFields;

  /// Indicates a bounded list does not include all entries.
  ///
  /// In en, this message translates to:
  /// **'List cut off'**
  String get sdReportCutOff;

  /// There are no keys in this list.
  ///
  /// In en, this message translates to:
  /// **'No keys to show'**
  String get sdReportNoKeys;

  /// No description provided for @sdReportCompared.
  ///
  /// In en, this message translates to:
  /// **'Build {from} compared with build {to}.'**
  String sdReportCompared(int from, int to);

  /// No description provided for @sdReportComparedActiveTo.
  ///
  /// In en, this message translates to:
  /// **'Build {from} compared with build {to}, the active one.'**
  String sdReportComparedActiveTo(int from, int to);

  /// No description provided for @sdReportComparedActiveFrom.
  ///
  /// In en, this message translates to:
  /// **'Build {from}, the active one, compared with build {to}.'**
  String sdReportComparedActiveFrom(int from, int to);

  /// No description provided for @sdReportSameFiles.
  ///
  /// In en, this message translates to:
  /// **'Build {from} and build {to} hold the same records.'**
  String sdReportSameFiles(int from, int to);

  /// No description provided for @sdReportNextBuild.
  ///
  /// In en, this message translates to:
  /// **'There is no previous build. The report comes with the next update.'**
  String get sdReportNextBuild;

  /// No description provided for @sdReportBuildsWork.
  ///
  /// In en, this message translates to:
  /// **'The builds work all the same.'**
  String get sdReportBuildsWork;

  /// No description provided for @sdReportClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get sdReportClose;

  /// No description provided for @sdReportRecords.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get sdReportRecords;

  /// No description provided for @sdReportOrganisationRecords.
  ///
  /// In en, this message translates to:
  /// **'These records are corporations or alliances. Kaname counts them but doesn\'t list their numbers.'**
  String get sdReportOrganisationRecords;

  /// No description provided for @sdReportKeysLimited.
  ///
  /// In en, this message translates to:
  /// **'Only the first 1,000 record numbers are listed.'**
  String get sdReportKeysLimited;

  /// No description provided for @sdReportSomeKeys.
  ///
  /// In en, this message translates to:
  /// **'Only some record numbers are listed.'**
  String get sdReportSomeKeys;

  /// No description provided for @sdReportFieldsLimited.
  ///
  /// In en, this message translates to:
  /// **'Only some changed fields are listed.'**
  String get sdReportFieldsLimited;

  /// No description provided for @sdReportRecordCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{count} records}}'**
  String sdReportRecordCount(int count);

  /// No description provided for @sdReportFileSpoken.
  ///
  /// In en, this message translates to:
  /// **'{file}, {added} added, {removed} removed, {changed} changed.'**
  String sdReportFileSpoken(
    String file,
    String added,
    String removed,
    String changed,
  );

  /// Heading for a list of changed record keys, with its complete count.
  ///
  /// In en, this message translates to:
  /// **'{kind} keys ({count})'**
  String sdReportKeys(String kind, int count);

  /// No description provided for @characterMay.
  ///
  /// In en, this message translates to:
  /// **'Kaname may read'**
  String get characterMay;

  /// No description provided for @characterSkills.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get characterSkills;

  /// No description provided for @characterLoading.
  ///
  /// In en, this message translates to:
  /// **'{name}, loading details'**
  String characterLoading(String name);

  /// No description provided for @characterLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load {name}\'s details.'**
  String characterLoadFailed(String name);

  /// No description provided for @characterUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t show each character\'s permissions yet. It needs an update from whoever runs it.'**
  String get characterUnsupported;

  /// No description provided for @characterRules.
  ///
  /// In en, this message translates to:
  /// **'This Kaname hasn\'t chosen which EVE permissions to ask for, so nothing can be allowed or read yet.'**
  String get characterRules;

  /// No description provided for @characterDisabled.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server has Skills switched off. It can\'t be allowed or read here.'**
  String get characterDisabled;

  /// No description provided for @characterStillRemove.
  ///
  /// In en, this message translates to:
  /// **'You can still remove a saved permission.'**
  String get characterStillRemove;

  /// No description provided for @characterBlocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked on this Kaname server. EVE Online reported a different owner for it at some point.'**
  String characterBlocked(String name);

  /// No description provided for @characterCannot.
  ///
  /// In en, this message translates to:
  /// **'While it is blocked, Kaname can\'t ask for its permissions, read it or move its reading.'**
  String get characterCannot;

  /// No description provided for @characterSoloManaged.
  ///
  /// In en, this message translates to:
  /// **'Managed on this computer, in Settings.'**
  String get characterSoloManaged;

  /// No description provided for @characterSoloInfo.
  ///
  /// In en, this message translates to:
  /// **'This computer is set up to read {name} on its own, without your Kaname server.'**
  String characterSoloInfo(String name);

  /// No description provided for @characterSoloAfter.
  ///
  /// In en, this message translates to:
  /// **'After that, this computer can read {name} only if you move the reading back here.'**
  String characterSoloAfter(String name);

  /// No description provided for @characterJoinRefusal.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server can\'t take over reading of {name} from this computer.'**
  String characterJoinRefusal(String name);

  /// No description provided for @characterJoinOffline.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t check this with your Kaname server.'**
  String get characterJoinOffline;

  /// No description provided for @characterJoinUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Nothing changed. Reading on this computer wasn\'t stopped.'**
  String get characterJoinUnchanged;

  /// No description provided for @characterSoloDisabled.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server has Skills switched off.'**
  String get characterSoloDisabled;

  /// No description provided for @characterSoloRules.
  ///
  /// In en, this message translates to:
  /// **'This Kaname hasn\'t chosen which EVE permissions to ask for.'**
  String get characterSoloRules;

  /// No description provided for @characterJoinUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that your Kaname server took over.'**
  String get characterJoinUnknown;

  /// No description provided for @characterJoinRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again from here. If it stays like this, Kaname has no way to reset it yet.'**
  String get characterJoinRetry;

  /// No description provided for @characterJoinPartial.
  ///
  /// In en, this message translates to:
  /// **'No approval was saved. This computer has stopped reading {name}, and your Kaname server now controls it.'**
  String characterJoinPartial(String name);

  /// No description provided for @characterOnComputer.
  ///
  /// In en, this message translates to:
  /// **'On this computer'**
  String get characterOnComputer;

  /// No description provided for @characterSoloReads.
  ///
  /// In en, this message translates to:
  /// **'This computer is set up to read {name} on its own.'**
  String characterSoloReads(String name);

  /// No description provided for @characterConflictServer.
  ///
  /// In en, this message translates to:
  /// **'It can\'t join your Kaname server, because that server already controls reading of {name}.'**
  String characterConflictServer(String name);

  /// No description provided for @characterConflictOther.
  ///
  /// In en, this message translates to:
  /// **'It can\'t join your Kaname server, because another computer already controls reading of {name} there.'**
  String characterConflictOther(String name);

  /// No description provided for @characterConflictReturn.
  ///
  /// In en, this message translates to:
  /// **'Only that computer can give the reading back to your Kaname server. Open the Kaname app there.'**
  String get characterConflictReturn;

  /// No description provided for @characterSoloStop.
  ///
  /// In en, this message translates to:
  /// **'To stop reading here, press Disable solo skills in Settings.'**
  String get characterSoloStop;

  /// No description provided for @characterOtherServer.
  ///
  /// In en, this message translates to:
  /// **'On this computer, {name} is set up with another Kaname server.'**
  String characterOtherServer(String name);

  /// No description provided for @characterOtherHelp.
  ///
  /// In en, this message translates to:
  /// **'That can\'t be changed from here. To change that, sign in to the other server with this app first.'**
  String get characterOtherHelp;

  /// No description provided for @characterRemoveIndependent.
  ///
  /// In en, this message translates to:
  /// **'This deletes only the access saved on your Kaname server. This computer keeps any permission saved here and may go on reading.'**
  String get characterRemoveIndependent;

  /// No description provided for @unlinkIndependent.
  ///
  /// In en, this message translates to:
  /// **'It keeps any permission saved here and may go on reading.'**
  String get unlinkIndependent;

  /// No description provided for @unlinkJoin.
  ///
  /// In en, this message translates to:
  /// **'This computer has stopped reading {name}. A permission may stay saved on your Kaname server. Nobody on this account could use or remove it.'**
  String unlinkJoin(String name);

  /// No description provided for @characterNever.
  ///
  /// In en, this message translates to:
  /// **'Not allowed. Read skills needs it.'**
  String get characterNever;

  /// No description provided for @characterRequired.
  ///
  /// In en, this message translates to:
  /// **'Not allowed. Your Kaname server requires it.'**
  String get characterRequired;

  /// No description provided for @characterAllowed.
  ///
  /// In en, this message translates to:
  /// **'Read skills uses it.'**
  String get characterAllowed;

  /// No description provided for @characterPast.
  ///
  /// In en, this message translates to:
  /// **'Allowed before. It can\'t be used now.'**
  String get characterPast;

  /// No description provided for @characterRenew.
  ///
  /// In en, this message translates to:
  /// **'Needs your approval again. Read skills can\'t use it until then.'**
  String get characterRenew;

  /// No description provided for @characterConsent.
  ///
  /// In en, this message translates to:
  /// **'Saved, but your Kaname server has no current EVE Online approval for reading. Read skills can\'t use it.'**
  String get characterConsent;

  /// No description provided for @characterLocalBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked on this computer. It can\'t be used or allowed again here.'**
  String get characterLocalBlocked;

  /// No description provided for @characterLocalSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this computer.'**
  String get characterLocalSaved;

  /// No description provided for @characterBlockedHere.
  ///
  /// In en, this message translates to:
  /// **'Not allowed. It can\'t be allowed while {name} is blocked.'**
  String characterBlockedHere(String name);

  /// No description provided for @characterElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Managed on that computer.'**
  String get characterElsewhere;

  /// No description provided for @characterWhileMoving.
  ///
  /// In en, this message translates to:
  /// **'Still saved on your Kaname server.'**
  String get characterWhileMoving;

  /// No description provided for @characterNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved on your Kaname server. It can\'t be allowed until the move is settled.'**
  String get characterNotSaved;

  /// No description provided for @characterAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get characterAllow;

  /// No description provided for @characterAgain.
  ///
  /// In en, this message translates to:
  /// **'Allow again'**
  String get characterAgain;

  /// No description provided for @characterRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get characterRemove;

  /// No description provided for @characterReadBy.
  ///
  /// In en, this message translates to:
  /// **'Read by'**
  String get characterReadBy;

  /// No description provided for @characterControl.
  ///
  /// In en, this message translates to:
  /// **'Controlled by'**
  String get characterControl;

  /// No description provided for @characterServer.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server'**
  String get characterServer;

  /// No description provided for @characterComputer.
  ///
  /// In en, this message translates to:
  /// **'This computer'**
  String get characterComputer;

  /// No description provided for @characterComputerOnly.
  ///
  /// In en, this message translates to:
  /// **'This computer only'**
  String get characterComputerOnly;

  /// No description provided for @characterOther.
  ///
  /// In en, this message translates to:
  /// **'Another computer'**
  String get characterOther;

  /// No description provided for @characterNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody yet'**
  String get characterNobody;

  /// No description provided for @characterUnfinished.
  ///
  /// In en, this message translates to:
  /// **'Nobody right now'**
  String get characterUnfinished;

  /// No description provided for @characterUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed'**
  String get characterUnconfirmed;

  /// No description provided for @characterStart.
  ///
  /// In en, this message translates to:
  /// **'Reading can start when you allow Skills.'**
  String get characterStart;

  /// No description provided for @characterServerReads.
  ///
  /// In en, this message translates to:
  /// **'It reads {name} when you press Read skills, on any device where you\'re signed in.'**
  String characterServerReads(String name);

  /// No description provided for @characterApp.
  ///
  /// In en, this message translates to:
  /// **'To read it on your own computer instead, open the Kaname app there.'**
  String get characterApp;

  /// No description provided for @characterMove.
  ///
  /// In en, this message translates to:
  /// **'Move reading to this computer'**
  String get characterMove;

  /// No description provided for @characterGive.
  ///
  /// In en, this message translates to:
  /// **'Let your Kaname server read it'**
  String get characterGive;

  /// No description provided for @characterLocal.
  ///
  /// In en, this message translates to:
  /// **'Only the app on this computer can read {name}, and only it can give the reading back.'**
  String characterLocal(String name);

  /// No description provided for @characterRemote.
  ///
  /// In en, this message translates to:
  /// **'Only that computer can change what Kaname may read for {name}, or give the reading back. Open the Kaname app there.'**
  String characterRemote(String name);

  /// No description provided for @characterLost.
  ///
  /// In en, this message translates to:
  /// **'If you no longer have that computer, this can\'t be changed yet.'**
  String get characterLost;

  /// No description provided for @characterBlockedRemote.
  ///
  /// In en, this message translates to:
  /// **'Nothing can be changed from here. Only that computer can stop its own reading and delete its permission.'**
  String get characterBlockedRemote;

  /// No description provided for @characterBlockedControl.
  ///
  /// In en, this message translates to:
  /// **'You can stop reading and delete the permission here. This computer stays in control.'**
  String get characterBlockedControl;

  /// No description provided for @characterBlockedGive.
  ///
  /// In en, this message translates to:
  /// **'You can give the reading back once {name} is no longer blocked.'**
  String characterBlockedGive(String name);

  /// No description provided for @characterBlockedOnly.
  ///
  /// In en, this message translates to:
  /// **'It can\'t read {name} now. You can give the reading back at once. Your Kaname server then needs your approval on EVE Online.'**
  String characterBlockedOnly(String name);

  /// No description provided for @characterParking.
  ///
  /// In en, this message translates to:
  /// **'A move to another computer was started and isn\'t finished. It may have been interrupted. Only that computer can continue it.'**
  String get characterParking;

  /// No description provided for @characterLostMove.
  ///
  /// In en, this message translates to:
  /// **'If you no longer have that computer, the move can\'t be finished or cancelled yet.'**
  String get characterLostMove;

  /// No description provided for @characterNeeds.
  ///
  /// In en, this message translates to:
  /// **'It needs your approval on EVE Online before it can read {name}.'**
  String characterNeeds(String name);

  /// No description provided for @characterUnfinishedHere.
  ///
  /// In en, this message translates to:
  /// **'The move to this computer isn\'t finished.'**
  String get characterUnfinishedHere;

  /// No description provided for @characterContinueMove.
  ///
  /// In en, this message translates to:
  /// **'Continue the move'**
  String get characterContinueMove;

  /// No description provided for @characterReserved.
  ///
  /// In en, this message translates to:
  /// **'Nothing is read now, because Skills isn\'t allowed. Your Kaname server can\'t read {name} until you give the reading back.'**
  String characterReserved(String name);

  /// No description provided for @characterRegistration.
  ///
  /// In en, this message translates to:
  /// **'To read it on this computer, the app first needs a Native SSO client ID.'**
  String get characterRegistration;

  /// No description provided for @characterEnterId.
  ///
  /// In en, this message translates to:
  /// **'Enter the client ID'**
  String get characterEnterId;

  /// No description provided for @characterTakeUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the move to this computer. Your Kaname server may still read {name}, or it may have stopped.'**
  String characterTakeUnknown(String name);

  /// No description provided for @characterStopUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that this computer stopped reading {name}. It may still read it, or it may have stopped.'**
  String characterStopUnknown(String name);

  /// No description provided for @characterReturnUnknown.
  ///
  /// In en, this message translates to:
  /// **'This computer has stopped reading {name}. Your Kaname server may already have taken over.'**
  String characterReturnUnknown(String name);

  /// No description provided for @characterCheck.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get characterCheck;

  /// No description provided for @characterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No skills loaded right now.'**
  String get characterEmpty;

  /// No description provided for @characterRead.
  ///
  /// In en, this message translates to:
  /// **'Read skills'**
  String get characterRead;

  /// No description provided for @characterReread.
  ///
  /// In en, this message translates to:
  /// **'Read again'**
  String get characterReread;

  /// No description provided for @characterReading.
  ///
  /// In en, this message translates to:
  /// **'Reading skills…'**
  String get characterReading;

  /// No description provided for @characterStats.
  ///
  /// In en, this message translates to:
  /// **'{count} skills, {sp} skill points'**
  String characterStats(String count, String sp);

  /// No description provided for @characterUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String characterUpdated(String time);

  /// No description provided for @characterLast.
  ///
  /// In en, this message translates to:
  /// **'Last good read {time}'**
  String characterLast(String time);

  /// No description provided for @characterNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get characterNow;

  /// No description provided for @characterMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String characterMinutes(String minutes);

  /// No description provided for @characterReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Skills can\'t be read right now.'**
  String get characterReadFailed;

  /// No description provided for @characterTryIn.
  ///
  /// In en, this message translates to:
  /// **'Try again in {minutes} minutes.'**
  String characterTryIn(String minutes);

  /// No description provided for @characterTryOne.
  ///
  /// In en, this message translates to:
  /// **'Try again in 1 minute.'**
  String get characterTryOne;

  /// No description provided for @characterApproval.
  ///
  /// In en, this message translates to:
  /// **'Allow Kaname to read {name}\'s skills'**
  String characterApproval(String name);

  /// No description provided for @characterExplain.
  ///
  /// In en, this message translates to:
  /// **'EVE Online will ask you to approve reading skills. You can remove it here at any time.'**
  String get characterExplain;

  /// No description provided for @characterSwitch.
  ///
  /// In en, this message translates to:
  /// **'If EVE Online signs you in as another character, choose Switch character first.'**
  String get characterSwitch;

  /// No description provided for @characterLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get characterLater;

  /// No description provided for @characterEve.
  ///
  /// In en, this message translates to:
  /// **'Allow on EVE Online'**
  String get characterEve;

  /// No description provided for @characterWeb.
  ///
  /// In en, this message translates to:
  /// **'Finish on EVE Online in the other tab. Kaname will notice. Approve as {name}.'**
  String characterWeb(String name);

  /// No description provided for @characterApproved.
  ///
  /// In en, this message translates to:
  /// **'Kaname may now read {name}\'s skills'**
  String characterApproved(String name);

  /// No description provided for @characterCode.
  ///
  /// In en, this message translates to:
  /// **'Approve in your browser, then enter the code it shows. Approve as {name}.'**
  String characterCode(String name);

  /// No description provided for @characterContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get characterContinue;

  /// No description provided for @characterCodeError.
  ///
  /// In en, this message translates to:
  /// **'That code doesn\'t match. Copy it again from the browser page.'**
  String get characterCodeError;

  /// No description provided for @characterWrong.
  ///
  /// In en, this message translates to:
  /// **'That wasn\'t {name}. You approved as {other} on EVE Online.'**
  String characterWrong(String name, String other);

  /// No description provided for @characterUnnamed.
  ///
  /// In en, this message translates to:
  /// **'another character'**
  String get characterUnnamed;

  /// No description provided for @characterHint.
  ///
  /// In en, this message translates to:
  /// **'On EVE\'s page, choose Switch character, then pick {name}.'**
  String characterHint(String name);

  /// No description provided for @characterRetryAs.
  ///
  /// In en, this message translates to:
  /// **'Try again as {name}'**
  String characterRetryAs(String name);

  /// No description provided for @characterMissing.
  ///
  /// In en, this message translates to:
  /// **'EVE Online left out Skills.'**
  String get characterMissing;

  /// No description provided for @characterIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Kaname saves an approval only when nothing is missing, so nothing changed.'**
  String get characterIncomplete;

  /// No description provided for @characterCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled.'**
  String get characterCancelled;

  /// No description provided for @characterUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Nothing changed.'**
  String get characterUnchanged;

  /// No description provided for @characterUnavailable.
  ///
  /// In en, this message translates to:
  /// **'EVE Online isn\'t answering. Try again when it\'s back.'**
  String get characterUnavailable;

  /// No description provided for @characterExpired.
  ///
  /// In en, this message translates to:
  /// **'This attempt ended before it finished.'**
  String get characterExpired;

  /// No description provided for @characterUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the change.'**
  String get characterUnknown;

  /// No description provided for @characterReloaded.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s details have been reloaded. Check what Kaname may read for {name} before you try again.'**
  String characterReloaded(String name);

  /// No description provided for @characterNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s details couldn\'t be reloaded either, so Kaname can\'t say whether the approval was saved.'**
  String characterNotLoaded(String name);

  /// No description provided for @characterTransferred.
  ///
  /// In en, this message translates to:
  /// **'{name} changed EVE accounts, so nothing was granted.'**
  String characterTransferred(String name);

  /// No description provided for @characterNewOwner.
  ///
  /// In en, this message translates to:
  /// **'It is no longer on this Kaname account and can\'t be added again yet. Its owner must first sign in to Kaname with it.'**
  String get characterNewOwner;

  /// No description provided for @characterRefused.
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t be given a permission from this account right now. Nothing was granted.'**
  String characterRefused(String name);

  /// No description provided for @characterRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Skills from {name}?'**
  String characterRemoveTitle(String name);

  /// No description provided for @characterRemoveInfo.
  ///
  /// In en, this message translates to:
  /// **'Kaname stops reading {name}\'s skills and deletes its access to them. To read them again, you approve it again on EVE Online.'**
  String characterRemoveInfo(String name);

  /// No description provided for @characterRemoveRequired.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server requires this permission. You can still remove it. Read skills then stops working for {name}.'**
  String characterRemoveRequired(String name);

  /// No description provided for @characterStays.
  ///
  /// In en, this message translates to:
  /// **'{name} stays on your account.'**
  String characterStays(String name);

  /// No description provided for @characterRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Remove Skills'**
  String get characterRemoveAction;

  /// No description provided for @characterRemoveParking.
  ///
  /// In en, this message translates to:
  /// **'This deletes only the access saved on your Kaname server. The move isn\'t cancelled. The other computer can still finish it.'**
  String get characterRemoveParking;

  /// No description provided for @characterRemoveConsent.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server deletes the saved permission. It has no current EVE Online approval for reading.'**
  String get characterRemoveConsent;

  /// No description provided for @characterRemoveBlocked.
  ///
  /// In en, this message translates to:
  /// **'This computer stops reading {name}\'s skills and deletes its permission. It can\'t be allowed again while {name} is blocked. This computer stays in control.'**
  String characterRemoveBlocked(String name);

  /// No description provided for @characterRemoveLocal.
  ///
  /// In en, this message translates to:
  /// **'This computer deletes its saved permission for {name}\'s skills. Skills stays blocked here and can\'t be allowed again on this computer. This computer stays in control. You can still give the reading back.'**
  String characterRemoveLocal(String name);

  /// No description provided for @characterRemoved.
  ///
  /// In en, this message translates to:
  /// **'Kaname no longer reads {name}\'s skills'**
  String characterRemoved(String name);

  /// No description provided for @characterRemovedLocal.
  ///
  /// In en, this message translates to:
  /// **'Skills permission removed from this computer'**
  String get characterRemovedLocal;

  /// No description provided for @characterRemovedServer.
  ///
  /// In en, this message translates to:
  /// **'Skills permission removed from your Kaname server'**
  String get characterRemovedServer;

  /// No description provided for @characterRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t remove this.'**
  String get characterRemoveFailed;

  /// No description provided for @characterRemoveUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the removal. It may still read {name}\'s skills.'**
  String characterRemoveUnknown(String name);

  /// No description provided for @characterParkingUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the removal. The permission may still be saved on your Kaname server.'**
  String get characterParkingUnknown;

  /// No description provided for @characterTakeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Move reading of {name} to this computer?'**
  String characterTakeQuestion(String name);

  /// No description provided for @characterTakeTitle.
  ///
  /// In en, this message translates to:
  /// **'Move reading of {name} to this computer'**
  String characterTakeTitle(String name);

  /// No description provided for @characterTakeInfo.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server stops reading {name} first. You then approve on EVE Online as {name}, and this computer can then read it.'**
  String characterTakeInfo(String name);

  /// No description provided for @characterTakeCaution.
  ///
  /// In en, this message translates to:
  /// **'From then on, only the app on this computer can read {name}. Moving it back needs this computer. Don\'t wipe it or give it away before you do.'**
  String characterTakeCaution(String name);

  /// No description provided for @characterTake.
  ///
  /// In en, this message translates to:
  /// **'Move reading'**
  String get characterTake;

  /// No description provided for @characterTakeStart.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server stops reading'**
  String get characterTakeStart;

  /// No description provided for @characterApproveAs.
  ///
  /// In en, this message translates to:
  /// **'You approve on EVE Online as {name}'**
  String characterApproveAs(String name);

  /// No description provided for @characterTakeFinish.
  ///
  /// In en, this message translates to:
  /// **'This computer can read it'**
  String get characterTakeFinish;

  /// No description provided for @characterMoving.
  ///
  /// In en, this message translates to:
  /// **'Moving…'**
  String get characterMoving;

  /// No description provided for @characterFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish later'**
  String get characterFinish;

  /// No description provided for @characterFinishMove.
  ///
  /// In en, this message translates to:
  /// **'Approve on EVE Online and Kaname goes on by itself. Nobody reads {name} until you do.'**
  String characterFinishMove(String name);

  /// No description provided for @characterMovePending.
  ///
  /// In en, this message translates to:
  /// **'Nobody reads {name} until the move is finished.'**
  String characterMovePending(String name);

  /// No description provided for @characterLocalWait.
  ///
  /// In en, this message translates to:
  /// **'Finish on EVE Online in your browser. Kaname will notice. Approve as {name}.'**
  String characterLocalWait(String name);

  /// No description provided for @characterTakeFailed.
  ///
  /// In en, this message translates to:
  /// **'The move didn\'t go through. This computer didn\'t take over reading of {name}.'**
  String characterTakeFailed(String name);

  /// No description provided for @characterTakeCheck.
  ///
  /// In en, this message translates to:
  /// **'Try again from this computer. If it stays like this, Kaname has no way to reset it yet.'**
  String get characterTakeCheck;

  /// No description provided for @characterTakeRefused.
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t be moved to this computer right now.'**
  String characterTakeRefused(String name);

  /// No description provided for @characterTaken.
  ///
  /// In en, this message translates to:
  /// **'This computer can now read {name}'**
  String characterTaken(String name);

  /// No description provided for @characterGiveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Let your Kaname server read {name}?'**
  String characterGiveQuestion(String name);

  /// No description provided for @characterGiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Let your Kaname server read {name}'**
  String characterGiveTitle(String name);

  /// No description provided for @characterGiveInfo.
  ///
  /// In en, this message translates to:
  /// **'This computer stops reading {name} first. Your Kaname server then needs an approval on EVE Online as {name}. Until it has one, nobody reads it.'**
  String characterGiveInfo(String name);

  /// No description provided for @characterGiveAction.
  ///
  /// In en, this message translates to:
  /// **'Stop reading here'**
  String get characterGiveAction;

  /// No description provided for @characterGave.
  ///
  /// In en, this message translates to:
  /// **'This computer stopped reading'**
  String get characterGave;

  /// No description provided for @characterGiveFinish.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server can read it'**
  String get characterGiveFinish;

  /// No description provided for @characterGiveUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that the reading was given back.'**
  String get characterGiveUnconfirmed;

  /// No description provided for @characterTryHere.
  ///
  /// In en, this message translates to:
  /// **'Try again from here.'**
  String get characterTryHere;

  /// No description provided for @characterReturned.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server can now read {name}'**
  String characterReturned(String name);

  /// No description provided for @characterPartial.
  ///
  /// In en, this message translates to:
  /// **'No approval was saved. This computer has already given control back to your Kaname server.'**
  String get characterPartial;

  /// No description provided for @accessDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get accessDetails;

  /// No description provided for @accessDetailsFor.
  ///
  /// In en, this message translates to:
  /// **'Details for {name}'**
  String accessDetailsFor(String name);

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account and characters'**
  String get accountTitle;

  /// No description provided for @accountLink.
  ///
  /// In en, this message translates to:
  /// **'Your characters, your access and where you\'re signed in'**
  String get accountLink;

  /// No description provided for @accountIntro.
  ///
  /// In en, this message translates to:
  /// **'These characters share one Kaname account.'**
  String get accountIntro;

  /// No description provided for @accountOne.
  ///
  /// In en, this message translates to:
  /// **'Add your other characters and any of them signs you in here.'**
  String get accountOne;

  /// No description provided for @accountMoreFor.
  ///
  /// In en, this message translates to:
  /// **'More for {name}'**
  String accountMoreFor(String name);

  /// No description provided for @accountMain.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get accountMain;

  /// No description provided for @accountBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get accountBlocked;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Pick the alt on EVE Online. If EVE signs you in as your main, choose Switch character first.'**
  String get accountAddHint;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname asks for no permissions now. You can allow them later.'**
  String get accountAddPrivacy;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} added'**
  String accountAdded(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} added, and its own Kaname account was closed. Any EVE permissions it has stay as they are. Undo takes it off this account but doesn\'t bring that one back.'**
  String accountAbsorbed(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get accountUndo;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Undo available for 8 seconds.'**
  String get accountUndoSpoken;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Taking {name} off your account…'**
  String accountUndoing(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} is off your account again'**
  String accountUndone(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} is off your account again. Its old Kaname account stays closed. Signing in as {name} starts a new one.'**
  String accountRetired(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'It\'s too late to undo adding {name}. Check your characters to see your account as it is now.'**
  String accountTooLate(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t undo that. The server refused it, so it changed nothing. Check your characters to see your account as it is now.'**
  String get accountUndoRefused;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get accountOpen;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Open Account and characters'**
  String get accountOpenPage;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that {name} was taken off. Sign in again to see your account as it is now.'**
  String accountUndoUnknown(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} is already on this account. Nothing changed.'**
  String accountAlready(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'To add another one, choose Switch character on EVE Online.'**
  String get accountSwitch;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} is linked to another Kaname account. Nothing changed.'**
  String accountElsewhere(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} changed EVE accounts, so it wasn\'t added.'**
  String accountOwnership(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Kaname as {name} once, then add it again.'**
  String accountOwnershipHint(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the change. Your account has been reloaded.'**
  String get accountAddUnknown;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Check your characters before you try again.'**
  String get accountBeforeRetry;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the change. Your characters couldn\'t be reloaded either, so Kaname can\'t say whether one was added.'**
  String get accountAddLost;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Your main is the name {organisation} sees for you. Making {name} your main changes neither your access nor who you are signed in as.'**
  String accountMainWhy(String organisation, String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Making {name} your main changes neither your access nor who you are signed in as.'**
  String accountMainEffect(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Making main…'**
  String get accountMaking;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} is your main now'**
  String accountNewMain(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t change your main. It\'s still {name}.'**
  String accountMainRefused(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm your new main.'**
  String get accountMainUncertain;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t make {name} your main.'**
  String accountMainOther(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Your main is {name} now.'**
  String accountMainChanged(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Your main is {name}.'**
  String accountMainStill(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'It is no longer on your account.'**
  String get accountMainGone;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Your characters couldn\'t be reloaded either, so Kaname can\'t say who your main is.'**
  String get accountMainUnknown;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'This is your main. Make another character your main first, then you can remove {name}.'**
  String accountMainBlocked(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} is the only character on your account, so it can\'t be removed.'**
  String accountOnly(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'{name} was removed from the account, so you are signed out here. Signing in as {name} would start a new account.'**
  String accountSelfRemoved(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Only {name} makes you a member of {organisation}. Without it your member status ends.'**
  String accountOnlyMember(String name, String organisation);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Without it your member status ends.'**
  String get accountMemberEnds;

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'You stay a guest through {name}.'**
  String accountStaysGuest(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Only {name} makes you a guest. Without it your guest status ends.'**
  String accountOnlyGuest(String name);

  /// Account and characters: a membership action.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in ended. This computer had already deleted its EVE permission for one character. Sign in again to check your characters.'**
  String get accountDeletionInterrupted;

  /// No description provided for @accountAdd.
  ///
  /// In en, this message translates to:
  /// **'Add a character'**
  String get accountAdd;

  /// No description provided for @accountRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from account'**
  String get accountRemove;

  /// No description provided for @accountProgress.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total} characters'**
  String accountProgress(String shown, String total);

  /// No description provided for @accountComplete.
  ///
  /// In en, this message translates to:
  /// **'Showing all {total} characters'**
  String accountComplete(String total);

  /// No description provided for @accountLegacyTotal.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} characters'**
  String accountLegacyTotal(String shown);

  /// No description provided for @accountAppended.
  ///
  /// In en, this message translates to:
  /// **'More characters loaded. {progress}'**
  String accountAppended(String progress);

  /// No description provided for @accountLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading your characters'**
  String get accountLoading;

  /// No description provided for @accountPending.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get accountPending;

  /// No description provided for @accountRestarting.
  ///
  /// In en, this message translates to:
  /// **'Loading your characters again'**
  String get accountRestarting;

  /// No description provided for @accountPageFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load more characters.'**
  String get accountPageFailed;

  /// No description provided for @accountFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load your characters.'**
  String get accountFailed;

  /// No description provided for @accountUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Nothing changed on your account.'**
  String get accountUnchanged;

  /// No description provided for @accountLegacy.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t show corporations, why you have access or your groups yet. It also has no Undo after you add a character.'**
  String get accountLegacy;

  /// No description provided for @accountUpgrade.
  ///
  /// In en, this message translates to:
  /// **'It needs an update from whoever runs it.'**
  String get accountUpgrade;

  /// No description provided for @accountUseDetails.
  ///
  /// In en, this message translates to:
  /// **'Open a character to see what Kaname may read and who reads it.'**
  String get accountUseDetails;

  /// No description provided for @accountMoved.
  ///
  /// In en, this message translates to:
  /// **'Something on your account changed, so the list starts again from the top. A character you saw before may now be further down.'**
  String get accountMoved;

  /// No description provided for @accountRestartFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the changed list. These cards are from before the change.'**
  String get accountRestartFailed;

  /// No description provided for @accountManaged.
  ///
  /// In en, this message translates to:
  /// **'Managed on that computer'**
  String get accountManaged;

  /// No description provided for @accountBlockedHelp.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked on this Kaname. Ask an admin about it.'**
  String accountBlockedHelp(String name);

  /// No description provided for @accountEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet'**
  String get accountEmpty;

  /// No description provided for @accountPaused.
  ///
  /// In en, this message translates to:
  /// **'Nothing right now'**
  String get accountPaused;

  /// No description provided for @accountNeeds.
  ///
  /// In en, this message translates to:
  /// **'Your Kaname server needs your approval on EVE Online before it can read {name}.'**
  String accountNeeds(String name);

  /// No description provided for @accountDrift.
  ///
  /// In en, this message translates to:
  /// **'Skills needs your approval again, because this Kaname server\'s permission rules have changed.'**
  String get accountDrift;

  /// No description provided for @accountAllowFor.
  ///
  /// In en, this message translates to:
  /// **'Allow Skills again for {name}'**
  String accountAllowFor(String name);

  /// No description provided for @accountSaved.
  ///
  /// In en, this message translates to:
  /// **'Still saved on your Kaname server'**
  String get accountSaved;

  /// No description provided for @accountMoving.
  ///
  /// In en, this message translates to:
  /// **'A move to another computer isn\'t finished. Only that computer can continue it.'**
  String get accountMoving;

  /// No description provided for @accountWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the move'**
  String get accountWaiting;

  /// No description provided for @accountUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the move to this computer.'**
  String get accountUnconfirmed;

  /// No description provided for @accountStopped.
  ///
  /// In en, this message translates to:
  /// **'This computer has stopped reading {name}. Your Kaname server may already have taken over.'**
  String accountStopped(String name);

  /// No description provided for @accountNoSkills.
  ///
  /// In en, this message translates to:
  /// **'Nothing is read now, because Skills isn\'t allowed.'**
  String get accountNoSkills;

  /// No description provided for @accountRetryFor.
  ///
  /// In en, this message translates to:
  /// **'Try again for {name}'**
  String accountRetryFor(String name);

  /// No description provided for @accountNoFacts.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load what it may read, or who reads your characters.'**
  String get accountNoFacts;

  /// No description provided for @accountRenew.
  ///
  /// In en, this message translates to:
  /// **'Needs signing in again'**
  String get accountRenew;

  /// No description provided for @accountSignAgain.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get accountSignAgain;

  /// No description provided for @accountLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Only this computer reads {name}, so no other device shows this.'**
  String accountLocalOnly(String name);

  /// No description provided for @accountUnknownCorporation.
  ///
  /// In en, this message translates to:
  /// **'Corporation not known yet'**
  String get accountUnknownCorporation;

  /// No description provided for @accountUnknownAlliance.
  ///
  /// In en, this message translates to:
  /// **'Alliance not known yet'**
  String get accountUnknownAlliance;

  /// No description provided for @accountNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved on your Kaname server'**
  String get accountNotSaved;

  /// No description provided for @accountStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that this computer stopped reading {name}.'**
  String accountStopFailed(String name);

  /// No description provided for @esiAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'EVE account'**
  String get esiAccountTitle;

  /// No description provided for @esiSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to server'**
  String get esiSignIn;

  /// No description provided for @esiSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out of server'**
  String get esiSignOut;

  /// No description provided for @esiSecureConnection.
  ///
  /// In en, this message translates to:
  /// **'Server sign-in needs a secure connection.'**
  String get esiSecureConnection;

  /// No description provided for @esiOpenBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open EVE sign-in'**
  String get esiOpenBrowser;

  /// No description provided for @esiFinishSignIn.
  ///
  /// In en, this message translates to:
  /// **'Finish sign-in'**
  String get esiFinishSignIn;

  /// No description provided for @esiFinishAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Finish authorization'**
  String get esiFinishAuthorization;

  /// No description provided for @esiCompletionCode.
  ///
  /// In en, this message translates to:
  /// **'Code shown in your browser'**
  String get esiCompletionCode;

  /// No description provided for @esiBrowserInstruction.
  ///
  /// In en, this message translates to:
  /// **'Approve in your browser, then return here.'**
  String get esiBrowserInstruction;

  /// No description provided for @esiCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get esiCancel;

  /// No description provided for @esiReadNativeSkills.
  ///
  /// In en, this message translates to:
  /// **'Read skills in solo mode'**
  String get esiReadNativeSkills;

  /// No description provided for @esiReturnHolder.
  ///
  /// In en, this message translates to:
  /// **'Park device and return holder'**
  String get esiReturnHolder;

  /// No description provided for @esiNativeRegistration.
  ///
  /// In en, this message translates to:
  /// **'Native SSO client ID'**
  String get esiNativeRegistration;

  /// No description provided for @esiSaveRegistration.
  ///
  /// In en, this message translates to:
  /// **'Save client ID'**
  String get esiSaveRegistration;

  /// No description provided for @esiNativeIdentify.
  ///
  /// In en, this message translates to:
  /// **'Sign in on this device'**
  String get esiNativeIdentify;

  /// No description provided for @esiNativeAuthorize.
  ///
  /// In en, this message translates to:
  /// **'Allow and authorize solo skills'**
  String get esiNativeAuthorize;

  /// No description provided for @esiNativeDisable.
  ///
  /// In en, this message translates to:
  /// **'Disable solo skills'**
  String get esiNativeDisable;

  /// No description provided for @esiNativeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Desktop credential storage is unavailable. Unlock the system keyring and reopen Kaname.'**
  String get esiNativeUnavailable;

  /// No description provided for @esiServerPilot.
  ///
  /// In en, this message translates to:
  /// **'Server: {name}'**
  String esiServerPilot(String name);

  /// No description provided for @esiNativePilot.
  ///
  /// In en, this message translates to:
  /// **'Device: {name}'**
  String esiNativePilot(String name);

  /// No description provided for @esiDeviceHolder.
  ///
  /// In en, this message translates to:
  /// **'This device holds solo skills access.'**
  String get esiDeviceHolder;

  /// No description provided for @esiHolderPending.
  ///
  /// In en, this message translates to:
  /// **'Handoff is pending. Resume on the original device.'**
  String get esiHolderPending;

  /// No description provided for @esiHolderReserved.
  ///
  /// In en, this message translates to:
  /// **'The holder is reserved. Complete fresh authorization to read skills.'**
  String get esiHolderReserved;

  /// No description provided for @esiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Kaname could not complete the EVE request.'**
  String get esiUnavailable;

  /// No description provided for @esiCancelled.
  ///
  /// In en, this message translates to:
  /// **'The EVE request was cancelled.'**
  String get esiCancelled;

  /// No description provided for @esiBlocked.
  ///
  /// In en, this message translates to:
  /// **'This account, device, or scope cannot perform the request.'**
  String get esiBlocked;

  /// No description provided for @esiTakeNotAccepted.
  ///
  /// In en, this message translates to:
  /// **'The take did not go through. You can start a new take if the character is free.'**
  String get esiTakeNotAccepted;

  /// No description provided for @esiTakeUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The take is still unconfirmed. Another retry may not settle it.'**
  String get esiTakeUnconfirmed;

  /// No description provided for @esiSignedOut.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to continue.'**
  String get esiSignedOut;

  /// No description provided for @esiReauthorize.
  ///
  /// In en, this message translates to:
  /// **'Authorize skills access again before reading skills.'**
  String get esiReauthorize;

  /// No description provided for @esiSkillsBusy.
  ///
  /// In en, this message translates to:
  /// **'Kaname is busy. Try the skills read again shortly.'**
  String get esiSkillsBusy;

  /// No description provided for @esiRefusedBudget.
  ///
  /// In en, this message translates to:
  /// **'EVE’s rate limit does not allow this request yet.'**
  String get esiRefusedBudget;

  /// No description provided for @esiRefusedStopped.
  ///
  /// In en, this message translates to:
  /// **'EVE calls are paused because a request limit was reached.'**
  String get esiRefusedStopped;

  /// No description provided for @esiRefusedQueueFull.
  ///
  /// In en, this message translates to:
  /// **'The EVE request queue is full.'**
  String get esiRefusedQueueFull;

  /// No description provided for @esiRefusedWaitExpired.
  ///
  /// In en, this message translates to:
  /// **'This request expired while waiting to be sent.'**
  String get esiRefusedWaitExpired;

  /// No description provided for @esiRefusedNegativeCached.
  ///
  /// In en, this message translates to:
  /// **'EVE recently refused this read or reported it missing.'**
  String get esiRefusedNegativeCached;

  /// No description provided for @esiRefusedNotDue.
  ///
  /// In en, this message translates to:
  /// **'The current EVE data is not due to be refreshed.'**
  String get esiRefusedNotDue;

  /// No description provided for @esiRefusedOutage.
  ///
  /// In en, this message translates to:
  /// **'EVE requests are paused while Tranquility is unavailable.'**
  String get esiRefusedOutage;

  /// No description provided for @esiRefusedStateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Kaname could not confirm a safe slot for this EVE request.'**
  String get esiRefusedStateUnavailable;

  /// No description provided for @esiRefusedCorpBusy.
  ///
  /// In en, this message translates to:
  /// **'Another caller is already checking this corporation data.'**
  String get esiRefusedCorpBusy;

  /// No description provided for @esiRefusedScopeCapacity.
  ///
  /// In en, this message translates to:
  /// **'Kaname is tracking too many EVE request limits.'**
  String get esiRefusedScopeCapacity;

  /// No description provided for @esiRefusedRouteConflict.
  ///
  /// In en, this message translates to:
  /// **'EVE reported conflicting limits for this request.'**
  String get esiRefusedRouteConflict;

  /// No description provided for @esiRefusedInvalidContext.
  ///
  /// In en, this message translates to:
  /// **'The current request or account could not be used safely.'**
  String get esiRefusedInvalidContext;

  /// No description provided for @esiRefusedStateRecovering.
  ///
  /// In en, this message translates to:
  /// **'One request is already checking this EVE rate limit.'**
  String get esiRefusedStateRecovering;

  /// No description provided for @esiRetryAfter.
  ///
  /// In en, this message translates to:
  /// **'Retry after {date} at {time}.'**
  String esiRetryAfter(String date, String time);

  /// No description provided for @esiRetryNow.
  ///
  /// In en, this message translates to:
  /// **'You can try again now.'**
  String get esiRetryNow;

  /// No description provided for @esiSkillsResult.
  ///
  /// In en, this message translates to:
  /// **'{count} skills, {totalSp} skill points'**
  String esiSkillsResult(int count, int totalSp);

  /// No description provided for @unlinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from your account?'**
  String unlinkTitle(String name);

  /// No description provided for @unlinkChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking its EVE permissions…'**
  String get unlinkChecking;

  /// No description provided for @unlinkCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t check {name}\'s EVE permissions. Nothing changed.'**
  String unlinkCheckFailed(String name);

  /// No description provided for @unlinkClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get unlinkClose;

  /// No description provided for @unlinkSignOut.
  ///
  /// In en, this message translates to:
  /// **'Devices signed in as {name} are signed out.'**
  String unlinkSignOut(String name);

  /// No description provided for @unlinkOtherSignOut.
  ///
  /// In en, this message translates to:
  /// **'Other devices signed in as {name} are signed out too.'**
  String unlinkOtherSignOut(String name);

  /// No description provided for @unlinkNew.
  ///
  /// In en, this message translates to:
  /// **'{name} can no longer sign in to this account. Signing in as {name} starts a new one.'**
  String unlinkNew(String name);

  /// No description provided for @unlinkChoice.
  ///
  /// In en, this message translates to:
  /// **'Also remove its EVE permissions'**
  String get unlinkChoice;

  /// No description provided for @unlinkDelete.
  ///
  /// In en, this message translates to:
  /// **'Skills. Your Kaname server deletes its saved permission. Reading {name} again needs a new approval on EVE Online.'**
  String unlinkDelete(String name);

  /// No description provided for @unlinkKeep.
  ///
  /// In en, this message translates to:
  /// **'Skills stays saved on your Kaname server. Nobody on this account can use or remove it. An account that {name} joins later can.'**
  String unlinkKeep(String name);

  /// No description provided for @unlinkKeepHere.
  ///
  /// In en, this message translates to:
  /// **'Skills stays saved on this computer. It may go on reading {name}.'**
  String unlinkKeepHere(String name);

  /// No description provided for @unlinkConsent.
  ///
  /// In en, this message translates to:
  /// **'Skills. Your Kaname server deletes the saved permission. It has no current EVE Online approval for reading.'**
  String get unlinkConsent;

  /// No description provided for @unlinkBlocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked on this Kaname server. You can remove it, but while it is blocked it can\'t sign in to Kaname or be added to an account again.'**
  String unlinkBlocked(String name);

  /// No description provided for @unlinkBlockedDelete.
  ///
  /// In en, this message translates to:
  /// **'Skills. Your Kaname server deletes its saved permission.'**
  String get unlinkBlockedDelete;

  /// No description provided for @unlinkHere.
  ///
  /// In en, this message translates to:
  /// **'This computer stays in control of reading {name}. To give the reading back, cancel and do that first.'**
  String unlinkHere(String name);

  /// No description provided for @unlinkHereDelete.
  ///
  /// In en, this message translates to:
  /// **'Skills. This computer deletes its saved permission and stops reading {name}.'**
  String unlinkHereDelete(String name);

  /// No description provided for @unlinkRemote.
  ///
  /// In en, this message translates to:
  /// **'Another computer controls reading of {name}. It keeps any permission saved there and may go on reading. Kaname can\'t delete that from here.'**
  String unlinkRemote(String name);

  /// No description provided for @unlinkRemoteHelp.
  ///
  /// In en, this message translates to:
  /// **'To delete it, cancel and remove Skills in the Kaname app on that computer first. If you no longer have that computer, this can\'t be changed yet.'**
  String get unlinkRemoteHelp;

  /// No description provided for @unlinkParking.
  ///
  /// In en, this message translates to:
  /// **'A move of {name} to another computer isn\'t finished. Removing it from your account doesn\'t cancel the move.'**
  String unlinkParking(String name);

  /// No description provided for @unlinkParkingDelete.
  ///
  /// In en, this message translates to:
  /// **'Skills. This deletes only the access saved on your Kaname server.'**
  String get unlinkParkingDelete;

  /// No description provided for @unlinkTaking.
  ///
  /// In en, this message translates to:
  /// **'The move to this computer isn\'t confirmed. A permission may stay saved on your Kaname server. Nobody on this account could use or remove it.'**
  String get unlinkTaking;

  /// No description provided for @unlinkStopped.
  ///
  /// In en, this message translates to:
  /// **'Giving the reading back isn\'t confirmed. This computer has stopped reading {name}. A permission may stay saved on your Kaname server. Nobody on this account could use or remove it.'**
  String unlinkStopped(String name);

  /// No description provided for @unlinkStopping.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that this computer stopped reading {name}. A permission may stay saved on this computer, and it may go on reading.'**
  String unlinkStopping(String name);

  /// No description provided for @unlinkSettle.
  ///
  /// In en, this message translates to:
  /// **'To settle the move first, cancel and press Try again in the character\'s details. You can\'t do that once {name} is removed.'**
  String unlinkSettle(String name);

  /// No description provided for @unlinkOld.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t remove EVE permissions here yet. It keeps any that {name} has.'**
  String unlinkOld(String name);

  /// No description provided for @unlinkSelf.
  ///
  /// In en, this message translates to:
  /// **'You are signed in as {name}. Removing it signs you out here. Sign in again as {main} or another character on the account.'**
  String unlinkSelf(String name, String main);

  /// No description provided for @unlinkSelfAction.
  ///
  /// In en, this message translates to:
  /// **'Remove and sign out'**
  String get unlinkSelfAction;

  /// No description provided for @unlinkAction.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String unlinkAction(String name);

  /// No description provided for @unlinkBusy.
  ///
  /// In en, this message translates to:
  /// **'Removing…'**
  String get unlinkBusy;

  /// No description provided for @unlinkAnnounce.
  ///
  /// In en, this message translates to:
  /// **'Removing {name}'**
  String unlinkAnnounce(String name);

  /// No description provided for @unlinkDone.
  ///
  /// In en, this message translates to:
  /// **'{name} removed from your account.'**
  String unlinkDone(String name);

  /// No description provided for @unlinkDoneWithAccess.
  ///
  /// In en, this message translates to:
  /// **'{name} removed from your account. Its EVE permissions were removed too.'**
  String unlinkDoneWithAccess(String name);

  /// No description provided for @unlinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t remove {name}. Nothing changed.'**
  String unlinkFailed(String name);

  /// No description provided for @unlinkStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that this computer deleted its permission. This app didn\'t send the removal. Try again, or clear the choice to send it anyway.'**
  String get unlinkStopFailed;

  /// No description provided for @unlinkPartial.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t remove {name} from your account. This computer has already deleted its permission.'**
  String unlinkPartial(String name);

  /// No description provided for @unlinkLost.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that {name} was removed. Sign in again to see your account as it is now.'**
  String unlinkLost(String name);

  /// No description provided for @unlinkConditional.
  ///
  /// In en, this message translates to:
  /// **'If this request went through, it removed {name} from your account.'**
  String unlinkConditional(String name);

  /// No description provided for @unlinkConditionalServer.
  ///
  /// In en, this message translates to:
  /// **'If this request went through, it removed {name} from your account and deleted its EVE permissions from your Kaname server.'**
  String unlinkConditionalServer(String name);

  /// No description provided for @unlinkLocalDone.
  ///
  /// In en, this message translates to:
  /// **'This computer has already deleted its permission.'**
  String get unlinkLocalDone;

  /// No description provided for @esiRosterTitle.
  ///
  /// In en, this message translates to:
  /// **'Linked characters'**
  String get esiRosterTitle;

  /// No description provided for @esiRosterAccountState.
  ///
  /// In en, this message translates to:
  /// **'Account state: {state}'**
  String esiRosterAccountState(String state);

  /// No description provided for @esiRosterMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get esiRosterMember;

  /// No description provided for @esiRosterGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get esiRosterGuest;

  /// No description provided for @esiRosterNone.
  ///
  /// In en, this message translates to:
  /// **'No membership'**
  String get esiRosterNone;

  /// No description provided for @esiRosterNoAlliance.
  ///
  /// In en, this message translates to:
  /// **'No alliance'**
  String get esiRosterNoAlliance;

  /// No description provided for @esiRosterAffiliationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Affiliation unknown'**
  String get esiRosterAffiliationUnknown;

  /// No description provided for @esiRosterAffiliationObserved.
  ///
  /// In en, this message translates to:
  /// **'Affiliation observed: {date}'**
  String esiRosterAffiliationObserved(String date);

  /// No description provided for @esiRosterMain.
  ///
  /// In en, this message translates to:
  /// **'Main: {name}'**
  String esiRosterMain(String name);

  /// No description provided for @esiRosterSigner.
  ///
  /// In en, this message translates to:
  /// **'Signed in as: {name}'**
  String esiRosterSigner(String name);

  /// No description provided for @esiRosterBlocked.
  ///
  /// In en, this message translates to:
  /// **'{name} (blocked)'**
  String esiRosterBlocked(String name);

  /// No description provided for @esiRosterLink.
  ///
  /// In en, this message translates to:
  /// **'Link character'**
  String get esiRosterLink;

  /// No description provided for @esiRosterLinkInstruction.
  ///
  /// In en, this message translates to:
  /// **'Use EVE sign-in for the character you want to link, then return here.'**
  String get esiRosterLinkInstruction;

  /// No description provided for @esiRosterFinishLink.
  ///
  /// In en, this message translates to:
  /// **'Finish linking'**
  String get esiRosterFinishLink;

  /// No description provided for @esiRosterLinked.
  ///
  /// In en, this message translates to:
  /// **'Character linked.'**
  String get esiRosterLinked;

  /// No description provided for @esiRosterMakeMain.
  ///
  /// In en, this message translates to:
  /// **'Make main'**
  String get esiRosterMakeMain;

  /// No description provided for @esiRosterUnlink.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get esiRosterUnlink;

  /// No description provided for @esiRosterMainRequired.
  ///
  /// In en, this message translates to:
  /// **'Select a new main before unlinking this character.'**
  String get esiRosterMainRequired;

  /// No description provided for @esiRosterRefused.
  ///
  /// In en, this message translates to:
  /// **'Kaname did not change the linked characters.'**
  String get esiRosterRefused;

  /// No description provided for @esiRosterNext.
  ///
  /// In en, this message translates to:
  /// **'Next characters'**
  String get esiRosterNext;

  /// No description provided for @esiRosterRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh characters'**
  String get esiRosterRefresh;

  /// No description provided for @esiRosterBusy.
  ///
  /// In en, this message translates to:
  /// **'The character list is busy. Try again.'**
  String get esiRosterBusy;

  /// No description provided for @esiRosterUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The character list is unavailable.'**
  String get esiRosterUnavailable;

  /// No description provided for @esiRosterRecovery.
  ///
  /// In en, this message translates to:
  /// **'Kaname could not confirm the unlink. Revoke the old session, then sign in again to see your characters and call history.'**
  String get esiRosterRecovery;

  /// No description provided for @esiRosterRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke old session'**
  String get esiRosterRevoke;

  /// No description provided for @esiRosterRevoking.
  ///
  /// In en, this message translates to:
  /// **'Revoking the old session…'**
  String get esiRosterRevoking;

  /// No description provided for @ownRequestsIntro.
  ///
  /// In en, this message translates to:
  /// **'What Kaname asked EVE Online for your characters in the last seven days.'**
  String get ownRequestsIntro;

  /// No description provided for @ownRequestsWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get ownRequestsWhen;

  /// No description provided for @ownRequestsCharacter.
  ///
  /// In en, this message translates to:
  /// **'Character'**
  String get ownRequestsCharacter;

  /// No description provided for @ownRequestsPurpose.
  ///
  /// In en, this message translates to:
  /// **'What for'**
  String get ownRequestsPurpose;

  /// No description provided for @ownRequestsResult.
  ///
  /// In en, this message translates to:
  /// **'Result'**
  String get ownRequestsResult;

  /// No description provided for @ownRequestsSkills.
  ///
  /// In en, this message translates to:
  /// **'Read skills'**
  String get ownRequestsSkills;

  /// No description provided for @ownRequestsUnnamed.
  ///
  /// In en, this message translates to:
  /// **'A character on your account'**
  String get ownRequestsUnnamed;

  /// No description provided for @ownRequestsAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get ownRequestsAnswered;

  /// No description provided for @ownRequestsNotSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get ownRequestsNotSent;

  /// No description provided for @ownRequestsError.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get ownRequestsError;

  /// No description provided for @ownRequestsStatus.
  ///
  /// In en, this message translates to:
  /// **'EVE Online answered {code}'**
  String ownRequestsStatus(int code);

  /// No description provided for @ownRequestsNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get ownRequestsNoAnswer;

  /// No description provided for @ownRequestsUnknownResult.
  ///
  /// In en, this message translates to:
  /// **'Result not known'**
  String get ownRequestsUnknownResult;

  /// No description provided for @ownRequestsNotSentNote.
  ///
  /// In en, this message translates to:
  /// **'Not sent means that Kaname held the request back before it reached EVE Online.'**
  String get ownRequestsNotSentNote;

  /// No description provided for @ownRequestsOlder.
  ///
  /// In en, this message translates to:
  /// **'Show older requests'**
  String get ownRequestsOlder;

  /// No description provided for @ownRequestsEnd.
  ///
  /// In en, this message translates to:
  /// **'These are all of them. Kaname deletes a request after seven days.'**
  String get ownRequestsEnd;

  /// No description provided for @ownRequestsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading your requests'**
  String get ownRequestsLoading;

  /// No description provided for @ownRequestsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No requests in the last seven days'**
  String get ownRequestsEmpty;

  /// No description provided for @ownRequestsEmptyDetail.
  ///
  /// In en, this message translates to:
  /// **'They show here after Kaname reads something for you, such as skills.'**
  String get ownRequestsEmptyDetail;

  /// No description provided for @ownRequestsFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load your requests.'**
  String get ownRequestsFailed;

  /// No description provided for @ownRequestsOlderFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load older requests.'**
  String get ownRequestsOlderFailed;

  /// No description provided for @ownRequestsSpoken.
  ///
  /// In en, this message translates to:
  /// **'{time}, {character}, {purpose}, {result}'**
  String ownRequestsSpoken(
    String time,
    String character,
    String purpose,
    String result,
  );

  /// No description provided for @requestToday.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String requestToday(String time);

  /// No description provided for @requestYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String requestYesterday(String time);

  /// No description provided for @requestOnDate.
  ///
  /// In en, this message translates to:
  /// **'{date} {time}'**
  String requestOnDate(String date, String time);

  /// No description provided for @requestRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get requestRefresh;

  /// No description provided for @requestTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get requestTryAgain;

  /// No description provided for @requestBusy.
  ///
  /// In en, this message translates to:
  /// **'Kaname is busy right now. Try again in a moment.'**
  String get requestBusy;

  /// No description provided for @requestAffiliation.
  ///
  /// In en, this message translates to:
  /// **'Corporation and alliance of characters'**
  String get requestAffiliation;

  /// No description provided for @requestCorporation.
  ///
  /// In en, this message translates to:
  /// **'Corporation details'**
  String get requestCorporation;

  /// No description provided for @requestAlliance.
  ///
  /// In en, this message translates to:
  /// **'Alliance details'**
  String get requestAlliance;

  /// No description provided for @installRequestTotalsIntro.
  ///
  /// In en, this message translates to:
  /// **'How often this Kaname asked EVE Online'**
  String get installRequestTotalsIntro;

  /// No description provided for @requestTotalsTitle.
  ///
  /// In en, this message translates to:
  /// **'EVE requests'**
  String get requestTotalsTitle;

  /// No description provided for @requestTotalsIntro.
  ///
  /// In en, this message translates to:
  /// **'How often this Kaname asked EVE Online over five full days, counted by kind of request.'**
  String get requestTotalsIntro;

  /// No description provided for @requestTotalsSkills.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get requestTotalsSkills;

  /// No description provided for @requestTotalsType.
  ///
  /// In en, this message translates to:
  /// **'Request'**
  String get requestTotalsType;

  /// No description provided for @requestTotalsRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get requestTotalsRequests;

  /// No description provided for @requestTotalsExplanation.
  ///
  /// In en, this message translates to:
  /// **'New totals come out once a day, after midnight EVE time. Requests for private data of a character, such as skills, are left out when only a few accounts made them, so that nobody can be recognised. Requests for public data, such as corporation details, are not limited in this way.'**
  String get requestTotalsExplanation;

  /// No description provided for @requestTotalsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No totals to show'**
  String get requestTotalsEmpty;

  /// No description provided for @requestTotalsEmptyDetail.
  ///
  /// In en, this message translates to:
  /// **'The server doesn\'t say why. It may not have counted five full days yet, there may have been no requests in that time, or only a few accounts made private ones.'**
  String get requestTotalsEmptyDetail;

  /// No description provided for @requestTotalsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading the totals'**
  String get requestTotalsLoading;

  /// No description provided for @requestTotalsFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the totals.'**
  String get requestTotalsFailed;

  /// No description provided for @requestTotalsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 request} other{{count} requests}}'**
  String requestTotalsCount(int count);

  /// No description provided for @requestTotalsErrors.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String requestTotalsErrors(String count);

  /// No description provided for @requestTotalsNoneFailed.
  ///
  /// In en, this message translates to:
  /// **'None failed'**
  String get requestTotalsNoneFailed;

  /// No description provided for @requestTotalsSpoken.
  ///
  /// In en, this message translates to:
  /// **'{operation}, {requests}, {failed}'**
  String requestTotalsSpoken(String operation, String requests, String failed);

  /// No description provided for @accessTitle.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get accessTitle;

  /// No description provided for @accessManage.
  ///
  /// In en, this message translates to:
  /// **'Manage access groups'**
  String get accessManage;

  /// Former page name, accepted only as a search term.
  ///
  /// In en, this message translates to:
  /// **'Access management'**
  String get accessLegacySearch;

  /// No description provided for @accessAdministrators.
  ///
  /// In en, this message translates to:
  /// **'Administrators'**
  String get accessAdministrators;

  /// No description provided for @accessCreate.
  ///
  /// In en, this message translates to:
  /// **'Create group'**
  String get accessCreate;

  /// No description provided for @accessNoSession.
  ///
  /// In en, this message translates to:
  /// **'Sign in to a secure server to check access.'**
  String get accessNoSession;

  /// No description provided for @accessGroupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get accessGroupName;

  /// No description provided for @accessArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive group'**
  String get accessArchive;

  /// No description provided for @accessMembers.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get accessMembers;

  /// No description provided for @accessManagers.
  ///
  /// In en, this message translates to:
  /// **'Managers'**
  String get accessManagers;

  /// No description provided for @accessRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get accessRemove;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Your access'**
  String get accessYour;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Your access in {name}'**
  String accessNamed(String name);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'your coalition'**
  String get accessCoalition;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'This Kaname has no organisation set up yet, so nobody can be a member.'**
  String get accessNoTree;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Kaname doesn\'t know the name of its organisation yet.'**
  String get accessTreeMissing;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Not a member of {name}.'**
  String accessOutside(String name);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'If you have a character there, add it and your access updates.'**
  String get accessAddKnown;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{first} and {last}'**
  String accessJoinNames(String first, String last);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'through {names}.'**
  String accessThrough(String names);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{names} in {company}'**
  String accessInCompany(String names, String company);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{names}, in {company}'**
  String accessSole(String names, String company);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{names}, both in {company}'**
  String accessBoth(String names, String company);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{names}, all in {company}'**
  String accessAll(String names, String company);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{count} more characters'**
  String accessOtherCharacters(String count);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'1 more character'**
  String get accessOtherCharacter;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'{names}, in {count} corporations'**
  String accessOtherCorporations(String names, String count);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Your groups'**
  String get accessYourGroups;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'and {count} more groups'**
  String accessOtherGroups(String count);

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'and 1 more group'**
  String get accessOtherGroup;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load your access.'**
  String get accessCannotLoad;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get accessYou;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Remove anyway'**
  String get accessRemoveUnmatched;

  /// Account access and group assignments.
  ///
  /// In en, this message translates to:
  /// **'Removing…'**
  String get accessRemoving;

  /// No description provided for @accessStaticData.
  ///
  /// In en, this message translates to:
  /// **'Manage static data'**
  String get accessStaticData;

  /// No description provided for @accessSharingPolicy.
  ///
  /// In en, this message translates to:
  /// **'Manage sharing policy'**
  String get accessSharingPolicy;

  /// Rail label of the Today area.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get areaToday;

  /// Rail label of the Pilot area.
  ///
  /// In en, this message translates to:
  /// **'Pilot'**
  String get areaPilot;

  /// Rail label of the Market area.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get areaMarket;

  /// Rail label of the Fittings area.
  ///
  /// In en, this message translates to:
  /// **'Fittings'**
  String get areaFittings;

  /// Rail label of the Fleet area.
  ///
  /// In en, this message translates to:
  /// **'Fleet'**
  String get areaFleet;

  /// Rail label of the Space area.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get areaSpace;

  /// Rail label of the Industry area.
  ///
  /// In en, this message translates to:
  /// **'Industry'**
  String get areaIndustry;

  /// Rail label of the Corp area.
  ///
  /// In en, this message translates to:
  /// **'Corp'**
  String get areaCorp;

  /// Rail label of the Admin area.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get areaAdmin;

  /// No description provided for @adminAccessChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking what you may open…'**
  String get adminAccessChecking;

  /// No description provided for @adminAccessCheckingDetail.
  ///
  /// In en, this message translates to:
  /// **'The page opens here as soon as Kaname knows.'**
  String get adminAccessCheckingDetail;

  /// No description provided for @adminAccessUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t check what you may open'**
  String get adminAccessUnavailable;

  /// No description provided for @adminAccessUnavailableDetail.
  ///
  /// In en, this message translates to:
  /// **'This page stays closed until it can.'**
  String get adminAccessUnavailableDetail;

  /// No description provided for @adminAccessNeedsHttps.
  ///
  /// In en, this message translates to:
  /// **'Admin needs a secure connection (https).'**
  String get adminAccessNeedsHttps;

  /// No description provided for @adminAccessRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get adminAccessRetry;

  /// No description provided for @adminPagesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Admin pages'**
  String get adminPagesOpen;

  /// No description provided for @adminPagesClose.
  ///
  /// In en, this message translates to:
  /// **'Close Admin pages'**
  String get adminPagesClose;

  /// No description provided for @adminAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'You can\'t open this page'**
  String get adminAccessDenied;

  /// No description provided for @adminAccessDeniedDetail.
  ///
  /// In en, this message translates to:
  /// **'It needs a right that your account doesn\'t have. If you need it, ask an admin of this Kaname.'**
  String get adminAccessDeniedDetail;

  /// No description provided for @adminAccessRevoked.
  ///
  /// In en, this message translates to:
  /// **'You can\'t open this page any more'**
  String get adminAccessRevoked;

  /// No description provided for @adminAccessRevokedDetail.
  ///
  /// In en, this message translates to:
  /// **'Your rights changed while it was open. If you still need it, ask an admin of this Kaname.'**
  String get adminAccessRevokedDetail;

  /// No description provided for @installHealthTitle.
  ///
  /// In en, this message translates to:
  /// **'Install health'**
  String get installHealthTitle;

  /// No description provided for @installHealthOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Install health'**
  String get installHealthOpen;

  /// No description provided for @installCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get installCheckNow;

  /// No description provided for @installNoAnswerYet.
  ///
  /// In en, this message translates to:
  /// **'No answer yet'**
  String get installNoAnswerYet;

  /// No description provided for @installNotKnown.
  ///
  /// In en, this message translates to:
  /// **'Not known'**
  String get installNotKnown;

  /// No description provided for @installTileMissing.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load this.'**
  String get installTileMissing;

  /// No description provided for @installNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'Kaname got no answer from the server.'**
  String get installNoAnswer;

  /// No description provided for @installNoAnswerDetail.
  ///
  /// In en, this message translates to:
  /// **'It may be down, or your connection may be.'**
  String get installNoAnswerDetail;

  /// No description provided for @installVersionChecked.
  ///
  /// In en, this message translates to:
  /// **'Server version {version} · Checked {time}'**
  String installVersionChecked(String version, String time);

  /// No description provided for @installLastTried.
  ///
  /// In en, this message translates to:
  /// **'Last tried {time}'**
  String installLastTried(String time);

  /// No description provided for @installTimeAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =0{just now} =1{1 minute ago} other{{minutes} minutes ago}}'**
  String installTimeAgo(int minutes);

  /// No description provided for @installTodayAt.
  ///
  /// In en, this message translates to:
  /// **'today at {time}'**
  String installTodayAt(String time);

  /// No description provided for @installCheckedAllFine.
  ///
  /// In en, this message translates to:
  /// **'Checked. Everything is fine.'**
  String get installCheckedAllFine;

  /// No description provided for @installCheckedProblems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Checked. 1 problem.} other{Checked. {count} problems.}}'**
  String installCheckedProblems(int count);

  /// No description provided for @installDatabase.
  ///
  /// In en, this message translates to:
  /// **'Database'**
  String get installDatabase;

  /// No description provided for @installCache.
  ///
  /// In en, this message translates to:
  /// **'Cache'**
  String get installCache;

  /// No description provided for @installDatabaseUp.
  ///
  /// In en, this message translates to:
  /// **'The server reaches Postgres.'**
  String get installDatabaseUp;

  /// No description provided for @installDatabaseDown.
  ///
  /// In en, this message translates to:
  /// **'The server can\'t reach Postgres. Signing in and most pages fail until it can.'**
  String get installDatabaseDown;

  /// No description provided for @installCacheUp.
  ///
  /// In en, this message translates to:
  /// **'The server reaches Redis.'**
  String get installCacheUp;

  /// No description provided for @installCacheDown.
  ///
  /// In en, this message translates to:
  /// **'The server can\'t reach Redis. Live updates and background work may stop until it can.'**
  String get installCacheDown;

  /// No description provided for @installStaticOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Static data'**
  String get installStaticOpen;

  /// No description provided for @installAskStaticAdmin.
  ///
  /// In en, this message translates to:
  /// **'Ask a static-data admin.'**
  String get installAskStaticAdmin;

  /// No description provided for @installNotImported.
  ///
  /// In en, this message translates to:
  /// **'Not imported'**
  String get installNotImported;

  /// No description provided for @installNotImportedDetail.
  ///
  /// In en, this message translates to:
  /// **'This server has no static data yet. Item names and the search stay empty until it has.'**
  String get installNotImportedDetail;

  /// No description provided for @installNewerWaiting.
  ///
  /// In en, this message translates to:
  /// **'Newer build waiting'**
  String get installNewerWaiting;

  /// No description provided for @installNewerWaitingDetail.
  ///
  /// In en, this message translates to:
  /// **'Build {active} is active. Build {waiting} is ready, and auto-update is off.'**
  String installNewerWaitingDetail(int active, int waiting);

  /// No description provided for @installLastUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Last update failed'**
  String get installLastUpdateFailed;

  /// No description provided for @installLastUpdateFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Build {active} is still active. The last update failed {time}.'**
  String installLastUpdateFailedDetail(int active, String time);

  /// No description provided for @installRestartNeeded.
  ///
  /// In en, this message translates to:
  /// **'Restart needed'**
  String get installRestartNeeded;

  /// No description provided for @installStaticStuck.
  ///
  /// In en, this message translates to:
  /// **'Work on static data is stuck. Restart the server.'**
  String get installStaticStuck;

  /// No description provided for @installBuildAutoOn.
  ///
  /// In en, this message translates to:
  /// **'Build {build} is active. Auto-update is on.'**
  String installBuildAutoOn(int build);

  /// No description provided for @installBuildAutoOff.
  ///
  /// In en, this message translates to:
  /// **'Build {build} is active. Auto-update is off.'**
  String installBuildAutoOff(int build);

  /// No description provided for @installSweepTitle.
  ///
  /// In en, this message translates to:
  /// **'Affiliation check'**
  String get installSweepTitle;

  /// No description provided for @installSweepDisabled.
  ///
  /// In en, this message translates to:
  /// **'Not set up'**
  String get installSweepDisabled;

  /// No description provided for @installSweepDisabledDetail.
  ///
  /// In en, this message translates to:
  /// **'This server isn\'t set up to look up corporations and alliances. Member states stay as they are, even when someone leaves.'**
  String get installSweepDisabledDetail;

  /// No description provided for @installSweepNeeds.
  ///
  /// In en, this message translates to:
  /// **'It needs Redis, background jobs and a service secret on the server.'**
  String get installSweepNeeds;

  /// No description provided for @installSweepNotRun.
  ///
  /// In en, this message translates to:
  /// **'Not run yet'**
  String get installSweepNotRun;

  /// No description provided for @installSweepNotRunDetail.
  ///
  /// In en, this message translates to:
  /// **'It hasn\'t run since the server started. It starts by itself and then repeats, as a rule once an hour.'**
  String get installSweepNotRunDetail;

  /// No description provided for @installSweepRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get installSweepRunning;

  /// No description provided for @installSweepRunningDetail.
  ///
  /// In en, this message translates to:
  /// **'Started {time}.'**
  String installSweepRunningDetail(String time);

  /// No description provided for @installSweepFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get installSweepFinished;

  /// No description provided for @installSweepFinishedDetail.
  ///
  /// In en, this message translates to:
  /// **'Ran {time}. It looks up the corporation and alliance of every character, as a rule once an hour.'**
  String installSweepFinishedDetail(String time);

  /// No description provided for @installSweepSkipped.
  ///
  /// In en, this message translates to:
  /// **'Some skipped'**
  String get installSweepSkipped;

  /// No description provided for @installSweepSkippedDetail.
  ///
  /// In en, this message translates to:
  /// **'Ran {time}, but skipped some characters. They keep the corporation and alliance that Kaname saw last. The next run tries them again.'**
  String installSweepSkippedDetail(String time);

  /// No description provided for @installSweepFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get installSweepFailed;

  /// No description provided for @installSweepFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'The run stopped {time}, before the end. Some characters may be up to date, and the others keep what Kaname saw last. The next run starts over.'**
  String installSweepFailedDetail(String time);

  /// No description provided for @installTreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Organisation tree'**
  String get installTreeTitle;

  /// No description provided for @installTreeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Which corporations belong to this Kaname.'**
  String get installTreeSubtitle;

  /// No description provided for @installRulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Member-state rules'**
  String get installRulesTitle;

  /// No description provided for @installRulesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What makes a character a member or a guest.'**
  String get installRulesSubtitle;

  /// No description provided for @installServerSetting.
  ///
  /// In en, this message translates to:
  /// **'Set on the server'**
  String get installServerSetting;

  /// No description provided for @installServerSettingDetail.
  ///
  /// In en, this message translates to:
  /// **'You can read this here but not change it. Whoever runs the server sets it with {setting} and restarts Kaname.'**
  String installServerSettingDetail(String setting);

  /// No description provided for @installTreeAlliance.
  ///
  /// In en, this message translates to:
  /// **'Your organisation is an alliance'**
  String get installTreeAlliance;

  /// No description provided for @installTreeAllianceDetail.
  ///
  /// In en, this message translates to:
  /// **'Every corporation in the alliance belongs to it.'**
  String get installTreeAllianceDetail;

  /// No description provided for @installTreeCorporation.
  ///
  /// In en, this message translates to:
  /// **'Your organisation is a corporation'**
  String get installTreeCorporation;

  /// No description provided for @installTreeCorporationDetail.
  ///
  /// In en, this message translates to:
  /// **'Only this corporation belongs to it.'**
  String get installTreeCorporationDetail;

  /// No description provided for @installTreeCoalition.
  ///
  /// In en, this message translates to:
  /// **'Your organisation is a coalition of {count} alliances'**
  String installTreeCoalition(int count);

  /// No description provided for @installTreeCoalitionDetail.
  ///
  /// In en, this message translates to:
  /// **'Every corporation in these alliances belongs to it.'**
  String get installTreeCoalitionDetail;

  /// No description provided for @installTreeMissing.
  ///
  /// In en, this message translates to:
  /// **'No organisation is set'**
  String get installTreeMissing;

  /// No description provided for @installTreeMissingDetail.
  ///
  /// In en, this message translates to:
  /// **'Nobody can be a member until whoever runs the server sets one. A guest rule still works without it.'**
  String get installTreeMissingDetail;

  /// No description provided for @installAlliance.
  ///
  /// In en, this message translates to:
  /// **'Alliance'**
  String get installAlliance;

  /// No description provided for @installCorporation.
  ///
  /// In en, this message translates to:
  /// **'Corporation'**
  String get installCorporation;

  /// No description provided for @installWithTicker.
  ///
  /// In en, this message translates to:
  /// **'{kind} · {ticker}'**
  String installWithTicker(String kind, String ticker);

  /// No description provided for @installUnknownAlliance.
  ///
  /// In en, this message translates to:
  /// **'An alliance without a known name'**
  String get installUnknownAlliance;

  /// No description provided for @installUnknownCorporation.
  ///
  /// In en, this message translates to:
  /// **'A corporation without a known name'**
  String get installUnknownCorporation;

  /// No description provided for @installNoName.
  ///
  /// In en, this message translates to:
  /// **'EVE Online gave no name for it. The setting works all the same.'**
  String get installNoName;

  /// No description provided for @installAlliancePending.
  ///
  /// In en, this message translates to:
  /// **'An alliance'**
  String get installAlliancePending;

  /// No description provided for @installCorporationPending.
  ///
  /// In en, this message translates to:
  /// **'A corporation'**
  String get installCorporationPending;

  /// No description provided for @installNamePendingDetail.
  ///
  /// In en, this message translates to:
  /// **'Its name is still loading.'**
  String get installNamePendingDetail;

  /// No description provided for @installNamesPending.
  ///
  /// In en, this message translates to:
  /// **'Some names are still loading.'**
  String get installNamesPending;

  /// No description provided for @installRefreshNames.
  ///
  /// In en, this message translates to:
  /// **'Refresh names'**
  String get installRefreshNames;

  /// No description provided for @installRefreshingNames.
  ///
  /// In en, this message translates to:
  /// **'Refreshing…'**
  String get installRefreshingNames;

  /// No description provided for @installNamesFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t refresh the names.'**
  String get installNamesFailed;

  /// No description provided for @installNamesLoaded.
  ///
  /// In en, this message translates to:
  /// **'All names loaded.'**
  String get installNamesLoaded;

  /// No description provided for @installShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get installShowMore;

  /// No description provided for @installMoreLoaded.
  ///
  /// In en, this message translates to:
  /// **'More loaded'**
  String get installMoreLoaded;

  /// No description provided for @installMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the rest of the list.'**
  String get installMoreFailed;

  /// No description provided for @installRestartedList.
  ///
  /// In en, this message translates to:
  /// **'The settings on the server changed, so the list starts again from the top.'**
  String get installRestartedList;

  /// No description provided for @installTreeFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the organisation tree.'**
  String get installTreeFailed;

  /// No description provided for @installRulesFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the member-state rules.'**
  String get installRulesFailed;

  /// No description provided for @installRulesOrder.
  ///
  /// In en, this message translates to:
  /// **'Kaname takes the first rule that fits a character, from the top down.'**
  String get installRulesOrder;

  /// No description provided for @installRuleCorporations.
  ///
  /// In en, this message translates to:
  /// **'Corporations'**
  String get installRuleCorporations;

  /// No description provided for @installRuleAlliances.
  ///
  /// In en, this message translates to:
  /// **'Alliances'**
  String get installRuleAlliances;

  /// No description provided for @installRuleRest.
  ///
  /// In en, this message translates to:
  /// **'The rest of your organisation'**
  String get installRuleRest;

  /// No description provided for @installRuleNumbered.
  ///
  /// In en, this message translates to:
  /// **'{number}. {group}'**
  String installRuleNumbered(int number, String group);

  /// No description provided for @installAnyoneElseIn.
  ///
  /// In en, this message translates to:
  /// **'Anyone else in {name}'**
  String installAnyoneElseIn(String name);

  /// No description provided for @installAnyoneElseCoalition.
  ///
  /// In en, this message translates to:
  /// **'Anyone else in your coalition'**
  String get installAnyoneElseCoalition;

  /// No description provided for @installAnyOfAlliances.
  ///
  /// In en, this message translates to:
  /// **'Any of its {count} alliances'**
  String installAnyOfAlliances(int count);

  /// No description provided for @installWholeOrganisation.
  ///
  /// In en, this message translates to:
  /// **'Your whole organisation'**
  String get installWholeOrganisation;

  /// No description provided for @installEveryoneElse.
  ///
  /// In en, this message translates to:
  /// **'Everyone else'**
  String get installEveryoneElse;

  /// No description provided for @installAnyOtherCharacter.
  ///
  /// In en, this message translates to:
  /// **'Any other character'**
  String get installAnyOtherCharacter;

  /// No description provided for @installNoRuleFits.
  ///
  /// In en, this message translates to:
  /// **'No rule fits'**
  String get installNoRuleFits;

  /// No description provided for @installRuleMember.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get installRuleMember;

  /// No description provided for @installRuleGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get installRuleGuest;

  /// No description provided for @installRuleNeither.
  ///
  /// In en, this message translates to:
  /// **'Neither'**
  String get installRuleNeither;

  /// No description provided for @installOnlyInTreeMember.
  ///
  /// In en, this message translates to:
  /// **'Only a character inside your organisation can be a member. For anyone outside it, a rule that says Member gives nothing.'**
  String get installOnlyInTreeMember;

  /// No description provided for @installNoRules.
  ///
  /// In en, this message translates to:
  /// **'No rules are set'**
  String get installNoRules;

  /// No description provided for @installNoRulesDetail.
  ///
  /// In en, this message translates to:
  /// **'Nobody is a member or a guest, not even in your organisation. Access then comes only from groups.'**
  String get installNoRulesDetail;

  /// No description provided for @installNoTreeNoMembers.
  ///
  /// In en, this message translates to:
  /// **'No organisation is set, so nobody can be a member.'**
  String get installNoTreeNoMembers;

  /// No description provided for @installGuestStillWorks.
  ///
  /// In en, this message translates to:
  /// **'Guest rules still work.'**
  String get installGuestStillWorks;

  /// No description provided for @installRuleNoEffect.
  ///
  /// In en, this message translates to:
  /// **'No effect'**
  String get installRuleNoEffect;

  /// No description provided for @installRuleSays.
  ///
  /// In en, this message translates to:
  /// **'The rule says {state}.'**
  String installRuleSays(String state);

  /// Name of the licences page under Settings, in breadcrumbs and search.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get pageLicences;

  /// Name of the game-data change report page under Settings.
  ///
  /// In en, this message translates to:
  /// **'Game data changes'**
  String get pageChangeReport;

  /// No description provided for @corpCheckingDetail.
  ///
  /// In en, this message translates to:
  /// **'One moment.'**
  String get corpCheckingDetail;

  /// No description provided for @corpUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t check your access'**
  String get corpUnavailable;

  /// No description provided for @corpUnavailableDetail.
  ///
  /// In en, this message translates to:
  /// **'This page opens when the server has confirmed that you may see it.'**
  String get corpUnavailableDetail;

  /// No description provided for @corpOldServer.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t manage groups from this app yet.'**
  String get corpOldServer;

  /// No description provided for @corpOldServerDetail.
  ///
  /// In en, this message translates to:
  /// **'It needs an update from whoever runs it. The groups and what they give stay as they are.'**
  String get corpOldServerDetail;

  /// No description provided for @corpGone.
  ///
  /// In en, this message translates to:
  /// **'This group isn\'t here'**
  String get corpGone;

  /// No description provided for @corpGoneDetail.
  ///
  /// In en, this message translates to:
  /// **'Someone archived it, or the address is wrong. An archived group gives nobody rights.'**
  String get corpGoneDetail;

  /// No description provided for @corpNotManaged.
  ///
  /// In en, this message translates to:
  /// **'You can\'t open this group'**
  String get corpNotManaged;

  /// No description provided for @corpNotManagedDetail.
  ///
  /// In en, this message translates to:
  /// **'It\'s gone, or you don\'t manage it.'**
  String get corpNotManagedDetail;

  /// No description provided for @corpReturn.
  ///
  /// In en, this message translates to:
  /// **'Go to Groups and access'**
  String get corpReturn;

  /// No description provided for @corpLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading groups'**
  String get corpLoading;

  /// No description provided for @corpLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the groups.'**
  String get corpLoadFailed;

  /// No description provided for @corpAdminIntro.
  ///
  /// In en, this message translates to:
  /// **'A group gives its members rights in Kaname, on top of what every member has.'**
  String get corpAdminIntro;

  /// No description provided for @corpDelegateIntro.
  ///
  /// In en, this message translates to:
  /// **'The groups you manage. You can add and remove their members.'**
  String get corpDelegateIntro;

  /// No description provided for @corpAll.
  ///
  /// In en, this message translates to:
  /// **'Every right on this Kaname'**
  String get corpAll;

  /// No description provided for @corpNoRights.
  ///
  /// In en, this message translates to:
  /// **'No rights yet'**
  String get corpNoRights;

  /// No description provided for @corpNoGroups.
  ///
  /// In en, this message translates to:
  /// **'No groups yet'**
  String get corpNoGroups;

  /// No description provided for @corpNoGroupsDetail.
  ///
  /// In en, this message translates to:
  /// **'Make one for each job you want to hand over, such as looking after static data.'**
  String get corpNoGroupsDetail;

  /// No description provided for @corpLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load more groups.'**
  String get corpLoadMoreFailed;

  /// No description provided for @corpMoreGroups.
  ///
  /// In en, this message translates to:
  /// **'{n} more groups shown.'**
  String corpMoreGroups(String n);

  /// No description provided for @corpMorePeople.
  ///
  /// In en, this message translates to:
  /// **'{n} more people shown.'**
  String corpMorePeople(String n);

  /// No description provided for @corpGroup.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get corpGroup;

  /// No description provided for @corpLoadingGroup.
  ///
  /// In en, this message translates to:
  /// **'Loading the group'**
  String get corpLoadingGroup;

  /// No description provided for @corpFailedGroup.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load this group.'**
  String get corpFailedGroup;

  /// No description provided for @corpBack.
  ///
  /// In en, this message translates to:
  /// **'Back to Groups and access'**
  String get corpBack;

  /// No description provided for @corpShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {n}'**
  String corpShowAll(String n);

  /// No description provided for @corpNeither.
  ///
  /// In en, this message translates to:
  /// **'Neither member nor guest'**
  String get corpNeither;

  /// No description provided for @corpAdminIntroDetail.
  ///
  /// In en, this message translates to:
  /// **'Administrators have every right on this Kaname.'**
  String get corpAdminIntroDetail;

  /// No description provided for @corpYouManage.
  ///
  /// In en, this message translates to:
  /// **'You manage this group'**
  String get corpYouManage;

  /// No description provided for @corpAdminDecides.
  ///
  /// In en, this message translates to:
  /// **'An admin decides what this group may do.'**
  String get corpAdminDecides;

  /// No description provided for @corpNoMembers.
  ///
  /// In en, this message translates to:
  /// **'No members'**
  String get corpNoMembers;

  /// No description provided for @corpOneMember.
  ///
  /// In en, this message translates to:
  /// **'1 member'**
  String get corpOneMember;

  /// No description provided for @corpMembers.
  ///
  /// In en, this message translates to:
  /// **'{n} members'**
  String corpMembers(String n);

  /// No description provided for @corpNoManagers.
  ///
  /// In en, this message translates to:
  /// **'No managers'**
  String get corpNoManagers;

  /// No description provided for @corpOneManager.
  ///
  /// In en, this message translates to:
  /// **'1 manager'**
  String get corpOneManager;

  /// No description provided for @corpManagers.
  ///
  /// In en, this message translates to:
  /// **'{n} managers'**
  String corpManagers(String n);

  /// No description provided for @corpEmptyMembers.
  ///
  /// In en, this message translates to:
  /// **'Nobody is in this group yet.'**
  String get corpEmptyMembers;

  /// No description provided for @corpEmptyRights.
  ///
  /// In en, this message translates to:
  /// **'This group gives nothing yet. Tick what its members may do.'**
  String get corpEmptyRights;

  /// No description provided for @corpEmptyManagers.
  ///
  /// In en, this message translates to:
  /// **'No managers. Only access admins can change the members.'**
  String get corpEmptyManagers;

  /// No description provided for @corpPeopleFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load more people.'**
  String get corpPeopleFailed;

  /// No description provided for @corpUnknown.
  ///
  /// In en, this message translates to:
  /// **'No character name'**
  String get corpUnknown;

  /// No description provided for @corpUnknownDetail.
  ///
  /// In en, this message translates to:
  /// **'Kaname knows no character of this account'**
  String get corpUnknownDetail;

  /// No description provided for @corpUnknownSpoken.
  ///
  /// In en, this message translates to:
  /// **'Account without a character name'**
  String get corpUnknownSpoken;

  /// No description provided for @corpHidden.
  ///
  /// In en, this message translates to:
  /// **'No name to show'**
  String get corpHidden;

  /// No description provided for @corpHiddenDetail.
  ///
  /// In en, this message translates to:
  /// **'An admin may be able to see who this is.'**
  String get corpHiddenDetail;

  /// No description provided for @corpHiddenSpoken.
  ///
  /// In en, this message translates to:
  /// **'Member without a name to show'**
  String get corpHiddenSpoken;

  /// No description provided for @corpDuplicate.
  ///
  /// In en, this message translates to:
  /// **'{i} of {n} with this name'**
  String corpDuplicate(String i, String n);

  /// No description provided for @corpPosition.
  ///
  /// In en, this message translates to:
  /// **'{i} of {n}'**
  String corpPosition(String i, String n);

  /// No description provided for @corpRights.
  ///
  /// In en, this message translates to:
  /// **'What this group may do'**
  String get corpRights;

  /// No description provided for @corpAdminRights.
  ///
  /// In en, this message translates to:
  /// **'What administrators may do'**
  String get corpAdminRights;

  /// No description provided for @corpSharingDetail.
  ///
  /// In en, this message translates to:
  /// **'choose what members are asked to share, and who may see it'**
  String get corpSharingDetail;

  /// No description provided for @corpSharingSpoken.
  ///
  /// In en, this message translates to:
  /// **'Manage sharing policy, choose what members are asked to share, and who may see it'**
  String get corpSharingSpoken;

  /// No description provided for @corpStaticDetail.
  ///
  /// In en, this message translates to:
  /// **'update it, roll it back and set updates to run by themselves'**
  String get corpStaticDetail;

  /// No description provided for @corpOnTop.
  ///
  /// In en, this message translates to:
  /// **'Members get this on top of what every member has.'**
  String get corpOnTop;

  /// No description provided for @corpManagerHelp.
  ///
  /// In en, this message translates to:
  /// **'Managers can add and remove members. They see nothing else of this group, and managing it doesn\'t make them members.'**
  String get corpManagerHelp;

  /// No description provided for @corpNoSignIn.
  ///
  /// In en, this message translates to:
  /// **'Can\'t sign in to Kaname now'**
  String get corpNoSignIn;

  /// No description provided for @corpLoadingMembers.
  ///
  /// In en, this message translates to:
  /// **'Loading members'**
  String get corpLoadingMembers;

  /// No description provided for @corpFailedMembers.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the members.'**
  String get corpFailedMembers;

  /// No description provided for @corpLoadingManagers.
  ///
  /// In en, this message translates to:
  /// **'Loading managers'**
  String get corpLoadingManagers;

  /// No description provided for @corpFailedManagers.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the managers.'**
  String get corpFailedManagers;

  /// No description provided for @corpLoadingAdministrators.
  ///
  /// In en, this message translates to:
  /// **'Loading administrators'**
  String get corpLoadingAdministrators;

  /// No description provided for @corpFailedAdministrators.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the administrators.'**
  String get corpFailedAdministrators;

  /// No description provided for @corpNew.
  ///
  /// In en, this message translates to:
  /// **'New group'**
  String get corpNew;

  /// No description provided for @corpRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get corpRename;

  /// No description provided for @corpRenameWhat.
  ///
  /// In en, this message translates to:
  /// **'Rename {name}'**
  String corpRenameWhat(String name);

  /// No description provided for @corpSaveName.
  ///
  /// In en, this message translates to:
  /// **'Save name'**
  String get corpSaveName;

  /// No description provided for @corpRenamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed to {name}.'**
  String corpRenamed(String name);

  /// No description provided for @corpBlank.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get corpBlank;

  /// No description provided for @corpLong.
  ///
  /// In en, this message translates to:
  /// **'Use at most 80 characters.'**
  String get corpLong;

  /// No description provided for @corpTaken.
  ///
  /// In en, this message translates to:
  /// **'Another group has this name.'**
  String get corpTaken;

  /// No description provided for @corpCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating…'**
  String get corpCreating;

  /// No description provided for @corpCreatingSpoken.
  ///
  /// In en, this message translates to:
  /// **'Creating the group.'**
  String get corpCreatingSpoken;

  /// No description provided for @corpNotCreated.
  ///
  /// In en, this message translates to:
  /// **'The group wasn\'t created.'**
  String get corpNotCreated;

  /// No description provided for @corpNotRenamed.
  ///
  /// In en, this message translates to:
  /// **'The name wasn\'t changed.'**
  String get corpNotRenamed;

  /// No description provided for @corpCouldNot.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t do it right now.'**
  String get corpCouldNot;

  /// No description provided for @corpCreateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether {name} was created.'**
  String corpCreateUnknown(String name);

  /// No description provided for @corpNameUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether the new name was saved.'**
  String get corpNameUnknown;

  /// No description provided for @corpArchiveWhat.
  ///
  /// In en, this message translates to:
  /// **'Archive {name}?'**
  String corpArchiveWhat(String name);

  /// No description provided for @corpLoseRight.
  ///
  /// In en, this message translates to:
  /// **'The group lets its {n} members {what}. That ends, but something else, such as another group, may still give them the same.'**
  String corpLoseRight(String n, String what);

  /// No description provided for @corpLoseOne.
  ///
  /// In en, this message translates to:
  /// **'The group lets its 1 member {what}. That ends, but something else, such as another group, may still give them the same.'**
  String corpLoseOne(String what);

  /// No description provided for @corpLoseManagers.
  ///
  /// In en, this message translates to:
  /// **'Its {n} managers lose the group.'**
  String corpLoseManagers(String n);

  /// No description provided for @corpLoseManager.
  ///
  /// In en, this message translates to:
  /// **'Its 1 manager loses the group.'**
  String get corpLoseManager;

  /// No description provided for @corpPermanent.
  ///
  /// In en, this message translates to:
  /// **'The lists of members and managers are deleted. You can\'t undo this, and the group can\'t be opened again.'**
  String get corpPermanent;

  /// No description provided for @corpArchiving.
  ///
  /// In en, this message translates to:
  /// **'Archiving…'**
  String get corpArchiving;

  /// No description provided for @corpArchivingSpoken.
  ///
  /// In en, this message translates to:
  /// **'Archiving the group.'**
  String get corpArchivingSpoken;

  /// No description provided for @corpNotArchived.
  ///
  /// In en, this message translates to:
  /// **'{name} wasn\'t archived.'**
  String corpNotArchived(String name);

  /// No description provided for @corpArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t do it right now. The group and its members are as before.'**
  String get corpArchiveFailed;

  /// No description provided for @corpArchiveUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether {name} was archived.'**
  String corpArchiveUnknown(String name);

  /// No description provided for @corpNoRightsMaybe.
  ///
  /// In en, this message translates to:
  /// **'It may already give nobody rights.'**
  String get corpNoRightsMaybe;

  /// No description provided for @corpArchived.
  ///
  /// In en, this message translates to:
  /// **'{name} was archived.'**
  String corpArchived(String name);

  /// No description provided for @corpRefused.
  ///
  /// In en, this message translates to:
  /// **'The server refused this change.'**
  String get corpRefused;

  /// No description provided for @corpCurrent.
  ///
  /// In en, this message translates to:
  /// **'The boxes show what {name} may do now.'**
  String corpCurrent(String name);

  /// No description provided for @corpFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t save this.'**
  String get corpFailed;

  /// No description provided for @corpEffective.
  ///
  /// In en, this message translates to:
  /// **'The box shows what is in force.'**
  String get corpEffective;

  /// No description provided for @corpSaveUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether this was saved.'**
  String get corpSaveUnknown;

  /// No description provided for @corpGrantUnknown.
  ///
  /// In en, this message translates to:
  /// **'{name} may or may not be able to {what} now.'**
  String corpGrantUnknown(String name, String what);

  /// No description provided for @corpNotKnown.
  ///
  /// In en, this message translates to:
  /// **'{right}, not known'**
  String corpNotKnown(String right);

  /// No description provided for @corpCheckedSaved.
  ///
  /// In en, this message translates to:
  /// **'Checked. The change was saved.'**
  String get corpCheckedSaved;

  /// No description provided for @corpNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Checked. The change wasn\'t saved.'**
  String get corpNotSaved;

  /// No description provided for @corpCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get corpCheck;

  /// No description provided for @corpClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get corpClose;

  /// No description provided for @corpCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get corpCancel;

  /// No description provided for @corpSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get corpSaved;

  /// No description provided for @corpSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get corpSaving;

  /// No description provided for @corpAddMember.
  ///
  /// In en, this message translates to:
  /// **'Add a member'**
  String get corpAddMember;

  /// No description provided for @corpAddManager.
  ///
  /// In en, this message translates to:
  /// **'Add a manager'**
  String get corpAddManager;

  /// No description provided for @corpAddAdministrator.
  ///
  /// In en, this message translates to:
  /// **'Add an administrator'**
  String get corpAddAdministrator;

  /// No description provided for @corpFind.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get corpFind;

  /// No description provided for @corpFindAgain.
  ///
  /// In en, this message translates to:
  /// **'Find again'**
  String get corpFindAgain;

  /// No description provided for @corpSearchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get corpSearchAgain;

  /// No description provided for @corpAdminHint.
  ///
  /// In en, this message translates to:
  /// **'Add people by any of their characters\' names. Kaname adds their whole account, and they keep access whichever character they sign in with.'**
  String get corpAdminHint;

  /// No description provided for @corpManagerHint.
  ///
  /// In en, this message translates to:
  /// **'Type a character\'s full name. Capitals don\'t matter. Kaname adds the person\'s whole account, and they keep access whichever character they sign in with.'**
  String get corpManagerHint;

  /// No description provided for @corpShort.
  ///
  /// In en, this message translates to:
  /// **'Type at least three letters.'**
  String get corpShort;

  /// No description provided for @corpFullName.
  ///
  /// In en, this message translates to:
  /// **'Type the character\'s full name.'**
  String get corpFullName;

  /// No description provided for @corpSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get corpSearching;

  /// No description provided for @corpFinding.
  ///
  /// In en, this message translates to:
  /// **'Finding…'**
  String get corpFinding;

  /// No description provided for @corpSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t search.'**
  String get corpSearchFailed;

  /// No description provided for @corpLimit.
  ///
  /// In en, this message translates to:
  /// **'Too many searches in a short time.'**
  String get corpLimit;

  /// No description provided for @corpWait.
  ///
  /// In en, this message translates to:
  /// **'Wait a minute, then try again.'**
  String get corpWait;

  /// No description provided for @corpMain.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get corpMain;

  /// No description provided for @corpAlt.
  ///
  /// In en, this message translates to:
  /// **'Alt of {name}'**
  String corpAlt(String name);

  /// No description provided for @corpFound.
  ///
  /// In en, this message translates to:
  /// **'{n} people found.'**
  String corpFound(String n);

  /// No description provided for @corpOneFound.
  ///
  /// In en, this message translates to:
  /// **'1 person found.'**
  String get corpOneFound;

  /// No description provided for @corpExact.
  ///
  /// In en, this message translates to:
  /// **'{name} found.'**
  String corpExact(String name);

  /// No description provided for @corpMoreShown.
  ///
  /// In en, this message translates to:
  /// **'{n} shown, more people match. Type more letters.'**
  String corpMoreShown(String n);

  /// No description provided for @corpSameSpoken.
  ///
  /// In en, this message translates to:
  /// **'Some have the same name.'**
  String get corpSameSpoken;

  /// No description provided for @corpSame.
  ///
  /// In en, this message translates to:
  /// **'More than one character here is called {name}. Not sure who is who? Search for another character of the same person.'**
  String corpSame(String name);

  /// No description provided for @corpNarrow.
  ///
  /// In en, this message translates to:
  /// **'More people match. Type more letters to narrow it down.'**
  String get corpNarrow;

  /// No description provided for @corpNoResult.
  ///
  /// In en, this message translates to:
  /// **'Nobody on this Kaname matches \"{query}\".'**
  String corpNoResult(String query);

  /// No description provided for @corpNoExact.
  ///
  /// In en, this message translates to:
  /// **'Nobody on this Kaname is called \"{query}\".'**
  String corpNoExact(String query);

  /// No description provided for @corpNoResultDetail.
  ///
  /// In en, this message translates to:
  /// **'Type a name from the start of a word. The person has to sign in to this Kaname once before you can find them.'**
  String get corpNoResultDetail;

  /// No description provided for @corpNoExactDetail.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling and type the whole name. The person has to sign in to this Kaname once before you can find them.'**
  String get corpNoExactDetail;

  /// No description provided for @corpAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t tell which \"{query}\" you mean.'**
  String corpAmbiguous(String query);

  /// No description provided for @corpAmbiguousDetail.
  ///
  /// In en, this message translates to:
  /// **'More than one character here has this name, so nobody was added. Type the name of another of their characters, or ask an admin to add them.'**
  String get corpAmbiguousDetail;

  /// No description provided for @corpAssigned.
  ///
  /// In en, this message translates to:
  /// **'In this group'**
  String get corpAssigned;

  /// No description provided for @corpManages.
  ///
  /// In en, this message translates to:
  /// **'Manages this group'**
  String get corpManages;

  /// No description provided for @corpIsAdmin.
  ///
  /// In en, this message translates to:
  /// **'An administrator'**
  String get corpIsAdmin;

  /// No description provided for @corpAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get corpAdd;

  /// No description provided for @corpAddWho.
  ///
  /// In en, this message translates to:
  /// **'Add {name}'**
  String corpAddWho(String name);

  /// No description provided for @corpAdding.
  ///
  /// In en, this message translates to:
  /// **'Adding…'**
  String get corpAdding;

  /// No description provided for @corpAddingWho.
  ///
  /// In en, this message translates to:
  /// **'Adding {name}.'**
  String corpAddingWho(String name);

  /// No description provided for @corpUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get corpUndo;

  /// No description provided for @corpAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} was added to {group}.'**
  String corpAdded(String name, String group);

  /// No description provided for @corpNowManages.
  ///
  /// In en, this message translates to:
  /// **'{name} now manages {group}.'**
  String corpNowManages(String name, String group);

  /// No description provided for @corpNowAdmin.
  ///
  /// In en, this message translates to:
  /// **'{name} is now an administrator.'**
  String corpNowAdmin(String name);

  /// No description provided for @corpMoved.
  ///
  /// In en, this message translates to:
  /// **'Nobody was added.'**
  String get corpMoved;

  /// No description provided for @corpMovedDetail.
  ///
  /// In en, this message translates to:
  /// **'{name} changed on this Kaname after you searched. Search again and check who it is now.'**
  String corpMovedDetail(String name);

  /// No description provided for @corpNotAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} wasn\'t added.'**
  String corpNotAdded(String name);

  /// No description provided for @corpAddUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether {name} was added.'**
  String corpAddUnknown(String name);

  /// No description provided for @corpAbsent.
  ///
  /// In en, this message translates to:
  /// **'Checked. {name} isn\'t in {group}.'**
  String corpAbsent(String name, String group);

  /// No description provided for @corpRemoved.
  ///
  /// In en, this message translates to:
  /// **'{name} was removed from {group}.'**
  String corpRemoved(String name, String group);

  /// No description provided for @corpNoLonger.
  ///
  /// In en, this message translates to:
  /// **'{name} no longer manages {group}.'**
  String corpNoLonger(String name, String group);

  /// No description provided for @corpRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'{name} wasn\'t removed.'**
  String corpRemoveFailed(String name);

  /// No description provided for @corpStill.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t do it right now. They still have what {group} gives.'**
  String corpStill(String group);

  /// No description provided for @corpRemoveUnknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether {name} was removed.'**
  String corpRemoveUnknown(String name);

  /// No description provided for @corpMayStill.
  ///
  /// In en, this message translates to:
  /// **'They may still have what {group} gives.'**
  String corpMayStill(String group);

  /// No description provided for @corpPresent.
  ///
  /// In en, this message translates to:
  /// **'Checked. {name} is still in {group}.'**
  String corpPresent(String name, String group);

  /// No description provided for @corpAltSpoken.
  ///
  /// In en, this message translates to:
  /// **'alt of {name}'**
  String corpAltSpoken(String name);

  /// No description provided for @corpKeepSecond.
  ///
  /// In en, this message translates to:
  /// **'Keep a second administrator on a separate account. The last active one can\'t be removed.'**
  String get corpKeepSecond;

  /// No description provided for @corpAdminAction.
  ///
  /// In en, this message translates to:
  /// **'Manage groups and access'**
  String get corpAdminAction;

  /// No description provided for @corpAdminGroups.
  ///
  /// In en, this message translates to:
  /// **'every group, and who is an administrator'**
  String get corpAdminGroups;

  /// No description provided for @corpHealth.
  ///
  /// In en, this message translates to:
  /// **'See the health of this install'**
  String get corpHealth;

  /// No description provided for @corpHealthDetail.
  ///
  /// In en, this message translates to:
  /// **'with the organisation tree and the member-state rules'**
  String get corpHealthDetail;

  /// No description provided for @corpTotals.
  ///
  /// In en, this message translates to:
  /// **'See EVE request totals'**
  String get corpTotals;

  /// No description provided for @corpTotalsDetail.
  ///
  /// In en, this message translates to:
  /// **'for the whole server, without names'**
  String get corpTotalsDetail;

  /// No description provided for @corpAdminFixed.
  ///
  /// In en, this message translates to:
  /// **'These rights belong to administrators and can\'t be changed here.'**
  String get corpAdminFixed;

  /// No description provided for @corpOnlyOne.
  ///
  /// In en, this message translates to:
  /// **'Only one administrator can sign in.'**
  String get corpOnlyOne;

  /// No description provided for @corpOnlyOneDetail.
  ///
  /// In en, this message translates to:
  /// **'If they lose access, nobody can manage this Kaname. Add a second one on a separate account.'**
  String get corpOnlyOneDetail;

  /// No description provided for @corpAppoint.
  ///
  /// In en, this message translates to:
  /// **'Make {name} an administrator?'**
  String corpAppoint(String name);

  /// No description provided for @corpWhole.
  ///
  /// In en, this message translates to:
  /// **'Their whole account gets every right on this Kaname. They can manage all groups and remove other administrators, you too.'**
  String get corpWhole;

  /// No description provided for @corpMakeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Make administrator'**
  String get corpMakeAdmin;

  /// No description provided for @corpChose.
  ///
  /// In en, this message translates to:
  /// **'More than one character here has this name. You chose:'**
  String get corpChose;

  /// No description provided for @corpChoseRow.
  ///
  /// In en, this message translates to:
  /// **'More than one row in this list has this name. You chose:'**
  String get corpChoseRow;

  /// No description provided for @corpIneligible.
  ///
  /// In en, this message translates to:
  /// **'None of their characters can sign in to Kaname now, and an administrator must be able to.'**
  String get corpIneligible;

  /// No description provided for @corpConfirmRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from {group}?'**
  String corpConfirmRemove(String name, String group);

  /// No description provided for @corpConfirmManager.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} as a manager of {group}?'**
  String corpConfirmManager(String name, String group);

  /// No description provided for @corpMayManage.
  ///
  /// In en, this message translates to:
  /// **'{group} lets its members {what}.'**
  String corpMayManage(String group, String what);

  /// No description provided for @corpWholeLeaves.
  ///
  /// In en, this message translates to:
  /// **'The whole account leaves the group. Something else, such as another group, may still give them the same.'**
  String get corpWholeLeaves;

  /// No description provided for @corpYouLeave.
  ///
  /// In en, this message translates to:
  /// **'Your whole account leaves the group. Something else, such as another group, may still give you the same.'**
  String get corpYouLeave;

  /// No description provided for @corpNoGrant.
  ///
  /// In en, this message translates to:
  /// **'The group gives no rights yet. The whole account leaves it.'**
  String get corpNoGrant;

  /// No description provided for @corpNoGrantYou.
  ///
  /// In en, this message translates to:
  /// **'The group gives no rights yet. Your whole account leaves it.'**
  String get corpNoGrantYou;

  /// No description provided for @corpOnlyAccess.
  ///
  /// In en, this message translates to:
  /// **'They are neither a member nor a guest. If this group is their only way into Kaname, they can\'t open it any more.'**
  String get corpOnlyAccess;

  /// No description provided for @corpDelegateWarning.
  ///
  /// In en, this message translates to:
  /// **'The whole account leaves the group and gets nothing through it any more. Something else, such as another group, may still give them the same.'**
  String get corpDelegateWarning;

  /// No description provided for @corpDelegateSelf.
  ///
  /// In en, this message translates to:
  /// **'Your whole account leaves the group and gets nothing through it any more. Something else, such as another group, may still give you the same.'**
  String get corpDelegateSelf;

  /// No description provided for @corpIfOnly.
  ///
  /// In en, this message translates to:
  /// **'If this group is their only way into Kaname, they can\'t open it any more.'**
  String get corpIfOnly;

  /// No description provided for @corpYouOnly.
  ///
  /// In en, this message translates to:
  /// **'If this group is your only way into Kaname, you can\'t open it any more.'**
  String get corpYouOnly;

  /// No description provided for @corpLoseDelegation.
  ///
  /// In en, this message translates to:
  /// **'They can no longer add or remove its members, unless they are also an administrator. If they are also a member, they stay one.'**
  String get corpLoseDelegation;

  /// No description provided for @corpLoseYourDelegation.
  ///
  /// In en, this message translates to:
  /// **'You can no longer add or remove its members, unless you are also an administrator. If you are also a member, you stay one.'**
  String get corpLoseYourDelegation;

  /// No description provided for @corpIfDelegation.
  ///
  /// In en, this message translates to:
  /// **'If managing this group is their only way into Kaname, they can\'t open it any more.'**
  String get corpIfDelegation;

  /// No description provided for @corpIfYourDelegation.
  ///
  /// In en, this message translates to:
  /// **'If managing this group is your only way into Kaname, you can\'t open it any more.'**
  String get corpIfYourDelegation;

  /// No description provided for @corpRemoveManager.
  ///
  /// In en, this message translates to:
  /// **'Remove as manager'**
  String get corpRemoveManager;

  /// No description provided for @corpAdminCan.
  ///
  /// In en, this message translates to:
  /// **'Administrators can:'**
  String get corpAdminCan;

  /// No description provided for @corpManageAccess.
  ///
  /// In en, this message translates to:
  /// **'manage groups and access'**
  String get corpManageAccess;

  /// No description provided for @corpManageStatic.
  ///
  /// In en, this message translates to:
  /// **'manage static data'**
  String get corpManageStatic;

  /// No description provided for @corpManageSharing.
  ///
  /// In en, this message translates to:
  /// **'manage the sharing policy'**
  String get corpManageSharing;

  /// No description provided for @corpOpenAdmin.
  ///
  /// In en, this message translates to:
  /// **'open the Admin pages'**
  String get corpOpenAdmin;

  /// No description provided for @corpAdminLeaves.
  ///
  /// In en, this message translates to:
  /// **'The whole account leaves the group. Something else, such as another group, may still give them some of this.'**
  String get corpAdminLeaves;

  /// No description provided for @corpYourself.
  ///
  /// In en, this message translates to:
  /// **'yourself'**
  String get corpYourself;

  /// No description provided for @corpSelfWarning.
  ///
  /// In en, this message translates to:
  /// **'Administrators have every right on this Kaname. You leave the group at once, but something else, such as another group, may still give you some of its rights. This page closes, and you can\'t add yourself back.'**
  String get corpSelfWarning;

  /// No description provided for @corpRemoveSelf.
  ///
  /// In en, this message translates to:
  /// **'Remove myself'**
  String get corpRemoveSelf;

  /// No description provided for @corpRemoving.
  ///
  /// In en, this message translates to:
  /// **'Removing {name}.'**
  String corpRemoving(String name);

  /// No description provided for @corpNotResolved.
  ///
  /// In en, this message translates to:
  /// **'Kaname doesn\'t know yet whether this person was removed.'**
  String get corpNotResolved;

  /// No description provided for @corpNoAccount.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t show whose account this is.'**
  String get corpNoAccount;

  /// No description provided for @corpNoCharacter.
  ///
  /// In en, this message translates to:
  /// **'It knows no character of it.'**
  String get corpNoCharacter;

  /// No description provided for @corpGivesNothing.
  ///
  /// In en, this message translates to:
  /// **'The group gives no rights yet.'**
  String get corpGivesNothing;

  /// No description provided for @corpOtherGroup.
  ///
  /// In en, this message translates to:
  /// **'Something else, such as another group, may still give this account the same.'**
  String get corpOtherGroup;

  /// No description provided for @corpCannotReAdd.
  ///
  /// In en, this message translates to:
  /// **'You can\'t find it by name, so you can\'t add it back.'**
  String get corpCannotReAdd;

  /// No description provided for @corpUnknownToYou.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t show you who this is.'**
  String get corpUnknownToYou;

  /// No description provided for @corpMayKnow.
  ///
  /// In en, this message translates to:
  /// **'An admin may be able to see it. Ask one first if you aren\'t sure.'**
  String get corpMayKnow;

  /// No description provided for @corpFullToAdd.
  ///
  /// In en, this message translates to:
  /// **'To add them back, you need the full name of one of their characters.'**
  String get corpFullToAdd;

  /// No description provided for @corpThisMember.
  ///
  /// In en, this message translates to:
  /// **'this member'**
  String get corpThisMember;

  /// No description provided for @corpThisMemberUpper.
  ///
  /// In en, this message translates to:
  /// **'This member'**
  String get corpThisMemberUpper;

  /// No description provided for @corpThisAccount.
  ///
  /// In en, this message translates to:
  /// **'this account'**
  String get corpThisAccount;

  /// No description provided for @corpThisAccountUpper.
  ///
  /// In en, this message translates to:
  /// **'This account'**
  String get corpThisAccountUpper;

  /// No description provided for @corpRemoveHidden.
  ///
  /// In en, this message translates to:
  /// **'Remove the member without a name to show'**
  String get corpRemoveHidden;

  /// No description provided for @corpRemoveUnknownAccount.
  ///
  /// In en, this message translates to:
  /// **'Remove the account without a character name'**
  String get corpRemoveUnknownAccount;

  /// No description provided for @corpRemoveLabel.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String corpRemoveLabel(String name);

  /// No description provided for @corpLast.
  ///
  /// In en, this message translates to:
  /// **'{name} is the last active administrator.'**
  String corpLast(String name);

  /// No description provided for @corpNeedAdmin.
  ///
  /// In en, this message translates to:
  /// **'Without one, nobody could manage this Kaname.'**
  String get corpNeedAdmin;

  /// No description provided for @corpOthers.
  ///
  /// In en, this message translates to:
  /// **'The others on the list can\'t sign in.'**
  String get corpOthers;

  /// No description provided for @corpAppointFirst.
  ///
  /// In en, this message translates to:
  /// **'Add another administrator first.'**
  String get corpAppointFirst;

  /// Name of the group management page under Corp.
  ///
  /// In en, this message translates to:
  /// **'Groups and access'**
  String get pageAccessManagement;

  /// No description provided for @corpPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get corpPeople;

  /// No description provided for @corpRules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get corpRules;

  /// Name of the sharing policy page under Corp.
  ///
  /// In en, this message translates to:
  /// **'Sharing policy'**
  String get pageSharingPolicy;

  /// No description provided for @sharingIntro.
  ///
  /// In en, this message translates to:
  /// **'What this Kaname asks members to share, and who may see it.'**
  String get sharingIntro;

  /// No description provided for @sharingEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit policy'**
  String get sharingEdit;

  /// No description provided for @sharingMake.
  ///
  /// In en, this message translates to:
  /// **'Make a policy'**
  String get sharingMake;

  /// No description provided for @sharingNone.
  ///
  /// In en, this message translates to:
  /// **'No sharing policy yet'**
  String get sharingNone;

  /// No description provided for @sharingNoneDetail.
  ///
  /// In en, this message translates to:
  /// **'Kaname asks for no EVE permissions, and nobody sees another member\'s data. Make a policy to choose what members are asked to share.'**
  String get sharingNoneDetail;

  /// No description provided for @sharingNotice.
  ///
  /// In en, this message translates to:
  /// **'Nobody sees another member\'s data yet'**
  String get sharingNotice;

  /// No description provided for @sharingNoticeDetail.
  ///
  /// In en, this message translates to:
  /// **'Members have to agree first, and this Kaname can\'t ask them yet. Until then, the policy only decides which EVE permissions Kaname asks for.'**
  String get sharingNoticeDetail;

  /// No description provided for @sharingVersionSaved.
  ///
  /// In en, this message translates to:
  /// **'Version {version}, saved {when}'**
  String sharingVersionSaved(String version, String when);

  /// No description provided for @sharingVersionImported.
  ///
  /// In en, this message translates to:
  /// **'Version {version}, taken over from this server\'s settings on {when}'**
  String sharingVersionImported(String version, String when);

  /// No description provided for @sharingShowHistory.
  ///
  /// In en, this message translates to:
  /// **'Earlier versions'**
  String get sharingShowHistory;

  /// No description provided for @sharingHideHistory.
  ///
  /// In en, this message translates to:
  /// **'Hide earlier versions'**
  String get sharingHideHistory;

  /// No description provided for @sharingTable.
  ///
  /// In en, this message translates to:
  /// **'The policy'**
  String get sharingTable;

  /// No description provided for @sharingColumnKind.
  ///
  /// In en, this message translates to:
  /// **'Kind of data'**
  String get sharingColumnKind;

  /// No description provided for @sharingColumnLevel.
  ///
  /// In en, this message translates to:
  /// **'Asked for'**
  String get sharingColumnLevel;

  /// No description provided for @sharingColumnAudience.
  ///
  /// In en, this message translates to:
  /// **'Who may see it'**
  String get sharingColumnAudience;

  /// No description provided for @sharingColumnKept.
  ///
  /// In en, this message translates to:
  /// **'Kept for'**
  String get sharingColumnKept;

  /// No description provided for @sharingCharacters.
  ///
  /// In en, this message translates to:
  /// **'Characters and alts'**
  String get sharingCharacters;

  /// No description provided for @sharingCharactersDetail.
  ///
  /// In en, this message translates to:
  /// **'Which characters belong to one person'**
  String get sharingCharactersDetail;

  /// No description provided for @sharingCorporation.
  ///
  /// In en, this message translates to:
  /// **'Corporation and alliance'**
  String get sharingCorporation;

  /// No description provided for @sharingCorporationDetail.
  ///
  /// In en, this message translates to:
  /// **'Of each character'**
  String get sharingCorporationDetail;

  /// No description provided for @sharingState.
  ///
  /// In en, this message translates to:
  /// **'Member state and groups'**
  String get sharingState;

  /// No description provided for @sharingStateDetail.
  ///
  /// In en, this message translates to:
  /// **'Member or guest, and the groups they are in'**
  String get sharingStateDetail;

  /// No description provided for @sharingHistory.
  ///
  /// In en, this message translates to:
  /// **'EVE request history'**
  String get sharingHistory;

  /// No description provided for @sharingHistoryDetail.
  ///
  /// In en, this message translates to:
  /// **'What Kaname asked EVE for them, and when'**
  String get sharingHistoryDetail;

  /// No description provided for @sharingSkills.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get sharingSkills;

  /// No description provided for @sharingSkillsDetail.
  ///
  /// In en, this message translates to:
  /// **'Trained skills, read from EVE with the pilot\'s permission'**
  String get sharingSkillsDetail;

  /// No description provided for @sharingRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get sharingRequired;

  /// No description provided for @sharingOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get sharingOptional;

  /// No description provided for @sharingNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get sharingNever;

  /// No description provided for @sharingAdministrators.
  ///
  /// In en, this message translates to:
  /// **'Administrators'**
  String get sharingAdministrators;

  /// No description provided for @sharingEveryMember.
  ///
  /// In en, this message translates to:
  /// **'Every member'**
  String get sharingEveryMember;

  /// No description provided for @sharingEveryMemberInList.
  ///
  /// In en, this message translates to:
  /// **'every member'**
  String get sharingEveryMemberInList;

  /// No description provided for @sharingEveryMemberDetail.
  ///
  /// In en, this message translates to:
  /// **'Everyone whose member state is Member. Not guests.'**
  String get sharingEveryMemberDetail;

  /// No description provided for @sharingOnlyMember.
  ///
  /// In en, this message translates to:
  /// **'Only the member'**
  String get sharingOnlyMember;

  /// No description provided for @sharingOnlyMemberInList.
  ///
  /// In en, this message translates to:
  /// **'only the member'**
  String get sharingOnlyMemberInList;

  /// No description provided for @sharingListAnd.
  ///
  /// In en, this message translates to:
  /// **'{first}, {last}'**
  String sharingListAnd(String first, String last);

  /// No description provided for @sharingEqualName.
  ///
  /// In en, this message translates to:
  /// **'{name} ({place} of {count})'**
  String sharingEqualName(String name, String place, String count);

  /// No description provided for @sharingCurrentOnly.
  ///
  /// In en, this message translates to:
  /// **'Current only'**
  String get sharingCurrentOnly;

  /// No description provided for @sharingDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}}'**
  String sharingDays(int days);

  /// No description provided for @sharingNeverShared.
  ///
  /// In en, this message translates to:
  /// **'Never shared'**
  String get sharingNeverShared;

  /// No description provided for @sharingNeverSharedDetail.
  ///
  /// In en, this message translates to:
  /// **'Signed-in devices and EVE permissions. Only the pilot sees their own.'**
  String get sharingNeverSharedDetail;

  /// No description provided for @sharingArchivedTag.
  ///
  /// In en, this message translates to:
  /// **'archived'**
  String get sharingArchivedTag;

  /// No description provided for @sharingArchivedName.
  ///
  /// In en, this message translates to:
  /// **'{name} (archived)'**
  String sharingArchivedName(String name);

  /// No description provided for @sharingArchivedNote.
  ///
  /// In en, this message translates to:
  /// **'An archived group is still named here. Nobody gets access through it.'**
  String get sharingArchivedNote;

  /// No description provided for @sharingLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading the sharing policy'**
  String get sharingLoading;

  /// No description provided for @sharingLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the sharing policy.'**
  String get sharingLoadFailed;

  /// No description provided for @sharingEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit the policy'**
  String get sharingEditTitle;

  /// No description provided for @sharingEditIntro.
  ///
  /// In en, this message translates to:
  /// **'Nothing changes until you review and save.'**
  String get sharingEditIntro;

  /// No description provided for @sharingChangedTag.
  ///
  /// In en, this message translates to:
  /// **'Changed'**
  String get sharingChangedTag;

  /// No description provided for @sharingLevelOf.
  ///
  /// In en, this message translates to:
  /// **'{kind}, asked for'**
  String sharingLevelOf(String kind);

  /// No description provided for @sharingRequiredDetail.
  ///
  /// In en, this message translates to:
  /// **'Every member has to share it.'**
  String get sharingRequiredDetail;

  /// No description provided for @sharingOptionalDetail.
  ///
  /// In en, this message translates to:
  /// **'Each member decides.'**
  String get sharingOptionalDetail;

  /// No description provided for @sharingNeverDetail.
  ///
  /// In en, this message translates to:
  /// **'Members aren\'t asked for it, and nobody else sees it.'**
  String get sharingNeverDetail;

  /// No description provided for @sharingNeverSkills.
  ///
  /// In en, this message translates to:
  /// **'Kaname doesn\'t read skills. Pilots can\'t read their own here either.'**
  String get sharingNeverSkills;

  /// No description provided for @sharingAudience.
  ///
  /// In en, this message translates to:
  /// **'Who may see it, besides the member'**
  String get sharingAudience;

  /// No description provided for @sharingAddGroup.
  ///
  /// In en, this message translates to:
  /// **'Add a group'**
  String get sharingAddGroup;

  /// No description provided for @sharingRemoveGroup.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String sharingRemoveGroup(String name);

  /// No description provided for @sharingUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Your changes aren\'t saved yet.'**
  String get sharingUnsaved;

  /// No description provided for @sharingUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Nothing has changed, so there is nothing to save.'**
  String get sharingUnchanged;

  /// No description provided for @sharingReviewChanges.
  ///
  /// In en, this message translates to:
  /// **'Review changes'**
  String get sharingReviewChanges;

  /// No description provided for @sharingPickTitle.
  ///
  /// In en, this message translates to:
  /// **'Groups that may see {kind}'**
  String sharingPickTitle(String kind);

  /// No description provided for @sharingPickDetail.
  ///
  /// In en, this message translates to:
  /// **'The group\'s members see it, and its managers can add people to the group.'**
  String get sharingPickDetail;

  /// No description provided for @sharingPickLimit.
  ///
  /// In en, this message translates to:
  /// **'You can choose up to {n} groups.'**
  String sharingPickLimit(String n);

  /// No description provided for @sharingPickLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading the groups'**
  String get sharingPickLoading;

  /// No description provided for @sharingPickFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the groups.'**
  String get sharingPickFailed;

  /// No description provided for @sharingPickNoneDetail.
  ///
  /// In en, this message translates to:
  /// **'An admin can make groups in Groups and access.'**
  String get sharingPickNoneDetail;

  /// No description provided for @sharingShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get sharingShowMore;

  /// No description provided for @sharingDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get sharingDone;

  /// No description provided for @sharingDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard your changes?'**
  String get sharingDiscardTitle;

  /// No description provided for @sharingDiscardDetail.
  ///
  /// In en, this message translates to:
  /// **'This only clears the form.'**
  String get sharingDiscardDetail;

  /// No description provided for @sharingKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get sharingKeepEditing;

  /// No description provided for @sharingDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get sharingDiscard;

  /// No description provided for @sharingReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Save this policy?'**
  String get sharingReviewTitle;

  /// No description provided for @sharingAskedFor.
  ///
  /// In en, this message translates to:
  /// **'Asked for: {after}.'**
  String sharingAskedFor(String after);

  /// No description provided for @sharingAskedForWas.
  ///
  /// In en, this message translates to:
  /// **'Asked for: {after}. It was {before}.'**
  String sharingAskedForWas(String after, String before);

  /// No description provided for @sharingSeenBy.
  ///
  /// In en, this message translates to:
  /// **'Who may see it: {after}.'**
  String sharingSeenBy(String after);

  /// No description provided for @sharingSeenByWas.
  ///
  /// In en, this message translates to:
  /// **'Who may see it: {after}. It was {before}.'**
  String sharingSeenByWas(String after, String before);

  /// No description provided for @sharingBecomes.
  ///
  /// In en, this message translates to:
  /// **'It becomes version {version} and applies at once. Nobody sees another member\'s data until members can agree.'**
  String sharingBecomes(String version);

  /// No description provided for @sharingAgain.
  ///
  /// In en, this message translates to:
  /// **'Pilots have to allow Skills again'**
  String get sharingAgain;

  /// No description provided for @sharingAgainDetail.
  ///
  /// In en, this message translates to:
  /// **'Permissions given under another choice stop working. Pilots allow Skills again in Account and characters. A permission that is still saved from an earlier time with this choice works again.'**
  String get sharingAgainDetail;

  /// No description provided for @sharingStops.
  ///
  /// In en, this message translates to:
  /// **'Kaname stops reading skills'**
  String get sharingStops;

  /// No description provided for @sharingStopsDetail.
  ///
  /// In en, this message translates to:
  /// **'Nobody can read skills here any more, not even their own. If you change it back later, permissions that are still saved work again.'**
  String get sharingStopsDetail;

  /// No description provided for @sharingSave.
  ///
  /// In en, this message translates to:
  /// **'Save policy'**
  String get sharingSave;

  /// No description provided for @sharingSavingSpoken.
  ///
  /// In en, this message translates to:
  /// **'Saving the policy'**
  String get sharingSavingSpoken;

  /// No description provided for @sharingSavedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Saved. Version {version} is in use.'**
  String sharingSavedSpoken(String version);

  /// No description provided for @sharingNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The policy wasn\'t saved.'**
  String get sharingNotSaved;

  /// No description provided for @sharingNotSavedDetail.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t do it right now. Your changes are still here.'**
  String get sharingNotSavedDetail;

  /// No description provided for @sharingNotSavedYet.
  ///
  /// In en, this message translates to:
  /// **'The policy isn\'t saved yet.'**
  String get sharingNotSavedYet;

  /// No description provided for @sharingNotSavedYetDetail.
  ///
  /// In en, this message translates to:
  /// **'This try failed, but the first one may still arrive. Your changes are still here.'**
  String get sharingNotSavedYetDetail;

  /// No description provided for @sharingNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'Kaname didn\'t answer, so it isn\'t clear whether the policy was saved.'**
  String get sharingNoAnswer;

  /// No description provided for @sharingNoAnswerDetail.
  ///
  /// In en, this message translates to:
  /// **'Check before you try again.'**
  String get sharingNoAnswerDetail;

  /// No description provided for @sharingChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get sharingChecking;

  /// No description provided for @sharingCheckedSaved.
  ///
  /// In en, this message translates to:
  /// **'Checked. The policy was saved.'**
  String get sharingCheckedSaved;

  /// No description provided for @sharingCheckedNotYet.
  ///
  /// In en, this message translates to:
  /// **'Checked. The policy isn\'t saved yet.'**
  String get sharingCheckedNotYet;

  /// No description provided for @sharingCheckedNotYetDetail.
  ///
  /// In en, this message translates to:
  /// **'The first try may still arrive. You can save again, and it counts only once.'**
  String get sharingCheckedNotYetDetail;

  /// No description provided for @sharingConflict.
  ///
  /// In en, this message translates to:
  /// **'The policy has changed'**
  String get sharingConflict;

  /// No description provided for @sharingConflictDetail.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is in use now, and it\'s different from yours.'**
  String sharingConflictDetail(String version);

  /// No description provided for @sharingOpenNew.
  ///
  /// In en, this message translates to:
  /// **'Open the new version'**
  String get sharingOpenNew;

  /// No description provided for @sharingKeepChanges.
  ///
  /// In en, this message translates to:
  /// **'Keep my changes'**
  String get sharingKeepChanges;

  /// No description provided for @sharingCompared.
  ///
  /// In en, this message translates to:
  /// **'Compared with version {version}:'**
  String sharingCompared(String version);

  /// No description provided for @sharingGroupsGone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{names} was archived, so it\'s no longer in your changes.} other{{names} were archived, so they\'re no longer in your changes.}}'**
  String sharingGroupsGone(int count, String names);

  /// No description provided for @sharingGroupsGoneDetail.
  ///
  /// In en, this message translates to:
  /// **'This try saved nothing. Look at {kinds}, then review again.'**
  String sharingGroupsGoneDetail(String kinds);

  /// No description provided for @sharingVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get sharingVersions;

  /// No description provided for @sharingVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String sharingVersion(String version);

  /// No description provided for @sharingFirst.
  ///
  /// In en, this message translates to:
  /// **'The first policy.'**
  String get sharingFirst;

  /// No description provided for @sharingImported.
  ///
  /// In en, this message translates to:
  /// **'Taken over from this server\'s settings. Skills was {level}, and everything else Never.'**
  String sharingImported(String level);

  /// No description provided for @sharingVersionsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading versions'**
  String get sharingVersionsLoading;

  /// No description provided for @sharingVersionsFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load the earlier versions.'**
  String get sharingVersionsFailed;

  /// No description provided for @sharingMoreVersions.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 more version shown.} other{{n} more versions shown.}}'**
  String sharingMoreVersions(int n);

  /// Label of the phone bottom bar's last item, which opens a sheet listing the areas that do not fit in the bar.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// Screen-reader name of the sheet that the bottom bar's More item opens; it lists the areas that do not fit in the bar.
  ///
  /// In en, this message translates to:
  /// **'More areas'**
  String get navMoreAreas;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Your characters'**
  String get menuCharacters;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'All characters'**
  String get menuAll;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Sign in with another character'**
  String get menuAddHint;

  /// A dismissed web approval can still finish, so no second change can start yet.
  ///
  /// In en, this message translates to:
  /// **'The approval you cancelled can still go through. Wait up to 5 minutes.'**
  String get accountCancelledApproval;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Finish the one that is waiting first.'**
  String get menuAddBusy;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Of this browser only'**
  String get menuBrowser;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Of this app only'**
  String get menuApp;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Your characters can\'t be shown right now'**
  String get menuReadFailed;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'{name}, character menu'**
  String menuLabel(String name);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'{name}, character menu, {count}'**
  String menuWithCount(String name, String count);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Need signing in again'**
  String get menuRenewTitle;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'1 character needs signing in'**
  String get menuRenewOne;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'{count} characters need signing in'**
  String menuRenewMany(String count);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters need signing in'**
  String menuRenewSome(String count);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'At least 1 character needs signing in'**
  String get menuRenewAtLeastOne;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'at least {count} characters need signing in'**
  String menuRenewSpoken(String count);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'at least 1 character needs signing in'**
  String get menuRenewSpokenOne;

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Sign in again: {name}'**
  String commandSignAgain(String name);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'Sign {name} in again'**
  String menuRenewAsk(String name);

  /// The connected character menu, status and search actions.
  ///
  /// In en, this message translates to:
  /// **'EVE Online stopped accepting this character. It will ask you to approve what Kaname had before:'**
  String get menuRenewExplain;

  /// The top bar's character chip while no character is signed in; it opens the account section of Settings.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get chipSignIn;

  /// The top bar's character chip when the signed-in character has no name to show.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get chipSignedIn;

  /// Item in the character chip's menu that ends the session.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get chipSignOut;

  /// Line under the disabled Sign out item of the character chip's menu while an account change is still finishing.
  ///
  /// In en, this message translates to:
  /// **'An account change is finishing.'**
  String get chipSignOutBusy;

  /// Screen-reader name of the top bar's breadcrumbs, which show the current area and page.
  ///
  /// In en, this message translates to:
  /// **'Breadcrumbs'**
  String get breadcrumbs;

  /// Status bar control at the left: how many problems the app knows about. Activating it lists them.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 problem} other{{count} problems}}'**
  String problemCount(int count);

  /// Name of the status bar's list of problems, for screen readers.
  ///
  /// In en, this message translates to:
  /// **'Problems'**
  String get problemList;

  /// Status bar problem: the last health check failed or timed out. Choosing it opens the server section of Settings.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached.'**
  String get problemServerUnreachable;

  /// Status bar problem: the configured server address is not a valid http or https URL. Choosing it opens the server section of Settings.
  ///
  /// In en, this message translates to:
  /// **'The server address is not valid.'**
  String get problemServerInvalid;

  /// Status bar problem: the server answered but Postgres or Redis is down. Choosing it opens the server section of Settings.
  ///
  /// In en, this message translates to:
  /// **'The server reports a dependency that is down.'**
  String get problemServerDegraded;

  /// Status bar problem: the server's game data is in a format this app cannot read. Choosing it opens the game data section of Settings.
  ///
  /// In en, this message translates to:
  /// **'The game data needs a newer version of the app.'**
  String get problemGameDataUpdate;

  /// Status bar problem: the downloaded game data was refused and the app has no usable game data. Choosing it opens the game data section of Settings.
  ///
  /// In en, this message translates to:
  /// **'The game data could not be used, so there is none to search.'**
  String get problemGameDataRefused;

  /// Search command: switches the app to the dark theme and saves the choice.
  ///
  /// In en, this message translates to:
  /// **'Use dark theme'**
  String get commandThemeDark;

  /// Search command: switches the app to the light theme and saves the choice.
  ///
  /// In en, this message translates to:
  /// **'Use light theme'**
  String get commandThemeLight;

  /// Search command: makes the app follow the operating system's light or dark setting and saves the choice.
  ///
  /// In en, this message translates to:
  /// **'Follow the system theme'**
  String get commandThemeSystem;

  /// Search command: runs the server health check again.
  ///
  /// In en, this message translates to:
  /// **'Check the server again'**
  String get commandCheckServer;

  /// Other words, separated by spaces, that find the theme commands in the search. Not shown.
  ///
  /// In en, this message translates to:
  /// **'appearance colours colors mode'**
  String get commandSynonymsTheme;

  /// Other words, separated by spaces, that find Sign in and Sign out in the search. Not shown.
  ///
  /// In en, this message translates to:
  /// **'account character log login logout'**
  String get commandSynonymsAccount;

  /// Other words, separated by spaces, that find Check the server again in the search. Not shown.
  ///
  /// In en, this message translates to:
  /// **'connection health status'**
  String get commandSynonymsServer;

  /// Heading of the search results group that lists pages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get paletteGroupPages;

  /// Heading of the search results group that lists commands.
  ///
  /// In en, this message translates to:
  /// **'Commands'**
  String get paletteGroupCommands;

  /// Heading of the search results group that lists game-data matches, shown when pages or commands are listed above it.
  ///
  /// In en, this message translates to:
  /// **'Game data'**
  String get paletteGroupGameData;

  /// Shown at sign-in only after this computer erased its permission and the server refused to remove the character. Do not name the character.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t remove the character from your account. This computer has already deleted its EVE permission for it.'**
  String get gateLocalDeletionDenied;

  /// Announced before the sign-in heading if the app loses a session it was showing.
  ///
  /// In en, this message translates to:
  /// **'You\'ve been signed out.'**
  String get gateSessionEnded;

  /// Possible causes only. The server does not report why the session ended.
  ///
  /// In en, this message translates to:
  /// **'A sign-in ends after 30 days. It can end sooner if you sign it out on another device, or sign in with the same character in more than eight places.'**
  String get gateSessionExpiry;

  /// No description provided for @sessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Where you\'re signed in'**
  String get sessionsTitle;

  /// No description provided for @sessionsHelp.
  ///
  /// In en, this message translates to:
  /// **'Signing one out only means signing in again there. Every sign-in ends after 30 days.'**
  String get sessionsHelp;

  /// No description provided for @sessionsAlone.
  ///
  /// In en, this message translates to:
  /// **'You\'re not signed in anywhere else. Every sign-in ends after 30 days.'**
  String get sessionsAlone;

  /// No description provided for @sessionsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading where you\'re signed in'**
  String get sessionsLoading;

  /// No description provided for @sessionsFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load this list.'**
  String get sessionsFailed;

  /// No description provided for @sessionsTry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get sessionsTry;

  /// No description provided for @sessionsCheck.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get sessionsCheck;

  /// No description provided for @sessionsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t list your sign-ins yet.'**
  String get sessionsUnsupported;

  /// No description provided for @sessionsUpdate.
  ///
  /// In en, this message translates to:
  /// **'It needs an update from whoever runs it. You can still sign out here from the character menu.'**
  String get sessionsUpdate;

  /// No description provided for @sessionsMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get sessionsMore;

  /// No description provided for @sessionsAdded.
  ///
  /// In en, this message translates to:
  /// **'More sign-ins loaded.'**
  String get sessionsAdded;

  /// No description provided for @sessionsMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t load more sign-ins.'**
  String get sessionsMoreFailed;

  /// No description provided for @sessionsDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Some of these read the same, because Kaname doesn\'t keep computer names. Go by when each was last used.'**
  String get sessionsDuplicates;

  /// No description provided for @sessionsBrowser.
  ///
  /// In en, this message translates to:
  /// **'This browser'**
  String get sessionsBrowser;

  /// No description provided for @sessionsApp.
  ///
  /// In en, this message translates to:
  /// **'This app'**
  String get sessionsApp;

  /// No description provided for @sessionsUsing.
  ///
  /// In en, this message translates to:
  /// **'In use now'**
  String get sessionsUsing;

  /// No description provided for @sessionsUnknown.
  ///
  /// In en, this message translates to:
  /// **'Browser and system not known'**
  String get sessionsUnknown;

  /// No description provided for @sessionsUnknownClient.
  ///
  /// In en, this message translates to:
  /// **'Browser not known, on {system}'**
  String sessionsUnknownClient(String system);

  /// No description provided for @sessionsUnknownSystem.
  ///
  /// In en, this message translates to:
  /// **'{client}, system not known'**
  String sessionsUnknownSystem(String client);

  /// No description provided for @sessionsClient.
  ///
  /// In en, this message translates to:
  /// **'{client, select, app{Kaname app} chrome{Chrome} edge{Edge} firefox{Firefox} safari{Safari} opera{Opera} other{Browser}}'**
  String sessionsClient(String client);

  /// No description provided for @sessionsSystem.
  ///
  /// In en, this message translates to:
  /// **'{platform, select, windows{Windows} macos{macOS} ios{iOS} android{Android} chromeos{ChromeOS} other{Linux}}'**
  String sessionsSystem(String platform);

  /// No description provided for @sessionsDescription.
  ///
  /// In en, this message translates to:
  /// **'{client} on {system}'**
  String sessionsDescription(String client, String system);

  /// No description provided for @sessionsAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {character}'**
  String sessionsAs(String character);

  /// No description provided for @sessionsLastUnknown.
  ///
  /// In en, this message translates to:
  /// **'Last use not known'**
  String get sessionsLastUnknown;

  /// No description provided for @sessionsRecent.
  ///
  /// In en, this message translates to:
  /// **'Used just now'**
  String get sessionsRecent;

  /// No description provided for @sessionsMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Used 1 minute ago} other{Used {count} minutes ago}}'**
  String sessionsMinutes(int count);

  /// No description provided for @sessionsHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Used 1 hour ago} other{Used {count} hours ago}}'**
  String sessionsHours(int count);

  /// No description provided for @sessionsYesterday.
  ///
  /// In en, this message translates to:
  /// **'Used yesterday'**
  String get sessionsYesterday;

  /// No description provided for @sessionsDate.
  ///
  /// In en, this message translates to:
  /// **'Used on {day}'**
  String sessionsDate(String day);

  /// No description provided for @sessionsEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends on {day}'**
  String sessionsEnds(String day);

  /// No description provided for @sessionsWait.
  ///
  /// In en, this message translates to:
  /// **'An account change is finishing.'**
  String get sessionsWait;

  /// No description provided for @sessionsHere.
  ///
  /// In en, this message translates to:
  /// **'Sign out here'**
  String get sessionsHere;

  /// No description provided for @sessionsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Sign out here, unavailable. An account change is finishing.'**
  String get sessionsBlocked;

  /// No description provided for @sessionsEnd.
  ///
  /// In en, this message translates to:
  /// **'Sign out {device}, signed in as {character}'**
  String sessionsEnd(String device, String character);

  /// No description provided for @sessionsEnding.
  ///
  /// In en, this message translates to:
  /// **'Signing out…'**
  String get sessionsEnding;

  /// No description provided for @sessionsEndingDevice.
  ///
  /// In en, this message translates to:
  /// **'Signing out {device}'**
  String sessionsEndingDevice(String device);

  /// No description provided for @sessionsEnded.
  ///
  /// In en, this message translates to:
  /// **'{device} signed out'**
  String sessionsEnded(String device);

  /// No description provided for @sessionsAlreadyEnded.
  ///
  /// In en, this message translates to:
  /// **'That sign-in had already ended'**
  String get sessionsAlreadyEnded;

  /// No description provided for @sessionsRefused.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t sign this one out.'**
  String get sessionsRefused;

  /// No description provided for @sessionsUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm this sign-out. It may still be signed in.'**
  String get sessionsUnconfirmed;

  /// No description provided for @sessionsReplaced.
  ///
  /// In en, this message translates to:
  /// **'Another tab signed in again. This page now shows that sign-in.'**
  String get sessionsReplaced;

  /// No description provided for @sessionsEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere else'**
  String get sessionsEverywhere;

  /// No description provided for @sessionsQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere else?'**
  String get sessionsQuestion;

  /// No description provided for @sessionsEveryAccount.
  ///
  /// In en, this message translates to:
  /// **'Every other browser and app on your account is signed out, whichever character it used.'**
  String get sessionsEveryAccount;

  /// No description provided for @sessionsStay.
  ///
  /// In en, this message translates to:
  /// **'You stay signed in here.'**
  String get sessionsStay;

  /// No description provided for @sessionsLater.
  ///
  /// In en, this message translates to:
  /// **'Signing in again there undoes it. Anything that signs in after you press stays signed in.'**
  String get sessionsLater;

  /// No description provided for @sessionsPending.
  ///
  /// In en, this message translates to:
  /// **'Signing out everywhere else…'**
  String get sessionsPending;

  /// No description provided for @sessionsSuccess.
  ///
  /// In en, this message translates to:
  /// **'Signed out everywhere else'**
  String get sessionsSuccess;

  /// No description provided for @sessionsNew.
  ///
  /// In en, this message translates to:
  /// **'Signed out everywhere else.'**
  String get sessionsNew;

  /// No description provided for @sessionsNewOne.
  ///
  /// In en, this message translates to:
  /// **'{device} signed in after you pressed, so it stays signed in.'**
  String sessionsNewOne(String device);

  /// No description provided for @sessionsNewSeveral.
  ///
  /// In en, this message translates to:
  /// **'Some sign-ins are newer than your press, so they stay signed in.'**
  String get sessionsNewSeveral;

  /// No description provided for @sessionsUnexpectedOne.
  ///
  /// In en, this message translates to:
  /// **'If that wasn\'t you, sign it out in the list.'**
  String get sessionsUnexpectedOne;

  /// No description provided for @sessionsUnexpectedSeveral.
  ///
  /// In en, this message translates to:
  /// **'If one wasn\'t you, sign it out in the list.'**
  String get sessionsUnexpectedSeveral;

  /// No description provided for @sessionsOthersRefused.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t sign the others out.'**
  String get sessionsOthersRefused;

  /// No description provided for @sessionsAllRefused.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t sign you out everywhere else.'**
  String get sessionsAllRefused;

  /// No description provided for @sessionsRefusalDetail.
  ///
  /// In en, this message translates to:
  /// **'The server refused it, so it changed nothing.'**
  String get sessionsRefusalDetail;

  /// No description provided for @sessionsUnknownResult.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm this sign-out.'**
  String get sessionsUnknownResult;

  /// No description provided for @sessionsMaybe.
  ///
  /// In en, this message translates to:
  /// **'The others may still be signed in.'**
  String get sessionsMaybe;

  /// No description provided for @sessionsMaybeNoList.
  ///
  /// In en, this message translates to:
  /// **'It may or may not have happened.'**
  String get sessionsMaybeNoList;

  /// Heading of the sign-in page when the address is the root or no page owns it.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Kaname'**
  String get gateSignInGeneric;

  /// The start of the sign-in page's heading when the address is a known page; the page's name follows it.
  ///
  /// In en, this message translates to:
  /// **'Sign in to open'**
  String get gateSignInToOpen;

  /// The sign-in page's button.
  ///
  /// In en, this message translates to:
  /// **'Sign in with EVE Online'**
  String get gateSignInButton;

  /// Shown on the starting tab while it waits for the EVE tab to finish.
  ///
  /// In en, this message translates to:
  /// **'Finish on EVE Online in the other tab. Kaname will notice.'**
  String get gateWaitingNote;

  /// Link in the waiting note that opens EVE's sign-in page for the attempt.
  ///
  /// In en, this message translates to:
  /// **'Open EVE Online'**
  String get gateOpenEve;

  /// Hides the waiting note; it does not cancel the attempt on the server.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get gateCancel;

  /// Sign-in outcome words: the pilot cancelled on EVE's page.
  ///
  /// In en, this message translates to:
  /// **'Sign-in cancelled. Nothing changed.'**
  String get gateWordsCancelled;

  /// Sign-in outcome words: EVE approved but Kaname could not finish.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t finish signing you in. Nothing was saved.'**
  String get gateWordsFailed;

  /// Sign-in outcome words: CCP's sign-in did not answer.
  ///
  /// In en, this message translates to:
  /// **'EVE Online\'s sign-in isn\'t answering. Try again when it\'s back.'**
  String get gateWordsEveDown;

  /// Sign-in outcome words: the attempt expired or was overwritten.
  ///
  /// In en, this message translates to:
  /// **'This sign-in ended before it finished. Nothing changed.'**
  String get gateWordsEnded;

  /// Sign-in outcome words: the server's answer could not be matched to a session.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the sign-in. Try again.'**
  String get gateWordsNotConfirmed;

  /// Sign-in words: the server refused to start an attempt as busy.
  ///
  /// In en, this message translates to:
  /// **'Kaname is busy right now. Try again in a moment.'**
  String get gateWordsBusy;

  /// Sign-in words: the server could not start an attempt.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t be reached to sign in. Try again.'**
  String get gateWordsUnavailable;

  /// Label of the server's address on a desktop or phone app's sign-in page.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get gateServerLabel;

  /// Opens the field that changes the server on a desktop or phone app's sign-in page.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get gateChange;

  /// Label of the field that takes a new server address.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get gateChangeField;

  /// Confirms the new server address.
  ///
  /// In en, this message translates to:
  /// **'Use this server'**
  String get gateChangeConfirm;

  /// Refusal: the new server address was empty.
  ///
  /// In en, this message translates to:
  /// **'Enter a server address.'**
  String get gateChangeEmpty;

  /// Refusal: the new server address is not an absolute http or https URL.
  ///
  /// In en, this message translates to:
  /// **'That address can\'t be used. Enter an http or https address.'**
  String get gateChangeInvalid;

  /// Refusal: this build does not let the server be changed.
  ///
  /// In en, this message translates to:
  /// **'The server can\'t be changed here.'**
  String get gateChangeUnavailable;

  /// Refusal: the new address could not be stored.
  ///
  /// In en, this message translates to:
  /// **'The address couldn\'t be saved on this device.'**
  String get gateChangeNotSaved;

  /// Shown on the sign-in page when the configured server address is not valid.
  ///
  /// In en, this message translates to:
  /// **'The server address can\'t be used. Change it to sign in.'**
  String get gateAddressInvalid;

  /// Shown on the sign-in page when the configured address is http to a host other than localhost.
  ///
  /// In en, this message translates to:
  /// **'Sign-in needs a secure address (https). Change the server to sign in.'**
  String get gateAddressInsecure;

  /// Shown while the first check of the browser's session is out.
  ///
  /// In en, this message translates to:
  /// **'Checking your sign-in…'**
  String get gateConfirming;

  /// Heading of the page shown when the server cannot be reached before sign-in.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t be reached'**
  String get gateUnreachableTitle;

  /// An unconfirmed saved session is retained.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again. Your sign-in is still saved.'**
  String get nativeStillSaved;

  /// Shown when changing away from a saved sign-in.
  ///
  /// In en, this message translates to:
  /// **'Using another server forgets your sign-in to {host} on this computer.'**
  String nativeForgetDesktop(String host);

  /// Shown when changing away from a saved sign-in on a phone.
  ///
  /// In en, this message translates to:
  /// **'Using another server forgets your sign-in to {host} on this phone.'**
  String nativeForgetPhone(String host);

  /// Native sign-in: temporary.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name}, until you close Kaname.'**
  String nativeTemporary(String name);

  /// Native sign-in: temporary guest.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name} as a guest, until you close Kaname.'**
  String nativeTemporaryGuest(String name);

  /// Native sign-in: temporary denied.
  ///
  /// In en, this message translates to:
  /// **'This sign-in lasts until you close Kaname.'**
  String get nativeTemporaryDenied;

  /// Native sign-in: saved.
  ///
  /// In en, this message translates to:
  /// **'Sign-in saved'**
  String get nativeSaved;

  /// Native sign-in: retry save.
  ///
  /// In en, this message translates to:
  /// **'Try saving again'**
  String get nativeRetrySave;

  /// Native sign-in: still locked.
  ///
  /// In en, this message translates to:
  /// **'Kaname still can\'t save it.'**
  String get nativeStillLocked;

  /// Native sign-in: locked help.
  ///
  /// In en, this message translates to:
  /// **'If you were signed in, that sign-in is in there. Unlock the storage, then try again. You can also sign in again now.'**
  String get nativeLockedHelp;

  /// Native sign-in: locked desktop.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t open this computer\'s secure storage.'**
  String get nativeLockedDesktop;

  /// Native sign-in: temporary desktop.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t save your sign-in, because this computer\'s secure storage is locked or missing. You\'ll have to sign in again each time you open Kaname. Nothing on your account changes.'**
  String get nativeTemporaryDesktop;

  /// Native sign-in: locked phone.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t open this phone\'s secure storage.'**
  String get nativeLockedPhone;

  /// Native sign-in: temporary phone.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t save your sign-in, because this phone\'s secure storage is locked or missing. You\'ll have to sign in again each time you open Kaname. Nothing on your account changes.'**
  String get nativeTemporaryPhone;

  /// Native sign-in: temporary local.
  ///
  /// In en, this message translates to:
  /// **'Kaname doesn\'t save sign-ins to http://localhost, because that address is only for testing on one device. You\'ll have to sign in again each time you open Kaname. Nothing on your account changes.'**
  String get nativeTemporaryLocal;

  /// Connected native approval: wait.
  ///
  /// In en, this message translates to:
  /// **'Finish on EVE Online in your browser'**
  String get nativeWait;

  /// Connected native approval: expect.
  ///
  /// In en, this message translates to:
  /// **'Kaname will notice when you approve.'**
  String get nativeExpect;

  /// Connected native approval: expect phone.
  ///
  /// In en, this message translates to:
  /// **'When you approve, the page there brings you back to Kaname.'**
  String get nativeExpectPhone;

  /// Connected native approval: help.
  ///
  /// In en, this message translates to:
  /// **'The browser didn\'t hand back to Kaname?'**
  String get nativeHelp;

  /// Connected native approval: reopen.
  ///
  /// In en, this message translates to:
  /// **'Open the page again'**
  String get nativeReopen;

  /// Connected native approval: reopened.
  ///
  /// In en, this message translates to:
  /// **'The page is open in your browser again.'**
  String get nativeReopened;

  /// Connected native approval: launch.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t open your browser.'**
  String get nativeLaunch;

  /// Connected native approval: default.
  ///
  /// In en, this message translates to:
  /// **'Check that this computer has a default browser, then try again.'**
  String get nativeDefault;

  /// Connected native approval: default phone.
  ///
  /// In en, this message translates to:
  /// **'Check that this phone has a default browser, then try again.'**
  String get nativeDefaultPhone;

  /// Connected native approval: checking.
  ///
  /// In en, this message translates to:
  /// **'Checking your sign-in…'**
  String get nativeChecking;

  /// Connected native approval: timeout.
  ///
  /// In en, this message translates to:
  /// **'Nothing came back from EVE Online'**
  String get nativeTimeout;

  /// Connected native approval: approve here.
  ///
  /// In en, this message translates to:
  /// **'Approve on this computer. Kaname can\'t take an approval made on another one.'**
  String get nativeApproveHere;

  /// Connected native approval: approve phone.
  ///
  /// In en, this message translates to:
  /// **'Approve on this phone. Kaname can\'t take an approval made on another device.'**
  String get nativeApprovePhone;

  /// Connected native approval: busy.
  ///
  /// In en, this message translates to:
  /// **'Kaname is busy right now.'**
  String get nativeBusy;

  /// Connected native approval: offline.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t be reached to sign in.'**
  String get nativeOffline;

  /// Connected native approval: instead.
  ///
  /// In en, this message translates to:
  /// **'Use a code instead'**
  String get nativeInstead;

  /// Connected native approval: bind.
  ///
  /// In en, this message translates to:
  /// **'The browser can\'t hand back to Kaname here'**
  String get nativeBind;

  /// Connected native approval: bind help.
  ///
  /// In en, this message translates to:
  /// **'Something on this computer is in the way. You can sign in with a code from the browser page instead.'**
  String get nativeBindHelp;

  /// Connected native approval: update.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t sign you in from this app yet.'**
  String get nativeUpdate;

  /// Connected native approval: update link.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t add characters from this app yet.'**
  String get nativeUpdateLink;

  /// Connected native approval: update renew.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t sign characters in again from this app yet.'**
  String get nativeUpdateRenew;

  /// Connected native approval: update allow.
  ///
  /// In en, this message translates to:
  /// **'This Kaname server can\'t add permissions from this app yet.'**
  String get nativeUpdateAllow;

  /// Connected native approval: update help.
  ///
  /// In en, this message translates to:
  /// **'It needs an update from whoever runs it.'**
  String get nativeUpdateHelp;

  /// Connected native approval: finish.
  ///
  /// In en, this message translates to:
  /// **'Finish on EVE Online in your browser. Kaname will notice.'**
  String get nativeFinish;

  /// Connected native approval: finish phone.
  ///
  /// In en, this message translates to:
  /// **'Finish on EVE Online in your browser. When you approve, the page there brings you back to Kaname.'**
  String get nativeFinishPhone;

  /// Connected native approval: as.
  ///
  /// In en, this message translates to:
  /// **'Approve as {name}. If EVE Online signs you in as another character, choose Switch character first.'**
  String nativeAs(String name);

  /// Connected native approval: earlier.
  ///
  /// In en, this message translates to:
  /// **'That page was from an earlier sign-in.'**
  String get nativeEarlier;

  /// Connected native approval: explain.
  ///
  /// In en, this message translates to:
  /// **'Kaname opens EVE Online once more. After you approve, the page shows a code. Copy it and enter it here.'**
  String get nativeExplain;

  /// Connected native approval: explain phone.
  ///
  /// In en, this message translates to:
  /// **'If the page in your browser shows Open Kaname, press that instead.'**
  String get nativeExplainPhone;

  /// Connected native approval: back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get nativeBack;

  /// Connected native approval: enter.
  ///
  /// In en, this message translates to:
  /// **'Approve in your browser, then enter the code it shows.'**
  String get nativeEnter;

  /// Connected native approval: empty.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your browser.'**
  String get nativeEmpty;

  /// Connected native approval: mismatch.
  ///
  /// In en, this message translates to:
  /// **'That code doesn\'t match. Copy it again from the browser page.'**
  String get nativeMismatch;

  /// Connected native approval: ended.
  ///
  /// In en, this message translates to:
  /// **'This code no longer works'**
  String get nativeEnded;

  /// Connected native approval: validity.
  ///
  /// In en, this message translates to:
  /// **'A code works once, for about 5 minutes. Get a new one, or close this and sign in without a code.'**
  String get nativeValidity;

  /// Connected native approval: fresh.
  ///
  /// In en, this message translates to:
  /// **'Get a new code'**
  String get nativeFresh;

  /// Connected native approval: retry finish.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t reach the server to finish'**
  String get nativeRetryFinish;

  /// Connected native approval: retry help.
  ///
  /// In en, this message translates to:
  /// **'You approved on EVE Online. Check your connection, then try again.'**
  String get nativeRetryHelp;

  /// Connected native approval: unconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the sign-in.'**
  String get nativeUnconfirmed;

  /// Connected native approval: lost link.
  ///
  /// In en, this message translates to:
  /// **'The character wasn\'t added.'**
  String get nativeLostLink;

  /// Connected native approval: lost grant.
  ///
  /// In en, this message translates to:
  /// **'The permission wasn\'t granted.'**
  String get nativeLostGrant;

  /// Connected native approval: foreign.
  ///
  /// In en, this message translates to:
  /// **'This sign-in can\'t finish here.'**
  String get nativeForeign;

  /// Connected native approval: ended wait.
  ///
  /// In en, this message translates to:
  /// **'This sign-in ended before it finished.'**
  String get nativeEndedWait;

  /// Connected native approval: retry read.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the change. It couldn\'t reload your account either. Check your account before trying again.'**
  String get nativeRetryRead;

  /// Connected native approval: update account help.
  ///
  /// In en, this message translates to:
  /// **'It needs an update from whoever runs it. Your characters and permissions stay as they are.'**
  String get nativeUpdateAccountHelp;

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Finish in the newest one. Open the page again brings it up.'**
  String get nativeEarlierDetail;

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment.'**
  String get nativeBusyDetail;

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'It was started in Kaname on another device, or it has ended. Nothing changed.'**
  String get nativeForeignDetail;

  /// Heading on the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Sign-in cancelled.'**
  String get nativeCancelled;

  /// Heading on the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t finish signing you in.'**
  String get nativeFailed;

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Nothing was saved.'**
  String get nativeFailedDetail;

  /// Heading on the native approval result.
  ///
  /// In en, this message translates to:
  /// **'EVE Online\'s sign-in isn\'t answering.'**
  String get nativeEveDown;

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Try again when it\'s back.'**
  String get nativeEveDownDetail;

  /// Heading on the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the change.'**
  String get nativeReloaded;

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'Your account has been reloaded.'**
  String get nativeReloadedDetail;

  /// Heading on the native approval result.
  ///
  /// In en, this message translates to:
  /// **'That wasn\'t {name}.'**
  String nativeWrong(String name);

  /// Explanation under the native approval result.
  ///
  /// In en, this message translates to:
  /// **'You approved as {other} on EVE Online.'**
  String nativeWrongDetail(String other);

  /// Recovery after the original sign-in expired.
  ///
  /// In en, this message translates to:
  /// **'Sign in and try again.'**
  String get nativeSignInRetry;

  /// Recovery after the server stopped responding.
  ///
  /// In en, this message translates to:
  /// **'Try again.'**
  String get nativeTryAgain;

  /// Why the app must wait rather than replace an unknown saved session.
  ///
  /// In en, this message translates to:
  /// **'Kaname can’t check for a previous sign-in. Unlock secure storage, then try again before signing in.'**
  String get nativeBlockedHelp;

  /// Body of the unreachable page.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get gateUnreachableBody;

  /// Checks the server again from the unreachable page.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get gateTryAgain;

  /// Announced once while the signed-in pilot checks for a new grant.
  ///
  /// In en, this message translates to:
  /// **'Checking your access'**
  String get gateCheckingAccess;

  /// The local time when the viewer check completed.
  ///
  /// In en, this message translates to:
  /// **'You still have no access. Checked today at {time}.'**
  String gateChecked(String time);

  /// A failed check says nothing about current rights.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t check your access. You may have it by now. Check again in a moment.'**
  String get gateCheckFailed;

  /// Heading of the page shown to an account with no access.
  ///
  /// In en, this message translates to:
  /// **'You\'re signed in, but have no access yet'**
  String get gateNoAccessTitle;

  /// Name of the character that signed in, not necessarily the main.
  ///
  /// In en, this message translates to:
  /// **'Ask your Kaname admin to give you access. They can find you by the name {name}.'**
  String gateNoAccessBody(String name);

  /// Heading of the page shown while a sign-out is not confirmed.
  ///
  /// In en, this message translates to:
  /// **'Sign-out not confirmed'**
  String get gateSignOutUnconfirmedTitle;

  /// Body of the page shown while a sign-out is not confirmed.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm that you were signed out. Sign out again to be sure.'**
  String get gateSignOutUnconfirmedBody;

  /// Repeats the sign-out request.
  ///
  /// In en, this message translates to:
  /// **'Sign out again'**
  String get gateSignOutAgain;

  /// Shown while the sign-out request is out.
  ///
  /// In en, this message translates to:
  /// **'Signing out…'**
  String get gateSigningOut;

  /// Heading of the page shown while an unlink recovery runs before sign-in.
  ///
  /// In en, this message translates to:
  /// **'Finishing an earlier change'**
  String get gateRecoveringTitle;

  /// Closes the notice over the frame.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get gateNoticeDismiss;

  /// Notice over the frame after a sign-in.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name}'**
  String gateSignedInAs(String name);

  /// Notice over the frame after a sign-in of a guest.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name} as a guest'**
  String gateSignedInAsGuest(String name);

  /// Notice over the frame: the session the EVE tab issued was replaced by another sign-in.
  ///
  /// In en, this message translates to:
  /// **'Another sign-in in this browser replaced it.'**
  String get gateReplaced;

  /// Notice: an add-character attempt linked a character.
  ///
  /// In en, this message translates to:
  /// **'The character you chose is on your account.'**
  String get writeAdded;

  /// Notice: a permission attempt granted the permission.
  ///
  /// In en, this message translates to:
  /// **'Skills permission granted.'**
  String get writeGranted;

  /// Notice: the character was not added.
  ///
  /// In en, this message translates to:
  /// **'The character wasn\'t added.'**
  String get writeNotAdded;

  /// Notice: the permission was not granted.
  ///
  /// In en, this message translates to:
  /// **'The permission wasn\'t granted.'**
  String get writeNotGranted;

  /// Notice: the character belongs to another Kaname account.
  ///
  /// In en, this message translates to:
  /// **'That character is already on another Kaname account and wasn\'t added.'**
  String get writeOnAnotherAccount;

  /// Notice: ownership changed on add-character.
  ///
  /// In en, this message translates to:
  /// **'That character changed EVE accounts, so it wasn\'t added.'**
  String get writeOwnershipChangedAdd;

  /// Notice: ownership changed on a permission.
  ///
  /// In en, this message translates to:
  /// **'That character changed EVE accounts, so nothing was granted.'**
  String get writeOwnershipChangedGrant;

  /// Notice: the outcome of a permission or add-character attempt is unknown.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t confirm the change. Your account has been reloaded.'**
  String get writeUnconfirmed;

  /// Notice: the pilot cancelled on EVE's page.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Nothing changed.'**
  String get writeCancelled;

  /// Notice: EVE approved but Kaname could not finish.
  ///
  /// In en, this message translates to:
  /// **'Kaname couldn\'t finish. Nothing was saved.'**
  String get writeFailed;

  /// Notice: CCP did not answer.
  ///
  /// In en, this message translates to:
  /// **'EVE Online isn\'t answering. Try again when it\'s back.'**
  String get writeEveDown;

  /// Notice: the attempt expired or was overwritten.
  ///
  /// In en, this message translates to:
  /// **'This attempt ended before it finished. Nothing changed.'**
  String get writeEnded;

  /// Notice: the server refused to start an attempt as busy.
  ///
  /// In en, this message translates to:
  /// **'Kaname is busy right now. Try again in a moment.'**
  String get writeBusy;

  /// Notice: the server could not start an attempt.
  ///
  /// In en, this message translates to:
  /// **'Kaname can\'t be reached to start this. Try again.'**
  String get writeUnavailable;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
