--[[
	SecurityMenu.luau
	---------------------------------------------------------------------------
	Port of security-menu.tsx. Same station-bar geometry as the clinical
	terminals. Accent: slate - the only role in the building with no clinical
	function, so the only achromatic one. The absence of a hue is the
	statement: this role does not treat anybody.

	THE AXIS IS FORCE AND ITS RECORD. Two consequences no other terminal
	lives with:

	1. YOU ACT ON INSTRUCTION, NOT JUDGEMENT. Security does not decide to
	   restrain anybody - security is CALLED to. Response entries carry a
	   calledBy attribution naming the role that authorised it, and the one
	   entry with no authorisation is flagged as the exception it is:
	   "your call" is stated, not omitted, because "security decided this on
	   their own" is a meaningful and reviewable fact.

	2. EVERYTHING IS ORDERED. Force has rungs, and you may not skip them:
	       1 presence -> 2 verbal -> 3 guiding hold -> 4 restraint
	   The rung renders as a squared mono numeral BEFORE the label - a
	   position on an ordered ladder, not a count - so a player reaching for
	   rung 4 can see what they skipped. Only rung 4 reddens.

	THE INVERSION: LEAST ACCESS, MOST POWER. Security can put hands on a
	patient and is permitted to read the least about them - diagnosis,
	medication, care plans and session notes are locked. Security sees
	BEHAVIOUR and never sees WHY. The one clinical thing it gets is the risk
	flag, because you cannot safely respond to someone without it.

	The number that matters is ACTIVE INCIDENT - the only counter that
	means run.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Tokens = require(Shared.Tokens)
local Create, Theme, Widgets = UI.Create, UI.Theme, UI.Widgets

local SecurityMenu = {}

--------------------------------------------------------------------- rungs ---

-- The rung: a squared mono numeral, not a pill, because it is a POSITION on
-- an ordered ladder rather than a count. Rung 4 is the only one that reddens.
local RUNG_STYLE = {
	[1] = { border = Theme.WHITE, borderT = Theme.whiteT(15), bg = Theme.WHITE, bgT = 0.96, text = Theme.WHITE, textT = Theme.whiteT(50) },
	[2] = { border = Theme.WHITE, borderT = Theme.whiteT(15), bg = Theme.WHITE, bgT = 0.96, text = Theme.WHITE, textT = Theme.whiteT(50) },
	[3] = { border = Color3.fromHex("#78350f"), borderT = 0.3, bg = Color3.fromHex("#451a03"), bgT = 0.6, text = Color3.fromHex("#fbbf24"), textT = 0.1 },
	[4] = { border = Color3.fromHex("#7f1d1d"), borderT = 0, bg = Color3.fromHex("#450a0a"), bgT = 0.4, text = Color3.fromHex("#f87171"), textT = 0 },
}

local function rungBox(n)
	local s = RUNG_STYLE[n]
	return Create.el("TextLabel", {
		Name = "Rung",
		Text = tostring(n),
		Font = Theme.FONT_MONO,
		TextSize = 10,
		TextColor3 = s.text,
		TextTransparency = s.textT,
		BackgroundColor3 = s.bg,
		BackgroundTransparency = s.bgT,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 15, 0, 15),
		LayoutOrder = 5,
		corner = 3,
		stroke = { color = s.border, transparency = s.borderT },
	})
end

------------------------------------------------------------------ calledBy ---

-- Who authorised it. `none` is not omitted - it is stated.
local CALLED = {
	nurse = {
		text = "nurse calls",
		style = { border = Color3.fromHex("#0c4a6e"), borderT = 0.3, bg = Color3.fromHex("#082f49"), bgT = 0.6, text = Color3.fromHex("#7dd3fc"), textT = 0.1 },
	},
	psychiatrist = {
		text = "psych authorises",
		style = { border = Color3.fromHex("#4c1d95"), borderT = 0.3, bg = Color3.fromHex("#2e1065"), bgT = 0.6, text = Color3.fromHex("#c4b5fd"), textT = 0.1 },
	},
	none = {
		text = "your call",
		style = { border = Theme.WHITE, borderT = Theme.whiteT(12), bg = Theme.WHITE, bgT = 0.97, text = Theme.WHITE, textT = Theme.whiteT(40) },
	},
}

-- Restore the web's marker order (rung, label, chip, calledBy, weighty,
-- lock) and put the rung in front. Widgets.entryRow lays out label -> chip ->
-- weighty -> lock -> pills; LayoutOrder re-ranks without touching shared code.
local ORDER = { Label = 10, Chip = 20, Tag = 30, IconTriangleAlert = 40, Lock = 50 }

local function decorateEntry(rung)
	return function(ctx)
		for _, child in ipairs(ctx.labelLine:GetChildren()) do
			if ORDER[child.Name] then
				child.LayoutOrder = ORDER[child.Name]
			end
		end
		if rung then
			rungBox(rung).Parent = ctx.labelLine
		end
	end
end

-- Sugar: an entry with rung/calledBy becomes pills + decorate.
local function entry(e)
	if e.calledBy then
		local c = CALLED[e.calledBy]
		e.pills = { { text = c.text, style = c.style, opts = { mono = true, radius = 3 } } }
		e.calledBy = nil
	end
	local rung = e.rung
	e.rung = nil
	if rung or e.pills then
		e.decorate = decorateEntry(rung)
	end
	return e
end

----------------------------------------------------------------- menu data ---

local function buildNav(c)
	local function n(v)
		return v ~= nil and tostring(v) or nil
	end

	return {
		{
			id = "respond",
			label = "Respond",
			badge = n(c.activeIncident),
			tone = (c.activeIncident or 0) > 0 and "crit" or nil,
			columns = {
				{
					title = "Proportionate response",
					entries = {
						entry({
							id = "respond.presence",
							label = "Stand present",
							description = "Be visible. Often this is the whole intervention",
							icon = "Shield",
							rung = 1,
							calledBy = "none",
						}),
						entry({
							id = "respond.verbal",
							label = "Verbal de-escalation",
							description = "Talk it down before anyone touches anyone",
							icon = "Megaphone",
							rung = 2,
							calledBy = "none",
						}),
						entry({
							id = "respond.hold",
							label = "Guiding hold",
							description = "Minimum contact, walking them somewhere calmer",
							icon = "Hand",
							rung = 3,
							calledBy = "nurse",
							weighty = true,
						}),
						entry({
							id = "respond.restraint",
							label = "Assist restraint",
							description = "You assist. You never authorise it",
							icon = "ShieldAlert",
							rung = 4,
							calledBy = "psychiatrist",
							tone = "crit",
							weighty = true,
						}),
					},
				},
				{
					title = "Right now",
					entries = {
						entry({
							id = "respond.active",
							label = "Active incident",
							description = "In progress - go",
							icon = "Siren",
							badge = n(c.activeIncident),
							tone = "crit",
						}),
						entry({
							id = "respond.alarm",
							label = "Personal alarm",
							description = "Someone pulled theirs. Location and who",
							icon = "BellRing",
							tone = "warn",
						}),
						entry({
							id = "respond.absconded",
							label = "Absconding",
							description = "Off the ward without leave - initiate search",
							icon = "Footprints",
							badge = n(c.missingPatients),
							tone = (c.missingPatients or 0) > 0 and "crit" or nil,
							weighty = true,
						}),
						entry({
							id = "respond.radio",
							label = "Radio the team",
							description = "Call the rest of the response team in",
							icon = "Radio",
						}),
					},
				},
				{
					title = "Before you go in",
					entries = {
						entry({
							id = "respond.riskflag",
							label = "Risk flags",
							description = "Set by nursing - the one clinical thing you get",
							icon = "TriangleAlert",
							readOnly = true,
							tone = "warn",
						}),
						entry({
							id = "respond.history",
							label = "Behaviour history",
							description = "What happened last time, not why",
							icon = "ClipboardList",
							readOnly = true,
						}),
					},
				},
			},
		},

		{
			id = "ward",
			label = "Ward",
			badge = n(c.doorsUnlocked),
			tone = (c.doorsUnlocked or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "Access control",
					entries = {
						entry({
							id = "ward.doors",
							label = "Door status",
							description = "Every locked and unlocked point in the building",
							icon = "DoorClosed",
							badge = n(c.doorsUnlocked),
							tone = (c.doorsUnlocked or 0) > 0 and "warn" or nil,
						}),
						entry({
							id = "ward.keys",
							label = "Key and fob audit",
							description = "Who holds what, and who has not signed one back",
							icon = "KeyRound",
						}),
						entry({
							id = "ward.lockdown",
							label = "Secure the ward",
							description = "Nobody in or out until stood down",
							icon = "Lock",
							tone = "crit",
							weighty = true,
							calledBy = "nurse",
						}),
					},
				},
				{
					title = "Environment",
					entries = {
						entry({
							id = "ward.ligature",
							label = "Ligature point check",
							description = "Walk the ward and log every fixing point",
							icon = "Search",
						}),
						entry({
							id = "ward.cctv",
							label = "Camera review",
							description = "Communal areas only. Never bedrooms",
							icon = "Video",
							weighty = true,
						}),
						entry({
							id = "ward.headcount",
							label = "Headcount",
							description = "Everyone accounted for, by name",
							icon = "Users",
							badge = n(c.onWard),
						}),
					},
				},
			},
		},

		{
			id = "search",
			label = "Search",
			columns = {
				{
					title = "Person",
					entries = {
						entry({
							id = "search.person",
							label = "Search a patient",
							description = "Needs a stated reason and a witness",
							icon = "ScanLine",
							calledBy = "nurse",
							weighty = true,
						}),
						entry({
							id = "search.room",
							label = "Search a bedroom",
							description = "Their room. Their belongings. Logged in full",
							icon = "Search",
							calledBy = "nurse",
							weighty = true,
						}),
						entry({
							id = "search.visitor",
							label = "Screen a visitor",
							description = "Bags and pockets before they reach the ward",
							icon = "UserCheck",
							badge = n(c.visitorsWaiting),
						}),
					},
				},
				{
					title = "Contraband",
					entries = {
						entry({
							id = "search.seize",
							label = "Seize an item",
							description = "Bag it, tag it, log who took it and when",
							icon = "PackageX",
							weighty = true,
						}),
						entry({
							id = "search.register",
							label = "Contraband register",
							description = "Everything held, and what happens to it",
							icon = "ClipboardList",
						}),
						entry({
							id = "search.return",
							label = "Return property",
							description = "Give it back on discharge, or explain why not",
							icon = "KeyRound",
						}),
					},
				},
			},
		},

		{
			id = "escort",
			label = "Escort",
			badge = n(c.escortsBooked),
			columns = {
				{
					title = "Movement",
					entries = {
						entry({
							id = "escort.internal",
							label = "Within the building",
							description = "To a clinic room, to therapy, to a meeting",
							icon = "Footprints",
						}),
						entry({
							id = "escort.leave",
							label = "Escorted leave",
							description = "Off site, with you. Psychiatry grants the leave",
							icon = "Car",
							calledBy = "psychiatrist",
							badge = n(c.escortsBooked),
						}),
						entry({
							id = "escort.hospital",
							label = "General hospital",
							description = "Physical health appointment, off site",
							icon = "Car",
							calledBy = "psychiatrist",
						}),
						entry({
							id = "escort.court",
							label = "Court or tribunal",
							description = "Legal hearing. Timing is not negotiable",
							icon = "Landmark",
							weighty = true,
						}),
					},
				},
				{
					title = "Leave status",
					entries = {
						entry({
							id = "escort.granted",
							label = "Who has leave",
							description = "Granted by psychiatry - you enforce it",
							icon = "FileText",
							readOnly = true,
						}),
						entry({
							id = "escort.overdue",
							label = "Overdue return",
							description = "Late back from leave. Clock is running",
							icon = "Footprints",
							tone = "warn",
						}),
					},
				},
			},
		},

		{
			id = "record",
			label = "Record",
			badge = n(c.reportsOwing),
			tone = (c.reportsOwing or 0) > 0 and "warn" or nil,
			columns = {
				{
					title = "After force",
					entries = {
						entry({
							id = "record.postincident",
							label = "Post-incident report",
							description = "Required after any hands-on. Same shift",
							icon = "FileText",
							badge = n(c.reportsOwing),
							tone = (c.reportsOwing or 0) > 0 and "warn" or nil,
							weighty = true,
						}),
						entry({
							id = "record.bodymap",
							label = "Body map",
							description = "Mark every injury, theirs and yours",
							icon = "ShieldAlert",
							weighty = true,
						}),
						entry({
							id = "record.debrief",
							label = "Debrief",
							description = "The patient gets one too, not just the team",
							icon = "Users",
						}),
					},
				},
				{
					title = "Routine",
					entries = {
						entry({
							id = "record.log",
							label = "Shift log",
							description = "Everything that happened, in order",
							icon = "ClipboardList",
						}),
						entry({
							id = "record.handover",
							label = "Security handover",
							description = "What the next shift walks into",
							icon = "Radio",
						}),
						entry({
							id = "record.clinical",
							label = "Clinical record",
							description = "Diagnosis, medication, care plan - not yours",
							icon = "Eye",
							readOnly = true,
						}),
					},
				},
			},
		},
	}
end

----------------------------------------------------------------- component ---

function SecurityMenu.mount(props)
	local officer = props.officer or {}
	local pills = {}
	if officer.post then
		table.insert(pills, { text = officer.post })
	end
	if officer.onResponseTeam then
		-- gates who gets paged to an incident
		table.insert(pills, { text = "response team", style = "accent" })
	end

	return UI.Terminal.mount({
		parent = props.parent,
		name = "SecurityMenu",
		accent = Tokens.ROLES.security.color,
		identity = { icon = "Shield", title = "Security", pills = pills },
		signedIn = {
			name = officer.name or "Security",
			subtitle = "No clinical access",
			icon = "Shield",
		},
		nav = buildNav(props.counts or {}),
		onAction = props.onAction,
	})
end

-- The README usage example, plus enough optional counts to light the chips.
function SecurityMenu.demo()
	return {
		officer = { name = "R. Mbeki", post = "Ward B / Main", onResponseTeam = true },
		counts = {
			activeIncident = 1,
			reportsOwing = 3,
			onWard = 22,
			escortsBooked = 2,
			doorsUnlocked = 1,
			visitorsWaiting = 1,
			-- missingPatients omitted on purpose: its chip must disappear
		},
	}
end

return SecurityMenu
