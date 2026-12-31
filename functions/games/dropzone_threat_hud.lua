--[[
  Threat & Combat HUD Indicators for Dropzone (KOBALT Match / Lobby).
  Loaded via functions/load_module.lua ("games/dropzone_threat_hud").

  Provides:
    1. Enemy Aiming-at-You Warning (replicated AimYaw / AimPitch + optional LOS raycast)
    2. Off-Screen Threat Arrows (360° crosshair ring synced to camera azimuth)
    3. Live Grenade / Throwable Warning (Workspace.Projectiles on-screen + off-screen + fuse timer)
    4. Enemy Info Tags (HP / KnockHP bar, Knocked/Heal/Reload status, Helmet/Vest tier, Equipped weapon & Crown win-streak)
    5. Zone & Barrage Tactical HUD (Zone Phase, countdown, distance to next circle, outside-zone DPS & Red Zone Barrage alert)
    6. Enemy Recall Tower Alert (live banner when an enemy starts channeling a Recall Uplink Tower)
]]

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local SoundService = cloneref(game:GetService("SoundService"))

local LocalPlayer = Players.LocalPlayer
local protectGui = protectgui or (syn and syn.protect_gui) or function() end

local HUD_GUI_NAME = "SempatDropzoneThreatHud"
local GRENADE_HL_NAME = "SempatDropzoneGrenadeHighlight"

local MAX_ARROWS = 20
local MAX_INFO_TAGS = 32
local MAX_GRENADE_MARKERS = 12
local LOS_CACHE_TTL = 0.1
local GEAR_CACHE_TTL = 0.6
local METERS_PER_STUD = 0.36

local EXCLUDED_WORLD_FOLDERS = {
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

local GHOST_PART_NAMES = {
	HumanoidRootPart = true,
	WallHull = true,
	SpaceRing = true,
}

local THROWABLE_DEFAULTS = {
	Frag = {
		label = "FRAG",
		fuse = 5,
		lethalRadius = 24,
		warnRadius = 56,
		color = Color3.fromRGB(255, 72, 66),
		lethalColor = Color3.fromRGB(255, 36, 48),
		dangerous = true,
	},
	Molotov = {
		label = "MOLOTOV",
		fuse = 6,
		lethalRadius = 18,
		warnRadius = 40,
		color = Color3.fromRGB(255, 148, 46),
		lethalColor = Color3.fromRGB(255, 86, 36),
		dangerous = true,
	},
	Stun = {
		label = "STUN",
		fuse = 5,
		lethalRadius = 24,
		warnRadius = 64,
		color = Color3.fromRGB(250, 214, 72),
		lethalColor = Color3.fromRGB(255, 240, 120),
		dangerous = true,
	},
	Smoke = {
		label = "SMOKE",
		fuse = 1,
		lethalRadius = 0,
		warnRadius = 32,
		color = Color3.fromRGB(168, 184, 204),
		lethalColor = Color3.fromRGB(190, 205, 224),
		dangerous = false,
	},
}

local TIER_COLORS = {
	[1] = Color3.fromRGB(190, 198, 210),
	[2] = Color3.fromRGB(80, 200, 255),
	[3] = Color3.fromRGB(255, 204, 64),
}

local CROWN_TIER_COLORS = {
	[1] = Color3.fromRGB(208, 138, 82),
	[2] = Color3.fromRGB(200, 205, 214),
	[3] = Color3.fromRGB(236, 186, 74),
	[4] = Color3.fromRGB(111, 176, 230),
	[5] = Color3.fromRGB(220, 68, 78),
}

local COLOR_BG_DARK = Color3.fromRGB(14, 16, 22)
local COLOR_STROKE_DARK = Color3.fromRGB(10, 12, 16)
local COLOR_TEXT_WHITE = Color3.fromRGB(244, 247, 252)
local COLOR_TEXT_MUTED = Color3.fromRGB(182, 190, 205)
local COLOR_HP_HIGH = Color3.fromRGB(78, 226, 128)
local COLOR_HP_MID = Color3.fromRGB(250, 204, 62)
local COLOR_HP_LOW = Color3.fromRGB(255, 72, 78)
local COLOR_KNOCKED = Color3.fromRGB(255, 148, 56)
local COLOR_PLAYER = Color3.fromRGB(255, 68, 78)
local COLOR_PLAYER_CLOSE = Color3.fromRGB(255, 130, 52)
local COLOR_AIMED = Color3.fromRGB(255, 36, 52)
local COLOR_BOT = Color3.fromRGB(205, 95, 255)
local COLOR_MUTED_TARGET = Color3.fromRGB(155, 162, 178)
local COLOR_ZONE_SAFE = Color3.fromRGB(80, 195, 255)
local COLOR_ZONE_WARN = Color3.fromRGB(255, 175, 55)
local COLOR_ZONE_DANGER = Color3.fromRGB(255, 64, 72)
local COLOR_RECALL_ALERT = Color3.fromRGB(255, 80, 96)

local COMPASS_DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

local function formatTimer(sec)
	local s = math.max(0, math.floor((tonumber(sec) or 0) + 0.5))
	local m = math.floor(s / 60)
	local rem = s % 60
	return string.format("%d:%02d", m, rem)
end

local function worldBearingCardinal(fromPos, toPos)
	local dx = toPos.X - fromPos.X
	local dz = toPos.Z - fromPos.Z
	if dx * dx + dz * dz < 1 then
		return "HERE"
	end
	local deg = math.deg(math.atan2(dx, -dz)) % 360
	local idx = (math.floor((deg + 22.5) / 45) % 8) + 1
	return COMPASS_DIRS[idx]
end

local function getOverlayGuiParent()
	local okHui, hui = pcall(function()
		return gethui and gethui()
	end)
	if okHui and typeof(hui) == "Instance" then
		return hui
	end
	local okCore, coreGui = pcall(function()
		return cloneref(game:GetService("CoreGui"))
	end)
	if okCore and typeof(coreGui) == "Instance" then
		return coreGui
	end
	return LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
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

local function getCrownStreakForCharacter(enemyModel)
	local plr = Players:GetPlayerFromCharacter(enemyModel)
	if not plr then
		local uid = enemyModel:GetAttribute("UserId")
		if type(uid) == "number" then
			plr = Players:GetPlayerByUserId(uid)
		end
	end
	if not plr then
		return 0, nil
	end
	local streak = tonumber(plr:GetAttribute("Crown")) or 0
	if streak < 1 then
		return 0, nil
	end
	streak = math.floor(streak)
	local tier = math.min(streak, 5)
	return streak, CROWN_TIER_COLORS[tier]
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

	local hudGui = nil
	local renderConn = nil
	local projAddConn = nil
	local projRemConn = nil
	local wsAddConn = nil

	local itemConfigMod = nil
	local weaponConfigMod = nil
	local zoneMathMod = nil
	local configsProbed = false
	local weaponNameCache = {}

	local projectiles = {}
	local grenadeHighlights = {}
	local losCache = setmetatable({}, { __mode = "k" })
	local gearCache = setmetatable({}, { __mode = "k" })
	local frameCandidates = {}
	local frameSeen = {}
	local frameBaseIgnore = {}
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
	pcall(function()
		rayParams.RespectCanCollide = true
	end)

	-- UI pools & banners
	local ui = {
		aimBanner = nil,
		aimBannerStroke = nil,
		aimBannerTitle = nil,
		aimBannerDetail = nil,
		aimEdgeLeft = nil,
		aimEdgeRight = nil,
		zonePill = nil,
		zoneStroke = nil,
		zoneLabel = nil,
		barragePill = nil,
		barrageStroke = nil,
		barrageLabel = nil,
		recallPill = nil,
		recallStroke = nil,
		recallLabel = nil,
	}
	local lastAlertSoundAt = 0
	local alertSoundObj = nil
	local alertedRecallKey = nil

	local arrowPool = {}
	local infoTagPool = {}
	local grenadePool = {}

	local function anyFeatureEnabled()
		return config.aimWarnEnabled == true
			or config.arrowsEnabled == true
			or config.grenadeEnabled == true
			or config.infoTagsEnabled == true
			or config.zoneHudEnabled == true
			or config.recallAlertEnabled == true
	end

	local function probeGameConfigs()
		if configsProbed then
			return
		end
		configsProbed = true

		local itemScript = resolveRelocatedPath({
			"Systems", "Gameplay", "InventorySystem", "SystemPackage", "ItemConfig",
		})
		if itemScript and itemScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, itemScript)
			if ok and type(mod) == "table" then
				itemConfigMod = mod
			end
		end

		local wepScript = resolveRelocatedPath({
			"Systems", "Gameplay", "WeaponSystem", "SystemPackage", "WeaponConfig",
		})
		if wepScript and wepScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, wepScript)
			if ok and type(mod) == "table" then
				weaponConfigMod = mod
			end
		end

		local zmScript = resolveRelocatedPath({
			"Systems", "Gameplay", "ZoneSystem", "SystemPackage", "ZoneMath",
		})
		if zmScript and zmScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, zmScript)
			if ok and type(mod) == "table" then
				zoneMathMod = mod
			end
		end
	end

	local function getWeaponDisplayName(weaponId)
		if type(weaponId) ~= "string" or weaponId == "" then
			return nil
		end
		local cached = weaponNameCache[weaponId]
		if cached ~= nil then
			return cached
		end
		probeGameConfigs()
		local name = nil
		if itemConfigMod and type(itemConfigMod.displayName) == "function" then
			local ok, dn = pcall(itemConfigMod.displayName, weaponId)
			if ok and type(dn) == "string" and dn ~= "" then
				name = dn
			end
		end
		if not name and weaponConfigMod and type(weaponConfigMod.Weapons) == "table" then
			local def = weaponConfigMod.Weapons[weaponId]
			if type(def) == "table" and type(def.Name) == "string" and def.Name ~= "" then
				name = def.Name
			end
		end
		if not name then
			name = weaponId
		end
		weaponNameCache[weaponId] = name
		return name
	end

	local function getThrowableSpec(kind)
		local base = THROWABLE_DEFAULTS[kind] or THROWABLE_DEFAULTS.Frag
		probeGameConfigs()
		local fuse = base.fuse
		if weaponConfigMod and type(weaponConfigMod.Weapons) == "table" then
			local def = weaponConfigMod.Weapons[kind]
			if type(def) == "table" and type(def.Fuse) == "number" and def.Fuse > 0 then
				fuse = def.Fuse
			end
		end
		return base, fuse
	end

	local function isSameTeam(localCharacter, targetCharacter)
		if not targetCharacter then
			return true
		end
		if localCharacter and targetCharacter == localCharacter then
			return true
		end
		if LocalPlayer and targetCharacter:GetAttribute("UserId") == LocalPlayer.UserId then
			return true
		end
		if localCharacter then
			local myTeamId = localCharacter:GetAttribute("TeamId")
			local targetTeamId = targetCharacter:GetAttribute("TeamId")
			if myTeamId ~= nil and targetTeamId ~= nil and myTeamId == targetTeamId then
				return true
			end
		end
		local targetPlayer = Players:GetPlayerFromCharacter(targetCharacter)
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

	local function isValidEnemyCharacter(localCharacter, model)
		if not (model and model:IsA("Model") and model.Parent) then
			return false
		end
		if isSameTeam(localCharacter, model) then
			return false
		end
		if model:GetAttribute("Eliminated") == true or model:GetAttribute("Deploy") == "Plane" then
			return false
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.Health > 0
	end

	local function collectEnemyCandidates(localCharacter)
		table.clear(frameCandidates)
		table.clear(frameSeen)
		local count = 0

		local liveFolder = Workspace:FindFirstChild("Live")
		if liveFolder then
			for _, child in ipairs(liveFolder:GetChildren()) do
				if child:IsA("Model") and not frameSeen[child] then
					frameSeen[child] = true
					if isValidEnemyCharacter(localCharacter, child) then
						count = count + 1
						frameCandidates[count] = child
					end
				end
			end
		end

		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then
				local char = resolvePlayerCharacter(player)
				if char and not frameSeen[char] then
					frameSeen[char] = true
					if isValidEnemyCharacter(localCharacter, char) then
						count = count + 1
						frameCandidates[count] = char
					end
				end
			end
		end

		return frameCandidates, count
	end

	local function findCharacterModel(inst)
		local current = inst and inst.Parent
		for _ = 1, 10 do
			if not current or current == Workspace then
				return nil
			end
			if current:IsA("Model") and current:FindFirstChildOfClass("Humanoid") then
				return current
			end
			current = current.Parent
		end
		return nil
	end

	local function shouldPassThroughObstacle(hitPart)
		if not (hitPart and hitPart:IsA("BasePart")) or hitPart:IsA("Terrain") then
			return false
		end
		if hitPart:GetAttribute("VehGlass") == true or hitPart:GetAttribute("Glass") == true or hitPart:GetAttribute("VehSoft") == true then
			return true
		end
		if hitPart.Material == Enum.Material.Glass then
			return true
		end
		local okTag, hasGlassTag = pcall(function()
			return hitPart:HasTag("Glass")
		end)
		if okTag and hasGlassTag then
			return true
		end
		local parent = hitPart.Parent
		if parent and parent.Name == "GlassCollision" then
			return true
		end

		local hitChar = findCharacterModel(hitPart)
		if hitChar then
			local hitHumanoid = hitChar:FindFirstChildOfClass("Humanoid")
			if not hitHumanoid or hitHumanoid.Health <= 0 or hitChar:GetAttribute("Eliminated") == true then
				return true
			end
			if GHOST_PART_NAMES[hitPart.Name] or hitPart.Transparency >= 0.99 or hitPart.Parent ~= hitChar then
				return true
			end
		end
		return false
	end

	local function buildFrameBaseIgnore(camera, localCharacter)
		table.clear(frameBaseIgnore)
		local count = 0
		if camera then
			count = count + 1
			frameBaseIgnore[count] = camera
		end
		for i = 1, #EXCLUDED_WORLD_FOLDERS do
			local folder = Workspace:FindFirstChild(EXCLUDED_WORLD_FOLDERS[i])
			if folder then
				count = count + 1
				frameBaseIgnore[count] = folder
			end
		end
		if localCharacter then
			count = count + 1
			frameBaseIgnore[count] = localCharacter
		end
		return count
	end

	local function checkLineOfSightCached(origin, targetPos, enemyModel, baseLen, now)
		local entry = losCache[enemyModel]
		if entry and (now - entry.at) < LOS_CACHE_TTL then
			return entry.clear
		end

		local delta = targetPos - origin
		local clear = false
		if delta:Dot(delta) <= 0.25 then
			clear = true
		else
			local len = baseLen + 1
			frameBaseIgnore[len] = enemyModel
			for _ = 1, 8 do
				rayParams.FilterDescendantsInstances = frameBaseIgnore
				local res = Workspace:Raycast(origin, delta, rayParams)
				if not res then
					clear = true
					break
				end
				local hitPart = res.Instance
				if hitPart:IsDescendantOf(enemyModel) then
					clear = true
					break
				end
				if shouldPassThroughObstacle(hitPart) then
					len = len + 1
					frameBaseIgnore[len] = hitPart
				else
					break
				end
			end
			for i = len, baseLen + 1, -1 do
				frameBaseIgnore[i] = nil
			end
		end

		if not entry then
			losCache[enemyModel] = { at = now, clear = clear }
		else
			entry.at = now
			entry.clear = clear
		end
		return clear
	end

	local function parseGearTier(gearId, prefix)
		if type(gearId) ~= "string" then
			return 0
		end
		local tierStr = string.match(gearId, "^" .. prefix .. "(%d+)")
		return tonumber(tierStr) or 0
	end

	local function getEnemyGearCached(enemyModel, now)
		local entry = gearCache[enemyModel]
		if entry and (now - entry.at) < GEAR_CACHE_TTL then
			return entry.helmet, entry.vest, entry.bag
		end

		local helmet = tonumber(enemyModel:GetAttribute("HelmetLevel")) or 0
		local vest = 0
		local bag = 0

		for _, child in ipairs(enemyModel:GetChildren()) do
			local gearId = child:GetAttribute("GearId")
			if type(gearId) == "string" then
				local h = parseGearTier(gearId, "Helmet")
				if h > helmet then
					helmet = h
				end
				local v = parseGearTier(gearId, "Vest")
				if v > vest then
					vest = v
				end
				local b = parseGearTier(gearId, "Backpack")
				if b > bag then
					bag = b
				end
			end
		end

		if not entry then
			gearCache[enemyModel] = { at = now, helmet = helmet, vest = vest, bag = bag }
		else
			entry.at = now
			entry.helmet = helmet
			entry.vest = vest
			entry.bag = bag
		end
		return helmet, vest, bag
	end

	local function getEnemyAimDirection(enemyModel, root)
		local lookVec = root.CFrame.LookVector
		local inVeh = enemyModel:GetAttribute("InVehicle") == true
		local aimYawAttr = enemyModel:GetAttribute("AimYaw")
		local yawDeg = math.deg(math.atan2(-lookVec.X, -lookVec.Z))
		if inVeh and type(aimYawAttr) == "number" then
			yawDeg = yawDeg - aimYawAttr
		end
		local pitchDeg = math.clamp(tonumber(enemyModel:GetAttribute("AimPitch")) or 0, -85, 85)
		return CFrame.fromEulerAnglesYXZ(math.rad(pitchDeg), math.rad(yawDeg), 0).LookVector
	end

	local function getEnemyDisplayName(enemyModel)
		local plr = Players:GetPlayerFromCharacter(enemyModel)
		if plr then
			return plr.DisplayName ~= "" and plr.DisplayName or plr.Name
		end
		local dn = enemyModel:GetAttribute("DisplayName")
		if type(dn) == "string" and dn ~= "" then
			return dn
		end
		return enemyModel.Name
	end

	local function isTeammateByName(localCharacter, userName)
		if type(userName) ~= "string" or userName == "" then
			return false
		end
		if LocalPlayer and (userName == LocalPlayer.Name or userName == LocalPlayer.DisplayName) then
			return true
		end
		local myTeamId = localCharacter and localCharacter:GetAttribute("TeamId")
		if myTeamId == nil then
			return false
		end
		local live = Workspace:FindFirstChild("Live")
		if live then
			for _, child in ipairs(live:GetChildren()) do
				if child:IsA("Model") and child:GetAttribute("TeamId") == myTeamId then
					if child.Name == userName or child:GetAttribute("DisplayName") == userName then
						return true
					end
					local plr = Players:GetPlayerFromCharacter(child)
					if plr and (plr.Name == userName or plr.DisplayName == userName) then
						return true
					end
				end
			end
		end
		return false
	end

	-- ====================================================================
	--                     PROJECTILE / GRENADE TRACKER
	-- ====================================================================
	local function trackProjectile(inst)
		if not (inst and inst:IsA("Model") and inst.Parent) then
			return
		end
		if projectiles[inst] then
			return
		end
		local kind = inst:GetAttribute("Kind")
		if type(kind) ~= "string" or kind == "" then
			local lname = string.lower(inst.Name)
			if string.find(lname, "frag", 1, true) then
				kind = "Frag"
			elseif string.find(lname, "molo", 1, true) then
				kind = "Molotov"
			elseif string.find(lname, "stun", 1, true) or string.find(lname, "flash", 1, true) then
				kind = "Stun"
			elseif string.find(lname, "smoke", 1, true) then
				kind = "Smoke"
			else
				kind = "Frag"
			end
		end
		local spec, fuse = getThrowableSpec(kind)
		local ownerId = tonumber(inst:GetAttribute("Owner"))
		projectiles[inst] = {
			model = inst,
			kind = kind,
			spec = spec,
			fuse = fuse,
			ownerId = ownerId,
			spawnedAt = os.clock(),
			part = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true),
		}
	end

	local function untrackProjectile(inst)
		projectiles[inst] = nil
		local hl = grenadeHighlights[inst]
		if hl then
			grenadeHighlights[inst] = nil
			pcall(function()
				hl:Destroy()
			end)
		end
	end

	local function bindProjectilesFolder(folder)
		if projAddConn then
			projAddConn:Disconnect()
			projAddConn = nil
		end
		if projRemConn then
			projRemConn:Disconnect()
			projRemConn = nil
		end
		if not folder then
			return
		end
		projAddConn = folder.ChildAdded:Connect(trackProjectile)
		projRemConn = folder.ChildRemoved:Connect(untrackProjectile)
		for _, child in ipairs(folder:GetChildren()) do
			trackProjectile(child)
		end
	end

	local function ensureProjectileWatchers()
		local folder = Workspace:FindFirstChild("Projectiles")
		if folder and not projAddConn then
			bindProjectilesFolder(folder)
		end
		if not wsAddConn then
			wsAddConn = Workspace.ChildAdded:Connect(function(child)
				if child.Name == "Projectiles" then
					bindProjectilesFolder(child)
				end
			end)
		end
	end

	local function clearGrenadeHighlights()
		for model, hl in pairs(grenadeHighlights) do
			grenadeHighlights[model] = nil
			pcall(function()
				hl:Destroy()
			end)
		end
	end

	-- ====================================================================
	--                           HUD OVERLAY UI
	-- ====================================================================
	local function createTopPill(parent, name, yOffset, width, height, strokeColor)
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.new(0.5, 0, 0, yOffset)
		frame.Size = UDim2.fromOffset(width, height)
		frame.BackgroundColor3 = COLOR_BG_DARK
		frame.BackgroundTransparency = 0.16
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Active = false
		frame.Parent = parent

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = frame

		local stroke = Instance.new("UIStroke")
		stroke.Color = strokeColor
		stroke.Thickness = 1.4
		stroke.Transparency = 0.15
		stroke.Parent = frame

		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(10, 0)
		label.Size = UDim2.new(1, -20, 1, 0)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 12
		label.TextColor3 = COLOR_TEXT_WHITE
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = ""
		label.Parent = frame

		return frame, stroke, label
	end

	local function ensureHudGui()
		if hudGui and hudGui.Parent then
			return hudGui
		end
		local parent = getOverlayGuiParent()
		if not parent then
			return nil
		end

		local stale = parent:FindFirstChild(HUD_GUI_NAME)
		if stale then
			pcall(function()
				stale:Destroy()
			end)
		end

		table.clear(arrowPool)
		table.clear(infoTagPool)
		table.clear(grenadePool)

		local gui = Instance.new("ScreenGui")
		gui.Name = HUD_GUI_NAME
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 110
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Enabled = true

		-- Zone tactical status pill (top-center, unobtrusive)
		ui.zonePill, ui.zoneStroke, ui.zoneLabel = createTopPill(gui, "ZoneTacticalPill", 14, 340, 26, COLOR_ZONE_SAFE)

		-- Aiming-at-you warning banner
		local banner = Instance.new("Frame")
		banner.Name = "AimWarnBanner"
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Position = UDim2.new(0.5, 0, 0, 50)
		banner.Size = UDim2.fromOffset(330, 44)
		banner.BackgroundColor3 = Color3.fromRGB(26, 12, 16)
		banner.BackgroundTransparency = 0.14
		banner.BorderSizePixel = 0
		banner.Visible = false
		banner.Active = false
		banner.Parent = gui

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 8)
		bCorner.Parent = banner

		local bStroke = Instance.new("UIStroke")
		bStroke.Color = COLOR_AIMED
		bStroke.Thickness = 1.8
		bStroke.Transparency = 0.1
		bStroke.Parent = banner

		local bTitle = Instance.new("TextLabel")
		bTitle.Name = "Title"
		bTitle.BackgroundTransparency = 1
		bTitle.Position = UDim2.fromOffset(12, 4)
		bTitle.Size = UDim2.new(1, -24, 0, 18)
		bTitle.Font = Enum.Font.GothamBold
		bTitle.TextSize = 13
		bTitle.TextColor3 = Color3.fromRGB(255, 86, 94)
		bTitle.TextXAlignment = Enum.TextXAlignment.Center
		bTitle.Text = "⚠ ENEMY AIMING AT YOU"
		bTitle.Parent = banner

		local bDetail = Instance.new("TextLabel")
		bDetail.Name = "Detail"
		bDetail.BackgroundTransparency = 1
		bDetail.Position = UDim2.fromOffset(12, 22)
		bDetail.Size = UDim2.new(1, -24, 0, 17)
		bDetail.Font = Enum.Font.GothamMedium
		bDetail.TextSize = 12
		bDetail.TextColor3 = COLOR_TEXT_WHITE
		bDetail.TextXAlignment = Enum.TextXAlignment.Center
		bDetail.Text = ""
		bDetail.Parent = banner

		-- Barrage (Red Zone) warning pill
		ui.barragePill, ui.barrageStroke, ui.barrageLabel = createTopPill(gui, "BarrageAlertPill", 102, 340, 26, COLOR_ZONE_DANGER)
		ui.barragePill.BackgroundColor3 = Color3.fromRGB(36, 14, 14)

		-- Enemy Recall Tower alert pill
		ui.recallPill, ui.recallStroke, ui.recallLabel = createTopPill(gui, "RecallAlertPill", 134, 360, 26, COLOR_RECALL_ALERT)
		ui.recallPill.BackgroundColor3 = Color3.fromRGB(24, 14, 24)

		local edgeL = Instance.new("Frame")
		edgeL.Name = "AimEdgeLeft"
		edgeL.AnchorPoint = Vector2.new(0, 0.5)
		edgeL.Position = UDim2.new(0, 0, 0.5, 0)
		edgeL.Size = UDim2.new(0, 5, 0.55, 0)
		edgeL.BackgroundColor3 = COLOR_AIMED
		edgeL.BackgroundTransparency = 0.45
		edgeL.BorderSizePixel = 0
		edgeL.Visible = false
		edgeL.Active = false
		edgeL.Parent = gui

		local edgeR = Instance.new("Frame")
		edgeR.Name = "AimEdgeRight"
		edgeR.AnchorPoint = Vector2.new(1, 0.5)
		edgeR.Position = UDim2.new(1, 0, 0.5, 0)
		edgeR.Size = UDim2.new(0, 5, 0.55, 0)
		edgeR.BackgroundColor3 = COLOR_AIMED
		edgeR.BackgroundTransparency = 0.45
		edgeR.BorderSizePixel = 0
		edgeR.Visible = false
		edgeR.Active = false
		edgeR.Parent = gui

		pcall(protectGui, gui)
		gui.Parent = parent

		hudGui = gui
		ui.aimBanner = banner
		ui.aimBannerStroke = bStroke
		ui.aimBannerTitle = bTitle
		ui.aimBannerDetail = bDetail
		ui.aimEdgeLeft = edgeL
		ui.aimEdgeRight = edgeR
		return gui
	end

	local function getOrCreateArrow(gui, index)
		local entry = arrowPool[index]
		if entry and entry.root and entry.root.Parent == gui then
			return entry
		end

		local root = Instance.new("Frame")
		root.Name = "ThreatArrow_" .. tostring(index)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Size = UDim2.fromOffset(22, 22)
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Visible = false
		root.Active = false
		root.Parent = gui

		local leftLeg = Instance.new("Frame")
		leftLeg.Name = "LeftLeg"
		leftLeg.AnchorPoint = Vector2.new(0.5, 0.5)
		leftLeg.Position = UDim2.new(0.5, -4, 0.5, 0)
		leftLeg.Size = UDim2.fromOffset(3, 12)
		leftLeg.Rotation = 35
		leftLeg.BackgroundColor3 = COLOR_PLAYER
		leftLeg.BorderSizePixel = 0
		leftLeg.Active = false
		leftLeg.Parent = root

		local rightLeg = Instance.new("Frame")
		rightLeg.Name = "RightLeg"
		rightLeg.AnchorPoint = Vector2.new(0.5, 0.5)
		rightLeg.Position = UDim2.new(0.5, 4, 0.5, 0)
		rightLeg.Size = UDim2.fromOffset(3, 12)
		rightLeg.Rotation = -35
		rightLeg.BackgroundColor3 = COLOR_PLAYER
		rightLeg.BorderSizePixel = 0
		rightLeg.Active = false
		rightLeg.Parent = root

		local c1 = Instance.new("UICorner")
		c1.CornerRadius = UDim.new(1, 0)
		c1.Parent = leftLeg
		local c2 = Instance.new("UICorner")
		c2.CornerRadius = UDim.new(1, 0)
		c2.Parent = rightLeg

		local s1 = Instance.new("UIStroke")
		s1.Color = COLOR_STROKE_DARK
		s1.Thickness = 1
		s1.Transparency = 0.25
		s1.Parent = leftLeg
		local s2 = Instance.new("UIStroke")
		s2.Color = COLOR_STROKE_DARK
		s2.Thickness = 1
		s2.Transparency = 0.25
		s2.Parent = rightLeg

		local distLbl = Instance.new("TextLabel")
		distLbl.Name = "Dist"
		distLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		distLbl.Position = UDim2.fromOffset(0, 0)
		distLbl.Size = UDim2.fromOffset(44, 14)
		distLbl.BackgroundTransparency = 1
		distLbl.Font = Enum.Font.GothamBold
		distLbl.TextSize = 10
		distLbl.TextColor3 = COLOR_TEXT_WHITE
		distLbl.TextStrokeColor3 = COLOR_STROKE_DARK
		distLbl.TextStrokeTransparency = 0.25
		distLbl.Visible = false
		distLbl.Active = false
		distLbl.Parent = gui

		entry = {
			root = root,
			leftLeg = leftLeg,
			rightLeg = rightLeg,
			distLbl = distLbl,
		}
		arrowPool[index] = entry
		return entry
	end

	local function getOrCreateInfoTag(gui, index)
		local entry = infoTagPool[index]
		if entry and entry.root and entry.root.Parent == gui then
			return entry
		end

		local root = Instance.new("Frame")
		root.Name = "EnemyInfoTag_" .. tostring(index)
		root.AnchorPoint = Vector2.new(0.5, 1)
		root.Size = UDim2.fromOffset(154, 38)
		root.BackgroundColor3 = COLOR_BG_DARK
		root.BackgroundTransparency = 0.32
		root.BorderSizePixel = 0
		root.Visible = false
		root.Active = false
		root.Parent = gui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 5)
		corner.Parent = root

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(45, 52, 68)
		stroke.Thickness = 1
		stroke.Transparency = 0.25
		stroke.Parent = root

		local topLbl = Instance.new("TextLabel")
		topLbl.Name = "Top"
		topLbl.BackgroundTransparency = 1
		topLbl.Position = UDim2.fromOffset(5, 2)
		topLbl.Size = UDim2.new(1, -10, 0, 13)
		topLbl.Font = Enum.Font.GothamBold
		topLbl.TextSize = 10
		topLbl.TextColor3 = COLOR_TEXT_WHITE
		topLbl.TextStrokeColor3 = COLOR_STROKE_DARK
		topLbl.TextStrokeTransparency = 0.4
		topLbl.TextTruncate = Enum.TextTruncate.AtEnd
		topLbl.TextXAlignment = Enum.TextXAlignment.Left
		topLbl.Parent = root

		local hpBg = Instance.new("Frame")
		hpBg.Name = "HpBg"
		hpBg.Position = UDim2.fromOffset(5, 16)
		hpBg.Size = UDim2.new(1, -10, 0, 5)
		hpBg.BackgroundColor3 = Color3.fromRGB(32, 36, 46)
		hpBg.BorderSizePixel = 0
		hpBg.Parent = root

		local hpBgCorner = Instance.new("UICorner")
		hpBgCorner.CornerRadius = UDim.new(0, 2)
		hpBgCorner.Parent = hpBg

		local hpFill = Instance.new("Frame")
		hpFill.Name = "Fill"
		hpFill.Size = UDim2.fromScale(1, 1)
		hpFill.BackgroundColor3 = COLOR_HP_HIGH
		hpFill.BorderSizePixel = 0
		hpFill.Parent = hpBg

		local hpFillCorner = Instance.new("UICorner")
		hpFillCorner.CornerRadius = UDim.new(0, 2)
		hpFillCorner.Parent = hpFill

		local bottomLeft = Instance.new("TextLabel")
		bottomLeft.Name = "Weapon"
		bottomLeft.BackgroundTransparency = 1
		bottomLeft.Position = UDim2.fromOffset(5, 23)
		bottomLeft.Size = UDim2.new(0.62, -5, 0, 13)
		bottomLeft.Font = Enum.Font.GothamMedium
		bottomLeft.TextSize = 10
		bottomLeft.TextColor3 = COLOR_TEXT_MUTED
		bottomLeft.TextTruncate = Enum.TextTruncate.AtEnd
		bottomLeft.TextXAlignment = Enum.TextXAlignment.Left
		bottomLeft.Parent = root

		local bottomRight = Instance.new("TextLabel")
		bottomRight.Name = "Gear"
		bottomRight.BackgroundTransparency = 1
		bottomRight.Position = UDim2.new(0.62, 0, 0, 23)
		bottomRight.Size = UDim2.new(0.38, -5, 0, 13)
		bottomRight.Font = Enum.Font.GothamBold
		bottomRight.TextSize = 10
		bottomRight.TextColor3 = TIER_COLORS[2]
		bottomRight.TextXAlignment = Enum.TextXAlignment.Right
		bottomRight.Parent = root

		entry = {
			root = root,
			stroke = stroke,
			topLbl = topLbl,
			hpFill = hpFill,
			weaponLbl = bottomLeft,
			gearLbl = bottomRight,
		}
		infoTagPool[index] = entry
		return entry
	end

	local function getOrCreateGrenadeMarker(gui, index)
		local entry = grenadePool[index]
		if entry and entry.root and entry.root.Parent == gui then
			return entry
		end

		local root = Instance.new("Frame")
		root.Name = "GrenadeWarn_" .. tostring(index)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Size = UDim2.fromOffset(114, 28)
		root.BackgroundColor3 = Color3.fromRGB(28, 14, 16)
		root.BackgroundTransparency = 0.16
		root.BorderSizePixel = 0
		root.Visible = false
		root.Active = false
		root.Parent = gui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = root

		local stroke = Instance.new("UIStroke")
		stroke.Color = THROWABLE_DEFAULTS.Frag.color
		stroke.Thickness = 1.6
		stroke.Parent = root

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromOffset(4, 2)
		lbl.Size = UDim2.new(1, -8, 0, 16)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextColor3 = COLOR_TEXT_WHITE
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.Parent = root

		local barBg = Instance.new("Frame")
		barBg.Name = "FuseBg"
		barBg.Position = UDim2.fromOffset(6, 20)
		barBg.Size = UDim2.new(1, -12, 0, 4)
		barBg.BackgroundColor3 = Color3.fromRGB(40, 26, 28)
		barBg.BorderSizePixel = 0
		barBg.Parent = root

		local barFill = Instance.new("Frame")
		barFill.Name = "FuseFill"
		barFill.Size = UDim2.fromScale(1, 1)
		barFill.BackgroundColor3 = THROWABLE_DEFAULTS.Frag.color
		barFill.BorderSizePixel = 0
		barFill.Parent = barBg

		entry = {
			root = root,
			stroke = stroke,
			lbl = lbl,
			barBg = barBg,
			barFill = barFill,
		}
		grenadePool[index] = entry
		return entry
	end

	local function hideAllVisuals()
		if ui.aimBanner then
			ui.aimBanner.Visible = false
		end
		if ui.aimEdgeLeft then
			ui.aimEdgeLeft.Visible = false
		end
		if ui.aimEdgeRight then
			ui.aimEdgeRight.Visible = false
		end
		if ui.zonePill then
			ui.zonePill.Visible = false
		end
		if ui.barragePill then
			ui.barragePill.Visible = false
		end
		if ui.recallPill then
			ui.recallPill.Visible = false
		end
		for i = 1, #arrowPool do
			local e = arrowPool[i]
			if e then
				e.root.Visible = false
				e.distLbl.Visible = false
			end
		end
		for i = 1, #infoTagPool do
			local e = infoTagPool[i]
			if e then
				e.root.Visible = false
			end
		end
		for i = 1, #grenadePool do
			local e = grenadePool[i]
			if e then
				e.root.Visible = false
			end
		end
	end

	local function playAlertPing(now, pitch)
		if (now - lastAlertSoundAt) < 1.8 then
			return
		end
		lastAlertSoundAt = now
		pcall(function()
			if not (alertSoundObj and alertSoundObj.Parent) then
				alertSoundObj = Instance.new("Sound")
				alertSoundObj.Name = "SempatAimWarnPing"
				alertSoundObj.SoundId = "rbxassetid://6026984224"
				alertSoundObj.Volume = 0.45
				alertSoundObj.Parent = SoundService
			end
			alertSoundObj.PlaybackSpeed = pitch or 1.25
			alertSoundObj:Play()
		end)
	end

	-- ====================================================================
	--                  SUB-RENDERERS (KEPT MODULAR)
	-- ====================================================================
	local function renderZoneAndBarrageHud(localPos, now)
		if config.zoneHudEnabled ~= true then
			ui.zonePill.Visible = false
			ui.barragePill.Visible = false
			return
		end

		local matchInfo = ReplicatedStorage:FindFirstChild("MatchInfo")
		if not matchInfo then
			ui.zonePill.Visible = false
			ui.barragePill.Visible = false
			return
		end

		probeGameConfigs()
		local serverNow = Workspace:GetServerTimeNow()

		local zState, zTimer = "None", 0
		local curR = -1
		local distOutside = -math.huge
		local distToNext = 0
		local bCx, bCz, bR, bEnd = 0, 0, -1, 0

		if zoneMathMod then
			local okS, st, tm = pcall(zoneMathMod.state, matchInfo, serverNow)
			if okS and type(st) == "string" then
				zState = st
				zTimer = tonumber(tm) or 0
			end
			local okC, _, _, r = pcall(zoneMathMod.current, matchInfo, serverNow)
			if okC and type(r) == "number" then
				curR = r
			end
			if localPos and curR >= 0 then
				local okO, dOut = pcall(zoneMathMod.distanceOutside, matchInfo, localPos, serverNow)
				if okO and type(dOut) == "number" then
					distOutside = dOut
				end
				local okN, dNext = pcall(zoneMathMod.distanceToNext, matchInfo, localPos)
				if okN and type(dNext) == "number" then
					distToNext = dNext
				end
			end
			local okB, bx, bz, br, be = pcall(zoneMathMod.barrage, matchInfo, serverNow)
			if okB and type(br) == "number" then
				bCx, bCz, bR, bEnd = bx or 0, bz or 0, br, be or 0
			end
		end

		if curR >= 0 and zState ~= "None" then
			local phase = tonumber(matchInfo:GetAttribute("ZonePhase")) or 0
			local dps = tonumber(matchInfo:GetAttribute("ZoneDps")) or 0
			local stateLabel = zState == "Shrinking" and "SHRINKING"
				or (zState == "Waiting" and "WAIT" or "STATIC")

			local posStatus
			local accent
			if distOutside > 0 then
				local outMeters = math.floor(distOutside * METERS_PER_STUD + 0.5)
				posStatus = string.format("⚠ OUTSIDE %dm (%.1f DPS)", outMeters, dps)
				accent = COLOR_ZONE_DANGER
			elseif distToNext > 1 then
				local nextMeters = math.floor(distToNext * METERS_PER_STUD + 0.5)
				posStatus = string.format("%dm to Next Safe", nextMeters)
				accent = zState == "Shrinking" and COLOR_ZONE_WARN or COLOR_ZONE_SAFE
			else
				posStatus = "IN SAFE ZONE"
				accent = COLOR_HP_HIGH
			end

			ui.zoneLabel.Text = string.format("ZONE P%d · %s %s · %s", phase, stateLabel, formatTimer(zTimer), posStatus)
			ui.zoneLabel.TextColor3 = distOutside > 0 and COLOR_ZONE_DANGER or COLOR_TEXT_WHITE
			ui.zoneStroke.Color = accent
			ui.zoneStroke.Transparency = distOutside > 0 and (0.05 + (0.5 + 0.5 * math.sin(now * 10)) * 0.45) or 0.25
			ui.zonePill.Visible = true
		else
			ui.zonePill.Visible = false
		end

		-- Red Zone / Barrage proximity warning
		if bR > 0 and localPos then
			local dx = localPos.X - bCx
			local dz = localPos.Z - bCz
			local distFromCenter = math.sqrt(dx * dx + dz * dz)
			local margin = bR - distFromCenter
			if margin > -90 then
				local remSec = math.max(0, math.ceil(bEnd - serverNow))
				local pulse = 0.5 + 0.5 * math.sin(now * 14)
				if margin > 0 then
					local runMeters = math.floor(margin * METERS_PER_STUD + 0.5)
					ui.barrageLabel.Text = string.format("⚠ INSIDE RED ZONE · %ds · RUN %dm OUT", remSec, runMeters)
					ui.barrageLabel.TextColor3 = Color3.fromRGB(255, 110, 96)
					ui.barrageStroke.Color = COLOR_ZONE_DANGER
					ui.barrageStroke.Transparency = 0.05 + pulse * 0.45
				else
					local edgeMeters = math.floor((-margin) * METERS_PER_STUD + 0.5)
					ui.barrageLabel.Text = string.format("⚠ RED ZONE NEARBY · %dm AWAY · %ds", edgeMeters, remSec)
					ui.barrageLabel.TextColor3 = COLOR_ZONE_WARN
					ui.barrageStroke.Color = COLOR_ZONE_WARN
					ui.barrageStroke.Transparency = 0.2
				end
				ui.barragePill.Visible = true
			else
				ui.barragePill.Visible = false
			end
		else
			ui.barragePill.Visible = false
		end
	end

	local function renderEnemyRecallAlert(localChar, localPos, now)
		if config.recallAlertEnabled ~= true then
			ui.recallPill.Visible = false
			alertedRecallKey = nil
			return
		end

		local recallFolder = Workspace:FindFirstChild("Recall")
		if not recallFolder then
			ui.recallPill.Visible = false
			alertedRecallKey = nil
			return
		end

		local bestAlert = nil
		local bestDist = math.huge
		for _, tower in ipairs(recallFolder:GetChildren()) do
			if tower:IsA("Model") and tower:GetAttribute("State") == "InUse" then
				local user = tower:GetAttribute("User")
				if not isTeammateByName(localChar, user) then
					local tx = tonumber(tower:GetAttribute("LandX"))
					local tz = tonumber(tower:GetAttribute("LandZ"))
					local towerPos = nil
					local okP, piv = pcall(function()
						return tower:GetPivot().Position
					end)
					if okP and typeof(piv) == "Vector3" then
						towerPos = piv
					elseif tx and tz then
						towerPos = Vector3.new(tx, localPos and localPos.Y or 40, tz)
					end
					if towerPos then
						local dist = localPos and (towerPos - localPos).Magnitude or 0
						if dist < bestDist then
							bestDist = dist
							bestAlert = {
								id = tower:GetAttribute("TowerId") or tower.Name,
								user = (type(user) == "string" and user ~= "") and user or "Enemy",
								pos = towerPos,
								dist = dist,
								untilT = tonumber(tower:GetAttribute("StateUntil")) or 0,
							}
						end
					end
				end
			end
		end

		if bestAlert then
			local dir = localPos and worldBearingCardinal(localPos, bestAlert.pos) or ""
			local distM = math.floor(bestAlert.dist * METERS_PER_STUD + 0.5)
			local pulse = 0.5 + 0.5 * math.sin(now * 10)
			ui.recallLabel.Text = string.format(
				"◈ ENEMY RECALLING: %s · %dm %s",
				bestAlert.user,
				distM,
				dir
			)
			ui.recallLabel.TextColor3 = Color3.fromRGB(255, 130, 145)
			ui.recallStroke.Color = COLOR_RECALL_ALERT
			ui.recallStroke.Transparency = 0.05 + pulse * 0.45
			ui.recallPill.Visible = true

			local key = tostring(bestAlert.id) .. "|" .. tostring(bestAlert.user)
			if alertedRecallKey ~= key then
				alertedRecallKey = key
				if config.aimWarnSound ~= false then
					playAlertPing(now, 0.95)
				end
			end
		else
			ui.recallPill.Visible = false
			alertedRecallKey = nil
		end
	end

	local function renderGrenadeMarkers(gui, camera, camCF, camPos, vp, cx, cy, localEyePos, now)
		local grenadeCount = 0
		local activeGrenadeModels = {}
		if config.grenadeEnabled == true then
			ensureProjectileWatchers()
			local includeSmoke = config.grenadeIncludeSmoke == true
			local maxGrenadeDist = math.clamp(tonumber(config.grenadeMaxDist) or 220, 40, 800)
			local ringRadius = math.clamp(tonumber(config.arrowsRadius) or 160, 80, 300) + 28

			local liveList = {}
			for model, rec in pairs(projectiles) do
				if not (model and model.Parent) then
					untrackProjectile(model)
				elseif includeSmoke or rec.kind ~= "Smoke" then
					local part = rec.part
					if not (part and part.Parent) then
						part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
						rec.part = part
					end
					if part and part:IsA("BasePart") then
						local pos = part.Position
						local dist = (pos - localEyePos).Magnitude
						if dist <= maxGrenadeDist then
							table.insert(liveList, {
								rec = rec,
								model = model,
								pos = pos,
								dist = dist,
							})
						end
					end
				end
			end

			table.sort(liveList, function(a, b)
				return a.dist < b.dist
			end)

			grenadeCount = math.min(#liveList, MAX_GRENADE_MARKERS)
			for i = 1, grenadeCount do
				local item = liveList[i]
				local rec = item.rec
				local spec = rec.spec
				local entry = getOrCreateGrenadeMarker(gui, i)
				local isLethal = spec.dangerous and item.dist <= spec.lethalRadius
				local isDanger = spec.dangerous and item.dist <= spec.warnRadius

				local elapsed = math.max(0, now - rec.spawnedAt)
				local fuse = rec.fuse > 0 and rec.fuse or 5
				local remaining = math.max(0, fuse - elapsed)
				local showFuse = (rec.kind == "Frag" or rec.kind == "Stun")

				local sp = camera:WorldToViewportPoint(item.pos + Vector3.new(0, 0.8, 0))
				local onScreen = sp.Z > 0
					and sp.X >= 30 and sp.X <= vp.X - 30
					and sp.Y >= 30 and sp.Y <= vp.Y - 30

				if onScreen then
					entry.root.Position = UDim2.fromOffset(sp.X, sp.Y - 14)
				else
					local rel = camCF:VectorToObjectSpace(item.pos - camPos)
					local ang = math.atan2(rel.X, -rel.Z)
					local gx = math.clamp(cx + math.sin(ang) * ringRadius, 68, vp.X - 68)
					local gy = math.clamp(cy - math.cos(ang) * ringRadius, 40, vp.Y - 40)
					entry.root.Position = UDim2.fromOffset(gx, gy)
				end

				local col = isLethal and spec.lethalColor or spec.color
				local pulse = isLethal and (0.5 + 0.5 * math.sin(now * 16)) or 0
				entry.stroke.Color = col
				entry.stroke.Thickness = isLethal and 2.2 or 1.4
				entry.stroke.Transparency = isLethal and (pulse * 0.45) or 0.1
				entry.lbl.TextColor3 = isDanger and col or COLOR_TEXT_WHITE

				local prefix = isLethal and "⚠ " or ""
				if showFuse then
					entry.lbl.Text = string.format("%s%s %.1fs · %d st", prefix, spec.label, remaining, math.floor(item.dist + 0.5))
					entry.barBg.Visible = true
					entry.barFill.Size = UDim2.fromScale(math.clamp(remaining / fuse, 0, 1), 1)
					entry.barFill.BackgroundColor3 = col
				else
					entry.lbl.Text = string.format("%s%s · %d st", prefix, spec.label, math.floor(item.dist + 0.5))
					entry.barBg.Visible = false
				end

				entry.root.Visible = true
				if config.grenadeHighlight == true then
					activeGrenadeModels[item.model] = col
				end
			end
		end
		for i = grenadeCount + 1, #grenadePool do
			local e = grenadePool[i]
			if e then
				e.root.Visible = false
			end
		end

		for model, hl in pairs(grenadeHighlights) do
			if not activeGrenadeModels[model] or not (model and model.Parent) then
				grenadeHighlights[model] = nil
				pcall(function()
					hl:Destroy()
				end)
			end
		end
		for model, col in pairs(activeGrenadeModels) do
			if not grenadeHighlights[model] and model and model.Parent then
				local okHl, hl = pcall(function()
					local h = Instance.new("Highlight")
					h.Name = GRENADE_HL_NAME
					h.Adornee = model
					h.FillColor = col
					h.OutlineColor = Color3.fromRGB(255, 255, 255)
					h.FillTransparency = 0.35
					h.OutlineTransparency = 0
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = model
					return h
				end)
				if okHl and hl then
					grenadeHighlights[model] = hl
				end
			end
		end
	end

	-- ====================================================================
	--                         PER-FRAME RENDER STEP
	-- ====================================================================
	local function stepHud()
		if not anyFeatureEnabled() then
			if hudGui and hudGui.Parent then
				hudGui.Enabled = false
			end
			clearGrenadeHighlights()
			return
		end

		local camera = Workspace.CurrentCamera
		if not camera then
			hideAllVisuals()
			return
		end

		local gui = ensureHudGui()
		if not gui then
			return
		end
		gui.Enabled = true

		local now = os.clock()
		local camCF = camera.CFrame
		local camPos = camCF.Position
		local vp = camera.ViewportSize
		local cx = vp.X * 0.5
		local cy = vp.Y * 0.5

		local localChar = resolveLocalCharacter()
		local localAlive = false
		local localEyePos = camPos
		local localRootPos = nil
		if localChar and localChar.Parent and localChar:GetAttribute("Eliminated") ~= true then
			local hum = localChar:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				localAlive = true
				local head = localChar:FindFirstChild("Head")
				local root = localChar:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					localRootPos = root.Position
				end
				if head and head:IsA("BasePart") then
					localEyePos = head.Position
				elseif localRootPos then
					localEyePos = localRootPos + Vector3.new(0, 1.5, 0)
				end
			end
		end

		-- Top tactical widgets: Zone/Barrage & Enemy Recall Alert
		renderZoneAndBarrageHud(localRootPos or camPos, now)
		renderEnemyRecallAlert(localChar, localRootPos or camPos, now)

		local needEnemies = (config.aimWarnEnabled == true)
			or (config.arrowsEnabled == true)
			or (config.infoTagsEnabled == true)

		local aimedSet = {}
		local aimWarnBest = nil
		local aimWarnCount = 0
		local arrowList = {}
		local infoTagList = {}

		if needEnemies then
			local candidates, count = collectEnemyCandidates(localChar)
			local baseLen = nil
			local aimWarnCos = math.cos(math.rad(math.clamp(tonumber(config.aimWarnAngle) or 12, 2, 35)))
			local aimWarnRange = math.clamp(tonumber(config.aimWarnRange) or 550, 50, 2000)
			local arrowsMaxDist = math.clamp(tonumber(config.arrowsMaxDist) or 450, 50, 2000)
			local infoMaxDist = math.clamp(tonumber(config.infoTagsMaxDist) or 800, 50, 2500)
			local includeBots = config.includeBots == true

			for i = 1, count do
				local enemy = candidates[i]
				local isBot = (enemy:GetAttribute("IsBot") == true)
					and (Players:GetPlayerFromCharacter(enemy) == nil)
				if includeBots or not isBot then
					local root = enemy:FindFirstChild("HumanoidRootPart")
						or enemy.PrimaryPart
						or enemy:FindFirstChild("Torso")
						or enemy:FindFirstChild("Head")
					if root and root:IsA("BasePart") then
						local head = enemy:FindFirstChild("Head")
						local headPos = (head and head:IsA("BasePart")) and head.Position or (root.Position + Vector3.new(0, 1.8, 0))
						local dist = (headPos - camPos).Magnitude
						local knocked = enemy:GetAttribute("Knocked") == true

						-- 1. Enemy Aiming-at-You detection
						if config.aimWarnEnabled == true and localAlive and not knocked and dist > 2 and dist <= aimWarnRange then
							local equipped = enemy:GetAttribute("Equipped")
							local equippedSlot = enemy:GetAttribute("EquippedSlot")
							local hasThreatWeapon = true
							if config.aimWarnWeaponOnly ~= false then
								hasThreatWeapon = (type(equipped) == "string" and equipped ~= "" and equippedSlot ~= "Melee")
							end
							if hasThreatWeapon then
								local toLocal = localEyePos - headPos
								local toLocalDist = toLocal.Magnitude
								if toLocalDist > 1 then
									local aimDir = getEnemyAimDirection(enemy, root)
									local dot = aimDir:Dot(toLocal / toLocalDist)
									if dot >= aimWarnCos then
										local isClear = true
										if config.aimWarnWallCheck ~= false then
											if not baseLen then
												baseLen = buildFrameBaseIgnore(camera, localChar)
											end
											isClear = checkLineOfSightCached(localEyePos, headPos, enemy, baseLen, now)
										end
										if isClear then
											aimedSet[enemy] = true
											aimWarnCount = aimWarnCount + 1
											if not aimWarnBest or dist < aimWarnBest.dist then
												aimWarnBest = {
													model = enemy,
													dist = dist,
													name = getEnemyDisplayName(enemy),
													weapon = getWeaponDisplayName(equipped),
													isBot = isBot,
												}
											end
										end
									end
								end
							end
						end

						local sp = camera:WorldToViewportPoint(headPos + Vector3.new(0, 1.35, 0))
						local onScreen = sp.Z > 0
							and sp.X >= 0 and sp.X <= vp.X
							and sp.Y >= 0 and sp.Y <= vp.Y

						-- 2. Off-Screen Threat Arrows
						if config.arrowsEnabled == true and dist <= arrowsMaxDist then
							local offscreenOnly = config.arrowsOffscreenOnly ~= false
							if (not offscreenOnly) or (not onScreen) then
								local rel = camCF:VectorToObjectSpace(root.Position - camPos)
								local yawAngle = math.atan2(rel.X, -rel.Z)
								table.insert(arrowList, {
									angle = yawAngle,
									dist = dist,
									isBot = isBot,
									knocked = knocked,
									aiming = aimedSet[enemy] == true,
								})
							end
						end

						-- 3. Enemy Info Tags
						if config.infoTagsEnabled == true and dist <= infoMaxDist and sp.Z > 0
							and sp.X >= -80 and sp.X <= vp.X + 80
							and sp.Y >= -40 and sp.Y <= vp.Y + 40
						then
							local hum = enemy:FindFirstChildOfClass("Humanoid")
							if hum then
								table.insert(infoTagList, {
									model = enemy,
									hum = hum,
									sx = sp.X,
									sy = sp.Y,
									dist = dist,
									isBot = isBot,
									knocked = knocked,
									aiming = aimedSet[enemy] == true,
								})
							end
						end
					end
				end
			end
		end

		-- Render 1: Aiming-at-You Warning Banner
		if config.aimWarnEnabled == true and aimWarnBest then
			local pulse = 0.5 + 0.5 * math.sin(now * 10)
			ui.aimBanner.Visible = true
			ui.aimBannerStroke.Transparency = 0.05 + pulse * 0.45
			ui.aimBannerTitle.Text = aimWarnCount > 1
				and string.format("⚠ %d ENEMIES AIMING AT YOU", aimWarnCount)
				or "⚠ ENEMY AIMING AT YOU"

			local prefix = aimWarnBest.isBot and "[BOT] " or ""
			local wepSuffix = aimWarnBest.weapon and (" · " .. aimWarnBest.weapon) or ""
			ui.aimBannerDetail.Text = string.format(
				"%s%s  [%d st]%s",
				prefix,
				aimWarnBest.name,
				math.floor(aimWarnBest.dist + 0.5),
				wepSuffix
			)

			ui.aimEdgeLeft.Visible = true
			ui.aimEdgeRight.Visible = true
			local edgeTrans = 0.35 + pulse * 0.45
			ui.aimEdgeLeft.BackgroundTransparency = edgeTrans
			ui.aimEdgeRight.BackgroundTransparency = edgeTrans
			if config.aimWarnSound == true then
				playAlertPing(now, 1.25)
			end
		else
			ui.aimBanner.Visible = false
			ui.aimEdgeLeft.Visible = false
			ui.aimEdgeRight.Visible = false
		end

		-- Render 2: Off-Screen Threat Arrows
		local arrowCount = 0
		if config.arrowsEnabled == true and #arrowList > 0 then
			if #arrowList > MAX_ARROWS then
				table.sort(arrowList, function(a, b)
					if a.aiming ~= b.aiming then
						return a.aiming
					end
					return a.dist < b.dist
				end)
			end
			local ringRadius = math.clamp(tonumber(config.arrowsRadius) or 160, 60, 340)
			local showArrowDist = config.arrowsShowDistance ~= false
			local maxDist = math.clamp(tonumber(config.arrowsMaxDist) or 450, 50, 2000)

			arrowCount = math.min(#arrowList, MAX_ARROWS)
			for i = 1, arrowCount do
				local item = arrowList[i]
				local entry = getOrCreateArrow(gui, i)
				local sinA = math.sin(item.angle)
				local cosA = math.cos(item.angle)

				entry.root.Position = UDim2.fromOffset(cx + sinA * ringRadius, cy - cosA * ringRadius)
				entry.root.Rotation = math.deg(item.angle)

				local col = item.aiming and COLOR_AIMED
					or (item.knocked and COLOR_MUTED_TARGET
					or (item.isBot and COLOR_BOT
					or (item.dist <= 90 and COLOR_PLAYER_CLOSE or COLOR_PLAYER)))

				local alpha = math.clamp(1 - (item.dist / maxDist) * 0.65, 0.25, 1)
				local trans = item.aiming and 0 or (1 - alpha)
				entry.leftLeg.BackgroundColor3 = col
				entry.rightLeg.BackgroundColor3 = col
				entry.leftLeg.BackgroundTransparency = trans
				entry.rightLeg.BackgroundTransparency = trans
				entry.root.Visible = true

				if showArrowDist and item.dist <= 300 then
					entry.distLbl.Position = UDim2.fromOffset(cx + sinA * (ringRadius + 20), cy - cosA * (ringRadius + 20))
					entry.distLbl.Text = string.format("%dm", math.floor(item.dist * METERS_PER_STUD + 0.5))
					entry.distLbl.TextColor3 = col
					entry.distLbl.TextTransparency = trans
					entry.distLbl.Visible = true
				else
					entry.distLbl.Visible = false
				end
			end
		end
		for i = arrowCount + 1, #arrowPool do
			local e = arrowPool[i]
			if e then
				e.root.Visible = false
				e.distLbl.Visible = false
			end
		end

		-- Render 3: Enemy Info Tags (with Crown win-streak badge)
		local tagCount = 0
		if config.infoTagsEnabled == true and #infoTagList > 0 then
			if #infoTagList > MAX_INFO_TAGS then
				table.sort(infoTagList, function(a, b)
					return a.dist < b.dist
				end)
			end
			local showWeapon = config.infoTagsWeapon ~= false
			local showGear = config.infoTagsGear ~= false
			local showDist = config.infoTagsDistance ~= false
			local showCrown = config.infoTagsCrown ~= false

			tagCount = math.min(#infoTagList, MAX_INFO_TAGS)
			for i = 1, tagCount do
				local item = infoTagList[i]
				local entry = getOrCreateInfoTag(gui, i)
				local enemy = item.model
				local hum = item.hum

				entry.root.Position = UDim2.fromOffset(item.sx, item.sy - 6)

				local crownStreak, crownColor = 0, nil
				if showCrown and not item.isBot then
					crownStreak, crownColor = getCrownStreakForCharacter(enemy)
				end

				local name = getEnemyDisplayName(enemy)
				if item.isBot then
					name = "[B] " .. name
				elseif crownStreak >= 1 then
					name = string.format("★%d %s", crownStreak, name)
				end

				local statusTag = ""
				if item.knocked then
					statusTag = " [KNOCK]"
				elseif enemy:GetAttribute("Reviving") == true then
					statusTag = " [REV]"
				elseif type(enemy:GetAttribute("UsingItem")) == "string" then
					statusTag = " [HEAL]"
				elseif enemy:GetAttribute("Reloading") == true then
					statusTag = " [RLD]"
				end

				entry.topLbl.Text = showDist
					and string.format("%s%s · %d st", name, statusTag, math.floor(item.dist + 0.5))
					or (name .. statusTag)
				entry.topLbl.TextColor3 = crownColor or COLOR_TEXT_WHITE

				local hpFrac, barColor
				if item.knocked then
					local knockHp = tonumber(enemy:GetAttribute("KnockHP")) or hum.Health
					hpFrac = math.clamp(knockHp / 100, 0, 1)
					barColor = COLOR_KNOCKED
				else
					local maxHp = hum.MaxHealth > 0 and hum.MaxHealth or 100
					hpFrac = math.clamp(hum.Health / maxHp, 0, 1)
					barColor = hpFrac > 0.6 and COLOR_HP_HIGH or (hpFrac > 0.3 and COLOR_HP_MID or COLOR_HP_LOW)
				end
				entry.hpFill.Size = UDim2.fromScale(hpFrac, 1)
				entry.hpFill.BackgroundColor3 = barColor

				if item.aiming then
					entry.stroke.Color = COLOR_AIMED
					entry.stroke.Thickness = 1.6
				elseif crownColor then
					entry.stroke.Color = crownColor
					entry.stroke.Thickness = 1.4
				elseif item.knocked then
					entry.stroke.Color = COLOR_KNOCKED
					entry.stroke.Thickness = 1.2
				elseif item.isBot then
					entry.stroke.Color = COLOR_BOT
					entry.stroke.Thickness = 1
				else
					entry.stroke.Color = Color3.fromRGB(52, 60, 78)
					entry.stroke.Thickness = 1
				end

				if showWeapon then
					entry.weaponLbl.Text = getWeaponDisplayName(enemy:GetAttribute("Equipped")) or "Unarmed"
					entry.weaponLbl.Visible = true
				else
					entry.weaponLbl.Visible = false
				end

				if showGear then
					local hLv, vLv = getEnemyGearCached(enemy, now)
					if hLv > 0 or vLv > 0 then
						local parts = {}
						if hLv > 0 then
							table.insert(parts, "H" .. tostring(hLv))
						end
						if vLv > 0 then
							table.insert(parts, "V" .. tostring(vLv))
						end
						entry.gearLbl.Text = table.concat(parts, " ")
						entry.gearLbl.TextColor3 = TIER_COLORS[math.max(hLv, vLv)] or TIER_COLORS[1]
						entry.gearLbl.Visible = true
					else
						entry.gearLbl.Text = "No Armor"
						entry.gearLbl.TextColor3 = COLOR_TEXT_MUTED
						entry.gearLbl.Visible = true
					end
				else
					entry.gearLbl.Visible = false
				end

				entry.root.Visible = true
			end
		end
		for i = tagCount + 1, #infoTagPool do
			local e = infoTagPool[i]
			if e then
				e.root.Visible = false
			end
		end

		-- Render 4: Live Grenade / Throwable Warning
		renderGrenadeMarkers(gui, camera, camCF, camPos, vp, cx, cy, localEyePos, now)
	end

	local function stopLoop()
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		clearGrenadeHighlights()
		if hudGui then
			pcall(function()
				hudGui:Destroy()
			end)
			hudGui = nil
		end
		for k in pairs(ui) do
			ui[k] = nil
		end
		alertedRecallKey = nil
		table.clear(arrowPool)
		table.clear(infoTagPool)
		table.clear(grenadePool)
	end

	function ctrl.sync()
		if anyFeatureEnabled() then
			if config.grenadeEnabled == true then
				ensureProjectileWatchers()
			end
			if not renderConn then
				renderConn = RunService.RenderStepped:Connect(function()
					pcall(stepHud)
				end)
			end
			pcall(stepHud)
		else
			stopLoop()
		end
	end

	function ctrl.destroy()
		stopLoop()
		if projAddConn then
			projAddConn:Disconnect()
			projAddConn = nil
		end
		if projRemConn then
			projRemConn:Disconnect()
			projRemConn = nil
		end
		if wsAddConn then
			wsAddConn:Disconnect()
			wsAddConn = nil
		end
	end

	return ctrl
end

return {
	create = createController,
}
