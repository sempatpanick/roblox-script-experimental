--[[
  Visuals, Visibility Enhancers, Combat Screen Clarity, StreamSight & Camera FOV/Zoom Booster for Dropzone.
  Loaded via functions/load_module.lua ("games/dropzone_visuals").

  Hooks Dropzone's actual presentation systems:
    - Lighting / Atmosphere / PostFX / Terrain (LightingConfig / GraphicsClientService)
    - Foliage clutter (Workspace.Map.Nature / Vegetation + Terrain.GrassLength)
    - Combat Screen Clarity:
        * Anti-Flashbang (BallisticsFx.blind hook + PlayerGui.CombatFlash)
        * Zone & Damage Screen FX (ZoneTint, ZoneBlur, UI_ZoneShock, CombatLowHP, CombatDamageFx, CombatDownedVignette, CombatShotEdges)
        * Smoke Grenade Clouds (Workspace.FX.SmokeCloud particle emitters)
        * Scope Peripheral Frost (PlayerGui.CombatScope.Frost, preserving Lens reticle)
    - StreamSight enemy occlusion (Workspace.Live Occluded attribute + ViewDistance)
    - LowTextures & FarViewFX (GraphicsClientService / LowTextures)
    - Camera FOV & Scope / Spotting Zoom Booster (CameraClientService)
]]

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local CollectionService = game:GetService("CollectionService")
local Lighting = cloneref(game:GetService("Lighting"))
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

local LocalPlayer = Players.LocalPlayer

local FOV_STEP_NAME = "SempatDropzoneVisualsFov"
local CLARITY_STEP_NAME = "SempatDropzoneVisualsClarity"
local NATURE_FOLDERS = { "Nature", "Vegetation" }
local SUPPRESSED_LIGHTING_FX = { "ZoneTint", "ZoneBlur", "CombatLowHP", "CombatDowned" }
local SUPPRESSED_SCREEN_GUIS = { "UI_ZoneShock", "CombatDamageFx", "CombatDownedVignette", "CombatShotEdges" }

local function safeSet(inst, prop, val)
	return pcall(function()
		inst[prop] = val
	end)
end

local function resolveRelocatedPath(segments)
	local cur = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
	for _, seg in ipairs(segments) do
		if not cur then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function createController(config)
	config = config or {}

	local ctrl = {
		config = config,
	}

	local originals = {}
	local foliageOriginals = setmetatable({}, { __mode = "k" })
	local foliageParts = {}
	local foliageConns = {}
	local treeShadowOriginals = setmetatable({}, { __mode = "k" })
	local smokeOriginals = setmetatable({}, { __mode = "k" })
	local smokeEmitters = {}
	local smokeConns = {}

	local liveOcclConns = {}
	local liveFolderAddConn = nil
	local liveFolderRemConn = nil
	local wsChildConn = nil
	local lightingMaintConn = nil
	local fovBound = false
	local clarityBound = false
	local spotZoomActive = false

	local ballisticsFxMod = nil
	local ballisticsFxHooked = false
	local ballisticsFxTriedAt = 0
	local cameraService = nil
	local lastCamTry = 0
	local lowTexturesMod = nil
	local lowTexturesProbed = false
	local settingsService = nil
	local settingsProbed = false
	local lastMaintAt = 0

	local function saveOrig(inst, prop)
		if not inst then
			return
		end
		local map = originals[inst]
		if not map then
			map = {}
			originals[inst] = map
		end
		if map[prop] == nil then
			local ok, val = pcall(function()
				return inst[prop]
			end)
			if ok then
				map[prop] = (val == nil) and "__NIL__" or val
			end
		end
	end

	local function restoreOrig(inst, prop)
		local map = originals[inst]
		if not map or map[prop] == nil then
			return
		end
		local origVal = map[prop]
		if origVal == "__NIL__" then
			origVal = nil
		end
		safeSet(inst, prop, origVal)
	end

	local function setWithBackup(inst, prop, val)
		if not inst then
			return
		end
		saveOrig(inst, prop)
		safeSet(inst, prop, val)
	end

	local function resolveBallisticsFx()
		if ballisticsFxMod then
			return ballisticsFxMod
		end
		local now = os.clock()
		if (now - ballisticsFxTriedAt) < 1.5 then
			return nil
		end
		ballisticsFxTriedAt = now
		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "WeaponSystem", "SystemPackage", "BallisticsFx",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				ballisticsFxMod = mod
			end
		end
		return ballisticsFxMod
	end

	local function ensureNoFlashHook()
		if ballisticsFxHooked then
			return
		end
		local mod = resolveBallisticsFx()
		if mod and type(mod.blind) == "function" then
			ballisticsFxHooked = true
			local origBlind = mod.blind
			mod.blind = function(...)
				if config.noFlash == true then
					return
				end
				return origBlind(...)
			end
		end
	end

	local function resolveCameraService()
		if cameraService then
			return cameraService
		end
		local now = os.clock()
		if (now - lastCamTry) < 1 then
			return nil
		end
		lastCamTry = now
		local modScript = resolveRelocatedPath({
			"Systems", "Presentation", "CameraSystem", "SystemPackage", "CameraClientService",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				cameraService = mod
			end
		end
		return cameraService
	end

	local function resolveLowTextures()
		if lowTexturesProbed then
			return lowTexturesMod
		end
		lowTexturesProbed = true
		local modScript = resolveRelocatedPath({
			"Systems", "Presentation", "GraphicsSystem", "SystemPackage", "LowTextures",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				lowTexturesMod = mod
			end
		end
		return lowTexturesMod
	end

	local function resolveSettingsService()
		if settingsProbed then
			return settingsService
		end
		settingsProbed = true
		local modScript = resolveRelocatedPath({
			"Systems", "Core", "SettingsSystem", "SystemPackage", "SettingsClientService",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				settingsService = mod
			end
		end
		return settingsService
	end

	-- ====================================================================
	--                      FOG, LIGHTING & POSTFX
	-- ====================================================================
	local function applyFogSetting()
		local atm = Lighting:FindFirstChildOfClass("Atmosphere")
		if config.noFog == true then
			setWithBackup(Lighting, "FogStart", 1000000)
			setWithBackup(Lighting, "FogEnd", 1000000)
			if atm then
				setWithBackup(atm, "Density", 0)
				setWithBackup(atm, "Haze", 0)
				setWithBackup(atm, "Glare", 0)
			end
		else
			restoreOrig(Lighting, "FogStart")
			restoreOrig(Lighting, "FogEnd")
			if atm then
				restoreOrig(atm, "Density")
				restoreOrig(atm, "Haze")
				restoreOrig(atm, "Glare")
			end
		end
	end

	local function applyLightingSetting()
		local cc = Lighting:FindFirstChild("ColorCorrection")
		if not (cc and cc:IsA("ColorCorrectionEffect")) then
			cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		end
		local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
		local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
		local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")

		if config.brightDaylight == true then
			local clock = math.clamp(tonumber(config.clockTime) or 14, 0, 24)
			setWithBackup(Lighting, "ClockTime", clock)
			setWithBackup(Lighting, "GlobalShadows", false)
			setWithBackup(Lighting, "Brightness", 2.8)
			setWithBackup(Lighting, "Ambient", Color3.fromRGB(165, 170, 180))
			setWithBackup(Lighting, "OutdoorAmbient", Color3.fromRGB(185, 192, 205))
			setWithBackup(Lighting, "ShadowSoftness", 0)
			if cc then
				setWithBackup(cc, "Enabled", true)
				setWithBackup(cc, "Brightness", 0.04)
				setWithBackup(cc, "Contrast", 0.06)
				setWithBackup(cc, "Saturation", 0.05)
				setWithBackup(cc, "TintColor", Color3.fromRGB(255, 255, 255))
			end
			if bloom then
				setWithBackup(bloom, "Enabled", false)
			end
			if sunRays then
				setWithBackup(sunRays, "Enabled", false)
			end
			if dof then
				setWithBackup(dof, "Enabled", false)
			end
			for _, inst in ipairs(CollectionService:GetTagged("TreeCrownShadow")) do
				if inst:IsA("BasePart") then
					if treeShadowOriginals[inst] == nil then
						treeShadowOriginals[inst] = inst.CastShadow
					end
					inst.CastShadow = false
				end
			end
		else
			restoreOrig(Lighting, "ClockTime")
			restoreOrig(Lighting, "GlobalShadows")
			restoreOrig(Lighting, "Brightness")
			restoreOrig(Lighting, "Ambient")
			restoreOrig(Lighting, "OutdoorAmbient")
			restoreOrig(Lighting, "ShadowSoftness")
			if cc then
				restoreOrig(cc, "Enabled")
				restoreOrig(cc, "Brightness")
				restoreOrig(cc, "Contrast")
				restoreOrig(cc, "Saturation")
				restoreOrig(cc, "TintColor")
			end
			if bloom then
				restoreOrig(bloom, "Enabled")
			end
			if sunRays then
				restoreOrig(sunRays, "Enabled")
			end
			if dof then
				restoreOrig(dof, "Enabled")
			end
			for inst, origCast in pairs(treeShadowOriginals) do
				if inst and inst.Parent then
					safeSet(inst, "CastShadow", origCast)
				end
				treeShadowOriginals[inst] = nil
			end
		end
	end

	local function applyCloudsSetting()
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		local clouds = terrain and terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			if config.disableClouds == true then
				setWithBackup(clouds, "Enabled", false)
			else
				restoreOrig(clouds, "Enabled")
			end
		end
	end

	-- ====================================================================
	--                     COMBAT SCREEN CLARITY & SMOKE
	-- ====================================================================
	local function suppressSmokeEmitter(emitter)
		if not (emitter and emitter:IsA("ParticleEmitter")) then
			return
		end
		if smokeOriginals[emitter] == nil then
			smokeOriginals[emitter] = emitter.Enabled
			table.insert(smokeEmitters, emitter)
		end
		emitter.Enabled = false
		pcall(emitter.Clear, emitter)
	end

	local function suppressSmokeCloud(cloudInst)
		if not (cloudInst and cloudInst.Name == "SmokeCloud") then
			return
		end
		for _, desc in ipairs(cloudInst:GetDescendants()) do
			if desc:IsA("ParticleEmitter") then
				suppressSmokeEmitter(desc)
			end
		end
	end

	local function clearSmokeConnections()
		for i = 1, #smokeConns do
			pcall(smokeConns[i].Disconnect, smokeConns[i])
		end
		table.clear(smokeConns)
	end

	local function bindFxFolderForSmoke(fxFolder)
		clearSmokeConnections()
		if not fxFolder then
			return
		end
		for _, child in ipairs(fxFolder:GetChildren()) do
			if child.Name == "SmokeCloud" then
				suppressSmokeCloud(child)
			end
		end
		table.insert(smokeConns, fxFolder.ChildAdded:Connect(function(child)
			if config.noSmoke == true and child.Name == "SmokeCloud" then
				suppressSmokeCloud(child)
				table.insert(smokeConns, child.DescendantAdded:Connect(function(desc)
					if config.noSmoke == true and desc:IsA("ParticleEmitter") then
						suppressSmokeEmitter(desc)
					end
				end))
			end
		end))
	end

	local function applySmokeSetting()
		if config.noSmoke == true then
			local fxFolder = Workspace:FindFirstChild("FX")
			if fxFolder then
				bindFxFolderForSmoke(fxFolder)
			end
		else
			clearSmokeConnections()
			for i = #smokeEmitters, 1, -1 do
				local em = smokeEmitters[i]
				local origEnabled = em and smokeOriginals[em]
				if em and em.Parent and origEnabled ~= nil then
					safeSet(em, "Enabled", origEnabled)
				end
				if em then
					smokeOriginals[em] = nil
				end
				smokeEmitters[i] = nil
			end
		end
	end

	local function stepCombatClarity()
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")

		if config.noFlash == true then
			ensureNoFlashHook()
			if pg then
				local flashGui = pg:FindFirstChild("CombatFlash")
				if flashGui and flashGui:IsA("ScreenGui") then
					if flashGui.Enabled then
						flashGui.Enabled = false
					end
					local flashFrame = flashGui:FindFirstChild("Flash")
					if flashFrame and flashFrame:IsA("Frame") and flashFrame.BackgroundTransparency < 1 then
						flashFrame.BackgroundTransparency = 1
					end
				end
			end
		end

		if config.clearScreenFx == true then
			for i = 1, #SUPPRESSED_LIGHTING_FX do
				local fx = Lighting:FindFirstChild(SUPPRESSED_LIGHTING_FX[i])
				if fx then
					if fx:IsA("PostEffect") and fx.Enabled then
						fx.Enabled = false
					end
					if fx:IsA("BlurEffect") and fx.Size > 0 then
						fx.Size = 0
					end
				end
			end
			if pg then
				for i = 1, #SUPPRESSED_SCREEN_GUIS do
					local gui = pg:FindFirstChild(SUPPRESSED_SCREEN_GUIS[i])
					if gui and gui:IsA("ScreenGui") and gui.Enabled then
						gui.Enabled = false
					end
				end
			end
		end

		if config.clearScope == true and pg then
			local scopeGui = pg:FindFirstChild("CombatScope")
			local frost = scopeGui and scopeGui:FindFirstChild("Frost")
			if frost and frost:IsA("GuiObject") and frost.Visible then
				frost.Visible = false
			end
		end
	end

	local function restoreCombatClarityVisuals()
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			if config.clearScope ~= true then
				local scopeGui = pg:FindFirstChild("CombatScope")
				local frost = scopeGui and scopeGui:FindFirstChild("Frost")
				if frost and frost:IsA("GuiObject") then
					frost.Visible = true
				end
			end
			if config.noFlash ~= true then
				local flashGui = pg:FindFirstChild("CombatFlash")
				if flashGui and flashGui:IsA("ScreenGui") then
					flashGui.Enabled = true
				end
			end
		end
	end

	local function needsClarityStep()
		return config.noFlash == true
			or config.clearScreenFx == true
			or config.clearScope == true
	end

	local function syncClarityBinding()
		if config.noFlash == true then
			ensureNoFlashHook()
		end
		if needsClarityStep() then
			if not clarityBound then
				clarityBound = true
				pcall(function()
					RunService:UnbindFromRenderStep(CLARITY_STEP_NAME)
				end)
				RunService:BindToRenderStep(CLARITY_STEP_NAME, Enum.RenderPriority.Camera.Value + 8, function()
					pcall(stepCombatClarity)
				end)
			end
			pcall(stepCombatClarity)
		else
			if clarityBound then
				clarityBound = false
				pcall(function()
					RunService:UnbindFromRenderStep(CLARITY_STEP_NAME)
				end)
			end
			pcall(restoreCombatClarityVisuals)
		end
	end

	-- ====================================================================
	--                       FOLIAGE CLUTTER
	-- ====================================================================
	local function isClutterFoliagePart(part)
		if not (part and part:IsA("BasePart")) then
			return false
		end
		-- Keep solid collidable tree trunks intact so real cover remains visible.
		if part.CanCollide == true then
			local lname = string.lower(part.Name)
			if string.find(lname, "leaf", 1, true)
				or string.find(lname, "leaves", 1, true)
				or string.find(lname, "bush", 1, true)
				or string.find(lname, "grass", 1, true)
				or string.find(lname, "foliage", 1, true)
				or string.find(lname, "crown", 1, true)
				or string.find(lname, "hedge", 1, true)
				or string.find(lname, "fern", 1, true)
				or string.find(lname, "shrub", 1, true)
			then
				return true
			end
			return false
		end
		return true
	end

	local function applyToFoliagePart(part)
		if not isClutterFoliagePart(part) then
			return
		end
		if not foliageOriginals[part] then
			foliageOriginals[part] = {
				ltm = part.LocalTransparencyModifier,
				shadow = part.CastShadow,
			}
			table.insert(foliageParts, part)
		end
		local targetAlpha = math.clamp(tonumber(config.foliageTransparency) or 0.85, 0.2, 1)
		safeSet(part, "LocalTransparencyModifier", targetAlpha)
		safeSet(part, "CastShadow", false)
	end

	local function clearFoliageConnections()
		for i = 1, #foliageConns do
			pcall(foliageConns[i].Disconnect, foliageConns[i])
		end
		table.clear(foliageConns)
	end

	local function applyFoliageSetting()
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if config.reduceFoliage == true then
			if terrain then
				setWithBackup(terrain, "GrassLength", 0.1)
			end
			clearFoliageConnections()
			local mapFolder = Workspace:FindFirstChild("Map")
			if mapFolder then
				for _, folderName in ipairs(NATURE_FOLDERS) do
					local nf = mapFolder:FindFirstChild(folderName)
					if nf then
						for _, desc in ipairs(nf:GetDescendants()) do
							if desc:IsA("BasePart") then
								applyToFoliagePart(desc)
							end
						end
						table.insert(foliageConns, nf.DescendantAdded:Connect(function(desc)
							if config.reduceFoliage == true and desc:IsA("BasePart") then
								applyToFoliagePart(desc)
							end
						end))
					end
				end
			end
		else
			clearFoliageConnections()
			if terrain then
				restoreOrig(terrain, "GrassLength")
			end
			for i = #foliageParts, 1, -1 do
				local part = foliageParts[i]
				local orig = foliageOriginals[part]
				if part and part.Parent and orig then
					safeSet(part, "LocalTransparencyModifier", orig.ltm)
					safeSet(part, "CastShadow", orig.shadow)
				end
				if part then
					foliageOriginals[part] = nil
				end
				foliageParts[i] = nil
			end
		end
	end

	-- ====================================================================
	--               STREAMSIGHT & FAR RENDER TUNING
	-- ====================================================================
	local function clearOcclusionOnModel(model)
		if not (model and model:IsA("Model")) then
			return
		end
		if model:GetAttribute("Occluded") == true then
			pcall(model.SetAttribute, model, "Occluded", nil)
		end
	end

	local function watchLiveModelOcclusion(model)
		if not (model and model:IsA("Model")) or liveOcclConns[model] then
			return
		end
		clearOcclusionOnModel(model)
		liveOcclConns[model] = model:GetAttributeChangedSignal("Occluded"):Connect(function()
			if config.disableStreamOcclusion == true and model:GetAttribute("Occluded") == true then
				pcall(model.SetAttribute, model, "Occluded", nil)
			end
		end)
	end

	local function stopStreamOcclusionOverride()
		if liveFolderAddConn then
			liveFolderAddConn:Disconnect()
			liveFolderAddConn = nil
		end
		if liveFolderRemConn then
			liveFolderRemConn:Disconnect()
			liveFolderRemConn = nil
		end
		for model, conn in pairs(liveOcclConns) do
			pcall(conn.Disconnect, conn)
			liveOcclConns[model] = nil
		end
	end

	local function bindLiveOcclusionFolder(live)
		stopStreamOcclusionOverride()
		if not live then
			return
		end
		for _, child in ipairs(live:GetChildren()) do
			watchLiveModelOcclusion(child)
		end
		liveFolderAddConn = live.ChildAdded:Connect(function(child)
			if config.disableStreamOcclusion == true then
				watchLiveModelOcclusion(child)
			end
		end)
		liveFolderRemConn = live.ChildRemoved:Connect(function(child)
			local conn = liveOcclConns[child]
			if conn then
				pcall(conn.Disconnect, conn)
				liveOcclConns[child] = nil
			end
		end)
	end

	local function ensureWorkspaceWatcher()
		if wsChildConn then
			return
		end
		wsChildConn = Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Live" and config.disableStreamOcclusion == true then
				bindLiveOcclusionFolder(child)
			elseif child.Name == "FX" and config.noSmoke == true then
				bindFxFolderForSmoke(child)
			elseif child.Name == "FarViewFX" and config.disableFarView == true then
				for _, desc in ipairs(child:GetDescendants()) do
					if desc:IsA("BasePart") or desc:IsA("Texture") then
						safeSet(desc, "Transparency", 1)
					end
				end
			end
		end)
	end

	local function applyStreamSightSetting()
		if config.disableStreamOcclusion == true then
			local live = Workspace:FindFirstChild("Live")
			if live then
				bindLiveOcclusionFolder(live)
			end
			ensureWorkspaceWatcher()
		else
			stopStreamOcclusionOverride()
		end

		if config.noSmoke == true or config.disableFarView == true then
			ensureWorkspaceWatcher()
		end

		if config.viewDistanceOverride == true then
			local vd = math.clamp(math.floor(tonumber(config.viewDistance) or 1500), 300, 2000)
			if LocalPlayer then
				pcall(LocalPlayer.SetAttribute, LocalPlayer, "ViewDistance", vd)
			end
			local sSvc = resolveSettingsService()
			if sSvc and type(sSvc.set) == "function" then
				pcall(sSvc.set, "PlayerViewDistance", vd)
			end
		end

		local farFx = Workspace:FindFirstChild("FarViewFX")
		if farFx and config.disableFarView == true then
			for _, desc in ipairs(farFx:GetDescendants()) do
				if desc:IsA("BasePart") or desc:IsA("Texture") then
					safeSet(desc, "Transparency", 1)
				end
			end
		end

		if config.lowTextures == true then
			local lt = resolveLowTextures()
			if lt and type(lt.start) == "function" then
				pcall(lt.start)
			end
		end

		if config.lowParticles == true and LocalPlayer then
			pcall(LocalPlayer.SetAttribute, LocalPlayer, "ParticleScale", 0.25)
		elseif LocalPlayer and config.lowParticles == false then
			pcall(LocalPlayer.SetAttribute, LocalPlayer, "ParticleScale", 1)
		end
	end

	-- ====================================================================
	--                  CAMERA FOV & SCOPE ZOOM BOOSTER
	-- ====================================================================
	local function needsFovStep()
		return config.fovEnabled == true
			or (tonumber(config.adsZoomBoost) or 1) > 1.01
			or config.spotZoomEnabled == true
	end

	local function isSpotZoomHeld()
		if config.spotZoomEnabled ~= true then
			return false
		end
		if UserInputService:GetFocusedTextBox() ~= nil then
			return false
		end
		local keyName = tostring(config.spotZoomKey or "V")
		local okKey, keyCode = pcall(function()
			return Enum.KeyCode[keyName]
		end)
		if okKey and keyCode then
			return UserInputService:IsKeyDown(keyCode)
		end
		return spotZoomActive
	end

	local function stepFovBooster()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end

		local camSvc = resolveCameraService()
		local isAds = false
		local camMode = nil
		if camSvc then
			if type(camSvc.isADS) == "function" then
				local okAds, res = pcall(camSvc.isADS)
				if okAds and res == true then
					isAds = true
				end
			end
			if type(camSvc.getMode) == "function" then
				local okMode, mode = pcall(camSvc.getMode)
				if okMode then
					camMode = mode
					if mode == "ADS" then
						isAds = true
					end
				end
			end
		end

		if camMode == "Lobby" then
			return
		end

		if isSpotZoomHeld() then
			local zoomFov = math.clamp(tonumber(config.spotZoomFov) or 30, 10, 65)
			camera.FieldOfView = zoomFov
			return
		end

		if isAds then
			local boost = math.clamp(tonumber(config.adsZoomBoost) or 1, 1, 2.5)
			if boost > 1.01 then
				local curFov = camera.FieldOfView
				local boosted = math.clamp(curFov / boost, 6, curFov)
				camera.FieldOfView = boosted
			end
			return
		end

		if config.fovEnabled == true then
			local baseFov = math.clamp(tonumber(config.baseFov) or 90, 60, 120)
			camera.FieldOfView = baseFov
		end
	end

	local function syncFovBinding()
		if needsFovStep() then
			if not fovBound then
				fovBound = true
				pcall(function()
					RunService:UnbindFromRenderStep(FOV_STEP_NAME)
				end)
				RunService:BindToRenderStep(FOV_STEP_NAME, Enum.RenderPriority.Camera.Value + 6, function()
					pcall(stepFovBooster)
				end)
			end
		else
			if fovBound then
				fovBound = false
				pcall(function()
					RunService:UnbindFromRenderStep(FOV_STEP_NAME)
				end)
			end
		end
	end

	-- ====================================================================
	--                  MAINTENANCE LOOP (ANTI-OVERWRITE)
	-- ====================================================================
	local function needsMaint()
		return config.noFog == true
			or config.brightDaylight == true
			or config.disableClouds == true
			or config.disableFarView == true
			or config.viewDistanceOverride == true
			or config.noSmoke == true
	end

	local function syncMaintLoop()
		if needsMaint() then
			if not lightingMaintConn then
				lightingMaintConn = RunService.Heartbeat:Connect(function()
					local now = os.clock()
					if (now - lastMaintAt) < 0.5 then
						return
					end
					lastMaintAt = now
					if config.noFog == true then
						pcall(applyFogSetting)
					end
					if config.brightDaylight == true then
						pcall(applyLightingSetting)
					end
					if config.disableClouds == true then
						pcall(applyCloudsSetting)
					end
					if config.noSmoke == true then
						local fxFolder = Workspace:FindFirstChild("FX")
						if fxFolder then
							for _, child in ipairs(fxFolder:GetChildren()) do
								if child.Name == "SmokeCloud" then
									pcall(suppressSmokeCloud, child)
								end
							end
						end
					end
					if config.disableFarView == true then
						local farFx = Workspace:FindFirstChild("FarViewFX")
						if farFx then
							for _, desc in ipairs(farFx:GetDescendants()) do
								if desc:IsA("BasePart") or desc:IsA("Texture") then
									if desc.Transparency < 1 then
										safeSet(desc, "Transparency", 1)
									end
								end
							end
						end
					end
				end)
			end
		else
			if lightingMaintConn then
				lightingMaintConn:Disconnect()
				lightingMaintConn = nil
			end
		end
	end

	function ctrl.applyAll()
		pcall(applyFogSetting)
		pcall(applyLightingSetting)
		pcall(applyCloudsSetting)
		pcall(applyFoliageSetting)
		pcall(applySmokeSetting)
		pcall(applyStreamSightSetting)
		syncClarityBinding()
		syncFovBinding()
		syncMaintLoop()
	end

	function ctrl.applyPreset(presetName)
		if presetName == "Spotting Clarity" then
			config.noFog = true
			config.brightDaylight = true
			config.clockTime = 14
			config.reduceFoliage = true
			config.foliageTransparency = 0.85
			config.noFlash = true
			config.clearScreenFx = true
			config.clearScope = true
			config.noSmoke = false
			config.disableStreamOcclusion = true
			config.viewDistanceOverride = true
			config.viewDistance = 2000
			config.disableFarView = true
			config.disableClouds = true
			config.lowTextures = false
			config.lowParticles = false
		elseif presetName == "Max FPS" then
			config.noFog = true
			config.brightDaylight = true
			config.clockTime = 14
			config.reduceFoliage = true
			config.foliageTransparency = 1.0
			config.noFlash = false
			config.clearScreenFx = true
			config.clearScope = false
			config.noSmoke = false
			config.disableStreamOcclusion = false
			config.viewDistanceOverride = true
			config.viewDistance = 600
			config.disableFarView = true
			config.disableClouds = true
			config.lowTextures = true
			config.lowParticles = true
		else
			-- Default (Restore)
			config.noFog = false
			config.brightDaylight = false
			config.reduceFoliage = false
			config.noFlash = false
			config.clearScreenFx = false
			config.clearScope = false
			config.noSmoke = false
			config.disableStreamOcclusion = false
			config.viewDistanceOverride = false
			config.disableFarView = false
			config.disableClouds = false
			config.lowTextures = false
			config.lowParticles = false
		end
		ctrl.applyAll()
	end

	function ctrl.destroy()
		config.noFog = false
		config.brightDaylight = false
		config.reduceFoliage = false
		config.noFlash = false
		config.clearScreenFx = false
		config.clearScope = false
		config.noSmoke = false
		config.disableStreamOcclusion = false
		config.viewDistanceOverride = false
		config.disableFarView = false
		config.disableClouds = false
		config.fovEnabled = false
		config.adsZoomBoost = 1
		config.spotZoomEnabled = false
		ctrl.applyAll()
		if wsChildConn then
			wsChildConn:Disconnect()
			wsChildConn = nil
		end
	end

	return ctrl
end

return {
	create = createController,
}
