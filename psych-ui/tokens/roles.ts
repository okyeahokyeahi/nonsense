/**
 * roles.ts
 * ---------------------------------------------------------------------------
 * Single source of truth for the role and severity palettes.
 *
 * The components hardcode their own accent as Tailwind classes, because each
 * one is meant to be droppable into a project on its own with no shared
 * imports. This file is the reference those hardcoded values agree with - use
 * it for anything OUTSIDE the terminals (HUD elements, minimap pins, staff
 * portraits, save-game role icons) so the rest of the game stays in step.
 *
 * THE RULE THAT MAKES EIGHT ROLES POSSIBLE
 * ---------------------------------------------------------------------------
 * A role accent and a severity colour never occupy the same slot:
 *
 *     role accent  ->  identity block, role subtitle, focus ring, capacity pill
 *     severity     ->  count chips, toned entry icons, alert strips
 *
 * Because they never appear in the same position, two hues being near each
 * other on the wheel never becomes an ambiguity on screen. Break that rule and
 * the eight-role palette stops working - lime pharmacy starts reading as a
 * "good" state, indigo medical starts reading as a severity.
 */

export type Role =
  | "nurse"
  | "psychiatrist"
  | "medicalOfficer"
  | "administration"
  | "therapist"
  | "pharmacist"
  | "caseManager"
  | "security";

export type Severity = "neutral" | "good" | "warn" | "crit";

export interface RoleToken {
  /** Display name as it appears in the terminal identity block. */
  label: string;
  /** The accent, as authored. `null` hue means achromatic by design. */
  hex: string;
  hue: number | null;
  /** Tailwind colour family the component uses, for class construction. */
  family: string;
  /** What the terminal is organised around. Not decoration - it drives content. */
  axis: string;
  /** The counter that should make a player act before anything else. */
  urgentCounter: string;
  /** The component file that implements this role. */
  component: string;
}

export const ROLES: Record<Role, RoleToken> = {
  nurse: {
    label: "Nurse Station",
    hex: "#38bdf8",
    hue: 199,
    family: "sky",
    axis: "the shift - execute what others decided",
    urgentCounter: "medications overdue",
    component: "nurse-station-menu.tsx",
  },
  psychiatrist: {
    label: "Clinician",
    hex: "#c4b5fd",
    hue: 253,
    family: "violet",
    axis: "authority - decide clinically, author the plan",
    urgentCounter: "pending reviews",
    component: "psychiatrist-menu.tsx",
  },
  medicalOfficer: {
    label: "Medical",
    hex: "#818cf8",
    hue: 239,
    family: "indigo",
    // Deliberately violet's sibling: both are doctors, both prescribe. You should
    // read "a doctor's terminal" first and "which kind of doctor" second.
    axis: "the body - physical health nobody else watches",
    urgentCounter: "overdue monitoring",
    component: "medical-officer-menu.tsx",
  },
  administration: {
    label: "Administration",
    hex: "#2dd4bf",
    hue: 173,
    family: "teal",
    axis: "the institution - budget, staffing, policy",
    urgentCounter: "incidents awaiting sign-off",
    component: "admin-slideout.tsx",
  },
  therapist: {
    label: "Therapy",
    hex: "#e879f9",
    hue: 289,
    family: "fuchsia",
    axis: "disclosure - how far does this travel",
    urgentCounter: "undisclosed risk",
    component: "therapist-menu.tsx",
  },
  pharmacist: {
    label: "Pharmacy",
    hex: "#a3e635",
    hue: 82,
    family: "lime",
    // The green pharmacy cross is a free real-world anchor, and 82 degrees sits
    // clear of both amber-warn (43) and emerald-good (160).
    axis: "the veto - clear, query or refuse",
    urgentCounter: "controlled drug register balance (must be zero)",
    component: "pharmacist-menu.tsx",
  },
  caseManager: {
    label: "Case management",
    hex: "#f472b6",
    hue: 330,
    family: "pink",
    axis: "the exit - blockers outside the building",
    urgentCounter: "delayed discharges, in bed-days",
    component: "case-manager-menu.tsx",
  },
  security: {
    label: "Security",
    hex: "#94a3b8",
    hue: null,
    family: "slate",
    // The only role with no clinical function, so the only achromatic one.
    // The absence of a hue is the statement.
    axis: "force, and its record",
    urgentCounter: "active incident",
    component: "security-menu.tsx",
  },
};

export const SEVERITY: Record<Severity, { hex: string; hue: number | null; meaning: string }> = {
  neutral: { hex: "#a3a3a3", hue: null, meaning: "just a number" },
  good: { hex: "#34d399", hue: 160, meaning: "nothing outstanding" },
  warn: { hex: "#fbbf24", hue: 43, meaning: "act this shift" },
  crit: { hex: "#f87171", hue: 0, meaning: "act now" },
};

/**
 * Tag vocabularies. Each terminal invented the one its axis needed, so they are
 * NOT interchangeable - a lock and a band make different claims:
 *
 *     lock   another role owns this; you may only read it
 *     band   how far this information is permitted to travel  (therapy)
 *     rung   position on an ordered force ladder               (security)
 *     exit   which of three outcomes this is                   (pharmacy)
 *     block  what is stopping this, outside your authority     (case mgmt)
 *     drug   which prescription mandates this test             (medical)
 */
export const TAG_VOCABULARY = {
  universal: ["readOnly (lock)", "weighty (triangle)"],
  therapist: ["session", "team", "ward"],
  security: ["rung 1-4", "nurse calls", "psych authorises", "your call"],
  pharmacist: ["clear", "query", "refuse", "stops psych"],
  caseManager: ["housing", "funding", "placement", "family", "court", "needs psych", "outside"],
  medicalOfficer: ["mandatory", "<drug name>"],
} as const;

/** Role accent as a hex string, for canvas / WebGL / non-Tailwind contexts. */
export function roleAccent(role: Role): string {
  return ROLES[role].hex;
}

/** Severity as a hex string. */
export function severityColor(s: Severity): string {
  return SEVERITY[s].hex;
}
