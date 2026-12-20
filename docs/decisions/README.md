# Architecture Decision Records

This directory records significant, long-lived architectural decisions for Monster Battle
CCG. Ordinary implementation details do not belong here. See the ADR rules in
[`../../CONTRIBUTING.md`](../../CONTRIBUTING.md#architecture-decision-records-adrs).

Each ADR contains **Context**, **Decision**, **Alternatives considered**, **Consequences**
and **Current status**. The status is one of Accepted, Superseded, Deprecated or Reverted.
To change a past decision, add a new numbered ADR that supersedes it and update the old
ADR's status with a link.

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-pure-refcounted-battle-engine-and-command-stream.md) | Pure `RefCounted` battle engine, seeded RNG, `cmd_battle_*` command stream, UI playback + final engine sync | Accepted — implemented |
| [0002](0002-data-driven-json-content-and-validation.md) | Single canonical JSON card database plus campaign/faction/setup files, validation and effect-cost audit | Accepted — implemented |
| [0003](0003-campaign-session-autoload-and-versioned-persistence.md) | `CampaignSession` autoload owning run state, versioned save, bounded versioned run log and deterministic seeds | Accepted — implemented |
| [0004](0004-code-driven-ui-and-presenter-composition-root.md) | Minimal scenes, code-built UI, `BattlePresenter` composition root and focused presentation helpers | Accepted — implemented |
| [0005](0005-automated-quality-gates.md) | Headless GUT/GUTCheck coverage, duplicate/sanity checks, hooks and CI gates | Accepted — implemented |

Proposed ownership boundaries (`BattleController`, `StatusSystem`, `CombatResolver`,
`DeploymentSystem`, `EncounterSystem`, `BattleEvents`, separate UI controllers and
`BattleAnimator`) are **not** implemented and do not have ADRs yet. See
[`../../ARCHITECTURE.md`](../../ARCHITECTURE.md#10-current-architecture-vs-proposed-improvements).
