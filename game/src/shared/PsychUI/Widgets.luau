--[[
	Widgets.luau
	---------------------------------------------------------------------------
	The small shared vocabulary every menu speaks:

	    chip          count chip - rounded-full, tone-coloured, tabular
	    tag           uppercase status pill (risk/legal/mood/obs, bands,
	                  blockers, outcomes) with named or custom styles
	    accentChip    a chip in a role's own colour family (on call,
	                  involuntary, requiredBy drug tags)
	    keycap        the kbd hint on prompts; lights up while held
	    entryRow      a dropdown panel entry - icon tile, label line with
	                  markers, description; hover inverts the tile
	    columnHeader  panel column title

	Severity colours appear ONLY here in chips/tags/toned tiles; role accents
	never do - that separation is the palette rule from Tokens.luau.
]]

local Create = require(script.Parent.Create)
local Theme = require(script.Parent.Theme)
local Icons = require(script.Parent.Icons)

local Widgets = {}

----------------------------------------------------------------------- chip --

-- Count chip: `rounded-full border px-1.5 text-[10.5px] font-medium`.
-- tone nil/neutral -> white treatment. Returns a TextLabel.
function Widgets.chip(textValue, tone)
	local s = Theme.toneChip[tone or "neutral"] or Theme.toneChip.neutral
	return Create.el("TextLabel", {
		Name = "Chip",
		Text = tostring(textValue),
		Font = Theme.FONT_MEDIUM,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = s.text,
		TextTransparency = s.textT or 0,
		BackgroundColor3 = s.bg,
		BackgroundTransparency = s.bgT,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		corner = Theme.RADIUS.pill,
		stroke = { color = s.border, transparency = s.borderT },
		padding = { 2, 6, 2, 6 },
	})
end

------------------------------------------------------------------------ tag --

-- Named tag styles. Custom styles pass a table of the same shape.
local TAG_STYLES = {
	neutral = Theme.toneChip.neutral,
	good = Theme.toneChip.good,
	warn = Theme.toneChip.warn,
	crit = Theme.toneChip.crit,
	violet = Theme.violetChip,
	-- plain outline: border-white/15 bg-white/5 text-white/70
	outline = Theme.toneChip.neutral,
	-- washed outline for meta pills: border-white/10 text-white/60
	meta = {
		border = Theme.WHITE,
		borderT = Theme.whiteT(10),
		bg = Theme.WHITE,
		bgT = 1,
		text = Theme.WHITE,
		textT = Theme.whiteT(60),
	},
}

-- Status pill: uppercase, tracked. opts: { mono=true (9.5px band look),
-- radius=n (bands use 3), upper=false to keep case }.
function Widgets.tag(textValue, style, opts)
	opts = opts or {}
	local s = (type(style) == "table" and style) or TAG_STYLES[style or "outline"] or TAG_STYLES.outline
	local upper = opts.upper ~= false
	return Create.el("TextLabel", {
		Name = "Tag",
		Text = upper and string.upper(tostring(textValue)) or tostring(textValue),
		Font = opts.mono and Theme.FONT_MONO or Theme.FONT_MEDIUM,
		TextSize = opts.mono and 10 or Theme.TEXT.xs11,
		TextColor3 = s.text,
		TextTransparency = s.textT or 0,
		BackgroundColor3 = s.bg,
		BackgroundTransparency = s.bgT,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		corner = opts.radius or Theme.RADIUS.pill,
		stroke = { color = s.border, transparency = s.borderT },
		padding = { 2, 8, 2, 8 },
	})
end

Widgets.TAG_STYLES = TAG_STYLES

-- A chip in a role's colour family: border ~-900, bg ~-950/60, text = accent.
-- Exact for violet (the authored pair); derived for the other seven accents.
function Widgets.accentChip(textValue, accentColor)
	local style
	if accentColor == Theme.violetChip.text then
		style = Theme.violetChip
	else
		style = {
			border = accentColor:Lerp(Theme.BLACK, 0.55),
			borderT = 0,
			bg = accentColor:Lerp(Theme.BLACK, 0.8),
			bgT = 0.4,
			text = accentColor,
			textT = 0,
		}
	end
	return Widgets.tag(textValue, style, { upper = false })
end

--------------------------------------------------------------------- keycap --

-- kbd hint. Returns { inst, setLit(bool) } - lit while the key is held.
function Widgets.keycap(keyText)
	local label = Create.el("TextLabel", {
		Name = "Keycap",
		Text = string.upper(keyText),
		Font = Theme.FONT_BOLD,
		TextSize = Theme.TEXT.xs11,
		TextColor3 = Theme.WHITE,
		TextTransparency = 0.25,
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 22, 0, 22),
		corner = Theme.RADIUS.sm,
		stroke = { color = Theme.WHITE, transparency = 0.72 },
		padding = { 0, 4, 0, 4 },
	})
	local stroke = label:FindFirstChildOfClass("UIStroke")
	local function setLit(lit)
		label.TextTransparency = lit and 0 or 0.25
		label.BackgroundTransparency = lit and 0.86 or 0.94
		if stroke then
			stroke.Transparency = lit and 0.45 or 0.72
		end
	end
	return { inst = label, setLit = setLit }
end

------------------------------------------------------------------ entry row --

-- One dropdown panel entry. Port of the row markup every terminal shares:
--   icon tile 36px (tone-tinted, hover inverts to white/black)
--   label line: label + chip? + weighty triangle? + lock?  + bespoke pills
--   description line (white/50, hover white)
--
-- entry = { id, label, description, icon, badge, tone, readOnly, weighty,
--           pills = { {text, style, opts}, ... }?, decorate = fn(ctx)? }
-- ctx   = { onAction = fn(id), afterAction = fn()? }
-- Returns the row TextButton.
function Widgets.entryRow(entry, ctx)
	local toned = entry.tone and entry.tone ~= "neutral"
	local iconColor = toned and Theme.toneText[entry.tone] or Theme.WHITE

	local tile = Create.el("Frame", {
		Name = "Tile",
		BackgroundColor3 = Theme.WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 36, 0, 36),
		corner = Theme.RADIUS.md,
		stroke = { color = Theme.WHITE, transparency = toned and Theme.whiteT(20) or Theme.whiteT(30) },
	})
	local icon = Icons.label(entry.icon, 15, iconColor, 0)
	icon.Parent = tile

	-- label line
	local labelLine = Create.frame({
		Name = "LabelLine",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 6, vAlign = "Center" },
	})
	Create.text({
		Name = "Label",
		Text = entry.label,
		Font = Theme.FONT_MEDIUM,
		TextSize = Theme.TEXT.sm,
		TextColor3 = Theme.WHITE,
		Parent = labelLine,
	})
	if entry.badge ~= nil then
		Widgets.chip(entry.badge, entry.tone).Parent = labelLine
	end
	if entry.weighty then
		-- Irreversible / legally weighty - the warning triangle.
		local w = Icons.label("TriangleAlert", 11, Theme.weighty.color, Theme.weighty.transparency)
		w.AutomaticSize = Enum.AutomaticSize.None
		w.Size = UDim2.new(0, 12, 0, 12)
		w.Parent = labelLine
	end
	if entry.readOnly then
		-- This role consumes it; another role owns it.
		Icons.lock(12, Theme.lock).Parent = labelLine
	end
	if entry.pills then
		for _, p in ipairs(entry.pills) do
			Widgets.tag(p.text, p.style, p.opts).Parent = labelLine
		end
	end

	local desc = Create.text({
		Name = "Description",
		Text = entry.description or "",
		Font = Theme.FONT,
		TextSize = Theme.TEXT.xs,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(50),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	local textBlock = Create.frame({
		Name = "Text",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Vertical", gap = 2 },
		children = { labelLine, desc },
	})

	local row = Create.button({
		Name = "Entry_" .. entry.id,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(0, 0, 0, 0),
		layout = { dir = "Horizontal", gap = 12, vAlign = "Top" },
		children = { tile, textBlock },
	})

	-- hover inversion: tile goes white, icon goes ink, description brightens
	Create.connect(row, "MouseEnter", function()
		Create.tween(tile, { BackgroundTransparency = 0 }, { time = 0.3 })
		Create.tween(icon, { TextColor3 = Theme.BG }, { time = 0.3 })
		Create.tween(desc, { TextTransparency = 0 }, { time = 0.3 })
	end)
	Create.connect(row, "MouseLeave", function()
		Create.tween(tile, { BackgroundTransparency = 1 }, { time = 0.3 })
		Create.tween(icon, { TextColor3 = iconColor }, { time = 0.3 })
		Create.tween(desc, { TextTransparency = Theme.whiteT(50) }, { time = 0.3 })
	end)
	Create.connect(row, "Activated", function()
		if ctx and ctx.onAction then
			ctx.onAction(entry.id)
		end
		if ctx and ctx.afterAction then
			ctx.afterAction()
		end
	end)

	if entry.decorate then
		entry.decorate({ row = row, labelLine = labelLine, desc = desc, tile = tile, icon = icon })
	end
	return row
end

-------------------------------------------------------------- column header --

function Widgets.columnHeader(title)
	return Create.text({
		Name = "ColumnTitle",
		Text = title,
		Font = Theme.FONT_MEDIUM,
		TextSize = Theme.TEXT.sm,
		TextColor3 = Theme.WHITE,
		TextTransparency = Theme.whiteT(50),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
end

return Widgets
