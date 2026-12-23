# Spec Delta

## MODIFIED Requirements

### Requirement: Areas show only once a module ships and the person may use them

The shell SHALL show built-in and declared areas in order, Admin and Settings at the foot, only while their visibility conditions hold. Corp needs access administration, active delegation or *Manage sharing policy*. Admin needs an authorized page. A same-viewer recheck SHALL keep confirmed Admin and Corp labels but clear protected content and actions. Missing, pending or unavailable grants confer no authority. Invalid registrations SHALL fail at startup.

#### Scenario: Only Settings has a module
- **WHEN** the registry contains only Settings and a standalone app or ordinary pilot opens the frame
- **THEN** the rail and bottom bar show Settings only

#### Scenario: An area without a module
- **WHEN** the shell is built with every built-in area and a module registered into Settings only
- **THEN** no other area appears in the rail, bottom bar, breadcrumbs or palette and opening its address shows not-found

#### Scenario: A gated area while capabilities are unconfirmed
- **WHEN** an area needs a confirmed capability and the first check is pending, or the latest check ended unavailable
- **THEN** the area is absent and a direct address keeps its path without exposing a page or actions

#### Scenario: A gated area with its capability
- **WHEN** the current summary confirms the needed capability
- **THEN** the area appears in rail order and an open address shows the allowed page in place
- **AND** when the capability is lost the area leaves the frame without changing the address

#### Scenario: A module declares its own area
- **WHEN** a test registers Logistics and a module in the built-in Market area
- **THEN** the rail lists Market, Logistics, then Settings at the foot

#### Scenario: Two modules claim one address
- **WHEN** module, area, page or command IDs collide, routes collide, a route is not canonical, or a module claims `/` or `/not-found` or one of its subpaths
- **THEN** the app refuses the registration before showing any screen

#### Scenario: An area with no page
- **WHEN** all modules in an area bring commands and no page
- **THEN** the app refuses the registration and names the area

#### Scenario: A module with commands only
- **WHEN** one module contributes only commands and another contributes a page to the same area, in either registration order
- **THEN** the area opens on the contributed page

#### Scenario: A module registers into an area nobody declared
- **WHEN** a module names an unknown area
- **THEN** the app names the module and unknown area and refuses the registration

#### Scenario: Corp ships with its first page
- **WHEN** the server confirms the viewer may administer access, manage an ordinary group or manage the sharing policy
- **THEN** Corp appears in its built-in position on the rail and in the phone navigation, with the first page the viewer may open as its landing page
- **AND** neither delegation nor the sharing policy right alone does show Admin, and no area without a shipped page appears

#### Scenario: A group opens during a same-viewer recheck
- **WHEN** a viewer with confirmed Corp access opens a group and the recheck is pending
- **THEN** Corp stays selected in navigation without group content or actions, and it disappears if the check is denied or unavailable
- **AND** a different viewer or server never inherits these labels

#### Scenario: The Corp right goes away
- **WHEN** the active viewer loses administration, delegation and *Manage sharing policy*, also while editing the policy, or the server cannot confirm any of them
- **THEN** no Corp entry remains on the rail, in More or in an open drawer, and prior detail actions are unavailable
