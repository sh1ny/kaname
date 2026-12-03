# Evidence: Settings section links in a real browser (task 7.6, D15)

Date: 2026-12-03, branch `feat/app-shell-navigation` (group 7 work on top of 29bcb51), WSL Ubuntu, Flutter 3.50.1 / Dart 3.14.0 through mise.

Setup: `mise run build:web` (exit 0), then the release web build served by a local static server that answers every path with `index.html`, opened in a Chromium-based browser. A release web build talks to its own origin's `/api/`, and the static host answers no API there, so the status bar shows one problem and Server unreachable; that does not affect the checks below. "Focused heading" means the heading drawn with the orange focus ring and reported as the focused element; "history length" is `history.length` from the page.

## Desktop width (1917 x 1291)

| Step | Address | Scroll | Focused heading | Search |
| --- | --- | --- | --- | --- |
| Cold load of `/settings#server` | `/settings#server` | top of the page (the whole page fits, Server is in view) | Server | closed |
| Reload | `/settings#server` (history length 3) | Server in view | Server | closed |
| Go to `/settings#account` (setting `location.hash`) | `/settings#account` (history length 4) | EVE account in view | EVE account | closed |
| Back | `/settings#server` (history length 4) | Server in view | Server | closed |
| Forward | `/settings#account` (history length 4) | EVE account in view | EVE account | closed |

## Phone width (390 x 844, mobile)

| Step | Address | Scroll | Focused heading | Search |
| --- | --- | --- | --- | --- |
| Go to `/settings#server` | `/settings#server` (history length 5) | scrolled so the Server heading sits right under the top bar | Server | closed |
| Open search (top bar button) | `/settings?search#server` (history length 6) | unchanged | none (focus in the search field) | open, full width |
| Type `sign`, choose Sign in under Commands | `/settings#account` (history length 6: the search entry was replaced) | scrolled so EVE account is in view | EVE account | closed |
| Back | `/settings#server` (history length 6) | Server heading under the top bar | Server | closed, did not reopen |
| Forward | `/settings#account` (history length 6) | EVE account in view | EVE account | closed |

Ctrl K sent through the browser automation's key command did not reach the page at phone width, so the search was opened with its top bar button instead; the widget tests cover Ctrl K at 760px and below.

Result: every step kept the fragment in the address, scrolled its section into view and focused its heading. Choosing Sign in replaced the search's history entry instead of adding one, and neither Back nor Forward reopened the search.
