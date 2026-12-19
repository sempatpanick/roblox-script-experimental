--[[
	Sempat UI Library
	SempatUI-inspired layout with Rayfield + WindUI-compatible APIs.
	Built for smooth updates: no acrylic, no squircles, no per-element entrance tweens.
	Programmatic Set/Refresh updates change properties in-place (no rebuild).
]]

local SempatLibrary = {
	Version = "2.0.0",
	Flags = {},
	_notificationsEnabled = true,
}

local function getService(name)
	local service = game:GetService(name)
	return if cloneref then cloneref(service) else service
end

local Players = getService("Players")
local UserInputService = getService("UserInputService")
local TweenService = getService("TweenService")
local HttpService = getService("HttpService")
local connectSignal

local LocalPlayer = Players.LocalPlayer

local function getGuiParent()
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and typeof(hui) == "Instance" then
		return hui
	end
	if LocalPlayer then
		return LocalPlayer:WaitForChild("PlayerGui")
	end
	return nil
end

local protect = protectgui or (syn and syn.protect_gui) or function() end

local THEME = {
	window = Color3.fromRGB(20, 18, 20),
	sidebar = Color3.fromRGB(29, 26, 29),
	content = Color3.fromRGB(29, 26, 29),
	card = Color3.fromRGB(38, 34, 38),
	cardHover = Color3.fromRGB(48, 43, 48),
	stroke = Color3.fromRGB(59, 53, 59),
	accent = Color3.fromRGB(242, 139, 80),
	accentDark = Color3.fromRGB(204, 108, 56),
	text = Color3.fromRGB(245, 239, 242),
	muted = Color3.fromRGB(181, 170, 176),
	toggleOff = Color3.fromRGB(59, 52, 59),
	toggleOn = Color3.fromRGB(242, 139, 80),
	sliderTrack = Color3.fromRGB(59, 52, 59),
	sliderFill = Color3.fromRGB(242, 139, 80),
	danger = Color3.fromRGB(208, 82, 82),
	dropdownMenu = Color3.fromRGB(24, 21, 24),
	dropdownSearch = Color3.fromRGB(34, 30, 34),
	dropdownItemHover = Color3.fromRGB(48, 43, 48),
}

local appliedAccentColor = THEME.accent

local function getButtonTextColor()
	local lum = (0.299 * appliedAccentColor.R) + (0.587 * appliedAccentColor.G) + (0.114 * appliedAccentColor.B)
	if lum > 0.45 then
		return Color3.fromRGB(26, 18, 14)
	end
	return Color3.fromRGB(245, 239, 242)
end

local function darkenColor(color, amount)
	local hue, saturation, value = color:ToHSV()
	return Color3.fromHSV(hue, saturation, math.clamp(value * (amount or 0.88), 0, 1))
end

local function resolveElementColor(color)
	if color == nil or color == false then
		return nil
	end
	if typeof(color) == "Color3" then
		return color
	end
	if type(color) == "string" then
		local lowered = string.lower(color)
		if lowered == "accent" then
			return appliedAccentColor
		end
		if string.sub(color, 1, 1) == "#" then
			local ok, parsed = pcall(Color3.fromHex, color)
			if ok then
				return parsed
			end
		end
		if THEME[color] then
			return THEME[color]
		end
	end
	return nil
end

local function normalizeWindowTransparency(value)
	if type(value) ~= "number" then
		return 0
	end
	if value > 1 then
		return math.clamp(value / 100, 0, 0.95)
	end
	return math.clamp(value, 0, 0.95)
end

local ACCENT_PRESETS = {
	{ name = "Terracotta", color = Color3.fromRGB(242, 139, 80) },
	{ name = "Mint", color = Color3.fromRGB(102, 224, 163) },
	{ name = "Sky", color = Color3.fromRGB(91, 156, 245) },
	{ name = "Violet", color = Color3.fromRGB(167, 139, 250) },
	{ name = "Rose", color = Color3.fromRGB(244, 114, 182) },
	{ name = "Amber", color = Color3.fromRGB(251, 146, 60) },
	{ name = "Crimson", color = Color3.fromRGB(239, 68, 68) },
}

local DEFAULT_THEME_NAME = "Default"

local function themePalette(colors)
	return {
		window = colors.window,
		sidebar = colors.sidebar,
		content = colors.content,
		card = colors.card,
		cardHover = colors.cardHover,
		stroke = colors.stroke,
		text = colors.text,
		muted = colors.muted,
		toggleOff = colors.toggleOff,
		sliderTrack = colors.sliderTrack,
		dropdownMenu = colors.dropdownMenu,
		dropdownSearch = colors.dropdownSearch,
		dropdownItemHover = colors.dropdownItemHover,
	}
end

local THEME_PRESETS = {
	{
		name = DEFAULT_THEME_NAME,
		colors = themePalette({
			window = Color3.fromRGB(20, 18, 20),
			sidebar = Color3.fromRGB(29, 26, 29),
			content = Color3.fromRGB(29, 26, 29),
			card = Color3.fromRGB(38, 34, 38),
			cardHover = Color3.fromRGB(48, 43, 48),
			stroke = Color3.fromRGB(59, 53, 59),
			text = Color3.fromRGB(245, 239, 242),
			muted = Color3.fromRGB(181, 170, 176),
			toggleOff = Color3.fromRGB(59, 52, 59),
			sliderTrack = Color3.fromRGB(59, 52, 59),
			dropdownMenu = Color3.fromRGB(24, 21, 24),
			dropdownSearch = Color3.fromRGB(34, 30, 34),
			dropdownItemHover = Color3.fromRGB(48, 43, 48),
		}),
	},
	{
		name = "Dark",
		colors = themePalette({
			window = Color3.fromRGB(14, 16, 22),
			sidebar = Color3.fromRGB(16, 18, 24),
			content = Color3.fromRGB(14, 16, 20),
			card = Color3.fromRGB(22, 24, 30),
			cardHover = Color3.fromRGB(28, 30, 36),
			stroke = Color3.fromRGB(40, 42, 50),
			text = Color3.fromRGB(245, 246, 250),
			muted = Color3.fromRGB(128, 132, 144),
			toggleOff = Color3.fromRGB(48, 50, 58),
			sliderTrack = Color3.fromRGB(32, 34, 40),
			dropdownMenu = Color3.fromRGB(18, 20, 26),
			dropdownSearch = Color3.fromRGB(26, 28, 34),
			dropdownItemHover = Color3.fromRGB(36, 38, 46),
		}),
	},
	{
		name = "Light",
		colors = themePalette({
			window = Color3.fromRGB(240, 242, 248),
			sidebar = Color3.fromRGB(232, 234, 240),
			content = Color3.fromRGB(245, 246, 250),
			card = Color3.fromRGB(255, 255, 255),
			cardHover = Color3.fromRGB(236, 238, 244),
			stroke = Color3.fromRGB(200, 204, 214),
			text = Color3.fromRGB(24, 26, 32),
			muted = Color3.fromRGB(80, 84, 96),
			toggleOff = Color3.fromRGB(210, 214, 224),
			sliderTrack = Color3.fromRGB(220, 224, 232),
			dropdownMenu = Color3.fromRGB(255, 255, 255),
			dropdownSearch = Color3.fromRGB(248, 250, 254),
			dropdownItemHover = Color3.fromRGB(236, 240, 248),
		}),
	},
	{
		name = "AMOLED",
		colors = themePalette({
			window = Color3.fromRGB(0, 0, 0),
			sidebar = Color3.fromRGB(0, 0, 0),
			content = Color3.fromRGB(0, 0, 0),
			card = Color3.fromRGB(16, 16, 16),
			cardHover = Color3.fromRGB(24, 24, 24),
			stroke = Color3.fromRGB(36, 36, 36),
			text = Color3.fromRGB(245, 246, 250),
			muted = Color3.fromRGB(130, 130, 140),
			toggleOff = Color3.fromRGB(28, 28, 28),
			sliderTrack = Color3.fromRGB(20, 20, 20),
			dropdownMenu = Color3.fromRGB(12, 12, 12),
			dropdownSearch = Color3.fromRGB(18, 18, 18),
			dropdownItemHover = Color3.fromRGB(28, 28, 28),
		}),
	},
}

local appliedThemeName = DEFAULT_THEME_NAME
local themeTargets = {}
local themeRefreshers = {}

local function getThemePresetByName(name)
	if type(name) ~= "string" then
		return THEME_PRESETS[1]
	end
	for _, preset in ipairs(THEME_PRESETS) do
		if preset.name == name then
			return preset
		end
	end
	return THEME_PRESETS[1]
end

local function applyThemeColors(palette)
	for key, color in pairs(palette) do
		THEME[key] = color
	end
end

local function isLightUiTheme()
	return THEME.text.R < 0.5
end

local function getChromeIconColor()
	if isLightUiTheme() then
		return Color3.fromRGB(48, 52, 64)
	end
	return THEME.muted
end

local function getHeaderSubtitleColor()
	if isLightUiTheme() then
		return THEME.muted
	end
	return appliedAccentColor
end

local function registerThemeTarget(instance, role)
	if instance and type(role) == "string" then
		table.insert(themeTargets, { instance = instance, role = role })
	end
end

local function registerThemeRefresher(refresher)
	if type(refresher) == "function" then
		table.insert(themeRefreshers, refresher)
	end
end

local function clearThemeRegistry()
	table.clear(themeTargets)
	table.clear(themeRefreshers)
end

local function applyThemeRole(instance, role)
	if not instance or not instance.Parent then
		return
	end
	if role == "card" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.card
	elseif role == "text" and (instance:IsA("TextLabel") or instance:IsA("TextButton")) then
		instance.TextColor3 = THEME.text
	elseif role == "muted" and (instance:IsA("TextLabel") or instance:IsA("TextButton")) then
		instance.TextColor3 = THEME.muted
	elseif role == "muted" and instance:IsA("ImageLabel") then
		instance.ImageColor3 = THEME.muted
	elseif role == "chrome" and (instance:IsA("TextLabel") or instance:IsA("TextButton")) then
		instance.TextColor3 = getChromeIconColor()
	elseif role == "chrome" and instance:IsA("ImageLabel") then
		instance.ImageColor3 = getChromeIconColor()
	elseif role == "dropdownSearch" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.dropdownSearch
	elseif role == "inputBg" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.dropdownSearch
	elseif role == "sliderTrack" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.sliderTrack
	elseif role == "stroke" and instance:IsA("UIStroke") then
		instance.Color = THEME.stroke
	elseif role == "stroke" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.stroke
	elseif role == "window" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.window
	elseif role == "sidebar" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.sidebar
	elseif role == "content" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.content
	elseif role == "body" and instance:IsA("GuiObject") then
		instance.BackgroundColor3 = THEME.content
	end
end

local function runThemeRefreshers()
	for _, refresher in ipairs(themeRefreshers) do
		pcall(refresher)
	end
end

local function applyThemeTargets()
	for _, entry in ipairs(themeTargets) do
		applyThemeRole(entry.instance, entry.role)
	end
end

local function applyAccentTheme(color)
	appliedAccentColor = color
	THEME.accent = color
	THEME.toggleOn = color
	THEME.sliderFill = color
end

local accentRefreshers = {}
local activeDropdown
local activeDropdownOnClose

local function registerAccentRefresher(refresher)
	if type(refresher) ~= "function" then
		return
	end
	table.insert(accentRefreshers, refresher)
end

local function clearAccentRefreshers()
	table.clear(accentRefreshers)
end

local function runAccentRefreshers(color)
	for _, refresher in ipairs(accentRefreshers) do
		pcall(refresher, color)
	end
	if activeDropdown and activeDropdown.Parent then
		local menu = activeDropdown:FindFirstChild("DropdownMenu")
		if menu then
			local scroll = menu:FindFirstChild("OptionsScroll")
			if scroll and scroll:IsA("ScrollingFrame") then
				scroll.ScrollBarImageColor3 = color
			end
		end
	end
end

local function colorToPresetName(color)
	for _, preset in ipairs(ACCENT_PRESETS) do
		if preset.color == color then
			return preset.name
		end
	end
	return ACCENT_PRESETS[1].name
end
local DROPDOWN_ITEM_HEIGHT = 34
local DROPDOWN_SEARCH_HEIGHT = 36
local DROPDOWN_COUNT_HEIGHT = 13
local DROPDOWN_COUNT_GAP = 2
local DROPDOWN_MAX_HEIGHT = 240
local DROPDOWN_VISIBLE_BUFFER = 2
local DROPDOWN_VISIBLE_SLOTS = math.ceil(DROPDOWN_MAX_HEIGHT / DROPDOWN_ITEM_HEIGHT) + DROPDOWN_VISIBLE_BUFFER

local ELEMENT_HEIGHT = 48
local SECTION_HEADER_HEIGHT = 32
local CORNER = 14
local CARD_CORNER = 10
local DROPDOWN_MENU_CORNER = 10
local SIDEBAR_WIDTH = 58
local RAIL = {
	gap = 10,
	compactDockHeight = 52,
	compactBreakpoint = 440,
	inspectorBreakpoint = 640,
	iconButtonSize = 38,
	compactLogoSize = 26,
}
local TAB_ICON_SIZE = 18
local PROFILE_AVATAR_SIZE = 36
local HEADER_HEIGHT = 54
local HEADER_CONTROLS_WIDTH = 112
local WIN_BOUNDS = {
	defaultTitleSize = 16,
	minTitleSize = 14,
	maxTitleSize = 22,
	defaultScale = 100,
	minScale = 75,
	maxScale = 125,
	minWidth = 310,
	minHeight = 270,
	maxWidth = 960,
	maxHeight = 720,
}
local WINDOW_SIZE = Vector2.new(660, 420)
local RESIZE_HANDLE_SIZE = 18
local CHROME_ICON_SIZE = 16
local SMALL_CHEVRON_ICON_SIZE = 14
local LUCIDE_ICONS = {
	settings = "settings",
	minimize = "minus",
	close = "x",
	chevronDown = "chevron-down",
	chevronRight = "chevron-right",
	resize = "move-diagonal-2",
	sliders = "sliders-horizontal",
	back = "chevron-left",
}
local FAB = {
	size = 50,
	corner = 14,
	logoSize = 35,
	dragThreshold = 8,
	edgeInset = 18,
}
local WINDOW_LOGO_SIZE = 36

local function getDefaultFabPosition(parent)
	local parentSize = parent and parent.AbsoluteSize or Vector2.new(800, 600)
	return UDim2.fromOffset(
		parentSize.X / 2,
		FAB.edgeInset + FAB.size / 2
	)
end

local function clampFabPosition(parent, position)
	local parentSize = parent.AbsoluteSize
	local half = FAB.size / 2
	local x = math.clamp(position.X.Offset, half, math.max(half, parentSize.X - half))
	local y = math.clamp(position.Y.Offset, half, math.max(half, parentSize.Y - half))
	return UDim2.fromOffset(x, y)
end

local function fabPositionFromData(data)
	if type(data) ~= "table" or type(data.x) ~= "number" or type(data.y) ~= "number" then
		return nil
	end
	return UDim2.fromOffset(data.x, data.y)
end

local layoutQueue = {}
local layoutScheduled = false

local function scheduleCanvasUpdate(scrollFrame)
	if not scrollFrame or not scrollFrame.Parent then
		return
	end
	layoutQueue[scrollFrame] = true
	if layoutScheduled then
		return
	end
	layoutScheduled = true
	task.defer(function()
		layoutScheduled = false
		local queue = layoutQueue
		layoutQueue = {}
		for frame in pairs(queue) do
			if frame.Parent then
				local layout = frame:FindFirstChildOfClass("UIListLayout")
				if layout then
					local pad = frame:FindFirstChildOfClass("UIPadding")
					if layout.FillDirection == Enum.FillDirection.Horizontal then
						local padX = pad and (pad.PaddingLeft.Offset + pad.PaddingRight.Offset) or 0
						frame.CanvasSize = UDim2.new(0, layout.AbsoluteContentSize.X + padX, 0, 0)
					else
						local padY = pad and (pad.PaddingTop.Offset + pad.PaddingBottom.Offset) or 0
						frame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + padY)
					end
				end
			end
		end
	end)
end

local function new(className, props, children)
	local inst = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(parent, radius)
	return new("UICorner", {
		CornerRadius = UDim.new(0, radius or CORNER),
		Parent = parent,
	})
end

local function padding(parent, top, bottom, left, right)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
		PaddingLeft = UDim.new(0, left or 0),
		PaddingRight = UDim.new(0, right or 0),
		Parent = parent,
	})
end

local function stroke(parent, color, transparency, thickness)
	return new("UIStroke", {
		Color = color or THEME.stroke,
		Transparency = transparency or 0.35,
		Thickness = thickness or 1,
		Parent = parent,
	})
end

local function trimText(text)
	if type(text) ~= "string" then
		return ""
	end
	return (string.gsub(string.gsub(text, "^%s+", ""), "%s+$", ""))
end

local function isMobileDevice()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function getWindowInitial(title)
	local cleaned = trimText(title)
	if cleaned == "" then
		return "S"
	end
	local pipe = string.find(cleaned, "|")
	if pipe then
		local after = trimText(string.sub(cleaned, pipe + 1))
		if after ~= "" then
			return string.sub(after, 1, 1):upper()
		end
	end
	return string.sub(cleaned, 1, 1):upper()
end

local ICONS_PACK_URL = "https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"
local iconsLibrary = nil
local iconsLibraryFailed = false

local function isCustomAssetUrl(value)
	return type(value) == "string"
		and (string.find(value, "rbxasset://", 1, true) == 1
			or string.find(value, "rbxthumb://", 1, true) == 1)
end

local function fetchHttp(url)
	if type(game) == "table" and type(game.HttpGet) == "function" then
		return game:HttpGet(url)
	end
	if game.HttpGetAsync then
		return game:HttpGetAsync(url)
	end
	if type(request) == "function" then
		local response = request({
			Url = url,
			Method = "GET",
		})
		if type(response) == "table" then
			return response.Body
		end
	end
	if type(syn) == "table" and type(syn.request) == "function" then
		local response = syn.request({
			Url = url,
			Method = "GET",
		})
		if type(response) == "table" then
			return response.Body
		end
	end
	return HttpService:GetAsync(url)
end

local function loadIconsLibrary()
	if iconsLibrary then
		return iconsLibrary
	end
	if iconsLibraryFailed then
		return nil
	end

	local compile = loadstring or load
	if type(compile) ~= "function" then
		iconsLibraryFailed = true
		return nil
	end

	local source
	local okFetch, fetched = pcall(fetchHttp, ICONS_PACK_URL)
	if okFetch and type(fetched) == "string" and #fetched > 8 then
		source = fetched
	else
		iconsLibraryFailed = true
		warn("[SempatUI] Failed to load icon pack for Lucide icons")
		return nil
	end

	local chunk, compileErr = compile(source, "FootagesusIcons")
	if type(chunk) ~= "function" then
		iconsLibraryFailed = true
		warn("[SempatUI] Icon pack compile failed:", compileErr)
		return nil
	end

	local okRun, result = pcall(chunk)
	if not okRun or type(result) ~= "table" then
		iconsLibraryFailed = true
		warn("[SempatUI] Icon pack run failed:", result)
		return nil
	end

	if type(result.SetIconsType) == "function" then
		result.SetIconsType("lucide")
	end

	iconsLibrary = result
	return iconsLibrary
end

local function resolveLucideIcon(iconName)
	local lib = loadIconsLibrary()
	if not lib or type(lib.Icon) ~= "function" then
		return nil
	end

	local ok, resolved = pcall(function()
		if type(lib.Icon2) == "function" then
			return lib.Icon2(iconName)
		end
		return lib.Icon(iconName, nil, true)
	end)
	if not ok or type(resolved) ~= "table" then
		return nil
	end

	local sheet = resolved[1]
	local data = resolved[2]
	if type(sheet) ~= "string" or type(data) ~= "table" then
		return nil
	end

	return {
		image = sheet,
		rectSize = data.ImageRectSize,
		rectOffset = data.ImageRectPosition,
	}
end

local function resolveUiIcon(icon)
	if icon == nil or icon == 0 then
		return nil
	end

	if type(icon) == "number" and icon > 0 then
		return { image = "rbxassetid://" .. tostring(math.floor(icon)) }
	end

	if type(icon) == "string" and icon ~= "" then
		if string.find(icon, "rbxassetid://", 1, true) then
			return { image = icon }
		end
		if string.match(icon, "^%d+$") then
			return { image = "rbxassetid://" .. icon }
		end
		if isCustomAssetUrl(icon) then
			return { image = icon }
		end
		return resolveLucideIcon(icon)
	end

	return nil
end

local function applyIconSpecToImage(imageLabel, spec)
	if not imageLabel or not spec or type(spec.image) ~= "string" then
		return false
	end
	imageLabel.Image = spec.image
	if typeof(spec.rectSize) == "Vector2" and spec.rectSize.Magnitude > 0 then
		imageLabel.ImageRectSize = spec.rectSize
		imageLabel.ImageRectOffset = typeof(spec.rectOffset) == "Vector2" and spec.rectOffset or Vector2.new(0, 0)
	else
		imageLabel.ImageRectSize = Vector2.new(0, 0)
		imageLabel.ImageRectOffset = Vector2.new(0, 0)
	end
	return true
end

local function createIconImage(parent, spec, options)
	options = options or {}
	if not spec or type(spec.image) ~= "string" or spec.image == "" then
		return nil
	end
	local size = options.size
	local label = new("ImageLabel", {
		Name = options.name or "Icon",
		BackgroundTransparency = 1,
		AnchorPoint = options.anchorPoint or Vector2.new(0.5, 0.5),
		Position = options.position or UDim2.fromScale(0.5, 0.5),
		Size = size and (typeof(size) == "number" and UDim2.fromOffset(size, size) or size)
			or UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		ImageColor3 = options.color or THEME.muted,
		ZIndex = options.zIndex or 1,
		Parent = parent,
	})
	applyIconSpecToImage(label, spec)
	return label
end

local function createLucideImage(parent, iconName, options)
	options = options or {}
	local size = options.size or CHROME_ICON_SIZE
	local label = new("ImageLabel", {
		Name = options.name or "Icon",
		BackgroundTransparency = 1,
		AnchorPoint = options.anchorPoint or Vector2.new(0.5, 0.5),
		Position = options.position or UDim2.fromScale(0.5, 0.5),
		Size = typeof(size) == "number" and UDim2.fromOffset(size, size) or size,
		ScaleType = Enum.ScaleType.Fit,
		ImageColor3 = options.color or THEME.muted,
		ZIndex = options.zIndex or 1,
		Parent = parent,
	})
	local currentName = iconName
	local function setIconName(name)
		local spec = resolveUiIcon(name)
		if spec and applyIconSpecToImage(label, spec) then
			currentName = name
			label.Visible = true
			return true
		end
		label.Visible = false
		return false
	end
	setIconName(iconName)
	if not label.Visible then
		task.defer(function()
			if label.Parent then
				setIconName(iconName)
			end
		end)
	end
	return label, {
		label = label,
		setColor = function(color)
			if label.Parent then
				label.ImageColor3 = color
			end
		end,
		setIconName = setIconName,
		getIconName = function()
			return currentName
		end,
	}
end

local logoDownloadCache = {}
local logoDownloadInflight = {}

local function isHttpUrl(value)
	return type(value) == "string" and string.find(value, "^https?://") ~= nil
end

local function getWindowLogoFallbackText(settings, title)
	local sourceTitle = settings and (settings.LoadingTitle or settings.Name) or title
	return getWindowInitial(sourceTitle)
end

local function hashString(value)
	local hash = 0
	for i = 1, #value do
		hash = (hash * 31 + string.byte(value, i)) % 2147483647
	end
	return tostring(hash)
end

local function getLogoCacheFolder(folderName)
	local root = trimText(folderName or "")
	if root == "" then
		root = "SempatUI"
	end
	return root .. "/logos"
end

local function getLogoCachePath(url, folderName)
	return getLogoCacheFolder(folderName) .. "/logo_" .. hashString(url) .. ".png"
end

local function getLogoCacheKey(url, folderName)
	return getLogoCacheFolder(folderName) .. "|" .. url
end

local function ensureLogoCacheFolder(folderName)
	if not (makefolder and isfolder) then
		return false
	end
	local root = trimText(folderName or "")
	if root == "" then
		root = "SempatUI"
	end
	if not isfolder(root) then
		makefolder(root)
	end
	local cacheFolder = getLogoCacheFolder(folderName)
	if not isfolder(cacheFolder) then
		makefolder(cacheFolder)
	end
	return true
end

local function httpGetBody(url)
	return fetchHttp(url)
end

local function downloadLogoFromUrl(url, folderName)
	if type(url) ~= "string" or url == "" then
		return nil
	end
	local cacheKey = getLogoCacheKey(url, folderName)
	if logoDownloadCache[cacheKey] then
		return logoDownloadCache[cacheKey]
	end
	if logoDownloadInflight[cacheKey] then
		while logoDownloadInflight[cacheKey] and not logoDownloadCache[cacheKey] do
			task.wait()
		end
		return logoDownloadCache[cacheKey]
	end

	logoDownloadInflight[cacheKey] = true
	local assetResult

	local filePath = getLogoCachePath(url, folderName)
	if getcustomasset and isfile and isfile(filePath) then
		local okAsset, cachedAsset = pcall(getcustomasset, filePath)
		if okAsset and type(cachedAsset) == "string" and cachedAsset ~= "" then
			assetResult = cachedAsset
		end
	end

	if not assetResult then
		local okFetch, body = pcall(httpGetBody, url)
		if okFetch and type(body) == "string" and #body >= 16 then
			if writefile and ensureLogoCacheFolder(folderName) then
				local okWrite = pcall(writefile, filePath, body)
				if okWrite and getcustomasset then
					local okAsset, asset = pcall(getcustomasset, filePath)
					if okAsset and type(asset) == "string" and asset ~= "" then
						assetResult = asset
					end
				end
			else
				warn("[SempatUI] Logo URL requires writefile/getcustomasset support in this executor")
			end
		else
			warn("[SempatUI] Failed to download logo from URL:", url)
		end
	end

	if assetResult then
		logoDownloadCache[cacheKey] = assetResult
	end
	logoDownloadInflight[cacheKey] = nil
	return assetResult
end

local function resolveWindowLogo(settings, title)
	local icon = settings and settings.Icon
	local fallbackText = getWindowLogoFallbackText(settings, title)

	if icon == nil or icon == "" or icon == 0 then
		return {
			kind = "text",
			value = fallbackText,
			fallbackText = fallbackText,
		}
	end

	if type(icon) == "string" and isHttpUrl(icon) then
		return {
			kind = "url",
			value = icon,
			fallbackText = fallbackText,
			iconSource = icon,
		}
	end

	local resolved = resolveUiIcon(icon)
	if resolved and resolved.image then
		local isLucide = typeof(resolved.rectSize) == "Vector2" and resolved.rectSize.Magnitude > 0
		if isLucide then
			return {
				kind = "lucide",
				image = resolved.image,
				rectSize = resolved.rectSize,
				rectOffset = resolved.rectOffset,
				fallbackText = fallbackText,
				iconSource = icon,
			}
		end
		return {
			kind = "image",
			image = resolved.image,
			fallbackText = fallbackText,
			iconSource = icon,
		}
	end

	return {
		kind = "text",
		value = fallbackText,
		fallbackText = fallbackText,
		iconSource = icon,
	}
end

local function buildLogoMount(parent, options, getAccentColor)
	options = options or {}
	local size = options.size or WINDOW_LOGO_SIZE

	local host = new("Frame", {
		Name = "Logo",
		BackgroundTransparency = 1,
		AnchorPoint = options.anchorPoint or Vector2.new(0, 0),
		Position = options.position or UDim2.fromScale(0, 0),
		Size = UDim2.fromOffset(size, size),
		ClipsDescendants = options.circular == true,
		ZIndex = options.zIndex or 2,
		Parent = parent,
	})
	if options.circular then
		corner(host, size / 2)
	end

	local textLabel
	local imageLabel
	local lucideTinted = false

	local onAccent = options.onAccent == true
	local function resolveTintColor(color)
		if onAccent then
			return getButtonTextColor()
		end
		return color or getAccentColor()
	end

	local function applyAccent(color)
		local tintColor = resolveTintColor(color)
		if textLabel and textLabel.Visible then
			textLabel.TextColor3 = tintColor
		end
		if imageLabel and imageLabel.Visible and lucideTinted then
			imageLabel.ImageColor3 = tintColor
		end
	end

	local function showText(text)
		if imageLabel then
			imageLabel.Visible = false
		end
		local tintColor = resolveTintColor()
		if not textLabel then
			textLabel = new("TextLabel", {
				Name = "Initial",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Font = Enum.Font.GothamBlack,
				TextSize = options.textSize or math.max(14, math.floor(size * 0.78)),
				TextColor3 = tintColor,
				Text = text,
				ZIndex = options.zIndex or 2,
				Parent = host,
			})
		else
			textLabel.Text = text
			textLabel.TextColor3 = tintColor
			textLabel.Visible = true
		end
	end

	local function showImage(spec, tint)
		if textLabel then
			textLabel.Visible = false
		end
		local tintColor = resolveTintColor()
		if not imageLabel then
			imageLabel = new("ImageLabel", {
				Name = "Icon",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = options.zIndex or 2,
				Parent = host,
			})
		end
		applyIconSpecToImage(imageLabel, spec)
		imageLabel.Visible = true
		lucideTinted = tint == true
		if lucideTinted then
			imageLabel.ImageColor3 = tintColor
		else
			imageLabel.ImageColor3 = Color3.fromRGB(255, 255, 255)
		end
	end

	return {
		host = host,
		apply = function(spec)
			if not host.Parent or type(spec) ~= "table" then
				return
			end
			if spec.kind == "text" then
				showText(spec.value or spec.fallbackText or "S")
			elseif spec.kind == "lucide" then
				showImage({
					image = spec.image,
					rectSize = spec.rectSize,
					rectOffset = spec.rectOffset,
				}, true)
			elseif spec.kind == "image" then
				showImage({ image = spec.image }, false)
			end
		end,
		setAccent = applyAccent,
	}
end

local function createWindowLogoController(settings, title, initialAccent, folderName)
	local mounts = {}
	local accentColor = initialAccent or THEME.accent
	local activeSpec = nil
	local urlLoadStarted = false
	local iconRetryStarted = false
	local logoFolder = folderName

	local function refreshMounts()
		if not activeSpec then
			return
		end
		for _, mountEntry in ipairs(mounts) do
			if mountEntry.host.Parent then
				mountEntry.apply(activeSpec)
			end
		end
	end

	local function setSpec(spec)
		if type(spec) ~= "table" then
			return
		end
		activeSpec = spec
		refreshMounts()
	end

	local function beginUrlLoad(url, fallbackText)
		if urlLoadStarted then
			return
		end
		urlLoadStarted = true
		setSpec({
			kind = "text",
			value = fallbackText,
			fallbackText = fallbackText,
		})
		task.spawn(function()
			local asset = downloadLogoFromUrl(url, logoFolder)
			if asset then
				setSpec({
					kind = "image",
					image = asset,
					fallbackText = fallbackText,
				})
			end
		end)
	end

	local function beginIconRetry(iconSource)
		if iconRetryStarted then
			return
		end
		iconRetryStarted = true
		task.defer(function()
			local retrySpec = resolveWindowLogo({ Icon = iconSource }, title)
			if retrySpec.kind == "text" then
				return
			end
			if retrySpec.kind == "url" then
				beginUrlLoad(retrySpec.value, retrySpec.fallbackText)
			else
				setSpec(retrySpec)
			end
		end)
	end

	local initialSpec = resolveWindowLogo(settings, title)
	if initialSpec.kind == "url" then
		beginUrlLoad(initialSpec.value, initialSpec.fallbackText)
	elseif initialSpec.iconSource and initialSpec.kind == "text" then
		setSpec(initialSpec)
		beginIconRetry(initialSpec.iconSource)
	else
		setSpec(initialSpec)
	end

	local function mount(parent, mountOptions)
		local mountEntry = buildLogoMount(parent, mountOptions, function()
			return accentColor
		end)
		table.insert(mounts, mountEntry)
		if activeSpec then
			mountEntry.apply(activeSpec)
		end
		return mountEntry.host
	end

	return {
		mount = mount,
		refreshAccent = function(color)
			accentColor = color
			for _, mountEntry in ipairs(mounts) do
				mountEntry.setAccent(color)
			end
		end,
	}
end

local function createMobileFab(screenGui, settings, title, onOpen, options)
	options = options or {}

	local fab = new("TextButton", {
		Name = "MobileFab",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = options.initialPosition or getDefaultFabPosition(screenGui),
		Size = UDim2.new(0, FAB.size, 0, FAB.size),
		BackgroundColor3 = THEME.card,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 20,
		Parent = screenGui,
	})
	corner(fab, FAB.corner)
	registerThemeTarget(fab, "card")
	stroke(fab, THEME.accent, 0.15, 1.5)

	local logoController = options.logoController
	if logoController then
		logoController.mount(fab, {
			size = FAB.logoSize,
			anchorPoint = Vector2.new(0.5, 0.5),
			position = UDim2.fromScale(0.5, 0.5),
			zIndex = 2,
			textSize = 22,
			circular = true,
		})
	end

	local function setFabPosition(position)
		if typeof(position) ~= "UDim2" then
			return
		end
		fab.Position = clampFabPosition(screenGui, position)
	end

	task.defer(function()
		if fab.Parent then
			setFabPosition(options.initialPosition or getDefaultFabPosition(screenGui))
		end
	end)

	local dragging = false
	local dragStart
	local startPos
	local didDrag = false

	connectSignal(fab.InputBegan, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		dragging = true
		didDrag = false
		dragStart = input.Position
		startPos = fab.Position
	end)

	local function endFabDrag(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		dragging = false
		if didDrag then
			if type(options.onPositionChanged) == "function" then
				options.onPositionChanged(fab.Position)
			end
		else
			onOpen()
		end
	end

	connectSignal(UserInputService.InputEnded, endFabDrag)

	connectSignal(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local delta = input.Position - dragStart
		if not didDrag and delta.Magnitude > FAB.dragThreshold then
			didDrag = true
		end
		if didDrag then
			setFabPosition(UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			))
		end
	end)

	connectSignal(screenGui:GetPropertyChangedSignal("AbsoluteSize"), function()
		if fab.Parent and fab.Visible then
			setFabPosition(fab.Position)
		end
	end)

	local mobileFab = {
		SetFabPosition = function(_, position)
			setFabPosition(position)
		end,
		GetFabPosition = function()
			return fab.Position
		end,
	}

	setmetatable(mobileFab, {
		__index = function(self, key)
			local owned = rawget(self, key)
			if owned ~= nil then
				return owned
			end
			local value = fab[key]
			if type(value) == "function" then
				return function(_, ...)
					return value(fab, ...)
				end
			end
			return value
		end,
		__newindex = function(_, key, value)
			fab[key] = value
		end,
	})

	return mobileFab
end

local function safeCallback(callback, ...)
	if type(callback) ~= "function" then
		return
	end
	local ok, err = pcall(callback, ...)
	if not ok then
		warn("[SempatUI] callback error:", err)
	end
end

-- Connections created by a window can outlive its ScreenGui when they listen
-- to UserInputService or another service. Keep them in a per-window registry
-- so a destroyed window can disconnect its listeners without retaining them.
local activeConnectionRegistry

local function createConnectionRegistry()
	local connections = {}
	local destroyed = false

	local registry = {}

	function registry:Connect(signal, callback)
		if destroyed or not signal then
			return nil
		end
		local connection = signal:Connect(callback)
		connections[connection] = true
		return connection
	end

	function registry:Cleanup()
		if destroyed then
			return
		end
		destroyed = true
		for connection in pairs(connections) do
			pcall(function()
				connection:Disconnect()
			end)
		end
		table.clear(connections)
	end

	return registry
end

connectSignal = function(signal, callback)
	if activeConnectionRegistry then
		return activeConnectionRegistry:Connect(signal, callback)
	end
	return signal:Connect(callback)
end

local function isGroupedSheetParent(parent)
	return parent ~= nil and parent:GetAttribute("SempatGroupedSheet") == true
end

local function attachSheetRowDivider(rowFrame)
	local divider = new("Frame", {
		Name = "RowDivider",
		BackgroundColor3 = THEME.stroke,
		BackgroundTransparency = 0.52,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 14, 1, -1),
		Size = UDim2.new(1, -28, 0, 1),
		ZIndex = 2,
		Parent = rowFrame,
	})
	registerThemeTarget(divider, "stroke")
	return divider
end

local function createElementCard(parent, title, desc, rightWidth)
	rightWidth = rightWidth or 140
	local hasDesc = type(desc) == "string" and desc ~= ""
	local inSheet = isGroupedSheetParent(parent)
	local cardPadY = 10
	local textRightGap = 12
	local textReserve = rightWidth + textRightGap
	local innerMinHeight = ELEMENT_HEIGHT - (cardPadY * 2)

	local card = new("Frame", {
		Name = "ElementCard",
		BackgroundColor3 = THEME.card,
		BackgroundTransparency = inSheet and 1 or 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = parent,
	})
	if inSheet then
		attachSheetRowDivider(card)
	else
		corner(card, CARD_CORNER)
		local cardStroke = stroke(card, THEME.stroke, 0.3)
		registerThemeTarget(card, "card")
		registerThemeTarget(cardStroke, "stroke")
	end
	new("UISizeConstraint", {
		MinSize = Vector2.new(0, ELEMENT_HEIGHT),
		Parent = card,
	})

	local body = new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = card,
	})
	padding(body, cardPadY, cardPadY, 14, 14)
	new("UISizeConstraint", {
		MinSize = Vector2.new(0, innerMinHeight),
		Parent = body,
	})

	local left = new("Frame", {
		Name = "Left",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -textReserve, hasDesc and 0 or 1, 0),
		AutomaticSize = hasDesc and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		Parent = body,
	})

	local titleLabel = new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = THEME.text,
		Text = title or "",
		Parent = left,
	})
	registerThemeTarget(titleLabel, "text")

	local descLabel
	if hasDesc then
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
			Parent = left,
		})
		titleLabel.LayoutOrder = 1

		descLabel = new("TextLabel", {
			Name = "Desc",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = THEME.muted,
			Text = desc,
			LayoutOrder = 2,
			Parent = left,
		})
		registerThemeTarget(descLabel, "muted")
	else
		titleLabel.AnchorPoint = Vector2.new(0, 0.5)
		titleLabel.Position = UDim2.new(0, 0, 0.5, 0)
	end

	local right = new("Frame", {
		Name = "Right",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0, rightWidth, 0, innerMinHeight),
		Parent = body,
	})

	return card, titleLabel, descLabel, right
end

local CONFIG_EXTENSION = ".rfld"

local configurationSaving = {
	enabled = false,
	autoSave = false,
	autoLoad = false,
	folder = "SempatUI",
	fileName = "config",
	loaded = false,
	saveScheduled = false,
	autoNotify = false,
}

local function ensureConfigurationFolder(folder)
	if not folder or not (writefile and makefolder and isfolder) then
		return false
	end
	pcall(function()
		if not isfolder(folder) then
			makefolder(folder)
		end
	end)
	return true
end

local function packConfigurationColor(color)
	return { R = color.R * 255, G = color.G * 255, B = color.B * 255 }
end

local function unpackConfigurationColor(data)
	if type(data) ~= "table" then
		return nil
	end
	return Color3.fromRGB(data.R or 255, data.G or 255, data.B or 255)
end

local function getFlagPersistValue(flagObj)
	if flagObj.Type == "ColorPicker" and flagObj.Color then
		return packConfigurationColor(flagObj.Color)
	end
	local value = flagObj.CurrentValue
	if value == nil then
		value = flagObj.CurrentOption
	end
	if value == nil then
		value = flagObj.CurrentKeybind
	end
	if value == nil then
		value = flagObj.Color
	end
	if typeof(value) == "Color3" then
		return packConfigurationColor(value)
	end
	return value
end

local function collectConfigurationData()
	local data = {}
	for flagName, flagObj in pairs(SempatLibrary.Flags) do
		local value = getFlagPersistValue(flagObj)
		if typeof(value) == "boolean" then
			data[flagName] = value
		elseif value ~= nil then
			data[flagName] = value
		end
	end
	return data
end

local function notifyConfigurationChanged()
	if not configurationSaving.enabled or not configurationSaving.autoSave or not configurationSaving.loaded then
		return
	end
	if configurationSaving.saveScheduled then
		return
	end
	configurationSaving.saveScheduled = true
	task.defer(function()
		configurationSaving.saveScheduled = false
		SempatLibrary:SaveConfiguration()
	end)
end

local function hookFlagAutoSave(element)
	if element._configAutoSaveHooked then
		return
	end
	element._configAutoSaveHooked = true
	local originalSet = element.Set
	if type(originalSet) ~= "function" then
		return
	end
	function element:Set(...)
		originalSet(self, ...)
		notifyConfigurationChanged()
	end
end

local function registerFlag(flagName, element)
	if type(flagName) == "string" and flagName ~= "" then
		SempatLibrary.Flags[flagName] = element
		hookFlagAutoSave(element)
	end
end

function SempatLibrary:SaveConfiguration()
	if not configurationSaving.enabled or not configurationSaving.loaded then
		return false
	end
	if not writefile then
		return false
	end
	ensureConfigurationFolder(configurationSaving.folder)
	local path = configurationSaving.folder .. "/" .. configurationSaving.fileName .. CONFIG_EXTENSION
	local ok = pcall(function()
		writefile(path, HttpService:JSONEncode(collectConfigurationData()))
	end)
	return ok
end

function SempatLibrary:LoadConfiguration()
	if not configurationSaving.enabled then
		return false
	end
	if not (readfile and isfile) then
		return false
	end

	local path = configurationSaving.folder .. "/" .. configurationSaving.fileName .. CONFIG_EXTENSION
	local ok, decoded = pcall(function()
		if not isfile(path) then
			return nil
		end
		return HttpService:JSONDecode(readfile(path))
	end)
	if not ok or type(decoded) ~= "table" then
		if not ok then
			warn("[SempatUI] configuration load error:", decoded)
		end
		return false
	end

	local applied = false
	for flagName, flagObj in pairs(SempatLibrary.Flags) do
		local flagValue = decoded[flagName]
		if (typeof(flagValue) == "boolean" and flagValue == false) or flagValue ~= nil then
			applied = true
			task.spawn(function()
				if type(flagObj.Set) ~= "function" then
					return
				end
				if flagObj.Type == "ColorPicker" then
					local color = unpackConfigurationColor(flagValue)
					if color then
						flagObj:Set(color)
					end
					return
				end
				flagObj:Set(flagValue)
			end)
		end
	end

	if applied and configurationSaving.autoNotify then
		SempatLibrary:Notify({
			Title = "Configuration",
			Content = "Loaded saved settings from a previous session.",
		})
	end

	return applied
end

function SempatLibrary:IsConfigurationSavingEnabled()
	return configurationSaving.enabled == true
end

local NotificationGui
local DropdownGui

local function ensureOverlayGuis(parent)
	if not NotificationGui then
		NotificationGui = new("ScreenGui", {
			Name = "SempatUI/Notifications",
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 10000,
			Enabled = SempatLibrary._notificationsEnabled ~= false,
			Parent = parent,
		})
		protect(NotificationGui)
	end
	if not DropdownGui then
		DropdownGui = new("ScreenGui", {
			Name = "SempatUI/Dropdowns",
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 9999,
			Parent = parent,
		})
		protect(DropdownGui)
	end
end

function SempatLibrary:SetNotificationsEnabled(enabled)
	self._notificationsEnabled = enabled ~= false
	if NotificationGui then
		NotificationGui.Enabled = self._notificationsEnabled
	end
	return self._notificationsEnabled
end

function SempatLibrary:AreNotificationsEnabled()
	return self._notificationsEnabled ~= false
end

function SempatLibrary:Notify(opts)
	if self._notificationsEnabled == false then
		return nil
	end
	opts = opts or {}
	ensureOverlayGuis(getGuiParent())

	local holder = NotificationGui:FindFirstChild("Holder")
	if not holder then
		holder = new("Frame", {
			Name = "Holder",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -18, 1, -18),
			Size = UDim2.new(0, 320, 1, -36),
			Parent = NotificationGui,
		})
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
			Parent = holder,
		})
	end

	local toast = new("Frame", {
		BackgroundColor3 = THEME.card,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = tick(),
		Parent = holder,
	})
	corner(toast, CARD_CORNER)
	stroke(toast, THEME.stroke, 0.25)
	padding(toast, 12, 12, 12, 12)

	local accentBar = new("Frame", {
		BackgroundColor3 = THEME.accent,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 1, 0),
		Parent = toast,
	})
	corner(accentBar, 2)

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(1, -10, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.text,
		Text = opts.Title or "Notification",
		Parent = toast,
	})

	new("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 22),
		Size = UDim2.new(1, -10, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.muted,
		Text = opts.Content or "",
		Parent = toast,
	})

	task.delay(opts.Duration or 4, function()
		if toast.Parent then
			toast:Destroy()
		end
	end)

	return toast
end

function SempatLibrary._resolveKeyCode(keyInput)
	if keyInput == nil or keyInput == false or keyInput == true then
		return nil, "None"
	end
	if typeof(keyInput) == "EnumItem" and keyInput.EnumType == Enum.KeyCode then
		if keyInput == Enum.KeyCode.Unknown then
			return nil, "None"
		end
		return keyInput, keyInput.Name
	end
	if type(keyInput) ~= "string" then
		return nil, "None"
	end
	local trimmed = trimText(keyInput)
	if trimmed == "" or string.lower(trimmed) == "none" then
		return nil, "None"
	end
	trimmed = trimmed:gsub("^Enum%.KeyCode%.", "")
	local okDirect, directItem = pcall(function()
		return Enum.KeyCode[trimmed]
	end)
	if okDirect and typeof(directItem) == "EnumItem" and directItem ~= Enum.KeyCode.Unknown then
		return directItem, directItem.Name
	end
	local lowerTarget = string.lower(trimmed)
	for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
		if item ~= Enum.KeyCode.Unknown and string.lower(item.Name) == lowerTarget then
			return item, item.Name
		end
	end
	return nil, "None"
end

function SempatLibrary._formatKeybindLabel(keyName)
	if type(keyName) ~= "string" or keyName == "" or keyName == "None" then
		return "None"
	end
	local aliases = {
		RightShift = "RShift",
		LeftShift = "LShift",
		RightControl = "RCtrl",
		LeftControl = "LCtrl",
		RightAlt = "RAlt",
		LeftAlt = "LAlt",
		Return = "Enter",
	}
	return aliases[keyName] or keyName
end

function SempatLibrary._parseMergedKeybindOptions(props, allowMainFlagFallback)
	if type(props) ~= "table" or props.Keybind == false then
		return nil
	end
	if props.Keybind == nil and props.CurrentKeybind == nil and props.KeybindFlag == nil then
		return nil
	end

	local kbTable = type(props.Keybind) == "table" and props.Keybind or nil
	local initialKey
	if kbTable then
		initialKey = kbTable.CurrentKeybind
		if initialKey == nil then
			initialKey = kbTable.Default
		end
		if initialKey == nil then
			initialKey = kbTable.Value
		end
		if initialKey == nil then
			initialKey = kbTable.Key
		end
	else
		initialKey = props.Keybind
		if initialKey == nil then
			initialKey = props.CurrentKeybind
		end
	end

	local flagName
	local explicitFlag = (kbTable and kbTable.Flag ~= nil) and kbTable.Flag or props.KeybindFlag
	if explicitFlag == false then
		flagName = nil
	elseif type(explicitFlag) == "string" and explicitFlag ~= "" then
		flagName = explicitFlag
	elseif allowMainFlagFallback and type(props.Flag) == "string" and props.Flag ~= "" then
		flagName = props.Flag
	elseif not allowMainFlagFallback and type(props.Flag) == "string" and props.Flag ~= "" then
		flagName = props.Flag .. "_keybind"
	end

	local holdToInteract = (kbTable and kbTable.HoldToInteract == true) or props.HoldToInteract == true
	local ignoreGameProcessed = (kbTable and kbTable.IgnoreGameProcessed == true) or props.IgnoreGameProcessed == true
	local onChange = (kbTable and (kbTable.OnChange or kbTable.ChangedCallback or kbTable.Callback))
		or props.OnKeybindChange
		or props.KeybindCallback
		or props.KeybindChangedCallback

	return {
		initialKey = initialKey,
		flagName = flagName,
		holdToInteract = holdToInteract,
		ignoreGameProcessed = ignoreGameProcessed,
		onChange = onChange,
		listenText = (kbTable and kbTable.ListenText) or props.KeybindListenText or "Press...",
	}
end

function SempatLibrary._createUnifiedKeybindCapsule(parent, options)
	options = options or {}
	local height = options.height or 30
	local cornerRadius = options.cornerRadius or 10
	local keyHeight = options.keyHeight or 24
	local minKeyW = options.minKeyWidth or 38
	local maxKeyW = options.maxKeyWidth or 78
	local padX = options.padX or 3
	local padRight = options.padRight or padX
	local gap = options.gap or 5
	local strokeTransparency = options.strokeTransparency or 0.4

	local capsule = new("Frame", {
		Name = "KeybindCapsule",
		BackgroundColor3 = THEME.dropdownSearch,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0, 0, 0, height),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = parent,
	})
	corner(capsule, cornerRadius)
	local capsuleStroke = stroke(capsule, THEME.stroke, strokeTransparency)
	padding(capsule, 0, 0, padX, padRight)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
		Parent = capsule,
	})

	local keyButton = new("TextButton", {
		Name = "KeybindButton",
		BackgroundColor3 = THEME.cardHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 0, 0, keyHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = THEME.muted,
		Text = "None",
		AutoButtonColor = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
		Parent = capsule,
	})
	corner(keyButton, 6)
	padding(keyButton, 0, 0, 7, 7)
	new("UISizeConstraint", {
		MinSize = Vector2.new(minKeyW, keyHeight),
		MaxSize = Vector2.new(maxKeyW, keyHeight),
		Parent = keyButton,
	})

	local divider = new("Frame", {
		Name = "Divider",
		BackgroundColor3 = THEME.stroke,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(1, 16),
		LayoutOrder = 2,
		Parent = capsule,
	})

	local function applyCapsuleVisuals(state)
		if not capsule.Parent then
			return
		end
		capsule.BackgroundColor3 = THEME.dropdownSearch
		divider.BackgroundColor3 = THEME.stroke
		keyButton.Text = state.displayText
		if state.listening then
			keyButton.TextColor3 = appliedAccentColor
			keyButton.BackgroundColor3 = THEME.cardHover
			keyButton.BackgroundTransparency = 0
			capsuleStroke.Color = appliedAccentColor
			capsuleStroke.Transparency = 0.15
		else
			keyButton.TextColor3 = state.keyCode and THEME.text or THEME.muted
			keyButton.BackgroundColor3 = THEME.cardHover
			keyButton.BackgroundTransparency = state.hovered and 0 or 1
			capsuleStroke.Color = THEME.stroke
			capsuleStroke.Transparency = strokeTransparency
		end
	end

	return capsule, keyButton, applyCapsuleVisuals
end

function SempatLibrary._attachKeybind(options)
	local GuiService = getService("GuiService")
	local host = options.host
	local button = options.button
	local element = options.element
	local props = options.props or {}
	local config = options.config or {}
	local applyVisualsCb = options.applyVisuals
	local onTrigger = options.onTrigger

	local currentKeyCode, currentKeyName = SempatLibrary._resolveKeyCode(config.initialKey)
	local listening = false
	local hovered = false
	local holdConn

	local controller = {
		CurrentKeybind = currentKeyName,
		Type = "Keybind",
	}

	local function refreshVisuals()
		if not button or not button.Parent then
			return
		end
		local displayText = listening and (config.listenText or "Press...")
			or SempatLibrary._formatKeybindLabel(currentKeyName)
		if type(applyVisualsCb) == "function" then
			applyVisualsCb({
				listening = listening,
				hovered = hovered,
				keyCode = currentKeyCode,
				keyName = currentKeyName,
				displayText = displayText,
			})
		end
	end

	local function stopListening()
		if not listening then
			return
		end
		listening = false
		if SempatLibrary._activeKeybindCancel == stopListening then
			SempatLibrary._activeKeybindCancel = nil
			SempatLibrary._listeningKeybind = false
		end
		refreshVisuals()
	end

	function controller:GetValue()
		return controller.CurrentKeybind
	end

	function controller:RefreshVisuals()
		refreshVisuals()
	end

	function controller:Set(newKey, skipCallback)
		stopListening()
		local nextCode, nextName = SempatLibrary._resolveKeyCode(newKey)
		currentKeyCode = nextCode
		currentKeyName = nextName
		controller.CurrentKeybind = currentKeyName
		refreshVisuals()
		if skipCallback ~= true and type(config.onChange) == "function" then
			safeCallback(config.onChange, currentKeyName, currentKeyCode)
		end
	end

	function controller:SetValue(newKey, skipCallback)
		controller:Set(newKey, skipCallback)
	end

	connectSignal(button.MouseEnter, function()
		hovered = true
		refreshVisuals()
	end)
	connectSignal(button.MouseLeave, function()
		hovered = false
		refreshVisuals()
	end)
	connectSignal(button.Activated, function()
		if listening then
			stopListening()
			return
		end
		if type(SempatLibrary._activeKeybindCancel) == "function" then
			pcall(SempatLibrary._activeKeybindCancel)
		end
		listening = true
		SempatLibrary._listeningKeybind = true
		SempatLibrary._activeKeybindCancel = stopListening
		refreshVisuals()
	end)

	local inputConn
	inputConn = connectSignal(UserInputService.InputBegan, function(input, processed)
		if not host or not host.Parent then
			stopListening()
			if holdConn then
				holdConn:Disconnect()
				holdConn = nil
			end
			if inputConn then
				inputConn:Disconnect()
				inputConn = nil
			end
			return
		end

		if listening then
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if input.KeyCode == Enum.KeyCode.Unknown then
				return
			end
			SempatLibrary._lastCapturedInput = input
			task.defer(function()
				if SempatLibrary._lastCapturedInput == input then
					SempatLibrary._lastCapturedInput = nil
				end
			end)
			if input.KeyCode == Enum.KeyCode.Escape then
				stopListening()
				return
			end
			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
				controller:Set("None")
				return
			end
			controller:Set(input.KeyCode)
			return
		end

		if SempatLibrary._listeningKeybind or SempatLibrary._lastCapturedInput == input then
			return
		end
		if not currentKeyCode then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode ~= currentKeyCode then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if GuiService and GuiService.MenuIsOpen then
			return
		end
		if processed and not config.ignoreGameProcessed then
			return
		end

		if config.holdToInteract then
			if holdConn then
				holdConn:Disconnect()
				holdConn = nil
			end
			holdConn = connectSignal(input.Changed, function(prop)
				if prop == "UserInputState" and input.UserInputState == Enum.UserInputState.End then
					if holdConn then
						holdConn:Disconnect()
						holdConn = nil
					end
					if type(onTrigger) == "function" then
						onTrigger(false)
					end
				end
			end)
			if type(onTrigger) == "function" then
				onTrigger(true)
			end
		elseif type(onTrigger) == "function" then
			onTrigger(currentKeyName)
		end
	end)

	connectSignal(host.Destroying, function()
		stopListening()
		if holdConn then
			holdConn:Disconnect()
			holdConn = nil
		end
		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end
	end)

	registerThemeRefresher(refreshVisuals)
	registerAccentRefresher(refreshVisuals)

	if element then
		element.Keybind = controller
		function element:SetKeybind(newKey, skipCallback)
			controller:Set(newKey, skipCallback)
		end
		function element:GetKeybind()
			return controller.CurrentKeybind
		end
	end

	if config.flagName and not props.Ext then
		registerFlag(config.flagName, controller)
	end

	refreshVisuals()
	return controller
end

local function createToggleSwitch(parent, initial)
	local track = new("TextButton", {
		Name = "ToggleTrack",
		BackgroundColor3 = THEME.toggleOff,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 44, 0, 24),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Text = "",
		AutoButtonColor = false,
		Parent = parent,
	})
	corner(track, 12)

	local knob = new("Frame", {
		Name = "Knob",
		BackgroundColor3 = Color3.fromRGB(235, 235, 240),
		BorderSizePixel = 0,
		Size = UDim2.new(0, 18, 0, 18),
		Position = initial and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9),
		Parent = track,
	})
	corner(knob, 9)

	local function applyState(enabled, animate)
		track.BackgroundColor3 = enabled and THEME.toggleOn or THEME.toggleOff
		knob.BackgroundColor3 = enabled and getButtonTextColor() or THEME.text
		local target = enabled and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
		if animate then
			TweenService:Create(knob, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = target,
			}):Play()
		else
			knob.Position = target
		end
	end

	return track, applyState
end

local activeInspectorHost = nil
local activeRailTooltip = nil

local function buildToggle(contentParent, props, scrollFrame)
	props = props or {}
	local keybindConfig = SempatLibrary._parseMergedKeybindOptions(props, false)
	local initialDesc = props.Content or props.Desc
	if (initialDesc == nil or initialDesc == "") and type(props.Summary) == "string" then
		initialDesc = props.Summary
	elseif (initialDesc == nil or initialDesc == "") and type(props.Summary) == "function" then
		local okSum, resSum = pcall(props.Summary)
		if okSum and type(resSum) == "string" then
			initialDesc = resSum
		end
	end
	local card, titleLabel, descLabel, right = createElementCard(
		contentParent,
		props.Name or props.Title,
		initialDesc,
		keybindConfig and 106 or 52
	)
	local value = props.CurrentValue == true or props.Value == true
	local trackParent = right
	local keyButton
	local applyCapsuleVisuals
	local capsule

	if keybindConfig then
		capsule, keyButton, applyCapsuleVisuals = SempatLibrary._createUnifiedKeybindCapsule(right, {
			height = 30,
			cornerRadius = 10,
			keyHeight = 24,
			minKeyWidth = 38,
			maxKeyWidth = 78,
			padX = 3,
			padRight = 4,
			gap = 5,
			strokeTransparency = 0.4,
		})
		trackParent = capsule
	end

	local track, applyState = createToggleSwitch(trackParent, value)
	if keybindConfig then
		track.AnchorPoint = Vector2.new(0, 0)
		track.Position = UDim2.new(0, 0, 0, 0)
		track.LayoutOrder = 3
	end
	applyState(value, false)

	local element = {
		CurrentValue = value,
		Value = value,
		Type = "Toggle",
	}

	function element:SetSummary(text)
		local nextText = tostring(text or "")
		if descLabel and descLabel.Parent then
			descLabel.Text = nextText
			scheduleCanvasUpdate(scrollFrame)
			return
		end
		local left = card:FindFirstChild("Body") and card.Body:FindFirstChild("Left")
		if not left then
			return
		end
		left.Size = UDim2.new(left.Size.X.Scale, left.Size.X.Offset, 0, 0)
		left.AutomaticSize = Enum.AutomaticSize.Y
		if not left:FindFirstChildOfClass("UIListLayout") then
			new("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 2),
				Parent = left,
			})
		end
		if titleLabel then
			titleLabel.AnchorPoint = Vector2.new(0, 0)
			titleLabel.Position = UDim2.fromOffset(0, 0)
			titleLabel.LayoutOrder = 1
		end
		descLabel = new("TextLabel", {
			Name = "Desc",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = THEME.muted,
			Text = nextText,
			LayoutOrder = 2,
			Parent = left,
		})
		registerThemeTarget(descLabel, "muted")
		scheduleCanvasUpdate(scrollFrame)
	end

	function element:CreateConfigPanel(panelOpts)
		local host = activeInspectorHost
		if not host then
			return nil
		end
		panelOpts = panelOpts or {}
		if not panelOpts.Title then
			panelOpts.Title = (props.Name or props.Title or "Feature") .. " Settings"
		end

		local configBtn = new("TextButton", {
			Name = "ConfigButton",
			BackgroundColor3 = THEME.window,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, keybindConfig and -118 or -52, 0.5, 0),
			Size = UDim2.fromOffset(30, 30),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
			Parent = right,
		})
		corner(configBtn, 8)
		local configStroke = stroke(configBtn, THEME.stroke, 0.25)
		local _, sliderIcon = createLucideImage(configBtn, LUCIDE_ICONS.sliders, {
			size = 14,
			color = THEME.muted,
			zIndex = 2,
		})

		local configTipText = panelOpts.Tooltip or ("Configure " .. (props.Name or props.Title or "Feature"))
		local function syncReserve(requiredRightWidth)
			local targetRight = math.max(88, requiredRightWidth)
			right.Size = UDim2.new(0, targetRight, right.Size.Y.Scale, right.Size.Y.Offset)
			local left = card:FindFirstChild("Body") and card.Body:FindFirstChild("Left")
			if left then
				left.Size = UDim2.new(1, -(targetRight + 12), left.Size.Y.Scale, left.Size.Y.Offset)
			end
		end

		if keybindConfig and capsule then
			local function syncConfigOffset()
				if configBtn.Parent and capsule.Parent then
					local capW = math.ceil(capsule.AbsoluteSize.X)
					configBtn.Position = UDim2.new(1, -(capW + 8), 0.5, 0)
					syncReserve(capW + 38)
				end
			end
			connectSignal(capsule:GetPropertyChangedSignal("AbsoluteSize"), syncConfigOffset)
			task.defer(syncConfigOffset)
		else
			syncReserve(84)
		end

		local isPanelOpen = false
		connectSignal(configBtn.MouseEnter, function()
			if activeRailTooltip then
				activeRailTooltip.show(configBtn, configTipText, isPanelOpen, true)
			end
		end)
		connectSignal(configBtn.MouseLeave, function()
			if activeRailTooltip then
				activeRailTooltip.hide()
			end
		end)

		local function refreshConfigButton()
			if not configBtn.Parent then
				return
			end
			if isPanelOpen then
				configBtn.BackgroundColor3 = appliedAccentColor
				configStroke.Color = appliedAccentColor
				sliderIcon.setColor(getButtonTextColor())
			else
				configBtn.BackgroundColor3 = THEME.window
				configStroke.Color = THEME.stroke
				sliderIcon.setColor(THEME.muted)
			end
		end
		registerThemeRefresher(refreshConfigButton)
		registerAccentRefresher(refreshConfigButton)

		local panel = host.createPanel(panelOpts, function(openState)
			isPanelOpen = openState == true
			refreshConfigButton()
		end)

		connectSignal(configBtn.Activated, function()
			if activeRailTooltip then
				activeRailTooltip.hide()
			end
			if panel:IsOpen() then
				panel:Close()
			else
				panel:Open()
			end
		end)

		return panel
	end
	element.ConfigPanel = element.CreateConfigPanel

	function element:Set(newValue, skipCallback)
		newValue = newValue == true
		if element.CurrentValue == newValue then
			return
		end
		element.CurrentValue = newValue
		element.Value = newValue
		applyState(newValue, false)
		if not skipCallback then
			safeCallback(props.Callback, newValue)
		end
	end

	function element:SetValue(newValue, ...)
		element:Set(newValue, ...)
	end

	connectSignal(track.MouseButton1Click, function()
		element:Set(not element.CurrentValue)
	end)

	registerAccentRefresher(function(color)
		if track.Parent then
			track.BackgroundColor3 = element.CurrentValue and color or THEME.toggleOff
			applyState(element.CurrentValue, false)
		end
	end)
	registerThemeRefresher(function()
		if track.Parent then
			applyState(element.CurrentValue, false)
		end
	end)

	if props.Flag and not props.Ext then
		registerFlag(props.Flag, element)
	end

	if keybindConfig and keyButton then
		SempatLibrary._attachKeybind({
			host = card,
			button = keyButton,
			element = element,
			props = props,
			config = keybindConfig,
			applyVisuals = applyCapsuleVisuals,
			onTrigger = function(triggerValue)
				if keybindConfig.holdToInteract then
					element:Set(triggerValue == true)
				else
					element:Set(not element.CurrentValue)
				end
			end,
		})
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local function buildSlider(contentParent, props, scrollFrame)
	local range = props.Range or {}
	local minValue = range[1] or (props.Value and props.Value.Min) or 0
	local maxValue = range[2] or (props.Value and props.Value.Max) or 100
	local step = props.Increment or props.Step or 1
	local current = props.CurrentValue
	if current == nil and props.Value then
		current = props.Value.Default
	end
	if current == nil then
		current = minValue
	end
	current = math.clamp(current, minValue, maxValue)

	local titleText = props.Name or props.Title or "Slider"
	local descText = props.Content or props.Desc
	local hasDesc = type(descText) == "string" and descText ~= ""
	local valueReserve = props.Suffix and 80 or 64

	local inSheet = isGroupedSheetParent(contentParent)
	local card = new("Frame", {
		Name = "ElementCard",
		BackgroundColor3 = THEME.card,
		BackgroundTransparency = inSheet and 1 or 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = contentParent,
	})
	if not inSheet then
		corner(card, CARD_CORNER)
		local cardStroke = stroke(card, THEME.stroke, 0.3)
		registerThemeTarget(card, "card")
		registerThemeTarget(cardStroke, "stroke")
	end
	padding(card, 10, 12, 14, 14)
	new("UISizeConstraint", {
		MinSize = Vector2.new(0, ELEMENT_HEIGHT),
		Parent = card,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = card,
	})
	if inSheet then
		local divWrap = new("Frame", {
			Name = "RowDivider",
			BackgroundColor3 = THEME.stroke,
			BackgroundTransparency = 0.52,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1),
			LayoutOrder = 99,
			Parent = card,
		})
		registerThemeTarget(divWrap, "stroke")
	end

	local topRow = new("Frame", {
		Name = "TopRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = card,
	})
	new("UISizeConstraint", {
		MinSize = Vector2.new(0, 18),
		Parent = topRow,
	})

	local textCol = new("Frame", {
		Name = "Text",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(valueReserve + 8), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = topRow,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = textCol,
	})

	local titleLabel = new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = THEME.text,
		Text = titleText,
		LayoutOrder = 1,
		Parent = textCol,
	})
	registerThemeTarget(titleLabel, "text")

	if hasDesc then
		local descLabel = new("TextLabel", {
			Name = "Desc",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = THEME.muted,
			Text = descText,
			LayoutOrder = 2,
			Parent = textCol,
		})
		registerThemeTarget(descLabel, "muted")
	end

	local valueRow = new("Frame", {
		Name = "ValueRow",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 0, 0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = topRow,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = valueRow,
	})

	local valueBox = new("TextBox", {
		Name = "Value",
		BackgroundColor3 = THEME.sidebar,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 56, 0, 18),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = THEME.accent,
		ClearTextOnFocus = false,
		Text = "",
		LayoutOrder = 1,
		Parent = valueRow,
	})
	corner(valueBox, 6)
	padding(valueBox, 0, 0, 4, 4)
	local valueStroke = stroke(valueBox, THEME.stroke, 0.4)
	registerThemeTarget(valueBox, "inputBg")
	registerThemeTarget(valueStroke, "stroke")

	if props.Suffix then
		local suffixLabel = new("TextLabel", {
			Name = "Suffix",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 0, 18),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = THEME.muted,
			Text = tostring(props.Suffix),
			LayoutOrder = 2,
			Parent = valueRow,
		})
		registerThemeTarget(suffixLabel, "muted")
	end

	local track = new("Frame", {
		Name = "Track",
		BackgroundColor3 = THEME.sliderTrack,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 6),
		LayoutOrder = 2,
		Parent = card,
	})
	corner(track, 3)
	registerThemeTarget(track, "sliderTrack")

	local fill = new("Frame", {
		Name = "Fill",
		BackgroundColor3 = THEME.sliderFill,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 0, 1, 0),
		Parent = track,
	})
	corner(fill, 3)

	local hit = new("TextButton", {
		Name = "Hit",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 12),
		Position = UDim2.new(0, 0, 0, -6),
		Text = "",
		ZIndex = 2,
		Parent = track,
	})

	local element = {
		CurrentValue = current,
		Type = "Slider",
	}

	local dragging = false

	local function ratioFor(value)
		if maxValue == minValue then
			return 0
		end
		return (value - minValue) / (maxValue - minValue)
	end

	local function formatSliderNumber(value)
		return (string.format("%.8g", value))
	end

	local function parseSliderText(text)
		if type(text) ~= "string" then
			return nil
		end
		local numeric = string.match(text, "[-+]?%d*%.?%d+")
		return numeric and tonumber(numeric) or nil
	end

	local function displayValue(value)
		if valueBox:IsFocused() then
			return
		end
		valueBox.Text = formatSliderNumber(value)
	end

	local function applyVisual(value, fireCallback)
		value = math.clamp(value, minValue, maxValue)
		if step > 0 then
			value = math.floor(value / step + 0.5) * step
			value = math.clamp(value, minValue, maxValue)
		end
		if element.CurrentValue == value and not fireCallback then
			fill.Size = UDim2.new(math.clamp(ratioFor(value), 0, 1), 0, 1, 0)
			displayValue(value)
			return
		end
		element.CurrentValue = value
		fill.Size = UDim2.new(math.clamp(ratioFor(value), 0, 1), 0, 1, 0)
		displayValue(value)
		if fireCallback then
			safeCallback(props.Callback, value)
			notifyConfigurationChanged()
		end
	end

	local function valueFromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		return minValue + rel * (maxValue - minValue)
	end

	connectSignal(valueBox.FocusLost, function()
		local parsed = parseSliderText(valueBox.Text)
		if parsed then
			applyVisual(parsed, true)
		end
		valueBox.Text = formatSliderNumber(element.CurrentValue)
	end)

	connectSignal(hit.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			applyVisual(valueFromX(input.Position.X), true)
		end
	end)

	connectSignal(hit.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	connectSignal(UserInputService.InputChanged, function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			applyVisual(valueFromX(input.Position.X), true)
		end
	end)

	applyVisual(current, false)

	function element:Set(newValue)
		applyVisual(tonumber(newValue) or minValue, true)
	end

	function element:SetValue(newValue)
		element:Set(newValue)
	end

	registerAccentRefresher(function(color)
		if fill.Parent then
			fill.BackgroundColor3 = color
		end
		if valueBox.Parent then
			valueBox.TextColor3 = color
		end
	end)

	function element:SetVisible(visible)
		card.Visible = visible == true
		scheduleCanvasUpdate(scrollFrame)
	end

	if props.Flag and not props.Ext then
		registerFlag(props.Flag, element)
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local dropdownOpening = false

local function closeActiveDropdown()
	if activeDropdownOnClose then
		local onClose = activeDropdownOnClose
		activeDropdownOnClose = nil
		pcall(onClose)
	end
	if activeDropdown then
		activeDropdown:Destroy()
		activeDropdown = nil
	end
end

local function createDropdownOptionButton()
	local item = new("TextButton", {
		Name = "Option",
		BackgroundTransparency = 1,
		BackgroundColor3 = THEME.dropdownItemHover,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, DROPDOWN_ITEM_HEIGHT),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = THEME.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		Text = "",
	})
	corner(item, 8)
	padding(item, 0, 0, 12, 12)

	connectSignal(item.MouseEnter, function()
		item.BackgroundTransparency = 0
	end)
	connectSignal(item.MouseLeave, function()
		if item:GetAttribute("OptionSelected") ~= true then
			item.BackgroundTransparency = 1
		end
	end)

	return item
end

local function isDropdownMulti(props)
	return props.Multi == true or props.MultipleOptions == true
end

local function copyOptionList(list)
	local copy = {}
	for _, value in ipairs(list or {}) do
		table.insert(copy, value)
	end
	return copy
end

local function normalizeMultiSelection(raw, optionList)
	local selected = {}
	local seen = {}
	local function addValue(value)
		if value == nil or seen[value] then
			return
		end
		seen[value] = true
		table.insert(selected, value)
	end

	if type(raw) == "table" then
		for _, value in ipairs(raw) do
			addValue(value)
		end
	elseif raw ~= nil then
		addValue(raw)
	end

	if type(optionList) == "table" and #optionList > 0 then
		local filtered = {}
		for _, value in ipairs(selected) do
			if table.find(optionList, value) then
				table.insert(filtered, value)
			end
		end
		return filtered
	end

	return selected
end

local function formatMultiDropdownText(selectedList)
	if #selectedList == 0 then
		return "None"
	end
	if #selectedList == 1 then
		return tostring(selectedList[1])
	end
	return "Various"
end

local function parseDropdownSelection(props, options)
	local isMulti = isDropdownMulti(props)
	local selectedList = {}
	local selected

	if isMulti then
		local rawCurrent = props.CurrentOption
		if type(rawCurrent) == "string" then
			rawCurrent = { rawCurrent }
		end
		if type(rawCurrent) == "table" then
			selectedList = normalizeMultiSelection(rawCurrent, options)
		elseif props.Value ~= nil then
			selectedList = normalizeMultiSelection(props.Value, options)
		end
		selected = selectedList
	else
		selected = props.CurrentOption
		if type(selected) == "table" then
			selected = selected[1]
		end
		if selected == nil then
			selected = props.Value
		end
		if type(selected) == "number" and options[selected] then
			selected = options[selected]
		end
		if selected == nil and #options > 0 then
			selected = options[1]
		end
	end

	return isMulti, selected, selectedList
end

local function dropdownOptionsEqual(a, b)
	if a == b then
		return true
	end
	if type(a) == "table" and type(b) == "table" then
		if type(a.Title) == "string" and type(b.Title) == "string" then
			return a.Title == b.Title
		end
	end
	return false
end

local function bindDropdownElementMethods(element, ctx)
	local isMulti = ctx.isMulti
	local selectedList = ctx.selectedList
	local selected = ctx.selected
	local props = ctx.props
	local button = ctx.button
	local optionPool = ctx.optionPool
	local setSelected = ctx.setSelected
	local syncElementValue = ctx.syncElementValue
	local updateButtonText = ctx.updateButtonText
	local applyOptionVisual = ctx.applyOptionVisual

	function element:Set(value, skipCallback)
		local fireCallback = skipCallback ~= true
		if isMulti then
			if type(value) == "table" then
				setSelected(value, fireCallback)
			elseif value == nil then
				setSelected({}, fireCallback)
			else
				setSelected({ value }, fireCallback)
			end
			return
		end

		local pick = value
		if type(value) == "table" then
			pick = value[1]
		end
		if dropdownOptionsEqual(pick, element.Value) then
			return
		end
		setSelected(pick, fireCallback)
	end

	function element:SetValue(value, skipCallback)
		element:Set(value, skipCallback)
	end

	function element:Select(value)
		if isMulti then
			if type(value) == "table" then
				setSelected(value, true)
			elseif value == nil then
				setSelected({}, true)
			else
				local nextSelection = copyOptionList(selectedList)
				if not table.find(nextSelection, value) then
					table.insert(nextSelection, value)
				end
				setSelected(nextSelection, true)
			end
			return
		end
		setSelected(value, true)
	end

	function element:Refresh(values)
		element.Values = values or {}
		ctx.options = element.Values
		if isMulti then
			for index = #selectedList, 1, -1 do
				if not table.find(element.Values, selectedList[index]) then
					table.remove(selectedList, index)
				end
			end
			syncElementValue()
			updateButtonText()
			return
		end

		if element.Value ~= nil then
			local found = false
			for _, option in ipairs(element.Values) do
				if option == element.Value then
					found = true
					break
				end
			end
			if not found then
				setSelected(element.Values[1], false)
			end
		end
	end

	if props.Flag and not props.Ext then
		registerFlag(props.Flag, element)
	end

	registerAccentRefresher(function(color)
		if type(ctx.refreshOptionVisuals) == "function" then
			ctx.refreshOptionVisuals()
			return
		end
		for _, pooled in ipairs(optionPool) do
			if pooled.Visible and pooled.Parent then
				local dataIndex = pooled:GetAttribute("OptionIndex")
				if type(dataIndex) == "number" and type(ctx.getFilteredOption) == "function" then
					local option = ctx.getFilteredOption(dataIndex)
					if option ~= nil then
						applyOptionVisual(pooled, option)
					end
				end
			end
		end
	end)
end

local function formatDropdownItemCountLabel(visibleCount, totalCount, isFiltered)
	local function itemsWord(count)
		return count == 1 and "item" or "items"
	end
	if isFiltered then
		return string.format("%d of %d %s", visibleCount, totalCount, itemsWord(totalCount))
	end
	return string.format("%d %s", totalCount, itemsWord(totalCount))
end

local function getDropdownOptionDisplayText(option)
	if type(option) == "table" and type(option.Title) == "string" then
		return option.Title
	end
	return tostring(option)
end

local function buildDropdownFilteredOptions(values, filterText)
	local filtered = {}
	local filter = string.lower(filterText or "")
	for _, option in ipairs(values or {}) do
		local text = string.lower(getDropdownOptionDisplayText(option))
		if filter == "" or string.find(text, filter, 1, true) then
			table.insert(filtered, option)
		end
	end
	return filtered
end

local function getDropdownFirstVisibleIndex(canvasY)
	return math.max(1, math.floor((canvasY or 0) / DROPDOWN_ITEM_HEIGHT) + 1)
end

local function createDropdownMenuHost(button, props, filterText, populateOptions)
	closeActiveDropdown()
	ensureOverlayGuis(getGuiParent())

	local menuInset = 8
	local menuGap = 6

	local function getClampRect()
		local parent = getGuiParent()
		if parent then
			local gui = parent:FindFirstChild("SempatUI")
			local window = gui and gui:FindFirstChild("Window")
			if window and window.AbsoluteSize.X > 0 and window.AbsoluteSize.Y > 0 then
				return window.AbsolutePosition, window.AbsoluteSize
			end
		end
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
		return Vector2.new(0, 0), viewport
	end

	local function getMaxListHeight(chromeHeight)
		if not button or not button.Parent then
			return DROPDOWN_MAX_HEIGHT
		end
		local boundsPos, boundsSize = getClampRect()
		local buttonPos = button.AbsolutePosition
		local buttonSize = button.AbsoluteSize
		local below = boundsPos.Y + boundsSize.Y - menuInset - (buttonPos.Y + buttonSize.Y + menuGap) - chromeHeight
		local above = buttonPos.Y - menuGap - (boundsPos.Y + menuInset) - chromeHeight
		local available = math.max(below, above, DROPDOWN_ITEM_HEIGHT)
		return math.clamp(math.floor(available), DROPDOWN_ITEM_HEIGHT, DROPDOWN_MAX_HEIGHT)
	end

	local function placeMenu(overlayFrame, menuFrame, width)
		if not (overlayFrame and menuFrame and button) then
			return
		end
		if not overlayFrame.Parent or not menuFrame.Parent or not button.Parent then
			return
		end
		local origin = overlayFrame.AbsolutePosition
		local buttonPos = button.AbsolutePosition
		local buttonSize = button.AbsoluteSize
		local boundsPos, boundsSize = getClampRect()
		if type(width) ~= "number" or width < 1 then
			width = menuFrame.AbsoluteSize.X
		end
		if width < 1 then
			width = menuFrame.Size.X.Offset
		end
		local height = menuFrame.AbsoluteSize.Y
		if height < 1 then
			height = menuFrame.Size.Y.Offset
		end
		local minX = boundsPos.X + menuInset
		local maxX = boundsPos.X + boundsSize.X - width - menuInset
		local absX = buttonPos.X
		if absX + width > boundsPos.X + boundsSize.X - menuInset then
			absX = buttonPos.X + buttonSize.X - width
		end
		absX = math.clamp(absX, minX, math.max(minX, maxX))
		local belowY = buttonPos.Y + buttonSize.Y + menuGap
		local aboveY = buttonPos.Y - menuGap - height
		local minY = boundsPos.Y + menuInset
		local maxBottom = boundsPos.Y + boundsSize.Y - menuInset
		local absY = belowY
		if belowY + height > maxBottom then
			if aboveY >= minY then
				absY = aboveY
			else
				absY = math.max(minY, maxBottom - height)
			end
		end
		menuFrame.Position = UDim2.fromOffset(absX - origin.X, absY - origin.Y)
	end

	local _, boundsSize = getClampRect()
	local maxWidth = math.max(120, boundsSize.X - menuInset * 2)
	local menuWidth = math.min(math.max(button.AbsoluteSize.X, 180), maxWidth)
	local menuHeight = DROPDOWN_SEARCH_HEIGHT + 8

	local overlay = new("Frame", {
		Name = "DropdownOverlay",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
		Parent = DropdownGui,
	})
	activeDropdown = overlay

	local backdrop = new("TextButton", {
		Name = "Backdrop",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 1,
		Parent = overlay,
	})
	connectSignal(backdrop.Activated, closeActiveDropdown)

	local menu = new("Frame", {
		Name = "DropdownMenu",
		BackgroundColor3 = THEME.dropdownMenu,
		BorderSizePixel = 0,
		Size = UDim2.new(0, menuWidth, 0, menuHeight),
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = overlay,
	})
	placeMenu(overlay, menu, menuWidth)
	corner(menu, DROPDOWN_MENU_CORNER)
	stroke(menu, THEME.stroke, 0.3)
	padding(menu, 8, 8, 8, 8)

	local menuLayout = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
		Parent = menu,
	})

	local searchEnabled = props.Search == true or props.SearchBarEnabled == true
	local menuSearchBox
	if searchEnabled then
		menuSearchBox = new("TextBox", {
			Name = "SearchBox",
			BackgroundColor3 = THEME.dropdownSearch,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, DROPDOWN_SEARCH_HEIGHT),
			Font = Enum.Font.Gotham,
			TextSize = 13,
			PlaceholderText = "Search...",
			PlaceholderColor3 = THEME.muted,
			TextColor3 = THEME.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = filterText or "",
			ClearTextOnFocus = false,
			LayoutOrder = 1,
			Parent = menu,
		})
		corner(menuSearchBox, 8)
		stroke(menuSearchBox, THEME.stroke, 0.55)
		padding(menuSearchBox, 0, 0, 12, 12)
	end

	local menuItemCount = new("TextLabel", {
		Name = "ItemCount",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, DROPDOWN_COUNT_HEIGHT),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextColor3 = THEME.muted,
		Text = "",
		LayoutOrder = searchEnabled and 2 or 1,
		Parent = menu,
	})
	padding(menuItemCount, 0, 0, 2, 12)
	registerThemeTarget(menuItemCount, "muted")

	local menuScroll = new("ScrollingFrame", {
		Name = "OptionsScroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		CanvasSize = UDim2.new(),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = THEME.accent,
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		LayoutOrder = searchEnabled and 3 or 2,
		Parent = menu,
	})

	local menuList = new("Frame", {
		Name = "OptionsList",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = false,
		Parent = menuScroll,
	})

	local function syncMenuSize()
		local pad = menu:FindFirstChildOfClass("UIPadding")
		local padY = 16
		if pad then
			padY = pad.PaddingTop.Offset + pad.PaddingBottom.Offset
		end
		local searchH = searchEnabled and (DROPDOWN_SEARCH_HEIGHT + 4) or 0
		local countH = menuItemCount and (DROPDOWN_COUNT_HEIGHT + DROPDOWN_COUNT_GAP) or 0
		local listH = menuScroll.Size.Y.Offset
		menu.Size = UDim2.new(0, menuWidth, 0, padY + searchH + countH + listH)
		placeMenu(overlay, menu, menuWidth)
	end

	connectSignal(menuLayout:GetPropertyChangedSignal("AbsoluteContentSize"), syncMenuSize)
	connectSignal(menuScroll:GetPropertyChangedSignal("Size"), syncMenuSize)
	syncMenuSize()

	if menuSearchBox then
		connectSignal(menuSearchBox:GetPropertyChangedSignal("Text"), function()
			populateOptions(menuSearchBox.Text)
		end)
		task.defer(function()
			if menuSearchBox and menuSearchBox.Parent then
				menuSearchBox:CaptureFocus()
			end
		end)
	end

	return menuList, menuScroll, menuSearchBox, menuWidth, menuItemCount, syncMenuSize, getMaxListHeight
end

local function buildDropdown(contentParent, props, scrollFrame)
	props = props or {}
	local options = props.Options or props.Values or {}
	local isMulti, selected, selectedList = parseDropdownSelection(props, options)
	local keybindConfig = SempatLibrary._parseMergedKeybindOptions(props, false)

	local card, _, _, right = createElementCard(
		contentParent,
		props.Name or props.Title,
		props.Content or props.Desc,
		keybindConfig and 180 or nil
	)

	local button
	local menuAnchor
	local keyButton
	local applyCapsuleVisuals

	if keybindConfig then
		local capsule
		capsule, keyButton, applyCapsuleVisuals = SempatLibrary._createUnifiedKeybindCapsule(right, {
			height = 32,
			cornerRadius = 8,
			keyHeight = 24,
			minKeyWidth = 34,
			maxKeyWidth = 66,
			padX = 3,
			padRight = 3,
			gap = 3,
			strokeTransparency = 0.45,
		})
		menuAnchor = capsule

		button = new("TextButton", {
			Name = "DropdownButton",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(96, 26),
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			TextColor3 = THEME.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "  "
				.. (isMulti and formatMultiDropdownText(selectedList) or tostring(selected or "Select")),
			AutoButtonColor = false,
			LayoutOrder = 3,
			Parent = capsule,
		})
		padding(button, 0, 0, 0, 18)
	else
		button = new("TextButton", {
			Name = "DropdownButton",
			BackgroundColor3 = THEME.dropdownSearch,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.new(1, 0, 0, 32),
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			TextColor3 = THEME.text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "  "
				.. (isMulti and formatMultiDropdownText(selectedList) or tostring(selected or "Select")),
			AutoButtonColor = false,
			Parent = right,
		})
		corner(button, 8)
		local buttonStroke = stroke(button, THEME.stroke, 0.45)
		registerThemeTarget(button, "dropdownSearch")
		registerThemeTarget(buttonStroke, "stroke")
		menuAnchor = button
	end

	local chevron = createLucideImage(button, LUCIDE_ICONS.chevronDown, {
		name = "Chevron",
		anchorPoint = Vector2.new(0.5, 0.5),
		position = UDim2.new(1, -10, 0.5, 0),
		size = 12,
		color = THEME.muted,
	})
	registerThemeTarget(chevron, "muted")
	registerThemeRefresher(function()
		if button.Parent then
			button.TextColor3 = THEME.text
		end
	end)

	local element = {
		Value = isMulti and copyOptionList(selectedList) or selected,
		CurrentOption = isMulti and copyOptionList(selectedList) or selected,
		Values = options,
		Type = "Dropdown",
	}

	local optionPool = {}
	local menuList
	local menuScroll
	local menuSearchBox
	local menuItemCount
	local menuWidth = math.max(200, 220)
	local syncMenuSize
	local getMaxListHeight
	local filteredOptions = {}
	local scrollConnection
	local virtualSyncScheduled = false
	local lastPopulateFilter

	local function updateButtonText()
		if isMulti then
			button.Text = "  " .. formatMultiDropdownText(selectedList)
		else
			button.Text = "  " .. tostring(element.Value or "Select")
		end
	end

	local function syncElementValue()
		if isMulti then
			element.Value = copyOptionList(selectedList)
			element.CurrentOption = copyOptionList(selectedList)
		else
			element.Value = selected
			element.CurrentOption = selected
		end
	end

	local function fireSelectionCallback()
		if isMulti then
			safeCallback(props.Callback, copyOptionList(selectedList))
		else
			safeCallback(props.Callback, element.Value)
		end
		notifyConfigurationChanged()
	end

	local function applyOptionVisual(item, option)
		local displayText = getDropdownOptionDisplayText(option)
		local picked
		if isMulti then
			picked = table.find(selectedList, option) ~= nil
		else
			picked = dropdownOptionsEqual(option, selected) or dropdownOptionsEqual(option, element.Value)
		end
		item:SetAttribute("OptionSelected", picked)
		item.BackgroundTransparency = picked and 0 or 1
		item.TextColor3 = picked and appliedAccentColor or THEME.text
		item.Text = (picked and "✓ " or "  ") .. displayText
	end

	local function refreshVisibleSlots(firstIndex)
		if not menuList then
			return
		end
		firstIndex = firstIndex or getDropdownFirstVisibleIndex(menuScroll and menuScroll.CanvasPosition.Y or 0)
		for slot = 1, DROPDOWN_VISIBLE_SLOTS do
			local item = optionPool[slot]
			if not item then
				continue
			end
			local dataIndex = firstIndex + slot - 1
			local option = filteredOptions[dataIndex]
			if option ~= nil then
				item.Position = UDim2.new(0, 0, 0, (dataIndex - 1) * DROPDOWN_ITEM_HEIGHT)
				item:SetAttribute("OptionIndex", dataIndex)
				applyOptionVisual(item, option)
				item.Visible = true
			else
				item.Visible = false
			end
		end
	end

	local function updateDropdownScrollLayout()
		if not menuScroll or not menuList then
			return
		end
		local contentHeight = #filteredOptions * DROPDOWN_ITEM_HEIGHT
		local chromeHeight = 16 + DROPDOWN_COUNT_HEIGHT + DROPDOWN_COUNT_GAP
		if props.Search == true or props.SearchBarEnabled == true then
			chromeHeight = chromeHeight + DROPDOWN_SEARCH_HEIGHT + 4
		end
		local maxListHeight = DROPDOWN_MAX_HEIGHT
		if type(getMaxListHeight) == "function" then
			maxListHeight = getMaxListHeight(chromeHeight)
		end
		local viewportHeight = math.min(contentHeight, maxListHeight)
		menuList.Size = UDim2.new(1, 0, 0, math.max(0, contentHeight))
		menuScroll.CanvasSize = UDim2.new(0, 0, 0, math.max(0, contentHeight))
		menuScroll.Size = UDim2.new(1, 0, 0, viewportHeight)
		if syncMenuSize then
			syncMenuSize()
		end
	end

	local function scheduleVirtualSync()
		if virtualSyncScheduled then
			return
		end
		virtualSyncScheduled = true
		task.defer(function()
			virtualSyncScheduled = false
			if menuScroll and menuScroll.Parent then
				refreshVisibleSlots()
			end
		end)
	end

	local function scrollToSelectedOption()
		if not menuScroll or isMulti or #filteredOptions == 0 then
			return
		end
		local target = element.Value
		for index, option in ipairs(filteredOptions) do
			if dropdownOptionsEqual(option, target) then
				local y = math.max(0, (index - 1) * DROPDOWN_ITEM_HEIGHT)
				local viewport = menuScroll.AbsoluteSize.Y
				local maxY = math.max(0, #filteredOptions * DROPDOWN_ITEM_HEIGHT - viewport)
				menuScroll.CanvasPosition = Vector2.new(0, math.min(y, maxY))
				break
			end
		end
	end

	local function detachVirtualPool()
		for slot = 1, DROPDOWN_VISIBLE_SLOTS do
			local item = optionPool[slot]
			if item then
				item.Parent = nil
			end
		end
	end

	local function disconnectDropdownScroll()
		if scrollConnection then
			scrollConnection:Disconnect()
			scrollConnection = nil
		end
	end

	local function setSelected(value, fireCallback)
		if isMulti then
			if type(value) == "table" then
				selectedList = normalizeMultiSelection(value, element.Values)
			elseif value == nil then
				table.clear(selectedList)
			else
				selectedList = { value }
			end
			syncElementValue()
			updateButtonText()
			if fireCallback then
				fireSelectionCallback()
			end
			return
		end

		selected = value
		syncElementValue()
		updateButtonText()
		if fireCallback then
			fireSelectionCallback()
		end
	end

	local function toggleMultiOption(option)
		local index = table.find(selectedList, option)
		if index then
			table.remove(selectedList, index)
		else
			table.insert(selectedList, option)
		end
		syncElementValue()
		updateButtonText()
		fireSelectionCallback()
	end

	local function ensureVirtualPool()
		for slot = 1, DROPDOWN_VISIBLE_SLOTS do
			if not optionPool[slot] then
				local item = createDropdownOptionButton()
				item.Name = "OptionSlot" .. tostring(slot)
				connectSignal(item.Activated, function()
					local dataIndex = item:GetAttribute("OptionIndex")
					if type(dataIndex) ~= "number" then
						return
					end
					local value = filteredOptions[dataIndex]
					if value == nil then
						return
					end
					if isMulti then
						toggleMultiOption(value)
						refreshVisibleSlots(getDropdownFirstVisibleIndex(menuScroll.CanvasPosition.Y))
					else
						setSelected(value, true)
						closeActiveDropdown()
					end
				end)
				optionPool[slot] = item
			end
			optionPool[slot].Parent = menuList
		end
	end

	local function populateOptions(filterText)
		if not menuList then
			return
		end

		local filter = filterText or ""
		if filter ~= lastPopulateFilter then
			lastPopulateFilter = filter
			if menuScroll then
				menuScroll.CanvasPosition = Vector2.new(0, 0)
			end
		end

		filteredOptions = buildDropdownFilteredOptions(element.Values, filter)
		local matchCount = #filteredOptions

		if menuItemCount then
			local total = #element.Values
			menuItemCount.Text = formatDropdownItemCountLabel(matchCount, total, filter ~= "")
		end

		ensureVirtualPool()
		updateDropdownScrollLayout()
		refreshVisibleSlots()
	end

	local function renderMenu(filterText)
		disconnectDropdownScroll()

		menuList, menuScroll, menuSearchBox, menuWidth, menuItemCount, syncMenuSize, getMaxListHeight = createDropdownMenuHost(
			menuAnchor,
			props,
			filterText,
			populateOptions
		)

		lastPopulateFilter = nil
		populateOptions(filterText)
		scrollToSelectedOption()
		refreshVisibleSlots(getDropdownFirstVisibleIndex(menuScroll.CanvasPosition.Y))

		scrollConnection = connectSignal(menuScroll:GetPropertyChangedSignal("CanvasPosition"), scheduleVirtualSync)

		activeDropdownOnClose = function()
			disconnectDropdownScroll()
			detachVirtualPool()
		end
	end

	connectSignal(button.Activated, function()
		dropdownOpening = true
		task.defer(function()
			renderMenu()
			task.defer(function()
				dropdownOpening = false
			end)
		end)
	end)

	bindDropdownElementMethods(element, {
		isMulti = isMulti,
		selectedList = selectedList,
		selected = selected,
		props = props,
		button = button,
		optionPool = optionPool,
		options = options,
		setSelected = setSelected,
		syncElementValue = syncElementValue,
		updateButtonText = updateButtonText,
		applyOptionVisual = applyOptionVisual,
		refreshOptionVisuals = function()
			refreshVisibleSlots(getDropdownFirstVisibleIndex(menuScroll and menuScroll.CanvasPosition.Y or 0))
		end,
		getFilteredOption = function(dataIndex)
			return filteredOptions[dataIndex]
		end,
	})

	if keybindConfig and keyButton then
		SempatLibrary._attachKeybind({
			host = card,
			button = keyButton,
			element = element,
			props = props,
			config = keybindConfig,
			applyVisuals = applyCapsuleVisuals,
			onTrigger = function()
				if isMulti then
					if activeDropdown and activeDropdown.Parent then
						closeActiveDropdown()
					else
						renderMenu()
					end
					return
				end
				local values = element.Values
				if type(values) ~= "table" or #values == 0 then
					return
				end
				local currentIdx = 0
				for idx, option in ipairs(values) do
					if dropdownOptionsEqual(option, element.Value) then
						currentIdx = idx
						break
					end
				end
				local nextIdx = (currentIdx % #values) + 1
				element:Set(values[nextIdx])
			end,
		})
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local function buildButton(contentParent, props, scrollFrame)
	props = props or {}
	local title = props.Name or props.Title or "Button"
	local bgColor = resolveElementColor(props.Color) or appliedAccentColor
	local hoverColor = resolveElementColor(props.HoverColor) or darkenColor(bgColor, 0.88)
	local textColor = resolveElementColor(props.TextColor) or getButtonTextColor()
	local keybindConfig = SempatLibrary._parseMergedKeybindOptions(props, true)

	local inSheet = isGroupedSheetParent(contentParent)
	local host = contentParent
	local buttonSize = UDim2.new(1, 0, 0, 38)
	local container
	if inSheet then
		local row = new("Frame", {
			Name = "ButtonRow",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 54),
			Parent = contentParent,
		})
		padding(row, 8, 8, 14, 14)
		attachSheetRowDivider(row)
		host = row
		if keybindConfig then
			container = new("Frame", {
				Name = "ButtonContainer",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				Parent = row,
			})
			host = container
		end
		buttonSize = UDim2.fromScale(1, 1)
	elseif keybindConfig then
		container = new("Frame", {
			Name = "ButtonContainer",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 40),
			Parent = contentParent,
		})
		host = container
		buttonSize = UDim2.fromScale(1, 1)
	end

	local button = new("TextButton", {
		Name = "Button",
		BackgroundColor3 = bgColor,
		BorderSizePixel = 0,
		Size = buttonSize,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = textColor,
		Text = title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoButtonColor = false,
		ZIndex = 1,
		Parent = host,
	})
	corner(button, CARD_CORNER)

	local element = {
		_color = bgColor,
		_hoverColor = hoverColor,
		_textColor = textColor,
	}

	local keybindController

	local function applyButtonColor(color)
		element._color = color
		element._hoverColor = resolveElementColor(props.HoverColor) or darkenColor(color, 0.88)
		element._textColor = resolveElementColor(props.TextColor) or getButtonTextColor()
		button.BackgroundColor3 = color
		button.TextColor3 = element._textColor
		if keybindController and type(keybindController.RefreshVisuals) == "function" then
			keybindController:RefreshVisuals()
		end
	end

	connectSignal(button.MouseEnter, function()
		button.BackgroundColor3 = element._hoverColor
	end)
	connectSignal(button.MouseLeave, function()
		button.BackgroundColor3 = element._color
	end)

	connectSignal(button.Activated, function()
		safeCallback(props.Callback)
	end)

	function element:Set(data)
		if type(data) ~= "table" then
			return
		end
		if data.Name or data.Title then
			button.Text = data.Name or data.Title
		end
		if data.Color ~= nil then
			applyButtonColor(resolveElementColor(data.Color) or appliedAccentColor)
		end
	end

	if keybindConfig and container then
		local buttonPad = padding(button, 0, 0, 12, 56)
		local keyButton = new("TextButton", {
			Name = "KeybindBadge",
			BackgroundColor3 = Color3.fromRGB(16, 18, 24),
			BackgroundTransparency = 0.72,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.new(0, 0, 0, 24),
			AutomaticSize = Enum.AutomaticSize.X,
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = textColor,
			Text = "None",
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoButtonColor = false,
			ZIndex = 2,
			Parent = container,
		})
		corner(keyButton, 6)
		local keyStroke = stroke(keyButton, Color3.fromRGB(16, 18, 24), 0.6)
		padding(keyButton, 0, 0, 8, 8)
		new("UISizeConstraint", {
			MinSize = Vector2.new(34, 24),
			MaxSize = Vector2.new(82, 24),
			Parent = keyButton,
		})

		local function syncButtonLabelReserve()
			if buttonPad.Parent and keyButton.Parent then
				buttonPad.PaddingRight = UDim.new(0, math.max(48, math.ceil(keyButton.AbsoluteSize.X) + 16))
			end
		end
		connectSignal(keyButton:GetPropertyChangedSignal("AbsoluteSize"), syncButtonLabelReserve)
		task.defer(syncButtonLabelReserve)

		keybindController = SempatLibrary._attachKeybind({
			host = container,
			button = keyButton,
			element = element,
			props = props,
			config = keybindConfig,
			applyVisuals = function(state)
				if not keyButton.Parent then
					return
				end
				keyButton.Text = state.displayText
				if state.listening then
					keyButton.BackgroundColor3 = THEME.card
					keyButton.BackgroundTransparency = 0
					keyButton.TextColor3 = appliedAccentColor
					keyButton.TextTransparency = 0
					keyStroke.Color = appliedAccentColor
					keyStroke.Transparency = 0.1
				else
					local c = element._color or appliedAccentColor
					local lum = (0.299 * c.R) + (0.587 * c.G) + (0.114 * c.B)
					local isBright = lum > 0.52
					keyButton.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
					if state.hovered then
						keyButton.BackgroundTransparency = isBright and 0.64 or 0.48
					else
						keyButton.BackgroundTransparency = isBright and 0.74 or 0.60
					end
					keyButton.TextColor3 = element._textColor or getButtonTextColor()
					keyButton.TextTransparency = state.keyCode and 0 or 0.35
					keyStroke.Color = isBright and Color3.fromRGB(16, 18, 24) or Color3.fromRGB(255, 255, 255)
					keyStroke.Transparency = isBright and 0.60 or 0.76
				end
				syncButtonLabelReserve()
			end,
			onTrigger = function()
				if button.Parent then
					button.BackgroundColor3 = element._hoverColor
					task.delay(0.12, function()
						if button.Parent then
							button.BackgroundColor3 = element._color
						end
					end)
				end
				safeCallback(props.Callback)
			end,
		})
	end

	local usesThemeAccent = props.Color == nil
		or (type(props.Color) == "string" and string.lower(props.Color) == "accent")
	if usesThemeAccent then
		registerAccentRefresher(function(color)
			if button.Parent then
				applyButtonColor(color)
			end
		end)
		registerThemeRefresher(function()
			if button.Parent then
				element._textColor = getButtonTextColor()
				button.TextColor3 = element._textColor
				if keybindController and type(keybindController.RefreshVisuals) == "function" then
					keybindController:RefreshVisuals()
				end
			end
		end)
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local function buildInput(contentParent, props, scrollFrame)
	local card, _, _, right = createElementCard(contentParent, props.Name or props.Title, props.Content or props.Desc)

	local box = new("TextBox", {
		Name = "Input",
		BackgroundColor3 = THEME.sidebar,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 30),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = THEME.text,
		PlaceholderColor3 = THEME.muted,
		PlaceholderText = props.PlaceholderText or props.Placeholder or "",
		Text = props.CurrentValue or props.Value or "",
		ClearTextOnFocus = false,
		Parent = right,
	})
	corner(box, 6)
	local boxStroke = stroke(box, THEME.stroke, 0.4)
	registerThemeTarget(box, "inputBg")
	registerThemeTarget(boxStroke, "stroke")
	registerThemeRefresher(function()
		if box.Parent then
			box.TextColor3 = THEME.text
			box.PlaceholderColor3 = THEME.muted
		end
	end)

	local element = {
		CurrentValue = box.Text,
		Value = box.Text,
		Type = "Input",
	}

	connectSignal(box:GetPropertyChangedSignal("Text"), function()
		element.CurrentValue = box.Text
		element.Value = box.Text
		safeCallback(props.Callback, box.Text)
		notifyConfigurationChanged()
	end)

	function element:GetValue()
		return box.Text
	end

	function element:Set(text, skipCallback)
		box.Text = tostring(text or "")
		element.CurrentValue = box.Text
		element.Value = box.Text
		if skipCallback ~= true then
			safeCallback(props.Callback, box.Text)
			notifyConfigurationChanged()
		end
	end

	function element:SetValue(text, skipCallback)
		element:Set(text, skipCallback)
	end

	if props.Flag and not props.Ext then
		registerFlag(props.Flag, element)
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

function SempatLibrary._buildKeybind(contentParent, props, scrollFrame)
	props = props or {}
	local GuiService = getService("GuiService")
	local card, _, _, right = createElementCard(
		contentParent,
		props.Name or props.Title or "Keybind",
		props.Content or props.Desc
	)

	local resolveKeyCode = SempatLibrary._resolveKeyCode

	local initialInput = props.CurrentKeybind
	if initialInput == nil then
		initialInput = props.Value
	end
	if initialInput == nil then
		initialInput = props.CurrentValue
	end
	local currentKeyCode, currentKeyName = resolveKeyCode(initialInput)
	local listening = false
	local hovered = false

	local button = new("TextButton", {
		Name = "KeybindButton",
		BackgroundColor3 = THEME.dropdownSearch,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 30),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = currentKeyCode and THEME.text or THEME.muted,
		Text = currentKeyName,
		AutoButtonColor = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = right,
	})
	corner(button, 6)
	local buttonStroke = stroke(button, THEME.stroke, 0.4)

	local function applyVisuals()
		if not button.Parent then
			return
		end
		if listening then
			button.Text = "Press key..."
			button.TextColor3 = appliedAccentColor
			button.BackgroundColor3 = THEME.cardHover
			buttonStroke.Color = appliedAccentColor
			buttonStroke.Transparency = 0.15
		else
			button.Text = currentKeyName
			button.TextColor3 = currentKeyCode and THEME.text or THEME.muted
			button.BackgroundColor3 = hovered and THEME.cardHover or THEME.dropdownSearch
			buttonStroke.Color = THEME.stroke
			buttonStroke.Transparency = 0.4
		end
	end

	local function stopListening()
		if not listening then
			return
		end
		listening = false
		if SempatLibrary._activeKeybindCancel == stopListening then
			SempatLibrary._activeKeybindCancel = nil
			SempatLibrary._listeningKeybind = false
		end
		applyVisuals()
	end

	local element = {
		CurrentKeybind = currentKeyName,
		Type = "Keybind",
	}

	function element:GetValue()
		return element.CurrentKeybind
	end

	function element:Set(newKey, skipCallback)
		stopListening()
		local nextCode, nextName = resolveKeyCode(newKey)
		currentKeyCode = nextCode
		currentKeyName = nextName
		element.CurrentKeybind = currentKeyName
		applyVisuals()
		if skipCallback ~= true then
			if props.CallOnChange == true then
				safeCallback(props.Callback, currentKeyName, currentKeyCode)
			end
			if type(props.OnChange) == "function" then
				safeCallback(props.OnChange, currentKeyName, currentKeyCode)
			elseif type(props.ChangedCallback) == "function" then
				safeCallback(props.ChangedCallback, currentKeyName, currentKeyCode)
			end
		end
	end

	function element:SetValue(newKey, skipCallback)
		element:Set(newKey, skipCallback)
	end

	connectSignal(button.MouseEnter, function()
		hovered = true
		applyVisuals()
	end)
	connectSignal(button.MouseLeave, function()
		hovered = false
		applyVisuals()
	end)
	connectSignal(button.Activated, function()
		if listening then
			stopListening()
			return
		end
		if type(SempatLibrary._activeKeybindCancel) == "function" then
			pcall(SempatLibrary._activeKeybindCancel)
		end
		listening = true
		SempatLibrary._listeningKeybind = true
		SempatLibrary._activeKeybindCancel = stopListening
		applyVisuals()
	end)

	local inputConn
	inputConn = connectSignal(UserInputService.InputBegan, function(input, processed)
		if not card.Parent then
			stopListening()
			if inputConn then
				inputConn:Disconnect()
				inputConn = nil
			end
			return
		end

		if listening then
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if input.KeyCode == Enum.KeyCode.Unknown then
				return
			end
			SempatLibrary._lastCapturedInput = input
			task.defer(function()
				if SempatLibrary._lastCapturedInput == input then
					SempatLibrary._lastCapturedInput = nil
				end
			end)
			if input.KeyCode == Enum.KeyCode.Escape then
				stopListening()
				return
			end
			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
				element:Set("None")
				return
			end
			element:Set(input.KeyCode)
			return
		end

		if SempatLibrary._listeningKeybind or SempatLibrary._lastCapturedInput == input then
			return
		end
		if not currentKeyCode then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode ~= currentKeyCode then
			return
		end
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if GuiService and GuiService.MenuIsOpen then
			return
		end
		if processed and props.IgnoreGameProcessed ~= true then
			return
		end
		if props.CallOnChange == true then
			return
		end

		if props.HoldToInteract == true then
			local stateConn
			stateConn = connectSignal(input.Changed, function(prop)
				if prop == "UserInputState" and input.UserInputState == Enum.UserInputState.End then
					if stateConn then
						stateConn:Disconnect()
						stateConn = nil
					end
					safeCallback(props.Callback, false)
				end
			end)
			safeCallback(props.Callback, true)
		else
			safeCallback(props.Callback, currentKeyName)
		end
	end)

	connectSignal(card.Destroying, function()
		stopListening()
		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end
	end)

	registerThemeRefresher(function()
		if button.Parent then
			applyVisuals()
		end
	end)
	registerAccentRefresher(function()
		if button.Parent then
			applyVisuals()
		end
	end)

	if props.Flag and not props.Ext then
		registerFlag(props.Flag, element)
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local function buildParagraph(contentParent, props, scrollFrame)
	local inSheet = isGroupedSheetParent(contentParent)
	local frame = new("Frame", {
		Name = "Paragraph",
		BackgroundColor3 = THEME.card,
		BackgroundTransparency = inSheet and 1 or 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = contentParent,
	})
	if inSheet then
		attachSheetRowDivider(frame)
	else
		corner(frame, CARD_CORNER)
		local pStroke = stroke(frame, THEME.stroke, 0.3)
		registerThemeTarget(frame, "card")
		registerThemeTarget(pStroke, "stroke")
	end
	padding(frame, 12, 12, 14, 14)

	local titleLabel = new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.text,
		Text = props.Title or props.Name or "Paragraph",
		Parent = frame,
	})
	registerThemeTarget(titleLabel, "text")

	local contentLabel = new("TextLabel", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 22),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = THEME.muted,
		Text = props.Content or props.Desc or "",
		Parent = frame,
	})
	registerThemeTarget(contentLabel, "muted")

	local element = {}

	function element:Set(data)
		if type(data) ~= "table" then
			return
		end
		local changed = false
		if data.Title ~= nil then
			if titleLabel.Text ~= data.Title then
				titleLabel.Text = data.Title
				changed = true
			end
		end
		if data.Content ~= nil then
			if contentLabel.Text ~= data.Content then
				contentLabel.Text = data.Content
				changed = true
			end
		elseif data.Desc ~= nil then
			if contentLabel.Text ~= data.Desc then
				contentLabel.Text = data.Desc
				changed = true
			end
		end
		if changed then
			scheduleCanvasUpdate(scrollFrame)
		end
	end

	function element:SetTitle(title)
		local nextTitle = title or ""
		if titleLabel.Text ~= nextTitle then
			titleLabel.Text = nextTitle
			scheduleCanvasUpdate(scrollFrame)
		end
	end

	function element:SetDesc(desc)
		local nextDesc = desc or ""
		if contentLabel.Text ~= nextDesc then
			contentLabel.Text = nextDesc
			scheduleCanvasUpdate(scrollFrame)
		end
	end

	function element:SetValue(data)
		element:Set(data)
	end

	function element:Destroy()
		if frame.Parent then
			frame:Destroy()
		end
		scheduleCanvasUpdate(scrollFrame)
	end

	element.Frame = frame

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local function normalizeImageAlign(value)
	if type(value) == "string" then
		local lower = string.lower(trimText(value))
		if lower == "center" or lower == "centre" or lower == "middle" then
			return "center"
		end
		if lower == "right" then
			return "right"
		end
	end
	return "left"
end

local function buildImage(contentParent, props, scrollFrame)
	props = props or {}
	local imageSize = tonumber(props.ImageSize) or 150
	if imageSize < 1 then
		imageSize = 150
	end
	local imageAlign = normalizeImageAlign(props.ImageAlign or props.Align)

	local inSheet = isGroupedSheetParent(contentParent)
	local frame = new("Frame", {
		Name = props.Name or "Image",
		BackgroundColor3 = THEME.card,
		BackgroundTransparency = inSheet and 1 or 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = contentParent,
	})
	if not inSheet then
		corner(frame, CARD_CORNER)
		local frameStroke = stroke(frame, THEME.stroke, 0.3)
		registerThemeTarget(frame, "card")
		registerThemeTarget(frameStroke, "stroke")
	end
	padding(frame, 12, 12, 14, 14)

	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = frame,
	})
	if inSheet then
		local divWrap = new("Frame", {
			Name = "RowDivider",
			BackgroundColor3 = THEME.stroke,
			BackgroundTransparency = 0.52,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, 1),
			LayoutOrder = 99,
			Parent = frame,
		})
		registerThemeTarget(divWrap, "stroke")
	end

	local titleText = props.Title or props.Name or "Image"
	local titleLabel = new("TextLabel", {
		Name = "Title",
		LayoutOrder = 1,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.text,
		Text = titleText,
		Visible = titleText ~= "",
		Parent = frame,
	})
	registerThemeTarget(titleLabel, "text")

	local initialImage = props.Image or ""
	local imageHost = new("Frame", {
		Name = "ImageHost",
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, initialImage ~= "" and imageSize or 0),
		Visible = initialImage ~= "",
		Parent = frame,
	})

	local imageLabel = new("ImageLabel", {
		Name = "Preview",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(imageSize, imageSize),
		ScaleType = Enum.ScaleType.Fit,
		Image = initialImage,
		Visible = initialImage ~= "",
		Parent = imageHost,
	})
	corner(imageLabel, 8)

	local descText = props.Description or props.Desc or props.Content or ""
	local descLabel = new("TextLabel", {
		Name = "Description",
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = THEME.muted,
		Text = descText,
		Visible = descText ~= "",
		Parent = frame,
	})
	registerThemeTarget(descLabel, "muted")

	local function applyImageAlign(align)
		imageAlign = normalizeImageAlign(align)
		if imageAlign == "center" then
			imageLabel.AnchorPoint = Vector2.new(0.5, 0)
			imageLabel.Position = UDim2.new(0.5, 0, 0, 0)
		elseif imageAlign == "right" then
			imageLabel.AnchorPoint = Vector2.new(1, 0)
			imageLabel.Position = UDim2.new(1, 0, 0, 0)
		else
			imageLabel.AnchorPoint = Vector2.new(0, 0)
			imageLabel.Position = UDim2.new(0, 0, 0, 0)
		end
	end

	local function syncImageVisibility()
		local hasImage = type(imageLabel.Image) == "string" and imageLabel.Image ~= ""
		imageLabel.Visible = hasImage
		imageHost.Visible = hasImage
		imageHost.Size = UDim2.new(1, 0, 0, hasImage and imageSize or 0)
	end

	local function setImageSize(size)
		local nextSize = tonumber(size) or imageSize
		if nextSize < 1 then
			nextSize = 150
		end
		imageSize = nextSize
		imageLabel.Size = UDim2.fromOffset(imageSize, imageSize)
		if imageHost.Visible then
			imageHost.Size = UDim2.new(1, 0, 0, imageSize)
		end
	end

	applyImageAlign(imageAlign)

	local element = {}

	function element:Set(data)
		if type(data) ~= "table" then
			return
		end
		if data.Title ~= nil then
			titleLabel.Text = data.Title
			titleLabel.Visible = data.Title ~= ""
		end
		if data.Image ~= nil then
			imageLabel.Image = data.Image
			syncImageVisibility()
		end
		if data.ImageSize ~= nil then
			setImageSize(data.ImageSize)
		end
		if data.ImageAlign ~= nil or data.Align ~= nil then
			applyImageAlign(data.ImageAlign or data.Align)
		end
		local desc = data.Description
		if desc == nil and data.Desc ~= nil then
			desc = data.Desc
		end
		if desc == nil and data.Content ~= nil then
			desc = data.Content
		end
		if desc ~= nil then
			descLabel.Text = desc
			descLabel.Visible = desc ~= ""
		end
		scheduleCanvasUpdate(scrollFrame)
	end

	function element:SetTitle(title)
		titleLabel.Text = title or ""
		titleLabel.Visible = titleLabel.Text ~= ""
		scheduleCanvasUpdate(scrollFrame)
	end

	function element:SetDesc(desc)
		descLabel.Text = desc or ""
		descLabel.Visible = descLabel.Text ~= ""
		scheduleCanvasUpdate(scrollFrame)
	end

	function element:SetValue(data)
		element:Set(data)
	end

	scheduleCanvasUpdate(scrollFrame)
	return element
end

local function bindElementCreators(api, getParent, scrollFrame)
	function api:CreateToggle(props)
		return buildToggle(getParent(), props, scrollFrame)
	end
	api.Toggle = api.CreateToggle

	function api:CreateSlider(props)
		return buildSlider(getParent(), props, scrollFrame)
	end
	api.Slider = api.CreateSlider

	function api:CreateDropdown(props)
		return buildDropdown(getParent(), props, scrollFrame)
	end
	api.Dropdown = api.CreateDropdown

	function api:CreateButton(props)
		return buildButton(getParent(), props, scrollFrame)
	end
	api.Button = api.CreateButton

	function api:CreateInput(props)
		return buildInput(getParent(), props, scrollFrame)
	end
	api.Input = api.CreateInput

	function api:CreateKeybind(props)
		return SempatLibrary._buildKeybind(getParent(), props, scrollFrame)
	end
	api.Keybind = api.CreateKeybind

	function api:CreateParagraph(props)
		return buildParagraph(getParent(), props, scrollFrame)
	end
	api.Paragraph = api.CreateParagraph

	function api:CreateImage(props)
		return buildImage(getParent(), props or {}, scrollFrame)
	end
	api.Image = api.CreateImage
end

local function createSection(contentParent, title, scrollFrame)
	local section = new("Frame", {
		Name = "Section_" .. (title or "Section"),
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = contentParent,
	})

	local layout = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = section,
	})

	local header = new("TextButton", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, SECTION_HEADER_HEIGHT),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.muted,
		Text = string.upper(title or "Section"),
		AutoButtonColor = false,
		LayoutOrder = 1,
		Parent = section,
	})
	registerThemeTarget(header, "muted")

	local accent = new("Frame", {
		BackgroundColor3 = THEME.accent,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 0, 14),
		Position = UDim2.new(0, 0, 0.5, -7),
		Parent = header,
	})
	corner(accent, 2)
	header.Text = "   " .. string.upper(title or "Section")

	registerAccentRefresher(function(color)
		if accent.Parent then
			accent.BackgroundColor3 = color
		end
	end)

	local chevron, chevronApi = createLucideImage(header, LUCIDE_ICONS.chevronDown, {
		name = "Chevron",
		anchorPoint = Vector2.new(0.5, 0.5),
		position = UDim2.new(1, -8, 0.5, 0),
		size = SMALL_CHEVRON_ICON_SIZE,
		color = THEME.muted,
	})
	registerThemeTarget(chevron, "muted")

	local body = new("Frame", {
		Name = "Body",
		BackgroundColor3 = THEME.card,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Visible = true,
		LayoutOrder = 2,
		Parent = section,
	})
	body:SetAttribute("SempatGroupedSheet", true)
	corner(body, CARD_CORNER)
	local bodyStroke = stroke(body, THEME.stroke, 0.25)
	registerThemeTarget(body, "card")
	registerThemeTarget(bodyStroke, "stroke")

	local function setSectionExpanded(isExpanded)
		body.Visible = isExpanded
		chevronApi.setIconName(isExpanded and LUCIDE_ICONS.chevronDown or LUCIDE_ICONS.chevronRight)
		scheduleCanvasUpdate(scrollFrame)
	end

	local bodyLayout = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 0),
		Parent = body,
	})

	local expanded = true
	connectSignal(header.MouseButton1Click, function()
		expanded = not expanded
		setSectionExpanded(expanded)
	end)
	setSectionExpanded(expanded)

	local sectionApi = {
		_body = body,
		_scroll = scrollFrame,
	}

	bindElementCreators(sectionApi, function()
		return body
	end, scrollFrame)

	connectSignal(bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		scheduleCanvasUpdate(scrollFrame)
	end)

	scheduleCanvasUpdate(scrollFrame)
	return sectionApi
end

local POPUP_WIDTH = 440
local POPUP_HEIGHT = 380
local POPUP_HEADER_HEIGHT = 48
local POPUP_FOOTER_HEIGHT = 52
local POPUP_MARGIN_DESKTOP = 24
local POPUP_MARGIN_MOBILE = 12
local POPUP_MOBILE_BREAKPOINT = 520
local POPUP_MIN_WIDTH = 240
local POPUP_MIN_HEIGHT = 200

local function createPopup(screenGui, opts, accentScrollbars)
	opts = opts or {}
	local titleText = opts.Title or opts.Name or "Popup"
	local contentText = opts.Content or opts.Desc or ""
	local closeOnOverlay = opts.CloseOnOverlayClick ~= false
	local preferredWidth = tonumber(opts.Width) or POPUP_WIDTH
	local preferredHeight = tonumber(opts.Height) or POPUP_HEIGHT
	if typeof(opts.Size) == "UDim2" then
		preferredWidth = opts.Size.X.Offset > 0 and opts.Size.X.Offset or preferredWidth
		preferredHeight = opts.Size.Y.Offset > 0 and opts.Size.Y.Offset or preferredHeight
	end

	local overlay = new("TextButton", {
		Name = "PopupOverlay",
		BackgroundColor3 = Color3.fromRGB(8, 10, 14),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		Modal = true,
		ZIndex = 80,
		Parent = screenGui,
	})

	local panel = new("Frame", {
		Name = "Popup",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(preferredWidth, preferredHeight),
		BackgroundColor3 = THEME.window,
		BorderSizePixel = 0,
		Active = true,
		ClipsDescendants = true,
		ZIndex = 81,
		Parent = overlay,
	})
	corner(panel, CORNER)
	stroke(panel, THEME.stroke, 0.25)
	registerThemeTarget(panel, "window")

	local header = new("Frame", {
		Name = "Header",
		BackgroundColor3 = THEME.sidebar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, POPUP_HEADER_HEIGHT),
		ZIndex = 82,
		Parent = panel,
	})
	registerThemeTarget(header, "sidebar")

	local titleLabel = new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 0),
		Size = UDim2.new(1, -52, 1, 0),
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = THEME.text,
		Text = titleText,
		ZIndex = 83,
		Parent = header,
	})
	registerThemeTarget(titleLabel, "text")

	local closeBtn = new("TextButton", {
		Name = "Close",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 84,
		Parent = header,
	})
	createLucideImage(closeBtn, LUCIDE_ICONS.close, {
		size = CHROME_ICON_SIZE,
		color = THEME.muted,
		zIndex = 85,
	})

	local hasDesc = type(contentText) == "string" and contentText ~= ""
	local descLabel = new("TextLabel", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, POPUP_HEADER_HEIGHT + 4),
		Size = UDim2.new(1, -32, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = THEME.muted,
		Text = contentText,
		Visible = hasDesc,
		ZIndex = 82,
		Parent = panel,
	})
	registerThemeTarget(descLabel, "muted")

	local footer = new("Frame", {
		Name = "Footer",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, POPUP_FOOTER_HEIGHT),
		ZIndex = 82,
		Parent = panel,
	})

	local doneButton = new("TextButton", {
		Name = "Done",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.fromOffset(88, 32),
		BackgroundColor3 = THEME.accent,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = getButtonTextColor(),
		Text = opts.DoneText or "Done",
		AutoButtonColor = false,
		ZIndex = 83,
		Parent = footer,
	})
	corner(doneButton, 8)
	registerAccentRefresher(function(color)
		if doneButton.Parent then
			doneButton.BackgroundColor3 = color
			doneButton.TextColor3 = getButtonTextColor()
		end
	end)

	local scroll = new("ScrollingFrame", {
		Name = "Scroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, POPUP_HEADER_HEIGHT),
		Size = UDim2.new(1, -8, 1, -(POPUP_HEADER_HEIGHT + POPUP_FOOTER_HEIGHT)),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = appliedAccentColor,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		Active = true,
		CanvasSize = UDim2.new(),
		ZIndex = 82,
		Parent = panel,
	})
	if type(accentScrollbars) == "table" then
		table.insert(accentScrollbars, scroll)
	end
	padding(scroll, 8, 8, 16, 16)

	local function isCompactPopupLayout(viewport)
		if isMobileDevice() then
			return true
		end
		return viewport.X > 0 and viewport.X < POPUP_MOBILE_BREAKPOINT
	end

	local function applyResponsiveLayout()
		local viewport = overlay.AbsoluteSize
		if viewport.X < 1 or viewport.Y < 1 then
			return
		end
		local compact = isCompactPopupLayout(viewport)
		local margin = compact and POPUP_MARGIN_MOBILE or POPUP_MARGIN_DESKTOP
		local maxW = math.max(POPUP_MIN_WIDTH, viewport.X - margin * 2)
		local maxH = math.max(POPUP_MIN_HEIGHT, viewport.Y - margin * 2)
		local width = compact and maxW or math.min(preferredWidth, maxW)
		local height = compact and maxH or math.min(preferredHeight, maxH)
		panel.Size = UDim2.fromOffset(math.floor(width + 0.5), math.floor(height + 0.5))

		local headerH = compact and 56 or POPUP_HEADER_HEIGHT
		local footerH = compact and 60 or POPUP_FOOTER_HEIGHT
		header.Size = UDim2.new(1, 0, 0, headerH)
		footer.Size = UDim2.new(1, 0, 0, footerH)
		titleLabel.Position = UDim2.new(0, compact and 14 or 16, 0, 0)
		titleLabel.Size = UDim2.new(1, compact and -62 or -52, 1, 0)
		titleLabel.TextSize = compact and 15 or 16
		closeBtn.Size = UDim2.fromOffset(compact and 44 or 32, compact and 44 or 32)
		closeBtn.Position = UDim2.new(1, compact and -6 or -8, 0.5, 0)

		if compact then
			doneButton.AnchorPoint = Vector2.new(0.5, 0.5)
			doneButton.Position = UDim2.new(0.5, 0, 0.5, 0)
			doneButton.Size = UDim2.new(1, -24, 0, 40)
			doneButton.TextSize = 14
			scroll.ScrollBarThickness = 6
		else
			doneButton.AnchorPoint = Vector2.new(1, 0.5)
			doneButton.Position = UDim2.new(1, -16, 0.5, 0)
			doneButton.Size = UDim2.fromOffset(88, 32)
			doneButton.TextSize = 13
			scroll.ScrollBarThickness = 3
		end

		local descH = 0
		if hasDesc and descLabel.Visible then
			descLabel.Position = UDim2.new(0, compact and 14 or 16, 0, headerH + 4)
			descLabel.Size = UDim2.new(1, compact and -28 or -32, 0, 0)
			descH = math.max(descLabel.AbsoluteSize.Y, 0) + 10
		end
		scroll.Position = UDim2.new(0, 0, 0, headerH + descH)
		scroll.Size = UDim2.new(1, compact and -10 or -8, 1, -(headerH + descH + footerH))
		scheduleCanvasUpdate(scroll)
	end

	local list = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = scroll,
	})
	connectSignal(list:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		scheduleCanvasUpdate(scroll)
	end)

	local currentSectionBody = scroll
	local isOpen = false
	local escapeConn = nil

	local popup = {
		_overlay = overlay,
		_panel = panel,
		_scroll = scroll,
	}

	local function closePopup()
		isOpen = false
		overlay.Visible = false
		if escapeConn then
			escapeConn:Disconnect()
			escapeConn = nil
		end
		if type(opts.OnClose) == "function" then
			safeCallback(opts.OnClose)
		end
	end

	local function openPopup()
		isOpen = true
		overlay.Visible = true
		overlay.ZIndex = 80
		panel.ZIndex = 81
		applyResponsiveLayout()
		task.defer(applyResponsiveLayout)
		scheduleCanvasUpdate(scroll)
		if escapeConn then
			escapeConn:Disconnect()
		end
		escapeConn = connectSignal(UserInputService.InputBegan, function(input, processed)
			if processed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape then
				closePopup()
			end
		end)
		if type(opts.OnOpen) == "function" then
			safeCallback(opts.OnOpen)
		end
	end

	function popup:CreateSection(title)
		local section = createSection(scroll, title, scroll)
		currentSectionBody = section._body
		return section
	end

	function popup:Section(props)
		props = props or {}
		return popup:CreateSection(props.Title or props.Name or "Section")
	end

	bindElementCreators(popup, function()
		return currentSectionBody
	end, scroll)

	function popup:Open()
		openPopup()
	end

	function popup:Close()
		closePopup()
	end

	function popup:IsOpen()
		return isOpen
	end

	function popup:SetTitle(text)
		titleLabel.Text = tostring(text or "")
	end

	function popup:SetContent(text)
		contentText = tostring(text or "")
		hasDesc = contentText ~= ""
		descLabel.Text = contentText
		descLabel.Visible = hasDesc
		applyResponsiveLayout()
	end

	function popup:Destroy()
		closePopup()
		overlay:Destroy()
	end

	connectSignal(closeBtn.MouseButton1Click, closePopup)
	connectSignal(doneButton.MouseButton1Click, closePopup)
	if closeOnOverlay then
		connectSignal(overlay.MouseButton1Click, function()
			local inset = getService("GuiService"):GetGuiInset()
			local mouse = UserInputService:GetMouseLocation() - inset
			local pos = panel.AbsolutePosition
			local size = panel.AbsoluteSize
			if mouse.X >= pos.X and mouse.X <= pos.X + size.X and mouse.Y >= pos.Y and mouse.Y <= pos.Y + size.Y then
				return
			end
			closePopup()
		end)
	end

	connectSignal(overlay:GetPropertyChangedSignal("AbsoluteSize"), applyResponsiveLayout)
	connectSignal(descLabel:GetPropertyChangedSignal("AbsoluteSize"), function()
		if overlay.Visible then
			applyResponsiveLayout()
		end
	end)
	applyResponsiveLayout()
	scheduleCanvasUpdate(scroll)
	return popup
end

local function createWindowInspectorHost(pagesContainer, accentScrollbars, onLayoutChanged)
	local inspectorFrame = new("Frame", {
		Name = "InspectorHost",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 24,
		Parent = pagesContainer,
	})

	local leftBorder = new("Frame", {
		Name = "LeftBorder",
		BackgroundColor3 = THEME.stroke,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 25,
		Parent = inspectorFrame,
	})
	registerThemeTarget(leftBorder, "stroke")

	local activePanel = nil
	local escapeConn = nil

	local function getTargetBounds()
		local pagesW = math.floor(pagesContainer.AbsoluteSize.X)
		if pagesW < RAIL.inspectorBreakpoint then
			return UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), true, 0
		end
		local inspectorW = math.clamp(math.floor(pagesW * 0.50), 316, 420)
		local leftW = math.max(280, pagesW - inspectorW)
		inspectorW = pagesW - leftW
		return UDim2.new(0, inspectorW, 1, 0), UDim2.new(0, leftW, 0, 0), false, leftW
	end

	local function syncInspectorBounds(animate)
		if not activePanel then
			if type(onLayoutChanged) == "function" then
				onLayoutChanged(false, false, nil)
			end
			return
		end
		local targetSize, targetPos, narrow, leftW = getTargetBounds()
		leftBorder.Visible = not narrow
		inspectorFrame.Size = targetSize
		if activePanel._setNarrowMode then
			activePanel._setNarrowMode(narrow)
		end
		if animate then
			inspectorFrame.Position = UDim2.new(1, 0, 0, 0)
			TweenService:Create(inspectorFrame, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = targetPos,
			}):Play()
		else
			inspectorFrame.Position = targetPos
		end
		if type(onLayoutChanged) == "function" then
			onLayoutChanged(true, narrow, leftW)
		end
	end

	local function closeCurrent()
		if not activePanel then
			return false
		end
		local prev = activePanel
		activePanel = nil
		prev._container.Visible = false
		if type(prev._onStateChanged) == "function" then
			pcall(prev._onStateChanged, false)
		end
		inspectorFrame.Visible = false
		inspectorFrame.Position = UDim2.new(1, 0, 0, 0)
		if escapeConn then
			escapeConn:Disconnect()
			escapeConn = nil
		end
		if type(onLayoutChanged) == "function" then
			onLayoutChanged(false, false, nil)
		end
		return true
	end

	connectSignal(pagesContainer:GetPropertyChangedSignal("AbsoluteSize"), function()
		if activePanel and inspectorFrame.Visible then
			syncInspectorBounds(false)
		end
	end)

	local function createPanel(opts, onStateChanged)
		opts = opts or {}
		local container = new("Frame", {
			Name = "InspectorPanel",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			ZIndex = 25,
			Parent = inspectorFrame,
		})

		local header = new("Frame", {
			Name = "InspectorHeader",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 44),
			ZIndex = 26,
			Parent = container,
		})
		padding(header, 6, 6, 12, 10)

		local headerDiv = new("Frame", {
			Name = "Divider",
			BackgroundColor3 = THEME.stroke,
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0, 43),
			Size = UDim2.new(1, 0, 0, 1),
			ZIndex = 26,
			Parent = container,
		})
		registerThemeTarget(headerDiv, "stroke")

		local backBtn = new("TextButton", {
			Name = "BackButton",
			BackgroundColor3 = THEME.card,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(64, 28),
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = THEME.text,
			Text = "   Back",
			AutoButtonColor = false,
			Visible = false,
			ZIndex = 27,
			Parent = header,
		})
		corner(backBtn, 6)
		local backStroke = stroke(backBtn, THEME.stroke, 0.25)
		registerThemeTarget(backBtn, "card")
		registerThemeTarget(backBtn, "text")
		registerThemeTarget(backStroke, "stroke")
		createLucideImage(backBtn, LUCIDE_ICONS.back, {
			anchorPoint = Vector2.new(0, 0.5),
			position = UDim2.new(0, 6, 0.5, 0),
			size = 13,
			color = THEME.text,
			zIndex = 28,
		})

		local titleLabel = new("TextLabel", {
			Name = "Title",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 0),
			Size = UDim2.new(1, -36, 1, 0),
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = THEME.text,
			Text = opts.Title or "Settings",
			ZIndex = 27,
			Parent = header,
		})
		registerThemeTarget(titleLabel, "text")

		local closeBtn = new("TextButton", {
			Name = "CloseButton",
			BackgroundColor3 = THEME.card,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 27,
			Parent = header,
		})
		corner(closeBtn, 6)
		local closeStroke = stroke(closeBtn, THEME.stroke, 0.25)
		registerThemeTarget(closeBtn, "card")
		registerThemeTarget(closeStroke, "stroke")
		local closeIcon = createLucideImage(closeBtn, LUCIDE_ICONS.close, {
			size = 14,
			color = THEME.muted,
			zIndex = 28,
		})
		registerThemeTarget(closeIcon, "muted")

		local groupBar = new("ScrollingFrame", {
			Name = "GroupTabs",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 0, 44),
			Size = UDim2.new(1, 0, 0, 38),
			ScrollBarThickness = 0,
			ScrollBarImageColor3 = appliedAccentColor,
			ScrollingDirection = Enum.ScrollingDirection.X,
			HorizontalScrollBarInset = Enum.ScrollBarInset.None,
			CanvasSize = UDim2.new(),
			Visible = false,
			ZIndex = 26,
			Parent = container,
		})
		table.insert(accentScrollbars, groupBar)
		padding(groupBar, 5, 5, 12, 12)
		local groupBarLayout = new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
			Parent = groupBar,
		})
		local function syncGroupBarOverflow()
			if not groupBar.Parent then
				return
			end
			scheduleCanvasUpdate(groupBar)
			local overflows = (groupBarLayout.AbsoluteContentSize.X + 24) > (groupBar.AbsoluteSize.X + 2)
			groupBar.ScrollBarThickness = overflows and 2 or 0
		end
		connectSignal(groupBarLayout:GetPropertyChangedSignal("AbsoluteContentSize"), syncGroupBarOverflow)
		connectSignal(groupBar:GetPropertyChangedSignal("AbsoluteSize"), syncGroupBarOverflow)

		local bodyHolder = new("Frame", {
			Name = "BodyHolder",
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 44),
			Size = UDim2.new(1, 0, 1, -44),
			ZIndex = 26,
			Parent = container,
		})

		local function makeInspectorScroll(parentFrame)
			local sc = new("ScrollingFrame", {
				Name = "Scroll",
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				ScrollBarThickness = 3,
				ScrollBarImageColor3 = appliedAccentColor,
				ScrollBarImageTransparency = 0.25,
				VerticalScrollBarInset = Enum.ScrollBarInset.None,
				CanvasSize = UDim2.new(),
				ZIndex = 26,
				Parent = parentFrame,
			})
			table.insert(accentScrollbars, sc)
			padding(sc, 10, 26, 12, 12)
			local scLayout = new("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
				Parent = sc,
			})
			connectSignal(scLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
				scheduleCanvasUpdate(sc)
			end)
			return sc
		end

		local defaultScroll = makeInspectorScroll(bodyHolder)
		local defaultSectionBody = defaultScroll
		local groups = {}
		local selectedGroupName = nil

		local function selectGroup(groupName)
			selectedGroupName = groupName
			defaultScroll.Visible = false
			for _, g in ipairs(groups) do
				local isSel = g.name == groupName
				g.scroll.Visible = isSel
				g.applyStyle(isSel)
			end
		end

		local panel = {
			_container = container,
			_onStateChanged = onStateChanged,
			_setNarrowMode = function(narrow)
				backBtn.Visible = narrow
				titleLabel.Position = UDim2.new(0, narrow and 72 or 0, 0, 0)
				titleLabel.Size = UDim2.new(1, narrow and -108 or -36, 1, 0)
			end,
		}

		function panel:CreateGroup(groupName)
			local nameStr = tostring(groupName or ("Group " .. tostring(#groups + 1)))
			groupBar.Visible = true
			bodyHolder.Position = UDim2.new(0, 0, 0, 82)
			bodyHolder.Size = UDim2.new(1, 0, 1, -82)

			local pill = new("TextButton", {
				Name = "Group_" .. nameStr,
				BackgroundColor3 = THEME.card,
				BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 26),
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextColor3 = THEME.muted,
				Text = nameStr,
				AutoButtonColor = false,
				LayoutOrder = #groups + 1,
				ZIndex = 27,
				Parent = groupBar,
			})
			corner(pill, 6)
			padding(pill, 0, 0, 10, 10)
			local pillStroke = stroke(pill, THEME.stroke, 0.25)

			local gScroll = makeInspectorScroll(bodyHolder)
			gScroll.Visible = false
			local gSectionBody = gScroll

			local isSel = false
			local function applyStyle(sel)
				if sel ~= nil then
					isSel = sel == true
				end
				if not pill.Parent then
					return
				end
				if isSel then
					pill.BackgroundColor3 = appliedAccentColor
					pill.TextColor3 = getButtonTextColor()
					pillStroke.Color = appliedAccentColor
				else
					pill.BackgroundColor3 = THEME.card
					pill.TextColor3 = THEME.muted
					pillStroke.Color = THEME.stroke
				end
			end
			registerThemeRefresher(function()
				applyStyle()
			end)
			registerAccentRefresher(function()
				applyStyle()
			end)

			local entry = {
				name = nameStr,
				scroll = gScroll,
				applyStyle = applyStyle,
			}
			table.insert(groups, entry)

			connectSignal(pill.Activated, function()
				selectGroup(nameStr)
			end)

			local groupApi = {}
			function groupApi:CreateSection(secTitle)
				local sec = createSection(gScroll, secTitle, gScroll)
				gSectionBody = sec._body
				return sec
			end
			groupApi.Section = function(_, secProps)
				secProps = secProps or {}
				return groupApi:CreateSection(secProps.Title or secProps.Name or "Section")
			end
			bindElementCreators(groupApi, function()
				return gSectionBody
			end, gScroll)

			if not selectedGroupName then
				selectGroup(nameStr)
			end
			task.defer(syncGroupBarOverflow)
			return groupApi
		end
		panel.Group = panel.CreateGroup

		function panel:CreateSection(secTitle)
			local sec = createSection(defaultScroll, secTitle, defaultScroll)
			defaultSectionBody = sec._body
			return sec
		end
		panel.Section = function(_, secProps)
			secProps = secProps or {}
			return panel:CreateSection(secProps.Title or secProps.Name or "Section")
		end
		bindElementCreators(panel, function()
			return defaultSectionBody
		end, defaultScroll)

		function panel:Open()
			closeActiveDropdown()
			if activePanel and activePanel ~= panel then
				activePanel._container.Visible = false
				if type(activePanel._onStateChanged) == "function" then
					pcall(activePanel._onStateChanged, false)
				end
			end
			local wasAlreadyOpen = activePanel ~= nil
			activePanel = panel
			container.Visible = true
			inspectorFrame.Visible = true
			syncInspectorBounds(not wasAlreadyOpen)
			if type(onStateChanged) == "function" then
				pcall(onStateChanged, true)
			end
			if not escapeConn then
				escapeConn = connectSignal(UserInputService.InputBegan, function(input, processed)
					if processed then
						return
					end
					if input.KeyCode == Enum.KeyCode.Escape then
						closeCurrent()
					end
				end)
			end
		end

		function panel:Close()
			if activePanel == panel then
				closeCurrent()
			end
		end

		function panel:IsOpen()
			return activePanel == panel
		end

		function panel:SetTitle(text)
			titleLabel.Text = tostring(text or "")
		end

		connectSignal(closeBtn.Activated, function()
			panel:Close()
		end)
		connectSignal(backBtn.Activated, function()
			panel:Close()
		end)

		return panel
	end

	return {
		createPanel = createPanel,
		close = closeCurrent,
		isOpen = function()
			return activePanel ~= nil
		end,
		frame = inspectorFrame,
	}
end

local function createTabApi(tabFrame, scrollFrame, contentTitle)
	local currentSectionBody = scrollFrame

	local function targetParent()
		return currentSectionBody
	end

	local tab = {
		_frame = tabFrame,
		_scroll = scrollFrame,
	}

	function tab:CreateSection(title)
		local section = createSection(scrollFrame, title, scrollFrame)
		currentSectionBody = section._body
		return section
	end

	function tab:Section(props)
		props = props or {}
		return tab:CreateSection(props.Title or props.Name or "Section")
	end

	bindElementCreators(tab, targetParent, scrollFrame)

	if contentTitle then
		tab._titleLabel = contentTitle
	end

	return tab
end

local function getTabMonogram(title)
	local cleaned = trimText(tostring(title or "T"))
	if cleaned == "" then
		return "T"
	end
	local first, second = string.match(cleaned, "^(%a)%S*%s+(%a)")
	if first and second then
		return string.upper(first .. second)
	end
	return string.upper(string.sub(cleaned, 1, 2))
end

local function createRailTooltipController(screenGui)
	local tip = new("Frame", {
		Name = "RailTooltip",
		BackgroundColor3 = THEME.window,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Visible = false,
		ZIndex = 65,
		Parent = screenGui,
	})
	corner(tip, 8)
	local tipStroke = stroke(tip, THEME.stroke, 0.15)
	padding(tip, 6, 6, 10, 10)
	registerThemeTarget(tip, "window")

	local row = new("Frame", {
		Name = "Row",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		ZIndex = 66,
		Parent = tip,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = row,
	})

	local activeDot = new("Frame", {
		Name = "ActiveDot",
		BackgroundColor3 = appliedAccentColor,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(6, 6),
		Visible = false,
		LayoutOrder = 1,
		ZIndex = 66,
		Parent = row,
	})
	corner(activeDot, 3)

	local textLabel = new("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = THEME.text,
		Text = "",
		LayoutOrder = 2,
		ZIndex = 66,
		Parent = row,
	})
	registerThemeTarget(textLabel, "text")

	local currentAnchor = nil

	local function hide()
		currentAnchor = nil
		if tip.Parent then
			tip.Visible = false
		end
	end

	local function show(anchorObj, labelText, isActive, compactBottom)
		if not tip.Parent or not anchorObj or not anchorObj.Parent then
			return
		end
		currentAnchor = anchorObj
		textLabel.Text = tostring(labelText or "")
		activeDot.Visible = isActive == true
		activeDot.BackgroundColor3 = appliedAccentColor
		tipStroke.Color = isActive and appliedAccentColor or THEME.stroke
		tip.BackgroundColor3 = THEME.window
		textLabel.TextColor3 = THEME.text
		tip.Visible = true

		task.defer(function()
			if not tip.Parent or currentAnchor ~= anchorObj or not anchorObj.Parent then
				return
			end
			local aPos = anchorObj.AbsolutePosition
			local aSize = anchorObj.AbsoluteSize
			local tSize = tip.AbsoluteSize
			local vp = screenGui.AbsoluteSize
			if compactBottom then
				local x = math.clamp(aPos.X + (aSize.X - tSize.X) * 0.5, 8, math.max(8, vp.X - tSize.X - 8))
				local y = math.max(8, aPos.Y - tSize.Y - 10)
				tip.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
			else
				local x = math.min(vp.X - tSize.X - 8, aPos.X + aSize.X + 12)
				local y = math.clamp(aPos.Y + (aSize.Y - tSize.Y) * 0.5, 8, math.max(8, vp.Y - tSize.Y - 8))
				tip.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
			end
		end)
	end

	return {
		show = show,
		hide = hide,
		frame = tip,
	}
end

local function createSidebarButton(sidebarList, windowState, tabData, railTooltip, isCompactFn)
	local iconSpec = resolveUiIcon(tabData.icon)
	local hasIcon = iconSpec ~= nil and type(iconSpec.image) == "string" and iconSpec.image ~= ""

	local function mountTabIcon(parent, spec)
		return createIconImage(parent, spec, {
			name = "Icon",
			anchorPoint = Vector2.new(0.5, 0.5),
			position = UDim2.fromScale(0.5, 0.5),
			size = TAB_ICON_SIZE,
			color = THEME.muted,
			zIndex = 2,
		})
	end

	local button = new("TextButton", {
		Name = "Tab_" .. tabData.id,
		BackgroundColor3 = THEME.cardHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(RAIL.iconButtonSize, RAIL.iconButtonSize),
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = tabData.order,
		Parent = sidebarList,
	})
	corner(button, CARD_CORNER)

	local iconLabel
	if hasIcon then
		iconLabel = mountTabIcon(button, iconSpec)
	end

	local fallbackLabel = new("TextLabel", {
		Name = "Monogram",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = THEME.muted,
		Text = getTabMonogram(tabData.title),
		Visible = not hasIcon,
		ZIndex = 2,
		Parent = button,
	})

	local isTabSelected = false
	local isHovered = false

	local function applyTabTheme()
		if not button.Parent then
			return
		end
		if isTabSelected then
			button.BackgroundColor3 = appliedAccentColor
			button.BackgroundTransparency = 0
		elseif isHovered then
			button.BackgroundColor3 = THEME.cardHover
			button.BackgroundTransparency = 0.2
		else
			button.BackgroundColor3 = THEME.cardHover
			button.BackgroundTransparency = 1
		end
		local fg = isTabSelected and getButtonTextColor() or THEME.muted
		fallbackLabel.TextColor3 = fg
		if iconLabel then
			iconLabel.ImageColor3 = fg
		end
	end

	if not hasIcon and tabData.icon ~= nil and tabData.icon ~= 0 then
		task.defer(function()
			if not button.Parent or iconLabel then
				return
			end
			local deferredSpec = resolveUiIcon(tabData.icon)
			if not deferredSpec then
				return
			end
			iconLabel = mountTabIcon(button, deferredSpec)
			if iconLabel then
				fallbackLabel.Visible = false
				applyTabTheme()
			end
		end)
	end
	registerThemeRefresher(applyTabTheme)
	registerAccentRefresher(applyTabTheme)

	local function setSelected(selected)
		isTabSelected = selected == true
		applyTabTheme()
		tabData.frame.Visible = selected
	end

	connectSignal(button.MouseEnter, function()
		isHovered = true
		applyTabTheme()
		if railTooltip then
			railTooltip.show(button, tabData.title, isTabSelected, isCompactFn and isCompactFn() or false)
		end
	end)

	connectSignal(button.MouseLeave, function()
		isHovered = false
		applyTabTheme()
		if railTooltip then
			railTooltip.hide()
		end
	end)

	connectSignal(button.MouseButton1Click, function()
		if railTooltip then
			railTooltip.hide()
		end
		windowState.selectTab(tabData.id)
	end)

	return setSelected
end

local function createUiSettingsPage(pagesContainer, config)
	local page = new("Frame", {
		Name = "UiSettings",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = pagesContainer,
	})

	local scroll = new("ScrollingFrame", {
		Name = "Scroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = appliedAccentColor,
		ScrollBarImageTransparency = 0.25,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		CanvasSize = UDim2.new(),
		Parent = page,
	})
	if type(config.accentScrollbars) == "table" then
		table.insert(config.accentScrollbars, scroll)
	end
	padding(scroll, 12, 22, 16, 16)

	local list = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
		Parent = scroll,
	})

	connectSignal(list:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		scheduleCanvasUpdate(scroll)
	end)

	local presetNames = {}
	for _, preset in ipairs(ACCENT_PRESETS) do
		table.insert(presetNames, preset.name)
	end
	local themePresetNames = {}
	for _, preset in ipairs(THEME_PRESETS) do
		table.insert(themePresetNames, preset.name)
	end

	local appearance = createSection(scroll, "Appearance", scroll)
	local themeDropdown = appearance:CreateDropdown({
		Name = "Theme",
		Content = "Overall color palette for panels, cards, and text",
		Options = themePresetNames,
		CurrentOption = { config.getThemePreset() },
		Callback = function(value)
			local picked = type(value) == "table" and value[1] or value
			if type(picked) == "string" then
				config.setThemePreset(picked)
			end
		end,
	})
	local transparencySlider = appearance:CreateSlider({
		Name = "Window Transparency",
		Content = "How see-through the window panels are",
		Range = { 0, 95 },
		Increment = 1,
		Suffix = "%",
		CurrentValue = config.getTransparencyPercent(),
		Callback = function(value)
			config.setTransparencyPercent(value)
		end,
	})
	local accentDropdown = appearance:CreateDropdown({
		Name = "Accent Color",
		Content = "Theme highlight color for buttons and accents",
		Options = presetNames,
		CurrentOption = { colorToPresetName(config.getAccentColor()) },
		Callback = function(value)
			local picked = type(value) == "table" and value[1] or value
			for _, preset in ipairs(ACCENT_PRESETS) do
				if preset.name == picked then
					config.setAccentColor(preset.color)
					break
				end
			end
		end,
	})
	local scaleSlider = appearance:CreateSlider({
		Name = "UI Scale",
		Content = "Overall menu size as a percentage",
		Range = { WIN_BOUNDS.minScale, WIN_BOUNDS.maxScale },
		Increment = 5,
		Suffix = "%",
		CurrentValue = config.getWindowScale(),
		Callback = function(value)
			config.setWindowScale(value)
		end,
	})
	local titleSizeSlider = appearance:CreateSlider({
		Name = "Content Title Size",
		Content = "Tab title text size at the top of the page",
		Range = { WIN_BOUNDS.minTitleSize, WIN_BOUNDS.maxTitleSize },
		Increment = 1,
		Suffix = "px",
		CurrentValue = config.getContentTitleSize(),
		Callback = function(value)
			config.setContentTitleSize(value)
		end,
	})

	local controls = createSection(scroll, "Controls", scroll)
	local keybindInput
	if not config.isMobile then
		keybindInput = controls:CreateInput({
			Name = "Toggle UI Key",
			Content = "Keyboard key to show or hide the menu",
			PlaceholderText = "e.g. K",
			CurrentValue = config.getToggleKeyName(),
			Callback = function(value)
				config.setToggleKeyName(value)
			end,
		})
	end
	local mobileFabToggle
	if config.isMobile then
		mobileFabToggle = controls:CreateToggle({
			Name = "Show Mobile Button",
			Content = "Floating button to reopen the menu when hidden",
			CurrentValue = config.getShowMobileFab(),
			Callback = function(value)
				config.setShowMobileFab(value)
			end,
		})
	end

	local windowSection = createSection(scroll, "Window", scroll)
	local showOnStartupToggle = windowSection:CreateToggle({
		Name = "Show on Startup",
		Content = "Show the menu automatically when the script runs",
		CurrentValue = config.getShowOnStartup(),
		Callback = function(value)
			config.setShowOnStartup(value)
		end,
	})
	local showNotificationsToggle = windowSection:CreateToggle({
		Name = "Show Notifications",
		Content = "Show popup notifications from the hub and scripts",
		CurrentValue = config.getShowNotifications(),
		Callback = function(value)
			config.setShowNotifications(value)
		end,
	})
	local rememberPositionToggle = windowSection:CreateToggle({
		Name = "Remember Position",
		Content = "Save menu position between sessions",
		CurrentValue = config.getRememberPosition(),
		Callback = function(value)
			config.setRememberPosition(value)
		end,
	})
	windowSection:CreateButton({
		Name = "Reset Window Position",
		Callback = function()
			config.resetWindowPosition()
			SempatLibrary:Notify({
				Title = "UI Configuration",
				Content = "Window position reset to center.",
			})
		end,
	})

	local function refreshControls()
		themeDropdown:Set(config.getThemePreset())
		transparencySlider:Set(config.getTransparencyPercent())
		accentDropdown:Set(colorToPresetName(config.getAccentColor()))
		scaleSlider:Set(config.getWindowScale())
		titleSizeSlider:Set(config.getContentTitleSize())
		if keybindInput then
			keybindInput:Set(config.getToggleKeyName())
		end
		if mobileFabToggle then
			mobileFabToggle:Set(config.getShowMobileFab())
		end
		showOnStartupToggle:Set(config.getShowOnStartup())
		showNotificationsToggle:Set(config.getShowNotifications())
		rememberPositionToggle:Set(config.getRememberPosition())
	end

	local actions = createSection(scroll, "Actions", scroll)
	actions:CreateButton({
		Name = "Reset to Defaults",
		Callback = function()
			config.resetToDefaults()
			refreshControls()
			SempatLibrary:Notify({
				Title = "UI Configuration",
				Content = "Settings restored to defaults.",
			})
		end,
	})
	actions:CreateButton({
		Name = "Clear Saved UI Settings",
		Callback = function()
			config.clearSavedUiSettings()
			refreshControls()
			SempatLibrary:Notify({
				Title = "UI Configuration",
				Content = "Saved UI settings file removed.",
			})
		end,
	})

	buildParagraph(scroll, {
		Title = "About",
		Content = config.getAboutText(),
	}, scroll)

	scheduleCanvasUpdate(scroll)

	local isOpen = false

	local function closePage()
		if not isOpen then
			return
		end
		isOpen = false
		page.Visible = false
		closeActiveDropdown()
	end

	local function openPage()
		closeActiveDropdown()
		refreshControls()
		isOpen = true
		page.Visible = true
	end

	return {
		Open = openPage,
		Close = closePage,
		IsOpen = function()
			return isOpen
		end,
		Refresh = refreshControls,
		page = page,
	}
end

local function windowChromeButton(headerBar, buttonName, iconName, xOffset, onClick)
	local btn = new("TextButton", {
		Name = buttonName,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, xOffset, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 32),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = headerBar,
	})
	local iconLabel = createLucideImage(btn, iconName, {
		size = CHROME_ICON_SIZE,
		color = getChromeIconColor(),
		zIndex = 2,
	})
	registerThemeTarget(iconLabel, "chrome")
	connectSignal(btn.Activated, onClick)
	return btn
end

local function windowIconButton(headerBar, buttonName, xOffset, onClick, chromeColorSource)
	local highlight = new("Frame", {
		Name = "Highlight",
		BackgroundColor3 = THEME.card,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, xOffset, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 32),
		Visible = false,
		ZIndex = 4,
		Parent = headerBar,
	})
	corner(highlight, 8)
	registerThemeTarget(highlight, "card")

	local btn = new("TextButton", {
		Name = buttonName,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, xOffset, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 32),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = headerBar,
	})

	local function getIdleChromeColor()
		if chromeColorSource and chromeColorSource.Parent then
			local icon = chromeColorSource:FindFirstChild("Icon")
			if icon and icon:IsA("ImageLabel") then
				return icon.ImageColor3
			end
		end
		return getChromeIconColor()
	end

	local _, gearIcon = createLucideImage(btn, LUCIDE_ICONS.settings, {
		size = CHROME_ICON_SIZE,
		color = getIdleChromeColor(),
		zIndex = 2,
	})

	local active = false

	local function refreshIconColor()
		gearIcon.setColor(active and appliedAccentColor or getIdleChromeColor())
	end

	local function setActive(isActive)
		active = isActive == true
		highlight.Visible = active
		refreshIconColor()
	end

	connectSignal(btn.Activated, onClick)
	registerThemeRefresher(refreshIconColor)

	return {
		button = btn,
		SetActive = setActive,
		IsActive = function()
			return active
		end,
		RefreshAccent = refreshIconColor,
	}
end

local function createWindowHeader(sheetIsland, settings, title, subtitle, windowLogo)
	local headerBar = new("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		Parent = sheetIsland,
	})
	padding(headerBar, 8, 8, 16, 12)

	local headerDivider = new("Frame", {
		Name = "HeaderDivider",
		BackgroundColor3 = THEME.stroke,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, HEADER_HEIGHT - 1),
		Size = UDim2.new(1, 0, 0, 1),
		ZIndex = 3,
		Parent = sheetIsland,
	})
	registerThemeTarget(headerDivider, "stroke")

	local headerBrand = new("Frame", {
		Name = "Brand",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -HEADER_CONTROLS_WIDTH, 1, 0),
		Parent = headerBar,
	})

	local compactLogoWrap = new("Frame", {
		Name = "CompactLogo",
		BackgroundColor3 = appliedAccentColor,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(RAIL.compactLogoSize, RAIL.compactLogoSize),
		Visible = false,
		Parent = headerBrand,
	})
	corner(compactLogoWrap, 8)
	windowLogo.mount(compactLogoWrap, {
		size = RAIL.compactLogoSize - 4,
		anchorPoint = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		textSize = 14,
		onAccent = true,
	})
	registerAccentRefresher(function(color)
		if compactLogoWrap.Parent then
			compactLogoWrap.BackgroundColor3 = color
		end
	end)

	local textStack = new("Frame", {
		Name = "TitleStack",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 36),
		Parent = headerBrand,
	})

	local pageTitle = new("TextLabel", {
		Name = "PageTitle",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 20),
		Font = Enum.Font.GothamBold,
		TextSize = WIN_BOUNDS.defaultTitleSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = THEME.text,
		Text = title,
		Parent = textStack,
	})
	registerThemeTarget(pageTitle, "text")

	local subtitleText = (type(title) == "string" and title ~= "") and title or subtitle
	local subtitleLabel = new("TextLabel", {
		Name = "Subtitle",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 21),
		Size = UDim2.new(1, 0, 0, 14),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = THEME.muted,
		Text = subtitleText,
		Active = false,
		Parent = textStack,
	})
	registerThemeTarget(subtitleLabel, "muted")

	local headerDragHandle = new("Frame", {
		Name = "DragHandle",
		BackgroundTransparency = 1,
		Active = true,
		Size = UDim2.new(1, -HEADER_CONTROLS_WIDTH, 1, 0),
		ZIndex = 2,
		Parent = headerBar,
	})

	local function setCompactMode(isCompact)
		compactLogoWrap.Visible = isCompact == true
		local leftOffset = isCompact and (RAIL.compactLogoSize + 8) or 0
		textStack.Position = UDim2.new(0, leftOffset, 0.5, 0)
		textStack.Size = UDim2.new(1, -leftOffset, 0, 36)
	end

	return {
		headerBar = headerBar,
		headerDragHandle = headerDragHandle,
		pageTitle = pageTitle,
		subtitleLabel = subtitleLabel,
		setCompactMode = setCompactMode,
	}
end

local function createWindowSidebar(root, accentScrollbars, windowLogo, title, railTooltip, onLogoClick)
	local railIsland = new("Frame", {
		Name = "RailIsland",
		BackgroundColor3 = THEME.sidebar,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
		ClipsDescendants = true,
		Parent = root,
	})
	corner(railIsland, CORNER)
	local railStroke = stroke(railIsland, THEME.stroke, 0.2)
	registerThemeTarget(railIsland, "sidebar")
	registerThemeTarget(railStroke, "stroke")

	local logoBtn = new("TextButton", {
		Name = "RailLogo",
		BackgroundColor3 = appliedAccentColor,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(RAIL.iconButtonSize, RAIL.iconButtonSize),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
		Parent = railIsland,
	})
	corner(logoBtn, CARD_CORNER)
	windowLogo.mount(logoBtn, {
		size = WINDOW_LOGO_SIZE - 4,
		anchorPoint = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		textSize = 16,
		onAccent = true,
	})
	registerAccentRefresher(function(color)
		if logoBtn.Parent then
			logoBtn.BackgroundColor3 = color
		end
	end)

	local tabScroll = new("ScrollingFrame", {
		Name = "TabList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 56),
		Size = UDim2.new(1, 0, 1, -112),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = appliedAccentColor,
		ScrollBarImageTransparency = 0.25,
		VerticalScrollBarInset = Enum.ScrollBarInset.None,
		HorizontalScrollBarInset = Enum.ScrollBarInset.None,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		Parent = railIsland,
	})
	table.insert(accentScrollbars, tabScroll)
	local tabScrollPad = padding(tabScroll, 2, 2, 0, 0)

	local tabListLayout = new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = tabScroll,
	})
	connectSignal(tabListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		scheduleCanvasUpdate(tabScroll)
	end)
	connectSignal(tabScroll:GetPropertyChangedSignal("CanvasPosition"), function()
		if railTooltip then
			railTooltip.hide()
		end
	end)
	scheduleCanvasUpdate(tabScroll)

	local profileCard = new("TextButton", {
		Name = "Profile",
		BackgroundColor3 = THEME.card,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(PROFILE_AVATAR_SIZE, PROFILE_AVATAR_SIZE),
		Text = "",
		AutoButtonColor = false,
		ClipsDescendants = true,
		ZIndex = 3,
		Parent = railIsland,
	})
	corner(profileCard, PROFILE_AVATAR_SIZE / 2)
	local profileStroke = stroke(profileCard, THEME.stroke, 0.25)
	registerThemeTarget(profileCard, "card")
	registerThemeTarget(profileStroke, "stroke")

	local avatar = new("ImageLabel", {
		Name = "Avatar",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = profileCard,
	})
	corner(avatar, PROFILE_AVATAR_SIZE / 2)

	local displayName = "Player"
	local userName = "@player"
	if LocalPlayer then
		displayName = LocalPlayer.DisplayName
		userName = "@" .. LocalPlayer.Name
		task.spawn(function()
			local ok, content = pcall(function()
				return Players:GetUserThumbnailAsync(
					LocalPlayer.UserId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size48x48
				)
			end)
			if ok and avatar.Parent then
				avatar.Image = content
			end
		end)
	end

	local profileTipText = displayName .. " (" .. userName .. ")"
	local isCompact = false

	connectSignal(logoBtn.MouseEnter, function()
		if railTooltip then
			railTooltip.show(logoBtn, title or "Sempat UI", false, isCompact)
		end
	end)
	connectSignal(logoBtn.MouseLeave, function()
		if railTooltip then
			railTooltip.hide()
		end
	end)
	connectSignal(logoBtn.Activated, function()
		if railTooltip then
			railTooltip.hide()
		end
		if type(onLogoClick) == "function" then
			onLogoClick()
		end
	end)

	connectSignal(profileCard.MouseEnter, function()
		if railTooltip then
			railTooltip.show(profileCard, profileTipText, false, isCompact)
		end
	end)
	connectSignal(profileCard.MouseLeave, function()
		if railTooltip then
			railTooltip.hide()
		end
	end)

	local function setCompactMode(compact)
		isCompact = compact == true
		if railTooltip then
			railTooltip.hide()
		end
		if isCompact then
			railIsland.Position = UDim2.new(0, 0, 1, -RAIL.compactDockHeight)
			railIsland.Size = UDim2.new(1, 0, 0, RAIL.compactDockHeight)
			logoBtn.Visible = false
			profileCard.Visible = false
			tabScroll.Position = UDim2.new(0, 0, 0, 0)
			tabScroll.Size = UDim2.new(1, 0, 1, 0)
			tabScroll.ScrollingDirection = Enum.ScrollingDirection.X
			tabScrollPad.PaddingTop = UDim.new(0, 0)
			tabScrollPad.PaddingBottom = UDim.new(0, 0)
			tabScrollPad.PaddingLeft = UDim.new(0, 8)
			tabScrollPad.PaddingRight = UDim.new(0, 30)
			tabListLayout.FillDirection = Enum.FillDirection.Horizontal
			tabListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			tabListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		else
			railIsland.Position = UDim2.fromOffset(0, 0)
			railIsland.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0)
			logoBtn.Visible = true
			profileCard.Visible = true
			tabScroll.Position = UDim2.new(0, 0, 0, 56)
			tabScroll.Size = UDim2.new(1, 0, 1, -112)
			tabScroll.ScrollingDirection = Enum.ScrollingDirection.Y
			tabScrollPad.PaddingTop = UDim.new(0, 2)
			tabScrollPad.PaddingBottom = UDim.new(0, 2)
			tabScrollPad.PaddingLeft = UDim.new(0, 0)
			tabScrollPad.PaddingRight = UDim.new(0, 0)
			tabListLayout.FillDirection = Enum.FillDirection.Vertical
			tabListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			tabListLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		end
		scheduleCanvasUpdate(tabScroll)
	end

	return {
		sidebar = railIsland,
		railStroke = railStroke,
		tabScroll = tabScroll,
		profileCard = profileCard,
		setCompactMode = setCompactMode,
	}
end

local function createWindowThemeApi(refs)
	local function applyWindowTransparency(transparency)
		for _, panel in ipairs(refs.windowPanels) do
			panel.BackgroundTransparency = transparency
		end
		for _, panelStroke in ipairs(refs.windowStrokes or {}) do
			panelStroke.Transparency = 0.2 + (transparency * 0.45)
		end
	end

	local function applyWindowAccent(color)
		applyAccentTheme(color)
		for _, target in ipairs(refs.accentTargets) do
			if target:IsA("TextLabel") then
				target.TextColor3 = color
			elseif target:IsA("Frame") then
				target.BackgroundColor3 = color
			elseif target:IsA("ScrollingFrame") then
				target.ScrollBarImageColor3 = color
			elseif target:IsA("UIStroke") then
				target.Color = color
			elseif target:IsA("ImageLabel") then
				target.ImageColor3 = color
			end
		end
		for _, indicator in ipairs(refs.accentIndicators) do
			if indicator.Parent then
				indicator.BackgroundColor3 = color
			end
		end
		for _, scrollbar in ipairs(refs.accentScrollbars) do
			if scrollbar.Parent then
				scrollbar.ScrollBarImageColor3 = color
			end
		end
		local gear = refs.getSettingsGearButton()
		if gear then
			gear.RefreshAccent()
		end
		runAccentRefreshers(color)
	end

	local function applyWindowTheme(name)
		local preset = getThemePresetByName(name or refs.defaultThemeName)
		refs.setThemeName(preset.name)
		appliedThemeName = preset.name
		applyThemeColors(preset.colors)
		if refs.railIsland and refs.railIsland.Parent then
			refs.railIsland.BackgroundColor3 = THEME.sidebar
		end
		if refs.sheetIsland and refs.sheetIsland.Parent then
			refs.sheetIsland.BackgroundColor3 = THEME.content
		end
		if refs.profileCard and refs.profileCard.Parent then
			refs.profileCard.BackgroundColor3 = THEME.card
		end
		for _, panelStroke in ipairs(refs.windowStrokes or {}) do
			if panelStroke.Parent then
				panelStroke.Color = THEME.stroke
			end
		end
		local pageTitle = refs.getPageTitle()
		if pageTitle and pageTitle.Parent then
			pageTitle.TextColor3 = THEME.text
		end
		applyThemeTargets()
		runThemeRefreshers()
		applyWindowAccent(appliedAccentColor)
	end

	local function scaleFromWindowSize(size)
		return math.clamp(
			math.floor(((size.X / WINDOW_SIZE.X + size.Y / WINDOW_SIZE.Y) / 2) * 100 + 0.5),
			WIN_BOUNDS.minScale,
			WIN_BOUNDS.maxScale
		)
	end

	local function sizeFromWindowScale(scalePercent)
		local scale = math.clamp(scalePercent or refs.defaultWindowScale, WIN_BOUNDS.minScale, WIN_BOUNDS.maxScale) / 100
		return Vector2.new(
			math.floor(WINDOW_SIZE.X * scale + 0.5),
			math.floor(WINDOW_SIZE.Y * scale + 0.5)
		)
	end

	local function applyWindowSize(size)
		local width = math.clamp(math.floor(size.X + 0.5), WIN_BOUNDS.minWidth, WIN_BOUNDS.maxWidth)
		local height = math.clamp(math.floor(size.Y + 0.5), WIN_BOUNDS.minHeight, WIN_BOUNDS.maxHeight)
		refs.root.Size = UDim2.fromOffset(width, height)
		refs.setWindowScale(scaleFromWindowSize(Vector2.new(width, height)))
	end

	local function applyWindowScale(scalePercent)
		local scale = math.clamp(math.floor(scalePercent or refs.defaultWindowScale), WIN_BOUNDS.minScale, WIN_BOUNDS.maxScale)
		refs.setWindowScale(scale)
		applyWindowSize(sizeFromWindowScale(scale))
	end

	local function applyContentTitleSize(size)
		local nextSize = math.clamp(
			math.floor(size or refs.defaultContentTitleSize),
			WIN_BOUNDS.minTitleSize,
			WIN_BOUNDS.maxTitleSize
		)
		refs.setContentTitleSize(nextSize)
		local pageTitle = refs.getPageTitle()
		if pageTitle then
			pageTitle.TextSize = nextSize
		end
	end

	local function applySavedWindowPosition(positionData)
		if type(positionData) ~= "table" then
			return
		end
		if type(positionData.xScale) ~= "number" or type(positionData.yScale) ~= "number" then
			return
		end
		refs.root.Position = UDim2.new(
			positionData.xScale,
			tonumber(positionData.xOffset) or 0,
			positionData.yScale,
			tonumber(positionData.yOffset) or 0
		)
	end

	return {
		applyWindowTransparency = applyWindowTransparency,
		applyWindowAccent = applyWindowAccent,
		applyWindowTheme = applyWindowTheme,
		applyWindowSize = applyWindowSize,
		applyWindowScale = applyWindowScale,
		applyContentTitleSize = applyContentTitleSize,
		applySavedWindowPosition = applySavedWindowPosition,
	}
end

local function createWindowState(refs)
	local windowVisible = true
	local toggleKeyConnection

	local function disconnectToggleKey()
		if toggleKeyConnection then
			toggleKeyConnection:Disconnect()
			toggleKeyConnection = nil
		end
	end

	local function setWindowVisible(isVisible)
		windowVisible = isVisible == true
		refs.root.Visible = windowVisible
		if not windowVisible and type(refs.onWindowHidden) == "function" then
			refs.onWindowHidden()
		end
		local fab = refs.getMobileFab()
		if fab then
			fab.Visible = refs.isMobile and refs.getShowMobileFab() and not windowVisible
		end
		refs.screenGui.Enabled = true
	end

	local function toggleWindowVisible()
		setWindowVisible(not windowVisible)
	end

	local function connectToggleKey(keyCode)
		disconnectToggleKey()
		refs.setToggleKeyCode(keyCode)
		if keyCode and not refs.isMobile then
			toggleKeyConnection = connectSignal(UserInputService.InputBegan, function(input, processed)
				if processed or SempatLibrary._listeningKeybind or SempatLibrary._lastCapturedInput == input then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.Keyboard then
					return
				end
				if input.KeyCode == keyCode then
					toggleWindowVisible()
				end
			end)
		end
	end

	local function wireDragResize()
		local dragging = false
		local dragStart
		local startPos
		local resizing = false
		local resizeDragStart
		local resizeStartSize

		local function beginWindowDrag(input)
			if resizing then
				return
			end
			if input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			dragging = true
			dragStart = input.Position
			startPos = refs.root.Position
		end

		local function endWindowDrag(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				if resizing then
					resizing = false
					refs.persistUiSettings()
				end
				dragging = false
				if refs.getRememberPosition() then
					refs.persistUiSettings()
				end
			end
		end

		connectSignal(refs.headerDragHandle.InputBegan, beginWindowDrag)

		local resizeHandleSize = refs.isMobile and 32 or RESIZE_HANDLE_SIZE
		local resizeHandle = new("TextButton", {
			Name = "ResizeHandle",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, 0),
			Size = UDim2.new(0, resizeHandleSize, 0, resizeHandleSize),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 30,
			Parent = refs.root,
		})

		local function createResizeGripLines()
			for index = 0, 2 do
				new("Frame", {
					Name = "GripLine" .. tostring(index + 1),
					BackgroundColor3 = THEME.muted,
					BorderSizePixel = 0,
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -2 - (index * 3), 1, -2),
					Size = UDim2.new(0, 8 - (index * 2), 0, 2),
					Rotation = -45,
					Parent = resizeHandle,
				})
			end
		end

		local resizeIconSize = refs.isMobile and 16 or SMALL_CHEVRON_ICON_SIZE
		local resizeIcon = createLucideImage(resizeHandle, LUCIDE_ICONS.resize, {
			name = "ResizeIcon",
			anchorPoint = Vector2.new(1, 1),
			position = UDim2.new(1, -4, 1, -4),
			size = resizeIconSize,
			color = THEME.muted,
			zIndex = 31,
		})
		if resizeIcon then
			registerThemeTarget(resizeIcon, "muted")
		end

		task.defer(function()
			task.defer(function()
				if not resizeHandle.Parent then
					return
				end
				if resizeIcon and resizeIcon.Visible then
					return
				end
				if resizeHandle:FindFirstChild("GripLine1") then
					return
				end
				createResizeGripLines()
			end)
		end)

		connectSignal(resizeHandle.InputBegan, function(input)
			if input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			resizing = true
			dragging = false
			resizeDragStart = input.Position
			resizeStartSize = refs.root.AbsoluteSize
		end)

		connectSignal(UserInputService.InputEnded, endWindowDrag)

		connectSignal(UserInputService.InputChanged, function(input)
			if not windowVisible then
				return
			end
			if resizing then
				if input.UserInputType ~= Enum.UserInputType.MouseMovement
					and input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				local delta = input.Position - resizeDragStart
				refs.applyWindowSize(Vector2.new(resizeStartSize.X + delta.X, resizeStartSize.Y + delta.Y))
				return
			end
			if not dragging then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - dragStart
				refs.root.Position = UDim2.new(
					startPos.X.Scale,
					startPos.X.Offset + delta.X,
					startPos.Y.Scale,
					startPos.Y.Offset + delta.Y
				)
			end
		end)
	end

	return {
		setWindowVisible = setWindowVisible,
		toggleWindowVisible = toggleWindowVisible,
		connectToggleKey = connectToggleKey,
		disconnectToggleKey = disconnectToggleKey,
		getWindowVisible = function()
			return windowVisible
		end,
		wireDragResize = wireDragResize,
	}
end

local function createWindowUiPersistence(w)
	local folderName = w.folderName

	local function persistUiSettings()
		if not (writefile and isfolder and makefolder) then
			return
		end
		pcall(function()
			if not isfolder(folderName) then
				makefolder(folderName)
			end
			local payload = {
				transparency = math.floor(w.getWindowTransparency() * 100 + 0.5),
				toggleKey = w.getToggleKeyName(),
				accentPreset = colorToPresetName(w.getAppliedAccentColor()),
				themePreset = w.getThemeName(),
				windowScale = w.getWindowScale(),
				windowWidth = w.root.Size.X.Offset,
				windowHeight = w.root.Size.Y.Offset,
				contentTitleSize = w.getContentTitleSize(),
				rememberPosition = w.getRememberPosition(),
				showOnStartup = w.getShowOnStartup(),
				showNotifications = w.getShowNotifications(),
				showMobileFab = w.getShowMobileFab(),
			}
			if w.getRememberPosition() then
				payload.position = {
					xScale = w.root.Position.X.Scale,
					xOffset = w.root.Position.X.Offset,
					yScale = w.root.Position.Y.Scale,
					yOffset = w.root.Position.Y.Offset,
				}
			end
			local fab = w.getMobileFab()
			if fab then
				payload.fabPosition = {
					x = fab.Position.X.Offset,
					y = fab.Position.Y.Offset,
				}
			end
			writefile(folderName .. "/ui_settings.json", HttpService:JSONEncode(payload))
		end)
	end

	local function loadUiSettings()
		if not (readfile and isfile) then
			return
		end
		local ok, decoded = pcall(function()
			local path = folderName .. "/ui_settings.json"
			if not isfile(path) then
				return nil
			end
			return HttpService:JSONDecode(readfile(path))
		end)
		if not ok or type(decoded) ~= "table" then
			return
		end
		if type(decoded.transparency) == "number" then
			local normalized = normalizeWindowTransparency(decoded.transparency)
			w.setWindowTransparency(normalized)
			w.applyWindowTransparency(normalized)
		end
		if type(decoded.accentPreset) == "string" then
			for _, preset in ipairs(ACCENT_PRESETS) do
				if preset.name == decoded.accentPreset then
					w.applyWindowAccent(preset.color)
					break
				end
			end
		end
		if type(decoded.themePreset) == "string" then
			w.applyWindowTheme(decoded.themePreset)
		end
		if type(decoded.toggleKey) == "string" and decoded.toggleKey ~= "" then
			local keyName = string.upper(decoded.toggleKey)
			w.setToggleKeyName(keyName)
			w.setToggleKeyCode(w.resolveToggleKeyCode(keyName))
		end
		if type(decoded.windowWidth) == "number" and type(decoded.windowHeight) == "number" then
			w.applyWindowSize(Vector2.new(decoded.windowWidth, decoded.windowHeight))
		elseif type(decoded.windowScale) == "number" then
			local scale = math.clamp(math.floor(decoded.windowScale), WIN_BOUNDS.minScale, WIN_BOUNDS.maxScale)
			w.setWindowScale(scale)
			w.applyWindowScale(scale)
		end
		if type(decoded.contentTitleSize) == "number" then
			w.applyContentTitleSize(decoded.contentTitleSize)
		end
		if decoded.rememberPosition == true then
			w.setRememberPosition(true)
			w.applySavedWindowPosition(decoded.position)
		end
		if type(decoded.showOnStartup) == "boolean" then
			w.setShowOnStartup(decoded.showOnStartup)
		end
		if type(decoded.showNotifications) == "boolean" then
			w.setShowNotifications(decoded.showNotifications)
		end
		if type(decoded.showMobileFab) == "boolean" then
			w.setShowMobileFab(decoded.showMobileFab)
		end
		w.setInitialFabPosition(fabPositionFromData(decoded.fabPosition))
	end

	return persistUiSettings, loadUiSettings
end

local function bindWindowPublicApi(window, w)
	function window:CreateTab(tabTitle, iconId)
		self._tabOrder += 1
		local tabId = "tab_" .. self._tabOrder

		local page = new("Frame", {
			Name = tabId,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			Parent = w.pages,
		})

		local scroll = new("ScrollingFrame", {
			Name = "Scroll",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.new(0, 0, 0, 0),
			ScrollBarThickness = 3,
			ScrollBarImageColor3 = appliedAccentColor,
			ScrollBarImageTransparency = 0.25,
			VerticalScrollBarInset = Enum.ScrollBarInset.None,
			CanvasSize = UDim2.new(),
			Parent = page,
		})
		table.insert(w.accentScrollbars, scroll)
		padding(scroll, 12, 24, 14, 14)

		local list = new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
			Parent = scroll,
		})
		connectSignal(list:GetPropertyChangedSignal("AbsoluteContentSize"), function()
			scheduleCanvasUpdate(scroll)
		end)

		local setSelected = createSidebarButton(w.tabScroll, window, {
			id = tabId,
			title = tabTitle or "Tab",
			icon = iconId,
			order = self._tabOrder,
			frame = page,
		}, w.railTooltip, w.isCompactLayout)

		local tabApi = createTabApi(page, scroll, w.pageTitle)
		tabApi._title = tabTitle

		self._tabs[tabId] = {
			id = tabId,
			title = tabTitle or "Tab",
			frame = page,
			scroll = scroll,
			api = tabApi,
			setSelected = setSelected,
		}

		if not self._selected then
			w.selectTab(tabId)
		end

		return tabApi
	end

	function window:Tab(props)
		props = props or {}
		return self:CreateTab(props.Title or props.Name or "Tab", props.Icon)
	end

	function window:CreatePopup(props)
		local popup = createPopup(w.screenGui, props or {}, w.accentScrollbars)
		self._popups = self._popups or {}
		table.insert(self._popups, popup)
		return popup
	end
	window.Popup = window.CreatePopup

	function window:CreateConfigPanel(props)
		if w.inspectorHost then
			return w.inspectorHost.createPanel(props or {})
		end
		return nil
	end
	window.ConfigPanel = window.CreateConfigPanel

	function window:CloseConfigPanel()
		if w.inspectorHost then
			return w.inspectorHost.close()
		end
		return false
	end

	function window:SetCurrentConfig(_cfg)
		return nil
	end

	function window:SaveConfiguration()
		return SempatLibrary:SaveConfiguration()
	end

	function window:LoadConfiguration()
		local wasLoaded = configurationSaving.loaded
		configurationSaving.loaded = false
		local result = SempatLibrary:LoadConfiguration()
		configurationSaving.loaded = wasLoaded or true
		return result
	end

	function window:Toggle(state)
		if state == nil then
			w.toggleWindowVisible()
			return w.getWindowVisible()
		end
		w.setWindowVisible(state ~= false)
		return w.getWindowVisible()
	end

	function window:IsOpen()
		return not w.destroyed and w.getWindowVisible()
	end

	function window:IsDestroyed()
		return w.destroyed == true
	end

	function window:SetTransparency(value)
		if type(value) ~= "number" then
			return w.getWindowTransparency()
		end
		return w.setWindowTransparency(value)
	end

	function window:GetTransparency()
		return w.getWindowTransparency()
	end

	function window:SetAccentColor(color)
		if typeof(color) ~= "Color3" then
			return appliedAccentColor
		end
		w.applyWindowAccent(color)
		w.persistUiSettings()
		return appliedAccentColor
	end

	function window:GetAccentColor()
		return appliedAccentColor
	end

	function window:GetThemePreset()
		return w.getThemeName()
	end

	function window:SetThemePreset(name)
		if type(name) ~= "string" or trimText(name) == "" then
			return w.getThemeName()
		end
		w.applyWindowTheme(name)
		w.persistUiSettings()
		return w.getThemeName()
	end

	function window:SetToggleKeybind(keyName)
		if type(keyName) ~= "string" or trimText(keyName) == "" then
			return w.getToggleKeyName()
		end
		local cleaned = string.upper(trimText(keyName))
		local keyCode = w.resolveToggleKeyCode(cleaned)
		if not keyCode then
			return w.getToggleKeyName()
		end
		w.setToggleKeyName(cleaned)
		w.connectToggleKey(keyCode)
		w.persistUiSettings()
		return w.getToggleKeyName()
	end

	function window:GetToggleKeybind()
		return w.getToggleKeyName()
	end

	function window:OpenSettings()
		w.lastSelectedTabId = window._selected
		w.selectSettings()
	end

	function window:CloseSettings()
		if not w.closeUiSettings() then
			return
		end
		if w.lastSelectedTabId and window._tabs[w.lastSelectedTabId] then
			w.selectTab(w.lastSelectedTabId)
		end
	end

	function window:Destroy()
		if w.destroyed then
			return
		end
		w.destroyed = true
		if w.railTooltip then
			w.railTooltip.hide()
			if activeRailTooltip == w.railTooltip then
				activeRailTooltip = nil
			end
		end
		if w.inspectorHost then
			w.inspectorHost.close()
			if activeInspectorHost == w.inspectorHost then
				activeInspectorHost = nil
			end
		end
		w.disconnectToggleKey()
		w.screenGui:Destroy()
		if w.connectionRegistry then
			w.connectionRegistry:Cleanup()
		end
		if activeConnectionRegistry == w.connectionRegistry then
			activeConnectionRegistry = nil
		end
		clearAccentRefreshers()
		clearThemeRegistry()
	end
end

function SempatLibrary:CreateWindow(settings)
	settings = settings or {}
	clearThemeRegistry()
	local windowConnectionRegistry = createConnectionRegistry()
	activeConnectionRegistry = windowConnectionRegistry
	task.spawn(loadIconsLibrary)
	local parent = settings.Parent or getGuiParent()
	ensureOverlayGuis(parent)

	local title = settings.Name or settings.Title or "Sempat UI"
	local subtitle = settings.LoadingSubtitle or settings.SubTitle or "SempatUI • Dev Version"
	local folderName = settings.Folder
		or (settings.ConfigurationSaving and settings.ConfigurationSaving.FolderName)
		or "SempatUI"
	local configSettings = settings.ConfigurationSaving or {}
	configurationSaving.enabled = configSettings.Enabled == true
	configurationSaving.autoSave = configurationSaving.enabled
		and (configSettings.AutoSave == true)
	configurationSaving.autoLoad = configurationSaving.enabled
		and (configSettings.AutoLoad == true)
	configurationSaving.folder = configSettings.FolderName or folderName
	configurationSaving.fileName = configSettings.FileName or tostring(game.PlaceId)
	configurationSaving.autoNotify = configSettings.AutoNotify == true
	configurationSaving.loaded = false
	if configurationSaving.enabled then
		ensureConfigurationFolder(configurationSaving.folder)
	end
	local configAutoLoad = configurationSaving.autoLoad
	local isMobile = isMobileDevice()

	if typeof(settings.AccentColor) == "Color3" then
		appliedAccentColor = settings.AccentColor
	elseif type(settings.Accent) == "string" then
		local accentColor = resolveElementColor(settings.Accent)
		if accentColor then
			appliedAccentColor = accentColor
		end
	else
		appliedAccentColor = THEME.accent
	end
	applyAccentTheme(appliedAccentColor)

	local defaultAccentColor = appliedAccentColor

	local screenGui = new("ScreenGui", {
		Name = "SempatUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 500,
		Parent = parent,
	})
	protect(screenGui)

	local root = new("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, WINDOW_SIZE.X, 0, WINDOW_SIZE.Y),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Visible = false,
		Parent = screenGui,
	})

	local accentTargets = {}
	local accentIndicators = {}
	local accentScrollbars = {}

	local railTooltip = createRailTooltipController(screenGui)
	activeRailTooltip = railTooltip
	local windowLogo = createWindowLogoController(settings, title, appliedAccentColor, folderName)
	registerAccentRefresher(windowLogo.refreshAccent)

	local firstTabId = nil
	local selectTabRef = nil

	local sidebarParts = createWindowSidebar(root, accentScrollbars, windowLogo, title, railTooltip, function()
		if firstTabId and type(selectTabRef) == "function" then
			selectTabRef(firstTabId)
		end
	end)
	local railIsland = sidebarParts.sidebar
	local railStroke = sidebarParts.railStroke
	local tabScroll = sidebarParts.tabScroll
	local profileCard = sidebarParts.profileCard

	local sheetIsland = new("Frame", {
		Name = "SheetIsland",
		BackgroundColor3 = THEME.content,
		BorderSizePixel = 0,
		Position = UDim2.new(0, SIDEBAR_WIDTH + RAIL.gap, 0, 0),
		Size = UDim2.new(1, -(SIDEBAR_WIDTH + RAIL.gap), 1, 0),
		ClipsDescendants = true,
		Parent = root,
	})
	corner(sheetIsland, CORNER)
	local sheetStroke = stroke(sheetIsland, THEME.stroke, 0.2)
	registerThemeTarget(sheetIsland, "content")
	registerThemeTarget(sheetStroke, "stroke")

	local headerParts = createWindowHeader(sheetIsland, settings, title, subtitle, windowLogo)
	local headerBar = headerParts.headerBar
	local headerDragHandle = headerParts.headerDragHandle
	local subtitleLabel = headerParts.subtitleLabel
	local pageTitle = headerParts.pageTitle

	local isCompactLayout = false
	local function applyResponsiveWindowLayout(widthPx)
		local targetCompact = (tonumber(widthPx) or root.AbsoluteSize.X) < RAIL.compactBreakpoint
		if targetCompact == isCompactLayout and sheetIsland.Parent then
			-- Still ensure geometry matches when initialized
			if targetCompact then
				sheetIsland.Position = UDim2.fromOffset(0, 0)
				sheetIsland.Size = UDim2.new(1, 0, 1, -(RAIL.compactDockHeight + 8))
			else
				sheetIsland.Position = UDim2.new(0, SIDEBAR_WIDTH + RAIL.gap, 0, 0)
				sheetIsland.Size = UDim2.new(1, -(SIDEBAR_WIDTH + RAIL.gap), 1, 0)
			end
			return
		end
		isCompactLayout = targetCompact
		sidebarParts.setCompactMode(isCompactLayout)
		headerParts.setCompactMode(isCompactLayout)
		if isCompactLayout then
			sheetIsland.Position = UDim2.fromOffset(0, 0)
			sheetIsland.Size = UDim2.new(1, 0, 1, -(RAIL.compactDockHeight + 8))
		else
			sheetIsland.Position = UDim2.new(0, SIDEBAR_WIDTH + RAIL.gap, 0, 0)
			sheetIsland.Size = UDim2.new(1, -(SIDEBAR_WIDTH + RAIL.gap), 1, 0)
		end
	end
	connectSignal(root:GetPropertyChangedSignal("AbsoluteSize"), function()
		if root.Parent then
			applyResponsiveWindowLayout(root.AbsoluteSize.X)
		end
	end)

	local windowTransparency = 0
	if settings.WindowTransparency ~= nil then
		windowTransparency = normalizeWindowTransparency(settings.WindowTransparency)
	elseif settings.Transparency ~= nil then
		windowTransparency = normalizeWindowTransparency(settings.Transparency)
	end
	local defaultWindowTransparency = windowTransparency

	local windowPanels = { railIsland, sheetIsland }
	local windowStrokes = { railStroke, sheetStroke }
	local settingsGearButton
	local defaultThemeName = DEFAULT_THEME_NAME
	local themeName = defaultThemeName

	local defaultContentTitleSize = WIN_BOUNDS.defaultTitleSize
	local contentTitleSize = defaultContentTitleSize
	local defaultWindowScale = WIN_BOUNDS.defaultScale
	local windowScale = defaultWindowScale
	local defaultRememberPosition = false
	local rememberPosition = defaultRememberPosition
	local defaultShowOnStartup = settings.ShowOnStartup ~= false
	local showOnStartup = defaultShowOnStartup
	local defaultShowNotifications = settings.ShowNotifications ~= false
	local showNotifications = defaultShowNotifications
	SempatLibrary:SetNotificationsEnabled(showNotifications)
	local defaultShowMobileFab = true
	local showMobileFab = defaultShowMobileFab
	local initialFabPosition = nil
	local CENTER_WINDOW_POSITION = UDim2.fromScale(0.5, 0.5)

	local themeRefs = {
		root = root,
		railIsland = railIsland,
		sheetIsland = sheetIsland,
		windowPanels = windowPanels,
		windowStrokes = windowStrokes,
		accentTargets = accentTargets,
		accentIndicators = accentIndicators,
		accentScrollbars = accentScrollbars,
		headerBar = headerBar,
		profileCard = profileCard,
		subtitleLabel = subtitleLabel,
		defaultThemeName = defaultThemeName,
		defaultWindowScale = defaultWindowScale,
		defaultContentTitleSize = defaultContentTitleSize,
		getSettingsGearButton = function()
			return settingsGearButton
		end,
		getPageTitle = function()
			return pageTitle
		end,
		setThemeName = function(value)
			themeName = value
		end,
		setWindowScale = function(value)
			windowScale = value
		end,
		setContentTitleSize = function(value)
			contentTitleSize = value
		end,
	}
	local themeApi = createWindowThemeApi(themeRefs)
	local applyWindowTransparency = themeApi.applyWindowTransparency
	local applyWindowAccent = themeApi.applyWindowAccent
	local applyWindowTheme = themeApi.applyWindowTheme
	local applyWindowSize = function(size)
		themeApi.applyWindowSize(size)
		applyResponsiveWindowLayout(root.Size.X.Offset)
	end
	local applyWindowScale = function(scalePercent)
		themeApi.applyWindowScale(scalePercent)
		applyResponsiveWindowLayout(root.Size.X.Offset)
	end
	local applyContentTitleSize = themeApi.applyContentTitleSize
	local applySavedWindowPosition = themeApi.applySavedWindowPosition

	applyWindowTheme(themeName)
	applyWindowTransparency(windowTransparency)
	applyWindowScale(windowScale)
	applyContentTitleSize(contentTitleSize)
	if isMobile and screenGui.AbsoluteSize.X > 0 and screenGui.AbsoluteSize.X < 520 then
		applyWindowSize(Vector2.new(
			math.clamp(screenGui.AbsoluteSize.X - 24, WIN_BOUNDS.minWidth, WINDOW_SIZE.X),
			math.clamp(screenGui.AbsoluteSize.Y - 120, WIN_BOUNDS.minHeight, 480)
		))
	end

	local function resolveToggleKeyName(keybindSetting)
		if keybindSetting ~= nil then
			if type(keybindSetting) == "string" then
				return string.upper(keybindSetting)
			elseif typeof(keybindSetting) == "EnumItem" and keybindSetting.EnumType == Enum.KeyCode then
				return keybindSetting.Name
			end
		end
		return "K"
	end

	local function resolveToggleKeyCode(keyName)
		if type(keyName) ~= "string" or keyName == "" then
			return nil
		end
		return Enum.KeyCode[string.upper(keyName)]
	end

	local defaultToggleKeyName = resolveToggleKeyName(settings.ToggleUIKeybind)
	local toggleKeyName = defaultToggleKeyName
	local toggleKeyCode = resolveToggleKeyCode(toggleKeyName)
	local mobileFab
	local uiSettingsPage
	local lastSelectedTabId

	local uiCtx = {
		folderName = folderName,
		root = root,
		applyWindowTransparency = applyWindowTransparency,
		applyWindowAccent = applyWindowAccent,
		applyWindowTheme = applyWindowTheme,
		resolveToggleKeyCode = resolveToggleKeyCode,
		applyWindowSize = applyWindowSize,
		applyWindowScale = applyWindowScale,
		applyContentTitleSize = applyContentTitleSize,
		applySavedWindowPosition = applySavedWindowPosition,
		getWindowTransparency = function()
			return windowTransparency
		end,
		setWindowTransparency = function(value)
			windowTransparency = value
		end,
		getToggleKeyName = function()
			return toggleKeyName
		end,
		setToggleKeyName = function(value)
			toggleKeyName = value
		end,
		setToggleKeyCode = function(value)
			toggleKeyCode = value
		end,
		getAppliedAccentColor = function()
			return appliedAccentColor
		end,
		getThemeName = function()
			return themeName
		end,
		getWindowScale = function()
			return windowScale
		end,
		setWindowScale = function(value)
			windowScale = value
		end,
		getContentTitleSize = function()
			return contentTitleSize
		end,
		getRememberPosition = function()
			return rememberPosition
		end,
		setRememberPosition = function(value)
			rememberPosition = value
		end,
		getShowOnStartup = function()
			return showOnStartup
		end,
		setShowOnStartup = function(value)
			showOnStartup = value == true
		end,
		getShowNotifications = function()
			return showNotifications
		end,
		setShowNotifications = function(value)
			showNotifications = value == true
			SempatLibrary:SetNotificationsEnabled(showNotifications)
		end,
		getShowMobileFab = function()
			return showMobileFab
		end,
		setShowMobileFab = function(value)
			showMobileFab = value
		end,
		getMobileFab = function()
			return mobileFab
		end,
		setInitialFabPosition = function(value)
			initialFabPosition = value
		end,
	}
	local persistUiSettings, loadUiSettings = createWindowUiPersistence(uiCtx)
	loadUiSettings()
	applyResponsiveWindowLayout(root.Size.X.Offset)

	local inspectorHostRef = nil
	local stateRefs = {
		root = root,
		screenGui = screenGui,
		headerDragHandle = headerDragHandle,
		isMobile = isMobile,
		onWindowHidden = function()
			railTooltip.hide()
			if inspectorHostRef then
				inspectorHostRef.close()
			end
		end,
		getShowMobileFab = function()
			return showMobileFab
		end,
		getMobileFab = function()
			return mobileFab
		end,
		getRememberPosition = function()
			return rememberPosition
		end,
		persistUiSettings = persistUiSettings,
		applyWindowSize = applyWindowSize,
		setToggleKeyCode = function(value)
			toggleKeyCode = value
		end,
	}
	local windowState = createWindowState(stateRefs)
	local setWindowVisible = windowState.setWindowVisible
	local toggleWindowVisible = windowState.toggleWindowVisible
	local connectToggleKey = windowState.connectToggleKey
	local disconnectToggleKey = windowState.disconnectToggleKey

	mobileFab = createMobileFab(screenGui, settings, title, function()
		setWindowVisible(true)
	end, {
		initialPosition = initialFabPosition,
		logoController = windowLogo,
		onPositionChanged = function()
			persistUiSettings()
		end,
	})
	setWindowVisible(showOnStartup)

	local mobileFabStroke = mobileFab:FindFirstChildOfClass("UIStroke")
	if mobileFabStroke then
		table.insert(accentTargets, mobileFabStroke)
	end

	local minimizeButton = windowChromeButton(headerBar, "MinimizeButton", LUCIDE_ICONS.minimize, -44, toggleWindowVisible)

	local closeButton = windowChromeButton(headerBar, "CloseButton", LUCIDE_ICONS.close, -12, function()
		setWindowVisible(false)
	end)

	local pages = new("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, HEADER_HEIGHT),
		Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
		ClipsDescendants = true,
		Parent = sheetIsland,
	})

	local window = {
		_screenGui = screenGui,
		_root = root,
		_pages = pages,
		_tabs = {},
		_tabOrder = 0,
		_selected = nil,
		_setSelected = nil,
		Folder = folderName,
		ConfigManager = nil,
	}

	local inspectorHost = createWindowInspectorHost(pages, accentScrollbars, function(isOpen, isNarrow, leftWidthPx)
		for id, tabInfo in pairs(window._tabs) do
			if tabInfo.scroll and tabInfo.scroll.Parent then
				if isOpen and isNarrow then
					tabInfo.scroll.Visible = false
					tabInfo.scroll.Size = UDim2.fromScale(1, 1)
				elseif isOpen and not isNarrow and type(leftWidthPx) == "number" and leftWidthPx > 0 then
					tabInfo.scroll.Visible = (id == window._selected)
					tabInfo.scroll.Size = UDim2.new(0, leftWidthPx, 1, 0)
					scheduleCanvasUpdate(tabInfo.scroll)
				else
					tabInfo.scroll.Visible = (id == window._selected)
					tabInfo.scroll.Size = UDim2.fromScale(1, 1)
					scheduleCanvasUpdate(tabInfo.scroll)
				end
			end
		end
	end)
	inspectorHostRef = inspectorHost
	activeInspectorHost = inspectorHost

	local function closeUiSettings()
		if not uiSettingsPage or not uiSettingsPage.IsOpen() then
			return false
		end
		uiSettingsPage.Close()
		if settingsGearButton then
			settingsGearButton.SetActive(false)
		end
		return true
	end

	local function selectTab(tabId)
		closeUiSettings()
		inspectorHost.close()
		railTooltip.hide()
		for id, tabInfo in pairs(window._tabs) do
			tabInfo.setSelected(id == tabId)
			if id == tabId then
				pageTitle.Text = tabInfo.title
			end
		end
		if not firstTabId then
			firstTabId = tabId
		end
		window._selected = tabId
		lastSelectedTabId = tabId
	end
	selectTabRef = selectTab

	local function selectSettings()
		closeActiveDropdown()
		inspectorHost.close()
		railTooltip.hide()
		for _, tabInfo in pairs(window._tabs) do
			tabInfo.setSelected(false)
		end
		window._selected = nil
		pageTitle.Text = "UI Configuration"
		if uiSettingsPage then
			uiSettingsPage.Open()
		end
		if settingsGearButton then
			settingsGearButton.SetActive(true)
		end
	end

	window.selectTab = selectTab
	window.selectSettings = selectSettings

	local function resetUiSettingsToDefaults()
		windowTransparency = defaultWindowTransparency
		applyWindowTransparency(windowTransparency)
		applyWindowAccent(defaultAccentColor)
		applyWindowTheme(defaultThemeName)
		toggleKeyName = defaultToggleKeyName
		connectToggleKey(resolveToggleKeyCode(toggleKeyName))
		windowScale = defaultWindowScale
		applyWindowScale(windowScale)
		applyContentTitleSize(defaultContentTitleSize)
		rememberPosition = defaultRememberPosition
		showOnStartup = defaultShowOnStartup
		showNotifications = defaultShowNotifications
		SempatLibrary:SetNotificationsEnabled(showNotifications)
		showMobileFab = defaultShowMobileFab
		root.Position = CENTER_WINDOW_POSITION
		if mobileFab and mobileFab.SetFabPosition then
			mobileFab:SetFabPosition(getDefaultFabPosition(screenGui))
		end
		setWindowVisible(windowState.getWindowVisible())
		persistUiSettings()
	end

	local uiSettingsConfig = {
		isMobile = isMobile,
		accentScrollbars = accentScrollbars,
		getTransparencyPercent = function()
			return math.floor(windowTransparency * 100 + 0.5)
		end,
		setTransparencyPercent = function(value)
			windowTransparency = normalizeWindowTransparency(value)
			applyWindowTransparency(windowTransparency)
			persistUiSettings()
		end,
		getToggleKeyName = function()
			return toggleKeyName
		end,
		setToggleKeyName = function(value)
			local cleaned = trimText(tostring(value or ""))
			if cleaned == "" then
				return
			end
			cleaned = string.upper(cleaned)
			local keyCode = resolveToggleKeyCode(cleaned)
			if not keyCode then
				SempatLibrary:Notify({
					Title = "UI Configuration",
					Content = "Invalid key: " .. cleaned,
				})
				return
			end
			toggleKeyName = cleaned
			connectToggleKey(keyCode)
			persistUiSettings()
		end,
		getAccentColor = function()
			return appliedAccentColor
		end,
		setAccentColor = function(color)
			applyWindowAccent(color)
			persistUiSettings()
		end,
		getThemePreset = function()
			return themeName
		end,
		setThemePreset = function(value)
			local picked = type(value) == "table" and value[1] or value
			if type(picked) ~= "string" or picked == "" then
				return
			end
			applyWindowTheme(picked)
			persistUiSettings()
		end,
		resetToDefaults = resetUiSettingsToDefaults,
		clearSavedUiSettings = function()
			if delfile and isfile then
				local path = folderName .. "/ui_settings.json"
				if isfile(path) then
					pcall(delfile, path)
				end
			end
			resetUiSettingsToDefaults()
		end,
		getWindowScale = function()
			return windowScale
		end,
		setWindowScale = function(value)
			windowScale = math.clamp(math.floor(tonumber(value) or defaultWindowScale), WIN_BOUNDS.minScale, WIN_BOUNDS.maxScale)
			applyWindowScale(windowScale)
			persistUiSettings()
		end,
		getContentTitleSize = function()
			return contentTitleSize
		end,
		setContentTitleSize = function(value)
			applyContentTitleSize(value)
			persistUiSettings()
		end,
		getRememberPosition = function()
			return rememberPosition
		end,
		setRememberPosition = function(value)
			rememberPosition = value == true
			persistUiSettings()
		end,
		getShowOnStartup = function()
			return showOnStartup
		end,
		setShowOnStartup = function(value)
			showOnStartup = value == true
			persistUiSettings()
		end,
		getShowNotifications = function()
			return showNotifications
		end,
		setShowNotifications = function(value)
			showNotifications = value == true
			SempatLibrary:SetNotificationsEnabled(showNotifications)
			persistUiSettings()
		end,
		getShowMobileFab = function()
			return showMobileFab
		end,
		setShowMobileFab = function(value)
			showMobileFab = value == true
			setWindowVisible(windowState.getWindowVisible())
			persistUiSettings()
		end,
		resetWindowPosition = function()
			root.Position = CENTER_WINDOW_POSITION
			persistUiSettings()
		end,
		getAboutText = function()
			return string.format(
				"Sempat UI v%s\nConfig folder: %s",
				tostring(SempatLibrary.Version),
				tostring(folderName)
			)
		end,
	}

	uiSettingsPage = createUiSettingsPage(pages, uiSettingsConfig)

	settingsGearButton = windowIconButton(headerBar, "SettingsButton", -76, function()
		if uiSettingsPage.IsOpen() then
			uiSettingsPage.Close()
			settingsGearButton.SetActive(false)
			if lastSelectedTabId and window._tabs[lastSelectedTabId] then
				selectTab(lastSelectedTabId)
			end
		else
			lastSelectedTabId = window._selected
			selectSettings()
		end
	end, minimizeButton)

	local w = {
		connectionRegistry = windowConnectionRegistry,
		destroyed = false,
		pages = pages,
		tabScroll = tabScroll,
		railTooltip = railTooltip,
		inspectorHost = inspectorHost,
		isCompactLayout = function()
			return isCompactLayout
		end,
		accentScrollbars = accentScrollbars,
		accentIndicators = accentIndicators,
		pageTitle = pageTitle,
		selectTab = selectTab,
		selectSettings = selectSettings,
		closeUiSettings = closeUiSettings,
		lastSelectedTabId = lastSelectedTabId,
		screenGui = screenGui,
		toggleWindowVisible = toggleWindowVisible,
		setWindowVisible = setWindowVisible,
		getWindowVisible = windowState.getWindowVisible,
		getWindowTransparency = function()
			return math.floor(windowTransparency * 100 + 0.5)
		end,
		setWindowTransparency = function(value)
			windowTransparency = normalizeWindowTransparency(value)
			applyWindowTransparency(windowTransparency)
			return windowTransparency
		end,
		applyWindowAccent = applyWindowAccent,
		applyWindowTheme = applyWindowTheme,
		persistUiSettings = persistUiSettings,
		getThemeName = function()
			return themeName
		end,
		getToggleKeyName = function()
			return toggleKeyName
		end,
		setToggleKeyName = function(value)
			toggleKeyName = value
		end,
		connectToggleKey = connectToggleKey,
		resolveToggleKeyCode = resolveToggleKeyCode,
		disconnectToggleKey = disconnectToggleKey,
	}
	bindWindowPublicApi(window, w)

	-- Simple config manager stub for WindUI config tab compatibility.
	if folderName and writefile and makefolder and isfolder then
		local configManager = {
			_folder = folderName,
			_path = folderName,
		}

		function configManager:Save(name, data)
			if type(name) ~= "string" or type(data) ~= "table" then
				return false
			end
			pcall(function()
				if not isfolder(folderName) then
					makefolder(folderName)
				end
				local fileName = folderName .. "/" .. name .. ".json"
				writefile(fileName, HttpService:JSONEncode(data))
			end)
			return true
		end

		function configManager:Load(name)
			if type(name) ~= "string" then
				return nil
			end
			local ok, data = pcall(function()
				local fileName = folderName .. "/" .. name .. ".json"
				if isfile and isfile(fileName) and readfile then
					return HttpService:JSONDecode(readfile(fileName))
				end
				return nil
			end)
			if ok then
				return data
			end
			return nil
		end

		function configManager:Delete(name)
			if delfile and isfile then
				local fileName = folderName .. "/" .. name .. ".json"
				if isfile(fileName) then
					pcall(delfile, fileName)
				end
			end
		end

		function configManager:AllConfigs()
			if listfiles and isfolder and isfolder(folderName) then
				local files = {}
				for _, path in ipairs(listfiles(folderName)) do
					local name = string.match(path, "([^/\\]+)%.json$")
					if name then
						table.insert(files, name)
					end
				end
				return files
			end
			return {}
		end

		window.ConfigManager = configManager
	end

	connectToggleKey(toggleKeyCode)
	windowState.wireDragResize()

	if configurationSaving.enabled and configAutoLoad then
		task.defer(function()
			SempatLibrary:LoadConfiguration()
			configurationSaving.loaded = true
		end)
	else
		task.defer(function()
			configurationSaving.loaded = true
		end)
	end

	return window
end

return SempatLibrary
