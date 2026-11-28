---@id b41806d1-62c7-4d3e-8bed-dc935041a63e
---@sourceScriptId a230df0d-e0d8-44b5-821e-c6e053de9a34
---@referenceName campus-stage-two-mechanisms.lua
-- 第二段的断续桥与可承载移动平台。所有点、位移及探测距离均为 Unity 世界坐标/米。
-- 此普通脚本由第二段协调器通过 RuntimeScope.GetScript 取得；不创建角色、控制器或材质。
---@displayName 第二段断续桥与移动平台

local U=CS.UnityEngine
local V3=U.Vector3
local s={paused=false,bridges={},platforms={},bridgeIds={},platformIds={},dirtyPhysics=false,error=""}

local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function finite(v)return type(v)=="number" and v==v and v>-math.huge and v<math.huge end
local function number(v,fallback)return finite(v) and v or fallback end
local function vector(v)
 if not v or not finite(v.x) or not finite(v.y) or not finite(v.z) then return nil end
 return V3(v.x,v.y,v.z)
end
local function add(a,b)return V3(a.x+b.x,a.y+b.y,a.z+b.z)end
local function subtract(a,b)return V3(a.x-b.x,a.y-b.y,a.z-b.z)end
local function scale(a,f)return V3(a.x*f,a.y*f,a.z*f)end
local function square(a)return a.x*a.x+a.y*a.y+a.z*a.z end
local function plain(a)return a and {x=a.x,y=a.y,z=a.z} or nil end
local function smooth(v)v=clamp(v,0,1);return v*v*(3-2*v)end
local function stepSeconds(dt,maxStep)
 return finite(dt) and clamp(dt,0,maxStep) or 0
end
local function bridgeHandle(value)
 if type(value)=="string" then return s.bridgeIds[value] end
 if type(value)=="table" and s.bridgeIds[value.id]==value then return value end
 return nil
end
local function platformHandle(value)
 if type(value)=="string" then return s.platformIds[value] end
 if type(value)=="table" and s.platformIds[value.id]==value then return value end
 return nil
end
local function failure(reason)s.error=reason;return nil,reason end

local function bridgePhase(bridge,part)
 if part.stable then return {state="stable",alpha=1,warning=false,collider=true} end
 local at=(bridge.elapsed+part.phaseSeconds)%part.period
 if at<part.solidSeconds then
  return {state="solid",alpha=1,warning=false,collider=true,
   remaining=part.solidSeconds-at,untilDisappear=part.solidSeconds+part.warningSeconds-at,untilAppear=0}
 end
 if at<part.solidSeconds+part.warningSeconds then
  local age=at-part.solidSeconds
  -- 警告始终保留完整桥面；不以 renderer 关/开制造有碰撞的隐形帧。
  local pulse=.5+.5*math.cos(age*part.warningHz*math.pi*2)
  return {state="warning",alpha=part.warningMinAlpha+(1-part.warningMinAlpha)*pulse,
   warning=true,collider=true,remaining=part.warningSeconds-age,
   untilDisappear=part.warningSeconds-age,untilAppear=0}
 end
 local left=part.period-at
 return {state="hidden",alpha=0,warning=false,collider=false,remaining=left,untilDisappear=0,untilAppear=left}
end
local function applyBridgePart(bridge,part,nextState,force)
 local previous=part.current
 if not force and previous and previous.state==nextState.state
  and math.abs(previous.alpha-nextState.alpha)<.002 then
  part.current=nextState;return true
 end
 local cb=part.callbacks
 local ok,reason=pcall(function()
  cb.setVisual(nextState.alpha,nextState.warning,nextState.state,part.index)
  if force or not previous or previous.collider~=nextState.collider then
   cb.setCollider(nextState.collider,part.index)
  end
 end)
 if not ok then
  -- 回调属于装配层；失败会显式上报，并回滚最近一次完整的视觉/碰撞状态。
  local restore=previous or {alpha=1,warning=false,state="stable",collider=true}
  pcall(cb.setVisual,restore.alpha,restore.warning,restore.state,part.index)
  pcall(cb.setCollider,restore.collider,part.index)
  bridge.error="bridge-callback:"..part.id..":"..tostring(reason)
  bridge.faulted=true;s.error=bridge.error;return false,bridge.error
 end
 part.current=nextState;return true
end

-- config.segments 按唯一前进顺序填写；末段必定常驻，作为稳定安全台。
-- callbacks 是同序的 {setVisual,setCollider} 数组，也可给带末尾 index 的统一回调。
function CreateBridge(config,callbacks)
 config=config or {};callbacks=callbacks or {}
 local id=config.id or ("stage2-bridge-"..tostring(#s.bridges+1))
 if type(id)~="string" or id=="" or s.bridgeIds[id] then return failure("bridge-id-invalid-or-duplicate") end
 local segments=config.segments or {{id=id.."-safe",stable=true}}
 if type(segments)~="table" or #segments<1 then return failure("bridge-segments-required") end
 local bridge={id=id,elapsed=0,parts={},error="",faulted=false,
  maxTickSeconds=clamp(number(config.maxTickSeconds,.1),.001,.1)}
 local seen={}
 for i,item in ipairs(segments)do
  if type(item)~="table" then return failure("bridge-segment-must-be-table") end
  local partId=item.id or (id.."-"..tostring(i))
  if type(partId)~="string" or partId=="" or seen[partId] then return failure("bridge-segment-id-invalid-or-duplicate") end
  seen[partId]=true
  local cb=(callbacks.segments and callbacks.segments[i]) or callbacks[i] or callbacks
  if type(cb)~="table" or type(cb.setVisual)~="function" or type(cb.setCollider)~="function" then
   return failure("bridge-visual-and-collider-callbacks-required:"..partId)
  end
  local solid=number(item.solidSeconds,number(config.solidSeconds,4.8))
  local warning=number(item.warningSeconds,number(config.warningSeconds,1.4))
  local hidden=number(item.hiddenSeconds,number(config.hiddenSeconds,1.8))
  if solid<.35 or warning<.35 or hidden<.25 then return failure("bridge-cycle-too-short:"..partId) end
  bridge.maxTickSeconds=math.min(bridge.maxTickSeconds,warning/3)
  bridge.parts[i]={id=partId,index=i,stable=i==#segments or item.stable==true,
   stableForced=i==#segments and item.stable~=true,solidSeconds=solid,warningSeconds=warning,hiddenSeconds=hidden,
   period=solid+warning+hidden,
   phaseSeconds=number(item.phaseSeconds,number(config.phaseSeconds,0)+(i-1)*number(config.staggerSeconds,.62)),
   warningMinAlpha=clamp(number(item.warningMinAlpha,number(config.warningMinAlpha,.32)),.12,.8),
   warningHz=clamp(number(item.warningHz,number(config.warningHz,3)),1,5),callbacks=cb}
 end
 -- 先验证整组，再操作外部对象，避免半组配置错误仍启动机关。
 for _,part in ipairs(bridge.parts)do
  local ok,reason=applyBridgePart(bridge,part,bridgePhase(bridge,part),true)
  if not ok then return nil,reason end
 end
 s.bridges[#s.bridges+1]=bridge;s.bridgeIds[id]=bridge
 return bridge
end
function GetBridgeState(value)
 local bridge=bridgeHandle(value);if not bridge then return nil,"bridge-not-found" end
 local result={id=bridge.id,elapsed=bridge.elapsed,paused=s.paused or bridge.paused==true,healthy=not bridge.faulted,error=bridge.error,
  stableCount=0,solidCount=0,hiddenCount=0,segments={}}
 for _,part in ipairs(bridge.parts)do
  local c=part.current
  if part.stable then result.stableCount=result.stableCount+1 end
  if c and c.collider then result.solidCount=result.solidCount+1 else result.hiddenCount=result.hiddenCount+1 end
  result.segments[#result.segments+1]={id=part.id,index=part.index,stable=part.stable,stableForced=part.stableForced,
   state=c and c.state,alpha=c and c.alpha,warning=c and c.warning,collider=c and c.collider,
   remaining=c and c.remaining,untilDisappear=c and c.untilDisappear,untilAppear=c and c.untilAppear,
   period=part.period,phaseSeconds=part.phaseSeconds}
 end
 return result
end
function TickBridge(value,dt,paused)
 local bridge=bridgeHandle(value);if not bridge then return nil,"bridge-not-found" end
 bridge.paused=paused==true
 if s.paused or paused==true or bridge.faulted then return GetBridgeState(bridge) end
 local advance=stepSeconds(dt,bridge.maxTickSeconds)
 if advance==0 then return GetBridgeState(bridge) end
 bridge.elapsed=bridge.elapsed+advance
 for _,part in ipairs(bridge.parts)do
  local ok,reason=applyBridgePart(bridge,part,bridgePhase(bridge,part),false)
  if not ok then return nil,reason end
 end
 return GetBridgeState(bridge)
end
function ResetBridge(value)
 local bridge=bridgeHandle(value);if not bridge then return false,"bridge-not-found" end
 bridge.elapsed=0;bridge.faulted=false;bridge.error=""
 for _,part in ipairs(bridge.parts)do
  local ok,reason=applyBridgePart(bridge,part,bridgePhase(bridge,part),true)
  if not ok then return false,reason end
 end
 return true
end

local function platformPhase(platform)
 local at=(platform.elapsed+platform.phaseSeconds)%platform.period
 local dwell,travel=platform.dwellSeconds,platform.travelSeconds
 local f,phase,direction
 if at<dwell then f=0;phase="dwell-from";direction=0
 elseif at<dwell+travel then f=smooth((at-dwell)/travel);phase="outbound";direction=1
 elseif at<2*dwell+travel then f=1;phase="dwell-to";direction=0
 else f=1-smooth((at-2*dwell-travel)/travel);phase="inbound";direction=-1 end
 return add(platform.from,scale(subtract(platform.to,platform.from),f)),phase,direction,f
end
local function movePlatform(platform,target)
 local solid,visual=platform.solid,platform.visual
 local before=vector(solid.position)
 if not before then return nil,"platform-transform-unavailable" end
 local delta=subtract(target,before)
 -- solid/visual 可以是兄弟，也可以已在同一层级；同一根只移动一次。
 if visual and visual~=solid and solid:IsChildOf(visual) then
  visual.position=add(visual.position,delta)
 else
  solid.position=target
  if visual and visual~=solid and not visual:IsChildOf(solid) then visual.position=add(visual.position,delta) end
 end
 platform.previous=before;platform.position=vector(solid.position)
 if square(delta)>0 then s.dirtyPhysics=true end
 return subtract(platform.position,before)
end
local function addCollider(platform,collider)
 if collider and not platform.colliderSet[collider:GetInstanceID()] then
  platform.colliders[#platform.colliders+1]=collider;platform.colliderSet[collider:GetInstanceID()]=true
 end
end
local function clearSupport(platform,reason)
 platform.preview=nil;platform.support=nil;platform.supported=false
 platform.delta=V3.zero;platform.velocity=V3.zero;platform.carryConsumed=true
 platform.supportReason=reason or "support-not-sampled"
end

-- from/to 为 solid pivot 的世界位置；保持已有平台旋转，不旋转或父挂角色。
-- transforms={solid=Transform,visual=Transform可选,collider=Collider或colliders={...}}。
function CreateMovingPlatform(config,transforms)
 config=config or {};transforms=transforms or {}
 local id=config.id or ("stage2-platform-"..tostring(#s.platforms+1))
 if type(id)~="string" or id=="" or s.platformIds[id] then return failure("platform-id-invalid-or-duplicate") end
 local from,to=vector(config.from),vector(config.to)
 if not from or not to or not transforms.solid then return failure("platform-world-endpoints-and-solid-required") end
 for _,existing in ipairs(s.platforms)do
  if existing.solid==transforms.solid then return failure("platform-solid-already-owned:"..existing.id) end
 end
 local travel=number(config.travelSeconds,3.2);local dwell=number(config.dwellSeconds,.65)
 if travel<.5 or dwell<0 then return failure("platform-duration-invalid") end
 local platform={id=id,from=from,to=to,solid=transforms.solid,visual=transforms.visual,
  colliders={},colliderSet={},travelSeconds=travel,dwellSeconds=dwell,period=2*(travel+dwell),
  phaseSeconds=number(config.phaseSeconds,0),elapsed=0,tick=0,
  maxTickSeconds=clamp(number(config.maxTickSeconds,.1),.001,.1),
  probeHeight=clamp(number(config.probeHeight,.2),.05,.45),
  supportDistance=clamp(number(config.supportDistance,.16),.025,.3),
  minNormalY=clamp(number(config.minNormalY,.7),.5,1),
  maxSupportUpSpeed=clamp(number(config.maxSupportUpSpeed,.1),0,.4),
  maxSupportDownSpeed=clamp(number(config.maxSupportDownSpeed,3),.5,5),
  probeRadius=clamp(number(config.probeRadius,.22),0,.4),
  layerMask=number(config.layerMask,-1),error=""}
 addCollider(platform,transforms.collider)
 for _,collider in ipairs(transforms.colliders or {})do addCollider(platform,collider)end
 if #platform.colliders==0 then return failure("platform-collider-required:"..id) end
 for _,collider in ipairs(platform.colliders)do
  if collider.isTrigger then return failure("platform-solid-collider-cannot-be-trigger:"..id) end
  if collider.transform~=platform.solid and not collider.transform:IsChildOf(platform.solid) then
   return failure("platform-collider-must-move-with-solid:"..id)
  end
 end
 clearSupport(platform)
 local target,phase,direction,f=platformPhase(platform)
 local delta,reason=movePlatform(platform,target)
 if not delta then return failure(reason..":"..id) end
 platform.delta=V3.zero;platform.previous=vector(target);platform.phase=phase;platform.direction=direction;platform.fraction=f
 s.platforms[#s.platforms+1]=platform;s.platformIds[id]=platform
 return platform
end
local function ignoredCollider(contact,collider)
 if not collider or not collider.enabled or collider.isTrigger then return true end
 if contact.ignoreCollider and contact.ignoreCollider(collider)==true then return true end
 if finite(contact.playerLayer) and U.Physics.GetIgnoreLayerCollision(contact.playerLayer,collider.gameObject.layer) then return true end
 return false
end
local function contactFits(platform,contact,collider,point,normal)
 if not collider or not platform.colliderSet[collider:GetInstanceID()] or ignoredCollider(contact,collider) then return false end
 if not point or not normal or normal.y<platform.minNormalY then return false end
 local feet=contact.feetWorld
 local dx,dz=feet.x-point.x,feet.z-point.z
 local radius=clamp(number(contact.radius,.55),.05,1.2)
 return math.abs(feet.y-point.y)<=platform.supportDistance
  and dx*dx+dz*dz<=(radius+.03)*(radius+.03)
end
local function supportRay(platform,contact,offset)
 local feet=contact.feetWorld
 local origin=V3(feet.x+offset.x,feet.y+platform.probeHeight,feet.z+offset.z)
 local hits=U.Physics.RaycastAll(origin,V3(0,-1,0),platform.probeHeight+platform.supportDistance,
  platform.layerMask,U.QueryTriggerInteraction.Ignore)
 -- RaycastAll 顺序未定义；先求最近实体，不能跳过遮挡地面只找目标平台。
 local best=nil
 for i=0,hits.Length-1 do
  local hit=hits[i]
  if not ignoredCollider(contact,hit.collider) and (not best or hit.distance<best.distance) then best=hit end
 end
 return best
end

function FindGround(contact)
 contact=contact or {};if contact.grounded~=true then return nil end
 local feet=vector(contact.feetWorld);if not feet then return nil end
 local sample={feetWorld=feet,ignoreCollider=contact.ignoreCollider,playerLayer=contact.playerLayer,radius=contact.radius}
 local probe={probeHeight=.15,supportDistance=.26,layerMask=-1}
 local hit=supportRay(probe,sample,V3.zero)
 if hit and hit.normal.y>.55 and math.abs(feet.y-hit.point.y)<.26 then return hit.collider,hit.point end
 if hit then return nil end
 local r=math.min(.24,(contact.radius or .55)*.5)
 for _,off in ipairs({V3(r,0,0),V3(-r,0,0),V3(0,0,r),V3(0,0,-r)})do
  local q=supportRay(probe,sample,off)
  if q and q.normal.y>.55 and math.abs(feet.y-q.point.y)<.26 then return q.collider,q.point end
 end
 return nil
end
-- 在任何平台本帧位移前调用。回执仅对该平台下一次 TickPlatform 有效。
-- contact={feetWorld,grounded,verticalSpeed,ignoreCollider?,playerLayer?,radius?,
--          supportCollider?,supportPoint?,supportNormal?}；后三项只能来自本帧真实接触。
function PreviewSupport(value,contact)
 local platform=platformHandle(value);if not platform then return false,{reason="platform-not-found"} end
 local preview={tick=platform.tick+1,platformId=platform.id,supported=false,reason="not-grounded"}
 platform.preview=preview
 contact=contact or {}
 if s.paused then preview.reason="paused";return false,preview end
 local feet=vector(contact.feetWorld)
 if not feet then preview.reason="world-feet-required";return false,preview end
 if contact.grounded~=true then return false,preview end
 local vy=number(contact.verticalSpeed,0)
 if vy>platform.maxSupportUpSpeed or vy< -platform.maxSupportDownSpeed then
  preview.reason="airborne-speed";return false,preview
 end
 local sample={feetWorld=feet,ignoreCollider=contact.ignoreCollider,playerLayer=contact.playerLayer,radius=contact.radius}
 local chosen=nil
 if contact.supportCollider then
  if contactFits(platform,sample,contact.supportCollider,contact.supportPoint,contact.supportNormal) then
   chosen={collider=contact.supportCollider,point=contact.supportPoint,normal=contact.supportNormal,
    distance=platform.probeHeight+feet.y-contact.supportPoint.y,source="contact"}
  elseif not platform.colliderSet[contact.supportCollider:GetInstanceID()] then
   preview.reason="different-support";return false,preview
  end
 end
 if not chosen then
  -- 初始化/恢复可能刚移动过实体；此处同步的是旧平台位置，尚未发生本帧运动。
  if s.dirtyPhysics then U.Physics.SyncTransforms();s.dirtyPhysics=false end
  local center=supportRay(platform,sample,V3.zero)
  if center then
   if contactFits(platform,sample,center.collider,center.point,center.normal) then chosen=center
   else preview.reason="different-support";return false,preview end
  else
   -- 胶囊中心越过边缘时，少量脚底采样仍可识别实际承载；不吸附空中角色。
   local radius=math.min(platform.probeRadius,clamp(number(contact.radius,.55),.05,1.2)*.55)
   local offsets={V3(radius,0,0),V3(-radius,0,0),V3(0,0,radius),V3(0,0,-radius)}
   for _,offset in ipairs(offsets)do
    local hit=supportRay(platform,sample,offset)
    if hit and contactFits(platform,sample,hit.collider,hit.point,hit.normal)
     and (not chosen or hit.distance<chosen.distance) then chosen=hit end
   end
  end
 end
 if not chosen then preview.reason="no-platform-under-feet";return false,preview end
 preview.supported=true;preview.reason="supported";preview.distance=chosen.distance
 preview.collider=chosen.collider;preview.point=vector(chosen.point);preview.normal=vector(chosen.normal)
 preview.source=chosen.source or "raycast"
 return true,preview
end
function TickPlatform(value,dt,paused)
 local platform=platformHandle(value);if not platform then return nil,"platform-not-found" end
 platform.paused=paused==true
 platform.tick=platform.tick+1
 local preview=platform.preview;platform.preview=nil
 local advance=stepSeconds(dt,platform.maxTickSeconds)
 if s.paused or paused==true then
  clearSupport(platform,"paused");return V3.zero
 end
 if advance==0 then clearSupport(platform,"no-step");return V3.zero end
 platform.elapsed=platform.elapsed+advance
 local target,phase,direction,f=platformPhase(platform)
 local delta,reason=movePlatform(platform,target)
 if not delta then clearSupport(platform,reason);platform.error=reason;s.error=reason;return nil,reason end
 platform.delta=delta;platform.velocity=scale(delta,1/advance)
 platform.phase=phase;platform.direction=direction;platform.fraction=f
 platform.support=preview and preview.tick==platform.tick and preview or nil
 platform.supported=platform.support~=nil and platform.support.supported==true
 platform.supportReason=platform.support and platform.support.reason or "support-not-sampled"
 platform.carryConsumed=false
 return vector(delta)
end
-- 本函数只交付位移。调用方将它交给原 CharacterController.Move，再照常处理输入/重力。
function CarryForPlayer(value,receipt)
 local platform=platformHandle(value);if not platform then return V3.zero,false,"platform-not-found" end
 if s.paused or platform.paused then return V3.zero,false,"paused" end
 if receipt and (receipt.platformId~=platform.id or receipt.tick~=platform.tick) then return V3.zero,false,"stale-support" end
 if platform.carryConsumed then return V3.zero,false,"already-consumed" end
 platform.carryConsumed=true
 if not platform.supported then return V3.zero,false,platform.supportReason end
 return vector(platform.delta),true,"supported"
end
function SyncPlatforms()
 if s.dirtyPhysics then U.Physics.SyncTransforms();s.dirtyPhysics=false end
end
function ResetPlatform(value,options)
 local platform=platformHandle(value);if not platform then return false,"platform-not-found" end
 options=options or {}
 if options.endpoint and options.endpoint~="from" and options.endpoint~="to" then return false,"platform-endpoint-invalid" end
 platform.elapsed=0;platform.phaseSeconds=options.endpoint=="to" and platform.dwellSeconds+platform.travelSeconds or 0
 platform.tick=platform.tick+1;clearSupport(platform,"reset")
 local target,phase,direction,f=platformPhase(platform)
 local delta,reason=movePlatform(platform,target)
 if not delta then platform.error=reason;return false,reason end
 platform.previous=vector(target);platform.delta=V3.zero;platform.phase=phase;platform.direction=direction;platform.fraction=f
 return true
end
function GetPlatformState(value)
 local platform=platformHandle(value);if not platform then return nil,"platform-not-found" end
 return {id=platform.id,elapsed=platform.elapsed,tick=platform.tick,phase=platform.phase,direction=platform.direction,
  fraction=platform.fraction,period=platform.period,travelSeconds=platform.travelSeconds,dwellSeconds=platform.dwellSeconds,
  from=plain(platform.from),to=plain(platform.to),position=plain(platform.position),previous=plain(platform.previous),
  delta=plain(platform.delta),velocity=plain(platform.velocity),supported=platform.supported,supportReason=platform.supportReason,
  supportDistance=platform.support and platform.support.distance,carryConsumed=platform.carryConsumed,
  paused=s.paused or platform.paused==true,error=platform.error}
end
function SetPaused(paused)
 s.paused=paused==true
 if s.paused then for _,platform in ipairs(s.platforms)do clearSupport(platform,"paused")end end
 return s.paused
end
-- 供关卡布点使用的单次普通跳跃上界；不发起跳跃、不修改运动参数。
function GetJumpEnvelope(config)
 config=config or {}
 local speed=number(config.speed,7.2)
 local height=number(config.jumpHeight,.9)
 local gravity=number(config.gravity,22)
 local targetHeight=number(config.heightDelta,0)
 if speed<0 or height<=0 or gravity<=0 then return nil,"jump-parameters-invalid" end
 local launch=math.sqrt(2*gravity*height)
 local discriminant=launch*launch-2*gravity*targetHeight
 if discriminant<0 then return {reachable=false,reason="above-jump-apex",apex=height,maxDistance=0,safeDistance=0} end
 local flight=(launch+math.sqrt(discriminant))/gravity
 local distance=speed*flight
 return {reachable=true,flightSeconds=flight,launchSpeed=launch,apex=height,
  maxDistance=distance,safeDistance=distance*clamp(number(config.safetyFraction,.78),.25,.9),
  assumption="constant-horizontal-speed;descending-contact;no-double-jump"}
end
function GetState()
 local result={paused=s.paused,error=s.error,bridges={},platforms={},bridgeCount=#s.bridges,platformCount=#s.platforms}
 for _,bridge in ipairs(s.bridges)do result.bridges[#result.bridges+1]=GetBridgeState(bridge)end
 for _,platform in ipairs(s.platforms)do result.platforms[#result.platforms+1]=GetPlatformState(platform)end
 return result
end
function Dispose()
 -- 实体、collider 和模型由第二段协调器拥有；这里只释放引用及未消费承载信息。
 for _,platform in ipairs(s.platforms)do clearSupport(platform,"disposed")end
 s.bridges={};s.platforms={};s.bridgeIds={};s.platformIds={};s.dirtyPhysics=false;s.error="";s.paused=false
end
function OnDestroy()Dispose()end
