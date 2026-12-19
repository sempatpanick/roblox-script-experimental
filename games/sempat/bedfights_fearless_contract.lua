local cloneref = (cloneref or clonereference or function(instance) return instance end)

-- ====================================================================
--                        CORE SERVICES
-- ====================================================================
local CollectionService = game:GetService("CollectionService")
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
            assert(okGet and type(source) == "string", "[sempat/bedfights_fearless_contract] failed to load sempat_library")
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
    Name = "sempatpanick | BEDFIGHTS Fearless Contract",
    LoadingTitle = "sempatpanick",
    LoadingSubtitle = "Sempat UI • BEDFIGHTS Fearless Contract",
    ToggleUIKeybind = "K",
    WindowTransparency = 30,
    Icon = "https://dadang.id/sempatpanick-icon.png",
    ConfigurationSaving = {
        Enabled = true,
        AutoSave = false,
        AutoLoad = false,
        FolderName = "sempatpanick",
        FileName = "bedfights_fearless_contract",
    },
})

-- */  Local Player Tab  /* --
local function getLocalSide()
    if LocalPlayer and LocalPlayer.Team then
        return LocalPlayer.Team.Name
    end
    local side = LocalPlayer and LocalPlayer:GetAttribute("Side")
    if type(side) == "string" and side ~= "" then
        return side
    end
    return nil
end

local function isBedfightsTeammatePlayer(player, character)
    if not player or player == LocalPlayer then
        return true
    end
    if LocalPlayer and LocalPlayer.Team ~= nil and player.Team ~= nil then
        return player.Team == LocalPlayer.Team
    end
    local mySide = getLocalSide()
    if mySide == nil or mySide == "Observers" then
        return false
    end
    local targetSide = player:GetAttribute("Side")
    if (type(targetSide) ~= "string" or targetSide == "") and character then
        targetSide = character:GetAttribute("Side")
    end
    return type(targetSide) == "string" and targetSide == mySide
end

local function bedfightsEspPlayerFilter(_player, character)
    if not (character and character.Parent) then
        return false
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    return humanoid ~= nil and humanoid.Health > 0
end

local function getBedfightsEspBotTargets(ctx)
    local localChar = LocalPlayer and LocalPlayer.Character
    local mySide = getLocalSide()
    local enemyOnly = type(ctx) ~= "table" or ctx.enemyOnly ~= false
    local targets = {}
    local seen = {}

    local function collectFolder(folder)
        if not folder then
            return
        end
        for _, child in ipairs(folder:GetChildren()) do
            if
                child:IsA("Model")
                and not seen[child]
                and child ~= localChar
                and not Players:GetPlayerFromCharacter(child)
            then
                seen[child] = true
                local humanoid = child:FindFirstChildOfClass("Humanoid")
                local root = child:FindFirstChild("HumanoidRootPart")
                if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
                    local side = child:GetAttribute("Side")
                    local isTeammate = mySide ~= nil and mySide ~= "Observers" and type(side) == "string" and side == mySide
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
    end

    collectFolder(Workspace:FindFirstChild("Dummies"))

    local training = Workspace:FindFirstChild("BasicTraining")
    if training then
        collectFolder(training:FindFirstChild("Bots"))
    end

    return targets
end

createLocalPlayerTab(Window, mountNotify, {
    flagsPrefix = "lp",
    tabIcon = "user",
    espEnemyOnly = {
        defaultEnabled = true,
        isTeammate = isBedfightsTeammatePlayer,
    },
    espPlayerFilter = bedfightsEspPlayerFilter,
    espExtraTargets = {
        toggleName = "ESP Include Bots",
        toggleFlagSuffix = "espIncludeBots",
        defaultEnabled = false,
        getTargets = getBedfightsEspBotTargets,
    },
    espVisibility = {
        excludedFolders = {
            "AbilitySounds",
            "FastLaneFx",
            "Finisher",
            "HeldGuns",
            "HeimengFx",
            "LeerEyes",
            "MeddleFx",
            "Objective",
            "Pickups",
            "Pings",
            "PlantSites",
            "Projectiles",
            "RelayBoltFx",
            "Smokes",
            "Sprays",
            "UltOrbs",
            "YeluFx",
        },
        shouldPassThrough = function(hitPart)
            local okTag, isClipTag = pcall(function()
                return CollectionService:HasTag(hitPart, "PlayerClip") or CollectionService:HasTag(hitPart, "StairRamp")
            end)
            if okTag and isClipTag then
                return true
            end
            if hitPart:GetAttribute("PlayerClip") == true or hitPart:GetAttribute("IgnoreBullets") == true then
                return true
            end
            if hitPart.CollisionGroup == "PlayerClip" then
                return true
            end
            local parent = hitPart.Parent
            while parent do
                if parent.Name == "Map" then
                    return false
                end
                local pName = parent.Name
                if pName == "Clips" or pName == "Ramps" or pName == "PlayerClip" or pName == "PlayerClips" then
                    return true
                end
                parent = parent.Parent
            end
            return false
        end,
    },
})

-- */  Main Tab  /* --
local function createMainTab()
    local MainTab = Window:CreateTab("Main", "crosshair")

    local AIMBOT_PRE_STEP_NAME = "SempatBedfightsAimbotPre"
    local AIMBOT_POST_STEP_NAME = "SempatBedfightsAimbotPost"
    local AIMBOT_FOV_GUI_NAME = "SempatBedfightsAimbotFov"
    local AIMBOT_MAX_DISTANCE = 1000
    local MAX_PITCH_RAD = 1.3962634015954636

    local AIMBOT_TRIGGER_OPTIONS = {
        "Hold RMB",
        "Hold LMB",
        "Hold RMB or LMB",
        "Always",
    }

    local AIMBOT_TARGET_OPTIONS = {
        "Nearest",
        "Head",
        "Neck",
        "Body",
        "Legs",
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
    }

    local PLAYER_CLIP_FOLDERS = {
        Clips = true,
        Ramps = true,
        PlayerClip = true,
        PlayerClips = true,
    }

    local EXCLUDED_WORLD_FOLDERS = {
        "AbilitySounds",
        "FastLaneFx",
        "Finisher",
        "HeldGuns",
        "HeimengFx",
        "LeerEyes",
        "MeddleFx",
        "Objective",
        "Pickups",
        "Pings",
        "PlantSites",
        "Projectiles",
        "RelayBoltFx",
        "Smokes",
        "Sprays",
        "UltOrbs",
        "YeluFx",
    }

    local aimbotEnabled = false
    local aimbotTriggerMode = "Hold RMB"
    local aimbotWallCheck = true
    local aimbotRecoilComp = true
    local aimbotTargetPart = "Head"
    local aimbotTargetPriority = "Crosshair"
    local aimbotFovRadius = 120
    local aimbotFovTransparency = 0.25
    local aimbotFovLineWidth = 2

    local lockedTargetModel = nil
    local pendingFallbackTargetPos = nil
    local aimHumanizer = aimHumanizerMod.new()
    local fovGui = nil
    local fovFrame = nil
    local fovStroke = nil
    local protectGui = protectgui or (syn and syn.protect_gui) or function() end

    -- Lazy-resolved game modules (cached with cooldown so lobby/missing modules never error)
    local gameMods = {}
    local lastModResolveTry = {}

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

    local function wrapAngle(rad)
        return math.atan2(math.sin(rad), math.cos(rad))
    end

    local function resolveGameModule(key, finder, validator)
        local cached = gameMods[key]
        if cached ~= nil then
            return cached
        end
        local now = os.clock()
        if lastModResolveTry[key] and (now - lastModResolveTry[key]) < 1 then
            return nil
        end
        lastModResolveTry[key] = now

        local inst = finder()
        if inst and inst:IsA("ModuleScript") then
            local ok, mod = pcall(require, inst)
            if ok and type(mod) == "table" and (not validator or validator(mod)) then
                gameMods[key] = mod
                return mod
            end
        end
        return nil
    end

    local function getClientController(name, validator)
        return resolveGameModule("ctrl_" .. name, function()
            local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
            local client = ps and ps:FindFirstChild("Client")
            local ctrls = client and client:FindFirstChild("Controllers")
            return ctrls and ctrls:FindFirstChild(name)
        end, validator)
    end

    local function getSharedLogic(name, validator)
        return resolveGameModule("logic_" .. name, function()
            local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
            local logic = sharedFolder and sharedFolder:FindFirstChild("Logic")
            return logic and logic:FindFirstChild(name)
        end, validator)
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

    local function getModelSide(model)
        local targetPlayer = Players:GetPlayerFromCharacter(model)
        if targetPlayer then
            if targetPlayer.Team then
                return targetPlayer.Team.Name, targetPlayer
            end
            local pSide = targetPlayer:GetAttribute("Side")
            if type(pSide) == "string" and pSide ~= "" then
                return pSide, targetPlayer
            end
        end
        local mSide = model:GetAttribute("Side")
        if type(mSide) == "string" and mSide ~= "" then
            return mSide, targetPlayer
        end
        return nil, targetPlayer
    end

    local function isSameTeam(localCharacter, targetCharacter)
        if not targetCharacter then
            return true
        end
        if localCharacter and targetCharacter == localCharacter then
            return true
        end

        local targetSide, targetPlayer = getModelSide(targetCharacter)
        if targetPlayer then
            if targetPlayer == LocalPlayer then
                return true
            end
            if LocalPlayer.Team ~= nil and targetPlayer.Team ~= nil then
                return targetPlayer.Team == LocalPlayer.Team
            end
        end

        local mySide = getLocalSide()
        if mySide ~= nil and mySide ~= "Observers" and targetSide ~= nil then
            return mySide == targetSide
        end

        return false
    end

    local function isEnemyUntargetable(model, serverNow)
        local spawnImmuneUntil = model:GetAttribute("SpawnImmuneUntil")
        if type(spawnImmuneUntil) == "number" and serverNow < spawnImmuneUntil then
            return true
        end
        if model:GetAttribute("InSpawnRoom") == true then
            return true
        end

        local abilityStatus = getSharedLogic("AbilityStatus", function(m)
            return type(m.fromCharacter) == "function" and type(m.untargetable) == "function"
        end)
        if abilityStatus then
            local ok, untargetable = pcall(function()
                return abilityStatus.untargetable(abilityStatus.fromCharacter(model), serverNow)
            end)
            if ok and untargetable then
                return true
            end
            return false
        end

        local dismissUntil = model:GetAttribute("DismissUntil")
        if type(dismissUntil) == "number" and serverNow < dismissUntil then
            return true
        end
        local pendingUntil = model:GetAttribute("NdyPendingUntil")
        if type(pendingUntil) == "number" and serverNow < pendingUntil then
            return true
        end
        local channelUntil = model:GetAttribute("NdyChannelUntil")
        if type(channelUntil) == "number" and serverNow < channelUntil then
            return true
        end
        local intangibleUntil = model:GetAttribute("NdyIntangibleUntil")
        if type(intangibleUntil) == "number" and serverNow < intangibleUntil then
            return true
        end
        local driftUntil = model:GetAttribute("DriftUntil")
        local driftFrom = model:GetAttribute("DriftFrom")
        if type(driftUntil) == "number" and serverNow < driftUntil and (type(driftFrom) ~= "number" or driftFrom <= serverNow) then
            return true
        end

        return false
    end

    local function isValidEnemyCharacter(localCharacter, model, serverNow, spectateTarget)
        if not (model and model:IsA("Model") and model.Parent) then
            return false
        end
        if spectateTarget and model == spectateTarget then
            return false
        end
        if isSameTeam(localCharacter, model) then
            return false
        end
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            return false
        end
        local root = model:FindFirstChild("HumanoidRootPart")
        if not (root and root:IsA("BasePart")) then
            return false
        end
        if isEnemyUntargetable(model, serverNow) then
            return false
        end
        return true
    end

    -- Resolves exact server hitbox OBB centers (Hitbox.boxes) for Head/Neck/Body/Legs,
    -- with R15/R6 part fallback for limb targets or if Hitbox modules are unavailable.
    local function getHitboxZonePosition(character, key)
        local root = character:FindFirstChild("HumanoidRootPart")
        if not (root and root:IsA("BasePart")) then
            return nil
        end

        local hitboxMod = getSharedLogic("Hitbox", function(m)
            return type(m.boxes) == "function"
        end)
        local hitboxCfg = getSharedLogic("HitboxConfig", function(m)
            return type(m.Standing) == "table" and type(m.Slim) == "table"
        end)

        if hitboxMod and hitboxCfg then
            local profile = (Workspace:GetAttribute("HitboxRig") == "Vane") and hitboxCfg or hitboxCfg.Slim
            local crouching = character:GetAttribute("Crouching") == true
            local okBoxes, boxes = pcall(hitboxMod.boxes, root.CFrame, crouching, profile)
            if okBoxes and type(boxes) == "table" then
                local headBox, bodyBox, legsBox
                for _, box in ipairs(boxes) do
                    if box.zone == "Head" and not headBox then
                        headBox = box
                    elseif box.zone == "Body" and not bodyBox then
                        bodyBox = box
                    elseif box.zone == "Legs" and not legsBox then
                        legsBox = box
                    end
                end

                if key == "head" and headBox then
                    return headBox.cframe.Position
                elseif key == "neck" and headBox then
                    return headBox.cframe:PointToWorldSpace(Vector3.new(0, -headBox.size.Y * 0.45, 0))
                elseif key == "body" and bodyBox then
                    return bodyBox.cframe:PointToWorldSpace(Vector3.new(0, bodyBox.size.Y * 0.12, 0))
                elseif key == "legs" and legsBox then
                    return legsBox.cframe:PointToWorldSpace(Vector3.new(0, legsBox.size.Y * 0.15, 0))
                end
            end
        end

        return nil
    end

    local function getTargetPartPosition(character, targetName)
        local key = string.lower(tostring(targetName or "head"))

        if key == "head" or key == "neck" or key == "body" or key == "legs" then
            local boxPos = getHitboxZonePosition(character, key)
            if boxPos then
                return boxPos
            end
        end

        local part = nil
        local localOffset = nil

        if key == "head" then
            part = character:FindFirstChild("Head")
            if part and part:IsA("BasePart") then
                localOffset = Vector3.new(0, part.Size.Y * 0.05, 0)
            end
        elseif key == "neck" then
            part = character:FindFirstChild("Head")
            if part and part:IsA("BasePart") then
                localOffset = Vector3.new(0, -part.Size.Y * 0.35, 0)
            else
                part = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
                if part and part:IsA("BasePart") then
                    localOffset = Vector3.new(0, part.Size.Y * 0.45, 0)
                end
            end
        elseif key == "body" then
            part = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
        elseif key == "legs" then
            part = character:FindFirstChild("LowerTorso") or character:FindFirstChild("LeftUpperLeg") or character:FindFirstChild("Left Leg")
        elseif key == "left arm" then
            part = character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")
        elseif key == "right arm" then
            part = character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm")
        elseif key == "left legs" then
            part = character:FindFirstChild("LeftUpperLeg") or character:FindFirstChild("Left Leg")
        elseif key == "right legs" then
            part = character:FindFirstChild("RightUpperLeg") or character:FindFirstChild("Right Leg")
        end

        if not (part and part:IsA("BasePart")) then
            part = character:FindFirstChild("UpperTorso")
                or character:FindFirstChild("Torso")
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

    local function isPlayerOnlyObstacle(hitPart)
        local bc = getSharedLogic("BulletClearance", function(m)
            return type(m.isPlayerOnlyPart) == "function"
        end)
        if bc then
            local ok, res = pcall(bc.isPlayerOnlyPart, hitPart)
            if ok then
                return res == true
            end
        end

        local okTag1, hasClip = pcall(function()
            return CollectionService:HasTag(hitPart, "PlayerClip") or CollectionService:HasTag(hitPart, "StairRamp")
        end)
        if okTag1 and hasClip then
            return true
        end
        if hitPart:GetAttribute("PlayerClip") == true or hitPart:GetAttribute("IgnoreBullets") == true then
            return true
        end
        if hitPart.CollisionGroup == "PlayerClip" then
            return true
        end
        local parent = hitPart.Parent
        while parent do
            if parent.Name == "Map" then
                return false
            end
            if PLAYER_CLIP_FOLDERS[parent.Name] then
                return true
            end
            parent = parent.Parent
        end
        return false
    end

    local function shouldPassThroughObstacle(hitPart, hitPos, hitNormal, dir, remainingDist, ignoreList)
        if not (hitPart and hitPart:IsA("BasePart")) or hitPart:IsA("Terrain") then
            return false
        end
        if isPlayerOnlyObstacle(hitPart) then
            return true
        end

        local bc = getSharedLogic("BulletClearance", function(m)
            return type(m.isInvisibleMapCollision) == "function" and type(m.overhangProbe) == "function"
        end)
        if bc then
            local okInv, isInv = pcall(bc.isInvisibleMapCollision, hitPart)
            if okInv and isInv then
                local probeDist = math.min(remainingDist, bc.PROBE_MAX_DISTANCE or 6) + (bc.PROBE_BACK_OFFSET or 0.2)
                local okProbe, canProbe, probePos = pcall(bc.overhangProbe, hitPart.CFrame, hitPart.Size, hitPos, hitNormal)
                if okProbe and canProbe and probePos then
                    local probeParams = RaycastParams.new()
                    probeParams.FilterType = Enum.RaycastFilterType.Exclude
                    probeParams.IgnoreWater = true
                    pcall(function()
                        probeParams.RespectCanCollide = true
                    end)
                    local probeIgnore = table.clone(ignoreList)
                    table.insert(probeIgnore, hitPart)
                    probeParams.FilterDescendantsInstances = probeIgnore
                    local probeResult = Workspace:Raycast(probePos - dir * (bc.PROBE_BACK_OFFSET or 0.2), dir * probeDist, probeParams)
                    if not probeResult or isPlayerOnlyObstacle(probeResult.Instance) then
                        return true
                    end
                end
            end
        end

        local hitChar = findCharacterModel(hitPart)
        if hitChar then
            local hitHumanoid = hitChar:FindFirstChildOfClass("Humanoid")
            if not hitHumanoid or hitHumanoid.Health <= 0 then
                return true
            end
            if hitPart.Name == "HumanoidRootPart" or hitPart.Transparency >= 0.99 then
                return true
            end
        end

        return false
    end

    local function hasClearLineOfSight(origin, targetPos, targetCharacter, baseIgnoreList)
        local delta = targetPos - origin
        local totalDist = delta.Magnitude
        if totalDist <= 0.5 then
            return true
        end
        local dir = delta / totalDist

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
            local remaining = math.max(0, totalDist - result.Distance)
            if shouldPassThroughObstacle(hitPart, result.Position, result.Normal, dir, remaining, ignoreList) then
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
        end

        return hasClearLineOfSight(camPos, targetPos, targetCharacter, baseIgnore)
    end

    local function getAimCameraFrame(camController, camera)
        if camController and type(camController.aimCFrame) == "function" then
            local ok, aimCF = pcall(camController.aimCFrame)
            if ok and typeof(aimCF) == "CFrame" then
                return aimCF
            end
        end
        return camera.CFrame
    end

    -- Exact inverse of Weapon.lua + ShotDirection.compute deterministic recoil offset
    local function computeRecoilCompensatedDir(desiredDir)
        if not aimbotRecoilComp then
            return desiredDir
        end

        local weaponCtrl = getClientController("Weapon", function(m)
            return type(m.state) == "function" and type(m.wielded) == "function"
        end)
        local recoilMod = getSharedLogic("Recoil", function(m)
            return type(m.offset) == "function"
        end)
        local stabilityMod = getSharedLogic("Stability", function(m)
            return type(m.at) == "function"
        end)

        if not (weaponCtrl and recoilMod and stabilityMod) then
            return desiredDir
        end

        local okWeapon, weapon = pcall(weaponCtrl.wielded)
        if not (okWeapon and type(weapon) == "table" and weapon.recoil ~= nil) then
            return desiredDir
        end

        local okState, state = pcall(weaponCtrl.state)
        if not (okState and type(state) == "table" and type(state.stability) == "table") then
            return desiredDir
        end

        local serverNow = Workspace:GetServerTimeNow()
        local okStab, stab = pcall(stabilityMod.at, state.stability, serverNow)
        if not (okStab and type(stab) == "number" and stab > 1e-4) then
            return desiredDir
        end

        local burstStart = state.stability.burstStart or 0
        local seed = state.seed or 0
        local okOff, recoilPitchDeg, recoilYawDeg = pcall(recoilMod.offset, weapon.recoil, stab, seed, burstStart)
        if not (okOff and type(recoilPitchDeg) == "number" and type(recoilYawDeg) == "number") then
            return desiredDir
        end

        if math.abs(recoilPitchDeg) < 1e-4 and math.abs(recoilYawDeg) < 1e-4 then
            return desiredDir
        end

        local rCF = CFrame.Angles(0, math.rad(-recoilYawDeg), 0) * CFrame.Angles(math.rad(recoilPitchDeg), 0, 0)
        local wantPitch, wantYaw = CFrame.lookAt(Vector3.zero, desiredDir):ToOrientation()
        local compDir = desiredDir

        for _ = 1, 3 do
            local actualDir = (CFrame.lookAt(Vector3.zero, compDir) * rCF).LookVector
            local actualPitch, actualYaw = CFrame.lookAt(Vector3.zero, actualDir):ToOrientation()
            local curPitch, curYaw = CFrame.lookAt(Vector3.zero, compDir):ToOrientation()
            local nextPitch = math.clamp(curPitch + (wantPitch - actualPitch), -MAX_PITCH_RAD, MAX_PITCH_RAD)
            local nextYaw = curYaw + wrapAngle(wantYaw - actualYaw)
            compDir = CFrame.fromOrientation(nextPitch, nextYaw, 0).LookVector
        end

        return compDir
    end

    local function collectEnemyCandidates(localCharacter, serverNow, spectateTarget)
        local list = {}
        local seen = {}

        local function tryAdd(model)
            if model and model:IsA("Model") and not seen[model] then
                seen[model] = true
                if isValidEnemyCharacter(localCharacter, model, serverNow, spectateTarget) then
                    table.insert(list, model)
                end
            end
        end

        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                tryAdd(player.Character)
            end
        end

        local dummies = Workspace:FindFirstChild("Dummies")
        if dummies then
            for _, child in ipairs(dummies:GetChildren()) do
                tryAdd(child)
            end
        end

        local training = Workspace:FindFirstChild("BasicTraining")
        local bots = training and training:FindFirstChild("Bots")
        if bots then
            for _, child in ipairs(bots:GetChildren()) do
                tryAdd(child)
            end
        end

        return list
    end

    local function getEnemyHealth(model)
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        return humanoid and humanoid.Health or math.huge
    end

    local function scoreEnemyCandidate(enemyModel, screenDist, worldDist)
        local mode = string.lower(tostring(aimbotTargetPriority or "crosshair"))

        if mode == "nearby" then
            return 0, worldDist, screenDist
        elseif mode == "lowest hp" then
            return 0, getEnemyHealth(enemyModel), screenDist
        elseif mode == "players first" then
            local isRealPlayer = Players:GetPlayerFromCharacter(enemyModel) ~= nil
            return isRealPlayer and 0 or 1, screenDist, worldDist
        end

        return 0, screenDist, worldDist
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

    local function resolveBestEnemyTarget(camera, localCharacter, camPos, serverNow, spectateTarget)
        local viewportSize = camera.ViewportSize
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        local isNearestMode = string.lower(tostring(aimbotTargetPart or "head")) == "nearest"

        local function rawScreenDist(pos)
            return getScreenDistanceInFov(camera, pos, centerX, centerY, math.huge)
        end

        if lockedTargetModel and isValidEnemyCharacter(localCharacter, lockedTargetModel, serverNow, spectateTarget) then
            local lockedPos = nil
            local alreadyCheckedVis = false
            if isNearestMode then
                local visFn = aimbotWallCheck and function(pos)
                    return isTargetVisible(camPos, pos, lockedTargetModel, localCharacter)
                end or nil
                lockedPos = aimHumanizer:resolveNearestZonePos(lockedTargetModel, getTargetPartPosition, rawScreenDist, true, visFn)
                alreadyCheckedVis = aimbotWallCheck
            else
                lockedPos = getTargetPartPosition(lockedTargetModel, aimbotTargetPart)
            end
            if lockedPos then
                local dist = (lockedPos - camPos).Magnitude
                if dist > 0.8 and dist <= AIMBOT_MAX_DISTANCE then
                    local screenDist = getScreenDistanceInFov(camera, lockedPos, centerX, centerY, aimbotFovRadius)
                    if screenDist and (alreadyCheckedVis or not aimbotWallCheck or isTargetVisible(camPos, lockedPos, lockedTargetModel, localCharacter)) then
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

        for _, enemyModel in ipairs(collectEnemyCandidates(localCharacter, serverNow, spectateTarget)) do
            local targetPos = nil
            local pickedZone = nil
            local alreadyCheckedVis = false
            if isNearestMode then
                local visFn = aimbotWallCheck and function(pos)
                    return isTargetVisible(camPos, pos, enemyModel, localCharacter)
                end or nil
                targetPos, pickedZone = aimHumanizer:resolveNearestZonePos(enemyModel, getTargetPartPosition, rawScreenDist, false, visFn)
                alreadyCheckedVis = aimbotWallCheck
            else
                targetPos = getTargetPartPosition(enemyModel, aimbotTargetPart)
            end
            if targetPos then
                local dist = (targetPos - camPos).Magnitude
                if dist > 0.8 and dist <= AIMBOT_MAX_DISTANCE then
                    local screenDist = getScreenDistanceInFov(camera, targetPos, centerX, centerY, aimbotFovRadius)
                    if screenDist then
                        local bucket, primary, secondary = scoreEnemyCandidate(enemyModel, screenDist, dist)
                        if
                            isBetterCandidate(bucket, primary, secondary, bestBucket, bestPrimary, bestSecondary)
                            and (alreadyCheckedVis or not aimbotWallCheck or isTargetVisible(camPos, targetPos, enemyModel, localCharacter))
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

    local function isTriggerActive()
        local mode = string.lower(tostring(aimbotTriggerMode or "hold rmb"))
        if mode == "always" then
            return true
        elseif mode == "hold lmb" then
            return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        elseif mode == "hold rmb or lmb" then
            return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
                or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        end
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
    end

    local function canRunAimbotNow(localCharacter, spectateCtrl)
        if not aimbotEnabled then
            return false
        end
        if not isTriggerActive() then
            return false
        end
        if UserInputService:GetFocusedTextBox() ~= nil then
            return false
        end
        if Workspace:GetAttribute("GameMode") == "Router" then
            return false
        end
        if LocalPlayer:GetAttribute("TacticalMenuOpen") == true or LocalPlayer:GetAttribute("ModObserver") == true then
            return false
        end
        local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local buyMenu = playerGui and playerGui:FindFirstChild("BuyMenu")
        if buyMenu and buyMenu.Enabled then
            return false
        end
        if UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
            return false
        end
        if not (localCharacter and localCharacter.Parent) then
            return false
        end
        local humanoid = localCharacter:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            return false
        end
        if spectateCtrl and type(spectateCtrl.isActive) == "function" then
            local okSpec, isSpec = pcall(spectateCtrl.isActive)
            if okSpec and isSpec then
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

        local localCharacter = LocalPlayer.Character
        local spectateCtrl = getClientController("Spectate", function(m)
            return type(m.isActive) == "function"
        end)
        if not canRunAimbotNow(localCharacter, spectateCtrl) then
            lockedTargetModel = nil
            aimHumanizer:reset(true)
            return
        end

        local camCtrl = getClientController("Camera", function(m)
            return type(m.aimCFrame) == "function"
        end)

        local spectateTarget = nil
        if spectateCtrl and type(spectateCtrl.target) == "function" then
            local okTarget, tgt = pcall(spectateCtrl.target)
            if okTarget then
                spectateTarget = tgt
            end
        end

        local aimCF = getAimCameraFrame(camCtrl, camera)
        local camPos = aimCF.Position
        local serverNow = Workspace:GetServerTimeNow()

        local targetModel, targetPos = resolveBestEnemyTarget(camera, localCharacter, camPos, serverNow, spectateTarget)
        if not (targetModel and targetPos) then
            return
        end

        local swayedTargetPos = aimHumanizer:applyMicroSway(camPos, targetPos)
        local directDiff = swayedTargetPos - camPos
        if directDiff.Magnitude < 0.01 then
            return
        end

        local desiredDir = computeRecoilCompensatedDir(directDiff.Unit)
        local steeredDir = aimHumanizer:steerDirection(aimCF.LookVector, desiredDir)
        if not steeredDir then
            return
        end

        local desiredPitch, desiredYaw = CFrame.lookAt(Vector3.zero, steeredDir):ToOrientation()

        -- Preserve Camera.lua's visual recoil offset (u17, u18) so Camera.aimCFrame()
        -- recovers (desiredPitch, desiredYaw) with zero error on FCWeapon's render step.
        local camCF = camera.CFrame
        local camPitch, camYaw = camCF:ToOrientation()
        local aimPitch, aimYaw = aimCF:ToOrientation()
        local kickPitch = camPitch - aimPitch
        local kickYaw = wrapAngle(aimYaw - camYaw)

        local appliedPitch = math.clamp(desiredPitch + kickPitch, -MAX_PITCH_RAD, MAX_PITCH_RAD)
        local appliedYaw = desiredYaw - kickYaw

        camera.CFrame = CFrame.new(camCF.Position) * CFrame.fromOrientation(appliedPitch, appliedYaw, 0)

        if not camCtrl then
            pendingFallbackTargetPos = camPos + steeredDir * directDiff.Magnitude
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
        -- FCCamera runs at Camera.Value + 1, FCWeapon runs at Camera.Value + 2.
        -- Binding Pre at Camera.Value + 1 runs right after FCCamera and before FCWeapon.
        RunService:BindToRenderStep(AIMBOT_PRE_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, stepAimbotPre)
        RunService:BindToRenderStep(AIMBOT_POST_STEP_NAME, Enum.RenderPriority.Camera.Value + 2, stepAimbotPost)
    end

    MainTab:CreateSection("Aimbot")

    local aimbotToggle
    local function formatAimbotSummary()
        return string.format(
            "%s · %s · Smooth %s · FOV %dpx",
            tostring(aimbotTargetPart),
            tostring(aimbotTriggerMode),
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
        Flag = "bedfights_aimbot_enabled",
        CurrentValue = false,
        Callback = function(enabled)
            aimbotEnabled = enabled == true
            updateFovCircleVisuals()
            if aimbotEnabled then
                startAimbotLoop()
                mountNotify({
                    Title = "Aimbot",
                    Content = "Enabled (" .. aimbotTriggerMode .. " to lock on " .. aimbotTargetPart .. " inside FOV)",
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

    local aimbotPanel = aimbotToggle and aimbotToggle.CreateConfigPanel and aimbotToggle:CreateConfigPanel({
        Title = "Aimbot Settings",
        Tooltip = "Configure Aimbot",
    }) or nil

    local targetingTarget = aimbotPanel and aimbotPanel:CreateGroup("Targeting") or MainTab
    local humanizerTarget = aimbotPanel and aimbotPanel:CreateGroup("Humanizer") or MainTab
    local fovTarget = aimbotPanel and aimbotPanel:CreateGroup("FOV") or MainTab

    targetingTarget:CreateDropdown({
        Name = "Aim Trigger",
        Flag = "bedfights_aimbot_trigger",
        Options = AIMBOT_TRIGGER_OPTIONS,
        CurrentOption = { aimbotTriggerMode },
        MultipleOptions = false,
        Callback = function(value)
            local picked = dropdownFirst(value)
            if type(picked) == "string" and #picked > 0 then
                aimbotTriggerMode = picked
                lockedTargetModel = nil
                refreshAimbotSummary()
            end
        end,
    })

    targetingTarget:CreateDropdown({
        Name = "Target",
        Flag = "bedfights_aimbot_target",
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
        Flag = "bedfights_aimbot_priority",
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

    targetingTarget:CreateToggle({
        Name = "Ignore Behind Objects",
        Flag = "bedfights_aimbot_wall_check",
        CurrentValue = aimbotWallCheck,
        Callback = function(enabled)
            aimbotWallCheck = enabled == true
            if aimbotWallCheck then
                lockedTargetModel = nil
            end
        end,
    })

    targetingTarget:CreateToggle({
        Name = "Recoil Compensation",
        Flag = "bedfights_aimbot_recoil_comp",
        CurrentValue = aimbotRecoilComp,
        Callback = function(enabled)
            aimbotRecoilComp = enabled == true
        end,
    })

    humanizerTarget:CreateSlider({
        Name = "Aim Smoothness",
        Flag = "bedfights_aimbot_smoothness",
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
        Flag = "bedfights_aimbot_max_turn_speed",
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
        Flag = "bedfights_aimbot_switch_delay",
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
        Flag = "bedfights_aimbot_micro_sway",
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
        Flag = "bedfights_aimbot_deadzone",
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
        Flag = "bedfights_aimbot_fov_radius",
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
        Flag = "bedfights_aimbot_fov_transparency",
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
        Flag = "bedfights_aimbot_fov_line_width",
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
createTeleportTab(Window, mountNotify, { flagsPrefix = "bedfights", tabIcon = "map-pin" })

-- */  Objects Tab  /* --
createObjectsTab(Window, mountNotify, {
    replicatedStorage = ReplicatedStorage,
    tabIcon = "boxes",
})

-- */  Recording Tab  /* --
createRecordingTab(Window, mountNotify, {
    gamePath = "sempatpanick/bedfights_fearless_contract",
    tabIcon = "video",
})

-- */  Config Tab  /* --
createConfigTab(Window, mountNotify, {
    configDir = "sempatpanick/bedfights_fearless_contract",
    rayfieldLibrary = SempatLibrary,
    tabIcon = "settings",
})
