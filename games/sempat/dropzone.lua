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

local SempatLibrary

local baseURL = shared.sempatpanick_baseURL
assert(type(baseURL) == "string" and #baseURL > 0, "[sempatpanick] baseURL not set - load via sempatpanick.lua or sempatpanick_local.lua")

local function stripSourceBom(source)
    if type(source) == "string" and source:byte(1) == 0xEF and source:byte(2) == 0xBB and source:byte(3) == 0xBF then
        return source:sub(4)
    end
    return source
end

do
    local ok, result = pcall(function()
        return require("../../sempat_library")
    end)

    if ok then
        SempatLibrary = result
    else
        if cloneref(RunService):IsStudio() then
            SempatLibrary = require(cloneref(ReplicatedStorage):WaitForChild("sempat_library"))
        else
            local okGet, source = pcall(function()
                return game:HttpGet(baseURL .. "/sempat_library.lua")
            end)
            assert(okGet and type(source) == "string", "[sempat/dropzone] failed to load sempat_library")
            source = stripSourceBom(source)
            SempatLibrary = (loadstring or load)(source, "sempat_library")()
        end
    end
end

local function mountNotify(opts)
    SempatLibrary:Notify({
        Title = opts.Title,
        Content = opts.Content,
        Duration = opts.Duration or 4,
    })
end

-- */  Local Player Tab (module)  /* --
local LOCAL_PLAYER_TAB_REPO = baseURL .. "/tabs/rayfield/local_player_tab.lua"
local function loadCreateLocalPlayerTab(repoUrl)
    local okReq, mod = pcall(function()
        return require("../../tabs/rayfield/local_player_tab")
    end)
    if okReq and type(mod) == "function" then
        return mod
    end

    local okHttp, source = pcall(function()
        return game:HttpGet(repoUrl)
    end)
    if not okHttp or type(source) ~= "string" or #source < 64 then
        warn("[Local Player] HttpGet failed:", tostring(source))
        return nil
    end

    source = stripSourceBom(source)

    local chunk, compileErr
    if type(load) == "function" then
        local okLoad
        okLoad, chunk = pcall(function()
            return load(source, "local_player_tab")
        end)
        if not okLoad then
            compileErr = chunk
            chunk = nil
        end
    end
    if type(chunk) ~= "function" and type(loadstring) == "function" then
        chunk, compileErr = loadstring(source)
    end
    if type(chunk) ~= "function" then
        warn("[Local Player] compile failed:", tostring(compileErr))
        return nil
    end

    local okRun, result = pcall(chunk)
    if not okRun then
        warn("[Local Player] module execute failed:", tostring(result))
        return nil
    end
    if type(result) ~= "function" then
        warn("[Local Player] module must return a function, got", type(result))
        return nil
    end
    return result
end

local createLocalPlayerTab = loadCreateLocalPlayerTab(LOCAL_PLAYER_TAB_REPO)
if not createLocalPlayerTab then
    createLocalPlayerTab = function(_windowRef, notifyFn, _options)
        notifyFn({ Title = "Local Player", Content = "Failed to load Local Player Tab module" })
    end
end

-- */  Objects Tab (module)  /* --
local OBJECTS_TAB_REPO = baseURL .. "/tabs/rayfield/objects_tab.lua"
local function loadCreateObjectsTab(repoUrl)
    local okReq, mod = pcall(function()
        return require("../../tabs/rayfield/objects_tab")
    end)
    if okReq and type(mod) == "function" then
        return mod
    end

    local okHttp, source = pcall(function()
        return game:HttpGet(repoUrl)
    end)
    if not okHttp or type(source) ~= "string" or #source < 64 then
        warn("[Objects] HttpGet failed:", tostring(source))
        return nil
    end

    source = stripSourceBom(source)

    local chunk, compileErr
    if type(load) == "function" then
        local okLoad
        okLoad, chunk = pcall(function()
            return load(source, "objects_tab")
        end)
        if not okLoad then
            compileErr = chunk
            chunk = nil
        end
    end
    if type(chunk) ~= "function" and type(loadstring) == "function" then
        chunk, compileErr = loadstring(source)
    end
    if type(chunk) ~= "function" then
        warn("[Objects] compile failed:", tostring(compileErr))
        return nil
    end

    local okRun, result = pcall(chunk)
    if not okRun then
        warn("[Objects] module execute failed:", tostring(result))
        return nil
    end
    if type(result) ~= "function" then
        warn("[Objects] module must return a function, got", type(result))
        return nil
    end
    return result
end

local createObjectsTab = loadCreateObjectsTab(OBJECTS_TAB_REPO)
if not createObjectsTab then
    createObjectsTab = function(_windowRef, notifyFn, _options)
        notifyFn({ Title = "Objects", Content = "Failed to load Objects Tab module" })
    end
end

-- */  Teleport Tab (module)  /* --
local TELEPORT_TAB_REPO = baseURL .. "/tabs/rayfield/teleport_tab.lua"
local function loadCreateTeleportTab(repoUrl)
    local okReq, mod = pcall(function()
        return require("../../tabs/rayfield/teleport_tab")
    end)
    if okReq and type(mod) == "function" then
        return mod
    end

    local okHttp, source = pcall(function()
        return game:HttpGet(repoUrl)
    end)
    if not okHttp or type(source) ~= "string" or #source < 64 then
        warn("[Teleport Tab] HttpGet failed:", tostring(source))
        return nil
    end

    source = stripSourceBom(source)

    local chunk, compileErr
    if type(load) == "function" then
        local okLoad
        okLoad, chunk = pcall(function()
            return load(source, "teleport_tab")
        end)
        if not okLoad then
            compileErr = chunk
            chunk = nil
        end
    end
    if type(chunk) ~= "function" and type(loadstring) == "function" then
        chunk, compileErr = loadstring(source)
    end
    if type(chunk) ~= "function" then
        warn("[Teleport Tab] compile failed:", tostring(compileErr))
        return nil
    end

    local okRun, result = pcall(chunk)
    if not okRun then
        warn("[Teleport Tab] module execute failed:", tostring(result))
        return nil
    end
    if type(result) ~= "function" then
        warn("[Teleport Tab] module must return a function, got", type(result))
        return nil
    end
    return result
end

local createTeleportTab = loadCreateTeleportTab(TELEPORT_TAB_REPO)
if not createTeleportTab then
    createTeleportTab = function(_windowRef, notifyFn, _options)
        notifyFn({ Title = "Teleport", Content = "Failed to load Teleport Tab module" })
    end
end

-- */  Recording Tab (module)  /* --
local RECORDING_TAB_REPO = baseURL .. "/tabs/rayfield/recording_tab.lua"
local function loadCreateRecordingTab(repoUrl)
    local okReq, mod = pcall(function()
        return require("../../tabs/rayfield/recording_tab")
    end)
    if okReq and type(mod) == "function" then
        return mod
    end

    local okHttp, source = pcall(function()
        return game:HttpGet(repoUrl)
    end)
    if not okHttp or type(source) ~= "string" or #source < 64 then
        warn("[Recording Tab] HttpGet failed:", tostring(source))
        return nil
    end

    source = stripSourceBom(source)

    local chunk, compileErr
    if type(load) == "function" then
        local okLoad
        okLoad, chunk = pcall(function()
            return load(source, "recording_tab")
        end)
        if not okLoad then
            compileErr = chunk
            chunk = nil
        end
    end
    if type(chunk) ~= "function" and type(loadstring) == "function" then
        chunk, compileErr = loadstring(source)
    end
    if type(chunk) ~= "function" then
        warn("[Recording Tab] compile failed:", tostring(compileErr))
        return nil
    end

    local okRun, result = pcall(chunk)
    if not okRun then
        warn("[Recording Tab] module execute failed:", tostring(result))
        return nil
    end
    if type(result) ~= "function" then
        warn("[Recording Tab] module must return a function, got", type(result))
        return nil
    end
    return result
end

local createRecordingTab = loadCreateRecordingTab(RECORDING_TAB_REPO)
if not createRecordingTab then
    createRecordingTab = function(_windowRef, notifyFn, _options)
        notifyFn({ Title = "Recording", Content = "Failed to load Recording Tab module" })
    end
end

-- */  Config Tab (module)  /* --
local CONFIG_TAB_REPO = baseURL .. "/tabs/rayfield/config_tab.lua"
local function loadCreateConfigTab(repoUrl)
    local okReq, mod = pcall(function()
        return require("../../tabs/rayfield/config_tab")
    end)
    if okReq and type(mod) == "function" then
        return mod
    end

    local okHttp, source = pcall(function()
        return game:HttpGet(repoUrl)
    end)
    if not okHttp or type(source) ~= "string" or #source < 64 then
        warn("[Config Tab] HttpGet failed:", tostring(source))
        return nil
    end

    source = stripSourceBom(source)

    local chunk, compileErr
    if type(load) == "function" then
        local okLoad
        okLoad, chunk = pcall(function()
            return load(source, "config_tab")
        end)
        if not okLoad then
            compileErr = chunk
            chunk = nil
        end
    end
    if type(chunk) ~= "function" and type(loadstring) == "function" then
        chunk, compileErr = loadstring(source)
    end
    if type(chunk) ~= "function" then
        warn("[Config Tab] compile failed:", tostring(compileErr))
        return nil
    end

    local okRun, result = pcall(chunk)
    if not okRun then
        warn("[Config Tab] module execute failed:", tostring(result))
        return nil
    end
    if type(result) ~= "function" then
        warn("[Config Tab] module must return a function, got", type(result))
        return nil
    end
    return result
end

local createConfigTab = loadCreateConfigTab(CONFIG_TAB_REPO)
if not createConfigTab then
    createConfigTab = function(_windowRef, notifyFn, _options)
        notifyFn({ Title = "Config", Content = "Failed to load Config Tab module" })
    end
end

-- */  Window  /* --
local Window = SempatLibrary:CreateWindow({
    Name = "sempatpanick | Dropzone",
    LoadingTitle = "sempatpanick",
    LoadingSubtitle = "Sempat UI • Dropzone",
    ToggleUIKeybind = "K",
    WindowTransparency = 30,
    Icon = "https://dadang.id/sempatpanick-icon.png",
    ConfigurationSaving = {
        Enabled = true,
        AutoSave = false,
        AutoLoad = false,
        FolderName = "sempatpanick",
        FileName = "dropzone",
    },
})

-- */  Local Player Tab  /* --
local function getDropzoneEspBotTargets()
    local live = Workspace:FindFirstChild("Live")
    if not live then
        return {}
    end

    local localChar = LocalPlayer and LocalPlayer.Character
    local myTeamId = localChar and localChar:GetAttribute("TeamId")
    local targets = {}

    for _, child in ipairs(live:GetChildren()) do
        if
            child:IsA("Model")
            and child ~= localChar
            and child:GetAttribute("IsBot") == true
            and child:GetAttribute("Eliminated") ~= true
            and not Players:GetPlayerFromCharacter(child)
        then
            local humanoid = child:FindFirstChildOfClass("Humanoid")
            local root = child:FindFirstChild("HumanoidRootPart")
            if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
                local displayName = child:GetAttribute("DisplayName")
                if type(displayName) ~= "string" or displayName == "" then
                    displayName = child.Name
                end
                local isTeammate = myTeamId ~= nil and child:GetAttribute("TeamId") == myTeamId
                table.insert(targets, {
                    key = child,
                    character = child,
                    root = root,
                    name = "[BOT] " .. displayName,
                    color = isTeammate and Color3.fromRGB(64, 196, 255) or Color3.fromRGB(255, 165, 50),
                })
            end
        end
    end

    return targets
end

createLocalPlayerTab(Window, mountNotify, {
    flagsPrefix = "lp",
    tabIcon = "user",
    espExtraTargets = {
        toggleName = "ESP Include Bots",
        toggleFlagSuffix = "espIncludeBots",
        defaultEnabled = false,
        getTargets = getDropzoneEspBotTargets,
    },
})

-- */  Main Tab  /* --
local function createMainTab()
    local MainTab = Window:CreateTab("Main", "crosshair")

    local AIMBOT_PRE_STEP_NAME = "SempatDropzoneAimbotPre"
    local AIMBOT_POST_STEP_NAME = "SempatDropzoneAimbotPost"
    local AIMBOT_FOV_GUI_NAME = "SempatDropzoneAimbotFov"
    local AIMBOT_MAX_DISTANCE = 2800
    local BALLISTICS_GRAVITY = 27.250000000000004
    local BALLISTICS_METERS_PER_STUD = 0.36
    local AIMBOT_TARGET_OPTIONS = {
        "Head",
        "Neck",
        "Body",
        "Left Arm",
        "Right Arm",
        "Left Legs",
        "Right Legs",
    }

    local AIMBOT_PRIORITY_OPTIONS = {
        "Crosshair",
        "Nearby",
        "Lowest HP",
        "Players First",
        "Knocked First",
    }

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
    }

    local CHARACTER_CAMERA_MODES = {
        TPP = true,
        FPP = true,
        Aim = true,
        ADS = true,
    }

    local aimbotEnabled = false
    local aimbotWallCheck = true
    local aimbotBulletDrop = true
    local aimbotTargetPart = "Head"
    local aimbotTargetPriority = "Crosshair"
    local aimbotFovRadius = 120
    local aimbotFovTransparency = 0.25
    local aimbotFovLineWidth = 2
    local lockedTargetModel = nil
    local pendingFallbackTargetPos = nil
    local cameraClientService = nil
    local lastCameraResolveTry = 0
    local weaponClientService = nil
    local lastWeaponResolveTry = 0
    local fovGui = nil
    local fovFrame = nil
    local fovStroke = nil
    local protectGui = protectgui or (syn and syn.protect_gui) or function() end

    local function dropdownFirst(valueOrTable)
        if type(valueOrTable) == "table" then
            return valueOrTable[1]
        end
        return valueOrTable
    end

    local function parseSliderNumber(value)
        local n = tonumber(value)
        if not n and type(value) == "table" then
            n = tonumber(value[1])
        end
        return n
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

    local function ensureFovCircle()
        if fovGui and fovGui.Parent and fovFrame and fovFrame.Parent and fovStroke and fovStroke.Parent then
            return true
        end

        local parent = getOverlayGuiParent()
        if not parent then
            return false
        end

        local stale = parent:FindFirstChild(AIMBOT_FOV_GUI_NAME)
        if stale then
            pcall(function()
                stale:Destroy()
            end)
        end

        local gui = Instance.new("ScreenGui")
        gui.Name = AIMBOT_FOV_GUI_NAME
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 100
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        gui.Enabled = aimbotEnabled

        local frame = Instance.new("Frame")
        frame.Name = "FovCircle"
        frame.AnchorPoint = Vector2.new(0.5, 0.5)
        frame.Position = UDim2.fromScale(0.5, 0.5)
        frame.Size = UDim2.fromOffset(aimbotFovRadius * 2, aimbotFovRadius * 2)
        frame.BackgroundTransparency = 1
        frame.BorderSizePixel = 0
        frame.Active = false
        frame.Selectable = false
        frame.Parent = gui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = frame

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(255, 255, 255)
        stroke.Thickness = aimbotFovLineWidth
        stroke.Transparency = aimbotFovTransparency
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Parent = frame

        pcall(protectGui, gui)
        gui.Parent = parent

        fovGui = gui
        fovFrame = frame
        fovStroke = stroke
        return true
    end

    local function updateFovCircleVisuals()
        if aimbotEnabled then
            if not ensureFovCircle() then
                return
            end
        elseif not (fovGui and fovGui.Parent) then
            return
        end

        if fovGui then
            fovGui.Enabled = aimbotEnabled
        end
        if fovFrame then
            local diameter = math.max(2, math.floor(aimbotFovRadius * 2 + 0.5))
            fovFrame.Size = UDim2.fromOffset(diameter, diameter)
        end
        if fovStroke then
            fovStroke.Transparency = math.clamp(aimbotFovTransparency, 0, 1)
            fovStroke.Thickness = math.max(0.5, aimbotFovLineWidth)
        end
    end

    local function getScreenDistanceInFov(camera, worldPos, centerX, centerY, maxRadius)
        local screenPos = camera:WorldToViewportPoint(worldPos)
        if screenPos.Z <= 0 then
            return nil
        end
        local dx = screenPos.X - centerX
        local dy = screenPos.Y - centerY
        local screenDist = math.sqrt(dx * dx + dy * dy)
        if screenDist > maxRadius then
            return nil
        end
        return screenDist
    end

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

    -- Exact inverse of Dropzone's Ballistics.position + WeaponClientService zeroAngle elevation
    local function computeBallisticsAim(camPos, targetPos)
        local directDiff = targetPos - camPos
        local directDist = directDiff.Magnitude
        if directDist < 0.01 then
            return nil, targetPos
        end
        local directDir = directDiff / directDist

        if not aimbotBulletDrop then
            return directDir, targetPos
        end

        local v0, drag, zeroMeters = getActiveWeaponBallistics()
        if not v0 then
            return directDir, targetPos
        end

        local aimPoint = targetPos
        for _ = 1, 4 do
            local t = ballisticsTimeFor(v0, drag, (aimPoint - camPos).Magnitude)
            if not t then
                return directDir, targetPos
            end
            aimPoint = targetPos + Vector3.new(0, 0.5 * BALLISTICS_GRAVITY * t * t, 0)
        end

        local reqDiff = aimPoint - camPos
        if reqDiff.Magnitude < 0.001 then
            return directDir, targetPos
        end
        local reqFireDir = reqDiff.Unit

        local zeroStuds = zeroMeters / BALLISTICS_METERS_PER_STUD
        local tZero = ballisticsTimeFor(v0, drag, zeroStuds)
        local zeroAngle = (tZero and zeroStuds > 0) and math.atan2(0.5 * BALLISTICS_GRAVITY * tZero * tZero, zeroStuds) or 0
        local camDir = ballisticsElevate(reqFireDir, -zeroAngle)

        return camDir, camPos + camDir * directDist
    end

    local function isSameTeam(localCharacter, targetCharacter)
        if not targetCharacter then
            return true
        end
        if localCharacter and targetCharacter == localCharacter then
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
        if model:GetAttribute("Eliminated") == true then
            return false
        end
        if model:GetAttribute("Deploy") == "Plane" then
            return false
        end
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            return false
        end
        return true
    end

    -- Maps Dropzone's R6 Hitbox zones (Hitbox.lua): Neck is the lower section of Head (normalized Y < -0.5)
    local function getTargetPartPosition(character, targetName)
        local key = string.lower(tostring(targetName or "head"))
        local part = nil
        local localOffset = nil

        if key == "head" then
            part = character:FindFirstChild("Head")
            if part and part:IsA("BasePart") then
                localOffset = Vector3.new(0, part.Size.Y * 0.1, 0)
            end
        elseif key == "neck" then
            part = character:FindFirstChild("Head")
            if part and part:IsA("BasePart") then
                localOffset = Vector3.new(0, -part.Size.Y * 0.35, 0)
            else
                part = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
                if part and part:IsA("BasePart") then
                    localOffset = Vector3.new(0, part.Size.Y * 0.45, 0)
                end
            end
        elseif key == "body" then
            part = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
            if part and part:IsA("BasePart") then
                localOffset = Vector3.new(0, part.Size.Y * 0.15, 0)
            end
        elseif key == "left arm" then
            part = character:FindFirstChild("Left Arm") or character:FindFirstChild("LeftUpperArm")
        elseif key == "right arm" then
            part = character:FindFirstChild("Right Arm") or character:FindFirstChild("RightUpperArm")
        elseif key == "left legs" then
            part = character:FindFirstChild("Left Leg") or character:FindFirstChild("LeftUpperLeg")
        elseif key == "right legs" then
            part = character:FindFirstChild("Right Leg") or character:FindFirstChild("RightUpperLeg")
        end

        if not (part and part:IsA("BasePart")) then
            part = character:FindFirstChild("Torso")
                or character:FindFirstChild("UpperTorso")
                or character:FindFirstChild("Head")
                or character:FindFirstChild("HumanoidRootPart")
            localOffset = nil
        end

        if not (part and part:IsA("BasePart")) then
            return nil
        end

        if localOffset then
            return part.CFrame:PointToWorldSpace(localOffset)
        end
        return part.Position
    end

    local function findCharacterModel(inst)
        local current = inst and inst.Parent
        for _ = 1, 6 do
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

    local function isBreakableGlass(part)
        if not (part and part:IsA("BasePart")) or part:IsA("Terrain") then
            return false
        end
        if part:GetAttribute("VehGlass") == true or part:GetAttribute("Glass") == true then
            return true
        end
        if part.Material == Enum.Material.Glass then
            return true
        end
        local okTag, hasGlassTag = pcall(function()
            return part:HasTag("Glass")
        end)
        if okTag and hasGlassTag then
            return true
        end
        local parent = part.Parent
        if parent and parent.Name == "GlassCollision" then
            return true
        end
        return false
    end

    local function shouldPassThroughObstacle(hitPart)
        if not (hitPart and hitPart:IsA("BasePart")) or hitPart:IsA("Terrain") then
            return false
        end
        if isBreakableGlass(hitPart) then
            return true
        end
        if hitPart:GetAttribute("VehSoft") == true then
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

    local function hasClearLineOfSight(origin, targetPos, targetCharacter, baseIgnoreList)
        local delta = targetPos - origin
        if delta.Magnitude <= 0.5 then
            return true
        end

        local ignoreList = table.clone(baseIgnoreList)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = true
        pcall(function()
            params.RespectCanCollide = true
        end)

        for _ = 1, 10 do
            params.FilterDescendantsInstances = ignoreList
            local result = Workspace:Raycast(origin, delta, params)
            if not result then
                return true
            end
            local hitPart = result.Instance
            if hitPart:IsDescendantOf(targetCharacter) then
                return true
            end
            if shouldPassThroughObstacle(hitPart) then
                table.insert(ignoreList, hitPart)
            else
                return false
            end
        end

        return false
    end

    local function isTargetVisible(camPos, targetPos, targetCharacter, localCharacter)
        local baseIgnore = {}
        local currentCam = Workspace.CurrentCamera
        if currentCam then
            table.insert(baseIgnore, currentCam)
        end
        for _, folderName in ipairs(EXCLUDED_WORLD_FOLDERS) do
            local folder = Workspace:FindFirstChild(folderName)
            if folder then
                table.insert(baseIgnore, folder)
            end
        end
        if targetCharacter then
            table.insert(baseIgnore, targetCharacter)
        end
        if localCharacter then
            table.insert(baseIgnore, localCharacter)
            local humanoid = localCharacter:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.SeatPart then
                local vehicleModel = humanoid.SeatPart:FindFirstAncestorOfClass("Model")
                if vehicleModel and vehicleModel ~= localCharacter then
                    table.insert(baseIgnore, vehicleModel)
                end
            end
        end

        if not hasClearLineOfSight(camPos, targetPos, targetCharacter, baseIgnore) then
            return false
        end

        -- In TPP the camera can peek around a wall while the character is still behind cover;
        -- also verify clear line-of-sight from the character's head/eye position.
        if localCharacter then
            local head = localCharacter:FindFirstChild("Head")
            if head and head:IsA("BasePart") then
                local headPos = head.Position
                if (headPos - camPos).Magnitude > 0.8 then
                    if not hasClearLineOfSight(headPos, targetPos, targetCharacter, baseIgnore) then
                        return false
                    end
                end
            end
        end

        return true
    end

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

    local function collectEnemyCandidates(localCharacter)
        local list = {}
        local seen = {}

        local liveFolder = Workspace:FindFirstChild("Live")
        if liveFolder then
            for _, child in ipairs(liveFolder:GetChildren()) do
                if child:IsA("Model") and not seen[child] then
                    seen[child] = true
                    if isValidEnemyCharacter(localCharacter, child) then
                        table.insert(list, child)
                    end
                end
            end
        end

        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local char = player.Character
                if char and not seen[char] then
                    seen[char] = true
                    if isValidEnemyCharacter(localCharacter, char) then
                        table.insert(list, char)
                    end
                end
            end
        end

        return list
    end

    local function getEnemyHealth(model)
        if model:GetAttribute("Knocked") == true then
            local knockHp = model:GetAttribute("KnockHP")
            if type(knockHp) == "number" then
                return knockHp
            end
        end
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        return humanoid and humanoid.Health or math.huge
    end

    local function scoreEnemyCandidate(enemyModel, screenDist, worldDist)
        local mode = string.lower(tostring(aimbotTargetPriority or "crosshair"))
        local knocked = enemyModel:GetAttribute("Knocked") == true

        if mode == "nearby" then
            return 0, worldDist, screenDist
        elseif mode == "lowest hp" then
            return 0, getEnemyHealth(enemyModel), screenDist
        elseif mode == "players first" then
            local isBot = enemyModel:GetAttribute("IsBot") == true
            return isBot and 1 or 0, screenDist, worldDist
        elseif mode == "knocked first" then
            return knocked and 0 or 1, screenDist, worldDist
        end

        return knocked and 1 or 0, screenDist, worldDist
    end

    local function isBetterCandidate(bucket, primary, secondary, bestBucket, bestPrimary, bestSecondary)
        if bucket ~= bestBucket then
            return bucket < bestBucket
        end
        if primary ~= bestPrimary then
            return primary < bestPrimary
        end
        return secondary < bestSecondary
    end

    local function resolveBestEnemyTarget(camera, localCharacter, camPos)
        local viewportSize = camera.ViewportSize
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5

        if lockedTargetModel and isValidEnemyCharacter(localCharacter, lockedTargetModel) then
            local lockedPos = getTargetPartPosition(lockedTargetModel, aimbotTargetPart)
            if lockedPos then
                local dist = (lockedPos - camPos).Magnitude
                if dist > 1 and dist <= AIMBOT_MAX_DISTANCE then
                    local screenDist = getScreenDistanceInFov(camera, lockedPos, centerX, centerY, aimbotFovRadius)
                    if not screenDist and aimbotBulletDrop then
                        local _, compensatedLockedPos = computeBallisticsAim(camPos, lockedPos)
                        screenDist = getScreenDistanceInFov(camera, compensatedLockedPos, centerX, centerY, aimbotFovRadius)
                    end
                    if screenDist and (not aimbotWallCheck or isTargetVisible(camPos, lockedPos, lockedTargetModel, localCharacter)) then
                        return lockedTargetModel, lockedPos
                    end
                end
            end
        end

        lockedTargetModel = nil

        local bestModel = nil
        local bestPos = nil
        local bestBucket = math.huge
        local bestPrimary = math.huge
        local bestSecondary = math.huge

        for _, enemyModel in ipairs(collectEnemyCandidates(localCharacter)) do
            local targetPos = getTargetPartPosition(enemyModel, aimbotTargetPart)
            if targetPos then
                local dist = (targetPos - camPos).Magnitude
                if dist > 1 and dist <= AIMBOT_MAX_DISTANCE then
                    local screenDist = getScreenDistanceInFov(camera, targetPos, centerX, centerY, aimbotFovRadius)
                    if screenDist then
                        local bucket, primary, secondary = scoreEnemyCandidate(enemyModel, screenDist, dist)
                        if
                            isBetterCandidate(bucket, primary, secondary, bestBucket, bestPrimary, bestSecondary)
                            and (not aimbotWallCheck or isTargetVisible(camPos, targetPos, enemyModel, localCharacter))
                        then
                            bestBucket = bucket
                            bestPrimary = primary
                            bestSecondary = secondary
                            bestModel = enemyModel
                            bestPos = targetPos
                        end
                    end
                end
            end
        end

        lockedTargetModel = bestModel
        return bestModel, bestPos
    end

    local function canRunAimbotNow(localCharacter, camService)
        if not aimbotEnabled then
            return false
        end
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

    local function stepAimbotPre()
        pendingFallbackTargetPos = nil

        local camera = Workspace.CurrentCamera
        if not camera then
            lockedTargetModel = nil
            return
        end

        local localCharacter = LocalPlayer.Character
        local camService = resolveCameraClientService()
        if not canRunAimbotNow(localCharacter, camService) then
            lockedTargetModel = nil
            return
        end

        local camPos = getAimCameraRay(camService, camera)
        local targetModel, targetPos = resolveBestEnemyTarget(camera, localCharacter, camPos)
        if not (targetModel and targetPos) then
            return
        end

        local aimDir, compensatedTargetPos = computeBallisticsAim(camPos, targetPos)
        if not aimDir then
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
                local targetYaw = math.deg(math.atan2(-aimDir.X, -aimDir.Z))
                local targetPitch = math.deg(math.asin(math.clamp(aimDir.Y, -1, 1)))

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
            pendingFallbackTargetPos = compensatedTargetPos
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
        if (targetPos - camPos).Magnitude > 0.01 then
            camera.CFrame = CFrame.lookAt(camPos, targetPos)
        end
    end

    local function stopAimbotLoop()
        lockedTargetModel = nil
        pendingFallbackTargetPos = nil
        pcall(function()
            RunService:UnbindFromRenderStep(AIMBOT_PRE_STEP_NAME)
        end)
        pcall(function()
            RunService:UnbindFromRenderStep(AIMBOT_POST_STEP_NAME)
        end)
    end

    local function startAimbotLoop()
        stopAimbotLoop()
        RunService:BindToRenderStep(AIMBOT_PRE_STEP_NAME, Enum.RenderPriority.Camera.Value, stepAimbotPre)
        RunService:BindToRenderStep(AIMBOT_POST_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, stepAimbotPost)
    end

    MainTab:CreateSection("Aimbot")

    MainTab:CreateToggle({
        Name = "Aimbot",
        Flag = "dropzone_aimbot_enabled",
        CurrentValue = false,
        Callback = function(enabled)
            aimbotEnabled = enabled == true
            updateFovCircleVisuals()
            if aimbotEnabled then
                startAimbotLoop()
                mountNotify({
                    Title = "Aimbot",
                    Content = "Enabled (hold RMB to lock on " .. aimbotTargetPart .. " inside FOV)",
                })
            else
                stopAimbotLoop()
                mountNotify({
                    Title = "Aimbot",
                    Content = "Disabled",
                })
            end
        end,
    })

    MainTab:CreateDropdown({
        Name = "Target",
        Flag = "dropzone_aimbot_target",
        Options = AIMBOT_TARGET_OPTIONS,
        CurrentOption = { aimbotTargetPart },
        MultipleOptions = false,
        Callback = function(value)
            local picked = dropdownFirst(value)
            if type(picked) == "string" and #picked > 0 then
                aimbotTargetPart = picked
            end
        end,
    })

    MainTab:CreateDropdown({
        Name = "Target Priority",
        Flag = "dropzone_aimbot_priority",
        Options = AIMBOT_PRIORITY_OPTIONS,
        CurrentOption = { aimbotTargetPriority },
        MultipleOptions = false,
        Callback = function(value)
            local picked = dropdownFirst(value)
            if type(picked) == "string" and #picked > 0 then
                aimbotTargetPriority = picked
                lockedTargetModel = nil
            end
        end,
    })

    MainTab:CreateToggle({
        Name = "Ignore Behind Objects",
        Flag = "dropzone_aimbot_wall_check",
        CurrentValue = aimbotWallCheck,
        Callback = function(enabled)
            aimbotWallCheck = enabled == true
            if aimbotWallCheck then
                lockedTargetModel = nil
            end
        end,
    })

    MainTab:CreateToggle({
        Name = "Bullet Drop Compensation",
        Flag = "dropzone_aimbot_bullet_drop",
        CurrentValue = aimbotBulletDrop,
        Callback = function(enabled)
            aimbotBulletDrop = enabled == true
        end,
    })

    MainTab:CreateSlider({
        Name = "FOV Radius",
        Flag = "dropzone_aimbot_fov_radius",
        Range = { 20, 500 },
        Increment = 5,
        Suffix = "px",
        CurrentValue = aimbotFovRadius,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimbotFovRadius = math.clamp(parsed, 20, 500)
                updateFovCircleVisuals()
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "FOV Transparency",
        Flag = "dropzone_aimbot_fov_transparency",
        Range = { 0, 1 },
        Increment = 0.05,
        Suffix = "",
        CurrentValue = aimbotFovTransparency,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimbotFovTransparency = math.clamp(parsed, 0, 1)
                updateFovCircleVisuals()
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "FOV Line Width",
        Flag = "dropzone_aimbot_fov_line_width",
        Range = { 1, 10 },
        Increment = 0.5,
        Suffix = "px",
        CurrentValue = aimbotFovLineWidth,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimbotFovLineWidth = math.clamp(parsed, 1, 10)
                updateFovCircleVisuals()
            end
        end,
    })
end
createMainTab()

-- */  Teleport Tab  /* --
createTeleportTab(Window, mountNotify, { flagsPrefix = "dropzone", tabIcon = "map-pin" })

-- */  Objects Tab  /* --
createObjectsTab(Window, mountNotify, {
    replicatedStorage = ReplicatedStorage,
    tabIcon = "boxes",
})

-- */  Recording Tab  /* --
createRecordingTab(Window, mountNotify, {
    gamePath = "sempatpanick/dropzone",
    tabIcon = "video",
})

-- */  Config Tab  /* --
createConfigTab(Window, mountNotify, {
    configDir = "sempatpanick/dropzone",
    rayfieldLibrary = SempatLibrary,
    tabIcon = "settings",
})
