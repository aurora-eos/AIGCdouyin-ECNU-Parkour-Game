---@id 645f9123-e8db-4769-8bb8-9f1608197cc9
---@sourceScriptId 68240247-ba97-4590-aaf9-60edf37572cd
---@referenceName campus-stage-two.lua
---@displayName 第二段群贤堂至图书馆屋顶跑酷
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
local Scope=require("official.core.runtime_scope")
local scope,scopeError=Scope.from(self)
local s={ready=false,active=false,available=false,mode="WAIT_FIRST",index=1,time=0,age=0,
 score=0,collected={},stars={},pool={},platforms={},bridges={},sections={},history={},recoveries={},
 fragmentCollected=false,fragmentAwards=0,complete=false,error="",retrySeconds=0,falls=0,collisions=0,flights=0,lines={}}
local plan,visual,mechanisms,style
local enterStep,advance,recover,finish
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function point(v)return V3(v.x,v.y,v.z)end
local function plain(v)return {x=v.x,y=v.y,z=v.z}end
local function distance(a,b)local x,z=a.x-b.x,a.z-b.z;return math.sqrt(x*x+z*z)end
local function yaw(v)return U.Mathf.Atan2(v.x,v.z)*U.Mathf.Rad2Deg end
local function direction(a,b)local v=b-a;v.y=0;return v.magnitude>.001 and v.normalized or V3.forward end
local function notice(text,seconds)s.notice=text;s.noticeUntil=s.time+(seconds or 3)end
local function mode(value)
 s.mode=value;s.age=0;gameAudio("Phase","two",value,s.actor and s.actor.position);s.history[#s.history+1]={mode=value,index=s.index,time=s.time}
end
local function current()return plan and plan.steps[s.index]end
local function curve(w,at,lane)
 local path=w.curve;at=clamp(at,0,w.length)
 local lo,hi=1,#path
 while hi-lo>1 do local mid=math.floor((lo+hi)/2);if path[mid].s<=at then lo=mid else hi=mid end end
 local a,b=path[lo],path[hi];local k=(at-a.s)/math.max(.00001,b.s-a.s)
 local from,to=point(a),point(b);local tangent=direction(from,to);local right=V3(tangent.z,0,-tangent.x)
 return V3.Lerp(from,to,k)+right*(lane or 0),tangent,right
end
local function widthAt(w,at)
 at=at or 0
 local a=w.widthProfile;if not a then return w.width end
 for i=2,#a do if at<=a[i].s then local x,y=a[i-1],a[i];return x.width+(y.width-x.width)*clamp((at-x.s)/math.max(.01,y.s-x.s),0,1)end end
 return a[#a].width
end
local function laneAt(w,at)
 local width=widthAt(w,at)
 return width>=6.3 and math.min(w.laneWidth or 2.1,(width-1.6)/3)or 0
end
local function nearestProgress(w,p)
 local best,at=math.huge,0
 for i=2,#w.curve do
  local a,b=point(w.curve[i-1]),point(w.curve[i]);local d=b-a;d.y=0
  local delta=p-a;delta.y=0;local k=clamp(U.Vector3.Dot(delta,d)/math.max(.001,d.sqrMagnitude),0,1)
  local q=V3.Lerp(a,b,k);local n=distance(p,q)
  if n<best then best=n;at=w.curve[i-1].s+(w.curve[i].s-w.curve[i-1].s)*k end
 end
 return at
end
local function checkpoint(id,p,tangent,extra)
 if s.checkpoint and s.checkpoint.id==id then return end
 s.checkpoint={id=id,p=p+V3(0,.035,0),yaw=yaw(tangent or V3.forward),index=s.index,clock=s.time,extra=extra}
end
local function addStar(id,p,index,attachment,part)
 s.stars[#s.stars+1]={id="stage2/"..id,p=p,index=index,attachment=attachment,offset=attachment and p-attachment.position,part=part}
end
-- Short phrases leave open sightlines before the next change of lane or jump.
local function runnerReward(w,i,count)
 local group=math.floor((i-1)/4)
 local n=math.min(4,count-group*4)
 local across=(i-1)%4/math.max(1,n-1)
 local period=w.length/math.ceil(count/4)
 local at=period*(group+.47)+(across-.5)*math.min(period*.54,2.9)
 local phrase=(group+ w.formal-1)%4
 local lane=phrase==0 and -1 or phrase==1 and 1 or phrase==2 and (2*across-1) or 0
 local lift=phrase==3 and 1.05+1.16*math.sin(math.pi*across) or 1.04
 local spacing=laneAt(w,at)
 if spacing==0 then lane=0;if group%2==0 then lift=1.04+1.18*math.sin(math.pi*across)end end
 for _,g in ipairs(w.gates)do
  if math.abs(g.s-at)<2.4 then
   for _,o in ipairs(g.items)do
    if o.kind~="low" and math.abs(o.lane-lane)<.72 then lane=o.lane==1 and 0 or 1 end
   end
   for _,o in ipairs(g.items)do
    if o.kind=="low" and math.abs(o.lane-lane)<.6 then lift=1.07+1.12*math.max(0,1-math.abs(g.s-at)/1.7)end
   end
  end
 end
 return curve(w,at,lane*spacing)+V3(0,lift,0)
end
local function buildPath(w,key)
 local rows={}
 for _,q in ipairs(w.curve)do
  local p,_,right=curve(w,q.s,0)
  rows[#rows+1]={p=p,right=right,width=widthAt(w,q.s),lane=laneAt(w,q.s)}
 end
 visual.JoinDeck(w.id.." · 连续星光屋顶跑面",rows,key)
 visual.RoofRoute(w.id,rows)
end
local function buildRunner(w,index)
 buildPath(w,"track");w.obstacles={}
 w.cues={}
 for gi,g in ipairs(w.gates)do
  local p,t,right=curve(w,g.s,0)
  local moving=false;for _,item in ipairs(g.items)do if item.kind=="moving"then moving=true end end
  w.cues[#w.cues+1]={s=g.s,cue=style.NewCue(visual.GetRoot(),p+V3(0,.04,0),moving and "moving"or "low",{tangent=t,right=right,items=g.items,laneSpacing=laneAt(w,g.s)})}
  for oi,q in ipairs(g.items)do
   local height=q.kind=="low"and .36 or 2.25;local depth=q.kind=="low"and .26 or .36
   local at=p+right*q.lane*laneAt(w,g.s)
   local ob=visual.Model(q.kind=="low"and "hazard_low"or "hazard_high",w.id.." · "..q.kind.." "..gi.."/"..oi,
    at,1.38,height,depth,yaw(t),false)
   visual.MarkHazard(ob,1.38,height,depth,q.kind=="moving")
   local c=ob.object:AddComponent(typeof(U.BoxCollider));c.size=V3(1.06,q.kind=="low"and .29 or 2.10,depth);c.center=V3(0,(q.kind=="low"and .29 or 2.10)*.5,0)
   w.obstacles[#w.obstacles+1]={kind=q.kind,lane=q.lane,s=g.s,p=at,object=ob.object,collider=c,
    right=right,tangent=t,height=height,depth=depth,phase=gi*.71+oi*.37,group=gi}
  end
 end
 local at,t=curve(w,1.35,0)
 w.portal=visual.CampusGateway(w.title.." · 主动出发星门",at,t,4.8)
 if w.boost then
  local p,t=curve(w,(w.boost.from+w.boost.to)*.5,0)
  w.boostPortal=visual.CampusGateway("河东食堂 · 星光加速门",p,t,12.25)
 end
 local count=w.starCount or math.floor(w.length/1.9)
 for i=1,count do
  addStar(w.id.."/"..i,runnerReward(w,i,count),index)
 end
end
local function buildBridge(w,index)
 w.parts={};local configs={};local callbacks={};local a,b=point(w.from),point(w.to)
 local t=direction(a,b)
 local previous=plan.steps[index-1]
 local lead,leadWidth=a-t*.95,w.width
 if previous and previous.curve then
  local at=math.max(0,previous.length-.94)
  lead=curve(previous,at,0);leadWidth=widthAt(previous,at)
 end
 local lip=V3(0,.016,0)
 visual.JoinDeck(w.id.." · 主跑道接桥过渡",{
  {p=lead-lip,width=leadWidth},
  {p=a-lip,width=math.min(leadWidth,w.width)},
  {p=a+t*.68-lip,width=w.width}},"bridge")

 for i=1,w.pieces do
  local from=curve(w,(i-1)*w.length/w.pieces,0);local to=curve(w,i*w.length/w.pieces,0)
  local deckFrom,deckTo=from,to
  if i==4 then deckTo=V3.Lerp(from,to,.64)elseif i==5 then deckFrom=V3.Lerp(from,to,.36)end
  local part=visual.Surface(w.id.." · 周期桥面 "..i,deckFrom,deckTo,w.width,"bridge",true)
  local axis=direction(deckFrom,deckTo);local right=V3(axis.z,0,-axis.x)
  part.edgeRenderer=visual.RoofRoute(w.id.." · 桥面 "..i,{
   {p=deckFrom,right=right,width=w.width,lane=0},{p=deckTo,right=right,width=w.width,lane=0}},part.visual.transform)
  if i==4 or i==7 then
   local at=curve(w,(i-1)*w.length/w.pieces-.65,0)
   local cue=style.NewCue(visual.GetRoot(),at,"",{tangent=direction(from,to),kind="low"})
   if cue then style.UpdateCue(cue,nil,true,0)end
  end
  local stable=false;for _,k in ipairs(w.stableIndices)do if k==i then stable=true end end
  w.parts[i]=part
  configs[i]={id=w.id.."/"..i,stable=stable,phaseSeconds=(i-1)*w.staggerSeconds}
  callbacks[i]={setVisual=function(alpha,warning,state)visual.BridgeState(part,alpha,warning,state)end,
   setCollider=function(enabled)part.collider.enabled=enabled end}
 end
 -- A narrow automatic bridge has no steering. Mark the two jump arcs and leave
 -- the approach and the safe recovery deck clear. IDs still belong to this bridge.
 local rewards={{.13,1.04},{.185,1.04},{.435,1.28},{.495,2.18},{.555,1.28},
  {.752,1.30},{.805,2.18},{.863,1.30}}
 for i,r in ipairs(rewards)do
  addStar(w.id.."/"..i,curve(w,w.length*r[1],0)+V3(0,r[2],0),index)
 end
 local bridge,why=mechanisms.CreateBridge({id=w.id,segments=configs,solidSeconds=w.solidSeconds,
  warningSeconds=w.warningSeconds,hiddenSeconds=w.hiddenSeconds},callbacks)
 if not bridge then error(why)end
 w.bridge=bridge;s.bridges[#s.bridges+1]={step=index,bridge=bridge}
end
local function buildPlatforms(w,index)
 w.stationObjects={};w.platformObjects={};w.sequence={};w.ferryByAfter={}
 for fi,f in ipairs(w.ferries)do w.ferryByAfter[f.stationAfter]=fi end
 for i,q in ipairs(w.stations)do
  local p=point(q);local pad=visual.Disc(w.id.." · 稳定停靠台 "..i,p,w.diameter)
  w.stationObjects[i]=pad
  local ferryIndex=w.ferryByAfter[i]
  if ferryIndex then w.sequence[#w.sequence+1]={kind="ferry",index=ferryIndex}end
  w.sequence[#w.sequence+1]={kind="station",index=i}
 end
 for i,f in ipairs(w.ferries)do
  local p=point(f.from);local pad=visual.Disc(w.id.." · 可承载移动圆盘 "..i,p,w.diameter)
  local handle,why=mechanisms.CreateMovingPlatform({id=f.id,from=p,to=point(f.to),travelSeconds=f.travelSeconds,
   dwellSeconds=f.dwellSeconds,supportDistance=.20},
   {solid=pad.solid.transform,visual=pad.visual.transform,collider=pad.collider})
  if not handle then error(why)end
  local record={handle=handle,step=index,config=f,pad=pad,ride=0,totalRide=0,boarded=false,completed=false,enabled=false}
  w.platformObjects[i]=record;s.platforms[#s.platforms+1]=record
  if (f.minRide or 0)>0 then
   w.crossing=record
   for j,step in ipairs(w.sequence)do if step.kind=="ferry"and step.index==i then record.sequence=j end end
   local axis=direction(point(f.from),point(f.to));local right=V3(axis.z,0,-axis.x)
   for k=0,8 do
    local p=V3.Lerp(point(f.from),point(f.to),k/8)
    for _,side in ipairs({-1,1})do
     visual.Model("lane",f.id.." · 星线航迹 "..k.."/"..side,p+right*(side*w.diameter*.57)-V3(0,.09,0),.08,.034,.36,yaw(axis),false)
    end
   end
  end
  local t=direction(point(w.stations[1]),point(w.stations[#w.stations]))
  local right=V3(t.z,0,-t.x)
  for _,endPoint in ipairs({f.from,f.to})do
   visual.Model("lane",f.id.." · 行程刻度",point(endPoint)+right*(w.diameter*.52)+V3(0,.04,0),.22,.035,.46,yaw(t),false)
  end
 end
 local t=direction(point(w.stations[1]),point(w.stations[#w.stations]))
 local right=V3(t.z,0,-t.x)
 for j,step in ipairs(w.sequence)do
  local reward=w.discRewards[j]
  if reward then
   local moving=step.kind=="ferry"
   local pad=moving and w.platformObjects[step.index].pad or w.stationObjects[step.index]
   local offset=right*(j%4==0 and 1.14 or j%4==2 and -1.14 or 0)
   addStar(w.id.."/"..reward,pad.solid.transform.position+offset+V3(0,j%4==3 and 2.14 or 1.04,0),index,moving and pad.solid.transform or nil)
  end
 end
end
local function buildRoof(w,index)
 buildPath(w,"bridge");w.obstacles={}
 for i,at in ipairs(w.hurdles or {})do
  local p,t=curve(w,at,0)
  local ob=visual.Model("hazard_low",w.id.." · 星纹低屏障 "..i,p,3.35,.40,.32,yaw(t),false)
  visual.MarkHazard(ob,3.35,.40,.32,false)
  local c=ob.object:AddComponent(typeof(U.BoxCollider));c.size=V3(3.35,.40,.32);c.center=V3(0,.20,0)
 end
 for i=1,math.floor(w.length/3)do
  local at=i*3;local p=curve(w,at,0);local lift=1.05
  for _,g in ipairs(w.hurdles or {})do if math.abs(g-at)<2 then lift=1.55 end end
  addStar(w.id.."/"..i,p+V3(0,lift,0),index)
 end
end
local function flightTime(from,to,vy)
 return (vy+math.sqrt(vy*vy+44*(from.y-to.y)))/22
end
local function buildFlight(w,index)
 local a,b=point(w.from),point(w.to)
 if w.parachute then
  visual.CreateParachute(self.transform)
  w.landingGuide=visual.Model("platform","丽虹桥 · 星光着陆纹章",b-V3(0,.025,0),4.6,.035,4.6,75,false)
  w.duration=w.vy/22+(a.y+w.vy*w.vy/44-b.y)/(w.parachute.descentSpeed or 2)
 else w.duration=flightTime(a,b,w.vy)end
 local t=direction(a,b);local right=V3(t.z,0,-t.x)
 w.pad=visual.Model("bounce",w.title.." · 飞跃星台",a-V3(0,.18,0),4.0,.18,4.0,yaw(t),false)
 visual.Flat(w.id.." · 起跳安全碰撞",a,4.0,4.0,"bridge")
 if w.fragment then visual.Flat(w.id.." · 碎片后接续落脚面",b,5.4,5.2,"track")end
 w.portal=visual.CampusGateway(w.title.." · 主动飞跃星门",a-t*.64,t,4.25)
 if w.fragment then
  local time=w.fragment.time;local ratio=time/w.duration
  local at=a+(b-a)*ratio;at.y=a.y+w.vy*time-11*time*time+1.05
  at=at+right*w.fragment.lateral;w.fragment.point=at
  w.fragment.object=visual.Model("fragment","第二块金蓝星图核心 · 唯一正式碎片",at-V3(0,.54,0),.9,1.08,.9,0,true)
 end
 local beats={.13,.16,.19,.36,.39,.42,.59,.62,.65,.80,.83}
 for lane=-1,1 do for i,ratio in ipairs(beats)do
  -- Preserve the original reward keys omitted around the formal fragment.
  local oldTime=w.duration*i/12
  local old=a+(b-a)*(i/12)+right*lane*1.8
  old.y=a.y+w.vy*oldTime-11*oldTime*oldTime+1
  if not w.fragment or (old-w.fragment.point).magnitude>1.7 then
   local time=w.duration*ratio
   local p=a+(b-a)*ratio
   p.y=a.y+w.vy*time-11*time*time+1
   if w.parachute then
    local peakTime=w.vy/22
    local y=time<peakTime and p.y or a.y+w.vy*w.vy/44-(time-peakTime)*w.parachute.descentSpeed+1
    local c=point(w.parachute.control)
    p=a*(1-ratio)^2+c*(2*ratio*(1-ratio))+b*ratio*ratio;p.y=y
   end
   local drift=.27*math.sin((i%3)*math.pi/2+lane)
   p=p+right*(lane*1.8+drift)
   if w.fragment and (p-w.fragment.point).magnitude<1.25 then p=p-t*1.4 end
   addStar(w.id.."/air/"..lane.."/"..i,p,index)
  end
 end end
end
local function closeCamera()
 if s.actions then s.actions.SetMovementCamera(nil)end
 if s.camera then U.Object.Destroy(s.camera.gameObject);s.camera=nil end
 if s.host then s.host.SetCamera(nil)end
end
local function cameraTick(dt,st)
 if not s.active then return end
 if s.complete and s.age>.8 then closeCamera();return end
 local base=CS.DouyinCameraService.GetCamera();if not base then return end
 if not s.camera then
  local o=U.GameObject("第二段 · 平滑屋顶跟随镜头");o.transform:SetParent(visual.GetRoot(),true)
  s.camera=o:AddComponent(typeof(U.Camera));s.camera:CopyFrom(base);s.camera.depth=base.depth+8
  s.camera.transform.position=base.transform.position;s.camera.transform.rotation=base.transform.rotation
 end
 local w=current();local p=s.actor.position;local target,look,fov
 if s.mode=="FLIGHT"and w.parachute then
  local t=direction(s.flightOrigin,point(w.to));local open=s.parachuteDeployed==true
  target=p-t*(open and 11.5 or 10.5)+V3(0,open and 6.8 or 5.8,0)
  look=V3.Lerp(p+V3(0,2.2,0),point(w.to)+V3(0,.5,0),open and .20 or .12);fov=open and 65 or 69
 elseif s.mode=="FLIGHT"then
  local t=direction(s.flightOrigin,point(w.to))
  target=p-t*8.5+V3(0,4.6,0);look=V3.Lerp(p+V3(0,1.05,0),point(w.to)+V3(0,.8,0),.13);fov=68
 elseif s.mode=="RUNNER"or s.mode=="ALIGN_RUN"or s.mode=="BRIDGE"then
  local _,t=curve(w,s.progress or 0,0)
  target=p-t*6.8+V3(0,4,0);look=p+t*4.2+V3(0,1.05,0);fov=65
 elseif s.mode=="PLATFORMS"then
  local heading=direction(point(w.stations[1]),point(w.stations[#w.stations]))
  target=p-heading*5.7+V3(0,3.4,0);look=p+heading*3.0+V3(0,1.1,0);fov=61
 elseif s.complete then target=base.transform.position;look=p+V3(0,1.12,0);fov=58
 else
  local heading=CS.DouyinCameraService.GetYaw()*math.pi/180
  local t=V3(math.sin(heading),0,math.cos(heading))
  target=p-t*6.0+V3(0,3.65,0);look=p+V3(0,1.2,0)+t*1.8;fov=61
 end
 s.actions.SetMovementCamera(s.mode=="PLATFORMS" and s.camera or nil)
 local k=1-math.exp(-dt*6.5)
 s.camera.transform.position=s.actions.ResolveFollowCamera(p+V3(0,.92,0),s.camera.transform.position,target,k)
 s.camera.transform.rotation=U.Quaternion.Slerp(s.camera.transform.rotation,U.Quaternion.LookRotation(look-s.camera.transform.position,V3.up),k)
 s.camera.fieldOfView=s.camera.fieldOfView+(fov-s.camera.fieldOfView)*k;s.actions.KeepFollowSubject(s.camera,p+V3(0,.89,0));s.host.SetCamera(s.camera)
end
local function nextDirection(w,p)
 if w.curve then local _,t=curve(w,0,0);return t end
 if w.kind=="bridge"or w.kind=="flight"then return direction(point(w.from),point(w.to))end
 if w.stations then return direction(point(w.stations[1]),point(w.stations[2]))end
 return s.guide.t.forward
end
local function supportMotion(dt,st)
 if not s.active or s.complete or s.mode=="RECOVER"then return V3.zero,V3.zero,false end
 local contact={feetWorld=point(st.position),grounded=st.grounded,verticalSpeed=st.verticalSpeed,
  radius=st.colliderRadius,ignoreCollider=function(c)return s.actions.OwnsCollider(c)end}
 local selected,receipt
 for _,r in ipairs(s.platforms)do
  if r.step==s.index and r.enabled then
   local supported,info=mechanisms.PreviewSupport(r.handle,contact)
   if supported and (not receipt or info.distance<receipt.distance)then selected=r;receipt=info end
  end
 end
 for _,b in ipairs(s.bridges)do if b.step==s.index then
  local state,why=mechanisms.TickBridge(b.bridge,dt,false);if not state then error(why)end
 end end
 for _,r in ipairs(s.platforms)do if r.step==s.index and r.enabled then
  local delta,why=mechanisms.TickPlatform(r.handle,dt,false);if not delta then error(why)end
 end end
 mechanisms.SyncPlatforms()
 if selected then
  local delta,supported=mechanisms.CarryForPlayer(selected.handle,receipt)
  if supported then
   gameAudio("PlatformRide",selected.pad.solid.transform.position);selected.boarded=true;selected.ride=selected.ride+delta.magnitude;selected.totalRide=selected.totalRide+delta.magnitude
   if (selected.config.minRide or 0)>0 then
    local f=selected.handle.fraction
    if not selected.boardFraction and f<=selected.config.boardingFraction then
     selected.boardFraction=f;selected.boardTime=s.time;selected.mounted=true;selected.signedRide=0
     selected.boardFeet=point(st.position);selected.axis=(point(selected.config.to)-point(selected.config.from)).normalized
     if style.CompleteActionCue then style.CompleteActionCue("ferry_board")end
    end
    if selected.boardFraction then
     -- Count only the signed native displacement that will actually be applied
     -- to this supported actor; an empty ferry trip never earns travel.
     selected.signedRide=selected.signedRide+V3.Dot(delta,selected.axis)
     selected.netRide=math.max(selected.netRide or 0,selected.signedRide)
     selected.passengerTravel=math.max(selected.passengerTravel or 0,V3.Dot(point(st.position)-selected.boardFeet,selected.axis))
     if f>=selected.config.exitFraction and selected.netRide>=selected.config.minRide then selected.canDepart=true end
    end
   end
   s.carryFrames=(s.carryFrames or 0)+1;s.carryDistance=(s.carryDistance or 0)+delta.magnitude
   return delta,selected.handle.velocity,true
  end
 end
 return V3.zero,V3.zero,false
end
function Initialize(actor,guide,actions,firstStage,host)
 if s.ready then return true end
 if s.building then s.error="stage2-initialization-interrupted; see owner diagnostics";return false end
 if not scope then s.error=tostring(scopeError);return false end
 local cfg=scope:GetScript("campus-stage-two-plan.lua")
 visual=scope:GetScript("campus-stage-two-visuals.lua");mechanisms=scope:GetScript("campus-stage-two-mechanisms.lua")
 if not cfg or not visual or not mechanisms then s.waiting="stage2-module-bindings";return false end
 local shared=firstStage.GetTraversalResources();if not shared then return false end
 local layer=U.GameObject.Find("丽娃星图 · 第二段星光场景")
 local new=layer and layer.transform:Find("第二段星光模型模板")
 if not new then s.waiting="stage2-paid-art-layer";return false end
 local templates={};for k,v in pairs(shared.templates)do templates[k]=v end
 for _,key in ipairs({"fragment","gate","bridge"})do templates[key]=new:Find(key);if not templates[key]then s.waiting="stage2-paid-model:"..key;return false end end
 s.actor=actor;s.guide=guide;s.actions=actions;s.first=firstStage;s.host=host;plan=cfg.GetPlan()
 style=scope:GetScript("campus-starlight-polish.lua");if not style then s.waiting="star-polish-module";return false end
 s.building=true;visual.Initialize(self.transform,templates,shared.energy,style)
 s.starVisual=style.NewPool(function(...)return visual.Model(...).object end,visual.GetRoot(),{pulse=visual.Pulse,hoverEffect=shared.energy and shared.energy.core,camera=function()return s.camera or CS.DouyinCameraService.GetCamera()end})
 for index,w in ipairs(plan.steps)do
  if w.kind=="runner"then buildRunner(w,index)
  elseif w.kind=="bridge"then buildBridge(w,index)
  elseif w.kind=="platforms"then buildPlatforms(w,index)
  elseif w.kind=="roof"then buildRoof(w,index)
  elseif w.kind=="flight"then buildFlight(w,index)end
 end
 s.washPatches=0;for _,q in ipairs(plan.roofWashes or {})do visual.RoofWash(q.id,q.vertices,q.indices);s.washPatches=s.washPatches+1 end
 local ui,uiError=visual.CreateUI({start=function()StartCurrent()end,left=function()SetLane(s.lane-1)end,
  right=function()SetLane(s.lane+1)end,jump=function()actions.RequestJump()end})
 if not ui then error(uiError)end
 visual.SetActive(false);s.ready=true;s.building=false;s.error="";s.waiting=nil;return true
end
enterStep=function(index)
 s.index=index;s.progress=0;s.lane=0;s.laneOffset=0;s.cursor=1;s.outsideAge=0;s.attemptStart=s.time;s.lastDiscFloor=nil
 s.laneStickArmed=math.abs(s.actions.GetTraversalInput().x)<.30
 local w=current();if not w then finish();return end
 local p=s.actor.position;local tangent=nextDirection(w,p)
 local start=w.curve and point(w.curve[1])or w.from and point(w.from)or point(w.stations[1])
 checkpoint(w.id.."/start",start,tangent)
 if w.kind=="runner"then
  s.progress=nearestProgress(w,p);s.actions.BeginTraversal("runner")
  local _,t=curve(w,s.progress,0);s.actions.SetTraversalMotion(t.x*w.speed,t.z*w.speed,yaw(t))
  mode("RUNNER")
 elseif w.kind=="bridge"then
  mechanisms.ResetBridge(w.bridge);s.progress=nearestProgress(w,p);s.actions.BeginTraversal("runner");mode("BRIDGE")
 elseif w.kind=="platforms"then
  s.actions.EndTraversal(true);CS.DouyinCameraService.SetYaw(yaw(tangent));w.touched={}
  for _,r in ipairs(w.platformObjects)do mechanisms.ResetPlatform(r.handle,{endpoint=r.config.startAt or "from"});r.enabled=w.continuous==true;r.ride=0;r.boarded=false;r.completed=false end
  mode("PLATFORMS")
 else
  s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Idle");s.actions.SetTraversalMotion(0,0,yaw(tangent))
  if w.portal then visual.SetVisible(w.portal,true)end
  s.flightInputReleased=false;mode("READY")
 end
 notice(w.kind=="platforms"and (w.crossing and "前方断层 · 在岸边等渡盘靠近。"or "高低星盘 · 向前单跳。")
  or w.kind=="flight"and (w.fragment and "前方出现了星图碎片。"or "目标 · 丽虹桥")
  or "沿屋顶前进。",1.5)
end
advance=function()
 s.finishedSteps=s.finishedSteps or {};s.finishedSteps[#s.finishedSteps+1]=current().id
 enterStep(s.index+1)
end
function StartCurrent()
 if not s.ready or s.actions.GetState().paused then return false end
 if not s.active then
  if not s.available or (s.offerAge or 0)<.7 or distance(s.actor.position,point(plan.start))>3.2 then return false end
  if not s.first.HandOffToSecondStage()then return false end
  s.active=true;s.baseScore=s.first.GetSharedScore();s.time=0;s.age=0
  s.actions.SetSupportMotionProvider(supportMotion);visual.SetActive(true);enterStep(1);return true
 end
 if s.mode~="READY"or s.age<.35 then return false end
 local w=current();if w.kind~="flight"then return false end
 if distance(s.actor.position,point(w.from))>2.8 or not s.actions.GetState().grounded then return false end
 s.actions.BeginTraversal("runner");mode("ALIGN_FLIGHT");s.attemptStart=s.time
 if s.checkpoint then s.checkpoint.clock=s.time end;return true
end
function SetLane(lane)
 if s.mode~="RUNNER"then return false end
 s.lane=laneAt(current(),s.progress)>0 and clamp(math.floor(lane),-1,1)or 0;s.laneChanges=(s.laneChanges or 0)+1;return true
end
recover=function(reason,cp,runnerBack)
 if s.mode=="RECOVER"then return end
 cp=cp or s.checkpoint
 s.retrySeconds=s.retrySeconds+math.max(0,s.time-(cp.clock or s.attemptStart or s.time))
 s.resume={checkpoint=cp,kind=current().kind,runnerBack=runnerBack,placed=false}
 s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Stumble");s.actions.SetTraversalMotion(0,0,cp.yaw)
 s.recoveries[#s.recoveries+1]={reason=reason,step=current().id,id=cp.id,score=s.score,total=s.first.GetSharedScore(),point=plain(cp.p),runnerBack=runnerBack}
 mode("RECOVER");notice(reason.." · 就近恢复，已有积分与碎片保留。",2.8)
end
local function beginFlight(w)
 local from=s.actor.position;local to=point(w.to);local duration=flightTime(from,to,w.vy)
 local velocity=(to-from)/duration
 if w.parachute then local total=w.vy/22+(from.y+w.vy*w.vy/44-to.y)/w.parachute.descentSpeed;local c=point(w.parachute.control);velocity=(c-from)*2/total;velocity.y=0 end
 if math.abs(velocity.x)>20 or math.abs(velocity.z)>20 then error("stage2-flight-outside-native-velocity-contract")end
 local ok,why=s.actions.LaunchTraversal(velocity.x,w.vy,velocity.z)
 if not ok then return false,why end
 s.flightOrigin=from;s.flightDuration=duration;s.flightRight=V3(direction(from,to).z,0,-direction(from,to).x)
 s.flownOffset=0;s.parachuteDeployed=false;s.glideOffset=0;s.parachuteOpenAge=0;s.parachutePeak=nil
 s.flights=s.flights+1;mode("FLIGHT");visual.Pulse(from,w.parachute and 1.05 or .6);return true
end
local function obstaclesTick(w,st)
 for _,q in ipairs(w.cues or {})do style.UpdateCue(q.cue,s.camera or CS.DouyinCameraService.GetCamera(),q.s>s.progress and q.s-s.progress<16,s.time)end
 local p=s.actor.position
 for _,o in ipairs(w.obstacles)do
  local at=o.p
  if o.kind=="moving"then at=o.p+o.right*(.20*math.sin(s.time*.60+o.phase));o.object.transform.position=at end
  if s.mode=="RUNNER"then
   local d=p-at;local along=U.Vector3.Dot(d,o.tangent);local across=math.abs(U.Vector3.Dot(d,o.right))
   local feet=p.y-o.p.y
   local overlap=math.abs(along)<o.depth*.5+.54 and across<.53+.52
   local hit=overlap and (o.kind~="low"or along<.04 and feet<.28)
   if hit then
    s.collisions=s.collisions+1
    local back=math.max(0,o.s-3.15);local safe,t=curve(w,back,s.lane*w.laneWidth)
    recover("碰到星光障碍",{id=w.id.."/before-gate-"..o.group,p=safe+V3(0,.035,0),yaw=yaw(t),clock=s.safeRunnerAt or s.attemptStart,index=s.index},back)
    return
   end
  end
 end
end
local function starsTick(dt)
 local p=s.actor.position;local visible={}
 for _,star in ipairs(s.stars)do
  if star.index==s.index and not s.collected[star.id]and (not star.part or star.part.visible)then
   local at=star.attachment and star.attachment.position+star.offset or star.p
   if distance(p,at)<48 then
    if s.mode~="RECOVER"and (p+V3(0,1.0,0)-at).magnitude<.96 then
     if s.first.AwardSharedStar(star.id)then
      s.collected[star.id]=true;s.score=s.score+1;s.lastStar=star.id
      style.Pickup(s.starVisual,star.id,at,s.time)
     end
    else visible[#visible+1]={star=star,p=at}end
   end
  end
 end
 table.sort(visible,function(a,b)return (a.p-p).sqrMagnitude<(b.p-p).sqrMagnitude end)
 local entries={};for i=1,math.min(32,#visible)do entries[#entries+1]={id=visible[i].star.id,p=visible[i].p}end
 style.Draw(s.starVisual,entries,s.time);style.Tick(s.starVisual,s.time,p)
end
local function runnerTick(dt,w,st,input)
 local stick=math.abs(input.x)
 if stick<.30 then s.laneStickArmed=true end
 if input.left or input.right then
  SetLane(s.lane+(input.right and 1 or -1))
  s.laneStickArmed=false
 elseif s.laneStickArmed and stick>.58 then
  SetLane(s.lane+(input.x>0 and 1 or -1))
  s.laneStickArmed=false
 end
 local speed=w.speed
 if w.boost and s.progress>=w.boost.from and s.progress<w.boost.to then speed=w.boost.speed end
 if input.touch then speed=speed*(1+input.forward*.16)end
 local remaining=w.length-s.progress
 if remaining<4 then speed=1.65+(speed-1.65)*clamp(remaining/4,0,1)end
 s.runnerSeconds=(s.runnerSeconds or 0)+dt;s.progress=math.min(w.length,s.progress+speed*dt)
 local merge=clamp((w.length-s.progress)/2.4,0,1)
 local spacing=laneAt(w,s.progress);if spacing==0 then s.lane=0 end
 s.laneOffset=s.laneOffset+(s.lane*spacing*merge-s.laneOffset)*(1-math.exp(-dt*10))
 local target,t=curve(w,s.progress,s.laneOffset);local d=target-s.actor.position;d.y=0
 local right=V3(t.z,0,-t.x)
 local v=t*((remaining>0 and speed or 0)+clamp(U.Vector3.Dot(d,t)*2,-1.8,1.8))+right*clamp(U.Vector3.Dot(d,right)*4,-3,3)
 if v.magnitude>8.5 then v=v.normalized*8.5 end
 s.actions.SetTraversalMotion(v.x,v.z,yaw(t));obstaclesTick(w,st)
 if s.mode~="RUNNER"then return end
 if s.progress>=w.length and distance(s.actor.position,target)<1.0 then
  s.actions.EndTraversal(true);advance()
 elseif distance(s.actor.position,target)>math.max(3.6,(widthAt(w,s.progress)or 5)*.55)then
  local gate
  for _,g in ipairs(w.gates)do if g.s>s.progress-2 then gate=g;break end end
  local back=math.max(0,(gate and gate.s or s.progress)-3.15);local safe,t=curve(w,back,0)
  recover("跑道上暂时失去平衡",{id=w.id.."/runner-safe",p=safe+V3(0,.035,0),yaw=yaw(t),index=s.index,clock=s.safeRunnerAt or s.attemptStart},back)
 else
  local clear=true;for _,g in ipairs(w.gates)do if math.abs(g.s-s.progress)<2 then clear=false end end
  if clear then s.safeRunnerAt=s.time end
 end
end
local function bridgeTick(w,st,dt)
 local p=s.actor.position;s.progress=math.min(w.length,s.progress+w.speed*dt)
 local target,t=curve(w,s.progress,0);local d=target-p;d.y=0
 local v=d/math.max(.01,dt);if v.magnitude>6.5 then v=v.normalized*6.5 end
 s.actions.SetTraversalMotion(v.x,v.z,yaw(t))
 for i,part in ipairs(w.parts)do
  if part.collider.enabled and st.grounded and distance(p,part.mid)<1.7 and math.abs(p.y-part.mid.y)<.42 then
   local stable=false;for _,k in ipairs(w.stableIndices)do if k==i then stable=true end end
   if stable then checkpoint(w.id.."/stable-"..i,part.mid,direction(point(w.from),point(w.to)),{bridge=i})end
  end
 end
 if st.grounded and distance(p,point(w.to))<1.05 and math.abs(p.y-w.to.y)<.25 then advance()end
end
local function platformTick(w,st)
 local q=w.sequence[s.cursor];if not q then advance();return end
 if w.continuous then
  local crossing=w.crossing
  if crossing and not crossing.completed then
   if s.cursor==crossing.sequence and not crossing.mounted and style.OfferActionCue then style.OfferActionCue("ferry_board",s.falls)end
   if crossing.canDepart and s.cursor==crossing.sequence+1 and style.OfferActionCue then style.OfferActionCue("ferry_exit",s.falls)end
  end
  local collider,at=mechanisms.FindGround({feetWorld=s.actor.position,grounded=st.grounded,radius=st.colliderRadius,ignoreCollider=s.actions.OwnsCollider})
  -- The approach and the first disc share a plane. Both are valid support
  -- near the middle of the entry disc.
  if s.cursor==1 and st.grounded then
   local first=point(w.stations[1]);local delta=s.actor.position-first
   if math.abs(delta.y)<.14 and V3(delta.x,0,delta.z).sqrMagnitude<.88^2 then
    collider,at=w.stationObjects[1].collider,first
   end
  end
  if not collider then return end
  local goal=point(w.stations[#w.stations]);local tangent=nextDirection(w,goal)
  local delta=s.actor.position-goal;delta.y=0;local right=V3(tangent.z,0,-tangent.x)
  -- A valid running jump can land directly on the connected real roof.
  -- Do not force the player to turn back to a decorative terminal disc.
  if (not crossing or crossing.completed)and s.cursor>=#w.sequence-3 and math.abs(s.actor.position.y-goal.y)<.32
   and distance(s.actor.position,goal)<5.2 and U.Vector3.Dot(delta,tangent)>-1.2
   and math.abs(U.Vector3.Dot(delta,right))<3.0 then advance();return end
  for i,step in ipairs(w.sequence)do
   local pad=step.kind=="station"and w.stationObjects[step.index]or w.platformObjects[step.index].pad
   if collider==pad.collider and i>=s.cursor then
    if crossing and not crossing.completed then
     if i==crossing.sequence and not crossing.mounted then return end
     if i>crossing.sequence then
      if i~=crossing.sequence+1 or not crossing.canDepart then return end
      crossing.completed=true;crossing.exitTime=s.time;gameAudio("Sound","platform_end",at);gameAudio("Sound","long_jump",at)
      if style.CompleteActionCue then style.CompleteActionCue("ferry_exit")end
     end
    end
    -- Only a real landing changes the guide/checkpoint; helper discs have no score.
    gameAudio("Sound","disc_land",at);w.touched[tostring(i)]=true;s.cursor=i+1;s.lastDiscFloor=at.y
    if step.kind=="station"then checkpoint(w.id.."/stable-disc/"..i,pad.solid.transform.position,nextDirection(w,at),{cursor=i+1})
    else local r=w.platformObjects[step.index];if r~=crossing then r.completed=true end end
    if s.cursor>#w.sequence then advance()end
    return
   end
  end
  return
 end
 if q.kind=="station"then
  local at=point(w.stations[q.index])
  if st.grounded and distance(s.actor.position,at)<1.25 and math.abs(s.actor.position.y-at.y)<.25 then
   local tangent=q.index<#w.stations and direction(at,point(w.stations[q.index+1]))or s.guide.t.forward
   checkpoint(w.id.."/dock-"..q.index,at,tangent,{cursor=s.cursor+1})
   s.cursor=s.cursor+1
  end
 else
  local r=w.platformObjects[q.index];r.enabled=true
  if r.boarded and r.ride>=r.config.minRide and r.handle.fraction>=.62 then
   r.completed=true;s.cursor=s.cursor+1
   notice("平台已靠近下一处稳定台，继续向前。",2)
  end
 end
end
local function roofTick(w,st,dt)
 local q=w.points[s.cursor];if not q then advance();return end
 local p=s.actor.position;local goal=point(q)
 if st.grounded and distance(p,goal)<1.5 and math.abs(p.y-goal.y)<.30 then
  local tangent=s.cursor<#w.points and direction(goal,point(w.points[s.cursor+1]))or s.guide.t.forward
  checkpoint(w.id.."/roof-"..s.cursor,goal,tangent,{cursor=s.cursor+1});s.cursor=s.cursor+1
 end
end
local function bridgeLandingSafe(p)
 local landing=plan.bridgeLanding
 if math.abs(p.y-landing.surfaceY)>.30 then return false end
 local sign=nil
 for i,a in ipairs(landing.polygon)do
  local b=landing.polygon[i%#landing.polygon+1];local dx,dz=b[1]-a[1],b[2]-a[2]
  local cross=dx*(p.z-a[2])-dz*(p.x-a[1]);local edge=math.abs(cross)/math.sqrt(dx*dx+dz*dz)
  if edge<.80 then return false end
  local side=cross>0;if sign~=nil and sign~=side then return false end;sign=side
 end
 return true
end
local function parachuteTick(w,st,input,dt)
 local p=s.actor.position;local to=point(w.to);local forward=direction(s.flightOrigin,to)
 s.parachutePeak=math.max(s.parachutePeak or p.y,p.y)
 if not s.parachuteDeployed and s.age>.6 and st.verticalSpeed<=.30 then
  s.parachuteDeployed=true;gameAudio("Phase","two","CANOPY",p);s.parachuteOpenedAt=s.age;s.parachuteOpenedPosition=plain(p)
  s.actions.SetTraversalGlide(true,w.parachute.descentSpeed);visual.Pulse(p+V3(0,2.3,0),.65)
  notice("星光翼伞已展开 · A / D 轻微调整，桥面自动辅助着陆",3)
 end
 local total=w.vy/22+(s.flightOrigin.y+w.vy*w.vy/44-to.y)/w.parachute.descentSpeed
 local peakFraction=(w.vy/22)/total
 local u=clamp(s.age/total,0,peakFraction);local du=1/total
 local v
 if s.parachuteDeployed then
  s.parachuteOpenAge=s.parachuteOpenAge+dt
  local height=math.max(0,p.y-to.y)
  local limit=math.min(w.parachute.maxOffset,math.max(0,(height-.3)*.30))
  s.glideOffset=clamp(s.glideOffset+input.x*w.parachute.lateralSpeed*dt,-limit,limit)
  -- The surveyed quadratic air corridor clears both buildings and visible tree crowns.
  local span=math.max(.1,(s.parachutePeak or p.y)-to.y)
  u=peakFraction+(1-peakFraction)*(1-clamp(height/span,0,1))
  du=(1-peakFraction)*math.max(0,-st.verticalSpeed)/span
  if height<2.5 then s.landingAssist=(s.landingAssist or 0)+math.abs(s.glideOffset)*dt end
  visual.UpdateParachute(p,yaw(forward),clamp(s.parachuteOpenAge/w.parachute.openSeconds,0,1),input.x,s.actions)
 end
 local c=point(w.parachute.control)
 local goal=s.flightOrigin*(1-u)^2+c*(2*u*(1-u))+to*u*u+s.flightRight*(s.glideOffset or 0)
 local derivative=(c-s.flightOrigin)*(2*(1-u))+(to-c)*(2*u);derivative.y=0
 local correction=goal-p;correction.y=0
 v=derivative*du+correction*2.6
 if not s.parachuteDeployed then v=v+s.flightRight*input.x*.65 end
 if v.magnitude>18 then v=v.normalized*18 end
 s.actions.SetTraversalMotion(v.x,v.z,yaw(forward))
 if st.grounded and s.age>.65 then
  if s.parachuteDeployed and bridgeLandingSafe(p)then
   s.parachuteLanding=plain(p);s.parachuteGrounded=true;s.actions.SetTraversalGlide(false,2)
   visual.DissolveParachute();finish()
  else visual.HideParachute();recover("飞跃尚未落到丽虹桥安全桥面")end
 elseif p.y<to.y-1.1 or s.age>w.parachute.maxFlightSeconds then
  visual.HideParachute();recover("偏离丽虹桥，回到屋顶飞跃装置")
 end
end
local function flightTick(w,st,input,dt)
 if w.parachute then parachuteTick(w,st,input,dt);return end
 local p=s.actor.position;local to=point(w.to);local flat=to-s.flightOrigin;flat.y=0
 local ratio=clamp(s.age/s.flightDuration,0,1)
 local expected=s.flightOrigin+flat*ratio;s.flownOffset=U.Vector3.Dot(p-expected,s.flightRight)
 local velocity=flat/s.flightDuration+s.flightRight*input.x*4
 if w.fragment and not s.fragmentCollected then
  local at=w.fragment.point
  w.fragment.object.transform.position=at-V3(0,.54,0)+V3(0,.035*math.sin(s.time*2),0)
  w.fragment.object.transform.rotation=U.Quaternion.Euler(0,s.time*38,0)
  if not st.grounded and (p+V3(0,1.05,0)-at).magnitude<w.fragment.radius then
   s.fragmentCollected=true;gameAudio("Sound","fragment",s.actor.position);s.fragmentAwards=s.fragmentAwards+1;s.fragmentCollectedAt=s.time;if style.CompleteActionCue then style.CompleteActionCue("roof_leap")end
   w.fragment.object.object:SetActive(false);visual.Pulse(at,.75)
   notice("获得第二块星图碎片！后续屋顶路线已开放。",4)
  end
 end
 if ratio>.62 and (not w.fragment or s.fragmentCollected)then
  local correction=s.flightRight*clamp(-s.flownOffset*2.0,-2.4,2.4)
  velocity=velocity+correction;s.landingAssist=(s.landingAssist or 0)+correction.magnitude*dt
 end
 if ratio>.98 then
  local forward=flat.normalized
  velocity=forward*clamp(U.Vector3.Dot(to-p,forward)*2,-2,2)+s.flightRight*input.x*3.6
 end
 s.actions.SetTraversalMotion(velocity.x,velocity.z,yaw(flat))
 if st.grounded and s.age>.45 then
  if distance(p,to)<(w.final and 2.8 or 2.5)and math.abs(p.y-to.y)<.30 then
   if w.fragment and not s.fragmentCollected then
    s.missedFragments=(s.missedFragments or 0)+1;recover("错过星图核心，再试一次空中向右调整")
   elseif w.final then finish()
   else s.actions.EndTraversal(true);advance()end
  else recover("着陆位置未稳")end
 elseif p.y<to.y-1.4 or s.age>s.flightDuration+1.8 then recover(w.fragment and not s.fragmentCollected and "尚未触碰星图核心，再试一次"or "飞跃落点未稳")end
end
finish=function()
 if s.complete then return end
 s.finishedSteps=s.finishedSteps or {};s.finishedSteps[#s.finishedSteps+1]=current().id
 s.complete=true;s.finishedAt=s.time;s.normalSeconds=s.time-s.retrySeconds
 s.actions.EndTraversal();s.actions.SetSupportMotionProvider(nil)
 CS.DouyinCameraService.SetYaw(0)
 s.actions.PlayCollection("stage2-lihong-arrival")
 mode("BRIDGE_FREE");notice("第二段完成！已安全降落丽虹桥。",4)
 visual.Pulse(s.actor.position,.55)
end
local function uiTick(w)
 local active=s.active or s.available;local input=s.actions.GetTraversalInput()
 local goal,controls="",""
 if s.mode=="RUNNER"then goal=string.format("沿屋顶前进 · %d / %d 米",math.floor(s.progress),math.ceil(w.length))
 elseif s.mode=="BRIDGE"then goal="穿过断续星光桥。"
 elseif s.mode=="PLATFORMS"then goal=w.crossing and "搭乘渡盘前往对岸。"or "穿过高低星盘。"
 elseif s.mode=="FLIGHT"and w.parachute then goal="滑翔至丽虹桥。"
 elseif s.mode=="FLIGHT"then goal=w.fragment and not s.fragmentCollected and "拾取空中的星图碎片。"or "抵达对面屋顶。"
 elseif s.mode=="RECOVER"then goal="返回最近的安全点。"
 elseif s.mode=="READY"then
  goal=w.fragment and "向星图核心起飞。"or "准备起飞。"
  if w.fragment and s.flightInputReleased and style.OfferActionCue then style.OfferActionCue("roof_leap",s.missedFragments or 0)end
 elseif s.complete then goal="已抵达丽虹桥。"end
 local next=plan.steps[s.index+1]
 local nearFlight=s.mode=="RUNNER"and next and next.fragment and w.length-s.progress<12
 local hint=nearFlight or w.fragment and not s.fragmentCollected and (s.mode=="READY"or s.mode=="ALIGN_FLIGHT"or s.mode=="FLIGHT")
 local canStart=s.active and s.mode=="READY"and w.fragment~=nil
 visual.UpdateUI({active=active,offer=not s.active,title=w.title,goal=goal,controls=controls,score=s.score,total=s.first.GetSharedScore(),
  fragments=(s.host.GetOpeningFragmentCount()or 0)+(s.fragmentCollected and 1 or 0),notice=s.noticeUntil and s.time<s.noticeUntil and s.notice or "",
  canStart=canStart,startCaption=s.actions.HasTouchControls() and "点击起飞 · 按住右键收集碎片" or "W + D 起跳 · E / 点击也可出发",runner=s.mode=="RUNNER" and not s.actions.HasTouchControls(),complete=s.complete,
  flightHint=hint==true,flightApproach=nearFlight==true,flightAir=s.mode=="FLIGHT",forward=input.forward,side=input.x})
end
function Tick(dt)
 if not s.ready or s.followupActive then return end
 local st=s.actions.GetState();if st.paused then return end
 dt=clamp(dt,0,.1)
 if not s.active then
  local first=s.first.GetState()
  s.available=first.phase=="ROOFTOP_FREE"and first.complete
  if s.available then
   s.offerAge=(s.offerAge or 0)+dt;visual.SetActive(true)
   local input=s.actions.GetTraversalInput()
   if (s.offerAge or 0)>.8 and st.grounded and distance(s.actor.position,point(plan.start))<3.2 then StartCurrent()end
  end
  uiTick(plan.steps[1]);return
 end
 s.time=s.time+dt;s.age=s.age+dt;local w=current();local input=s.actions.GetTraversalInput()
 visual.Tick(dt)
 if s.complete then
  if s.age>.75 and not s.line1 then s.line1=true;s.host.Say(plan.endingLines[1],2.0);s.lines[#s.lines+1]=plan.endingLines[1]end
  if s.age>3.15 and not s.line2 then s.line2=true;s.host.Say(plan.endingLines[2],2.0);s.lines[#s.lines+1]=plan.endingLines[2]end
  if s.age>5.55 and not s.line3 then s.line3=true;s.host.Say(plan.endingLines[3],2.0);s.lines[#s.lines+1]=plan.endingLines[3]end
  if s.age>7.8 and not s.thirdStageNotified and s.time>=(s.thirdStageRetryAt or 0)then s.thirdStageRetryAt=s.time+.5;local ok,why=TryStartThirdStage();s.thirdStageNotified=ok==true;s.thirdStageError=ok and nil or tostring(why)end
  if s.followupActive then return end
 elseif s.mode=="READY"then
  if math.abs(input.x)<.25 then s.flightInputReleased=true end
  if w.final and s.age>.6 then StartCurrent()
  elseif input.confirm or s.flightInputReleased and s.age>.45 and input.x>.55 then StartCurrent()end
 elseif s.mode=="ALIGN_RUN"or s.mode=="ALIGN_FLIGHT"then
  local target=s.mode=="ALIGN_RUN"and point(w.curve[1])or point(w.from)
  local d=target-s.actor.position;d.y=0;local v=d.magnitude>.07 and d.normalized*math.min(2.7,d.magnitude*5)or V3.zero
  s.actions.SetTraversalMotion(v.x,v.z,yaw(nextDirection(w,target)))
  if d.magnitude<.10 and st.grounded then
   if s.mode=="ALIGN_FLIGHT"then beginFlight(w)else s.progress=0;mode("RUNNER")end
  end
 elseif s.mode=="RUNNER"then runnerTick(dt,w,st,input)
 elseif s.mode=="BRIDGE"then bridgeTick(w,st,dt)
 elseif s.mode=="PLATFORMS"then platformTick(w,st)
 elseif s.mode=="ROOF"then roofTick(w,st,dt)
 elseif s.mode=="FLIGHT"then flightTick(w,st,input,dt)
 elseif s.mode=="RECOVER"then
  local r=s.resume
  if s.age>.78 and not r.placed then
   r.placed=true;s.actions.EndTraversal();s.actions.WarpTo(r.checkpoint.p)
   CS.DouyinCameraService.SetYaw(r.checkpoint.yaw)
   s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Idle")
   s.actions.SetTraversalMotion(0,0,r.checkpoint.yaw)
   if r.kind=="platforms"then
    s.cursor=r.checkpoint.extra and r.checkpoint.extra.cursor or 1
    for _,f in ipairs(w.platformObjects)do
     mechanisms.ResetPlatform(f.handle,{endpoint=f.config.startAt or "from"});f.ride=0;f.boarded=false;f.enabled=w.continuous==true
     if f.sequence and s.cursor<=f.sequence+1 then
      f.mounted=false;f.completed=false;f.canDepart=false;f.boardFraction=nil;f.netRide=0;f.passengerTravel=0;f.boardTime=nil;f.exitTime=nil
     end
    end
   elseif r.kind=="bridge"then mechanisms.ResetBridge(w.bridge)
   elseif r.kind=="roof"then s.cursor=r.checkpoint.extra and r.checkpoint.extra.cursor or 1 end
  end
  if s.age>1.25 then
   s.retrySeconds=s.retrySeconds+s.age;s.checkpoint.clock=s.time;s.attemptStart=s.time
   if r.kind=="runner"then s.progress=r.runnerBack or 0;s.actions.BeginTraversal("runner");mode("RUNNER")
   else
    s.actions.EndTraversal()
    if r.kind=="flight"then
     if w.portal then visual.SetVisible(w.portal,true)end
     s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Idle");s.flightInputReleased=false;mode("READY")
    elseif r.kind=="bridge"then s.progress=nearestProgress(w,s.actor.position);s.actions.BeginTraversal("runner");mode("BRIDGE")
    elseif r.kind=="platforms"then mode("PLATFORMS")else mode("ROOF")end
   end
  end
 end
 if not s.complete and s.mode~="RECOVER"and s.mode~="FLIGHT"and s.checkpoint then
  local w=current();local p=s.actor.position
  local floor=math.min(s.checkpoint.p.y,s.lastDiscFloor or s.checkpoint.p.y)
  -- A descending ferry is a valid floor below the previous stable checkpoint.
  -- Keep the rescue checkpoint unchanged; measure falling against this leg.
  if w.kind=="platforms"then
   local q=w.sequence[s.cursor]
   if q and q.kind=="station"then floor=math.min(floor,point(w.stations[q.index]).y)
   elseif q then local r=w.platformObjects[q.index];floor=math.min(floor,point(r.config.from).y,point(r.config.to).y)end
  end
  s.fallReference=floor
  if p.y<floor-1.35 then s.falls=s.falls+1;recover("离开了安全屋顶或平台")end
 end
 if s.observedJumps and st.jumps>s.observedJumps then visual.Pulse(s.actor.position,.25)end
 if s.observedLandings and st.landings>s.observedLandings then visual.Pulse(s.actor.position,.3)end
 s.observedJumps=st.jumps;s.observedLandings=st.landings
 if not s.complete then starsTick(dt)else style.Draw(s.starVisual,{},s.time);style.Tick(s.starVisual,s.time,s.actor.position)end
 visual.Aura(s.actor.position,s.guide.t.forward);style.Ambient(s.starVisual,s.actor.position,s.guide.t.forward,true);cameraTick(dt,st)
 if s.time>=(s.uiAt or 0)then s.uiAt=s.time+.10;uiTick(current())end
end
function OwnsRescue()return s.active and not s.complete end
function GetRouteConfiguration()
 return {version=plan and plan.version,segment="02群贤堂楼顶→04河东食堂楼顶→07丽虹桥桥面",source="user final blue route, existing roof geometry",
  roofSequence=plan and plan.route,endpoint=plan and plan.plaza,nextStage=plan and plan.nextStage}
end
function GetState()
 local actorState=s.actions and s.actions.GetState()
 local count=0;for _ in pairs(s.collected)do count=count+1 end
 local recent={};for i=math.max(1,#s.history-7),#s.history do recent[#recent+1]=s.history[i]end
 local recentRecoveries={};for i=math.max(1,#s.recoveries-3),#s.recoveries do recentRecoveries[#recentRecoveries+1]=s.recoveries[i]end
 local rides={};for _,r in ipairs(s.platforms)do rides[#rides+1]={id=r.config.id,ride=r.ride,totalRide=r.totalRide,
  boarded=r.boarded,completed=r.completed,position=plain(r.handle.position),fraction=r.handle.fraction,
  mounted=r.mounted,canDepart=r.canDepart,netRide=r.netRide,passengerTravel=r.passengerTravel,boardFraction=r.boardFraction,boardTime=r.boardTime,exitTime=r.exitTime}end
 local w=current()
 return {ready=s.ready,building=s.building or false,waiting=s.waiting,error=s.error,available=s.available,active=s.active,mode=s.mode,index=s.index,
  step=w and w.id,kind=w and w.kind,formalPhase=w and w.formal,phaseAge=s.age,progress=s.progress,lane=s.lane,cursor=s.cursor,
  score=s.score,totalScore=s.first and s.first.GetSharedScore(),uniqueCollected=count,starsDefined=#s.stars,
  fragmentCollected=s.fragmentCollected,fragmentAwards=s.fragmentAwards,fragmentId=plan and plan.fragmentId,
  fragmentPoint=w and w.fragment and plain(w.fragment.point),missedFragments=s.missedFragments or 0,
  totalFragments=s.host and (s.host.GetOpeningFragmentCount()or 0)+(s.fragmentCollected and 1 or 0),
  checkpoint=s.checkpoint and {id=s.checkpoint.id,p=plain(s.checkpoint.p),yaw=s.checkpoint.yaw},
  collisions=s.collisions,falls=s.falls,fallReference=s.fallReference,recoveryCount=#s.recoveries,recoveries=recentRecoveries,flights=s.flights,
  platforms=rides,carryFrames=s.carryFrames or 0,carryDistance=s.carryDistance or 0,
  time=s.time,retrySeconds=s.retrySeconds,normalSeconds=s.normalSeconds,runnerSeconds=s.runnerSeconds,
  flownOffset=s.flownOffset,landingAssist=s.landingAssist,flightDuration=s.flightDuration,
  parachute={deployed=s.parachuteDeployed or false,openedAt=s.parachuteOpenedAt,openPosition=s.parachuteOpenedPosition,peak=s.parachutePeak,grounded=s.parachuteGrounded or false,landing=s.parachuteLanding,visual=visual and visual.GetParachuteState()},thirdStageStarted=s.thirdStageStarted or false,complete=s.complete,lines=s.lines,finishedSteps=s.finishedSteps,history=recent,
  trackWidth=current()and current().curve and widthAt(current(),s.progress),discTotal=current()and current().sequence and #current().sequence,washPatches=s.washPatches,automatic=s.mode=="RUNNER"or s.mode=="BRIDGE",laneSpacing=current()and current().curve and laneAt(current(),s.progress),position=actorState and actorState.position or (s.actor and plain(s.actor.position)),plaza=plan and plan.plaza,nextStage=plan and plan.nextStage,
  ordinaryVisuals=style and style.GetPoolState(s.starVisual),visual=visual and visual.GetState()}
end
function GetThirdStageEntry()
 local module=scope and scope:GetScript("campus-stage-three.lua");local currentState=module and type(module.GetState)=="function"and module.GetState()
 return {available=s.complete and s.age>7.8,entry=plan and plan.nextStage.entry,node="07",name="丽虹桥",module="campus-stage-three.lua",
  core=plan and plan.nextStage.core,implemented=currentState and currentState.ready==true or false}
end
function TryStartThirdStage()
 if not s.complete or s.age<7.8 or not bridgeLandingSafe(s.actor.position)then return false,"bridge-entry-not-ready"end
 local module=scope:GetScript("campus-stage-three.lua")
 if not module or type(module.StartFromBridge)~="function"then return false,"third-stage-module-not-in-project"end
 if s.thirdStageStarted then return false,"third-stage-already-started"end
 local called,ok,why=pcall(module.StartFromBridge,{entry=point(plan.nextStage.entry),score=s.first.GetSharedScore(),fragments=2,
  actor=s.actor,actions=s.actions,guide=s.guide,host=s.host,first=s.first,second=scope:GetScript("campus-stage-two.lua")})
 if not called then return false,tostring(ok)end
 if ok then s.thirdStageStarted=true end;return ok,why
end
function SetFollowupActive(enabled)
 s.followupActive=enabled==true
 if s.followupActive then closeCamera();visual.SetUIVisible(false);s.actions.SetSupportMotionProvider(nil)end
end
function GetMechanismState()
 return mechanisms and mechanisms.GetState()or {ready=false}
end
function OnDestroy()
 if style then style.Dispose(s.starVisual)end
 if s.actions then s.actions.SetSupportMotionProvider(nil)end
 closeCamera();if visual then visual.OnDestroy()end;s.active=false;s.ready=false
end
