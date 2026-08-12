--[[
	AdminSlideout.luau
	---------------------------------------------------------------------------
	Port of admin-slideout.tsx. Administration menu - slides in from the left
	edge over the game, triggered by a small tab icon. Only mounts its trigger
	when the player's role is "administration", so the whole menu is invisible
	in normal play.

	Not a terminal bar: this menu owns its chrome. Edge tab (label expands on
	hover), dimmed click-to-close backdrop, a panel that springs in from the
	left, an icon rail of six sections, live search over rows and their
	children, expandable nested rows, and a capacity-aware overview.

	Every row carries a stable id. Nothing is hardcoded to do anything - you
	wire behaviour by switching on that id in onAction. Clicking a row does
	NOT close the panel (deliberate - administration is a place you settle
	into, not a popup).

	mount(props):
	    role       menu only appears when this is "administration"
	    data       { census, capacity, staffOnShift, staffTotal,
	                 openIncidents, budget } - all optional live numbers
	    onAction   fires with the row id of whatever was clicked
	    hotkey     toggle key, default "a"; pass false to disable
	    defaultOpen start opened (handy while styling)
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Create, Theme, Icons = UI.Create, UI.Theme, UI.Icons

local AdminSlideout = {}

local TEAL = Color3.fromHex("#2dd4bf")
local CYAN_600 = Color3.fromHex("#0891b2")
local N50 = Color3.fromHex("#fafafa")
local N300 = Color3.fromHex("#d4d4d4")
local N400 = Color3.fromHex("#a3a3a3")
local N500 = Color3.fromHex("#737373")
local N600 = Color3.fromHex("#525252")
local N700 = Color3.fromHex("#404040")
local N800 = Color3.fromHex("#262626")
local N900 = Color3.fromHex("#171717")
local N950 = Color3.fromHex("#0a0a0a")

local RAIL_W = 64
local DETAIL_W = 320
local PANEL_W = RAIL_W + DETAIL_W

----------------------------------------------------------------- menu data ---

local function buildMenu(d)
	local occupancy = nil
	if d.census ~= nil and d.capacity ~= nil then
		occupancy = math.floor((d.census / d.capacity) * 100 + 0.5)
	end

	local function occTone()
		if occupancy == nil then
			return "neutral"
		elseif occupancy > 90 then
			return "crit"
		elseif occupancy > 75 then
			return "warn"
		end
		return "good"
	end

	return {
		{
			id = "overview",
			title = "Overview",
			icon = "LayoutGrid",
			groups = {
				{
					title = "Today",
					rows = {
						{
							id = "overview.census",
							label = "Patient census",
							icon = "BedDouble",
							badge = (d.census ~= nil and d.capacity ~= nil) and (d.census .. "/" .. d.capacity) or nil,
							tone = occTone(),
						},
						{
							id = "overview.staffing",
							label = "Staff on shift",
							icon = "Users",
							badge = (d.staffOnShift ~= nil and d.staffTotal ~= nil) and (d.staffOnShift .. "/" .. d.staffTotal) or nil,
						},
						{
							id = "overview.budget",
							label = "Operating budget",
							icon = "Coins",
							badge = d.budget,
						},
					},
				},
				{
					title = "Needs attention",
					rows = {
						{
							id = "overview.incidents",
							label = "Open incidents",
							icon = "AlertTriangle",
							badge = d.openIncidents ~= nil and tostring(d.openIncidents) or nil,
							tone = (d.openIncidents or 0) > 0 and "crit" or "good",
							children = {
								{ id = "overview.incidents.restraint", label = "Restraint review - Ward B" },
								{ id = "overview.incidents.elopement", label = "Elopement attempt - Ward C" },
								{ id = "overview.incidents.medication", label = "Medication error report" },
							},
						},
						{
							id = "overview.waitlist",
							label = "Admission waitlist",
							icon = "ClipboardList",
							badge = "7",
							tone = "warn",
						},
						{
							id = "overview.inspection",
							label = "Compliance inspection",
							icon = "ShieldCheck",
							badge = "14d",
						},
					},
				},
			},
		},

		{
			id = "patients",
			title = "Patients",
			icon = "BedDouble",
			groups = {
				{
					title = "Intake",
					rows = {
						{ id = "patients.admit", label = "Admit patient", icon = "ClipboardList" },
						{
							id = "patients.waitlist",
							label = "Review waitlist",
							icon = "FileText",
							badge = "7",
							tone = "warn",
						},
						{
							id = "patients.assign",
							label = "Assign to ward",
							icon = "BedDouble",
							children = {
								{ id = "patients.assign.a", label = "Ward A - Intake & assessment" },
								{ id = "patients.assign.b", label = "Ward B - Acute care" },
								{ id = "patients.assign.c", label = "Ward C - Secure" },
								{ id = "patients.assign.d", label = "Ward D - Step-down" },
							},
						},
					},
				},
				{
					title = "Care",
					rows = {
						{
							id = "patients.records",
							label = "Patient records",
							icon = "FileText",
							children = {
								{ id = "patients.records.search", label = "Search all patients" },
								{ id = "patients.records.notes", label = "Session notes" },
								{ id = "patients.records.history", label = "Admission history" },
							},
						},
						{
							id = "patients.treatment",
							label = "Treatment plans",
							icon = "Stethoscope",
							children = {
								{ id = "patients.treatment.therapy", label = "Therapy schedule" },
								{ id = "patients.treatment.medication", label = "Medication orders" },
								{ id = "patients.treatment.review", label = "Plans due for review", badge = "4", tone = "warn" },
							},
						},
						{
							id = "patients.risk",
							label = "Risk register",
							icon = "AlertTriangle",
							children = {
								{ id = "patients.risk.high", label = "High risk", badge = "3", tone = "crit" },
								{ id = "patients.risk.watch", label = "Under observation", badge = "9", tone = "warn" },
								{ id = "patients.risk.stable", label = "Stable", badge = "30", tone = "good" },
							},
						},
						{ id = "patients.discharge", label = "Discharge & follow-up", icon = "Activity" },
					},
				},
			},
		},

		{
			id = "staff",
			title = "Staff",
			icon = "Users",
			groups = {
				{
					title = "Roster",
					rows = {
						{
							id = "staff.roster",
							label = "All staff",
							icon = "Users",
							badge = d.staffTotal ~= nil and tostring(d.staffTotal) or nil,
							children = {
								{ id = "staff.roster.psychiatrists", label = "Psychiatrists", badge = "4" },
								{ id = "staff.roster.nurses", label = "Nurses", badge = "12" },
								{ id = "staff.roster.therapists", label = "Therapists", badge = "6" },
								{ id = "staff.roster.orderlies", label = "Orderlies", badge = "8" },
							},
						},
						{
							id = "staff.hire",
							label = "Hire",
							icon = "Briefcase",
							children = {
								{ id = "staff.hire.open", label = "Open positions", badge = "3", tone = "warn" },
								{ id = "staff.hire.applicants", label = "Review applicants" },
							},
						},
						{
							id = "staff.shifts",
							label = "Shifts & scheduling",
							icon = "ClipboardList",
							children = {
								{ id = "staff.shifts.today", label = "Today's rota" },
								{ id = "staff.shifts.gaps", label = "Uncovered shifts", badge = "2", tone = "crit" },
								{ id = "staff.shifts.overtime", label = "Overtime approvals" },
							},
						},
					},
				},
				{
					title = "Wellbeing",
					rows = {
						{
							id = "staff.morale",
							label = "Morale & burnout",
							icon = "Activity",
							badge = "68%",
							tone = "warn",
							children = {
								{ id = "staff.morale.atrisk", label = "At risk of burnout", badge = "3", tone = "crit" },
								{ id = "staff.morale.leave", label = "Leave requests", badge = "5" },
							},
						},
						{
							id = "staff.training",
							label = "Training & certification",
							icon = "ShieldCheck",
							children = {
								{ id = "staff.training.expiring", label = "Expiring certs", badge = "2", tone = "warn" },
								{ id = "staff.training.assign", label = "Assign training" },
							},
						},
					},
				},
			},
		},

		{
			id = "operations",
			title = "Operations",
			icon = "Wrench",
			groups = {
				{
					title = "Facility",
					rows = {
						{
							id = "ops.wards",
							label = "Wards & rooms",
							icon = "BedDouble",
							badge = occupancy ~= nil and (occupancy .. "%") or nil,
							tone = occupancy == nil and "neutral" or (occupancy > 90 and "crit" or "good"),
							children = {
								{ id = "ops.wards.a", label = "Ward A - 12/14" },
								{ id = "ops.wards.b", label = "Ward B - 16/16", badge = "full", tone = "crit" },
								{ id = "ops.wards.c", label = "Ward C - 8/14" },
								{ id = "ops.wards.d", label = "Ward D - 6/16" },
							},
						},
						{
							id = "ops.maintenance",
							label = "Maintenance",
							icon = "Wrench",
							badge = "3",
							tone = "warn",
							children = {
								{ id = "ops.maintenance.open", label = "Open work orders", badge = "3", tone = "warn" },
								{ id = "ops.maintenance.schedule", label = "Scheduled upkeep" },
							},
						},
						{
							id = "ops.supplies",
							label = "Supplies & pharmacy",
							icon = "Boxes",
							children = {
								{ id = "ops.supplies.low", label = "Low stock", badge = "4", tone = "warn" },
								{ id = "ops.supplies.order", label = "Place order" },
								{ id = "ops.supplies.controlled", label = "Controlled substances log" },
							},
						},
					},
				},
				{
					title = "Finance",
					rows = {
						{
							id = "ops.budget",
							label = "Budget",
							icon = "Coins",
							badge = d.budget,
							children = {
								{ id = "ops.budget.payroll", label = "Payroll" },
								{ id = "ops.budget.expenses", label = "Expenses" },
								{ id = "ops.budget.funding", label = "Funding & grants" },
							},
						},
						{ id = "ops.billing", label = "Billing & insurance", icon = "FileText" },
					},
				},
			},
		},

		{
			id = "reports",
			title = "Reports",
			icon = "Activity",
			groups = {
				{
					title = "Outcomes",
					rows = {
						{
							id = "reports.outcomes",
							label = "Treatment outcomes",
							icon = "Activity",
							children = {
								{ id = "reports.outcomes.recovery", label = "Recovery rate", badge = "61%", tone = "good" },
								{ id = "reports.outcomes.readmission", label = "Readmission rate", badge = "18%", tone = "warn" },
								{ id = "reports.outcomes.los", label = "Avg. length of stay", badge = "24d" },
							},
						},
						{ id = "reports.satisfaction", label = "Patient satisfaction", icon = "ClipboardList", badge = "3.9/5" },
					},
				},
				{
					title = "Compliance",
					rows = {
						{
							id = "reports.compliance",
							label = "Inspection readiness",
							icon = "ShieldCheck",
							badge = "amber",
							tone = "warn",
							children = {
								{ id = "reports.compliance.checklist", label = "Requirements checklist" },
								{ id = "reports.compliance.violations", label = "Outstanding findings", badge = "2", tone = "crit" },
							},
						},
						{ id = "reports.export", label = "Export report", icon = "FileText" },
					},
				},
			},
		},

		{
			id = "settings",
			title = "Settings",
			icon = "Settings",
			groups = {
				{
					title = "Facility",
					rows = {
						{
							id = "settings.policy",
							label = "Policies",
							icon = "ShieldCheck",
							children = {
								{ id = "settings.policy.visiting", label = "Visiting hours" },
								{ id = "settings.policy.restraint", label = "Restraint policy" },
								{ id = "settings.policy.admission", label = "Admission criteria" },
							},
						},
						{ id = "settings.name", label = "Facility details", icon = "FileText" },
					},
				},
			},
		},
	}
end

-------------------------------------------------------------------- widgets --

-- The slideout's badge family: always the dark neutral fill, tone on the
-- border and text only (different from the terminals' chips, per the TSX).
local BADGE_TONE = {
	neutral = { border = N700, text = N400 },
	good = { border = Color3.fromHex("#064e3b"), text = Color3.fromHex("#34d399") },
	warn = { border = Color3.fromHex("#78350f"), text = Color3.fromHex("#fbbf24") },
	crit = { border = Color3.fromHex("#7f1d1d"), text = Color3.fromHex("#f87171") },
}

local function badge(textValue, tone)
	local s = BADGE_TONE[tone or "neutral"] or BADGE_TONE.neutral
	return Create.el("TextLabel", {
		Name = "Badge",
		Text = tostring(textValue),
		Font = Theme.FONT,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = s.text,
		BackgroundColor3 = N900,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		LayoutOrder = 3,
		corner = Theme.RADIUS.pill,
		stroke = { color = s.border, transparency = 0 },
		padding = { 1, 8, 1, 8 },
	})
end

----------------------------------------------------------------- component ---

function AdminSlideout.mount(props)
	props = props or {}
	local role = props.role or "administration"
	local onAction = props.onAction or function() end
	local hotkey = props.hotkey
	if hotkey == nil then
		hotkey = "a"
	end

	-- Menu only exists for administration; every other role gets nothing,
	-- not even the trigger or the hotkey.
	if role ~= "administration" then
		local stub = Create.frame({ Name = "AdminSlideout", Visible = false, Parent = props.parent })
		return {
			root = stub,
			destroy = function()
				stub:Destroy()
			end,
		}
	end

	local sections = buildMenu(props.data or {})

	local root = Create.frame({
		Name = "AdminSlideout",
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 30,
	})

	local self = {
		root = root,
		_open = false,
		_sectionId = "overview",
		_expanded = {},
		_query = "",
		_conns = {},
		_alive = true,
	}

	------------------------------------------------------------ edge trigger --
	local tabLabel = Create.text({
		Name = "TabLabel",
		Text = "Admin",
		Font = Theme.FONT,
		TextSize = 12,
		TextColor3 = N50,
		TextTransparency = 1,
		Visible = false,
	})
	local edgeTab = Create.button({
		Name = "EdgeTab",
		BackgroundColor3 = Theme.BLACK,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 48, 0, 48),
		ZIndex = 31,
		corner = Theme.RADIUS.xl,
		stroke = { color = N800, transparency = 0 },
		padding = { 12, 12, 12, 12 },
		layout = { dir = "Horizontal", gap = 0, vAlign = "Center" },
		Parent = root,
	})
	local shieldIcon = Icons.label("ShieldCheck", 15, TEAL, 0)
	shieldIcon.AutomaticSize = Enum.AutomaticSize.None
	shieldIcon.Size = UDim2.new(0, 22, 0, 22)
	shieldIcon.Parent = edgeTab
	tabLabel.Parent = edgeTab

	Create.connect(edgeTab, "MouseEnter", function()
		-- label expands out of the tab on hover
		tabLabel.Visible = true
		Create.tween(tabLabel, { TextTransparency = 0 }, { time = 0.35 })
	end)
	Create.connect(edgeTab, "MouseLeave", function()
		Create.tween(tabLabel, { TextTransparency = 1 }, { time = 0.35 })
	end)

	--------------------------------------------------------------- backdrop --
	local backdrop = Create.button({
		Name = "Backdrop",
		BackgroundColor3 = Theme.BLACK,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Visible = false,
		ZIndex = 32,
		Parent = root,
	})

	------------------------------------------------------------------ panel --
	local panel = Create.frame({
		Name = "Panel",
		Position = UDim2.new(0, -(PANEL_W + 8), 0, 0),
		Size = UDim2.new(0, PANEL_W, 1, 0),
		ZIndex = 33,
		Parent = root,
	})

	-- icon rail
	local rail = Create.el("Frame", {
		Name = "Rail",
		BackgroundColor3 = Theme.BLACK,
		BorderSizePixel = 0,
		Size = UDim2.new(0, RAIL_W, 1, 0),
		ZIndex = 33,
		padding = { 16, 0, 16, 0 },
		layout = { dir = "Vertical", gap = 8, hAlign = "Center" },
		Parent = panel,
	})
	Create.el("Frame", {
		Name = "Logo",
		BackgroundColor3 = TEAL,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 28, 0, 28),
		LayoutOrder = 0,
		corner = Theme.RADIUS.lg,
		gradient = {
			rotation = 45,
			color = ColorSequence.new(TEAL, CYAN_600),
		},
		Parent = rail,
	})
	Create.el("Frame", {
		Name = "RailEdge",
		BackgroundColor3 = N800,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 34,
		Parent = rail,
	})

	-- detail column
	local detail = Create.el("Frame", {
		Name = "Detail",
		BackgroundColor3 = Theme.BLACK,
		BorderSizePixel = 0,
		Position = UDim2.new(0, RAIL_W, 0, 0),
		Size = UDim2.new(0, DETAIL_W, 1, 0),
		ZIndex = 33,
		padding = 16,
		layout = { dir = "Vertical", gap = 14 },
		Parent = panel,
	})

	local header = Create.frame({
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 36),
		Parent = detail,
	})
	local sectionTitle = Create.text({
		Name = "SectionTitle",
		Text = "Overview",
		Font = Theme.FONT_BOLD,
		TextSize = 18,
		TextColor3 = N50,
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Parent = header,
	})
	local closeBtn = Create.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0, 36, 0, 36),
		corner = 9,
		Parent = header,
	})
	Icons.label("X", 14, N400, 0).Parent = closeBtn

	-- search box
	local searchBox = Create.el("Frame", {
		Name = "SearchBox",
		BackgroundColor3 = N950,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 38),
		corner = 10,
		stroke = { color = N800, transparency = 0 },
		padding = { 0, 12, 0, 12 },
		layout = { dir = "Horizontal", gap = 8, vAlign = "Center" },
		Parent = detail,
	})
	local searchGlyph = Icons.label("Search", 12, N500, 0)
	searchGlyph.AutomaticSize = Enum.AutomaticSize.None
	searchGlyph.Size = UDim2.new(0, 16, 0, 16)
	searchGlyph.Parent = searchBox
	local searchInput = Create.el("TextBox", {
		Name = "SearchInput",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -24, 1, 0),
		Font = Theme.FONT,
		TextSize = Theme.TEXT.sm,
		TextColor3 = N50,
		PlaceholderText = "Search administration...",
		PlaceholderColor3 = N600,
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = searchBox,
	})

	-- scrolling body
	local body = Create.el("ScrollingFrame", {
		Name = "Body",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -208),
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Vertical", gap = 14 },
		Parent = detail,
	})
	local noMatches = Create.text({
		Name = "NoMatches",
		Text = "No matches.",
		Font = Theme.FONT,
		TextSize = Theme.TEXT.t13,
		TextColor3 = N500,
		Visible = false,
		Parent = body,
	})

	-- footer
	Create.el("Frame", {
		Name = "FooterRule",
		BackgroundColor3 = N900,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Parent = detail,
	})
	local footer = Create.frame({
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 44),
		layout = { dir = "Horizontal", gap = 10, vAlign = "Center" },
		Parent = detail,
	})
	local avatar = Create.el("Frame", {
		Name = "Avatar",
		BackgroundColor3 = N900,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 30, 0, 30),
		corner = Theme.RADIUS.pill,
		stroke = { color = N800, transparency = 0 },
		Parent = footer,
	})
	Icons.label("Users", 12, N400, 0).Parent = avatar
	Create.frame({
		Name = "Who",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Vertical", gap = 1 },
		children = {
			Create.text({
				Name = "Name",
				Text = "Administrator",
				Font = Theme.FONT,
				TextSize = Theme.TEXT.t13,
				TextColor3 = N50,
			}),
			Create.text({
				Name = "Access",
				Text = "Full access",
				Font = Theme.FONT,
				TextSize = Theme.TEXT.xs11,
				TextColor3 = TEAL,
			}),
		},
		Parent = footer,
	})

	------------------------------------------------------------- build rows --
	-- Everything pre-built once; section switching, search and expansion all
	-- toggle Visible. rowRecords powers the filter.
	local sectionFrames = {}
	local rowRecords = {}

	for _, section in ipairs(sections) do
		local sectionFrame = Create.frame({
			Name = "Section_" .. section.id,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0),
			Visible = false,
			layout = { dir = "Vertical", gap = 14 },
			Parent = body,
		})
		sectionFrames[section.id] = sectionFrame

		for _, group in ipairs(section.groups) do
			local groupFrame = Create.frame({
				Name = "Group",
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 0),
				layout = { dir = "Vertical", gap = 2 },
				Parent = sectionFrame,
			})
			Create.text({
				Name = "GroupTitle",
				Text = group.title,
				Font = Theme.FONT,
				TextSize = 12,
				TextColor3 = N500,
				Parent = groupFrame,
			})

			for _, row in ipairs(group.rows) do
				local hasKids = row.children ~= nil and #row.children > 0

				local rowChildren = {}
				local rowIcon = Icons.label(row.icon or "FileText", 13, N300, 0)
				rowIcon.AutomaticSize = Enum.AutomaticSize.None
				rowIcon.Size = UDim2.new(0, 18, 0, 18)
				rowIcon.LayoutOrder = 1
				table.insert(rowChildren, rowIcon)
				local rowLabel = Create.text({
					Name = "RowLabel",
					Text = row.label,
					Font = Theme.FONT,
					TextSize = Theme.TEXT.sm,
					TextColor3 = N50,
					LayoutOrder = 2,
				})
				table.insert(rowChildren, rowLabel)
				if row.badge ~= nil then
					table.insert(rowChildren, badge(row.badge, row.tone))
				end
				local chevron
				if hasKids then
					chevron = Icons.chevron(10, N400, 0)
					chevron.LayoutOrder = 4
					table.insert(rowChildren, chevron)
				end

				local rowBtn = Create.button({
					Name = "Row_" .. row.id,
					Size = UDim2.new(1, 0, 0, 38),
					corner = 10,
					padding = { 0, 12, 0, 12 },
					layout = { dir = "Horizontal", gap = 12, vAlign = "Center" },
					children = rowChildren,
					Parent = groupFrame,
				})
				Create.connect(rowBtn, "MouseEnter", function()
					rowBtn.BackgroundColor3 = N800
					rowBtn.BackgroundTransparency = 0
				end)
				Create.connect(rowBtn, "MouseLeave", function()
					rowBtn.BackgroundTransparency = 1
				end)

				local kidsFrame
				if hasKids then
					kidsFrame = Create.frame({
						Name = "Children_" .. row.id,
						AutomaticSize = Enum.AutomaticSize.Y,
						Size = UDim2.new(1, 0, 0, 0),
						Visible = false,
						layout = { dir = "Vertical", gap = 0 },
						Parent = groupFrame,
					})
					for _, child in ipairs(row.children) do
						local kidChildren = {
							Create.el("Frame", {
								Name = "Bullet",
								BackgroundColor3 = N600,
								BorderSizePixel = 0,
								Size = UDim2.new(0, 5, 0, 5),
								LayoutOrder = 1,
								corner = 2,
							}),
							Create.text({
								Name = "ChildLabel",
								Text = child.label,
								Font = Theme.FONT,
								TextSize = 13,
								TextColor3 = N400,
								LayoutOrder = 2,
							}),
						}
						if child.badge ~= nil then
							table.insert(kidChildren, badge(child.badge, child.tone))
						end
						local kidBtn = Create.button({
							Name = "Child_" .. child.id,
							Size = UDim2.new(1, 0, 0, 34),
							corner = 9,
							padding = { 0, 12, 0, 42 },
							layout = { dir = "Horizontal", gap = 8, vAlign = "Center" },
							children = kidChildren,
							Parent = kidsFrame,
						})
						local kidLabel = kidBtn:FindFirstChild("ChildLabel")
						Create.connect(kidBtn, "MouseEnter", function()
							kidBtn.BackgroundColor3 = N800
							kidBtn.BackgroundTransparency = 0
							kidLabel.TextColor3 = N50
						end)
						Create.connect(kidBtn, "MouseLeave", function()
							kidBtn.BackgroundTransparency = 1
							kidLabel.TextColor3 = N400
						end)
						Create.connect(kidBtn, "Activated", function()
							onAction(child.id)
						end)
					end
				end

				Create.connect(rowBtn, "Activated", function()
					if hasKids then
						self._expanded[row.id] = not self._expanded[row.id] or nil
						kidsFrame.Visible = self._expanded[row.id] == true
						if chevron then
							Create.tween(chevron, { Rotation = kidsFrame.Visible and 180 or 0 }, { time = 0.35 })
						end
					else
						onAction(row.id)
					end
				end)

				table.insert(rowRecords, {
					sectionId = section.id,
					row = row,
					btn = rowBtn,
					kidsFrame = kidsFrame,
					groupFrame = groupFrame,
				})
			end
		end
	end

	------------------------------------------------------- search + section --
	local function applyFilter()
		local q = string.lower((self._query or ""):gsub("^%s+", ""):gsub("%s+$", ""))
		local anyVisible = false
		for _, rec in ipairs(rowRecords) do
			if rec.sectionId == self._sectionId then
				local match = true
				if q ~= "" then
					match = string.find(string.lower(rec.row.label), q, 1, true) ~= nil
					if not match and rec.row.children then
						for _, child in ipairs(rec.row.children) do
							if string.find(string.lower(child.label), q, 1, true) then
								match = true
								break
							end
						end
					end
				end
				rec.btn.Visible = match
				if rec.kidsFrame then
					rec.kidsFrame.Visible = match and self._expanded[rec.row.id] == true
				end
				if match then
					anyVisible = true
				end
			end
		end
		-- a group survives only if something in it matched
		for _, rec in ipairs(rowRecords) do
			if rec.sectionId == self._sectionId then
				local groupHasVisible = false
				for _, other in ipairs(rowRecords) do
					if other.groupFrame == rec.groupFrame and other.btn.Visible then
						groupHasVisible = true
						break
					end
				end
				rec.groupFrame.Visible = groupHasVisible
			end
		end
		noMatches.Visible = not anyVisible
	end

	local railButtons = {}
	local function setSection(id)
		self._sectionId = id
		self._query = ""
		searchInput.Text = ""
		for sid, frame in pairs(sectionFrames) do
			frame.Visible = sid == id
		end
		for _, sec in ipairs(sections) do
			if sec.id == id then
				sectionTitle.Text = sec.title
			end
		end
		for sid, btn in pairs(railButtons) do
			btn.BackgroundTransparency = sid == id and 0 or 1
			local glyph = btn:FindFirstChildOfClass("TextLabel")
			if glyph then
				glyph.TextColor3 = sid == id and N50 or N500
			end
		end
		applyFilter()
	end

	for _, section in ipairs(sections) do
		local btn = Create.button({
			Name = "Rail_" .. section.id,
			BackgroundColor3 = N800,
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 40, 0, 40),
			corner = 10,
			Parent = rail,
		})
		Icons.label(section.icon, 13, N500, 0).Parent = btn
		railButtons[section.id] = btn
		Create.connect(btn, "Activated", function()
			setSection(section.id)
		end)
		Create.connect(btn, "MouseEnter", function()
			if self._sectionId ~= section.id then
				btn.BackgroundTransparency = 0.4
			end
		end)
		Create.connect(btn, "MouseLeave", function()
			if self._sectionId ~= section.id then
				btn.BackgroundTransparency = 1
			end
		end)
	end

	Create.connect(searchInput, "Changed", function(prop)
		if prop == "Text" then
			self._query = searchInput.Text
			applyFilter()
		end
	end)

	------------------------------------------------------------- open/close --
	local function setOpen(open)
		if self._open == open then
			return
		end
		self._open = open
		backdrop.Visible = true
		edgeTab.Visible = not open
		if open then
			Create.tween(backdrop, { BackgroundTransparency = 0.45 }, { time = 0.4 })
			Create.tween(panel, { Position = UDim2.new(0, 0, 0, 0) }, Theme.SPRING)
		else
			Create.tween(backdrop, { BackgroundTransparency = 1 }, { time = 0.4 })
			Create.tween(panel, { Position = UDim2.new(0, -(PANEL_W + 8), 0, 0) }, Theme.SPRING)
			Create.delay(0.4, function()
				if self._alive and not self._open then
					backdrop.Visible = false
				end
			end)
		end
	end

	Create.connect(edgeTab, "Activated", function()
		setOpen(true)
	end)
	Create.connect(backdrop, "Activated", function()
		setOpen(false)
	end)
	Create.connect(closeBtn, "Activated", function()
		setOpen(false)
	end)

	-- hotkey toggle; the engine menu opening closes it (the Escape stand-in)
	local uis = Create.service("UserInputService")
	if uis and hotkey and hotkey ~= false then
		local ok, keyCode = pcall(function()
			return Enum.KeyCode[string.upper(tostring(hotkey))]
		end)
		if ok and keyCode then
			table.insert(self._conns, Create.connect(uis, "InputBegan", function(input, gameProcessed)
				if gameProcessed then
					return
				end
				if input.KeyCode == keyCode then
					setOpen(not self._open)
				end
			end))
		end
	end
	local guiService = Create.service("GuiService")
	if guiService then
		table.insert(self._conns, Create.connect(guiService, "MenuOpened", function()
			setOpen(false)
		end))
	end

	------------------------------------------------------------------ mount --
	setSection("overview")
	root.Parent = props.parent
	if props.defaultOpen then
		setOpen(true)
	end

	return {
		root = root,
		open = function()
			setOpen(true)
		end,
		close = function()
			setOpen(false)
		end,
		isOpen = function()
			return self._open
		end,
		setSection = setSection,
		search = function(q)
			searchInput.Text = q
			self._query = q
			applyFilter()
		end,
		destroy = function()
			self._alive = false
			for _, c in ipairs(self._conns) do
				if c then
					pcall(function()
						c:Disconnect()
					end)
				end
			end
			root:Destroy()
		end,
	}
end

-- The TSX usage example ("census: 42, capacity: 60, ..."), filled out, and
-- opened on M in the demo scene: the web default "a" is strafe-left here.
function AdminSlideout.demo()
	return {
		role = "administration",
		hotkey = "m",
		data = {
			census = 42,
			capacity = 60,
			staffOnShift = 14,
			staffTotal = 30,
			openIncidents = 2,
			budget = "$1.2M",
		},
	}
end

return AdminSlideout
