# 0023. Identity-only sign-in and the web session cookie

- Status: accepted (owner approved the `one-step-sign-in` design, 2026-12-09).
- Supersedes in part: [ADR 0006](0006-privacy-in-the-data-access-layer.md), only its sentence that a login asks for the scopes the enabled modules need. The rest of ADR 0006 stays in force.
- Qualifies: [ADR 0020](0020-character-ownership-and-account-data.md) and [ADR 0022](0022-account-capabilities.md).
- Chosen by: owner for identity-only sign-in, the HttpOnly same-origin cookie, finishing web writes on the server and exact unlink recovery; agent for the mechanisms named in the `one-step-sign-in` design (D1, D3, D9).

## Decision

**Sign-in and linking ask for identity only.** A sign-in or add-character request to EVE asks for no ESI scope, and the server refuses a sign-in token that carries one. Scopes come only from a separate permission request, which still follows ADR 0006's policy: the data classes the organisation's policy requires plus the optional classes the member opts into.

**On the web, the session lives only in an HttpOnly cookie.** The session credential is issued to a browser only as `__Host-kaname-session` (Secure, HttpOnly, SameSite=Strict, Path=/, no Domain). No reply body, page or URL carries it. Generated RPC calls use Serverpod's cookie mode; a cookie authenticates only an HTTP call that has one cookie-mode marker header, one `Origin` equal to the install origin and no bearer. Native apps keep the bearer header. A browser sends a cookie to every port of its hostname, so a production install serves Kaname on a hostname used only by Kaname.

**A cookie call names its session by a non-secret reference.** Each session has a `sessionRef` derived from its digest. It never authenticates a call and is given only to its own session. A call whose reference does not match the cookie's session changes nothing. The reference's one power is ending that session, which is how a tab signs out and how web unlink recovery ends exactly the session it held.

**A web callback write acts as the session `begin` stored.** A permission or add-character attempt started on the web stores the starting session's digest, never the credential. The callback runs the same locked grant or link write a native completion uses, keyed by that digest, with the same admission checks and transfer fence. A session revoked before admission writes nothing.

## Consequences

A reload keeps a web pilot signed in, and no script on the origin can read the session. The 24-hour session length and the list of signed-in browsers are left to `account-and-characters`. A leaked `sessionRef` lets its holder end that one session and nothing else, so proxies must not log it, cookies or the callback URI. Another service on the same hostname would receive the cookie; the deploy guide makes a dedicated hostname a requirement.

**2026-12-13 follow-up.** `connected-sessions` sets a fixed 30-day lifetime for new sessions and adds the list of signed-in browsers and apps. Ending other sessions requires a live credential on the same account. List entries do not expose `sessionRef`.
