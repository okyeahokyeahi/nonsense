--[[
	PsychUI
	---------------------------------------------------------------------------
	The shared UI framework for the psych-ward game. One require gets a menu
	module everything it needs:

	    local UI = require(ReplicatedStorage.PsychShared.PsychUI)
	    UI.Terminal.mount{ ... }

	See each module's header for its contract. Tokens (the palette / axes /
	tag vocabularies) lives beside this folder as PsychShared.Tokens.
]]

return {
	Create = require(script.Create),
	Theme = require(script.Theme),
	Icons = require(script.Icons),
	Hold = require(script.Hold),
	Widgets = require(script.Widgets),
	Terminal = require(script.Terminal),
	GlowButton = require(script.GlowButton),
}
