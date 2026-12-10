--[[
  Standalone headless Aimbot for Dropzone (no GUI, no notifications).
  Hotkey: K to toggle ON / OFF. Hold RMB to lock.

  Fixed configuration:
    Target: Head | Target Priority: Crosshair | FOV: 120px
    Ignore Behind Objects: true | Bullet Drop Compensation: true
    Movement Prediction: true (1.0x) | Aim Smoothness: 1
    Max Turn Speed: 360 deg/s | Target Switch Delay: 50ms
    Aim Micro-Sway: 0.2 | Aim Deadzone: 0.1 deg
]]

local DROPZONE_PLACE_IDS = {
    [97410220632721] = true,
    [116409709288055] = true,
    [120106997279538] = true,
}

if not DROPZONE_PLACE_IDS[game.PlaceId] then
    return
end

if type(shared.__sempat_dropzone_aimbot_cleanup) == "function" then
    pcall(shared.__sempat_dropzone_aimbot_cleanup)
end

local cloneref = (cloneref or clonereference or function(instance) return instance end)

-- ====================================================================
--                        CORE SERVICES
-- ====================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

-- ====================================================================
--                        CONSTANTS & CONFIG
-- ====================================================================
local TOGGLE_KEY = Enum.KeyCode.K
local PRE_STEP_NAME = "DropzoneHeadlessAimbotPre"
local POST_STEP_NAME = "DropzoneHeadlessAimbotPost"

local MAX_DISTANCE = 2800
local MAX_DISTANCE_SQ = MAX_DISTANCE * MAX_DISTANCE
local FOV_RADIUS = 120
local FOV_RADIUS_SQ = FOV_RADIUS * FOV_RADIUS

local BALLISTICS_GRAVITY = 27.250000000000004
local BALLISTICS_METERS_PER_STUD = 0.36
local PREDICTION_SCALE = 1
local MAX_LEAD_TIME = 2.5

local SMOOTH_RATE = 24 -- 24 / (smoothness ^ 0.85) for smoothness = 1
local MAX_TURN_SPEED_RAD = math.rad(360)
local SWITCH_DELAY_SEC = 0.05 -- 50ms
local SWAY_RADIUS_BASE = 0.34 * 0.2 -- micro-sway = 0.2
local DEADZONE_RAD = math.rad(0.1)
local EASE_ANGLE_RAD = math.rad(3)

local GHOST_PART_NAMES = {
    HumanoidRootPart = true,
    WallHull = true,
    SpaceRing = true,
}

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

local CHARACTER_CAMERA_MODES = {
    TPP = true,
    FPP = true,
    Aim = true,
    ADS = true,
}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
pcall(function()
    rayParams.RespectCanCollide = true
end)

-- ====================================================================
--                           STATE
-- ====================================================================
local aimbotEnabled = false
local lockedTargetModel = nil
local pendingFallbackTargetPos = nil
local cameraClientService = nil
local lastCameraResolveTry = 0
local weaponClientService = nil
local lastWeaponResolveTry = 0

local lastStepTime = nil
local hadTarget = false
local lastActiveTarget = nil
local switchBlockedUntil = 0
local swaySeed = math.random() * 100

local targetVelTracker = setmetatable({}, { __mode = "k" })
local frameBaseIgnore = {}
local frameCandidates = {}
local frameSeen = {}

-- ====================================================================
--                         GAME SERVICES
-- ====================================================================
local function resolveCameraClientService()
    if cameraClientService ~= nil then
        return cameraClientService
    end
    local now = os.clock()
    if now - lastCameraResolveTry < 1 then
        return nil
    end
    lastCameraResolveTry = now

    local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
    local systems = relocated and relocated:FindFirstChild("Systems")
    local presentation = systems and systems:FindFirstChild("Presentation")
    local camSystem = presentation and presentation:FindFirstChild("CameraSystem")
    local pkg = camSystem and camSystem:FindFirstChild("SystemPackage")
    local modScript = pkg and pkg:FindFirstChild("CameraClientService")
    if modScript and modScript:IsA("ModuleScript") then
        local ok, mod = pcall(require, modScript)
        if ok and type(mod) == "table" and type(mod.setViewAngles) == "function" then
            cameraClientService = mod
            return cameraClientService
        end
    end
    return nil
end

local function resolveWeaponClientService()
    if weaponClientService ~= nil then
        return weaponClientService
    end
    local now = os.clock()
    if now - lastWeaponResolveTry < 1 then
        return nil
    end
    lastWeaponResolveTry = now

    local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
    local systems = relocated and relocated:FindFirstChild("Systems")
    local gameplay = systems and systems:FindFirstChild("Gameplay")
    local weaponSystem = gameplay and gameplay:FindFirstChild("WeaponSystem")
    local pkg = weaponSystem and weaponSystem:FindFirstChild("SystemPackage")
    local modScript = pkg and pkg:FindFirstChild("WeaponClientService")
    if modScript and modScript:IsA("ModuleScript") then
        local ok, mod = pcall(require, modScript)
        if ok and type(mod) == "table" and type(mod.getStats) == "function" then
            weaponClientService = mod
            return weaponClientService
        end
    end
    return nil
end

-- ====================================================================
--                     CHARACTER & TARGETING
-- ====================================================================
local function resolvePlayerCharacter(player)
    if not player then
        return nil
    end
    local char = player.Character
    if char and char.Parent then
        return char
    end
    local live = Workspace:FindFirstChild("Live")
    if live then
        local uid = player.UserId
        local pname = player.Name
        for _, child in ipairs(live:GetChildren()) do
            if child:IsA("Model") and ((uid and child:GetAttribute("UserId") == uid) or child.Name == pname) then
                return child
            end
        end
    end
    return nil
end

local function isSameTeam(localCharacter, targetCharacter)
    if not targetCharacter or targetCharacter == localCharacter then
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
        if LocalPlayer.Team ~= nil and targetPlayer.Team == LocalPlayer.Team then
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

local function getHeadPosition(character)
    local head = character:FindFirstChild("Head")
    if head and head:IsA("BasePart") then
        return head.CFrame:PointToWorldSpace(Vector3.new(0, head.Size.Y * 0.1, 0))
    end
    local fallback = character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("HumanoidRootPart")
        or character.PrimaryPart
    if fallback and fallback:IsA("BasePart") then
        return fallback.Position
    end
    return nil
end

local function getScreenDistSqInFov(camera, worldPos, centerX, centerY)
    local screenPos = camera:WorldToViewportPoint(worldPos)
    if screenPos.Z <= 0 then
        return nil
    end
    local dx = screenPos.X - centerX
    local dy = screenPos.Y - centerY
    local distSq = dx * dx + dy * dy
    if distSq > FOV_RADIUS_SQ then
        return nil
    end
    return distSq
end

-- ====================================================================
--                       VISIBILITY / WALLCHECK
-- ====================================================================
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
        local humanoid = localCharacter:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.SeatPart then
            local vehicleModel = humanoid.SeatPart:FindFirstAncestorOfClass("Model")
            if vehicleModel and vehicleModel ~= localCharacter then
                count = count + 1
                frameBaseIgnore[count] = vehicleModel
            end
        end
    end
    return count
end

local function hasClearLineOfSight(origin, targetPos, targetCharacter, baseLen)
    local delta = targetPos - origin
    if delta:Dot(delta) <= 0.25 then
        return true
    end

    local len = baseLen + 1
    frameBaseIgnore[len] = targetCharacter
    local clear = false

    for _ = 1, 10 do
        rayParams.FilterDescendantsInstances = frameBaseIgnore
        local result = Workspace:Raycast(origin, delta, rayParams)
        if not result then
            clear = true
            break
        end
        local hitPart = result.Instance
        if hitPart:IsDescendantOf(targetCharacter) then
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

    return clear
end

local function resolveLocalEyePos(localCharacter, camService)
    if not localCharacter then
        return nil
    end
    if camService and type(camService.getEye) == "function" then
        local okEye, pos = pcall(camService.getEye, localCharacter)
        if okEye and typeof(pos) == "Vector3" then
            return pos
        end
    end
    local head = localCharacter:FindFirstChild("Head")
    if head and head:IsA("BasePart") then
        return head.Position
    end
    return nil
end

local function isTargetVisible(camPos, eyePos, targetPos, targetCharacter, baseLen)
    if not hasClearLineOfSight(camPos, targetPos, targetCharacter, baseLen) then
        return false
    end
    if eyePos and (eyePos - camPos):Dot(eyePos - camPos) > 0.64 then
        if not hasClearLineOfSight(eyePos, targetPos, targetCharacter, baseLen) then
            return false
        end
    end
    return true
end

-- ====================================================================
--                BALLISTICS & MOVEMENT PREDICTION
-- ====================================================================
local function ballisticsTimeFor(v0, drag, dist)
    if dist <= 0 then
        return 0
    end
    if drag < 0.0001 then
        return dist / v0
    end
    local ratio = 1 - drag * dist / v0
    if ratio <= 1e-6 then
        return nil
    end
    return -math.log(ratio) / drag
end

local function ballisticsElevate(dir, angleRad)
    if math.abs(angleRad) < 1e-7 then
        return dir
    end
    local axis = dir:Cross(Vector3.new(0, 1, 0))
    if axis.Magnitude < 0.0001 then
        return dir
    end
    return (CFrame.fromAxisAngle(axis.Unit, angleRad) * dir).Unit
end

local function getActiveWeaponBallistics()
    local wcs = resolveWeaponClientService()
    if wcs then
        local okStats, stats = pcall(wcs.getStats)
        if okStats and type(stats) == "table" then
            if stats.isGun ~= true or stats.flare == true then
                return nil
            end
            local v0 = tonumber(stats.v0)
            if not v0 or v0 <= 1 then
                return nil
            end
            local drag = tonumber(stats.drag) or 0.4
            local zeroMeters = 100
            if type(wcs.getZeroing) == "function" then
                local okZero, z = pcall(wcs.getZeroing)
                if okZero and type(z) == "number" and z > 0 then
                    zeroMeters = z
                end
            end
            return v0, drag, zeroMeters
        end
        return nil
    end
    return 800 / BALLISTICS_METERS_PER_STUD, 0.4, 100
end

local function getTargetVelocity(targetModel, samplePos, now)
    local entry = targetVelTracker[targetModel]
    if entry and (now - entry.lastEvalTime) < 0.004 then
        return entry.resolvedVel
    end

    local evalDt = 0
    if not entry then
        entry = {
            lastPos = samplePos,
            lastPosTime = now,
            lastEvalTime = now,
            posVel = Vector3.zero,
            smoothPhysVel = Vector3.zero,
            resolvedVel = Vector3.zero,
        }
        targetVelTracker[targetModel] = entry
    else
        evalDt = now - entry.lastEvalTime
        entry.lastEvalTime = now

        local posDt = now - entry.lastPosTime
        if evalDt > 0.25 or posDt > 0.25 then
            entry.lastPos = samplePos
            entry.lastPosTime = now
            entry.posVel = Vector3.zero
            entry.smoothPhysVel = Vector3.zero
            evalDt = 0
        elseif posDt >= 0.012 then
            local rawPosVel = (samplePos - entry.lastPos) / posDt
            if rawPosVel.Magnitude > 350 then
                entry.posVel = Vector3.zero
            else
                local alpha = math.clamp(posDt * 18, 0.15, 0.55)
                entry.posVel = entry.posVel:Lerp(rawPosVel, alpha)
            end
            entry.lastPos = samplePos
            entry.lastPosTime = now
        end
    end

    local humanoid = targetModel:FindFirstChildOfClass("Humanoid")
    local seatPart = humanoid and humanoid.SeatPart
    local velPart = (seatPart and seatPart:IsA("BasePart") and seatPart)
        or targetModel:FindFirstChild("HumanoidRootPart")
        or targetModel.PrimaryPart
        or targetModel:FindFirstChild("Torso")
        or targetModel:FindFirstChild("UpperTorso")

    local physVel = nil
    if velPart and velPart:IsA("BasePart") then
        local okVel, v = pcall(function()
            return velPart.AssemblyLinearVelocity
        end)
        if okVel and typeof(v) == "Vector3" then
            physVel = v
        end
    end

    local chosenVel = Vector3.zero
    if physVel and physVel.Magnitude >= 0.6 and physVel.Magnitude <= 350 then
        if evalDt > 0 then
            local physAlpha = math.clamp(evalDt * 24, 0.25, 0.65)
            entry.smoothPhysVel = entry.smoothPhysVel:Lerp(physVel, physAlpha)
        else
            entry.smoothPhysVel = physVel
        end
        chosenVel = entry.smoothPhysVel
    elseif entry.posVel.Magnitude >= 0.8 then
        chosenVel = entry.posVel
    else
        entry.smoothPhysVel = Vector3.zero
    end

    if not seatPart and chosenVel.Magnitude > 0 then
        local vy = chosenVel.Y
        if math.abs(vy) < 4.5 then
            vy = 0
        elseif vy > 0 then
            vy = vy * 0.5
        end
        chosenVel = Vector3.new(chosenVel.X, vy, chosenVel.Z)
    end

    entry.resolvedVel = chosenVel
    return chosenVel
end

local function computeBallisticsAim(camPos, targetPos, targetModel, now)
    local directDiff = targetPos - camPos
    local directDist = directDiff.Magnitude
    if directDist < 0.01 then
        return nil, targetPos
    end
    local directDir = directDiff / directDist

    local v0, drag, zeroMeters = getActiveWeaponBallistics()
    if not v0 then
        return directDir, targetPos
    end

    local targetVel = getTargetVelocity(targetModel, targetPos, now) * PREDICTION_SCALE
    local t = ballisticsTimeFor(v0, drag, directDist)
    if not t then
        return directDir, targetPos
    end

    local aimPoint = targetPos
    for _ = 1, 6 do
        local leadT = math.min(t, MAX_LEAD_TIME)
        aimPoint = targetPos + targetVel * leadT + Vector3.new(0, 0.5 * BALLISTICS_GRAVITY * t * t, 0)
        local nextT = ballisticsTimeFor(v0, drag, (aimPoint - camPos).Magnitude)
        if not nextT then
            return directDir, targetPos
        end
        if math.abs(nextT - t) < 1e-4 then
            t = nextT
            break
        end
        t = nextT
    end

    local reqDiff = aimPoint - camPos
    if reqDiff.Magnitude < 0.001 then
        return directDir, targetPos
    end

    local zeroStuds = zeroMeters / BALLISTICS_METERS_PER_STUD
    local tZero = ballisticsTimeFor(v0, drag, zeroStuds)
    local zeroAngle = (tZero and zeroStuds > 0) and math.atan2(0.5 * BALLISTICS_GRAVITY * tZero * tZero, zeroStuds) or 0
    local camDir = ballisticsElevate(reqDiff.Unit, -zeroAngle)

    return camDir, camPos + camDir * directDist
end

-- ====================================================================
--                     HUMANIZED STEERING
-- ====================================================================
local function resetHumanizer()
    lastStepTime = nil
    hadTarget = false
    lastActiveTarget = nil
    switchBlockedUntil = 0
end

local function applyMicroSway(camPos, targetPos, now)
    local toTarget = targetPos - camPos
    local dist = toTarget.Magnitude
    if dist < 2 then
        return targetPos
    end

    local t = now + swaySeed
    local ox = math.sin(t * 1.73) * 0.65 + math.sin(t * 3.17 + 1.1) * 0.35
    local oy = math.cos(t * 1.37 + 0.4) * 0.65 + math.cos(t * 2.71 + 2.3) * 0.35

    local radius = SWAY_RADIUS_BASE * math.clamp(120 / math.max(dist, 40), 0.3, 1.0)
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

local function steerDirection(currentDir, desiredDir, now)
    local cur = currentDir.Unit
    local dst = desiredDir.Unit

    local dt = lastStepTime and (now - lastStepTime) or (1 / 60)
    lastStepTime = now
    dt = math.clamp(dt, 1 / 240, 0.08)

    local angleRad = math.acos(math.clamp(cur:Dot(dst), -1, 1))
    if angleRad <= DEADZONE_RAD then
        return nil
    end

    local alpha = 1 - math.exp(-SMOOTH_RATE * dt)
    if angleRad < EASE_ANGLE_RAD then
        alpha = alpha * (0.7 + 0.3 * (angleRad / EASE_ANGLE_RAD))
    end

    local stepRad = math.min(angleRad * alpha, MAX_TURN_SPEED_RAD * dt)
    if stepRad >= angleRad - 1e-5 then
        return dst
    end

    local axis = cur:Cross(dst)
    if axis.Magnitude < 1e-6 then
        return dst
    end

    return (CFrame.fromAxisAngle(axis.Unit, stepRad) * cur).Unit
end

-- ====================================================================
--                         AIMBOT LOOP
-- ====================================================================
local function getAimCameraRay(camService, camera)
    if camService and type(camService.getAimRay) == "function" then
        local ok, origin, look = pcall(camService.getAimRay)
        if ok and typeof(origin) == "Vector3" and typeof(look) == "Vector3" and look.Magnitude > 0.001 then
            return origin, look.Unit
        end
    end
    local cf = camera.CFrame
    return cf.Position, cf.LookVector
end

local function canRunAimbotNow(localCharacter, camService)
    if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        return false
    end
    if UserInputService:GetFocusedTextBox() ~= nil then
        return false
    end
    if not (localCharacter and localCharacter.Parent) then
        return false
    end
    if localCharacter:GetAttribute("Eliminated") == true or localCharacter:GetAttribute("Deploy") == "Plane" then
        return false
    end
    local humanoid = localCharacter:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then
        return false
    end

    if camService then
        if type(camService.isLookFrozen) == "function" then
            local okFrozen, frozen = pcall(camService.isLookFrozen)
            if okFrozen and frozen then
                return false
            end
        end
        if type(camService.getMode) == "function" then
            local okMode, mode = pcall(camService.getMode)
            if okMode and (mode == "Lobby" or mode == "Spectate" or mode == "Deploy") then
                return false
            end
        end
        if UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
            return false
        end
    end

    return true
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

    return count
end

local function resolveBestEnemyTarget(camera, localCharacter, camPos, camService, now)
    local viewportSize = camera.ViewportSize
    local centerX = viewportSize.X * 0.5
    local centerY = viewportSize.Y * 0.5
    local baseLen = buildFrameBaseIgnore(camera, localCharacter)
    local eyePos = resolveLocalEyePos(localCharacter, camService)

    if lockedTargetModel and isValidEnemyCharacter(localCharacter, lockedTargetModel) then
        local lockedPos = getHeadPosition(lockedTargetModel)
        if lockedPos then
            local diff = lockedPos - camPos
            local distSq = diff:Dot(diff)
            if distSq > 1 and distSq <= MAX_DISTANCE_SQ then
                local screenDistSq = getScreenDistSqInFov(camera, lockedPos, centerX, centerY)
                if not screenDistSq then
                    local _, compensatedLockedPos = computeBallisticsAim(camPos, lockedPos, lockedTargetModel, now)
                    screenDistSq = getScreenDistSqInFov(camera, compensatedLockedPos, centerX, centerY)
                end
                if screenDistSq and isTargetVisible(camPos, eyePos, lockedPos, lockedTargetModel, baseLen) then
                    hadTarget = true
                    return lockedTargetModel, lockedPos
                end
            end
        end
    end

    if lockedTargetModel ~= nil then
        lockedTargetModel = nil
        if hadTarget then
            hadTarget = false
            lastActiveTarget = nil
            switchBlockedUntil = now + SWITCH_DELAY_SEC * (0.85 + math.random() * 0.3)
        end
    end

    if now < switchBlockedUntil then
        return nil, nil
    end

    local bestModel = nil
    local bestPos = nil
    local bestBucket = 2
    local bestScreenDistSq = math.huge
    local bestDistSq = math.huge

    local candidateCount = collectEnemyCandidates(localCharacter)
    for i = 1, candidateCount do
        local enemyModel = frameCandidates[i]
        local targetPos = getHeadPosition(enemyModel)
        if targetPos then
            local diff = targetPos - camPos
            local distSq = diff:Dot(diff)
            if distSq > 1 and distSq <= MAX_DISTANCE_SQ then
                local screenDistSq = getScreenDistSqInFov(camera, targetPos, centerX, centerY)
                if screenDistSq then
                    local bucket = (enemyModel:GetAttribute("Knocked") == true) and 1 or 0
                    local isBetter = (bucket < bestBucket)
                        or (bucket == bestBucket and screenDistSq < bestScreenDistSq)
                        or (bucket == bestBucket and screenDistSq == bestScreenDistSq and distSq < bestDistSq)
                    if isBetter and isTargetVisible(camPos, eyePos, targetPos, enemyModel, baseLen) then
                        bestBucket = bucket
                        bestScreenDistSq = screenDistSq
                        bestDistSq = distSq
                        bestModel = enemyModel
                        bestPos = targetPos
                    end
                end
            end
        end
    end

    lockedTargetModel = bestModel
    if bestModel then
        if bestModel ~= lastActiveTarget then
            swaySeed = math.random() * 100
            lastActiveTarget = bestModel
        end
        hadTarget = true
    end
    return bestModel, bestPos
end

local function stepAimbotPre()
    pendingFallbackTargetPos = nil

    local camera = Workspace.CurrentCamera
    if not camera then
        lockedTargetModel = nil
        resetHumanizer()
        return
    end

    local localCharacter = resolvePlayerCharacter(LocalPlayer)
    local camService = resolveCameraClientService()
    if not canRunAimbotNow(localCharacter, camService) then
        lockedTargetModel = nil
        resetHumanizer()
        return
    end

    local now = os.clock()
    local camPos, currentLook = getAimCameraRay(camService, camera)
    local targetModel, targetPos = resolveBestEnemyTarget(camera, localCharacter, camPos, camService, now)
    if not (targetModel and targetPos) then
        return
    end

    local swayedTargetPos = applyMicroSway(camPos, targetPos, now)
    local aimDir, compensatedTargetPos = computeBallisticsAim(camPos, swayedTargetPos, targetModel, now)
    if not aimDir then
        return
    end

    local steeredDir = steerDirection(currentLook, aimDir, now)
    if not steeredDir then
        return
    end

    local useNativeAngles = false
    if camService and type(camService.setViewAngles) == "function" then
        local mode = nil
        if type(camService.getMode) == "function" then
            local okMode, currentMode = pcall(camService.getMode)
            if okMode then
                mode = currentMode
            end
        end
        if mode == nil or CHARACTER_CAMERA_MODES[mode] then
            local targetYaw = math.deg(math.atan2(-steeredDir.X, -steeredDir.Z))
            local targetPitch = math.deg(math.asin(math.clamp(steeredDir.Y, -1, 1)))

            if type(camService.getKick) == "function" then
                local okKick, kick = pcall(camService.getKick)
                if okKick and typeof(kick) == "Vector3" then
                    targetPitch = targetPitch - kick.X
                    targetYaw = targetYaw + kick.Y
                end
            end

            local okSet = pcall(camService.setViewAngles, targetYaw, targetPitch)
            if okSet then
                useNativeAngles = true
            end
        end
    end

    if not useNativeAngles then
        local aimDist = math.max((compensatedTargetPos - camPos).Magnitude, 1)
        pendingFallbackTargetPos = camPos + steeredDir * aimDist
    end
end

local function stepAimbotPost()
    local targetPos = pendingFallbackTargetPos
    if not targetPos then
        return
    end
    pendingFallbackTargetPos = nil

    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end
    local camPos = camera.CFrame.Position
    if (targetPos - camPos):Dot(targetPos - camPos) > 0.0001 then
        camera.CFrame = CFrame.lookAt(camPos, targetPos)
    end
end

local function stopAimbot()
    lockedTargetModel = nil
    pendingFallbackTargetPos = nil
    table.clear(targetVelTracker)
    resetHumanizer()
    pcall(function()
        RunService:UnbindFromRenderStep(PRE_STEP_NAME)
    end)
    pcall(function()
        RunService:UnbindFromRenderStep(POST_STEP_NAME)
    end)
end

local function startAimbot()
    stopAimbot()
    RunService:BindToRenderStep(PRE_STEP_NAME, Enum.RenderPriority.Camera.Value, stepAimbotPre)
    RunService:BindToRenderStep(POST_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, stepAimbotPost)
end

local inputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed or input.KeyCode ~= TOGGLE_KEY then
        return
    end
    if UserInputService:GetFocusedTextBox() ~= nil then
        return
    end
    aimbotEnabled = not aimbotEnabled
    if aimbotEnabled then
        startAimbot()
    else
        stopAimbot()
    end
end)

shared.__sempat_dropzone_aimbot_cleanup = function()
    aimbotEnabled = false
    stopAimbot()
    if inputConn then
        inputConn:Disconnect()
        inputConn = nil
    end
end
