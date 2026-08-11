"use client";

/**
 * psychiatrist-menu.tsx
 * ---------------------------------------------------------------------------
 * Terminal menu for the PSYCHIATRIST in a psychiatric-facility management game.
 * Same station-bar shape as the nurse computer, deliberately: both are clinical
 * workstations you walk up to and scan. The difference is authority, not layout.
 *
 * THE INVERSION - this is the whole idea
 * ---------------------------------------------------------------------------
 * Every row the NURSE menu shows with a lock is editable here:
 *     care plans        nurse: view only    ->  psychiatrist: authors them
 *     medication orders nurse: administers  ->  psychiatrist: prescribes them
 *     diagnosis         nurse: not present  ->  psychiatrist: owns it
 *
 * And the reverse holds, which keeps this from being "nurse menu plus powers":
 *     observation checks nurse: records     ->  psychiatrist: reads them
 *     vitals             nurse: records     ->  psychiatrist: reads them
 *     facility policy    admin: owns        ->  psychiatrist: not present
 *     budget / staffing  admin: owns        ->  psychiatrist: not present
 *
 * So three roles sit in a layer cake: the nurse executes, the psychiatrist
 * decides clinically, administration runs the institution. Each sees the
 * layers it does not own as read-only, or not at all.
 *
 * The number that matters here is PENDING REVIEWS - nurses paging you. It is
 * the psychiatrist's equivalent of the nurse's "meds overdue": the count that
 * should make you act before anything else.
 *
 * Usage:
 *   <PsychiatristMenu
 *     doctor={{ name: "Dr. Vance", unit: "Adult Acute", onCall: true }}
 *     counts={{ pendingReviews: 3, sessionsToday: 6, plansDue: 2, ... }}
 *     onAction={(id) => handle(id)}
 *   />
 */

import * as React from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Activity,
  AlertTriangle,
  BrainCircuit,
  CalendarClock,
  ChevronDown,
  ClipboardList,
  Eye,
  FileSignature,
  FileText,
  Gavel,
  HeartPulse,
  Inbox,
  Lock,
  LogOut,
  NotebookPen,
  Pill,
  Scale,
  ShieldAlert,
  Stethoscope,
  TriangleAlert,
  Users,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

type Tone = "neutral" | "good" | "warn" | "crit";

export interface DoctorInfo {
  name?: string;
  unit?: string;
  onCall?: boolean;
}

export interface PsychiatristCounts {
  caseload?: number;
  pendingReviews?: number;
  sessionsToday?: number;
  plansDue?: number;
  newReferrals?: number;
  cosignRequired?: number;
}

interface Entry {
  id: string;
  label: string;
  description: string;
  icon: React.ElementType;
  badge?: string;
  tone?: Tone;
  /** Rendered with a lock: this role consumes it, another role owns it. */
  readOnly?: boolean;
  /** Irreversible / legally weighty - gets a warning triangle. */
  weighty?: boolean;
}

interface Column {
  title: string;
  entries: Entry[];
}

interface NavItem {
  id: string;
  label: string;
  badge?: string;
  tone?: Tone;
  columns?: Column[];
}

export interface PsychiatristMenuProps {
  doctor?: DoctorInfo;
  counts?: PsychiatristCounts;
  onAction?: (id: string) => void;
  className?: string;
}

/* ------------------------------- menu content ----------------------------- */

function buildNav(c: PsychiatristCounts): NavItem[] {
  return [
    {
      id: "caseload",
      label: "Caseload",
      badge: c.caseload != null ? String(c.caseload) : undefined,
      columns: [
        {
          title: "My patients",
          entries: [
            {
              id: "caseload.list",
              label: "Full caseload",
              description: "Everyone under your care",
              icon: Users,
              badge: c.caseload != null ? String(c.caseload) : undefined,
            },
            {
              id: "caseload.today",
              label: "Today's sessions",
              description: "Scheduled appointments",
              icon: CalendarClock,
              badge: c.sessionsToday != null ? String(c.sessionsToday) : undefined,
            },
            {
              id: "caseload.referrals",
              label: "New referrals",
              description: "Awaiting first assessment",
              icon: Inbox,
              badge: c.newReferrals != null ? String(c.newReferrals) : undefined,
              tone: "warn",
            },
          ],
        },
        {
          title: "Clinical picture",
          entries: [
            {
              id: "caseload.deteriorating",
              label: "Deteriorating",
              description: "Trending worse since last review",
              icon: TriangleAlert,
              badge: "2",
              tone: "crit",
            },
            {
              id: "caseload.stable",
              label: "Stable",
              description: "Responding to current plan",
              icon: Activity,
              badge: "9",
              tone: "good",
            },
            {
              id: "caseload.longstay",
              label: "Long stay review",
              description: "Admitted over 90 days",
              icon: CalendarClock,
              badge: "3",
            },
          ],
        },
        {
          title: "From the ward",
          entries: [
            {
              id: "caseload.observations",
              label: "Nursing observations",
              description: "Checks and behaviour logs",
              icon: Eye,
              readOnly: true,
            },
            {
              id: "caseload.vitals",
              label: "Vital signs",
              description: "Recorded by nursing staff",
              icon: HeartPulse,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "assess",
      label: "Assessment",
      columns: [
        {
          title: "Examine",
          entries: [
            {
              id: "assess.mse",
              label: "Mental state exam",
              description: "Appearance, mood, thought, insight",
              icon: BrainCircuit,
            },
            {
              id: "assess.risk",
              label: "Risk assessment",
              description: "Self-harm, harm to others, absconding",
              icon: ShieldAlert,
              tone: "warn",
            },
            {
              id: "assess.capacity",
              label: "Capacity assessment",
              description: "Ability to consent to treatment",
              icon: Scale,
              weighty: true,
            },
          ],
        },
        {
          title: "Conclude",
          entries: [
            {
              id: "assess.diagnosis",
              label: "Diagnosis",
              description: "Set or revise the working diagnosis",
              icon: Stethoscope,
            },
            {
              id: "assess.formulation",
              label: "Formulation",
              description: "How you understand this presentation",
              icon: NotebookPen,
            },
            {
              id: "assess.note",
              label: "Clinical note",
              description: "Your own record of the encounter",
              icon: FileText,
            },
          ],
        },
      ],
    },

    {
      id: "prescribe",
      label: "Prescribe",
      badge: c.cosignRequired != null && c.cosignRequired > 0 ? String(c.cosignRequired) : undefined,
      tone: (c.cosignRequired ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Orders",
          entries: [
            {
              id: "prescribe.new",
              label: "New prescription",
              description: "Nursing staff will administer it",
              icon: Pill,
            },
            {
              id: "prescribe.active",
              label: "Active medications",
              description: "Everything currently ordered",
              icon: ClipboardList,
            },
            {
              id: "prescribe.change",
              label: "Adjust or taper",
              description: "Change dose, or plan a withdrawal",
              icon: Activity,
            },
            {
              id: "prescribe.stop",
              label: "Discontinue",
              description: "Stop an order and say why",
              icon: LogOut,
            },
          ],
        },
        {
          title: "Protocols",
          entries: [
            {
              id: "prescribe.prn",
              label: "PRN protocol",
              description: "What nurses may give without asking",
              icon: FileSignature,
            },
            {
              id: "prescribe.rapid",
              label: "Rapid tranquillisation",
              description: "Emergency sedation limits",
              icon: ShieldAlert,
              tone: "crit",
              weighty: true,
            },
          ],
        },
        {
          title: "Safety",
          entries: [
            {
              id: "prescribe.interactions",
              label: "Interaction check",
              description: "Screen against current orders",
              icon: AlertTriangle,
              badge: "1",
              tone: "crit",
            },
            {
              id: "prescribe.cosign",
              label: "Awaiting co-signature",
              description: "Controlled scripts needing a second doctor",
              icon: FileSignature,
              badge: c.cosignRequired != null ? String(c.cosignRequired) : undefined,
              tone: "warn",
            },
          ],
        },
      ],
    },

    {
      id: "plans",
      label: "Care Plans",
      badge: c.plansDue != null && c.plansDue > 0 ? String(c.plansDue) : undefined,
      tone: (c.plansDue ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Author",
          entries: [
            {
              id: "plans.write",
              label: "Write care plan",
              description: "The plan nursing staff follow",
              icon: NotebookPen,
            },
            {
              id: "plans.goals",
              label: "Treatment goals",
              description: "What good looks like for this patient",
              icon: Activity,
            },
            {
              id: "plans.therapy",
              label: "Allocate therapy",
              description: "Assign to a therapist and modality",
              icon: Users,
            },
          ],
        },
        {
          title: "Maintain",
          entries: [
            {
              id: "plans.due",
              label: "Reviews due",
              description: "Plans past their review date",
              icon: CalendarClock,
              badge: c.plansDue != null ? String(c.plansDue) : undefined,
              tone: "warn",
            },
            {
              id: "plans.observation",
              label: "Set observation level",
              description: "General, 15-minute, or 1:1",
              icon: Eye,
            },
          ],
        },
      ],
    },

    {
      id: "authorise",
      label: "Authorise",
      columns: [
        {
          title: "Restrictive practice",
          entries: [
            {
              id: "auth.restraint",
              label: "Approve restraint",
              description: "Reviewed, time-limited, recorded",
              icon: ShieldAlert,
              tone: "crit",
              weighty: true,
            },
            {
              id: "auth.seclusion",
              label: "Authorise seclusion",
              description: "Requires review at fixed intervals",
              icon: Lock,
              tone: "crit",
              weighty: true,
            },
            {
              id: "auth.hold",
              label: "Involuntary hold",
              description: "Detain for treatment - legal weight",
              icon: Gavel,
              tone: "crit",
              weighty: true,
            },
          ],
        },
        {
          title: "Movement",
          entries: [
            {
              id: "auth.leave",
              label: "Grant leave",
              description: "Escorted or unescorted pass",
              icon: LogOut,
            },
            {
              id: "auth.transfer",
              label: "Transfer ward",
              description: "Move to a different level of care",
              icon: Users,
            },
            {
              id: "auth.discharge",
              label: "Authorise discharge",
              description: "With follow-up arrangements",
              icon: FileSignature,
              weighty: true,
            },
          ],
        },
      ],
    },

    {
      id: "requests",
      label: "Requests",
      badge: c.pendingReviews != null && c.pendingReviews > 0 ? String(c.pendingReviews) : undefined,
      tone: (c.pendingReviews ?? 0) > 0 ? "crit" : "good",
      columns: [
        {
          title: "From nursing",
          entries: [
            {
              id: "requests.pages",
              label: "Urgent reviews",
              description: "Nurses have paged you",
              icon: Inbox,
              badge: c.pendingReviews != null ? String(c.pendingReviews) : undefined,
              tone: "crit",
            },
            {
              id: "requests.planchange",
              label: "Plan change requests",
              description: "Nursing asking you to revise a plan",
              icon: NotebookPen,
              badge: "2",
              tone: "warn",
            },
            {
              id: "requests.incidents",
              label: "Incident reports",
              description: "Filed on the ward, for your review",
              icon: AlertTriangle,
              readOnly: true,
            },
          ],
        },
        {
          title: "Colleagues",
          entries: [
            {
              id: "requests.secondopinion",
              label: "Request second opinion",
              description: "Ask another psychiatrist to review",
              icon: Stethoscope,
            },
            {
              id: "requests.mdt",
              label: "Refer to MDT",
              description: "Take it to the team meeting",
              icon: Users,
            },
            {
              id: "requests.handover",
              label: "On-call handover",
              description: "Hand your caseload to the next doctor",
              icon: LogOut,
            },
          ],
        },
      ],
    },
  ];
}

/* --------------------------------- helpers -------------------------------- */

const toneText: Record<Tone, string> = {
  neutral: "text-neutral-400",
  good: "text-emerald-400",
  warn: "text-amber-400",
  crit: "text-red-400",
};

const toneChip: Record<Tone, string> = {
  neutral: "border-white/15 bg-white/5 text-white/70",
  good: "border-emerald-900 bg-emerald-950/60 text-emerald-400",
  warn: "border-amber-900 bg-amber-950/60 text-amber-400",
  crit: "border-red-900 bg-red-950/60 text-red-400",
};

function Chip({ children, tone = "neutral" }: { children: React.ReactNode; tone?: Tone }) {
  return (
    <span
      className={`shrink-0 rounded-full border px-1.5 py-[1px] text-[10.5px] font-medium leading-[15px] tabular-nums ${toneChip[tone]}`}
    >
      {children}
    </span>
  );
}

/* -------------------------------- component ------------------------------- */

export const PsychiatristMenu = React.forwardRef<HTMLDivElement, PsychiatristMenuProps>(
  ({ doctor = {}, counts = {}, onAction, className }, ref) => {
    const [openId, setOpenId] = React.useState<string | null>(null);
    const [hoverId, setHoverId] = React.useState<string | null>(null);
    const nav = React.useMemo(() => buildNav(counts), [counts]);

    // Panel widths vary (single column to three), so no fixed alignment rule
    // works: a 935px panel overflows even from a tab left of centre. Measure the
    // panel on mount and nudge it back inside the viewport instead of guessing.
    const clampIntoView = React.useCallback((el: HTMLDivElement | null) => {
      if (!el) return;
      const pad = 12;
      el.style.transform = "";
      const r = el.getBoundingClientRect();
      let dx = 0;
      if (r.right > window.innerWidth - pad) dx = window.innerWidth - pad - r.right;
      if (r.left + dx < pad) dx = pad - r.left;
      if (dx) el.style.transform = `translateX(${dx}px)`;
    }, []);

    React.useEffect(() => {
      const onKey = (e: KeyboardEvent) => {
        if (e.key === "Escape") setOpenId(null);
      };
      window.addEventListener("keydown", onKey);
      return () => window.removeEventListener("keydown", onKey);
    }, []);

    const act = (id: string) => {
      onAction?.(id);
      setOpenId(null);
    };

    return (
      <div ref={ref} className={`w-full border-b border-white/10 bg-[#0A0A0A] ${className || ""}`}>
        <div className="flex flex-wrap items-center gap-x-2 gap-y-1 px-4 py-2">
          {/* identity */}
          <div className="mr-2 flex items-center gap-2.5 py-1">
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md bg-violet-500/15 text-violet-300">
              <BrainCircuit className="h-4 w-4" />
            </span>
            <span className="text-sm font-medium text-white">Clinician</span>
            {doctor.unit && (
              <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
                {doctor.unit}
              </span>
            )}
            {doctor.onCall && (
              <span className="rounded-full border border-violet-900 bg-violet-950/60 px-1.5 py-[1px] text-[10.5px] font-medium text-violet-300">
                on call
              </span>
            )}
          </div>

          {/* nav */}
          <ul className="relative flex flex-wrap items-center">
            {nav.map((item) => {
              const isOpen = openId === item.id;
              const isHot = hoverId === item.id;
              return (
                <li
                  key={item.id}
                  className="relative"
                  onMouseEnter={() => {
                    setHoverId(item.id);
                    if (item.columns) setOpenId(item.id);
                  }}
                  onMouseLeave={() => {
                    setHoverId(null);
                    setOpenId(null);
                  }}
                >
                  <button
                    type="button"
                    aria-expanded={item.columns ? isOpen : undefined}
                    onClick={() => {
                      if (!item.columns) return act(item.id);
                      if (isOpen) setOpenId(null);
                      else setOpenId(item.id);
                    }}
                    className="group relative flex cursor-pointer items-center justify-center gap-1.5 px-3.5 py-1.5 text-sm text-white/60 transition-colors duration-300 hover:text-white"
                  >
                    <span className="relative z-[1]">{item.label}</span>
                    {item.badge && (
                      <span className="relative z-[1]">
                        <Chip tone={item.tone}>{item.badge}</Chip>
                      </span>
                    )}
                    {item.columns && (
                      <ChevronDown
                        className={`relative z-[1] h-4 w-4 transition-transform duration-300 ${
                          isOpen ? "rotate-180" : ""
                        }`}
                      />
                    )}
                    {(isHot || isOpen) && (
                      <motion.div
                        layoutId="psy-hover-bg"
                        className="absolute inset-0 size-full bg-white/10"
                        style={{ borderRadius: 99 }}
                      />
                    )}
                  </button>

                  <AnimatePresence>
                    {isOpen && item.columns && (
                      <div ref={clampIntoView} className="absolute left-0 top-full z-20 w-auto pt-2">
                        <motion.div
                          layoutId="psy-menu"
                          className="w-max max-w-[calc(100vw-24px)] border border-white/10 bg-[#0A0A0A] p-4 shadow-[0_20px_60px_rgba(0,0,0,.6)]"
                          style={{ borderRadius: 16 }}
                        >
                          <div className="flex w-fit shrink-0 flex-wrap gap-x-8 gap-y-6">
                            {item.columns.map((col) => (
                              <motion.div layout key={col.title} className="w-max shrink-0">
                                <h3 className="mb-3.5 text-sm font-medium capitalize text-white/50">
                                  {col.title}
                                </h3>
                                <ul className="space-y-5">
                                  {col.entries.map((entry) => {
                                    const Icon = entry.icon;
                                    return (
                                      <li key={entry.id}>
                                        <button
                                          type="button"
                                          onClick={() => act(entry.id)}
                                          className="group flex w-full items-start space-x-3 text-left outline-none focus-visible:ring-2 focus-visible:ring-violet-400"
                                        >
                                          <span
                                            className={`flex size-9 shrink-0 items-center justify-center rounded-md border text-white transition-colors duration-300 group-hover:bg-white group-hover:text-[#0A0A0A] ${
                                              entry.tone && entry.tone !== "neutral"
                                                ? `border-white/20 ${toneText[entry.tone]}`
                                                : "border-white/30"
                                            }`}
                                          >
                                            <Icon className="h-5 w-5 flex-none" />
                                          </span>
                                          <span className="w-max leading-5">
                                            <span className="flex items-center gap-1.5">
                                              <span className="shrink-0 text-sm font-medium text-white">
                                                {entry.label}
                                              </span>
                                              {entry.badge && <Chip tone={entry.tone}>{entry.badge}</Chip>}
                                              {entry.weighty && (
                                                <TriangleAlert
                                                  className="h-3 w-3 text-amber-400/80"
                                                  aria-label="Irreversible - recorded"
                                                />
                                              )}
                                              {entry.readOnly && (
                                                <Lock
                                                  className="h-3 w-3 text-white/35"
                                                  aria-label="View only"
                                                />
                                              )}
                                            </span>
                                            <span className="block shrink-0 text-xs text-white/50 transition-colors duration-300 group-hover:text-white">
                                              {entry.description}
                                            </span>
                                          </span>
                                        </button>
                                      </li>
                                    );
                                  })}
                                </ul>
                              </motion.div>
                            ))}
                          </div>
                        </motion.div>
                      </div>
                    )}
                  </AnimatePresence>
                </li>
              );
            })}
          </ul>

          {/* who is signed in */}
          <div className="ml-auto flex items-center gap-2.5 py-1 pl-2">
            <div className="text-right leading-tight">
              <div className="text-[13px] text-white">{doctor.name ?? "Psychiatrist"}</div>
              <div className="text-[11px] text-violet-300">Consultant</div>
            </div>
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
              <Stethoscope className="h-4 w-4" />
            </span>
          </div>
        </div>
      </div>
    );
  },
);

PsychiatristMenu.displayName = "PsychiatristMenu";

export default PsychiatristMenu;
