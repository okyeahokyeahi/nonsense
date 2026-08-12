--[[
	InteractionPrompt.luau
	---------------------------------------------------------------------------
	Port of interaction-prompt.tsx - the world interaction prompt with the
	glow-button treatment. Two ways to trigger the same action:

	    HOLD the key (default E) until the meter fills
	    CLICK it (instant by default; clickMode = "hold" makes the mouse hold)

	The hold drives the button's own glow, so it physically brightens the
	longer you hold; releasing early decays back down (Hold.luau). The web
	guards survive the translation:

	    e.repeat          InputBegan fires once per physical press, plus the
	                      Hold engine ignores begin() while already holding
	    typing guard      gameProcessedEvent is true while a TextBox has focus
	    window.blur       UserInputService.WindowFocusReleased releases the
	                      hold, so alt-tabbing mid-hold cannot fire the action

	Only ONE prompt should own a given hotkey at a time - setInRange(false)
	the others, exactly like proximity prompts in a 3D game.

	mount(props):
	    parent, label = "Inspect", hotkey = "E" (nil = click only),
	    holdMs = 650 (0 = fire on tap), inRange = true, clickMode = "instant",
	    icon = "ArrowRight" (false = none), showKeyHint = true,
	    position/anchor (UDim2/Vector2, optional), onActivate = fn
	returns:
	    { root, setInRange(b), setDisabled(b), setLabel(s), destroy(),
	      hold (the engine - tests drive it) }
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PsychShared")
local UI = require(Shared.PsychUI)
local Create, Hold, GlowButton = UI.Create, UI.Hold, UI.GlowButton

local InteractionPrompt = {}

function InteractionPrompt.mount(props)
	props = props or {}
	local label = props.label or "Inspect"
	local hotkey = props.hotkey
	if hotkey == nil then
		hotkey = "E"
	end
	local holdMs = props.holdMs or 650
	local clickMode = props.clickMode or "instant"
	local onActivate = props.onActivate

	local glow = GlowButton.new({
		label = label,
		keyHint = (props.showKeyHint ~= false and hotkey) and tostring(hotkey) or false,
		icon = props.icon,
	})
	local root = glow.root
	root.Name = "InteractionPrompt"
	if props.position then
		root.Position = props.position
	end
	if props.anchor then
		root.AnchorPoint = props.anchor
	end

	local self = {
		root = root,
		_inRange = props.inRange ~= false,
		_disabled = false,
		_conns = {},
	}

	local function active()
		return self._inRange and not self._disabled
	end

	local hold
	hold = Hold.new({
		durationMs = holdMs,
		onProgress = function(p, holding)
			glow.setProgress(p, holding)
		end,
		onFire = function()
			glow.flash()
			if onActivate then
				onActivate()
			end
		end,
	})
	self.hold = hold

	--------------------------------------------------------------- keyboard --
	local keyCode
	if hotkey then
		local ok, kc = pcall(function()
			return Enum.KeyCode[string.upper(tostring(hotkey))]
		end)
		keyCode = ok and kc or nil
	end

	local uis = Create.service("UserInputService")
	if uis and keyCode then
		table.insert(self._conns, Create.connect(uis, "InputBegan", function(input, gameProcessed)
			-- gameProcessed covers the web's "ignore while typing in a field"
			if gameProcessed or not active() then
				return
			end
			if input.KeyCode == keyCode then
				hold:begin()
			end
		end))
		table.insert(self._conns, Create.connect(uis, "InputEnded", function(input)
			if input.KeyCode == keyCode then
				hold:release()
			end
		end))
		-- Losing focus mid-hold would otherwise leave it stuck filling.
		table.insert(self._conns, Create.connect(uis, "WindowFocusReleased", function()
			hold:release()
		end))
	end

	---------------------------------------------------------------- pointer --
	if clickMode == "hold" then
		Create.connect(root, "MouseButton1Down", function()
			if active() then
				hold:begin()
			end
		end)
		Create.connect(root, "MouseButton1Up", function()
			if active() then
				hold:release()
			end
		end)
		Create.connect(root, "MouseLeave", function()
			hold:release()
		end)
	else
		Create.connect(root, "Activated", function()
			if not active() then
				return
			end
			-- instant click: reset the once-guard, then fire
			hold.fired = false
			hold:_fire()
		end)
	end

	----------------------------------------------------------------- handle --
	function self.setInRange(b)
		self._inRange = b
		root.Visible = b
		if not b then
			hold:release()
		end
	end

	function self.setDisabled(d)
		self._disabled = d
		glow.setDisabled(d)
		if d then
			hold:release()
		end
	end

	function self.setLabel(text)
		glow.setLabel(text)
	end

	function self.destroy()
		for _, c in ipairs(self._conns) do
			if c then
				pcall(function()
					c:Disconnect()
				end)
			end
		end
		hold:destroy()
		glow.destroy()
	end

	root.Visible = self._inRange
	root.Parent = props.parent
	return self
end

-- The values the demo scene uses (the web usage example).
function InteractionPrompt.demo()
	return {
		label = "Inspect",
		hotkey = "E",
		holdMs = 650,
		inRange = true,
	}
end

return InteractionPrompt
