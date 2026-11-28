---@id ddfe0a45-6531-4762-8b8a-cd222e718f68
---@sourceScriptId 7d7b89ff-d042-48eb-8b40-1e385caa18ed
---@referenceName campus-stage-four.lua
---@displayName 星光战机校园巡航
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
local s={ready=false,active=false,complete=false,phase="WAIT_THIRD",age=0,time=0,score=0,collected={},lines={},history={},error="",obstacles={},rings={},stars={}}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function point(p)return V(p.x or p[1],p.y or p[2],p.z or p[3])end
local function plain(v)return {x=v.x,y=v.y,z=v.z}end
local function heading(d)return U.Mathf.Atan2(d.x,d.z)*U.Mathf.Rad2Deg end
local function horizontal(v)local q=V(v.x,0,v.z);return q.magnitude>.001 and q.normalized or V.forward end
local function smooth(t)t=clamp(t,0,1);return t*t*(3-2*t)end
local function phase(p)s.phase=p;s.age=0;gameAudio("Phase","four",p,s.actor and s.actor.position);s.history[#s.history+1]={phase=p,time=s.time}end
local function say(text,who)
 s.lines[#s.lines+1]=text
 if who=="river_spirit"then s.world.Speech(s.river_spiritPosition+V(0,1.65,0),text,1.15);s.ctx.audio.Play("river_spirit",s.river_spiritPosition)
 else s.ctx.host.Say(text,1.15)end
end
local function notice(text,seconds)s.notice=text;s.noticeUntil=s.time+(seconds or 2)end
local function visible(q,on)s.world.SetVisible(q,on)end
local function own(q)s.objects=s.objects or {};s.objects[#s.objects+1]=q;return q end
local function save()
 local ids={};for id in pairs(s.collected)do ids[#ids+1]=id end
 s.ctx.third.UpdateFollowupProgress({version=1,collected=ids,score=s.score,complete=s.complete,time=s.time})
end
local function award(id,p)
 if s.collected[id]then return false end
 if not s.ctx.third.AwardFollowupStar(id)then return false end
 s.collected[id]=true;s.score=s.score+1;s.style.Pickup(s.pool,id,p,s.time);notice("+1 星光",.65);save();return true
end
local function frame(at,side,up)
 local q=s.core.SampleFrame(at);return point(q.position)+point(q.right)*(side or 0)+V(0,up or 0),q
end
local function coreConfig()
 local wp={};for _,p in ipairs(s.plan.waypoints)do wp[#wp+1]=plain(point(p))end
 local config={waypoints=wp,cruiseSpeed=9.4,sideLimit=6,upLimit=4,sideSpeed=4.2,upSpeed=3,approachDistance=23,approachSpeed=4.5}
 s.core.Initialize(config)
 local length=s.core.GetState().length;local closest,best=0,math.huge;local center=point(s.plan.stadium)
 for at=0,length,2 do local p=point(s.core.SampleFrame(at).position);local d=V(p.x-center.x,0,p.z-center.z).sqrMagnitude;if d<best then closest=at;best=d end end
 config.stadiumIntervals={{id="06-gongqing",from=closest-10,to=closest+10,blendIn=4,blendOut=4,cameraTarget=plain(center)}}
 s.core.Initialize(config);s.length=s.core.GetState().length;s.stadiumFrom=closest-10;s.stadiumTo=closest+10
end
local function buildCollectibles()
 for i=1,26 do
  local at=10+(s.length-26)*i/27;local side=4.25*math.sin(i*.77);local up=2.65*math.sin(i*.51+.4)
  if at<16 then side=0;up=0 end
  if at>=s.stadiumFrom-10 and at<=s.stadiumTo+10 then side=1.5*math.sin(i*.7);up=.75*math.sin(i)end
  local p=frame(at,side,up);s.stars[#s.stars+1]={id="stage4/coin/"..i,p=p,at=at}
 end
 for i,fraction in ipairs({.18,.41,.72})do
  local at=s.length*fraction;local p,q=frame(at,(i==2 and -2 or 2),i==3 and 1.6 or .4)
  local ring=s.visual.CreateRewardRing("stage4/ring/"..i,p,point(q.tangent).normalized)
  ring.at=at;ring.pass="approach";s.rings[#s.rings+1]=ring
 end
end
local function buildObstacles()
 for i,at in ipairs({26,46,70,92})do
  if at<s.length-26 and not(at>s.stadiumFrom-15 and at<s.stadiumTo+15)then
   local kind=i%2==1 and "vortex"or "crystal";local p,q=frame(at,(i%2==1 and 3.7 or -3.5),i%3==0 and -1.6 or 1.6)
   local model=own(s.world.Model(kind=="vortex"and "orb"or "crystal","珊瑚色危险星光 · "..kind,p,kind=="vortex"and 3.3 or 2.4,{unique=true}))
   for _,m in ipairs(model.materials)do if m:HasProperty("_BaseColor")then m:SetColor("_BaseColor",U.Color(1,.29,.13,.92))end;if m:HasProperty("_EmissionColor")then m:SetColor("_EmissionColor",U.Color(1,.22,.08,1))end end
   local ring=own(s.world.Ring("提前可见的橙红危险轮廓",p,kind=="vortex"and 2.05 or 1.4,U.Color(1,.39,.16,.85)))
   ring.transform.rotation=U.Quaternion.LookRotation(horizontal(point(q.tangent)),V.up)*U.Quaternion.Euler(90,0,0)
   visible(model,false);ring.object:SetActive(false)
   s.obstacles[#s.obstacles+1]={id="stage4/hazard/"..i,p=p,at=at,kind=kind,model=model,ring=ring}
  end
 end
end
function Initialize(options)
 if s.ready then return true end
 if s.building then return false,s.error~=""and s.error or "fourth-initialization-interrupted"end
 if not scope then return false,tostring(scopeError)end
 if not options or not options.third or not options.third.GetState().complete then return false,"third-stage-not-complete"end
 s.ctx=options;s.actor=options.actor;s.actions=options.actions;s.guide=options.guide;s.world=options.world
 s.core=scope:GetScript("campus-star-flight-core.lua");s.visual=scope:GetScript("campus-stage-four-visuals.lua");s.ui=scope:GetScript("campus-stage-four-ui.lua")
 local plan=scope:GetScript("campus-stage-four-plan.lua");s.style=scope:GetScript("campus-starlight-polish.lua")
 if not s.core or not s.visual or not s.ui or not plan or not s.style then return false,"fourth-stage-modules-not-ready"end
 s.plan=plan.GetPlan();s.plan.nativeReflection=options.reflection;s.building=true
 local ok,why=s.visual.Initialize(self.transform,s.world,s.plan);if not ok then s.building=false;s.error=why;return false,why end
 s.visual.SetReflection(options.reflection);coreConfig();buildCollectibles();buildObstacles()
 s.pool=s.style.NewPool(function(key,name,p,w,h,d)
  local model=own(s.world.Model(key,name,p,math.max(w,h,d)*1.6));for _,m in ipairs(model.materials)do s.style.ApplyMaterial(m,key)end;return model.object
 end,s.world.GetRoot(),{pulse=s.world.Pulse,hoverEffect=options.energy and options.energy.core,camera=function()return s.camera or CS.DouyinCameraService.GetCamera()end})
 s.altitudeCue=U.Application.isMobilePlatform and "flight_altitude_touch" or "flight_altitude"
 ok,why=s.ui.Initialize({start=StartJourney,eject=Eject,dismiss=DismissResult});if not ok then s.error=why;return false,why end
 local bundle=s.world.GetResourceBundle();s.river_spirit=own(s.world.Model("river_spirit","汀穗 · 战机赠送",V(113.6,78.4,164),1.65,{template=bundle.assets.river_spirit}));visible(s.river_spirit,false)
 s.bubble=own(s.world.Model("orb","汀穗赠礼 · 星图泡泡",V(113.6,79.8,164),2.1,{unique=true}));visible(s.bubble,false)
 if s.life then local good,reason=s.life.Initialize(self.transform);s.lifeReady=good==true;s.lifeError=not good and tostring(reason)or nil end
 local progress=options.progress
 if type(progress)=="table"then for _,id in ipairs(progress.collected or {})do if type(id)=="string"and string.match(id,"^stage4/")then s.collected[id]=true;s.score=s.score+1 end end end
 s.ready=true;s.building=false;s.available=true;phase("AVAILABLE");return true
end
function StartJourney()
 if not s.ready or s.active or not s.available or s.actions.GetState().paused or not s.actions.GetState().grounded then return false end
 if(s.actor.position-point(s.ctx.entry)).magnitude>4.0 then notice("回到岸边的起飞位置，再领取星光战机。",3);return false end
 s.active=true;s.startedAt=s.time;s.boardingStart=s.actor.position;s.ctx.third.SetFollowupActive(true);s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Surprise")
 s.river_spiritPosition=V(113.6,78.4,164);visible(s.river_spirit,true);visible(s.bubble,true);phase("GIFT");return true
end
function HasStarted()return s.active end
function IsReady()return s.ready end
function IsComplete()return s.complete end
function GetDiningService()return s.life end
function DismissResult()if not s.complete then return false end;s.dismissed=true;return true end
function Eject()
 if not s.active or s.actions.GetState().paused or s.phase~="CRUISE"or s.core.GetState().phase~="HOLD"then return false end
 local target=point(s.plan.landing);local d=target-s.actor.position;d.y=0
 local ok,why=s.actions.EjectFlight(d.x*.20,6,d.z*.20);if not ok then return false,why end
 s.core.NotifyDisembarked();s.ejectAt=s.time;s.ejectStart=s.actor.position;s.ejectOffset=0;s.jetForward=horizontal(point(s.core.GetState().forward))
 s.exitStars={};for i,h in ipairs({11,8,5,2})do s.exitStars[#s.exitStars+1]={id="stage4/eject/"..i,p=target+V((4-i)*.4,h,(4-i)*.1)}end
 phase("EJECT");s.world.Pulse(s.actor.position,.75);return true
end
local function cameraTick(dt)
 local base=CS.DouyinCameraService.GetCamera();if not base then return end
 if s.complete then
  if s.camera then local k=1-math.exp(-dt*8);s.camera.transform.position=V.Lerp(s.camera.transform.position,base.transform.position,k);s.camera.transform.rotation=U.Quaternion.Slerp(s.camera.transform.rotation,base.transform.rotation,k);s.camera.fieldOfView=s.camera.fieldOfView+(base.fieldOfView-s.camera.fieldOfView)*k
   if s.age>=1.1 then U.Object.Destroy(s.camera.gameObject);s.camera=nil;s.ctx.host.SetCamera(nil)else s.ctx.host.SetCamera(s.camera)end
  end;return
 end
 if not s.camera then local o=U.GameObject("共青场巡航 · 连续镜头");o.transform:SetParent(self.transform,true);s.camera=o:AddComponent(typeof(U.Camera));s.camera:CopyFrom(base);s.camera.depth=base.depth+12;s.camera.transform.position=base.transform.position;s.camera.transform.rotation=base.transform.rotation
  if math.floor(s.camera.cullingMask/536870912)%2==1 then s.camera.cullingMask=s.camera.cullingMask-536870912 end
 end
 local center=s.visual.GetCenter();local target,look,fov
 if s.phase=="GIFT"then target=s.boardingStart+V(-7,7,-7);look=V.Lerp(s.boardingStart+V(0,1,0),point(s.plan.hover),smooth((s.age-2)/4)*.75);fov=62
 elseif s.phase=="BOARD"then target=center+V(-10,5,-9);look=center+V(0,1,0);fov=62
 elseif s.phase=="EJECT"then target=s.actor.position+V(8,5,5);look=V.Lerp(s.actor.position+V(0,1,0),point(s.plan.landing),.22);fov=61
 else
  local st=s.core.GetState();local forward=horizontal(point(st.forward));local w=st.cameraWeight or 0
  local right=V(forward.z,0,-forward.x)
  local stadiumEye=center-forward*23+right*5+V(0,28,0)
  target=V.Lerp(center-forward*18+V(0,8.4,0),stadiumEye,w)
  -- Limit the pan toward the pitch so there is always room for the whole jet.
  local stadiumAim=V.RotateTowards((center-stadiumEye).normalized,(point(s.plan.stadium)-stadiumEye).normalized,math.rad(10),0)
  look=V.Lerp(center+forward*12+V(0,1,0),stadiumEye+stadiumAim*42,w);fov=64-4*w
 end
 local k=1-math.exp(-dt*4.6);s.camera.transform.position=V.Lerp(s.camera.transform.position,target,k)
 s.camera.transform.rotation=U.Quaternion.Slerp(s.camera.transform.rotation,U.Quaternion.LookRotation(look-s.camera.transform.position,V.up),k)
 s.camera.fieldOfView=s.camera.fieldOfView+(fov-s.camera.fieldOfView)*k;s.ctx.host.SetCamera(s.camera)
end
local function starsAndHazards(st,center,dt)
 local list={}
 for _,q in ipairs(s.stars)do if not s.collected[q.id]then
  if math.abs(q.at-st.distance)<72 then list[#list+1]={id=q.id,p=q.p}end
  if (center-q.p).magnitude<2.25 then award(q.id,q.p)end
 end end
 s.style.Draw(s.pool,list,s.time);s.style.Tick(s.pool,s.time,s.actor.position)
 for _,q in ipairs(s.rings)do
  local show=q.at>st.distance-22 and q.at<st.distance+100 and not s.collected[q.id]
  if show and math.abs(st.distance-q.at)<18 then
   local head,tail,radius,middle=s.visual.RingCrossSection(q)
   q.nose=head;q.tail=tail;q.centerPlane=middle
   local state=s.core.ClassifyRingPass(q.pass,head,tail,middle,radius,q.inner,q.depth)
   if state~=q.pass then
    q.pass=state
    if state=="nose"then q.enteredAt=s.time;gameAudio("Sound","ring_pass",center)
    elseif state=="body"then q.bodyAt=s.time
    elseif state=="clear"then
     local ok=s.core.RewardRing(q.id)
     if ok and award(q.id,q.p)then
      q.clearedAt=s.time;q.tailAtAward=tail;if not gameAudio("Sound","ring_reward",center)then s.ctx.audio.Play("heal",center)end;notice("奖励星环 · +1 星光",1.3)
     end
    end
   end
  end
  local fade=q.clearedAt and clamp((s.time-q.clearedAt)/1.10,0,1)or 0
  s.visual.ShowRewardRing(q,show or (q.clearedAt~=nil and fade<1),fade)
 end
 for _,q in ipairs(s.obstacles)do
  local show=q.at>st.distance-14 and q.at<st.distance+105 and not st.dangerPaused
  visible(q.model,show);q.ring.object:SetActive(show)
  if show then
   q.model.transform.rotation=U.Quaternion.Euler(q.kind=="vortex"and s.time*68 or 12,s.time*34,q.kind=="vortex"and 85 or s.time*12)
   if q.at-st.distance<42 and q.at>st.distance and not q.warned then q.warned=true;notice(q.kind=="vortex"and "前方橙红星光乱流 · 向空旷一侧闪避"or "前方漂浮星晶 · 上下或左右绕开",2.4)end
   if q.warned and not q.audioHit and not q.audioPassed and st.distance>q.at+3 and (center-q.p).magnitude<7 then q.audioPassed=true;gameAudio("Sound","near_miss",center)end
   if(center-q.p).magnitude<2.65 then local ok=s.core.HitObstacle(q.id);if ok then q.audioHit=true;s.world.Pulse(center,.58);if not gameAudio("Sound","air_hit",center)then s.ctx.audio.Play("hit",center)end;notice("星光缓冲 · 正在平顺回到安全航道",2.0)end end
  end
 end
end
local function uiTick()
 local c=s.core.GetState();local economy=s.ctx.third.GetEconomy()
 local goals={AVAILABLE="第三段已完成。领取汀穗的星光礼物，飞越共青场，前往河西食堂门口。",GIFT="汀穗吐出的星光泡泡，正在凝聚成战机。",BOARD="星光正在引导仔仔进入驾驶舱。",CRUISE=c.phase=="HOLD"and "已到达河西食堂上空，按 Space 主动跳机。未按会安全悬停。"or c.cameraWeight>.2 and "06 共青场 · 安全巡航，欣赏地面校园生活。"or "自动前进 · A / D 左右，W 上升、S 下降，轻松收集星光。",EJECT="星光缓冲下降 · A / D 微调，准备在河西食堂门口着陆。",COMPLETE="第四段完成！留在13号河西食堂门口，自由活动。"}
 if U.Application.isMobilePlatform then
  goals.EJECT="按住左右键微调，准备在河西食堂门口着陆。"
  if s.phase=="CRUISE" and c.phase=="HOLD" then
   goals.CRUISE="已到达河西食堂上空，点击大跳即可跳机。"
  elseif s.phase=="CRUISE" and c.cameraWeight<=.2 then
   goals.CRUISE="自动前进 · 左右转向，按前键升高，按后键降低。"
  end
 end
 local shownPhase=s.phase=="BOARD"and "BOARDING"or s.phase
 if s.phase=="CRUISE"then shownPhase=c.cameraWeight>.2 and "STADIUM"or c.distance<35 and "TAKEOFF"or c.phase=="APPROACH"and "APPROACH"or c.phase=="HOLD"and "HOLD"or "CRUISE"end
 s.ui.UpdateUI({available=s.available and not s.active,active=s.active and not s.dismissed,phase=shownPhase,goal=goals[s.phase],notice=s.noticeUntil and s.time<s.noticeUntil and s.notice or "",progress=c.progress or 0,speed=c.speed or 0,upOffset=c.upOffset or 0,touchPilot=s.altitudeCue=="flight_altitude_touch",score=s.score,total=economy.historicalTotal,balance=economy.balance,fragments=3,canEject=s.phase=="CRUISE"and c.phase=="HOLD",complete=s.complete and not s.dismissed,time=(s.finishedAt or s.time)-(s.startedAt or s.time),collisionCount=c.hits or 0})
end
function Tick(dt)
 if not s.ready then return end
 if s.actions.GetState().paused then return end
 dt=clamp(dt,0,.1);s.time=s.time+dt;s.age=s.age+dt
 if not s.active then if U.Input.GetKeyDown(U.KeyCode.E)then StartJourney()end;uiTick();return end
 s.world.Tick(dt);s.ctx.audio.Tick(dt);s.visual.Tick(dt)
 local p=s.actor.position;local input=s.actions.GetTraversalInput()
 if s.phase=="GIFT"then
  local show=smooth(s.age/1.2);s.river_spiritPosition=V(113.6,78.4+.45*show,164);s.world.SetRiverSpirit(s.river_spirit,s.river_spiritPosition,heading(horizontal(s.boardingStart-s.river_spiritPosition)),s.age<3 and "wave"or "bubble",s.time)
  local from=s.river_spiritPosition+V(0,1.35,0);local to=point(s.plan.hover);local k=smooth((s.age-1.8)/3.5)
  s.bubble.transform.position=V.Lerp(from,to,k);s.bubble.transform.localScale=V.one*(.16+3.0*smooth(s.age/3))
  if s.age>1.2 and not s.giftLine then s.giftLine=true;say("哇！这是送给我的吗？")end
  if s.age>2.8 and not s.giftVoice then s.giftVoice=true;say("啵噜～！","river_spirit")end
  if s.age>4.1 then
   local form=smooth((s.age-4.1)/1.6);s.visual.Show(true);s.visual.PlaceAtCenter(to,s.plan.startYaw,0,0,.06+.94*form);s.visual.Fade(form*.88);s.bubble.transform.localScale=V.one*(3.16*(1-form));s.world.Pulse(to,.20+.45*form)
  end
  if s.age>6.1 then visible(s.bubble,false);s.visual.Fade(.88);s.actions.BeginTraversal("flight");s.actions.SetFlightSeated(false);phase("BOARD")end
 elseif s.phase=="BOARD"then
  local target=s.visual.PilotPoint();local hips=s.actions.GetPilotAnchor();local d=target-hips;local v=d*3
  if v.magnitude>10 then v=v.normalized*10 end;s.actions.SetFlightMotion(v.x,v.y,v.z,s.plan.startYaw,0,0)
  s.world.SurfaceAura(p,s.guide.t.forward,true)
  if d.magnitude<.50 then s.actions.SetFlightSeated(true)end
  s.world.SetRiverSpirit(s.river_spirit,s.river_spiritPosition,heading(horizontal(p-s.river_spiritPosition)),"goodbye",s.time)
  if d.magnitude<.14 and s.age>.6 then
   s.actions.SetFlightSeated(true);s.world.SurfaceAura(p,s.guide.t.forward,false);s.core.Start();s.visual.SetTrails(true,1);phase("CRUISE");say("嘿嘿，那就出发喽！")
  elseif s.age>12 then s.error="boarding-position-blocked";notice("登机路径暂时受阻，正在安全悬停。",1)end
 elseif s.phase=="CRUISE"then
  local previous=s.core.GetState();local manual=previous.distance>=9 and previous.phase=="FLIGHT"
  local vertical=input.forward or 0
  if U.Input.GetKey(U.KeyCode.UpArrow)then vertical=vertical+1 end
  if U.Input.GetKey(U.KeyCode.DownArrow)then vertical=vertical-1 end
  vertical=clamp(vertical,-1,1)
  if manual and not previous.controlSuppressed and not s.steerCue and s.style.OfferActionCue then
   s.steerCue=s.style.OfferActionCue(s.altitudeCue,0)
  end
  s.core.Tick(dt,{x=manual and input.x or 0,y=manual and vertical or 0});local st=s.core.GetState()
  if s.steerCue and not s.steerDone and
    (not manual or st.controlSuppressed or math.abs(vertical)>.18 and math.abs(st.upOffset)>.25)then
   s.steerDone=true;s.style.CompleteActionCue(s.altitudeCue)
  end
  local pitch=clamp(st.pitch,-14,14);local roll=clamp(st.roll,-18,18)
  local orientation=s.visual.Orientation(st.yaw,pitch,roll);local intended=point(st.targetPosition)
  local hipOffset=s.actions.GetPilotAnchor()-p;local seatOffset=orientation*(s.visual.NativeSeatOffset())
  local desiredFoot=intended+seatOffset-hipOffset;local correction=(desiredFoot-p)*3.8;local v=point(st.velocity)+correction
  if v.magnitude>21 then v=v.normalized*21 end
  s.actions.SetFlightMotion(v.x,v.y,v.z,st.yaw,pitch,roll)
  local center=s.visual.PlaceAtPilot(s.actions.GetPilotAnchor(),st.yaw,pitch,roll);s.visual.SetTrails(true,st.trailMultiplier)
  gameAudio("Flight",st.speed,st.roll,st.cameraWeight,st.phase=="APPROACH"or st.phase=="HOLD",center)
  starsAndHazards(st,center,dt)
  if s.life then s.life.Tick(dt,st.cameraWeight>.02 or(st.distance>s.stadiumFrom-80 and st.distance<s.stadiumTo+80))end
  if st.cameraWeight>.7 and not s.stadiumLine then s.stadiumLine=true;say("哇！原来从天上看，共青场这么漂亮呀！")end
  if s.time-(s.startedAt or 0)>13 then visible(s.river_spirit,false)end
  if st.phase=="HOLD"and(U.Input.GetKeyDown(U.KeyCode.Space)or s.ejectRequested)then s.ejectRequested=false;Eject()end
 elseif s.phase=="EJECT"then
  local dest=point(s.plan.landing);local d=dest-p;d.y=0;local right=V(-1,0,0);s.ejectOffset=clamp((s.ejectOffset or 0)+input.x*dt*.55,-.8,.8)
  local along=horizontal(dest-s.ejectStart);right=V(along.z,0,-along.x);local aim=dest+right*s.ejectOffset
  if p.y<dest.y+2.6 then aim=dest end;local delta=aim-p;delta.y=0;local v=delta*1.8;if v.magnitude>6 then v=v.normalized*6 end
  s.actions.SetTraversalMotion(v.x,v.z,heading(horizontal(dest-p)));s.world.SurfaceAura(p-V(0,.08,0),s.guide.t.forward,true)
  local center=s.visual.GetCenter()+s.jetForward*(dt*5);s.visual.PlaceAtCenter(center,s.core.GetState().yaw,0,0,1)
  local list={};for _,q in ipairs(s.exitStars)do if not s.collected[q.id]then list[#list+1]={id=q.id,p=q.p};if(p+V(0,.8,0)-q.p).magnitude<1.2 then award(q.id,q.p)end end end
  s.style.Draw(s.pool,list,s.time);s.style.Tick(s.pool,s.time,p)
  local now=s.actions.GetState()
  if (now.grounded and s.age>.5 and V(p.x-dest.x,0,p.z-dest.z).magnitude<2.4 and math.abs(p.y-dest.y)<.38) or s.age>12 then
   if s.age>12 then s.actions.WarpTo(dest+V(0,.035,0)) end
   s.actions.EndTraversal();CS.DouyinCameraService.SetYaw(270);s.world.SurfaceAura(p,s.guide.t.forward,false);s.world.Pulse(p,.82)
   s.complete=true;s.finishedAt=s.time;phase("COMPLETE");s.ctx.audio.Play("finish",p);s.visual.SetTrails(false,1);save()
  end
 elseif s.phase=="COMPLETE"then
  s.style.Draw(s.pool,{},s.time);s.style.Tick(s.pool,s.time,p)
  local k=clamp(s.age/1.5,0,1);s.visual.Fade(.88*(1-k));if k>=1 then s.visual.Show(false)end
  if k<1 then s.visual.PlaceAtCenter(s.visual.GetCenter()+s.jetForward*(dt*5),s.core.GetState().yaw,0,0,1);s.world.Pulse(s.visual.GetCenter(),.22)end
 end
 if s.life and s.phase~="CRUISE"then s.life.Tick(dt,false)end
 cameraTick(dt)
 if s.time>=(s.uiAt or 0)then s.uiAt=s.time+.1;uiTick()end
end
function RequestEject()s.ejectRequested=true;return true end
function OwnsRescue()return s.active and not s.complete end
function GetRouteConfiguration()return {segment="07丽娃河岸→06共青场上空→13河西食堂门口",stopAt="13河西食堂门口",importantFragmentsAdded=0,landing=s.plan and s.plan.landing}end
function GetFlightRings()
 local rows={};for i,q in ipairs(s.rings)do rows[i]={id=q.id,at=q.at,pass=q.pass,enteredAt=q.enteredAt,bodyAt=q.bodyAt,
  clearedAt=q.clearedAt,tail=q.tail,tailAtAward=q.tailAtAward,center=q.centerPlane,visible=q.visible,fade=q.fade,
  innerDiameter=2*q.inner,halfDepth=q.depth,earned=s.collected[q.id]or false}end;return rows
end
function GetState()
 return {ready=s.ready,building=s.building or false,active=s.active,available=s.available,phase=s.phase,age=s.age,time=s.time,complete=s.complete,score=s.score,error=s.error,
  position=s.actor and plain(s.actor.position),lines=s.lines,history=s.history,core=s.core and s.core.GetState(),visual=s.visual and s.visual.GetState(),ui=s.ui and s.ui.GetState(),
  life=s.life and s.life.GetState(),lifeError=s.lifeError,ordinary=s.style and s.pool and s.style.GetPoolState(s.pool),importantFragmentsAdded=0,retainedFragments=3,landing=s.plan and s.plan.landing}
end
function OnDestroy()
 if s.actions and s.active and not s.complete then s.actions.EndTraversal()end
 if s.camera then U.Object.Destroy(s.camera.gameObject)end
 if s.life then s.life.OnDestroy()end;if s.ui then s.ui.OnDestroy()end;if s.style and s.pool then s.style.Dispose(s.pool)end
 if s.visual then s.visual.OnDestroy()end
 for _,q in ipairs(s.objects or {})do s.world.Remove(q)end
 s.ready=false
end
