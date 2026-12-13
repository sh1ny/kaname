# Kaname Roadmap

Strategy: [openspec/strategy.md](strategy.md) · Architecture: [openspec/architecture.md](architecture.md)

Status is derived: a change is done when archived on `main`; a milestone is done when its changes are done and its exit criteria pass. Releases: 0.1 after M6, 0.2 after M8, 0.5 after M17, 1.0 after M27. Every milestone after M6 should ship on its own, so the project is useful wherever it stops.

## Now: M4 - Privacy and sync

**Outcome:** every Kaname address needs a signed-in pilot, and signing in is one press. Web sign-in opens EVE in a new tab; the server finishes the sign-in there and sets a session cookie that survives a reload, and the tab the pilot started in notices by itself. Desktop and phone apps get the result handed back by the server and keep their session across a restart, with a typed code only on request. Signed in, the pilot works in a frame with a labelled rail that shows only shipped areas. The character chip opens the account: characters with names and portraits, the main, alts, permissions in words and signed-in devices. Settings holds only the pilot's own sections; install upkeep moves to Admin, and groups and access move under Corp. On top of M3's members and states, the organisation publishes a sharing policy per data class and members consent to it, revoke it, and see who viewed their data. Every privacy-classed read and stream delivery goes through the privacy scope. A spike chooses the local store (R32). The sync protocol is defined, orders concurrent edits to one field by a hybrid logical clock (R51), and runs end to end on a first synced record.

**Exit criteria:**
- Signed out, every address shows the sign-in page, which names where the address leads, and nothing else is reachable. Web sign-in opens EVE in a new tab. The server finishes sign-in on its callback, keeps the session in a secure, HttpOnly, same-origin cookie, and tells the pilot they can close the tab. The tab the pilot started in notices without a press and opens the address they wanted; if no Kaname tab answers, the new tab goes there itself. There is no Finish step, and a reload keeps the pilot signed in. Tests cover binding the attempt to the browser that started it, single use and expiry on the new route, CSRF protection for cookie-authenticated calls, and each outcome: cancelled, guest, failed after approval, EVE down, already on another account and no access. Sign-in asks for identity only. (agent)
- The server hands the sign-in result back to a connected desktop app through a loopback address, and to a phone app through the app's own link, without a typed code. Neither app registers anything with EVE. A forwarded sign-in link cannot complete sign-in for another device. The typed code is shown only when the pilot asks for it. The native session survives an app restart, kept in OS secure storage. (agent)
- The rail lists only areas whose first module has shipped and that the person's capabilities allow; a test fails if an area without a shipped module appears. The character chip, the status bar's counted problems and the phone bottom bar are on every signed-in screen. No account, corporation or alliance ID is shown in the UI; people are found by searching character names. (agent)
- Settings holds only the pilot's own sections, each a page. Admin holds install health, static data, the organisation tree and member-state rules, and is visible only with an admin capability. Groups and access live under Corp. (agent)
- Every privacy-classed read, stream delivery and bus topic goes through one privacy scope for the delivering viewer, and an architecture test fails on any bypass. With no sharing policy, a viewer sees only their own data and org records. Aggregates over non-shared data need at least 5 members and allow no drill-down. (agent)
- An organisation sharing policy sets, per data class, required, optional or never requested, who may see it and how long it is kept. Policy revisions are versioned. Login and permission requests follow the policy, and never-requested classes get no permission. (agent)
- Consent is recorded per member, character, organisation and policy revision. A new revision asks for re-consent within a grace period. A revoke hides the data on the server at once and from every viewer on their next fetch or stream update, and nothing from another member stays on a device's disk. Viewing another member's data is audited, and members see the audit of their own data. (agent)
- The local store spike's result is recorded in an ADR that settles R32. (agent)
- The sync protocol is specified and versioned with the server: per-user change log with sequence, pull since a sequence, push with base version, and per-field merge ordered by a hybrid logical clock, with the losing value kept in history (R51). A test shows an old offline edit does not overwrite a newer one. (agent)
- On the local self-host stack, the owner (user):
  1. opens a deep link signed out, signs in with one press, closes the EVE tab when told and finds the first tab on that page, then reloads and is still signed in;
  2. signs in on the native desktop without typing a code, restarts the app and is still signed in;
  3. adds an alt from the character menu, makes it main, and removes a permission;
  4. finds static data under Admin and groups under Corp;
  5. publishes a sharing policy with one optional data class, consents as a second test account, and sees the first account read that data;
  6. revokes the consent, sees the data disappear for the first account, and sees the view in the audit;
  7. changes the synced setting on the web and sees the desktop pick it up, then changes it on the desktop while it is offline and sees the newer edit win after reconnecting.

Kaname ships no shared client ID: every install, a server or a standalone desktop app, registers its own EVE developer application and uses its own client ID (R45, closed by R84). The planned check of CCP's terms (R76) is dropped.

**Changes** (in order; each about one PR):
1. `app-shell-navigation` - the signed-in frame: a labelled 64–68px rail with an area registry that hides an area until its module ships, the top bar with breadcrumbs, the search and command field and the character chip, counted problems in the status bar, the phone bottom bar, and a command palette for pages and commands. It records the rail and chip in DESIGN.md's "What Kaname changes". Prerequisites: M3's capabilities.
2. `one-step-sign-in` - the signed-out sign-in page for every address with return to it; web sign-in in a new tab, finished by the server on its callback with an HttpOnly session cookie and a page that says the tab can be closed; the starting tab picking the sign-in up by itself and opening the stored return address, with the new tab going there itself when no Kaname tab answers (R82); identity-only sign-in; and the outcomes table. The web Finish button goes away, and the attempt proof no longer authorizes a web write; it only lets the starting tab read its attempt's outcome. It amends the archived sign-in security design and restates its guarantees for the cookie route (browser binding by the attempt cookie, one use per attempt, expiry, admission limits, no logging on the callback), adds CSRF protection for cookie-authenticated calls, cookie clearing on sign-out and a server-held return address, and records in an ADR that identity-only sign-in replaces ADR 0006's rule that a login asks for the enabled modules' permissions. Native apps keep the typed code. Prerequisite: `app-shell-navigation`.
3. `connected-sessions` - new connected sessions last 30 days from sign-in. Settings lists signed-in browsers and devices, marks the current session and lets the pilot sign out any session. Fix both multi-tab viewer races in #74. Prerequisites: `one-step-sign-in` and M3's member accounts.
4. `account-character-authority` - one sign-in manages EVE permissions and reads skills for any eligible linked character. Fresh EVE approval must match the target character and owner. Each permission is removable, even when required. Attribute each receipt to the character whose grant served the read. A connected desktop can move reading for an alt with proof from the original computer. Record the change to ADR 0020 and update the server and client contracts. Prerequisites: `connected-sessions`, M3's member accounts and character transfer.
5. `account-and-characters` - the character menu and the Account and characters page: cards with names, portraits and logos, add an alt with undo, make main, remove from account, "Read by" wording instead of holder terms, "Needs signing in again" on the chip, status bar and card, signed-in browsers and devices, and per-character permissions in words, each removable. Keep account IDs out of sight with copy-only and masked assignment controls. Prerequisites: `account-character-authority`, M3's member states and groups and capabilities.
6. `settings-admin-split` - Settings as the pilot's own sections, each a page; a new Admin area with install health, static data, the organisation tree and member-state rules; groups and access under Corp with a name search and capabilities written as actions. Name search replaces the temporary copy and masked assignment controls. Prerequisites: `app-shell-navigation`, `account-and-characters`, M3's groups and capabilities.
7. `native-sign-in-return` - the server hands the sign-in result back to connected apps: a loopback listener on desktop and the app's own link on phones, named by the app when it starts the sign-in and limited by the server to those targets. It adds the waiting sheet, the app's closing page, the typed code shown only on request, and the native session in OS secure storage so it survives a restart (R83). It amends the archived rule against sending the completion code back by any other channel, and says why a single-use code that needs the app's secret may travel in a loopback or app-link address. Prerequisite: `connected-sessions`.
8. `privacy-scope` - data classes, one privacy scope for the delivering viewer on every repository read, stream and bus delivery, scoped bus topics enabled, the existing privacy-classed reads (call log, affiliation roster, member states, account data) moved onto it, the k ≥ 5 aggregate rule, and the bypass architecture test. Without a policy the scope allows own data and org records only. Prerequisite: M3's capabilities.
9. `sharing-policies` - the organisation's versioned sharing policy per data class (required, optional or never requested; who may see it; retention), edited under Corp behind a new Manage sharing policy capability, feeding the privacy scope and replacing the configured ESI permission policy. Prerequisites: `privacy-scope`, `settings-admin-split`.
10. `member-consent` - consent per member, character, organisation and policy revision; re-consent with a grace period; immediate revoke with stream invalidation; optional opt-ins with a permission request in context; the view audit; and the Privacy and sharing page in Settings, one click from the character menu. Prerequisites: `sharing-policies`, `account-and-characters`.
11. `local-store-spike` - compare drift with Serverpod's client-side database on all six targets (web included) for the offline cache and the solo store, and record the choice in an ADR that settles R32. Prerequisite: none; it can run beside the UX changes.
12. `sync-protocol` - the versioned sync protocol: syncable-table columns, per-user change log with compaction, pull and push endpoints, per-field merge ordered by a hybrid logical clock with history (R51), invalidation over a scoped bus topic, the app's offline cache and outbox in the chosen store, and one synced record (the pilot's appearance settings) to prove it end to end. Prerequisites: `local-store-spike`, `privacy-scope`, `settings-admin-split`.

The solo engine skeleton, on-device static-data import and solo auto-update move to M4b (R75). Asking for permissions in context for features lands with the first feature that needs more than identity, in M5 at the latest.

## Next: M4b - Solo engine

The solo engine skeleton on the shared pure-Dart packages and the local store chosen in M4: the job runner, scheduler and governor running in process, with on-device static-data import and solo auto-update. M1 left those two in M4 ([decision S2](changes/archive/2026-11-23-static-data-settings/proposal.md#s2-meaning-of-the-solo-half-before-solo-mode-exists)); this moves them to M4b (R75). Split at M4's close.

## Later

- M5 - Character data and member audit: ingestion recipes, corp data from role tokens, audit and compliance.
- M6 - Rules, notifications and Discord v1: rule engine, smart groups, notification bus, Discord linking and role sync, pings. Release 0.1.
- M7 - Personal space: multi-character console, skill planner, assets, personal worklist, solo complete, solo to join, mobile push (settles R40).
- M8 - Prices and appraisal: one price service, paste appraisal, order tracker. Release 0.2.
- M9 - Fittings I: fit model and formats, doctrines, readiness, skill plans, push fit to character.
- M10 - Fittings II: FitEngine adapters (ADR 0011), golden corpus, fit editor.
- M11 - Ops and fleets: ops calendar, fleet tracking, participation, composition.
- M12 - SRP: killmail verification, payout rules, approvals, payment matching.
- M13 - Waitlist: X-up with fit checks, FC queue, invites, realtime.
- M14 - Structures, timers and sov: notification parsing, fuel, timer board, sov.
- M15 - Killmails and intel: killmail ingestion, feeds, stats, battle reports, intel model.
- M16 - Mapper I: collaborative wormhole maps, signatures, connections, realtime (settles R42).
- M17 - Mapper II: auto-mapping, routes, jump planning, map overlays. Release 0.5.
- M18 - Industry I: blueprints, jobs, facilities, cost model, build planner, stockpiles.
- M19 - Industry II: build requests, corp projects mirror, invention, PI dashboard.
- M20 - Mining and moons: ledgers, extractions, moon catalogue, reprocessing, mining tax.
- M21 - Finance: expected payments, journal matching, corp ledgers, tax programs.
- M22 - Market and logistics: buyback, freight, corp shop, standing buy orders.
- M23 - Recruitment and HR: applications, vetting summary, inactivity, alumni, blacklist.
- M24 - Diplomacy and standings: standings sets, requests, contact sync, ACL viewer.
- M25 - Org dashboards: dashboards, org worklist, scheduled reports, read-only API, signed webhooks.
- M26 - Desktop local: read-only log tailing, intel parsing, alarms, window layouts (settles R43).
- M26b - AI assistant: desktop panel driving the member's own runtime (D11; settles R35–R37).
- M27 - 1.0 hardening: install and upgrade polish, backup drills, accessibility, security review, performance.
- M28 - Own Dart dogma engine (optional): pure-Dart engine behind `FitEngine`, proven on the golden corpus.

## Done

- M0 - Walking skeleton - 2026-11-18 - The skeleton holds end to end on six targets and the self-host stack. The grid spike passes on skwasm but CanvasKit misses on scrolling (missed frames, on a software GPU), so M1 opens with `--wasm`. The owner's grid check ran on the development PC instead of a low-end laptop (R58).
- M1 - Static data pipeline - 2026-11-23 - The self-hosted stack took SDE build `3720952` over `3714173` without rebuilding; the owner saw Settings and the change report and found a type and a system offline. All 30 declared industry and logistics fields were present in the SDE audit, so no overlay is needed unless a future audit finds a gap.
  [Static data settings decision S2](changes/archive/2026-11-23-static-data-settings/proposal.md#s2-meaning-of-the-solo-half-before-solo-mode-exists) kept the M1 app side to bundle status and Download now; on-device import and solo auto-update remain in M4.
- M2 - ESI platform and SSO - 2026-11-26 - The owner signed in on the local stack and on a native desktop, read skills in each mode, and saw the server refuse a call while the desktop held the character. Moving the holder between server and device needed three follow-up fixes after `esi-sso` merged: a refused take, a lost viewer reply and an interrupted take. A fourth, `cleanup-handoff-proofs`, removes an unused proof that a crash or a failed keyring delete leaves behind. Each lost or refused reply between two installs needs its own regression test.
- M3 - Identity and access - 2026-12-01 - On the local self-host stack, the owner linked an alt and confirmed that both sign-ins reached the same account, with both characters' corp and alliance affiliations and the account's member state from the live affiliation job. An account inside the organisation tree gained and lost Manage static data when the owner added it to and removed it from a group, and a character outside the tree got no member state or permissions.
