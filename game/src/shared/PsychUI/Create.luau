--[[
	Create.luau
	---------------------------------------------------------------------------
	Declarative Instance builder plus EVERY runtime touchpoint the UI has with
	the engine: event connections, tweens, per-frame stepping, deferred calls.

	Centralising those here is deliberate. Roblox always provides them; the
	headless test runtime (lune) provides instances and properties but not
	events or TweenService. Because menus only ever go through these helpers,
	the whole UI can be constructed and unit-tested outside Roblox: a failed
	connect degrades to a no-op and is recorded in a registry the tests use to
	fire handlers by hand.

	Builder sugar (all optional keys of the prop table):
	    children  = { inst1, inst2 }          parented in order
	    corner    = 8                          UICorner (999 = pill)
	    stroke    = { color=C, transparency=t, thickness=1 }
	    padding   = { top, right, bottom, left } or a single number
	    layout    = { dir="Vertical"|"Horizontal", gap=8, wraps=true,
	                  hAlign="Left|Center|Right", vAlign="Top|Center|Bottom" }
	    gradient  = { rotation=90, color=ColorSequence?, transparency=NumberSequence? }
	    aspect    = 1                          UIAspectRatioConstraint
	    maxSize   = Vector2                    UISizeConstraint
	    onX       = fn                         connect to event X ("onActivated", "onMouseEnter", ...)
	Everything else is set as a plain property.
]]

local Create = {}

-- instance -> { eventName -> { fn, ... } }; lets headless tests fire handlers,
-- and lets :destroy() paths drop references. Weak keys so GC'd instances clear.
local registry = setmetatable({}, { __mode = "k" })
Create.registry = registry

--------------------------------------------------------------------- events --

-- Connect fn to inst[eventName]. In Roblox this always succeeds; headless it
-- records the intent and returns nil. Handlers land in the registry either way.
function Create.connect(inst, eventName, fn)
	local rec = registry[inst]
	if not rec then
		rec = {}
		registry[inst] = rec
	end
	local list = rec[eventName]
	if not list then
		list = {}
		rec[eventName] = list
	end
	table.insert(list, fn)

	local ok, conn = pcall(function()
		return inst[eventName]:Connect(fn)
	end)
	if ok then
		return conn
	end
	return nil
end

-- Fire every handler registered for (inst, eventName). Test hook; harmless in
-- production (Roblox fires the real event, nothing calls this).
function Create.fire(inst, eventName, ...)
	local rec = registry[inst]
	local list = rec and rec[eventName]
	if not list then
		return 0
	end
	for _, fn in ipairs(list) do
		fn(...)
	end
	return #list
end

------------------------------------------------------------------- services --

local function getGame()
	-- `game` is a global in Roblox and injected by the test harness.
	local ok, g = pcall(function()
		return game
	end)
	if ok then
		return g
	end
	return nil
end

function Create.service(name)
	local g = getGame()
	if not g then
		return nil
	end
	local ok, svc = pcall(function()
		return g:GetService(name)
	end)
	if ok then
		return svc
	end
	return nil
end

--------------------------------------------------------------------- tweens --

-- Tween properties on inst. spec = { time=0.3, style="Quint", dir="Out",
-- delay=0 }. Headless (or when TweenService lacks Create) the target values
-- apply instantly, so end-state assertions hold everywhere.
function Create.tween(inst, props, spec)
	spec = spec or {}
	local ts = Create.service("TweenService")
	if ts then
		local ok, tween = pcall(function()
			local info = TweenInfo.new(
				spec.time or 0.3,
				Enum.EasingStyle[spec.style or "Quint"],
				Enum.EasingDirection[spec.dir or "Out"],
				0,
				false,
				spec.delay or 0
			)
			return ts:Create(inst, info, props)
		end)
		if ok and tween then
			tween:Play()
			return tween
		end
	end
	pcall(function()
		for k, v in pairs(props) do
			inst[k] = v
		end
	end)
	return nil
end

------------------------------------------------------------------- stepping --

-- Per-frame callback fn(dtSeconds). Returns a disconnect function. Headless
-- there is no frame clock; callers keep working because Hold exposes a manual
-- advance for tests. Connected only while something is animating.
function Create.onRenderStep(fn)
	local rs = Create.service("RunService")
	if rs then
		local ok, conn = pcall(function()
			return rs.RenderStepped:Connect(fn)
		end)
		if ok and conn then
			return function()
				conn:Disconnect()
			end
		end
	end
	return function() end
end

-- task.delay that degrades to an immediate call headless (tests treat delayed
-- visual resets as instant, which is the correct end-state).
function Create.delay(seconds, fn)
	local ok = pcall(function()
		task.delay(seconds, fn)
	end)
	if not ok then
		fn()
	end
end

-- task.defer with the same degrade.
function Create.defer(fn)
	local ok = pcall(function()
		task.defer(fn)
	end)
	if not ok then
		fn()
	end
end

---------------------------------------------------------------------- clock --

-- Monotonic seconds. os.clock exists in both runtimes.
function Create.clock()
	return os.clock()
end

------------------------------------------------------------------- geometry --

-- AbsolutePosition/AbsoluteSize are layout-engine outputs; headless there is
-- no layout pass, so they read as zero and positioning code still runs.
function Create.absPos(inst)
	local ok, v = pcall(function()
		return inst.AbsolutePosition
	end)
	if ok and v then
		return v
	end
	return Vector2.new(0, 0)
end

function Create.absSize(inst)
	local ok, v = pcall(function()
		return inst.AbsoluteSize
	end)
	if ok and v then
		return v
	end
	return Vector2.new(0, 0)
end

-------------------------------------------------------------------- builder --

local ALIGN_H = { Left = "Left", Center = "Center", Right = "Right" }
local ALIGN_V = { Top = "Top", Center = "Center", Bottom = "Bottom" }

local function applyPadding(inst, pad)
	local p = Instance.new("UIPadding")
	local top, right, bottom, left
	if type(pad) == "number" then
		top, right, bottom, left = pad, pad, pad, pad
	else
		top, right, bottom, left = pad[1] or 0, pad[2] or 0, pad[3] or 0, pad[4] or 0
	end
	p.PaddingTop = UDim.new(0, top)
	p.PaddingRight = UDim.new(0, right)
	p.PaddingBottom = UDim.new(0, bottom)
	p.PaddingLeft = UDim.new(0, left)
	p.Parent = inst
	return p
end

local function applyLayout(inst, spec)
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection[spec.dir or "Vertical"]
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, spec.gap or 0)
	if spec.hAlign then
		l.HorizontalAlignment = Enum.HorizontalAlignment[ALIGN_H[spec.hAlign]]
	end
	if spec.vAlign then
		l.VerticalAlignment = Enum.VerticalAlignment[ALIGN_V[spec.vAlign]]
	end
	if spec.wraps then
		-- Wraps shipped mid-2023; pcall keeps older engine versions alive.
		pcall(function()
			l.Wraps = true
		end)
	end
	l.Parent = inst
	return l
end

function Create.el(className, props)
	local inst = Instance.new(className)
	local children, parent

	for key, value in pairs(props or {}) do
		if key == "children" then
			children = value
		elseif key == "Parent" then
			parent = value
		elseif key == "corner" then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, value)
			c.Parent = inst
		elseif key == "stroke" then
			local s = Instance.new("UIStroke")
			s.Color = value.color or Color3.new(1, 1, 1)
			s.Transparency = value.transparency or 0
			s.Thickness = value.thickness or 1
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = inst
		elseif key == "padding" then
			applyPadding(inst, value)
		elseif key == "layout" then
			applyLayout(inst, value)
		elseif key == "gradient" then
			local g = Instance.new("UIGradient")
			if value.rotation then
				g.Rotation = value.rotation
			end
			if value.color then
				g.Color = value.color
			end
			if value.transparency then
				g.Transparency = value.transparency
			end
			g.Parent = inst
		elseif key == "aspect" then
			local a = Instance.new("UIAspectRatioConstraint")
			a.AspectRatio = value
			a.Parent = inst
		elseif key == "maxSize" then
			local m = Instance.new("UISizeConstraint")
			m.MaxSize = value
			m.Parent = inst
		elseif type(key) == "string" and key:sub(1, 2) == "on" and type(value) == "function" then
			Create.connect(inst, key:sub(3), value)
		else
			inst[key] = value
		end
	end

	if children then
		for i, child in ipairs(children) do
			if child.LayoutOrder == 0 then
				child.LayoutOrder = i
			end
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

-- Buttons default to no autobutton color shifts; text objects share defaults.
-- Thin wrappers so call sites stay terse.
function Create.frame(props)
	props = props or {}
	if props.BackgroundTransparency == nil and props.BackgroundColor3 == nil then
		props.BackgroundTransparency = 1
	end
	if props.BorderSizePixel == nil then
		props.BorderSizePixel = 0
	end
	return Create.el("Frame", props)
end

function Create.button(props)
	props = props or {}
	if props.BackgroundTransparency == nil and props.BackgroundColor3 == nil then
		props.BackgroundTransparency = 1
	end
	props.BorderSizePixel = props.BorderSizePixel or 0
	props.Text = props.Text or ""
	props.AutoButtonColor = props.AutoButtonColor or false
	return Create.el("TextButton", props)
end

function Create.text(props)
	props = props or {}
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	props.BorderSizePixel = props.BorderSizePixel or 0
	if props.AutomaticSize == nil then
		props.AutomaticSize = Enum.AutomaticSize.XY
	end
	if props.Size == nil then
		props.Size = UDim2.new(0, 0, 0, 0)
	end
	return Create.el("TextLabel", props)
end

return Create
