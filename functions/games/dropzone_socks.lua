--[[
  Map-wide Socks ESP for Dropzone (KOBALT Match / place 116409709288055).
  Loaded via functions/load_module.lua ("games/dropzone_socks").

  Tracks all spawned socks across the entire map via ChristmasClientService's
  live SockField + ChristmasSocks.OnClientEvent (with Workspace.ChristmasSocks fallback)
  and renders pooled screen-space markers on RenderStepped.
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

local ESP_GUI_NAME = "SempatDropzoneSocksEsp"
local ESP_MAX_MARKERS = 80
local ESP_COLOR_NORMAL = Color3.fromRGB(255, 80, 90)
local ESP_COLOR_GOLDEN = Color3.fromRGB(255, 215, 70)
local ESP_STROKE_COLOR = Color3.fromRGB(15, 16, 22)

local RADAR_LAYER_NAME = "SempatDropzoneSocksRadarLayer"
local RADAR_COLOR_NORMAL = Color3.fromRGB(70, 235, 165)
local RADAR_COLOR_GOLDEN = Color3.fromRGB(255, 215, 65)
local RADAR_STROKE_NORMAL = Color3.fromRGB(0, 0, 0)
local RADAR_STROKE_GOLDEN = Color3.fromRGB(255, 255, 255)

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

local function decodeSockBufferFallback(buf)
	if typeof(buf) ~= "buffer" then
		return {}
	end
	local len = buffer.len(buf)
	local out = {}
	for i = 0, len - 17, 17 do
		local uid = buffer.readu32(buf, i)
		local x = buffer.readf32(buf, i + 4)
		local y = buffer.readf32(buf, i + 8)
		local z = buffer.readf32(buf, i + 12)
		local val = buffer.readu8(buf, i + 16)
		table.insert(out, {
			Uid = uid,
			Position = Vector3.new(x, y, z),
			Value = val,
		})
	end
	return out
end

local function isSockFieldObject(obj)
	return type(obj) == "table"
		and type(obj._Socks) == "table"
		and type(obj._Cells) == "table"
		and type(obj._Count) == "number"
end

local function isPopulatedSockField(obj)
	return isSockFieldObject(obj) and (obj._Count > 0 or next(obj._Socks) ~= nil)
end

local function findSockFieldInUpvalues(fn, maxDepth, visited, fallbackOut)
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
		if isPopulatedSockField(val) then
			return val
		elseif isSockFieldObject(val) then
			if fallbackOut and not fallbackOut.field then
				fallbackOut.field = val
			end
		elseif type(val) == "function" and maxDepth > 1 then
			local found = findSockFieldInUpvalues(val, maxDepth - 1, visited, fallbackOut)
			if found then
				return found
			end
		end
	end
	return nil
end

local function createController(config, callbacks)
	callbacks = callbacks or {}

	local ctrl = {
		config = config,
	}

	local liveSockField = nil
	local lastFieldProbe = 0
	local mirrorSocks = {}
	local remoteConn = nil
	local matchResetConn = nil
	local cachedSocks = {}
	local cachedSocksAt = 0
	local sockFieldModCache = nil

	local espGui = nil
	local espConn = nil
	local espMarkers = {}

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

	local function resolveSockFieldModule()
		if sockFieldModCache ~= nil then
			return sockFieldModCache or nil
		end
		local modScript = resolveRelocatedPath({
			"Systems", "Progression", "ChristmasSystem", "SystemPackage", "SockField",
		})
		if modScript and modScript:IsA("ModuleScript") then
			local ok, mod = pcall(require, modScript)
			if ok and type(mod) == "table" and type(mod.decode) == "function" then
				sockFieldModCache = mod
				return mod
			end
		end
		sockFieldModCache = false
		return nil
	end

	local function decodeSockData(rawData)
		local mod = resolveSockFieldModule()
		if mod and type(mod.decode) == "function" then
			local ok, decoded = pcall(mod.decode, rawData)
			if ok and type(decoded) == "table" then
				return decoded
			end
		end
		return decodeSockBufferFallback(rawData)
	end

	local function ensureRemoteListener()
		if not remoteConn then
			local remote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "ChristmasSocks" })
			if remote and remote:IsA("RemoteEvent") then
				remoteConn = remote.OnClientEvent:Connect(function(msg)
					if type(msg) ~= "table" then
						return
					end
					if msg.Kind == "Field" then
						table.clear(mirrorSocks)
						cachedSocksAt = 0
						radarLastUpdate = 0
						for _, entry in ipairs(decodeSockData(msg.Data)) do
							if entry.Uid ~= nil and typeof(entry.Position) == "Vector3" then
								mirrorSocks[entry.Uid] = entry
							end
						end
					elseif msg.Kind == "Added" then
						cachedSocksAt = 0
						radarLastUpdate = 0
						for _, entry in ipairs(decodeSockData(msg.Data)) do
							if entry.Uid ~= nil and typeof(entry.Position) == "Vector3" then
								mirrorSocks[entry.Uid] = entry
							end
						end
					elseif msg.Kind == "Removed" then
						cachedSocksAt = 0
						radarLastUpdate = 0
						if type(msg.Uids) == "table" then
							for _, uid in ipairs(msg.Uids) do
								mirrorSocks[uid] = nil
							end
						end
					end
				end)
			end
		end

		if not matchResetConn then
			local resetRemote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "MatchReset" })
			if resetRemote and resetRemote:IsA("RemoteEvent") then
				matchResetConn = resetRemote.OnClientEvent:Connect(function()
					table.clear(mirrorSocks)
					cachedSocksAt = 0
					radarLastUpdate = 0
				end)
			end
		end
	end

	local function probeLiveSockField(force)
		if isPopulatedSockField(liveSockField) then
			return liveSockField
		end
		local now = os.clock()
		if not force and (now - lastFieldProbe) < 2 then
			return isSockFieldObject(liveSockField) and liveSockField or nil
		end
		lastFieldProbe = now

		local fallback = { field = isSockFieldObject(liveSockField) and liveSockField or nil }

		local remote = resolveRelocatedPath({ "Utilities", "Net", "Remotes", "ChristmasSocks" })
		if remote and remote:IsA("RemoteEvent") and type(getconnections) == "function" then
			local okConns, conns = pcall(getconnections, remote.OnClientEvent)
			if okConns and type(conns) == "table" then
				for _, conn in ipairs(conns) do
					local fn = conn and (conn.Function or conn.Func)
					local found = findSockFieldInUpvalues(fn, 4, nil, fallback)
					if found then
						liveSockField = found
						return liveSockField
					end
				end
			end
		end

		-- Also probe RunService.Heartbeat (ChristmasClientService wraps step in Profiled.wrap).
		if type(getconnections) == "function" then
			local okHb, hbConns = pcall(getconnections, RunService.Heartbeat)
			if okHb and type(hbConns) == "table" then
				for _, conn in ipairs(hbConns) do
					local fn = conn and (conn.Function or conn.Func)
					local found = findSockFieldInUpvalues(fn, 4, nil, fallback)
					if found then
						liveSockField = found
						return liveSockField
					end
				end
			end
		end

		if type(getgc) == "function" then
			local okGc, gcList = pcall(getgc, true)
			if okGc and type(gcList) == "table" then
				for _, obj in ipairs(gcList) do
					if isPopulatedSockField(obj) and type(obj.All) == "function" then
						liveSockField = obj
						return liveSockField
					elseif not fallback.field and isSockFieldObject(obj) and type(obj.All) == "function" then
						fallback.field = obj
					end
				end
			end
		end

		local clientSvcScript = resolveRelocatedPath({
			"Systems", "Progression", "ChristmasSystem", "SystemPackage", "ChristmasClientService",
		})
		if clientSvcScript and clientSvcScript:IsA("ModuleScript") then
			local okSvc, svc = pcall(require, clientSvcScript)
			if okSvc and type(svc) == "table" then
				for _, fn in pairs(svc) do
					if type(fn) == "function" then
						local found = findSockFieldInUpvalues(fn, 4, nil, fallback)
						if found then
							liveSockField = found
							return liveSockField
						end
					end
				end
			end
		end

		if fallback.field then
			liveSockField = fallback.field
			return liveSockField
		end

		return nil
	end

	local function scanWorkspaceFallbackSocks()
		local folder = Workspace:FindFirstChild("ChristmasSocks")
		if not folder then
			return {}
		end
		local clusters = {}
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("BasePart") then
				local pos = child.Position
				if pos.Y > -5000 then
					local merged = false
					for _, entry in ipairs(clusters) do
						if (entry.Position - pos).Magnitude <= 2.5 then
							merged = true
							if pos.Y < entry.Position.Y then
								entry.Position = pos
							end
							if child.Material == Enum.Material.Neon then
								entry.Value = 10
							end
							break
						end
					end
					if not merged then
						table.insert(clusters, {
							Position = pos,
							Value = child.Material == Enum.Material.Neon and 10 or 1,
						})
					end
				end
			end
		end
		return clusters
	end

	local function getAllActiveSocks(forceProbe)
		ensureRemoteListener()
		local field = probeLiveSockField(forceProbe)
		local list = {}
		local seen = {}

		if field and type(field._Socks) == "table" then
			for uid, entry in pairs(field._Socks) do
				if type(entry) == "table" and typeof(entry.Position) == "Vector3" then
					seen[uid] = true
					table.insert(list, {
						Position = entry.Position,
						Value = tonumber(entry.Value) or 1,
					})
				end
			end
		end

		for uid, entry in pairs(mirrorSocks) do
			if not seen[uid] and type(entry) == "table" and typeof(entry.Position) == "Vector3" then
				seen[uid] = true
				table.insert(list, {
					Position = entry.Position,
					Value = tonumber(entry.Value) or 1,
				})
			end
		end

		if #list == 0 then
			return scanWorkspaceFallbackSocks()
		end

		return list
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
		gui.DisplayOrder = 95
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
		root.Name = "SockEsp_" .. tostring(index)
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
		dot.Size = UDim2.fromOffset(8, 8)
		dot.BackgroundColor3 = ESP_COLOR_NORMAL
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
		label.Position = UDim2.fromOffset(0, -8)
		label.Size = UDim2.fromOffset(180, 18)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 12
		label.TextColor3 = ESP_COLOR_NORMAL
		label.TextStrokeColor3 = ESP_STROKE_COLOR
		label.TextStrokeTransparency = 0.25
		label.Text = "Sock"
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

	local function hideAllEspMarkers()
		for i = 1, #espMarkers do
			local entry = espMarkers[i]
			if entry and entry.root then
				entry.root.Visible = false
			end
		end
	end

	local function stepSockEsp()
		if config.espEnabled ~= true then
			if espGui and espGui.Parent then
				espGui.Enabled = false
			end
			return
		end

		local camera = Workspace.CurrentCamera
		if not camera then
			hideAllEspMarkers()
			return
		end

		local gui = ensureEspGui()
		if not gui then
			return
		end
		gui.Enabled = true

		local now = os.clock()
		if (now - cachedSocksAt) >= 0.15 then
			cachedSocks = getAllActiveSocks(false)
			cachedSocksAt = now
		end

		local vp = camera.ViewportSize
		local camPos = camera.CFrame.Position
		local goldenOnly = config.espGoldenOnly == true
		local showDist = config.espShowDistance ~= false
		local maxDist = tonumber(config.espMaxDistance) or 1500
		local unlimited = maxDist >= 4000

		local visible = {}
		for _, sock in ipairs(cachedSocks) do
			local isGolden = (sock.Value or 1) > 1
			if not goldenOnly or isGolden then
				local worldPos = sock.Position + Vector3.new(0, 0.75, 0)
				local dist = (worldPos - camPos).Magnitude
				if unlimited or dist <= maxDist then
					local sp = camera:WorldToViewportPoint(worldPos)
					if sp.Z > 0 and sp.X >= -40 and sp.X <= vp.X + 40 and sp.Y >= -40 and sp.Y <= vp.Y + 40 then
						table.insert(visible, {
							sx = sp.X,
							sy = sp.Y,
							dist = dist,
							golden = isGolden,
						})
					end
				end
			end
		end

		if #visible > ESP_MAX_MARKERS then
			table.sort(visible, function(a, b)
				if a.golden ~= b.golden then
					return a.golden
				end
				return a.dist < b.dist
			end)
		end

		local count = math.min(#visible, ESP_MAX_MARKERS)
		for i = 1, count do
			local item = visible[i]
			local entry = getOrCreateEspMarker(gui, i)
			entry.root.Position = UDim2.fromOffset(item.sx, item.sy)
			if item.golden then
				entry.dot.Size = UDim2.fromOffset(11, 11)
				entry.dot.BackgroundColor3 = ESP_COLOR_GOLDEN
				entry.label.TextColor3 = ESP_COLOR_GOLDEN
				entry.label.Text = showDist
					and string.format("★ Golden Sock [%d st]", math.floor(item.dist + 0.5))
					or "★ Golden Sock"
			else
				entry.dot.Size = UDim2.fromOffset(8, 8)
				entry.dot.BackgroundColor3 = ESP_COLOR_NORMAL
				entry.label.TextColor3 = ESP_COLOR_NORMAL
				entry.label.Text = showDist
					and string.format("Sock [%d st]", math.floor(item.dist + 0.5))
					or "Sock"
			end
			entry.root.Visible = true
		end

		for i = count + 1, #espMarkers do
			local entry = espMarkers[i]
			if entry and entry.root then
				entry.root.Visible = false
			end
		end
	end

	local function stopSockEsp()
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
	end

	function ctrl.setEspEnabled(enabled)
		config.espEnabled = enabled == true
		if config.espEnabled then
			ensureRemoteListener()
			probeLiveSockField(true)
			cachedSocksAt = 0
			if not espConn then
				espConn = RunService.RenderStepped:Connect(function()
					pcall(stepSockEsp)
				end)
			end
			pcall(stepSockEsp)
		else
			stopSockEsp()
		end
	end

	local function resolveMapRender()
		if mapRenderCache then
			return mapRenderCache
		end
		local now = os.clock()
		if (now - mapRenderCheckedAt) < 2 then
			return nil
		end
		mapRenderCheckedAt = now

		local modScript = resolveRelocatedPath({
			"Systems", "Gameplay", "MapSystem", "SystemPackage", "MapRender",
		})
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

		local mapDataScript = resolveRelocatedPath({ "Catalogs", "MapData" })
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
		layer.ZIndex = 10
		layer.Parent = content
		return layer
	end

	local function getOrCreateRadarDot(layer, dotPool, index, dotSize)
		local entry = dotPool[index]
		if entry and entry.frame and entry.frame.Parent == layer then
			return entry
		end

		local dot = Instance.new("Frame")
		dot.Name = "SockDot" .. tostring(index)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(dotSize, dotSize)
		dot.BorderSizePixel = 0
		dot.Active = false
		dot.ZIndex = 10
		dot.Visible = false
		dot.Parent = layer

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = dot

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 1.25
		stroke.Transparency = 0.15
		stroke.Color = RADAR_STROKE_NORMAL
		stroke.Parent = dot

		entry = {
			frame = dot,
			stroke = stroke,
		}
		dotPool[index] = entry
		return entry
	end

	local function renderRadarDots(layer, dotPool, targets, baseSize)
		local count = #targets
		for i = 1, count do
			local t = targets[i]
			local entry = getOrCreateRadarDot(layer, dotPool, i, baseSize)
			local frame = entry.frame
			frame.Position = UDim2.fromScale(t.u, t.v)
			if t.golden then
				local sz = baseSize + 3
				frame.Size = UDim2.fromOffset(sz, sz)
				frame.BackgroundColor3 = RADAR_COLOR_GOLDEN
				frame.ZIndex = 11
				entry.stroke.Color = RADAR_STROKE_GOLDEN
			else
				frame.Size = UDim2.fromOffset(baseSize, baseSize)
				frame.BackgroundColor3 = RADAR_COLOR_NORMAL
				frame.ZIndex = 10
				entry.stroke.Color = RADAR_STROKE_NORMAL
			end
			frame.Visible = true
		end
		for i = count + 1, #dotPool do
			local entry = dotPool[i]
			if entry and entry.frame then
				entry.frame.Visible = false
			end
		end
	end

	local function hideRadarDotPool(dotPool)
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

	local function stepSockRadar()
		if config.radarEnabled ~= true then
			return
		end
		local now = os.clock()
		if (now - radarLastUpdate) < 0.2 then
			return
		end
		radarLastUpdate = now

		local miniContent = getMinimapContent()
		local fullContent = getFullMapContent()
		if not miniContent and not fullContent then
			hideRadarDotPool(minimapDots)
			hideRadarDotPool(fullMapDots)
			return
		end

		if (now - cachedSocksAt) >= 0.15 then
			cachedSocks = getAllActiveSocks(false)
			cachedSocksAt = now
		end

		local goldenOnly = config.espGoldenOnly == true
		local targets = {}
		for _, sock in ipairs(cachedSocks) do
			local isGolden = (sock.Value or 1) > 1
			if not goldenOnly or isGolden then
				local pos = sock.Position
				local u, v = worldToMapUV(pos.X, pos.Z)
				if u == u and v == v and u >= -0.25 and u <= 1.25 and v >= -0.25 and v <= 1.25 then
					table.insert(targets, {
						u = u,
						v = v,
						golden = isGolden,
					})
				end
			end
		end

		if miniContent then
			minimapLayer = ensureRadarLayer(miniContent, minimapLayer, minimapDots)
			renderRadarDots(minimapLayer, minimapDots, targets, 6)
		else
			hideRadarDotPool(minimapDots)
		end

		if fullContent then
			fullMapLayer = ensureRadarLayer(fullContent, fullMapLayer, fullMapDots)
			renderRadarDots(fullMapLayer, fullMapDots, targets, 8)
		else
			hideRadarDotPool(fullMapDots)
		end
	end

	local function stopSockRadar()
		if radarConn then
			radarConn:Disconnect()
			radarConn = nil
		end
		clearRadarLayers()
	end

	function ctrl.setRadarEnabled(enabled)
		config.radarEnabled = enabled == true
		if config.radarEnabled then
			ensureRemoteListener()
			probeLiveSockField(true)
			cachedSocksAt = 0
			radarLastUpdate = 0
			if not radarConn then
				radarConn = RunService.Heartbeat:Connect(function()
					pcall(stepSockRadar)
				end)
			end
			pcall(stepSockRadar)
		else
			stopSockRadar()
		end
	end

	function ctrl.refreshRadar()
		radarLastUpdate = 0
		if config.radarEnabled == true then
			pcall(stepSockRadar)
		end
	end

	function ctrl.refreshSocks()
		ensureRemoteListener()
		probeLiveSockField(true)
		cachedSocksAt = 0
		radarLastUpdate = 0
		if config.radarEnabled == true then
			pcall(stepSockRadar)
		end
	end

	function ctrl.destroy()
		stopSockEsp()
		stopSockRadar()
		if remoteConn then
			remoteConn:Disconnect()
			remoteConn = nil
		end
		if matchResetConn then
			matchResetConn:Disconnect()
			matchResetConn = nil
		end
	end

	local _ = callbacks
	ensureRemoteListener()
	return ctrl
end

return {
	create = createController,
}
