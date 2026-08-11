# psych-ui

Interface kit for a psychiatric-facility management game. React + TypeScript +
Tailwind, components authored against a black ground with white-alpha strokes.

```bash
cd psych-ui
npm install
npm run dev
```

## What's in here

| Component | File | Accent |
|---|---|---|
| Interaction prompt | `components/ui/interaction-prompt.tsx` | — |
| Patient action menu | `components/ui/patient-action-menu.tsx` | — |
| Nurse station | `components/ui/nurse-station-menu.tsx` | sky |
| Psychiatrist | `components/ui/psychiatrist-menu.tsx` | violet |
| Medical officer | `components/ui/medical-officer-menu.tsx` | indigo |
| Pharmacist | `components/ui/pharmacist-menu.tsx` | lime |
| Therapist | `components/ui/therapist-menu.tsx` | fuchsia |
| Case manager | `components/ui/case-manager-menu.tsx` | pink |
| Security | `components/ui/security-menu.tsx` | slate |

Four demo pages, switchable from the top nav:

- **Kit sheet** — every button and state frozen side by side, since the live
  components animate and you can never actually *look* at a half-held button.
- **Terminals** — all seven role workstations, one at a time.
- **Prompts** — the hold-to-confirm interaction prompt across its hold range.
- **Patient menu** — role-gated actions, with blocked ones shown and explained.

## The two ideas the kit encodes

**Hold duration is the design language.** A glance is instant, signing for a
controlled drug takes a beat, and restraining a patient makes you sit on the key
long enough to reconsider. Ordering and hold time teach good practice without a
tutorial popup — de-escalation is first and fast, restraint is last and slow.

**Authority is a layer cake, and each role sees the layers it does not own as
read-only or not at all.** The nurse executes, the psychiatrist decides
clinically, administration runs the institution. Every row the nurse menu shows
with a lock is editable on the psychiatrist's terminal, and the reverse holds
too — observations the nurse records are read-only to the doctor.

## Conventions

- Path alias `@/` → `src/`, so components import each other as
  `@/components/ui/interaction-prompt`. Files drop in verbatim from the design
  source.
- `Tone` is always `neutral | good | warn | crit` — `warn` means act this shift,
  `crit` means act now.
- `readOnly` renders a lock, `weighty` renders a warning triangle for anything
  irreversible or permanently logged.

## Not yet ported

`admin-slideout` is referenced by the kit sheet footer and the nurse menu's
comments but has not been supplied yet. The kit sheet draws its edge-tab states
inline (section 08) rather than importing it.
