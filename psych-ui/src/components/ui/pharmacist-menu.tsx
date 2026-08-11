"use client";

/**
 * pharmacist-menu.tsx
 * ---------------------------------------------------------------------------
 * Terminal menu for the PHARMACIST in a psychiatric-facility management game.
 * Same station-bar geometry as the clinical terminals. Accent: lime.
 *
 * WHY LIME: the green pharmacy cross. It is the one role in the building with
 * a real-world colour of its own, so it gets used.
 *
 * THE AXIS IS THE VETO
 * ---------------------------------------------------------------------------
 * Every other role in the game ADDS something. The psychiatrist writes an
 * order, the nurse administers it, the therapist runs a session, security
 * moves a body, administration spends money.
 *
 * The pharmacist does none of that. The pharmacist sits between the
 * prescriber and the person swallowing the tablet and can STOP things. The
 * verb is not "do" - it is "clear", "query" or "refuse". So the terminal is
 * built as a queue with exactly three exits, and every screening item leaves
 * by one of them:
 *
 *     clear    it is safe, it goes ahead
 *     query    something is wrong, prescriber must answer before it moves
 *     refuse   it does not leave this room, and you say why in writing
 *
 * Nothing else in the game has a tri-state outcome, and it is the shape of
 * the role: you are a gate, not a source.
 *
 * THE ONLY UPWARD VETO IN THE BUILDING
 * ---------------------------------------------------------------------------
 * A pharmacist can refuse a consultant psychiatrist's prescription. That is
 * the single place in the whole authority structure where a role can hard-stop
 * someone senior to it, and it is real - it is a professional obligation, not
 * a courtesy. Entries that can do this are marked `blocks`, and it is worth
 * making a noise about in the UI, because a player who does not notice it will
 * misunderstand the whole role.
 *
 *     prescribing       psychiatrist owns  ->  pharmacist can REFUSE it
 *     administration    nursing owns       ->  pharmacist reads what was given
 *     diagnosis         psychiatrist owns  ->  pharmacist: locked
 *
 * THE ARITHMETIC OBLIGATION
 * ---------------------------------------------------------------------------
 * Every other role's urgent counter is a queue length - how many things are
 * waiting. The pharmacist's is a DIFFERENCE THAT MUST BE ZERO: the controlled
 * drug register balance. Two numbers, physical stock and recorded stock, and a
 * discrepancy is a legal event rather than a clinical one. Nobody gets hurt
 * when it is wrong; somebody gets investigated.
 *
 * So this terminal carries two counters with different temperatures:
 *     interactions   clinical harm, red, act now
 *     cd balance     legal exposure, amber, and it never resolves itself
 *
 * Usage:
 *   <PharmacistMenu
 *     pharmacist={{ name: "S. Duarte", scope: "Mental health", independent: true }}
 *     counts={{ screening: 7, interactions: 2, cdDiscrepancy: 1, ... }}
 *     onAction={(id) => handle(id)}
 *   />
 */

import * as React from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  ArrowRightLeft,
  Ban,
  BookOpen,
  Boxes,
  Calculator,
  ChevronDown,
  ClipboardCheck,
  Eye,
  FileWarning,
  FlaskConical,
  HelpCircle,
  Lock,
  Package,
  PackageCheck,
  Pill,
  Scale,
  ScrollText,
  ShieldCheck,
  Snowflake,
  Syringe,
  Thermometer,
  TriangleAlert,
  Truck,
  Users,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

type Tone = "neutral" | "good" | "warn" | "crit";

/** The three ways a screened item can leave the queue. */
type Outcome = "clear" | "query" | "refuse";

export interface PharmacistInfo {
  name?: string;
  scope?: string;
  /** Independent prescriber: can adjust within an agreed protocol. */
  independent?: boolean;
}

export interface PharmacistCounts {
  /** Prescriptions waiting to be screened. */
  screening?: number;
  /** Drug interactions flagged. Clinical harm - the red one. */
  interactions?: number;
  /** Controlled drug register: physical stock minus recorded stock. */
  cdDiscrepancy?: number;
  outOfStock?: number;
  ttoDue?: number;
  unlicensed?: number;
  expiring?: number;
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
  /** Irreversible, or creates a legal record. */
  weighty?: boolean;
  /** Which of the three exits this entry is. */
  outcome?: Outcome;
  /** This action can hard-stop a prescriber senior to you. */
  blocks?: boolean;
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

export interface PharmacistMenuProps {
  pharmacist?: PharmacistInfo;
  counts?: PharmacistCounts;
  onAction?: (id: string) => void;
  className?: string;
}

/* ------------------------------- menu content ----------------------------- */

function buildNav(c: PharmacistCounts): NavItem[] {
  const n = (v?: number) => (v != null ? String(v) : undefined);

  return [
    {
      id: "screen",
      label: "Screening",
      badge: n(c.screening),
      tone: (c.interactions ?? 0) > 0 ? "crit" : (c.screening ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "The queue",
          entries: [
            {
              id: "screen.new",
              label: "New prescriptions",
              description: "Written by psychiatry, not yet checked",
              icon: ClipboardCheck,
              badge: n(c.screening),
              tone: "warn",
            },
            {
              id: "screen.interactions",
              label: "Interactions flagged",
              description: "Two drugs that should not meet",
              icon: TriangleAlert,
              badge: n(c.interactions),
              tone: "crit",
            },
            {
              id: "screen.dose",
              label: "Dose verification",
              description: "Above BNF maximum, or wrong for their weight",
              icon: Scale,
              tone: "warn",
            },
            {
              id: "screen.allergy",
              label: "Allergy cross-check",
              description: "Against what is actually recorded for them",
              icon: FileWarning,
              tone: "crit",
            },
          ],
        },
        {
          title: "Three ways out",
          entries: [
            {
              id: "screen.clear",
              label: "Clear it",
              description: "Safe as written. Nursing can give it",
              icon: ShieldCheck,
              outcome: "clear",
              tone: "good",
            },
            {
              id: "screen.query",
              label: "Query it",
              description: "Held until the prescriber answers you",
              icon: HelpCircle,
              outcome: "query",
              tone: "warn",
              blocks: true,
            },
            {
              id: "screen.refuse",
              label: "Refuse to dispense",
              description: "It does not leave. State your reasons in writing",
              icon: Ban,
              outcome: "refuse",
              tone: "crit",
              weighty: true,
              blocks: true,
            },
          ],
        },
        {
          title: "Context you read",
          entries: [
            {
              id: "screen.given",
              label: "What was actually given",
              description: "Nursing records it - you check it matches",
              icon: Eye,
              readOnly: true,
            },
            {
              id: "screen.diagnosis",
              label: "Working diagnosis",
              description: "Psychiatry owns it. Explains the choice, not yours",
              icon: Lock,
              readOnly: true,
            },
          ],
        },
      ],
    },

    {
      id: "dispense",
      label: "Dispense",
      badge: n(c.ttoDue),
      columns: [
        {
          title: "Supply",
          entries: [
            {
              id: "dispense.ward",
              label: "Ward supply",
              description: "Top up the clinic room for the week",
              icon: Package,
            },
            {
              id: "dispense.named",
              label: "Named patient supply",
              description: "Dispensed for one person, labelled for them",
              icon: PackageCheck,
            },
            {
              id: "dispense.tto",
              label: "Discharge medication",
              description: "To take out - the last thing before they leave",
              icon: Truck,
              badge: n(c.ttoDue),
              tone: (c.ttoDue ?? 0) > 0 ? "warn" : undefined,
            },
            {
              id: "dispense.depot",
              label: "Depot injection",
              description: "Prepare it. Nursing gives it",
              icon: Syringe,
            },
          ],
        },
        {
          title: "Special cases",
          entries: [
            {
              id: "dispense.unlicensed",
              label: "Unlicensed or off-label",
              description: "Needs a written justification on file",
              icon: FileWarning,
              badge: n(c.unlicensed),
              weighty: true,
            },
            {
              id: "dispense.compound",
              label: "Compound a liquid",
              description: "For someone who will not take tablets",
              icon: FlaskConical,
            },
            {
              id: "dispense.covert",
              label: "Covert administration",
              description: "Hidden in food. Needs a best-interests decision",
              icon: Ban,
              tone: "crit",
              weighty: true,
              blocks: true,
            },
          ],
        },
      ],
    },

    {
      id: "cd",
      label: "Controlled drugs",
      badge: n(c.cdDiscrepancy),
      tone: (c.cdDiscrepancy ?? 0) !== 0 ? "crit" : "good",
      columns: [
        {
          title: "The register must balance",
          entries: [
            {
              id: "cd.balance",
              label: "Reconcile the register",
              description: "Physical count against recorded count",
              icon: Calculator,
              badge: n(c.cdDiscrepancy),
              tone: (c.cdDiscrepancy ?? 0) !== 0 ? "crit" : "good",
              weighty: true,
            },
            {
              id: "cd.discrepancy",
              label: "Report a discrepancy",
              description: "Legally reportable. Not a clinical incident",
              icon: ScrollText,
              tone: "crit",
              weighty: true,
            },
            {
              id: "cd.witness",
              label: "Witness a destruction",
              description: "Two signatures, or it did not happen",
              icon: Users,
              weighty: true,
            },
          ],
        },
        {
          title: "Movement",
          entries: [
            {
              id: "cd.receive",
              label: "Receive a delivery",
              description: "Sign it in, count it in front of the driver",
              icon: Truck,
            },
            {
              id: "cd.transfer",
              label: "Transfer between wards",
              description: "Both registers have to agree afterwards",
              icon: ArrowRightLeft,
              weighty: true,
            },
            {
              id: "cd.access",
              label: "CD cupboard access",
              description: "Who holds the key, and when they opened it",
              icon: Lock,
            },
          ],
        },
      ],
    },

    {
      id: "stock",
      label: "Stock",
      badge: n(c.outOfStock),
      tone: (c.outOfStock ?? 0) > 0 ? "warn" : undefined,
      columns: [
        {
          title: "Shelves",
          entries: [
            {
              id: "stock.levels",
              label: "Stock levels",
              description: "Everything held, and how long it lasts",
              icon: Boxes,
            },
            {
              id: "stock.out",
              label: "Out of stock",
              description: "Someone will not get a dose because of this",
              icon: Ban,
              badge: n(c.outOfStock),
              tone: "warn",
            },
            {
              id: "stock.expiring",
              label: "Expiring soon",
              description: "Use it, move it, or destroy it",
              icon: Thermometer,
              badge: n(c.expiring),
            },
            {
              id: "stock.order",
              label: "Place an order",
              description: "Administration sees the cost of this",
              icon: Truck,
            },
          ],
        },
        {
          title: "Conditions",
          entries: [
            {
              id: "stock.fridge",
              label: "Fridge temperature log",
              description: "Out of range for an hour ruins the contents",
              icon: Snowflake,
              tone: "warn",
            },
            {
              id: "stock.recall",
              label: "Manufacturer recall",
              description: "Pull it off every ward today",
              icon: FileWarning,
              tone: "crit",
              weighty: true,
            },
          ],
        },
      ],
    },

    {
      id: "review",
      label: "Review",
      columns: [
        {
          title: "Clinical pharmacy",
          entries: [
            {
              id: "review.roundup",
              label: "Medication review",
              description: "Walk the ward, read every chart",
              icon: ClipboardCheck,
            },
            {
              id: "review.polypharmacy",
              label: "Polypharmacy check",
              description: "Six drugs where three would do",
              icon: Pill,
              tone: "warn",
            },
            {
              id: "review.highdose",
              label: "High-dose antipsychotic",
              description: "Above licensed limits - needs monitoring in place",
              icon: TriangleAlert,
              tone: "crit",
              blocks: true,
            },
            {
              id: "review.deprescribe",
              label: "Recommend stopping",
              description: "You recommend. Psychiatry decides",
              icon: ArrowRightLeft,
            },
          ],
        },
        {
          title: "Reference",
          entries: [
            {
              id: "review.formulary",
              label: "Formulary",
              description: "What this facility is allowed to hold",
              icon: BookOpen,
            },
            {
              id: "review.advice",
              label: "Give advice",
              description: "A nurse or doctor asked you a question",
              icon: HelpCircle,
            },
            {
              id: "review.counsel",
              label: "Counsel a patient",
              description: "Explain their own medication to them",
              icon: Users,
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
 * The outcome band. Three exits from the queue, rendered as a verb rather than
 * a count, because this is the shape of the role and it should be readable
 * without opening anything.
 */
const outcomeBand: Record<Outcome, { label: string; cls: string }> = {
  clear: { label: "clear", cls: "border-emerald-900/70 bg-emerald-950/40 text-emerald-400/90" },
  query: { label: "query", cls: "border-amber-900/70 bg-amber-950/40 text-amber-400/90" },
  refuse: { label: "refuse", cls: "border-red-900/70 bg-red-950/40 text-red-400/90" },
};

function OutcomeBand({ outcome }: { outcome: Outcome }) {
  const b = outcomeBand[outcome];
  return (
    <span
      className={`shrink-0 rounded-[3px] border px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.06em] ${b.cls}`}
      aria-label={`Queue outcome: ${b.label}`}
    >
      {b.label}
    </span>
  );
}

/** Marks the only upward veto in the building. */
function BlocksBadge() {
  return (
    <span
      className="shrink-0 rounded-[3px] border border-lime-800/70 bg-lime-950/40 px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.05em] text-lime-300/90"
      aria-label="Overrides the prescriber"
    >
      stops psych
    </span>
  );
}

/* -------------------------------- component ------------------------------- */

export const PharmacistMenu = React.forwardRef<HTMLDivElement, PharmacistMenuProps>(
  ({ pharmacist = {}, counts = {}, onAction, className }, ref) => {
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
            <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md bg-lime-400/15 text-lime-300">
              <Pill className="h-4 w-4" />
            </span>
            <span className="text-sm font-medium text-white">Pharmacy</span>
            {pharmacist.scope && (
              <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
                {pharmacist.scope}
              </span>
            )}
            {pharmacist.independent && (
              <span className="rounded-full border border-lime-900 bg-lime-950/60 px-1.5 py-[1px] text-[10.5px] font-medium text-lime-300">
                independent prescriber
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
                        layoutId="phm-hover-bg"
                        className="absolute inset-0 size-full bg-white/10"
                        style={{ borderRadius: 99 }}
                      />
                    )}
                  </button>

                  <AnimatePresence>
                    {isOpen && item.columns && (
                      <div ref={clampIntoView} className="absolute left-0 top-full z-20 w-auto pt-2">
                        <motion.div
                          layoutId="phm-menu"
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
                                          className="group flex w-full items-start space-x-3 text-left outline-none focus-visible:ring-2 focus-visible:ring-lime-400"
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
                                              {entry.outcome && <OutcomeBand outcome={entry.outcome} />}
                                              {entry.blocks && <BlocksBadge />}
                                              {entry.weighty && (
                                                <TriangleAlert
                                                  className="h-3 w-3 text-amber-400/80"
                                                  aria-label="Creates a legal record"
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
              <div className="text-[13px] text-white">{pharmacist.name ?? "Pharmacist"}</div>
              <div className="text-[11px] text-lime-300">Can refuse a consultant</div>
            </div>
            <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
              <FlaskConical className="h-4 w-4" />
            </span>
          </div>
        </div>
      </div>
    );
  },
);

PharmacistMenu.displayName = "PharmacistMenu";

export default PharmacistMenu;
