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
const idleMockSetup = `
local idleEmitters = {CosmeticObjects.IdleEmitter,
 {Parent=true,Rate=0,Color=ColorSequence.new(State.IdleParticleColor)},
 {Parent=true,Rate=0,Color=ColorSequence.new(State.IdleParticleColor)}}
CosmeticObjects.IdleEmitters=idleEmitters
CosmeticObjects.IdleAttachment={Parent=true}
local lastIdleColor
local idleRandom={NextNumber=function(_,lo,hi) return (lo+hi)/2 end}
local IDLE_HALF_SIZE=Vector3.new(20,10,20)
local IDLE_LAYERS={{MaxRate=10},{MaxRate=25},{MaxRate=100}}
`;
const harness = `
local math = setmetatable({lerp = function(a,b,t) return a + (b-a)*t end}, {__index = math})
local Vector3 = {}
local mt = {}
function Vector3.new(x,y,z) return setmetatable({X=x,Y=y,Z=z}, mt) end
mt.__add = function(a,b) return Vector3.new(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
mt.__mul = function(a,b) return Vector3.new(a.X*b.X,a.Y*b.Y,a.Z*b.Z) end
mt.__index = function(a,k) if k == 'Magnitude' then return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z) end end
local CFrame = {new = function(v) return v end}
local ColorSequence = {new = function(v) return {Keypoints={{Value=v}}} end}
local Enum = {HumanoidStateType={Physics='Physics',FallingDown='FallingDown',Ragdoll='Ragdoll'}}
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
eq(CosmeticObjects.IdleEmitter.Rate,10,'after five seconds')
eq(CosmeticObjects.IdleEmitters[2].Rate,25,'rune rate')
eq(CosmeticObjects.IdleEmitters[3].Rate,100,'spark rate')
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
const fullHeartbeat = between('\t\tlocal now = tick()\n\n\t\t-- 0A)', '\n\tend))\nend\n\n-- Эффект приближения');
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
local Enum={NormalId={Bottom='Bottom',Top='Top'},HumanoidStateType={Physics='Physics',FallingDown='FallingDown',Ragdoll='Ragdoll'}}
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
local Workspace={CurrentCamera=cam,FindFirstChildOfClass=function() return nil end}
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
State.IdleTime=8 CosmeticObjects.IdleEmitter.Rate=50 CosmeticObjects.SetIdleAuraActive(false)
eq(State.IdleTime,0,'Idle off resets timer immediately') eq(CosmeticObjects.IdleEmitter.Rate,0,'Idle off sets zero rate immediately')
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

const idleController = between('\tlocal hostHRP\n\tlocal IdlePE1, IdlePE2, IdlePE3', '\n\t-- Основной цикл RunService.Heartbeat');
if (/Instance\.new\("(?:Part|PointLight|BillboardGui)"\)/.test(idleController)) {
  throw new Error('Idle must create only Attachment and ParticleEmitter');
}
const lifecycle = `
local function eq(a,b,label) assert(a==b,label .. ': '..tostring(a)..' ~= '..tostring(b)) end
local Vector3={new=function(x,y,z) return {X=x,Y=y,Z=z,Kind='Vector3'} end}
local Vector2={new=function(x,y) return {X=x,Y=y} end}
local NumberRange={new=function(a,b) return {Min=a,Max=b or a} end}
local NumberSequenceKeypoint={new=function(t,v) return {Time=t,Value=v} end}
local NumberSequence={new=function(v) return {Kind='NumberSequence',Keypoints=v} end}
local ColorSequence={new=function(v) return {Keypoints={{Value=v}}} end}
local Enum={ParticleEmitterShape={Box='Box'},ParticleEmitterShapeStyle={Volume='Volume'}}
local Random={new=function()
 local n=0
 return {NextNumber=function(_,lo,hi) n=(n+0.137)%1 return lo+(hi-lo)*n end}
end}
local instances={}
local methods={}
local Instance={}
function Instance.new(class)
 assert(class=='Attachment' or class=='ParticleEmitter','unexpected Idle instance: '..class)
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
function methods:Destroy()
 for _,o in ipairs(instances) do if o.Parent==self then o:Destroy() end end
 self.Parent=nil self.Destroyed=true
end
local safeDestroy=function(o) if o then o:Destroy() end end
local trackInst=function(o) return o end
local function signal()
 return {Connect=function(self,callback) self.callback=callback return {Disconnect=function() end} end}
end
local trackConn=function(c) return c end
local task={spawn=function(fn,...) fn(...) end}
local function character()
 local char={}
 local hrp={Parent=char,FindFirstChild=methods.FindFirstChild}
 function char:FindFirstChild(k) if k=='HumanoidRootPart' then return hrp end end
 function char:WaitForChild() return hrp end
 return char,hrp
end
local State={IdleVFXEnabled=true,IdleParticleColor='pink',IdleTime=0}
local CosmeticObjects={}
local LocalPlayer={CharacterAdded=signal(),CharacterRemoving=signal()}
${idleController}
local char,hrp=character()
LocalPlayer.Character=char LocalPlayer.CharacterAdded.callback(char)
eq(#idleEmitters,3,'three Idle layers') eq(CosmeticObjects.IdleAttachment.Name,'TempoIdleAtt','attachment name')
eq(CosmeticObjects.IdleAttachment.Parent,hrp,'attachment belongs to root')
local expectedRates={10,25,100}
local expectedSizes={5,2.5,1}
local lifetimes={{3,5},{2,4},{1,2}}
local speeds={{1,2},{2,5},{4,8}}
local textures={'rbxassetid://127817121','rbxassetid://234376725','rbxasset://textures/particles/sparkles_main.dds'}
for i,pe in ipairs(idleEmitters) do
 eq(pe.Parent,CosmeticObjects.IdleAttachment,'emitter parent') eq(pe.Shape,'Box','shape') eq(pe.ShapeStyle,'Volume','shape style')
 eq(pe.Rate,0,'starts inactive') eq(pe.Texture,textures[i],'texture') eq(pe.LightEmission,1,'emissive layer')
 eq(pe.LockedToPart,false,'released particles do not teleport') eq(pe.Size.Keypoints[1].Value,expectedSizes[i],'particle start size')
 eq(pe.Size.Keypoints[2].Value,0,'particles shrink to zero')
 eq(pe.Lifetime.Min,lifetimes[i][1],'lifetime min') eq(pe.Lifetime.Max,lifetimes[i][2],'lifetime max')
 eq(pe.Speed.Min,speeds[i][1],'speed min') eq(pe.Speed.Max,speeds[i][2],'speed max')
end
local firstAtt=CosmeticObjects.IdleAttachment
createIdleMagic(char) eq(CosmeticObjects.IdleAttachment,firstAtt,'creation is idempotent')
local visited={}
for n=1,120 do
 stepIdleStorm(true)
 local p=firstAtt.Position
 assert(math.abs(p.X)<=20 and math.abs(p.Y)<=10 and math.abs(p.Z)<=20,'spawn position inside 40x20x40 volume')
 visited[math.floor(p.X)]=true
end
local positions=0 for _ in pairs(visited) do positions+=1 end assert(positions>10,'spawn position actually varies')
for i,pe in ipairs(idleEmitters) do eq(pe.Rate,expectedRates[i],'per-layer active rate') end
State.IdleParticleColor='cyan' stepIdleStorm(true)
for _,pe in ipairs(idleEmitters) do eq(pe.Color.Keypoints[1].Value,'cyan','all layers recolored') end
State.IdleTime=9 CosmeticObjects.SetIdleAuraActive(false) eq(State.IdleTime,0,'immediate idle timer reset')
for _,pe in ipairs(idleEmitters) do eq(pe.Rate,0,'all layers stop without Destroy') eq(pe.Destroyed,nil,'particles allowed to expire') end
local old1,old2,old3=IdlePE1,IdlePE2,IdlePE3
old2:Destroy() eq(idleMagicValid(hrp),false,'missing layer invalidates storm')
createIdleMagic(char) eq(#idleEmitters,3,'missing layer rebuilt') eq(firstAtt.Destroyed,true,'old attachment cleaned')
eq(old1.Destroyed,true,'old circles cleaned') eq(old3.Destroyed,true,'old sparks cleaned')
local att=CosmeticObjects.IdleAttachment
LocalPlayer.CharacterRemoving.callback(char)
eq(att.Destroyed,true,'despawn cleans attachment') eq(#idleEmitters,0,'despawn clears layer references')
eq(IdlePE1,nil,'local circle ref cleared') eq(IdlePE2,nil,'local rune ref cleared') eq(IdlePE3,nil,'local spark ref cleared')
local nextChar,nextRoot=character() LocalPlayer.Character=nextChar LocalPlayer.CharacterAdded.callback(nextChar)
eq(CosmeticObjects.IdleAttachment.Parent,nextRoot,'respawn attaches to new root') eq(#idleEmitters,3,'respawn creates exactly three layers')
clearIdleMagic() State.IdleVFXEnabled=false createIdleMagic(nextChar) eq(#idleEmitters,0,'disabled effect not recreated')
-- Simulate cleanup while a CharacterAdded task is waiting for its root.
State.IdleVFXEnabled=true
local waiting={FindFirstChild=function() return nil end,WaitForChild=function() clearIdleMagic() return nextRoot end}
LocalPlayer.Character=waiting createIdleMagic(waiting) eq(#idleEmitters,0,'cleanup cancels pending creation')
return 'PASS: three-layer Idle creation, settings, volume sampling, rates/color, recovery, respawn, pending-task cleanup'
`;
console.log(...await state.loadstring(lifecycle, 'tempo-idle-lifecycle', true)());
state.destroy();
