# 0024. Account access and character permissions

- Status: accepted (owner approved `account-character-authority`, 2026-12-13).
- Supersedes in part: [ADR 0020](0020-character-ownership-and-account-data.md), only the restriction to the signing character's EVE authority and the rule that ordinary unlink always retains permissions.
- Keeps [ADR 0017](0017-esi-holder-handoff.md), [ADR 0022](0022-account-capabilities.md) and [ADR 0023](0023-identity-only-sign-in-and-web-session-cookie.md) in force.
- Chosen by: owner for account-wide access, fresh approval, removal and unlink choices. The implementation uses a revision to reject stale operations.

## Decision

The exact signing session authenticates the account. The selected character supplies the EVE grant, scheduler budget and receipt attribution. A linked character cannot lend a grant to another character or confer account capabilities. Capture the account, character, ownership generation and exclusion at admission. A later link, unlink or transfer cannot change the receipt or make it readable by a new owner.

Sign-in and linking still ask only for identity. To grant or renew access, approve as the selected character on EVE and verify its owner. Recheck the signing session, target membership, owner, policy and reading assignment before saving the grant. Optional consent commits with the grant. Removing access needs no new EVE proof. It stops new reads and erases saved access in Kaname, not at EVE. A blocked character can lose access but cannot receive a grant or start a read.

Every committed change to membership, blocked status, consent, grant or assignment phase advances the character's authority revision in the same transaction. The revision never resets, even if the same owner or account returns. Refuse the write rather than wrap. Changing the main does not change a character's authority. The separate ownership generation still protects history across transfer. The assignment generation and proof still identify the original computer across interrupted moves.

On unlink the pilot chooses whether to remove access that can be erased here. The server commits its part with detachment and revokes sessions signed by that character. An eligible direct link from a retired singleton preserves the character's permissions. Undo keeps permissions and never recreates a retired account. A verified transfer still revokes the previous owner's access under ADR 0020.

## Consequences

Stop old writers before upgrading the database. The migration clears leftover server consent only for confirmed computer assignments and advances the corresponding revisions. It leaves unfinished moves alone. Rolling back cannot restore consent. When the computer returns control, approve again on EVE.

A compromised session can reach more characters. Check the actor and selected character on every operation. An older approval or refresh cannot restore removed authority. Work already admitted retains its original attribution.

A confirmed handover clears server consent. Only the original computer can erase its local grant or return control. Removing its grant does not release its assignment. If it deletes the grant before unlink and the server then refuses, the character can remain linked without that grant. Loss of a reply is not proof of release.
