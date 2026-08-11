"use client";

/**
 * patient-action-menu.tsx
 * ---------------------------------------------------------------------------
 * What opens when you interact with a PATIENT. A header identifying who they
 * are and what state they're in, then the actions available to YOU.
 *
 * WHY THE HEADER CARRIES THE WEIGHT
 * ---------------------------------------------------------------------------
 * You should not be able to pick "restrain" without first seeing risk level,
 * legal status, observation level and allergies. So the header is not a title -
 * it is the decision context, and it sits above the actions on purpose:
 *
 *   legal status   -> you cannot discharge someone on an involuntary hold
 *   allergies      -> you must see this before any medication action
 *   agitation      -> tells you whether de-escalation is even plausible
 *   risk level     -> justifies (or doesn't) a restrictive intervention
 *
 * ROLE GATING IS THE MECHANIC
 * ---------------------------------------------------------------------------
 * The same patient shows different options depending on who is standing there.
 * A nurse can REQUEST a restraint; only a psychiatrist can AUTHORISE one.
 * Blocked actions stay visible but disabled with the reason shown, so the
 * player learns the hierarchy instead of wondering where the button went.
 *
 * DE-ESCALATION IS DELIBERATELY FIRST
 * ---------------------------------------------------------------------------
 * Restraint is last in the list and slowest to confirm. Talking is first and
 * instant. The menu's ordering and hold times are the game telling you what
 * good practice looks like, without a tutorial popup.
 */

import * as React from "react";
import {
  AlertTriangle,
  ClipboardList,
  Gavel,
  HeartPulse,
  Lock,
  LogOut,
  MessageSquare,
  Search,
  ShieldAlert,
  Stethoscope,
  TriangleAlert,
  X,
  type LucideIcon,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

export type StaffRole = "nurse" | "psychiatrist" | "orderly";
export type RiskLevel = "low" | "moderate" | "high";
export type LegalStatus = "voluntary" | "involuntary";
export type Mood = "calm" | "withdrawn" | "agitated" | "distressed";
export type ObsLevel = "general" | "15-min" | "1:1";

export interface Patient {
  id: string;
  name: string;
  age?: number;
  ward?: string;
  room?: string;
  risk: RiskLevel;
  legal: LegalStatus;
  mood: Mood;
  obs: ObsLevel;
  /** Free-text alerts surfaced in the header. Allergies belong here. */
  alerts?: string[];
  dayCount?: number;
}

interface Action {
  id: string;
  label: string;
  hint: string;
  icon: LucideIcon;
  /** Hold-to-confirm duration. 0 = instant. Longer = more consequential. */
  hold: number;
  group: string;
  roles: StaffRole[];
  /** Returns a reason string when unavailable, or null when allowed. */
  blockedBy?: (p: Patient) => string | null;
  weighty?: boolean;
}

export interface PatientActionMenuProps {
  patient: Patient;
  role?: StaffRole;
  onAction?: (actionId: string, patientId: string) => void;
  onClose?: () => void;
}

/* -------------------------------- catalogue ------------------------------- */

const ACTIONS: Action[] = [
  // ---- talk first. always.
  {
    id: "talk",
    label: "Talk",
    hint: "Check in, no clinical action",
    icon: MessageSquare,
    hold: 0,
    group: "Engage",
    roles: ["nurse", "psychiatrist", "orderly"],
  },
  {
    id: "deescalate",
    label: "De-escalate",
    hint: "Verbal intervention before anything restrictive",
    icon: MessageSquare,
    hold: 900,
    group: "Engage",
    roles: ["nurse", "psychiatrist", "orderly"],
    blockedBy: (p) =>
      p.mood === "calm" ? "Patient is calm - nothing to de-escalate" : null,
  },

  // ---- assess
  {
    id: "vitals",
    label: "Take vitals",
    hint: "BP, pulse, temperature",
    icon: HeartPulse,
    hold: 600,
    group: "Assess",
    roles: ["nurse"],
  },
  {
    id: "risk",
    label: "Risk assessment",
    hint: "Self-harm, harm to others, absconding",
    icon: ShieldAlert,
    hold: 1000,
    group: "Assess",
    roles: ["nurse", "psychiatrist"],
  },
  {
    id: "review",
    label: "Treatment review",
    hint: "Revisit the plan and its progress",
    icon: Stethoscope,
    hold: 1000,
    group: "Assess",
    roles: ["psychiatrist"],
  },
  {
    id: "notes",
    label: "Read chart",
    hint: "History, plan, recent notes",
    icon: ClipboardList,
    hold: 0,
    group: "Assess",
    roles: ["nurse", "psychiatrist"],
  },

  // ---- restrictive: visible to all, authorisable by few
  {
    id: "search",
    label: "Search",
    hint: "Person and belongings, for contraband",
    icon: Search,
    hold: 1200,
    group: "Restrictive",
    roles: ["nurse", "orderly"],
    weighty: true,
  },
  {
    id: "obs.raise",
    label: "Raise observation level",
    hint: "Move to closer or continuous watch",
    icon: TriangleAlert,
    hold: 900,
    group: "Restrictive",
    roles: ["psychiatrist"],
    blockedBy: (p) => (p.obs === "1:1" ? "Already on 1:1 - highest level" : null),
  },
  {
    id: "restrain.request",
    label: "Request restraint",
    hint: "Escalate to the on-call psychiatrist",
    icon: ShieldAlert,
    hold: 1400,
    group: "Restrictive",
    roles: ["nurse", "orderly"],
    weighty: true,
    blockedBy: (p) =>
      p.mood === "calm" || p.mood === "withdrawn"
        ? "Not justifiable - patient is not a danger right now"
        : null,
  },
  {
    id: "restrain.authorise",
    label: "Authorise restraint",
    hint: "Time-limited, reviewed, permanently logged",
    icon: Gavel,
    hold: 2200,
    group: "Restrictive",
    roles: ["psychiatrist"],
    weighty: true,
    blockedBy: (p) =>
      p.mood === "calm" || p.mood === "withdrawn"
        ? "Not justifiable - patient is not a danger right now"
        : null,
  },

  // ---- movement
  {
    id: "escort",
    label: "Escort",
    hint: "Accompany to another area",
    icon: LogOut,
    hold: 500,
    group: "Movement",
    roles: ["nurse", "orderly"],
  },
  {
    id: "discharge",
    label: "Begin discharge",
    hint: "With follow-up arrangements",
    icon: LogOut,
    hold: 1800,
    group: "Movement",
    roles: ["psychiatrist"],
    weighty: true,
    blockedBy: (p) =>
      p.legal === "involuntary"
        ? "On an involuntary hold - the hold must be lifted first"
        : null,
  },
];

/* ------------------------------ header styling ---------------------------- */

const riskStyle: Record<RiskLevel, string> = {
  low: "border-emerald-900 bg-emerald-950/60 text-emerald-400",
  moderate: "border-amber-900 bg-amber-950/60 text-amber-400",
  high: "border-red-900 bg-red-950/60 text-red-400",
};
const moodStyle: Record<Mood, string> = {
  calm: "border-emerald-900 bg-emerald-950/60 text-emerald-400",
  withdrawn: "border-white/15 bg-white/5 text-white/60",
  distressed: "border-amber-900 bg-amber-950/60 text-amber-400",
  agitated: "border-red-900 bg-red-950/60 text-red-400",
};
const legalStyle: Record<LegalStatus, string> = {
  voluntary: "border-white/15 bg-white/5 text-white/70",
  involuntary: "border-violet-900 bg-violet-950/60 text-violet-300",
};

function Tag({ children, cls }: { children: React.ReactNode; cls: string }) {
  return (
    <span
      className={`rounded-full border px-2 py-[2px] text-[10.5px] font-medium uppercase tracking-wide ${cls}`}
    >
      {children}
    </span>
  );
}

/* ------------------------------- hold button ------------------------------ */

function HoldRow({
  action,
  blocked,
  onFire,
}: {
  action: Action;
  blocked: string | null;
  onFire: () => void;
}) {
  const [progress, setProgress] = React.useState(0);
  const [holding, setHolding] = React.useState(false);
  const raf = React.useRef<number | null>(null);
  const start = React.useRef(0);
  const Icon = action.icon;

  const stop = () => {
    if (raf.current != null) cancelAnimationFrame(raf.current);
    raf.current = null;
  };
  React.useEffect(() => stop, []);

  const begin = () => {
    if (blocked) return;
    if (!action.hold) {
      onFire();
      return;
    }
    setHolding(true);
    start.current = performance.now();
    const tick = (now: number) => {
      const p = Math.min(1, (now - start.current) / action.hold);
      setProgress(p);
      if (p >= 1) {
        stop();
        setHolding(false);
        onFire();
        window.setTimeout(() => setProgress(0), 160);
        return;
      }
      raf.current = requestAnimationFrame(tick);
    };
    stop();
    raf.current = requestAnimationFrame(tick);
  };

  const end = () => {
    stop();
    setHolding(false);
    setProgress(0);
  };

  return (
    <button
      type="button"
      disabled={!!blocked}
      title={blocked ?? undefined}
      onPointerDown={begin}
      onPointerUp={end}
      onPointerLeave={end}
      className="group relative w-full overflow-hidden rounded-lg border border-white/[0.07] bg-white/[0.02] px-3 py-2 text-left outline-none transition-colors hover:border-white/20 hover:bg-white/[0.05] focus-visible:ring-2 focus-visible:ring-white/40 disabled:cursor-not-allowed disabled:opacity-40 disabled:hover:border-white/[0.07] disabled:hover:bg-white/[0.02]"
    >
      {/* hold meter */}
      <span
        aria-hidden="true"
        className="absolute inset-y-0 left-0 bg-white/[0.10]"
        style={{ width: `${progress * 100}%`, transition: holding ? "none" : "width 140ms linear" }}
      />
      <span className="relative flex items-center gap-3">
        <span
          className={`grid h-8 w-8 shrink-0 place-items-center rounded-md border transition-colors ${
            action.weighty
              ? "border-amber-900/70 text-amber-400/90"
              : "border-white/20 text-white/70"
          } group-hover:bg-white group-hover:text-black`}
        >
          <Icon className="h-[15px] w-[15px]" />
        </span>

        <span className="min-w-0 flex-1">
          <span className="flex items-center gap-1.5">
            <span className="truncate text-[13.5px] font-medium text-white">{action.label}</span>
            {action.weighty && (
              <TriangleAlert className="h-3 w-3 shrink-0 text-amber-400/80" aria-label="Logged, irreversible" />
            )}
            {blocked && <Lock className="h-3 w-3 shrink-0 text-white/40" aria-label="Unavailable" />}
          </span>
          <span className="block truncate text-[11.5px] text-white/45">
            {blocked ?? action.hint}
          </span>
        </span>

        <span className="shrink-0 font-mono text-[10.5px] tabular-nums text-white/35">
          {blocked ? "—" : action.hold === 0 ? "tap" : `${action.hold}ms`}
        </span>
      </span>
    </button>
  );
}

/* -------------------------------- component ------------------------------- */

export function PatientActionMenu({
  patient,
  role = "nurse",
  onAction,
  onClose,
}: PatientActionMenuProps) {
  const available = ACTIONS.filter((a) => a.roles.includes(role));
  const groups = Array.from(new Set(available.map((a) => a.group)));

  const initials = patient.name
    .split(" ")
    .map((s) => s[0])
    .slice(0, 2)
    .join("");

  return (
    <div
      role="dialog"
      aria-label={`Actions for ${patient.name}`}
      className="w-[380px] max-w-[calc(100vw-24px)] overflow-hidden rounded-2xl border border-white/10 bg-[#0A0A0A] shadow-[0_30px_80px_rgba(0,0,0,.7)]"
    >
      {/* ===================== HEADER = decision context ===================== */}
      <div className="relative border-b border-white/10 p-4">
        {/* a red hairline when this patient is high risk - visible before you read anything */}
        {patient.risk === "high" && (
          <span
            aria-hidden="true"
            className="absolute inset-x-0 top-0 h-[2px]"
            style={{
              background:
                "radial-gradient(60% 100% at 50% 0%, rgb(248,113,113) 0%, rgba(248,113,113,0) 100%)",
            }}
          />
        )}

        <div className="flex items-start gap-3">
          <span className="grid h-11 w-11 shrink-0 place-items-center rounded-xl border border-white/15 bg-white/[0.04] text-[14px] font-semibold text-white/80">
            {initials}
          </span>

          <div className="min-w-0 flex-1">
            <div className="flex items-baseline gap-2">
              <h2 className="truncate text-[16px] font-semibold tracking-[-0.01em] text-white">
                {patient.name}
              </h2>
              {patient.age != null && (
                <span className="shrink-0 text-[12px] text-white/40">{patient.age}</span>
              )}
            </div>
            <div className="mt-0.5 flex flex-wrap items-center gap-x-2 gap-y-0.5 font-mono text-[11px] text-white/40">
              <span>{patient.id}</span>
              {patient.ward && (
                <>
                  <span className="text-white/20">·</span>
                  <span>
                    {patient.ward}
                    {patient.room ? ` / ${patient.room}` : ""}
                  </span>
                </>
              )}
              {patient.dayCount != null && (
                <>
                  <span className="text-white/20">·</span>
                  <span>day {patient.dayCount}</span>
                </>
              )}
            </div>
          </div>

          {onClose && (
            <button
              type="button"
              onClick={onClose}
              aria-label="Close"
              className="grid h-7 w-7 shrink-0 place-items-center rounded-md text-white/40 transition-colors hover:bg-white/10 hover:text-white"
            >
              <X className="h-4 w-4" />
            </button>
          )}
        </div>

        {/* the four facts that gate the actions below */}
        <div className="mt-3 flex flex-wrap gap-1.5">
          <Tag cls={riskStyle[patient.risk]}>{patient.risk} risk</Tag>
          <Tag cls={legalStyle[patient.legal]}>{patient.legal}</Tag>
          <Tag cls={moodStyle[patient.mood]}>{patient.mood}</Tag>
          <Tag cls="border-white/15 bg-white/5 text-white/70">{patient.obs} obs</Tag>
        </div>

        {/* alerts - must be seen before any medication action */}
        {patient.alerts && patient.alerts.length > 0 && (
          <div className="mt-3 flex items-start gap-2 rounded-lg border border-amber-900/60 bg-amber-950/30 px-2.5 py-2">
            <AlertTriangle className="mt-[1px] h-3.5 w-3.5 shrink-0 text-amber-400" />
            <div className="min-w-0 text-[11.5px] leading-snug text-amber-200/90">
              {patient.alerts.join(" · ")}
            </div>
          </div>
        )}
      </div>

      {/* ========================= actions, by group ========================= */}
      <div className="max-h-[46vh] overflow-y-auto p-3">
        {groups.map((g) => (
          <div key={g} className="mb-3 last:mb-0">
            <div className="px-1 pb-1.5 text-[10.5px] uppercase tracking-[0.12em] text-white/35">
              {g}
            </div>
            <div className="flex flex-col gap-1.5">
              {available
                .filter((a) => a.group === g)
                .map((a) => (
                  <HoldRow
                    key={a.id}
                    action={a}
                    blocked={a.blockedBy?.(patient) ?? null}
                    onFire={() => onAction?.(a.id, patient.id)}
                  />
                ))}
            </div>
          </div>
        ))}
      </div>

      <div className="border-t border-white/10 px-4 py-2 text-[11px] text-white/35">
        Hold an action to confirm. Longer hold = heavier consequence.
      </div>
    </div>
  );
}

export default PatientActionMenu;
