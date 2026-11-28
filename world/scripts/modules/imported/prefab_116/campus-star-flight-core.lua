---@id f6916d59-d933-4494-860f-9e625dcb86bd
---@sourceScriptId 01809886-28ed-4064-9213-561cadb2bac3
---@referenceName campus-star-flight-core.lua
---@displayName 星光战机固定航线与平滑闪避核心
-- Pure Lua target generator. Positions are supplied by the controller's verified route.
-- No CS, scene mutation, score ownership, fragment grant, Warp, jump or forced failure.
local c,s
local updateSafety
local function finite(v)return type(v)=="number"and v==v and v~=math.huge and v~=-math.huge end
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function smooth(v)v=clamp(v,0,1);return v*v*(3-2*v)end
local function point(v)
 if type(v)~="table"or not finite(v.x)or not finite(v.y)or not finite(v.z)then return nil end
 return {x=v.x,y=v.y,z=v.z}
end
local function clone(v)if type(v)~="table"then return v end;local t={};for k,x in pairs(v)do t[k]=clone(x)end;return t end
local function add(a,b)return {x=a.x+b.x,y=a.y+b.y,z=a.z+b.z}end
local function sub(a,b)return {x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}end
local function mul(a,k)return {x=a.x*k,y=a.y*k,z=a.z*k}end
local function dot(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end
local function length(a)return math.sqrt(dot(a,a))end
local function lerp(a,b,k)return add(a,mul(sub(b,a),k))end
local function unit(a,fallback)local m=length(a);return m>.000001 and mul(a,1/m)or clone(fallback or {x=0,y=0,z=1})end
local function approach(a,b,response,dt)return b+(a-b)*math.exp(-response*dt)end
local function angleDelta(a,b)return (b-a+180)%360-180 end
local function angleApproach(a,b,response,dt)return a+angleDelta(a,b)*(1-math.exp(-response*dt))end
local function yaw(t)return (math.atan2 and math.atan2(t.x,t.z)or math.atan(t.x,t.z))*180/math.pi end
local function pitch(t)return -math.asin(clamp(t.y,-1,1))*180/math.pi end
local function positive(v,default,minimum,maximum)
 return finite(v)and clamp(v,minimum or .001,maximum or 10000)or default
end
local function emit(kind,data)
 s.eventSerial=s.eventSerial+1;local e={type=kind,seq=s.eventSerial,at=s.time,distance=s.distance}
 for k,v in pairs(data or {})do e[k]=clone(v)end;s.events[#s.events+1]=e;return e
end
local function phase(value)
 if s.phase==value then return end
 local old=s.phase;s.phase=value;emit("flight_phase_changed",{from=old,to=value})
end
function DrainEvents()if not s then return {}end;local e=s.events;s.events={};return e end
function SampleFrame(distance)
 if not c then return nil,"not_initialized"end
 if not finite(distance)then return nil,"invalid_distance"end
 local d=clamp(distance,0,c.length);local lo,hi=1,#c.samples
 while hi-lo>1 do local mid=math.floor((lo+hi)*.5);if c.samples[mid].distance<=d then lo=mid else hi=mid end end
 local a,b=c.samples[lo],c.samples[hi];local k=clamp((d-a.distance)/(b.distance-a.distance),0,1)
 local position=lerp(a.position,b.position,k);local tangent=unit(lerp(a.tangent,b.tangent,k),sub(b.position,a.position))
 local heading=unit(lerp(a.heading,b.heading,k),a.heading);heading.y=0;heading=unit(heading,a.heading)
 return {distance=d,progress=d/c.length,length=c.length,position=position,tangent=tangent,
  pathTangent=unit(sub(b.position,a.position)),heading=heading,right={x=heading.z,y=0,z=-heading.x},up={x=0,y=1,z=0},segment=lo}
end
function Initialize(options)
 options=options or {};local supplied=options.waypoints or options.path
 if type(supplied)~="table"or #supplied<2 then return false,"flight_path_requires_two_points"end
 local samples={};local total=0;local previous
 for index,v in ipairs(supplied)do
  local p=point(v);if not p then return false,"flight_path_invalid_xyz_"..index end
  local delta=previous and length(sub(p,previous))or 0
  if not previous or delta>.00001 then
   total=total+delta;samples[#samples+1]={position=p,distance=total,sourceIndex=index};previous=p
  end
 end
 if #samples<2 or total<.01 then return false,"flight_path_has_no_length"end
 local segmentTangents,segmentHeadings={},{}
 local firstHeading
 for i=1,#samples-1 do
  local t=unit(sub(samples[i+1].position,samples[i].position));segmentTangents[i]=t
  local horizontal={x=t.x,y=0,z=t.z}
  if length(horizontal)>.000001 then segmentHeadings[i]=unit(horizontal);firstHeading=firstHeading or segmentHeadings[i]end
 end
 local lastHeading=firstHeading or {x=0,y=0,z=1}
 for i=1,#samples-1 do segmentHeadings[i]=segmentHeadings[i]or clone(lastHeading);lastHeading=segmentHeadings[i]end
 for i,row in ipairs(samples)do
  local before=segmentTangents[math.max(1,i-1)];local after=segmentTangents[math.min(#samples-1,i)]
  row.tangent=unit(add(before,after),after)
  local h1=segmentHeadings[math.max(1,i-1)];local h2=segmentHeadings[math.min(#samples-1,i)]
  row.heading=unit(add(h1,h2),h2)
 end
 local cruise=positive(options.cruiseSpeed,8.8,.1,100)
 local approachDistance=positive(options.approachDistance,math.min(28,total*.35),.05,total)
 local intervals={}
 for i,zone in ipairs(options.stadiumIntervals or options.stadiumSafeIntervals or {})do
  if type(zone)~="table"or not finite(zone.from)or not finite(zone.to)or zone.from<0 or zone.to<=zone.from or zone.to>total then
   return false,"invalid_stadium_interval_"..i
  end
  intervals[#intervals+1]={id=zone.id or "stadium-"..i,from=zone.from,to=zone.to,
   blendIn=positive(zone.blendIn,math.min(10,zone.from),.01,total),blendOut=positive(zone.blendOut,10,.01,total)}
 end
 c={samples=samples,length=total,cruise=cruise,sideLimit=positive(options.sideLimit,6,.1,100),upLimit=positive(options.upLimit,4,.1,100),
  sideSpeed=positive(options.sideSpeed,4.2,.1,30),upSpeed=positive(options.upSpeed,3,.1,30),controlResponse=positive(options.controlResponse,9,.1,40),
  speedResponse=positive(options.speedResponse,1.8,.1,20),orientationResponse=positive(options.orientationResponse,7,.1,30),
  cameraResponse=positive(options.cameraResponse,2.8,.1,20),velocityResponse=positive(options.velocityResponse,8,.1,30),
  rollLimit=positive(options.rollLimit,18,1,45),pitchLimit=positive(options.pitchLimit,8,1,30),
  approachDistance=approachDistance,approachGain=positive(options.approachGain,1,.1,5),approachSpeed=positive(options.approachSpeed,cruise*.70,.1,cruise),
  approachResponse=positive(options.approachResponse,4,.5,20),stadiumSpeedScale=positive(options.stadiumSpeedScale,.72,.2,1),
  intervals=intervals,recoverySeconds=positive(options.recoverySeconds,1.4,.3,4),hitSpeedScale=positive(options.hitSpeedScale,.60,.25,.9)}
 local first=SampleFrame(0)
 s={phase="READY",time=0,distance=0,speed=0,sideOffset=0,upOffset=0,sideVelocity=0,upVelocity=0,
  yaw=yaw(first.heading),pitch=pitch(first.tangent),roll=0,pathYaw=yaw(first.heading),velocity={x=0,y=0,z=0},target=clone(first.position),
  frame=first,events={},eventSerial=0,hitIds={},ringIds={},hits=0,rings=0,recoveryRemaining=0,hitSpeedFactor=1,
  cameraWeight=0,cameraTarget=0,safe=true,safeReason="ready",trailBoostUntil=-1,clampedFrames=0,error=""}
 return true,nil,{length=total,samples=#samples,stadiumIntervals=#intervals}
end
function Start()
 if not s then return false,"not_initialized"end
 if s.phase~="READY"then return false,"already_started"end
 phase("FLIGHT");updateSafety();emit("flight_started",{length=c.length})
 return true,nil
end
local function stadiumWeight(distance)
 local best,id=0,nil
 for _,zone in ipairs(c.intervals)do
  local weight=0
  if distance>=zone.from and distance<=zone.to then weight=1
  elseif distance<zone.from then weight=smooth((distance-zone.from+zone.blendIn)/zone.blendIn)
  else weight=1-smooth((distance-zone.to)/zone.blendOut)end
  if weight>best then best=weight;id=zone.id end
 end
 return best,id
end
updateSafety=function()
 local raw,id=stadiumWeight(s.distance);s.stadiumId=id or s.cameraWeight>.025 and s.stadiumId or nil;s.cameraTarget=raw
 local stadium=raw>.0001 or s.cameraWeight>.025
 s.controlSuppressed=stadium or s.phase=="HOLD"
 s.safe=s.phase~="FLIGHT"or stadium or s.recoveryRemaining>0
 s.safeReason=s.phase=="HOLD"and "waiting_for_player_jump"or s.phase=="APPROACH"and "landing_approach"
  or stadium and "stadium_camera"or s.recoveryRemaining>0 and "collision_recovery"or s.phase=="READY"and "ready"or nil
 return raw,stadium
end
local function integrateAxis(offset,velocity,input,limit,maxSpeed,dt,recoveryGoal,autopilot)
 local target=input*maxSpeed
 local margin=math.min(1.0,limit*.25)
 if target>0 then target=target*smooth((limit-offset)/margin)
 elseif target<0 then target=target*smooth((limit+offset)/margin)end
 if autopilot>0 then target=target*(1-autopilot)+clamp(-offset*1.5,-maxSpeed,maxSpeed)*autopilot end
 if recoveryGoal then target=clamp((recoveryGoal-offset)*2.4,-maxSpeed,maxSpeed)end
 local decay=math.exp(-c.controlResponse*dt)
 local nextVelocity=target+(velocity-target)*decay
 local nextOffset=offset+target*dt+(velocity-target)*(1-decay)/c.controlResponse
 local clamped=false
 if nextOffset>limit then nextOffset=limit;nextVelocity=math.min(0,nextVelocity);clamped=true
 elseif nextOffset< -limit then nextOffset=-limit;nextVelocity=math.max(0,nextVelocity);clamped=true end
 if math.abs(nextVelocity)<.0001 then nextVelocity=0 end
 return nextOffset,nextVelocity,clamped
end
function Tick(dt,input)
 if not s then return {}end
 input=input or {}
 s.paused=input.paused==true;s.rejectedFrame=false;s.stepDelta=0
 if not finite(dt)or dt<0 then s.error="invalid_delta_time";s.rejectedFrame=true;return DrainEvents()end
 if input.paused or dt==0 or s.phase=="READY"or s.phase=="RELEASED"then return DrainEvents()end
 s.error=""
 if dt>.1 then s.clampedFrames=s.clampedFrames+1;dt=.1 end
 s.stepDelta=dt
 s.time=s.time+dt;s.recoveryRemaining=math.max(0,s.recoveryRemaining-dt)
 s.hitSpeedFactor=approach(s.hitSpeedFactor,1,1.8,dt)
 if s.phase=="FLIGHT"and c.length-s.distance<=c.approachDistance then phase("APPROACH")end
 local raw,stadium=updateSafety()
 s.cameraWeight=approach(s.cameraWeight,raw,c.cameraResponse,dt)
 if raw==0 and s.cameraWeight<.00001 then s.cameraWeight=0 end
 local targetSpeed=c.cruise*s.hitSpeedFactor*(stadium and c.stadiumSpeedScale or 1)
 local response=c.speedResponse
 if s.phase=="APPROACH"then targetSpeed=math.min(targetSpeed,c.approachSpeed,(c.length-s.distance)*c.approachGain);response=c.approachResponse end
 if s.phase=="HOLD"then targetSpeed=0;response=c.approachResponse end
 local beforeSpeed=s.speed;local speedDecay=math.exp(-response*dt)
 s.speed=targetSpeed+(s.speed-targetSpeed)*speedDecay
 local travelled=targetSpeed*dt+(beforeSpeed-targetSpeed)*(1-speedDecay)/response
 s.distance=math.min(c.length,s.distance+math.max(0,travelled))
 if s.phase=="APPROACH"and c.length-s.distance<.025 and s.speed<.12 then
  s.distance=c.length;phase("HOLD");emit("flight_hold_ready",{waitingForPlayerJump=true,automaticJump=false})
 end
 local x=finite(input.x)and clamp(input.x,-1,1)or finite(input.side)and clamp(input.side,-1,1)or 0
 local y=finite(input.y)and clamp(input.y,-1,1)or finite(input.up)and clamp(input.up,-1,1)or 0
 local autopilot=stadium and clamp(math.max(raw,s.cameraWeight),0,1)or 0
 if s.phase=="APPROACH"then autopilot=math.max(autopilot,smooth(1-(c.length-s.distance)/c.approachDistance))end
 if s.phase=="HOLD"then x=0;y=0;autopilot=1 end
 local recovering=s.recoveryRemaining>0
 local sideGoal=recovering and s.recoverySideGoal or nil;local upGoal=recovering and s.recoveryUpGoal or nil
 local oldTarget=s.target
 local sideClamped,upClamped
 s.sideOffset,s.sideVelocity,sideClamped=integrateAxis(s.sideOffset,s.sideVelocity,x,c.sideLimit,c.sideSpeed,dt,sideGoal,autopilot)
 s.upOffset,s.upVelocity,upClamped=integrateAxis(s.upOffset,s.upVelocity,y,c.upLimit,c.upSpeed,dt,upGoal,autopilot)
 s.boundaryContact=sideClamped or upClamped
 local frame=SampleFrame(s.distance);s.frame=frame
 s.target=add(add(frame.position,mul(frame.right,s.sideOffset)),{x=0,y=s.upOffset,z=0})
 local measured=mul(sub(s.target,oldTarget),1/dt);local maxVelocity=c.cruise+c.sideSpeed+c.upSpeed
 if length(measured)>maxVelocity then measured=mul(unit(measured),maxVelocity)end
 s.velocity=lerp(s.velocity,measured,1-math.exp(-c.velocityResponse*dt))
 local pathYaw=yaw(frame.heading);local turnRate=angleDelta(s.pathYaw,pathYaw)/dt;s.pathYaw=pathYaw
 local rollTarget=clamp(-s.sideVelocity/c.sideSpeed*c.rollLimit-turnRate*.18,-c.rollLimit,c.rollLimit)
 local pitchTarget=pitch(frame.tangent)-s.upVelocity/c.upSpeed*c.pitchLimit
 s.yaw=angleApproach(s.yaw,pathYaw+s.sideVelocity/c.sideSpeed*5,c.orientationResponse,dt)
 s.pitch=approach(s.pitch,pitchTarget,c.orientationResponse,dt);s.roll=approach(s.roll,rollTarget,c.orientationResponse,dt)
 updateSafety();return DrainEvents()
end
function HitObstacle(id)
 if not s then return false,"not_initialized"end
 if type(id)~="string"or id==""then return false,"invalid_obstacle_id"end
 if s.hitIds[id]then return false,"duplicate_obstacle"end
 if s.phase~="FLIGHT"or s.safe then return false,"safe_zone"end
 s.hitIds[id]=true;s.hits=s.hits+1;s.recoveryRemaining=c.recoverySeconds;s.hitSpeedFactor=math.min(s.hitSpeedFactor,c.hitSpeedScale)
 s.recoverySideGoal=clamp(s.sideOffset,-c.sideLimit*.4,c.sideLimit*.4);s.recoveryUpGoal=clamp(s.upOffset,-c.upLimit*.4,c.upLimit*.4)
 s.lastHit=id;updateSafety()
 local feedback={id=id,speedScale=c.hitSpeedScale,recoverySeconds=c.recoverySeconds,resetProgress=false,resetScore=false}
 emit("flight_obstacle_hit",feedback);return true,nil,clone(feedback)
end
-- Signed extrema of the measured aircraft hull against the ring plane. A
-- centerline proximity test alone cannot tell whether the tail has cleared.
function ClassifyRingPass(prior,nose,tail,center,radial,aperture,depth)
 prior=prior or "approach"
 if prior=="clear" or prior=="missed"then return prior end
 if nose < -depth then return prior end
 if tail <= depth then
  if radial>aperture then return "missed"end
  return center>=0 and "body" or "nose"
 end
 return (prior=="nose" or prior=="body")and "clear" or "missed"
end
function RewardRing(id)
 if not s then return false,"not_initialized"end
 if type(id)~="string"or id==""then return false,"invalid_ring_id"end
 if s.phase=="READY"or s.phase=="RELEASED"then return false,"not_flying"end
 if s.ringIds[id]then return false,"duplicate_ring"end
 s.ringIds[id]=true;s.rings=s.rings+1;s.trailBoostUntil=s.time+1.5
 local feedback={id=id,trailSeconds=1.5,trailMultiplier=1.35,globalScoreGranted=false}
 emit("flight_ring_reward",feedback);return true,nil,clone(feedback)
end
function NotifyDisembarked()
 if not s then return false,"not_initialized"end
 if s.phase~="HOLD"then return false,"not_ready_for_player_jump"end
 phase("RELEASED");s.stepDelta=0;s.safe=true;s.safeReason="player_disembarked";emit("flight_player_disembarked",{automaticJump=false})
 return true,nil
end
function GetState()
 if not s then return {ready=false}end
 local limits={side=c.sideLimit,up=c.upLimit}
 local motionActive=not s.paused and not s.rejectedFrame and s.phase~="READY"and s.phase~="RELEASED"
 return {ready=true,phase=s.phase,time=s.time,distance=s.distance,length=c.length,progress=s.distance/c.length,
  targetPosition=clone(s.target),position=clone(s.target),basePosition=clone(s.frame.position),velocity=motionActive and clone(s.velocity)or {x=0,y=0,z=0},speed=s.speed,
  forward=clone(s.frame.tangent),right=clone(s.frame.right),up={x=0,y=1,z=0},yaw=s.yaw,pitch=s.pitch,roll=s.roll,
  sideOffset=s.sideOffset,upOffset=s.upOffset,sideVelocity=s.sideVelocity,upVelocity=s.upVelocity,limits=limits,
  cameraWeight=s.cameraWeight,cameraTarget=s.cameraTarget,cameraRoll=0,stadiumId=s.stadiumId,
  safe=s.safe,safeReason=s.safeReason,dangerPaused=s.safe,controlSuppressed=s.controlSuppressed==true,boundaryContact=s.boundaryContact==true,
  recoveryRemaining=s.recoveryRemaining,hits=s.hits,rings=s.rings,lastHit=s.lastHit,
  trailMultiplier=s.time<s.trailBoostUntil and 1.35 or 1,clampedFrames=s.clampedFrames,error=s.error,
  waitingForPlayerJump=s.phase=="HOLD",automaticJump=false,globalScoreOwned=false,importantFragmentsAdded=0,stepDelta=s.stepDelta or 0,
  motionActive=motionActive,paused=s.paused==true}
end
