# Tempo — плавная пространственная аура рун

Реализация находится в `EndorisVisuals.luau`. Изменения в этой версии:

## Геометрия

- Сохранены **96 знаков и 12 форм**.
- Все штрихи стали толще и получили усиленное прямоугольное сечение. Вместо прежних плоских ромбов теперь используются **12-рёберные октаэдры**, вместо контурных треугольников — **6-рёберные тетраэдры**.
- У крупных букв есть передний и задний контуры с настоящими перемычками по глубине. Всего 26 знаков имеют пространственную раскладку рёбер; остальные тоже состоят из объёмных, а не рисованных штрихов.
- Пул ограничен **461 штрихом + 1 невидимым контейнером**. Все 462 Part зарегистрированы через `Debris:AddItem(part, 300)`. Геометрия обновляется одним пакетом `BulkMoveTo` до 60 раз в секунду, без создания деталей каждый кадр.

## Композиция и анимация

- Три пояса расположены на радиусах **12–16, 17–22 и 22–28 стадов** от центра поля. Крупная H-руна отодвинута на 14 стадов вперёд и на 4 в сторону относительно горизонтального направления персонажа; она не стоит прямо на центральной оси.
- Размер и яркость связаны с глубиной: **12 крупных передних акцентов, 36 средних знаков и 48 более тихих дальних**. Главный знак имеет яркость 0,98, остальные крупные — 0,84–0,94, средние — 0,70–0,82, дальние — 0,50–0,64. Цвет остаётся единым для шейдерного пресета.
- Появление занимает **2,4 секунды**: общий Sine InOut и индивидуальные smoothstep-задержки дают мягкую волну от ближнего пояса к дальнему. Резкого выброса искр при включении больше нет.
- Вместо постоянного вращения — ограниченное покачивание, медленный дрейф, радиальное «дыхание» на 1,2% и едва заметное изменение яркости. Крупные акценты двигаются сдержаннее фоновых знаков. Фазы рассчитываются по времени, а не числу кадров.
- Защитная зона камеры учитывает размер знака: для мелких растворение происходит примерно на 4–8 стадах, для главного — на 6,5–10,5. Ближе внутренней границы знак невидим. Это локальное затухание геометрии, а не отключение всей ауры.
- 18 тонких связей соединяют ближайшие знаки. У них прозрачные концы; яркость ограничена более тихим из двух знаков. Связь гаснет, если любой конец скрыт камерой или ещё не появился. 33 готовых градиента переиспользуются: в покадровом цикле не создаются NumberSequence. Композиция и связи сохраняются до пересоздания пула, чтобы при повторном появлении ничего не перемешивалось.
- При близком повторном простое центр мягко догоняет новую позицию. При смещении более шести стадов видимое старое поле сначала растворяется за 1,6 секунды, затем новое появляется на новом месте. Движение отменяет ожидающее появление.
- Bloom ослаблен, искры мельче, мягко загораются и гаснут в течение жизни и слегка поднимаются; объём эмиттера расширен до 60×26×60. Новые Instance и Tween в покадровом цикле не создаются.

## Цвет и слишком светлые шейдеры

В **Player → эффекты движения** доступны два новых переключателя, оба включены по умолчанию:

1. **«Цвет рун под шейдерный пресет»** (`IdleAutoShaderColor`) — палитра вычисляется из ColorShift/Fog/Atmosphere/CC выбранного пресета. Насыщенность усиливается, чтобы Neon не становился белым. Искры, все рёбра и связи перекрашиваются вместе, без пересоздания пула. Обработаны все 40 пресетов и текущая палитра Live Cycle. Без шейдера используется ручной золотой цвет.
2. **«Скрывать руны на слишком светлых шейдерах»** (`IdleHideOnBrightShaders`) — автоматически скрывает ауру на девяти светлых пресетах: Bright Morning, Crisp Alpine, Mediterranean Sun, Pacific Coast, RTX Realistic Midday, Desert Mirage, Arctic Blizzard, Pale Frost и Winter Frost. Также учитываются Fullbright, ручная Brightness ≥ 3.2 и ExposureCompensation ≥ 0.65.

Список светлых сцен — политика по числовым параметрам пресетов и двум белым снежным сценам, а не измерение картинки на экране. В конкретном клиенте внешний вид ещё нужно проверить.

При переходе на светлую сцену скрываются геометрия, связи и Bloom, старые искры очищаются сразу, чтобы не оставлять пересвеченный след. Основной переключатель `IdleVFXEnabled` **не изменяется**. При возвращении на тёмную сцену руны снова могут появиться автоматически, если персонаж уже простоял 5 секунд.

Для ручного цвета выключите автоцвет и используйте расположенный ниже colorpicker. Для принудительного показа на светлом пресете выключите автоскрытие. Обе настройки сохраняются в конфиг.

## Сохранённое поведение

Активация после 5 секунд стояния на земле; рагдолл, прыжок, сидение и движение сбрасывают таймер. Появление 2,4 секунды, обычное затухание после движения 12 секунд (настройка 8–30). При движении поле остаётся на месте. Единственный Tween коэффициента ауры отменяется при повторной активации. Создаётся отдельный Bloom, но не PointLight; Ambient/Fog/экспозиция шейдера не меняются. Респавн, удаление частей, Debris и полная выгрузка обслуживаются явной очисткой.

## Общая политика палитры

Этот helper расположен после таблицы PRESETS, до функций освещения. applyPreset и сброс освещения вызывают SyncIdleRuneStyle сразу; ручные изменения освещения проверяются не чаще четырёх раз в секунду.

```luau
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
```

## Тело Idle-контроллера

Код уже установлен. Это тело изолированного `;(function() ... end)()` модуля перед существующим Heartbeat. Повторно вставлять его или добавлять второй цикл не нужно.

```luau
local hostHRP, hostCharacter
local IdleFolder, IdleCloud, IdlePE, IdleBlend, IdleBloom
local idleGeometry, idleLinks = {}, {}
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
	safeDestroy(IdleBlend)
	safeDestroy(IdleBloom)
	for _, part in ipairs(idleParts) do safeDestroy(part) end
	for _, beam in ipairs(idleLinks) do safeDestroy(beam) end
	table.clear(idleGeometry)
	table.clear(idleLinks)
	table.clear(idleLinkNodes)
	table.clear(idleParts)
	table.clear(idleFrames)
	hostHRP, hostCharacter = nil, nil
	IdleFolder, IdleCloud, IdlePE, IdleBlend, IdleBloom = nil, nil, nil, nil, nil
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
	local goldenAngle = math.pi * (3 - math.sqrt(5))
	for i, node in ipairs(idleGeometry) do
		-- Небольшой передний ансамбль, средний слой и более тихая дальняя россыпь.
		local band = i <= 12 and 0 or (i <= 48 and 1 or 2)
		local radius = idleRandom:NextNumber(12 + band * 5, 16 + band * 6)
		local angle = i * goldenAngle + phase
		-- Большая часть знаков над землёй, а не в невидимой нижней полусфере.
		local height = -0.8 + (((i * 37) % IDLE_POOL_SIZE) + 0.5) / IDLE_POOL_SIZE * 16
		node.Offset = Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius)
		-- Плоскость знака обращена к центру облака, но остаётся настоящей 3D-геометрией.
		node.BaseAngles = Vector3.new(idleRandom:NextNumber(-0.16, 0.16), angle,
			idleRandom:NextNumber(-0.2, 0.2))
		node.Angles = node.BaseAngles
		node.RevealDelay = band * 0.14 + idleRandom:NextNumber(0, 0.1)
	end
	if idleGeometry[1] and hostHRP then
		-- Асимметричный акцент: крупный знак не занимает центр взгляда.
		local look = hostHRP.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local forward = flat.Magnitude > 0.001 and flat * (1 / flat.Magnitude) or Vector3.new(0, 0, -1)
		local right = Vector3.new(-forward.Z, 0, forward.X)
		idleGeometry[1].Offset = forward * 14 + right * 4 + Vector3.new(0, 3, 0)
		idleGeometry[1].BaseAngles = Vector3.new(0, math.atan2(forward.X, forward.Z), 0.06)
		idleGeometry[1].Angles = idleGeometry[1].BaseAngles
		idleGeometry[1].RevealDelay = 0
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
	if IdleBloom and IdleBloom.Parent then IdleBloom.Intensity = 0.32 * alpha end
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
	for i, node in ipairs(idleGeometry) do
		local phase = node.MotionPhase
		local wave = math.clamp((alpha - node.RevealDelay) / (1 - node.RevealDelay), 0, 1)
		local visibility = wave * wave * (3 - 2 * wave)
		local breath = math.sin(idleClock * 0.24 + phase)
		local drift = Vector3.new(math.sin(idleClock * 0.16 + phase) * 0.3 * node.MotionWeight,
			math.sin(idleClock * 0.3 + phase) * 0.55 * node.MotionWeight - (1 - visibility) * 0.7,
			math.cos(idleClock * 0.13 + phase) * 0.3 * node.MotionWeight)
		local position = idleOrigin + node.Offset * (1 + breath * 0.012) + drift
		node.Angles = node.BaseAngles + Vector3.new(math.sin(idleClock * 0.21 + phase) * 0.06,
			math.sin(idleClock * 0.12 + phase) * 0.14, math.cos(idleClock * 0.17 + phase) * 0.045) * node.MotionWeight
		if cameraPosition then
			-- Знаки у самой камеры мягко растворяются, а не закрывают экран.
			local clearance = math.clamp(((position - cameraPosition).Magnitude - (3.5 + node.CameraRadius)) / 4, 0, 1)
			visibility *= clearance * clearance * (3 - 2 * clearance)
		end
		node.RenderAlpha = visibility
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
		or not IdleBlend or IdleBlend.Parent ~= IdleFolder
		or not IdleBloom or IdleBloom.Parent ~= Lighting or #idleGeometry ~= IDLE_POOL_SIZE then return false end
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
	IdleBloom.Intensity, IdleBloom.Size, IdleBloom.Threshold = 0, 32, 1
	IdleBloom.Parent = Lighting -- Только Bloom; ни PointLight, ни изменение Ambient.
	trackInst(IdleBloom)
	IdleCloud = makeIdlePart("TempoIdleCloud", Vector3.new(60, 26, 60))
	CosmeticObjects.IdleCloud = IdleCloud
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "TempoIdleSparks"
	pe.Shape, pe.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Enabled, pe.Rate = true, 0
	pe.Lifetime, pe.Speed = NumberRange.new(2, 5), NumberRange.new(0, 0.25)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.2, 0.3), NumberSequenceKeypoint.new(1, 0) })
	-- Искры мягко загораются и гаснут в течение жизни, без внезапных точек.
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(0.65, 0.55),
		NumberSequenceKeypoint.new(1, 1) })
	pe.Acceleration = Vector3.new(0, 0.12, 0)
	pe.LightEmission, pe.LightInfluence = 1, 0
	pe.LockedToPart, pe.VelocityInheritance = false, 0
	pe.Color, pe.Parent = ColorSequence.new(State.IdleParticleColor), IdleCloud
	IdlePE = pe
	CosmeticObjects.IdleEmitter, CosmeticObjects.IdleEmitters = pe, { pe }
	for i = 1, IDLE_POOL_SIZE do
		local glyphIndex = (i - 1) % #IDLE_GLYPHS + 1
		local glyph = IDLE_GLYPHS[glyphIndex]
		local scale = i == 1 and 3.8 or (i <= 12 and idleRandom:NextNumber(1.8, 2.8)
			or (i <= 48 and idleRandom:NextNumber(1.05, 1.65) or idleRandom:NextNumber(0.7, 1.2)))
		local brightness = i == 1 and 0.98 or (i <= 12 and idleRandom:NextNumber(0.84, 0.94)
			or (i <= 48 and idleRandom:NextNumber(0.7, 0.82) or idleRandom:NextNumber(0.5, 0.64)))
		local thickness = math.clamp(scale * 0.095, 0.065, 0.24)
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
	end
	layoutIdleGeometry()
	-- 33 готовых градиента: никаких новых NumberSequence в цикле анимации связей.
	if #idleLinkProfiles == 0 then
		for level = 0, 32 do
			local transparency = 1 - level / 32 * 0.14
			idleLinkProfiles[level + 1] = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, transparency), NumberSequenceKeypoint.new(0.8, transparency),
				NumberSequenceKeypoint.new(1, 1) })
		end
	end
	for i = 1, 18 do
		local sourceIndex = (i * 5) % IDLE_POOL_SIZE + 1
		local sourceNode = idleGeometry[sourceIndex]
		local targetNode, bestDistance = nil, math.huge
		for j, candidate in ipairs(idleGeometry) do
			local distance = (sourceNode.Offset - candidate.Offset).Magnitude
			if j ~= sourceIndex and distance < bestDistance then
				targetNode, bestDistance = candidate, distance
			end
		end
		local a, b = sourceNode.Strokes[1].Part, targetNode.Strokes[1].Part
		local att0, att1 = Instance.new("Attachment"), Instance.new("Attachment")
		att0.Parent, att1.Parent = a, b
		local beam = Instance.new("Beam")
		beam.Name = "TempoIdleRuneLink"
		beam.Attachment0, beam.Attachment1 = att0, att1
		beam.Width0, beam.Width1 = 0.012, 0.012
		beam.LightEmission, beam.LightInfluence, beam.FaceCamera = 1, 0, true
		beam.Color, beam.Transparency = ColorSequence.new(State.IdleParticleColor), idleLinkProfiles[1]
		beam.Enabled, beam.Parent = false, folder
		table.insert(idleLinks, beam)
		idleLinkNodes[i] = { Source = sourceNode, Target = targetNode,
			Weight = math.min(sourceNode.Brightness, targetNode.Brightness) }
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
```

## Фрагмент существующего Heartbeat

`char`, `hrp`, `hum` и `dt` уже получены выше. Погода, ветер, камера и следы остаются в существующем цикле.

```luau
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

-- Переходы запускают Tween один раз; геометрия покачивается и во время затухания.
stepIdleStorm(canIdle and State.IdleVFXEnabled and State.IdleTime >= 5, dt)
```

## Проверки

Полный файл компилируется как Luau. Регрессионные тесты с имитацией Roblox проверяют настоящую глубину знаков, количество рёбер/Part/Debris, пять секунд простоя, затухание и его отмену, перекрашивание, пакетное перемещение, восстановление, респавн и очистку. Отдельно проверены палитры всех 40 пресетов, девять светлых исключений, ручные overrides, исчезновение старых искр при смене шейдера и автоматическое возвращение на тёмной сцене. Дополнительно проверяются поэтапное появление, радиусы, затухание у камеры, одинаковая фаза движения при 60 и 75 FPS, близкое и далёкое повторное включение и отмена отложенного появления. Проверяются распределение по слоям, диапазоны яркости, смещение акцента при повороте персонажа, градиенты связей и их исчезновение у скрытого конца, огибающая искр, отсутствие новых NumberSequence в устойчивой анимации и повторное использование кеша после восстановления пула. Также проходят прежние тесты погоды, ветра, FOV и конфигов.

Моки не заменяют рендер и замер FPS в Roblox; визуальное совпадение со скриншотом не заявляется как проверенное.
