# Tempo — золотое поле объёмных рун по референсу

Изменения установлены в `EndorisVisuals.luau`. Это руны из настоящих тонких Neon-Part, а не рисунки на плоскостях и не заполненные Wedge-треугольники.

## Результат в коде

- **96 знаков, 12 форм:** H, ромб, угловатая R, Y, F, X, дагаз, B, стрела, молния, K и контурный треугольник. Всего **320 тонких объёмных штрихов** в переиспользуемом пуле.
- Большая H-руна на переднем плане, несколько крупных знаков и много мелких символов на разных расстояниях. Знаки расположены вокруг игрока по X/Z и над ним, а не наполовину под землёй.
- Цвет по умолчанию — `Color3.fromRGB(255, 160, 24)`, тёплый золотой. Цветовой контроллер по-прежнему мгновенно перекрашивает все штрихи, искры и связи. Сохранённый пользовательский цвет из конфига не перезаписывается.
- Мелкие искры в реальном объёме `52×24×52`, до 200 частиц/секунду, встроенная текстура без риска недоступных изображений рун. 18 тонких Beam-связей между знаками напоминают линии на референсе.
- Собственный Bloom добавляет ореол только во время ауры. Он не создаёт PointLight и не меняет Ambient, Fog, время суток или экспозицию. Как любой BloomEffect, он может усиливать и другие яркие объекты сцены, пока активен.
- Активация начинается после **5 секунд неподвижного стояния**; появление занимает 0.8 секунды. Движение, прыжок/падение, сидение, рагдолл или отключение Idle сбрасывают таймер.
- Затухание занимает **12 секунд**, настраивается ползунком `IdleRuneFadeTime` в диапазоне 8–30 секунд. После начала движения поле остаётся на месте и медленно исчезает, не перемещаясь вслед за игроком.
- Один Tween общего коэффициента прозрачности вместо сотен отдельных Tween. Повторная активация отменяет прежнее затухание. Искры могут доживать свой Lifetime после того, как их выпуск прекратился.
- Геометрия обновляется до 30 раз/секунду одним `Workspace:BulkMoveTo`. Новые Part и Tween не создаются каждый кадр.
- Все **321 VFX-Part** (320 штрихов + контейнер частиц) зарегистрированы через `Debris:AddItem(part, 300)`. При удалении, истечении страховочного срока и респавне действуют восстановление и очистка. Bloom, Beam, Attachment и NumberValue также явно очищаются вместе с эффектом.

## Ограничения и проверка внешнего вида

Скриншот использован как визуальный ориентир. Полное совпадение с видеошейдерами и ореолами нельзя подтвердить без рендера в Roblox. Руны здесь — настоящая геометрия, но их штрихи лежат в локальной плоскости знака, как у обычной буквы, и имеют ненулевую толщину. Никаких камерно-ориентированных GUI с изображениями нет.

Код уже вставлен в основной файл. Не добавляйте второй Heartbeat или вторые подписки персонажа.

## Контроллер создания и обновления

Ниже — тело изолированного Idle-модуля. В основном скрипте он обёрнут в `;(function() ... end)()`, чтобы большой основной чанк не упёрся в лимит регистров/локальных переменных Luau. В той же обёртке после контроллера расположен существующий главный Heartbeat. Код использует уже определённые сервисы, `State`, `CosmeticObjects`, `trackInst`, `trackConn`, `safeDestroy`.

```luau
local hostHRP, hostCharacter
local IdleFolder, IdleCloud, IdlePE, IdleBlend, IdleBloom
local idleGeometry, idleLinks = {}, {}
local idleParts, idleFrames = {}, {}
local idleTweens = {}
local idleRandom = Random.new()
local lastIdleColor
local idleGeneration = 0
local idleActive = false
local idleVisible = false
local idleOrigin
local idleClock, idleStepAccum = 0, 0
local forceIdleRender = true
local IDLE_RATE = 200
local IDLE_POOL_SIZE = 96
local IDLE_VFX_TTL = 300
local IDLE_STEP = 1 / 30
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
	table.clear(idleParts)
	table.clear(idleFrames)
	hostHRP, hostCharacter = nil, nil
	IdleFolder, IdleCloud, IdlePE, IdleBlend, IdleBloom = nil, nil, nil, nil, nil
	idleActive, idleOrigin, idleVisible = false, nil, false
	idleClock, idleStepAccum = 0, 0
	forceIdleRender, lastIdleColor = true, nil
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
	local color = ColorSequence.new(State.IdleParticleColor)
	if IdlePE and IdlePE.Parent then IdlePE.Color = color end
	for _, part in ipairs(idleParts) do
		if part.Parent then part.Color = State.IdleParticleColor end
	end
	for _, beam in ipairs(idleLinks) do
		if beam.Parent then beam.Color = color end
	end
	lastIdleColor = State.IdleParticleColor
end

local function layoutIdleGeometry()
	local phase = idleRandom:NextNumber(0, math.pi * 2)
	local goldenAngle = math.pi * (3 - math.sqrt(5))
	for i, node in ipairs(idleGeometry) do
		local band = (i - 1) % 3
		local radius = idleRandom:NextNumber(6 + band * 6, 11 + band * 7)
		local angle = i * goldenAngle + phase
		-- Большая часть знаков над землёй, а не в невидимой нижней полусфере.
		local height = -1.2 + (((i * 37) % IDLE_POOL_SIZE) + 0.5) / IDLE_POOL_SIZE * 15
		node.Offset = Vector3.new(math.sin(angle) * radius, height, math.cos(angle) * radius)
		-- Плоскость знака обращена к центру облака, но остаётся настоящей 3D-геометрией.
		node.Angles = Vector3.new(idleRandom:NextNumber(-0.22, 0.22), angle,
			idleRandom:NextNumber(-0.28, 0.28))
	end
	if idleGeometry[1] and hostHRP then
		-- Крупная H-руна на переднем плане, как на референсе.
		local forward = hostHRP.CFrame.LookVector
		idleGeometry[1].Offset = forward * 8 + Vector3.new(0, 2.5, 0)
		idleGeometry[1].Angles = Vector3.new(0, math.atan2(forward.X, forward.Z), 0.08)
	end
end

local function setIdleStormActive(active)
	if idleActive == active or not IdleBlend then return end
	cancelIdleTweens()
	idleActive = active
	forceIdleRender = true
	if active then
		idleOrigin = hostHRP and hostHRP.Position or Vector3.zero
		layoutIdleGeometry()
		if IdleCloud and IdleCloud.Parent then IdleCloud.CFrame = CFrame.new(idleOrigin + Vector3.new(0, 7, 0)) end
		if IdlePE and IdlePE.Parent then IdlePE:Emit(150) end
	end
	local fadeSeconds = math.clamp(tonumber(State.IdleRuneFadeTime) or 12, 8, 30)
	local info = TweenInfo.new(active and 0.8 or fadeSeconds, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	local tween = TweenService:Create(IdleBlend, info, { Value = active and 1 or 0 })
	table.insert(idleTweens, tween)
	tween:Play()
end

local function stepIdleStorm(active, dt)
	if lastIdleColor ~= State.IdleParticleColor then CosmeticObjects.ApplyIdleMagicColor() end
	setIdleStormActive(active)
	local alpha = IdleBlend and IdleBlend.Value or 0
	if IdlePE and IdlePE.Parent then IdlePE.Rate = IDLE_RATE * alpha end
	if IdleBloom and IdleBloom.Parent then IdleBloom.Intensity = 0.45 * alpha end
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
	if idleStepAccum < IDLE_STEP and not forceIdleRender then return end
	local stepDt = idleStepAccum
	idleStepAccum, forceIdleRender = 0, false
	local index = 0
	for i, node in ipairs(idleGeometry) do
		node.Angles += node.AngularSpeed * stepDt
		local bob = Vector3.new(0, math.sin(idleClock * 0.3 + i) * 0.25, 0)
		local runeCF = CFrame.new(idleOrigin + node.Offset + bob)
			* CFrame.Angles(node.Angles.X, node.Angles.Y, node.Angles.Z)
		for _, stroke in ipairs(node.Strokes) do
			local part = stroke.Part
			if part.Parent then
				index += 1
				idleFrames[index] = runeCF * stroke.LocalCFrame
				part.Transparency = 1 - alpha * node.Brightness
			end
		end
	end
	-- Один пакет вместо сотен отдельных сигналов CFrame на каждом кадре.
	Workspace:BulkMoveTo(idleParts, idleFrames, Enum.BulkMoveMode.FireCFrameChanged)
	local linkTransparency = NumberSequence.new(1 - alpha * 0.25)
	for _, beam in ipairs(idleLinks) do
		if beam.Parent then beam.Enabled = true beam.Transparency = linkTransparency end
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
	IdleCloud = makeIdlePart("TempoIdleCloud", Vector3.new(52, 24, 52))
	CosmeticObjects.IdleCloud = IdleCloud
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "TempoIdleSparks"
	pe.Shape, pe.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Enabled, pe.Rate = true, 0
	pe.Lifetime, pe.Speed = NumberRange.new(2, 5), NumberRange.new(0, 0.25)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(1, 0) })
	pe.LightEmission, pe.LightInfluence = 1, 0
	pe.LockedToPart, pe.VelocityInheritance = false, 0
	pe.Color, pe.Parent = ColorSequence.new(State.IdleParticleColor), IdleCloud
	IdlePE = pe
	CosmeticObjects.IdleEmitter, CosmeticObjects.IdleEmitters = pe, { pe }
	for i = 1, IDLE_POOL_SIZE do
		local glyph = IDLE_GLYPHS[(i - 1) % #IDLE_GLYPHS + 1]
		local scale = i == 1 and 3.8 or (i <= 12 and idleRandom:NextNumber(1.8, 2.8)
			or idleRandom:NextNumber(0.55, 1.6))
		local thickness = math.clamp(scale * 0.065, 0.045, 0.18)
		local node = { Strokes = {}, Offset = Vector3.zero, Angles = Vector3.zero,
			Brightness = idleRandom:NextNumber(0.85, 1),
			AngularSpeed = Vector3.new(idleRandom:NextNumber(-0.015, 0.015),
				idleRandom:NextNumber(-0.025, 0.025), idleRandom:NextNumber(-0.02, 0.02)) }
		for j, edge in ipairs(glyph) do
			local dx, dy = edge[3] - edge[1], edge[4] - edge[2]
			local length = math.sqrt(dx * dx + dy * dy) * scale
			local part = makeIdlePart("TempoIdleRune" .. i .. "Stroke" .. j,
				Vector3.new(thickness, length + thickness * 0.5, thickness))
			local localCF = CFrame.new((edge[1] + edge[3]) * 0.5 * scale,
				(edge[2] + edge[4]) * 0.5 * scale, 0) * CFrame.Angles(0, 0, -math.atan2(dx, dy))
			table.insert(node.Strokes, { Part = part, LocalCFrame = localCF })
			table.insert(idleParts, part)
		end
		idleGeometry[i] = node
	end
	for i = 1, 18 do
		local a = idleGeometry[(i * 5) % IDLE_POOL_SIZE + 1].Strokes[1].Part
		local b = idleGeometry[(i * 5 + 13) % IDLE_POOL_SIZE + 1].Strokes[1].Part
		local att0, att1 = Instance.new("Attachment"), Instance.new("Attachment")
		att0.Parent, att1.Parent = a, b
		local beam = Instance.new("Beam")
		beam.Name = "TempoIdleRuneLink"
		beam.Attachment0, beam.Attachment1 = att0, att1
		beam.Width0, beam.Width1 = 0.018, 0.018
		beam.LightEmission, beam.LightInfluence, beam.FaceCamera = 1, 0, true
		beam.Color, beam.Transparency = ColorSequence.new(State.IdleParticleColor), NumberSequence.new(1)
		beam.Enabled, beam.Parent = false, folder
		table.insert(idleLinks, beam)
	end
	layoutIdleGeometry()
	lastIdleColor = State.IdleParticleColor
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

`char`, `hrp`, `hum`, `dt` уже получены выше в цикле. Погода, ветер, камера и следы остаются на своих местах.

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

-- Переходы запускают Tween один раз; геометрия вращается и во время затухания.
stepIdleStorm(canIdle and State.IdleVFXEnabled and State.IdleTime >= 5, dt)
```

## Автотесты

`tests/tempo-regression.mjs` проверяет компиляцию всего скрипта и выполняет исходный Luau с имитацией Roblox. Проверены 96 знаков и 12 форм, все 321 регистрации Debris, объёмное распределение, активация через 5 секунд, исключение рагдолла/прыжка, затухание и его отмена, мгновенный цвет, пакетные обновления, отсутствие создания объектов каждый кадр, восстановление, респавн и очистка. Также проходят проверки погоды, ветра, FOV и конфигов.

Эти тесты не являются замером FPS и не заменяют визуальную проверку на клиенте Roblox.
