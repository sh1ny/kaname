# Settings and Admin

## Why

Settings puts personal choices, server upkeep and access management on the same screen. This change advances M4's exit criteria by giving each Settings section a page and putting install upkeep in a capability-gated Admin area. The owner will verify finding Static data in Admin and groups in Corp together at M4 close, after `corp-groups-access` ships.

## What changes

- Give Appearance, Keyboard, Server connection, About and the pilot's EVE request history separate destinations. Open the existing Account and characters page from Settings. Keep the local EVE controls on one desktop-only page for both connected and standalone use. Do not add destinations for features that have not shipped.
- Move installation health, static-data builds and controls, the installed organisation tree, member-state rules and released EVE route totals to Admin. Show only the pages that the current viewer may open. Keep the tree and rules read-only.
- Keep device bundle status and download recovery in Server connection. Preserve old links, the Devices and Licences addresses, palette commands and public server interfaces. The in-app change report keeps counts and field changes but does not list corporation or alliance record keys.
- Keep the existing Settings access-management destination, its authority and both temporary ID controls working until `corp-groups-access`. Do not change the Devices loader or address issue #77 here.

## Capabilities

### New capabilities

- `app-admin`: Admin page access, install health, affiliation job summary and read-only installed policy.

### Modified capabilities

- `app-settings`: Dedicated personal destinations, keyboard help, app build information and licences.
- `app-server-connection`: Personal connection and recovery stay in Settings; full dependency health moves to Admin.
- `app-shell`: Contextual page navigation, Admin visibility, Settings landing and legacy addresses.
- `app-command-palette`: Canonical destinations and their search names, filtered by current access.
- `groups-and-capabilities`: Recheck live presentation authority outside Settings without changing any grant or access-management operation.
- `static-data-settings`: Separate the device bundle from install status, builds and the change report. Keep existing static-data job semantics.
- `esi-call-log`: Keep own history in Settings and put the existing fixed-window route totals in Admin.
- `web-session`: Keep sign-in titles and return addresses working for Settings bookmarks; name only Admin for a protected bookmark.

## Impact

Flutter shell, Settings, static-data and EVE request presentation; new bounded, authorized server reads for installed policy and the latest affiliation sweep in this boot. The health probe, public static-data interfaces, EVE log readers, group endpoints, deployment settings and database schema keep their existing contracts. No new dependency or capability grant.

## Decision Making

DECISION_MAKING: all

Source: setting (`openspec/specwright.yaml`).

### S1: Ship Settings and Admin first

- **Choice:** Two PRs. This change ships Settings pages and Admin first. `corp-groups-access` moves access management to Corp and replaces the temporary ID controls in the same cutover. Until then `/settings/access` and the copy and masked assignment controls continue working as before.
- **Rejected:** One PR for page moves, a first gated area, access changes and a new character search.
- **Reversal cost:** medium.
- **Important:** yes, splits the deliverable and sets the order.
- **Chosen by:** user on 2026-12-14. Ormy chose the second change's name and confirmed the interim access route.

### S2: Defer the assignment search to `corp-groups-access`

- **Choice:** Search only registered characters on this Kaname. Access administrators get suggestions from three letters and see the main and account member state. Delegated managers search by exact name, ignoring case, and see only the matched name and portrait. A group assignment covers the person's whole account.
- **Rejected:** EVE-wide lookup, suggestions for delegated managers, or a browseable account directory.
- **Reversal cost:** high.
- **Important:** yes, governs cross-account disclosure in the second change.
- **Chosen by:** user on 2026-12-14. Ormy requires server-side length and rate limits, a small cap without a total or paging, exact-session and selected-group checks, rejection of a match that has moved to another account, and a narrow policy exception until `privacy-scope` ships. None of those reads or exceptions ships in this PR.

### S3: Inspect installed policy without editing it

- **Choice:** Show the installed organisation tree and member-state rules read-only. Add a per-boot affiliation summary without identities or member-change counts. Get other health facts from existing reports.
- **Rejected:** Add editing, a membership preview, group purpose or a change history now. The roadmap leaves those unplaced under Later. No new live EVE budget, backup status, integration, or placeholder.
- **Reversal cost:** medium.
- **Important:** yes, limits what admins can do and keeps the existing source of policy.
- **Chosen by:** user on 2026-12-14 for read-only policy and deferred work; Ormy for the affiliation summary.

### S4: Keep links and existing authority

- **Choice:** Old links lead directly to the new destinations; old game-data links go to the device's bundle status regardless of privilege. Signed-out links survive sign-in. Admin appears when the viewer has at least one of the three existing Admin capabilities, with only the pages that capability opens. Leave existing group checks, public endpoints and own EVE history intact.
- **Rejected:** Send the same game-data bookmark to different pages for admins and other pilots, or add an umbrella admin grant.
- **Reversal cost:** medium.
- **Important:** yes, preserves bookmarks and sets who may reach each page.
- **Chosen by:** Ormy on 2026-12-14.

### Carried decisions

The rail lists only shipped, usable areas. Account and characters remains the single place for the character roster, devices and permissions. Settings times use device-local time. No account, corporation or alliance ID is displayed. The existing temporary copy action remains copy-only until `corp-groups-access`. Public portraits and logos retain the direct EVE host and the existing fallback rules.

### Branch gate

Orca created `feat/settings-admin-split` before planning. The pinned Specwright 0.39.1 interface 3 binary was bootstrapped under the workspace's ignored tool directory. The standard branch check found this existing branch rather than an on-main checkout. The manual check confirmed that the code and planning roots were the same repo, no change of this name was active or archived, the worktree was clean, and HEAD and freshly fetched `origin/main` were both `90c83a5`. No second branch was created.
