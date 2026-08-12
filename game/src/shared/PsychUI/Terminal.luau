--[[
	Terminal.luau
	---------------------------------------------------------------------------
	The station bar. Seven roles render through this one framework because the
	web components deliberately shared their geometry - "the difference is
	authority, not layout". A menu module supplies content; this supplies:

	    identity block     icon tile in the role accent, title, meta pills
	    nav tabs           label + optional count chip + chevron; the hover
	                       pill GLIDES between tabs (the layoutId trick,
	                       rebuilt with one tweened Frame)
	    dropdown panels    multi-column, wrapping, pre-built and toggled;
	                       fade/rise on open, chevron rotates 180
	    clampIntoView      panels measure themselves and nudge back inside
	                       the viewport (pad 12), re-applied on resize
	    signed-in block    name + accent subtitle + avatar tile, flush right
	    close behaviour    hover-out (tab and panel form one hover zone,
	                       bridged across the 8px gap), opening another tab,
	                       or the Roblox menu opening (the Escape equivalent -
	                       Esc itself is reserved by the engine)

	Panels live on a full-screen passive overlay, not inside the bar, so the
	bar's auto-layout never stretches around an open dropdown.

	mount(props):
	    parent    ScreenGui / Frame
	    accent    Color3 (the role token)
	    identity  { icon, title, pills = { {text, style="meta"|"accent"|...} } }
	    signedIn  { name, subtitle, icon }
	    nav       { { id, label, badge?, tone?, columns = { { title,
	                entries = { <Widgets.entryRow entry>, ... } } }? }, ... }
	              (no columns = the tab itself is the action)
	    onAction  fn(dottedId)
	returns { root, overlay, openTab(id), closeAll(), isOpen(id), destroy() }
]]

local Create = require(script.Parent.Create)
local Theme = require(script.Parent.Theme)
local Icons = require(script.Parent.Icons)
local Widgets = require(script.Parent.Widgets)

local Terminal = {}

local BAR_HEIGHT = 48
local PANEL_GAP = 8 -- pt-2
local CLAMP_PAD = 12

local function viewportWidth(root)
	-- ScreenGui AbsoluteSize when available; generous fallback headless.
	local ok, size = pcall(function()
		local sg = root:FindFirstAncestorOfClass("ScreenGui")
		return sg and sg.AbsoluteSize.X or nil
	end)
	if ok and size and size > 0 then
		return size
	end
	return 1920
end

function Terminal.mount(props)
	local accent = props.accent
	local onAction = props.onAction or function() end

	----------------------------------------------------------- identity ----
	local identityChildren = {}
	local iconTile = Create.el("Frame", {
		Name = "RoleTile",
		BackgroundColor3 = accent,
		BackgroundTransparency = 0.85, -- bg-accent/15
		BorderSizePixel = 0,
		Size = UDim2.new(0, 28, 0, 28),
		corner = Theme.RADIUS.md,
	})
	Icons.label(props.identity.icon, 14, accent, 0).Parent = iconTile
	table.insert(identityChildren, iconTile)
	table.insert(
		identityChildren,
		Create.text({
			Name = "RoleTitle",
			Text = props.identity.title,
			Font = Theme.FONT_MEDIUM,
			TextSize = Theme.TEXT.sm,
			TextColor3 = Theme.WHITE,
		})
	)
	for _, pill in ipairs(props.identity.pills or {}) do
		local inst
		if pill.style == "accent" then
			inst = Widgets.accentChip(pill.text, accent)
		else
			inst = Widgets.tag(pill.text, pill.style or "meta", { upper = false, radius = 4 })
		end
		table.insert(identityChildren, inst)
	end
	local identity = Create.frame({
		Name = "Identity",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		layout = { dir = "Horizontal", gap = 10, vAlign = "Center" },
		children = identityChildren,
	})

	----------------------------------------------------------- signed in ----
	local signedIn
	if props.signedIn then
		local textCol = Create.frame({
			Name = "Who",
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.new(0, 0, 0, 0),
			layout = { dir = "Vertical", gap = 1, hAlign = "Right" },
			children = {
				Create.text({
					Name = "Name",
					Text = props.signedIn.name,
					Font = Theme.FONT,
					TextSize = Theme.TEXT.t13,
					TextColor3 = Theme.WHITE,
					TextXAlignment = Enum.TextXAlignment.Right,
				}),
				Create.text({
					Name = "Subtitle",
					Text = props.signedIn.subtitle or "",
					Font = Theme.FONT,
					TextSize = Theme.TEXT.xs11,
					TextColor3 = accent,
					TextXAlignment = Enum.TextXAlignment.Right,
				}),
			},
		})
		local avatar = Create.el("Frame", {
			Name = "Avatar",
			BackgroundColor3 = Theme.WHITE,
			BackgroundTransparency = Theme.whiteT(5),
			BorderSizePixel = 0,
			Size = UDim2.new(0, 32, 0, 32),
			corner = Theme.RADIUS.pill,
			stroke = { color = Theme.WHITE, transparency = Theme.whiteT(15) },
		})
		Icons.label(props.signedIn.icon or "Users", 14, Theme.WHITE, Theme.whiteT(70)).Parent = avatar
		signedIn = Create.frame({
			Name = "SignedIn",
			AutomaticSize = Enum.AutomaticSize.X,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -Theme.bar.padX, 0.5, 0),
			Size = UDim2.new(0, 0, 0, 36),
			layout = { dir = "Horizontal", gap = 10, vAlign = "Center" },
			children = { textCol, avatar },
		})
	end

	------------------------------------------------------------- root bar ----
	local navHolder = Create.frame({
		Name = "Nav",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		layout = { dir = "Horizontal", gap = 0, vAlign = "Center" },
	})

	local leftFlow = Create.frame({
		Name = "LeftFlow",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(0, Theme.bar.padX, 0, 0),
		layout = { dir = "Horizontal", gap = 8, vAlign = "Center" },
		children = { identity, navHolder },
	})

	local contentRow = Create.frame({
		Name = "Content",
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
		children = { leftFlow },
	})
	if signedIn then
		signedIn.Parent = contentRow
	end

	local borderLine = Create.el("Frame", {
		Name = "BorderBottom",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = Theme.bar.borderT,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
	})

	local root = Create.el("Frame", {
		Name = props.name or "Terminal",
		BackgroundColor3 = Theme.bar.bg,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT + 1),
		layout = { dir = "Vertical", gap = 0 },
		children = { contentRow, borderLine },
	})

	-- Panels overlay: full-screen, passive; never blocks input by itself.
	local overlay = Create.frame({
		Name = (props.name or "Terminal") .. "Panels",
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 10,
	})

	-- The glide pill (the layoutId shared-layout element).
	local hoverPill = Create.el("Frame", {
		Name = "HoverPill",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = Theme.whiteT(10),
		BorderSizePixel = 0,
		Visible = false,
		corner = Theme.RADIUS.pill,
		Parent = navHolder,
	})

	--------------------------------------------------------------- state ----
	local self = {
		root = root,
		overlay = overlay,
		_alive = true,
		_tabs = {},
		_openId = nil,
		_hoverTab = nil,
		_hoverPanel = nil,
		_conns = {},
	}

	local function tabRecord(id)
		for _, t in ipairs(self._tabs) do
			if t.id == id then
				return t
			end
		end
		return nil
	end

	local function movePillTo(t)
		local navPos = Create.absPos(navHolder)
		local pos = Create.absPos(t.button)
		local size = Create.absSize(t.button)
		local target = UDim2.new(0, pos.X - navPos.X, 0.5, 0)
		local targetSize = UDim2.new(0, size.X, 0, size.Y)
		hoverPill.AnchorPoint = Vector2.new(0, 0.5)
		if not hoverPill.Visible then
			hoverPill.Position = target
			hoverPill.Size = targetSize
			hoverPill.Visible = true
		else
			Create.tween(hoverPill, { Position = target, Size = targetSize }, Theme.HOVER_GLIDE)
		end
	end

	local function clampPanel(t)
		local holder = t.holder
		local vw = viewportWidth(root)
		local pos = Create.absPos(holder).X
		local width = Create.absSize(holder).X
		local dx = 0
		if pos + width > vw - CLAMP_PAD then
			dx = (vw - CLAMP_PAD) - (pos + width)
		end
		if pos + dx < CLAMP_PAD then
			dx = CLAMP_PAD - pos
		end
		if dx ~= 0 then
			holder.Position = holder.Position + UDim2.new(0, dx, 0, 0)
		end
	end

	local function positionPanel(t)
		-- under its tab, bridging the 8px gap inside the holder's padding
		local barBottom = Create.absPos(root).Y + BAR_HEIGHT
		local tabX = Create.absPos(t.button).X
		local overlayPos = Create.absPos(overlay)
		t.holder.Position = UDim2.new(0, tabX - overlayPos.X, 0, barBottom - overlayPos.Y)
		-- cap: max-w-[calc(100vw-24px)]
		local cap = t.panel:FindFirstChildOfClass("UISizeConstraint")
		if cap then
			cap.MaxSize = Vector2.new(math.max(300, viewportWidth(root) - 2 * CLAMP_PAD), math.huge)
		end
	end

	local function closeTab(t)
		if not t.open then
			return
		end
		t.open = false
		Create.tween(t.panel, { GroupTransparency = 1 }, Theme.PANEL_FADE)
		if t.chevron then
			Create.tween(t.chevron, { Rotation = 0 }, Theme.CHEVRON)
		end
		local id = t.id
		Create.delay(Theme.PANEL_FADE.time, function()
			if not self._alive then
				return
			end
			if not t.open then
				t.holder.Visible = false
			end
			if self._openId == id and not t.open then
				self._openId = nil
			end
		end)
	end

	local function openTab(t)
		if t.open or not t.panel then
			return
		end
		local prev = self._openId and tabRecord(self._openId)
		if prev and prev ~= t then
			closeTab(prev)
		end
		self._openId = t.id
		t.open = true
		positionPanel(t)
		t.holder.Visible = true
		t.panel.GroupTransparency = 1
		Create.tween(t.panel, { GroupTransparency = 0 }, Theme.PANEL_FADE)
		if t.chevron then
			Create.tween(t.chevron, { Rotation = 180 }, Theme.CHEVRON)
		end
		movePillTo(t)
		-- measure after layout, then nudge back on screen
		Create.defer(function()
			if self._alive and t.open then
				clampPanel(t)
			end
		end)
	end

	local function evaluateHover()
		-- close when the pointer is on neither the tab nor its panel
		Create.delay(0.05, function()
			if not self._alive then
				return
			end
			local keep = self._hoverTab or self._hoverPanel
			for _, t in ipairs(self._tabs) do
				if t.open and t.id ~= keep then
					closeTab(t)
				end
			end
			-- pill lingers only while a tab is hovered or a panel is open
			if not self._openId and (not keep or not self._hoverTab) then
				hoverPill.Visible = false
			end
		end)
	end

	local function closeAll()
		self._hoverTab = nil
		self._hoverPanel = nil
		for _, t in ipairs(self._tabs) do
			closeTab(t)
		end
		hoverPill.Visible = false
	end

	------------------------------------------------------------- build tabs --
	for _, item in ipairs(props.nav) do
		local tabChildren = {}
		table.insert(
			tabChildren,
			Create.text({
				Name = "TabLabel",
				Text = item.label,
				Font = Theme.FONT,
				TextSize = Theme.TEXT.sm,
				TextColor3 = Theme.WHITE,
				TextTransparency = Theme.whiteT(60),
				ZIndex = 2,
			})
		)
		if item.badge ~= nil then
			local chip = Widgets.chip(item.badge, item.tone)
			chip.ZIndex = 2
			table.insert(tabChildren, chip)
		end
		local chevron
		if item.columns then
			chevron = Icons.chevron(10, Theme.WHITE, Theme.whiteT(60))
			chevron.ZIndex = 2
			table.insert(tabChildren, chevron)
		end

		local button = Create.button({
			Name = "Tab_" .. item.id,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 0, 32),
			ZIndex = 2,
			layout = { dir = "Horizontal", gap = 6, vAlign = "Center" },
			padding = { 6, 14, 6, 14 },
			children = tabChildren,
			Parent = navHolder,
		})
		local tabLabel = button:FindFirstChild("TabLabel")

		local t = {
			id = item.id,
			item = item,
			button = button,
			chevron = chevron,
			open = false,
		}

		-- panel, pre-built once
		if item.columns then
			local columns = {}
			for _, col in ipairs(item.columns) do
				local rows = {}
				for _, entry in ipairs(col.entries) do
					table.insert(
						rows,
						Widgets.entryRow(entry, {
							onAction = onAction,
							afterAction = closeAll,
						})
					)
				end
				table.insert(
					columns,
					Create.frame({
						Name = "Col_" .. col.title,
						AutomaticSize = Enum.AutomaticSize.XY,
						Size = UDim2.new(0, 0, 0, 0),
						layout = { dir = "Vertical", gap = 14 },
						children = {
							Widgets.columnHeader(col.title),
							Create.frame({
								Name = "Entries",
								AutomaticSize = Enum.AutomaticSize.XY,
								Size = UDim2.new(0, 0, 0, 0),
								layout = { dir = "Vertical", gap = 20 },
								children = rows,
							}),
						},
					})
				)
			end

			local panel = Create.el("CanvasGroup", {
				Name = "Panel_" .. item.id,
				BackgroundColor3 = Theme.panel.bg,
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.new(0, 0, 0, 0),
				GroupTransparency = 1,
				corner = Theme.panel.radius,
				stroke = { color = Theme.WHITE, transparency = Theme.panel.strokeT },
				padding = Theme.panel.pad,
				layout = { dir = "Horizontal", gap = 32, wraps = true, vAlign = "Top" },
				maxSize = Vector2.new(1896, math.huge),
				children = columns,
			})

			-- holder bridges the tab->panel gap so hover survives the trip
			local holder = Create.frame({
				Name = "Holder_" .. item.id,
				AutomaticSize = Enum.AutomaticSize.XY,
				Size = UDim2.new(0, 0, 0, 0),
				Visible = false,
				padding = { PANEL_GAP, 0, 0, 0 },
				children = { panel },
				Parent = overlay,
			})
			t.panel = panel
			t.holder = holder

			Create.connect(holder, "MouseEnter", function()
				self._hoverPanel = item.id
			end)
			Create.connect(holder, "MouseLeave", function()
				if self._hoverPanel == item.id then
					self._hoverPanel = nil
				end
				evaluateHover()
			end)
		end

		Create.connect(button, "MouseEnter", function()
			self._hoverTab = item.id
			if tabLabel then
				Create.tween(tabLabel, { TextTransparency = 0 }, { time = 0.3 })
			end
			movePillTo(t)
			if item.columns then
				openTab(t)
			end
		end)
		Create.connect(button, "MouseLeave", function()
			if self._hoverTab == item.id then
				self._hoverTab = nil
			end
			if tabLabel then
				Create.tween(tabLabel, { TextTransparency = Theme.whiteT(60) }, { time = 0.3 })
			end
			evaluateHover()
		end)
		Create.connect(button, "Activated", function()
			if not item.columns then
				onAction(item.id)
				closeAll()
				return
			end
			if t.open then
				closeTab(t)
			else
				openTab(t)
			end
		end)

		table.insert(self._tabs, t)
	end

	-- The engine menu opening is the Escape equivalent: close everything.
	local guiService = Create.service("GuiService")
	if guiService then
		table.insert(self._conns, Create.connect(guiService, "MenuOpened", closeAll))
	end

	root.Parent = props.parent
	overlay.Parent = props.parent

	--------------------------------------------------------------- handle ----
	return {
		root = root,
		overlay = overlay,
		openTab = function(id)
			local t = tabRecord(id)
			if t then
				openTab(t)
			end
		end,
		closeAll = closeAll,
		isOpen = function(id)
			local t = tabRecord(id)
			return t ~= nil and t.open == true
		end,
		panelFor = function(id)
			local t = tabRecord(id)
			return t and t.panel or nil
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
			overlay:Destroy()
		end,
	}
end

return Terminal
