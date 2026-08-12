--[[
	PsychiatristMenu.luau
	---------------------------------------------------------------------------
	Port of psychiatrist-menu.tsx - terminal menu for the PSYCHIATRIST. Same
	station-bar shape as the nurse computer, deliberately: both are clinical
	workstations you walk up to and scan. The difference is authority, not
	layout.

	THE INVERSION - this is the whole idea
	---------------------------------------------------------------------------
	Every row the NURSE menu shows with a lock is editable here:
	    care plans        nurse: view only    ->  psychiatrist: authors them
	    medication orders nurse: administers  ->  psychiatrist: prescribes them
	    diagnosis         nurse: not present  ->  psychiatrist: owns it

	And the reverse holds, which keeps this from being "nurse menu plus
	powers" - the locks literally swap sides of the bar:
	    observation checks nurse: records     ->  psychiatrist: reads them
	    vitals             nurse: records     ->  psychiatrist: reads them
	    facility policy    admin: owns        ->  psychiatrist: not present
	    budget / staffing  admin: owns        ->  psychiatrist: not present

	So three roles sit in a layer cake: the nurse executes, the psychiatrist
	decides clinically, administration runs the institution. Each sees the
	layers it does not own as read-only, or not at all.

	The number that matters here is PENDING REVIEWS - nurses paging you. It is
	the psychiatrist's equivalent of the nurse's "meds overdue": the count
	that should make you act before anything else.

	mount(props):
	    parent, onAction(dottedId),
	    doctor = { name?, unit?, onCall? }
	    counts = { caseload?, pendingReviews?, sessionsToday?, plansDue?,
	               newReferrals?, cosignRequired? }
	returns the Terminal handle { root, overlay, openTab, closeAll, isOpen,
	panelFor, destroy }
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)

local PsychiatristMenu = {}

-- js `x != null ? String(x) : undefined` - an omitted count means NO chip.
local function n(v)
	return v ~= nil and tostring(v) or nil
end

local function buildNav(c)
	return {
		{
			id = "caseload",
			label = "Caseload",
			badge = n(c.caseload),
			columns = {
				{
					title = "My patients",
					entries = {
						{
							id = "caseload.list",
							label = "Full caseload",
							description = "Everyone under your care",
							icon = "Users",
							badge = n(c.caseload),
						},
						{
							id = "caseload.today",
							label = "Today's sessions",
							description = "Scheduled appointments",
							icon = "CalendarClock",
							badge = n(c.sessionsToday),
						},
						{
							id = "caseload.referrals",
							label = "New referrals",
							description = "Awaiting first assessment",
							icon = "Inbox",
							badge = n(c.newReferrals),
							tone = "warn",
						},
					},
				},
				{
					title = "Clinical picture",
					entries = {
						{
							id = "caseload.deteriorating",
							label = "Deteriorating",
							description = "Trending worse since last review",
							icon = "TriangleAlert",
							badge = "2",
							tone = "crit",
						},
						{
							id = "caseload.stable",
							label = "Stable",
							description = "Responding to current plan",
							icon = "Activity",
							badge = "9",
							tone = "good",
						},
						{
							id = "caseload.longstay",
							label = "Long stay review",
							description = "Admitted over 90 days",
							icon = "CalendarClock",
							badge = "3",
						},
					},
				},
				{
					-- the inversion's far side: nursing records these, this
					-- terminal only reads them
					title = "From the ward",
					entries = {
						{
							id = "caseload.observations",
							label = "Nursing observations",
							description = "Checks and behaviour logs",
							icon = "Eye",
							readOnly = true,
						},
						{
							id = "caseload.vitals",
							label = "Vital signs",
							description = "Recorded by nursing staff",
							icon = "HeartPulse",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "assess",
			label = "Assessment",
			columns = {
				{
					title = "Examine",
					entries = {
						{
							id = "assess.mse",
							label = "Mental state exam",
							description = "Appearance, mood, thought, insight",
							icon = "BrainCircuit",
						},
						{
							id = "assess.risk",
							label = "Risk assessment",
							description = "Self-harm, harm to others, absconding",
							icon = "ShieldAlert",
							tone = "warn",
						},
						{
							id = "assess.capacity",
							label = "Capacity assessment",
							description = "Ability to consent to treatment",
							icon = "Scale",
							weighty = true,
						},
					},
				},
				{
					title = "Conclude",
					entries = {
						{
							id = "assess.diagnosis",
							label = "Diagnosis",
							description = "Set or revise the working diagnosis",
							icon = "Stethoscope",
						},
						{
							id = "assess.formulation",
							label = "Formulation",
							description = "How you understand this presentation",
							icon = "NotebookPen",
						},
						{
							id = "assess.note",
							label = "Clinical note",
							description = "Your own record of the encounter",
							icon = "FileText",
						},
					},
				},
			},
		},

		{
			id = "prescribe",
			label = "Prescribe",
			badge = (c.cosignRequired ~= nil and c.cosignRequired > 0) and tostring(c.cosignRequired) or nil,
			tone = (c.cosignRequired or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Orders",
					entries = {
						{
							id = "prescribe.new",
							label = "New prescription",
							description = "Nursing staff will administer it",
							icon = "Pill",
						},
						{
							id = "prescribe.active",
							label = "Active medications",
							description = "Everything currently ordered",
							icon = "ClipboardList",
						},
						{
							id = "prescribe.change",
							label = "Adjust or taper",
							description = "Change dose, or plan a withdrawal",
							icon = "Activity",
						},
						{
							id = "prescribe.stop",
							label = "Discontinue",
							description = "Stop an order and say why",
							icon = "LogOut",
						},
					},
				},
				{
					title = "Protocols",
					entries = {
						{
							id = "prescribe.prn",
							label = "PRN protocol",
							description = "What nurses may give without asking",
							icon = "FileSignature",
						},
						{
							id = "prescribe.rapid",
							label = "Rapid tranquillisation",
							description = "Emergency sedation limits",
							icon = "ShieldAlert",
							tone = "crit",
							weighty = true,
						},
					},
				},
				{
					title = "Safety",
					entries = {
						{
							id = "prescribe.interactions",
							label = "Interaction check",
							description = "Screen against current orders",
							icon = "AlertTriangle",
							badge = "1",
							tone = "crit",
						},
						{
							id = "prescribe.cosign",
							label = "Awaiting co-signature",
							description = "Controlled scripts needing a second doctor",
							icon = "FileSignature",
							badge = n(c.cosignRequired),
							tone = "warn",
						},
					},
				},
			},
		},

		{
			id = "plans",
			label = "Care Plans",
			badge = (c.plansDue ~= nil and c.plansDue > 0) and tostring(c.plansDue) or nil,
			tone = (c.plansDue or 0) > 0 and "warn" or nil,
			columns = {
				{
					-- what the nurse menu locks, this column authors
					title = "Author",
					entries = {
						{
							id = "plans.write",
							label = "Write care plan",
							description = "The plan nursing staff follow",
							icon = "NotebookPen",
						},
						{
							id = "plans.goals",
							label = "Treatment goals",
							description = "What good looks like for this patient",
							icon = "Activity",
						},
						{
							id = "plans.therapy",
							label = "Allocate therapy",
							description = "Assign to a therapist and modality",
							icon = "Users",
						},
					},
				},
				{
					title = "Maintain",
					entries = {
						{
							id = "plans.due",
							label = "Reviews due",
							description = "Plans past their review date",
							icon = "CalendarClock",
							badge = n(c.plansDue),
							tone = "warn",
						},
						{
							id = "plans.observation",
							label = "Set observation level",
							description = "General, 15-minute, or 1:1",
							icon = "Eye",
						},
					},
				},
			},
		},

		{
			id = "authorise",
			label = "Authorise",
			columns = {
				{
					title = "Restrictive practice",
					entries = {
						{
							id = "auth.restraint",
							label = "Approve restraint",
							description = "Reviewed, time-limited, recorded",
							icon = "ShieldAlert",
							tone = "crit",
							weighty = true,
						},
						{
							id = "auth.seclusion",
							label = "Authorise seclusion",
							description = "Requires review at fixed intervals",
							icon = "Lock",
							tone = "crit",
							weighty = true,
						},
						{
							id = "auth.hold",
							label = "Involuntary hold",
							description = "Detain for treatment - legal weight",
							icon = "Gavel",
							tone = "crit",
							weighty = true,
						},
					},
				},
				{
					title = "Movement",
					entries = {
						{
							id = "auth.leave",
							label = "Grant leave",
							description = "Escorted or unescorted pass",
							icon = "LogOut",
						},
						{
							id = "auth.transfer",
							label = "Transfer ward",
							description = "Move to a different level of care",
							icon = "Users",
						},
						{
							id = "auth.discharge",
							label = "Authorise discharge",
							description = "With follow-up arrangements",
							icon = "FileSignature",
							weighty = true,
						},
					},
				},
			},
		},

		{
			id = "requests",
			label = "Requests",
			badge = (c.pendingReviews ~= nil and c.pendingReviews > 0) and tostring(c.pendingReviews) or nil,
			tone = (c.pendingReviews or 0) > 0 and "crit" or "good",
			columns = {
				{
					title = "From nursing",
					entries = {
						{
							id = "requests.pages",
							label = "Urgent reviews",
							description = "Nurses have paged you",
							icon = "Inbox",
							badge = n(c.pendingReviews),
							tone = "crit",
						},
						{
							id = "requests.planchange",
							label = "Plan change requests",
							description = "Nursing asking you to revise a plan",
							icon = "NotebookPen",
							badge = "2",
							tone = "warn",
						},
						{
							id = "requests.incidents",
							label = "Incident reports",
							description = "Filed on the ward, for your review",
							icon = "AlertTriangle",
							readOnly = true,
						},
					},
				},
				{
					title = "Colleagues",
					entries = {
						{
							id = "requests.secondopinion",
							label = "Request second opinion",
							description = "Ask another psychiatrist to review",
							icon = "Stethoscope",
						},
						{
							id = "requests.mdt",
							label = "Refer to MDT",
							description = "Take it to the team meeting",
							icon = "Users",
						},
						{
							id = "requests.handover",
							label = "On-call handover",
							description = "Hand your caseload to the next doctor",
							icon = "LogOut",
						},
					},
				},
			},
		},
	}
end

function PsychiatristMenu.mount(props)
	props = props or {}
	local doctor = props.doctor or {}

	local pills = {}
	if doctor.unit then
		table.insert(pills, { text = doctor.unit })
	end
	if doctor.onCall then
		-- violet on violet: the accent-family pill, {doctor.onCall && ...}
		table.insert(pills, { text = "on call", style = "accent" })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "PsychiatristMenu",
		accent = Tokens.ROLES.psychiatrist.color,
		identity = { icon = "BrainCircuit", title = "Clinician", pills = pills },
		signedIn = {
			name = doctor.name or "Psychiatrist",
			subtitle = "Consultant",
			icon = "Stethoscope",
		},
		nav = buildNav(props.counts or {}),
		onAction = props.onAction,
	})
end

-- The web usage example's data.
function PsychiatristMenu.demo()
	return {
		doctor = { name = "Dr. Vance", unit = "Adult Acute", onCall = true },
		counts = {
			caseload = 12,
			pendingReviews = 3,
			sessionsToday = 6,
			plansDue = 2,
			newReferrals = 2,
			cosignRequired = 1,
		},
	}
end

return PsychiatristMenu
