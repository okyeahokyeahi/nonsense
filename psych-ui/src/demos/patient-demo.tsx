import * as React from "react";
import InteractionPrompt from "@/components/ui/interaction-prompt";
import PatientActionMenu, {
  type Patient,
  type StaffRole,
} from "@/components/ui/patient-action-menu";

const PATIENTS: Patient[] = [
  {
    id: "P-0412",
    name: "Marcus Reed",
    age: 34,
    ward: "Ward B",
    room: "Room 12",
    risk: "high",
    legal: "involuntary",
    mood: "agitated",
    obs: "15-min",
    alerts: ["Allergy: penicillin", "History of absconding"],
    dayCount: 9,
  },
  {
    id: "P-0388",
    name: "Aisling Doyle",
    age: 27,
    ward: "Ward B",
    room: "Room 07",
    risk: "moderate",
    legal: "voluntary",
    mood: "withdrawn",
    obs: "general",
    alerts: ["Refuses evening medication"],
    dayCount: 21,
  },
  {
    id: "P-0455",
    name: "Tomas Neruda",
    age: 51,
    ward: "Ward C",
    room: "Room 03",
    risk: "low",
    legal: "voluntary",
    mood: "calm",
    obs: "general",
    dayCount: 3,
  },
];

export default function App() {
  const [role, setRole] = React.useState<StaffRole>("nurse");
  const [idx, setIdx] = React.useState(0);
  const [open, setOpen] = React.useState(false);
  const [log, setLog] = React.useState<string[]>([]);

  const patient = PATIENTS[idx];

  const handleAction = (actionId: string, patientId: string) => {
    setLog((prev) => [`${actionId} -> ${patientId}`, ...prev].slice(0, 6));
  };

  React.useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setOpen(false);
      if (e.key === "Tab") {
        e.preventDefault();
        setOpen(false);
        setIdx((i) => (i + 1) % PATIENTS.length);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  return (
    <div className="min-h-screen bg-black text-white antialiased">
      <div
        className="pointer-events-none fixed inset-0 opacity-[0.06]"
        style={{
          backgroundImage:
            "linear-gradient(rgba(255,255,255,.6) 1px, transparent 1px), linear-gradient(90deg, rgba(255,255,255,.6) 1px, transparent 1px)",
          backgroundSize: "56px 56px",
        }}
      />

      <div className="relative mx-auto w-full max-w-3xl px-6 pb-16">
        <header className="flex flex-wrap items-center gap-3 py-6">
          <span className="text-[13px] font-medium tracking-[-0.01em]">Patient interaction</span>
          <span className="text-[12.5px] text-white/40">header carries the decision context</span>
          <div className="ml-auto flex items-center gap-2 text-[12px] text-white/40">
            <span>You are</span>
            <span className="inline-flex overflow-hidden rounded-full border border-white/15">
              {(["nurse", "psychiatrist", "orderly"] as StaffRole[]).map((r) => (
                <button
                  key={r}
                  type="button"
                  onClick={() => setRole(r)}
                  aria-pressed={role === r}
                  className={`px-3 py-1 text-[11.5px] capitalize transition-colors ${
                    role === r ? "bg-white text-black" : "text-white/50 hover:text-white"
                  }`}
                >
                  {r}
                </button>
              ))}
            </span>
          </div>
        </header>

        <div className="flex flex-col items-center gap-6 py-6">
          <div className="text-center">
            <div className="mb-1 text-[11px] uppercase tracking-[0.14em] text-white/35">
              Nearest patient
            </div>
            <div className="text-lg font-medium">{patient.name}</div>
            <div className="text-[13px] text-white/45">
              {patient.ward} / {patient.room} &middot; {patient.mood}
            </div>
          </div>

          {!open && (
            <InteractionPrompt
              key={patient.id}
              label="Inspect"
              hotkey="e"
              holdMs={300}
              onActivate={() => setOpen(true)}
            />
          )}

          {open && (
            <PatientActionMenu
              patient={patient}
              role={role}
              onAction={handleAction}
              onClose={() => setOpen(false)}
            />
          )}

          <div className="text-center text-[12.5px] leading-relaxed text-white/40">
            {open ? (
              <>
                Hold an action to confirm &middot;{" "}
                <kbd className="rounded border border-white/20 px-1.5 py-0.5 text-[11px]">Esc</kbd>{" "}
                to close
              </>
            ) : (
              <>
                Hold <kbd className="rounded border border-white/20 px-1.5 py-0.5 text-[11px]">E</kbd>{" "}
                on the patient &middot;{" "}
                <kbd className="rounded border border-white/20 px-1.5 py-0.5 text-[11px]">Tab</kbd>{" "}
                for the next patient
              </>
            )}
          </div>
        </div>

        {/* why it behaves differently per patient / per role */}
        <div className="mt-6 grid gap-3 sm:grid-cols-3">
          {PATIENTS.map((p, i) => (
            <button
              key={p.id}
              type="button"
              onClick={() => {
                setIdx(i);
                setOpen(false);
              }}
              className={`rounded-xl border px-3 py-2.5 text-left transition-colors ${
                i === idx
                  ? "border-white/25 bg-white/[0.06]"
                  : "border-white/[0.07] hover:border-white/15 hover:bg-white/[0.03]"
              }`}
            >
              <div className="text-[13px] font-medium">{p.name}</div>
              <div className="mt-0.5 text-[11.5px] text-white/45">
                {p.risk} risk &middot; {p.legal}
              </div>
              <div className="text-[11.5px] text-white/45">{p.mood}</div>
            </button>
          ))}
        </div>

        <div className="mt-6 rounded-2xl border border-white/10 bg-white/[0.02] p-6">
          <h2 className="mb-1 text-[15px] font-semibold">What the header is for</h2>
          <p className="mb-4 text-[13.5px] leading-relaxed text-white/50">
            Four facts sit above the actions because each one gates an action below it. The menu
            refuses things and tells you why, instead of hiding the button.
          </p>
          <ul className="space-y-2 text-[13px] text-white/70">
            {[
              ["Legal status", "Discharge is blocked on an involuntary hold"],
              ["Mood", "Restraint is refused when the patient is calm or withdrawn"],
              ["Observation level", "Raising it is blocked when already on 1:1"],
              ["Alerts / allergies", "Surfaced before you can take any medication action"],
            ].map(([k, v]) => (
              <li key={k} className="flex gap-2.5">
                <span className="mt-[7px] h-[5px] w-[5px] shrink-0 rounded-sm bg-white/40" />
                <span>
                  <span className="text-white">{k}</span>
                  <span className="text-white/50"> &mdash; {v}</span>
                </span>
              </li>
            ))}
          </ul>
          <p className="mt-4 border-t border-white/[0.07] pt-4 text-[13px] leading-relaxed text-white/50">
            <span className="text-white">Try:</span> as a <em>nurse</em> you can only{" "}
            <em>request</em> restraint; switch to <em>psychiatrist</em> and it becomes{" "}
            <em>authorise</em> at a 2200ms hold. Pick Tomas (calm) and restraint is refused outright.
          </p>
        </div>

        {log.length > 0 && (
          <div className="mt-6 rounded-xl border border-white/10 bg-white/[0.02] p-3">
            <div className="mb-1.5 text-[11px] uppercase tracking-wider text-white/35">
              onAction
            </div>
            <ul className="space-y-1">
              {log.map((l, i) => (
                <li
                  key={`${l}-${i}`}
                  className="font-mono text-[12px] text-white"
                  style={{ opacity: 1 - i * 0.14 }}
                >
                  {l}
                </li>
              ))}
            </ul>
          </div>
        )}
      </div>
    </div>
  );
}
