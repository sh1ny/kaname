import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings_sections.dart';

/// One request to show a Settings section: scroll it into view and focus
/// its heading (design D10).
///
/// Each request is a new object, so asking for the section already shown
/// is still a change that Settings answers.
final class SectionRequest {
  /// Creates a request for [section].
  SectionRequest(this.section);

  /// The section to show.
  final SettingsSectionId section;
}

/// The latest request to show a Settings section, or null before the first.
final class SectionRequests extends Notifier<SectionRequest?> {
  @override
  SectionRequest? build() => null;

  /// Asks Settings to show [section], even if it is the one shown now.
  void request(SettingsSectionId section) => state = SectionRequest(section);

  /// Asks Settings to show the section [location] names, if it names one,
  /// and says whether it did.
  ///
  /// A control that opens a location calls this with it, so leading to the
  /// section shown now scrolls to it and focuses its heading again. When it
  /// returns true the heading takes focus, so the caller leaves focus alone.
  bool requestFor(String location) {
    if (SettingsSectionId.of(Uri.parse(location)) case final section?) {
      request(section);
      return true;
    }
    return false;
  }
}

/// The requests to show a Settings section.
final settingsSectionRequestProvider =
    NotifierProvider<SectionRequests, SectionRequest?>(SectionRequests.new);
