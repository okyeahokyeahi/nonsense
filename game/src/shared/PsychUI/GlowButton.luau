--[[
	GlowButton.luau
	---------------------------------------------------------------------------
	The glow-button treatment from interaction-prompt.tsx, rebuilt from frames:

	    Glow (rest)      soft bottom light, fades OUT as the button lights
	    Glow (hover/hold) wider, brighter bottom light, fades IN
	    Fill             1px-inset black frame - turns the glow layers into a
	                     hairline bottom edge, exactly the web construction
	    Meter            hold progress, clipped inside the fill, with a 2px
	                     leading edge line and a completion flash
	    Content          keycap + label + trailing arrow that nudges

	The defining behaviour survives intact: HOLD PROGRESS DRIVES THE GLOW -
	the button physically brightens the longer you hold it. Hover alone still
	lights it fully (web: group-hover opacity, 1200ms crossfade).

	What the engine cannot give without uploaded image assets: the radial
	shape and the blur spill outside the button. The bottom-weighted gradient
	ramps are the closest honest approximation.

	new(opts):
	    label, keyHint ("E" | false), icon ("ArrowRight" | false),
	    minWidth (180), interactive (true: wires its own hover)
	returns handle:
	    root (TextButton), setProgress(p, holding), setHovered(b), flash(),
	    setDisabled(b), setLabel(text), destroy()
]]

local Create = require(script.Parent.Create)
local Theme = require(script.Parent.Theme)
local Icons = require(script.Parent.Icons)
local Widgets = require(script.Parent.Widgets)

local GlowButton = {}

local function bottomGlow(name, widthScale, heightScale, peakTransparency)
	-- a bottom-anchored, bottom-bright vertical ramp
	return Create.el("Frame", {
		Name = name,
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = peakTransparency,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(widthScale, 0, heightScale, 0),
		ZIndex = 1,
		corner = Theme.RADIUS.lg,
		gradient = {
			rotation = 90, -- runs top -> bottom
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
		},
	})
end

function GlowButton.new(opts)
	opts = opts or {}
	local minWidth = opts.minWidth or 180

	local root = Create.button({
		Name = "GlowButton",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 0.95, -- rgba(255,255,255,0.05)
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, minWidth, 0, 50),
		corner = Theme.RADIUS.lg,
	})

	-- glow layers (peak alpha ~= what blur(15px) left on screen)
	local glowRest = bottomGlow("GlowRest", 0.35, 0.6, 0.55)
	glowRest.Parent = root
	local glowHover = bottomGlow("GlowHover", 0.95, 1, 0.35)
	glowHover.Parent = root

	-- fill: 1px inset, black; everything bright shows only at the rim
	local fill = Create.el("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.BLACK,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 0, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ClipsDescendants = true,
		ZIndex = 2,
		corner = Theme.RADIUS.lg - 1,
		Parent = root,
	})

	-- hold meter, clipped inside the fill
	local meter = Create.el("Frame", {
		Name = "Meter",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 0, 1, 0),
		ZIndex = 3,
		gradient = {
			rotation = 0, -- brighter toward the leading edge
			transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.6),
				NumberSequenceKeypoint.new(1, 0),
			}),
		},
		Parent = fill,
	})
	local edge = Create.el("Frame", {
		Name = "Edge",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 2, 1, 0),
		Visible = false,
		ZIndex = 4,
		Parent = fill,
	})
	local flashFrame = Create.el("Frame", {
		Name = "Flash",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 5,
		Parent = fill,
	})

	-- content row
	local contentChildren = {}
	local keycap
	if opts.keyHint then
		keycap = Widgets.keycap(opts.keyHint)
		keycap.inst.ZIndex = 7
		table.insert(contentChildren, keycap.inst)
	end
	local labelText = Create.text({
		Name = "Label",
		Text = opts.label or "Inspect",
		Font = Theme.FONT_MEDIUM,
		TextSize = Theme.TEXT.md,
		TextColor3 = Theme.WHITE,
		ZIndex = 7,
	})
	table.insert(contentChildren, labelText)
	local iconHolder, iconLabel
	if opts.icon ~= false then
		iconLabel = Icons.label(opts.icon or "ArrowRight", 15, Theme.WHITE, 0)
		iconLabel.ZIndex = 7
		iconHolder = Create.frame({
			Name = "IconHolder",
			Size = UDim2.new(0, 16, 0, 16),
			children = { iconLabel },
		})
		table.insert(contentChildren, iconHolder)
	end
	local content = Create.frame({
		Name = "Content",
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 6,
		layout = { dir = "Horizontal", gap = 8, hAlign = "Center", vAlign = "Center" },
		padding = { 0, 24, 0, 24 },
		children = contentChildren,
		Parent = root,
	})

	local self = {
		root = root,
		_progress = 0,
		_hovered = false,
		_disabled = false,
		_hoverTweens = {},
	}

	local function cancelHoverTweens()
		for _, tw in ipairs(self._hoverTweens) do
			pcall(function()
				tw:Cancel()
			end)
		end
		self._hoverTweens = {}
	end

	-- lit 0..1 -> layer opacities. rest fades out as hover/hold fades in.
	local function applyLit(lit, animated)
		local restT = 0.55 + 0.45 * lit -- peak 0.55 -> gone
		local hoverT = 0.35 + 0.65 * (1 - lit) -- gone -> peak 0.35
		if animated then
			-- web: 1200ms ease crossfade on hover
			table.insert(self._hoverTweens, Create.tween(glowRest, { BackgroundTransparency = restT }, { time = 1.2, style = "Sine" }))
			table.insert(self._hoverTweens, Create.tween(glowHover, { BackgroundTransparency = hoverT }, { time = 1.2, style = "Sine" }))
		else
			glowRest.BackgroundTransparency = restT
			glowHover.BackgroundTransparency = hoverT
		end
	end
	applyLit(0, false)

	function self.setProgress(p, holding)
		self._progress = p
		meter.Size = UDim2.new(p, 0, 1, 0)
		edge.Visible = p > 0.01 and p < 1
		edge.Position = UDim2.new(p, -1, 0, 0)
		if not self._hovered then
			cancelHoverTweens()
			applyLit(p, false)
		end
		if keycap then
			keycap.setLit(holding == true)
		end
		if iconLabel then
			-- holding nudges the arrow with the progress
			iconLabel.Position = UDim2.new(0, holding and math.floor(p * 4 + 0.5) or 0, 0, 0)
		end
	end

	function self.setHovered(h)
		self._hovered = h
		cancelHoverTweens()
		applyLit(h and 1 or self._progress, true)
		if iconLabel and self._progress == 0 then
			Create.tween(iconLabel, { Position = UDim2.new(0, h and 4 or 0, 0, 0) }, { time = 0.3 })
		end
	end

	function self.flash()
		flashFrame.BackgroundTransparency = 0.86
		Create.tween(flashFrame, { BackgroundTransparency = 1 }, { time = 0.3 })
	end

	function self.setDisabled(d)
		self._disabled = d
		root.Active = not d
		-- disabled:opacity-40
		labelText.TextTransparency = d and 0.6 or 0
		if iconLabel then
			iconLabel.TextTransparency = d and 0.6 or 0
		end
		if keycap then
			keycap.inst.TextTransparency = d and 0.75 or 0.25
		end
	end

	function self.setLabel(text)
		labelText.Text = text
	end

	function self.destroy()
		cancelHoverTweens()
		root:Destroy()
	end

	if opts.interactive ~= false then
		Create.connect(root, "MouseEnter", function()
			if not self._disabled then
				self.setHovered(true)
			end
		end)
		Create.connect(root, "MouseLeave", function()
			self.setHovered(false)
		end)
	end

	return self
end

return GlowButton
