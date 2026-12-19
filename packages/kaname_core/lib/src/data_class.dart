/// The privacy data classes shared by the app and the server (ADR 0027).
library;

/// A class of character-derived data that a privacy scope decides about.
///
/// The server's column catalogue gives every stored column about a character
/// or account one class, `org` or `internal`. A sharing policy may later share
/// a class that is not [ownOnly]. Tokens and other secrets never leave the
/// server and have no class.
enum DataClass {
  /// Linked characters, the main and the alts of an account.
  charactersAndAlts(ownOnly: false),

  /// A character's corporation and alliance.
  corporationAndAlliance(ownOnly: false),

  /// Member state and group membership.
  memberStateAndGroups(ownOnly: false),

  /// The account's EVE request history (the call log).
  esiRequestHistory(ownOnly: false),

  /// A character's skills.
  skills(ownOnly: false),

  /// The account's signed-in devices. Never shared.
  signedInDevices(ownOnly: true),

  /// The EVE permissions a character granted. Never shared.
  permissions(ownOnly: true);

  const DataClass({required this.ownOnly});

  /// Whether only the owning account may ever see this class, whatever a
  /// sharing policy says.
  final bool ownOnly;
}
