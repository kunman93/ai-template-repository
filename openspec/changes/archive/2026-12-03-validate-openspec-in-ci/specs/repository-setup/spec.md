# Spec Delta

## ADDED Requirements

### Requirement: Proposed ci steps keep the OpenSpec validation
The template's `ci` job holds checkout, the `.openspec-version` check, Node setup, the OpenSpec CLI install and
`openspec validate`, followed by the placeholder step. The skill SHALL treat a `ci` job that holds all of these steps and
no other, with the placeholder last, as not configured, recognizing each step by its kind, not by its action version. The proposed `ci`
steps SHALL replace only the placeholder step and SHALL NOT add a second checkout.

#### Scenario: Fresh template ci job
- **WHEN** the `ci` job holds the template's steps with the placeholder step last
- **THEN** the skill reports the `ci` steps as to change and proposes steps that replace only the placeholder step

#### Scenario: Template actions bumped
- **WHEN** Dependabot raised the template's `actions/checkout` and `actions/setup-node` to a new major version
- **THEN** the skill still reports the `ci` steps as to change

#### Scenario: Placeholder not last
- **WHEN** the maintainer moved the placeholder step in front of the checkout
- **THEN** the skill reports the `ci` steps as already set and leaves them unchanged

#### Scenario: Stack steps added
- **WHEN** the maintainer confirms the proposed `ci` steps
- **THEN** the `ci` job runs one checkout, the OpenSpec validation and the stack's steps, and has no placeholder step
