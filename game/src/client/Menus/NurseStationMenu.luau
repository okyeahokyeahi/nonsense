--[[
	NurseStationMenu.luau
	---------------------------------------------------------------------------
	Port of nurse-station-menu.tsx - top nav for the NURSE COMPUTERS.

	Deliberately a horizontal station bar rather than the administrator's
	slide-out panel: a nurse computer is a fixed workstation you walk up to
	and scan, so the menu sits permanently at the top with live counts visible
	without a click. The administrator's menu hides itself because it overlays
	gameplay; this one IS the screen furniture.

	SCOPE - what a nurse can and cannot do
	---------------------------------------------------------------------------
	Nurses execute care; they do not run the institution. So compared to the
	administration menu this DROPS entirely:
	    - hiring, rosters, staff morale, training assignment  (management)
	    - budget, payroll, billing, insurance, funding        (finance)
	    - admission approval, discharge authorisation         (clinical authority)
	    - compliance inspections, facility policy             (administration)
	    - institution-wide reports and analytics              (administration)
	and ADDS the bedside work an administrator never touches: medication
	rounds, observation checks, progress notes, shift handover.

	Care plans appear read-only on purpose - a nurse follows the plan and can
	request a change, but authoring it belongs to the psychiatrist. The count
	that should make you act before anything else is MEDS OVERDUE.

	Identity always comes from props: the demo scene swaps props.nurse and
	props.counts per building floor (Floors.luau), so the terminal you get is
	the one for the ward you are physically standing on. Nothing in here may
	hardcode a nurse.

	mount(props):
	    parent, onAction(dottedId),
	    nurse  = { name?, ward?, shift? }
	    counts = { medsDue?, medsOverdue?, checksDue?, unreadOrders?, patients? }
	returns the Terminal handle { root, overlay, openTab, closeAll, isOpen,
	panelFor, destroy }
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)

local NurseStationMenu = {}

-- js `x != null ? String(x) : undefined` - an omitted count means NO chip.
local function n(v)
	return v ~= nil and tostring(v) or nil
end

local function buildNav(c)
	local medsTotal = (c.medsDue or 0) + (c.medsOverdue or 0)

	return {
		{
			id = "patients",
			label = "My Patients",
			badge = n(c.patients),
			columns = {
				{
					title = "Assigned to me",
					entries = {
						{
							id = "patients.list",
							label = "Patient list",
							description = "Everyone on your ward this shift",
							icon = "Users",
							badge = n(c.patients),
						},
						{
							id = "patients.bedboard",
							label = "Bed board",
							description = "Who is in which room right now",
							icon = "BedDouble",
						},
						{
							id = "patients.newarrivals",
							label = "New arrivals",
							description = "Admitted since your last shift",
							icon = "ClipboardList",
							badge = "2",
						},
					},
				},
				{
					title = "Watch list",
					entries = {
						{
							id = "patients.risk.high",
							label = "High risk",
							description = "Needs eyes on, escalate early",
							icon = "AlertTriangle",
							badge = "3",
							tone = "crit",
						},
						{
							id = "patients.risk.observation",
							label = "On observation",
							description = "15-minute and 1:1 checks",
							icon = "Eye",
							badge = "5",
							tone = "warn",
						},
						{
							id = "patients.allergies",
							label = "Allergies & alerts",
							description = "Check before any medication",
							icon = "Siren",
						},
					},
				},
				{
					title = "Reference",
					entries = {
						{
							id = "patients.careplan",
							label = "Care plans",
							description = "Set by the psychiatrist - view only",
							icon = "Stethoscope",
							readOnly = true,
						},
						{
							id = "patients.history",
							label = "Patient history",
							description = "Past admissions and notes",
							icon = "FileText",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "meds",
			label = "Medications",
			badge = medsTotal > 0 and tostring(medsTotal) or nil,
			tone = (c.medsOverdue or 0) > 0 and "crit" or medsTotal > 0 and "warn" or "good",
			columns = {
				{
					title = "This round",
					entries = {
						{
							id = "meds.due",
							label = "Due now",
							description = "Scheduled doses for this hour",
							icon = "Pill",
							badge = n(c.medsDue),
							tone = "warn",
						},
						{
							id = "meds.overdue",
							label = "Overdue",
							description = "Missed the window - action needed",
							icon = "AlertTriangle",
							badge = n(c.medsOverdue),
							tone = "crit",
						},
						{
							id = "meds.administer",
							label = "Record administration",
							description = "Sign off a dose you have given",
							icon = "ClipboardCheck",
						},
					},
				},
				{
					title = "As needed",
					entries = {
						{
							id = "meds.prn",
							label = "PRN request",
							description = "Give an as-needed dose within protocol",
							icon = "Pill",
						},
						{
							id = "meds.refused",
							label = "Log refusal",
							description = "Patient declined - record and notify",
							icon = "FileText",
						},
					},
				},
				{
					title = "Controlled",
					entries = {
						{
							id = "meds.controlled",
							label = "Controlled register",
							description = "Two-nurse count and signature",
							icon = "Lock",
						},
						{
							id = "meds.orders",
							label = "New orders",
							description = "Prescriptions since last shift",
							icon = "NotebookPen",
							badge = n(c.unreadOrders),
							tone = "warn",
						},
					},
				},
			},
		},

		{
			id = "obs",
			label = "Observations",
			badge = (c.checksDue ~= nil and c.checksDue > 0) and tostring(c.checksDue) or nil,
			tone = (c.checksDue or 0) > 0 and "warn" or "good",
			columns = {
				{
					title = "Checks",
					entries = {
						{
							id = "obs.due",
							label = "Checks due",
							description = "Observation rounds waiting on you",
							icon = "Eye",
							badge = n(c.checksDue),
							tone = "warn",
						},
						{
							id = "obs.record",
							label = "Record a check",
							description = "Location, behaviour, time-stamped",
							icon = "ClipboardCheck",
						},
						{
							id = "obs.oneToOne",
							label = "1:1 observation",
							description = "Continuous watch assignments",
							icon = "Users",
						},
					},
				},
				{
					title = "Clinical",
					entries = {
						{
							id = "obs.vitals",
							label = "Vital signs",
							description = "BP, pulse, temperature, weight",
							icon = "HeartPulse",
						},
						{
							id = "obs.mood",
							label = "Mood & mental state",
							description = "Structured shift assessment",
							icon = "Activity",
						},
						{
							id = "obs.sleep",
							label = "Sleep & meals",
							description = "Overnight and intake record",
							icon = "ClipboardList",
						},
					},
				},
			},
		},

		{
			id = "notes",
			label = "Notes",
			columns = {
				{
					title = "Write",
					entries = {
						{
							id = "notes.progress",
							label = "Progress note",
							description = "What happened on your shift",
							icon = "NotebookPen",
						},
						{
							id = "notes.interaction",
							label = "Patient interaction",
							description = "Log a conversation or intervention",
							icon = "FileText",
						},
					},
				},
				{
					title = "Read",
					entries = {
						{
							id = "notes.recent",
							label = "Recent notes",
							description = "Last 24 hours across the ward",
							icon = "ClipboardList",
							readOnly = true,
						},
						{
							id = "notes.doctor",
							label = "Psychiatrist notes",
							description = "Reviews and order rationale",
							icon = "Stethoscope",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "handover",
			label = "Handover",
			columns = {
				{
					title = "Shift",
					entries = {
						{
							id = "handover.receive",
							label = "Receive handover",
							description = "Take over from the outgoing nurse",
							icon = "Repeat",
						},
						{
							id = "handover.give",
							label = "Give handover",
							description = "Summarise and hand off your patients",
							icon = "LogOut",
						},
						{
							id = "handover.summary",
							label = "Shift summary",
							description = "Everything logged this shift",
							icon = "FileText",
						},
					},
				},
				{
					title = "Escalate",
					entries = {
						{
							id = "escalate.psychiatrist",
							label = "Page psychiatrist",
							description = "Request an urgent review",
							icon = "Siren",
							tone = "crit",
						},
						{
							id = "escalate.incident",
							label = "Report incident",
							description = "Restraint, injury, or elopement",
							icon = "AlertTriangle",
							tone = "warn",
						},
						{
							id = "escalate.supplies",
							label = "Request supplies",
							description = "Ask the ward office to restock",
							icon = "ClipboardList",
						},
					},
				},
			},
		},
	}
end

function NurseStationMenu.mount(props)
	props = props or {}
	local nurse = props.nurse or {}

	-- ward pill only when the floor supplies one, exactly like the web's
	-- {nurse.ward && ...}
	local pills = {}
	if nurse.ward then
		table.insert(pills, { text = nurse.ward })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "NurseStationMenu",
		accent = Tokens.ROLES.nurse.color,
		identity = { icon = "HeartPulse", title = "Nurse Station", pills = pills },
		signedIn = {
			name = nurse.name or "Nurse",
			subtitle = (nurse.shift or "Day") .. " shift",
			icon = "Users",
		},
		nav = buildNav(props.counts or {}),
		onAction = props.onAction,
	})
end

-- The web usage example's data. The demo scene overrides nurse/counts per
-- floor via Floors.nurseIdentity / Floors.nurseCounts.
function NurseStationMenu.demo()
	return {
		nurse = { name = "N. Okafor", ward = "Ward B", shift = "Day" },
		counts = { medsDue = 4, medsOverdue = 1, checksDue = 2, unreadOrders = 3 },
	}
end

return NurseStationMenu
