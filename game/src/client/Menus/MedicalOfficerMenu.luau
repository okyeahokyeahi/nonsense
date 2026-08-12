--[[
	MedicalOfficerMenu.luau
	---------------------------------------------------------------------------
	Port of medical-officer-menu.tsx - terminal menu for the MEDICAL OFFICER,
	the regular doctor as distinct from the psychiatrist. Same station-bar
	geometry as the other terminals. Accent: indigo.

	WHY INDIGO AND NOT A NEW HUE
	---------------------------------------------------------------------------
	This is the one place in the eight-role palette where two roles are
	deliberately hue-SIBLINGS rather than strangers. The psychiatrist is
	violet; the medical officer is indigo, one step around and a shade more
	saturated. That is not the palette running out - it encodes something
	true. Both are doctors, both prescribe, both carry clinical decision
	authority. You should be able to tell at a glance that you are standing
	at a doctor's terminal, and only then which kind of doctor.

	THE AXIS IS THE BODY NOBODY ELSE IS WATCHING
	---------------------------------------------------------------------------
	People with severe mental illness die fifteen to twenty years early, and
	mostly not from psychiatric causes. They die of hearts, lungs, diabetes
	and cancers that nobody checked, in buildings full of clinicians who were
	all looking at the mind. This terminal is that gap made playable.

	THE TERMINAL THAT AUDITS THE PSYCHIATRIST
	---------------------------------------------------------------------------
	The sharpest thing about this role is that its most urgent work is CAUSED
	by the psychiatrist's prescribing:

	    clozapine     -> neutrophil counts, or the drug becomes unsafe
	    lithium       -> renal and thyroid function, plus drug levels
	    antipsychotics-> QTc on ECG, weight, glucose, lipids
	    valproate     -> liver function, and pregnancy risk

	So entries carry a `requiredBy` tag naming the drug that mandates the
	test - rendered VIOLET, the psychiatrist's colour, on purpose: it points
	at the terminal whose decision caused the work, so the causal link is
	visible without a word of explanation. Read down the Monitoring panel and
	you are reading a list of consequences of decisions made elsewhere.

	And some of it is not optional. Where monitoring is a CONDITION of the
	drug being safe to continue, the entry is marked `mandatory` - if it
	lapses, the psychiatric prescription has to stop. That is the quiet power
	here: this role can halt a consultant's treatment plan by doing nothing
	at all.

	EVENT-DRIVEN VERSUS CALENDAR-DRIVEN
	---------------------------------------------------------------------------
	Every other terminal is event-driven - somebody paged you, something
	happened, a queue grew. This one is calendar-driven. Nothing summons you.
	Bloods come due. An ECG expires. An annual health check quietly passes
	its date. The counter is OVERDUE MONITORING, and it is the only urgent
	number in the game generated purely by time passing.

	    psychiatric prescribing  psychiatrist owns  ->  medical officer: locked
	    mental state             psychiatrist owns  ->  medical officer: locked
	    physical health          MEDICAL OFFICER OWNS, and nobody contests it

	mount(props):
	    parent, onAction(dottedId),
	    doctor = { name?, grade?, onSite? }
	    counts = { patients?, overdueMonitoring?, clozapineDue?,
	               admissionChecksDue?, postRestraintChecks?,
	               abnormalResults?, referralsOut? }
	returns the Terminal handle { root, overlay, openTab, closeAll, isOpen,
	panelFor, destroy }
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)

local MedicalOfficerMenu = {}

-- js `x != null ? String(x) : undefined` - an omitted count means NO chip.
local function n(v)
	return v ~= nil and tostring(v) or nil
end

-- The mandatory tag's own style: indigo - THIS role's colour - because the
-- obligation lives here even though a violet drug tag caused it.
-- border-indigo-800/70 bg-indigo-950/50 text-indigo-300, mono, uppercase.
local MANDATORY_STYLE = {
	border = Color3.fromHex("#3730a3"),
	borderT = 0.3,
	bg = Color3.fromHex("#1e1b4b"),
	bgT = 0.5,
	text = Color3.fromHex("#a5b4fc"),
	textT = 0,
}

-- The web's label line runs chip, requiredBy, mandatory, triangle, lock;
-- Widgets.entryRow appends pills after the markers, so re-rank the children.
-- Pills keep their insertion order (requiredBy before mandatory) at 3 and 4.
local function markerOrder(ctx)
	local nextPill = 3
	for _, child in ipairs(ctx.labelLine:GetChildren()) do
		if child.Name == "Label" then
			child.LayoutOrder = 1
		elseif child.Name == "Chip" then
			child.LayoutOrder = 2
		elseif child.Name == "Tag" then
			child.LayoutOrder = nextPill
			nextPill += 1
		elseif child.Name == "IconTriangleAlert" then
			child.LayoutOrder = 5
		elseif child.Name == "Lock" then
			child.LayoutOrder = 6
		end
	end
end

-- Fold the bespoke fields into the framework's pill vocabulary. requiredBy
-- stays violet (see the header); its text renders lowercase like the web's
-- `lowercase` class. mandatory is the indigo condition-of-continuing tag.
local function bespoke(nav)
	for _, item in ipairs(nav) do
		for _, col in ipairs(item.columns or {}) do
			for _, entry in ipairs(col.entries) do
				local pills = {}
				if entry.requiredBy then
					table.insert(pills, {
						text = string.lower(entry.requiredBy),
						style = "violet",
						opts = { mono = true, radius = 3, upper = false },
					})
				end
				if entry.mandatory then
					table.insert(pills, {
						text = "mandatory",
						style = MANDATORY_STYLE,
						opts = { mono = true, radius = 3 },
					})
				end
				if #pills > 0 then
					entry.pills = pills
					entry.decorate = markerOrder
				end
			end
		end
	end
	return nav
end

local function buildNav(c)
	return {
		{
			id = "physical",
			label = "Physical health",
			badge = n(c.patients),
			columns = {
				{
					title = "See a patient",
					entries = {
						{
							id = "physical.exam",
							label = "Physical examination",
							description = "Head to toe. Often the first in years",
							icon = "Stethoscope",
						},
						{
							id = "physical.admission",
							label = "Admission health check",
							description = "Due within 24 hours of arrival",
							icon = "ClipboardList",
							badge = n(c.admissionChecksDue),
							tone = (c.admissionChecksDue or 0) > 0 and "warn" or nil,
						},
						{
							id = "physical.annual",
							label = "Annual health check",
							description = "The one that catches things early, if it happens",
							icon = "CalendarClock",
						},
						{
							id = "physical.unwell",
							label = "Acutely unwell",
							description = "Something is wrong with the body, today",
							icon = "Thermometer",
							tone = "crit",
						},
					},
				},
				{
					title = "The long game",
					entries = {
						{
							id = "physical.metabolic",
							label = "Metabolic syndrome",
							description = "Weight, waist, glucose, lipids, blood pressure",
							icon = "Scale",
							requiredBy = "antipsychotics",
							tone = "warn",
						},
						{
							id = "physical.smoking",
							label = "Smoking cessation",
							description = "Highest-impact thing you can offer in here",
							icon = "Cigarette",
						},
						{
							id = "physical.diet",
							label = "Diet and activity",
							description = "Hard on a locked ward. Try anyway",
							icon = "Apple",
						},
						{
							id = "physical.dental",
							label = "Dental and vision",
							description = "Nobody else will think of these",
							icon = "Eye",
						},
					},
				},
				{
					title = "Not yours",
					entries = {
						{
							id = "physical.psychmeds",
							label = "Psychiatric prescribing",
							description = "Psychiatry owns it. You see it and its consequences",
							icon = "Lock",
							readOnly = true,
						},
						{
							id = "physical.mentalstate",
							label = "Mental state",
							description = "Read it - it changes how you examine somebody",
							icon = "Brain",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "monitoring",
			label = "Monitoring",
			badge = n(c.overdueMonitoring),
			tone = (c.overdueMonitoring or 0) > 0 and "crit" or nil,
			columns = {
				{
					title = "Overdue",
					entries = {
						{
							id = "monitoring.overdue",
							label = "Everything past its date",
							description = "Nothing paged you. It just became late",
							icon = "Clock",
							badge = n(c.overdueMonitoring),
							tone = "crit",
						},
						{
							id = "monitoring.clozapine",
							label = "Clozapine bloods",
							description = "Miss these and the drug has to stop. Not negotiable",
							icon = "Droplet",
							badge = n(c.clozapineDue),
							tone = "crit",
							requiredBy = "clozapine",
							mandatory = true,
						},
						{
							id = "monitoring.lithium",
							label = "Lithium levels",
							description = "Plus renal and thyroid. Narrow safe window",
							icon = "TestTube",
							requiredBy = "lithium",
							mandatory = true,
							tone = "warn",
						},
						{
							id = "monitoring.valproate",
							label = "Liver function",
							description = "And pregnancy risk, which is a hard conversation",
							icon = "TestTubes",
							requiredBy = "valproate",
							mandatory = true,
							tone = "warn",
						},
					},
				},
				{
					title = "Cardiac",
					entries = {
						{
							id = "monitoring.ecg",
							label = "ECG and QTc",
							description = "Antipsychotics lengthen it. Some of them a lot",
							icon = "Activity",
							requiredBy = "antipsychotics",
							mandatory = true,
							tone = "warn",
						},
						{
							id = "monitoring.bp",
							label = "Blood pressure",
							description = "Standing and sitting, if they are on a depot",
							icon = "HeartPulse",
						},
						{
							id = "monitoring.pulse",
							label = "Pulse and temperature",
							description = "Baseline, so a change means something later",
							icon = "Thermometer",
						},
					},
				},
				{
					title = "Schedule",
					entries = {
						{
							id = "monitoring.calendar",
							label = "Monitoring calendar",
							description = "What comes due, and when, for everyone",
							icon = "CalendarClock",
						},
						{
							id = "monitoring.lapsed",
							label = "Lapsed mandatory monitoring",
							description = "Psychiatry must be told the drug cannot continue",
							icon = "TriangleAlert",
							tone = "crit",
							mandatory = true,
							weighty = true,
						},
					},
				},
			},
		},

		{
			id = "investigate",
			label = "Investigations",
			badge = n(c.abnormalResults),
			tone = (c.abnormalResults or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Order",
					entries = {
						{
							id = "investigate.bloods",
							label = "Blood tests",
							description = "Pick the panel. Somebody has to take them",
							icon = "TestTubes",
						},
						{
							id = "investigate.urine",
							label = "Urine and swabs",
							description = "Infection, or what they used before admission",
							icon = "TestTube",
						},
						{
							id = "investigate.imaging",
							label = "Imaging",
							description = "Chest, abdomen, head. Means a trip off site",
							icon = "Microscope",
							weighty = true,
						},
						{
							id = "investigate.resp",
							label = "Respiratory function",
							description = "Most of this ward smokes",
							icon = "Wind",
						},
					},
				},
				{
					title = "Results",
					entries = {
						{
							id = "investigate.abnormal",
							label = "Abnormal results",
							description = "Back, flagged, and waiting for you to act",
							icon = "TriangleAlert",
							badge = n(c.abnormalResults),
							tone = "warn",
						},
						{
							id = "investigate.trends",
							label = "Trends over time",
							description = "One number means little. Six mean something",
							icon = "Ruler",
						},
						{
							id = "investigate.taken",
							label = "Samples taken",
							description = "Nursing does the taking. You read the log",
							icon = "Eye",
							readOnly = true,
						},
					},
				},
			},
		},

		{
			id = "treat",
			label = "Treat",
			columns = {
				{
					title = "Physical prescribing",
					entries = {
						{
							id = "treat.prescribe",
							label = "Prescribe",
							description = "For the body. Pharmacy still screens it",
							icon = "Pill",
						},
						{
							id = "treat.interaction",
							label = "Check against psych meds",
							description = "Your drug and theirs have to coexist",
							icon = "TriangleAlert",
							tone = "warn",
						},
						{
							id = "treat.wound",
							label = "Wound and dressing care",
							description = "Self-harm injuries, and everything else",
							icon = "Bandage",
						},
						{
							id = "treat.vaccinate",
							label = "Vaccination",
							description = "Flu, covid, whatever is missing from their record",
							icon = "Syringe",
						},
					},
				},
				{
					title = "After restraint",
					entries = {
						{
							id = "treat.postrestraint",
							label = "Post-restraint examination",
							description = "Required after every hands-on. Every one",
							icon = "Stethoscope",
							badge = n(c.postRestraintChecks),
							tone = (c.postRestraintChecks or 0) > 0 and "crit" or nil,
							mandatory = true,
							weighty = true,
						},
						{
							id = "treat.injury",
							label = "Document injuries",
							description = "Yours is the independent record of what happened",
							icon = "Bone",
							weighty = true,
						},
						{
							id = "treat.rapid",
							label = "After rapid tranquillisation",
							description = "Airway, sats, pulse, every fifteen minutes",
							icon = "HeartPulse",
							tone = "crit",
							requiredBy = "IM sedation",
							mandatory = true,
						},
					},
				},
			},
		},

		{
			id = "refer",
			label = "Refer out",
			badge = n(c.referralsOut),
			columns = {
				{
					title = "Out of the building",
					entries = {
						{
							id = "refer.emergency",
							label = "Emergency transfer",
							description = "This is beyond what this building can do",
							icon = "Ambulance",
							tone = "crit",
							weighty = true,
						},
						{
							id = "refer.outpatient",
							label = "General hospital clinic",
							description = "Cardiology, endocrine, whatever it needs",
							icon = "Hospital",
							badge = n(c.referralsOut),
						},
						{
							id = "refer.gp",
							label = "Write to their GP",
							description = "So the outside knows what you found in here",
							icon = "FileText",
						},
					},
				},
				{
					title = "Inside the team",
					entries = {
						{
							id = "refer.psychiatry",
							label = "Flag to psychiatry",
							description = "Their prescription is doing this to the body",
							icon = "Brain",
							weighty = true,
						},
						{
							id = "refer.pharmacy",
							label = "Ask pharmacy",
							description = "Interaction question, or a dose in renal failure",
							icon = "Pill",
						},
						{
							id = "refer.mdt",
							label = "Take it to the MDT",
							description = "Physical health on an agenda that always forgets it",
							icon = "Users",
						},
					},
				},
			},
		},
	}
end

function MedicalOfficerMenu.mount(props)
	props = props or {}
	local doctor = props.doctor or {}

	local pills = {}
	if doctor.grade then
		table.insert(pills, { text = doctor.grade })
	end
	-- unlike "on call", presence is a ternary: a lot of these facilities only
	-- have cover part-time, so absence is worth a warning pill of its own
	if doctor.onSite then
		table.insert(pills, { text = "on site", style = "accent" })
	else
		table.insert(pills, { text = "off site", style = "warn" })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "MedicalOfficerMenu",
		accent = Tokens.ROLES.medicalOfficer.color,
		identity = { icon = "HeartPulse", title = "Medical", pills = pills },
		signedIn = {
			name = doctor.name or "Medical officer",
			subtitle = "Physical health",
			icon = "Stethoscope",
		},
		nav = bespoke(buildNav(props.counts or {})),
		onAction = props.onAction,
	})
end

-- The web usage example's data.
function MedicalOfficerMenu.demo()
	return {
		doctor = { name = "Dr. Halloran", grade = "Medical officer", onSite = true },
		counts = {
			patients = 22,
			overdueMonitoring = 5,
			clozapineDue = 1,
			admissionChecksDue = 1,
			postRestraintChecks = 1,
			abnormalResults = 2,
			referralsOut = 1,
		},
	}
end

return MedicalOfficerMenu
