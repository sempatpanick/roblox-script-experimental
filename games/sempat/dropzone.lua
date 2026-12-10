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

-- */  Aim Humanizer (module)  /* --
local aimHumanizerMod
do
    local loadFn = shared.__sempatpanick_load_function_module
    if type(loadFn) == "function" then
        local okMod, mod = pcall(loadFn, "player/aim_humanizer")
        if okMod and type(mod) == "table" and type(mod.new) == "function" then
            aimHumanizerMod = mod
        end
    end
    if not aimHumanizerMod then
        local okReq, mod = pcall(function()
            return require("../../functions/player/aim_humanizer")
        end)
        if okReq and type(mod) == "table" and type(mod.new) == "function" then
            aimHumanizerMod = mod
        end
    end
    if not aimHumanizerMod then
        local okHttp, source = pcall(function()
            return game:HttpGet(baseURL .. "/functions/player/aim_humanizer.lua")
        end)
        if okHttp and type(source) == "string" and #source > 16 then
            source = stripSourceBom(source)
            local chunk = (loadstring or load)(source, "functions/player/aim_humanizer")
            if type(chunk) == "function" then
                local okRun, mod = pcall(chunk)
                if okRun and type(mod) == "table" and type(mod.new) == "function" then
                    aimHumanizerMod = mod
                end
            end
        end
    end
    if not aimHumanizerMod then
        aimHumanizerMod = {
            new = function()
                local stub = { config = { smoothness = 0, maxTurnSpeed = 360, switchDelayMs = 0, microSway = 0, deadzoneDeg = 0 } }
                function stub:reset() end
                function stub:notifyTargetLost() end
                function stub:canAcquireNewTarget() return true end
                function stub:notifyTargetActive() end
                function stub:applyMicroSway(_camPos, pos) return pos end
                function stub:steerDirection(_cur, dst) return dst end
                function stub:resolveNearestZonePos(char, getPos) return getPos(char, "Head"), "Head", 0 end
                return stub
            end,
        }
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
local function resolveDropzonePlayerCharacter(player)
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
            if child:IsA("Model") then
                if (uid and child:GetAttribute("UserId") == uid) or child.Name == pname then
                    return child
                end
            end
        end
    end
    return nil
end

local function resolveLocalCharacter()
    return resolveDropzonePlayerCharacter(LocalPlayer)
end

local function isDropzoneTeammatePlayer(player, character)
    if not player or player == LocalPlayer then
        return true
    end
    local localChar = resolveLocalCharacter()
    if localChar and character then
        local myTeamId = localChar:GetAttribute("TeamId")
        local targetTeamId = character:GetAttribute("TeamId")
        if myTeamId ~= nil and targetTeamId ~= nil then
            return myTeamId == targetTeamId
        end
    end
    if LocalPlayer and LocalPlayer.Team ~= nil and player.Team ~= nil then
        return player.Team == LocalPlayer.Team
    end
    return false
end

local function dropzoneEspPlayerFilter(_player, character)
    if not (character and character.Parent) then
        return false
    end
    if character:GetAttribute("Eliminated") == true then
        return false
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0
end

local function getDropzoneEspBotTargets(ctx)
    local live = Workspace:FindFirstChild("Live")
    if not live then
        return {}
    end

    local localChar = resolveLocalCharacter()
    local myTeamId = localChar and localChar:GetAttribute("TeamId")
    local enemyOnly = type(ctx) ~= "table" or ctx.enemyOnly ~= false
    local targets = {}

    for _, child in ipairs(live:GetChildren()) do
        if
            child:IsA("Model")
            and child ~= localChar
            and child:GetAttribute("UserId") ~= LocalPlayer.UserId
            and child:GetAttribute("IsBot") == true
            and child:GetAttribute("Eliminated") ~= true
            and not Players:GetPlayerFromCharacter(child)
        then
            local humanoid = child:FindFirstChildOfClass("Humanoid")
            local root = child:FindFirstChild("HumanoidRootPart")
                or child.PrimaryPart
                or child:FindFirstChild("Torso")
                or child:FindFirstChild("Head")
            if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
                local isTeammate = myTeamId ~= nil and child:GetAttribute("TeamId") == myTeamId
                if not (enemyOnly and isTeammate) then
                    local displayName = child:GetAttribute("DisplayName")
                    if type(displayName) ~= "string" or displayName == "" then
                        displayName = child.Name
                    end
                    table.insert(targets, {
                        key = child,
                        character = child,
                        root = root,
                        name = "[BOT] " .. displayName,
                        color = isTeammate and Color3.fromRGB(64, 196, 255) or Color3.fromRGB(255, 165, 50),
                        isTeammate = isTeammate,
                    })
                end
            end
        end
    end

    return targets
end

createLocalPlayerTab(Window, mountNotify, {
    flagsPrefix = "lp",
    tabIcon = "user",
    espResolveCharacter = resolveDropzonePlayerCharacter,
    espEnemyOnly = {
        defaultEnabled = true,
        isTeammate = isDropzoneTeammatePlayer,
    },
    espPlayerFilter = dropzoneEspPlayerFilter,
    espExtraTargets = {
        toggleName = "ESP Include Bots",
        toggleFlagSuffix = "espIncludeBots",
        defaultEnabled = false,
        getTargets = getDropzoneEspBotTargets,
    },
    espVisibility = {
        excludedFolders = {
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
        },
        shouldPassThrough = function(hitPart)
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
            return false
        end,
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
        "Nearest",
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
        "PingFX",
        "StreamFocus",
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
    local aimbotMovePrediction = true
    local aimbotPredictionScale = 1.0
    local aimbotTargetPart = "Head"
    local aimbotTargetPriority = "Crosshair"
    local aimbotFovRadius = 120
    local aimbotFovTransparency = 0.25
    local aimbotFovLineWidth = 2
    local lockedTargetModel = nil
    local pendingFallbackTargetPos = nil
    local targetVelTracker = setmetatable({}, { __mode = "k" })
    local aimHumanizer = aimHumanizerMod.new()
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

    local function getTargetVelocity(targetModel, samplePos)
        if not (targetModel and targetModel.Parent and typeof(samplePos) == "Vector3") then
            return Vector3.zero
        end

        local now = os.clock()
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

        -- Damp tiny vertical slope/stair noise on foot, and halve upward jump velocity
        -- (gravity immediately decelerates upward jumps, while falling/parachuting keeps full Y).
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

    -- Exact inverse of Dropzone's Ballistics.position + WeaponClientService zeroAngle elevation,
    -- with iterative moving-target lead prediction.
    local function computeBallisticsAim(camPos, targetPos, targetModel)
        local directDiff = targetPos - camPos
        local directDist = directDiff.Magnitude
        if directDist < 0.01 then
            return nil, targetPos
        end
        local directDir = directDiff / directDist

        if not aimbotBulletDrop and not aimbotMovePrediction then
            return directDir, targetPos
        end

        local v0, drag, zeroMeters = getActiveWeaponBallistics()
        if not v0 then
            return directDir, targetPos
        end

        local targetVel = Vector3.zero
        if aimbotMovePrediction and targetModel then
            targetVel = getTargetVelocity(targetModel, targetPos) * aimbotPredictionScale
        end

        local t = ballisticsTimeFor(v0, drag, directDist)
        if not t then
            return directDir, targetPos
        end

        local aimPoint = targetPos
        for _ = 1, 6 do
            local leadT = math.min(t, 2.5)
            local predictedPos = targetPos + targetVel * leadT
            local dropOffset = aimbotBulletDrop and (0.5 * BALLISTICS_GRAVITY * t * t) or 0
            aimPoint = predictedPos + Vector3.new(0, dropOffset, 0)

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
        local reqFireDir = reqDiff.Unit

        local camDir = reqFireDir
        if aimbotBulletDrop then
            local zeroStuds = zeroMeters / BALLISTICS_METERS_PER_STUD
            local tZero = ballisticsTimeFor(v0, drag, zeroStuds)
            local zeroAngle = (tZero and zeroStuds > 0) and math.atan2(0.5 * BALLISTICS_GRAVITY * tZero * tZero, zeroStuds) or 0
            camDir = ballisticsElevate(reqFireDir, -zeroAngle)
        end

        return camDir, camPos + camDir * directDist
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
                or character.PrimaryPart
                or character:FindFirstChildWhichIsA("BasePart")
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

    local function isTargetVisible(camPos, targetPos, targetCharacter, localCharacter, camService)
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
        -- verify clear line-of-sight from the character's actual eye/head position (accounting for lean/prone).
        if localCharacter then
            local eyePos = nil
            if camService and type(camService.getEye) == "function" then
                local okEye, pos = pcall(camService.getEye, localCharacter)
                if okEye and typeof(pos) == "Vector3" then
                    eyePos = pos
                end
            end
            if not eyePos then
                local head = localCharacter:FindFirstChild("Head")
                if head and head:IsA("BasePart") then
                    eyePos = head.Position
                end
            end
            if eyePos and (eyePos - camPos).Magnitude > 0.8 then
                if not hasClearLineOfSight(eyePos, targetPos, targetCharacter, baseIgnore) then
                    return false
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
                local char = resolveDropzonePlayerCharacter(player)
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

    local function resolveBestEnemyTarget(camera, localCharacter, camPos, camService)
        local viewportSize = camera.ViewportSize
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local isNearestMode = string.lower(tostring(aimbotTargetPart or "head")) == "nearest"

        local function rawScreenDist(pos)
            return getScreenDistanceInFov(camera, pos, centerX, centerY, math.huge)
        end

        if lockedTargetModel and isValidEnemyCharacter(localCharacter, lockedTargetModel) then
            local lockedPos = nil
            local alreadyCheckedVis = false
            if isNearestMode then
                local visFn = aimbotWallCheck and function(pos)
                    return isTargetVisible(camPos, pos, lockedTargetModel, localCharacter, camService)
                end or nil
                lockedPos = aimHumanizer:resolveNearestZonePos(lockedTargetModel, getTargetPartPosition, rawScreenDist, true, visFn)
                alreadyCheckedVis = aimbotWallCheck
            else
                lockedPos = getTargetPartPosition(lockedTargetModel, aimbotTargetPart)
            end
            if lockedPos then
                local dist = (lockedPos - camPos).Magnitude
                if dist > 1 and dist <= AIMBOT_MAX_DISTANCE then
                    local screenDist = getScreenDistanceInFov(camera, lockedPos, centerX, centerY, aimbotFovRadius)
                    if not screenDist and (aimbotBulletDrop or aimbotMovePrediction) then
                        local _, compensatedLockedPos = computeBallisticsAim(camPos, lockedPos, lockedTargetModel)
                        screenDist = getScreenDistanceInFov(camera, compensatedLockedPos, centerX, centerY, aimbotFovRadius)
                    end
                    if screenDist and (alreadyCheckedVis or not aimbotWallCheck or isTargetVisible(camPos, lockedPos, lockedTargetModel, localCharacter, camService)) then
                        aimHumanizer:notifyTargetActive(lockedTargetModel)
                        return lockedTargetModel, lockedPos
                    end
                end
            end
        end

        if lockedTargetModel ~= nil then
            lockedTargetModel = nil
            aimHumanizer:notifyTargetLost()
        end

        if not aimHumanizer:canAcquireNewTarget() then
            return nil, nil
        end

        local bestModel = nil
        local bestPos = nil
        local bestZone = nil
        local bestBucket = math.huge
        local bestPrimary = math.huge
        local bestSecondary = math.huge

        for _, enemyModel in ipairs(collectEnemyCandidates(localCharacter)) do
            local targetPos = nil
            local pickedZone = nil
            local alreadyCheckedVis = false
            if isNearestMode then
                local visFn = aimbotWallCheck and function(pos)
                    return isTargetVisible(camPos, pos, enemyModel, localCharacter, camService)
                end or nil
                targetPos, pickedZone = aimHumanizer:resolveNearestZonePos(enemyModel, getTargetPartPosition, rawScreenDist, false, visFn)
                alreadyCheckedVis = aimbotWallCheck
            else
                targetPos = getTargetPartPosition(enemyModel, aimbotTargetPart)
            end
            if targetPos then
                local dist = (targetPos - camPos).Magnitude
                if dist > 1 and dist <= AIMBOT_MAX_DISTANCE then
                    local screenDist = getScreenDistanceInFov(camera, targetPos, centerX, centerY, aimbotFovRadius)
                    if screenDist then
                        local bucket, primary, secondary = scoreEnemyCandidate(enemyModel, screenDist, dist)
                        if
                            isBetterCandidate(bucket, primary, secondary, bestBucket, bestPrimary, bestSecondary)
                            and (alreadyCheckedVis or not aimbotWallCheck or isTargetVisible(camPos, targetPos, enemyModel, localCharacter, camService))
                        then
                            bestBucket = bucket
                            bestPrimary = primary
                            bestSecondary = secondary
                            bestModel = enemyModel
                            bestPos = targetPos
                            bestZone = pickedZone
                        end
                    end
                end
            end
        end

        lockedTargetModel = bestModel
        if bestModel then
            aimHumanizer.lockedZone = bestZone
            aimHumanizer:notifyTargetActive(bestModel)
        end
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
            aimHumanizer:reset(true)
            return
        end

        local localCharacter = resolveLocalCharacter()
        local camService = resolveCameraClientService()
        if not canRunAimbotNow(localCharacter, camService) then
            lockedTargetModel = nil
            aimHumanizer:reset(true)
            return
        end

        local camPos, currentLook = getAimCameraRay(camService, camera)
        local targetModel, targetPos = resolveBestEnemyTarget(camera, localCharacter, camPos, camService)
        if not (targetModel and targetPos) then
            return
        end

        local swayedTargetPos = aimHumanizer:applyMicroSway(camPos, targetPos)
        local aimDir, compensatedTargetPos = computeBallisticsAim(camPos, swayedTargetPos, targetModel)
        if not aimDir then
            return
        end

        local steeredDir = aimHumanizer:steerDirection(currentLook, aimDir)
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
        if (targetPos - camPos).Magnitude > 0.01 then
            camera.CFrame = CFrame.lookAt(camPos, targetPos)
        end
    end

    local function stopAimbotLoop()
        lockedTargetModel = nil
        pendingFallbackTargetPos = nil
        table.clear(targetVelTracker)
        aimHumanizer:reset(true)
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

    local aimbotToggle = MainTab:CreateToggle({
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

    MainTab:CreateKeybind({
        Name = "Aimbot Hotkey",
        Content = "Toggle Aimbot on/off (click to change, Backspace to clear)",
        Flag = "dropzone_aimbot_hotkey",
        CurrentKeybind = "T",
        IgnoreGameProcessed = true,
        Callback = function()
            if aimbotToggle and type(aimbotToggle.Set) == "function" then
                aimbotToggle:Set(not aimbotEnabled)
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

    MainTab:CreateToggle({
        Name = "Movement Prediction",
        Flag = "dropzone_aimbot_move_prediction",
        CurrentValue = aimbotMovePrediction,
        Callback = function(enabled)
            aimbotMovePrediction = enabled == true
            if not aimbotMovePrediction then
                table.clear(targetVelTracker)
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "Prediction Scale",
        Flag = "dropzone_aimbot_prediction_scale",
        Range = { 0.1, 2 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = aimbotPredictionScale,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimbotPredictionScale = math.clamp(parsed, 0.1, 2)
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "Aim Smoothness",
        Flag = "dropzone_aimbot_smoothness",
        Range = { 0, 10 },
        Increment = 0.5,
        Suffix = "",
        CurrentValue = aimHumanizer.config.smoothness,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimHumanizer.config.smoothness = math.clamp(parsed, 0, 10)
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "Max Turn Speed",
        Flag = "dropzone_aimbot_max_turn_speed",
        Range = { 60, 1000 },
        Increment = 20,
        Suffix = "°/s",
        CurrentValue = aimHumanizer.config.maxTurnSpeed,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimHumanizer.config.maxTurnSpeed = math.clamp(parsed, 60, 1000)
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "Target Switch Delay",
        Flag = "dropzone_aimbot_switch_delay",
        Range = { 0, 500 },
        Increment = 10,
        Suffix = "ms",
        CurrentValue = aimHumanizer.config.switchDelayMs,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimHumanizer.config.switchDelayMs = math.clamp(parsed, 0, 500)
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "Aim Micro-Sway",
        Flag = "dropzone_aimbot_micro_sway",
        Range = { 0, 1 },
        Increment = 0.05,
        Suffix = "",
        CurrentValue = aimHumanizer.config.microSway,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimHumanizer.config.microSway = math.clamp(parsed, 0, 1)
            end
        end,
    })

    MainTab:CreateSlider({
        Name = "Aim Deadzone",
        Flag = "dropzone_aimbot_deadzone",
        Range = { 0, 2 },
        Increment = 0.05,
        Suffix = "°",
        CurrentValue = aimHumanizer.config.deadzoneDeg,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                aimHumanizer.config.deadzoneDeg = math.clamp(parsed, 0, 2)
            end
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

    local function setupRadarSection()
        local RADAR_LAYER_NAME = "SempatDropzoneRadarLayer"
        local COLOR_PLAYER = Color3.fromRGB(255, 50, 65)
        local COLOR_PLAYER_KNOCKED = Color3.fromRGB(190, 55, 70)
        local COLOR_BOT = Color3.fromRGB(205, 85, 255)
        local COLOR_BOT_KNOCKED = Color3.fromRGB(145, 70, 185)
        local COLOR_STROKE_NORMAL = Color3.fromRGB(0, 0, 0)
        local COLOR_STROKE_KNOCKED = Color3.fromRGB(255, 255, 255)

        local radarEnabled = false
        local radarIncludeBots = false
        local radarConn = nil
        local radarLastUpdate = 0

        local mapRenderCache = nil
        local mapRenderCheckedAt = 0
        local fallbackMapSize = 7164
        local fallbackMapCenterX = 0
        local fallbackMapCenterZ = 0
        local fallbackMapLoaded = false

        local minimapLayer = nil
        local minimapDots = {}
        local fullMapLayer = nil
        local fullMapDots = {}

        local function resolveMapRender()
            if mapRenderCache then
                return mapRenderCache
            end
            local now = os.clock()
            if (now - mapRenderCheckedAt) < 2 then
                return nil
            end
            mapRenderCheckedAt = now

            local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
            local systems = relocated and relocated:FindFirstChild("Systems")
            local gameplay = systems and systems:FindFirstChild("Gameplay")
            local mapSystem = gameplay and gameplay:FindFirstChild("MapSystem")
            local sysPkg = mapSystem and mapSystem:FindFirstChild("SystemPackage")
            local modScript = sysPkg and sysPkg:FindFirstChild("MapRender")
            if modScript and modScript:IsA("ModuleScript") then
                local ok, mod = pcall(require, modScript)
                if ok and type(mod) == "table" and type(mod.toUV) == "function" then
                    mapRenderCache = mod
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

            local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
            local catalogs = relocated and relocated:FindFirstChild("Catalogs")
            local mapDataScript = catalogs and catalogs:FindFirstChild("MapData")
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
            if content and content:IsA("GuiObject") then
                return content
            end
            return nil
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
            if content and content:IsA("GuiObject") then
                return content
            end
            return nil
        end

        local function ensureRadarLayer(content, cachedLayer, dotPool)
            if cachedLayer and cachedLayer.Parent == content then
                return cachedLayer
            end
            if cachedLayer then
                pcall(function()
                    cachedLayer:Destroy()
                end)
            end
            table.clear(dotPool)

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

        local function getOrCreateDot(layer, dotPool, index, dotSize)
            local entry = dotPool[index]
            if entry and entry.frame and entry.frame.Parent == layer then
                return entry
            end

            local dot = Instance.new("Frame")
            dot.Name = "EnemyDot" .. tostring(index)
            dot.AnchorPoint = Vector2.new(0.5, 0.5)
            dot.Size = UDim2.fromOffset(dotSize, dotSize)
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
                stroke = stroke,
            }
            dotPool[index] = entry
            return entry
        end

        local function renderDotsOnLayer(layer, dotPool, targets, dotSize)
            local count = #targets
            for i = 1, count do
                local t = targets[i]
                local entry = getOrCreateDot(layer, dotPool, i, dotSize)
                local frame = entry.frame
                frame.Position = UDim2.fromScale(t.u, t.v)
                if t.isBot then
                    frame.BackgroundColor3 = t.knocked and COLOR_BOT_KNOCKED or COLOR_BOT
                else
                    frame.BackgroundColor3 = t.knocked and COLOR_PLAYER_KNOCKED or COLOR_PLAYER
                end
                entry.stroke.Color = t.knocked and COLOR_STROKE_KNOCKED or COLOR_STROKE_NORMAL
                frame.Visible = true
            end
            for i = count + 1, #dotPool do
                local entry = dotPool[i]
                if entry and entry.frame then
                    entry.frame.Visible = false
                end
            end
        end

        local function hideDotPool(dotPool)
            for i = 1, #dotPool do
                local entry = dotPool[i]
                if entry and entry.frame then
                    entry.frame.Visible = false
                end
            end
        end

        local function clearRadarLayers()
            if minimapLayer then
                pcall(function()
                    minimapLayer:Destroy()
                end)
                minimapLayer = nil
            end
            table.clear(minimapDots)
            if fullMapLayer then
                pcall(function()
                    fullMapLayer:Destroy()
                end)
                fullMapLayer = nil
            end
            table.clear(fullMapDots)
        end

        local function updateRadar()
            if not radarEnabled then
                return
            end
            local now = os.clock()
            if (now - radarLastUpdate) < 0.033 then
                return
            end
            radarLastUpdate = now

            local miniContent = getMinimapContent()
            local fullContent = getFullMapContent()
            if not miniContent and not fullContent then
                hideDotPool(minimapDots)
                hideDotPool(fullMapDots)
                return
            end

            local localCharacter = resolveLocalCharacter()
            local targets = {}

            for _, enemyModel in ipairs(collectEnemyCandidates(localCharacter)) do
                local isBot = (enemyModel:GetAttribute("IsBot") == true)
                    and (Players:GetPlayerFromCharacter(enemyModel) == nil)
                if radarIncludeBots or not isBot then
                    local root = enemyModel:FindFirstChild("HumanoidRootPart")
                        or enemyModel.PrimaryPart
                        or enemyModel:FindFirstChild("Torso")
                        or enemyModel:FindFirstChild("Head")
                    if root and root:IsA("BasePart") then
                        local pos = root.Position
                        local u, v = worldToMapUV(pos.X, pos.Z)
                        if u == u and v == v and u >= -0.25 and u <= 1.25 and v >= -0.25 and v <= 1.25 then
                            table.insert(targets, {
                                u = u,
                                v = v,
                                isBot = isBot,
                                knocked = enemyModel:GetAttribute("Knocked") == true,
                            })
                        end
                    end
                end
            end

            if miniContent then
                minimapLayer = ensureRadarLayer(miniContent, minimapLayer, minimapDots)
                renderDotsOnLayer(minimapLayer, minimapDots, targets, 9)
            else
                hideDotPool(minimapDots)
            end

            if fullContent then
                fullMapLayer = ensureRadarLayer(fullContent, fullMapLayer, fullMapDots)
                renderDotsOnLayer(fullMapLayer, fullMapDots, targets, 11)
            else
                hideDotPool(fullMapDots)
            end
        end

        local function stopRadarLoop()
            if radarConn then
                radarConn:Disconnect()
                radarConn = nil
            end
            clearRadarLayers()
        end

        local function startRadarLoop()
            stopRadarLoop()
            radarLastUpdate = 0
            radarConn = RunService.Heartbeat:Connect(function()
                pcall(updateRadar)
            end)
            pcall(updateRadar)
        end

        MainTab:CreateSection("Radar")

        MainTab:CreateToggle({
            Name = "Minimap & Map Radar",
            Flag = "dropzone_radar_enabled",
            CurrentValue = false,
            Callback = function(enabled)
                radarEnabled = enabled == true
                if radarEnabled then
                    startRadarLoop()
                    mountNotify({
                        Title = "Radar",
                        Content = "Enemy positions shown on Minimap & Full Map (Red = Player, Purple = Bot)",
                    })
                else
                    stopRadarLoop()
                    mountNotify({
                        Title = "Radar",
                        Content = "Radar disabled",
                    })
                end
            end,
        })

        MainTab:CreateToggle({
            Name = "Radar Include Bots",
            Flag = "dropzone_radar_include_bots",
            CurrentValue = false,
            Callback = function(enabled)
                radarIncludeBots = enabled == true
                if radarEnabled then
                    radarLastUpdate = 0
                    pcall(updateRadar)
                end
            end,
        })
    end
    setupRadarSection()
end
createMainTab()

-- */  Audio Tab  /* --
local function createAudioTab()
    local SoundService = cloneref(game:GetService("SoundService"))
    local ContentProvider = cloneref(game:GetService("ContentProvider"))
    local AudioTab = Window:CreateTab("Audio", "headphones")

    local CONST = {
        RENDER_STEP_NAME = "SempatDropzoneSpatialAudio",
        HOST_NAME = "SempatSpatialAudioHost",
        EQ_NAME = "SempatSpatialEQ",
        INTERACTION_GROUP = "SempatSpatial",
        POOL_SIZE = 36,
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
        DEFAULT_TEST_SOUND_ID = "rbxassetid://101027282350561",
    }

    local cfg = {
        enabled = false,
        engine = "HRTF 360 (Audio API)",
        listenerMode = "Head + Camera Look",
        acousticSim = true,
        footsteps = true,
        gunshots = true,
        worldSfx = true,
        frontBackCue = true,
        elevationCue = true,
        liveOcclusion = true,
        airAbsorption = true,
        cueStrength = 1.0,
        footstepMinDist = 3.5,
        footstepRangeScale = 1.15,
        masterGain = 1.0,
        enemyFootstepGain = 1.25,
        teamFootstepGain = 0.65,
        ownFootstepGain = 0.6,
        gunshotGain = 1.0,
        worldGain = 1.0,
    }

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
        audioApiChecked = false,
        assetPropName = "Asset",
        hasPlaybackRegion = false,
        voices = {},
        voiceCursor = 0,
        legacyTracked = {}, -- [Sound] = { cat, sourceObj, isLeft, isRight, isTeammate, occSmooth, nextOccAt, baseVol, savedRollOffMode, savedRollOffMin }
        hookedSounds = {}, -- [Sound] = { connPlayed, connAncestry, cat, charModel }
        watcherConns = {},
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
    pcall(function()
        st.rayParams.RespectCanCollide = true
    end)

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
                    pcall(function()
                        SoundService.DistanceFactor = orig.distanceFactor
                    end)
                end
                if orig.acousticSim ~= nil then
                    pcall(function()
                        SoundService.AcousticSimulationEnabled = orig.acousticSim
                    end)
                end
            end
            return
        end

        pcall(function()
            SoundService.DistanceFactor = CONST.UNITS_STUDS_PER_METER
        end)
        pcall(function()
            SoundService.AcousticSimulationEnabled = cfg.acousticSim == true
        end)
        if st.listener and st.listener.Parent then
            pcall(function()
                st.listener.AcousticSimulationEnabled = cfg.acousticSim == true
            end)
        end
        for i = 1, #st.voices do
            local v = st.voices[i]
            if v and v.emitter and v.emitter.Parent then
                pcall(function()
                    v.emitter.AcousticSimulationEnabled = cfg.acousticSim == true
                end)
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
            if camera then
                return camera.CFrame
            end
            return head and head.CFrame or CFrame.new()
        elseif cfg.listenerMode == "Character Head" then
            if head then
                return head.CFrame
            end
            return camera and camera.CFrame or CFrame.new()
        else
            -- "Head + Camera Look": ear position on Head, 360 look orientation from Camera
            if head and camera then
                local camCF = camera.CFrame
                return CFrame.fromMatrix(head.Position, camCF.RightVector, camCF.UpVector)
            elseif camera then
                return camera.CFrame
            elseif head then
                return head.CFrame
            end
            return CFrame.new()
        end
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
            pcall(function()
                SoundService:SetListener(Enum.ListenerType.Camera)
            end)
        elseif cfg.listenerMode == "Character Head" then
            pcall(function()
                SoundService:SetListener(Enum.ListenerType.ObjectCFrame, head)
            end)
        else
            pcall(function()
                SoundService:SetListener(Enum.ListenerType.ObjectPosition, head)
            end)
        end
    end

    local function updateListenerAngleCurve()
        if not (st.listener and st.listener.Parent) then
            return
        end
        local s = cfg.frontBackCue and math.clamp(cfg.cueStrength, 0, 2) or 0
        -- Subtle human head-shadow polar attenuation (keeps rear enemies clearly audible while reinforcing 360 front/back)
        local sideDrop = math.clamp(0.06 * s, 0, 0.14)
        local rearDrop = math.clamp(0.18 * s, 0, 0.34)
        pcall(function()
            st.listener:SetAngleAttenuation({
                [0] = 1.0,
                [45] = 1.0 - sideDrop * 0.25,
                [90] = 1.0 - sideDrop,
                [135] = 1.0 - rearDrop * 0.72,
                [180] = 1.0 - rearDrop,
            })
        end)
    end

    local function buildDistanceCurve(minDist, maxDist)
        local mn = math.max(1, minDist or 4)
        local mx = math.max(mn + 4, maxDist or 120)
        local span = mx - mn
        local curve = {
            [0] = 1.0,
            [mn] = 1.0,
        }
        local steps = 10
        for i = 1, steps - 1 do
            local frac = i / steps
            local d = mn + span * (frac * frac) -- denser samples near the listener for smooth close-range scaling
            local inv = mn / d
            local taper = 1 - ((d - mn) / span) ^ 1.7
            local gain = math.clamp(inv * (0.28 + 0.72 * taper), 0.005, 1.0)
            curve[d] = gain
        end
        curve[mx] = 0.0
        return curve
    end

    local function applyEmitterDistanceCurve(emitter, minDist, maxDist)
        pcall(function()
            emitter.DistanceAttenuationMode = Enum.DistanceAttenuationMode.Custom
        end)
        pcall(function()
            emitter:SetDistanceAttenuation(buildDistanceCurve(minDist, maxDist))
        end)
    end

    local function setAudioPlayerAsset(ap, assetId)
        local ok = pcall(function()
            ap[st.assetPropName] = assetId
        end)
        if not ok and st.assetPropName == "Asset" then
            ok = pcall(function()
                ap.AssetId = assetId
            end)
            if ok then
                st.assetPropName = "AssetId"
            end
        end
        return ok
    end

    local function isAudioPlayerReady(ap)
        local ok, ready = pcall(function()
            return ap.IsReady == true
        end)
        if ok then
            return ready
        end
        return true
    end

    local function prewarmFootstepVoices()
        if not st.audioApiReady then
            return
        end
        local fsCfg = resolveFootstepConfig()
        if not (fsCfg and type(fsCfg.Sounds) == "table") then
            return
        end
        local priority = {
            "Concrete",
            "Grass",
            "Asphalt",
            "Wood",
            "Metal",
            "Sand",
            "Pavement",
            "Carpet",
            "Slate",
            "Marble",
            "Plaster",
            "Water",
        }
        local idx = 1
        for _, matName in ipairs(priority) do
            local entry = fsCfg.Sounds[matName]
            if entry and entry.id and st.voices[idx] then
                local assetId = "rbxassetid://" .. tostring(entry.id)
                local v = st.voices[idx]
                if not v.active and v.lastAsset == "" then
                    if setAudioPlayerAsset(v.player, assetId) then
                        v.lastAsset = assetId
                    end
                end
                idx = idx + 1
            end
        end
    end

    local function destroyAudioApiRig()
        for i = 1, #st.voices do
            local v = st.voices[i]
            if v and v.player then
                pcall(function()
                    v.player:Stop()
                end)
            end
        end
        table.clear(st.voices)
        st.voiceCursor = 0

        if st.listenerWire then
            pcall(function()
                st.listenerWire:Destroy()
            end)
            st.listenerWire = nil
        end
        if st.deviceOutput then
            pcall(function()
                st.deviceOutput:Destroy()
            end)
            st.deviceOutput = nil
        end
        if st.listener then
            pcall(function()
                st.listener:Destroy()
            end)
            st.listener = nil
        end
        if st.hostPart then
            pcall(function()
                st.hostPart:Destroy()
            end)
            st.hostPart = nil
        end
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
            local okAsset = pcall(function()
                testPlayer.Asset = ""
            end)
            if okAsset then
                st.assetPropName = "Asset"
            else
                local okAssetId = pcall(function()
                    testPlayer.AssetId = ""
                end)
                assert(okAssetId, "AudioPlayer has neither Asset nor AssetId")
                st.assetPropName = "AssetId"
            end
            st.hasPlaybackRegion = pcall(function()
                testPlayer.PlaybackRegion = NumberRange.new(0, 1)
            end)
            testPlayer:Destroy()

            local e = Instance.new("AudioEmitter")
            e:Destroy()
            local l = Instance.new("AudioListener")
            l:Destroy()
            local o = Instance.new("AudioDeviceOutput")
            o:Destroy()
            local eq = Instance.new("AudioEqualizer")
            eq:Destroy()
            local w = Instance.new("Wire")
            w:Destroy()
        end)

        st.audioApiChecked = true
        if not okProbe then
            warn("[Dropzone Audio] Modern Audio API unavailable, falling back to Enhanced Legacy:", tostring(probeErr))
            st.audioApiReady = false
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
            pcall(function()
                listener.AudioInteractionGroup = CONST.INTERACTION_GROUP
            end)
            pcall(function()
                listener.AcousticSimulationEnabled = cfg.acousticSim == true
            end)
            listener.Parent = listenerAtt
            st.listener = listener

            local deviceOutput = Instance.new("AudioDeviceOutput")
            deviceOutput.Name = "SempatSpatialOutput"
            pcall(function()
                deviceOutput.Player = LocalPlayer
            end)
            deviceOutput.Parent = SoundService
            st.deviceOutput = deviceOutput

            local lWire = Instance.new("Wire")
            lWire.Name = "ListenerToOutput"
            lWire.SourceInstance = listener
            lWire.TargetInstance = deviceOutput
            lWire.Parent = listener
            st.listenerWire = lWire

            updateListenerAngleCurve()

            for i = 1, CONST.POOL_SIZE do
                local att = Instance.new("Attachment")
                att.Name = "VoiceAtt_" .. tostring(i)
                att.WorldPosition = Vector3.new(0, -1000, 0)
                att.Parent = host

                local player = Instance.new("AudioPlayer")
                player.Name = "VoicePlayer_" .. tostring(i)
                pcall(function()
                    player.AutoLoad = true
                end)
                player.Volume = 0
                player.Looping = false
                player.Parent = att

                local eq = Instance.new("AudioEqualizer")
                eq.Name = "VoiceEQ_" .. tostring(i)
                eq.LowGain = 0
                eq.MidGain = 0
                eq.HighGain = 0
                eq.Parent = att

                local emitter = Instance.new("AudioEmitter")
                emitter.Name = "VoiceEmitter_" .. tostring(i)
                pcall(function()
                    emitter.AudioInteractionGroup = CONST.INTERACTION_GROUP
                end)
                pcall(function()
                    emitter.AcousticSimulationEnabled = cfg.acousticSim == true
                end)
                emitter.Parent = att

                local w1 = Instance.new("Wire")
                w1.SourceInstance = player
                w1.TargetInstance = eq
                w1.Parent = att

                local w2 = Instance.new("Wire")
                w2.SourceInstance = eq
                w2.TargetInstance = emitter
                w2.Parent = att

                st.voices[i] = {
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
                    followChar = nil,
                    followPart = nil,
                    followFoot = nil,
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
            end
        end)

        if not okBuild then
            warn("[Dropzone Audio] Failed to build Audio API rig:", tostring(buildErr))
            destroyAudioApiRig()
            return false
        end

        st.audioApiReady = true
        task.defer(prewarmFootstepVoices)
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
        if mn < 0.45 or mid < 4 then
            return 0.5
        end
        return 1.0
    end

    local function computeOcclusion(listenerPos, srcPos)
        local delta = srcPos - listenerPos
        local mag = delta.Magnitude
        if mag < 1.5 then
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

            -- 1. Smooth 360 Front vs Behind pinna shadow cueing
            if cfg.frontBackCue and strength > 0 then
                local frontDot = dir:Dot(listenerCF.LookVector)
                -- Smoothstep starting gently past 75 deg so panning across 90 deg is seamless
                local t = math.clamp((0.25 - frontDot) / 1.25, 0, 1)
                local behind = t * t * (3 - 2 * t)
                local rearScale = isHrtf and 0.85 or 1.0
                highGain = highGain - (9.5 * behind * strength * rearScale)
                midGain = midGain - (2.2 * behind * strength * rearScale)
                lowGain = lowGain + (1.0 * behind * strength * rearScale)
            end

            -- 2. Vertical / Multi-story Above vs Below cueing
            if cfg.elevationCue and strength > 0 then
                local absDy = math.abs(delta.Y)
                if absDy > 2.5 then
                    local vertWeight = math.clamp((absDy - 2.5) / 7.5, 0, 1)
                    local elev = math.clamp(dir:Dot(listenerCF.UpVector), -1, 1)
                    if elev > 0 then
                        -- Sound is ABOVE listener (upstairs / roof): crisper highs, tighter bass
                        local amt = elev * vertWeight * strength
                        highGain = highGain + 2.8 * amt
                        midGain = midGain + 0.8 * amt
                        lowGain = lowGain - 5.0 * amt
                    else
                        -- Sound is BELOW listener (downstairs / under floor): muffled highs, warmer floor thump
                        local amt = (-elev) * vertWeight * strength
                        highGain = highGain - 6.0 * amt
                        midGain = midGain - 1.5 * amt
                        lowGain = lowGain + 3.2 * amt
                    end
                end
            end

            -- 3. Distance air absorption (high frequencies decay faster over air)
            if cfg.airAbsorption then
                local mn = math.max(1, rollOffMin or 4)
                local mx = math.max(mn + 4, rollOffMax or 120)
                local airT = math.clamp((dist - mn) / (mx - mn), 0, 1)
                highGain = highGain - (10.5 * airT)
                midGain = midGain - (2.6 * airT)
            end
        end

        -- 4. Smooth live wall occlusion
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
            if isTeammate then
                return master * cfg.teamFootstepGain
            end
            return master * cfg.enemyFootstepGain
        elseif cat == "gunshot" then
            return master * cfg.gunshotGain
        else
            return master * cfg.worldGain
        end
    end

    local function resolveSoundWorldPos(sound, charModel, footSide)
        if charModel and charModel.Parent then
            if footSide == "L" or footSide == "R" then
                local legName = footSide == "L" and "Left Leg" or "Right Leg"
                local leg = charModel:FindFirstChild(legName)
                if leg and leg:IsA("BasePart") then
                    return leg.CFrame:PointToWorldSpace(Vector3.new(0, -leg.Size.Y * 0.5, 0))
                end
            end
            local root = charModel:FindFirstChild("HumanoidRootPart") or charModel.PrimaryPart
            if root and root:IsA("BasePart") then
                if footSide == "L" or footSide == "R" then
                    return root.Position - Vector3.new(0, 2.5, 0)
                end
                return root.Position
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
        if plr then
            return isDropzoneTeammatePlayer(plr, charModel)
        end
        return false
    end

    local function isCategoryEnabled(cat)
        if cat == "footstep" then
            return cfg.footsteps == true
        elseif cat == "gunshot" then
            return cfg.gunshots == true
        else
            return cfg.worldSfx == true
        end
    end

    local function allocateVoice(assetId)
        -- 1. Prefer an inactive voice already loaded with the same AssetId (instant zero-load playback)
        for i = 1, #st.voices do
            local v = st.voices[i]
            if not v.active and v ~= st.testVoice and v.lastAsset == assetId then
                return v
            end
        end
        -- 2. Any inactive voice
        for i = 1, #st.voices do
            st.voiceCursor = (st.voiceCursor % #st.voices) + 1
            local v = st.voices[st.voiceCursor]
            if not v.active and v ~= st.testVoice then
                return v
            end
        end
        -- 3. Steal oldest non-test voice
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
        v.followChar = nil
        v.followPart = nil
        v.followFoot = nil
        v.stopAtTimePos = nil
        pcall(function()
            v.player:Stop()
        end)
    end

    local function mirrorSoundToHrtf(sound, cat, charModel)
        if not (st.audioApiReady and sound and sound.Parent) then
            return false
        end
        if sound.Looped then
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
            if sound.Name == "FootstepL" then
                footSide = "L"
            elseif sound.Name == "FootstepR" then
                footSide = "R"
            end
        end

        local worldPos = resolveSoundWorldPos(sound, charModel, footSide)
        if not worldPos then
            return false
        end

        local voice = allocateVoice(soundId)
        if not voice then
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
        -- If Team group already scaled groupGain down, avoid double-scaling with teamFootstepGain
        local catGain = getCategoryGain(cat, isTeammate)
        local finalVol = math.clamp(rawVol * groupGain * catGain * occVol, 0, 6)

        local ap = voice.player
        if voice.lastAsset ~= soundId then
            if setAudioPlayerAsset(ap, soundId) then
                voice.lastAsset = soundId
            else
                return false
            end
        end

        -- If this AudioPlayer hasn't finished buffering the asset yet, let legacy Sound play this once
        -- while AutoLoad finishes in the background so the very next step/shot plays instantly via HRTF.
        if not isAudioPlayerReady(ap) then
            return false
        end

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

        -- Mute the legacy Sound without stopping it so Dropzone's voice pool keeps tracking IsPlaying normally
        pcall(function()
            sound.Volume = 0
        end)

        local now = os.clock()
        voice.active = true
        voice.isTest = false
        voice.srcSound = sound
        voice.cat = cat
        voice.baseVol = rawVol
        voice.groupRef = sound.SoundGroup
        voice.isTeammate = isTeammate
        -- Footsteps stay anchored at the ground contact spot where the foot hit; jump/land/chute follow root
        if cat == "footstep" and footSide == nil and charModel then
            voice.followChar = charModel
            voice.followPart = charModel:FindFirstChild("HumanoidRootPart")
        else
            voice.followChar = nil
            voice.followPart = nil
        end
        voice.followFoot = footSide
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
            local dur = math.max(0.06, (regionMax - startPos) / speed)
            voice.hardEndClock = now + dur + 0.04
        else
            voice.stopAtTimePos = nil
            local tl = 0
            pcall(function()
                tl = sound.TimeLength
            end)
            if tl > 0.05 then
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
            pcall(function()
                sound.RollOffMode = Enum.RollOffMode.InverseTapered
                sound.RollOffMinDistance = cfg.footstepMinDist
                sound.RollOffMaxDistance = math.max(cfg.footstepMinDist + 8, sound.RollOffMaxDistance * cfg.footstepRangeScale)
            end)
        end

        if not sound.Looped then
            entry.baseVol = cfg.liveOcclusion and estimateUnoccludedVolume(sound) or sound.Volume
        else
            entry.baseVol = nil
        end

        if cfg.liveOcclusion then
            local gameOcc = sound:FindFirstChild("Occlusion")
            if gameOcc and gameOcc:IsA("EqualizerSoundEffect") and gameOcc.Enabled then
                gameOcc.Enabled = false
            end
        end

        local listenerCF = getListenerCFrame()
        local srcPos = resolveSoundWorldPos(sound, charModel, entry.footSide)
        if srcPos then
            local initOcc = cfg.liveOcclusion and computeOcclusion(listenerCF.Position, srcPos) or 0
            entry.occSmooth = initOcc
            entry.occTarget = initOcc
            entry.nextOccAt = os.clock() + CONST.OCC_INTERVAL
            local lowG, midG, highG, occVol = computeSpatialEQ(
                listenerCF,
                srcPos,
                sound.RollOffMinDistance,
                sound.RollOffMaxDistance,
                initOcc,
                false
            )
            local eq = ensureLegacySpatialEQ(sound)
            eq.LowGain = lowG
            eq.MidGain = midG
            eq.HighGain = highG
            if entry.baseVol ~= nil then
                local catGain = getCategoryGain(cat, entry.isTeammate)
                pcall(function()
                    sound.Volume = math.clamp(entry.baseVol * catGain * occVol, 0, 6)
                end)
            end
        else
            ensureLegacySpatialEQ(sound)
        end
    end

    local function onTrackedSoundPlayed(sound, cat, charModel)
        if not (cfg.enabled and isCategoryEnabled(cat)) then
            return
        end
        if not (sound and sound.Parent) then
            return
        end

        if cfg.engine == "HRTF 360 (Audio API)" and not sound.Looped then
            if ensureAudioApiRig() then
                if mirrorSoundToHrtf(sound, cat, charModel) then
                    return
                end
            end
        end

        -- Enhanced Legacy fallback (also used for Looped sounds like vehicle engines)
        attachLegacyTracking(sound, cat, charModel)
    end

    local function hookSoundInstance(sound, cat, charModel)
        if not (sound and sound:IsA("Sound")) then
            return
        end
        if st.hookedSounds[sound] then
            return
        end

        local rec = {
            cat = cat,
            charModel = charModel,
            connPlayed = nil,
            connAncestry = nil,
        }
        st.hookedSounds[sound] = rec

        rec.connPlayed = sound.Played:Connect(function()
            onTrackedSoundPlayed(sound, cat, charModel)
        end)
        rec.connAncestry = sound.AncestryChanged:Connect(function(_, newParent)
            if newParent == nil then
                if rec.connPlayed then
                    rec.connPlayed:Disconnect()
                end
                if rec.connAncestry then
                    rec.connAncestry:Disconnect()
                end
                st.hookedSounds[sound] = nil
                st.legacyTracked[sound] = nil
            end
        end)

        if cat == "footstep" and cfg.enabled and cfg.footsteps then
            pcall(function()
                sound.RollOffMode = Enum.RollOffMode.InverseTapered
                sound.RollOffMinDistance = cfg.footstepMinDist
            end)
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

    local function watchCombatFxHost(host)
        if not host then
            return
        end

        local function bindAttachment(att)
            if not (att and att:IsA("Attachment")) then
                return
            end
            local cat = nil
            if att.Name:match("^Gun%d+$") then
                cat = "gunshot"
            elseif att.Name:match("^Snd%d+$") then
                cat = "world"
            else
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
            bindAttachment(child)
        end
        addWatcherConn(host.ChildAdded:Connect(bindAttachment))
    end

    local function watchAudioAnchor(anchor)
        if not anchor then
            return
        end

        local function bindAttachment(att)
            if not (att and att:IsA("Attachment")) then
                return
            end
            for _, child in ipairs(att:GetChildren()) do
                if child:IsA("Sound") then
                    hookSoundInstance(child, "world", nil)
                end
            end
            addWatcherConn(att.ChildAdded:Connect(function(child)
                if child:IsA("Sound") then
                    hookSoundInstance(child, "world", nil)
                end
            end))
        end

        for _, child in ipairs(anchor:GetChildren()) do
            bindAttachment(child)
        end
        addWatcherConn(anchor.ChildAdded:Connect(bindAttachment))
    end

    local function watchVehiclesFolder(vehicles)
        if not vehicles then
            return
        end
        for _, desc in ipairs(vehicles:GetDescendants()) do
            if desc:IsA("Sound") then
                hookSoundInstance(desc, "world", nil)
            end
        end
        addWatcherConn(vehicles.DescendantAdded:Connect(function(desc)
            if desc:IsA("Sound") then
                hookSoundInstance(desc, "world", nil)
            end
        end))
    end

    local function installWorldWatchers()
        -- 1. workspace.Live (Enemy & Teammate Footsteps / Jump / Land / Parachute)
        local live = Workspace:FindFirstChild("Live")
        if live then
            for _, child in ipairs(live:GetChildren()) do
                watchCharacterFootsteps(child)
            end
            addWatcherConn(live.ChildAdded:Connect(watchCharacterFootsteps))
        end

        -- 2. workspace.FX.CombatFxHost (Gun1..Gun14 gunshots + Snd1..Snd32 impacts/whizzes/explosions)
        local fx = Workspace:FindFirstChild("FX")
        if fx then
            local combatHost = fx:FindFirstChild("CombatFxHost")
            if combatHost then
                watchCombatFxHost(combatHost)
            end
            addWatcherConn(fx.ChildAdded:Connect(function(child)
                if child.Name == "CombatFxHost" then
                    watchCombatFxHost(child)
                end
            end))
        end

        -- 3. workspace.AudioEmitters.AudioAnchor (AudioClientService.playAt world SFX)
        local audioEmitters = Workspace:FindFirstChild("AudioEmitters")
        if audioEmitters then
            local anchor = audioEmitters:FindFirstChild("AudioAnchor")
            if anchor then
                watchAudioAnchor(anchor)
            end
            addWatcherConn(audioEmitters.ChildAdded:Connect(function(child)
                if child.Name == "AudioAnchor" then
                    watchAudioAnchor(child)
                end
            end))
        end

        -- 4. workspace.Vehicles (3D vehicle engine / horn / crash spatialization)
        local vehicles = Workspace:FindFirstChild("Vehicles")
        if vehicles then
            watchVehiclesFolder(vehicles)
        end

        -- Watch for top-level folders spawning later during match load
        addWatcherConn(Workspace.ChildAdded:Connect(function(child)
            if child.Name == "Live" then
                for _, c in ipairs(child:GetChildren()) do
                    watchCharacterFootsteps(c)
                end
                addWatcherConn(child.ChildAdded:Connect(watchCharacterFootsteps))
            elseif child.Name == "FX" then
                local ch = child:FindFirstChild("CombatFxHost")
                if ch then
                    watchCombatFxHost(ch)
                end
                addWatcherConn(child.ChildAdded:Connect(function(sub)
                    if sub.Name == "CombatFxHost" then
                        watchCombatFxHost(sub)
                    end
                end))
            elseif child.Name == "AudioEmitters" then
                local anc = child:FindFirstChild("AudioAnchor")
                if anc then
                    watchAudioAnchor(anc)
                end
                addWatcherConn(child.ChildAdded:Connect(function(sub)
                    if sub.Name == "AudioAnchor" then
                        watchAudioAnchor(sub)
                    end
                end))
            elseif child.Name == "Vehicles" then
                watchVehiclesFolder(child)
            end
        end))

        -- Re-sync listener on respawn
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

        -- Update modern HRTF AudioListener every single frame at display refresh rate
        if st.audioApiReady and st.listenerAtt and st.listenerAtt.Parent then
            st.listenerAtt.WorldCFrame = listenerCF
        end
        syncLegacyListener(false)

        local smoothAlpha = 1 - math.exp(-math.min(dt, 0.1) * 14)

        -- Step 1: Update active HRTF Audio API voices
        if st.audioApiReady then
            for i = 1, #st.voices do
                local v = st.voices[i]
                if v.active then
                    local ap = v.player
                    local finished = false

                    if now >= v.hardEndClock then
                        finished = true
                    elseif v.stopAtTimePos ~= nil then
                        local okTp, tp = pcall(function()
                            return ap.TimePosition
                        end)
                        if okTp and type(tp) == "number" then
                            if not v.seekApplied and v.startPos > 0.005 then
                                local okReady, ready = pcall(function()
                                    return ap.IsReady
                                end)
                                if okReady and ready then
                                    if tp < v.startPos - 0.05 then
                                        pcall(function()
                                            ap.TimePosition = v.startPos
                                        end)
                                    end
                                    v.seekApplied = true
                                end
                            elseif tp >= v.stopAtTimePos then
                                finished = true
                            end
                        end
                    elseif not v.isTest then
                        local okPlaying, isPlaying = pcall(function()
                            return ap.IsPlaying
                        end)
                        if okPlaying and not isPlaying and (now - v.startedAt) > 0.08 then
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

                        local lowG, midG, highG, occVol = computeSpatialEQ(
                            listenerCF,
                            v.worldPos,
                            v.rollOffMin,
                            v.rollOffMax,
                            v.occSmooth,
                            true
                        )
                        v.eq.LowGain = lowG
                        v.eq.MidGain = midG
                        v.eq.HighGain = highG

                        if not v.isTest then
                            local grpGain = getSoundGroupChainGain(v.groupRef)
                            local catGain = getCategoryGain(v.cat, v.isTeammate)
                            ap.Volume = math.clamp(v.baseVol * grpGain * catGain * occVol, 0, 6)
                        end
                    end
                end
            end
        end

        -- Step 2: Update active Enhanced Legacy sounds (also handles looping vehicle engines)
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

                    local lowG, midG, highG, occVol = computeSpatialEQ(
                        listenerCF,
                        srcPos,
                        sound.RollOffMinDistance,
                        sound.RollOffMaxDistance,
                        entry.occSmooth,
                        false
                    )
                    local eq = ensureLegacySpatialEQ(sound)
                    eq.LowGain = lowG
                    eq.MidGain = midG
                    eq.HighGain = highG
                    if entry.baseVol ~= nil and not sound.Looped then
                        local catGain = getCategoryGain(entry.cat, entry.isTeammate)
                        pcall(function()
                            sound.Volume = math.clamp(entry.baseVol * catGain * occVol, 0, 6)
                        end)
                    end
                end
            end
        end
    end

    local function stopSpatialEngine()
        st.testToken = st.testToken + 1
        pcall(function()
            RunService:UnbindFromRenderStep(CONST.RENDER_STEP_NAME)
        end)

        for i = 1, #st.watcherConns do
            pcall(function()
                st.watcherConns[i]:Disconnect()
            end)
        end
        table.clear(st.watcherConns)

        for sound, rec in pairs(st.hookedSounds) do
            if rec.connPlayed then
                pcall(function()
                    rec.connPlayed:Disconnect()
                end)
            end
            if rec.connAncestry then
                pcall(function()
                    rec.connAncestry:Disconnect()
                end)
            end
            if sound and sound.Parent then
                local eq = sound:FindFirstChild(CONST.EQ_NAME)
                if eq then
                    pcall(function()
                        eq:Destroy()
                    end)
                end
            end
        end
        table.clear(st.hookedSounds)

        for sound, entry in pairs(st.legacyTracked) do
            if sound and sound.Parent then
                local eq = sound:FindFirstChild(CONST.EQ_NAME)
                if eq then
                    pcall(function()
                        eq:Destroy()
                    end)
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
        table.clear(st.legacyTracked)

        for i = 1, #st.voices do
            local v = st.voices[i]
            if v and v.active and v.srcSound and v.srcSound.Parent and v.baseVol and v.baseVol > 0 then
                pcall(function()
                    v.srcSound.Volume = v.baseVol
                end)
            end
        end

        destroyAudioApiRig()
        applyFootstepConfigPatch()
        applySoundServiceSettings()

        -- Restore SoundGroup volumes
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

        -- Restore Dropzone's default listener (Head ObjectPosition if alive, else Camera)
        local localChar = resolveLocalCharacter()
        local head = localChar and localChar:FindFirstChild("Head")
        pcall(function()
            if head and head:IsA("BasePart") then
                SoundService:SetListener(Enum.ListenerType.ObjectPosition, head)
            else
                SoundService:SetListener(Enum.ListenerType.Camera)
            end
        end)
    end

    local function startSpatialEngine()
        stopSpatialEngine()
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

        pcall(function()
            RunService:BindToRenderStep(CONST.RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 5, function(dt)
                pcall(stepSpatialAudio, dt)
            end)
        end)

        return usingHrtf
    end

    local function runOrbitTest()
        st.testToken = st.testToken + 1
        local token = st.testToken
        local engineWasOff = not cfg.enabled

        local testSoundId = CONST.DEFAULT_TEST_SOUND_ID
        local fsCfg = resolveFootstepConfig()
        if fsCfg and type(fsCfg.Sounds) == "table" and fsCfg.Sounds.Concrete and fsCfg.Sounds.Concrete.id then
            testSoundId = "rbxassetid://" .. tostring(fsCfg.Sounds.Concrete.id)
        end

        local wantHrtf = (cfg.engine == "HRTF 360 (Audio API)")
        local useHrtf = wantHrtf and ensureAudioApiRig()

        mountNotify({
            Title = "360° Audio Test",
            Content = "Preparing orbit test (" .. (useHrtf and "HRTF 360" or "Enhanced Legacy") .. ")...",
            Duration = 3,
        })

        task.spawn(function()
            -- Preload test asset first so first step is never silent
            local preloadProbe = Instance.new("Sound")
            preloadProbe.SoundId = testSoundId
            pcall(function()
                ContentProvider:PreloadAsync({ preloadProbe })
            end)
            pcall(function()
                preloadProbe:Destroy()
            end)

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
                    if testVoice.lastAsset ~= testSoundId then
                        if setAudioPlayerAsset(ap, testSoundId) then
                            testVoice.lastAsset = testSoundId
                        end
                    end

                    local waitStart = os.clock()
                    while not isAudioPlayerReady(ap) and (os.clock() - waitStart) < 2.0 do
                        if token ~= st.testToken then
                            releaseVoice(testVoice)
                            return
                        end
                        task.wait(0.05)
                    end

                    if not isAudioPlayerReady(ap) then
                        releaseVoice(testVoice)
                        testVoice = nil
                        useHrtf = false
                        warn("[Dropzone Audio] AudioPlayer.IsReady timed out for test asset; falling back to Enhanced Legacy for test.")
                    end
                else
                    useHrtf = false
                end
            end

            if token ~= st.testToken then
                if testVoice then
                    releaseVoice(testVoice)
                end
                return
            end

            mountNotify({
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

            local testHost = nil
            local testAtt = nil
            local testSound = nil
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
                local offset = (lcf.LookVector * math.cos(rad) + lcf.RightVector * math.sin(rad)) * radius
                    + Vector3.new(0, wp.elev, 0)
                local pos = lcf.Position + offset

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
                    pcall(function()
                        testHost:Destroy()
                    end)
                end)
            end
        end)
    end

    -- ====================================================================
    --                        AUDIO TAB UI
    -- ====================================================================
    AudioTab:CreateSection("3D Spatial Audio")

    AudioTab:CreateToggle({
        Name = "Enable 3D Spatial Audio",
        Flag = "dropzone_audio_enabled",
        CurrentValue = false,
        Callback = function(enabled)
            cfg.enabled = enabled == true
            if cfg.enabled then
                local usingHrtf = startSpatialEngine()
                mountNotify({
                    Title = "3D Spatial Audio",
                    Content = usingHrtf
                        and "Enabled (HRTF 360 Audio API: Footsteps, Gunshots & World SFX)"
                        or "Enabled (Enhanced Legacy 3D EQ: Footsteps, Gunshots & World SFX)",
                })
            else
                stopSpatialEngine()
                mountNotify({
                    Title = "3D Spatial Audio",
                    Content = "Disabled — restored default Dropzone audio",
                })
            end
        end,
    })

    AudioTab:CreateDropdown({
        Name = "Spatial Engine",
        Flag = "dropzone_audio_engine",
        Options = { "HRTF 360 (Audio API)", "Enhanced Legacy (3D EQ)" },
        CurrentOption = { cfg.engine },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and picked ~= cfg.engine then
                cfg.engine = picked
                if cfg.enabled then
                    startSpatialEngine()
                end
            end
        end,
    })

    AudioTab:CreateDropdown({
        Name = "Listener Mode",
        Flag = "dropzone_audio_listener_mode",
        Options = { "Head + Camera Look", "Camera", "Character Head" },
        CurrentOption = { cfg.listenerMode },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" then
                cfg.listenerMode = picked
                if cfg.enabled then
                    syncLegacyListener(true)
                end
            end
        end,
    })

    AudioTab:CreateToggle({
        Name = "Acoustic Simulation (Experimental)",
        Flag = "dropzone_audio_acoustic_sim",
        CurrentValue = cfg.acousticSim,
        Callback = function(enabled)
            cfg.acousticSim = enabled == true
            if cfg.enabled then
                applySoundServiceSettings()
            end
        end,
    })

    AudioTab:CreateSection("Sound Sources")

    AudioTab:CreateToggle({
        Name = "Enhance Footsteps (Point + Floor 3D)",
        Flag = "dropzone_audio_footsteps",
        CurrentValue = cfg.footsteps,
        Callback = function(enabled)
            cfg.footsteps = enabled == true
            if cfg.enabled then
                applyFootstepConfigPatch()
            end
        end,
    })

    AudioTab:CreateToggle({
        Name = "Enhance Gunshots (Near & Distant 360°)",
        Flag = "dropzone_audio_gunshots",
        CurrentValue = cfg.gunshots,
        Callback = function(enabled)
            cfg.gunshots = enabled == true
        end,
    })

    AudioTab:CreateToggle({
        Name = "Enhance World & Combat SFX",
        Flag = "dropzone_audio_world_sfx",
        CurrentValue = cfg.worldSfx,
        Callback = function(enabled)
            cfg.worldSfx = enabled == true
        end,
    })

    AudioTab:CreateSection("360° Realism & Cueing")

    AudioTab:CreateToggle({
        Name = "Front / Behind Pinna Cueing",
        Flag = "dropzone_audio_front_back",
        CurrentValue = cfg.frontBackCue,
        Callback = function(enabled)
            cfg.frontBackCue = enabled == true
            updateListenerAngleCurve()
        end,
    })

    AudioTab:CreateToggle({
        Name = "Above / Below Floor Cueing",
        Flag = "dropzone_audio_elevation",
        CurrentValue = cfg.elevationCue,
        Callback = function(enabled)
            cfg.elevationCue = enabled == true
        end,
    })

    AudioTab:CreateToggle({
        Name = "Live Smooth Wall Occlusion",
        Flag = "dropzone_audio_occlusion",
        CurrentValue = cfg.liveOcclusion,
        Callback = function(enabled)
            cfg.liveOcclusion = enabled == true
        end,
    })

    AudioTab:CreateToggle({
        Name = "Distance Air Absorption",
        Flag = "dropzone_audio_air_absorption",
        CurrentValue = cfg.airAbsorption,
        Callback = function(enabled)
            cfg.airAbsorption = enabled == true
            if cfg.enabled then
                applyFootstepConfigPatch()
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "360° Cue Strength",
        Flag = "dropzone_audio_cue_strength",
        Range = { 0, 2 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.cueStrength,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.cueStrength = math.clamp(parsed, 0, 2)
                updateListenerAngleCurve()
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "Footstep Min Distance",
        Flag = "dropzone_audio_footstep_min_dist",
        Range = { 1, 12 },
        Increment = 0.5,
        Suffix = " st",
        CurrentValue = cfg.footstepMinDist,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.footstepMinDist = math.clamp(parsed, 1, 12)
                if cfg.enabled then
                    applyFootstepConfigPatch()
                end
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "Footstep Range Scale",
        Flag = "dropzone_audio_footstep_range_scale",
        Range = { 0.5, 2.0 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.footstepRangeScale,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.footstepRangeScale = math.clamp(parsed, 0.5, 2.0)
            end
        end,
    })

    AudioTab:CreateSection("Mix & Clarity")

    AudioTab:CreateSlider({
        Name = "Master Spatial Gain",
        Flag = "dropzone_audio_master_gain",
        Range = { 0.25, 2.5 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.masterGain,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.masterGain = math.clamp(parsed, 0.25, 2.5)
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "Enemy Footsteps Boost",
        Flag = "dropzone_audio_enemy_footstep_gain",
        Range = { 0.5, 3.0 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.enemyFootstepGain,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.enemyFootstepGain = math.clamp(parsed, 0.5, 3.0)
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "Team Footsteps Volume",
        Flag = "dropzone_audio_team_footstep_gain",
        Range = { 0, 1.5 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.teamFootstepGain,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.teamFootstepGain = math.clamp(parsed, 0, 1.5)
                applySoundGroupMix()
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "Own Footsteps Volume",
        Flag = "dropzone_audio_own_footstep_gain",
        Range = { 0, 1.5 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.ownFootstepGain,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.ownFootstepGain = math.clamp(parsed, 0, 1.5)
                applySoundGroupMix()
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "Gunshots Gain",
        Flag = "dropzone_audio_gunshot_gain",
        Range = { 0.25, 2.0 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.gunshotGain,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.gunshotGain = math.clamp(parsed, 0.25, 2.0)
            end
        end,
    })

    AudioTab:CreateSlider({
        Name = "World & Combat SFX Gain",
        Flag = "dropzone_audio_world_gain",
        Range = { 0.25, 2.0 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = cfg.worldGain,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                cfg.worldGain = math.clamp(parsed, 0.25, 2.0)
            end
        end,
    })

    AudioTab:CreateSection("Diagnostics")

    AudioTab:CreateButton({
        Name = "Test 360° Orbit Sound",
        Callback = function()
            runOrbitTest()
        end,
    })
end
createAudioTab()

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
