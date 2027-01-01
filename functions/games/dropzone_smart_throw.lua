-- Dropzone Smart Auto Throw module (ballistic, window-glass, cover-splash & wall-bank solver)
-- Loaded via functions/load_module.lua or direct require/HttpGet dual path.

local GRAVITY = 27.250000000000004 -- Units.Gravity
local METERS_PER_STUD = 0.36 -- Units.MetersPerStud
local OVERHAND_SPEED = 22 / METERS_PER_STUD -- ~61.111 st/s
local UNDERHAND_SPEED = 11 / METERS_PER_STUD -- ~30.556 st/s
local OVERHAND_UP_DEG = 8
local UNDERHAND_UP_DEG = 2
local PIN_PULL_TIME = 0.35
local THROW_COOLDOWN = 0.9
local GLASS_SPEED_KEEP = 0.88
local SIM_DT_EXACT = 1 / 30
local SIM_DT_COARSE = 1 / 20
local MIN_PITCH_DEG = -78
local MAX_PITCH_DEG = 78

-- Exact throwable physics & damage specs from WeaponConfig + DamageConfig
local THROWABLE_SPECS = {
	Frag = {
		label = "FRAG",
		fuse = 5.0,
		cookable = true,
		detonate = "Fuse",
		bounce = 0.35,
		friction = 0.55,
		effectiveRadius = 10 / METERS_PER_STUD, -- 27.78 st
		lethalRadius = 5.42 / METERS_PER_STUD, -- ~15.06 st
		selfSafeRadius = 9.0 / METERS_PER_STUD, -- 25.0 st
		ringRadii = { 3.5, 7.2, 11.5 },
		cookMargin = 0.22,
		requiresBlastLos = true,
		canBounce = true,
		damageCurve = {
			{ 0, 220 },
			{ 3.5, 150 },
			{ 6.0, 85 },
			{ 8.5, 40 },
			{ 10.0, 8 },
		},
	},
	Molotov = {
		label = "MOLOTOV",
		fuse = 30.0,
		cookable = false,
		detonate = "Shatter",
		bounce = 0,
		friction = 1.0,
		effectiveRadius = 3.5 / METERS_PER_STUD, -- 9.72 st
		lethalRadius = 2.6 / METERS_PER_STUD,
		selfSafeRadius = 4.2 / METERS_PER_STUD, -- 11.67 st
		ringRadii = { 2.4, 5.2, 7.8 },
		cookMargin = 0,
		requiresBlastLos = true,
		canBounce = false,
	},
	Stun = {
		label = "STUN",
		fuse = 5.0,
		impactDelay = 0.7,
		cookable = false,
		detonate = "Impact",
		bounce = 0.30,
		friction = 0.55,
		effectiveRadius = 6.5 / METERS_PER_STUD, -- 18.06 st indirect (20m direct)
		lethalRadius = 4.5 / METERS_PER_STUD,
		selfSafeRadius = 5.2 / METERS_PER_STUD,
		ringRadii = { 3.5, 7.5, 12.0 },
		cookMargin = 0,
		requiresBlastLos = true,
		canBounce = true,
	},
	Smoke = {
		label = "SMOKE",
		fuse = 1.0,
		startOnLand = true,
		cookable = false,
		detonate = "Fuse",
		bounce = 0.25,
		friction = 0.60,
		effectiveRadius = 6.0 / METERS_PER_STUD, -- 16.67 st
		lethalRadius = 3.5 / METERS_PER_STUD,
		selfSafeRadius = 0,
		ringRadii = { 4.0, 8.5 },
		cookMargin = 0,
		requiresBlastLos = false,
		canBounce = true,
	},
}

-- 8 radial directions around target in thrower-aligned frame (prioritizing free sides first)
local RING_OFFSETS = {
	{ r = -1, f = 0 }, -- Left
	{ r = 1, f = 0 }, -- Right
	{ r = -0.707, f = -0.707 }, -- Back-Left
	{ r = 0.707, f = -0.707 }, -- Back-Right
	{ r = 0, f = -1 }, -- Behind target
	{ r = -0.707, f = 0.707 }, -- Front-Left
	{ r = 0.707, f = 0.707 }, -- Front-Right
	{ r = 0, f = 1 }, -- In front of target
}

-- Wall-bank probe directions cast outward from target to discover reflector walls / ceilings
local BANK_PROBE_DIRS = {
	{ r = 0, f = -1, u = 0.22 }, -- Back wall behind enemy
	{ r = 0, f = -1, u = 0.48 }, -- Upper back wall (clears window sills!)
	{ r = -0.82, f = -0.57, u = 0.24 }, -- Back-Left corner wall
	{ r = 0.82, f = -0.57, u = 0.24 }, -- Back-Right corner wall
	{ r = -1, f = 0, u = 0.22 }, -- Left wall
	{ r = 1, f = 0, u = 0.22 }, -- Right wall
	{ r = 0, f = -0.55, u = 0.84 }, -- Angled ceiling / upper room wall
}

local EXCLUDED_WORLD_FOLDERS = {
	"Live",
	"FX",
	"Loot",
	"Projectiles",
	"ZoneFX",
	"DeployFX",
	"FarViewFX",
	"FootstepFX",
	"GlassShards",
	"ArenaFX",
	"AudioEmitters",
	"PingFX",
	"StreamFocus",
}

local function evalCurve(curve, meters)
	if meters <= curve[1][1] then
		return curve[1][2]
	end
	for i = 2, #curve do
		local a = curve[i - 1]
		local b = curve[i]
		if meters <= b[1] then
			local t = (meters - a[1]) / math.max(b[1] - a[1], 1e-6)
			return a[2] + (b[2] - a[2]) * t
		end
	end
	return curve[#curve][2]
end

local function createController(deps)
	local Workspace = deps.Workspace
	local ReplicatedStorage = deps.ReplicatedStorage
	local UserInputService = deps.UserInputService
	local CollectionService = deps.CollectionService
	local LocalPlayer = deps.LocalPlayer

	local config = {
		enabled = false,
		triggerMode = "Auto Throw", -- "Auto Throw" | "On Pin Pull (LMB)"
		maxRange = 160,
		fovRadius = 220,
		allowWallBounce = true,
		allowHighArc = true,
		allowUnderhand = true,
		autoCookFrag = true,
		movePrediction = true,
		showTrajectory = true,
		includeSmoke = false,
	}

	local state = {
		throwableService = nil,
		lastThrowableTry = 0,
		cachedSolution = nil,
		lastSolveAt = 0,
		lastSolvedItem = nil,
		lastSolvedTarget = nil,
		lastSafeAimDir = nil,
		lostWhileCookingAt = nil,
		scriptOwnsPin = false,
		scriptPinStartedAt = 0,
		lastAutoThrowAt = 0,
		pendingAction = nil, -- "ToggleUnderhand" | "PullPin" | "ReleaseThrow"
		velTracker = setmetatable({}, { __mode = "k" }),
		previewFolder = nil,
		previewDots = {},
		previewRing = nil,
		previewBlastRing = nil,
		previewLabelPart = nil,
		previewLabel = nil,
		previewVisible = false,
	}

	local floorParams = RaycastParams.new()
	floorParams.FilterType = Enum.RaycastFilterType.Include

	local function resolveThrowableClientService()
		if state.throwableService ~= nil then
			return state.throwableService
		end
		local now = os.clock()
		if (now - state.lastThrowableTry) < 1.0 then
			return nil
		end
		state.lastThrowableTry = now

		local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
		local systems = relocated and relocated:FindFirstChild("Systems")
		local gameplay = systems and systems:FindFirstChild("Gameplay")
		local throwSys = gameplay and gameplay:FindFirstChild("ThrowableSystem")
		local pkg = throwSys and throwSys:FindFirstChild("SystemPackage")
		local modScript = pkg and pkg:FindFirstChild("ThrowableClientService")
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" and type(mod.getState) == "function" then
				state.throwableService = mod
				return mod
			end
		end
		return nil
	end

	local function getFloorVelocity(hrp)
		if not hrp then
			return Vector3.zero
		end
		local vehicles = Workspace:FindFirstChild("Vehicles")
		if not vehicles then
			return Vector3.zero
		end
		floorParams.FilterDescendantsInstances = { vehicles }
		local hit = Workspace:Raycast(hrp.Position, Vector3.new(0, -5, 0), floorParams)
		if hit and hit.Instance and hit.Instance:IsA("BasePart") then
			local okVel, vel = pcall(hit.Instance.GetVelocityAtPosition, hit.Instance, hrp.Position)
			if okVel and typeof(vel) == "Vector3" then
				return vel
			end
		end
		return Vector3.zero
	end

	local function isWindowGlass(part)
		if not (part and part:IsA("BasePart")) then
			return false
		end
		local okTag, hasTag = pcall(part.HasTag, part, "Glass")
		if not (okTag and hasTag) or part:GetAttribute("Broken") == true then
			return false
		end
		local vehicles = Workspace:FindFirstChild("Vehicles")
		if vehicles and part:IsDescendantOf(vehicles) then
			return false
		end
		return true
	end

	local function buildWorldIgnore(localCharacter)
		local ignore = {}
		local cam = Workspace.CurrentCamera
		if cam then
			table.insert(ignore, cam)
		end
		if localCharacter then
			table.insert(ignore, localCharacter)
		end
		for _, folderName in ipairs(EXCLUDED_WORLD_FOLDERS) do
			local folder = Workspace:FindFirstChild(folderName)
			if folder then
				table.insert(ignore, folder)
			end
		end
		if CollectionService then
			local okTags, tagged = pcall(CollectionService.GetTagged, CollectionService, "BodyOnly")
			if okTags and type(tagged) == "table" then
				for _, inst in ipairs(tagged) do
					table.insert(ignore, inst)
				end
			end
		end
		if state.previewFolder then
			table.insert(ignore, state.previewFolder)
		end
		return ignore
	end

	local function makeWorldRayParams(baseIgnore, ignoreWater)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = baseIgnore
		params.IgnoreWater = ignoreWater == true
		pcall(function()
			params.CollisionGroup = "BodyRay"
		end)
		return params
	end

	local function hasClearBlastLos(blastPos, targetPosA, targetPosB, losParams)
		local origin = blastPos + Vector3.new(0, 0.4, 0)
		if targetPosA then
			local deltaA = targetPosA - origin
			if deltaA.Magnitude <= 0.6 or Workspace:Raycast(origin, deltaA, losParams) == nil then
				return true
			end
		end
		if targetPosB then
			local deltaB = targetPosB - origin
			if deltaB.Magnitude <= 0.6 or Workspace:Raycast(origin, deltaB, losParams) == nil then
				return true
			end
		end
		return false
	end

	local function getTargetPositions(enemyModel)
		local hrp = enemyModel:FindFirstChild("HumanoidRootPart")
		local torso = enemyModel:FindFirstChild("Torso") or enemyModel:FindFirstChild("UpperTorso") or hrp
		local head = enemyModel:FindFirstChild("Head")
		if not (torso and torso:IsA("BasePart")) then
			return nil, nil, nil
		end
		local torsoPos = torso.Position
		local headPos = (head and head:IsA("BasePart")) and head.Position or (torsoPos + Vector3.new(0, 1.4, 0))
		local stance = tostring(enemyModel:GetAttribute("Stance") or "Stand")
		local footDrop = stance == "Prone" and 0.6 or (stance == "Crouch" and 1.6 or 2.6)
		local feetPos = ((hrp and hrp:IsA("BasePart")) and hrp.Position or torsoPos) - Vector3.new(0, footDrop, 0)
		return feetPos, torsoPos, headPos
	end

	local function getSmoothedTargetVelocity(enemyModel, rawPos)
		local now = os.clock()
		local hrp = enemyModel:FindFirstChild("HumanoidRootPart")
		local vel = Vector3.zero
		if hrp and hrp:IsA("BasePart") then
			vel = hrp.AssemblyLinearVelocity
		end
		local entry = state.velTracker[enemyModel]
		if not entry then
			entry = { pos = rawPos, t = now, vel = vel }
			state.velTracker[enemyModel] = entry
			return Vector3.new(vel.X, 0, vel.Z)
		end
		local dt = now - entry.t
		if dt > 0.004 and dt < 0.35 then
			local sample = vel.Magnitude > 0.2 and vel or ((rawPos - entry.pos) / dt)
			local alpha = math.clamp(dt * 8, 0.08, 0.5)
			entry.vel = entry.vel:Lerp(sample, alpha)
		elseif dt >= 0.35 then
			entry.vel = vel
		end
		entry.pos = rawPos
		entry.t = now
		return Vector3.new(entry.vel.X, 0, entry.vel.Z)
	end

	local function computeLaunchVectors(aimLook, eyePos, leanVec, hrpPos, floorVel, underhand)
		local look = aimLook.Unit
		local right = look:Cross(Vector3.yAxis)
		if right.Magnitude < 0.001 then
			right = Vector3.xAxis
		else
			right = right.Unit
		end

		local origin
		if underhand then
			local flatLook = Vector3.new(look.X, 0, look.Z)
			if flatLook.Magnitude < 0.001 then
				flatLook = Vector3.new(0, 0, -1)
			else
				flatLook = flatLook.Unit
			end
			origin = hrpPos + leanVec + right * 0.6 + Vector3.new(0, -0.3, 0) + flatLook * 0.8
		else
			origin = eyePos + right * 0.7 + Vector3.new(0, 0.6, 0)
		end

		local upRad = math.rad(underhand and UNDERHAND_UP_DEG or OVERHAND_UP_DEG)
		local speed = underhand and UNDERHAND_SPEED or OVERHAND_SPEED
		local launchDir = (CFrame.fromAxisAngle(right, upRad) * look).Unit
		local velocity = launchDir * speed + floorVel
		return origin, velocity
	end

	local function aimLookFromLaunchAngles(horizDir, launchPitchRad, underhand)
		local upRad = math.rad(underhand and UNDERHAND_UP_DEG or OVERHAND_UP_DEG)
		local aimPitchRad = launchPitchRad - upRad
		local minRad = math.rad(MIN_PITCH_DEG)
		local maxRad = math.rad(MAX_PITCH_DEG)
		if aimPitchRad < minRad or aimPitchRad > maxRad then
			return nil
		end
		local cosP = math.cos(aimPitchRad)
		local sinP = math.sin(aimPitchRad)
		return Vector3.new(horizDir.X * cosP, sinP, horizDir.Z * cosP).Unit
	end

	-- Analytical ballistic launch pitch angles (low arc, high arc) from origin to targetPoint
	local function solveLaunchAngles(origin, targetPoint, speed)
		local delta = targetPoint - origin
		local dx = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
		local dy = delta.Y
		if dx < 0.15 then
			if dy > 0 then
				return { math.rad(75) }, Vector3.new(0, 0, -1)
			end
			return { math.rad(-55) }, Vector3.new(0, 0, -1)
		end

		local horizDir = Vector3.new(delta.X / dx, 0, delta.Z / dx)
		local v2 = speed * speed
		local v4 = v2 * v2
		local disc = v4 - GRAVITY * (GRAVITY * dx * dx + 2 * dy * v2)
		if disc < 0 then
			return nil, horizDir
		end
		local root = math.sqrt(disc)
		local lowRad = math.atan((v2 - root) / (GRAVITY * dx))
		local highRad = math.atan((v2 + root) / (GRAVITY * dx))
		return { lowRad, highRad }, horizDir
	end

	-- Exact Dropzone trajectory simulator (matches ThrowableClientService glass shatter + bounce physics)
	local function simulateTrajectory(origin, velocity, spec, baseIgnore, losParams, targetTorso, targetHead, dt, recordPoints)
		local ignore = table.clone(baseIgnore)
		local params = makeWorldRayParams(ignore, false)
		local pos = origin
		local vel = velocity
		local glassHits = 0
		local bounces = 0
		local firstImpactPos = nil
		local firstImpactNormal = nil
		local firstImpactTime = nil
		local postImpactTimer = nil
		local maxTime = spec.detonate == "Shatter" and 4.5 or math.min(spec.fuse or 5.0, 5.2)
		local maxSteps = math.floor(maxTime / dt + 0.5)
		local points = recordPoints and { pos } or nil

		-- For cookable Frags, also track the optimal detonation moment along post-impact bounce path
		local bestCookPos = nil
		local bestCookTime = nil
		local bestCookDist = math.huge

		local function considerCookSample(samplePos, sampleTime)
			if not (spec.cookable and config.autoCookFrag and targetTorso) then
				return
			end
			if sampleTime < 0.25 or sampleTime > (spec.fuse - 0.55) then
				return
			end
			local d = (samplePos - targetTorso).Magnitude
			if d < bestCookDist and d <= spec.effectiveRadius then
				if (not spec.requiresBlastLos) or hasClearBlastLos(samplePos, targetTorso, targetHead, losParams) then
					bestCookDist = d
					bestCookPos = samplePos
					bestCookTime = sampleTime
				end
			end
		end

		local simTime = 0
		for step = 1, maxSteps do
			simTime = step * dt
			vel = vel + Vector3.new(0, -GRAVITY * dt, 0)
			local nextPos = pos + vel * dt
			local seg = nextPos - pos
			local castOrigin = pos
			if step > 1 and seg.Magnitude > 0.0001 then
				castOrigin = pos - seg.Unit * 0.02
			end

			local hit = Workspace:Raycast(castOrigin, nextPos - castOrigin, params)
			local stepGlass = 0
			while hit and stepGlass < 3 do
				if not isWindowGlass(hit.Instance) then
					break
				end
				stepGlass = stepGlass + 1
				glassHits = glassHits + 1
				table.insert(ignore, hit.Instance)
				params.FilterDescendantsInstances = ignore
				castOrigin = hit.Position - seg.Unit * math.min(0.01, (hit.Position - castOrigin).Magnitude)
				local rem = nextPos - castOrigin
				if rem:Dot(seg) > 1e-6 then
					hit = Workspace:Raycast(castOrigin, rem, params)
				else
					hit = nil
				end
			end

			if stepGlass > 0 then
				vel = vel * (GLASS_SPEED_KEEP ^ stepGlass)
			end

			if hit then
				local hitPos = hit.Position + hit.Normal * 0.06
				if not firstImpactPos then
					firstImpactPos = hitPos
					firstImpactNormal = hit.Normal
					firstImpactTime = simTime
					if spec.detonate == "Impact" and spec.impactDelay then
						postImpactTimer = spec.impactDelay
					elseif spec.startOnLand then
						postImpactTimer = spec.fuse
					end
				end

				if recordPoints then
					table.insert(points, hitPos)
				end

				if spec.detonate == "Shatter" or not spec.canBounce then
					return {
						detonatePos = hitPos,
						detonateNormal = hit.Normal,
						detonateTime = simTime,
						firstImpactPos = firstImpactPos,
						firstImpactNormal = firstImpactNormal,
						firstImpactTime = firstImpactTime,
						glassHits = glassHits,
						bounces = bounces,
						points = points,
					}
				end

				bounces = bounces + 1
				local vnDot = vel:Dot(hit.Normal)
				local vn = hit.Normal * vnDot
				local vt = vel - vn
				vel = vt * math.max(0, 1 - spec.friction) - vn * spec.bounce
				pos = hitPos
				considerCookSample(pos, simTime)

				if vel.Magnitude < 1.2 and hit.Normal.Y > 0.5 then
					vel = Vector3.zero
					if not spec.cookable then
						-- Resting on floor: skip remaining idle steps
						local restTime = postImpactTimer and (firstImpactTime + postImpactTimer) or spec.fuse
						return {
							detonatePos = pos,
							detonateNormal = hit.Normal,
							detonateTime = restTime,
							firstImpactPos = firstImpactPos,
							firstImpactNormal = firstImpactNormal,
							firstImpactTime = firstImpactTime,
							glassHits = glassHits,
							bounces = bounces,
							points = points,
						}
					end
					break
				end
			else
				pos = nextPos
				if recordPoints and (step % 2 == 0) then
					table.insert(points, pos)
				end
				if bounces > 0 or (firstImpactPos == nil and targetTorso and (pos - targetTorso).Magnitude <= spec.lethalRadius) then
					considerCookSample(pos, simTime)
				end
			end

			if postImpactTimer and firstImpactTime and (simTime - firstImpactTime) >= postImpactTimer then
				return {
					detonatePos = pos,
					detonateNormal = firstImpactNormal or Vector3.yAxis,
					detonateTime = simTime,
					firstImpactPos = firstImpactPos,
					firstImpactNormal = firstImpactNormal,
					firstImpactTime = firstImpactTime,
					glassHits = glassHits,
					bounces = bounces,
					points = points,
				}
			end
		end

		local finalPos = pos
		local finalTime = simTime
		if spec.cookable and config.autoCookFrag and bestCookPos and bestCookTime then
			finalPos = bestCookPos
			finalTime = bestCookTime
		elseif not firstImpactPos then
			return nil
		end

		return {
			detonatePos = finalPos,
			detonateNormal = firstImpactNormal or Vector3.yAxis,
			detonateTime = finalTime,
			firstImpactPos = firstImpactPos or finalPos,
			firstImpactNormal = firstImpactNormal or Vector3.yAxis,
			firstImpactTime = firstImpactTime or finalTime,
			glassHits = glassHits,
			bounces = bounces,
			points = points,
		}
	end

	local function scoreSimulation(sim, spec, targetFeet, targetTorso, targetHead, localPos, losParams, tag)
		if not (sim and sim.detonatePos) then
			return nil
		end

		local detPos = sim.detonatePos

		-- Self-damage safety guard: never blow up / burn / blind ourselves
		if spec.selfSafeRadius > 0 and localPos then
			local selfDist = (detPos - localPos).Magnitude
			if selfDist <= spec.selfSafeRadius then
				if (not spec.requiresBlastLos) or hasClearBlastLos(detPos, localPos, localPos + Vector3.new(0, 1.5, 0), losParams) then
					return nil
				end
			end
		end

		local distToBody = (detPos - targetTorso).Magnitude
		local distToFeet = (detPos - targetFeet).Magnitude
		local effDist = math.min(distToBody, distToFeet)
		if effDist > spec.effectiveRadius then
			return nil
		end

		if spec.requiresBlastLos then
			if not hasClearBlastLos(detPos, targetTorso, targetHead, losParams) then
				return nil
			end
		end

		local expectedDamage = 0
		local baseScore = 0
		if spec.damageCurve then
			expectedDamage = evalCurve(spec.damageCurve, effDist * METERS_PER_STUD)
			if expectedDamage < 20 then
				return nil
			end
			baseScore = expectedDamage
		else
			local closeness = math.clamp(1 - (effDist / math.max(spec.effectiveRadius, 0.1)), 0, 1)
			baseScore = 30 + closeness * 110
			if spec.detonate == "Shatter" and sim.detonateNormal and sim.detonateNormal.Y < 0.4 then
				-- Slight preference for floor fire pools over high vertical wall shatter
				baseScore = baseScore - 12
			end
		end

		-- Favor faster flight times (harder to dodge) and cleaner paths
		local timePenalty = math.min((sim.detonateTime or 2) * 6, 30)
		local bouncePenalty = (sim.bounces or 0) * 5
		local totalScore = baseScore - timePenalty - bouncePenalty

		local idealCook = 0
		if spec.cookable and config.autoCookFrag then
			local targetFlight = sim.detonateTime or sim.firstImpactTime or 1.5
			local rawCook = spec.fuse - targetFlight - (spec.cookMargin or 0.2)
			idealCook = math.clamp(rawCook, 0, math.max(0, spec.fuse - 1.35))
		end

		local modeTag = tag or "DIRECT"
		if sim.glassHits > 0 then
			modeTag = (sim.bounces > 0 and spec.canBounce and tag == "BANK") and "GLASS BANK" or "GLASS"
		end

		return {
			score = totalScore,
			expectedDamage = math.floor(expectedDamage + 0.5),
			effDist = effDist,
			idealCook = idealCook,
			modeTag = modeTag,
			sim = sim,
		}
	end

	-- Solves & simulates aiming at a desired landing/impact point with right-hand offset + glass speed-loss refinement
	local function evaluateAimPoint(aimPoint, underhand, arcIndex, spec, eyePos, leanVec, hrpPos, floorVel, baseIgnore, losParams, targetFeet, targetTorso, targetHead, localPos, tag, dt)
		local speed = underhand and UNDERHAND_SPEED or OVERHAND_SPEED
		local currentTarget = aimPoint
		local bestEval = nil
		local bestLook = nil
		local approxOrigin = eyePos + Vector3.new(0, underhand and -0.3 or 0.6, 0)

		for iter = 1, 3 do
			local angles, horizDir = solveLaunchAngles(approxOrigin, currentTarget, speed)
			if not angles then
				break
			end
			local pitchRad = angles[arcIndex]
			if not pitchRad then
				break
			end
			local aimLook = aimLookFromLaunchAngles(horizDir, pitchRad, underhand)
			if not aimLook then
				break
			end

			local realOrigin, realVel = computeLaunchVectors(aimLook, eyePos, leanVec, hrpPos, floorVel, underhand)
			-- One quick re-solve on iteration 1 to account for exact 0.7 st lateral hand offset
			if iter == 1 and (realOrigin - approxOrigin).Magnitude > 0.25 then
				approxOrigin = realOrigin
				local adjAngles, adjHoriz = solveLaunchAngles(realOrigin, currentTarget, speed)
				if adjAngles and adjAngles[arcIndex] then
					local adjLook = aimLookFromLaunchAngles(adjHoriz, adjAngles[arcIndex], underhand)
					if adjLook then
						aimLook = adjLook
						realOrigin, realVel = computeLaunchVectors(aimLook, eyePos, leanVec, hrpPos, floorVel, underhand)
					end
				end
			end

			local sim = simulateTrajectory(realOrigin, realVel, spec, baseIgnore, losParams, targetTorso, targetHead, dt, false)
			if not sim then
				break
			end

			local eval = scoreSimulation(sim, spec, targetFeet, targetTorso, targetHead, localPos, losParams, tag)
			if eval and (not bestEval or eval.score > bestEval.score) then
				bestEval = eval
				bestLook = aimLook
			end

			-- If we passed through window glass (0.88x speed loss) or Euler drifted short of aimPoint,
			-- iteratively pull currentTarget further so impact converges onto aimPoint.
			local landPoint = sim.firstImpactPos or sim.detonatePos
			local miss = aimPoint - landPoint
			local shouldRefine = (sim.glassHits > 0 and miss.Magnitude > 1.2) or (iter == 1 and miss.Magnitude > 1.5 and miss.Magnitude < 25)
			if not shouldRefine then
				break
			end
			currentTarget = currentTarget + Vector3.new(miss.X * 0.85, math.clamp(miss.Y * 0.5, -4, 6), miss.Z * 0.85)
		end

		if bestEval and bestLook then
			bestEval.aimDir = bestLook
			bestEval.underhand = underhand
			bestEval.highArc = (arcIndex == 2)
			return bestEval
		end
		return nil
	end

	local function solveForEnemy(enemyModel, itemId, spec, localCharacter, camService, camera, currentUnderhand)
		local hrp = localCharacter:FindFirstChild("HumanoidRootPart")
		local head = localCharacter:FindFirstChild("Head")
		if not (hrp and hrp:IsA("BasePart")) then
			return nil
		end

		local eyePos, leanVec = nil, nil
		if camService and type(camService.getEye) == "function" then
			local okEye, p, l = pcall(camService.getEye, localCharacter)
			if okEye and typeof(p) == "Vector3" and typeof(l) == "Vector3" then
				eyePos, leanVec = p, l
			end
		end
		if not eyePos then
			eyePos = (head and head:IsA("BasePart")) and head.Position or (hrp.Position + Vector3.new(0, 1.5, 0))
			leanVec = Vector3.zero
		end

		local rawFeet, rawTorso, rawHead = getTargetPositions(enemyModel)
		if not rawTorso then
			return nil
		end

		local baseIgnore = buildWorldIgnore(localCharacter)
		local losParams = makeWorldRayParams(baseIgnore, true)
		local floorVel = getFloorVelocity(hrp)
		local localPos = hrp.Position

		-- Predict enemy horizontal movement (clamped against solid walls so we don't predict into walls)
		local predShift = Vector3.zero
		if config.movePrediction then
			local horizVel = getSmoothedTargetVelocity(enemyModel, rawTorso)
			if horizVel.Magnitude > 1.0 then
				local approxDist = (rawTorso - eyePos).Magnitude
				local approxFlight = math.clamp(approxDist / OVERHAND_SPEED, 0.25, 1.6)
				local wantShift = horizVel * (approxFlight * 0.65)
				if wantShift.Magnitude > 18 then
					wantShift = wantShift.Unit * 18
				end
				local moveHit = Workspace:Raycast(rawTorso, wantShift, losParams)
				if moveHit then
					predShift = wantShift.Unit * math.max(0, moveHit.Distance - 1.5)
				else
					predShift = wantShift
				end
			end
		end

		local targetFeet = rawFeet + predShift
		local targetTorso = rawTorso + predShift
		local targetHead = rawHead + predShift
		local distToTarget = (targetTorso - eyePos).Magnitude

		local best = nil
		local function trySolution(cand)
			if cand and (not best or cand.score > best.score) then
				best = cand
			end
		end

		local function isGreatScore(cand)
			if not cand then
				return false
			end
			if spec.damageCurve then
				return cand.expectedDamage >= 145 and (cand.sim.detonateTime or 9) <= 2.4
			end
			return cand.effDist <= (spec.lethalRadius * 0.85) and (cand.sim.detonateTime or 9) <= 2.2
		end

		local tryModes
		if config.allowUnderhand then
			tryModes = { false } -- Overhand first
			if distToTarget <= 75 then
				table.insert(tryModes, true) -- Also test Underhand for close range / low ceilings
			end
		else
			tryModes = { currentUnderhand == true }
		end
		local tryArcs = config.allowHighArc and { 1, 2 } or { 1 }

		-- TIER 0: Direct throw to target feet/center (Low Arc & High Arc; Overhand & Underhand)
		local directPoint = spec.detonate == "Shatter" and targetFeet or (targetFeet + Vector3.new(0, 0.35, 0))
		for _, underhand in ipairs(tryModes) do
			for _, arcIdx in ipairs(tryArcs) do
				local tag = arcIdx == 2 and "HIGH LOB" or (underhand and "UNDERHAND" or "DIRECT")
				trySolution(evaluateAimPoint(
					directPoint, underhand, arcIdx, spec,
					eyePos, leanVec, hrp.Position, floorVel,
					baseIgnore, losParams, targetFeet, targetTorso, targetHead, localPos, tag, SIM_DT_COARSE
				))
				if isGreatScore(best) then
					break
				end
			end
			if isGreatScore(best) then
				break
			end
		end

		-- TIER 1: Smart Free-Side / Cover-Edge Splash Ring around target
		-- Finds open floor/space to the Left, Right, or Behind cover that HAS clear blast LOS to target!
		if not isGreatScore(best) then
			local toTarget = Vector3.new(targetTorso.X - eyePos.X, 0, targetTorso.Z - eyePos.Z)
			local fwd = toTarget.Magnitude > 0.01 and toTarget.Unit or Vector3.new(0, 0, -1)
			local right = Vector3.new(-fwd.Z, 0, fwd.X)
			local testedCount = 0

			for _, radius in ipairs(spec.ringRadii) do
				for _, offset in ipairs(RING_OFFSETS) do
					local dir2d = right * offset.r + fwd * offset.f
					local probeTarget = targetTorso + dir2d * radius
					-- Ensure the candidate side is actually reachable from target without passing through a wall
					local wallCheck = Workspace:Raycast(targetTorso, dir2d * radius, losParams)
					local freePos = probeTarget
					if wallCheck then
						if wallCheck.Distance < 1.8 then
							freePos = nil
						else
							freePos = targetTorso + dir2d * math.max(1.2, wallCheck.Distance - 0.6)
						end
					end

					if freePos then
						-- Snap down to real floor so Molotov/Frag lands on actual ground/roof
						local floorHit = Workspace:Raycast(freePos + Vector3.new(0, 1.5, 0), Vector3.new(0, -10, 0), losParams)
						local landPos = floorHit and (floorHit.Position + Vector3.new(0, 0.2, 0)) or (freePos - Vector3.new(0, 2.0, 0))

						if (not spec.requiresBlastLos) or hasClearBlastLos(landPos, targetTorso, targetHead, losParams) then
							testedCount = testedCount + 1
							for _, underhand in ipairs(tryModes) do
								for _, arcIdx in ipairs(tryArcs) do
									local tag = arcIdx == 2 and "SPLASH LOB" or "SIDE SPLASH"
									trySolution(evaluateAimPoint(
										landPos, underhand, arcIdx, spec,
										eyePos, leanVec, hrp.Position, floorVel,
										baseIgnore, losParams, targetFeet, targetTorso, targetHead, localPos, tag, SIM_DT_COARSE
									))
								end
							end
							if isGreatScore(best) or testedCount >= 10 then
								break
							end
						end
					end
				end
				if isGreatScore(best) or testedCount >= 10 then
					break
				end
			end
		end

		-- TIER 2: Wall-Bank / Interior Room Reflector Shot
		-- Casts rays from enemy outward to find interior back/side walls (visible through windows/doorways).
		-- For Frag/Stun/Smoke: bounces off that wall into the enemy's cover!
		-- For Molotov: shatters on a nearby interior wall within fire radius!
		if config.allowWallBounce and not isGreatScore(best) then
			local toTarget = Vector3.new(targetTorso.X - eyePos.X, 0, targetTorso.Z - eyePos.Z)
			local fwd = toTarget.Magnitude > 0.01 and toTarget.Unit or Vector3.new(0, 0, -1)
			local right = Vector3.new(-fwd.Z, 0, fwd.X)
			local maxProbeDist = spec.canBounce and 18 or math.max(spec.effectiveRadius - 0.5, 6)

			for _, probe in ipairs(BANK_PROBE_DIRS) do
				local probeDir = (right * probe.r + fwd * probe.f + Vector3.yAxis * probe.u).Unit
				local wallHit = Workspace:Raycast(targetTorso, probeDir * maxProbeDist, losParams)
				if wallHit and wallHit.Distance >= 1.5 and not isWindowGlass(wallHit.Instance) then
					-- Wall normal should roughly face back toward thrower / enemy opening
					local toThrower = (eyePos - wallHit.Position).Unit
					if wallHit.Normal:Dot(toThrower) > 0.12 then
						local aimOnWall = wallHit.Position + wallHit.Normal * 0.25
						local tag = spec.canBounce and "WALL BANK" or "WALL SPLASH"
						for _, underhand in ipairs(tryModes) do
							trySolution(evaluateAimPoint(
								aimOnWall, underhand, 1, spec,
								eyePos, leanVec, hrp.Position, floorVel,
								baseIgnore, losParams, targetFeet, targetTorso, targetHead, localPos, tag, SIM_DT_COARSE
							))
						end
						if isGreatScore(best) then
							break
						end
					end
				end
			end
		end

		if not best then
			return nil
		end

		-- Final exact verification at Dropzone's real 1/30s simulation step + record 3D preview path
		local finalOrigin, finalVel = computeLaunchVectors(best.aimDir, eyePos, leanVec, hrp.Position, floorVel, best.underhand)
		local exactSim = simulateTrajectory(finalOrigin, finalVel, spec, baseIgnore, losParams, targetTorso, targetHead, SIM_DT_EXACT, config.showTrajectory)
		local verified = scoreSimulation(exactSim, spec, targetFeet, targetTorso, targetHead, localPos, losParams, best.modeTag)
		if not verified then
			return nil
		end

		verified.aimDir = best.aimDir
		verified.underhand = best.underhand
		verified.highArc = best.highArc
		verified.targetModel = enemyModel
		verified.targetPos = targetTorso
		verified.itemId = itemId
		verified.spec = spec
		verified.solvedAt = os.clock()
		return verified
	end

	-- 3D Neon Trajectory Preview (Arc Dots + Landing Ring + Effective Blast/Fire Ring + Label)
	local function ensurePreviewVisuals()
		if state.previewFolder and state.previewFolder.Parent then
			return true
		end
		local folder = Instance.new("Folder")
		folder.Name = "SempatSmartThrowPreview"
		state.previewFolder = folder
		table.clear(state.previewDots)

		for i = 1, 32 do
			local dot = Instance.new("Part")
			dot.Name = "ArcDot" .. i
			dot.Shape = Enum.PartType.Ball
			dot.Size = Vector3.new(0.22, 0.22, 0.22)
			dot.Material = Enum.Material.Neon
			dot.Color = Color3.fromRGB(90, 235, 255)
			dot.Transparency = 0.2
			dot.Anchored = true
			dot.CanCollide = false
			dot.CanQuery = false
			dot.CanTouch = false
			dot.CastShadow = false
			dot.CFrame = CFrame.new(0, -10000, 0)
			dot.Parent = folder
			state.previewDots[i] = dot
		end

		local ring = Instance.new("Part")
		ring.Name = "LandingMarker"
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.08, 2.2, 2.2)
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(255, 200, 75)
		ring.Transparency = 0.25
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.CFrame = CFrame.new(0, -10000, 0)
		ring.Parent = folder
		state.previewRing = ring

		local blastRing = Instance.new("Part")
		blastRing.Name = "BlastRadius"
		blastRing.Shape = Enum.PartType.Cylinder
		blastRing.Size = Vector3.new(0.04, 16, 16)
		blastRing.Material = Enum.Material.Neon
		blastRing.Color = Color3.fromRGB(255, 95, 80)
		blastRing.Transparency = 0.82
		blastRing.Anchored = true
		blastRing.CanCollide = false
		blastRing.CanQuery = false
		blastRing.CanTouch = false
		blastRing.CastShadow = false
		blastRing.CFrame = CFrame.new(0, -10000, 0)
		blastRing.Parent = folder
		state.previewBlastRing = blastRing

		local labelPart = Instance.new("Part")
		labelPart.Name = "LabelAnchor"
		labelPart.Size = Vector3.new(0.2, 0.2, 0.2)
		labelPart.Transparency = 1
		labelPart.Anchored = true
		labelPart.CanCollide = false
		labelPart.CanQuery = false
		labelPart.CanTouch = false
		labelPart.CastShadow = false
		labelPart.CFrame = CFrame.new(0, -10000, 0)
		labelPart.Parent = folder
		state.previewLabelPart = labelPart

		local bb = Instance.new("BillboardGui")
		bb.Name = "Tag"
		bb.Size = UDim2.fromOffset(175, 28)
		bb.StudsOffset = Vector3.new(0, 1.8, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 400
		bb.Parent = labelPart

		local txt = Instance.new("TextLabel")
		txt.Size = UDim2.fromScale(1, 1)
		txt.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
		txt.BackgroundTransparency = 0.25
		txt.TextColor3 = Color3.fromRGB(255, 235, 130)
		txt.Font = Enum.Font.GothamBold
		txt.TextSize = 12
		txt.Text = ""
		txt.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 5)
		corner.Parent = txt
		state.previewLabel = txt

		return true
	end

	local function hidePreview()
		if not state.previewVisible then
			return
		end
		state.previewVisible = false
		if state.previewFolder then
			state.previewFolder.Parent = nil
		end
	end

	local function renderPreview(solution, readyToRelease)
		if not (config.showTrajectory and solution and solution.sim and solution.sim.points) then
			hidePreview()
			return
		end
		ensurePreviewVisuals()

		local pts = solution.sim.points
		local totalPts = #pts
		local dotCount = #state.previewDots
		local hiddenCf = CFrame.new(0, -10000, 0)
		local parts = {}
		local cfs = {}

		local arcColor
		if readyToRelease then
			arcColor = Color3.fromRGB(90, 255, 130)
		elseif solution.modeTag == "WALL BANK" or solution.modeTag == "GLASS BANK" then
			arcColor = Color3.fromRGB(190, 130, 255)
		elseif solution.modeTag == "GLASS" then
			arcColor = Color3.fromRGB(100, 235, 255)
		elseif solution.itemId == "Molotov" then
			arcColor = Color3.fromRGB(255, 145, 55)
		else
			arcColor = Color3.fromRGB(255, 210, 80)
		end

		for i = 1, dotCount do
			local dot = state.previewDots[i]
			table.insert(parts, dot)
			if totalPts >= 2 then
				local idx = math.clamp(math.floor(((i - 1) / math.max(dotCount - 1, 1)) * (totalPts - 1) + 1.5), 1, totalPts)
				dot.Color = arcColor
				table.insert(cfs, CFrame.new(pts[idx]))
			else
				table.insert(cfs, hiddenCf)
			end
		end

		local detPos = solution.sim.detonatePos
		local detNormal = solution.sim.detonateNormal or Vector3.yAxis
		local upAlign = CFrame.lookAt(detPos + detNormal * 0.05, detPos + detNormal * 2) * CFrame.Angles(0, math.pi * 0.5, 0)

		if state.previewRing then
			state.previewRing.Color = arcColor
			table.insert(parts, state.previewRing)
			table.insert(cfs, upAlign)
		end

		if state.previewBlastRing then
			local rad = solution.spec.lethalRadius or solution.spec.effectiveRadius
			local diam = math.clamp(rad * 2, 4, 42)
			state.previewBlastRing.Size = Vector3.new(0.04, diam, diam)
			state.previewBlastRing.Color = readyToRelease and Color3.fromRGB(90, 255, 130) or Color3.fromRGB(255, 95, 75)
			table.insert(parts, state.previewBlastRing)
			table.insert(cfs, CFrame.new(detPos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi * 0.5))
		end

		if state.previewLabelPart and state.previewLabel then
			table.insert(parts, state.previewLabelPart)
			table.insert(cfs, CFrame.new(detPos))
			local suffix
			if readyToRelease then
				suffix = "RELEASE!"
			elseif solution.expectedDamage and solution.expectedDamage > 0 then
				suffix = tostring(solution.expectedDamage) .. " DMG"
			else
				suffix = string.format("%.1f st", solution.effDist or 0)
			end
			local handTag = solution.underhand and " [LOW]" or ""
			state.previewLabel.Text = string.format("%s%s · %s", solution.modeTag, handTag, suffix)
			state.previewLabel.TextColor3 = arcColor
		end

		Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)

		if not state.previewVisible then
			state.previewVisible = true
			if state.previewFolder then
				state.previewFolder.Parent = Workspace.CurrentCamera or Workspace
			end
		end
	end

	local function getHeldSupportedThrowable(localCharacter)
		if not (localCharacter and localCharacter.Parent) then
			return nil, nil, nil
		end
		if localCharacter:GetAttribute("EquippedSlot") ~= "Throwable" then
			return nil, nil, nil
		end
		local itemId = localCharacter:GetAttribute("Equipped")
		if type(itemId) ~= "string" then
			return nil, nil, nil
		end
		if itemId == "Smoke" and not config.includeSmoke then
			return nil, nil, nil
		end
		local spec = THROWABLE_SPECS[itemId]
		if not spec then
			return nil, nil, nil
		end

		local tcs = resolveThrowableClientService()
		local tState = nil
		if tcs then
			local okSt, st = pcall(tcs.getState)
			if okSt and type(st) == "table" then
				tState = st
			end
		end
		return itemId, spec, tState
	end

	local function canActThrowable(localCharacter, camService)
		if not (localCharacter and localCharacter.Parent) then
			return false
		end
		if UserInputService:GetFocusedTextBox() ~= nil then
			return false
		end
		if
			localCharacter:GetAttribute("Eliminated") == true
			or localCharacter:GetAttribute("Knocked") == true
			or localCharacter:GetAttribute("Deploy") ~= nil
			or localCharacter:GetAttribute("InVehicle") == true
			or localCharacter:GetAttribute("UsingItem") ~= nil
		then
			return false
		end
		local hum = localCharacter:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return false
		end
		local swapReadyAt = localCharacter:GetAttribute("SwapReadyAt")
		if type(swapReadyAt) == "number" and Workspace:GetServerTimeNow() < swapReadyAt then
			return false
		end
		if camService then
			if type(camService.isLookFrozen) == "function" then
				local okF, frozen = pcall(camService.isLookFrozen)
				if okF and frozen then
					return false
				end
			end
			if type(camService.getMode) == "function" then
				local okM, mode = pcall(camService.getMode)
				if okM and (mode == "Lobby" or mode == "Spectate" or mode == "Deploy") then
					return false
				end
			end
			if UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
				return false
			end
		end
		local inputSvc = deps.resolveInputClientService()
		if inputSvc and type(inputSvc.getContext) == "function" then
			local okC, ctx = pcall(inputSvc.getContext)
			if okC and ctx ~= "Game" then
				return false
			end
		end
		return true
	end

	local function selectBestEnemyForThrow(camera, localCharacter, camPos, currentLook)
		local vp = camera.ViewportSize
		local cx = vp.X * 0.5
		local cy = vp.Y * 0.5
		local fov = math.max(config.fovRadius or 220, 40)
		local maxRange = math.max(config.maxRange or 160, 20)
		local list = {}
		local flatLook = Vector3.new(currentLook.X, 0, currentLook.Z)
		local hasFlatLook = flatLook.Magnitude > 0.01
		if hasFlatLook then
			flatLook = flatLook.Unit
		end

		for _, enemyModel in ipairs(deps.collectEnemyCandidates(localCharacter)) do
			local _, torsoPos = getTargetPositions(enemyModel)
			if torsoPos then
				local worldDist = (torsoPos - camPos).Magnitude
				if worldDist > 2 and worldDist <= maxRange then
					local screenDist = deps.getScreenDistanceInFov(camera, torsoPos, cx, cy, fov)
					-- Preserve lock on active throw target even when camera pitches UP into the sky for a high lob!
					if not screenDist and enemyModel == state.lastSolvedTarget and hasFlatLook then
						local toEnemyFlat = Vector3.new(torsoPos.X - camPos.X, 0, torsoPos.Z - camPos.Z)
						if toEnemyFlat.Magnitude > 0.1 then
							local yawDeg = math.deg(math.acos(math.clamp(flatLook:Dot(toEnemyFlat.Unit), -1, 1)))
							if yawDeg <= 48 then
								screenDist = yawDeg
							end
						end
					end
					if screenDist then
						local bucket, primary, secondary = deps.scoreEnemyCandidate(enemyModel, screenDist, worldDist)
						if enemyModel == state.lastSolvedTarget then
							bucket = bucket - 10
						end
						table.insert(list, {
							model = enemyModel,
							bucket = bucket,
							primary = primary,
							secondary = secondary,
						})
					end
				end
			end
		end

		table.sort(list, function(a, b)
			return deps.isBetterCandidate(a.bucket, a.primary, a.secondary, b.bucket, b.primary, b.secondary)
		end)
		return list
	end

	local function resetRuntime(releasePin)
		state.pendingAction = nil
		state.cachedSolution = nil
		state.lastSolvedTarget = nil
		state.lastSafeAimDir = nil
		state.lostWhileCookingAt = nil
		hidePreview()
		if releasePin and state.scriptOwnsPin then
			state.scriptOwnsPin = false
			local inputSvc = deps.resolveInputClientService()
			if inputSvc and type(inputSvc.trigger) == "function" then
				if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
					pcall(inputSvc.trigger, "Fire", "End")
				end
			end
		else
			state.scriptOwnsPin = false
		end
	end

	local controller = {
		config = config,
	}

	function controller:isActive()
		return config.enabled == true
	end

	function controller:hidePreview()
		hidePreview()
	end

	function controller:reset()
		resetRuntime(true)
	end

	function controller:destroy()
		resetRuntime(true)
		if state.previewFolder then
			state.previewFolder:Destroy()
			state.previewFolder = nil
		end
		table.clear(state.previewDots)
		state.previewRing = nil
		state.previewBlastRing = nil
		state.previewLabelPart = nil
		state.previewLabel = nil
	end

	function controller:stepPre(camera, localCharacter, camService)
		state.pendingAction = nil

		if not config.enabled then
			resetRuntime(true)
			return false
		end

		local itemId, spec, tState = getHeldSupportedThrowable(localCharacter)
		if not (itemId and spec) then
			resetRuntime(false)
			return false
		end

		if not canActThrowable(localCharacter, camService) then
			hidePreview()
			return true
		end

		local now = os.clock()
		local phase = tState and tState.phase or "Idle"
		local currentUnderhand = tState and tState.underhand == true or false
		local cooking = tState and tState.cooking == true or false
		local cookLeft = tState and tonumber(tState.cookLeft) or nil
		local cookStart = tState and tonumber(tState.cookStart) or nil
		local pinPulling = tState and tState.pinPull == true or false

		if phase ~= "Ready" then
			state.scriptOwnsPin = false
		end

		local camPos = camera.CFrame.Position
		local currentLook = camera.CFrame.LookVector
		if camService and type(camService.getAimRay) == "function" then
			local okRay, rayPos, rayLook = pcall(camService.getAimRay)
			if okRay and typeof(rayPos) == "Vector3" and typeof(rayLook) == "Vector3" and rayLook.Magnitude > 0.001 then
				camPos = rayPos
				currentLook = rayLook.Unit
			end
		end

		-- Throttled trajectory re-solve (~14 Hz) for zero frame stutter; immediately re-solve on item change
		local needSolve = (state.cachedSolution == nil)
			or (state.lastSolvedItem ~= itemId)
			or ((now - state.lastSolveAt) >= 0.07)

		if needSolve then
			state.lastSolveAt = now
			state.lastSolvedItem = itemId
			local newSolution = nil

			local ranked = selectBestEnemyForThrow(camera, localCharacter, camPos, currentLook)
			local maxTries = math.min(#ranked, 3)
			for i = 1, maxTries do
				local sol = solveForEnemy(ranked[i].model, itemId, spec, localCharacter, camService, camera, currentUnderhand)
				if sol then
					newSolution = sol
					break
				end
			end
			state.cachedSolution = newSolution
			state.lastSolvedTarget = newSolution and newSolution.targetModel or nil
			if newSolution and newSolution.aimDir then
				state.lastSafeAimDir = newSolution.aimDir
				state.lostWhileCookingAt = nil
			end
		elseif state.cachedSolution and not deps.isValidEnemyCharacter(localCharacter, state.cachedSolution.targetModel) then
			state.cachedSolution = nil
			state.lastSolvedTarget = nil
		end

		local sol = state.cachedSolution

		-- Emergency cook safety: NEVER let a cooked Frag detonate in our hand!
		if cooking and state.scriptOwnsPin then
			local forceRelease = (cookLeft and cookLeft <= 1.15)
			if not sol then
				state.lostWhileCookingAt = state.lostWhileCookingAt or now
				if (now - state.lostWhileCookingAt) >= 0.35 then
					forceRelease = true
				end
			else
				state.lostWhileCookingAt = nil
			end
			if forceRelease then
				local safeDir = (sol and sol.aimDir) or state.lastSafeAimDir
				if safeDir then
					deps.applyAimDirection(camService, camPos, safeDir, camPos + safeDir * 40)
				end
				state.pendingAction = "ReleaseThrow"
				renderPreview(sol, true)
				return true
			end
		else
			state.lostWhileCookingAt = nil
		end

		if not sol then
			hidePreview()
			return true
		end

		local isAutoMode = (config.triggerMode == "Auto Throw")
		local canStartAutoThrow = (phase == "Idle") and ((now - state.lastAutoThrowAt) >= (THROW_COOLDOWN + 0.08))
		local shouldAim = (phase == "Ready") or (isAutoMode and canStartAutoThrow)

		-- Check cook readiness
		local cookReady = true
		if cooking and spec.cookable and config.autoCookFrag and cookStart then
			local cookElapsed = math.max(0, now - cookStart)
			if cookElapsed < (sol.idealCook or 0) then
				cookReady = false
			end
		end

		local readyToRelease = (phase == "Ready") and (not pinPulling) and cookReady
		renderPreview(sol, readyToRelease)

		if not shouldAim then
			return true
		end

		-- Aim directly onto the exact ballistic pitch/yaw solution
		deps.applyAimDirection(camService, camPos, sol.aimDir, camPos + sol.aimDir * 40)

		local aimAngleDeg = math.deg(math.acos(math.clamp(currentLook.Unit:Dot(sol.aimDir.Unit), -1, 1)))

		if isAutoMode then
			if phase == "Idle" then
				if (now - state.lastAutoThrowAt) >= (THROW_COOLDOWN + 0.08) then
					if currentUnderhand ~= sol.underhand then
						state.pendingAction = "ToggleUnderhand"
					elseif aimAngleDeg <= 3.5 then
						state.pendingAction = "PullPin"
					end
				end
			elseif phase == "Ready" then
				if currentUnderhand ~= sol.underhand then
					state.pendingAction = "ToggleUnderhand"
				elseif (not pinPulling) and cookReady and aimAngleDeg <= 2.5 then
					state.pendingAction = "ReleaseThrow"
				end
			end
		else
			-- "On Pin Pull (LMB)" mode: auto-select Overhand/Underhand if allowed, user releases LMB to throw
			if phase == "Ready" and config.allowUnderhand and currentUnderhand ~= sol.underhand then
				state.pendingAction = "ToggleUnderhand"
			end
		end

		return true
	end

	function controller:stepPost()
		local action = state.pendingAction
		if not action then
			return
		end
		state.pendingAction = nil

		local inputSvc = deps.resolveInputClientService()
		if not (inputSvc and type(inputSvc.trigger) == "function") then
			return
		end

		if action == "ToggleUnderhand" then
			pcall(inputSvc.trigger, "Aim", "Tap")
		elseif action == "PullPin" then
			state.scriptOwnsPin = true
			state.scriptPinStartedAt = os.clock()
			pcall(inputSvc.trigger, "Fire", "Begin")
		elseif action == "ReleaseThrow" then
			state.scriptOwnsPin = false
			state.lastAutoThrowAt = os.clock()
			pcall(inputSvc.trigger, "Fire", "End")
		end
	end

	return controller
end

return {
	create = createController,
	THROWABLE_SPECS = THROWABLE_SPECS,
}
