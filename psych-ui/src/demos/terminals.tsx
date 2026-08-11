import * as React from "react";

import NurseStationMenu from "@/components/ui/nurse-station-menu";
import PsychiatristMenu from "@/components/ui/psychiatrist-menu";
import MedicalOfficerMenu from "@/components/ui/medical-officer-menu";
import PharmacistMenu from "@/components/ui/pharmacist-menu";
import TherapistMenu from "@/components/ui/therapist-menu";
import CaseManagerMenu from "@/components/ui/case-manager-menu";
import SecurityMenu from "@/components/ui/security-menu";

/**
 * Every role terminal in one place. The individual demos only ever mount one
 * component; this is the view that makes the SHARED geometry and the differing
 * authority legible side by side - same bar, same spacing, different accent and
 * a different set of things you are allowed to do.
 */

type RoleId =
  | "nurse"
  | "psychiatrist"
  | "medical"
  | "pharmacist"
  | "therapist"
  | "casemanager"
  | "security";

const ROLES: { id: RoleId; label: string; accent: string; axis: string }[] = [
  { id: "nurse", label: "Nurse", accent: "text-sky-400", axis: "Executes care, shift by shift" },
  { id: "psychiatrist", label: "Psychiatrist", accent: "text-violet-300", axis: "Decides clinically, authorises restriction" },
  { id: "medical", label: "Medical officer", accent: "text-indigo-300", axis: "The body nobody else is watching" },
  { id: "pharmacist", label: "Pharmacist", accent: "text-lime-300", axis: "Screens what the prescribers write" },
  { id: "therapist", label: "Therapist", accent: "text-fuchsia-300", axis: "Holds what is said in the room" },
  { id: "casemanager", label: "Case manager", accent: "text-pink-300", axis: "Works the exit, and the outside world" },
  { id: "security", label: "Security", accent: "text-slate-300", axis: "Force, and its record. No clinical access" },
];

export default function TerminalsDemo() {
  const [role, setRole] = React.useState<RoleId>("nurse");
  const [log, setLog] = React.useState<string[]>([]);

  const act = (id: string) => setLog((prev) => [id, ...prev].slice(0, 8));

  const current = ROLES.find((r) => r.id === role)!;

  return (
    <div className="mx-auto w-full max-w-5xl px-6 pb-16">
      <header className="py-6">
        <div className="mb-2 font-mono text-[11px] uppercase tracking-[0.16em] text-white/35">
          Role terminals
        </div>
        <h1 className="mb-2 text-[26px] font-semibold leading-tight tracking-[-0.02em]">
          Same bar. Different authority.
        </h1>
        <p className="max-w-[62ch] text-[14px] leading-relaxed text-white/50">
          Seven workstations sharing one geometry. What changes between them is the accent, the
          counts that demand action, and which rows carry a lock because another role owns them.
        </p>
      </header>

      {/* role picker */}
      <div className="mb-4 flex flex-wrap gap-1.5">
        {ROLES.map((r) => (
          <button
            key={r.id}
            type="button"
            onClick={() => setRole(r.id)}
            aria-pressed={role === r.id}
            className={`rounded-lg border px-3 py-1.5 text-[12.5px] transition-colors ${
              role === r.id
                ? "border-white/25 bg-white/[0.07] text-white"
                : "border-white/[0.08] text-white/50 hover:border-white/20 hover:text-white"
            }`}
          >
            <span className={role === r.id ? r.accent : ""}>{r.label}</span>
          </button>
        ))}
      </div>

      <div className="mb-3 text-[12.5px] text-white/40">
        <span className={current.accent}>{current.label}</span>
        <span className="mx-1.5 text-white/20">/</span>
        {current.axis}
      </div>

      {/* the terminal itself */}
      <div className="overflow-hidden rounded-xl border border-white/10">
        {role === "nurse" && (
          <NurseStationMenu
            nurse={{ name: "N. Okafor", ward: "Ward B", shift: "Day" }}
            counts={{ patients: 16, medsDue: 4, medsOverdue: 1, checksDue: 2, unreadOrders: 3 }}
            onAction={act}
          />
        )}
        {role === "psychiatrist" && (
          <PsychiatristMenu
            doctor={{ name: "Dr. Vance", unit: "Adult Acute", onCall: true }}
            counts={{
              caseload: 14,
              pendingReviews: 3,
              sessionsToday: 6,
              plansDue: 2,
              newReferrals: 2,
              cosignRequired: 1,
            }}
            onAction={act}
          />
        )}
        {role === "medical" && (
          <MedicalOfficerMenu
            doctor={{ name: "Dr. Halloran", grade: "Medical officer", onSite: true }}
            counts={{
              patients: 42,
              overdueMonitoring: 5,
              clozapineDue: 1,
              admissionChecksDue: 2,
              postRestraintChecks: 1,
              abnormalResults: 3,
              referralsOut: 4,
            }}
            onAction={act}
          />
        )}
        {role === "pharmacist" && (
          <PharmacistMenu
            pharmacist={{ name: "S. Adeyemi", scope: "Ward B / C", independent: true }}
            counts={{
              screening: 7,
              interactions: 2,
              cdDiscrepancy: 1,
              outOfStock: 3,
              ttoDue: 4,
              unlicensed: 1,
              expiring: 6,
            }}
            onAction={act}
          />
        )}
        {role === "therapist" && (
          <TherapistMenu
            therapist={{ name: "J. Lindqvist", modality: "CBT / DBT", caseloadFull: true }}
            counts={{
              clients: 11,
              sessionsToday: 4,
              undisclosedRisk: 1,
              newReferrals: 3,
              waiting: 9,
              missed: 2,
              goalsDue: 3,
            }}
            onAction={act}
          />
        )}
        {role === "casemanager" && (
          <CaseManagerMenu
            worker={{ name: "P. Okonjo", team: "Community links", caseloadFull: false }}
            counts={{
              clients: 19,
              delayedDischarges: 4,
              bedDaysLost: 112,
              awaitingFunding: 2,
              awaitingHousing: 3,
              tribunals: 1,
              newReferrals: 2,
            }}
            onAction={act}
          />
        )}
        {role === "security" && (
          <SecurityMenu
            officer={{ name: "R. Mbeki", post: "Ward B / Main", onResponseTeam: true }}
            counts={{
              activeIncident: 1,
              reportsOwing: 3,
              onWard: 22,
              escortsBooked: 2,
              doorsUnlocked: 1,
              missingPatients: 0,
              visitorsWaiting: 4,
            }}
            onAction={act}
          />
        )}
      </div>

      <p className="mt-4 text-[12.5px] leading-relaxed text-white/40">
        Hover a tab to open its panel. Rows with a lock are owned by another role &mdash; the
        psychiatrist authors the care plan the nurse can only read, and security is trusted with
        hands-on force while being permitted to read the least about anybody.
      </p>

      {log.length > 0 && (
        <div className="mt-6 rounded-xl border border-white/10 bg-white/[0.02] p-3">
          <div className="mb-1.5 text-[11px] uppercase tracking-wider text-white/35">onAction</div>
          <ul className="space-y-1">
            {log.map((id, i) => (
              <li
                key={`${id}-${i}`}
                className="font-mono text-[12px] text-white"
                style={{ opacity: 1 - i * 0.11 }}
              >
                {id}
              </li>
            ))}
          </ul>
        </div>
      )}
    </div>
  );
}
