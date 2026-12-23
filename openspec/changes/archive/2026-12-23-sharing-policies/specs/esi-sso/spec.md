# Spec Delta

## MODIFIED Requirements

### Requirement: Configured scope policy fails closed

Authorization SHALL request only enabled modules' declared scopes allowed by the organisation's saved sharing policy. Optional classes require matching recorded consent. An explicit Allow for one connected target MAY record consent on that attempt alone. Only success commits it for reads. Missing policy or consent grants nothing. Callback or refresh SHALL NOT extend the allowed grant. Changed policy or consent requires fresh approval for affected access.

#### Scenario: Enabled module and permitted classes

- **WHEN** an enabled module declares scopes for a required class and for an optional class with a recorded opt-in for the same character and the same Skills level
- **THEN** the request contains those scopes exactly once and excludes disabled-module and never-requested scopes

#### Scenario: Missing policy or optional opt-in

- **WHEN** no policy is saved and no valid server setting waits to be copied, or the policy in force has no rule for a declared class, or marks it optional with neither a matching recorded opt-in nor an explicit Allow on this attempt
- **THEN** neither mode requests its scope
- **AND** no read exercises an optional scope without a matching committed opt-in

#### Scenario: Unconfigured solo signs in without skills access

- **WHEN** a desktop user signs in before enabling local skills access, then explicitly enables it for their validated character and authorizes again
- **THEN** the first request contains no skills scope, and only the second request after recording the local policy and opt-in may ask for `esi-skills.read_skills.v1`

#### Scenario: Grant differs from the permitted request

- **WHEN** a signed access token contains an unrequested scope, or a granted scope is forbidden before the read is admitted
- **THEN** the server or native runtime refuses to use that authorization and does not dispatch the scoped call

#### Scenario: Optional permission with no previous consent

- **WHEN** the pilot asks to allow Skills for a linked target under an optional rule
- **THEN** only this attempt may request the declared Skills scope for that target, and only matching, fresh approval commits the opt-in with the grant
- **AND** cancellation, denial or a policy change cannot activate a credential by recording consent alone

#### Scenario: Approval with too little access

- **WHEN** EVE returns a correctly signed token for the selected character with fewer scopes than requested
- **THEN** the new grant is refused as a whole, the app names the missing permission in words and no scope identifier appears on screen

### Requirement: Sign-in requests identity only

A connected or native sign-in, and a link of another character, SHALL request no ESI scope from CCP. Only a separate permission request for an enabled module SHALL request scopes, under the saved sharing policy.

#### Scenario: Plain sign-in

- **WHEN** a pilot starts sign-in on the web or in a native app
- **THEN** the CCP authorization URL names no scope

#### Scenario: A sign-in token carries a scope

- **WHEN** a sign-in's verified token lists any scope
- **THEN** the server refuses it as granting more than requested and creates no session
