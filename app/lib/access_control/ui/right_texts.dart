import '../../l10n/generated/app_localizations.dart';
import '../logic/connected_access.dart';

/// The words for one ordinary right.
extension GroupRightTexts on GroupRight {
  /// What the box says.
  String label(AppLocalizations l) => switch (this) {
    GroupRight.sharingPolicy => l.accessSharingPolicy,
    GroupRight.staticData => l.accessStaticData,
  };

  /// What the right covers, under the label.
  String detail(AppLocalizations l) => switch (this) {
    GroupRight.sharingPolicy => l.corpSharingDetail,
    GroupRight.staticData => l.corpStaticDetail,
  };

  /// What a screen reader says for the box.
  String spoken(AppLocalizations l) => switch (this) {
    GroupRight.sharingPolicy => l.corpSharingSpoken,
    GroupRight.staticData => l.accessStaticData,
  };

  /// The area whose pages the right opens.
  String area(AppLocalizations l) => switch (this) {
    GroupRight.sharingPolicy => l.areaCorp,
    GroupRight.staticData => l.areaAdmin,
  };

  /// The right inside a sentence about what people may do.
  String clause(AppLocalizations l) => switch (this) {
    GroupRight.sharingPolicy => l.corpManageSharing,
    GroupRight.staticData => l.corpManageStatic,
  };
}

/// The line under a group's name, or null when it gives no known right.
String? rightsLine(AppLocalizations l, List<GroupRight> rights) =>
    rights.isEmpty
    ? null
    : [
        rights.first.label(l),
        for (final right in rights.skip(1)) right.label(l).toLowerCase(),
      ].join(', ');

/// What people may lose, joined for a sentence, or null for no known right.
String? rightsClause(AppLocalizations l, List<GroupRight> rights) {
  final clauses = [for (final right in rights.reversed) right.clause(l)];
  return clauses.isEmpty ? null : clauses.reduce(l.accessJoinNames);
}
