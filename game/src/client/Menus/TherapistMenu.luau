--[[
	TherapistMenu.luau
	---------------------------------------------------------------------------
	Port of therapist-menu.tsx - the THERAPIST's terminal. Same station-bar
	geometry as the nurse and psychiatrist computers, because all three are
	workstations you walk up to and scan. Fourth accent: fuchsia.

	WHY THIS ROLE DOES NOT FIT THE LAYER CAKE
	---------------------------------------------------------------------------
	The other three roles stack by AUTHORITY - the nurse executes, the
	psychiatrist decides clinically, administration runs the institution.
	Each one sees the layers above it as read-only.

	The therapist has almost no ward authority at all:
	    prescribing        psychiatrist owns  ->  therapist must REQUEST
	    observation level  nursing owns       ->  therapist must REQUEST
	    legal status       psychiatrist owns  ->  therapist cannot touch
	    restraint          psychiatrist owns  ->  therapist not present
	    discharge          psychiatrist owns  ->  therapist not present

	Dropping a menu with five locks and no powers would be a boring terminal.
	So this role turns on a different axis entirely.

	THE AXIS IS DISCLOSURE, NOT AUTHORITY
	---------------------------------------------------------------------------
	The session room is the one place in the building where a patient says
	things they say nowhere else. The therapist is the only role holding
	material the rest of the ward cannot see. Every other terminal asks
	"what am I allowed to do?" - this one asks "what leaves this room?"

	So entries carry a CONFIDENTIALITY BAND instead of a lock:
	    session   stays between you and the patient
	    team      visible to the MDT
	    ward      everyone on shift can read it

	A lock means another role owns the thing. A band means this is how far
	the thing travels. They are different claims and they render differently:
	the lock stays the composed white marker, the band is a squared mono
	stamp - deliberately NOT a pill and NOT the same shape as a count chip,
	because it is a claim about reach, not a number.

	The number that matters here is UNDISCLOSED RISK - things said in session
	that the ward does not know yet. It is the therapist's equivalent of the
	nurse's "meds overdue": the count that should make you act before
	anything else, and the only count in the game that gets worse by being
	ignored quietly rather than loudly.

	mount(props): parent, therapist { name, modality, caseloadFull }, counts,
	onAction(dottedId). Returns the Terminal handle { destroy, ... }.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)
local Theme = UI.Theme

local M = {}

-- Bands are the mono squared stamps, not the rounded count chips - a claim
-- about reach, not a number.
local BAND = { mono = true, radius = 3 }

-- The confidentiality band. session wears the therapist's own fuchsia
-- (fuchsia-800/70, -950/50, -300 - Theme does not name these); team is the
-- washed white treatment; ward is the Theme warn hues at band alphas,
-- because information reaching the whole shift is the loud end of the axis.
local CONF_BANDS = {
	session = {
		border = Color3.fromHex("#86198f"),
		borderT = 0.3,
		bg = Color3.fromHex("#4a044e"),
		bgT = 0.5,
		text = Color3.fromHex("#f0abfc"),
		textT = 0,
	},
	team = {
		border = Theme.WHITE,
		borderT = Theme.whiteT(15),
		bg = Theme.WHITE,
		bgT = 0.96,
		text = Theme.WHITE,
		textT = Theme.whiteT(55),
	},
	ward = {
		border = Theme.toneChip.warn.border,
		borderT = 0.3,
		bg = Theme.toneChip.warn.bg,
		bgT = 0.6,
		text = Theme.toneChip.warn.text,
		textT = 0.1,
	},
}

-- An omitted count means NO chip, never a "0".
local function n(v)
	return v ~= nil and tostring(v) or nil
end

------------------------------------------------------------- menu content ----

local function buildNav(c)
	return {
		{
			id = "caseload",
			label = "Caseload",
			badge = n(c.clients),
			columns = {
				{
					title = "My clients",
					entries = {
						{
							id = "caseload.list",
							label = "Active clients",
							description = "Everyone you are currently seeing",
							icon = "Users",
							badge = n(c.clients),
						},
						{
							id = "caseload.today",
							label = "Today's sessions",
							description = "Your appointments this shift",
							icon = "CalendarClock",
							badge = n(c.sessionsToday),
						},
						{
							id = "caseload.missed",
							label = "Missed sessions",
							description = "Did not attend - often the first sign",
							icon = "CalendarX",
							badge = n(c.missed),
							tone = "warn",
						},
					},
				},
				{
					title = "Intake",
					entries = {
						{
							id = "caseload.referrals",
							label = "New referrals",
							description = "Sent to you, awaiting first contact",
							icon = "Inbox",
							badge = n(c.newReferrals),
							tone = "warn",
						},
						{
							id = "caseload.waiting",
							label = "Waiting list",
							description = "Accepted, not yet allocated a slot",
							icon = "Hourglass",
							badge = n(c.waiting),
						},
						{
							id = "caseload.close",
							label = "Close a case",
							description = "End therapy and write the summary",
							icon = "FileText",
							conf = "team",
						},
					},
				},
				{
					title = "From the ward",
					entries = {
						{
							id = "caseload.obs",
							label = "Observation level",
							description = "Set by nursing - affects where you can meet",
							icon = "Eye",
							readOnly = true,
						},
						{
							id = "caseload.meds",
							label = "Current medication",
							description = "Prescribed by psychiatry - affects engagement",
							icon = "Pill",
							readOnly = true,
						},
						{
							id = "caseload.incidents",
							label = "Ward incidents",
							description = "What happened between your sessions",
							icon = "AlertTriangle",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "session",
			label = "Session",
			badge = n(c.sessionsToday),
			columns = {
				{
					title = "Run one",
					entries = {
						{
							id = "session.individual",
							label = "Individual session",
							description = "One to one, in a therapy room",
							icon = "MessageSquare",
							conf = "session",
						},
						{
							id = "session.group",
							label = "Group session",
							description = "Several clients, one facilitator",
							icon = "MessagesSquare",
							conf = "team",
						},
						{
							id = "session.family",
							label = "Family session",
							description = "Relatives present - needs consent first",
							icon = "Users",
							conf = "team",
							weighty = true,
						},
						{
							id = "session.unscheduled",
							label = "Unscheduled contact",
							description = "They asked for you, or you were called",
							icon = "Sparkles",
							conf = "session",
						},
					},
				},
				{
					title = "Record it",
					entries = {
						{
							id = "session.note",
							label = "Session note",
							description = "What was worked on, in your own words",
							icon = "NotebookPen",
							conf = "session",
						},
						{
							id = "session.summary",
							label = "Shareable summary",
							description = "The version the ward is allowed to read",
							icon = "FileText",
							conf = "ward",
						},
						{
							id = "session.dna",
							label = "Log non-attendance",
							description = "Record the miss and whether you chased it",
							icon = "CalendarX",
							conf = "team",
						},
					},
				},
			},
		},

		{
			id = "programme",
			label = "Programme",
			columns = {
				{
					title = "Structured therapy",
					entries = {
						{
							id = "programme.cbt",
							label = "CBT module",
							description = "Thought records, behavioural experiments",
							icon = "Brain",
						},
						{
							id = "programme.dbt",
							label = "DBT skills",
							description = "Distress tolerance, emotion regulation",
							icon = "Target",
						},
						{
							id = "programme.psychoed",
							label = "Psychoeducation",
							description = "Teach the illness and its management",
							icon = "BookOpen",
						},
					},
				},
				{
					title = "Ward activity",
					entries = {
						{
							id = "programme.groups",
							label = "Group timetable",
							description = "What runs, when, and who facilitates",
							icon = "CalendarClock",
						},
						{
							id = "programme.creative",
							label = "Creative therapy",
							description = "Art, music, movement sessions",
							icon = "Palette",
						},
						{
							id = "programme.attendance",
							label = "Engagement rates",
							description = "Who turns up, and to what",
							icon = "TrendingUp",
						},
					},
				},
			},
		},

		{
			id = "goals",
			label = "Goals",
			badge = n(c.goalsDue),
			tone = (c.goalsDue or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Direction",
					entries = {
						{
							id = "goals.set",
							label = "Set therapeutic goals",
							description = "Agreed with the client, not imposed",
							icon = "Target",
							conf = "team",
						},
						{
							id = "goals.review",
							label = "Progress review",
							description = "Are the goals still the right goals",
							icon = "Activity",
							badge = n(c.goalsDue),
							tone = (c.goalsDue or 0) > 0 and "warn" or nil,
							conf = "team",
						},
					},
				},
				{
					title = "Measure it",
					entries = {
						{
							id = "goals.outcomes",
							label = "Outcome measures",
							description = "PHQ-9, GAD-7, CORE-10 scores over time",
							icon = "TrendingUp",
							conf = "team",
						},
						{
							id = "goals.formulation",
							label = "Psychological formulation",
							description = "How you understand what is happening",
							icon = "ClipboardList",
							conf = "team",
						},
						{
							id = "goals.plan",
							label = "Care plan",
							description = "Authored by psychiatry - you contribute",
							icon = "FileText",
							readOnly = true,
						},
					},
				},
			},
		},

		-- The distinctive section. Nothing else in the game has this shape.
		{
			id = "disclose",
			label = "Disclose",
			badge = n(c.undisclosedRisk),
			tone = (c.undisclosedRisk or 0) > 0 and "crit" or nil,
			columns = {
				{
					title = "Held in session",
					entries = {
						{
							id = "disclose.pending",
							label = "Undisclosed risk",
							description = "Said to you, the ward does not know yet",
							icon = "ShieldAlert",
							badge = n(c.undisclosedRisk),
							tone = "crit",
							conf = "session",
						},
						{
							id = "disclose.keep",
							label = "Keep in session",
							description = "Judge it clinically safe to hold - logged",
							icon = "Lock",
							conf = "session",
							weighty = true,
						},
					},
				},
				{
					title = "Let it travel",
					entries = {
						{
							id = "disclose.team",
							label = "Raise with the team",
							description = "Bring it to the MDT, not the whole ward",
							icon = "Users",
							conf = "team",
						},
						{
							id = "disclose.ward",
							label = "Tell the ward now",
							description = "Nursing acts on it this shift",
							icon = "AlertTriangle",
							conf = "ward",
							tone = "warn",
							weighty = true,
						},
						{
							id = "disclose.duty",
							label = "Duty to warn",
							description = "A named person is at risk - breaks confidence",
							icon = "TriangleAlert",
							conf = "ward",
							tone = "crit",
							weighty = true,
						},
						{
							id = "disclose.safeguard",
							label = "Safeguarding referral",
							description = "Goes outside the building, permanently",
							icon = "ShieldAlert",
							conf = "ward",
							tone = "crit",
							weighty = true,
						},
					},
				},
			},
		},

		{
			id = "requests",
			label = "Requests",
			columns = {
				{
					title = "Ask another role",
					entries = {
						{
							id = "requests.medreview",
							label = "Request medication review",
							description = "You cannot prescribe - psychiatry decides",
							icon = "Pill",
						},
						{
							id = "requests.obs",
							label = "Request observation change",
							description = "Nursing decides - say what you saw",
							icon = "Eye",
						},
						{
							id = "requests.psychiatry",
							label = "Refer to psychiatry",
							description = "This needs a clinical decision, not therapy",
							icon = "Brain",
						},
					},
				},
				{
					title = "Practicalities",
					entries = {
						{
							id = "requests.room",
							label = "Book a therapy room",
							description = "Quiet, private, and actually available",
							icon = "CalendarClock",
						},
						{
							id = "requests.supervision",
							label = "Clinical supervision",
							description = "Take a hard case to your supervisor",
							icon = "MessagesSquare",
							conf = "team",
						},
					},
				},
			},
		},
	}
end

-- Render the disclosure axis: `conf` becomes its band stamp on the label
-- line. Bands, not locks - reach, not ownership.
local function renderBands(nav)
	for _, item in ipairs(nav) do
		for _, col in ipairs(item.columns or {}) do
			for _, entry in ipairs(col.entries) do
				if entry.conf then
					entry.pills = { { text = entry.conf, style = CONF_BANDS[entry.conf], opts = BAND } }
				end
			end
		end
	end
	return nav
end

------------------------------------------------------------------- module ----

function M.mount(props)
	props = props or {}
	local therapist = props.therapist or {}

	local pills = {}
	if therapist.modality then
		-- Which modalities this therapist is trained in - the unit badge.
		table.insert(pills, { text = therapist.modality })
	end
	if therapist.caseloadFull then
		-- At capacity: the bar says so, because it gates accepting referrals.
		table.insert(pills, { text = "at capacity", style = "warn" })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "TherapistMenu",
		accent = Tokens.ROLES.therapist.color,
		identity = { icon = "MessageSquare", title = Tokens.ROLES.therapist.label, pills = pills },
		signedIn = {
			name = therapist.name or "Therapist",
			subtitle = "Psychological therapies",
			icon = "Brain",
		},
		nav = renderBands(buildNav(props.counts or {})),
		onAction = props.onAction,
	})
end

-- The values the demo scene uses (the web usage example).
function M.demo()
	return {
		therapist = { name = "J. Aldridge", modality = "CBT / DBT", caseloadFull = false },
		counts = { undisclosedRisk = 2, sessionsToday = 5, clients = 11 },
	}
end

return M
