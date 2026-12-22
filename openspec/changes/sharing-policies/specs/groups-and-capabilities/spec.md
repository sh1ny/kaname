# Spec Delta

## MODIFIED Requirements

### Requirement: The first administrator is established once

The first eligible ordinary CCP sign-in from `KANAME_ESI_SSO_ADMIN_CHARACTERS` SHALL create the protected Administrators group and its first membership in its commit. No other SSO path or known transferred signer SHALL bootstrap. No configured character SHALL give authority after bootstrap. The protected group SHALL NOT be renamed, archived or delegated. Only it SHALL grant access administration and ESI route totals. It SHALL also grant static-data and sharing-policy rights.

#### Scenario: Two listed signers race on an upgraded database

- **WHEN** the database has no recorded first administrator and two eligible signers attempt ordinary sign-in concurrently
- **THEN** after both sign-ins succeed, exactly one protected marker and one initial administrator membership are committed

#### Scenario: The first eligible sign-in rolls back

- **WHEN** an eligible sign-in rolls back after attempting the first-admin claim and another eligible signer completes ordinary sign-in
- **THEN** the failed sign-in leaves no protected group or membership, and the next signer establishes both in one commit

#### Scenario: A known transferred character tries to claim the unused bootstrap

- **WHEN** a listed character that Kaname knows changed owners completes ordinary sign-in before the first administrator is established
- **THEN** sign-in succeeds without a bootstrap grant, and another eligible signer can establish the first administrator

#### Scenario: Configuration changes after bootstrap

- **WHEN** the operator removes or changes the character list and restarts after the first administrator is established
- **THEN** the recorded account keeps its assignment and an ordinary sign-in through a different configured character grants no administrator authority

#### Scenario: Administrators hold the sharing policy right

- **WHEN** an install with an established Administrators group starts with this version
- **THEN** its members hold *Manage sharing policy* without a new assignment, and an administrator can give the same right to an ordinary group
