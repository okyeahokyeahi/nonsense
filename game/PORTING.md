# Porting psych-ui components to the game

The contract for turning a `psych-ui/components/*.tsx` file into a
`game/src/client/Menus/*.luau` module. `InteractionPrompt.luau` is the
reference port — read it first, then the framework headers.

## The framework (read, use, do not modify)

| Module | Gives you |
|---|---|
| `PsychShared/PsychUI/Create.luau` | `Create.el/frame/button/text` builders with sugar (`corner`, `stroke`, `padding`, `layout`, `gradient`, `children`, `onActivated`-style events). **Every event connection, tween, delay and defer goes through Create** (`connect`, `tween`, `delay`, `defer`, `onRenderStep`) — the headless test runtime has no events or TweenService, and Create degrades them safely while recording handlers in `Create.registry` so tests can fire them. A raw `:Connect()` anywhere in a menu breaks the test suite. |
| `Theme.luau` | Every colour/alpha/font/radius from the Tailwind classes (`Theme.whiteT(15)` = white/15, `toneText`, `toneChip`, `violetChip`, `alertStrip`, `weighty`, `lock`, `RADIUS`, `TEXT`, motion specs). Do not hardcode a colour that Theme already names. |
| `Icons.luau` | lucide names → glyph/monogram. Pass the lucide name as a string (`icon = "ShieldAlert"`); unknown names degrade safely. `Icons.lock()` is the composed readOnly marker (Widgets applies it for you). |
| `Hold.luau` | The hold-to-confirm engine (ramp, decay, once-guard). `Hold.new{ durationMs, onProgress(p, holding), onFire }`, drive with `:begin()/:release()`. |
| `Widgets.luau` | `chip(text, tone)`, `tag(text, style, opts)` (styles: `"good"/"warn"/"crit"/"violet"/"outline"/"meta"` or a custom table), `accentChip(text, accentColor)`, `keycap`, `entryRow(entry, ctx)`, `columnHeader`. |
| `Terminal.luau` | The whole station bar. You supply content; it does identity block, tabs, glide pill, panels, clamping, hover/close, chevrons. |
| `GlowButton.luau` | The interaction-prompt visual (only needed if your component uses it). |
| `PsychShared/Tokens.luau` | `Tokens.ROLES.<role>.color/label/axis`, severities, tag vocabularies. Accents come from here, never hardcoded. |

`Floors.luau` / `GameState.luau` are the demo scene's state — menus never
require them (menus stay presentation-only).

## Module shape (every menu)

```lua
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)

local M = {}

-- props: parent, onAction(dottedId [, patientId]), plus the component's data
-- props (same names as the TSX: nurse/doctor/officer/counts/patient/role/...)
function M.mount(props)
	-- build and return { destroy = fn, ... }
end

-- The TSX usage example's data, so the demo scene can mount it verbatim.
-- NO parent/onAction here - the harness injects those.
function M.demo()
	return { ... }
end

return M
```

Terminal-shaped menus are mostly a `buildNav(counts)` port plus one
`UI.Terminal.mount` call:

```lua
return UI.Terminal.mount({
	parent = props.parent,
	name = "PsychiatristMenu",
	accent = Tokens.ROLES.psychiatrist.color,
	identity = { icon = "BrainCircuit", title = "Clinician", pills = {
		{ text = props.doctor.unit },                  -- outline meta pill
		{ text = "on call", style = "accent" },        -- accent-family pill
	} },
	signedIn = { name = props.doctor.name or "Psychiatrist", subtitle = "Consultant", icon = "Stethoscope" },
	nav = buildNav(props.counts or {}),
	onAction = props.onAction,
})
```

## Fidelity contract (the whole point)

For your assigned TSX files, EVERYTHING crosses over:

1. **Every entry**: `id` (verbatim), `label`, `description`, `icon` (lucide
   name string), `badge` source (`c.x != nil and String(c.x) or nil` —
   an omitted count means NO chip, never a "0"), `tone`, `readOnly`,
   `weighty`. Copy label/description strings **verbatim** — they are game
   copy, not placeholders.
2. **Every nav item**: id, label, badge + tone rules (including conditional
   tones like `(c.pendingReviews ?? 0) > 0 ? "crit" : "good"`).
3. **Bespoke per-role fields** render, not just exist. Express them as
   `entry.pills = { { text, style, opts } }` where a tag pill fits
   (bands, outcomes, blockers, calledBy, requiredBy — requiredBy uses
   `style = "violet"`: the psychiatrist's colour, on purpose). Where a pill
   does NOT fit (security's ordered rung digits, pharmacy's tri-exit verbs
   if styled specially, admin's everything), build it in your own file with
   Create/Theme — `entry.decorate = function(ctx)` gives you the row's
   `labelLine/desc/tile/icon` to extend. **Never edit the framework.**
4. **The header comment**: each TSX opens with a design essay (the
   inversion, the axis, the palette reasoning). Port its substance as the
   Luau file's header comment — it is the design record.
5. **Interaction logic** (patient menu, admin): port behaviour exactly —
   `blockedBy` reasons shown in-row while the row stays visible+disabled,
   per-action hold durations, de-escalation first / restraint last, admin
   search keeping a group only if something matches, expandable children,
   backdrop click-to-close, hotkey toggle, edge tab only for
   `role == "administration"`.

## Style

Tabs. Double quotes. Comment like the framework files do — say why, not
what. All state lives in locals + the returned handle; no globals.

## Self-check before you finish

```
lune run game/tests/lint.luau          # your files must parse
lune run game/tests/framework.spec.luau # must stay 45/45
```

Then mount-smoke your own menus: copy `game/tests/framework.spec.luau`'s
pattern into a scratch file under the scratchpad (NOT into game/tests),
`H.load`, require your menu through `T.require`, `mount` it with `demo()`
plus a fake `onAction`, and `Create.fire` a few rows to confirm ids come
through. Delete the scratch file when done.
