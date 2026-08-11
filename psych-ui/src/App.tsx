import * as React from "react";

import KitSheet from "./demos/kit-sheet";
import PromptDemo from "./demos/prompt-demo";
import PatientDemo from "./demos/patient-demo";
import TerminalsDemo from "./demos/terminals";

/**
 * Shell for the kit. Each demo was authored as its own top-level `App`, so they
 * are mounted here as pages rather than merged - keeping them separable means a
 * new component can arrive with its own demo and slot straight in.
 */

type DemoId = "kit" | "terminals" | "prompt" | "patient";

const DEMOS: { id: DemoId; label: string; blurb: string; Component: React.ComponentType }[] = [
  {
    id: "kit",
    label: "Kit sheet",
    blurb: "Every button and state, frozen side by side",
    Component: KitSheet,
  },
  {
    id: "terminals",
    label: "Terminals",
    blurb: "All seven role workstations",
    Component: TerminalsDemo,
  },
  {
    id: "prompt",
    label: "Prompts",
    blurb: "Hold-to-confirm interaction prompts",
    Component: PromptDemo,
  },
  {
    id: "patient",
    label: "Patient menu",
    blurb: "Role-gated actions on a patient",
    Component: PatientDemo,
  },
];

const isDemoId = (v: string): v is DemoId => DEMOS.some((d) => d.id === v);

export default function App() {
  // Deep-link a page with #terminals, #prompt, etc. Handy for sharing a single
  // component with someone, and for screenshotting one page directly.
  const [demo, setDemo] = React.useState<DemoId>(() => {
    const h = typeof window !== "undefined" ? window.location.hash.slice(1) : "";
    return isDemoId(h) ? h : "kit";
  });

  React.useEffect(() => {
    const onHash = () => {
      const h = window.location.hash.slice(1);
      if (isDemoId(h)) setDemo(h);
    };
    window.addEventListener("hashchange", onHash);
    return () => window.removeEventListener("hashchange", onHash);
  }, []);

  const show = (id: DemoId) => {
    setDemo(id);
    window.location.hash = id;
  };

  const active = DEMOS.find((d) => d.id === demo)!;
  const Active = active.Component;

  return (
    <div className="min-h-screen bg-black text-white antialiased">
      <nav className="sticky top-0 z-50 border-b border-white/10 bg-black/85 backdrop-blur">
        <div className="mx-auto flex w-full max-w-5xl flex-wrap items-center gap-x-3 gap-y-2 px-6 py-2.5">
          <span className="mr-1 font-mono text-[11px] uppercase tracking-[0.16em] text-white/35">
            psych&nbsp;/&nbsp;ui
          </span>
          <div className="flex flex-wrap gap-1">
            {DEMOS.map((d) => (
              <button
                key={d.id}
                type="button"
                onClick={() => show(d.id)}
                aria-current={demo === d.id ? "page" : undefined}
                title={d.blurb}
                className={`rounded-full px-3 py-1 text-[12.5px] transition-colors ${
                  demo === d.id
                    ? "bg-white text-black"
                    : "text-white/50 hover:bg-white/10 hover:text-white"
                }`}
              >
                {d.label}
              </button>
            ))}
          </div>
          <span className="ml-auto hidden text-[12px] text-white/30 sm:block">{active.blurb}</span>
        </div>
      </nav>

      <Active />
    </div>
  );
}
