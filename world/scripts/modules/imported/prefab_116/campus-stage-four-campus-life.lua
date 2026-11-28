---@id 72c09f05-f1eb-400a-88bb-e9b889ab1a26
---@sourceScriptId 8d7792dc-3124-4200-a257-566f2daa48e7
---@referenceName campus-stage-four-campus-life.lua
---@displayName 第四段共青场校园活动
-- Independent ambient module. No Update, quest, input, camera, datastore or scene import.
-- The owner explicitly calls Initialize / Tick / OnDestroy after integration.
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
local Q=U.Quaternion
local PI=math.pi
local TAU=PI*2
local CENTER=V(305.9661,96.2944,-69.0339)
local ANGLE=-1.31
local C,S=math.cos(ANGLE),math.sin(ANGLE)
local LONG=V(-C,0,-S)
local SIDE=V(S,0,-C)
local FLOOR_Y=96.2944
local FOOT_Y=96.3094
local CYCLE=32
local BALL_R=.11
local MAX_PEOPLE=44
local NEED={"pelvis","chest","hood","arm_L","forearm_L","arm_R","forearm_R","thigh_L","shin_L","thigh_R","shin_R"}
local function fresh()
 return {ready=false,visible=false,time=0,accumulator=0,people={},groups={},sources={},sourceNames={},warnings={},
  owned={},error="",updates=0,poseUpdates=0,renderRootFallbacks=0,created=0,removed=0,ballTexture=false}
end
local s=fresh()
local function finite(x)return type(x)=="number"and x==x and x~=math.huge and x~=-math.huge end
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function ease(x)x=clamp(x,0,1);return x*x*(3-2*x)end
local function xy(u,v)return {u,v}end
local function mix(a,b,t,smooth)
 t=clamp(t,0,1);if smooth then t=ease(t)end
 return {a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t}
end
local function norm(a,b)
 local x,z=b[1]-a[1],b[2]-a[2];local n=math.sqrt(x*x+z*z)
 return n>.0001 and {x/n,z/n}or {1,0}
end
local function front(p,d,r)return {p[1]+d[1]*(r or .60),p[2]+d[2]*(r or .60)}end
local function world(p,y,sign)
 sign=sign or 1;return CENTER+LONG*(p[1]*sign)+SIDE*(p[2]*sign)+V(0,(y or FOOT_Y)-CENTER.y,0)
end
local function plain(v)return {x=v.x,y=v.y,z=v.z}end
local function yaw(v)return U.Mathf.Atan2(v.x,v.z)*180/PI end
local function angleDelta(a,b)return (b-a+180)%360-180 end
local function destroy(o)if o then U.Object.Destroy(o)end end

-- All of these are existing native skinned models. Names were verified in the
-- saved original campus; no URI loading, WPrefab cloning or paid generation.
local LOOKS={
 sport={"运动学生角色模板"},
 mint={"星光师生模板 · 薄荷运动女生","米白上衣学生"},
 red={"星光师生模板 · 砖红运动男生","灰蓝外套学生"},
 rugby={"星光师生模板 · 酒红条纹男生","灰蓝外套学生"},
 coral={"星光师生模板 · 珊瑚卫衣女生","米白上衣学生"},
 teal={"星光师生模板 · 绿夹克男生","休闲学生角色模板"},
 denim={"星光师生模板 · 牛仔夹克男生","灰蓝外套学生"},
 cream={"星光师生模板 · 燕麦卫衣男生","灰蓝外套学生"},
 reader={"戴眼镜学生角色模板"},
 ivory={"星光师生模板 · 象牙开衫女生","米白上衣学生"},
 sky={"星光师生模板 · 天蓝衬衫女生","米白上衣学生"},
 cafe={"休闲学生角色模板"},
 faculty={"星光师生模板 · 藕紫衬衣女教师","米白上衣学生"},
}
local function transformOf(owner)
 if not owner then return nil end
 local ok,t=pcall(function()return owner.transform end)
 return ok and t or nil
end
local function hasSkin(t)
 if not t then return false end
 local skins=t.gameObject:GetComponentsInChildren(typeof(U.SkinnedMeshRenderer),true)
 if skins.Length==0 then return false end
 -- A mesh-only child can still draw using bones owned by its template parent.
 -- Cloning that child alone would animate the source person instead of its copy.
 for i=0,skins.Length-1 do local bones=skins[i].bones
  for j=0,bones.Length-1 do if bones[j] and not bones[j]:IsChildOf(t)then return false end end
 end
 return true
end
local function renderRoot(t)
 local q=t:Find("sourceGlb")or t:Find("SourceGlb")
 if q and hasSkin(q)then return q,false end
 local all=t:GetComponentsInChildren(typeof(U.Transform),true)
 for i=0,all.Length-1 do
  q=all[i]
  if string.lower(q.name)=="sourceglb"and hasSkin(q)then return q,false end
 end
 -- Some existing native templates expose the complete glTF model directly.
 -- Keep its full common rig root, never clone just the renderer without joints.
 if hasSkin(t)then return t,true end
 return nil,false
end
local function findSources(owner)
 local wanted={};for _,names in pairs(LOOKS)do for _,name in ipairs(names)do wanted[name]=true end end
 local found={}
 local function accept(t)
  if not wanted[t.name]or found[t.name]then return end
  local ok,inScene=pcall(function()return t.gameObject.scene:IsValid()end)
  if not ok or not inScene then return end
  local root,fallback=renderRoot(t)
  if root then found[t.name]={t=root,name=t.name,wrapperFallback=fallback}end
 end
 local own=owner.root:GetComponentsInChildren(typeof(U.Transform),true)
 for i=0,own.Length-1 do accept(own[i])end
 -- The 17 paid-in-earlier-work source templates live in another existing root,
 -- not inside the gameplay WPrefab. Include inactive scene objects only.
 local all=U.Resources.FindObjectsOfTypeAll(typeof(U.Transform))
 for i=0,all.Length-1 do accept(all[i])end
 for key,names in pairs(LOOKS)do
  for i,name in ipairs(names)do
   if found[name]then
    s.sources[key]=found[name]
    if i>1 then s.warnings[#s.warnings+1]="source-fallback:"..key..":"..name end
    break
   end
  end
 end
 if not s.sources.sport then return false,"campus-life-existing-sport-template-missing"end
 local unique={};for _,src in pairs(s.sources)do unique[src.name]=true end
 local n=0;for _ in pairs(unique)do n=n+1 end
 if n<4 then return false,"campus-life-needs-at-least-four-existing-outfits"end
 return true
end
local function quietCopy(o)
 for _,typ in ipairs({typeof(U.Collider),typeof(U.Animator),typeof(U.Animation)})do
  local xs=o:GetComponentsInChildren(typ,true);for i=0,xs.Length-1 do xs[i].enabled=false end
 end
end
local function bindBones(o,frame)
 local bones={};local xs=o:GetComponentsInChildren(typeof(U.SkinnedMeshRenderer),true)
 for i=0,xs.Length-1 do
  local renderer=xs[i];renderer.enabled=true;renderer.updateWhenOffscreen=true
  local joints=renderer.bones
  for j=0,joints.Length-1 do
   local b=joints[j]
   if b and not bones[b.name]then
    -- Same verified rest-relative basis as putuo-campus-life.lua actorBones.
    -- Do not assume that the imported bone's local X/Y/Z are human pitch/yaw.
    bones[b.name]={t=b,rest=b.localRotation,
     pitch=b:InverseTransformDirection(frame.right).normalized,
     yaw=b:InverseTransformDirection(frame.up).normalized,
     roll=b:InverseTransformDirection(frame.forward).normalized}
   end
  end
 end
 for _,name in ipairs(NEED)do
  local b=bones[name]
  if not b or b.pitch.sqrMagnitude<.9 or b.yaw.sqrMagnitude<.9 or b.roll.sqrMagnitude<.9 then
   return nil,"campus-life-missing-imported-joint:"..name
  end
 end
 return bones
end
local function createPerson(key,role,n,height,group)
 local pool=group or s
 if #pool.people>=(pool.limit or MAX_PEOPLE)then error("campus-life-npc-budget-exceeded")end
 local src=s.sources[key]or s.sources.sport
 local anchor=U.GameObject((group and "河西食堂 · "or "第四段共青场 · ")..role.." "..n)
 anchor.transform:SetParent(pool.root.transform,false)
 local o=U.Object.Instantiate(src.t.gameObject,anchor.transform)
 o.name="原有蒙皮师生 · "..src.name;o:SetActive(true)
 o.transform.localPosition=V.zero
 o.transform.localRotation=src.t.localRotation
 o.transform.localScale=src.t.localScale
 quietCopy(o)
 local rs=o:GetComponentsInChildren(typeof(U.Renderer),true);local box=nil
 for i=0,rs.Length-1 do if not box then box=rs[i].bounds else box:Encapsulate(rs[i].bounds)end end
 if not box or box.size.y<.1 then destroy(anchor);error("campus-life-empty-renderer:"..src.name)end
 -- Uniform, ordinary human height; never enlarge people for the aerial shot.
 local k=height/box.size.y;o.transform.localScale=o.transform.localScale*k
 box=nil
 for i=0,rs.Length-1 do if not box then box=rs[i].bounds else box:Encapsulate(rs[i].bounds)end end
 local base=anchor.transform:InverseTransformPoint(V(box.center.x,box.min.y,box.center.z))
 o.transform.localPosition=o.transform.localPosition-base
 -- The wrapper is the facing frame, as in the existing life module; the
 -- sourceGlb child may itself contain an importer coordinate conversion.
 local bones,reason=bindBones(o,anchor.transform)
 if not bones then destroy(anchor);error(reason..":"..src.name)end
 local q={object=anchor,t=anchor.transform,model=o,bones=bones,role=role,source=src.name,
  phase=n*.791,gait=n*.919,yaw=0,base=V.zero,speed=0,action="idle",height=height,poseTicks=0}
 pool.people[#pool.people+1]=q;pool.sourceNames[src.name]=true;pool.created=pool.created+1
 if src.wrapperFallback then pool.renderRootFallbacks=pool.renderRootFallbacks+1 end
 return q
end

-- The current blue track is an elliptical stadium, measured from the real GLB:
-- straight half-length33.18m, inner radius25.596m, outer39.816m; end aspect1.2.
local function ovalSamples(r)
 local points={};local function add(u,v)points[#points+1]=world({u,v},FOOT_Y)end
 for i=0,28 do add(-33.18+66.36*i/28,-r)end
 for i=1,40 do local a=PI*i/40;add(33.18+1.2*r*math.sin(a),-r*math.cos(a))end
 for i=1,28 do add(33.18-66.36*i/28,r)end
 for i=1,40 do local a=PI*i/40;add(-33.18-1.2*r*math.sin(a),r*math.cos(a))end
 local distance={0};for i=2,#points do distance[i]=distance[i-1]+(points[i]-points[i-1]).magnitude end
 return {points=points,distance=distance,length=distance[#distance]}
end
local function samplePath(path,d)
 d=d%path.length;local lo,hi=1,#path.points
 while hi-lo>1 do local mid=math.floor((hi+lo)/2);if path.distance[mid]<=d then lo=mid else hi=mid end end
 local a,b=path.points[lo],path.points[hi]
 local k=(d-path.distance[lo])/math.max(.0001,path.distance[hi]-path.distance[lo])
 return V.Lerp(a,b,k),(b-a).normalized
end

-- Two small, independent three-player practice groups. Each has an actual ball.
-- Goal centres u=+/-40.95,v0 were measured from the existing goal posts.
local P1={5,-8};local P1_END={14,-8};local P2={19,6};local P2_CONTROL={21,5}
local P3={30,-.5};local FETCH={39.7,0};local RETURN={8,-8};local GOAL={41.2,0}
local D1={1,0};local DRET=norm(FETCH,RETURN)
-- atan(y,x) is not portable to every Lua5.1 host; this fixed return vector
-- lies in quadrantIII, so keep the quadrant explicit without a new API.
local RETURN_TURN=-PI+math.atan(math.abs(DRET[2]/DRET[1]))
local RECEIVE2=front(P2,norm(P2,P1_END))
local PASS2=front(P2_CONTROL,norm(P2_CONTROL,P3))
local RECEIVE3=front(P3,norm(P3,P2_CONTROL))
local SHOOT=front(P3,norm(P3,GOAL))
local RETFOOT=front(RETURN,DRET)
local HOMEFOOT=front(P1,D1)
local function footballPosition(index,t)
 if index==1 then
  if t<3 then return mix(P1,P1_END,t/3,true)
  elseif t<6.2 then return P1_END
  elseif t<16 then return mix(P1_END,P1,(t-6.2)/9.8,true)end
  return P1
 elseif index==2 then
  if t<5.3 then return P2
  elseif t<6.65 then return mix(P2,P2_CONTROL,(t-5.3)/1.35,true)
  elseif t<12 then return mix(P2_CONTROL,P2,(t-6.65)/5.35,true)end
  return P2
 end
 if t<9.2 then return P3
 elseif t<12.4 then return mix(P3,FETCH,(t-9.2)/3.2,true)
 elseif t<13 then return FETCH
 elseif t<23 then return mix(FETCH,RETURN,(t-13)/10,true)
 elseif t<24.2 then return RETURN end
 return mix(RETURN,P3,(t-24.2)/7.8,true)
end
local function ballPosition(t)
 local p,arc={0,0},0
 if t<3.35 then
  local fade=clamp((3.35-t)/.25,0,1)
  p=front(footballPosition(1,t),D1,.60+.035*math.sin(t*12)*fade);arc=.035*math.abs(math.sin(t*12))*fade
 elseif t<5.3 then
  local k=(t-3.35)/1.95;p=mix(front(P1_END,D1),RECEIVE2,k);arc=.18*math.sin(PI*k)
 elseif t<5.65 then
  local d=mix(norm(P2,P2_CONTROL),norm(P2_CONTROL,P3),(t-5.3)/1.35,true)
  d=norm({0,0},d)
  p=mix(RECEIVE2,front(footballPosition(2,t),d),(t-5.3)/.35,true)
 elseif t<6.65 then
  local d=mix(norm(P2,P2_CONTROL),norm(P2_CONTROL,P3),(t-5.3)/1.35,true)
  p=front(footballPosition(2,t),norm({0,0},d));arc=.025*math.abs(math.sin(t*11))*math.sin(PI*(t-5.65))
 elseif t<8 then
  local k=(t-6.65)/1.35;p=mix(PASS2,RECEIVE3,k);arc=.18*math.sin(PI*k)
 elseif t<8.55 then p=mix(RECEIVE3,SHOOT,(t-8)/.55,true)
 elseif t<9.6 then local k=(t-8.55)/1.05;p=mix(SHOOT,GOAL,k);arc=.32*math.sin(PI*k)
 elseif t<12.4 then p=mix(GOAL,{40.3,0},(t-9.6)/2.8,true)
 elseif t<13 then
  local a=RETURN_TURN*ease((t-12.4)/.6)
  p={FETCH[1]+.60*math.cos(a),FETCH[2]+.60*math.sin(a)}
 elseif t<23 then
  local fade=math.sin(PI*(t-13)/10)
  p=front(footballPosition(3,t),DRET,.60+.028*math.sin(t*12)*fade);arc=.035*math.abs(math.sin(t*12))*fade
 elseif t<24.2 then local k=(t-23)/1.2;p=mix(RETFOOT,HOMEFOOT,k);arc=.12*math.sin(PI*k)
 else p=HOMEFOOT end
 return p,arc
end
local function kickCue(t,start,contact,finish)
 if t<start or t>finish then return nil end
 if t<contact then
  local k=ease((t-start)/(contact-start));return {thigh=-26*k,knee=44*k,weight=k,cue="windup"}
 end
 local k=1-ease((t-contact)/(finish-contact))
 return {thigh=44*k,knee=9*k,weight=k,cue="kick"}
end
local function footballCue(index,t)
 if index==1 then
  local q=kickCue(t,3.02,3.35,3.9);if q then return q end
  if t>23.9 and t<24.5 then return {thigh=13,knee=22,weight=.55,cue="trap"}end
 elseif index==2 then
  local q=kickCue(t,6.3,6.65,7.18);if q then return q end
  if t>5.08 and t<5.65 then return {thigh=15,knee=23,weight=.55,cue="trap"}end
 else
  local q=kickCue(t,8.15,8.55,9.15)or kickCue(t,22.7,23,23.55);if q then return q end
  if t>7.85 and t<8.18 then return {thigh=13,knee=22,weight=.55,cue="trap"}end
 end
 return nil
end
local function rotateBone(q,name,pitch,yawAngle,roll,blend)
 local b=q.bones[name]
 local d=Q.AngleAxis(pitch or 0,b.pitch)
 if yawAngle and yawAngle~=0 then d=d*Q.AngleAxis(yawAngle,b.yaw)end
 if roll and roll~=0 then d=d*Q.AngleAxis(roll,b.roll)end
 b.t.localRotation=Q.Slerp(b.t.localRotation,b.rest*d,blend)
end
local function pose(q,p,moveDirection,speed,lookAt,cue,dt)
 q.speed=speed
 local run=clamp((speed-1.1)/1.3,0,1)
 local stride=1.04+.43*run
 q.gait=q.gait+speed*dt/stride*TAU
 local step=math.sin(q.gait);local moving=clamp(speed/.55,0,1)
 local breath=math.sin(s.time*1.5+q.phase)
 local amp=(21+13*run)*moving
 local thighL,thighR=amp*step,-amp*step
 local kneeL=math.max(0,math.sin(q.gait+.35))*(25+22*run)*moving
 local kneeR=math.max(0,-math.sin(q.gait+.35))*(25+22*run)*moving
 local armL,armR=-(15+9*run)*step*moving,(15+9*run)*step*moving
 local foreL,foreR=-9-23*run+4*step*moving,-9-23*run-4*step*moving
 local chest=2.6+4.3*run*moving+.6*breath
 local headYaw=3*math.sin(s.time*.6+q.phase)
 local target=moveDirection
 if speed<.12 and lookAt then target=lookAt-p;target.y=0 end
 if target and target.sqrMagnitude>.0001 then
  local h=yaw(target)
  if q.snapFacing then q.yaw=h;q.snapFacing=false
  else q.yaw=q.yaw+angleDelta(q.yaw,h)*(1-math.exp(-dt*7))end
 end
 q.t.rotation=Q.Euler(0,q.yaw,0)
 if lookAt then
  local d=lookAt-p;d.y=0;if d.sqrMagnitude>.01 then headYaw=clamp(angleDelta(q.yaw,yaw(d)),-20,20)end
 end
 if cue then
  thighR=cue.thigh;kneeR=cue.knee;thighL=-5*cue.weight
  armL=-11-15*cue.weight;armR=-5+13*cue.weight
  foreL=-18;foreR=-15;chest=4+5*cue.weight;q.action=cue.cue
 elseif q.station then
  local swing=math.sin(s.time*(q.station=="warmup" and 1.06 or .79)+q.phase)
  if q.station=="warmup" then
   armL=-48-27*swing;armR=-48+27*swing
   foreL=-15;foreR=-15;chest=4+3*swing;headYaw=5*swing;q.action="warmup"
  else
   local cheer=clamp(swing*2,0,1)
   armR=-20-68*cheer;foreR=-30-22*cheer;headYaw=10*swing;q.action="sideline"
  end
 else q.action=speed>.15 and(q.role=="足球"and "dribble-or-retrieve"or q.role=="慢跑"and "jog"or "walk")or "idle"end
 local bob=moving*(.012+.018*run)*math.abs(math.sin(q.gait))
 q.base=p;q.t.position=p+V(0,bob,0)
 -- Move anchors on every visible tick. Distant joints can update less
 -- frequently, staggered across students instead of posing an entire pack at once.
 if q.poseTicks>0 and s.time<(q.nextPose or 0) then return end
 local blend=1-math.exp(-math.max(dt,s.time-(q.lastPose or s.time))*18)
 q.lastPose=s.time
 q.nextPose=s.time+(q.station and .15 or .073)+.016*(q.phase%1)
 rotateBone(q,"pelvis",0,0,1.3*step*moving,blend)
 rotateBone(q,"thigh_L",thighL,0,0,blend);rotateBone(q,"thigh_R",thighR,0,0,blend)
 rotateBone(q,"shin_L",kneeL,0,0,blend);rotateBone(q,"shin_R",kneeR,0,0,blend)
 rotateBone(q,"arm_L",armL,0,-2*moving,blend);rotateBone(q,"arm_R",armR,0,2*moving,blend)
 rotateBone(q,"forearm_L",foreL,0,0,blend);rotateBone(q,"forearm_R",foreR,0,0,blend)
 rotateBone(q,"chest",chest,headYaw*.16,0,blend)
 rotateBone(q,"hood",1+.8*breath,headYaw,-1.1*breath,blend)
 q.poseTicks=q.poseTicks+1;s.poseUpdates=s.poseUpdates+1
end

-- Public-library check found Official asset9782714945026 (校园_可踢足球),
-- but it is a27,312-face gameplay WPrefab. This isolated module imports nothing.
-- Its only new small prop is a shared native sphere with original football UV.
local function footballTexture()
 local phi=(1+math.sqrt(5))/2
 local raw={}
 for _,a in ipairs({-1,1})do for _,b in ipairs({-1,1})do
  raw[#raw+1]={0,a,b*phi};raw[#raw+1]={a,b*phi,0};raw[#raw+1]={b*phi,0,a}
 end end
 local sites={}
 local function add(p,black)
  local n=math.sqrt(p[1]^2+p[2]^2+p[3]^2)
  sites[#sites+1]={p[1]/n,p[2]/n,p[3]/n,black}
 end
 local function d2(a,b)return (a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2 end
 for _,p in ipairs(raw)do add(p,true)end
 for i=1,#raw-2 do for j=i+1,#raw-1 do for k=j+1,#raw do
  if math.abs(d2(raw[i],raw[j])-4)<.00001 and math.abs(d2(raw[i],raw[k])-4)<.00001 and math.abs(d2(raw[j],raw[k])-4)<.00001 then
   add({raw[i][1]+raw[j][1]+raw[k][1],raw[i][2]+raw[j][2]+raw[k][2],raw[i][3]+raw[j][3]+raw[k][3]},false)
  end
 end end end
 if #sites~=32 then error("campus-life-football-panel-topology")end
 local w,h=256,128
 local texture=U.Texture2D(w,h,U.TextureFormat.RGBA32,true)
 s.owned[#s.owned+1]=texture
 texture.name="共青场 · 原创黑白足球UV";texture.wrapMode=U.TextureWrapMode.Repeat
 texture.filterMode=U.FilterMode.Bilinear
 local pixels=CS.System.Array.CreateInstance(typeof(U.Color),w*h)
 for y=0,h-1 do
  local p=(y+.5)/h*PI;local sy,cy=math.sin(p),math.cos(p)
  for x=0,w-1 do
   local a=(x+.5)/w*TAU;local dx,dy,dz=math.cos(a)*sy,cy,math.sin(a)*sy
   local first,second,black=-math.huge,-math.huge,false
   for _,q in ipairs(sites)do
    local score=dx*q[1]+dy*q[2]+dz*q[3]
    if score>first then second=first;first=score;black=q[4]elseif score>second then second=score end
   end
   local seam=clamp((first-second)/.0055,0,1)
   local grain=.004*math.sin(x*2.71+y*1.73)
   local base=black and .075 or .94+grain
   local r=.055+(base-.055)*seam
   pixels[y*w+x]=U.Color(r,r+(black and .008 or .006),r+(black and .014 or .003),1)
  end
 end
 texture:SetPixels(pixels);texture:Apply(true,true)
 s.ballTexture=true;return texture
end
local function createBall(texture,n)
 local o=U.GameObject.CreatePrimitive(U.PrimitiveType.Sphere)
 o.name="共青场 · 黑白足球 "..n;o.transform:SetParent(s.root.transform,false)
 o.transform.localScale=V.one*(BALL_R*2)
 o:GetComponent(typeof(U.Collider)).enabled=false
 local renderer=o:GetComponent(typeof(U.Renderer))
 if not s.ballMaterial then
  local m=U.Material(renderer.sharedMaterial);m.name="共青场足球 · 皮革与拼片"
  s.owned[#s.owned+1]=m;s.ballMaterial=m
  local assigned=false
  for _,key in ipairs({"_BaseMap","_MainTex"})do if m:HasProperty(key)then m:SetTexture(key,texture);assigned=true end end
  if not assigned then destroy(o);error("campus-life-football-shader-has-no-uv-texture")end
  for _,key in ipairs({"_BaseColor","_Color"})do if m:HasProperty(key)then m:SetColor(key,U.Color(1,1,1,1))end end
  if m:HasProperty("_Metallic")then m:SetFloat("_Metallic",0)end
  if m:HasProperty("_Smoothness")then m:SetFloat("_Smoothness",.20)end
  if m:HasProperty("_Glossiness")then m:SetFloat("_Glossiness",.20)end
 end
 renderer.sharedMaterial=s.ballMaterial
 return {object=o,t=o.transform,last=nil,turn=Q.identity}
end
local function buildPopulation()
 local texture=footballTexture()
 local sets={{"sport","mint","red"},{"rugby","coral","teal"}}
 for g=1,2 do
  local group={sign=g==1 and 1 or -1,offset=g==1 and 0 or 15.37,players={},ball=createBall(texture,g)}
  for i=1,3 do
   local q=createPerson(sets[g][i],"足球",(g-1)*3+i,1.68+.026*((i+g)%5))
   q.group=g;q.playerIndex=i;group.players[i]=q
  end
  s.groups[g]=group
 end
 local paths={}
 for i,r in ipairs({28,29.9,31.8,33.7,36.9,38.4})do paths[i]=ovalSamples(r)end
 local looks={"red","mint","sport","coral","denim","cream","rugby","teal"}
 local runner=0
 -- Loose packs on both straights and the bends, with staggered starts in
 -- adjacent lanes. Packmates share lap time so they stay together on curves.
 for g,pack in ipairs({{.03,4,1},{.20,3,2},{.39,4,1},{.61,3,2},{.82,4,1}})do
  for j=0,pack[2]-1 do
   runner=runner+1
   local q=createPerson(looks[(runner+g)%#looks+1],"慢跑",runner,1.66+.026*((runner+1)%6))
   q.path=paths[pack[3]+j%2]
   q.start=q.path.length*pack[1]-math.floor(j/2)*3.8-(j%2)*1.1
   q.pace=q.path.length/(139+g*2.8)
  end
 end
 local walkers={"sky","cream","reader","coral","ivory","cafe","teal","red"}
 for i,key in ipairs(walkers)do
  local q=createPerson(key,"散步",i,1.65+.033*(i%5))
  local pair=math.floor((i-1)/2);local side=(i-1)%2
  q.path=paths[5+side];q.pace=q.path.length/(329+pair*9)
  q.start=q.path.length*(.09+pair*.237)-side*.8
 end
 -- The outer grass strips sit between the touchlines and the blue track.
 -- Face warm-up partners and the play, leaving the pitch and track open.
 local sidelines={
  {-20,-21,"warmup","mint",-18,-18},{-17,-19,"warmup","coral",-20,-21},
  {-15,-22,"warmup","cream",-17,-19},{-21,-17.7,"warmup","denim",-17,-19},
  {12,21.5,"warmup","sport",15,19},{15,19,"warmup","red",12,21.5},
  {17.8,22,"warmup","sky",15,19},{11,18.2,"warmup","ivory",15,19},
  {26,-18.6,"watch","rugby",23,2},{27.6,-19.6,"watch","ivory",23,2},
  {-31,18.4,"watch","coral",-24,2},{-29.2,19.3,"watch","teal",-24,2}}
 for i,row in ipairs(sidelines)do
  local q=createPerson(row[4],row[3]=="warmup" and "热身" or "场边观赛",i,1.64+.033*(i%5))
  q.station=row[3];q.spot=world({row[1],row[2]});q.look=world({row[5],row[6]});q.snapFacing=true
 end
end
local function updatePopulation(dt)
 for _,g in ipairs(s.groups)do
  local t=(s.time+g.offset)%CYCLE
  local bp,arc=ballPosition(t);local ball=world(bp,FLOOR_Y+BALL_R+arc,g.sign)
  local old=g.ball.last
  if old then local d=ball-old;d.y=0;if d.sqrMagnitude>.0000001 then
   local axis=V.Cross(V.up,d.normalized)
   g.ball.turn=Q.AngleAxis(d.magnitude/BALL_R*180/PI,axis)*g.ball.turn
  end end
  g.ball.t.position=ball;g.ball.t.rotation=g.ball.turn;g.ball.last=ball
  for i,q in ipairs(g.players)do
   local at=footballPosition(i,t)
   local before=footballPosition(i,math.max(0,t-.02));local after=footballPosition(i,math.min(CYCLE-.0001,t+.02))
   local p=world(at,FOOT_Y,g.sign);local d=world(after,FOOT_Y,g.sign)-world(before,FOOT_Y,g.sign)
   local speed=d.magnitude/.04
   pose(q,p,d.sqrMagnitude>.000001 and d.normalized or V.zero,speed,ball,footballCue(i,t),dt)
  end
 end
 for _,q in ipairs(s.people)do if q.path then
  local distance=q.start+s.time*q.pace;local p,d=samplePath(q.path,distance)
  pose(q,p,d,q.pace,nil,nil,dt)
 elseif q.station then
  pose(q,q.spot,V.zero,0,q.look,nil,dt)
 end end
end

function Initialize(owner)
 if s.ready then return true end
 local t=transformOf(owner);if not t then s.error="campus-life-owner-transform-required";return false,s.error end
 s.sources={};s.warnings={}
 local ok,reason=findSources(t)
 if not ok then s.error=reason;return false,reason end
 local success,why=pcall(function()
  s.root=U.GameObject("第四段 · 共青场校园活动（独立）")
  s.root.transform:SetParent(t,true)
  buildPopulation();updatePopulation(1/60)
  if #s.people~=MAX_PEOPLE then error("campus-life-incomplete-population")end
  s.root:SetActive(false);s.ready=true;s.error=""
 end)
 if not success then
  local message="campus-life-initialize:"..tostring(why)
  OnDestroy();s.error=message;return false,message
 end
 return true
end
function Tick(dt,visible,flightDistance)
 if not s.ready then return false,"campus-life-not-ready"end
 if not finite(dt)or dt<0 then s.error="campus-life-invalid-delta-time";return false,s.error end
 if type(visible)=="number"then flightDistance=visible;visible=nil end
 dt=clamp(dt,0,.12);s.time=s.time+dt
 if not finite(flightDistance)then
  local ok,d=pcall(function()
   local camera=CS.DouyinCameraService.GetCamera()
   return camera and(camera.transform.position-CENTER).magnitude or nil
  end)
  flightDistance=ok and d or nil
 end
 local show=visible==true or visible~=false and finite(flightDistance)and flightDistance<225
 local activated=show and not s.visible
 if s.visible~=show then s.visible=show;s.root:SetActive(show);s.accumulator=0 end
 if not show or dt==0 then return true end
 if activated then
  for _,q in ipairs(s.people)do q.snapFacing=true end
  for _,g in ipairs(s.groups)do g.ball.last=nil end
  updatePopulation(dt);s.updates=s.updates+1;return true
 end
 local cadence=finite(flightDistance)and(flightDistance>150 and 1/15 or flightDistance>85 and 1/30 or 0)or 0
 s.accumulator=s.accumulator+dt
 if s.accumulator+1e-7<cadence then return true end
 local step=s.accumulator;s.accumulator=0;updatePopulation(step);s.updates=s.updates+1
 return true
end
function GetState()
 local roles,variants,people={},{},{}
 for _,q in ipairs(s.people)do
  roles[q.role]=(roles[q.role]or 0)+1;variants[q.source]=(variants[q.source]or 0)+1
  people[#people+1]={name=q.object.name,role=q.role,source=q.source,height=q.height,
   position=plain(q.t.position),speed=q.speed,action=q.action,poseTicks=q.poseTicks,joints=#NEED}
 end
 local balls={};for _,g in ipairs(s.groups)do balls[#balls+1]={position=plain(g.ball.t.position),phase=(s.time+g.offset)%CYCLE}end
 local names={};for name in pairs(s.sourceNames)do names[#names+1]=name end;table.sort(names)
 return {ready=s.ready,error=s.error,visible=s.visible,time=s.time,updates=s.updates,npcCount=#s.people,
  maxNPC=MAX_PEOPLE,roles=roles,variants=variants,sourceNames=names,people=people,balls=balls,
  footballUV=s.ballTexture,footballPropSource="Original procedural32-panel UV on shared native sphere; public Official football WPrefab inspected but not imported",
  poseUpdates=s.poseUpdates,renderRootFallbacks=s.renderRootFallbacks,warnings=s.warnings,
  center=plain(CENTER),floorY=FLOOR_Y,trackInnerRadius=25.596,trackOuterRadius=39.816,
  nativeVisualVerified=false,ownsInput=false,ownsCamera=false,ownsCollision=false,created=s.created,removed=s.removed}
end
-- Positions use the unrotated east-interior furniture plan, which is also the
-- source mesh for Hexi. A seat key is a table and a side, never a free-space guess.
local DINERS={
 {"ivory",40.41,-22.04,-1,-1,"夹菜"},{"rugby",40.41,-22.04,1,-1,"聊天"},
 {"reader",40.41,-22.04,-1,1,"点头"},{"sky",40.41,-22.04,1,1,"举杯"},
 {"teal",41.71,-23.06,-1,-1,"端碗"},{"faculty",41.71,-23.06,1,1,"夹菜"},
 {"cafe",43.01,-22.04,1,-1,"举杯"},{"cream",43.01,-22.04,-1,1,"聊天"},
 {"denim",48.99,-23.06,-1,1,"夹菜"},{"mint",48.99,-23.06,1,1,"聊天"},
 {"sport",48.99,-23.06,1,-1,"点头"},{"reader",48.99,-23.06,-1,-1,"端碗"},
 {"coral",50.34,-23.06,1,-1,"夹菜"},{"sky",50.34,-23.06,-1,1,"举杯"},
 {"cream",41.59,-20.70,0,-1,"独自用餐"},{"ivory",51.42,-20.69,0,1,"夹菜"},
 {"faculty",51.42,-20.69,0,-1,"聊天"},
 -- Near the two entrance-side table banks. The nearest added seat is 5.3m
 -- from the sampled player path; the two central aisles and hero table stay free.
 {"mint",43.01,-22.04,-1,-1,"夹菜"},{"denim",43.01,-22.04,1,1,"聊天"},
 {"sky",42.36,-22.04,-1,-1,"端碗"},{"reader",42.36,-22.04,1,-1,"点头"},
 {"coral",42.36,-22.04,-1,1,"举杯"},
 {"faculty",48.99,-22.04,-1,-1,"聊天"},{"teal",48.99,-22.04,1,-1,"夹菜"},
 {"ivory",48.99,-22.04,-1,1,"举杯"},{"sport",48.99,-22.04,1,1,"端碗"},
}
local OTHERS={
 {"denim",44.10,-21.05,"端盘往来"},{"teal",48.52,-23.58,"等候点餐"},
 {"coral",48.52,-23.31,"看窗口菜单"},{"sky",41.45,-24.67,"后厨分菜"},
 {"cream",46.70,-24.70,"后厨搅汤"},
}
local D=nil
local function turnedProp(kind,profile,color)
 local sides=18;local nv=#profile*sides;local ni=(#profile-1)*sides*6
 local vv=CS.System.Array.CreateInstance(typeof(V),nv)
 local ii=CS.System.Array.CreateInstance(typeof(CS.System.Int32),ni)
 for j,k in ipairs(profile)do
  for i=0,sides-1 do
   local a=i*TAU/sides;local top=(j-1)*sides;vv[top+i]=V(k[2]*math.cos(a),k[1],k[2]*math.sin(a))
   if j<#profile then
    local b=top+(i+1)%sides;local t=(top+i)*6;local n=top+i
    ii[t]=n;ii[t+1]=n+sides;ii[t+2]=b+sides;ii[t+3]=n;ii[t+4]=b+sides;ii[t+5]=b
   end
  end
 end
 local m=U.Mesh();m.name="食堂餐具 · "..kind;m.vertices=vv;m.triangles=ii;m:RecalculateNormals();m:RecalculateBounds()
 local sh=U.Shader.Find("Universal Render Pipeline/Lit")or U.Shader.Find("Standard")or U.Shader.Find("Sprites/Default")
 local mat=U.Material(sh);mat.name=m.name
 if mat:HasProperty("_BaseColor")then mat:SetColor("_BaseColor",color)else mat.color=color end
 D.owned[#D.owned+1]=m;D.owned[#D.owned+1]=mat
 D.shapes[kind]={mesh=m,material=mat}
end
local function utensil(kind,parent)
 local part=D.shapes[kind];local o=U.GameObject("食堂 · "..kind);o.transform:SetParent(parent,false)
 o:AddComponent(typeof(U.MeshFilter)).sharedMesh=part.mesh
 o:AddComponent(typeof(U.MeshRenderer)).sharedMaterial=part.material
 return o.transform
end
local function kitchenApron()
 -- Curved cotton bib and skirt, with side ties and narrow neck straps. Its
 -- silhouette follows the animated chest; nobody's existing outfit is recoloured.
 local rows={{-.38,.234,.133},{-.30,.225,.158},{-.13,.207,.162},{0,.196,.151},
  {.04,.185,.155},{.22,.137,.152},{.32,.106,.139}}
 local verts,faces={},{ }
 local function v(x,y,z)verts[#verts+1]=V(x,y,z);return #verts-1 end
 local function face(a,b,c)
  for _,n in ipairs({a,b,c})do faces[#faces+1]=n end
 end
 local function quad(a,b,c,d)face(a,b,c);face(a,c,d)end
 for i,r in ipairs(rows)do
  for j=0,8 do
   local f=(j-4)/4;v(f*r[2],r[1]-.012*f*f,r[3]-.086*f*f+.005*math.cos(f*3*PI))
   if i>1 and j>0 then local k=#verts-1;quad(k-10,k-9,k,k-1)end
  end
 end
 for _,h in ipairs({-1,1})do
  local function ribbon(points,w)
   local prev=nil
   for _,p in ipairs(points)do local a=v(p[1]-w*.5,p[2],p[3]);local b=v(p[1]+w*.5,p[2],p[3])
    if prev then quad(prev[1],prev[2],b,a)end;prev={a,b}
   end
  end
  ribbon({{h*.085,.316,.124},{h*.088,.41,.081},{h*.084,.445,-.018},{h*.092,.36,-.096}},.022)
  local prev=nil
  for i=0,8 do local a=i*PI/8
   local x=h*(.188*math.sin(a)+.103*math.abs(math.cos(a)));local z=.141*math.cos(a)
   local l=v(x,-.002,z);local k=v(x,.021,z);if prev then quad(prev[1],prev[2],k,l)end;prev={l,k}
  end
 end
 local vv=CS.System.Array.CreateInstance(typeof(V),#verts);for i,p in ipairs(verts)do vv[i-1]=p end
 local ii=CS.System.Array.CreateInstance(typeof(CS.System.Int32),#faces);for i,n in ipairs(faces)do ii[i-1]=n end
 local m=U.Mesh();m.name="食堂后厨 · 棉布围裙裁片";m.vertices=vv;m.triangles=ii;m:RecalculateNormals();m:RecalculateBounds()
 local mat=U.Material(D.shapes["白瓷杯"].material);mat.name="食堂后厨 · 墨绿棉布"
 local green=U.Color(.115,.30,.25,1);if mat:HasProperty("_BaseColor")then mat:SetColor("_BaseColor",green)else mat.color=green end
 if mat:HasProperty("_Smoothness")then mat:SetFloat("_Smoothness",.18)end
 if mat:HasProperty("_Cull")then mat:SetInt("_Cull",0)end
 D.shapes["围裙"]={mesh=m,material=mat};D.owned[#D.owned+1]=m;D.owned[#D.owned+1]=mat
end
local function dressCook(q)
 local apron=utensil("围裙",D.root.transform);apron.rotation=q.t.rotation
 apron.position=q.bones.pelvis.t.position+V.up*.08;apron:SetParent(q.bones.chest.t,true)
 local cap=utensil("厨师便帽",D.root.transform);cap.rotation=q.t.rotation
 cap.position=q.t.position+V.up*(q.height-.085);cap:SetParent(q.bones.hood.t,true)
end
local function actorTray(q,seated)
 local go=U.Object.Instantiate(D.meal.gameObject,D.root.transform);go:SetActive(true);quietCopy(go)
 go.name="食堂 · 精选套餐 "..#D.people
 local rr=go:GetComponentsInChildren(typeof(U.Renderer),true);local b=nil
 for i=0,rr.Length-1 do if b then b:Encapsulate(rr[i].bounds)else b=rr[i].bounds end end
 if not b then destroy(go);return end
 local wrap=U.GameObject("食堂 · 用餐托盘");wrap.transform:SetParent(D.root.transform,false)
 local k=(seated and .34 or .48)/math.max(b.size.x,b.size.z)
 go.transform.position=go.transform.position-V(b.center.x,b.min.y,b.center.z)
 go.transform:SetParent(wrap.transform,true);wrap.transform.localScale=V.one*k
 q.tray=wrap.transform
end
local function newDiner(i)
 local prop=DINERS[i];local floor=.497
 if prop then
  local key,x,z,col,side,activity=prop[1],prop[2],prop[3],prop[4],prop[5],prop[6]
  local q=createPerson(key,activity,i,1.60+(i%6)*.035,D)
  local chair=D.at(x+col*.079,z+side*(col==0 and .177 or .143),.990)
  local tableCenter=D.at(x+col*.079,z,1.263)
  local dir=V(tableCenter.x-chair.x,0,tableCenter.z-chair.z).normalized
  q.t.position=chair;q.t.rotation=Q.LookRotation(dir,V.up);q.t.position=q.t.position+(chair+V.up*.075-q.bones.pelvis.t.position)
  q.seated=true;q.home=chair;q.forward=dir;q.table=tableCenter;q.act=activity
  actorTray(q,true)
  if q.tray then q.tray.position=tableCenter-dir*(col==0 and .20 or .16);q.tray.rotation=Q.LookRotation(dir,V.up)end
  if activity=="举杯"then q.cup=utensil("白瓷杯",D.root.transform)
  elseif activity=="端碗"then q.bowl=utensil("青瓷碗",D.root.transform)
  elseif activity=="夹菜"or activity=="独自用餐"then
   q.chop={utensil("木筷",D.root.transform),utensil("木筷",D.root.transform)}
  end
  return q
 end
 local spec=OTHERS[i-#DINERS];local key,x,z,job=spec[1],spec[2],spec[3],spec[4]
 local q=createPerson(key,job,i,1.62+(i%4)*.035,D)
 q.act=job;q.home=D.at(x,z,floor);q.t.position=q.home
 q.target=q.act=="端盘往来"and D.at(x,z-1.9,floor)or D.at(x,z+(i>#DINERS+3 and .45 or -.45),floor)
 q.forward=(q.target-q.home).normalized;q.t.rotation=Q.LookRotation(q.forward,V.up);q.yaw=yaw(q.forward)
 if job=="端盘往来"then actorTray(q,false)
 elseif job=="后厨搅汤"or job=="后厨分菜"then
  dressCook(q)
  q.handle=utensil("长柄",D.root.transform);q.spoon=utensil("分菜勺",D.root.transform)
 end
 return q
end
local function wrist(q,side)
 local e=q.bones["forearm_"..side].t.position
 return e+(e-q.bones["arm_"..side].t.position)*.94
end
local function diningPose(q,dt)
 local t=D.time*(.77+(q.phase%.41))+q.phase*2.4
 local sigh=math.sin(t*1.46);local eat=ease((math.sin(t*.93)-.05)/.79);local speak=math.sin(t*2.3)
 local blend=dt>=.4 and 1 or 1-math.exp(-dt*14)
 local aL,aR,fL,fR=-15,-18,-22,-28;local lean,look,tilt=1,4*math.sin(t*.41),sigh
 local thighL,thighR,shinL,shinR=0,0,2,3
 if q.seated then
  thighL=-78+2*sigh;thighR=-75;shinL=89;shinR=82;lean=7+.8*sigh
  if q.act=="夹菜"or q.act=="独自用餐"then
   aR=-48+12*eat;fR=-24-72*eat;aL=-27;fL=-40;lean=10-5*eat;tilt=4+5*(1-eat)
  elseif q.act=="举杯"or q.act=="端碗"then
   aR=-40-8*eat;fR=-33-57*eat;aL=q.bowl and aR+3 or -24;fL=q.bowl and fR+5 or -40;tilt=-5*eat
  elseif q.act=="聊天"then
   aR=-28-10*eat;fR=-43-16*eat;look=5+8*math.sin(t*.57);tilt=2*speak;lean=3+eat*3
  else look=-6+6*math.sin(t*.51);tilt=7*math.max(0,speak);lean=4 end
 elseif q.act=="端盘往来"then
  local k=(1-math.cos(t*.22))*.5;q.t.position=V.Lerp(q.home,q.target,k)
  local want=yaw(q.forward)+(math.sin(t*.22)<0 and 180 or 0)
  q.yaw=q.yaw+angleDelta(q.yaw,want)*(1-math.exp(-dt*4.5));q.t.rotation=Q.Euler(0,q.yaw,0)
  local step=math.sin(t*4.2)*math.abs(math.sin(t*.22));thighL=-19*step;thighR=19*step
  shinL=2+21*math.max(0,step);shinR=2+21*math.max(0,-step);aR=-26;aL=-26;fL=-61;fR=-61
 elseif q.handle then
  aR=-42-13*math.sin(t*1.4);fR=-29-15*sigh;aL=-25;fL=-38;lean=7+3*sigh;tilt=8
 else
  aL=-12;aR=-13-7*eat;fR=-18-16*eat;tilt=q.act=="看窗口菜单"and -7 or 2
 end
 rotateBone(q,"thigh_L",thighL,0,-2,blend);rotateBone(q,"shin_L",shinL,0,0,blend)
 rotateBone(q,"thigh_R",thighR,0,2,blend);rotateBone(q,"shin_R",shinR,0,0,blend)
 rotateBone(q,"arm_L",aL,0,-3,blend);rotateBone(q,"arm_R",aR,0,4,blend)
 rotateBone(q,"forearm_L",fL,0,0,blend);rotateBone(q,"forearm_R",fR,0,0,blend)
 rotateBone(q,"chest",lean,look*.23,0,blend);rotateBone(q,"hood",tilt,look,0,blend)
 local hand=wrist(q,"R");local dir=q.t.forward
 if q.chop then
  local tip=V.Lerp(dir*.17-V.up*.10,dir*.10+V.up*.14,eat)
  for i,h in ipairs(q.chop)do h.position=hand+q.t.right*((i-1.5)*.015);h.rotation=Q.FromToRotation(V.up,tip.normalized)end
 elseif q.cup then q.cup.position=hand+dir*.025-V.up*.032;q.cup.rotation=q.t.rotation*Q.Euler(-24*eat,0,0)
 elseif q.bowl then q.bowl.position=(hand+wrist(q,"L"))*.5+dir*.07;q.bowl.rotation=q.t.rotation*Q.Euler(-10*eat,0,0)
 elseif q.handle then
  local tip=dir*(.21+.035*math.sin(t*1.4))+q.t.right*(.06*sigh)-V.up*.16
  q.handle.position=hand;q.handle.rotation=Q.FromToRotation(V.up,tip.normalized)
  q.spoon.position=hand+tip.normalized*.33-V.up*.025;q.spoon.rotation=q.t.rotation
 elseif q.tray and not q.seated then q.tray.position=(hand+wrist(q,"L"))*.5+dir*.06+V.up*.025;q.tray.rotation=q.t.rotation end
 q.poseTicks=q.poseTicks+1
end
local function beginRoomSound()
 -- Original, wordless room tone. No speech recording or third-party sound is used.
 local rate=9000
 D.sound={rate=rate,done=0,murmurSize=rate*4,clinkSize=math.floor(rate*.45),nextTap=3.2,voices={}}
 local a=D.sound
 a.murmur=U.AudioClip.Create("河西食堂 · 午间交谈底声",a.murmurSize,1,rate,false)
 a.clink=U.AudioClip.Create("河西食堂 · 轻碰瓷碗",a.clinkSize,1,rate,false)
 D.owned[#D.owned+1]=a.murmur;D.owned[#D.owned+1]=a.clink
 for i,p in ipairs({{41.25,-22.1},{49.3,-22.0},{46,-24.35}})do
  local o=U.GameObject("河西食堂 · 环境声源 "..i);o.transform:SetParent(D.root.transform,true);o.transform.position=D.at(p[1],p[2],1.65)
  local source=o:AddComponent(typeof(U.AudioSource));source.playOnAwake=false;source.spatialBlend=.76
  source.rolloffMode=U.AudioRolloffMode.Linear;source.minDistance=4;source.maxDistance=42;source.dopplerLevel=0
  source.volume=i==3 and .13 or .21;a.voices[i]=source
 end
end
local function roomSound(dt)
 local a=D.sound;if not a then return end
 if not a.playing then
  local chatter=a.done<a.murmurSize
  local pos=chatter and a.done or a.done-a.murmurSize;local size=chatter and a.murmurSize or a.clinkSize
  local count=math.min(768,size-pos)
  local block=CS.System.Array.CreateInstance(typeof(CS.System.Single),count)
  for j=0,count-1 do
   local t=(pos+j)/a.rate
   if chatter then
    local v=0
    for voice=1,3 do
     local u=t+voice*.79;local f=voice==1 and 123 or voice==2 and 201 or 153
     local syll=(u*(3.1+voice*.21))%1;local envelope=math.sin(PI*syll)^1.8
     local phrase=ease((math.sin(u*(2.6+voice*.52))+.45)*1.6)
     local h=TAU*f*u+.65*math.sin(5.4*u+voice)
     v=v+envelope*phrase*(.062*math.sin(h)+.033*math.sin(h*3)+.024*math.sin(h*5+.6*math.sin(3*u))+.011*math.sin(h*9))
    end
    block[j]=v*math.min(1,t/.13,(4-t)/.17)
   else
    local attack=math.min(1,t/.002)
    block[j]=attack*(.28*math.exp(-t*18)*math.sin(TAU*1420*t)+.17*math.exp(-t*25)*math.sin(TAU*2207*t)+.08*math.exp(-t*38)*math.sin(TAU*3104*t))
   end
  end
  (chatter and a.murmur or a.clink):SetData(block,pos);a.done=a.done+count
  if a.done>=a.murmurSize+a.clinkSize then
   for i=1,2 do local g=a.voices[i];g.clip=a.murmur;g.loop=true;g.pitch=i==1 and .94 or 1.09
    g.time=i==1 and 0 or 1.57;g:Play()
   end
   a.playing=true;a.nextTap=D.time+1.4
  end
 elseif D.time>=a.nextTap then
  a.taps=(a.taps or 0)+1;a.nextTap=D.time+3.6+(a.taps*1.37)%3.9
  local g=a.voices[3];g.transform.position=D.at(a.taps%2==0 and 48.99 or 43.01,-22.04,1.3)
  g.pitch=.9+(a.taps*.073)%.24;g:PlayOneShot(a.clink,.72)
 end
end
function InitializeDining(owner,coord,meal)
 if D then return not D.error,D.error end
 if not owner or not coord or not meal then return false,"dining-model-not-loaded"end
 if not s.sources.sport then local ok,why=findSources(owner);if not ok then return false,why end end
 D={at=coord,meal=meal,root=U.GameObject("河西食堂 · 午餐师生与后厨"),limit=#DINERS+#OTHERS,people={},sourceNames={},created=0,renderRootFallbacks=0,time=0,next=1,shapes={},owned={}}
 D.root.transform:SetParent(owner,true)
 turnedProp("白瓷杯",{{0,.001},{.006,.030},{.012,.033},{.091,.040},{.095,.039},{.095,.035},{.082,.033},{.015,.027}},U.Color(.87,.91,.85,1))
 turnedProp("青瓷碗",{{0,.001},{.004,.034},{.015,.037},{.041,.070},{.063,.081},{.064,.077},{.040,.062},{.014,.028}},U.Color(.65,.83,.76,1))
 turnedProp("木筷",{{0,.004},{.023,.0044},{.162,.0021},{.205,.0018},{.206,.001}},U.Color(.41,.20,.09,1))
 turnedProp("长柄",{{0,.008},{.04,.009},{.053,.005},{.33,.004}},U.Color(.54,.57,.55,1))
 turnedProp("分菜勺",{{0,.001},{.010,.025},{.031,.048},{.046,.052},{.046,.049},{.016,.027},{.005,.002}},U.Color(.62,.68,.66,1))
 turnedProp("厨师便帽",{{0,.095},{.006,.116},{.032,.118},{.055,.119},{.077,.116},{.091,.104},{.094,.001}},U.Color(.92,.91,.85,1))
 kitchenApron()
 if not gameAudio("Present")then beginRoomSound()end
 return true
end
function TickDining(dt,viewer)
 if not D or D.error or not viewer then return end
 D.time=D.time+dt
 roomSound(dt)
 if D.next<=D.limit then
  local ok,q=pcall(newDiner,D.next)
  if not ok then D.error=tostring(q);return end
  q.elapsed=.5;D.next=D.next+1
 end
 for _,q in ipairs(D.people)do
  q.elapsed=(q.elapsed or 0)+dt;local d=(viewer-q.t.position).sqrMagnitude
  local cadence=d>28*28 and .21 or d>14*14 and .11 or .045
  if q.elapsed>=cadence then diningPose(q,q.elapsed);q.elapsed=0 end
 end
end
function GetDiningState()
 local roles={};if D then for _,q in ipairs(D.people)do roles[q.act]=(roles[q.act]or 0)+1 end end
 return {ready=D~=nil and not D.error and D.next>D.limit,count=D and #D.people or 0,seats=#DINERS,
  workers=D and (roles["后厨分菜"]or 0)+(roles["后厨搅汤"]or 0)or 0,roles=roles,error=D and D.error,
  ambient=D and D.sound and D.sound.playing==true or false,clinks=D and D.sound and D.sound.taps or 0}
end
function DisposeDining()
 if not D then return end
 destroy(D.root);for _,o in ipairs(D.owned)do destroy(o)end;D=nil
end
function OnDestroy()
 DisposeDining()
 if s.root then destroy(s.root);s.root=nil end
 for _,o in ipairs(s.owned)do destroy(o)end
 local removed=s.created;s=fresh();s.removed=removed
end
