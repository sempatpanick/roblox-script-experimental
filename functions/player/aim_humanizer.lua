--[[
  Natural / humanized aimbot steering helpers.
  Loaded via functions/load_module.lua ("player/aim_humanizer").

  Provides:
    - Frame-rate-independent ease-out angular smoothing (spherical interpolation)
      with configurable max turn speed (deg/s) and inner deadzone (deg).
    - Human target-switch reaction delay (with random variance) after losing a lock.
    - Bounded smooth hitbox micro-sway that tapers safely with distance.
    - Nearest-zone target selection helper ("Head" / "Neck" / "Body") with hysteresis.
]]

local NEAREST_ZONES = { "Head", "Neck", "Body" }
local MAX_SWAY_STUDS = 0.34
local NEAREST_HYSTERESIS_PX = 24

local function clampNumber(v, lo, hi, fallback)
	local n = tonumber(v)
	if not n then
		return fallback
	end
	return math.clamp(n, lo, hi)
end

local function createHumanizer(defaults)
	defaults = type(defaults) == "table" and defaults or {}

	local state = {
		config = {
			smoothness = clampNumber(defaults.smoothness, 0, 10, 3.5),
			maxTurnSpeed = clampNumber(defaults.maxTurnSpeed, 60, 1200, 360),
			switchDelayMs = clampNumber(defaults.switchDelayMs, 0, 600, 180),
			microSway = clampNumber(defaults.microSway, 0, 1, 0.3),
			deadzoneDeg = clampNumber(defaults.deadzoneDeg, 0, 2, 0.25),
		},
		lastStepTime = nil,
		hadTarget = false,
		lastTarget = nil,
		switchBlockedUntil = 0,
		swaySeed = math.random() * 100,
		lockedZone = nil,
	}

	function state:reset(clearDelay)
		self.lastStepTime = nil
		self.hadTarget = false
		self.lastTarget = nil
		self.lockedZone = nil
		if clearDelay ~= false then
			self.switchBlockedUntil = 0
		end
	end

	function state:notifyTargetLost(now)
		now = now or os.clock()
		self.lockedZone = nil
		if self.hadTarget then
			self.hadTarget = false
			self.lastTarget = nil
			local delayMs = self.config.switchDelayMs
			if delayMs > 0 then
				local variance = 0.85 + math.random() * 0.3
				self.switchBlockedUntil = now + (delayMs / 1000) * variance
			end
		end
	end

	function state:canAcquireNewTarget(now)
		now = now or os.clock()
		return now >= self.switchBlockedUntil
	end

	function state:notifyTargetActive(targetModel)
		if targetModel ~= self.lastTarget then
			self.swaySeed = math.random() * 100
			self.lastTarget = targetModel
		end
		self.hadTarget = true
	end

	-- Computes a small, smooth world-space micro-sway perpendicular to the aim ray,
	-- keeping the aim inside the target hitbox and tapering down at long range.
	function state:applyMicroSway(camPos, targetPos, now)
		local amount = self.config.microSway
		if amount <= 0.001 then
			return targetPos
		end

		local toTarget = targetPos - camPos
		local dist = toTarget.Magnitude
		if dist < 2 then
			return targetPos
		end

		now = now or os.clock()
		local t = now + self.swaySeed
		local ox = math.sin(t * 1.73) * 0.65 + math.sin(t * 3.17 + 1.1) * 0.35
		local oy = math.cos(t * 1.37 + 0.4) * 0.65 + math.cos(t * 2.71 + 2.3) * 0.35

		-- Taper sway amplitude past ~120 studs so long-range shots stay accurate.
		local distScale = math.clamp(120 / math.max(dist, 40), 0.3, 1.0)
		local radius = MAX_SWAY_STUDS * amount * distScale

		local fwd = toTarget / dist
		local right = fwd:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 0.001 then
			right = Vector3.new(1, 0, 0)
		else
			right = right.Unit
		end
		local up = right:Cross(fwd).Unit

		return targetPos + right * (ox * radius) + up * (oy * radius * 0.7)
	end

	-- Steers currentDir smoothly toward desiredDir.
	-- Returns steeredUnitDir, or nil if inside the inner deadzone (no pull needed).
	function state:steerDirection(currentDir, desiredDir, now)
		if not (typeof(currentDir) == "Vector3" and typeof(desiredDir) == "Vector3") then
			return desiredDir
		end
		if currentDir.Magnitude < 0.001 or desiredDir.Magnitude < 0.001 then
			return desiredDir
		end

		local cur = currentDir.Unit
		local dst = desiredDir.Unit

		now = now or os.clock()
		local dt = self.lastStepTime and (now - self.lastStepTime) or (1 / 60)
		self.lastStepTime = now
		dt = math.clamp(dt, 1 / 240, 0.08)

		local dot = math.clamp(cur:Dot(dst), -1, 1)
		local angleRad = math.acos(dot)
		local angleDeg = math.deg(angleRad)

		local deadzone = self.config.deadzoneDeg
		if deadzone > 0 and angleDeg <= deadzone then
			return nil
		end

		local smoothness = self.config.smoothness
		if smoothness <= 0.001 then
			return dst
		end

		-- Frame-rate-independent exponential convergence with gentle ease-out near target.
		local rate = 24 / (smoothness ^ 0.85)
		local alpha = 1 - math.exp(-rate * dt)
		if angleDeg < 3.0 then
			alpha = alpha * (0.7 + 0.3 * (angleDeg / 3.0))
		end

		local stepRad = angleRad * alpha
		local maxStepRad = math.rad(self.config.maxTurnSpeed) * dt
		if stepRad > maxStepRad then
			stepRad = maxStepRad
		end

		if stepRad >= angleRad - 1e-5 then
			return dst
		end

		local axis = cur:Cross(dst)
		if axis.Magnitude < 1e-6 then
			return dst
		end

		return (CFrame.fromAxisAngle(axis.Unit, stepRad) * cur).Unit
	end

	-- Resolves the best zone ("Head", "Neck", "Body") closest to screen center with hysteresis
	-- so locked targets don't flicker between zones. Optional isPosVisibleFn filters occluded zones.
	function state:resolveNearestZonePos(character, getZonePosFn, getRawScreenDistFn, isLockedTarget, isPosVisibleFn)
		local bestZone = nil
		local bestPos = nil
		local bestDist = math.huge

		local currentZone = isLockedTarget and self.lockedZone or nil
		local currentPos = nil
		local currentDist = nil

		for i = 1, #NEAREST_ZONES do
			local zone = NEAREST_ZONES[i]
			local pos = getZonePosFn(character, zone)
			if pos then
				local sDist = getRawScreenDistFn(pos)
				if sDist and (not isPosVisibleFn or isPosVisibleFn(pos)) then
					if zone == currentZone then
						currentPos = pos
						currentDist = sDist
					end
					if sDist < bestDist then
						bestDist = sDist
						bestZone = zone
						bestPos = pos
					end
				end
			end
		end

		if currentPos and currentDist and bestDist + NEAREST_HYSTERESIS_PX >= currentDist then
			return currentPos, currentZone, currentDist
		end

		if isLockedTarget and bestZone then
			self.lockedZone = bestZone
		end
		return bestPos, bestZone, bestDist
	end

	return state
end

return {
	new = createHumanizer,
	NEAREST_ZONES = NEAREST_ZONES,
}
