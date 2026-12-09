--[[
  ESP line-of-sight visibility and destructible obstacle classification.
  Loaded via functions/load_module.lua ("player/esp_visibility").

  Used by tabs/rayfield/local_player_tab.lua for "ESP Player Border & Visible":
    - Determines whether a target character is visible from Workspace.CurrentCamera.
    - Treats breakable glass and destructible environmental objects as pass-through
      (non-blockers) while solid permanent walls, buildings, and Terrain occlude fill.
    - Reuses per-frame ignore lists and pass-through caches to keep RenderStepped fast.
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local MAX_RAY_HOPS = 12
local DEFAULT_CHECK_INTERVAL = 0.04
local CAMERA_MOVE_INVALIDATE_SQ = 2.25 -- 1.5 studs
local CAMERA_ROT_INVALIDATE_DOT = 0.9975 -- ~4 degrees
local TARGET_MOVE_INVALIDATE_SQ = 2.25 -- 1.5 studs
local VIEWPORT_PADDING_PX = 120
local CLOSE_DISTANCE_SKIP_CULL = 15

local SAMPLE_PART_NAMES = {
	"Head",
	"UpperTorso",
	"Torso",
	"HumanoidRootPart",
	"LeftUpperArm",
	"Left Arm",
	"RightUpperArm",
	"Right Arm",
	"LowerTorso",
}

local COLOR_PRESET_MAP = {
	Green = Color3.fromRGB(16, 197, 80),
	Red = Color3.fromRGB(239, 68, 68),
	Yellow = Color3.fromRGB(250, 204, 21),
	Cyan = Color3.fromRGB(34, 211, 238),
	Blue = Color3.fromRGB(59, 130, 246),
	Orange = Color3.fromRGB(249, 115, 22),
	Purple = Color3.fromRGB(168, 85, 247),
	Pink = Color3.fromRGB(236, 72, 153),
	White = Color3.fromRGB(255, 255, 255),
	Black = Color3.fromRGB(15, 15, 15),
}

local VISIBLE_COLOR_OPTIONS = {
	"Default",
	"Green",
	"Red",
	"Yellow",
	"Cyan",
	"Blue",
	"Orange",
	"Purple",
	"Pink",
	"White",
}

local BORDER_COLOR_OPTIONS = {
	"Default",
	"White",
	"Red",
	"Orange",
	"Yellow",
	"Green",
	"Cyan",
	"Blue",
	"Purple",
	"Pink",
	"Black",
}

local DESTRUCTIBLE_BOOL_ATTRS = {
	"Destructible",
	"Breakable",
	"IsDestructible",
	"IsBreakable",
	"CanBreak",
	"CanDestroy",
	"Destroyable",
	"Glass",
	"VehGlass",
	"BreakableGlass",
	"VehSoft",
	"Penetrable",
	"Wallbangable",
	"PlayerClip",
	"IgnoreBullets",
	"SoftCover",
	"Fragile",
}

local DESTRUCTIBLE_NUM_ATTRS = {
	"Health",
	"MaxHealth",
	"Durability",
	"HP",
	"BreakHealth",
	"DestructibleHealth",
	"StructureHealth",
	"GlassHealth",
}

local DESTRUCTIBLE_BOOL_VALUE_NAMES = {
	Destructible = true,
	Breakable = true,
	CanBreak = true,
	IsDestructible = true,
	IsBreakable = true,
	Glass = true,
}

local DESTRUCTIBLE_NUM_VALUE_NAMES = {
	Health = true,
	MaxHealth = true,
	Durability = true,
	HP = true,
	BreakHealth = true,
}

local DESTRUCTIBLE_KEYWORDS = {
	"destruct",
	"breakable",
	"destroyable",
	"glass",
	"window",
	"windshield",
	"windscreen",
	"shatter",
	"fragile",
	"penetrable",
	"playerclip",
	"stairramp",
	"softcover",
}

local DESTRUCTIBLE_FOLDER_NAMES = {
	destructibles = true,
	destructible = true,
	breakables = true,
	breakable = true,
	glass = true,
	windows = true,
	glasscollision = true,
	glassshards = true,
	debris = true,
	playerclips = true,
	playerclip = true,
}

local COLLISION_GROUP_KEYWORDS = {
	"glass",
	"destruct",
	"breakable",
	"playerclip",
	"debris",
	"window",
	"soft",
}

local GHOST_CHAR_PART_NAMES = {
	HumanoidRootPart = true,
	WallHull = true,
	SpaceRing = true,
}

local function shallowCopyArray(list)
	if type(table.clone) == "function" then
		return table.clone(list)
	end
	local copy = {}
	for i = 1, #list do
		copy[i] = list[i]
	end
	return copy
end

local function containsAnyKeyword(lowerText, keywords)
	if type(lowerText) ~= "string" or lowerText == "" then
		return false
	end
	for i = 1, #keywords do
		if string.find(lowerText, keywords[i], 1, true) then
			return true
		end
	end
	return false
end

local function isMapRootStop(inst)
	if not inst or inst == Workspace then
		return true
	end
	local lower = string.lower(inst.Name)
	return lower == "map" or lower == "maps" or lower == "world" or lower == "environment" or lower == "workspace"
end

local function findCharacterModel(inst)
	local current = inst and inst.Parent
	for _ = 1, 8 do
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

local function hasDestructibleAttributes(inst, checkNumericHealth)
	for i = 1, #DESTRUCTIBLE_BOOL_ATTRS do
		if inst:GetAttribute(DESTRUCTIBLE_BOOL_ATTRS[i]) == true then
			return true
		end
	end
	if checkNumericHealth then
		for i = 1, #DESTRUCTIBLE_NUM_ATTRS do
			local val = inst:GetAttribute(DESTRUCTIBLE_NUM_ATTRS[i])
			if type(val) == "number" and val > 0 then
				return true
			end
		end
	end
	return false
end

local function hasDestructibleTags(inst)
	local ok, tags = pcall(CollectionService.GetTags, CollectionService, inst)
	if not ok or type(tags) ~= "table" then
		return false
	end
	for i = 1, #tags do
		local tag = tags[i]
		if type(tag) == "string" and containsAnyKeyword(string.lower(tag), DESTRUCTIBLE_KEYWORDS) then
			return true
		end
	end
	return false
end

local function hasDestructibleValueChild(inst)
	for _, child in ipairs(inst:GetChildren()) do
		if child:IsA("BoolValue") and DESTRUCTIBLE_BOOL_VALUE_NAMES[child.Name] and child.Value == true then
			return true
		elseif (child:IsA("NumberValue") or child:IsA("IntValue")) and DESTRUCTIBLE_NUM_VALUE_NAMES[child.Name] and child.Value > 0 then
			return true
		end
	end
	return false
end

local function isDestructibleOrPassThrough(hitPart, frameCtx, rayInfo)
	if not (hitPart and hitPart:IsA("BasePart")) or hitPart:IsA("Terrain") then
		return false
	end

	local cache = frameCtx and frameCtx.passThroughCache
	if cache and cache[hitPart] ~= nil then
		return cache[hitPart]
	end

	local result = false

	-- 1. Game-specific pass-through predicate (highest priority).
	local gameFn = frameCtx and frameCtx.gameShouldPassThrough
	if type(gameFn) == "function" then
		local ok, res = pcall(gameFn, hitPart, rayInfo)
		if ok and res == true then
			result = true
		end
	end

	-- 2. Accessories and character models (non-permanent entities never count as solid walls).
	if not result then
		if hitPart:FindFirstAncestorOfClass("Accessory") then
			result = true
		else
			local hitChar = findCharacterModel(hitPart)
			if hitChar then
				local hitHum = hitChar:FindFirstChildOfClass("Humanoid")
				if not hitHum or hitHum.Health <= 0 or hitChar:GetAttribute("Eliminated") == true then
					result = true
				elseif GHOST_CHAR_PART_NAMES[hitPart.Name] or hitPart.Transparency >= 0.98 then
					result = true
				else
					-- Living other players/NPCs are dynamic entities, not permanent environmental geometry.
					result = true
				end
			end
		end
	end

	-- 3. Material & semi-transparent glass/barrier checks.
	--    Note: Transparency >= 0.98 is intentionally NOT blindly ignored because many maps
	--    pair decorative CanCollide=false building meshes with Transparency=1 collision hulls.
	if not result then
		local mat = hitPart.Material
		if mat == Enum.Material.Glass or mat == Enum.Material.ForceField then
			result = true
		else
			local localTrans = 0
			local okLt, lt = pcall(function()
				return hitPart.LocalTransparencyModifier
			end)
			if okLt and type(lt) == "number" then
				localTrans = lt
			end
			local effTrans = math.max(hitPart.Transparency, localTrans)
			if effTrans >= 0.25 and effTrans < 0.98 then
				result = true
			end
		end
	end

	-- 4. CollisionGroup hints.
	if not result then
		local okCg, cg = pcall(function()
			return hitPart.CollisionGroup
		end)
		if okCg and type(cg) == "string" and cg ~= "" and cg ~= "Default" then
			if containsAnyKeyword(string.lower(cg), COLLISION_GROUP_KEYWORDS) then
				result = true
			end
		end
	end

	-- 5. Attributes, CollectionService tags, value children, and naming on part + near ancestors.
	if not result then
		local lowerPartName = string.lower(hitPart.Name)
		if containsAnyKeyword(lowerPartName, DESTRUCTIBLE_KEYWORDS) then
			result = true
		elseif hasDestructibleAttributes(hitPart, true) or hasDestructibleTags(hitPart) or hasDestructibleValueChild(hitPart) then
			result = true
		end
	end

	if not result then
		local ancestor = hitPart.Parent
		for depth = 1, 3 do
			if isMapRootStop(ancestor) then
				break
			end
			local lowerAncName = string.lower(ancestor.Name)
			if DESTRUCTIBLE_FOLDER_NAMES[lowerAncName] then
				result = true
				break
			end
			if depth == 1 and containsAnyKeyword(lowerAncName, DESTRUCTIBLE_KEYWORDS) then
				result = true
				break
			end
			local isContainerModel = ancestor:IsA("Model")
			if hasDestructibleAttributes(ancestor, isContainerModel and depth <= 2) then
				result = true
				break
			end
			if depth <= 2 and hasDestructibleTags(ancestor) then
				result = true
				break
			end
			if isContainerModel and depth == 1 and hasDestructibleValueChild(ancestor) then
				result = true
				break
			end
			ancestor = ancestor.Parent
		end
	end

	if cache then
		cache[hitPart] = result
	end
	return result
end

local function buildFrameContext(localCharacter, visibilityOpts)
	local cam = Workspace.CurrentCamera
	local baseIgnore = {}
	if cam then
		table.insert(baseIgnore, cam)
	end
	if localCharacter and localCharacter.Parent then
		table.insert(baseIgnore, localCharacter)
		local hum = localCharacter:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart then
			local vehicleModel = hum.SeatPart:FindFirstAncestorOfClass("Model")
			if vehicleModel and vehicleModel ~= localCharacter then
				table.insert(baseIgnore, vehicleModel)
			end
		end
	end

	local excludedFolders = visibilityOpts and visibilityOpts.excludedFolders
	if type(excludedFolders) == "table" then
		for i = 1, #excludedFolders do
			local folderName = excludedFolders[i]
			if type(folderName) == "string" then
				local folder = Workspace:FindFirstChild(folderName)
				if folder then
					table.insert(baseIgnore, folder)
				end
			elseif typeof(folderName) == "Instance" then
				table.insert(baseIgnore, folderName)
			end
		end
	end

	local getIgnoreList = visibilityOpts and visibilityOpts.getIgnoreList
	if type(getIgnoreList) == "function" then
		local ok, extra = pcall(getIgnoreList, localCharacter)
		if ok and type(extra) == "table" then
			for i = 1, #extra do
				if typeof(extra[i]) == "Instance" then
					table.insert(baseIgnore, extra[i])
				end
			end
		end
	end

	return {
		camera = cam,
		camPos = cam and cam.CFrame.Position or nil,
		camLook = cam and cam.CFrame.LookVector or nil,
		viewportSize = cam and cam.ViewportSize or nil,
		now = os.clock(),
		baseIgnore = baseIgnore,
		passThroughCache = {},
		gameShouldPassThrough = visibilityOpts and visibilityOpts.shouldPassThrough or nil,
		checkInterval = (visibilityOpts and type(visibilityOpts.checkInterval) == "number" and visibilityOpts.checkInterval >= 0)
			and visibilityOpts.checkInterval or DEFAULT_CHECK_INTERVAL,
	}
end

local function hasClearRay(origin, targetPos, targetCharacter, frameCtx)
	local delta = targetPos - origin
	local totalDist = delta.Magnitude
	if totalDist <= 0.5 then
		return true
	end
	local dir = delta / totalDist

	local ignoreList = shallowCopyArray(frameCtx.baseIgnore)
	table.insert(ignoreList, targetCharacter)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	pcall(function()
		params.RespectCanCollide = true
	end)

	for _ = 1, MAX_RAY_HOPS do
		params.FilterDescendantsInstances = ignoreList
		local result = Workspace:Raycast(origin, delta, params)
		if not result then
			return true
		end
		local hitPart = result.Instance
		if not hitPart or hitPart:IsDescendantOf(targetCharacter) then
			return true
		end
		local remaining = math.max(0, totalDist - result.Distance)
		local rayInfo = {
			hitPos = result.Position,
			hitNormal = result.Normal,
			dir = dir,
			remainingDist = remaining,
			ignoreList = ignoreList,
			targetCharacter = targetCharacter,
		}
		if isDestructibleOrPassThrough(hitPart, frameCtx, rayInfo) then
			table.insert(ignoreList, hitPart)
		else
			return false
		end
	end

	return false
end

local function isTargetOnScreen(cam, viewportSize, rootPos, camPos)
	if not cam or not viewportSize then
		return true
	end
	if (rootPos - camPos).Magnitude <= CLOSE_DISTANCE_SKIP_CULL then
		return true
	end
	local screenPos = cam:WorldToViewportPoint(rootPos)
	if screenPos.Z <= 0 then
		return false
	end
	if screenPos.X < -VIEWPORT_PADDING_PX or screenPos.X > viewportSize.X + VIEWPORT_PADDING_PX then
		return false
	end
	if screenPos.Y < -VIEWPORT_PADDING_PX or screenPos.Y > viewportSize.Y + VIEWPORT_PADDING_PX then
		return false
	end
	return true
end

local function canReuseCachedVisibility(state, frameCtx, rootPos)
	if state.visCachedResult == nil or state.visCacheTime == nil then
		return false
	end
	if (frameCtx.now - state.visCacheTime) >= frameCtx.checkInterval then
		return false
	end
	if state.visLastCamPos then
		local camDelta = frameCtx.camPos - state.visLastCamPos
		if camDelta:Dot(camDelta) > CAMERA_MOVE_INVALIDATE_SQ then
			return false
		end
	end
	if state.visLastCamLook and frameCtx.camLook then
		if frameCtx.camLook:Dot(state.visLastCamLook) < CAMERA_ROT_INVALIDATE_DOT then
			return false
		end
	end
	if state.visLastTargetPos then
		local targetDelta = rootPos - state.visLastTargetPos
		if targetDelta:Dot(targetDelta) > TARGET_MOVE_INVALIDATE_SQ then
			return false
		end
	end
	return true
end

local function isCharacterVisible(state, character, root, frameCtx)
	if not (character and character.Parent and root and root.Parent) then
		return false
	end
	local cam = frameCtx and frameCtx.camera
	local camPos = frameCtx and frameCtx.camPos
	if not cam or not camPos then
		return false
	end

	local rootPos = root.Position
	if state and canReuseCachedVisibility(state, frameCtx, rootPos) then
		return state.visCachedResult
	end

	if not isTargetOnScreen(cam, frameCtx.viewportSize, rootPos, camPos) then
		if state then
			state.visCachedResult = false
			state.visCacheTime = frameCtx.now
			state.visLastCamPos = camPos
			state.visLastCamLook = frameCtx.camLook
			state.visLastTargetPos = rootPos
		end
		return false
	end

	local visible = false
	local winningPartName = nil
	local checkedParts = {}

	-- Test last visible part first to short-circuit in 1 raycast when visible.
	local lastPartName = state and state.visLastPartName
	if type(lastPartName) == "string" then
		local lastPart = character:FindFirstChild(lastPartName)
		if lastPart and lastPart:IsA("BasePart") and lastPart.Parent then
			checkedParts[lastPart] = true
			if hasClearRay(camPos, lastPart.Position, character, frameCtx) then
				visible = true
				winningPartName = lastPartName
			end
		end
	end

	if not visible then
		local testedAny = (next(checkedParts) ~= nil)
		for i = 1, #SAMPLE_PART_NAMES do
			local partName = SAMPLE_PART_NAMES[i]
			local part = character:FindFirstChild(partName)
			if part and part:IsA("BasePart") and part.Parent and not checkedParts[part] then
				checkedParts[part] = true
				testedAny = true
				if hasClearRay(camPos, part.Position, character, frameCtx) then
					visible = true
					winningPartName = partName
					break
				end
			end
		end

		if not visible and not testedAny then
			if hasClearRay(camPos, rootPos, character, frameCtx) then
				visible = true
			elseif root.Size.Y > 1 then
				local upperPos = rootPos + Vector3.new(0, root.Size.Y * 0.35, 0)
				if hasClearRay(camPos, upperPos, character, frameCtx) then
					visible = true
				end
			end
		end
	end

	if state then
		state.visCachedResult = visible
		state.visCacheTime = frameCtx.now
		state.visLastCamPos = camPos
		state.visLastCamLook = frameCtx.camLook
		state.visLastTargetPos = rootPos
		if winningPartName then
			state.visLastPartName = winningPartName
		end
	end

	return visible
end

local function clearVisibilityCache(state)
	if not state then
		return
	end
	state.visCachedResult = nil
	state.visCacheTime = nil
	state.visLastCamPos = nil
	state.visLastCamLook = nil
	state.visLastTargetPos = nil
	state.visLastPartName = nil
end

local function resolveColorPreset(name, fallbackColor)
	if type(name) == "string" and name ~= "Default" then
		local preset = COLOR_PRESET_MAP[name]
		if preset then
			return preset
		end
	end
	return fallbackColor
end

return {
	VISIBLE_COLOR_OPTIONS = VISIBLE_COLOR_OPTIONS,
	BORDER_COLOR_OPTIONS = BORDER_COLOR_OPTIONS,
	COLOR_PRESET_MAP = COLOR_PRESET_MAP,
	resolveColorPreset = resolveColorPreset,
	buildFrameContext = buildFrameContext,
	isDestructibleOrPassThrough = isDestructibleOrPassThrough,
	isCharacterVisible = isCharacterVisible,
	clearVisibilityCache = clearVisibilityCache,
}
