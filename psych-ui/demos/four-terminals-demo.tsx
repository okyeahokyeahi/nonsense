import * as React from "react";
import { Ban, HelpCircle, Lock, ShieldCheck, TriangleAlert } from "lucide-react";
import SecurityMenu from "../components/security-menu";
import PharmacistMenu from "../components/pharmacist-menu";
import CaseManagerMenu from "../components/case-manager-menu";
import MedicalOfficerMenu from "../components/medical-officer-menu";

/**
 * Demo harness for the four new terminals. Each bar is the real component.
 *
 * Stacking note: every bar renders its dropdown absolutely at z-20 INSIDE its
 * own wrapper. If the wrappers all shared a stacking level, a lower bar's
 * chrome would paint over an upper bar's open panel. So wrappers get descending
 * z-indexes down the page - bar 1 above bar 2's content, and so on.
 */

/* ------------------------------ shared pieces ----------------------------- */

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
      <div className="mb-5 flex flex-wrap items-baseline gap-x-3 gap-y-1">
        <span className="font-mono text-[11px] text-white/30">{n}</span>
        <h2 className="text-[17px] font-semibold">{title}</h2>
        {note && <span className="text-[12.5px] text-white/35">{note}</span>}
      </div>
      {children}
    </section>
  );
}

function Band({ text, cls }: { text: string; cls: string }) {
  return (
    <span
      className={`inline-block shrink-0 rounded-[3px] border px-1 py-[1px] font-mono text-[9.5px] uppercase leading-[13px] tracking-[0.06em] ${cls}`}
    >
      {text}
    </span>
  );
}

function Note({ children }: { children: React.ReactNode }) {
  return (
    <p className="max-w-[64ch] text-[13.5px] leading-relaxed text-white/55">{children}</p>
  );
}

/* --------------------------------- the page -------------------------------- */

const ROLES = [
  { hex: "#38bdf8", hue: 199, name: "Nurse", axis: "the shift", note: "executes" },
  { hex: "#c4b5fd", hue: 253, name: "Psychiatrist", axis: "authority", note: "decides clinically" },
  { hex: "#818cf8", hue: 239, name: "Medical officer", axis: "the body", note: "violet's sibling, deliberately" },
  { hex: "#2dd4bf", hue: 173, name: "Administration", axis: "the institution", note: "runs the building" },
  { hex: "#e879f9", hue: 289, name: "Therapy", axis: "disclosure", note: "what leaves the room" },
  { hex: "#a3e635", hue: 82, name: "Pharmacy", axis: "the veto", note: "the green pharmacy cross" },
  { hex: "#f472b6", hue: 330, name: "Case management", axis: "the exit", note: "works the outside" },
  { hex: "#94a3b8", hue: null, name: "Security", axis: "force", note: "the only achromatic role" },
];

const SEVERITY = [
  { hex: "#34d399", hue: 160, name: "good" },
  { hex: "#fbbf24", hue: 43, name: "warn" },
  { hex: "#f87171", hue: 0, name: "crit" },
];

export default function App() {
  const [log, setLog] = React.useState<string[]>([]);
  const push = (id: string) => setLog((l) => [id, ...l].slice(0, 10));

  return (
    <div className="min-h-screen bg-black text-white antialiased">
      <div className="mx-auto w-full max-w-4xl px-6 pb-24">
        <header className="pt-14 pb-3">
          <div className="mb-3 font-mono text-[11px] uppercase tracking-[0.16em] text-white/35">
            Four more terminals &middot; roles five through eight
          </div>
          <h1 className="mb-3 text-[33px] font-semibold leading-[1.09] tracking-[-0.025em]">
            Security, pharmacy, case management, medical.
          </h1>
          <Note>
            Each bar below is live &mdash; hover it. Same geometry as the nurse, psychiatrist,
            administration and therapy terminals: same panel, same clamp-into-view, same chip and
            lock vocabulary. What differs is the axis each role turns on, because a menu that is
            just &ldquo;the nurse menu with different powers&rdquo; is not worth building four more
            times.
          </Note>
        </header>
      </div>

      {/* ---------------------------- 01 security --------------------------- */}
      <div className="relative z-40">
        <SecurityMenu
          officer={{ name: "R. Mbeki", post: "Ward B / Main", onResponseTeam: true }}
          counts={{
            activeIncident: 1,
            reportsOwing: 3,
            onWard: 22,
            escortsBooked: 2,
            doorsUnlocked: 1,
            missingPatients: 0,
            visitorsWaiting: 2,
          }}
          onAction={push}
        />
      </div>

      <div className="mx-auto w-full max-w-4xl px-6">
        <Section n="01" title="Security" note="force, and its record">
          <div className="mb-6 space-y-4">
            <Note>
              Security is the only role whose actions are physical, and the only role with no
              clinical function at all &mdash; so it is the only achromatic terminal in the set. The
              absence of a hue is the statement.
            </Note>
            <Note>
              Two consequences no other terminal carries. First, you act on{" "}
              <em>instruction</em>, never judgement: security is called to a restraint, it never
              decides on one. So response entries name the role that authorised them &mdash; and{" "}
              <em>your call</em> is stated rather than omitted, because &ldquo;security decided this
              alone&rdquo; is a reviewable fact.
            </Note>
          </div>

          <div className="mb-6 flex flex-wrap items-center gap-2">
            <Band text="nurse calls" cls="border-sky-900/70 bg-sky-950/40 text-sky-300/90" />
            <Band
              text="psych authorises"
              cls="border-violet-900/70 bg-violet-950/40 text-violet-300/90"
            />
            <Band text="your call" cls="border-white/12 bg-white/[0.03] text-white/40" />
          </div>

          <Note>
            Second, force is <em>ordered</em>, and the menu renders the rungs so a player reaching
            for rung 4 can see what they skipped:
          </Note>

          <ol className="mt-4 flex flex-wrap items-center gap-x-2 gap-y-2">
            {[
              { n: 1, label: "stand present" },
              { n: 2, label: "verbal de-escalation" },
              { n: 3, label: "guiding hold" },
              { n: 4, label: "assist restraint" },
            ].map((r, i) => (
              <li key={r.n} className="flex items-center gap-2">
                <span
                  className={`grid h-[15px] w-[15px] shrink-0 place-items-center rounded-[3px] border font-mono text-[9.5px] leading-none tabular-nums ${
                    r.n === 4
                      ? "border-red-900 bg-red-950/60 text-red-400"
                      : r.n === 3
                        ? "border-amber-900/70 bg-amber-950/40 text-amber-400/90"
                        : "border-white/15 bg-white/[0.04] text-white/50"
                  }`}
                >
                  {r.n}
                </span>
                <span className="text-[13px] text-white/70">{r.label}</span>
                {i < 3 && <span className="px-1 text-white/20">&rarr;</span>}
              </li>
            ))}
          </ol>

          <div className="mt-7 flex items-start gap-3.5 rounded-xl border border-white/[0.09] bg-white/[0.015] p-4">
            <Lock className="mt-[2px] h-4 w-4 shrink-0 text-white/40" />
            <div>
              <div className="text-[13.5px] font-medium text-white">Least access, most power</div>
              <p className="mt-1.5 max-w-[58ch] text-[12.5px] leading-relaxed text-white/50">
                Security can put hands on a patient and is permitted to read the least about them.
                Diagnosis, medication, care plans and session notes are all locked. Security sees{" "}
                <em>behaviour</em> and never sees <em>why</em>. The one clinical thing it is given is
                the risk flag, because you cannot safely respond to someone without it.
              </p>
            </div>
          </div>
        </Section>
      </div>

      {/* ---------------------------- 02 pharmacy --------------------------- */}
      <div className="relative z-30">
        <PharmacistMenu
          pharmacist={{ name: "S. Duarte", scope: "Mental health", independent: true }}
          counts={{
            screening: 7,
            interactions: 2,
            cdDiscrepancy: 1,
            outOfStock: 2,
            ttoDue: 3,
            unlicensed: 1,
            expiring: 4,
          }}
          onAction={push}
        />
      </div>

      <div className="mx-auto w-full max-w-4xl px-6">
        <Section n="02" title="Pharmacy" note="the veto">
          <div className="mb-6 space-y-4">
            <Note>
              Every other role in the game <em>adds</em> something &mdash; an order, a dose, a
              session, a decision. The pharmacist adds nothing. The pharmacist sits between the
              prescriber and the person swallowing the tablet, and can stop things. So the verb is
              not &ldquo;do&rdquo;, it is clear, query or refuse &mdash; a tri-state exit nothing
              else in the game has.
            </Note>
          </div>

          <div className="grid gap-3 sm:grid-cols-3">
            {[
              {
                icon: ShieldCheck,
                band: "clear",
                cls: "border-emerald-900/70 bg-emerald-950/40 text-emerald-400/90",
                ring: "text-emerald-400",
                copy: "Safe as written. Nursing can give it.",
              },
              {
                icon: HelpCircle,
                band: "query",
                cls: "border-amber-900/70 bg-amber-950/40 text-amber-400/90",
                ring: "text-amber-400",
                copy: "Held until the prescriber answers you.",
              },
              {
                icon: Ban,
                band: "refuse",
                cls: "border-red-900/70 bg-red-950/40 text-red-400/90",
                ring: "text-red-400",
                copy: "It does not leave. Reasons in writing.",
              },
            ].map((o) => {
              const Icon = o.icon;
              return (
                <div
                  key={o.band}
                  className="rounded-xl border border-white/[0.08] bg-white/[0.015] p-4"
                >
                  <div className="flex items-center gap-2">
                    <Icon className={`h-4 w-4 ${o.ring}`} />
                    <Band text={o.band} cls={o.cls} />
                  </div>
                  <p className="mt-2.5 text-[12.5px] leading-relaxed text-white/50">{o.copy}</p>
                </div>
              );
            })}
          </div>

          <div className="mt-6 flex items-start gap-3.5 rounded-xl border border-lime-900/50 bg-lime-950/15 p-4">
            <Band
              text="stops psych"
              cls="mt-[2px] border-lime-800/70 bg-lime-950/40 text-lime-300/90"
            />
            <div>
              <div className="text-[13.5px] font-medium text-white">
                The only upward veto in the building
              </div>
              <p className="mt-1.5 max-w-[58ch] text-[12.5px] leading-relaxed text-white/50">
                A pharmacist can refuse a consultant psychiatrist's prescription. That is the single
                place in the whole authority structure where a role hard-stops someone senior to it,
                and it is real &mdash; a professional obligation, not a courtesy. Those entries are
                tagged, because a player who misses it will misread the entire role as paperwork.
              </p>
            </div>
          </div>

          <div className="mt-4 flex items-start gap-3.5 rounded-xl border border-white/[0.09] bg-white/[0.015] p-4">
            <span className="mt-[1px] font-mono text-[15px] leading-none text-lime-300">=0</span>
            <div>
              <div className="text-[13.5px] font-medium text-white">An arithmetic obligation</div>
              <p className="mt-1.5 max-w-[58ch] text-[12.5px] leading-relaxed text-white/50">
                Every other role's urgent counter is a queue length &mdash; how many things are
                waiting. This one is a <em>difference that must be zero</em>: the controlled drug
                register, physical stock against recorded stock. A discrepancy is a legal event, not
                a clinical one. Nobody gets hurt when it is wrong. Somebody gets investigated.
              </p>
            </div>
          </div>
        </Section>
      </div>

      {/* ------------------------- 03 case management ----------------------- */}
      <div className="relative z-20">
        <CaseManagerMenu
          worker={{ name: "P. Okonjo", team: "Community links" }}
          counts={{
            clients: 19,
            delayedDischarges: 4,
            bedDaysLost: 112,
            awaitingFunding: 2,
            awaitingHousing: 3,
            tribunals: 2,
            newReferrals: 3,
          }}
          onAction={push}
        />
      </div>

      <div className="mx-auto w-full max-w-4xl px-6">
        <Section n="03" title="Case management" note="the exit">
          <div className="mb-6 space-y-4">
            <Note>
              Every other terminal optimises what happens <em>inside</em> the building. This one's
              entire job is getting people out &mdash; and the blocker is almost never clinical.
              People sit in psychiatric beds, well enough to leave, for months, because of housing,
              money, a placement that does not exist, or a family that will not have them back.
            </Note>
            <Note>
              None of that is fixable from in here. So entries name what is actually in the way, and
              mark the work that lives outside your authority. The player should feel the difference
              between a problem they can solve and a problem they can only phone somebody about.
            </Note>
          </div>

          <div className="mb-6 flex flex-wrap items-center gap-2">
            {["housing", "funding", "placement", "family", "court", "needs psych"].map((b) => (
              <Band
                key={b}
                text={b}
                cls="border-pink-900/70 bg-pink-950/40 text-pink-300/90"
              />
            ))}
            <span className="px-1 text-white/20">+</span>
            <Band text="outside" cls="border-white/12 bg-white/[0.03] text-white/40" />
          </div>

          <div className="flex items-start gap-4 rounded-xl border border-red-900/50 bg-red-950/20 p-4">
            <div className="shrink-0 text-right">
              <div className="font-mono text-[24px] font-semibold leading-none tabular-nums text-red-400">
                112
              </div>
              <div className="mt-1 font-mono text-[9.5px] uppercase tracking-[0.08em] text-white/35">
                bed-days
              </div>
            </div>
            <div>
              <div className="text-[13.5px] font-medium text-white">
                A failure measured outside the building
              </div>
              <p className="mt-1.5 max-w-[56ch] text-[12.5px] leading-relaxed text-white/50">
                Four people clinically ready to leave and still here. Reported in bed-days because
                that is how it is really measured, and because bed-days convert to money, which
                lands on administration's budget. It is the one counter in the game that is nobody
                in the building's fault and still everybody in the building's problem.
              </p>
            </div>
          </div>
        </Section>
      </div>

      {/* ---------------------------- 04 medical ---------------------------- */}
      <div className="relative z-10">
        <MedicalOfficerMenu
          doctor={{ name: "Dr. Halloran", grade: "Medical officer", onSite: true }}
          counts={{
            patients: 24,
            overdueMonitoring: 5,
            clozapineDue: 1,
            admissionChecksDue: 2,
            postRestraintChecks: 1,
            abnormalResults: 3,
            referralsOut: 4,
          }}
          onAction={push}
        />
      </div>

      <div className="mx-auto w-full max-w-4xl px-6">
        <Section n="04" title="Medical officer" note="the body nobody else is watching">
          <div className="mb-6 space-y-4">
            <Note>
              People with severe mental illness die fifteen to twenty years early, and mostly not
              from psychiatric causes. They die of hearts, lungs, diabetes and cancers nobody
              checked, in buildings full of clinicians who were all looking at the mind. This
              terminal is that gap made playable.
            </Note>
            <Note>
              The sharpest thing about it: this role's most urgent work is <em>caused by</em> the
              psychiatrist's prescribing. So entries name the drug that mandates the test &mdash; in
              the psychiatrist's own violet, so the causal link is visible without a word of
              explanation.
            </Note>
          </div>

          <div className="mb-6 overflow-x-auto">
            <table className="w-full min-w-[440px] border-collapse text-left">
              <tbody>
                {[
                  ["clozapine", "neutrophil counts", "or the drug becomes unsafe"],
                  ["lithium", "renal, thyroid, drug levels", "narrow safe window"],
                  ["antipsychotics", "QTc on ECG, weight, glucose", "some lengthen it a lot"],
                  ["valproate", "liver function", "and pregnancy risk"],
                  ["IM sedation", "airway, sats, pulse", "every fifteen minutes"],
                ].map(([drug, test, why]) => (
                  <tr key={drug} className="border-t border-white/[0.06]">
                    <td className="py-2.5 pr-4 align-top">
                      <Band
                        text={drug}
                        cls="border-violet-900/70 bg-violet-950/40 text-violet-300/90 lowercase"
                      />
                    </td>
                    <td className="py-2.5 pr-4 align-top text-[13px] text-white/85">{test}</td>
                    <td className="py-2.5 align-top text-[12px] text-white/40">{why}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="flex items-start gap-3.5 rounded-xl border border-indigo-900/50 bg-indigo-950/20 p-4">
            <Band
              text="mandatory"
              cls="mt-[2px] border-indigo-800/70 bg-indigo-950/50 text-indigo-300"
            />
            <div>
              <div className="text-[13.5px] font-medium text-white">
                This role can halt a consultant by doing nothing
              </div>
              <p className="mt-1.5 max-w-[58ch] text-[12.5px] leading-relaxed text-white/50">
                Some monitoring is a condition of the drug being safe to continue. Let clozapine
                bloods lapse and the prescription has to stop &mdash; not as a punishment, as a
                consequence. It is the quietest power in the building and the only one exercised by
                omission.
              </p>
            </div>
          </div>

          <div className="mt-4 flex items-start gap-3.5 rounded-xl border border-white/[0.09] bg-white/[0.015] p-4">
            <TriangleAlert className="mt-[2px] h-4 w-4 shrink-0 text-amber-400/80" />
            <div>
              <div className="text-[13.5px] font-medium text-white">Calendar-driven, not event-driven</div>
              <p className="mt-1.5 max-w-[58ch] text-[12.5px] leading-relaxed text-white/50">
                Every other terminal waits to be summoned &mdash; somebody paged you, something
                happened, a queue grew. Nothing summons this one. Bloods come due. An ECG expires. An
                annual check quietly passes its date. Overdue monitoring is the only urgent number
                in the game generated purely by time passing.
              </p>
            </div>
          </div>
        </Section>

        {/* ----------------------- 05 the eight-role palette ---------------- */}
        <Section n="05" title="Eight roles, and the problem that caused" note="hue alone does not scale">
          <Note>
            Four role accents were already spoken for, and three hues are reserved for severity, so
            adding four more roles left roughly three usable slots on the wheel. Rather than pick
            four near-duplicates, the set resolves it three ways: one real-world anchor, one
            deliberate sibling pair, and one role that gives up hue entirely.
          </Note>

          <div className="mt-6 grid gap-x-8 gap-y-3 sm:grid-cols-2">
            {ROLES.map((r) => (
              <div key={r.name} className="flex items-start gap-3">
                <span
                  className="mt-[2px] h-4 w-4 shrink-0 rounded"
                  style={{ backgroundColor: r.hex }}
                />
                <div className="min-w-0">
                  <div className="flex flex-wrap items-baseline gap-x-2">
                    <span className="font-mono text-[11.5px] tabular-nums text-white/50">
                      {r.hex}
                    </span>
                    <span className="text-[13px] font-medium text-white">{r.name}</span>
                    <span className="font-mono text-[10.5px] tabular-nums text-white/25">
                      {r.hue === null ? "achromatic" : `${r.hue}°`}
                    </span>
                  </div>
                  <div className="text-[12px] text-white/40">
                    {r.axis} &middot; {r.note}
                  </div>
                </div>
              </div>
            ))}
          </div>

          <div className="mt-8 border-t border-white/[0.06] pt-5">
            <div className="mb-3 font-mono text-[10.5px] uppercase tracking-[0.1em] text-white/30">
              reserved &mdash; severity, never a role
            </div>
            <div className="flex flex-wrap gap-x-7 gap-y-2">
              {SEVERITY.map((s) => (
                <div key={s.name} className="flex items-center gap-2.5">
                  <span
                    className="h-4 w-4 shrink-0 rounded"
                    style={{ backgroundColor: s.hex }}
                  />
                  <span className="font-mono text-[11.5px] tabular-nums text-white/50">{s.hex}</span>
                  <span className="text-[13px] text-white/80">{s.name}</span>
                  <span className="font-mono text-[10.5px] tabular-nums text-white/25">
                    {s.hue}&#176;
                  </span>
                </div>
              ))}
            </div>
          </div>

          <div className="mt-7 space-y-3.5">
            <Note>
              <strong className="font-medium text-white/80">Pharmacy takes lime</strong> because the
              pharmacy cross is already green in most of the world &mdash; a free anchor, and it
              sits at 82&#176;, far enough from both amber-warn and emerald-good to read as
              yellow-green rather than either.
            </Note>
            <Note>
              <strong className="font-medium text-white/80">Medical takes indigo</strong>, one step
              from the psychiatrist's violet. That is not the palette running out &mdash; it encodes
              something true. Both are doctors, both prescribe, both hold clinical authority. You
              should read &ldquo;a doctor's terminal&rdquo; first and &ldquo;which kind&rdquo;
              second.
            </Note>
            <Note>
              <strong className="font-medium text-white/80">Security gives up hue</strong>. It is
              the only role with no clinical function, so it is the only grey one. That was the
              cheapest slot on the wheel and it also happens to be the most meaningful choice in the
              set.
            </Note>
            <Note>
              One safeguard makes the whole thing work: a role accent only ever appears in the
              identity block, the role subtitle and the focus ring. Severity only ever appears in
              count chips and toned icons. They never occupy the same slot, so proximity on the
              wheel never becomes ambiguity on screen.
            </Note>
          </div>
        </Section>

        {/* --------------------------- 06 action log ------------------------ */}
        <Section n="06" title="Action ids" note="what your game receives">
          <div className="min-h-[150px] rounded-xl border border-white/[0.08] bg-white/[0.015] p-4">
            {log.length === 0 ? (
              <p className="font-mono text-[12px] text-white/30">
                click anything in any of the four bars &mdash; ids arrive here
              </p>
            ) : (
              <ul className="space-y-1.5">
                {log.map((id, i) => (
                  <li key={`${id}-${i}`} className="font-mono text-[12px] text-white/80">
                    <span className="text-white/25">onAction(</span>
                    {`"${id}"`}
                    <span className="text-white/25">)</span>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </Section>

        <footer className="mt-6 border-t border-white/[0.07] pt-6 text-[12.5px] leading-relaxed text-white/35">
          Four standalone files, no shared imports beyond react, framer-motion and lucide:{" "}
          <span className="font-mono text-white/50">security-menu.tsx</span>,{" "}
          <span className="font-mono text-white/50">pharmacist-menu.tsx</span>,{" "}
          <span className="font-mono text-white/50">case-manager-menu.tsx</span>,{" "}
          <span className="font-mono text-white/50">medical-officer-menu.tsx</span>. Each takes an{" "}
          <span className="font-mono text-white/50">onAction(id)</span> callback and a counts object.
        </footer>
      </div>
    </div>
  );
}
