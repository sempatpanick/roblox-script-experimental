--[[
  Map-wide Loot, Air Drop, Recall Tower & Vehicle ESP for Dropzone (KOBALT Match / Lobby).
  Loaded via functions/load_module.lua ("games/dropzone_esp").

  Tracks:
    - Level 3 Gear: Backpack3, Helmet3 (Altyn), Vest3 (Military)
    - Supply Weapons & Ghillie: AWM, Mk14, Groza, AUG, Ghillie
    - Rare Tactical Items: FlareGun, FieldUplink (portable teammate recall)
    - High-Tier Attachments & Meds: Scope8x/6x/4x, Suppressor_SR/AR/SMG, MedKit, Adrenaline
    - Air Drops: SupplyMarkers + SupplyMarker remote + physical Workspace.Crates SupplyCrate models
    - Recall Uplink Towers & Teammate Revive Chips: Workspace.Recall + RecallMarkers
    - Vehicles: Workspace.Vehicles (UAZ, Dacia, Buggy, Motorcycle, Boat) with Fuel & Occupied status

  Data sources combine live Dropzone client service tables (LootClientService / SupplyMarkers / RecallMarkers),
  RemoteEvent mirrors (LootSync / SupplyMarker / MatchReset), and Workspace fallbacks so items remain
  visible map-wide beyond Roblox's ~384 stud streaming radius.
]]

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

local LocalPlayer = Players.LocalPlayer
local protectGui = protectgui or (syn and syn.protect_gui) or function() end

local ESP_GUI_NAME = "SempatDropzoneLootEsp"
local HIGHLIGHT_NAME = "SempatDropzoneLootHighlight"
local ESP_MAX_MARKERS = 96
local MAX_MODEL_HIGHLIGHTS = 8
local SNAPSHOT_INTERVAL = 0.2
local ESP_STROKE_COLOR = Color3.fromRGB(15, 16, 22)

local COLOR_AIRDROP_DROPPING = Color3.fromRGB(255, 110, 48)
local COLOR_AIRDROP_LANDED = Color3.fromRGB(255, 200, 45)
local COLOR_AIRDROP_EMPTY = Color3.fromRGB(160, 165, 175)

local COLOR_TOWER_INCOMING = Color3.fromRGB(224, 242, 255)
local COLOR_TOWER_ONLINE = Color3.fromRGB(56, 165, 255)
local COLOR_TOWER_INUSE = Color3.fromRGB(255, 52, 52)
local COLOR_TOWER_COOLDOWN = Color3.fromRGB(255, 205, 55)
local COLOR_TOWER_OFFLINE = Color3.fromRGB(130, 136, 148)
local COLOR_REVIVE_CHIP = Color3.fromRGB(45, 232, 185)

local COLOR_VEHICLE_FREE = Color3.fromRGB(72, 215, 255)
local COLOR_VEHICLE_OCCUPIED = Color3.fromRGB(255, 145, 52)
local COLOR_VEHICLE_BURNING = Color3.fromRGB(255, 68, 68)

local VEHICLE_DISPLAY_NAMES = {
	UAZ = "UAZ",
	Dacia = "Dacia 1300",
	Buggy = "Buggy",
	Motorcycle = "Motorcycle",
	Boat = "PG-117 Boat",
}

local TRACKED_LOOT = {
	Backpack3 = {
		configKey = "backpack3",
		label = "Backpack Lv3",
		color = Color3.fromRGB(56, 189, 248),
		priority = 2,
		dotSize = 9,
	},
	Helmet3 = {
		configKey = "helmet3",
		label = "Helmet Lv3",
		color = Color3.fromRGB(192, 132, 252),
		priority = 2,
		dotSize = 9,
	},
	Vest3 = {
		configKey = "vest3",
		label = "Vest Lv3",
		color = Color3.fromRGB(250, 204, 21),
		priority = 2,
		dotSize = 9,
	},
	FlareGun = {
		configKey = "flareGun",
		label = "★ Flare Gun",
		color = Color3.fromRGB(255, 72, 66),
		priority = 4,
		dotSize = 11,
	},
	FieldUplink = {
		configKey = "fieldUplink",
		label = "★ Field Uplink",
		color = Color3.fromRGB(34, 211, 238),
		priority = 4,
		dotSize = 11,
	},
	AWM = {
		configKey = "supplyWeapons",
		label = "★ AWM",
		color = Color3.fromRGB(255, 159, 67),
		priority = 3,
		dotSize = 11,
	},
	Mk14 = {
		configKey = "supplyWeapons",
		label = "★ Mk14 EBR",
		color = Color3.fromRGB(255, 159, 67),
		priority = 3,
		dotSize = 10,
	},
	Groza = {
		configKey = "supplyWeapons",
		label = "★ Groza",
		color = Color3.fromRGB(255, 159, 67),
		priority = 3,
		dotSize = 10,
	},
	AUG = {
		configKey = "supplyWeapons",
		label = "★ AUG A3",
		color = Color3.fromRGB(255, 159, 67),
		priority = 3,
		dotSize = 10,
	},
	Ghillie = {
		configKey = "supplyWeapons",
		label = "★ Ghillie Suit",
		color = Color3.fromRGB(74, 222, 128),
		priority = 3,
		dotSize = 10,
	},
	Scope8x = {
		configKey = "scopes",
		label = "8x Scope",
		color = Color3.fromRGB(45, 212, 191),
		priority = 2,
		dotSize = 9,
	},
	Scope6x = {
		configKey = "scopes",
		label = "6x Scope",
		color = Color3.fromRGB(45, 212, 191),
		priority = 2,
		dotSize = 8,
	},
	Scope4x = {
		configKey = "scopes",
		label = "4x Scope",
		color = Color3.fromRGB(96, 165, 250),
		priority = 1,
		dotSize = 8,
	},
	Suppressor_SR = {
		configKey = "suppressors",
		label = "SR Suppressor",
		color = Color3.fromRGB(129, 140, 248),
		priority = 2,
		dotSize = 8,
	},
	Suppressor_AR = {
		configKey = "suppressors",
		label = "AR Suppressor",
		color = Color3.fromRGB(129, 140, 248),
		priority = 2,
		dotSize = 8,
	},
	Suppressor_SMG = {
		configKey = "suppressors",
		label = "SMG Suppressor",
		color = Color3.fromRGB(129, 140, 248),
		priority = 1,
		dotSize = 8,
	},
	MedKit = {
		configKey = "meds",
		label = "Med Kit",
		color = Color3.fromRGB(74, 222, 128),
		priority = 2,
		dotSize = 8,
	},
	Adrenaline = {
		configKey = "meds",
		label = "Adrenaline",
		color = Color3.fromRGB(163, 230, 53),
		priority = 2,
		dotSize = 8,
	},
}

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

local function looksLikeLootMap(tbl)
	if type(tbl) ~= "table" then
		return false
	end
	local checked = 0
	local matches = 0
	for k, v in pairs(tbl) do
		checked = checked + 1
		if type(k) == "number"
			and type(v) == "table"
			and v.uid == k
			and type(v.bucket) == "number"
			and type(v.itemId) == "string"
			and typeof(v.pos) == "Vector3"
		then
			matches = matches + 1
		else
			return false
		end
		if checked >= 8 then
			break
		end
	end
	return matches > 0
end

local function countTableEntries(tbl)
	local n = 0
	for _ in pairs(tbl) do
		n = n + 1
	end
	return n
end

local function findLootMapInUpvalues(fn, maxDepth, visited, fallbackOut)
	if type(fn) ~= "function" or maxDepth <= 0 then
		return nil
	end
	local getupvaluesFn = (debug and debug.getupvalues) or getupvalues
	if type(getupvaluesFn) ~= "function" then
		return nil
	end
	visited = visited or {}
	if visited[fn] then
		return nil
	end
	visited[fn] = true

	local ok, ups = pcall(getupvaluesFn, fn)
	if not ok or type(ups) ~= "table" then
		return nil
	end

	local tableCount = 0
	local singleTable = nil
	for _, val in pairs(ups) do
		if type(val) == "table" then
			tableCount = tableCount + 1
			singleTable = val
			if looksLikeLootMap(val) then
				return val
			end
		elseif type(val) == "function" and maxDepth > 1 then
			local found = findLootMapInUpvalues(val, maxDepth - 1, visited, nil)
			if found then
				return found
			end
		end
	end

	if fallbackOut and not fallbackOut.tbl and tableCount == 1 and type(singleTable) == "table" then
		fallbackOut.tbl = singleTable
	end

	return nil
end

local function looksLikeSupplyMap(tbl)
	if type(tbl) ~= "table" then
		return false
	end
	local checked = 0
	local matches = 0
	for k, v in pairs(tbl) do
		checked = checked + 1
		if type(k) == "number"
			and type(v) == "table"
			and v.id == k
			and typeof(v.pos) == "Vector3"
			and type(v.landed) == "boolean"
		then
			matches = matches + 1
		else
			return false
		end
		if checked >= 8 then
			break
		end
	end
	return matches > 0
end

local function findSupplyMapInUpvalues(fn, maxDepth, visited)
	if type(fn) ~= "function" or maxDepth <= 0 then
		return nil
	end
	local getupvaluesFn = (debug and debug.getupvalues) or getupvalues
	if type(getupvaluesFn) ~= "function" then
		return nil
	end
	visited = visited or {}
	if visited[fn] then
		return nil
	end
	visited[fn] = true

	local ok, ups = pcall(getupvaluesFn, fn)
	if not ok or type(ups) ~= "table" then
		return nil
	end
	for _, val in pairs(ups) do
		if type(val) == "table" and looksLikeSupplyMap(val) then
			return val
		elseif type(val) == "function" and maxDepth > 1 then
			local found = findSupplyMapInUpvalues(val, maxDepth - 1, visited)
			if found then
				return found
			end
		end
	end
	return nil
end

local function isSupplyCrateModel(inst)
	if not (inst and inst:IsA("Model") and inst.Parent) then
		return false
	end
	if inst.Name == "SupplyCrate" then
		return true
	end
	if inst:GetAttribute("Kind") == "SupplyCrate" or inst:GetAttribute("SupplyDrop") == true then
		return true
	end
	if inst.Name ~= "GearCrate" and inst:FindFirstChild("Beacon") and inst:FindFirstChild("Body") then
		return true
	end
	return false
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
	local root = model.PrimaryPart
		or model:FindFirstChild("Root")
		or model:FindFirstChild("PickBox")
		or model:FindFirstChildWhichIsA("BasePart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function createController(config)
	config = config or {}

	local ctrl = {
		config = config,
	}

	local liveLootTable = nil
	local lastLootProbe = 0
	local mirrorLoot = {}
	local lootRemoteConn = nil

	local supplyMarkersMod = nil
	local lastSupplyModProbe = 0
	local liveSupplyTable = nil
	local lastSupplyTableProbe = 0
	local supplyChangedConn = nil
	local mirrorSupplyDrops = {}
	local supplyRemoteConn = nil
	local matchResetConn = nil

	local recallMarkersMod = nil
	local lastRecallModProbe = 0
	local recallChangedConn = nil

	local cachedItems = {}
	local cachedAt = 0

	local espGui = nil
	local espConn = nil
	local espMarkers = {}
	local modelHighlights = {}

	local function anyLootEnabled()
		if config.lootEnabled == false then
			return false
		end
		return config.backpack3 == true
			or config.helmet3 == true
			or config.vest3 == true
			or config.flareGun == true
			or config.fieldUplink == true
			or config.supplyWeapons == true
			or config.scopes == true
			or config.suppressors == true
			or config.meds == true
	end

	local function anyEspEnabled()
		return anyLootEnabled()
			or config.airDrop == true
			or config.recallTowers == true
			or config.vehicles == true
	end

	local function isLootItemEnabled(itemId)
		if config.lootEnabled == false then
			return false
		end
		local spec = TRACKED_LOOT[itemId]
		if not spec then
			return false
		end
		return config[spec.configKey] == true
	end

	local function ensureRemoteListeners()
		if not lootRemoteConn then
			local lootRemote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "LootSync" })
			if lootRemote and lootRemote:IsA("RemoteEvent") then
				lootRemoteConn = lootRemote.OnClientEvent:Connect(function(payload)
					if type(payload) ~= "table" then
						return
					end
					if payload.clear then
						table.clear(mirrorLoot)
						cachedAt = 0
					end
					if type(payload.add) == "table" then
						for _, entry in ipairs(payload.add) do
							if type(entry) == "table"
								and type(entry.uid) == "number"
								and type(entry.itemId) == "string"
								and typeof(entry.pos) == "Vector3"
								and TRACKED_LOOT[entry.itemId]
							then
								mirrorLoot[entry.uid] = {
									uid = entry.uid,
									itemId = entry.itemId,
									pos = entry.pos,
								}
								cachedAt = 0
							end
						end
					end
					if type(payload.remove) == "table" then
						for _, uid in ipairs(payload.remove) do
							if mirrorLoot[uid] ~= nil then
								mirrorLoot[uid] = nil
								cachedAt = 0
							end
						end
					end
				end)
			end
		end

		if not supplyRemoteConn then
			local supplyRemote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "SupplyMarker" })
			if supplyRemote and supplyRemote:IsA("RemoteEvent") then
				supplyRemoteConn = supplyRemote.OnClientEvent:Connect(function(msg)
					if type(msg) ~= "table" then
						return
					end
					local op = msg.op
					if op == "add" or op == "land" then
						local id = tonumber(msg.id)
						if id and typeof(msg.pos) == "Vector3" then
							local rec = mirrorSupplyDrops[id]
							if not rec then
								rec = { id = id, landed = false }
								mirrorSupplyDrops[id] = rec
							end
							rec.pos = msg.pos
							if op == "land" then
								rec.landed = true
							end
							cachedAt = 0
						end
					elseif op == "gone" then
						local id = tonumber(msg.id)
						if id and mirrorSupplyDrops[id] then
							mirrorSupplyDrops[id] = nil
							cachedAt = 0
						end
					elseif op == "reset" then
						table.clear(mirrorSupplyDrops)
						cachedAt = 0
					elseif op == "sync" and type(msg.list) == "table" then
						table.clear(mirrorSupplyDrops)
						for _, entry in ipairs(msg.list) do
							if type(entry) == "table" then
								local id = tonumber(entry.id)
								if id and typeof(entry.pos) == "Vector3" then
									mirrorSupplyDrops[id] = {
										id = id,
										pos = entry.pos,
										landed = entry.landed == true,
									}
								end
							end
						end
						cachedAt = 0
					end
				end)
			end
		end

		if not matchResetConn then
			local resetRemote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "MatchReset" })
			if resetRemote and resetRemote:IsA("RemoteEvent") then
				matchResetConn = resetRemote.OnClientEvent:Connect(function()
					table.clear(mirrorLoot)
					table.clear(mirrorSupplyDrops)
					cachedAt = 0
				end)
			end
		end
	end

	local function probeLiveLootTable(force)
		if type(liveLootTable) == "table" and looksLikeLootMap(liveLootTable) then
			return liveLootTable
		end
		local now = os.clock()
		if not force and (now - lastLootProbe) < 2 then
			return type(liveLootTable) == "table" and liveLootTable or nil
		end
		lastLootProbe = now

		local fallback = { tbl = type(liveLootTable) == "table" and liveLootTable or nil }

		local lootRemote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "LootSync" })
		if lootRemote and lootRemote:IsA("RemoteEvent") and type(getconnections) == "function" then
			local okConns, conns = pcall(getconnections, lootRemote.OnClientEvent)
			if okConns and type(conns) == "table" then
				for _, conn in ipairs(conns) do
					local fn = conn and (conn.Function or conn.Func)
					local found = findLootMapInUpvalues(fn, 4, nil, nil)
					if found then
						liveLootTable = found
						return liveLootTable
					end
				end
			end
		end

		if type(getconnections) == "function" then
			local okHb, hbConns = pcall(getconnections, RunService.Heartbeat)
			if okHb and type(hbConns) == "table" then
				for _, conn in ipairs(hbConns) do
					local fn = conn and (conn.Function or conn.Func)
					local found = findLootMapInUpvalues(fn, 4, nil, nil)
					if found then
						liveLootTable = found
						return liveLootTable
					end
				end
			end
		end

		if type(getgc) == "function" then
			local okGc, gcList = pcall(getgc, true)
			if okGc and type(gcList) == "table" then
				local bestTbl = nil
				local bestCount = 0
				for _, obj in ipairs(gcList) do
					if obj ~= mirrorLoot and looksLikeLootMap(obj) then
						local cnt = countTableEntries(obj)
						if cnt > bestCount then
							bestCount = cnt
							bestTbl = obj
						end
					end
				end
				if bestTbl then
					liveLootTable = bestTbl
					return liveLootTable
				end
			end
		end

		local lootSvcScript = resolveRelocatedPath({
			"Systems", "Gameplay", "LootSystem", "SystemPackage", "LootClientService",
		})
		if lootSvcScript and lootSvcScript:IsA("ModuleScript") then
			local okSvc, svc = pcall(require, lootSvcScript)
			if okSvc and type(svc) == "table" then
				if type(svc.getEntry) == "function" then
					local found = findLootMapInUpvalues(svc.getEntry, 1, nil, fallback)
					if found then
						liveLootTable = found
						return liveLootTable
					end
				end
				for _, fn in pairs(svc) do
					if type(fn) == "function" then
						local found = findLootMapInUpvalues(fn, 3, nil, nil)
						if found then
							liveLootTable = found
							return liveLootTable
						end
					end
				end
			end
		end

		if fallback.tbl then
			liveLootTable = fallback.tbl
			return liveLootTable
		end

		return nil
	end

	local function probeLiveSupplyTable(force)
		if type(liveSupplyTable) == "table" and looksLikeSupplyMap(liveSupplyTable) then
			return liveSupplyTable
		end
		local now = os.clock()
		if not force and (now - lastSupplyTableProbe) < 2 then
			return type(liveSupplyTable) == "table" and liveSupplyTable or nil
		end
		lastSupplyTableProbe = now

		local supplyRemote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "SupplyMarker" })
		if supplyRemote and supplyRemote:IsA("RemoteEvent") and type(getconnections) == "function" then
			local okConns, conns = pcall(getconnections, supplyRemote.OnClientEvent)
			if okConns and type(conns) == "table" then
				for _, conn in ipairs(conns) do
					local fn = conn and (conn.Function or conn.Func)
					local found = findSupplyMapInUpvalues(fn, 4, nil)
					if found then
						liveSupplyTable = found
						return liveSupplyTable
					end
				end
			end
		end

		return nil
	end

	local function resolveSupplyMarkersMod(force)
		if supplyMarkersMod ~= nil then
			return supplyMarkersMod or nil
		end
		local now = os.clock()
		if not force and (now - lastSupplyModProbe) < 2 then
			return nil
		end
		lastSupplyModProbe = now

		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "SupplyDropSystem", "SystemPackage", "SupplyMarkers",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local okMod, mod = pcall(require, modScript)
			if okMod and type(mod) == "table" and type(mod.list) == "function" then
				supplyMarkersMod = mod
				if not supplyChangedConn and mod.Changed and type(mod.Changed.Connect) == "function" then
					pcall(function()
						supplyChangedConn = mod.Changed:Connect(function()
							cachedAt = 0
						end)
					end)
				end
				return mod
			end
		end

		return nil
	end

	local function resolveRecallMarkersMod(force)
		if recallMarkersMod ~= nil then
			return recallMarkersMod or nil
		end
		local now = os.clock()
		if not force and (now - lastRecallModProbe) < 2 then
			return nil
		end
		lastRecallModProbe = now

		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "RecallSystem", "SystemPackage", "RecallMarkers",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local okMod, mod = pcall(require, modScript)
			if okMod and type(mod) == "table" and type(mod.towerList) == "function" then
				recallMarkersMod = mod
				if not recallChangedConn and mod.Changed and type(mod.Changed.Connect) == "function" then
					pcall(function()
						recallChangedConn = mod.Changed:Connect(function()
							cachedAt = 0
						end)
					end)
				end
				return mod
			end
		end

		return nil
	end

	local function collectLootItems(items, forceProbe)
		local seenUids = {}
		local seenModels = {}

		local liveTbl = probeLiveLootTable(forceProbe)
		if type(liveTbl) == "table" then
			for uid, entry in pairs(liveTbl) do
				if type(entry) == "table"
					and not entry.dead
					and type(entry.itemId) == "string"
					and typeof(entry.pos) == "Vector3"
					and isLootItemEnabled(entry.itemId)
				then
					local spec = TRACKED_LOOT[entry.itemId]
					local model = (typeof(entry.model) == "Instance" and entry.model.Parent) and entry.model or nil
					seenUids[uid] = true
					if model then
						seenModels[model] = true
					end
					table.insert(items, {
						kind = "loot",
						label = spec.label,
						color = spec.color,
						priority = spec.priority,
						dotSize = spec.dotSize,
						pos = entry.pos + Vector3.new(0, 0.75, 0),
						model = model,
						unlimitedRange = false,
					})
				end
			end
		end

		for uid, entry in pairs(mirrorLoot) do
			if not seenUids[uid]
				and type(entry) == "table"
				and type(entry.itemId) == "string"
				and typeof(entry.pos) == "Vector3"
				and isLootItemEnabled(entry.itemId)
			then
				local spec = TRACKED_LOOT[entry.itemId]
				seenUids[uid] = true
				table.insert(items, {
					kind = "loot",
					label = spec.label,
					color = spec.color,
					priority = spec.priority,
					dotSize = spec.dotSize,
					pos = entry.pos + Vector3.new(0, 0.75, 0),
					model = nil,
					unlimitedRange = false,
				})
			end
		end

		local lootFolder = Workspace:FindFirstChild("Loot")
		if lootFolder then
			for _, child in ipairs(lootFolder:GetChildren()) do
				if child:IsA("Model") and not seenModels[child] and isLootItemEnabled(child.Name) then
					local uid = child:GetAttribute("LootUid")
					if uid == nil or not seenUids[uid] then
						local pos = getModelPosition(child)
						if pos then
							local spec = TRACKED_LOOT[child.Name]
							if uid ~= nil then
								seenUids[uid] = true
							end
							seenModels[child] = true
							table.insert(items, {
								kind = "loot",
								label = spec.label,
								color = spec.color,
								priority = spec.priority,
								dotSize = spec.dotSize,
								pos = pos + Vector3.new(0, 0.75, 0),
								model = child,
								unlimitedRange = false,
							})
						end
					end
				end
			end
		end
	end

	local function collectAirDropItems(items, forceProbe)
		local markerDrops = {}
		local seenIds = {}

		local liveSupply = probeLiveSupplyTable(forceProbe)
		if type(liveSupply) == "table" then
			for id, entry in pairs(liveSupply) do
				if type(entry) == "table" and typeof(entry.pos) == "Vector3" then
					local keyId = entry.id or id
					if not seenIds[keyId] then
						seenIds[keyId] = true
						table.insert(markerDrops, {
							id = keyId,
							pos = entry.pos,
							landed = entry.landed == true,
							empty = false,
							model = nil,
						})
					end
				end
			end
		end

		local supplyMod = resolveSupplyMarkersMod(forceProbe)
		if supplyMod then
			local okList, list = pcall(supplyMod.list)
			if okList and type(list) == "table" then
				for id, entry in pairs(list) do
					if type(entry) == "table" and typeof(entry.pos) == "Vector3" then
						local keyId = entry.id or id
						if not seenIds[keyId] then
							seenIds[keyId] = true
							table.insert(markerDrops, {
								id = keyId,
								pos = entry.pos,
								landed = entry.landed == true,
								empty = false,
								model = nil,
							})
						end
					end
				end
			end
		end

		for id, entry in pairs(mirrorSupplyDrops) do
			if not seenIds[id] and type(entry) == "table" and typeof(entry.pos) == "Vector3" then
				seenIds[id] = true
				table.insert(markerDrops, {
					id = id,
					pos = entry.pos,
					landed = entry.landed == true,
					empty = false,
					model = nil,
				})
			end
		end

		local physicalCrates = {}
		local seenCrateModels = {}
		local cratesFolder = Workspace:FindFirstChild("Crates")
		if cratesFolder then
			for _, child in ipairs(cratesFolder:GetChildren()) do
				if isSupplyCrateModel(child) then
					seenCrateModels[child] = true
					table.insert(physicalCrates, child)
				end
			end
		end
		for _, child in ipairs(Workspace:GetChildren()) do
			if not seenCrateModels[child] and isSupplyCrateModel(child) then
				seenCrateModels[child] = true
				table.insert(physicalCrates, child)
			end
		end

		for _, crateModel in ipairs(physicalCrates) do
			local cratePos = getModelPosition(crateModel)
			if cratePos then
				local isEmpty = crateModel:GetAttribute("Empty") == true
				local matched = nil
				local bestHoriz = 24
				for _, drop in ipairs(markerDrops) do
					if not drop.model then
						local dx = cratePos.X - drop.pos.X
						local dz = cratePos.Z - drop.pos.Z
						local horiz = math.sqrt(dx * dx + dz * dz)
						if horiz <= bestHoriz then
							bestHoriz = horiz
							matched = drop
						end
					end
				end
				if matched then
					matched.pos = cratePos
					matched.model = crateModel
					matched.empty = isEmpty
				else
					table.insert(markerDrops, {
						id = nil,
						pos = cratePos,
						landed = true,
						empty = isEmpty,
						model = crateModel,
					})
				end
			end
		end

		for _, drop in ipairs(markerDrops) do
			local label, color
			if drop.empty then
				label = "Air Drop [Empty]"
				color = COLOR_AIRDROP_EMPTY
			elseif drop.landed then
				label = "★ Air Drop"
				color = COLOR_AIRDROP_LANDED
			else
				label = "▼ Air Drop [Dropping]"
				color = COLOR_AIRDROP_DROPPING
			end
			table.insert(items, {
				kind = "airdrop",
				label = label,
				color = color,
				priority = drop.empty and 1 or 5,
				dotSize = drop.empty and 9 or 12,
				pos = drop.pos + Vector3.new(0, 2.5, 0),
				model = drop.model,
				liveModelPos = drop.model ~= nil,
				yOffset = 2.5,
				unlimitedRange = true,
			})
		end
	end

	local function collectRecallItems(items, forceProbe)
		local serverNow = Workspace:GetServerTimeNow()
		local hideOffline = config.hideOfflineTowers ~= false
		local seenTowerModels = {}

		if config.recallTowers == true then
			local recallFolder = Workspace:FindFirstChild("Recall")
			if recallFolder then
				for _, child in ipairs(recallFolder:GetChildren()) do
					if child:IsA("Model") and child:GetAttribute("TowerId") ~= nil then
						seenTowerModels[child] = true
						local state = tostring(child:GetAttribute("State") or "Offline")
						if not (hideOffline and state == "Offline") then
							local pos = getModelPosition(child)
							local livePos = pos ~= nil
							if not pos then
								local lx = tonumber(child:GetAttribute("LandX"))
								local lz = tonumber(child:GetAttribute("LandZ"))
								if lx and lz then
									pos = Vector3.new(lx, 40, lz)
								end
							end
							if pos then
								local label, color, prio, dotSize
								if state == "InUse" then
									local user = child:GetAttribute("User")
									label = (type(user) == "string" and user ~= "")
										and ("⚠ UPLINK IN USE (" .. user .. ")")
										or "⚠ UPLINK IN USE"
									color = COLOR_TOWER_INUSE
									prio = 6
									dotSize = 13
								elseif state == "Incoming" then
									label = "▼ Uplink Tower [Dropping]"
									color = COLOR_TOWER_INCOMING
									prio = 4
									dotSize = 11
								elseif state == "Online" then
									label = "◈ Uplink Tower [Online]"
									color = COLOR_TOWER_ONLINE
									prio = 4
									dotSize = 10
								elseif state == "Cooldown" then
									local untilT = tonumber(child:GetAttribute("StateUntil")) or 0
									local rem = math.max(0, math.ceil(untilT - serverNow))
									label = rem > 0
										and string.format("◈ Uplink Tower [CD %ds]", rem)
										or "◈ Uplink Tower [Cooldown]"
									color = COLOR_TOWER_COOLDOWN
									prio = 2
									dotSize = 9
								else
									label = "◈ Uplink Tower [Offline]"
									color = COLOR_TOWER_OFFLINE
									prio = 1
									dotSize = 8
								end

								table.insert(items, {
									kind = "tower",
									label = label,
									color = color,
									priority = prio,
									dotSize = dotSize,
									pos = pos + Vector3.new(0, 6, 0),
									model = livePos and child or nil,
									liveModelPos = livePos,
									yOffset = 6,
									unlimitedRange = true,
								})
							end
						end
					end
				end
			end

			local recallMod = resolveRecallMarkersMod(forceProbe)
			if recallMod then
				local okT, towers = pcall(recallMod.towerList)
				if okT and type(towers) == "table" then
					for _, t in ipairs(towers) do
						if type(t) == "table" and not (t.model and seenTowerModels[t.model]) then
							local state = tostring(t.state or "Offline")
							if not (hideOffline and state == "Offline") and tonumber(t.x) and tonumber(t.z) then
								local color = state == "InUse" and COLOR_TOWER_INUSE
									or (state == "Online" and COLOR_TOWER_ONLINE
									or (state == "Incoming" and COLOR_TOWER_INCOMING
									or (state == "Cooldown" and COLOR_TOWER_COOLDOWN or COLOR_TOWER_OFFLINE)))
								local label = state == "InUse"
									and ("⚠ UPLINK IN USE" .. (t.user and (" (" .. t.user .. ")") or ""))
									or ("◈ Uplink Tower [" .. state .. "]")
								table.insert(items, {
									kind = "tower",
									label = label,
									color = color,
									priority = state == "InUse" and 6 or 3,
									dotSize = state == "InUse" and 13 or 10,
									pos = Vector3.new(t.x, 46, t.z),
									model = nil,
									unlimitedRange = true,
								})
							end
						end
					end
				end
			end
		end

		if config.reviveChips == true then
			local recallMod = resolveRecallMarkersMod(forceProbe)
			if recallMod and type(recallMod.tagList) == "function" then
				local okTags, tags = pcall(recallMod.tagList)
				if okTags and type(tags) == "table" then
					for _, tag in ipairs(tags) do
						if type(tag) == "table" and typeof(tag.pos) == "Vector3" then
							table.insert(items, {
								kind = "revive_chip",
								label = "♦ Revive Chip: " .. tostring(tag.name or "Teammate"),
								color = COLOR_REVIVE_CHIP,
								priority = 5,
								dotSize = 11,
								pos = tag.pos + Vector3.new(0, 1.5, 0),
								model = nil,
								unlimitedRange = true,
							})
						end
					end
				end
			end
		end
	end

	local function collectVehicleItems(items)
		local vehFolder = Workspace:FindFirstChild("Vehicles")
		if not vehFolder then
			return
		end
		local showStatus = config.vehicleShowStatus ~= false
		local vehMaxDist = tonumber(config.vehicleMaxDistance) or 1500
		local unlimitedVeh = vehMaxDist <= 0 or vehMaxDist >= 4000

		for _, child in ipairs(vehFolder:GetChildren()) do
			if child:IsA("Model") and child:GetAttribute("Destroyed") ~= true then
				local pos = getModelPosition(child)
				if pos then
					local kind = tostring(child:GetAttribute("Kind") or "")
					local name = child:GetAttribute("DisplayName")
					if type(name) ~= "string" or name == "" then
						name = VEHICLE_DISPLAY_NAMES[kind] or (kind ~= "" and kind or child.Name)
					end
					local occupied = child:GetAttribute("Occupied") == true
					local burning = child:GetAttribute("Burning") == true
					local color = burning and COLOR_VEHICLE_BURNING
						or (occupied and COLOR_VEHICLE_OCCUPIED or COLOR_VEHICLE_FREE)

					local label = name
					if showStatus then
						local suffix = {}
						if burning then
							table.insert(suffix, "BURNING")
						elseif occupied then
							table.insert(suffix, "OCCUPIED")
						end
						local fuel = tonumber(child:GetAttribute("Fuel"))
						local fuelMax = tonumber(child:GetAttribute("FuelMax")) or 100
						if fuel and fuelMax > 0 then
							table.insert(suffix, string.format("%d%% Fuel", math.clamp(math.floor((fuel / fuelMax) * 100 + 0.5), 0, 100)))
						end
						if #suffix > 0 then
							label = name .. " [" .. table.concat(suffix, " · ") .. "]"
						end
					end

					table.insert(items, {
						kind = "vehicle",
						label = label,
						color = color,
						priority = occupied and 4 or 2,
						dotSize = occupied and 11 or 9,
						pos = pos + Vector3.new(0, 3.2, 0),
						model = child,
						liveModelPos = true,
						yOffset = 3.2,
						unlimitedRange = unlimitedVeh,
						customMaxDist = vehMaxDist,
					})
				end
			end
		end
	end

	local function collectTrackedItems(forceProbe)
		ensureRemoteListeners()
		local items = {}

		if anyLootEnabled() then
			collectLootItems(items, forceProbe)
		end
		if config.airDrop == true then
			collectAirDropItems(items, forceProbe)
		end
		if config.recallTowers == true then
			collectRecallItems(items, forceProbe)
		end
		if config.vehicles == true then
			collectVehicleItems(items)
		end

		return items
	end

	local function clearModelHighlights()
		for model, h in pairs(modelHighlights) do
			if h then
				pcall(function()
					h:Destroy()
				end)
			end
			modelHighlights[model] = nil
		end
	end

	local function syncModelHighlights(visibleItems)
		if config.highlightModels ~= true then
			if next(modelHighlights) ~= nil then
				clearModelHighlights()
			end
			return
		end

		local desired = {}
		local count = 0
		for i = 1, #visibleItems do
			if count >= MAX_MODEL_HIGHLIGHTS then
				break
			end
			local item = visibleItems[i]
			local model = item.model
			if model and model.Parent and not desired[model] then
				desired[model] = item.color
				count = count + 1
			end
		end

		for model, h in pairs(modelHighlights) do
			if not desired[model] or not model.Parent or not (h and h.Parent) then
				if h then
					pcall(function()
						h:Destroy()
					end)
				end
				modelHighlights[model] = nil
			end
		end

		for model, color in pairs(desired) do
			local h = modelHighlights[model]
			if not (h and h.Parent) then
				h = Instance.new("Highlight")
				h.Name = HIGHLIGHT_NAME
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.65
				h.OutlineTransparency = 0
				h.Adornee = model
				h.Parent = model
				modelHighlights[model] = h
			end
			h.FillColor = color
			h.OutlineColor = color
			h.Adornee = model
			h.Enabled = true
		end
	end

	local function ensureEspGui()
		if espGui and espGui.Parent then
			return espGui
		end
		local parent = getOverlayGuiParent()
		if not parent then
			return nil
		end
		local stale = parent:FindFirstChild(ESP_GUI_NAME)
		if stale then
			pcall(function()
				stale:Destroy()
			end)
		end
		table.clear(espMarkers)

		local gui = Instance.new("ScreenGui")
		gui.Name = ESP_GUI_NAME
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 96
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Enabled = true
		pcall(protectGui, gui)
		gui.Parent = parent
		espGui = gui
		return gui
	end

	local function getOrCreateEspMarker(gui, index)
		local entry = espMarkers[index]
		if entry and entry.root and entry.root.Parent == gui then
			return entry
		end

		local root = Instance.new("Frame")
		root.Name = "LootEsp_" .. tostring(index)
		root.AnchorPoint = Vector2.new(0.5, 0.5)
		root.Size = UDim2.fromOffset(0, 0)
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Active = false
		root.Visible = false
		root.Parent = gui

		local dot = Instance.new("Frame")
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromOffset(0, 0)
		dot.Size = UDim2.fromOffset(9, 9)
		dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		dot.BorderSizePixel = 0
		dot.Active = false
		dot.Parent = root

		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = dot

		local dotStroke = Instance.new("UIStroke")
		dotStroke.Color = ESP_STROKE_COLOR
		dotStroke.Thickness = 1.5
		dotStroke.Transparency = 0.1
		dotStroke.Parent = dot

		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.fromOffset(0, -9)
		label.Size = UDim2.fromOffset(240, 18)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 12
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextStrokeColor3 = ESP_STROKE_COLOR
		label.TextStrokeTransparency = 0.2
		label.Text = ""
		label.Active = false
		label.Parent = root

		entry = {
			root = root,
			dot = dot,
			label = label,
		}
		espMarkers[index] = entry
		return entry
	end

	local function hideAllMarkers()
		for i = 1, #espMarkers do
			local entry = espMarkers[i]
			if entry and entry.root then
				entry.root.Visible = false
			end
		end
	end

	local function stepEsp()
		if not anyEspEnabled() then
			if espGui and espGui.Parent then
				espGui.Enabled = false
			end
			clearModelHighlights()
			return
		end

		local camera = Workspace.CurrentCamera
		if not camera then
			hideAllMarkers()
			return
		end

		local gui = ensureEspGui()
		if not gui then
			return
		end
		gui.Enabled = true

		local now = os.clock()
		if (now - cachedAt) >= SNAPSHOT_INTERVAL then
			cachedItems = collectTrackedItems(false)
			cachedAt = now
		end

		local vp = camera.ViewportSize
		local camPos = camera.CFrame.Position
		local showDist = config.showDistance ~= false
		local maxDist = tonumber(config.maxDistance) or 1500
		local unlimitedLoot = maxDist <= 0 or maxDist >= 4000

		local visible = {}
		for i = 1, #cachedItems do
			local item = cachedItems[i]
			local worldPos = item.pos
			if item.liveModelPos and item.model and item.model.Parent then
				local livePos = getModelPosition(item.model)
				if livePos then
					worldPos = livePos + Vector3.new(0, item.yOffset or 0, 0)
				end
			end

			local dist = (worldPos - camPos).Magnitude
			local itemLimit = item.customMaxDist or maxDist
			local inRange = item.unlimitedRange
				or (item.customMaxDist == nil and unlimitedLoot)
				or dist <= itemLimit

			if inRange then
				local sp = camera:WorldToViewportPoint(worldPos)
				if sp.Z > 0 and sp.X >= -60 and sp.X <= vp.X + 60 and sp.Y >= -60 and sp.Y <= vp.Y + 60 then
					table.insert(visible, {
						sx = sp.X,
						sy = sp.Y,
						dist = dist,
						label = item.label,
						color = item.color,
						priority = item.priority,
						dotSize = item.dotSize,
						model = item.model,
					})
				end
			end
		end

		if #visible > 1 and (#visible > ESP_MAX_MARKERS or config.highlightModels == true) then
			table.sort(visible, function(a, b)
				if a.priority ~= b.priority then
					return a.priority > b.priority
				end
				return a.dist < b.dist
			end)
		end

		syncModelHighlights(visible)

		local count = math.min(#visible, ESP_MAX_MARKERS)
		for i = 1, count do
			local item = visible[i]
			local entry = getOrCreateEspMarker(gui, i)
			local sz = item.dotSize or 9
			entry.root.Position = UDim2.fromOffset(item.sx, item.sy)
			entry.dot.Size = UDim2.fromOffset(sz, sz)
			entry.dot.BackgroundColor3 = item.color
			entry.label.TextColor3 = item.color
			entry.label.Position = UDim2.fromOffset(0, -(math.floor(sz / 2) + 4))
			entry.label.Text = showDist
				and string.format("%s [%d st]", item.label, math.floor(item.dist + 0.5))
				or item.label
			entry.root.Visible = true
		end

		for i = count + 1, #espMarkers do
			local entry = espMarkers[i]
			if entry and entry.root then
				entry.root.Visible = false
			end
		end
	end

	local function stopEspLoop()
		if espConn then
			espConn:Disconnect()
			espConn = nil
		end
		if espGui then
			pcall(function()
				espGui:Destroy()
			end)
			espGui = nil
		end
		table.clear(espMarkers)
		clearModelHighlights()
	end

	function ctrl.refresh()
		cachedAt = 0
		if anyEspEnabled() then
			pcall(stepEsp)
		end
	end

	function ctrl.sync()
		if anyEspEnabled() then
			ensureRemoteListeners()
			probeLiveLootTable(true)
			resolveSupplyMarkersMod(true)
			resolveRecallMarkersMod(true)
			cachedAt = 0
			if not espConn then
				espConn = RunService.RenderStepped:Connect(function()
					pcall(stepEsp)
				end)
			end
			pcall(stepEsp)
		else
			stopEspLoop()
		end
	end

	function ctrl.initListeners()
		ensureRemoteListeners()
		probeLiveLootTable(true)
		resolveSupplyMarkersMod(true)
		resolveRecallMarkersMod(true)
	end

	function ctrl.destroy()
		stopEspLoop()
		if lootRemoteConn then
			lootRemoteConn:Disconnect()
			lootRemoteConn = nil
		end
		if supplyRemoteConn then
			supplyRemoteConn:Disconnect()
			supplyRemoteConn = nil
		end
		if supplyChangedConn then
			supplyChangedConn:Disconnect()
			supplyChangedConn = nil
		end
		if recallChangedConn then
			recallChangedConn:Disconnect()
			recallChangedConn = nil
		end
		if matchResetConn then
			matchResetConn:Disconnect()
			matchResetConn = nil
		end
	end

	return ctrl
end

return {
	create = createController,
}
