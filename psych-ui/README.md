# psych-ui

UI components for a singleplayer psychiatric-facility management game. Ten
components: eight role terminals, a per-patient action menu, and the world
interaction prompt.

Everything here is singleplayer. There are no lobby, invite, chat, roster or
permission-sharing features anywhere in this folder.

## Dependencies

Only three, and every component uses the same three:

```
react            ^18
framer-motion    ^13      (layoutId shared-layout animation, AnimatePresence)
lucide-react     latest   (icons)
```

Tailwind CSS provides the classes. No shadcn/ui, no Radix, no internal imports
between files — **every component is standalone and can be copied out on its
own.** That is deliberate: you can drop one file into the game without dragging
the rest of the folder behind it.

## Layout

```
components/
  interaction-prompt.tsx      hold-E or click, with a hold ramp
  patient-action-menu.tsx     header + gated actions on one patient
  admin-slideout.tsx          administration, slides in from the screen edge
  nurse-station-menu.tsx      \
  psychiatrist-menu.tsx        |
  medical-officer-menu.tsx     |  seven terminal bars, identical geometry,
  pharmacist-menu.tsx          |  one accent and one axis each
  therapist-menu.tsx           |
  case-manager-menu.tsx        |
  security-menu.tsx           /
tokens/
  roles.ts                    the palette, the axes, the tag vocabularies
demos/
  ui-kit-sheet.tsx            every button in every state, frozen side by side
  four-terminals-demo.tsx     security / pharmacy / case mgmt / medical
```

## The eight roles

Each terminal is built on a different **axis**. A menu that is just "the nurse
menu with different powers" is not worth building eight times, so each role has
its own organising question, its own urgent counter, and where the axis needs
it, its own tag vocabulary.

| Role | Accent | Axis | Urgent counter |
|---|---|---|---|
| Nurse | `#38bdf8` sky | the shift — execute what others decided | medications overdue |
| Psychiatrist | `#c4b5fd` violet | authority — decide clinically | pending reviews |
| Medical officer | `#818cf8` indigo | the body nobody else watches | overdue monitoring |
| Administration | `#2dd4bf` teal | the institution | incidents awaiting sign-off |
| Therapy | `#e879f9` fuchsia | disclosure — what leaves the room | undisclosed risk |
| Pharmacy | `#a3e635` lime | the veto — clear / query / refuse | CD register balance |
| Case management | `#f472b6` pink | the exit — blockers outside | delayed discharges (bed-days) |
| Security | `#94a3b8` slate | force, and its record | active incident |

### The authority layer cake, and the three roles that escape it

Four roles stack by authority: the **nurse** executes, the **psychiatrist** and
**medical officer** decide clinically, **administration** runs the institution.
Each sees the layers it does not own as read-only, or not at all.

Three roles deliberately do not fit that stack, which is what keeps them from
being reskins:

- **Therapy** turns on *disclosure*, not authority. It has almost no ward power
  — cannot prescribe, cannot set observation level, cannot discharge — but it is
  the only role holding material the ward cannot see. Entries carry a
  confidentiality band (`session` / `team` / `ward`) instead of a lock. A lock
  says *someone else owns this*; a band says *this is how far it travels*.

- **Pharmacy** turns on the *veto*. It adds nothing and can stop anything, so
  every screened item exits by exactly one of three outcomes. It is also the
  only place in the whole structure where a role hard-stops someone senior to
  it: a pharmacist can refuse a consultant's prescription (`stops psych`).

- **Case management** turns on the *exit*. Its blockers are all outside the
  building — housing, funding, placement, family, court — so its work is mostly
  chasing other organisations, and entries name what is actually in the way.

### Two cross-role tensions worth wiring up

These are the interesting bits of the model, and they only exist because the
axes differ:

1. **The medical officer audits the psychiatrist.** Its most urgent work is
   *caused by* psychiatric prescribing — clozapine needs neutrophil counts,
   lithium needs renal and thyroid, antipsychotics lengthen QTc. Those entries
   are tagged with the drug that mandates them, in the psychiatrist's own
   violet, so the causal chain is visible. Where monitoring is a *condition* of
   the drug continuing it is marked `mandatory`: let it lapse and the
   prescription has to stop. **That role can halt a consultant by doing
   nothing** — the only power in the building exercised by omission.

2. **Security has the least access and the most physical power.** It can put
   hands on a patient and is permitted to read the least about them — diagnosis,
   medication, care plans and session notes are all locked. It sees *behaviour*
   and never sees *why*. The one clinical thing it gets is the risk flag,
   because you cannot safely respond to someone without it. Force is also
   *ordered*, and the rungs render: `1` presence → `2` verbal → `3` guiding hold
   → `4` restraint, so a player reaching for rung 4 can see what they skipped.

## The palette rule

Eight roles broke a hue-only system. Four accents were already taken and three
hues are reserved for severity, which left roughly three usable slots for four
new roles. Resolved three ways rather than by picking near-duplicates:

- **Pharmacy takes lime** — the green pharmacy cross is a free real-world
  anchor, and 82° sits clear of both amber-warn (43°) and emerald-good (160°).
- **Medical takes indigo**, one step from the psychiatrist's violet. Not the
  palette running out: both are doctors, both prescribe, and you should read
  "a doctor's terminal" first and "which kind" second.
- **Security gives up hue entirely** — the only role with no clinical function
  is the only grey one.

What makes it hold together is one rule:

> A role accent and a severity colour never occupy the same slot.
> Role accent → identity block, role subtitle, focus ring, capacity pill.
> Severity → count chips, toned entry icons, alert strips.

Because they never appear in the same position, hue proximity never becomes
on-screen ambiguity. Break the rule and lime pharmacy starts reading as a "good"
state.

## Usage

Every terminal takes the same two props plus a callback:

```tsx
import SecurityMenu from "./components/security-menu";

<SecurityMenu
  officer={{ name: "R. Mbeki", post: "Ward B / Main", onResponseTeam: true }}
  counts={{ activeIncident: 1, reportsOwing: 3, onWard: 22 }}
  onAction={(id) => handle(id)}   // e.g. "respond.restraint"
/>
```

`onAction` receives a dotted id (`section.entry`) and nothing else — the
components hold no game state. Counts are all optional; omit one and its chip
disappears rather than rendering a zero.

The interaction prompt is the one component with real interaction logic:

```tsx
<InteractionPrompt
  label="Inspect"          // default; there are a lot of other verbs
  holdMs={900}             // 0 = tap only
  onActivate={() => {}}
/>
```

Hold-to-confirm runs on `requestAnimationFrame`, guards against `e.repeat`, and
cancels on `window.blur` so alt-tabbing mid-hold does not fire the action. Hold
time encodes consequence: tap for conversation, ~300ms for routine, ~900ms for
deliberate, 1400–2200ms for anything logged or irreversible.

## Panel sizing

The terminal dropdowns measure themselves on open and nudge back inside the
viewport (`clampIntoView`), because panel widths vary from two columns to three
and no fixed alignment rule survives that. Panels are also capped at
`calc(100vw - 24px)` and wrap their columns, since a three-column panel is
~1100px wide and would otherwise clip off the right edge below about 1150px.

Columns are `w-max shrink-0`, **not** `w-full` — in a wrapping flex container a
`w-full` child claims an entire row, which stacks every column even on a wide
screen.

Verified: all panels open without clipping from 1500px down to 768px.

## What is not built yet

- Terminals exist for eight roles; the only thing that works on an actual
  *person* is `patient-action-menu.tsx`. Staff and rooms have no equivalent, so
  you cannot walk up to a nurse who is about to burn out, or to a seclusion
  room, and do anything.
- No save/load shape, no state management — these are presentation components.
