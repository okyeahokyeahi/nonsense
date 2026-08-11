"use client";

/**
 * interaction-prompt.tsx
 * ---------------------------------------------------------------------------
 * Game interaction prompt with the glow-button treatment.
 *
 * Two ways to trigger the same action:
 *   - HOLD a key (default "E") until the meter fills
 *   - CLICK it with the mouse (instant by default)
 *
 * The hold is the interesting part: progress drives the button's own glow, so
 * the thing physically brightens the longer you hold it, instead of a progress
 * bar bolted on beside it. Releasing early decays back down rather than
 * snapping, so an aborted hold reads as "let go" instead of "broke".
 *
 * The layered radial-gradient glow/stroke construction is preserved exactly as
 * authored: Glow, Glow Hover, Stroke, Stroke Hover, then a 1px-inset black Fill
 * that turns the outer gradients into a hairline edge.
 *
 * Usage:
 *   <InteractionPrompt
 *     label="Review chart"
 *     hotkey="e"
 *     holdMs={650}
 *     inRange={playerNearDesk}
 *     onActivate={() => openChart()}
 *   />
 *
 * Only ONE prompt should own a given hotkey at a time - pass inRange={false}
 * (or disabled) to the others, exactly like proximity prompts in a 3D game.
 */

import * as React from "react";
import { ArrowRight, type LucideIcon } from "lucide-react";

export interface InteractionPromptProps
  extends Omit<React.ButtonHTMLAttributes<HTMLButtonElement>, "onClick"> {
  /** Text on the prompt. */
  label?: string;
  /** Key to hold. Case-insensitive. Pass null for click-only. */
  hotkey?: string | null;
  /** How long the key must be held, in ms. 0 = fire on tap. */
  holdMs?: number;
  /** Whether the prompt is available (player in range). Hidden when false. */
  inRange?: boolean;
  /** Fires once when a hold completes or the prompt is clicked. */
  onActivate?: () => void;
  /** Mouse behaviour: "instant" fires on click, "hold" makes the mouse hold too. */
  clickMode?: "instant" | "hold";
  /** Trailing icon. Defaults to an arrow that nudges on hover. */
  icon?: LucideIcon | null;
  /** Show the little keycap hint. */
  showKeyHint?: boolean;
  className?: string;
}

export function InteractionPrompt({
  label = "Inspect",
  hotkey = "e",
  holdMs = 650,
  inRange = true,
  onActivate,
  clickMode = "instant",
  icon: Icon = ArrowRight,
  showKeyHint = true,
  className,
  disabled,
  ...rest
}: InteractionPromptProps) {
  const [progress, setProgress] = React.useState(0); // 0..1
  const [holding, setHolding] = React.useState(false);
  const [justFired, setJustFired] = React.useState(false);

  const raf = React.useRef<number | null>(null);
  const startedAt = React.useRef<number | null>(null);
  const fired = React.useRef(false);
  const progressRef = React.useRef(0);

  const active = inRange && !disabled;

  const reducedMotion = React.useRef(false);
  React.useEffect(() => {
    reducedMotion.current =
      typeof window !== "undefined" &&
      window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
  }, []);

  const stopRaf = () => {
    if (raf.current != null) {
      cancelAnimationFrame(raf.current);
      raf.current = null;
    }
  };

  const setProg = (v: number) => {
    progressRef.current = v;
    setProgress(v);
  };

  const fire = React.useCallback(() => {
    if (fired.current) return;
    fired.current = true;
    setJustFired(true);
    onActivate?.();
    window.setTimeout(() => setJustFired(false), 420);
  }, [onActivate]);

  /** Ramp progress up while held; fire at 100%. */
  const beginHold = React.useCallback(() => {
    if (!active || holding) return;
    // No hold configured: behave like a tap.
    if (!holdMs) {
      fire();
      return;
    }
    fired.current = false;
    setHolding(true);
    startedAt.current = performance.now() - progressRef.current * holdMs;

    const tick = (now: number) => {
      const elapsed = now - (startedAt.current ?? now);
      const p = Math.min(1, elapsed / holdMs);
      setProg(p);
      if (p >= 1) {
        stopRaf();
        setHolding(false);
        fire();
        // Ease the meter back out so it doesn't just vanish.
        window.setTimeout(() => setProg(0), 180);
        return;
      }
      raf.current = requestAnimationFrame(tick);
    };
    stopRaf();
    raf.current = requestAnimationFrame(tick);
  }, [active, holding, holdMs, fire]);

  /** Released early: decay back to 0 instead of snapping. */
  const endHold = React.useCallback(() => {
    stopRaf();
    setHolding(false);
    if (fired.current) {
      setProg(0);
      return;
    }
    if (reducedMotion.current) {
      setProg(0);
      return;
    }
    const from = progressRef.current;
    if (from <= 0) return;
    const t0 = performance.now();
    const decayMs = Math.max(120, from * 260);
    const tick = (now: number) => {
      const k = Math.min(1, (now - t0) / decayMs);
      const v = from * (1 - k);
      setProg(v);
      if (k < 1) raf.current = requestAnimationFrame(tick);
      else stopRaf();
    };
    raf.current = requestAnimationFrame(tick);
  }, []);

  /* ------------------------------- keyboard ------------------------------- */
  React.useEffect(() => {
    if (!hotkey || !active) return;

    const isTyping = (t: EventTarget | null) => {
      const el = t as HTMLElement | null;
      return !!el && (el.tagName === "INPUT" || el.tagName === "TEXTAREA" || el.isContentEditable);
    };

    const down = (e: KeyboardEvent) => {
      if (e.repeat) return; // holding a key spams keydown; ignore the repeats
      if (isTyping(e.target)) return;
      if (e.key.toLowerCase() !== hotkey.toLowerCase()) return;
      e.preventDefault();
      beginHold();
    };
    const up = (e: KeyboardEvent) => {
      if (e.key.toLowerCase() !== hotkey.toLowerCase()) return;
      endHold();
    };

    window.addEventListener("keydown", down);
    window.addEventListener("keyup", up);
    // Losing focus mid-hold would otherwise leave it stuck filling.
    window.addEventListener("blur", endHold);
    return () => {
      window.removeEventListener("keydown", down);
      window.removeEventListener("keyup", up);
      window.removeEventListener("blur", endHold);
    };
  }, [hotkey, active, beginHold, endHold]);

  React.useEffect(() => stopRaf, []);

  /* -------------------------------- pointer ------------------------------- */
  const pointerDown = () => {
    if (!active) return;
    if (clickMode === "hold") beginHold();
  };
  const pointerUp = () => {
    if (!active) return;
    if (clickMode === "hold") endHold();
  };
  const click = () => {
    if (!active) return;
    if (clickMode === "instant") {
      fired.current = false;
      fire();
    }
  };

  if (!inRange) return null;

  // Hold progress drives the "hover" glow layers, so holding literally
  // brightens the button. Hover alone still lights it to full.
  const glowFromHold = progress;

  return (
    <button
      type="button"
      disabled={disabled}
      aria-label={hotkey ? `${label} (hold ${hotkey.toUpperCase()})` : label}
      aria-busy={holding || undefined}
      onPointerDown={pointerDown}
      onPointerUp={pointerUp}
      onPointerLeave={pointerUp}
      onClick={click}
      className={`group relative flex h-[50px] w-auto min-w-[180px] cursor-pointer items-center justify-center pl-6 pr-6 decoration-0 outline-none transition-transform active:scale-95 focus-visible:ring-2 focus-visible:ring-white/40 disabled:cursor-not-allowed disabled:opacity-40 ${
        className || ""
      }`}
      style={{ backgroundColor: "rgba(255, 255, 255, 0.05)", borderRadius: 8, border: "none" }}
      {...rest}
    >
      {/* Glow (resting) */}
      <div
        className="pointer-events-none absolute bottom-0 left-0 right-0 top-0 transition-opacity duration-[1200ms] ease-in-out group-hover:opacity-0"
        style={{
          background:
            "radial-gradient(15% 50% at 50% 100%, rgb(255, 255, 255) 0%, rgba(255, 255, 255, 0) 100%)",
          borderRadius: 8,
          filter: "blur(15px)",
          opacity: 1 - glowFromHold,
        }}
      />

      {/* Glow (hover / hold) */}
      <div
        className="pointer-events-none absolute bottom-0 left-0 right-0 top-0 transition-opacity duration-[1200ms] ease-in-out group-hover:opacity-100"
        style={{
          background:
            "radial-gradient(60.6% 50% at 50% 100%, rgb(255, 255, 255) 0%, rgba(255, 255, 255, 0) 100%)",
          borderRadius: 8,
          filter: "blur(18px)",
          opacity: glowFromHold,
        }}
      />

      {/* Stroke (resting) */}
      <div
        className="pointer-events-none absolute bottom-0 left-0 right-0 top-0 will-change-auto transition-opacity duration-[1200ms] ease-in-out group-hover:opacity-0"
        style={{
          background:
            "radial-gradient(10.7% 50% at 50% 100%, rgb(255, 255, 255) 0%, rgba(255, 255, 255, 0) 100%)",
          borderRadius: 8,
          opacity: 1 - glowFromHold,
        }}
      />

      {/* Stroke (hover / hold) */}
      <div
        className="pointer-events-none absolute bottom-0 left-0 right-0 top-0 will-change-auto transition-opacity duration-[1200ms] ease-in-out group-hover:opacity-100"
        style={{
          background:
            "radial-gradient(60.1% 50% at 50% 100%, rgb(255, 255, 255) 0%, rgba(255, 255, 255, 0) 100%)",
          borderRadius: 8,
          opacity: glowFromHold,
        }}
      />

      {/* Fill - 1px inset turns the gradients above into a hairline edge */}
      <div
        className="absolute bottom-[1px] left-[1px] right-[1px] top-[1px] overflow-hidden rounded-[7px]"
        style={{ backgroundColor: "rgb(0, 0, 0)", opacity: 1 }}
      >
        {/* hold meter, clipped inside the fill */}
        <div
          className="absolute inset-y-0 left-0"
          style={{
            width: `${progress * 100}%`,
            background:
              "linear-gradient(90deg, rgba(255,255,255,0.06) 0%, rgba(255,255,255,0.16) 100%)",
            transition: holding ? "none" : "width 120ms linear",
          }}
        />
        {/* leading edge of the meter */}
        {progress > 0.01 && progress < 1 && (
          <div
            className="absolute inset-y-0 w-[2px] bg-white/70"
            style={{ left: `calc(${progress * 100}% - 1px)`, filter: "blur(0.5px)" }}
          />
        )}
        {/* completion flash */}
        <div
          className="absolute inset-0 bg-white transition-opacity duration-300"
          style={{ opacity: justFired ? 0.14 : 0 }}
        />
      </div>

      {/* Content */}
      <div className="relative z-20 flex items-center justify-center gap-2 opacity-100">
        {showKeyHint && hotkey && (
          <kbd
            className="grid h-[22px] min-w-[22px] place-items-center rounded-[5px] border px-1 font-sans text-[11px] font-semibold uppercase leading-none transition-colors"
            style={{
              borderColor: holding ? "rgba(255,255,255,.55)" : "rgba(255,255,255,.28)",
              color: holding ? "#fff" : "rgba(255,255,255,.75)",
              backgroundColor: holding ? "rgba(255,255,255,.14)" : "rgba(255,255,255,.06)",
            }}
          >
            {hotkey}
          </kbd>
        )}

        <span
          className="m-0 p-0 font-sans text-[15px] font-medium tracking-wide text-white"
          style={{ WebkitFontSmoothing: "antialiased", textShadow: "0 1px 2px rgba(0,0,0,0.5)" }}
        >
          {label}
        </span>

        {Icon && (
          <Icon
            className="transition-transform duration-300 group-hover:translate-x-1"
            width={16}
            height={16}
            strokeWidth={2}
            style={{ transform: holding ? `translateX(${progress * 4}px)` : undefined }}
          />
        )}
      </div>
    </button>
  );
}

export default InteractionPrompt;
