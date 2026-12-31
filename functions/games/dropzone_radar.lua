--[[
  Minimap & Full Map Tactical Radar for Dropzone (KOBALT Match / Lobby).
  Loaded via functions/load_module.lua ("games/dropzone_radar").

  Renders live overlays on both UI_HUD.Minimap and UI_Map.MapFrame:
    - Enemy Players (Red; Knocked with white outline; optional Crown bounty ring)
    - Enemy Bots (Purple, toggleable)
    - Air Drops (Gold/Orange diamonds, toggleable)
    - Recall Uplink Towers (Blue=Online, Red=InUse, Amber=Cooldown, White=Incoming, toggleable)
    - Vehicles (Cyan squares, Orange if Occupied, toggleable)
]]

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

local LocalPlayer = Players.LocalPlayer

local RADAR_LAYER_NAME = "SempatDropzoneRadarLayer"

local COLOR_PLAYER = Color3.fromRGB(255, 50, 65)
local COLOR_PLAYER_KNOCKED = Color3.fromRGB(190, 55, 70)
local COLOR_BOT = Color3.fromRGB(205, 85, 255)
local COLOR_BOT_KNOCKED = Color3.fromRGB(145, 70, 185)
local COLOR_STROKE_NORMAL = Color3.fromRGB(0, 0, 0)
local COLOR_STROKE_KNOCKED = Color3.fromRGB(255, 255, 255)

local CROWN_TIER_COLORS = {
	[1] = Color3.fromRGB(208, 138, 82),
	[2] = Color3.fromRGB(200, 205, 214),
	[3] = Color3.fromRGB(236, 186, 74),
	[4] = Color3.fromRGB(111, 176, 230),
	[5] = Color3.fromRGB(220, 68, 78),
}

local COLOR_AIRDROP_LANDED = Color3.fromRGB(255, 200, 45)
local COLOR_AIRDROP_DROPPING = Color3.fromRGB(255, 110, 48)
local COLOR_TOWER_ONLINE = Color3.fromRGB(56, 165, 255)
local COLOR_TOWER_INUSE = Color3.fromRGB(255, 45, 55)
local COLOR_TOWER_COOLDOWN = Color3.fromRGB(255, 205, 55)
local COLOR_TOWER_INCOMING = Color3.fromRGB(224, 242, 255)
local COLOR_VEHICLE_FREE = Color3.fromRGB(72, 215, 255)
local COLOR_VEHICLE_OCCUPIED = Color3.fromRGB(255, 145, 52)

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

local function getModelPosition(model)
	if not (model and model.Parent) then
		return nil
	end
	local okPivot, pivot = pcall(function()
		return model:GetPivot().Position
	end)
	if okPivot and typeof(pivot) == "Vector3" then
		return pivot
	end
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	return (root and root:IsA("BasePart")) and root.Position or nil
end

local function getCrownColorForModel(enemyModel)
	local plr = Players:GetPlayerFromCharacter(enemyModel)
	if not plr then
		local uid = enemyModel:GetAttribute("UserId")
		if type(uid) == "number" then
			plr = Players:GetPlayerByUserId(uid)
		end
	end
	if not plr then
		return nil
	end
	local streak = tonumber(plr:GetAttribute("Crown")) or 0
	if streak < 1 then
		return nil
	end
	return CROWN_TIER_COLORS[math.min(math.floor(streak), 5)]
end

local function createController(config, opts)
	config = config or {}
	opts = opts or {}

	local resolveLocalCharacter = type(opts.resolveLocalCharacter) == "function" and opts.resolveLocalCharacter or function()
		return LocalPlayer and LocalPlayer.Character
	end
	local resolvePlayerCharacter = type(opts.resolvePlayerCharacter) == "function" and opts.resolvePlayerCharacter or function(plr)
		return plr and plr.Character
	end

	local ctrl = {
		config = config,
	}

	local radarConn = nil
	local radarLastUpdate = 0
	local radarUiLastCheck = 0
	local radarMinimapContent = nil
	local radarFullMapContent = nil
	local radarMarkers = {}

	local mapRenderCache = nil
	local mapRenderCheckedAt = 0
	local supplyMarkersCache = nil
	local supplyCheckedAt = 0
	local recallMarkersCache = nil
	local recallCheckedAt = 0

	local fallbackMapSize = 7164
	local fallbackMapCenterX = 0
	local fallbackMapCenterZ = 0
	local fallbackMapLoaded = false

	local minimapLayer = nil
	local minimapPool = {}
	local fullMapLayer = nil
	local fullMapPool = {}
	local seenChars = {}

	local function resolveMapRender()
		if mapRenderCache then
			return mapRenderCache
		end
		local now = os.clock()
		if (now - mapRenderCheckedAt) < 2 then
			return nil
		end
		mapRenderCheckedAt = now
		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "MapSystem", "SystemPackage", "MapRender",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" and type(mod.toUV) == "function" then
				mapRenderCache = mod
				return mod
			end
		end
		return nil
	end

	local function resolveSupplyMarkers()
		if supplyMarkersCache then
			return supplyMarkersCache
		end
		local now = os.clock()
		if (now - supplyCheckedAt) < 2 then
			return nil
		end
		supplyCheckedAt = now
		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "SupplyDropSystem", "SystemPackage", "SupplyMarkers",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" and type(mod.list) == "function" then
				supplyMarkersCache = mod
				return mod
			end
		end
		return nil
	end

	local function resolveRecallMarkers()
		if recallMarkersCache then
			return recallMarkersCache
		end
		local now = os.clock()
		if (now - recallCheckedAt) < 2 then
			return nil
		end
		recallCheckedAt = now
		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "RecallSystem", "SystemPackage", "RecallMarkers",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" and type(mod.towerList) == "function" then
				recallMarkersCache = mod
				return mod
			end
		end
		return nil
	end

	local function ensureFallbackMapBounds()
		if fallbackMapLoaded then
			return
		end
		fallbackMapLoaded = true
		local mapDataScript = resolveRelocatedPath({ "Catalogs", "MapData" })
		if mapDataScript and mapDataScript:IsA("ModuleScript") then
			local ok, data = pcall(require, mapDataScript)
			if ok and type(data) == "table" then
				if tonumber(data.Size) and tonumber(data.Size) > 0 then
					fallbackMapSize = tonumber(data.Size)
				end
				local c = data.Center
				if typeof(c) == "Vector3" then
					fallbackMapCenterX = c.X
					fallbackMapCenterZ = c.Z
				elseif typeof(c) == "Vector2" then
					fallbackMapCenterX = c.X
					fallbackMapCenterZ = c.Y
				end
			end
		end
	end

	local function worldToMapUV(worldX, worldZ)
		local mapRender = resolveMapRender()
		if mapRender then
			local ok, u, v = pcall(mapRender.toUV, worldX, worldZ)
			if ok and type(u) == "number" and type(v) == "number" then
				return u, v
			end
		end
		ensureFallbackMapBounds()
		local size = fallbackMapSize > 0 and fallbackMapSize or 7164
		return (worldX - fallbackMapCenterX) / size + 0.5, (worldZ - fallbackMapCenterZ) / size + 0.5
	end

	local function isSameTeam(localChar, targetChar)
		if not targetChar or targetChar == localChar then
			return true
		end
		if LocalPlayer and targetChar:GetAttribute("UserId") == LocalPlayer.UserId then
			return true
		end
		if localChar then
			local myTeamId = localChar:GetAttribute("TeamId")
			local targetTeamId = targetChar:GetAttribute("TeamId")
			if myTeamId ~= nil and targetTeamId ~= nil and myTeamId == targetTeamId then
				return true
			end
		end
		local targetPlayer = Players:GetPlayerFromCharacter(targetChar)
		if targetPlayer then
			if targetPlayer == LocalPlayer then
				return true
			end
			if LocalPlayer and LocalPlayer.Team ~= nil and targetPlayer.Team == LocalPlayer.Team then
				return true
			end
		end
		return false
	end

	local function isValidEnemy(localChar, model)
		if not (model and model:IsA("Model") and model.Parent) then
			return false
		end
		if isSameTeam(localChar, model) then
			return false
		end
		if model:GetAttribute("Eliminated") == true or model:GetAttribute("Deploy") == "Plane" then
			return false
		end
		local hum = model:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.Health > 0
	end

	local function getMinimapContent()
		local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			return nil
		end
		local hud = playerGui:FindFirstChild("UI_HUD")
		if not (hud and hud:IsA("ScreenGui") and hud.Enabled) then
			return nil
		end
		local root = hud:FindFirstChild("Root") or hud
		local minimap = root:FindFirstChild("Minimap") or hud:FindFirstChild("Minimap", true)
		if not (minimap and minimap:IsA("GuiObject") and minimap.Visible) then
			return nil
		end
		local mapFrame = minimap:FindFirstChild("Map")
		if not (mapFrame and mapFrame:IsA("GuiObject") and mapFrame.Visible) then
			return nil
		end
		local content = mapFrame:FindFirstChild("Content")
		return (content and content:IsA("GuiObject")) and content or nil
	end

	local function getFullMapContent()
		local playerGui = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			return nil
		end
		local mapGui = playerGui:FindFirstChild("UI_Map")
		if not (mapGui and mapGui:IsA("ScreenGui") and mapGui.Enabled) then
			return nil
		end
		local root = mapGui:FindFirstChild("Root") or mapGui
		local mapFrame = root:FindFirstChild("MapFrame") or mapGui:FindFirstChild("MapFrame", true)
		local viewport = mapFrame and mapFrame:FindFirstChild("Viewport")
		local content = viewport and viewport:FindFirstChild("Content")
		return (content and content:IsA("GuiObject")) and content or nil
	end

	local function ensureRadarLayer(content, cachedLayer, pool)
		if cachedLayer and cachedLayer.Parent == content then
			return cachedLayer
		end
		if cachedLayer then
			pcall(function()
				cachedLayer:Destroy()
			end)
		end
		table.clear(pool)

		local existing = content:FindFirstChild(RADAR_LAYER_NAME)
		if existing then
			pcall(function()
				existing:Destroy()
			end)
		end

		local layer = Instance.new("Frame")
		layer.Name = RADAR_LAYER_NAME
		layer.BackgroundTransparency = 1
		layer.BorderSizePixel = 0
		layer.ClipsDescendants = false
		layer.Active = false
		layer.Size = UDim2.fromScale(1, 1)
		layer.Position = UDim2.fromScale(0, 0)
		layer.ZIndex = 12
		layer.Parent = content
		return layer
	end

	local function getOrCreateMarker(layer, pool, index)
		local entry = pool[index]
		if entry and entry.frame and entry.frame.Parent == layer then
			return entry
		end

		local dot = Instance.new("Frame")
		dot.Name = "RadarMarker_" .. tostring(index)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(9, 9)
		dot.BorderSizePixel = 0
		dot.Active = false
		dot.ZIndex = 12
		dot.Visible = false
		dot.Parent = layer

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = dot

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 1.5
		stroke.Transparency = 0.15
		stroke.Color = COLOR_STROKE_NORMAL
		stroke.Parent = dot

		entry = {
			frame = dot,
			corner = corner,
			stroke = stroke,
		}
		pool[index] = entry
		return entry
	end

	local function pushMarker(worldX, worldZ, color, strokeColor, strokeThickness, sizeDelta, shape, zIndex)
		local u, v = worldToMapUV(worldX, worldZ)
		if u == u and v == v and u >= -0.25 and u <= 1.25 and v >= -0.25 and v <= 1.25 then
			table.insert(radarMarkers, {
				u = u,
				v = v,
				color = color,
				strokeColor = strokeColor,
				strokeThickness = strokeThickness or 1.5,
				sizeDelta = sizeDelta or 0,
				shape = shape or "circle",
				zIndex = zIndex or 12,
			})
		end
	end

	local function collectRadarMarkers()
		table.clear(radarMarkers)
		table.clear(seenChars)

		-- 1. Vehicles (drawn underneath enemies)
		if config.showVehicles == true then
			local vehFolder = Workspace:FindFirstChild("Vehicles")
			if vehFolder then
				for _, child in ipairs(vehFolder:GetChildren()) do
					if child:IsA("Model") and child:GetAttribute("Destroyed") ~= true then
						local pos = getModelPosition(child)
						if pos then
							local occupied = child:GetAttribute("Occupied") == true
							pushMarker(
								pos.X,
								pos.Z,
								occupied and COLOR_VEHICLE_OCCUPIED or COLOR_VEHICLE_FREE,
								COLOR_STROKE_NORMAL,
								1.2,
								-2,
								"square",
								10
							)
						end
					end
				end
			end
		end

		-- 2. Uplink Towers (Recall System)
		if config.showTowers == true then
			local seenTowerIds = {}
			local recallFolder = Workspace:FindFirstChild("Recall")
			if recallFolder then
				for _, child in ipairs(recallFolder:GetChildren()) do
					if child:IsA("Model") and child:GetAttribute("TowerId") ~= nil then
						local tid = child:GetAttribute("TowerId")
						seenTowerIds[tid] = true
						local state = tostring(child:GetAttribute("State") or "Offline")
						if state ~= "Offline" then
							local pos = getModelPosition(child)
							local wx = pos and pos.X or tonumber(child:GetAttribute("LandX"))
							local wz = pos and pos.Z or tonumber(child:GetAttribute("LandZ"))
							if wx and wz then
								local col = state == "InUse" and COLOR_TOWER_INUSE
									or (state == "Online" and COLOR_TOWER_ONLINE
									or (state == "Incoming" and COLOR_TOWER_INCOMING or COLOR_TOWER_COOLDOWN))
								local strokeCol = state == "InUse" and Color3.fromRGB(255, 255, 255) or COLOR_STROKE_NORMAL
								pushMarker(wx, wz, col, strokeCol, state == "InUse" and 2 or 1.4, state == "InUse" and 3 or 0, "square", state == "InUse" and 15 or 11)
							end
						end
					end
				end
			end

			local recallMod = resolveRecallMarkers()
			if recallMod then
				local okT, list = pcall(recallMod.towerList)
				if okT and type(list) == "table" then
					for _, t in ipairs(list) do
						if type(t) == "table" and t.id ~= nil and not seenTowerIds[t.id] then
							local state = tostring(t.state or "Offline")
							if state ~= "Offline" and tonumber(t.x) and tonumber(t.z) then
								local col = state == "InUse" and COLOR_TOWER_INUSE
									or (state == "Online" and COLOR_TOWER_ONLINE
									or (state == "Incoming" and COLOR_TOWER_INCOMING or COLOR_TOWER_COOLDOWN))
								pushMarker(t.x, t.z, col, state == "InUse" and Color3.fromRGB(255, 255, 255) or COLOR_STROKE_NORMAL, 1.5, state == "InUse" and 3 or 0, "square", 11)
							end
						end
					end
				end
			end
		end

		-- 3. Air Drops
		if config.showAirDrops == true then
			local supplyMod = resolveSupplyMarkers()
			if supplyMod then
				local okL, list = pcall(supplyMod.list)
				if okL and type(list) == "table" then
					for _, drop in pairs(list) do
						if type(drop) == "table" and typeof(drop.pos) == "Vector3" then
							local col = drop.landed == true and COLOR_AIRDROP_LANDED or COLOR_AIRDROP_DROPPING
							pushMarker(drop.pos.X, drop.pos.Z, col, COLOR_STROKE_NORMAL, 1.6, 2, "diamond", 13)
						end
					end
				end
			end
		end

		-- 4. Enemies (drawn on top)
		local localChar = resolveLocalCharacter()
		local includeBots = config.includeBots == true
		local highlightCrowns = config.highlightCrowns ~= false

		local function handleEnemy(model)
			if seenChars[model] then
				return
			end
			seenChars[model] = true
			if not isValidEnemy(localChar, model) then
				return
			end
			local isBot = (model:GetAttribute("IsBot") == true)
				and (Players:GetPlayerFromCharacter(model) == nil)
			if isBot and not includeBots then
				return
			end
			local root = model:FindFirstChild("HumanoidRootPart")
				or model.PrimaryPart
				or model:FindFirstChild("Torso")
				or model:FindFirstChild("Head")
			if not (root and root:IsA("BasePart")) then
				return
			end
			local knocked = model:GetAttribute("Knocked") == true
			local crownColor = (highlightCrowns and not isBot and not knocked) and getCrownColorForModel(model) or nil
			local fillCol
			if isBot then
				fillCol = knocked and COLOR_BOT_KNOCKED or COLOR_BOT
			else
				fillCol = knocked and COLOR_PLAYER_KNOCKED or COLOR_PLAYER
			end
			local strokeCol = knocked and COLOR_STROKE_KNOCKED or (crownColor or COLOR_STROKE_NORMAL)
			local thickness = crownColor and 2.2 or 1.5
			local sizeDelta = crownColor and 2 or 0
			pushMarker(root.Position.X, root.Position.Z, fillCol, strokeCol, thickness, sizeDelta, "circle", crownColor and 14 or 12)
		end

		local liveFolder = Workspace:FindFirstChild("Live")
		if liveFolder then
			for _, child in ipairs(liveFolder:GetChildren()) do
				if child:IsA("Model") then
					handleEnemy(child)
				end
			end
		end
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then
				local char = resolvePlayerCharacter(player)
				if char then
					handleEnemy(char)
				end
			end
		end
	end

	local function renderPool(layer, pool, baseSize)
		local count = #radarMarkers
		for i = 1, count do
			local m = radarMarkers[i]
			local entry = getOrCreateMarker(layer, pool, i)
			local frame = entry.frame
			local sz = math.max(5, baseSize + m.sizeDelta)
			frame.Position = UDim2.fromScale(m.u, m.v)
			frame.Size = UDim2.fromOffset(sz, sz)
			frame.BackgroundColor3 = m.color
			frame.ZIndex = m.zIndex
			if m.shape == "diamond" then
				frame.Rotation = 45
				entry.corner.CornerRadius = UDim.new(0, 2)
			elseif m.shape == "square" then
				frame.Rotation = 0
				entry.corner.CornerRadius = UDim.new(0, 2)
			else
				frame.Rotation = 0
				entry.corner.CornerRadius = UDim.new(1, 0)
			end
			entry.stroke.Color = m.strokeColor
			entry.stroke.Thickness = m.strokeThickness
			frame.Visible = true
		end
		for i = count + 1, #pool do
			local entry = pool[i]
			if entry and entry.frame then
				entry.frame.Visible = false
			end
		end
	end

	local function hidePool(pool)
		for i = 1, #pool do
			local entry = pool[i]
			if entry and entry.frame then
				entry.frame.Visible = false
			end
		end
	end

	local function clearLayers()
		if minimapLayer then
			pcall(function()
				minimapLayer:Destroy()
			end)
			minimapLayer = nil
		end
		table.clear(minimapPool)
		if fullMapLayer then
			pcall(function()
				fullMapLayer:Destroy()
			end)
			fullMapLayer = nil
		end
		table.clear(fullMapPool)
		table.clear(radarMarkers)
		radarMinimapContent = nil
		radarFullMapContent = nil
	end

	local function updateRadar()
		if config.enabled ~= true then
			return
		end
		local now = os.clock()
		if (now - radarLastUpdate) < 0.033 then
			return
		end
		radarLastUpdate = now

		if (now - radarUiLastCheck) >= 0.1 then
			radarUiLastCheck = now
			radarMinimapContent = getMinimapContent()
			radarFullMapContent = getFullMapContent()
		end
		local miniContent = radarMinimapContent
		local fullContent = radarFullMapContent
		if not miniContent and not fullContent then
			hidePool(minimapPool)
			hidePool(fullMapPool)
			return
		end

		collectRadarMarkers()

		if miniContent then
			minimapLayer = ensureRadarLayer(miniContent, minimapLayer, minimapPool)
			renderPool(minimapLayer, minimapPool, 9)
		else
			hidePool(minimapPool)
		end

		if fullContent then
			fullMapLayer = ensureRadarLayer(fullContent, fullMapLayer, fullMapPool)
			renderPool(fullMapLayer, fullMapPool, 11)
		else
			hidePool(fullMapPool)
		end
	end

	function ctrl.refresh()
		radarLastUpdate = 0
		if config.enabled == true then
			pcall(updateRadar)
		end
	end

	function ctrl.sync()
		if config.enabled == true then
			if not radarConn then
				radarLastUpdate = 0
				radarUiLastCheck = 0
				radarConn = RunService.Heartbeat:Connect(function()
					pcall(updateRadar)
				end)
			end
			pcall(updateRadar)
		else
			if radarConn then
				radarConn:Disconnect()
				radarConn = nil
			end
			clearLayers()
		end
	end

	function ctrl.destroy()
		config.enabled = false
		ctrl.sync()
	end

	return ctrl
end

return {
	create = createController,
}
