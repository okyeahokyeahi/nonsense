# psych-ward — the game

The Roblox port of everything in `psych-ui/`: eight role terminals, the
per-patient action menu, the world interaction prompt — plus the first two
scene rules (floor-assigned nurses, the acute transfer). Managed with
[Rojo](https://rojo.space).

## Open it

Standalone place:

```sh
rojo build game -o PsychWard.rbxlx
# open PsychWard.rbxlx in Roblox Studio, press Play
```

Live-sync into your own place instead:

```sh
rojo serve game
# Studio -> Plugins -> Rojo -> Connect   (rojo plugin install, once)
```

## The demo scene

| Key | Does |
|---|---|
| `1`–`8` | Switch role: nurse, psychiatrist, medical officer, administration, therapist, pharmacist, case manager, security. Each mounts that role's real terminal with live demo counts. |
| `P` | Patient action menu on the live demo patient. Switch roles and the same patient shows different actions; blocked actions stay visible with the reason. |
| hold `E` | The interaction prompt. Release early and it decays; alt-tab mid-hold and it cancels. |
| `F8` | Action log — every click reports its dotted id (also mirrored to the server ledger, see Output). |
| `F9` | UI kit sheet — every widget state frozen side by side. |

**Floors.** The tower behind spawn has three floors (climb the truss).
Nurses are floor-assigned: play the nurse (`1`) and climb — the station
re-signs-in as that floor's nurse with that floor's workload. Floor 3 is
the Acute ward.

**The acute rule.** A patient assessed as a danger to themself is sent to
Acute automatically. The demo patient starts distressed; left untreated
they escalate (45s per rung). Run *Risk assessment* (`P`, as nurse or
psychiatrist) on them once agitated: risk concludes high, and the header
changes to `Acute`, observation `1:1`, with the transfer narrated in the
action log. De-escalate them first and none of that happens — the ordering
of the patient menu is the game telling you what good practice looks like.

## Layout

```
game/
  default.project.json    the place: UI + a three-floor tower
  src/shared/             Tokens (palette/axes), Floors, GameState,
                          PsychUI/ (the framework: Create, Theme, Icons,
                          Hold, Widgets, Terminal, GlowButton)
  src/client/             Menus/ (the ten ports) + DevHarness + bootstrap
  src/server/             the PsychAction ledger
  tests/                  headless suite (lune) + fidelity audit
  PORTING.md              the component porting contract
```

## Verify

```sh
lune run game/tests/lint.luau            # every file parses (real Luau parser)
lune run game/tests/framework.spec.luau  # framework behaviour
lune run game/tests/state.spec.luau      # floors + the acute rule
lune run game/tests/menus.spec.luau      # all ten menus mount; every id fires
python3 game/tests/audit.py              # every TSX id/string crossed over
```

The suite runs the real modules against real instance trees headless —
events and tweens route through `PsychUI/Create.luau`, which degrades them
safely outside Roblox and records handlers so tests can fire them.

(`selene.toml`/`roblox.yml` are included for editors with a Luau-capable
selene build; the cargo-built selene in this container cannot parse Luau,
so the authoritative gates are the lune suite above.)

## Output

Every menu action lands in two places: the F8 overlay, and the server
ledger via the `PsychAction` RemoteEvent (visible in Studio's Output as
`[PsychAction] player -> section.entry`). Wire real behaviour by switching
on the id — `GameState.luau` already does for the patient-scoped ones.
