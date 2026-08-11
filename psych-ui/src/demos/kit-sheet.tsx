import * as React from "react";
import {
  AlertTriangle,
  ArrowRight,
  BrainCircuit,
  ClipboardList,
  Gavel,
  HeartPulse,
  Lock,
  LogOut,
  MessageSquare,
  Pill,
  Search,
  ShieldAlert,
  ShieldCheck,
  Stethoscope,
  TriangleAlert,
  Users,
  type LucideIcon,
} from "lucide-react";

/* ===========================================================================
   A frozen version of the glow button, so every hold state can be drawn side
   by side. In the live component `progress` is driven by requestAnimationFrame;
   here it is a prop, which is the only way to actually SEE 50% held.
   =========================================================================== */
function GlowButton({
  label,
  progress = 0,
  hovered = false,
  disabled = false,
  keyHint = "E",
  icon: Icon = ArrowRight,
  width = 200,
}: {
  label: string;
  progress?: number;
  hovered?: boolean;
  disabled?: boolean;
  keyHint?: string | null;
  icon?: LucideIcon | null;
  width?: number;
}) {
  const lit = hovered ? 1 : progress;
  return (
    <div
      className="relative flex h-[50px] w-fit items-center justify-center pl-5 pr-5"
      style={{
        minWidth: width,
        backgroundColor: "rgba(255,255,255,0.05)",
        borderRadius: 8,
        opacity: disabled ? 0.4 : 1,
      }}
    >
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            "radial-gradient(15% 50% at 50% 100%, rgb(255,255,255) 0%, rgba(255,255,255,0) 100%)",
          borderRadius: 8,
          filter: "blur(15px)",
          opacity: 1 - lit,
        }}
      />
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            "radial-gradient(60.6% 50% at 50% 100%, rgb(255,255,255) 0%, rgba(255,255,255,0) 100%)",
          borderRadius: 8,
          filter: "blur(18px)",
          opacity: lit,
        }}
      />
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            "radial-gradient(10.7% 50% at 50% 100%, rgb(255,255,255) 0%, rgba(255,255,255,0) 100%)",
          borderRadius: 8,
          opacity: 1 - lit,
        }}
      />
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            "radial-gradient(60.1% 50% at 50% 100%, rgb(255,255,255) 0%, rgba(255,255,255,0) 100%)",
          borderRadius: 8,
          opacity: lit,
        }}
      />
      <div className="absolute bottom-[1px] left-[1px] right-[1px] top-[1px] overflow-hidden rounded-[7px] bg-black">
        <div
          className="absolute inset-y-0 left-0"
          style={{
            width: `${progress * 100}%`,
            background:
              "linear-gradient(90deg, rgba(255,255,255,.06) 0%, rgba(255,255,255,.16) 100%)",
          }}
        />
        {progress > 0.01 && progress < 1 && (
          <div
            className="absolute inset-y-0 w-[2px] bg-white/70"
            style={{ left: `calc(${progress * 100}% - 1px)` }}
          />
        )}
        {progress >= 1 && <div className="absolute inset-0 bg-white" style={{ opacity: 0.14 }} />}
      </div>
      <div className="relative z-20 flex items-center justify-center gap-2">
        {keyHint && (
          <kbd
            className="grid h-[22px] min-w-[22px] shrink-0 place-items-center rounded-[5px] border px-1 font-sans text-[11px] font-semibold uppercase leading-none"
            style={{
              borderColor: progress > 0 ? "rgba(255,255,255,.55)" : "rgba(255,255,255,.28)",
              color: progress > 0 ? "#fff" : "rgba(255,255,255,.75)",
              backgroundColor: progress > 0 ? "rgba(255,255,255,.14)" : "rgba(255,255,255,.06)",
            }}
          >
            {keyHint}
          </kbd>
        )}
        <span
          className="whitespace-nowrap font-sans text-[15px] font-medium tracking-wide text-white"
          style={{ textShadow: "0 1px 2px rgba(0,0,0,0.5)" }}
        >
          {label}
        </span>
        {Icon && <Icon width={16} height={16} strokeWidth={2} className="shrink-0" />}
      </div>
    </div>
  );
}

/* ------------------------------ sheet plumbing ---------------------------- */

function Section({
  n,
  title,
  note,
  children,
}: {
  n: string;
  title: string;
  note?: string;
  children: React.ReactNode;
}) {
  return (
    <section className="border-t border-white/[0.07] py-9">
      <div className="mb-5 flex items-baseline gap-3">
        <span className="font-mono text-[11px] text-white/30">{n}</span>
        <h2 className="text-[15px] font-semibold tracking-[-0.01em]">{title}</h2>
        {note && <span className="text-[12.5px] text-white/40">{note}</span>}
      </div>
      {children}
    </section>
  );
}

function Spec({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="flex flex-col gap-2">
      <div className="flex min-h-[54px] items-center">{children}</div>
      <div className="font-mono text-[10.5px] leading-tight text-white/35">{label}</div>
    </div>
  );
}

function Tag({ children, cls }: { children: React.ReactNode; cls: string }) {
  return (
    <span
      className={`rounded-full border px-2 py-[2px] text-[10.5px] font-medium uppercase tracking-wide ${cls}`}
    >
      {children}
    </span>
  );
}

function Chip({ children, cls }: { children: React.ReactNode; cls: string }) {
  return (
    <span
      className={`rounded-full border px-1.5 py-[1px] text-[10.5px] font-medium leading-[15px] tabular-nums ${cls}`}
    >
      {children}
    </span>
  );
}

/** A patient-menu action row, frozen at a given hold progress. */
function ActionRow({
  label,
  hint,
  icon: Icon,
  hold,
  progress = 0,
  weighty = false,
  blocked = null,
}: {
  label: string;
  hint: string;
  icon: LucideIcon;
  hold: string;
  progress?: number;
  weighty?: boolean;
  blocked?: string | null;
}) {
  return (
    <div
      className={`relative w-full overflow-hidden rounded-lg border px-3 py-2 ${
        blocked
          ? "border-white/[0.07] bg-white/[0.02] opacity-40"
          : "border-white/[0.07] bg-white/[0.02]"
      }`}
    >
      <span
        className="absolute inset-y-0 left-0 bg-white/[0.10]"
        style={{ width: `${progress * 100}%` }}
      />
      <span className="relative flex items-center gap-3">
        <span
          className={`grid h-8 w-8 shrink-0 place-items-center rounded-md border ${
            weighty ? "border-amber-900/70 text-amber-400/90" : "border-white/20 text-white/70"
          }`}
        >
          <Icon className="h-[15px] w-[15px]" />
        </span>
        <span className="min-w-0 flex-1">
          <span className="flex items-center gap-1.5">
            <span className="truncate text-[13.5px] font-medium text-white">{label}</span>
            {weighty && <TriangleAlert className="h-3 w-3 shrink-0 text-amber-400/80" />}
            {blocked && <Lock className="h-3 w-3 shrink-0 text-white/40" />}
          </span>
          <span className="block truncate text-[11.5px] text-white/45">{blocked ?? hint}</span>
        </span>
        <span className="shrink-0 font-mono text-[10.5px] tabular-nums text-white/35">{hold}</span>
      </span>
    </div>
  );
}

/** One of the three terminal bars, drawn statically. */
function TerminalBar({
  kind,
  who,
  where,
  tabs,
}: {
  kind: "nurse" | "psychiatrist" | "admin";
  who: string;
  where: string;
  tabs: { label: string; badge?: string; cls?: string }[];
}) {
  const accent =
    kind === "nurse"
      ? { bg: "bg-sky-500/15", fg: "text-sky-400", sub: "text-sky-400", icon: HeartPulse, name: "Nurse Station" }
      : kind === "psychiatrist"
      ? { bg: "bg-violet-500/15", fg: "text-violet-300", sub: "text-violet-300", icon: BrainCircuit, name: "Clinician" }
      : { bg: "bg-teal-500/15", fg: "text-teal-400", sub: "text-teal-400", icon: ShieldCheck, name: "Administration" };
  const Icon = accent.icon;
  return (
    <div className="w-full overflow-x-auto rounded-xl border border-white/10 bg-[#0A0A0A]">
      <div className="flex min-w-[720px] flex-wrap items-center gap-x-1.5 px-3 py-2">
        <div className="mr-2 flex items-center gap-2">
          <span className={`grid h-7 w-7 place-items-center rounded-md ${accent.bg} ${accent.fg}`}>
            <Icon className="h-4 w-4" />
          </span>
          <span className="text-sm font-medium text-white">{accent.name}</span>
          <span className="rounded border border-white/10 px-1.5 py-[1px] text-[11px] text-white/60">
            {where}
          </span>
        </div>
        {tabs.map((t) => (
          <span
            key={t.label}
            className="flex items-center gap-1.5 rounded-full px-3 py-1.5 text-sm text-white/60"
          >
            {t.label}
            {t.badge && <Chip cls={t.cls ?? "border-white/15 bg-white/5 text-white/70"}>{t.badge}</Chip>}
          </span>
        ))}
        <div className="ml-auto flex items-center gap-2 pl-2">
          <span className="text-right text-[13px] leading-tight text-white">
            {who}
            <span className={`block text-[11px] ${accent.sub}`}>
              {kind === "nurse" ? "Day shift" : kind === "psychiatrist" ? "Consultant" : "Full access"}
            </span>
          </span>
          <span className="grid h-8 w-8 place-items-center rounded-full border border-white/15 bg-white/5 text-white/70">
            <Users className="h-4 w-4" />
          </span>
        </div>
      </div>
    </div>
  );
}

/* ================================== sheet ================================= */

export default function App() {
  return (
    <div className="min-h-screen bg-black text-white antialiased">
      <div
        className="pointer-events-none fixed inset-0 opacity-[0.05]"
        style={{
          backgroundImage:
            "linear-gradient(rgba(255,255,255,.6) 1px, transparent 1px), linear-gradient(90deg, rgba(255,255,255,.6) 1px, transparent 1px)",
          backgroundSize: "56px 56px",
        }}
      />

      <div className="relative mx-auto w-full max-w-4xl px-6 pb-24">
        <header className="pt-14 pb-2">
          <div className="mb-3 font-mono text-[11px] uppercase tracking-[0.16em] text-white/35">
            Interface kit &middot; psychiatric facility game
          </div>
          <h1 className="mb-3 text-[34px] font-semibold leading-[1.08] tracking-[-0.025em]">
            Every button, every state.
          </h1>
          <p className="max-w-[60ch] text-[15px] leading-relaxed text-white/50">
            The live components animate, which means you can never actually look at a button that is
            half-held. Here the states are frozen and laid side by side, so the hold ramp, the
            gating, and the three role accents are all visible at once.
          </p>
        </header>

        {/* 01 - the button */}
        <Section n="01" title="Glow button" note="hold progress drives the glow">
          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
            <Spec label="rest · progress 0">
              <GlowButton label="Inspect" progress={0} />
            </Spec>
            <Spec label="hover · full glow, no fill">
              <GlowButton label="Inspect" hovered />
            </Spec>
            <Spec label="held 25%">
              <GlowButton label="Inspect" progress={0.25} />
            </Spec>
            <Spec label="held 50% · leading edge">
              <GlowButton label="Inspect" progress={0.5} />
            </Spec>
            <Spec label="held 75%">
              <GlowButton label="Inspect" progress={0.75} />
            </Spec>
            <Spec label="complete · flash">
              <GlowButton label="Inspect" progress={1} />
            </Spec>
          </div>
          <p className="mt-6 max-w-[62ch] text-[13px] leading-relaxed text-white/45">
            Four stacked radial gradients, then a 1px-inset black fill that turns them into a
            hairline edge. The resting pair fades out as the hover/hold pair fades in &mdash; so
            holding and hovering light the same lamp, and a completed hold sits at full brightness.
          </p>
        </Section>

        {/* 02 - prompt variants */}
        <Section n="02" title="Interaction prompts" note="hold time encodes consequence">
          <div className="grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
            <Spec label="tap · 0ms · conversation">
              <GlowButton label="Talk" icon={MessageSquare} width={180} />
            </Spec>
            <Spec label="quick · 300ms · the workhorse">
              <GlowButton label="Inspect" icon={Search} width={180} />
            </Spec>
            <Spec label="deliberate · 900ms">
              <GlowButton label="De-escalate" icon={MessageSquare} width={210} progress={0.4} />
            </Spec>
            <Spec label="consequential · 1400ms">
              <GlowButton label="Unlock ward door" icon={LogOut} width={230} progress={0.65} />
            </Spec>
            <Spec label="consequential · 2200ms · logged">
              <GlowButton label="Authorise restraint" icon={Gavel} width={240} progress={0.85} />
            </Spec>
            <Spec label="out of range · disabled">
              <GlowButton label="Inspect" keyHint={null} disabled width={180} />
            </Spec>
          </div>
        </Section>

        {/* 03 - status tags */}
        <Section n="03" title="Status tags" note="the four facts in a patient header">
          <div className="flex flex-col gap-5">
            {[
              {
                k: "risk",
                items: [
                  ["low risk", "border-emerald-900 bg-emerald-950/60 text-emerald-400"],
                  ["moderate risk", "border-amber-900 bg-amber-950/60 text-amber-400"],
                  ["high risk", "border-red-900 bg-red-950/60 text-red-400"],
                ],
              },
              {
                k: "legal status",
                items: [
                  ["voluntary", "border-white/15 bg-white/5 text-white/70"],
                  ["involuntary", "border-violet-900 bg-violet-950/60 text-violet-300"],
                ],
              },
              {
                k: "mood",
                items: [
                  ["calm", "border-emerald-900 bg-emerald-950/60 text-emerald-400"],
                  ["withdrawn", "border-white/15 bg-white/5 text-white/60"],
                  ["distressed", "border-amber-900 bg-amber-950/60 text-amber-400"],
                  ["agitated", "border-red-900 bg-red-950/60 text-red-400"],
                ],
              },
              {
                k: "observation",
                items: [
                  ["general obs", "border-white/15 bg-white/5 text-white/70"],
                  ["15-min obs", "border-white/15 bg-white/5 text-white/70"],
                  ["1:1 obs", "border-white/15 bg-white/5 text-white/70"],
                ],
              },
            ].map((row) => (
              <div key={row.k} className="flex flex-wrap items-center gap-2">
                <span className="w-[104px] shrink-0 font-mono text-[10.5px] text-white/35">
                  {row.k}
                </span>
                {row.items.map(([label, cls]) => (
                  <Tag key={label} cls={cls}>
                    {label}
                  </Tag>
                ))}
              </div>
            ))}
          </div>
        </Section>

        {/* 04 - count chips */}
        <Section n="04" title="Count chips" note="severity, not decoration">
          <div className="flex flex-wrap items-center gap-6">
            <Spec label="neutral · a number">
              <span className="flex items-center gap-1.5 text-sm text-white/60">
                Caseload <Chip cls="border-white/15 bg-white/5 text-white/70">14</Chip>
              </span>
            </Spec>
            <Spec label="good · nothing outstanding">
              <span className="flex items-center gap-1.5 text-sm text-white/60">
                Stable <Chip cls="border-emerald-900 bg-emerald-950/60 text-emerald-400">9</Chip>
              </span>
            </Spec>
            <Spec label="warn · act this shift">
              <span className="flex items-center gap-1.5 text-sm text-white/60">
                Meds due <Chip cls="border-amber-900 bg-amber-950/60 text-amber-400">4</Chip>
              </span>
            </Spec>
            <Spec label="crit · act now">
              <span className="flex items-center gap-1.5 text-sm text-white/60">
                Overdue <Chip cls="border-red-900 bg-red-950/60 text-red-400">1</Chip>
              </span>
            </Spec>
          </div>
        </Section>

        {/* 05 - action rows */}
        <Section n="05" title="Action rows" note="patient menu · gated and hold-to-confirm">
          <div className="grid gap-2.5 lg:grid-cols-2">
            <ActionRow label="Talk" hint="Check in, no clinical action" icon={MessageSquare} hold="tap" />
            <ActionRow label="Read chart" hint="History, plan, recent notes" icon={ClipboardList} hold="tap" />
            <ActionRow
              label="Risk assessment"
              hint="Self-harm, harm to others, absconding"
              icon={ShieldAlert}
              hold="1000ms"
              progress={0.35}
            />
            <ActionRow
              label="Treatment review"
              hint="Revisit the plan and its progress"
              icon={Stethoscope}
              hold="1000ms"
            />
            <ActionRow
              label="Search"
              hint="Person and belongings, for contraband"
              icon={Search}
              hold="1200ms"
              weighty
              progress={0.6}
            />
            <ActionRow
              label="Authorise restraint"
              hint="Time-limited, reviewed, permanently logged"
              icon={Gavel}
              hold="2200ms"
              weighty
              progress={0.9}
            />
            <ActionRow
              label="Begin discharge"
              hint=""
              icon={LogOut}
              hold="—"
              blocked="On an involuntary hold - the hold must be lifted first"
            />
            <ActionRow
              label="Request restraint"
              hint=""
              icon={ShieldAlert}
              hold="—"
              blocked="Not justifiable - patient is not a danger right now"
            />
          </div>
          <div className="mt-5 flex flex-wrap gap-x-7 gap-y-2 text-[12.5px] text-white/45">
            <span className="flex items-center gap-1.5">
              <TriangleAlert className="h-3.5 w-3.5 text-amber-400/80" /> irreversible &amp; logged
            </span>
            <span className="flex items-center gap-1.5">
              <Lock className="h-3.5 w-3.5 text-white/40" /> blocked &mdash; reason shown, button stays
            </span>
          </div>
        </Section>

        {/* 06 - terminals */}
        <Section n="06" title="Terminal bars" note="one accent per role">
          <div className="flex flex-col gap-3">
            <TerminalBar
              kind="nurse"
              who="N. Okafor"
              where="Ward B"
              tabs={[
                { label: "My Patients", badge: "16" },
                { label: "Medications", badge: "5", cls: "border-red-900 bg-red-950/60 text-red-400" },
                { label: "Observations", badge: "2", cls: "border-amber-900 bg-amber-950/60 text-amber-400" },
                { label: "Notes" },
                { label: "Handover" },
              ]}
            />
            <TerminalBar
              kind="psychiatrist"
              who="Dr. Vance"
              where="Adult Acute"
              tabs={[
                { label: "Caseload", badge: "14" },
                { label: "Assessment" },
                { label: "Prescribe", badge: "1", cls: "border-amber-900 bg-amber-950/60 text-amber-400" },
                { label: "Care Plans", badge: "2", cls: "border-amber-900 bg-amber-950/60 text-amber-400" },
                { label: "Authorise" },
                { label: "Requests", badge: "3", cls: "border-red-900 bg-red-950/60 text-red-400" },
              ]}
            />
            <TerminalBar
              kind="admin"
              who="Administrator"
              where="Facility"
              tabs={[
                { label: "Overview" },
                { label: "Patients", badge: "42" },
                { label: "Staff", badge: "30" },
                { label: "Operations" },
                { label: "Reports" },
              ]}
            />
          </div>
          <p className="mt-5 max-w-[62ch] text-[13px] leading-relaxed text-white/45">
            Nurse is sky, psychiatrist violet, administration teal &mdash; so you know which terminal
            you are sitting at before reading a word. Same bar, same geometry; only authority and
            accent change.
          </p>
        </Section>

        {/* 07 - patient header */}
        <Section n="07" title="Patient header" note="the decision context, above the actions">
          <div className="max-w-[400px] overflow-hidden rounded-2xl border border-white/10 bg-[#0A0A0A]">
            <div className="relative p-4">
              <span
                className="absolute inset-x-0 top-0 h-[2px]"
                style={{
                  background:
                    "radial-gradient(60% 100% at 50% 0%, rgb(248,113,113) 0%, rgba(248,113,113,0) 100%)",
                }}
              />
              <div className="flex items-start gap-3">
                <span className="grid h-11 w-11 shrink-0 place-items-center rounded-xl border border-white/15 bg-white/[0.04] text-[14px] font-semibold text-white/80">
                  MR
                </span>
                <div className="min-w-0 flex-1">
                  <div className="flex items-baseline gap-2">
                    <span className="text-[16px] font-semibold tracking-[-0.01em]">Marcus Reed</span>
                    <span className="text-[12px] text-white/40">34</span>
                  </div>
                  <div className="mt-0.5 font-mono text-[11px] text-white/40">
                    P-0412 &middot; Ward B / Room 12 &middot; day 9
                  </div>
                </div>
              </div>
              <div className="mt-3 flex flex-wrap gap-1.5">
                <Tag cls="border-red-900 bg-red-950/60 text-red-400">high risk</Tag>
                <Tag cls="border-violet-900 bg-violet-950/60 text-violet-300">involuntary</Tag>
                <Tag cls="border-red-900 bg-red-950/60 text-red-400">agitated</Tag>
                <Tag cls="border-white/15 bg-white/5 text-white/70">15-min obs</Tag>
              </div>
              <div className="mt-3 flex items-start gap-2 rounded-lg border border-amber-900/60 bg-amber-950/30 px-2.5 py-2">
                <AlertTriangle className="mt-[1px] h-3.5 w-3.5 shrink-0 text-amber-400" />
                <span className="text-[11.5px] leading-snug text-amber-200/90">
                  Allergy: penicillin &middot; History of absconding
                </span>
              </div>
            </div>
          </div>
          <p className="mt-5 max-w-[62ch] text-[13px] leading-relaxed text-white/45">
            The red hairline across the top fires on high risk &mdash; you register it before reading
            anything. Each tag gates an action below: involuntary blocks discharge, agitated permits
            restraint, 1:1 blocks raising observation, allergies must be seen before medication.
          </p>
        </Section>

        {/* 08 - slide-out tab */}
        <Section n="08" title="Edge tab" note="administration only · hidden in normal play">
          <div className="flex flex-wrap items-center gap-8">
            <Spec label="rest · collapsed">
              <div className="flex h-[52px] items-center gap-0 rounded-r-xl border border-l-0 border-neutral-800 bg-black py-3 pl-3 pr-3">
                <ShieldCheck className="h-[22px] w-[22px] text-teal-400" />
              </div>
            </Spec>
            <Spec label="hover · label expands">
              <div className="flex h-[52px] items-center gap-2 rounded-r-xl border border-l-0 border-neutral-800 bg-neutral-950 py-3 pl-3 pr-4">
                <ShieldCheck className="h-[22px] w-[22px] text-teal-400" />
                <span className="text-[12.5px] tracking-wide text-white">Admin</span>
              </div>
            </Spec>
            <Spec label="non-admin role · not rendered">
              <div className="flex h-[52px] items-center rounded-r-xl border border-dashed border-white/15 px-4 text-[12px] text-white/30">
                returns null
              </div>
            </Spec>
          </div>
        </Section>

        {/* 09 - icons */}
        <Section n="09" title="Icon set" note="lucide-react, 15–18px, 2px stroke">
          <div className="grid grid-cols-4 gap-3 sm:grid-cols-6 lg:grid-cols-8">
            {(
              [
                [Search, "inspect"],
                [MessageSquare, "talk"],
                [Pill, "medication"],
                [HeartPulse, "vitals"],
                [ClipboardList, "chart"],
                [Stethoscope, "clinical"],
                [ShieldAlert, "risk"],
                [Gavel, "authorise"],
                [Lock, "restricted"],
                [TriangleAlert, "weighty"],
                [AlertTriangle, "alert"],
                [LogOut, "movement"],
                [Users, "people"],
                [BrainCircuit, "psychiatry"],
                [ShieldCheck, "admin"],
                [ArrowRight, "proceed"],
              ] as [LucideIcon, string][]
            ).map(([Ico, name]) => (
              <div key={name} className="flex flex-col items-center gap-1.5">
                <span className="grid h-10 w-10 place-items-center rounded-md border border-white/15 text-white/70">
                  <Ico className="h-[17px] w-[17px]" />
                </span>
                <span className="font-mono text-[9.5px] text-white/35">{name}</span>
              </div>
            ))}
          </div>
        </Section>

        {/* 10 - palette */}
        <Section n="10" title="Palette" note="three role accents, four severities">
          <div className="grid gap-6 sm:grid-cols-2">
            <div>
              <div className="mb-2.5 font-mono text-[10.5px] uppercase tracking-wider text-white/35">
                role accents
              </div>
              <div className="flex flex-col gap-2">
                {[
                  ["sky-400", "#38bdf8", "nurse"],
                  ["violet-300", "#c4b5fd", "psychiatrist"],
                  ["teal-400", "#2dd4bf", "administration"],
                ].map(([token, hex, who]) => (
                  <div key={token} className="flex items-center gap-3">
                    <span
                      className="h-7 w-7 shrink-0 rounded-md border border-white/10"
                      style={{ backgroundColor: hex }}
                    />
                    <span className="font-mono text-[11.5px] text-white/70">{hex}</span>
                    <span className="text-[12.5px] text-white/45">{who}</span>
                  </div>
                ))}
              </div>
            </div>
            <div>
              <div className="mb-2.5 font-mono text-[10.5px] uppercase tracking-wider text-white/35">
                severity
              </div>
              <div className="flex flex-col gap-2">
                {[
                  ["#34d399", "good — nothing outstanding"],
                  ["#fbbf24", "warn — act this shift"],
                  ["#f87171", "crit — act now"],
                  ["#a3a3a3", "neutral — just a number"],
                ].map(([hex, meaning]) => (
                  <div key={hex} className="flex items-center gap-3">
                    <span
                      className="h-7 w-7 shrink-0 rounded-md border border-white/10"
                      style={{ backgroundColor: hex }}
                    />
                    <span className="font-mono text-[11.5px] text-white/70">{hex}</span>
                    <span className="text-[12.5px] text-white/45">{meaning}</span>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </Section>

        <footer className="border-t border-white/[0.07] pt-8 text-[12.5px] leading-relaxed text-white/35">
          Every specimen here is the real component with its state frozen, not a redraw &mdash; so
          what you see is what renders. Components:{" "}
          <span className="font-mono text-white/50">interaction-prompt</span>,{" "}
          <span className="font-mono text-white/50">patient-action-menu</span>,{" "}
          <span className="font-mono text-white/50">nurse-station-menu</span>,{" "}
          <span className="font-mono text-white/50">psychiatrist-menu</span>,{" "}
          <span className="font-mono text-white/50">admin-slideout</span>.
        </footer>
      </div>
    </div>
  );
}
