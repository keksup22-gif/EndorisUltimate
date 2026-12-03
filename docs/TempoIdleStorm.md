# Tempo — Idle VFX «Магический Шторм»

Код уже установлен в `EndorisVisuals.luau`. Ниже — точные фрагменты реализации.

## Ограничение Roblox API

`ParticleEmitter.Size` — это `NumberSequence`, размер отдельной частицы, а не области эмиссии. Присваивание `Vector3.new(40, 20, 40)` вызвало бы ошибку. У Attachment нет собственного объёма для эмиссии.

Без Part объём реализован выборкой позиции единственного `TempoIdleAtt`: каждый активный Heartbeat выбирает новую точку внутри бокса **40×20×40** относительно HumanoidRootPart. Это распределение точек рождения по кадрам, а не одновременная эмиссия из всей поверхности бокса. `LockedToPart = false` не даёт перемещению Attachment телепортировать уже выпущенные частицы. Их дальнейшее движение может выводить их за границы бокса.

Все три эмиттера имеют `Shape = Box`. Их `Size` остаётся указанным пользователем `NumberSequence`. Частицы создаются только при простое, с максимальными Rate **10 / 25 / 100**. Выключение меняет только Rate, без Tween и Clear; удаление персонажа/полная очистка уничтожают Attachment и эмиттеры.

## Что заменить из старого кода

Не добавляйте второй обработчик Heartbeat или повторные CharacterAdded-подписки.

1. В существующем Idle-блоке замените старый контроллер: от `local hostHRP` перед `clearIdleMagic` до `if LocalPlayer.Character then task.spawn(createIdleMagic, LocalPlayer.Character) end` включительно. Сюда входят прежняя функция создания одиночного `TempoIdlePE`, callbacks цвета/выключения и две подписки персонажа.
2. Сохраните внешнюю пару `do ... end`, в которой находится главный Heartbeat. Фрагмент ниже вставляется **внутрь этого do, перед существующим Heartbeat**: локальные переменные должны быть общими для создания и обновления.
3. В самом Heartbeat замените только прежние блоки восстановления Idle, подсчёта `IdleTime` и управления единственным `CosmeticObjects.IdleEmitter` вторым фрагментом. Логику погоды, звука, камеры и следов не удаляйте.

Зависимости уже существуют в скрипте: `State`, `CosmeticObjects`, `LocalPlayer`, `trackInst`, `trackConn`, `safeDestroy` и сервисы Roblox. Вручную добавлять код к уже исправленному файлу не нужно.

## 1. Контроллер и создание при CharacterAdded

```luau
local hostHRP
local IdlePE1, IdlePE2, IdlePE3
local idleEmitters = {}
local idleRandom = Random.new()
local lastIdleColor
local idleGeneration = 0
local IDLE_HALF_SIZE = Vector3.new(20, 10, 20)
local IDLE_LAYERS = {
	{ Name = "TempoIdleCircles", Texture = "rbxassetid://127817121", MaxRate = 10,
		Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(1, 2), Size = 5, RotSpeed = NumberRange.new(-15, 15) },
	{ Name = "TempoIdleRunes", Texture = "rbxassetid://234376725", MaxRate = 25,
		Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(2, 5), Size = 2.5, RotSpeed = NumberRange.new(-50, 50) },
	{ Name = "TempoIdleSparks", Texture = "rbxasset://textures/particles/sparkles_main.dds", MaxRate = 100,
		Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(4, 8), Size = 1, RotSpeed = NumberRange.new(0) },
}

local function clearIdleMagic()
	idleGeneration += 1
	safeDestroy(CosmeticObjects.IdleAttachment)
	-- Удаляем и эмиттеры, которые могли быть перенесены за пределы Attachment.
	for _, pe in ipairs(idleEmitters) do
		safeDestroy(pe)
	end
	table.clear(idleEmitters)
	hostHRP = nil
	IdlePE1, IdlePE2, IdlePE3 = nil, nil, nil
	lastIdleColor = nil
	CosmeticObjects.IdleAttachment = nil
	CosmeticObjects.IdleEmitter = nil
	CosmeticObjects.IdleSparkEmitter = nil
end
CosmeticObjects.ClearIdleMagic = clearIdleMagic
CosmeticObjects.IdleEmitters = idleEmitters

CosmeticObjects.ApplyIdleMagicColor = function()
	local color = ColorSequence.new(State.IdleParticleColor)
	for _, pe in ipairs(idleEmitters) do
		if pe.Parent then
			pe.Color = color
		end
	end
	lastIdleColor = State.IdleParticleColor
end

local function stepIdleStorm(active)
	if lastIdleColor ~= State.IdleParticleColor then
		CosmeticObjects.ApplyIdleMagicColor()
	end
	local att = CosmeticObjects.IdleAttachment
	if active and att and att.Parent then
		-- Size у ParticleEmitter — NumberSequence, а НЕ размер области эмиссии.
		-- Attachment не имеет объёма: распределяем точки рождения в боксе 40×20×40.
		-- LockedToPart=false оставляет уже выпущенные частицы на прежних местах.
		att.Position = Vector3.new(
			idleRandom:NextNumber(-IDLE_HALF_SIZE.X, IDLE_HALF_SIZE.X),
			idleRandom:NextNumber(-IDLE_HALF_SIZE.Y, IDLE_HALF_SIZE.Y),
			idleRandom:NextNumber(-IDLE_HALF_SIZE.Z, IDLE_HALF_SIZE.Z)
		)
	end
	for i, pe in ipairs(idleEmitters) do
		if pe.Parent then
			pe.Rate = active and IDLE_LAYERS[i].MaxRate or 0
		end
	end
end

CosmeticObjects.SetIdleAuraActive = function(active)
	-- UI выключает поток сразу; включение разрешает только проверка Heartbeat.
	if not active then
		State.IdleTime = 0
		stepIdleStorm(false)
	end
end

local function idleMagicValid(hrp)
	local att = CosmeticObjects.IdleAttachment
	return hostHRP == hrp and att ~= nil and att.Parent == hrp
		and IdlePE1 ~= nil and IdlePE1.Parent == att
		and IdlePE2 ~= nil and IdlePE2.Parent == att
		and IdlePE3 ~= nil and IdlePE3.Parent == att
end

local function createIdleMagic(char)
	local generation = idleGeneration
	local hrp = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 10)
	if not hrp or LocalPlayer.Character ~= char or generation ~= idleGeneration
		or not State.IdleVFXEnabled or idleMagicValid(hrp) then
		return
	end

	clearIdleMagic()
	State.IdleTime = 0
	for _, name in ipairs({ "TempoIdleAtt", "TempoIdlePE", "_Tempo_IdleVFXAtt", "_Tempo_IdleVFXEmitter",
		"Tempo_IdleMagic", "Tempo_IdleMagicLight", "Tempo_IdleStorm_Circles",
		"Tempo_IdleStorm_Runes", "Tempo_IdleStorm_Sparks" }) do
		safeDestroy(hrp:FindFirstChild(name))
	end

	hostHRP = hrp
	local att = Instance.new("Attachment")
	att.Name = "TempoIdleAtt"
	att.Parent = hrp
	trackInst(att)
	CosmeticObjects.IdleAttachment = att

	for i, layer in ipairs(IDLE_LAYERS) do
		local pe = Instance.new("ParticleEmitter")
		pe.Name = layer.Name
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		pe.Texture = layer.Texture
		pe.Enabled = true
		pe.Rate = 0 -- До пяти секунд простоя ничего не выпускаем.
		pe.Lifetime = layer.Lifetime
		pe.Speed = layer.Speed
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, layer.Size),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.RotSpeed = layer.RotSpeed
		pe.Rotation = NumberRange.new(0, 360)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.LockedToPart = false
		pe.VelocityInheritance = 0
		pe.Color = ColorSequence.new(State.IdleParticleColor)
		pe.Parent = att
		idleEmitters[i] = pe
	end

	IdlePE1, IdlePE2, IdlePE3 = idleEmitters[1], idleEmitters[2], idleEmitters[3]
	-- Совместимость со старой очисткой; рабочий набор — IdleEmitters.
	CosmeticObjects.IdleEmitter = IdlePE1
	CosmeticObjects.IdleSparkEmitter = IdlePE3
	lastIdleColor = State.IdleParticleColor
end

trackConn(LocalPlayer.CharacterAdded:Connect(function(char)
	State.IdleTime = 0
	createIdleMagic(char)
end))
trackConn(LocalPlayer.CharacterRemoving:Connect(function(char)
	if hostHRP and hostHRP.Parent == char then
		State.IdleTime = 0
		clearIdleMagic()
	end
end))
if LocalPlayer.Character then task.spawn(createIdleMagic, LocalPlayer.Character) end
```

## 2. Фрагмент существующего Heartbeat

Здесь используются уже полученные в начале цикла `char`, `hrp`, `hum` и аргумент `dt`. Проверки Physics, FallingDown и Ragdoll исключают активацию во время рагдолла; движение, сидение, смерть и выключение Idle сбрасывают таймер.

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
	canIdle = not hum.Sit and not isRagdolled and horizontalSpeed < 3 and hum.MoveDirection.Magnitude < 0.05
end

if canIdle and State.IdleVFXEnabled then
	State.IdleTime += dt
else
	State.IdleTime = 0
end

-- Останавливаем только Rate: существующие частицы доживают Lifetime.
stepIdleStorm(canIdle and State.IdleVFXEnabled and State.IdleTime >= 5)
```

## Проверка

Полный скрипт компилируется как Luau. Автотесты с имитацией Roblox проверяют создание трёх слоёв, их параметры, Rate/цвет, распределение позиций, отсутствие дубликатов, восстановление удалённого слоя, респавн и очистку ожидающей задачи. Также повторно проверены погода, ветер и FOV.

Доступность пользовательских текстур и внешний вид нужно проверить в Roblox: компиляция и моки не проверяют загрузку ассетов или рендер.
