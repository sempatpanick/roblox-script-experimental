--[[
  Map-wide Loot & Air Drop ESP for Dropzone (KOBALT Match / place 116409709288055).
  Loaded via functions/load_module.lua ("games/dropzone_esp").

  Tracks:
    - Level 3 Gear: Backpack3, Helmet3 (Altyn), Vest3 (Military)
    - Flare Gun: FlareGun
    - Air Drops: SupplyMarkers + SupplyMarker remote + physical Workspace.Crates SupplyCrate models

  Data sources combine live Dropzone client service tables (LootClientService / SupplyMarkers),
  RemoteEvent mirrors (LootSync / SupplyMarker / MatchReset), and Workspace fallbacks so items
  remain visible map-wide beyond Roblox's ~384 stud loot model streaming radius.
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
local ESP_MAX_MARKERS = 80
local MAX_MODEL_HIGHLIGHTS = 8
local SNAPSHOT_INTERVAL = 0.2
local ESP_STROKE_COLOR = Color3.fromRGB(15, 16, 22)

local COLOR_AIRDROP_DROPPING = Color3.fromRGB(255, 110, 48)
local COLOR_AIRDROP_LANDED = Color3.fromRGB(255, 200, 45)
local COLOR_AIRDROP_EMPTY = Color3.fromRGB(160, 165, 175)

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
		priority = 3,
		dotSize = 11,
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

	local cachedItems = {}
	local cachedAt = 0

	local espGui = nil
	local espConn = nil
	local espMarkers = {}
	local modelHighlights = {}

	local function anyLootEnabled()
		return config.backpack3 == true
			or config.helmet3 == true
			or config.vest3 == true
			or config.flareGun == true
	end

	local function anyEspEnabled()
		return anyLootEnabled() or config.airDrop == true
	end

	local function isLootItemEnabled(itemId)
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

		-- 1. Live LootSync.OnClientEvent connection (always points to the running game's loot map).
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

		-- 2. Live RunService.Heartbeat connection (LootClientService wraps step in Profiled.wrap).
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

		-- 3. GC scan fallback: pick the largest table matching the master uid->entry loot dictionary.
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

		-- 4. ModuleScript require fallback (keep empty single-table fallback only if nothing populated exists yet).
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

	local function collectTrackedItems(forceProbe)
		ensureRemoteListeners()
		local items = {}

		if anyLootEnabled() then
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

		if config.airDrop == true then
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

			-- Scan physical SupplyCrate models in Workspace.Crates (and direct Workspace children while falling).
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
					priority = drop.empty and 1 or 4,
					dotSize = drop.empty and 9 or 12,
					pos = drop.pos + Vector3.new(0, 2.5, 0),
					model = drop.model,
					liveModelPos = drop.model ~= nil,
					yOffset = 2.5,
					unlimitedRange = true,
				})
			end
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
		label.Size = UDim2.fromOffset(220, 18)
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
			if item.unlimitedRange or unlimitedLoot or dist <= maxDist then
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
