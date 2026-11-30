# ✦ EndorisUltimate — Endoris Visuals v3.0 (Omnius Atmosphere Edition)

Современный комбайн визуалов, живой атмосферы и QoL-эффектов для **Fling Things And People (FTAP)** в Roblox (`PlaceId: 6961824067`), построенный на базе **[WindUI](https://github.com/Footagesus/WindUI)** со стеклянным дизайном, плавной синхронизацией интерфейса (`Live UI Sync`), оптимизацией под мобильные устройства и поддержкой конфигов.

## Основной файл
- **`EndorisVisuals.luau`** — единый клиентский Luau-скрипт визуалов без утечек памяти (`Debris` + пулы объектов + `safeDestroy`), с полной обратимостью всех эффектов.

## Ключевые модули (v3.0)

### 1. Environment Engine (Живой мир, Сезоны и Погода)
- **24h Real-Time Cycle**: плавный суточный цикл с настраиваемой длительностью в минутах и бесшовной интерполяцией `Ambient`, `OutdoorAmbient`, `ColorShift_Top/Bottom` и `Brightness` между Утром, Днём, Закатом и Ночью.
- **Система Сезонов (`Winter`, `Spring`, `Summer`, `Autumn` + `AutoSeasonCycle`)**: перекраска травы, листвы и дорог `Workspace.Map` с кэшированием оригиналов (`SavedSeasonParts`) без затрагивания океана и ядовитой ямы.
- **Динамическая погода (`AutoWeather` + `WeatherQuality: Low / Balanced / High`)**:
  - Автоматическая смена погоды под сезон (*Зима → Снег/Метель с лёгкой дымкой, Осень → Дождь/Морось с плавным затемнением `RainDarkness` и наклоном капель `WindSlant`, Весна → Лепестки сакуры, Лето → Ясно днём и Светлячки ночью*).

### 2. Объёмные 3D-Тучи и Гроза (`Terrain.Clouds`)
- 8 пресетов облаков, `GlobalWind`, авто-окраска по солнцу, радужный режим.
- **Низкое море облаков (`LowCloudBox`)**: следует за камерой в `RunService.Heartbeat` с адаптивным `Rate` для высокого FPS.
- **Пул молний (`LightningPool`, `BoltCount = 3`)**: 21 переиспользуемый сегмент без единого `Instance.new` во время грозы.

### 3. Realistic Water & Camera QoL для FTAP
- **Realistic Water**: глубокая вода `Terrain` (`WaterReflectance = 1`), до 24 `Beam`-полос волн с кэшем `DynamicWaterBeams` (без лагов `FillRegion`) + режим **Хождения по воде (`NonSwimmableWater`)**.
- **Disable Ragdoll Blur**: автоматическое отключение игрового мыльного `BlurEffect` в состоянии регдолла (`Physics`), с возвратом при подъёме.
- **Optifine Zoom & FOV Smoothness**: плавное инерционное приближение камеры до `30 FOV` при зажатии клавиши (`C` по умолчанию).

### 4. Визуальный сок, Луч Граба, Паллеты (GIF V2) и HUD
- **Pallet Customizer Pro (PNG / JPG / GIF V2)**: локальные декодеры на `bit32` и `buffer` (PNG inflate, JPEG DC, GIF LZW + PNG-кодировщик без внешних API), покадровая GIF-анимация с авто-цветом боковых рамок, текст по 4 сторонам, фильтр `<ВашНик>SpawnedInToys` (`PalletOnlyMine`) и безопасный fallback на `rbxassetid://` без `writefile`/`getcustomasset`.
- **Jump Rings, Speed Lines [V], Void Proximity & Grab Snap Burst**: неоновые кольца прыжка/приземления, переключаемые линии скорости с `+12° FOV`, фиолетовый шейдер приближения к бездне и вспышка искр при броске предмета.
- **FTAP Grab Beam Suite**: 9 скинов, луч из руки, 3D-кольца/цепь/спираль и подсветка схваченной цели (`Grab Target Highlight`).
- **Шейдеры, Косметика, Подсветка (`PCLD`) и Стеклянный HUD**: 18 сцен, `Future` RTX-свет, мокрая карта, виньетка, кино-фильтры, крылья, нимб, теги игроков с дистанцией и `★` для друзей, прицел и 17 тем WindUI.
