---@id cc619e75-ea0d-4d15-9fda-0f1ed78a96ba
---@sourceScriptId 27189ef5-20ba-4103-b6fd-70a4c228d334
---@referenceName campus-stage-one.lua
---@displayName 第一段三跑道与群贤堂登顶
-- Fixed finite course. The Flower controller remains the only physics owner.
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
local Effect=require("official.effect.playback")
local scope,scopeError=Scope.from(self)
local s={ready=false,phase="ROAD",age=0,time=0,score=0,collected={},collisions=0,
 progress=0,lane=0,laneOffset=0,stars={},pool={},gates={},platforms={},history={},
 error="",recoveries={},launches=0,landingAssist=0,cinematicLines={},complete=false}
local plan,style,ground,edgeVisual
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function smooth(v)v=clamp(v,0,1);return v*v*(3-2*v)end
local function dist(a,b)local x,z=a.x-b.x,a.z-b.z;return math.sqrt(x*x+z*z)end
local function vec(p)return {x=p.x,y=p.y,z=p.z}end
local function world(x,z,y)return self.transform:TransformPoint(V3(-x,y or 0,-z))end
local function change(p)
 s.phase=p;s.age=0;gameAudio("Phase","one",p,s.actor and s.actor.position);s.history[#s.history+1]={phase=p,time=s.time,progress=s.progress}
end
local function notice(text,seconds)s.notice=text;s.noticeUntil=s.time+(seconds or 2.4)end
local function cleanModel(o)
 for _,typ in ipairs({typeof(U.Collider),typeof(U.Animation),typeof(U.Animator)})do
  local all=o:GetComponentsInChildren(typ,true)
  for i=0,all.Length-1 do all[i].enabled=false end
 end
end
local function energyMaterial(o,key)
 if key=="star"or key=="backpack"then return end
 s.energyCache=s.energyCache or {};s.energyMaterials=s.energyMaterials or {}
 local rs=o:GetComponentsInChildren(typeof(U.Renderer),true)
 for i=0,rs.Length-1 do
  local r=rs[i];local mats=r.sharedMaterials
  for j=0,mats.Length-1 do
   local source=mats[j];local id=key..":"..source:GetInstanceID();local m=s.energyCache[id]
   if not m then m=U.Material(source);style.ApplyMaterial(m,key);s.energyCache[id]=m;s.energyMaterials[#s.energyMaterials+1]=m end
   mats[j]=m
  end
  r.sharedMaterials=mats;r.shadowCastingMode=U.Rendering.ShadowCastingMode.Off;r.receiveShadows=false
 end
end
local function model(key,name,p,width,height,depth,yaw,parent)
 local source=s.templates[key]
 if not source then error("missing paid model template: "..key)end
 local pivot=U.GameObject(name);pivot.transform:SetParent(parent or s.root.transform,true)
 pivot.transform.position=p;pivot.transform.rotation=U.Quaternion.Euler(0,yaw or 0,0)
 local o=U.Object.Instantiate(source.gameObject,pivot.transform);o:SetActive(true);cleanModel(o)
 o.transform.localPosition=V3.zero;o.transform.localRotation=U.Quaternion.identity;o.transform.localScale=V3.one
 -- Prepared templates have exact unit dimensions and a bottom-centered pivot.
 o.transform.localScale=V3(width,height,depth)
 energyMaterial(o,key)
 return pivot
end
local function box(name,p,size,yaw,parent)
 local o=U.GameObject(name);o.transform:SetParent(parent or s.root.transform,true)
 o.transform.position=p;o.transform.rotation=U.Quaternion.Euler(0,yaw or 0,0)
 local c=o:AddComponent(typeof(U.BoxCollider));c.size=size;c.center=V3(0,-size.y*.5,0)
 return o,c
end
local function discCollider(name,p,radius)
 if U.Application.isMobilePlatform then
  local holder=U.GameObject(name);holder.transform:SetParent(s.root.transform,true);holder.transform.position=p
  local parts={}
  for _,size in ipairs({V3(1.9,.18,.60),V3(.60,.18,1.9),V3(1.41,.18,1.41)}) do
   local c=holder:AddComponent(typeof(U.BoxCollider));c.center=V3(0,-.09,0)
   c.size=V3(size.x*radius,size.y,size.z*radius);parts[#parts+1]=c
  end
  return holder,parts[1],parts
 end
 local count=24;local vertices=CS.System.Array.CreateInstance(typeof(V3),count*2+2)
 local triangles=CS.System.Array.CreateInstance(typeof(CS.System.Int32),count*12)
 vertices[0]=V3.zero;vertices[count+1]=V3(0,-.18,0)
 for i=0,count-1 do
  local angle=i/count*math.pi*2;local v=V3(math.cos(angle)*radius,0,math.sin(angle)*radius)
  vertices[1+i]=v;vertices[count+2+i]=v-V3(0,.18,0)
 end
 local at=0
 local function triangle(a,b,c)triangles[at]=a;triangles[at+1]=b;triangles[at+2]=c;at=at+3 end
 for i=0,count-1 do
  local a=1+i;local b=1+(i+1)%count;local c=count+1+a;local d=count+1+b
  triangle(0,b,a);triangle(count+1,c,d);triangle(a,b,d);triangle(a,d,c)
 end
 local mesh=U.Mesh();mesh.name=name;mesh.vertices=vertices;mesh.triangles=triangles;mesh:RecalculateBounds()
 local o=U.GameObject(name);o.transform:SetParent(s.root.transform,true);o.transform.position=p
 local c=o:AddComponent(typeof(U.MeshCollider));c.sharedMesh=mesh;c.convex=true
 s.collisionMeshes=s.collisionMeshes or {};s.collisionMeshes[#s.collisionMeshes+1]=mesh
 return o,c
end
local function curve(progress,lane)
 local lap=plan.lapLength;local at=progress%lap
 if progress>=plan.length then at=lap end
 local arr=plan.curve;local lo,hi=1,#arr
 while hi-lo>1 do local m=math.floor((lo+hi)/2);if arr[m].s<=at then lo=m else hi=m end end
 local a,b=arr[lo],arr[hi];local f=(at-a.s)/math.max(.00001,b.s-a.s)
 local dx,dz=b.x-a.x,b.z-a.z;local n=math.sqrt(dx*dx+dz*dz)
 local x,z=a.x+dx*f,a.z+dz*f
 local p=world(x,z,plan.height)
 local tangent=V3(-dx/n,0,-dz/n)
 local right=V3(tangent.z,0,-tangent.x)
 return p+right*(lane or 0),tangent,right
end
local function roadCurve(at)
 local a=s.roadPath
 if not a then return s.actor.position,s.guide.t.forward end
 at=clamp(at,0,s.roadLength);local lo,hi=1,#a
 while hi-lo>1 do local m=math.floor((lo+hi)/2);if a[m].s<=at then lo=m else hi=m end end
 local x,y=a[lo],a[hi];local d=y.p-x.p;d.y=0
 return V3.Lerp(x.p,y.p,(at-x.s)/math.max(.001,y.s-x.s)),d.normalized
end
local function yaw(t)return U.Mathf.Atan2(t.x,t.z)*U.Mathf.Rad2Deg end
local function pulse(p,scale)
 if not s.host.effect or #(s.effects or {})>=8 then return end
 local h=Effect.create(self,s.host.effect,p,{scale=scale or .35,parent=s.root.transform})
 if h then s.effects=s.effects or {};s.effects[#s.effects+1]={handle=h,untilTime=s.time+1.8}end
end
local function auraTick(st)
 if not s.awakened then return end
 s.aura=s.aura or {}
 local refs=s.host.energy or {};local forward=s.guide.t.forward
 if s.phase=="RUNNER" then local _,t=curve(s.progress,0);forward=t end
 local right=V3(forward.z,0,-forward.x);local p=s.actor.position
 local specs={{kind="vein",offset=right*-2.7+forward*3,scale=.38},
  {kind="vein",offset=right*2.7+forward*3,scale=.38},
  {kind="ring",offset=forward*-1.22-V3(0,.045,0),scale=.27},
  {kind="core",offset=forward*-1.37-V3(0,.025,0),scale=.13}}
 for i,q in ipairs(specs)do
  local at=p+q.offset
  if not s.aura[i] and refs[q.kind] and s.time>=(s.auraRetryAt or 0)then
   local h,why=Effect.create(self,refs[q.kind],at,{scale=q.scale,parent=s.root.transform,rotation=U.Quaternion.LookRotation(forward,V3.up)})
   if h then s.aura[i]={handle=h,playedAt=s.time};s.auraError=nil else s.auraError=tostring(why);s.auraRetryAt=s.time+.6 end
  end
  local a=s.aura[i]
  if a then
   local go=a.handle:GetGameObject()
   if go then go.transform.position=at;go.transform.rotation=U.Quaternion.LookRotation(forward,V3.up)end
   if not a.handle:IsLooping() and s.time-a.playedAt>2.4 then a.handle:Play();a.playedAt=s.time end
  end
 end
 if st.jumps>(s.observedJumps or st.jumps)then pulse(p,.27)end
 if st.landings>(s.observedLandings or st.landings)then pulse(p,.36)end
 s.observedJumps=st.jumps;s.observedLandings=st.landings
end
local function camera()
 if s.camera then return s.camera end
 local base=CS.DouyinCameraService.GetCamera()
 if not base then return nil end
 local o=U.GameObject("第一段 · 平滑跟随与楼顶演出镜头");o.transform:SetParent(s.root.transform,true)
 local c=o:AddComponent(typeof(U.Camera));c:CopyFrom(base);c.depth=base.depth+7
 c.transform.position=base.transform.position;c.transform.rotation=base.transform.rotation
 s.camera=c;s.baseCamera=base
 return c
end
local function closeCamera()
 if s.actions then s.actions.SetMovementCamera(nil)end
 if s.camera then U.Object.Destroy(s.camera.gameObject);s.camera=nil end
 s.host.SetCamera(nil)
end
local function ascentFacing(p)
 local d=(s.checkpointIndex or 0)==0 and s.platforms[1].p-p or s.bounce-s.platforms[1].p
 d.y=0
 return d.sqrMagnitude>.24 and d.normalized or V3.forward
end
local function frameCamera(dt)
 if s.phase=="ROAD"and not s.roadStarted or s.phase=="ROOFTOP_FREE"then return end
 local c=camera();if not c then return end
 local p=s.actor.position;local target,look,fov
 if s.phase=="ROAD"then
  local _,t=roadCurve(s.roadProgress or 0);target=p-t*7.0+V3(0,3.6,0);look=p+t*5+V3(0,1.05,0);fov=64
 elseif s.phase=="RUNNER" or s.phase=="RECOVER" or s.phase=="ALIGN" then
  local q,t=curve(s.progress,s.laneOffset)
  if s.phase=="ALIGN"and s.alignTangent then t=s.alignTangent end
  if s.phase=="RUNNER" and plan.length-s.progress<4.1 then t=V3.Lerp(t,ascentFacing(p),.64*clamp(1-(plan.length-s.progress)/4.1,0,1)).normalized end
  target=p-t*7.0+V3(0,4.2,0);look=p+t*6+V3(0,1.0,0);fov=65
 elseif s.phase=="ASCENT" then
  local f=ascentFacing(p)
  s.ascentFacing=V3.Lerp(s.ascentFacing or f,f,1-math.exp(-dt*6)).normalized
  target=p-s.ascentFacing*5.25+V3(0,3.0,0)
  look=p+s.ascentFacing*3.45+V3(0,.99,0)
  fov=61
 elseif s.phase=="AIR" then
  local direction=(s.roof-s.bounce).normalized
  target=p-direction*8.8+V3(0,5.4,0);look=V3.Lerp(p+V3(0,.9,0),s.roof+V3(0,.6,0),.35);fov=69
 elseif s.phase=="CINEMATIC" or s.phase=="SETTLEMENT" then
  local toward=(s.next-s.roof).normalized
  local front=s.guide.t.forward
  if s.age<3.7 or s.phase=="SETTLEMENT" then
   target=p+front*4.2+V3(0,2.15,0);look=p+V3(0,1.12,0);fov=49
  else
   target=p-toward*6.0+V3(0,3.2,0);look=V3.Lerp(p+V3(0,1.1,0),s.next+V3(0,2,0),.07);fov=60
  end
 else
  target=s.baseCamera.transform.position;look=p+V3(0,1.1,0);fov=62
 end
 local k=1-math.exp(-dt*(s.phase=="CINEMATIC" and 3.5 or 8))
 c.transform.position=s.actions.ResolveFollowCamera(p+V3(0,.91,0),c.transform.position,target,k)
 local aim=U.Quaternion.LookRotation(look-c.transform.position,V3.up)
 if s.phase=="CINEMATIC" or s.phase=="SETTLEMENT" then
  c.transform.rotation=aim
 else c.transform.rotation=U.Quaternion.Slerp(c.transform.rotation,aim,k)end
 c.fieldOfView=c.fieldOfView+(fov-c.fieldOfView)*k
 s.actions.KeepFollowSubject(c,p+V3(0,.88,0))
 s.actions.SetMovementCamera(s.phase=="ASCENT" and c or nil)
 s.host.SetCamera(c)
end
local function font()
 local f=U.Resources.FindObjectsOfTypeAll(typeof(U.Font))
 for i=0,f.Length-1 do if f[i].name=="NotoSansSC-Medium" then return f[i] end end
 return f.Length>0 and f[0] or nil
end
local function rect(t,a,b,x,y,w,h)
 t.anchorMin=U.Vector2(a,b);t.anchorMax=t.anchorMin;t.pivot=U.Vector2(0,1)
 t.anchoredPosition=U.Vector2(x,y);t.sizeDelta=U.Vector2(w,h)
end
local function ui()
 local f=font();if not f then return end
 local root=U.GameObject("丽娃星图 · 第一段跑酷界面")
 local can=root:AddComponent(typeof(U.Canvas));can.renderMode=U.RenderMode.ScreenSpaceOverlay;can.sortingOrder=61
 local sc=root:AddComponent(typeof(U.UI.CanvasScaler));sc.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize
 sc.referenceResolution=U.Vector2(1920,1080);sc.matchWidthOrHeight=.5
 root:AddComponent(typeof(U.UI.GraphicRaycaster))
 local function panel(name,parent,x,y,w,h,ax,ay)
  local o=U.GameObject(name);local im=o:AddComponent(typeof(U.UI.Image));im.color=U.Color(.97,.985,.95,.95)
  o.transform:SetParent(parent.transform,false);rect(o:GetComponent(typeof(U.RectTransform)),ax or 0,ay or 1,x,y,w,h)
  im.raycastTarget=false;return o
 end
 local function text(name,parent,x,y,w,h,size,color)
  local o=U.GameObject(name);local l=o:AddComponent(typeof(U.UI.Text));o.transform:SetParent(parent.transform,false)
  rect(o:GetComponent(typeof(U.RectTransform)),0,1,x,y,w,h);l.font=f;l.fontSize=size
  l.color=color or U.Color(.08,.26,.25,1);l.raycastTarget=false;l.verticalOverflow=U.VerticalWrapMode.Overflow
  return l
 end
 local card=panel("当前段落",root,24,-105,505,166)
 local h={root=root,card=card,title=text("区域",card,18,-14,470,32,23),
  goal=text("目标",card,18,-53,470,55,18),keys=text("操作",card,18,-121,470,28,16)}
 local score=panel("普通星光积分",root,-270,-26,245,66,1,1)
 h.score=text("积分",score,18,-15,220,40,25,U.Color(.58,.36,.06,1))
 local note=panel("动态提示",root,-410,160,820,50,.5,0)
 h.note=note;h.notice=text("短提示",note,18,-11,785,35,19)
 local result=panel("第一段完成",root,-350,180,700,290,.5,.5)
 h.result=result;text("结算标题",result,28,-20,645,45,33).text="第一段完成！"
 text("完整路线",result,28,-82,645,36,22).text="校门 → 大草坪 → 群贤堂楼顶"
 h.resultScore=text("星光结算",result,28,-137,645,42,27,U.Color(.57,.35,.06,1))
 h.finishHint=text("完成提示",result,28,-189,645,25,17)
 h.finishHint.text="星光仅用于积分，不设通关数量门槛。"
 local function button(name,parent,x,y,w,caption,fn)
  local o=panel(name,parent,x,y,w,49);o:GetComponent(typeof(U.UI.Image)).raycastTarget=true
  local b=o:AddComponent(typeof(U.UI.Button));local l=text(name.."文字",o,8,-10,w-16,33,20)
  l.text=caption;l.alignment=U.TextAnchor.MiddleCenter;b.onClick:AddListener(fn);return o
 end
 button("继续楼顶漫步",result,28,-230,642,"E · 继续楼顶漫步",function()FinishSettlement()end)
 result:SetActive(false)
 local touch=panel("三跑道触控",root,-235,78,470,57,.5,0)
 button("左移",touch,0,0,105,"←",function()SetLane(s.lane-1)end)
 button("右移",touch,115,0,105,"→",function()SetLane(s.lane+1)end)
 button("普通跳跃",touch,230,0,105,"跳跃",function()s.actions.RequestJump()end)
 h.skip=button("跳过演出",touch,345,0,120,"E · 继续",function()SkipCinematic()end)
 h.touch=touch;root:SetActive(false);s.hud=h
end
function SetLane(lane)
 if s.phase~="RUNNER" and not (s.phase=="ROAD" and s.roadStarted) then return false end
 s.lane=clamp(math.floor(lane),-1,1);s.laneChanges=(s.laneChanges or 0)+1;return true
end
local function readLaneInput(input)
  if input.left then SetLane(s.lane-1)elseif input.right then SetLane(s.lane+1)end
  if math.abs(input.x)>.55 and math.abs(s.previousAnalog or 0)<=.55 and not input.left and not input.right then SetLane(s.lane+(input.x>0 and 1 or -1))end
  s.previousAnalog=input.x
end
local function star(id,p,phase,progress,lane)
 s.stars[#s.stars+1]={id=id,p=p,phase=phase,progress=progress,lane=lane}
end
-- The groups keep the original ID ranges and point economy, with breathing room between phrases.
-- Each row supplies its start, end, count, starting lane, ending lane and optional jump height.
local lawnGroups={
 {5.8,10.0,5,0,0,1.17}, {13.8,17.5,5,-1,-1,0},
 {21.1,25.2,5,1,1,0}, {29.4,34.0,6,0,-1,0},
 {38.2,41.8,5,1,1,1.15}, {46.1,50.0,5,0,0,1.17}
}
local roadGroups={
 {.035,.093,3,0,0,0}, {.20,.285,5,-1,-1,0},
 {.39,.451,4,1,1,0}, {.54,.609,5,0,0,1.17},
 {.72,.805,4,-1,0,0}, {.89,.947,3,1,1,0}
}
local function clusterStars(groups,prefix,phase,getPoint)
 local serial=0
 for _,group in ipairs(groups)do
  for i=0,group[3]-1 do
   local t=i/(group[3]-1)
   local at=group[1]+(group[2]-group[1])*t
   local lane=group[4]+(group[5]-group[4])*t
   local p,progress=getPoint(at,lane)
   serial=serial+1
   star(prefix..serial,p+V3(0,1.03+group[6]*math.sin(math.pi*t),0),phase,progress,lane)
  end
 end
end
local function roadLaneWidth(at,p)
 local door=s.host.entrancePath[2]
 return 1.50*clamp(dist(p,door)/3.1,0,1)*clamp((s.roadLength-at)/4,0,1)
end
local function seedRoadStars(start)
 clusterStars(roadGroups,"road_star_","ROAD",function(fraction,lane)
  local at=start+(s.roadLength-start)*fraction
  local p,t=roadCurve(at)
  return p+V3(t.z,0,-t.x)*(roadLaneWidth(at,p)*lane)
 end)
end
local function seedStars()
 clusterStars(lawnGroups,"lawn_star_","RUNNER",function(at,lane)
  return curve(at,lane*plan.laneWidth),at
 end)
 local forward=(s.bounce-s.platforms[1].p).normalized
 local rim=V3(forward.z,0,-forward.x).normalized
 for i,pad in ipairs(s.platforms)do
  local offset=rim*(i%2==0 and -.84 or .84)+V3(0,i==3 and 2.12 or 1.05,0)
  star("ascent_star_"..i,pad.p+offset,"ASCENT")
  local coin=s.stars[#s.stars];coin.platform=pad.object.transform;coin.offset=offset
 end
 star("ascent_star_6",(s.platforms[5].p+s.bounce)*.5+V3(0,1.18,0),"ASCENT")
 local flightMarks={.07,.11,.15,.19,.33,.37,.41,.45,.59,.63,.67,.81,.87}
 for lane=-1,1 do for i,t in ipairs(flightMarks)do
  local p=s.bounce+(s.roof-s.bounce)*t
  p.y=s.bounce.y+30*(s.flightTime*t)-11*(s.flightTime*t)^2
  local d=(s.roof-s.bounce).normalized;local right=V3(d.z,0,-d.x)
  p=p+right*(lane*3.1*math.sin(math.pi*t))
  star("air_star_"..lane.."_"..i,p+V3(0,1,0),"AIR")
 end end
end
local function starsTick(dt)
 local p=s.actor.position;local visible={}
 if not s.awakened then style.Draw(s.starVisual,{},s.time);return end
 for _,q in ipairs(s.stars)do
  if not s.collected[q.id] then
   local phase=s.phase=="RECOVER" and "RUNNER" or s.phase
   local active=q.phase==phase or q.phase=="ROAD" and phase=="ROAD"
   if active and q.platform then q.p=q.platform.position+q.offset end
   if active and q.progress then active=q.progress>s.progress-4 and q.progress<s.progress+45 end
   if active and dist(p,q.p)<49 then
    local body=p+V3(0,.95,0)
    local withinPickup=(body-q.p).magnitude<1.0
    if q.phase=="ROAD" and not withinPickup then
     withinPickup=dist(body,q.p)<1.16 and math.abs(body.y-q.p.y)<.78
    end
    if s.phase~="RECOVER" and withinPickup then
     s.collected[q.id]=true;s.score=s.score+1;s.lastStar=q.id;s.lastStarAt=s.time
     style.Pickup(s.starVisual,q.id,q.p,s.time)
    else visible[#visible+1]=q end
   end
  end
 end
 style.Draw(s.starVisual,visible,s.time)
 style.Tick(s.starVisual,s.time,p)
end
local function buildGroundDetails()
 s.groundVeins=0
 for i,p in ipairs(s.warmup or {})do
  if i%6==1 then
   local o=model("ground_vein","校园地面 · 星光自然生长 "..i,p+V3(0,.008,0),7.4,.022,7.5,90)
   s.groundVeins=s.groundVeins+1
  end
 end
 for _,at in ipairs({3,plan.length-3})do
  local p,t=curve(at,0);p.y=world(0,0,0).y+.025
  model("ground_vein","草坪连接 · 青蓝金脉络 "..at,p,8.5,.022,8.0,yaw(t));s.groundVeins=s.groundVeins+1
 end
end
local function courseWidth(at)
 if at<6 then return 4.8+2*clamp((at-2)/4,0,1)end
 if at>plan.length-5 then return 4.2+2.6*clamp((plan.length-at)/5,0,1)end
 return plan.trackWidth
end
local function groundRows()
 local rows={}
 local function push(p,width,lane)
  local last=rows[#rows]
  if not last or (last.p-p).sqrMagnitude>.0004 then rows[#rows+1]={p=p,width=width,lane=lane or 0} end
 end
 if s.host.entrancePath then
  local points=style.EntrancePoints(s.host.entrancePath)
  for _,p in ipairs(points)do
   push(p,4.8+.6*clamp((points[#points]-p).magnitude/8,0,1))
  end
 end
 local start=0
 if plan.entryBlend then
  local cfg=plan.entryBlend
  start=cfg.endProgress
  local a=world(cfg.from.x,cfg.from.z,cfg.from.height)
  local b=world(cfg.control.x,cfg.control.z,cfg.control.height)
  local c=world(cfg.to.x,cfg.to.z,cfg.to.height)
  for i=0,12 do
   local t=i/12
   push(a*(1-t)^2+b*(2*t*(1-t))+c*t*t,4.8)
  end
 end
 local count=math.ceil(plan.length-start)
 for i=0,count do
  local at=start+(plan.length-start)*i/count
  local width=courseWidth(at)
  push(curve(at,0),width,width>=6.3 and plan.laneWidth or 0)
 end
 local ramp=plan.ascent.rampEnd
 local first=plan.ascent.platforms[1]
 local rampEnd=world(ramp.x,ramp.z,ramp.height)
 local landing=world(first.x,first.z,first.height)
 push(rampEnd,3.8)
 push(V3.Lerp(rampEnd,landing,.60)-V3(0,.014,0),2.7)
 for i,row in ipairs(rows)do
  local t=rows[math.min(i+1,#rows)].p-rows[math.max(1,i-1)].p
  row.right=V3(t.z,0,-t.x).normalized
 end
 return rows
end

local function groundEdges()
 s.edgeInk=edgeVisual.NewRouteInk()
 edgeVisual.DrawRouteInk(s.edgeInk,s.root.transform,"校门至登顶坡 · 连续金蓝纹路",s.groundRows,true)
end

local function buildCourse()
 s.deck={}
 s.groundRows=groundRows()
 s.entrancePieces=#s.groundRows-1
 edgeVisual.ContinuousDeck(s.deck,s.root.transform,"校门至首个圆盘 · 连续星光跑面",s.groundRows,model,"track",3.8)
 -- The entrance is a clear, continuous warmup. Formal obstacles start on the lawn.
 for _,g in ipairs(plan.gates)do
  local record={id=g.id,s=g.s,items={}}
  local p,t,right=curve(g.s,0)
  for j,q in ipairs(g.items)do
   local h=q.kind=="low" and .36 or 2.25;local d=q.kind=="low" and .26 or .36
   local at=p+right*(q.lane*plan.laneWidth)
   local ob=model(q.kind=="low" and "hazard_low" or "hazard_high",g.id.." · "..q.kind,at,1.30,h,d,yaw(t))
   local co=ob:AddComponent(typeof(U.BoxCollider));co.size=V3(1.06,q.kind=="low"and .29 or 2.10,d);co.center=V3(0,(q.kind=="low"and .29 or 2.10)*.5,0)
   ob:SetActive(false)
   record.items[#record.items+1]={kind=q.kind,lane=q.lane,model=ob,collider=co,p=at,
     right=right,tangent=t,height=h,depth=d,phase=j*.7}
  end
  if not U.Application.isMobilePlatform then
   local moving=false;for _,item in ipairs(g.items)do if item.kind=="moving"then moving=true end end
   local ok,cue=pcall(style.NewCue,s.root.transform,p+V3(0,.04,0),moving and "moving" or "low",
    {tangent=t,right=right,items=g.items,laneSpacing=plan.laneWidth})
   if ok then record.cue=cue else s.cueError=tostring(cue) end
  end
  s.gates[#s.gates+1]=record
 end
end
local function carryAscent(dt,st)
 if s.phase~="ASCENT"then return V3.zero,V3.zero,false end
 local contact={feetWorld=V3(st.position.x,st.position.y,st.position.z),grounded=st.grounded,verticalSpeed=st.verticalSpeed,radius=st.colliderRadius,ignoreCollider=s.actions.OwnsCollider}
 local selected,receipt
 for _,q in ipairs(s.platforms)do
  if q.handle then
   local supported,hit=ground.PreviewSupport(q.handle,contact)
   if supported then selected=q;receipt=hit end
   local delta,why=ground.TickPlatform(q.handle,dt,false)
   if not delta then error(why)end
  end
 end
 ground.SyncPlatforms()
 if selected then
  local delta,ok=ground.CarryForPlayer(selected.handle,receipt)
  if ok then gameAudio("PlatformRide",selected.object.transform.position);return delta,selected.handle.velocity,true end
 end
 return V3.zero,V3.zero,false
end
local function buildAscent()
 local a,t=curve(plan.length,0)
 local cfg=plan.ascent;local v=cfg.rampEnd
 local b=world(v.x,v.z,v.height)
 s.rampStart=a;s.rampEnd=b
 local d=b-a
 for i,q in ipairs(cfg.platforms)do
  local p=world(q.x,q.z,q.height)
  local go,co,parts=discCollider("连续跃动圆盘 · 圆形实体碰撞 "..i,p,cfg.discDiameter*.485)
  local visual=model("platform",q.moving and "轻移星光圆盘" or "星图能量圆盘 "..i,p-V3(0,.18,0),cfg.discDiameter,.18,cfg.discDiameter,0)
  local platform={p=p,object=go,collider=co,parts=parts or {co},moving=q.moving,motion=q.motion,visual=visual,index=i}
  if q.moving then
   local across=V3(d.z,0,-d.x).normalized
   local excursion=q.motion=="lift"and V3.up*cfg.liftAmplitude or across*cfg.movingAmplitude
   local start=p-excursion*.5
   go.transform.position=start;visual.transform.position=start-V3(0,.18,0)
   local h,why=ground.CreateMovingPlatform({id="ascent/motion/"..i,from=start,to=p+excursion*.5,travelSeconds=2.0,dwellSeconds=.58,supportDistance=.20},
     {solid=go.transform,visual=visual.transform,colliders=platform.parts})
   if not h then error(why)end;platform.handle=h
   for sign=-1,1,2 do
    local at=p+excursion*(sign*.5)+across*(cfg.discDiameter*.53)
    model("star","移动行程标星",at,.15,.15,.11,0)
   end
  end
  s.platforms[#s.platforms+1]=platform
 end
 local bp=cfg.bounce;s.bounce=world(bp.x,bp.z,bp.height)
 local last=s.platforms[#s.platforms]
 -- Broad adjacent final pad: no impossible last gap or forced launch mid-jump.
 s.bounce.y=last.p.y
 s.bounceObject=model("bounce","大型星光弹跳板",s.bounce-V3(0,.42,0),4.0,.42,4.0,0)
 box("大型弹跳板 · 稳定平面碰撞",s.bounce,V3(3.9,.38,3.9),0)
 s.roof=world(plan.roof.x,plan.roof.z,plan.roof.height)
 model("track","群贤堂楼顶 · 蓝金星光着陆面",s.roof-V3(0,.091,0),7.8,.065,8.0,0)
 s.next=world(plan.next.x,plan.next.z,plan.next.height)
 local dy=s.roof.y-s.bounce.y
 s.flightTime=(23+math.sqrt(23^2-44*dy))/22
 s.checkpoint=s.platforms[1].p+V3(0,.035,0);s.checkpointIndex=0
 s.preview=model("star","04 河东食堂楼顶 · 仅方向预告",s.roof+(s.next-s.roof).normalized*9+V3(0,2.0,0),.65,.65,.3,0)
 s.preview:SetActive(false)
end
local function recovery(g)
 local back=math.max(0,math.min(g.s-3.45,s.progress-2.2))
 local p,t=curve(back,s.lane*plan.laneWidth)
 s.pendingRecovery={id=g.id,obstacleS=g.s,back=back,p=p+V3(0,.035,0),yaw=yaw(t),score=s.score}
 s.collisions=s.collisions+1;s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Stumble")
 s.actions.SetTraversalMotion(0,0,yaw(t));change("RECOVER")
 notice("踉跄了一下！回到刚才的障碍前再试 · 积分保留",2.8)
end
local function gatesTick()
 for _,g in ipairs(s.gates)do
  local active=(s.phase=="RUNNER" or s.phase=="RECOVER" or s.phase=="ALIGN") and math.abs(g.s-s.progress)<57
  style.UpdateCue(g.cue,s.camera or CS.DouyinCameraService.GetCamera(),active and g.s>s.progress and g.s-s.progress<16,s.time)
  for _,q in ipairs(g.items)do
   q.model:SetActive(active)
   if active then
    local offset=q.kind=="moving" and .20*math.sin((s.time+q.phase)*.60) or 0
    q.model.transform.position=q.p+q.right*offset
    if s.phase=="RUNNER" then
     local rel=s.actor.position-q.model.transform.position
     local signed=U.Vector3.Dot(rel,q.tangent);local along=math.abs(signed);local side=math.abs(U.Vector3.Dot(rel,q.right))
     -- Detect the capsule's front impact at its true radius. After a legal
     -- jump, descending off a low hurdle's far edge is not a new collision.
     local frontImpact=q.kind~="low" or signed<.04
     if frontImpact and along<q.depth*.5+.54 and side<.53+.52 and s.actor.position.y<q.p.y+(q.kind=="low"and .29 or q.height)-.04 then
      recovery(g);return
     end
    end
   end
  end
 end
end
local function updateHUD()
 local h=s.hud;if not h then return end
 h.root:SetActive(s.awakened==true);h.score.text="星光  "..s.score
 h.note:SetActive(s.notice~=nil and s.time<(s.noticeUntil or 0));h.notice.text=s.notice or ""
 h.result:SetActive(s.phase=="SETTLEMENT")
 h.card:SetActive(s.phase~="SETTLEMENT"and s.phase~="ROAD")
 local persistent=s.actions.HasTouchControls()
 h.touch:SetActive(s.phase=="CINEMATIC" or not persistent and s.phase=="RUNNER")
 if persistent then
  for i=0,2 do h.touch.transform:GetChild(i).gameObject:SetActive(false)end
 end
 h.skip:SetActive(s.phase=="CINEMATIC")
 local touchRect=h.touch:GetComponent(typeof(U.RectTransform))
 touchRect.sizeDelta=U.Vector2(s.phase=="CINEMATIC" and 470 or 335,57)
 touchRect.anchoredPosition=U.Vector2(s.phase=="CINEMATIC" and -235 or -167.5,78)
 if s.phase=="RUNNER" or s.phase=="ALIGN" or s.phase=="RECOVER" then
  local t=s.progress/plan.length*plan.duration
  local ratio=s.progress/plan.length
  local chapter=ratio<.24 and "跳跃热身" or ratio<.55 and "连续跃动" or ratio<.8 and "移动机关" or "登顶前奏"
  h.title.text="12 大草坪 · 直线星光 · "..chapter
  h.goal.text=string.format("路线  %d / %d 米\n珊瑚红矮栏请跳跃；尖晶障壁请换道。",math.floor(s.progress),math.ceil(plan.length))
  h.keys.text=s.actions.HasTouchControls() and "点按左右换道 · 点按大跳跨栏" or "A / D 或 ← / → 换道　Space 普通单次跳跃　P 暂停"
 elseif s.phase=="ASCENT" then
  h.title.text="02 群贤堂 · 立体登顶"
  h.goal.text="保持奔跑，主动连续跳过 "..#s.platforms.." 座高低圆盘。\n落地前可稍早按跳跃；前方是大型弹跳板。"
  h.keys.text=s.actions.HasTouchControls() and "按住方向键移动 · 点按大跳" or "WASD 自由移动　F 走 / 跑　Space 单次跳跃"
 elseif s.phase=="AIR" then
  h.title.text="群贤堂上空 · 选择星光轨迹"
  h.goal.text="A / D 左右调整，三条星光轨迹都通向楼顶。\n接近屋顶后会轻微辅助位置，仍可自己操控。"
  h.keys.text="A / D 或摇杆：空中方向　无需收集全部星光"
 elseif s.phase=="CINEMATIC" then
  h.title.text="02 群贤堂楼顶 · 第一段完成"
  h.goal.text="站稳脚步，看向下一段的方向。"
  h.keys.text="E / Enter 或下方继续按钮：跳过演出"
 elseif s.phase=="ROOFTOP_FREE" then
  h.title.text="群贤堂楼顶 · 自由漫步"
  h.goal.text=s.secondStageAvailable and "第一段已完成。\n靠近楼顶星光入口后，自动进入第二段。"or "第一段已完成。\n下一段：04 河东食堂楼顶（仅方向预告，暂未开放）。"
  h.keys.text=s.actions.HasTouchControls() and "按住方向键移动 · 点按大跳" or "WASD 移动　Space 单次跳跃　F 走 / 跑"
 end
end
local function advanceBuild()
 local item=s.buildSteps[s.buildIndex]
 if not item then
  s.root:SetActive(false);s.ready=true;s.initializing=false;s.error="";s.buildSteps=nil
  return true
 end
 local ok,reason=pcall(item.build)
 if not ok then
  s.buildFailure=item.name;s.error=item.name.." · "..tostring(reason);s.initializing=false
  if s.root then s.root:SetActive(false) end
  print("Liva stage one build: "..s.error)
  return false
 end
 s.buildIndex=s.buildIndex+1
 return false
end
function Initialize(actor,guide,actions,host,warmup)
 if s.ready then return true end
 if s.buildFailure then return false end
 if s.initializing then return advanceBuild() end
 if not scope then s.error=tostring(scopeError);return false end
 local cfg=scope:GetScript("campus-stage-one-plan.lua")
 if not cfg then s.error="stage-plan-not-bound";return false end
 plan=cfg.GetPlan();ground=scope:GetScript("campus-stage-two-mechanisms.lua");s.actor=actor;s.guide=guide;s.actions=actions;s.host=host;s.warmup=warmup
 local template=self.transform:Find("第一段星光模型模板")
 if not template then
  -- Explicit same-project art layer; no cross-resource script lookup is needed.
  local layer=U.GameObject.Find("丽娃星图 · 第一段星光场景") or U.GameObject.Find("第一段固定星光场景")
  if layer then template=layer.transform:Find("第一段星光模型模板");s.externalArtLayer=layer end
 end
 if not template then s.error="paid-templates-not-loaded";return false end
 s.templates={}
 for _,key in ipairs({"track","platform","bounce","star","backpack"})do
  local t=template:Find(key);if not t then s.error="missing-template:"..key;return false end;s.templates[key]=t
 end
 style=scope:GetScript("campus-starlight-polish.lua")
 if not style then s.error="star-polish-module-not-bound";return false end
 edgeVisual=scope:GetScript("campus-stage-two-visuals.lua")
 if not edgeVisual then s.error="route-edge-module-not-bound";return false end
 local loaded,why=style.AttachTemplates(s.templates);if not loaded then s.waiting=why;s.error="";return false end
 s.waiting=nil;s.initializing=true;s.error="stage-initialization-interrupted; see owner diagnostics"
 s.root=U.GameObject("丽娃星图 · 第一段运行对象");s.root.transform:SetParent(self.transform,true)
 local function finishPresentation()
 -- Baked static receivers keep fixed illumination; moving props stay lit/PBR.
 local baked=self.transform:Find("第一段固定星光场景")
 s.bakedMaterials=0;s.bakedUnsupported=0;s.bakedOriginals={};s.bakedCopies={}
 if baked then
  cleanModel(baked.gameObject)
  local renderers=baked:GetComponentsInChildren(typeof(U.Renderer),true)
  for i=0,renderers.Length-1 do
   local r=renderers[i];local original=r.sharedMaterials;local mats=r.sharedMaterials;local changed=false
   for j=0,mats.Length-1 do
    local m=mats[j]
    if m.shader.name=="Douyin/AI/PBR/EnvLit_AI" and m:HasProperty("_EmissionTex") and m:HasProperty("_BaseTex") then
     local copy=U.Material(m);copy:SetTexture("_EmissionTex",m:GetTexture("_BaseTex"))
     copy:SetTextureScale("_EmissionTex",m:GetTextureScale("_BaseTex"));copy:SetTextureOffset("_EmissionTex",m:GetTextureOffset("_BaseTex"))
     copy:SetTexture("_EmissionMask",U.Texture2D.whiteTexture);copy:SetColor("_EmissionColor",U.Color.white)
     copy:SetFloat("_EmissionPower",1);copy:EnableKeyword("_EMISSION")
     copy:SetColor("_BaseColor",U.Color.black);copy:SetFloat("_ColorPower",0);copy:SetFloat("_UseVertexColor",0);copy:SetFloat("_RimPower",0)
     copy:SetTexture("_ORM",U.Texture2D.whiteTexture);copy:SetFloat("_Metallic",1);copy:SetFloat("_Smoothness",0);copy:SetFloat("_AOIntensity",0)
     mats[j]=copy;s.bakedCopies[#s.bakedCopies+1]=copy;changed=true;s.bakedMaterials=s.bakedMaterials+1
    else s.bakedUnsupported=s.bakedUnsupported+1 end
   end
   if changed then s.bakedOriginals[#s.bakedOriginals+1]={renderer=r,materials=original};r.sharedMaterials=mats end
  end
 end
 -- The bag is an authorized new accessory. Existing mascot mesh/rig stays intact.
 local bone=guide.bones and guide.bones.chest and guide.bones.chest.t
 if bone then
  local at=guide.t.position-guide.t.forward*.23+V3(0,.59,0)
  s.bag=model("backpack","花狮娘 · 星光生成红色花朵书包",at,.33,.34,.18,yaw(guide.t.forward)+180,bone)
  s.bagRest=s.bag.transform.localRotation
 end
 end
 s.buildSteps={{name="入口地面",build=function()
   s.starVisual=style.NewPool(model,s.root.transform,{pulse=pulse,hoverEffect=s.host.energy and s.host.energy.core,
    camera=function()return s.camera or CS.DouyinCameraService.GetCamera()end})
   buildGroundDetails()
  end},{name="草坪跑道",build=buildCourse},
  {name="登顶圆盘",build=buildAscent},{name="金币与界面",build=function()seedStars();ui()end},
  {name="书包与照明",build=finishPresentation}}
 if not U.Application.isMobilePlatform then
  table.insert(s.buildSteps,3,{name="跑道光纹",build=function()
   local ok,why=pcall(groundEdges)
   if not ok then s.edgeError=tostring(why);if s.edgeInk then pcall(edgeVisual.DisposeRouteInk,s.edgeInk);s.edgeInk=nil end end
  end})
 end
 s.buildIndex=1
 if U.Application.isMobilePlatform then return advanceBuild() end
 while s.initializing do if advanceBuild() then return true end end
 return false
end
function Awaken()
 if not s.ready then return false end
 s.awakened=true;s.root:SetActive(true)
 if s.phase=="ROAD"and not s.roadStarted and s.host.entrancePath then
  local path=style.EntrancePoints(s.host.entrancePath);s.roadPath={};s.roadLength=0
  local best,bestAt=math.huge,0
  for i,p in ipairs(path)do
   if i>1 then s.roadLength=s.roadLength+dist(path[i-1],p)end
   s.roadPath[#s.roadPath+1]={p=p,s=s.roadLength}
   local d=dist(s.actor.position,p);if d<best then best=d;bestAt=s.roadLength end
  end
  seedRoadStars(bestAt);s.roadProgress=bestAt;s.roadStarted=true;s.actions.BeginTraversal("runner");camera()
  notice("已进入自动奔跑 · 无需按 W，Space 普通跳跃",3.4)
 end
 return true
end
function Begin()
 if not s.ready or s.phase~="ROAD" then return false end
 local entry=GetEntry()
 if dist(s.actor.position,entry)>2.1 then return false end
 s.actions.BeginTraversal("runner");s.lane=0;s.laneOffset=0;s.progress=0;s.runnerStarted=s.time
 if plan.entryBlend then
  local b=plan.entryBlend;s.alignFrom=s.actor.position;s.alignControl=world(b.control.x,b.control.z,b.control.height);s.alignTo=world(b.to.x,b.to.z,b.to.height)
  s.alignDuration=math.max(1.4,(dist(s.alignFrom,s.alignControl)+dist(s.alignControl,s.alignTo))/b.speed)
 end
 Awaken();change("ALIGN");camera();notice("直线星光跑酷：A / D 换道，Space 跳过珊瑚红矮栏",3.0)
 return true
end
function FinishSettlement()
 if s.phase~="SETTLEMENT" or s.age<.25 then return false end
 s.actions.EndTraversal();change("ROOFTOP_FREE");closeCamera();return true
end
function SkipCinematic()
 if s.phase~="CINEMATIC" or s.age<.35 then return false end
 s.skipped=true;s.complete=true;s.preview:SetActive(true)
 if s.host.ClearSpeech then s.host.ClearSpeech()end
 s.actions.SetTraversalPose("Proud");change("SETTLEMENT")
 if s.hud then s.hud.resultScore.text="普通星光积分："..s.score.."    ·    通关成功"end
 return true
end
local function ending()
 if s.complete then return end
 s.complete=true;s.landingAt=s.time;s.endScore=s.score;s.preview:SetActive(false)
 s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Stumble")
 s.actions.SetTraversalMotion(0,0,yaw((s.roof-s.bounce).normalized));pulse(s.actor.position,.65)
 change("CINEMATIC");notice("成功着陆群贤堂楼顶！",2.5)
 -- A deliberate first-shot cut avoids orbiting through the mascot while the
 -- camera transitions from behind the flight to a front-facing celebration.
 local c=camera();local p=s.actor.position
 if c then
  c.transform.position=p+s.guide.t.forward*4.2+V3(0,2.15,0)
  c.transform.rotation=U.Quaternion.LookRotation(p+V3(0,1.12,0)-c.transform.position,V3.up)
  c.fieldOfView=49
 end
end
function Tick(dt)
 if not s.ready then return end
 local st=s.actions.GetState();if st.paused then return end
 if s.handedOff then
  if s.bag then
   s.time=s.time+math.min(.1,dt)
   local inertia=math.sin(s.time*(st.speed>1 and 9 or 2))*(st.speed>1 and 3 or .5)
   s.bag.transform.localRotation=s.bagRest*U.Quaternion.Euler(inertia*.7,0,inertia)
  end
  return
 end
 dt=clamp(dt,0,.1);s.time=s.time+dt;s.age=s.age+dt
 local p=s.actor.position;local input=s.actions.GetTraversalInput()
 if s.phase=="ROAD"and s.roadStarted then
  local pacing=input.touch and 1+input.forward*.16 or 1
  s.roadProgress=math.min(s.roadLength,s.roadProgress+(plan.roadSpeed or 7)*pacing*dt)
  readLaneInput(input)
  local q,t=roadCurve(s.roadProgress)
  local goal=s.lane*roadLaneWidth(s.roadProgress,q)
  s.laneOffset=s.laneOffset+clamp(goal-s.laneOffset,-4.3*dt,4.3*dt)
  q=q+V3(t.z,0,-t.x)*s.laneOffset
  local d=q-p;d.y=0
  local v=d/math.max(dt,.01);if v.magnitude>9.2 then v=v.normalized*9.2 end
  s.actions.SetTraversalMotion(v.x,v.z,yaw(t))
 elseif s.phase=="ALIGN" then
  local q,t
  if s.alignFrom then
   local u=clamp(s.age/s.alignDuration,0,1);local a,b,c=s.alignFrom,s.alignControl,s.alignTo
   q=a*(1-u)^2+b*(2*u*(1-u))+c*u*u;t=((b-a)*(1-u)+(c-b)*u).normalized;s.alignTangent=t
  else q,t=curve(0,0)end
  local d=q-p;d.y=0;local v=d/math.max(dt,.01);if v.magnitude>3.8 then v=v.normalized*3.8 end
  s.actions.SetTraversalMotion(v.x,v.z,yaw(t))
  if s.age>=(s.alignDuration or 1.1)and dist(p,q)<.25 then
   s.progress=plan.entryBlend and plan.entryBlend.endProgress or 0;change("RUNNER");s.runnerActiveSeconds=0
  end
 elseif s.phase=="RUNNER" then
  readLaneInput(input)
  local merge=clamp((plan.length-s.progress)/4,0,1)
  s.laneOffset=s.laneOffset+(s.lane*plan.laneWidth*merge-s.laneOffset)*(1-math.exp(-dt*11))
  local factor=input.touch and 1+input.forward*.16 or 1
  s.progress=math.min(plan.length,s.progress+plan.nominalSpeed*factor*dt)
  s.runnerActiveSeconds=(s.runnerActiveSeconds or 0)+dt
  local q,t=curve(s.progress,s.laneOffset);local d=q-p;d.y=0
  local v=d/math.max(dt,.01);if v.magnitude>12 then v=v.normalized*12 end
  s.actions.SetTraversalMotion(v.x,v.z,yaw(t))
  gatesTick()
  if s.phase=="RUNNER" and s.progress>=plan.length and dist(p,q)<1.1 then
   local facing=ascentFacing(p)
   s.ascentFacing=facing
   s.actions.EndTraversal(true);CS.DouyinCameraService.SetYaw(yaw(facing))
   s.actor.rotation=U.Quaternion.LookRotation(facing,V3.up)
   s.runnerFinished=s.time;s.actions.SetSupportMotionProvider(carryAscent);change("ASCENT")
   notice("跑道接上圆盘了。朝正前方跑，上盘后再跳。",3)
  elseif s.phase=="RUNNER" and dist(p,q)>3 then
   local nearest
   for _,g in ipairs(s.gates)do if g.s>s.progress-3 and g.s<s.progress+12 then nearest=g;break end end
   if nearest then recovery(nearest)else s.progress=math.max(0,s.progress-plan.nominalSpeed*dt)end
  end
 elseif s.phase=="RECOVER" then
  local r=s.pendingRecovery
  if s.age>=.82 and not r.placed then
   s.actions.WarpTo(r.p);s.progress=r.back;s.laneOffset=s.lane*plan.laneWidth
   s.actions.BeginTraversal("cinematic");s.actions.SetTraversalPose("Idle");s.actions.SetTraversalMotion(0,0,r.yaw)
   r.placed=true;s.recoveries[#s.recoveries+1]={id=r.id,before=r.obstacleS,restored=r.back,scoreBefore=r.score,scoreAfter=s.score}
  end
  if s.age>=1.35 then
   s.actions.BeginTraversal("runner");s.pendingRecovery=nil;change("RUNNER")
  end
  gatesTick()
 elseif s.phase=="ASCENT" then
  local actual=ground and ground.FindGround({feetWorld=p,grounded=st.grounded,radius=st.colliderRadius,ignoreCollider=s.actions.OwnsCollider})
  for _,q in ipairs(s.platforms)do
   local landed=false
   for _,part in ipairs(q.parts)do if actual==part then landed=true;break end end
   if landed and q.index>s.checkpointIndex then
    gameAudio("Sound","disc_land",p)
    if s.checkpointIndex>0 and s.platforms[s.checkpointIndex].moving then gameAudio("Sound","platform_end",p);gameAudio("Sound","long_jump",p)end
    s.checkpointIndex=q.index;s.checkpoint=q.object.transform.position+V3(0,.035,0)
   end
  end
  if s.checkpointIndex>0 and p.y<s.checkpoint.y-.90 then
   local pad=s.platforms[s.checkpointIndex];s.checkpoint=pad.object.transform.position+V3(0,.035,0)
   s.actions.WarpTo(s.checkpoint);s.ascentRetries=(s.ascentRetries or 0)+1
   notice("回到刚才的平台，继续尝试；无需重跑草坪。")
  end
  if dist(p,s.bounce)<1.85 and math.abs(p.y-s.bounce.y)<.25 and st.grounded and s.time>=(s.nextBounceAt or 0) then
   local velocity=(s.roof-p)/s.flightTime
   local ok=s.actions.LaunchTraversal(velocity.x,23,velocity.z)
   if ok then s.actions.SetSupportMotionProvider(nil);s.flightOrigin=p;s.airOffset=0;s.launches=s.launches+1;change("AIR");pulse(p,.9);notice("大型弹跳！A / D 选择空中星光路线。",2.5)end
  end
 elseif s.phase=="AIR" then
  local direction=s.roof-s.flightOrigin;direction.y=0
  local right=V3(direction.z,0,-direction.x).normalized
  local t=clamp(s.age/s.flightTime,0,1)
  s.airOffset=U.Vector3.Dot(p-(s.flightOrigin+direction*t),right)
  -- Real lateral steering: releasing the stick stops adding side velocity.
  -- Star arcs suggest trajectories; they do not force the player onto a curve.
  local velocity=direction/s.flightTime+right*input.x*4.0
  if t>=.98 then
   local forward=direction.normalized
   local along=U.Vector3.Dot(s.roof-p,forward)
   velocity=forward*clamp(along*2,-2.2,2.2)+right*input.x*3.6
  end
  if st.verticalSpeed<0 and p.y<s.roof.y+4.8 and dist(p,s.roof)<9.0 then
   local to=s.roof-p;to.y=0
   local assist=to.magnitude>.1 and to.normalized*math.min(2.2,to.magnitude*.40) or V3.zero
   velocity=velocity+assist;s.landingAssist=s.landingAssist+assist.magnitude*dt
  end
  s.actions.SetTraversalMotion(velocity.x,velocity.z,yaw(direction))
  if st.grounded and s.age>.6 and math.abs(p.y-s.roof.y)<.22 and dist(p,s.roof)<6.2 then ending()
  elseif p.y<s.bounce.y-1.4 or s.age>s.flightTime+2.2
   or (st.grounded and s.age>.8 and p.y>s.bounce.y+1) then
   s.actions.EndTraversal();s.actions.WarpTo(s.bounce+V3(0,.035,0));s.checkpoint=s.bounce+V3(0,.035,0)
   s.failedLandings=(s.failedLandings or 0)+1;s.nextBounceAt=s.time+1.3
   change("ASCENT");notice("着陆未稳，回到弹跳板重新起跳；积分保留。")
  end
 elseif s.phase=="CINEMATIC" then
  if s.age>=.82 and not s.line1 then s.line1=true;s.actions.SetTraversalPose("Proud");s.host.Say(plan.endingLines[1],2.2);s.cinematicLines[#s.cinematicLines+1]=plan.endingLines[1]end
  if s.age>=4.0 and not s.line2 then
   s.line2=true;s.actions.SetTraversalPose("Surprise");s.actions.SetTraversalMotion(0,0,yaw(s.next-s.roof))
   s.preview:SetActive(true)
   s.host.Say(plan.endingLines[2],2.2);s.cinematicLines[#s.cinematicLines+1]=plan.endingLines[2]
  end
  if s.age>=7.1 and not s.line3 then s.line3=true;s.actions.SetTraversalPose("Proud");s.host.Say(plan.endingLines[3],2.0);s.cinematicLines[#s.cinematicLines+1]=plan.endingLines[3]end
  if s.age>=9.8 or input.confirm then SkipCinematic()end
 elseif s.phase=="SETTLEMENT" then
  if input.confirm then FinishSettlement()end
 elseif s.phase=="ROOFTOP_FREE" then
  if p.y<s.roof.y-1.4 then s.actions.WarpTo(s.roof+V3(0,.035,0));notice("已回到群贤堂楼顶安全位置。")end
 end
 if s.bag then
  local inertia=math.sin(s.time*(st.speed>1 and 9 or 2))*(st.speed>1 and 3 or .5)
  s.bag.transform.localRotation=s.bagRest*U.Quaternion.Euler(inertia*.7,0,inertia)
 end
 if s.effects then for i=#s.effects,1,-1 do local e=s.effects[i];if s.time>e.untilTime then e.handle:Release();table.remove(s.effects,i)end end end
 starsTick(dt);auraTick(st);style.Ambient(s.starVisual,p,s.guide.t.forward,s.awakened);frameCamera(dt)
 if s.edgeInk and s.awakened then edgeVisual.TickRouteInk(s.edgeInk,s.time)end
 if s.time>=(s.uiAt or 0)then s.uiAt=s.time+.08;updateHUD()end
end
function GetEntry()
 if plan and plan.entryBlend then local q=plan.entryBlend.from;return world(q.x,q.z,q.height)end
 if plan then return curve(0,0)end
end
function HasStarted()return s.ready and s.phase~="ROAD"end
function OwnsRescue()return s.ready and not s.handedOff and (s.phase=="ASCENT" or s.phase=="AIR" or s.complete)end
function GetTraversalResources()
 if not s.ready then return nil end
 return {templates=s.templates,energy=s.host.energy,effect=s.host.effect}
end
function SetSecondStageAvailable(available)s.secondStageAvailable=available==true end
function AwardSharedStar(id)
 if type(id)~="string"or not(string.sub(id,1,7)=="stage2/"or string.match(id,"^stage3/exit/[1-6]$")or string.match(id,"^stage4/coin/%d+$")or string.match(id,"^stage4/ring/[1-3]$")or string.match(id,"^stage4/eject/[1-4]$"))then return false end
 if s.collected[id]then return false end
 s.collected[id]=true;s.score=s.score+1;return true
end
function GetSharedScore()return s.score end
function HandOffToSecondStage()
 if not s.complete or s.phase~="ROOFTOP_FREE"or s.handedOff then return false end
 s.handedOff=true;closeCamera()
 style.Draw(s.starVisual,{},s.time)
 style.Ambient(s.starVisual,s.actor.position,s.guide.t.forward,false)
 for _,g in ipairs(s.gates)do for _,ob in ipairs(g.items)do ob.model:SetActive(false)end end
 for _,a in ipairs(s.aura or {})do a.handle:Release()end
 s.aura={}
 if s.hud then s.hud.root:SetActive(false)end
 return true
end
function GetState()
 local consumed=0;for _ in pairs(s.collected)do consumed=consumed+1 end
 local recentHistory,recentRecoveries={},{}
 for i=math.max(1,#s.history-9),#s.history do recentHistory[#recentHistory+1]=s.history[i]end
 for i=math.max(1,#s.recoveries-3),#s.recoveries do recentRecoveries[#recentRecoveries+1]=s.recoveries[i]end
 return {ready=s.ready,error=s.error,buildFailure=s.buildFailure,buildIndex=s.buildIndex,phase=s.phase,phaseAge=s.age,score=s.score,uniqueCollected=consumed,
  starsDefined=#s.stars,starPool=s.starVisual and style.GetPoolState(s.starVisual).instances or 0,ordinaryVisuals=style and style.GetPoolState(s.starVisual),groundInk=edgeVisual and edgeVisual.RouteInkState(s.edgeInk),groundVeins=s.groundVeins,entrancePieces=s.entrancePieces,lastStar=s.lastStar,progress=s.progress,
  totalLength=plan and plan.length,nominalDuration=plan and plan.duration,runnerActiveSeconds=s.runnerActiveSeconds,
  runnerActualElapsed=s.runnerFinished and s.runnerFinished-s.runnerStarted or nil,
  lane=s.lane,laneOffset=s.laneOffset,laneChanges=s.laneChanges or 0,collisions=s.collisions,
  recoveries=recentRecoveries,totalRecoveries=#s.recoveries,ascentRetries=s.ascentRetries or 0,launches=s.launches,
  failedLandings=s.failedLandings or 0,landingAssist=s.landingAssist,airOffset=s.airOffset,
  roof=s.roof and vec(s.roof),bounce=s.bounce and vec(s.bounce),entry=plan and vec(curve(0,0)),
  checkpoint=s.checkpoint and vec(s.checkpoint),checkpointIndex=s.checkpointIndex,
  flightTime=s.flightTime,complete=s.complete,endScore=s.endScore,skipped=s.skipped or false,
  cinematicLines=s.cinematicLines,history=recentHistory,totalTransitions=#s.history,backpack=s.bag~=nil,
  camera=s.camera~=nil,externalArtLayer=s.externalArtLayer~=nil,bakedMaterials=s.bakedMaterials,bakedUnsupported=s.bakedUnsupported,nextStage={node="04",name="河东食堂楼顶",previewOnly=not s.secondStageAvailable},
  handedOff=s.handedOff or false,awakened=s.awakened or false,energyMaterials=#(s.energyMaterials or {}),auraInstances=#(s.aura or {}),auraError=s.auraError,
  roadPassedGate=s.roadStarted and U.Vector3.Dot(s.actor.position-s.host.entrancePath[2],(s.host.entrancePath[3]-s.host.entrancePath[2]).normalized)>0 or false,roadAutomatic=s.roadStarted or false,roadProgress=s.roadProgress,roadLength=s.roadLength,position=s.actor and vec(s.actor.position)}
end
function OnDestroy()
 if s.edgeInk then edgeVisual.DisposeRouteInk(s.edgeInk);s.edgeInk=nil end
 if s.deck then edgeVisual.DisposeContinuousDeck(s.deck);s.deck=nil end
 if style then style.Dispose(s.starVisual)end
 if s.actions and s.actions.IsReady()then s.actions.EndTraversal()end
 if s.host then closeCamera()end
 if s.effects then for _,e in ipairs(s.effects)do e.handle:Release()end end
 for _,a in ipairs(s.aura or {})do a.handle:Release()end
 for _,m in ipairs(s.energyMaterials or {})do U.Object.Destroy(m)end
 for _,m in ipairs(s.collisionMeshes or {})do U.Object.Destroy(m)end
 if s.bag then U.Object.Destroy(s.bag);s.bag=nil end
 for _,r in ipairs(s.bakedOriginals or {})do r.renderer.sharedMaterials=r.materials end
 for _,m in ipairs(s.bakedCopies or {})do U.Object.Destroy(m)end
 if s.hud then U.Object.Destroy(s.hud.root);s.hud=nil end
 if s.root then U.Object.Destroy(s.root);s.root=nil end
 s.bakedOriginals={};s.bakedCopies={};s.effects={};s.ready=false
end
