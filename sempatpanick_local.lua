local baseURL = "http://127.0.0.1:5500"

local games = {
	[83369512629707] = baseURL .. "/games/rayfield/sawah_indo.lua",
	[128070940451265] = baseURL .. "/games/rayfield/speed_bike_escape.lua",
	[2693023319] = baseURL .. "/games/rayfield/expedition_antartica.lua",
	[103593441753340] = baseURL .. "/games/rayfield/find_the_button.lua",
	[82775216869079] = baseURL .. "/games/rayfield/find_the_button.lua",
	[111385005478215] = baseURL .. "/games/sempat/fish_and_monsters.lua",
	[14963184269] = baseURL .. "/games/rayfield/mount_sumbing.lua",
	[76964310785698] = baseURL .. "/games/sempat/mount_yahayuk.lua",
	[135285569232987] = baseURL .. "/games/sempat/mount_velora.lua",
	[84918151469196] = baseURL .. "/games/sempat/mount_noxera.lua",
	[130444125462169] = baseURL .. "/games/sempat/mount_daun.lua",
	[82683242850322] = baseURL .. "/games/sempat/mount_victor.lua",
	[118098747383977] = baseURL .. "/games/rayfield/mancing_indo.lua",
	[78404864377525] = baseURL .. "/games/rayfield/mancing_indo_galatama.lua",
	[77843161404023 ] = baseURL .. "/games/sempat/run_a_restaurant.lua",
	[79268393072444] = baseURL .. "/games/sempat/sell_lemons.lua",
	[92416421522960] = baseURL .. "/games/rayfield/slime_rng.lua",
	[93978595733734] = baseURL .. "/games/rayfield/violence_district.lua",
	[95496064393804] = baseURL .. "/games/sempat/find_the_chameleons.lua",
	[120336108521610] = baseURL .. "/games/sempat/capybara_onsen.lua",
	[97410220632721] = baseURL .. "/games/sempat/dropzone.lua",
	[116409709288055] = baseURL .. "/games/sempat/dropzone.lua",
	[120106997279538] = baseURL .. "/games/sempat/dropzone.lua",
	[126053292546368] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[126641990194443] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[108525579874146] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[95981873281930] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[83618065917332] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[85553143680843] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[91808132832703] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[131088854031226] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
	[101518233812412] = baseURL .. "/games/sempat/bedfights_fearless_contract.lua",
}

local excludedGameIds = {
	[121864768012064] = true,
	[79378095465365] = true,
}

local function stripSourceBom(source)
	if type(source) ~= "string" then
		return source
	end
	if source:byte(1) == 0xEF and source:byte(2) == 0xBB and source:byte(3) == 0xBF then
		return source:sub(4)
	end
	return source
end

local function loadBootstrap()
	local okReq, mod = pcall(require, "functions/loader/bootstrap")
	if okReq and type(mod) == "table" and type(mod.start) == "function" then
		return mod
	end

	okReq, mod = pcall(require, "../functions/loader/bootstrap")
	if okReq and type(mod) == "table" and type(mod.start) == "function" then
		return mod
	end

	local url = baseURL .. "/functions/loader/bootstrap.lua"
	local okGet, source = pcall(function()
		return game:HttpGet(url)
	end)
	if not okGet or type(source) ~= "string" or #source < 32 then
		error("[sempatpanick] failed to load bootstrap: " .. tostring(source))
	end

	source = stripSourceBom(source)

	local compile = loadstring or load
	local chunk, err = compile(source, "functions/loader/bootstrap")
	if type(chunk) ~= "function" then
		error("[sempatpanick] bootstrap compile failed: " .. tostring(err))
	end

	local okRun, result = pcall(chunk)
	if not okRun or type(result) ~= "table" or type(result.start) ~= "function" then
		error("[sempatpanick] bootstrap run failed: " .. tostring(result))
	end

	return result
end

local bootstrap = loadBootstrap()
bootstrap.start(baseURL, games, excludedGameIds)
