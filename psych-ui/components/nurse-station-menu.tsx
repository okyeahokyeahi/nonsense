"use client";

/**
 * nurse-station-menu.tsx
 * ---------------------------------------------------------------------------
 * Top nav for the NURSE COMPUTERS in a psychiatric-facility management game.
 *
 * Deliberately a horizontal station bar rather than the administrator's
 * slide-out panel: a nurse computer is a fixed workstation you walk up to and
 * scan, so the menu sits permanently at the top with live counts visible
 * without a click. The administrator's menu hides itself because it overlays
 * gameplay; this one IS the screen furniture.
 *
 * SCOPE - what a nurse can and cannot do
 * ---------------------------------------------------------------------------
 * Nurses execute care; they do not run the institution. So compared to the
 * administration menu this DROPS entirely:
 *   - hiring, rosters, staff morale, training assignment  (management)
 *   - budget, payroll, billing, insurance, funding        (finance)
 *   - admission approval, discharge authorisation         (clinical authority)
 *   - compliance inspections, facility policy             (administration)
 *   - institution-wide reports and analytics              (administration)
 * and ADDS the bedside work an administrator never touches: medication rounds,
 * observation checks, progress notes, shift handover.
 *
 * Care plans appear read-only on purpose - a nurse follows the plan and can
 * request a change, but authoring it belongs to the psychiatrist.
 *
 * Usage:
 *   <NurseStationMenu
 *     nurse={{ name: "N. Okafor", ward: "Ward B", shift: "Day" }}
 *     counts={{ medsDue: 4, medsOverdue: 1, checksDue: 2, unreadOrders: 3 }}
 *     onAction={(id) => handle(id)}
 *   />
 *
 * Every entry carries a stable `id`; wire behaviour by switching on it.
 */

import * as React from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Activity,
  AlertTriangle,
  BedDouble,
  ChevronDown,
  ClipboardCheck,
  ClipboardList,
  Eye,
  FileText,
  HeartPulse,
  Lock,
  LogOut,
  NotebookPen,
  Pill,
  Repeat,
  Siren,
  Stethoscope,
  Users,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

type Tone = "neutral" | "good" | "warn" | "crit";

export interface NurseInfo {
  name?: string;
  ward?: string;
  shift?: string;
}

export interface NurseCounts {
  medsDue?: number;
  medsOverdue?: number;
  checksDue?: number;
  unreadOrders?: number;
  patients?: number;
}

interface Entry {
  id: string;
  label: string;
  description: string;
  icon: React.ElementType;
  badge?: string;
  tone?: Tone;
  /** Read-only rows render a lock and are not clickable actions. */
  readOnly?: boolean;
}

interface Column {
  title: string;
  entries: Entry[];
}

interface NavItem {
  id: string;
  label: string;
  /** Count shown on the top-level label itself, for at-a-glance triage. */
  badge?: string;
  tone?: Tone;
  columns?: Column[];
  /** A plain button with no dropdown. */
  action?: boolean;
}

export interface NurseStationMenuProps {
  nurse?: NurseInfo;
  counts?: NurseCounts;
  onAction?: (id: string) => void;
  className?: string;
}

/* ------------------------------- menu content ----------------------------- */

function buildNav(c: NurseCounts): NavItem[] {
  const medsTotal = (c.medsDue ?? 0) + (c.medsOverdue ?? 0);

  return [
    {
      id: "patients",
      label: "My Patients",
      badge: c.patients != null ? String(c.patients) : undefined,
      columns: [
        {
          title: "Assigned to me",
          entries: [
            {
              id: "patients.list",
              label: "Patient list",
              description: "Everyone on your ward this shift",
              icon: Users,
              badge: c.patients != null ? String(c.patients) : undefined,
            },
            {
              id: "patients.bedboard",
              label: "Bed board",
              description: "Who is in which room right now",
              icon: BedDouble,
            },
            {
              id: "patients.newarrivals",
              label: "New arrivals",
              description: "Admitted since your last shift",
              icon: ClipboardList,
              badge: "2",
            },
          ],
        },
        {
          title: "Watch list",
          entries: [
            {
              id: "patients.risk.high",
              label: "High risk",
              description: "Needs eyes on, escalate early",
              icon: AlertTriangle,
              badge: "3",
              tone: "crit",
            },
            {
              id: "patients.risk.observation",
              label: "On observation",
              description: "15-minute and 1:1 checks",
              icon: Eye,
              badge: "5",
              tone: "warn",
            },
            {
              id: "patients.allergies",
              label: "Allergies & alerts",
              description: "Check before any medication",
              icon: Siren,
            },
          ],
        },
        {
          title: "Reference",
          entries: [
            {
              id: "patients.careplan",
              label: "Care plans",
              description: "Set by the psychiatrist - view only",
              icon: Stethoscope,
              readOnly: true,
            },
            {
              id: "patients.history",
              label: "Patient history",
              description: "Past admissions and notes",
              icon: FileText,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "meds",
      label: "Medications",
      badge: medsTotal > 0 ? String(medsTotal) : undefined,
      tone: (c.medsOverdue ?? 0) > 0 ? "crit" : medsTotal > 0 ? "warn" : "good",
      columns: [
        {
          title: "This round",
          entries: [
            {
              id: "meds.due",
              label: "Due now",
              description: "Scheduled doses for this hour",
              icon: Pill,
              badge: c.medsDue != null ? String(c.medsDue) : undefined,
              tone: "warn",
            },
            {
              id: "meds.overdue",
              label: "Overdue",
              description: "Missed the window - action needed",
              icon: AlertTriangle,
              badge: c.medsOverdue != null ? String(c.medsOverdue) : undefined,
              tone: "crit",
            },
            {
              id: "meds.administer",
              label: "Record administration",
              description: "Sign off a dose you have given",
              icon: ClipboardCheck,
            },
          ],
        },
        {
          title: "As needed",
          entries: [
            {
              id: "meds.prn",
              label: "PRN request",
              description: "Give an as-needed dose within protocol",
              icon: Pill,
            },
            {
              id: "meds.refused",
              label: "Log refusal",
              description: "Patient declined - record and notify",
              icon: FileText,
            },
          ],
        },
        {
          title: "Controlled",
          entries: [
            {
              id: "meds.controlled",
              label: "Controlled register",
              description: "Two-nurse count and signature",
              icon: Lock,
            },
            {
              id: "meds.orders",
              label: "New orders",
              description: "Prescriptions since last shift",
              icon: NotebookPen,
              badge: c.unreadOrders != null ? String(c.unreadOrders) : undefined,
              tone: "warn",
            },
          ],
        },
      ],
    },

    {
      id: "obs",
      label: "Observations",
      badge: c.checksDue != null && c.checksDue > 0 ? String(c.checksDue) : undefined,
      tone: (c.checksDue ?? 0) > 0 ? "warn" : "good",
      columns: [
        {
          title: "Checks",
          entries: [
            {
              id: "obs.due",
              label: "Checks due",
              description: "Observation rounds waiting on you",
              icon: Eye,
              badge: c.checksDue != null ? String(c.checksDue) : undefined,
              tone: "warn",
            },
            {
              id: "obs.record",
              label: "Record a check",
              description: "Location, behaviour, time-stamped",
              icon: ClipboardCheck,
            },
            {
              id: "obs.oneToOne",
              label: "1:1 observation",
              description: "Continuous watch assignments",
              icon: Users,
            },
          ],
        },
        {
          title: "Clinical",
          entries: [
            {
              id: "obs.vitals",
              label: "Vital signs",
              description: "BP, pulse, temperature, weight",
              icon: HeartPulse,
            },
            {
              id: "obs.mood",
              label: "Mood & mental state",
              description: "Structured shift assessment",
              icon: Activity,
            },
            {
              id: "obs.sleep",
              label: "Sleep & meals",
              description: "Overnight and intake record",
              icon: ClipboardList,
            },
          ],
        },
      ],
    },

    {
      id: "notes",
      label: "Notes",
      columns: [
        {
          title: "Write",
          entries: [
            {
              id: "notes.progress",
              label: "Progress note",
              description: "What happened on your shift",
              icon: NotebookPen,
            },
            {
              id: "notes.interaction",
              label: "Patient interaction",
              description: "Log a conversation or intervention",
              icon: FileText,
            },
          ],
        },
        {
          title: "Read",
          entries: [
            {
              id: "notes.recent",
              label: "Recent notes",
              description: "Last 24 hours across the ward",
              icon: ClipboardList,
              readOnly: true,
            },
            {
              id: "notes.doctor",
              label: "Psychiatrist notes",
              description: "Reviews and order rationale",
              icon: Stethoscope,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "handover",
      label: "Handover",
      columns: [
        {
          title: "Shift",
          entries: [
            {
              id: "handover.receive",
              label: "Receive handover",
              description: "Take over from the outgoing nurse",
              icon: Repeat,
            },
            {
              id: "handover.give",
              label: "Give handover",
              description: "Summarise and hand off your patients",
              icon: LogOut,
            },
            {
              id: "handover.summary",
              label: "Shift summary",
              description: "Everything logged this shift",
              icon: FileText,
            },
          ],
        },
        {
          title: "Escalate",
          entries: [
            {
              id: "escalate.psychiatrist",
              label: "Page psychiatrist",
              description: "Request an urgent review",
              icon: Siren,
              tone: "crit",
            },
            {
              id: "escalate.incident",
              label: "Report incident",
              description: "Restraint, injury, or elopement",
              icon: AlertTriangle,
              tone: "warn",
            },
            {
              id: "escalate.supplies",
              label: "Request supplies",
              description: "Ask the ward office to restock",
              icon: ClipboardList,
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
  neutral: "border-neutral-700 bg-neutral-900 text-neutral-300",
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

export const NurseStationMenu = React.forwardRef<HTMLDivElement, NurseStationMenuProps>(
  ({ nurse = {}, counts = {}, onAction, className }, ref) => {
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

    // Escape closes any open panel - nurses use keyboards one-handed.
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
      <div
        ref={ref}
        className={`w-full border-b border-white/10 bg-[#0A0A0A] ${className || ""}`}
      >
        <div className="flex flex-wrap items-center gap-x-2 gap-y-1 px-4 py-2">
          {/* station identity */}
          <div className="mr-2 flex items-center gap-2.5 py-1">
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md bg-sky-500/15 text-sky-400">
              <HeartPulse className="h-4 w-4" />
            </span>
            <span className="text-sm font-medium text-white">Nurse Station</span>
            {nurse.ward && (
              <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
                {nurse.ward}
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
                        layoutId="nurse-hover-bg"
                        className="absolute inset-0 size-full bg-white/10"
                        style={{ borderRadius: 99 }}
                      />
                    )}
                  </button>

                  <AnimatePresence>
                    {isOpen && item.columns && (
                      <div ref={clampIntoView} className="absolute left-0 top-full z-20 w-auto pt-2">
                        <motion.div
                          layoutId="nurse-menu"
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
                                          className="group flex w-full items-start space-x-3 text-left outline-none focus-visible:ring-2 focus-visible:ring-sky-400"
                                        >
                                          <span
                                            className={`flex size-9 shrink-0 items-center justify-center rounded-md border text-white transition-colors duration-300 ${
                                              entry.tone && entry.tone !== "neutral"
                                                ? `border-white/20 ${toneText[entry.tone]} group-hover:bg-white group-hover:text-[#0A0A0A]`
                                                : "border-white/30 group-hover:bg-white group-hover:text-[#0A0A0A]"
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

          {/* who is logged in */}
          <div className="ml-auto flex items-center gap-2.5 py-1 pl-2">
            <div className="text-right leading-tight">
              <div className="text-[13px] text-white">{nurse.name ?? "Nurse"}</div>
              <div className="text-[11px] text-sky-400">{nurse.shift ?? "Day"} shift</div>
            </div>
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
              <Users className="h-4 w-4" />
            </span>
          </div>
        </div>
      </div>
    );
  },
);

NurseStationMenu.displayName = "NurseStationMenu";

export default NurseStationMenu;
