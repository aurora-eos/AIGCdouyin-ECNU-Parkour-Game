---@id 95657655-d85d-4e27-b06e-59d9a9007efa
---@sourceScriptId 376d5673-ffdb-4ca1-becb-4bc049bd09ab
---@referenceName campus-anomaly-presentation.lua
-- Scoped, temporary presentation only. The first-segment owner supplies the five-second clock.
---@displayName 校门蓝金星光异变表现
---@start
---@var CoreEffect:UnityEngine.GameObject=nil
---@name 拾取星光爆发
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@var GroundVeinEffect:UnityEngine.GameObject=nil
---@name 地面蓝金星脉
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@var GroundRingEffect:UnityEngine.GameObject=nil
---@name 地面扩散能量波
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@var DistantEffect:UnityEngine.GameObject=nil
---@name 校园远处星光柱
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@var AwakeningSound:UnityEngine.AudioClip=nil
---@name 星光苏醒音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var AwakeningSoundVolume:number=0.48
---@name 星光苏醒音量
---@var AwakeningSoundMaxDistance:number=45
---@name 星光苏醒最大作用范围
---@desc 单位米；小于等于0时静音
---@end

local audioOwner,gameMixer,audioWarning
local function gameAudio(method,...)
 if not gameMixer then
  audioOwner=audioOwner or require("official.core.runtime_scope").from(self)
  gameMixer=audioOwner and audioOwner:GetScript("campus-soundscape.lua")
 end
 if not gameMixer then return false end
 if method=="Present"then return true end
 local f=gameMixer[method]
 if not f then return false end
 local ok,result=pcall(f,...)
 if not ok and not audioWarning then audioWarning=true;print("Liva audio / "..method.." / "..tostring(result))end
 return ok and result~=false
end
local U=CS.UnityEngine
local V3=U.Vector3
local Effect=require("official.effect.playback")
local s={active=false,age=0,plans={},handles={},lights={},created=0,error="",stopped=false}
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function smooth(v)v=clamp(v,0,1);return v*v*(3-2*v)end
local function reference(kind)
 if kind=="core" then return CoreEffect end
 if kind=="vein" then return GroundVeinEffect end
 if kind=="ring" then return GroundRingEffect end
 if kind=="distant" then return DistantEffect end
end
local function destroyFeedback()
 if s.camera then U.Object.Destroy(s.camera.gameObject);s.camera=nil end
 for _,light in ipairs(s.lights)do if light then U.Object.Destroy(light.gameObject)end end
 s.lights={}
 if s.audio then s.audio:Stop();U.Object.Destroy(s.audio.gameObject);s.audio=nil end
 s.audioClip=nil;s.baseCamera=nil
end
function Finish()
 s.active=false
 for _,handle in ipairs(s.handles)do handle:Release()end
 s.handles={};s.plans={};destroyFeedback()
end
local function pointLight(name,at,tint,power,radius)
 local o=U.GameObject(name);o.transform:SetParent(self.transform,true);o.transform.position=at
 local l=o:AddComponent(typeof(U.Light));l.type=U.LightType.Point;l.shadows=U.LightShadows.None
 l.color=tint;l.intensity=0;l.range=radius;s.lights[#s.lights+1]=l
 return l
end
local function applySoundSettings()
 if not s.audio then return false end
 if s.audioClip~=AwakeningSound then s.audio:Stop();s.audioClip=AwakeningSound end
 local radius=tonumber(AwakeningSoundMaxDistance)or 0
 s.audio.volume=clamp(tonumber(AwakeningSoundVolume)or 0,0,1)
 if not s.audioClip or radius<=0 or s.audio.volume<=0 then s.audio:Stop();return false end
 s.audio.minDistance=math.min(1,radius*.1);s.audio.maxDistance=radius
 return true
end
local function makeFeedback(origin)
 pointLight("星光异变 · 近景蓝光",origin+V3(0,1.3,0),U.Color(.08,.35,1,1),2.2,15)
 pointLight("星光异变 · 校门暖金反馈",origin+s.forward*31+V3(0,2.1,0),U.Color(1,.67,.22,1),1.8,19)
 local camera=CS.DouyinCameraService.GetCamera()
 if camera then
  local o=U.GameObject("星光异变 · 短暂聚焦镜头");o.transform:SetParent(self.transform,true)
  local c=o:AddComponent(typeof(U.Camera));c:CopyFrom(camera)
  c.depth=camera.depth+5;c.nearClipPlane=math.max(.05,camera.nearClipPlane)
  c.transform.position=camera.transform.position;c.transform.rotation=camera.transform.rotation
  s.camera=c;s.baseCamera=camera;s.baseFov=camera.fieldOfView
 end
 if AwakeningSound~=nil and not gameAudio("Present")then
  local o=U.GameObject("星光异变 · 原创能量提示音");o.transform:SetParent(self.transform,true);o.transform.position=origin+V3(0,1,0)
  local a=o:AddComponent(typeof(U.AudioSource));a.playOnAwake=false;a.loop=false;a.spatialBlend=1
  a.rolloffMode=U.AudioRolloffMode.Linear;s.audio=a
  if applySoundSettings()then a:PlayOneShot(s.audioClip)end
 end
end
function Begin(origin,forward,shard,lawn,qunxian)
 Finish();s.active=true;s.age=0;s.stopped=false;s.created=0;s.error="";s.feedbackTicks=0
 s.forward=V3(forward.x,0,forward.z).normalized;s.origin=origin
 local rotation=U.Quaternion.LookRotation(s.forward,V3.up)
 local function plan(kind,at,delay,scale,rot)
  s.plans[#s.plans+1]={kind=kind,at=at,delay=delay,expires=delay+1.0,scale=scale or 1,rotation=rot}
 end
 plan("core",shard or origin+V3(0,1.4,0),0,1.55)
 plan("ring",origin+V3(0,.03,0),0,1.0)
 for i,d in ipairs({0,13.5,27,40.5})do
  plan("vein",origin+s.forward*d+V3(0,.025,0),(i-1)*.35,1,rotation)
 end
 plan("distant",origin+s.forward*55+V3(0,.05,0),.35,1)
 if lawn then plan("distant",lawn+V3(0,.05,0),.65,1.1)end
 if qunxian then plan("distant",qunxian+V3(0,.05,0),.95,1.05)end
 local ok,why=pcall(makeFeedback,origin)
 if not ok then s.error="optional-feedback: "..tostring(why);destroyFeedback()end
 return true
end
function Tick(age)
 if not s.active then return end
 s.age=math.max(0,math.min(5,tonumber(age)or 0))
 if not s.stopped then
  for _,p in ipairs(s.plans)do
   local ref=reference(p.kind)
   if p.handle and p.reference~=ref then
    p.handle:Release();p.handle=nil
   end
   if not p.handle and ref~=nil and s.age>=p.delay and s.age<=p.expires and s.age>=(p.retryAt or 0)then
    p.retryAt=s.age+.12
    local ok,h,reason=pcall(Effect.create,self,ref,p.at,{rotation=p.rotation,scale=p.scale})
    if ok and h then
     p.handle=h;p.reference=ref;s.handles[#s.handles+1]=h;s.created=s.created+1
    elseif not ok then s.error="effect-create: "..tostring(h)
    else p.lastError=tostring(reason)end
   end
  end
 end
 if s.audio and s.audio.isPlaying then applySoundSettings()end
 -- Drive visual feedback from the same verified Tick as the event clock.
 -- The host's optional LateUpdate callback is not a playback dependency.
 LateTick()
end
function StopEmission()
 if s.stopped then return end
 s.stopped=true;for _,h in ipairs(s.handles)do h:Stop(false)end
end
function LateTick()
 if not s.active then return end
 s.feedbackTicks=(s.feedbackTicks or 0)+1
 local age=s.age
 local envelope=smooth(age/.18)*(1-smooth((age-3.7)/1.3))
 local pulse=1+.10*math.sin(age*math.pi*1.5)
 if s.lights[1]then s.lights[1].intensity=2.2*envelope*pulse end
 if s.lights[2]then s.lights[2].intensity=1.8*envelope end
 local c,base=s.camera,s.baseCamera
 if c and base then
  local focus=smooth(age/.13)*(1-smooth((age-.18)/.30))
  local open=smooth((age-.35)/.35)*(1-smooth((age-3.8)/1.2))
  local baseFov=s.baseFov or 58
  c.fieldOfView=baseFov-4*focus+(70-baseFov)*open
  c.transform.position=base.transform.position+V3(0,.12*envelope,0)
  c.transform.rotation=U.Quaternion.AngleAxis(-9*open,base.transform.right)*base.transform.rotation
 end
end
function GetCamera()return s.active and s.camera or nil end
function GetEnergyEffectReferences()
 return {core=CoreEffect,vein=GroundVeinEffect,ring=GroundRingEffect,distant=DistantEffect}
end
function GetState()
 local ready=0;local errors={}
 for _,p in ipairs(s.plans)do
  if p.handle and p.handle:IsReady()then ready=ready+1 end
  if p.lastError then errors[#errors+1]={kind=p.kind,error=p.lastError}end
 end
 return {active=s.active,age=s.age,created=s.created,ownedEffects=#s.handles,readyEffects=ready,
  plannedEffects=#s.plans,lights=#s.lights,camera=s.camera~=nil,audio=s.audio~=nil,
  stopped=s.stopped,error=s.error,loadErrors=errors,maximumSeconds=5,
  feedbackTicks=s.feedbackTicks or 0,cameraFov=s.camera and s.camera.fieldOfView or nil,
  blueLight=s.lights[1] and s.lights[1].intensity or 0,goldLight=s.lights[2] and s.lights[2].intensity or 0}
end
function OnDisable()Finish()end
function OnDestroy()Finish()end
