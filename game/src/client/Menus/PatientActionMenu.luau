--[[
	PatientActionMenu.luau
	---------------------------------------------------------------------------
	Port of patient-action-menu.tsx. What opens when you interact with a
	PATIENT: a header identifying who they are and what state they're in,
	then the actions available to YOU.

	WHY THE HEADER CARRIES THE WEIGHT. You should not be able to pick
	"restrain" without first seeing risk level, legal status, observation
	level and allergies. The header is not a title - it is the decision
	context, and it sits above the actions on purpose:

	    legal status   you cannot discharge someone on an involuntary hold
	    allergies      you must see this before any medication action
	    agitation      tells you whether de-escalation is even plausible
	    risk level     justifies (or doesn't) a restrictive intervention

	ROLE GATING IS THE MECHANIC. The same patient shows different options
	depending on who is standing there. A nurse can REQUEST a restraint;
	only a psychiatrist can AUTHORISE one. Blocked actions stay visible but
	disabled with the reason shown, so the player learns the hierarchy
	instead of wondering where the button went.

	DE-ESCALATION IS DELIBERATELY FIRST. Restraint is last in the list and
	slowest to confirm (2200ms); talking is first and instant. The menu's
	ordering and hold times are the game telling you what good practice
	looks like, without a tutorial popup.

	Unlike the interaction prompt's glow, a row's meter SNAPS to zero on
	early release (the web HoldRow does exactly this - the decay treatment
	belongs to the world prompt only).

	mount(props): { parent, patient, role = "nurse"|"psychiatrist"|"orderly",
	                onAction(actionId, patientId), onClose? }
	The patient table is read, never mutated - the demo scene passes a live
	table that GameState owns.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Create, Theme, Icons, Hold, Widgets = UI.Create, UI.Theme, UI.Icons, UI.Hold, UI.Widgets

local PatientActionMenu = {}

------------------------------------------------------------------ catalogue --

-- blockedBy returns a reason string when unavailable, or nil when allowed.
local ACTIONS = {
	-- ---- talk first. always.
	{
		id = "talk",
		label = "Talk",
		hint = "Check in, no clinical action",
		icon = "MessageSquare",
		hold = 0,
		group = "Engage",
		roles = { nurse = true, psychiatrist = true, orderly = true },
	},
	{
		id = "deescalate",
		label = "De-escalate",
		hint = "Verbal intervention before anything restrictive",
		icon = "MessageSquare",
		hold = 900,
		group = "Engage",
		roles = { nurse = true, psychiatrist = true, orderly = true },
		blockedBy = function(p)
			return p.mood == "calm" and "Patient is calm - nothing to de-escalate" or nil
		end,
	},

	-- ---- assess
	{
		id = "vitals",
		label = "Take vitals",
		hint = "BP, pulse, temperature",
		icon = "HeartPulse",
		hold = 600,
		group = "Assess",
		roles = { nurse = true },
	},
	{
		id = "risk",
		label = "Risk assessment",
		hint = "Self-harm, harm to others, absconding",
		icon = "ShieldAlert",
		hold = 1000,
		group = "Assess",
		roles = { nurse = true, psychiatrist = true },
	},
	{
		id = "review",
		label = "Treatment review",
		hint = "Revisit the plan and its progress",
		icon = "Stethoscope",
		hold = 1000,
		group = "Assess",
		roles = { psychiatrist = true },
	},
	{
		id = "notes",
		label = "Read chart",
		hint = "History, plan, recent notes",
		icon = "ClipboardList",
		hold = 0,
		group = "Assess",
		roles = { nurse = true, psychiatrist = true },
	},

	-- ---- restrictive: visible to all, authorisable by few
	{
		id = "search",
		label = "Search",
		hint = "Person and belongings, for contraband",
		icon = "Search",
		hold = 1200,
		group = "Restrictive",
		roles = { nurse = true, orderly = true },
		weighty = true,
	},
	{
		id = "obs.raise",
		label = "Raise observation level",
		hint = "Move to closer or continuous watch",
		icon = "TriangleAlert",
		hold = 900,
		group = "Restrictive",
		roles = { psychiatrist = true },
		blockedBy = function(p)
			return p.obs == "1:1" and "Already on 1:1 - highest level" or nil
		end,
	},
	{
		id = "restrain.request",
		label = "Request restraint",
		hint = "Escalate to the on-call psychiatrist",
		icon = "ShieldAlert",
		hold = 1400,
		group = "Restrictive",
		roles = { nurse = true, orderly = true },
		weighty = true,
		blockedBy = function(p)
			if p.mood == "calm" or p.mood == "withdrawn" then
				return "Not justifiable - patient is not a danger right now"
			end
			return nil
		end,
	},
	{
		id = "restrain.authorise",
		label = "Authorise restraint",
		hint = "Time-limited, reviewed, permanently logged",
		icon = "Gavel",
		hold = 2200,
		group = "Restrictive",
		roles = { psychiatrist = true },
		weighty = true,
		blockedBy = function(p)
			if p.mood == "calm" or p.mood == "withdrawn" then
				return "Not justifiable - patient is not a danger right now"
			end
			return nil
		end,
	},

	-- ---- movement
	{
		id = "escort",
		label = "Escort",
		hint = "Accompany to another area",
		icon = "LogOut",
		hold = 500,
		group = "Movement",
		roles = { nurse = true, orderly = true },
	},
	{
		id = "discharge",
		label = "Begin discharge",
		hint = "With follow-up arrangements",
		icon = "LogOut",
		hold = 1800,
		group = "Movement",
		roles = { psychiatrist = true },
		weighty = true,
		blockedBy = function(p)
			return p.legal == "involuntary" and "On an involuntary hold - the hold must be lifted first" or nil
		end,
	},
}

------------------------------------------------------------- header styling --

local RISK_STYLE = { low = "good", moderate = "warn", high = "crit" }
local MOOD_STYLE = {
	calm = "good",
	withdrawn = { border = Theme.WHITE, borderT = Theme.whiteT(15), bg = Theme.WHITE, bgT = Theme.whiteT(5), text = Theme.WHITE, textT = Theme.whiteT(60) },
	distressed = "warn",
	agitated = "crit",
}
local LEGAL_STYLE = { voluntary = "outline", involuntary = "violet" }

------------------------------------------------------------------- hold row --

-- One action row. Hold-to-confirm with the row's own duration; a blocked row
-- stays visible, disabled, with the reason in place of the hint.
local function holdRow(action, patient, ctx)
	local blocked = action.blockedBy and action.blockedBy(patient) or nil

	local tile = Create.el("Frame", {
		Name = "Tile",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 32, 0, 32),
		LayoutOrder = 1,
		corner = Theme.RADIUS.md,
		stroke = action.weighty
			and { color = Color3.fromHex("#78350f"), transparency = 0.3 }
			or { color = Theme.WHITE, transparency = Theme.whiteT(20) },
	})
	local iconColor = action.weighty and Theme.weighty.color or Theme.WHITE
	local iconT = action.weighty and 0.1 or Theme.whiteT(70)
	local icon = Icons.label(action.icon, 13, iconColor, iconT)
	icon.Parent = tile

	local labelLine = Create.frame({
		Name = "LabelLine",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 6, vAlign = "Center" },
	})
	Create.text({
		Name = "Label",
		Text = action.label,
		Font = Theme.FONT_MEDIUM,
		TextSize = 13,
		TextColor3 = Theme.WHITE,
		Parent = labelLine,
	})
	if action.weighty then
		local w = Icons.label("TriangleAlert", 11, Theme.weighty.color, Theme.weighty.transparency)
		w.AutomaticSize = Enum.AutomaticSize.None
		w.Size = UDim2.new(0, 12, 0, 12)
		w.Parent = labelLine
	end
	if blocked then
		Icons.lock(12, { color = Theme.WHITE, transparency = Theme.whiteT(40) }).Parent = labelLine
	end

	local hint = Create.text({
		Name = "Hint",
		Text = blocked or action.hint,
		Font = Theme.FONT,
		TextSize = 11,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(45),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	local textBlock = Create.frame({
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		LayoutOrder = 2,
		layout = { dir = "Vertical", gap = 1 },
		children = { labelLine, hint },
	})

	-- the hold-length column: "tap" / "900ms" / em-dash when blocked
	local holdHint = Create.text({
		Name = "HoldHint",
		Text = blocked and "—" or (action.hold == 0 and "tap" or (action.hold .. "ms")),
		Font = Theme.FONT_MONO,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(35),
		LayoutOrder = 3,
	})

	local row = Create.button({
		Name = "Action_" .. action.id,
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 0.98,
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 46),
		ClipsDescendants = true,
		corner = Theme.RADIUS.lg,
		stroke = { color = Theme.WHITE, transparency = Theme.whiteT(7) },
	})

	-- hold meter, painted under the content
	local meter = Create.el("Frame", {
		Name = "Meter",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 0, 1, 0),
		ZIndex = 1,
		Parent = row,
	})
	local content = Create.frame({
		Name = "Content",
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 2,
		padding = { 0, 12, 0, 12 },
		layout = { dir = "Horizontal", gap = 12, vAlign = "Center" },
		children = { tile, textBlock, holdHint },
		Parent = row,
	})

	if blocked then
		-- disabled:opacity-40, and nothing fires
		for _, obj in ipairs({ icon, hint, holdHint }) do
			obj.TextTransparency = math.min(1, obj.TextTransparency + 0.35)
		end
		local lbl = labelLine:FindFirstChild("Label")
		if lbl then
			lbl.TextTransparency = 0.5
		end
		return row, nil
	end

	local hold = Hold.new({
		durationMs = action.hold,
		onProgress = function(p)
			meter.Size = UDim2.new(p, 0, 1, 0)
		end,
		onFire = function()
			ctx.onAction(action.id, patient.id)
			-- the action may remount this menu (GameState refresh) before the
			-- meter eases out; a destroyed meter is fine, not an error
			Create.delay(0.16, function()
				pcall(function()
					meter.Size = UDim2.new(0, 0, 1, 0)
				end)
			end)
		end,
	})

	-- the web HoldRow: pointer down ramps, release SNAPS to zero (no decay)
	Create.connect(row, "MouseButton1Down", function()
		hold:begin()
	end)
	Create.connect(row, "MouseButton1Up", function()
		if not hold.fired then
			hold:cancel()
		end
	end)
	Create.connect(row, "MouseLeave", function()
		if not hold.fired then
			hold:cancel()
		end
	end)
	Create.connect(row, "MouseEnter", function()
		Create.tween(row, { BackgroundTransparency = 0.95 }, { time = 0.15 })
		Create.tween(tile, { BackgroundTransparency = 0 }, { time = 0.3 })
		Create.tween(icon, { TextColor3 = Theme.BLACK, TextTransparency = 0 }, { time = 0.3 })
	end)
	Create.connect(row, "MouseLeave", function()
		Create.tween(row, { BackgroundTransparency = 0.98 }, { time = 0.15 })
		Create.tween(tile, { BackgroundTransparency = 1 }, { time = 0.3 })
		Create.tween(icon, { TextColor3 = iconColor, TextTransparency = iconT }, { time = 0.3 })
	end)

	return row, hold
end

----------------------------------------------------------------- component ---

function PatientActionMenu.mount(props)
	local patient = props.patient
	local role = props.role or "nurse"
	local onAction = props.onAction or function() end

	------------------------------------------------------------------ header --
	local initials = ""
	for word in tostring(patient.name):gmatch("%S+") do
		if #initials < 2 then
			initials ..= word:sub(1, 1)
		end
	end

	local metaBits = { patient.id }
	if patient.ward then
		table.insert(metaBits, patient.ward .. (patient.room and (" / " .. patient.room) or ""))
	end
	if patient.dayCount ~= nil then
		table.insert(metaBits, "day " .. patient.dayCount)
	end

	local headerKids = {
		Create.el("TextLabel", {
			Name = "Initials",
			Text = initials,
			Font = Theme.FONT_BOLD,
			TextSize = Theme.TEXT.sm,
			TextColor3 = Theme.WHITE,
			TextTransparency = Theme.whiteT(80),
			BackgroundColor3 = Theme.WHITE,
			BackgroundTransparency = 0.96,
			BorderSizePixel = 0,
			Size = UDim2.new(0, 44, 0, 44),
			LayoutOrder = 1,
			corner = Theme.RADIUS.xl,
			stroke = { color = Theme.WHITE, transparency = Theme.whiteT(15) },
		}),
	}

	local nameLine = Create.frame({
		Name = "NameLine",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 8, vAlign = "Bottom" },
		children = {
			Create.text({
				Name = "PatientName",
				Text = patient.name,
				Font = Theme.FONT_BOLD,
				TextSize = Theme.TEXT.lg,
				TextColor3 = Theme.WHITE,
			}),
			patient.age ~= nil and Create.text({
				Name = "Age",
				Text = tostring(patient.age),
				Font = Theme.FONT,
				TextSize = Theme.TEXT.xs,
				TextColor3 = Theme.WHITE,
				TextTransparency = Theme.whiteT(40),
			}) or nil,
		},
	})
	local metaLine = Create.text({
		Name = "Meta",
		Text = table.concat(metaBits, " · "),
		Font = Theme.FONT_MONO,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(40),
	})
	table.insert(headerKids, Create.frame({
		Name = "WhoBlock",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		LayoutOrder = 2,
		layout = { dir = "Vertical", gap = 2 },
		children = { nameLine, metaLine },
	}))

	local headerTop = Create.frame({
		Name = "HeaderTop",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 12, vAlign = "Top" },
		children = headerKids,
	})

	-- the four facts that gate the actions below
	local tags = Create.frame({
		Name = "GateTags",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 6, wraps = true },
		children = {
			Widgets.tag(patient.risk .. " risk", RISK_STYLE[patient.risk] or "outline"),
			Widgets.tag(patient.legal, LEGAL_STYLE[patient.legal] or "outline"),
			Widgets.tag(patient.mood, MOOD_STYLE[patient.mood] or "outline"),
			Widgets.tag(patient.obs .. " obs", "outline"),
		},
	})

	local headerChildren = { headerTop, tags }

	-- alerts - must be seen before any medication action
	if patient.alerts and #patient.alerts > 0 then
		local strip = Create.el("Frame", {
			Name = "Alerts",
			BackgroundColor3 = Theme.alertStrip.bg,
			BackgroundTransparency = Theme.alertStrip.bgT,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			corner = Theme.RADIUS.lg,
			stroke = { color = Theme.alertStrip.border, transparency = Theme.alertStrip.borderT },
			padding = { 8, 10, 8, 10 },
			layout = { dir = "Horizontal", gap = 8, vAlign = "Top" },
		})
		local warnIcon = Icons.label("AlertTriangle", 11, Theme.alertStrip.icon, 0)
		warnIcon.AutomaticSize = Enum.AutomaticSize.None
		warnIcon.Size = UDim2.new(0, 14, 0, 14)
		warnIcon.Parent = strip
		Create.el("TextLabel", {
			Name = "AlertText",
			Text = table.concat(patient.alerts, " · "),
			Font = Theme.FONT,
			TextSize = 11,
			TextColor3 = Theme.alertStrip.text,
			TextTransparency = Theme.alertStrip.textT,
			TextWrapped = true,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, -22, 0, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = strip,
		})
		table.insert(headerChildren, strip)
	end

	local header = Create.frame({
		Name = "Header",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		padding = 16,
		layout = { dir = "Vertical", gap = 12 },
		children = headerChildren,
	})

	-------------------------------------------------------- actions, by group --
	local available = {}
	for _, action in ipairs(ACTIONS) do
		if action.roles[role] then
			table.insert(available, action)
		end
	end
	local groupOrder = {}
	local seenGroups = {}
	for _, action in ipairs(available) do
		if not seenGroups[action.group] then
			seenGroups[action.group] = true
			table.insert(groupOrder, action.group)
		end
	end

	local holds = {}
	local listChildren = {}
	for _, groupName in ipairs(groupOrder) do
		local rows = {}
		for _, action in ipairs(available) do
			if action.group == groupName then
				local row, hold = holdRow(action, patient, { onAction = onAction })
				table.insert(rows, row)
				if hold then
					holds[action.id] = hold
				end
			end
		end
		table.insert(listChildren, Create.frame({
			Name = "Group_" .. groupName,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			layout = { dir = "Vertical", gap = 6 },
			children = {
				Create.text({
					Name = "GroupTitle",
					Text = string.upper(groupName),
					Font = Theme.FONT_MEDIUM,
					TextSize = Theme.TEXT.xs11,
					TextColor3 = Theme.WHITE,
					TextTransparency = Theme.whiteT(35),
				}),
				Create.frame({
					Name = "Rows",
					AutomaticSize = Enum.AutomaticSize.Y,
					Size = UDim2.new(1, 0, 0, 0),
					layout = { dir = "Vertical", gap = 6 },
					children = rows,
				}),
			},
		}))
	end

	local body = Create.el("ScrollingFrame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 360), -- max-h-[46vh] on a 1080p-ish screen
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		padding = 12,
		layout = { dir = "Vertical", gap = 12 },
		children = listChildren,
	})

	local footer = Create.text({
		Name = "FooterHint",
		Text = "Hold an action to confirm. Longer hold = heavier consequence.",
		Font = Theme.FONT,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(35),
	})
	local footerWrap = Create.frame({
		Name = "Footer",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		padding = { 8, 16, 8, 16 },
		children = { footer },
	})

	----------------------------------------------------------------- dialog ---
	local root = Create.el("Frame", {
		Name = "PatientActionMenu",
		BackgroundColor3 = Theme.BG,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = props.position or UDim2.new(0.5, 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(0, 380, 0, 0),
		ZIndex = 20,
		ClipsDescendants = true,
		corner = Theme.RADIUS.xxl,
		stroke = { color = Theme.WHITE, transparency = Theme.whiteT(10) },
		layout = { dir = "Vertical", gap = 0 },
	})

	-- a red hairline when this patient is high risk - visible before you
	-- read anything
	if patient.risk == "high" then
		Create.el("Frame", {
			Name = "RiskHairline",
			BackgroundColor3 = Color3.fromHex("#f87171"),
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 2),
			ZIndex = 25,
			gradient = {
				rotation = 0,
				transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
			},
			Parent = root,
		})
	end

	header.Parent = root
	Create.el("Frame", {
		Name = "HeaderRule",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = Theme.whiteT(10),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Parent = root,
	})
	body.Parent = root
	Create.el("Frame", {
		Name = "FooterRule",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = Theme.whiteT(10),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Parent = root,
	})
	footerWrap.Parent = root

	if props.onClose then
		local closeBtn = Create.button({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.new(0, 28, 0, 28),
			ZIndex = 26,
			corner = Theme.RADIUS.md,
			Parent = root,
		})
		Icons.label("X", 12, Theme.WHITE, Theme.whiteT(40)).Parent = closeBtn
		Create.connect(closeBtn, "Activated", function()
			props.onClose()
		end)
	end

	root.Parent = props.parent

	return {
		root = root,
		-- the hold engines, keyed by action id; the test suite completes
		-- holds through these exactly as frames would
		holds = holds,
		destroy = function()
			for _, h in pairs(holds) do
				h:destroy()
			end
			root:Destroy()
		end,
	}
end

-- The TSX-shaped sample patient. The demo scene overrides `patient` with
-- GameState's live table; this stands alone for direct mounts.
function PatientActionMenu.demo()
	return {
		patient = {
			id = "PT-0412",
			name = "Marcus Webb",
			age = 34,
			ward = "Ward B",
			room = "12",
			risk = "moderate",
			legal = "involuntary",
			mood = "distressed",
			obs = "15-min",
			alerts = { "Penicillin allergy", "History of absconding" },
			dayCount = 17,
		},
		role = "nurse",
	}
end

return PatientActionMenu
