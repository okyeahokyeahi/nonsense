--[[
	Theme.luau
	---------------------------------------------------------------------------
	Every colour, alpha, font and radius the web components used, lifted from
	their Tailwind classes and inline styles. One place, so the port cannot
	drift shade by shade.

	Alphas: Roblox splits colour and opacity, so a Tailwind `white/15` becomes
	color = WHITE, transparency = 0.85. Helpers below return both.

	Fonts: the web sheet was rendered in the host's sans stack; Roblox Gotham
	(Montserrat) is the closest built-in. Mono runs use Code.
]]

local Theme = {}

---------------------------------------------------------------------- bases --

Theme.BG = Color3.fromHex("#0A0A0A") -- every surface in the kit
Theme.WHITE = Color3.new(1, 1, 1)
Theme.BLACK = Color3.new(0, 0, 0)

-- Tailwind `white/NN` as transparency. white(15) -> 0.85
function Theme.whiteT(pct)
	return 1 - pct / 100
end

---------------------------------------------------------------------- fonts --

Theme.FONT = Enum.Font.Gotham
Theme.FONT_MEDIUM = Enum.Font.GothamMedium
Theme.FONT_BOLD = Enum.Font.GothamBold
Theme.FONT_MONO = Enum.Font.Code

------------------------------------------------------------------ text size --

-- Tailwind sizes as they appear in the components, rounded to px.
Theme.TEXT = {
	xs11 = 11, -- text-[10.5px] / text-[11px] chips, mono meta lines
	xs = 12, -- text-xs descriptions
	t13 = 13, -- text-[13px] signed-in name, action rows
	sm = 14, -- text-sm labels, tabs
	md = 15, -- text-[15px] prompt label
	lg = 16, -- text-[16px] patient name
	xl = 17, -- text-[17px] demo section headings
}

---------------------------------------------------------------------- tones --

-- Severity text colours (the -400 family).
Theme.toneText = {
	neutral = Color3.fromHex("#a3a3a3"),
	good = Color3.fromHex("#34d399"),
	warn = Color3.fromHex("#fbbf24"),
	crit = Color3.fromHex("#f87171"),
}

-- Count chips: `border-X-900 bg-X-950/60 text-X-400`, neutral is white-based.
-- bgT/borderT are transparencies to apply with the colours.
Theme.toneChip = {
	neutral = {
		border = Theme.WHITE,
		borderT = Theme.whiteT(15),
		bg = Theme.WHITE,
		bgT = Theme.whiteT(5),
		text = Theme.WHITE,
		textT = Theme.whiteT(70),
	},
	good = {
		border = Color3.fromHex("#064e3b"),
		borderT = 0,
		bg = Color3.fromHex("#022c22"),
		bgT = 0.4,
		text = Color3.fromHex("#34d399"),
		textT = 0,
	},
	warn = {
		border = Color3.fromHex("#78350f"),
		borderT = 0,
		bg = Color3.fromHex("#451a03"),
		bgT = 0.4,
		text = Color3.fromHex("#fbbf24"),
		textT = 0,
	},
	crit = {
		border = Color3.fromHex("#7f1d1d"),
		borderT = 0,
		bg = Color3.fromHex("#450a0a"),
		bgT = 0.4,
		text = Color3.fromHex("#f87171"),
		textT = 0,
	},
}

-- The violet chip family: `involuntary` legal status, `on call`, and the
-- medical officer's requiredBy drug tags - deliberately the psychiatrist's
-- colour, so the causal chain back to prescribing stays visible.
Theme.violetChip = {
	border = Color3.fromHex("#4c1d95"),
	borderT = 0,
	bg = Color3.fromHex("#2e1065"),
	bgT = 0.4,
	text = Color3.fromHex("#c4b5fd"),
	textT = 0,
}

-- Amber alert strip (patient allergies): border-amber-900/60 bg-amber-950/30
-- text-amber-200/90.
Theme.alertStrip = {
	border = Color3.fromHex("#78350f"),
	borderT = 0.4,
	bg = Color3.fromHex("#451a03"),
	bgT = 0.7,
	text = Color3.fromHex("#fde68a"),
	textT = 0.1,
	icon = Color3.fromHex("#fbbf24"),
}

-------------------------------------------------------------------- markers --

-- weighty: TriangleAlert `text-amber-400/80`
Theme.weighty = { color = Color3.fromHex("#fbbf24"), transparency = 0.2 }
-- readOnly: Lock `text-white/35`
Theme.lock = { color = Theme.WHITE, transparency = Theme.whiteT(35) }

---------------------------------------------------------------------- radii --

Theme.RADIUS = {
	sm = 5, -- rounded-[5px] keycaps
	md = 6, -- rounded-md icon tiles
	lg = 8, -- rounded-lg action rows, prompt
	xl = 12, -- rounded-xl patient initials tile
	xxl = 16, -- rounded-2xl dropdown panels, patient menu
	pill = 999, -- rounded-full chips, hover pill
}

-------------------------------------------------------------------- motion ---

-- cubic-bezier(0.32, 0.72, 0, 1) from the slideout ~= Quint out.
Theme.SPRING = { time = 0.45, style = "Quint", dir = "Out" }
Theme.PANEL_FADE = { time = 0.16, style = "Quad", dir = "Out" }
Theme.HOVER_GLIDE = { time = 0.18, style = "Quint", dir = "Out" }
Theme.CHEVRON = { time = 0.3, style = "Quad", dir = "Out" }

------------------------------------------------------------------- surfaces --

-- The dropdown panel look: border-white/10 on #0A0A0A, radius 16, padding 16.
Theme.panel = {
	bg = Theme.BG,
	strokeT = Theme.whiteT(10),
	radius = Theme.RADIUS.xxl,
	pad = 16,
}

-- Standard bar: border-b white/10, bg #0A0A0A, px-4 py-2.
Theme.bar = {
	bg = Theme.BG,
	borderT = Theme.whiteT(10),
	padX = 16,
	padY = 8,
}

return Theme
