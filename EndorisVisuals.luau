--[[
    ╔══════════════════════════════════════════════════════════════════════╗
    ║                     ✦ TEMPO VISUALS • FTAP SUITE ✦                   ║
    ║            Fling Things And People (PlaceId: 6961824067)             ║
    ║                  UI Powered by WindUI (Footagesus)                   ║
    ╚══════════════════════════════════════════════════════════════════════╝

    Модули:
      • 40 категоризированных атмосферных пресетов ([Day], [Night], [Weather], [Retro], [Cyber], [Nature]) + витрина Quick Scenes Grid с плавным переходом
      • Объёмные 3D-Тучи и Облака: Terrain.Clouds, 8 пресетов туч, ветер GlobalWind, авто-окраска по солнцу, грозовые молнии и море облаков
      • Полная студия шейдеров: Future/ShadowMap рендер, PBR-блики, Эффект мокрой карты (Wet RTX), Skybox, Bloom, CC, Atmosphere, DOF, Soft/Motion Blur, Виньетка и Кино-фильтры
      • 3D Погода и Живая 3D-вода Океана FTAP с настоящими волнами (Terrain Water)
      • Кастомизация карты FTAP (Зима, Сакура, Киберпанк, Осень, Ядовитая яма, Неон-акценты)
      • Кастомизация луча граба FTAP (Скины, Градиент, Луч из руки, Подсветка схваченной цели, Сфера, 3D-Кольца/Цепь/Спираль)
      • Косметика персонажа (Крылья, Нимб, China Hat, Орбиты, Ауры, Трейлы, Следы-круги при ходьбе, Волна прыжка, Chams)
      • Эстетичная подсветка игроков (Highlights, Друзья, Теги дистанции, Плавный PCLD-индикатор)
      • Камера и HUD (FOV, Real First Person с руками, Растяг экрана, Cinema Bars, Прицел, Стеклянный HUD, FPS Boost)
      • Темы оформления WindUI + Сохранение и автозагрузка конфигов
]]

-- ============================================================================
-- 0. ОЧИСТКА ПРЕДЫДУЩЕГО ЗАПУСКА (RE-EXECUTION GUARD)
-- ============================================================================
local function getGlobalEnv()
	local ok, env = pcall(function()
		if type(getgenv) == "function" then
			return getgenv()
		end
		return nil
	end)
	if ok and type(env) == "table" then
		return env
	end
	if type(shared) == "table" then
		return shared
	end
	return _G
end

local GlobalEnv = getGlobalEnv()
if type(GlobalEnv.__TempoVisualsCleanup) == "function" then
	pcall(GlobalEnv.__TempoVisualsCleanup)
end

-- ============================================================================
-- 1. СЕРВИСЫ И ССЫЛКИ
-- ============================================================================
local cloneref = cloneref or clonereference or function(inst)
	return inst
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local CoreGui = cloneref(game:GetService("CoreGui"))
local Debris = game:GetService("Debris")

local lerpNum = math.lerp or function(a, b, t)
	return a + (b - a) * t
end
pcall(function()
	if not math.lerp then
		math.lerp = lerpNum
	end
end)

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	LocalPlayer = Players.LocalPlayer
end

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 10)
local FTAP_PLACE_ID = 6961824067
local IsFTAP = (game.PlaceId == FTAP_PLACE_ID) or (Workspace:FindFirstChild("Map") ~= nil and ReplicatedStorage:FindFirstChild("GrabEvents") ~= nil)

local function getSafeGuiParent()
	local ok, hui = pcall(function()
		if type(gethui) == "function" then
			return gethui()
		end
		return nil
	end)
	if ok and hui then
		return hui
	end
	local okCore, testFolder = pcall(function()
		local f = Instance.new("Folder")
		f.Name = "_TempoGuiCheck"
		f.Parent = CoreGui
		f:Destroy()
		return CoreGui
	end)
	if okCore and testFolder then
		return CoreGui
	end
	return PlayerGui
end

local SafeGuiParent = getSafeGuiParent()

-- ============================================================================
-- 2. ЗАГРУЗКА WINDUI (MODERN GLASS UI LIBRARY)
-- ============================================================================
local WindUI = nil
do
	local urls = {
		"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
		"https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
	}

	if GlobalEnv.__TempoMockWindUI then
		WindUI = GlobalEnv.__TempoMockWindUI
	else
		for _, url in ipairs(urls) do
			local ok, lib = pcall(function()
				return loadstring(game:HttpGet(url))()
			end)
			if ok and type(lib) == "table" and lib.CreateWindow then
				WindUI = lib
				break
			end
		end
	end

	if not WindUI then
		warn("[Tempo Visuals] Не удалось загрузить библиотеку WindUI. Проверьте подключение к интернету.")
		return
	end
end

-- ============================================================================
-- 3. СОСТОЯНИЕ И ОРИГИНАЛЬНЫЕ РЕЗЕРВНЫЕ КОПИИ
-- ============================================================================
local Connections = {}
local CreatedInstances = {}

local function trackConn(conn)
	if conn then
		table.insert(Connections, conn)
	end
	return conn
end

local function trackInst(inst)
	if inst then
		table.insert(CreatedInstances, inst)
	end
	return inst
end

local function safeDestroy(inst)
	if inst then
		pcall(function()
			inst:Destroy()
		end)
	end
end

-- Сохраняем исходное освещение игры (100% обратимый бэкап)
local OriginalLighting = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	ExposureCompensation = Lighting.ExposureCompensation,
	GeographicLatitude = Lighting.GeographicLatitude,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ColorShift_Top = Lighting.ColorShift_Top,
	ColorShift_Bottom = Lighting.ColorShift_Bottom,
	FogColor = Lighting.FogColor,
	FogStart = Lighting.FogStart,
	FogEnd = Lighting.FogEnd,
	GlobalShadows = Lighting.GlobalShadows,
	ShadowSoftness = Lighting.ShadowSoftness,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	Children = {},
}

for _, child in ipairs(Lighting:GetChildren()) do
	if not string.find(child.Name, "^_Tempo_") then
		OriginalLighting.Children[child] = {
			Enabled = (child:IsA("PostEffect") and child.Enabled or nil),
			Parent = Lighting,
		}
	end
end

local OriginalCamera = {
	FieldOfView = (Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView) or 70,
	MaxZoom = LocalPlayer.CameraMaxZoomDistance,
	MinZoom = LocalPlayer.CameraMinZoomDistance,
}

local Terrain = Workspace:FindFirstChildOfClass("Terrain")
local ExistingClouds = Terrain and Terrain:FindFirstChildOfClass("Clouds") or nil
local OriginalClouds = {
	Existed = (ExistingClouds ~= nil),
	Instance = ExistingClouds,
	Enabled = ExistingClouds and ExistingClouds.Enabled or true,
	Cover = ExistingClouds and ExistingClouds.Cover or 0.5,
	Density = ExistingClouds and ExistingClouds.Density or 0.5,
	Color = ExistingClouds and ExistingClouds.Color or Color3.fromRGB(255, 255, 255),
}
local OriginalWind = Vector3.zero
pcall(function()
	OriginalWind = Workspace.GlobalWind
end)
local OriginalTerrainWater = {
	WaterWaveSize = Terrain and Terrain.WaterWaveSize or 0.15,
	WaterWaveSpeed = Terrain and Terrain.WaterWaveSpeed or 10,
	WaterReflectance = Terrain and Terrain.WaterReflectance or 1,
	WaterTransparency = Terrain and Terrain.WaterTransparency or 0.3,
	WaterColor = Terrain and Terrain.WaterColor or Color3.fromRGB(12, 84, 92),
}

-- Главная таблица настроек всех визуалов
local State = {
	ActivePreset = "Стандарт (Сброс)",
	SmoothPresetTransition = true,

	-- Освещение и шейдеры
	CustomLighting = false,
	Fullbright = false,
	NoFog = false,
	FogColor = Lighting.FogColor,
	FogStart = Lighting.FogStart,
	FogEnd = math.max(3000, Lighting.FogEnd),
	FogEndDistance = 3000,
	FogColorOverride = Color3.fromRGB(200, 200, 200),
	FogDensityManual = false,
	FogColorManual = false,
	GlobalShadows = true,
	ClockTime = Lighting.ClockTime,
	TimeCycle = false,
	TimeCycleSpeed = 0.5,
	TimeCycleEnabled = false,
	TimeCycleLength = 10,
	Brightness = math.clamp(Lighting.Brightness, 1.0, 2.5),
	Exposure = Lighting.ExposureCompensation,
	ShadowSoftness = math.clamp(Lighting.ShadowSoftness, 0.1, 0.4),
	EnvDiffuse = Lighting.EnvironmentDiffuseScale,
	EnvSpecular = Lighting.EnvironmentSpecularScale,
	LightingTech = "Стандарт игры",
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ColorShiftTop = Lighting.ColorShift_Top,

	-- Сезоны и Живое Окружение (Environment Engine)
	SeasonsEnabled = false,
	CurrentSeason = "Winter",
	AutoSeasonCycle = false,
	AutoWeather = true,
	WeatherQuality = "Balanced",
	WindSlant = 8,
	RainDarkness = 0.35,

	-- Объёмные 3D-Тучи и Облака (Clouds)
	CloudsEnabled = false,
	CloudsHideAll = false,
	CloudsPreset = "Пушистые кучевые (Cumulus)",
	CloudsCover = 0.62,
	CloudsDensity = 0.55,
	CloudsColor = Color3.fromRGB(255, 255, 255),
	CloudsRainbow = false,
	CloudsRainbowSpeed = 0.8,
	CloudsDynamicTint = false,
	CloudsWindSpeed = 14,
	CloudsWindAngle = 45,
	LowCloudsEnabled = false,
	LowCloudsHeight = 2,
	LowCloudsOpacity = 0.45,
	StormLightningEnabled = false,
	StormLightningRate = 5,

	-- Skybox
	CustomSky = false,
	SkyPreset = "Dreamy Galaxy",
	CustomSkyId = "",
	StarCount = 3000,
	SunSize = 18,
	MoonSize = 11,

	-- Post-Effects
	BloomEnabled = false,
	BloomIntensity = 0.35,
	BloomSize = 36,
	BloomThreshold = 0.8,

	CCEnabled = false,
	CCSaturation = 0.15,
	CCContrast = 0.1,
	CCBrightness = 0,
	CCTint = Color3.fromRGB(255, 255, 255),

	AtmoEnabled = false,
	AtmoDensity = 0.3,
	AtmoHaze = 1.2,
	AtmoGlare = 0.15,
	AtmoColor = Color3.fromRGB(185, 195, 255),
	AtmoDecay = Color3.fromRGB(110, 95, 165),

	DOFEnabled = false,
	DOFFocusDistance = 35,
	DOFInFocusRadius = 25,
	DOFFarIntensity = 0.22,

	SunRaysEnabled = false,
	SunRaysIntensity = 0.08,
	SunRaysSpread = 0.85,

	MotionBlurEnabled = false,
	MotionBlurStrength = 6,
	SoftBlurEnabled = false,
	SoftBlurSize = 3,
	WetMapEnabled = false,
	WetMapReflectance = 0.28,
	VignetteEnabled = false,
	VignetteIntensity = 0.45,
	ScreenFilterEnabled = false,
	ScreenFilterStyle = "Warm Vintage",
	ScreenFilterAlpha = 0.14,

	-- Погода
	WeatherEnabled = false,
	WeatherType = "Снегопад (Snow)",
	WeatherRate = 500,
	WeatherRateManual = false,
	WeatherWind = 6,
	WeatherAutoColor = true,
	WeatherColor = Color3.fromRGB(230, 240, 255),

	-- Карта FTAP
	MapTheme = "Оригинал (Стандарт)",
	MapGrassColor = Color3.fromRGB(165, 140, 255),
	MapGroundColor = Color3.fromRGB(38, 40, 58),
	MapNeonAccents = false,
	OceanCustom = false,
	OceanColor = Color3.fromRGB(70, 185, 255),
	OceanRainbow = false,
	OceanMaterial = "Glass",
	DynamicWaterEnabled = false,
	NonSwimmableWater = false,
	WaterWaveSize = 0.55,
	WaterWaveSpeed = 14,
	WaterTransparency = 0.18,
	WaterColor = Color3.fromRGB(18, 96, 148),
	PoisonCustom = false,
	PoisonColor = Color3.fromRGB(155, 80, 255),

	-- Кастомизатор паллет (Pallet Customizer GIF Support V2)
	PalletCustomEnabled = false,
	PalletImageUrl = "", -- Ссылка или ID
	PalletText = "",
	PalletColor = Color3.fromRGB(234, 215, 198),
	PalletTransparent = true,
	PalletBorders = true,
	PalletOnlyMine = true,
	PalletAnim = nil,

	-- Атмосферные парящие частицы (Vibecode Ambient Particles)
	AmbientParticlesEnabled = false,
	AmbientParticlesRate = 28,
	AmbientParticlesColor = Color3.fromRGB(255, 185, 225),

	-- Луч граба FTAP (Grab Beam)
	GrabEnabled = true,
	GrabSkin = "Default",
	GrabColor1 = Color3.fromRGB(255, 150, 205),
	GrabColor2 = Color3.fromRGB(255, 255, 255),
	GrabRainbow = false,
	GrabRainbowSpeed = 1.0,
	GrabSyncServer = false,
	GrabWidth = 0.85,
	GrabTextureSpeed = 1.0,
	GrabCurve = 0,
	GrabLightEmission = 1.0,
	GrabTransparency = 0.15,
	GrabHandView = false,
	GrabHandSide = "Правая рука",
	GrabSoundMode = "Стандартный",
	GrabOrb = false,
	GrabOrbSize = 1.1,
	GrabPointLight = true,
	Grab3DEffect = false,
	Grab3DStyle = "Энергетические кольца",
	GrabSparks = false,
	GrabTargetHighlight = false,
	GrabWindEnabled = true,
	GrabWindStreams = 3,
	GrabSnapBurst = true,
	GrabSnapStyle = "Supernova Burst",

	-- Звуковое сопровождение (Soundscape)
	WindSoundEnabled = true,
	WindSoundVolume = 0.5,
	SnapSoundEnabled = false,

	-- Косметика персонажа
	CosmeticColor1 = Color3.fromRGB(145, 95, 255),
	CosmeticColor2 = Color3.fromRGB(56, 220, 255),
	CosmeticRainbow = false,

	WingsEnabled = false,
	WingsStyle = "Ангельские (Angel)",
	WingsScale = 1.0,
	WingsSpeed = 2.2,

	HaloEnabled = false,
	HaloStyle = "Кольцо света",

	ChinaHatEnabled = false,
	ChinaHatSize = 1.0,
	ChinaHatTransparency = 0.25,

	OrbsEnabled = false,
	OrbsCount = 4,
	OrbsSpeed = 1.8,

	AuraEnabled = false,
	AuraStyle = "Космические искры",

	TrailsEnabled = false,
	TrailLifetime = 0.65,

	JumpWaveEnabled = false,
	JumpRingsEnabled = true,
	JumpEffectStyle = "Quantum Leap",
	RingColor = Color3.fromRGB(145, 95, 255),
	RingRadius = 5.5,
	RingThickness = 0.14,
	GhostTrailEnabled = false,
	FootstepRipples = false,

	-- Idle VFX (бездействие) и Elemental Footsteps (следы от шагов)
	IdleTime = 0,
	IdleVFXEnabled = true,
	IdleParticleColor = Color3.fromRGB(255, 160, 24),
	IdleRuneFadeTime = 12,
	IdleAutoShaderColor = true,
	IdleHideOnBrightShaders = true,
	ElementalFootstepsEnabled = true,

	SelfChamsEnabled = false,
	SelfChamsMaterial = "ForceField",
	SelfChamsTransparency = 0.2,

	-- Подсветка игроков и PCLD (выключены по умолчанию для чистого запуска)
	ChamsEnabled = false,
	ChamsFillColor = Color3.fromRGB(135, 90, 255),
	ChamsOutlineColor = Color3.fromRGB(255, 255, 255),
	ChamsFriendColor = Color3.fromRGB(65, 240, 150),
	ChamsHighlightFriends = true,
	ChamsFillTrans = 0.65,
	ChamsOutlineTrans = 0.1,
	ChamsRainbow = false,
	ChamsAlwaysOnTop = true,
	NametagsEnabled = false,
	PalletGlowEnabled = false,

	PCLDEnabled = false,
	PCLDColor = Color3.fromRGB(0, 220, 255),
	PCLDGlow = true,

	-- Камера, Прицел и HUD
	VoidEffectEnabled = true,
	CustomFOV = false,
	FOVValue = 85,
	FOVSmoothness = true,
	OptifineZoomEnabled = true,
	OptifineZoomFOV = 30,
	ZoomKey = Enum.KeyCode.C,
	SpeedLinesKey = Enum.KeyCode.V,
	SpeedLinesActive = false,
	SpeedFOVEnabled = true,
	SpeedThreshold = 45,
	DisableRagdollBlur = true,
	RealFirstPerson = false,
	RFPArmTrans = 0.15,
	UnlockZoom = false,
	MaxZoom = 250,
	StretchEnabled = false,
	StretchRatio = 0.80,
	CinemaBars = false,

	CrosshairEnabled = false,
	CrosshairStyle = "Крест с точкой (Plus + Dot)",
	CrosshairSize = 10,
	CrosshairThickness = 2,
	CrosshairGap = 5,
	CrosshairSpinSpeed = 90,
	CrosshairColor = Color3.fromRGB(145, 110, 255),
	CrosshairRainbow = false,
	HideMouseIcon = false,

	HUDEnabled = true,
	HUDPosition = "Сверху справа",
	HUDColor = Color3.fromRGB(130, 90, 255),
	HUDRainbow = false,

	FPSBoost = false,
}

-- ============================================================================
-- 4. КАСТОМНЫЕ ТЕМЫ TEMPO ДЛЯ WINDUI
-- ============================================================================
pcall(function()
	WindUI:AddTheme({
		Name = "Tempo Aurora",
		Accent = WindUI:Gradient({
			["0"] = { Color = Color3.fromHex("#7C3AED"), Transparency = 0 },
			["100"] = { Color = Color3.fromHex("#06B6D4"), Transparency = 0 },
		}, { Rotation = 45 }),
		Dialog = Color3.fromHex("#131629"),
		Outline = Color3.fromHex("#8B5CF6"),
		Text = Color3.fromHex("#F4F6FF"),
		Placeholder = Color3.fromHex("#8A94B8"),
		Background = Color3.fromHex("#0B0E1A"),
		Button = Color3.fromHex("#6D28D9"),
		Icon = Color3.fromHex("#38BDF8"),
		Toggle = Color3.fromHex("#8B5CF6"),
		Slider = Color3.fromHex("#06B6D4"),
		Checkbox = Color3.fromHex("#8B5CF6"),
		PanelBackground = Color3.fromHex("#181D35"),
		PanelBackgroundTransparency = 0.85,
		ElementBackground = Color3.fromHex("#171C30"),
		ElementBackgroundTransparency = 0.08,
	})

	WindUI:AddTheme({
		Name = "Tempo Sakura",
		Accent = WindUI:Gradient({
			["0"] = { Color = Color3.fromHex("#EC4899"), Transparency = 0 },
			["100"] = { Color = Color3.fromHex("#FB7185"), Transparency = 0 },
		}, { Rotation = 45 }),
		Dialog = Color3.fromHex("#241122"),
		Outline = Color3.fromHex("#F472B6"),
		Text = Color3.fromHex("#FFF1F7"),
		Placeholder = Color3.fromHex("#C985A8"),
		Background = Color3.fromHex("#140914"),
		Button = Color3.fromHex("#DB2777"),
		Icon = Color3.fromHex("#F472B6"),
		Toggle = Color3.fromHex("#EC4899"),
		Slider = Color3.fromHex("#FB7185"),
		Checkbox = Color3.fromHex("#EC4899"),
		PanelBackground = Color3.fromHex("#2D152B"),
		PanelBackgroundTransparency = 0.85,
		ElementBackground = Color3.fromHex("#281426"),
		ElementBackgroundTransparency = 0.08,
	})

	WindUI:AddTheme({
		Name = "Tempo Cyber",
		Accent = WindUI:Gradient({
			["0"] = { Color = Color3.fromHex("#00F5D4"), Transparency = 0 },
			["100"] = { Color = Color3.fromHex("#00BBF9"), Transparency = 0 },
		}, { Rotation = 45 }),
		Dialog = Color3.fromHex("#0B1E26"),
		Outline = Color3.fromHex("#00F5D4"),
		Text = Color3.fromHex("#E6FFFA"),
		Placeholder = Color3.fromHex("#5CA4A9"),
		Background = Color3.fromHex("#061015"),
		Button = Color3.fromHex("#00A896"),
		Icon = Color3.fromHex("#00F5D4"),
		Toggle = Color3.fromHex("#00F5D4"),
		Slider = Color3.fromHex("#00BBF9"),
		Checkbox = Color3.fromHex("#00F5D4"),
		PanelBackground = Color3.fromHex("#0E2730"),
		PanelBackgroundTransparency = 0.85,
		ElementBackground = Color3.fromHex("#0F242C"),
		ElementBackgroundTransparency = 0.08,
	})
end)

-- ============================================================================
-- 5. МОДУЛЬ ШЕЙДЕРОВ, НЕБА И ОСВЕЩЕНИЯ (ATMOSPHERE STUDIO)
-- ============================================================================
local SKYBOX_CATALOG = {
	["Clear Day"] = {
		Bk = "rbxassetid://323494035",
		Dn = "rbxassetid://323494368",
		Ft = "rbxassetid://323494130",
		Lf = "rbxassetid://323494252",
		Rt = "rbxassetid://323494067",
		Up = "rbxassetid://323493360",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Dreamy Galaxy"] = {
		Bk = "rbxassetid://8995816670",
		Dn = "rbxassetid://8995686153",
		Ft = "rbxassetid://8995816670",
		Lf = "rbxassetid://8995816670",
		Rt = "rbxassetid://8995816670",
		Up = "rbxassetid://8995814929",
		Sun = "rbxassetid://8923082571",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Overcast Rain"] = {
		Bk = "rbxassetid://9544505500",
		Dn = "rbxassetid://9544547905",
		Ft = "rbxassetid://9544504852",
		Lf = "rbxassetid://9544547694",
		Rt = "rbxassetid://9544547542",
		Up = "rbxassetid://9544547398",
		Sun = "rbxassetid://8923082571",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Evening Clouds"] = {
		Bk = "rbxassetid://1289067181",
		Dn = "rbxassetid://1289084895",
		Ft = "rbxassetid://1289065660",
		Lf = "rbxassetid://1289065992",
		Rt = "rbxassetid://1289066325",
		Up = "rbxassetid://1289076870",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Nebula Space"] = {
		Bk = "rbxassetid://159454299",
		Dn = "rbxassetid://159454296",
		Ft = "rbxassetid://159454293",
		Lf = "rbxassetid://159454286",
		Rt = "rbxassetid://159454300",
		Up = "rbxassetid://159454288",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Pink Galaxy"] = {
		Bk = "rbxassetid://1289067181",
		Dn = "rbxassetid://1289084895",
		Ft = "rbxassetid://1289065660",
		Lf = "rbxassetid://1289065992",
		Rt = "rbxassetid://1289066325",
		Up = "rbxassetid://1289076870",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Blue Space"] = {
		Bk = "rbxassetid://159454299",
		Dn = "rbxassetid://159454296",
		Ft = "rbxassetid://159454293",
		Lf = "rbxassetid://159454286",
		Rt = "rbxassetid://159454300",
		Up = "rbxassetid://159454288",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Cloudy Soft"] = {
		Bk = "rbxassetid://323494035",
		Dn = "rbxassetid://323494368",
		Ft = "rbxassetid://323494130",
		Lf = "rbxassetid://323494252",
		Rt = "rbxassetid://323494067",
		Up = "rbxassetid://323493360",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Sunset Horizon"] = {
		Bk = "rbxassetid://1289067181",
		Dn = "rbxassetid://1289084895",
		Ft = "rbxassetid://1289065660",
		Lf = "rbxassetid://1289065992",
		Rt = "rbxassetid://1289066325",
		Up = "rbxassetid://1289076870",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Purple Void"] = {
		Bk = "rbxassetid://8995816670",
		Dn = "rbxassetid://8995686153",
		Ft = "rbxassetid://8995816670",
		Lf = "rbxassetid://8995816670",
		Rt = "rbxassetid://8995816670",
		Up = "rbxassetid://8995814929",
		Sun = "rbxassetid://8923082571",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Starry Night"] = {
		Bk = "rbxassetid://159454299",
		Dn = "rbxassetid://159454296",
		Ft = "rbxassetid://159454293",
		Lf = "rbxassetid://159454286",
		Rt = "rbxassetid://159454300",
		Up = "rbxassetid://159454288",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Blossom"] = {
		Bk = "rbxassetid://271042516",
		Dn = "rbxassetid://271077243",
		Ft = "rbxassetid://271042556",
		Lf = "rbxassetid://271042310",
		Rt = "rbxassetid://271042467",
		Up = "rbxassetid://271077958",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Arctic"] = {
		Bk = "rbxassetid://225469390",
		Dn = "rbxassetid://225469395",
		Ft = "rbxassetid://225469403",
		Lf = "rbxassetid://225469450",
		Rt = "rbxassetid://225469471",
		Up = "rbxassetid://225469481",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Midnight"] = {
		Bk = "rbxassetid://12064107",
		Dn = "rbxassetid://12064152",
		Ft = "rbxassetid://12064121",
		Lf = "rbxassetid://12063984",
		Rt = "rbxassetid://12064115",
		Up = "rbxassetid://12064131",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Stylized"] = {
		Bk = "rbxassetid://18351376859",
		Dn = "rbxassetid://18351374919",
		Ft = "rbxassetid://18351376800",
		Lf = "rbxassetid://18351376469",
		Rt = "rbxassetid://18351376457",
		Up = "rbxassetid://18351377189",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Overcast"] = {
		Bk = "rbxassetid://4498828382",
		Dn = "rbxassetid://4498828812",
		Ft = "rbxassetid://4498829917",
		Lf = "rbxassetid://4498830911",
		Rt = "rbxassetid://4498830417",
		Up = "rbxassetid://4498831746",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Frostfall"] = {
		Bk = "rbxassetid://155657655",
		Dn = "rbxassetid://155674246",
		Ft = "rbxassetid://155657609",
		Lf = "rbxassetid://155657671",
		Rt = "rbxassetid://155657619",
		Up = "rbxassetid://155674931",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
	["Default Sky"] = {
		Bk = "rbxasset://textures/sky/sky512_bk.tex",
		Dn = "rbxasset://textures/sky/sky512_dn.tex",
		Ft = "rbxasset://textures/sky/sky512_ft.tex",
		Lf = "rbxasset://textures/sky/sky512_lf.tex",
		Rt = "rbxasset://textures/sky/sky512_rt.tex",
		Up = "rbxasset://textures/sky/sky512_up.tex",
		Sun = "rbxasset://sky/sun.jpg",
		Moon = "rbxasset://sky/moon.jpg",
	},
}

pcall(function()
	Lighting.GlobalShadows = true
end)

local PRESETS = {
	-- ========================================================================
	-- [Day] ДНЕВНЫЕ СЦЕНЫ (8 ПРЕСЕТОВ)
	-- ========================================================================
	["[Day] Bright Morning"] = {
		ClockTime = 9.4,
		Brightness = 2.05,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.65,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(108, 116, 132),
		OutdoorAmbient = Color3.fromRGB(158, 170, 188),
		ColorShiftTop = Color3.fromRGB(255, 246, 232),
		ColorShiftBottom = Color3.fromRGB(118, 128, 146),
		FogColor = Color3.fromRGB(204, 224, 248),
		FogStart = 360,
		FogEnd = 6800,
		ShadowSoftness = 0.18,
		Sky = "Clear Day",
		StarCount = 0,
		Clouds = { Cover = 0.42, Density = 0.28, Color = Color3.fromRGB(255, 255, 255) },
		Bloom = { Enabled = true, Intensity = 0.22, Size = 32, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.08, Contrast = 0.08, Brightness = 0.01, Tint = Color3.fromRGB(255, 248, 242) },
		Atmo = { Enabled = true, Density = 0.18, Haze = 0.65, Glare = 0.12, Color = Color3.fromRGB(198, 224, 252), Decay = Color3.fromRGB(142, 182, 224) },
		SunRays = { Enabled = true, Intensity = 0.06, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Day] Golden Hour"] = {
		ClockTime = 17.3,
		Brightness = 2.15,
		Exposure = 0.14,
		EnvDiffuse = 0.30,
		EnvSpecular = 0.78,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(116, 98, 104),
		OutdoorAmbient = Color3.fromRGB(162, 132, 126),
		ColorShiftTop = Color3.fromRGB(255, 174, 98),
		ColorShiftBottom = Color3.fromRGB(108, 88, 98),
		FogColor = Color3.fromRGB(224, 178, 148),
		FogStart = 300,
		FogEnd = 5800,
		ShadowSoftness = 0.22,
		Sky = "Sunset Horizon",
		StarCount = 1200,
		Clouds = { Cover = 0.58, Density = 0.42, Color = Color3.fromRGB(255, 184, 142) },
		Bloom = { Enabled = true, Intensity = 0.32, Size = 34, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.12, Contrast = 0.11, Brightness = 0.02, Tint = Color3.fromRGB(255, 232, 214) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.05, Glare = 0.22, Color = Color3.fromRGB(232, 182, 148), Decay = Color3.fromRGB(168, 114, 98) },
		SunRays = { Enabled = true, Intensity = 0.09, Spread = 0.92 },
		DOF = { Enabled = false },
	},
	["[Day] Pacific Coast"] = {
		ClockTime = 13.6,
		Brightness = 2.15,
		Exposure = 0.12,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.75,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(98, 118, 138),
		OutdoorAmbient = Color3.fromRGB(144, 174, 198),
		ColorShiftTop = Color3.fromRGB(218, 246, 255),
		ColorShiftBottom = Color3.fromRGB(92, 116, 138),
		FogColor = Color3.fromRGB(186, 228, 246),
		FogStart = 340,
		FogEnd = 6400,
		ShadowSoftness = 0.20,
		Sky = "Stylized",
		StarCount = 0,
		Clouds = { Cover = 0.48, Density = 0.30, Color = Color3.fromRGB(244, 252, 255) },
		Bloom = { Enabled = true, Intensity = 0.26, Size = 28, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.10, Brightness = 0.01, Tint = Color3.fromRGB(236, 250, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.85, Glare = 0.16, Color = Color3.fromRGB(178, 226, 248), Decay = Color3.fromRGB(112, 178, 214) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.88 },
		DOF = { Enabled = false },
	},
	["[Day] RTX Realistic Midday"] = {
		ClockTime = 11.2,
		Brightness = 2.25,
		Exposure = 0.16,
		EnvDiffuse = 0.35,
		EnvSpecular = 0.85,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(98, 106, 122),
		OutdoorAmbient = Color3.fromRGB(142, 152, 172),
		ColorShiftTop = Color3.fromRGB(255, 248, 238),
		ColorShiftBottom = Color3.fromRGB(88, 94, 108),
		FogColor = Color3.fromRGB(210, 228, 250),
		FogStart = 320,
		FogEnd = 6800,
		ShadowSoftness = 0.16,
		Sky = "Stylized",
		StarCount = 0,
		Clouds = { Cover = 0.66, Density = 0.34, Color = Color3.fromRGB(255, 255, 255) },
		Bloom = { Enabled = true, Intensity = 0.26, Size = 26, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = -0.04, Contrast = 0.14, Brightness = 0.01, Tint = Color3.fromRGB(248, 250, 255) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 0.75, Glare = 0.20, Color = Color3.fromRGB(186, 222, 255), Decay = Color3.fromRGB(112, 162, 210) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.88 },
		DOF = { Enabled = true, FocusDistance = 32, InFocusRadius = 30, FarIntensity = 0.14 },
	},
	["[Day] Pastel Dream"] = {
		ClockTime = 15.8,
		Brightness = 1.95,
		Exposure = 0.10,
		EnvDiffuse = 0.30,
		EnvSpecular = 0.62,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(134, 124, 148),
		OutdoorAmbient = Color3.fromRGB(176, 164, 194),
		ColorShiftTop = Color3.fromRGB(255, 214, 244),
		ColorShiftBottom = Color3.fromRGB(132, 128, 158),
		FogColor = Color3.fromRGB(234, 212, 246),
		FogStart = 320,
		FogEnd = 6000,
		ShadowSoftness = 0.30,
		Sky = "Blossom",
		StarCount = 1500,
		Clouds = { Cover = 0.56, Density = 0.36, Color = Color3.fromRGB(255, 224, 246) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 36, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.10, Contrast = 0.06, Brightness = 0.02, Tint = Color3.fromRGB(252, 240, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 1.0, Glare = 0.14, Color = Color3.fromRGB(236, 210, 248), Decay = Color3.fromRGB(192, 182, 232) },
		SunRays = { Enabled = true, Intensity = 0.06, Spread = 0.85 },
		DOF = { Enabled = false },
	},
	["[Day] Mediterranean Sun"] = {
		ClockTime = 14.4,
		Brightness = 2.20,
		Exposure = 0.14,
		EnvDiffuse = 0.30,
		EnvSpecular = 0.72,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(114, 112, 118),
		OutdoorAmbient = Color3.fromRGB(168, 160, 154),
		ColorShiftTop = Color3.fromRGB(255, 232, 196),
		ColorShiftBottom = Color3.fromRGB(112, 108, 118),
		FogColor = Color3.fromRGB(214, 226, 242),
		FogStart = 350,
		FogEnd = 6600,
		ShadowSoftness = 0.18,
		Sky = "Clear Day",
		StarCount = 0,
		Clouds = { Cover = 0.36, Density = 0.24, Color = Color3.fromRGB(255, 252, 246) },
		Bloom = { Enabled = true, Intensity = 0.24, Size = 28, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.12, Contrast = 0.10, Brightness = 0.01, Tint = Color3.fromRGB(255, 244, 232) },
		Atmo = { Enabled = true, Density = 0.18, Haze = 0.70, Glare = 0.15, Color = Color3.fromRGB(206, 224, 246), Decay = Color3.fromRGB(154, 184, 218) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Day] Crisp Alpine"] = {
		ClockTime = 10.6,
		Brightness = 2.15,
		Exposure = 0.12,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.76,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(116, 128, 148),
		OutdoorAmbient = Color3.fromRGB(162, 178, 202),
		ColorShiftTop = Color3.fromRGB(228, 242, 255),
		ColorShiftBottom = Color3.fromRGB(112, 126, 148),
		FogColor = Color3.fromRGB(212, 228, 248),
		FogStart = 380,
		FogEnd = 7200,
		ShadowSoftness = 0.20,
		Sky = "Arctic",
		StarCount = 0,
		Clouds = { Cover = 0.44, Density = 0.30, Color = Color3.fromRGB(248, 252, 255) },
		Bloom = { Enabled = true, Intensity = 0.24, Size = 28, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.04, Contrast = 0.11, Brightness = 0.01, Tint = Color3.fromRGB(240, 248, 255) },
		Atmo = { Enabled = true, Density = 0.18, Haze = 0.80, Glare = 0.12, Color = Color3.fromRGB(210, 228, 250), Decay = Color3.fromRGB(162, 192, 226) },
		SunRays = { Enabled = true, Intensity = 0.05, Spread = 0.82 },
		DOF = { Enabled = false },
	},
	["[Day] Sunset Inari"] = {
		ClockTime = 6.8,
		Brightness = 2.15,
		Exposure = 0.14,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.68,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(114, 96, 106),
		OutdoorAmbient = Color3.fromRGB(156, 124, 132),
		ColorShiftTop = Color3.fromRGB(248, 148, 82),
		ColorShiftBottom = Color3.fromRGB(106, 88, 100),
		FogColor = Color3.fromRGB(212, 162, 148),
		FogStart = 280,
		FogEnd = 5800,
		ShadowSoftness = 0.20,
		Sky = "Evening Clouds",
		StarCount = 2200,
		Clouds = { Cover = 0.56, Density = 0.40, Color = Color3.fromRGB(255, 168, 138) },
		Bloom = { Enabled = true, Intensity = 0.28, Size = 36, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.12, Contrast = 0.10, Brightness = 0.01, Tint = Color3.fromRGB(255, 232, 222) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.0, Glare = 0.18, Color = Color3.fromRGB(218, 164, 146), Decay = Color3.fromRGB(156, 106, 108) },
		SunRays = { Enabled = true, Intensity = 0.08, Spread = 0.92 },
		DOF = { Enabled = false },
	},

	-- ========================================================================
	-- [Night] НОЧНЫЕ И КОСМИЧЕСКИЕ СЦЕНЫ (8 ПРЕСЕТОВ)
	-- ========================================================================
	["[Night] Tempo Aurora"] = {
		ClockTime = 19.4,
		Brightness = 1.95,
		Exposure = 0.16,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.70,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(92, 92, 128),
		OutdoorAmbient = Color3.fromRGB(118, 122, 168),
		ColorShiftTop = Color3.fromRGB(152, 122, 255),
		ColorShiftBottom = Color3.fromRGB(84, 88, 132),
		FogColor = Color3.fromRGB(92, 88, 142),
		FogStart = 280,
		FogEnd = 6200,
		ShadowSoftness = 0.26,
		Sky = "Dreamy Galaxy",
		StarCount = 4800,
		Clouds = { Cover = 0.50, Density = 0.34, Color = Color3.fromRGB(124, 198, 238) },
		Bloom = { Enabled = true, Intensity = 0.36, Size = 36, Threshold = 0.84 },
		CC = { Enabled = true, Saturation = 0.20, Contrast = 0.12, Brightness = 0.02, Tint = Color3.fromRGB(232, 226, 255) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.0, Glare = 0.14, Color = Color3.fromRGB(96, 84, 168), Decay = Color3.fromRGB(68, 104, 156) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Deep Space"] = {
		ClockTime = 23.4,
		Brightness = 1.75,
		Exposure = 0.14,
		EnvDiffuse = 0.25,
		EnvSpecular = 0.70,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(84, 86, 118),
		OutdoorAmbient = Color3.fromRGB(106, 110, 152),
		ColorShiftTop = Color3.fromRGB(118, 132, 245),
		ColorShiftBottom = Color3.fromRGB(80, 82, 112),
		FogColor = Color3.fromRGB(64, 68, 108),
		FogStart = 320,
		FogEnd = 6800,
		ShadowSoftness = 0.26,
		Sky = "Midnight",
		StarCount = 5000,
		Bloom = { Enabled = true, Intensity = 0.34, Size = 34, Threshold = 0.85 },
		CC = { Enabled = true, Saturation = 0.16, Contrast = 0.12, Brightness = 0.02, Tint = Color3.fromRGB(224, 230, 255) },
		Atmo = { Enabled = true, Density = 0.18, Haze = 0.85, Glare = 0.08, Color = Color3.fromRGB(72, 76, 128), Decay = Color3.fromRGB(54, 58, 98) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Midnight City"] = {
		ClockTime = 0.6,
		Brightness = 1.80,
		Exposure = 0.14,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.78,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(86, 92, 122),
		OutdoorAmbient = Color3.fromRGB(112, 120, 158),
		ColorShiftTop = Color3.fromRGB(108, 168, 255),
		ColorShiftBottom = Color3.fromRGB(82, 86, 118),
		FogColor = Color3.fromRGB(68, 82, 124),
		FogStart = 280,
		FogEnd = 5400,
		ShadowSoftness = 0.24,
		Sky = "Starry Night",
		StarCount = 4200,
		Clouds = { Cover = 0.44, Density = 0.32, Color = Color3.fromRGB(88, 108, 156) },
		Bloom = { Enabled = true, Intensity = 0.36, Size = 34, Threshold = 0.84 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.13, Brightness = 0.02, Tint = Color3.fromRGB(222, 234, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.95, Glare = 0.10, Color = Color3.fromRGB(74, 92, 142), Decay = Color3.fromRGB(58, 70, 112) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Dreamy Galaxy"] = {
		ClockTime = 21.5,
		Brightness = 1.90,
		Exposure = 0.14,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.68,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(98, 94, 134),
		OutdoorAmbient = Color3.fromRGB(128, 124, 172),
		ColorShiftTop = Color3.fromRGB(176, 148, 255),
		ColorShiftBottom = Color3.fromRGB(86, 84, 122),
		FogColor = Color3.fromRGB(118, 104, 166),
		FogStart = 300,
		FogEnd = 6500,
		ShadowSoftness = 0.28,
		Sky = "Dreamy Galaxy",
		StarCount = 4600,
		SoftBlur = 1.2,
		Bloom = { Enabled = true, Intensity = 0.35, Size = 36, Threshold = 0.84 },
		CC = { Enabled = true, Saturation = 0.20, Contrast = 0.11, Brightness = 0.02, Tint = Color3.fromRGB(238, 228, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.90, Glare = 0.10, Color = Color3.fromRGB(124, 106, 178), Decay = Color3.fromRGB(88, 78, 138) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Velvet Moonlight"] = {
		ClockTime = 22.8,
		Brightness = 1.80,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.72,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(90, 96, 124),
		OutdoorAmbient = Color3.fromRGB(118, 128, 162),
		ColorShiftTop = Color3.fromRGB(182, 204, 255),
		ColorShiftBottom = Color3.fromRGB(82, 88, 114),
		FogColor = Color3.fromRGB(88, 102, 138),
		FogStart = 300,
		FogEnd = 6000,
		ShadowSoftness = 0.30,
		Sky = "Midnight",
		StarCount = 3800,
		Clouds = { Cover = 0.38, Density = 0.26, Color = Color3.fromRGB(142, 160, 204) },
		Bloom = { Enabled = true, Intensity = 0.28, Size = 32, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = -0.06, Contrast = 0.10, Brightness = 0.02, Tint = Color3.fromRGB(226, 236, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.95, Glare = 0.08, Color = Color3.fromRGB(96, 112, 152), Decay = Color3.fromRGB(70, 82, 118) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Astral Nebula"] = {
		ClockTime = 20.8,
		Brightness = 1.85,
		Exposure = 0.14,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.70,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(96, 86, 128),
		OutdoorAmbient = Color3.fromRGB(124, 110, 166),
		ColorShiftTop = Color3.fromRGB(192, 118, 255),
		ColorShiftBottom = Color3.fromRGB(86, 80, 118),
		FogColor = Color3.fromRGB(96, 78, 144),
		FogStart = 290,
		FogEnd = 6400,
		ShadowSoftness = 0.26,
		Sky = "Purple Void",
		StarCount = 5000,
		Bloom = { Enabled = true, Intensity = 0.36, Size = 36, Threshold = 0.84 },
		CC = { Enabled = true, Saturation = 0.22, Contrast = 0.12, Brightness = 0.02, Tint = Color3.fromRGB(240, 222, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.95, Glare = 0.12, Color = Color3.fromRGB(112, 84, 168), Decay = Color3.fromRGB(76, 62, 124) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Starlight Oasis"] = {
		ClockTime = 1.8,
		Brightness = 1.85,
		Exposure = 0.14,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.72,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(84, 102, 124),
		OutdoorAmbient = Color3.fromRGB(108, 134, 162),
		ColorShiftTop = Color3.fromRGB(98, 218, 245),
		ColorShiftBottom = Color3.fromRGB(80, 92, 114),
		FogColor = Color3.fromRGB(68, 108, 136),
		FogStart = 300,
		FogEnd = 5800,
		ShadowSoftness = 0.26,
		Sky = "Blue Space",
		StarCount = 4500,
		Bloom = { Enabled = true, Intensity = 0.32, Size = 32, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.11, Brightness = 0.02, Tint = Color3.fromRGB(220, 246, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.90, Glare = 0.10, Color = Color3.fromRGB(74, 122, 152), Decay = Color3.fromRGB(54, 88, 118) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Night] Firefly Glade"] = {
		ClockTime = 20.2,
		Brightness = 1.80,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.65,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(86, 102, 98),
		OutdoorAmbient = Color3.fromRGB(112, 134, 126),
		ColorShiftTop = Color3.fromRGB(164, 232, 178),
		ColorShiftBottom = Color3.fromRGB(80, 90, 94),
		FogColor = Color3.fromRGB(78, 106, 102),
		FogStart = 260,
		FogEnd = 5200,
		ShadowSoftness = 0.28,
		Sky = "Starry Night",
		StarCount = 4200,
		AmbientParticles = true,
		Bloom = { Enabled = true, Intensity = 0.34, Size = 34, Threshold = 0.85 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.10, Brightness = 0.02, Tint = Color3.fromRGB(228, 250, 236) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.05, Glare = 0.10, Color = Color3.fromRGB(86, 118, 112), Decay = Color3.fromRGB(64, 88, 92) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},

	-- ========================================================================
	-- [Weather] ПОГОДНЫЕ И АТМОСФЕРНЫЕ СЦЕНЫ (8 ПРЕСЕТОВ)
	-- ========================================================================
	["[Weather] Winter Frost"] = {
		ClockTime = 11.4,
		Brightness = 2.05,
		Exposure = 0.12,
		EnvDiffuse = 0.34,
		EnvSpecular = 0.76,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(128, 146, 174),
		OutdoorAmbient = Color3.fromRGB(168, 190, 218),
		ColorShiftTop = Color3.fromRGB(214, 236, 255),
		ColorShiftBottom = Color3.fromRGB(136, 158, 188),
		FogColor = Color3.fromRGB(216, 232, 250),
		FogStart = 260,
		FogEnd = 4600,
		ShadowSoftness = 0.32,
		Sky = "Frostfall",
		StarCount = 0,
		Clouds = { Cover = 0.74, Density = 0.52, Color = Color3.fromRGB(228, 240, 255) },
		Bloom = { Enabled = true, Intensity = 0.32, Size = 34, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = -0.12, Contrast = 0.10, Brightness = 0.02, Tint = Color3.fromRGB(236, 246, 255) },
		Atmo = { Enabled = true, Density = 0.26, Haze = 1.25, Glare = 0.14, Color = Color3.fromRGB(218, 234, 252), Decay = Color3.fromRGB(178, 202, 230) },
		SunRays = { Enabled = true, Intensity = 0.05, Spread = 0.82 },
		DOF = { Enabled = false },
	},
	["[Weather] Stormy Thunder"] = {
		ClockTime = 15.2,
		Brightness = 1.70,
		Exposure = 0.12,
		EnvDiffuse = 0.30,
		EnvSpecular = 0.82,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(88, 94, 114),
		OutdoorAmbient = Color3.fromRGB(112, 120, 142),
		ColorShiftTop = Color3.fromRGB(124, 146, 184),
		ColorShiftBottom = Color3.fromRGB(80, 86, 104),
		FogColor = Color3.fromRGB(98, 108, 128),
		FogStart = 240,
		FogEnd = 4200,
		ShadowSoftness = 0.36,
		Sky = "Overcast",
		StarCount = 0,
		Clouds = { Cover = 0.92, Density = 0.86, Color = Color3.fromRGB(76, 86, 108) },
		Lightning = true,
		Bloom = { Enabled = true, Intensity = 0.32, Size = 32, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = -0.20, Contrast = 0.13, Brightness = 0.01, Tint = Color3.fromRGB(212, 224, 246) },
		Atmo = { Enabled = true, Density = 0.26, Haze = 1.30, Glare = 0.08, Color = Color3.fromRGB(96, 106, 128), Decay = Color3.fromRGB(72, 80, 100) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Weather] Rainy Overcast"] = {
		ClockTime = 10.5,
		Brightness = 1.75,
		Exposure = 0.12,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.72,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(122, 132, 150),
		OutdoorAmbient = Color3.fromRGB(138, 148, 168),
		ColorShiftTop = Color3.fromRGB(176, 190, 212),
		ColorShiftBottom = Color3.fromRGB(102, 110, 126),
		FogColor = Color3.fromRGB(168, 178, 194),
		FogStart = 250,
		FogEnd = 4400,
		ShadowSoftness = 0.38,
		Sky = "Overcast",
		StarCount = 0,
		Clouds = { Cover = 0.86, Density = 0.72, Color = Color3.fromRGB(154, 164, 182) },
		Bloom = { Enabled = true, Intensity = 0.22, Size = 24, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.18, Contrast = 0.10, Brightness = 0.01, Tint = Color3.fromRGB(220, 230, 250) },
		Atmo = { Enabled = true, Density = 0.25, Haze = 1.20, Glare = 0.12, Color = Color3.fromRGB(168, 178, 194), Decay = Color3.fromRGB(142, 152, 170) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Weather] Arctic Blizzard"] = {
		ClockTime = 12.6,
		Brightness = 1.95,
		Exposure = 0.12,
		EnvDiffuse = 0.36,
		EnvSpecular = 0.70,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(138, 154, 178),
		OutdoorAmbient = Color3.fromRGB(174, 192, 216),
		ColorShiftTop = Color3.fromRGB(226, 240, 255),
		ColorShiftBottom = Color3.fromRGB(148, 166, 190),
		FogColor = Color3.fromRGB(226, 238, 252),
		FogStart = 180,
		FogEnd = 2800,
		ShadowSoftness = 0.36,
		Sky = "Arctic",
		StarCount = 0,
		Clouds = { Cover = 0.90, Density = 0.78, Color = Color3.fromRGB(236, 244, 255) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 34, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.22, Contrast = 0.09, Brightness = 0.02, Tint = Color3.fromRGB(238, 246, 255) },
		Atmo = { Enabled = true, Density = 0.32, Haze = 1.60, Glare = 0.16, Color = Color3.fromRGB(228, 238, 252), Decay = Color3.fromRGB(196, 212, 234) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Weather] Misty Harbor"] = {
		ClockTime = 8.0,
		Brightness = 1.85,
		Exposure = 0.10,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.68,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(124, 134, 148),
		OutdoorAmbient = Color3.fromRGB(152, 164, 180),
		ColorShiftTop = Color3.fromRGB(208, 224, 240),
		ColorShiftBottom = Color3.fromRGB(116, 126, 140),
		FogColor = Color3.fromRGB(196, 208, 222),
		FogStart = 200,
		FogEnd = 3200,
		ShadowSoftness = 0.34,
		Sky = "Cloudy Soft",
		StarCount = 0,
		Clouds = { Cover = 0.78, Density = 0.56, Color = Color3.fromRGB(218, 228, 238) },
		Bloom = { Enabled = true, Intensity = 0.24, Size = 30, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.14, Contrast = 0.08, Brightness = 0.01, Tint = Color3.fromRGB(234, 242, 250) },
		Atmo = { Enabled = true, Density = 0.28, Haze = 1.45, Glare = 0.12, Color = Color3.fromRGB(198, 210, 224), Decay = Color3.fromRGB(166, 180, 198) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Weather] Sandstorm Dusk"] = {
		ClockTime = 16.8,
		Brightness = 1.90,
		Exposure = 0.10,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.58,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(128, 108, 96),
		OutdoorAmbient = Color3.fromRGB(166, 138, 116),
		ColorShiftTop = Color3.fromRGB(242, 178, 118),
		ColorShiftBottom = Color3.fromRGB(124, 102, 92),
		FogColor = Color3.fromRGB(214, 176, 138),
		FogStart = 190,
		FogEnd = 2900,
		ShadowSoftness = 0.30,
		Sky = "Sunset Horizon",
		StarCount = 0,
		Clouds = { Cover = 0.82, Density = 0.66, Color = Color3.fromRGB(224, 182, 142) },
		Bloom = { Enabled = true, Intensity = 0.26, Size = 30, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.08, Contrast = 0.10, Brightness = 0.01, Tint = Color3.fromRGB(255, 232, 206) },
		Atmo = { Enabled = true, Density = 0.30, Haze = 1.50, Glare = 0.16, Color = Color3.fromRGB(218, 178, 138), Decay = Color3.fromRGB(178, 136, 102) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Weather] Monsoon Clouds"] = {
		ClockTime = 14.2,
		Brightness = 1.80,
		Exposure = 0.10,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.78,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(98, 112, 122),
		OutdoorAmbient = Color3.fromRGB(126, 144, 156),
		ColorShiftTop = Color3.fromRGB(152, 188, 204),
		ColorShiftBottom = Color3.fromRGB(88, 100, 112),
		FogColor = Color3.fromRGB(136, 158, 172),
		FogStart = 240,
		FogEnd = 3800,
		ShadowSoftness = 0.36,
		Sky = "Overcast Rain",
		StarCount = 0,
		Clouds = { Cover = 0.88, Density = 0.78, Color = Color3.fromRGB(118, 138, 152) },
		Bloom = { Enabled = true, Intensity = 0.24, Size = 28, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.10, Contrast = 0.11, Brightness = 0.01, Tint = Color3.fromRGB(218, 238, 246) },
		Atmo = { Enabled = true, Density = 0.26, Haze = 1.30, Glare = 0.10, Color = Color3.fromRGB(138, 160, 174), Decay = Color3.fromRGB(104, 126, 140) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Weather] Pale Frost"] = {
		ClockTime = 10.2,
		Brightness = 2.00,
		Exposure = 0.10,
		EnvDiffuse = 0.34,
		EnvSpecular = 0.78,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(134, 148, 172),
		OutdoorAmbient = Color3.fromRGB(170, 188, 214),
		ColorShiftTop = Color3.fromRGB(218, 234, 255),
		ColorShiftBottom = Color3.fromRGB(142, 158, 184),
		FogColor = Color3.fromRGB(218, 230, 246),
		FogStart = 260,
		FogEnd = 4800,
		ShadowSoftness = 0.32,
		Sky = "Frostfall",
		StarCount = 0,
		Clouds = { Cover = 0.76, Density = 0.54, Color = Color3.fromRGB(224, 236, 252) },
		Bloom = { Enabled = true, Intensity = 0.32, Size = 34, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.18, Contrast = 0.10, Brightness = 0.02, Tint = Color3.fromRGB(238, 244, 255) },
		Atmo = { Enabled = true, Density = 0.24, Haze = 1.25, Glare = 0.12, Color = Color3.fromRGB(220, 232, 248), Decay = Color3.fromRGB(186, 204, 226) },
		SunRays = { Enabled = true, Intensity = 0.05, Spread = 0.84 },
		DOF = { Enabled = false },
	},

	-- ========================================================================
	-- [Retro] & [Cyber] РЕТРО И КИБЕРПАНК (8 ПРЕСЕТОВ, ВКЛЮЧАЯ VAPORWAVE 80S)
	-- ========================================================================
	["[Retro] Vaporwave 80s"] = {
		ClockTime = 17.8,
		Brightness = 1.80,
		Exposure = 0.06,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.68,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(100, 80, 120),
		OutdoorAmbient = Color3.fromRGB(134, 98, 158),
		ColorShiftTop = Color3.fromRGB(255, 132, 214),
		ColorShiftBottom = Color3.fromRGB(98, 80, 132),
		FogColor = Color3.fromRGB(255, 100, 200),
		FogStart = 300,
		FogEnd = 4800,
		ShadowSoftness = 0.25,
		Sky = "Pink Galaxy",
		StarCount = 3800,
		Clouds = { Cover = 0.52, Density = 0.36, Color = Color3.fromRGB(250, 152, 224) },
		Bloom = { Enabled = true, Intensity = 0.34, Size = 32, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.16, Contrast = 0.11, Brightness = 0.01, Tint = Color3.fromRGB(246, 212, 255) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.10, Glare = 0.14, Color = Color3.fromRGB(255, 100, 200), Decay = Color3.fromRGB(168, 92, 198) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.88 },
		DOF = { Enabled = false },
	},
	["[Retro] Vibecode Pink"] = {
		ClockTime = 17.2,
		Brightness = 1.85,
		Exposure = 0.08,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.65,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(132, 108, 128),
		OutdoorAmbient = Color3.fromRGB(172, 138, 166),
		ColorShiftTop = Color3.fromRGB(255, 178, 218),
		ColorShiftBottom = Color3.fromRGB(128, 96, 122),
		FogColor = Color3.fromRGB(232, 162, 206),
		FogStart = 280,
		FogEnd = 6200,
		ShadowSoftness = 0.28,
		Sky = "Pink Galaxy",
		StarCount = 3200,
		Clouds = { Cover = 0.64, Density = 0.42, Color = Color3.fromRGB(255, 176, 222) },
		AmbientParticles = true,
		Bloom = { Enabled = true, Intensity = 0.36, Size = 38, Threshold = 0.84 },
		CC = { Enabled = true, Saturation = 0.20, Contrast = 0.11, Brightness = 0.02, Tint = Color3.fromRGB(255, 226, 244) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.10, Glare = 0.16, Color = Color3.fromRGB(238, 164, 210), Decay = Color3.fromRGB(210, 130, 184) },
		SunRays = { Enabled = true, Intensity = 0.08, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Cyber] Neon City"] = {
		ClockTime = 23.2,
		Brightness = 1.80,
		Exposure = 0.12,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.78,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(86, 92, 124),
		OutdoorAmbient = Color3.fromRGB(110, 118, 162),
		ColorShiftTop = Color3.fromRGB(64, 232, 255),
		ColorShiftBottom = Color3.fromRGB(136, 80, 148),
		FogColor = Color3.fromRGB(58, 66, 108),
		FogStart = 280,
		FogEnd = 5200,
		ShadowSoftness = 0.22,
		Sky = "Midnight",
		StarCount = 4600,
		Bloom = { Enabled = true, Intensity = 0.38, Size = 36, Threshold = 0.84 },
		CC = { Enabled = true, Saturation = 0.22, Contrast = 0.14, Brightness = 0.02, Tint = Color3.fromRGB(226, 236, 255) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.0, Glare = 0.12, Color = Color3.fromRGB(68, 92, 154), Decay = Color3.fromRGB(98, 60, 136) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Retro] Synthwave Sunset"] = {
		ClockTime = 18.1,
		Brightness = 1.90,
		Exposure = 0.10,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.70,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(108, 84, 118),
		OutdoorAmbient = Color3.fromRGB(148, 108, 146),
		ColorShiftTop = Color3.fromRGB(255, 118, 88),
		ColorShiftBottom = Color3.fromRGB(104, 80, 126),
		FogColor = Color3.fromRGB(218, 108, 156),
		FogStart = 280,
		FogEnd = 5000,
		ShadowSoftness = 0.24,
		Sky = "Evening Clouds",
		StarCount = 3400,
		Clouds = { Cover = 0.54, Density = 0.38, Color = Color3.fromRGB(255, 134, 168) },
		Bloom = { Enabled = true, Intensity = 0.35, Size = 34, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.18, Contrast = 0.12, Brightness = 0.01, Tint = Color3.fromRGB(255, 218, 238) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.10, Glare = 0.16, Color = Color3.fromRGB(228, 114, 158), Decay = Color3.fromRGB(134, 78, 156) },
		SunRays = { Enabled = true, Intensity = 0.08, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Retro] VHS Nostalgia"] = {
		ClockTime = 16.2,
		Brightness = 1.90,
		Exposure = 0.08,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.56,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(118, 112, 116),
		OutdoorAmbient = Color3.fromRGB(154, 146, 148),
		ColorShiftTop = Color3.fromRGB(242, 216, 188),
		ColorShiftBottom = Color3.fromRGB(108, 102, 112),
		FogColor = Color3.fromRGB(206, 196, 192),
		FogStart = 280,
		FogEnd = 5200,
		ShadowSoftness = 0.30,
		Sky = "Cloudy Soft",
		StarCount = 0,
		SoftBlur = 1.0,
		Bloom = { Enabled = true, Intensity = 0.26, Size = 34, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = -0.14, Contrast = 0.09, Brightness = 0.01, Tint = Color3.fromRGB(252, 240, 226) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 1.0, Glare = 0.12, Color = Color3.fromRGB(208, 198, 192), Decay = Color3.fromRGB(168, 158, 162) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Cyber] Tokyowami"] = {
		ClockTime = 17.6,
		Brightness = 2.00,
		Exposure = 0.12,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.76,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(108, 94, 114),
		OutdoorAmbient = Color3.fromRGB(146, 120, 148),
		ColorShiftTop = Color3.fromRGB(252, 152, 118),
		ColorShiftBottom = Color3.fromRGB(96, 86, 112),
		FogColor = Color3.fromRGB(196, 154, 168),
		FogStart = 280,
		FogEnd = 5800,
		ShadowSoftness = 0.20,
		Sky = "Stylized",
		StarCount = 2600,
		SoftBlur = 1.1,
		Clouds = { Cover = 0.52, Density = 0.38, Color = Color3.fromRGB(255, 166, 154) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 38, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.11, Brightness = 0.01, Tint = Color3.fromRGB(255, 230, 236) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.95, Glare = 0.14, Color = Color3.fromRGB(204, 156, 172), Decay = Color3.fromRGB(132, 98, 136) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Cyber] Matrix Grid"] = {
		ClockTime = 22.4,
		Brightness = 1.75,
		Exposure = 0.10,
		EnvDiffuse = 0.26,
		EnvSpecular = 0.74,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(82, 104, 96),
		OutdoorAmbient = Color3.fromRGB(104, 136, 122),
		ColorShiftTop = Color3.fromRGB(96, 238, 168),
		ColorShiftBottom = Color3.fromRGB(80, 92, 92),
		FogColor = Color3.fromRGB(64, 98, 86),
		FogStart = 280,
		FogEnd = 4800,
		ShadowSoftness = 0.24,
		Sky = "Midnight",
		StarCount = 3600,
		Bloom = { Enabled = true, Intensity = 0.34, Size = 32, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.12, Contrast = 0.13, Brightness = 0.01, Tint = Color3.fromRGB(216, 250, 232) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.0, Glare = 0.10, Color = Color3.fromRGB(70, 114, 98), Decay = Color3.fromRGB(52, 84, 76) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Retro] Lo-Fi Chill"] = {
		ClockTime = 18.4,
		Brightness = 1.85,
		Exposure = 0.10,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.62,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(108, 94, 118),
		OutdoorAmbient = Color3.fromRGB(142, 122, 154),
		ColorShiftTop = Color3.fromRGB(244, 172, 156),
		ColorShiftBottom = Color3.fromRGB(96, 86, 114),
		FogColor = Color3.fromRGB(172, 142, 178),
		FogStart = 280,
		FogEnd = 5600,
		ShadowSoftness = 0.28,
		Sky = "Evening Clouds",
		StarCount = 3000,
		Clouds = { Cover = 0.48, Density = 0.34, Color = Color3.fromRGB(232, 176, 198) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 34, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.08, Contrast = 0.08, Brightness = 0.02, Tint = Color3.fromRGB(246, 228, 244) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.95, Glare = 0.12, Color = Color3.fromRGB(178, 146, 184), Decay = Color3.fromRGB(126, 104, 148) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},

	-- ========================================================================
	-- [Nature] ПРИРОДНЫЕ И СТИХИЙНЫЕ СЦЕНЫ (8 ПРЕСЕТОВ)
	-- ========================================================================
	["[Nature] Cherry Blossom"] = {
		ClockTime = 16.4,
		Brightness = 2.05,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.66,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(130, 108, 122),
		OutdoorAmbient = Color3.fromRGB(174, 144, 160),
		ColorShiftTop = Color3.fromRGB(255, 186, 216),
		ColorShiftBottom = Color3.fromRGB(124, 98, 116),
		FogColor = Color3.fromRGB(240, 192, 218),
		FogStart = 300,
		FogEnd = 5800,
		ShadowSoftness = 0.28,
		Sky = "Blossom",
		StarCount = 1800,
		Clouds = { Cover = 0.54, Density = 0.36, Color = Color3.fromRGB(255, 204, 226) },
		AmbientParticles = true,
		Bloom = { Enabled = true, Intensity = 0.32, Size = 36, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.16, Contrast = 0.09, Brightness = 0.02, Tint = Color3.fromRGB(255, 238, 246) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.0, Glare = 0.16, Color = Color3.fromRGB(244, 196, 222), Decay = Color3.fromRGB(212, 152, 188) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.88 },
		DOF = { Enabled = false },
	},
	["[Nature] Sakura Dream"] = {
		ClockTime = 17.0,
		Brightness = 2.00,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.68,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(134, 106, 126),
		OutdoorAmbient = Color3.fromRGB(176, 138, 162),
		ColorShiftTop = Color3.fromRGB(255, 172, 206),
		ColorShiftBottom = Color3.fromRGB(126, 96, 118),
		FogColor = Color3.fromRGB(244, 182, 212),
		FogStart = 290,
		FogEnd = 5600,
		ShadowSoftness = 0.28,
		Sky = "Blossom",
		StarCount = 2400,
		Clouds = { Cover = 0.60, Density = 0.40, Color = Color3.fromRGB(255, 188, 218) },
		AmbientParticles = true,
		Bloom = { Enabled = true, Intensity = 0.35, Size = 38, Threshold = 0.85 },
		CC = { Enabled = true, Saturation = 0.18, Contrast = 0.10, Brightness = 0.02, Tint = Color3.fromRGB(255, 232, 244) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.05, Glare = 0.18, Color = Color3.fromRGB(246, 184, 214), Decay = Color3.fromRGB(208, 138, 180) },
		SunRays = { Enabled = true, Intensity = 0.08, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Nature] Deep Ocean"] = {
		ClockTime = 13.0,
		Brightness = 1.85,
		Exposure = 0.10,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.78,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(82, 112, 136),
		OutdoorAmbient = Color3.fromRGB(106, 148, 178),
		ColorShiftTop = Color3.fromRGB(112, 224, 248),
		ColorShiftBottom = Color3.fromRGB(80, 102, 126),
		FogColor = Color3.fromRGB(76, 146, 182),
		FogStart = 220,
		FogEnd = 3600,
		ShadowSoftness = 0.30,
		Sky = "Blue Space",
		StarCount = 1200,
		Clouds = { Cover = 0.58, Density = 0.42, Color = Color3.fromRGB(128, 206, 236) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 32, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.16, Contrast = 0.11, Brightness = 0.01, Tint = Color3.fromRGB(212, 244, 255) },
		Atmo = { Enabled = true, Density = 0.26, Haze = 1.25, Glare = 0.12, Color = Color3.fromRGB(82, 156, 192), Decay = Color3.fromRGB(58, 114, 152) },
		SunRays = { Enabled = true, Intensity = 0.06, Spread = 0.86 },
		DOF = { Enabled = false },
	},
	["[Nature] Toxic Wasteland"] = {
		ClockTime = 15.6,
		Brightness = 1.75,
		Exposure = 0.08,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.64,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(96, 108, 92),
		OutdoorAmbient = Color3.fromRGB(124, 142, 112),
		ColorShiftTop = Color3.fromRGB(182, 228, 124),
		ColorShiftBottom = Color3.fromRGB(88, 96, 90),
		FogColor = Color3.fromRGB(142, 168, 118),
		FogStart = 210,
		FogEnd = 3100,
		ShadowSoftness = 0.32,
		Sky = "Overcast",
		StarCount = 0,
		Clouds = { Cover = 0.84, Density = 0.72, Color = Color3.fromRGB(134, 162, 112) },
		Bloom = { Enabled = true, Intensity = 0.28, Size = 30, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.08, Contrast = 0.12, Brightness = 0.01, Tint = Color3.fromRGB(232, 246, 214) },
		Atmo = { Enabled = true, Density = 0.28, Haze = 1.40, Glare = 0.12, Color = Color3.fromRGB(146, 174, 120), Decay = Color3.fromRGB(108, 128, 94) },
		SunRays = { Enabled = false },
		DOF = { Enabled = false },
	},
	["[Nature] Emerald Forest"] = {
		ClockTime = 10.8,
		Brightness = 2.05,
		Exposure = 0.12,
		EnvDiffuse = 0.32,
		EnvSpecular = 0.68,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(96, 118, 102),
		OutdoorAmbient = Color3.fromRGB(134, 164, 138),
		ColorShiftTop = Color3.fromRGB(216, 248, 204),
		ColorShiftBottom = Color3.fromRGB(90, 108, 96),
		FogColor = Color3.fromRGB(178, 216, 192),
		FogStart = 300,
		FogEnd = 5600,
		ShadowSoftness = 0.24,
		Sky = "Stylized",
		StarCount = 0,
		Clouds = { Cover = 0.50, Density = 0.32, Color = Color3.fromRGB(244, 255, 246) },
		Bloom = { Enabled = true, Intensity = 0.26, Size = 30, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.10, Brightness = 0.01, Tint = Color3.fromRGB(238, 252, 238) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.90, Glare = 0.16, Color = Color3.fromRGB(182, 220, 196), Decay = Color3.fromRGB(128, 176, 148) },
		SunRays = { Enabled = true, Intensity = 0.08, Spread = 0.92 },
		DOF = { Enabled = false },
	},
	["[Nature] Autumn Maple"] = {
		ClockTime = 16.6,
		Brightness = 2.05,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.66,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(122, 98, 96),
		OutdoorAmbient = Color3.fromRGB(166, 128, 114),
		ColorShiftTop = Color3.fromRGB(255, 164, 96),
		ColorShiftBottom = Color3.fromRGB(112, 90, 94),
		FogColor = Color3.fromRGB(222, 174, 146),
		FogStart = 290,
		FogEnd = 5400,
		ShadowSoftness = 0.24,
		Sky = "Evening Clouds",
		StarCount = 800,
		Clouds = { Cover = 0.56, Density = 0.38, Color = Color3.fromRGB(255, 186, 148) },
		Bloom = { Enabled = true, Intensity = 0.28, Size = 32, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.16, Contrast = 0.11, Brightness = 0.01, Tint = Color3.fromRGB(255, 234, 216) },
		Atmo = { Enabled = true, Density = 0.22, Haze = 1.0, Glare = 0.16, Color = Color3.fromRGB(226, 178, 148), Decay = Color3.fromRGB(174, 120, 102) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.90 },
		DOF = { Enabled = false },
	},
	["[Nature] Lavender Fields"] = {
		ClockTime = 16.9,
		Brightness = 2.00,
		Exposure = 0.12,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.66,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(118, 104, 138),
		OutdoorAmbient = Color3.fromRGB(158, 138, 184),
		ColorShiftTop = Color3.fromRGB(228, 186, 255),
		ColorShiftBottom = Color3.fromRGB(108, 96, 130),
		FogColor = Color3.fromRGB(210, 186, 238),
		FogStart = 300,
		FogEnd = 5800,
		ShadowSoftness = 0.26,
		Sky = "Blossom",
		StarCount = 1600,
		Clouds = { Cover = 0.50, Density = 0.34, Color = Color3.fromRGB(236, 206, 255) },
		Bloom = { Enabled = true, Intensity = 0.30, Size = 34, Threshold = 0.86 },
		CC = { Enabled = true, Saturation = 0.14, Contrast = 0.09, Brightness = 0.02, Tint = Color3.fromRGB(246, 234, 255) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.95, Glare = 0.14, Color = Color3.fromRGB(214, 188, 242), Decay = Color3.fromRGB(168, 142, 206) },
		SunRays = { Enabled = true, Intensity = 0.06, Spread = 0.88 },
		DOF = { Enabled = false },
	},
	["[Nature] Desert Mirage"] = {
		ClockTime = 7.4,
		Brightness = 2.20,
		Exposure = 0.14,
		EnvDiffuse = 0.28,
		EnvSpecular = 0.64,
		GlobalShadows = true,
		Ambient = Color3.fromRGB(126, 110, 98),
		OutdoorAmbient = Color3.fromRGB(168, 144, 122),
		ColorShiftTop = Color3.fromRGB(248, 168, 86),
		ColorShiftBottom = Color3.fromRGB(142, 116, 98),
		FogColor = Color3.fromRGB(222, 190, 156),
		FogStart = 320,
		FogEnd = 6200,
		ShadowSoftness = 0.18,
		Sky = "Sunset Horizon",
		StarCount = 0,
		Clouds = { Cover = 0.32, Density = 0.22, Color = Color3.fromRGB(255, 236, 212) },
		Bloom = { Enabled = true, Intensity = 0.24, Size = 32, Threshold = 0.88 },
		CC = { Enabled = true, Saturation = 0.12, Contrast = 0.09, Brightness = 0.01, Tint = Color3.fromRGB(255, 238, 220) },
		Atmo = { Enabled = true, Density = 0.20, Haze = 0.90, Glare = 0.18, Color = Color3.fromRGB(226, 194, 158), Decay = Color3.fromRGB(188, 148, 112) },
		SunRays = { Enabled = true, Intensity = 0.07, Spread = 0.92 },
		DOF = { Enabled = false },
	},
}

local TempoEffects = {
	Sky = nil,
	Bloom = nil,
	CC = nil,
	Atmo = nil,
	DOF = nil,
	SunRays = nil,
	SoftBlur = nil,
	MotionBlur = nil,
	PresetOrder = {
		"Стандарт (Сброс)",
		-- [Day] День (8)
		"[Day] Bright Morning",
		"[Day] Golden Hour",
		"[Day] Pacific Coast",
		"[Day] RTX Realistic Midday",
		"[Day] Pastel Dream",
		"[Day] Mediterranean Sun",
		"[Day] Crisp Alpine",
		"[Day] Sunset Inari",
		-- [Night] Ночь (8)
		"[Night] Tempo Aurora",
		"[Night] Deep Space",
		"[Night] Midnight City",
		"[Night] Dreamy Galaxy",
		"[Night] Velvet Moonlight",
		"[Night] Astral Nebula",
		"[Night] Starlight Oasis",
		"[Night] Firefly Glade",
		-- [Weather] Погода (8)
		"[Weather] Winter Frost",
		"[Weather] Stormy Thunder",
		"[Weather] Rainy Overcast",
		"[Weather] Arctic Blizzard",
		"[Weather] Misty Harbor",
		"[Weather] Sandstorm Dusk",
		"[Weather] Monsoon Clouds",
		"[Weather] Pale Frost",
		-- [Retro] & [Cyber] Ретро / Кибер (8)
		"[Retro] Vaporwave 80s",
		"[Retro] Vibecode Pink",
		"[Cyber] Neon City",
		"[Retro] Synthwave Sunset",
		"[Retro] VHS Nostalgia",
		"[Cyber] Tokyowami",
		"[Cyber] Matrix Grid",
		"[Retro] Lo-Fi Chill",
		-- [Nature] Природа (8)
		"[Nature] Cherry Blossom",
		"[Nature] Sakura Dream",
		"[Nature] Deep Ocean",
		"[Nature] Toxic Wasteland",
		"[Nature] Emerald Forest",
		"[Nature] Autumn Maple",
		"[Nature] Lavender Fields",
		"[Nature] Desert Mirage",
	},
	PresetAliases = {
		["Vibecode Pink"] = "[Retro] Vibecode Pink",
		["Tempo Aurora"] = "[Night] Tempo Aurora",
		["Dreamy Galaxy"] = "[Night] Dreamy Galaxy",
		["Bright Day"] = "[Day] Bright Morning",
		["Sunset Inari"] = "[Day] Sunset Inari",
		["Rainy Overcast"] = "[Weather] Rainy Overcast",
		["Desert Mirage"] = "[Nature] Desert Mirage",
		["Sakura Blossom"] = "[Nature] Cherry Blossom",
		["Sakura Dream"] = "[Nature] Sakura Dream",
		["Cyberpunk Night"] = "[Cyber] Neon City",
		["Cyberpunk"] = "[Cyber] Neon City",
		["Arctic Winter"] = "[Weather] Winter Frost",
		["Winter Frost"] = "[Weather] Winter Frost",
		["Vaporwave 80s"] = "[Retro] Vaporwave 80s",
		["Deep Nebula"] = "[Night] Deep Space",
		["RTX Realistic Midday"] = "[Day] RTX Realistic Midday",
		["RTX Golden Evening"] = "[Day] Golden Hour",
		["Tokyowami Shader"] = "[Cyber] Tokyowami",
		["Pale Frost Shader"] = "[Weather] Pale Frost",
		["Dreamy Night Shader"] = "[Night] Dreamy Galaxy",
		["Stormy Thunder"] = "[Weather] Stormy Thunder",
	},
}

TempoEffects.ResolvePresetName = function(name)
	if type(name) ~= "string" or name == "" or name == "Стандарт (Сброс)" then
		return "Стандарт (Сброс)"
	end
	if PRESETS[name] then
		return name
	end
	local aliased = TempoEffects.PresetAliases[name]
	if aliased and PRESETS[aliased] then
		return aliased
	end
	return name
end

-- Общая политика цвета/видимости рун для всех пресетов и ручного освещения.
TempoEffects.ResolveIdleRuneStyle = function()
	local name = TempoEffects.ResolvePresetName(State.ActivePreset)
	local preset = PRESETS[name]
	local color = State.IdleParticleColor
	if State.IdleAutoShaderColor ~= false then
		local candidates
		if preset then
			candidates = { preset.ColorShiftTop, preset.FogColor,
				preset.Atmo and preset.Atmo.Color, preset.CC and preset.CC.Tint }
		elseif State.TimeCycleEnabled or State.CustomLighting then
			candidates = { State.ColorShiftTop, State.FogColor, State.CCTint }
		end
		local bestHue, bestSaturation = 0, 0
		for _, candidate in pairs(candidates or {}) do
			local hue, saturation = candidate:ToHSV()
			if saturation > bestSaturation then bestHue, bestSaturation = hue, saturation end
		end
		if bestSaturation >= 0.08 then
			-- Усиливаем пастельную палитру шейдера, чтобы Neon не превращался в белый.
			color = Color3.fromHSV(bestHue, math.clamp(bestSaturation * 1.8, 0.5, 0.9), 1)
		end
	end
	local tooBright = State.Fullbright == true
	if preset then
		local outdoor = preset.OutdoorAmbient
		local luminance = outdoor and (outdoor.R * 0.2126 + outdoor.G * 0.7152 + outdoor.B * 0.0722) or 0
		tooBright = tooBright or preset.Brightness >= 2.2
			or (preset.Brightness >= 2.05 and luminance >= 0.65)
			or name == "[Weather] Arctic Blizzard" or name == "[Weather] Pale Frost"
	end
	-- Ручной Fullbright/переэкспонирование также учитываются, даже без пресета.
	tooBright = tooBright or (Lighting.Brightness or 0) >= 3.2
		or (Lighting.ExposureCompensation or 0) >= 0.65
	return color, State.IdleHideOnBrightShaders ~= false and tooBright
end

-- Проверка технологии рендера и качества графики: Atmosphere в Voxel / ShadowMap или на слабой графике рисует видимый куб
local function isFutureLightingTechnology()
	local okTech, isFuture = pcall(function()
		local tech = nil
		local okDirect, directTech = pcall(function()
			return Lighting.Technology
		end)
		if okDirect and directTech ~= nil then
			tech = directTech
		elseif type(gethiddenproperty) == "function" then
			local okHidden, hiddenTech = pcall(gethiddenproperty, Lighting, "Technology")
			if okHidden and hiddenTech ~= nil then
				tech = hiddenTech
			end
		end
		return tech == Enum.Technology.Future
	end)
	if not okTech or not isFuture then
		return false
	end

	-- На низкой графике (QualityLevel 1..4) Roblox принудительно отключает Future-рассеивание, из-за чего Atmosphere ломается в куб
	local okQual, lowGraphics = pcall(function()
		if type(UserSettings) == "function" then
			local ugs = UserSettings():GetService("UserGameSettings")
			local ql = ugs and ugs.SavedQualityLevel
			if ql and type(ql.Value) == "number" and ql.Value >= 1 and ql.Value <= 4 then
				return true
			end
		end
		return false
	end)
	if okQual and lowGraphics then
		return false
	end

	return true
end

-- Адаптивный расчёт тумана (Lighting.Fog) с поддержкой ручного Fog Controller (100..5000)
TempoEffects.ResolveFog = function()
	local baseColor = (State.FogColorManual and State.FogColorOverride)
		or State.FogColor
		or State.FogColorOverride
		or OriginalLighting.FogColor
		or Color3.fromRGB(200, 200, 200)
	local baseStart = tonumber(State.FogStart) or OriginalLighting.FogStart or 280

	if State.Fullbright or State.NoFog then
		return baseColor, baseStart, 1000000
	end

	if State.FogDensityManual or State.FogColorManual then
		local manualEnd = State.FogDensityManual
			and math.clamp(tonumber(State.FogEndDistance) or 3000, 100, 5000)
			or math.clamp(tonumber(State.FogEndDistance) or tonumber(State.FogEnd) or 3000, 2500, 5000)
		local manualStart = math.clamp(math.min(baseStart, math.floor(manualEnd * 0.15)), 0, 400)
		return baseColor, manualStart, manualEnd
	end

	local baseEnd = math.clamp(math.max(2500, tonumber(State.FogEndDistance) or tonumber(State.FogEnd) or 3000), 2500, 7500)

	if isFutureLightingTechnology() then
		return baseColor, baseStart, baseEnd
	end

	-- В ShadowMap / Voxel Atmosphere принудительно отключена: создаём мягкую глубину горизонта через Lighting.Fog
	if State.AtmoEnabled then
		local atmoCol = State.AtmoColor or baseColor
		local atmoDec = State.AtmoDecay or atmoCol
		local horizonTint = atmoCol:Lerp(atmoDec, 0.25)
		local fogCol = baseColor:Lerp(horizonTint, 0.45)
		local d = math.clamp(tonumber(State.AtmoDensity) or 0.22, 0.05, 0.40)
		local fogSt = math.clamp(math.floor(340 - d * 360), 160, 360)
		local fogEn = math.clamp(math.min(baseEnd, math.floor(6200 - d * 6000)), 2500, 6800)
		return fogCol, fogSt, fogEn
	end

	return baseColor, math.clamp(baseStart, 140, 450), math.clamp(baseEnd, 2500, 7500)
end

local function setNativeLightingChildrenSuppressed(suppressed)
	for child, meta in pairs(OriginalLighting.Children) do
		if child and child.Parent ~= nil or meta.Parent then
			pcall(function()
				if suppressed then
					if child:IsA("PostEffect") then
						child.Enabled = false
					elseif child:IsA("Sky") or child:IsA("Atmosphere") then
						child.Parent = nil
					end
				else
					if child:IsA("PostEffect") and meta.Enabled ~= nil then
						child.Enabled = meta.Enabled
					elseif (child:IsA("Sky") or child:IsA("Atmosphere")) and child.Parent == nil then
						child.Parent = Lighting
					end
				end
			end)
		end
	end
end

local function ensureEffect(slot, className)
	local obj = TempoEffects[slot]
	if obj and obj.Parent == Lighting then
		return obj
	end
	safeDestroy(obj)
	local created = Instance.new(className)
	created.Name = "_Tempo_" .. slot
	if className == "BlurEffect" then
		created.Size = 0
	end
	created.Parent = Lighting
	TempoEffects[slot] = trackInst(created)
	return created
end

local function destroyAllTempoLightingEffects()
	for _, slot in ipairs({ "Sky", "Bloom", "CC", "Atmo", "DOF", "SunRays", "SoftBlur" }) do
		if TempoEffects[slot] ~= nil then
			safeDestroy(TempoEffects[slot])
			TempoEffects[slot] = nil
		end
	end
end

local function applySkyboxConfig(presetName, customId)
	if not State.CustomSky and State.ActivePreset == "Стандарт (Сброс)" then
		safeDestroy(TempoEffects.Sky)
		TempoEffects.Sky = nil
		return
	end

	setNativeLightingChildrenSuppressed(true)
	local sky = ensureEffect("Sky", "Sky")
	sky.StarCount = State.StarCount
	sky.SunAngularSize = State.SunSize
	sky.MoonAngularSize = State.MoonSize

	if customId and customId ~= "" then
		local id = tostring(customId)
		if not string.find(id, "^rbxassetid://") and not string.find(id, "^rbxasset://") then
			id = "rbxassetid://" .. id
		end
		sky.SkyboxBk = id
		sky.SkyboxDn = id
		sky.SkyboxFt = id
		sky.SkyboxLf = id
		sky.SkyboxRt = id
		sky.SkyboxUp = id
	else
		local entry = SKYBOX_CATALOG[presetName] or SKYBOX_CATALOG["Dreamy Galaxy"]
		if entry.All then
			sky.SkyboxBk = entry.All
			sky.SkyboxDn = entry.All
			sky.SkyboxFt = entry.All
			sky.SkyboxLf = entry.All
			sky.SkyboxRt = entry.All
			sky.SkyboxUp = entry.All
		else
			sky.SkyboxBk = entry.Bk
			sky.SkyboxDn = entry.Dn
			sky.SkyboxFt = entry.Ft
			sky.SkyboxLf = entry.Lf
			sky.SkyboxRt = entry.Rt
			sky.SkyboxUp = entry.Up
			if entry.Sun then
				sky.SunTextureId = entry.Sun
			end
			if entry.Moon then
				sky.MoonTextureId = entry.Moon
			end
		end
	end
end

local function syncPostEffects()
	local anyCustom = State.CustomSky
		or State.BloomEnabled
		or State.CCEnabled
		or State.AtmoEnabled
		or State.DOFEnabled
		or State.SunRaysEnabled
		or (State.ActivePreset ~= "Стандарт (Сброс)")

	if anyCustom then
		setNativeLightingChildrenSuppressed(true)
	end

	-- Bloom и ColorCorrection работают на любой технологии рендера (Future, ShadowMap, Voxel, Compatibility)
	if State.BloomEnabled then
		local b = ensureEffect("Bloom", "BloomEffect")
		b.Enabled = true
		b.Intensity = math.clamp(State.BloomIntensity, 0, 0.40)
		b.Size = State.BloomSize
		b.Threshold = math.max(0.80, State.BloomThreshold or 0.84)
	elseif TempoEffects.Bloom then
		TempoEffects.Bloom.Enabled = false
	end

	if State.CCEnabled then
		local cc = ensureEffect("CC", "ColorCorrectionEffect")
		cc.Enabled = true
		cc.Saturation = math.clamp(State.CCSaturation, -0.30, 0.30)
		cc.Contrast = math.clamp(State.CCContrast, -0.15, 0.15)
		cc.Brightness = State.CCBrightness
		cc.TintColor = State.CCTint
	elseif TempoEffects.CC then
		TempoEffects.CC.Enabled = false
	end

	-- Адаптация под ShadowMap / Voxel и ручной Fog Controller: если Lighting.Technology ~= Future или активен ручной туман, отключаем Atmosphere и включаем Lighting.Fog
	local isFuture = isFutureLightingTechnology()
	local manualFogOverride = (State.FogDensityManual == true) or (State.FogColorManual == true)
	if isFuture and State.AtmoEnabled and not manualFogOverride then
		local atmo = ensureEffect("Atmo", "Atmosphere")
		atmo.Density = math.clamp(State.AtmoDensity, 0, 0.35)
		atmo.Haze = State.AtmoHaze
		atmo.Glare = State.AtmoGlare
		atmo.Color = State.AtmoColor
		atmo.Decay = State.AtmoDecay
	else
		if TempoEffects.Atmo then
			pcall(function()
				TempoEffects.Atmo.Density = 0
				TempoEffects.Atmo.Haze = 0
				TempoEffects.Atmo.Glare = 0
			end)
			safeDestroy(TempoEffects.Atmo)
			TempoEffects.Atmo = nil
		end
		for _, ch in ipairs(Lighting:GetChildren()) do
			if ch:IsA("Atmosphere") and string.find(ch.Name, "^_Tempo_") then
				safeDestroy(ch)
			end
		end
		if not isFuture or manualFogOverride then
			for _, ch in ipairs(Lighting:GetChildren()) do
				if ch:IsA("Atmosphere") then
					pcall(function()
						ch.Parent = nil
					end)
				end
			end
			if manualFogOverride or State.AtmoEnabled or State.CustomLighting or (State.ActivePreset ~= "Стандарт (Сброс)") then
				local fogCol, fogSt, fogEn = TempoEffects.ResolveFog()
				pcall(function()
					Lighting.FogColor = fogCol
					Lighting.FogStart = fogSt
					Lighting.FogEnd = fogEn
				end)
			end
		end
	end

	-- Защита DOF: ограничиваем FarIntensity <= 0.3 (в темных пресетах <= 0.25), чтобы не было эффекта рамки
	if State.DOFEnabled then
		local dof = ensureEffect("DOF", "DepthOfFieldEffect")
		local ct = Lighting.ClockTime
		local isDarkScene = (ct >= 18.0 or ct <= 6.0) or (State.Brightness < 2.0)
		local safeFar = isDarkScene and math.clamp(State.DOFFarIntensity, 0, 0.25) or math.clamp(State.DOFFarIntensity, 0, 0.3)
		dof.Enabled = true
		dof.FocusDistance = State.DOFFocusDistance
		dof.InFocusRadius = State.DOFInFocusRadius
		dof.FarIntensity = safeFar
		dof.NearIntensity = 0.05
	elseif TempoEffects.DOF then
		TempoEffects.DOF.Enabled = false
	end

	if State.SunRaysEnabled then
		local sr = ensureEffect("SunRays", "SunRaysEffect")
		sr.Enabled = true
		sr.Intensity = math.clamp(State.SunRaysIntensity, 0, 0.14)
		sr.Spread = math.clamp(State.SunRaysSpread, 0.1, 1.0)
	elseif TempoEffects.SunRays then
		TempoEffects.SunRays.Enabled = false
	end

	if State.SoftBlurEnabled then
		local sb = ensureEffect("SoftBlur", "BlurEffect")
		sb.Enabled = true
		sb.Size = State.SoftBlurSize
	elseif TempoEffects.SoftBlur then
		TempoEffects.SoftBlur.Enabled = false
	end
end

local function applyLightingTechnology(techChoice)
	local mapTech = {
		["Future (RTX Свет и Блики)"] = Enum.Technology.Future,
		["ShadowMap (Чёткие тени)"] = Enum.Technology.ShadowMap,
		["Voxel (Мягкий свет)"] = Enum.Technology.Voxel,
		["Compatibility (Макс. FPS)"] = Enum.Technology.Compatibility,
	}
	local target = mapTech[techChoice]
	if target then
		pcall(function()
			if type(sethiddenproperty) == "function" then
				sethiddenproperty(Lighting, "Technology", target)
			else
				Lighting.Technology = target
			end
		end)
		syncPostEffects()
	end
end

-- ============================================================================
-- 5B. МОДУЛЬ ОБЪЁМНЫХ 3D-ТУЧ, ВЕТРА, МОРЯ ОБЛАКОВ И ГРОЗОВЫХ МОЛНИЙ
-- ============================================================================
local CLOUD_PRESETS = {
	["Лёгкие перистые (Wispy)"] = { Cover = 0.38, Density = 0.22, Color = Color3.fromRGB(255, 255, 255), Wind = 10 },
	["Пушистые кучевые (Cumulus)"] = { Cover = 0.62, Density = 0.55, Color = Color3.fromRGB(252, 253, 255), Wind = 16 },
	["Грозовые свинцовые тучи (Storm)"] = { Cover = 0.93, Density = 0.92, Color = Color3.fromRGB(54, 62, 82), Wind = 38 },
	["Кровавый закат (Crimson Sunset)"] = { Cover = 0.72, Density = 0.60, Color = Color3.fromRGB(255, 108, 78), Wind = 14 },
	["Сахарная вата (Cotton Candy)"] = { Cover = 0.68, Density = 0.48, Color = Color3.fromRGB(255, 162, 232), Wind = 12 },
	["Северное сияние (Aurora Mist)"] = { Cover = 0.58, Density = 0.42, Color = Color3.fromRGB(98, 230, 255), Wind = 18 },
	["Токсичный смог (Acid Fog)"] = { Cover = 0.85, Density = 0.78, Color = Color3.fromRGB(115, 235, 120), Wind = 22 },
	["Густой оверкаст (Heavy Overcast)"] = { Cover = 0.98, Density = 0.85, Color = Color3.fromRGB(168, 176, 190), Wind = 20 },
}

local OwnedCloudsInstance = nil
local LowCloudBox = nil
local LowCloudEmitter = nil

local function getOrCreateClouds()
	local tr = Workspace:FindFirstChildOfClass("Terrain")
	if not tr then
		return nil
	end
	local c = tr:FindFirstChildOfClass("Clouds")
	if not c then
		c = Instance.new("Clouds")
		c.Name = "_Tempo_Clouds"
		c.Parent = tr
		OwnedCloudsInstance = trackInst(c)
	end
	return c
end

local function restoreOriginalClouds()
	if OwnedCloudsInstance then
		safeDestroy(OwnedCloudsInstance)
		OwnedCloudsInstance = nil
	end
	local tr = Workspace:FindFirstChildOfClass("Terrain")
	if tr then
		local leftover = tr:FindFirstChild("_Tempo_Clouds")
		if leftover then
			safeDestroy(leftover)
		end
	end
	local c = (OriginalClouds.Instance and OriginalClouds.Instance.Parent and OriginalClouds.Instance)
		or (tr and tr:FindFirstChildOfClass("Clouds"))
	if c and OriginalClouds.Existed then
		pcall(function()
			c.Enabled = OriginalClouds.Enabled
			c.Cover = OriginalClouds.Cover
			c.Density = OriginalClouds.Density
			c.Color = OriginalClouds.Color
		end)
	end
	pcall(function()
		Workspace.GlobalWind = OriginalWind
	end)
end

local function syncCloudsEngine()
	if State.CloudsHideAll then
		local tr = Workspace:FindFirstChildOfClass("Terrain")
		local c = tr and tr:FindFirstChildOfClass("Clouds")
		if c then
			pcall(function()
				c.Enabled = false
			end)
		end
		return
	end

	if not State.CloudsEnabled then
		restoreOriginalClouds()
		return
	end

	local c = getOrCreateClouds()
	if c then
		pcall(function()
			c.Enabled = true
			c.Cover = State.CloudsCover
			c.Density = State.CloudsDensity
			if not State.CloudsRainbow and not State.CloudsDynamicTint then
				c.Color = State.CloudsColor
			end
		end)
	end

	pcall(function()
		local rad = math.rad(State.CloudsWindAngle)
		Workspace.GlobalWind = Vector3.new(
			math.cos(rad) * State.CloudsWindSpeed,
			0,
			math.sin(rad) * State.CloudsWindSpeed
		)
	end)
end

local function syncLowCloudsLayer()
	-- LowCloudBox должен следовать за камерой (CFrame обновляется в основном Heartbeat-цикле вызывающего кода).
	if not State.LowCloudsEnabled then
		safeDestroy(LowCloudBox)
		LowCloudBox = nil
		LowCloudEmitter = nil
		return
	end

	local cam = Workspace.CurrentCamera
	if not LowCloudBox or not LowCloudBox.Parent then
		local p = Instance.new("Part")
		p.Name = "_Tempo_LowClouds"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(220, 3, 220)
		if cam then
			p.CFrame = CFrame.new(cam.CFrame.Position.X, State.LowCloudsHeight, cam.CFrame.Position.Z)
		end
		p.Parent = Workspace

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "_Tempo_LowCloudMist"
		pe.Texture = "rbxassetid://243660364"
		pe.LockedToPart = true
		pe.Lifetime = NumberRange.new(4, 5)
		pe.Speed = NumberRange.new(1.5, 3.5)
		pe.SpreadAngle = Vector2.new(90, 90)
		pe.RotSpeed = NumberRange.new(-8, 8)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 10),
			NumberSequenceKeypoint.new(0.5, 18),
			NumberSequenceKeypoint.new(1, 12),
		})
		pe.Parent = p

		LowCloudBox = trackInst(p)
		LowCloudEmitter = pe
	end

	LowCloudEmitter.LockedToPart = true
	LowCloudEmitter.Lifetime = NumberRange.new(4, 5)
	LowCloudEmitter.Speed = NumberRange.new(1.5, 3.5)
	LowCloudEmitter.RotSpeed = NumberRange.new(-8, 8)
	LowCloudEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 10),
		NumberSequenceKeypoint.new(0.5, 18),
		NumberSequenceKeypoint.new(1, 12),
	})

	local adaptiveRate = 20
	if cam then
		local dist = (cam.CFrame.Position - LowCloudBox.Position).Magnitude
		if dist > 180 then
			adaptiveRate = 4
		elseif dist > 100 then
			adaptiveRate = 10
		end
	end
	LowCloudEmitter.Rate = adaptiveRate

	local alpha = math.clamp(1 - State.LowCloudsOpacity, 0.15, 0.95)
	LowCloudEmitter.Color = ColorSequence.new(State.CloudsColor)
	LowCloudEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, alpha),
		NumberSequenceKeypoint.new(0.75, alpha),
		NumberSequenceKeypoint.new(1, 1),
	})

	local rad = math.rad(State.CloudsWindAngle)
	local drift = math.clamp(State.CloudsWindSpeed * 0.15, 0.3, 8)
	LowCloudEmitter.Acceleration = Vector3.new(math.cos(rad) * drift, 0, math.sin(rad) * drift)
end

-- module-level state
local LightningPool = { Segments = {}, Light = nil, BoltCount = 3, SegmentsPerBolt = 7 }
local LIGHTNING_POOL_SIZE = LightningPool.BoltCount * LightningPool.SegmentsPerBolt
local LightningPoolCursor = 0

local function initLightningPool()
	local boltColor = Color3.fromRGB(185, 220, 255)
	for i = 1, LIGHTNING_POOL_SIZE do
		local existing = LightningPool.Segments[i]
		if existing and existing.Parent then
			continue
		end
		local seg = Instance.new("Part")
		seg.Name = "_Tempo_BoltSeg"
		seg.Transparency = 1
		seg.Anchored = true
		seg.CanCollide = false
		seg.CanTouch = false
		seg.CanQuery = false
		seg.Massless = true
		seg.CastShadow = false
		seg.Material = Enum.Material.Neon
		seg.Color = boltColor
		seg.Size = Vector3.new(0.01, 0.01, 0.01)
		seg.Parent = Workspace
		LightningPool.Segments[i] = trackInst(seg)
	end

	if not LightningPool.Light or not LightningPool.Light.Parent then
		local pl = Instance.new("PointLight")
		pl.Name = "_Tempo_BoltLight"
		pl.Brightness = 0
		pl.Range = 60
		pl.Shadows = false
		pl.Color = boltColor
		pl.Parent = Workspace
		LightningPool.Light = trackInst(pl)
	end
end

local function spawnSkyLightningBolt(centerPos)
	if #LightningPool.Segments < LIGHTNING_POOL_SIZE or not LightningPool.Light or not LightningPool.Light.Parent then
		initLightningPool()
	end

	local slot = LightningPoolCursor
	LightningPoolCursor = (LightningPoolCursor + 1) % LightningPool.BoltCount
	local baseIdx = slot * LightningPool.SegmentsPerBolt

	local angle = math.random() * math.pi * 2
	local dist = 65 + math.random() * 110
	local prevPos = centerPos + Vector3.new(math.cos(angle) * dist, 135, math.sin(angle) * dist)
	local boltColor = Color3.fromRGB(185, 220, 255)

	local activeSegs = table.create(LightningPool.SegmentsPerBolt)
	local segLengths = table.create(LightningPool.SegmentsPerBolt)
	local thirdSeg = nil

	for segIdx = 1, LightningPool.SegmentsPerBolt do
		local seg = LightningPool.Segments[baseIdx + segIdx]
		if not seg or not seg.Parent then
			continue
		end
		local nextPos = prevPos + Vector3.new((math.random() - 0.5) * 22, -(16 + math.random() * 6), (math.random() - 0.5) * 22)
		local segLen = (nextPos - prevPos).Magnitude

		seg.Color = boltColor
		seg.CFrame = CFrame.lookAt(prevPos:Lerp(nextPos, 0.5), nextPos)
		seg.Size = Vector3.new(0.45, 0.45, segLen)
		seg.Transparency = 0

		if segIdx == 3 then
			thirdSeg = seg
			LightningPool.Light.Parent = seg
			LightningPool.Light.Brightness = 6
		end

		activeSegs[segIdx] = seg
		segLengths[segIdx] = segLen
		prevPos = nextPos
	end

	task.spawn(function()
		local duration = 0.28
		local elapsed = 0
		while elapsed < duration do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			local alpha = math.clamp(1 - elapsed / duration, 0, 1)
			for i = 1, #activeSegs do
				local seg = activeSegs[i]
				if not seg or not seg.Parent then
					continue
				end
				seg.Transparency = 1 - alpha
				seg.Size = Vector3.new(0.08, 0.08, segLengths[i])
			end
			if LightningPool.Light and LightningPool.Light.Parent == thirdSeg then
				LightningPool.Light.Brightness = 6 * alpha
			end
		end

		for i = 1, #activeSegs do
			local seg = activeSegs[i]
			if not seg or not seg.Parent then
				continue
			end
			seg.Transparency = 1
			seg.Size = Vector3.new(0.01, 0.01, 0.01)
		end
		if LightningPool.Light and LightningPool.Light.Parent == thirdSeg then
			LightningPool.Light.Brightness = 0
			LightningPool.Light.Parent = Workspace
		end
	end)
end

TempoEffects.ClampAmbient = function(col)
	if not col then
		return Color3.fromRGB(80, 80, 90)
	end
	return Color3.new(
		math.max(col.R, 80 / 255),
		math.max(col.G, 80 / 255),
		math.max(col.B, 90 / 255)
	)
end

local function syncLightingProperties(useTween)
	if State.Fullbright then
		Lighting.Brightness = 3
		Lighting.ClockTime = 14
		Lighting.Ambient = Color3.fromRGB(235, 235, 235)
		Lighting.OutdoorAmbient = Color3.fromRGB(235, 235, 235)
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 1000000
		return
	end

	if not State.CustomLighting and State.ActivePreset == "Стандарт (Сброс)" then
		Lighting.GlobalShadows = (State.GlobalShadows ~= false)
		if State.NoFog then
			Lighting.FogEnd = 1000000
		end
		return
	end

	local fogCol, fogSt, fogEn = TempoEffects.ResolveFog()
	local targetProps = {
		ClockTime = State.ClockTime,
		Brightness = math.clamp(State.Brightness, 1.0, 2.5),
		ExposureCompensation = State.Exposure,
		Ambient = TempoEffects.ClampAmbient(State.Ambient),
		OutdoorAmbient = TempoEffects.ClampAmbient(State.OutdoorAmbient),
		ColorShift_Top = State.ColorShiftTop,
		ShadowSoftness = math.clamp(State.ShadowSoftness, 0.1, 0.4),
		EnvironmentDiffuseScale = State.EnvDiffuse,
		EnvironmentSpecularScale = State.EnvSpecular,
		FogColor = fogCol,
		FogStart = fogSt,
		FogEnd = fogEn,
	}
	Lighting.GlobalShadows = (State.GlobalShadows ~= false)

	if useTween and State.SmoothPresetTransition then
		pcall(function()
			TweenService:Create(Lighting, TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), targetProps):Play()
		end)
	else
		for k, v in pairs(targetProps) do
			pcall(function()
				Lighting[k] = v
			end)
		end
	end
end

local SpawnAmbientParticles

local function updateFog()
	if State.Fullbright or State.NoFog then
		Lighting.FogEnd = 1000000
		return
	end

	local fogDist = math.clamp(tonumber(State.FogEndDistance) or 3000, 100, 5000)
	local fogCol = State.FogColorOverride or Color3.fromRGB(200, 200, 200)

	-- В Roblox экземпляр Atmosphere блокирует свойства Lighting.FogEnd / FogColor:
	-- при ручном регулировании тумана убираем Atmosphere, чтобы ползунок 100..5000 работал на любой графике
	if State.FogDensityManual or State.FogColorManual then
		setNativeLightingChildrenSuppressed(true)
		if TempoEffects.Atmo then
			pcall(function()
				TempoEffects.Atmo.Density = 0
				TempoEffects.Atmo.Haze = 0
				TempoEffects.Atmo.Glare = 0
			end)
			safeDestroy(TempoEffects.Atmo)
			TempoEffects.Atmo = nil
		end
		for _, ch in ipairs(Lighting:GetChildren()) do
			if ch:IsA("Atmosphere") then
				pcall(function()
					if string.find(ch.Name, "^_Tempo_") then
						ch:Destroy()
					else
						ch.Parent = nil
					end
				end)
			end
		end
	end

	local baseStart = tonumber(State.FogStart) or 50
	Lighting.FogStart = math.clamp(math.min(baseStart, math.floor(fogDist * 0.15)), 0, 400)
	Lighting.FogEnd = fogDist
	Lighting.FogColor = fogCol
end
TempoEffects.UpdateFog = updateFog

local function restoreOriginalLighting()
	State.ActivePreset = "Стандарт (Сброс)"
	State.CustomLighting = false
	State.CustomSky = false
	State.GlobalShadows = true
	State.FogDensityManual = false
	State.FogColorManual = false
	State.FogEndDistance = 3000
	State.FogColorOverride = Color3.fromRGB(200, 200, 200)
	State.FogColor = OriginalLighting.FogColor
	State.FogStart = OriginalLighting.FogStart
	State.FogEnd = math.max(2500, OriginalLighting.FogEnd)
	State.BloomEnabled = false
	State.CCEnabled = false
	State.AtmoEnabled = false
	State.DOFEnabled = false
	State.SunRaysEnabled = false
	State.SoftBlurEnabled = false
	State.CloudsEnabled = false
	State.StormLightningEnabled = false
	State.AmbientParticlesEnabled = false
	if type(SpawnAmbientParticles) == "function" then
		SpawnAmbientParticles(false)
	end

	destroyAllTempoLightingEffects()
	setNativeLightingChildrenSuppressed(false)
	restoreOriginalClouds()

	for prop, val in pairs(OriginalLighting) do
		if prop ~= "Children" then
			pcall(function()
				Lighting[prop] = val
			end)
		end
	end
	if not State.Fullbright then
		Lighting.GlobalShadows = true
	end
	if State.NoFog then
		Lighting.FogEnd = 1000000
	end
	if TempoEffects.SyncIdleRuneStyle then TempoEffects.SyncIdleRuneStyle() end
end

local function applyPreset(presetName)
	local resolvedName = TempoEffects.ResolvePresetName(presetName)
	if resolvedName == "Стандарт (Сброс)" or not PRESETS[resolvedName] then
		restoreOriginalLighting()
		return
	end

	local p = PRESETS[resolvedName]
	State.ActivePreset = resolvedName
	State.CustomLighting = true
	State.GlobalShadows = (p.GlobalShadows ~= false)
	State.ClockTime = p.ClockTime
	State.Brightness = math.clamp(p.Brightness, 1.0, 2.5)
	State.Exposure = p.Exposure
	State.EnvDiffuse = p.EnvDiffuse or OriginalLighting.EnvironmentDiffuseScale
	State.EnvSpecular = p.EnvSpecular or OriginalLighting.EnvironmentSpecularScale
	State.Ambient = TempoEffects.ClampAmbient(p.Ambient)
	State.OutdoorAmbient = TempoEffects.ClampAmbient(p.OutdoorAmbient)
	State.ColorShiftTop = p.ColorShiftTop
	State.ShadowSoftness = math.clamp(p.ShadowSoftness or 0.22, 0.1, 0.4)

	State.FogColor = p.FogColor or OriginalLighting.FogColor
	State.FogStart = p.FogStart or 280
	State.FogEnd = math.max(2500, p.FogEnd or 3000)
	if not State.FogDensityManual then
		State.FogEndDistance = math.clamp(State.FogEnd, 2500, 5000)
	end
	if not State.FogColorManual then
		State.FogColorOverride = State.FogColor or Color3.fromRGB(200, 200, 200)
	end

	pcall(function()
		Lighting.ColorShift_Bottom = p.ColorShiftBottom
	end)

	State.CustomSky = true
	State.SkyPreset = p.Sky
	State.StarCount = p.StarCount or 3000

	State.SoftBlurEnabled = (p.SoftBlur ~= nil and p.SoftBlur > 0)
	if p.SoftBlur then
		State.SoftBlurSize = p.SoftBlur
	end

	if p.Clouds then
		State.CloudsEnabled = true
		State.CloudsCover = p.Clouds.Cover
		State.CloudsDensity = p.Clouds.Density
		State.CloudsColor = p.Clouds.Color
		syncCloudsEngine()
	else
		State.CloudsEnabled = false
		syncCloudsEngine()
	end

	State.StormLightningEnabled = (p.Lightning == true)

	State.BloomEnabled = p.Bloom and p.Bloom.Enabled or false
	if p.Bloom and p.Bloom.Enabled then
		State.BloomIntensity = math.clamp(p.Bloom.Intensity, 0, 0.40)
		State.BloomSize = p.Bloom.Size
		State.BloomThreshold = math.max(0.80, p.Bloom.Threshold or 0.84)
	end

	State.CCEnabled = p.CC and p.CC.Enabled or false
	if p.CC and p.CC.Enabled then
		State.CCSaturation = math.clamp(p.CC.Saturation, -0.30, 0.30)
		State.CCContrast = math.clamp(p.CC.Contrast, -0.15, 0.15)
		State.CCBrightness = p.CC.Brightness
		State.CCTint = p.CC.Tint
	end

	State.AtmoEnabled = p.Atmo and p.Atmo.Enabled or false
	if p.Atmo and p.Atmo.Enabled then
		State.AtmoDensity = math.clamp(p.Atmo.Density, 0, 0.40)
		State.AtmoHaze = p.Atmo.Haze
		State.AtmoGlare = p.Atmo.Glare
		State.AtmoColor = p.Atmo.Color
		State.AtmoDecay = p.Atmo.Decay
	end

	State.DOFEnabled = p.DOF and p.DOF.Enabled or false
	if p.DOF and p.DOF.Enabled then
		State.DOFFocusDistance = p.DOF.FocusDistance
		State.DOFInFocusRadius = p.DOF.InFocusRadius
		State.DOFFarIntensity = p.DOF.FarIntensity
	end

	State.SunRaysEnabled = p.SunRays and p.SunRays.Enabled or false
	if p.SunRays and p.SunRays.Enabled then
		State.SunRaysIntensity = p.SunRays.Intensity
		State.SunRaysSpread = p.SunRays.Spread
	end

	State.AmbientParticlesEnabled = (p.AmbientParticles == true)
	if type(SpawnAmbientParticles) == "function" then
		SpawnAmbientParticles(State.AmbientParticlesEnabled)
	end

	applySkyboxConfig(State.SkyPreset, State.CustomSkyId)
	syncPostEffects()
	syncLightingProperties(true)

	-- Применяем туман через updateFog() при смене пресета (если туман не отключён)
	if p.FogDisabled ~= true and not State.NoFog and not State.Fullbright then
		if not State.FogColorManual and not isFutureLightingTechnology() then
			local resolvedCol = TempoEffects.ResolveFog()
			State.FogColorOverride = resolvedCol
		end
		updateFog()
	end

	-- Авто-включение осадков при выборе погодных сцен [Weather]
	local presetWeatherMap = {
		["[Weather] Winter Frost"] = "Снегопад (Snow)",
		["[Weather] Arctic Blizzard"] = "Метель (Blizzard)",
		["[Weather] Rainy Overcast"] = "Дождь (Rain)",
		["[Weather] Stormy Thunder"] = "Дождь (Rain)",
		["[Weather] Misty Harbor"] = "Туманная морось (Fog)",
	}
	local autoWeatherType = presetWeatherMap[resolvedName]
	if autoWeatherType and type(TempoEffects.SyncWeatherEngine) == "function" then
		State.WeatherEnabled = true
		State.WeatherType = autoWeatherType
		State.WeatherRateManual = false
		TempoEffects.SyncWeatherEngine()
		if type(TempoEffects.PushLiveUIValue) == "function" then
			TempoEffects.PushLiveUIValue("WeatherEnabled", true)
			TempoEffects.PushLiveUIValue("WeatherType", autoWeatherType)
			TempoEffects.PushLiveUIValue("WeatherRate", State.WeatherRate)
		end
	end
	if TempoEffects.SyncIdleRuneStyle then TempoEffects.SyncIdleRuneStyle() end
end

-- Парящие частицы вокруг камеры / игрока (Vibecode Ambient Particles)
SpawnAmbientParticles = function(enabled)
	if enabled ~= nil then
		State.AmbientParticlesEnabled = (enabled == true)
	end

	if not State.AmbientParticlesEnabled then
		if CosmeticObjects and CosmeticObjects.AmbientBox then
			safeDestroy(CosmeticObjects.AmbientBox)
			CosmeticObjects.AmbientBox = nil
			CosmeticObjects.AmbientEmitter = nil
		end
		local leftover = Workspace:FindFirstChild("_Tempo_AmbientParticlesBox")
		if leftover then
			safeDestroy(leftover)
		end
		return nil
	end

	local box = CosmeticObjects and CosmeticObjects.AmbientBox
	if not box or not box.Parent then
		local existing = Workspace:FindFirstChild("_Tempo_AmbientParticlesBox")
		if existing then
			safeDestroy(existing)
		end
		box = Instance.new("Part")
		box.Name = "_Tempo_AmbientParticlesBox"
		box.Anchored = true
		box.CanCollide = false
		box.CanTouch = false
		box.CanQuery = false
		box.Massless = true
		box.CastShadow = false
		box.Transparency = 1
		box.Size = Vector3.new(75, 42, 75)

		local cam = Workspace.CurrentCamera
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local centerPos = (cam and cam.CFrame.Position) or (hrp and hrp.Position) or Vector3.new(0, 15, 0)
		box.CFrame = CFrame.new(centerPos + Vector3.new(0, 6, 0))
		box.Parent = Workspace
		trackInst(box)

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "_Tempo_AmbientParticlesEmitter"
		pe.Texture = "rbxassetid://8983307836"
		pe.LockedToPart = false
		pe.LightEmission = 0.8
		pe.LightInfluence = 0
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Speed = NumberRange.new(0.7, 2.2)
		pe.Acceleration = Vector3.new(0, 0.22, 0)
		pe.Drag = 0.8
		pe.Lifetime = NumberRange.new(5.5, 9.5)
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-25, 25)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.2, 0.24),
			NumberSequenceKeypoint.new(0.75, 0.18),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.24),
			NumberSequenceKeypoint.new(0.8, 0.34),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.Parent = box

		if CosmeticObjects then
			CosmeticObjects.AmbientBox = box
			CosmeticObjects.AmbientEmitter = pe
		end
	end

	local emitter = (CosmeticObjects and CosmeticObjects.AmbientEmitter) or box:FindFirstChildOfClass("ParticleEmitter")
	if emitter then
		local pinkTint = State.AmbientParticlesColor or Color3.fromRGB(255, 185, 225)
		local softWhite = Color3.fromRGB(255, 246, 252)
		local deepPink = pinkTint:Lerp(Color3.fromRGB(255, 130, 195), 0.45)
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, softWhite),
			ColorSequenceKeypoint.new(0.5, pinkTint),
			ColorSequenceKeypoint.new(1, deepPink),
		})
		emitter.Rate = math.clamp(tonumber(State.AmbientParticlesRate) or 28, 4, 80)
		emitter.Enabled = true
	end

	return box
end

-- ============================================================================
-- 6. МОДУЛЬ ENVIRONMENT ENGINE (24H ЦИКЛ, СЕЗОНЫ И ДИНАМИЧЕСКАЯ 3D-ПОГОДА)
-- ============================================================================
-- module-level state
local LiveUIRefs = {}
local IsSyncingLiveUI = false
local LastLiveUISyncAt = 0
local LastSyncedUIValues = {}

local function pushLiveUIValue(key, val)
	local ref = LiveUIRefs[key]
	if not ref then
		return
	end
	if LastSyncedUIValues[key] == val then
		return
	end
	LastSyncedUIValues[key] = val
	IsSyncingLiveUI = true
	pcall(function()
		if type(ref.Set) == "function" then
			ref:Set(val, false)
		elseif type(ref.Select) == "function" then
			ref:Select(val)
		end
	end)
	IsSyncingLiveUI = false
end
TempoEffects.PushLiveUIValue = pushLiveUIValue

local WeatherBox = nil
local WeatherEmitter = nil
local SnowHazeEffect = nil

local WEATHER_QUALITY_SCALE = {
	["Low"] = 0.50,
	["Balanced"] = 1.00,
	["High"] = 1.00,
}

-- Fetch each custom texture once, outside Heartbeat. Restricted/missing assets
-- stay on a built-in fallback instead of silently making an emitter invisible.
do
	local loadedTextures = {}
	local fallback = "rbxasset://textures/particles/sparkles_main.dds"
	TempoEffects.ResolveParticleTexture = function(id)
		return loadedTextures[id] and id or fallback
	end
	task.defer(function()
		local provider = game:GetService("ContentProvider")
		local ids = { "rbxassetid://8983307836" }
		for _, id in ipairs(ids) do
			local ok = pcall(function()
				provider:PreloadAsync({ id }, function(_, status)
					loadedTextures[id] = status == Enum.AssetFetchStatus.Success
				end)
			end)
			if not ok or not loadedTextures[id] then
				warn("[Tempo] Particle texture unavailable; using built-in fallback:", id)
			end
		end
		if State.WeatherEnabled and TempoEffects.SyncWeatherEngine then
			TempoEffects.SyncWeatherEngine()
		end
	end)
end

local WEATHER_PROFILES = {
	["Весна (Spring)"] = {
		Texture = "rbxassetid://8983307836",
		CustomTexture = true,
		Color = Color3.fromRGB(255, 185, 219),
		ColorGradient = ColorSequence.new(Color3.fromRGB(255, 185, 219), Color3.fromRGB(185, 125, 255)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 0.8),
			NumberSequenceKeypoint.new(0.75, 0.55),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Squash = NumberSequence.new(0.15),
		Speed = NumberRange.new(0.8, 2),
		Lifetime = NumberRange.new(7, 10),
		LightEmission = 1,
		RotSpeed = NumberRange.new(-100, 100),
		DefaultRate = 125,
		BoxSize = Vector3.new(100, 6, 100),
		Height = 16,
		Direction = Enum.NormalId.Bottom,
		Spread = Vector2.new(60, 60),
		Acceleration = Vector3.new(0.4, -0.5, 0.2),
		WindScale = 0.12,
		Locked = false,
	},
	["Лето (Summer)"] = {
		Texture = "rbxassetid://8983307836",
		CustomTexture = true,
		Color = Color3.fromRGB(255, 224, 112),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 0.32),
			NumberSequenceKeypoint.new(0.75, 0.24),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Squash = NumberSequence.new(0),
		Speed = NumberRange.new(0.6, 1.8),
		Lifetime = NumberRange.new(4, 7),
		LightEmission = 1,
		RotSpeed = NumberRange.new(-20, 20),
		DefaultRate = 100,
		BoxSize = Vector3.new(90, 4, 90),
		Height = -2,
		Direction = Enum.NormalId.Top,
		Spread = Vector2.new(45, 45),
		Acceleration = Vector3.new(0, 0.12, 0),
		WindScale = 0.04,
		Locked = false,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.1),
			NumberSequenceKeypoint.new(0.35, 0.8),
			NumberSequenceKeypoint.new(0.55, 0.05),
			NumberSequenceKeypoint.new(0.75, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		}),
	},
	["Дождь (Rain)"] = {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = Color3.fromRGB(185, 220, 255),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.46), NumberSequenceKeypoint.new(1, 0.38) }),
		Squash = NumberSequence.new(2.5),
		Speed = NumberRange.new(38, 55),
		Lifetime = NumberRange.new(2.2, 2.8),
		LightEmission = 0.65,
		RotSpeed = NumberRange.new(0, 0),
		DefaultRate = 1000,
		IsRain = true,
	},
	["Снегопад (Snow)"] = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = Color3.fromRGB(245, 250, 255),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 0.42) }),
		Squash = NumberSequence.new(0),
		Speed = NumberRange.new(6.0, 12.0),
		Lifetime = NumberRange.new(2.8, 3.8),
		LightEmission = 0.85,
		RotSpeed = NumberRange.new(-42, 42),
		DefaultRate = 500,
		IsSnow = true,
	},
	["Метель (Blizzard)"] = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = Color3.fromRGB(240, 248, 255),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(1, 0.46) }),
		Squash = NumberSequence.new(0.15),
		Speed = NumberRange.new(14, 24),
		Lifetime = NumberRange.new(2.5, 3.5),
		LightEmission = 0.85,
		RotSpeed = NumberRange.new(-85, 85),
		DefaultRate = 650,
		IsSnow = true,
	},
	["Туманная морось (Fog)"] = {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = Color3.fromRGB(200, 216, 238),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.40), NumberSequenceKeypoint.new(1, 0.32) }),
		Squash = NumberSequence.new(1.8),
		Speed = NumberRange.new(28, 42),
		Lifetime = NumberRange.new(2.4, 3.0),
		LightEmission = 0.55,
		RotSpeed = NumberRange.new(0, 0),
		DefaultRate = 750,
		IsRain = true,
	},
	["Лепестки сакуры (Sakura)"] = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = Color3.fromRGB(255, 168, 210),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 0.44) }),
		Squash = NumberSequence.new(0.2),
		Speed = NumberRange.new(6.0, 12.0),
		Lifetime = NumberRange.new(2.8, 3.8),
		LightEmission = 0.75,
		RotSpeed = NumberRange.new(-110, 110),
		DefaultRate = 500,
	},
	["Светлячки (Fireflies)"] = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = Color3.fromRGB(165, 255, 130),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.4, 0.65),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Squash = NumberSequence.new(0),
		Speed = NumberRange.new(4.0, 9.0),
		Lifetime = NumberRange.new(2.8, 3.8),
		LightEmission = 1.0,
		RotSpeed = NumberRange.new(-25, 25),
		DefaultRate = 400,
	},
	["Звёздная пыль (Starlight)"] = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = Color3.fromRGB(165, 140, 255),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.60),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Squash = NumberSequence.new(0),
		Speed = NumberRange.new(4.0, 10.0),
		Lifetime = NumberRange.new(2.8, 3.8),
		LightEmission = 1.0,
		RotSpeed = NumberRange.new(-45, 45),
		DefaultRate = 400,
	},
	["Пепел / Искры (Embers)"] = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = Color3.fromRGB(255, 125, 45),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.58),
			NumberSequenceKeypoint.new(0.8, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Squash = NumberSequence.new(0),
		Speed = NumberRange.new(6.0, 13.0),
		Lifetime = NumberRange.new(2.6, 3.6),
		LightEmission = 1.0,
		RotSpeed = NumberRange.new(-90, 90),
		DefaultRate = 450,
	},
}

local function syncSnowHaze(activeSnow)
	if activeSnow and not State.AtmoEnabled and not State.NoFog and isFutureLightingTechnology() then
		if not SnowHazeEffect or not SnowHazeEffect.Parent then
			local atmo = Instance.new("Atmosphere")
			atmo.Name = "_Tempo_SnowHaze"
			atmo.Density = 0.22
			atmo.Haze = 1.15
			atmo.Glare = 0.10
			atmo.Color = Color3.fromRGB(220, 232, 248)
			atmo.Decay = Color3.fromRGB(165, 182, 210)
			atmo.Parent = Lighting
			SnowHazeEffect = trackInst(atmo)
		end
	elseif SnowHazeEffect then
		safeDestroy(SnowHazeEffect)
		SnowHazeEffect = nil
	end
end

local function syncWeatherEngine()
	if not State.WeatherEnabled then
		safeDestroy(WeatherBox)
		WeatherBox = nil
		WeatherEmitter = nil
		syncSnowHaze(false)
		return
	end

	local prof = WEATHER_PROFILES[State.WeatherType] or WEATHER_PROFILES["Снегопад (Snow)"]
	local baseRate = State.WeatherRateManual and (tonumber(State.WeatherRate) or prof.DefaultRate or 500)
		or (prof.DefaultRate or (prof.IsRain and 1000 or 500))
	if not State.WeatherRateManual then
		State.WeatherRate = baseRate
	end
	local qMult = WEATHER_QUALITY_SCALE[State.WeatherQuality] or 1.0
	local finalRate = math.clamp(math.floor(baseRate * qMult + 0.5), 50, 1000)

	if not WeatherBox or WeatherBox.Parent ~= Workspace or not WeatherEmitter or WeatherEmitter.Parent ~= WeatherBox then
		if WeatherBox then
			safeDestroy(WeatherBox)
		end
		local part = Instance.new("Part")
		part.Name = "_Tempo_WeatherField"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		part.Transparency = 1
		part.Size = prof.BoxSize or Vector3.new(400, 10, 400)

		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local cam = Workspace.CurrentCamera
		local originPos = (hrp and hrp.Position) or (cam and cam.CFrame.Position) or Vector3.new(0, 20, 0)
		part.CFrame = CFrame.new(originPos.X, originPos.Y + (prof.Height or 80), originPos.Z)
		part.Parent = Workspace
		-- Страховочная очистка; Heartbeat восстановит активную погоду после удаления.
		Debris:AddItem(part, 300)

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "_Tempo_WeatherEmitter"
		pe.Texture = prof.CustomTexture and TempoEffects.ResolveParticleTexture(prof.Texture) or prof.Texture
		pe.Enabled = true
		pe.LightInfluence = 0
		pe.LockedToPart = prof.Locked ~= false
		pe.EmissionDirection = prof.Direction or Enum.NormalId.Bottom
		pe.SpreadAngle = prof.Spread or Vector2.new(180, 180)
		pe.Rate = finalRate
		pe.Parent = part

		WeatherBox = trackInst(part)
		WeatherEmitter = pe
	else
		WeatherBox.Size = prof.BoxSize or Vector3.new(400, 10, 400)
	end

	WeatherBox:SetAttribute("FollowHeight", prof.Height or 80)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		WeatherBox.CFrame = CFrame.new(hrp.Position.X, hrp.Position.Y + (prof.Height or 80), hrp.Position.Z)
	end

	local col = State.WeatherAutoColor and prof.Color or State.WeatherColor

	WeatherEmitter.Texture = prof.CustomTexture and TempoEffects.ResolveParticleTexture(prof.Texture) or prof.Texture
	WeatherEmitter.Enabled = true
	WeatherEmitter.LightInfluence = 0
	WeatherEmitter.LockedToPart = prof.Locked ~= false
	WeatherEmitter.EmissionDirection = prof.Direction or Enum.NormalId.Bottom
	WeatherEmitter.SpreadAngle = prof.Spread or Vector2.new(180, 180)
	WeatherEmitter.Color = (State.WeatherAutoColor and prof.ColorGradient) or ColorSequence.new(col)
	WeatherEmitter.Size = prof.Size
	WeatherEmitter.Squash = prof.Squash
	WeatherEmitter.Speed = prof.Speed
	WeatherEmitter.Lifetime = prof.Lifetime
	WeatherEmitter.LightEmission = prof.LightEmission
	WeatherEmitter.RotSpeed = prof.RotSpeed
	WeatherEmitter.Rate = finalRate
	local windScale = prof.WindScale or 1
	local gravity = prof.Acceleration or Vector3.new(0, -40, 0)
	WeatherEmitter.Acceleration = Vector3.new(
		State.WeatherWind * windScale + gravity.X,
		gravity.Y,
		State.WeatherWind * windScale * 0.5 + gravity.Z
	)

	WeatherEmitter.Transparency = prof.Transparency or NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.85, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})

	syncSnowHaze(prof.IsSnow == true)
end
TempoEffects.SyncWeatherEngine = syncWeatherEngine

-- ============================================================================
-- 7. МОДУЛЬ ВИЗУАЛОВ КАРТЫ FTAP (MAP, OCEAN & POISON HOLE)
-- ============================================================================
local SavedMapParts = {}
local SavedOceanParts = {}
local SavedPoisonParts = {}
local NeonAccentParts = {}

local function backupAndSetPart(cache, part, color, material)
	if not part or not part:IsA("BasePart") then
		return
	end
	if not cache[part] then
		cache[part] = {
			Color = part.Color,
			Material = part.Material,
			Transparency = part.Transparency,
		}
	end
	if color then
		part.Color = color
	end
	if material then
		part.Material = material
	end
end

local function restorePartCache(cache)
	for part, orig in pairs(cache) do
		if part and part.Parent then
			pcall(function()
				part.Color = orig.Color
				part.Material = orig.Material
				part.Transparency = orig.Transparency
			end)
		end
	end
	for k in pairs(cache) do
		cache[k] = nil
	end
end

local function isGrassOrLeafPart(part)
	if part.Material == Enum.Material.Grass or part.Material == Enum.Material.LeafyGrass then
		return true
	end
	local r, g, b = part.Color.R, part.Color.G, part.Color.B
	if g > 0.35 and g > r * 1.25 and g > b * 1.25 then
		return true
	end
	local lower = string.lower(part.Name)
	return (string.find(lower, "grass") ~= nil or string.find(lower, "leaf") ~= nil or string.find(lower, "leaves") ~= nil or string.find(lower, "bush") ~= nil)
end

-- module-level state
local SavedSeasonParts = {}

local function isInsideAncestor(inst, ancestor)
	if not inst or not ancestor then
		return false
	end
	local cur = inst.Parent
	while cur do
		if cur == ancestor then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function applySeasonMapPaint(season)
	local mapFolder = Workspace:FindFirstChild("Map")
	if not mapFolder or not season or season == "Off" or (not State.SeasonsEnabled and not State.AutoSeasonCycle) then
		restorePartCache(SavedSeasonParts)
		return
	end

	local tweened = mapFolder:FindFirstChild("AlwaysHereTweenedObjects")
	local oceanFolder = tweened and tweened:FindFirstChild("Ocean")
	local holeFolder = mapFolder:FindFirstChild("Hole")

	for _, part in ipairs(mapFolder:GetDescendants()) do
		if not part:IsA("BasePart") or string.find(part.Name, "^_Tempo_") then
			continue
		end
		if isInsideAncestor(part, oceanFolder) or isInsideAncestor(part, holeFolder) then
			continue
		end
		local lower = string.lower(part.Name)
		if string.find(lower, "water") or string.find(lower, "ocean") or string.find(lower, "poison") then
			continue
		end

		local isFoliage = isGrassOrLeafPart(part)
		local isLeafOnly = (string.find(lower, "leaf") ~= nil or string.find(lower, "leaves") ~= nil or string.find(lower, "bush") ~= nil or part.Material == Enum.Material.LeafyGrass)
		local isConcrete = (part.Material == Enum.Material.Concrete or part.Material == Enum.Material.Asphalt or part.Material == Enum.Material.Cobblestone or string.find(lower, "road") ~= nil or string.find(lower, "path") ~= nil or string.find(lower, "sidewalk") ~= nil)

		if not isFoliage and not isConcrete then
			continue
		end

		if season == "Winter" then
			if isFoliage then
				backupAndSetPart(SavedSeasonParts, part, Color3.new(1, 1, 1), Enum.Material.Snow)
			elseif isConcrete then
				backupAndSetPart(SavedSeasonParts, part, Color3.fromRGB(226, 234, 246), nil)
			end
		elseif season == "Autumn" then
			if isFoliage then
				local autumnCol = isLeafOnly and Color3.fromRGB(232, 148, 48) or Color3.fromRGB(218, 122, 46)
				local origMat = SavedSeasonParts[part] and SavedSeasonParts[part].Material or part.Material
				backupAndSetPart(SavedSeasonParts, part, autumnCol, origMat)
			elseif isConcrete then
				backupAndSetPart(SavedSeasonParts, part, Color3.fromRGB(98, 88, 80), nil)
			end
		elseif season == "Spring" then
			if isFoliage then
				local springCol = isLeafOnly and Color3.fromRGB(255, 174, 210) or Color3.fromRGB(136, 220, 128)
				local origMat = SavedSeasonParts[part] and SavedSeasonParts[part].Material or part.Material
				backupAndSetPart(SavedSeasonParts, part, springCol, origMat)
			elseif isConcrete then
				backupAndSetPart(SavedSeasonParts, part, Color3.fromRGB(150, 148, 158), nil)
			end
		elseif season == "Summer" then
			if isFoliage then
				local origMat = SavedSeasonParts[part] and SavedSeasonParts[part].Material or part.Material
				backupAndSetPart(SavedSeasonParts, part, Color3.fromRGB(64, 178, 76), origMat)
			elseif isConcrete then
				backupAndSetPart(SavedSeasonParts, part, Color3.fromRGB(140, 142, 146), nil)
			end
		end
	end
end

-- Ключевые точки 24-часового живого цикла (Ночь -> Утро -> День -> Закат -> Ночь)
local TIME_CYCLE_KEYFRAMES = {
	{
		Hour = 0.0,
		Brightness = 0.85,
		Ambient = Color3.fromRGB(34, 40, 68),
		OutdoorAmbient = Color3.fromRGB(52, 62, 102),
		ColorShift_Top = Color3.fromRGB(65, 90, 165),
		ColorShift_Bottom = Color3.fromRGB(24, 28, 52),
	},
	{
		Hour = 6.5,
		Brightness = 1.85,
		Ambient = Color3.fromRGB(118, 102, 112),
		OutdoorAmbient = Color3.fromRGB(168, 142, 148),
		ColorShift_Top = Color3.fromRGB(255, 182, 138),
		ColorShift_Bottom = Color3.fromRGB(130, 110, 135),
	},
	{
		Hour = 13.0,
		Brightness = 2.65,
		Ambient = Color3.fromRGB(122, 130, 145),
		OutdoorAmbient = Color3.fromRGB(168, 178, 196),
		ColorShift_Top = Color3.fromRGB(255, 246, 232),
		ColorShift_Bottom = Color3.fromRGB(145, 162, 185),
	},
	{
		Hour = 18.2,
		Brightness = 1.95,
		Ambient = Color3.fromRGB(115, 76, 88),
		OutdoorAmbient = Color3.fromRGB(164, 104, 102),
		ColorShift_Top = Color3.fromRGB(255, 134, 82),
		ColorShift_Bottom = Color3.fromRGB(112, 66, 96),
	},
	{
		Hour = 24.0,
		Brightness = 0.85,
		Ambient = Color3.fromRGB(34, 40, 68),
		OutdoorAmbient = Color3.fromRGB(52, 62, 102),
		ColorShift_Top = Color3.fromRGB(65, 90, 165),
		ColorShift_Bottom = Color3.fromRGB(24, 28, 52),
	},
}

local function sampleTimeCycleLighting(clockHour)
	local ct = clockHour % 24
	local k1 = TIME_CYCLE_KEYFRAMES[1]
	local k2 = TIME_CYCLE_KEYFRAMES[#TIME_CYCLE_KEYFRAMES]
	for i = 1, #TIME_CYCLE_KEYFRAMES - 1 do
		local a = TIME_CYCLE_KEYFRAMES[i]
		local b = TIME_CYCLE_KEYFRAMES[i + 1]
		if ct >= a.Hour and ct <= b.Hour then
			k1 = a
			k2 = b
			break
		end
	end
	local span = math.max(0.001, k2.Hour - k1.Hour)
	local rawT = math.clamp((ct - k1.Hour) / span, 0, 1)
	local smoothT = rawT * rawT * (3 - 2 * rawT)
	return {
		Brightness = lerpNum(k1.Brightness, k2.Brightness, smoothT),
		Ambient = k1.Ambient:Lerp(k2.Ambient, smoothT),
		OutdoorAmbient = k1.OutdoorAmbient:Lerp(k2.OutdoorAmbient, smoothT),
		ColorShift_Top = k1.ColorShift_Top:Lerp(k2.ColorShift_Top, smoothT),
		ColorShift_Bottom = k1.ColorShift_Bottom:Lerp(k2.ColorShift_Bottom, smoothT),
	}
end

local SEASON_ORDER = { "Spring", "Summer", "Autumn", "Winter" }
local CurrentRainDim = 0
local SeasonTimerAccum = 0
local LowCloudRateSyncAccum = 0

local function syncSeasonAutoWeather()
	if not State.AutoWeather then
		return
	end
	local s = State.CurrentSeason
	local previousType = State.WeatherType
	if s == "Winter" then
		State.WeatherEnabled = true
		if State.WeatherType ~= "Снегопад (Snow)" and State.WeatherType ~= "Метель (Blizzard)" then
			State.WeatherType = "Снегопад (Snow)"
		end
	elseif s == "Autumn" then
		State.WeatherEnabled = true
		if State.WeatherType ~= "Дождь (Rain)" and State.WeatherType ~= "Туманная морось (Fog)" then
			State.WeatherType = "Дождь (Rain)"
		end
	elseif s == "Spring" then
		State.WeatherEnabled = true
		State.WeatherType = "Весна (Spring)"
	elseif s == "Summer" then
		-- Golden pollen by day, glowing fireflies at night; never silently off.
		State.WeatherEnabled = true
		State.WeatherType = "Лето (Summer)"
	end
	if previousType ~= State.WeatherType then
		State.WeatherRateManual = false
	end
	syncWeatherEngine()
	pushLiveUIValue("WeatherEnabled", State.WeatherEnabled)
	pushLiveUIValue("WeatherType", State.WeatherType)
	pushLiveUIValue("WeatherRate", State.WeatherRate)
end

local function applyFTAPMapTheme()
	local mapFolder = Workspace:FindFirstChild("Map")
	if State.MapTheme == "Оригинал (Стандарт)" or not mapFolder then
		restorePartCache(SavedMapParts)
		return
	end

	local themes = {
		["Зимняя сказка (Snow)"] = {
			GrassColor = Color3.fromRGB(242, 248, 255),
			GrassMat = Enum.Material.Sand,
			GroundColor = Color3.fromRGB(195, 212, 232),
		},
		["Сакура (Cherry Blossom)"] = {
			GrassColor = Color3.fromRGB(255, 172, 208),
			GrassMat = Enum.Material.SmoothPlastic,
			GroundColor = Color3.fromRGB(238, 224, 232),
		},
		["Неоновый Киберпанк (Cyber Dark)"] = {
			GrassColor = Color3.fromRGB(26, 22, 48),
			GrassMat = Enum.Material.SmoothPlastic,
			GroundColor = Color3.fromRGB(16, 18, 28),
		},
		["Золотая Осень (Autumn)"] = {
			GrassColor = Color3.fromRGB(218, 122, 46),
			GrassMat = Enum.Material.LeafyGrass,
			GroundColor = Color3.fromRGB(98, 76, 58),
		},
		["Свой цвет карты (Custom)"] = {
			GrassColor = State.MapGrassColor,
			GrassMat = nil,
			GroundColor = State.MapGroundColor,
		},
	}

	local cfg = themes[State.MapTheme]
	if not cfg then
		return
	end

	for _, desc in ipairs(mapFolder:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.95 then
			local pathLower = string.lower(desc:GetFullName())
			local isOceanOrHole = string.find(pathLower, "ocean") ~= nil or string.find(pathLower, "poison") ~= nil
			if not isOceanOrHole then
				if isGrassOrLeafPart(desc) then
					backupAndSetPart(SavedMapParts, desc, cfg.GrassColor, cfg.GrassMat)
				elseif desc.Material == Enum.Material.Concrete or desc.Material == Enum.Material.Slate or desc.Material == Enum.Material.Cobblestone or desc.Material == Enum.Material.Asphalt then
					backupAndSetPart(SavedMapParts, desc, cfg.GroundColor, nil)
				end
			end
		end
	end
end

local function updateOceanVisuals(overrideColor)
	local mapFolder = Workspace:FindFirstChild("Map")
	if not State.OceanCustom or not mapFolder then
		restorePartCache(SavedOceanParts)
		return
	end

	local col = overrideColor or State.OceanColor
	local mat = Enum.Material[State.OceanMaterial] or Enum.Material.Glass

	pcall(function()
		local tweened = mapFolder:FindFirstChild("AlwaysHereTweenedObjects")
		local ocean = tweened and tweened:FindFirstChild("Ocean")
		local targetRoot = (ocean and ocean:FindFirstChild("Object") and ocean.Object:FindFirstChild("ObjectModel")) or ocean
		if targetRoot then
			for _, obj in ipairs(targetRoot:GetDescendants()) do
				if obj:IsA("BasePart") then
					backupAndSetPart(SavedOceanParts, obj, col, mat)
				end
			end
		end
	end)
end

local function updatePoisonVisuals()
	local mapFolder = Workspace:FindFirstChild("Map")
	if not State.PoisonCustom or not mapFolder then
		restorePartCache(SavedPoisonParts)
		return
	end

	pcall(function()
		local hole = mapFolder:FindFirstChild("Hole")
		if hole then
			for _, obj in ipairs(hole:GetDescendants()) do
				if obj:IsA("BasePart") and (string.find(string.lower(obj.Name), "poison") or obj.Material == Enum.Material.Neon) then
					backupAndSetPart(SavedPoisonParts, obj, State.PoisonColor, Enum.Material.Neon)
				end
			end
		end
		local factory = mapFolder:FindFirstChild("FactoryIsland")
		if factory then
			for _, obj in ipairs(factory:GetDescendants()) do
				if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "poison") then
					backupAndSetPart(SavedPoisonParts, obj, State.PoisonColor, Enum.Material.Neon)
				end
			end
		end
	end)
end

local function updateMapNeonAccents()
	local mapFolder = Workspace:FindFirstChild("Map")
	if not State.MapNeonAccents or not mapFolder then
		restorePartCache(NeonAccentParts)
		return
	end

	for _, obj in ipairs(mapFolder:GetDescendants()) do
		if obj:IsA("BasePart") then
			local n = string.lower(obj.Name)
			if n == "border" or string.find(n, "neon") or string.find(n, "trim") or string.find(n, "lamp") or string.find(n, "light") then
				backupAndSetPart(NeonAccentParts, obj, State.CosmeticColor1, Enum.Material.Neon)
			end
		end
	end
end

-- Эффект мокрой карты после дождя / RTX-глянец (Wet / Glossy Map Reflections)
local SavedWetParts = {}
local function applyWetMapShader()
	local mapFolder = Workspace:FindFirstChild("Map")
	if not State.WetMapEnabled or not mapFolder then
		for part, orig in pairs(SavedWetParts) do
			if part and part.Parent then
				pcall(function()
					part.Reflectance = orig.Reflectance
					part.Material = orig.Material
				end)
			end
		end
		SavedWetParts = {}
		return
	end

	for _, desc in ipairs(mapFolder:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Transparency < 0.9 and desc.Material ~= Enum.Material.Neon then
			if not SavedWetParts[desc] then
				SavedWetParts[desc] = {
					Reflectance = desc.Reflectance,
					Material = desc.Material,
				}
			end
			pcall(function()
				if desc.Material == Enum.Material.Concrete or desc.Material == Enum.Material.Asphalt or desc.Material == Enum.Material.Slate or desc.Material == Enum.Material.Plastic then
					desc.Material = Enum.Material.SmoothPlastic
				end
				desc.Reflectance = State.WetMapReflectance
			end)
		end
	end
end

-- Реалистичная живая 3D-вода Океана FTAP и Хождение по воде
-- module-level state
local SavedOceanCollide = {}

local function applyNonSwimmableWater()
	local mapFolder = Workspace:FindFirstChild("Map")
	local tweened = mapFolder and mapFolder:FindFirstChild("AlwaysHereTweenedObjects")
	local ocean = tweened and tweened:FindFirstChild("Ocean")

	if not State.NonSwimmableWater or not ocean then
		for part, origCollide in pairs(SavedOceanCollide) do
			if part and part.Parent then
				pcall(function()
					part.CanCollide = origCollide
				end)
			end
		end
		table.clear(SavedOceanCollide)
		return
	end

	for _, desc in ipairs(ocean:GetDescendants()) do
		if not desc:IsA("BasePart") or string.find(desc.Name, "^_Tempo_") then
			continue
		end
		if SavedOceanCollide[desc] == nil then
			SavedOceanCollide[desc] = desc.CanCollide
		end
		pcall(function()
			desc.CanCollide = true
		end)
	end
end

local function syncTerrainWaterProps()
	local tr = Workspace:FindFirstChildOfClass("Terrain")
	if not tr then
		return
	end
	if State.DynamicWaterEnabled then
		pcall(function()
			tr.WaterWaveSize = State.WaterWaveSize
			tr.WaterWaveSpeed = State.WaterWaveSpeed
			tr.WaterTransparency = State.WaterTransparency
			tr.WaterColor = State.WaterColor
			tr.WaterReflectance = 1
		end)
	else
		pcall(function()
			tr.WaterWaveSize = OriginalTerrainWater.WaterWaveSize
			tr.WaterWaveSpeed = OriginalTerrainWater.WaterWaveSpeed
			tr.WaterTransparency = OriginalTerrainWater.WaterTransparency
			tr.WaterColor = OriginalTerrainWater.WaterColor
			tr.WaterReflectance = OriginalTerrainWater.WaterReflectance
		end)
	end
end

-- module-level state
local DynamicWaterBeams = {}

local function applyDynamicTerrainWater()
	if not State.DynamicWaterEnabled then
		for i = 1, #DynamicWaterBeams do
			local entry = DynamicWaterBeams[i]
			if entry then
				safeDestroy(entry.Beam)
				safeDestroy(entry.Att0)
				safeDestroy(entry.Att1)
			end
		end
		table.clear(DynamicWaterBeams)
		syncTerrainWaterProps()
		return
	end

	local colorSeq = ColorSequence.new(State.WaterColor)
	local baseTrans = math.clamp(State.WaterTransparency, 0, 1)
	local midTrans = math.clamp(baseTrans - 0.15, 0, 1)
	local transSeq = NumberSequence.new({
		NumberSequenceKeypoint.new(0, baseTrans),
		NumberSequenceKeypoint.new(0.5, midTrans),
		NumberSequenceKeypoint.new(1, baseTrans),
	})
	local texSpeed = math.clamp(State.WaterWaveSpeed * 0.15, 0.2, 3)

	if #DynamicWaterBeams > 0 then
		local aliveCount = 0
		for i = 1, #DynamicWaterBeams do
			local entry = DynamicWaterBeams[i]
			if not entry or not entry.Beam or not entry.Beam.Parent then
				continue
			end
			entry.Beam.Color = colorSeq
			entry.Beam.Transparency = transSeq
			entry.Beam.TextureSpeed = texSpeed
			aliveCount += 1
		end
		if aliveCount > 0 then
			syncTerrainWaterProps()
			return
		end
		table.clear(DynamicWaterBeams)
	end

	local mapFolder = Workspace:FindFirstChild("Map")
	local tweened = mapFolder and mapFolder:FindFirstChild("AlwaysHereTweenedObjects")
	local ocean = tweened and tweened:FindFirstChild("Ocean")
	local objFolder = ocean and ocean:FindFirstChild("Object")
	local model = objFolder and objFolder:FindFirstChild("ObjectModel")
	if not model then
		syncTerrainWaterProps()
		return
	end

	local beamCount = 0
	for _, part in ipairs(model:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end
		if beamCount >= 24 then
			break
		end

		local halfY = part.Size.Y * 0.5
		local halfZ = part.Size.Z * 0.5

		local att0 = Instance.new("Attachment")
		att0.Name = "_Tempo_WaterWaveAtt0"
		att0.Position = Vector3.new(0, halfY + 0.08, -halfZ)
		att0.Parent = part

		local att1 = Instance.new("Attachment")
		att1.Name = "_Tempo_WaterWaveAtt1"
		att1.Position = Vector3.new(0, halfY + 0.08, halfZ)
		att1.Parent = part

		local beam = Instance.new("Beam")
		beam.Name = "_Tempo_WaterWaveBeam"
		beam.Attachment0 = att0
		beam.Attachment1 = att1
		beam.Width0 = math.clamp(part.Size.X, 2, 60)
		beam.Width1 = math.clamp(part.Size.X, 2, 60)
		beam.Texture = "rbxassetid://243660364"
		beam.TextureSpeed = texSpeed
		beam.TextureLength = 4
		beam.LightEmission = 0.6
		beam.FaceCamera = true
		beam.Color = colorSeq
		beam.Transparency = transSeq
		beam.Parent = part

		beamCount += 1
		DynamicWaterBeams[beamCount] = {
			Beam = trackInst(beam),
			Att0 = trackInst(att0),
			Att1 = trackInst(att1),
		}
	end

	syncTerrainWaterProps()
end

-- ============================================================================
-- 8. МОДУЛЬ КАСТОМИЗАЦИИ ЛУЧА ГРАБА FTAP (GRAB BEAM SUITE)
-- ============================================================================
local GRAB_SKIN_TEXTURES = {
	["Default"] = "rbxassetid://124302285576089",
	["Laser Glow"] = "rbxassetid://7047322890",
	["Plasma Wave"] = "rbxassetid://8656483322",
	["Spark Stream"] = "rbxassetid://15502511288",
	["Cosmic Beam"] = "rbxassetid://600830446",
	["Sakura Ribbon"] = "rbxassetid://15983968922",
	["Stylized Flow"] = "rbxassetid://18351376859",
	["No Texture"] = "",
}

local ActiveGrabFX = {
	Model = nil,
	Beam = nil,
	SoftCoreBeam = nil,
	OrigBeamProps = nil,
	GrabPart = nil,
	DragPart = nil,
	Orb = nil,
	Light = nil,
	SparkEmitter = nil,
	TargetHL = nil,
	LinksFolder = nil,
	Links = {},
	WindBoardPart = nil,
	WindAtt = nil,
	WindEmitter = nil,
	LastBoardPos = nil,
	AeroNodes = {},
	LastWindEmitAt = 0,
	SnapConn = nil,
	DescConn = nil,
	WasGrabActive = false,
	LastSnapPos = nil,
	SparkCursor = 0,
	SparkTextures = {
		"rbxassetid://15502508460",
		"rbxassetid://15502510289",
		"rbxassetid://15502507918",
		"rbxassetid://15502509398",
		"rbxassetid://15502511911",
		"rbxassetid://600831635",
		"rbxassetid://600832720",
		"rbxassetid://600886090",
		"rbxassetid://600833862",
		"rbxassetid://600835177",
		"rbxasset://textures/particles/sparkles_main.dds",
	},
}

ActiveGrabFX.PickSparkTexture = function(offset)
	local list = ActiveGrabFX.SparkTextures
	ActiveGrabFX.SparkCursor = ((ActiveGrabFX.SparkCursor + (offset or 1) - 1) % #list) + 1
	return list[ActiveGrabFX.SparkCursor]
end

ActiveGrabFX.ScheduleVFXCleanup = function(part, lifetime)
	if not part then
		return
	end
	local life = math.clamp(lifetime or 0.5, 0.1, 1.2)
	pcall(function()
		Debris:AddItem(part, life)
	end)
	task.delay(life + 0.05, function()
		if part and part.Parent then
			pcall(function()
				part:Destroy()
			end)
		end
	end)
end

-- ============================================================================
-- SOUNDSCAPE: SNAP SOUND (ОТПУСКАНИЕ ЛИНИИ) И WIND SOUND (СВИСТ ВЕТРА В ПОЛЕТЕ)
-- ============================================================================
do
	local SoundService = game:GetService("SoundService")

	-- Гарантируем наличие math.lerp на любом клиенте / экзекуторе
	local math = (type(math.lerp) == "function") and math or setmetatable({
		lerp = function(a, b, t)
			return a + (b - a) * t
		end,
	}, { __index = math })

	local WindAudio = {
		Sound = nil,
		LastSnapAt = 0,
	}

	-- 2D-звук в Roblox должен находиться в SoundService (или Workspace), а НЕ в Camera
	local function resolveWindSoundParent()
		if SoundService then
			return SoundService
		end
		return Workspace
	end

	-- Надёжный локальный звук свиста ветра клиента Roblox (никогда не блокируется приватностью аудио)
	local function resolveWindSoundId()
		local char = LocalPlayer and LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local ff = hrp and hrp:FindFirstChild("FreeFalling")
		if ff and ff:IsA("Sound") and type(ff.SoundId) == "string" and ff.SoundId ~= "" then
			return ff.SoundId
		end
		return "rbxasset://sounds/action_falling.mp3"
	end

	-- Создаётся строго один раз (без дублей и эха) в SoundService
	ActiveGrabFX.EnsureWindSound = function()
		local host = resolveWindSoundParent()
		if WindAudio.Sound and WindAudio.Sound.Parent then
			if host and WindAudio.Sound.Parent ~= host then
				pcall(function()
					WindAudio.Sound.Parent = host
				end)
			end
			return WindAudio.Sound
		end

		if host then
			for _, ch in ipairs(host:GetChildren()) do
				if ch:IsA("Sound") and ch.Name == "_Tempo_WindLoopSound" then
					pcall(function()
						ch:Stop()
						ch:Destroy()
					end)
				end
			end
		end

		local snd = Instance.new("Sound")
		snd.Name = "_Tempo_WindLoopSound"
		snd.SoundId = resolveWindSoundId()
		snd.Looped = true
		snd.Volume = 0
		snd.PlaybackSpeed = 0.8
		snd.Parent = host
		WindAudio.Sound = trackInst(snd)
		return snd
	end

	ActiveGrabFX.StopAndClearWindSound = function()
		if WindAudio.Sound then
			pcall(function()
				WindAudio.Sound.Volume = 0
				WindAudio.Sound:Stop()
				WindAudio.Sound:Destroy()
			end)
		end
		WindAudio.Sound = nil
	end

	-- Snap Sound: звук в точке отпускания линии (по умолчанию SnapSoundEnabled = false)
	ActiveGrabFX.PlaySnapSound = function(burstPos)
		if not State.SnapSoundEnabled then
			return
		end
		if not burstPos then
			return
		end
		local now = tick()
		if now - (WindAudio.LastSnapAt or 0) < 0.08 then
			return
		end
		WindAudio.LastSnapAt = now

		local sndPart = Instance.new("Part")
		sndPart.Name = "_Tempo_SnapSoundPart"
		sndPart.Anchored = true
		sndPart.CanCollide = false
		sndPart.CanTouch = false
		sndPart.CanQuery = false
		sndPart.Massless = true
		sndPart.CastShadow = false
		sndPart.Transparency = 1
		sndPart.Size = Vector3.new(0.2, 0.2, 0.2)
		sndPart.CFrame = CFrame.new(burstPos)
		sndPart.Parent = Workspace
		ActiveGrabFX.ScheduleVFXCleanup(sndPart, 1.0)

		local snd = Instance.new("Sound")
		snd.Name = "_Tempo_SnapSound"
		snd.SoundId = "rbxassetid://9120769331"
		snd.Looped = false
		snd.Volume = 0.8
		snd.PlaybackSpeed = math.random(90, 110) / 100
		snd.RollOffMaxDistance = 120
		snd.RollOffMinDistance = 10
		snd.Parent = sndPart

		pcall(function()
			snd:Play()
		end)
	end

	-- Heartbeat: скорость только персонажа; доска не должна включать звук сама по себе.
	ActiveGrabFX.StepWindSound = function(dt)
		local snd = ActiveGrabFX.EnsureWindSound()
		if not snd then
			return
		end

		if not State.WindSoundEnabled then
			snd.Volume = 0
			snd.PlaybackSpeed = 0.8
			if snd.IsPlaying then
				snd:Pause()
			end
			return
		end

		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local flightSpeed = (hrp and hum and hum.Health > 0) and hrp.AssemblyLinearVelocity.Magnitude or 0
		local speedAlpha = math.clamp((flightSpeed - 30) / 90, 0, 1)
		local maxVol = math.clamp(State.WindSoundVolume or 0.5, 0, 1)
		local targetVol = math.lerp(0, maxVol, speedAlpha)
		local targetPitch = math.lerp(0.8, 1.5, speedAlpha)
		local alpha = math.clamp((dt or 0) * (flightSpeed > 30 and 6.5 or 10), 0, 1)

		snd.Volume = math.lerp(snd.Volume, targetVol, alpha)
		snd.PlaybackSpeed = math.lerp(snd.PlaybackSpeed, targetPitch, alpha)

		if flightSpeed > 30 then
			if not snd.IsPlaying then
				snd:Play()
			end
		elseif snd.Volume <= 0.001 then
			-- Плавно затихаем, затем ставим на паузу вместо Stop().
			snd.Volume = 0
			snd.PlaybackSpeed = 0.8
			if snd.IsPlaying then
				snd:Pause()
			end
		end
	end

	-- Инициализируем единственный экземпляр звука ветра при старте скрипта
	pcall(ActiveGrabFX.EnsureWindSound)
end

local function spawnGrabSnapBurst(burstPos)
	if not burstPos then
		return
	end
	if ActiveGrabFX.PlaySnapSound then
		ActiveGrabFX.PlaySnapSound(burstPos)
	end
	if not State.GrabSnapBurst then
		return
	end

	local now = tick()
	local burstCol = State.GrabRainbow and Color3.fromHSV((now * 0.25 * State.GrabRainbowSpeed) % 1, 0.88, 1) or State.GrabColor1
	local burstCol2 = State.GrabRainbow and Color3.fromHSV(((now * 0.25 * State.GrabRainbowSpeed) + 0.18) % 1, 0.88, 1) or State.GrabColor2
	local style = State.GrabSnapStyle or "Supernova Burst"

	local function makeRingMeshPart(name, cframe, color, initScale, initTrans, initPartSize, lifeSec)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = initTrans
		p.Size = initPartSize or Vector3.new(1, 1, 1)
		p.CFrame = cframe
		p.Parent = Workspace
		Debris:AddItem(p, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(p, lifeSec or 0.5)

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://3270017"
		mesh.Scale = initScale
		mesh.Parent = p
		return p, mesh
	end

	-- 1. FLASH: короткий хлесткий световой щелчок (0.08с PointLight + 0.10с Neon Ball 2x2x2)
	if style == "Flash" then
		local flashSphere = Instance.new("Part")
		flashSphere.Name = "_Tempo_GrabSnapFlash"
		flashSphere.Shape = Enum.PartType.Ball
		flashSphere.Material = Enum.Material.Neon
		flashSphere.Color = burstCol
		flashSphere.Anchored = true
		flashSphere.CanCollide = false
		flashSphere.CanTouch = false
		flashSphere.CanQuery = false
		flashSphere.Massless = true
		flashSphere.CastShadow = false
		flashSphere.Transparency = 0.45
		flashSphere.Size = Vector3.new(0.45, 0.45, 0.45)
		flashSphere.CFrame = CFrame.new(burstPos)
		flashSphere.Parent = Workspace
		Debris:AddItem(flashSphere, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(flashSphere, 0.5)

		local light = Instance.new("PointLight")
		light.Name = "_Tempo_GrabFlashLight"
		light.Color = burstCol
		light.Brightness = 2.5
		light.Range = 12
		light.Shadows = false
		light.Parent = flashSphere

		pcall(function()
			TweenService:Create(light, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Brightness = 0,
				Range = 0,
			}):Play()
			TweenService:Create(flashSphere, TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(2.2, 2.2, 2.2),
				Transparency = 1,
			}):Play()
		end)
		return
	end

	-- 2. SHOCKWAVE: 2 объемных 3D-кольца (rbxassetid://3270017) — горизонтальное + вертикальное, 1 -> 6 за 0.25с
	if style == "Shockwave" then
		local horizCF = CFrame.new(burstPos) * CFrame.Angles(math.rad(90), 0, 0)
		local vertCF = CFrame.new(burstPos) * CFrame.Angles(0, math.rad(math.random(0, 180)), 0)

		local ringH, meshH = makeRingMeshPart(
			"_Tempo_GrabSnapShockH",
			horizCF,
			burstCol,
			Vector3.new(1, 1, 1.15),
			0.12,
			Vector3.new(1, 1, 1),
			0.5
		)
		local ringV, meshV = makeRingMeshPart(
			"_Tempo_GrabSnapShockV",
			vertCF,
			burstCol2,
			Vector3.new(1, 1, 1.15),
			0.18,
			Vector3.new(1, 1, 1),
			0.5
		)

		local springInfo = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local fadeInfo = TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

		pcall(function()
			TweenService:Create(meshH, springInfo, {
				Scale = Vector3.new(5.5, 5.5, 1.45),
			}):Play()
			TweenService:Create(ringH, fadeInfo, {
				Size = Vector3.new(5.5, 0.6, 5.5),
				Transparency = 1,
			}):Play()
			TweenService:Create(meshV, springInfo, {
				Scale = Vector3.new(5.5, 5.5, 1.35),
			}):Play()
			TweenService:Create(ringV, fadeInfo, {
				Size = Vector3.new(5.5, 5.5, 0.6),
				Transparency = 1,
			}):Play()
		end)
		return
	end

	-- 3. NEON BURST: сфера Ball (Neon, 0.5 -> 4, Transparency 0 -> 1 за 0.30с) + искры с новыми текстурами
	if style == "Neon Burst" then
		local sphere = Instance.new("Part")
		sphere.Name = "_Tempo_GrabSnapNeonSphere"
		sphere.Shape = Enum.PartType.Ball
		sphere.Material = Enum.Material.Neon
		sphere.Color = burstCol
		sphere.Anchored = true
		sphere.CanCollide = false
		sphere.CanTouch = false
		sphere.CanQuery = false
		sphere.Massless = true
		sphere.CastShadow = false
		sphere.Transparency = 0.08
		sphere.Size = Vector3.new(0.5, 0.5, 0.5)
		sphere.CFrame = CFrame.new(burstPos)
		sphere.Parent = Workspace
		Debris:AddItem(sphere, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(sphere, 0.5)

		pcall(function()
			TweenService:Create(sphere, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(4, 4, 4),
				Transparency = 1,
				Color = burstCol2,
			}):Play()
		end)

		local burstHost = Instance.new("Part")
		burstHost.Name = "_Tempo_GrabSnapNeonHost"
		burstHost.Shape = Enum.PartType.Ball
		burstHost.Anchored = true
		burstHost.CanCollide = false
		burstHost.CanTouch = false
		burstHost.CanQuery = false
		burstHost.Massless = true
		burstHost.CastShadow = false
		burstHost.Transparency = 1
		burstHost.Size = Vector3.new(0.5, 0.5, 0.5)
		burstHost.CFrame = CFrame.new(burstPos)
		burstHost.Parent = Workspace
		Debris:AddItem(burstHost, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(burstHost, 0.5)

		local burstAtt = Instance.new("Attachment")
		burstAtt.Name = "NeonBurstAttachment"
		burstAtt.Parent = burstHost

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "_Tempo_GrabSnapNeonSparks"
		sparks.Texture = ActiveGrabFX.PickSparkTexture(1)
		sparks.Rate = 0
		sparks.Color = ColorSequence.new(burstCol, burstCol2)
		sparks.LightEmission = 0.85
		sparks.LightInfluence = 0
		sparks.Lifetime = NumberRange.new(0.20, 0.34)
		sparks.Speed = NumberRange.new(22, 30)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Drag = 5
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.3, 0.46),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.55, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Parent = burstAtt

		local sparks2 = sparks:Clone()
		sparks2.Name = "_Tempo_GrabSnapNeonSparks2"
		sparks2.Texture = ActiveGrabFX.PickSparkTexture(2)
		sparks2.Parent = burstAtt

		local light = Instance.new("PointLight")
		light.Name = "_Tempo_GrabSnapNeonLight"
		light.Color = burstCol
		light.Brightness = 2.2
		light.Range = 11
		light.Shadows = false
		light.Parent = burstHost

		pcall(function()
			TweenService:Create(light, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Brightness = 0,
				Range = 0,
			}):Play()
			sparks:Emit(18)
			sparks2:Emit(14)
		end)
		return
	end

	-- 4. IMPLOSION: вакуумное схлопывание сферы Ball + частицы внутрь (<= 0.50с)
	if style == "Implosion" then
		local shell = Instance.new("Part")
		shell.Name = "_Tempo_GrabSnapImplodeSphere"
		shell.Shape = Enum.PartType.Ball
		shell.Material = Enum.Material.ForceField
		shell.Color = burstCol
		shell.Anchored = true
		shell.CanCollide = false
		shell.CanTouch = false
		shell.CanQuery = false
		shell.Massless = true
		shell.CastShadow = false
		shell.Transparency = 0.35
		shell.Size = Vector3.new(4.2, 4.2, 4.2)
		shell.CFrame = CFrame.new(burstPos)
		shell.Parent = Workspace
		Debris:AddItem(shell, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(shell, 0.5)

		pcall(function()
			TweenService:Create(shell, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
				Size = Vector3.new(0.25, 0.25, 0.25),
				Transparency = 1,
			}):Play()
		end)

		local implodeHost = Instance.new("Part")
		implodeHost.Name = "_Tempo_GrabSnapImplodeHost"
		implodeHost.Shape = Enum.PartType.Ball
		implodeHost.Anchored = true
		implodeHost.CanCollide = false
		implodeHost.CanTouch = false
		implodeHost.CanQuery = false
		implodeHost.Massless = true
		implodeHost.CastShadow = false
		implodeHost.Transparency = 1
		implodeHost.Size = Vector3.new(4.4, 4.4, 4.4)
		implodeHost.CFrame = CFrame.new(burstPos)
		implodeHost.Parent = Workspace
		Debris:AddItem(implodeHost, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(implodeHost, 0.5)

		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "_Tempo_GrabSnapImplodeParticles"
		emitter.Texture = ActiveGrabFX.PickSparkTexture(1)
		emitter.Rate = 0
		emitter.Color = ColorSequence.new(burstCol2, burstCol)
		emitter.LightEmission = 0.9
		emitter.LightInfluence = 0
		emitter.LockedToPart = true
		pcall(function()
			emitter.Shape = Enum.ParticleEmitterShape.Sphere
			emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		end)
		emitter.Lifetime = NumberRange.new(0.18, 0.26)
		emitter.Speed = NumberRange.new(14, 18)
		emitter.SpreadAngle = Vector2.new(0, 0)
		emitter.Drag = 1.5
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.34),
			NumberSequenceKeypoint.new(0.75, 0.20),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.65, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Parent = implodeHost

		pcall(function()
			emitter:Emit(24)
		end)
		return
	end

	-- 5. SUPERNOVA BURST (по умолчанию): компактное 3D-ядро Ball + 2 скрещенных 3D-тора (3270017) + искры, Debris 0.5с сразу при создании
	local core = Instance.new("Part")
	core.Name = "_Tempo_SupernovaCore"
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.Neon
	core.Color = burstCol
	core.Anchored = true
	core.CanCollide = false
	core.CanTouch = false
	core.CanQuery = false
	core.Massless = true
	core.CastShadow = false
	core.Transparency = 0.18
	core.Size = Vector3.new(0.5, 0.5, 0.5)
	core.CFrame = CFrame.new(burstPos)
	core.Parent = Workspace
	Debris:AddItem(core, 0.5)
	ActiveGrabFX.ScheduleVFXCleanup(core, 0.5)

	local ringCF1 = CFrame.new(burstPos) * CFrame.Angles(math.rad(90), 0, 0)
	local ringCF2 = CFrame.new(burstPos) * CFrame.Angles(math.rad(58), math.rad(36), math.rad(-24))
	local ring1, ringMesh1 = makeRingMeshPart("_Tempo_SupernovaRing1", ringCF1, burstCol, Vector3.new(0.8, 0.8, 1.05), 0.16, Vector3.new(1, 1, 1), 0.5)
	local ring2, ringMesh2 = makeRingMeshPart("_Tempo_SupernovaRing2", ringCF2, burstCol2, Vector3.new(0.65, 0.65, 0.95), 0.22, Vector3.new(1, 1, 1), 0.5)

	pcall(function()
		TweenService:Create(core, TweenInfo.new(0.30, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(3.6, 3.6, 3.6),
			Color = burstCol2,
			Transparency = 1,
		}):Play()
		TweenService:Create(ringMesh1, TweenInfo.new(0.30, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Scale = Vector3.new(5.2, 5.2, 1.35),
		}):Play()
		TweenService:Create(ring1, TweenInfo.new(0.30, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(5.2, 0.5, 5.2),
			Transparency = 1,
		}):Play()
		TweenService:Create(ringMesh2, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = Vector3.new(4.4, 4.4, 1.20),
		}):Play()
		TweenService:Create(ring2, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(4.4, 0.5, 4.4),
			Transparency = 1,
		}):Play()
	end)

	local host = Instance.new("Part")
	host.Name = "_Tempo_SupernovaHost"
	host.Shape = Enum.PartType.Ball
	host.Anchored = true
	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = false
	host.Massless = true
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.new(burstPos)
	host.Parent = Workspace
	Debris:AddItem(host, 0.5)
	ActiveGrabFX.ScheduleVFXCleanup(host, 0.5)

	local centerAtt = Instance.new("Attachment")
	centerAtt.Name = "SupernovaCenterAtt"
	centerAtt.Parent = host

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "_Tempo_SupernovaSparks"
	sparks.Texture = ActiveGrabFX.PickSparkTexture(1)
	sparks.Rate = 0
	sparks.Color = ColorSequence.new(burstCol, burstCol2)
	sparks.LightEmission = 0.85
	sparks.LightInfluence = 0
	sparks.Lifetime = NumberRange.new(0.20, 0.34)
	sparks.Speed = NumberRange.new(20, 28)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 5
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.3, 0.46),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.55, 0.40),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Parent = centerAtt

	local sparks2 = sparks:Clone()
	sparks2.Name = "_Tempo_SupernovaSparks2"
	sparks2.Texture = ActiveGrabFX.PickSparkTexture(3)
	sparks2.Parent = centerAtt

	local flash = Instance.new("PointLight")
	flash.Name = "_Tempo_SupernovaLight"
	flash.Color = burstCol
	flash.Brightness = 2.4
	flash.Range = 12
	flash.Shadows = false
	flash.Parent = host

	pcall(function()
		TweenService:Create(flash, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 0,
			Range = 0,
		}):Play()
		sparks:Emit(18)
		sparks2:Emit(14)
	end)
end

local function clearGrabFX(restoreBeam, suppressBurst)
	if not suppressBurst and ActiveGrabFX.WasGrabActive and ActiveGrabFX.LastSnapPos then
		local snapPos = ActiveGrabFX.LastSnapPos
		ActiveGrabFX.WasGrabActive = false
		ActiveGrabFX.LastSnapPos = nil
		spawnGrabSnapBurst(snapPos)
	else
		ActiveGrabFX.WasGrabActive = false
		ActiveGrabFX.LastSnapPos = nil
	end

	if ActiveGrabFX.SnapConn then
		pcall(function()
			ActiveGrabFX.SnapConn:Disconnect()
		end)
		ActiveGrabFX.SnapConn = nil
	end

	if ActiveGrabFX.DescConn then
		pcall(function()
			ActiveGrabFX.DescConn:Disconnect()
		end)
		ActiveGrabFX.DescConn = nil
	end

	if restoreBeam and ActiveGrabFX.Beam and ActiveGrabFX.Beam.Parent and ActiveGrabFX.OrigBeamProps then
		local orig = ActiveGrabFX.OrigBeamProps
		pcall(function()
			ActiveGrabFX.Beam.Color = orig.Color
			ActiveGrabFX.Beam.Width0 = orig.Width0
			ActiveGrabFX.Beam.Width1 = orig.Width1
			ActiveGrabFX.Beam.Texture = orig.Texture
			ActiveGrabFX.Beam.TextureSpeed = orig.TextureSpeed
			ActiveGrabFX.Beam.TextureLength = orig.TextureLength
			ActiveGrabFX.Beam.TextureMode = orig.TextureMode
			ActiveGrabFX.Beam.LightEmission = orig.LightEmission
			ActiveGrabFX.Beam.LightInfluence = orig.LightInfluence
			ActiveGrabFX.Beam.Transparency = orig.Transparency
			if State.GrabHandView and orig.Attachment0 and orig.Attachment0.Parent then
				ActiveGrabFX.Beam.Attachment0 = orig.Attachment0
			end
		end)
	end
	safeDestroy(ActiveGrabFX.SoftCoreBeam)
	ActiveGrabFX.SoftCoreBeam = nil
	if ActiveGrabFX.ClearWindObjects then
		ActiveGrabFX.ClearWindObjects()
	end
	ActiveGrabFX.LastWindEmitAt = 0

	safeDestroy(ActiveGrabFX.Orb)
	safeDestroy(ActiveGrabFX.Light)
	safeDestroy(ActiveGrabFX.SparkEmitter)
	safeDestroy(ActiveGrabFX.TargetHL)
	safeDestroy(ActiveGrabFX.LinksFolder)
	ActiveGrabFX.Orb = nil
	ActiveGrabFX.Light = nil
	ActiveGrabFX.SparkEmitter = nil
	ActiveGrabFX.TargetHL = nil
	ActiveGrabFX.LinksFolder = nil
	ActiveGrabFX.Links = {}
end

ActiveGrabFX.ClearWindObjects = function()
	safeDestroy(ActiveGrabFX.WindEmitter)
	safeDestroy(ActiveGrabFX.WindAtt)
	ActiveGrabFX.WindEmitter = nil
	ActiveGrabFX.WindAtt = nil
	ActiveGrabFX.WindBoardPart = nil
	ActiveGrabFX.LastBoardPos = nil
	if ActiveGrabFX.AeroNodes then
		for i = 1, #ActiveGrabFX.AeroNodes do
			local node = ActiveGrabFX.AeroNodes[i]
			if node then
				safeDestroy(node.Emitter)
				safeDestroy(node.Att)
			end
		end
	end
	ActiveGrabFX.AeroNodes = {}
end

ActiveGrabFX.ResolveBoardPart = function(grabBeam)
	if not grabBeam or not grabBeam.Attachment1 then
		return nil
	end
	local attParent = grabBeam.Attachment1.Parent
	if not attParent or not attParent:IsA("BasePart") then
		return nil
	end

	local grabModel = ActiveGrabFX.Model
	-- Если Attachment1 сидит на служебном GrabPart внутри GrabParts, ищем приваренную к нему реальную доску
	if grabModel and attParent:IsDescendantOf(grabModel) then
		local weldedBoard = nil
		pcall(function()
			for _, ch in ipairs(attParent:GetChildren()) do
				if ch:IsA("WeldConstraint") or ch:IsA("JointInstance") then
					local other = (ch.Part0 == attParent and ch.Part1) or (ch.Part1 == attParent and ch.Part0) or nil
					if other and other:IsA("BasePart") and not other:IsDescendantOf(grabModel) then
						weldedBoard = other
						break
					end
				end
			end
			if not weldedBoard then
				for _, d in ipairs(grabModel:GetDescendants()) do
					if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
						local p0, p1 = d.Part0, d.Part1
						if p0 and p0:IsA("BasePart") and not p0:IsDescendantOf(grabModel) then
							weldedBoard = p0
							break
						elseif p1 and p1:IsA("BasePart") and not p1:IsDescendantOf(grabModel) then
							weldedBoard = p1
							break
						end
					end
				end
			end
		end)
		if weldedBoard and weldedBoard.Parent then
			return weldedBoard
		end
	end

	-- По умолчанию grabBeam.Attachment1.Parent — это сам удерживаемый объект (доска)
	return attParent
end

-- Создание Attachment и ParticleEmitter строго на задней грани удерживаемой доски (НЕ на луче!)
ActiveGrabFX.SetupBoardAerodynamics = function(grabBeam)
	if not State.GrabWindEnabled or not grabBeam or not grabBeam.Parent or not grabBeam.Attachment1 then
		ActiveGrabFX.ClearWindObjects()
		return
	end

	local boardPart = ActiveGrabFX.ResolveBoardPart(grabBeam)
	if not boardPart or not boardPart.Parent then
		ActiveGrabFX.ClearWindObjects()
		return
	end

	if ActiveGrabFX.WindBoardPart == boardPart and ActiveGrabFX.WindAtt and ActiveGrabFX.WindAtt.Parent == boardPart and ActiveGrabFX.WindEmitter and ActiveGrabFX.WindEmitter.Parent then
		return
	end

	ActiveGrabFX.ClearWindObjects()
	ActiveGrabFX.WindBoardPart = boardPart
	ActiveGrabFX.LastBoardPos = boardPart.Position

	local rearZ = math.max(0.35, boardPart.Size.Z * 0.5)
	local att = Instance.new("Attachment")
	att.Name = "_Tempo_BoardWindAtt"
	att.Position = Vector3.new(0, 0, rearZ)
	att.Parent = boardPart
	trackInst(att)

	local smokeTint = State.GrabColor1:Lerp(Color3.fromRGB(235, 240, 250), 0.65)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "_Tempo_BoardWindEmitter"
	pe.Texture = "rbxassetid://243660364"
	pe.LockedToPart = false
	pe.Enabled = true
	pe.Rate = 0
	pe.EmissionDirection = Enum.NormalId.Back
	pe.Lifetime = NumberRange.new(0.28, 0.50)
	pe.Speed = NumberRange.new(10, 20)
	pe.SpreadAngle = Vector2.new(20, 16)
	pe.Drag = 2.6
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-110, 110)
	pe.LightEmission = 0.50
	pe.LightInfluence = 0
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 250, 255)),
		ColorSequenceKeypoint.new(0.55, smokeTint),
		ColorSequenceKeypoint.new(1, State.GrabColor1),
	})
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.45, 1.25),
		NumberSequenceKeypoint.new(1, 2.10),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Parent = att
	trackInst(pe)

	ActiveGrabFX.WindAtt = att
	ActiveGrabFX.WindEmitter = pe
end

ActiveGrabFX.SyncWindStreams = ActiveGrabFX.SetupBoardAerodynamics

-- Проверка скорости доски в Heartbeat: если скорость доски > 40 -> Emitter:Emit(2), при ходьбе (<= 40) ветра нет
ActiveGrabFX.StepBoardAerodynamics = function(dt, now)
	if not State.GrabWindEnabled then
		if ActiveGrabFX.WindEmitter or ActiveGrabFX.WindAtt then
			ActiveGrabFX.ClearWindObjects()
		end
		return
	end

	if not ActiveGrabFX.Model or not ActiveGrabFX.Model.Parent then
		local existingGrab = Workspace:FindFirstChild("GrabParts")
		if existingGrab and type(ActiveGrabFX.RebindModel) == "function" then
			ActiveGrabFX.RebindModel(existingGrab)
		end
	end

	local beam = ActiveGrabFX.Beam
	if (not beam or not beam.Parent) and ActiveGrabFX.Model and ActiveGrabFX.Model.Parent then
		local bp = ActiveGrabFX.Model:FindFirstChild("BeamPart")
		beam = (bp and (bp:FindFirstChild("GrabBeam") or bp:FindFirstChildWhichIsA("Beam")))
			or ActiveGrabFX.Model:FindFirstChildWhichIsA("Beam", true)
		if beam then
			ActiveGrabFX.Beam = beam
		end
	end

	if not beam or not beam.Parent or not beam.Attachment1 or not beam.Attachment1.Parent then
		if ActiveGrabFX.WindEmitter or ActiveGrabFX.WindAtt then
			ActiveGrabFX.ClearWindObjects()
		end
		return
	end

	ActiveGrabFX.SetupBoardAerodynamics(beam)

	local boardPart = ActiveGrabFX.WindBoardPart
	local windAtt = ActiveGrabFX.WindAtt
	local windEmitter = ActiveGrabFX.WindEmitter
	if not boardPart or not boardPart.Parent or not windAtt or not windAtt.Parent or not windEmitter or not windEmitter.Parent then
		return
	end

	local vel = Vector3.zero
	pcall(function()
		vel = boardPart.AssemblyLinearVelocity or boardPart.Velocity or Vector3.zero
	end)

	local speed = vel.Magnitude
	windEmitter.Enabled = true
	windEmitter.Rate = 0

	-- Вызываем :Emit(2) ТОЛЬКО если скорость доски > 40 (при ходьбе ветра нет)
	if speed > 40 then
		pcall(function()
			local backWorldDir = -vel.Unit
			local localBack = boardPart.CFrame:VectorToObjectSpace(backWorldDir)
			local half = boardPart.Size * 0.5
			windAtt.Position = Vector3.new(
				math.clamp(localBack.X * half.X, -half.X, half.X),
				math.clamp(localBack.Y * half.Y, -half.Y, half.Y),
				math.clamp(localBack.Z * half.Z, -half.Z, half.Z)
			)
			local attWorld = windAtt.WorldPosition
			windAtt.WorldCFrame = CFrame.lookAt(attWorld, attWorld - backWorldDir)

			local c1 = State.GrabRainbow and Color3.fromHSV((now * 0.25 * State.GrabRainbowSpeed) % 1, 0.88, 1) or State.GrabColor1
			local smokeTint = c1:Lerp(Color3.fromRGB(235, 240, 250), 0.65)
			windEmitter.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 250, 255)),
				ColorSequenceKeypoint.new(0.55, smokeTint),
				ColorSequenceKeypoint.new(1, c1),
			})
			windEmitter:Emit(2)
		end)
	end
end

local function pushServerLineGradient(c1, c2)
	if not State.GrabSyncServer then
		return
	end
	pcall(function()
		local dataEvents = ReplicatedStorage:FindFirstChild("DataEvents")
		local ev = dataEvents and dataEvents:FindFirstChild("UpdateLineColorsEvent")
		if ev and ev:IsA("RemoteEvent") then
			local kps = {}
			for i = 0, 8 do
				local t = i / 8
				table.insert(kps, ColorSequenceKeypoint.new(t, c1:Lerp(c2, t)))
			end
			ev:FireServer(ColorSequence.new(kps))
		end
	end)
end

local function getHandAttachment(char)
	if not char then
		return nil
	end
	local wantLeft = (State.GrabHandSide == "Левая рука")
	local limb = nil
	if wantLeft then
		limb = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	else
		limb = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	end
	if not limb or not limb:IsA("BasePart") then
		return nil
	end
	local att = limb:FindFirstChild("_Tempo_HandBeamAtt")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "_Tempo_HandBeamAtt"
		att.Position = Vector3.new(0, -0.85, 0)
		att.Parent = limb
		trackInst(att)
	end
	return att
end

local function bindGrabPartsModel(model, forceRebind)
	if not model or model.Name ~= "GrabParts" then
		return
	end
	if ActiveGrabFX.Model == model and not forceRebind then
		return
	end
	clearGrabFX(false, true)
	ActiveGrabFX.Model = model

	local function bindImmediateChildren()
		if ActiveGrabFX.Model ~= model or not model.Parent then
			return
		end

		local beamPart = model:FindFirstChild("BeamPart")
		local grabPart = model:FindFirstChild("GrabPart")
		local dragPart = model:FindFirstChild("DragPart")
		local grabBeam = (beamPart and (beamPart:FindFirstChild("GrabBeam") or beamPart:FindFirstChildWhichIsA("Beam")))
			or model:FindFirstChildWhichIsA("Beam", true)

		if dragPart then
			ActiveGrabFX.DragPart = dragPart
		end

		-- Мгновенный синхронный перехват луча без задержек
		if grabBeam and ActiveGrabFX.Beam ~= grabBeam then
			ActiveGrabFX.Beam = grabBeam
			ActiveGrabFX.WasGrabActive = true
			if grabBeam.Attachment1 then
				pcall(function()
					ActiveGrabFX.LastSnapPos = grabBeam.Attachment1.WorldPosition
				end)
			end

			pcall(function()
				ActiveGrabFX.OrigBeamProps = {
					Color = grabBeam.Color,
					Width0 = grabBeam.Width0,
					Width1 = grabBeam.Width1,
					Texture = grabBeam.Texture,
					TextureSpeed = grabBeam.TextureSpeed,
					TextureLength = grabBeam.TextureLength,
					TextureMode = grabBeam.TextureMode,
					LightEmission = grabBeam.LightEmission,
					LightInfluence = grabBeam.LightInfluence,
					Transparency = grabBeam.Transparency,
					Attachment0 = grabBeam.Attachment0,
				}
			end)

			if ActiveGrabFX.SnapConn then
				pcall(function()
					ActiveGrabFX.SnapConn:Disconnect()
				end)
				ActiveGrabFX.SnapConn = nil
			end
			pcall(function()
				local sig = grabBeam:GetPropertyChangedSignal("Attachment1")
				if sig then
					ActiveGrabFX.SnapConn = trackConn(sig:Connect(function()
						if grabBeam.Attachment1 ~= nil then
							ActiveGrabFX.WasGrabActive = true
							pcall(function()
								ActiveGrabFX.LastSnapPos = grabBeam.Attachment1.WorldPosition
							end)
							if State.GrabWindEnabled then
								ActiveGrabFX.SetupBoardAerodynamics(grabBeam)
							end
						elseif ActiveGrabFX.WasGrabActive and ActiveGrabFX.LastSnapPos then
							local snapPos = ActiveGrabFX.LastSnapPos
							ActiveGrabFX.WasGrabActive = false
							ActiveGrabFX.LastSnapPos = nil
							ActiveGrabFX.ClearWindObjects()
							spawnGrabSnapBurst(snapPos)
						end
					end))
				end
			end)

			if State.GrabEnabled then
				if State.GrabSyncServer then
					pushServerLineGradient(State.GrabColor1, State.GrabColor2)
				end
				if State.GrabHandView then
					local handAtt = getHandAttachment(LocalPlayer.Character)
					if handAtt and handAtt.Parent then
						pcall(function()
							grabBeam.Attachment0 = handAtt
						end)
					end
				end
			end

			if State.GrabWindEnabled then
				ActiveGrabFX.SyncWindStreams(grabBeam)
			end
		end

		-- Мгновенная привязка GrabPart без задержек
		if grabPart and ActiveGrabFX.GrabPart ~= grabPart then
			ActiveGrabFX.GrabPart = grabPart
			ActiveGrabFX.WasGrabActive = true
			if not ActiveGrabFX.LastSnapPos then
				ActiveGrabFX.LastSnapPos = grabPart.Position
			end

			if State.GrabEnabled then
				pcall(function()
					local attachSnd = grabPart:FindFirstChild("AttachSound")
					local beamSnd = grabPart:FindFirstChild("BeamSound")
					local attachSnd1 = grabPart:FindFirstChild("AttachSound1")
					local beamSnd1 = grabPart:FindFirstChild("BeamSound1")
					if State.GrabSoundMode == "Без звука" then
						if attachSnd and attachSnd:IsA("Sound") then attachSnd.Volume = 0 end
						if beamSnd and beamSnd:IsA("Sound") then beamSnd.Volume = 0 end
					elseif State.GrabSoundMode == "Старый (Old FTAP)" then
						if attachSnd and attachSnd1 then
							attachSnd.Name = "AttachSound2"
							attachSnd1.Name = "AttachSound"
						end
						if beamSnd and beamSnd1 then
							beamSnd.Name = "BeamSound2"
							beamSnd1.Name = "BeamSound"
						end
					end
				end)

				if State.GrabOrb and not ActiveGrabFX.Orb then
					local orb = Instance.new("Part")
					orb.Name = "_Tempo_GrabOrb"
					orb.Shape = Enum.PartType.Ball
					orb.Material = Enum.Material.Neon
					orb.Size = Vector3.new(State.GrabOrbSize, State.GrabOrbSize, State.GrabOrbSize)
					orb.Color = State.GrabColor1
					orb.Transparency = 0.25
					orb.Anchored = true
					orb.CanCollide = false
					orb.CanTouch = false
					orb.CanQuery = false
					orb.Massless = true
					orb.CastShadow = false
					orb.CFrame = grabPart.CFrame
					orb.Parent = Workspace
					ActiveGrabFX.Orb = trackInst(orb)

					if State.GrabPointLight then
						local pl = Instance.new("PointLight")
						pl.Name = "_Tempo_GrabLight"
						pl.Color = State.GrabColor1
						pl.Brightness = 2.2
						pl.Range = 14
						pl.Shadows = false
						pl.Parent = orb
						ActiveGrabFX.Light = pl
					end
				end

				if State.GrabSparks and not ActiveGrabFX.SparkEmitter then
					local pe = Instance.new("ParticleEmitter")
					pe.Name = "_Tempo_GrabSparks"
					pe.Texture = ActiveGrabFX.PickSparkTexture(1)
					pe.Rate = 32
					pe.Speed = NumberRange.new(3, 8)
					pe.Lifetime = NumberRange.new(0.35, 0.75)
					pe.SpreadAngle = Vector2.new(180, 180)
					pe.LightEmission = 1
					pe.LightInfluence = 0
					pe.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.26),
						NumberSequenceKeypoint.new(1, 0),
					})
					pe.Color = ColorSequence.new(State.GrabColor1, State.GrabColor2)
					pe.Parent = grabPart
					ActiveGrabFX.SparkEmitter = trackInst(pe)
				end
			end
		end

		if State.GrabEnabled and State.Grab3DEffect and not ActiveGrabFX.LinksFolder then
			local folder = Instance.new("Folder")
			folder.Name = "_Tempo_GrabLinks"
			folder.Parent = Workspace
			ActiveGrabFX.LinksFolder = trackInst(folder)
			for i = 1, 10 do
				local link = Instance.new("Part")
				link.Name = "_Tempo_Link" .. i
				link.Anchored = true
				link.CanCollide = false
				link.CanTouch = false
				link.CanQuery = false
				link.Massless = true
				link.CastShadow = false
				link.Material = Enum.Material.Neon
				link.Transparency = 0.2
				link.Size = Vector3.new(0.18, 0.85, 0.85)
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Scale = Vector3.new(0.28, 1, 1)
				mesh.Parent = link
				link.Parent = folder
				table.insert(ActiveGrabFX.Links, link)
			end
		end

		if State.GrabWindEnabled and grabBeam and grabBeam.Attachment1 and grabBeam.Attachment1.Parent then
			ActiveGrabFX.SetupBoardAerodynamics(grabBeam)
		end

		if ActiveGrabFX.Beam and ActiveGrabFX.GrabPart and (not State.GrabWindEnabled or ActiveGrabFX.WindEmitter ~= nil) and ActiveGrabFX.DescConn then
			pcall(function()
				ActiveGrabFX.DescConn:Disconnect()
			end)
			ActiveGrabFX.DescConn = nil
		end
	end

	bindImmediateChildren()

	if (not ActiveGrabFX.Beam or not ActiveGrabFX.GrabPart or (State.GrabWindEnabled and not ActiveGrabFX.WindEmitter)) and model.DescendantAdded then
		ActiveGrabFX.DescConn = trackConn(model.DescendantAdded:Connect(function()
			bindImmediateChildren()
		end))
	end
end

ActiveGrabFX.RebindModel = bindGrabPartsModel

trackConn(Workspace.ChildAdded:Connect(function(child)
	if child.Name == "GrabParts" then
		bindGrabPartsModel(child)
	end
end))

trackConn(Workspace.ChildRemoved:Connect(function(child)
	if child == ActiveGrabFX.Model or child.Name == "GrabParts" then
		clearGrabFX()
		ActiveGrabFX.Model = nil
		ActiveGrabFX.Beam = nil
		ActiveGrabFX.GrabPart = nil
		ActiveGrabFX.DragPart = nil
	end
end))

if Workspace:FindFirstChild("GrabParts") then
	bindGrabPartsModel(Workspace:FindFirstChild("GrabParts"))
end

local function stepGrabVisuals(now)
	if ActiveGrabFX.Beam and ActiveGrabFX.Beam.Parent and ActiveGrabFX.Beam.Attachment1 then
		pcall(function()
			ActiveGrabFX.LastSnapPos = ActiveGrabFX.Beam.Attachment1.WorldPosition
			ActiveGrabFX.WasGrabActive = true
		end)
	elseif ActiveGrabFX.GrabPart and ActiveGrabFX.GrabPart.Parent then
		ActiveGrabFX.LastSnapPos = ActiveGrabFX.GrabPart.Position
		ActiveGrabFX.WasGrabActive = true
	end

	if not State.GrabEnabled and not State.GrabWindEnabled then
		return
	end
	local model = ActiveGrabFX.Model
	if not model or not model.Parent then
		local existing = Workspace:FindFirstChild("GrabParts")
		if existing then
			bindGrabPartsModel(existing)
		end
		return
	end

	local c1 = State.GrabColor1
	local c2 = State.GrabColor2
	if State.GrabRainbow then
		local h1 = (now * 0.25 * State.GrabRainbowSpeed) % 1
		local h2 = (h1 + 0.18) % 1
		c1 = Color3.fromHSV(h1, 0.88, 1)
		c2 = Color3.fromHSV(h2, 0.88, 1)
	end

	local beam = ActiveGrabFX.Beam
	if (not beam or not beam.Parent) and model and model.Parent then
		beam = model:FindFirstChildWhichIsA("Beam", true)
		ActiveGrabFX.Beam = beam
	end

	-- 1) Основной луч граба (чистые текстуры без ряби, мерцания и Z-fighting, без вмешательства в физику натяжения)
	if State.GrabEnabled and beam and beam.Parent then
		pcall(function()
			if ActiveGrabFX.SoftCoreBeam then
				safeDestroy(ActiveGrabFX.SoftCoreBeam)
				ActiveGrabFX.SoftCoreBeam = nil
			end

			local skinName = (GRAB_SKIN_TEXTURES[State.GrabSkin] ~= nil) and State.GrabSkin or "Default"
			local skinTex = GRAB_SKIN_TEXTURES[skinName]

			local targetMode = Enum.TextureMode.Stretch
			local targetLen = 1
			local targetSpeed = 0
			if skinName == "Plasma Wave" or skinName == "Spark Stream" or skinName == "Cosmic Beam" or skinName == "Sakura Ribbon" or skinName == "Stylized Flow" then
				targetMode = Enum.TextureMode.Wrap
				targetLen = 6
				targetSpeed = math.clamp(tonumber(State.GrabTextureSpeed) or 1.0, 0, 1.5)
			end

			local targetWidth = math.clamp(tonumber(State.GrabWidth) or 0.85, 0.05, 3.5)
			local targetTrans = math.clamp(tonumber(State.GrabTransparency) or 0.15, 0, 0.95)
			local targetLightEm = math.clamp(tonumber(State.GrabLightEmission) or 1.0, 0, 1)

			local cache = ActiveGrabFX.LastBeamCache
			if not cache or cache.Beam ~= beam then
				cache = { Beam = beam }
				ActiveGrabFX.LastBeamCache = cache
				beam.FaceCamera = true
				beam.LightInfluence = 0
				beam.Segments = 32
			end

			if cache.SkinName ~= skinName or beam.Texture ~= skinTex then
				cache.SkinName = skinName
				beam.Texture = skinTex
				if skinTex ~= "" then
					beam.TextureMode = targetMode
					beam.TextureLength = targetLen
				end
			end
			if cache.Speed ~= targetSpeed then
				cache.Speed = targetSpeed
				beam.TextureSpeed = targetSpeed
			end
			if cache.Width ~= targetWidth then
				cache.Width = targetWidth
				beam.Width0 = targetWidth
				beam.Width1 = targetWidth
			end
			if cache.LightEm ~= targetLightEm then
				cache.LightEm = targetLightEm
				beam.LightEmission = targetLightEm
			end
			if cache.Trans ~= targetTrans then
				cache.Trans = targetTrans
				beam.Transparency = NumberSequence.new(targetTrans)
			end
			if cache.C1 ~= c1 or cache.C2 ~= c2 then
				cache.C1 = c1
				cache.C2 = c2
				beam.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, c1),
					ColorSequenceKeypoint.new(1, c2),
				})
			end

			if State.GrabHandView then
				local handAtt = getHandAttachment(LocalPlayer.Character)
				if handAtt and handAtt.Parent and beam.Attachment0 ~= handAtt then
					beam.Attachment0 = handAtt
				end
			end
		end)
	elseif ActiveGrabFX.SoftCoreBeam then
		safeDestroy(ActiveGrabFX.SoftCoreBeam)
		ActiveGrabFX.SoftCoreBeam = nil
	end

	if not State.GrabEnabled then
		return
	end

	local gp = ActiveGrabFX.GrabPart
	if gp and gp.Parent then
		if ActiveGrabFX.Orb and ActiveGrabFX.Orb.Parent then
			local pulse = 1 + math.sin(now * 5) * 0.12
			local sz = State.GrabOrbSize * pulse
			ActiveGrabFX.Orb.Size = Vector3.new(sz, sz, sz)
			ActiveGrabFX.Orb.CFrame = gp.CFrame
			ActiveGrabFX.Orb.Color = c1
			if ActiveGrabFX.Light then
				ActiveGrabFX.Light.Color = c1
			end
		end
		if ActiveGrabFX.SparkEmitter then
			ActiveGrabFX.SparkEmitter.Color = ColorSequence.new(c1, c2)
		end

		if State.GrabTargetHighlight then
			local targetAdornee = nil
			pcall(function()
				local weld = gp:FindFirstChildWhichIsA("WeldConstraint") or gp:FindFirstChildWhichIsA("JointInstance")
				local hitPart = weld and ((weld.Part0 == gp and weld.Part1) or weld.Part0) or nil
				if hitPart and hitPart.Parent and hitPart.Parent ~= Workspace and hitPart.Parent.Name ~= "Map" then
					targetAdornee = hitPart.Parent:IsA("Model") and hitPart.Parent or hitPart
				elseif hitPart then
					targetAdornee = hitPart
				end
			end)
			if targetAdornee then
				if not ActiveGrabFX.TargetHL or not ActiveGrabFX.TargetHL.Parent then
					local hl = Instance.new("Highlight")
					hl.Name = "_Tempo_GrabTargetHL"
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.Parent = AdornFolder
					ActiveGrabFX.TargetHL = trackInst(hl)
				end
				ActiveGrabFX.TargetHL.Adornee = targetAdornee
				ActiveGrabFX.TargetHL.FillColor = c1
				ActiveGrabFX.TargetHL.OutlineColor = c2
				ActiveGrabFX.TargetHL.FillTransparency = 0.62
				ActiveGrabFX.TargetHL.OutlineTransparency = 0.05
			end
		elseif ActiveGrabFX.TargetHL then
			safeDestroy(ActiveGrabFX.TargetHL)
			ActiveGrabFX.TargetHL = nil
		end
	end

	if State.Grab3DEffect and #ActiveGrabFX.Links > 0 and beam and beam.Attachment0 and beam.Attachment1 then
		local p0 = beam.Attachment0.WorldPosition
		local p1 = beam.Attachment1.WorldPosition
		local delta = p1 - p0
		local dist = delta.Magnitude
		if dist > 0.2 then
			local dir = delta.Unit
			local baseCF = CFrame.lookAt(p0, p1)
			local count = #ActiveGrabFX.Links
			for i, link in ipairs(ActiveGrabFX.Links) do
				local t = (i - 0.5) / count
				local pos = p0:Lerp(p1, t)
				local col = c1:Lerp(c2, t)
				link.Color = col

				if State.Grab3DStyle == "Цепь (3D Chain)" then
					local r = math.clamp(State.GrabWidth * 1.4, 0.3, 1.4)
					link.Size = Vector3.new(r * 0.35, r * 2, r * 2)
					local look = CFrame.lookAt(pos, pos + dir)
					if i % 2 == 0 then
						link.CFrame = look * CFrame.Angles(0, 0, math.rad(90))
					else
						link.CFrame = look * CFrame.Angles(math.rad(90), 0, 0)
					end
				elseif State.Grab3DStyle == "Двойная спираль (DNA Helix)" then
					local angle = now * 5 + t * math.pi * 4
					local side = (i % 2 == 0) and 1 or -1
					local radius = math.clamp(State.GrabWidth * 1.6, 0.35, 1.5)
					local offset = (baseCF.RightVector * math.cos(angle) + baseCF.UpVector * math.sin(angle)) * (radius * side)
					link.Size = Vector3.new(0.26, 0.26, 0.26)
					link.CFrame = CFrame.new(pos + offset)
				else
					-- Энергетические кольца
					local wave = 0.75 + 0.35 * math.sin(now * 6 - i * 0.7)
					local r = math.clamp(State.GrabWidth * 2.1, 0.45, 2.0) * wave
					link.Size = Vector3.new(0.12, r, r)
					link.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.rad(90), 0)
				end
			end
		end
	end
end

-- ============================================================================
-- 9. МОДУЛЬ КОСМЕТИКИ ПЕРСОНАЖА (WINGS, HALO, HAT, ORBS, AURA, TRAILS, CHAMS)
-- ============================================================================
local CosmeticObjects = {
	Folder = nil,
	WingsLeft = {},
	WingsRight = {},
	HaloParts = {},
	ChinaHat = nil,
	Orbs = {},
	AuraEmitter = nil,
	Trails = {},
	SavedSelfParts = {},
	JumpConn = nil,
}

local function makeCosmeticPart(name, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function restoreSelfChams()
	for part, orig in pairs(CosmeticObjects.SavedSelfParts) do
		if part and part.Parent then
			pcall(function()
				part.Material = orig.Material
				part.Color = orig.Color
				part.Transparency = orig.Transparency
			end)
		end
	end
	CosmeticObjects.SavedSelfParts = {}
end

local function applySelfChams()
	local char = LocalPlayer.Character
	if not State.SelfChamsEnabled or not char then
		restoreSelfChams()
		return
	end

	local mat = Enum.Material[State.SelfChamsMaterial] or Enum.Material.ForceField
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and not string.find(d.Name, "^_Tempo_") then
			if not CosmeticObjects.SavedSelfParts[d] then
				CosmeticObjects.SavedSelfParts[d] = {
					Material = d.Material,
					Color = d.Color,
					Transparency = d.Transparency,
				}
			end
			if d.Transparency < 0.98 then
				d.Material = mat
				d.Color = State.CosmeticColor1
				d.Transparency = State.SelfChamsTransparency
			end
		end
	end
end

local function rebuildCosmetics()
	safeDestroy(CosmeticObjects.Folder)
	safeDestroy(CosmeticObjects.AuraEmitter)
	for _, t in ipairs(CosmeticObjects.Trails) do
		safeDestroy(t)
	end
	CosmeticObjects.Folder = nil
	CosmeticObjects.WingsLeft = {}
	CosmeticObjects.WingsRight = {}
	CosmeticObjects.HaloParts = {}
	CosmeticObjects.ChinaHat = nil
	CosmeticObjects.Orbs = {}
	CosmeticObjects.AuraEmitter = nil
	CosmeticObjects.Trails = {}

	local char = LocalPlayer.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	if not hrp then
		return
	end

	local needFolder = State.WingsEnabled or State.HaloEnabled or State.ChinaHatEnabled or State.OrbsEnabled
	if needFolder then
		local folder = Instance.new("Folder")
		folder.Name = "_Tempo_Cosmetics"
		folder.Parent = Workspace
		CosmeticObjects.Folder = trackInst(folder)

		-- Крылья
		if State.WingsEnabled then
			local feathers = 6
			for side = -1, 1, 2 do
				local list = (side == -1) and CosmeticObjects.WingsLeft or CosmeticObjects.WingsRight
				for i = 1, feathers do
					local f = makeCosmeticPart("_Tempo_WingFeather", folder)
					f.Transparency = 0.12 + i * 0.04
					local mesh = Instance.new("SpecialMesh")
					if State.WingsStyle == "Бабочка (Butterfly)" then
						mesh.MeshType = Enum.MeshType.Sphere
					else
						mesh.MeshType = Enum.MeshType.Brick
					end
					mesh.Parent = f
					table.insert(list, f)
				end
			end
		end

		-- Нимб
		if State.HaloEnabled then
			local segments = 16
			for i = 1, segments do
				local seg = makeCosmeticPart("_Tempo_HaloSeg", folder)
				seg.Size = Vector3.new(0.12, 0.12, 0.34)
				seg.Transparency = 0.1
				table.insert(CosmeticObjects.HaloParts, seg)
			end
			if State.HaloStyle == "Двойной нимб" or State.HaloStyle == "Звёздная корона" then
				for i = 1, 8 do
					local gem = makeCosmeticPart("_Tempo_HaloGem", folder)
					gem.Size = Vector3.new(0.18, 0.32, 0.18)
					gem.Transparency = 0.05
					table.insert(CosmeticObjects.HaloParts, gem)
				end
			end
		end

		-- China Hat
		if State.ChinaHatEnabled and head then
			local hat = makeCosmeticPart("_Tempo_ChinaHat", folder)
			hat.Size = Vector3.new(1, 1, 1)
			hat.Transparency = State.ChinaHatTransparency
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshId = "rbxassetid://1033714"
			mesh.Scale = Vector3.new(2.4, 1.55, 2.4) * State.ChinaHatSize
			mesh.Parent = hat
			CosmeticObjects.ChinaHat = hat
		end

		-- Орбитальные сферы
		if State.OrbsEnabled then
			for i = 1, State.OrbsCount do
				local orb = makeCosmeticPart("_Tempo_Orb", folder)
				orb.Shape = Enum.PartType.Ball
				orb.Size = Vector3.new(0.42, 0.42, 0.42)
				orb.Transparency = 0.1

				local a0 = Instance.new("Attachment")
				a0.Position = Vector3.new(0, 0.18, 0)
				a0.Parent = orb
				local a1 = Instance.new("Attachment")
				a1.Position = Vector3.new(0, -0.18, 0)
				a1.Parent = orb
				local tr = Instance.new("Trail")
				tr.Attachment0 = a0
				tr.Attachment1 = a1
				tr.Lifetime = 0.45
				tr.LightEmission = 1
				tr.FaceCamera = true
				tr.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.15),
					NumberSequenceKeypoint.new(1, 1),
				})
				tr.Parent = orb
				table.insert(CosmeticObjects.Orbs, { Part = orb, Trail = tr })
			end
		end
	end

	-- Аура частиц на персонаже
	if State.AuraEnabled then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "_Tempo_CharAura"
		local auraTextures = {
			["Космические искры"] = "rbxassetid://15502508460",
			["Лепестки сакуры"] = "rbxassetid://15983966825",
			["Теневое пламя"] = "rbxassetid://15502511911",
			["Электричество"] = "rbxassetid://15502510289",
			["Сердечки"] = "rbxassetid://15983967420",
		}
		pe.Texture = auraTextures[State.AuraStyle] or "rbxassetid://15502508460"
		pe.Rate = 28
		pe.Lifetime = NumberRange.new(1.1, 2.0)
		pe.Speed = NumberRange.new(2, 5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = (State.AuraStyle == "Теневое пламя") and 0.15 or 1
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.4, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.Acceleration = Vector3.new(0, 3.5, 0)
		pe.Color = ColorSequence.new(State.CosmeticColor1, State.CosmeticColor2)
		pe.Parent = hrp
		CosmeticObjects.AuraEmitter = trackInst(pe)
	end

	-- Неоновые шлейфы (Trails)
	if State.TrailsEnabled then
		local limbs = {
			char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"),
			char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm"),
			hrp,
		}
		for _, limb in ipairs(limbs) do
			if limb and limb:IsA("BasePart") then
				local a0 = Instance.new("Attachment")
				a0.Name = "_Tempo_TrailA0"
				a0.Position = Vector3.new(0, 0.45, 0)
				a0.Parent = limb
				local a1 = Instance.new("Attachment")
				a1.Name = "_Tempo_TrailA1"
				a1.Position = Vector3.new(0, -0.45, 0)
				a1.Parent = limb
				local tr = Instance.new("Trail")
				tr.Name = "_Tempo_BodyTrail"
				tr.Attachment0 = a0
				tr.Attachment1 = a1
				tr.Lifetime = State.TrailLifetime
				tr.LightEmission = 1
				tr.FaceCamera = true
				tr.Color = ColorSequence.new(State.CosmeticColor1, State.CosmeticColor2)
				tr.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.15),
					NumberSequenceKeypoint.new(1, 1),
				})
				tr.Parent = limb
				table.insert(CosmeticObjects.Trails, a0)
				table.insert(CosmeticObjects.Trails, a1)
				table.insert(CosmeticObjects.Trails, tr)
			end
		end
	end

	applySelfChams()
end

local function spawnJumpShockwave(position, color)
	if not State.JumpWaveEnabled then
		return
	end
	local ring = Instance.new("Part")
	ring.Name = "_Tempo_JumpWave"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Massless = true
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Size = Vector3.new(1, 1, 1)
	ring.Transparency = 0.12
	ring.CFrame = CFrame.new(position - Vector3.new(0, 2.6, 0)) * CFrame.Angles(math.rad(90), 0, 0)
	ring.Parent = Workspace
	Debris:AddItem(ring, 0.5)
	ActiveGrabFX.ScheduleVFXCleanup(ring, 0.5)

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://3270017"
	mesh.Scale = Vector3.new(1.0, 1.0, 0.95)
	mesh.Parent = ring

	pcall(function()
		TweenService:Create(mesh, TweenInfo.new(0.38, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Scale = Vector3.new(5.5, 5.5, 0.35),
		}):Play()
		TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(11, 0.4, 11),
			Transparency = 1,
		}):Play()
	end)
end

-- module-level state (VisualEffects: Jump Effects & Ghost Trail)
CosmeticObjects.ActiveJumpRings = {}
CosmeticObjects.LastJumpAt = 0
CosmeticObjects.LastLandAt = 0
CosmeticObjects.CamShakeId = 0
local GhostSpawnAccum = 0
local ActiveGhosts = {}

local function spawnJumpRing(position, isLanding)
	if not State.JumpRingsEnabled then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChild("Humanoid")
	if hum and hum.Sit == true then
		return
	end

	local style = State.JumpEffectStyle or "Quantum Leap"
	if style == "None" then
		return
	end

	local now = tick()
	if isLanding then
		if now - (CosmeticObjects.LastLandAt or 0) < 0.08 then
			return
		end
		CosmeticObjects.LastLandAt = now
	else
		if now - (CosmeticObjects.LastJumpAt or 0) < 0.08 then
			return
		end
		CosmeticObjects.LastJumpAt = now
	end

	local col = State.CosmeticRainbow and Color3.fromHSV((now * 0.25) % 1, 0.85, 1) or State.RingColor
	local col2 = State.CosmeticRainbow and Color3.fromHSV(((now * 0.25) + 0.18) % 1, 0.85, 1) or State.CosmeticColor2
	local thick = math.clamp(State.RingThickness, 0.08, 0.6)
	local targetDiam = math.clamp(State.RingRadius * 1.35, 4.5, 11.5)
	local torusDepth = math.clamp(thick * 6.5, 0.95, 2.15)

	local groundPos = position - Vector3.new(0, 2.62, 0)
	pcall(function()
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = char and { char } or {}
		local hit = Workspace:Raycast(position, Vector3.new(0, -5.2, 0), rp)
		if hit and hit.Position then
			groundPos = hit.Position + Vector3.new(0, 0.18, 0)
		else
			groundPos = (position - Vector3.new(0, 2.8, 0)) + Vector3.new(0, 0.18, 0)
		end
	end)
	local flatRingCF = CFrame.new(groundPos) * CFrame.Angles(math.rad(90), 0, 0)

	-- Мгновенный Debris:AddItem(p, 0.5) сразу после создания парта — никакого накопления в таблицах и нулевой шанс минного поля
	local function spawnTorusRingImmediate(name, cf, ringColor, startDiam, endDiam, startDepth, endDepth, startTrans, duration, easingStyle)
		local safeEndDiam = math.clamp(endDiam, 1.5, 11.8)
		local safeStartDiam = math.clamp(startDiam, 0.5, safeEndDiam)
		local startScaleXY = safeStartDiam * 0.5
		local endScaleXY = safeEndDiam * 0.5
		local dur = math.clamp(duration or 0.34, 0.15, 0.38)
		local ease = easingStyle or Enum.EasingStyle.Exponential

		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = ringColor
		p.Transparency = startTrans
		p.Size = Vector3.new(safeStartDiam, 0.45, safeStartDiam)
		p.CFrame = cf
		p.Parent = Workspace
		Debris:AddItem(p, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(p, 0.5)

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://3270017"
		mesh.Scale = Vector3.new(startScaleXY, startScaleXY, startDepth)
		mesh.Parent = p

		pcall(function()
			TweenService:Create(mesh, TweenInfo.new(dur, ease, Enum.EasingDirection.Out), {
				Scale = Vector3.new(endScaleXY, endScaleXY, endDepth),
			}):Play()
			TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Size = Vector3.new(safeEndDiam, 0.45, safeEndDiam),
				Transparency = 1,
			}):Play()
		end)
		return p, mesh
	end

	if style == "Quantum Leap" then
		if hum and not hum.Sit then
			CosmeticObjects.CamShakeId = (CosmeticObjects.CamShakeId or 0) + 1
			local myShakeId = CosmeticObjects.CamShakeId
			task.spawn(function()
				local startT = tick()
				local dur = 0.09
				while tick() - startT < dur do
					if CosmeticObjects.CamShakeId ~= myShakeId or not hum.Parent or hum.Sit then
						break
					end
					local progress = math.clamp((tick() - startT) / dur, 0, 1)
					local amp = (isLanding and 0.12 or 0.08) * ((1 - progress) ^ 2)
					hum.CameraOffset = Vector3.new(
						(math.random() * 2 - 1) * amp,
						(math.random() * 2 - 1) * amp * 1.2,
						(math.random() * 2 - 1) * amp * 0.45
					)
					task.wait(0.016)
				end
				if CosmeticObjects.CamShakeId == myShakeId and hum and hum.Parent then
					hum.CameraOffset = Vector3.zero
				end
			end)
		end

		local mainDiam = math.clamp(targetDiam, 5.5, 10.8)
		spawnTorusRingImmediate(
			"_Tempo_QuantumRing1",
			flatRingCF,
			col,
			1.2,
			mainDiam,
			torusDepth * 1.25,
			torusDepth * 0.85,
			0.14,
			0.34,
			Enum.EasingStyle.Exponential
		)
		spawnTorusRingImmediate(
			"_Tempo_QuantumRing2",
			CFrame.new(groundPos + Vector3.new(0, 0.22, 0)) * CFrame.Angles(math.rad(90), 0, 0),
			col2,
			0.85,
			mainDiam * 0.72,
			torusDepth * 1.10,
			torusDepth * 0.75,
			0.22,
			0.34,
			Enum.EasingStyle.Exponential
		)

		local qHost = Instance.new("Part")
		qHost.Name = "_Tempo_QuantumLeapHost"
		qHost.Shape = Enum.PartType.Ball
		qHost.Anchored = true
		qHost.CanCollide = false
		qHost.CanTouch = false
		qHost.CanQuery = false
		qHost.Massless = true
		qHost.CastShadow = false
		qHost.Transparency = 1
		qHost.Size = Vector3.new(0.6, 0.6, 0.6)
		qHost.CFrame = CFrame.new(groundPos)
		qHost.Parent = Workspace
		Debris:AddItem(qHost, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(qHost, 0.5)

		local qAtt = Instance.new("Attachment")
		qAtt.Name = "QuantumLeapAtt"
		qAtt.Parent = qHost

		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "_Tempo_QuantumLeapSparks"
		sparks.Texture = ActiveGrabFX.PickSparkTexture(1)
		sparks.Rate = 0
		sparks.Color = ColorSequence.new(col, col2)
		sparks.LightEmission = 0.85
		sparks.LightInfluence = 0
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.SpreadAngle = Vector2.new(62, 62)
		sparks.Speed = NumberRange.new(16, 26)
		sparks.Acceleration = Vector3.new(0, -24, 0)
		sparks.Drag = 4.5
		sparks.Lifetime = NumberRange.new(0.20, 0.34)
		sparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.25, 0.44),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.55, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparks.Parent = qAtt

		local sparks2 = sparks:Clone()
		sparks2.Name = "_Tempo_QuantumLeapSparks2"
		sparks2.Texture = ActiveGrabFX.PickSparkTexture(2)
		sparks2.Parent = qAtt

		local flash = Instance.new("PointLight")
		flash.Name = "_Tempo_QuantumLeapLight"
		flash.Color = col
		flash.Brightness = 2.0
		flash.Range = 10
		flash.Shadows = false
		flash.Parent = qHost

		pcall(function()
			TweenService:Create(flash, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Brightness = 0,
				Range = 0,
			}):Play()
			sparks:Emit(12)
			sparks2:Emit(10)
		end)
		return
	end

	if style == "Dust" then
		local dustHost = Instance.new("Part")
		dustHost.Name = "_Tempo_JumpDustHost"
		dustHost.Shape = Enum.PartType.Ball
		dustHost.Anchored = true
		dustHost.CanCollide = false
		dustHost.CanTouch = false
		dustHost.CanQuery = false
		dustHost.Massless = true
		dustHost.CastShadow = false
		dustHost.Transparency = 1
		dustHost.Size = Vector3.new(0.8, 0.8, 0.8)
		dustHost.CFrame = CFrame.new(groundPos)
		dustHost.Parent = Workspace
		Debris:AddItem(dustHost, 0.5)
		ActiveGrabFX.ScheduleVFXCleanup(dustHost, 0.5)

		local dustEmitter = Instance.new("ParticleEmitter")
		dustEmitter.Name = "_Tempo_JumpDustEmitter"
		dustEmitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
		dustEmitter.Rate = 0
		dustEmitter.Color = ColorSequence.new(
			col:Lerp(Color3.fromRGB(230, 232, 240), 0.55),
			Color3.fromRGB(195, 200, 212)
		)
		dustEmitter.LightEmission = 0.35
		dustEmitter.LightInfluence = 0.25
		dustEmitter.EmissionDirection = Enum.NormalId.Top
		dustEmitter.SpreadAngle = Vector2.new(82, 82)
		dustEmitter.Speed = NumberRange.new(12, 22)
		dustEmitter.Drag = 5.5
		dustEmitter.Acceleration = Vector3.new(0, -14, 0)
		dustEmitter.Lifetime = NumberRange.new(0.22, 0.36)
		dustEmitter.RotSpeed = NumberRange.new(-90, 90)
		dustEmitter.Rotation = NumberRange.new(0, 360)
		dustEmitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.45, 1.25),
			NumberSequenceKeypoint.new(1, 1.85),
		})
		dustEmitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.55, 0.62),
			NumberSequenceKeypoint.new(1, 1),
		})
		dustEmitter.Parent = dustHost

		pcall(function()
			dustEmitter:Emit(isLanding and 18 or 14)
		end)
		return
	end

	if style == "Shockwave" then
		local shockDiam = math.clamp(targetDiam * 1.05, 6.0, 11.8)
		spawnTorusRingImmediate(
			"_Tempo_JumpShockwaveStyle",
			flatRingCF,
			col,
			1.2,
			shockDiam,
			torusDepth * 1.35,
			torusDepth * 0.90,
			0.14,
			0.32,
			Enum.EasingStyle.Back
		)
		return
	end

	local ringDiam = math.clamp(targetDiam, 5.0, 10.5)
	spawnTorusRingImmediate(
		"_Tempo_JumpRing1",
		flatRingCF,
		col,
		1.1,
		ringDiam,
		torusDepth * 1.18,
		torusDepth * 0.80,
		0.16,
		0.34,
		Enum.EasingStyle.Exponential
	)
	spawnTorusRingImmediate(
		"_Tempo_JumpRing2",
		CFrame.new(groundPos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(math.rad(90), 0, 0),
		col2,
		0.8,
		ringDiam * 0.74,
		torusDepth * 1.0,
		torusDepth * 0.72,
		0.24,
		0.34,
		Enum.EasingStyle.Exponential
	)
end

local function stepGhostTrail(dt, now)
	for i = #ActiveGhosts, 1, -1 do
		local g = ActiveGhosts[i]
		if not g or not g.Parent then
			table.remove(ActiveGhosts, i)
		end
	end

	if not State.GhostTrailEnabled then
		GhostSpawnAccum = 0
		return
	end

	GhostSpawnAccum += dt
	if GhostSpawnAccum < 0.08 then
		return
	end

	if #ActiveGhosts >= 5 then
		return
	end

	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end

	local vel = Vector3.zero
	pcall(function()
		vel = hrp.AssemblyLinearVelocity or hrp.Velocity or Vector3.zero
	end)
	if vel.Magnitude <= 20 then
		return
	end
	GhostSpawnAccum = 0

	local ghost = Instance.new("Part")
	ghost.Name = "_Tempo_GhostTrail"
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanTouch = false
	ghost.CanQuery = false
	ghost.Massless = true
	ghost.CastShadow = false
	ghost.Material = Enum.Material.ForceField
	ghost.Color = State.CosmeticRainbow and Color3.fromHSV(((now or tick()) * 0.25) % 1, 0.85, 1) or State.CosmeticColor1
	ghost.Transparency = 0.7
	ghost.Size = hrp.Size
	ghost.CFrame = hrp.CFrame
	ghost.Parent = Workspace
	Debris:AddItem(ghost, 0.5)
	ActiveGrabFX.ScheduleVFXCleanup(ghost, 0.5)

	table.insert(ActiveGhosts, ghost)

	pcall(function()
		TweenService:Create(ghost, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
	end)
end

local function bindCharacterEvents(char)
	if not char then
		return
	end
	if CosmeticObjects.JumpConn then
		pcall(function()
			CosmeticObjects.JumpConn:Disconnect()
		end)
		CosmeticObjects.JumpConn = nil
	end
	if CosmeticObjects.JumpingSignalConn then
		pcall(function()
			CosmeticObjects.JumpingSignalConn:Disconnect()
		end)
		CosmeticObjects.JumpingSignalConn = nil
	end
	if CosmeticObjects.LandedSignalConn then
		pcall(function()
			CosmeticObjects.LandedSignalConn:Disconnect()
		end)
		CosmeticObjects.LandedSignalConn = nil
	end
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 6)
		local hrp = char:WaitForChild("HumanoidRootPart", 6)
		if hum and hrp then
			CosmeticObjects.JumpConn = trackConn(hum.StateChanged:Connect(function(oldState, newState)
				local isJumping = (newState == Enum.HumanoidStateType.Jumping)
				local isLanding = (newState == Enum.HumanoidStateType.Landed)
					or (
						oldState == Enum.HumanoidStateType.Freefall
						and (newState == Enum.HumanoidStateType.Running or newState == Enum.HumanoidStateType.RunningNoPhysics)
					)
				if isJumping or isLanding then
					local col = State.CosmeticRainbow and Color3.fromHSV((tick() * 0.25) % 1, 0.85, 1) or State.CosmeticColor1
					spawnJumpShockwave(hrp.Position, col)
					spawnJumpRing(hrp.Position, isLanding)
				end
			end))
			pcall(function()
				if hum.Jumping then
					CosmeticObjects.JumpingSignalConn = trackConn(hum.Jumping:Connect(function(isActive)
						if isActive and hrp.Parent then
							spawnJumpRing(hrp.Position, false)
						end
					end))
				end
			end)
			pcall(function()
				if hum.Landed then
					CosmeticObjects.LandedSignalConn = trackConn(hum.Landed:Connect(function()
						if hrp.Parent then
							spawnJumpRing(hrp.Position, true)
						end
					end))
				end
			end)
		end
		task.wait(0.25)
		rebuildCosmetics()
	end)
end

trackConn(LocalPlayer.CharacterAdded:Connect(bindCharacterEvents))
if LocalPlayer.Character then
	bindCharacterEvents(LocalPlayer.Character)
end

local function stepCosmetics(now)
	local char = LocalPlayer.Character
	if not char then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head") or torso
	if not torso then
		return
	end

	local c1 = State.CosmeticColor1
	local c2 = State.CosmeticColor2
	if State.CosmeticRainbow then
		local h = (now * 0.22) % 1
		c1 = Color3.fromHSV(h, 0.85, 1)
		c2 = Color3.fromHSV((h + 0.22) % 1, 0.85, 1)
	end

	-- Крылья
	if State.WingsEnabled and #CosmeticObjects.WingsLeft > 0 then
		local flap = math.sin(now * State.WingsSpeed * 2.2) * 24
		local sc = State.WingsScale
		for sideIdx = 1, 2 do
			local s = (sideIdx == 1) and -1 or 1
			local list = (sideIdx == 1) and CosmeticObjects.WingsLeft or CosmeticObjects.WingsRight
			local count = #list
			for i, feather in ipairs(list) do
				if feather and feather.Parent then
					local t = (i - 1) / math.max(1, count - 1)
					local len = (2.2 - t * 0.85) * sc
					local wid = ((State.WingsStyle == "Кибер-неон (Cyber)") and 0.14 or 0.28) * sc
					feather.Size = Vector3.new(wid, len, 0.08 * sc)
					if State.WingsStyle == "Демонические (Demon)" then
						feather.Color = Color3.fromRGB(220, 35, 65):Lerp(Color3.fromRGB(45, 10, 25), t)
					else
						feather.Color = c1:Lerp(c2, t)
					end
					local spreadDeg = 18 + t * 52
					local rootCF = torso.CFrame
						* CFrame.new(s * 0.45 * sc, 0.55 - t * 0.35, 0.55)
						* CFrame.Angles(0, math.rad(-s * (25 + flap)), math.rad(-s * spreadDeg))
						* CFrame.new(s * (len * 0.45), 0, 0)
					feather.CFrame = rootCF
				end
			end
		end
	end

	-- Нимб
	if State.HaloEnabled and head and #CosmeticObjects.HaloParts > 0 then
		local hoverY = 1.65 + math.sin(now * 2.5) * 0.14
		local centerCF = CFrame.new(head.Position + Vector3.new(0, hoverY, 0))
			* CFrame.Angles(math.rad(8), now * 1.4, math.rad(6))
		local radius = 1.05
		for i = 1, math.min(16, #CosmeticObjects.HaloParts) do
			local seg = CosmeticObjects.HaloParts[i]
			if seg and seg.Parent then
				local ang = ((i - 1) / 16) * math.pi * 2
				local pos = centerCF * CFrame.new(math.cos(ang) * radius, 0, math.sin(ang) * radius)
				seg.CFrame = CFrame.lookAt(pos.Position, (centerCF * CFrame.new(math.cos(ang + 0.2) * radius, 0, math.sin(ang + 0.2) * radius)).Position)
				seg.Color = c1:Lerp(c2, (i - 1) / 16)
			end
		end
		if #CosmeticObjects.HaloParts > 16 then
			for idx = 17, #CosmeticObjects.HaloParts do
				local gem = CosmeticObjects.HaloParts[idx]
				if gem and gem.Parent then
					local j = idx - 16
					local ang = ((j - 1) / 8) * math.pi * 2 - now * 1.8
					local r2 = (State.HaloStyle == "Двойной нимб") and 0.68 or 1.15
					local yOff = (State.HaloStyle == "Звёздная корона") and 0.24 or 0
					gem.CFrame = CFrame.new(head.Position + Vector3.new(math.cos(ang) * r2, hoverY + yOff, math.sin(ang) * r2))
						* CFrame.Angles(0, -ang, math.rad(45))
					gem.Color = c2
				end
			end
		end
	end

	-- China Hat
	if State.ChinaHatEnabled and head and CosmeticObjects.ChinaHat and CosmeticObjects.ChinaHat.Parent then
		local hat = CosmeticObjects.ChinaHat
		hat.CFrame = head.CFrame * CFrame.new(0, 1.08 * State.ChinaHatSize, 0)
		hat.Color = c1
		hat.Transparency = State.ChinaHatTransparency
		local m = hat:FindFirstChildOfClass("SpecialMesh")
		if m then
			m.Scale = Vector3.new(2.4, 1.55, 2.4) * State.ChinaHatSize
		end
	end

	-- Орбиты
	if State.OrbsEnabled and #CosmeticObjects.Orbs > 0 then
		local total = #CosmeticObjects.Orbs
		for i, entry in ipairs(CosmeticObjects.Orbs) do
			local orb = entry.Part
			if orb and orb.Parent then
				local ang = now * State.OrbsSpeed * 2.0 + ((i - 1) / total) * math.pi * 2
				local r = 3.2
				local yWave = math.sin(now * 2.8 + i * 1.3) * 1.4
				orb.CFrame = CFrame.new(torso.Position + Vector3.new(math.cos(ang) * r, yWave, math.sin(ang) * r))
				local col = c1:Lerp(c2, (i - 1) / math.max(1, total - 1))
				orb.Color = col
				if entry.Trail then
					entry.Trail.Color = ColorSequence.new(col, c2)
				end
			end
		end
	end

	-- Радужный цвет на ауре/трейлах/SelfChams
	if State.CosmeticRainbow then
		if CosmeticObjects.AuraEmitter then
			CosmeticObjects.AuraEmitter.Color = ColorSequence.new(c1, c2)
		end
		for _, obj in ipairs(CosmeticObjects.Trails) do
			if obj:IsA("Trail") then
				obj.Color = ColorSequence.new(c1, c2)
			end
		end
		if State.SelfChamsEnabled then
			for part in pairs(CosmeticObjects.SavedSelfParts) do
				if part and part.Parent and part.Transparency < 0.98 then
					part.Color = c1
				end
			end
		end
	end
end

-- ============================================================================
-- 10. МОДУЛЬ ПОДСВЕТКИ ИГРОКОВ И PCLD (CHAMS, NAMETAGS, PCLD SMOOTH)
-- ============================================================================
local PlayerVisuals = {}
local FriendCache = {}
local PCLDCache = {}
local AdornFolder = Instance.new("Folder")
AdornFolder.Name = "_Tempo_Adornments"
AdornFolder.Parent = SafeGuiParent
trackInst(AdornFolder)

local function isPlayerFriend(plr)
	if FriendCache[plr.UserId] ~= nil then
		return FriendCache[plr.UserId]
	end
	FriendCache[plr.UserId] = false
	task.spawn(function()
		local ok, res = pcall(function()
			if plr.IsFriendsWith then
				return plr:IsFriendsWith(LocalPlayer.UserId)
			end
			return LocalPlayer:IsFriendsWith(plr.UserId)
		end)
		if ok then
			FriendCache[plr.UserId] = (res == true)
		end
	end)
	return FriendCache[plr.UserId]
end

local function clearPlayerVisual(plr)
	local data = PlayerVisuals[plr]
	if data then
		safeDestroy(data.Highlight)
		safeDestroy(data.Billboard)
		PlayerVisuals[plr] = nil
	end
end

local function clearAllPCLD()
	for part, d in pairs(PCLDCache) do
		safeDestroy(d.SmoothPart)
		safeDestroy(d.Box)
		safeDestroy(d.Highlight)
		if part and part.Parent then
			pcall(function()
				part.Transparency = 1
			end)
		end
	end
	PCLDCache = {}
end

local function stepPlayerAndPCLDVisuals(now)
	local rainbowCol = Color3.fromHSV((now * 0.2) % 1, 0.85, 1)
	local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

	if not State.ChamsEnabled and not State.NametagsEnabled then
		for plr in pairs(PlayerVisuals) do
			clearPlayerVisual(plr)
		end
	else
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer then
				local char = plr.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local head = char and char:FindFirstChild("Head")
				if char and hrp then
					local entry = PlayerVisuals[plr]
					if not entry then
						entry = {}
						PlayerVisuals[plr] = entry
					end

					local isFriend = State.ChamsHighlightFriends and isPlayerFriend(plr)
					local fillCol = isFriend and State.ChamsFriendColor or (State.ChamsRainbow and rainbowCol or State.ChamsFillColor)
					local outCol = isFriend and State.ChamsFriendColor or State.ChamsOutlineColor

					if State.ChamsEnabled then
						if not entry.Highlight or not entry.Highlight.Parent then
							local hl = Instance.new("Highlight")
							hl.Name = "_Tempo_PlayerHL"
							hl.Parent = AdornFolder
							entry.Highlight = trackInst(hl)
						end
						entry.Highlight.Adornee = char
						entry.Highlight.FillColor = fillCol
						entry.Highlight.OutlineColor = outCol
						entry.Highlight.FillTransparency = State.ChamsFillTrans
						entry.Highlight.OutlineTransparency = State.ChamsOutlineTrans
						entry.Highlight.DepthMode = State.ChamsAlwaysOnTop and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
					elseif entry.Highlight then
						safeDestroy(entry.Highlight)
						entry.Highlight = nil
					end

					if State.NametagsEnabled and head then
						if not entry.Billboard or not entry.Billboard.Parent then
							local bb = Instance.new("BillboardGui")
							bb.Name = "_Tempo_Nametag"
							bb.Size = UDim2.new(0, 170, 0, 34)
							bb.StudsOffset = Vector3.new(0, 2.8, 0)
							bb.AlwaysOnTop = true
							bb.MaxDistance = 800
							bb.Parent = AdornFolder

							local lbl = Instance.new("TextLabel")
							lbl.Name = "Title"
							lbl.Size = UDim2.new(1, 0, 1, 0)
							lbl.BackgroundTransparency = 1
							lbl.Font = Enum.Font.GothamBold
							lbl.TextSize = 13
							lbl.TextStrokeTransparency = 0.35
							lbl.TextColor3 = Color3.fromRGB(245, 246, 255)
							lbl.Parent = bb

							entry.Billboard = trackInst(bb)
							entry.Label = lbl
						end
						entry.Billboard.Adornee = head
						local dist = myRoot and math.floor((hrp.Position - myRoot.Position).Magnitude) or 0
						local friendTag = isPlayerFriend(plr)
						local nameStr = plr.Name .. " | " .. tostring(dist) .. "m"
						if friendTag then
							nameStr = nameStr .. " ★"
						end
						entry.Label.Text = nameStr
						entry.Label.TextColor3 = friendTag and State.ChamsFriendColor or Color3.fromRGB(245, 246, 255)
					elseif entry.Billboard then
						safeDestroy(entry.Billboard)
						entry.Billboard = nil
						entry.Label = nil
					end
				else
					clearPlayerVisual(plr)
				end
			end
		end
	end

	-- PCLD (PlayerCharacterLocationDetector в FTAP)
	if not State.PCLDEnabled then
		if next(PCLDCache) ~= nil then
			clearAllPCLD()
		end
	else
		for _, obj in ipairs(Workspace:GetChildren()) do
			if obj:IsA("BasePart") and obj.Name == "PlayerCharacterLocationDetector" and not PCLDCache[obj] then
				local sp = makeCosmeticPart("_Tempo_PCLDSmooth", Workspace)
				sp.Transparency = 1
				sp.Size = obj.Size
				sp.CFrame = obj.CFrame

				local box = Instance.new("BoxHandleAdornment")
				box.Name = "_Tempo_PCLDBox"
				box.Adornee = sp
				box.AlwaysOnTop = true
				box.ZIndex = 6
				box.Transparency = 0.45
				box.Color3 = State.PCLDColor
				box.Size = obj.Size + Vector3.new(0.12, 0.12, 0.12)
				box.Parent = AdornFolder

				local hl = nil
				if State.PCLDGlow then
					hl = Instance.new("Highlight")
					hl.Adornee = sp
					hl.FillColor = State.PCLDColor
					hl.OutlineColor = Color3.new(1, 1, 1)
					hl.FillTransparency = 0.6
					hl.OutlineTransparency = 0.15
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.Parent = AdornFolder
				end

				PCLDCache[obj] = { SmoothPart = trackInst(sp), Box = trackInst(box), Highlight = trackInst(hl) }
			end
		end

		for part, d in pairs(PCLDCache) do
			if not part or not part.Parent then
				safeDestroy(d.SmoothPart)
				safeDestroy(d.Box)
				safeDestroy(d.Highlight)
				PCLDCache[part] = nil
			else
				d.SmoothPart.Size = part.Size
				d.SmoothPart.CFrame = d.SmoothPart.CFrame:Lerp(part.CFrame, 0.22)
				d.Box.Color3 = State.PCLDColor
				d.Box.Size = part.Size + Vector3.new(0.12, 0.12, 0.12)
				if d.Highlight then
					d.Highlight.FillColor = State.PCLDColor
					d.Highlight.Enabled = State.PCLDGlow
				end
			end
		end
	end
end

trackConn(Players.PlayerRemoving:Connect(clearPlayerVisual))

local SetPalletImage, SetPalletText, SetPalletColor, TogglePalletEnabled, PalletCustomizerAPI

-- Подсветка и шлейф паллетов в FTAP (Pallet Glow & Trail)
local clearAllPallets, stepPalletGlowVisuals
do
	local PalletCache = {}
	local PalletScanAccum = 0

	local function clearPalletEntry(target)
		local d = PalletCache[target]
		if d then
			safeDestroy(d.Highlight)
			safeDestroy(d.Trail)
			safeDestroy(d.Att0)
			safeDestroy(d.Att1)
			PalletCache[target] = nil
		end
	end

	clearAllPallets = function()
		for target in pairs(PalletCache) do
			clearPalletEntry(target)
		end
		table.clear(PalletCache)
	end

	local function resolvePalletRoot(inst)
		if not inst or not inst.Parent then
			return nil
		end
		if string.find(inst.Name, "^_Tempo_") then
			return nil
		end
		local lower = string.lower(inst.Name)
		if not string.find(lower, "pallet", 1, true) then
			return nil
		end
		if inst:IsA("Model") then
			return inst
		end
		if inst:IsA("BasePart") then
			local p = inst.Parent
			if p and p:IsA("Model") and string.find(string.lower(p.Name), "pallet", 1, true) then
				return p
			end
			return inst
		end
		return nil
	end

	local function attachPalletVisual(target)
		if not target or PalletCache[target] then
			return
		end
		local basePart = target:IsA("BasePart") and target or target:FindFirstChildWhichIsA("BasePart")
		if not basePart then
			return
		end

		local hl = Instance.new("Highlight")
		hl.Name = "_Tempo_PalletHL"
		hl.Adornee = target
		hl.FillColor = State.CosmeticColor1
		hl.FillTransparency = 0.9
		hl.OutlineColor = State.CosmeticColor1
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = AdornFolder

		local a0 = Instance.new("Attachment")
		a0.Name = "_Tempo_PalletAtt0"
		a0.Position = Vector3.new(0, 0, -math.max(0.8, basePart.Size.Z * 0.4))
		a0.Parent = basePart

		local a1 = Instance.new("Attachment")
		a1.Name = "_Tempo_PalletAtt1"
		a1.Position = Vector3.new(0, 0, math.max(0.8, basePart.Size.Z * 0.4))
		a1.Parent = basePart

		local tr = Instance.new("Trail")
		tr.Name = "_Tempo_PalletTrail"
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = 0.35
		tr.LightEmission = 1
		tr.FaceCamera = true
		tr.Color = ColorSequence.new(State.CosmeticColor1, State.CosmeticColor2)
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		tr.Parent = basePart

		PalletCache[target] = {
			Highlight = trackInst(hl),
			Trail = trackInst(tr),
			Att0 = trackInst(a0),
			Att1 = trackInst(a1),
		}
	end

	if Workspace.DescendantAdded then
		trackConn(Workspace.DescendantAdded:Connect(function(desc)
			if not State.PalletGlowEnabled then
				return
			end
			local root = resolvePalletRoot(desc)
			if root then
				task.defer(function()
					if State.PalletGlowEnabled and root.Parent then
						attachPalletVisual(root)
					end
				end)
			end
		end))
	end

	stepPalletGlowVisuals = function(dt, now)
		if not State.PalletGlowEnabled then
			if next(PalletCache) ~= nil then
				clearAllPallets()
			end
			return
		end

		PalletScanAccum += dt
		if PalletScanAccum >= 1.0 then
			PalletScanAccum = 0
			for _, desc in ipairs(Workspace:GetDescendants()) do
				local root = resolvePalletRoot(desc)
				if root and not PalletCache[root] then
					attachPalletVisual(root)
				end
			end
		end

		local c1 = State.CosmeticRainbow and Color3.fromHSV((now * 0.22) % 1, 0.85, 1) or State.CosmeticColor1
		local c2 = State.CosmeticRainbow and Color3.fromHSV(((now * 0.22) + 0.22) % 1, 0.85, 1) or State.CosmeticColor2

		for target, d in pairs(PalletCache) do
			if not target or not target.Parent then
				clearPalletEntry(target)
			else
			if d.Highlight and d.Highlight.Parent then
				local customActive = State.PalletCustomEnabled and PalletCustomizerAPI and PalletCustomizerAPI.IsModelCustomized(target)
				d.Highlight.Enabled = not customActive
				d.Highlight.OutlineColor = c1
				d.Highlight.FillColor = c1
			end
				if d.Trail and d.Trail.Parent then
					d.Trail.Color = ColorSequence.new(c1, c2)
				end
			end
		end
	end
end

-- ============================================================================
-- 11. МОДУЛЬ КАМЕРЫ, ПРИЦЕЛА И TEMPO GLASS HUD (OVERLAY)
-- ============================================================================
local OverlayGui = Instance.new("ScreenGui")
OverlayGui.Name = "_Tempo_OverlayGui"
OverlayGui.IgnoreGuiInset = true
OverlayGui.ResetOnSpawn = false
OverlayGui.DisplayOrder = 99990
OverlayGui.Parent = SafeGuiParent
trackInst(OverlayGui)

-- Кинематографичные полосы (Cinema Letterbox Bars)
local TopCinemaBar = Instance.new("Frame")
TopCinemaBar.Name = "TopCinemaBar"
TopCinemaBar.AnchorPoint = Vector2.new(0, 0)
TopCinemaBar.Position = UDim2.new(0, 0, 0, 0)
TopCinemaBar.Size = UDim2.new(1, 0, 0, 0)
TopCinemaBar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
TopCinemaBar.BorderSizePixel = 0
TopCinemaBar.ZIndex = 2
TopCinemaBar.Parent = OverlayGui

local BottomCinemaBar = Instance.new("Frame")
BottomCinemaBar.Name = "BottomCinemaBar"
BottomCinemaBar.AnchorPoint = Vector2.new(0, 1)
BottomCinemaBar.Position = UDim2.new(0, 0, 1, 0)
BottomCinemaBar.Size = UDim2.new(1, 0, 0, 0)
BottomCinemaBar.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
BottomCinemaBar.BorderSizePixel = 0
BottomCinemaBar.ZIndex = 2
BottomCinemaBar.Parent = OverlayGui

local function updateCinemaBars()
	local targetH = State.CinemaBars and UDim2.new(1, 0, 0.11, 0) or UDim2.new(1, 0, 0, 0)
	TweenService:Create(TopCinemaBar, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = targetH }):Play()
	TweenService:Create(BottomCinemaBar, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = targetH }):Play()
end

-- Экранная Кино-Виньетка и Художественный Фильтр (Screen-Space Shaders)
local ScreenFilterFrame = Instance.new("Frame")
ScreenFilterFrame.Name = "ScreenColorFilter"
ScreenFilterFrame.Size = UDim2.new(1, 0, 1, 0)
ScreenFilterFrame.BackgroundColor3 = Color3.fromRGB(255, 195, 145)
ScreenFilterFrame.BackgroundTransparency = 1
ScreenFilterFrame.BorderSizePixel = 0
ScreenFilterFrame.Active = false
ScreenFilterFrame.ZIndex = 1
ScreenFilterFrame.Parent = OverlayGui

local ScreenFilterGrad = Instance.new("UIGradient")
ScreenFilterGrad.Rotation = 35
ScreenFilterGrad.Parent = ScreenFilterFrame

local VignetteEdges = {}
do
	local edgeDefs = {
		{ Pos = UDim2.new(0, 0, 0, 0), Anchor = Vector2.new(0, 0), Size = UDim2.new(1, 0, 0.24, 0), Rot = 90 },
		{ Pos = UDim2.new(0, 0, 1, 0), Anchor = Vector2.new(0, 1), Size = UDim2.new(1, 0, 0.24, 0), Rot = 270 },
		{ Pos = UDim2.new(0, 0, 0, 0), Anchor = Vector2.new(0, 0), Size = UDim2.new(0.18, 0, 1, 0), Rot = 0 },
		{ Pos = UDim2.new(1, 0, 0, 0), Anchor = Vector2.new(1, 0), Size = UDim2.new(0.18, 0, 1, 0), Rot = 180 },
	}
	for _, d in ipairs(edgeDefs) do
		local f = Instance.new("Frame")
		f.Position = d.Pos
		f.AnchorPoint = d.Anchor
		f.Size = d.Size
		f.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
		f.BackgroundTransparency = 0.45
		f.BorderSizePixel = 0
		f.Active = false
		f.Visible = false
		f.ZIndex = 1
		local ug = Instance.new("UIGradient")
		ug.Rotation = d.Rot
		ug.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		ug.Parent = f
		f.Parent = OverlayGui
		table.insert(VignetteEdges, f)
	end
end

local SCREEN_FILTER_STYLES = {
	["Warm Vintage"] = { C1 = Color3.fromRGB(255, 185, 120), C2 = Color3.fromRGB(215, 110, 145) },
	["Cold Nord"] = { C1 = Color3.fromRGB(110, 195, 255), C2 = Color3.fromRGB(70, 95, 210) },
	["VHS Cyber"] = { C1 = Color3.fromRGB(255, 45, 165), C2 = Color3.fromRGB(0, 235, 255) },
	["Sakura Glow"] = { C1 = Color3.fromRGB(255, 155, 205), C2 = Color3.fromRGB(255, 220, 235) },
	["Emerald Matrix"] = { C1 = Color3.fromRGB(40, 245, 155), C2 = Color3.fromRGB(10, 95, 75) },
}

local function updateScreenSpaceShaders()
	local vigTrans = math.clamp(1 - State.VignetteIntensity, 0.05, 0.98)
	for _, edge in ipairs(VignetteEdges) do
		edge.Visible = State.VignetteEnabled
		edge.BackgroundTransparency = vigTrans
	end

	if State.ScreenFilterEnabled then
		local st = SCREEN_FILTER_STYLES[State.ScreenFilterStyle] or SCREEN_FILTER_STYLES["Warm Vintage"]
		ScreenFilterFrame.Visible = true
		ScreenFilterFrame.BackgroundColor3 = Color3.new(1, 1, 1)
		ScreenFilterFrame.BackgroundTransparency = math.clamp(1 - State.ScreenFilterAlpha, 0.55, 0.99)
		ScreenFilterGrad.Color = ColorSequence.new(st.C1, st.C2)
	else
		ScreenFilterFrame.Visible = false
		ScreenFilterFrame.BackgroundTransparency = 1
	end
end

-- Стеклянная Ватермарка (Tempo Glass HUD)
local HUDFrame = Instance.new("Frame")
HUDFrame.Name = "TempoHUD"
HUDFrame.AnchorPoint = Vector2.new(1, 0)
HUDFrame.Position = UDim2.new(1, -18, 0, 16)
HUDFrame.Size = UDim2.new(0, 420, 0, 34)
HUDFrame.AutomaticSize = Enum.AutomaticSize.X
HUDFrame.BackgroundColor3 = Color3.fromRGB(13, 16, 28)
HUDFrame.BackgroundTransparency = 0.16
HUDFrame.BorderSizePixel = 0
HUDFrame.ZIndex = 10
HUDFrame.Parent = OverlayGui

local HUDCorner = Instance.new("UICorner")
HUDCorner.CornerRadius = UDim.new(0, 10)
HUDCorner.Parent = HUDFrame

local HUDStroke = Instance.new("UIStroke")
HUDStroke.Thickness = 1.4
HUDStroke.Color = State.HUDColor
HUDStroke.Transparency = 0.2
HUDStroke.Parent = HUDFrame

local HUDPadding = Instance.new("UIPadding")
HUDPadding.PaddingLeft = UDim.new(0, 14)
HUDPadding.PaddingRight = UDim.new(0, 14)
HUDPadding.Parent = HUDFrame

local HUDAccentDot = Instance.new("Frame")
HUDAccentDot.Size = UDim2.new(0, 8, 0, 8)
HUDAccentDot.AnchorPoint = Vector2.new(0, 0.5)
HUDAccentDot.Position = UDim2.new(0, 0, 0.5, 0)
HUDAccentDot.BackgroundColor3 = State.HUDColor
HUDAccentDot.BorderSizePixel = 0
HUDAccentDot.Parent = HUDFrame
local DotCorner = Instance.new("UICorner")
DotCorner.CornerRadius = UDim.new(1, 0)
DotCorner.Parent = HUDAccentDot

local HUDLabel = Instance.new("TextLabel")
HUDLabel.Name = "InfoText"
HUDLabel.BackgroundTransparency = 1
HUDLabel.Position = UDim2.new(0, 16, 0, 0)
HUDLabel.Size = UDim2.new(0, 0, 1, 0)
HUDLabel.AutomaticSize = Enum.AutomaticSize.X
HUDLabel.Font = Enum.Font.GothamSemibold
HUDLabel.TextSize = 13
HUDLabel.TextColor3 = Color3.fromRGB(240, 243, 255)
HUDLabel.TextXAlignment = Enum.TextXAlignment.Left
HUDLabel.Text = "Tempo Visuals  •  FTAP"
HUDLabel.Parent = HUDFrame

local function updateHUDPosition()
	HUDFrame.Visible = State.HUDEnabled
	if State.HUDPosition == "Сверху слева" then
		HUDFrame.AnchorPoint = Vector2.new(0, 0)
		HUDFrame.Position = UDim2.new(0, 18, 0, 16)
	elseif State.HUDPosition == "Сверху по центру" then
		HUDFrame.AnchorPoint = Vector2.new(0.5, 0)
		HUDFrame.Position = UDim2.new(0.5, 0, 0, 14)
	elseif State.HUDPosition == "Снизу слева" then
		HUDFrame.AnchorPoint = Vector2.new(0, 1)
		HUDFrame.Position = UDim2.new(0, 18, 1, -16)
	else
		HUDFrame.AnchorPoint = Vector2.new(1, 0)
		HUDFrame.Position = UDim2.new(1, -18, 0, 16)
	end
end
updateHUDPosition()

-- Кастомный прицел (Crosshair)
local CrosshairRoot = Instance.new("Frame")
CrosshairRoot.Name = "CrosshairRoot"
CrosshairRoot.AnchorPoint = Vector2.new(0.5, 0.5)
CrosshairRoot.Position = UDim2.new(0.5, 0, 0.5, 0)
CrosshairRoot.Size = UDim2.new(0, 80, 0, 80)
CrosshairRoot.BackgroundTransparency = 1
CrosshairRoot.Visible = false
CrosshairRoot.ZIndex = 15
CrosshairRoot.Parent = OverlayGui

local CrossBars = {}
for i = 1, 4 do
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.BackgroundColor3 = State.CrosshairColor
	bar.BorderSizePixel = 0
	local st = Instance.new("UIStroke")
	st.Thickness = 1
	st.Color = Color3.fromRGB(0, 0, 0)
	st.Transparency = 0.35
	st.Parent = bar
	bar.Parent = CrosshairRoot
	CrossBars[i] = bar
end

local CrossCenterDot = Instance.new("Frame")
CrossCenterDot.AnchorPoint = Vector2.new(0.5, 0.5)
CrossCenterDot.Position = UDim2.new(0.5, 0, 0.5, 0)
CrossCenterDot.Size = UDim2.new(0, 4, 0, 4)
CrossCenterDot.BackgroundColor3 = State.CrosshairColor
CrossCenterDot.BorderSizePixel = 0
CrossCenterDot.Parent = CrosshairRoot
local cDotCorner = Instance.new("UICorner")
cDotCorner.CornerRadius = UDim.new(1, 0)
cDotCorner.Parent = CrossCenterDot

local CrossCircle = Instance.new("Frame")
CrossCircle.AnchorPoint = Vector2.new(0.5, 0.5)
CrossCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
CrossCircle.BackgroundTransparency = 1
CrossCircle.Visible = false
CrossCircle.Parent = CrosshairRoot
local cRingCorner = Instance.new("UICorner")
cRingCorner.CornerRadius = UDim.new(1, 0)
cRingCorner.Parent = CrossCircle
local CrossCircleStroke = Instance.new("UIStroke")
CrossCircleStroke.Thickness = 2
CrossCircleStroke.Color = State.CrosshairColor
CrossCircleStroke.Parent = CrossCircle

local function stepCrosshair(now, dt)
	CrosshairRoot.Visible = State.CrosshairEnabled
	if not State.CrosshairEnabled then
		return
	end

	local mousePos = UserInputService:GetMouseLocation()
	CrosshairRoot.Position = UDim2.fromOffset(mousePos.X, mousePos.Y)

	local col = State.CrosshairRainbow and Color3.fromHSV((now * 0.3) % 1, 0.85, 1) or State.CrosshairColor
	local sz = State.CrosshairSize
	local th = State.CrosshairThickness
	local gap = State.CrosshairGap
	local style = State.CrosshairStyle

	local showBars = (style == "Классический крест (Cross)" or style == "Крест с точкой (Plus + Dot)" or style == "Вращающийся сюрикен (Spin)")
	local showDot = (style == "Точка (Dot)" or style == "Крест с точкой (Plus + Dot)")
	local showCircle = (style == "Кольцо (Circle)")

	if style == "Вращающийся сюрикен (Spin)" then
		CrosshairRoot.Rotation = (CrosshairRoot.Rotation + dt * State.CrosshairSpinSpeed) % 360
	else
		CrosshairRoot.Rotation = 0
	end

	CrossCenterDot.Visible = showDot
	CrossCenterDot.Size = UDim2.fromOffset(th + 2, th + 2)
	CrossCenterDot.BackgroundColor3 = col

	CrossCircle.Visible = showCircle
	CrossCircle.Size = UDim2.fromOffset(sz * 2.2, sz * 2.2)
	CrossCircleStroke.Thickness = th
	CrossCircleStroke.Color = col

	local offsets = {
		{ 0, -(gap + sz * 0.5), th, sz },
		{ 0, (gap + sz * 0.5), th, sz },
		{ -(gap + sz * 0.5), 0, sz, th },
		{ (gap + sz * 0.5), 0, sz, th },
	}
	for i = 1, 4 do
		local bar = CrossBars[i]
		bar.Visible = showBars
		if showBars then
			local o = offsets[i]
			bar.Position = UDim2.new(0.5, o[1], 0.5, o[2])
			bar.Size = UDim2.fromOffset(o[3], o[4])
			bar.BackgroundColor3 = col
		end
	end
end

-- FPS Boost
local SavedFPSParts = {}
local function applyFPSBoost(enabled)
	if enabled then
		for _, d in ipairs(Workspace:GetDescendants()) do
			if d:IsA("BasePart") and not string.find(d.Name, "^_Tempo_") then
				if d.Material ~= Enum.Material.SmoothPlastic and d.Material ~= Enum.Material.Neon and d.Material ~= Enum.Material.ForceField then
					SavedFPSParts[d] = d.Material
					d.Material = Enum.Material.SmoothPlastic
				end
				d.CastShadow = true
			end
		end
	else
		for part, mat in pairs(SavedFPSParts) do
			if part and part.Parent then
				pcall(function()
					part.Material = mat
					part.CastShadow = true
				end)
			end
		end
		SavedFPSParts = {}
	end
	if not State.Fullbright then
		Lighting.GlobalShadows = (State.GlobalShadows ~= false)
	end
end

-- ============================================================================
-- 12. МОДУЛЬ CAMERA QOL, HEARTBEAT (ENVIRONMENT) И RENDERSTEPPED
-- ============================================================================
-- module-level state (CameraQoL)
local SavedRagdollBlurs = {}
local IsOptifineZooming = false
local CurrentSmoothFOV = OriginalCamera.FieldOfView

local function restoreRagdollBlurs()
	for blurInst, orig in pairs(SavedRagdollBlurs) do
		if blurInst and blurInst.Parent then
			pcall(function()
				blurInst.Size = orig.Size
				blurInst.Enabled = orig.Enabled
			end)
		end
	end
	table.clear(SavedRagdollBlurs)
end

local function stepRagdollBlurQoL()
	if not State.DisableRagdollBlur then
		if next(SavedRagdollBlurs) ~= nil then
			restoreRagdollBlurs()
		end
		return
	end

	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local isRagdolled = false
	if hum and hum.GetState then
		local ok, st = pcall(function()
			return hum:GetState()
		end)
		if ok and (st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown) then
			isRagdolled = true
		end
	end
	if not isRagdolled and char then
		local ragFlag = char:FindFirstChild("Ragdolled")
		if ragFlag and ragFlag:IsA("BoolValue") and ragFlag.Value == true then
			isRagdolled = true
		end
	end

	if isRagdolled then
		local containers = { Lighting, Workspace.CurrentCamera }
		for _, container in ipairs(containers) do
			if not container then
				continue
			end
			for _, child in ipairs(container:GetChildren()) do
				if child:IsA("BlurEffect") and not string.find(child.Name, "^_Tempo_") then
					if not SavedRagdollBlurs[child] then
						SavedRagdollBlurs[child] = {
							Size = child.Size,
							Enabled = child.Enabled,
						}
					end
					pcall(function()
						child.Size = 0
						child.Enabled = false
					end)
				end
			end
		end
	elseif next(SavedRagdollBlurs) ~= nil then
		restoreRagdollBlurs()
	end
end

-- module-level state (Speed Lines & Velocity FOV)
local SpeedLinesGui = nil
local SpeedLinesUI = nil

local function createSpeedLinesUI()
	if SpeedLinesUI and SpeedLinesUI.Parent then
		return SpeedLinesUI
	end

	local existingGui = SafeGuiParent and SafeGuiParent:FindFirstChild("_Tempo_SpeedLinesGui")
	if existingGui then
		local existingImg = existingGui:FindFirstChild("SpeedLinesImage")
		if existingImg and existingImg:IsA("ImageLabel") then
			SpeedLinesGui = existingGui
			SpeedLinesUI = existingImg
			return SpeedLinesUI
		end
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "_Tempo_SpeedLinesGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 99985
	gui.Parent = SafeGuiParent
	SpeedLinesGui = trackInst(gui)

	local img = Instance.new("ImageLabel")
	img.Name = "SpeedLinesImage"
	img.Size = UDim2.fromScale(1, 1)
	img.Position = UDim2.fromScale(0, 0)
	img.BackgroundTransparency = 1
	img.Image = "rbxassetid://1316045217"
	img.ImageColor3 = Color3.fromRGB(255, 255, 255)
	img.ImageTransparency = 1
	img.ScaleType = Enum.ScaleType.Stretch
	img.Active = false
	img.Parent = gui

	SpeedLinesUI = img
	return SpeedLinesUI
end

createSpeedLinesUI()

local SavedZoomMinDist = nil
local SavedZoomMaxDist = nil

local function restoreLockedCameraZoomDist()
	if SavedZoomMinDist ~= nil then
		pcall(function()
			LocalPlayer.CameraMinZoomDistance = SavedZoomMinDist
			LocalPlayer.CameraMaxZoomDistance = State.UnlockZoom and State.MaxZoom or SavedZoomMaxDist
		end)
		SavedZoomMinDist = nil
		SavedZoomMaxDist = nil
	end
end

local function handleCameraAndSpeedInputBegan(input, gameProcessedEvent)
	if gameProcessedEvent then
		return
	end
	if State.OptifineZoomEnabled and input.KeyCode == State.ZoomKey then
		IsOptifineZooming = true
		State.OptifineZoomFOV = math.clamp(State.OptifineZoomFOV or 30, 10, 60)
		pcall(function()
			local cam = Workspace.CurrentCamera
			if cam and cam.Focus and SavedZoomMinDist == nil then
				SavedZoomMinDist = LocalPlayer.CameraMinZoomDistance
				SavedZoomMaxDist = LocalPlayer.CameraMaxZoomDistance
				local dist = math.clamp((cam.CFrame.Position - cam.Focus.Position).Magnitude, 0.5, 400)
				LocalPlayer.CameraMinZoomDistance = dist
				LocalPlayer.CameraMaxZoomDistance = dist
			end
		end)
	end
	if input.KeyCode == State.SpeedLinesKey then
		State.SpeedLinesActive = not State.SpeedLinesActive
		createSpeedLinesUI()
		pushLiveUIValue("SpeedLinesActive", State.SpeedLinesActive)
		print("[Tempo] Speed Lines: " .. tostring(State.SpeedLinesActive))
		pcall(function()
			if WindUI and WindUI.Notify then
				WindUI:Notify({
					Title = "Speed Lines",
					Content = State.SpeedLinesActive and "Линии скорости и Velocity FOV: ВКЛ" or "Линии скорости и Velocity FOV: ВЫКЛ",
					Icon = "lucide:wind",
					Duration = 2,
				})
			end
		end)
	end
end

if UserInputService.InputBegan then
	trackConn(UserInputService.InputBegan:Connect(handleCameraAndSpeedInputBegan))
end

if UserInputService.InputEnded then
	trackConn(UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == State.ZoomKey then
			IsOptifineZooming = false
			restoreLockedCameraZoomDist()
		end
	end))
end

if UserInputService.InputChanged then
	trackConn(UserInputService.InputChanged:Connect(function(input)
		if not State.OptifineZoomEnabled then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			local keyDown = IsOptifineZooming
			if UserInputService.IsKeyDown then
				local okK, held = pcall(function()
					return UserInputService:IsKeyDown(State.ZoomKey)
				end)
				if okK then
					keyDown = held == true
				end
			end
			if keyDown then
				local wheelDelta = (input.Position and input.Position.Z) or 0
				if wheelDelta ~= 0 then
					State.OptifineZoomFOV = math.clamp((State.OptifineZoomFOV or 30) - wheelDelta * 5, 10, 60)
				end
			end
		end
	end))
end

-- ============================================================================
-- 12B. ELEMENTAL FOOTSTEPS (СЛЕДЫ ОТ ШАГОВ) И МАГИЧЕСКАЯ РУНА IDLE VFX
-- ============================================================================
do
local FootstepVFX = {
	HostHRP = nil,
	Att = nil,
	Emitter = nil,
	StepAccum = 0.2,
	LastThemeKey = nil,
}

local function ensureFootstepEmitter(hrp, hum)
	if FootstepVFX.HostHRP == hrp and FootstepVFX.Att and FootstepVFX.Att.Parent == hrp and FootstepVFX.Emitter and FootstepVFX.Emitter.Parent == FootstepVFX.Att then
		return FootstepVFX.Emitter
	end
	safeDestroy(FootstepVFX.Att)

	local hipH = (hum and tonumber(hum.HipHeight)) or 0
	local hrpHalfY = (hrp.Size and hrp.Size.Y * 0.5) or 1.0
	local footOffset = (hipH > 0) and (hipH + hrpHalfY - 0.15) or 2.75

	local att = Instance.new("Attachment")
	att.Name = "_Tempo_FootstepAtt"
	att.Position = Vector3.new(0, -footOffset, 0)
	att.Parent = hrp

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "_Tempo_ElementalFootsteps"
	pe.Texture = "rbxassetid://243660364"
	pe.LockedToPart = false
	pe.Enabled = true
	pe.Rate = 0
	pe.Lifetime = NumberRange.new(0.45, 0.75)
	pe.Speed = NumberRange.new(3.5, 6.5)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.SpreadAngle = Vector2.new(75, 75)
	pe.Acceleration = Vector3.new(0, 2.5, 0)
	pe.Drag = 2.8
	pe.Rotation = NumberRange.new(0, 360)
	pe.RotSpeed = NumberRange.new(-80, 80)
	pe.LightInfluence = 0
	pe.LightEmission = 0.4
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.95),
		NumberSequenceKeypoint.new(1, 1.45),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(0.55, 0.50),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Parent = att

	FootstepVFX.HostHRP = hrp
	FootstepVFX.Att = trackInst(att)
	FootstepVFX.Emitter = pe
	FootstepVFX.StepAccum = 0.2
	FootstepVFX.LastThemeKey = nil
	return pe
end

local function resolveFootstepStyle(floorMat)
	local seasonsOn = State.SeasonsEnabled or State.AutoSeasonCycle
	local preset = State.ActivePreset or ""
	local mapLower = string.lower(State.MapTheme or "")

	if
		string.find(preset, "^%[Cyber%]")
		or string.find(preset, "Vaporwave 80s", 1, true)
		or string.find(preset, "Synthwave", 1, true)
		or floorMat == Enum.Material.Neon
		or string.find(mapLower, "cyber")
		or string.find(mapLower, "neon")
	then
		return "Cyberpunk", "rbxassetid://15502508460", ColorSequence.new(Color3.fromRGB(0, 245, 255), Color3.fromRGB(255, 65, 215)), 0.95
	elseif
		(seasonsOn and State.CurrentSeason == "Winter")
		or string.find(preset, "Frost", 1, true)
		or string.find(preset, "Blizzard", 1, true)
		or string.find(preset, "Alpine", 1, true)
		or floorMat == Enum.Material.Snow
		or floorMat == Enum.Material.Ice
		or floorMat == Enum.Material.Glacier
	then
		return "Snow", "rbxassetid://243660364", ColorSequence.new(Color3.fromRGB(245, 250, 255), Color3.fromRGB(205, 228, 255)), 0.55
	elseif
		(seasonsOn and State.CurrentSeason == "Spring")
		or string.find(preset, "Sakura", 1, true)
		or string.find(preset, "Blossom", 1, true)
		or string.find(preset, "Vibecode Pink", 1, true)
		or string.find(preset, "Pastel Dream", 1, true)
	then
		return "Sakura", "rbxassetid://6772766551", ColorSequence.new(Color3.fromRGB(255, 188, 218), Color3.fromRGB(162, 232, 188)), 0.60
	elseif
		(seasonsOn and State.CurrentSeason == "Autumn")
		or string.find(preset, "Sunset Inari", 1, true)
		or string.find(preset, "Golden Hour", 1, true)
		or string.find(preset, "Autumn Maple", 1, true)
	then
		return "Autumn", "rbxassetid://243660364", ColorSequence.new(Color3.fromRGB(245, 168, 76), Color3.fromRGB(198, 114, 54)), 0.50
	elseif (seasonsOn and State.CurrentSeason == "Summer") or floorMat == Enum.Material.Grass or floorMat == Enum.Material.LeafyGrass then
		return "Grass", "rbxassetid://243660364", ColorSequence.new(Color3.fromRGB(128, 224, 118), Color3.fromRGB(86, 178, 92)), 0.45
	end
	return "Dust", "rbxassetid://243660364", ColorSequence.new(Color3.fromRGB(232, 228, 222), Color3.fromRGB(192, 188, 182)), 0.40
end

CosmeticObjects.ClearIdleAndFootstepVFX = function()
	State.IdleTime = 0
	if CosmeticObjects.ClearIdleMagic then
		CosmeticObjects.ClearIdleMagic()
	end
	if CosmeticObjects.IdleEmitter then
		safeDestroy(CosmeticObjects.IdleEmitter)
		CosmeticObjects.IdleEmitter = nil
	end
	if CosmeticObjects.IdleLight then
		safeDestroy(CosmeticObjects.IdleLight)
		CosmeticObjects.IdleLight = nil
	end
	if CosmeticObjects.IdleAttachment then
		safeDestroy(CosmeticObjects.IdleAttachment)
		CosmeticObjects.IdleAttachment = nil
	end
	if CosmeticObjects.IdleTestPart then
		safeDestroy(CosmeticObjects.IdleTestPart)
		CosmeticObjects.IdleTestPart = nil
	end

	safeDestroy(FootstepVFX.Att)
	FootstepVFX.HostHRP = nil
	FootstepVFX.Att = nil
	FootstepVFX.Emitter = nil
	FootstepVFX.StepAccum = 0.2
	FootstepVFX.LastThemeKey = nil
end

CosmeticObjects.IsCharacterRagdolled = function(char, hum)
	if not hum then
		return true
	end
	if hum.GetState then
		local ok, humState = pcall(function()
			return hum:GetState()
		end)
		if ok and (humState == Enum.HumanoidStateType.Physics or humState == Enum.HumanoidStateType.FallingDown) then
			return true
		end
	end
	return false
end

-- Только следы от шагов (НЕ трогает State.IdleTime и IdleEmitter!)
CosmeticObjects.StepIdleAndFootstepVFX = function(dt)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp then
		return
	end

	local vel = hrp.AssemblyLinearVelocity or hrp.Velocity or Vector3.zero
	local horizSpeed = (vel * Vector3.new(1, 0, 1)).Magnitude

	local humState = nil
	if hum.GetState then
		pcall(function()
			humState = hum:GetState()
		end)
	end
	local notRagdoll = (humState ~= Enum.HumanoidStateType.Physics)
		and (humState ~= Enum.HumanoidStateType.FallingDown)

	local isRunning = State.ElementalFootstepsEnabled
		and horizSpeed > 4
		and hum.Sit == false
		and notRagdoll
		and (hum.FloorMaterial ~= Enum.Material.Air)

	if isRunning then
		FootstepVFX.StepAccum += dt
		if FootstepVFX.StepAccum >= 0.2 then
			FootstepVFX.StepAccum = 0
			local footstepEmitter = ensureFootstepEmitter(hrp, hum)
			local themeKey, tex, colSeq, lightEm = resolveFootstepStyle(hum.FloorMaterial)
			if FootstepVFX.LastThemeKey ~= themeKey then
				FootstepVFX.LastThemeKey = themeKey
				footstepEmitter.Texture = tex
				footstepEmitter.Color = colSeq
				footstepEmitter.LightEmission = lightEm
			end
			footstepEmitter.Enabled = true
			footstepEmitter.Rate = 0
			pcall(function()
				footstepEmitter:Emit(1)
			end)
		end
	else
		FootstepVFX.StepAccum = 0.2
	end
end
end

-- Idle: 96 объёмных рун, верхнее созвездие и два слоя звёздных искр.
;(function()
	local hostHRP, hostCharacter
	local IdleFolder, IdleCloud, IdlePE, IdleGlints, IdleBlend, IdleBloom
	local idleGeometry, idleLinks = {}, {}
	local idleRenderNodes, idleCanopy = {}, {}
	local idleLinkNodes, idleLinkProfiles = {}, {}
	local idleParts, idleFrames = {}, {}
	local idleTweens = {}
	local idleRandom = Random.new()
	local lastIdleColor, lastInputColor, lastIdlePreset, lastAutoMode, lastHideMode
	local idleStyleAccum = 0
	local idleShaderSuppressed = false
	local idleGeneration = 0
	local idleActive = false
	local idleVisible = false
	local idleOrigin, idleTargetOrigin, idlePendingOrigin
	local idleClock, idleStepAccum = 0, 0
	local forceIdleRender = true
	local IDLE_RATE = 200
	local IDLE_POOL_SIZE = 96
	local IDLE_VFX_TTL = 300
	local IDLE_STEP = 1 / 60
	-- Каждый знак — набор отдельных 3D-штрихов в локальной плоскости XY.
	-- Нет текстур рун, шрифтов, BillboardGui, MeshId или зависимости от ассетов.
	local IDLE_GLYPHS = {
		{ {-0.4,-0.6,-0.4,0.6}, {0.4,-0.6,0.4,0.6}, {-0.4,0.08,0.4,-0.08} }, -- H
		{ {0,0.65,0.45,0}, {0.45,0,0,-0.65}, {0,-0.65,-0.45,0}, {-0.45,0,0,0.65} }, -- ромб
		{ {-0.3,-0.65,-0.3,0.65}, {-0.3,0.65,0.38,0.25}, {0.38,0.25,-0.3,0}, {-0.3,0,0.4,-0.65} }, -- R
		{ {0,-0.65,0,0.65}, {0,0.1,-0.4,0.55}, {0,0.1,0.4,0.55} }, -- Y
		{ {-0.3,-0.65,-0.3,0.65}, {-0.3,0.65,0.4,0.3}, {-0.3,0.1,0.32,-0.18} }, -- F
		{ {-0.4,-0.6,0.4,0.6}, {-0.4,0.6,0.4,-0.6} }, -- X
		{ {-0.4,-0.6,-0.4,0.6}, {0.4,-0.6,0.4,0.6}, {-0.4,-0.6,0.4,0.6}, {-0.4,0.6,0.4,-0.6} }, -- дагаз
		{ {-0.3,-0.65,-0.3,0.65}, {-0.3,0.65,0.4,0.3}, {0.4,0.3,-0.3,0}, {-0.3,0,0.4,-0.32}, {0.4,-0.32,-0.3,-0.65} }, -- B
		{ {0,-0.65,0,0.65}, {-0.4,0.15,0,0.65}, {0,0.65,0.4,0.15} }, -- стрела
		{ {-0.35,0.65,0.3,0.15}, {0.3,0.15,-0.3,-0.15}, {-0.3,-0.15,0.35,-0.65} }, -- молния
		{ {-0.3,-0.65,-0.3,0.65}, {-0.3,0,0.4,0.6}, {-0.3,0,0.4,-0.6} }, -- K
		{ {0,0.65,-0.5,-0.5}, {-0.5,-0.5,0.5,-0.5}, {0.5,-0.5,0,0.65} }, -- треугольник-контур
	}

	local function cancelIdleTweens()
		for _, tween in ipairs(idleTweens) do tween:Cancel() end
		table.clear(idleTweens)
	end

	local function clearIdleMagic()
		idleGeneration += 1
		cancelIdleTweens()
		safeDestroy(IdleFolder)
		safeDestroy(IdleCloud)
		safeDestroy(IdlePE)
		safeDestroy(IdleGlints)
		safeDestroy(IdleBlend)
		safeDestroy(IdleBloom)
		for _, part in ipairs(idleParts) do safeDestroy(part) end
		for _, beam in ipairs(idleLinks) do safeDestroy(beam) end
		table.clear(idleGeometry)
		table.clear(idleRenderNodes)
		table.clear(idleCanopy)
		table.clear(idleLinks)
		table.clear(idleLinkNodes)
		table.clear(idleParts)
		table.clear(idleFrames)
		hostHRP, hostCharacter = nil, nil
		IdleFolder, IdleCloud, IdlePE, IdleGlints, IdleBlend, IdleBloom = nil, nil, nil, nil, nil, nil
		idleActive, idleOrigin, idleVisible = false, nil, false
		idleTargetOrigin, idlePendingOrigin = nil, nil
		idleClock, idleStepAccum = 0, 0
		forceIdleRender, lastIdleColor, lastInputColor = true, nil, nil
		lastIdlePreset, lastAutoMode, lastHideMode = nil, nil, nil
		idleStyleAccum, idleShaderSuppressed = 0, false
		CosmeticObjects.IdleShaderSuppressed = false
		CosmeticObjects.IdleFolder = nil
		CosmeticObjects.IdleCloud = nil
		CosmeticObjects.IdleAttachment = nil
		CosmeticObjects.IdleEmitter = nil
		CosmeticObjects.IdleSparkEmitter = nil
		CosmeticObjects.IdleEmitters = nil
	end
	CosmeticObjects.ClearIdleMagic = clearIdleMagic
	CosmeticObjects.IdleGeometry = idleGeometry

	CosmeticObjects.ApplyIdleMagicColor = function()
		local effectiveColor, suppressed = TempoEffects.ResolveIdleRuneStyle()
		if lastIdleColor ~= effectiveColor then
			local color = ColorSequence.new(effectiveColor)
			if IdlePE and IdlePE.Parent then IdlePE.Color = color end
			if IdleGlints and IdleGlints.Parent then IdleGlints.Color = color end
			for _, part in ipairs(idleParts) do
				if part.Parent then part.Color = effectiveColor end
			end
			for _, beam in ipairs(idleLinks) do
				if beam.Parent then beam.Color = color end
			end
			lastIdleColor = effectiveColor
		end
		if suppressed and not idleShaderSuppressed then
			-- На светлом пресете убираем и старые искры сразу, без яркого 12-секундного следа.
			cancelIdleTweens()
			idleActive, idleVisible = false, false
			idlePendingOrigin, idleTargetOrigin = nil, nil
			if IdleBlend then IdleBlend.Value = 0 end
			if IdlePE and IdlePE.Parent then IdlePE.Rate = 0 IdlePE:Clear() end
			if IdleGlints and IdleGlints.Parent then IdleGlints.Rate = 0 IdleGlints:Clear() end
			if IdleBloom and IdleBloom.Parent then IdleBloom.Intensity = 0 end
			for _, part in ipairs(idleParts) do if part.Parent then part.Transparency = 1 end end
			for _, beam in ipairs(idleLinks) do if beam.Parent then beam.Enabled = false end end
		end
		idleShaderSuppressed = suppressed
		CosmeticObjects.IdleShaderSuppressed = suppressed
		lastInputColor, lastIdlePreset = State.IdleParticleColor, State.ActivePreset
		lastAutoMode, lastHideMode = State.IdleAutoShaderColor, State.IdleHideOnBrightShaders
		idleStyleAccum = 0
	end
	TempoEffects.SyncIdleRuneStyle = CosmeticObjects.ApplyIdleMagicColor

	local function layoutIdleGeometry()
		local phase = idleRandom:NextNumber(0, math.pi * 2)
		for i, node in ipairs(idleGeometry) do
			local band = i <= 12 and 0 or (i <= 48 and 1 or 2)
			local startIndex = band == 0 and 1 or (band == 1 and 13 or 49)
			local pairCount = band == 0 and 6 or (band == 1 and 18 or 24)
			local pairIndex = math.floor((i - startIndex) / 2)
			local paired = (i - startIndex) % 2 == 1
			local angle = pairIndex * math.pi / pairCount + phase + band * 0.31
			if paired then
				-- Противоположные стороны имеют одинаковые высоту, радиус и фазу движения.
				local partner = idleGeometry[i - 1]
				node.Offset = Vector3.new(-partner.Offset.X, partner.Offset.Y, -partner.Offset.Z)
				node.MotionPhase, node.RevealDelay = partner.MotionPhase, partner.RevealDelay
				angle = partner.BaseAngles.Y + math.pi
			else
				local minRadius = band == 0 and 22 or (band == 1 and 28 or 35)
				local maxRadius = band == 0 and 26 or (band == 1 and 33 or 40)
				local radius = idleRandom:NextNumber(minRadius, maxRadius)
				angle += idleRandom:NextNumber(-0.035, 0.035)
				local height = 3 + (((pairIndex * 5) % pairCount) + 0.5) / pairCount * 9
				node.Offset = Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius)
				node.RevealDelay = band * 0.14 + idleRandom:NextNumber(0, 0.1)
			end
			node.MotionSign = paired and -1 or 1
			node.BaseAngles = Vector3.new(idleRandom:NextNumber(-0.12, 0.12), angle,
				idleRandom:NextNumber(-0.14, 0.14))
			node.Angles = node.BaseAngles
		end
		if idleGeometry[1] and hostHRP then
			local look = hostHRP.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			local forward = flat.Magnitude > 0.001 and flat * (1 / flat.Magnitude) or Vector3.new(0, 0, -1)
			local right = Vector3.new(-forward.Z, 0, forward.X)
			local hero, partner = idleGeometry[1], idleGeometry[2]
			hero.Offset = forward * 22 + right * 5 + Vector3.new(0, 5, 0)
			hero.BaseAngles = Vector3.new(0, math.atan2(forward.X, forward.Z), 0.06)
			hero.Angles, hero.RevealDelay = hero.BaseAngles, 0
			partner.Offset = Vector3.new(-hero.Offset.X, hero.Offset.Y, -hero.Offset.Z)
			partner.BaseAngles = Vector3.new(0, hero.BaseAngles.Y + math.pi, -0.06)
			partner.Angles, partner.RevealDelay = partner.BaseAngles, 0
		end
	end

	local function tweenIdleBlend(target, seconds)
		cancelIdleTweens()
		local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local tween = TweenService:Create(IdleBlend, info, { Value = target })
		table.insert(idleTweens, tween)
		tween:Play()
	end

	local function beginIdleReveal(origin)
		idleOrigin, idleTargetOrigin, idlePendingOrigin = origin, origin, nil
		-- Стабильная раскладка сохраняет короткие связи и не перемешивает знаки.
		if IdleCloud and IdleCloud.Parent then
			IdleCloud.CFrame = CFrame.new(origin + Vector3.new(0, 7, 0))
		end
		-- Без резкого Emit: искры набирают плотность вместе с плавным появлением рун.
		forceIdleRender = true
		tweenIdleBlend(1, 2.4)
	end

	local function setIdleStormActive(active)
		if idleActive == active or not IdleBlend then return end
		idleActive = active
		forceIdleRender = true
		if active then
			local origin = hostHRP and hostHRP.Position or Vector3.zero
			if idleOrigin and IdleBlend.Value > 0.015 then
				if (origin - idleOrigin).Magnitude > 6 then
					-- Не телепортируем видимые знаки к новому месту простоя.
					idlePendingOrigin, idleTargetOrigin = origin, nil
					tweenIdleBlend(0, 1.6)
				else
					-- При близком повторном простое сохраняем раскладку и фазу движения.
					idleTargetOrigin, idlePendingOrigin = origin, nil
					tweenIdleBlend(1, 2.4)
				end
			else
				beginIdleReveal(origin)
			end
		else
			idlePendingOrigin, idleTargetOrigin = nil, nil
			local seconds = math.clamp(tonumber(State.IdleRuneFadeTime) or 12, 8, 30)
			tweenIdleBlend(0, seconds)
		end
	end

	local function stepIdleStorm(active, dt)
		idleStyleAccum += dt or 0
		if idleStyleAccum >= 0.25 or lastInputColor ~= State.IdleParticleColor
			or lastIdlePreset ~= State.ActivePreset or lastAutoMode ~= State.IdleAutoShaderColor
			or lastHideMode ~= State.IdleHideOnBrightShaders then
			CosmeticObjects.ApplyIdleMagicColor()
		end
		setIdleStormActive(active and not idleShaderSuppressed)
		if idlePendingOrigin and idleActive and IdleBlend and IdleBlend.Value <= 0.001 then
			beginIdleReveal(idlePendingOrigin)
		end
		if idleActive and idleTargetOrigin and idleOrigin then
			idleOrigin += (idleTargetOrigin - idleOrigin) * (1 - math.exp(-(dt or 0) * 1.6))
			if IdleCloud and IdleCloud.Parent then
				IdleCloud.CFrame = CFrame.new(idleOrigin + Vector3.new(0, 7, 0))
			end
		end
		local alpha = IdleBlend and IdleBlend.Value or 0
		if IdlePE and IdlePE.Parent then IdlePE.Rate = IDLE_RATE * alpha end
		if IdleGlints and IdleGlints.Parent then IdleGlints.Rate = 24 * alpha end
		if IdleBloom and IdleBloom.Parent then IdleBloom.Intensity = 0.48 * alpha end
		if not idleOrigin or alpha <= 0 then
			-- Финальный кадр обязательно скрывает геометрию, даже при низком FPS.
			if idleVisible then
				for _, part in ipairs(idleParts) do if part.Parent then part.Transparency = 1 end end
				for _, beam in ipairs(idleLinks) do if beam.Parent then beam.Enabled = false end end
			end
			forceIdleRender, idleStepAccum, idleVisible = false, 0, false
			return
		end
		idleVisible = true
		idleClock += dt or 0
		idleStepAccum += dt or 0
		if idleStepAccum + 0.000001 < IDLE_STEP and not forceIdleRender then return end
		idleStepAccum, forceIdleRender = idleStepAccum % IDLE_STEP, false
		if idleStepAccum > IDLE_STEP - 0.000001 then idleStepAccum = 0 end
		local camera = Workspace.CurrentCamera
		local cameraPosition = camera and camera.CFrame.Position
		local index = 0
		for i, node in ipairs(idleRenderNodes) do
			local phase = node.MotionPhase
			local wave = math.clamp((alpha - node.RevealDelay) / (1 - node.RevealDelay), 0, 1)
			local visibility = wave * wave * (3 - 2 * wave)
			local breath = math.sin(idleClock * 0.24 + phase)
			local drift = Vector3.new(math.sin(idleClock * 0.16 + phase) * 0.3 * node.MotionWeight * node.MotionSign,
				math.sin(idleClock * 0.3 + phase) * 0.55 * node.MotionWeight - (1 - visibility) * 0.7,
				math.cos(idleClock * 0.13 + phase) * 0.3 * node.MotionWeight * node.MotionSign)
			local position = idleOrigin + node.Offset * (1 + breath * 0.012) + drift
			node.Angles = node.BaseAngles + Vector3.new(math.sin(idleClock * 0.21 + phase) * 0.06,
				math.sin(idleClock * 0.12 + phase) * 0.14, math.cos(idleClock * 0.17 + phase) * 0.045) * node.MotionWeight
			if cameraPosition then
				-- Знаки у самой камеры мягко растворяются, а не закрывают экран.
				local clearance = math.clamp(((position - cameraPosition).Magnitude - (3.5 + node.CameraRadius)) / 4, 0, 1)
				visibility *= clearance * clearance * (3 - 2 * clearance)
			end
			node.RenderPosition, node.RenderAlpha = position, visibility
			local glow = 0.97 + 0.03 * math.sin(idleClock * 0.6 + phase)
			local runeCF = CFrame.new(position) * CFrame.Angles(node.Angles.X, node.Angles.Y, node.Angles.Z)
			for _, stroke in ipairs(node.Strokes) do
				local part = stroke.Part
				if part.Parent then
					index += 1
					idleFrames[index] = runeCF * stroke.LocalCFrame
					part.Transparency = 1 - visibility * node.Brightness * glow
				end
			end
		end
		-- Один пакет вместо сотен отдельных сигналов CFrame на каждом кадре.
		Workspace:BulkMoveTo(idleParts, idleFrames, Enum.BulkMoveMode.FireCFrameChanged)
		for i, beam in ipairs(idleLinks) do
			local link = idleLinkNodes[i]
			if beam.Parent then
				-- Связь не остаётся в воздухе, если один из знаков ещё скрыт или близок к камере.
				local visibility = math.min(link.Source.RenderAlpha or 0, link.Target.RenderAlpha or 0)
				local level = math.floor(visibility * visibility * link.Weight * 32 + 0.5)
				beam.Enabled = level > 0
				if link.Level ~= level then
					beam.Transparency = idleLinkProfiles[level + 1]
					link.Level = level
				end
			end
		end
	end

	CosmeticObjects.SetIdleAuraActive = function(active)
		if not active then State.IdleTime = 0 setIdleStormActive(false) end
	end

	local function idleMagicValid(hrp)
		if hostHRP ~= hrp or not IdleFolder or IdleFolder.Parent ~= Workspace
			or not IdleCloud or IdleCloud.Parent ~= IdleFolder
			or not IdlePE or IdlePE.Parent ~= IdleCloud
			or not IdleGlints or IdleGlints.Parent ~= IdleCloud
			or not IdleBlend or IdleBlend.Parent ~= IdleFolder
			or not IdleBloom or IdleBloom.Parent ~= Lighting or #idleGeometry ~= IDLE_POOL_SIZE
			or #idleCanopy ~= 24 or #idleRenderNodes ~= IDLE_POOL_SIZE + 24 then return false end
		for _, part in ipairs(idleParts) do if part.Parent ~= IdleFolder then return false end end
		return true
	end

	local function removeLegacyIdle(char)
		local function isLegacyIdle(obj)
			return string.find(obj.Name, "^TempoIdle") ~= nil
				or string.find(obj.Name, "^_?Tempo_Idle") ~= nil
				or string.find(obj.Name, "^_?Endoris_Idle") ~= nil
		end
		for _, obj in ipairs(char:GetDescendants()) do if isLegacyIdle(obj) then safeDestroy(obj) end end
		for _, obj in ipairs(Workspace:GetChildren()) do if isLegacyIdle(obj) then safeDestroy(obj) end end
	end

	local function createIdleMagic(char)
		local generation = idleGeneration
		local hrp = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 10)
		if not hrp or LocalPlayer.Character ~= char or generation ~= idleGeneration
			or not State.IdleVFXEnabled or idleMagicValid(hrp) then return end
		local isNewCharacter = hostHRP ~= hrp
		clearIdleMagic()
		if isNewCharacter then State.IdleTime = 0 end
		removeLegacyIdle(char)
		hostHRP, hostCharacter = hrp, char
		local folder = Instance.new("Folder")
		folder.Name = "_Tempo_IdleRunes"
		folder.Parent = Workspace
		IdleFolder = trackInst(folder)
		CosmeticObjects.IdleFolder = folder
		local function makeIdlePart(name, size)
			local part = Instance.new("Part")
			part.Name = name
			part.Anchored = true
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			part.CastShadow, part.Massless = false, true
			part.Material = Enum.Material.Neon
			part.Color = State.IdleParticleColor
			part.Transparency = 1
			part.Size = size
			part.CFrame = CFrame.new(hrp.Position)
			part.Parent = folder
			Debris:AddItem(part, IDLE_VFX_TTL)
			return part
		end
		IdleBlend = Instance.new("NumberValue")
		IdleBlend.Name, IdleBlend.Value, IdleBlend.Parent = "TempoIdleBlend", 0, folder
		IdleBloom = Instance.new("BloomEffect")
		IdleBloom.Name = "_Tempo_IdleRuneBloom"
		IdleBloom.Intensity, IdleBloom.Size, IdleBloom.Threshold = 0, 40, 1.1
		IdleBloom.Parent = Lighting -- Только Bloom; ни PointLight, ни изменение Ambient.
		trackInst(IdleBloom)
		IdleCloud = makeIdlePart("TempoIdleCloud", Vector3.new(84, 26, 84))
		CosmeticObjects.IdleCloud = IdleCloud
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "TempoIdleSparks"
		pe.Shape, pe.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Enabled, pe.Rate = true, 0
		pe.Lifetime, pe.Speed = NumberRange.new(2, 5), NumberRange.new(0, 0.25)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.2, 0.38), NumberSequenceKeypoint.new(1, 0) })
		-- Искры мягко загораются и гаснут в течение жизни, без внезапных точек.
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1) })
		pe.Acceleration = Vector3.new(0, 0.12, 0)
		pe.LightEmission, pe.LightInfluence = 1, 0
		pe.LockedToPart, pe.VelocityInheritance = false, 0
		pe.Color, pe.Parent = ColorSequence.new(State.IdleParticleColor), IdleCloud
		IdlePE = pe
		local glints = Instance.new("ParticleEmitter")
		glints.Name = "TempoIdleStarGlints"
		glints.Shape, glints.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		glints.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		glints.Enabled, glints.Rate = true, 0
		glints.Lifetime, glints.Speed = NumberRange.new(1.8, 3.6), NumberRange.new(0.02, 0.12)
		glints.SpreadAngle = Vector2.new(180, 180)
		glints.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.18, 0.72), NumberSequenceKeypoint.new(0.45, 0.4),
			NumberSequenceKeypoint.new(1, 0) })
		glints.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.12), NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1) })
		glints.LightEmission, glints.LightInfluence = 1, 0
		glints.LockedToPart, glints.VelocityInheritance = false, 0
		glints.Color, glints.Parent = ColorSequence.new(State.IdleParticleColor), IdleCloud
		IdleGlints = glints
		CosmeticObjects.IdleEmitter, CosmeticObjects.IdleSparkEmitter = pe, glints
		CosmeticObjects.IdleEmitters = { pe, glints }
		for i = 1, IDLE_POOL_SIZE do
			local glyphIndex = (i - 1) % #IDLE_GLYPHS + 1
			local glyph = IDLE_GLYPHS[glyphIndex]
			local scale = i == 1 and 4.6 or (i <= 12 and idleRandom:NextNumber(2, 3.2)
				or (i <= 48 and idleRandom:NextNumber(1.05, 1.65) or idleRandom:NextNumber(0.7, 1.2)))
			local brightness = i == 1 and 1 or (i <= 12 and idleRandom:NextNumber(0.92, 1)
				or (i <= 48 and idleRandom:NextNumber(0.82, 0.94) or idleRandom:NextNumber(0.7, 0.84)))
			local thickness = math.clamp(scale * 0.105, 0.075, 0.3)
			local node = { Strokes = {}, Offset = Vector3.zero, Angles = Vector3.zero,
				MotionPhase = idleRandom:NextNumber(0, math.pi * 2),
				Brightness = brightness, CameraRadius = scale * 0.8,
				MotionWeight = i <= 12 and 0.65 or (i <= 48 and 0.85 or 1) }
			local function addStroke(a, b)
				local direction = b - a
				local length = direction.Magnitude
				local part = makeIdlePart("TempoIdleRune" .. i .. "Stroke" .. (#node.Strokes + 1),
					Vector3.new(thickness, thickness * 1.65, length + thickness * 0.5))
				local up = math.abs(direction.Y) / length > 0.95
					and Vector3.new(0, 0, 1) or Vector3.new(0, 1, 0)
				local localCF = CFrame.lookAt((a + b) * 0.5, b, up)
				table.insert(node.Strokes, { Part = part, LocalCFrame = localCF })
				table.insert(idleParts, part)
			end
			if glyphIndex == 2 or glyphIndex == 12 then
				-- Настоящие пространственные фигуры: октаэдр-ромб и тетраэдр, не плоские контуры.
				local vertices, edges
				if glyphIndex == 2 then
					vertices = { {0,0.65,0}, {0,-0.65,0}, {0.45,0,0}, {0,0,0.45}, {-0.45,0,0}, {0,0,-0.45} }
					edges = { {1,3}, {1,4}, {1,5}, {1,6}, {2,3}, {2,4}, {2,5}, {2,6}, {3,4}, {4,5}, {5,6}, {6,3} }
				else
					vertices = { {0,0.65,0}, {-0.5,-0.5,0.35}, {0.5,-0.5,0.35}, {0,-0.5,-0.5} }
					edges = { {1,2}, {1,3}, {1,4}, {2,3}, {3,4}, {4,2} }
				end
				for _, edge in ipairs(edges) do
					local a, b = vertices[edge[1]], vertices[edge[2]]
					addStroke(Vector3.new(a[1], a[2], a[3]) * scale, Vector3.new(b[1], b[2], b[3]) * scale)
				end
				node.Spatial = true
			else
				local depth = i <= 12 and scale * 0.22 or 0
				for _, edge in ipairs(glyph) do
					addStroke(Vector3.new(edge[1] * scale, edge[2] * scale, depth),
						Vector3.new(edge[3] * scale, edge[4] * scale, depth))
					if depth > 0 then
						addStroke(Vector3.new(edge[1] * scale, edge[2] * scale, -depth),
							Vector3.new(edge[3] * scale, edge[4] * scale, -depth))
					end
				end
				if depth > 0 then
					local first, last = glyph[1], glyph[#glyph]
					addStroke(Vector3.new(first[1] * scale, first[2] * scale, -depth),
						Vector3.new(first[1] * scale, first[2] * scale, depth))
					addStroke(Vector3.new(last[3] * scale, last[4] * scale, -depth),
						Vector3.new(last[3] * scale, last[4] * scale, depth))
					node.Spatial = true
				end
			end
			idleGeometry[i] = node
			idleRenderNodes[i] = node
		end
		layoutIdleGeometry()
		-- Ровная верхняя сеть: небольшая симметричная волна без перекоса на одну сторону.
		local canopyPhase = idleRandom:NextNumber(0, math.pi * 2)
		for i = 1, 24 do
			local inner = i > 12
			local angle = ((i - 1) % 12) * math.pi / 6 + canopyPhase + (inner and 0.17 or 0)
			local radius = (inner and 27.5 or 38.5) + math.sin(angle * 2 + 0.2) * 1.5
			local height = (inner and 17 or 16) + math.cos(angle * 2 + canopyPhase) * 0.6
			local pairPhase = ((i - 1) % 6) * math.pi / 6 + canopyPhase + (inner and 0.17 or 0)
			local part = makeIdlePart("TempoIdleConstellation" .. i, Vector3.new(0.16, 0.16, 0.16))
			part.Shape = Enum.PartType.Ball
			local node = { Offset = Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius),
				BaseAngles = Vector3.zero, MotionPhase = pairPhase, MotionWeight = 0.5,
				MotionSign = ((i - 1) % 12) < 6 and 1 or -1,
				RevealDelay = 0.22 + (((i - 1) % 6) % 3) * 0.035, CameraRadius = 0.15, Brightness = 1,
				Strokes = { { Part = part, LocalCFrame = CFrame.new(Vector3.zero) } } }
			idleCanopy[i] = node
			table.insert(idleRenderNodes, node)
			table.insert(idleParts, part)
		end
		-- 33 готовых градиента: никаких новых NumberSequence в цикле анимации связей.
		if #idleLinkProfiles == 0 then
			for level = 0, 32 do
				local transparency = 1 - level / 32 * 0.3
				idleLinkProfiles[level + 1] = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.2, transparency), NumberSequenceKeypoint.new(0.8, transparency),
					NumberSequenceKeypoint.new(1, 1) })
			end
		end
		local function addIdleLink(sourceNode, targetNode, canopy)
			local a, b = sourceNode.Strokes[1].Part, targetNode.Strokes[1].Part
			local att0, att1 = Instance.new("Attachment"), Instance.new("Attachment")
			att0.Parent, att1.Parent = a, b
			local beam = Instance.new("Beam")
			beam.Name = canopy and "TempoIdleConstellationLink" or "TempoIdleRuneLink"
			beam.Attachment0, beam.Attachment1 = att0, att1
			beam.Width0, beam.Width1 = canopy and 0.025 or 0.014, canopy and 0.025 or 0.014
			beam.Segments = 4 -- Достаточно вершин для градиента прозрачности.
			beam.CurveSize0, beam.CurveSize1 = 0, 0 -- Прямые рёбра, не дуги.
			beam.LightEmission, beam.LightInfluence, beam.FaceCamera = 1, 0, true
			beam.Color, beam.Transparency = ColorSequence.new(State.IdleParticleColor), idleLinkProfiles[1]
			beam.Enabled, beam.Parent = false, folder
			table.insert(idleLinks, beam)
			table.insert(idleLinkNodes, { Source = sourceNode, Target = targetNode,
				Weight = canopy and 0.9 or math.min(sourceNode.Brightness, targetNode.Brightness) * 0.55 })
		end
		for i = 1, 12 do
			local sourceIndex = (i * 7) % IDLE_POOL_SIZE + 1
			local sourceNode = idleGeometry[sourceIndex]
			local targetNode, bestDistance = nil, math.huge
			for j, candidate in ipairs(idleGeometry) do
				local distance = (sourceNode.Offset - candidate.Offset).Magnitude
				if j ~= sourceIndex and distance < bestDistance then
					targetNode, bestDistance = candidate, distance
				end
			end
			addIdleLink(sourceNode, targetNode, false)
		end
		for i = 1, 12 do
			local nextIndex = i % 12 + 1
			addIdleLink(idleCanopy[i], idleCanopy[nextIndex], true)
			addIdleLink(idleCanopy[i + 12], idleCanopy[nextIndex + 12], true)
			addIdleLink(idleCanopy[i], idleCanopy[i + 12], true)
		end
		CosmeticObjects.ApplyIdleMagicColor()
	end

	trackConn(LocalPlayer.CharacterAdded:Connect(function(char)
		State.IdleTime = 0
		createIdleMagic(char)
	end))
	trackConn(LocalPlayer.CharacterRemoving:Connect(function(char)
		if hostCharacter == char then State.IdleTime = 0 clearIdleMagic() end
	end))
	if LocalPlayer.Character then task.spawn(createIdleMagic, LocalPlayer.Character) end

	-- Основной цикл RunService.Heartbeat
	trackConn(RunService.Heartbeat:Connect(function(dt)
		local now = tick()

		-- 0A) Ветер от задней грани удерживаемой доски при скорости > 40
		if ActiveGrabFX and ActiveGrabFX.StepBoardAerodynamics then
			pcall(ActiveGrabFX.StepBoardAerodynamics, dt, now)
		end

		-- 0B) Свист ветра при полете (Wind Sound)
		if ActiveGrabFX and ActiveGrabFX.StepWindSound then
			pcall(ActiveGrabFX.StepWindSound, dt)
		end

		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChild("Humanoid")

		local isSeatedOrFlying = (hum ~= nil and hum.Sit == true)
			or (hrp ~= nil and hrp.AssemblyLinearVelocity.Magnitude > 30)

		-- Восстанавливаем только удалённый контейнер, не пересоздаём погоду каждый кадр.
		if State.WeatherEnabled and (not WeatherBox or not WeatherBox.Parent
			or not WeatherEmitter or WeatherEmitter.Parent ~= WeatherBox) then
			syncWeatherEngine()
		end
		if WeatherBox and WeatherBox.Parent and hrp then
			local height = WeatherBox:GetAttribute("FollowHeight") or 80
			WeatherBox.CFrame = CFrame.new(hrp.Position + Vector3.new(0, height, 0))
		end

		-- Пересоздаём Idle только после респавна/удаления, не при каждом переходе.
		if State.IdleVFXEnabled and hrp and hum and hum.Health > 0 and not idleMagicValid(hrp) then
			createIdleMagic(char)
		end

		local canIdle = false
		if hrp and hum and hum.Health > 0 then
			local humanoidState = hum:GetState()
			local isRagdolled = humanoidState == Enum.HumanoidStateType.Physics
				or humanoidState == Enum.HumanoidStateType.FallingDown
				or humanoidState == Enum.HumanoidStateType.Ragdoll
			local horizontalSpeed = (hrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
			canIdle = not hum.Sit and not isRagdolled and hum.FloorMaterial ~= Enum.Material.Air
				and horizontalSpeed < 3 and hum.MoveDirection.Magnitude < 0.05
		end

		if canIdle and State.IdleVFXEnabled then
			State.IdleTime += dt
		else
			State.IdleTime = 0
		end

		-- Переходы запускают Tween один раз; геометрия вращается и во время затухания.
		stepIdleStorm(canIdle and State.IdleVFXEnabled and State.IdleTime >= 5, dt)

		-- 0D) Следы от шагов (Elemental Footsteps)
		if CosmeticObjects.StepIdleAndFootstepVFX then
			pcall(CosmeticObjects.StepIdleAndFootstepVFX, dt)
		end

		-- Окружение и время обновляются даже при полёте/сидении.
		-- 1) Следование LowCloudBox за камерой
		if LowCloudBox and LowCloudBox.Parent and Workspace.CurrentCamera then
			local camPos = Workspace.CurrentCamera.CFrame.Position
			LowCloudBox.CFrame = CFrame.new(camPos.X, State.LowCloudsHeight, camPos.Z)
			LowCloudRateSyncAccum += dt
			if LowCloudRateSyncAccum >= 0.5 then
				LowCloudRateSyncAccum = 0
				syncLowCloudsLayer()
			end
		end

		-- 1B) Следование бокса парящих частиц (Ambient Particles) за камерой / игроком
		if State.AmbientParticlesEnabled then
			local ambBox = CosmeticObjects and CosmeticObjects.AmbientBox
			if (not ambBox or not ambBox.Parent) and not isSeatedOrFlying then
				ambBox = SpawnAmbientParticles(true)
			end
			if ambBox and ambBox.Parent then
				local cam = Workspace.CurrentCamera
				local cChar = LocalPlayer.Character
				local cHrp = cChar and cChar:FindFirstChild("HumanoidRootPart")
				local anchorPos = (cam and cam.CFrame.Position) or (cHrp and cHrp.Position)
				if anchorPos then
					ambBox.CFrame = CFrame.new(anchorPos + Vector3.new(0, 6, 0))
				end
			end
		end

		-- 2) Авто-смена сезонов (AutoSeasonCycle)
		if State.AutoSeasonCycle then
			SeasonTimerAccum += dt
			if SeasonTimerAccum >= 75 then
				SeasonTimerAccum = 0
				local nextIdx = 1
				for i, name in ipairs(SEASON_ORDER) do
					if name == State.CurrentSeason then
						nextIdx = (i % #SEASON_ORDER) + 1
						break
					end
				end
				State.CurrentSeason = SEASON_ORDER[nextIdx]
				applySeasonMapPaint(State.CurrentSeason)
				syncSeasonAutoWeather()
				pushLiveUIValue("CurrentSeason", State.CurrentSeason)
			end
		end

		-- 3) 24h Real-Time Cycle + RainDarkness интерполяция
		local activeProf = State.WeatherEnabled and WEATHER_PROFILES[State.WeatherType] or nil
		local targetRainDim = (activeProf and activeProf.IsRain) and math.clamp(State.RainDarkness, 0, 0.75) or 0
		CurrentRainDim = lerpNum(CurrentRainDim, targetRainDim, math.clamp(dt * 2.5, 0, 1))

		if State.TimeCycleEnabled and not State.Fullbright then
			if State.ActivePreset ~= "Стандарт (Сброс)" and State.ActivePreset ~= "24h Live Cycle" then
				State.ActivePreset = "24h Live Cycle"
			end
			local cycleSeconds = math.max(0.5, State.TimeCycleLength) * 60
			State.ClockTime = (State.ClockTime + dt * (24 / cycleSeconds)) % 24
			Lighting.ClockTime = State.ClockTime

			local sampled = sampleTimeCycleLighting(State.ClockTime)
			local finalBrightness = math.max(0.25, sampled.Brightness * (1 - CurrentRainDim * 0.55))
			local finalExposure = -CurrentRainDim * 0.45

			State.Brightness = finalBrightness
			State.Exposure = finalExposure
			State.Ambient = sampled.Ambient
			State.OutdoorAmbient = sampled.OutdoorAmbient
			State.ColorShiftTop = sampled.ColorShift_Top

			Lighting.Brightness = finalBrightness
			Lighting.ExposureCompensation = finalExposure
			Lighting.Ambient = sampled.Ambient
			Lighting.OutdoorAmbient = sampled.OutdoorAmbient
			Lighting.ColorShift_Top = sampled.ColorShift_Top
			Lighting.ColorShift_Bottom = sampled.ColorShift_Bottom

		elseif CurrentRainDim > 0.004 and not State.Fullbright then
			local baseBright = (State.CustomLighting or State.ActivePreset ~= "Стандарт (Сброс)") and State.Brightness or OriginalLighting.Brightness
			local baseExp = (State.CustomLighting or State.ActivePreset ~= "Стандарт (Сброс)") and State.Exposure or OriginalLighting.ExposureCompensation
			Lighting.Brightness = math.max(0.2, baseBright * (1 - CurrentRainDim * 0.5))
			Lighting.ExposureCompensation = baseExp - CurrentRainDim * 0.4
		end

		-- 4) Live UI Sync для WindUI (4 раза в секунду)
		if (State.TimeCycleEnabled or State.TimeCycle or CurrentRainDim > 0.01) and (now - LastLiveUISyncAt >= 0.25) then
			LastLiveUISyncAt = now
			pushLiveUIValue("ClockTime", math.floor(Lighting.ClockTime * 10 + 0.5) / 10)
			pushLiveUIValue("Brightness", math.floor(Lighting.Brightness * 10 + 0.5) / 10)
			pushLiveUIValue("Exposure", math.floor(Lighting.ExposureCompensation * 20 + 0.5) / 20)
		end

		-- 5) Шлейф призраков (Ghost Trail), Теги игроков (Nametags) и Подсветка Паллетов
		-- Сохраняем ограничение тяжёлых эффектов, но не останавливаем весь Heartbeat.
		if not isSeatedOrFlying then
			stepGhostTrail(dt, now)
			stepPlayerAndPCLDVisuals(now)
			stepPalletGlowVisuals(dt, now)
		end
	end))
end)()

-- Эффект приближения к яме / бездне (Void Proximity Effect) и цикл RenderStepped
local clearVoidProximityEffect
do
	local CachedHolePos = nil
	local LastHoleResolveAt = 0
	local VoidColorCorrection = nil
	local VoidBlurEffect = nil

	clearVoidProximityEffect = function()
		if VoidColorCorrection then
			safeDestroy(VoidColorCorrection)
			VoidColorCorrection = nil
		end
		if VoidBlurEffect then
			safeDestroy(VoidBlurEffect)
			VoidBlurEffect = nil
		end
	end

	local function getHolePosition()
		local now = tick()
		if CachedHolePos and (now - LastHoleResolveAt < 2.0) then
			return CachedHolePos
		end
		LastHoleResolveAt = now

		local mapFolder = Workspace:FindFirstChild("Map")
		local hole = mapFolder and mapFolder:FindFirstChild("Hole")
		if hole then
			if hole:IsA("BasePart") then
				CachedHolePos = hole.Position
				return CachedHolePos
			end
			local part = hole:FindFirstChildWhichIsA("BasePart")
			if not part then
				for _, desc in ipairs(hole:GetDescendants()) do
					if desc:IsA("BasePart") then
						part = desc
						break
					end
				end
			end
			if part then
				CachedHolePos = part.Position
				return CachedHolePos
			end
		end

		CachedHolePos = Vector3.new(0, -100, 0)
		return CachedHolePos
	end

	local function stepVoidProximityEffect(dt, cam)
		if not State.VoidEffectEnabled or not cam then
			if VoidColorCorrection then
				VoidColorCorrection.Enabled = false
				VoidColorCorrection.Saturation = 0
				VoidColorCorrection.TintColor = Color3.new(1, 1, 1)
			end
			if VoidBlurEffect then
				VoidBlurEffect.Enabled = false
				VoidBlurEffect.Size = 0
			end
			return
		end

		local holePos = getHolePosition()
		local dist = (cam.CFrame.Position - holePos).Magnitude
		local rate = math.clamp(dt * 6, 0, 1)

		if dist < 150 then
			if not VoidColorCorrection or not VoidColorCorrection.Parent then
				local cc = Instance.new("ColorCorrectionEffect")
				cc.Name = "_Tempo_VoidCC"
				cc.Saturation = 0
				cc.TintColor = Color3.new(1, 1, 1)
				cc.Parent = Lighting
				VoidColorCorrection = trackInst(cc)
			end
			VoidColorCorrection.Enabled = true

			local alpha = math.clamp(1 - (dist / 150), 0, 1)
			local targetSat = 0.55 * alpha
			local targetTint = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(185, 105, 255), alpha)
			VoidColorCorrection.Saturation = math.lerp(VoidColorCorrection.Saturation, targetSat, rate)
			VoidColorCorrection.TintColor = VoidColorCorrection.TintColor:Lerp(targetTint, rate)

			if dist < 50 then
				if not VoidBlurEffect or not VoidBlurEffect.Parent then
					local bl = Instance.new("BlurEffect")
					bl.Name = "_Tempo_VoidBlur"
					bl.Size = 0
					bl.Parent = Lighting
					VoidBlurEffect = trackInst(bl)
				end
				VoidBlurEffect.Enabled = true
				VoidBlurEffect.Size = math.lerp(VoidBlurEffect.Size, 5, rate)
			elseif VoidBlurEffect and VoidBlurEffect.Enabled then
				VoidBlurEffect.Size = math.lerp(VoidBlurEffect.Size, 0, rate)
				if VoidBlurEffect.Size < 0.08 then
					VoidBlurEffect.Size = 0
					VoidBlurEffect.Enabled = false
				end
			end
		else
			if VoidColorCorrection and VoidColorCorrection.Enabled then
				VoidColorCorrection.Saturation = math.lerp(VoidColorCorrection.Saturation, 0, rate)
				VoidColorCorrection.TintColor = VoidColorCorrection.TintColor:Lerp(Color3.new(1, 1, 1), rate)
				if VoidColorCorrection.Saturation < 0.01 then
					VoidColorCorrection.Saturation = 0
					VoidColorCorrection.TintColor = Color3.new(1, 1, 1)
					VoidColorCorrection.Enabled = false
				end
			end
			if VoidBlurEffect and VoidBlurEffect.Enabled then
				VoidBlurEffect.Size = math.lerp(VoidBlurEffect.Size, 0, rate)
				if VoidBlurEffect.Size < 0.08 then
					VoidBlurEffect.Size = 0
					VoidBlurEffect.Enabled = false
				end
			end
		end
	end

	local LastCameraLook = nil
	local FPSCounter = 60
	local FPSAccum = 0
	local FPSFrames = 0
	local LastHUDUpdate = 0
	local NextLightningAt = 0
	local LastFootstepAt = 0

local function isZoomKeyHeld()
	if not State.OptifineZoomEnabled then
		return false
	end
	if UserInputService.GetFocusedTextBox then
		local okTxt, focused = pcall(function()
			return UserInputService:GetFocusedTextBox()
		end)
		if okTxt and focused ~= nil then
			return false
		end
	end
	if UserInputService.IsKeyDown then
		local okKey, down = pcall(function()
			return UserInputService:IsKeyDown(State.ZoomKey)
		end)
		if okKey then
			return down == true
		end
	end
	return IsOptifineZooming
end

-- Один обработчик FOV: Optifine всегда приоритетнее прибавки от скорости.
local function stepOptifineAndCameraFOV(cam, dt, currentSpeed)
	if not cam then
		return
	end

	local zoomingNow = isZoomKeyHeld()
	local baseFOV = State.CustomFOV and State.FOVValue or OriginalCamera.FieldOfView
	local desiredFOV = baseFOV

	if zoomingNow then
		desiredFOV = math.clamp(State.OptifineZoomFOV or 30, 10, 60)
	else
		if SavedZoomMinDist ~= nil then
			restoreLockedCameraZoomDist()
		end
		if State.SpeedLinesActive and State.SpeedFOVEnabled and (currentSpeed or 0) > State.SpeedThreshold then
			desiredFOV = baseFOV + 12
		end
	end

	local alpha = State.FOVSmoothness and math.clamp(dt * (zoomingNow and 12 or 10), 0, 1) or 1
	cam.FieldOfView = math.lerp(cam.FieldOfView, desiredFOV, alpha)
	if math.abs(cam.FieldOfView - desiredFOV) <= 0.05 then
		cam.FieldOfView = desiredFOV
	end
	CurrentSmoothFOV = cam.FieldOfView
end

local function updateCameraAndVisuals(dt)
	local now = tick()
	local cam = Workspace.CurrentCamera
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChild("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local currentSpeed = 0
	if hrp then
		pcall(function()
			local vel = hrp.AssemblyLinearVelocity or hrp.Velocity or Vector3.zero
			currentSpeed = vel.Magnitude
		end)
	end

	local isSeatedOrFlying = (hum ~= nil and hum.Sit == true) or (currentSpeed > 30)

	-- Плавный Optifine Zoom (C + MouseWheel 10..60) и безопасное возвращение FOV
	if cam then
		stepOptifineAndCameraFOV(cam, dt, currentSpeed)
	end

	-- Анимация кастомного луча и потоков ветра Wind Streams (реагирует на полет > 40 без спавна новых частей)
	stepGrabVisuals(now)

	-- HUD, Speed Lines, камера и рагдолл-блюр должны работать и при полёте.
	-- Ниже ограничиваем только создание тяжёлых эффектов.

	-- 1) Следование LowCloudBox за камерой (резервный плавный апдейт на каждый кадр)
	if LowCloudBox and LowCloudBox.Parent and cam then
		local camPos = cam.CFrame.Position
		LowCloudBox.CFrame = CFrame.new(camPos.X, State.LowCloudsHeight, camPos.Z)
	end

	-- 2) Disable Ragdoll Blur и Void Proximity Effect
	stepRagdollBlurQoL()
	stepVoidProximityEffect(dt, cam)

	-- Счётчик FPS и обновление текста HUD (4 раза в секунду без нагрузки)
	FPSFrames += 1
	FPSAccum += dt
	if FPSAccum >= 0.35 then
		FPSCounter = math.clamp(math.floor(FPSFrames / FPSAccum + 0.5), 1, 999)
		FPSFrames = 0
		FPSAccum = 0
	end

	if State.HUDEnabled then
		local hudCol = State.HUDRainbow and Color3.fromHSV((now * 0.22) % 1, 0.85, 1) or State.HUDColor
		HUDStroke.Color = hudCol
		HUDAccentDot.BackgroundColor3 = hudCol

		if now - LastHUDUpdate >= 0.35 then
			LastHUDUpdate = now
			local pingMs = 0
			pcall(function()
				pingMs = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
			end)
			local clockStr = os.date("%H:%M")
			local gameTag = IsFTAP and "FTAP" or "Roblox"
			HUDLabel.Text = string.format(
				"Tempo Visuals  │  %s  │  %d FPS  │  %d ms  │  %s  │  %s",
				gameTag,
				FPSCounter,
				pingMs,
				clockStr,
				State.ActivePreset
			)
		end
	end

	-- Живой цикл времени суток (классический быстрый режим, если не включён 24h Real-Time)
	if State.TimeCycle and not State.TimeCycleEnabled and not State.Fullbright then
		State.ClockTime = (State.ClockTime + dt * State.TimeCycleSpeed) % 24
		Lighting.ClockTime = State.ClockTime
	end

	-- Живые 3D-Тучи: радуга, авто-цвет по времени суток и грозовые молнии
	if State.CloudsEnabled and not State.CloudsHideAll then
		local tr = Workspace:FindFirstChildOfClass("Terrain")
		local cl = tr and tr:FindFirstChildOfClass("Clouds")
		if cl then
			if State.CloudsRainbow then
				cl.Color = Color3.fromHSV((now * 0.16 * State.CloudsRainbowSpeed) % 1, 0.78, 1)
			elseif State.CloudsDynamicTint then
				local ct = Lighting.ClockTime
				local dynCol = Color3.fromRGB(250, 252, 255)
				if ct >= 5.2 and ct < 7.8 then
					dynCol = Color3.fromRGB(255, 165, 130)
				elseif ct >= 17.0 and ct < 19.6 then
					dynCol = Color3.fromRGB(255, 128, 108)
				elseif ct >= 19.6 or ct < 5.2 then
					dynCol = Color3.fromRGB(72, 88, 136)
				end
				cl.Color = cl.Color:Lerp(dynCol, 0.08)
			end
		end
	end

	if not isSeatedOrFlying and State.StormLightningEnabled and cam and now >= NextLightningAt then
		local interval = math.max(1.2, 14 - State.StormLightningRate * 1.15) + math.random() * 2.5
		NextLightningAt = now + interval
		spawnSkyLightningBolt(cam.CFrame.Position)
	end

	-- Неоновые 3D-круги при ходьбе (Footstep Ripples на объемном меше rbxassetid://3270017)
	if not isSeatedOrFlying and State.FootstepRipples and now - LastFootstepAt >= 0.28 and LocalPlayer.Character then
		local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local isRag = CosmeticObjects.IsCharacterRagdolled and CosmeticObjects.IsCharacterRagdolled(LocalPlayer.Character, hum)
		if hum and hrp and not isRag and hum.Sit == false and hum.MoveDirection and hum.MoveDirection.Magnitude > 0.1 and hum.FloorMaterial ~= Enum.Material.Air then
			LastFootstepAt = now
			local stepCol = State.CosmeticRainbow and Color3.fromHSV((now * 0.25) % 1, 0.85, 1) or State.CosmeticColor1
			local rip = Instance.new("Part")
			rip.Name = "_Tempo_FootstepRipple"
			rip.Anchored = true
			rip.CanCollide = false
			rip.CanTouch = false
			rip.CanQuery = false
			rip.Massless = true
			rip.CastShadow = false
			rip.Material = Enum.Material.Neon
			rip.Color = stepCol
			rip.Size = Vector3.new(1, 1, 1)
			rip.Transparency = 0.25
			rip.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.75, 0)) * CFrame.Angles(math.rad(90), 0, 0)
			rip.Parent = Workspace
			Debris:AddItem(rip, 0.5)
			ActiveGrabFX.ScheduleVFXCleanup(rip, 0.5)

			local ripMesh = Instance.new("SpecialMesh")
			ripMesh.MeshType = Enum.MeshType.FileMesh
			ripMesh.MeshId = "rbxassetid://3270017"
			ripMesh.Scale = Vector3.new(0.65, 0.65, 0.35)
			ripMesh.Parent = rip

			pcall(function()
				TweenService:Create(ripMesh, TweenInfo.new(0.36, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
					Scale = Vector3.new(4.2, 4.2, 0.15),
				}):Play()
				TweenService:Create(rip, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = Vector3.new(8.4, 0.3, 8.4),
					Transparency = 1,
				}):Play()
			end)
		end
	end

	-- Радужный океан
	if not isSeatedOrFlying and State.OceanCustom and State.OceanRainbow then
		updateOceanVisuals(Color3.fromHSV((now * 0.14) % 1, 0.78, 1))
	end

	-- 3) Камера: Speed Lines, MaxZoom, Motion Blur и Real First Person
	if cam then
		local speedLinesTriggered = State.SpeedLinesActive and (currentSpeed > State.SpeedThreshold)
		local slImage = SpeedLinesUI or createSpeedLinesUI()
		local lerpAlpha5 = math.clamp(dt * 5, 0, 1)

		if slImage then
			local targetTrans = speedLinesTriggered and 0.2 or 1
			slImage.ImageTransparency = math.lerp(slImage.ImageTransparency, targetTrans, lerpAlpha5)
			if not speedLinesTriggered and slImage.ImageTransparency > 0.995 then
				slImage.ImageTransparency = 1
			end
		end

		if State.UnlockZoom and SavedZoomMinDist == nil and LocalPlayer.CameraMaxZoomDistance ~= State.MaxZoom then
			LocalPlayer.CameraMaxZoomDistance = State.MaxZoom
		end

		-- Модификация Camera.CFrame в RenderStepped отключена для предотвращения смещения камеры на паллете

		if State.MotionBlurEnabled then
			local mb = ensureEffect("MotionBlur", "BlurEffect")
			mb.Enabled = true
			local look = cam.CFrame.LookVector
			if LastCameraLook then
				local deltaAngle = (look - LastCameraLook).Magnitude / math.max(dt, 0.004)
				local targetBlur = math.clamp(deltaAngle * State.MotionBlurStrength * 0.45, 0, 24)
				mb.Size = mb.Size + (targetBlur - mb.Size) * 0.28
			end
			LastCameraLook = look
		elseif TempoEffects.MotionBlur then
			TempoEffects.MotionBlur.Enabled = false
			LastCameraLook = nil
		end

		-- Real First Person (отображение рук от 1-го лица)
		if State.RealFirstPerson and char then
			local head = char:FindFirstChild("Head")
			if head and (cam.CFrame.Position - head.Position).Magnitude < 1.8 then
				for _, part in ipairs(char:GetChildren()) do
					if part:IsA("BasePart") and part.Name ~= "Head" and part.Name ~= "HumanoidRootPart" then
						part.LocalTransparencyModifier = State.RFPArmTrans
					end
				end
			end
		end
	end

	if not isSeatedOrFlying then
		stepCosmetics(now)
	end
	stepCrosshair(now, dt)
end

	trackConn(RunService.RenderStepped:Connect(updateCameraAndVisuals))
end

-- ============================================================================
-- 12B. МОДУЛЬ PALLET CUSTOMIZER GIF SUPPORT V2 (ВСТРОЕН ПЕРЕД ИНИЦИАЛИЗАЦИЕЙ WINDUI)
-- ============================================================================
;(function()
	local ContentProvider = cloneref(game:GetService("ContentProvider"))

	local DEFAULT_PALLET_COLOR = Color3.fromRGB(234, 215, 198)
	local GUI_NAME_TOP = "PlayerEdgeGui_Top"
	local GUI_NAME_BOTTOM = "PlayerEdgeGui_Bottom"
	local GUI_NAME_FRAME_FRONT = "PlayerEdgeGui_Front"
	local GUI_NAME_FRAME_BACK = "PlayerEdgeGui_Back"
	local GUI_NAME_FRAME_LEFT = "PlayerEdgeGui_Left"
	local GUI_NAME_FRAME_RIGHT = "PlayerEdgeGui_Right"
	local PALLET_GUI_NAMES = {
		GUI_NAME_TOP,
		GUI_NAME_BOTTOM,
		GUI_NAME_FRAME_FRONT,
		GUI_NAME_FRAME_BACK,
		GUI_NAME_FRAME_LEFT,
		GUI_NAME_FRAME_RIGHT,
	}
	local IMAGE_NAME = "CustomImageLabel"
	local EDGE_FRAME_NAME = "EdgeFrame"

	local IMAGE_FOLDER = "PalletImages"
	local CACHE_FOLDER = IMAGE_FOLDER .. "/_cache"
	local IMAGE_SCALE_TYPE = Enum.ScaleType.Stretch

	local GIF_MAX_SIZE = 256
	local GIF_MAX_FRAMES = 100
	local CACHE_VERSION = 1

	local TEXT_POSITIONS = {
		Top = { Position = UDim2.new(0.5, 0, 0.15, 0), Rotation = 0 },
		Bottom = { Position = UDim2.new(0.5, 0, 0.85, 0), Rotation = 180 },
		Left = { Position = UDim2.new(0.15, 0, 0.5, 0), Rotation = -90 },
		Right = { Position = UDim2.new(0.85, 0, 0.5, 0), Rotation = 90 },
	}

	-- Внутреннее состояние модуля паллет
	local palletUnloaded = false
	local palletConnections = {}
	local currentContainer = nil
	local connectToken = 0
	local imageToken = 0
	local originals = {}
	local pendingModels = {}

	local resolvedImageId = ""
	local computedEdgeColor = Color3.fromRGB(255, 255, 255)
	local hasCustomImage = false
	local currentRawImage = { data = nil, ext = nil, id = nil }
	local statusCallback = nil
	local lastStatusText = "Готов к работе"

	local sideFrames = setmetatable({}, { __mode = "k" })
	local animLabels = setmetatable({}, { __mode = "k" })
	local animConn = nil
	local animTask = nil

	local function emitPalletStatus(text, isError)
		lastStatusText = tostring(text or "")
		if type(statusCallback) == "function" then
			pcall(statusCallback, lastStatusText, isError == true)
		end
	end

	-- Безопасные проверки возможностей экзекутора (writefile / getcustomasset / http)
	local httpRequest = nil
	pcall(function()
		if type(syn) == "table" and type(syn.request) == "function" then
			httpRequest = syn.request
		elseif type(http) == "table" and type(http.request) == "function" then
			httpRequest = http.request
		elseif type(http_request) == "function" then
			httpRequest = http_request
		elseif type(request) == "function" then
			httpRequest = request
		end
	end)

	local getAsset = nil
	pcall(function()
		if type(getcustomasset) == "function" then
			getAsset = getcustomasset
		elseif type(getsynasset) == "function" then
			getAsset = getsynasset
		end
	end)

	local function canWriteFiles()
		return type(writefile) == "function"
	end
	local function canReadFiles()
		return type(readfile) == "function" and type(isfile) == "function"
	end
	local function canCustomAsset()
		return canWriteFiles() and type(getAsset) == "function"
	end

	-- ------------------------------------------------------------------------
	-- 1. Поиск моделей паллет
	-- ------------------------------------------------------------------------
	local function isPalletModel(obj)
		if not obj or not obj:IsA("Model") then
			return false
		end
		local name = obj.Name:lower()
		return name:find("pallet", 1, true) ~= nil or name:find("palette", 1, true) ~= nil
	end

	local function getPalletRoot(obj, container)
		local root = nil
		local cur = obj
		while cur and cur ~= container do
			if isPalletModel(cur) then
				root = cur
			end
			cur = cur.Parent
		end
		return root
	end

	-- ------------------------------------------------------------------------
	-- 2. Локальные декодеры: PNG (inflate), JPEG (DC-коэффициенты), GIF (LZW + PNG encoder)
	-- ------------------------------------------------------------------------
	local okDecoders, Decoders = pcall(function()
		assert(type(bit32) == "table" and type(buffer) == "table", "bit32/buffer unavailable")
		local band, bor, bxor, lshift, rshift = bit32.band, bit32.bor, bit32.bxor, bit32.lshift, bit32.rshift
		local rbyte, wbyte = buffer.readu8, buffer.writeu8

		local D = {}

		function D.dominantFromSamples(samples)
			local bins = {}
			local n = #samples
			for i = 1, n, 3 do
				local r, g, b = samples[i], samples[i + 1], samples[i + 2]
				local key = rshift(r, 4) * 256 + rshift(g, 4) * 16 + rshift(b, 4)
				local bin = bins[key]
				if not bin then
					bin = { 0, 0, 0, 0 }
					bins[key] = bin
				end
				bin[1] = bin[1] + 1
				bin[2] = bin[2] + r
				bin[3] = bin[3] + g
				bin[4] = bin[4] + b
			end

			local best, bestScore = nil, -1
			for _, bin in pairs(bins) do
				local c = bin[1]
				local r, g, b = bin[2] / c, bin[3] / c, bin[4] / c
				local mx = math.max(r, g, b)
				local mn = math.min(r, g, b)
				local sat = (mx > 0) and ((mx - mn) / mx) or 0
				local score = c * (0.4 + sat)
				if score > bestScore then
					bestScore = score
					best = { r, g, b }
				end
			end
			if not best then
				return nil
			end
			return math.floor(best[1] + 0.5), math.floor(best[2] + 0.5), math.floor(best[3] + 0.5)
		end

		function D.samplesFromRGBA(buf, w, h, grid)
			grid = grid or 24
			local samples = {}
			local stepX = math.max(1, math.floor(w / grid))
			local stepY = math.max(1, math.floor(h / grid))
			local cnt = 0
			for y = 0, h - 1, stepY do
				for x = 0, w - 1, stepX do
					local o = (y * w + x) * 4
					if rbyte(buf, o + 3) >= 128 then
						samples[cnt + 1] = rbyte(buf, o)
						samples[cnt + 2] = rbyte(buf, o + 1)
						samples[cnt + 3] = rbyte(buf, o + 2)
						cnt = cnt + 3
					end
				end
			end
			return samples
		end

		-- INFLATE
		local LBASE = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
		local LEXT = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
		local DBASE = { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
		local DEXT = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
		local CLORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

		local function huffConstruct(lengths, start, n)
			local count = {}
			for i = 0, 15 do
				count[i] = 0
			end
			for s = 0, n - 1 do
				local l = lengths[start + s]
				count[l] = count[l] + 1
			end
			local offs = { [1] = 0 }
			for l = 1, 14 do
				offs[l + 1] = offs[l] + count[l]
			end
			local symbol = {}
			for s = 0, n - 1 do
				local l = lengths[start + s]
				if l ~= 0 then
					symbol[offs[l]] = s
					offs[l] = offs[l] + 1
				end
			end
			return { count = count, symbol = symbol }
		end

		local fixedLit, fixedDist
		local function getFixed()
			if not fixedLit then
				local l = {}
				for s = 0, 143 do
					l[s] = 8
				end
				for s = 144, 255 do
					l[s] = 9
				end
				for s = 256, 279 do
					l[s] = 7
				end
				for s = 280, 287 do
					l[s] = 8
				end
				fixedLit = huffConstruct(l, 0, 288)
				local d = {}
				for s = 0, 29 do
					d[s] = 5
				end
				fixedDist = huffConstruct(d, 0, 30)
			end
			return fixedLit, fixedDist
		end

		function D.inflate(inBuf, inStart, inEnd, outBuf, outLimit, yieldFn)
			local inPos = inStart
			local bitBuf, bitCnt = 0, 0
			local outPos = 0
			local lastYield = 0

			local function bits(need)
				local val = bitBuf
				while bitCnt < need do
					if inPos >= inEnd then
						error("inflate: неожиданный конец данных")
					end
					val = bor(val, lshift(rbyte(inBuf, inPos), bitCnt))
					inPos = inPos + 1
					bitCnt = bitCnt + 8
				end
				bitBuf = rshift(val, need)
				bitCnt = bitCnt - need
				return band(val, lshift(1, need) - 1)
			end

			local function decode(h)
				local count, symbol = h.count, h.symbol
				local code, first, index = 0, 0, 0
				for len = 1, 15 do
					if bitCnt == 0 then
						if inPos >= inEnd then
							error("inflate: неожиданный конец данных")
						end
						bitBuf = rbyte(inBuf, inPos)
						inPos = inPos + 1
						bitCnt = 8
					end
					code = bor(code, band(bitBuf, 1))
					bitBuf = rshift(bitBuf, 1)
					bitCnt = bitCnt - 1
					local c = count[len]
					if code - c < first then
						return symbol[index + (code - first)]
					end
					index = index + c
					first = (first + c) * 2
					code = code * 2
				end
				error("inflate: неверный код")
			end

			local function codes(lit, dist)
				while true do
					local sym = decode(lit)
					if sym < 256 then
						if outPos >= outLimit then
							return true
						end
						wbyte(outBuf, outPos, sym)
						outPos = outPos + 1
					elseif sym == 256 then
						return false
					else
						sym = sym - 256
						local len = LBASE[sym] + bits(LEXT[sym])
						local dsym = decode(dist) + 1
						local d = DBASE[dsym] + bits(DEXT[dsym])
						if d > outPos then
							error("inflate: расстояние за пределами")
						end
						if outPos + len > outLimit then
							len = outLimit - outPos
						end
						for _ = 1, len do
							wbyte(outBuf, outPos, rbyte(outBuf, outPos - d))
							outPos = outPos + 1
						end
						if outPos >= outLimit then
							return true
						end
					end
					if yieldFn and outPos - lastYield > 200000 then
						lastYield = outPos
						yieldFn()
					end
				end
			end

			local final
			repeat
				final = bits(1)
				local btype = bits(2)
				local stop = false
				if btype == 0 then
					bitBuf, bitCnt = 0, 0
					if inPos + 4 > inEnd then
						error("inflate: короткий блок")
					end
					local len = rbyte(inBuf, inPos) + rbyte(inBuf, inPos + 1) * 256
					inPos = inPos + 4
					if outPos + len > outLimit then
						len = outLimit - outPos
						stop = true
					end
					if len > 0 then
						buffer.copy(outBuf, outPos, inBuf, inPos, len)
					end
					inPos = inPos + len
					outPos = outPos + len
					if stop then
						return outPos
					end
				elseif btype == 1 then
					local lit, dist = getFixed()
					if codes(lit, dist) then
						return outPos
					end
				elseif btype == 2 then
					local nlen = bits(5) + 257
					local ndist = bits(5) + 1
					local ncode = bits(4) + 4
					local lengths = {}
					for i = 0, 18 do
						lengths[i] = 0
					end
					for i = 1, ncode do
						lengths[CLORDER[i]] = bits(3)
					end
					local lencode = huffConstruct(lengths, 0, 19)
					local idx = 0
					local lens = {}
					while idx < nlen + ndist do
						local sym = decode(lencode)
						if sym < 16 then
							lens[idx] = sym
							idx = idx + 1
						else
							local prev, rep = 0, 0
							if sym == 16 then
								if idx == 0 then
									error("inflate: нет предыдущей длины")
								end
								prev = lens[idx - 1]
								rep = 3 + bits(2)
							elseif sym == 17 then
								rep = 3 + bits(3)
							else
								rep = 11 + bits(7)
							end
							for _ = 1, rep do
								lens[idx] = prev
								idx = idx + 1
							end
						end
					end
					local lit = huffConstruct(lens, 0, nlen)
					local dist = huffConstruct(lens, nlen, ndist)
					if codes(lit, dist) then
						return outPos
					end
				else
					error("inflate: неверный тип блока")
				end
			until final == 1
			return outPos
		end

		-- PNG
		local function u32be(s, i)
			local a, b, c, d = s:byte(i, i + 3)
			return ((a * 256 + b) * 256 + c) * 256 + d
		end

		local function paeth(a, b, c)
			local p = a + b - c
			local pa, pb, pc = math.abs(p - a), math.abs(p - b), math.abs(p - c)
			if pa <= pb and pa <= pc then
				return a
			end
			if pb <= pc then
				return b
			end
			return c
		end

		local MAX_RAW = 8000000

		function D.pngSamples(data, yieldFn)
			if data:sub(1, 8) ~= "\137PNG\r\n\26\n" then
				return nil, "не PNG"
			end

			local pos = 9
			local width, height, bitDepth, colorType, interlace
			local idat = {}
			local plte, trns
			while pos + 8 <= #data do
				local len = u32be(data, pos)
				local ctype = data:sub(pos + 4, pos + 7)
				local bodyStart = pos + 8
				if ctype == "IHDR" then
					width = u32be(data, bodyStart)
					height = u32be(data, bodyStart + 4)
					bitDepth = data:byte(bodyStart + 8)
					colorType = data:byte(bodyStart + 9)
					interlace = data:byte(bodyStart + 12)
				elseif ctype == "PLTE" then
					plte = data:sub(bodyStart, bodyStart + len - 1)
				elseif ctype == "tRNS" then
					trns = data:sub(bodyStart, bodyStart + len - 1)
				elseif ctype == "IDAT" then
					idat[#idat + 1] = data:sub(bodyStart, bodyStart + len - 1)
				elseif ctype == "IEND" then
					break
				end
				pos = bodyStart + len + 4
			end
			if not width or width == 0 or height == 0 then
				return nil, "битый PNG"
			end
			if interlace ~= 0 then
				return nil, "interlaced PNG не поддерживается"
			end

			local channelsByType = { [0] = 1, [2] = 3, [3] = 1, [4] = 2, [6] = 4 }
			local channels = channelsByType[colorType]
			if not channels then
				return nil, "неизвестный тип PNG"
			end
			if colorType == 3 and not plte then
				return nil, "нет палитры"
			end

			local z = table.concat(idat)
			if #z < 3 then
				return nil, "пустой PNG"
			end
			local cmf = z:byte(1)
			if band(cmf, 15) ~= 8 then
				return nil, "неизвестное сжатие PNG"
			end

			local stride = math.ceil(width * channels * bitDepth / 8)
			local rowSize = stride + 1
			local rows = height
			if rowSize * rows > MAX_RAW then
				rows = math.max(1, math.floor(MAX_RAW / rowSize))
			end

			local raw = buffer.create(rowSize * rows)
			local zbuf = buffer.fromstring(z)
			local produced = D.inflate(zbuf, 2, #z, raw, rowSize * rows, yieldFn)
			rows = math.min(rows, math.floor(produced / rowSize))
			if rows < 1 then
				return nil, "PNG не распаковался"
			end

			local bpp = math.max(1, math.floor(channels * bitDepth / 8))
			for y = 0, rows - 1 do
				local base = y * rowSize
				local f = rbyte(raw, base)
				local rs = base + 1
				local ps = rs - rowSize
				if f == 1 then
					for i = bpp, stride - 1 do
						wbyte(raw, rs + i, (rbyte(raw, rs + i) + rbyte(raw, rs + i - bpp)) % 256)
					end
				elseif f == 2 then
					if y > 0 then
						for i = 0, stride - 1 do
							wbyte(raw, rs + i, (rbyte(raw, rs + i) + rbyte(raw, ps + i)) % 256)
						end
					end
				elseif f == 3 then
					for i = 0, stride - 1 do
						local left = (i >= bpp) and rbyte(raw, rs + i - bpp) or 0
						local up = (y > 0) and rbyte(raw, ps + i) or 0
						wbyte(raw, rs + i, (rbyte(raw, rs + i) + math.floor((left + up) / 2)) % 256)
					end
				elseif f == 4 then
					for i = 0, stride - 1 do
						local left = (i >= bpp) and rbyte(raw, rs + i - bpp) or 0
						local up = (y > 0) and rbyte(raw, ps + i) or 0
						local ul = (i >= bpp and y > 0) and rbyte(raw, ps + i - bpp) or 0
						wbyte(raw, rs + i, (rbyte(raw, rs + i) + paeth(left, up, ul)) % 256)
					end
				elseif f ~= 0 then
					return nil, "неверный фильтр PNG"
				end
				if yieldFn and y % 256 == 255 then
					yieldFn()
				end
			end

			local samples = {}
			local cnt = 0
			local stepX = math.max(1, math.floor(width / 32))
			local stepY = math.max(1, math.floor(rows / 32))
			local maxv = lshift(1, bitDepth) - 1

			for y = 0, rows - 1, stepY do
				local rs = y * rowSize + 1
				for x = 0, width - 1, stepX do
					local r, g, b, a = 0, 0, 0, 255
					if colorType == 2 then
						if bitDepth == 8 then
							local o = rs + x * 3
							r, g, b = rbyte(raw, o), rbyte(raw, o + 1), rbyte(raw, o + 2)
						else
							local o = rs + x * 6
							r, g, b = rbyte(raw, o), rbyte(raw, o + 2), rbyte(raw, o + 4)
						end
					elseif colorType == 6 then
						if bitDepth == 8 then
							local o = rs + x * 4
							r, g, b, a = rbyte(raw, o), rbyte(raw, o + 1), rbyte(raw, o + 2), rbyte(raw, o + 3)
						else
							local o = rs + x * 8
							r, g, b, a = rbyte(raw, o), rbyte(raw, o + 2), rbyte(raw, o + 4), rbyte(raw, o + 6)
						end
					elseif colorType == 4 then
						local v, o
						if bitDepth == 8 then
							o = rs + x * 2
							v, a = rbyte(raw, o), rbyte(raw, o + 1)
						else
							o = rs + x * 4
							v, a = rbyte(raw, o), rbyte(raw, o + 2)
						end
						r, g, b = v, v, v
					else
						local v
						if bitDepth == 8 then
							v = rbyte(raw, rs + x)
						elseif bitDepth == 16 then
							v = rbyte(raw, rs + x * 2)
						else
							local bitPos = x * bitDepth
							local byte = rbyte(raw, rs + rshift(bitPos, 3))
							local shift = 8 - bitDepth - (bitPos % 8)
							v = band(rshift(byte, shift), maxv)
						end
						if colorType == 0 then
							if bitDepth < 8 then
								v = math.floor(v * 255 / maxv)
							end
							r, g, b = v, v, v
						else
							local po = v * 3 + 1
							r, g, b = plte:byte(po, po + 2)
							if not r then
								r, g, b = 0, 0, 0
							end
							if trns then
								a = trns:byte(v + 1) or 255
							end
						end
					end
					if a >= 128 then
						samples[cnt + 1] = r
						samples[cnt + 2] = g
						samples[cnt + 3] = b
						cnt = cnt + 3
					end
				end
			end
			return samples
		end

		-- JPEG
		local function buildJpegHuff(counts, symbols)
			local maxcode, valptr, mincode = {}, {}, {}
			local code, k = 0, 0
			for l = 1, 16 do
				valptr[l] = k
				mincode[l] = code
				code = code + counts[l]
				k = k + counts[l]
				maxcode[l] = (counts[l] > 0) and (code - 1) or -1
				code = code * 2
			end
			return { maxcode = maxcode, valptr = valptr, mincode = mincode, symbols = symbols }
		end

		function D.jpegSamples(data, yieldFn)
			local len = #data
			if data:byte(1) ~= 0xFF or data:byte(2) ~= 0xD8 then
				return nil, "не JPEG"
			end

			local function u16(p)
				local a, b = data:byte(p, p + 1)
				return a * 256 + b
			end

			local pos = 3
			local qt, hts = {}, {}
			local comps, W, H, progressive
			local maxH, maxV, mcusX, mcusY
			local restartInterval = 0
			local adobeTransform = nil
			local decoded = {}
			local doneAll = false

			local function findMarker(from)
				local p = from
				while true do
					local f = data:find("\255", p, true)
					if not f then
						return len + 1
					end
					local nb = data:byte(f + 1)
					if nb and nb ~= 0 and nb ~= 0xFF and not (nb >= 0xD0 and nb <= 0xD7) then
						return f
					end
					p = f + 1
				end
			end

			local function decodeScan(start, scanComps, _Ss, _Se, _Ah, Al)
				local bpos = start
				local bbuf, bcnt = 0, 0

				local function fillByte()
					local b = data:byte(bpos)
					if b == nil then
						return 0
					end
					if b == 0xFF then
						local b2 = data:byte(bpos + 1)
						if b2 == 0 then
							bpos = bpos + 2
							return 0xFF
						end
						return 0
					end
					bpos = bpos + 1
					return b
				end
				local function getBit()
					if bcnt == 0 then
						bbuf = fillByte()
						bcnt = 8
					end
					bcnt = bcnt - 1
					return band(rshift(bbuf, bcnt), 1)
				end
				local function receive(n)
					local v = 0
					for _ = 1, n do
						v = v * 2 + getBit()
					end
					return v
				end
				local function decodeHuff(h)
					local code = 0
					for l = 1, 16 do
						code = code * 2 + getBit()
						local mc = h.maxcode[l]
						if mc ~= -1 and code <= mc then
							return h.symbols[h.valptr[l] + code - h.mincode[l]]
						end
					end
					return 0
				end

				local isDCOnlyScan = progressive
				local preds = {}
				for i = 1, #scanComps do
					preds[i] = 0
				end

				local mcuCount = 0
				local function restartCheck()
					if restartInterval > 0 and mcuCount > 0 and mcuCount % restartInterval == 0 then
						bcnt, bbuf = 0, 0
						while bpos < len do
							local b, b2 = data:byte(bpos, bpos + 1)
							if b == 0xFF and b2 and b2 >= 0xD0 and b2 <= 0xD7 then
								bpos = bpos + 2
								break
							end
							bpos = bpos + 1
						end
						for i = 1, #preds do
							preds[i] = 0
						end
					end
					mcuCount = mcuCount + 1
				end

				local function decodeBlock(sc, si, bx, by)
					local comp = sc.comp
					local t = decodeHuff(hts[sc.dc])
					local diff = 0
					if t > 0 then
						diff = receive(t)
						if diff < lshift(1, t - 1) then
							diff = diff - lshift(1, t) + 1
						end
					end
					preds[si] = preds[si] + diff
					local q0 = qt[comp.tq] or 1
					local dcv = preds[si] * (isDCOnlyScan and (2 ^ Al) or 1) * q0
					comp.plane[by * comp.stride + bx] = dcv
					if not isDCOnlyScan then
						local ac = hts[sc.ac]
						local k = 1
						while k < 64 do
							local rs = decodeHuff(ac)
							local s = band(rs, 15)
							local r = rshift(rs, 4)
							if s == 0 then
								if r < 15 then
									break
								end
								k = k + 16
							else
								k = k + r
								for _ = 1, s do
									getBit()
								end
								k = k + 1
							end
						end
					end
				end

				if #scanComps == 1 then
					local sc = scanComps[1]
					local comp = sc.comp
					local bw = math.ceil(math.ceil(W * comp.h / maxH) / 8)
					local bh = math.ceil(math.ceil(H * comp.v / maxV) / 8)
					for by = 0, bh - 1 do
						for bx = 0, bw - 1 do
							restartCheck()
							decodeBlock(sc, 1, bx, by)
						end
						if yieldFn and by % 32 == 31 then
							yieldFn()
						end
					end
				else
					for my = 0, mcusY - 1 do
						for mx = 0, mcusX - 1 do
							restartCheck()
							for si, sc in ipairs(scanComps) do
								local comp = sc.comp
								for by = 0, comp.v - 1 do
									for bx = 0, comp.h - 1 do
										decodeBlock(sc, si, mx * comp.h + bx, my * comp.v + by)
									end
								end
							end
						end
						if yieldFn and my % 8 == 7 then
							yieldFn()
						end
					end
				end
			end

			while pos < len and not doneAll do
				if data:byte(pos) ~= 0xFF then
					pos = pos + 1
				else
					local m = data:byte(pos + 1)
					while m == 0xFF do
						pos = pos + 1
						m = data:byte(pos + 1)
					end
					if not m then
						break
					end
					pos = pos + 2
					if m == 0xD8 or m == 0x01 or m == 0 or (m >= 0xD0 and m <= 0xD7) then
						-- маркеры без длины
					elseif m == 0xD9 then
						break
					else
						local segLen = u16(pos)
						local segStart = pos + 2
						local segEnd = pos + segLen
						local nextPos = segEnd

						if m == 0xDB then
							local p = segStart
							while p < segEnd do
								local pq = data:byte(p)
								local prec, id = rshift(pq, 4), band(pq, 15)
								p = p + 1
								if prec == 0 then
									qt[id] = data:byte(p)
									p = p + 64
								else
									qt[id] = u16(p)
									p = p + 128
								end
							end
						elseif m == 0xC4 then
							local p = segStart
							while p < segEnd do
								local tc = data:byte(p)
								local cls, id = rshift(tc, 4), band(tc, 15)
								p = p + 1
								local counts, total = {}, 0
								for i = 1, 16 do
									counts[i] = data:byte(p + i - 1)
									total = total + counts[i]
								end
								p = p + 16
								local symbols = {}
								for i = 1, total do
									symbols[i - 1] = data:byte(p + i - 1)
								end
								p = p + total
								hts[cls * 4 + id] = buildJpegHuff(counts, symbols)
							end
						elseif m == 0xC0 or m == 0xC1 or m == 0xC2 then
							progressive = (m == 0xC2)
							H = u16(segStart + 1)
							W = u16(segStart + 3)
							local nc = data:byte(segStart + 5)
							if data:byte(segStart) ~= 8 then
								return nil, "JPEG не 8 бит"
							end
							if nc ~= 1 and nc ~= 3 then
								return nil, "JPEG (CMYK) не поддерживается"
							end
							comps = {}
							maxH, maxV = 1, 1
							for i = 1, nc do
								local o = segStart + 6 + (i - 1) * 3
								local hv = data:byte(o + 1)
								comps[i] = { id = data:byte(o), h = rshift(hv, 4), v = band(hv, 15), tq = data:byte(o + 2) }
								maxH = math.max(maxH, comps[i].h)
								maxV = math.max(maxV, comps[i].v)
							end
							mcusX = math.ceil(W / (8 * maxH))
							mcusY = math.ceil(H / (8 * maxV))
							for _, c in ipairs(comps) do
								c.stride = mcusX * c.h
								c.plane = {}
							end
						elseif (m >= 0xC3 and m <= 0xCF) and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then
							return nil, "тип JPEG не поддерживается"
						elseif m == 0xDD then
							restartInterval = u16(segStart)
						elseif m == 0xEE then
							if data:sub(segStart, segStart + 4) == "Adobe" then
								adobeTransform = data:byte(segStart + 11)
							end
						elseif m == 0xDA then
							if not comps then
								return nil, "битый JPEG"
							end
							local ns = data:byte(segStart)
							local scanComps = {}
							for i = 1, ns do
								local o = segStart + 1 + (i - 1) * 2
								local cid = data:byte(o)
								local tt = data:byte(o + 1)
								for ci, c in ipairs(comps) do
									if c.id == cid then
										scanComps[#scanComps + 1] = { comp = c, ci = ci, dc = rshift(tt, 4), ac = 4 + band(tt, 15) }
									end
								end
							end
							local o = segStart + 1 + ns * 2
							local Ss, Se = data:byte(o), data:byte(o + 1)
							local ahal = data:byte(o + 2)
							local Ah, Al = rshift(ahal, 4), band(ahal, 15)

							local useScan = true
							if progressive and not (Ss == 0 and Ah == 0) then
								useScan = false
							end
							if useScan then
								for _, sc in ipairs(scanComps) do
									if not hts[sc.dc] or (not progressive and not hts[sc.ac]) then
										return nil, "нет таблиц Хаффмана"
									end
								end
								decodeScan(segEnd, scanComps, Ss, Se, Ah, Al)
								for _, sc in ipairs(scanComps) do
									decoded[sc.ci] = true
								end
								local all = true
								for ci = 1, #comps do
									if not decoded[ci] then
										all = false
									end
								end
								if all then
									doneAll = true
								end
							end
							nextPos = findMarker(segEnd)
						end
						pos = nextPos
					end
				end
			end

			if not doneAll or not comps then
				return nil, "JPEG не декодирован"
			end

			local samples = {}
			local cnt = 0
			local stepX = math.max(1, math.floor(W / 32))
			local stepY = math.max(1, math.floor(H / 32))
			local function dcAt(comp, x, y)
				local cx = math.floor(x * comp.h / maxH)
				local cy = math.floor(y * comp.v / maxV)
				local v = comp.plane[math.floor(cy / 8) * comp.stride + math.floor(cx / 8)]
				return (v or 0) / 8 + 128
			end
			local function clampByte(v)
				if v < 0 then
					return 0
				end
				if v > 255 then
					return 255
				end
				return math.floor(v + 0.5)
			end
			for y = 0, H - 1, stepY do
				for x = 0, W - 1, stepX do
					local r, g, b
					if #comps == 1 then
						local v = clampByte(dcAt(comps[1], x, y))
						r, g, b = v, v, v
					else
						local Y = dcAt(comps[1], x, y)
						local cb = dcAt(comps[2], x, y)
						local cr = dcAt(comps[3], x, y)
						if adobeTransform == 0 then
							r, g, b = clampByte(Y), clampByte(cb), clampByte(cr)
						else
							r = clampByte(Y + 1.402 * (cr - 128))
							g = clampByte(Y - 0.344136 * (cb - 128) - 0.714136 * (cr - 128))
							b = clampByte(Y + 1.772 * (cb - 128))
						end
					end
					samples[cnt + 1] = r
					samples[cnt + 2] = g
					samples[cnt + 3] = b
					cnt = cnt + 3
				end
			end
			return samples
		end

		-- GIF + LZW + PNG encoder
		local function readSubBlocks(data, pos)
			local parts = {}
			while true do
				local sz = data:byte(pos)
				pos = pos + 1
				if not sz or sz == 0 then
					break
				end
				parts[#parts + 1] = data:sub(pos, pos + sz - 1)
				pos = pos + sz
			end
			return table.concat(parts), pos
		end

		function D.parseGif(data)
			if data:sub(1, 3) ~= "GIF" then
				return nil, "не GIF"
			end
			local function u16(p)
				local a, b = data:byte(p, p + 1)
				return a + b * 256
			end
			local W, H = u16(7), u16(9)
			local packed = data:byte(11)
			local pos = 14
			local gct = nil
			if band(packed, 0x80) ~= 0 then
				local n = lshift(2, band(packed, 7))
				gct = data:sub(pos, pos + n * 3 - 1)
				pos = pos + n * 3
			end

			local frames = {}
			local gce = nil

			while pos <= #data do
				local b = data:byte(pos)
				pos = pos + 1
				if b == 0x21 then
					local label = data:byte(pos)
					pos = pos + 1
					local blob
					blob, pos = readSubBlocks(data, pos)
					if label == 0xF9 and #blob >= 4 then
						local pk = blob:byte(1)
						gce = {
							disposal = band(rshift(pk, 2), 7),
							hasTrans = band(pk, 1) == 1,
							delay = blob:byte(2) + blob:byte(3) * 256,
							trans = blob:byte(4),
						}
					end
				elseif b == 0x2C then
					local f = { x = u16(pos), y = u16(pos + 2), w = u16(pos + 4), h = u16(pos + 6) }
					local pk = data:byte(pos + 8)
					pos = pos + 9
					f.palette = gct
					if band(pk, 0x80) ~= 0 then
						local n = lshift(2, band(pk, 7))
						f.palette = data:sub(pos, pos + n * 3 - 1)
						pos = pos + n * 3
					end
					f.interlace = band(pk, 0x40) ~= 0
					f.minCode = data:byte(pos)
					pos = pos + 1
					f.lzw, pos = readSubBlocks(data, pos)
					f.disposal = gce and gce.disposal or 0
					f.trans = (gce and gce.hasTrans) and gce.trans or nil
					f.delay = gce and gce.delay or 10
					gce = nil
					frames[#frames + 1] = f
				elseif b == 0x3B then
					break
				end
			end
			if #frames == 0 then
				return nil, "в GIF нет кадров"
			end
			return { width = W, height = H, frames = frames }
		end

		local function lzwDecode(minCode, lzw, count)
			local out = buffer.create(count)
			if minCode < 1 or minCode > 11 then
				return out
			end
			local clear = lshift(1, minCode)
			local eoi = clear + 1
			local codeSize = minCode + 1
			local nextCode = eoi + 1
			local prefix, suffix = {}, {}
			local stack = {}
			local bitBuf, bitCnt, pos = 0, 0, 1
			local prev = -1
			local firstChar = 0
			local outPos = 0
			local lzwLen = #lzw

			while outPos < count do
				while bitCnt < codeSize do
					if pos > lzwLen then
						break
					end
					bitBuf = bor(bitBuf, lshift(lzw:byte(pos), bitCnt))
					pos = pos + 1
					bitCnt = bitCnt + 8
				end
				if bitCnt < codeSize then
					break
				end
				local code = band(bitBuf, lshift(1, codeSize) - 1)
				bitBuf = rshift(bitBuf, codeSize)
				bitCnt = bitCnt - codeSize

				if code == clear then
					codeSize = minCode + 1
					nextCode = eoi + 1
					prev = -1
				elseif code == eoi then
					break
				else
					if prev == -1 then
						if code < clear then
							wbyte(out, outPos, code)
							outPos = outPos + 1
							firstChar = code
						end
						prev = code
					else
						local sp = 0
						local c = code
						if code >= nextCode then
							sp = 1
							stack[1] = firstChar
							c = prev
						end
						while c >= clear do
							sp = sp + 1
							stack[sp] = suffix[c]
							c = prefix[c]
						end
						sp = sp + 1
						stack[sp] = c
						firstChar = c
						for i = sp, 1, -1 do
							if outPos < count then
								wbyte(out, outPos, stack[i])
								outPos = outPos + 1
							end
						end
						if nextCode < 4096 then
							prefix[nextCode] = prev
							suffix[nextCode] = firstChar
							nextCode = nextCode + 1
							if nextCode == lshift(1, codeSize) and codeSize < 12 then
								codeSize = codeSize + 1
							end
						end
						prev = code
					end
				end
			end
			return out
		end

		function D.renderGif(gif, maxSize, step, onFrame, yieldFn)
			local W, H = gif.width, gif.height
			if W == 0 or H == 0 then
				return nil, "пустой GIF"
			end
			local frames = gif.frames
			local n = #frames
			local canvasSize = W * H * 4
			local canvas = buffer.create(canvasSize)

			local scale = math.min(1, maxSize / math.max(W, H))
			local nW = math.max(1, math.floor(W * scale + 0.5))
			local nH = math.max(1, math.floor(H * scale + 0.5))
			local xmap, ymap = {}, {}
			for ox = 0, nW - 1 do
				xmap[ox] = math.floor(ox * W / nW)
			end
			for oy = 0, nH - 1 do
				ymap[oy] = math.floor(oy * H / nH)
			end

			local dur = {}
			for i = 1, n do
				local d = frames[i].delay
				if d <= 1 then
					d = 10
				end
				dur[i] = d
			end

			local prevFrame, prevSnap = nil, nil
			local kept = 0
			for i = 1, n do
				local f = frames[i]

				if prevFrame then
					if prevFrame.disposal == 2 then
						for y = prevFrame.y, math.min(H, prevFrame.y + prevFrame.h) - 1 do
							for x = prevFrame.x, math.min(W, prevFrame.x + prevFrame.w) - 1 do
								buffer.writeu32(canvas, (y * W + x) * 4, 0)
							end
						end
					elseif prevFrame.disposal == 3 and prevSnap then
						buffer.copy(canvas, 0, prevSnap, 0, canvasSize)
					end
				end

				local snap = nil
				if f.disposal == 3 then
					snap = buffer.create(canvasSize)
					buffer.copy(snap, 0, canvas, 0, canvasSize)
				end

				local pal = f.palette
				if pal and f.w > 0 and f.h > 0 then
					local idx = lzwDecode(f.minCode, f.lzw, f.w * f.h)

					local pr, pg, pb = {}, {}, {}
					for c = 0, math.floor(#pal / 3) - 1 do
						pr[c], pg[c], pb[c] = pal:byte(c * 3 + 1, c * 3 + 3)
					end

					local rowOf = nil
					if f.interlace then
						rowOf = {}
						local k = 0
						for _, p in ipairs({ { 0, 8 }, { 4, 8 }, { 2, 4 }, { 1, 2 } }) do
							for y = p[1], f.h - 1, p[2] do
								rowOf[k] = y
								k = k + 1
							end
						end
					end

					local trans = f.trans
					for k = 0, f.h - 1 do
						local y = rowOf and rowOf[k] or k
						local cy = f.y + y
						if cy < H then
							local rowBase = k * f.w
							for col = 0, f.w - 1 do
								local cx = f.x + col
								if cx < W then
									local ci = rbyte(idx, rowBase + col)
									if ci ~= trans and pr[ci] then
										local o = (cy * W + cx) * 4
										wbyte(canvas, o, pr[ci])
										wbyte(canvas, o + 1, pg[ci])
										wbyte(canvas, o + 2, pb[ci])
										wbyte(canvas, o + 3, 255)
									end
								end
							end
						end
					end
				end

				if (i - 1) % step == 0 then
					local out = buffer.create(nW * nH * 4)
					for oy = 0, nH - 1 do
						local sy = ymap[oy]
						for ox = 0, nW - 1 do
							buffer.writeu32(out, (oy * nW + ox) * 4, buffer.readu32(canvas, (sy * W + xmap[ox]) * 4))
						end
					end
					local d = 0
					for j = i, math.min(n, i + step - 1) do
						d = d + dur[j]
					end
					kept = kept + 1
					onFrame(kept, out, nW, nH, d)
				end

				prevFrame, prevSnap = f, snap
				if yieldFn then
					yieldFn(i, n)
				end
			end
			return kept
		end

		local crcTable = nil
		local function crc32(buf, from, to)
			if not crcTable then
				crcTable = {}
				for nn = 0, 255 do
					local c = nn
					for _ = 1, 8 do
						if band(c, 1) == 1 then
							c = bxor(0xEDB88320, rshift(c, 1))
						else
							c = rshift(c, 1)
						end
					end
					crcTable[nn] = c
				end
			end
			local c = 0xFFFFFFFF
			for i = from, to - 1 do
				c = bxor(crcTable[band(bxor(c, rbyte(buf, i)), 255)], rshift(c, 8))
			end
			return bxor(c, 0xFFFFFFFF)
		end

		local function writeBE32(buf, o, v)
			wbyte(buf, o, band(rshift(v, 24), 255))
			wbyte(buf, o + 1, band(rshift(v, 16), 255))
			wbyte(buf, o + 2, band(rshift(v, 8), 255))
			wbyte(buf, o + 3, band(v, 255))
		end

		function D.encodePngRGBA(rgba, w, h)
			local rowBytes = w * 4
			local rawSize = (rowBytes + 1) * h
			local raw = buffer.create(rawSize)
			for y = 0, h - 1 do
				buffer.copy(raw, y * (rowBytes + 1) + 1, rgba, y * rowBytes, rowBytes)
			end

			local a, b = 1, 0
			local i = 0
			while i < rawSize do
				local e = math.min(i + 5552, rawSize)
				for j = i, e - 1 do
					a = a + rbyte(raw, j)
					b = b + a
				end
				a = a % 65521
				b = b % 65521
				i = e
			end
			local adler = b * 65536 + a

			local nBlocks = math.ceil(rawSize / 65535)
			local idatLen = 2 + rawSize + nBlocks * 5 + 4
			local total = 8 + 25 + (12 + idatLen) + 12
			local out = buffer.create(total)

			local sig = "\137PNG\r\n\26\n"
			for k = 1, 8 do
				wbyte(out, k - 1, sig:byte(k))
			end

			local function chunkHeader(o, len, ctype)
				writeBE32(out, o, len)
				for k = 1, 4 do
					wbyte(out, o + 3 + k, ctype:byte(k))
				end
			end

			local o = 8
			chunkHeader(o, 13, "IHDR")
			writeBE32(out, o + 8, w)
			writeBE32(out, o + 12, h)
			wbyte(out, o + 16, 8)
			wbyte(out, o + 17, 6)
			writeBE32(out, o + 21, crc32(out, o + 4, o + 21))
			o = o + 25

			chunkHeader(o, idatLen, "IDAT")
			local p = o + 8
			wbyte(out, p, 0x78)
			wbyte(out, p + 1, 0x01)
			p = p + 2
			local src = 0
			while src < rawSize do
				local n = math.min(65535, rawSize - src)
				wbyte(out, p, (src + n >= rawSize) and 1 or 0)
				wbyte(out, p + 1, band(n, 255))
				wbyte(out, p + 2, rshift(n, 8))
				wbyte(out, p + 3, band(bxor(n, 0xFFFF), 255))
				wbyte(out, p + 4, rshift(bxor(n, 0xFFFF), 8))
				buffer.copy(out, p + 5, raw, src, n)
				p = p + 5 + n
				src = src + n
			end
			writeBE32(out, p, adler)
			p = p + 4
			writeBE32(out, p, crc32(out, o + 4, p))
			p = p + 4

			chunkHeader(p, 0, "IEND")
			writeBE32(out, p + 8, crc32(out, p + 4, p + 8))

			return buffer.tostring(out)
		end

		return D
	end)

	if not okDecoders then
		Decoders = nil
	end

	-- ------------------------------------------------------------------------
	-- 3. Загрузка изображений, кэширование и подготовка PNG / JPG / GIF
	-- ------------------------------------------------------------------------
	local function parseInput(input)
		input = tostring(input or ""):match("^%s*(.-)%s*$")
		if input == "" then
			return nil
		end

		local id = input:match("^rbxassetid://(%d+)")
		if id then
			return "id", id
		end

		if input:match("^rbxasset://") or input:match("^rbxthumb://") or input:match("^rbxcustomasset://") then
			return "content", input
		end

		if input:match("^%d+$") then
			return "id", input
		end

		if input:match("^https?://") then
			local host = input:match("^https?://([^/]+)") or ""
			if host:lower():find("roblox%.com") then
				id = input:match("[?&]id=(%d+)")
					or input:match("/library/(%d+)")
					or input:match("/catalog/(%d+)")
					or input:match("/asset/(%d+)")
				if id then
					return "id", id
				end
			end
			return "url", input
		end

		return nil
	end

	local function detectExt(data)
		if data:sub(1, 8) == "\137PNG\r\n\26\n" then
			return "png"
		end
		if data:sub(1, 3) == "\255\216\255" then
			return "jpg"
		end
		if data:sub(1, 3) == "GIF" then
			return "gif"
		end
		if data:sub(1, 4) == "RIFF" and data:sub(9, 12) == "WEBP" then
			return nil, "WebP не поддерживается, нужен PNG/JPG/GIF"
		end
		return nil, "по ссылке не PNG/JPG/GIF"
	end

	local function hashString(s)
		local h = 5381
		for i = 1, #s do
			h = (h * 33 + s:byte(i)) % 4294967296
		end
		return string.format("%08x", h)
	end

	local function fetchBytes(url)
		local ok, data = pcall(function()
			if httpRequest then
				local res = httpRequest({ Url = url, Method = "GET" })
				if res and res.Body and (res.StatusCode == nil or res.StatusCode == 200) then
					return res.Body
				end
				error("HTTP " .. tostring(res and res.StatusCode))
			end
			return game:HttpGet(url)
		end)
		if not ok or type(data) ~= "string" or #data == 0 then
			return nil, "не скачалось: " .. tostring(data)
		end
		return data
	end

	local function ensureFolder(path)
		if not (type(isfolder) == "function" and type(makefolder) == "function") then
			return false
		end
		local okCheck, exists = pcall(isfolder, path)
		if not okCheck or not exists then
			pcall(makefolder, path)
		end
		local okAfter, existsAfter = pcall(isfolder, path)
		return okAfter and existsAfter == true
	end

	local function cachePrefix()
		if ensureFolder(IMAGE_FOLDER) and ensureFolder(CACHE_FOLDER) then
			return CACHE_FOLDER .. "/"
		end
		return ""
	end

	local function getAssetSafe(path)
		if not getAsset then
			return nil
		end
		local ok, asset = pcall(getAsset, path)
		if ok and asset and asset ~= "" then
			return asset
		end
		return nil
	end

	local function toAsset(data, ext, key)
		if not canCustomAsset() then
			return nil, "экзекутор не поддерживает writefile/getcustomasset"
		end

		local path = cachePrefix() .. "img_" .. key .. "." .. ext
		local alreadyExists = false
		if type(isfile) == "function" then
			local okF, ex = pcall(isfile, path)
			alreadyExists = okF and ex == true
		end
		if not alreadyExists then
			local ok, err = pcall(writefile, path, data)
			if not ok then
				return nil, "writefile: " .. tostring(err)
			end
		end

		local asset = getAssetSafe(path)
		if not asset then
			return nil, "getcustomasset не сработал"
		end
		return asset
	end

	local function testLoad(content)
		local probe = Instance.new("ImageLabel")
		probe.Image = content
		local status = nil
		local ok = pcall(function()
			ContentProvider:PreloadAsync({ probe }, function(_, s)
				status = s
			end)
		end)
		probe:Destroy()
		if not ok then
			return true
		end
		return status == nil or status == Enum.AssetFetchStatus.Success
	end

	local function adjustBrightness(color)
		local lum = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
		if lum < 0.15 then
			return color:Lerp(Color3.new(1, 1, 1), 0.45)
		elseif lum < 0.25 then
			return color:Lerp(Color3.new(1, 1, 1), 0.25)
		end
		return color
	end

	local function dominantColor(data, ext, ctx)
		if not Decoders then
			return nil, "декодеры недоступны"
		end
		local ok, samples, err = pcall(function()
			if ext == "png" then
				return Decoders.pngSamples(data, ctx.yield)
			elseif ext == "jpg" then
				return Decoders.jpegSamples(data, ctx.yield)
			end
			return nil, "формат не поддерживается"
		end)
		if not ok then
			if tostring(samples):find("__cancel", 1, true) then
				error("__cancel", 0)
			end
			return nil, tostring(samples)
		end
		if not samples then
			return nil, err
		end
		if #samples == 0 then
			return nil, "картинка прозрачная"
		end

		local r, g, b = Decoders.dominantFromSamples(samples)
		if not r then
			return nil, "нет пикселей"
		end
		return adjustBrightness(Color3.fromRGB(r, g, b))
	end

	local function prepareGif(data, key, ctx)
		if not Decoders then
			return nil, "декодеры недоступны (нет buffer/bit32)"
		end
		if not canCustomAsset() then
			return nil, "экзекутор без writefile/getcustomasset"
		end

		local prefix = cachePrefix()
		local metaPath = prefix .. "gif_" .. key .. ".json"
		local function framePath(i)
			return prefix .. "gif_" .. key .. "_" .. i .. ".png"
		end

		local frames, delays, colors = {}, {}, {}

		-- 1) Попытка загрузки готовых кадров GIF из кэша
		if canReadFiles() then
			local okEx, ex = pcall(isfile, metaPath)
			if okEx and ex then
				local okMeta, meta = pcall(function()
					return HttpService:JSONDecode(readfile(metaPath))
				end)
				if okMeta and type(meta) == "table" and meta.v == CACHE_VERSION and meta.n and meta.n >= 1 then
					local complete = true
					for i = 1, meta.n do
						local okF, fExists = pcall(isfile, framePath(i))
						local asset = (okF and fExists) and getAssetSafe(framePath(i)) or nil
						local c = meta.colors and meta.colors[i]
						if not asset or not c or not (meta.delays and meta.delays[i]) then
							complete = false
							break
						end
						frames[i] = asset
						delays[i] = meta.delays[i]
						colors[i] = adjustBrightness(Color3.fromRGB(c[1], c[2], c[3]))
					end
					if not complete then
						frames, delays, colors = {}, {}, {}
					end
				end
			end
		end

		-- 2) Декодирование GIF с нуля и запись PNG-кадров
		if #frames == 0 then
			local gif, err = Decoders.parseGif(data)
			if not gif then
				return nil, err
			end

			local n = #gif.frames
			local step = math.max(1, math.ceil(n / GIF_MAX_FRAMES))
			local rawColors = {}
			local lastRaw = { 150, 150, 150 }

			local ok, kept = pcall(
				Decoders.renderGif,
				gif,
				GIF_MAX_SIZE,
				step,
				function(i, buf, w, h, cs)
					local png = Decoders.encodePngRGBA(buf, w, h)
					local path = framePath(i)
					local okW, errW = pcall(writefile, path, png)
					if not okW then
						error("writefile: " .. tostring(errW), 0)
					end
					local asset = getAssetSafe(path)
					if not asset then
						error("getcustomasset не сработал", 0)
					end

					local r, g, b = Decoders.dominantFromSamples(Decoders.samplesFromRGBA(buf, w, h, 24))
					if r then
						lastRaw = { r, g, b }
					end

					frames[i] = asset
					delays[i] = cs / 100
					rawColors[i] = lastRaw
					colors[i] = adjustBrightness(Color3.fromRGB(lastRaw[1], lastRaw[2], lastRaw[3]))
				end,
				function(i, total)
					ctx.progress("GIF: кадр " .. i .. "/" .. total)
					ctx.yield()
				end
			)
			if not ok then
				if tostring(kept):find("__cancel", 1, true) then
					error("__cancel", 0)
				end
				return nil, "GIF: " .. tostring(kept)
			end
			if #frames == 0 then
				return nil, "в GIF нет кадров"
			end

			pcall(writefile, metaPath, HttpService:JSONEncode({
				v = CACHE_VERSION,
				n = #frames,
				delays = delays,
				colors = rawColors,
			}))
		end

		-- 3) Предзагрузка кадров через ContentProvider без мерцания
		ctx.progress("GIF: предзагрузка кадров...")
		local probes = {}
		for i, asset in ipairs(frames) do
			local p = Instance.new("ImageLabel")
			p.Image = asset
			probes[i] = p
		end
		pcall(function()
			ContentProvider:PreloadAsync(probes)
		end)
		for _, p in ipairs(probes) do
			p:Destroy()
		end

		return { frames = frames, delays = delays, colors = colors, index = 1 }
	end

	local function prepareFromBytes(data, ext, key, ctx)
		if ext == "gif" then
			local anim, err = prepareGif(data, key, ctx)
			if not anim then
				return nil, err
			end
			return { asset = anim.frames[1], anim = anim, color = anim.colors[1] }
		end

		local asset, err = toAsset(data, ext, key)
		if not asset then
			return nil, err
		end

		ctx.progress("Анализ доминирующего цвета...")
		local color, note = dominantColor(data, ext, ctx)
		return { asset = asset, color = color, note = note }
	end

	-- Локальная папка PalletImages (опциональное сохранение/загрузка файлов)
	local function sanitizeName(name)
		name = tostring(name or ""):gsub('[\\/:*?"<>|%c]', "")
		name = name:match("^%s*(.-)%s*$") or ""
		local low = name:lower()
		if low:match("%.png$") or low:match("%.jpe?g$") or low:match("%.gif$") then
			name = name:gsub("%.%w+$", "")
		end
		name = name:gsub("^%.+", "")
		return name:sub(1, 64)
	end

	local function listImages()
		local result = {}
		if not (type(listfiles) == "function" and type(isfolder) == "function") then
			return result
		end
		local okDir, hasDir = pcall(isfolder, IMAGE_FOLDER)
		if not okDir or not hasDir then
			return result
		end
		local ok, files = pcall(listfiles, IMAGE_FOLDER)
		if not ok or type(files) ~= "table" then
			return result
		end
		for _, path in ipairs(files) do
			local name = tostring(path):match("([^/\\]+)$")
			if name then
				local low = name:lower()
				if low:match("%.png$") or low:match("%.jpe?g$") or low:match("%.gif$") then
					table.insert(result, name)
				end
			end
		end
		table.sort(result, function(a, b)
			return a:lower() < b:lower()
		end)
		return result
	end

	local function saveImageToDisk(rawName)
		if not (canWriteFiles() and ensureFolder(IMAGE_FOLDER)) then
			return nil, "Экзекутор не поддерживает writefile/makefolder"
		end

		local data, ext = currentRawImage.data, currentRawImage.ext
		if not data and currentRawImage.id then
			local bytes = fetchBytes("https://assetdelivery.roblox.com/v1/asset/?id=" .. currentRawImage.id)
			if bytes then
				local e = detectExt(bytes)
				if e then
					data, ext = bytes, e
					currentRawImage.data, currentRawImage.ext = bytes, e
				end
			end
			if not data then
				return nil, "По ID скачать не удалось, укажите прямую ссылку"
			end
		end
		if not data or not ext then
			return nil, "Сначала загрузите изображение по ссылке или ID"
		end

		local name = sanitizeName(rawName)
		if name == "" then
			name = "pallet_" .. os.date("%Y%m%d_%H%M%S")
		end

		local fileName = name .. "." .. ext
		local ok, err = pcall(writefile, IMAGE_FOLDER .. "/" .. fileName, data)
		if not ok then
			return nil, "writefile: " .. tostring(err)
		end
		return fileName
	end

	-- ------------------------------------------------------------------------
	-- 4. Применение 6 граней SurfaceGui, сохранение/возврат оригинала и GIF-анимация
	-- ------------------------------------------------------------------------
	local function currentEdgeColor()
		local a = State.PalletAnim
		if a and a.colors and a.colors[a.index] then
			return a.colors[a.index]
		end
		if hasCustomImage and computedEdgeColor then
			return computedEdgeColor
		end
		return State.PalletColor
	end

	local function shouldShowBorders()
		return State.PalletBorders and (hasCustomImage or State.PalletText ~= "")
	end

	local function createSurfaceGui(face, guiName, isFrameOnly)
		local surfaceGui = Instance.new("SurfaceGui")
		surfaceGui.Name = guiName
		surfaceGui.Face = face
		surfaceGui.LightInfluence = 0
		surfaceGui.Brightness = 1.25
		surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surfaceGui.PixelsPerStud = 70

		if isFrameOnly then
			local frame = Instance.new("Frame")
			frame.Name = EDGE_FRAME_NAME
			frame.Size = UDim2.new(1, 0, 1, 0)
			frame.BackgroundColor3 = currentEdgeColor()
			frame.BackgroundTransparency = shouldShowBorders() and 0 or 1
			frame.BorderSizePixel = 0
			frame.Parent = surfaceGui
		else
			local imageLabel = Instance.new("ImageLabel")
			imageLabel.Name = IMAGE_NAME
			imageLabel.Size = UDim2.new(1, 0, 1, 0)
			imageLabel.AnchorPoint = Vector2.new(0.5, 0.5)
			imageLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
			imageLabel.BackgroundTransparency = 1
			imageLabel.ImageTransparency = 0
			imageLabel.ScaleType = IMAGE_SCALE_TYPE
			imageLabel.Image = ""
			imageLabel.Visible = false
			imageLabel.Parent = surfaceGui

			for _, posConfig in pairs(TEXT_POSITIONS) do
				local f = Instance.new("Frame")
				f.Size = UDim2.new(1, 0, 0.4, 0)
				f.AnchorPoint = Vector2.new(0.5, 0.5)
				f.Position = posConfig.Position
				f.BackgroundTransparency = 1
				f.Rotation = posConfig.Rotation
				f.Parent = surfaceGui

				local textLabel = Instance.new("TextLabel")
				textLabel.Name = "CustomTextLabel"
				textLabel.Size = UDim2.new(1, 0, 1, 0)
				textLabel.AnchorPoint = Vector2.new(0.5, 0.5)
				textLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
				textLabel.BackgroundTransparency = 1
				textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
				textLabel.TextSize = 55
				textLabel.Font = Enum.Font.GothamBold
				textLabel.Parent = f
			end
		end

		return surfaceGui
	end

	local function snapshotOriginal(model)
		if originals[model] then
			return
		end
		local snap = { parts = {} }
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and not string.find(d.Name, "^_Tempo_") then
				snap.parts[d] = { Color = d.Color, Transparency = d.Transparency }
			end
		end
		originals[model] = snap
	end

	local function revertModel(model)
		local snap = originals[model]
		if not snap then
			return
		end

		for part, orig in pairs(snap.parts) do
			if part and part.Parent then
				pcall(function()
					part.Color = orig.Color
					part.Transparency = orig.Transparency
				end)
			end
		end

		if model and model.Parent then
			local customHL = model:FindFirstChild("_Tempo_PalletCustomHighlight")
			if customHL then
				customHL:Destroy()
			end
			for _, d in ipairs(model:GetDescendants()) do
				if d.Name == "_Tempo_PalletCustomLight" and d:IsA("PointLight") then
					d:Destroy()
				elseif d:IsA("SurfaceGui") and table.find(PALLET_GUI_NAMES, d.Name) then
					for _, child in ipairs(d:GetDescendants()) do
						if child:IsA("ImageLabel") then
							animLabels[child] = nil
						elseif child:IsA("Frame") and child.Name == EDGE_FRAME_NAME then
							sideFrames[child] = nil
						end
					end
					d:Destroy()
				end
			end
		end

		originals[model] = nil
	end

	local function revertAll()
		for model in pairs(originals) do
			revertModel(model)
		end
		table.clear(originals)
	end

	local function applyToModel(model)
		if not State.PalletCustomEnabled or palletUnloaded or not model or not model.Parent then
			return
		end

		snapshotOriginal(model)
		local snap = originals[model]

		local hasLoadedImg = (resolvedImageId ~= "")
		local hide = State.PalletTransparent and hasLoadedImg

		local mainPart = nil
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and not string.find(d.Name, "^_Tempo_") then
				local orig = snap.parts[d]
				if not orig then
					orig = { Color = d.Color, Transparency = d.Transparency }
					snap.parts[d] = orig
				end
				d.Color = State.PalletColor
				-- При загруженной картинке доска почти невидимая (0.95), сохраняя силуэт для Highlight
				d.Transparency = hide and 0.95 or orig.Transparency
				if not mainPart or d.Size.Magnitude > mainPart.Size.Magnitude then
					mainPart = d
				end
			end
		end
		if not mainPart then
			return
		end

		-- Свечение доски с картинкой (Highlight + мягкий PointLight вниз на землю)
		local customHL = model:FindFirstChild("_Tempo_PalletCustomHighlight")
		local customLight = mainPart:FindFirstChild("_Tempo_PalletCustomLight")
		if hasLoadedImg then
			mainPart.Transparency = State.PalletTransparent and 0.95 or (snap.parts[mainPart] and snap.parts[mainPart].Transparency or 0)

			if not customHL then
				customHL = Instance.new("Highlight")
				customHL.Name = "_Tempo_PalletCustomHighlight"
				customHL.Adornee = model
				customHL.DepthMode = Enum.HighlightDepthMode.Occluded
				customHL.Parent = model
			end
			customHL.Enabled = true
			customHL.FillColor = Color3.fromRGB(255, 185, 225)
			customHL.FillTransparency = 0.8
			customHL.OutlineColor = Color3.new(1, 1, 1)
			customHL.OutlineTransparency = 0.15

			if not customLight then
				customLight = Instance.new("PointLight")
				customLight.Name = "_Tempo_PalletCustomLight"
				customLight.Shadows = false
				customLight.Parent = mainPart
			end
			customLight.Enabled = true
			customLight.Brightness = 2
			customLight.Range = 8
			customLight.Color = Color3.fromRGB(255, 195, 230)
		else
			if customHL then
				customHL:Destroy()
			end
			if customLight then
				customLight:Destroy()
			end
		end

		local guis = {
			[GUI_NAME_TOP] = { face = Enum.NormalId.Top, frameOnly = false, obj = mainPart:FindFirstChild(GUI_NAME_TOP) },
			[GUI_NAME_BOTTOM] = { face = Enum.NormalId.Bottom, frameOnly = false, obj = mainPart:FindFirstChild(GUI_NAME_BOTTOM) },
			[GUI_NAME_FRAME_FRONT] = { face = Enum.NormalId.Front, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_FRONT) },
			[GUI_NAME_FRAME_BACK] = { face = Enum.NormalId.Back, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_BACK) },
			[GUI_NAME_FRAME_LEFT] = { face = Enum.NormalId.Left, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_LEFT) },
			[GUI_NAME_FRAME_RIGHT] = { face = Enum.NormalId.Right, frameOnly = true, obj = mainPart:FindFirstChild(GUI_NAME_FRAME_RIGHT) },
		}

		local anim = State.PalletAnim
		local shownImage = (anim and anim.frames and anim.frames[anim.index]) or resolvedImageId
		local bordersVisible = shouldShowBorders()

		for name, data in pairs(guis) do
			for _, d in ipairs(model:GetDescendants()) do
				if d.Name == name and d:IsA("SurfaceGui") and d ~= data.obj then
					d:Destroy()
				end
			end

			if not data.obj or not data.obj.Parent then
				data.obj = createSurfaceGui(data.face, name, data.frameOnly)
				data.obj.Parent = mainPart
			end

			if data.frameOnly then
				local frame = data.obj:FindFirstChild(EDGE_FRAME_NAME)
				if not frame then
					frame = Instance.new("Frame")
					frame.Name = EDGE_FRAME_NAME
					frame.Size = UDim2.new(1, 0, 1, 0)
					frame.BorderSizePixel = 0
					frame.Parent = data.obj
				end
				frame.BackgroundColor3 = currentEdgeColor()
				frame.BackgroundTransparency = bordersVisible and 0 or 1
				sideFrames[frame] = true
			else
				for _, d in ipairs(data.obj:GetDescendants()) do
					if d.Name == "CustomTextLabel" and d:IsA("TextLabel") then
						d.Text = State.PalletText
					elseif d.Name == IMAGE_NAME and d:IsA("ImageLabel") then
						if resolvedImageId ~= "" then
							d.Image = shownImage
							d.Visible = true
							if anim then
								animLabels[d] = true
							else
								animLabels[d] = nil
							end
						else
							d.Image = ""
							d.Visible = false
							animLabels[d] = nil
						end
					end
				end
			end
		end
	end

	local function stopAnim()
		if animConn then
			pcall(function()
				animConn:Disconnect()
			end)
			animConn = nil
		end
		if animTask then
			local running = coroutine.running()
			local t = animTask
			animTask = nil
			if t ~= running then
				pcall(task.cancel, t)
			end
		end
		table.clear(animLabels)
		table.clear(sideFrames)
	end

	local function collectAnimTargets()
		table.clear(animLabels)
		table.clear(sideFrames)
		if not currentContainer or not State.PalletAnim or not State.PalletCustomEnabled then
			return
		end

		for _, obj in ipairs(currentContainer:GetDescendants()) do
			if obj:IsA("ImageLabel") and obj.Name == IMAGE_NAME and resolvedImageId ~= "" then
				animLabels[obj] = true
			elseif obj:IsA("Frame") and obj.Name == EDGE_FRAME_NAME then
				sideFrames[obj] = true
			end
		end
	end

	local function setAnimFrame(i)
		local a = State.PalletAnim
		if not a or palletUnloaded or not State.PalletCustomEnabled then
			return
		end

		local count = #a.frames
		if count == 0 then
			return
		end
		i = ((i - 1) % count) + 1
		a.index = i

		local hasLiveLabel = false
		for label in pairs(animLabels) do
			if label.Parent then
				hasLiveLabel = true
				break
			else
				animLabels[label] = nil
			end
		end

		if not hasLiveLabel and resolvedImageId ~= "" then
			collectAnimTargets()
		end

		local img = a.frames[i]
		local col = (a.colors and a.colors[i]) or computedEdgeColor
		local bordersOn = shouldShowBorders()

		for label in pairs(animLabels) do
			if label.Parent then
				label.Image = img
			else
				animLabels[label] = nil
			end
		end

		for frame in pairs(sideFrames) do
			if frame.Parent then
				if bordersOn then
					frame.BackgroundColor3 = col
				end
			else
				sideFrames[frame] = nil
			end
		end
	end

	local function startAnim()
		local a = State.PalletAnim
		if not a or #a.frames < 2 or not State.PalletCustomEnabled or palletUnloaded then
			stopAnim()
			return
		end

		stopAnim()
		collectAnimTargets()

		local token = a
		animTask = task.spawn(function()
			while not palletUnloaded and State.PalletCustomEnabled and State.PalletAnim == token do
				local cur = State.PalletAnim
				if not cur or #cur.frames < 2 then
					break
				end

				local nextIdx = (cur.index % #cur.frames) + 1
				local delaySec = math.max(0.03, cur.delays[cur.index] or 0.1)
				task.wait(delaySec)

				if palletUnloaded or not State.PalletCustomEnabled or State.PalletAnim ~= token then
					break
				end
				setAnimFrame(nextIdx)
			end
			animTask = nil
		end)
	end

	local function scheduleModel(model)
		if pendingModels[model] then
			return
		end
		pendingModels[model] = true
		task.defer(function()
			pendingModels[model] = nil
			if not palletUnloaded and State.PalletCustomEnabled and model and model.Parent then
				applyToModel(model)
			end
		end)
	end

	local function refreshAllPallets()
		if not State.PalletCustomEnabled or palletUnloaded or not currentContainer then
			return
		end
		for _, obj in ipairs(currentContainer:GetDescendants()) do
			if isPalletModel(obj) and getPalletRoot(obj, currentContainer) == obj then
				applyToModel(obj)
			end
		end
		if State.PalletAnim and #State.PalletAnim.frames >= 2 and not animTask and not palletUnloaded then
			startAnim()
		end
	end

	local function disconnectPalletConnections()
		for _, conn in ipairs(palletConnections) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		table.clear(palletConnections)
	end

	local function bindActiveContainer(container)
		currentContainer = container
		refreshAllPallets()

		if container.DescendantAdded then
			table.insert(
				palletConnections,
				container.DescendantAdded:Connect(function(obj)
					if not State.PalletCustomEnabled or palletUnloaded then
						return
					end
					if obj:IsA("Model") or obj:IsA("BasePart") then
						local root = getPalletRoot(obj, container)
						if root then
							scheduleModel(root)
						end
					end
				end)
			)
		end

		if container.DescendantRemoving then
			table.insert(
				palletConnections,
				container.DescendantRemoving:Connect(function(obj)
					if originals[obj] then
						originals[obj] = nil
					end
				end)
			)
		end
	end

	local function connectContainer()
		connectToken += 1
		local myToken = connectToken

		disconnectPalletConnections()
		revertAll()
		currentContainer = nil

		if palletUnloaded or not State.PalletCustomEnabled then
			return
		end

		if State.PalletOnlyMine then
			local folderName = LocalPlayer.Name .. "SpawnedInToys"
			local existing = Workspace:FindFirstChild(folderName)
			if existing then
				bindActiveContainer(existing)
			end
			if Workspace.ChildAdded then
				table.insert(
					palletConnections,
					Workspace.ChildAdded:Connect(function(child)
						if palletUnloaded or not State.PalletCustomEnabled or myToken ~= connectToken then
							return
						end
						if child and child.Name == folderName then
							connectContainer()
						end
					end)
				)
			end
			if not existing then
				task.spawn(function()
					local waited = Workspace:WaitForChild(folderName, 5)
					if waited and not palletUnloaded and State.PalletCustomEnabled and myToken == connectToken and currentContainer == nil then
						bindActiveContainer(waited)
					end
				end)
			end
		else
			bindActiveContainer(Workspace)
		end
	end

	-- ------------------------------------------------------------------------
	-- 5. Асинхронная подготовка изображений и обёртки для WindUI
	-- ------------------------------------------------------------------------
	local function makeCtx(token)
		local ctx = {}
		local lastYield = os.clock()
		ctx.yield = function()
			if os.clock() - lastYield < 0.02 then
				return
			end
			task.wait()
			lastYield = os.clock()
			if palletUnloaded or token ~= imageToken then
				error("__cancel", 0)
			end
		end
		ctx.progress = function(text)
			if token == imageToken then
				emitPalletStatus(text, false)
			end
		end
		return ctx
	end

	local function guarded(fn, ...)
		local ok, a, b, c, d, e = pcall(fn, ...)
		if not ok then
			if tostring(a):find("__cancel", 1, true) then
				return "cancel"
			end
			return nil, tostring(a)
		end
		return a, b, c, d, e
	end

	local function clearPalletImageState()
		resolvedImageId = ""
		State.PalletAnim = nil
		hasCustomImage = false
		computedEdgeColor = Color3.fromRGB(255, 255, 255)
		stopAnim()
		currentRawImage.data, currentRawImage.ext, currentRawImage.id = nil, nil, nil
	end

	local function applyImageResult(res)
		stopAnim()
		resolvedImageId = res.asset or ""
		hasCustomImage = (resolvedImageId ~= "")
		State.PalletAnim = res.anim
		if res.anim then
			res.anim.index = 1
		end
		computedEdgeColor = res.color or Color3.fromRGB(150, 150, 150)
		if State.PalletCustomEnabled then
			refreshAllPallets()
			if res.anim and #res.anim.frames >= 2 then
				startAnim()
			end
		end
	end

	local function describeResult(res)
		if res.anim then
			return string.format("GIF · %d кадров · авто-цвет рамок", #res.anim.frames)
		end
		if res.color then
			return string.format(
				"OK · доминирующий цвет: %d, %d, %d",
				math.floor(res.color.R * 255 + 0.5),
				math.floor(res.color.G * 255 + 0.5),
				math.floor(res.color.B * 255 + 0.5)
			)
		end
		return "OK (" .. tostring(res.note or "без авто-цвета") .. ")"
	end

	SetPalletImage = function(url)
		local rawInput = tostring(url or "")
		State.PalletImageUrl = rawInput

		imageToken += 1
		local myToken = imageToken
		local ctx = makeCtx(myToken)

		local kind, value = parseInput(rawInput)
		if not kind then
			clearPalletImageState()
			if State.PalletCustomEnabled then
				refreshAllPallets()
			end
			if rawInput:match("%S") then
				emitPalletStatus("Не распознано: укажите ссылку PNG/JPG/GIF или Asset ID", true)
			else
				emitPalletStatus("Картинка очищена", false)
			end
			return
		end

		emitPalletStatus("Загрузка изображения...", false)

		task.spawn(function()
			local res, err, newData, newExt, newId = guarded(function()
				if kind == "content" then
					return { asset = value, note = "прямой контент Roblox" }
				elseif kind == "url" then
					ctx.progress("Скачивание по ссылке...")
					local data, e1 = fetchBytes(value)
					if not data then
						return nil, e1
					end
					local ext, why = detectExt(data)
					if not ext then
						return nil, why
					end
					local r, e2 = prepareFromBytes(data, ext, hashString(value), ctx)
					if not r then
						return nil, e2
					end
					return r, nil, data, ext, nil
				else
					local content = nil
					for _, candidate in ipairs({
						"rbxassetid://" .. value,
						"rbxthumb://type=Asset&id=" .. value .. "&w=420&h=420",
					}) do
						if testLoad(candidate) then
							content = candidate
							break
						end
					end
					if not content then
						return nil, "Ассет не загрузился (неверный ID или модерация)"
					end

					local r = { asset = content }
					ctx.progress("Анализ цвета ассета...")
					local bytes = fetchBytes("https://assetdelivery.roblox.com/v1/asset/?id=" .. value)
					local ext = bytes and detectExt(bytes) or nil
					if bytes and ext and ext ~= "gif" then
						r.color, r.note = dominantColor(bytes, ext, ctx)
						return r, nil, bytes, ext, value
					end
					r.note = "применён Roblox Asset ID"
					return r, nil, nil, nil, value
				end
			end)

			if res == "cancel" or palletUnloaded or myToken ~= imageToken then
				return
			end

			if res then
				currentRawImage.data, currentRawImage.ext, currentRawImage.id = newData, newExt, newId
				applyImageResult(res)
				emitPalletStatus(describeResult(res), false)
			else
				clearPalletImageState()
				if State.PalletCustomEnabled then
					refreshAllPallets()
				end
				emitPalletStatus(err or "Ошибка загрузки изображения", true)
			end
		end)
	end

	SetPalletText = function(text)
		State.PalletText = tostring(text or "")
		if State.PalletCustomEnabled then
			refreshAllPallets()
		end
	end

	SetPalletColor = function(color)
		if color ~= nil then
			State.PalletColor = color
		end
		if State.PalletCustomEnabled then
			refreshAllPallets()
		end
	end

	TogglePalletEnabled = function(bool)
		local enabled = (bool == true)
		State.PalletCustomEnabled = enabled

		if enabled then
			palletUnloaded = false
			connectContainer()
			if State.PalletImageUrl ~= "" and resolvedImageId == "" then
				SetPalletImage(State.PalletImageUrl)
			elseif State.PalletAnim and #State.PalletAnim.frames >= 2 then
				startAnim()
			end
		else
			connectToken += 1
			stopAnim()
			disconnectPalletConnections()
			currentContainer = nil
			revertAll()
		end
	end

	local function loadSavedFile(fileName)
		if not fileName or fileName == "" then
			return false, "Выберите файл из списка"
		end
		if not canReadFiles() then
			return false, "Экзекутор не поддерживает readfile/isfile"
		end

		imageToken += 1
		local myToken = imageToken
		local ctx = makeCtx(myToken)
		emitPalletStatus("Чтение " .. fileName .. "...", false)

		task.spawn(function()
			local path = IMAGE_FOLDER .. "/" .. fileName
			local okEx, exists = pcall(isfile, path)
			if not okEx or not exists then
				emitPalletStatus("Файл не найден: " .. fileName, true)
				return
			end
			local okRd, data = pcall(readfile, path)
			if not okRd or type(data) ~= "string" then
				emitPalletStatus("Не удалось прочитать файл", true)
				return
			end
			local ext, why = detectExt(data)
			if not ext then
				emitPalletStatus(why or "Неподдерживаемый файл", true)
				return
			end
			local res, err = guarded(prepareFromBytes, data, ext, hashString(data) .. "_" .. #data, ctx)
			if res == "cancel" or palletUnloaded or myToken ~= imageToken then
				return
			end
			if not res then
				emitPalletStatus(err or "Ошибка декодирования файла", true)
				return
			end
			currentRawImage.data, currentRawImage.ext, currentRawImage.id = data, ext, nil
			applyImageResult(res)
			emitPalletStatus("Загружено: " .. fileName .. " · " .. describeResult(res), false)
		end)
		return true
	end

	local function resetPalletDefaults()
		imageToken += 1
		State.PalletImageUrl = ""
		State.PalletText = ""
		State.PalletColor = DEFAULT_PALLET_COLOR
		State.PalletTransparent = true
		State.PalletBorders = true
		clearPalletImageState()
		if State.PalletCustomEnabled then
			refreshAllPallets()
		end
		emitPalletStatus("Сброшено к стандартным параметрам", false)
	end

	local function unloadPalletModule()
		palletUnloaded = true
		imageToken += 1
		connectToken += 1
		State.PalletCustomEnabled = false
		stopAnim()
		disconnectPalletConnections()
		currentContainer = nil
		pcall(revertAll)
	end

	PalletCustomizerAPI = {
		RefreshAll = refreshAllPallets,
		RevertAll = revertAll,
		ConnectContainer = connectContainer,
		SaveImage = saveImageToDisk,
		LoadFile = loadSavedFile,
		ListImages = listImages,
		ResetDefaults = resetPalletDefaults,
		Unload = unloadPalletModule,
		CanCustomAsset = canCustomAsset,
		IsModelCustomized = function(model)
			return originals[model] ~= nil
		end,
		SetStatusListener = function(fn)
			statusCallback = fn
		end,
		GetLastStatus = function()
			return lastStatusText
		end,
	}
end)()

-- ============================================================================
-- 13. ПОСТРОЕНИЕ ОКНА, СЕКЦИЙ И КОНФИГ-СИСТЕМЫ WINDUI
-- ============================================================================
local Window = WindUI:CreateWindow({
	Title = "Tempo Visuals",
	Author = "FTAP Visual Suite • Tempo Edition",
	Folder = "TempoVisuals",
	Icon = "lucide:sparkles",
	Theme = "Tempo Aurora",
	Size = UDim2.fromOffset(700, 520),
	Transparent = true,
	Resizable = true,
	NewElements = true,
	HideSearchBar = false,
	SideBarWidth = 205,

	User = {
		Enabled = true,
		Anonymous = false,
	},

	OpenButton = {
		Title = "Tempo",
		Icon = "lucide:sparkles",
		CornerRadius = UDim.new(1, 0),
		StrokeThickness = 2,
		Enabled = true,
		Draggable = true,
		OnlyMobile = false,
		Scale = 0.85,
		Color = ColorSequence.new(
			Color3.fromHex("#7C3AED"),
			Color3.fromHex("#06B6D4")
		),
	},

	Topbar = {
		Height = 44,
		ButtonsType = "Mac",
	},
})

Window:Tag({
	Title = IsFTAP and "FTAP • Ready" or "Universal Mode",
	Icon = "lucide:gamepad-2",
	Color = IsFTAP and Color3.fromHex("#10B981") or Color3.fromHex("#38BDF8"),
})

Window:Tag({
	Title = "v3.0 • Atmosphere Studio",
	Icon = "lucide:sparkles",
	Color = Color3.fromHex("#7C3AED"),
})

-- Группы боковой панели и вкладки
local SecStudio = Window:Section({ Title = "Atmosphere Studio" })
local SecGameplay = Window:Section({ Title = "Gameplay & World" })
local SecSystem = Window:Section({ Title = "System & Configs" })

local Tabs = {
	Presets = SecStudio:Tab({
		Title = "Presets",
		Icon = "lucide:wand-sparkles",
		IconColor = Color3.fromHex("#A78BFA"),
		IconShape = "Square",
		Border = true,
	}),
	Visuals = SecStudio:Tab({
		Title = "Visuals",
		Icon = "lucide:sun-moon",
		IconColor = Color3.fromHex("#38BDF8"),
		IconShape = "Square",
		Border = true,
	}),
	Player = SecGameplay:Tab({
		Title = "Player",
		Icon = "lucide:user-check",
		IconColor = Color3.fromHex("#34D399"),
		IconShape = "Square",
		Border = true,
	}),
	MapGrab = SecGameplay:Tab({
		Title = "Map & Grab",
		Icon = "lucide:zap",
		IconColor = Color3.fromHex("#F472B6"),
		IconShape = "Square",
		Border = true,
	}),
	CameraHUD = SecGameplay:Tab({
		Title = "Camera & HUD",
		Icon = "lucide:camera",
		IconColor = Color3.fromHex("#22D3EE"),
		IconShape = "Square",
		Border = true,
	}),
	Configs = SecSystem:Tab({
		Title = "Configs",
		Icon = "lucide:folder-cog",
		IconColor = Color3.fromHex("#FBBF24"),
		IconShape = "Square",
		Border = true,
	}),
	Settings = SecSystem:Tab({
		Title = "Settings",
		Icon = "lucide:settings",
		IconColor = Color3.fromHex("#94A3B8"),
		IconShape = "Square",
		Border = true,
	}),
}

local RegisteredColorpickers = {}
local RegisteredUIControls = {}
local IsSyncingConfigUI = false

local function addColorpicker(parent, cfg)
	local origCb = cfg.Callback
	local wrappedCfg = {}
	for k, v in pairs(cfg) do
		wrappedCfg[k] = v
	end
	if type(origCb) == "function" then
		wrappedCfg.Callback = function(...)
			if IsSyncingConfigUI then
				return
			end
			return origCb(...)
		end
	end
	local el = parent:Colorpicker(wrappedCfg)
	if cfg.Flag then
		RegisteredColorpickers[cfg.Flag] = { Element = el, Callback = origCb }
		RegisteredUIControls[cfg.Flag] = { Kind = "Colorpicker", Element = el }
	end
	return el
end

-- Фикс выпадающего списка WindUI + регистрация UI-элементов для синхронизации Configs
;(function()
	local activeCloseFn = nil

	local function createPatchedDropdown(container, origDropdown, cfg)
		cfg = cfg or {}
		local isMulti = (cfg.Multi == true)
		local origCallback = cfg.Callback
		local initializing = true
		local refreshing = false
		local stateToken = 0
		local dd = nil
		local ui = nil
		local listFrame = nil
		local innerMenu = nil
		local hookedTabs = setmetatable({}, { __mode = "k" })

		local function forceCloseList()
			stateToken += 1
			if activeCloseFn == forceCloseList then
				activeCloseFn = nil
			end
			if type(dd) == "table" then
				dd.Opened = false
			end
			if listFrame then
				listFrame.Visible = false
				pcall(function()
					listFrame.Active = false
				end)
			end
			if innerMenu and innerMenu ~= listFrame then
				innerMenu.Visible = false
			end
			if ui and ui.Dropdown then
				pcall(function()
					for _, desc in ipairs(ui.Dropdown:GetDescendants()) do
						if desc:IsA("ImageLabel") and desc.Rotation ~= 0 then
							desc.Rotation = 0
						end
					end
				end)
			end
		end

		local patchedCfg = {}
		for k, v in pairs(cfg) do
			patchedCfg[k] = v
		end
		patchedCfg.Callback = function(...)
			if not isMulti and not initializing and not refreshing then
				if listFrame then
					listFrame.Visible = false
				end
				forceCloseList()
			end
			if IsSyncingConfigUI then
				return
			end
			if type(origCallback) == "function" then
				return origCallback(...)
			end
		end

		dd = origDropdown(container, patchedCfg)
		initializing = false

		if type(dd) ~= "table" then
			return dd
		end

		if type(cfg.Flag) == "string" then
			RegisteredUIControls[cfg.Flag] = { Kind = "Dropdown", Element = dd }
		end

		ui = type(dd.UIElements) == "table" and dd.UIElements or nil
		listFrame = ui and (ui.MenuCanvas or ui.Menu) or nil
		innerMenu = ui and ui.Menu or nil

		local function bindItemButtons()
			if type(dd.Tabs) ~= "table" then
				return
			end
			for _, tabEntry in pairs(dd.Tabs) do
				local tabBtn = type(tabEntry) == "table"
					and type(tabEntry.UIElements) == "table"
					and tabEntry.UIElements.TabItem
				if tabBtn and not hookedTabs[tabBtn] then
					hookedTabs[tabBtn] = true
					pcall(function()
						tabBtn.MouseButton1Click:Connect(function()
							if not isMulti then
								if listFrame then
									listFrame.Visible = false
								end
								forceCloseList()
								task.defer(forceCloseList)
							end
						end)
					end)
				end
			end
		end

		local menuMod = type(dd.DropdownMenu) == "table" and dd.DropdownMenu or nil
		local origOpen = (menuMod and menuMod.Open) or dd.Open
		local origRefresh = (menuMod and menuMod.Refresh) or dd.Refresh

		local function toggledOpen(self, ...)
			if dd.Locked then
				return
			end
			-- При клике на кнопку выбора: listFrame.Visible = not listFrame.Visible
			local nextVisible
			if listFrame then
				nextVisible = not listFrame.Visible
			else
				nextVisible = not (dd.Opened == true)
			end

			if not nextVisible then
				if listFrame then
					listFrame.Visible = false
				end
				forceCloseList()
				return
			end

			if activeCloseFn and activeCloseFn ~= forceCloseList then
				pcall(activeCloseFn)
			end
			activeCloseFn = forceCloseList

			stateToken += 1
			local tok = stateToken
			if type(origOpen) == "function" then
				origOpen(menuMod or self or dd, ...)
			end
			dd.Opened = true
			if listFrame then
				listFrame.Visible = true
				pcall(function()
					listFrame.Active = true
				end)
			end
			if innerMenu then
				innerMenu.Visible = true
			end

			task.delay(0.12, function()
				if stateToken ~= tok then
					dd.Opened = false
					if listFrame then
						listFrame.Visible = false
					end
				end
			end)
		end

		local function immediateClose()
			if listFrame then
				listFrame.Visible = false
			end
			forceCloseList()
		end

		local function wrappedRefresh(self, ...)
			refreshing = true
			local ok, res = pcall(function(...)
				if type(origRefresh) == "function" then
					return origRefresh(menuMod or self or dd, ...)
				end
				return nil
			end, ...)
			refreshing = false
			bindItemButtons()
			forceCloseList()
			if not ok then
				error(res)
			end
			return res
		end

		if menuMod then
			menuMod.Open = toggledOpen
			menuMod.Close = immediateClose
			if type(origRefresh) == "function" then
				menuMod.Refresh = wrappedRefresh
			end
		end
		dd.Open = toggledOpen
		dd.Close = immediateClose
		if type(origRefresh) == "function" then
			dd.Refresh = wrappedRefresh
		end

		bindItemButtons()
		return dd
	end

	local function wrapControlMethod(container, kind)
		if type(container[kind]) ~= "function" then
			return
		end
		local origMethod = container[kind]
		container[kind] = function(self, cfg)
			cfg = cfg or {}
			local origCb = cfg.Callback
			local wrappedCfg = {}
			for k, v in pairs(cfg) do
				wrappedCfg[k] = v
			end
			if type(origCb) == "function" then
				wrappedCfg.Callback = function(...)
					if IsSyncingConfigUI then
						return
					end
					return origCb(...)
				end
			end
			local el = origMethod(self, wrappedCfg)
			if type(cfg.Flag) == "string" and type(el) == "table" then
				RegisteredUIControls[cfg.Flag] = { Kind = kind, Element = el }
			end
			return el
		end
	end

	local patchedContainers = setmetatable({}, { __mode = "k" })
	local function patchContainer(container)
		if type(container) ~= "table" or patchedContainers[container] then
			return container
		end
		patchedContainers[container] = true

		if type(container.Dropdown) == "function" then
			local origDropdown = container.Dropdown
			container.Dropdown = function(self, cfg)
				return createPatchedDropdown(self, origDropdown, cfg)
			end
		end

		for _, ctrlKind in ipairs({ "Toggle", "Slider", "Input" }) do
			wrapControlMethod(container, ctrlKind)
		end

		for _, subName in ipairs({ "Section", "Group", "HStack", "VStack" }) do
			if type(container[subName]) == "function" then
				local origSub = container[subName]
				container[subName] = function(self, cfg)
					local sub = origSub(self, cfg)
					return patchContainer(sub)
				end
			end
		end

		return container
	end

	for _, tab in pairs(Tabs) do
		patchContainer(tab)
	end
end)()

-- ============================================================================
-- 14. ФУНКЦИИ ПОЛНОГО СБРОСА, СЕРИАЛИЗАЦИИ STATE И СИСТЕМЫ КОНФИГОВ (JSON)
-- ============================================================================
local function resetAllVisuals()
	State.TimeCycleEnabled = false
	State.TimeCycle = false
	State.SeasonsEnabled = false
	State.AutoSeasonCycle = false
	State.AutoWeather = false
	CurrentRainDim = 0
	restoreOriginalLighting()

	State.CloudsHideAll = false
	State.LowCloudsEnabled = false
	syncLowCloudsLayer()

	State.WeatherEnabled = false
	syncWeatherEngine()
	State.AmbientParticlesEnabled = false
	SpawnAmbientParticles(false)

	State.WetMapEnabled = false
	applyWetMapShader()

	State.DynamicWaterEnabled = false
	applyDynamicTerrainWater()

	State.NonSwimmableWater = false
	applyNonSwimmableWater()

	State.VignetteEnabled = false
	State.ScreenFilterEnabled = false
	updateScreenSpaceShaders()

	State.MapTheme = "Оригинал (Стандарт)"
	State.OceanCustom = false
	State.PoisonCustom = false
	State.MapNeonAccents = false
	restorePartCache(SavedSeasonParts)
	restorePartCache(SavedMapParts)
	restorePartCache(SavedOceanParts)
	restorePartCache(SavedPoisonParts)
	restorePartCache(NeonAccentParts)

	State.GrabEnabled = false
	State.GrabWindEnabled = false
	State.GrabTargetHighlight = false
	State.GrabSnapBurst = false
	State.WindSoundEnabled = false
	State.SnapSoundEnabled = false
	if ActiveGrabFX and ActiveGrabFX.StopAndClearWindSound then
		ActiveGrabFX.StopAndClearWindSound()
	end
	clearGrabFX(true, true)

	TogglePalletEnabled(false)

	State.VoidEffectEnabled = false
	clearVoidProximityEffect()

	State.WingsEnabled = false
	State.HaloEnabled = false
	State.ChinaHatEnabled = false
	State.OrbsEnabled = false
	State.AuraEnabled = false
	State.TrailsEnabled = false
	State.JumpWaveEnabled = false
	State.JumpRingsEnabled = false
	if CosmeticObjects.ActiveJumpRings then
		for i = 1, #CosmeticObjects.ActiveJumpRings do
			local item = CosmeticObjects.ActiveJumpRings[i]
			if item and item.Part then
				safeDestroy(item.Part)
			end
		end
		table.clear(CosmeticObjects.ActiveJumpRings)
	end
	State.GhostTrailEnabled = false
	for i = 1, #ActiveGhosts do
		safeDestroy(ActiveGhosts[i])
	end
	table.clear(ActiveGhosts)
	State.FootstepRipples = false
	State.IdleVFXEnabled = false
	State.ElementalFootstepsEnabled = false
	if CosmeticObjects.ClearIdleAndFootstepVFX then
		CosmeticObjects.ClearIdleAndFootstepVFX()
	end
	State.SelfChamsEnabled = false
	restoreSelfChams()
	rebuildCosmetics()

	State.ChamsEnabled = false
	State.NametagsEnabled = false
	State.PalletGlowEnabled = false
	State.PCLDEnabled = false
	for plr in pairs(PlayerVisuals) do
		clearPlayerVisual(plr)
	end
	clearAllPallets()
	clearAllPCLD()

	if State.FPSBoost then
		State.FPSBoost = false
		applyFPSBoost(false)
	end

	State.DisableRagdollBlur = false
	restoreRagdollBlurs()
	State.OptifineZoomEnabled = false
	IsOptifineZooming = false
	restoreLockedCameraZoomDist()
	State.SpeedLinesActive = false
	if SpeedLinesUI then
		SpeedLinesUI.ImageTransparency = 1
	end
	State.CustomFOV = false
	CurrentSmoothFOV = OriginalCamera.FieldOfView
	State.UnlockZoom = false
	State.StretchEnabled = false
	State.CinemaBars = false
	State.CrosshairEnabled = false
	UserInputService.MouseIconEnabled = true
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera.FieldOfView = OriginalCamera.FieldOfView
	end
	LocalPlayer.CameraMaxZoomDistance = OriginalCamera.MaxZoom
	updateCinemaBars()
end

local function fullDestroy()
	resetAllVisuals()
	if PalletCustomizerAPI and PalletCustomizerAPI.Unload then
		pcall(PalletCustomizerAPI.Unload)
	end
	for _, conn in ipairs(Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	Connections = {}
	for _, inst in ipairs(CreatedInstances) do
		safeDestroy(inst)
	end
	CreatedInstances = {}
	safeDestroy(OverlayGui)
	safeDestroy(AdornFolder)
	pcall(function()
		Window:Destroy()
	end)
	if GlobalEnv.__TempoVisualsCleanup == fullDestroy then
		GlobalEnv.__TempoVisualsCleanup = nil
	end
end

GlobalEnv.__TempoVisualsCleanup = fullDestroy

-- Снимок эталонного State до инициализации элементов вкладок
;(function()
	local snap = {}
	for k, v in pairs(State) do
		if k ~= "PalletAnim" then
			if typeof(v) == "Color3" or (type(v) == "table" and type(v.R) == "number" and type(v.G) == "number" and type(v.B) == "number") then
				snap[k] = Color3.new(v.R, v.G, v.B)
			else
				snap[k] = v
			end
		end
	end
	RegisteredUIControls.__DefaultState = snap
end)()

-- ============================================================================
-- ВКЛАДКА 1: PRESETS (ПРЕСЕТЫ ОСВЕЩЕНИЯ И ВИТРИНА QUICK SCENES GRID)
-- ============================================================================
;(function()
	local T = Tabs.Presets

	local secPresetMain = T:Section({
		Title = "Atmosphere Presets (40+)",
		Icon = "lucide:wand-sparkles",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	-- Полный категоризированный список пресетов ([Day], [Night], [Weather], [Retro], [Cyber], [Nature])
	local presetNames = {}
	local seenPresets = {}
	for _, name in ipairs(TempoEffects.PresetOrder) do
		if name == "Стандарт (Сброс)" or PRESETS[name] then
			table.insert(presetNames, name)
			seenPresets[name] = true
		end
	end
	local extraPresets = {}
	for name in pairs(PRESETS) do
		if not seenPresets[name] then
			table.insert(extraPresets, name)
		end
	end
	table.sort(extraPresets)
	for _, name in ipairs(extraPresets) do
		table.insert(presetNames, name)
	end

	local syncingPresetDropdown = false
	local tileStrokesByPreset = {}

	local function refreshQuickSceneHighlight(activeName)
		local resolved = TempoEffects.ResolvePresetName(activeName)
		for presetKey, stroke in pairs(tileStrokesByPreset) do
			if stroke and stroke.Parent then
				local isSelected = (presetKey == resolved)
				stroke.Thickness = isSelected and 1.8 or 1.0
				stroke.Transparency = isSelected and 0.12 or 0.78
			end
		end
	end

	local PresetDropdown = secPresetMain:Dropdown({
		Flag = "ActivePreset",
		Title = "Выбор пресета атмосферы",
		Desc = "40 сцен по категориям: [Day], [Night], [Weather], [Retro], [Cyber], [Nature]",
		Values = presetNames,
		Value = "Стандарт (Сброс)",
		SearchBarEnabled = true,
		Callback = function(selected)
			if syncingPresetDropdown then
				return
			end
			local resolved = TempoEffects.ResolvePresetName(selected)
			applyPreset(resolved)
			refreshQuickSceneHighlight(resolved)
			WindUI:Notify({
				Title = "Пресет применён",
				Content = "Активна атмосфера: " .. tostring(resolved),
				Icon = "lucide:sparkles",
				Duration = 3,
			})
		end,
	})

	secPresetMain:Toggle({
		Flag = "SmoothPresetTransition",
		Title = "Плавный переход освещения (Tween)",
		Desc = "Мягкая анимация смены яркости, времени суток и оттенков",
		Value = true,
		Callback = function(v)
			State.SmoothPresetTransition = v
		end,
	})

	local secQuickScenes = T:Section({
		Title = "Quick Scenes • Витрина сцен",
		Icon = "lucide:sparkles",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	-- Витрина 12 топовых сцен (сетка 3×4 с цветными градиентами и иконками)
	local quickScenes = {
		{
			Title = "Vibecode Pink",
			Tag = "Pink Galaxy • Particles",
			Preset = "[Retro] Vibecode Pink",
			Icon = "lucide:heart",
			GradA = "#DB2777",
			GradB = "#9333EA",
		},
		{
			Title = "Tempo Aurora",
			Tag = "Northern Lights",
			Preset = "[Night] Tempo Aurora",
			Icon = "lucide:sparkles",
			GradA = "#6D28D9",
			GradB = "#0284C7",
		},
		{
			Title = "Sakura Dream",
			Tag = "Blossom Petals",
			Preset = "[Nature] Sakura Dream",
			Icon = "lucide:flower-2",
			GradA = "#EC4899",
			GradB = "#F472B6",
		},
		{
			Title = "Cyberpunk",
			Tag = "Neon Midnight",
			Preset = "[Cyber] Neon City",
			Icon = "lucide:zap",
			GradA = "#0891B2",
			GradB = "#7C3AED",
		},
		{
			Title = "Winter Frost",
			Tag = "Crisp Snowfall",
			Preset = "[Weather] Winter Frost",
			Icon = "lucide:snowflake",
			GradA = "#2563EB",
			GradB = "#38BDF8",
		},
		{
			Title = "Sunset",
			Tag = "Inari Horizon",
			Preset = "[Day] Sunset Inari",
			Icon = "lucide:sunset",
			GradA = "#EA580C",
			GradB = "#DB2777",
		},
		{
			Title = "Vaporwave 80s",
			Tag = "Pink Synth 80s",
			Preset = "[Retro] Vaporwave 80s",
			Icon = "lucide:radio",
			GradA = "#D946EF",
			GradB = "#6366F1",
		},
		{
			Title = "Golden Hour",
			Tag = "Warm Sunlit",
			Preset = "[Day] Golden Hour",
			Icon = "lucide:sun",
			GradA = "#D97706",
			GradB = "#E11D48",
		},
		{
			Title = "Pacific Coast",
			Tag = "Ocean Breeze",
			Preset = "[Day] Pacific Coast",
			Icon = "lucide:compass",
			GradA = "#0284C7",
			GradB = "#14B8A6",
		},
		{
			Title = "Midnight City",
			Tag = "Starlit Skyline",
			Preset = "[Night] Midnight City",
			Icon = "lucide:moon-star",
			GradA = "#1D4ED8",
			GradB = "#4338CA",
		},
		{
			Title = "Deep Ocean",
			Tag = "Abyssal Cyan",
			Preset = "[Nature] Deep Ocean",
			Icon = "lucide:waves",
			GradA = "#0369A1",
			GradB = "#0D9488",
		},
		{
			Title = "Pastel Dream",
			Tag = "Cotton Sky",
			Preset = "[Day] Pastel Dream",
			Icon = "lucide:palette",
			GradA = "#9333EA",
			GradB = "#EC4899",
		},
	}

	local function styleShowcaseTile(tileBtn, sc)
		pcall(function()
			local frame = tileBtn and tileBtn.ElementFrame
			if not frame then
				return
			end
			local colA = Color3.fromHex(sc.GradA)
			local colB = Color3.fromHex(sc.GradB)

			frame.AutomaticSize = Enum.AutomaticSize.None
			frame.Size = UDim2.new(frame.Size.X.Scale, frame.Size.X.Offset, 0, 58)
			if frame:IsA("ImageButton") or frame:IsA("ImageLabel") then
				frame.ImageColor3 = Color3.fromRGB(255, 255, 255)
				frame.ImageTransparency = 0.04
			else
				frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				frame.BackgroundTransparency = 0.04
			end

			local oldGrad = frame:FindFirstChild("_TempoTileGradient")
			if oldGrad then
				oldGrad:Destroy()
			end
			local grad = Instance.new("UIGradient")
			grad.Name = "_TempoTileGradient"
			grad.Rotation = 35
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, colA),
				ColorSequenceKeypoint.new(1, colB),
			})
			grad.Parent = frame

			local oldStroke = frame:FindFirstChild("_TempoTileStroke")
			if oldStroke then
				oldStroke:Destroy()
			end
			local stroke = Instance.new("UIStroke")
			stroke.Name = "_TempoTileStroke"
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Color = Color3.fromRGB(255, 255, 255)
			stroke.Thickness = 1.0
			stroke.Transparency = 0.78
			stroke.Parent = frame
			tileStrokesByPreset[sc.Preset] = stroke

			for _, descInst in ipairs(frame:GetDescendants()) do
				if descInst:IsA("TextLabel") then
					descInst.TextWrapped = false
					descInst.TextTruncate = Enum.TextTruncate.AtEnd
					if descInst.Text == sc.Title then
						descInst.TextSize = 13
						descInst.TextColor3 = Color3.fromRGB(255, 255, 255)
					elseif descInst.Text == sc.Tag then
						descInst.TextSize = 11
						descInst.TextColor3 = Color3.fromRGB(240, 244, 255)
						descInst.TextTransparency = 0.16
					end
				end
			end
		end)
	end

	local COLUMNS_PER_ROW = 3
	for rowStart = 1, #quickScenes, COLUMNS_PER_ROW do
		local rowContainer = (type(secQuickScenes.Group) == "function") and secQuickScenes:Group() or secQuickScenes
		if rowContainer ~= secQuickScenes then
			pcall(function()
				if rowContainer.ElementFrame then
					rowContainer.ElementFrame.AutomaticSize = Enum.AutomaticSize.None
					rowContainer.ElementFrame.Size = UDim2.new(1, 0, 0, 58)
				end
			end)
		end

		for colIdx = 0, COLUMNS_PER_ROW - 1 do
			local sc = quickScenes[rowStart + colIdx]
			if sc then
				local tileBtn = rowContainer:Button({
					Title = sc.Title,
					Desc = sc.Tag,
					Icon = sc.Icon,
					Size = "Small",
					Color = Color3.fromHex(sc.GradA),
					Callback = function()
						syncingPresetDropdown = true
						pcall(function()
							PresetDropdown:Select(sc.Preset)
						end)
						syncingPresetDropdown = false

						applyPreset(sc.Preset)
						refreshQuickSceneHighlight(sc.Preset)
						WindUI:Notify({
							Title = "Quick Scene: " .. sc.Title,
							Content = "Активна сцена: " .. sc.Preset,
							Icon = sc.Icon,
							Duration = 2.5,
						})
					end,
				})
				styleShowcaseTile(tileBtn, sc)
			end
		end
	end

	secQuickScenes:Divider()
	secQuickScenes:Button({
		Title = "Сбросить освещение к стандарту FTAP",
		Icon = "lucide:rotate-ccw",
		Justify = "Center",
		Callback = function()
			syncingPresetDropdown = true
			pcall(function()
				PresetDropdown:Select("Стандарт (Сброс)")
			end)
			syncingPresetDropdown = false
			refreshQuickSceneHighlight("Стандарт (Сброс)")
			restoreOriginalLighting()
			WindUI:Notify({
				Title = "Освещение сброшено",
				Content = "Восстановлены стандартные настройки карты FTAP",
				Icon = "lucide:check",
				Duration = 3,
			})
		end,
	})
end)()

-- ============================================================================
-- ВКЛАДКА 2: VISUALS (LIGHTING, WEATHER & TIME, CLOUDS & SKYBOX, POST-EFFECTS)
-- ============================================================================
;(function()
	local T = Tabs.Visuals

	-- 1. Lighting
	local secLighting = T:Section({
		Title = "Lighting",
		Icon = "lucide:sun",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secLighting:Toggle({
		Flag = "CustomLighting",
		Title = "Ручное управление освещением",
		Desc = "Позволяет тонко настраивать свет и время суток вручную",
		Value = false,
		Callback = function(v)
			State.CustomLighting = v
			if v then
				syncLightingProperties(false)
			elseif State.ActivePreset == "Стандарт (Сброс)" then
				restoreOriginalLighting()
			end
		end,
	})

	secLighting:Toggle({
		Flag = "Fullbright",
		Title = "Fullbright (Полная яркость без теней)",
		Value = false,
		Callback = function(v)
			State.Fullbright = v
			if v then
				syncLightingProperties(false)
			else
				if State.CustomLighting or State.ActivePreset ~= "Стандарт (Сброс)" then
					syncLightingProperties(false)
				else
					restoreOriginalLighting()
				end
			end
		end,
	})

	secLighting:Toggle({
		Flag = "NoFog",
		Title = "Убрать туман (No Fog)",
		Value = false,
		Callback = function(v)
			State.NoFog = v
			if v then
				Lighting.FogEnd = 1000000
			elseif State.FogDensityManual or State.FogColorManual or State.ActivePreset ~= "Стандарт (Сброс)" or State.CustomLighting then
				updateFog()
			else
				Lighting.FogEnd = OriginalLighting.FogEnd
			end
		end,
	})

	secLighting:Toggle({
		Flag = "GlobalShadows",
		Title = "Глобальные тени (Global Shadows)",
		Value = State.GlobalShadows,
		Callback = function(v)
			State.GlobalShadows = v
			Lighting.GlobalShadows = v
		end,
	})
	secLighting:Divider()
	LiveUIRefs.Brightness = secLighting:Slider({
		Flag = "Brightness",
		Title = "Яркость солнца (Brightness)",
		Step = 0.1,
		Value = { Min = 0, Max = 8, Default = 2.0 },
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.Brightness = tonumber(v) or 2
			if State.CustomLighting then
				Lighting.Brightness = State.Brightness
			end
		end,
	})

	LiveUIRefs.Exposure = secLighting:Slider({
		Flag = "Exposure",
		Title = "Экспозиция (Exposure)",
		Step = 0.05,
		Value = { Min = -2, Max = 2, Default = 0 },
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.Exposure = tonumber(v) or 0
			if State.CustomLighting then
				Lighting.ExposureCompensation = State.Exposure
			end
		end,
	})

	secLighting:Slider({
		Flag = "ShadowSoftness",
		Title = "Мягкость теней",
		Step = 0.05,
		Value = { Min = 0, Max = 1, Default = 0.2 },
		Callback = function(v)
			State.ShadowSoftness = tonumber(v) or 0.2
			if State.CustomLighting then
				Lighting.ShadowSoftness = State.ShadowSoftness
			end
		end,
	})

	secLighting:Dropdown({
		Flag = "LightingTech",
		Title = "Технология рендера теней и света (RTX Engine)",
		Desc = "Future включает динамические локальные тени и глянцевые блики",
		Values = {
			"Стандарт игры",
			"Future (RTX Свет и Блики)",
			"ShadowMap (Чёткие тени)",
			"Voxel (Мягкий свет)",
			"Compatibility (Макс. FPS)",
		},
		Value = "Стандарт игры",
		Callback = function(v)
			State.LightingTech = v
			applyLightingTechnology(v)
		end,
	})

	secLighting:Slider({
		Flag = "EnvDiffuse",
		Title = "Отражение неба на объектах (Diffuse PBR)",
		Step = 0.05,
		Value = { Min = 0, Max = 1, Default = 0.5 },
		Callback = function(v)
			State.EnvDiffuse = tonumber(v) or 0.5
			Lighting.EnvironmentDiffuseScale = State.EnvDiffuse
		end,
	})

	secLighting:Slider({
		Flag = "EnvSpecular",
		Title = "Зеркальные блики поверхностей (Specular PBR)",
		Step = 0.05,
		Value = { Min = 0, Max = 1, Default = 0.5 },
		Callback = function(v)
			State.EnvSpecular = tonumber(v) or 0.5
			Lighting.EnvironmentSpecularScale = State.EnvSpecular
		end,
	})

	secLighting:Toggle({
		Flag = "WetMapEnabled",
		Title = "Шейдер мокрой карты / RTX-отражений (Wet Surfaces)",
		Desc = "Дороги и поверхности FTAP красиво отражают небо, тучи и неон",
		Value = false,
		Callback = function(v)
			State.WetMapEnabled = v
			applyWetMapShader()
		end,
	})

	secLighting:Slider({
		Flag = "WetMapReflectance",
		Title = "Сила глянцевых отражений карты",
		Step = 0.02,
		Value = { Min = 0.04, Max = 0.65, Default = 0.28 },
		Callback = function(v)
			State.WetMapReflectance = tonumber(v) or 0.28
			if State.WetMapEnabled then
				applyWetMapShader()
			end
		end,
	})

	addColorpicker(secLighting, {
		Flag = "Ambient",
		Title = "Цвет внутренних теней (Ambient)",
		Default = State.Ambient,
		Callback = function(c)
			State.Ambient = c
			if State.CustomLighting then
				Lighting.Ambient = c
			end
		end,
	})

	addColorpicker(secLighting, {
		Flag = "OutdoorAmbient",
		Title = "Уличный рассеянный свет (OutdoorAmbient)",
		Default = State.OutdoorAmbient,
		Callback = function(c)
			State.OutdoorAmbient = c
			if State.CustomLighting then
				Lighting.OutdoorAmbient = c
			end
		end,
	})

	addColorpicker(secLighting, {
		Flag = "ColorShiftTop",
		Title = "Верхний солнечный оттенок (ColorShift Top)",
		Default = State.ColorShiftTop,
		Callback = function(c)
			State.ColorShiftTop = c
			if State.CustomLighting then
				Lighting.ColorShift_Top = c
			end
		end,
	})

	-- 1B. Fog Controller (Регулятор тумана)
	local secFog = T:Section({
		Title = "Fog Controller (Туман)",
		Icon = "lucide:cloud-sun",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	local fogDensitySlider = secFog:Slider({
		Flag = "FogEndDistance",
		Title = "Плотность тумана",
		Desc = "Дальность границы тумана (Lighting.FogEnd от 100 до 5000)",
		Step = 50,
		Value = { Min = 100, Max = 5000, Default = State.FogEndDistance },
		Callback = function(v)
			if IsSyncingConfigUI then
				return
			end
			State.FogEndDistance = math.clamp(tonumber(v) or 3000, 100, 5000)
			State.FogDensityManual = true
			State.NoFog = false
			updateFog()
		end,
	})

	local fogColorPicker = addColorpicker(secFog, {
		Flag = "FogColorOverride",
		Title = "Цвет тумана",
		Desc = "Окраска тумана (Lighting.FogColor)",
		Default = State.FogColorOverride,
		Callback = function(c)
			State.FogColorOverride = c
			State.FogColorManual = true
			State.NoFog = false
			updateFog()
		end,
	})

	secFog:Button({
		Title = "Сбросить ручной туман",
		Icon = "lucide:rotate-ccw",
		Justify = "Center",
		Callback = function()
			State.FogDensityManual = false
			State.FogColorManual = false
			State.FogEndDistance = 3000
			State.FogColorOverride = Color3.fromRGB(200, 200, 200)
			IsSyncingConfigUI = true
			pcall(function()
				if fogDensitySlider and fogDensitySlider.Set then
					fogDensitySlider:Set(3000)
				end
				if fogColorPicker and fogColorPicker.Set then
					fogColorPicker:Set(State.FogColorOverride)
				end
			end)
			IsSyncingConfigUI = false
			if State.ActivePreset ~= "Стандарт (Сброс)" and PRESETS[State.ActivePreset] then
				applyPreset(State.ActivePreset)
			else
				restoreOriginalLighting()
			end
		end,
	})

	-- 2. Weather
	local secWeatherTime = T:Section({
		Title = "Weather",
		Icon = "lucide:cloud-snow",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	LiveUIRefs.ClockTime = secWeatherTime:Slider({
		Flag = "ClockTime",
		Title = "Время суток (ClockTime)",
		Step = 0.1,
		Value = { Min = 0, Max = 24, Default = math.floor(State.ClockTime * 10) / 10 },
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.ClockTime = tonumber(v) or 14
			if State.CustomLighting or State.ActivePreset ~= "Стандарт (Сброс)" or State.TimeCycleEnabled then
				Lighting.ClockTime = State.ClockTime
			end
		end,
	})

	secWeatherTime:Toggle({
		Flag = "TimeCycleEnabled",
		Title = "Живой 24ч цикл суток (Real-Time Cycle)",
		Desc = "Плавная смена Утра, Дня, Заката и Ночи с интерполяцией цветов и света",
		Value = false,
		Callback = function(v)
			State.TimeCycleEnabled = v
			if not v and not State.CustomLighting then
				restoreOriginalLighting()
			end
		end,
	})

	secWeatherTime:Slider({
		Flag = "TimeCycleLength",
		Title = "Длительность полного 24ч круга (минуты)",
		Step = 1,
		Value = { Min = 1, Max = 30, Default = 10 },
		Callback = function(v)
			State.TimeCycleLength = tonumber(v) or 10
		end,
	})

	secWeatherTime:Toggle({
		Flag = "TimeCycle",
		Title = "Быстрый таймлапс времени (Simple Cycle)",
		Desc = "Ускоренное вращение солнца без перекраски Ambient",
		Value = false,
		Callback = function(v)
			State.TimeCycle = v
		end,
	})

	secWeatherTime:Slider({
		Flag = "TimeCycleSpeed",
		Title = "Скорость таймлапса",
		Step = 0.1,
		Value = { Min = 0.1, Max = 5.0, Default = 0.5 },
		Callback = function(v)
			State.TimeCycleSpeed = tonumber(v) or 0.5
		end,
	})

	secWeatherTime:Divider()
	secWeatherTime:Toggle({
		Flag = "SeasonsEnabled",
		Title = "Включить сезонную перекраску карты",
		Desc = "Окрашивает траву, листву и дороги под выбранный сезон без затрагивания океана и ямы",
		Value = false,
		Callback = function(v)
			State.SeasonsEnabled = v
			applySeasonMapPaint(State.CurrentSeason)
			if v and State.AutoWeather then
				syncSeasonAutoWeather()
			end
		end,
	})

	LiveUIRefs.CurrentSeason = secWeatherTime:Dropdown({
		Flag = "CurrentSeason",
		Title = "Текущий сезон (Season)",
		Values = { "Winter", "Spring", "Summer", "Autumn" },
		Value = "Winter",
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.CurrentSeason = v
			if State.SeasonsEnabled or State.AutoSeasonCycle then
				applySeasonMapPaint(v)
				if State.AutoWeather then
					syncSeasonAutoWeather()
				end
			end
		end,
	})

	secWeatherTime:Toggle({
		Flag = "AutoSeasonCycle",
		Title = "Автоматическая смена сезонов",
		Desc = "Плавно чередует Весну → Лето → Осень → Зиму",
		Value = false,
		Callback = function(v)
			State.AutoSeasonCycle = v
			SeasonTimerAccum = 0
			applySeasonMapPaint(State.CurrentSeason)
			if v and State.AutoWeather then
				syncSeasonAutoWeather()
			end
		end,
	})

	secWeatherTime:Toggle({
		Flag = "AutoWeather",
		Title = "Авто-погода по сезону (Dynamic Weather)",
		Desc = "Зима = Снег, Осень = Дождь, Весна = Сакура, Лето = Ясно / Светлячки ночью",
		Value = true,
		Callback = function(v)
			State.AutoWeather = v
			if v and (State.SeasonsEnabled or State.AutoSeasonCycle) then
				syncSeasonAutoWeather()
			end
		end,
	})

	secWeatherTime:Dropdown({
		Flag = "WeatherQuality",
		Title = "Качество частиц и эффектов (Оптимизация мобилок)",
		Values = { "Low", "Balanced", "High" },
		Value = "Balanced",
		Callback = function(v)
			State.WeatherQuality = v
			syncWeatherEngine()
		end,
	})
	secWeatherTime:Divider()
	LiveUIRefs.WeatherEnabled = secWeatherTime:Toggle({
		Flag = "WeatherEnabled",
		Title = "Включить 3D-погоду",
		Desc = "Объёмные частицы без коллизий, следующие за игроком",
		Value = false,
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.WeatherEnabled = v
			syncWeatherEngine()
		end,
	})

	LiveUIRefs.WeatherType = secWeatherTime:Dropdown({
		Flag = "WeatherType",
		Title = "Тип погодного эффекта",
		Values = {
			"Снегопад (Snow)",
			"Метель (Blizzard)",
			"Дождь (Rain)",
			"Туманная морось (Fog)",
			"Весна (Spring)",
			"Лето (Summer)",
			"Лепестки сакуры (Sakura)",
			"Светлячки (Fireflies)",
			"Звёздная пыль (Starlight)",
			"Пепел / Искры (Embers)",
		},
		Value = "Снегопад (Snow)",
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.WeatherType = v
			State.WeatherRateManual = false
			syncWeatherEngine()
			pushLiveUIValue("WeatherRate", State.WeatherRate)
		end,
	})

	LiveUIRefs.WeatherRate = secWeatherTime:Slider({
		Flag = "WeatherRate",
		Title = "Плотность осадков / частиц",
		Step = 25,
		Value = { Min = 100, Max = 1000, Default = 500 },
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.WeatherRateManual = true
			State.WeatherRate = tonumber(v) or 500
			syncWeatherEngine()
		end,
	})

	secWeatherTime:Slider({
		Flag = "WeatherWind",
		Title = "Сила бокового ветра",
		Step = 1,
		Value = { Min = -20, Max = 20, Default = 6 },
		Callback = function(v)
			State.WeatherWind = tonumber(v) or 6
			syncWeatherEngine()
		end,
	})

	secWeatherTime:Slider({
		Flag = "WindSlant",
		Title = "Наклон капель дождя (Wind Slant)",
		Step = 1,
		Value = { Min = -18, Max = 18, Default = 8 },
		Callback = function(v)
			State.WindSlant = tonumber(v) or 8
			syncWeatherEngine()
		end,
	})

	secWeatherTime:Slider({
		Flag = "RainDarkness",
		Title = "Плавное затемнение неба в дождь (Rain Darkness)",
		Step = 0.05,
		Value = { Min = 0, Max = 0.75, Default = 0.35 },
		Callback = function(v)
			State.RainDarkness = tonumber(v) or 0.35
		end,
	})

	secWeatherTime:Toggle({
		Flag = "WeatherAutoColor",
		Title = "Автоматический цвет по типу погоды",
		Value = true,
		Callback = function(v)
			State.WeatherAutoColor = v
			syncWeatherEngine()
		end,
	})

	addColorpicker(secWeatherTime, {
		Flag = "WeatherColor",
		Title = "Свой цвет частиц погоды",
		Default = State.WeatherColor,
		Callback = function(c)
			State.WeatherColor = c
			syncWeatherEngine()
		end,
	})

	secWeatherTime:Divider()

	secWeatherTime:Toggle({
		Flag = "AmbientParticlesEnabled",
		Title = "Парящие частицы в воздухе (Ambient Particles)",
		Desc = "Мягкие розовые и белые светящиеся пылинки вокруг камеры",
		Value = State.AmbientParticlesEnabled,
		Callback = function(v)
			SpawnAmbientParticles(v)
		end,
	})

	secWeatherTime:Slider({
		Flag = "AmbientParticlesRate",
		Title = "Плотность парящих частиц",
		Step = 2,
		Value = { Min = 6, Max = 70, Default = State.AmbientParticlesRate },
		Callback = function(v)
			State.AmbientParticlesRate = tonumber(v) or 28
			if State.AmbientParticlesEnabled then
				SpawnAmbientParticles(true)
			end
		end,
	})

	addColorpicker(secWeatherTime, {
		Flag = "AmbientParticlesColor",
		Title = "Оттенок парящих частиц",
		Default = State.AmbientParticlesColor,
		Callback = function(c)
			State.AmbientParticlesColor = c
			if State.AmbientParticlesEnabled then
				SpawnAmbientParticles(true)
			end
		end,
	})

	-- 3. Clouds & Skybox
	local secCloudsSky = T:Section({
		Title = "Clouds & Skybox",
		Icon = "lucide:cloud-lightning",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	secCloudsSky:Toggle({
		Flag = "CloudsEnabled",
		Title = "Включить кастомные объёмные тучи",
		Desc = "Создаёт настоящие 3D raymarched облака и тучи в небе FTAP",
		Value = false,
		Callback = function(v)
			State.CloudsEnabled = v
			syncCloudsEngine()
		end,
	})

	secCloudsSky:Toggle({
		Flag = "CloudsHideAll",
		Title = "Полностью скрыть все облака в небе",
		Value = false,
		Callback = function(v)
			State.CloudsHideAll = v
			syncCloudsEngine()
		end,
	})

	local cloudCoverSlider, cloudDensitySlider, cloudWindSlider
	local cloudColorPicker

	secCloudsSky:Dropdown({
		Flag = "CloudsPreset",
		Title = "Готовый пресет туч",
		Values = {
			"Лёгкие перистые (Wispy)",
			"Пушистые кучевые (Cumulus)",
			"Грозовые свинцовые тучи (Storm)",
			"Кровавый закат (Crimson Sunset)",
			"Сахарная вата (Cotton Candy)",
			"Северное сияние (Aurora Mist)",
			"Токсичный смог (Acid Fog)",
			"Густой оверкаст (Heavy Overcast)",
		},
		Value = "Пушистые кучевые (Cumulus)",
		Callback = function(presetName)
			State.CloudsPreset = presetName
			local cp = CLOUD_PRESETS[presetName]
			if cp then
				State.CloudsCover = cp.Cover
				State.CloudsDensity = cp.Density
				State.CloudsColor = cp.Color
				State.CloudsWindSpeed = cp.Wind
				pcall(function()
					if cloudCoverSlider then cloudCoverSlider:Set(cp.Cover) end
					if cloudDensitySlider then cloudDensitySlider:Set(cp.Density) end
					if cloudWindSlider then cloudWindSlider:Set(cp.Wind) end
					if cloudColorPicker then cloudColorPicker:Set(cp.Color) end
				end)
				syncCloudsEngine()
				if State.LowCloudsEnabled then
					syncLowCloudsLayer()
				end
			end
		end,
	})

	cloudCoverSlider = secCloudsSky:Slider({
		Flag = "CloudsCover",
		Title = "Покрытие неба тучами (Cloud Cover)",
		Desc = "От редких облаков (0.2) до сплошного грозового фронта (0.98)",
		Step = 0.02,
		Value = { Min = 0, Max = 1, Default = 0.62 },
		Callback = function(v)
			State.CloudsCover = tonumber(v) or 0.62
			syncCloudsEngine()
		end,
	})

	cloudDensitySlider = secCloudsSky:Slider({
		Flag = "CloudsDensity",
		Title = "Плотность и тяжесть туч (Density)",
		Step = 0.02,
		Value = { Min = 0, Max = 1, Default = 0.55 },
		Callback = function(v)
			State.CloudsDensity = tonumber(v) or 0.55
			syncCloudsEngine()
		end,
	})

	cloudColorPicker = addColorpicker(secCloudsSky, {
		Flag = "CloudsColor",
		Title = "Цвет туч и облаков",
		Default = State.CloudsColor,
		Callback = function(c)
			State.CloudsColor = c
			syncCloudsEngine()
			if State.LowCloudsEnabled then
				syncLowCloudsLayer()
			end
		end,
	})

	secCloudsSky:Toggle({
		Flag = "CloudsDynamicTint",
		Title = "Авто-окраска туч по солнцу (Рассвет / Закат / Ночь)",
		Desc = "Плавная смена оттенка облаков в зависимости от времени суток",
		Value = false,
		Callback = function(v)
			State.CloudsDynamicTint = v
			if not v then
				syncCloudsEngine()
			end
		end,
	})

	secCloudsSky:Toggle({
		Flag = "CloudsRainbow",
		Title = "Радужный перелив туч (Rainbow Clouds)",
		Value = false,
		Callback = function(v)
			State.CloudsRainbow = v
			if not v then
				syncCloudsEngine()
			end
		end,
	})

	secCloudsSky:Slider({
		Flag = "CloudsRainbowSpeed",
		Title = "Скорость радужного перелива туч",
		Step = 0.1,
		Value = { Min = 0.2, Max = 3.5, Default = 0.8 },
		Callback = function(v)
			State.CloudsRainbowSpeed = tonumber(v) or 0.8
		end,
	})
	secCloudsSky:Divider()
	cloudWindSlider = secCloudsSky:Slider({
		Flag = "CloudsWindSpeed",
		Title = "Скорость плывущих туч (GlobalWind)",
		Step = 1,
		Value = { Min = 0, Max = 80, Default = 14 },
		Callback = function(v)
			State.CloudsWindSpeed = tonumber(v) or 14
			syncCloudsEngine()
			if State.LowCloudsEnabled then
				syncLowCloudsLayer()
			end
		end,
	})

	secCloudsSky:Slider({
		Flag = "CloudsWindAngle",
		Title = "Направление движения туч (Градусы)",
		Step = 5,
		Value = { Min = 0, Max = 360, Default = 45 },
		Callback = function(v)
			State.CloudsWindAngle = tonumber(v) or 45
			syncCloudsEngine()
			if State.LowCloudsEnabled then
				syncLowCloudsLayer()
			end
		end,
	})
	secCloudsSky:Divider()

	secCloudsSky:Toggle({
		Flag = "LowCloudsEnabled",
		Title = "Низкая облачность / Море облаков у земли",
		Desc = "Объёмный клубящийся туман на выбранной высоте карты FTAP",
		Value = false,
		Callback = function(v)
			State.LowCloudsEnabled = v
			syncLowCloudsLayer()
		end,
	})

	secCloudsSky:Slider({
		Flag = "LowCloudsHeight",
		Title = "Высота слоя низких облаков (Y)",
		Step = 2,
		Value = { Min = -10, Max = 140, Default = 2 },
		Callback = function(v)
			State.LowCloudsHeight = tonumber(v) or 2
		end,
	})

	secCloudsSky:Slider({
		Flag = "LowCloudsOpacity",
		Title = "Густота низких облаков",
		Step = 0.05,
		Value = { Min = 0.1, Max = 0.85, Default = 0.45 },
		Callback = function(v)
			State.LowCloudsOpacity = tonumber(v) or 0.45
			syncLowCloudsLayer()
		end,
	})
	secCloudsSky:Divider()

	secCloudsSky:Toggle({
		Flag = "StormLightningEnabled",
		Title = "Грозовые молнии и вспышки в тучах",
		Desc = "Реалистичные 3D-разряды молний в небе с отблеском света",
		Value = false,
		Callback = function(v)
			State.StormLightningEnabled = v
		end,
	})

	secCloudsSky:Slider({
		Flag = "StormLightningRate",
		Title = "Интенсивность грозы (частота молний)",
		Step = 1,
		Value = { Min = 1, Max = 10, Default = 5 },
		Callback = function(v)
			State.StormLightningRate = tonumber(v) or 5
		end,
	})

	secCloudsSky:Button({
		Title = "⚡  Создать разряд молнии прямо сейчас",
		Justify = "Center",
		Callback = function()
			if Workspace.CurrentCamera then
				spawnSkyLightningBolt(Workspace.CurrentCamera.CFrame.Position)
			end
		end,
	})
	secCloudsSky:Divider()
	secCloudsSky:Toggle({
		Flag = "CustomSky",
		Title = "Включить кастомное небо",
		Value = false,
		Callback = function(v)
			State.CustomSky = v
			applySkyboxConfig(State.SkyPreset, State.CustomSkyId)
			if not v and State.ActivePreset == "Стандарт (Сброс)" then
				setNativeLightingChildrenSuppressed(false)
			end
		end,
	})

	secCloudsSky:Dropdown({
		Flag = "SkyPreset",
		Title = "Текстура неба (Skybox)",
		Values = {
			"Blossom",
			"Arctic",
			"Midnight",
			"Stylized",
			"Overcast",
			"Frostfall",
			"Default Sky",
			"Dreamy Galaxy",
			"Clear Day",
			"Overcast Rain",
			"Evening Clouds",
			"Nebula Space",
			"Pink Galaxy",
			"Blue Space",
			"Cloudy Soft",
			"Sunset Horizon",
			"Purple Void",
			"Starry Night",
		},
		Value = "Dreamy Galaxy",
		SearchBarEnabled = true,
		Callback = function(v)
			State.SkyPreset = v
			if State.CustomSky then
				applySkyboxConfig(State.SkyPreset, State.CustomSkyId)
			end
		end,
	})

	secCloudsSky:Input({
		Flag = "CustomSkyId",
		Title = "Свой Asset ID неба (опционально)",
		Desc = "Оставьте пустым для использования выбранного пресета",
		Value = "",
		Placeholder = "rbxassetid://...",
		Callback = function(txt)
			State.CustomSkyId = tostring(txt or "")
			if State.CustomSky then
				applySkyboxConfig(State.SkyPreset, State.CustomSkyId)
			end
		end,
	})

	secCloudsSky:Slider({
		Flag = "StarCount",
		Title = "Количество звёзд",
		Step = 100,
		Value = { Min = 0, Max = 5000, Default = 3000 },
		Callback = function(v)
			State.StarCount = tonumber(v) or 3000
			if TempoEffects.Sky then
				TempoEffects.Sky.StarCount = State.StarCount
			end
		end,
	})

	secCloudsSky:Slider({
		Flag = "SunSize",
		Title = "Размер солнца",
		Step = 1,
		Value = { Min = 0, Max = 60, Default = 18 },
		Callback = function(v)
			State.SunSize = tonumber(v) or 18
			if TempoEffects.Sky then
				TempoEffects.Sky.SunAngularSize = State.SunSize
			end
		end,
	})


	-- 4. Post-Effects
	local secPost = T:Section({
		Title = "Post-Effects",
		Icon = "lucide:sparkles",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	secPost:Toggle({
		Flag = "BloomEnabled",
		Title = "Свечение (Bloom Shader)",
		Value = false,
		Callback = function(v)
			State.BloomEnabled = v
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "BloomIntensity",
		Title = "Интенсивность Bloom",
		Step = 0.05,
		Value = { Min = 0, Max = 2, Default = 0.35 },
		Callback = function(v)
			State.BloomIntensity = tonumber(v) or 0.35
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "BloomSize",
		Title = "Радиус свечения Bloom",
		Step = 1,
		Value = { Min = 4, Max = 100, Default = 36 },
		Callback = function(v)
			State.BloomSize = tonumber(v) or 36
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "BloomThreshold",
		Title = "Порог яркости Bloom",
		Step = 0.05,
		Value = { Min = 0, Max = 2, Default = 0.8 },
		Callback = function(v)
			State.BloomThreshold = tonumber(v) or 0.8
			syncPostEffects()
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "CCEnabled",
		Title = "Цветокоррекция (ColorCorrection)",
		Value = false,
		Callback = function(v)
			State.CCEnabled = v
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "CCSaturation",
		Title = "Насыщенность (Saturation)",
		Step = 0.05,
		Value = { Min = -1, Max = 1.5, Default = 0.15 },
		Callback = function(v)
			State.CCSaturation = tonumber(v) or 0.15
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "CCContrast",
		Title = "Контрастность (Contrast)",
		Step = 0.05,
		Value = { Min = -0.5, Max = 1, Default = 0.1 },
		Callback = function(v)
			State.CCContrast = tonumber(v) or 0.1
			syncPostEffects()
		end,
	})
	addColorpicker(secPost, {
		Flag = "CCTint",
		Title = "Цветовой фильтр экрана (Tint)",
		Default = State.CCTint,
		Callback = function(c)
			State.CCTint = c
			syncPostEffects()
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "AtmoEnabled",
		Title = "Атмосферная дымка (Atmosphere)",
		Value = false,
		Callback = function(v)
			State.AtmoEnabled = v
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "AtmoDensity",
		Title = "Плотность дымки (Density)",
		Step = 0.02,
		Value = { Min = 0, Max = 0.9, Default = 0.3 },
		Callback = function(v)
			State.AtmoDensity = tonumber(v) or 0.3
			syncPostEffects()
		end,
	})
	addColorpicker(secPost, {
		Flag = "AtmoColor",
		Title = "Цвет горизонта (Atmosphere Color)",
		Default = State.AtmoColor,
		Callback = function(c)
			State.AtmoColor = c
			syncPostEffects()
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "DOFEnabled",
		Title = "Размытие дальнего плана (Depth of Field)",
		Value = false,
		Callback = function(v)
			State.DOFEnabled = v
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "DOFFocusDistance",
		Title = "Дистанция фокуса",
		Step = 1,
		Value = { Min = 5, Max = 150, Default = 35 },
		Callback = function(v)
			State.DOFFocusDistance = tonumber(v) or 35
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "DOFFarIntensity",
		Title = "Сила размытия фона",
		Step = 0.02,
		Value = { Min = 0, Max = 1, Default = 0.22 },
		Callback = function(v)
			State.DOFFarIntensity = tonumber(v) or 0.22
			syncPostEffects()
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "SunRaysEnabled",
		Title = "Солнечные лучи (SunRays)",
		Value = false,
		Callback = function(v)
			State.SunRaysEnabled = v
			syncPostEffects()
		end,
	})
	secPost:Slider({
		Flag = "SunRaysIntensity",
		Title = "Яркость лучей солнца",
		Step = 0.02,
		Value = { Min = 0, Max = 0.5, Default = 0.08 },
		Callback = function(v)
			State.SunRaysIntensity = tonumber(v) or 0.08
			syncPostEffects()
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "MotionBlurEnabled",
		Title = "Кинематографичный Motion Blur",
		Desc = "Плавное размытие при резких поворотах камеры",
		Value = false,
		Callback = function(v)
			State.MotionBlurEnabled = v
		end,
	})
	secPost:Slider({
		Flag = "MotionBlurStrength",
		Title = "Сила Motion Blur",
		Step = 0.5,
		Value = { Min = 1, Max = 18, Default = 6 },
		Callback = function(v)
			State.MotionBlurStrength = tonumber(v) or 6
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "SoftBlurEnabled",
		Title = "Мягкий Dreamy-блюр кадра (Soft Blur Shader)",
		Desc = "Придаёт картинке мягкое кинематографичное свечение",
		Value = false,
		Callback = function(v)
			State.SoftBlurEnabled = v
			syncPostEffects()
		end,
	})

	secPost:Slider({
		Flag = "SoftBlurSize",
		Title = "Радиус Soft Blur",
		Step = 0.5,
		Value = { Min = 0.5, Max = 12, Default = 3 },
		Callback = function(v)
			State.SoftBlurSize = tonumber(v) or 3
			syncPostEffects()
		end,
	})

	secPost:Divider()

	secPost:Toggle({
		Flag = "VignetteEnabled",
		Title = "Кинематографичная Виньетка по краям (Vignette)",
		Value = false,
		Callback = function(v)
			State.VignetteEnabled = v
			updateScreenSpaceShaders()
		end,
	})

	secPost:Slider({
		Flag = "VignetteIntensity",
		Title = "Интенсивность затемнения краёв",
		Step = 0.05,
		Value = { Min = 0.1, Max = 0.9, Default = 0.45 },
		Callback = function(v)
			State.VignetteIntensity = tonumber(v) or 0.45
			updateScreenSpaceShaders()
		end,
	})

	secPost:Toggle({
		Flag = "ScreenFilterEnabled",
		Title = "Художественный экранный фильтр (Film Grade)",
		Value = false,
		Callback = function(v)
			State.ScreenFilterEnabled = v
			updateScreenSpaceShaders()
		end,
	})

	secPost:Dropdown({
		Flag = "ScreenFilterStyle",
		Title = "Стиль экранного фильтра",
		Values = {
			"Warm Vintage",
			"Cold Nord",
			"VHS Cyber",
			"Sakura Glow",
			"Emerald Matrix",
		},
		Value = "Warm Vintage",
		Callback = function(v)
			State.ScreenFilterStyle = v
			updateScreenSpaceShaders()
		end,
	})

	secPost:Slider({
		Flag = "ScreenFilterAlpha",
		Title = "Насыщенность экранного фильтра",
		Step = 0.02,
		Value = { Min = 0.04, Max = 0.36, Default = 0.14 },
		Callback = function(v)
			State.ScreenFilterAlpha = tonumber(v) or 0.14
			updateScreenSpaceShaders()
		end,
	})
end)()

-- ============================================================================
-- ВКЛАДКА 3: PLAYER (CHARACTER COSMETICS & PLAYER ESP)
-- ============================================================================
;(function()
	local T = Tabs.Player

	-- 1. Character Cosmetics
	local secCharCosmetics = T:Section({
		Title = "Character Cosmetics",
		Icon = "lucide:crown",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	addColorpicker(secCharCosmetics, {
		Flag = "CosmeticColor1",
		Title = "Основной цвет косметики",
		Default = State.CosmeticColor1,
		Callback = function(c)
			State.CosmeticColor1 = c
			rebuildCosmetics()
			if State.MapNeonAccents then
				updateMapNeonAccents()
			end
		end,
	})

	addColorpicker(secCharCosmetics, {
		Flag = "CosmeticColor2",
		Title = "Дополнительный цвет (Градиент)",
		Default = State.CosmeticColor2,
		Callback = function(c)
			State.CosmeticColor2 = c
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Toggle({
		Flag = "CosmeticRainbow",
		Title = "Радужный режим всей косметики",
		Value = false,
		Callback = function(v)
			State.CosmeticRainbow = v
			if not v then
				rebuildCosmetics()
			end
		end,
	})
	secCharCosmetics:Divider()
	secCharCosmetics:Toggle({
		Flag = "WingsEnabled",
		Title = "Анимированные крылья за спиной",
		Desc = "Без коллизий и веса — не влияют на физику грабов в FTAP",
		Value = false,
		Callback = function(v)
			State.WingsEnabled = v
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Dropdown({
		Flag = "WingsStyle",
		Title = "Стиль крыльев",
		Values = {
			"Ангельские (Angel)",
			"Демонические (Demon)",
			"Кибер-неон (Cyber)",
			"Бабочка (Butterfly)",
		},
		Value = "Ангельские (Angel)",
		Callback = function(v)
			State.WingsStyle = v
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Slider({
		Flag = "WingsScale",
		Title = "Размах крыльев",
		Step = 0.1,
		Value = { Min = 0.5, Max = 2.5, Default = 1.0 },
		Callback = function(v)
			State.WingsScale = tonumber(v) or 1.0
		end,
	})

	secCharCosmetics:Slider({
		Flag = "WingsSpeed",
		Title = "Скорость взмахов",
		Step = 0.2,
		Value = { Min = 0.4, Max = 5.0, Default = 2.2 },
		Callback = function(v)
			State.WingsSpeed = tonumber(v) or 2.2
		end,
	})
	secCharCosmetics:Divider()

	secCharCosmetics:Toggle({
		Flag = "HaloEnabled",
		Title = "Парящий Нимб над головой (Halo)",
		Value = false,
		Callback = function(v)
			State.HaloEnabled = v
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Dropdown({
		Flag = "HaloStyle",
		Title = "Форма нимба",
		Values = { "Кольцо света", "Двойной нимб", "Звёздная корона" },
		Value = "Кольцо света",
		Callback = function(v)
			State.HaloStyle = v
			rebuildCosmetics()
		end,
	})
	secCharCosmetics:Divider()

	secCharCosmetics:Toggle({
		Flag = "ChinaHatEnabled",
		Title = "Светящаяся конусная шляпа (China Hat)",
		Value = false,
		Callback = function(v)
			State.ChinaHatEnabled = v
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Slider({
		Flag = "ChinaHatSize",
		Title = "Размер шляпы",
		Step = 0.1,
		Value = { Min = 0.5, Max = 2.2, Default = 1.0 },
		Callback = function(v)
			State.ChinaHatSize = tonumber(v) or 1.0
		end,
	})

	secCharCosmetics:Slider({
		Flag = "ChinaHatTransparency",
		Title = "Прозрачность шляпы",
		Step = 0.05,
		Value = { Min = 0, Max = 0.85, Default = 0.25 },
		Callback = function(v)
			State.ChinaHatTransparency = tonumber(v) or 0.25
		end,
	})
	secCharCosmetics:Divider()
	secCharCosmetics:Toggle({
		Flag = "OrbsEnabled",
		Title = "Орбитальные сферы со шлейфами",
		Value = false,
		Callback = function(v)
			State.OrbsEnabled = v
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Slider({
		Flag = "OrbsCount",
		Title = "Количество сфер",
		Step = 1,
		Value = { Min = 2, Max = 8, Default = 4 },
		Callback = function(v)
			State.OrbsCount = tonumber(v) or 4
			if State.OrbsEnabled then
				rebuildCosmetics()
			end
		end,
	})

	secCharCosmetics:Slider({
		Flag = "OrbsSpeed",
		Title = "Скорость вращения орбит",
		Step = 0.2,
		Value = { Min = 0.4, Max = 5.0, Default = 1.8 },
		Callback = function(v)
			State.OrbsSpeed = tonumber(v) or 1.8
		end,
	})

	secCharCosmetics:Toggle({
		Flag = "AuraEnabled",
		Title = "Аура частиц вокруг персонажа",
		Value = false,
		Callback = function(v)
			State.AuraEnabled = v
			rebuildCosmetics()
		end,
	})

	secCharCosmetics:Dropdown({
		Flag = "AuraStyle",
		Title = "Стиль ауры",
		Values = {
			"Космические искры",
			"Лепестки сакуры",
			"Теневое пламя",
			"Электричество",
			"Сердечки",
		},
		Value = "Космические искры",
		Callback = function(v)
			State.AuraStyle = v
			if State.AuraEnabled then
				rebuildCosmetics()
			end
		end,
	})

	secCharCosmetics:Divider()

	secCharCosmetics:Toggle({
		Flag = "SelfChamsEnabled",
		Title = "Свой материал аватара (Self Chams)",
		Value = false,
		Callback = function(v)
			State.SelfChamsEnabled = v
			applySelfChams()
		end,
	})

	secCharCosmetics:Dropdown({
		Flag = "SelfChamsMaterial",
		Title = "Материал персонажа",
		Values = { "ForceField", "Neon", "Glass", "Foil" },
		Value = "ForceField",
		Callback = function(v)
			State.SelfChamsMaterial = v
			applySelfChams()
		end,
	})

	secCharCosmetics:Slider({
		Flag = "SelfChamsTransparency",
		Title = "Прозрачность аватара",
		Step = 0.05,
		Value = { Min = 0, Max = 0.85, Default = 0.2 },
		Callback = function(v)
			State.SelfChamsTransparency = tonumber(v) or 0.2
			applySelfChams()
		end,
	})

	-- 2. Movement VFX
	local secMovementVFX = T:Section({
		Title = "Movement VFX",
		Icon = "lucide:wind",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secMovementVFX:Toggle({
		Flag = "JumpRingsEnabled",
		Title = "Эффект прыжка и приземления (Jump Effects)",
		Desc = "Многослойный VFX при каждом прыжке и касании земли",
		Value = true,
		Callback = function(v)
			State.JumpRingsEnabled = v
		end,
	})

	secMovementVFX:Dropdown({
		Flag = "JumpEffectStyle",
		Title = "Стиль эффекта прыжка (Jump Effect Style)",
		Values = { "Quantum Leap", "Rings", "Shockwave", "Dust", "None" },
		Value = State.JumpEffectStyle,
		Callback = function(v)
			State.JumpEffectStyle = v
		end,
	})

	addColorpicker(secMovementVFX, {
		Flag = "RingColor",
		Title = "Цвет колец прыжка (Ring Color)",
		Default = State.RingColor,
		Callback = function(c)
			State.RingColor = c
		end,
	})

	secMovementVFX:Slider({
		Flag = "RingRadius",
		Title = "Радиус колец прыжка (Ring Radius)",
		Step = 0.5,
		Value = { Min = 2.0, Max = 12.0, Default = 5.5 },
		Callback = function(v)
			State.RingRadius = tonumber(v) or 5.5
		end,
	})

	secMovementVFX:Slider({
		Flag = "RingThickness",
		Title = "Толщина колец прыжка (Ring Thickness)",
		Step = 0.02,
		Value = { Min = 0.04, Max = 0.45, Default = 0.14 },
		Callback = function(v)
			State.RingThickness = tonumber(v) or 0.14
		end,
	})

	secMovementVFX:Divider()

	secMovementVFX:Toggle({
		Flag = "TrailsEnabled",
		Title = "Неоновые шлейфы при движении (Trails)",
		Value = false,
		Callback = function(v)
			State.TrailsEnabled = v
			rebuildCosmetics()
		end,
	})

	secMovementVFX:Slider({
		Flag = "TrailLifetime",
		Title = "Длина шлейфа",
		Step = 0.05,
		Value = { Min = 0.15, Max = 2.0, Default = 0.65 },
		Callback = function(v)
			State.TrailLifetime = tonumber(v) or 0.65
			if State.TrailsEnabled then
				rebuildCosmetics()
			end
		end,
	})

	secMovementVFX:Toggle({
		Flag = "GhostTrailEnabled",
		Title = "Призрачный ForceField-шлейф при беге (Ghost Trail)",
		Desc = "Плавный силуэт за персонажем при скорости > 20",
		Value = false,
		Callback = function(v)
			State.GhostTrailEnabled = v
		end,
	})

	secMovementVFX:Toggle({
		Flag = "JumpWaveEnabled",
		Title = "Крупная ударная волна при прыжке",
		Value = false,
		Callback = function(v)
			State.JumpWaveEnabled = v
		end,
	})

	secMovementVFX:Toggle({
		Flag = "FootstepRipples",
		Title = "Неоновые круги под ногами при ходьбе",
		Value = false,
		Callback = function(v)
			State.FootstepRipples = v
		end,
	})

	secMovementVFX:Toggle({
		Flag = "IdleVFXEnabled",
		Title = "Рунический шторм (AFK через 5 сек)",
		Desc = "96 ярких объёмных рун, верхняя сеть созвездий и звёздные искры; автоцвет и защита от пересвета",
		Value = State.IdleVFXEnabled,
		Callback = function(v)
			State.IdleVFXEnabled = v
			if not v and CosmeticObjects.SetIdleAuraActive then
				CosmeticObjects.SetIdleAuraActive(false, tick())
			end
		end,
	})

	secMovementVFX:Toggle({
		Flag = "IdleAutoShaderColor",
		Title = "Цвет рун под шейдерный пресет",
		Desc = "Палитра всех пресетов; для золотого эффекта как на референсе выключите автоцвет",
		Value = State.IdleAutoShaderColor,
		Callback = function(v)
			State.IdleAutoShaderColor = v
			CosmeticObjects.ApplyIdleMagicColor()
		end,
	})

	secMovementVFX:Toggle({
		Flag = "IdleHideOnBrightShaders",
		Title = "Скрывать руны на слишком светлых шейдерах",
		Desc = "Включено по умолчанию; после тёмного пресета руны возвращаются автоматически",
		Value = State.IdleHideOnBrightShaders,
		Callback = function(v)
			State.IdleHideOnBrightShaders = v
			CosmeticObjects.ApplyIdleMagicColor()
		end,
	})

	secMovementVFX:Slider({
		Flag = "IdleRuneFadeTime",
		Title = "Медленное затухание рун (секунды)",
		Step = 1,
		Value = { Min = 8, Max = 30, Default = State.IdleRuneFadeTime },
		Callback = function(v)
			State.IdleRuneFadeTime = math.clamp(tonumber(v) or 12, 8, 30)
		end,
	})

	addColorpicker(secMovementVFX, {
		Flag = "IdleParticleColor",
		Title = "Ручной цвет рун (при выключенном автоцвете)",
		Desc = "Ручной цвет: отключите автоцвет под шейдер, чтобы использовать этот выбор",
		Default = State.IdleParticleColor,
		Callback = function(c)
			State.IdleParticleColor = c
			if CosmeticObjects.ApplyIdleMagicColor then
				CosmeticObjects.ApplyIdleMagicColor()
			end
		end,
	})

	secMovementVFX:Toggle({
		Flag = "ElementalFootstepsEnabled",
		Title = "Стихийные следы от шагов (Elemental Footsteps)",
		Desc = "Пылинки/снег/трава/неон из-под ног каждые 0.2с при беге",
		Value = true,
		Callback = function(v)
			State.ElementalFootstepsEnabled = v
		end,
	})

	-- 3. Grab VFX
	local secGrabVFX = T:Section({
		Title = "Grab VFX",
		Icon = "lucide:sparkles",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secGrabVFX:Toggle({
		Flag = "GrabWindEnabled",
		Title = "Поток ветра и шлейф от паллеты (Pallet Slipstream VFX)",
		Desc = "Частицы воздуха и Trail от самой доски ТОЛЬКО в полете на высокой скорости (> 35 studs/s)",
		Value = State.GrabWindEnabled,
		Callback = function(v)
			State.GrabWindEnabled = v
			if not v then
				ActiveGrabFX.ClearWindObjects()
			elseif Workspace:FindFirstChild("GrabParts") then
				bindGrabPartsModel(Workspace:FindFirstChild("GrabParts"), true)
			end
		end,
	})

	secGrabVFX:Divider()

	secGrabVFX:Toggle({
		Flag = "GrabSnapBurst",
		Title = "Эффект при отпускании линии (Grab Snap Burst)",
		Desc = "Многослойный взрыв в точке отпускания или броска предмета",
		Value = true,
		Callback = function(v)
			State.GrabSnapBurst = v
		end,
	})

	secGrabVFX:Dropdown({
		Flag = "GrabSnapStyle",
		Title = "Стиль отпускания линии (Grab Snap Style)",
		Values = { "Supernova Burst", "Neon Burst", "Shockwave", "Implosion", "Flash" },
		Value = State.GrabSnapStyle,
		Callback = function(v)
			State.GrabSnapStyle = v
		end,
	})

	secGrabVFX:Divider()

	secGrabVFX:Toggle({
		Flag = "GrabOrb",
		Title = "Пульсирующая сфера в точке захвата (Grab Orb)",
		Value = false,
		Callback = function(v)
			State.GrabOrb = v
			if Workspace:FindFirstChild("GrabParts") then
				bindGrabPartsModel(Workspace:FindFirstChild("GrabParts"), true)
			end
		end,
	})

	secGrabVFX:Slider({
		Flag = "GrabOrbSize",
		Title = "Размер сферы захвата",
		Step = 0.1,
		Value = { Min = 0.4, Max = 3.0, Default = 1.1 },
		Callback = function(v)
			State.GrabOrbSize = tonumber(v) or 1.1
		end,
	})

	secGrabVFX:Toggle({
		Flag = "GrabPointLight",
		Title = "Динамическое освещение вокруг сферы",
		Value = true,
		Callback = function(v)
			State.GrabPointLight = v
		end,
	})

	secGrabVFX:Toggle({
		Flag = "GrabSparks",
		Title = "Искры в точке захвата",
		Value = false,
		Callback = function(v)
			State.GrabSparks = v
			if Workspace:FindFirstChild("GrabParts") then
				bindGrabPartsModel(Workspace:FindFirstChild("GrabParts"), true)
			end
		end,
	})

	secGrabVFX:Toggle({
		Flag = "Grab3DEffect",
		Title = "3D-геометрия вдоль луча захвата",
		Value = false,
		Callback = function(v)
			State.Grab3DEffect = v
			if Workspace:FindFirstChild("GrabParts") then
				bindGrabPartsModel(Workspace:FindFirstChild("GrabParts"), true)
			end
		end,
	})

	secGrabVFX:Dropdown({
		Flag = "Grab3DStyle",
		Title = "Стиль 3D-эффекта луча",
		Values = {
			"Энергетические кольца",
			"Цепь (3D Chain)",
			"Двойная спираль (DNA Helix)",
		},
		Value = "Энергетические кольца",
		Callback = function(v)
			State.Grab3DStyle = v
		end,
	})

	secGrabVFX:Toggle({
		Flag = "GrabTargetHighlight",
		Title = "Неоновая обводка схваченного объекта / игрока",
		Desc = "Подсвечивает цель, которую вы удерживаете лучом в FTAP",
		Value = false,
		Callback = function(v)
			State.GrabTargetHighlight = v
			if not v and ActiveGrabFX.TargetHL then
				safeDestroy(ActiveGrabFX.TargetHL)
				ActiveGrabFX.TargetHL = nil
			end
		end,
	})

	-- 3B. Sounds (Звуковое сопровождение полета и отпускания линии)
	local secSounds = T:Section({
		Title = "Sounds",
		Icon = "lucide:volume-2",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secSounds:Toggle({
		Flag = "WindSoundEnabled",
		Title = "Wind Sound (Свист ветра при полете)",
		Desc = "Плавный нарастающий свист ветра при скорости полета > 30",
		Value = State.WindSoundEnabled,
		Callback = function(v)
			State.WindSoundEnabled = v
			if not v and ActiveGrabFX and ActiveGrabFX.StepWindSound then
				pcall(ActiveGrabFX.StepWindSound, 1)
			end
		end,
	})

	secSounds:Slider({
		Flag = "WindSoundVolume",
		Title = "Wind Volume (Громкость ветра)",
		Step = 0.1,
		Value = { Min = 0, Max = 1, Default = State.WindSoundVolume },
		Callback = function(v)
			State.WindSoundVolume = math.clamp(tonumber(v) or 0.5, 0, 1)
		end,
	})

	secSounds:Toggle({
		Flag = "SnapSoundEnabled",
		Title = "Snap Sound (Звук отпускания линии)",
		Desc = "Звуковой импульс с рандомизацией высоты тона в точке отпускания объекта",
		Value = State.SnapSoundEnabled,
		Callback = function(v)
			State.SnapSoundEnabled = v
		end,
	})

	-- 4. Player ESP
	local secPlayerESP = T:Section({
		Title = "Player ESP",
		Icon = "lucide:users",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	secPlayerESP:Toggle({
		Flag = "ChamsEnabled",
		Title = "Включить подсветку игроков",
		Value = false,
		Callback = function(v)
			State.ChamsEnabled = v
		end,
	})

	addColorpicker(secPlayerESP, {
		Flag = "ChamsFillColor",
		Title = "Цвет заливки (Fill)",
		Default = State.ChamsFillColor,
		Callback = function(c)
			State.ChamsFillColor = c
		end,
	})

	addColorpicker(secPlayerESP, {
		Flag = "ChamsOutlineColor",
		Title = "Цвет контура (Outline)",
		Default = State.ChamsOutlineColor,
		Callback = function(c)
			State.ChamsOutlineColor = c
		end,
	})

	secPlayerESP:Toggle({
		Flag = "ChamsHighlightFriends",
		Title = "Выделять друзей в Roblox отдельным цветом",
		Value = true,
		Callback = function(v)
			State.ChamsHighlightFriends = v
		end,
	})

	addColorpicker(secPlayerESP, {
		Flag = "ChamsFriendColor",
		Title = "Цвет друзей",
		Default = State.ChamsFriendColor,
		Callback = function(c)
			State.ChamsFriendColor = c
		end,
	})

	secPlayerESP:Slider({
		Flag = "ChamsFillTrans",
		Title = "Прозрачность заливки",
		Step = 0.05,
		Value = { Min = 0, Max = 1, Default = 0.65 },
		Callback = function(v)
			State.ChamsFillTrans = tonumber(v) or 0.65
		end,
	})

	secPlayerESP:Slider({
		Flag = "ChamsOutlineTrans",
		Title = "Прозрачность контура",
		Step = 0.05,
		Value = { Min = 0, Max = 1, Default = 0.1 },
		Callback = function(v)
			State.ChamsOutlineTrans = tonumber(v) or 0.1
		end,
	})

	secPlayerESP:Toggle({
		Flag = "ChamsRainbow",
		Title = "Радужная подсветка",
		Value = false,
		Callback = function(v)
			State.ChamsRainbow = v
		end,
	})

	secPlayerESP:Toggle({
		Flag = "ChamsAlwaysOnTop",
		Title = "Отображать поверх объектов (AlwaysOnTop)",
		Value = true,
		Callback = function(v)
			State.ChamsAlwaysOnTop = v
		end,
	})

	secPlayerESP:Toggle({
		Flag = "NametagsEnabled",
		Title = "Теги над головой (Player | Дистанция + ★ Друзья)",
		Desc = "Обновляет дистанцию в метрах и помечает друзей звездой ★",
		Value = false,
		Callback = function(v)
			State.NametagsEnabled = v
		end,
	})

	secPlayerESP:Toggle({
		Flag = "PalletGlowEnabled",
		Title = "Подсветка и неоновый шлейф паллетов (Pallet Glow)",
		Desc = "Находит паллеты на карте FTAP и добавляет контур + лёгкий шлейф",
		Value = false,
		Callback = function(v)
			State.PalletGlowEnabled = v
			if not v then
				clearAllPallets()
			end
		end,
	})
	secPlayerESP:Divider()
	secPlayerESP:Toggle({
		Flag = "PCLDEnabled",
		Title = "Плавный визуал PCLD (Location Detector)",
		Desc = "Отображает сглаженный бокс PlayerCharacterLocationDetector в FTAP",
		Value = false,
		Callback = function(v)
			State.PCLDEnabled = v
			if not v then
				clearAllPCLD()
			end
		end,
	})

	addColorpicker(secPlayerESP, {
		Flag = "PCLDColor",
		Title = "Цвет индикатора PCLD",
		Default = State.PCLDColor,
		Callback = function(c)
			State.PCLDColor = c
		end,
	})

	secPlayerESP:Toggle({
		Flag = "PCLDGlow",
		Title = "Свечение вокруг PCLD",
		Value = true,
		Callback = function(v)
			State.PCLDGlow = v
		end,
	})
end)()

-- ============================================================================
-- ВКЛАДКА 4: MAP & GRAB (GRAB BEAM, PALLETS, MAP VISUALS)
-- ============================================================================
;(function()
	local T = Tabs.MapGrab

	-- 1. Grab Beam
	local secGrabBeam = T:Section({
		Title = "Grab Beam",
		Icon = "lucide:zap",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secGrabBeam:Toggle({
		Flag = "GrabEnabled",
		Title = "Включить кастомизацию луча граба",
		Desc = "Заменяет цвет, текстуру, форму и эффекты луча в FTAP",
		Value = State.GrabEnabled,
		Callback = function(v)
			State.GrabEnabled = v
			if not v then
				clearGrabFX(true)
			elseif Workspace:FindFirstChild("GrabParts") then
				bindGrabPartsModel(Workspace:FindFirstChild("GrabParts"), true)
			end
		end,
	})

	secGrabBeam:Dropdown({
		Flag = "GrabSkin",
		Title = "Текстура / Скин луча",
		Values = {
			"Default",
			"Laser Glow",
			"Plasma Wave",
			"Spark Stream",
			"Cosmic Beam",
			"Sakura Ribbon",
			"Stylized Flow",
			"No Texture",
		},
		Value = State.GrabSkin,
		Callback = function(v)
			State.GrabSkin = v
			stepGrabVisuals(tick())
		end,
	})

	addColorpicker(secGrabBeam, {
		Flag = "GrabColor1",
		Title = "Начальный цвет луча",
		Default = State.GrabColor1,
		Callback = function(c)
			State.GrabColor1 = c
			pushServerLineGradient(State.GrabColor1, State.GrabColor2)
			stepGrabVisuals(tick())
		end,
	})

	addColorpicker(secGrabBeam, {
		Flag = "GrabColor2",
		Title = "Конечный цвет луча (Градиент)",
		Default = State.GrabColor2,
		Callback = function(c)
			State.GrabColor2 = c
			pushServerLineGradient(State.GrabColor1, State.GrabColor2)
			stepGrabVisuals(tick())
		end,
	})

	secGrabBeam:Toggle({
		Flag = "GrabRainbow",
		Title = "Радужный перелив луча (Rainbow)",
		Value = false,
		Callback = function(v)
			State.GrabRainbow = v
		end,
	})

	secGrabBeam:Slider({
		Flag = "GrabRainbowSpeed",
		Title = "Скорость радуги луча",
		Step = 0.1,
		Value = { Min = 0.2, Max = 4.0, Default = 1.0 },
		Callback = function(v)
			State.GrabRainbowSpeed = tonumber(v) or 1.0
		end,
	})

	secGrabBeam:Toggle({
		Flag = "GrabSyncServer",
		Title = "Синхронизация цвета с сервером (UpdateLineColors)",
		Desc = "Передаёт 9-точечный градиент серверу при наличии поддержки",
		Value = false,
		Callback = function(v)
			State.GrabSyncServer = v
		end,
	})

	secGrabBeam:Slider({
		Flag = "GrabWidth",
		Title = "Толщина луча",
		Step = 0.05,
		Value = { Min = 0.05, Max = 3.5, Default = State.GrabWidth },
		Callback = function(v)
			State.GrabWidth = tonumber(v) or 2.0
			stepGrabVisuals(tick())
		end,
	})

	secGrabBeam:Slider({
		Flag = "GrabTextureSpeed",
		Title = "Скорость движения текстуры",
		Step = 0.2,
		Value = { Min = 0, Max = 10, Default = State.GrabTextureSpeed },
		Callback = function(v)
			State.GrabTextureSpeed = tonumber(v) or 1.4
			stepGrabVisuals(tick())
		end,
	})

	secGrabBeam:Slider({
		Flag = "GrabTransparency",
		Title = "Прозрачность луча",
		Step = 0.05,
		Value = { Min = 0, Max = 0.95, Default = State.GrabTransparency },
		Callback = function(v)
			State.GrabTransparency = tonumber(v) or 0.5
			stepGrabVisuals(tick())
		end,
	})
	secGrabBeam:Divider()
	secGrabBeam:Toggle({
		Flag = "GrabHandView",
		Title = "Реалистичный луч из руки (Hand Grab Beam)",
		Desc = "Луч исходит прямо из ладони вашего персонажа",
		Value = false,
		Callback = function(v)
			State.GrabHandView = v
			if not v and ActiveGrabFX.Beam and ActiveGrabFX.Beam.Parent and ActiveGrabFX.OrigBeamProps then
				local origAtt0 = ActiveGrabFX.OrigBeamProps.Attachment0
				if origAtt0 and origAtt0.Parent then
					pcall(function()
						ActiveGrabFX.Beam.Attachment0 = origAtt0
					end)
				end
			else
				stepGrabVisuals(tick())
			end
		end,
	})

	secGrabBeam:Dropdown({
		Flag = "GrabHandSide",
		Title = "Выбор руки",
		Values = { "Правая рука", "Левая рука" },
		Value = "Правая рука",
		Callback = function(v)
			State.GrabHandSide = v
			stepGrabVisuals(tick())
		end,
	})

	secGrabBeam:Dropdown({
		Flag = "GrabSoundMode",
		Title = "Звук луча захвата",
		Values = { "Стандартный", "Старый (Old FTAP)", "Без звука" },
		Value = "Стандартный",
		Callback = function(v)
			State.GrabSoundMode = v
		end,
	})

	-- 2. Pallets
	local secPallets = T:Section({
		Title = "Pallets",
		Icon = "lucide:image",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	local statusPara = secPallets:Paragraph({
		Title = "Статус кастомизатора",
		Desc = PalletCustomizerAPI.CanCustomAsset()
			and "Готов: поддерживаются прямые ссылки PNG / JPG / GIF и Roblox Asset ID."
			or "Режим Asset ID: экзекутор без writefile/getcustomasset (работают Roblox ID и rbxassetid://).",
	})

	PalletCustomizerAPI.SetStatusListener(function(msg, isErr)
		pcall(function()
			if statusPara and statusPara.SetDesc then
				statusPara:SetDesc(msg)
			end
		end)
		if isErr and WindUI and WindUI.Notify then
			pcall(function()
				WindUI:Notify({
					Title = "Pallet Customizer",
					Content = msg,
					Icon = "lucide:alert-circle",
					Duration = 3,
				})
			end)
		end
	end)

	secPallets:Toggle({
		Flag = "PalletCustomEnabled",
		Title = "Включить кастомизацию паллет (Pallet Customizer)",
		Desc = "Оформляет верх, низ и 4 боковые грани паллет с полной обратимостью при выключении",
		Value = State.PalletCustomEnabled,
		Callback = function(v)
			TogglePalletEnabled(v)
		end,
	})

	secPallets:Toggle({
		Flag = "PalletOnlyMine",
		Title = "Только мои паллеты (Only My Toys)",
		Desc = "Ищет в папке <ВашНик>SpawnedInToys, иначе — во всём Workspace",
		Value = State.PalletOnlyMine,
		Callback = function(v)
			State.PalletOnlyMine = v
			if State.PalletCustomEnabled then
				PalletCustomizerAPI.ConnectContainer()
			end
		end,
	})

	secPallets:Input({
		Flag = "PalletImageUrl",
		Title = "Ссылка (PNG / JPG / GIF) или Roblox Asset ID",
		Desc = "Вставьте прямую ссылку на картинку/GIF или числовой ID декали/изображения",
		Value = State.PalletImageUrl,
		Placeholder = "https://.../image.gif или 123456789",
		Callback = function(val)
			SetPalletImage(val)
		end,
	})

	secPallets:Input({
		Flag = "PalletText",
		Title = "Текст по 4 сторонам паллеты",
		Desc = "Отображается сверху и снизу паллеты по краям",
		Value = State.PalletText,
		Placeholder = "Введите текст...",
		Callback = function(val)
			SetPalletText(val)
		end,
	})

	addColorpicker(secPallets, {
		Flag = "PalletColor",
		Title = "Основной цвет паллеты",
		Default = State.PalletColor,
		Callback = function(c)
			SetPalletColor(c)
		end,
	})

	secPallets:Toggle({
		Flag = "PalletTransparent",
		Title = "Прозрачная паллета при картинке",
		Desc = "Скрывает деревянную текстуру паллеты, пока применено изображение или GIF",
		Value = State.PalletTransparent,
		Callback = function(v)
			State.PalletTransparent = v
			if State.PalletCustomEnabled then
				PalletCustomizerAPI.RefreshAll()
			end
		end,
	})

	secPallets:Toggle({
		Flag = "PalletBorders",
		Title = "Боковые цветные рамки (Borders)",
		Desc = "Окрашивает 4 торца паллеты в доминирующий цвет картинки или каждого кадра GIF",
		Value = State.PalletBorders,
		Callback = function(v)
			State.PalletBorders = v
			if State.PalletCustomEnabled then
				PalletCustomizerAPI.RefreshAll()
			end
		end,
	})

	secPallets:Button({
		Title = "Сбросить настройки паллет по умолчанию",
		Icon = "lucide:rotate-ccw",
		Justify = "Center",
		Callback = function()
			PalletCustomizerAPI.ResetDefaults()
		end,
	})
	secPallets:Divider()
	if PalletCustomizerAPI.CanCustomAsset() then
		local saveFileName = ""
		local initialFiles = PalletCustomizerAPI.ListImages()
		local selectedSavedFile = initialFiles[1] or ""

		secPallets:Input({
			Title = "Имя файла для сохранения (без расширения)",
			Placeholder = "my_pallet_gif",
			Value = "",
			Callback = function(v)
				saveFileName = tostring(v or "")
			end,
		})

		local savedDropdown = secPallets:Dropdown({
			Title = "Сохранённые изображения в PalletImages",
			Values = (#initialFiles > 0) and initialFiles or { "(папка пуста)" },
			Value = (#initialFiles > 0) and initialFiles[1] or "(папка пуста)",
			Callback = function(v)
				if v ~= "(папка пуста)" then
					selectedSavedFile = v
				end
			end,
		})

		secPallets:Button({
			Title = "Сохранить текущую картинку / GIF в PalletImages",
			Icon = "lucide:save",
			Justify = "Center",
			Callback = function()
				local saved, err = PalletCustomizerAPI.SaveImage(saveFileName)
				if saved then
					selectedSavedFile = saved
					local updated = PalletCustomizerAPI.ListImages()
					pcall(function()
						savedDropdown:Refresh((#updated > 0) and updated or { "(папка пуста)" })
					end)
					WindUI:Notify({
						Title = "Сохранено",
						Content = "Файл: PalletImages/" .. saved,
						Icon = "lucide:check",
						Duration = 3,
					})
				else
					WindUI:Notify({
						Title = "Ошибка сохранения",
						Content = tostring(err),
						Icon = "lucide:alert-circle",
						Duration = 3,
					})
				end
			end,
		})

		secPallets:Button({
			Title = "Загрузить выбранный файл из PalletImages",
			Icon = "lucide:folder-open",
			Justify = "Center",
			Callback = function()
				local okLoad, why = PalletCustomizerAPI.LoadFile(selectedSavedFile)
				if not okLoad then
					WindUI:Notify({
						Title = "PalletImages",
						Content = tostring(why),
						Icon = "lucide:alert-circle",
						Duration = 3,
					})
				end
			end,
		})
	else
		secPallets:Paragraph({
			Title = "Локальный кэш недоступен",
			Desc = "Экзекутор не поддерживает writefile / getcustomasset. Вы можете использовать числовые Roblox Asset ID во вкладке выше.",
		})
	end

	-- 3. Map Visuals
	local secMapVisuals = T:Section({
		Title = "Map Visuals",
		Icon = "lucide:map",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	secMapVisuals:Dropdown({
		Flag = "MapTheme",
		Title = "Визуальная тема карты FTAP",
		Desc = "Перекрашивает траву, листву и дороги с полным сохранением оригинала",
		Values = {
			"Оригинал (Стандарт)",
			"Зимняя сказка (Snow)",
			"Сакура (Cherry Blossom)",
			"Неоновый Киберпанк (Cyber Dark)",
			"Золотая Осень (Autumn)",
			"Свой цвет карты (Custom)",
		},
		Value = "Оригинал (Стандарт)",
		Callback = function(v)
			State.MapTheme = v
			applyFTAPMapTheme()
		end,
	})

	addColorpicker(secMapVisuals, {
		Flag = "MapGrassColor",
		Title = "Свой цвет травы и листвы",
		Default = State.MapGrassColor,
		Callback = function(c)
			State.MapGrassColor = c
			if State.MapTheme == "Свой цвет карты (Custom)" then
				applyFTAPMapTheme()
			end
		end,
	})

	addColorpicker(secMapVisuals, {
		Flag = "MapGroundColor",
		Title = "Свой цвет дорог и камня",
		Default = State.MapGroundColor,
		Callback = function(c)
			State.MapGroundColor = c
			if State.MapTheme == "Свой цвет карты (Custom)" then
				applyFTAPMapTheme()
			end
		end,
	})

	secMapVisuals:Toggle({
		Flag = "MapNeonAccents",
		Title = "Неоновые границы участков и фонари",
		Value = false,
		Callback = function(v)
			State.MapNeonAccents = v
			updateMapNeonAccents()
		end,
	})
	secMapVisuals:Divider()
	secMapVisuals:Toggle({
		Flag = "OceanCustom",
		Title = "Кастомный Океан FTAP",
		Value = false,
		Callback = function(v)
			State.OceanCustom = v
			updateOceanVisuals()
		end,
	})

	addColorpicker(secMapVisuals, {
		Flag = "OceanColor",
		Title = "Цвет воды океана",
		Default = State.OceanColor,
		Callback = function(c)
			State.OceanColor = c
			if State.OceanCustom and not State.OceanRainbow then
				updateOceanVisuals()
			end
		end,
	})

	secMapVisuals:Dropdown({
		Flag = "OceanMaterial",
		Title = "Материал поверхности океана",
		Values = { "Glass", "Neon", "ForceField", "SmoothPlastic", "Foil" },
		Value = "Glass",
		Callback = function(v)
			State.OceanMaterial = v
			if State.OceanCustom then
				updateOceanVisuals()
			end
		end,
	})

	secMapVisuals:Toggle({
		Flag = "OceanRainbow",
		Title = "Радужный перелив океана",
		Value = false,
		Callback = function(v)
			State.OceanRainbow = v
			if not v and State.OceanCustom then
				updateOceanVisuals()
			end
		end,
	})
	secMapVisuals:Divider()

	secMapVisuals:Toggle({
		Flag = "DynamicWaterEnabled",
		Title = "Объёмная реалистичная вода с волнами (Realistic Water)",
		Desc = "Глубокий цвет, отражения и живые Beam-гребни волн без лагов и потери коллизий",
		Value = false,
		Callback = function(v)
			State.DynamicWaterEnabled = v
			applyDynamicTerrainWater()
		end,
	})

	secMapVisuals:Toggle({
		Flag = "NonSwimmableWater",
		Title = "Хождение по воде океана (Non-Swimmable Water)",
		Desc = "Делает поверхность океана FTAP твёрдой, чтобы не проваливаться в воду",
		Value = false,
		Callback = function(v)
			State.NonSwimmableWater = v
			applyNonSwimmableWater()
		end,
	})

	secMapVisuals:Slider({
		Flag = "WaterWaveSize",
		Title = "Высота морских волн",
		Step = 0.05,
		Value = { Min = 0, Max = 1.0, Default = 0.55 },
		Callback = function(v)
			State.WaterWaveSize = tonumber(v) or 0.55
			syncTerrainWaterProps()
		end,
	})

	secMapVisuals:Slider({
		Flag = "WaterWaveSpeed",
		Title = "Скорость движения волн",
		Step = 1,
		Value = { Min = 0, Max = 40, Default = 14 },
		Callback = function(v)
			State.WaterWaveSpeed = tonumber(v) or 14
			if State.DynamicWaterEnabled then
				applyDynamicTerrainWater()
			else
				syncTerrainWaterProps()
			end
		end,
	})

	secMapVisuals:Slider({
		Flag = "WaterTransparency",
		Title = "Прозрачность глубокой воды",
		Step = 0.05,
		Value = { Min = 0, Max = 1, Default = 0.18 },
		Callback = function(v)
			State.WaterTransparency = tonumber(v) or 0.18
			if State.DynamicWaterEnabled then
				applyDynamicTerrainWater()
			else
				syncTerrainWaterProps()
			end
		end,
	})

	addColorpicker(secMapVisuals, {
		Flag = "WaterColor",
		Title = "Цвет глубокой воды и волн",
		Default = State.WaterColor,
		Callback = function(c)
			State.WaterColor = c
			if State.DynamicWaterEnabled then
				applyDynamicTerrainWater()
			else
				syncTerrainWaterProps()
			end
		end,
	})
	secMapVisuals:Divider()

	secMapVisuals:Toggle({
		Flag = "VoidEffectEnabled",
		Title = "Эффект приближения к яме / бездне (Void Proximity)",
		Desc = "Плавный фиолетовый оттенок и лёгкое размытие вблизи ямы или края карты",
		Value = true,
		Callback = function(v)
			State.VoidEffectEnabled = v
		end,
	})

	secMapVisuals:Toggle({
		Flag = "PoisonCustom",
		Title = "Перекрасить ядовитую яму (Poison Hole)",
		Value = false,
		Callback = function(v)
			State.PoisonCustom = v
			updatePoisonVisuals()
		end,
	})

	addColorpicker(secMapVisuals, {
		Flag = "PoisonColor",
		Title = "Цвет свечения ямы",
		Default = State.PoisonColor,
		Callback = function(c)
			State.PoisonColor = c
			if State.PoisonCustom then
				updatePoisonVisuals()
			end
		end,
	})
end)()

-- ============================================================================
-- ВКЛАДКА 5: CAMERA & HUD (CAMERA & FOV, CROSSHAIR, TEMPO HUD & PERFORMANCE)
-- ============================================================================
;(function()
	local T = Tabs.CameraHUD

	local secCam = T:Section({
		Title = "Camera & FOV",
		Icon = "lucide:camera",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secCam:Toggle({
		Flag = "DisableRagdollBlur",
		Title = "Отключить размытие при регдолле FTAP (Disable Ragdoll Blur)",
		Desc = "Убирает мыльный блюр экрана, когда вас хватают и кидают в FTAP",
		Value = true,
		Callback = function(v)
			State.DisableRagdollBlur = v
			if not v then
				restoreRagdollBlurs()
			end
		end,
	})

	secCam:Toggle({
		Flag = "CustomFOV",
		Title = "Кастомное поле зрения (FOV)",
		Value = false,
		Callback = function(v)
			State.CustomFOV = v
			-- FOV применит общий обработчик на следующем кадре с учётом зума и скорости.
		end,
	})

	secCam:Slider({
		Flag = "FOVValue",
		Title = "Угол обзора (FOV)",
		Step = 1,
		Value = { Min = 40, Max = 120, Default = 85 },
		Callback = function(v)
			State.FOVValue = tonumber(v) or 85
		end,
	})

	secCam:Toggle({
		Flag = "FOVSmoothness",
		Title = "Плавная инерция смены FOV (FOV Smoothness)",
		Value = true,
		Callback = function(v)
			State.FOVSmoothness = v
		end,
	})

	secCam:Toggle({
		Flag = "OptifineZoomEnabled",
		Title = "Optifine Zoom (Клавиша C + Колесико 10..60 FOV)",
		Desc = "Зажмите C и крутите колесико мыши для плавной смены FOV от 10 до 60",
		Value = true,
		Callback = function(v)
			State.OptifineZoomEnabled = v
			if not v then
				IsOptifineZooming = false
				restoreLockedCameraZoomDist()
			end
		end,
	})

	secCam:Dropdown({
		Flag = "ZoomKeyChoice",
		Title = "Клавиша зажатия Optifine Zoom",
		Values = { "C", "Z", "X", "G", "LeftAlt" },
		Value = "C",
		Callback = function(v)
			IsOptifineZooming = false
			pcall(function()
				if type(v) == "string" and Enum.KeyCode[v] then
					State.ZoomKey = Enum.KeyCode[v]
				end
			end)
		end,
	})

	LiveUIRefs.SpeedLinesActive = secCam:Toggle({
		Flag = "SpeedLinesActive",
		Title = "Режим Speed Lines & Velocity FOV (Клавиша V)",
		Desc = "При высокой скорости (> порога) включает экранные линии скорости и мягкий рывок FOV",
		Value = false,
		Callback = function(v)
			if IsSyncingLiveUI then
				return
			end
			State.SpeedLinesActive = v
			createSpeedLinesUI()
		end,
	})

	secCam:Slider({
		Flag = "SpeedThreshold",
		Title = "Порог скорости для Speed Lines",
		Step = 5,
		Value = { Min = 20, Max = 120, Default = 45 },
		Callback = function(v)
			State.SpeedThreshold = tonumber(v) or 45
		end,
	})

	secCam:Toggle({
		Flag = "SpeedFOVEnabled",
		Title = "Динамическое расширение FOV на скорости (+12°)",
		Desc = "Плавно расширяет угол обзора при активном режиме Speed Lines [V]",
		Value = true,
		Callback = function(v)
			State.SpeedFOVEnabled = v
		end,
	})

	secCam:Toggle({
		Flag = "RealFirstPerson",
		Title = "Видимые руки и тело от 1-го лица (Real FP)",
		Desc = "Отлично сочетается с лучом граба из руки",
		Value = false,
		Callback = function(v)
			State.RealFirstPerson = v
			if not v and LocalPlayer.Character and Workspace.CurrentCamera then
				local head = LocalPlayer.Character:FindFirstChild("Head")
				if head and (Workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < 1.8 then
					for _, part in ipairs(LocalPlayer.Character:GetChildren()) do
						if part:IsA("BasePart") and part.Name ~= "Head" and part.Name ~= "HumanoidRootPart" then
							part.LocalTransparencyModifier = 1
						end
					end
				end
			end
		end,
	})

	secCam:Slider({
		Flag = "RFPArmTrans",
		Title = "Прозрачность рук от 1-го лица",
		Step = 0.05,
		Value = { Min = 0, Max = 0.85, Default = 0.15 },
		Callback = function(v)
			State.RFPArmTrans = tonumber(v) or 0.15
		end,
	})

	secCam:Toggle({
		Flag = "UnlockZoom",
		Title = "Снять лимит отдаления камеры",
		Value = false,
		Callback = function(v)
			State.UnlockZoom = v
			if not v and SavedZoomMinDist == nil then
				LocalPlayer.CameraMaxZoomDistance = OriginalCamera.MaxZoom
			end
		end,
	})

	secCam:Slider({
		Flag = "MaxZoom",
		Title = "Максимальный зум камеры",
		Step = 10,
		Value = { Min = 20, Max = 1000, Default = 250 },
		Callback = function(v)
			State.MaxZoom = tonumber(v) or 250
		end,
	})

	secCam:Toggle({
		Flag = "StretchEnabled",
		Title = "Растяг экрана (Aspect Ratio / 4:3)",
		Value = false,
		Callback = function(v)
			State.StretchEnabled = v
		end,
	})

	secCam:Slider({
		Flag = "StretchRatio",
		Title = "Коэффициент растяга (0.75 = 4:3)",
		Step = 0.05,
		Value = { Min = 0.55, Max = 1.15, Default = 0.80 },
		Callback = function(v)
			State.StretchRatio = tonumber(v) or 0.80
		end,
	})

	secCam:Toggle({
		Flag = "CinemaBars",
		Title = "Кинематографичные полосы (Cinema Bars)",
		Desc = "Чёрные рамки сверху и снизу для красивых эдитов и клипов",
		Value = false,
		Callback = function(v)
			State.CinemaBars = v
			updateCinemaBars()
		end,
	})

	local secCross = T:Section({
		Title = "Crosshair",
		Icon = "lucide:crosshair",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	secCross:Toggle({
		Flag = "CrosshairEnabled",
		Title = "Включить кастомный прицел",
		Value = false,
		Callback = function(v)
			State.CrosshairEnabled = v
			if not v then
				UserInputService.MouseIconEnabled = true
			elseif State.HideMouseIcon then
				UserInputService.MouseIconEnabled = false
			end
		end,
	})

	secCross:Dropdown({
		Flag = "CrosshairStyle",
		Title = "Форма прицела",
		Values = {
			"Крест с точкой (Plus + Dot)",
			"Классический крест (Cross)",
			"Точка (Dot)",
			"Кольцо (Circle)",
			"Вращающийся сюрикен (Spin)",
		},
		Value = "Крест с точкой (Plus + Dot)",
		Callback = function(v)
			State.CrosshairStyle = v
		end,
	})

	secCross:Slider({
		Flag = "CrosshairSize",
		Title = "Размер прицела",
		Step = 1,
		Value = { Min = 3, Max = 28, Default = 10 },
		Callback = function(v)
			State.CrosshairSize = tonumber(v) or 10
		end,
	})

	secCross:Slider({
		Flag = "CrosshairThickness",
		Title = "Толщина линий",
		Step = 1,
		Value = { Min = 1, Max = 6, Default = 2 },
		Callback = function(v)
			State.CrosshairThickness = tonumber(v) or 2
		end,
	})

	secCross:Slider({
		Flag = "CrosshairGap",
		Title = "Центральный зазор (Gap)",
		Step = 1,
		Value = { Min = 0, Max = 20, Default = 5 },
		Callback = function(v)
			State.CrosshairGap = tonumber(v) or 5
		end,
	})

	addColorpicker(secCross, {
		Flag = "CrosshairColor",
		Title = "Цвет прицела",
		Default = State.CrosshairColor,
		Callback = function(c)
			State.CrosshairColor = c
		end,
	})

	secCross:Toggle({
		Flag = "CrosshairRainbow",
		Title = "Радужный прицел",
		Value = false,
		Callback = function(v)
			State.CrosshairRainbow = v
		end,
	})

	secCross:Toggle({
		Flag = "HideMouseIcon",
		Title = "Скрывать стандартную иконку курсора",
		Value = false,
		Callback = function(v)
			State.HideMouseIcon = v
			if State.CrosshairEnabled then
				UserInputService.MouseIconEnabled = not v
			end
		end,
	})

	local secHUD = T:Section({
		Title = "Tempo HUD & Performance",
		Icon = "lucide:gauge",
		Box = true,
		BoxBorder = true,
		Opened = false,
	})

	secHUD:Toggle({
		Flag = "HUDEnabled",
		Title = "Показывать оверлей Tempo HUD",
		Desc = "Стильная стеклянная панель с FPS, Пингом, Временем и Пресетом",
		Value = true,
		Callback = function(v)
			State.HUDEnabled = v
			updateHUDPosition()
		end,
	})

	secHUD:Dropdown({
		Flag = "HUDPosition",
		Title = "Расположение HUD на экране",
		Values = {
			"Сверху справа",
			"Сверху слева",
			"Сверху по центру",
			"Снизу слева",
		},
		Value = "Сверху справа",
		Callback = function(v)
			State.HUDPosition = v
			updateHUDPosition()
		end,
	})

	addColorpicker(secHUD, {
		Flag = "HUDColor",
		Title = "Акцентный цвет рамки HUD",
		Default = State.HUDColor,
		Callback = function(c)
			State.HUDColor = c
		end,
	})

	secHUD:Toggle({
		Flag = "HUDRainbow",
		Title = "Радужная подсветка рамки HUD",
		Value = false,
		Callback = function(v)
			State.HUDRainbow = v
		end,
	})
	secHUD:Divider()

	secHUD:Toggle({
		Flag = "FPSBoost",
		Title = "Режим повышения FPS (SmoothPlastic + Без теней)",
		Value = false,
		Callback = function(v)
			State.FPSBoost = v
			applyFPSBoost(v)
		end,
	})
end)()

-- ============================================================================
-- ВКЛАДКА 6: CONFIGS (СОХРАНЕНИЕ / ЗАГРУЗКА / СБРОС STATE В JSON)
-- ============================================================================
;(function()
	local CONFIG_FOLDER = "TempoConfigs"
	local TRANSIENT_KEYS = {
		PalletAnim = true,
		IdleTime = true,
	}

	local function isColor3Val(v)
		if typeof(v) == "Color3" then
			return true
		end
		return type(v) == "table"
			and type(v.R) == "number"
			and type(v.G) == "number"
			and type(v.B) == "number"
			and v.__type == nil
	end

	local function isEnumItemVal(v)
		return typeof(v) == "EnumItem"
	end

	local function cloneStateValue(v)
		if isColor3Val(v) then
			return Color3.new(v.R, v.G, v.B)
		end
		return v
	end

	-- Снимок дефолтного State для точного сброса (Reset)
	local DefaultStateSnapshot = RegisteredUIControls.__DefaultState or {}

	-- Сериализация Color3 / EnumItem / примитивов для JSONEncode
	local function serializeStateValue(v)
		if isColor3Val(v) then
			return {
				__type = "Color3",
				r = math.round(math.clamp(v.R, 0, 1) * 255),
				g = math.round(math.clamp(v.G, 0, 1) * 255),
				b = math.round(math.clamp(v.B, 0, 1) * 255),
			}
		elseif isEnumItemVal(v) then
			return {
				__type = "EnumItem",
				enumType = tostring(v.EnumType),
				name = tostring(v.Name),
			}
		end
		local vt = type(v)
		if vt == "boolean" or vt == "number" or vt == "string" then
			return v
		end
		return nil
	end

	-- Десериализация обратно в Color3 / EnumItem / примитивы после JSONDecode
	local function deserializeStateValue(raw, fallback)
		if type(raw) == "table" then
			if raw.__type == "Color3" or (raw.r ~= nil and raw.g ~= nil and raw.b ~= nil) then
				local r = math.clamp(tonumber(raw.r) or 255, 0, 255)
				local g = math.clamp(tonumber(raw.g) or 255, 0, 255)
				local b = math.clamp(tonumber(raw.b) or 255, 0, 255)
				return Color3.fromRGB(r, g, b)
			elseif raw.__type == "EnumItem" and type(raw.enumType) == "string" and type(raw.name) == "string" then
				local ok, enumItem = pcall(function()
					return Enum[raw.enumType][raw.name]
				end)
				if ok and enumItem ~= nil then
					return enumItem
				end
				return fallback
			elseif #raw == 3 and type(raw[1]) == "number" and type(raw[2]) == "number" and type(raw[3]) == "number" then
				return Color3.fromRGB(
					math.clamp(raw[1], 0, 255),
					math.clamp(raw[2], 0, 255),
					math.clamp(raw[3], 0, 255)
				)
			end
			return fallback
		elseif type(raw) == "string" then
			if fallback ~= nil and isEnumItemVal(fallback) then
				local et, en = raw:match("^Enum%.([%w_]+)%.([%w_]+)$")
				if not et then
					et, en = raw:match("^([%w_]+)%.([%w_]+)$")
				end
				if et and en then
					local ok, enumItem = pcall(function()
						return Enum[et][en]
					end)
					if ok and enumItem ~= nil then
						return enumItem
					end
				end
				return fallback
			end
			return raw
		elseif type(raw) == "boolean" or type(raw) == "number" then
			return raw
		end
		return fallback
	end

	local function serializeStateTable(srcState)
		local payload = {}
		for k, v in pairs(srcState) do
			if not TRANSIENT_KEYS[k] then
				local encodedVal = serializeStateValue(v)
				if encodedVal ~= nil then
					payload[k] = encodedVal
				end
			end
		end
		return payload
	end

	local function syncUIControlsFromState()
		IsSyncingConfigUI = true
		for flag, entry in pairs(RegisteredUIControls) do
			if flag ~= "__DefaultState" then
				local val = State[flag]
				if val ~= nil and type(entry) == "table" and entry.Element then
					pcall(function()
						if entry.Kind == "Dropdown" and type(entry.Element.Select) == "function" then
							entry.Element:Select(val)
						elseif type(entry.Element.Set) == "function" then
							entry.Element:Set(val)
						end
					end)
				end
			end
		end
		IsSyncingConfigUI = false
	end

	-- Полное применение текущих значений State ко всем модулям визуалов
	local function applyLoadedStateToVisuals()
		applyLightingTechnology(State.LightingTech)
		pcall(function()
			Lighting.GlobalShadows = State.GlobalShadows
			if State.NoFog then
				Lighting.FogEnd = 1000000
			end
		end)

		applySkyboxConfig(State.SkyPreset, State.CustomSkyId)
		syncPostEffects()
		if State.CustomLighting or State.Fullbright or State.ActivePreset ~= "Стандарт (Сброс)" or State.TimeCycleEnabled then
			syncLightingProperties(true)
			if not State.NoFog and not State.Fullbright then
				updateFog()
			end
		elseif State.FogDensityManual or State.FogColorManual then
			updateFog()
		else
			restoreOriginalLighting()
		end

		syncCloudsEngine()
		syncLowCloudsLayer()

		applySeasonMapPaint(State.CurrentSeason)
		if (State.SeasonsEnabled or State.AutoSeasonCycle) and State.AutoWeather then
			syncSeasonAutoWeather()
		end
		syncWeatherEngine()

		applyFTAPMapTheme()
		updateMapNeonAccents()
		applyWetMapShader()
		updateOceanVisuals()
		updatePoisonVisuals()
		applyNonSwimmableWater()
		applyDynamicTerrainWater()

		if not State.GrabEnabled then
			clearGrabFX(true, true)
		end

		TogglePalletEnabled(State.PalletCustomEnabled == true)
		if State.PalletCustomEnabled then
			if State.PalletImageUrl ~= "" then
				SetPalletImage(State.PalletImageUrl)
			end
			SetPalletText(State.PalletText)
			SetPalletColor(State.PalletColor)
			if PalletCustomizerAPI and PalletCustomizerAPI.RefreshAll then
				PalletCustomizerAPI.RefreshAll()
			end
		end

		if State.SelfChamsEnabled then
			applySelfChams()
		else
			restoreSelfChams()
		end
		if CosmeticObjects.ApplyIdleMagicColor then
			CosmeticObjects.ApplyIdleMagicColor()
		end
		if not State.IdleVFXEnabled and CosmeticObjects.SetIdleAuraActive then
			CosmeticObjects.SetIdleAuraActive(false, tick())
		end
		rebuildCosmetics()

		if not State.ChamsEnabled and not State.NametagsEnabled then
			for plr in pairs(PlayerVisuals) do
				clearPlayerVisual(plr)
			end
		end
		if not State.PalletGlowEnabled then
			clearAllPallets()
		end
		if not State.PCLDEnabled then
			clearAllPCLD()
		end
		if not State.VoidEffectEnabled then
			clearVoidProximityEffect()
		end

		applyFPSBoost(State.FPSBoost == true)
		if not State.DisableRagdollBlur then
			restoreRagdollBlurs()
		end
		if not State.SpeedLinesActive and SpeedLinesUI then
			SpeedLinesUI.ImageTransparency = 1
		end
		-- Не перебиваем зажатый Optifine: FOV принадлежит кадровому обработчику.
		if SavedZoomMinDist == nil then
			LocalPlayer.CameraMaxZoomDistance = State.UnlockZoom and State.MaxZoom or OriginalCamera.MaxZoom
		end
		updateCinemaBars()
		updateScreenSpaceShaders()
		updateHUDPosition()
		if OverlayGui then
			local hud = OverlayGui:FindFirstChild("TempoHUD")
			if hud then
				hud.Visible = (State.HUDEnabled == true)
			end
		end

		if GRAB_SKIN_TEXTURES[State.GrabSkin] == nil then
			State.GrabSkin = "Default"
		end

		syncUIControlsFromState()
	end

	local function sanitizeConfigName(raw)
		local name = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
		name = name:gsub("%.json$", "")
		name = name:gsub("[^%w_%-]", "_")
		name = name:gsub("_+", "_"):gsub("^_+", ""):gsub("_+$", "")
		if name == "" then
			return "default"
		end
		return name
	end

	local function ensureConfigFolder()
		if type(isfolder) == "function" and type(makefolder) == "function" then
			local ok, exists = pcall(isfolder, CONFIG_FOLDER)
			if ok and not exists then
				pcall(makefolder, CONFIG_FOLDER)
			end
		end
	end

	local function scanConfigFolder()
		local results = {}
		if type(listfiles) ~= "function" then
			return results
		end
		ensureConfigFolder()
		local ok, files = pcall(listfiles, CONFIG_FOLDER)
		if not ok or type(files) ~= "table" then
			return results
		end
		for _, path in ipairs(files) do
			if type(path) == "string" then
				local base = path:match("([^/\\]+)%.json$")
				if base and base ~= "" then
					table.insert(results, base)
				end
			end
		end
		table.sort(results)
		return results
	end

	local function saveConfigToFile(rawName)
		if type(writefile) ~= "function" then
			return false, "Экзекутор не поддерживает writefile"
		end
		ensureConfigFolder()
		local cleanName = sanitizeConfigName(rawName)
		local filePath = CONFIG_FOLDER .. "/" .. cleanName .. ".json"

		local serialized = serializeStateTable(State)
		local okEnc, jsonStr = pcall(function()
			return HttpService:JSONEncode(serialized)
		end)
		if not okEnc or type(jsonStr) ~= "string" then
			return false, "Ошибка JSONEncode: " .. tostring(jsonStr)
		end

		local okWr, wrErr = pcall(writefile, filePath, jsonStr)
		if not okWr then
			return false, "Ошибка записи файла: " .. tostring(wrErr)
		end
		return true, cleanName
	end

	local function loadConfigFromFile(rawName)
		if type(readfile) ~= "function" then
			return false, "Экзекутор не поддерживает readfile"
		end
		local cleanName = sanitizeConfigName(rawName)
		local filePath = CONFIG_FOLDER .. "/" .. cleanName .. ".json"

		if type(isfile) == "function" then
			local okEx, exists = pcall(isfile, filePath)
			if okEx and not exists then
				return false, "Файл не найден: " .. filePath
			end
		end

		local okRd, jsonStr = pcall(readfile, filePath)
		if not okRd or type(jsonStr) ~= "string" or jsonStr == "" then
			return false, "Не удалось прочитать " .. filePath
		end

		local okDec, decoded = pcall(function()
			return HttpService:JSONDecode(jsonStr)
		end)
		if not okDec or type(decoded) ~= "table" then
			return false, "Повреждённый JSON в " .. filePath
		end

		-- Сначала применяем базовый пресет (если выбран), затем накладываем сохранённые поля State
		local rawPreset = type(decoded.ActivePreset) == "string" and decoded.ActivePreset or "Стандарт (Сброс)"
		local targetPreset = TempoEffects.ResolvePresetName(rawPreset)
		decoded.ActivePreset = targetPreset
		if targetPreset ~= "Стандарт (Сброс)" and PRESETS[targetPreset] then
			applyPreset(targetPreset)
		else
			restoreOriginalLighting()
		end

		for k, defaultVal in pairs(DefaultStateSnapshot) do
			if decoded[k] ~= nil and not TRANSIENT_KEYS[k] then
				State[k] = deserializeStateValue(decoded[k], defaultVal)
			else
				State[k] = cloneStateValue(defaultVal)
			end
		end

		applyLoadedStateToVisuals()
		return true, cleanName
	end

	local function resetConfigToDefaults()
		resetAllVisuals()
		for k, defaultVal in pairs(DefaultStateSnapshot) do
			State[k] = cloneStateValue(defaultVal)
		end
		applyLoadedStateToVisuals()
	end

	-- Построение UI вкладки Configs
	local T = Tabs.Configs
	local EMPTY_PLACEHOLDER = "(нет сохранённых конфигов)"
	local typedConfigName = "default"
	local initialList = scanConfigFolder()
	local selectedConfigName = initialList[1] or "default"

	local secSave = T:Section({
		Title = "Create & Save",
		Icon = "lucide:save",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	local configNameInput = secSave:Input({
		Title = "Config Name",
		Desc = "Файл будет сохранён по пути TempoConfigs/<имя>.json",
		Value = "default",
		Placeholder = "Введите название конфига...",
		Callback = function(val)
			typedConfigName = sanitizeConfigName(val)
		end,
	})

	local configListDropdown

	local function refreshConfigDropdown(preferredSelection)
		local list = scanConfigFolder()
		local displayValues = (#list > 0) and list or { EMPTY_PLACEHOLDER }
		local pick = preferredSelection or selectedConfigName
		if #list > 0 then
			local found = false
			for _, item in ipairs(list) do
				if item == pick then
					found = true
					break
				end
			end
			if not found then
				pick = list[1]
			end
			selectedConfigName = pick
		else
			pick = EMPTY_PLACEHOLDER
		end
		if configListDropdown then
			pcall(function()
				configListDropdown:Refresh(displayValues)
				configListDropdown:Select(pick)
			end)
		end
	end

	secSave:Button({
		Title = "Save Config",
		Desc = "Сохранить текущий State в TempoConfigs/<имя>.json",
		Icon = "lucide:save",
		Color = Color3.fromHex("#7C3AED"),
		Justify = "Center",
		Callback = function()
			local ok, resultOrErr = saveConfigToFile(typedConfigName)
			if ok then
				selectedConfigName = resultOrErr
				refreshConfigDropdown(resultOrErr)
				WindUI:Notify({
					Title = "Config Saved",
					Content = "Сохранён файл TempoConfigs/" .. resultOrErr .. ".json",
					Icon = "lucide:check",
					Duration = 3,
				})
			else
				WindUI:Notify({
					Title = "Save Error",
					Content = tostring(resultOrErr),
					Icon = "lucide:alert-circle",
					Duration = 4,
				})
			end
		end,
	})

	local secLoad = T:Section({
		Title = "Load & Manage Configs",
		Icon = "lucide:folder-open",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	configListDropdown = secLoad:Dropdown({
		Title = "Saved Configs (TempoConfigs)",
		Desc = "Автоматическое сканирование папки TempoConfigs",
		Values = (#initialList > 0) and initialList or { EMPTY_PLACEHOLDER },
		Value = (#initialList > 0) and initialList[1] or EMPTY_PLACEHOLDER,
		SearchBarEnabled = true,
		Callback = function(val)
			if val and val ~= EMPTY_PLACEHOLDER then
				selectedConfigName = val
				typedConfigName = val
				pcall(function()
					if configNameInput and configNameInput.Set then
						configNameInput:Set(val)
					end
				end)
			end
		end,
	})

	secLoad:Button({
		Title = "Load Config",
		Desc = "Прочитать выбранный JSON и применить все визуалы",
		Icon = "lucide:download",
		Color = Color3.fromHex("#06B6D4"),
		Justify = "Center",
		Callback = function()
			local target = (selectedConfigName ~= EMPTY_PLACEHOLDER and selectedConfigName ~= "")
				and selectedConfigName
				or typedConfigName
			local ok, resultOrErr = loadConfigFromFile(target)
			if ok then
				WindUI:Notify({
					Title = "Config Loaded",
					Content = "Применён конфиг TempoConfigs/" .. resultOrErr .. ".json",
					Icon = "lucide:refresh-cw",
					Duration = 3,
				})
			else
				WindUI:Notify({
					Title = "Load Error",
					Content = tostring(resultOrErr),
					Icon = "lucide:alert-circle",
					Duration = 4,
				})
			end
		end,
	})

	secLoad:Button({
		Title = "Refresh List",
		Desc = "Пересканировать папку TempoConfigs",
		Icon = "lucide:refresh-cw",
		Justify = "Center",
		Callback = function()
			refreshConfigDropdown()
			WindUI:Notify({
				Title = "Configs Updated",
				Content = "Список файлов TempoConfigs обновлён.",
				Icon = "lucide:folder-sync",
				Duration = 2,
			})
		end,
	})

	secLoad:Button({
		Title = "Delete Config",
		Desc = "Удалить выбранный файл из TempoConfigs",
		Icon = "lucide:trash-2",
		Justify = "Center",
		Callback = function()
			if type(delfile) ~= "function" then
				WindUI:Notify({
					Title = "Delete Unavailable",
					Content = "Экзекутор не поддерживает delfile.",
					Icon = "lucide:alert-circle",
					Duration = 3,
				})
				return
			end
			local cleanName = sanitizeConfigName(selectedConfigName)
			local path = CONFIG_FOLDER .. "/" .. cleanName .. ".json"
			local okDel = pcall(delfile, path)
			refreshConfigDropdown()
			WindUI:Notify({
				Title = okDel and "Config Deleted" or "Delete Error",
				Content = okDel and ("Удалён файл " .. path) or ("Не удалось удалить " .. path),
				Icon = okDel and "lucide:trash-2" or "lucide:alert-circle",
				Duration = 3,
			})
		end,
	})

	local secReset = T:Section({
		Title = "Reset Configuration",
		Icon = "lucide:rotate-ccw",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secReset:Button({
		Title = "Reset",
		Desc = "Сбросить State и все визуалы к исходным значениям по умолчанию",
		Icon = "lucide:rotate-ccw",
		Color = Color3.fromHex("#F59E0B"),
		Justify = "Center",
		Callback = function()
			resetConfigToDefaults()
			WindUI:Notify({
				Title = "Config Reset",
				Content = "Все настройки State и визуалы сброшены по умолчанию.",
				Icon = "lucide:check",
				Duration = 3,
			})
		end,
	})
end)()

-- ============================================================================
-- ВКЛАДКА 7: SETTINGS (ОФОРМЛЕНИЕ ИНТЕРФЕЙСА И УПРАВЛЕНИЕ СКРИПТОМ)
-- ============================================================================
;(function()
	local T = Tabs.Settings

	local secUI = T:Section({
		Title = "Interface Appearance",
		Icon = "lucide:palette",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	local themeList = {
		"Tempo Aurora",
		"Tempo Sakura",
		"Tempo Cyber",
		"Dark",
		"Midnight",
		"Violet",
		"Sky",
		"Cotton Candy",
		"Rose",
		"Amber",
		"Emerald",
		"Crimson",
		"Indigo",
		"Monokai Pro",
		"Mellowsi",
		"Rainbow",
		"Light",
	}

	secUI:Dropdown({
		Flag = "UIThemeName",
		Title = "Тема оформления меню",
		Values = themeList,
		Value = "Tempo Aurora",
		SearchBarEnabled = true,
		Callback = function(themeName)
			pcall(function()
				WindUI:SetTheme(themeName)
			end)
		end,
	})

	secUI:Toggle({
		Flag = "UITransparent",
		Title = "Полупрозрачный стеклянный фон окна",
		Value = true,
		Callback = function(v)
			pcall(function()
				Window:ToggleTransparency(v)
			end)
		end,
	})

	secUI:Slider({
		Flag = "UIScale",
		Title = "Масштаб интерфейса (UI Scale)",
		Step = 0.05,
		Value = { Min = 0.75, Max = 1.25, Default = 1.0 },
		Callback = function(v)
			pcall(function()
				Window:SetUIScale(tonumber(v) or 1.0)
			end)
		end,
	})

	secUI:Toggle({
		Flag = "StreamerAnonymous",
		Title = "Режим стримера (Скрыть ник и аватар в меню)",
		Value = false,
		Callback = function(v)
			pcall(function()
				if Window.User and Window.User.SetAnonymous then
					Window.User:SetAnonymous(v)
				end
			end)
		end,
	})

	secUI:Keybind({
		Flag = "MenuToggleKey",
		Title = "Клавиша открытия / скрытия меню",
		Desc = "Нажмите для смены горячей клавиши (по умолчанию RightShift)",
		Value = "RightShift",
		Callback = function()
			pcall(function()
				Window:Toggle()
			end)
		end,
	})


	local secManage = T:Section({
		Title = "Script Control",
		Icon = "lucide:power",
		Box = true,
		BoxBorder = true,
		Opened = true,
	})

	secManage:Button({
		Title = "Полностью выгрузить Tempo Visuals",
		Desc = "Отключает все соединения, очищает эффекты и закрывает интерфейс",
		Icon = "lucide:power",
		Color = Color3.fromHex("#EF4444"),
		Justify = "Center",
		Callback = function()
			fullDestroy()
		end,
	})
end)()

pcall(function()
	Window:SelectTab(1)
end)

WindUI:Notify({
	Title = "Tempo Visuals загружен",
	Content = "Добро пожаловать! Нажмите RightShift для скрытия/открытия меню.",
	Icon = "lucide:sparkles",
	Duration = 5,
})
