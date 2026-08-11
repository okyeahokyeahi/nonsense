"use client";

/**
 * security-menu.tsx
 * ---------------------------------------------------------------------------
 * Terminal menu for SECURITY in a psychiatric-facility management game.
 * Same station-bar geometry as the clinical terminals. Accent: slate.
 *
 * WHY SLATE, AND WHY IT IS THE ONLY GREY ROLE
 * ---------------------------------------------------------------------------
 * Every other terminal has a clinical hue. Security is the only role in the
 * building with no clinical function at all, so it is the only achromatic one.
 * The absence of colour is the statement: this role does not treat anybody.
 *
 * THE AXIS IS FORCE AND ITS RECORD
 * ---------------------------------------------------------------------------
 * Security is the only role whose actions are physical. That produces two
 * consequences no other terminal has to live with:
 *
 * 1. YOU ACT ON INSTRUCTION, NOT JUDGEMENT. Security does not decide to
 *    restrain anybody - security is CALLED to. So response entries carry an
 *    `calledBy` attribution naming the role that authorised it, and the one
 *    entry with no authorisation is flagged as the exception it is.
 *
 * 2. EVERYTHING IS ORDERED. Force has rungs, and you may not skip them:
 *        1 presence -> 2 verbal -> 3 guiding hold -> 4 restraint
 *    The menu renders the rung number, in order, so the ladder is visible
 *    rather than implied. A player who reaches for rung 4 can see what they
 *    skipped.
 *
 * THE INVERSION: LEAST ACCESS, MOST POWER
 * ---------------------------------------------------------------------------
 * Security can put hands on a patient, and is the role permitted to read the
 * least about them. Diagnosis, medication, care plans and session notes are
 * all locked. Security sees BEHAVIOUR and never sees WHY. That gap is the
 * whole moral texture of the role, and it is deliberate:
 *
 *     diagnosis       psychiatrist owns  ->  security: locked
 *     medication      psychiatrist owns  ->  security: locked
 *     session notes   therapist owns     ->  security: not present
 *     care plan       psychiatrist owns  ->  security: locked
 *     risk flags      nursing owns       ->  security: READS (needs them)
 *
 * The one clinical thing security is given is the risk flag, because you
 * cannot safely respond to someone without it.
 *
 * The number that matters here is ACTIVE INCIDENT. It is the only counter in
 * the game that means drop everything and run - the nurse's overdue meds and
 * the psychiatrist's pending reviews can both wait a minute. This cannot.
 *
 * Usage:
 *   <SecurityMenu
 *     officer={{ name: "R. Mbeki", post: "Ward B / Main", onResponseTeam: true }}
 *     counts={{ activeIncident: 1, reportsOwing: 3, ... }}
 *     onAction={(id) => handle(id)}
 *   />
 */

import * as React from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  BellRing,
  Car,
  ChevronDown,
  ClipboardList,
  DoorClosed,
  Eye,
  FileText,
  Footprints,
  Hand,
  KeyRound,
  Landmark,
  Lock,
  Megaphone,
  PackageX,
  Radio,
  ScanLine,
  Search,
  Shield,
  ShieldAlert,
  Siren,
  TriangleAlert,
  UserCheck,
  Users,
  Video,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

type Tone = "neutral" | "good" | "warn" | "crit";

/** Which role has to authorise this before security may do it. */
type CalledBy = "nurse" | "psychiatrist" | "none";

export interface OfficerInfo {
  name?: string;
  post?: string;
  /** On the response team this shift - gates who gets paged to an incident. */
  onResponseTeam?: boolean;
}

export interface SecurityCounts {
  /** Happening right now. The only counter that means run. */
  activeIncident?: number;
  /** Force used, post-incident report not filed. Governance, not clinical. */
  reportsOwing?: number;
  onWard?: number;
  escortsBooked?: number;
  doorsUnlocked?: number;
  missingPatients?: number;
  visitorsWaiting?: number;
}

interface Entry {
  id: string;
  label: string;
  description: string;
  icon: React.ElementType;
  badge?: string;
  tone?: Tone;
  /** Rendered with a lock: another role owns it, you cannot even read it. */
  readOnly?: boolean;
  /** Irreversible, or generates paperwork you are legally required to file. */
  weighty?: boolean;
  /** Position on the proportionality ladder. Rendered, in order. */
  rung?: 1 | 2 | 3 | 4;
  /** Who must authorise this. `none` is flagged, not hidden. */
  calledBy?: CalledBy;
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

export interface SecurityMenuProps {
  officer?: OfficerInfo;
  counts?: SecurityCounts;
  onAction?: (id: string) => void;
  className?: string;
}

/* ------------------------------- menu content ----------------------------- */

function buildNav(c: SecurityCounts): NavItem[] {
  const n = (v?: number) => (v != null ? String(v) : undefined);

  return [
    {
      id: "respond",
      label: "Respond",
      badge: n(c.activeIncident),
      tone: (c.activeIncident ?? 0) > 0 ? "crit" : undefined,
      columns: [
        {
          title: "Proportionate response",
          entries: [
            {
              id: "respond.presence",
              label: "Stand present",
              description: "Be visible. Often this is the whole intervention",
              icon: Shield,
              rung: 1,
              calledBy: "none",
            },
            {
              id: "respond.verbal",
              label: "Verbal de-escalation",
              description: "Talk it down before anyone touches anyone",
              icon: Megaphone,
              rung: 2,
              calledBy: "none",
            },
            {
              id: "respond.hold",
              label: "Guiding hold",
              description: "Minimum contact, walking them somewhere calmer",
              icon: Hand,
              rung: 3,
              calledBy: "nurse",
              weighty: true,
            },
            {
              id: "respond.restraint",
              label: "Assist restraint",
              description: "You assist. You never authorise it",
              icon: ShieldAlert,
              rung: 4,
              calledBy: "psychiatrist",
              tone: "crit",
              weighty: true,
            },
          ],
        },
        {
          title: "Right now",
          entries: [
            {
              id: "respond.active",
              label: "Active incident",
              description: "In progress - go",
              icon: Siren,
              badge: n(c.activeIncident),
              tone: "crit",
            },
            {
              id: "respond.alarm",
              label: "Personal alarm",
              description: "Someone pulled theirs. Location and who",
              icon: BellRing,
              tone: "warn",
            },
            {
              id: "respond.absconded",
              label: "Absconding",
              description: "Off the ward without leave - initiate search",
              icon: Footprints,
              badge: n(c.missingPatients),
              tone: (c.missingPatients ?? 0) > 0 ? "crit" : undefined,
              weighty: true,
            },
            {
              id: "respond.radio",
              label: "Radio the team",
              description: "Call the rest of the response team in",
              icon: Radio,
            },
          ],
        },
        {
          title: "Before you go in",
          entries: [
            {
              id: "respond.riskflag",
              label: "Risk flags",
              description: "Set by nursing - the one clinical thing you get",
              icon: TriangleAlert,
              readOnly: true,
              tone: "warn",
            },
            {
              id: "respond.history",
              label: "Behaviour history",
              description: "What happened last time, not why",
              icon: ClipboardList,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "ward",
      label: "Ward",
      badge: n(c.doorsUnlocked),
      tone: (c.doorsUnlocked ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Access control",
          entries: [
            {
              id: "ward.doors",
              label: "Door status",
              description: "Every locked and unlocked point in the building",
              icon: DoorClosed,
              badge: n(c.doorsUnlocked),
              tone: (c.doorsUnlocked ?? 0) > 0 ? "warn" : undefined,
            },
            {
              id: "ward.keys",
              label: "Key and fob audit",
              description: "Who holds what, and who has not signed one back",
              icon: KeyRound,
            },
            {
              id: "ward.lockdown",
              label: "Secure the ward",
              description: "Nobody in or out until stood down",
              icon: Lock,
              tone: "crit",
              weighty: true,
              calledBy: "nurse",
            },
          ],
        },
        {
          title: "Environment",
          entries: [
            {
              id: "ward.ligature",
              label: "Ligature point check",
              description: "Walk the ward and log every fixing point",
              icon: Search,
            },
            {
              id: "ward.cctv",
              label: "Camera review",
              description: "Communal areas only. Never bedrooms",
              icon: Video,
              weighty: true,
            },
            {
              id: "ward.headcount",
              label: "Headcount",
              description: "Everyone accounted for, by name",
              icon: Users,
              badge: n(c.onWard),
            },
          ],
        },
      ],
    },

    {
      id: "search",
      label: "Search",
      columns: [
        {
          title: "Person",
          entries: [
            {
              id: "search.person",
              label: "Search a patient",
              description: "Needs a stated reason and a witness",
              icon: ScanLine,
              calledBy: "nurse",
              weighty: true,
            },
            {
              id: "search.room",
              label: "Search a bedroom",
              description: "Their room. Their belongings. Logged in full",
              icon: Search,
              calledBy: "nurse",
              weighty: true,
            },
            {
              id: "search.visitor",
              label: "Screen a visitor",
              description: "Bags and pockets before they reach the ward",
              icon: UserCheck,
              badge: n(c.visitorsWaiting),
            },
          ],
        },
        {
          title: "Contraband",
          entries: [
            {
              id: "search.seize",
              label: "Seize an item",
              description: "Bag it, tag it, log who took it and when",
              icon: PackageX,
              weighty: true,
            },
            {
              id: "search.register",
              label: "Contraband register",
              description: "Everything held, and what happens to it",
              icon: ClipboardList,
            },
            {
              id: "search.return",
              label: "Return property",
              description: "Give it back on discharge, or explain why not",
              icon: KeyRound,
            },
          ],
        },
      ],
    },

    {
      id: "escort",
      label: "Escort",
      badge: n(c.escortsBooked),
      columns: [
        {
          title: "Movement",
          entries: [
            {
              id: "escort.internal",
              label: "Within the building",
              description: "To a clinic room, to therapy, to a meeting",
              icon: Footprints,
            },
            {
              id: "escort.leave",
              label: "Escorted leave",
              description: "Off site, with you. Psychiatry grants the leave",
              icon: Car,
              calledBy: "psychiatrist",
              badge: n(c.escortsBooked),
            },
            {
              id: "escort.hospital",
              label: "General hospital",
              description: "Physical health appointment, off site",
              icon: Car,
              calledBy: "psychiatrist",
            },
            {
              id: "escort.court",
              label: "Court or tribunal",
              description: "Legal hearing. Timing is not negotiable",
              icon: Landmark,
              weighty: true,
            },
          ],
        },
        {
          title: "Leave status",
          entries: [
            {
              id: "escort.granted",
              label: "Who has leave",
              description: "Granted by psychiatry - you enforce it",
              icon: FileText,
              readOnly: true,
            },
            {
              id: "escort.overdue",
              label: "Overdue return",
              description: "Late back from leave. Clock is running",
              icon: Footprints,
              tone: "warn",
            },
          ],
        },
      ],
    },

    {
      id: "record",
      label: "Record",
      badge: n(c.reportsOwing),
      tone: (c.reportsOwing ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "After force",
          entries: [
            {
              id: "record.postincident",
              label: "Post-incident report",
              description: "Required after any hands-on. Same shift",
              icon: FileText,
              badge: n(c.reportsOwing),
              tone: (c.reportsOwing ?? 0) > 0 ? "warn" : undefined,
              weighty: true,
            },
            {
              id: "record.bodymap",
              label: "Body map",
              description: "Mark every injury, theirs and yours",
              icon: ShieldAlert,
              weighty: true,
            },
            {
              id: "record.debrief",
              label: "Debrief",
              description: "The patient gets one too, not just the team",
              icon: Users,
            },
          ],
        },
        {
          title: "Routine",
          entries: [
            {
              id: "record.log",
              label: "Shift log",
              description: "Everything that happened, in order",
              icon: ClipboardList,
            },
            {
              id: "record.handover",
              label: "Security handover",
              description: "What the next shift walks into",
              icon: Radio,
            },
            {
              id: "record.clinical",
              label: "Clinical record",
              description: "Diagnosis, medication, care plan - not yours",
              icon: Eye,
              readOnly: true,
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
 * The rung. A squared mono numeral, not a pill, because it is a POSITION on an
 * ordered ladder rather than a count. Rung 4 is the only one that reddens.
 */
function Rung({ n }: { n: 1 | 2 | 3 | 4 }) {
  return (
    <span
      className={`grid h-[15px] w-[15px] shrink-0 place-items-center rounded-[3px] border font-mono text-[9.5px] leading-none tabular-nums ${
        n === 4
          ? "border-red-900 bg-red-950/60 text-red-400"
          : n === 3
            ? "border-amber-900/70 bg-amber-950/40 text-amber-400/90"
            : "border-white/15 bg-white/[0.04] text-white/50"
      }`}
      aria-label={`Force ladder, rung ${n} of 4`}
    >
      {n}
    </span>
  );
}

/**
 * Who authorised it. `none` is not omitted - it is stated, because "security
 * decided this on their own" is a meaningful and reviewable fact.
 */
const calledLabel: Record<CalledBy, { text: string; cls: string }> = {
  nurse: { text: "nurse calls", cls: "border-sky-900/70 bg-sky-950/40 text-sky-300/90" },
  psychiatrist: {
    text: "psych authorises",
    cls: "border-violet-900/70 bg-violet-950/40 text-violet-300/90",
  },
  none: { text: "your call", cls: "border-white/12 bg-white/[0.03] text-white/40" },
};

function CalledBadge({ by }: { by: CalledBy }) {
  const b = calledLabel[by];
  return (
    <span
      className={`shrink-0 rounded-[3px] border px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.05em] ${b.cls}`}
      aria-label={`Authorisation: ${b.text}`}
    >
      {b.text}
    </span>
  );
}

/* -------------------------------- component ------------------------------- */

export const SecurityMenu = React.forwardRef<HTMLDivElement, SecurityMenuProps>(
  ({ officer = {}, counts = {}, onAction, className }, ref) => {
    const [openId, setOpenId] = React.useState<string | null>(null);
    const [hoverId, setHoverId] = React.useState<string | null>(null);
    const nav = React.useMemo(() => buildNav(counts), [counts]);

    // Panel widths vary, so no fixed alignment rule works. Measure on mount and
    // nudge back inside the viewport instead of guessing.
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
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md bg-slate-400/15 text-slate-300">
              <Shield className="h-4 w-4" />
            </span>
            <span className="text-sm font-medium text-white">Security</span>
            {officer.post && (
              <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
                {officer.post}
              </span>
            )}
            {officer.onResponseTeam && (
              <span className="rounded-full border border-slate-600 bg-slate-800/60 px-1.5 py-[1px] text-[10.5px] font-medium text-slate-300">
                response team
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
                        layoutId="sec-hover-bg"
                        className="absolute inset-0 size-full bg-white/10"
                        style={{ borderRadius: 99 }}
                      />
                    )}
                  </button>

                  <AnimatePresence>
                    {isOpen && item.columns && (
                      <div ref={clampIntoView} className="absolute left-0 top-full z-20 w-auto pt-2">
                        <motion.div
                          layoutId="sec-menu"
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
                                          className="group flex w-full items-start space-x-3 text-left outline-none focus-visible:ring-2 focus-visible:ring-slate-300"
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
                                              {entry.rung && <Rung n={entry.rung} />}
                                              <span className="shrink-0 text-sm font-medium text-white">
                                                {entry.label}
                                              </span>
                                              {entry.badge && <Chip tone={entry.tone}>{entry.badge}</Chip>}
                                              {entry.calledBy && <CalledBadge by={entry.calledBy} />}
                                              {entry.weighty && (
                                                <TriangleAlert
                                                  className="h-3 w-3 text-amber-400/80"
                                                  aria-label="Generates a mandatory record"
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
              <div className="text-[13px] text-white">{officer.name ?? "Security"}</div>
              <div className="text-[11px] text-slate-300">No clinical access</div>
            </div>
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
              <Shield className="h-4 w-4" />
            </span>
          </div>
        </div>
      </div>
    );
  },
);

SecurityMenu.displayName = "SecurityMenu";

export default SecurityMenu;
