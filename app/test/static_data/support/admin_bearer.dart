import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/static_data/logic/admin_session_notifier.dart';
import 'package:kaname_client/kaname_client.dart';

final testBearerProvider =
    NotifierProvider<TestBearer, StaticDataAdminAuthority?>(TestBearer.new);

final class TestBearer extends Notifier<StaticDataAdminAuthority?> {
  @override
  StaticDataAdminAuthority? build() => null;

  void set(String? value) => state = value == null
      ? null
      : (
          credential: BearerCredential(value),
          snapshot: AccessReady(
            AccessSummary(
              status: AccessStatus.ok,
              accountId: '4',
              capabilityIds: [staticDataAdminPermission],
              managesGroups: false,
              ordinaryCapabilities: [],
            ),
          ),
        );
}
