# App shell navigation

## Why

M4's frame has to look and work like a signed-in tool, not like the M0 skeleton. Today the rail is 52px of unlabelled icons, it lists three empty placeholder destinations (Home, Personal, Organisation), the top bar shows the app's name where the person's place should be, and nothing says who is signed in or what is wrong. This change serves M4 (Privacy and sync) and its exit criterion: "The rail lists only areas whose first module has shipped and that the person's capabilities allow; a test fails if an area without a shipped module appears. The character chip, the status bar's counted problems and the phone bottom bar are on every signed-in screen. No account, corporation or alliance ID is shown in the UI." It is the first of M4's ten changes. `one-step-sign-in`, `account-and-characters` and `settings-admin-split` build on the frame it leaves. The criterion is checked by agent tests, not by a `[user]` task: the owner's M4 walk at milestone close covers the frame in use (steps 3 and 4).

## What Changes

- **BREAKING (UI):** the Home, Personal and Organisation placeholders go away. Areas come from one catalogue of task areas. An area is shown only when a module has registered into it and the person's confirmed capabilities allow it. Until a task area ships, the rail and the phone bar show only Settings, and `/` opens Settings.
- The rail becomes 68px wide, with a short label under each icon. Settings (and later Admin) sit at its foot.
- The top bar shows breadcrumbs, the search and command field and the character chip. The chip shows the signed-in character's initials and name, and its menu offers Settings and Sign out. Signed out, it reads "Sign in" and opens the account section in Settings.
- The search field also finds pages and commands, grouped above game-data types and systems. Ctrl K (Cmd K on macOS) focuses it, or opens the full-width search on narrow windows.
- The status bar counts problems the app already knows about: the server is unreachable, its address is invalid, or it reports a degraded dependency, and the game data needs an app update or was refused. Each problem opens where it is fixed.
- The phone bottom bar lists the visible areas. With more than fit, a More item lists the rest.
- DESIGN.md's "What Kaname changes" records the labelled rail and the character chip, its bottom-bar entry describes areas and More, and its top-bar search entry moves the inline field to windows above 760px. The module guide in `docs/guides/riverpod.md` describes registering a `ShellModule` instead of a slot.
- No account, corporation or alliance ID appears in the frame.

## Capabilities

### New Capabilities

- `app-command-palette`: the pages and commands that the top-bar search field offers, how they match, and the keyboard shortcut that opens the field.

### Modified Capabilities

- `app-shell`: areas replace module slots; the labelled rail; the top bar's breadcrumbs and character chip; the status bar's counted problems; the phone bottom bar's overflow; not-found and `/` lead to the first visible area; updated localisation and keyboard scenarios.
- `static-data-search`: the top-bar field is shared with pages and commands, and Ctrl K opens it.

## Impact

App only: `app/lib/shell/` (area catalogue, rail, top bar, status bar, bottom bar, router), the quick search field and panel in `app/lib/static_data/ui/`, the three placeholder screens under `app/lib/modules/` (removed), localisation strings, shell tests, DESIGN.md and `docs/guides/riverpod.md`. No server, model, migration, dependency or configuration change. Sign-in, the account page, the Settings and Admin split and the sharing pages stay with their own changes; this change leaves them slots (chip menu entries, problem sources, area registrations).

## Decision Making

DECISION_MAKING: all
- **Source:** setting
- **Owner approval:** proposal and design approved ("Approve the design"); build OK given ("Build it"), 2026-12-03, after the design review passed.

### S1: Which areas show when this change lands

- **Choice:** Remove the Home, Personal and Organisation placeholders. The rail and phone bar show only Settings for now, and `/` opens Settings until the first area ships. `settings-admin-split` turns on Corp and Admin by registering their modules.
- **Rejected:** a Today area always shown as the landing page with an empty state (an exception to the exit criterion's rule); pulling Corp forward by moving groups and access into it now (work that belongs to `settings-admin-split`).
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299: "Only Settings until real areas ship")

### S2: The character chip before one-step sign-in

- **Choice:** Signed in, the chip shows the character's initials and name; its menu offers Settings and Sign out, with room for the entries that `one-step-sign-in` and `account-and-characters` add. Signed out, it reads "Sign in" and opens the account section in Settings.
- **Rejected:** hiding the chip while signed out; loading portraits now (that is `account-and-characters` work).
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299: "Initials and name; 'Sign in' when signed out")

### S3: Which counted problems the status bar shows

- **Choice:** Build the problems list and feed it now from server problems (unreachable, invalid address, degraded) and game-data problems (app update needed, bundle refused). Each problem opens Settings at the right section. "Character needs signing in again" joins in `account-and-characters`.
- **Rejected:** the list and count alone, with no sources until change 3.
- **Reversal cost:** low
- **Important:** yes (changes what users see)
- **Chosen by:** user (item 299: "Server and game-data problems now")

### S4: How the command palette relates to the top-bar search

- **Choice:** One search and command field. The existing quick search keeps its behaviour and its browser Back handling, and its results gain Pages and Commands groups above types and systems. Ctrl K (Cmd K on macOS) focuses it, or opens the full-width search on narrow windows.
- **Rejected:** a separate centred palette beside the game-data box (two boxes); one new centred palette that replaces both (rewrites the reviewed search and history code).
- **Reversal cost:** medium
- **Important:** yes (changes what users see; binds how later modules add search results)
- **Chosen by:** user (item 299: "One field; search gains Pages and Commands")

## Branch gate

Orca created `feat/app-shell-navigation` before the branch gate ran, and the gate refused it only because the checkout was not on `main`. As the dispatch directs for this case, the check was done by hand. The checksum-verified Specwright 0.39.1 binary and its licence notice were installed only in this worktree; the binary reported interface 3. The tree was clean, the branch matched freshly fetched `origin/main` at `77fcfde`, and no archived change carries this name. No branch was switched or recreated.
