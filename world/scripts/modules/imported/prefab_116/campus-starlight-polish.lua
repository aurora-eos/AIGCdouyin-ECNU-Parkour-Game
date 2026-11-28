---@id fd0baf10-ad5e-46fd-b866-7994430104f8
---@sourceScriptId dba82309-4952-493c-a154-5dc69105b1b7
---@referenceName campus-starlight-polish.lua
---@displayName 星光收集与校园融合表现
---@start
---@var PickupSound:UnityEngine.AudioClip=nil
---@name 普通星光收集音效
---@refFrom asset
---@assetCategory Music
---@dataType Audio
---@var PickupSoundVolume:number=0.34
---@name 收集音量
---@var PickupSoundMaxDistance:number=12
---@name 收集最大作用范围
---@end
-- Presentation only: this module never grants score, fragments or shop credit.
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
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local specs={coin={.68,.68,.14},crystal={.74,.74,.30},orb={.70,.70,.70}}
local cueTemplate,cueResources=nil,{}
function AttachTemplates(templates)
 local roots={{"丽娃星图 · 普通积分精修资源","专项精修 · 普通积分模板",{"coin","crystal","orb"}},
 {"丽娃星图 · 珊瑚危险能量资源","专项精修 · 危险能量模板",{"hazard_low","hazard_high","ground_vein"}}}
 for _,r in ipairs(roots)do
  local root=U.GameObject.Find(r[1]);local group=root and root.transform:Find(r[2])
  if not group then return false,"精修资产尚未就绪："..r[1]end
  for _,key in ipairs(r[3])do
   local t=group:Find(key);if not t then return false,"缺少星光模板："..key end
   templates[key]=t
  end
 end
 cueTemplate=templates.hazard_low
 return true
end
function Palette(key)
 if key=="backpack"or key=="star"then return nil end
 if key=="wash"then return {alpha=.20,power=.12,color=U.Color(.85,.95,1,.20),emission=U.Color(.68,.86,1,1)}end
 if key=="lane"then return {alpha=.96,power=.36,color=U.Color(1,.83,.26,.96),emission=U.Color(1,.74,.20,1)}end
 if key=="fragment"then return {alpha=.94,power=.88,color=U.Color(.89,.97,1,.94),emission=U.Color.white}end
 if key=="hazard_low"or key=="hazard_high"then return {alpha=.94,power=.50,color=U.Color(1,.93,.88,.94),emission=U.Color(1,.52,.25,1)}end
 if specs[key]then return {alpha=.98,power=.67,color=U.Color(1,.98,.87,.98),emission=U.Color(1,.88,.52,1)}end
 local power=key=="bounce"and .65 or key=="gate"and .46 or key=="platform"and .35 or key=="ground_vein"and .25 or .25
 local alpha=key=="ground_vein"and .48 or (key=="track"or key=="bridge")and .62 or .76
 return {alpha=alpha,power=power,color=U.Color(.84,.93,.96,alpha),emission=U.Color(.80,.93,1,1)}
end
function ApplyMaterial(mat,key)
 local p=Palette(key);if not p then return end
 local original=mat:HasProperty("_BaseColor")and mat:GetColor("_BaseColor")or U.Color.white
 if mat:HasProperty("_BaseTex")and mat:HasProperty("_EmissionTex")then
  mat:SetTexture("_EmissionTex",mat:GetTexture("_BaseTex")or U.Texture2D.whiteTexture);mat:SetTexture("_EmissionMask",U.Texture2D.whiteTexture)
  mat:SetColor("_EmissionColor",U.Color(original.r*p.emission.r,original.g*p.emission.g,original.b*p.emission.b,1));mat:SetFloat("_EmissionPower",p.power);mat:EnableKeyword("_EMISSION")
  if mat:HasProperty("_EmissionTexSpeed")then mat:SetVector("_EmissionTexSpeed",U.Vector4(.012,.006,0,0))end
 end
 local alpha=p.alpha
 if mat:HasProperty("_BaseColor")then
  local source=mat:GetColor("_BaseColor");alpha=math.min(alpha,source.a)
  mat:SetColor("_BaseColor",U.Color(source.r*p.color.r,source.g*p.color.g,source.b*p.color.b,alpha))
 end
 if mat:HasProperty("_Alpha")then mat:SetFloat("_Alpha",alpha)end
 if mat:HasProperty("_Metallic")then mat:SetFloat("_Metallic",specs[key]and .30 or .04)end
 if mat:HasProperty("_Smoothness")then mat:SetFloat("_Smoothness",.44)end
end
local function hash(id)
 local h=0;for i=1,#id do h=(h*31+string.byte(id,i))%65521 end
 return h
end
function Variant(id)
 local h=hash(id)
 local v=h%6;return v==0 and "orb"or v<3 and "crystal"or "coin"
end
-- Deterministic optional rewards: short lane phrases, never a mandatory route.
-- Existing owners retain IDs, counts, pickup thresholds and score authority.
function RunnerCollectible(w,at,i,curve,laneSpacing)
 local pattern={-1,-1,-1,0,0,1,1,1,0,0}
 local preferred=pattern[(i-1)%#pattern+1]
 local spacing=laneSpacing or w.laneWidth or 0
 if spacing<=.05 then preferred=0 end
 local blocked,low={},{}
 for _,g in ipairs(w.gates or {})do
  local ahead=g.s-at
  if math.abs(ahead)<3.2 then for _,o in ipairs(g.items or {})do
   if o.kind=="low"then
    if math.abs(ahead)<2.4 then low[o.lane]=math.min(low[o.lane]or math.huge,math.abs(ahead))end
   else blocked[o.lane]=true end
  end end
 end
 local lane=preferred
 if blocked[lane]then
  local candidates={0,-1,1};local best=math.huge
  for _,candidate in ipairs(candidates)do
   local d=math.abs(candidate-preferred)
   if not blocked[candidate]and (spacing>.05 or candidate==0)and d<best then lane=candidate;best=d end
  end
 end
 local height=i%9==0 and 2.20 or i%5==0 and 1.62 or 1.04
 if low[lane]then
  height=1.22+.98*math.cos(low[lane]/2.4*math.pi*.5)
 end
 -- Prevent optional high rewards at narrowing exits from asking for a late jump.
 if at<2.2 or (w.length and w.length-at<3.0)then height=1.04;lane=0 end
 local p=curve(w,at,lane*spacing)
 return p+V3(0,height,0),lane,height
end
function NewPool(create,parent,opts)
 opts=opts or {}
 local root=U.GameObject("普通星光 · 表现与声音");root.transform:SetParent(parent,true)
 local source=root:AddComponent(typeof(U.AudioSource));source.playOnAwake=false;source.loop=false
 source.spatialBlend=1;source.rolloffMode=U.AudioRolloffMode.Linear
 return {create=create,parent=parent,root=root,source=source,opts=opts,pools={coin={},crystal={},orb={}},
  flying={},labels={},hover={},scales={coin={},crystal={},orb={}},collectedVisuals=0,played=0,created=0,nextSound=-1,time=0}
end
local function make(ctx,key,name,p,scale)
 local q=specs[key];local size=scale or 1
 return ctx.create(key,name,p,q[1]*size,q[2]*size,q[3]*size,0)
end
function Draw(ctx,list,time)
 ctx.time=time;local count={coin=0,crystal=0,orb=0};local accents={}
 for i=1,math.min(36,#list)do
  local e=list[i];local key=Variant(e.id);count[key]=count[key]+1
  local pool=ctx.pools[key];local slot=count[key];local go=pool[slot]
  if not go then go=make(ctx,key,"普通积分 · "..key.." "..slot,V3.zero);pool[slot]=go;ctx.scales[key][slot]=go.transform.localScale;ctx.created=ctx.created+1 end
  go:SetActive(true)
  local phase=(hash(e.id)%4096)/4096*math.pi*2
  local bob=key=="coin"and .045 or key=="crystal"and .075 or .10
  go.transform.position=e.p+V3(0,bob*math.sin(time*(key=="orb"and 1.8 or 2.5)+phase)-specs[key][2]*.5,0)
  if key=="coin"then
   go.transform.rotation=U.Quaternion.Euler(0,time*62+phase*57.3,6*math.sin(time*1.4+phase))
  elseif key=="crystal"then
   go.transform.rotation=U.Quaternion.Euler(12*math.sin(time*1.2+phase),time*27+phase*57.3,9*math.sin(time*.8+phase))
  else
   go.transform.rotation=U.Quaternion.Euler(8*math.sin(time+phase),time*11+phase*57.3,8*math.cos(time*.8+phase))
  end
  local breath=key=="orb"and 1+.045*math.sin(time*2.1+phase)or 1
  go.transform.localScale=ctx.scales[key][slot]*breath
  if not accents[key]then accents[key]=e.p end
 end
 for key,pool in pairs(ctx.pools)do for i=count[key]+1,#pool do pool[i]:SetActive(false)end end
 ctx.active=count.coin+count.crystal+count.orb
 local accentTypes={"coin","crystal","orb"}
 if ctx.opts.hoverEffect then for i,key in ipairs(accentTypes)do
  local at=accents[key]
  local show=at~=nil and (key=="orb"or key=="crystal"and time%1.6<.72 or key=="coin"and time%1.9<.30)
  local h=ctx.hover[i]
  if not h and show and time>=(ctx.hoverRetry or 0)then
   local size=key=="coin"and .040 or key=="crystal"and .060 or .085
   local handle,why=Effect.create(self,ctx.opts.hoverEffect,at,{scale=size,parent=ctx.parent})
   if handle then h={handle=handle,played=time};ctx.hover[i]=h else ctx.effectError=tostring(why);ctx.hoverRetry=time+1 end
  end
  if h then
   local go=h.handle:GetGameObject();if go then go:SetActive(show);if at then go.transform.position=at end end
   if show and not h.handle:IsLooping()and time-h.played>(key=="orb"and 2.4 or key=="crystal"and 1.6 or 1.9)then h.handle:Play();h.played=time end
  end
 end end
end
local function label(ctx,p)
 local fonts=U.Resources.FindObjectsOfTypeAll(typeof(U.Font));local f=nil
 for i=0,fonts.Length-1 do if fonts[i].name=="NotoSansSC-Medium"then f=fonts[i];break end end
 if not f then return end
 local go=U.GameObject("普通星光 +1");go.transform:SetParent(ctx.root.transform,true)
 local canvas=go:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.WorldSpace
 go.transform.localScale=V3.one*.012
 local text=U.GameObject("积分增加");text.transform:SetParent(go.transform,false)
 local t=text:AddComponent(typeof(U.UI.Text));t.font=f;t.fontSize=28;t.text="+1";t.color=U.Color(1,.74,.13,1)
 t.alignment=U.TextAnchor.MiddleCenter;t.raycastTarget=false
 local rect=t:GetComponent(typeof(U.RectTransform));rect.sizeDelta=U.Vector2(90,50)
 ctx.labels[#ctx.labels+1]={object=go,text=t,p=p,started=ctx.time}
end
function Pickup(ctx,id,p,time)
 ctx.time=time;ctx.collectedVisuals=ctx.collectedVisuals+1
 if #ctx.flying<6 then
  local key=Variant(id);local o=make(ctx,key,"拾取 · 聚向花狮娘",p-V3(0,specs[key][2]*.5,0),.85)
  ctx.flying[#ctx.flying+1]={object=o,from=p,started=time,scale=o.transform.localScale}
 end
 if ctx.opts.pulse and time>=(ctx.nextPulse or 0)then ctx.opts.pulse(p,.16);ctx.nextPulse=time+.12 end
 if #ctx.labels<3 then label(ctx,p+V3(0,.6,0))end
 if gameAudio("Sound","star_"..Variant(id),p)then ctx.played=ctx.played+1;return end
 local volume=clamp(PickupSoundVolume or 0,0,1);local range=PickupSoundMaxDistance or 0
 if ctx.clip~=PickupSound then ctx.source:Stop();ctx.clip=PickupSound end
 ctx.source.volume=volume
 if ctx.clip and volume>0 and range>0 and time>=ctx.nextSound then
  ctx.root.transform.position=p;ctx.source.minDistance=math.min(1,range*.1);ctx.source.maxDistance=range
  ctx.source.pitch=1+(ctx.collectedVisuals%4)*.035;ctx.source:PlayOneShot(ctx.clip)
  ctx.nextSound=time+.085;ctx.played=ctx.played+1
 end
end
function Tick(ctx,time,actor)
 ctx.time=time
 for i=#ctx.flying,1,-1 do
  local f=ctx.flying[i];local k=clamp((time-f.started)/.22,0,1);local blend=1-(1-k)^3
  f.object.transform.position=V3.Lerp(f.from,actor+V3(0,1.1,0),blend)
  f.object.transform.localScale=f.scale*(1-k*.75)
  if k>=1 then U.Object.Destroy(f.object);table.remove(ctx.flying,i)end
 end
 local camera=ctx.opts.camera and ctx.opts.camera()or CS.DouyinCameraService.GetCamera()
 for i=#ctx.labels,1,-1 do
  local q=ctx.labels[i];local k=(time-q.started)/.45
  q.object.transform.position=q.p+V3(0,.45*k,0)
  if camera then q.object.transform.rotation=camera.transform.rotation end
  q.text.color=U.Color(1,.74,.13,clamp(1-k,0,1))
  if k>=1 then U.Object.Destroy(q.object);table.remove(ctx.labels,i)end
 end
 if ctx.clip~=PickupSound or (PickupSoundVolume or 0)<=0 or (PickupSoundMaxDistance or 0)<=0 then ctx.source:Stop();ctx.clip=PickupSound end
 ctx.source.volume=clamp(PickupSoundVolume or 0,0,1)
 if (PickupSoundMaxDistance or 0)>0 then ctx.source.maxDistance=PickupSoundMaxDistance;ctx.source.minDistance=math.min(1,PickupSoundMaxDistance*.1)end
end
function Ambient(ctx,actor,forward,enabled)
 if not ctx.lights then
  ctx.lights={}
  for i=1,2 do
   local o=U.GameObject("局部星光环境补光 "..i);o.transform:SetParent(ctx.root.transform,true)
   local l=o:AddComponent(typeof(U.Light));l.type=U.LightType.Point;l.range=i==1 and 4.2 or 3.0
   l.color=i==1 and U.Color(.32,.72,1,1)or U.Color(1,.77,.30,1)
   l.intensity=i==1 and .26 or .18;l.shadows=U.LightShadows.None
   ctx.lights[i]=l
  end
 end
 for i,l in ipairs(ctx.lights)do
  l.enabled=enabled==true;l.transform.position=actor+forward*(i==1 and 1.1 or -1.3)+V3(0,.65,0)
 end
end
function EntrancePoints(path)
 local points={};local function push(v)points[#points+1]=v end
 local first,door,last=path[1],path[2],path[3]
 local incoming,outgoing=first-door,last-door
 local before=door+incoming.normalized*math.min(3,incoming.magnitude*.75)
 local after=door+outgoing.normalized*math.min(3,outgoing.magnitude*.75)
 local function line(a,b)
  local n=math.max(1,math.ceil((b-a).magnitude/3.0));for i=0,n-1 do push(V3.Lerp(a,b,i/n))end
 end
 line(first,before)
 for i=0,12 do local t=i/12;push(before*(1-t)^2+door*(2*t*(1-t))+after*t*t)end
 line(after,last);push(last)
 return points
end
function BuildEntrance(path,create,parent)
 local points=EntrancePoints(path);local last=path[#path]
 local count=0
 for i=1,#points-1 do
  local a,b=points[i],points[i+1];local d=b-a
  if d.magnitude>.01 then
   local width=4.8+.6*clamp((last-(a+b)*.5).magnitude/8,0,1)
   local mid=(a+b)*.5;local o=create("track","校园星光铺装 · 连续入口 "..i,mid-V3(0,.045,0),width,.045,d.magnitude+.07,0)
   o.transform.rotation=U.Quaternion.LookRotation(d.normalized,V3.up)
   local solid=U.GameObject("校园星光铺装 · 实体面 "..i);solid.transform:SetParent(parent,true)
   solid.transform.position=mid;solid.transform.rotation=o.transform.rotation
   local collider=solid:AddComponent(typeof(U.BoxCollider));collider.size=V3(width,.07,d.magnitude+.07);collider.center=V3(0,-.035,0)
   count=count+1
  end
 end
 return count
end
function BuildEntryBlend(cfg,create,parent,world)
 local a,b,c=world(cfg.from.x,cfg.from.z,cfg.from.height),world(cfg.control.x,cfg.control.z,cfg.control.height),world(cfg.to.x,cfg.to.z,cfg.to.height)
 local previous=a
 for i=1,12 do
  local t=i/12;local next=a*(1-t)^2+b*(2*t*(1-t))+c*t*t
  local d=next-previous;local width=4.8;local mid=(previous+next)*.5
  local o=create("track","草坪入口 · 缓转星光铺装 "..i,mid-V3(0,.045,0),width,.045,d.magnitude+.07,0)
  o.transform.rotation=U.Quaternion.LookRotation(d.normalized,V3.up)
  local floor=U.GameObject("草坪入口 · 连续碰撞 "..i);floor.transform:SetParent(parent,true);floor.transform.position=mid;floor.transform.rotation=o.transform.rotation
  local col=floor:AddComponent(typeof(U.BoxCollider));col.size=V3(width,.07,d.magnitude+.07);col.center=V3(0,-.035,0)
  previous=next
 end
end
function NewCue(parent,p,caption,opts)
 opts=opts or {};if not cueTemplate then return nil end
 local source=cueTemplate:GetComponentsInChildren(typeof(U.Renderer),true)
 if source.Length==0 or source[0].sharedMaterials.Length==0 then return nil end
 local o=U.GameObject("星光危险预告 · 无字地面图形");o.transform:SetParent(parent,true);o.transform.position=p
 if opts.tangent then o.transform.rotation=U.Quaternion.LookRotation(opts.tangent,V3.up)end
 local vertices,indices={},{}
 local function triangle(a,b,c)
  local i=#vertices;vertices[#vertices+1]=V3(a[1],0,a[2]);vertices[#vertices+1]=V3(b[1],0,b[2]);vertices[#vertices+1]=V3(c[1],0,c[2])
  indices[#indices+1]=i;indices[#indices+1]=i+1;indices[#indices+1]=i+2
 end
 local function strip(ax,az,bx,bz,width)
  local dx,dz=bx-ax,bz-az;local len=math.sqrt(dx*dx+dz*dz);if len<.001 then return end
  local px,pz=-dz/len*width*.5,dx/len*width*.5
  local a,b,c,d={ax+px,az+pz},{bx+px,bz+pz},{bx-px,bz-pz},{ax-px,az-pz}
  triangle(a,b,c);triangle(a,c,d)
 end
 local spacing=opts.laneSpacing or 0
 local items=opts.items or {{lane=0,kind=caption=="moving"and "moving"or "low"}}
 for _,item in ipairs(items)do
  local x=(item.lane or 0)*spacing
  -- The bracket is in front of the real hazard, never a fake collision surface.
  for _,side in ipairs({-1,1})do
   strip(x+side*.77,-1.65,x+side*.77,-.72,.055)
   strip(x+side*.77,-1.65,x+side*.41,-1.65,.055)
   strip(x+side*.77,-.72,x+side*.41,-.72,.055)
  end
  if item.kind=="moving"then
   strip(x-1.12,-1.19,x+1.12,-1.19,.040)
   for _,side in ipairs({-1,1})do
    strip(x+side*.84,-1.00,x+side*1.12,-1.19,.075)
    strip(x+side*.84,-1.38,x+side*1.12,-1.19,.075)
   end
  else
   -- Two short open chevrons point toward the low energy bar.
   for _,z in ipairs({-1.43,-1.08})do
    strip(x-.25,z-.16,x,z,.075);strip(x+.25,z-.16,x,z,.075)
   end
  end
 end
 local vv=CS.System.Array.CreateInstance(typeof(V3),#vertices)
 local ii=CS.System.Array.CreateInstance(typeof(CS.System.Int32),#indices)
 for i,v in ipairs(vertices)do vv[i-1]=v end;for i,v in ipairs(indices)do ii[i-1]=v end
 local mesh=U.Mesh();mesh.name="珊瑚星光 · 无字警示图形";mesh.vertices=vv;mesh.triangles=ii;mesh:RecalculateNormals();mesh:RecalculateBounds()
 o:AddComponent(typeof(U.MeshFilter)).sharedMesh=mesh
 local mat=U.Material(source[0].sharedMaterials[0]);ApplyMaterial(mat,"hazard_low")
 if mat:HasProperty("_BaseTex")then mat:SetTexture("_BaseTex",U.Texture2D.whiteTexture)end
 if mat:HasProperty("_EmissionTex")then mat:SetTexture("_EmissionTex",U.Texture2D.whiteTexture)end
 if mat:HasProperty("_BaseColor")then mat:SetColor("_BaseColor",U.Color(1,.26,.10,.88))end
 if mat:HasProperty("_EmissionColor")then mat:SetColor("_EmissionColor",U.Color(1,.22,.07,1))end
 if mat:HasProperty("_EmissionPower")then mat:SetFloat("_EmissionPower",.50)end
 local renderer=o:AddComponent(typeof(U.MeshRenderer));renderer.sharedMaterial=mat
 renderer.shadowCastingMode=U.Rendering.ShadowCastingMode.Off;renderer.receiveShadows=false
 local cue={object=o,p=p,mesh=mesh,material=mat,renderer=renderer,grounded=true}
 cueResources[#cueResources+1]=cue;o:SetActive(false);return cue
end
function UpdateCue(cue,camera,enabled,time)
 if not cue or cue.disposed then return end;cue.object:SetActive(enabled)
 if not enabled then return end
 cue.object.transform.position=cue.p+V3(0,.008*math.sin(time*3.4),0)
 local mat=cue.material
 if mat:HasProperty("_EmissionPower")then mat:SetFloat("_EmissionPower",.46+.14*(.5+.5*math.sin(time*4.3)))end
end
function DisposeCue(cue)
 if not cue or cue.disposed then return end;cue.disposed=true
 U.Object.Destroy(cue.mesh);U.Object.Destroy(cue.material);U.Object.Destroy(cue.object)
end
function GetPoolState(ctx)
 local hover=0;if ctx then for _ in pairs(ctx.hover)do hover=hover+1 end end
 return ctx and {instances=ctx.created,active=ctx.active or 0,visualPickups=ctx.collectedVisuals,audioPlays=ctx.played,
  types={coin=#ctx.pools.coin,crystal=#ctx.pools.crystal,orb=#ctx.pools.orb},hoverEffects=hover,effectError=ctx.effectError}or nil
end
function Dispose(ctx)
 if not ctx or ctx.disposed then return end;ctx.disposed=true
 ctx.source:Stop();for _,f in ipairs(ctx.flying)do U.Object.Destroy(f.object)end
 for _,h in pairs(ctx.hover)do h.handle:Release()end
 U.Object.Destroy(ctx.root)
end
-- Shared native uGUI skin. Only canvases created by this project are eligible.
local canvasNames={"丽娃星图 · 第一段提示","丽娃星图 · 第一段跑酷界面","丽娃星图 · 第二段清新界面",
 "丽娃星图 · 第三段星光水战界面","丽娃星图 · 第四段星光巡航界面","丽娃星图 · 河西食堂结局界面","Liva Star Map interface"}
local skin={roots={},sprites={},owned={},buttons={},bubbles={},clock=0,scanAt=0,panels=0,titles=0,rootCount=0}
local V2=U.Vector2
local function asset(o)skin.owned[#skin.owned+1]=o;return o end
local function skinSprite(kind)
 if skin.sprites[kind]then return skin.sprites[kind]end
 local size=40;local radius=kind=="circle"and 19 or 11
 local texture=asset(U.Texture2D(size,size,U.TextureFormat.RGBA32,false))
 texture.name="丽娃星图 UI · "..kind;texture.wrapMode=U.TextureWrapMode.Clamp;texture.filterMode=U.FilterMode.Bilinear
 local pixels=CS.System.Array.CreateInstance(typeof(U.Color),size*size)
 for y=0,size-1 do for x=0,size-1 do
  local ax,ay=math.abs(x+.5-size/2),math.abs(y+.5-size/2)
  local qx,qy=ax-(size/2-radius-1),ay-(size/2-radius-1)
  local d=math.sqrt(math.max(0,qx)^2+math.max(0,qy)^2)+math.min(math.max(qx,qy),0)-radius
  if kind=="spark"then d=(math.sqrt(ax/17.5)+math.sqrt(ay/18.5)-1)*12 end
  if kind=="heart"then
   local nx=(x+.5-size/2)/15.6;local ny=(y+.5-size*.50)/15.6
   d=((nx*nx+ny*ny-1)^3-nx*nx*ny^3)*15
  end
  local a=clamp(.5-d,0,1)
  local rim=clamp(1-math.abs(d+1.1)/1.15,0,1)
  local shade=.94+.045*y/(size-1)
  if kind=="button"then shade=.82+.15*y/(size-1)+.05*rim end
  pixels[y*size+x]=U.Color(shade,shade*(1-.030*rim),shade*(1-.105*rim),a)
 end end
 texture:SetPixels(pixels);texture:Apply(false,true)
 local border=kind=="button"and 14 or 13
 local sprite
 if kind=="panel"or kind=="button"then
  sprite=asset(U.Sprite.Create(texture,U.Rect(0,0,size,size),V2(.5,.5),100,0,U.SpriteMeshType.FullRect,U.Vector4(border,border,border,border)))
 else sprite=asset(U.Sprite.Create(texture,U.Rect(0,0,size,size),V2(.5,.5),100))end
 skin.sprites[kind]=sprite;return sprite
end
function GetTouchButtonSprite()return skinSprite("button")end
local function childImage(parent,name,sprite,ax,ay,x,y,w,h,color)
 local go=U.GameObject(name);local image=go:AddComponent(typeof(U.UI.Image))
 image.raycastTarget=false;image.sprite=skinSprite(sprite);image.color=color
 go.transform:SetParent(parent.transform,false)
 local rt=image.rectTransform;rt.anchorMin=V2(ax,ay);rt.anchorMax=rt.anchorMin;rt.pivot=V2(.5,.5)
 rt.anchoredPosition=V2(x,y);rt.sizeDelta=V2(w,h)
 return image
end
local function softShadow(go,color,x,y)
 local shadow=go:GetComponent(typeof(U.UI.Shadow))
 if not shadow then shadow=go:AddComponent(typeof(U.UI.Shadow))end
 shadow.effectColor=color;shadow.effectDistance=V2(x,y);shadow.useGraphicAlpha=true;return shadow
end
local function ownPortrait(guide)
 -- Isolate one synchronous portrait render using the actual mascot meshes. Restore
 -- each original layer before returning and leave the gameplay camera untouched.
 if not guide or guide.name~="花狮娘"then return nil end
 local renderers=guide.gameObject:GetComponentsInChildren(typeof(U.Renderer),true)
 local layers,seen={},{};local bottom,top,center=math.huge,-math.huge,nil
 local go,cam,rt
 local ok,why=pcall(function()
  for i=0,renderers.Length-1 do
   local r=renderers[i];local o=r.gameObject
   if r.enabled and o.activeInHierarchy and (r:GetComponent(typeof(U.SkinnedMeshRenderer))or r:GetComponent(typeof(U.MeshRenderer)))then
    local id=o:GetInstanceID()
    if not seen[id]then layers[#layers+1]={o=o,layer=o.layer};seen[id]=true;o.layer=29 end
    local bounds=r.bounds
    if bounds.size.y>.1 and bounds.size.y<3.8 then
     if bounds.max.y>top then top=bounds.max.y;center=bounds.center end
     bottom=math.min(bottom,bounds.min.y)
    end
   end
  end
  assert(center and top>bottom,"mascot mesh bounds unavailable")
  local height=top-bottom
  local at=V3(guide.position.x,bottom+height*.745,guide.position.z)
  go=U.GameObject("丽娃星图 UI · 花狮娘一次性肖像相机")
  go.transform.position=at+guide.forward*2.1+V3.up*.06
  go.transform.rotation=U.Quaternion.LookRotation(at-go.transform.position,V3.up)
  cam=go:AddComponent(typeof(U.Camera));cam.enabled=false;cam.orthographic=true;cam.orthographicSize=height*.32
  cam.clearFlags=U.CameraClearFlags.SolidColor;cam.backgroundColor=U.Color(.96,.96,.89,0)
  cam.cullingMask=536870912;cam.nearClipPlane=.03;cam.farClipPlane=4
  rt=U.RenderTexture(144,144,16);rt.name="花狮娘 · 正式角色肖像";rt:Create()
  assert(rt:IsCreated(),"mascot portrait texture unavailable");cam.targetTexture=rt;cam:Render()
 end)
 if cam then cam.targetTexture=nil end
 for _,q in ipairs(layers)do q.o.layer=q.layer end
 if go then U.Object.Destroy(go)end
 if ok then skin.portrait=rt;skin.portraitError=nil;return rt end
 if rt then rt:Release();U.Object.Destroy(rt)end
 skin.portraitError=tostring(why);return nil
end
-- Unity's TextGenerator measures the actual active font, wrapped glyphs and line spacing.
function FitSpeech(root,label,text,portrait,maxWidth)
 label.text=text or "";label.resizeTextForBestFit=false;label.supportRichText=false
 label.horizontalOverflow=U.HorizontalWrapMode.Wrap;label.verticalOverflow=U.VerticalWrapMode.Truncate
 local left=portrait and 66 or 13
 local maxBody=math.max(46,(maxWidth or 565)-left-14)
 local natural=math.ceil(label.preferredWidth)+3
 local body=math.min(maxBody,natural)
 if natural>maxBody and not label.text:find("\n",1,true)then
  -- Balance the last line without using byte counts for Chinese punctuation.
  body=math.min(maxBody,math.ceil(natural/math.ceil(natural/maxBody)+label.fontSize*.85))
 end
 local rt=label.rectTransform;rt.anchorMin=V2(0,.5);rt.anchorMax=rt.anchorMin;rt.pivot=V2(0,.5)
 rt.anchoredPosition=V2(left,0);rt.sizeDelta=V2(body,512)
 local glyphH=math.ceil(label.preferredHeight)+4
 rt.sizeDelta=V2(body,glyphH);label.alignment=U.TextAnchor.MiddleLeft
 local width=left+body+14;local height=math.max(portrait and 58 or 32,glyphH+18)
 root:GetComponent(typeof(U.RectTransform)).sizeDelta=V2(width,height)
 skin.lastSpeechWidth=width;skin.lastSpeechHeight=height
 return width,height
end
function StyleSpeech(root,label,speaker,maxWidth)
 if not root or not label then return end
 local id=root:GetInstanceID();local b=skin.bubbles[id]
 if not b then
  local bg=root:GetComponent(typeof(U.UI.Image));if not bg then return end
  bg.sprite=skinSprite("panel");bg.type=U.UI.Image.Type.Sliced
  local outline=root:GetComponent(typeof(U.UI.Outline))or root:AddComponent(typeof(U.UI.Outline));outline.effectDistance=V2(1.3,-1.7)
  local frame=childImage(root,"对白 · 圆形徽章","circle",0,.5,36,0,52,52,U.Color(.95,.76,.36,1))
  local disk=childImage(frame.gameObject,"对白 · 肖像底","circle",.5,.5,0,0,46,46,U.Color(.77,.93,.98,1))
  local mask=disk.gameObject:AddComponent(typeof(U.UI.Mask));mask.showMaskGraphic=true
  local face=U.GameObject("对白 · 正式花狮娘肖像");local raw=face:AddComponent(typeof(U.UI.RawImage))
  raw.raycastTarget=false;face.transform:SetParent(disk.transform,false)
  local rt=raw.rectTransform;rt.anchorMin=V2(0,0);rt.anchorMax=V2(1,1);rt.offsetMin=V2.zero;rt.offsetMax=V2.zero
  local star=childImage(frame.gameObject,"对白 · 金色四芒","spark",.88,.12,0,0,13,15,U.Color(1,.80,.36,1))
  local blossom=childImage(disk.gameObject,"对白 · 食堂暖星","spark",.5,.5,0,0,28,30,U.Color(.97,.58,.19,1))
  local tail=root.transform:Find("气泡指向")
  b={bg=bg,frame=frame,disk=disk,face=raw,star=star,blossom=blossom,outline=outline,tail=tail and tail:GetComponent(typeof(U.UI.Image))};skin.bubbles[id]=b
 end
 local aunt=(speaker=="aunt"or speaker=="食堂阿姨"or speaker=="阿姨")
 local mascot=not aunt and (not speaker or speaker=="lion"or speaker=="flower"or speaker=="花狮娘")
 if b.speaker~=speaker or b.mascot==nil then
  b.speaker=speaker;b.mascot=mascot
  b.bg.color=aunt and U.Color(1,.955,.859,.98)or U.Color(.985,.987,.953,.98)
  b.disk.color=aunt and U.Color(1,.84,.61,1)or U.Color(.77,.93,.98,1)
  b.blossom.color=aunt and U.Color(.97,.58,.19,1)or U.Color(.20,.58,.76,1)
  label.color=aunt and U.Color(.36,.19,.105,1)or U.Color(.105,.21,.31,1)
  if b.tail then b.tail.color=b.bg.color end
  if b.outline then b.outline.effectColor=aunt and U.Color(.83,.56,.31,.9)or U.Color(.43,.71,.83,.88)end
 end
 if skin.portrait and b.face.texture~=skin.portrait then b.face.texture=skin.portrait end
 b.face.enabled=mascot and skin.portrait~=nil;b.blossom.enabled=not mascot
 return FitSpeech(root,label,label.text,true,maxWidth)
end
local cueDefs={walk={"WASD","移动"},first_jump={"SPACE","普通跳跃"},moving_pad={"SPACE","跃上移动盘"},
 ferry_board={"SPACE","跳上渡盘"},ferry_exit={"SPACE","跳向对岸"},roof_leap={"D","向右飞跃"},
 bridge_dive={"SPACE","跃入丽娃河"},flight_altitude={"W / S","升高 / 降低"},
 flight_altitude_touch={"摇杆","上推升高，下拉降低"},lunch_order={"E","点餐"}}
local touchCues={walk={"摇杆","移动"},first_jump={"跳跃","拾取星图碎片"},moving_pad={"跳跃","跃上移动盘"},
 ferry_board={"跳跃","跳上渡盘"},ferry_exit={"跳跃","跳向对岸"},roof_leap={"摇杆","向右飞跃"},
 bridge_dive={"点按","跃入丽娃河"},lunch_order={"点按","点餐"}}
local hints={seen={},count=0}
function AttachActionCues(parent,font)
 if hints.root or not parent or not font then return end
 local image=childImage(parent,"星图 · 当前操作","panel",.77,.14,0,0,210,53,U.Color(.145,.27,.36,.96))
 image.type=U.UI.Image.Type.Sliced
 local root=image.gameObject
 local order=root:AddComponent(typeof(U.Canvas));order.overrideSorting=true;order.sortingOrder=85
 local group=root:AddComponent(typeof(U.CanvasGroup));group.interactable=false;group.blocksRaycasts=false
 local cap=childImage(root,"键帽","button",0,.5,50,1,77,36,U.Color(.96,.83,.49,1))
 cap.type=U.UI.Image.Type.Sliced
 local function text(parent,name,size,color)
  local obj=U.GameObject(name);local label=obj:AddComponent(typeof(U.UI.Text))
  obj.transform:SetParent(parent.transform,false);label.font=font;label.fontSize=size;label.color=color
  label.alignment=U.TextAnchor.MiddleCenter;label.raycastTarget=false
  local rt=label.rectTransform;rt.anchorMin=V2.zero;rt.anchorMax=V2.one;rt.offsetMin=V2.zero;rt.offsetMax=V2.zero
  return label
 end
 hints.key=text(cap.gameObject,"按键",21,U.Color(.12,.23,.30,1));hints.key.fontStyle=U.FontStyle.Bold
 hints.action=text(root,"动作",17,U.Color(1,.98,.88,1))
 hints.action.rectTransform.offsetMin=V2(96,0);hints.action.rectTransform.offsetMax=V2(-10,0)
 hints.root=root;hints.group=group;hints.cap=cap;root:SetActive(false)
end
function OfferActionCue(id,attempt)
 local def=(U.Application.isMobilePlatform and touchCues[id]) or cueDefs[id];attempt=attempt or 0
 if not def or not hints.root or hints.seen[id]==attempt then return false end
 hints.seen[id]=attempt;hints.current=id;hints.started=skin.clock;hints.ending=nil;hints.count=hints.count+1
 hints.key.text=def[1];hints.action.text=def[2]
 hints.root.transform.sizeDelta=V2(110+math.ceil(hints.action.preferredWidth),49)
 hints.group.alpha=0;hints.root:SetActive(true);gameAudio("Sound","panel");return true
end
function CompleteActionCue(id)
 if hints.current~=id or hints.ending then return false end
 hints.ending=skin.clock;return true
end
local function tickCue()
 if not hints.current then return end
 local a=math.min(1,(skin.clock-hints.started)/.16)
 local fade=hints.ending and math.max(0,1-(skin.clock-hints.ending)/.17)or 1
 hints.group.alpha=a*fade
 local pop=1-.10*(1-a)^2+.024*math.sin(a*math.pi);hints.root.transform.localScale=V3(pop,pop,1)
 local flash=math.max(0,1-(skin.clock-hints.started)/.30)
 hints.cap.color=U.Color(.96+.04*flash,.83+.15*flash,.49+.39*flash,1)
 if fade<=0 then hints.root:SetActive(false);hints.current=nil;hints.ending=nil end
end
function StyleCountdown(label)
 if not label then return end
 label.fontStyle=U.FontStyle.Bold;label.color=U.Color(1,.89,.49,1);label.raycastTarget=false
 local line=label:GetComponent(typeof(U.UI.Outline))or label.gameObject:AddComponent(typeof(U.UI.Outline))
 line.effectColor=U.Color(.10,.37,.58,1);line.effectDistance=V2(2.2,-2.2)
end
local function hookButton(button,image)
 local go=button.gameObject;local trigger=go:GetComponent(typeof(U.EventSystems.EventTrigger))or go:AddComponent(typeof(U.EventSystems.EventTrigger))
 local labels=go:GetComponentsInChildren(typeof(U.UI.Text),true)
 local label=labels.Length>0 and labels[0]or nil
 if label then
  -- The hit target remains at its authored size; only the caption is fitted.
  local rt=label.rectTransform;local room=rt.rect
  if room and room.width>0 and room.height>0 then
   label.fontSize=math.min(23,math.max(15,label.fontSize))
   while label.fontSize>14 and (label.preferredWidth>room.width-2 or label.preferredHeight>room.height)do
    label.fontSize=label.fontSize-1
   end
  end
 end
 local q={b=button,label=label,base=label and label.rectTransform.anchoredPosition,travel=0,target=0,entries={}}
 local colors=button.colors;colors.highlightedColor=U.Color(1,1,1,1);colors.pressedColor=U.Color(.84,.91,.98,1)
 colors.disabledColor=U.Color(.68,.75,.79,.77);colors.fadeDuration=.1;button.colors=colors
 if not button.targetGraphic then button.targetGraphic=image end
 q.shadow=softShadow(go,U.Color(.11,.24,.34,.30),0,-2.3)
 local function bind(kind,fn)
  local e=U.EventSystems.EventTrigger.Entry();e.eventID=kind;e.callback:AddListener(fn)
  trigger.triggers:Add(e);q.entries[#q.entries+1]={trigger=trigger,entry=e,fn=fn}
 end
 local t=U.EventSystems.EventTriggerType
 bind(t.PointerEnter,function()q.over=true;q.target=1.65 end)
 bind(t.PointerExit,function()q.over=false;q.target=0 end)
 bind(t.PointerDown,function()q.target=-1.65 end)
 bind(t.PointerUp,function()q.target=q.over and 1.65 or 0 end)
 skin.buttons[#skin.buttons+1]=q
end
local seam={["上沿"]=true,["下沿"]=true,["左沿"]=true,["右沿"]=true,["上沿细纹"]=true,["下沿细纹"]=true,["左沿细纹"]=true,["右沿细纹"]=true,
 ["细蓝边"]=true,["结算金沿"]=true,["完成细金边"]=true,["提示金色细边"]=true,["失败金沿"]=true,["商店顶金沿"]=true}
local accented={["Panel"]=true,["第一段任务卡"]=true,["当前段落"]=true,["第一段完成"]=true,["第二段当前目标"]=true,
 ["第二段半互动结算"]=true,["星光武器商店"]=true,["第三段岸边结算"]=true,["第四段河西食堂门口结算"]=true}
local function styleCanvas(root)
 local images=root:GetComponentsInChildren(typeof(U.UI.Image),true)
 for i=0,images.Length-1 do
  local im=images[i];local go=im.gameObject;local name=go.name;local size=im.rectTransform.sizeDelta
  if name:find("生命星格",1,true)then
   im.sprite=skinSprite("heart");im.rectTransform.localRotation=U.Quaternion.identity;im.preserveAspect=true
  elseif seam[name]then im.enabled=false
  elseif name:find("血量条底",1,true)or name:find("蓄力条底",1,true)or name=="航程底纹"then
   im.sprite=skinSprite("panel");im.type=U.UI.Image.Type.Sliced
  elseif size.x>=42 and size.y>=29 and not name:find("遮罩",1,true)and not name:find("气泡",1,true)
    and im.type~=U.UI.Image.Type.Filled and (not im.sprite or im.sprite.texture==U.Texture2D.whiteTexture)then
   local button=go:GetComponent(typeof(U.UI.Button))
   im.sprite=skinSprite(button and "button"or "panel");im.type=U.UI.Image.Type.Sliced
   local c=im.color
   if c.a>.5 and c.g>c.r and c.b<c.g then im.color=U.Color(c.r*.97,c.g,math.min(1,c.b+.09),c.a)end
   if button then hookButton(button,im)
   else softShadow(go,U.Color(.09,.20,.31,.16),0,-2.0)end
   if accented[name]then
    childImage(go,"页角 · 星芒","spark",1,1,-14,-14,13,15,U.Color(1,.78,.36,.90))
    childImage(go,"页角 · 微光","spark",1,1,-24,-10,5,6,U.Color(.51,.84,.95,.84))
   end
   skin.panels=skin.panels+1
  end
 end
 local texts=root:GetComponentsInChildren(typeof(U.UI.Text),true)
 for i=0,texts.Length-1 do
  local l=texts[i]
  if l.fontSize>=22 then
   l.fontStyle=U.FontStyle.Bold
   local c=l.color
   softShadow(l.gameObject,c.r*.21+c.g*.72+c.b*.07>.58 and U.Color(.075,.18,.29,.40)or U.Color(.80,.91,.97,.72),.55,-.85)
   skin.titles=skin.titles+1
  end
 end
 skin.rootCount=skin.rootCount+1
end
function TickCampusUI(dt,guide)
 skin.clock=skin.clock+math.min(.1,math.max(0,dt or 0))
 tickCue()
 if skin.clock>=skin.scanAt then
  skin.scanAt=skin.clock+.6
  for _,name in ipairs(canvasNames)do if not skin.roots[name]then
   local root=U.GameObject.Find(name)
   if root then
    local ok,why=pcall(styleCanvas,root);skin.roots[name]=root;if not ok then skin.error=tostring(why)end
   end
  end end
  if not skin.portrait and guide and skin.clock>(skin.nextPortrait or 0)then
   skin.nextPortrait=skin.clock+8;local texture=ownPortrait(guide)
   if texture then for _,b in pairs(skin.bubbles)do b.face.texture=texture;b.face.enabled=b.mascot end end
  end
 end
 local a=1-math.exp(-22*math.min(dt or 0,.1))
 for _,q in ipairs(skin.buttons)do
  if q.b and q.b.gameObject.activeInHierarchy and q.label then
   local goal=q.b.interactable and q.target or 0
   if math.abs(q.travel-goal)>.022 then
    q.travel=q.travel+(goal-q.travel)*a
    q.label.rectTransform.anchoredPosition=q.base+V2(0,q.travel)
    q.shadow.effectDistance=V2(0,-2.3-q.travel*.45)
   end
  end
 end
end
function GetCampusUIState()
 return {canvases=skin.rootCount,panels=skin.panels,buttons=#skin.buttons,titles=skin.titles,portrait=skin.portrait~=nil,
  cue=hints.current or "",cueShows=hints.count,speechWidth=skin.lastSpeechWidth,speechHeight=skin.lastSpeechHeight,
  error=skin.error or "",portraitError=skin.portraitError or ""}
end
function OnDestroy()
 for _,q in ipairs(skin.buttons)do for _,h in ipairs(q.entries)do
  pcall(function()h.entry.callback:RemoveListener(h.fn);h.trigger.triggers:Remove(h.entry)end)
 end end
 if skin.portrait then skin.portrait:Release();U.Object.Destroy(skin.portrait);skin.portrait=nil end
 for i=#skin.owned,1,-1 do U.Object.Destroy(skin.owned[i])end
 skin.owned={};skin.buttons={};skin.bubbles={};skin.roots={};skin.sprites={}
 for _,cue in ipairs(cueResources)do DisposeCue(cue)end
 cueResources={};cueTemplate=nil
end
