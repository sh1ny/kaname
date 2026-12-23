/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: dead_code, unnecessary_type_check

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:kaname_client/src/protocol/esi/organisation_label.dart'
    as _izxpklwy;
import 'package:kaname_client/src/protocol/sharing/sharing_rule.dart'
    as _ird82wqr;
import 'package:kaname_core/kaname_core.dart' as _idp9h2tz;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

import 'access_control/access_group.dart' as _ikbotfaf;
import 'access_control/access_group_page.dart' as _iip08w1f;
import 'access_control/access_mutation.dart' as _i78tv8xp;
import 'access_control/access_status.dart' as _ibx5r530;
import 'access_control/access_summary.dart' as _is7ocexd;
import 'access_control/affiliation_sweep_phase.dart' as _i2nhbfac;
import 'access_control/affiliation_sweep_report.dart' as _ip5mzj1b;
import 'access_control/group_account.dart' as _iszpfbxw;
import 'access_control/group_issue.dart' as _ija2029b;
import 'access_control/group_match.dart' as _iqyf05dr;
import 'access_control/group_people.dart' as _i4vz47vb;
import 'access_control/group_person.dart' as _iktvle3r;
import 'access_control/group_role.dart' as _ixupbf8f;
import 'access_control/group_search.dart' as _i0hcgnlz;
import 'access_control/install_name_state.dart' as _ihre4y6x;
import 'access_control/install_policy_kind.dart' as _i6plhi8v;
import 'access_control/installed_policy_page.dart' as _ihow3ceo;
import 'access_control/installed_policy_row.dart' as _iy5qnugu;
import 'access_control/installed_policy_selector.dart' as _iupic5us;
import 'access_control/installed_tree_kind.dart' as _iao2amgy;
import 'esi/esi_call_log_cursor.dart' as _iqs4md3s;
import 'esi/esi_call_log_item.dart' as _iuknwcy9;
import 'esi/esi_call_log_page.dart' as _iiojdgzp;
import 'esi/esi_route_count_item.dart' as _iy73o4xt;
import 'esi/esi_route_count_page.dart' as _ikoz4zoy;
import 'esi/member_account_mutation.dart' as _i59p56h3;
import 'esi/member_account_status.dart' as _imvcpcvn;
import 'esi/member_affiliation.dart' as _iksgacqv;
import 'esi/member_character.dart' as _ixvgfduz;
import 'esi/member_roster_page.dart' as _if1eutsr;
import 'esi/member_roster_status.dart' as _il40m74f;
import 'esi/member_state.dart' as _igipkeh7;
import 'esi/ordered_character.dart' as _i7ioucgl;
import 'esi/ordered_roster_page.dart' as _ijjgmgbu;
import 'esi/ordered_roster_status.dart' as _ivdk79l1;
import 'esi/organisation_label.dart' as _iqes4upk;
import 'esi/roster_access.dart' as _ik0l3spy;
import 'esi/roster_reading.dart' as _i1aan681;
import 'health/dependency_status.dart' as _iztepymd;
import 'health/health_report.dart' as _if75m2mz;
import 'sharing/sharing_group.dart' as _i6rm9so5;
import 'sharing/sharing_group_page.dart' as _imed2386;
import 'sharing/sharing_kind.dart' as _igjxdexe;
import 'sharing/sharing_level.dart' as _i1oz15tl;
import 'sharing/sharing_policy_page.dart' as _izt4iv4x;
import 'sharing/sharing_policy_save.dart' as _irm20h39;
import 'sharing/sharing_policy_source.dart' as _ifv5ckrk;
import 'sharing/sharing_policy_version.dart' as _im8qe4kg;
import 'sharing/sharing_policy_versions.dart' as _ibornvn3;
import 'sharing/sharing_rule.dart' as _ijh9oll7;
import 'sharing/sharing_save_outcome.dart' as _ic9ej3uy;
import 'static_data/admin_answer.dart' as _iyccfpu2;
import 'static_data/admin_answer_outcome.dart' as _i6gkafob;
import 'static_data/admin_operation_answer.dart' as _i7odid2e;
import 'static_data/admin_operation_read_state.dart' as _ibihcb51;
import 'static_data/admin_operation_view.dart' as _iduf9i0n;
import 'static_data/bundle_announcement.dart' as _iothyv29;
import 'static_data/public_reason.dart' as _i0rvs1mg;
import 'static_data/sde_admin_operation_kind.dart' as _ix7ishv7;
import 'static_data/sde_admin_operation_outcome.dart' as _iowegcqg;
import 'static_data/sde_build_diff_outcome.dart' as _iby3hddy;
import 'static_data/sde_build_state.dart' as _isyk7irp;
import 'static_data/sde_bundle_outcome.dart' as _iquqzrxf;
import 'static_data/sde_check_outcome.dart' as _illgk9kj;
import 'static_data/sde_import_outcome.dart' as _is3f4xcr;
import 'static_data/sde_import_source.dart' as _ice2slzs;
import 'static_data/sde_switch_kind.dart' as _iqktcwf1;
import 'static_data/sde_switch_outcome.dart' as _icb88h1v;
import 'static_data/setting_revision.dart' as _iotz1o7l;
import 'static_data/static_data_ccp_latest.dart' as _imfnodj2;
import 'static_data/static_data_change_report.dart' as _icn4k5zk;
import 'static_data/static_data_check_status.dart' as _i58p74ek;
import 'static_data/static_data_diff_status.dart' as _ivtfyb9n;
import 'static_data/static_data_import_status.dart' as _igmz1uai;
import 'static_data/static_data_report_changes.dart' as _i6y7rcpz;
import 'static_data/static_data_report_file.dart' as _iacxd2dw;
import 'static_data/static_data_report_file_status.dart' as _ijjljno5;
import 'static_data/static_data_report_outcome.dart' as _iixf2rnc;
import 'static_data/static_data_status.dart' as _i4ollqgk;
import 'static_data/static_data_status_unavailable.dart' as _ixbsr0c1;
import 'static_data/static_data_switch_status.dart' as _iidkva5e;
export 'access_control/access_group.dart';
export 'access_control/access_group_page.dart';
export 'access_control/access_mutation.dart';
export 'access_control/access_status.dart';
export 'access_control/access_summary.dart';
export 'access_control/affiliation_sweep_phase.dart';
export 'access_control/affiliation_sweep_report.dart';
export 'access_control/group_account.dart';
export 'access_control/group_issue.dart';
export 'access_control/group_match.dart';
export 'access_control/group_people.dart';
export 'access_control/group_person.dart';
export 'access_control/group_role.dart';
export 'access_control/group_search.dart';
export 'access_control/install_name_state.dart';
export 'access_control/install_policy_kind.dart';
export 'access_control/installed_policy_page.dart';
export 'access_control/installed_policy_row.dart';
export 'access_control/installed_policy_selector.dart';
export 'access_control/installed_tree_kind.dart';
export 'esi/esi_call_log_cursor.dart';
export 'esi/esi_call_log_item.dart';
export 'esi/esi_call_log_page.dart';
export 'esi/esi_route_count_item.dart';
export 'esi/esi_route_count_page.dart';
export 'esi/member_account_mutation.dart';
export 'esi/member_account_status.dart';
export 'esi/member_affiliation.dart';
export 'esi/member_character.dart';
export 'esi/member_roster_page.dart';
export 'esi/member_roster_status.dart';
export 'esi/member_state.dart';
export 'esi/ordered_character.dart';
export 'esi/ordered_roster_page.dart';
export 'esi/ordered_roster_status.dart';
export 'esi/organisation_label.dart';
export 'esi/roster_access.dart';
export 'esi/roster_reading.dart';
export 'health/dependency_status.dart';
export 'health/health_report.dart';
export 'sharing/sharing_group.dart';
export 'sharing/sharing_group_page.dart';
export 'sharing/sharing_kind.dart';
export 'sharing/sharing_level.dart';
export 'sharing/sharing_policy_page.dart';
export 'sharing/sharing_policy_save.dart';
export 'sharing/sharing_policy_source.dart';
export 'sharing/sharing_policy_version.dart';
export 'sharing/sharing_policy_versions.dart';
export 'sharing/sharing_rule.dart';
export 'sharing/sharing_save_outcome.dart';
export 'static_data/admin_answer.dart';
export 'static_data/admin_answer_outcome.dart';
export 'static_data/admin_operation_answer.dart';
export 'static_data/admin_operation_read_state.dart';
export 'static_data/admin_operation_view.dart';
export 'static_data/bundle_announcement.dart';
export 'static_data/public_reason.dart';
export 'static_data/sde_admin_operation_kind.dart';
export 'static_data/sde_admin_operation_outcome.dart';
export 'static_data/sde_build_diff_outcome.dart';
export 'static_data/sde_build_state.dart';
export 'static_data/sde_bundle_outcome.dart';
export 'static_data/sde_check_outcome.dart';
export 'static_data/sde_import_outcome.dart';
export 'static_data/sde_import_source.dart';
export 'static_data/sde_switch_kind.dart';
export 'static_data/sde_switch_outcome.dart';
export 'static_data/setting_revision.dart';
export 'static_data/static_data_ccp_latest.dart';
export 'static_data/static_data_change_report.dart';
export 'static_data/static_data_check_status.dart';
export 'static_data/static_data_diff_status.dart';
export 'static_data/static_data_import_status.dart';
export 'static_data/static_data_report_changes.dart';
export 'static_data/static_data_report_file.dart';
export 'static_data/static_data_report_file_status.dart';
export 'static_data/static_data_report_outcome.dart';
export 'static_data/static_data_status.dart';
export 'static_data/static_data_status_unavailable.dart';
export 'static_data/static_data_switch_status.dart';
export 'client.dart';

class Protocol extends _isc.SerializationManager
    implements _isc.ProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  @override
  _isc.ProtocolDeserialization get deserializationMetadata =>
      _isc.ProtocolDeserialization.cached(
        this,
        types: const [
          _isc.getType<_ikbotfaf.AccessGroup>,
          _isc.getType<_iip08w1f.AccessGroupPage>,
          _isc.getType<_i78tv8xp.AccessMutation>,
          _isc.getType<_ibx5r530.AccessStatus>,
          _isc.getType<_is7ocexd.AccessSummary>,
          _isc.getType<_i2nhbfac.AffiliationSweepPhase>,
          _isc.getType<_ip5mzj1b.AffiliationSweepReport>,
          _isc.getType<_iszpfbxw.GroupAccount>,
          _isc.getType<_ija2029b.GroupIssue>,
          _isc.getType<_iqyf05dr.GroupMatch>,
          _isc.getType<_i4vz47vb.GroupPeople>,
          _isc.getType<_iktvle3r.GroupPerson>,
          _isc.getType<_ixupbf8f.GroupRole>,
          _isc.getType<_i0hcgnlz.GroupSearch>,
          _isc.getType<_ihre4y6x.InstallNameState>,
          _isc.getType<_i6plhi8v.InstallPolicyKind>,
          _isc.getType<_ihow3ceo.InstalledPolicyPage>,
          _isc.getType<_iy5qnugu.InstalledPolicyRow>,
          _isc.getType<_iupic5us.InstalledPolicySelector>,
          _isc.getType<_iao2amgy.InstalledTreeKind>,
          _isc.getType<_iqs4md3s.EsiCallLogCursor>,
          _isc.getType<_iuknwcy9.EsiCallLogReceipt>,
          _isc.getType<_iiojdgzp.EsiCallLogPage>,
          _isc.getType<_iy73o4xt.EsiRouteCount>,
          _isc.getType<_ikoz4zoy.EsiRouteCountPage>,
          _isc.getType<_i59p56h3.MemberAccountMutation>,
          _isc.getType<_imvcpcvn.MemberAccountStatus>,
          _isc.getType<_iksgacqv.MemberAffiliation>,
          _isc.getType<_ixvgfduz.MemberCharacter>,
          _isc.getType<_if1eutsr.MemberRosterPage>,
          _isc.getType<_il40m74f.MemberRosterStatus>,
          _isc.getType<_igipkeh7.MemberState>,
          _isc.getType<_i7ioucgl.OrderedCharacter>,
          _isc.getType<_ijjgmgbu.OrderedRosterPage>,
          _isc.getType<_ivdk79l1.OrderedRosterStatus>,
          _isc.getType<_iqes4upk.OrganisationLabel>,
          _isc.getType<_ik0l3spy.RosterAccess>,
          _isc.getType<_i1aan681.RosterReading>,
          _isc.getType<_iztepymd.DependencyStatus>,
          _isc.getType<_if75m2mz.HealthReport>,
          _isc.getType<_i6rm9so5.SharingGroup>,
          _isc.getType<_imed2386.SharingGroupPage>,
          _isc.getType<_igjxdexe.SharingKind>,
          _isc.getType<_i1oz15tl.SharingLevel>,
          _isc.getType<_izt4iv4x.SharingPolicyPage>,
          _isc.getType<_irm20h39.SharingPolicySave>,
          _isc.getType<_ifv5ckrk.SharingPolicySource>,
          _isc.getType<_im8qe4kg.SharingPolicyVersion>,
          _isc.getType<_ibornvn3.SharingPolicyVersions>,
          _isc.getType<_ijh9oll7.SharingRule>,
          _isc.getType<_ic9ej3uy.SharingSaveOutcome>,
          _isc.getType<_iyccfpu2.AdminAnswer>,
          _isc.getType<_i6gkafob.AdminAnswerOutcome>,
          _isc.getType<_i7odid2e.AdminOperationAnswer>,
          _isc.getType<_ibihcb51.AdminOperationReadState>,
          _isc.getType<_iduf9i0n.AdminOperationView>,
          _isc.getType<_iothyv29.BundleAnnouncementNamed>,
          _isc.getType<_iothyv29.BundleAnnouncementNone>,
          _isc.getType<_iotz1o7l.NoWrites>,
          _isc.getType<_i0rvs1mg.PublicReason>,
          _isc.getType<_ix7ishv7.SdeAdminOperationKind>,
          _isc.getType<_iowegcqg.SdeAdminOperationOutcome>,
          _isc.getType<_iby3hddy.SdeBuildDiffOutcome>,
          _isc.getType<_isyk7irp.SdeBuildState>,
          _isc.getType<_iquqzrxf.SdeBundleOutcome>,
          _isc.getType<_illgk9kj.SdeCheckOutcome>,
          _isc.getType<_is3f4xcr.SdeImportOutcome>,
          _isc.getType<_ice2slzs.SdeImportSource>,
          _isc.getType<_iqktcwf1.SdeSwitchKind>,
          _isc.getType<_icb88h1v.SdeSwitchOutcome>,
          _isc.getType<_iotz1o7l.WriteRevision>,
          _isc.getType<_imfnodj2.StaticDataCcpLatest>,
          _isc.getType<_icn4k5zk.StaticDataChangeReport>,
          _isc.getType<_i58p74ek.StaticDataCheckStatus>,
          _isc.getType<_ivtfyb9n.StaticDataDiffStatus>,
          _isc.getType<_igmz1uai.StaticDataImportStatus>,
          _isc.getType<_i6y7rcpz.StaticDataReportChanges>,
          _isc.getType<_iacxd2dw.StaticDataReportFile>,
          _isc.getType<_ijjljno5.StaticDataReportFileStatus>,
          _isc.getType<_iixf2rnc.StaticDataReportOutcome>,
          _isc.getType<_i4ollqgk.StaticDataStatus>,
          _isc.getType<_ixbsr0c1.StaticDataStatusUnavailable>,
          _isc.getType<_iidkva5e.StaticDataSwitchStatus>,
          _isc.getType<_ikbotfaf.AccessGroup?>,
          _isc.getType<_iip08w1f.AccessGroupPage?>,
          _isc.getType<_i78tv8xp.AccessMutation?>,
          _isc.getType<_ibx5r530.AccessStatus?>,
          _isc.getType<_is7ocexd.AccessSummary?>,
          _isc.getType<_i2nhbfac.AffiliationSweepPhase?>,
          _isc.getType<_ip5mzj1b.AffiliationSweepReport?>,
          _isc.getType<_iszpfbxw.GroupAccount?>,
          _isc.getType<_ija2029b.GroupIssue?>,
          _isc.getType<_iqyf05dr.GroupMatch?>,
          _isc.getType<_i4vz47vb.GroupPeople?>,
          _isc.getType<_iktvle3r.GroupPerson?>,
          _isc.getType<_ixupbf8f.GroupRole?>,
          _isc.getType<_i0hcgnlz.GroupSearch?>,
          _isc.getType<_ihre4y6x.InstallNameState?>,
          _isc.getType<_i6plhi8v.InstallPolicyKind?>,
          _isc.getType<_ihow3ceo.InstalledPolicyPage?>,
          _isc.getType<_iy5qnugu.InstalledPolicyRow?>,
          _isc.getType<_iupic5us.InstalledPolicySelector?>,
          _isc.getType<_iao2amgy.InstalledTreeKind?>,
          _isc.getType<_iqs4md3s.EsiCallLogCursor?>,
          _isc.getType<_iuknwcy9.EsiCallLogReceipt?>,
          _isc.getType<_iiojdgzp.EsiCallLogPage?>,
          _isc.getType<_iy73o4xt.EsiRouteCount?>,
          _isc.getType<_ikoz4zoy.EsiRouteCountPage?>,
          _isc.getType<_i59p56h3.MemberAccountMutation?>,
          _isc.getType<_imvcpcvn.MemberAccountStatus?>,
          _isc.getType<_iksgacqv.MemberAffiliation?>,
          _isc.getType<_ixvgfduz.MemberCharacter?>,
          _isc.getType<_if1eutsr.MemberRosterPage?>,
          _isc.getType<_il40m74f.MemberRosterStatus?>,
          _isc.getType<_igipkeh7.MemberState?>,
          _isc.getType<_i7ioucgl.OrderedCharacter?>,
          _isc.getType<_ijjgmgbu.OrderedRosterPage?>,
          _isc.getType<_ivdk79l1.OrderedRosterStatus?>,
          _isc.getType<_iqes4upk.OrganisationLabel?>,
          _isc.getType<_ik0l3spy.RosterAccess?>,
          _isc.getType<_i1aan681.RosterReading?>,
          _isc.getType<_iztepymd.DependencyStatus?>,
          _isc.getType<_if75m2mz.HealthReport?>,
          _isc.getType<_i6rm9so5.SharingGroup?>,
          _isc.getType<_imed2386.SharingGroupPage?>,
          _isc.getType<_igjxdexe.SharingKind?>,
          _isc.getType<_i1oz15tl.SharingLevel?>,
          _isc.getType<_izt4iv4x.SharingPolicyPage?>,
          _isc.getType<_irm20h39.SharingPolicySave?>,
          _isc.getType<_ifv5ckrk.SharingPolicySource?>,
          _isc.getType<_im8qe4kg.SharingPolicyVersion?>,
          _isc.getType<_ibornvn3.SharingPolicyVersions?>,
          _isc.getType<_ijh9oll7.SharingRule?>,
          _isc.getType<_ic9ej3uy.SharingSaveOutcome?>,
          _isc.getType<_iyccfpu2.AdminAnswer?>,
          _isc.getType<_i6gkafob.AdminAnswerOutcome?>,
          _isc.getType<_i7odid2e.AdminOperationAnswer?>,
          _isc.getType<_ibihcb51.AdminOperationReadState?>,
          _isc.getType<_iduf9i0n.AdminOperationView?>,
          _isc.getType<_iothyv29.BundleAnnouncementNamed?>,
          _isc.getType<_iothyv29.BundleAnnouncementNone?>,
          _isc.getType<_iotz1o7l.NoWrites?>,
          _isc.getType<_i0rvs1mg.PublicReason?>,
          _isc.getType<_ix7ishv7.SdeAdminOperationKind?>,
          _isc.getType<_iowegcqg.SdeAdminOperationOutcome?>,
          _isc.getType<_iby3hddy.SdeBuildDiffOutcome?>,
          _isc.getType<_isyk7irp.SdeBuildState?>,
          _isc.getType<_iquqzrxf.SdeBundleOutcome?>,
          _isc.getType<_illgk9kj.SdeCheckOutcome?>,
          _isc.getType<_is3f4xcr.SdeImportOutcome?>,
          _isc.getType<_ice2slzs.SdeImportSource?>,
          _isc.getType<_iqktcwf1.SdeSwitchKind?>,
          _isc.getType<_icb88h1v.SdeSwitchOutcome?>,
          _isc.getType<_iotz1o7l.WriteRevision?>,
          _isc.getType<_imfnodj2.StaticDataCcpLatest?>,
          _isc.getType<_icn4k5zk.StaticDataChangeReport?>,
          _isc.getType<_i58p74ek.StaticDataCheckStatus?>,
          _isc.getType<_ivtfyb9n.StaticDataDiffStatus?>,
          _isc.getType<_igmz1uai.StaticDataImportStatus?>,
          _isc.getType<_i6y7rcpz.StaticDataReportChanges?>,
          _isc.getType<_iacxd2dw.StaticDataReportFile?>,
          _isc.getType<_ijjljno5.StaticDataReportFileStatus?>,
          _isc.getType<_iixf2rnc.StaticDataReportOutcome?>,
          _isc.getType<_i4ollqgk.StaticDataStatus?>,
          _isc.getType<_ixbsr0c1.StaticDataStatusUnavailable?>,
          _isc.getType<_iidkva5e.StaticDataSwitchStatus?>,
          _isc.getType<List<String>>,
          _isc.getType<List<String>?>,
          _isc.getType<List<_ikbotfaf.AccessGroup>>,
          _isc.getType<List<_iktvle3r.GroupPerson>>,
          _isc.getType<List<_iqyf05dr.GroupMatch>>,
          _isc.getType<List<_iy5qnugu.InstalledPolicyRow>>,
          _isc.getType<List<_iuknwcy9.EsiCallLogReceipt>>,
          _isc.getType<List<_iy73o4xt.EsiRouteCount>>,
          _isc.getType<List<_ixvgfduz.MemberCharacter>>,
          _isc.getType<List<_i7ioucgl.OrderedCharacter>>,
          _isc.getType<List<_iqes4upk.OrganisationLabel>>,
          _isc.getType<List<_iqes4upk.OrganisationLabel>?>,
          _isc.getType<List<_i6rm9so5.SharingGroup>>,
          _isc.getType<Map<_igjxdexe.SharingKind, List<String>>>,
          _isc.getType<List<_ijh9oll7.SharingRule>>,
          _isc.getType<List<_im8qe4kg.SharingPolicyVersion>>,
          _isc.getType<List<_iacxd2dw.StaticDataReportFile>>,
          _isc.getType<List<_iacxd2dw.StaticDataReportFile>?>,
          _isc.getType<Map<String, int>>,
          _isc.getType<Map<String, int>?>,
          _isc.getType<List<_ird82wqr.SharingRule>>,
          _isc.getType<List<_izxpklwy.OrganisationLabel>>,
          _isc.getType<_idp9h2tz.SdeJson>,
          _isc.getType<_idp9h2tz.SdeJson?>,
        ],
        modules: const [],
        classNames: const [
          'SdeJson',
          'AccessGroup',
          'AccessGroupPage',
          'AccessMutation',
          'AccessStatus',
          'AccessSummary',
          'AffiliationSweepPhase',
          'AffiliationSweepReport',
          'GroupAccount',
          'GroupIssue',
          'GroupMatch',
          'GroupPeople',
          'GroupPerson',
          'GroupRole',
          'GroupSearch',
          'InstallNameState',
          'InstallPolicyKind',
          'InstalledPolicyPage',
          'InstalledPolicyRow',
          'InstalledPolicySelector',
          'InstalledTreeKind',
          'EsiCallLogCursor',
          'EsiCallLogReceipt',
          'EsiCallLogPage',
          'EsiRouteCount',
          'EsiRouteCountPage',
          'MemberAccountMutation',
          'MemberAccountStatus',
          'MemberAffiliation',
          'MemberCharacter',
          'MemberRosterPage',
          'MemberRosterStatus',
          'MemberState',
          'OrderedCharacter',
          'OrderedRosterPage',
          'OrderedRosterStatus',
          'OrganisationLabel',
          'RosterAccess',
          'RosterReading',
          'DependencyStatus',
          'HealthReport',
          'SharingGroup',
          'SharingGroupPage',
          'SharingKind',
          'SharingLevel',
          'SharingPolicyPage',
          'SharingPolicySave',
          'SharingPolicySource',
          'SharingPolicyVersion',
          'SharingPolicyVersions',
          'SharingRule',
          'SharingSaveOutcome',
          'AdminAnswer',
          'AdminAnswerOutcome',
          'AdminOperationAnswer',
          'AdminOperationReadState',
          'AdminOperationView',
          'BundleAnnouncementNamed',
          'BundleAnnouncementNone',
          'NoWrites',
          'PublicReason',
          'SdeAdminOperationKind',
          'SdeAdminOperationOutcome',
          'SdeBuildDiffOutcome',
          'SdeBuildState',
          'SdeBundleOutcome',
          'SdeCheckOutcome',
          'SdeImportOutcome',
          'SdeImportSource',
          'SdeSwitchKind',
          'SdeSwitchOutcome',
          'WriteRevision',
          'StaticDataCcpLatest',
          'StaticDataChangeReport',
          'StaticDataCheckStatus',
          'StaticDataDiffStatus',
          'StaticDataImportStatus',
          'StaticDataReportChanges',
          'StaticDataReportFile',
          'StaticDataReportFileStatus',
          'StaticDataReportOutcome',
          'StaticDataStatus',
          'StaticDataStatusUnavailable',
          'StaticDataSwitchStatus',
        ],
      );

  static String? getClassNameFromObjectJson(dynamic data) =>
      _isc.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(dynamic data, [Type? t]) {
    t ??= T;
    final rawDataClassName = _isc.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _isc.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _ikbotfaf.AccessGroup) {
      return _ikbotfaf.AccessGroup.fromJson(data) as T;
    }
    if (t == _iip08w1f.AccessGroupPage) {
      return _iip08w1f.AccessGroupPage.fromJson(data) as T;
    }
    if (t == _i78tv8xp.AccessMutation) {
      return _i78tv8xp.AccessMutation.fromJson(data) as T;
    }
    if (t == _ibx5r530.AccessStatus) {
      return _ibx5r530.AccessStatus.fromJson(data) as T;
    }
    if (t == _is7ocexd.AccessSummary) {
      return _is7ocexd.AccessSummary.fromJson(data) as T;
    }
    if (t == _i2nhbfac.AffiliationSweepPhase) {
      return _i2nhbfac.AffiliationSweepPhase.fromJson(data) as T;
    }
    if (t == _ip5mzj1b.AffiliationSweepReport) {
      return _ip5mzj1b.AffiliationSweepReport.fromJson(data) as T;
    }
    if (t == _iszpfbxw.GroupAccount) {
      return _iszpfbxw.GroupAccount.fromJson(data) as T;
    }
    if (t == _ija2029b.GroupIssue) {
      return _ija2029b.GroupIssue.fromJson(data) as T;
    }
    if (t == _iqyf05dr.GroupMatch) {
      return _iqyf05dr.GroupMatch.fromJson(data) as T;
    }
    if (t == _i4vz47vb.GroupPeople) {
      return _i4vz47vb.GroupPeople.fromJson(data) as T;
    }
    if (t == _iktvle3r.GroupPerson) {
      return _iktvle3r.GroupPerson.fromJson(data) as T;
    }
    if (t == _ixupbf8f.GroupRole) {
      return _ixupbf8f.GroupRole.fromJson(data) as T;
    }
    if (t == _i0hcgnlz.GroupSearch) {
      return _i0hcgnlz.GroupSearch.fromJson(data) as T;
    }
    if (t == _ihre4y6x.InstallNameState) {
      return _ihre4y6x.InstallNameState.fromJson(data) as T;
    }
    if (t == _i6plhi8v.InstallPolicyKind) {
      return _i6plhi8v.InstallPolicyKind.fromJson(data) as T;
    }
    if (t == _ihow3ceo.InstalledPolicyPage) {
      return _ihow3ceo.InstalledPolicyPage.fromJson(data) as T;
    }
    if (t == _iy5qnugu.InstalledPolicyRow) {
      return _iy5qnugu.InstalledPolicyRow.fromJson(data) as T;
    }
    if (t == _iupic5us.InstalledPolicySelector) {
      return _iupic5us.InstalledPolicySelector.fromJson(data) as T;
    }
    if (t == _iao2amgy.InstalledTreeKind) {
      return _iao2amgy.InstalledTreeKind.fromJson(data) as T;
    }
    if (t == _iqs4md3s.EsiCallLogCursor) {
      return _iqs4md3s.EsiCallLogCursor.fromJson(data) as T;
    }
    if (t == _iuknwcy9.EsiCallLogReceipt) {
      return _iuknwcy9.EsiCallLogReceipt.fromJson(data) as T;
    }
    if (t == _iiojdgzp.EsiCallLogPage) {
      return _iiojdgzp.EsiCallLogPage.fromJson(data) as T;
    }
    if (t == _iy73o4xt.EsiRouteCount) {
      return _iy73o4xt.EsiRouteCount.fromJson(data) as T;
    }
    if (t == _ikoz4zoy.EsiRouteCountPage) {
      return _ikoz4zoy.EsiRouteCountPage.fromJson(data) as T;
    }
    if (t == _i59p56h3.MemberAccountMutation) {
      return _i59p56h3.MemberAccountMutation.fromJson(data) as T;
    }
    if (t == _imvcpcvn.MemberAccountStatus) {
      return _imvcpcvn.MemberAccountStatus.fromJson(data) as T;
    }
    if (t == _iksgacqv.MemberAffiliation) {
      return _iksgacqv.MemberAffiliation.fromJson(data) as T;
    }
    if (t == _ixvgfduz.MemberCharacter) {
      return _ixvgfduz.MemberCharacter.fromJson(data) as T;
    }
    if (t == _if1eutsr.MemberRosterPage) {
      return _if1eutsr.MemberRosterPage.fromJson(data) as T;
    }
    if (t == _il40m74f.MemberRosterStatus) {
      return _il40m74f.MemberRosterStatus.fromJson(data) as T;
    }
    if (t == _igipkeh7.MemberState) {
      return _igipkeh7.MemberState.fromJson(data) as T;
    }
    if (t == _i7ioucgl.OrderedCharacter) {
      return _i7ioucgl.OrderedCharacter.fromJson(data) as T;
    }
    if (t == _ijjgmgbu.OrderedRosterPage) {
      return _ijjgmgbu.OrderedRosterPage.fromJson(data) as T;
    }
    if (t == _ivdk79l1.OrderedRosterStatus) {
      return _ivdk79l1.OrderedRosterStatus.fromJson(data) as T;
    }
    if (t == _iqes4upk.OrganisationLabel) {
      return _iqes4upk.OrganisationLabel.fromJson(data) as T;
    }
    if (t == _ik0l3spy.RosterAccess) {
      return _ik0l3spy.RosterAccess.fromJson(data) as T;
    }
    if (t == _i1aan681.RosterReading) {
      return _i1aan681.RosterReading.fromJson(data) as T;
    }
    if (t == _iztepymd.DependencyStatus) {
      return _iztepymd.DependencyStatus.fromJson(data) as T;
    }
    if (t == _if75m2mz.HealthReport) {
      return _if75m2mz.HealthReport.fromJson(data) as T;
    }
    if (t == _i6rm9so5.SharingGroup) {
      return _i6rm9so5.SharingGroup.fromJson(data) as T;
    }
    if (t == _imed2386.SharingGroupPage) {
      return _imed2386.SharingGroupPage.fromJson(data) as T;
    }
    if (t == _igjxdexe.SharingKind) {
      return _igjxdexe.SharingKind.fromJson(data) as T;
    }
    if (t == _i1oz15tl.SharingLevel) {
      return _i1oz15tl.SharingLevel.fromJson(data) as T;
    }
    if (t == _izt4iv4x.SharingPolicyPage) {
      return _izt4iv4x.SharingPolicyPage.fromJson(data) as T;
    }
    if (t == _irm20h39.SharingPolicySave) {
      return _irm20h39.SharingPolicySave.fromJson(data) as T;
    }
    if (t == _ifv5ckrk.SharingPolicySource) {
      return _ifv5ckrk.SharingPolicySource.fromJson(data) as T;
    }
    if (t == _im8qe4kg.SharingPolicyVersion) {
      return _im8qe4kg.SharingPolicyVersion.fromJson(data) as T;
    }
    if (t == _ibornvn3.SharingPolicyVersions) {
      return _ibornvn3.SharingPolicyVersions.fromJson(data) as T;
    }
    if (t == _ijh9oll7.SharingRule) {
      return _ijh9oll7.SharingRule.fromJson(data) as T;
    }
    if (t == _ic9ej3uy.SharingSaveOutcome) {
      return _ic9ej3uy.SharingSaveOutcome.fromJson(data) as T;
    }
    if (t == _iyccfpu2.AdminAnswer) {
      return _iyccfpu2.AdminAnswer.fromJson(data) as T;
    }
    if (t == _i6gkafob.AdminAnswerOutcome) {
      return _i6gkafob.AdminAnswerOutcome.fromJson(data) as T;
    }
    if (t == _i7odid2e.AdminOperationAnswer) {
      return _i7odid2e.AdminOperationAnswer.fromJson(data) as T;
    }
    if (t == _ibihcb51.AdminOperationReadState) {
      return _ibihcb51.AdminOperationReadState.fromJson(data) as T;
    }
    if (t == _iduf9i0n.AdminOperationView) {
      return _iduf9i0n.AdminOperationView.fromJson(data) as T;
    }
    if (t == _iothyv29.BundleAnnouncementNamed) {
      return _iothyv29.BundleAnnouncementNamed.fromJson(data) as T;
    }
    if (t == _iothyv29.BundleAnnouncementNone) {
      return _iothyv29.BundleAnnouncementNone.fromJson(data) as T;
    }
    if (t == _iotz1o7l.NoWrites) {
      return _iotz1o7l.NoWrites.fromJson(data) as T;
    }
    if (t == _i0rvs1mg.PublicReason) {
      return _i0rvs1mg.PublicReason.fromJson(data) as T;
    }
    if (t == _ix7ishv7.SdeAdminOperationKind) {
      return _ix7ishv7.SdeAdminOperationKind.fromJson(data) as T;
    }
    if (t == _iowegcqg.SdeAdminOperationOutcome) {
      return _iowegcqg.SdeAdminOperationOutcome.fromJson(data) as T;
    }
    if (t == _iby3hddy.SdeBuildDiffOutcome) {
      return _iby3hddy.SdeBuildDiffOutcome.fromJson(data) as T;
    }
    if (t == _isyk7irp.SdeBuildState) {
      return _isyk7irp.SdeBuildState.fromJson(data) as T;
    }
    if (t == _iquqzrxf.SdeBundleOutcome) {
      return _iquqzrxf.SdeBundleOutcome.fromJson(data) as T;
    }
    if (t == _illgk9kj.SdeCheckOutcome) {
      return _illgk9kj.SdeCheckOutcome.fromJson(data) as T;
    }
    if (t == _is3f4xcr.SdeImportOutcome) {
      return _is3f4xcr.SdeImportOutcome.fromJson(data) as T;
    }
    if (t == _ice2slzs.SdeImportSource) {
      return _ice2slzs.SdeImportSource.fromJson(data) as T;
    }
    if (t == _iqktcwf1.SdeSwitchKind) {
      return _iqktcwf1.SdeSwitchKind.fromJson(data) as T;
    }
    if (t == _icb88h1v.SdeSwitchOutcome) {
      return _icb88h1v.SdeSwitchOutcome.fromJson(data) as T;
    }
    if (t == _iotz1o7l.WriteRevision) {
      return _iotz1o7l.WriteRevision.fromJson(data) as T;
    }
    if (t == _imfnodj2.StaticDataCcpLatest) {
      return _imfnodj2.StaticDataCcpLatest.fromJson(data) as T;
    }
    if (t == _icn4k5zk.StaticDataChangeReport) {
      return _icn4k5zk.StaticDataChangeReport.fromJson(data) as T;
    }
    if (t == _i58p74ek.StaticDataCheckStatus) {
      return _i58p74ek.StaticDataCheckStatus.fromJson(data) as T;
    }
    if (t == _ivtfyb9n.StaticDataDiffStatus) {
      return _ivtfyb9n.StaticDataDiffStatus.fromJson(data) as T;
    }
    if (t == _igmz1uai.StaticDataImportStatus) {
      return _igmz1uai.StaticDataImportStatus.fromJson(data) as T;
    }
    if (t == _i6y7rcpz.StaticDataReportChanges) {
      return _i6y7rcpz.StaticDataReportChanges.fromJson(data) as T;
    }
    if (t == _iacxd2dw.StaticDataReportFile) {
      return _iacxd2dw.StaticDataReportFile.fromJson(data) as T;
    }
    if (t == _ijjljno5.StaticDataReportFileStatus) {
      return _ijjljno5.StaticDataReportFileStatus.fromJson(data) as T;
    }
    if (t == _iixf2rnc.StaticDataReportOutcome) {
      return _iixf2rnc.StaticDataReportOutcome.fromJson(data) as T;
    }
    if (t == _i4ollqgk.StaticDataStatus) {
      return _i4ollqgk.StaticDataStatus.fromJson(data) as T;
    }
    if (t == _ixbsr0c1.StaticDataStatusUnavailable) {
      return _ixbsr0c1.StaticDataStatusUnavailable.fromJson(data) as T;
    }
    if (t == _iidkva5e.StaticDataSwitchStatus) {
      return _iidkva5e.StaticDataSwitchStatus.fromJson(data) as T;
    }
    if (t == _isc.getType<_ikbotfaf.AccessGroup?>()) {
      return (data != null ? _ikbotfaf.AccessGroup.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iip08w1f.AccessGroupPage?>()) {
      return (data != null ? _iip08w1f.AccessGroupPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i78tv8xp.AccessMutation?>()) {
      return (data != null ? _i78tv8xp.AccessMutation.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ibx5r530.AccessStatus?>()) {
      return (data != null ? _ibx5r530.AccessStatus.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_is7ocexd.AccessSummary?>()) {
      return (data != null ? _is7ocexd.AccessSummary.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i2nhbfac.AffiliationSweepPhase?>()) {
      return (data != null
              ? _i2nhbfac.AffiliationSweepPhase.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ip5mzj1b.AffiliationSweepReport?>()) {
      return (data != null
              ? _ip5mzj1b.AffiliationSweepReport.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iszpfbxw.GroupAccount?>()) {
      return (data != null ? _iszpfbxw.GroupAccount.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ija2029b.GroupIssue?>()) {
      return (data != null ? _ija2029b.GroupIssue.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iqyf05dr.GroupMatch?>()) {
      return (data != null ? _iqyf05dr.GroupMatch.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i4vz47vb.GroupPeople?>()) {
      return (data != null ? _i4vz47vb.GroupPeople.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_iktvle3r.GroupPerson?>()) {
      return (data != null ? _iktvle3r.GroupPerson.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ixupbf8f.GroupRole?>()) {
      return (data != null ? _ixupbf8f.GroupRole.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i0hcgnlz.GroupSearch?>()) {
      return (data != null ? _i0hcgnlz.GroupSearch.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ihre4y6x.InstallNameState?>()) {
      return (data != null ? _ihre4y6x.InstallNameState.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i6plhi8v.InstallPolicyKind?>()) {
      return (data != null ? _i6plhi8v.InstallPolicyKind.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ihow3ceo.InstalledPolicyPage?>()) {
      return (data != null
              ? _ihow3ceo.InstalledPolicyPage.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iy5qnugu.InstalledPolicyRow?>()) {
      return (data != null ? _iy5qnugu.InstalledPolicyRow.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iupic5us.InstalledPolicySelector?>()) {
      return (data != null
              ? _iupic5us.InstalledPolicySelector.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iao2amgy.InstalledTreeKind?>()) {
      return (data != null ? _iao2amgy.InstalledTreeKind.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iqs4md3s.EsiCallLogCursor?>()) {
      return (data != null ? _iqs4md3s.EsiCallLogCursor.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iuknwcy9.EsiCallLogReceipt?>()) {
      return (data != null ? _iuknwcy9.EsiCallLogReceipt.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iiojdgzp.EsiCallLogPage?>()) {
      return (data != null ? _iiojdgzp.EsiCallLogPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iy73o4xt.EsiRouteCount?>()) {
      return (data != null ? _iy73o4xt.EsiRouteCount.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ikoz4zoy.EsiRouteCountPage?>()) {
      return (data != null ? _ikoz4zoy.EsiRouteCountPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i59p56h3.MemberAccountMutation?>()) {
      return (data != null
              ? _i59p56h3.MemberAccountMutation.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_imvcpcvn.MemberAccountStatus?>()) {
      return (data != null
              ? _imvcpcvn.MemberAccountStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iksgacqv.MemberAffiliation?>()) {
      return (data != null ? _iksgacqv.MemberAffiliation.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ixvgfduz.MemberCharacter?>()) {
      return (data != null ? _ixvgfduz.MemberCharacter.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_if1eutsr.MemberRosterPage?>()) {
      return (data != null ? _if1eutsr.MemberRosterPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_il40m74f.MemberRosterStatus?>()) {
      return (data != null ? _il40m74f.MemberRosterStatus.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_igipkeh7.MemberState?>()) {
      return (data != null ? _igipkeh7.MemberState.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i7ioucgl.OrderedCharacter?>()) {
      return (data != null ? _i7ioucgl.OrderedCharacter.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ijjgmgbu.OrderedRosterPage?>()) {
      return (data != null ? _ijjgmgbu.OrderedRosterPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ivdk79l1.OrderedRosterStatus?>()) {
      return (data != null
              ? _ivdk79l1.OrderedRosterStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iqes4upk.OrganisationLabel?>()) {
      return (data != null ? _iqes4upk.OrganisationLabel.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ik0l3spy.RosterAccess?>()) {
      return (data != null ? _ik0l3spy.RosterAccess.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i1aan681.RosterReading?>()) {
      return (data != null ? _i1aan681.RosterReading.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iztepymd.DependencyStatus?>()) {
      return (data != null ? _iztepymd.DependencyStatus.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_if75m2mz.HealthReport?>()) {
      return (data != null ? _if75m2mz.HealthReport.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i6rm9so5.SharingGroup?>()) {
      return (data != null ? _i6rm9so5.SharingGroup.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_imed2386.SharingGroupPage?>()) {
      return (data != null ? _imed2386.SharingGroupPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_igjxdexe.SharingKind?>()) {
      return (data != null ? _igjxdexe.SharingKind.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i1oz15tl.SharingLevel?>()) {
      return (data != null ? _i1oz15tl.SharingLevel.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_izt4iv4x.SharingPolicyPage?>()) {
      return (data != null ? _izt4iv4x.SharingPolicyPage.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_irm20h39.SharingPolicySave?>()) {
      return (data != null ? _irm20h39.SharingPolicySave.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ifv5ckrk.SharingPolicySource?>()) {
      return (data != null
              ? _ifv5ckrk.SharingPolicySource.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_im8qe4kg.SharingPolicyVersion?>()) {
      return (data != null
              ? _im8qe4kg.SharingPolicyVersion.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ibornvn3.SharingPolicyVersions?>()) {
      return (data != null
              ? _ibornvn3.SharingPolicyVersions.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ijh9oll7.SharingRule?>()) {
      return (data != null ? _ijh9oll7.SharingRule.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ic9ej3uy.SharingSaveOutcome?>()) {
      return (data != null ? _ic9ej3uy.SharingSaveOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iyccfpu2.AdminAnswer?>()) {
      return (data != null ? _iyccfpu2.AdminAnswer.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i6gkafob.AdminAnswerOutcome?>()) {
      return (data != null ? _i6gkafob.AdminAnswerOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_i7odid2e.AdminOperationAnswer?>()) {
      return (data != null
              ? _i7odid2e.AdminOperationAnswer.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ibihcb51.AdminOperationReadState?>()) {
      return (data != null
              ? _ibihcb51.AdminOperationReadState.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iduf9i0n.AdminOperationView?>()) {
      return (data != null ? _iduf9i0n.AdminOperationView.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iothyv29.BundleAnnouncementNamed?>()) {
      return (data != null
              ? _iothyv29.BundleAnnouncementNamed.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iothyv29.BundleAnnouncementNone?>()) {
      return (data != null
              ? _iothyv29.BundleAnnouncementNone.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iotz1o7l.NoWrites?>()) {
      return (data != null ? _iotz1o7l.NoWrites.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_i0rvs1mg.PublicReason?>()) {
      return (data != null ? _i0rvs1mg.PublicReason.fromJson(data) : null) as T;
    }
    if (t == _isc.getType<_ix7ishv7.SdeAdminOperationKind?>()) {
      return (data != null
              ? _ix7ishv7.SdeAdminOperationKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iowegcqg.SdeAdminOperationOutcome?>()) {
      return (data != null
              ? _iowegcqg.SdeAdminOperationOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iby3hddy.SdeBuildDiffOutcome?>()) {
      return (data != null
              ? _iby3hddy.SdeBuildDiffOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_isyk7irp.SdeBuildState?>()) {
      return (data != null ? _isyk7irp.SdeBuildState.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iquqzrxf.SdeBundleOutcome?>()) {
      return (data != null ? _iquqzrxf.SdeBundleOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_illgk9kj.SdeCheckOutcome?>()) {
      return (data != null ? _illgk9kj.SdeCheckOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_is3f4xcr.SdeImportOutcome?>()) {
      return (data != null ? _is3f4xcr.SdeImportOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ice2slzs.SdeImportSource?>()) {
      return (data != null ? _ice2slzs.SdeImportSource.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iqktcwf1.SdeSwitchKind?>()) {
      return (data != null ? _iqktcwf1.SdeSwitchKind.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_icb88h1v.SdeSwitchOutcome?>()) {
      return (data != null ? _icb88h1v.SdeSwitchOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_iotz1o7l.WriteRevision?>()) {
      return (data != null ? _iotz1o7l.WriteRevision.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_imfnodj2.StaticDataCcpLatest?>()) {
      return (data != null
              ? _imfnodj2.StaticDataCcpLatest.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_icn4k5zk.StaticDataChangeReport?>()) {
      return (data != null
              ? _icn4k5zk.StaticDataChangeReport.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_i58p74ek.StaticDataCheckStatus?>()) {
      return (data != null
              ? _i58p74ek.StaticDataCheckStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ivtfyb9n.StaticDataDiffStatus?>()) {
      return (data != null
              ? _ivtfyb9n.StaticDataDiffStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_igmz1uai.StaticDataImportStatus?>()) {
      return (data != null
              ? _igmz1uai.StaticDataImportStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_i6y7rcpz.StaticDataReportChanges?>()) {
      return (data != null
              ? _i6y7rcpz.StaticDataReportChanges.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iacxd2dw.StaticDataReportFile?>()) {
      return (data != null
              ? _iacxd2dw.StaticDataReportFile.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_ijjljno5.StaticDataReportFileStatus?>()) {
      return (data != null
              ? _ijjljno5.StaticDataReportFileStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iixf2rnc.StaticDataReportOutcome?>()) {
      return (data != null
              ? _iixf2rnc.StaticDataReportOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_i4ollqgk.StaticDataStatus?>()) {
      return (data != null ? _i4ollqgk.StaticDataStatus.fromJson(data) : null)
          as T;
    }
    if (t == _isc.getType<_ixbsr0c1.StaticDataStatusUnavailable?>()) {
      return (data != null
              ? _ixbsr0c1.StaticDataStatusUnavailable.fromJson(data)
              : null)
          as T;
    }
    if (t == _isc.getType<_iidkva5e.StaticDataSwitchStatus?>()) {
      return (data != null
              ? _iidkva5e.StaticDataSwitchStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    if (t == _isc.getType<List<String>?>()) {
      return (data != null
              ? (data as List).map((e) => deserialize<String>(e)).toList()
              : null)
          as T;
    }
    if (t == List<_ikbotfaf.AccessGroup>) {
      return (data as List)
              .map((e) => deserialize<_ikbotfaf.AccessGroup>(e))
              .toList()
          as T;
    }
    if (t == List<_iktvle3r.GroupPerson>) {
      return (data as List)
              .map((e) => deserialize<_iktvle3r.GroupPerson>(e))
              .toList()
          as T;
    }
    if (t == List<_iqyf05dr.GroupMatch>) {
      return (data as List)
              .map((e) => deserialize<_iqyf05dr.GroupMatch>(e))
              .toList()
          as T;
    }
    if (t == List<_iy5qnugu.InstalledPolicyRow>) {
      return (data as List)
              .map((e) => deserialize<_iy5qnugu.InstalledPolicyRow>(e))
              .toList()
          as T;
    }
    if (t == List<_iuknwcy9.EsiCallLogReceipt>) {
      return (data as List)
              .map((e) => deserialize<_iuknwcy9.EsiCallLogReceipt>(e))
              .toList()
          as T;
    }
    if (t == List<_iy73o4xt.EsiRouteCount>) {
      return (data as List)
              .map((e) => deserialize<_iy73o4xt.EsiRouteCount>(e))
              .toList()
          as T;
    }
    if (t == List<_ixvgfduz.MemberCharacter>) {
      return (data as List)
              .map((e) => deserialize<_ixvgfduz.MemberCharacter>(e))
              .toList()
          as T;
    }
    if (t == List<_i7ioucgl.OrderedCharacter>) {
      return (data as List)
              .map((e) => deserialize<_i7ioucgl.OrderedCharacter>(e))
              .toList()
          as T;
    }
    if (t == List<_iqes4upk.OrganisationLabel>) {
      return (data as List)
              .map((e) => deserialize<_iqes4upk.OrganisationLabel>(e))
              .toList()
          as T;
    }
    if (t == _isc.getType<List<_iqes4upk.OrganisationLabel>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iqes4upk.OrganisationLabel>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == List<_i6rm9so5.SharingGroup>) {
      return (data as List)
              .map((e) => deserialize<_i6rm9so5.SharingGroup>(e))
              .toList()
          as T;
    }
    if (t == Map<_igjxdexe.SharingKind, List<String>>) {
      return Map.fromEntries(
        (data as List).map(
          (e) => MapEntry(
            deserialize<_igjxdexe.SharingKind>(e['k']),
            deserialize<List<String>>(e['v']),
          ),
        ),
      ) as T;
    }
    if (t == List<_ijh9oll7.SharingRule>) {
      return (data as List)
              .map((e) => deserialize<_ijh9oll7.SharingRule>(e))
              .toList()
          as T;
    }
    if (t == List<_im8qe4kg.SharingPolicyVersion>) {
      return (data as List)
              .map((e) => deserialize<_im8qe4kg.SharingPolicyVersion>(e))
              .toList()
          as T;
    }
    if (t == List<_iacxd2dw.StaticDataReportFile>) {
      return (data as List)
              .map((e) => deserialize<_iacxd2dw.StaticDataReportFile>(e))
              .toList()
          as T;
    }
    if (t == _isc.getType<List<_iacxd2dw.StaticDataReportFile>?>()) {
      return (data != null
              ? (data as List)
                    .map((e) => deserialize<_iacxd2dw.StaticDataReportFile>(e))
                    .toList()
              : null)
          as T;
    }
    if (t == Map<String, int>) {
      return (data as Map).map(
        (k, v) => MapEntry(deserialize<String>(k), deserialize<int>(v)),
      ) as T;
    }
    if (t == _isc.getType<Map<String, int>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) =>
                      MapEntry(deserialize<String>(k), deserialize<int>(v)),
                )
              : null)
          as T;
    }
    if (t == List<_ird82wqr.SharingRule>) {
      return (data as List)
              .map((e) => deserialize<_ird82wqr.SharingRule>(e))
              .toList()
          as T;
    }
    if (t == List<_izxpklwy.OrganisationLabel>) {
      return (data as List)
              .map((e) => deserialize<_izxpklwy.OrganisationLabel>(e))
              .toList()
          as T;
    }
    if (t == _idp9h2tz.SdeJson) {
      return _idp9h2tz.SdeJson.fromJson(data) as T;
    }
    if (t == _isc.getType<_idp9h2tz.SdeJson?>()) {
      return (data != null ? _idp9h2tz.SdeJson.fromJson(data) : null) as T;
    }
    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _idp9h2tz.SdeJson => 'SdeJson',
      _ikbotfaf.AccessGroup => 'AccessGroup',
      _iip08w1f.AccessGroupPage => 'AccessGroupPage',
      _i78tv8xp.AccessMutation => 'AccessMutation',
      _ibx5r530.AccessStatus => 'AccessStatus',
      _is7ocexd.AccessSummary => 'AccessSummary',
      _i2nhbfac.AffiliationSweepPhase => 'AffiliationSweepPhase',
      _ip5mzj1b.AffiliationSweepReport => 'AffiliationSweepReport',
      _iszpfbxw.GroupAccount => 'GroupAccount',
      _ija2029b.GroupIssue => 'GroupIssue',
      _iqyf05dr.GroupMatch => 'GroupMatch',
      _i4vz47vb.GroupPeople => 'GroupPeople',
      _iktvle3r.GroupPerson => 'GroupPerson',
      _ixupbf8f.GroupRole => 'GroupRole',
      _i0hcgnlz.GroupSearch => 'GroupSearch',
      _ihre4y6x.InstallNameState => 'InstallNameState',
      _i6plhi8v.InstallPolicyKind => 'InstallPolicyKind',
      _ihow3ceo.InstalledPolicyPage => 'InstalledPolicyPage',
      _iy5qnugu.InstalledPolicyRow => 'InstalledPolicyRow',
      _iupic5us.InstalledPolicySelector => 'InstalledPolicySelector',
      _iao2amgy.InstalledTreeKind => 'InstalledTreeKind',
      _iqs4md3s.EsiCallLogCursor => 'EsiCallLogCursor',
      _iuknwcy9.EsiCallLogReceipt => 'EsiCallLogReceipt',
      _iiojdgzp.EsiCallLogPage => 'EsiCallLogPage',
      _iy73o4xt.EsiRouteCount => 'EsiRouteCount',
      _ikoz4zoy.EsiRouteCountPage => 'EsiRouteCountPage',
      _i59p56h3.MemberAccountMutation => 'MemberAccountMutation',
      _imvcpcvn.MemberAccountStatus => 'MemberAccountStatus',
      _iksgacqv.MemberAffiliation => 'MemberAffiliation',
      _ixvgfduz.MemberCharacter => 'MemberCharacter',
      _if1eutsr.MemberRosterPage => 'MemberRosterPage',
      _il40m74f.MemberRosterStatus => 'MemberRosterStatus',
      _igipkeh7.MemberState => 'MemberState',
      _i7ioucgl.OrderedCharacter => 'OrderedCharacter',
      _ijjgmgbu.OrderedRosterPage => 'OrderedRosterPage',
      _ivdk79l1.OrderedRosterStatus => 'OrderedRosterStatus',
      _iqes4upk.OrganisationLabel => 'OrganisationLabel',
      _ik0l3spy.RosterAccess => 'RosterAccess',
      _i1aan681.RosterReading => 'RosterReading',
      _iztepymd.DependencyStatus => 'DependencyStatus',
      _if75m2mz.HealthReport => 'HealthReport',
      _i6rm9so5.SharingGroup => 'SharingGroup',
      _imed2386.SharingGroupPage => 'SharingGroupPage',
      _igjxdexe.SharingKind => 'SharingKind',
      _i1oz15tl.SharingLevel => 'SharingLevel',
      _izt4iv4x.SharingPolicyPage => 'SharingPolicyPage',
      _irm20h39.SharingPolicySave => 'SharingPolicySave',
      _ifv5ckrk.SharingPolicySource => 'SharingPolicySource',
      _im8qe4kg.SharingPolicyVersion => 'SharingPolicyVersion',
      _ibornvn3.SharingPolicyVersions => 'SharingPolicyVersions',
      _ijh9oll7.SharingRule => 'SharingRule',
      _ic9ej3uy.SharingSaveOutcome => 'SharingSaveOutcome',
      _iyccfpu2.AdminAnswer => 'AdminAnswer',
      _i6gkafob.AdminAnswerOutcome => 'AdminAnswerOutcome',
      _i7odid2e.AdminOperationAnswer => 'AdminOperationAnswer',
      _ibihcb51.AdminOperationReadState => 'AdminOperationReadState',
      _iduf9i0n.AdminOperationView => 'AdminOperationView',
      _iothyv29.BundleAnnouncementNamed => 'BundleAnnouncementNamed',
      _iothyv29.BundleAnnouncementNone => 'BundleAnnouncementNone',
      _iotz1o7l.NoWrites => 'NoWrites',
      _i0rvs1mg.PublicReason => 'PublicReason',
      _ix7ishv7.SdeAdminOperationKind => 'SdeAdminOperationKind',
      _iowegcqg.SdeAdminOperationOutcome => 'SdeAdminOperationOutcome',
      _iby3hddy.SdeBuildDiffOutcome => 'SdeBuildDiffOutcome',
      _isyk7irp.SdeBuildState => 'SdeBuildState',
      _iquqzrxf.SdeBundleOutcome => 'SdeBundleOutcome',
      _illgk9kj.SdeCheckOutcome => 'SdeCheckOutcome',
      _is3f4xcr.SdeImportOutcome => 'SdeImportOutcome',
      _ice2slzs.SdeImportSource => 'SdeImportSource',
      _iqktcwf1.SdeSwitchKind => 'SdeSwitchKind',
      _icb88h1v.SdeSwitchOutcome => 'SdeSwitchOutcome',
      _iotz1o7l.WriteRevision => 'WriteRevision',
      _imfnodj2.StaticDataCcpLatest => 'StaticDataCcpLatest',
      _icn4k5zk.StaticDataChangeReport => 'StaticDataChangeReport',
      _i58p74ek.StaticDataCheckStatus => 'StaticDataCheckStatus',
      _ivtfyb9n.StaticDataDiffStatus => 'StaticDataDiffStatus',
      _igmz1uai.StaticDataImportStatus => 'StaticDataImportStatus',
      _i6y7rcpz.StaticDataReportChanges => 'StaticDataReportChanges',
      _iacxd2dw.StaticDataReportFile => 'StaticDataReportFile',
      _ijjljno5.StaticDataReportFileStatus => 'StaticDataReportFileStatus',
      _iixf2rnc.StaticDataReportOutcome => 'StaticDataReportOutcome',
      _i4ollqgk.StaticDataStatus => 'StaticDataStatus',
      _ixbsr0c1.StaticDataStatusUnavailable => 'StaticDataStatusUnavailable',
      _iidkva5e.StaticDataSwitchStatus => 'StaticDataSwitchStatus',
      _ => null,
    };
  }

  @override
  String? getClassNameForObject(Object? data) {
    String? className = super.getClassNameForObject(data);
    if (className != null) return className;

    if (data is Map<String, dynamic> && data['__className__'] is String) {
      return (data['__className__'] as String).replaceFirst('kaname.', '');
    }

    switch (data) {
      case _idp9h2tz.SdeJson():
        return 'SdeJson';
      case _ikbotfaf.AccessGroup():
        return 'AccessGroup';
      case _iip08w1f.AccessGroupPage():
        return 'AccessGroupPage';
      case _i78tv8xp.AccessMutation():
        return 'AccessMutation';
      case _ibx5r530.AccessStatus():
        return 'AccessStatus';
      case _is7ocexd.AccessSummary():
        return 'AccessSummary';
      case _i2nhbfac.AffiliationSweepPhase():
        return 'AffiliationSweepPhase';
      case _ip5mzj1b.AffiliationSweepReport():
        return 'AffiliationSweepReport';
      case _iszpfbxw.GroupAccount():
        return 'GroupAccount';
      case _ija2029b.GroupIssue():
        return 'GroupIssue';
      case _iqyf05dr.GroupMatch():
        return 'GroupMatch';
      case _i4vz47vb.GroupPeople():
        return 'GroupPeople';
      case _iktvle3r.GroupPerson():
        return 'GroupPerson';
      case _ixupbf8f.GroupRole():
        return 'GroupRole';
      case _i0hcgnlz.GroupSearch():
        return 'GroupSearch';
      case _ihre4y6x.InstallNameState():
        return 'InstallNameState';
      case _i6plhi8v.InstallPolicyKind():
        return 'InstallPolicyKind';
      case _ihow3ceo.InstalledPolicyPage():
        return 'InstalledPolicyPage';
      case _iy5qnugu.InstalledPolicyRow():
        return 'InstalledPolicyRow';
      case _iupic5us.InstalledPolicySelector():
        return 'InstalledPolicySelector';
      case _iao2amgy.InstalledTreeKind():
        return 'InstalledTreeKind';
      case _iqs4md3s.EsiCallLogCursor():
        return 'EsiCallLogCursor';
      case _iuknwcy9.EsiCallLogReceipt():
        return 'EsiCallLogReceipt';
      case _iiojdgzp.EsiCallLogPage():
        return 'EsiCallLogPage';
      case _iy73o4xt.EsiRouteCount():
        return 'EsiRouteCount';
      case _ikoz4zoy.EsiRouteCountPage():
        return 'EsiRouteCountPage';
      case _i59p56h3.MemberAccountMutation():
        return 'MemberAccountMutation';
      case _imvcpcvn.MemberAccountStatus():
        return 'MemberAccountStatus';
      case _iksgacqv.MemberAffiliation():
        return 'MemberAffiliation';
      case _ixvgfduz.MemberCharacter():
        return 'MemberCharacter';
      case _if1eutsr.MemberRosterPage():
        return 'MemberRosterPage';
      case _il40m74f.MemberRosterStatus():
        return 'MemberRosterStatus';
      case _igipkeh7.MemberState():
        return 'MemberState';
      case _i7ioucgl.OrderedCharacter():
        return 'OrderedCharacter';
      case _ijjgmgbu.OrderedRosterPage():
        return 'OrderedRosterPage';
      case _ivdk79l1.OrderedRosterStatus():
        return 'OrderedRosterStatus';
      case _iqes4upk.OrganisationLabel():
        return 'OrganisationLabel';
      case _ik0l3spy.RosterAccess():
        return 'RosterAccess';
      case _i1aan681.RosterReading():
        return 'RosterReading';
      case _iztepymd.DependencyStatus():
        return 'DependencyStatus';
      case _if75m2mz.HealthReport():
        return 'HealthReport';
      case _i6rm9so5.SharingGroup():
        return 'SharingGroup';
      case _imed2386.SharingGroupPage():
        return 'SharingGroupPage';
      case _igjxdexe.SharingKind():
        return 'SharingKind';
      case _i1oz15tl.SharingLevel():
        return 'SharingLevel';
      case _izt4iv4x.SharingPolicyPage():
        return 'SharingPolicyPage';
      case _irm20h39.SharingPolicySave():
        return 'SharingPolicySave';
      case _ifv5ckrk.SharingPolicySource():
        return 'SharingPolicySource';
      case _im8qe4kg.SharingPolicyVersion():
        return 'SharingPolicyVersion';
      case _ibornvn3.SharingPolicyVersions():
        return 'SharingPolicyVersions';
      case _ijh9oll7.SharingRule():
        return 'SharingRule';
      case _ic9ej3uy.SharingSaveOutcome():
        return 'SharingSaveOutcome';
      case _iyccfpu2.AdminAnswer():
        return 'AdminAnswer';
      case _i6gkafob.AdminAnswerOutcome():
        return 'AdminAnswerOutcome';
      case _i7odid2e.AdminOperationAnswer():
        return 'AdminOperationAnswer';
      case _ibihcb51.AdminOperationReadState():
        return 'AdminOperationReadState';
      case _iduf9i0n.AdminOperationView():
        return 'AdminOperationView';
      case _iothyv29.BundleAnnouncementNamed():
        return 'BundleAnnouncementNamed';
      case _iothyv29.BundleAnnouncementNone():
        return 'BundleAnnouncementNone';
      case _iotz1o7l.NoWrites():
        return 'NoWrites';
      case _i0rvs1mg.PublicReason():
        return 'PublicReason';
      case _ix7ishv7.SdeAdminOperationKind():
        return 'SdeAdminOperationKind';
      case _iowegcqg.SdeAdminOperationOutcome():
        return 'SdeAdminOperationOutcome';
      case _iby3hddy.SdeBuildDiffOutcome():
        return 'SdeBuildDiffOutcome';
      case _isyk7irp.SdeBuildState():
        return 'SdeBuildState';
      case _iquqzrxf.SdeBundleOutcome():
        return 'SdeBundleOutcome';
      case _illgk9kj.SdeCheckOutcome():
        return 'SdeCheckOutcome';
      case _is3f4xcr.SdeImportOutcome():
        return 'SdeImportOutcome';
      case _ice2slzs.SdeImportSource():
        return 'SdeImportSource';
      case _iqktcwf1.SdeSwitchKind():
        return 'SdeSwitchKind';
      case _icb88h1v.SdeSwitchOutcome():
        return 'SdeSwitchOutcome';
      case _iotz1o7l.WriteRevision():
        return 'WriteRevision';
      case _imfnodj2.StaticDataCcpLatest():
        return 'StaticDataCcpLatest';
      case _icn4k5zk.StaticDataChangeReport():
        return 'StaticDataChangeReport';
      case _i58p74ek.StaticDataCheckStatus():
        return 'StaticDataCheckStatus';
      case _ivtfyb9n.StaticDataDiffStatus():
        return 'StaticDataDiffStatus';
      case _igmz1uai.StaticDataImportStatus():
        return 'StaticDataImportStatus';
      case _i6y7rcpz.StaticDataReportChanges():
        return 'StaticDataReportChanges';
      case _iacxd2dw.StaticDataReportFile():
        return 'StaticDataReportFile';
      case _ijjljno5.StaticDataReportFileStatus():
        return 'StaticDataReportFileStatus';
      case _iixf2rnc.StaticDataReportOutcome():
        return 'StaticDataReportOutcome';
      case _i4ollqgk.StaticDataStatus():
        return 'StaticDataStatus';
      case _ixbsr0c1.StaticDataStatusUnavailable():
        return 'StaticDataStatusUnavailable';
      case _iidkva5e.StaticDataSwitchStatus():
        return 'StaticDataSwitchStatus';
    }
    return null;
  }

  @override
  dynamic deserializeByClassName(Map<String, dynamic> data) {
    var dataClassName = data['className'];
    if (dataClassName is! String) {
      return super.deserializeByClassName(data);
    }
    if (dataClassName == 'SdeJson') {
      return deserialize<_idp9h2tz.SdeJson>(data['data']);
    }
    if (dataClassName == 'AccessGroup') {
      return deserialize<_ikbotfaf.AccessGroup>(data['data']);
    }
    if (dataClassName == 'AccessGroupPage') {
      return deserialize<_iip08w1f.AccessGroupPage>(data['data']);
    }
    if (dataClassName == 'AccessMutation') {
      return deserialize<_i78tv8xp.AccessMutation>(data['data']);
    }
    if (dataClassName == 'AccessStatus') {
      return deserialize<_ibx5r530.AccessStatus>(data['data']);
    }
    if (dataClassName == 'AccessSummary') {
      return deserialize<_is7ocexd.AccessSummary>(data['data']);
    }
    if (dataClassName == 'AffiliationSweepPhase') {
      return deserialize<_i2nhbfac.AffiliationSweepPhase>(data['data']);
    }
    if (dataClassName == 'AffiliationSweepReport') {
      return deserialize<_ip5mzj1b.AffiliationSweepReport>(data['data']);
    }
    if (dataClassName == 'GroupAccount') {
      return deserialize<_iszpfbxw.GroupAccount>(data['data']);
    }
    if (dataClassName == 'GroupIssue') {
      return deserialize<_ija2029b.GroupIssue>(data['data']);
    }
    if (dataClassName == 'GroupMatch') {
      return deserialize<_iqyf05dr.GroupMatch>(data['data']);
    }
    if (dataClassName == 'GroupPeople') {
      return deserialize<_i4vz47vb.GroupPeople>(data['data']);
    }
    if (dataClassName == 'GroupPerson') {
      return deserialize<_iktvle3r.GroupPerson>(data['data']);
    }
    if (dataClassName == 'GroupRole') {
      return deserialize<_ixupbf8f.GroupRole>(data['data']);
    }
    if (dataClassName == 'GroupSearch') {
      return deserialize<_i0hcgnlz.GroupSearch>(data['data']);
    }
    if (dataClassName == 'InstallNameState') {
      return deserialize<_ihre4y6x.InstallNameState>(data['data']);
    }
    if (dataClassName == 'InstallPolicyKind') {
      return deserialize<_i6plhi8v.InstallPolicyKind>(data['data']);
    }
    if (dataClassName == 'InstalledPolicyPage') {
      return deserialize<_ihow3ceo.InstalledPolicyPage>(data['data']);
    }
    if (dataClassName == 'InstalledPolicyRow') {
      return deserialize<_iy5qnugu.InstalledPolicyRow>(data['data']);
    }
    if (dataClassName == 'InstalledPolicySelector') {
      return deserialize<_iupic5us.InstalledPolicySelector>(data['data']);
    }
    if (dataClassName == 'InstalledTreeKind') {
      return deserialize<_iao2amgy.InstalledTreeKind>(data['data']);
    }
    if (dataClassName == 'EsiCallLogCursor') {
      return deserialize<_iqs4md3s.EsiCallLogCursor>(data['data']);
    }
    if (dataClassName == 'EsiCallLogReceipt') {
      return deserialize<_iuknwcy9.EsiCallLogReceipt>(data['data']);
    }
    if (dataClassName == 'EsiCallLogPage') {
      return deserialize<_iiojdgzp.EsiCallLogPage>(data['data']);
    }
    if (dataClassName == 'EsiRouteCount') {
      return deserialize<_iy73o4xt.EsiRouteCount>(data['data']);
    }
    if (dataClassName == 'EsiRouteCountPage') {
      return deserialize<_ikoz4zoy.EsiRouteCountPage>(data['data']);
    }
    if (dataClassName == 'MemberAccountMutation') {
      return deserialize<_i59p56h3.MemberAccountMutation>(data['data']);
    }
    if (dataClassName == 'MemberAccountStatus') {
      return deserialize<_imvcpcvn.MemberAccountStatus>(data['data']);
    }
    if (dataClassName == 'MemberAffiliation') {
      return deserialize<_iksgacqv.MemberAffiliation>(data['data']);
    }
    if (dataClassName == 'MemberCharacter') {
      return deserialize<_ixvgfduz.MemberCharacter>(data['data']);
    }
    if (dataClassName == 'MemberRosterPage') {
      return deserialize<_if1eutsr.MemberRosterPage>(data['data']);
    }
    if (dataClassName == 'MemberRosterStatus') {
      return deserialize<_il40m74f.MemberRosterStatus>(data['data']);
    }
    if (dataClassName == 'MemberState') {
      return deserialize<_igipkeh7.MemberState>(data['data']);
    }
    if (dataClassName == 'OrderedCharacter') {
      return deserialize<_i7ioucgl.OrderedCharacter>(data['data']);
    }
    if (dataClassName == 'OrderedRosterPage') {
      return deserialize<_ijjgmgbu.OrderedRosterPage>(data['data']);
    }
    if (dataClassName == 'OrderedRosterStatus') {
      return deserialize<_ivdk79l1.OrderedRosterStatus>(data['data']);
    }
    if (dataClassName == 'OrganisationLabel') {
      return deserialize<_iqes4upk.OrganisationLabel>(data['data']);
    }
    if (dataClassName == 'RosterAccess') {
      return deserialize<_ik0l3spy.RosterAccess>(data['data']);
    }
    if (dataClassName == 'RosterReading') {
      return deserialize<_i1aan681.RosterReading>(data['data']);
    }
    if (dataClassName == 'DependencyStatus') {
      return deserialize<_iztepymd.DependencyStatus>(data['data']);
    }
    if (dataClassName == 'HealthReport') {
      return deserialize<_if75m2mz.HealthReport>(data['data']);
    }
    if (dataClassName == 'SharingGroup') {
      return deserialize<_i6rm9so5.SharingGroup>(data['data']);
    }
    if (dataClassName == 'SharingGroupPage') {
      return deserialize<_imed2386.SharingGroupPage>(data['data']);
    }
    if (dataClassName == 'SharingKind') {
      return deserialize<_igjxdexe.SharingKind>(data['data']);
    }
    if (dataClassName == 'SharingLevel') {
      return deserialize<_i1oz15tl.SharingLevel>(data['data']);
    }
    if (dataClassName == 'SharingPolicyPage') {
      return deserialize<_izt4iv4x.SharingPolicyPage>(data['data']);
    }
    if (dataClassName == 'SharingPolicySave') {
      return deserialize<_irm20h39.SharingPolicySave>(data['data']);
    }
    if (dataClassName == 'SharingPolicySource') {
      return deserialize<_ifv5ckrk.SharingPolicySource>(data['data']);
    }
    if (dataClassName == 'SharingPolicyVersion') {
      return deserialize<_im8qe4kg.SharingPolicyVersion>(data['data']);
    }
    if (dataClassName == 'SharingPolicyVersions') {
      return deserialize<_ibornvn3.SharingPolicyVersions>(data['data']);
    }
    if (dataClassName == 'SharingRule') {
      return deserialize<_ijh9oll7.SharingRule>(data['data']);
    }
    if (dataClassName == 'SharingSaveOutcome') {
      return deserialize<_ic9ej3uy.SharingSaveOutcome>(data['data']);
    }
    if (dataClassName == 'AdminAnswer') {
      return deserialize<_iyccfpu2.AdminAnswer>(data['data']);
    }
    if (dataClassName == 'AdminAnswerOutcome') {
      return deserialize<_i6gkafob.AdminAnswerOutcome>(data['data']);
    }
    if (dataClassName == 'AdminOperationAnswer') {
      return deserialize<_i7odid2e.AdminOperationAnswer>(data['data']);
    }
    if (dataClassName == 'AdminOperationReadState') {
      return deserialize<_ibihcb51.AdminOperationReadState>(data['data']);
    }
    if (dataClassName == 'AdminOperationView') {
      return deserialize<_iduf9i0n.AdminOperationView>(data['data']);
    }
    if (dataClassName == 'BundleAnnouncementNamed') {
      return deserialize<_iothyv29.BundleAnnouncementNamed>(data['data']);
    }
    if (dataClassName == 'BundleAnnouncementNone') {
      return deserialize<_iothyv29.BundleAnnouncementNone>(data['data']);
    }
    if (dataClassName == 'NoWrites') {
      return deserialize<_iotz1o7l.NoWrites>(data['data']);
    }
    if (dataClassName == 'PublicReason') {
      return deserialize<_i0rvs1mg.PublicReason>(data['data']);
    }
    if (dataClassName == 'SdeAdminOperationKind') {
      return deserialize<_ix7ishv7.SdeAdminOperationKind>(data['data']);
    }
    if (dataClassName == 'SdeAdminOperationOutcome') {
      return deserialize<_iowegcqg.SdeAdminOperationOutcome>(data['data']);
    }
    if (dataClassName == 'SdeBuildDiffOutcome') {
      return deserialize<_iby3hddy.SdeBuildDiffOutcome>(data['data']);
    }
    if (dataClassName == 'SdeBuildState') {
      return deserialize<_isyk7irp.SdeBuildState>(data['data']);
    }
    if (dataClassName == 'SdeBundleOutcome') {
      return deserialize<_iquqzrxf.SdeBundleOutcome>(data['data']);
    }
    if (dataClassName == 'SdeCheckOutcome') {
      return deserialize<_illgk9kj.SdeCheckOutcome>(data['data']);
    }
    if (dataClassName == 'SdeImportOutcome') {
      return deserialize<_is3f4xcr.SdeImportOutcome>(data['data']);
    }
    if (dataClassName == 'SdeImportSource') {
      return deserialize<_ice2slzs.SdeImportSource>(data['data']);
    }
    if (dataClassName == 'SdeSwitchKind') {
      return deserialize<_iqktcwf1.SdeSwitchKind>(data['data']);
    }
    if (dataClassName == 'SdeSwitchOutcome') {
      return deserialize<_icb88h1v.SdeSwitchOutcome>(data['data']);
    }
    if (dataClassName == 'WriteRevision') {
      return deserialize<_iotz1o7l.WriteRevision>(data['data']);
    }
    if (dataClassName == 'StaticDataCcpLatest') {
      return deserialize<_imfnodj2.StaticDataCcpLatest>(data['data']);
    }
    if (dataClassName == 'StaticDataChangeReport') {
      return deserialize<_icn4k5zk.StaticDataChangeReport>(data['data']);
    }
    if (dataClassName == 'StaticDataCheckStatus') {
      return deserialize<_i58p74ek.StaticDataCheckStatus>(data['data']);
    }
    if (dataClassName == 'StaticDataDiffStatus') {
      return deserialize<_ivtfyb9n.StaticDataDiffStatus>(data['data']);
    }
    if (dataClassName == 'StaticDataImportStatus') {
      return deserialize<_igmz1uai.StaticDataImportStatus>(data['data']);
    }
    if (dataClassName == 'StaticDataReportChanges') {
      return deserialize<_i6y7rcpz.StaticDataReportChanges>(data['data']);
    }
    if (dataClassName == 'StaticDataReportFile') {
      return deserialize<_iacxd2dw.StaticDataReportFile>(data['data']);
    }
    if (dataClassName == 'StaticDataReportFileStatus') {
      return deserialize<_ijjljno5.StaticDataReportFileStatus>(data['data']);
    }
    if (dataClassName == 'StaticDataReportOutcome') {
      return deserialize<_iixf2rnc.StaticDataReportOutcome>(data['data']);
    }
    if (dataClassName == 'StaticDataStatus') {
      return deserialize<_i4ollqgk.StaticDataStatus>(data['data']);
    }
    if (dataClassName == 'StaticDataStatusUnavailable') {
      return deserialize<_ixbsr0c1.StaticDataStatusUnavailable>(data['data']);
    }
    if (dataClassName == 'StaticDataSwitchStatus') {
      return deserialize<_iidkva5e.StaticDataSwitchStatus>(data['data']);
    }
    return super.deserializeByClassName(data);
  }

  @override
  String getModuleName() => 'kaname';

  /// Maps any `Record`s known to this [Protocol] to their JSON representation
  ///
  /// Throws in case the record type is not known.
  ///
  /// This method will return `null` (only) for `null` inputs.
  Map<String, dynamic>? mapRecordToJson(Record? record) {
    if (record == null) {
      return null;
    }
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
