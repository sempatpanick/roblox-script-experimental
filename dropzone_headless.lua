--[[
  Standalone headless Aimbot, Hold-ESP & 3D Spatial Audio for Dropzone (no GUI, no notifications).
  Hotkeys:
    K - Toggle Aimbot ON / OFF (initially ON; hold RMB to lock)
    L - Toggle 3D Spatial Audio ON / OFF (initially ON)
    G - Hold to show white dot ESP on all enemies

  Fixed Aimbot configuration:
    Target: Head | Target Priority: Crosshair | FOV: 120px
    Ignore Behind Objects: true | Bullet Drop Compensation: true
    Movement Prediction: true (1.0x) | Aim Smoothness: 1
    Max Turn Speed: 360 deg/s | Target Switch Delay: 50ms
    Aim Micro-Sway: 0.2 | Aim Deadzone: 0.1 deg

  Fixed 3D Spatial Audio configuration (Enhanced Legacy 3D EQ):
    Listener: Head + Camera Look | Sources: Footsteps, Gunshots, World & Combat SFX
    Front/Behind Pinna: true | Above/Below Floor: true | Live Smooth Occlusion: true
    Distance Air Absorption: true | Cue Strength: 2x
    Footstep Min Dist: 12 st | Footstep Range Scale: 2x
    Master Gain: 1.8x | Enemy Footsteps: 3x | Team Footsteps: 0.7x | Own Footsteps: 0.5x
    Gunshots Gain: 1x | World & Combat SFX Gain: 1x
]]

local DROPZONE_PLACE_IDS = {
    [116409709288055] = true,
    [120106997279538] = true,
}

if not DROPZONE_PLACE_IDS[game.PlaceId] then
    return
end

if type(shared.__sempat_dropzone_headless_cleanup) == "function" then
    pcall(shared.__sempat_dropzone_headless_cleanup)
end
if type(shared.__sempat_dropzone_aimbot_cleanup) == "function" then
    pcall(shared.__sempat_dropzone_aimbot_cleanup)
end

local INIT_DELAY_SECONDS = 3
local initGen = (tonumber(shared.__sempat_dropzone_headless_gen) or 0) + 1
shared.__sempat_dropzone_headless_gen = initGen

if not game:IsLoaded() then
    game.Loaded:Wait()
end
task.wait(INIT_DELAY_SECONDS)
if shared.__sempat_dropzone_headless_gen ~= initGen then
    return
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
local AUDIO_TOGGLE_KEY = Enum.KeyCode.L
local ESP_HOLD_KEY = Enum.KeyCode.G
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
local aimbotEnabled = true
local audioEnabled = true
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

-- ====================================================================
--             3D SPATIAL AUDIO (ENHANCED LEGACY 3D EQ)
-- ====================================================================
local function createAudioController()
    local SoundService = cloneref(game:GetService("SoundService"))

    local AUDIO_STEP_NAME = "DropzoneHeadlessSpatialAudio"
    local EQ_NAME = "SempatSpatialEQ"
    local UNITS_STUDS_PER_METER = 1 / 0.36
    local OCC_INTERVAL = 0.06
    local EQ_UPDATE_INTERVAL = 1 / 30

    -- Fixed configuration constants
    local FOOTSTEP_MIN_DIST = 12
    local FOOTSTEP_RANGE_SCALE = 2
    local MASTER_GAIN = 1.8
    local ENEMY_STEP_GAIN = MASTER_GAIN * 3
    local TEAM_STEP_GAIN = MASTER_GAIN * 0.7
    local OWN_STEP_SCALE = 0.5
    local GUNSHOT_GAIN = MASTER_GAIN * 1
    local WORLD_GAIN = MASTER_GAIN * 1

    -- Pre-scaled 360° cue constants (Cue Strength = 2)
    local CUE_STRENGTH = 2
    local BEHIND_HIGH = -9.5 * CUE_STRENGTH
    local BEHIND_MID = -2.2 * CUE_STRENGTH
    local BEHIND_LOW = 1.0 * CUE_STRENGTH
    local ABOVE_HIGH = 2.8 * CUE_STRENGTH
    local ABOVE_MID = 0.8 * CUE_STRENGTH
    local ABOVE_LOW = -5.0 * CUE_STRENGTH
    local BELOW_HIGH = -6.0 * CUE_STRENGTH
    local BELOW_MID = -1.5 * CUE_STRENGTH
    local BELOW_LOW = 3.2 * CUE_STRENGTH

    local AUDIO_EXCLUDED_FOLDERS = {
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
    }
    local NATURE_FOLDERS = { "Nature", "Vegetation" }

    local audioRayParams = RaycastParams.new()
    audioRayParams.FilterType = Enum.RaycastFilterType.Exclude
    audioRayParams.IgnoreWater = true
    pcall(function()
        audioRayParams.RespectCanCollide = true
    end)

    local origSaved = false
    local origDistanceFactor = nil
    local origRollOffMode = nil
    local origRollOffMin = nil
    local origFarMuffle = nil
    local origMineVol = nil

    local footstepConfig = nil
    local footstepConfigTried = false
    local rayFilterAt = -10
    local filterList = {}
    local natureFolders = {}
    local listenerSyncAt = 0
    local watcherGen = 0

    local watcherConns = {}
    local hookedSounds = {}
    local activeTracked = {}

    local function resolveFootstepConfig()
        if footstepConfig ~= nil then
            return footstepConfig
        end
        if footstepConfigTried then
            return nil
        end
        footstepConfigTried = true

        local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
        local systems = relocated and relocated:FindFirstChild("Systems")
        local presentation = systems and systems:FindFirstChild("Presentation")
        local fsSys = presentation and presentation:FindFirstChild("FootstepSystem")
        local pkg = fsSys and fsSys:FindFirstChild("SystemPackage")
        local modScript = pkg and pkg:FindFirstChild("FootstepConfig")
        if modScript and modScript:IsA("ModuleScript") then
            local ok, mod = pcall(require, modScript)
            if ok and type(mod) == "table" then
                footstepConfig = mod
                return mod
            end
        end
        return nil
    end

    local function getOwnFootstepGroup()
        local m = SoundService:FindFirstChild("Master")
        local e = m and m:FindFirstChild("Effects")
        local f = e and e:FindFirstChild("Footsteps")
        local mine = f and f:FindFirstChild("FootstepsMine")
        return (mine and mine:IsA("SoundGroup")) and mine or nil
    end

    local function saveOriginals()
        if origSaved then
            return
        end
        origSaved = true
        pcall(function()
            origDistanceFactor = SoundService.DistanceFactor
        end)
        local fsCfg = resolveFootstepConfig()
        if fsCfg then
            origRollOffMode = fsCfg.RollOffMode
            origRollOffMin = fsCfg.RollOffMin
            origFarMuffle = fsCfg.FarMuffle
        end
        local mineGrp = getOwnFootstepGroup()
        if mineGrp then
            origMineVol = mineGrp.Volume
        end
    end

    local function syncHeadCameraListener(force, now)
        if not force and (now - listenerSyncAt) < 0.25 then
            return
        end
        listenerSyncAt = now
        local localChar = resolvePlayerCharacter(LocalPlayer)
        local head = localChar and localChar:FindFirstChild("Head")
        if head and head:IsA("BasePart") then
            pcall(SoundService.SetListener, SoundService, Enum.ListenerType.ObjectPosition, head)
        else
            pcall(SoundService.SetListener, SoundService, Enum.ListenerType.Camera)
        end
    end

    local function getListenerCFrame()
        local camera = Workspace.CurrentCamera
        local localChar = resolvePlayerCharacter(LocalPlayer)
        local head = localChar and localChar:FindFirstChild("Head")
        if head and head:IsA("BasePart") and camera then
            local camCF = camera.CFrame
            return CFrame.fromMatrix(head.Position, camCF.RightVector, camCF.UpVector)
        end
        return (camera and camera.CFrame) or (head and head:IsA("BasePart") and head.CFrame) or CFrame.new()
    end

    local function refreshAudioRayFilter(now)
        if (now - rayFilterAt) < 1.0 then
            return
        end
        rayFilterAt = now
        table.clear(filterList)
        local n = 0
        for i = 1, #AUDIO_EXCLUDED_FOLDERS do
            local f = Workspace:FindFirstChild(AUDIO_EXCLUDED_FOLDERS[i])
            if f then
                n = n + 1
                filterList[n] = f
            end
        end
        local cam = Workspace.CurrentCamera
        if cam then
            n = n + 1
            filterList[n] = cam
        end
        audioRayParams.FilterDescendantsInstances = filterList

        table.clear(natureFolders)
        local mapFolder = Workspace:FindFirstChild("Map")
        if mapFolder then
            local nn = 0
            for i = 1, #NATURE_FOLDERS do
                local nf = mapFolder:FindFirstChild(NATURE_FOLDERS[i])
                if nf then
                    nn = nn + 1
                    natureFolders[nn] = nf
                end
            end
        end
    end

    local function hitWeight(result)
        local inst = result.Instance
        if inst == Workspace.Terrain then
            return 1.0
        end
        if not inst:IsA("BasePart") or result.Material == Enum.Material.Glass or inst:GetAttribute("Glass") == true or inst:GetAttribute("VehGlass") == true then
            return 0.4
        end
        for i = 1, #natureFolders do
            if inst:IsDescendantOf(natureFolders[i]) then
                return 0.35
            end
        end
        local sz = inst.Size
        local mn = math.min(sz.X, sz.Y, sz.Z)
        local mx = math.max(sz.X, sz.Y, sz.Z)
        local mid = sz.X + sz.Y + sz.Z - mn - mx
        return (mn < 0.45 or mid < 4) and 0.5 or 1.0
    end

    local function computeOcclusion(listenerPos, srcPos, now)
        local delta = srcPos - listenerPos
        if delta:Dot(delta) < 2.25 then
            return 0
        end
        refreshAudioRayFilter(now)

        local hit1 = Workspace:Raycast(listenerPos, delta, audioRayParams)
        if not hit1 then
            return 0
        end
        local w1 = hitWeight(hit1)
        local hit2 = Workspace:Raycast(srcPos, -delta, audioRayParams)
        if not hit2 then
            return w1
        end
        local w2 = hitWeight(hit2)
        local gap = hit2.Position - hit1.Position
        if gap:Dot(gap) <= 9.0 then
            return math.max(w1, w2)
        end
        if hit2.Instance == hit1.Instance and w1 < 1 then
            return w1
        end
        return math.min(w1 + w2, 1.8)
    end

    local function applySpatialEQ(eq, listenerCF, srcPos, rollOffMin, rollOffMax, occSmooth)
        local delta = srcPos - listenerCF.Position
        local dist = delta.Magnitude
        local lowGain = 0
        local midGain = 0
        local highGain = 0
        local volMult = 1

        if dist > 0.05 then
            local dir = delta / dist

            -- Front / Behind pinna cueing
            local frontDot = dir:Dot(listenerCF.LookVector)
            local t = math.clamp((0.25 - frontDot) / 1.25, 0, 1)
            local behind = t * t * (3 - 2 * t)
            highGain = highGain + BEHIND_HIGH * behind
            midGain = midGain + BEHIND_MID * behind
            lowGain = lowGain + BEHIND_LOW * behind

            -- Above / Below floor cueing
            local absDy = math.abs(delta.Y)
            if absDy > 2.5 then
                local vertWeight = math.clamp((absDy - 2.5) / 7.5, 0, 1)
                local elev = math.clamp(dir:Dot(listenerCF.UpVector), -1, 1)
                if elev > 0 then
                    local amt = elev * vertWeight
                    highGain = highGain + ABOVE_HIGH * amt
                    midGain = midGain + ABOVE_MID * amt
                    lowGain = lowGain + ABOVE_LOW * amt
                else
                    local amt = (-elev) * vertWeight
                    highGain = highGain + BELOW_HIGH * amt
                    midGain = midGain + BELOW_MID * amt
                    lowGain = lowGain + BELOW_LOW * amt
                end
            end

            -- Distance air absorption
            local mn = math.max(1, rollOffMin or 4)
            local mx = math.max(mn + 4, rollOffMax or 120)
            local airT = math.clamp((dist - mn) / (mx - mn), 0, 1)
            highGain = highGain - 10.5 * airT
            midGain = midGain - 2.6 * airT
        end

        -- Live smooth wall occlusion
        if occSmooth > 0.01 then
            local o = math.clamp(occSmooth, 0, 1.8)
            highGain = highGain - 14.5 * o
            midGain = midGain - 4.5 * o
            volMult = math.clamp(1.0 - 0.28 * o, 0.45, 1.0)
        end

        eq.LowGain = math.clamp(lowGain, -40, 10)
        eq.MidGain = math.clamp(midGain, -40, 10)
        eq.HighGain = math.clamp(highGain, -60, 10)
        return volMult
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
        local parent = sound.Parent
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
            occEq.Enabled = false
        end
        return math.clamp(vol, 0, 4)
    end

    local function getOrCreateEQ(sound)
        local eq = sound:FindFirstChild(EQ_NAME)
        if eq and eq:IsA("EqualizerSoundEffect") then
            return eq
        end
        eq = Instance.new("EqualizerSoundEffect")
        eq.Name = EQ_NAME
        eq.Archivable = false
        eq.LowGain = 0
        eq.MidGain = 0
        eq.HighGain = 0
        eq.Enabled = true
        eq.Parent = sound
        return eq
    end

    local function onSoundPlayed(sound, cat, charModel)
        if not (audioEnabled and sound and sound.Parent) then
            return
        end

        local entry = activeTracked[sound]
        if not entry then
            entry = {
                cat = cat,
                charModel = charModel,
                footSide = (sound.Name == "FootstepL" and "L") or (sound.Name == "FootstepR" and "R") or nil,
                gainMult = GUNSHOT_GAIN,
                baseVol = nil,
                occSmooth = 0,
                occTarget = 0,
                nextOccAt = 0,
                nextEqAt = 0,
                eq = getOrCreateEQ(sound),
                savedRollOffMode = sound.RollOffMode,
                savedRollOffMin = sound.RollOffMinDistance,
                savedRollOffMax = sound.RollOffMaxDistance,
            }
            activeTracked[sound] = entry
        elseif not (entry.eq and entry.eq.Parent == sound) then
            entry.eq = getOrCreateEQ(sound)
        end

        if cat == "footstep" then
            local localChar = resolvePlayerCharacter(LocalPlayer)
            entry.gainMult = isSameTeam(localChar, charModel) and TEAM_STEP_GAIN or ENEMY_STEP_GAIN
            sound.RollOffMode = Enum.RollOffMode.InverseTapered
            sound.RollOffMinDistance = FOOTSTEP_MIN_DIST
            sound.RollOffMaxDistance = math.max(FOOTSTEP_MIN_DIST + 8, sound.RollOffMaxDistance * FOOTSTEP_RANGE_SCALE)
        elseif cat == "gunshot" then
            entry.gainMult = GUNSHOT_GAIN
        else
            entry.gainMult = WORLD_GAIN
        end

        local baseVol = (not sound.Looped) and estimateUnoccludedVolume(sound) or nil
        entry.baseVol = baseVol

        local now = os.clock()
        local listenerCF = getListenerCFrame()
        local srcPos = resolveSoundWorldPos(sound, charModel, entry.footSide)
        if srcPos then
            local initOcc = computeOcclusion(listenerCF.Position, srcPos, now)
            entry.occSmooth = initOcc
            entry.occTarget = initOcc
            entry.nextOccAt = now + OCC_INTERVAL
            local volMult = applySpatialEQ(entry.eq, listenerCF, srcPos, sound.RollOffMinDistance, sound.RollOffMaxDistance, initOcc)
            if baseVol ~= nil then
                sound.Volume = math.clamp(baseVol * entry.gainMult * volMult, 0, 8)
            end
        end
    end

    local function hookSound(sound, cat, charModel)
        if not (sound and sound:IsA("Sound")) or hookedSounds[sound] then
            return
        end
        local rec = {}
        hookedSounds[sound] = rec

        rec.played = sound.Played:Connect(function()
            onSoundPlayed(sound, cat, charModel)
        end)
        rec.ancestry = sound.AncestryChanged:Connect(function(_, newParent)
            if newParent == nil then
                if rec.played then
                    rec.played:Disconnect()
                end
                if rec.ancestry then
                    rec.ancestry:Disconnect()
                end
                hookedSounds[sound] = nil
                activeTracked[sound] = nil
            end
        end)

        if cat == "footstep" and audioEnabled then
            sound.RollOffMode = Enum.RollOffMode.InverseTapered
            sound.RollOffMinDistance = FOOTSTEP_MIN_DIST
        end
        if sound.IsPlaying then
            onSoundPlayed(sound, cat, charModel)
        end
    end

    local function addConn(conn)
        if conn then
            watcherConns[#watcherConns + 1] = conn
        end
    end

    local function watchCharacter(charModel)
        if not (charModel and charModel:IsA("Model")) then
            return
        end
        local localChar = resolvePlayerCharacter(LocalPlayer)
        if charModel == localChar or charModel:GetAttribute("UserId") == LocalPlayer.UserId then
            return
        end

        local function bindRoot(root)
            if not (root and root:IsA("BasePart")) then
                return
            end
            for _, child in ipairs(root:GetChildren()) do
                if child:IsA("Sound") then
                    hookSound(child, "footstep", charModel)
                end
            end
            addConn(root.ChildAdded:Connect(function(child)
                if child:IsA("Sound") then
                    hookSound(child, "footstep", charModel)
                end
            end))
        end

        local root = charModel:FindFirstChild("HumanoidRootPart")
        if root then
            bindRoot(root)
        else
            addConn(charModel.ChildAdded:Connect(function(child)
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
                    hookSound(child, cat, nil)
                end
            end
            addConn(att.ChildAdded:Connect(function(child)
                if child:IsA("Sound") then
                    hookSound(child, cat, nil)
                end
            end))
        end
        for _, child in ipairs(host:GetChildren()) do
            bindAtt(child)
        end
        addConn(host.ChildAdded:Connect(bindAtt))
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

    local function watchVehicles(vehicles, gen)
        if not vehicles then
            return
        end
        addConn(vehicles.DescendantAdded:Connect(function(desc)
            if desc:IsA("Sound") then
                hookSound(desc, "world", nil)
            end
        end))
        task.spawn(function()
            local children = vehicles:GetChildren()
            for i = 1, #children do
                if gen ~= watcherGen or not audioEnabled then
                    return
                end
                local veh = children[i]
                if veh and veh.Parent then
                    for _, desc in ipairs(veh:GetDescendants()) do
                        if desc:IsA("Sound") then
                            hookSound(desc, "world", nil)
                        end
                    end
                end
                if i % 6 == 0 then
                    task.wait()
                end
            end
        end)
    end

    local function stepAudio(dt)
        if not audioEnabled then
            return
        end
        local now = os.clock()
        syncHeadCameraListener(false, now)

        if next(activeTracked) == nil then
            return
        end

        local listenerCF = getListenerCFrame()
        local listenerPos = listenerCF.Position
        local smoothAlpha = 1 - math.exp(-math.min(dt, 0.1) * 14)

        for sound, entry in pairs(activeTracked) do
            if not (sound and sound.Parent) then
                activeTracked[sound] = nil
            elseif not sound.IsPlaying then
                local eq = entry.eq
                if eq and eq.Parent == sound then
                    eq.LowGain = 0
                    eq.MidGain = 0
                    eq.HighGain = 0
                end
                if not sound.Looped then
                    activeTracked[sound] = nil
                end
            else
                local srcPos = resolveSoundWorldPos(sound, entry.charModel, entry.footSide)
                if srcPos then
                    if now >= entry.nextOccAt then
                        entry.nextOccAt = now + OCC_INTERVAL
                        entry.occTarget = computeOcclusion(listenerPos, srcPos, now)
                    end
                    entry.occSmooth = entry.occSmooth + (entry.occTarget - entry.occSmooth) * smoothAlpha

                    -- Keep the render-step listener smooth while limiting EQ writes to 30Hz.
                    if now >= (entry.nextEqAt or 0) then
                        entry.nextEqAt = now + EQ_UPDATE_INTERVAL
                        local eq = entry.eq
                        if not (eq and eq.Parent == sound) then
                            eq = getOrCreateEQ(sound)
                            entry.eq = eq
                        end
                        local volMult = applySpatialEQ(eq, listenerCF, srcPos, sound.RollOffMinDistance, sound.RollOffMaxDistance, entry.occSmooth)
                        if entry.baseVol ~= nil and not sound.Looped then
                            sound.Volume = math.clamp(entry.baseVol * entry.gainMult * volMult, 0, 8)
                        end
                    end
                end
            end
        end
    end

    local function stopAudio()
        watcherGen = watcherGen + 1
        pcall(RunService.UnbindFromRenderStep, RunService, AUDIO_STEP_NAME)

        for i = 1, #watcherConns do
            pcall(watcherConns[i].Disconnect, watcherConns[i])
        end
        table.clear(watcherConns)

        for sound, rec in pairs(hookedSounds) do
            if rec.played then
                pcall(rec.played.Disconnect, rec.played)
            end
            if rec.ancestry then
                pcall(rec.ancestry.Disconnect, rec.ancestry)
            end
            if sound and sound.Parent then
                local eq = sound:FindFirstChild(EQ_NAME)
                if eq then
                    pcall(eq.Destroy, eq)
                end
            end
        end
        table.clear(hookedSounds)

        for sound, entry in pairs(activeTracked) do
            if sound and sound.Parent then
                local eq = sound:FindFirstChild(EQ_NAME)
                if eq then
                    pcall(eq.Destroy, eq)
                end
                if entry.savedRollOffMode ~= nil then
                    pcall(function()
                        sound.RollOffMode = entry.savedRollOffMode
                    end)
                end
                if entry.savedRollOffMin ~= nil then
                    pcall(function()
                        sound.RollOffMinDistance = entry.savedRollOffMin
                    end)
                end
                if entry.savedRollOffMax ~= nil then
                    pcall(function()
                        sound.RollOffMaxDistance = entry.savedRollOffMax
                    end)
                end
            end
        end
        table.clear(activeTracked)

        if origSaved then
            if origDistanceFactor ~= nil then
                pcall(function()
                    SoundService.DistanceFactor = origDistanceFactor
                end)
            end
            local fsCfg = resolveFootstepConfig()
            if fsCfg then
                if origRollOffMode ~= nil then
                    fsCfg.RollOffMode = origRollOffMode
                end
                if origRollOffMin ~= nil then
                    fsCfg.RollOffMin = origRollOffMin
                end
                fsCfg.FarMuffle = origFarMuffle
            end
            local mineGrp = getOwnFootstepGroup()
            if mineGrp and origMineVol ~= nil then
                mineGrp.Volume = origMineVol
            end
        end

        syncHeadCameraListener(true, os.clock())
    end

    local function startAudio()
        stopAudio()
        saveOriginals()

        pcall(function()
            SoundService.DistanceFactor = UNITS_STUDS_PER_METER
        end)

        local fsCfg = resolveFootstepConfig()
        if fsCfg then
            fsCfg.RollOffMode = "InverseTapered"
            fsCfg.RollOffMin = FOOTSTEP_MIN_DIST
            fsCfg.FarMuffle = false
        end

        local mineGrp = getOwnFootstepGroup()
        if mineGrp then
            mineGrp.Volume = math.clamp((origMineVol or 0.5) * OWN_STEP_SCALE, 0, 2)
        end

        syncHeadCameraListener(true, os.clock())

        watcherGen = watcherGen + 1
        local gen = watcherGen

        local live = Workspace:FindFirstChild("Live")
        if live then
            for _, child in ipairs(live:GetChildren()) do
                watchCharacter(child)
            end
            addConn(live.ChildAdded:Connect(watchCharacter))
        end

        local fx = Workspace:FindFirstChild("FX")
        if fx then
            watchAttachmentFolder(fx:FindFirstChild("CombatFxHost"), combatHostFilter)
            addConn(fx.ChildAdded:Connect(function(child)
                if child.Name == "CombatFxHost" then
                    watchAttachmentFolder(child, combatHostFilter)
                end
            end))
        end

        local audioEmitters = Workspace:FindFirstChild("AudioEmitters")
        if audioEmitters then
            watchAttachmentFolder(audioEmitters:FindFirstChild("AudioAnchor"), anchorFilter)
            addConn(audioEmitters.ChildAdded:Connect(function(child)
                if child.Name == "AudioAnchor" then
                    watchAttachmentFolder(child, anchorFilter)
                end
            end))
        end

        watchVehicles(Workspace:FindFirstChild("Vehicles"), gen)

        addConn(Workspace.ChildAdded:Connect(function(child)
            if child.Name == "Live" then
                for _, c in ipairs(child:GetChildren()) do
                    watchCharacter(c)
                end
                addConn(child.ChildAdded:Connect(watchCharacter))
            elseif child.Name == "FX" then
                watchAttachmentFolder(child:FindFirstChild("CombatFxHost"), combatHostFilter)
                addConn(child.ChildAdded:Connect(function(sub)
                    if sub.Name == "CombatFxHost" then
                        watchAttachmentFolder(sub, combatHostFilter)
                    end
                end))
            elseif child.Name == "AudioEmitters" then
                watchAttachmentFolder(child:FindFirstChild("AudioAnchor"), anchorFilter)
                addConn(child.ChildAdded:Connect(function(sub)
                    if sub.Name == "AudioAnchor" then
                        watchAttachmentFolder(sub, anchorFilter)
                    end
                end))
            elseif child.Name == "Vehicles" then
                watchVehicles(child, gen)
            end
        end))

        addConn(LocalPlayer.CharacterAdded:Connect(function()
            task.defer(function()
                if audioEnabled then
                    syncHeadCameraListener(true, os.clock())
                end
            end)
        end))

        RunService:BindToRenderStep(AUDIO_STEP_NAME, Enum.RenderPriority.Camera.Value + 5, stepAudio)
    end

    return {
        start = startAudio,
        stop = stopAudio,
    }
end

local audioController = createAudioController()

-- ====================================================================
--                  ENEMY WHITE DOT ESP (HOLD G)
-- ====================================================================
local function createEspController()
    local ESP_STEP_NAME = "DropzoneHeadlessDotEsp"
    local ESP_GUI_NAME = "DropzoneHeadlessDotEspGui"
    local DOT_SIZE = 3
    local COLOR_WHITE = Color3.fromRGB(255, 255, 255)
    local protectGui = protectgui or (syn and syn.protect_gui) or function() end

    local espActive = false
    local espGui = nil
    local dotPool = {}
    local visibleCount = 0

    local function getOverlayParent()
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

    local function ensureGui()
        if espGui and espGui.Parent then
            return true
        end
        local parent = getOverlayParent()
        if not parent then
            return false
        end

        local stale = parent:FindFirstChild(ESP_GUI_NAME)
        if stale then
            pcall(stale.Destroy, stale)
        end

        local gui = Instance.new("ScreenGui")
        gui.Name = ESP_GUI_NAME
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 100
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        gui.Enabled = false
        pcall(protectGui, gui)
        gui.Parent = parent

        espGui = gui
        table.clear(dotPool)
        visibleCount = 0
        return true
    end

    local function getDot(index)
        local dot = dotPool[index]
        if dot and dot.Parent == espGui then
            return dot
        end
        dot = Instance.new("Frame")
        dot.Name = "D" .. tostring(index)
        dot.AnchorPoint = Vector2.new(0.5, 0.5)
        dot.Size = UDim2.fromOffset(DOT_SIZE, DOT_SIZE)
        dot.BackgroundColor3 = COLOR_WHITE
        dot.BackgroundTransparency = 0
        dot.BorderSizePixel = 0
        dot.Active = false
        dot.Visible = false
        dot.Parent = espGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = dot

        dotPool[index] = dot
        return dot
    end

    local function hideDotsFrom(startIdx)
        for i = startIdx, visibleCount do
            local dot = dotPool[i]
            if dot then
                dot.Visible = false
            end
        end
        visibleCount = startIdx - 1
    end

    local function getEnemyCenterPos(model)
        local part = model:FindFirstChild("Torso")
            or model:FindFirstChild("UpperTorso")
            or model:FindFirstChild("HumanoidRootPart")
            or model:FindFirstChild("Head")
            or model.PrimaryPart
        if part and part:IsA("BasePart") then
            return part.Position
        end
        return nil
    end

    local function stopEsp()
        if not espActive then
            return
        end
        espActive = false
        pcall(RunService.UnbindFromRenderStep, RunService, ESP_STEP_NAME)
        hideDotsFrom(1)
        if espGui and espGui.Parent then
            espGui.Enabled = false
        end
    end

    local function stepEsp()
        if not espActive or not UserInputService:IsKeyDown(ESP_HOLD_KEY) then
            stopEsp()
            return
        end
        if not ensureGui() then
            return
        end

        local camera = Workspace.CurrentCamera
        if not camera then
            hideDotsFrom(1)
            return
        end

        local localChar = resolvePlayerCharacter(LocalPlayer)
        local candidateCount = collectEnemyCandidates(localChar)
        local shown = 0

        for i = 1, candidateCount do
            local pos = getEnemyCenterPos(frameCandidates[i])
            if pos then
                local screenPos = camera:WorldToViewportPoint(pos)
                if screenPos.Z > 0 then
                    shown = shown + 1
                    local dot = getDot(shown)
                    dot.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
                    if not dot.Visible then
                        dot.Visible = true
                    end
                end
            end
        end

        if shown < visibleCount then
            hideDotsFrom(shown + 1)
        else
            visibleCount = shown
        end
    end

    local function startEsp()
        if espActive then
            return
        end
        if not ensureGui() then
            return
        end
        espActive = true
        espGui.Enabled = true
        RunService:BindToRenderStep(ESP_STEP_NAME, Enum.RenderPriority.Camera.Value + 4, stepEsp)
    end

    local function destroyEsp()
        stopEsp()
        if espGui then
            pcall(espGui.Destroy, espGui)
            espGui = nil
        end
        table.clear(dotPool)
        visibleCount = 0
    end

    return {
        start = startEsp,
        stop = stopEsp,
        destroy = destroyEsp,
    }
end

local espController = createEspController()

-- Aimbot and 3D Spatial Audio start ON (toggle with K / L); Dot ESP shows while holding G
startAimbot()
audioController.start()

local inputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then
        return
    end
    if UserInputService:GetFocusedTextBox() ~= nil then
        return
    end
    if input.KeyCode == TOGGLE_KEY then
        aimbotEnabled = not aimbotEnabled
        if aimbotEnabled then
            startAimbot()
        else
            stopAimbot()
        end
    elseif input.KeyCode == AUDIO_TOGGLE_KEY then
        audioEnabled = not audioEnabled
        if audioEnabled then
            audioController.start()
        else
            audioController.stop()
        end
    elseif input.KeyCode == ESP_HOLD_KEY then
        espController.start()
    end
end)

local inputEndConn = UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == ESP_HOLD_KEY then
        espController.stop()
    end
end)

local focusLostConn = UserInputService.WindowFocusReleased:Connect(function()
    espController.stop()
end)

local function cleanupAll()
    aimbotEnabled = false
    audioEnabled = false
    stopAimbot()
    audioController.stop()
    espController.destroy()
    if inputConn then
        inputConn:Disconnect()
        inputConn = nil
    end
    if inputEndConn then
        inputEndConn:Disconnect()
        inputEndConn = nil
    end
    if focusLostConn then
        focusLostConn:Disconnect()
        focusLostConn = nil
    end
end

shared.__sempat_dropzone_headless_cleanup = cleanupAll
shared.__sempat_dropzone_aimbot_cleanup = cleanupAll
