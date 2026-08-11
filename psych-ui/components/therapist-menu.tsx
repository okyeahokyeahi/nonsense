"use client";

/**
 * therapist-menu.tsx
 * ---------------------------------------------------------------------------
 * Terminal menu for the THERAPIST in a psychiatric-facility management game.
 * Same station-bar geometry as the nurse and psychiatrist computers, because
 * all three are workstations you walk up to and scan. Fourth accent: fuchsia.
 *
 * WHY THIS ROLE DOES NOT FIT THE LAYER CAKE
 * ---------------------------------------------------------------------------
 * The other three roles stack by AUTHORITY - the nurse executes, the
 * psychiatrist decides clinically, administration runs the institution. Each
 * one sees the layers above it as read-only.
 *
 * The therapist has almost no ward authority at all:
 *     prescribing        psychiatrist owns  ->  therapist must REQUEST
 *     observation level  nursing owns       ->  therapist must REQUEST
 *     legal status       psychiatrist owns  ->  therapist cannot touch
 *     restraint          psychiatrist owns  ->  therapist not present
 *     discharge          psychiatrist owns  ->  therapist not present
 *
 * Dropping a menu with five locks and no powers would be a boring terminal.
 * So this role turns on a different axis entirely.
 *
 * THE AXIS IS DISCLOSURE, NOT AUTHORITY
 * ---------------------------------------------------------------------------
 * The session room is the one place in the building where a patient says
 * things they say nowhere else. The therapist is the only role holding
 * material the rest of the ward cannot see. Every other terminal asks
 * "what am I allowed to do?" - this one asks "what leaves this room?"
 *
 * So entries carry a CONFIDENTIALITY BAND instead of a lock:
 *     session   stays between you and the patient
 *     team      visible to the MDT
 *     ward      everyone on shift can read it
 *
 * A lock means another role owns the thing. A band means this is how far the
 * thing travels. They are different claims and they render differently.
 *
 * The number that matters here is UNDISCLOSED RISK - things said in session
 * that the ward does not know yet. It is the therapist's equivalent of the
 * nurse's "meds overdue": the count that should make you act before anything
 * else, and the only count in the game that gets worse by being ignored
 * quietly rather than loudly.
 *
 * Usage:
 *   <TherapistMenu
 *     therapist={{ name: "J. Aldridge", modality: "CBT / DBT", caseloadFull: false }}
 *     counts={{ undisclosedRisk: 2, sessionsToday: 5, clients: 11, ... }}
 *     onAction={(id) => handle(id)}
 *   />
 */

import * as React from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Activity,
  AlertTriangle,
  BookOpen,
  Brain,
  CalendarClock,
  CalendarX,
  ChevronDown,
  ClipboardList,
  Eye,
  FileText,
  Hourglass,
  Inbox,
  Lock,
  MessageSquare,
  MessagesSquare,
  NotebookPen,
  Palette,
  Pill,
  ShieldAlert,
  Sparkles,
  Target,
  TrendingUp,
  TriangleAlert,
  Users,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

type Tone = "neutral" | "good" | "warn" | "crit";

/** How far this piece of information is allowed to travel. */
type Conf = "session" | "team" | "ward";

export interface TherapistInfo {
  name?: string;
  /** Which modalities this therapist is trained in - shown as the unit badge. */
  modality?: string;
  /** At capacity: the bar says so, because it gates accepting referrals. */
  caseloadFull?: boolean;
}

export interface TherapistCounts {
  clients?: number;
  sessionsToday?: number;
  /** Said in session, not yet passed to the ward. The one that matters. */
  undisclosedRisk?: number;
  newReferrals?: number;
  waiting?: number;
  /** Did not attend - a real therapy metric, and an early relapse signal. */
  missed?: number;
  goalsDue?: number;
}

interface Entry {
  id: string;
  label: string;
  description: string;
  icon: React.ElementType;
  badge?: string;
  tone?: Tone;
  /** Rendered with a lock: another role owns this, you only read it. */
  readOnly?: boolean;
  /** Irreversible / has consequences outside the room - warning triangle. */
  weighty?: boolean;
  /** Rendered as a band: how far this travels once you touch it. */
  conf?: Conf;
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

export interface TherapistMenuProps {
  therapist?: TherapistInfo;
  counts?: TherapistCounts;
  onAction?: (id: string) => void;
  className?: string;
}

/* ------------------------------- menu content ----------------------------- */

function buildNav(c: TherapistCounts): NavItem[] {
  const n = (v?: number) => (v != null ? String(v) : undefined);

  return [
    {
      id: "caseload",
      label: "Caseload",
      badge: n(c.clients),
      columns: [
        {
          title: "My clients",
          entries: [
            {
              id: "caseload.list",
              label: "Active clients",
              description: "Everyone you are currently seeing",
              icon: Users,
              badge: n(c.clients),
            },
            {
              id: "caseload.today",
              label: "Today's sessions",
              description: "Your appointments this shift",
              icon: CalendarClock,
              badge: n(c.sessionsToday),
            },
            {
              id: "caseload.missed",
              label: "Missed sessions",
              description: "Did not attend - often the first sign",
              icon: CalendarX,
              badge: n(c.missed),
              tone: "warn",
            },
          ],
        },
        {
          title: "Intake",
          entries: [
            {
              id: "caseload.referrals",
              label: "New referrals",
              description: "Sent to you, awaiting first contact",
              icon: Inbox,
              badge: n(c.newReferrals),
              tone: "warn",
            },
            {
              id: "caseload.waiting",
              label: "Waiting list",
              description: "Accepted, not yet allocated a slot",
              icon: Hourglass,
              badge: n(c.waiting),
            },
            {
              id: "caseload.close",
              label: "Close a case",
              description: "End therapy and write the summary",
              icon: FileText,
              conf: "team",
            },
          ],
        },
        {
          title: "From the ward",
          entries: [
            {
              id: "caseload.obs",
              label: "Observation level",
              description: "Set by nursing - affects where you can meet",
              icon: Eye,
              readOnly: true,
            },
            {
              id: "caseload.meds",
              label: "Current medication",
              description: "Prescribed by psychiatry - affects engagement",
              icon: Pill,
              readOnly: true,
            },
            {
              id: "caseload.incidents",
              label: "Ward incidents",
              description: "What happened between your sessions",
              icon: AlertTriangle,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "session",
      label: "Session",
      badge: n(c.sessionsToday),
      columns: [
        {
          title: "Run one",
          entries: [
            {
              id: "session.individual",
              label: "Individual session",
              description: "One to one, in a therapy room",
              icon: MessageSquare,
              conf: "session",
            },
            {
              id: "session.group",
              label: "Group session",
              description: "Several clients, one facilitator",
              icon: MessagesSquare,
              conf: "team",
            },
            {
              id: "session.family",
              label: "Family session",
              description: "Relatives present - needs consent first",
              icon: Users,
              conf: "team",
              weighty: true,
            },
            {
              id: "session.unscheduled",
              label: "Unscheduled contact",
              description: "They asked for you, or you were called",
              icon: Sparkles,
              conf: "session",
            },
          ],
        },
        {
          title: "Record it",
          entries: [
            {
              id: "session.note",
              label: "Session note",
              description: "What was worked on, in your own words",
              icon: NotebookPen,
              conf: "session",
            },
            {
              id: "session.summary",
              label: "Shareable summary",
              description: "The version the ward is allowed to read",
              icon: FileText,
              conf: "ward",
            },
            {
              id: "session.dna",
              label: "Log non-attendance",
              description: "Record the miss and whether you chased it",
              icon: CalendarX,
              conf: "team",
            },
          ],
        },
      ],
    },

    {
      id: "programme",
      label: "Programme",
      columns: [
        {
          title: "Structured therapy",
          entries: [
            {
              id: "programme.cbt",
              label: "CBT module",
              description: "Thought records, behavioural experiments",
              icon: Brain,
            },
            {
              id: "programme.dbt",
              label: "DBT skills",
              description: "Distress tolerance, emotion regulation",
              icon: Target,
            },
            {
              id: "programme.psychoed",
              label: "Psychoeducation",
              description: "Teach the illness and its management",
              icon: BookOpen,
            },
          ],
        },
        {
          title: "Ward activity",
          entries: [
            {
              id: "programme.groups",
              label: "Group timetable",
              description: "What runs, when, and who facilitates",
              icon: CalendarClock,
            },
            {
              id: "programme.creative",
              label: "Creative therapy",
              description: "Art, music, movement sessions",
              icon: Palette,
            },
            {
              id: "programme.attendance",
              label: "Engagement rates",
              description: "Who turns up, and to what",
              icon: TrendingUp,
            },
          ],
        },
      ],
    },

    {
      id: "goals",
      label: "Goals",
      badge: n(c.goalsDue),
      tone: (c.goalsDue ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Direction",
          entries: [
            {
              id: "goals.set",
              label: "Set therapeutic goals",
              description: "Agreed with the client, not imposed",
              icon: Target,
              conf: "team",
            },
            {
              id: "goals.review",
              label: "Progress review",
              description: "Are the goals still the right goals",
              icon: Activity,
              badge: n(c.goalsDue),
              tone: (c.goalsDue ?? 0) > 0 ? "warn" : undefined,
              conf: "team",
            },
          ],
        },
        {
          title: "Measure it",
          entries: [
            {
              id: "goals.outcomes",
              label: "Outcome measures",
              description: "PHQ-9, GAD-7, CORE-10 scores over time",
              icon: TrendingUp,
              conf: "team",
            },
            {
              id: "goals.formulation",
              label: "Psychological formulation",
              description: "How you understand what is happening",
              icon: ClipboardList,
              conf: "team",
            },
            {
              id: "goals.plan",
              label: "Care plan",
              description: "Authored by psychiatry - you contribute",
              icon: FileText,
              readOnly: true,
            },
          ],
        },
      ],
    },

    /* The distinctive section. Nothing else in the game has this shape. */
    {
      id: "disclose",
      label: "Disclose",
      badge: n(c.undisclosedRisk),
      tone: (c.undisclosedRisk ?? 0) > 0 ? "crit" : undefined,
      columns: [
        {
          title: "Held in session",
          entries: [
            {
              id: "disclose.pending",
              label: "Undisclosed risk",
              description: "Said to you, the ward does not know yet",
              icon: ShieldAlert,
              badge: n(c.undisclosedRisk),
              tone: "crit",
              conf: "session",
            },
            {
              id: "disclose.keep",
              label: "Keep in session",
              description: "Judge it clinically safe to hold - logged",
              icon: Lock,
              conf: "session",
              weighty: true,
            },
          ],
        },
        {
          title: "Let it travel",
          entries: [
            {
              id: "disclose.team",
              label: "Raise with the team",
              description: "Bring it to the MDT, not the whole ward",
              icon: Users,
              conf: "team",
            },
            {
              id: "disclose.ward",
              label: "Tell the ward now",
              description: "Nursing acts on it this shift",
              icon: AlertTriangle,
              conf: "ward",
              tone: "warn",
              weighty: true,
            },
            {
              id: "disclose.duty",
              label: "Duty to warn",
              description: "A named person is at risk - breaks confidence",
              icon: TriangleAlert,
              conf: "ward",
              tone: "crit",
              weighty: true,
            },
            {
              id: "disclose.safeguard",
              label: "Safeguarding referral",
              description: "Goes outside the building, permanently",
              icon: ShieldAlert,
              conf: "ward",
              tone: "crit",
              weighty: true,
            },
          ],
        },
      ],
    },

    {
      id: "requests",
      label: "Requests",
      columns: [
        {
          title: "Ask another role",
          entries: [
            {
              id: "requests.medreview",
              label: "Request medication review",
              description: "You cannot prescribe - psychiatry decides",
              icon: Pill,
            },
            {
              id: "requests.obs",
              label: "Request observation change",
              description: "Nursing decides - say what you saw",
              icon: Eye,
            },
            {
              id: "requests.psychiatry",
              label: "Refer to psychiatry",
              description: "This needs a clinical decision, not therapy",
              icon: Brain,
            },
          ],
        },
        {
          title: "Practicalities",
          entries: [
            {
              id: "requests.room",
              label: "Book a therapy room",
              description: "Quiet, private, and actually available",
              icon: CalendarClock,
            },
            {
              id: "requests.supervision",
              label: "Clinical supervision",
              description: "Take a hard case to your supervisor",
              icon: MessagesSquare,
              conf: "team",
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

/**
 * The confidentiality band. Deliberately NOT a pill and NOT the same shape as
 * a count chip - it is a claim about reach, not a number, so it gets a squared
 * mono band that reads as a stamp.
 */
const confBand: Record<Conf, { label: string; cls: string }> = {
  session: { label: "session", cls: "border-fuchsia-800/70 bg-fuchsia-950/50 text-fuchsia-300" },
  team: { label: "team", cls: "border-white/15 bg-white/[0.04] text-white/55" },
  ward: { label: "ward", cls: "border-amber-900/70 bg-amber-950/40 text-amber-400/90" },
};

function ConfBand({ conf }: { conf: Conf }) {
  const b = confBand[conf];
  return (
    <span
      className={`shrink-0 rounded-[3px] border px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.06em] ${b.cls}`}
      aria-label={`Visible to: ${b.label}`}
    >
      {b.label}
    </span>
  );
}

/* -------------------------------- component ------------------------------- */

export const TherapistMenu = React.forwardRef<HTMLDivElement, TherapistMenuProps>(
  ({ therapist = {}, counts = {}, onAction, className }, ref) => {
    const [openId, setOpenId] = React.useState<string | null>(null);
    const [hoverId, setHoverId] = React.useState<string | null>(null);
    const nav = React.useMemo(() => buildNav(counts), [counts]);

    // Panel widths vary (two columns to three), so no fixed alignment rule
    // works: a wide panel overflows even from a tab left of centre. Measure the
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
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md bg-fuchsia-500/15 text-fuchsia-300">
              <MessageSquare className="h-4 w-4" />
            </span>
            <span className="text-sm font-medium text-white">Therapy</span>
            {therapist.modality && (
              <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
                {therapist.modality}
              </span>
            )}
            {therapist.caseloadFull && (
              <span className="rounded-full border border-amber-900 bg-amber-950/60 px-1.5 py-[1px] text-[10.5px] font-medium text-amber-400">
                at capacity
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
                        layoutId="thr-hover-bg"
                        className="absolute inset-0 size-full bg-white/10"
                        style={{ borderRadius: 99 }}
                      />
                    )}
                  </button>

                  <AnimatePresence>
                    {isOpen && item.columns && (
                      <div ref={clampIntoView} className="absolute left-0 top-full z-20 w-auto pt-2">
                        <motion.div
                          layoutId="thr-menu"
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
                                          className="group flex w-full items-start space-x-3 text-left outline-none focus-visible:ring-2 focus-visible:ring-fuchsia-400"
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
                                              {entry.conf && <ConfBand conf={entry.conf} />}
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
              <div className="text-[13px] text-white">{therapist.name ?? "Therapist"}</div>
              <div className="text-[11px] text-fuchsia-300">Psychological therapies</div>
            </div>
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
              <Brain className="h-4 w-4" />
            </span>
          </div>
        </div>
      </div>
    );
  },
);

TherapistMenu.displayName = "TherapistMenu";

export default TherapistMenu;
