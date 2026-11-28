---@id 64cff41c-ef79-413d-9253-56f760d98451
---@sourceScriptId bca8160e-5ae6-4708-b062-fdc2206668d4
---@referenceName campus-stage-three-audio.lua
---@displayName 丽娃河星光武器与净化音效
---@start
---@var PistolSound:UnityEngine.AudioClip=nil
---@name 水弹音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var PistolSoundVolume:number=0.26
---@name 水弹音量
---@desc 0–1，0表示静音
---@var PistolSoundMaxDistance:number=25
---@name 水弹最大作用范围
---@desc 单位米，小于等于0不播放
---@var BombSound:UnityEngine.AudioClip=nil
---@name 星爆音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var BombSoundVolume:number=0.32
---@name 星爆音量
---@desc 0–1，0表示静音
---@var BombSoundMaxDistance:number=35
---@name 星爆最大作用范围
---@desc 单位米，小于等于0不播放
---@var BladeSound:UnityEngine.AudioClip=nil
---@name 星刃掠风音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var BladeSoundVolume:number=0.29
---@name 星刃掠风音量
---@desc 0–1，0表示静音
---@var BladeSoundMaxDistance:number=28
---@name 星刃掠风最大作用范围
---@desc 单位米，小于等于0不播放
---@var CannonChargeSound:UnityEngine.AudioClip=nil
---@name 星炮蓄力音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var CannonChargeSoundVolume:number=0.29
---@name 星炮蓄力音量
---@desc 0–1，0表示静音
---@var CannonChargeSoundMaxDistance:number=25
---@name 星炮蓄力最大作用范围
---@desc 单位米，小于等于0不播放
---@var CannonFireSound:UnityEngine.AudioClip=nil
---@name 星炮释放音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var CannonFireSoundVolume:number=0.36
---@name 星炮释放音量
---@desc 0–1，0表示静音
---@var CannonFireSoundMaxDistance:number=38
---@name 星炮释放最大作用范围
---@desc 单位米，小于等于0不播放
---@var HitSound:UnityEngine.AudioClip=nil
---@name 命中水花音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var HitSoundVolume:number=0.24
---@name 命中水花音量
---@desc 0–1，0表示静音
---@var HitSoundMaxDistance:number=28
---@name 命中水花最大作用范围
---@desc 单位米，小于等于0不播放
---@var HealSound:UnityEngine.AudioClip=nil
---@name 治愈清音
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var HealSoundVolume:number=0.34
---@name 治愈音量
---@desc 0–1，0表示静音
---@var HealSoundMaxDistance:number=22
---@name 治愈最大作用范围
---@desc 单位米，小于等于0不播放
---@var PurifySound:UnityEngine.AudioClip=nil
---@name 净化音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var PurifySoundVolume:number=0.34
---@name 净化音量
---@desc 0–1，0表示静音
---@var PurifySoundMaxDistance:number=45
---@name 净化最大作用范围
---@desc 单位米，小于等于0不播放
---@var NailongSound:UnityEngine.AudioClip=nil
---@name 原创可爱啾音
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var NailongSoundVolume:number=0.31
---@name 可爱啾音音量
---@desc 0–1，0表示静音；非角色官方原音
---@var NailongSoundMaxDistance:number=30
---@name 可爱啾音最大作用范围
---@desc 单位米，小于等于0不播放
---@var FinishSound:UnityEngine.AudioClip=nil
---@name 第三段完成音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var FinishSoundVolume:number=0.36
---@name 第三段完成音量
---@desc 0–1，0表示静音
---@var FinishSoundMaxDistance:number=38
---@name 第三段完成最大作用范围
---@desc 单位米，小于等于0不播放
---@end
-- Four owned voices, spatial linear attenuation, no clip ownership and no score authority.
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
local s={ready=false,time=0,voices={},played=0,dropped=0,stolen=0,nextAllowed={},counts={},error="",lastReason=""}
local defs={pistol={cooldown=.07,priority=1},bomb={cooldown=.14,priority=2},blade={cooldown=.12,priority=1},
 cannon_charge={cooldown=.20,priority=2},cannon_fire={cooldown=.14,priority=3},hit={cooldown=.08,priority=1},
 heal={cooldown=.12,priority=3},purify={cooldown=.40,priority=4},river_spirit={cooldown=.30,priority=3},finish={cooldown=.60,priority=4}}
local order={"pistol","bomb","blade","cannon_charge","cannon_fire","hit","heal","purify","river_spirit","finish"}
local aliases={gun="pistol",dynamite="bomb",boomerang="blade",blade_return="blade",boss_hit="hit",heal_pickup="heal",win="finish"}
local soundKeys={pistol="watergun",bomb="bomb_throw",blade="blade_throw",blade_return="blade_return",river_spirit="dragon_call",finish="complete"}
local function finite(v)return type(v)=="number"and v==v and v~=math.huge and v~=-math.huge end
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function settings(key)
 if key=="pistol"then return PistolSound,PistolSoundVolume,PistolSoundMaxDistance
 elseif key=="bomb"then return BombSound,BombSoundVolume,BombSoundMaxDistance
 elseif key=="blade"then return BladeSound,BladeSoundVolume,BladeSoundMaxDistance
 elseif key=="cannon_charge"then return CannonChargeSound,CannonChargeSoundVolume,CannonChargeSoundMaxDistance
 elseif key=="cannon_fire"then return CannonFireSound,CannonFireSoundVolume,CannonFireSoundMaxDistance
 elseif key=="hit"then return HitSound,HitSoundVolume,HitSoundMaxDistance
 elseif key=="heal"then return HealSound,HealSoundVolume,HealSoundMaxDistance
 elseif key=="purify"then return PurifySound,PurifySoundVolume,PurifySoundMaxDistance
 elseif key=="river_spirit"then return NailongSound,NailongSoundVolume,NailongSoundMaxDistance
 elseif key=="finish"then return FinishSound,FinishSoundVolume,FinishSoundMaxDistance end
end
local function stopVoice(v)
 v.source:Stop();v.source.volume=0;v.active=false;v.key=nil;v.clip=nil;v.untilTime=0
end
local function blocked(reason)
 s.dropped=s.dropped+1;s.lastReason=reason;return false,reason
end
local function busy(v)
 return v.active and (s.time<(v.untilTime or 0)or v.source.isPlaying)
end
local function apply(v)
 local clip,volume,range=settings(v.key)
 volume=finite(volume)and clamp(volume,0,1)or 0;range=finite(range)and range or 0
 if clip==nil or clip~=v.clip or volume<=0 or range<=0 then stopVoice(v);return false end
 v.source.volume=volume;v.source.minDistance=math.min(1,range*.10);v.source.maxDistance=range
 v.source.transform.position=v.position;return true
end
function Initialize(parent)
 if s.ready then return true,nil end
 local reference=parent
 if reference then local ok,t=pcall(function()return reference.transform end);if ok and t then reference=t end end
 if not reference and self then reference=self.transform end
 if not reference then return false,"audio-parent-unavailable"end
 s.anchor=reference;s.root=U.GameObject("丽娃星图 · 第三段原创音效池");s.root.transform:SetParent(reference,true)
 for i=1,4 do
  local o=U.GameObject("空间音效声部 "..i);o.transform:SetParent(s.root.transform,false)
  local source=o:AddComponent(typeof(U.AudioSource));source.playOnAwake=false;source.loop=false
  source.spatialBlend=1;source.rolloffMode=U.AudioRolloffMode.Linear;source.volume=0;source.minDistance=.1;source.maxDistance=1
  s.voices[i]={source=source,active=false,index=i,untilTime=0}
 end
 s.ready=true;s.error="";return true,nil
end
function Stop(key)
 if key then gameAudio("Cancel",soundKeys[key]or key)end
 key=aliases[key]or key;local count=0
 for _,v in ipairs(s.voices)do if v.active and (key==nil or v.key==key)then stopVoice(v);count=count+1 end end
 return true,nil,{stopped=count}
end
function Play(key,position)
 if not s.ready then return false,"audio-not-initialized"end
 if key=="cannon_cancel"then return Stop("cannon_charge")end
 local rawKey=key;key=aliases[key]or key;local def=defs[key]
 if key=="cannon_fire"then gameAudio("Cancel","cannon_charge")end
 if def and gameAudio("Sound",soundKeys[rawKey]or soundKeys[key]or key,position)then
  s.played=s.played+1;s.counts[key]=(s.counts[key]or 0)+1;s.lastKey=key;s.lastReason=""
  return true,nil,{key=key}
 end
 if not def then return blocked("unknown-audio-key")end
 if s.time<(s.nextAllowed[key]or -1)then return blocked("audio-throttled")end
 local clip,volume,range=settings(key)
 volume=finite(volume)and clamp(volume,0,1)or 0;range=finite(range)and range or 0
 if clip==nil then return blocked("audio-clip-not-ready:"..key)end
 if volume<=0 or range<=0 then return blocked("audio-muted:"..key)end
 if key=="cannon_fire"then Stop("cannon_charge")end
 if key=="cannon_charge"then for _,v in ipairs(s.voices)do if busy(v)and v.key==key then return blocked("charge-already-playing")end end end
 local ok,p=pcall(function()
  local at=position or s.anchor.position
  if not finite(at.x)or not finite(at.y)or not finite(at.z)then error("non-finite-audio-position")end
  return V3(at.x,at.y,at.z)
 end)
 if not ok then return blocked("invalid-audio-position")end
 local voice
 for _,v in ipairs(s.voices)do if not busy(v)then voice=v;break end end
 if not voice then
  local oldest
  for _,v in ipairs(s.voices)do
   if defs[v.key].priority<def.priority and (not oldest or defs[v.key].priority<defs[oldest.key].priority
    or defs[v.key].priority==defs[oldest.key].priority and v.started<oldest.started)then oldest=v end
  end
  if not oldest then return blocked("audio-four-voice-limit")end
  voice=oldest;stopVoice(voice);s.stolen=s.stolen+1
 end
 voice.source:Stop();voice.key=key;voice.clip=clip;voice.position=p;voice.active=true;voice.started=s.time
 local lengthOk,length=pcall(function()return clip.length end);length=lengthOk and finite(length)and length>0 and length or .20
 voice.source.pitch=rawKey=="blade_return"and 1.045 or 1
 voice.untilTime=s.time+length/voice.source.pitch
 apply(voice)
 local played,why=pcall(function()voice.source:PlayOneShot(clip)end)
 if not played then stopVoice(voice);s.error=tostring(why);return blocked("audio-native-play-failed")end
 s.nextAllowed[key]=s.time+def.cooldown;s.played=s.played+1;s.counts[key]=(s.counts[key]or 0)+1;s.lastKey=key;s.lastReason=""
 return true,nil,{key=key,voice=voice.index}
end
function Tick(dt)
 if not s.ready then return end
 if finite(dt)and dt>=0 then s.time=s.time+dt end
 for _,v in ipairs(s.voices)do
  if v.active then
   if apply(v)and not busy(v)then stopVoice(v)end
  end
 end
end
function GetState()
 local activeVoices,configured,counts={}, {}, {}
 for _,key in ipairs(order)do local clip=settings(key);configured[key]=clip~=nil;counts[key]=s.counts[key]or 0 end
 for _,v in ipairs(s.voices)do if v.active then activeVoices[#activeVoices+1]={voice=v.index,key=v.key,isPlaying=v.source.isPlaying,
  volume=v.source.volume,maxDistance=v.source.maxDistance,remaining=math.max(0,v.untilTime-s.time)}end end
 return {ready=s.ready,time=s.time,voiceLimit=4,voiceCount=#s.voices,activeCount=#activeVoices,voices=activeVoices,
  played=s.played,dropped=s.dropped,stolen=s.stolen,counts=counts,configured=configured,lastKey=s.lastKey,lastReason=s.lastReason,error=s.error}
end
function OnDisable()Stop(nil)end
function OnDestroy()
 Stop(nil)
 if s.root then U.Object.Destroy(s.root)end
 s.root=nil;s.anchor=nil;s.voices={};s.ready=false
end
