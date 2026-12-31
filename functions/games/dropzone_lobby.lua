--[[
  Lobby, Auto-Claim & Quick Requeue Helpers for Dropzone (Lobby + Match places).
  Loaded via functions/load_module.lua ("games/dropzone_lobby").

  Supports:
    - Auto-Claim free Daily Rewards (DailyAction: Claim — never spends DZ/Robux)
    - Auto-Claim free Community group rewards (CommunityAction: Check/Claim)
    - Sync/clear unseen Season Pass / Quest / Rank notifications
    - Live Daily Streak & Quest Progress Summary (Daily/Weekly Quests, Season Level, DZ balance)
    - Auto Ready / Quick Requeue when in Lobby (LobbyClientService / LobbyAction)
    - Auto Exit to Lobby on Match End / Elimination (MatchResult / UI_Results -> ExitMatch)
    - Auto Deathmatch Rematch (DeathmatchResult -> DeathmatchAction Rematch)
    - Quick Lobby Game (Classic / Deathmatch), Mode, Perspective, Fill & Map switcher
]]

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

local LocalPlayer = Players.LocalPlayer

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

local function getRemote(name)
	local rem = resolveRelocatedPath({ "Utilities", "Net", "Remotes", name })
	if rem and rem:IsA("RemoteEvent") then
		return rem
	end
	return nil
end

local function fireRemote(name, payload)
	local rem = getRemote(name)
	if not rem then
		return false
	end
	local ok = pcall(function()
		if payload ~= nil then
			rem:FireServer(payload)
		else
			rem:FireServer()
		end
	end)
	return ok
end

local function createController(config, opts)
	config = config or {}
	opts = opts or {}
	local notifyFn = type(opts.notify) == "function" and opts.notify or function() end

	local ctrl = {
		config = config,
	}

	local lobbySvc = nil
	local lobbyProbed = false
	local dailyStateMod = nil
	local dailyStateProbed = false
	local rewardSvc = nil
	local rewardProbed = false

	local lastQuestState = nil
	local lastCommunityState = nil
	local lastSeasonState = nil
	local lastDailyState = nil
	local lastLobbyState = nil

	local conns = {}
	local listenersAttached = false
	local heartbeatConn = nil
	local lastTickAt = 0
	local lastClaimAt = 0
	local lastDailyClaimTryAt = 0
	local lobbyEnteredAt = nil
	local autoReadySentForSession = false
	local matchResultAt = nil
	local matchResultWasFinal = false
	local autoExitSent = false
	local dmResultAt = nil
	local autoDmRematchSent = false

	local function resolveLobbyService()
		if lobbyProbed then
			return lobbySvc
		end
		lobbyProbed = true
		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "LobbySystem", "SystemPackage", "LobbyClientService",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				lobbySvc = mod
			end
		end
		return lobbySvc
	end

	local function resolveDailyStateMod()
		if dailyStateProbed then
			return dailyStateMod
		end
		dailyStateProbed = true
		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "LobbySystem", "SystemPackage", "LobbyScreen", "DailyRewards", "State",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				dailyStateMod = mod
			end
		end
		return dailyStateMod
	end

	local function resolveRewardService()
		if rewardProbed then
			return rewardSvc
		end
		rewardProbed = true
		local modScript = resolveRelocatedPath({
			"Systems", "Progression", "RewardSystem", "SystemPackage", "RewardClientService",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" then
				rewardSvc = mod
			end
		end
		return rewardSvc
	end

	local function getDailyState()
		local mod = resolveDailyStateMod()
		if mod and type(mod.get) == "function" then
			local ok, st = pcall(mod.get)
			if ok and type(st) == "table" then
				lastDailyState = st
				return st
			end
		end
		return lastDailyState
	end

	local function isInLobbyNow()
		if Workspace:GetAttribute("PlaceRole") == "Match" then
			return false
		end
		local lSvc = resolveLobbyService()
		if lSvc and type(lSvc.isInLobby) == "function" then
			local ok, res = pcall(lSvc.isInLobby)
			if ok and type(res) == "boolean" then
				return res
			end
		end
		if LocalPlayer then
			if LocalPlayer:GetAttribute("InMatch") == true then
				return false
			end
			if LocalPlayer.Character == nil then
				return true
			end
		end
		return false
	end

	local function isLocalReadyInLobby()
		local state = lastLobbyState
		local lSvc = resolveLobbyService()
		if lSvc and type(lSvc.getState) == "function" then
			local ok, st = pcall(lSvc.getState)
			if ok and type(st) == "table" then
				state = st
			end
		end
		if type(state) ~= "table" then
			return false
		end
		if state.searching == true or state.queueing == true or state.inQueue == true then
			return true
		end
		if state.ready == true then
			return true
		end
		if type(state.members) == "table" and LocalPlayer then
			for _, m in ipairs(state.members) do
				if type(m) == "table" and (m.userId == LocalPlayer.UserId or m.id == LocalPlayer.UserId) then
					if m.ready == true then
						return true
					end
				end
			end
		end
		return false
	end

	local function isResultsGuiVisible()
		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return false
		end
		local results = pg:FindFirstChild("UI_Results")
		return results ~= nil and results:IsA("ScreenGui") and results.Enabled == true
	end

	-- ====================================================================
	--                  CLAIM / SYNC / QUEST SUMMARY
	-- ====================================================================
	local function tryClaimDailyReward(force)
		local daily = getDailyState()
		if type(daily) == "table" and daily.claimed == true then
			return false
		end
		local now = os.clock()
		if not force and (now - lastDailyClaimTryAt) < 10 then
			return false
		end
		lastDailyClaimTryAt = now

		local mod = resolveDailyStateMod()
		if mod and type(mod.ask) == "function" then
			local ok = pcall(mod.ask, "Claim")
			if ok then
				return true
			end
		end
		return fireRemote("DailyAction", { action = "Claim" })
	end

	function ctrl.claimAllNow(silent)
		local actionsRun = 0

		-- 1. Free Daily Reward claim (never spends DZ or Robux; never calls Restore)
		if config.claimDaily ~= false then
			if tryClaimDailyReward(true) then
				actionsRun = actionsRun + 1
			end
		end

		-- 2. Free Community group reward check & claim (never spends currency)
		if config.claimCommunity ~= false then
			if fireRemote("CommunityAction", { action = "Get" }) then
				actionsRun = actionsRun + 1
			end
			fireRemote("CommunityAction", { action = "Check" })
			if type(lastCommunityState) ~= "table" or lastCommunityState.claimed ~= true then
				if fireRemote("CommunityAction", { action = "Claim" }) then
					actionsRun = actionsRun + 1
				end
			end
		end

		-- 3. Sync Season Pass, Quests, and Rank state & clear unseen badges
		if config.syncPassRank ~= false then
			if fireRemote("SeasonAction", { action = "Get" }) then
				actionsRun = actionsRun + 1
			end
			fireRemote("SeasonAction", { action = "Seen" })
			if fireRemote("RankAction", { action = "Get" }) then
				actionsRun = actionsRun + 1
			end
		end

		if not silent then
			notifyFn({
				Title = "Dropzone Lobby",
				Content = string.format("Checked Daily/Community claims & synced quests/season/rank (%d actions)", actionsRun),
			})
		end
		return actionsRun
	end

	local function countQuestGroup(list)
		if type(list) ~= "table" then
			return 0, 0
		end
		local done, total = 0, 0
		for _, q in ipairs(list) do
			if type(q) == "table" then
				total = total + 1
				local progress = tonumber(q.progress or q.p or q.Progress or q.Current) or 0
				local target = tonumber(q.target or q.goal or q.Target or q.Max) or 1
				if q.done == true or q.Done == true or q.completed == true or progress >= target then
					done = done + 1
				end
			end
		end
		return done, total
	end

	function ctrl.showQuestSummary()
		fireRemote("SeasonAction", { action = "Get" })

		local lines = {}
		local daily = getDailyState()
		if type(daily) == "table" then
			local streak = tonumber(daily.streak) or 0
			local status = daily.claimed == true and "Claimed" or "Ready!"
			table.insert(lines, string.format("Streak: %dd (%s)", streak, status))
		end

		local dz = LocalPlayer and tonumber(LocalPlayer:GetAttribute("DZ"))
		if dz ~= nil then
			table.insert(lines, string.format("DZ: %d", math.floor(dz)))
		end

		if type(lastQuestState) == "table" then
			local dDone, dTot = countQuestGroup(lastQuestState.daily or lastQuestState.Daily)
			local wDone, wTot = countQuestGroup(lastQuestState.weekly or lastQuestState.Weekly)
			if dTot > 0 then
				table.insert(lines, string.format("Daily: %d/%d", dDone, dTot))
			end
			if wTot > 0 then
				table.insert(lines, string.format("Weekly: %d/%d", wDone, wTot))
			end
		end

		if type(lastSeasonState) == "table" and tonumber(lastSeasonState.level) then
			table.insert(lines, string.format("Season Lv.%d", math.floor(tonumber(lastSeasonState.level))))
		end

		notifyFn({
			Title = "Rewards & Quests",
			Content = #lines > 0 and table.concat(lines, " · ") or "Waiting for Lobby state sync (try again in Lobby)",
			Duration = 5,
		})
	end

	-- ====================================================================
	--                  LOBBY & MATCH FLOW ACTIONS
	-- ====================================================================
	function ctrl.readyNow()
		local lSvc = resolveLobbyService()
		if lSvc and type(lSvc.ready) == "function" then
			local ok = pcall(lSvc.ready)
			if ok then
				return true
			end
		end
		return fireRemote("LobbyAction", { action = "Ready" })
	end

	function ctrl.unreadyNow()
		local lSvc = resolveLobbyService()
		if lSvc and type(lSvc.unready) == "function" then
			local ok = pcall(lSvc.unready)
			if ok then
				return true
			end
		end
		return fireRemote("LobbyAction", { action = "Unready" })
	end

	function ctrl.exitMatchNow()
		local rSvc = resolveRewardService()
		if rSvc and type(rSvc.returnToLobby) == "function" then
			local ok = pcall(rSvc.returnToLobby, true)
			if ok then
				return true
			end
		end
		fireRemote("LobbyAction", { action = "StopSpectate" })
		return fireRemote("LobbyAction", { action = "ExitMatch" })
	end

	function ctrl.applyLobbyPrefs(mode, perspective, fill, mapName, gameType)
		local lSvc = resolveLobbyService()
		if type(gameType) == "string" and (gameType == "Classic" or gameType == "Deathmatch") then
			fireRemote("LobbyAction", { action = "SetGame", game = gameType })
		end
		if gameType == "Deathmatch" then
			return
		end
		if type(mode) == "string" and mode ~= "" then
			if lSvc and type(lSvc.setMode) == "function" then
				pcall(lSvc.setMode, mode)
			else
				fireRemote("LobbyAction", { action = "SetMode", mode = mode })
			end
		end
		if type(perspective) == "string" and perspective ~= "" then
			if lSvc and type(lSvc.setPerspective) == "function" then
				pcall(lSvc.setPerspective, perspective)
			else
				fireRemote("LobbyAction", { action = "SetPerspective", perspective = perspective })
			end
		end
		if type(fill) == "boolean" then
			if lSvc and type(lSvc.setFill) == "function" then
				pcall(lSvc.setFill, fill)
			else
				fireRemote("LobbyAction", { action = "SetFill", fill = fill })
			end
		end
		if type(mapName) == "string" and mapName ~= "" then
			if lSvc and type(lSvc.setMap) == "function" then
				pcall(lSvc.setMap, mapName)
			else
				fireRemote("LobbyAction", { action = "SetMap", map = mapName })
			end
		end
	end

	-- ====================================================================
	--                  LISTENERS & AUTOMATION LOOP
	-- ====================================================================
	local function ensureListeners()
		if listenersAttached then
			return
		end
		listenersAttached = true

		local dailyRem = getRemote("DailyState")
		if dailyRem then
			table.insert(conns, dailyRem.OnClientEvent:Connect(function(payload)
				if type(payload) == "table" then
					lastDailyState = payload
					if config.autoClaim == true and config.claimDaily ~= false and payload.claimed ~= true and isInLobbyNow() then
						tryClaimDailyReward(false)
					end
				end
			end))
		end

		local questRem = getRemote("QuestState")
		if questRem then
			table.insert(conns, questRem.OnClientEvent:Connect(function(payload)
				if type(payload) == "table" then
					lastQuestState = payload
				end
			end))
		end

		local commRem = getRemote("CommunityState")
		if commRem then
			table.insert(conns, commRem.OnClientEvent:Connect(function(payload)
				if type(payload) == "table" then
					lastCommunityState = payload
					if config.autoClaim == true and config.claimCommunity ~= false and payload.claimed ~= true and payload.eligible == true then
						fireRemote("CommunityAction", { action = "Claim" })
					end
				end
			end))
		end

		local seasonRem = getRemote("SeasonState")
		if seasonRem then
			table.insert(conns, seasonRem.OnClientEvent:Connect(function(payload)
				if type(payload) == "table" then
					lastSeasonState = payload
				end
			end))
		end

		local lobbyRem = getRemote("LobbyState")
		if lobbyRem then
			table.insert(conns, lobbyRem.OnClientEvent:Connect(function(payload)
				if type(payload) == "table" then
					lastLobbyState = payload
				end
			end))
		end

		local matchResultRem = getRemote("MatchResult")
		if matchResultRem then
			table.insert(conns, matchResultRem.OnClientEvent:Connect(function(payload)
				matchResultAt = os.clock()
				matchResultWasFinal = (type(payload) ~= "table") or (payload.final ~= false)
				autoExitSent = false
			end))
		end

		local dmResultRem = getRemote("DeathmatchResult")
		if dmResultRem then
			table.insert(conns, dmResultRem.OnClientEvent:Connect(function()
				dmResultAt = os.clock()
				autoDmRematchSent = false
			end))
		end

		local matchResetRem = getRemote("MatchReset")
		if matchResetRem then
			table.insert(conns, matchResetRem.OnClientEvent:Connect(function()
				matchResultAt = nil
				autoExitSent = false
				dmResultAt = nil
				autoDmRematchSent = false
			end))
		end
	end

	local function anyAutomationEnabled()
		return config.autoClaim == true
			or config.autoReady == true
			or config.autoExitMatch == true
			or config.autoDmRematch == true
	end

	local function stepAutomation()
		local now = os.clock()
		if (now - lastTickAt) < 0.5 then
			return
		end
		lastTickAt = now

		local inLobby = isInLobbyNow()

		-- 1. Periodic Auto-Claim & Quest/Pass Sync in Lobby
		if config.autoClaim == true and inLobby then
			if (now - lastClaimAt) >= 45 then
				lastClaimAt = now
				ctrl.claimAllNow(true)
			end
		end

		-- 2. Auto Ready / Quick Requeue in Lobby
		if config.autoReady == true then
			if inLobby then
				if not lobbyEnteredAt then
					lobbyEnteredAt = now
					autoReadySentForSession = false
				end
				if not autoReadySentForSession and not isLocalReadyInLobby() then
					local delaySec = math.clamp(tonumber(config.autoReadyDelay) or 3, 1, 20)
					if (now - lobbyEnteredAt) >= delaySec then
						autoReadySentForSession = true
						ctrl.readyNow()
						notifyFn({
							Title = "Quick Requeue",
							Content = "Auto-readied in Lobby",
							Duration = 3,
						})
					end
				end
			else
				lobbyEnteredAt = nil
				autoReadySentForSession = false
			end
		else
			lobbyEnteredAt = nil
			autoReadySentForSession = false
		end

		-- 3. Auto Exit Match to Lobby when Match Results appear
		if config.autoExitMatch == true and not inLobby then
			local resultsShown = isResultsGuiVisible()
			if resultsShown and not matchResultAt then
				matchResultAt = now
				matchResultWasFinal = true
				autoExitSent = false
			end

			if matchResultAt and not autoExitSent then
				local allowed = (config.autoExitOnlyOnFinal ~= true) or matchResultWasFinal
				local delaySec = math.clamp(tonumber(config.autoExitDelay) or 4, 1, 20)
				if allowed and (now - matchResultAt) >= delaySec then
					autoExitSent = true
					ctrl.exitMatchNow()
					notifyFn({
						Title = "Quick Requeue",
						Content = "Returning to Lobby...",
						Duration = 3,
					})
				end
			end
		end

		-- 4. Auto Rematch in Deathmatch
		if config.autoDmRematch == true and dmResultAt and not autoDmRematchSent then
			if (now - dmResultAt) >= 2.5 then
				autoDmRematchSent = true
				fireRemote("DeathmatchAction", { action = "Rematch", keep = true })
			end
		end
	end

	function ctrl.initListeners()
		ensureListeners()
	end

	function ctrl.sync()
		ensureListeners()
		if anyAutomationEnabled() then
			if config.autoClaim == true and isInLobbyNow() and (os.clock() - lastClaimAt) >= 10 then
				lastClaimAt = os.clock()
				task.defer(function()
					ctrl.claimAllNow(true)
				end)
			end
			if not heartbeatConn then
				heartbeatConn = RunService.Heartbeat:Connect(function()
					pcall(stepAutomation)
				end)
			end
		else
			if heartbeatConn then
				heartbeatConn:Disconnect()
				heartbeatConn = nil
			end
		end
	end

	function ctrl.destroy()
		if heartbeatConn then
			heartbeatConn:Disconnect()
			heartbeatConn = nil
		end
		for i = 1, #conns do
			pcall(conns[i].Disconnect, conns[i])
		end
		table.clear(conns)
		listenersAttached = false
	end

	return ctrl
end

return {
	create = createController,
}
