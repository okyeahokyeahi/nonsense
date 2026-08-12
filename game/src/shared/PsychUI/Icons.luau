--[[
	Icons.luau
	---------------------------------------------------------------------------
	The lucide icon set, translated for an engine with no SVG and no uploaded
	image assets: every icon becomes either a monochrome text glyph (kept to
	characters Roblox's built-in fonts reliably cover) or a one/two-character
	monogram rendered in the icon tile. Both tint with the tone system, which
	is the property that actually matters - a coloured emoji would not.

	Two icons are load-bearing markers rather than tile decoration and get
	composed from real frames so they read at 12px:
	    Icons.lock()      readOnly marker - a body + shackle
	    the weighty triangle stays a text glyph
	Unknown names degrade to a first-two-letters monogram, so a menu module
	referencing a new lucide name can never crash the build.
]]

local Create = require(script.Parent.Create)
local Theme = require(script.Parent.Theme)

local Icons = {}

-- name -> display text. Curated glyphs first, flavoured monograms second.
local MAP = {
	-- glyphs
	AlertTriangle = "▲",
	TriangleAlert = "▲",
	ArrowRight = "→",
	ArrowRightLeft = "↔",
	Ban = "Ø",
	ChevronDown = "▼",
	DoorClosed = "■",
	DoorOpen = "□",
	HelpCircle = "?",
	LogOut = "→",
	MapPin = "◆",
	TrendingUp = "↑",
	X = "✕",
	ClipboardCheck = "✓",
	UserCheck = "U✓",
	UserPlus = "U+",
	PackageCheck = "P✓",
	PackageX = "P✕",
	CalendarX = "C✕",
	FileWarning = "F!",
	ShieldAlert = "S!",
	ShieldCheck = "S✓",
	Banknote = "$",
	Coins = "¢",
	Thermometer = "°C",
	Bandage = "+",
	Hospital = "H+",
	Ambulance = "A+",
	FileSignature = "§",

	-- flavoured monograms
	Pill = "Rx",
	Syringe = "Sy",
	Stethoscope = "Dr",
	HeartPulse = "HP",
	BrainCircuit = "Br",
	Brain = "Br",
	Eye = "Ey",
	Lock = "Lk",
	Search = "Se",
	Users = "Us",
	Inbox = "In",
	Gavel = "Gv",
	Scale = "Sl",
	FileText = "Ft",
	ScrollText = "Sc",
	NotebookPen = "Nb",
	BookOpen = "Bk",
	MessageSquare = "Ms",
	MessagesSquare = "Ms",
	ClipboardList = "Cl",
	CalendarClock = "Ca",
	Calendar = "Ca",
	Clock = "Ck",
	Hourglass = "Hg",
	KeyRound = "Ky",
	Radio = "Ra",
	Phone = "Ph",
	Send = "Sd",
	Home = "Ho",
	Building = "Bg",
	Landmark = "Lm",
	Briefcase = "Bf",
	Bus = "Bu",
	Car = "Cr",
	Truck = "Tk",
	Boxes = "Bx",
	Package = "Pk",
	LayoutGrid = "La",
	Megaphone = "Mg",
	Settings = "St",
	Sparkles = "Sp",
	Palette = "Pl",
	Wrench = "Wr",
	Ruler = "Ru",
	Footprints = "Fp",
	Hand = "Ha",
	HeartHandshake = "Hh",
	Cigarette = "Cg",
	Apple = "Ap",
	Bone = "Bn",
	BedDouble = "Bd",
	BellRing = "Be",
	Wallet = "Wa",
	Calculator = "Cu",
	TestTube = "Tt",
	TestTubes = "Tt",
	FlaskConical = "Fl",
	Microscope = "Mi",
	ScanLine = "Sn",
	Droplet = "Dp",
	Snowflake = "Sf",
	Wind = "Wi",
	Repeat = "Re",
	Target = "Tg",
	Video = "Vd",
	Activity = "Ac",
	Shield = "Sh",
	Siren = "Si",
}

Icons.MAP = MAP

-- Display text for a lucide name. Never fails: unknown names become their
-- first two letters, so new references degrade instead of erroring.
function Icons.get(name)
	if MAP[name] then
		return MAP[name]
	end
	return (name or "??"):sub(1, 2)
end

-- Sorted names, for the kit sheet grid.
function Icons.names()
	local out = {}
	for k in pairs(MAP) do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

-- A tintable icon TextLabel. Centered, transparent, sized by the caller's box.
function Icons.label(name, textSize, color, transparency)
	return Create.text({
		Name = "Icon" .. (name or ""),
		Text = Icons.get(name),
		Font = Theme.FONT_MEDIUM,
		TextSize = textSize,
		TextColor3 = color or Theme.WHITE,
		TextTransparency = transparency or 0,
		AutomaticSize = Enum.AutomaticSize.None,
		Size = UDim2.new(1, 0, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
end

-- The readOnly lock marker, composed so it reads at 12px: a stroke-only
-- shackle over a filled body. Tint via `spec = { color, transparency }`.
function Icons.lock(size, spec)
	spec = spec or Theme.lock
	local s = size or 12
	local root = Create.frame({
		Name = "Lock",
		Size = UDim2.new(0, s, 0, s),
	})
	-- shackle: top half-ring
	Create.el("Frame", {
		Name = "Shackle",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0, math.floor(s * 0.55), 0, math.floor(s * 0.62)),
		corner = 999,
		stroke = {
			color = spec.color,
			transparency = spec.transparency,
			thickness = math.max(1, math.floor(s / 8)),
		},
		Parent = root,
	})
	-- body: filled, rounded, covers the shackle's lower half
	Create.el("Frame", {
		Name = "Body",
		BackgroundColor3 = spec.color,
		BackgroundTransparency = spec.transparency,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, math.floor(s * 0.55)),
		corner = math.max(2, math.floor(s / 6)),
		Parent = root,
	})
	return root
end

-- The tab chevron. Rotates 180 when its menu opens.
function Icons.chevron(textSize, color, transparency)
	local l = Icons.label("ChevronDown", textSize or 10, color, transparency)
	l.Name = "Chevron"
	l.AutomaticSize = Enum.AutomaticSize.None
	l.Size = UDim2.new(0, 16, 0, 16)
	return l
end

return Icons
