---@id d3929955-5ff7-4385-9fdc-3728d0ca84d2
---@sourceScriptId 15b9ec01-2b41-4472-a443-653b806e41ad
---@referenceName campus-stage-three.lua
---@displayName 丽娃河水怪大作战
---@start
---@var SaveSlot:string="campaign-v4"
---@name 存档槽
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
local V=U.Vector3
local Scope=require("official.core.runtime_scope")
local scope,scopeError=Scope.from(self)
local s={ready=false,started=false,phase="WAIT_BRIDGE",time=0,age=0,error="",shots={},hazards={},heals={},stars={},collected={},lines={},dialogues={},fragmentCollected=false,fragmentAwards=0,score=0,retries=0}
local cfg={waterY=78.92,floorY=79.12,polygon={{111,139},{147,139},{141,157},{110,157}},
 entranceWater={{140,154.5},{144.25,154.5},{144.25,157.5},{140,157.5}},
 bridge=V(134.94,79.662,122.75),splash=V(130,79.142,141.5),entry=V(145.7,79.622,156),recovery=V(148,79.622,155),returnFrom=V(138.3,79.142,154.9),
 boss=V(128.8,78.7,149.55),exitFrom=V(115,79.142,152),exitTo=V(110,79.622,168.8),
 route={V(134.94,79.662,122.75)}}
cfg.retryWater=V(136,cfg.floorY+.022,154.55)
local ids={"pistol","dynamite","boomerang","cannon"}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function plain(v)return {x=v.x,y=v.y,z=v.z}end
local function point(v)return V(v.x,v.y,v.z)end
local function dist(a,b)local d=a-b;d.y=0;return d.magnitude end
local function heading(v)return U.Mathf.Atan2(v.x,v.z)*U.Mathf.Rad2Deg end
local function dir(a,b)local d=b-a;d.y=0;return d.magnitude>.001 and d.normalized or V.forward end
local function change(p)s.phase=p;s.age=0;gameAudio("Phase","three",p,s.actor and s.actor.position);s.history=s.history or {};s.history[#s.history+1]={phase=p,time=s.time}end
local function notice(t,d)s.notice=t;s.noticeUntil=s.time+(d or 2)end
local function queue(t,who)s.dialogues[#s.dialogues+1]={text=t,who=who}end
local function inside(p,margin)
 local side=nil
 for i,a in ipairs(cfg.polygon)do local b=cfg.polygon[i%#cfg.polygon+1];local x,z=b[1]-a[1],b[2]-a[2];local c=x*(p.z-a[2])-z*(p.x-a[1])
  if math.abs(c)/math.sqrt(x*x+z*z)<(margin or 0)then return false end
  local q=c>0;if side~=nil and side~=q then return false end;side=q
 end;return true
end
local function clearObjects()
 for _,q in pairs(s.shots)do s.world.Remove(q.model);s.world.Remove(q.trail)end;s.shots={}
 for _,q in pairs(s.hazards)do if q.visual then s.world.Remove(q.visual)end;if q.bubbles then for _,b in ipairs(q.bubbles)do s.world.Remove(b.model)end end end;s.hazards={}
 for _,q in pairs(s.heals)do s.world.Remove(q.model);s.world.Remove(q.ring)end;s.heals={}
 if s.shield then s.world.Remove(s.shield);s.shield=nil end
end
local function save(confirmedMessage)
 if not s.save or not s.saveReady then return end
 local got={};for id in pairs(s.collected)do got[#got+1]=id end
 s.save.Save({schema=1,entryScore=s.entryScore,wallet=s.core.Serialize(),collectedStars=got,
  thirdFragment=s.fragmentCollected,bossDefeated=s.persistedWin==true or s.core.GetState().won,complete=s.complete==true,followup=s.followupProgress},function(ok,reason)
   if ok then if confirmedMessage then notice(confirmedMessage,1.8)end
   else s.persistenceError=tostring(reason);notice("本局进度仍保留，云存档尚未确认。",4)end
  end)
end
local function createAssets()
 local world=s.world
 world.WaterFloor(cfg.polygon,cfg.floorY)
 world.WaterFloor(cfg.entranceWater,cfg.floorY)
 s.board=world.Model("platform","丽娃河 · 金蓝星图浮板",V(0,-100,0),2.85,{flat=.15});world.SetVisible(s.board,false)
 s.bounce=world.Model("bounce","丽娃河 · 星光飞跃装置",cfg.exitFrom-V(0,.08,0),3.9,{flat=.16});world.SetVisible(s.bounce,false)
 s.boss=world.Model("boss","丽娃星鳞兽 · 真实蒙皮模型",cfg.boss,5.6);world.SetVisible(s.boss,false)
 s.river_spirit=world.Model("river_spirit","汀穗 · 丽娃河星光精灵",cfg.boss,1.65);world.SetVisible(s.river_spirit,false)
 s.weaponModels={}
 for _,id in ipairs(ids)do s.weaponModels[id]=world.Model(id,"花狮娘装备 · "..id,V(0,-100,0),id=="cannon"and .54 or id=="boomerang"and .44 or .39);world.SetVisible(s.weaponModels[id],false)end
 s.shard=world.Model("fragment","第三块正式星图核心",cfg.boss+V(0,2,0),.95);world.SetVisible(s.shard,false)
 s.bubble=world.Model("orb","第三碎片 · 星光泡泡",cfg.boss+V(0,2,0),1.40);world.SetVisible(s.bubble,false)
 s.exitRing=world.Ring("星光浮板 · 主动上岸引导",cfg.exitFrom+V(0,.02,0),2.0);s.exitRing.object:SetActive(false)
 s.nav={};for i,p in ipairs(cfg.route)do local q=world.Ring("河岸入水指引 "..i,p-V(0,.015,0),i==#cfg.route and 1.0 or .55,U.Color(.2,.75,1,.7));q.object:SetActive(false);s.nav[i]=q end
end
function StartFromBridge(options)
 if s.started then return true end
 if s.building or s.initializationFailed then return false,s.error~=""and s.error or "stage-three-initialization-interrupted"end
 if not scope then return false,tostring(scopeError)end
 s.core=scope:GetScript("campus-star-combat-core.lua");s.world=scope:GetScript("campus-stage-three-world.lua");s.ui=scope:GetScript("campus-stage-three-ui.lua");s.save=scope:GetScript("campus-stage-three-save.lua")
 s.skin=scope:GetScript("campus-starlight-polish.lua")
 if not s.core or not s.world or not s.ui then return false,"stage-three-modules-not-ready"end
 s.actor=options.actor;s.actions=options.actions;s.guide=options.guide;s.host=options.host;s.first=options.first;s.second=options.second
 if not s.guide or not s.first then return false,"stage-three-player-context-missing"end
 s.building=true
 local ok,why=s.world.Initialize(self.transform,s.first.GetTraversalResources(),cfg);if not ok then s.building=false;s.error=why;return false,why end
 s.entryScore=s.first.GetSharedScore();s.core.Initialize({historicalTotal=s.entryScore,initialBalance=s.entryScore})
 local created,createError=pcall(createAssets)
 if not created then s.building=false;s.initializationFailed=true;s.error=tostring(createError);return false,s.error end
 ok,why=s.ui.Initialize({purchase=PurchaseWeapon,equip=EquipWeapon,leaveShop=LeaveShop,openShop=OpenShop,retry=RetryBattle,skipIntro=SkipIntro,jump=RequestJump,attack=SetAttackHeld})
 if not ok then s.building=false;s.initializationFailed=true;s.error=why;return false,why end
 local previewOK,textures=pcall(s.world.CreatePreviews)
 if previewOK then s.ui.SetWeaponPreviews(textures)else s.previewError=tostring(textures)end
 s.audio=scope:GetScript("campus-stage-three-audio.lua");if s.audio then local audioOK,audioReason=pcall(s.audio.Initialize,s.world.GetRoot());if not audioOK then s.audioError=tostring(audioReason)end end
 s.building=false;s.ready=true;s.started=true;s.error="";s.routeIndex=1;s.healOrder={};s.initialJumps=s.actions.GetState().jumps;s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Surprise")
 if s.second then s.second.SetFollowupActive(true)end
 change("INTRO");queue("不好啦！丽娃河里有水怪！","student");queue("水怪？！丽娃河里怎么会有水怪？！");queue("哼！我倒要看看是什么东西！")
 if s.save then
  s.loadingSave=true;s.saveReady=false
  local initialized,initReason=s.save.Initialize(SaveSlot or "campaign-v4")
  if not initialized then
   s.loadingSave=false;s.persistenceError=initReason or s.save.GetState().error
   notice("云存档暂未连接，本局进度不会覆盖旧档。",6)
   return true
  end
  s.save.Load(function(got,record,reason)
   s.loadingSave=false;s.saveReady=got==true
   if not got then s.persistenceError=tostring(reason);notice("云存档暂未连接，本局进度不会覆盖旧档。",6);return end
   if record==nil then return end
   if type(record)~="table"or type(record.wallet)~="table"then s.saveReady=false;s.persistenceError="invalid_saved_record";return end
   if s.phase=="INTRO"or s.phase=="SHOP"then
    if record.entryScore==s.entryScore then
     local restored,restoreReason=s.core.Restore(record.wallet)
     if restored then
      for _,id in ipairs(record.collectedStars or {})do if type(id)=="string"and string.match(id,"^stage3/exit/[1-6]$")and not s.collected[id]then s.collected[id]=true;s.first.AwardSharedStar(id);s.score=s.score+1 end end
      s.persistedWin=record.bossDefeated==true;s.fragmentCollected=s.persistedWin and record.thirdFragment==true;s.fragmentAwards=s.fragmentCollected and 1 or 0
     else s.saveReady=false;s.persistenceError=tostring(restoreReason)end
    else
     local restored,restoreReason=s.core.Restore(record.wallet)
     if restored then s.core.SyncHistoricalTotal(math.max(s.entryScore,s.core.GetState().historicalTotal))else s.saveReady=false;s.persistenceError=tostring(restoreReason)end
    end
    if s.saveReady and record.entryScore==s.entryScore and type(record.followup)=="table"then
     s.followupProgress=record.followup;s.followupAwarded={}
     for _,id in ipairs(record.followup.collected or {})do
      if type(id)=="string"and string.match(id,"^stage4/")and not s.followupAwarded[id]then s.followupAwarded[id]=true;s.first.AwardSharedStar(id)end
     end
    end
    s.historicalBase=math.max(0,s.core.GetState().historicalTotal-s.first.GetSharedScore())
   end
  end)
 end
 return true
end
function HasStarted()return s.started end
function PurchaseWeapon(id)
 if s.phase~="SHOP"or s.loadingSave then return false,"shop-not-ready"end
 local ok,why=s.core.Purchase(id);notice(ok and (why=="already_owned"and "已解锁，无需重复购买"or s.saveReady and "武器已解锁，正在保存…"or "武器本局已解锁，存档暂未连接")or why=="insufficient_starlight"and "可用星光不足"or "当前无法购买",2)
 if ok then s.core.Equip(id);if why~="already_owned"then gameAudio("Sound","buy")end;save("武器解锁已保存")
 elseif why=="insufficient_starlight"then gameAudio("Sound","poor")end;return ok,why
end
function EquipWeapon(id)local ok,why=s.core.Equip(id);if ok then save()end;return ok,why end
function OpenShop()
 if not s.started or not(s.phase=="FAILED"or s.phase=="ROUTE")then return false end
 if s.actions.GetState().grounded~=true then return false end
 if s.skin and not s.bankRetry then s.skin.CompleteActionCue("bridge_dive");s.diveRetries=(s.diveRetries or 0)+1 end
 s.shopReturn=s.phase;s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Idle");change("SHOP");s.world.SetPreviews(true);return true
end
local function bankReady()
 s.bankRetry=true
 s.actions.BeginTraversal("cinematic")
 s.actions.SetTraversalSurface(false)
 s.actions.SetTraversalPose("Idle")
 s.actions.SetTraversalMotion(0,0,heading(dir(cfg.recovery,cfg.retryWater)))
 s.bridgeJump=nil
end

function LeaveShop()
 if s.phase~="SHOP" or s.loadingSave then return false end
 s.world.SetPreviews(false)
 if s.shopReturn=="FAILED" or s.bankRetry then
  bankReady()
 else
  s.actions.BeginTraversal("cinematic")
  s.actions.SetTraversalPose("Idle")
 end
 s.shopReturn=nil
 change("ROUTE")
 save()
 return true
end

function RetryBattle()
 if s.phase~="FAILED" then return false end
 s.retries=s.retries+1
 s.core.ResetRun()
 bankReady()
 change("ROUTE")
 s.bridgeJump=s.time+.67
 return true
end

function SkipIntro()
 if s.phase=="INTRO" then s.dialogues={};s.introSkipped=true;s.age=8;return true end
 if s.phase=="FAILED" then return RetryBattle() end
 return false
end

function SetAttackHeld(held)s.attackHeld=held==true end

function RequestJump(high)
 if s.phase=="FAILED" then return RetryBattle() end
 if s.phase=="ROUTE" then s.bridgeJump=s.time+.67;return true end
 if s.phase=="EXIT_READY" then s.exitJump=true;return true end
 if s.phase=="BATTLE" or s.phase=="FRAGMENT" then return s.actions.RequestJump(high==true) end
 return false
end

local function beginBattle()
 if not s.persistedWin then s.core.StartBattle()end;s.world.SetWaterFloor(true);s.actions.BeginTraversal("runner");s.actions.SetTraversalSurface(true)
 s.world.SetVisible(s.board,true);s.world.SetVisible(s.boss,true);s.bossPosition=cfg.boss;s.attackHeld=false;s.initialBattleY=cfg.floorY
 s.boardBorn=s.time
 s.splashRings={};for i=1,2 do s.splashRings[i]=s.world.Ring("入水飞溅星纹",s.actor.position,.8+i*.27,U.Color(.55,.90,1,.8))end
 s.splashAt=V(s.actor.position.x,cfg.floorY+.03,s.actor.position.z)
 change(s.persistedWin and "PURIFY"or "BATTLE");queue("看招！我来啦！");queue("哇！这星光浮板还挺好用！");s.world.Pulse(s.actor.position,.75)
end

local function startDive(position)
 local to=s.bankRetry and cfg.retryWater or cfg.splash
 local vy=s.bankRetry and 9.5 or 11.3
 local duration=(vy+math.sqrt(vy*vy+44*(position.y-to.y)))/22
 local velocity=(to-position)/duration
 if not s.actions.LaunchTraversal(velocity.x,vy,velocity.z) then return end
 if not s.bankRetry and s.skin then s.skin.CompleteActionCue("bridge_dive") end
 s.bridgeJump=nil
 s.bridgeFrom=position
 s.dive={from=position,to=to,duration=duration,bank=s.bankRetry==true}
 s.world.SetWaterFloor(true)
 change("BRIDGE_DIVE")
 s.world.Pulse(position,.48)
end

local function guideDive(position,grounded)
 local ring=s.nav[1]
 local at=s.bankRetry and cfg.recovery or V(position.x,cfg.bridge.y,position.z)
 ring.transform.position=at+V(0,.025,0)
 local tint=s.bankRetry and U.Color(1,.74,.30,.88) or U.Color(.2,.75,1,.7)
 ring.line.startColor=tint
 ring.line.endColor=tint
 ring.object:SetActive(true)
 if s.skin and grounded and not s.bankRetry then s.skin.OfferActionCue("bridge_dive",s.diveRetries or 0) end
 if U.Input.GetKeyDown(U.KeyCode.Space) then s.bridgeJump=s.time+.67 end
 if grounded and s.bridgeJump and s.bridgeJump>=s.time then startDive(position) end
end

local function tickDive(position,st)
 local d=s.dive
 local delta=d.to-position
 delta.y=0
 local velocity=delta/math.max(.075,d.duration-s.age)
 if velocity.magnitude>20 then velocity=velocity.normalized*20 end
 s.actions.SetTraversalMotion(velocity.x,velocity.z,heading(dir(d.from,d.to)))
 if s.age>.36 and st.verticalSpeed<=0 and inside(position,0) and position.y<cfg.floorY+.42 then
  s.bridgeLanding=plain(position)
  if d.bank then s.retryWaterContact=plain(position) end
  s.dive=nil
  beginBattle()
 elseif s.age>d.duration+1.4 then
  s.actions.EndTraversal()
  s.actions.WarpTo((d.bank and cfg.recovery or cfg.bridge)+V(0,.05,0))
  s.world.SetWaterFloor(false)
  s.dive=nil
  s.diveRetries=(s.diveRetries or 0)+1
  if d.bank then bankReady() else s.actions.BeginTraversal("cinematic") end
  change("ROUTE")
  notice("已回到起跳标记，可以再次按大跳。",2.8)
 end
end

-- Two short phrases follow the actual take-off arc, including launches from the edge of the board.
local exitRewards={{.13,-.10},{.20,-.16},{.27,-.20},{.62,.14},{.69,.18},{.76,.22}}
local function seedExitStars(flight,vy)
 for i,reward in ipairs(exitRewards)do
  local t=reward[1];local age=flight.duration*t
  local p=V.Lerp(flight.from,flight.to,t)+flight.right*reward[2]
  p.y=flight.from.y+vy*age-11*age*age+.85
  local q=s.stars[i]
  if not q then
   local kind=({"coin","crystal","orb"})[(i-1)%3+1]
   q={id="stage3/exit/"..i,model=s.world.Model(kind,"飞跃上岸普通星光 "..i,p,.52)}
   s.stars[i]=q
  end
  q.p=p;q.model.transform.position=p;s.world.SetVisible(q.model,not s.collected[q.id])
 end
end
local function fly(to,vy,kind)
 local p=s.actor.position;local duration=(vy+math.sqrt(vy*vy+44*(p.y-to.y)))/22
 local v=(to-p)/duration;local ok,why=s.actions.LaunchTraversal(v.x,vy,v.z)
 if not ok then return false,why end
 s.flight={from=p,to=to,duration=duration,age=0,kind=kind,right=V(dir(p,to).z,0,-dir(p,to).x)}
 if kind=="exit"then seedExitStars(s.flight,vy)end
 s.world.Pulse(p,.9);return true
end
local function beginReturn()
 clearObjects();s.actions.BeginTraversal("runner");s.actions.SetTraversalSurface(true);change("RETURN_TO_BANK");s.returnPhase="water";notice("星光浮板正在将你送回附近河岸，已购武器和余额保留",4)
end
local function spawnShot(e)
 local p=e.origin and point(e.origin)or s.actor.position+V(0,1,0);local target=e.aim and point(e.aim)or s.bossPosition+V(0,2.1,0)
 local key=e.weaponId=="dynamite"and "dynamite"or e.weaponId=="boomerang"and "boomerang"or "orb"
 local model=s.world.Model(key,"玩家星光攻击 · "..e.attackId,p,e.weaponId=="cannon"and .70 or e.weaponId=="pistol"and .30 or .65)
 local delta=target-p;local velocity=delta.sqrMagnitude>.001 and delta.normalized*e.speed or V.forward*e.speed
 local trail=s.world.Beam("武器星光流迹",p,p+V(0,0,.02),e.weaponId=="cannon"and .18 or .06,U.Color(.45,.85,1,.72))
 s.shots[e.attackId]={id=e.attackId,model=model,trail=trail,p=p,origin=p,target=target,v=velocity,age=0,data=e,returning=false}
end
local function bossHit(shot,leg)
 local ok=s.core.DamageBoss(shot.id,leg and {leg=leg}or nil)
 if ok then
  local strength=shot.data.weaponId=="pistol"and .30 or shot.data.weaponId=="cannon"and .75 or .49
  s.world.FlashBossHit(s.boss,s.time,strength)
  s.world.Pulse(s.bossPosition+V(0,2.1,0),strength)
  if not (shot.data.weaponId=="cannon"and gameAudio("Sound","heavy_hit",s.bossPosition))and s.audio then s.audio.Play("hit",s.bossPosition)end
 end
 return ok
end
local function events(list)
 for _,e in ipairs(list)do
  if e.type=="player_attack"then spawnShot(e);if s.audio then s.audio.Play(e.weaponId=="cannon"and "cannon_fire"or e.weaponId=="dynamite"and "bomb"or e.weaponId=="boomerang"and "blade"or "pistol",s.actor.position)end
  elseif e.type=="charge_started"then if s.audio then s.audio.Play("cannon_charge",s.actor.position)end
  elseif e.type=="charge_cancelled"then if s.audio then s.audio.Stop("cannon_charge")end
  elseif e.type=="player_attack_explode"then local q=s.shots[e.attackId];if q then gameAudio("Sound","bomb_burst",q.p); s.world.Pulse(q.p,1.1);if(q.p-(s.bossPosition+V(0,1.8,0))).magnitude<e.radius+2.2 then bossHit(q)end;s.world.Remove(q.model);s.world.Remove(q.trail);s.shots[e.attackId]=nil end
  elseif e.type=="player_attack_expired"then local q=s.shots[e.attackId];if q then s.world.Remove(q.model);s.world.Remove(q.trail);s.shots[e.attackId]=nil end
  elseif e.type=="boomerang_return"then local q=s.shots[e.attackId];if q then q.returning=true;gameAudio("Sound","blade_return",q.p)end
  elseif e.type=="boss_telegraph"then
   gameAudio("Sound","tell_"..e.kind,s.bossPosition);if e.kind=="dive"then gameAudio("Sound","dive",s.bossPosition)end
   local p=e.target and point(e.target)or s.actor.position;p.y=cfg.floorY+.03
   if e.kind=="dive"then p=V(clamp(p.x,117,138),p.y,clamp(p.z,142.3,153.1))end
   local h={id=e.attackId,kind=e.kind,target=p,age=0,warning=e.warningSeconds,active=false,data=e}
   h.visual=s.world.Ring("丽娃星鳞兽 · 提前危险范围",e.kind=="dive"and p or s.bossPosition+V(0,.48,0),e.kind=="dive"and 2.45 or 3.0,U.Color(1,.40,.20,.85));s.hazards[e.attackId]=h
   notice(e.kind=="bubbles"and "水泡连弹即将到来 · 左右移动"or e.kind=="wave"and "巨浪蓄势 · 准备跳跃"or e.kind=="dive"and "水下发光区域即将冲出 · 离开标记"or "星鳞护盾 · 留意核心暴露",1.7)
  elseif e.type=="boss_attack"then local q=s.hazards[e.attackId];if q then q.active=true;q.age=0;q.data=e;q.origin=s.bossPosition+V(0,1.0,0)
    if e.kind=="wave"then gameAudio("Sound","wave",q.origin)elseif e.kind=="dive"then gameAudio("Sound","breach",q.target)end
    if e.kind=="bubbles"then q.bubbles={};for i=1,e.burstCount or 3 do local angle=(i-2)*.20;local d=dir(q.origin,q.target);d=U.Quaternion.Euler(0,angle*30,0)*d;local p=q.origin+V(0,.10,0);q.bubbles[i]={p=p,v=d*(e.speed or 8.2),delay=(i-1)*(e.burstSpacing or .28),model=s.world.Model("orb","水泡连弹 · 星光水泡",p,.72)}end end
   end
  elseif e.type=="boss_attack_ended"or e.type=="boss_attack_cancelled"then local q=s.hazards[e.attackId];if q then if q.bubbles then for _,b in ipairs(q.bubbles)do s.world.Remove(b.model)end end;s.world.Remove(q.visual);s.hazards[e.attackId]=nil end
  elseif e.type=="boss_shield"then gameAudio("Sound",e.active and "shield"or "shield_break",s.bossPosition);if e.active then s.shield=s.world.Ring("星鳞护盾",s.bossPosition+V(0,2.0,0),3.0,U.Color(.28,.75,1,.9));s.shield.transform.rotation=U.Quaternion.Euler(90,0,0)elseif s.shield then s.world.Remove(s.shield);s.shield=nil end
  elseif e.type=="boss_core_exposed"then s.world.Pulse(s.bossPosition+V(0,2.4,0),.55);notice("星图核心暴露！集中星光攻击",2)
  elseif e.type=="boss_phase_changed"then gameAudio("BossLevel",e.to,s.bossPosition);if e.to==2 then queue("等等！怎么越打越凶了？！");queue("哼！我才不会认输！")end
  elseif e.type=="heal_spawn"then
   local index=#s.healOrder+1;s.healOrder[index]=e.id
   local positions={V(121.8,cfg.floorY+.72,149.5),V(137.5,cfg.floorY+.72,151),V(124.9,cfg.floorY+.72,153.2)};local p=positions[(index-1)%3+1]
   s.heals[e.id]={p=p,model=s.world.Model("crystal","治愈星 · 恢复一格生命",p,.90),ring=s.world.Ring("治愈星 · 青绿环",p-V(0,.76,0),.80,U.Color(.27,1,.64,.8))}
  elseif e.type=="heal_pickup"then local q=s.heals[e.id];if q then s.world.Remove(q.model);s.world.Remove(q.ring);s.heals[e.id]=nil;if s.audio then s.audio.Play("heal",s.actor.position)end end
  elseif e.type=="player_hit"then s.world.Pulse(s.actor.position-V(0,.035,0),.24);if s.audio then s.audio.Play("hit",s.actor.position)end;notice("受到水流冲击 · 暂时无敌，继续移动",1.3)
  elseif e.type=="player_defeated"then beginReturn()
  elseif e.type=="boss_defeated"then clearObjects();s.persistedWin=true;if s.audio then s.audio.Play("purify",s.actor.position)end;s.attackHeld=false;s.actions.BeginTraversal("runner");s.actions.SetTraversalSurface(true);change("PURIFY");save()
  elseif e.type=="purchase"or e.type=="economy_changed"then s.saveDirty=true
  end
 end
end
local function shotTick(dt)
 local target=s.bossPosition+V(0,2.15,0)
 for id,q in pairs(s.shots)do
  q.age=q.age+dt;local before=q.p
  if q.data.weaponId=="dynamite"and not q.soundedFuse and q.age>=math.max(.05,(q.data.fuse or 1.15)-.55)then q.soundedFuse=true;gameAudio("Sound","bomb_arm",q.p)end
  if q.data.kind=="bomb"then local k=clamp(q.age/(q.data.fuse or 1.25),0,1);q.p=V.Lerp(q.origin,q.target,k)+V(0,3.2*math.sin(k*math.pi),0)
  else if q.returning then q.v=(s.actor.position+V(0,1,0)-q.p).normalized*q.data.speed end;q.p=q.p+q.v*dt end
  q.model.transform.position=q.p;q.model.transform.rotation=U.Quaternion.Euler(0,q.age*(q.data.kind=="boomerang"and 650 or 90),0)
  if q.trail then q.trail.line:SetPosition(0,q.p);q.trail.line:SetPosition(1,V.Lerp(before,q.p,.1))end
  if q.data.kind~="bomb"then
   local d=q.p-before;local t=clamp(V.Dot(target-before,d)/math.max(.0001,d.sqrMagnitude),0,1)
   if(V.Lerp(before,q.p,t)-target).magnitude<2.25+(q.data.radius or .2)then
    if q.data.kind=="boomerang"then bossHit(q,q.returning and "return"or "outbound")
    elseif bossHit(q)then s.world.Remove(q.model);s.world.Remove(q.trail);s.shots[id]=nil end
   end
  end
 end
end
local function hazardTick(dt)
 local p=s.actor.position
 for _,q in pairs(s.hazards)do q.age=q.age+dt
  if not q.active then q.visual.transform.localScale=V.one*(.85+.15*math.sin(q.age*8)^2)
  elseif q.kind=="bubbles"then for _,b in ipairs(q.bubbles or {})do if q.age>b.delay then if not b.sounded then b.sounded=true;gameAudio("Sound","bubble",b.p)end;b.p=b.p+b.v*dt;b.model.transform.position=b.p;if (p+V(0,.8,0)-b.p).magnitude<1.05 then s.core.ApplyPlayerHit(q.id)end end end
  elseif q.kind=="wave"then local radius=.9+q.age*(q.data.speed or 6);q.visual.transform.position=V(q.origin.x,cfg.floorY+.03,q.origin.z);q.visual.transform.localScale=V.one*(radius/q.visual.radius)
   if math.abs(dist(p,q.origin)-radius)<.85 and p.y-cfg.floorY<(q.data.jumpClearance or .42)then s.core.ApplyPlayerHit(q.id)end
  elseif q.kind=="dive"then if dist(p,q.target)<(q.data.radius or 2.45)+.40 then s.core.ApplyPlayerHit(q.id)end end
 end
 for id,q in pairs(s.heals)do q.model.transform.rotation=U.Quaternion.Euler(0,s.time*32,0);if(p+V(0,.9,0)-q.p).magnitude<1.0 then s.core.PickupHeal(id)end end
end
local function waterMove(input)
 local camera=s.camera or CS.DouyinCameraService.GetCamera()
 local facing=camera and camera.transform.forward or V.forward
 local forward=V(facing.x,0,facing.z)
 if forward.sqrMagnitude<.001 then forward=V.forward else forward=forward.normalized end
 local right=V(forward.z,0,-forward.x)
 local v=(forward*input.forward+right*input.x);if v.magnitude>1 then v=v.normalized end;v=v*6.8
 local p=s.actor.position
 -- Soft river current anticipates each boundary; no vertical or invisible wall.
 if s.phase=="BATTLE" and s.bossPosition.y>cfg.waterY-.85 then
  local away=p-s.bossPosition;away.y=0
  local d=away.magnitude
  if d<3.6 then
   local outward=d>.06 and away/d or -forward
   local inward=math.min(0,V.Dot(v,outward))
   v=v-outward*inward+outward*clamp((2.95-d)*4.1,0,3.4)
  end
 end
 local future=p+v*.35
 if not inside(future,1.2)then local toward=dir(p,V(128.8,cfg.floorY,148.4));v=v*.28+toward*4.2;notice("星光水流正在引导你回到安全水域",.6)end
 s.actions.SetTraversalMotion(v.x,v.z,heading(dir(p,s.bossPosition)))
end
local function cameraTick(dt)
 local base=CS.DouyinCameraService.GetCamera();if not base then return end
 if s.phase=="COMPLETE"then
  if s.camera then
   local k=1-math.exp(-dt*8);s.camera.transform.position=V.Lerp(s.camera.transform.position,base.transform.position,k);s.camera.transform.rotation=U.Quaternion.Slerp(s.camera.transform.rotation,base.transform.rotation,k);s.camera.fieldOfView=s.camera.fieldOfView+(base.fieldOfView-s.camera.fieldOfView)*k
   if s.age>=1.1 then U.Object.Destroy(s.camera.gameObject);s.camera=nil;s.host.SetCamera(nil)else s.host.SetCamera(s.camera)end
  end;return
 end
 if not s.camera then local go=U.GameObject("丽娃河 · 战斗与校园跟随镜头");go.transform:SetParent(s.world.GetRoot(),true);s.camera=go:AddComponent(typeof(U.Camera));s.camera:CopyFrom(base);s.camera.depth=base.depth+9;s.camera.transform.position=base.transform.position;s.camera.transform.rotation=base.transform.rotation
  if math.floor(s.camera.cullingMask/536870912)%2==1 then s.camera.cullingMask=s.camera.cullingMask-536870912 end
 end
 local p=s.actor.position;local target,look,fov
 if s.phase=="SHOP"or s.phase=="INTRO"then target=p-V(0,0,7)+V(0,4,0);look=p+V(0,1.1,0);fov=61
 elseif s.phase=="BRIDGE_DIVE" or s.phase=="ROUTE" or s.phase=="FAILED" then
  local f=s.dive and dir(s.dive.from,s.dive.to) or s.bankRetry and dir(cfg.recovery,cfg.retryWater) or dir(cfg.bridge,cfg.splash)
  target=p-f*6+V(0,3.4,0);look=p+f*2.5+V(0,.94,0);fov=61

 elseif s.phase=="RIVER_SPIRIT"or s.phase=="FRAGMENT"or s.phase=="FAREWELL"and s.age<3.15 then
  local close=s.embrace or 0;local talk=s.phase=="RIVER_SPIRIT" and clamp(s.age/1.8,0,1)or 1
  local view=s.pairView
  if not view then
   local f=dir(p,s.river_spiritPosition);view=V(f.z,.18,-f.x)
   if V.Dot(view,s.camera.transform.position-p)<0 then view=V(-view.x,.18,-view.z)end
   s.pairView=view.normalized
  end
  fov=48-4*talk-3*close
  local distance
  target,look,distance=s.world.FramePair(s.guide.t,s.river_spirit,s.pairView,s.camera.aspect,fov,.51+.07*talk+.16*close)
  if not target then look=(p+s.river_spiritPosition)*.5+V(0,.82,0);target=look+s.pairView*4.8 end
  if distance then s.pairStats=s.pairStats or {};s.pairStats.distance=distance
   if close>.96 then s.pairStats.hugDistance=distance elseif s.phase=="RIVER_SPIRIT" and s.age<1 then s.pairStats.mediumDistance=distance end end
 elseif s.phase=="EXIT_FLIGHT"then target=p-dir(s.flight.from,s.flight.to)*7+V(0,4,0);look=V.Lerp(p+V(0,1,0),cfg.exitTo,.30);fov=66
 else
  local d=(s.bossPosition or cfg.boss)-p;d.y=0
  local angle=d.sqrMagnitude>2.9 and heading(d) or s.battleYaw or heading(s.guide.t.forward)
  local from=s.battleYaw or heading(s.camera.transform.forward)
  s.battleYaw=from+clamp(U.Mathf.DeltaAngle(from,angle)*dt*3.2,-106*dt,106*dt)
  local f=U.Quaternion.Euler(0,s.battleYaw,0)*V.forward
  local right=V(f.z,0,-f.x)
  target=p-f*4.54+right*.98+V(0,2.53,0)
  look=p+f*1.85+V(0,1.02,0)
  fov=55
 end
 local k=1-math.exp(-dt*5.5);s.camera.transform.position=s.actions.ResolveFollowCamera(p+V(0,.95,0),s.camera.transform.position,target,k);s.camera.transform.rotation=U.Quaternion.Slerp(s.camera.transform.rotation,U.Quaternion.LookRotation(look-s.camera.transform.position,V.up),k);s.camera.fieldOfView=s.camera.fieldOfView+(fov-s.camera.fieldOfView)*k;s.actions.KeepFollowSubject(s.camera,p+V(0,.86,0));s.host.SetCamera(s.camera)
end
local function updateUI()
 local c=s.core.GetState();local goals={INTRO="丽虹桥附近传来水怪消息…",SHOP="使用探索所得星光解锁装备，免费水弹枪也能通关。",ROUTE=s.bankRetry and "在河岸金色圆环，点大跳再次入水。"or "从丽虹桥跃入河中。",BRIDGE_DIVE="跃向丽娃河 · 星光浮板将在水面展开",BATTLE="净化丽娃星鳞兽。",RETURN_TO_BANK="浮板正在送你回到附近河岸，武器、余额与成绩保留。",FAILED="已回到河岸。点「再跳一次」或按大跳，也可以打开商店。",PURIFY="丽娃星鳞兽正在被星图能量净化。",RIVER_SPIRIT="等等，水怪竟然变成了汀穗？！",FRAGMENT="触碰第三块星图碎片。",FAREWELL="向汀穗告别，准备星光飞跃上岸。",EXIT_READY="前往水面金蓝弹跳纹章，按 Space 主动飞跃上岸。",EXIT_FLIGHT="沿星光轨迹上岸，A / D 可以微调。",COMPLETE="丽娃河恢复平静，可以在岸边自由活动。"}
 local mobile=U.Application.isMobilePlatform
 local grounded=mobile and s.actions.GetState().grounded
 local diveReady=grounded and s.phase=="ROUTE"
 local flightReady=grounded and s.phase=="EXIT_READY" and dist(s.actor.position,cfg.exitFrom)<2.1
 if flightReady then goals.EXIT_READY=s.actions.HasTouchControls() and "点按大跳飞跃上岸，按住左右键微调。" or "点击「飞跃上岸」，拖动摇杆微调。"
 elseif mobile then goals.EXIT_READY="前往水面金蓝弹跳纹章，准备飞跃上岸。" end
 s.ui.UpdateUI({active=s.started,phase=s.phase,diveReady=diveReady,flightReady=flightReady,persistentTouch=s.actions.HasTouchControls(),title="07 丽娃河 · 水怪大作战",goal=goals[s.phase],notice=s.noticeUntil and s.time<s.noticeUntil and s.notice or "",health=c.health,bossHP=c.bossHP,bossPhase=c.bossPhase,balance=c.balance,historicalTotal=c.historicalTotal,owned=c.owned,equipped=c.equipped,cooldownsRemaining=c.cooldownsRemaining,charge=c.charge,fragmentCount=2+(s.fragmentCollected and 1 or 0),score=s.score,complete=s.complete,failed=s.phase=="FAILED",shopOpen=s.phase=="SHOP",canOpenShop=s.phase=="ROUTE"or s.phase=="FAILED",canSkipIntro=s.phase=="INTRO",retryFromBank=s.bankRetry or s.shopReturn=="FAILED",artReady=not s.previewError and not s.loadingSave,artNote=s.loadingSave and "正在读取已有装备与星光余额…"or s.previewError and "装备预览载入失败，请稍候。"or nil,paused=s.actions.GetState().paused})
end
function Tick(dt)
 if not s.started or not s.ready or s.followupActive then return end
 local st=s.actions.GetState();if st.paused then return end
 dt=clamp(dt,0,.1);s.time=s.time+dt;s.age=s.age+dt;s.world.Tick(dt);if s.audio then s.audio.Tick(dt)end
 if #s.dialogues>0 and s.time>=(s.sayAt or 0)then local q=table.remove(s.dialogues,1);s.lines[#s.lines+1]=q.text
  if q.who=="river_spirit"then s.world.Speech(s.river_spiritPosition+V(0,1.7,0),q.text,1.15,s.skin);if s.audio then s.audio.Play("river_spirit",s.river_spiritPosition)end
  else s.host.Say((q.who=="student"and "远处学生："or "")..q.text,1.15)end;s.sayAt=s.time+1.45
 end
 local input=s.actions.GetTraversalInput();local p=s.actor.position
 if s.phase=="INTRO"and s.age>4.6 and #s.dialogues==0 then change("SHOP");s.actions.SetTraversalPose("Idle");s.world.SetPreviews(true);queue("咦？星光还能买武器？！");queue("嘿嘿，那我可要好好准备一下！")end
 if s.phase=="FAILED" then
  local ring=s.nav[1]
  ring.transform.position=cfg.recovery+V(0,.024,0);ring.object:SetActive(true)
  ring.line.startColor=U.Color(1,.74,.30,.88);ring.line.endColor=ring.line.startColor
  if U.Input.GetKeyDown(U.KeyCode.Space) then RetryBattle() end
 elseif s.phase=="ROUTE" then
  guideDive(p,st.grounded)
 elseif s.phase=="BRIDGE_DIVE" then
  tickDive(p,st)
 elseif s.phase=="BATTLE"then
  waterMove(input)
  for i,id in ipairs(ids)do if U.Input.GetKeyDown(U.KeyCode["Alpha"..i])then EquipWeapon(id)end end
  local scroll=not U.Application.isMobilePlatform and U.Input.GetAxis("Mouse ScrollWheel") or 0;if math.abs(scroll)>.01 then local c=s.core.GetState();local k=1;for i,id in ipairs(ids)do if id==c.equipped then k=i end end;for _=1,4 do k=(k-1+(scroll>0 and 1 or -1))%4+1;if c.owned[ids[k]]then EquipWeapon(ids[k]);break end end end
  local over=false;pcall(function()local e=U.EventSystems.EventSystem.current;over=e and e:IsPointerOverGameObject()or false end)
  local mouse=not U.Application.isMobilePlatform and U.Input.GetMouseButton(0)and not over;local held=mouse or U.Input.GetKey(U.KeyCode.J)or s.attackHeld==true
  local equipped=s.core.GetState().equipped;local heldModel=s.weaponModels[equipped]
  s.world.PlaceWeapon(heldModel,s.actions.GetEquipmentAnchor(),s.bossPosition+V(0,2.0,0),s.world.GetRigReflection(s.boss),s.actions.GetEquipmentSocket())
  local origin=s.world.GetWeaponMuzzle(heldModel)or p+V(0,1.05,0)+dir(p,s.bossPosition)*.7
  events(s.core.Tick(dt,{playerPosition=plain(p),attackHeld=held,attackPressed=held and not s.wasAttack,attackReleased=not held and s.wasAttack,attackContext={origin=plain(origin),aim=plain(s.bossPosition+V(0,2.15,0))}}));s.wasAttack=held
  shotTick(dt);hazardTick(dt)
 elseif s.phase=="RETURN_TO_BANK"then
  if s.returnPhase=="water"then local d=cfg.returnFrom-p;d.y=0;if d.magnitude>.8 then local v=d.normalized*math.min(8,d.magnitude*3);s.actions.SetTraversalMotion(v.x,v.z,heading(d))elseif st.grounded and fly(cfg.recovery,8,"failure")then s.returnPhase="air";s.world.SetVisible(s.board,false) end end
  if s.age>6.2 then
   s.flight=nil;s.actions.EndTraversal();s.actions.WarpTo(cfg.recovery+V(0,.05,0));s.world.SetWaterFloor(false)
   s.world.SetVisible(s.board,false);bankReady();change("FAILED")
  end
 elseif s.phase=="PURIFY"then
  s.actions.SetTraversalMotion(0,0,heading(dir(p,s.bossPosition)));s.world.Pulse(s.bossPosition+V(0,2,0),.35)
  if s.age>1.5 then s.world.SetVisible(s.boss,false);s.river_spiritPosition=p+dir(p,s.bossPosition)*3.2;s.river_spiritPosition.y=cfg.floorY;s.world.SetVisible(s.river_spirit,true);change("RIVER_SPIRIT");queue("等等？！你就是刚才那只大水怪？！")end
 elseif s.phase=="RIVER_SPIRIT"then
  if s.age>1.5 and not s.river_spiritSound then s.river_spiritSound=true;queue("啵噜～","river_spirit")end
  if s.age>2.7 and not s.revealLine then s.revealLine=true;queue("原来是你呀，汀穗！刚才可把我吓了一跳。")end
  local arrival=clamp((s.age-2.65)/1.14,0,1);local departure=clamp((s.age-5.04)/1.27,0,1)
  s.embrace=arrival*arrival*(3-2*arrival)*(1-departure*departure*(3-2*departure))
  s.actions.SetEmbrace(s.embrace);s.actions.SetTraversalMotion(0,0,heading(dir(p,s.river_spiritPosition)))
  if s.age>6.42 and #s.dialogues==0 then
   s.embrace=0;s.actions.SetEmbrace(0)
   if s.fragmentCollected then change("FAREWELL")
   else s.fragmentPosition=s.river_spiritPosition+V(0,1.25,0);s.shard.transform.position=s.fragmentPosition;s.bubble.transform.position=s.fragmentPosition-V(0,.5,0);s.world.SetVisible(s.shard,true);s.world.SetVisible(s.bubble,true);change("FRAGMENT");s.actions.BeginTraversal("runner");s.actions.SetTraversalSurface(true)end
  end
 elseif s.phase=="FRAGMENT"then
  waterMove(input);s.shard.transform.rotation=U.Quaternion.Euler(0,s.time*45,0)
  if (p+V(0,1,0)-s.fragmentPosition).magnitude<1.0 and not s.fragmentCollected then s.fragmentCollected=true;s.fragmentAwards=s.fragmentAwards+1;s.world.SetVisible(s.shard,false);s.world.SetVisible(s.bubble,false);s.world.Pulse(s.fragmentPosition,.95);s.actions.PlayCollection("third-star-map");queue("咦？第三块星图碎片！");queue("好吧，看在你这么可爱的份上，就原谅你啦！");change("FAREWELL");save()end
 elseif s.phase=="FAREWELL"then
  s.actions.SetTraversalMotion(0,0,heading(dir(p,s.river_spiritPosition)))
  if s.age>4.4 then
   s.world.SetVisible(s.river_spirit,false);s.world.Pulse(s.river_spiritPosition,.65);s.actions.BeginTraversal("runner");s.actions.SetTraversalSurface(true);change("EXIT_READY");s.exitRing.object:SetActive(true);s.world.SetVisible(s.bounce,true)
  end
 elseif s.phase=="EXIT_READY"then
  waterMove(input)
  if (U.Input.GetKeyDown(U.KeyCode.Space)or s.exitJump)and dist(p,cfg.exitFrom)<2.1 and st.grounded then s.exitJump=false;if fly(cfg.exitTo,11.2,"exit")then s.world.SetVisible(s.board,false);change("EXIT_FLIGHT");queue("接下来——起飞！")end end
 end
 if s.flight and(s.phase=="EXIT_FLIGHT"or s.phase=="RETURN_TO_BANK"and s.returnPhase=="air")then
  local f=s.flight;f.age=f.age+dt;local delta=f.to-f.from;delta.y=0;local velocity=delta/f.duration
  if f.kind=="exit"then velocity=velocity+f.right*input.x*.7 end
  if f.age/f.duration>.65 then local corr=f.to-p;corr.y=0;velocity=velocity*.6+corr*1.8 end
  s.actions.SetTraversalMotion(velocity.x,velocity.z,heading(delta))
  if st.grounded and f.age>.25 and dist(p,f.to)<2.2 and math.abs(p.y-f.to.y)<.30 then
   s.actions.EndTraversal();s.world.SetWaterFloor(false);s.world.SetVisible(s.board,false);s.world.Pulse(p,.70);s.flight=nil
   if f.kind=="exit"then s.complete=true;change("COMPLETE");queue("漂亮！我的水上冒险，圆满结束！");if s.audio then s.audio.Play("finish",p)end;s.world.SetVisible(s.bounce,false);s.exitRing.object:SetActive(false);save()
   else bankReady();change("FAILED");s.routeIndex=#cfg.route end
  end
 end
 if(s.phase=="BATTLE"or s.phase=="FRAGMENT"or s.phase=="EXIT_READY")and p.y<cfg.waterY-1.2 then
  s.actions.EndTraversal();s.actions.WarpTo(cfg.recovery+V(0,.06,0));s.world.SetWaterFloor(false);s.world.SetVisible(s.board,false);clearObjects();s.safetyRecoveries=(s.safetyRecoveries or 0)+1
  if s.fragmentCollected then s.persistedWin=true end;s.core.ResetRun();bankReady();change("FAILED");notice("星光已将你送回安全岸边，已收集物品和装备保留。",4)
 end
 if s.phase~="BATTLE"then events(s.core.Tick(dt,{playerPosition=plain(p)}))end
 if s.bossPosition then
  local c=s.core.GetState();local attacking=c.bossAttack;local dive=attacking and attacking.kind=="dive"
  if s.phase=="BATTLE"then
   local wanted=cfg.boss+V(math.sin(s.time*.39)*3.0,math.sin(s.time*1.3)*.13,math.sin(s.time*.31)*1.75)
   if dive then
    local q=s.hazards[attacking.attackId]
    if q then wanted=V(q.target.x,cfg.waterY-4.8,q.target.z);if q.active then wanted.y=cfg.waterY-4.8+4.9*math.sin(clamp(q.age/.8,0,1)*math.pi)end end
   end
   s.bossPosition=V.Lerp(s.bossPosition,wanted,1-math.exp(-dt*(dive and 7 or 3)))
  end
  local hazard=attacking and s.hazards[attacking.attackId]
  local kind=hazard and (hazard.kind..(hazard.active and "_strike"or "_windup"))or "swim"
  s.world.SetBoss(s.boss,s.bossPosition,heading(dir(s.bossPosition,p)),kind,s.time,s.phase=="PURIFY"and math.max(.18,1-s.age*.52)or 1)
  if s.river_spiritPosition and s.river_spirit.object.activeSelf then
   local np=s.river_spiritPosition;local cue=s.phase=="FAREWELL" and (s.age>3.15 and "swim"or "goodbye")or s.phase=="FRAGMENT" and "bubble"or "look"
   if s.phase=="RIVER_SPIRIT"and s.embrace and s.embrace>0 then
    local hands=(s.actions.GetLunchHand("L")+s.actions.GetLunchHand("R"))*.5
    local f=dir(p,np);local reach=clamp(V.Dot(hands-p,f),.16,.46)
    local contact=p+f*(reach+s.river_spirit.depth*.39);contact.y=np.y
    np=V.Lerp(np,contact,s.embrace);cue="embrace"
    if s.embrace>.96 then s.hugHold=(s.hugHold or 0)+dt;s.hugSeparation=dist(p,np)end
   elseif s.phase=="FAREWELL"and s.age>3.15 then np=np+V(0,-3.4*clamp((s.age-3.15)/1.2,0,1),0)end
   s.world.SetRiverSpirit(s.river_spirit,np,heading(dir(s.river_spiritPosition,p)),cue,s.time)
  end
 end
 if s.splashRings then
  local t=(s.time-s.boardBorn)/.68
  for i,r in ipairs(s.splashRings)do
   if t>=1 then s.world.Remove(r)else r.transform.position=s.splashAt+V(0,.30*math.sin(math.pi*t),0);r.transform.localScale=V.one*(.3+t*(1.2+i*.45));r.line.startWidth=.12*(1-t);r.line.endWidth=r.line.startWidth end
  end
  if t>=1 then s.splashRings=nil end
 end
 if s.board.object.activeSelf then
  local deploy=.15+.85*clamp((s.time-(s.boardBorn or 0))/.38,0,1)
  s.world.Attach(s.board,s.guide.t)
  local scale=s.guide.t.lossyScale
  s.board.transform.localScale=V(deploy/scale.x,deploy/scale.y,deploy/scale.z)
  s.board.transform.localPosition=V(0,-(.018+.15*deploy)/scale.y,0)
  s.board.transform.localRotation=U.Quaternion.identity
  s.boardTop=s.guide.t.position.y-.018
 end
 s.world.SurfaceAura(V(p.x,cfg.floorY-.074,p.z),s.guide.t.forward,s.board.object.activeSelf,true)
 if s.board.object.activeSelf and st.jumps>(s.observedJumps or st.jumps)then s.world.Pulse(V(p.x,cfg.floorY-.05,p.z),.22)end
 if s.board.object.activeSelf and st.landings>(s.observedLandings or st.landings)then s.world.Pulse(V(p.x,cfg.floorY-.05,p.z),.28)end;s.observedJumps=st.jumps;s.observedLandings=st.landings
 for _,q in ipairs(s.stars)do if not s.collected[q.id]then q.model.transform.rotation=U.Quaternion.Euler(0,s.time*42,0);if(p+V(0,.85,0)-q.p).magnitude<1.05 and s.first.AwardSharedStar(q.id)then s.collected[q.id]=true;s.score=s.score+1;s.world.SetVisible(q.model,false);s.core.SyncHistoricalTotal((s.historicalBase or 0)+s.first.GetSharedScore());s.world.Pulse(q.p,.22);notice("+1 星光",.7);save()end end end
 if s.phase~="ROUTE" and s.phase~="FAILED" then for _,q in ipairs(s.nav or {})do q.object:SetActive(false)end end
 local c=s.core.GetState();for id,q in pairs(s.weaponModels)do local visible=s.phase=="BATTLE"and id==c.equipped;q.object:SetActive(visible);if visible then s.world.PlaceWeapon(q,s.actions.GetEquipmentAnchor(),s.bossPosition+V(0,2.0,0),s.world.GetRigReflection(s.boss),s.actions.GetEquipmentSocket())end end
 if s.saveDirty and s.time>=(s.nextSave or 0)then s.saveDirty=false;s.nextSave=s.time+.5;save()end
 cameraTick(dt);if s.time>=(s.uiAt or 0)then s.uiAt=s.time+.1;updateUI()end
end
function OwnsRescue()return s.started and not s.complete end
function GetFragmentCount()return s.fragmentCollected and 1 or 0 end
function GetState()
 return {ready=s.ready,started=s.started,building=s.building or false,initializationFailed=s.initializationFailed or false,phase=s.phase,time=s.time,age=s.age,error=s.error,audioError=s.audioError,position=s.actor and plain(s.actor.position),routeIndex=s.routeIndex,
  riverSpiritVisible=s.river_spirit and s.river_spirit.object.activeInHierarchy or false,portraitShot=s.pairStats,hugHold=s.hugHold or 0,hugSeparation=s.hugSeparation,
  entry=plain(cfg.bridge),bridgeJumpFrom=s.bridgeFrom and plain(s.bridgeFrom),bridgeWaterContact=s.bridgeLanding,retryWaterContact=s.retryWaterContact,boardTop=s.boardTop,boardVisible=s.board and s.board.object.activeSelf or false,arena=cfg.polygon,bossPosition=s.bossPosition and plain(s.bossPosition),core=s.core and s.core.GetState(),world=s.world and s.world.GetState(),ui=s.ui and s.ui.GetState(),save=s.save and s.save.GetState(),
  fragmentCollected=s.fragmentCollected,fragmentAwards=s.fragmentAwards,totalFragments=2+(s.fragmentCollected and 1 or 0),complete=s.complete or false,retries=s.retries,safetyRecoveries=s.safetyRecoveries or 0,score=s.score,lines=s.lines,previewError=s.previewError,loadingSave=s.loadingSave,saveReady=s.saveReady,persistenceError=s.persistenceError,audio=s.audio and s.audio.GetState(),artSource="Original Tingsui artwork and topology with a custom four-limb and fin rig"}
end
function OnDestroy()
 if s.actions then s.actions.SetEmbrace(0);s.actions.SetTraversalSurface(false);s.actions.EndTraversal()end
 if s.camera then U.Object.Destroy(s.camera.gameObject)end
 if s.ui then s.ui.OnDestroy()end;if s.audio then s.audio.OnDestroy()end;if s.world then s.world.OnDestroy()end;if s.save then s.save.OnDestroy()end;s.ready=false;s.started=false
end

function GetEconomy()return s.core and s.core.GetState()or {historicalTotal=0,balance=0}end
function AwardFollowupStar(id)
 if type(id)~="string"then return false end
 local coin=tonumber(string.match(id,"^stage4/coin/(%d+)$"));local ring=tonumber(string.match(id,"^stage4/ring/(%d+)$"));local eject=tonumber(string.match(id,"^stage4/eject/(%d+)$"))
 if not(coin and coin>=1 and coin<=48 or ring and ring>=1 and ring<=3 or eject and eject>=1 and eject<=4)then return false end
 s.followupAwarded=s.followupAwarded or {};if s.followupAwarded[id]then return false end
 if not s.first.AwardSharedStar(id)then return false end
 s.followupAwarded[id]=true;s.core.SyncHistoricalTotal((s.historicalBase or 0)+s.first.GetSharedScore());return true
end
function UpdateFollowupProgress(progress)
 if type(progress)~="table"then return false end;s.followupProgress=progress;save();return true
end
function GetFollowupContext()
 if not s.complete or s.age<1.6 then return nil end
 return {third=scope:GetScript("campus-stage-three.lua"),actor=s.actor,actions=s.actions,guide=s.guide,host=s.host,
  first=s.first,world=s.world,audio=s.audio,energy=s.world.GetResourceBundle().energy,reflection=s.world.GetRigReflection(s.boss),progress=s.followupProgress,entry=plain(cfg.exitTo)}
end
function SetFollowupActive(enabled)
 s.followupActive=enabled==true
 if s.followupActive then
  if s.camera then U.Object.Destroy(s.camera.gameObject);s.camera=nil;s.host.SetCamera(nil)end
  s.ui.UpdateUI({active=false});s.world.SetWaterFloor(false);s.world.SurfaceAura(s.actor.position,s.guide.t.forward,false)
 end
end
function GetRouteConfiguration()return {segment="07丽虹桥开场→丽娃河水面战斗→丽虹桥附近岸边",stopAt="丽娃河岸",importantFragments=3}end
