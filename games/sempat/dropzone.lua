local cloneref = (cloneref or clonereference or function(instance) return instance end)

-- ====================================================================
--                        CORE SERVICES
-- ====================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local Workspace = game:GetService("Workspace")

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait()
    LocalPlayer = Players.LocalPlayer
end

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

-- */  Smart Auto Throw (module)  /* --
local smartThrowMod
do
    local loadFn = shared.__sempatpanick_load_function_module
    if type(loadFn) == "function" then
        local okMod, mod = pcall(loadFn, "games/dropzone_smart_throw")
        if okMod and type(mod) == "table" and type(mod.create) == "function" then
            smartThrowMod = mod
        end
    end
    if not smartThrowMod then
        local okReq, mod = pcall(function()
            return require("../../functions/games/dropzone_smart_throw")
        end)
        if okReq and type(mod) == "table" and type(mod.create) == "function" then
            smartThrowMod = mod
        end
    end
    if not smartThrowMod then
        local okHttp, source = pcall(function()
            return game:HttpGet(baseURL .. "/functions/games/dropzone_smart_throw.lua")
        end)
        if okHttp and type(source) == "string" and #source > 16 then
            source = stripSourceBom(source)
            local chunk = (loadstring or load)(source, "functions/games/dropzone_smart_throw")
            if type(chunk) == "function" then
                local okRun, mod = pcall(chunk)
                if okRun and type(mod) == "table" and type(mod.create) == "function" then
                    smartThrowMod = mod
                end
            end
        end
    end
    if not smartThrowMod then
        smartThrowMod = {
            create = function()
                local stub = {
                    config = {
                        enabled = false,
                        triggerMode = "Auto Throw",
                        maxRange = 160,
                        fovRadius = 220,
                        allowWallBounce = true,
                        allowHighArc = true,
                        allowUnderhand = true,
                        autoCookFrag = true,
                        movePrediction = true,
                        showTrajectory = true,
                        includeSmoke = false,
                    },
                }
                function stub:isActive() return false end
                function stub:hidePreview() end
                function stub:stepPre() return false end
                function stub:stepPost() end
                function stub:reset() end
                function stub:destroy() end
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

local localPlayerTabHandle = createLocalPlayerTab(Window, mountNotify, {
    flagsPrefix = "lp",
    tabIcon = "user",
    deferEspSection = true,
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

-- */  Combat Tab  /* --
local function createCombatTab()
    local MainTab = Window:CreateTab("Combat", "crosshair")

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
        "Crowned First",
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
    local frameCandidates = {}
    local frameSeen = {}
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

    local autoShoot = {
        enabled = false,
        onlyOnScope = false,
        range = 400,
        loopBound = false,
        suppressRecoil = false,
        triggerHeld = false,
        firePending = false,
        pendingState = nil,
        pendingStats = nil,
        lastTapAt = 0,
        lastReloadAt = 0,
        inputService = nil,
        lastInputTry = 0,
        vehicleService = nil,
        lastVehicleTry = 0,
        weaponStateTable = nil,
        lastWeaponStateTry = 0,
        viewmodelService = nil,
        lastViewmodelTry = 0,
        scopeEnteredAt = nil,
        scopeWeaponSig = nil,
        hookedCam = nil,
        hookedVehicle = nil,
    }

    local autoPeek = {
        enabled = false,
        unpeekOnReload = true,
        holdDelay = 0.30,
        cameraOffsetStuds = 0.55 / 0.36, -- MovementConfig.Lean.CameraOffset (0.55m -> ~1.528 st)
        bodyRayDist = 2.3,               -- MovementClientService lean wall check distance
        bodyMinDist = 1.6,
        bodyRangeDist = 0.7,
        eyeCollisionRadius = 0.4,        -- CameraConfig.TPP.CollisionRadius
        minLeanFraction = 0.35,
        minSideShiftStuds = 0.55,
        switchCooldown = 0.22,
        centerClearGrace = 0.15,
        heldSide = 0,                    -- -1 = Left, 0 = None, 1 = Right
        heldMode = "Hold",
        lastValidAt = 0,
        lastSwitchAt = 0,
        lastToggleAt = 0,
        centerClearSince = nil,
        movementService = nil,
        lastMovementTry = 0,
        settingsService = nil,
        lastSettingsTry = 0,
    }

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
        gui.Enabled = aimbotEnabled or autoShoot.enabled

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
        local showFov = aimbotEnabled or autoShoot.enabled
        if showFov then
            if not ensureFovCircle() then
                return
            end
        elseif not (fovGui and fovGui.Parent) then
            return
        end

        if fovGui then
            fovGui.Enabled = showFov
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

    local function buildVisibilityIgnoreList(localCharacter, targetCharacter)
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
        return baseIgnore
    end

    local function isTargetVisible(camPos, targetPos, targetCharacter, localCharacter, camService)
        local baseIgnore = buildVisibilityIgnoreList(localCharacter, targetCharacter)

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
                local char = resolveDropzonePlayerCharacter(player)
                if char and not frameSeen[char] then
                    frameSeen[char] = true
                    if isValidEnemyCharacter(localCharacter, char) then
                        count = count + 1
                        frameCandidates[count] = char
                    end
                end
            end
        end

        return frameCandidates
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

    local function getEnemyCrownStreak(model)
        local plr = Players:GetPlayerFromCharacter(model)
        if not plr then
            local uid = model:GetAttribute("UserId")
            if type(uid) == "number" then
                plr = Players:GetPlayerByUserId(uid)
            end
        end
        if not plr then
            return 0
        end
        local streak = tonumber(plr:GetAttribute("Crown")) or 0
        return streak >= 1 and math.floor(streak) or 0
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
        elseif mode == "crowned first" then
            local streak = getEnemyCrownStreak(enemyModel)
            if streak >= 1 and not knocked then
                return 0, -streak, screenDist
            end
            return knocked and 2 or 1, screenDist, worldDist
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

    local function resolveBestEnemyTarget(camera, localCharacter, camPos, camService, maxDistanceOverride, preserveLockOnMiss)
        local viewportSize = camera.ViewportSize
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local isNearestMode = string.lower(tostring(aimbotTargetPart or "head")) == "nearest"
        local maxDist = math.min(maxDistanceOverride or AIMBOT_MAX_DISTANCE, AIMBOT_MAX_DISTANCE)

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
                if dist > 1 and dist <= maxDist then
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

        if not preserveLockOnMiss then
            if lockedTargetModel ~= nil then
                lockedTargetModel = nil
                aimHumanizer:notifyTargetLost()
            end

            if not aimHumanizer:canAcquireNewTarget() then
                return nil, nil
            end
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
                if dist > 1 and dist <= maxDist then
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

        if bestModel then
            if lockedTargetModel ~= nil and lockedTargetModel ~= bestModel then
                aimHumanizer:notifyTargetLost()
                if not aimHumanizer:canAcquireNewTarget() then
                    lockedTargetModel = nil
                    return nil, nil
                end
            end
            lockedTargetModel = bestModel
            aimHumanizer.lockedZone = bestZone
            aimHumanizer:notifyTargetActive(bestModel)
        elseif not preserveLockOnMiss then
            lockedTargetModel = nil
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

    local function resolveInputClientService()
        if autoShoot.inputService ~= nil then
            return autoShoot.inputService
        end
        local now = os.clock()
        if now - autoShoot.lastInputTry < 1 then
            return nil
        end
        autoShoot.lastInputTry = now

        local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
        local systems = relocated and relocated:FindFirstChild("Systems")
        local core = systems and systems:FindFirstChild("Core")
        local inputSys = core and core:FindFirstChild("InputSystem")
        local pkg = inputSys and inputSys:FindFirstChild("SystemPackage")
        local modScript = pkg and pkg:FindFirstChild("InputClientService")
        if modScript and modScript:IsA("ModuleScript") then
            local ok, mod = pcall(require, modScript)
            if ok and type(mod) == "table" and type(mod.trigger) == "function" then
                autoShoot.inputService = mod
                return mod
            end
        end
        return nil
    end

    local function resolveVehicleClientService()
        if autoShoot.vehicleService ~= nil then
            return autoShoot.vehicleService
        end
        local now = os.clock()
        if now - autoShoot.lastVehicleTry < 1 then
            return nil
        end
        autoShoot.lastVehicleTry = now

        local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
        local systems = relocated and relocated:FindFirstChild("Systems")
        local gameplay = systems and systems:FindFirstChild("Gameplay")
        local vehSys = gameplay and gameplay:FindFirstChild("VehicleSystem")
        local pkg = vehSys and vehSys:FindFirstChild("SystemPackage")
        local modScript = pkg and pkg:FindFirstChild("VehicleClientService")
        if modScript and modScript:IsA("ModuleScript") then
            local ok, mod = pcall(require, modScript)
            if ok and type(mod) == "table" then
                autoShoot.vehicleService = mod
                return mod
            end
        end
        return nil
    end

    local function ensureNoRecoilHooks(camService)
        if camService and autoShoot.hookedCam ~= camService then
            autoShoot.hookedCam = camService
            for _, methodName in ipairs({ "addRecoil", "kick", "shake" }) do
                local origFn = camService[methodName]
                if type(origFn) == "function" then
                    camService[methodName] = function(...)
                        if autoShoot.suppressRecoil then
                            return
                        end
                        return origFn(...)
                    end
                end
            end
        end

        local vehService = resolveVehicleClientService()
        if vehService and autoShoot.hookedVehicle ~= vehService then
            autoShoot.hookedVehicle = vehService
            local origVehRecoil = vehService.addRecoil
            if type(origVehRecoil) == "function" then
                vehService.addRecoil = function(...)
                    if autoShoot.suppressRecoil then
                        return
                    end
                    return origVehRecoil(...)
                end
            end
        end
    end

    local function suppressWeaponBloomAndRecoil(wcs)
        if not wcs then
            return
        end
        local stateTbl = autoShoot.weaponStateTable
        if not stateTbl then
            local now = os.clock()
            if now - autoShoot.lastWeaponStateTry >= 1 then
                autoShoot.lastWeaponStateTry = now
                local getupvaluesFn = (debug and debug.getupvalues) or getupvalues
                if type(getupvaluesFn) == "function" and type(wcs.getStats) == "function" then
                    local okUps, ups = pcall(getupvaluesFn, wcs.getStats)
                    if okUps and type(ups) == "table" then
                        for _, val in pairs(ups) do
                            if type(val) == "table" and type(val.bloom) == "number" and type(val.sprayCount) == "number" then
                                autoShoot.weaponStateTable = val
                                stateTbl = val
                                break
                            end
                        end
                    end
                end
            end
        end
        if stateTbl then
            stateTbl.bloom = 0
            stateTbl.recoilAccum = 0
            stateTbl.recovering = 0
            stateTbl.hDrift = 0
        end
    end

    local function releaseAutoShootTrigger()
        autoShoot.suppressRecoil = false
        autoShoot.firePending = false
        autoShoot.pendingState = nil
        autoShoot.pendingStats = nil
        if not autoShoot.triggerHeld then
            return
        end
        autoShoot.triggerHeld = false

        local userHoldingLmb = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        if userHoldingLmb then
            return
        end

        local inputSvc = resolveInputClientService()
        if inputSvc and type(inputSvc.trigger) == "function" then
            pcall(inputSvc.trigger, "Fire", "End")
        elseif type(mouse1release) == "function" then
            pcall(mouse1release)
        end
    end

    local function fireAutoShootTrigger(state, stats)
        local inputSvc = resolveInputClientService()
        local wcs = resolveWeaponClientService()
        local mode = state and state.fireMode
        local isSemiOrBurst = (mode == "Single" or mode == "Burst" or (stats and stats.boltAction == true))

        if inputSvc and type(inputSvc.trigger) == "function" then
            if isSemiOrBurst then
                local now = os.clock()
                local wants = false
                if wcs and type(wcs.wantsFire) == "function" then
                    local okWants, res = pcall(wcs.wantsFire)
                    wants = okWants and res == true
                end
                if not wants and (now - autoShoot.lastTapAt) >= 0.04 then
                    autoShoot.lastTapAt = now
                    autoShoot.triggerHeld = false
                    pcall(inputSvc.trigger, "Fire", "Tap")
                end
            else
                local wants = false
                if wcs and type(wcs.wantsFire) == "function" then
                    local okWants, res = pcall(wcs.wantsFire)
                    wants = okWants and res == true
                end
                if not autoShoot.triggerHeld or not wants then
                    autoShoot.triggerHeld = true
                    pcall(inputSvc.trigger, "Fire", "Begin")
                end
            end
        elseif type(mouse1press) == "function" then
            if not autoShoot.triggerHeld then
                autoShoot.triggerHeld = true
                pcall(mouse1press)
            end
        end
    end

    local function canRunAutoShootNow(localCharacter, camService)
        if not autoShoot.enabled then
            return false
        end
        if UserInputService:GetFocusedTextBox() ~= nil then
            return false
        end
        if not (localCharacter and localCharacter.Parent) then
            return false
        end
        if
            localCharacter:GetAttribute("Eliminated") == true
            or localCharacter:GetAttribute("Knocked") == true
            or localCharacter:GetAttribute("Deploy") ~= nil
            or localCharacter:GetAttribute("UsingItem") ~= nil
        then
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

        local inputSvc = resolveInputClientService()
        if inputSvc and type(inputSvc.getContext) == "function" then
            local okCtx, ctx = pcall(inputSvc.getContext)
            if okCtx and ctx ~= "Game" and ctx ~= "Vehicle" then
                return false
            end
        end

        return true
    end

    local function getAutoShootReadyWeapon(localCharacter)
        local wcs = resolveWeaponClientService()
        if not wcs then
            return nil, nil, "other"
        end
        local okStats, stats = pcall(wcs.getStats)
        if not okStats or type(stats) ~= "table" or stats.isGun ~= true or stats.flare == true then
            return nil, nil, "other"
        end
        local okState, state = pcall(wcs.getState)
        if not okState or type(state) ~= "table" then
            return nil, nil, "other"
        end
        if state.equipping == true then
            return nil, nil, "other"
        end
        if localCharacter:GetAttribute("InVehicle") == true and localCharacter:GetAttribute("VehicleSeat") == 1 and state.slot ~= "Pistol" then
            return nil, nil, "other"
        end
        local isShellReload = type(stats.reload) == "table" and stats.reload.Shell == true
        if state.reloading == true and not isShellReload then
            return nil, nil, "reloading"
        end
        local ammo = tonumber(state.ammo) or 0
        if ammo <= 0 then
            local reserve = tonumber(state.reserve) or 0
            local now = os.clock()
            if reserve > 0 and state.reloading ~= true and type(wcs.reload) == "function" and (now - autoShoot.lastReloadAt) >= 1.0 then
                autoShoot.lastReloadAt = now
                pcall(wcs.reload)
            end
            return nil, nil, "reloading"
        end
        return state, stats, nil
    end

    local function resolveMovementClientService()
        if autoPeek.movementService ~= nil then
            return autoPeek.movementService
        end
        local now = os.clock()
        if now - autoPeek.lastMovementTry < 1 then
            return nil
        end
        autoPeek.lastMovementTry = now

        local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
        local systems = relocated and relocated:FindFirstChild("Systems")
        local gameplay = systems and systems:FindFirstChild("Gameplay")
        local moveSys = gameplay and gameplay:FindFirstChild("MovementSystem")
        local pkg = moveSys and moveSys:FindFirstChild("SystemPackage")
        local modScript = pkg and pkg:FindFirstChild("MovementClientService")
        if modScript and modScript:IsA("ModuleScript") then
            local ok, mod = pcall(require, modScript)
            if ok and type(mod) == "table" and type(mod.getState) == "function" then
                autoPeek.movementService = mod
                return mod
            end
        end
        return nil
    end

    local function resolveSettingsClientService()
        if autoPeek.settingsService ~= nil then
            return autoPeek.settingsService
        end
        local now = os.clock()
        if now - autoPeek.lastSettingsTry < 1 then
            return nil
        end
        autoPeek.lastSettingsTry = now

        local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
        local systems = relocated and relocated:FindFirstChild("Systems")
        local core = systems and systems:FindFirstChild("Core")
        local settingsSys = core and core:FindFirstChild("SettingsSystem")
        local pkg = settingsSys and settingsSys:FindFirstChild("SystemPackage")
        local modScript = pkg and pkg:FindFirstChild("SettingsClientService")
        if modScript and modScript:IsA("ModuleScript") then
            local ok, mod = pcall(require, modScript)
            if ok and type(mod) == "table" and type(mod.get) == "function" then
                autoPeek.settingsService = mod
                return mod
            end
        end
        return nil
    end

    local function getEffectiveLeanMode(inputSvc)
        local settingsSvc = resolveSettingsClientService()
        local isPad = false
        if inputSvc and type(inputSvc.padActive) == "function" then
            local okPad, res = pcall(inputSvc.padActive)
            isPad = okPad and res == true
        end
        if settingsSvc then
            local key = isPad and "PadLeanMode" or "LeanMode"
            local okMode, mode = pcall(settingsSvc.get, key)
            if okMode and (mode == "Hold" or mode == "Toggle") then
                return mode
            end
        end
        return isPad and "Toggle" or "Hold"
    end

    local function isActionPhysicallyHeld(inputSvc, actionName, defaultKeyCode)
        local binds = nil
        if inputSvc and type(inputSvc.getKeybinds) == "function" then
            local okBinds, tbl = pcall(inputSvc.getKeybinds)
            if okBinds and type(tbl) == "table" and type(tbl[actionName]) == "table" then
                binds = tbl[actionName]
            end
        end
        if binds and #binds > 0 then
            for _, bind in ipairs(binds) do
                if typeof(bind) == "EnumItem" then
                    if bind.EnumType == Enum.KeyCode then
                        local okDown, down = pcall(UserInputService.IsKeyDown, UserInputService, bind)
                        if okDown and down then
                            return true
                        end
                    elseif bind.EnumType == Enum.UserInputType then
                        local okDown, down = pcall(UserInputService.IsMouseButtonPressed, UserInputService, bind)
                        if okDown and down then
                            return true
                        end
                    end
                end
            end
            return false
        end
        if defaultKeyCode then
            local okDown, down = pcall(UserInputService.IsKeyDown, UserInputService, defaultKeyCode)
            return okDown and down == true
        end
        return false
    end

    local function getMovementLeanInfo(localCharacter)
        local moveSvc = resolveMovementClientService()
        if moveSvc then
            local okState, st = pcall(moveSvc.getState)
            if okState and type(st) == "table" then
                return tonumber(st.lean) or 0,
                    tostring(st.stance or "Stand"),
                    st.sprinting == true,
                    st.swimming == true,
                    st.vaulting == true
            end
        end
        if localCharacter then
            return tonumber(localCharacter:GetAttribute("Lean")) or 0,
                tostring(localCharacter:GetAttribute("Stance") or "Stand"),
                false,
                false,
                false
        end
        return 0, "Stand", false, false, false
    end

    local function canAutoPeekNow(localCharacter)
        if not (localCharacter and localCharacter.Parent) then
            return false, false, 0, "Stand"
        end
        if
            localCharacter:GetAttribute("InVehicle") == true
            or localCharacter:GetAttribute("Knocked") == true
            or localCharacter:GetAttribute("Eliminated") == true
            or localCharacter:GetAttribute("Deploy") ~= nil
            or localCharacter:GetAttribute("UsingItem") ~= nil
        then
            return false, false, 0, "Stand"
        end
        local lean, stance, sprinting, swimming, vaulting = getMovementLeanInfo(localCharacter)
        if stance == "Prone" or sprinting or swimming or vaulting then
            return false, false, lean, stance
        end
        local inputSvc = resolveInputClientService()
        if not inputSvc then
            return false, false, lean, stance
        end
        local leftHeld = isActionPhysicallyHeld(inputSvc, "LeanLeft", Enum.KeyCode.Q)
        local rightHeld = isActionPhysicallyHeld(inputSvc, "LeanRight", Enum.KeyCode.E)
        if leftHeld or rightHeld then
            return false, true, lean, stance
        end
        return true, false, lean, stance
    end

    local function releaseAutoPeek(forceImmediate, localCharacter)
        local side = autoPeek.heldSide
        if side == 0 then
            autoPeek.centerClearSince = nil
            return
        end
        if not forceImmediate and (os.clock() - autoPeek.lastValidAt) < autoPeek.holdDelay then
            return
        end

        local mode = autoPeek.heldMode or "Hold"
        autoPeek.heldSide = 0
        autoPeek.centerClearSince = nil

        local inputSvc = resolveInputClientService()
        if not (inputSvc and type(inputSvc.trigger) == "function") then
            return
        end

        local actionName = side < 0 and "LeanLeft" or "LeanRight"
        local defaultKey = side < 0 and Enum.KeyCode.Q or Enum.KeyCode.E

        if mode == "Toggle" then
            -- Dropzone auto-resets toggle lean internally when sprinting/prone/swimming/vehicle;
            -- only untoggle if character is still able to lean and actually leaned on our side.
            local canLean, _, lean = canAutoPeekNow(localCharacter)
            if canLean and ((lean * side) > 0.05 or (os.clock() - autoPeek.lastToggleAt) < 0.25) then
                pcall(inputSvc.trigger, actionName, "Tap")
            end
        else
            if not isActionPhysicallyHeld(inputSvc, actionName, defaultKey) then
                pcall(inputSvc.trigger, actionName, "End")
            end
        end
    end

    local function applyAutoPeekSide(targetSide, localCharacter, currentLean)
        if targetSide ~= -1 and targetSide ~= 1 then
            return false
        end
        local inputSvc = resolveInputClientService()
        if not (inputSvc and type(inputSvc.trigger) == "function") then
            return false
        end
        if
            isActionPhysicallyHeld(inputSvc, "LeanLeft", Enum.KeyCode.Q)
            or isActionPhysicallyHeld(inputSvc, "LeanRight", Enum.KeyCode.E)
        then
            autoPeek.heldSide = 0
            autoPeek.centerClearSince = nil
            return false
        end

        local now = os.clock()
        local mode = getEffectiveLeanMode(inputSvc)
        local actionName = targetSide < 0 and "LeanLeft" or "LeanRight"

        if autoPeek.heldSide == targetSide then
            if mode == "Hold" and type(inputSvc.isDown) == "function" then
                local okDown, down = pcall(inputSvc.isDown, actionName)
                if okDown and not down then
                    pcall(inputSvc.trigger, actionName, "Begin")
                end
            end
            return true
        end

        if autoPeek.heldSide ~= 0 and (now - autoPeek.lastSwitchAt) < autoPeek.switchCooldown then
            return false
        end

        if mode == "Toggle" then
            -- If the player already manually toggled lean onto this side, avoid toggling it back off.
            if autoPeek.heldSide == 0 and ((currentLean or 0) * targetSide) > 0.35 then
                return false
            end
            pcall(inputSvc.trigger, actionName, "Tap")
            autoPeek.lastToggleAt = now
        else
            if autoPeek.heldSide ~= 0 then
                local oldAction = autoPeek.heldSide < 0 and "LeanLeft" or "LeanRight"
                local oldKey = autoPeek.heldSide < 0 and Enum.KeyCode.Q or Enum.KeyCode.E
                if not isActionPhysicallyHeld(inputSvc, oldAction, oldKey) then
                    pcall(inputSvc.trigger, oldAction, "End")
                end
            end
            pcall(inputSvc.trigger, actionName, "Begin")
        end

        autoPeek.heldSide = targetSide
        autoPeek.heldMode = mode
        autoPeek.lastSwitchAt = now
        return true
    end

    local function getUnleanedCenterOrigin(camPos, localCharacter, camService, currentLean, camera)
        if localCharacter and camService and type(camService.getEye) == "function" then
            local okEye, eyePos, leanVec = pcall(camService.getEye, localCharacter)
            if okEye and typeof(eyePos) == "Vector3" and typeof(leanVec) == "Vector3" then
                return eyePos - leanVec, camPos - leanVec
            end
        end

        local rawEye = camPos
        if localCharacter then
            local head = localCharacter:FindFirstChild("Head")
            if head and head:IsA("BasePart") then
                rawEye = head.Position
            end
        end
        local camRight = camera.CFrame.RightVector
        local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
        if flatRight.Magnitude > 0.01 then
            local approxLean = flatRight.Unit * ((currentLean or 0) * autoPeek.cameraOffsetStuds)
            return rawEye - approxLean, camPos - approxLean
        end
        return rawEye, camPos
    end

    local function computePeekSideInfo(dir, localCharacter, camera, centerEyePos, centerCamPos, stance, baseIgnore)
        local hrp = localCharacter and localCharacter:FindFirstChild("HumanoidRootPart")
        if not (hrp and hrp:IsA("BasePart")) then
            return nil
        end

        local camRight = camera.CFrame.RightVector
        local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
        if flatRight.Magnitude < 0.01 then
            local hrpRight = hrp.CFrame.RightVector
            flatRight = Vector3.new(hrpRight.X, 0, hrpRight.Z)
        end
        if flatRight.Magnitude < 0.01 then
            return nil
        end
        flatRight = flatRight.Unit

        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = baseIgnore
        params.IgnoreWater = true
        pcall(function()
            params.RespectCanCollide = true
        end)

        -- Mirror MovementClientService side-wall lean clamp (2.3 st ray along HRP.RightVector)
        local bodyOrigin = hrp.Position + Vector3.new(0, stance == "Crouch" and 0.2 or 1, 0)
        local bodyHit = Workspace:Raycast(bodyOrigin, hrp.CFrame.RightVector * (dir * autoPeek.bodyRayDist), params)
        local maxLean = 1
        if bodyHit and math.abs(bodyHit.Normal.Y) < 0.5 and not shouldPassThroughObstacle(bodyHit.Instance) then
            maxLean = math.clamp((bodyHit.Distance - autoPeek.bodyMinDist) / autoPeek.bodyRangeDist, 0, 1)
        end
        if maxLean < autoPeek.minLeanFraction then
            return nil
        end

        -- Mirror CameraClientService eye spherecast clamp (0.4 st radius along camera horizontal RightVector)
        local desiredShift = maxLean * autoPeek.cameraOffsetStuds
        local shiftDir = flatRight * dir
        local actualShift = desiredShift
        local okSphere, sphereHit = pcall(Workspace.Spherecast, Workspace, centerEyePos, autoPeek.eyeCollisionRadius, shiftDir * desiredShift, params)
        if not okSphere then
            sphereHit = Workspace:Raycast(centerEyePos, shiftDir * desiredShift, params)
        end
        if sphereHit and not shouldPassThroughObstacle(sphereHit.Instance) then
            actualShift = math.max(0, sphereHit.Distance - 0.05)
        end
        if actualShift < autoPeek.minSideShiftStuds then
            return nil
        end

        local offsetVec = shiftDir * actualShift
        return {
            dir = dir,
            maxLean = maxLean,
            shift = actualShift,
            eyePos = centerEyePos + offsetVec,
            camPos = centerCamPos + offsetVec,
        }
    end

    local function isPointVisibleFromPeekSide(sideInfo, targetPos, targetCharacter, baseIgnore)
        if not sideInfo then
            return false
        end
        if not hasClearLineOfSight(sideInfo.eyePos, targetPos, targetCharacter, baseIgnore) then
            return false
        end
        if (sideInfo.camPos - sideInfo.eyePos).Magnitude > 0.8 then
            if not hasClearLineOfSight(sideInfo.camPos, targetPos, targetCharacter, baseIgnore) then
                return false
            end
        end
        return true
    end

    local function isTargetVisibleFromCenter(camPos, targetPos, targetCharacter, localCharacter, camService, currentLean, camera)
        local baseIgnore = buildVisibilityIgnoreList(localCharacter, targetCharacter)
        local centerEyePos, centerCamPos = getUnleanedCenterOrigin(camPos, localCharacter, camService, currentLean, camera)
        if not hasClearLineOfSight(centerEyePos, targetPos, targetCharacter, baseIgnore) then
            return false
        end
        if (centerCamPos - centerEyePos).Magnitude > 0.8 then
            if not hasClearLineOfSight(centerCamPos, targetPos, targetCharacter, baseIgnore) then
                return false
            end
        end
        return true
    end

    local function choosePeekSideForPoint(targetPos, targetCharacter, centerEyePos, leftSide, rightSide, baseIgnore, preferTppRight)
        local leftOk = isPointVisibleFromPeekSide(leftSide, targetPos, targetCharacter, baseIgnore)
        local rightOk = isPointVisibleFromPeekSide(rightSide, targetPos, targetCharacter, baseIgnore)
        if leftOk and not rightOk then
            return -1
        elseif rightOk and not leftOk then
            return 1
        elseif leftOk and rightOk then
            if autoPeek.heldSide == -1 or autoPeek.heldSide == 1 then
                return autoPeek.heldSide
            end
            if math.abs(rightSide.shift - leftSide.shift) >= 0.25 then
                return rightSide.shift > leftSide.shift and 1 or -1
            end
            if preferTppRight then
                return 1
            end
            local toTarget = targetPos - centerEyePos
            local leftDot = (leftSide.eyePos - centerEyePos):Dot(toTarget)
            local rightDot = (rightSide.eyePos - centerEyePos):Dot(toTarget)
            return rightDot >= leftDot and 1 or -1
        end
        return nil
    end

    local function resolveAutoPeekTarget(camera, localCharacter, camPos, camService, maxDistanceOverride, currentLean, stance)
        local baseIgnore = buildVisibilityIgnoreList(localCharacter, nil)
        local centerEyePos, centerCamPos = getUnleanedCenterOrigin(camPos, localCharacter, camService, currentLean, camera)
        local leftSide = computePeekSideInfo(-1, localCharacter, camera, centerEyePos, centerCamPos, stance, baseIgnore)
        local rightSide = computePeekSideInfo(1, localCharacter, camera, centerEyePos, centerCamPos, stance, baseIgnore)
        if not (leftSide or rightSide) then
            return nil, nil, nil
        end

        local preferTppRight = (centerCamPos - centerEyePos).Magnitude > 0.8
        local viewportSize = camera.ViewportSize
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local isNearestMode = string.lower(tostring(aimbotTargetPart or "head")) == "nearest"
        local maxDist = math.min(maxDistanceOverride or AIMBOT_MAX_DISTANCE, AIMBOT_MAX_DISTANCE)

        local function rawScreenDist(pos)
            return getScreenDistanceInFov(camera, pos, centerX, centerY, math.huge)
        end

        local function evalCandidate(enemyModel, isLocked)
            local quickPart = enemyModel:FindFirstChild("Head") or enemyModel:FindFirstChild("HumanoidRootPart")
            if quickPart and quickPart:IsA("BasePart") and (quickPart.Position - camPos).Magnitude > (maxDist + 10) then
                return nil
            end
            local targetPos = nil
            local pickedZone = nil
            local chosenSide = nil
            if isNearestMode then
                local visFn = function(pos)
                    return choosePeekSideForPoint(pos, enemyModel, centerEyePos, leftSide, rightSide, baseIgnore, preferTppRight) ~= nil
                end
                targetPos, pickedZone = aimHumanizer:resolveNearestZonePos(enemyModel, getTargetPartPosition, rawScreenDist, isLocked, visFn)
                if targetPos then
                    chosenSide = choosePeekSideForPoint(targetPos, enemyModel, centerEyePos, leftSide, rightSide, baseIgnore, preferTppRight)
                end
            else
                targetPos = getTargetPartPosition(enemyModel, aimbotTargetPart)
            end
            if not targetPos then
                return nil
            end
            local dist = (targetPos - camPos).Magnitude
            if dist <= 1 or dist > maxDist then
                return nil
            end
            local screenDist = getScreenDistanceInFov(camera, targetPos, centerX, centerY, aimbotFovRadius)
            if not screenDist and isLocked and (aimbotBulletDrop or aimbotMovePrediction) then
                local _, compensatedPos = computeBallisticsAim(camPos, targetPos, enemyModel)
                screenDist = getScreenDistanceInFov(camera, compensatedPos, centerX, centerY, aimbotFovRadius)
            end
            if not screenDist then
                return nil
            end
            if not chosenSide then
                chosenSide = choosePeekSideForPoint(targetPos, enemyModel, centerEyePos, leftSide, rightSide, baseIgnore, preferTppRight)
            end
            if not chosenSide then
                return nil
            end
            return targetPos, pickedZone, chosenSide, screenDist, dist
        end

        if lockedTargetModel and isValidEnemyCharacter(localCharacter, lockedTargetModel) then
            local lockedPos, _, lockedSide = evalCandidate(lockedTargetModel, true)
            if lockedPos and lockedSide then
                aimHumanizer:notifyTargetActive(lockedTargetModel)
                return lockedTargetModel, lockedPos, lockedSide
            end
        end

        if lockedTargetModel ~= nil then
            lockedTargetModel = nil
            aimHumanizer:notifyTargetLost()
        end

        if not aimHumanizer:canAcquireNewTarget() then
            return nil, nil, nil
        end

        local bestModel = nil
        local bestPos = nil
        local bestSide = nil
        local bestZone = nil
        local bestBucket = math.huge
        local bestPrimary = math.huge
        local bestSecondary = math.huge

        for _, enemyModel in ipairs(collectEnemyCandidates(localCharacter)) do
            local targetPos, pickedZone, chosenSide, screenDist, dist = evalCandidate(enemyModel, false)
            if targetPos and chosenSide then
                local bucket, primary, secondary = scoreEnemyCandidate(enemyModel, screenDist, dist)
                if isBetterCandidate(bucket, primary, secondary, bestBucket, bestPrimary, bestSecondary) then
                    bestBucket = bucket
                    bestPrimary = primary
                    bestSecondary = secondary
                    bestModel = enemyModel
                    bestPos = targetPos
                    bestSide = chosenSide
                    bestZone = pickedZone
                end
            end
        end

        if bestModel then
            lockedTargetModel = bestModel
            aimHumanizer.lockedZone = bestZone
            aimHumanizer:notifyTargetActive(bestModel)
        end
        return bestModel, bestPos, bestSide
    end

    local function applyAimDirection(camService, camPos, dir, compensatedTargetPos)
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
                local targetYaw = math.deg(math.atan2(-dir.X, -dir.Z))
                local targetPitch = math.deg(math.asin(math.clamp(dir.Y, -1, 1)))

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
            pendingFallbackTargetPos = camPos + dir * aimDist
        end
    end

    local function resolveViewmodelClientService()
        if autoShoot.viewmodelService ~= nil then
            return autoShoot.viewmodelService
        end
        local now = os.clock()
        if now - autoShoot.lastViewmodelTry < 1 then
            return nil
        end
        autoShoot.lastViewmodelTry = now

        local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
        local systems = relocated and relocated:FindFirstChild("Systems")
        local presentation = systems and systems:FindFirstChild("Presentation")
        local vmSystem = presentation and presentation:FindFirstChild("ViewmodelSystem")
        local pkg = vmSystem and vmSystem:FindFirstChild("SystemPackage")
        local modScript = pkg and pkg:FindFirstChild("ViewmodelClientService")
        if modScript and modScript:IsA("ModuleScript") then
            local ok, mod = pcall(require, modScript)
            if ok and type(mod) == "table" and type(mod.getAdsRaw) == "function" then
                autoShoot.viewmodelService = mod
                return autoShoot.viewmodelService
            end
        end
        return nil
    end

    local function resetAutoShootScopeTracking()
        autoShoot.scopeEnteredAt = nil
        autoShoot.scopeWeaponSig = nil
    end

    local function resolveWeaponScopeDelay(camService, weaponStats)
        local adsTime = tonumber(weaponStats and weaponStats.adsTime)
        if not adsTime or adsTime <= 0 then
            if camService and type(camService.getAdsView) == "function" then
                local okView, _, viewTime = pcall(camService.getAdsView)
                if okView and type(viewTime) == "number" and viewTime > 0 then
                    adsTime = viewTime
                end
            end
        end
        if not adsTime or adsTime <= 0 then
            adsTime = 0.25
        end
        return adsTime
    end

    local function isPlayerOnScope(camService, weaponState)
        if weaponState and weaponState.ads == true then
            return true
        end
        if camService then
            if type(camService.isADS) == "function" then
                local okAds, isAds = pcall(camService.isADS)
                if okAds and isAds == true then
                    return true
                end
            end
            if type(camService.getMode) == "function" then
                local okMode, mode = pcall(camService.getMode)
                if okMode and mode == "ADS" then
                    return true
                end
            end
        end
        return false
    end

    local function evaluateScopeReadiness(camService, weaponState, weaponStats)
        if not isPlayerOnScope(camService, weaponState) then
            resetAutoShootScopeTracking()
            return false, false
        end

        local now = os.clock()
        local adsDelay = resolveWeaponScopeDelay(camService, weaponStats)
        local weaponSig = tostring(weaponStats and weaponStats.id or "") .. "|" .. tostring(adsDelay)
        if autoShoot.scopeEnteredAt == nil or autoShoot.scopeWeaponSig ~= weaponSig then
            autoShoot.scopeEnteredAt = now
            autoShoot.scopeWeaponSig = weaponSig
        end

        local elapsed = now - autoShoot.scopeEnteredAt
        local eyeReady = true
        if camService and type(camService.getEyeAlpha) == "function" then
            local okEye, eyeAlpha = pcall(camService.getEyeAlpha)
            if okEye and type(eyeAlpha) == "number" and eyeAlpha < 0.99 and elapsed < 0.16 then
                eyeReady = false
            end
        end

        local vmReady = false
        local vmService = resolveViewmodelClientService()
        if vmService then
            local okRaw, adsRaw = pcall(vmService.getAdsRaw)
            if okRaw and type(adsRaw) == "number" and adsRaw >= 0.999 then
                vmReady = true
            end
        end

        return true, eyeReady and (vmReady or elapsed >= adsDelay)
    end

    local smartThrow = smartThrowMod.create({
        Workspace = Workspace,
        ReplicatedStorage = ReplicatedStorage,
        UserInputService = UserInputService,
        CollectionService = CollectionService,
        LocalPlayer = LocalPlayer,
        resolveInputClientService = resolveInputClientService,
        isValidEnemyCharacter = isValidEnemyCharacter,
        collectEnemyCandidates = collectEnemyCandidates,
        scoreEnemyCandidate = scoreEnemyCandidate,
        isBetterCandidate = isBetterCandidate,
        getScreenDistanceInFov = getScreenDistanceInFov,
        applyAimDirection = applyAimDirection,
    })

    local function stepAimbotPre()
        pendingFallbackTargetPos = nil

        local camera = Workspace.CurrentCamera
        if not camera then
            resetAutoShootScopeTracking()
            releaseAutoShootTrigger()
            releaseAutoPeek(true, nil)
            smartThrow:reset()
            lockedTargetModel = nil
            aimHumanizer:reset(true)
            return
        end

        local localCharacter = resolveLocalCharacter()
        local camService = resolveCameraClientService()

        -- Smart Auto Throw (Frag, Molotov, Stun, Smoke): active only while holding a throwable
        if smartThrow:stepPre(camera, localCharacter, camService) then
            resetAutoShootScopeTracking()
            releaseAutoShootTrigger()
            releaseAutoPeek(true, localCharacter)
            return
        end

        -- Auto Shoot with Aimbot: combines all Aimbot settings (Target, Priority, Wall Check,
        -- Bullet Drop, Movement Prediction, Smoothness, Max Turn Speed, Switch Delay,
        -- Micro-Sway, Deadzone, and FOV) with automatic firing, Smart Auto Peek, and no recoil.
        if autoShoot.enabled then
            if canRunAutoShootNow(localCharacter, camService) then
                local weaponState, weaponStats, weaponUnreadyReason = getAutoShootReadyWeapon(localCharacter)
                if weaponState and weaponStats then
                    local scopeAllowed = true
                    local scopeReady = true
                    if autoShoot.onlyOnScope then
                        scopeAllowed, scopeReady = evaluateScopeReadiness(camService, weaponState, weaponStats)
                    else
                        resetAutoShootScopeTracking()
                    end

                    if scopeAllowed then
                        local now = os.clock()
                        local camPos, currentLook = getAimCameraRay(camService, camera)
                        local canPeek, isManualLean, currentLean, currentStance = false, false, 0, "Stand"
                        if autoPeek.enabled then
                            canPeek, isManualLean, currentLean, currentStance = canAutoPeekNow(localCharacter)
                            if not canPeek then
                                if isManualLean then
                                    autoPeek.heldSide = 0
                                    autoPeek.centerClearSince = nil
                                else
                                    releaseAutoPeek(true, localCharacter)
                                end
                            end
                        elseif autoPeek.heldSide ~= 0 then
                            releaseAutoPeek(true, localCharacter)
                        end

                        local preserveLock = autoPeek.enabled and canPeek
                        local autoModel, autoPos = resolveBestEnemyTarget(camera, localCharacter, camPos, camService, autoShoot.range, preserveLock)
                        local peekWaitingForClear = false

                        if autoModel and autoPos then
                            if autoPeek.enabled and canPeek then
                                if autoPeek.heldSide ~= 0 then
                                    -- Keep holding peek while cover still blocks unleaned center; un-peek once center stays clear.
                                    if isTargetVisibleFromCenter(camPos, autoPos, autoModel, localCharacter, camService, currentLean, camera) then
                                        autoPeek.centerClearSince = autoPeek.centerClearSince or now
                                        if (now - autoPeek.centerClearSince) >= autoPeek.centerClearGrace then
                                            releaseAutoPeek(true, localCharacter)
                                        end
                                    elseif not aimbotWallCheck and not isTargetVisible(camPos, autoPos, autoModel, localCharacter, camService) then
                                        local baseIgnore = buildVisibilityIgnoreList(localCharacter, autoModel)
                                        local centerEyePos, centerCamPos = getUnleanedCenterOrigin(camPos, localCharacter, camService, currentLean, camera)
                                        local leftSide = computePeekSideInfo(-1, localCharacter, camera, centerEyePos, centerCamPos, currentStance, baseIgnore)
                                        local rightSide = computePeekSideInfo(1, localCharacter, camera, centerEyePos, centerCamPos, currentStance, baseIgnore)
                                        local preferTppRight = (centerCamPos - centerEyePos).Magnitude > 0.8
                                        local chosenSide = choosePeekSideForPoint(autoPos, autoModel, centerEyePos, leftSide, rightSide, baseIgnore, preferTppRight)
                                        if chosenSide then
                                            autoPeek.lastValidAt = now
                                            autoPeek.centerClearSince = nil
                                            applyAutoPeekSide(chosenSide, localCharacter, currentLean)
                                            peekWaitingForClear = true
                                        else
                                            releaseAutoPeek(false, localCharacter)
                                        end
                                    else
                                        autoPeek.lastValidAt = now
                                        autoPeek.centerClearSince = nil
                                        applyAutoPeekSide(autoPeek.heldSide, localCharacter, currentLean)
                                    end
                                elseif not aimbotWallCheck and not isTargetVisible(camPos, autoPos, autoModel, localCharacter, camService) then
                                    -- Even with wall check off, lean around cover if a side opens a clean shot.
                                    local baseIgnore = buildVisibilityIgnoreList(localCharacter, autoModel)
                                    local centerEyePos, centerCamPos = getUnleanedCenterOrigin(camPos, localCharacter, camService, currentLean, camera)
                                    local leftSide = computePeekSideInfo(-1, localCharacter, camera, centerEyePos, centerCamPos, currentStance, baseIgnore)
                                    local rightSide = computePeekSideInfo(1, localCharacter, camera, centerEyePos, centerCamPos, currentStance, baseIgnore)
                                    local preferTppRight = (centerCamPos - centerEyePos).Magnitude > 0.8
                                    local chosenSide = choosePeekSideForPoint(autoPos, autoModel, centerEyePos, leftSide, rightSide, baseIgnore, preferTppRight)
                                    if chosenSide then
                                        autoPeek.lastValidAt = now
                                        autoPeek.centerClearSince = nil
                                        applyAutoPeekSide(chosenSide, localCharacter, currentLean)
                                        peekWaitingForClear = true
                                    end
                                end
                            end
                        elseif autoPeek.enabled and canPeek then
                            local peekModel, peekPos, peekSide = resolveAutoPeekTarget(camera, localCharacter, camPos, camService, autoShoot.range, currentLean, currentStance)
                            if peekModel and peekPos and peekSide then
                                autoModel = peekModel
                                autoPos = peekPos
                                autoPeek.lastValidAt = now
                                autoPeek.centerClearSince = nil
                                applyAutoPeekSide(peekSide, localCharacter, currentLean)
                                peekWaitingForClear = true
                            else
                                if lockedTargetModel ~= nil then
                                    lockedTargetModel = nil
                                    aimHumanizer:notifyTargetLost()
                                end
                                releaseAutoPeek(false, localCharacter)
                            end
                        end

                        if autoModel and autoPos then
                            local swayedTargetPos = aimHumanizer:applyMicroSway(camPos, autoPos)
                            local aimDir, compensatedTargetPos = computeBallisticsAim(camPos, swayedTargetPos, autoModel)
                            if aimDir then
                                local steeredDir = aimHumanizer:steerDirection(currentLook, aimDir)
                                if steeredDir then
                                    applyAimDirection(camService, camPos, steeredDir, compensatedTargetPos)
                                end

                                -- Wait until smooth/turn-limited steering is aligned, scoping animation finishes
                                -- (when Only On Scope is on), AND actual leaned line-of-sight clears cover before firing.
                                local effectiveDir = steeredDir or currentLook
                                local angleDeg = math.deg(math.acos(math.clamp(effectiveDir.Unit:Dot(aimDir.Unit), -1, 1)))
                                local fireThresholdDeg = math.max((tonumber(aimHumanizer.config.deadzoneDeg) or 0) + 1.5, 2.5)
                                local lineClear = (not peekWaitingForClear) or isTargetVisible(camPos, autoPos, autoModel, localCharacter, camService)
                                if angleDeg <= fireThresholdDeg and scopeReady and lineClear then
                                    ensureNoRecoilHooks(camService)
                                    autoShoot.suppressRecoil = true
                                    suppressWeaponBloomAndRecoil(resolveWeaponClientService())
                                    autoShoot.firePending = true
                                    autoShoot.pendingState = weaponState
                                    autoShoot.pendingStats = weaponStats
                                else
                                    releaseAutoShootTrigger()
                                end
                                return
                            end
                        end
                    else
                        releaseAutoPeek(true, localCharacter)
                    end
                else
                    resetAutoShootScopeTracking()
                    if weaponUnreadyReason == "reloading" then
                        releaseAutoPeek(autoPeek.unpeekOnReload, localCharacter)
                    else
                        releaseAutoPeek(true, localCharacter)
                    end
                end
            else
                resetAutoShootScopeTracking()
                releaseAutoPeek(true, localCharacter)
            end
            releaseAutoShootTrigger()
        else
            resetAutoShootScopeTracking()
            releaseAutoPeek(true, localCharacter)
        end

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

        applyAimDirection(camService, camPos, steeredDir, compensatedTargetPos)
    end

    local function stepAimbotPost()
        local targetPos = pendingFallbackTargetPos
        if targetPos then
            pendingFallbackTargetPos = nil

            local camera = Workspace.CurrentCamera
            if camera then
                local camPos = camera.CFrame.Position
                if (targetPos - camPos).Magnitude > 0.01 then
                    camera.CFrame = CFrame.lookAt(camPos, targetPos)
                end
            end
        end

        if autoShoot.firePending then
            local state = autoShoot.pendingState
            local stats = autoShoot.pendingStats
            autoShoot.firePending = false
            autoShoot.pendingState = nil
            autoShoot.pendingStats = nil
            if autoShoot.enabled and state and stats then
                fireAutoShootTrigger(state, stats)
            end
        end

        smartThrow:stepPost()
    end

    local function stopCombatLoop()
        releaseAutoShootTrigger()
        releaseAutoPeek(true, resolveLocalCharacter())
        smartThrow:reset()
        lockedTargetModel = nil
        pendingFallbackTargetPos = nil
        table.clear(targetVelTracker)
        aimHumanizer:reset(true)
        autoShoot.loopBound = false
        pcall(function()
            RunService:UnbindFromRenderStep(AIMBOT_PRE_STEP_NAME)
        end)
        pcall(function()
            RunService:UnbindFromRenderStep(AIMBOT_POST_STEP_NAME)
        end)
    end

    local function syncCombatLoop()
        if aimbotEnabled or autoShoot.enabled or smartThrow:isActive() then
            if not autoShoot.loopBound then
                autoShoot.loopBound = true
                pcall(function()
                    RunService:UnbindFromRenderStep(AIMBOT_PRE_STEP_NAME)
                end)
                pcall(function()
                    RunService:UnbindFromRenderStep(AIMBOT_POST_STEP_NAME)
                end)
                RunService:BindToRenderStep(AIMBOT_PRE_STEP_NAME, Enum.RenderPriority.Camera.Value, stepAimbotPre)
                RunService:BindToRenderStep(AIMBOT_POST_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, stepAimbotPost)
            end
        else
            stopCombatLoop()
        end
    end

    MainTab:CreateSection("Aimbot & Shooting")

    local aimbotToggle
    local function formatAimbotSummary()
        return string.format(
            "%s · %s · Smooth %s · FOV %dpx",
            tostring(aimbotTargetPart),
            tostring(aimbotTargetPriority),
            tostring(aimHumanizer.config.smoothness),
            math.floor(aimbotFovRadius + 0.5)
        )
    end
    local function refreshAimbotSummary()
        if aimbotToggle and aimbotToggle.SetSummary then
            aimbotToggle:SetSummary(formatAimbotSummary())
        end
    end

    aimbotToggle = MainTab:CreateToggle({
        Name = "Aimbot",
        Summary = formatAimbotSummary(),
        Flag = "dropzone_aimbot_enabled",
        CurrentValue = false,
        Keybind = "T",
        KeybindFlag = "dropzone_aimbot_hotkey",
        IgnoreGameProcessed = true,
        Callback = function(enabled)
            aimbotEnabled = enabled == true
            updateFovCircleVisuals()
            if not aimbotEnabled then
                lockedTargetModel = nil
                aimHumanizer:reset(true)
            end
            syncCombatLoop()
            if aimbotEnabled then
                mountNotify({
                    Title = "Aimbot",
                    Content = "Enabled (hold RMB to lock on " .. aimbotTargetPart .. " inside FOV)",
                })
            else
                mountNotify({
                    Title = "Aimbot",
                    Content = "Disabled",
                })
            end
        end,
    })

    local aimbotPanel = aimbotToggle and aimbotToggle.CreateConfigPanel and aimbotToggle:CreateConfigPanel({
        Title = "Aimbot Settings",
        Tooltip = "Configure Aimbot",
    }) or nil

    local targetingTarget = aimbotPanel and aimbotPanel:CreateGroup("Targeting") or MainTab
    local ballisticsTarget = aimbotPanel and aimbotPanel:CreateGroup("Ballistics") or MainTab
    local humanizerTarget = aimbotPanel and aimbotPanel:CreateGroup("Humanizer") or MainTab
    local fovTarget = aimbotPanel and aimbotPanel:CreateGroup("FOV") or MainTab

    targetingTarget:CreateDropdown({
        Name = "Target",
        Flag = "dropzone_aimbot_target",
        Options = AIMBOT_TARGET_OPTIONS,
        CurrentOption = { aimbotTargetPart },
        MultipleOptions = false,
        Callback = function(value)
            local picked = dropdownFirst(value)
            if type(picked) == "string" and #picked > 0 then
                aimbotTargetPart = picked
                refreshAimbotSummary()
            end
        end,
    })

    targetingTarget:CreateDropdown({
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
                refreshAimbotSummary()
            end
        end,
    })

    targetingTarget:CreateToggle({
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

    ballisticsTarget:CreateToggle({
        Name = "Bullet Drop Compensation",
        Flag = "dropzone_aimbot_bullet_drop",
        CurrentValue = aimbotBulletDrop,
        Callback = function(enabled)
            aimbotBulletDrop = enabled == true
        end,
    })

    ballisticsTarget:CreateToggle({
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

    ballisticsTarget:CreateSlider({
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

    humanizerTarget:CreateSlider({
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
                refreshAimbotSummary()
            end
        end,
    })

    humanizerTarget:CreateSlider({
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

    humanizerTarget:CreateSlider({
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

    humanizerTarget:CreateSlider({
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

    humanizerTarget:CreateSlider({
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

    fovTarget:CreateSlider({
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
                refreshAimbotSummary()
            end
        end,
    })

    fovTarget:CreateSlider({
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

    fovTarget:CreateSlider({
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

    local autoShootToggle
    local function formatAutoShootSummary()
        local scopeLabel = autoShoot.onlyOnScope and "Only on scope" or "Hip & ADS"
        local peekLabel = autoPeek.enabled and " · Auto Peek" or ""
        return string.format("No recoil%s · %s · %d st", peekLabel, scopeLabel, math.floor(autoShoot.range + 0.5))
    end
    local function refreshAutoShootSummary()
        if autoShootToggle and autoShootToggle.SetSummary then
            autoShootToggle:SetSummary(formatAutoShootSummary())
        end
    end

    autoShootToggle = MainTab:CreateToggle({
        Name = "Auto Shoot with Aimbot",
        Summary = formatAutoShootSummary(),
        Flag = "dropzone_autoshoot_enabled",
        CurrentValue = false,
        Keybind = "Y",
        KeybindFlag = "dropzone_autoshoot_hotkey",
        IgnoreGameProcessed = true,
        Callback = function(enabled)
            autoShoot.enabled = enabled == true
            updateFovCircleVisuals()
            if autoShoot.enabled then
                ensureNoRecoilHooks(resolveCameraClientService())
            else
                releaseAutoShootTrigger()
                releaseAutoPeek(true, resolveLocalCharacter())
            end
            syncCombatLoop()
            mountNotify({
                Title = "Auto Shoot",
                Content = autoShoot.enabled
                    and ("Enabled (no recoil, " .. aimbotTargetPart .. " inside FOV, priority: " .. aimbotTargetPriority .. ", range: " .. tostring(autoShoot.range) .. " st" .. (autoPeek.enabled and ", Auto Peek" or "") .. ")")
                    or "Disabled",
            })
        end,
    })

    local autoShootPanel = autoShootToggle and autoShootToggle.CreateConfigPanel and autoShootToggle:CreateConfigPanel({
        Title = "Auto Shoot Settings",
        Tooltip = "Configure Auto Shoot",
    }) or nil

    local autoShootGeneralTarget = autoShootPanel and autoShootPanel:CreateGroup("General") or MainTab
    local autoShootPeekTarget = autoShootPanel and autoShootPanel:CreateGroup("Smart Auto Peek") or MainTab

    autoShootGeneralTarget:CreateToggle({
        Name = "Auto Shoot Only On Scope",
        Content = "Only fire Auto Shoot after the current weapon finishes its ADS / scoping animation",
        Flag = "dropzone_autoshoot_only_on_scope",
        CurrentValue = autoShoot.onlyOnScope,
        Keybind = "U",
        KeybindFlag = "dropzone_autoshoot_only_on_scope_hotkey",
        IgnoreGameProcessed = true,
        Callback = function(enabled)
            autoShoot.onlyOnScope = enabled == true
            if not autoShoot.onlyOnScope then
                resetAutoShootScopeTracking()
            elseif not isPlayerOnScope(resolveCameraClientService(), nil) then
                resetAutoShootScopeTracking()
                releaseAutoShootTrigger()
                releaseAutoPeek(true, resolveLocalCharacter())
            end
            refreshAutoShootSummary()
            mountNotify({
                Title = "Auto Shoot Only On Scope",
                Content = autoShoot.onlyOnScope and "Enabled (waits for weapon ADS / scope animation)" or "Disabled",
            })
        end,
    })

    autoShootGeneralTarget:CreateSlider({
        Name = "Auto Shoot Range",
        Content = "Max distance to auto-acquire and shoot nearby enemies",
        Flag = "dropzone_autoshoot_range",
        Range = { 50, 2800 },
        Increment = 25,
        Suffix = " st",
        CurrentValue = autoShoot.range,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                autoShoot.range = math.clamp(parsed, 50, 2800)
                refreshAutoShootSummary()
            end
        end,
    })

    autoShootPeekTarget:CreateToggle({
        Name = "Auto Peek (Smart Left/Right)",
        Content = "Automatically lean left or right around cover when an enemy in FOV is blocked from center, then wait for clear LOS before shooting",
        Flag = "dropzone_autoshoot_auto_peek",
        CurrentValue = autoPeek.enabled,
        Callback = function(enabled)
            autoPeek.enabled = enabled == true
            if not autoPeek.enabled then
                releaseAutoPeek(true, resolveLocalCharacter())
            end
            refreshAutoShootSummary()
            mountNotify({
                Title = "Auto Peek",
                Content = autoPeek.enabled
                    and "Enabled (leans left/right around cover for Auto Shoot)"
                    or "Disabled",
            })
        end,
    })

    autoShootPeekTarget:CreateToggle({
        Name = "Un-Peek While Reloading",
        Content = "Immediately lean back behind cover when reloading or out of ammo",
        Flag = "dropzone_autoshoot_peek_unpeek_reload",
        CurrentValue = autoPeek.unpeekOnReload,
        Callback = function(enabled)
            autoPeek.unpeekOnReload = enabled == true
        end,
    })

    autoShootPeekTarget:CreateSlider({
        Name = "Peek Release Delay",
        Content = "How long to hold the lean after a target disappears before returning behind cover",
        Flag = "dropzone_autoshoot_peek_hold_delay",
        Range = { 0.05, 1.0 },
        Increment = 0.05,
        Suffix = "s",
        CurrentValue = autoPeek.holdDelay,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                autoPeek.holdDelay = math.clamp(parsed, 0.05, 1.0)
            end
        end,
    })

    local function setupSmartThrowSection()
        local smartThrowToggle
        local function formatSmartThrowSummary()
            local cfg = smartThrow.config
            local extras = {}
            if cfg.autoCookFrag then
                table.insert(extras, "Auto Cook")
            end
            if cfg.allowWallBounce then
                table.insert(extras, "Bank")
            end
            local extraText = #extras > 0 and (" · " .. table.concat(extras, " & ")) or ""
            return string.format("%s%s · %d st", tostring(cfg.triggerMode), extraText, math.floor(cfg.maxRange + 0.5))
        end
        local function refreshSmartThrowSummary()
            if smartThrowToggle and smartThrowToggle.SetSummary then
                smartThrowToggle:SetSummary(formatSmartThrowSummary())
            end
        end

        smartThrowToggle = MainTab:CreateToggle({
            Name = "Smart Auto Throw",
            Summary = formatSmartThrowSummary(),
            Content = "Smart ballistic aim & throw for Frag, Molotov, Stun & Smoke (window glass compensation, cover side-splash & wall bank shots)",
            Flag = "dropzone_smart_throw_enabled",
            CurrentValue = false,
            Keybind = "J",
            KeybindFlag = "dropzone_smart_throw_hotkey",
            IgnoreGameProcessed = true,
            Callback = function(enabled)
                smartThrow.config.enabled = enabled == true
                if not smartThrow.config.enabled then
                    smartThrow:reset()
                end
                syncCombatLoop()
                mountNotify({
                    Title = "Smart Auto Throw",
                    Content = smartThrow.config.enabled
                        and ("Enabled (" .. tostring(smartThrow.config.triggerMode) .. " · equip Frag / Molotov / Stun)")
                        or "Disabled",
                })
            end,
        })

        local throwPanel = smartThrowToggle and smartThrowToggle.CreateConfigPanel and smartThrowToggle:CreateConfigPanel({
            Title = "Smart Throw Settings",
            Tooltip = "Configure Smart Auto Throw",
        }) or nil

        local throwTriggerTarget = throwPanel and throwPanel:CreateGroup("Trigger & Targeting") or MainTab
        local throwPhysicsTarget = throwPanel and throwPanel:CreateGroup("Trajectory & Physics") or MainTab

        throwTriggerTarget:CreateDropdown({
            Name = "Throw Trigger Mode",
            Content = "Auto Throw pulls pin & throws automatically when holding a throwable; On Pin Pull aims only while you hold LMB",
            Flag = "dropzone_smart_throw_mode",
            Options = { "Auto Throw", "On Pin Pull (LMB)" },
            CurrentOption = { smartThrow.config.triggerMode },
            MultipleOptions = false,
            Callback = function(value)
                local picked = dropdownFirst(value)
                if picked == "Auto Throw" or picked == "On Pin Pull (LMB)" then
                    smartThrow.config.triggerMode = picked
                    refreshSmartThrowSummary()
                end
            end,
        })

        throwTriggerTarget:CreateSlider({
            Name = "Max Throw Range",
            Content = "Max distance to search for throwable targets",
            Flag = "dropzone_smart_throw_range",
            Range = { 30, 220 },
            Increment = 5,
            Suffix = " st",
            CurrentValue = smartThrow.config.maxRange,
            Callback = function(value)
                local parsed = parseSliderNumber(value)
                if parsed then
                    smartThrow.config.maxRange = math.clamp(parsed, 30, 220)
                    refreshSmartThrowSummary()
                end
            end,
        })

        throwTriggerTarget:CreateSlider({
            Name = "Throw FOV Radius",
            Content = "Screen radius around crosshair used to pick a throwable target",
            Flag = "dropzone_smart_throw_fov",
            Range = { 60, 500 },
            Increment = 10,
            Suffix = "px",
            CurrentValue = smartThrow.config.fovRadius,
            Callback = function(value)
                local parsed = parseSliderNumber(value)
                if parsed then
                    smartThrow.config.fovRadius = math.clamp(parsed, 60, 500)
                end
            end,
        })

        throwTriggerTarget:CreateToggle({
            Name = "Include Smoke Grenade",
            Content = "Also auto-aim/throw Smoke Grenades at enemies (leave Off to keep Smokes for manual cover/revives)",
            Flag = "dropzone_smart_throw_include_smoke",
            CurrentValue = smartThrow.config.includeSmoke,
            Callback = function(enabled)
                smartThrow.config.includeSmoke = enabled == true
            end,
        })

        throwPhysicsTarget:CreateToggle({
            Name = "Auto Cook Frag",
            Content = "Automatically cook Frag grenades to match flight time so they detonate right on arrival",
            Flag = "dropzone_smart_throw_auto_cook",
            CurrentValue = smartThrow.config.autoCookFrag,
            Callback = function(enabled)
                smartThrow.config.autoCookFrag = enabled == true
                refreshSmartThrowSummary()
            end,
        })

        throwPhysicsTarget:CreateToggle({
            Name = "Wall Bank / Bounce Shots",
            Content = "Bounce Frag/Stun off interior walls or shatter Molotov on nearby room walls when direct paths are blocked",
            Flag = "dropzone_smart_throw_wall_bounce",
            CurrentValue = smartThrow.config.allowWallBounce,
            Callback = function(enabled)
                smartThrow.config.allowWallBounce = enabled == true
                refreshSmartThrowSummary()
            end,
        })

        throwPhysicsTarget:CreateToggle({
            Name = "High Arc Lob Over Cover",
            Content = "Allow steep high-arc throws to clear tall walls, rocks, and rooftops",
            Flag = "dropzone_smart_throw_high_arc",
            CurrentValue = smartThrow.config.allowHighArc,
            Callback = function(enabled)
                smartThrow.config.allowHighArc = enabled == true
            end,
        })

        throwPhysicsTarget:CreateToggle({
            Name = "Auto Underhand (Close Range)",
            Content = "Automatically switch to underhand throws when close to target or under low ceilings",
            Flag = "dropzone_smart_throw_underhand",
            CurrentValue = smartThrow.config.allowUnderhand,
            Callback = function(enabled)
                smartThrow.config.allowUnderhand = enabled == true
            end,
        })

        throwPhysicsTarget:CreateToggle({
            Name = "Target Move Prediction",
            Content = "Lead moving targets horizontally (wall-clamped so throws do not aim inside walls)",
            Flag = "dropzone_smart_throw_move_pred",
            CurrentValue = smartThrow.config.movePrediction,
            Callback = function(enabled)
                smartThrow.config.movePrediction = enabled == true
            end,
        })

        throwPhysicsTarget:CreateToggle({
            Name = "3D Trajectory & Blast Preview",
            Content = "Draw the calculated 3D arc, landing ring, blast/fire radius, and predicted damage label",
            Flag = "dropzone_smart_throw_preview",
            CurrentValue = smartThrow.config.showTrajectory,
            Callback = function(enabled)
                smartThrow.config.showTrajectory = enabled == true
                if not smartThrow.config.showTrajectory and smartThrow.hidePreview then
                    smartThrow:hidePreview()
                end
            end,
        })
    end

    setupSmartThrowSection()

    local function setupCombatUtilitiesSection()
        local autoDoorsEnabled = false
        local autoDoorsConn = nil
        local lastDoorTick = 0
        local doorCooldowns = setmetatable({}, { __mode = "k" })
        local doorSvcCache = nil
        local lastDoorSvcTry = 0
        local healSvcCache = nil
        local lastHealSvcTry = 0

        local function resolveDoorService()
            if doorSvcCache then
                return doorSvcCache
            end
            local now = os.clock()
            if (now - lastDoorSvcTry) < 1.5 then
                return nil
            end
            lastDoorSvcTry = now
            local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
            local systems = relocated and relocated:FindFirstChild("Systems")
            local gameplay = systems and systems:FindFirstChild("Gameplay")
            local doorSys = gameplay and gameplay:FindFirstChild("DoorSystem")
            local pkg = doorSys and doorSys:FindFirstChild("SystemPackage")
            local modScript = pkg and pkg:FindFirstChild("DoorClientService")
            if modScript and modScript:IsA("ModuleScript") then
                local ok, mod = pcall(require, modScript)
                if ok and type(mod) == "table" and type(mod.getTarget) == "function" and type(mod.toggle) == "function" then
                    doorSvcCache = mod
                    return mod
                end
            end
            return nil
        end

        local function resolveHealService()
            if healSvcCache then
                return healSvcCache
            end
            local now = os.clock()
            if (now - lastHealSvcTry) < 1.5 then
                return nil
            end
            lastHealSvcTry = now
            local relocated = ReplicatedStorage:FindFirstChild("RELOCATED_MODULES")
            local systems = relocated and relocated:FindFirstChild("Systems")
            local gameplay = systems and systems:FindFirstChild("Gameplay")
            local healSys = gameplay and gameplay:FindFirstChild("HealSystem")
            local pkg = healSys and healSys:FindFirstChild("SystemPackage")
            local modScript = pkg and pkg:FindFirstChild("HealClientService")
            if modScript and modScript:IsA("ModuleScript") then
                local ok, mod = pcall(require, modScript)
                if ok and type(mod) == "table" and type(mod.useQuick) == "function" then
                    healSvcCache = mod
                    return mod
                end
            end
            return nil
        end

        local function stepAutoDoors()
            if not autoDoorsEnabled then
                return
            end
            local now = os.clock()
            if (now - lastDoorTick) < 0.12 then
                return
            end
            lastDoorTick = now

            local localChar = resolveLocalCharacter()
            if not (localChar and localChar.Parent) then
                return
            end
            if
                localChar:GetAttribute("Eliminated") == true
                or localChar:GetAttribute("Knocked") == true
                or localChar:GetAttribute("InVehicle") == true
                or localChar:GetAttribute("Deploy") ~= nil
            then
                return
            end
            local hum = localChar:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then
                return
            end

            local doorSvc = resolveDoorService()
            if not doorSvc then
                return
            end
            local okT, doorModel = pcall(doorSvc.getTarget)
            if not (okT and typeof(doorModel) == "Instance" and doorModel.Parent) then
                return
            end
            if doorModel:GetAttribute("Open") == true then
                return
            end
            local lastAt = doorCooldowns[doorModel]
            if lastAt and (now - lastAt) < 1.5 then
                return
            end
            doorCooldowns[doorModel] = now
            pcall(doorSvc.toggle, doorModel)
        end

        MainTab:CreateSection("Combat Utilities")

        MainTab:CreateToggle({
            Name = "Auto Open Doors",
            Content = "Automatically opens closed doors when walking up to them (never auto-closes)",
            Flag = "dropzone_auto_open_doors",
            CurrentValue = false,
            Callback = function(enabled)
                autoDoorsEnabled = enabled == true
                if autoDoorsEnabled then
                    if not autoDoorsConn then
                        autoDoorsConn = RunService.Heartbeat:Connect(function()
                            pcall(stepAutoDoors)
                        end)
                    end
                else
                    if autoDoorsConn then
                        autoDoorsConn:Disconnect()
                        autoDoorsConn = nil
                    end
                end
            end,
        })

        MainTab:CreateButton({
            Name = "Quick Smart Heal / Boost",
            Content = "Uses the best Med Kit, First Aid, Bandage, or Boost for your current HP & Boost (or cancels active heal)",
            Keybind = "H",
            KeybindFlag = "dropzone_quick_heal_hotkey",
            IgnoreGameProcessed = true,
            Callback = function()
                local healSvc = resolveHealService()
                if not healSvc then
                    mountNotify({
                        Title = "Quick Heal",
                        Content = "HealClientService unavailable here",
                    })
                    return
                end
                local ok, usedItem = pcall(healSvc.useQuick)
                if ok and type(usedItem) == "string" and usedItem ~= "" then
                    mountNotify({
                        Title = "Quick Heal",
                        Content = "Using " .. usedItem,
                        Duration = 2,
                    })
                end
            end,
        })
    end
    setupCombatUtilitiesSection()
end
createCombatTab()

-- */  ESP & Radar Tab  /* --
local function createEspAndRadarTab()
    local EspTab = Window:CreateTab("ESP & Radar", "eye")

    if type(localPlayerTabHandle) == "table" and type(localPlayerTabHandle.mountEspSection) == "function" then
        localPlayerTabHandle.mountEspSection(EspTab, "Player & Bot ESP")
    end

    local function parseSliderNumber(value)
        local n = tonumber(value)
        if not n and type(value) == "table" then
            n = tonumber(value[1])
        end
        return n
    end

    local function setupWorldEspSection()
        local cfg = {
            lootEnabled = false,
            backpack3 = true,
            helmet3 = true,
            vest3 = true,
            flareGun = true,
            fieldUplink = true,
            supplyWeapons = true,
            scopes = false,
            suppressors = false,
            meds = false,
            airDrop = false,
            recallTowers = false,
            reviveChips = true,
            hideOfflineTowers = true,
            vehicles = false,
            vehicleShowStatus = true,
            vehicleMaxDistance = 1500,
            showDistance = true,
            highlightModels = false,
            maxDistance = 1500,
        }

        local espMod = nil
        local espCtrl = nil
        local loadingEsp = false

        local function loadDropzoneEspMod()
            if espMod then
                return espMod
            end

            local loadFn = shared.__sempatpanick_load_function_module
            if type(loadFn) == "function" then
                local okMod, mod = pcall(loadFn, "games/dropzone_esp")
                if okMod and type(mod) == "table" and type(mod.create) == "function" then
                    espMod = mod
                    return mod
                end
            end

            local okReq, mod = pcall(function()
                return require("../../functions/games/dropzone_esp")
            end)
            if okReq and type(mod) == "table" and type(mod.create) == "function" then
                espMod = mod
                return mod
            end

            local okHttp, source = pcall(function()
                return game:HttpGet(baseURL .. "/functions/games/dropzone_esp.lua")
            end)
            if not okHttp or type(source) ~= "string" or #source < 32 then
                warn("[Dropzone ESP] HttpGet failed:", tostring(source))
                return nil
            end

            source = stripSourceBom(source)
            local compile = loadstring or load
            if type(compile) ~= "function" then
                warn("[Dropzone ESP] loadstring/load unavailable")
                return nil
            end

            local chunk, compileErr = compile(source, "functions/games/dropzone_esp")
            if type(chunk) ~= "function" then
                warn("[Dropzone ESP] compile failed:", tostring(compileErr))
                return nil
            end

            local okRun, loaded = pcall(chunk)
            if not okRun or type(loaded) ~= "table" or type(loaded.create) ~= "function" then
                warn("[Dropzone ESP] module execute failed:", tostring(loaded))
                return nil
            end

            espMod = loaded
            return loaded
        end

        local function ensureEspCtrl()
            if espCtrl then
                return espCtrl
            end
            if loadingEsp then
                local waitStart = os.clock()
                while loadingEsp and (os.clock() - waitStart) < 8 do
                    task.wait(0.05)
                end
                return espCtrl
            end

            loadingEsp = true
            local mod = loadDropzoneEspMod()
            if mod then
                local okNew, ctrl = pcall(mod.create, cfg)
                if okNew and type(ctrl) == "table" then
                    espCtrl = ctrl
                else
                    warn("[Dropzone ESP] controller init failed:", tostring(ctrl))
                end
            end
            loadingEsp = false
            return espCtrl
        end

        local function syncWorldEsp()
            task.spawn(function()
                local ctrl = ensureEspCtrl()
                if ctrl and type(ctrl.sync) == "function" then
                    ctrl.sync()
                end
            end)
        end

        local function refreshWorldEsp()
            if espCtrl and type(espCtrl.refresh) == "function" then
                espCtrl.refresh()
            end
        end

        EspTab:CreateSection("Loot, Recall & World ESP")

        -- 1. Rare Loot ESP (Master toggle + slide-in filter panel)
        local lootToggle
        local function formatLootSummary()
            local tags = {}
            if cfg.backpack3 or cfg.helmet3 or cfg.vest3 then
                table.insert(tags, "Lv3 Gear")
            end
            if cfg.supplyWeapons then
                table.insert(tags, "Supply Guns")
            end
            if cfg.flareGun then
                table.insert(tags, "Flare")
            end
            if cfg.fieldUplink then
                table.insert(tags, "Uplink")
            end
            if cfg.scopes then
                table.insert(tags, "Scopes")
            end
            if cfg.suppressors then
                table.insert(tags, "Suppressors")
            end
            if cfg.meds then
                table.insert(tags, "Meds")
            end
            local distStr = cfg.maxDistance >= 4000 and "Map-wide" or (tostring(math.floor(cfg.maxDistance + 0.5)) .. " st")
            if #tags == 0 then
                return "No filters selected · " .. distStr
            end
            if #tags > 3 then
                return string.format("%s, %s +%d · %s", tags[1], tags[2], #tags - 2, distStr)
            end
            return table.concat(tags, " · ") .. " · " .. distStr
        end
        local function refreshLootSummary()
            if lootToggle and lootToggle.SetSummary then
                lootToggle:SetSummary(formatLootSummary())
            end
        end

        lootToggle = EspTab:CreateToggle({
            Name = "Rare Loot ESP",
            Summary = formatLootSummary(),
            Flag = "dropzone_esp_loot_enabled",
            CurrentValue = cfg.lootEnabled,
            Callback = function(enabled)
                cfg.lootEnabled = enabled == true
                syncWorldEsp()
            end,
        })

        local lootPanel = lootToggle and lootToggle.CreateConfigPanel and lootToggle:CreateConfigPanel({
            Title = "Rare Loot ESP Filters",
            Tooltip = "Configure Loot Filters",
        }) or nil

        local gearGroup = lootPanel and lootPanel:CreateGroup("Gear & Supply Weapons") or EspTab
        local tacticalGroup = lootPanel and lootPanel:CreateGroup("Tactical, Optics & Meds") or EspTab
        local displayGroup = lootPanel and lootPanel:CreateGroup("Display") or EspTab

        gearGroup:CreateToggle({
            Name = "Backpack Lv3",
            Flag = "dropzone_esp_backpack3",
            CurrentValue = cfg.backpack3,
            Callback = function(enabled)
                cfg.backpack3 = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        gearGroup:CreateToggle({
            Name = "Helmet Lv3 (Altyn)",
            Flag = "dropzone_esp_helmet3",
            CurrentValue = cfg.helmet3,
            Callback = function(enabled)
                cfg.helmet3 = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        gearGroup:CreateToggle({
            Name = "Vest Lv3 (Military)",
            Flag = "dropzone_esp_vest3",
            CurrentValue = cfg.vest3,
            Callback = function(enabled)
                cfg.vest3 = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        gearGroup:CreateToggle({
            Name = "Supply Weapons & Ghillie",
            Content = "AWM, Mk14 EBR, Groza, AUG A3, and Ghillie Suit",
            Flag = "dropzone_esp_supply_weapons",
            CurrentValue = cfg.supplyWeapons,
            Callback = function(enabled)
                cfg.supplyWeapons = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        tacticalGroup:CreateToggle({
            Name = "Flare Gun",
            Flag = "dropzone_esp_flare_gun",
            CurrentValue = cfg.flareGun,
            Callback = function(enabled)
                cfg.flareGun = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        tacticalGroup:CreateToggle({
            Name = "Field Uplink (Portable Recall)",
            Content = "Highlights rare portable teammate recall uplinks map-wide",
            Flag = "dropzone_esp_field_uplink",
            CurrentValue = cfg.fieldUplink,
            Callback = function(enabled)
                cfg.fieldUplink = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        tacticalGroup:CreateToggle({
            Name = "High-Tier Scopes (4x / 6x / 8x)",
            Flag = "dropzone_esp_scopes",
            CurrentValue = cfg.scopes,
            Callback = function(enabled)
                cfg.scopes = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        tacticalGroup:CreateToggle({
            Name = "Suppressors (SR / AR / SMG)",
            Flag = "dropzone_esp_suppressors",
            CurrentValue = cfg.suppressors,
            Callback = function(enabled)
                cfg.suppressors = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        tacticalGroup:CreateToggle({
            Name = "Top Meds (Med Kit & Adrenaline)",
            Flag = "dropzone_esp_meds",
            CurrentValue = cfg.meds,
            Callback = function(enabled)
                cfg.meds = enabled == true
                refreshLootSummary()
                syncWorldEsp()
            end,
        })

        displayGroup:CreateToggle({
            Name = "Show Distance",
            Flag = "dropzone_esp_loot_distance",
            CurrentValue = cfg.showDistance,
            Callback = function(enabled)
                cfg.showDistance = enabled == true
                refreshWorldEsp()
            end,
        })

        displayGroup:CreateToggle({
            Name = "Highlight Nearby Models",
            Content = "Adds 3D highlight to up to 8 closest streamed loot / drop / tower / vehicle models",
            Flag = "dropzone_esp_loot_highlight",
            CurrentValue = cfg.highlightModels,
            Callback = function(enabled)
                cfg.highlightModels = enabled == true
                refreshWorldEsp()
            end,
        })

        displayGroup:CreateSlider({
            Name = "Loot ESP Max Distance",
            Content = "Set to 4000 for unlimited range (Air Drops & Uplink Towers are always map-wide)",
            Flag = "dropzone_esp_loot_max_dist",
            Range = { 100, 4000 },
            Increment = 50,
            Suffix = " st",
            CurrentValue = cfg.maxDistance,
            Callback = function(value)
                local parsed = parseSliderNumber(value)
                if parsed then
                    cfg.maxDistance = math.clamp(parsed, 100, 4000)
                    refreshLootSummary()
                    refreshWorldEsp()
                end
            end,
        })

        -- 2. Air Drop ESP
        EspTab:CreateToggle({
            Name = "Air Drop ESP",
            Content = "Shows Supply Drops map-wide (Dropping, Landed, or Empty)",
            Flag = "dropzone_esp_airdrop",
            CurrentValue = cfg.airDrop,
            Callback = function(enabled)
                cfg.airDrop = enabled == true
                syncWorldEsp()
            end,
        })

        -- 3. Uplink Tower & Recall ESP
        local towerToggle
        local function formatTowerSummary()
            local chipsStr = cfg.reviveChips and "Towers + Revive Chips" or "Towers only"
            local offStr = cfg.hideOfflineTowers and "Active only" or "Include offline"
            return chipsStr .. " · " .. offStr
        end
        local function refreshTowerSummary()
            if towerToggle and towerToggle.SetSummary then
                towerToggle:SetSummary(formatTowerSummary())
            end
        end

        towerToggle = EspTab:CreateToggle({
            Name = "Uplink Tower & Recall ESP",
            Summary = formatTowerSummary(),
            Content = "Shows Recall Uplink Towers map-wide with live Online / IN USE / Cooldown status",
            Flag = "dropzone_esp_recall_towers",
            CurrentValue = cfg.recallTowers,
            Callback = function(enabled)
                cfg.recallTowers = enabled == true
                syncWorldEsp()
            end,
        })

        local towerPanel = towerToggle and towerToggle.CreateConfigPanel and towerToggle:CreateConfigPanel({
            Title = "Recall ESP Settings",
            Tooltip = "Configure Recall ESP",
        }) or EspTab

        towerPanel:CreateToggle({
            Name = "Show Teammate Revive Chips",
            Flag = "dropzone_esp_revive_chips",
            CurrentValue = cfg.reviveChips,
            Callback = function(enabled)
                cfg.reviveChips = enabled == true
                refreshTowerSummary()
                syncWorldEsp()
            end,
        })

        towerPanel:CreateToggle({
            Name = "Hide Offline Towers",
            Flag = "dropzone_esp_hide_offline_towers",
            CurrentValue = cfg.hideOfflineTowers,
            Callback = function(enabled)
                cfg.hideOfflineTowers = enabled == true
                refreshTowerSummary()
                refreshWorldEsp()
            end,
        })

        -- 4. Vehicle ESP
        local vehToggle
        local function formatVehSummary()
            local distStr = cfg.vehicleMaxDistance >= 4000 and "Map-wide" or (tostring(math.floor(cfg.vehicleMaxDistance + 0.5)) .. " st")
            return (cfg.vehicleShowStatus and "Fuel + Occupied · " or "Name only · ") .. distStr
        end
        local function refreshVehSummary()
            if vehToggle and vehToggle.SetSummary then
                vehToggle:SetSummary(formatVehSummary())
            end
        end

        vehToggle = EspTab:CreateToggle({
            Name = "Vehicle ESP",
            Summary = formatVehSummary(),
            Content = "Highlights UAZ, Dacia, Buggy, Motorcycle & Boats with Fuel and Occupied warnings",
            Flag = "dropzone_esp_vehicles",
            CurrentValue = cfg.vehicles,
            Callback = function(enabled)
                cfg.vehicles = enabled == true
                syncWorldEsp()
            end,
        })

        local vehPanel = vehToggle and vehToggle.CreateConfigPanel and vehToggle:CreateConfigPanel({
            Title = "Vehicle ESP Settings",
            Tooltip = "Configure Vehicle ESP",
        }) or EspTab

        vehPanel:CreateToggle({
            Name = "Show Fuel & Occupied Status",
            Flag = "dropzone_esp_vehicle_status",
            CurrentValue = cfg.vehicleShowStatus,
            Callback = function(enabled)
                cfg.vehicleShowStatus = enabled == true
                refreshVehSummary()
                refreshWorldEsp()
            end,
        })

        vehPanel:CreateSlider({
            Name = "Vehicle Max Distance",
            Content = "Set to 4000 for unlimited range",
            Flag = "dropzone_esp_vehicle_max_dist",
            Range = { 100, 4000 },
            Increment = 50,
            Suffix = " st",
            CurrentValue = cfg.vehicleMaxDistance,
            Callback = function(value)
                local parsed = parseSliderNumber(value)
                if parsed then
                    cfg.vehicleMaxDistance = math.clamp(parsed, 100, 4000)
                    refreshVehSummary()
                    refreshWorldEsp()
                end
            end,
        })

        task.defer(function()
            local ctrl = ensureEspCtrl()
            if ctrl then
                if type(ctrl.initListeners) == "function" then
                    ctrl.initListeners()
                end
                if type(ctrl.sync) == "function" then
                    ctrl.sync()
                end
            end
        end)
    end
    setupWorldEspSection()

    local function setupMapRadarSection()
        local rCfg = {
            enabled = false,
            includeBots = false,
            highlightCrowns = true,
            showAirDrops = false,
            showTowers = false,
            showVehicles = false,
        }

        local radarMod = nil
        local radarCtrl = nil
        local loadingRadar = false

        local function loadRadarMod()
            if radarMod then
                return radarMod
            end

            local loadFn = shared.__sempatpanick_load_function_module
            if type(loadFn) == "function" then
                local okMod, mod = pcall(loadFn, "games/dropzone_radar")
                if okMod and type(mod) == "table" and type(mod.create) == "function" then
                    radarMod = mod
                    return mod
                end
            end

            local okReq, mod = pcall(function()
                return require("../../functions/games/dropzone_radar")
            end)
            if okReq and type(mod) == "table" and type(mod.create) == "function" then
                radarMod = mod
                return mod
            end

            local okHttp, source = pcall(function()
                return game:HttpGet(baseURL .. "/functions/games/dropzone_radar.lua")
            end)
            if not okHttp or type(source) ~= "string" or #source < 32 then
                warn("[Dropzone Radar] HttpGet failed:", tostring(source))
                return nil
            end

            source = stripSourceBom(source)
            local compile = loadstring or load
            if type(compile) ~= "function" then
                warn("[Dropzone Radar] loadstring/load unavailable")
                return nil
            end

            local chunk, compileErr = compile(source, "functions/games/dropzone_radar")
            if type(chunk) ~= "function" then
                warn("[Dropzone Radar] compile failed:", tostring(compileErr))
                return nil
            end

            local okRun, loaded = pcall(chunk)
            if not okRun or type(loaded) ~= "table" or type(loaded.create) ~= "function" then
                warn("[Dropzone Radar] module execute failed:", tostring(loaded))
                return nil
            end

            radarMod = loaded
            return loaded
        end

        local function ensureRadarCtrl()
            if radarCtrl then
                return radarCtrl
            end
            if loadingRadar then
                local waitStart = os.clock()
                while loadingRadar and (os.clock() - waitStart) < 8 do
                    task.wait(0.05)
                end
                return radarCtrl
            end

            loadingRadar = true
            local mod = loadRadarMod()
            if mod then
                local okNew, ctrl = pcall(mod.create, rCfg, {
                    resolveLocalCharacter = resolveLocalCharacter,
                    resolvePlayerCharacter = resolveDropzonePlayerCharacter,
                })
                if okNew and type(ctrl) == "table" then
                    radarCtrl = ctrl
                else
                    warn("[Dropzone Radar] controller init failed:", tostring(ctrl))
                end
            end
            loadingRadar = false
            return radarCtrl
        end

        local function syncRadar()
            task.spawn(function()
                local ctrl = ensureRadarCtrl()
                if ctrl and type(ctrl.sync) == "function" then
                    ctrl.sync()
                end
            end)
        end

        local function refreshRadar()
            if radarCtrl and type(radarCtrl.refresh) == "function" then
                radarCtrl.refresh()
            end
        end

        EspTab:CreateSection("Minimap & Full Map Radar")

        local radarToggle
        local function formatRadarSummary()
            local layers = { "Enemies" }
            if rCfg.includeBots then
                table.insert(layers, "Bots")
            end
            if rCfg.showAirDrops then
                table.insert(layers, "Drops")
            end
            if rCfg.showTowers then
                table.insert(layers, "Towers")
            end
            if rCfg.showVehicles then
                table.insert(layers, "Vehicles")
            end
            return table.concat(layers, " · ")
        end
        local function refreshRadarSummary()
            if radarToggle and radarToggle.SetSummary then
                radarToggle:SetSummary(formatRadarSummary())
            end
        end

        radarToggle = EspTab:CreateToggle({
            Name = "Minimap & Map Radar",
            Summary = formatRadarSummary(),
            Flag = "dropzone_radar_enabled",
            CurrentValue = rCfg.enabled,
            Callback = function(enabled)
                rCfg.enabled = enabled == true
                syncRadar()
                mountNotify({
                    Title = "Map Radar",
                    Content = rCfg.enabled
                        and "Enabled on Minimap & Full Map (Red = Player, Purple = Bot, Crown rings highlighted)"
                        or "Radar disabled",
                })
            end,
        })

        local radarPanel = radarToggle and radarToggle.CreateConfigPanel and radarToggle:CreateConfigPanel({
            Title = "Map Radar Layers",
            Tooltip = "Configure Radar Layers",
        }) or EspTab

        radarPanel:CreateToggle({
            Name = "Include Bots",
            Flag = "dropzone_radar_include_bots",
            CurrentValue = rCfg.includeBots,
            Callback = function(enabled)
                rCfg.includeBots = enabled == true
                refreshRadarSummary()
                refreshRadar()
            end,
        })

        radarPanel:CreateToggle({
            Name = "Highlight Crowned Bounty Enemies",
            Content = "Adds Crown tier border ring and slightly larger dot for win-streak players",
            Flag = "dropzone_radar_highlight_crowns",
            CurrentValue = rCfg.highlightCrowns,
            Callback = function(enabled)
                rCfg.highlightCrowns = enabled == true
                refreshRadar()
            end,
        })

        radarPanel:CreateToggle({
            Name = "Show Air Drops",
            Flag = "dropzone_radar_airdrops",
            CurrentValue = rCfg.showAirDrops,
            Callback = function(enabled)
                rCfg.showAirDrops = enabled == true
                refreshRadarSummary()
                refreshRadar()
            end,
        })

        radarPanel:CreateToggle({
            Name = "Show Uplink Towers",
            Content = "Blue = Online, Red = In Use, Amber = Cooldown",
            Flag = "dropzone_radar_towers",
            CurrentValue = rCfg.showTowers,
            Callback = function(enabled)
                rCfg.showTowers = enabled == true
                refreshRadarSummary()
                refreshRadar()
            end,
        })

        radarPanel:CreateToggle({
            Name = "Show Vehicles",
            Content = "Cyan = Free, Orange = Occupied",
            Flag = "dropzone_radar_vehicles",
            CurrentValue = rCfg.showVehicles,
            Callback = function(enabled)
                rCfg.showVehicles = enabled == true
                refreshRadarSummary()
                refreshRadar()
            end,
        })
    end
    setupMapRadarSection()
end
createEspAndRadarTab()

-- */  Threat HUD Tab  /* --
local function createThreatHudTab()
    local HudTab = Window:CreateTab("Threat HUD", "shield-alert")

    local function parseSliderNumber(value)
        local n = tonumber(value)
        if not n and type(value) == "table" then
            n = tonumber(value[1])
        end
        return n
    end

    local hudCfg = {
        includeBots = false,
        aimWarnEnabled = false,
        aimWarnRange = 550,
        aimWarnAngle = 12,
        aimWarnWallCheck = true,
        aimWarnWeaponOnly = true,
        aimWarnSound = true,
        arrowsEnabled = false,
        arrowsOffscreenOnly = true,
        arrowsRadius = 160,
        arrowsMaxDist = 450,
        arrowsShowDistance = true,
        grenadeEnabled = false,
        grenadeMaxDist = 220,
        grenadeIncludeSmoke = false,
        grenadeHighlight = true,
        infoTagsEnabled = false,
        infoTagsMaxDist = 800,
        infoTagsWeapon = true,
        infoTagsGear = true,
        infoTagsCrown = true,
        infoTagsDistance = true,
        zoneHudEnabled = false,
        recallAlertEnabled = false,
    }

    local hudMod = nil
    local hudCtrl = nil
    local loadingHud = false

    local function loadThreatHudMod()
        if hudMod then
            return hudMod
        end

        local loadFn = shared.__sempatpanick_load_function_module
        if type(loadFn) == "function" then
            local okMod, mod = pcall(loadFn, "games/dropzone_threat_hud")
            if okMod and type(mod) == "table" and type(mod.create) == "function" then
                hudMod = mod
                return mod
            end
        end

        local okReq, mod = pcall(function()
            return require("../../functions/games/dropzone_threat_hud")
        end)
        if okReq and type(mod) == "table" and type(mod.create) == "function" then
            hudMod = mod
            return mod
        end

        local okHttp, source = pcall(function()
            return game:HttpGet(baseURL .. "/functions/games/dropzone_threat_hud.lua")
        end)
        if not okHttp or type(source) ~= "string" or #source < 32 then
            warn("[Dropzone Threat HUD] HttpGet failed:", tostring(source))
            return nil
        end

        source = stripSourceBom(source)
        local compile = loadstring or load
        if type(compile) ~= "function" then
            warn("[Dropzone Threat HUD] loadstring/load unavailable")
            return nil
        end

        local chunk, compileErr = compile(source, "functions/games/dropzone_threat_hud")
        if type(chunk) ~= "function" then
            warn("[Dropzone Threat HUD] compile failed:", tostring(compileErr))
            return nil
        end

        local okRun, loaded = pcall(chunk)
        if not okRun or type(loaded) ~= "table" or type(loaded.create) ~= "function" then
            warn("[Dropzone Threat HUD] module execute failed:", tostring(loaded))
            return nil
        end

        hudMod = loaded
        return loaded
    end

    local function ensureHudCtrl()
        if hudCtrl then
            return hudCtrl
        end
        if loadingHud then
            local waitStart = os.clock()
            while loadingHud and (os.clock() - waitStart) < 8 do
                task.wait(0.05)
            end
            return hudCtrl
        end

        loadingHud = true
        local mod = loadThreatHudMod()
        if mod then
            local okNew, ctrl = pcall(mod.create, hudCfg, {
                resolveLocalCharacter = resolveLocalCharacter,
                resolvePlayerCharacter = resolveDropzonePlayerCharacter,
            })
            if okNew and type(ctrl) == "table" then
                hudCtrl = ctrl
            else
                warn("[Dropzone Threat HUD] controller init failed:", tostring(ctrl))
            end
        end
        loadingHud = false
        return hudCtrl
    end

    local function syncThreatHud()
        task.spawn(function()
            local ctrl = ensureHudCtrl()
            if ctrl and type(ctrl.sync) == "function" then
                ctrl.sync()
            end
        end)
    end

    HudTab:CreateSection("Enemy & Projectile Warnings")

    -- 1. Enemy Aiming-at-You Warning
    local aimWarnToggle
    local function formatAimWarnSummary()
        return string.format(
            "%d st · %d° cone · %s",
            math.floor(hudCfg.aimWarnRange + 0.5),
            math.floor(hudCfg.aimWarnAngle + 0.5),
            hudCfg.aimWarnWallCheck and "LOS" or "Through walls"
        )
    end
    local function refreshAimWarnSummary()
        if aimWarnToggle and aimWarnToggle.SetSummary then
            aimWarnToggle:SetSummary(formatAimWarnSummary())
        end
    end

    aimWarnToggle = HudTab:CreateToggle({
        Name = "Enemy Aiming-at-You Warning",
        Summary = formatAimWarnSummary(),
        Flag = "dropzone_hud_aim_warn",
        CurrentValue = hudCfg.aimWarnEnabled,
        Callback = function(enabled)
            hudCfg.aimWarnEnabled = enabled == true
            syncThreatHud()
        end,
    })

    local aimWarnPanel = aimWarnToggle and aimWarnToggle.CreateConfigPanel and aimWarnToggle:CreateConfigPanel({
        Title = "Aim Warning Settings",
        Tooltip = "Configure Aim Warning",
    }) or HudTab

    aimWarnPanel:CreateSlider({
        Name = "Max Warning Range",
        Flag = "dropzone_hud_aim_warn_range",
        Range = { 100, 1500 },
        Increment = 25,
        Suffix = " st",
        CurrentValue = hudCfg.aimWarnRange,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                hudCfg.aimWarnRange = math.clamp(parsed, 100, 1500)
                refreshAimWarnSummary()
            end
        end,
    })

    aimWarnPanel:CreateSlider({
        Name = "Aim Cone Angle",
        Flag = "dropzone_hud_aim_warn_angle",
        Range = { 4, 30 },
        Increment = 1,
        Suffix = "°",
        CurrentValue = hudCfg.aimWarnAngle,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                hudCfg.aimWarnAngle = math.clamp(parsed, 4, 30)
                refreshAimWarnSummary()
            end
        end,
    })

    aimWarnPanel:CreateToggle({
        Name = "Require Line of Sight",
        Flag = "dropzone_hud_aim_warn_los",
        CurrentValue = hudCfg.aimWarnWallCheck,
        Callback = function(enabled)
            hudCfg.aimWarnWallCheck = enabled == true
            refreshAimWarnSummary()
        end,
    })

    aimWarnPanel:CreateToggle({
        Name = "Only When Holding Weapon",
        Flag = "dropzone_hud_aim_warn_weapon_only",
        CurrentValue = hudCfg.aimWarnWeaponOnly,
        Callback = function(enabled)
            hudCfg.aimWarnWeaponOnly = enabled == true
        end,
    })

    aimWarnPanel:CreateToggle({
        Name = "Play Alert Ping Sound",
        Flag = "dropzone_hud_aim_warn_sound",
        CurrentValue = hudCfg.aimWarnSound,
        Callback = function(enabled)
            hudCfg.aimWarnSound = enabled == true
        end,
    })

    -- 2. Off-Screen Threat Arrows
    local arrowsToggle
    local function formatArrowsSummary()
        return string.format(
            "%s · %dpx ring · %d st",
            hudCfg.arrowsOffscreenOnly and "Off-screen" or "360° all",
            math.floor(hudCfg.arrowsRadius + 0.5),
            math.floor(hudCfg.arrowsMaxDist + 0.5)
        )
    end
    local function refreshArrowsSummary()
        if arrowsToggle and arrowsToggle.SetSummary then
            arrowsToggle:SetSummary(formatArrowsSummary())
        end
    end

    arrowsToggle = HudTab:CreateToggle({
        Name = "Off-Screen Threat Arrows",
        Summary = formatArrowsSummary(),
        Flag = "dropzone_hud_threat_arrows",
        CurrentValue = hudCfg.arrowsEnabled,
        Callback = function(enabled)
            hudCfg.arrowsEnabled = enabled == true
            syncThreatHud()
        end,
    })

    local arrowsPanel = arrowsToggle and arrowsToggle.CreateConfigPanel and arrowsToggle:CreateConfigPanel({
        Title = "Threat Arrows Settings",
        Tooltip = "Configure Threat Arrows",
    }) or HudTab

    arrowsPanel:CreateToggle({
        Name = "Off-Screen Enemies Only",
        Flag = "dropzone_hud_arrows_offscreen_only",
        CurrentValue = hudCfg.arrowsOffscreenOnly,
        Callback = function(enabled)
            hudCfg.arrowsOffscreenOnly = enabled == true
            refreshArrowsSummary()
        end,
    })

    arrowsPanel:CreateSlider({
        Name = "Ring Radius",
        Flag = "dropzone_hud_arrows_radius",
        Range = { 80, 320 },
        Increment = 10,
        Suffix = "px",
        CurrentValue = hudCfg.arrowsRadius,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                hudCfg.arrowsRadius = math.clamp(parsed, 80, 320)
                refreshArrowsSummary()
            end
        end,
    })

    arrowsPanel:CreateSlider({
        Name = "Max Arrow Distance",
        Flag = "dropzone_hud_arrows_max_dist",
        Range = { 100, 1500 },
        Increment = 25,
        Suffix = " st",
        CurrentValue = hudCfg.arrowsMaxDist,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                hudCfg.arrowsMaxDist = math.clamp(parsed, 100, 1500)
                refreshArrowsSummary()
            end
        end,
    })

    arrowsPanel:CreateToggle({
        Name = "Show Distance on Arrows",
        Flag = "dropzone_hud_arrows_show_dist",
        CurrentValue = hudCfg.arrowsShowDistance,
        Callback = function(enabled)
            hudCfg.arrowsShowDistance = enabled == true
        end,
    })

    -- 3. Live Grenade / Throwable Warning
    local grenadeToggle
    local function formatGrenadeSummary()
        return string.format(
            "%d st · %s",
            math.floor(hudCfg.grenadeMaxDist + 0.5),
            hudCfg.grenadeIncludeSmoke and "All throwables" or "Frag/Molotov/Stun"
        )
    end
    local function refreshGrenadeSummary()
        if grenadeToggle and grenadeToggle.SetSummary then
            grenadeToggle:SetSummary(formatGrenadeSummary())
        end
    end

    grenadeToggle = HudTab:CreateToggle({
        Name = "Live Grenade & Throwable Warning",
        Summary = formatGrenadeSummary(),
        Flag = "dropzone_hud_grenade_warn",
        CurrentValue = hudCfg.grenadeEnabled,
        Callback = function(enabled)
            hudCfg.grenadeEnabled = enabled == true
            syncThreatHud()
        end,
    })

    local grenadePanel = grenadeToggle and grenadeToggle.CreateConfigPanel and grenadeToggle:CreateConfigPanel({
        Title = "Grenade Warning Settings",
        Tooltip = "Configure Grenade Warning",
    }) or HudTab

    grenadePanel:CreateSlider({
        Name = "Max Detection Range",
        Flag = "dropzone_hud_grenade_max_dist",
        Range = { 60, 600 },
        Increment = 20,
        Suffix = " st",
        CurrentValue = hudCfg.grenadeMaxDist,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                hudCfg.grenadeMaxDist = math.clamp(parsed, 60, 600)
                refreshGrenadeSummary()
            end
        end,
    })

    grenadePanel:CreateToggle({
        Name = "Include Smoke Grenades",
        Flag = "dropzone_hud_grenade_smoke",
        CurrentValue = hudCfg.grenadeIncludeSmoke,
        Callback = function(enabled)
            hudCfg.grenadeIncludeSmoke = enabled == true
            refreshGrenadeSummary()
        end,
    })

    grenadePanel:CreateToggle({
        Name = "3D Highlight Throwables",
        Flag = "dropzone_hud_grenade_highlight",
        CurrentValue = hudCfg.grenadeHighlight,
        Callback = function(enabled)
            hudCfg.grenadeHighlight = enabled == true
        end,
    })

    -- 4. Enemy Info Tags (HP, Knocked, Armor/Helmet, Weapon, Crown Streak)
    local infoTagsToggle
    local function formatInfoTagsSummary()
        local parts = { "HP" }
        if hudCfg.infoTagsWeapon then
            table.insert(parts, "Weapon")
        end
        if hudCfg.infoTagsGear then
            table.insert(parts, "Gear")
        end
        if hudCfg.infoTagsCrown then
            table.insert(parts, "Crown")
        end
        return table.concat(parts, " · ") .. " · " .. tostring(math.floor(hudCfg.infoTagsMaxDist + 0.5)) .. " st"
    end
    local function refreshInfoTagsSummary()
        if infoTagsToggle and infoTagsToggle.SetSummary then
            infoTagsToggle:SetSummary(formatInfoTagsSummary())
        end
    end

    infoTagsToggle = HudTab:CreateToggle({
        Name = "Enemy Info Tags",
        Summary = formatInfoTagsSummary(),
        Flag = "dropzone_hud_info_tags",
        CurrentValue = hudCfg.infoTagsEnabled,
        Callback = function(enabled)
            hudCfg.infoTagsEnabled = enabled == true
            syncThreatHud()
        end,
    })

    local infoPanel = infoTagsToggle and infoTagsToggle.CreateConfigPanel and infoTagsToggle:CreateConfigPanel({
        Title = "Enemy Info Tag Settings",
        Tooltip = "Configure Enemy Info Tags",
    }) or HudTab

    infoPanel:CreateSlider({
        Name = "Max Tag Distance",
        Flag = "dropzone_hud_info_max_dist",
        Range = { 100, 2000 },
        Increment = 50,
        Suffix = " st",
        CurrentValue = hudCfg.infoTagsMaxDist,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                hudCfg.infoTagsMaxDist = math.clamp(parsed, 100, 2000)
                refreshInfoTagsSummary()
            end
        end,
    })

    infoPanel:CreateToggle({
        Name = "Show Equipped Weapon",
        Flag = "dropzone_hud_info_weapon",
        CurrentValue = hudCfg.infoTagsWeapon,
        Callback = function(enabled)
            hudCfg.infoTagsWeapon = enabled == true
            refreshInfoTagsSummary()
        end,
    })

    infoPanel:CreateToggle({
        Name = "Show Helmet & Vest Tier",
        Flag = "dropzone_hud_info_gear",
        CurrentValue = hudCfg.infoTagsGear,
        Callback = function(enabled)
            hudCfg.infoTagsGear = enabled == true
            refreshInfoTagsSummary()
        end,
    })

    infoPanel:CreateToggle({
        Name = "Show Crown Win-Streak Badge",
        Content = "Highlights crowned bounty targets with tier color and streak count",
        Flag = "dropzone_hud_info_crown",
        CurrentValue = hudCfg.infoTagsCrown,
        Callback = function(enabled)
            hudCfg.infoTagsCrown = enabled == true
            refreshInfoTagsSummary()
        end,
    })

    infoPanel:CreateToggle({
        Name = "Show Distance",
        Flag = "dropzone_hud_info_distance",
        CurrentValue = hudCfg.infoTagsDistance,
        Callback = function(enabled)
            hudCfg.infoTagsDistance = enabled == true
        end,
    })

    HudTab:CreateToggle({
        Name = "Threat HUD Include Bots",
        Content = "Applies to Aim Warning, Threat Arrows, and Enemy Info Tags",
        Flag = "dropzone_hud_include_bots",
        CurrentValue = hudCfg.includeBots,
        Callback = function(enabled)
            hudCfg.includeBots = enabled == true
        end,
    })

    HudTab:CreateSection("Match & Event Alerts")

    HudTab:CreateToggle({
        Name = "Zone & Red Zone Barrage HUD",
        Content = "Top tactical pill showing Zone Phase, timer, distance to next circle, and Red Zone bombardment escape warning",
        Flag = "dropzone_hud_zone_barrage",
        CurrentValue = hudCfg.zoneHudEnabled,
        Callback = function(enabled)
            hudCfg.zoneHudEnabled = enabled == true
            syncThreatHud()
        end,
    })

    HudTab:CreateToggle({
        Name = "Enemy Recall Tower Alert",
        Content = "Alerts with distance & compass direction whenever an enemy starts channeling a Recall Uplink Tower",
        Flag = "dropzone_hud_recall_alert",
        CurrentValue = hudCfg.recallAlertEnabled,
        Callback = function(enabled)
            hudCfg.recallAlertEnabled = enabled == true
            syncThreatHud()
        end,
    })
end
createThreatHudTab()

-- */  Visuals & Performance Tab  /* --
local function createVisualsTab()
    local VisualsTab = Window:CreateTab("Visuals", "sun")

    local vCfg = {
        noFog = false,
        brightDaylight = false,
        clockTime = 14,
        reduceFoliage = false,
        foliageTransparency = 0.85,
        noFlash = false,
        clearScreenFx = false,
        noSmoke = false,
        clearScope = false,
        disableStreamOcclusion = false,
        viewDistanceOverride = false,
        viewDistance = 1500,
        disableFarView = false,
        disableClouds = false,
        lowTextures = false,
        lowParticles = false,
        fovEnabled = false,
        baseFov = 95,
        adsZoomBoost = 1.0,
        spotZoomEnabled = false,
        spotZoomKey = "V",
        spotZoomFov = 30,
    }

    local visualsMod = nil
    local visualsCtrl = nil
    local loadingVisuals = false
    local applyingPreset = false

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

    local function loadVisualsMod()
        if visualsMod then
            return visualsMod
        end

        local loadFn = shared.__sempatpanick_load_function_module
        if type(loadFn) == "function" then
            local okMod, mod = pcall(loadFn, "games/dropzone_visuals")
            if okMod and type(mod) == "table" and type(mod.create) == "function" then
                visualsMod = mod
                return mod
            end
        end

        local okReq, mod = pcall(function()
            return require("../../functions/games/dropzone_visuals")
        end)
        if okReq and type(mod) == "table" and type(mod.create) == "function" then
            visualsMod = mod
            return mod
        end

        local okHttp, source = pcall(function()
            return game:HttpGet(baseURL .. "/functions/games/dropzone_visuals.lua")
        end)
        if not okHttp or type(source) ~= "string" or #source < 32 then
            warn("[Dropzone Visuals] HttpGet failed:", tostring(source))
            return nil
        end

        source = stripSourceBom(source)
        local compile = loadstring or load
        if type(compile) ~= "function" then
            warn("[Dropzone Visuals] loadstring/load unavailable")
            return nil
        end

        local chunk, compileErr = compile(source, "functions/games/dropzone_visuals")
        if type(chunk) ~= "function" then
            warn("[Dropzone Visuals] compile failed:", tostring(compileErr))
            return nil
        end

        local okRun, loaded = pcall(chunk)
        if not okRun or type(loaded) ~= "table" or type(loaded.create) ~= "function" then
            warn("[Dropzone Visuals] module execute failed:", tostring(loaded))
            return nil
        end

        visualsMod = loaded
        return loaded
    end

    local function ensureVisualsCtrl()
        if visualsCtrl then
            return visualsCtrl
        end
        if loadingVisuals then
            local waitStart = os.clock()
            while loadingVisuals and (os.clock() - waitStart) < 8 do
                task.wait(0.05)
            end
            return visualsCtrl
        end

        loadingVisuals = true
        local mod = loadVisualsMod()
        if mod then
            local okNew, ctrl = pcall(mod.create, vCfg)
            if okNew and type(ctrl) == "table" then
                visualsCtrl = ctrl
            else
                warn("[Dropzone Visuals] controller init failed:", tostring(ctrl))
            end
        end
        loadingVisuals = false
        return visualsCtrl
    end

    local function applyVisuals()
        if applyingPreset then
            return
        end
        task.spawn(function()
            local ctrl = ensureVisualsCtrl()
            if ctrl and type(ctrl.applyAll) == "function" then
                ctrl.applyAll()
            end
        end)
    end

    local uiHandles = {}
    local function setHandleValue(handle, value)
        if handle and type(handle.Set) == "function" then
            pcall(handle.Set, handle, value)
        end
    end

    VisualsTab:CreateSection("Quick Presets")

    VisualsTab:CreateButton({
        Name = "Preset: Spotting Clarity",
        Content = "No fog/shadows, bright daylight, thin foliage, clear flash/zone/scope FX, StreamSight un-occlude & max view distance",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureVisualsCtrl()
                if not ctrl then
                    return
                end
                applyingPreset = true
                ctrl.applyPreset("Spotting Clarity")
                setHandleValue(uiHandles.noFog, vCfg.noFog)
                setHandleValue(uiHandles.brightDaylight, vCfg.brightDaylight)
                setHandleValue(uiHandles.clockTime, vCfg.clockTime)
                setHandleValue(uiHandles.reduceFoliage, vCfg.reduceFoliage)
                setHandleValue(uiHandles.foliageTransparency, vCfg.foliageTransparency)
                setHandleValue(uiHandles.noFlash, vCfg.noFlash)
                setHandleValue(uiHandles.clearScreenFx, vCfg.clearScreenFx)
                setHandleValue(uiHandles.noSmoke, vCfg.noSmoke)
                setHandleValue(uiHandles.clearScope, vCfg.clearScope)
                setHandleValue(uiHandles.disableStreamOcclusion, vCfg.disableStreamOcclusion)
                setHandleValue(uiHandles.viewDistanceOverride, vCfg.viewDistanceOverride)
                setHandleValue(uiHandles.viewDistance, vCfg.viewDistance)
                setHandleValue(uiHandles.disableFarView, vCfg.disableFarView)
                setHandleValue(uiHandles.disableClouds, vCfg.disableClouds)
                setHandleValue(uiHandles.lowTextures, vCfg.lowTextures)
                setHandleValue(uiHandles.lowParticles, vCfg.lowParticles)
                applyingPreset = false
                mountNotify({
                    Title = "Visuals Preset",
                    Content = "Applied Spotting Clarity preset",
                })
            end)
        end,
    })

    VisualsTab:CreateButton({
        Name = "Preset: Max FPS",
        Content = "Low textures, no shadows/clouds/fog, hide foliage clutter, clear screen FX & reduced particles",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureVisualsCtrl()
                if not ctrl then
                    return
                end
                applyingPreset = true
                ctrl.applyPreset("Max FPS")
                setHandleValue(uiHandles.noFog, vCfg.noFog)
                setHandleValue(uiHandles.brightDaylight, vCfg.brightDaylight)
                setHandleValue(uiHandles.reduceFoliage, vCfg.reduceFoliage)
                setHandleValue(uiHandles.foliageTransparency, vCfg.foliageTransparency)
                setHandleValue(uiHandles.noFlash, vCfg.noFlash)
                setHandleValue(uiHandles.clearScreenFx, vCfg.clearScreenFx)
                setHandleValue(uiHandles.noSmoke, vCfg.noSmoke)
                setHandleValue(uiHandles.clearScope, vCfg.clearScope)
                setHandleValue(uiHandles.disableStreamOcclusion, vCfg.disableStreamOcclusion)
                setHandleValue(uiHandles.viewDistanceOverride, vCfg.viewDistanceOverride)
                setHandleValue(uiHandles.viewDistance, vCfg.viewDistance)
                setHandleValue(uiHandles.disableFarView, vCfg.disableFarView)
                setHandleValue(uiHandles.disableClouds, vCfg.disableClouds)
                setHandleValue(uiHandles.lowTextures, vCfg.lowTextures)
                setHandleValue(uiHandles.lowParticles, vCfg.lowParticles)
                applyingPreset = false
                mountNotify({
                    Title = "Visuals Preset",
                    Content = "Applied Max FPS preset",
                })
            end)
        end,
    })

    VisualsTab:CreateButton({
        Name = "Preset: Default (Restore)",
        Content = "Restores original Dropzone lighting, fog, foliage, combat screen FX, and render settings",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureVisualsCtrl()
                if not ctrl then
                    return
                end
                applyingPreset = true
                ctrl.applyPreset("Default")
                setHandleValue(uiHandles.noFog, false)
                setHandleValue(uiHandles.brightDaylight, false)
                setHandleValue(uiHandles.reduceFoliage, false)
                setHandleValue(uiHandles.noFlash, false)
                setHandleValue(uiHandles.clearScreenFx, false)
                setHandleValue(uiHandles.noSmoke, false)
                setHandleValue(uiHandles.clearScope, false)
                setHandleValue(uiHandles.disableStreamOcclusion, false)
                setHandleValue(uiHandles.viewDistanceOverride, false)
                setHandleValue(uiHandles.disableFarView, false)
                setHandleValue(uiHandles.disableClouds, false)
                setHandleValue(uiHandles.lowTextures, false)
                setHandleValue(uiHandles.lowParticles, false)
                applyingPreset = false
                mountNotify({
                    Title = "Visuals Preset",
                    Content = "Restored default Dropzone visuals",
                })
            end)
        end,
    })

    VisualsTab:CreateSection("World Visibility")

    uiHandles.noFog = VisualsTab:CreateToggle({
        Name = "Remove Fog & Haze",
        Content = "Clears Atmosphere density/haze/glare and distance fog",
        Flag = "dropzone_vis_no_fog",
        CurrentValue = vCfg.noFog,
        Callback = function(enabled)
            vCfg.noFog = enabled == true
            applyVisuals()
        end,
    })

    local daylightToggle
    local function formatDaylightSummary()
        return string.format("Clock %02d:00 · No shadows / tint", math.floor(vCfg.clockTime + 0.5))
    end
    daylightToggle = VisualsTab:CreateToggle({
        Name = "Bright Daylight & No Dark Shadows",
        Summary = formatDaylightSummary(),
        Flag = "dropzone_vis_bright_daylight",
        CurrentValue = vCfg.brightDaylight,
        Callback = function(enabled)
            vCfg.brightDaylight = enabled == true
            applyVisuals()
        end,
    })
    uiHandles.brightDaylight = daylightToggle

    local daylightPanel = daylightToggle and daylightToggle.CreateConfigPanel and daylightToggle:CreateConfigPanel({
        Title = "Daylight Settings",
        Tooltip = "Configure Daylight",
    }) or VisualsTab

    uiHandles.clockTime = daylightPanel:CreateSlider({
        Name = "Time of Day",
        Flag = "dropzone_vis_clock_time",
        Range = { 6, 18 },
        Increment = 0.5,
        Suffix = "h",
        CurrentValue = vCfg.clockTime,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                vCfg.clockTime = math.clamp(parsed, 6, 18)
                if daylightToggle and daylightToggle.SetSummary then
                    daylightToggle:SetSummary(formatDaylightSummary())
                end
                if vCfg.brightDaylight then
                    applyVisuals()
                end
            end
        end,
    })

    local foliageToggle
    local function formatFoliageSummary()
        return string.format("Fade %.0f%% · Short grass", (tonumber(vCfg.foliageTransparency) or 0.85) * 100)
    end
    foliageToggle = VisualsTab:CreateToggle({
        Name = "Reduce Foliage Clutter",
        Summary = formatFoliageSummary(),
        Flag = "dropzone_vis_reduce_foliage",
        CurrentValue = vCfg.reduceFoliage,
        Callback = function(enabled)
            vCfg.reduceFoliage = enabled == true
            applyVisuals()
        end,
    })
    uiHandles.reduceFoliage = foliageToggle

    local foliagePanel = foliageToggle and foliageToggle.CreateConfigPanel and foliageToggle:CreateConfigPanel({
        Title = "Foliage Settings",
        Tooltip = "Configure Foliage Clutter",
    }) or VisualsTab

    uiHandles.foliageTransparency = foliagePanel:CreateSlider({
        Name = "Foliage Fade Transparency",
        Content = "Keeps solid tree trunks intact; 1.0 hides leaves/bushes completely",
        Flag = "dropzone_vis_foliage_alpha",
        Range = { 0.3, 1.0 },
        Increment = 0.05,
        Suffix = "",
        CurrentValue = vCfg.foliageTransparency,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                vCfg.foliageTransparency = math.clamp(parsed, 0.3, 1.0)
                if foliageToggle and foliageToggle.SetSummary then
                    foliageToggle:SetSummary(formatFoliageSummary())
                end
                if vCfg.reduceFoliage then
                    applyVisuals()
                end
            end
        end,
    })

    VisualsTab:CreateSection("Combat Screen Clarity")

    uiHandles.noFlash = VisualsTab:CreateToggle({
        Name = "Anti-Flashbang (No Stun Blind)",
        Content = "Blocks Stun Grenade whiteout screen and ear-ringing audio",
        Flag = "dropzone_vis_no_flash",
        CurrentValue = vCfg.noFlash,
        Callback = function(enabled)
            vCfg.noFlash = enabled == true
            applyVisuals()
        end,
    })

    uiHandles.clearScreenFx = VisualsTab:CreateToggle({
        Name = "Clear Zone & Damage Screen FX",
        Content = "Hides Blue Zone tint/blur/shock, low-HP desaturation, hit splatters, and shot edge dimming",
        Flag = "dropzone_vis_clear_screen_fx",
        CurrentValue = vCfg.clearScreenFx,
        Callback = function(enabled)
            vCfg.clearScreenFx = enabled == true
            applyVisuals()
        end,
    })

    uiHandles.noSmoke = VisualsTab:CreateToggle({
        Name = "Clear Smoke Clouds",
        Content = "Clears Smoke Grenade particle clouds for clear sightlines",
        Flag = "dropzone_vis_no_smoke",
        CurrentValue = vCfg.noSmoke,
        Callback = function(enabled)
            vCfg.noSmoke = enabled == true
            applyVisuals()
        end,
    })

    uiHandles.clearScope = VisualsTab:CreateToggle({
        Name = "Clear Scope Peripheral Frost",
        Content = "Removes peripheral frost blur around sniper scopes while keeping the reticle sharp",
        Flag = "dropzone_vis_clear_scope",
        CurrentValue = vCfg.clearScope,
        Callback = function(enabled)
            vCfg.clearScope = enabled == true
            applyVisuals()
        end,
    })

    VisualsTab:CreateSection("StreamSight & Render Performance")

    uiHandles.disableStreamOcclusion = VisualsTab:CreateToggle({
        Name = "Disable StreamSight Enemy Occlusion",
        Content = "Prevents StreamSightClientService from hiding distant enemies behind occlusion boxes",
        Flag = "dropzone_vis_disable_occlusion",
        CurrentValue = vCfg.disableStreamOcclusion,
        Callback = function(enabled)
            vCfg.disableStreamOcclusion = enabled == true
            applyVisuals()
        end,
    })

    local viewDistToggle
    local function formatViewDistSummary()
        return string.format("%d studs", math.floor(vCfg.viewDistance + 0.5))
    end
    viewDistToggle = VisualsTab:CreateToggle({
        Name = "Override Player View Distance",
        Summary = formatViewDistSummary(),
        Flag = "dropzone_vis_view_dist_override",
        CurrentValue = vCfg.viewDistanceOverride,
        Callback = function(enabled)
            vCfg.viewDistanceOverride = enabled == true
            applyVisuals()
        end,
    })
    uiHandles.viewDistanceOverride = viewDistToggle

    local viewDistPanel = viewDistToggle and viewDistToggle.CreateConfigPanel and viewDistToggle:CreateConfigPanel({
        Title = "View Distance Settings",
        Tooltip = "Configure View Distance",
    }) or VisualsTab

    uiHandles.viewDistance = viewDistPanel:CreateSlider({
        Name = "Player View Distance",
        Flag = "dropzone_vis_view_distance",
        Range = { 300, 2000 },
        Increment = 50,
        Suffix = " st",
        CurrentValue = vCfg.viewDistance,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                vCfg.viewDistance = math.clamp(parsed, 300, 2000)
                if viewDistToggle and viewDistToggle.SetSummary then
                    viewDistToggle:SetSummary(formatViewDistSummary())
                end
                if vCfg.viewDistanceOverride then
                    applyVisuals()
                end
            end
        end,
    })

    uiHandles.disableFarView = VisualsTab:CreateToggle({
        Name = "Hide FarView Plane Tiles",
        Content = "Hides GraphicsClientService FarViewFX overlay during drop/freefall",
        Flag = "dropzone_vis_disable_farview",
        CurrentValue = vCfg.disableFarView,
        Callback = function(enabled)
            vCfg.disableFarView = enabled == true
            applyVisuals()
        end,
    })

    uiHandles.disableClouds = VisualsTab:CreateToggle({
        Name = "Disable Sky Clouds",
        Flag = "dropzone_vis_disable_clouds",
        CurrentValue = vCfg.disableClouds,
        Callback = function(enabled)
            vCfg.disableClouds = enabled == true
            applyVisuals()
        end,
    })

    uiHandles.lowTextures = VisualsTab:CreateToggle({
        Name = "Force Low Textures (FPS Boost)",
        Content = "Activates Dropzone's built-in 128px LowTextures material pass",
        Flag = "dropzone_vis_low_textures",
        CurrentValue = vCfg.lowTextures,
        Callback = function(enabled)
            vCfg.lowTextures = enabled == true
            applyVisuals()
        end,
    })

    uiHandles.lowParticles = VisualsTab:CreateToggle({
        Name = "Reduced Combat Particles",
        Flag = "dropzone_vis_low_particles",
        CurrentValue = vCfg.lowParticles,
        Callback = function(enabled)
            vCfg.lowParticles = enabled == true
            applyVisuals()
        end,
    })

    VisualsTab:CreateSection("Camera FOV & Zoom Booster")

    local fovToggle
    local function formatFovSummary()
        return string.format("Base %d° · ADS %.2fx", math.floor(vCfg.baseFov + 0.5), tonumber(vCfg.adsZoomBoost) or 1)
    end
    local function refreshFovSummary()
        if fovToggle and fovToggle.SetSummary then
            fovToggle:SetSummary(formatFovSummary())
        end
    end

    fovToggle = VisualsTab:CreateToggle({
        Name = "Camera FOV Override",
        Summary = formatFovSummary(),
        Content = "Overrides non-ADS FOV while preserving scope/optic zoom",
        Flag = "dropzone_vis_fov_enabled",
        CurrentValue = vCfg.fovEnabled,
        Callback = function(enabled)
            vCfg.fovEnabled = enabled == true
            applyVisuals()
        end,
    })

    local fovPanel = fovToggle and fovToggle.CreateConfigPanel and fovToggle:CreateConfigPanel({
        Title = "Camera FOV & Zoom",
        Tooltip = "Configure FOV & ADS Zoom",
    }) or VisualsTab

    fovPanel:CreateSlider({
        Name = "Base FOV",
        Flag = "dropzone_vis_base_fov",
        Range = { 65, 120 },
        Increment = 1,
        Suffix = "°",
        CurrentValue = vCfg.baseFov,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                vCfg.baseFov = math.clamp(parsed, 65, 120)
                refreshFovSummary()
                applyVisuals()
            end
        end,
    })

    fovPanel:CreateSlider({
        Name = "ADS / Scope Zoom Multiplier",
        Content = "Extra zoom multiplier while scoped/ADS (1.0x = game default)",
        Flag = "dropzone_vis_ads_zoom_boost",
        Range = { 1.0, 2.5 },
        Increment = 0.05,
        Suffix = "x",
        CurrentValue = vCfg.adsZoomBoost,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                vCfg.adsZoomBoost = math.clamp(parsed, 1.0, 2.5)
                refreshFovSummary()
                applyVisuals()
            end
        end,
    })

    local spotZoomToggle
    local function formatSpotZoomSummary()
        return string.format("Hold [%s] · %d° FOV", tostring(vCfg.spotZoomKey), math.floor(vCfg.spotZoomFov + 0.5))
    end
    local function refreshSpotZoomSummary()
        if spotZoomToggle and spotZoomToggle.SetSummary then
            spotZoomToggle:SetSummary(formatSpotZoomSummary())
        end
    end

    spotZoomToggle = VisualsTab:CreateToggle({
        Name = "Spotting Binocular Zoom",
        Summary = formatSpotZoomSummary(),
        Content = "Hold key to zoom in anytime for long-range spotting",
        Flag = "dropzone_vis_spot_zoom",
        CurrentValue = vCfg.spotZoomEnabled,
        Callback = function(enabled)
            vCfg.spotZoomEnabled = enabled == true
            applyVisuals()
        end,
    })

    local spotPanel = spotZoomToggle and spotZoomToggle.CreateConfigPanel and spotZoomToggle:CreateConfigPanel({
        Title = "Spotting Zoom Settings",
        Tooltip = "Configure Spotting Zoom",
    }) or VisualsTab

    spotPanel:CreateDropdown({
        Name = "Hold Key",
        Flag = "dropzone_vis_spot_zoom_key",
        Options = { "V", "C", "Z", "X", "LeftAlt", "B" },
        CurrentOption = { vCfg.spotZoomKey },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and #picked > 0 then
                vCfg.spotZoomKey = picked
                refreshSpotZoomSummary()
            end
        end,
    })

    spotPanel:CreateSlider({
        Name = "Zoom FOV",
        Flag = "dropzone_vis_spot_zoom_fov",
        Range = { 10, 55 },
        Increment = 1,
        Suffix = "°",
        CurrentValue = vCfg.spotZoomFov,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                vCfg.spotZoomFov = math.clamp(parsed, 10, 55)
                refreshSpotZoomSummary()
            end
        end,
    })
end
createVisualsTab()

-- */  Audio Tab  /* --
local function createAudioTab()
    local AudioTab = Window:CreateTab("Audio", "headphones")

    local cfg = {
        enabled = false,
        engine = "Enhanced Legacy (3D EQ)",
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

    local spatialMod = nil
    local spatialCtrl = nil
    local loadingSpatial = false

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

    local function loadSpatialAudioMod()
        if spatialMod then
            return spatialMod
        end

        local loadFn = shared.__sempatpanick_load_function_module
        if type(loadFn) == "function" then
            local okMod, mod = pcall(loadFn, "audio/dropzone_spatial")
            if okMod and type(mod) == "table" and type(mod.new) == "function" then
                spatialMod = mod
                return mod
            end
        end

        local okReq, mod = pcall(function()
            return require("../../functions/audio/dropzone_spatial")
        end)
        if okReq and type(mod) == "table" and type(mod.new) == "function" then
            spatialMod = mod
            return mod
        end

        local okHttp, source = pcall(function()
            return game:HttpGet(baseURL .. "/functions/audio/dropzone_spatial.lua")
        end)
        if not okHttp or type(source) ~= "string" or #source < 32 then
            warn("[Dropzone Audio] HttpGet failed:", tostring(source))
            return nil
        end

        source = stripSourceBom(source)
        local compile = loadstring or load
        if type(compile) ~= "function" then
            warn("[Dropzone Audio] loadstring/load unavailable")
            return nil
        end

        local chunk, compileErr = compile(source, "functions/audio/dropzone_spatial")
        if type(chunk) ~= "function" then
            warn("[Dropzone Audio] compile failed:", tostring(compileErr))
            return nil
        end

        local okRun, loaded = pcall(chunk)
        if not okRun or type(loaded) ~= "table" or type(loaded.new) ~= "function" then
            warn("[Dropzone Audio] module execute failed:", tostring(loaded))
            return nil
        end

        spatialMod = loaded
        return loaded
    end

    local function ensureSpatialCtrl()
        if spatialCtrl then
            return spatialCtrl
        end
        if loadingSpatial then
            local waitStart = os.clock()
            while loadingSpatial and (os.clock() - waitStart) < 8 do
                task.wait(0.05)
            end
            return spatialCtrl
        end

        loadingSpatial = true
        local mod = loadSpatialAudioMod()
        if mod then
            local okNew, ctrl = pcall(mod.new, {
                cfg = cfg,
                notify = mountNotify,
                resolveLocalCharacter = resolveLocalCharacter,
                isTeammatePlayer = isDropzoneTeammatePlayer,
            })
            if okNew and type(ctrl) == "table" then
                spatialCtrl = ctrl
            else
                warn("[Dropzone Audio] controller init failed:", tostring(ctrl))
            end
        end
        loadingSpatial = false
        return spatialCtrl
    end

    AudioTab:CreateSection("3D Spatial Audio")

    local audioToggle
    local function formatAudioSummary()
        return string.format(
            "%s · %s · Gain %.2fx",
            tostring(cfg.engine),
            tostring(cfg.listenerMode),
            tonumber(cfg.masterGain) or 1
        )
    end
    local function refreshAudioSummary()
        if audioToggle and audioToggle.SetSummary then
            audioToggle:SetSummary(formatAudioSummary())
        end
    end

    audioToggle = AudioTab:CreateToggle({
        Name = "Enable 3D Spatial Audio",
        Summary = formatAudioSummary(),
        Flag = "dropzone_audio_enabled",
        CurrentValue = false,
        Callback = function(enabled)
            cfg.enabled = enabled == true
            if cfg.enabled then
                task.spawn(function()
                    local ctrl = ensureSpatialCtrl()
                    if not ctrl then
                        cfg.enabled = false
                        mountNotify({
                            Title = "3D Spatial Audio",
                            Content = "Failed to load spatial audio module.",
                        })
                        return
                    end
                    if not cfg.enabled then
                        return
                    end
                    local usingHrtf = ctrl.start()
                    mountNotify({
                        Title = "3D Spatial Audio",
                        Content = usingHrtf
                            and "Enabled (HRTF 360 Audio API: Footsteps, Gunshots & World SFX)"
                            or "Enabled (Enhanced Legacy 3D EQ: Footsteps, Gunshots & World SFX)",
                    })
                end)
            else
                if spatialCtrl then
                    spatialCtrl.stop()
                end
                mountNotify({
                    Title = "3D Spatial Audio",
                    Content = "Disabled: restored default Dropzone audio",
                })
            end
        end,
    })

    local audioPanel = audioToggle and audioToggle.CreateConfigPanel and audioToggle:CreateConfigPanel({
        Title = "3D Spatial Audio Settings",
        Tooltip = "Configure 3D Spatial Audio",
    }) or nil

    local engineTarget = audioPanel and audioPanel:CreateGroup("Engine") or AudioTab
    local sourcesTarget = audioPanel and audioPanel:CreateGroup("Sources") or AudioTab
    local cueingTarget = audioPanel and audioPanel:CreateGroup("360° Cueing") or AudioTab
    local mixTarget = audioPanel and audioPanel:CreateGroup("Mix") or AudioTab

    engineTarget:CreateDropdown({
        Name = "Spatial Engine",
        Flag = "dropzone_audio_engine",
        Options = { "HRTF 360 (Audio API)", "Enhanced Legacy (3D EQ)" },
        CurrentOption = { cfg.engine },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and picked ~= cfg.engine then
                cfg.engine = picked
                refreshAudioSummary()
                if cfg.enabled and spatialCtrl then
                    spatialCtrl.start()
                end
            end
        end,
    })

    engineTarget:CreateDropdown({
        Name = "Listener Mode",
        Flag = "dropzone_audio_listener_mode",
        Options = { "Head + Camera Look", "Camera", "Character Head" },
        CurrentOption = { cfg.listenerMode },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" then
                cfg.listenerMode = picked
                refreshAudioSummary()
                if cfg.enabled and spatialCtrl then
                    spatialCtrl.syncLegacyListener(true)
                end
            end
        end,
    })

    engineTarget:CreateToggle({
        Name = "Acoustic Simulation (Experimental)",
        Flag = "dropzone_audio_acoustic_sim",
        CurrentValue = cfg.acousticSim,
        Callback = function(enabled)
            cfg.acousticSim = enabled == true
            if cfg.enabled and spatialCtrl then
                spatialCtrl.applySoundServiceSettings()
            end
        end,
    })

    sourcesTarget:CreateToggle({
        Name = "Enhance Footsteps (Point + Floor 3D)",
        Flag = "dropzone_audio_footsteps",
        CurrentValue = cfg.footsteps,
        Callback = function(enabled)
            cfg.footsteps = enabled == true
            if cfg.enabled and spatialCtrl then
                spatialCtrl.applyFootstepConfigPatch()
            end
        end,
    })

    sourcesTarget:CreateToggle({
        Name = "Enhance Gunshots (Near & Distant 360°)",
        Flag = "dropzone_audio_gunshots",
        CurrentValue = cfg.gunshots,
        Callback = function(enabled)
            cfg.gunshots = enabled == true
        end,
    })

    sourcesTarget:CreateToggle({
        Name = "Enhance World & Combat SFX",
        Flag = "dropzone_audio_world_sfx",
        CurrentValue = cfg.worldSfx,
        Callback = function(enabled)
            cfg.worldSfx = enabled == true
        end,
    })

    cueingTarget:CreateToggle({
        Name = "Front / Behind Pinna Cueing",
        Flag = "dropzone_audio_front_back",
        CurrentValue = cfg.frontBackCue,
        Callback = function(enabled)
            cfg.frontBackCue = enabled == true
            if spatialCtrl then
                spatialCtrl.updateListenerAngleCurve()
            end
        end,
    })

    cueingTarget:CreateToggle({
        Name = "Above / Below Floor Cueing",
        Flag = "dropzone_audio_elevation",
        CurrentValue = cfg.elevationCue,
        Callback = function(enabled)
            cfg.elevationCue = enabled == true
        end,
    })

    cueingTarget:CreateToggle({
        Name = "Live Smooth Wall Occlusion",
        Flag = "dropzone_audio_occlusion",
        CurrentValue = cfg.liveOcclusion,
        Callback = function(enabled)
            cfg.liveOcclusion = enabled == true
        end,
    })

    cueingTarget:CreateToggle({
        Name = "Distance Air Absorption",
        Flag = "dropzone_audio_air_absorption",
        CurrentValue = cfg.airAbsorption,
        Callback = function(enabled)
            cfg.airAbsorption = enabled == true
            if cfg.enabled and spatialCtrl then
                spatialCtrl.applyFootstepConfigPatch()
            end
        end,
    })

    cueingTarget:CreateSlider({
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
                if spatialCtrl then
                    spatialCtrl.updateListenerAngleCurve()
                end
            end
        end,
    })

    cueingTarget:CreateSlider({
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
                if cfg.enabled and spatialCtrl then
                    spatialCtrl.applyFootstepConfigPatch()
                end
            end
        end,
    })

    cueingTarget:CreateSlider({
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

    mixTarget:CreateSlider({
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
                refreshAudioSummary()
            end
        end,
    })

    mixTarget:CreateSlider({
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

    mixTarget:CreateSlider({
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
                if spatialCtrl then
                    spatialCtrl.applySoundGroupMix()
                end
            end
        end,
    })

    mixTarget:CreateSlider({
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
                if spatialCtrl then
                    spatialCtrl.applySoundGroupMix()
                end
            end
        end,
    })

    mixTarget:CreateSlider({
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

    mixTarget:CreateSlider({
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
            task.spawn(function()
                local ctrl = ensureSpatialCtrl()
                if not ctrl then
                    mountNotify({
                        Title = "360° Audio Test",
                        Content = "Failed to load spatial audio module.",
                    })
                    return
                end
                ctrl.runOrbitTest()
            end)
        end,
    })
end
createAudioTab()

-- */  Lobby & Auto-Claim Tab  /* --
local function createLobbyTab()
    local LobbyTab = Window:CreateTab("Lobby", "trophy")

    local lCfg = {
        autoClaim = false,
        claimDaily = true,
        claimCommunity = true,
        syncPassRank = true,
        autoReady = false,
        autoReadyDelay = 3,
        autoExitMatch = false,
        autoExitDelay = 4,
        autoExitOnlyOnFinal = true,
        autoDmRematch = false,
        prefGame = "Classic",
        prefMode = "Squad",
        prefPerspective = "TPP",
        prefFill = true,
        prefMap = "KOBALT",
    }

    local lobbyMod = nil
    local lobbyCtrl = nil
    local loadingLobby = false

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

    local function loadLobbyMod()
        if lobbyMod then
            return lobbyMod
        end

        local loadFn = shared.__sempatpanick_load_function_module
        if type(loadFn) == "function" then
            local okMod, mod = pcall(loadFn, "games/dropzone_lobby")
            if okMod and type(mod) == "table" and type(mod.create) == "function" then
                lobbyMod = mod
                return mod
            end
        end

        local okReq, mod = pcall(function()
            return require("../../functions/games/dropzone_lobby")
        end)
        if okReq and type(mod) == "table" and type(mod.create) == "function" then
            lobbyMod = mod
            return mod
        end

        local okHttp, source = pcall(function()
            return game:HttpGet(baseURL .. "/functions/games/dropzone_lobby.lua")
        end)
        if not okHttp or type(source) ~= "string" or #source < 32 then
            warn("[Dropzone Lobby] HttpGet failed:", tostring(source))
            return nil
        end

        source = stripSourceBom(source)
        local compile = loadstring or load
        if type(compile) ~= "function" then
            warn("[Dropzone Lobby] loadstring/load unavailable")
            return nil
        end

        local chunk, compileErr = compile(source, "functions/games/dropzone_lobby")
        if type(chunk) ~= "function" then
            warn("[Dropzone Lobby] compile failed:", tostring(compileErr))
            return nil
        end

        local okRun, loaded = pcall(chunk)
        if not okRun or type(loaded) ~= "table" or type(loaded.create) ~= "function" then
            warn("[Dropzone Lobby] module execute failed:", tostring(loaded))
            return nil
        end

        lobbyMod = loaded
        return loaded
    end

    local function ensureLobbyCtrl()
        if lobbyCtrl then
            return lobbyCtrl
        end
        if loadingLobby then
            local waitStart = os.clock()
            while loadingLobby and (os.clock() - waitStart) < 8 do
                task.wait(0.05)
            end
            return lobbyCtrl
        end

        loadingLobby = true
        local mod = loadLobbyMod()
        if mod then
            local okNew, ctrl = pcall(mod.create, lCfg, {
                notify = mountNotify,
            })
            if okNew and type(ctrl) == "table" then
                lobbyCtrl = ctrl
            else
                warn("[Dropzone Lobby] controller init failed:", tostring(ctrl))
            end
        end
        loadingLobby = false
        return lobbyCtrl
    end

    local function syncLobby()
        task.spawn(function()
            local ctrl = ensureLobbyCtrl()
            if ctrl and type(ctrl.sync) == "function" then
                ctrl.sync()
            end
        end)
    end

    LobbyTab:CreateSection("Auto-Claim & Rewards")

    local autoClaimToggle
    local function formatAutoClaimSummary()
        local items = {}
        if lCfg.claimDaily then
            table.insert(items, "Daily Rewards")
        end
        if lCfg.claimCommunity then
            table.insert(items, "Community")
        end
        if lCfg.syncPassRank then
            table.insert(items, "Quests & Rank")
        end
        return #items > 0 and table.concat(items, " · ") or "No actions selected"
    end
    local function refreshAutoClaimSummary()
        if autoClaimToggle and autoClaimToggle.SetSummary then
            autoClaimToggle:SetSummary(formatAutoClaimSummary())
        end
    end

    autoClaimToggle = LobbyTab:CreateToggle({
        Name = "Auto-Claim Free Rewards & Sync",
        Summary = formatAutoClaimSummary(),
        Content = "Claims free Daily Rewards & Community rewards and syncs Season/Quest/Rank state in Lobby (never spends DZ or Robux)",
        Flag = "dropzone_lobby_auto_claim",
        CurrentValue = lCfg.autoClaim,
        Callback = function(enabled)
            lCfg.autoClaim = enabled == true
            syncLobby()
        end,
    })

    local claimPanel = autoClaimToggle and autoClaimToggle.CreateConfigPanel and autoClaimToggle:CreateConfigPanel({
        Title = "Auto-Claim Settings",
        Tooltip = "Configure Free Auto-Claims",
    }) or LobbyTab

    claimPanel:CreateToggle({
        Name = "Claim Daily Rewards",
        Content = "Auto-claims free daily DZ streak reward (never spends Robux to restore)",
        Flag = "dropzone_lobby_claim_daily",
        CurrentValue = lCfg.claimDaily,
        Callback = function(enabled)
            lCfg.claimDaily = enabled == true
            refreshAutoClaimSummary()
        end,
    })

    claimPanel:CreateToggle({
        Name = "Claim Community Reward",
        Flag = "dropzone_lobby_claim_community",
        CurrentValue = lCfg.claimCommunity,
        Callback = function(enabled)
            lCfg.claimCommunity = enabled == true
            refreshAutoClaimSummary()
        end,
    })

    claimPanel:CreateToggle({
        Name = "Sync Season, Quests & Rank",
        Flag = "dropzone_lobby_sync_pass_rank",
        CurrentValue = lCfg.syncPassRank,
        Callback = function(enabled)
            lCfg.syncPassRank = enabled == true
            refreshAutoClaimSummary()
        end,
    })

    LobbyTab:CreateButton({
        Name = "Claim & Sync Now",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureLobbyCtrl()
                if ctrl and type(ctrl.claimAllNow) == "function" then
                    ctrl.claimAllNow(false)
                end
            end)
        end,
    })

    LobbyTab:CreateButton({
        Name = "Show Daily Streak & Quest Progress",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureLobbyCtrl()
                if ctrl and type(ctrl.showQuestSummary) == "function" then
                    ctrl.showQuestSummary()
                end
            end)
        end,
    })

    LobbyTab:CreateSection("Quick Requeue & Match Flow")

    local autoReadyToggle
    local function formatAutoReadySummary()
        return string.format("Delay %ds in Lobby", math.floor(lCfg.autoReadyDelay + 0.5))
    end
    autoReadyToggle = LobbyTab:CreateToggle({
        Name = "Auto Ready in Lobby (Quick Requeue)",
        Summary = formatAutoReadySummary(),
        Flag = "dropzone_lobby_auto_ready",
        CurrentValue = lCfg.autoReady,
        Callback = function(enabled)
            lCfg.autoReady = enabled == true
            syncLobby()
        end,
    })

    local readyPanel = autoReadyToggle and autoReadyToggle.CreateConfigPanel and autoReadyToggle:CreateConfigPanel({
        Title = "Auto Ready Settings",
        Tooltip = "Configure Auto Ready",
    }) or LobbyTab

    readyPanel:CreateSlider({
        Name = "Auto Ready Delay",
        Flag = "dropzone_lobby_auto_ready_delay",
        Range = { 1, 15 },
        Increment = 1,
        Suffix = "s",
        CurrentValue = lCfg.autoReadyDelay,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                lCfg.autoReadyDelay = math.clamp(parsed, 1, 15)
                if autoReadyToggle and autoReadyToggle.SetSummary then
                    autoReadyToggle:SetSummary(formatAutoReadySummary())
                end
            end
        end,
    })

    local autoExitToggle
    local function formatAutoExitSummary()
        return string.format(
            "Delay %ds · %s",
            math.floor(lCfg.autoExitDelay + 0.5),
            lCfg.autoExitOnlyOnFinal and "Final results" or "On elimination"
        )
    end
    autoExitToggle = LobbyTab:CreateToggle({
        Name = "Auto Return to Lobby After Match",
        Summary = formatAutoExitSummary(),
        Flag = "dropzone_lobby_auto_exit",
        CurrentValue = lCfg.autoExitMatch,
        Callback = function(enabled)
            lCfg.autoExitMatch = enabled == true
            syncLobby()
        end,
    })

    local exitPanel = autoExitToggle and autoExitToggle.CreateConfigPanel and autoExitToggle:CreateConfigPanel({
        Title = "Auto Exit Settings",
        Tooltip = "Configure Auto Exit",
    }) or LobbyTab

    exitPanel:CreateSlider({
        Name = "Exit Delay",
        Flag = "dropzone_lobby_auto_exit_delay",
        Range = { 1, 15 },
        Increment = 1,
        Suffix = "s",
        CurrentValue = lCfg.autoExitDelay,
        Callback = function(value)
            local parsed = parseSliderNumber(value)
            if parsed then
                lCfg.autoExitDelay = math.clamp(parsed, 1, 15)
                if autoExitToggle and autoExitToggle.SetSummary then
                    autoExitToggle:SetSummary(formatAutoExitSummary())
                end
            end
        end,
    })

    exitPanel:CreateToggle({
        Name = "Only on Final Results",
        Content = "Wait until squad elimination / match end instead of exiting while teammates are alive",
        Flag = "dropzone_lobby_auto_exit_final_only",
        CurrentValue = lCfg.autoExitOnlyOnFinal,
        Callback = function(enabled)
            lCfg.autoExitOnlyOnFinal = enabled == true
            if autoExitToggle and autoExitToggle.SetSummary then
                autoExitToggle:SetSummary(formatAutoExitSummary())
            end
        end,
    })

    LobbyTab:CreateToggle({
        Name = "Auto Deathmatch Rematch",
        Flag = "dropzone_lobby_auto_dm_rematch",
        CurrentValue = lCfg.autoDmRematch,
        Callback = function(enabled)
            lCfg.autoDmRematch = enabled == true
            syncLobby()
        end,
    })

    LobbyTab:CreateButton({
        Name = "Ready Up Now",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureLobbyCtrl()
                if ctrl and type(ctrl.readyNow) == "function" then
                    local ok = ctrl.readyNow()
                    mountNotify({
                        Title = "Dropzone Lobby",
                        Content = ok and "Sent Ready request" or "LobbyAction remote unavailable here",
                    })
                end
            end)
        end,
    })

    LobbyTab:CreateButton({
        Name = "Exit Match to Lobby Now",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureLobbyCtrl()
                if ctrl and type(ctrl.exitMatchNow) == "function" then
                    ctrl.exitMatchNow()
                    mountNotify({
                        Title = "Dropzone Lobby",
                        Content = "Exiting to Lobby...",
                    })
                end
            end)
        end,
    })

    LobbyTab:CreateSection("Lobby Match Setup")

    LobbyTab:CreateDropdown({
        Name = "Game",
        Flag = "dropzone_lobby_game",
        Options = { "Classic", "Deathmatch" },
        CurrentOption = { lCfg.prefGame },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and #picked > 0 then
                lCfg.prefGame = picked
            end
        end,
    })

    LobbyTab:CreateDropdown({
        Name = "Mode",
        Flag = "dropzone_lobby_mode",
        Options = { "Solo", "Duo", "Squad" },
        CurrentOption = { lCfg.prefMode },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and #picked > 0 then
                lCfg.prefMode = picked
            end
        end,
    })

    LobbyTab:CreateDropdown({
        Name = "Perspective",
        Flag = "dropzone_lobby_perspective",
        Options = { "TPP", "FPP" },
        CurrentOption = { lCfg.prefPerspective },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and #picked > 0 then
                lCfg.prefPerspective = picked
            end
        end,
    })

    LobbyTab:CreateDropdown({
        Name = "Map",
        Flag = "dropzone_lobby_map",
        Options = { "KOBALT", "MOST" },
        CurrentOption = { lCfg.prefMap },
        MultipleOptions = false,
        Callback = function(option)
            local picked = dropdownFirst(option)
            if type(picked) == "string" and #picked > 0 then
                lCfg.prefMap = picked
            end
        end,
    })

    LobbyTab:CreateToggle({
        Name = "Squad Auto-Fill",
        Flag = "dropzone_lobby_fill",
        CurrentValue = lCfg.prefFill,
        Callback = function(enabled)
            lCfg.prefFill = enabled == true
        end,
    })

    LobbyTab:CreateButton({
        Name = "Apply Lobby Setup",
        Callback = function()
            task.spawn(function()
                local ctrl = ensureLobbyCtrl()
                if ctrl and type(ctrl.applyLobbyPrefs) == "function" then
                    ctrl.applyLobbyPrefs(lCfg.prefMode, lCfg.prefPerspective, lCfg.prefFill, lCfg.prefMap, lCfg.prefGame)
                    mountNotify({
                        Title = "Lobby Setup",
                        Content = lCfg.prefGame == "Deathmatch"
                            and "Deathmatch (TPP)"
                            or string.format("%s · %s · %s · %s · Fill %s", lCfg.prefGame, lCfg.prefMode, lCfg.prefPerspective, lCfg.prefMap, lCfg.prefFill and "ON" or "OFF"),
                    })
                end
            end)
        end,
    })

    task.defer(function()
        local ctrl = ensureLobbyCtrl()
        if ctrl then
            if type(ctrl.initListeners) == "function" then
                ctrl.initListeners()
            end
            if type(ctrl.sync) == "function" then
                ctrl.sync()
            end
        end
    end)
end
createLobbyTab()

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
