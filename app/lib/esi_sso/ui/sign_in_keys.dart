import 'package:flutter/widgets.dart';

/// Keys that name the gate's pages and controls, for tests and focus code.
abstract final class SignInKeys {
  /// The sign-in page (also while it waits).
  static const Key page = Key('signIn.page');

  /// The heading when the address is a known page.
  static const Key headingPage = Key('signIn.heading.page');

  /// The known page's name inside that heading.
  static const Key pageName = Key('signIn.pageName');

  /// The heading when the address is `/` or unknown.
  static const Key headingGeneric = Key('signIn.heading.generic');

  /// The "Sign in with EVE Online" button.
  static const Key button = Key('signIn.button');

  /// The waiting note.
  static const Key waiting = Key('signIn.waiting');

  /// The waiting note's "Open EVE Online" link.
  static const Key openEve = Key('signIn.openEve');

  /// The waiting note's Cancel.
  static const Key cancel = Key('signIn.cancel');

  /// The fixed words of an outcome, on the sign-in page.
  static const Key words = Key('signIn.words');

  /// The native page's server name.
  static const Key serverName = Key('signIn.server');

  /// The native page's Change control.
  static const Key change = Key('signIn.change');

  /// The native Change field.
  static const Key changeField = Key('signIn.changeField');

  /// The native Change confirm control.
  static const Key changeConfirm = Key('signIn.changeConfirm');

  /// The refusal Change shows.
  static const Key changeRefusal = Key('signIn.changeRefusal');

  /// The line saying the server address can't be used.
  static const Key addressInvalid = Key('signIn.addressInvalid');

  /// The line saying sign-in needs a secure address.
  static const Key addressInsecure = Key('signIn.addressInsecure');

  /// The native typed-code field.
  static const Key code = Key('signIn.code');

  /// The native Finish control.
  static const Key finish = Key('signIn.finish');

  /// The page shown while the first viewer check is out.
  static const Key confirming = Key('gate.confirming');

  /// The unreachable page.
  static const Key unreachable = Key('gate.unreachable');

  /// The unreachable page's Try again.
  static const Key tryAgain = Key('gate.tryAgain');

  /// The no-access page.
  static const Key noAccess = Key('gate.noAccess');

  /// The no-access page's Sign out.
  static const Key noAccessSignOut = Key('gate.noAccess.signOut');

  /// The no-access page's Return.
  static const Key noAccessReturn = Key('gate.noAccess.return');

  /// The sign-out-unconfirmed page.
  static const Key signOutUnconfirmed = Key('gate.signOutUnconfirmed');

  /// Its Sign out again.
  static const Key signOutAgain = Key('gate.signOutAgain');

  /// The unlink recovery page.
  static const Key recovering = Key('gate.recovering');

  /// Its recovery control.
  static const Key recover = Key('gate.recover');

  /// The notice bar over the frame.
  static const Key noticeBar = Key('gate.notice');

  /// The notice bar's dismiss control.
  static const Key noticeDismiss = Key('gate.notice.dismiss');

  /// Settings' add-character button.
  static const Key addCharacter = Key('signIn.addCharacter');

  /// Settings' skills-permission button.
  static const Key grantPermission = Key('signIn.grantPermission');
}
