---@id e352d75d-71c9-4392-bb06-0f29515d99c4
---@sourceScriptId 1c9df5bf-05cb-4b13-87d8-c55ef29ea962
---@referenceName campus-stage-four-visuals.lua
---@displayName 校园巡航星光战机与连续尾迹
local U=CS.UnityEngine
local V=U.Vector3
local s={ready=false,objects={},materials={},trails={},history={}}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function point(a)return V(a[1]or a.x,a[2]or a.y,a[3]or a.z)end
local function mirrored(p)
 return V(s.reflection=="mirrorX"and -p.x or p.x,s.reflection=="mirrorY"and -p.y or p.y,s.reflection=="mirrorZ"and -p.z or p.z)
end
function Initialize(owner,world,plan)
 if s.ready then return true end
 local folder=owner:Find("第四段星光资源")
 if not folder then local pack=U.GameObject.Find("丽娃星图 · 第四段星光场景")
  if not pack then local ts=owner.root:GetComponentsInChildren(typeof(U.Transform),true);for i=0,ts.Length-1 do if ts[i].name=="丽娃星图 · 第四段星光场景"then pack=ts[i].gameObject;break end end end
  if pack then folder=pack.transform:Find("第四段星光资源");if not folder and pack.transform:Find("jet")then folder=pack.transform end end
 end
 local template=folder and folder:Find("jet")
 if not template then return false,"stage-four-generated-jet-not-attached"end
 s.world=world;s.plan=plan;s.time=0
 s.root=U.GameObject("丽娃星图 · 校园巡航视觉");s.root.transform:SetParent(owner,true)
 local bundle=world.GetResourceBundle();s.reflection=world.GetRigReflection and plan.nativeReflection or "none"
 s.reflection=s.reflection or "none"
 s.jet=world.Model("jet","流线型金蓝星光战机",V(126,109,134),plan.jetSpan,{template=template,unique=true})
 s.objects[#s.objects+1]=s.jet
 -- At initialization the authored jet root has identity rotation. Measure its
 -- rendered geometry before adding any engine trails or camera-only objects.
 local bounds=s.jet.renderers[0].bounds
 for i=1,s.jet.renderers.Length-1 do bounds:Encapsulate(s.jet.renderers[i].bounds)end
 local low,high=s.jet.transform:InverseTransformPoint(bounds.min),s.jet.transform:InverseTransformPoint(bounds.max)
 s.wingSpan=high.x-low.x;s.jetLength=high.z-low.z;s.hull={}
 for _,x in ipairs({low.x,high.x})do for _,y in ipairs({low.y,high.y})do
  for _,z in ipairs({low.z,high.z})do s.hull[#s.hull+1]=V(x,y,z)end
 end end
 local dims=plan.jetDimensions or {x=8,y=3.5,z=9.6};s.centerLocal=V(0,dims.y*.5,0)
 s.seat=point(plan.seatLocal);s.forward=point(plan.jetForward or {0,0,1})
 s.wingTips={};for _,p in ipairs(plan.wingTips or {})do s.wingTips[#s.wingTips+1]=point(p)end
 s.engines={};for _,p in ipairs(plan.engines or {})do s.engines[#s.engines+1]=point(p)end
 for _,m in ipairs(s.jet.materials)do if m:HasProperty("_EmissionPower")then m:SetFloat("_EmissionPower",.24)end;if m:HasProperty("_BaseColor")then m:SetColor("_BaseColor",U.Color(.82,.95,1,.88))end end
 world.SetVisible(s.jet,false);s.ready=true;return true
end
function SetReflection(name)
 s.reflection=name or "none";s.correction=U.Quaternion.FromToRotation(mirrored(s.forward),V.forward)
 s.nativeSeat=mirrored(s.seat);if s.reflection=="mirrorY"then s.nativeSeat.y=s.centerLocal.y*2-s.seat.y end
 s.nativeCenter=s.centerLocal
end
function NativeSeatOffset()return (s.nativeSeat or s.seat)-(s.nativeCenter or s.centerLocal)end
function Orientation(yaw,pitch,roll)
 return U.Quaternion.Euler(pitch or 0,yaw or 0,roll or 0)*(s.correction or U.Quaternion.identity)
end
function PlaceAtCenter(center,yaw,pitch,roll,scale)
 local q=Orientation(yaw,pitch,roll);s.jet.transform.rotation=q;s.jet.transform.localScale=V.one*(scale or 1)
 s.jet.transform.position=center-q*(s.nativeCenter or s.centerLocal)*(scale or 1);s.center=center;return q
end
function PlaceAtPilot(pilot,yaw,pitch,roll)
 local q=Orientation(yaw,pitch,roll);s.jet.transform.rotation=q;s.jet.transform.localScale=V.one
 s.jet.transform.position=pilot-q*(s.nativeSeat or s.seat)
 s.center=s.jet.transform:TransformPoint(s.nativeCenter or s.centerLocal);return s.center
end
function PilotPoint()return s.jet.transform:TransformPoint(s.nativeSeat or s.seat)end
function GetCenter()return s.center or s.jet.transform.position end
function CreateRewardRing(id,p,normal)
 local inner=math.max(s.wingSpan*1.06,7.1)
 local q={id=id,p=p,normal=normal,inner=inner,depth=.27,parts={},fade=-1}
 local orient=U.Quaternion.LookRotation(normal,V.up)*U.Quaternion.Euler(90,0,0)
 local function band(label,radius,thickness,color,angle,sweep)
  local item=s.world.Ring(id.." · "..label,p,radius,color)
  s.objects[#s.objects+1]=item;item.transform.rotation=orient
  local line=item.line
  if not s.ringMaterial then
   s.ringMaterial=U.Material(U.UI.Graphic.defaultGraphicMaterial);s.ringMaterial.renderQueue=3025;s.materials[#s.materials+1]=s.ringMaterial
  end
  line.sharedMaterial=s.ringMaterial;line.startWidth=thickness;line.endWidth=thickness
  if angle then
   line.positionCount=12;line.loop=false
   for i=0,11 do local t=angle+sweep*i/11;line:SetPosition(i,V(radius*math.cos(t),.12*math.sin(i*math.pi/11),radius*math.sin(t)))end
  end
  item.object:SetActive(false);q.parts[#q.parts+1]={line=line,object=item.object,c=color,width=thickness}
 end
 band("蓝晶内缘",inner+.11,.22,U.Color(.38,.83,1,.93))
 band("折光外晕",inner+.30,.55,U.Color(.40,.76,1,.25))
 band("暖金星轨",inner+.56,.105,U.Color(1,.80,.39,.97))
 for i=0,5 do band("流金轨迹 "..i,inner+.76,.10,U.Color(1,.89,.64,.86),i*math.pi/3+.12,.32)end
 return q
end
function RingCrossSection(q)
 local head,tail,radius=-math.huge,math.huge,0
 for _,v in ipairs(s.hull)do
  local offset=s.jet.transform:TransformPoint(v)-q.p
  local along=V.Dot(offset,q.normal);head=math.max(head,along);tail=math.min(tail,along)
  radius=math.max(radius,(offset-q.normal*along).magnitude)
 end
 return head,tail,radius,V.Dot(GetCenter()-q.p,q.normal)
end
function ShowRewardRing(q,visible,fade)
 fade=fade or 0
 if q.visible==visible and q.fade==fade then return end
 q.visible=visible;q.fade=fade
 for _,part in ipairs(q.parts)do
  part.object:SetActive(visible)
  if visible then
   local c=part.c;local tint=U.Color(c.r,c.g,c.b,c.a*(1-fade))
   part.line.startColor=tint;part.line.endColor=tint;part.line.startWidth=part.width*(1-fade*.65);part.line.endWidth=part.line.startWidth
  end
 end
 if visible and fade>0 then
  local mark=math.floor(fade*7)
  if mark~=q.sparkIndex then
   q.sparkIndex=mark;local right=V.Cross(V.up,q.normal).normalized
   local up=V.Cross(q.normal,right).normalized;local a=mark*2.40
   s.world.Pulse(q.p+(right*math.cos(a)+up*math.sin(a))*(q.inner+.28),.44)
  end
 end
end
function Show(enabled)s.world.SetVisible(s.jet,enabled)end
function Fade(amount)
 for _,m in ipairs(s.jet.materials)do
  if m:HasProperty("_Alpha")then m:SetFloat("_Alpha",clamp(amount,0,1))end
  if m:HasProperty("_BaseColor")then m:SetColor("_BaseColor",U.Color(.82,.95,1,clamp(amount,0,1)))end
 end
end
local function trailMaterial()
 if s.trailMaterial then return s.trailMaterial end
 local platform=s.world.GetResourceBundle().templates.platform
 local rr=platform:GetComponentsInChildren(typeof(U.Renderer),true);local m=U.Material(rr[0].sharedMaterial)
 for _,p in ipairs({"_BaseTex","_EmissionTex"})do if m:HasProperty(p)then m:SetTexture(p,U.Texture2D.whiteTexture)end end
 if m:HasProperty("_EmissionPower")then m:SetFloat("_EmissionPower",.46)end
 if m:HasProperty("_Alpha")then m:SetFloat("_Alpha",.72)end
 s.materials[#s.materials+1]=m;s.trailMaterial=m;return m
end
function BuildTrails()
 if #s.trails>0 then return end
 local anchors={};for _,v in ipairs(s.wingTips)do anchors[#anchors+1]={p=v,wing=true}end;for _,v in ipairs(s.engines)do anchors[#anchors+1]={p=v}end
 for i,a in ipairs(anchors)do
  local o=U.GameObject(a.wing and "翼尖连续星光"or "引擎流动星光");o.transform:SetParent(s.jet.transform,false);o.transform.localPosition=mirrored(a.p)
  local record={object=o,at=a.p,history={},wing=a.wing,index=i}
  local ok,why=pcall(function()
   local t=o:AddComponent(typeof(U.TrailRenderer));t.sharedMaterial=trailMaterial();t.time=a.wing and 1.6 or 1.1;t.minVertexDistance=.08
   t.startWidth=a.wing and .13 or .29;t.endWidth=.008;t.startColor=a.wing and U.Color(.40,.83,1,.80)or U.Color(1,.79,.36,.85);t.endColor=U.Color(.28,.69,1,0);t.emitting=false
   record.trail=t
  end)
  if not ok then
   local unused=o:GetComponent(typeof(U.TrailRenderer));if unused then unused.enabled=false;U.Object.Destroy(unused)end
   s.trailFallback=tostring(why);record.line=s.world.Beam("连续星光轨迹",o.transform.position,o.transform.position,.14,U.Color(.40,.83,1,.72));s.objects[#s.objects+1]=record.line
  end
  s.trails[#s.trails+1]=record
 end
end
function SetTrails(enabled,multiplier)
 if enabled then BuildTrails()end;s.trailsEnabled=enabled==true
 for _,a in ipairs(s.trails)do
  if a.trail then a.trail.emitting=enabled==true;a.trail.startWidth=(a.wing and .13 or .29)*(multiplier or 1)end
  if a.line then a.line.object:SetActive(enabled==true)end
 end
end
function Tick(dt)
 if not s.ready then return end;s.time=s.time+dt
 for _,a in ipairs(s.trails)do if a.line and s.trailsEnabled then
  a.history[#a.history+1]=a.object.transform.position;if #a.history>28 then table.remove(a.history,1)end
  local line=a.line.line;line.positionCount=#a.history
  for i,p in ipairs(a.history)do line:SetPosition(i-1,p)end
 end end
end
function GetState()
 return {ready=s.ready,visible=s.jet and s.jet.object.activeSelf or false,reflection=s.reflection,
  trails=#s.trails,trailsEnabled=s.trailsEnabled or false,trailFallback=s.trailFallback,wingSpan=s.wingSpan,jetLength=s.jetLength,
  center=s.center and {x=s.center.x,y=s.center.y,z=s.center.z},source="User-authorized generated topology, cleaned landing gear, actual open cockpit"}
end
function OnDestroy()
 for _,q in ipairs(s.objects)do s.world.Remove(q)end;for _,m in ipairs(s.materials)do U.Object.Destroy(m)end
 if s.root then U.Object.Destroy(s.root)end;s.ready=false
end
