--!strict
--[[
	Tokens.luau
	---------------------------------------------------------------------------
	Single source of truth for the role and severity palettes.
	Direct port of psych-ui/tokens/roles.ts.

	The menu modules take their accent from here (unlike the web components,
	which hardcoded Tailwind classes so each file could be copied out alone -
	in one Rojo project a shared module is the right call). Use this for
	anything OUTSIDE the terminals too: HUD elements, minimap pins, staff
	portraits, save-game role icons.

	THE RULE THAT MAKES EIGHT ROLES POSSIBLE
	---------------------------------------------------------------------------
	A role accent and a severity colour never occupy the same slot:

	    role accent  ->  identity block, role subtitle, focus ring, capacity pill
	    severity     ->  count chips, toned entry icons, alert strips

	Because they never appear in the same position, two hues being near each
	other on the wheel never becomes an ambiguity on screen. Break that rule and
	the eight-role palette stops working - lime pharmacy starts reading as a
	"good" state, indigo medical starts reading as a severity.
]]

export type Role =
	"nurse"
	| "psychiatrist"
	| "medicalOfficer"
	| "administration"
	| "therapist"
	| "pharmacist"
	| "caseManager"
	| "security"

export type Severity = "neutral" | "good" | "warn" | "crit"

export type RoleToken = {
	-- Display name as it appears in the terminal identity block.
	label: string,
	-- The accent, as authored. `hue = nil` means achromatic by design.
	hex: string,
	color: Color3,
	hue: number?,
	-- Tailwind colour family the web components used, kept for reference.
	family: string,
	-- What the terminal is organised around. Not decoration - it drives content.
	axis: string,
	-- The counter that should make a player act before anything else.
	urgentCounter: string,
	-- The client module that implements this role.
	component: string,
}

local Tokens = {}

Tokens.ROLES = {
	nurse = {
		label = "Nurse Station",
		hex = "#38bdf8",
		color = Color3.fromHex("#38bdf8"),
		hue = 199,
		family = "sky",
		axis = "the shift - execute what others decided",
		urgentCounter = "medications overdue",
		component = "NurseStationMenu",
	},
	psychiatrist = {
		label = "Clinician",
		hex = "#c4b5fd",
		color = Color3.fromHex("#c4b5fd"),
		hue = 253,
		family = "violet",
		axis = "authority - decide clinically, author the plan",
		urgentCounter = "pending reviews",
		component = "PsychiatristMenu",
	},
	medicalOfficer = {
		label = "Medical",
		hex = "#818cf8",
		color = Color3.fromHex("#818cf8"),
		hue = 239,
		family = "indigo",
		-- Deliberately violet's sibling: both are doctors, both prescribe. You
		-- should read "a doctor's terminal" first and "which kind" second.
		axis = "the body - physical health nobody else watches",
		urgentCounter = "overdue monitoring",
		component = "MedicalOfficerMenu",
	},
	administration = {
		label = "Administration",
		hex = "#2dd4bf",
		color = Color3.fromHex("#2dd4bf"),
		hue = 173,
		family = "teal",
		axis = "the institution - budget, staffing, policy",
		urgentCounter = "incidents awaiting sign-off",
		component = "AdminSlideout",
	},
	therapist = {
		label = "Therapy",
		hex = "#e879f9",
		color = Color3.fromHex("#e879f9"),
		hue = 289,
		family = "fuchsia",
		axis = "disclosure - how far does this travel",
		urgentCounter = "undisclosed risk",
		component = "TherapistMenu",
	},
	pharmacist = {
		label = "Pharmacy",
		hex = "#a3e635",
		color = Color3.fromHex("#a3e635"),
		hue = 82,
		family = "lime",
		-- The green pharmacy cross is a free real-world anchor, and 82 degrees
		-- sits clear of both amber-warn (43) and emerald-good (160).
		axis = "the veto - clear, query or refuse",
		urgentCounter = "controlled drug register balance (must be zero)",
		component = "PharmacistMenu",
	},
	caseManager = {
		label = "Case management",
		hex = "#f472b6",
		color = Color3.fromHex("#f472b6"),
		hue = 330,
		family = "pink",
		axis = "the exit - blockers outside the building",
		urgentCounter = "delayed discharges, in bed-days",
		component = "CaseManagerMenu",
	},
	security = {
		label = "Security",
		hex = "#94a3b8",
		color = Color3.fromHex("#94a3b8"),
		hue = nil,
		family = "slate",
		-- The only role with no clinical function, so the only achromatic one.
		-- The absence of a hue is the statement.
		axis = "force, and its record",
		urgentCounter = "active incident",
		component = "SecurityMenu",
	},
} :: { [string]: RoleToken }

Tokens.SEVERITY = {
	neutral = { hex = "#a3a3a3", color = Color3.fromHex("#a3a3a3"), hue = nil, meaning = "just a number" },
	good = { hex = "#34d399", color = Color3.fromHex("#34d399"), hue = 160, meaning = "nothing outstanding" },
	warn = { hex = "#fbbf24", color = Color3.fromHex("#fbbf24"), hue = 43, meaning = "act this shift" },
	crit = { hex = "#f87171", color = Color3.fromHex("#f87171"), hue = 0, meaning = "act now" },
}

--[[
	Tag vocabularies. Each terminal invented the one its axis needed, so they are
	NOT interchangeable - a lock and a band make different claims:

	    lock   another role owns this; you may only read it
	    band   how far this information is permitted to travel  (therapy)
	    rung   position on an ordered force ladder               (security)
	    exit   which of three outcomes this is                   (pharmacy)
	    block  what is stopping this, outside your authority     (case mgmt)
	    drug   which prescription mandates this test             (medical)
]]
Tokens.TAG_VOCABULARY = {
	universal = { "readOnly (lock)", "weighty (triangle)" },
	therapist = { "session", "team", "ward" },
	security = { "rung 1-4", "nurse calls", "psych authorises", "your call" },
	pharmacist = { "clear", "query", "refuse", "stops psych" },
	caseManager = { "housing", "funding", "placement", "family", "court", "needs psych", "outside" },
	medicalOfficer = { "mandatory", "<drug name>" },
}

-- Role accent as Color3, for anything outside the terminals.
function Tokens.roleAccent(role: string): Color3
	return Tokens.ROLES[role].color
end

-- Severity as Color3.
function Tokens.severityColor(s: string): Color3
	return Tokens.SEVERITY[s].color
end

return Tokens
