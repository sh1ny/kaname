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
import 'package:kaname_core/kaname_core.dart' as _idp9h2tz;
import 'package:kaname_server/src/generated/esi/organisation_label.dart'
    as _ir1el2qd;
import 'package:kaname_server/src/generated/sharing/sharing_rule.dart'
    as _ic7d2lh9;
import 'package:serverpod/protocol.dart' as _isp;
import 'package:serverpod/serverpod.dart' as _is;

import 'access_control/access_group.dart' as _ikbotfaf;
import 'access_control/access_group_grant_row.dart' as _irf8v73i;
import 'access_control/access_group_manager_row.dart' as _idpifg6k;
import 'access_control/access_group_member_row.dart' as _ifdezmml;
import 'access_control/access_group_page.dart' as _iip08w1f;
import 'access_control/access_group_row.dart' as _icr094ng;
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
import 'access_control/group_search_window_row.dart' as _ifvyshdx;
import 'access_control/group_session_row.dart' as _igvsm1mv;
import 'access_control/install_name_state.dart' as _ihre4y6x;
import 'access_control/install_policy_kind.dart' as _i6plhi8v;
import 'access_control/installed_policy_page.dart' as _ihow3ceo;
import 'access_control/installed_policy_row.dart' as _iy5qnugu;
import 'access_control/installed_policy_selector.dart' as _iupic5us;
import 'access_control/installed_tree_kind.dart' as _iao2amgy;
import 'affiliation/affiliation_first_known_args.dart' as _iwdn9x44;
import 'affiliation/affiliation_sweep_args.dart' as _i8vb6afp;
import 'affiliation/character_affiliation_row.dart' as _ir16nlj1;
import 'esi/esi_call_log_cursor.dart' as _iqs4md3s;
import 'esi/esi_call_log_entry.dart' as _ifsmg7bk;
import 'esi/esi_call_log_exclusion_row.dart' as _ilr2byja;
import 'esi/esi_call_log_item.dart' as _iuknwcy9;
import 'esi/esi_call_log_page.dart' as _iiojdgzp;
import 'esi/esi_call_log_seal_row.dart' as _iot6nyup;
import 'esi/esi_route_count_item.dart' as _iy73o4xt;
import 'esi/esi_route_count_page.dart' as _ikoz4zoy;
import 'esi/esi_token_vault_row.dart' as _iynhzf32;
import 'esi/member_account_mutation.dart' as _i59p56h3;
import 'esi/member_account_row.dart' as _ix3luxw6;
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
import 'esi/sso_holder_row.dart' as _idzz7lja;
import 'esi/sso_identity_row.dart' as _i5h09tn7;
import 'esi/sso_opt_in_row.dart' as _iach3bls;
import 'esi/sso_session_row.dart' as _iuhy3ot8;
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
import 'sharing/sharing_policy_version_row.dart' as _ic3jityj;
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
import 'static_data/sde_admin_operation.dart' as _i3kpj3vw;
import 'static_data/sde_admin_operation_kind.dart' as _ix7ishv7;
import 'static_data/sde_admin_operation_outcome.dart' as _iowegcqg;
import 'static_data/sde_admin_operation_state.dart' as _ircfs8pk;
import 'static_data/sde_build.dart' as _iqvvlz0n;
import 'static_data/sde_build_diff.dart' as _i6rvvlmq;
import 'static_data/sde_build_diff_outcome.dart' as _iby3hddy;
import 'static_data/sde_build_revision.dart' as _i50j729j;
import 'static_data/sde_build_state.dart' as _isyk7irp;
import 'static_data/sde_bundle.dart' as _ijqwsv4v;
import 'static_data/sde_bundle_bytes.dart' as _imonpi0j;
import 'static_data/sde_bundle_outcome.dart' as _iquqzrxf;
import 'static_data/sde_check.dart' as _ig50l1bg;
import 'static_data/sde_check_outcome.dart' as _illgk9kj;
import 'static_data/sde_check_trigger.dart' as _i74jtrdv;
import 'static_data/sde_import.dart' as _iucgsa1v;
import 'static_data/sde_import_outcome.dart' as _is3f4xcr;
import 'static_data/sde_import_source.dart' as _ice2slzs;
import 'static_data/sde_record.dart' as _i9m0mwcw;
import 'static_data/sde_setting_write.dart' as _i8e26cin;
import 'static_data/sde_switch.dart' as _itdhfbzo;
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
import 'static_data/tables/sde_category.dart' as _ia9vf0pu;
import 'static_data/tables/sde_constellation.dart' as _i99obepy;
import 'static_data/tables/sde_dogma_attribute.dart' as _ighsxk4r;
import 'static_data/tables/sde_dogma_attribute_category.dart' as _ij6v2kiw;
import 'static_data/tables/sde_dogma_effect.dart' as _ixeydgad;
import 'static_data/tables/sde_dogma_unit.dart' as _iybgpetd;
import 'static_data/tables/sde_group.dart' as _iwdgrmzb;
import 'static_data/tables/sde_market_group.dart' as _izn7xnfb;
import 'static_data/tables/sde_meta_group.dart' as _i3etkb2u;
import 'static_data/tables/sde_region.dart' as _ioiqjh1t;
import 'static_data/tables/sde_solar_system.dart' as _iataywh8;
import 'static_data/tables/sde_type.dart' as _i19vm38w;
import 'static_data/tables/sde_type_dogma.dart' as _ib14m8bx;
export 'access_control/access_group.dart';
export 'access_control/access_group_grant_row.dart';
export 'access_control/access_group_manager_row.dart';
export 'access_control/access_group_member_row.dart';
export 'access_control/access_group_page.dart';
export 'access_control/access_group_row.dart';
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
export 'access_control/group_search_window_row.dart';
export 'access_control/group_session_row.dart';
export 'access_control/install_name_state.dart';
export 'access_control/install_policy_kind.dart';
export 'access_control/installed_policy_page.dart';
export 'access_control/installed_policy_row.dart';
export 'access_control/installed_policy_selector.dart';
export 'access_control/installed_tree_kind.dart';
export 'affiliation/affiliation_first_known_args.dart';
export 'affiliation/affiliation_sweep_args.dart';
export 'affiliation/character_affiliation_row.dart';
export 'esi/esi_call_log_cursor.dart';
export 'esi/esi_call_log_entry.dart';
export 'esi/esi_call_log_exclusion_row.dart';
export 'esi/esi_call_log_item.dart';
export 'esi/esi_call_log_page.dart';
export 'esi/esi_call_log_seal_row.dart';
export 'esi/esi_route_count_item.dart';
export 'esi/esi_route_count_page.dart';
export 'esi/esi_token_vault_row.dart';
export 'esi/member_account_mutation.dart';
export 'esi/member_account_row.dart';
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
export 'esi/sso_holder_row.dart';
export 'esi/sso_identity_row.dart';
export 'esi/sso_opt_in_row.dart';
export 'esi/sso_session_row.dart';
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
export 'sharing/sharing_policy_version_row.dart';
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
export 'static_data/sde_admin_operation.dart';
export 'static_data/sde_admin_operation_kind.dart';
export 'static_data/sde_admin_operation_outcome.dart';
export 'static_data/sde_admin_operation_state.dart';
export 'static_data/sde_build.dart';
export 'static_data/sde_build_diff.dart';
export 'static_data/sde_build_diff_outcome.dart';
export 'static_data/sde_build_revision.dart';
export 'static_data/sde_build_state.dart';
export 'static_data/sde_bundle.dart';
export 'static_data/sde_bundle_bytes.dart';
export 'static_data/sde_bundle_outcome.dart';
export 'static_data/sde_check.dart';
export 'static_data/sde_check_outcome.dart';
export 'static_data/sde_check_trigger.dart';
export 'static_data/sde_import.dart';
export 'static_data/sde_import_outcome.dart';
export 'static_data/sde_import_source.dart';
export 'static_data/sde_record.dart';
export 'static_data/sde_setting_write.dart';
export 'static_data/sde_switch.dart';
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
export 'static_data/tables/sde_category.dart';
export 'static_data/tables/sde_constellation.dart';
export 'static_data/tables/sde_dogma_attribute.dart';
export 'static_data/tables/sde_dogma_attribute_category.dart';
export 'static_data/tables/sde_dogma_effect.dart';
export 'static_data/tables/sde_dogma_unit.dart';
export 'static_data/tables/sde_group.dart';
export 'static_data/tables/sde_market_group.dart';
export 'static_data/tables/sde_meta_group.dart';
export 'static_data/tables/sde_region.dart';
export 'static_data/tables/sde_solar_system.dart';
export 'static_data/tables/sde_type.dart';
export 'static_data/tables/sde_type_dogma.dart';

class Protocol extends _is.DatabaseSerializationManager
    implements _is.DatabaseProtocolDeserializationProvider {
  Protocol._();

  factory Protocol() => _instance;

  static final Protocol _instance = Protocol._();

  @override
  _is.ProtocolDeserialization get deserializationMetadata =>
      _is.ProtocolDeserialization.cached(
        this,
        types: const [
          _is.getType<_ikbotfaf.AccessGroup>,
          _is.getType<_irf8v73i.AccessGroupGrantRow>,
          _is.getType<_idpifg6k.AccessGroupManagerRow>,
          _is.getType<_ifdezmml.AccessGroupMemberRow>,
          _is.getType<_iip08w1f.AccessGroupPage>,
          _is.getType<_icr094ng.AccessGroupRow>,
          _is.getType<_i78tv8xp.AccessMutation>,
          _is.getType<_ibx5r530.AccessStatus>,
          _is.getType<_is7ocexd.AccessSummary>,
          _is.getType<_i2nhbfac.AffiliationSweepPhase>,
          _is.getType<_ip5mzj1b.AffiliationSweepReport>,
          _is.getType<_iszpfbxw.GroupAccount>,
          _is.getType<_ija2029b.GroupIssue>,
          _is.getType<_iqyf05dr.GroupMatch>,
          _is.getType<_i4vz47vb.GroupPeople>,
          _is.getType<_iktvle3r.GroupPerson>,
          _is.getType<_ixupbf8f.GroupRole>,
          _is.getType<_i0hcgnlz.GroupSearch>,
          _is.getType<_ifvyshdx.GroupSearchWindowRow>,
          _is.getType<_igvsm1mv.GroupSessionRow>,
          _is.getType<_ihre4y6x.InstallNameState>,
          _is.getType<_i6plhi8v.InstallPolicyKind>,
          _is.getType<_ihow3ceo.InstalledPolicyPage>,
          _is.getType<_iy5qnugu.InstalledPolicyRow>,
          _is.getType<_iupic5us.InstalledPolicySelector>,
          _is.getType<_iao2amgy.InstalledTreeKind>,
          _is.getType<_iwdn9x44.AffiliationFirstKnownArgs>,
          _is.getType<_i8vb6afp.AffiliationSweepArgs>,
          _is.getType<_ir16nlj1.CharacterAffiliationRow>,
          _is.getType<_iqs4md3s.EsiCallLogCursor>,
          _is.getType<_ifsmg7bk.EsiCallLogRow>,
          _is.getType<_ilr2byja.EsiCallLogExclusionRow>,
          _is.getType<_iuknwcy9.EsiCallLogReceipt>,
          _is.getType<_iiojdgzp.EsiCallLogPage>,
          _is.getType<_iot6nyup.EsiCallLogSealRow>,
          _is.getType<_iy73o4xt.EsiRouteCount>,
          _is.getType<_ikoz4zoy.EsiRouteCountPage>,
          _is.getType<_iynhzf32.EsiTokenVaultRow>,
          _is.getType<_i59p56h3.MemberAccountMutation>,
          _is.getType<_ix3luxw6.MemberAccountRow>,
          _is.getType<_imvcpcvn.MemberAccountStatus>,
          _is.getType<_iksgacqv.MemberAffiliation>,
          _is.getType<_ixvgfduz.MemberCharacter>,
          _is.getType<_if1eutsr.MemberRosterPage>,
          _is.getType<_il40m74f.MemberRosterStatus>,
          _is.getType<_igipkeh7.MemberState>,
          _is.getType<_i7ioucgl.OrderedCharacter>,
          _is.getType<_ijjgmgbu.OrderedRosterPage>,
          _is.getType<_ivdk79l1.OrderedRosterStatus>,
          _is.getType<_iqes4upk.OrganisationLabel>,
          _is.getType<_ik0l3spy.RosterAccess>,
          _is.getType<_i1aan681.RosterReading>,
          _is.getType<_idzz7lja.SsoHolderRow>,
          _is.getType<_i5h09tn7.SsoIdentityRow>,
          _is.getType<_iach3bls.SsoOptInRow>,
          _is.getType<_iuhy3ot8.SsoSessionRow>,
          _is.getType<_iztepymd.DependencyStatus>,
          _is.getType<_if75m2mz.HealthReport>,
          _is.getType<_i6rm9so5.SharingGroup>,
          _is.getType<_imed2386.SharingGroupPage>,
          _is.getType<_igjxdexe.SharingKind>,
          _is.getType<_i1oz15tl.SharingLevel>,
          _is.getType<_izt4iv4x.SharingPolicyPage>,
          _is.getType<_irm20h39.SharingPolicySave>,
          _is.getType<_ifv5ckrk.SharingPolicySource>,
          _is.getType<_im8qe4kg.SharingPolicyVersion>,
          _is.getType<_ic3jityj.SharingPolicyVersionRow>,
          _is.getType<_ibornvn3.SharingPolicyVersions>,
          _is.getType<_ijh9oll7.SharingRule>,
          _is.getType<_ic9ej3uy.SharingSaveOutcome>,
          _is.getType<_iyccfpu2.AdminAnswer>,
          _is.getType<_i6gkafob.AdminAnswerOutcome>,
          _is.getType<_i7odid2e.AdminOperationAnswer>,
          _is.getType<_ibihcb51.AdminOperationReadState>,
          _is.getType<_iduf9i0n.AdminOperationView>,
          _is.getType<_iothyv29.BundleAnnouncementNamed>,
          _is.getType<_iothyv29.BundleAnnouncementNone>,
          _is.getType<_iotz1o7l.NoWrites>,
          _is.getType<_i0rvs1mg.PublicReason>,
          _is.getType<_i3kpj3vw.SdeAdminOperation>,
          _is.getType<_ix7ishv7.SdeAdminOperationKind>,
          _is.getType<_iowegcqg.SdeAdminOperationOutcome>,
          _is.getType<_ircfs8pk.SdeAdminOperationState>,
          _is.getType<_iqvvlz0n.SdeBuild>,
          _is.getType<_i6rvvlmq.SdeBuildDiff>,
          _is.getType<_iby3hddy.SdeBuildDiffOutcome>,
          _is.getType<_i50j729j.SdeBuildRevision>,
          _is.getType<_isyk7irp.SdeBuildState>,
          _is.getType<_ijqwsv4v.SdeBundle>,
          _is.getType<_imonpi0j.SdeBundleBytes>,
          _is.getType<_iquqzrxf.SdeBundleOutcome>,
          _is.getType<_ig50l1bg.SdeCheck>,
          _is.getType<_illgk9kj.SdeCheckOutcome>,
          _is.getType<_i74jtrdv.SdeCheckTrigger>,
          _is.getType<_iucgsa1v.SdeImport>,
          _is.getType<_is3f4xcr.SdeImportOutcome>,
          _is.getType<_ice2slzs.SdeImportSource>,
          _is.getType<_i9m0mwcw.SdeRecord>,
          _is.getType<_i8e26cin.SdeSettingWrite>,
          _is.getType<_itdhfbzo.SdeSwitch>,
          _is.getType<_iqktcwf1.SdeSwitchKind>,
          _is.getType<_icb88h1v.SdeSwitchOutcome>,
          _is.getType<_iotz1o7l.WriteRevision>,
          _is.getType<_imfnodj2.StaticDataCcpLatest>,
          _is.getType<_icn4k5zk.StaticDataChangeReport>,
          _is.getType<_i58p74ek.StaticDataCheckStatus>,
          _is.getType<_ivtfyb9n.StaticDataDiffStatus>,
          _is.getType<_igmz1uai.StaticDataImportStatus>,
          _is.getType<_i6y7rcpz.StaticDataReportChanges>,
          _is.getType<_iacxd2dw.StaticDataReportFile>,
          _is.getType<_ijjljno5.StaticDataReportFileStatus>,
          _is.getType<_iixf2rnc.StaticDataReportOutcome>,
          _is.getType<_i4ollqgk.StaticDataStatus>,
          _is.getType<_ixbsr0c1.StaticDataStatusUnavailable>,
          _is.getType<_iidkva5e.StaticDataSwitchStatus>,
          _is.getType<_ia9vf0pu.SdeCategory>,
          _is.getType<_i99obepy.SdeConstellation>,
          _is.getType<_ighsxk4r.SdeDogmaAttribute>,
          _is.getType<_ij6v2kiw.SdeDogmaAttributeCategory>,
          _is.getType<_ixeydgad.SdeDogmaEffect>,
          _is.getType<_iybgpetd.SdeDogmaUnit>,
          _is.getType<_iwdgrmzb.SdeGroup>,
          _is.getType<_izn7xnfb.SdeMarketGroup>,
          _is.getType<_i3etkb2u.SdeMetaGroup>,
          _is.getType<_ioiqjh1t.SdeRegion>,
          _is.getType<_iataywh8.SdeSolarSystem>,
          _is.getType<_i19vm38w.SdeType>,
          _is.getType<_ib14m8bx.SdeTypeDogma>,
          _is.getType<_ikbotfaf.AccessGroup?>,
          _is.getType<_irf8v73i.AccessGroupGrantRow?>,
          _is.getType<_idpifg6k.AccessGroupManagerRow?>,
          _is.getType<_ifdezmml.AccessGroupMemberRow?>,
          _is.getType<_iip08w1f.AccessGroupPage?>,
          _is.getType<_icr094ng.AccessGroupRow?>,
          _is.getType<_i78tv8xp.AccessMutation?>,
          _is.getType<_ibx5r530.AccessStatus?>,
          _is.getType<_is7ocexd.AccessSummary?>,
          _is.getType<_i2nhbfac.AffiliationSweepPhase?>,
          _is.getType<_ip5mzj1b.AffiliationSweepReport?>,
          _is.getType<_iszpfbxw.GroupAccount?>,
          _is.getType<_ija2029b.GroupIssue?>,
          _is.getType<_iqyf05dr.GroupMatch?>,
          _is.getType<_i4vz47vb.GroupPeople?>,
          _is.getType<_iktvle3r.GroupPerson?>,
          _is.getType<_ixupbf8f.GroupRole?>,
          _is.getType<_i0hcgnlz.GroupSearch?>,
          _is.getType<_ifvyshdx.GroupSearchWindowRow?>,
          _is.getType<_igvsm1mv.GroupSessionRow?>,
          _is.getType<_ihre4y6x.InstallNameState?>,
          _is.getType<_i6plhi8v.InstallPolicyKind?>,
          _is.getType<_ihow3ceo.InstalledPolicyPage?>,
          _is.getType<_iy5qnugu.InstalledPolicyRow?>,
          _is.getType<_iupic5us.InstalledPolicySelector?>,
          _is.getType<_iao2amgy.InstalledTreeKind?>,
          _is.getType<_iwdn9x44.AffiliationFirstKnownArgs?>,
          _is.getType<_i8vb6afp.AffiliationSweepArgs?>,
          _is.getType<_ir16nlj1.CharacterAffiliationRow?>,
          _is.getType<_iqs4md3s.EsiCallLogCursor?>,
          _is.getType<_ifsmg7bk.EsiCallLogRow?>,
          _is.getType<_ilr2byja.EsiCallLogExclusionRow?>,
          _is.getType<_iuknwcy9.EsiCallLogReceipt?>,
          _is.getType<_iiojdgzp.EsiCallLogPage?>,
          _is.getType<_iot6nyup.EsiCallLogSealRow?>,
          _is.getType<_iy73o4xt.EsiRouteCount?>,
          _is.getType<_ikoz4zoy.EsiRouteCountPage?>,
          _is.getType<_iynhzf32.EsiTokenVaultRow?>,
          _is.getType<_i59p56h3.MemberAccountMutation?>,
          _is.getType<_ix3luxw6.MemberAccountRow?>,
          _is.getType<_imvcpcvn.MemberAccountStatus?>,
          _is.getType<_iksgacqv.MemberAffiliation?>,
          _is.getType<_ixvgfduz.MemberCharacter?>,
          _is.getType<_if1eutsr.MemberRosterPage?>,
          _is.getType<_il40m74f.MemberRosterStatus?>,
          _is.getType<_igipkeh7.MemberState?>,
          _is.getType<_i7ioucgl.OrderedCharacter?>,
          _is.getType<_ijjgmgbu.OrderedRosterPage?>,
          _is.getType<_ivdk79l1.OrderedRosterStatus?>,
          _is.getType<_iqes4upk.OrganisationLabel?>,
          _is.getType<_ik0l3spy.RosterAccess?>,
          _is.getType<_i1aan681.RosterReading?>,
          _is.getType<_idzz7lja.SsoHolderRow?>,
          _is.getType<_i5h09tn7.SsoIdentityRow?>,
          _is.getType<_iach3bls.SsoOptInRow?>,
          _is.getType<_iuhy3ot8.SsoSessionRow?>,
          _is.getType<_iztepymd.DependencyStatus?>,
          _is.getType<_if75m2mz.HealthReport?>,
          _is.getType<_i6rm9so5.SharingGroup?>,
          _is.getType<_imed2386.SharingGroupPage?>,
          _is.getType<_igjxdexe.SharingKind?>,
          _is.getType<_i1oz15tl.SharingLevel?>,
          _is.getType<_izt4iv4x.SharingPolicyPage?>,
          _is.getType<_irm20h39.SharingPolicySave?>,
          _is.getType<_ifv5ckrk.SharingPolicySource?>,
          _is.getType<_im8qe4kg.SharingPolicyVersion?>,
          _is.getType<_ic3jityj.SharingPolicyVersionRow?>,
          _is.getType<_ibornvn3.SharingPolicyVersions?>,
          _is.getType<_ijh9oll7.SharingRule?>,
          _is.getType<_ic9ej3uy.SharingSaveOutcome?>,
          _is.getType<_iyccfpu2.AdminAnswer?>,
          _is.getType<_i6gkafob.AdminAnswerOutcome?>,
          _is.getType<_i7odid2e.AdminOperationAnswer?>,
          _is.getType<_ibihcb51.AdminOperationReadState?>,
          _is.getType<_iduf9i0n.AdminOperationView?>,
          _is.getType<_iothyv29.BundleAnnouncementNamed?>,
          _is.getType<_iothyv29.BundleAnnouncementNone?>,
          _is.getType<_iotz1o7l.NoWrites?>,
          _is.getType<_i0rvs1mg.PublicReason?>,
          _is.getType<_i3kpj3vw.SdeAdminOperation?>,
          _is.getType<_ix7ishv7.SdeAdminOperationKind?>,
          _is.getType<_iowegcqg.SdeAdminOperationOutcome?>,
          _is.getType<_ircfs8pk.SdeAdminOperationState?>,
          _is.getType<_iqvvlz0n.SdeBuild?>,
          _is.getType<_i6rvvlmq.SdeBuildDiff?>,
          _is.getType<_iby3hddy.SdeBuildDiffOutcome?>,
          _is.getType<_i50j729j.SdeBuildRevision?>,
          _is.getType<_isyk7irp.SdeBuildState?>,
          _is.getType<_ijqwsv4v.SdeBundle?>,
          _is.getType<_imonpi0j.SdeBundleBytes?>,
          _is.getType<_iquqzrxf.SdeBundleOutcome?>,
          _is.getType<_ig50l1bg.SdeCheck?>,
          _is.getType<_illgk9kj.SdeCheckOutcome?>,
          _is.getType<_i74jtrdv.SdeCheckTrigger?>,
          _is.getType<_iucgsa1v.SdeImport?>,
          _is.getType<_is3f4xcr.SdeImportOutcome?>,
          _is.getType<_ice2slzs.SdeImportSource?>,
          _is.getType<_i9m0mwcw.SdeRecord?>,
          _is.getType<_i8e26cin.SdeSettingWrite?>,
          _is.getType<_itdhfbzo.SdeSwitch?>,
          _is.getType<_iqktcwf1.SdeSwitchKind?>,
          _is.getType<_icb88h1v.SdeSwitchOutcome?>,
          _is.getType<_iotz1o7l.WriteRevision?>,
          _is.getType<_imfnodj2.StaticDataCcpLatest?>,
          _is.getType<_icn4k5zk.StaticDataChangeReport?>,
          _is.getType<_i58p74ek.StaticDataCheckStatus?>,
          _is.getType<_ivtfyb9n.StaticDataDiffStatus?>,
          _is.getType<_igmz1uai.StaticDataImportStatus?>,
          _is.getType<_i6y7rcpz.StaticDataReportChanges?>,
          _is.getType<_iacxd2dw.StaticDataReportFile?>,
          _is.getType<_ijjljno5.StaticDataReportFileStatus?>,
          _is.getType<_iixf2rnc.StaticDataReportOutcome?>,
          _is.getType<_i4ollqgk.StaticDataStatus?>,
          _is.getType<_ixbsr0c1.StaticDataStatusUnavailable?>,
          _is.getType<_iidkva5e.StaticDataSwitchStatus?>,
          _is.getType<_ia9vf0pu.SdeCategory?>,
          _is.getType<_i99obepy.SdeConstellation?>,
          _is.getType<_ighsxk4r.SdeDogmaAttribute?>,
          _is.getType<_ij6v2kiw.SdeDogmaAttributeCategory?>,
          _is.getType<_ixeydgad.SdeDogmaEffect?>,
          _is.getType<_iybgpetd.SdeDogmaUnit?>,
          _is.getType<_iwdgrmzb.SdeGroup?>,
          _is.getType<_izn7xnfb.SdeMarketGroup?>,
          _is.getType<_i3etkb2u.SdeMetaGroup?>,
          _is.getType<_ioiqjh1t.SdeRegion?>,
          _is.getType<_iataywh8.SdeSolarSystem?>,
          _is.getType<_i19vm38w.SdeType?>,
          _is.getType<_ib14m8bx.SdeTypeDogma?>,
          _is.getType<List<String>>,
          _is.getType<List<String>?>,
          _is.getType<List<_ikbotfaf.AccessGroup>>,
          _is.getType<List<_iktvle3r.GroupPerson>>,
          _is.getType<List<_iqyf05dr.GroupMatch>>,
          _is.getType<List<int>>,
          _is.getType<List<_iy5qnugu.InstalledPolicyRow>>,
          _is.getType<List<_iuknwcy9.EsiCallLogReceipt>>,
          _is.getType<List<_iy73o4xt.EsiRouteCount>>,
          _is.getType<List<_ixvgfduz.MemberCharacter>>,
          _is.getType<List<_i7ioucgl.OrderedCharacter>>,
          _is.getType<List<_iqes4upk.OrganisationLabel>>,
          _is.getType<List<_iqes4upk.OrganisationLabel>?>,
          _is.getType<List<_i6rm9so5.SharingGroup>>,
          _is.getType<Map<_igjxdexe.SharingKind, List<String>>>,
          _is.getType<List<_ijh9oll7.SharingRule>>,
          _is.getType<List<_im8qe4kg.SharingPolicyVersion>>,
          _is.getType<_idp9h2tz.SdeJson?>,
          _is.getType<_idp9h2tz.SdeJson>,
          _is.getType<List<_iacxd2dw.StaticDataReportFile>>,
          _is.getType<List<_iacxd2dw.StaticDataReportFile>?>,
          _is.getType<Map<String, int>>,
          _is.getType<Map<String, int>?>,
          _is.getType<List<_ic7d2lh9.SharingRule>>,
          _is.getType<List<_ir1el2qd.OrganisationLabel>>,
          _is.getType<_idp9h2tz.SdeJson?>,
        ],
        modules: const [_isp.Protocol.new],
        classNames: const [
          'SdeJson',
          'AccessGroup',
          'AccessGroupGrantRow',
          'AccessGroupManagerRow',
          'AccessGroupMemberRow',
          'AccessGroupPage',
          'AccessGroupRow',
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
          'GroupSearchWindowRow',
          'GroupSessionRow',
          'InstallNameState',
          'InstallPolicyKind',
          'InstalledPolicyPage',
          'InstalledPolicyRow',
          'InstalledPolicySelector',
          'InstalledTreeKind',
          'AffiliationFirstKnownArgs',
          'AffiliationSweepArgs',
          'CharacterAffiliationRow',
          'EsiCallLogCursor',
          'EsiCallLogRow',
          'EsiCallLogExclusionRow',
          'EsiCallLogReceipt',
          'EsiCallLogPage',
          'EsiCallLogSealRow',
          'EsiRouteCount',
          'EsiRouteCountPage',
          'EsiTokenVaultRow',
          'MemberAccountMutation',
          'MemberAccountRow',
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
          'SsoHolderRow',
          'SsoIdentityRow',
          'SsoOptInRow',
          'SsoSessionRow',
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
          'SharingPolicyVersionRow',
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
          'SdeAdminOperation',
          'SdeAdminOperationKind',
          'SdeAdminOperationOutcome',
          'SdeAdminOperationState',
          'SdeBuild',
          'SdeBuildDiff',
          'SdeBuildDiffOutcome',
          'SdeBuildRevision',
          'SdeBuildState',
          'SdeBundle',
          'SdeBundleBytes',
          'SdeBundleOutcome',
          'SdeCheck',
          'SdeCheckOutcome',
          'SdeCheckTrigger',
          'SdeImport',
          'SdeImportOutcome',
          'SdeImportSource',
          'SdeRecord',
          'SdeSettingWrite',
          'SdeSwitch',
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
          'SdeCategory',
          'SdeConstellation',
          'SdeDogmaAttribute',
          'SdeDogmaAttributeCategory',
          'SdeDogmaEffect',
          'SdeDogmaUnit',
          'SdeGroup',
          'SdeMarketGroup',
          'SdeMetaGroup',
          'SdeRegion',
          'SdeSolarSystem',
          'SdeType',
          'SdeTypeDogma',
        ],
      );

  static List<_isp.TableDefinition> get targetTableDefinitions => [
    ..._ownTableDefinitions,
    ..._isp.Protocol.targetTableDefinitions,
  ];

  static List<_isp.TableDefinition> get _ownTableDefinitions => [
    _isp.TableDefinition(
      name: 'access_group',
      dartName: 'AccessGroupRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'label',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'systemKey',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'archivedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'creationDigest',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'access_group__systemKey__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'systemKey',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'access_group__creationDigest__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'creationDigest',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'access_group_grant',
      dartName: 'AccessGroupGrantRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'groupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'capabilityId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_grant_fk_0',
          columns: ['groupId'],
          referenceTable: 'access_group',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'access_group_grant_unique',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'groupId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'capabilityId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'access_group_manager',
      dartName: 'AccessGroupManagerRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'groupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'accountId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'addedIdentityId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_manager_fk_0',
          columns: ['groupId'],
          referenceTable: 'access_group',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_manager_fk_1',
          columns: ['accountId'],
          referenceTable: 'member_account',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_manager_fk_2',
          columns: ['addedIdentityId'],
          referenceTable: 'esi_identity',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'access_group_manager_unique',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'groupId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'access_group_manager_account_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'groupId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'access_group_member',
      dartName: 'AccessGroupMemberRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'groupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'accountId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'addedIdentityId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_member_fk_0',
          columns: ['groupId'],
          referenceTable: 'access_group',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_member_fk_1',
          columns: ['accountId'],
          referenceTable: 'member_account',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_member_fk_2',
          columns: ['addedIdentityId'],
          referenceTable: 'esi_identity',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.setNull,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'access_group_member_unique',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'groupId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'access_group_member_account_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'groupId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'access_group_search_window',
      dartName: 'GroupSearchWindowRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'accountId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'admitted',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<int>',
        ),
        _isp.ColumnDefinition(
          name: 'lastSearch',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_search_window_fk_0',
          columns: ['accountId'],
          referenceTable: 'member_account',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'access_group_search_window__accountId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'access_group_search_expiry_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'lastSearch',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'access_group_session',
      dartName: 'GroupSessionRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'sessionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'secret',
          columnType: _isp.ColumnType.bytea,
          isNullable: false,
          dartType: 'dart:typed_data:ByteData',
        ),
        _isp.ColumnDefinition(
          name: 'revision',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'access_group_session_fk_0',
          columns: ['sessionId'],
          referenceTable: 'esi_session',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'access_group_session__sessionId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sessionId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'character_affiliation',
      dartName: 'CharacterAffiliationRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'identityId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'corporationId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'allianceId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'observedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'lookupOrder',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'character_affiliation_fk_0',
          columns: ['identityId'],
          referenceTable: 'esi_identity',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.cascade,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'character_affiliation_identity_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'identityId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_call_log_entry',
      dartName: 'EsiCallLogRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'recordedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'operation',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'status',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'cost',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'latencyMicros',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'bucket',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'memberId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'characterId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'accountExcluded',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'ownershipGeneration',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'esi_call_log_retention_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'recordedAt',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'id',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_call_log_owner_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'memberId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'recordedAt',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'id',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_call_log_exclusion',
      dartName: 'EsiCallLogExclusionRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'excludedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_call_log_seal',
      dartName: 'EsiCallLogSealRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'windowEnd',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_holder_assignment',
      dartName: 'SsoHolderRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'characterId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'phase',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'generation',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'vaultGeneration',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'proofDigest',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'grantFingerprint',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'requestedScopes',
          columnType: _isp.ColumnType.json,
          isNullable: true,
          dartType: 'List<String>?',
        ),
        _isp.ColumnDefinition(
          name: 'takeClosures',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'lastTakeClosureAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'takeOwnershipGeneration',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'esi_holder_assignment__characterId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'characterId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_identity',
      dartName: 'SsoIdentityRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'characterId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'owner',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'characterName',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'blocked',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'accountId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'wasDetached',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'ownershipGeneration',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'authorityRevision',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'membershipRevision',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
        _isp.ColumnDefinition(
          name: 'awaitingSignIn',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'transferRuntime',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'transferAttempt',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'linkDigest',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'linkExpiresAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'esi_identity_fk_0',
          columns: ['accountId'],
          referenceTable: 'member_account',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'esi_identity__characterId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'characterId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_identity_account_character_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'characterId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_scope_opt_in',
      dartName: 'SsoOptInRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'identityId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'owner',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'scopeClass',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'policyFingerprint',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'esi_opt_in_identity_class_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'identityId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'scopeClass',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_session',
      dartName: 'SsoSessionRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'digest',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'identityId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'accountId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'expiresAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'ref',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'entryKey',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
          columnDefault: 'random',
        ),
        _isp.ColumnDefinition(
          name: 'client',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'system',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'lastUsedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'esi_session_fk_0',
          columns: ['identityId'],
          referenceTable: 'esi_identity',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
        _isp.ForeignKeyDefinition(
          constraintName: 'esi_session_fk_1',
          columns: ['accountId'],
          referenceTable: 'member_account',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
      ],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'esi_session__digest__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'digest',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_session_identity_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'identityId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'expiresAt',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'id',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_session_account_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_session_expiry_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'expiresAt',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'id',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_session_ref_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'ref',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_session_entry_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'entryKey',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'esi_session_page_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'accountId',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'lastUsedAt',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'entryKey',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'esi_token_vault',
      dartName: 'EsiTokenVaultRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'characterId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'holderKind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'holderId',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'generation',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'status',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'sealedCredential',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fence',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'leaseUntil',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'esi_token_vault__characterId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'characterId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'member_account',
      dartName: 'MemberAccountRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'mainIdentityId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'mainGeneration',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
          columnDefault: '0',
        ),
      ],
      foreignKeys: [
        _isp.ForeignKeyDefinition(
          constraintName: 'member_account_fk_0',
          columns: ['mainIdentityId'],
          referenceTable: 'esi_identity',
          referenceTableSchema: 'public',
          referenceColumns: ['id'],
          onUpdate: _isp.ForeignKeyAction.noAction,
          onDelete: _isp.ForeignKeyAction.restrict,
          matchType: null,
        ),
      ],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_admin_operation',
      dartName: 'SdeAdminOperation',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'operationId',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeAdminOperationKind',
        ),
        _isp.ColumnDefinition(
          name: 'expectedRevision',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'state',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeAdminOperationState',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'protocol:SdeAdminOperationOutcome?',
        ),
        _isp.ColumnDefinition(
          name: 'failureReason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'activeBuild',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'changedBuilds',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'endedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_admin_operation__operationId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'operationId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_build',
      dartName: 'SdeBuild',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'state',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeBuildState',
        ),
        _isp.ColumnDefinition(
          name: 'importedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'activeMarker',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'previousMarker',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'held',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
          columnDefault: 'false',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_build_build_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'sde_build_active_marker_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'activeMarker',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
        _isp.IndexDefinition(
          indexName: 'sde_build_previous_marker_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'previousMarker',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_build_diff',
      dartName: 'SdeBuildDiff',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'fromBuild',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'toBuild',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeBuildDiffOutcome',
        ),
        _isp.ColumnDefinition(
          name: 'failureReason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'report',
          columnType: _isp.ColumnType.jsonb,
          isNullable: true,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson?',
        ),
        _isp.ColumnDefinition(
          name: 'reportBytes',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_build_diff_builds_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'fromBuild',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'toBuild',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_build_revision',
      dartName: 'SdeBuildRevision',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'revision',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
      ],
      foreignKeys: [],
      indexes: [],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_bundle',
      dartName: 'SdeBundle',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeBundleOutcome',
        ),
        _isp.ColumnDefinition(
          name: 'reason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'formatMajor',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'formatMinor',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sha256',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'size',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'builtAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_bundle_build_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_bundle_bytes',
      dartName: 'SdeBundleBytes',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sha256',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'bytes',
          columnType: _isp.ColumnType.bytea,
          isNullable: false,
          dartType: 'dart:typed_data:ByteData',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_bundle_bytes_build_sha256_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sha256',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_category',
      dartName: 'SdeCategory',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'published',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'iconId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_category_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_check',
      dartName: 'SdeCheck',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'checkedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'trigger',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeCheckTrigger',
          columnDefault: '\'daily\'',
        ),
        _isp.ColumnDefinition(
          name: 'lookupStarted',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'lookupStartedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'latestBuild',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeCheckOutcome',
        ),
        _isp.ColumnDefinition(
          name: 'failureReason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_check_checked_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'checkedAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_constellation',
      dartName: 'SdeConstellation',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'regionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'factionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_constellation_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_dogma_attribute',
      dartName: 'SdeDogmaAttribute',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'displayName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'attributeCategoryId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'unitId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'defaultValue',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: true,
          dartType: 'double?',
        ),
        _isp.ColumnDefinition(
          name: 'published',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'highIsGood',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'stackable',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_dogma_attribute_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_dogma_attribute_category',
      dartName: 'SdeDogmaAttributeCategory',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'description',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_dogma_attribute_category_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_dogma_effect',
      dartName: 'SdeDogmaEffect',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'displayName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'effectCategoryId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'published',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'isOffensive',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'isAssistance',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_dogma_effect_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_dogma_unit',
      dartName: 'SdeDogmaUnit',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'displayName',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'description',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_dogma_unit_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_group',
      dartName: 'SdeGroup',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'categoryId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'published',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_group_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_import',
      dartName: 'SdeImport',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'source',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeImportSource',
        ),
        _isp.ColumnDefinition(
          name: 'startedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'finishedAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: true,
          dartType: 'DateTime?',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeImportOutcome',
        ),
        _isp.ColumnDefinition(
          name: 'failureReason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'fileCounts',
          columnType: _isp.ColumnType.jsonb,
          isNullable: true,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson?',
        ),
        _isp.ColumnDefinition(
          name: 'drift',
          columnType: _isp.ColumnType.jsonb,
          isNullable: true,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson?',
        ),
        _isp.ColumnDefinition(
          name: 'badRecords',
          columnType: _isp.ColumnType.jsonb,
          isNullable: true,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson?',
        ),
        _isp.ColumnDefinition(
          name: 'knownIds',
          columnType: _isp.ColumnType.jsonb,
          isNullable: true,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson?',
        ),
        _isp.ColumnDefinition(
          name: 'fieldCheck',
          columnType: _isp.ColumnType.jsonb,
          isNullable: true,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_import_started_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'startedAt',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_market_group',
      dartName: 'SdeMarketGroup',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'parentGroupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'hasTypes',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'iconId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_market_group_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_meta_group',
      dartName: 'SdeMetaGroup',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'iconId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_meta_group_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_record',
      dartName: 'SdeRecord',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'file',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'line',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'key',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'String',
        ),
        _isp.ColumnDefinition(
          name: 'record',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_record_build_file_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'file',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_region',
      dartName: 'SdeRegion',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'factionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_region_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_setting_write',
      dartName: 'SdeSettingWrite',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'writeId',
          columnType: _isp.ColumnType.uuid,
          isNullable: false,
          dartType: 'UuidValue',
        ),
        _isp.ColumnDefinition(
          name: 'autoUpdate',
          columnType: _isp.ColumnType.boolean,
          isNullable: false,
          dartType: 'bool',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_setting_write__writeId__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'writeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_solar_system',
      dartName: 'SdeSolarSystem',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'constellationId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'regionId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'securityStatus',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: true,
          dartType: 'double?',
        ),
        _isp.ColumnDefinition(
          name: 'securityClass',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_solar_system_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_switch',
      dartName: 'SdeSwitch',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'kind',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeSwitchKind',
        ),
        _isp.ColumnDefinition(
          name: 'fromBuild',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'toBuild',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'at',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'outcome',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SdeSwitchOutcome',
        ),
        _isp.ColumnDefinition(
          name: 'failureReason',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_switch_at_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'at',
            ),
          ],
          type: 'btree',
          isUnique: false,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_type',
      dartName: 'SdeType',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'groupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'name',
          columnType: _isp.ColumnType.text,
          isNullable: true,
          dartType: 'String?',
        ),
        _isp.ColumnDefinition(
          name: 'published',
          columnType: _isp.ColumnType.boolean,
          isNullable: true,
          dartType: 'bool?',
        ),
        _isp.ColumnDefinition(
          name: 'volume',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: true,
          dartType: 'double?',
        ),
        _isp.ColumnDefinition(
          name: 'capacity',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: true,
          dartType: 'double?',
        ),
        _isp.ColumnDefinition(
          name: 'portionSize',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'mass',
          columnType: _isp.ColumnType.doublePrecision,
          isNullable: true,
          dartType: 'double?',
        ),
        _isp.ColumnDefinition(
          name: 'marketGroupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'metaGroupId',
          columnType: _isp.ColumnType.bigint,
          isNullable: true,
          dartType: 'int?',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_type_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sde_type_dogma',
      dartName: 'SdeTypeDogma',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'build',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'sdeId',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'raw',
          columnType: _isp.ColumnType.jsonb,
          isNullable: false,
          dartType: 'package:kaname_core/kaname_core.dart:SdeJson',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sde_type_dogma_build_sde_id_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'build',
            ),
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'sdeId',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
    _isp.TableDefinition(
      name: 'sharing_policy_version',
      dartName: 'SharingPolicyVersionRow',
      schema: 'public',
      module: 'kaname',
      columns: [
        _isp.ColumnDefinition(
          name: 'id',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int?',
          columnDefault: 'serial',
        ),
        _isp.ColumnDefinition(
          name: 'version',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'createdAt',
          columnType: _isp.ColumnType.timestampWithoutTimeZone,
          isNullable: false,
          dartType: 'DateTime',
        ),
        _isp.ColumnDefinition(
          name: 'source',
          columnType: _isp.ColumnType.text,
          isNullable: false,
          dartType: 'protocol:SharingPolicySource',
        ),
        _isp.ColumnDefinition(
          name: 'esiRevision',
          columnType: _isp.ColumnType.bigint,
          isNullable: false,
          dartType: 'int',
        ),
        _isp.ColumnDefinition(
          name: 'rules',
          columnType: _isp.ColumnType.json,
          isNullable: false,
          dartType: 'List<protocol:SharingRule>',
        ),
      ],
      foreignKeys: [],
      indexes: [
        _isp.IndexDefinition(
          indexName: 'sharing_policy_version__version__unique_idx',
          tableSpace: null,
          elements: [
            _isp.IndexElementDefinition(
              type: _isp.IndexElementDefinitionType.column,
              definition: 'version',
            ),
          ],
          type: 'btree',
          isUnique: true,
          isPrimary: false,
        ),
      ],
      managed: true,
    ),
  ];

  static String? getClassNameFromObjectJson(dynamic data) =>
      _is.ProtocolDeserialization.readClassName(data);

  @override
  T deserialize<T>(dynamic data, [Type? t]) {
    t ??= T;
    final rawDataClassName = _is.ProtocolDeserialization.readClassName(data);
    final dataClassName = rawDataClassName;
    if (dataClassName != null && dataClassName != getClassNameForType(t)) {
      try {
        return deserializeByClassName({
          'className': dataClassName,
          'data': data,
        });
      } on _is.DeserializationClassNameNotFoundException catch (_) {
        // If the className is not recognized (e.g., older client receiving
        // data with a new subtype), fall back to deserializing without the
        // className, using the expected type T.
      }
    }

    if (t == _ikbotfaf.AccessGroup) {
      return _ikbotfaf.AccessGroup.fromJson(data) as T;
    }
    if (t == _irf8v73i.AccessGroupGrantRow) {
      return _irf8v73i.AccessGroupGrantRow.fromJson(data) as T;
    }
    if (t == _idpifg6k.AccessGroupManagerRow) {
      return _idpifg6k.AccessGroupManagerRow.fromJson(data) as T;
    }
    if (t == _ifdezmml.AccessGroupMemberRow) {
      return _ifdezmml.AccessGroupMemberRow.fromJson(data) as T;
    }
    if (t == _iip08w1f.AccessGroupPage) {
      return _iip08w1f.AccessGroupPage.fromJson(data) as T;
    }
    if (t == _icr094ng.AccessGroupRow) {
      return _icr094ng.AccessGroupRow.fromJson(data) as T;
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
    if (t == _ifvyshdx.GroupSearchWindowRow) {
      return _ifvyshdx.GroupSearchWindowRow.fromJson(data) as T;
    }
    if (t == _igvsm1mv.GroupSessionRow) {
      return _igvsm1mv.GroupSessionRow.fromJson(data) as T;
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
    if (t == _iwdn9x44.AffiliationFirstKnownArgs) {
      return _iwdn9x44.AffiliationFirstKnownArgs.fromJson(data) as T;
    }
    if (t == _i8vb6afp.AffiliationSweepArgs) {
      return _i8vb6afp.AffiliationSweepArgs.fromJson(data) as T;
    }
    if (t == _ir16nlj1.CharacterAffiliationRow) {
      return _ir16nlj1.CharacterAffiliationRow.fromJson(data) as T;
    }
    if (t == _iqs4md3s.EsiCallLogCursor) {
      return _iqs4md3s.EsiCallLogCursor.fromJson(data) as T;
    }
    if (t == _ifsmg7bk.EsiCallLogRow) {
      return _ifsmg7bk.EsiCallLogRow.fromJson(data) as T;
    }
    if (t == _ilr2byja.EsiCallLogExclusionRow) {
      return _ilr2byja.EsiCallLogExclusionRow.fromJson(data) as T;
    }
    if (t == _iuknwcy9.EsiCallLogReceipt) {
      return _iuknwcy9.EsiCallLogReceipt.fromJson(data) as T;
    }
    if (t == _iiojdgzp.EsiCallLogPage) {
      return _iiojdgzp.EsiCallLogPage.fromJson(data) as T;
    }
    if (t == _iot6nyup.EsiCallLogSealRow) {
      return _iot6nyup.EsiCallLogSealRow.fromJson(data) as T;
    }
    if (t == _iy73o4xt.EsiRouteCount) {
      return _iy73o4xt.EsiRouteCount.fromJson(data) as T;
    }
    if (t == _ikoz4zoy.EsiRouteCountPage) {
      return _ikoz4zoy.EsiRouteCountPage.fromJson(data) as T;
    }
    if (t == _iynhzf32.EsiTokenVaultRow) {
      return _iynhzf32.EsiTokenVaultRow.fromJson(data) as T;
    }
    if (t == _i59p56h3.MemberAccountMutation) {
      return _i59p56h3.MemberAccountMutation.fromJson(data) as T;
    }
    if (t == _ix3luxw6.MemberAccountRow) {
      return _ix3luxw6.MemberAccountRow.fromJson(data) as T;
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
    if (t == _idzz7lja.SsoHolderRow) {
      return _idzz7lja.SsoHolderRow.fromJson(data) as T;
    }
    if (t == _i5h09tn7.SsoIdentityRow) {
      return _i5h09tn7.SsoIdentityRow.fromJson(data) as T;
    }
    if (t == _iach3bls.SsoOptInRow) {
      return _iach3bls.SsoOptInRow.fromJson(data) as T;
    }
    if (t == _iuhy3ot8.SsoSessionRow) {
      return _iuhy3ot8.SsoSessionRow.fromJson(data) as T;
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
    if (t == _ic3jityj.SharingPolicyVersionRow) {
      return _ic3jityj.SharingPolicyVersionRow.fromJson(data) as T;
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
    if (t == _i3kpj3vw.SdeAdminOperation) {
      return _i3kpj3vw.SdeAdminOperation.fromJson(data) as T;
    }
    if (t == _ix7ishv7.SdeAdminOperationKind) {
      return _ix7ishv7.SdeAdminOperationKind.fromJson(data) as T;
    }
    if (t == _iowegcqg.SdeAdminOperationOutcome) {
      return _iowegcqg.SdeAdminOperationOutcome.fromJson(data) as T;
    }
    if (t == _ircfs8pk.SdeAdminOperationState) {
      return _ircfs8pk.SdeAdminOperationState.fromJson(data) as T;
    }
    if (t == _iqvvlz0n.SdeBuild) {
      return _iqvvlz0n.SdeBuild.fromJson(data) as T;
    }
    if (t == _i6rvvlmq.SdeBuildDiff) {
      return _i6rvvlmq.SdeBuildDiff.fromJson(data) as T;
    }
    if (t == _iby3hddy.SdeBuildDiffOutcome) {
      return _iby3hddy.SdeBuildDiffOutcome.fromJson(data) as T;
    }
    if (t == _i50j729j.SdeBuildRevision) {
      return _i50j729j.SdeBuildRevision.fromJson(data) as T;
    }
    if (t == _isyk7irp.SdeBuildState) {
      return _isyk7irp.SdeBuildState.fromJson(data) as T;
    }
    if (t == _ijqwsv4v.SdeBundle) {
      return _ijqwsv4v.SdeBundle.fromJson(data) as T;
    }
    if (t == _imonpi0j.SdeBundleBytes) {
      return _imonpi0j.SdeBundleBytes.fromJson(data) as T;
    }
    if (t == _iquqzrxf.SdeBundleOutcome) {
      return _iquqzrxf.SdeBundleOutcome.fromJson(data) as T;
    }
    if (t == _ig50l1bg.SdeCheck) {
      return _ig50l1bg.SdeCheck.fromJson(data) as T;
    }
    if (t == _illgk9kj.SdeCheckOutcome) {
      return _illgk9kj.SdeCheckOutcome.fromJson(data) as T;
    }
    if (t == _i74jtrdv.SdeCheckTrigger) {
      return _i74jtrdv.SdeCheckTrigger.fromJson(data) as T;
    }
    if (t == _iucgsa1v.SdeImport) {
      return _iucgsa1v.SdeImport.fromJson(data) as T;
    }
    if (t == _is3f4xcr.SdeImportOutcome) {
      return _is3f4xcr.SdeImportOutcome.fromJson(data) as T;
    }
    if (t == _ice2slzs.SdeImportSource) {
      return _ice2slzs.SdeImportSource.fromJson(data) as T;
    }
    if (t == _i9m0mwcw.SdeRecord) {
      return _i9m0mwcw.SdeRecord.fromJson(data) as T;
    }
    if (t == _i8e26cin.SdeSettingWrite) {
      return _i8e26cin.SdeSettingWrite.fromJson(data) as T;
    }
    if (t == _itdhfbzo.SdeSwitch) {
      return _itdhfbzo.SdeSwitch.fromJson(data) as T;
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
    if (t == _ia9vf0pu.SdeCategory) {
      return _ia9vf0pu.SdeCategory.fromJson(data) as T;
    }
    if (t == _i99obepy.SdeConstellation) {
      return _i99obepy.SdeConstellation.fromJson(data) as T;
    }
    if (t == _ighsxk4r.SdeDogmaAttribute) {
      return _ighsxk4r.SdeDogmaAttribute.fromJson(data) as T;
    }
    if (t == _ij6v2kiw.SdeDogmaAttributeCategory) {
      return _ij6v2kiw.SdeDogmaAttributeCategory.fromJson(data) as T;
    }
    if (t == _ixeydgad.SdeDogmaEffect) {
      return _ixeydgad.SdeDogmaEffect.fromJson(data) as T;
    }
    if (t == _iybgpetd.SdeDogmaUnit) {
      return _iybgpetd.SdeDogmaUnit.fromJson(data) as T;
    }
    if (t == _iwdgrmzb.SdeGroup) {
      return _iwdgrmzb.SdeGroup.fromJson(data) as T;
    }
    if (t == _izn7xnfb.SdeMarketGroup) {
      return _izn7xnfb.SdeMarketGroup.fromJson(data) as T;
    }
    if (t == _i3etkb2u.SdeMetaGroup) {
      return _i3etkb2u.SdeMetaGroup.fromJson(data) as T;
    }
    if (t == _ioiqjh1t.SdeRegion) {
      return _ioiqjh1t.SdeRegion.fromJson(data) as T;
    }
    if (t == _iataywh8.SdeSolarSystem) {
      return _iataywh8.SdeSolarSystem.fromJson(data) as T;
    }
    if (t == _i19vm38w.SdeType) {
      return _i19vm38w.SdeType.fromJson(data) as T;
    }
    if (t == _ib14m8bx.SdeTypeDogma) {
      return _ib14m8bx.SdeTypeDogma.fromJson(data) as T;
    }
    if (t == _is.getType<_ikbotfaf.AccessGroup?>()) {
      return (data != null ? _ikbotfaf.AccessGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_irf8v73i.AccessGroupGrantRow?>()) {
      return (data != null
              ? _irf8v73i.AccessGroupGrantRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_idpifg6k.AccessGroupManagerRow?>()) {
      return (data != null
              ? _idpifg6k.AccessGroupManagerRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ifdezmml.AccessGroupMemberRow?>()) {
      return (data != null
              ? _ifdezmml.AccessGroupMemberRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iip08w1f.AccessGroupPage?>()) {
      return (data != null ? _iip08w1f.AccessGroupPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_icr094ng.AccessGroupRow?>()) {
      return (data != null ? _icr094ng.AccessGroupRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i78tv8xp.AccessMutation?>()) {
      return (data != null ? _i78tv8xp.AccessMutation.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ibx5r530.AccessStatus?>()) {
      return (data != null ? _ibx5r530.AccessStatus.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_is7ocexd.AccessSummary?>()) {
      return (data != null ? _is7ocexd.AccessSummary.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i2nhbfac.AffiliationSweepPhase?>()) {
      return (data != null
              ? _i2nhbfac.AffiliationSweepPhase.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ip5mzj1b.AffiliationSweepReport?>()) {
      return (data != null
              ? _ip5mzj1b.AffiliationSweepReport.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iszpfbxw.GroupAccount?>()) {
      return (data != null ? _iszpfbxw.GroupAccount.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ija2029b.GroupIssue?>()) {
      return (data != null ? _ija2029b.GroupIssue.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqyf05dr.GroupMatch?>()) {
      return (data != null ? _iqyf05dr.GroupMatch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i4vz47vb.GroupPeople?>()) {
      return (data != null ? _i4vz47vb.GroupPeople.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iktvle3r.GroupPerson?>()) {
      return (data != null ? _iktvle3r.GroupPerson.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ixupbf8f.GroupRole?>()) {
      return (data != null ? _ixupbf8f.GroupRole.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i0hcgnlz.GroupSearch?>()) {
      return (data != null ? _i0hcgnlz.GroupSearch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ifvyshdx.GroupSearchWindowRow?>()) {
      return (data != null
              ? _ifvyshdx.GroupSearchWindowRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_igvsm1mv.GroupSessionRow?>()) {
      return (data != null ? _igvsm1mv.GroupSessionRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihre4y6x.InstallNameState?>()) {
      return (data != null ? _ihre4y6x.InstallNameState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i6plhi8v.InstallPolicyKind?>()) {
      return (data != null ? _i6plhi8v.InstallPolicyKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ihow3ceo.InstalledPolicyPage?>()) {
      return (data != null
              ? _ihow3ceo.InstalledPolicyPage.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iy5qnugu.InstalledPolicyRow?>()) {
      return (data != null ? _iy5qnugu.InstalledPolicyRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iupic5us.InstalledPolicySelector?>()) {
      return (data != null
              ? _iupic5us.InstalledPolicySelector.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iao2amgy.InstalledTreeKind?>()) {
      return (data != null ? _iao2amgy.InstalledTreeKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iwdn9x44.AffiliationFirstKnownArgs?>()) {
      return (data != null
              ? _iwdn9x44.AffiliationFirstKnownArgs.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i8vb6afp.AffiliationSweepArgs?>()) {
      return (data != null
              ? _i8vb6afp.AffiliationSweepArgs.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ir16nlj1.CharacterAffiliationRow?>()) {
      return (data != null
              ? _ir16nlj1.CharacterAffiliationRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iqs4md3s.EsiCallLogCursor?>()) {
      return (data != null ? _iqs4md3s.EsiCallLogCursor.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifsmg7bk.EsiCallLogRow?>()) {
      return (data != null ? _ifsmg7bk.EsiCallLogRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ilr2byja.EsiCallLogExclusionRow?>()) {
      return (data != null
              ? _ilr2byja.EsiCallLogExclusionRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iuknwcy9.EsiCallLogReceipt?>()) {
      return (data != null ? _iuknwcy9.EsiCallLogReceipt.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iiojdgzp.EsiCallLogPage?>()) {
      return (data != null ? _iiojdgzp.EsiCallLogPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iot6nyup.EsiCallLogSealRow?>()) {
      return (data != null ? _iot6nyup.EsiCallLogSealRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iy73o4xt.EsiRouteCount?>()) {
      return (data != null ? _iy73o4xt.EsiRouteCount.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ikoz4zoy.EsiRouteCountPage?>()) {
      return (data != null ? _ikoz4zoy.EsiRouteCountPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iynhzf32.EsiTokenVaultRow?>()) {
      return (data != null ? _iynhzf32.EsiTokenVaultRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i59p56h3.MemberAccountMutation?>()) {
      return (data != null
              ? _i59p56h3.MemberAccountMutation.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ix3luxw6.MemberAccountRow?>()) {
      return (data != null ? _ix3luxw6.MemberAccountRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_imvcpcvn.MemberAccountStatus?>()) {
      return (data != null
              ? _imvcpcvn.MemberAccountStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iksgacqv.MemberAffiliation?>()) {
      return (data != null ? _iksgacqv.MemberAffiliation.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ixvgfduz.MemberCharacter?>()) {
      return (data != null ? _ixvgfduz.MemberCharacter.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_if1eutsr.MemberRosterPage?>()) {
      return (data != null ? _if1eutsr.MemberRosterPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_il40m74f.MemberRosterStatus?>()) {
      return (data != null ? _il40m74f.MemberRosterStatus.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_igipkeh7.MemberState?>()) {
      return (data != null ? _igipkeh7.MemberState.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i7ioucgl.OrderedCharacter?>()) {
      return (data != null ? _i7ioucgl.OrderedCharacter.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ijjgmgbu.OrderedRosterPage?>()) {
      return (data != null ? _ijjgmgbu.OrderedRosterPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ivdk79l1.OrderedRosterStatus?>()) {
      return (data != null
              ? _ivdk79l1.OrderedRosterStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iqes4upk.OrganisationLabel?>()) {
      return (data != null ? _iqes4upk.OrganisationLabel.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ik0l3spy.RosterAccess?>()) {
      return (data != null ? _ik0l3spy.RosterAccess.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1aan681.RosterReading?>()) {
      return (data != null ? _i1aan681.RosterReading.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_idzz7lja.SsoHolderRow?>()) {
      return (data != null ? _idzz7lja.SsoHolderRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i5h09tn7.SsoIdentityRow?>()) {
      return (data != null ? _i5h09tn7.SsoIdentityRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iach3bls.SsoOptInRow?>()) {
      return (data != null ? _iach3bls.SsoOptInRow.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iuhy3ot8.SsoSessionRow?>()) {
      return (data != null ? _iuhy3ot8.SsoSessionRow.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iztepymd.DependencyStatus?>()) {
      return (data != null ? _iztepymd.DependencyStatus.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_if75m2mz.HealthReport?>()) {
      return (data != null ? _if75m2mz.HealthReport.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6rm9so5.SharingGroup?>()) {
      return (data != null ? _i6rm9so5.SharingGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imed2386.SharingGroupPage?>()) {
      return (data != null ? _imed2386.SharingGroupPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_igjxdexe.SharingKind?>()) {
      return (data != null ? _igjxdexe.SharingKind.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i1oz15tl.SharingLevel?>()) {
      return (data != null ? _i1oz15tl.SharingLevel.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izt4iv4x.SharingPolicyPage?>()) {
      return (data != null ? _izt4iv4x.SharingPolicyPage.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_irm20h39.SharingPolicySave?>()) {
      return (data != null ? _irm20h39.SharingPolicySave.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ifv5ckrk.SharingPolicySource?>()) {
      return (data != null
              ? _ifv5ckrk.SharingPolicySource.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_im8qe4kg.SharingPolicyVersion?>()) {
      return (data != null
              ? _im8qe4kg.SharingPolicyVersion.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ic3jityj.SharingPolicyVersionRow?>()) {
      return (data != null
              ? _ic3jityj.SharingPolicyVersionRow.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ibornvn3.SharingPolicyVersions?>()) {
      return (data != null
              ? _ibornvn3.SharingPolicyVersions.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ijh9oll7.SharingRule?>()) {
      return (data != null ? _ijh9oll7.SharingRule.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ic9ej3uy.SharingSaveOutcome?>()) {
      return (data != null ? _ic9ej3uy.SharingSaveOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iyccfpu2.AdminAnswer?>()) {
      return (data != null ? _iyccfpu2.AdminAnswer.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6gkafob.AdminAnswerOutcome?>()) {
      return (data != null ? _i6gkafob.AdminAnswerOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i7odid2e.AdminOperationAnswer?>()) {
      return (data != null
              ? _i7odid2e.AdminOperationAnswer.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ibihcb51.AdminOperationReadState?>()) {
      return (data != null
              ? _ibihcb51.AdminOperationReadState.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iduf9i0n.AdminOperationView?>()) {
      return (data != null ? _iduf9i0n.AdminOperationView.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iothyv29.BundleAnnouncementNamed?>()) {
      return (data != null
              ? _iothyv29.BundleAnnouncementNamed.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iothyv29.BundleAnnouncementNone?>()) {
      return (data != null
              ? _iothyv29.BundleAnnouncementNone.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iotz1o7l.NoWrites?>()) {
      return (data != null ? _iotz1o7l.NoWrites.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i0rvs1mg.PublicReason?>()) {
      return (data != null ? _i0rvs1mg.PublicReason.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i3kpj3vw.SdeAdminOperation?>()) {
      return (data != null ? _i3kpj3vw.SdeAdminOperation.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ix7ishv7.SdeAdminOperationKind?>()) {
      return (data != null
              ? _ix7ishv7.SdeAdminOperationKind.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iowegcqg.SdeAdminOperationOutcome?>()) {
      return (data != null
              ? _iowegcqg.SdeAdminOperationOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ircfs8pk.SdeAdminOperationState?>()) {
      return (data != null
              ? _ircfs8pk.SdeAdminOperationState.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iqvvlz0n.SdeBuild?>()) {
      return (data != null ? _iqvvlz0n.SdeBuild.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i6rvvlmq.SdeBuildDiff?>()) {
      return (data != null ? _i6rvvlmq.SdeBuildDiff.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iby3hddy.SdeBuildDiffOutcome?>()) {
      return (data != null
              ? _iby3hddy.SdeBuildDiffOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i50j729j.SdeBuildRevision?>()) {
      return (data != null ? _i50j729j.SdeBuildRevision.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_isyk7irp.SdeBuildState?>()) {
      return (data != null ? _isyk7irp.SdeBuildState.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ijqwsv4v.SdeBundle?>()) {
      return (data != null ? _ijqwsv4v.SdeBundle.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_imonpi0j.SdeBundleBytes?>()) {
      return (data != null ? _imonpi0j.SdeBundleBytes.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iquqzrxf.SdeBundleOutcome?>()) {
      return (data != null ? _iquqzrxf.SdeBundleOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ig50l1bg.SdeCheck?>()) {
      return (data != null ? _ig50l1bg.SdeCheck.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_illgk9kj.SdeCheckOutcome?>()) {
      return (data != null ? _illgk9kj.SdeCheckOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i74jtrdv.SdeCheckTrigger?>()) {
      return (data != null ? _i74jtrdv.SdeCheckTrigger.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iucgsa1v.SdeImport?>()) {
      return (data != null ? _iucgsa1v.SdeImport.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_is3f4xcr.SdeImportOutcome?>()) {
      return (data != null ? _is3f4xcr.SdeImportOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ice2slzs.SdeImportSource?>()) {
      return (data != null ? _ice2slzs.SdeImportSource.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i9m0mwcw.SdeRecord?>()) {
      return (data != null ? _i9m0mwcw.SdeRecord.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i8e26cin.SdeSettingWrite?>()) {
      return (data != null ? _i8e26cin.SdeSettingWrite.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_itdhfbzo.SdeSwitch?>()) {
      return (data != null ? _itdhfbzo.SdeSwitch.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iqktcwf1.SdeSwitchKind?>()) {
      return (data != null ? _iqktcwf1.SdeSwitchKind.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_icb88h1v.SdeSwitchOutcome?>()) {
      return (data != null ? _icb88h1v.SdeSwitchOutcome.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iotz1o7l.WriteRevision?>()) {
      return (data != null ? _iotz1o7l.WriteRevision.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_imfnodj2.StaticDataCcpLatest?>()) {
      return (data != null
              ? _imfnodj2.StaticDataCcpLatest.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_icn4k5zk.StaticDataChangeReport?>()) {
      return (data != null
              ? _icn4k5zk.StaticDataChangeReport.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i58p74ek.StaticDataCheckStatus?>()) {
      return (data != null
              ? _i58p74ek.StaticDataCheckStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ivtfyb9n.StaticDataDiffStatus?>()) {
      return (data != null
              ? _ivtfyb9n.StaticDataDiffStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_igmz1uai.StaticDataImportStatus?>()) {
      return (data != null
              ? _igmz1uai.StaticDataImportStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i6y7rcpz.StaticDataReportChanges?>()) {
      return (data != null
              ? _i6y7rcpz.StaticDataReportChanges.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iacxd2dw.StaticDataReportFile?>()) {
      return (data != null
              ? _iacxd2dw.StaticDataReportFile.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ijjljno5.StaticDataReportFileStatus?>()) {
      return (data != null
              ? _ijjljno5.StaticDataReportFileStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iixf2rnc.StaticDataReportOutcome?>()) {
      return (data != null
              ? _iixf2rnc.StaticDataReportOutcome.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_i4ollqgk.StaticDataStatus?>()) {
      return (data != null ? _i4ollqgk.StaticDataStatus.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ixbsr0c1.StaticDataStatusUnavailable?>()) {
      return (data != null
              ? _ixbsr0c1.StaticDataStatusUnavailable.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_iidkva5e.StaticDataSwitchStatus?>()) {
      return (data != null
              ? _iidkva5e.StaticDataSwitchStatus.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ia9vf0pu.SdeCategory?>()) {
      return (data != null ? _ia9vf0pu.SdeCategory.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_i99obepy.SdeConstellation?>()) {
      return (data != null ? _i99obepy.SdeConstellation.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ighsxk4r.SdeDogmaAttribute?>()) {
      return (data != null ? _ighsxk4r.SdeDogmaAttribute.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_ij6v2kiw.SdeDogmaAttributeCategory?>()) {
      return (data != null
              ? _ij6v2kiw.SdeDogmaAttributeCategory.fromJson(data)
              : null)
          as T;
    }
    if (t == _is.getType<_ixeydgad.SdeDogmaEffect?>()) {
      return (data != null ? _ixeydgad.SdeDogmaEffect.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_iybgpetd.SdeDogmaUnit?>()) {
      return (data != null ? _iybgpetd.SdeDogmaUnit.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iwdgrmzb.SdeGroup?>()) {
      return (data != null ? _iwdgrmzb.SdeGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_izn7xnfb.SdeMarketGroup?>()) {
      return (data != null ? _izn7xnfb.SdeMarketGroup.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i3etkb2u.SdeMetaGroup?>()) {
      return (data != null ? _i3etkb2u.SdeMetaGroup.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ioiqjh1t.SdeRegion?>()) {
      return (data != null ? _ioiqjh1t.SdeRegion.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_iataywh8.SdeSolarSystem?>()) {
      return (data != null ? _iataywh8.SdeSolarSystem.fromJson(data) : null)
          as T;
    }
    if (t == _is.getType<_i19vm38w.SdeType?>()) {
      return (data != null ? _i19vm38w.SdeType.fromJson(data) : null) as T;
    }
    if (t == _is.getType<_ib14m8bx.SdeTypeDogma?>()) {
      return (data != null ? _ib14m8bx.SdeTypeDogma.fromJson(data) : null) as T;
    }
    if (t == List<String>) {
      return (data as List).map((e) => deserialize<String>(e)).toList() as T;
    }
    if (t == _is.getType<List<String>?>()) {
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
    if (t == List<int>) {
      return (data as List).map((e) => deserialize<int>(e)).toList() as T;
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
    if (t == _is.getType<List<_iqes4upk.OrganisationLabel>?>()) {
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
    if (t == _is.getType<_idp9h2tz.SdeJson?>()) {
      return (data != null ? _idp9h2tz.SdeJson.fromJson(data) : null) as T;
    }
    if (t == _idp9h2tz.SdeJson) {
      return _idp9h2tz.SdeJson.fromJson(data) as T;
    }
    if (t == List<_iacxd2dw.StaticDataReportFile>) {
      return (data as List)
              .map((e) => deserialize<_iacxd2dw.StaticDataReportFile>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<List<_iacxd2dw.StaticDataReportFile>?>()) {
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
    if (t == _is.getType<Map<String, int>?>()) {
      return (data != null
              ? (data as Map).map(
                  (k, v) =>
                      MapEntry(deserialize<String>(k), deserialize<int>(v)),
                )
              : null)
          as T;
    }
    if (t == List<_ic7d2lh9.SharingRule>) {
      return (data as List)
              .map((e) => deserialize<_ic7d2lh9.SharingRule>(e))
              .toList()
          as T;
    }
    if (t == List<_ir1el2qd.OrganisationLabel>) {
      return (data as List)
              .map((e) => deserialize<_ir1el2qd.OrganisationLabel>(e))
              .toList()
          as T;
    }
    if (t == _is.getType<_idp9h2tz.SdeJson?>()) {
      return (data != null ? _idp9h2tz.SdeJson.fromJson(data) : null) as T;
    }
    final modules = deserializationMetadata.modulesForDeserialization(
      t,
      className: rawDataClassName,
    );
    for (final module in modules) {
      try {
        return module.deserialize<T>(data, t);
      } on _is.DeserializationTypeNotFoundException catch (_) {}
    }

    return super.deserialize<T>(data, t);
  }

  static String? getClassNameForType(Type type) {
    return switch (type) {
      _idp9h2tz.SdeJson => 'SdeJson',
      _ikbotfaf.AccessGroup => 'AccessGroup',
      _irf8v73i.AccessGroupGrantRow => 'AccessGroupGrantRow',
      _idpifg6k.AccessGroupManagerRow => 'AccessGroupManagerRow',
      _ifdezmml.AccessGroupMemberRow => 'AccessGroupMemberRow',
      _iip08w1f.AccessGroupPage => 'AccessGroupPage',
      _icr094ng.AccessGroupRow => 'AccessGroupRow',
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
      _ifvyshdx.GroupSearchWindowRow => 'GroupSearchWindowRow',
      _igvsm1mv.GroupSessionRow => 'GroupSessionRow',
      _ihre4y6x.InstallNameState => 'InstallNameState',
      _i6plhi8v.InstallPolicyKind => 'InstallPolicyKind',
      _ihow3ceo.InstalledPolicyPage => 'InstalledPolicyPage',
      _iy5qnugu.InstalledPolicyRow => 'InstalledPolicyRow',
      _iupic5us.InstalledPolicySelector => 'InstalledPolicySelector',
      _iao2amgy.InstalledTreeKind => 'InstalledTreeKind',
      _iwdn9x44.AffiliationFirstKnownArgs => 'AffiliationFirstKnownArgs',
      _i8vb6afp.AffiliationSweepArgs => 'AffiliationSweepArgs',
      _ir16nlj1.CharacterAffiliationRow => 'CharacterAffiliationRow',
      _iqs4md3s.EsiCallLogCursor => 'EsiCallLogCursor',
      _ifsmg7bk.EsiCallLogRow => 'EsiCallLogRow',
      _ilr2byja.EsiCallLogExclusionRow => 'EsiCallLogExclusionRow',
      _iuknwcy9.EsiCallLogReceipt => 'EsiCallLogReceipt',
      _iiojdgzp.EsiCallLogPage => 'EsiCallLogPage',
      _iot6nyup.EsiCallLogSealRow => 'EsiCallLogSealRow',
      _iy73o4xt.EsiRouteCount => 'EsiRouteCount',
      _ikoz4zoy.EsiRouteCountPage => 'EsiRouteCountPage',
      _iynhzf32.EsiTokenVaultRow => 'EsiTokenVaultRow',
      _i59p56h3.MemberAccountMutation => 'MemberAccountMutation',
      _ix3luxw6.MemberAccountRow => 'MemberAccountRow',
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
      _idzz7lja.SsoHolderRow => 'SsoHolderRow',
      _i5h09tn7.SsoIdentityRow => 'SsoIdentityRow',
      _iach3bls.SsoOptInRow => 'SsoOptInRow',
      _iuhy3ot8.SsoSessionRow => 'SsoSessionRow',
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
      _ic3jityj.SharingPolicyVersionRow => 'SharingPolicyVersionRow',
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
      _i3kpj3vw.SdeAdminOperation => 'SdeAdminOperation',
      _ix7ishv7.SdeAdminOperationKind => 'SdeAdminOperationKind',
      _iowegcqg.SdeAdminOperationOutcome => 'SdeAdminOperationOutcome',
      _ircfs8pk.SdeAdminOperationState => 'SdeAdminOperationState',
      _iqvvlz0n.SdeBuild => 'SdeBuild',
      _i6rvvlmq.SdeBuildDiff => 'SdeBuildDiff',
      _iby3hddy.SdeBuildDiffOutcome => 'SdeBuildDiffOutcome',
      _i50j729j.SdeBuildRevision => 'SdeBuildRevision',
      _isyk7irp.SdeBuildState => 'SdeBuildState',
      _ijqwsv4v.SdeBundle => 'SdeBundle',
      _imonpi0j.SdeBundleBytes => 'SdeBundleBytes',
      _iquqzrxf.SdeBundleOutcome => 'SdeBundleOutcome',
      _ig50l1bg.SdeCheck => 'SdeCheck',
      _illgk9kj.SdeCheckOutcome => 'SdeCheckOutcome',
      _i74jtrdv.SdeCheckTrigger => 'SdeCheckTrigger',
      _iucgsa1v.SdeImport => 'SdeImport',
      _is3f4xcr.SdeImportOutcome => 'SdeImportOutcome',
      _ice2slzs.SdeImportSource => 'SdeImportSource',
      _i9m0mwcw.SdeRecord => 'SdeRecord',
      _i8e26cin.SdeSettingWrite => 'SdeSettingWrite',
      _itdhfbzo.SdeSwitch => 'SdeSwitch',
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
      _ia9vf0pu.SdeCategory => 'SdeCategory',
      _i99obepy.SdeConstellation => 'SdeConstellation',
      _ighsxk4r.SdeDogmaAttribute => 'SdeDogmaAttribute',
      _ij6v2kiw.SdeDogmaAttributeCategory => 'SdeDogmaAttributeCategory',
      _ixeydgad.SdeDogmaEffect => 'SdeDogmaEffect',
      _iybgpetd.SdeDogmaUnit => 'SdeDogmaUnit',
      _iwdgrmzb.SdeGroup => 'SdeGroup',
      _izn7xnfb.SdeMarketGroup => 'SdeMarketGroup',
      _i3etkb2u.SdeMetaGroup => 'SdeMetaGroup',
      _ioiqjh1t.SdeRegion => 'SdeRegion',
      _iataywh8.SdeSolarSystem => 'SdeSolarSystem',
      _i19vm38w.SdeType => 'SdeType',
      _ib14m8bx.SdeTypeDogma => 'SdeTypeDogma',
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
      case _irf8v73i.AccessGroupGrantRow():
        return 'AccessGroupGrantRow';
      case _idpifg6k.AccessGroupManagerRow():
        return 'AccessGroupManagerRow';
      case _ifdezmml.AccessGroupMemberRow():
        return 'AccessGroupMemberRow';
      case _iip08w1f.AccessGroupPage():
        return 'AccessGroupPage';
      case _icr094ng.AccessGroupRow():
        return 'AccessGroupRow';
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
      case _ifvyshdx.GroupSearchWindowRow():
        return 'GroupSearchWindowRow';
      case _igvsm1mv.GroupSessionRow():
        return 'GroupSessionRow';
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
      case _iwdn9x44.AffiliationFirstKnownArgs():
        return 'AffiliationFirstKnownArgs';
      case _i8vb6afp.AffiliationSweepArgs():
        return 'AffiliationSweepArgs';
      case _ir16nlj1.CharacterAffiliationRow():
        return 'CharacterAffiliationRow';
      case _iqs4md3s.EsiCallLogCursor():
        return 'EsiCallLogCursor';
      case _ifsmg7bk.EsiCallLogRow():
        return 'EsiCallLogRow';
      case _ilr2byja.EsiCallLogExclusionRow():
        return 'EsiCallLogExclusionRow';
      case _iuknwcy9.EsiCallLogReceipt():
        return 'EsiCallLogReceipt';
      case _iiojdgzp.EsiCallLogPage():
        return 'EsiCallLogPage';
      case _iot6nyup.EsiCallLogSealRow():
        return 'EsiCallLogSealRow';
      case _iy73o4xt.EsiRouteCount():
        return 'EsiRouteCount';
      case _ikoz4zoy.EsiRouteCountPage():
        return 'EsiRouteCountPage';
      case _iynhzf32.EsiTokenVaultRow():
        return 'EsiTokenVaultRow';
      case _i59p56h3.MemberAccountMutation():
        return 'MemberAccountMutation';
      case _ix3luxw6.MemberAccountRow():
        return 'MemberAccountRow';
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
      case _idzz7lja.SsoHolderRow():
        return 'SsoHolderRow';
      case _i5h09tn7.SsoIdentityRow():
        return 'SsoIdentityRow';
      case _iach3bls.SsoOptInRow():
        return 'SsoOptInRow';
      case _iuhy3ot8.SsoSessionRow():
        return 'SsoSessionRow';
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
      case _ic3jityj.SharingPolicyVersionRow():
        return 'SharingPolicyVersionRow';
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
      case _i3kpj3vw.SdeAdminOperation():
        return 'SdeAdminOperation';
      case _ix7ishv7.SdeAdminOperationKind():
        return 'SdeAdminOperationKind';
      case _iowegcqg.SdeAdminOperationOutcome():
        return 'SdeAdminOperationOutcome';
      case _ircfs8pk.SdeAdminOperationState():
        return 'SdeAdminOperationState';
      case _iqvvlz0n.SdeBuild():
        return 'SdeBuild';
      case _i6rvvlmq.SdeBuildDiff():
        return 'SdeBuildDiff';
      case _iby3hddy.SdeBuildDiffOutcome():
        return 'SdeBuildDiffOutcome';
      case _i50j729j.SdeBuildRevision():
        return 'SdeBuildRevision';
      case _isyk7irp.SdeBuildState():
        return 'SdeBuildState';
      case _ijqwsv4v.SdeBundle():
        return 'SdeBundle';
      case _imonpi0j.SdeBundleBytes():
        return 'SdeBundleBytes';
      case _iquqzrxf.SdeBundleOutcome():
        return 'SdeBundleOutcome';
      case _ig50l1bg.SdeCheck():
        return 'SdeCheck';
      case _illgk9kj.SdeCheckOutcome():
        return 'SdeCheckOutcome';
      case _i74jtrdv.SdeCheckTrigger():
        return 'SdeCheckTrigger';
      case _iucgsa1v.SdeImport():
        return 'SdeImport';
      case _is3f4xcr.SdeImportOutcome():
        return 'SdeImportOutcome';
      case _ice2slzs.SdeImportSource():
        return 'SdeImportSource';
      case _i9m0mwcw.SdeRecord():
        return 'SdeRecord';
      case _i8e26cin.SdeSettingWrite():
        return 'SdeSettingWrite';
      case _itdhfbzo.SdeSwitch():
        return 'SdeSwitch';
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
      case _ia9vf0pu.SdeCategory():
        return 'SdeCategory';
      case _i99obepy.SdeConstellation():
        return 'SdeConstellation';
      case _ighsxk4r.SdeDogmaAttribute():
        return 'SdeDogmaAttribute';
      case _ij6v2kiw.SdeDogmaAttributeCategory():
        return 'SdeDogmaAttributeCategory';
      case _ixeydgad.SdeDogmaEffect():
        return 'SdeDogmaEffect';
      case _iybgpetd.SdeDogmaUnit():
        return 'SdeDogmaUnit';
      case _iwdgrmzb.SdeGroup():
        return 'SdeGroup';
      case _izn7xnfb.SdeMarketGroup():
        return 'SdeMarketGroup';
      case _i3etkb2u.SdeMetaGroup():
        return 'SdeMetaGroup';
      case _ioiqjh1t.SdeRegion():
        return 'SdeRegion';
      case _iataywh8.SdeSolarSystem():
        return 'SdeSolarSystem';
      case _i19vm38w.SdeType():
        return 'SdeType';
      case _ib14m8bx.SdeTypeDogma():
        return 'SdeTypeDogma';
    }
    className = _isp.Protocol().getClassNameForObject(data);
    if (className != null) {
      return className.contains('.') ? className : 'serverpod.$className';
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
    if (dataClassName == 'AccessGroupGrantRow') {
      return deserialize<_irf8v73i.AccessGroupGrantRow>(data['data']);
    }
    if (dataClassName == 'AccessGroupManagerRow') {
      return deserialize<_idpifg6k.AccessGroupManagerRow>(data['data']);
    }
    if (dataClassName == 'AccessGroupMemberRow') {
      return deserialize<_ifdezmml.AccessGroupMemberRow>(data['data']);
    }
    if (dataClassName == 'AccessGroupPage') {
      return deserialize<_iip08w1f.AccessGroupPage>(data['data']);
    }
    if (dataClassName == 'AccessGroupRow') {
      return deserialize<_icr094ng.AccessGroupRow>(data['data']);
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
    if (dataClassName == 'GroupSearchWindowRow') {
      return deserialize<_ifvyshdx.GroupSearchWindowRow>(data['data']);
    }
    if (dataClassName == 'GroupSessionRow') {
      return deserialize<_igvsm1mv.GroupSessionRow>(data['data']);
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
    if (dataClassName == 'AffiliationFirstKnownArgs') {
      return deserialize<_iwdn9x44.AffiliationFirstKnownArgs>(data['data']);
    }
    if (dataClassName == 'AffiliationSweepArgs') {
      return deserialize<_i8vb6afp.AffiliationSweepArgs>(data['data']);
    }
    if (dataClassName == 'CharacterAffiliationRow') {
      return deserialize<_ir16nlj1.CharacterAffiliationRow>(data['data']);
    }
    if (dataClassName == 'EsiCallLogCursor') {
      return deserialize<_iqs4md3s.EsiCallLogCursor>(data['data']);
    }
    if (dataClassName == 'EsiCallLogRow') {
      return deserialize<_ifsmg7bk.EsiCallLogRow>(data['data']);
    }
    if (dataClassName == 'EsiCallLogExclusionRow') {
      return deserialize<_ilr2byja.EsiCallLogExclusionRow>(data['data']);
    }
    if (dataClassName == 'EsiCallLogReceipt') {
      return deserialize<_iuknwcy9.EsiCallLogReceipt>(data['data']);
    }
    if (dataClassName == 'EsiCallLogPage') {
      return deserialize<_iiojdgzp.EsiCallLogPage>(data['data']);
    }
    if (dataClassName == 'EsiCallLogSealRow') {
      return deserialize<_iot6nyup.EsiCallLogSealRow>(data['data']);
    }
    if (dataClassName == 'EsiRouteCount') {
      return deserialize<_iy73o4xt.EsiRouteCount>(data['data']);
    }
    if (dataClassName == 'EsiRouteCountPage') {
      return deserialize<_ikoz4zoy.EsiRouteCountPage>(data['data']);
    }
    if (dataClassName == 'EsiTokenVaultRow') {
      return deserialize<_iynhzf32.EsiTokenVaultRow>(data['data']);
    }
    if (dataClassName == 'MemberAccountMutation') {
      return deserialize<_i59p56h3.MemberAccountMutation>(data['data']);
    }
    if (dataClassName == 'MemberAccountRow') {
      return deserialize<_ix3luxw6.MemberAccountRow>(data['data']);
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
    if (dataClassName == 'SsoHolderRow') {
      return deserialize<_idzz7lja.SsoHolderRow>(data['data']);
    }
    if (dataClassName == 'SsoIdentityRow') {
      return deserialize<_i5h09tn7.SsoIdentityRow>(data['data']);
    }
    if (dataClassName == 'SsoOptInRow') {
      return deserialize<_iach3bls.SsoOptInRow>(data['data']);
    }
    if (dataClassName == 'SsoSessionRow') {
      return deserialize<_iuhy3ot8.SsoSessionRow>(data['data']);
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
    if (dataClassName == 'SharingPolicyVersionRow') {
      return deserialize<_ic3jityj.SharingPolicyVersionRow>(data['data']);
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
    if (dataClassName == 'SdeAdminOperation') {
      return deserialize<_i3kpj3vw.SdeAdminOperation>(data['data']);
    }
    if (dataClassName == 'SdeAdminOperationKind') {
      return deserialize<_ix7ishv7.SdeAdminOperationKind>(data['data']);
    }
    if (dataClassName == 'SdeAdminOperationOutcome') {
      return deserialize<_iowegcqg.SdeAdminOperationOutcome>(data['data']);
    }
    if (dataClassName == 'SdeAdminOperationState') {
      return deserialize<_ircfs8pk.SdeAdminOperationState>(data['data']);
    }
    if (dataClassName == 'SdeBuild') {
      return deserialize<_iqvvlz0n.SdeBuild>(data['data']);
    }
    if (dataClassName == 'SdeBuildDiff') {
      return deserialize<_i6rvvlmq.SdeBuildDiff>(data['data']);
    }
    if (dataClassName == 'SdeBuildDiffOutcome') {
      return deserialize<_iby3hddy.SdeBuildDiffOutcome>(data['data']);
    }
    if (dataClassName == 'SdeBuildRevision') {
      return deserialize<_i50j729j.SdeBuildRevision>(data['data']);
    }
    if (dataClassName == 'SdeBuildState') {
      return deserialize<_isyk7irp.SdeBuildState>(data['data']);
    }
    if (dataClassName == 'SdeBundle') {
      return deserialize<_ijqwsv4v.SdeBundle>(data['data']);
    }
    if (dataClassName == 'SdeBundleBytes') {
      return deserialize<_imonpi0j.SdeBundleBytes>(data['data']);
    }
    if (dataClassName == 'SdeBundleOutcome') {
      return deserialize<_iquqzrxf.SdeBundleOutcome>(data['data']);
    }
    if (dataClassName == 'SdeCheck') {
      return deserialize<_ig50l1bg.SdeCheck>(data['data']);
    }
    if (dataClassName == 'SdeCheckOutcome') {
      return deserialize<_illgk9kj.SdeCheckOutcome>(data['data']);
    }
    if (dataClassName == 'SdeCheckTrigger') {
      return deserialize<_i74jtrdv.SdeCheckTrigger>(data['data']);
    }
    if (dataClassName == 'SdeImport') {
      return deserialize<_iucgsa1v.SdeImport>(data['data']);
    }
    if (dataClassName == 'SdeImportOutcome') {
      return deserialize<_is3f4xcr.SdeImportOutcome>(data['data']);
    }
    if (dataClassName == 'SdeImportSource') {
      return deserialize<_ice2slzs.SdeImportSource>(data['data']);
    }
    if (dataClassName == 'SdeRecord') {
      return deserialize<_i9m0mwcw.SdeRecord>(data['data']);
    }
    if (dataClassName == 'SdeSettingWrite') {
      return deserialize<_i8e26cin.SdeSettingWrite>(data['data']);
    }
    if (dataClassName == 'SdeSwitch') {
      return deserialize<_itdhfbzo.SdeSwitch>(data['data']);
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
    if (dataClassName == 'SdeCategory') {
      return deserialize<_ia9vf0pu.SdeCategory>(data['data']);
    }
    if (dataClassName == 'SdeConstellation') {
      return deserialize<_i99obepy.SdeConstellation>(data['data']);
    }
    if (dataClassName == 'SdeDogmaAttribute') {
      return deserialize<_ighsxk4r.SdeDogmaAttribute>(data['data']);
    }
    if (dataClassName == 'SdeDogmaAttributeCategory') {
      return deserialize<_ij6v2kiw.SdeDogmaAttributeCategory>(data['data']);
    }
    if (dataClassName == 'SdeDogmaEffect') {
      return deserialize<_ixeydgad.SdeDogmaEffect>(data['data']);
    }
    if (dataClassName == 'SdeDogmaUnit') {
      return deserialize<_iybgpetd.SdeDogmaUnit>(data['data']);
    }
    if (dataClassName == 'SdeGroup') {
      return deserialize<_iwdgrmzb.SdeGroup>(data['data']);
    }
    if (dataClassName == 'SdeMarketGroup') {
      return deserialize<_izn7xnfb.SdeMarketGroup>(data['data']);
    }
    if (dataClassName == 'SdeMetaGroup') {
      return deserialize<_i3etkb2u.SdeMetaGroup>(data['data']);
    }
    if (dataClassName == 'SdeRegion') {
      return deserialize<_ioiqjh1t.SdeRegion>(data['data']);
    }
    if (dataClassName == 'SdeSolarSystem') {
      return deserialize<_iataywh8.SdeSolarSystem>(data['data']);
    }
    if (dataClassName == 'SdeType') {
      return deserialize<_i19vm38w.SdeType>(data['data']);
    }
    if (dataClassName == 'SdeTypeDogma') {
      return deserialize<_ib14m8bx.SdeTypeDogma>(data['data']);
    }
    if (dataClassName.startsWith('serverpod.')) {
      return _isp.Protocol().deserializeByClassName({
        ...data,
        'className': dataClassName.substring(10),
      });
    }
    return super.deserializeByClassName(data);
  }

  @override
  _is.Table? getTableForType(Type t) {
    {
      var table = _isp.Protocol().getTableForType(t);
      if (table != null) {
        return table;
      }
    }
    switch (t) {
      case _irf8v73i.AccessGroupGrantRow:
        return _irf8v73i.AccessGroupGrantRow.t;
      case _idpifg6k.AccessGroupManagerRow:
        return _idpifg6k.AccessGroupManagerRow.t;
      case _ifdezmml.AccessGroupMemberRow:
        return _ifdezmml.AccessGroupMemberRow.t;
      case _icr094ng.AccessGroupRow:
        return _icr094ng.AccessGroupRow.t;
      case _ifvyshdx.GroupSearchWindowRow:
        return _ifvyshdx.GroupSearchWindowRow.t;
      case _igvsm1mv.GroupSessionRow:
        return _igvsm1mv.GroupSessionRow.t;
      case _ir16nlj1.CharacterAffiliationRow:
        return _ir16nlj1.CharacterAffiliationRow.t;
      case _ifsmg7bk.EsiCallLogRow:
        return _ifsmg7bk.EsiCallLogRow.t;
      case _ilr2byja.EsiCallLogExclusionRow:
        return _ilr2byja.EsiCallLogExclusionRow.t;
      case _iot6nyup.EsiCallLogSealRow:
        return _iot6nyup.EsiCallLogSealRow.t;
      case _iynhzf32.EsiTokenVaultRow:
        return _iynhzf32.EsiTokenVaultRow.t;
      case _ix3luxw6.MemberAccountRow:
        return _ix3luxw6.MemberAccountRow.t;
      case _idzz7lja.SsoHolderRow:
        return _idzz7lja.SsoHolderRow.t;
      case _i5h09tn7.SsoIdentityRow:
        return _i5h09tn7.SsoIdentityRow.t;
      case _iach3bls.SsoOptInRow:
        return _iach3bls.SsoOptInRow.t;
      case _iuhy3ot8.SsoSessionRow:
        return _iuhy3ot8.SsoSessionRow.t;
      case _ic3jityj.SharingPolicyVersionRow:
        return _ic3jityj.SharingPolicyVersionRow.t;
      case _i3kpj3vw.SdeAdminOperation:
        return _i3kpj3vw.SdeAdminOperation.t;
      case _iqvvlz0n.SdeBuild:
        return _iqvvlz0n.SdeBuild.t;
      case _i6rvvlmq.SdeBuildDiff:
        return _i6rvvlmq.SdeBuildDiff.t;
      case _i50j729j.SdeBuildRevision:
        return _i50j729j.SdeBuildRevision.t;
      case _ijqwsv4v.SdeBundle:
        return _ijqwsv4v.SdeBundle.t;
      case _imonpi0j.SdeBundleBytes:
        return _imonpi0j.SdeBundleBytes.t;
      case _ig50l1bg.SdeCheck:
        return _ig50l1bg.SdeCheck.t;
      case _iucgsa1v.SdeImport:
        return _iucgsa1v.SdeImport.t;
      case _i9m0mwcw.SdeRecord:
        return _i9m0mwcw.SdeRecord.t;
      case _i8e26cin.SdeSettingWrite:
        return _i8e26cin.SdeSettingWrite.t;
      case _itdhfbzo.SdeSwitch:
        return _itdhfbzo.SdeSwitch.t;
      case _ia9vf0pu.SdeCategory:
        return _ia9vf0pu.SdeCategory.t;
      case _i99obepy.SdeConstellation:
        return _i99obepy.SdeConstellation.t;
      case _ighsxk4r.SdeDogmaAttribute:
        return _ighsxk4r.SdeDogmaAttribute.t;
      case _ij6v2kiw.SdeDogmaAttributeCategory:
        return _ij6v2kiw.SdeDogmaAttributeCategory.t;
      case _ixeydgad.SdeDogmaEffect:
        return _ixeydgad.SdeDogmaEffect.t;
      case _iybgpetd.SdeDogmaUnit:
        return _iybgpetd.SdeDogmaUnit.t;
      case _iwdgrmzb.SdeGroup:
        return _iwdgrmzb.SdeGroup.t;
      case _izn7xnfb.SdeMarketGroup:
        return _izn7xnfb.SdeMarketGroup.t;
      case _i3etkb2u.SdeMetaGroup:
        return _i3etkb2u.SdeMetaGroup.t;
      case _ioiqjh1t.SdeRegion:
        return _ioiqjh1t.SdeRegion.t;
      case _iataywh8.SdeSolarSystem:
        return _iataywh8.SdeSolarSystem.t;
      case _i19vm38w.SdeType:
        return _i19vm38w.SdeType.t;
      case _ib14m8bx.SdeTypeDogma:
        return _ib14m8bx.SdeTypeDogma.t;
    }
    return null;
  }

  @override
  List<_isp.TableDefinition> getTargetTableDefinitions() =>
      targetTableDefinitions;

  @override
  List<_isp.TableDefinition> getOwnTableDefinitions() => _ownTableDefinitions;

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
    try {
      return _isp.Protocol().mapRecordToJson(record);
    } catch (_) {}
    throw Exception('Unsupported record type ${record.runtimeType}');
  }
}
