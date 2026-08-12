#!/usr/bin/env python3
"""Fidelity audit: every id / label / description / hint / column title in
each psych-ui TSX component must appear verbatim in its Luau port.

Run from the repo root:  python3 game/tests/audit.py
Exit code 0 = nothing missing.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TSX_DIR = ROOT / "psych-ui" / "components"
LUAU_DIR = ROOT / "game" / "src" / "client" / "Menus"

COMPONENTS = {
    "nurse-station-menu.tsx": "NurseStationMenu.luau",
    "psychiatrist-menu.tsx": "PsychiatristMenu.luau",
    "medical-officer-menu.tsx": "MedicalOfficerMenu.luau",
    "admin-slideout.tsx": "AdminSlideout.luau",
    "therapist-menu.tsx": "TherapistMenu.luau",
    "pharmacist-menu.tsx": "PharmacistMenu.luau",
    "case-manager-menu.tsx": "CaseManagerMenu.luau",
    "security-menu.tsx": "SecurityMenu.luau",
    "patient-action-menu.tsx": "PatientActionMenu.luau",
    "interaction-prompt.tsx": "InteractionPrompt.luau",
}

FIELD_PATTERNS = {
    "id": re.compile(r'\bid:\s*"([^"]+)"'),
    "label": re.compile(r'\blabel:\s*"([^"]+)"'),
    "description": re.compile(r'\bdescription:\s*"([^"]+)"'),
    "hint": re.compile(r'\bhint:\s*"([^"]+)"'),
    "title": re.compile(r'\btitle:\s*"([^"]+)"'),
}


def audit() -> int:
    grand_missing = 0
    rows = []
    for tsx_name, luau_name in COMPONENTS.items():
        tsx = (TSX_DIR / tsx_name).read_text(encoding="utf-8")
        luau_path = LUAU_DIR / luau_name
        if not luau_path.exists():
            rows.append((tsx_name, "MISSING PORT", "", ""))
            grand_missing += 1
            continue
        luau = luau_path.read_text(encoding="utf-8")

        found_total = 0
        missing = []
        for field, pattern in FIELD_PATTERNS.items():
            for value in pattern.findall(tsx):
                # the TSX escapes appear rarely; compare raw
                if value in luau:
                    found_total += 1
                else:
                    missing.append(f"{field}:{value}")
        rows.append((tsx_name, luau_name, found_total, missing))
        grand_missing += len(missing)

    print(f"{'component':34} {'port':26} {'found':>6} {'missing':>8}")
    print("-" * 80)
    for tsx_name, luau_name, found, missing in rows:
        n_missing = len(missing) if isinstance(missing, list) else "-"
        print(f"{tsx_name:34} {luau_name:26} {found:>6} {n_missing:>8}")
        if isinstance(missing, list):
            for m in missing:
                print(f"    MISSING  {m}")
    print("-" * 80)
    if grand_missing:
        print(f"AUDIT FAILED: {grand_missing} items missing")
        return 1
    print("AUDIT CLEAN: every id/label/description/hint/title crossed over")
    return 0


if __name__ == "__main__":
    sys.exit(audit())
