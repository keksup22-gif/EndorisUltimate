// npm install --prefix /tmp/tempo-luau luau-web@1.5.1 --no-audit --no-fund
// LUAU_WEB_ROOT=/tmp/tempo-luau node tests/tempo-regression.mjs
// Executes extracted production Luau with mocks, not a Roblox rendering test.
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { LuauState } = await import(require.resolve('luau-web', {
  paths: [process.env.LUAU_WEB_ROOT || process.cwd()],
}));
import fs from 'node:fs';
const state = await LuauState.createAsync();
const source = fs.readFileSync(new URL('../EndorisVisuals.luau', import.meta.url), 'utf8');
state.loadstring(source, 'EndorisVisuals.luau', true);
console.log('PASS: complete script compiles as Luau');
const between = (a, b) => {
  const start = source.indexOf(a);
  const end = source.indexOf(b, start);
  if (start < 0 || end < start) throw new Error(`Missing source boundary: ${a}`);
  return source.slice(start, end);
};
const wind = between('\tActiveGrabFX.StepWindSound = function(dt)', '\n\t-- Инициализируем единственный экземпляр звука ветра');
const heartbeat = between('\t\tlocal now = tick()\n\n\t\t-- 0A)', '\n\t\t-- 0D) Следы от шагов');
const fov = between('local function stepOptifineAndCameraFOV(', '\nlocal function updateCameraAndVisuals(dt)');
const idleUpdate = between('\tCosmeticObjects.ApplyIdleMagicColor = function()', '\n\tlocal function idleMagicValid(hrp)');
// Cheap tween mocks here isolate Heartbeat/FOV/weather integration. The dedicated
// lifecycle test below executes real production Idle code with time-stepped tweens.
const idleMockSetup = `
local IdlePE = CosmeticObjects.IdleEmitter
IdlePE.Emit=function() end
local IdleCloud, IdleBloom, IdleGlints, hostHRP
local IdleBlend={Value=0}
local idleGeometry,idleTweens,idleParts,idleFrames,idleLinks={},{},{},{},{}
local idleLinkNodes,idleLinkProfiles={},{}
local idleRenderNodes={}
local idleActive,idleVisible=false,false
local idleOrigin,idleTargetOrigin,idlePendingOrigin
local idleClock,idleStepAccum=0,0
local forceIdleRender=true
local IDLE_RATE,IDLE_POOL_SIZE,IDLE_STEP=200,96,1/60
local lastIdleColor,lastInputColor,lastIdlePreset,lastAutoMode,lastHideMode
local idleStyleAccum,idleShaderSuppressed=0,false
local TempoEffects=TempoEffects or {}
TempoEffects.ResolveIdleRuneStyle=function() return State.IdleParticleColor,false end
local idleRandom={NextNumber=function(_,lo,hi) return (lo+hi)/2 end}
local function cancelIdleTweens() table.clear(idleTweens) end
local NumberSequence={new=function(v) return v end}
local TweenInfo={new=function() return {} end}
local TweenService={Create=function(_,obj,info,goals)
 return {Play=function() for k,v in pairs(goals) do obj[k]=v end end,Cancel=function() end}
end}
Enum.EasingStyle={Linear='Linear',Sine='Sine'} Enum.EasingDirection={Out='Out',InOut='InOut'}
Enum.BulkMoveMode={FireCFrameChanged='FireCFrameChanged'}
`;
const harness = `
local math = setmetatable({lerp = function(a,b,t) return a + (b-a)*t end}, {__index = math})
local Vector3 = {}
local mt = {}
function Vector3.new(x,y,z) return setmetatable({X=x,Y=y,Z=z}, mt) end
Vector3.zero=Vector3.new(0,0,0)
mt.__add = function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
mt.__sub = function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
mt.__mul = function(a,b) if type(b)=="number" then return Vector3.new(a.X*b,a.Y*b,a.Z*b) end return Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
mt.__index = function(a,k) if k == 'Magnitude' then return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z) end end
local CFrame = {new = function(v) return v end}
local Workspace={BulkMoveTo=function() end}
local ColorSequence = {new = function(v) return {Keypoints={{Value=v}}} end}
local Enum = {Material={Air='Air'},HumanoidStateType={Physics='Physics',FallingDown='FallingDown',Ragdoll='Ragdoll'}}
local tick = function() return 0 end
local State = {WindSoundEnabled=true, WindSoundVolume=0.5, IdleTime=0, IdleVFXEnabled=true, IdleParticleColor='pink'}
local hum = {Health=100, Sit=false, MoveDirection=Vector3.new(0,0,0), CurrentState='Running'}
function hum:GetState() return self.CurrentState end
local hrp = {AssemblyLinearVelocity=Vector3.new(0,0,0), Position=Vector3.new(12,23,34)}
local char = {}
function char:FindFirstChild(name) if name == 'HumanoidRootPart' then return hrp else return hum end end
function char:FindFirstChildOfClass() return hum end
local LocalPlayer = {Character=char}
local sound = {Volume=0, PlaybackSpeed=0.8, IsPlaying=false, PlayCount=0, PauseCount=0}
function sound:Play() self.IsPlaying=true self.PlayCount+=1 end
function sound:Pause() self.IsPlaying=false self.PauseCount+=1 end
local ActiveGrabFX = {EnsureWindSound=function() return sound end}
${wind}
local WeatherBox = {Parent=true, Size=Vector3.new(400,10,400), GetAttribute=function() return 80 end}
local CosmeticObjects = {IdleEmitter={Parent=true, Rate=0, Color=ColorSequence.new('old')}}
${idleMockSetup}
${idleUpdate}
local idleMagicValid = function() return true end
local function stepHeartbeat(dt)
${heartbeat}
end
local function eq(a,b,label) assert(a==b, label .. ': ' .. tostring(a) .. ' ~= ' .. tostring(b)) end
stepHeartbeat(4.99)
eq(CosmeticObjects.IdleEmitter.Rate,0,'before five seconds')
stepHeartbeat(0.02)
eq(CosmeticObjects.IdleEmitter.Rate,200,'dense cloud after five seconds')
eq(CosmeticObjects.IdleEmitter.Color.Keypoints[1].Value,'pink','idle color')
eq(WeatherBox.Size.X,400,'weather width')
eq(WeatherBox.Size.Y,10,'weather thickness')
eq(WeatherBox.Size.Z,400,'weather depth')
eq(WeatherBox.CFrame.X,12,'weather X')
eq(WeatherBox.CFrame.Y,103,'weather Y+80')
eq(WeatherBox.CFrame.Z,34,'weather Z')
for _,status in {'Physics','FallingDown','Ragdoll'} do
 hum.CurrentState=status State.IdleTime=8 stepHeartbeat(0.01)
 eq(CosmeticObjects.IdleEmitter.Rate,0,status) eq(State.IdleTime,0,'reset on ragdoll')
end
hum.CurrentState='Running' State.IdleVFXEnabled=false State.IdleTime=8 stepHeartbeat(0.01)
eq(CosmeticObjects.IdleEmitter.Rate,0,'disabled idle')
State.IdleVFXEnabled=true hum.MoveDirection=Vector3.new(1,0,0) stepHeartbeat(6)
eq(State.IdleTime,0,'input into wall is not idle')
hum.MoveDirection=Vector3.new(0,0,0) hum.Sit=true stepHeartbeat(6)
eq(State.IdleTime,0,'seated is not idle') hum.Sit=false
hum.Health=0 stepHeartbeat(6) eq(State.IdleTime,0,'dead is not idle') hum.Health=100
hrp.AssemblyLinearVelocity=Vector3.new(4,0,0) stepHeartbeat(6) eq(State.IdleTime,0,'moving is not idle')
LocalPlayer.Character=nil stepHeartbeat(6) eq(State.IdleTime,0,'missing character') LocalPlayer.Character=char
hrp.AssemblyLinearVelocity=Vector3.new(30,0,0)
ActiveGrabFX.StepWindSound(1) eq(sound.IsPlaying,false,'30 is not enough for wind')
ActiveGrabFX.WindBoardPart={AssemblyLinearVelocity=Vector3.new(150,0,0), Parent=true}
ActiveGrabFX.StepWindSound(1) eq(sound.IsPlaying,false,'board cannot trigger player wind')
hrp.AssemblyLinearVelocity=Vector3.new(0,-75,0)
ActiveGrabFX.StepWindSound(1) eq(sound.IsPlaying,true,'vertical speed triggers wind') eq(sound.Volume,0.25,'volume interpolation')
ActiveGrabFX.StepWindSound(1) eq(sound.PlayCount,1,'no repeated Play while playing')
hrp.AssemblyLinearVelocity=Vector3.new(120,0,0) ActiveGrabFX.StepWindSound(1) eq(sound.Volume,0.5,'max volume')
hrp.AssemblyLinearVelocity=Vector3.new(0,0,0)
for i=1,120 do ActiveGrabFX.StepWindSound(1/60) end
eq(sound.IsPlaying,false,'wind pauses after fade') eq(sound.Volume,0,'wind fades to zero')
hrp.AssemblyLinearVelocity=Vector3.new(120,0,0) ActiveGrabFX.StepWindSound(1)
State.WindSoundEnabled=false ActiveGrabFX.StepWindSound(0.01) eq(sound.IsPlaying,false,'disabled wind pauses') eq(sound.Volume,0,'disabled wind silent')
State.WindSoundEnabled=true LocalPlayer.Character=nil ActiveGrabFX.StepWindSound(1) eq(sound.IsPlaying,false,'no wind without character')
local held = false
local isZoomKeyHeld = function() return held end
local OriginalCamera = {FieldOfView=70}
local CurrentSmoothFOV = 70
local SavedZoomMinDist = nil
local restoreLockedCameraZoomDist = function() SavedZoomMinDist=nil end
${fov}
State.FOVSmoothness=false State.SpeedLinesActive=true State.SpeedFOVEnabled=true State.SpeedThreshold=45 State.CustomFOV=true State.FOVValue=85 State.OptifineZoomFOV=30
local cam={FieldOfView=70}
stepOptifineAndCameraFOV(cam,1/60,100) eq(cam.FieldOfView,97,'speed uses custom base')
held=true stepOptifineAndCameraFOV(cam,1/60,100) eq(cam.FieldOfView,30,'zoom overrides speed')
held=false stepOptifineAndCameraFOV(cam,1/60,100) eq(cam.FieldOfView,97,'zoom release returns to speed FOV')
stepOptifineAndCameraFOV(cam,1/60,0) eq(cam.FieldOfView,85,'stopping returns to custom base')
State.CustomFOV=false stepOptifineAndCameraFOV(cam,1/60,100) eq(cam.FieldOfView,82,'speed uses original base')
State.FOVSmoothness=true held=true local prev=cam.FieldOfView
stepOptifineAndCameraFOV(cam,1/60,100) assert(cam.FieldOfView<prev and cam.FieldOfView>30,'smooth zoom')
SavedZoomMinDist=1 held=false stepOptifineAndCameraFOV(cam,1/60,100) eq(SavedZoomMinDist,nil,'release restores zoom distance')
return 'PASS: Idle, weather tracking, wind audio, FOV regression scenarios'
`;
console.log(...await state.loadstring(harness,'tempo-loop-regression',true)());


const profiles = between('local WEATHER_PROFILES = {', '\nlocal function syncSnowHaze');
const weather = between('local function syncWeatherEngine()', '\nTempoEffects.SyncWeatherEngine =');
const fullHeartbeat = between('\t\tlocal now = tick()\n\n\t\t-- 0A)', '\n\tend))\nend)()\n\n-- Эффект приближения');
const render = between('local function updateCameraAndVisuals(dt)', '\n\ttrackConn(RunService.RenderStepped:Connect(updateCameraAndVisuals))');
const board = between('ActiveGrabFX.StepBoardAerodynamics = function(dt, now)', '\nlocal function pushServerLineGradient');
const configApply = between('local function applyLoadedStateToVisuals()', '\n\tlocal function sanitizeConfigName');
if (configApply.includes('.FieldOfView =')) throw new Error('Config must not overwrite frame-owned FOV');
const transient = between('\tlocal TRANSIENT_KEYS = {', '\n\n\tlocal function isColor3Val');
const loadFields = between('\t\tfor k, defaultVal in pairs(DefaultStateSnapshot) do\n\t\t\tif decoded[k]', '\n\n\t\tapplyLoadedStateToVisuals()');
const cameraConfig = between('\t\t-- Не перебиваем зажатый Optifine:', '\n\t\tupdateCinemaBars()');
const reset = between('local function resetAllVisuals()', '\nlocal function fullDestroy()');
if (!reset.includes('restoreLockedCameraZoomDist()')) throw new Error('Reset must restore locked camera distance before disconnecting render');
const integration = `
local math = setmetatable({lerp=function(a,b,t) return a+(b-a)*t end}, {__index=math})
local lerpNum=math.lerp
local function eq(a,b,label) assert(a==b, label .. ': ' .. tostring(a) .. ' ~= ' .. tostring(b)) end
local Vector3, mt = {}, {}
function Vector3.new(x,y,z) return setmetatable({X=x,Y=y,Z=z},mt) end
mt.__add=function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
mt.__mul=function(a,b) if type(b)=='number' then return Vector3.new(a.X*b,a.Y*b,a.Z*b) end return Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
mt.__unm=function(a) return Vector3.new(-a.X,-a.Y,-a.Z) end
mt.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
mt.__index=function(a,k)
 if k=='Magnitude' then return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z) end
 if k=='Unit' then local n=a.Magnitude return Vector3.new(a.X/n,a.Y/n,a.Z/n) end
end
Vector3.zero=Vector3.new(0,0,0)
local color={}
function color:Lerp() return self end
local Color3={fromRGB=function() return color end,fromHSV=function() return color end}
local ColorSequence={new=function(v) return {Keypoints={{Value=v}}} end}
local ColorSequenceKeypoint={new=function(t,v) return {Time=t,Value=v} end}
local NumberSequence={new=function(v) return v end}
local NumberSequenceKeypoint={new=function(t,v) return {Time=t,Value=v} end}
local NumberRange={new=function(a,b) return {Min=a,Max=b or a} end}
local Vector2={new=function(x,y) return {X=x,Y=y} end}
local CFrame={new=function(v,y,z) return y and Vector3.new(v,y,z) or v end,lookAt=function() return {} end}
local Enum={Material={Air='Air'},NormalId={Bottom='Bottom',Top='Top'},HumanoidStateType={Physics='Physics',FallingDown='FallingDown',Ragdoll='Ragdoll'}}
local now=10
local tick=function() return now end
local calls={weatherCreated=0,weatherCleanups=0,heavy=0,ragdoll=0,void=0,crosshair=0,season=0}
local instances={}
local Instance={new=function(class)
 local obj={ClassName=class,Attributes={}}
 function obj:SetAttribute(k,v) self.Attributes[k]=v end
 function obj:GetAttribute(k) return self.Attributes[k] end
 function obj:Destroy() self.Parent=nil end
 if class=='Part' then calls.weatherCreated+=1 end
 table.insert(instances,obj)
 return obj
end}
local safeDestroy=function(obj) if obj then obj:Destroy() end end
local trackInst=function(obj) return obj end
local Debris={AddItem=function(_,obj,life) eq(life,300,'weather cleanup lifetime') calls.weatherCleanups+=1 end}
local hum={Health=100,Sit=false,MoveDirection=Vector3.zero,GetState=function() return 'Running' end}
local hrp={Position=Vector3.new(12,23,34),AssemblyLinearVelocity=Vector3.new(100,0,0)}
local char={}
function char:FindFirstChild(k) if k=='HumanoidRootPart' then return hrp elseif k=='Humanoid' then return hum end end
local cam={FieldOfView=70,CFrame={Position=Vector3.new(0,20,0)}}
local LocalPlayer={Character=char,CameraMaxZoomDistance=400}
local Workspace={CurrentCamera=cam,FindFirstChildOfClass=function() return nil end,BulkMoveTo=function() end}
local State={WeatherEnabled=true,WeatherType='Дождь (Rain)',WeatherQuality='Balanced',WeatherWind=0,WeatherAutoColor=true,
 IdleVFXEnabled=true,IdleTime=0,IdleParticleColor=color,TimeCycleEnabled=true,TimeCycleLength=10,ClockTime=12,ActivePreset='24h Live Cycle',RainDarkness=0.2,
 AutoSeasonCycle=true,CurrentSeason='Spring',AmbientParticlesEnabled=true,LowCloudsHeight=50,HUDEnabled=true,HUDColor=color,
 SpeedLinesActive=true,SpeedFOVEnabled=true,SpeedThreshold=45,FOVSmoothness=false,OptifineZoomFOV=30,
 StormLightningEnabled=true,FootstepRipples=true,OceanCustom=true,OceanRainbow=true}
local TempoEffects={ResolveParticleTexture=function(id) return id end}
local WEATHER_QUALITY_SCALE={Balanced=1}
local WeatherBox,WeatherEmitter
local syncSnowHaze=function() end
${profiles}
${weather}
local CosmeticObjects={IdleEmitter={Parent=true,Rate=0,Color=ColorSequence.new(color)}}
${idleMockSetup}
${idleUpdate}
local idleMagicValid=function() return true end
local createIdleMagic=function() error('unexpected Idle creation') end
local heavy=function() calls.heavy+=1 end
local ActiveGrabFX={Model={Parent=true},SetupBoardAerodynamics=function() end,ClearWindObjects=function() end}
local emitter={Emit=function(_,count) calls.emitted=(calls.emitted or 0)+count end}
local boardPart={Parent=true,Size=Vector3.new(4,1,8),AssemblyLinearVelocity=Vector3.new(10,0,0),CFrame={VectorToObjectSpace=function(_,v) return v end}}
ActiveGrabFX.Beam={Parent=true,Attachment1={Parent={AssemblyLinearVelocity=Vector3.new(100,0,0),IsA=function() return true end}}}
ActiveGrabFX.WindBoardPart=boardPart
ActiveGrabFX.WindAtt={Parent=true,WorldPosition=Vector3.zero}
ActiveGrabFX.WindEmitter=emitter emitter.Parent=true
State.GrabWindEnabled=true State.GrabColor1=color
local originalPcall=pcall
local pcall=function(...) local r=table.pack(originalPcall(...)) assert(r[1],tostring(r[2])) return table.unpack(r,1,r.n) end
${board}
ActiveGrabFX.StepBoardAerodynamics(1/60,now) eq(calls.emitted,nil,'fast helper cannot trigger slow board wind')
boardPart.AssemblyLinearVelocity=Vector3.new(41,0,0)
ActiveGrabFX.StepBoardAerodynamics(1/60,now) eq(calls.emitted,2,'fast board emits exactly two particles')
ActiveGrabFX.StepBoardAerodynamics=nil
pcall=originalPcall
local LowCloudBox={Parent=true}
local LowCloudRateSyncAccum=0
local syncLowCloudsLayer=function() end
local SpawnAmbientParticles=function() calls.heavy+=1 end
local SeasonTimerAccum=75
local SEASON_ORDER={'Spring','Summer'}
local applySeasonMapPaint=function() calls.season+=1 end
local syncSeasonAutoWeather=function() end
local pushLiveUIValue=function() end
local CurrentRainDim=0
local Lighting={ClockTime=12,Brightness=2,ExposureCompensation=0}
local LastLiveUISyncAt=0
local sampleTimeCycleLighting=function() return {Brightness=2,Ambient=color,OutdoorAmbient=color,ColorShift_Top=color,ColorShift_Bottom=color} end
local stepGhostTrail,stepPlayerAndPCLDVisuals,stepPalletGlowVisuals=heavy,heavy,heavy
local function stepHeartbeat(dt)
${fullHeartbeat}
end
local function checkWeather(name,height,width)
 State.WeatherType=name syncWeatherEngine()
 eq(WeatherBox.Size.X,width,name .. ' width')
 eq(WeatherBox.CFrame.Y,hrp.Position.Y+height,name .. ' creation height')
 stepHeartbeat(1/60)
 eq(WeatherBox.CFrame.Y,hrp.Position.Y+height,name .. ' Heartbeat height')
end
checkWeather('Дождь (Rain)',80,400)
assert(State.ClockTime>12,'time advances during flight') eq(calls.season,1,'seasons advance during flight')
eq(calls.heavy,0,'heavy effects stay gated during flight')
checkWeather('Снегопад (Snow)',80,400)
checkWeather('Весна (Spring)',16,100)
checkWeather('Лето (Summer)',-2,90)
eq(calls.weatherCreated,1,'changing profiles reuses container')
local old=WeatherBox old:Destroy() stepHeartbeat(1/60)
assert(WeatherBox~=old and WeatherBox.Parent==Workspace,'removed weather container recreated')
eq(calls.weatherCleanups,2,'every weather container scheduled with Debris')
WeatherEmitter:Destroy() stepHeartbeat(1/60)
eq(calls.weatherCreated,3,'removed weather emitter triggers recovery')
State.WeatherEnabled=false syncWeatherEngine() stepHeartbeat(1/60)
eq(WeatherBox,nil,'disabled weather stays removed') eq(calls.weatherCreated,3,'disabled weather not recreated')
State.WeatherEnabled=true hum.Sit=true hrp.AssemblyLinearVelocity=Vector3.zero
local previousClock=State.ClockTime stepHeartbeat(1/60)
assert(State.ClockTime>previousClock,'time advances while seated')
local SavedZoomMinDist=nil
local restoreLockedCameraZoomDist=function() SavedZoomMinDist=nil end
local OriginalCamera={FieldOfView=70}
local CurrentSmoothFOV=70
local held=true
local isZoomKeyHeld=function() return held end
${fov}
local stepGrabVisuals=function() end
local stepRagdollBlurQoL=function() calls.ragdoll+=1 end
local stepVoidProximityEffect=function() calls.void+=1 end
local FPSCounter,FPSAccum,FPSFrames,LastHUDUpdate,NextLightningAt,LastFootstepAt=60,0,0,0,0,0
local HUDStroke,HUDAccentDot,HUDLabel={},{},{}
local Stats={}
local IsFTAP=true
local SpeedLinesUI={ImageTransparency=1}
local createSpeedLinesUI=function() error('unexpected Speed Lines GUI creation') end
local spawnSkyLightningBolt,updateOceanVisuals,stepCosmetics=heavy,heavy,heavy
local stepCrosshair=function() calls.crosshair+=1 end
${render}
State.TimeCycleEnabled=false State.TimeCycle=true State.TimeCycleSpeed=1
hum.Sit=false hrp.AssemblyLinearVelocity=Vector3.new(100,0,0)
updateCameraAndVisuals(0.4)
eq(cam.FieldOfView,30,'render zoom overrides speed while flying')
assert(SpeedLinesUI.ImageTransparency<1,'Speed Lines visible at high speed')
eq(calls.ragdoll,1,'ragdoll blur handler runs during flight') eq(calls.void,1,'void handler runs during flight')
eq(calls.crosshair,1,'crosshair runs during flight') assert(HUDLabel.Text~=nil,'HUD updates during flight')
eq(calls.heavy,0,'heavy render effects stay gated during flight')
held=false updateCameraAndVisuals(1/60) eq(cam.FieldOfView,82,'zoom release returns to speed FOV')
hum.Sit=true hrp.AssemblyLinearVelocity=Vector3.zero updateCameraAndVisuals(1/60)
eq(calls.ragdoll,3,'ragdoll handler runs while seated') eq(calls.heavy,0,'heavy effects stay gated while seated')
held=true updateCameraAndVisuals(1/60)
SavedZoomMinDist=1 LocalPlayer.CameraMaxZoomDistance=400
${cameraConfig}
eq(cam.FieldOfView,30,'config does not replace held zoom FOV')
eq(LocalPlayer.CameraMaxZoomDistance,400,'config does not replace locked camera distance')
State.IdleParticleColor='updated-color' CosmeticObjects.ApplyIdleMagicColor()
eq(CosmeticObjects.IdleEmitter.Color.Keypoints[1].Value,'updated-color','UI applies Idle color immediately')
State.IdleTime=8 stepIdleStorm(true,0) CosmeticObjects.SetIdleAuraActive(false)
eq(State.IdleTime,0,'Idle off resets timer immediately') stepIdleStorm(false,1/60) eq(CosmeticObjects.IdleEmitter.Rate,0,'idle fade updates rate on Heartbeat')
local DefaultStateSnapshot={IdleTime=0,WindSoundEnabled=true}
local decoded={IdleTime=99,WindSoundEnabled=false}
local deserializeStateValue=function(v) return v end
local cloneStateValue=function(v) return v end
${transient}
${loadFields}
eq(State.IdleTime,0,'old config cannot restore stale idle timer') eq(State.WindSoundEnabled,false,'normal config field loaded')
return 'PASS: profile/Heartbeat integration, weather recovery and Debris, board wind, flight/seated render, config transient fields'
`;
console.log(...await state.loadstring(integration, 'tempo-integration', true)());



const idleController = between('\tlocal hostHRP, hostCharacter', '\n\t-- Основной цикл RunService.Heartbeat');
if (/Instance\.new\("(?:PointLight|BillboardGui|SpecialMesh)"\)/.test(idleController)) {
  throw new Error('Rune glyphs must be actual neon strokes, not rune sprites, lights or wedge meshes');
}
const runeStyle = between('TempoEffects.ResolveIdleRuneStyle = function()', '\n-- Проверка технологии рендера');
const catalog = between('local PRESETS = {', '\nlocal TempoEffects = {');
const colorMock = `
local Color3,colorMethods={},{}
local colorMT={__index=colorMethods,__eq=function(a,b) return a.R==b.R and a.G==b.G and a.B==b.B end}
function Color3.new(r,g,b) return setmetatable({R=r,G=g,B=b},colorMT) end
function Color3.fromRGB(r,g,b) return Color3.new(r/255,g/255,b/255) end
function colorMethods:ToHSV()
 local hi,lo=math.max(self.R,self.G,self.B),math.min(self.R,self.G,self.B)
 local d=hi-lo local h=0
 if d>0 then
  if hi==self.R then h=((self.G-self.B)/d)%6 elseif hi==self.G then h=(self.B-self.R)/d+2 else h=(self.R-self.G)/d+4 end
  h/=6
 end
 return h,hi==0 and 0 or d/hi,hi
end
function Color3.fromHSV(h,s,v)
 local c=v*s local x=c*(1-math.abs((h*6)%2-1)) local m=v-c local r,g,b
 if h<1/6 then r,g,b=c,x,0 elseif h<2/6 then r,g,b=x,c,0 elseif h<3/6 then r,g,b=0,c,x
 elseif h<4/6 then r,g,b=0,x,c elseif h<5/6 then r,g,b=x,0,c else r,g,b=c,0,x end
 return Color3.new(r+m,g+m,b+m)
end
`;
const lifecycle = `
local function eq(a,b,label) assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local function near(a,b,label) assert(math.abs(a-b)<0.00001,label..': '..tostring(a)..' ~= '..tostring(b)) end
local Vector3,vecmt={},{}
function Vector3.new(x,y,z) return setmetatable({X=x,Y=y,Z=z,Kind='Vector3'},vecmt) end
vecmt.__eq=function(a,b) return a.X==b.X and a.Y==b.Y and a.Z==b.Z end
vecmt.__add=function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vecmt.__sub=function(a,b) return Vector3.new(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vecmt.__mul=function(a,b)
 if type(b)=='number' then return Vector3.new(a.X*b,a.Y*b,a.Z*b) end
 return Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
vecmt.__index=function(a,k) if k=='Magnitude' then return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z) end end
Vector3.zero=Vector3.new(0,0,0)
local Vector2={new=function(x,y) return {X=x,Y=y} end}
-- CFrame mocks only validate dispatch/placement; they cannot verify the renderer.
local CFrame,cfmt={},{}
function CFrame.new(v,y,z)
 return setmetatable({Position=y and Vector3.new(v,y,z) or v,Angles=Vector3.zero,LookVector=Vector3.new(0,0,-1)},cfmt)
end
function CFrame.Angles(x,y,z) return setmetatable({Position=Vector3.zero,Angles=Vector3.new(x,y,z)},cfmt) end
function CFrame.lookAt(position,target,up)
 local frame=CFrame.new(position) frame.Target=target frame.Up=up return frame
end
cfmt.__mul=function(a,b) return setmetatable({Position=a.Position+b.Position,Angles=a.Angles+b.Angles},cfmt) end
local NumberRange={new=function(a,b) return {Min=a,Max=b or a} end}
local NumberSequenceKeypoint={new=function(t,v) return {Time=t,Value=v} end}
local sequenceCount=0
local NumberSequence={new=function(v) sequenceCount+=1 return {Kind='NumberSequence',Keypoints=type(v)=='table' and v or {{Value=v}}} end}
local ColorSequence={new=function(v) return {Keypoints={{Value=v}}} end}
local Enum={ParticleEmitterShape={Box='Box'},ParticleEmitterShapeStyle={Volume='Volume'},
 EasingStyle={Linear='Linear',Sine='Sine'},EasingDirection={Out='Out',InOut='InOut'},Material={Neon='Neon',Air='Air'},
 PartType={Ball='Ball'},BulkMoveMode={FireCFrameChanged='FireCFrameChanged'},HumanoidStateType={Physics='Physics',FallingDown='FallingDown',Ragdoll='Ragdoll'}}
local Random={new=function()
 local n=0
 return {NextNumber=function(_,lo,hi) n=(n+0.137)%1 return lo+(hi-lo)*n end}
end}
local instances,methods={},{}
local Instance={}
function Instance.new(class)
 local props={ClassName=class}
 local obj=setmetatable({}, {
  __index=function(_,k) return methods[k] or props[k] end,
  __newindex=function(_,k,v)
   if class=='ParticleEmitter' and k=='Size' then eq(v.Kind,'NumberSequence','valid emitter Size API') end
   props[k]=v
  end,
 })
 table.insert(instances,obj)
 return obj
end
function methods:FindFirstChild(name)
 for _,o in ipairs(instances) do if o.Parent==self and o.Name==name then return o end end
end
function methods:GetChildren()
 local children={}
 for _,o in ipairs(instances) do if o.Parent==self then table.insert(children,o) end end
 return children
end
function methods:GetDescendants()
 local descendants={}
 for _,o in ipairs(instances) do
  local p=o.Parent
  while p do if p==self then table.insert(descendants,o) break end p=p.Parent end
 end
 return descendants
end
function methods:Destroy()
 for _,o in ipairs(self:GetChildren()) do o:Destroy() end
 self.Parent=nil self.Destroyed=true
end
function methods:Emit(n) self.BurstCount=(self.BurstCount or 0)+n end
function methods:Clear() self.ClearCount=(self.ClearCount or 0)+1 end
local clock=0
local tweens,debris={},{}
local TweenInfo={new=function(time,style,direction) return {Time=time,Style=style,Direction=direction} end}
local TweenService={Create=function(_,obj,info,goals)
 assert(info.Time==2.4 or info.Time==1.6 or (info.Time>=8 and info.Time<=30),'bounded smooth rune fades')
 eq(info.Style,'Sine','sinusoidal easing') eq(info.Direction,'InOut','gentle transition endpoints')
 local tween={Object=obj,Info=info,Goals=goals}
 function tween:Play()
  self.Started=clock self.Start={}
  for k in pairs(self.Goals) do self.Start[k]=self.Object[k] end
 end
 function tween:Cancel() self.Cancelled=true end
 table.insert(tweens,tween)
 return tween
end}
local Debris={AddItem=function(_,obj,time)
 eq(obj.ClassName,'Part','Debris applies to every VFX Part') eq(time,300,'bounded VFX lifetime')
 table.insert(debris,{Object=obj,Expires=clock+time})
end}
local function advance(dt)
 clock+=dt
 for _,t in ipairs(tweens) do
  if t.Started and not t.Cancelled then
   local progress=math.clamp((clock-t.Started)/t.Info.Time,0,1)
   local alpha=0.5-0.5*math.cos(progress*math.pi)
   for k,v in pairs(t.Goals) do t.Object[k]=t.Start[k]+(v-t.Start[k])*alpha end
  end
 end
 for _,d in ipairs(debris) do if clock>=d.Expires and not d.Object.Destroyed then d.Object:Destroy() end end
end
local safeDestroy=function(o) if o then o:Destroy() end end
local trackInst=function(o) return o end
local function signal() return {Connect=function(self,callback) self.callback=callback return {} end} end
local trackConn=function(c) return c end
local task={spawn=function(fn,...) fn(...) end}
local hum={Health=100,Sit=false,MoveDirection=Vector3.zero,FloorMaterial='Ground',State='Running'}
function hum:GetState() return self.State end
local function character()
 local char={GetDescendants=methods.GetDescendants}
 local hrp={Parent=char,Position=Vector3.new(3,7,11),CFrame=CFrame.new(Vector3.zero),
  FindFirstChild=methods.FindFirstChild,AssemblyLinearVelocity=Vector3.zero}
 function char:FindFirstChild(k) if k=='HumanoidRootPart' then return hrp elseif k=='Humanoid' then return hum end end
 function char:WaitForChild() return hrp end
 return char,hrp
end
local bulkCalls=0
local Workspace={GetChildren=methods.GetChildren}
function Workspace:BulkMoveTo(parts,frames,mode)
 eq(mode,'FireCFrameChanged','bulk mode') eq(#parts,#frames,'equal bulk arrays')
 for i,p in ipairs(parts) do assert(not p.Destroyed,'cannot move destroyed stroke') p.CFrame=frames[i] end
 bulkCalls+=1
end
local Lighting={}
${colorMock}
local PRESETS={}
local TempoEffects={ResolvePresetName=function(name) return name end}
local State={IdleVFXEnabled=true,IdleParticleColor='gold',IdleTime=0,IdleRuneFadeTime=12}
local CosmeticObjects={}
local LocalPlayer={CharacterAdded=signal(),CharacterRemoving=signal()}
${runeStyle}
${idleController}
local tick=function() return clock end
local ActiveGrabFX={}
local WeatherBox,WeatherEmitter
local function heartbeat(dt)
${heartbeat}
end
local char,hrp=character()
local oldRune=Instance.new('BillboardGui') oldRune.Name='TempoIdleRuneBillboard' oldRune.Parent=hrp
local nametag=Instance.new('BillboardGui') nametag.Name='_Tempo_Nametag' nametag.Parent=hrp
LocalPlayer.Character=char LocalPlayer.CharacterAdded.callback(char)
eq(oldRune.Destroyed,true,'legacy rune billboard removed') eq(nametag.Destroyed,nil,'nametag not removed')
eq(#IDLE_GLYPHS,12,'twelve different stroke glyphs') eq(#idleGeometry,96,'ninety-six runes')
eq(#idleParts,485,'461 rune rods plus 24 constellation nodes') eq(#debris,486,'every rod, constellation node and cloud gets Debris')
eq(#idleLinks,48,'twelve rune links and thirty-six overhead constellation edges') eq(IdlePE.Rate,0,'starts inactive')
eq(IdleCloud.Size.X,84,'more spacious atmospheric volume') eq(IdleCloud.Transparency,1,'invisible emission volume')
eq(IdlePE.ShapeStyle,'Volume','real volumetric particles') eq(IdleBloom.Intensity,0,'no idle glow before activation')
eq(#idleLinkNodes,48,'every link tracks both rune endpoints') eq(#idleLinkProfiles,33,'small reusable gradient cache')
local profileCache=idleLinkProfiles[33]
eq(#idleCanopy,24,'twenty-four overhead constellation vertices') eq(#idleRenderNodes,120,'one render pool for glyphs and canopy')
eq(#CosmeticObjects.IdleEmitters,2,'fine sparks and larger star glints')
eq(CosmeticObjects.IdleSparkEmitter,IdleGlints,'glints exposed for cleanup')
eq(IdleGlints.Parent,IdleCloud,'glints share the volumetric box') eq(IdleGlints.Rate,0,'glints start inactive')
eq(IdleGlints.ShapeStyle,'Volume','glints really fill the box, not a single attachment')
eq(IdleGlints.Size.Kind,'NumberSequence','valid glint size')
assert(IdleGlints.Size.Keypoints[2].Value>IdlePE.Size.Keypoints[2].Value,'sparse stars larger than background dust')
eq(IdleGlints.Transparency.Keypoints[1].Value,1,'stars start invisible')
eq(IdleGlints.Transparency.Keypoints[4].Value,1,'stars end invisible')
local canopySet,degrees,neighbors={},{},{}
for i,node in ipairs(idleCanopy) do
 canopySet[node]=i degrees[i]=0 neighbors[i]={}
 assert(node.Offset.Y>=15.4 and node.Offset.Y<=17.6,'level overhead constellation with restrained height variation')
 local radius=math.sqrt(node.Offset.X^2+node.Offset.Z^2)
 assert(radius>=26 and radius<=40,'canopy moved away from the player')
 local part=node.Strokes[1].Part
 eq(part.Shape,'Ball','luminous 3D constellation point') eq(part.CanQuery,false,'canopy cannot intercept raycasts')
 eq(part.Transparency,1,'canopy hidden until AFK')
end
local canopyEdges,longEdges=0,0 local seenEdges={}
for i,link in ipairs(idleLinkNodes) do
 local a,b=canopySet[link.Source],canopySet[link.Target]
 local beam=idleLinks[i]
 assert(beam.Segments>=3,'beam has enough segments to display interior transparency keypoints')
 eq(beam.CurveSize0,0,'straight polygon edge start') eq(beam.CurveSize1,0,'straight polygon edge end')
 if a or b then
  assert(a and b,'canopy edges do not cross down into rune field')
  local key=math.min(a,b)..':'..math.max(a,b) assert(not seenEdges[key],'no doubled canopy edge') seenEdges[key]=true
  degrees[a]+=1 degrees[b]+=1 table.insert(neighbors[a],b) table.insert(neighbors[b],a)
  canopyEdges+=1
  if (link.Source.Offset-link.Target.Offset).Magnitude>7 then longEdges+=1 end
 end
end
eq(canopyEdges,36,'thirty-six overhead edges') assert(longEdges>=12,'network has clear long angular lines')
local visited={[1]=true} local queue={1} local cursor=1
while cursor<=#queue do
 for _,j in ipairs(neighbors[queue[cursor]]) do if not visited[j] then visited[j]=true table.insert(queue,j) end end
 cursor+=1
end
eq(#queue,24,'constellation is one connected polygonal network')
for _,degree in ipairs(degrees) do eq(degree,3,'each point has three constellation edges') end
eq(IdlePE.Transparency.Keypoints[1].Value,1,'sparks start invisible')
eq(IdlePE.Transparency.Keypoints[4].Value,1,'sparks end invisible')
assert(IdlePE.Transparency.Keypoints[2].Value<1,'sparks gently become visible')
assert(IdlePE.Acceleration.Y>0 and IdlePE.Acceleration.Y<0.2,'gentle upward spark drift')
assert(idleGeometry[1].Offset.X>3.99,'main accent shifted off central viewing axis')
local bands={0,0,0}
local xplus,xminus,zplus,zminus,top=false,false,false,false,false
for i,node in ipairs(idleGeometry) do
 xplus=xplus or node.Offset.X>0 xminus=xminus or node.Offset.X<0
 zplus=zplus or node.Offset.Z>0 zminus=zminus or node.Offset.Z<0 top=top or node.Offset.Y>10
 assert(node.Offset.Y>=3 and node.Offset.Y<=12,'restrained rune heights without extreme high/low sides')
 local radial=math.sqrt(node.Offset.X*node.Offset.X+node.Offset.Z*node.Offset.Z)
 assert(radial>=21.999 and radial<=40.001,'comfortable twenty-two-to-forty stud clearance')
 assert(node.RevealDelay>=0 and node.RevealDelay<0.4,'bounded layered appearance delay')
 local band=i<=12 and 1 or (i<=48 and 2 or 3) bands[band]+=1
 local minRadius=({22,28,35})[band] local maxRadius=({26,33,40})[band]
 assert(radial>=minRadius and radial<=maxRadius,'size tiers occupy intentional depth layers')
 local minBrightness=({0.92,0.82,0.7})[band] local maxBrightness=i==1 and 1 or ({1,0.94,0.84})[band]
 assert(node.Brightness>=minBrightness and node.Brightness<=maxBrightness,'hierarchical brightness, not uniformly bright clutter')
 assert(node.MotionWeight>=0.65 and node.MotionWeight<=1,'bounded motion scale')
 assert(node.CameraRadius>0,'camera clearance includes glyph size')
 for _,stroke in ipairs(node.Strokes) do
  eq(stroke.Part.Material,'Neon','stroke material') eq(stroke.Part.Anchored,true,'anchored stroke')
  eq(stroke.Part.CanCollide,false,'no collisions') eq(stroke.Part.CanQuery,false,'no raycast interception')
  eq(stroke.Part.Transparency,1,'hidden until afk')
  assert(stroke.Part.Size.Z>stroke.Part.Size.X,'volumetric rods aligned to 3D edges')
 end
end
assert(xplus and xminus and zplus and zminus and top,'surrounds player and fills overhead')
local function checkBalancedPair(a,b,rendered)
 local p,q=rendered and a.RenderPosition or a.Offset,rendered and b.RenderPosition or b.Offset
 local centre=rendered and idleOrigin or Vector3.zero
 near(p.X+q.X,centre.X*2,'opposite pair balances horizontal X centre')
 near(p.Z+q.Z,centre.Z*2,'opposite pair balances horizontal Z centre')
 near(p.Y,q.Y,'opposite sides have matching height')
 near(a.MotionPhase,b.MotionPhase,'opposite sides share a motion phase')
 near(a.RevealDelay,b.RevealDelay,'opposite sides appear together')
end
local function checkBalancedField(rendered)
 for i=1,96,2 do checkBalancedPair(idleGeometry[i],idleGeometry[i+1],rendered) end
 for ring=0,1 do
  for i=1,6 do checkBalancedPair(idleCanopy[ring*12+i],idleCanopy[ring*12+i+6],rendered) end
 end
 if rendered then
  for i,node in ipairs(idleRenderNodes) do
   local delta=node.RenderPosition-idleOrigin
   assert(math.sqrt(delta.X^2+delta.Z^2)>(i<=96 and 21 or 25),'drift and breathing preserve distant clearance')
  end
 end
end
checkBalancedField(false)
eq(bands[1],12,'twelve foreground accents') eq(bands[2],36,'thirty-six middle signs') eq(bands[3],48,'forty-eight quiet background signs')
local firstFolder=IdleFolder createIdleMagic(char) eq(IdleFolder,firstFolder,'creation idempotent')
heartbeat(4.99) eq(idleActive,false,'not active before five seconds')
heartbeat(0.02) eq(idleActive,true,'activates after five seconds') eq(#tweens,1,'one shared fade-in tween')
advance(0.6) heartbeat(1/30)
local revealing=0 for _,node in ipairs(idleGeometry) do if (node.RenderAlpha or 0)>0 then revealing+=1 end end
assert(revealing>0 and revealing<96,'runes reveal in layers instead of all at once')
advance(1.8) heartbeat(1/30) eq(IdlePE.Rate,200,'full spark density')
eq(IdleGlints.Rate,24,'sparse large glints at full appearance')
for _,node in ipairs(idleCanopy) do near(node.RenderAlpha,1,'constellation reveals with rune field') end
checkBalancedField(true)
for sample=1,6 do heartbeat(10) checkBalancedField(true) end
for _,node in ipairs(idleGeometry) do
 for _,stroke in ipairs(node.Strokes) do
  local opacity=1-stroke.Part.Transparency
  assert(opacity>=node.Brightness*0.93999 and opacity<=node.Brightness+0.00001,'readable runes preserve authored brightness tier')
 end
end
assert(IdleBloom.Intensity>0,'scoped glow activates') eq(IdlePE.BurstCount,nil,'no abrupt spark burst')
for _,beam in ipairs(idleLinks) do
 eq(beam.Enabled,true,'links appear with both endpoints')
 local keys=beam.Transparency.Keypoints
 eq(#keys,4,'tapered gradient link') eq(keys[1].Value,1,'link fades at source') eq(keys[4].Value,1,'link fades at target')
 assert(keys[2].Value>=0.7 and keys[2].Value<1,'visible but restrained constellation lines')
end
local sequencesBefore=sequenceCount
local created=#instances local angle=idleGeometry[1].Angles.Y local callsBefore=bulkCalls
for i=1,120 do heartbeat(1/60) end
eq(#instances,created,'no Instance allocations during steady-state animation')
eq(sequenceCount,sequencesBefore,'no NumberSequence allocations during steady-state animation') eq(#tweens,1,'no per-frame tween creation')
eq(bulkCalls-callsBefore,120,'one smooth bulk pose per frame at sixty FPS')
assert(idleGeometry[1].Angles.Y~=angle,'runes rotate slowly')
checkBalancedField(true)
-- Motion is analytic rather than frame-count dependent; cadence retains fractional time.
local baseClock=idleClock local baseOrigin=idleOrigin
idleStepAccum=0 local startCalls=bulkCalls
for i=1,75 do heartbeat(1/75) end
assert(bulkCalls-startCalls>=59 and bulkCalls-startCalls<=61,'seventy-five FPS does not degrade animation to thirty-seven FPS')
local pose75=idleGeometry[1].Strokes[1].Part.CFrame.Position
idleClock=baseClock idleOrigin=baseOrigin idleStepAccum=0
for i=1,60 do heartbeat(1/60) end
local pose60=idleGeometry[1].Strokes[1].Part.CFrame.Position
near(pose75.X,pose60.X,'frame-rate-independent X drift') near(pose75.Y,pose60.Y,'frame-rate-independent Y drift')
near(pose75.Z,pose60.Z,'frame-rate-independent Z drift')
-- Near-camera glyphs fade out instead of filling the user's screen.
Workspace.CurrentCamera={CFrame={Position=idleGeometry[1].Strokes[1].Part.CFrame.Position}}
heartbeat(1/30) eq(idleGeometry[1].RenderAlpha,0,'camera bubble hides a near glyph')
Workspace.CurrentCamera.CFrame.Position=Vector3.new(1000,1000,1000)
heartbeat(1/30) near(idleGeometry[1].RenderAlpha,1,'glyph returns when camera has clearance')
-- Large glyphs dissolve before their edges can surround the camera.
local hero=idleGeometry[1]
Workspace.CurrentCamera.CFrame.Position=idleOrigin+hero.Offset+Vector3.new(0,0,8)
heartbeat(1/30) assert(hero.RenderAlpha>0 and hero.RenderAlpha<1,'size-aware camera fade has a soft transition')
-- A hidden endpoint must not leave a floating line; cached profiles restore it afterward.
local firstLink=idleLinkNodes[1]
Workspace.CurrentCamera.CFrame.Position=idleOrigin+firstLink.Source.Offset
heartbeat(1/30) eq(firstLink.Source.RenderAlpha,0,'near-camera link source hidden')
eq(idleLinks[1].Enabled,false,'link hides along with its endpoint') eq(firstLink.Level,0,'hidden endpoint selects invisible profile')
Workspace.CurrentCamera.CFrame.Position=Vector3.new(1000,1000,1000)
heartbeat(1/30) eq(idleLinks[1].Enabled,true,'link returns with its endpoint')
assert(firstLink.Level>0,'visible endpoint restores cached gradient')
local canopyLink=idleLinkNodes[13]
Workspace.CurrentCamera.CFrame.Position=idleOrigin+canopyLink.Source.Offset
heartbeat(1/30) eq(idleLinks[13].Enabled,false,'near-camera overhead edge also hides with its vertex')
Workspace.CurrentCamera.CFrame.Position=Vector3.new(1000,1000,1000)
heartbeat(1/30) eq(idleLinks[13].Enabled,true,'overhead edge returns after camera clears it')
eq(sequenceCount,sequencesBefore,'camera fades reuse gradients without allocation')
Workspace.CurrentCamera=nil
local stableOffset=idleGeometry[2].Offset
local origin=idleOrigin hrp.Position=Vector3.new(50,7,60) hum.MoveDirection=Vector3.new(1,0,0)
heartbeat(1/30) eq(idleActive,false,'moving cancels afk') eq(#tweens,2,'one shared fade-out tween')
eq(tweens[2].Info.Time,12,'twelve-second fade by default') eq(idleOrigin,origin,'cloud stays behind when player leaves')
advance(6) heartbeat(1/30) near(IdlePE.Rate,100,'half-density at six seconds') near(IdleGlints.Rate,12,'glints share the long fade')
for _,node in ipairs(idleGeometry) do
 assert(node.RenderAlpha>=0 and node.RenderAlpha<=0.5,'staggered soft opacity halfway through fade')
 for _,stroke in ipairs(node.Strokes) do assert(stroke.Part.Transparency>0.49 and stroke.Part.Transparency<1,'soft fade remains visible at six seconds') end
end
State.IdleParticleColor='cyan' CosmeticObjects.ApplyIdleMagicColor()
eq(IdlePE.Color.Keypoints[1].Value,'cyan','immediate particle recolor') eq(IdleGlints.Color.Keypoints[1].Value,'cyan','glints recolor together')
for _,part in ipairs(idleParts) do eq(part.Color,'cyan','immediate stroke recolor') end
for _,beam in ipairs(idleLinks) do eq(beam.Color.Keypoints[1].Value,'cyan','immediate link recolor') end
-- Reactivate during fade and ensure old fade cannot hide the new cloud.
hum.MoveDirection=Vector3.zero State.IdleTime=5 heartbeat(1/30)
eq(tweens[2].Cancelled,true,'reactivation cancels old fade') eq(idleOrigin,origin,'visible field does not teleport on distant reactivation')
eq(idlePendingOrigin,hrp.Position,'distant activation is queued behind soft dissolve')
advance(1.6) heartbeat(1/30) eq(idleOrigin,hrp.Position,'field moves only while fully transparent')
eq(idlePendingOrigin,nil,'distant rebase completed') eq(idleGeometry[2].Offset,stableOffset,'rebase keeps stable rune composition')
advance(2.4) heartbeat(1/30) eq(IdlePE.Rate,200,'cancelled fade cannot stop reactivated aura')
hum.State='Physics' heartbeat(1/30) eq(State.IdleTime,0,'ragdoll resets timer')
eq(tweens[#tweens].Info.Time,12,'ragdoll uses slow fade')
advance(12) heartbeat(1/30) eq(IdlePE.Rate,0,'all emission ends after fade') eq(IdleGlints.Rate,0,'glint emission also ends after fade')
for _,part in ipairs(idleParts) do eq(part.Transparency,1,'all strokes hidden on final fade frame') end
for _,beam in ipairs(idleLinks) do eq(beam.Enabled,false,'links hidden after fade') end
eq(IdleBloom.Intensity,0,'aura glow fades away')
hum.State='Running' hum.FloorMaterial='Air' State.IdleTime=9 heartbeat(1/30)
eq(State.IdleTime,0,'falling or jumping is not standing afk') hum.FloorMaterial='Ground'
-- Configurable long fade remains bounded and does not create per-stroke tweens.
State.IdleRuneFadeTime=25 State.IdleTime=5 heartbeat(1/30) advance(2.4) heartbeat(1/30)
CosmeticObjects.SetIdleAuraActive(false) eq(tweens[#tweens].Info.Time,25,'configurable twenty-five second fade')
advance(25) stepIdleStorm(false,1/30)
-- Nearby reactivation preserves the field and eases its centre without a visible reset.
State.IdleTime=5 heartbeat(1/30) advance(2.4) heartbeat(1/30)
local nearbyOrigin=idleOrigin local nearbyOffset=idleGeometry[2].Offset
hrp.Position=nearbyOrigin+Vector3.new(2,0,0) hum.MoveDirection=Vector3.new(1,0,0)
heartbeat(1/30) advance(0.6) heartbeat(1/30)
hum.MoveDirection=Vector3.zero State.IdleTime=5 heartbeat(1/30)
eq(idlePendingOrigin,nil,'nearby resume does not need a distant dissolve')
eq(idleGeometry[2].Offset,nearbyOffset,'nearby resume does not reshuffle glyphs')
assert(idleOrigin.X>nearbyOrigin.X and idleOrigin.X<hrp.Position.X,'nearby centre interpolates instead of snapping')
for i=1,120 do advance(1/60) heartbeat(1/60) end
assert((hrp.Position-idleOrigin).Magnitude<0.15,'nearby centre converges smoothly')
-- True spatial glyphs have rods at multiple depths, not just thicker 2D line art.
local spatialCount=0 for _,node in ipairs(idleGeometry) do if node.Spatial then spatialCount+=1 end end
eq(spatialCount,26,'twenty-six glyphs have genuinely spatial edge arrangements')
eq(#idleGeometry[2].Strokes,12,'diamond is a twelve-edge octahedron')
eq(#idleGeometry[12].Strokes,6,'triangle is a six-edge tetrahedron')
assert(#idleGeometry[1].Strokes==8 and idleGeometry[1].Spatial,'large H has front/back and connecting edges')
local positive,negative=false,false
for _,stroke in ipairs(idleGeometry[1].Strokes) do
 positive=positive or stroke.LocalCFrame.Position.Z>0 negative=negative or stroke.LocalCFrame.Position.Z<0
end
assert(positive and negative,'featured rune genuinely spans front and back depths')
PRESETS.Night={Brightness=1.8,OutdoorAmbient=Color3.fromRGB(100,110,150),ColorShiftTop=Color3.fromRGB(100,140,255)}
PRESETS.Bright={Brightness=2.3,OutdoorAmbient=Color3.fromRGB(180,180,200),ColorShiftTop=Color3.fromRGB(255,225,180)}
State.ActivePreset='Night' State.IdleAutoShaderColor=true State.IdleHideOnBrightShaders=true
TempoEffects.SyncIdleRuneStyle() State.IdleTime=5 heartbeat(1/30) advance(2.4) heartbeat(1/30)
local blue=IdlePE.Color.Keypoints[1].Value local hue=blue:ToHSV()
assert(hue>0.5 and hue<0.75,'night shader makes runes blue')
for _,part in ipairs(idleParts) do eq(part.Color,blue,'all spatial edges use shader palette') end
local clears=IdlePE.ClearCount or 0 local glintClears=IdleGlints.ClearCount or 0
State.ActivePreset='Bright' TempoEffects.SyncIdleRuneStyle()
eq(CosmeticObjects.IdleShaderSuppressed,true,'bright shader auto-disables effect')
eq(State.IdleVFXEnabled,true,'shader suppression preserves user toggle')
eq(IdlePE.Rate,0,'no spark emission on bright shader') eq(IdlePE.ClearCount,clears+1,'old sparks cleared only on transition')
eq(IdleBloom.Intensity,0,'no extra bloom on bright shader')
eq(IdleGlints.Rate,0,'no large stars on suppressed shader') eq(IdleGlints.ClearCount,glintClears+1,'old glints cleared immediately')
for _,part in ipairs(idleParts) do eq(part.Transparency,1,'no visible runes on bright shader') end
for i=1,10 do heartbeat(1/30) end eq(IdlePE.ClearCount,clears+1,'no repeated particle clears')
State.ActivePreset='Night' TempoEffects.SyncIdleRuneStyle() heartbeat(1/30) advance(2.4) heartbeat(1/30)
near(IdlePE.Rate,200,'return to dark shader restores afk aura') near(IdleGlints.Rate,24,'glints resume on dark shader')
State.ActivePreset='Bright' State.IdleHideOnBrightShaders=false TempoEffects.SyncIdleRuneStyle() heartbeat(1/30)
eq(CosmeticObjects.IdleShaderSuppressed,false,'user can override bright preset suppression')
State.IdleAutoShaderColor=false State.IdleParticleColor='manual-cyan' CosmeticObjects.ApplyIdleMagicColor()
eq(IdlePE.Color.Keypoints[1].Value,'manual-cyan','manual color override still works')
local oldOrigin=idleOrigin
stepIdleStorm(false,1/30) advance(0.6) stepIdleStorm(false,1/30)
hrp.Position=oldOrigin+Vector3.new(40,0,0) stepIdleStorm(true,1/30)
assert(idlePendingOrigin~=nil,'distant move queues reveal')
stepIdleStorm(false,1/30) eq(idlePendingOrigin,nil,'movement cancels pending distant reveal')
advance(2) stepIdleStorm(false,1/30) eq(idleOrigin,oldOrigin,'cancelled pending reveal never teleports field')
local removed=idleParts[3] removed:Destroy() eq(idleMagicValid(hrp),false,'missing stroke invalidates effect')
State.IdleTime=9 createIdleMagic(char) eq(idleMagicValid(hrp),true,'missing stroke restored')
eq(firstFolder.Destroyed,true,'old rune pool cleaned') eq(State.IdleTime,9,'repair preserves timer')
eq(#idleLinkNodes,48,'repair replaces endpoint references without accumulation')
eq(idleLinkProfiles[33],profileCache,'immutable gradient profiles survive pool repair')
local oldGlints=IdleGlints oldGlints:Destroy() eq(idleMagicValid(hrp),false,'deleted glints invalidate pool')
createIdleMagic(char) eq(idleMagicValid(hrp),true,'deleted glint emitter restored')
assert(IdleGlints~=oldGlints,'restoration replaces dead emitter')
local canopyPart=idleCanopy[1].Strokes[1].Part canopyPart:Destroy()
eq(idleMagicValid(hrp),false,'missing canopy point detected') createIdleMagic(char)
eq(#idleCanopy,24,'missing canopy point restored without accumulating nodes')
eq(#idleParts,485,'repair retains bounded part pool')
advance(301) eq(idleMagicValid(hrp),false,'Debris expiry detected') createIdleMagic(char)
eq(idleMagicValid(hrp),true,'Debris-expired pool recoverable')
local bloom=IdleBloom local folder=IdleFolder local glints=IdleGlints
hrp.Parent=nil LocalPlayer.CharacterRemoving.callback(char)
eq(folder.Destroyed,true,'despawn cleans folder even after root detaches') eq(bloom.Destroyed,true,'despawn cleans scoped bloom')
eq(glints.Destroyed,true,'despawn destroys extra star emitter')
eq(#idleCanopy,0,'canopy references cleared') eq(#idleRenderNodes,0,'combined render pool cleared')
eq(#idleParts,0,'stroke references cleared') eq(#idleLinks,0,'beam references cleared') eq(#idleLinkNodes,0,'endpoint references cleared')
local nextChar=character() LocalPlayer.Character=nextChar LocalPlayer.CharacterAdded.callback(nextChar)
eq(#idleGeometry,96,'new character gets one pool') clearIdleMagic()
-- Accent placement follows horizontal character orientation, never pitch or a degenerate heading.
local tiltedChar,tiltedRoot=character() tiltedRoot.CFrame.LookVector=Vector3.new(0,1,0)
LocalPlayer.Character=tiltedChar createIdleMagic(tiltedChar)
near(idleGeometry[1].Offset.X,5,'vertical look uses stable horizontal fallback')
near(idleGeometry[1].Offset.Z,-22,'vertical look keeps accent forward') checkBalancedField(false) clearIdleMagic()
local rotatedChar,rotatedRoot=character() rotatedRoot.CFrame.LookVector=Vector3.new(1,0,0)
LocalPlayer.Character=rotatedChar createIdleMagic(rotatedChar)
near(idleGeometry[1].Offset.X,22,'accent follows rotated horizontal heading')
near(idleGeometry[1].Offset.Z,5,'side offset rotates with heading') checkBalancedField(false) clearIdleMagic()
State.IdleVFXEnabled=false createIdleMagic(nextChar) eq(#idleGeometry,0,'disabled effect not recreated')
State.IdleVFXEnabled=true
local waiting={FindFirstChild=function() return nil end,WaitForChild=function() clearIdleMagic() return hrp end}
LocalPlayer.Character=waiting createIdleMagic(waiting) eq(#idleGeometry,0,'cleanup cancels pending creation')
return 'PASS: reference rune field, overhead constellation, two spark layers, cached links, camera clearance, reactivation, shaders, Debris and cleanup'
`;
console.log(...await state.loadstring(lifecycle, 'tempo-rune-lifecycle', true)());


const presetPolicy = `
${colorMock}
${catalog}
local State={IdleParticleColor=Color3.fromRGB(255,160,24),IdleAutoShaderColor=true,IdleHideOnBrightShaders=true}
local Lighting={Brightness=2,ExposureCompensation=0}
local TempoEffects={ResolvePresetName=function(name) return name end}
${runeStyle}
local count,hidden=0,{}
for name,preset in pairs(PRESETS) do
 State.ActivePreset=name
 local color,blocked=TempoEffects.ResolveIdleRuneStyle()
 assert(type(blocked)=='boolean','visibility policy must be boolean for '..name)
 local h,s,v=color:ToHSV()
 assert(h>=0 and h<=1 and s>=0.5 and s<=0.900001 and v==1,'saturated, non-white shader palette for '..name)
 assert(color.R>=0 and color.R<=1 and color.G>=0 and color.G<=1 and color.B>=0 and color.B<=1,'valid Color3 for '..name)
 if blocked then table.insert(hidden,name) end
 count+=1
end
assert(count==40,'all forty presets covered')
assert(#hidden==9,'expected nine bright/default-disabled presets')
State.ActivePreset='[Night] Deep Space'
local night,blocked=TempoEffects.ResolveIdleRuneStyle() assert(not blocked,'night scene stays enabled')
State.ActivePreset='[Nature] Toxic Wasteland'
local green=TempoEffects.ResolveIdleRuneStyle() assert(green.G>green.R and green.G>green.B,'toxic shader uses green runes')
State.ActivePreset='[Retro] Vibecode Pink'
local pink=TempoEffects.ResolveIdleRuneStyle() assert(pink.R>pink.G and pink.B>pink.G,'pink shader uses pink/purple runes')
State.ActivePreset='[Day] RTX Realistic Midday'
local _,bright=TempoEffects.ResolveIdleRuneStyle() assert(bright,'bright midday hidden by default')
State.IdleHideOnBrightShaders=false local _,forced=TempoEffects.ResolveIdleRuneStyle() assert(not forced,'bright override works')
State.IdleAutoShaderColor=false local manual=TempoEffects.ResolveIdleRuneStyle()
assert(manual==State.IdleParticleColor,'manual color not overwritten')
State.IdleHideOnBrightShaders=true State.ActivePreset='Стандарт (Сброс)' State.Fullbright=true
local _,fullbright=TempoEffects.ResolveIdleRuneStyle() assert(fullbright,'Fullbright guarded')
State.Fullbright=false Lighting.ExposureCompensation=0.8
local _,exposed=TempoEffects.ResolveIdleRuneStyle() assert(exposed,'manual overexposure guarded')
Lighting.ExposureCompensation=0 Lighting.Brightness=3.5
local _,overlit=TempoEffects.ResolveIdleRuneStyle() assert(overlit,'manual high brightness guarded')
Lighting.Brightness=2 State.IdleAutoShaderColor=true State.ActivePreset='24h Live Cycle' State.TimeCycleEnabled=true
State.ColorShiftTop=Color3.fromRGB(70,150,255)
local dynamic,dynamicHidden=TempoEffects.ResolveIdleRuneStyle()
assert(dynamic.B>dynamic.R and not dynamicHidden,'live time-cycle palette supported without preset entry')
table.sort(hidden)
return 'PASS: palette/visibility policy covers all 40 presets; bright defaults: '..table.concat(hidden,', ')
`;
console.log(...await state.loadstring(presetPolicy, 'tempo-rune-preset-policy', true)());
const applyPresetSource = between('local function applyPreset(presetName)', '\n-- Парящие частицы вокруг камеры');
if (!applyPresetSource.includes('TempoEffects.SyncIdleRuneStyle()')) throw new Error('Preset change must refresh runes immediately');
state.destroy();
