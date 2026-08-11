"use client";

/**
 * case-manager-menu.tsx
 * ---------------------------------------------------------------------------
 * Terminal menu for the CASE MANAGER in a psychiatric-facility management
 * game. Same station-bar geometry as the clinical terminals. Accent: pink.
 *
 * THE AXIS IS THE EXIT
 * ---------------------------------------------------------------------------
 * Every other terminal in the building optimises what happens INSIDE it. The
 * nurse gets through the shift, the psychiatrist gets the diagnosis right, the
 * pharmacist keeps the drugs safe, security keeps the doors shut.
 *
 * The case manager's entire job is getting people OUT. And the thing that
 * makes the role interesting is that the blocker is almost never clinical.
 * People sit in psychiatric beds, well enough to leave, for months, because:
 *
 *     housing     there is nowhere for them to live
 *     funding     nobody will pay for the placement
 *     placement   the right kind of placement does not exist near here
 *     family      the people they lived with will not take them back
 *     court       a legal process has not finished
 *
 * None of those are fixable from inside the facility. So this is the only
 * terminal whose work is mostly CHASING other organisations, and entries carry
 * a `blocker` tag naming what is actually in the way. A player looking at this
 * menu should feel the difference between a problem they can solve and a
 * problem they can only phone somebody about.
 *
 * THE COUNTER MEASURES A FAILURE OUTSIDE THE BUILDING
 * ---------------------------------------------------------------------------
 * DELAYED DISCHARGE - people who are clinically ready to leave and cannot.
 * Reported in bed-days, because that is how it is really measured, and because
 * bed-days convert to money, which lands on administration's budget. It is the
 * one counter in the game that is nobody in the building's fault and still
 * everybody in the building's problem.
 *
 * WHAT THIS ROLE CANNOT DO
 * ---------------------------------------------------------------------------
 *     fit for discharge   psychiatrist declares  ->  case manager: locked
 *     care plan           psychiatrist owns      ->  case manager: locked
 *     medication          psychiatrist owns      ->  not present
 *     the discharge date  case manager PROPOSES, psychiatry signs
 *
 * So the shape is: you cannot say someone is well, and you cannot make the
 * outside world ready. You work in the gap between those two facts.
 *
 * Usage:
 *   <CaseManagerMenu
 *     worker={{ name: "P. Okonjo", team: "Community links", caseloadFull: false }}
 *     counts={{ delayedDischarges: 4, bedDaysLost: 112, ... }}
 *     onAction={(id) => handle(id)}
 *   />
 */

import * as React from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  Banknote,
  Briefcase,
  Building2,
  Bus,
  Calendar,
  ChevronDown,
  ClipboardList,
  Clock,
  Coins,
  DoorOpen,
  FileText,
  Gavel,
  HeartHandshake,
  Home,
  Hourglass,
  Inbox,
  Landmark,
  Lock,
  MapPin,
  Phone,
  Scale,
  Send,
  TrendingUp,
  TriangleAlert,
  UserPlus,
  Users,
  Wallet,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

type Tone = "neutral" | "good" | "warn" | "crit";

/** What is actually stopping this person from leaving. */
type Blocker = "housing" | "funding" | "placement" | "family" | "court" | "clinical";

export interface CaseWorkerInfo {
  name?: string;
  team?: string;
  caseloadFull?: boolean;
}

export interface CaseManagerCounts {
  clients?: number;
  /** Clinically ready to leave, still here. The counter that matters. */
  delayedDischarges?: number;
  /** Cumulative bed-days lost to those delays. Converts to money. */
  bedDaysLost?: number;
  awaitingFunding?: number;
  awaitingHousing?: number;
  tribunals?: number;
  newReferrals?: number;
}

interface Entry {
  id: string;
  label: string;
  description: string;
  icon: React.ElementType;
  badge?: string;
  tone?: Tone;
  /** Rendered with a lock: another role owns it, you only read it. */
  readOnly?: boolean;
  /** Irreversible, or commits the facility to money or a legal position. */
  weighty?: boolean;
  /** What is in the way. Tagged because you cannot fix it from in here. */
  blocker?: Blocker;
  /** Chasing an external organisation - not a thing you can just do. */
  external?: boolean;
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

export interface CaseManagerMenuProps {
  worker?: CaseWorkerInfo;
  counts?: CaseManagerCounts;
  onAction?: (id: string) => void;
  className?: string;
}

/* ------------------------------- menu content ----------------------------- */

function buildNav(c: CaseManagerCounts): NavItem[] {
  const n = (v?: number) => (v != null ? String(v) : undefined);

  return [
    {
      id: "caseload",
      label: "Caseload",
      badge: n(c.clients),
      columns: [
        {
          title: "My people",
          entries: [
            {
              id: "caseload.list",
              label: "Active cases",
              description: "Everyone you are coordinating",
              icon: Users,
              badge: n(c.clients),
            },
            {
              id: "caseload.new",
              label: "New referrals",
              description: "Admitted, not yet allocated to anyone",
              icon: Inbox,
              badge: n(c.newReferrals),
              tone: "warn",
            },
            {
              id: "caseload.longstay",
              label: "Long stay",
              description: "Here over six months. Ask why, monthly",
              icon: Hourglass,
              tone: "warn",
            },
          ],
        },
        {
          title: "Clinical picture",
          entries: [
            {
              id: "caseload.fit",
              label: "Fit for discharge",
              description: "Psychiatry declares this. You cannot",
              icon: Lock,
              readOnly: true,
            },
            {
              id: "caseload.plan",
              label: "Care plan",
              description: "Authored by psychiatry - you contribute the outside",
              icon: FileText,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "discharge",
      label: "Discharge",
      badge: n(c.delayedDischarges),
      tone: (c.delayedDischarges ?? 0) > 0 ? "crit" : undefined,
      columns: [
        {
          title: "Ready and stuck",
          entries: [
            {
              id: "discharge.delayed",
              label: "Delayed discharges",
              description: "Well enough to go. Nowhere to go",
              icon: DoorOpen,
              badge: n(c.delayedDischarges),
              tone: "crit",
            },
            {
              id: "discharge.beddays",
              label: "Bed-days lost",
              description: "The number administration sees as money",
              icon: TrendingUp,
              badge: n(c.bedDaysLost),
              tone: "crit",
            },
            {
              id: "discharge.blockers",
              label: "Blocker breakdown",
              description: "What is in the way, case by case",
              icon: ClipboardList,
            },
          ],
        },
        {
          title: "Move it forward",
          entries: [
            {
              id: "discharge.plan",
              label: "Draft a discharge plan",
              description: "Where they go, who sees them, what day",
              icon: Calendar,
            },
            {
              id: "discharge.propose",
              label: "Propose a date",
              description: "You propose. Psychiatry signs it off",
              icon: Send,
              blocker: "clinical",
            },
            {
              id: "discharge.aftercare",
              label: "Aftercare arrangements",
              description: "A legal duty once they leave, not a nice-to-have",
              icon: HeartHandshake,
              weighty: true,
            },
            {
              id: "discharge.transport",
              label: "Book transport",
              description: "Getting them there is also your job",
              icon: Bus,
            },
          ],
        },
      ],
    },

    {
      id: "housing",
      label: "Housing & money",
      badge: n((c.awaitingHousing ?? 0) + (c.awaitingFunding ?? 0)),
      tone: (c.awaitingHousing ?? 0) + (c.awaitingFunding ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Somewhere to live",
          entries: [
            {
              id: "housing.search",
              label: "Find accommodation",
              description: "Supported, shared, or their own front door",
              icon: Home,
              badge: n(c.awaitingHousing),
              blocker: "housing",
              external: true,
            },
            {
              id: "housing.placement",
              label: "Residential placement",
              description: "Higher support. Waiting lists are long",
              icon: Building2,
              blocker: "placement",
              external: true,
            },
            {
              id: "housing.tenancy",
              label: "Protect their tenancy",
              description: "They still have a flat. Do not let them lose it",
              icon: MapPin,
              tone: "warn",
            },
            {
              id: "housing.homeless",
              label: "Homelessness referral",
              description: "No fixed address on admission",
              icon: TriangleAlert,
              tone: "crit",
              blocker: "housing",
              external: true,
            },
          ],
        },
        {
          title: "Somebody has to pay",
          entries: [
            {
              id: "housing.funding",
              label: "Apply for funding",
              description: "A placement nobody funds is not a placement",
              icon: Banknote,
              badge: n(c.awaitingFunding),
              blocker: "funding",
              external: true,
              weighty: true,
            },
            {
              id: "housing.benefits",
              label: "Benefits and claims",
              description: "Stopped on admission. Restart before discharge",
              icon: Wallet,
              external: true,
            },
            {
              id: "housing.appeal",
              label: "Appeal a refusal",
              description: "They said no. Say why they are wrong",
              icon: Coins,
              blocker: "funding",
              external: true,
            },
            {
              id: "housing.debt",
              label: "Debt and arrears",
              description: "What accumulated while they were in here",
              icon: FileText,
            },
          ],
        },
      ],
    },

    {
      id: "community",
      label: "Community",
      columns: [
        {
          title: "Who picks them up",
          entries: [
            {
              id: "community.cmht",
              label: "Community team handover",
              description: "The team that holds them after discharge",
              icon: Users,
              external: true,
            },
            {
              id: "community.gp",
              label: "Register with a GP",
              description: "Physical health does not stop at the door",
              icon: UserPlus,
              external: true,
            },
            {
              id: "community.crisis",
              label: "Crisis plan",
              description: "What they do at 3am in six weeks' time",
              icon: Phone,
              weighty: true,
            },
          ],
        },
        {
          title: "Life outside",
          entries: [
            {
              id: "community.work",
              label: "Employment and study",
              description: "A job held open, or a course to go back to",
              icon: Briefcase,
              external: true,
            },
            {
              id: "community.daysupport",
              label: "Day services",
              description: "Somewhere to be, so the flat is not the only place",
              icon: MapPin,
              external: true,
            },
            {
              id: "community.followup",
              label: "Follow-up within 72 hours",
              description: "The highest-risk window after any discharge",
              icon: Clock,
              tone: "crit",
              weighty: true,
            },
          ],
        },
      ],
    },

    {
      id: "legal",
      label: "Legal & family",
      badge: n(c.tribunals),
      tone: (c.tribunals ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Process",
          entries: [
            {
              id: "legal.tribunal",
              label: "Tribunal",
              description: "They are appealing their detention",
              icon: Gavel,
              badge: n(c.tribunals),
              blocker: "court",
              external: true,
              weighty: true,
            },
            {
              id: "legal.advocate",
              label: "Arrange an advocate",
              description: "Someone whose only job is their side of it",
              icon: Scale,
              external: true,
            },
            {
              id: "legal.court",
              label: "Court proceedings",
              description: "Criminal or family matters, running in parallel",
              icon: Landmark,
              blocker: "court",
              external: true,
            },
            {
              id: "legal.deputy",
              label: "Finances and deputyship",
              description: "Who signs when they cannot",
              icon: Coins,
              weighty: true,
            },
          ],
        },
        {
          title: "The people around them",
          entries: [
            {
              id: "legal.family",
              label: "Family liaison",
              description: "Keep them informed, within what is permitted",
              icon: HeartHandshake,
            },
            {
              id: "legal.carer",
              label: "Carer's assessment",
              description: "The person doing the caring needs support too",
              icon: Users,
              external: true,
            },
            {
              id: "legal.refusal",
              label: "Family will not take them",
              description: "A common blocker, and never a quick conversation",
              icon: Home,
              blocker: "family",
              tone: "warn",
            },
            {
              id: "legal.children",
              label: "Dependent children",
              description: "Who is looking after them right now",
              icon: TriangleAlert,
              tone: "crit",
              external: true,
              weighty: true,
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
 * The blocker tag. Names what is in the way. Deliberately NOT tone-coloured by
 * severity - a blocker is not more or less urgent, it is a different KIND of
 * obstacle, so they all read at the same weight.
 */
const blockerLabel: Record<Blocker, string> = {
  housing: "housing",
  funding: "funding",
  placement: "placement",
  family: "family",
  court: "court",
  clinical: "needs psych",
};

function BlockerTag({ blocker }: { blocker: Blocker }) {
  return (
    <span
      className="shrink-0 rounded-[3px] border border-pink-900/70 bg-pink-950/40 px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.05em] text-pink-300/90"
      aria-label={`Blocked by: ${blockerLabel[blocker]}`}
    >
      {blockerLabel[blocker]}
    </span>
  );
}

/** Marks work that lives outside the building, where you have no authority. */
function ExternalTag() {
  return (
    <span
      className="shrink-0 rounded-[3px] border border-white/12 bg-white/[0.03] px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.05em] text-white/40"
      aria-label="Depends on an outside organisation"
    >
      outside
    </span>
  );
}

/* -------------------------------- component ------------------------------- */

export const CaseManagerMenu = React.forwardRef<HTMLDivElement, CaseManagerMenuProps>(
  ({ worker = {}, counts = {}, onAction, className }, ref) => {
    const [openId, setOpenId] = React.useState<string | null>(null);
    const [hoverId, setHoverId] = React.useState<string | null>(null);
    const nav = React.useMemo(() => buildNav(counts), [counts]);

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
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md bg-pink-400/15 text-pink-300">
              <DoorOpen className="h-4 w-4" />
            </span>
            <span className="text-sm font-medium text-white">Case management</span>
            {worker.team && (
              <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
                {worker.team}
              </span>
            )}
            {worker.caseloadFull && (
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
                        layoutId="cmg-hover-bg"
                        className="absolute inset-0 size-full bg-white/10"
                        style={{ borderRadius: 99 }}
                      />
                    )}
                  </button>

                  <AnimatePresence>
                    {isOpen && item.columns && (
                      <div ref={clampIntoView} className="absolute left-0 top-full z-20 w-auto pt-2">
                        <motion.div
                          layoutId="cmg-menu"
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
                                          className="group flex w-full items-start space-x-3 text-left outline-none focus-visible:ring-2 focus-visible:ring-pink-400"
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
                                              {entry.blocker && <BlockerTag blocker={entry.blocker} />}
                                              {entry.external && <ExternalTag />}
                                              {entry.weighty && (
                                                <TriangleAlert
                                                  className="h-3 w-3 text-amber-400/80"
                                                  aria-label="Commits the facility"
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
              <div className="text-[13px] text-white">{worker.name ?? "Case manager"}</div>
              <div className="text-[11px] text-pink-300">Works the outside</div>
            </div>
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
              <Send className="h-4 w-4" />
            </span>
          </div>
        </div>
      </div>
    );
  },
);

CaseManagerMenu.displayName = "CaseManagerMenu";

export default CaseManagerMenu;
