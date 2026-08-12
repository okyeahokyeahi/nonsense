--[[
	ActionLog.luau
	---------------------------------------------------------------------------
	The proof-of-wiring overlay (F8). Every dotted action id any menu fires
	lands here with a timestamp and its source menu, newest first, so you can
	watch "respond.restraint" arrive as you click it. Purely additive - menus
	do not know it exists.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Create, Theme = UI.Create, UI.Theme

local ActionLog = {}

local MAX_LINES = 14

function ActionLog.mount(props)
	local startedAt = Create.clock()

	local list = Create.frame({
		Name = "Lines",
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		layout = { dir = "Vertical", gap = 3 },
	})

	local root = Create.el("Frame", {
		Name = "ActionLog",
		BackgroundColor3 = Theme.BG,
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 60),
		Size = UDim2.new(0, 340, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		ZIndex = 40,
		corner = Theme.RADIUS.xl,
		stroke = { color = Theme.WHITE, transparency = Theme.whiteT(10) },
		padding = 10,
		layout = { dir = "Vertical", gap = 6 },
		children = {
			Create.text({
				Name = "Title",
				Text = "action log — every click reports its dotted id",
				Font = Theme.FONT_MEDIUM,
				TextSize = Theme.TEXT.xs11,
				TextColor3 = Theme.WHITE,
				TextTransparency = Theme.whiteT(45),
			}),
			list,
		},
		Parent = props.parent,
	})

	local self = { root = root, count = 0 }

	function self.push(actionId, source)
		self.count += 1
		local line = Create.text({
			Name = "L" .. self.count,
			Text = ("[%6.1fs] %s%s"):format(
				Create.clock() - startedAt,
				actionId,
				source and ("  «" .. source .. "»") or ""
			),
			Font = Theme.FONT_MONO,
			TextSize = Theme.TEXT.xs11,
			TextColor3 = Theme.WHITE,
			TextTransparency = Theme.whiteT(75),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = -self.count, -- newest first
		})
		line.Parent = list
		-- brighten the newest, trim the oldest
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("TextLabel") then
				child.TextTransparency = child == line and 0 or Theme.whiteT(55)
			end
		end
		local lines = {}
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("TextLabel") then
				table.insert(lines, child)
			end
		end
		if #lines > MAX_LINES then
			table.sort(lines, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			for i = MAX_LINES + 1, #lines do
				lines[i]:Destroy()
			end
		end
	end

	function self.toggle()
		root.Visible = not root.Visible
	end

	function self.destroy()
		root:Destroy()
	end

	return self
end

return ActionLog
