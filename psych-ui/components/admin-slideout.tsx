"use client";

/**
 * admin-slideout.tsx
 * ---------------------------------------------------------------------------
 * Administration menu for a singleplayer psychiatric-facility management game.
 *
 * Slides in from the left edge over the game, triggered by a small tab icon.
 * Only mounts its trigger when the player's role is "administration", so the
 * whole menu is invisible in normal play.
 *
 * Usage (render ONCE, high in the tree so it floats over everything):
 *
 *   <AdminSlideout
 *     role={player.role}                       // "administration" shows it
 *     data={{ census: 42, capacity: 60, ... }} // optional live numbers
 *     onAction={(id) => handleAdminAction(id)} // every click reports its id
 *   />
 *
 * Every menu row carries a stable `id`. Nothing is hardcoded to do anything -
 * you wire behaviour by switching on that id in `onAction`. Swap MENU below
 * for your real features; the shape is what matters.
 */

import * as React from "react";
import {
  Activity,
  AlertTriangle,
  BedDouble,
  Boxes,
  Briefcase,
  ChevronDown,
  ClipboardList,
  Coins,
  FileText,
  LayoutGrid,
  Search,
  Settings,
  ShieldCheck,
  Stethoscope,
  Users,
  Wrench,
  X,
} from "lucide-react";

/* --------------------------------- types --------------------------------- */

export type AdminRole = "administration" | "staff" | "patient" | string;

type Tone = "neutral" | "good" | "warn" | "crit";

interface Row {
  id: string;
  label: string;
  icon?: React.ReactNode;
  badge?: string;
  tone?: Tone;
  children?: { id: string; label: string; badge?: string; tone?: Tone }[];
}

interface Group {
  title: string;
  rows: Row[];
}

interface Section {
  id: string;
  title: string;
  icon: React.ReactNode;
  groups: Group[];
}

export interface AdminData {
  census?: number;
  capacity?: number;
  staffOnShift?: number;
  staffTotal?: number;
  openIncidents?: number;
  budget?: string;
}

export interface AdminSlideoutProps {
  /** Menu only appears when this is "administration". */
  role?: AdminRole;
  /** Live numbers to surface in the menu. All optional. */
  data?: AdminData;
  /** Fires with the row id of whatever was clicked. */
  onAction?: (id: string) => void;
  /** Keyboard shortcut to open. Defaults to "a". Pass null to disable. */
  hotkey?: string | null;
  /** Start opened (handy while styling). */
  defaultOpen?: boolean;
}

/* ------------------------------- menu content ----------------------------- */

const ic = "h-[18px] w-[18px]";

function buildMenu(d: AdminData): Section[] {
  const occupancy =
    d.census != null && d.capacity != null
      ? Math.round((d.census / d.capacity) * 100)
      : null;

  return [
    {
      id: "overview",
      title: "Overview",
      icon: <LayoutGrid className={ic} />,
      groups: [
        {
          title: "Today",
          rows: [
            {
              id: "overview.census",
              label: "Patient census",
              icon: <BedDouble className={ic} />,
              badge:
                d.census != null && d.capacity != null
                  ? `${d.census}/${d.capacity}`
                  : undefined,
              tone:
                occupancy == null ? "neutral" : occupancy > 90 ? "crit" : occupancy > 75 ? "warn" : "good",
            },
            {
              id: "overview.staffing",
              label: "Staff on shift",
              icon: <Users className={ic} />,
              badge:
                d.staffOnShift != null && d.staffTotal != null
                  ? `${d.staffOnShift}/${d.staffTotal}`
                  : undefined,
            },
            {
              id: "overview.budget",
              label: "Operating budget",
              icon: <Coins className={ic} />,
              badge: d.budget,
            },
          ],
        },
        {
          title: "Needs attention",
          rows: [
            {
              id: "overview.incidents",
              label: "Open incidents",
              icon: <AlertTriangle className={ic} />,
              badge: d.openIncidents != null ? String(d.openIncidents) : undefined,
              tone: (d.openIncidents ?? 0) > 0 ? "crit" : "good",
              children: [
                { id: "overview.incidents.restraint", label: "Restraint review - Ward B" },
                { id: "overview.incidents.elopement", label: "Elopement attempt - Ward C" },
                { id: "overview.incidents.medication", label: "Medication error report" },
              ],
            },
            {
              id: "overview.waitlist",
              label: "Admission waitlist",
              icon: <ClipboardList className={ic} />,
              badge: "7",
              tone: "warn",
            },
            {
              id: "overview.inspection",
              label: "Compliance inspection",
              icon: <ShieldCheck className={ic} />,
              badge: "14d",
            },
          ],
        },
      ],
    },

    {
      id: "patients",
      title: "Patients",
      icon: <BedDouble className={ic} />,
      groups: [
        {
          title: "Intake",
          rows: [
            {
              id: "patients.admit",
              label: "Admit patient",
              icon: <ClipboardList className={ic} />,
            },
            {
              id: "patients.waitlist",
              label: "Review waitlist",
              icon: <FileText className={ic} />,
              badge: "7",
              tone: "warn",
            },
            {
              id: "patients.assign",
              label: "Assign to ward",
              icon: <BedDouble className={ic} />,
              children: [
                { id: "patients.assign.a", label: "Ward A - Intake & assessment" },
                { id: "patients.assign.b", label: "Ward B - Acute care" },
                { id: "patients.assign.c", label: "Ward C - Secure" },
                { id: "patients.assign.d", label: "Ward D - Step-down" },
              ],
            },
          ],
        },
        {
          title: "Care",
          rows: [
            {
              id: "patients.records",
              label: "Patient records",
              icon: <FileText className={ic} />,
              children: [
                { id: "patients.records.search", label: "Search all patients" },
                { id: "patients.records.notes", label: "Session notes" },
                { id: "patients.records.history", label: "Admission history" },
              ],
            },
            {
              id: "patients.treatment",
              label: "Treatment plans",
              icon: <Stethoscope className={ic} />,
              children: [
                { id: "patients.treatment.therapy", label: "Therapy schedule" },
                { id: "patients.treatment.medication", label: "Medication orders" },
                { id: "patients.treatment.review", label: "Plans due for review", badge: "4", tone: "warn" },
              ],
            },
            {
              id: "patients.risk",
              label: "Risk register",
              icon: <AlertTriangle className={ic} />,
              children: [
                { id: "patients.risk.high", label: "High risk", badge: "3", tone: "crit" },
                { id: "patients.risk.watch", label: "Under observation", badge: "9", tone: "warn" },
                { id: "patients.risk.stable", label: "Stable", badge: "30", tone: "good" },
              ],
            },
            {
              id: "patients.discharge",
              label: "Discharge & follow-up",
              icon: <Activity className={ic} />,
            },
          ],
        },
      ],
    },

    {
      id: "staff",
      title: "Staff",
      icon: <Users className={ic} />,
      groups: [
        {
          title: "Roster",
          rows: [
            {
              id: "staff.roster",
              label: "All staff",
              icon: <Users className={ic} />,
              badge: d.staffTotal != null ? String(d.staffTotal) : undefined,
              children: [
                { id: "staff.roster.psychiatrists", label: "Psychiatrists", badge: "4" },
                { id: "staff.roster.nurses", label: "Nurses", badge: "12" },
                { id: "staff.roster.therapists", label: "Therapists", badge: "6" },
                { id: "staff.roster.orderlies", label: "Orderlies", badge: "8" },
              ],
            },
            {
              id: "staff.hire",
              label: "Hire",
              icon: <Briefcase className={ic} />,
              children: [
                { id: "staff.hire.open", label: "Open positions", badge: "3", tone: "warn" },
                { id: "staff.hire.applicants", label: "Review applicants" },
              ],
            },
            {
              id: "staff.shifts",
              label: "Shifts & scheduling",
              icon: <ClipboardList className={ic} />,
              children: [
                { id: "staff.shifts.today", label: "Today's rota" },
                { id: "staff.shifts.gaps", label: "Uncovered shifts", badge: "2", tone: "crit" },
                { id: "staff.shifts.overtime", label: "Overtime approvals" },
              ],
            },
          ],
        },
        {
          title: "Wellbeing",
          rows: [
            {
              id: "staff.morale",
              label: "Morale & burnout",
              icon: <Activity className={ic} />,
              badge: "68%",
              tone: "warn",
              children: [
                { id: "staff.morale.atrisk", label: "At risk of burnout", badge: "3", tone: "crit" },
                { id: "staff.morale.leave", label: "Leave requests", badge: "5" },
              ],
            },
            {
              id: "staff.training",
              label: "Training & certification",
              icon: <ShieldCheck className={ic} />,
              children: [
                { id: "staff.training.expiring", label: "Expiring certs", badge: "2", tone: "warn" },
                { id: "staff.training.assign", label: "Assign training" },
              ],
            },
          ],
        },
      ],
    },

    {
      id: "operations",
      title: "Operations",
      icon: <Wrench className={ic} />,
      groups: [
        {
          title: "Facility",
          rows: [
            {
              id: "ops.wards",
              label: "Wards & rooms",
              icon: <BedDouble className={ic} />,
              badge: occupancy != null ? `${occupancy}%` : undefined,
              tone: occupancy == null ? "neutral" : occupancy > 90 ? "crit" : "good",
              children: [
                { id: "ops.wards.a", label: "Ward A - 12/14" },
                { id: "ops.wards.b", label: "Ward B - 16/16", badge: "full", tone: "crit" },
                { id: "ops.wards.c", label: "Ward C - 8/14" },
                { id: "ops.wards.d", label: "Ward D - 6/16" },
              ],
            },
            {
              id: "ops.maintenance",
              label: "Maintenance",
              icon: <Wrench className={ic} />,
              badge: "3",
              tone: "warn",
              children: [
                { id: "ops.maintenance.open", label: "Open work orders", badge: "3", tone: "warn" },
                { id: "ops.maintenance.schedule", label: "Scheduled upkeep" },
              ],
            },
            {
              id: "ops.supplies",
              label: "Supplies & pharmacy",
              icon: <Boxes className={ic} />,
              children: [
                { id: "ops.supplies.low", label: "Low stock", badge: "4", tone: "warn" },
                { id: "ops.supplies.order", label: "Place order" },
                { id: "ops.supplies.controlled", label: "Controlled substances log" },
              ],
            },
          ],
        },
        {
          title: "Finance",
          rows: [
            {
              id: "ops.budget",
              label: "Budget",
              icon: <Coins className={ic} />,
              badge: d.budget,
              children: [
                { id: "ops.budget.payroll", label: "Payroll" },
                { id: "ops.budget.expenses", label: "Expenses" },
                { id: "ops.budget.funding", label: "Funding & grants" },
              ],
            },
            { id: "ops.billing", label: "Billing & insurance", icon: <FileText className={ic} /> },
          ],
        },
      ],
    },

    {
      id: "reports",
      title: "Reports",
      icon: <Activity className={ic} />,
      groups: [
        {
          title: "Outcomes",
          rows: [
            {
              id: "reports.outcomes",
              label: "Treatment outcomes",
              icon: <Activity className={ic} />,
              children: [
                { id: "reports.outcomes.recovery", label: "Recovery rate", badge: "61%", tone: "good" },
                { id: "reports.outcomes.readmission", label: "Readmission rate", badge: "18%", tone: "warn" },
                { id: "reports.outcomes.los", label: "Avg. length of stay", badge: "24d" },
              ],
            },
            { id: "reports.satisfaction", label: "Patient satisfaction", icon: <ClipboardList className={ic} />, badge: "3.9/5" },
          ],
        },
        {
          title: "Compliance",
          rows: [
            {
              id: "reports.compliance",
              label: "Inspection readiness",
              icon: <ShieldCheck className={ic} />,
              badge: "amber",
              tone: "warn",
              children: [
                { id: "reports.compliance.checklist", label: "Requirements checklist" },
                { id: "reports.compliance.violations", label: "Outstanding findings", badge: "2", tone: "crit" },
              ],
            },
            { id: "reports.export", label: "Export report", icon: <FileText className={ic} /> },
          ],
        },
      ],
    },

    {
      id: "settings",
      title: "Settings",
      icon: <Settings className={ic} />,
      groups: [
        {
          title: "Facility",
          rows: [
            {
              id: "settings.policy",
              label: "Policies",
              icon: <ShieldCheck className={ic} />,
              children: [
                { id: "settings.policy.visiting", label: "Visiting hours" },
                { id: "settings.policy.restraint", label: "Restraint policy" },
                { id: "settings.policy.admission", label: "Admission criteria" },
              ],
            },
            { id: "settings.name", label: "Facility details", icon: <FileText className={ic} /> },
          ],
        },
      ],
    },
  ];
}

/* --------------------------------- helpers -------------------------------- */

const SPRING = "cubic-bezier(0.25, 1.1, 0.4, 1)";

const toneClass: Record<Tone, string> = {
  neutral: "border-neutral-700 text-neutral-400",
  good: "border-emerald-900 text-emerald-400",
  warn: "border-amber-900 text-amber-400",
  crit: "border-red-900 text-red-400",
};

function Badge({ children, tone = "neutral" }: { children: React.ReactNode; tone?: Tone }) {
  return (
    <span
      className={`shrink-0 rounded-full border bg-neutral-900/80 px-2 py-[1px] text-[10.5px] leading-[16px] tabular-nums ${toneClass[tone]}`}
    >
      {children}
    </span>
  );
}

/* -------------------------------- component ------------------------------- */

export function AdminSlideout({
  role = "administration",
  data = {},
  onAction,
  hotkey = "a",
  defaultOpen = false,
}: AdminSlideoutProps) {
  const isAdmin = role === "administration";

  const [open, setOpen] = React.useState(defaultOpen && isAdmin);
  const [sectionId, setSectionId] = React.useState("overview");
  const [expanded, setExpanded] = React.useState<Set<string>>(new Set());
  const [query, setQuery] = React.useState("");
  const panelRef = React.useRef<HTMLDivElement>(null);

  const sections = React.useMemo(() => buildMenu(data), [data]);
  const section = sections.find((s) => s.id === sectionId) ?? sections[0];

  // Filter rows by the search box, keeping a group only if something matches.
  const groups = React.useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return section.groups;
    return section.groups
      .map((g) => ({
        ...g,
        rows: g.rows.filter(
          (r) =>
            r.label.toLowerCase().includes(q) ||
            r.children?.some((c) => c.label.toLowerCase().includes(q)),
        ),
      }))
      .filter((g) => g.rows.length > 0);
  }, [section, query]);

  // Close on Escape; open on the hotkey (ignored while typing in a field).
  React.useEffect(() => {
    if (!isAdmin) return;
    const onKey = (e: KeyboardEvent) => {
      const t = e.target as HTMLElement | null;
      const typing =
        t && (t.tagName === "INPUT" || t.tagName === "TEXTAREA" || t.isContentEditable);
      if (e.key === "Escape") setOpen(false);
      else if (hotkey && !typing && e.key.toLowerCase() === hotkey.toLowerCase()) {
        setOpen((v) => !v);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [isAdmin, hotkey]);

  // Move focus into the panel when it opens so keyboard users land in it.
  React.useEffect(() => {
    if (open) panelRef.current?.focus();
  }, [open]);

  if (!isAdmin) return null;

  const toggleRow = (id: string) =>
    setExpanded((prev) => {
      const next = new Set(prev);
      next.has(id) ? next.delete(id) : next.add(id);
      return next;
    });

  const act = (id: string) => onAction?.(id);

  return (
    <>
      {/* edge trigger */}
      <button
        type="button"
        onClick={() => setOpen(true)}
        aria-label="Open administration menu"
        aria-expanded={open}
        className={`group fixed left-0 top-1/2 z-40 flex -translate-y-1/2 items-center gap-0 rounded-r-xl border border-l-0 border-neutral-800 bg-black py-3 pl-3 pr-3 text-neutral-50 shadow-[0_8px_30px_rgba(0,0,0,.5)] outline-none transition-[padding,opacity,background] hover:bg-neutral-950 hover:pr-4 focus-visible:ring-2 focus-visible:ring-teal-400 ${
          open ? "pointer-events-none opacity-0" : "opacity-100"
        }`}
        style={{ transitionDuration: "350ms", transitionTimingFunction: SPRING }}
      >
        <ShieldCheck className="h-[22px] w-[22px] text-teal-400" />
        <span
          className="ml-0 max-w-0 overflow-hidden whitespace-nowrap text-[12.5px] tracking-wide opacity-0 transition-all group-hover:ml-2 group-hover:max-w-[90px] group-hover:opacity-100"
          style={{ transitionDuration: "350ms", transitionTimingFunction: SPRING }}
        >
          Admin
        </span>
      </button>

      {/* backdrop */}
      <div
        onClick={() => setOpen(false)}
        aria-hidden="true"
        className={`fixed inset-0 z-40 bg-black/55 backdrop-blur-[1.5px] transition-opacity ${
          open ? "opacity-100" : "pointer-events-none opacity-0"
        }`}
        style={{ transitionDuration: "400ms", transitionTimingFunction: SPRING }}
      />

      {/* panel */}
      <div
        ref={panelRef}
        tabIndex={-1}
        role="dialog"
        aria-modal="true"
        aria-label="Administration"
        aria-hidden={!open}
        className={`fixed left-0 top-0 z-50 flex h-screen outline-none transition-transform ${
          open ? "translate-x-0" : "-translate-x-[102%]"
        }`}
        style={{ transitionDuration: "450ms", transitionTimingFunction: SPRING }}
      >
        {/* icon rail */}
        <nav
          aria-label="Administration sections"
          className="flex h-full w-16 flex-col items-center gap-2 border-r border-neutral-800 bg-black py-4"
        >
          <div className="mb-2 h-7 w-7 rounded-lg bg-gradient-to-br from-teal-400 to-cyan-600" />
          {sections.map((s) => {
            const active = s.id === section.id;
            return (
              <button
                key={s.id}
                type="button"
                title={s.title}
                aria-label={s.title}
                aria-current={active}
                onClick={() => {
                  setSectionId(s.id);
                  setQuery("");
                }}
                className={`grid h-10 w-10 place-items-center rounded-[10px] outline-none transition-colors focus-visible:ring-2 focus-visible:ring-teal-400 ${
                  active
                    ? "bg-neutral-800 text-neutral-50"
                    : "text-neutral-500 hover:bg-neutral-800 hover:text-neutral-300"
                }`}
                style={{ transitionDuration: "250ms", transitionTimingFunction: SPRING }}
              >
                {s.icon}
              </button>
            );
          })}
        </nav>

        {/* detail panel */}
        <div className="flex h-full w-80 flex-col gap-3.5 overflow-hidden bg-black p-4">
          <div className="flex items-center justify-between">
            <div className="text-[18px] font-semibold tracking-[-0.01em] text-neutral-50">
              {section.title}
            </div>
            <button
              type="button"
              onClick={() => setOpen(false)}
              aria-label="Close administration menu"
              className="grid h-9 w-9 place-items-center rounded-[9px] text-neutral-400 outline-none transition-colors hover:bg-neutral-800 hover:text-neutral-50 focus-visible:ring-2 focus-visible:ring-teal-400"
            >
              <X className="h-[18px] w-[18px]" />
            </button>
          </div>

          <div className="flex items-center gap-2 rounded-[10px] border border-neutral-800 bg-neutral-950 px-3 py-2">
            <Search className="h-4 w-4 shrink-0 text-neutral-500" />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Search administration..."
              aria-label="Search administration"
              className="min-w-0 flex-1 border-0 bg-transparent text-[14px] text-neutral-50 outline-none placeholder:text-neutral-600"
            />
          </div>

          <div className="flex flex-1 flex-col gap-3.5 overflow-y-auto pr-0.5">
            {groups.length === 0 && (
              <p className="px-3 py-2 text-[13px] text-neutral-500">No matches.</p>
            )}

            {groups.map((g) => (
              <div key={g.title}>
                <div className="px-3 pb-0.5 pt-1.5 text-[12.5px] tracking-wide text-neutral-500">
                  {g.title}
                </div>

                {g.rows.map((r) => {
                  const hasKids = !!r.children?.length;
                  const isOpen = expanded.has(r.id);
                  return (
                    <div key={r.id}>
                      <button
                        type="button"
                        aria-expanded={hasKids ? isOpen : undefined}
                        onClick={() => (hasKids ? toggleRow(r.id) : act(r.id))}
                        className="flex w-full items-center gap-3 rounded-[10px] px-3 py-2 text-left text-[14px] text-neutral-50 outline-none transition-colors hover:bg-neutral-800 focus-visible:ring-2 focus-visible:ring-teal-400"
                      >
                        <span className="grid shrink-0 place-items-center text-neutral-300">
                          {r.icon}
                        </span>
                        <span className="min-w-0 flex-1 truncate">{r.label}</span>
                        {r.badge && <Badge tone={r.tone}>{r.badge}</Badge>}
                        {hasKids && (
                          <ChevronDown
                            className="h-4 w-4 shrink-0 text-neutral-400 transition-transform"
                            style={{
                              transform: isOpen ? "rotate(180deg)" : "rotate(0deg)",
                              transitionDuration: "350ms",
                              transitionTimingFunction: SPRING,
                            }}
                          />
                        )}
                      </button>

                      {hasKids && (
                        <div
                          className="grid transition-[grid-template-rows]"
                          style={{
                            gridTemplateRows: isOpen ? "1fr" : "0fr",
                            transitionDuration: "350ms",
                            transitionTimingFunction: SPRING,
                          }}
                        >
                          <div className="overflow-hidden">
                            {r.children!.map((c) => (
                              <button
                                key={c.id}
                                type="button"
                                onClick={() => act(c.id)}
                                className="flex w-full items-center gap-2 rounded-[9px] py-2 pl-[42px] pr-3 text-left text-[13.5px] text-neutral-400 outline-none transition-colors hover:bg-neutral-800 hover:text-neutral-50 focus-visible:ring-2 focus-visible:ring-teal-400"
                              >
                                <span className="h-[5px] w-[5px] shrink-0 rounded-sm bg-neutral-600" />
                                <span className="min-w-0 flex-1 truncate">{c.label}</span>
                                {c.badge && <Badge tone={c.tone}>{c.badge}</Badge>}
                              </button>
                            ))}
                          </div>
                        </div>
                      )}
                    </div>
                  );
                })}
              </div>
            ))}
          </div>

          <div className="flex items-center gap-2.5 border-t border-neutral-900 px-3 pb-1 pt-2.5">
            <div className="grid h-[30px] w-[30px] place-items-center rounded-full border border-neutral-800 bg-neutral-900 text-neutral-400">
              <Users className="h-[15px] w-[15px]" />
            </div>
            <div className="text-[13px] leading-tight text-neutral-50">
              Administrator
              <div className="text-[11px] text-teal-400">Full access</div>
            </div>
          </div>
        </div>
      </div>
    </>
  );
}

export default AdminSlideout;
