--[[
  3D / 360° Spatial Audio engine for Dropzone.
  Loaded lazily via functions/load_module.lua ("audio/dropzone_spatial")
  when the user enables Spatial Audio or runs the 360° orbit test.

  Enhances:
    - Footsteps (workspace.Live): foot-level point emitters, InverseTapered rolloff,
      FootstepConfig tuning, and pre-warmed HRTF voices.
    - Gunshots (workspace.FX.CombatFxHost Gun1..Gun14): near & distant 360° voices.
    - World & Combat SFX (Snd1..Snd32, AudioEmitters.AudioAnchor, Vehicles).
    - Per-frame 360° cueing: front/behind pinna shadow, above/below floor tilt,
      distance air absorption, and exponentially smoothed wall occlusion.
]]

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local SoundService = cloneref(game:GetService("SoundService"))
local ContentProvider = cloneref(game:GetService("ContentProvider"))

local LocalPlayer = Players.LocalPlayer

local CONST = {
	RENDER_STEP_NAME = "SempatDropzoneSpatialAudio",
	HOST_NAME = "SempatSpatialAudioHost",
	EQ_NAME = "SempatSpatialEQ",
	INTERACTION_GROUP = "SempatSpatial",
	INIT_VOICES = 4,
	MAX_VOICES = 24,
	UNITS_STUDS_PER_METER = 1 / 0.36,
	OCC_INTERVAL = 0.06,
	EXCLUDED_FOLDERS = {
		"Live",
		"Vehicles",
		"Loot",
		"FX",
		"Projectiles",
		"DeployFX",
		"PingFX",
		"FootstepFX",
		"AudioEmitters",
		"ZoneFX",
		"FarViewFX",
		"GlassShards",
		"ArenaFX",
		"StreamFocus",
	},
	NATURE_FOLDERS = { "Nature", "Vegetation" },
	PREWARM_MATERIALS = { "Concrete", "Grass", "Asphalt", "Wood" },
	DEFAULT_TEST_SOUND_ID = "rbxassetid://101027282350561",
}

local function safeSet(inst, prop, val)
	return pcall(function()
		inst[prop] = val
	end)
end

local function safeDestroy(inst)
	if inst then
		pcall(inst.Destroy, inst)
	end
end

local function safeDisconnect(conn)
	if conn then
		pcall(conn.Disconnect, conn)
	end
end

local function createController(opts)
	opts = type(opts) == "table" and opts or {}
	local cfg = opts.cfg
	local notifyFn = type(opts.notify) == "function" and opts.notify or function() end
	local resolveLocalCharacter = type(opts.resolveLocalCharacter) == "function" and opts.resolveLocalCharacter or function()
		return LocalPlayer and LocalPlayer.Character
	end
	local isTeammatePlayer = type(opts.isTeammatePlayer) == "function" and opts.isTeammatePlayer or function()
		return false
	end

	local orig = {
		saved = false,
		distanceFactor = nil,
		acousticSim = nil,
		footstepRollOffMode = nil,
		footstepRollOffMin = nil,
		footstepFarMuffle = nil,
		groupVolumes = {},
	}

	local st = {
		hostPart = nil,
		listenerAtt = nil,
		listener = nil,
		deviceOutput = nil,
		listenerWire = nil,
		audioApiReady = false,
		assetPropName = "Asset",
		voices = {},
		voiceCursor = 0,
		legacyTracked = {},
		hookedSounds = {},
		watcherConns = {},
		watcherGen = 0,
		footstepConfig = nil,
		footstepConfigTried = false,
		rayParams = RaycastParams.new(),
		rayFilterAt = -10,
		natureFolders = {},
		listenerSyncAt = 0,
		testToken = 0,
		testVoice = nil,
	}

	st.rayParams.FilterType = Enum.RaycastFilterType.Exclude
	st.rayParams.IgnoreWater = true
	safeSet(st.rayParams, "RespectCanCollide", true)

	local function resolveFootstepConfig()
		if st.footstepConfig ~= nil then
			return st.footstepConfig
		end
		if st.footstepConfigTried then
			return nil
		end
		st.footstepConfigTried = true

		local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
		local systems = relocated and relocated:FindFirstChild("Systems")
		local presentation = systems and systems:FindFirstChild("Presentation")
		local fsSys = presentation and presentation:FindFirstChild("FootstepSystem")
		local pkg = fsSys and fsSys:FindFirstChild("SystemPackage")
		local modScript = pkg and pkg:FindFirstChild("FootstepConfig")
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				st.footstepConfig = mod
				return mod
			end
		end
		return nil
	end

	local function getSoundGroupByPath(...)
		local cur = SoundService
		local count = select("#", ...)
		for i = 1, count do
			if not cur then
				return nil
			end
			local segment = select(i, ...)
			cur = cur:FindFirstChild(segment)
		end
		if cur and cur:IsA("SoundGroup") then
			return cur
		end
		return nil
	end

	local function getSoundGroupChainGain(soundGroup)
		local gain = 1
		local cur = soundGroup
		local depth = 0
		while cur and cur:IsA("SoundGroup") and depth < 8 do
			gain = gain * math.max(0, cur.Volume)
			cur = cur.Parent
			depth = depth + 1
		end
		return gain
	end

	local function saveOriginals()
		if orig.saved then
			return
		end
		orig.saved = true
		pcall(function()
			orig.distanceFactor = SoundService.DistanceFactor
		end)
		pcall(function()
			orig.acousticSim = SoundService.AcousticSimulationEnabled
		end)

		local fsCfg = resolveFootstepConfig()
		if fsCfg then
			orig.footstepRollOffMode = fsCfg.RollOffMode
			orig.footstepRollOffMin = fsCfg.RollOffMin
			orig.footstepFarMuffle = fsCfg.FarMuffle
		end

		local grpMine = getSoundGroupByPath("Master", "Effects", "Footsteps", "FootstepsMine")
		local grpTeam = getSoundGroupByPath("Master", "Effects", "Footsteps", "FootstepsTeam")
		local grpFoot = getSoundGroupByPath("Master", "Effects", "Footsteps")
		if grpMine then
			orig.groupVolumes.Mine = grpMine.Volume
		end
		if grpTeam then
			orig.groupVolumes.Team = grpTeam.Volume
		end
		if grpFoot then
			orig.groupVolumes.Footsteps = grpFoot.Volume
		end
	end

	local function applySoundGroupMix()
		if not cfg.enabled then
			return
		end
		local grpMine = getSoundGroupByPath("Master", "Effects", "Footsteps", "FootstepsMine")
		if grpMine then
			local baseMine = orig.groupVolumes.Mine or 0.5
			grpMine.Volume = math.clamp(baseMine * cfg.ownFootstepGain, 0, 2)
		end
	end

	local function applyFootstepConfigPatch()
		local fsCfg = resolveFootstepConfig()
		if not fsCfg then
			return
		end
		if cfg.enabled and cfg.footsteps then
			fsCfg.RollOffMode = "InverseTapered"
			fsCfg.RollOffMin = cfg.footstepMinDist
			if cfg.engine == "HRTF 360 (Audio API)" then
				fsCfg.FarMuffle = false
			else
				fsCfg.FarMuffle = cfg.airAbsorption and { High = -10, Mid = -3 } or false
			end
		elseif orig.saved then
			if orig.footstepRollOffMode ~= nil then
				fsCfg.RollOffMode = orig.footstepRollOffMode
			end
			if orig.footstepRollOffMin ~= nil then
				fsCfg.RollOffMin = orig.footstepRollOffMin
			end
			fsCfg.FarMuffle = orig.footstepFarMuffle
		end
	end

	local function applySoundServiceSettings()
		if not cfg.enabled then
			if orig.saved then
				if orig.distanceFactor ~= nil then
					safeSet(SoundService, "DistanceFactor", orig.distanceFactor)
				end
				if orig.acousticSim ~= nil then
					safeSet(SoundService, "AcousticSimulationEnabled", orig.acousticSim)
				end
			end
			return
		end

		safeSet(SoundService, "DistanceFactor", CONST.UNITS_STUDS_PER_METER)
		safeSet(SoundService, "AcousticSimulationEnabled", cfg.acousticSim == true)
		if st.listener and st.listener.Parent then
			safeSet(st.listener, "AcousticSimulationEnabled", cfg.acousticSim == true)
		end
		for i = 1, #st.voices do
			local v = st.voices[i]
			if v and v.emitter and v.emitter.Parent then
				safeSet(v.emitter, "AcousticSimulationEnabled", cfg.acousticSim == true)
			end
		end
	end

	local function getListenerCFrame()
		local camera = Workspace.CurrentCamera
		local localChar = resolveLocalCharacter()
		local head = localChar and localChar:FindFirstChild("Head")
		if not (head and head:IsA("BasePart")) then
			head = nil
		end

		if cfg.listenerMode == "Camera" then
			return (camera and camera.CFrame) or (head and head.CFrame) or CFrame.new()
		elseif cfg.listenerMode == "Character Head" then
			return (head and head.CFrame) or (camera and camera.CFrame) or CFrame.new()
		end
		if head and camera then
			local camCF = camera.CFrame
			return CFrame.fromMatrix(head.Position, camCF.RightVector, camCF.UpVector)
		end
		return (camera and camera.CFrame) or (head and head.CFrame) or CFrame.new()
	end

	local function syncLegacyListener(force)
		local now = os.clock()
		if not force and (now - st.listenerSyncAt) < 0.2 then
			return
		end
		st.listenerSyncAt = now

		local localChar = resolveLocalCharacter()
		local head = localChar and localChar:FindFirstChild("Head")
		if not (head and head:IsA("BasePart")) then
			head = nil
		end

		if cfg.listenerMode == "Camera" or not head then
			pcall(SoundService.SetListener, SoundService, Enum.ListenerType.Camera)
		elseif cfg.listenerMode == "Character Head" then
			pcall(SoundService.SetListener, SoundService, Enum.ListenerType.ObjectCFrame, head)
		else
			pcall(SoundService.SetListener, SoundService, Enum.ListenerType.ObjectPosition, head)
		end
	end

	local function updateListenerAngleCurve()
		if not (st.listener and st.listener.Parent) then
			return
		end
		local s = cfg.frontBackCue and math.clamp(cfg.cueStrength, 0, 2) or 0
		local sideDrop = math.clamp(0.06 * s, 0, 0.14)
		local rearDrop = math.clamp(0.18 * s, 0, 0.34)
		pcall(st.listener.SetAngleAttenuation, st.listener, {
			[0] = 1.0,
			[45] = 1.0 - sideDrop * 0.25,
			[90] = 1.0 - sideDrop,
			[135] = 1.0 - rearDrop * 0.72,
			[180] = 1.0 - rearDrop,
		})
	end

	local function buildDistanceCurve(minDist, maxDist)
		local mn = math.max(1, minDist or 4)
		local mx = math.max(mn + 4, maxDist or 120)
		local span = mx - mn
		local curve = {
			[0] = 1.0,
			[mn] = 1.0,
		}
		for i = 1, 9 do
			local frac = i / 10
			local d = mn + span * (frac * frac)
			local inv = mn / d
			local taper = 1 - ((d - mn) / span) ^ 1.7
			curve[d] = math.clamp(inv * (0.28 + 0.72 * taper), 0.005, 1.0)
		end
		curve[mx] = 0.0
		return curve
	end

	local function applyEmitterDistanceCurve(emitter, minDist, maxDist)
		safeSet(emitter, "DistanceAttenuationMode", Enum.DistanceAttenuationMode.Custom)
		pcall(emitter.SetDistanceAttenuation, emitter, buildDistanceCurve(minDist, maxDist))
	end

	local function setAudioPlayerAsset(ap, assetId)
		if safeSet(ap, st.assetPropName, assetId) then
			return true
		end
		if st.assetPropName == "Asset" and safeSet(ap, "AssetId", assetId) then
			st.assetPropName = "AssetId"
			return true
		end
		return false
	end

	local function isAudioPlayerReady(ap)
		local ok, ready = pcall(function()
			return ap.IsReady == true
		end)
		return ok and ready or (not ok)
	end

	local function createVoiceSlot(index)
		if not (st.hostPart and st.hostPart.Parent) then
			return nil
		end
		local att = Instance.new("Attachment")
		att.Name = "VoiceAtt_" .. tostring(index)
		att.WorldPosition = Vector3.new(0, -1000, 0)
		att.Parent = st.hostPart

		local player = Instance.new("AudioPlayer")
		player.Name = "VoicePlayer_" .. tostring(index)
		safeSet(player, "AutoLoad", true)
		player.Volume = 0
		player.Looping = false
		player.Parent = att

		local eq = Instance.new("AudioEqualizer")
		eq.Name = "VoiceEQ_" .. tostring(index)
		eq.LowGain = 0
		eq.MidGain = 0
		eq.HighGain = 0
		eq.Parent = att

		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "VoiceEmitter_" .. tostring(index)
		safeSet(emitter, "AudioInteractionGroup", CONST.INTERACTION_GROUP)
		safeSet(emitter, "AcousticSimulationEnabled", cfg.acousticSim == true)
		emitter.Parent = att

		local w1 = Instance.new("Wire")
		w1.SourceInstance = player
		w1.TargetInstance = eq
		w1.Parent = att

		local w2 = Instance.new("Wire")
		w2.SourceInstance = eq
		w2.TargetInstance = emitter
		w2.Parent = att

		local voice = {
			active = false,
			att = att,
			player = player,
			eq = eq,
			emitter = emitter,
			lastAsset = "",
			lastMinDist = -1,
			lastMaxDist = -1,
			srcSound = nil,
			cat = "world",
			baseVol = 0,
			groupRef = nil,
			isTeammate = false,
			followPart = nil,
			worldPos = Vector3.new(0, -1000, 0),
			startPos = 0,
			stopAtTimePos = nil,
			hardEndClock = 0,
			startedAt = 0,
			seekApplied = true,
			rollOffMin = 4,
			rollOffMax = 120,
			occSmooth = 0,
			occTarget = 0,
			nextOccAt = 0,
			isTest = false,
		}
		st.voices[index] = voice
		return voice
	end

	local function prewarmInitialVoices()
		if not st.audioApiReady then
			return
		end
		local fsCfg = resolveFootstepConfig()
		if not (fsCfg and type(fsCfg.Sounds) == "table") then
			return
		end
		for i, matName in ipairs(CONST.PREWARM_MATERIALS) do
			local entry = fsCfg.Sounds[matName]
			local v = st.voices[i]
			if entry and entry.id and v and not v.active and v.lastAsset == "" then
				local assetId = "rbxassetid://" .. tostring(entry.id)
				if setAudioPlayerAsset(v.player, assetId) then
					v.lastAsset = assetId
				end
			end
		end
	end

	local function destroyAudioApiRig()
		for i = 1, #st.voices do
			local v = st.voices[i]
			if v and v.player then
				pcall(v.player.Stop, v.player)
			end
		end
		table.clear(st.voices)
		st.voiceCursor = 0
		st.testVoice = nil

		safeDestroy(st.listenerWire)
		st.listenerWire = nil
		safeDestroy(st.deviceOutput)
		st.deviceOutput = nil
		safeDestroy(st.listener)
		st.listener = nil
		safeDestroy(st.hostPart)
		st.hostPart = nil
		st.listenerAtt = nil
		st.audioApiReady = false
	end

	local function ensureAudioApiRig()
		if st.audioApiReady and st.hostPart and st.hostPart.Parent and st.listener and st.listener.Parent then
			return true
		end

		destroyAudioApiRig()

		local okProbe, probeErr = pcall(function()
			local testPlayer = Instance.new("AudioPlayer")
			if safeSet(testPlayer, "Asset", "") then
				st.assetPropName = "Asset"
			else
				assert(safeSet(testPlayer, "AssetId", ""), "AudioPlayer has neither Asset nor AssetId")
				st.assetPropName = "AssetId"
			end
			testPlayer:Destroy()

			Instance.new("AudioEmitter"):Destroy()
			Instance.new("AudioListener"):Destroy()
			Instance.new("AudioDeviceOutput"):Destroy()
			Instance.new("AudioEqualizer"):Destroy()
			Instance.new("Wire"):Destroy()
		end)

		if not okProbe then
			warn("[Dropzone Audio] Modern Audio API unavailable, falling back to Enhanced Legacy:", tostring(probeErr))
			return false
		end

		local okBuild, buildErr = pcall(function()
			local hostParent = Workspace:FindFirstChild("AudioEmitters") or Workspace
			local stale = hostParent:FindFirstChild(CONST.HOST_NAME)
			if stale then
				stale:Destroy()
			end

			local host = Instance.new("Part")
			host.Name = CONST.HOST_NAME
			host.Anchored = true
			host.CanCollide = false
			host.CanQuery = false
			host.CanTouch = false
			host.Transparency = 1
			host.Size = Vector3.new(0.2, 0.2, 0.2)
			host.CFrame = CFrame.new(0, 0, 0)
			host.Parent = hostParent
			st.hostPart = host

			local listenerAtt = Instance.new("Attachment")
			listenerAtt.Name = "SpatialListenerAtt"
			listenerAtt.WorldCFrame = getListenerCFrame()
			listenerAtt.Parent = host
			st.listenerAtt = listenerAtt

			local listener = Instance.new("AudioListener")
			listener.Name = "SpatialListener"
			safeSet(listener, "AudioInteractionGroup", CONST.INTERACTION_GROUP)
			safeSet(listener, "AcousticSimulationEnabled", cfg.acousticSim == true)
			listener.Parent = listenerAtt
			st.listener = listener

			local deviceOutput = Instance.new("AudioDeviceOutput")
			deviceOutput.Name = "SempatSpatialOutput"
			safeSet(deviceOutput, "Player", LocalPlayer)
			deviceOutput.Parent = SoundService
			st.deviceOutput = deviceOutput

			local lWire = Instance.new("Wire")
			lWire.Name = "ListenerToOutput"
			lWire.SourceInstance = listener
			lWire.TargetInstance = deviceOutput
			lWire.Parent = listener
			st.listenerWire = lWire

			updateListenerAngleCurve()

			-- Create only a small initial pool; additional voices spawn lazily on demand up to MAX_VOICES
			for i = 1, CONST.INIT_VOICES do
				createVoiceSlot(i)
			end
		end)

		if not okBuild then
			warn("[Dropzone Audio] Failed to build Audio API rig:", tostring(buildErr))
			destroyAudioApiRig()
			return false
		end

		st.audioApiReady = true
		task.defer(prewarmInitialVoices)
		return true
	end

	local function refreshRayFilter()
		local now = os.clock()
		if (now - st.rayFilterAt) < 1.0 then
			return
		end
		st.rayFilterAt = now

		local excl = {}
		for i = 1, #CONST.EXCLUDED_FOLDERS do
			local f = Workspace:FindFirstChild(CONST.EXCLUDED_FOLDERS[i])
			if f then
				table.insert(excl, f)
			end
		end
		if st.hostPart and st.hostPart.Parent then
			table.insert(excl, st.hostPart)
		end
		local cam = Workspace.CurrentCamera
		if cam then
			table.insert(excl, cam)
		end
		st.rayParams.FilterDescendantsInstances = excl

		local mapFolder = Workspace:FindFirstChild("Map")
		local nats = {}
		if mapFolder then
			for i = 1, #CONST.NATURE_FOLDERS do
				local nf = mapFolder:FindFirstChild(CONST.NATURE_FOLDERS[i])
				if nf then
					table.insert(nats, nf)
				end
			end
		end
		st.natureFolders = nats
	end

	local function hitWeight(result)
		local inst = result.Instance
		if inst == Workspace.Terrain then
			return 1.0
		end
		if not inst:IsA("BasePart") or result.Material == Enum.Material.Glass or inst:GetAttribute("Glass") == true or inst:GetAttribute("VehGlass") == true then
			return 0.4
		end
		for i = 1, #st.natureFolders do
			if inst:IsDescendantOf(st.natureFolders[i]) then
				return 0.35
			end
		end
		local sz = inst.Size
		local mn = math.min(sz.X, sz.Y, sz.Z)
		local mx = math.max(sz.X, sz.Y, sz.Z)
		local mid = sz.X + sz.Y + sz.Z - mn - mx
		return (mn < 0.45 or mid < 4) and 0.5 or 1.0
	end

	local function computeOcclusion(listenerPos, srcPos)
		local delta = srcPos - listenerPos
		if delta.Magnitude < 1.5 then
			return 0
		end
		refreshRayFilter()

		local hit1 = Workspace:Raycast(listenerPos, delta, st.rayParams)
		if not hit1 then
			return 0
		end
		local w1 = hitWeight(hit1)
		local hit2 = Workspace:Raycast(srcPos, -delta, st.rayParams)
		if not hit2 then
			return w1
		end
		local w2 = hitWeight(hit2)
		if (hit2.Position - hit1.Position).Magnitude <= 3.0 then
			return math.max(w1, w2)
		end
		if hit2.Instance == hit1.Instance and w1 < 1 then
			return w1
		end
		return math.min(w1 + w2, 1.8)
	end

	local function computeSpatialEQ(listenerCF, srcPos, rollOffMin, rollOffMax, occSmooth, isHrtf)
		local delta = srcPos - listenerCF.Position
		local dist = delta.Magnitude
		local lowGain = 0
		local midGain = 0
		local highGain = 0
		local volMult = 1
		local strength = math.clamp(cfg.cueStrength, 0, 2)

		if dist > 0.05 then
			local dir = delta / dist

			if cfg.frontBackCue and strength > 0 then
				local frontDot = dir:Dot(listenerCF.LookVector)
				local t = math.clamp((0.25 - frontDot) / 1.25, 0, 1)
				local behind = t * t * (3 - 2 * t)
				local rearScale = isHrtf and 0.85 or 1.0
				highGain = highGain - (9.5 * behind * strength * rearScale)
				midGain = midGain - (2.2 * behind * strength * rearScale)
				lowGain = lowGain + (1.0 * behind * strength * rearScale)
			end

			if cfg.elevationCue and strength > 0 then
				local absDy = math.abs(delta.Y)
				if absDy > 2.5 then
					local vertWeight = math.clamp((absDy - 2.5) / 7.5, 0, 1)
					local elev = math.clamp(dir:Dot(listenerCF.UpVector), -1, 1)
					if elev > 0 then
						local amt = elev * vertWeight * strength
						highGain = highGain + 2.8 * amt
						midGain = midGain + 0.8 * amt
						lowGain = lowGain - 5.0 * amt
					else
						local amt = (-elev) * vertWeight * strength
						highGain = highGain - 6.0 * amt
						midGain = midGain - 1.5 * amt
						lowGain = lowGain + 3.2 * amt
					end
				end
			end

			if cfg.airAbsorption then
				local mn = math.max(1, rollOffMin or 4)
				local mx = math.max(mn + 4, rollOffMax or 120)
				local airT = math.clamp((dist - mn) / (mx - mn), 0, 1)
				highGain = highGain - (10.5 * airT)
				midGain = midGain - (2.6 * airT)
			end
		end

		if cfg.liveOcclusion and occSmooth > 0.01 then
			local o = math.clamp(occSmooth, 0, 1.8)
			highGain = highGain - (14.5 * o)
			midGain = midGain - (4.5 * o)
			volMult = math.clamp(1.0 - (0.28 * o), 0.45, 1.0)
		end

		return math.clamp(lowGain, -40, 10), math.clamp(midGain, -40, 10), math.clamp(highGain, -60, 10), volMult
	end

	local function getCategoryGain(cat, isTeammate)
		local master = math.clamp(cfg.masterGain, 0.1, 3)
		if cat == "footstep" then
			return master * (isTeammate and cfg.teamFootstepGain or cfg.enemyFootstepGain)
		elseif cat == "gunshot" then
			return master * cfg.gunshotGain
		end
		return master * cfg.worldGain
	end

	local function resolveSoundWorldPos(sound, charModel, footSide)
		if charModel and charModel.Parent then
			if footSide == "L" or footSide == "R" then
				local leg = charModel:FindFirstChild(footSide == "L" and "Left Leg" or "Right Leg")
				if leg and leg:IsA("BasePart") then
					return leg.CFrame:PointToWorldSpace(Vector3.new(0, -leg.Size.Y * 0.5, 0))
				end
			end
			local root = charModel:FindFirstChild("HumanoidRootPart") or charModel.PrimaryPart
			if root and root:IsA("BasePart") then
				return (footSide == "L" or footSide == "R") and (root.Position - Vector3.new(0, 2.5, 0)) or root.Position
			end
		end

		local parent = sound and sound.Parent
		if parent then
			if parent:IsA("Attachment") then
				return parent.WorldPosition
			elseif parent:IsA("BasePart") then
				return parent.Position
			end
		end
		return nil
	end

	local function estimateUnoccludedVolume(sound)
		local vol = sound.Volume
		local occEq = sound:FindFirstChild("Occlusion")
		if occEq and occEq:IsA("EqualizerSoundEffect") and occEq.Enabled then
			local hg = occEq.HighGain
			if hg <= -22 then
				vol = vol / 0.35
			elseif hg <= -14 then
				vol = vol / 0.55
			elseif hg <= -5 then
				vol = vol / 0.8
			end
		end
		return math.clamp(vol, 0, 4)
	end

	local function isCharacterTeammate(charModel)
		if not charModel then
			return false
		end
		local localChar = resolveLocalCharacter()
		if charModel == localChar then
			return true
		end
		local myTeamId = localChar and localChar:GetAttribute("TeamId")
		local targetTeamId = charModel:GetAttribute("TeamId")
		if myTeamId ~= nil and targetTeamId ~= nil then
			return myTeamId == targetTeamId
		end
		local plr = Players:GetPlayerFromCharacter(charModel)
		return plr ~= nil and isTeammatePlayer(plr, charModel)
	end

	local function isCategoryEnabled(cat)
		if cat == "footstep" then
			return cfg.footsteps == true
		elseif cat == "gunshot" then
			return cfg.gunshots == true
		end
		return cfg.worldSfx == true
	end

	local function allocateVoice(assetId)
		-- 1. Prefer an inactive voice already loaded with the same asset (instant playback)
		for i = 1, #st.voices do
			local v = st.voices[i]
			if not v.active and v ~= st.testVoice and v.lastAsset == assetId then
				return v
			end
		end
		-- 2. Grow pool lazily up to MAX_VOICES when all existing voices are busy or caching other assets
		if #st.voices < CONST.MAX_VOICES then
			for i = 1, #st.voices do
				local v = st.voices[i]
				if not v.active and v ~= st.testVoice and v.lastAsset == "" then
					return v
				end
			end
			local created = createVoiceSlot(#st.voices + 1)
			if created then
				return created
			end
		end
		-- 3. Any inactive voice
		for i = 1, #st.voices do
			st.voiceCursor = (st.voiceCursor % #st.voices) + 1
			local v = st.voices[st.voiceCursor]
			if not v.active and v ~= st.testVoice then
				return v
			end
		end
		-- 4. Steal oldest non-test voice
		local oldest = nil
		local oldestTime = math.huge
		for i = 1, #st.voices do
			local v = st.voices[i]
			if not v.isTest and v ~= st.testVoice and v.startedAt < oldestTime then
				oldestTime = v.startedAt
				oldest = v
			end
		end
		return oldest
	end

	local function releaseVoice(v)
		v.active = false
		v.isTest = false
		v.srcSound = nil
		v.followPart = nil
		v.stopAtTimePos = nil
		pcall(v.player.Stop, v.player)
	end

	local function mirrorSoundToHrtf(sound, cat, charModel)
		if not (st.audioApiReady and sound and sound.Parent) or sound.Looped then
			return false
		end
		local soundId = sound.SoundId
		if type(soundId) ~= "string" or soundId == "" then
			return false
		end

		local rawVol = cfg.liveOcclusion and estimateUnoccludedVolume(sound) or sound.Volume
		if rawVol <= 0.0005 then
			return false
		end

		local footSide = nil
		if cat == "footstep" then
			footSide = (sound.Name == "FootstepL" and "L") or (sound.Name == "FootstepR" and "R") or nil
		end

		local worldPos = resolveSoundWorldPos(sound, charModel, footSide)
		if not worldPos then
			return false
		end

		local voice = allocateVoice(soundId)
		if not voice then
			return false
		end

		local ap = voice.player
		if voice.lastAsset ~= soundId then
			if setAudioPlayerAsset(ap, soundId) then
				voice.lastAsset = soundId
			else
				return false
			end
		end

		if not isAudioPlayerReady(ap) then
			return false
		end

		local speed = math.max(0.1, sound.PlaybackSpeed)
		local regionEnabled = false
		local regionMin = 0
		local regionMax = 0
		pcall(function()
			regionEnabled = sound.PlaybackRegionsEnabled == true
			if regionEnabled then
				local r = sound.PlaybackRegion
				regionMin = r.Min
				regionMax = r.Max
			end
		end)

		local startPos = sound.TimePosition
		if regionEnabled and regionMax > regionMin and (startPos < regionMin or startPos >= regionMax) then
			startPos = regionMin
		end

		local minDist = sound.RollOffMinDistance
		local maxDist = sound.RollOffMaxDistance
		if cat == "footstep" then
			minDist = cfg.footstepMinDist
			maxDist = math.max(minDist + 8, maxDist * cfg.footstepRangeScale)
		elseif cat == "gunshot" then
			minDist = math.max(4, minDist * 0.65)
		else
			minDist = math.max(3, minDist * 0.75)
		end

		local isTeammate = (cat == "footstep") and isCharacterTeammate(charModel) or false
		local listenerCF = getListenerCFrame()
		local initOcc = cfg.liveOcclusion and computeOcclusion(listenerCF.Position, worldPos) or 0
		local lowG, midG, highG, occVol = computeSpatialEQ(listenerCF, worldPos, minDist, maxDist, initOcc, true)

		local groupGain = getSoundGroupChainGain(sound.SoundGroup)
		local catGain = getCategoryGain(cat, isTeammate)
		local finalVol = math.clamp(rawVol * groupGain * catGain * occVol, 0, 6)

		local okPlay = pcall(function()
			voice.att.WorldPosition = worldPos
			ap:Stop()
			ap.Looping = false
			ap.PlaybackSpeed = speed
			ap.TimePosition = startPos
			ap.Volume = finalVol

			voice.eq.LowGain = lowG
			voice.eq.MidGain = midG
			voice.eq.HighGain = highG

			if math.abs(voice.lastMinDist - minDist) > 0.25 or math.abs(voice.lastMaxDist - maxDist) > 1.0 then
				applyEmitterDistanceCurve(voice.emitter, minDist, maxDist)
				voice.lastMinDist = minDist
				voice.lastMaxDist = maxDist
			end

			ap:Play()
		end)

		if not okPlay then
			releaseVoice(voice)
			return false
		end

		safeSet(sound, "Volume", 0)

		local now = os.clock()
		voice.active = true
		voice.isTest = false
		voice.srcSound = sound
		voice.cat = cat
		voice.baseVol = rawVol
		voice.groupRef = sound.SoundGroup
		voice.isTeammate = isTeammate
		voice.followPart = (cat == "footstep" and footSide == nil and charModel) and charModel:FindFirstChild("HumanoidRootPart") or nil
		voice.worldPos = worldPos
		voice.startPos = startPos
		voice.seekApplied = (startPos <= 0.005)
		voice.startedAt = now
		voice.rollOffMin = minDist
		voice.rollOffMax = maxDist
		voice.occSmooth = initOcc
		voice.occTarget = initOcc
		voice.nextOccAt = now + CONST.OCC_INTERVAL

		if regionEnabled and regionMax > regionMin then
			voice.stopAtTimePos = regionMax
			voice.hardEndClock = now + math.max(0.06, (regionMax - startPos) / speed) + 0.04
		else
			voice.stopAtTimePos = nil
			local okTl, tl = pcall(function()
				return sound.TimeLength
			end)
			if okTl and type(tl) == "number" and tl > 0.05 then
				voice.hardEndClock = now + math.max(0.15, (tl - startPos) / speed) + 0.2
			else
				voice.hardEndClock = now + 5.0
			end
		end

		return true
	end

	local function ensureLegacySpatialEQ(sound)
		local eq = sound:FindFirstChild(CONST.EQ_NAME)
		if eq and eq:IsA("EqualizerSoundEffect") then
			return eq
		end
		eq = Instance.new("EqualizerSoundEffect")
		eq.Name = CONST.EQ_NAME
		eq.Archivable = false
		eq.LowGain = 0
		eq.MidGain = 0
		eq.HighGain = 0
		eq.Enabled = true
		eq.Parent = sound
		return eq
	end

	local function attachLegacyTracking(sound, cat, charModel)
		if not (sound and sound.Parent) then
			return
		end
		local entry = st.legacyTracked[sound]
		if not entry then
			entry = {
				cat = cat,
				charModel = charModel,
				footSide = (sound.Name == "FootstepL" and "L") or (sound.Name == "FootstepR" and "R") or nil,
				isTeammate = (cat == "footstep") and isCharacterTeammate(charModel) or false,
				baseVol = nil,
				occSmooth = 0,
				occTarget = 0,
				nextOccAt = 0,
				savedRollOffMode = sound.RollOffMode,
				savedRollOffMin = sound.RollOffMinDistance,
				savedRollOffMax = sound.RollOffMaxDistance,
			}
			st.legacyTracked[sound] = entry
		end

		if cat == "footstep" then
			entry.isTeammate = isCharacterTeammate(charModel)
			safeSet(sound, "RollOffMode", Enum.RollOffMode.InverseTapered)
			safeSet(sound, "RollOffMinDistance", cfg.footstepMinDist)
			safeSet(sound, "RollOffMaxDistance", math.max(cfg.footstepMinDist + 8, sound.RollOffMaxDistance * cfg.footstepRangeScale))
		end

		entry.baseVol = (not sound.Looped) and (cfg.liveOcclusion and estimateUnoccludedVolume(sound) or sound.Volume) or nil

		if cfg.liveOcclusion then
			local gameOcc = sound:FindFirstChild("Occlusion")
			if gameOcc and gameOcc:IsA("EqualizerSoundEffect") and gameOcc.Enabled then
				gameOcc.Enabled = false
			end
		end

		local listenerCF = getListenerCFrame()
		local srcPos = resolveSoundWorldPos(sound, charModel, entry.footSide)
		local eq = ensureLegacySpatialEQ(sound)
		if srcPos then
			local initOcc = cfg.liveOcclusion and computeOcclusion(listenerCF.Position, srcPos) or 0
			entry.occSmooth = initOcc
			entry.occTarget = initOcc
			entry.nextOccAt = os.clock() + CONST.OCC_INTERVAL
			local lowG, midG, highG, occVol = computeSpatialEQ(listenerCF, srcPos, sound.RollOffMinDistance, sound.RollOffMaxDistance, initOcc, false)
			eq.LowGain = lowG
			eq.MidGain = midG
			eq.HighGain = highG
			if entry.baseVol ~= nil then
				safeSet(sound, "Volume", math.clamp(entry.baseVol * getCategoryGain(cat, entry.isTeammate) * occVol, 0, 6))
			end
		end
	end

	local function onTrackedSoundPlayed(sound, cat, charModel)
		if not (cfg.enabled and isCategoryEnabled(cat) and sound and sound.Parent) then
			return
		end
		if cfg.engine == "HRTF 360 (Audio API)" and not sound.Looped and ensureAudioApiRig() then
			if mirrorSoundToHrtf(sound, cat, charModel) then
				return
			end
		end
		attachLegacyTracking(sound, cat, charModel)
	end

	local function hookSoundInstance(sound, cat, charModel)
		if not (sound and sound:IsA("Sound")) or st.hookedSounds[sound] then
			return
		end

		local rec = { cat = cat, charModel = charModel }
		st.hookedSounds[sound] = rec

		rec.connPlayed = sound.Played:Connect(function()
			onTrackedSoundPlayed(sound, cat, charModel)
		end)
		rec.connAncestry = sound.AncestryChanged:Connect(function(_, newParent)
			if newParent == nil then
				safeDisconnect(rec.connPlayed)
				safeDisconnect(rec.connAncestry)
				st.hookedSounds[sound] = nil
				st.legacyTracked[sound] = nil
			end
		end)

		if cat == "footstep" and cfg.enabled and cfg.footsteps then
			safeSet(sound, "RollOffMode", Enum.RollOffMode.InverseTapered)
			safeSet(sound, "RollOffMinDistance", cfg.footstepMinDist)
		end

		if sound.IsPlaying then
			onTrackedSoundPlayed(sound, cat, charModel)
		end
	end

	local function addWatcherConn(conn)
		if conn then
			table.insert(st.watcherConns, conn)
		end
	end

	local function watchCharacterFootsteps(charModel)
		if not (charModel and charModel:IsA("Model")) then
			return
		end
		local localChar = resolveLocalCharacter()
		if charModel == localChar or charModel:GetAttribute("UserId") == LocalPlayer.UserId then
			return
		end

		local function bindRoot(root)
			if not (root and root:IsA("BasePart")) then
				return
			end
			for _, child in ipairs(root:GetChildren()) do
				if child:IsA("Sound") then
					hookSoundInstance(child, "footstep", charModel)
				end
			end
			addWatcherConn(root.ChildAdded:Connect(function(child)
				if child:IsA("Sound") then
					hookSoundInstance(child, "footstep", charModel)
				end
			end))
		end

		local root = charModel:FindFirstChild("HumanoidRootPart")
		if root then
			bindRoot(root)
		else
			addWatcherConn(charModel.ChildAdded:Connect(function(child)
				if child.Name == "HumanoidRootPart" and child:IsA("BasePart") then
					bindRoot(child)
				end
			end))
		end
	end

	local function watchAttachmentFolder(host, filterFn)
		if not host then
			return
		end
		local function bindAtt(att)
			if not (att and att:IsA("Attachment")) then
				return
			end
			local cat = filterFn(att)
			if not cat then
				return
			end
			for _, child in ipairs(att:GetChildren()) do
				if child:IsA("Sound") then
					hookSoundInstance(child, cat, nil)
				end
			end
			addWatcherConn(att.ChildAdded:Connect(function(child)
				if child:IsA("Sound") then
					hookSoundInstance(child, cat, nil)
				end
			end))
		end
		for _, child in ipairs(host:GetChildren()) do
			bindAtt(child)
		end
		addWatcherConn(host.ChildAdded:Connect(bindAtt))
	end

	local function combatHostFilter(att)
		if att.Name:match("^Gun%d+$") then
			return "gunshot"
		elseif att.Name:match("^Snd%d+$") then
			return "world"
		end
		return nil
	end

	local function anchorFilter()
		return "world"
	end

	local function watchVehiclesFolder(vehicles, gen)
		if not vehicles then
			return
		end
		addWatcherConn(vehicles.DescendantAdded:Connect(function(desc)
			if desc:IsA("Sound") then
				hookSoundInstance(desc, "world", nil)
			end
		end))
		-- Scan existing vehicles incrementally in the background so 6k+ vehicle parts never hitch
		task.spawn(function()
			local children = vehicles:GetChildren()
			for i = 1, #children do
				if gen ~= st.watcherGen or not cfg.enabled then
					return
				end
				local veh = children[i]
				if veh and veh.Parent then
					for _, desc in ipairs(veh:GetDescendants()) do
						if desc:IsA("Sound") then
							hookSoundInstance(desc, "world", nil)
						end
					end
				end
				if i % 6 == 0 then
					task.wait()
				end
			end
		end)
	end

	local function installWorldWatchers()
		st.watcherGen = st.watcherGen + 1
		local gen = st.watcherGen

		local live = Workspace:FindFirstChild("Live")
		if live then
			for _, child in ipairs(live:GetChildren()) do
				watchCharacterFootsteps(child)
			end
			addWatcherConn(live.ChildAdded:Connect(watchCharacterFootsteps))
		end

		local fx = Workspace:FindFirstChild("FX")
		if fx then
			watchAttachmentFolder(fx:FindFirstChild("CombatFxHost"), combatHostFilter)
			addWatcherConn(fx.ChildAdded:Connect(function(child)
				if child.Name == "CombatFxHost" then
					watchAttachmentFolder(child, combatHostFilter)
				end
			end))
		end

		local audioEmitters = Workspace:FindFirstChild("AudioEmitters")
		if audioEmitters then
			watchAttachmentFolder(audioEmitters:FindFirstChild("AudioAnchor"), anchorFilter)
			addWatcherConn(audioEmitters.ChildAdded:Connect(function(child)
				if child.Name == "AudioAnchor" then
					watchAttachmentFolder(child, anchorFilter)
				end
			end))
		end

		watchVehiclesFolder(Workspace:FindFirstChild("Vehicles"), gen)

		addWatcherConn(Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Live" then
				for _, c in ipairs(child:GetChildren()) do
					watchCharacterFootsteps(c)
				end
				addWatcherConn(child.ChildAdded:Connect(watchCharacterFootsteps))
			elseif child.Name == "FX" then
				watchAttachmentFolder(child:FindFirstChild("CombatFxHost"), combatHostFilter)
				addWatcherConn(child.ChildAdded:Connect(function(sub)
					if sub.Name == "CombatFxHost" then
						watchAttachmentFolder(sub, combatHostFilter)
					end
				end))
			elseif child.Name == "AudioEmitters" then
				watchAttachmentFolder(child:FindFirstChild("AudioAnchor"), anchorFilter)
				addWatcherConn(child.ChildAdded:Connect(function(sub)
					if sub.Name == "AudioAnchor" then
						watchAttachmentFolder(sub, anchorFilter)
					end
				end))
			elseif child.Name == "Vehicles" then
				watchVehiclesFolder(child, gen)
			end
		end))

		addWatcherConn(LocalPlayer.CharacterAdded:Connect(function()
			task.defer(function()
				if cfg.enabled then
					syncLegacyListener(true)
				end
			end)
		end))
	end

	local function stepSpatialAudio(dt)
		if not cfg.enabled then
			return
		end

		local now = os.clock()
		local listenerCF = getListenerCFrame()
		local listenerPos = listenerCF.Position

		if st.audioApiReady and st.listenerAtt and st.listenerAtt.Parent then
			st.listenerAtt.WorldCFrame = listenerCF
		end
		syncLegacyListener(false)

		local smoothAlpha = 1 - math.exp(-math.min(dt, 0.1) * 14)

		if st.audioApiReady then
			for i = 1, #st.voices do
				local v = st.voices[i]
				if v.active then
					local ap = v.player
					local finished = now >= v.hardEndClock

					if not finished and v.stopAtTimePos ~= nil then
						local okTp, tp = pcall(function()
							return ap.TimePosition
						end)
						if okTp and type(tp) == "number" then
							if not v.seekApplied and v.startPos > 0.005 then
								if isAudioPlayerReady(ap) then
									if tp < v.startPos - 0.05 then
										safeSet(ap, "TimePosition", v.startPos)
									end
									v.seekApplied = true
								end
							elseif tp >= v.stopAtTimePos then
								finished = true
							end
						end
					elseif not finished and not v.isTest then
						local okPl, isPl = pcall(function()
							return ap.IsPlaying
						end)
						if okPl and not isPl and (now - v.startedAt) > 0.08 then
							finished = true
						end
					end

					if finished then
						releaseVoice(v)
					else
						if v.followPart and v.followPart.Parent then
							v.worldPos = v.followPart.Position
							v.att.WorldPosition = v.worldPos
						elseif v.isTest then
							v.att.WorldPosition = v.worldPos
						end

						if cfg.liveOcclusion and not v.isTest and now >= v.nextOccAt then
							v.nextOccAt = now + CONST.OCC_INTERVAL
							v.occTarget = computeOcclusion(listenerPos, v.worldPos)
						elseif not cfg.liveOcclusion or v.isTest then
							v.occTarget = 0
						end
						v.occSmooth = v.occSmooth + (v.occTarget - v.occSmooth) * smoothAlpha

						local lowG, midG, highG, occVol = computeSpatialEQ(listenerCF, v.worldPos, v.rollOffMin, v.rollOffMax, v.occSmooth, true)
						v.eq.LowGain = lowG
						v.eq.MidGain = midG
						v.eq.HighGain = highG

						if not v.isTest then
							local grpGain = getSoundGroupChainGain(v.groupRef)
							ap.Volume = math.clamp(v.baseVol * grpGain * getCategoryGain(v.cat, v.isTeammate) * occVol, 0, 6)
						end
					end
				end
			end
		end

		for sound, entry in pairs(st.legacyTracked) do
			if not (sound and sound.Parent) then
				st.legacyTracked[sound] = nil
			elseif not sound.IsPlaying then
				local eq = sound:FindFirstChild(CONST.EQ_NAME)
				if eq and eq:IsA("EqualizerSoundEffect") then
					eq.LowGain = 0
					eq.MidGain = 0
					eq.HighGain = 0
				end
				if not sound.Looped then
					st.legacyTracked[sound] = nil
				end
			else
				local srcPos = resolveSoundWorldPos(sound, entry.charModel, entry.footSide)
				if srcPos then
					if cfg.liveOcclusion and now >= entry.nextOccAt then
						entry.nextOccAt = now + CONST.OCC_INTERVAL
						entry.occTarget = computeOcclusion(listenerPos, srcPos)
					elseif not cfg.liveOcclusion then
						entry.occTarget = 0
					end
					entry.occSmooth = entry.occSmooth + (entry.occTarget - entry.occSmooth) * smoothAlpha

					local lowG, midG, highG, occVol = computeSpatialEQ(listenerCF, srcPos, sound.RollOffMinDistance, sound.RollOffMaxDistance, entry.occSmooth, false)
					local eq = ensureLegacySpatialEQ(sound)
					eq.LowGain = lowG
					eq.MidGain = midG
					eq.HighGain = highG
					if entry.baseVol ~= nil and not sound.Looped then
						safeSet(sound, "Volume", math.clamp(entry.baseVol * getCategoryGain(entry.cat, entry.isTeammate) * occVol, 0, 6))
					end
				end
			end
		end
	end

	local controller = {}

	function controller.stop()
		st.testToken = st.testToken + 1
		st.watcherGen = st.watcherGen + 1
		pcall(RunService.UnbindFromRenderStep, RunService, CONST.RENDER_STEP_NAME)

		for i = 1, #st.watcherConns do
			safeDisconnect(st.watcherConns[i])
		end
		table.clear(st.watcherConns)

		for sound, rec in pairs(st.hookedSounds) do
			safeDisconnect(rec.connPlayed)
			safeDisconnect(rec.connAncestry)
			if sound and sound.Parent then
				safeDestroy(sound:FindFirstChild(CONST.EQ_NAME))
			end
		end
		table.clear(st.hookedSounds)

		for sound, entry in pairs(st.legacyTracked) do
			if sound and sound.Parent then
				safeDestroy(sound:FindFirstChild(CONST.EQ_NAME))
				if entry.savedRollOffMode ~= nil then
					safeSet(sound, "RollOffMode", entry.savedRollOffMode)
				end
				if entry.savedRollOffMin ~= nil then
					safeSet(sound, "RollOffMinDistance", entry.savedRollOffMin)
				end
				if entry.savedRollOffMax ~= nil then
					safeSet(sound, "RollOffMaxDistance", entry.savedRollOffMax)
				end
			end
		end
		table.clear(st.legacyTracked)

		for i = 1, #st.voices do
			local v = st.voices[i]
			if v and v.active and v.srcSound and v.srcSound.Parent and v.baseVol and v.baseVol > 0 then
				safeSet(v.srcSound, "Volume", v.baseVol)
			end
		end

		destroyAudioApiRig()
		applyFootstepConfigPatch()
		applySoundServiceSettings()

		if orig.saved then
			local grpMine = getSoundGroupByPath("Master", "Effects", "Footsteps", "FootstepsMine")
			local grpTeam = getSoundGroupByPath("Master", "Effects", "Footsteps", "FootstepsTeam")
			if grpMine and orig.groupVolumes.Mine ~= nil then
				grpMine.Volume = orig.groupVolumes.Mine
			end
			if grpTeam and orig.groupVolumes.Team ~= nil then
				grpTeam.Volume = orig.groupVolumes.Team
			end
		end

		local localChar = resolveLocalCharacter()
		local head = localChar and localChar:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			pcall(SoundService.SetListener, SoundService, Enum.ListenerType.ObjectPosition, head)
		else
			pcall(SoundService.SetListener, SoundService, Enum.ListenerType.Camera)
		end
	end

	function controller.start()
		controller.stop()
		saveOriginals()
		applySoundServiceSettings()
		applyFootstepConfigPatch()
		applySoundGroupMix()
		syncLegacyListener(true)

		local usingHrtf = false
		if cfg.engine == "HRTF 360 (Audio API)" then
			usingHrtf = ensureAudioApiRig()
			if not usingHrtf then
				cfg.engine = "Enhanced Legacy (3D EQ)"
				applyFootstepConfigPatch()
			end
		end

		installWorldWatchers()

		pcall(RunService.BindToRenderStep, RunService, CONST.RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 5, function(dt)
			pcall(stepSpatialAudio, dt)
		end)

		return usingHrtf
	end

	controller.applySoundGroupMix = applySoundGroupMix
	controller.applyFootstepConfigPatch = applyFootstepConfigPatch
	controller.applySoundServiceSettings = applySoundServiceSettings
	controller.syncLegacyListener = syncLegacyListener
	controller.updateListenerAngleCurve = updateListenerAngleCurve

	function controller.runOrbitTest()
		st.testToken = st.testToken + 1
		local token = st.testToken
		local engineWasOff = not cfg.enabled

		local testSoundId = CONST.DEFAULT_TEST_SOUND_ID
		local fsCfg = resolveFootstepConfig()
		if fsCfg and type(fsCfg.Sounds) == "table" and fsCfg.Sounds.Concrete and fsCfg.Sounds.Concrete.id then
			testSoundId = "rbxassetid://" .. tostring(fsCfg.Sounds.Concrete.id)
		end

		local useHrtf = (cfg.engine == "HRTF 360 (Audio API)") and ensureAudioApiRig()

		notifyFn({
			Title = "360° Audio Test",
			Content = "Preparing orbit test (" .. (useHrtf and "HRTF 360" or "Enhanced Legacy") .. ")...",
			Duration = 3,
		})

		task.spawn(function()
			local preloadProbe = Instance.new("Sound")
			preloadProbe.SoundId = testSoundId
			pcall(ContentProvider.PreloadAsync, ContentProvider, { preloadProbe })
			safeDestroy(preloadProbe)

			if token ~= st.testToken then
				return
			end

			local testVoice = nil
			if useHrtf then
				testVoice = allocateVoice(testSoundId)
				if testVoice then
					st.testVoice = testVoice
					testVoice.isTest = true
					testVoice.active = true
					testVoice.startedAt = os.clock()
					testVoice.hardEndClock = os.clock() + 12
					local ap = testVoice.player
					if testVoice.lastAsset ~= testSoundId and setAudioPlayerAsset(ap, testSoundId) then
						testVoice.lastAsset = testSoundId
					end

					local waitStart = os.clock()
					while not isAudioPlayerReady(ap) and (os.clock() - waitStart) < 2.0 do
						if token ~= st.testToken then
							if st.testVoice == testVoice then
								st.testVoice = nil
							end
							releaseVoice(testVoice)
							return
						end
						task.wait(0.05)
					end

					if not isAudioPlayerReady(ap) then
						if st.testVoice == testVoice then
							st.testVoice = nil
						end
						releaseVoice(testVoice)
						testVoice = nil
						useHrtf = false
						warn("[Dropzone Audio] AudioPlayer.IsReady timed out for test asset; falling back to Enhanced Legacy.")
					end
				else
					useHrtf = false
				end
			end

			if token ~= st.testToken then
				if testVoice then
					if st.testVoice == testVoice then
						st.testVoice = nil
					end
					releaseVoice(testVoice)
				end
				return
			end

			notifyFn({
				Title = "360° Audio Test",
				Content = "Orbiting: Front → Right → Behind → Left → Above → Below ("
					.. (useHrtf and "HRTF 360" or "Enhanced Legacy") .. ")",
				Duration = 5,
			})

			local waypoints = {
				{ angle = 0, elev = 0 },
				{ angle = 45, elev = 0 },
				{ angle = 90, elev = 0 },
				{ angle = 135, elev = 0 },
				{ angle = 180, elev = 0 },
				{ angle = 225, elev = 0 },
				{ angle = 270, elev = 0 },
				{ angle = 315, elev = 0 },
				{ angle = 0, elev = 12 },
				{ angle = 90, elev = 12 },
				{ angle = 0, elev = -12 },
				{ angle = 270, elev = -12 },
			}

			local testHost, testAtt, testSound
			if not useHrtf then
				testHost = Instance.new("Part")
				testHost.Name = "SempatAudioTestHost"
				testHost.Anchored = true
				testHost.CanCollide = false
				testHost.CanQuery = false
				testHost.CanTouch = false
				testHost.Transparency = 1
				testHost.Size = Vector3.new(0.2, 0.2, 0.2)
				testHost.Parent = Workspace:FindFirstChild("AudioEmitters") or Workspace
				testAtt = Instance.new("Attachment")
				testAtt.Parent = testHost
				testSound = Instance.new("Sound")
				testSound.SoundId = testSoundId
				testSound.PlaybackRegionsEnabled = true
				testSound.PlaybackRegion = NumberRange.new(0, 0.375)
				testSound.RollOffMode = Enum.RollOffMode.InverseTapered
				testSound.RollOffMinDistance = cfg.footstepMinDist
				testSound.RollOffMaxDistance = 80
				testSound.Volume = math.clamp(1.6 * cfg.masterGain, 0, 5)
				testSound.Parent = testAtt
			end

			local radius = 10
			for idx = 1, #waypoints do
				if token ~= st.testToken then
					break
				end
				local wp = waypoints[idx]
				local lcf = getListenerCFrame()
				if useHrtf and st.listenerAtt and st.listenerAtt.Parent then
					st.listenerAtt.WorldCFrame = lcf
				end
				local rad = math.rad(wp.angle)
				local pos = lcf.Position
					+ (lcf.LookVector * math.cos(rad) + lcf.RightVector * math.sin(rad)) * radius
					+ Vector3.new(0, wp.elev, 0)

				if useHrtf and testVoice then
					local lowG, midG, highG = computeSpatialEQ(lcf, pos, cfg.footstepMinDist, 80, 0, true)
					local okStep, stepErr = pcall(function()
						testVoice.att.WorldPosition = pos
						local ap = testVoice.player
						ap:Stop()
						ap.Looping = false
						ap.PlaybackSpeed = 1
						ap.TimePosition = 0
						ap.Volume = math.clamp(1.8 * cfg.masterGain, 0, 5)
						testVoice.eq.LowGain = lowG
						testVoice.eq.MidGain = midG
						testVoice.eq.HighGain = highG
						applyEmitterDistanceCurve(testVoice.emitter, cfg.footstepMinDist, 80)
						testVoice.lastMinDist = cfg.footstepMinDist
						testVoice.lastMaxDist = 80
						ap:Play()
					end)
					if not okStep then
						warn("[Dropzone Audio] HRTF orbit test step failed:", tostring(stepErr))
					end
					local now = os.clock()
					testVoice.active = true
					testVoice.isTest = true
					testVoice.worldPos = pos
					testVoice.startPos = 0
					testVoice.seekApplied = true
					testVoice.stopAtTimePos = 0.375
					testVoice.startedAt = now
					testVoice.hardEndClock = now + 0.34
					testVoice.rollOffMin = cfg.footstepMinDist
					testVoice.rollOffMax = 80
					testVoice.occSmooth = 0
					testVoice.occTarget = 0
				elseif testAtt and testSound then
					testAtt.WorldPosition = pos
					local lowG, midG, highG = computeSpatialEQ(lcf, pos, cfg.footstepMinDist, 80, 0, false)
					local eq = ensureLegacySpatialEQ(testSound)
					eq.LowGain = lowG
					eq.MidGain = midG
					eq.HighGain = highG
					testSound:Stop()
					testSound.TimePosition = 0
					testSound.Volume = math.clamp(1.6 * cfg.masterGain, 0, 5)
					testSound:Play()
				end

				task.wait(0.38)
			end

			if testVoice then
				if st.testVoice == testVoice then
					st.testVoice = nil
				end
				releaseVoice(testVoice)
			end
			if token == st.testToken and engineWasOff and not cfg.enabled and st.audioApiReady then
				destroyAudioApiRig()
			end
			if testHost then
				task.delay(0.5, function()
					safeDestroy(testHost)
				end)
			end
		end)
	end

	return controller
end

return {
	new = createController,
}
