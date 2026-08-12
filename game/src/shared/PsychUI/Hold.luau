--[[
	Hold.luau
	---------------------------------------------------------------------------
	The hold-to-confirm engine, shared by the interaction prompt and the
	patient action rows. Port of the requestAnimationFrame logic in
	interaction-prompt.tsx / patient-action-menu.tsx:

	    begin   ramps progress 0..1 over `durationMs`; 0 = fire on tap.
	            A hold that begins mid-decay RESUMES from the current progress
	            (startedAt = now - progress * duration), exactly like the web.
	    release early release DECAYS back to 0 over max(120ms, progress*260ms)
	            instead of snapping, so an aborted hold reads as "let go",
	            not "broke". Reduced-motion players get the snap.
	    fire    guarded so one hold fires exactly once; after completion the
	            meter eases out 180ms later.

	Hold time encodes consequence: tap for conversation, ~300ms routine,
	~900ms deliberate, 1400-2200ms for anything logged or irreversible.

	Per-frame stepping goes through Create.onRenderStep and is connected ONLY
	while ramping or decaying - an idle Hold costs nothing. Headless (no frame
	clock) tests drive :_advance(dt) by hand.
]]

local Create = require(script.Parent.Create)

local Hold = {}
Hold.__index = Hold

local function reducedMotion()
	local ok, v = pcall(function()
		return UserSettings():GetService("UserGameSettings").ReducedMotion
	end)
	return ok and v == true
end

-- opts: { durationMs = number, onProgress = fn(p, holding)?, onFire = fn? }
function Hold.new(opts)
	local self = setmetatable({}, Hold)
	self.durationMs = opts.durationMs or 0
	self.onProgress = opts.onProgress
	self.onFire = opts.onFire
	self.progress = 0
	self.holding = false
	self.fired = false
	self._phase = "idle" -- idle | holding | decaying
	self._gen = 0
	self._disconnect = nil
	self._startedAt = 0
	self._decayFrom = 0
	self._decayT0 = 0
	self._decayMs = 0
	return self
end

function Hold:_setProgress(p)
	self.progress = p
	if self.onProgress then
		self.onProgress(p, self._phase == "holding")
	end
end

function Hold:_stop()
	if self._disconnect then
		self._disconnect()
		self._disconnect = nil
	end
end

function Hold:_ensureStepping()
	if not self._disconnect then
		self._disconnect = Create.onRenderStep(function(dt)
			self:_advance(dt * 1000)
		end)
	end
end

function Hold:_fire()
	if self.fired then
		return
	end
	self.fired = true
	if self.onFire then
		self.onFire()
	end
end

-- Advance the clock by dtMs. Called by the frame clock in Roblox and directly
-- by headless tests.
function Hold:_advance(dtMs)
	if self._phase == "holding" then
		self._elapsed = (self._elapsed or 0) + dtMs
		local p = math.min(1, self._elapsed / self.durationMs)
		self:_setProgress(p)
		if p >= 1 then
			self:_stop()
			self._phase = "idle"
			self.holding = false
			self:_fire()
			-- Ease the meter back out so it doesn't just vanish.
			local gen = self._gen
			Create.delay(0.18, function()
				if self._gen == gen and self._phase == "idle" then
					self:_setProgress(0)
				end
			end)
		end
	elseif self._phase == "decaying" then
		self._decayElapsed = (self._decayElapsed or 0) + dtMs
		local k = math.min(1, self._decayElapsed / self._decayMs)
		self:_setProgress(self._decayFrom * (1 - k))
		if k >= 1 then
			self:_stop()
			self._phase = "idle"
		end
	end
end

-- Start (or resume) the hold. durationMs == 0 behaves like a tap.
function Hold:begin()
	if self._phase == "holding" then
		return
	end
	self._gen += 1
	if self.durationMs == 0 then
		self.fired = false
		self:_fire()
		return
	end
	self.fired = false
	self.holding = true
	self._phase = "holding"
	-- A completed hold whose meter hasn't eased out yet must not refire
	-- instantly on re-press. (The web version technically would, inside its
	-- 180ms ease-out window - unreachable by human timing there, very
	-- reachable in a game. Hold time encodes consequence; keep it earned.)
	if self.progress >= 1 then
		self.progress = 0
	end
	-- Resume from current progress, exactly like startedAt = now - p * holdMs.
	self._elapsed = self.progress * self.durationMs
	self._decayElapsed = nil
	self:_ensureStepping()
	self:_setProgress(self.progress)
end

-- Released early: decay back to 0 instead of snapping.
function Hold:release()
	if self._phase == "idle" and self.progress == 0 then
		return
	end
	self._gen += 1
	self.holding = false
	if self.fired then
		self._stop_and_zero(self)
		return
	end
	if reducedMotion() then
		self:_stop_and_zero()
		return
	end
	local from = self.progress
	if from <= 0 then
		self:_stop()
		self._phase = "idle"
		return
	end
	self._phase = "decaying"
	self._decayFrom = from
	self._decayMs = math.max(120, from * 260)
	self._decayElapsed = 0
	self:_ensureStepping()
end

function Hold:_stop_and_zero()
	self:_stop()
	self._phase = "idle"
	self:_setProgress(0)
end

-- Hard reset (destroy paths). No decay, no callbacks beyond the zero.
function Hold:cancel()
	self._gen += 1
	self.holding = false
	self:_stop_and_zero()
end

function Hold:destroy()
	self:cancel()
	self.onProgress = nil
	self.onFire = nil
end

return Hold
