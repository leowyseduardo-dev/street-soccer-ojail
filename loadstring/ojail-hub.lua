--[[
	OJail Hub — Realistic Street Soccer
	Krita-style module set, redesigned interface.

	loadstring(game:HttpGet("https://raw.githubusercontent.com/leowyseduardo-dev/street-soccer-ojail/main/loadstring/ojail-hub.lua"))()

	Modules: Auto Dive, Auto Tackle, Auto Dribble, Auto Shoot, Auto Pick GK,
	Speed, Infinite Stamina, Tackle Booster, Dive Booster, Anti AFK,
	Reach, Header Reach, GK Reach, Celebration Bypass, Dribble Bypass,
	Jersey Changer, Ping Spoofer, Gamepass Bypass, Anti-Cheat Bypass.

	Client-side. The interface is hand-built; no external UI library.
]]

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ============================================================
-- GUARDIA CLIENTE
-- El anti-cheat del juego es cliente: revisa
-- AssemblyLinearVelocity y llama player:Kick. El movimiento
-- CFrame no sube esa velocidad; el hook de Kick es la segunda capa.
-- ============================================================

local guardActive = true
local guardRestores = {}
local guardHooks = {}
local guardConnections = {}

local BLOCKED_REMOTE_PATTERNS = {
	"anticheat",
	"anti_cheat",
	"anti-cheat",
	"acreport",
	"acflag",
	"ac_kick",
	"acban",
	"reportcheat",
	"cheatdetect",
	"exploitreport",
	"banrequest",
	"kickrequest",
}

local ANTI_CHEAT_SCRIPT_PATTERNS = {
	"anticheat",
	"anti_cheat",
	"anti-cheat",
	"acguard",
	"acscript",
	"exploitguard",
	"cheatdetector",
	"cheatguard",
}

local function matchesAny(name, patterns)
	local lower = tostring(name):lower()
	for _, pattern in ipairs(patterns) do
		if lower:find(pattern, 1, true) then
			return true
		end
	end
	return false
end

local function isBlockedRemote(remote)
	if typeof(remote) ~= "Instance" then
		return false
	end
	return matchesAny(remote.Name, BLOCKED_REMOTE_PATTERNS)
end

local function installKickGuard()
	if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
		local original
		local ok = pcall(function()
			original = hookmetamethod(game, "__namecall", function(self, ...)
				if not guardActive then
					return original(self, ...)
				end
				local method = getnamecallmethod()
				if method == "Kick" and self == LocalPlayer then
					return
				end
				if (method == "FireServer" or method == "InvokeServer") and isBlockedRemote(self) then
					return
				end
				return original(self, ...)
			end)
		end)
		if ok and original then
			table.insert(guardRestores, function()
				pcall(hookmetamethod, game, "__namecall", original)
			end)
			return
		end
	end

	if type(getrawmetatable) == "function"
		and type(setreadonly) == "function"
		and type(getnamecallmethod) == "function"
	then
		local okMeta, meta = pcall(getrawmetatable, game)
		if not okMeta or not meta or type(meta.__namecall) ~= "function" then
			return
		end
		local original = meta.__namecall
		local okReadonly = pcall(setreadonly, meta, false)
		if not okReadonly then
			return
		end
		local wrap = type(newcclosure) == "function" and newcclosure or function(fn)
			return fn
		end
		meta.__namecall = wrap(function(self, ...)
			if not guardActive then
				return original(self, ...)
			end
			local method = getnamecallmethod()
			if method == "Kick" and self == LocalPlayer then
				return
			end
			if (method == "FireServer" or method == "InvokeServer") and isBlockedRemote(self) then
				return
			end
			return original(self, ...)
		end)
		pcall(setreadonly, meta, true)
		table.insert(guardRestores, function()
			pcall(setreadonly, meta, false)
			meta.__namecall = original
			pcall(setreadonly, meta, true)
		end)
	end
end

local function hookBlockedRemote(remote)
	if not guardActive or not remote then
		return
	end
	if type(hookfunction) ~= "function" or type(restorefunction) ~= "function" then
		return
	end
	local method = remote:IsA("RemoteFunction") and "InvokeServer" or "FireServer"
	local original
	local ok = pcall(function()
		original = hookfunction(remote[method], function(self, ...)
			if not guardActive then
				return original(self, ...)
			end
			return
		end)
	end)
	if ok and original then
		table.insert(guardHooks, function()
			pcall(restorefunction, original)
		end)
	end
end

local function scanBlockedRemotes(root)
	if not guardActive or not root then
		return
	end
	for _, item in ipairs(root:GetDescendants()) do
		if (item:IsA("RemoteEvent") or item:IsA("RemoteFunction")) and isBlockedRemote(item) then
			hookBlockedRemote(item)
		end
	end
end

local function disableAntiCheatScripts(root)
	if not guardActive or not root then
		return
	end
	for _, item in ipairs(root:GetDescendants()) do
		if item:IsA("LocalScript") and matchesAny(item.Name, ANTI_CHEAT_SCRIPT_PATTERNS) then
			pcall(function()
				item.Disabled = true
			end)
		end
	end
end

local function protectClient()
	installKickGuard()
	local playerScripts = LocalPlayer:FindFirstChild("PlayerScripts")
		or LocalPlayer:WaitForChild("PlayerScripts", 5)
	local replicatedFirst = game:GetService("ReplicatedFirst")

	scanBlockedRemotes(ReplicatedStorage)
	disableAntiCheatScripts(playerScripts)
	disableAntiCheatScripts(PlayerGui)
	disableAntiCheatScripts(replicatedFirst)
	disableAntiCheatScripts(ReplicatedStorage)

	local function watch(root)
		if not root then
			return
		end
		table.insert(guardConnections, root.DescendantAdded:Connect(function(item)
			if not guardActive then
				return
			end
			if (item:IsA("RemoteEvent") or item:IsA("RemoteFunction")) and isBlockedRemote(item) then
				hookBlockedRemote(item)
			elseif item:IsA("LocalScript") and matchesAny(item.Name, ANTI_CHEAT_SCRIPT_PATTERNS) then
				pcall(function()
					item.Disabled = true
				end)
			end
		end))
	end

	watch(ReplicatedStorage)
	watch(playerScripts)
	watch(PlayerGui)
end

local env = (typeof(getgenv) == "function" and getgenv()) or _G
local previous = env.OJailHub
if previous then
	pcall(function()
		if type(previous) == "table" and type(previous.destroy) == "function" then
			previous.destroy()
		elseif typeof(previous) == "Instance" then
			previous:Destroy()
		end
	end)
end
env.OJailHub = nil

-- Se instala después de destruir la versión anterior para que su
-- cleanup no deshaga los hooks nuevos.
protectClient()

-- ============================================================
-- CONFIG
-- ============================================================

local DEFAULTS = {
	-- interface
	["ui.keybind"] = "RightShift",
	["ui.theme"] = "Violeta",
	["ui.notifications"] = true,
	["ui.transparency"] = 0.04,

	-- system
	["system.bypass"] = true,
	["system.speedCap"] = 34,

	-- auto dive
	["autoDive.enabled"] = false,
	["autoDive.reactionMin"] = 0.06,
	["autoDive.reactionMax"] = 0.22,
	["autoDive.diveMin"] = 0.00,
	["autoDive.diveMax"] = 0.08,
	["autoDive.goalCheck"] = true,
	["autoDive.autoJump"] = true,
	["autoDive.bounceCheck"] = true,
	["autoDive.range"] = 55,
	["autoDive.keybind"] = "Q",

	-- auto tackle
	["autoTackle.enabled"] = false,
	["autoTackle.range"] = 9,
	["autoTackle.angle"] = 70,
	["autoTackle.prediction"] = 0.15,
	["autoTackle.visual"] = true,

	-- auto dribble
	["autoDribble.enabled"] = false,
	["autoDribble.range"] = 4.5,
	["autoDribble.angle"] = 60,
	["autoDribble.interval"] = 0.6,

	-- auto shoot
	["autoShoot.enabled"] = false,
	["autoShoot.autoPower"] = true,
	["autoShoot.power"] = 0.75,
	["autoShoot.range"] = 5,
	["autoShoot.curve"] = 0,
	["autoShoot.animation"] = true,
	["autoShoot.side"] = "Auto",
	["autoShoot.keybind"] = "F",
	["autoShoot.cooldown"] = 0.9,

	-- auto pick gk
	["autoGk.enabled"] = false,
	["autoGk.offset"] = 3,
	["autoGk.autoSave"] = true,

	-- speed
	["speed.enabled"] = false,
	["speed.mode"] = "Bypass",
	["speed.value"] = 34,
	["speed.keybind"] = "",

	-- stamina
	["stamina.enabled"] = false,
	["stamina.speed"] = 23,

	-- boosters
	["tackleBoost.enabled"] = true,
	["tackleBoost.mult"] = 4,
	["diveBoost.enabled"] = true,
	["diveBoost.mult"] = 3,

	-- anti afk
	["antiAfk.enabled"] = false,
	["antiAfk.interval"] = 45,

	-- reach
	["reach.enabled"] = false,
	["reach.uniform"] = true,
	["reach.size"] = 3,
	["reach.sizeX"] = 3,
	["reach.sizeY"] = 3,
	["reach.sizeZ"] = 4,
	["reach.visual"] = true,
	["reach.assist"] = true,

	-- header reach
	["header.enabled"] = false,
	["header.sizeX"] = 3,
	["header.sizeY"] = 2.5,
	["header.sizeZ"] = 3,
	["header.visual"] = true,
	["header.assist"] = true,

	-- gk reach
	["gkReach.enabled"] = false,
	["gkReach.onlyGk"] = false,
	["gkReach.size"] = 8,
	["gkReach.visual"] = true,

	-- celebration bypass
	["celebration.enabled"] = false,
	["celebration.preset"] = "Dance 1",
	["celebration.custom"] = "",

	-- dribble bypass
	["dribble.enabled"] = false,
	["dribble.preset"] = "Elastico",
	["dribble.custom"] = "",

	-- jersey
	["jersey.enabled"] = false,
	["jersey.id"] = "",
	["jersey.color"] = "#8B5CF6",

	-- ping
	["ping.enabled"] = false,
	["ping.value"] = 120,
}

local CONFIG_FILE = "ojail_hub_v1.json"
local cfg = {}
for key, value in pairs(DEFAULTS) do
	cfg[key] = value
end

if type(isfile) == "function" and type(readfile) == "function" then
	local okFile, exists = pcall(isfile, CONFIG_FILE)
	if okFile and exists then
		local okRead, raw = pcall(readfile, CONFIG_FILE)
		if okRead and type(raw) == "string" and #raw > 0 then
			local okDecode, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if okDecode and type(data) == "table" then
				for key, value in pairs(data) do
					if DEFAULTS[key] ~= nil and type(value) == type(DEFAULTS[key]) then
						cfg[key] = value
					end
				end
			end
		end
	end
end

-- El bypass no es opt-in: si el jugador entra con flags acumulados
-- no hay tiempo para activar un toggle antes del primer snapshot.
cfg["system.bypass"] = true
cfg["system.speedCap"] = math.clamp(tonumber(cfg["system.speedCap"]) or 34, 24, 35)
cfg["speed.value"] = math.clamp(tonumber(cfg["speed.value"]) or 34, 16, 35)
cfg["stamina.speed"] = math.clamp(tonumber(cfg["stamina.speed"]) or 23, 16, 23)

local dirtyAt = 0
local function saveConfig()
	if type(writefile) == "function" then
		pcall(writefile, CONFIG_FILE, HttpService:JSONEncode(cfg))
	end
	dirtyAt = 0
end

local function markDirty()
	dirtyAt = os.clock()
end

local function setConfig(key, value)
	cfg[key] = value
	markDirty()
end

local function getConfig(key)
	return cfg[key]
end

-- ============================================================
-- THEME + UTILITIES
-- ============================================================

local THEMES = {
	Violeta = Color3.fromRGB(139, 92, 246),
	Cian = Color3.fromRGB(34, 211, 238),
	Lima = Color3.fromRGB(163, 230, 53),
	Rosa = Color3.fromRGB(244, 114, 182),
	Naranja = Color3.fromRGB(251, 146, 60),
}

local ACCENT = THEMES[cfg["ui.theme"]] or THEMES.Violeta

local C = {
	bg = Color3.fromRGB(10, 11, 15),
	panel = Color3.fromRGB(14, 16, 21),
	card = Color3.fromRGB(20, 22, 29),
	inset = Color3.fromRGB(27, 30, 39),
	stroke = Color3.fromRGB(39, 43, 56),
	text = Color3.fromRGB(235, 237, 244),
	dim = Color3.fromRGB(139, 144, 160),
	off = Color3.fromRGB(49, 53, 66),
	danger = Color3.fromRGB(248, 113, 113),
	green = Color3.fromRGB(110, 231, 150),
}

local accentBindings = {}
local function bindAccent(instance, property)
	table.insert(accentBindings, { instance = instance, property = property })
	instance[property] = ACCENT
end

local layoutCounters = setmetatable({}, { __mode = "k" })

local function new(className, props, parent)
	local instance = Instance.new(className)
	local properties = props or {}
	for key, value in pairs(properties) do
		instance[key] = value
	end
	local targetParent = parent or properties.Parent
	if targetParent then
		local layout = targetParent:FindFirstChildOfClass("UIListLayout")
		if layout and instance:IsA("GuiObject") and properties.LayoutOrder == nil then
			local order = (layoutCounters[targetParent] or 0) + 1
			layoutCounters[targetParent] = order
			instance.LayoutOrder = order
		end
		instance.Parent = targetParent
	end
	return instance
end

local function addCorner(parent, radius)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function addStroke(parent, color, transparency, thickness)
	new("UIStroke", {
		Color = color or C.stroke,
		Transparency = transparency or 0.2,
		Thickness = thickness or 1,
	}, parent)
end

local function tween(instance, time, props, style, direction)
	local info = TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local animation = TweenService:Create(instance, info, props)
	animation:Play()
	return animation
end

local function randomRange(a, b)
	if b < a then
		a, b = b, a
	end
	return a + math.random() * (b - a)
end

local function parseColor(text)
	text = tostring(text or ""):gsub("#", "")
	if #text == 3 then
		text = text:sub(1, 1):rep(2) .. text:sub(2, 2):rep(2) .. text:sub(3, 3):rep(2)
	end
	if #text ~= 6 or text:find("%X") then
		return nil
	end
	local r = tonumber(text:sub(1, 2), 16)
	local g = tonumber(text:sub(3, 4), 16)
	local b = tonumber(text:sub(5, 6), 16)
	if not r or not g or not b then
		return nil
	end
	return Color3.fromRGB(r, g, b)
end

-- ============================================================
-- UI SHELL
-- ============================================================

local gui = new("ScreenGui", {
	Name = "OJailHub",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 99999,
	Parent = PlayerGui,
})

local connections = {}

local window = new("Frame", {
	Name = "Window",
	Size = UDim2.fromOffset(620, 446),
	Position = UDim2.new(0.5, -310, 0.5, -223),
	BackgroundColor3 = C.bg,
	BackgroundTransparency = cfg["ui.transparency"],
	BorderSizePixel = 0,
	Parent = gui,
})
addCorner(window, 14)
addStroke(window, C.stroke, 0.05)

local uiScale = new("UIScale", { Name = "Scale" }, window)

local topLine = new("Frame", {
	Size = UDim2.new(1, 0, 0, 2),
	BackgroundColor3 = ACCENT,
	BorderSizePixel = 0,
	Parent = window,
})
addCorner(topLine, 2)
bindAccent(topLine, "BackgroundColor3")

local sidebar = new("Frame", {
	Size = UDim2.new(0, 150, 1, 0),
	BackgroundColor3 = C.panel,
	BorderSizePixel = 0,
	Parent = window,
})
addCorner(sidebar, 14)

local logoBox = new("Frame", {
	Position = UDim2.fromOffset(14, 16),
	Size = UDim2.fromOffset(34, 34),
	BackgroundColor3 = ACCENT,
	BackgroundTransparency = 0.82,
	BorderSizePixel = 0,
	Parent = sidebar,
})
addCorner(logoBox, 9)
local logoStroke = new("UIStroke", { Color = ACCENT, Transparency = 0.25, Thickness = 1 }, logoBox)
bindAccent(logoStroke, "Color")

local logoText = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 14,
	TextColor3 = ACCENT,
	Text = "OJ",
	Parent = logoBox,
})
bindAccent(logoText, "TextColor3")

new("TextLabel", {
	Position = UDim2.fromOffset(56, 14),
	Size = UDim2.new(1, -64, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "OJail",
	Parent = sidebar,
})

new("TextLabel", {
	Position = UDim2.fromOffset(56, 31),
	Size = UDim2.new(1, -64, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "street soccer",
	Parent = sidebar,
})

local tabHost = new("Frame", {
	Position = UDim2.fromOffset(8, 68),
	Size = UDim2.new(1, -16, 1, -128),
	BackgroundTransparency = 1,
	Parent = sidebar,
})
new("UIListLayout", {
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = tabHost,
})

local sidebarFoot = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.new(1, -20, 0, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = C.dim,
	TextWrapped = true,
	Text = "19 módulos\nkeyless · móvil",
	Parent = sidebar,
})

local main = new("Frame", {
	Position = UDim2.fromOffset(150, 0),
	Size = UDim2.new(1, -150, 1, 0),
	BackgroundTransparency = 1,
	Parent = window,
})

local topbar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 54),
	BackgroundTransparency = 1,
	Parent = main,
})

local pageTitle = new("TextLabel", {
	Position = UDim2.fromOffset(16, 11),
	Size = UDim2.new(1, -110, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = C.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Combate",
	Parent = topbar,
})

local pageSub = new("TextLabel", {
	Position = UDim2.fromOffset(16, 31),
	Size = UDim2.new(1, -110, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "automatizacion de juego",
	Parent = topbar,
})

local statusDot = new("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -64, 0.5, 0),
	Size = UDim2.fromOffset(5, 5),
	BackgroundColor3 = C.green,
	BorderSizePixel = 0,
	Parent = topbar,
})
addCorner(statusDot, 3)

local statusLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -76, 0.5, 0),
	Size = UDim2.fromOffset(40, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 9,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "activo",
	Parent = topbar,
})

local closeBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.fromOffset(22, 22),
	BackgroundColor3 = C.inset,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = C.dim,
	Text = "X",
	Parent = topbar,
})
addCorner(closeBtn, 6)

local minBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -40, 0.5, 0),
	Size = UDim2.fromOffset(22, 22),
	BackgroundColor3 = C.inset,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = C.dim,
	Text = "-",
	Parent = topbar,
})
addCorner(minBtn, 6)

local divider = new("Frame", {
	Position = UDim2.new(0, 16, 0, 53),
	Size = UDim2.new(1, -32, 0, 1),
	BackgroundColor3 = C.stroke,
	BorderSizePixel = 0,
	Parent = main,
})

local pagesHost = new("Frame", {
	Position = UDim2.fromOffset(0, 54),
	Size = UDim2.new(1, 0, 1, -82),
	BackgroundTransparency = 1,
	Parent = main,
})

local footer = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundTransparency = 1,
	Parent = main,
})

local footerHint = new("TextLabel", {
	Position = UDim2.fromOffset(16, 5),
	Size = UDim2.new(1, -120, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "RightShift · mostrar u ocultar",
	Parent = footer,
})

new("TextLabel", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 5),
	Size = UDim2.fromOffset(100, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 9,
	TextColor3 = C.dim,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "v1.0 · ojail",
	Parent = footer,
})

-- notifications
local notifGui = new("ScreenGui", {
	Name = "OJailNotifications",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100000,
	Parent = PlayerGui,
})

local notifHost = new("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 0, 18),
	Size = UDim2.fromOffset(280, 220),
	BackgroundTransparency = 1,
	Parent = notifGui,
})
new("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Parent = notifHost,
})

local notifOrder = 0
local function notify(text, tone)
	if cfg["ui.notifications"] == false and tone ~= "danger" then
		return
	end
	notifOrder += 1
	local color = C.stroke
	if tone == "on" then
		color = ACCENT
	elseif tone == "danger" then
		color = C.danger
	elseif tone == "off" then
		color = C.off
	end
	local toast = new("Frame", {
		Size = UDim2.fromOffset(250, 36),
		BackgroundColor3 = C.card,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		LayoutOrder = notifOrder,
		Parent = notifHost,
	})
	addCorner(toast, 8)
	addStroke(toast, color, 0.25)
	local bar = new("Frame", {
		Size = UDim2.new(0, 3, 1, -12),
		Position = UDim2.fromOffset(5, 6),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Parent = toast,
	})
	addCorner(bar, 2)
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(15, 0),
		Size = UDim2.new(1, -22, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = tostring(text),
		Parent = toast,
	})
	task.delay(3, function()
		if not toast.Parent then
			return
		end
		tween(toast, 0.25, { BackgroundTransparency = 1 })
		tween(label, 0.25, { TextTransparency = 1 })
		tween(bar, 0.25, { BackgroundTransparency = 1 })
		task.wait(0.3)
		toast:Destroy()
	end)
end

-- mobile toggle button
local mobileBtn = new("TextButton", {
	Name = "MobileToggle",
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.fromOffset(16, 90),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = C.card,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBlack,
	TextSize = 13,
	TextColor3 = ACCENT,
	Text = "OJ",
	Visible = UserInputService.TouchEnabled,
	Parent = gui,
})
addCorner(mobileBtn, 12)
local mobileStroke = new("UIStroke", { Color = ACCENT, Transparency = 0.3, Thickness = 1 }, mobileBtn)
bindAccent(mobileStroke, "Color")
bindAccent(mobileBtn, "TextColor3")

-- responsive scale
local function updateScale()
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local factor = math.min(viewport.X / 680, viewport.Y / 500)
	uiScale.Scale = math.clamp(factor, 0.6, 1)
end
updateScale()
if workspace.CurrentCamera then
	table.insert(connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
end

-- ============================================================
-- UI PRIMITIVES
-- ============================================================

local UI = {
	refreshers = {},
	tabs = {},
	pages = {},
	activeTab = nil,
	listening = 0,
	sliderDrag = nil,
}

local function addRefresh(fn)
	table.insert(UI.refreshers, fn)
end

local function refreshUI()
	for _, fn in ipairs(UI.refreshers) do
		local ok, err = pcall(fn)
		if not ok then
			warn("[OJail UI]", tostring(err))
		end
	end
end

local function applyMovingTheme()
	ACCENT = THEMES[cfg["ui.theme"]] or THEMES.Violeta
	for _, binding in ipairs(accentBindings) do
		pcall(function()
			binding.instance[binding.property] = ACCENT
		end)
	end
	window.BackgroundTransparency = cfg["ui.transparency"]
	refreshUI()
end

local function makeSwitch(parent)
	local switch = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(34, 18),
		BackgroundColor3 = C.off,
		BorderSizePixel = 0,
		Parent = parent,
	})
	addCorner(switch, 9)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(245, 246, 250),
		BorderSizePixel = 0,
		Parent = switch,
	})
	addCorner(knob, 7)
	local function set(on)
		switch.BackgroundColor3 = on and ACCENT or C.off
		knob.Position = on and UDim2.new(1, -16, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
	end
	return switch, knob, set
end

local function addTab(id, title, subtitle)
	if UI.pages[id] then
		return UI.pages[id]
	end
	local button = new("Frame", {
		Name = "Tab_" .. id,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = #UI.tabs + 1,
		Parent = tabHost,
	})
	addCorner(button, 8)
	local bar = new("Frame", {
		Size = UDim2.new(0, 3, 0, 16),
		Position = UDim2.new(0, 0, 0.5, -8),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		Visible = false,
		Parent = button,
	})
	addCorner(bar, 2)
	local dot = new("Frame", {
		Position = UDim2.fromOffset(14, 15),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = C.off,
		BorderSizePixel = 0,
		Parent = button,
	})
	addCorner(dot, 2)
	local label = new("TextLabel", {
		Position = UDim2.fromOffset(26, 0),
		Size = UDim2.new(1, -32, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = C.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		Parent = button,
	})
	local hit = new("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Parent = button,
	})
	local entry = { id = id, title = title, subtitle = subtitle, button = button, bar = bar, dot = dot, label = label }
	table.insert(UI.tabs, entry)

	local page = new("ScrollingFrame", {
		Name = "Page_" .. id,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.off,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
		Visible = false,
		Parent = pagesHost,
	})
	new("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = page,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 18),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		Parent = page,
	})
	UI.pages[id] = page

	hit.MouseButton1Click:Connect(function()
		UI.selectTab(id)
	end)
	return page
end

function UI.selectTab(id)
	UI.activeTab = id
	for _, entry in ipairs(UI.tabs) do
		local active = entry.id == id
		entry.button.BackgroundColor3 = C.card
		entry.button.BackgroundTransparency = active and 0 or 1
		entry.bar.Visible = active
		entry.dot.BackgroundColor3 = active and ACCENT or C.off
		entry.label.TextColor3 = active and C.text or C.dim
		entry.label.Font = active and Enum.Font.GothamBold or Enum.Font.GothamMedium
		if UI.pages[entry.id] then
			UI.pages[entry.id].Visible = active
		end
		if active then
			pageTitle.Text = entry.title
			pageSub.Text = entry.subtitle
		end
	end
end

local function makeCard(page, title, description, toggleKey, onToggle)
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.card,
		BorderSizePixel = 0,
		Parent = page,
	})
	addCorner(card, 10)
	addStroke(card, C.stroke, 0.35)
	new("UIListLayout", {
		Padding = UDim.new(0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = card,
	})

	local header = new("Frame", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundTransparency = 1,
		Parent = card,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(12, 7),
		Size = UDim2.new(1, -66, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 12.5,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		Parent = header,
	})
	if description then
		new("TextLabel", {
			Position = UDim2.fromOffset(12, 23),
			Size = UDim2.new(1, -66, 0, 17),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			TextSize = 9.5,
			TextColor3 = C.dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = description,
			Parent = header,
		})
	end

	if toggleKey then
		local switch, _, setSwitch = makeSwitch(header)
		switch.AnchorPoint = Vector2.new(1, 0.5)
		switch.Position = UDim2.new(1, -12, 0.5, 0)
		addRefresh(function()
			setSwitch(cfg[toggleKey] == true)
		end)
		setSwitch(cfg[toggleKey] == true)
		local hit = new("TextButton", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Text = "",
			Parent = header,
		})
		hit.MouseButton1Click:Connect(function()
			local value = not (cfg[toggleKey] == true)
			setConfig(toggleKey, value)
			if onToggle then
				onToggle(value)
			end
			refreshUI()
			markDirty()
		end)
	end

	local body = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = card,
	})
	new("UIListLayout", {
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = body,
	})
	new("UIPadding", {
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		Parent = body,
	})
	return card, body
end

-- ============================================================
-- UI CONTROLS
-- ============================================================

local function makeToggle(parent, key, labelText, onChange)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -58, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10.5,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
		Parent = row,
	})
	local _, _, setSwitch = makeSwitch(row)
	addRefresh(function()
		setSwitch(cfg[key] == true)
	end)
	setSwitch(cfg[key] == true)
	local hit = new("TextButton", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Parent = row,
	})
	hit.MouseButton1Click:Connect(function()
		local value = not (cfg[key] == true)
		setConfig(key, value)
		if onChange then
			onChange(value)
		end
		refreshUI()
		markDirty()
	end)
	return row
end

local function makeSlider(parent, key, labelText, minValue, maxValue, step, formatter, onChange)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -92, 0, 17),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10.5,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
		Parent = row,
	})
	local valueLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, 0),
		Size = UDim2.fromOffset(88, 17),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = ACCENT,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = row,
	})
	bindAccent(valueLabel, "TextColor3")

	local track = new("Frame", {
		Position = UDim2.new(0, 2, 0, 32),
		Size = UDim2.new(1, -4, 0, 4),
		BackgroundColor3 = C.inset,
		BorderSizePixel = 0,
		Parent = row,
	})
	addCorner(track, 2)
	local fill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = ACCENT,
		BorderSizePixel = 0,
		Parent = track,
	})
	addCorner(fill, 2)
	bindAccent(fill, "BackgroundColor3")
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(10, 10),
		BackgroundColor3 = Color3.fromRGB(250, 250, 255),
		BorderSizePixel = 0,
		Parent = track,
	})
	addCorner(knob, 5)

	local hitArea = new("TextButton", {
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		Parent = row,
	})

	local function currentValue()
		local value = tonumber(cfg[key])
		if not value then
			return minValue
		end
		return math.clamp(value, minValue, maxValue)
	end

	local function render()
		local value = currentValue()
		local span = maxValue - minValue
		local ratio = span > 0 and (value - minValue) / span or 0
		ratio = math.clamp(ratio, 0, 1)
		fill.Size = UDim2.fromScale(ratio, 1)
		knob.Position = UDim2.fromScale(ratio, 0.5)
		valueLabel.Text = formatter and formatter(value) or string.format("%.2f", value)
	end

	local function setFromPosition(position)
		local width = math.max(track.AbsoluteSize.X, 1)
		local ratio = math.clamp((position.X - track.AbsolutePosition.X) / width, 0, 1)
		local raw = minValue + (maxValue - minValue) * ratio
		local snapped = math.floor(raw / step + 0.5) * step
		snapped = math.clamp(snapped, minValue, maxValue)
		snapped = math.floor(snapped * 1000 + 0.5) / 1000
		setConfig(key, snapped)
		if onChange then
			onChange(snapped)
		end
		render()
	end

	hitArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			UI.sliderDrag = {
				update = setFromPosition,
				finish = function()
					UI.sliderDrag = nil
					markDirty()
				end,
			}
			setFromPosition(input.Position)
		end
	end)

	addRefresh(render)
	render()
	return row
end

local function makeKeybind(parent, key, labelText, onChange)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -110, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10.5,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
		Parent = row,
	})
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(98, 22),
		BackgroundColor3 = C.inset,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = C.text,
		Text = "Ninguna",
		Parent = row,
	})
	addCorner(button, 6)
	local listening = false
	local token = 0
	local function render()
		if listening then
			return
		end
		local value = cfg[key]
		button.Text = (type(value) == "string" and value ~= "") and value or "Ninguna"
	end
	addRefresh(render)
	render()

	local function stopListening(bind)
		if not listening then
			return
		end
		listening = false
		UI.listening = math.max(0, UI.listening - 1)
		token += 1
		render()
	end

	button.MouseButton1Click:Connect(function()
		if listening or UI.listening > 0 then
			return
		end
		listening = true
		token += 1
		local myToken = token
		UI.listening += 1
		button.Text = "Presiona..."
		local connection
		connection = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape then
				connection:Disconnect()
				stopListening()
				return
			end
			local name = input.KeyCode.Name
			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
				name = ""
			end
			connection:Disconnect()
			setConfig(key, name)
			if onChange then
				onChange(name)
			end
			stopListening(true)
			markDirty()
		end)
		task.delay(6, function()
			if myToken == token and listening then
				connection:Disconnect()
				stopListening()
			end
		end)
	end)
	return row
end

local function makeDropdown(parent, key, labelText, options, onChange)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -160, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10.5,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
		Parent = row,
	})
	local button = new("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(148, 22),
		BackgroundColor3 = C.inset,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 9.5,
		TextColor3 = C.text,
		Text = "",
		Parent = row,
	})
	addCorner(button, 6)
	local function render()
		button.Text = tostring(cfg[key] or options[1]) .. "  ›"
	end
	addRefresh(render)
	render()
	button.MouseButton1Click:Connect(function()
		local current = table.find(options, cfg[key]) or 1
		local nextValue = options[(current % #options) + 1]
		setConfig(key, nextValue)
		if onChange then
			onChange(nextValue)
		end
		refreshUI()
		markDirty()
	end)
	return row
end

local function makeTextbox(parent, key, labelText, placeholder, onApply)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(0, 92, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10.5,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = labelText,
		Parent = row,
	})
	local box = new("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.new(1, -100, 0, 24),
		BackgroundColor3 = C.inset,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = C.text,
		PlaceholderColor3 = C.dim,
		PlaceholderText = placeholder or "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = row,
	})
	addCorner(box, 6)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, box)
	box.FocusLost:Connect(function()
		local value = box.Text:gsub("^%s+", ""):gsub("%s+$", "")
		setConfig(key, value)
		box.Text = value
		markDirty()
		if onApply then
			onApply(value)
		end
	end)
	addRefresh(function()
		if not box:IsFocused() then
			box.Text = tostring(cfg[key] or "")
		end
	end)
	box.Text = tostring(cfg[key] or "")
	return row
end

local function makeButton(parent, text, tone, callback)
	local bg = C.inset
	local fg = C.text
	if tone == "accent" then
		fg = ACCENT
	elseif tone == "danger" then
		fg = C.danger
	elseif tone == "dim" then
		fg = C.dim
	elseif tone == "green" then
		fg = C.green
	end
	local button = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = bg,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = fg,
		Text = text,
		Parent = parent,
	})
	addCorner(button, 7)
	if tone == "accent" then
		bindAccent(button, "TextColor3")
	end
	button.MouseButton1Click:Connect(function()
		pcall(callback)
	end)
	button.MouseEnter:Connect(function()
		tween(button, 0.1, { BackgroundColor3 = C.card })
	end)
	button.MouseLeave:Connect(function()
		tween(button, 0.1, { BackgroundColor3 = bg })
	end)
	return button
end

local function makeButtonPair(parent, leftText, leftTone, leftCallback, rightText, rightTone, rightCallback)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local left = makeButton(row, leftText, leftTone, leftCallback)
	left.Size = UDim2.new(0.5, -3, 1, 0)
	local right = makeButton(row, rightText, rightTone, rightCallback)
	right.Size = UDim2.new(0.5, -3, 1, 0)
	right.Position = UDim2.new(0.5, 3, 0, 0)
	return row
end

-- ============================================================
-- GAME BRIDGE
-- ============================================================

local Runtime = {
	charId = 0,
	spawnPos = nil,
	ballStart = nil,
	burst = nil,
	remoteLast = {},
	constraint = nil,
	attachment = nil,
	constraintRoot = nil,
	sensorSignature = "",
	sensors = {},
	highlight = nil,
	ring = nil,
	jerseyShirt = nil,
	jerseyColors = nil,
	emoteTrack = nil,
	emoteAnim = nil,
	pingGui = nil,
	pingPushed = nil,
	pingAt = 0,
	lastSprint = nil,
	diveScheduled = nil,
	diveLast = 0,
	diveLastBounce = 0,
	tackleLast = 0,
	dribbleLast = 0,
	shootLast = 0,
	gkLastMove = 0,
	gkClaimed = false,
	afkAt = 0,
	ballYPrevious = 0,
	lastPingValue = nil,
	active = true,
	baseWalkSpeed = nil,
	lastKick = 0,
}

local function getCharacter()
	local character = LocalPlayer.Character
	if not character or not character.Parent then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

-- ============================================================
-- MOVEMENT GOVERNOR
-- Server AntiCheat.lua samples root position every 0.4 s and flags
-- anything above 23 * 1.5 + 3 = 37.5 studs/s. The client anti-cheat
-- kicks at AssemblyLinearVelocity > 24. CFrame movement keeps that
-- velocity at walking speed; this governor keeps the position window
-- under 13.6 studs (34.0 studs/s) and corrects external spikes.
-- ============================================================

local Governor = {
	window = 0.4,
	maxDistance = 13.6,
	maxWalkSpeed = 23,
	maxVelocity = 23,
	maxVertical = 88,
	maxAirTime = 7.5,
	riskSeconds = 10,
	riskDistance = 6.4,
	maxCorrection = 6,
	samples = {},
	riskUntil = 0,
	airSince = nil,
	lastPosition = nil,
}

local function governorReset()
	table.clear(Governor.samples)
	Governor.airSince = nil
	Governor.lastPosition = nil
end

local function governorUsed(now, position)
	local samples = Governor.samples
	table.insert(samples, { t = now, p = position })
	while #samples > 1 and now - samples[1].t > Governor.window do
		table.remove(samples, 1)
	end
	return flat(position - samples[1].p).Magnitude
end

-- Burst modules ask this before applying an impulse. Running at 34
-- still leaves room for a short burst because the oldest part of the
-- window ages out while the burst plays.
local function governorBudget(duration)
	if not cfg["system.bypass"] then
		return nil
	end
	local _, _, root = getCharacter()
	if not root then
		return nil
	end
	if #Governor.samples == 0 then
		return Governor.maxDistance
	end
	local now = os.clock()
	local hold = Governor.window - math.clamp(duration or 0, 0, Governor.window)
	local cutoff = now - hold
	local reference = Governor.samples[1]
	for _, sample in ipairs(Governor.samples) do
		if sample.t <= cutoff then
			reference = sample
		else
			break
		end
	end
	local preBurst = flat(root.Position - reference.p).Magnitude
	return math.max(Governor.maxDistance - preBurst, 0)
end

-- Clamp temprano: si el anti-cheat cliente corre en RenderStepped,
-- no debe ver una velocidad escrita por otro script en el frame anterior.
if RunService.RenderStepped then
	table.insert(connections, RunService.RenderStepped:Connect(function()
		if not guardActive then
			return
		end
		local _, humanoid, root = getCharacter()
		if not root then
			return
		end
		if humanoid.WalkSpeed > Governor.maxWalkSpeed then
			humanoid.WalkSpeed = Governor.maxWalkSpeed
		end
		local velocity = root.AssemblyLinearVelocity
		local horizontal = flat(velocity)
		if horizontal.Magnitude > Governor.maxVelocity then
			horizontal = horizontal.Unit * Governor.maxVelocity
			root.AssemblyLinearVelocity = Vector3.new(horizontal.X, velocity.Y, horizontal.Z)
		end
	end))
end

local function parseGoalBounds(instance)
	local minimum = Vector3.new(math.huge, math.huge, math.huge)
	local maximum = Vector3.new(-math.huge, -math.huge, -math.huge)
	local found = false
	for _, item in ipairs(instance:GetDescendants()) do
		if item:IsA("BasePart") then
			local half = item.Size / 2
			local position = item.Position
			minimum = Vector3.new(
				math.min(minimum.X, position.X - half.X),
				math.min(minimum.Y, position.Y - half.Y),
				math.min(minimum.Z, position.Z - half.Z)
			)
			maximum = Vector3.new(
				math.max(maximum.X, position.X + half.X),
				math.max(maximum.Y, position.Y + half.Y),
				math.max(maximum.Z, position.Z + half.Z)
			)
			found = true
		end
	end
	if not found then
		return nil
	end
	return {
		center = (minimum + maximum) / 2,
		size = maximum - minimum,
	}
end

local goalsCache = nil
local goalScanAt = 0
local function scanGoals()
	local candidates = {}
	for _, item in ipairs(Workspace:GetDescendants()) do
		if (item:IsA("Model") or item:IsA("Folder")) and item.Name:lower():find("goal", 1, true) then
			local bounds = parseGoalBounds(item)
			if bounds and math.max(bounds.size.X, bounds.size.Z) < 45 and bounds.size.Y >= 2 then
				local duplicate = false
				for _, existing in ipairs(candidates) do
					if (existing.center - bounds.center).Magnitude < 8 then
						duplicate = true
						break
					end
				end
				if not duplicate then
					table.insert(candidates, bounds)
				end
			end
		end
	end

	if #candidates >= 2 then
		local bestA, bestB, bestDistance = nil, nil, -1
		for index = 1, #candidates do
			for other = index + 1, #candidates do
				local distance = (candidates[index].center - candidates[other].center).Magnitude
				if distance > bestDistance then
					bestDistance = distance
					bestA = candidates[index]
					bestB = candidates[other]
				end
			end
		end
		if bestA and bestB and bestDistance > 25 then
			local axisX = math.abs(bestA.center.X - bestB.center.X) >= math.abs(bestA.center.Z - bestB.center.Z)
			local negative, positive
			if axisX then
				negative = bestA.center.X <= bestB.center.X and bestA or bestB
				positive = bestA.center.X <= bestB.center.X and bestB or bestA
			else
				negative = bestA.center.Z <= bestB.center.Z and bestA or bestB
				positive = bestA.center.Z <= bestB.center.Z and bestB or bestA
			end
			return { negative = negative, positive = positive, axis = axisX and "X" or "Z" }
		end
	end

	if #candidates == 1 then
		local only = candidates[1]
		local mirror = {
			center = Vector3.new(-only.center.X, only.center.Y, only.center.Z),
			size = only.size,
		}
		if only.center.X >= 0 then
			return { negative = mirror, positive = only, axis = "X" }
		end
		return { negative = only, positive = mirror, axis = "X" }
	end

	local origin = Runtime.ballStart or Vector3.new(0, 0, 0)
	local size = Vector3.new(7, 8, 17)
	local negative = {
		center = origin + Vector3.new(-62, size.Y / 2, 0),
		size = size,
	}
	local positive = {
		center = origin + Vector3.new(62, size.Y / 2, 0),
		size = size,
	}
	return { negative = negative, positive = positive, axis = "X", synthetic = true }
end

local function getGoals()
	if goalsCache then
		if not goalsCache.synthetic then
			return goalsCache
		end
		if os.clock() - goalScanAt < 5 then
			return goalsCache
		end
		goalsCache = nil
	end
	if os.clock() - goalScanAt < 2 then
		return nil
	end
	goalScanAt = os.clock()
	goalsCache = scanGoals()
	return goalsCache
end

local function goalDistance(goal, position)
	return (flat(goal.center) - flat(position)).Magnitude
end

local function getAttackGoal()
	local goals = getGoals()
	if not goals then
		return nil
	end
	local side = cfg["autoShoot.side"]
	if side == "Izquierda" then
		return goals.negative
	elseif side == "Derecha" then
		return goals.positive
	end
	local spawn = Runtime.spawnPos
	if not spawn then
		local _, _, root = getCharacter()
		spawn = root and root.Position or Vector3.new(0, 0, 0)
	end
	local negativeDistance = goalDistance(goals.negative, spawn)
	local positiveDistance = goalDistance(goals.positive, spawn)
	if negativeDistance > positiveDistance then
		return goals.negative
	end
	return goals.positive
end

local function getOwnGoal()
	local goals = getGoals()
	if not goals then
		return nil
	end
	local attack = getAttackGoal()
	if not attack then
		return nil
	end
	return attack == goals.negative and goals.positive or goals.negative
end

-- ball
local ballRef = nil
local ballScanAt = 0
local function findBall(force)
	if ballRef and ballRef.Parent then
		if not Runtime.ballStart then
			Runtime.ballStart = ballRef.Position
		end
		return ballRef
	end
	ballRef = nil

	local court = Workspace:FindFirstChild("StreetCourt")
	if court then
		local direct = court:FindFirstChild("StreetBall")
		if direct and direct:IsA("BasePart") then
			ballRef = direct
			Runtime.ballStart = Runtime.ballStart or direct.Position
			return direct
		end
	end

	for _, name in ipairs({ "StreetBall", "SoccerBall", "Football", "MatchBall", "Ball" }) do
		local found = Workspace:FindFirstChild(name, true)
		if found and found:IsA("BasePart") then
			ballRef = found
			Runtime.ballStart = Runtime.ballStart or found.Position
			return found
		end
	end

	if not force and os.clock() - ballScanAt < 1.5 then
		return nil
	end
	ballScanAt = os.clock()

	local _, _, root = getCharacter()
	local origin = root and root.Position or Vector3.new(0, 0, 0)
	local best, bestDistance = nil, 400
	for _, item in ipairs(Workspace:GetDescendants()) do
		if item:IsA("BasePart") then
			local parentModel = item:FindFirstAncestorOfClass("Model")
			local characterOwner = parentModel and Players:GetPlayerFromCharacter(parentModel)
			if not characterOwner then
				local lower = item.Name:lower()
				if (lower:find("ball", 1, true) or item:GetAttribute("IsBall") == true) and item.Transparency < 0.95 then
					local distance = (item.Position - origin).Magnitude
					if distance < bestDistance then
						bestDistance = distance
						best = item
					end
				end
			end
		end
	end
	if best then
		ballRef = best
		Runtime.ballStart = Runtime.ballStart or best.Position
	end
	return best
end

-- remotes
local remotesCache = {}
local remoteScanAt = 0
local function scanRemotes()
	if #remotesCache > 0 and os.clock() - remoteScanAt < 2.5 then
		return remotesCache
	end
	remoteScanAt = os.clock()
	remotesCache = {}
	for _, item in ipairs(ReplicatedStorage:GetDescendants()) do
		if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") then
			table.insert(remotesCache, item)
		end
	end
	return remotesCache
end

local function findRemote(keywords, exact)
	local best, bestScore = nil, 0
	for _, remote in ipairs(scanRemotes()) do
		local name = remote.Name:lower()
		local score = 0
		if exact and name == exact:lower() then
			score += 30
		end
		for _, keyword in ipairs(keywords or {}) do
			if name:find(keyword, 1, true) then
				score += (name == keyword) and 12 or 5
			end
		end
		if name:find("report", 1, true) or name:find("admin", 1, true) or name:find("log", 1, true)
			or name:find("config", 1, true) or name:find("setting", 1, true) then
			score = 0
		end
		if score > bestScore then
			bestScore = score
			best = remote
		end
	end
	return best, bestScore
end

local function fireRemote(remote, ...)
	if not remote then
		return false
	end
	local arguments = table.pack(...)
	if remote:IsA("RemoteEvent") then
		return pcall(function()
			remote:FireServer(table.unpack(arguments, 1, arguments.n))
		end)
	elseif remote:IsA("RemoteFunction") then
		task.spawn(function()
			pcall(function()
				remote:InvokeServer(table.unpack(arguments, 1, arguments.n))
			end)
		end)
		return true
	end
	return false
end

local function fireByKeywords(keywords, ...)
	local remote = findRemote(keywords, nil)
	if not remote then
		return false
	end
	return fireRemote(remote, ...)
end

-- Límite de remotes: el servidor marca flood a 5/s en Shoot y 12/s
-- en Sprint. El hook se aplica a los remotes reales de BallRemotes.
local REMOTE_LIMITS = {
	Shoot = 0.21,
	Sprint = 0.09,
}

local function installRemoteLimit(remote, interval)
	if not guardActive or not remote then
		return
	end
	if type(hookfunction) ~= "function" or type(restorefunction) ~= "function" then
		return
	end
	local original
	local ok = pcall(function()
		original = hookfunction(remote.FireServer, function(self, ...)
			if not guardActive then
				return original(self, ...)
			end
			local now = os.clock()
			local last = Runtime.remoteLast[self] or 0
			if last > 0 and now - last < interval then
				return
			end
			Runtime.remoteLast[self] = now
			return original(self, ...)
		end)
	end)
	if ok and original then
		table.insert(guardHooks, function()
			pcall(restorefunction, original)
		end)
	end
end

local function installRemoteSet(folder)
	if not folder then
		return
	end
	installRemoteLimit(folder:FindFirstChild("Shoot"), REMOTE_LIMITS.Shoot)
	installRemoteLimit(folder:FindFirstChild("Sprint"), REMOTE_LIMITS.Sprint)
end

do
	local folder = ReplicatedStorage:FindFirstChild("BallRemotes")
	if folder then
		installRemoteSet(folder)
	else
		task.spawn(function()
			local waited = ReplicatedStorage:WaitForChild("BallRemotes", 15)
			if guardActive and waited then
				installRemoteSet(waited)
			end
		end)
	end
end

local function getShootRemote()
	return findRemote({ "shoot", "kick", "shot", "power" }, "shoot")
end

local lastShotAt = 0
local function fireShoot(power, direction, curve)
	local now = os.clock()
	if lastShotAt > 0 and now - lastShotAt < 0.22 then
		return false
	end
	local remote = getShootRemote()
	if not remote then
		return false
	end
	lastShotAt = now
	Runtime.lastKick = now
	return fireRemote(remote, power, direction, curve)
end

local function setSprint(on)
	if Runtime.lastSprint == on then
		return
	end
	Runtime.lastSprint = on
	local remote = findRemote({ "sprint", "stamina" }, "sprint")
	if remote then
		fireRemote(remote, on)
	end
end

local function burst(direction, speed, duration, lift)
	local _, humanoid, root = getCharacter()
	if not root or not humanoid then
		return
	end
	local horizontal = flat(direction)
	if horizontal.Magnitude < 0.01 then
		return
	end
	horizontal = horizontal.Unit
	duration = math.clamp(duration or 0.12, 0.05, 0.25)

	local maximum = 1e9
	if cfg["system.bypass"] then
		maximum = (tonumber(cfg["system.speedCap"]) or 34) * 0.4 / duration * 0.85
	end
	local actual = math.clamp(speed, 0, maximum)
	if cfg["system.bypass"] then
		local budget = governorBudget(duration)
		if budget then
			actual = math.min(actual, budget / duration)
		end
	end
	actual = math.max(actual, 0)

	-- El impulso horizontal va por CFrame: no toca AssemblyLinearVelocity.
	Runtime.burst = {
		expires = os.clock() + duration,
		speed = actual,
		dir = horizontal,
	}

	-- El salto sí necesita velocidad vertical; el anti-cheat cliente
	-- solo mide la horizontal.
	if lift and lift > 0 then
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(
			velocity.X,
			math.max(velocity.Y, lift),
			velocity.Z
		)
	end

	if Runtime.constraint and Runtime.constraintRoot == root then
		Runtime.constraint.MaxAxesForce = Vector3.zero
		Runtime.constraint.VectorVelocity = Vector3.zero
	end
end

local function playKeywordAnimation(keywords, duration)
	local character, humanoid = getCharacter()
	if not character or not humanoid then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local source = nil
	for _, item in ipairs(character:GetDescendants()) do
		if item:IsA("Animation") then
			local name = item.Name:lower()
			for _, keyword in ipairs(keywords) do
				if name:find(keyword, 1, true) then
					source = item
					break
				end
			end
		end
		if source then
			break
		end
	end
	if not source then
		return
	end
	local animation = Instance.new("Animation")
	animation.Name = "OJailTempAnimation"
	animation.AnimationId = source.AnimationId
	local track = animator:LoadAnimation(animation)
	track:Play(0.08)
	task.delay(duration or 1, function()
		pcall(function()
			track:Stop(0.1)
		end)
		animation:Destroy()
	end)
end

-- sensors
local function isGoalkeeper()
	local function keyword(value)
		local text = tostring(value or ""):lower()
		return text:find("gk", 1, true) or text:find("keeper", 1, true) or text:find("goalkeeper", 1, true)
	end
	for attribute, value in pairs(LocalPlayer:GetAttributes()) do
		if keyword(attribute) and value ~= false and value ~= nil then
			return true
		end
	end
	local character = LocalPlayer.Character
	if character then
		for attribute, value in pairs(character:GetAttributes()) do
			if keyword(attribute) and value ~= false and value ~= nil then
				return true
			end
		end
	end
	local team = LocalPlayer.Team
	if team and keyword(team.Name) then
		return true
	end
	return false
end

local function clearSensors()
	for _, part in pairs(Runtime.sensors) do
		pcall(function()
			part:Destroy()
		end)
	end
	Runtime.sensors = {}
	Runtime.sensorSignature = ""
end

local function makeSensor(spec)
	local character = LocalPlayer.Character
	if not character or not spec.target or not spec.target.Parent then
		return
	end
	local part = new("Part", {
		Name = "OJail_" .. spec.name,
		Size = spec.size,
		CanCollide = false,
		CanTouch = true,
		CanQuery = false,
		Massless = true,
		Anchored = false,
		Color = ACCENT,
		Material = Enum.Material.ForceField,
		Transparency = spec.visual and 0.62 or 1,
	})
	part.CFrame = spec.target.CFrame * CFrame.new(spec.offset)
	new("WeldConstraint", {
		Part0 = part,
		Part1 = spec.target,
		Parent = part,
	})
	part.Parent = character
	Runtime.sensors[spec.name] = part
end

local function ensureSensors()
	local character, _, root = getCharacter()
	if not character or not root then
		if next(Runtime.sensors) then
			clearSensors()
		end
		return
	end
	local head = character:FindFirstChild("Head")
	local specs = {}
	local signatureParts = { tostring(Runtime.charId) }

	if cfg["reach.enabled"] then
		local size = cfg["reach.uniform"]
				and Vector3.new(cfg["reach.size"], cfg["reach.size"], cfg["reach.size"])
			or Vector3.new(cfg["reach.sizeX"], cfg["reach.sizeY"], cfg["reach.sizeZ"])
		size = Vector3.new(
			math.max(tonumber(size.X) or 3, 0.5),
			math.max(tonumber(size.Y) or 3, 0.5),
			math.max(tonumber(size.Z) or 3, 0.5)
		)
		table.insert(specs, {
			name = "Reach",
			target = root,
			offset = Vector3.new(0, 0, -(size.Z / 2 + 0.4)),
			size = size,
			visual = cfg["reach.visual"] == true,
		})
		table.insert(signatureParts, string.format("R%.2f,%.2f,%.2f,%s", size.X, size.Y, size.Z, tostring(cfg["reach.visual"])))
	end

	if cfg["header.enabled"] and head then
		local size = Vector3.new(
			math.max(tonumber(cfg["header.sizeX"]) or 3, 0.5),
			math.max(tonumber(cfg["header.sizeY"]) or 2.5, 0.5),
			math.max(tonumber(cfg["header.sizeZ"]) or 3, 0.5)
		)
		table.insert(specs, {
			name = "Header",
			target = head,
			offset = Vector3.new(0, size.Y / 2 + 0.5, -0.4),
			size = size,
			visual = cfg["header.visual"] == true,
		})
		table.insert(signatureParts, string.format("H%.2f,%.2f,%.2f,%s", size.X, size.Y, size.Z, tostring(cfg["header.visual"])))
	end

	if cfg["gkReach.enabled"] and (cfg["gkReach.onlyGk"] ~= true or isGoalkeeper()) then
		local size = math.max(tonumber(cfg["gkReach.size"]) or 8, 1)
		table.insert(specs, {
			name = "GK",
			target = root,
			offset = Vector3.new(0, size * 0.25, -size * 0.25),
			size = Vector3.new(size, size, math.max(size * 0.65, 1)),
			visual = cfg["gkReach.visual"] == true,
		})
		table.insert(signatureParts, string.format("G%.2f,%s", size, tostring(cfg["gkReach.visual"])))
	end

	local signature = table.concat(signatureParts, "|")
	if signature == Runtime.sensorSignature then
		return
	end
	clearSensors()
	Runtime.sensorSignature = signature
	for _, spec in ipairs(specs) do
		makeSensor(spec)
	end
end

-- movement constraint
local function clearConstraint()
	if Runtime.constraint then
		pcall(function()
			Runtime.constraint:Destroy()
		end)
	end
	if Runtime.attachment then
		pcall(function()
			Runtime.attachment:Destroy()
		end)
	end
	Runtime.constraint = nil
	Runtime.attachment = nil
	Runtime.constraintRoot = nil
end

local function ensureConstraint(root)
	if Runtime.constraint and Runtime.constraint.Parent and Runtime.constraintRoot == root then
		return Runtime.constraint
	end
	clearConstraint()
	local attachment = new("Attachment", { Name = "OJailMove" }, root)
	local constraint = new("LinearVelocity", {
		Name = "OJailMove",
		Attachment0 = attachment,
		RelativeTo = Enum.ActuatorRelativeTo.World,
		VelocityConstraintMode = Enum.VelocityConstraintMode.Vector,
		ForceLimitMode = Enum.ForceLimitMode.PerAxis,
		MaxAxesForce = Vector3.zero,
		MaxForce = 1e6,
		Parent = root,
	})
	Runtime.attachment = attachment
	Runtime.constraint = constraint
	Runtime.constraintRoot = root
	return constraint
end

-- celebration + moves + jersey + ping helpers
local CELEBRATIONS = {
	{ name = "Dance 1", r6 = "182435998", r15 = "507771019", loop = true },
	{ name = "Dance 2", r6 = "182436842", r15 = "507776043", loop = true },
	{ name = "Dance 3", r6 = "182436935", r15 = "507777268", loop = true },
	{ name = "Wave", r6 = "128777973", r15 = "507770239", loop = false },
	{ name = "Point", r6 = "128853357", r15 = "507770453", loop = false },
	{ name = "Cheer", r6 = "129423030", r15 = "507770677", loop = false },
	{ name = "Laugh", r6 = "129423131", r15 = "507770818", loop = false },
	{ name = "Salute", r6 = "128777973", r15 = "3360689775", loop = false },
	{ name = "Stadium", r6 = "129423030", r15 = "3360686498", loop = false },
	{ name = "Tilt", r6 = "182435998", r15 = "3360692915", loop = false },
}

local MOVES = { "Elastico", "Rainbow", "Nutmeg", "Heel Chop", "Stepover", "Spin" }

local function findCelebration(name)
	for _, entry in ipairs(CELEBRATIONS) do
		if entry.name == name then
			return entry
		end
	end
	return nil
end

local function playEmote(entry, custom)
	local character, humanoid = getCharacter()
	if not character or not humanoid then
		return
	end
	if Runtime.emoteTrack then
		pcall(function()
			Runtime.emoteTrack:Stop(0.1)
		end)
		Runtime.emoteTrack = nil
	end
	if Runtime.emoteAnim then
		Runtime.emoteAnim:Destroy()
		Runtime.emoteAnim = nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local id = custom
	if not id or id == "" then
		id = humanoid.RigType == Enum.HumanoidRigType.R15 and entry.r15 or entry.r6
	end
	if not id or id == "" then
		return
	end
	local animation = Instance.new("Animation")
	animation.Name = "OJailEmote"
	animation.AnimationId = "rbxassetid://" .. tostring(id)
	local track = animator:LoadAnimation(animation)
	track.Looped = entry.loop == true
	track:Play(0.1)
	Runtime.emoteTrack = track
	Runtime.emoteAnim = animation
	if not track.Looped then
		task.delay(3.2, function()
			if Runtime.emoteTrack == track then
				pcall(function()
					track:Stop(0.1)
				end)
				animation:Destroy()
				Runtime.emoteTrack = nil
				Runtime.emoteAnim = nil
			end
		end)
	end
end

local function runCelebration()
	local entry = findCelebration(cfg["celebration.preset"]) or CELEBRATIONS[1]
	local custom = tostring(cfg["celebration.custom"] or ""):gsub("%s", "")
	if custom ~= "" and not custom:match("%d+") then
		custom = ""
	end
	local id = custom ~= "" and custom or (entry.r15 or entry.r6)
	fireByKeywords({ "celebr", "emote", "dance" }, tonumber(id) or id, entry.name, true)
	playEmote(entry, custom ~= "" and custom or nil)
end

local function runDribbleMove()
	local name = cfg["dribble.preset"]
	local custom = tostring(cfg["dribble.custom"] or ""):gsub("%s", "")
	if custom ~= "" and not custom:match("%d+") then
		custom = ""
	end
	local index = table.find(MOVES, name) or 1
	local id = custom ~= "" and custom or tostring(index)
	fireByKeywords({ "dribble", "skill", "move", "feint" }, tonumber(id) or id, name, true)
	playKeywordAnimation({ "dribble", "skill", "feint" }, 0.9)

	local ball = findBall()
	local _, _, root = getCharacter()
	if not ball or not root then
		return
	end
	if (ball.Position - root.Position).Magnitude > 6.5 then
		return
	end
	local okOwner, owner = pcall(function()
		return ball:GetNetworkOwner()
	end)
	if not okOwner or owner ~= LocalPlayer then
		return
	end
	local forward = flat(root.CFrame.LookVector)
	if forward.Magnitude < 0.05 then
		forward = Vector3.new(1, 0, 0)
	end
	forward = forward.Unit
	local right = Vector3.new(forward.Z, 0, -forward.X)
	local velocity = forward * 18
	if name == "Rainbow" then
		velocity = forward * 12 + Vector3.new(0, 34, 0)
	elseif name == "Nutmeg" then
		velocity = forward * 28 + Vector3.new(0, 3, 0)
	elseif name == "Elastico" then
		velocity = forward * 20 + right * 12 + Vector3.new(0, 4, 0)
	elseif name == "Heel Chop" then
		velocity = forward * -12 + Vector3.new(0, 7, 0)
	elseif name == "Stepover" then
		velocity = right * 22
	elseif name == "Spin" then
		velocity = forward * 14 + right * 14
	end
	ball.AssemblyLinearVelocity = velocity
end

local function removeJersey()
	if Runtime.jerseyShirt then
		pcall(function()
			Runtime.jerseyShirt:Destroy()
		end)
		Runtime.jerseyShirt = nil
	end
	if Runtime.jerseyColors then
		local bc = Runtime.jerseyColors.bodyColors
		if bc and bc.Parent then
			pcall(function()
				bc.TorsoColor3 = Runtime.jerseyColors.torso
				bc.LeftArmColor3 = Runtime.jerseyColors.leftArm
				bc.RightArmColor3 = Runtime.jerseyColors.rightArm
				bc.LeftLegColor3 = Runtime.jerseyColors.leftLeg
				bc.RightLegColor3 = Runtime.jerseyColors.rightLeg
			end)
		end
		Runtime.jerseyColors = nil
	end
end

local function applyJersey()
	local character = LocalPlayer.Character
	if not character then
		return
	end
	removeJersey()
	local bc = character:FindFirstChildOfClass("BodyColors")
	if not bc then
		bc = new("BodyColors", { Name = "BodyColors" }, character)
	end
	Runtime.jerseyColors = {
		bodyColors = bc,
		torso = bc.TorsoColor3,
		leftArm = bc.LeftArmColor3,
		rightArm = bc.RightArmColor3,
		leftLeg = bc.LeftLegColor3,
		rightLeg = bc.RightLegColor3,
	}
	local color = parseColor(cfg["jersey.color"]) or ACCENT
	pcall(function()
		bc.TorsoColor3 = color
		bc.LeftArmColor3 = color
		bc.RightArmColor3 = color
	end)
	local jerseyId = tostring(cfg["jersey.id"] or ""):gsub("%s", "")
	if jerseyId ~= "" then
		local template = jerseyId
		if not template:find("rbxassetid://") and not template:find("http") then
			local digits = template:match("%d+")
			if digits then
				template = "rbxassetid://" .. digits
			end
		end
		local shirt = new("Shirt", {
			Name = "OJailJersey",
			ShirtTemplate = template,
			Parent = character,
		})
		Runtime.jerseyShirt = shirt
	end
	local r, g, b = color.R * 255, color.G * 255, color.B * 255
	fireByKeywords({ "jersey", "kit", "uniform", "shirt" }, jerseyId, string.format("#%02X%02X%02X", r, g, b))
end

local function destroyPingGui()
	if Runtime.pingGui then
		pcall(function()
			Runtime.pingGui:Destroy()
		end)
		Runtime.pingGui = nil
	end
end

local function buildPingGui()
	destroyPingGui()
	local character = LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local billboard = new("BillboardGui", {
		Name = "OJailPing",
		Adornee = head,
		Size = UDim2.fromOffset(120, 24),
		StudsOffset = Vector3.new(0, 2.4, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = head,
	})
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = ACCENT,
		TextStrokeTransparency = 0.4,
		Text = "PING 120 ms",
		Parent = billboard,
	})
	Runtime.pingGui = billboard
end

local function updatePingGui()
	local label = Runtime.pingGui and Runtime.pingGui:FindFirstChildOfClass("TextLabel")
	if not label then
		return
	end
	local value = math.floor(tonumber(cfg["ping.value"]) or 120)
	label.Text = string.format("PING %d ms", value)
	local color = value >= 200 and C.danger or (value >= 100 and C.text or C.green)
	label.TextColor3 = color
end

-- ============================================================
-- MODULES
-- ============================================================

local claimGoalkeeper
local resetConfig
local panic
local cleanup
local toggleWindow

local function angleBetween(a, b)
	if a.Magnitude < 0.001 or b.Magnitude < 0.001 then
		return 180
	end
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

local function threatToGoal(goal)
	if not goal then
		return false
	end
	local ball = findBall()
	if not ball then
		return false
	end
	local _, _, root = getCharacter()
	if not root then
		return false
	end
	if (ball.Position - root.Position).Magnitude > 20 then
		return false
	end
	local velocity = flat(ball.AssemblyLinearVelocity)
	if velocity.Magnitude < 16 then
		return false
	end
	local toGoal = flat(goal.center - ball.Position)
	local distance = toGoal.Magnitude
	if distance > (tonumber(cfg["autoDive.range"]) or 55) or distance < 0.5 then
		return false
	end
	return velocity.Unit:Dot(toGoal.Unit) > 0.45
end

local function shotPower(goal, ballPosition)
	local distance = flat(goal.center - ballPosition).Magnitude
	return math.clamp(0.32 + distance / 115, 0.32, 1)
end

local function shotDirection(goal, ballPosition, power)
	local target = goal.center - Vector3.new(0, goal.size.Y * 0.12, 0)
	local horizontal = flat(target - ballPosition)
	local distance = horizontal.Magnitude
	if distance < 1 then
		return nil
	end
	local speed = 45 + 73 * math.clamp(power or 1, 0.3, 1)
	local flight = distance / math.max(speed, 1)
	local drop = 0.5 * Workspace.Gravity * flight * flight * 1.05
	local aim = target + Vector3.new(0, drop, 0)
	local direction = aim - ballPosition
	if direction.Magnitude < 1 then
		return nil
	end
	direction = direction.Unit
	local y = math.clamp(direction.Y, -0.25, 0.52)
	direction = Vector3.new(direction.X, y, direction.Z)
	if direction.Magnitude < 0.01 then
		return nil
	end
	return direction.Unit
end

local function ensureHighlight()
	if Runtime.highlight and Runtime.highlight.Parent then
		return Runtime.highlight
	end
	local highlight = new("Highlight", {
		Name = "OJailTarget",
		FillTransparency = 1,
		OutlineTransparency = 0.15,
		OutlineColor = ACCENT,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
		Enabled = false,
		Parent = Workspace,
	})
	bindAccent(highlight, "OutlineColor")
	Runtime.highlight = highlight
	return highlight
end

local function ensureRing()
	if Runtime.ring and Runtime.ring.Parent then
		return Runtime.ring
	end
	local ring = new("Part", {
		Name = "OJailTackleRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.06, 1, 1),
		Anchored = true,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		Color = ACCENT,
		Material = Enum.Material.ForceField,
		Transparency = 0.82,
		Parent = Workspace,
	})
	bindAccent(ring, "Color")
	Runtime.ring = ring
	return ring
end

local function updateTackleVisual(target)
	local enabled = cfg["autoTackle.enabled"] and cfg["autoTackle.visual"] == true
	local _, _, root = getCharacter()
	if not enabled or not root then
		if Runtime.highlight then
			Runtime.highlight.Enabled = false
		end
		if Runtime.ring then
			Runtime.ring.Transparency = 1
		end
		return
	end
	local ring = ensureRing()
	local range = tonumber(cfg["autoTackle.range"]) or 9
	ring.Size = Vector3.new(0.06, range * 2, range * 2)
	ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.55, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Transparency = 0.82
	local highlight = ensureHighlight()
	if target and target.Character then
		highlight.Adornee = target.Character
		highlight.Enabled = true
	else
		highlight.Enabled = false
	end
end

local function nearestOpponent(range, maxAngle)
	local _, _, root = getCharacter()
	if not root then
		return nil
	end
	local look = flat(root.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local sameTeam = LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team
			if not sameTeam then
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local targetRoot = character and character:FindFirstChild("HumanoidRootPart")
				if humanoid and targetRoot and humanoid.Health > 0 then
					local delta = flat(targetRoot.Position - root.Position)
					local distance = delta.Magnitude
					if distance >= 0.5 and distance <= range then
						local angle = angleBetween(look, delta)
						if angle <= maxAngle and distance < bestDistance then
							bestDistance = distance
							best = player
						end
					end
				end
			end
		end
	end
	return best
end

local function doDive()
	local _, humanoid, root = getCharacter()
	if not root then
		return
	end
	local ball = findBall()
	local own = getOwnGoal()
	local target = nil
	if ball then
		local distance = (ball.Position - root.Position).Magnitude
		local lead = math.clamp(distance / 90, 0.05, 0.4)
		target = ball.Position + ball.AssemblyLinearVelocity * lead
	end
	if not target then
		target = own and own.center or (root.Position + root.CFrame.LookVector * 8)
	end
	local direction = flat(target - root.Position)
	if direction.Magnitude < 1 then
		direction = flat(root.CFrame.LookVector)
	end
	if cfg["autoDive.autoJump"] then
		humanoid.Jump = true
	end
	local multiplier = cfg["diveBoost.enabled"] and (tonumber(cfg["diveBoost.mult"]) or 1) or 1
	burst(direction, 22 + 10 * multiplier, 0.14, 14)
	playKeywordAnimation({ "dive", "save", "keeper" }, 1.1)
	fireByKeywords({ "dive", "save", "keeper" }, true)

	if ball and own then
		local distance = (ball.Position - root.Position).Magnitude
		if distance <= 5.6 then
			local away = flat(ball.Position - own.center)
			if away.Magnitude > 0.1 then
				local shot = (away.Unit + Vector3.new(0, 0.14, 0)).Unit
				fireShoot(0.6, shot, 0)
			end
		end
	end
	Runtime.diveLast = os.clock()
end

local function manualDive()
	if os.clock() - Runtime.diveLast < 0.45 then
		return
	end
	doDive()
end

local function updateDive(now)
	if not cfg["autoDive.enabled"] then
		Runtime.diveScheduled = nil
		return
	end
	local ball = findBall()
	if not ball then
		return
	end
	local vertical = ball.AssemblyLinearVelocity.Y
	if Runtime.ballYPrevious < -12 and vertical > 4 then
		Runtime.diveLastBounce = now
	end
	Runtime.ballYPrevious = vertical

	local own = getOwnGoal()
	local threat
	if cfg["autoDive.goalCheck"] then
		threat = threatToGoal(own)
	else
		local _, _, root = getCharacter()
		threat = root ~= nil and (ball.Position - root.Position).Magnitude < 16
	end

	if threat and not Runtime.diveScheduled and now - Runtime.diveLast > 0.9 then
		local reaction = randomRange(cfg["autoDive.reactionMin"], cfg["autoDive.reactionMax"])
		local diveDelay = randomRange(cfg["autoDive.diveMin"], cfg["autoDive.diveMax"])
		Runtime.diveScheduled = now + reaction + diveDelay
	end

	if Runtime.diveScheduled and now >= Runtime.diveScheduled then
		Runtime.diveScheduled = nil
		if cfg["autoDive.bounceCheck"] and now - Runtime.diveLastBounce < 0.5 then
			return
		end
		if not cfg["autoDive.goalCheck"] or threatToGoal(own) then
			doDive()
		end
	end
end

local function updateTackle(now)
	if not cfg["autoTackle.enabled"] then
		updateTackleVisual(nil)
		return
	end
	local range = tonumber(cfg["autoTackle.range"]) or 9
	local maxAngle = tonumber(cfg["autoTackle.angle"]) or 70
	local target = nearestOpponent(range, maxAngle)
	updateTackleVisual(target)
	if not target or now - Runtime.tackleLast < 0.8 then
		return
	end
	local _, _, root = getCharacter()
	local character = target.Character
	local targetRoot = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not targetRoot then
		return
	end
	local prediction = tonumber(cfg["autoTackle.prediction"]) or 0.15
	local aim = targetRoot.Position + targetRoot.AssemblyLinearVelocity * prediction
	local direction = aim - root.Position
	if flat(direction).Magnitude < 0.5 then
		return
	end
	local multiplier = cfg["tackleBoost.enabled"] and (tonumber(cfg["tackleBoost.mult"]) or 1) or 1
	burst(direction, 24 + 10 * multiplier, 0.14, 8)
	playKeywordAnimation({ "tackle", "slide" }, 0.9)
	fireByKeywords({ "tackle", "slide" }, true)
	Runtime.tackleLast = now
end

local function updateDribble(now)
	if not cfg["autoDribble.enabled"] then
		return
	end
	local ball = findBall()
	local _, humanoid, root = getCharacter()
	local goal = getAttackGoal()
	if not ball or not humanoid or not root or not goal then
		return
	end
	local range = tonumber(cfg["autoDribble.range"]) or 4.5
	local distance = flat(ball.Position - root.Position).Magnitude
	local goalDirection = flat(goal.center - ball.Position)
	if goalDirection.Magnitude < 0.1 then
		return
	end
	goalDirection = goalDirection.Unit

	if distance > range then
		humanoid:MoveTo(ball.Position - goalDirection * 1.5)
		return
	end

	local toBall = flat(ball.Position - root.Position)
	local toGoal = flat(goal.center - root.Position)
	local angle = angleBetween(toBall, toGoal)
	if angle > (tonumber(cfg["autoDribble.angle"]) or 60) then
		humanoid:MoveTo(ball.Position - goalDirection * 1.5)
		return
	end

	humanoid:MoveTo(root.Position + goalDirection * 4)
	local interval = tonumber(cfg["autoDribble.interval"]) or 0.6
	if now - Runtime.dribbleLast >= interval and not cfg["autoShoot.enabled"] then
		local power = 0.08
		local direction = shotDirection(goal, ball.Position, power)
		if direction then
			fireShoot(power, direction, 0)
			Runtime.dribbleLast = now
		end
	end
end

local function updateShoot(now)
	if not cfg["autoShoot.enabled"] then
		return
	end
	local ball = findBall()
	local _, _, root = getCharacter()
	local goal = getAttackGoal()
	if not ball or not root or not goal then
		return
	end
	local range = tonumber(cfg["autoShoot.range"]) or 5
	if flat(ball.Position - root.Position).Magnitude > range then
		return
	end
	local cooldown = tonumber(cfg["autoShoot.cooldown"]) or 0.9
	if now - Runtime.shootLast < cooldown then
		return
	end
	local power = cfg["autoShoot.autoPower"] == true
			and shotPower(goal, ball.Position)
		or tonumber(cfg["autoShoot.power"]) or 0.75
	local direction = shotDirection(goal, ball.Position, power)
	if not direction then
		return
	end
	if cfg["autoShoot.animation"] then
		playKeywordAnimation({ "kick", "shoot", "power", "strike" }, 0.8)
	end
	fireShoot(power, direction, tonumber(cfg["autoShoot.curve"]) or 0)
	Runtime.shootLast = now
end

local function manualShoot()
	if os.clock() - Runtime.shootLast < 0.5 then
		return
	end
	local ball = findBall()
	local _, _, root = getCharacter()
	local goal = getAttackGoal()
	if not ball or not root or not goal then
		return
	end
	if flat(ball.Position - root.Position).Magnitude > (tonumber(cfg["autoShoot.range"]) or 5) then
		return
	end
	local power = cfg["autoShoot.autoPower"] == true
			and shotPower(goal, ball.Position)
		or tonumber(cfg["autoShoot.power"]) or 0.75
	local direction = shotDirection(goal, ball.Position, power)
	if not direction then
		return
	end
	if cfg["autoShoot.animation"] then
		playKeywordAnimation({ "kick", "shoot", "power", "strike" }, 0.8)
	end
	fireShoot(power, direction, tonumber(cfg["autoShoot.curve"]) or 0)
	Runtime.shootLast = os.clock()
end

local function updateAutoGk(now)
	if not cfg["autoGk.enabled"] then
		return
	end
	local own = getOwnGoal()
	local attack = getAttackGoal()
	local _, humanoid, root = getCharacter()
	local ball = findBall()
	if not own or not humanoid or not root then
		return
	end
	local axis = goalsCache and goalsCache.axis or "X"
	local sign = 1
	if attack then
		if axis == "Z" then
			sign = attack.center.Z >= own.center.Z and 1 or -1
		else
			sign = attack.center.X >= own.center.X and 1 or -1
		end
	end
	local offset = tonumber(cfg["autoGk.offset"]) or 3
	local stand
	if axis == "Z" then
		local x = ball and ball.Position.X or root.Position.X
		local half = own.size.X / 2
		stand = Vector3.new(
			math.clamp(x, own.center.X - half + 1.5, own.center.X + half - 1.5),
			root.Position.Y,
			own.center.Z + sign * offset
		)
	else
		local z = ball and ball.Position.Z or root.Position.Z
		local half = own.size.Z / 2
		stand = Vector3.new(
			own.center.X + sign * offset,
			root.Position.Y,
			math.clamp(z, own.center.Z - half + 1.5, own.center.Z + half - 1.5)
		)
	end
	if now - Runtime.gkLastMove > 0.35 then
		humanoid:MoveTo(stand)
		Runtime.gkLastMove = now
	end
	if cfg["autoGk.autoSave"] and threatToGoal(own) and now - Runtime.diveLast > 1 then
		doDive()
	end
end

claimGoalkeeper = function(silent)
	local remote = findRemote({ "goalkeeper", "keeper", "gk" }, nil)
	if remote then
		fireRemote(remote, "GK", true)
		if not silent then
			notify("Rol GK reclamado", "on")
		end
	elseif not silent then
		notify("Sin remoto GK: posicionamiento activo", "off")
	end
	Runtime.gkClaimed = true
end

local function updateAntiAfk(now)
	if not cfg["antiAfk.enabled"] then
		Runtime.afkAt = 0
		return
	end
	local interval = math.max(tonumber(cfg["antiAfk.interval"]) or 45, 10)
	if Runtime.afkAt == 0 then
		Runtime.afkAt = now + interval
		return
	end
	if now >= Runtime.afkAt then
		local _, humanoid = getCharacter()
		if humanoid then
			humanoid.Jump = true
		end
		Runtime.afkAt = now + interval + math.random(0, 5)
	end
end

local function updateReachPull(now)
	if not (cfg["reach.enabled"] or cfg["header.enabled"] or cfg["gkReach.enabled"]) then
		return
	end
	if now - (Runtime.reachLast or 0) < 0.1 then
		return
	end
	if now - (Runtime.lastKick or 0) < 0.3 then
		return
	end
	Runtime.reachLast = now
	local ball = findBall()
	local character, _, root = getCharacter()
	if not ball or not character or not root then
		return
	end
	local okOwner, owner = pcall(function()
		return ball:GetNetworkOwner()
	end)
	if not okOwner or owner ~= LocalPlayer then
		return
	end
	for name, sensor in pairs(Runtime.sensors) do
		if sensor.Parent then
			local active = false
			if name == "Reach" and cfg["reach.enabled"] and cfg["reach.assist"] then
				active = true
			elseif name == "Header" and cfg["header.enabled"] and cfg["header.assist"] then
				active = true
			elseif name == "GK" and cfg["gkReach.enabled"] then
				active = true
			end
			if active then
				local localPosition = sensor.CFrame:PointToObjectSpace(ball.Position)
				local half = sensor.Size / 2 + Vector3.new(0.7, 0.7, 0.7)
				if math.abs(localPosition.X) <= half.X
					and math.abs(localPosition.Y) <= half.Y
					and math.abs(localPosition.Z) <= half.Z then
					local target = root.Position + root.CFrame.LookVector * 2.2
					if name == "Header" then
						local head = character:FindFirstChild("Head")
						target = (head and head.Position or root.Position) + Vector3.new(0, 1.8, 0)
					elseif name == "GK" then
						target = root.Position + root.CFrame.LookVector * 1.5
					end
					local delta = target - ball.Position
					if delta.Magnitude > 1.3 then
						local pull = math.min(16, delta.Magnitude * 3)
						ball.AssemblyLinearVelocity = delta.Unit * pull
							+ Vector3.new(0, math.max(0, delta.Y * 0.35), 0)
					end
				end
			end
		end
	end
end

local function updatePing(now)
	if not cfg["ping.enabled"] then
		if Runtime.pingGui then
			destroyPingGui()
		end
		return
	end
	local character = LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	if not Runtime.pingGui or not Runtime.pingGui.Parent or Runtime.pingGui.Adornee ~= head then
		buildPingGui()
	end
	updatePingGui()
	local value = math.floor(tonumber(cfg["ping.value"]) or 120)
	if Runtime.lastPingValue ~= value or now - Runtime.pingAt > 2 then
		Runtime.lastPingValue = value
		Runtime.pingAt = now
		fireByKeywords({ "ping" }, value)
	end
end

local function updateGovernor(dt)
	if not cfg["system.bypass"] then
		governorReset()
		return
	end
	local _, humanoid, root = getCharacter()
	if not root then
		governorReset()
		return
	end

	local now = os.clock()
	if humanoid.WalkSpeed > Governor.maxWalkSpeed then
		humanoid.WalkSpeed = Governor.maxWalkSpeed
	end

	local velocity = root.AssemblyLinearVelocity
	local vertical = math.min(velocity.Y, Governor.maxVertical)
	local horizontal = flat(velocity)
	if horizontal.Magnitude > Governor.maxVelocity then
		horizontal = horizontal.Unit * Governor.maxVelocity
	end
	if vertical ~= velocity.Y or horizontal ~= flat(velocity) then
		root.AssemblyLinearVelocity = Vector3.new(horizontal.X, vertical, horizontal.Z)
	end

	if humanoid.FloorMaterial == Enum.Material.Air then
		Governor.airSince = Governor.airSince or now
		if now - Governor.airSince > Governor.maxAirTime then
			local current = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(current.X, -45, current.Z)
		end
	else
		Governor.airSince = nil
	end

	local position = root.Position
	if Governor.lastPosition and (position - Governor.lastPosition).Magnitude > 35 then
		table.clear(Governor.samples)
	end
	Governor.lastPosition = position

	local used = governorUsed(now, position)
	-- Un pico chico se corrige sin entrar en modo seguro; el modo
	-- seguro solo salta si la ventana pasa de 37 studs/s.
	if used > Governor.maxDistance + 1.2 and now >= Governor.riskUntil then
		Governor.riskUntil = now + Governor.riskSeconds
		notify("Bypass AC: pico detectado · 10 s en modo seguro", "danger")
	end

	local limit = now < Governor.riskUntil and Governor.riskDistance or Governor.maxDistance
	local excess = used - limit
	if excess > 0.25 then
		local away = flat(position - Governor.samples[1].p)
		if away.Magnitude > 0.01 then
			local pull = math.min(excess, Governor.maxCorrection)
			root.CFrame = root.CFrame - away.Unit * pull
			local corrected = root.Position
			Governor.lastPosition = corrected
			local last = Governor.samples[#Governor.samples]
			if last then
				last.p = corrected
			end
		end
	end

	local constraint = Runtime.constraint
	if constraint and constraint.Parent == root and constraint.MaxAxesForce.Magnitude > 0 then
		constraint.MaxAxesForce = Vector3.zero
		constraint.VectorVelocity = Vector3.zero
	end
end

local function updateMovement(dt)
	local _, humanoid, root = getCharacter()
	if not root then
		clearConstraint()
		Runtime.burst = nil
		return
	end
	if Runtime.baseWalkSpeed and not (cfg["speed.enabled"] and cfg["speed.mode"] == "WalkSpeed") then
		humanoid.WalkSpeed = Runtime.baseWalkSpeed
		Runtime.baseWalkSpeed = nil
	end

	dt = math.clamp(dt or 1 / 60, 0, 1 / 30)
	local now = os.clock()
	local move = humanoid.MoveDirection
	local moving = move.Magnitude > 0.05
	local desired = 0
	local mode = cfg["speed.mode"]

	if cfg["speed.enabled"] then
		desired = tonumber(cfg["speed.value"]) or 34
		if cfg["system.bypass"] then
			desired = math.min(desired, tonumber(cfg["system.speedCap"]) or 34)
		end
		desired = math.max(desired, 0)
	elseif cfg["stamina.enabled"] and moving then
		desired = math.max(tonumber(cfg["stamina.speed"]) or 23, 16)
		if cfg["system.bypass"] then
			desired = math.min(desired, 23)
		end
	end

	if cfg["speed.enabled"] and mode == "WalkSpeed" then
		Runtime.baseWalkSpeed = Runtime.baseWalkSpeed or humanoid.WalkSpeed
		local walkDesired = desired
		if cfg["system.bypass"] then
			walkDesired = math.min(walkDesired, 23)
		end
		humanoid.WalkSpeed = walkDesired
		if Runtime.constraint then
			Runtime.constraint.MaxAxesForce = Vector3.zero
		end
		if cfg["stamina.enabled"] then
			setSprint(true)
		else
			setSprint(false)
		end
		return
	end

	if cfg["stamina.enabled"] then
		setSprint(true)
	else
		setSprint(false)
	end

	local burst = Runtime.burst
	local burstActive = burst and now < burst.expires
	local direction = move
	local target = desired
	if burstActive then
		direction = burst.dir
		target = math.max(target, burst.speed)
	elseif burst then
		Runtime.burst = nil
	end

	if direction.Magnitude < 0.05 then
		local horizontal = flat(root.AssemblyLinearVelocity)
		if horizontal.Magnitude > 1 then
			direction = horizontal.Unit
		end
	end
	if target <= 0 or direction.Magnitude < 0.05 then
		if Runtime.constraint then
			Runtime.constraint.MaxAxesForce = Vector3.zero
		end
		return
	end

	-- Total speed = movimiento normal + extra CFrame. La base toma
	-- el mayor entre WalkSpeed y la velocidad horizontal real para no
	-- sumar dos veces cuando el juego mueve por física. El extra nunca
	-- pasa por AssemblyLinearVelocity, que es lo que mide el cliente.
	local velocityBase = math.min(flat(root.AssemblyLinearVelocity).Magnitude, 23)
	local base = math.max(math.min(humanoid.WalkSpeed, 23), velocityBase)
	local extra = math.max(target - base, 0)
	if extra > 0 then
		local unit = flat(direction)
		if unit.Magnitude > 0.01 then
			root.CFrame = root.CFrame + unit.Unit * (extra * dt)
		end
	end

	if Runtime.constraint then
		Runtime.constraint.MaxAxesForce = Vector3.zero
	end
end

-- ============================================================
-- TABS
-- ============================================================

local combatPage = addTab("combate", "Combate", "automatización de juego")
local movementPage = addTab("movimiento", "Movimiento", "velocidad, stamina e impulsos")
local reachPage = addTab("reach", "Alcance", "alcance e hitbox")
local bypassPage = addTab("bypass", "Bypass", "celebraciones, regates y camiseta")
local systemPage = addTab("sistema", "Sistema", "interfaz y configuración")

local celebrationOptions = {}
for _, entry in ipairs(CELEBRATIONS) do
	table.insert(celebrationOptions, entry.name)
end

-- COMBATE

local _, diveBody = makeCard(
	combatPage,
	"Auto Estirada",
	"Reacción humanizada · chequeo de arco · salto y rebote",
	"autoDive.enabled",
	function(on)
		notify("Auto Estirada " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(diveBody, "autoDive.reactionMin", "Reacción mínima", 0.02, 0.4, 0.01, function(value)
	return string.format("%.2f s", value)
end)
makeSlider(diveBody, "autoDive.reactionMax", "Reacción máxima", 0.02, 0.6, 0.01, function(value)
	return string.format("%.2f s", value)
end)
makeSlider(diveBody, "autoDive.diveMin", "Retraso de estirada mín.", 0, 0.3, 0.01, function(value)
	return string.format("%.2f s", value)
end)
makeSlider(diveBody, "autoDive.diveMax", "Retraso de estirada máx.", 0, 0.5, 0.01, function(value)
	return string.format("%.2f s", value)
end)
makeSlider(diveBody, "autoDive.range", "Distancia al arco", 15, 100, 1, function(value)
	return string.format("%d studs", value)
end)
makeToggle(diveBody, "autoDive.goalCheck", "Chequeo de arco")
makeToggle(diveBody, "autoDive.autoJump", "Salto automático")
makeToggle(diveBody, "autoDive.bounceCheck", "Chequeo de rebote")
makeKeybind(diveBody, "autoDive.keybind", "Tecla de estirada")

local _, tackleBody = makeCard(
	combatPage,
	"Auto Entrada",
	"Rango, ángulo y predicción de movimiento",
	"autoTackle.enabled",
	function(on)
		notify("Auto Entrada " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(tackleBody, "autoTackle.range", "Rango", 3, 20, 0.5, function(value)
	return string.format("%.1f studs", value)
end)
makeSlider(tackleBody, "autoTackle.angle", "Ángulo", 10, 180, 5, function(value)
	return string.format("%d°", value)
end)
makeSlider(tackleBody, "autoTackle.prediction", "Predicción", 0, 0.5, 0.01, function(value)
	return string.format("%.2f s", value)
end)
makeToggle(tackleBody, "autoTackle.visual", "Visual de entrada")

local _, dribbleBody = makeCard(
	combatPage,
	"Auto Regate",
	"Conducción automática hacia el arco rival",
	"autoDribble.enabled",
	function(on)
		notify("Auto Regate " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(dribbleBody, "autoDribble.range", "Rango", 1, 8, 0.1, function(value)
	return string.format("%.1f studs", value)
end)
makeSlider(dribbleBody, "autoDribble.angle", "Ángulo", 10, 180, 5, function(value)
	return string.format("%d°", value)
end)
makeSlider(dribbleBody, "autoDribble.interval", "Intervalo de toque", 0.1, 1.2, 0.05, function(value)
	return string.format("%.2f s", value)
end)

local _, shootBody = makeCard(
	combatPage,
	"Auto Disparo",
	"Potencia automática, curva y animación real",
	"autoShoot.enabled",
	function(on)
		notify("Auto Disparo " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeToggle(shootBody, "autoShoot.autoPower", "Potencia automática")
local shootPowerRow = makeSlider(shootBody, "autoShoot.power", "Potencia", 0.05, 1, 0.01, function(value)
	return string.format("%d%%", math.floor(value * 100 + 0.5))
end)
makeSlider(shootBody, "autoShoot.range", "Rango", 1, 10, 0.5, function(value)
	return string.format("%.1f studs", value)
end)
makeSlider(shootBody, "autoShoot.curve", "Curva", -1, 1, 0.05, function(value)
	return string.format("%.2f", value)
end)
makeSlider(shootBody, "autoShoot.cooldown", "Recarga", 0.3, 2, 0.05, function(value)
	return string.format("%.2f s", value)
end)
makeDropdown(shootBody, "autoShoot.side", "Lado de ataque", { "Auto", "Izquierda", "Derecha" })
makeToggle(shootBody, "autoShoot.animation", "Animación real")
makeKeybind(shootBody, "autoShoot.keybind", "Tecla de disparo")
addRefresh(function()
	shootPowerRow.Visible = cfg["autoShoot.autoPower"] ~= true
end)

local _, gkBody = makeCard(
	combatPage,
	"Auto Arquero",
	"Se posiciona bajo el arco y guarda automáticamente",
	"autoGk.enabled",
	function(on)
		if on then
			claimGoalkeeper(true)
		end
		notify("Auto Arquero " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(gkBody, "autoGk.offset", "Distancia de la línea", 1, 10, 0.5, function(value)
	return string.format("%.1f studs", value)
end)
makeToggle(gkBody, "autoGk.autoSave", "Guardado automático")
makeButton(gkBody, "Reclamar arquero ahora", "accent", function()
	claimGoalkeeper(false)
end)

-- MOVIMIENTO

local _, speedBody = makeCard(
	movementPage,
	"Velocidad",
	"CFrame en modo Bypass: mueve sin tocar AssemblyLinearVelocity",
	"speed.enabled",
	function(on)
		notify("Velocidad " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeDropdown(speedBody, "speed.mode", "Modo", { "Bypass", "WalkSpeed" })
makeSlider(speedBody, "speed.value", "Velocidad", 16, 35, 1, function(value)
	return string.format("%d studs/s", value)
end)
makeKeybind(speedBody, "speed.keybind", "Tecla de velocidad")

local _, staminaBody = makeCard(
	movementPage,
	"Stamina Infinita",
	"Mantiene el ritmo de sprint sin depender de la barra",
	"stamina.enabled",
	function(on)
		notify("Stamina Infinita " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(staminaBody, "stamina.speed", "Velocidad mínima", 16, 23, 0.5, function(value)
	return string.format("%.1f studs/s", value)
end)

local _, tackleBoostBody = makeCard(
	movementPage,
	"Impulso de Entrada",
	"Multiplica el impulso de las entradas",
	"tackleBoost.enabled",
	function(on)
		notify("Impulso de Entrada " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(tackleBoostBody, "tackleBoost.mult", "Multiplicador", 1, 10, 0.5, function(value)
	return string.format("x%.1f", value)
end)

local _, diveBoostBody = makeCard(
	movementPage,
	"Impulso de Estirada",
	"Multiplica el impulso de las estiradas",
	"diveBoost.enabled",
	function(on)
		notify("Impulso de Estirada " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(diveBoostBody, "diveBoost.mult", "Multiplicador", 1, 10, 0.5, function(value)
	return string.format("x%.1f", value)
end)

local _, afkBody = makeCard(
	movementPage,
	"Anti AFK",
	"Salto periódico para evitar la expulsión por inactividad",
	"antiAfk.enabled",
	function(on)
		notify("Anti AFK " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(afkBody, "antiAfk.interval", "Intervalo", 15, 120, 5, function(value)
	return string.format("%d s", value)
end)

-- REACH

local _, reachBody = makeCard(
	reachPage,
	"Alcance",
	"Caja de alcance delante del personaje · jala el balón",
	"reach.enabled",
	function(on)
		notify("Alcance " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeToggle(reachBody, "reach.uniform", "Tamaño uniforme")
local reachSizeRow = makeSlider(reachBody, "reach.size", "Tamaño", 0.5, 10, 0.5, function(value)
	return string.format("%.1f", value)
end)
local reachXRow = makeSlider(reachBody, "reach.sizeX", "Tamaño X", 0.5, 12, 0.5, function(value)
	return string.format("%.1f", value)
end)
local reachYRow = makeSlider(reachBody, "reach.sizeY", "Tamaño Y", 0.5, 12, 0.5, function(value)
	return string.format("%.1f", value)
end)
local reachZRow = makeSlider(reachBody, "reach.sizeZ", "Tamaño Z", 0.5, 12, 0.5, function(value)
	return string.format("%.1f", value)
end)
makeToggle(reachBody, "reach.visual", "Visualizar caja")
makeToggle(reachBody, "reach.assist", "Asistencia de balón")
addRefresh(function()
	local uniform = cfg["reach.uniform"] == true
	reachSizeRow.Visible = uniform
	reachXRow.Visible = not uniform
	reachYRow.Visible = not uniform
	reachZRow.Visible = not uniform
end)

local _, headerBody = makeCard(
	reachPage,
	"Alcance de Cabeza",
	"Alcance aéreo para remates de cabeza",
	"header.enabled",
	function(on)
		notify("Alcance de Cabeza " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeSlider(headerBody, "header.sizeX", "Tamaño X", 0.5, 12, 0.5, function(value)
	return string.format("%.1f", value)
end)
makeSlider(headerBody, "header.sizeY", "Tamaño Y", 0.5, 12, 0.5, function(value)
	return string.format("%.1f", value)
end)
makeSlider(headerBody, "header.sizeZ", "Tamaño Z", 0.5, 12, 0.5, function(value)
	return string.format("%.1f", value)
end)
makeToggle(headerBody, "header.visual", "Visualizar caja")
makeToggle(headerBody, "header.assist", "Asistencia de balón")

local _, gkReachBody = makeCard(
	reachPage,
	"Alcance de Arquero",
	"Hitbox de arquero para tapadas imposibles",
	"gkReach.enabled",
	function(on)
		notify("Alcance de Arquero " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeToggle(gkReachBody, "gkReach.onlyGk", "Solo si soy arquero")
makeSlider(gkReachBody, "gkReach.size", "Tamaño", 2, 14, 0.5, function(value)
	return string.format("%.1f", value)
end)
makeToggle(gkReachBody, "gkReach.visual", "Visualizar caja")

-- BYPASS

local _, gamepassBody = makeCard(
	bypassPage,
	"Bypass de Gamepass",
	"Activa los tres bypass de una sola vez",
	nil
)
makeButton(gamepassBody, "Activar todos los bypass", "accent", function()
	setConfig("celebration.enabled", true)
	setConfig("dribble.enabled", true)
	setConfig("jersey.enabled", true)
	applyJersey()
	refreshUI()
	markDirty()
	notify("Bypasses activados", "on")
end)

local _, celebrationBody = makeCard(
	bypassPage,
	"Bypass de Celebración",
	"Reproduce cualquier celebración sin poseerla",
	"celebration.enabled",
	function(on)
		notify("Bypass de Celebración " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeDropdown(celebrationBody, "celebration.preset", "Celebración", celebrationOptions)
makeTextbox(celebrationBody, "celebration.custom", "ID personalizado", "ID de recurso opcional")
makeButton(celebrationBody, "Reproducir celebración", "accent", function()
	if not cfg["celebration.enabled"] then
		notify("Activa Bypass de Celebración primero", "off")
		return
	end
	runCelebration()
	notify("Celebración: " .. tostring(cfg["celebration.preset"]), "on")
end)

local _, dribbleBypassBody = makeCard(
	bypassPage,
	"Bypass de Regate",
	"Desbloquea y ejecuta regates especiales",
	"dribble.enabled",
	function(on)
		notify("Bypass de Regate " .. (on and "activado" or "desactivado"), on and "on" or "off")
	end
)
makeDropdown(dribbleBypassBody, "dribble.preset", "Regate", MOVES)
makeTextbox(dribbleBypassBody, "dribble.custom", "ID personalizado", "ID de recurso opcional")
makeButton(dribbleBypassBody, "Reproducir regate", "accent", function()
	if not cfg["dribble.enabled"] then
		notify("Activa Bypass de Regate primero", "off")
		return
	end
	runDribbleMove()
	notify("Regate: " .. tostring(cfg["dribble.preset"]), "on")
end)

local _, jerseyBody = makeCard(
	bypassPage,
	"Cambia Camiseta",
	"Camiseta y color personalizados",
	"jersey.enabled",
	function(on)
		if on then
			applyJersey()
			notify("Cambia Camiseta activado", "on")
		else
			removeJersey()
			notify("Cambia Camiseta desactivado", "off")
		end
	end
)
makeTextbox(jerseyBody, "jersey.id", "ID de camiseta", "ID del recurso", function()
	if cfg["jersey.enabled"] then
		applyJersey()
	end
end)
makeTextbox(jerseyBody, "jersey.color", "Color", "#8B5CF6", function()
	if cfg["jersey.enabled"] then
		applyJersey()
	end
end)
makeButton(jerseyBody, "Aplicar camiseta", "accent", function()
	applyJersey()
	notify("Camiseta aplicada", "on")
end)

local _, pingBody = makeCard(
	bypassPage,
	"Simula Ping",
	"Muestra y empuja un ping falso al juego",
	"ping.enabled",
	function(on)
		if on then
			buildPingGui()
			updatePingGui()
			notify("Simula Ping activado", "on")
		else
			destroyPingGui()
			notify("Simula Ping desactivado", "off")
		end
	end
)
makeSlider(pingBody, "ping.value", "Ping falso", 20, 500, 5, function(value)
	updatePingGui()
	return string.format("%d ms", value)
end)

-- SISTEMA

local _, interfaceBody = makeCard(
	systemPage,
	"Interfaz",
	"Tema, tecla de apertura y transparencia",
	nil
)
makeKeybind(interfaceBody, "ui.keybind", "Mostrar / ocultar")
makeDropdown(interfaceBody, "ui.theme", "Tema", { "Violeta", "Cian", "Lima", "Rosa", "Naranja" }, function()
	applyMovingTheme()
end)
makeToggle(interfaceBody, "ui.notifications", "Notificaciones")
makeSlider(interfaceBody, "ui.transparency", "Transparencia", 0, 0.35, 0.01, function(value)
	window.BackgroundTransparency = value
	return string.format("%d%%", math.floor(value * 100 + 0.5))
end)
addRefresh(function()
	local key = cfg["ui.keybind"]
	footerHint.Text = ((type(key) == "string" and key ~= "") and key or "Ninguna") .. " · mostrar u ocultar"
end)

local _, antiCheatBody = makeCard(
	systemPage,
	"Bypass Anti-Cheat",
	"Siempre activo: CFrame + guardia de Kick + límite de remotes. No se apaga.",
	nil
)
makeSlider(antiCheatBody, "system.speedCap", "Límite de velocidad", 24, 35, 1, function(value)
	return string.format("%d studs/s", value)
end)

local _, configBody = makeCard(
	systemPage,
	"Configuración",
	"Guardar, reiniciar o apagar el hub",
	nil
)
makeButtonPair(configBody, "Guardar ajustes", "accent", function()
	saveConfig()
	notify("Configuración guardada", "on")
end, "Reiniciar ajustes", "dim", function()
	resetConfig()
end)
makeButtonPair(configBody, "Desactivar todo", "danger", function()
	panic()
end, "Cerrar hub", "danger", function()
	cleanup()
end)

local _, infoBody = makeCard(
	systemPage,
	"Información",
	"Build y alcance del hub",
	nil
)
local function infoRow(left, right)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Parent = infoBody,
	})
	new("TextLabel", {
		Position = UDim2.fromOffset(2, 0),
		Size = UDim2.new(1, -100, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = C.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = left,
		Parent = row,
	})
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, 0),
		Size = UDim2.fromOffset(98, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = right,
		Parent = row,
	})
	return row
end
infoRow("Módulos", "19")
infoRow("Interfaz", "propia")
infoRow("Juego", "Street Soccer")
infoRow("Versión", "1.0")

UI.selectTab("combate")
refreshUI()

-- ============================================================
-- ENGINE
-- ============================================================

local active = true
local cleaned = false

toggleWindow = function()
	if not active then
		return
	end
	window.Visible = not window.Visible
end

minBtn.MouseButton1Click:Connect(function()
	window.Visible = false
end)

closeBtn.MouseButton1Click:Connect(function()
	cleanup()
end)

-- window drag
local windowDragging = false
local windowDragStart = Vector2.zero
local windowDragOrigin = Vector2.zero

topbar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		windowDragging = true
		windowDragStart = input.Position
		windowDragOrigin = window.AbsolutePosition
	end
end)

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if not windowDragging then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local size = window.AbsoluteSize
	local delta = input.Position - windowDragStart
	local x = math.clamp(windowDragOrigin.X + delta.X, 90 - size.X, viewport.X - 90)
	local y = math.clamp(windowDragOrigin.Y + delta.Y, 0, viewport.Y - 44)
	window.Position = UDim2.fromOffset(x, y)
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		windowDragging = false
	end
end))

-- mobile toggle drag
local mobileDragging = false
local mobileMoved = false
local mobileStart = Vector2.zero
local mobileOrigin = Vector2.zero

mobileBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		mobileDragging = true
		mobileMoved = false
		mobileStart = input.Position
		mobileOrigin = mobileBtn.AbsolutePosition
	end
end)

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if not mobileDragging then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local delta = input.Position - mobileStart
	if delta.Magnitude > 4 then
		mobileMoved = true
	end
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local size = mobileBtn.AbsoluteSize
	mobileBtn.Position = UDim2.fromOffset(
		math.clamp(mobileOrigin.X + delta.X, 0, math.max(viewport.X - size.X, 0)),
		math.clamp(mobileOrigin.Y + delta.Y, 0, math.max(viewport.Y - size.Y, 0))
	)
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if not mobileDragging then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	mobileDragging = false
	if not mobileMoved then
		toggleWindow()
	end
end))

-- shared slider drag
table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if UI.sliderDrag == nil then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		UI.sliderDrag.update(input.Position)
	end
end))

table.insert(connections, UserInputService.InputEnded:Connect(function(input)
	if UI.sliderDrag == nil then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		UI.sliderDrag.finish()
	end
end))

-- global keybinds
table.insert(connections, UserInputService.InputBegan:Connect(function(input)
	if not active or UI.listening > 0 then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local code = input.KeyCode.Name
	local uiKey = cfg["ui.keybind"]
	if type(uiKey) == "string" and uiKey ~= "" and code == uiKey then
		toggleWindow()
		return
	end
	local diveKey = cfg["autoDive.keybind"]
	if cfg["autoDive.enabled"] and type(diveKey) == "string" and diveKey ~= "" and code == diveKey then
		manualDive()
		return
	end
	local shootKey = cfg["autoShoot.keybind"]
	if cfg["autoShoot.enabled"] and type(shootKey) == "string" and shootKey ~= "" and code == shootKey then
		manualShoot()
		return
	end
	local speedKey = cfg["speed.keybind"]
	if type(speedKey) == "string" and speedKey ~= "" and code == speedKey then
		setConfig("speed.enabled", not cfg["speed.enabled"])
		refreshUI()
		markDirty()
		notify("Velocidad " .. (cfg["speed.enabled"] and "activado" or "desactivado"), cfg["speed.enabled"] and "on" or "off")
	end
end))

-- character lifecycle
local function onCharacterAdded(character)
	Runtime.charId += 1
	Runtime.diveScheduled = nil
	Runtime.diveLast = 0
	Runtime.tackleLast = 0
	Runtime.lastSprint = nil
	Runtime.lastPingValue = nil
	Runtime.pingAt = 0
	Runtime.gkClaimed = false
	Runtime.afkAt = 0
	Runtime.baseWalkSpeed = nil
	Runtime.burst = nil
	governorReset()
	Runtime.jerseyShirt = nil
	Runtime.jerseyColors = nil
	clearSensors()
	clearConstraint()
	destroyPingGui()
	if Runtime.highlight then
		Runtime.highlight.Enabled = false
	end
	if Runtime.ring then
		Runtime.ring.Transparency = 1
	end
	if Runtime.emoteTrack then
		pcall(function()
			Runtime.emoteTrack:Stop()
		end)
	end
	if Runtime.emoteAnim then
		pcall(function()
			Runtime.emoteAnim:Destroy()
		end)
	end
	Runtime.emoteTrack = nil
	Runtime.emoteAnim = nil
	task.defer(function()
		if not active then
			return
		end
		local root = character:WaitForChild("HumanoidRootPart", 6)
		if root then
			Runtime.spawnPos = root.Position
		end
		if cfg["jersey.enabled"] then
			applyJersey()
		end
		if cfg["ping.enabled"] then
			buildPingGui()
			updatePingGui()
		end
	end)
end

do
	local _, _, root = getCharacter()
	if root then
		Runtime.spawnPos = root.Position
		Runtime.charId = 1
	end
end
table.insert(connections, LocalPlayer.CharacterAdded:Connect(onCharacterAdded))

-- reset / panic / cleanup
resetConfig = function()
	for key, value in pairs(DEFAULTS) do
		cfg[key] = value
	end
	Runtime.lastSprint = nil
	Runtime.gkClaimed = false
	Runtime.lastPingValue = nil
	Runtime.diveScheduled = nil
	Runtime.burst = nil
	governorReset()
	local _, humanoid = getCharacter()
	if humanoid and Runtime.baseWalkSpeed then
		humanoid.WalkSpeed = Runtime.baseWalkSpeed
	end
	Runtime.baseWalkSpeed = nil
	setSprint(false)
	clearSensors()
	clearConstraint()
	removeJersey()
	destroyPingGui()
	if Runtime.highlight then
		Runtime.highlight.Enabled = false
	end
	if Runtime.ring then
		Runtime.ring.Transparency = 1
	end
	if Runtime.emoteTrack then
		pcall(function()
			Runtime.emoteTrack:Stop()
		end)
	end
	if Runtime.emoteAnim then
		pcall(function()
			Runtime.emoteAnim:Destroy()
		end)
	end
	Runtime.emoteTrack = nil
	Runtime.emoteAnim = nil
	applyMovingTheme()
	refreshUI()
	saveConfig()
	notify("Configuración reiniciada", "off")
end

panic = function()
	for key, value in pairs(DEFAULTS) do
		if type(value) == "boolean" and key:match("%.enabled$") then
			cfg[key] = false
		end
	end
	-- El bypass es la capa de seguridad: no entra en el apagado total.
	cfg["system.bypass"] = true
	local _, humanoid = getCharacter()
	if humanoid and Runtime.baseWalkSpeed then
		humanoid.WalkSpeed = Runtime.baseWalkSpeed
	end
	Runtime.baseWalkSpeed = nil
	Runtime.lastSprint = nil
	Runtime.diveScheduled = nil
	Runtime.lastPingValue = nil
	Runtime.burst = nil
	governorReset()
	setSprint(false)
	clearSensors()
	clearConstraint()
	removeJersey()
	destroyPingGui()
	if Runtime.highlight then
		Runtime.highlight.Enabled = false
	end
	if Runtime.ring then
		Runtime.ring.Transparency = 1
	end
	refreshUI()
	markDirty()
	notify("Módulos desactivados; bypass anti-cheat sigue activo", "danger")
end

cleanup = function()
	if cleaned then
		return
	end
	cleaned = true
	active = false
	Runtime.active = false
	guardActive = false
	UI.sliderDrag = nil
	for _, connection in ipairs(guardConnections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(guardConnections)
	-- Los hooks no se restauran: si otro script quedó encadenado debajo,
	-- restaurar acá lo borraría. guardActive=false los deja en pass-through.
	table.clear(guardRestores)
	table.clear(guardHooks)
	for key, value in pairs(DEFAULTS) do
		if type(value) == "boolean" and key:match("%.enabled$") then
			cfg[key] = false
		end
	end
	pcall(saveConfig)
	local _, humanoid = getCharacter()
	if humanoid and Runtime.baseWalkSpeed then
		humanoid.WalkSpeed = Runtime.baseWalkSpeed
	end
	Runtime.baseWalkSpeed = nil
	Runtime.lastSprint = nil
	Runtime.burst = nil
	Runtime.remoteLast = {}
	governorReset()
	setSprint(false)
	clearSensors()
	clearConstraint()
	removeJersey()
	destroyPingGui()
	if Runtime.highlight then
		pcall(function()
			Runtime.highlight:Destroy()
		end)
		Runtime.highlight = nil
	end
	if Runtime.ring then
		pcall(function()
			Runtime.ring:Destroy()
		end)
		Runtime.ring = nil
	end
	if Runtime.emoteTrack then
		pcall(function()
			Runtime.emoteTrack:Stop()
		end)
		Runtime.emoteTrack = nil
	end
	if Runtime.emoteAnim then
		pcall(function()
			Runtime.emoteAnim:Destroy()
		end)
		Runtime.emoteAnim = nil
	end
	for _, connection in ipairs(connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(connections)
	pcall(function()
		gui:Destroy()
	end)
	pcall(function()
		notifGui:Destroy()
	end)
	if env.OJailHub and env.OJailHub.destroy == cleanup then
		env.OJailHub = nil
	end
end

-- main loop: primer clamp antes del primer Heartbeat
local slowAccumulator = 0
updateMovement(1 / 60)
updateGovernor(1 / 60)
table.insert(connections, RunService.Heartbeat:Connect(function(deltaTime)
	if not active then
		return
	end
	updateMovement(deltaTime)
	updateGovernor(deltaTime)
	slowAccumulator += deltaTime
	if slowAccumulator < 0.05 then
		return
	end
	slowAccumulator = 0
	local now = os.clock()
	ensureSensors()
	updateDive(now)
	updateTackle(now)
	updateDribble(now)
	updateShoot(now)
	updateAutoGk(now)
	updateReachPull(now)
	updateAntiAfk(now)
	updatePing(now)
	if dirtyAt > 0 and now - dirtyAt > 2.5 then
		saveConfig()
	end
end))

env.OJailHub = {
	version = "1.1",
	destroy = cleanup,
	toggle = toggleWindow,
	config = cfg,
}

task.defer(function()
	if not active then
		return
	end
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local size = window.AbsoluteSize
	window.Position = UDim2.fromOffset(
		math.max((viewport.X - size.X) / 2, 0),
		math.max((viewport.Y - size.Y) / 2, 0)
	)
end)

task.delay(0.45, function()
	if active and not cleaned then
		notify("OJail Hub cargado · 19 módulos", "on")
	end
end)



