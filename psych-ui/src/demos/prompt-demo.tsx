import * as React from "react";
import InteractionPrompt from "@/components/ui/interaction-prompt";
import {
  ClipboardCheck,
  DoorOpen,
  FileText,
  Handshake,
  MessageSquare,
  Pill,
  Search,
  ShieldAlert,
  Siren,
  type LucideIcon,
} from "lucide-react";

type Target = {
  id: string;
  label: string;
  hint: string;
  /** Hold time doubles as how consequential the action is. 0 = instant tap. */
  hold: number;
  icon: LucideIcon;
};

/**
 * Hold duration IS the design language here: a glance is instant, signing for a
 * controlled drug takes a beat, and restraining a patient makes you sit on the
 * key long enough to reconsider.
 */
const TARGETS: Target[] = [
  { id: "inspect", label: "Inspect", hint: "Object - desk drawer", hold: 300, icon: Search },
  { id: "talk", label: "Talk to patient", hint: "Patient 12 - Ward B", hold: 0, icon: MessageSquare },
  { id: "chart", label: "Review chart", hint: "Patient 12 - Ward B", hold: 400, icon: FileText },
  { id: "observe", label: "Log observation", hint: "15-minute check", hold: 400, icon: ClipboardCheck },
  { id: "search", label: "Search room", hint: "Contraband sweep", hold: 700, icon: Search },
  { id: "deescalate", label: "De-escalate", hint: "Patient agitated", hold: 900, icon: Handshake },
  { id: "page", label: "Page psychiatrist", hint: "Urgent review", hold: 900, icon: Siren },
  { id: "dose", label: "Administer dose", hint: "Signature required", hold: 1100, icon: Pill },
  { id: "door", label: "Unlock ward door", hint: "Secure area", hold: 1400, icon: DoorOpen },
  { id: "restrain", label: "Apply restraint", hint: "Last resort - logged", hold: 2000, icon: ShieldAlert },
];

function tier(hold: number) {
  if (hold === 0) return { text: "instant", cls: "text-emerald-400/80" };
  if (hold <= 500) return { text: "quick", cls: "text-white/45" };
  if (hold <= 1000) return { text: "deliberate", cls: "text-amber-400/80" };
  return { text: "consequential", cls: "text-red-400/80" };
}

export default function App() {
  const [focus, setFocus] = React.useState(0);
  const [log, setLog] = React.useState<string[]>([]);
  const [clickMode, setClickMode] = React.useState<"instant" | "hold">("instant");

  const push = (id: string) => setLog((prev) => [id, ...prev].slice(0, 6));

  React.useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Tab") {
        e.preventDefault();
        setFocus((f) => (f + (e.shiftKey ? TARGETS.length - 1 : 1)) % TARGETS.length);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const target = TARGETS[focus];
  const t = tier(target.hold);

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
      <div
        className="pointer-events-none fixed inset-0"
        style={{
          background:
            "radial-gradient(60% 45% at 50% 38%, rgba(255,255,255,.05) 0%, rgba(0,0,0,0) 70%)",
        }}
      />

      <div className="relative mx-auto w-full max-w-3xl px-6 pb-16">
        <header className="flex flex-wrap items-center gap-3 py-6">
          <span className="text-[13px] font-medium tracking-[-0.01em]">Interaction prompts</span>
          <span className="text-[12.5px] text-white/40">hold to confirm</span>
          <div className="ml-auto flex items-center gap-2 text-[12px] text-white/40">
            <span>Mouse</span>
            <span className="inline-flex overflow-hidden rounded-full border border-white/15">
              {(["instant", "hold"] as const).map((m) => (
                <button
                  key={m}
                  type="button"
                  onClick={() => setClickMode(m)}
                  aria-pressed={clickMode === m}
                  className={`px-3 py-1 text-[11.5px] transition-colors ${
                    clickMode === m ? "bg-white text-black" : "text-white/50 hover:text-white"
                  }`}
                >
                  {m === "instant" ? "click = instant" : "click = hold"}
                </button>
              ))}
            </span>
          </div>
        </header>

        {/* focused prompt */}
        <div className="flex flex-col items-center gap-7 py-10">
          <div className="text-center">
            <div className="mb-1 text-[11px] uppercase tracking-[0.14em] text-white/35">
              Nearest interactable
            </div>
            <div className="text-lg font-medium">{target.hint}</div>
            <div className="mt-1 font-mono text-[11.5px]">
              <span className="text-white/30">
                {target.hold === 0 ? "tap" : `hold ${target.hold}ms`}
              </span>
              <span className="mx-1.5 text-white/20">/</span>
              <span className={t.cls}>{t.text}</span>
            </div>
          </div>

          <InteractionPrompt
            key={target.id}
            label={target.label}
            hotkey="e"
            holdMs={target.hold}
            clickMode={clickMode}
            icon={target.icon}
            onActivate={() => push(target.id)}
          />

          <div className="text-center text-[12.5px] leading-relaxed text-white/40">
            Hold <kbd className="rounded border border-white/20 px-1.5 py-0.5 text-[11px]">E</kbd>{" "}
            until it fills &mdash; release early and it decays back.
            <br />
            <kbd className="rounded border border-white/20 px-1.5 py-0.5 text-[11px]">Tab</kbd>{" "}
            cycles through {TARGETS.length} interactions.
          </div>
        </div>

        {/* the full set, so the range is visible at once */}
        <div className="mt-4 border-t border-white/[0.07] pt-7">
          <div className="mb-4 flex items-baseline gap-2">
            <span className="text-[11px] uppercase tracking-[0.14em] text-white/35">
              All interactions
            </span>
            <span className="text-[11.5px] text-white/25">
              click any to jump to it &middot; longer hold = weightier action
            </span>
          </div>

          <div className="grid gap-1.5 sm:grid-cols-2">
            {TARGETS.map((x, i) => {
              const xt = tier(x.hold);
              const isFocus = i === focus;
              const Icon = x.icon;
              return (
                <button
                  key={x.id}
                  type="button"
                  onClick={() => setFocus(i)}
                  className={`flex items-center gap-3 rounded-lg border px-3 py-2 text-left transition-colors ${
                    isFocus
                      ? "border-white/25 bg-white/[0.06]"
                      : "border-white/[0.07] hover:border-white/15 hover:bg-white/[0.03]"
                  }`}
                >
                  <span className="grid h-7 w-7 shrink-0 place-items-center rounded-md border border-white/15 text-white/70">
                    <Icon className="h-[15px] w-[15px]" />
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-[13.5px] text-white">{x.label}</span>
                    <span className="block truncate text-[11.5px] text-white/40">{x.hint}</span>
                  </span>
                  <span className="shrink-0 text-right">
                    <span className="block font-mono text-[11px] tabular-nums text-white/45">
                      {x.hold === 0 ? "tap" : `${x.hold}ms`}
                    </span>
                    <span className={`block text-[10.5px] ${xt.cls}`}>{xt.text}</span>
                  </span>
                </button>
              );
            })}
          </div>
        </div>

        {log.length > 0 && (
          <div className="mt-7 rounded-xl border border-white/10 bg-white/[0.02] p-3">
            <div className="mb-1.5 text-[11px] uppercase tracking-wider text-white/35">
              onActivate
            </div>
            <ul className="space-y-1">
              {log.map((id, i) => (
                <li
                  key={`${id}-${i}`}
                  className="font-mono text-[12px] text-white"
                  style={{ opacity: 1 - i * 0.14 }}
                >
                  {id}
                </li>
              ))}
            </ul>
          </div>
        )}
      </div>
    </div>
  );
}
