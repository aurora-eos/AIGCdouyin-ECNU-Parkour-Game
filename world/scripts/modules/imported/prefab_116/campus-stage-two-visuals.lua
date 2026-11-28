---@id 883aa2ed-88b0-475d-8fc0-f79e8fda8248
---@sourceScriptId c0bb48c5-8045-4a2c-840d-e17cdf743795
---@referenceName campus-stage-two-visuals.lua
---@displayName 第二段星光设施与轻量界面
-- All visible course meshes are published paid starlight assets. Invisible
-- native colliders describe the exact playable surface; no visible box fallback.
local U=CS.UnityEngine
local V3=U.Vector3
local Effect=require("official.effect.playback")
local s={ready=false,materials={},cache={},effects={},meshes={},objects={},aura={}}
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
-- Cross-track coordinates describe an inked lip and a long, soft falloff.
-- The rightmost quarter is a separate, dashed lane-divider motif.
function NewRouteInk(goldRails)
 local width,height=64,96
 local tex=U.Texture2D(width,height,U.TextureFormat.RGBA32,true)
 tex.name="蓝金星纹 · 可平铺边缘图集";tex.wrapMode=U.TextureWrapMode.Repeat;tex.filterMode=U.FilterMode.Trilinear
 local pixels=CS.System.Array.CreateInstance(typeof(U.Color),width*height)
 for y=0,height-1 do
  local v=(y+.5)/height
  local wave=math.sin(v*math.pi*2)
  for x=0,width-1 do
   local u=(x+.5)/width
   local alpha,gold
   if u<.75 then
    local d=u/.75
    local bloom=math.exp(-((d-.23)/.27)^2)*.34
    local lip=math.exp(-((d-.24)/.058)^2)*.57
    local branch=math.exp(-((d-.34-.058*wave)/.026)^2)
    gold=branch*(.12+.88*math.max(0,wave)^2)
    local tip=clamp(d/.13,0,1)*clamp((1-d)/.28,0,1)
    alpha=(bloom+lip+gold*.41)*tip
   else
    local d=(u-.75)*4
    local dash=clamp((.78-v)*12,0,1)*clamp((v-.12)*12,0,1)
    gold=.48+.22*wave
    alpha=math.exp(-((d-.5)/.24)^2)*(.14+.48*dash)
   end
   if goldRails and u<.75 then
    -- Oxidized bronze outer bevels keep the champagne core legible against
    -- both the pale roof and the blue glass. The rhombi repeat in world metres.
    local d=u/.75
    local centre=clamp(1-math.abs(d-.49)*2.3,0,1)
    local glint=math.exp(-((d-.29)/.05)^2)+.7*math.exp(-((d-.73)/.035)^2)
    local gem=math.abs((v-.5)*2)+math.abs((d-.51)*2.5)
    local inlay=math.exp(-((gem-.34)/.046)^2)
    pixels[y*width+x]=U.Color(clamp(.43+.63*centre+.46*glint+.48*inlay,0,1),
     clamp(.18+.49*centre+.56*glint+.45*inlay,0,1),clamp(.035+.13*centre+.42*glint+.49*inlay,0,1),.98)
   else
    pixels[y*width+x]=U.Color(.42+gold*.47,.79+gold*.01,.97-gold*.48,clamp(alpha,0,.89))
   end
  end
 end
 tex:SetPixels(pixels);tex:Apply(true,true)
 local shader=U.Shader.Find("Unlit/Transparent") or U.UI.Graphic.defaultGraphicMaterial.shader
 local mat=U.Material(shader);mat.mainTexture=tex;mat.renderQueue=3022
 return {texture=tex,material=mat,goldRails=goldRails,meshes={},vertices=0,sections=0,laneMetres=0,edgeMetres=0,shader=shader.name}
end
-- For a tight turn the inner offset curve can cross itself. Clip that loop at
-- the intersection of the incoming/outgoing edges, retaining the real pavement.
local function trimInkBend(path)
 local function cross(x,z,xx,zz)return x*zz-z*xx end
 local function intersect(ax,az,bx,bz,cx,cz,dx,dz)
  local ux,uz,vx,vz=bx-ax,bz-az,dx-cx,dz-cz
  local det=cross(ux,uz,vx,vz);if math.abs(det)<.000001 then return end
  return cross(cx-ax,cz-az,vx,vz)/det,cross(cx-ax,cz-az,ux,uz)/det
 end
 for i=1,#path-3 do
  local a,b=path[i],path[i+1]
  for j=i+2,#path-1 do
   local c,d=path[j],path[j+1]
   local t,u=intersect(a.x,a.z,b.x,b.z,c.x,c.z,d.x,d.z)
   if t and t>=0 and t<=1 and u>=0 and u<=1 then
    local function edge(key)
     local p,q,v,w=a[key],b[key],c[key],d[key]
     local k=intersect(p.x,p.z,q.x,q.z,v.x,v.z,w.x,w.z)
     return p+(q-p)*(k or t)
    end
    local left,right=edge("a"),edge("b")
    local joint={a=left,b=right,u0=a.u0,u1=a.u1,v=a.v+(b.v-a.v)*t,x=(left.x+right.x)*.5,z=(left.z+right.z)*.5}
    local lo,hi=i+1,j
    -- Both sides of the miter must be ahead of their last sample. Trim
    -- near-coincident samples to avoid a tiny reversed triangle at the join.
    local margin=(left-right).magnitude+.26
    while lo>2 and (path[lo-1].a-left).magnitude<margin do lo=lo-1 end
    while hi<#path-1 and (path[hi+1].b-right).magnitude<margin do hi=hi+1 end
    for k=hi,lo,-1 do table.remove(path,k)end
    table.insert(path,lo,joint)
    return
   end
  end
 end
end
function DrawRouteInk(ink,parent,name,rows,lawn)
 if #rows<2 then return end
 local verts,uvs,tri={},{},{}
 local distance=0
 for i,row in ipairs(rows)do
  if i>1 then distance=distance+(row.p-rows[i-1].p).magnitude end
  row.inkDistance=distance
 end
 local function strip(sign,lane,face)
  local path,folded={},false
  local function flush()
   if folded then trimInkBend(path)end
   local prev
   for _,q in ipairs(path)do
    local first=#verts
    verts[first+1]=q.a;verts[first+2]=q.b
    uvs[first+1]=U.Vector2(q.u0,q.v);uvs[first+2]=U.Vector2(q.u1,q.v)
    if prev then
     local a,b,c,d=prev,prev+1,first,first+1
     if sign>0 then a,b=b,a;c,d=d,c end
     for _,n in ipairs({a,b,c,b,d,c})do tri[#tri+1]=n end
    end
    prev=first
   end
   path={};folded=false
  end
  for _,row in ipairs(rows)do
   if lane and (row.lane or 0)<=0 then flush()
   else
    local half=row.width*.5
    local a,b,ya,yb,u0,u1
    if lane then
     a=row.lane*.5-.09;b=row.lane*.5+.09;ya=.047;yb=ya;u0=.752;u1=.997
    elseif face=="inner" then
     a=half-.43;b=half-.39;ya=.055;yb=.225;u0=.01;u1=.23
    elseif face=="crown" then
     a=half-.39;b=half-.105;ya=.225;yb=.275;u0=.015;u1=.735
    elseif face=="outer" then
     a=half-.105;b=half-.055;ya=.275;yb=.045;u0=.52;u1=.735
    elseif lawn then
     -- Core sits on the paid mesh lip. The skirt descends toward the paving.
     a=half-.34;b=half+1.04;ya=.043;yb=-.13;u0=.003;u1=.747
    else
     a=half-.51;b=half-.08;ya=.047;yb=ya;u0=.003;u1=.747
    end
    local across=row.deckRight or row.right
    local p=row.p+across*(a*sign)+V3(0,ya,0)
    local q=row.p+across*(b*sign)+V3(0,yb,0)
    local last=path[#path]
    if last then
     local w=last.b-last.a;local d=p-last.a
     if (w.z*d.x-w.x*d.z)*sign>0 then folded=true end
    end
    path[#path+1]={a=p,b=q,x=(p.x+q.x)*.5,z=(p.z+q.z)*.5,u0=u0,u1=u1,v=row.inkDistance/3.8}
   end
  end
  flush()
 end
 for _,side in ipairs({-1,1})do
  if ink.goldRails then strip(side,false,"inner");strip(side,false,"crown");strip(side,false,"outer")
  else strip(side,false)end
  strip(side,true)
 end
 local vs=CS.System.Array.CreateInstance(typeof(V3),#verts);local us=CS.System.Array.CreateInstance(typeof(U.Vector2),#uvs)
 local ids=CS.System.Array.CreateInstance(typeof(CS.System.Int32),#tri)
 for i,p in ipairs(verts)do vs[i-1]=p;us[i-1]=uvs[i]end
 for i,k in ipairs(tri)do ids[i-1]=k end
 local mesh=U.Mesh();mesh.name=name;mesh.vertices=vs;mesh.uv=us;mesh.triangles=ids;mesh:RecalculateBounds()
 local o=U.GameObject(name);o.transform:SetParent(parent,true);o:AddComponent(typeof(U.MeshFilter)).sharedMesh=mesh
 local r=o:AddComponent(typeof(U.MeshRenderer));r.sharedMaterial=ink.material;r.shadowCastingMode=U.Rendering.ShadowCastingMode.Off;r.receiveShadows=false
 ink.meshes[#ink.meshes+1]=mesh;ink.vertices=ink.vertices+#verts;ink.sections=ink.sections+1;ink.edgeMetres=ink.edgeMetres+2*distance
 for i=2,#rows do if (rows[i].lane or 0)>0 and (rows[i-1].lane or 0)>0 then ink.laneMetres=ink.laneMetres+2*(rows[i].inkDistance-rows[i-1].inkDistance)end end
 return r
end
function TickRouteInk(ink,t)
 if t<(ink.nextTick or 0)then return end
 ink.nextTick=t+.08;ink.material.mainTextureOffset=U.Vector2(0,(-t*.095)%1)
end
function RouteInkState(ink)
 return ink and {sections=ink.sections,edgeMetres=ink.edgeMetres,laneMetres=ink.laneMetres,vertices=ink.vertices,materials=1,shader=ink.shader}or nil
end
function DisposeRouteInk(ink)
 if not ink then return end
 for _,m in ipairs(ink.meshes)do U.Object.Destroy(m)end
 U.Object.Destroy(ink.material);U.Object.Destroy(ink.texture)
end
local function clean(o)
 for _,typ in ipairs({typeof(U.Collider),typeof(U.Animator),typeof(U.Animation)})do
  local cs=o:GetComponentsInChildren(typ,true);for i=0,cs.Length-1 do cs[i].enabled=false end
 end
end
local function materials(o,key,unique)
 local rs=o:GetComponentsInChildren(typeof(U.Renderer),true);local own={}
 for i=0,rs.Length-1 do
  local r=rs[i];local arr=r.sharedMaterials
  for j=0,arr.Length-1 do
   local source=arr[j];local id=key..":"..source:GetInstanceID();local m=not unique and s.cache[id]or nil
   if not m then
    m=U.Material(source)
    if s.style then s.style.ApplyMaterial(m,key)end
    if key=="gate" and m:HasProperty("_Cull")then m:SetFloat("_Cull",0)end
    if key=="hazard_low" or key=="hazard_high" then
     if m:HasProperty("_BaseColor")then m:SetColor("_BaseColor",U.Color(1,.285,.19,1))end
     if m:HasProperty("_EmissionColor")then m:SetColor("_EmissionColor",U.Color(1,.135,.04,1))end
     if m:HasProperty("_EmissionPower")then m:SetFloat("_EmissionPower",.43)end
    end
    s.materials[#s.materials+1]=m;if not unique then s.cache[id]=m end
   end
   arr[j]=m;own[#own+1]=m
  end
  r.sharedMaterials=arr;r.shadowCastingMode=U.Rendering.ShadowCastingMode.Off;r.receiveShadows=false
 end
 return rs,own
end
function Initialize(owner,templates,energy,style)
 if s.ready then return true end
 s.root=U.GameObject("丽娃星图 · 第二段屋顶运行对象");s.root.transform:SetParent(owner,true)
 s.templates=templates;s.energy=energy or {};s.style=style;s.time=0;s.ready=true;return true
end
function GetRoot()return s.root and s.root.transform end
function RoofRoute(name,rows,parent)
 if not s.routeInk then s.routeInk=NewRouteInk(true)end
 return DrawRouteInk(s.routeInk,parent or s.root.transform,name.." · 金色星图浮雕边栏",rows,false)
end
function Model(key,name,p,width,height,depth,yaw,unique)
 local template=s.templates[key]or key=="lane"and s.templates.track;if not template then error("stage2-paid-template-missing:"..key)end
 local pivot=U.GameObject(name);pivot.transform:SetParent(s.root.transform,true)
 pivot.transform.position=p;pivot.transform.rotation=U.Quaternion.Euler(0,yaw or 0,0)
 local object=U.Object.Instantiate(template.gameObject,pivot.transform);object:SetActive(true);clean(object)
 object.transform.localPosition=V3.zero;object.transform.localRotation=U.Quaternion.identity
 object.transform.localScale=V3(width,height,depth)
 if key=="gate" and not U.Application.isMobilePlatform then
  -- The arch is modelled with a real opening. Keep only that mesh solid,
  -- even though the shared visual clone strips colliders from other effects.
  local filters=object:GetComponentsInChildren(typeof(U.MeshFilter),false)
  for i=0,filters.Length-1 do
   local filter=filters[i]
   if filter.sharedMesh then
    local c=filter.gameObject:AddComponent(typeof(U.MeshCollider))
    c.sharedMesh=filter.sharedMesh
   end
  end
 end
 local rs,mats=materials(object,key,unique)
 local result={object=pivot,transform=pivot.transform,renderers=rs,materials=mats,key=key}
 s.objects[#s.objects+1]=result;return result
end
function SetVisible(part,enabled)part.object:SetActive(enabled==true)end
-- One shared atlas for all warning bands. Repeated inverted Vs ask for a jump,
-- double-ended arrows mark moving hazards; an oxblood rim works in full sun.
local function warningEnamel()
 if s.warningMaterial then return s.warningMaterial end
 local width,height=128,96
 local tex=U.Texture2D(width,height,U.TextureFormat.RGBA32,true)
 tex.name="珊瑚警示珐琅 · 跳跃与横移";tex.wrapMode=U.TextureWrapMode.Clamp;tex.filterMode=U.FilterMode.Trilinear
 local data=CS.System.Array.CreateInstance(typeof(U.Color),width*height)
 for y=0,height-1 do for x=0,width-1 do
  local u=(x+.5)/width;local v=((y+.5)%(height/2))/(height/2)
  local edge=math.min(u*3,(1-u)*3,v,1-v)
  local rim=edge<.095
  local jump=y<height/2
  local glyph=false
  if jump then
   local cell=math.abs((u*3)%1-.5)
   glyph=cell<.35 and math.abs(v-(.71-1.12*cell))<.12
  else
   local a=math.abs(u-.5);local b=math.abs(v-.5)
   glyph=(a<.36 and b<.074) or (a>.20 and a<.40 and math.abs(a-(.38-b*.49))<.049 and b<.31)
  end
  local glint=math.exp(-((v-.82)/.09)^2)
  local col=rim and U.Color(.26,.028,.048,1) or glyph and U.Color(1,.946,.768,1)
   or U.Color(.77+.21*v,.095+.115*v+.13*glint,.065+.09*v+.07*glint,1)
  data[y*width+x]=col
 end end
 tex:SetPixels(data);tex:Apply(true,true)
 local shader=U.Shader.Find("Unlit/Transparent")or U.UI.Graphic.defaultGraphicMaterial.shader
 local mat=U.Material(shader);mat.mainTexture=tex;mat.renderQueue=3024
 s.warningTexture=tex;s.warningMaterial=mat;s.materials[#s.materials+1]=mat
 return mat
end
function MarkHazard(ob,width,height,depth,moving)
 local mat=warningEnamel()
 -- Local coordinates keep the sloped enamel face attached to the hazard in a lane change.
 local low=height<1
 local bottom,top=low and .025 or height*.50,low and height*.84 or height*.76
 local front=-depth*.5-.028
 local vs={V3(-width*.49,bottom,front-.09),V3(width*.49,bottom,front-.09),
           V3(-width*.455,top,front),V3(width*.455,top,front)}
 local v0=moving and .505 or .005
 local us={U.Vector2(0,v0),U.Vector2(1,v0),U.Vector2(0,v0+.49),U.Vector2(1,v0+.49)}
 local vertices=CS.System.Array.CreateInstance(typeof(V3),4)
 local uv=CS.System.Array.CreateInstance(typeof(U.Vector2),4)
 local tris=CS.System.Array.CreateInstance(typeof(CS.System.Int32),6)
 for i,p in ipairs(vs)do vertices[i-1]=p;uv[i-1]=us[i]end
 for i,n in ipairs({0,2,1,1,2,3})do tris[i-1]=n end
 local mesh=U.Mesh();mesh.name=moving and "横移双箭警纹" or "跃起折线警纹"
 mesh.vertices=vertices;mesh.uv=uv;mesh.triangles=tris;mesh:RecalculateBounds();s.meshes[#s.meshes+1]=mesh
 local sign=U.GameObject(mesh.name);sign.transform:SetParent(ob.transform,false)
 sign:AddComponent(typeof(U.MeshFilter)).sharedMesh=mesh
 local renderer=sign:AddComponent(typeof(U.MeshRenderer));renderer.sharedMaterial=mat
 renderer.shadowCastingMode=U.Rendering.ShadowCastingMode.Off;renderer.receiveShadows=false
end
local function trackRight(d)
 return V3(d.z,0,-d.x).normalized
end

local function edgeOffset(rows,i)
 local p=rows[i].p
 local before=i>1 and trackRight(p-rows[i-1].p) or nil
 local after=i<#rows and trackRight(rows[i+1].p-p) or nil
 if not before or not after then return (before or after)*rows[i].width*.5 end
 local miter=(before+after).normalized
 return miter*(rows[i].width*.5/math.max(.65,V3.Dot(miter,before)))
end

local function mobileDeckSupport(rows,parent)
 -- Straight sections use overlapping boxes, matching the visible surface at the sampled turns.
 local at=1
 while at<#rows do
  local stop=at+1
  local a=rows[at].p
  local heading=(rows[stop].p-a).normalized
  local width=math.min(rows[at].width,rows[stop].width)
  while stop<#rows do
   local next=rows[stop+1]
   if V3.Dot(heading,(next.p-a).normalized)<.9995 or
      math.abs(next.width-width)>.15 or (next.p-a).magnitude>4.3 then break end
   stop=stop+1
   width=math.min(width,next.width)
  end
  local b=rows[stop].p
  local body=U.GameObject("连续星光跑面 · 支撑")
  body.transform:SetParent(parent,true)
  body.transform.position=(a+b)*.5
  body.transform.rotation=U.Quaternion.LookRotation((b-a).normalized,V3.up)
  local box=body:AddComponent(typeof(U.BoxCollider))
  box.size=V3(width,.16,(b-a).magnitude+.28)
  box.center=V3(0,-.08,0)
  at=stop
 end
end

local function dressDeck(surface,rows,create,key,tileLength)
 local at,index=1,0
 local joints,material={}
 while at<#rows do
  local stop=at+1
  local a=rows[at].p
  local tangent=(rows[stop].p-a).normalized
  local width=rows[at].width
  while stop<#rows do
   local next=rows[stop+1]
   if (next.p-a).magnitude>tileLength or V3.Dot((next.p-a).normalized,tangent)<.9997
      or math.abs(next.width-width)>.13 then break end
   stop=stop+1
  end
  local b=rows[stop].p
  local f=(b-a).normalized
  local before=at>1 and (a-rows[at-1].p).normalized or f
  local after=stop<#rows and (rows[stop+1].p-b).normalized or f
  local span=math.min(rows[at].width,rows[stop].width)
  local bend=math.min(V3.Dot(trackRight(before),trackRight(f)),V3.Dot(trackRight(f),trackRight(after)))
  local overlap=.09+span*.5*math.sqrt(math.max(0,1-bend*bend))
  overlap=math.min(.50,overlap)
  local q=U.Quaternion.LookRotation(f,V3.up)
  local thick=key=="bridge"and .10 or .058
  index=index+1
  -- Keep the original painted mesh just beneath the continuous collision surface.
  local anchor=(a+b)*.5-q*V3(0,thick+.012+index%2*.009,0)
  local obj=create(key,surface.name.." · 原星光铺装 "..index,anchor,span,thick,(b-a).magnitude+overlap,0,surface.transform)
  obj.transform:SetParent(surface.transform,true)
  obj.transform.rotation=q
  if at>1 then
   local turn=V3.Dot(trackRight(before),trackRight(f))
   local width=rows[at].width
   joints[#joints+1]={row=at,radius=clamp(.24+.5*width*math.sqrt(math.max(0,1-turn*turn)),.24,1.75)}
  end
  if not material then
   local renderer=obj:GetComponentInChildren(typeof(U.MeshRenderer))
   material=renderer and renderer.sharedMaterial
  end
  at=stop
 end
 return material,joints
end

local function dressJoints(deck,root,rows,material,joints,key)
 if not material or #joints==0 then return end
 -- Reuse the blue section of each original model's albedo. Only the splice
 -- underneath a join is added, leaving the painted panels and gold inlay above it.
 local u,v,scale=.37,.513,.040
 if key=="bridge"then u,v,scale=.434,.487,.048 end
 local distances,edges={0},{}
 for i,r in ipairs(rows)do
  if i>1 then distances[i]=distances[i-1]+(r.p-rows[i-1].p).magnitude end
  edges[i]=edgeOffset(rows,i)
 end
 local intervals={}
 for _,j in ipairs(joints)do
  local a,b=distances[j.row]-j.radius,distances[j.row]+j.radius
  local prev=intervals[#intervals]
  if prev and a<=prev.last then prev.first=math.max(0,math.min(prev.first,a));prev.last=math.max(prev.last,b)
  else intervals[#intervals+1]={first=math.max(0,a),last=b}end
 end
 local vertices,uvs,indices={},{},{}
 local row=1
 local function slice(distance,segmentStart,join)
  while row<#rows-1 and distances[row+1]<distance do row=row+1 end
  local w=clamp((distance-distances[row])/math.max(.001,distances[row+1]-distances[row]),0,1)
  local mid=V3.Lerp(rows[row].p,rows[row+1].p,w)-V3.up*.046
  local edge=V3.Lerp(edges[row],edges[row+1],w)
  local at=#vertices
  local step=(distance-segmentStart)%2.1
  vertices[at+1]=mid-edge;vertices[at+2]=mid+edge
  uvs[at+1]=U.Vector2(u-scale,v+step*.011)
  uvs[at+2]=U.Vector2(u+scale,v+step*.011)
  if join then
   for _,i in ipairs({at-2,at,at-1,at-1,at,at+1})do indices[#indices+1]=i end
  end
 end
 for _,r in ipairs(intervals)do
  local b=math.min(r.last,distances[#distances])
  slice(r.first,r.first,false)
  for _,d in ipairs(distances)do if d>r.first+.001 and d<b-.001 then slice(d,r.first,true)end end
  slice(b,r.first,true)
 end
 local mesh=U.Mesh();mesh.name="弯道 · 原蓝金星光接缝"
 local p=CS.System.Array.CreateInstance(typeof(V3),#vertices)
 local uv=CS.System.Array.CreateInstance(typeof(U.Vector2),#uvs)
 local tri=CS.System.Array.CreateInstance(typeof(CS.System.Int32),#indices)
 for i,vv in ipairs(vertices)do p[i-1]=vv;uv[i-1]=uvs[i]end
 for i,j in ipairs(indices)do tri[i-1]=j end
 mesh.vertices=p;mesh.uv=uv;mesh.triangles=tri;mesh:RecalculateNormals();mesh:RecalculateTangents();mesh:RecalculateBounds()
 local go=U.GameObject("弯道 · 原蓝金星光接缝")
 go.transform:SetParent(root.transform,true)
 go:AddComponent(typeof(U.MeshFilter)).sharedMesh=mesh
 local renderer=go:AddComponent(typeof(U.MeshRenderer))
 renderer.sharedMaterial=material;renderer.receiveShadows=false;renderer.sortingOrder=-1
 renderer.shadowCastingMode=U.Rendering.ShadowCastingMode.Off
 deck.meshes[#deck.meshes+1]=mesh
end

function ContinuousDeck(deck,parent,name,rows,create,key,tileLength)
 if #rows<2 then return nil end
 local o=U.GameObject(name)
 o.transform:SetParent(parent,true)
 deck.meshes=deck.meshes or {}
 for i,r in ipairs(rows)do r.deckRight=edgeOffset(rows,i)/math.max(.2,r.width*.5)end
 local material,joints=dressDeck(o,rows,create,key,tileLength or 4.6)
 dressJoints(deck,o,rows,material,joints,key)
 if U.Application.isMobilePlatform then
  mobileDeckSupport(rows,o.transform)
  return o
 end
 local count=#rows
 local vertices=CS.System.Array.CreateInstance(typeof(V3),count*2)
 local tri=CS.System.Array.CreateInstance(typeof(CS.System.Int32),(count-1)*6)
 for i,r in ipairs(rows)do
  local edge=edgeOffset(rows,i)
  local a=(i-1)*2
  vertices[a]=r.p-edge
  vertices[a+1]=r.p+edge
  if i<count then
   local j=(i-1)*6
   tri[j]=a;tri[j+1]=a+2;tri[j+2]=a+1
   tri[j+3]=a+1;tri[j+4]=a+2;tri[j+5]=a+3
  end
 end
 local mesh=U.Mesh()
 mesh.name=name
 mesh.vertices=vertices
 mesh.triangles=tri
 mesh:RecalculateBounds()
 o:AddComponent(typeof(U.MeshCollider)).sharedMesh=mesh
 deck.meshes[#deck.meshes+1]=mesh
 return o
end

function DisposeContinuousDeck(deck)
 for _,m in ipairs(deck.meshes or {})do U.Object.Destroy(m) end
 deck.meshes={}
end

function CampusGateway(name,at,tangent,width)
 local height,depth=4.35,.53
 local frame=Model("gate",name,at,width,height,depth,U.Mathf.Atan2(tangent.x,tangent.z)*U.Mathf.Rad2Deg,false)
 if not U.Application.isMobilePlatform then return frame end
 local function piece(center,size)
  local support=U.GameObject("校园通行门框 · 星门实体框")
  support.transform:SetParent(frame.transform,false)
  local c=support:AddComponent(typeof(U.BoxCollider))
  c.center=center
  c.size=size
 end
 for _,side in ipairs({-1,1})do
  piece(V3(side*width*.365,height*.260,0),V3(width*.135,height*.52,depth*.67))
  piece(V3(side*width*.306,height*.638,0),V3(width*.105,height*.25,depth*.52))
 end
 piece(V3(0,height*.875,0),V3(width*.27,height*.14,depth*.51))
 return frame
end

function Surface(name,a,b,width,key,unique,overlap)
 local delta=b-a;local mid=(a+b)*.5
 local length=delta.magnitude+(overlap or .04)
 local visual=Model(key or "bridge",name,mid-V3(0,.12,0),width,.12,length,0,unique)
 visual.transform.rotation=U.Quaternion.LookRotation(delta.normalized,V3.up)
 local solid=U.GameObject(name.." · 实体桥面");solid.transform:SetParent(s.root.transform,true)
 solid.transform.position=mid;solid.transform.rotation=visual.transform.rotation
 local collider=solid:AddComponent(typeof(U.BoxCollider));collider.size=V3(width,.16,length)
 collider.center=V3(0,-.08,0)
 return {visual=visual,solid=solid,collider=collider,from=a,to=b,mid=mid,width=width}
end
function JoinDeck(name,rows,key)
 s.deck=s.deck or {}
 return ContinuousDeck(s.deck,s.root.transform,name,rows,function(...)
  return Model(...).object
 end,key or "track")
end
function Flat(name,p,width,depth,key)
 return Surface(name,p-V3(0,0,depth*.5),p+V3(0,0,depth*.5),width,key or "bridge",false)
end
function Disc(name,p,diameter)
 local count=24
 local vertices=CS.System.Array.CreateInstance(typeof(V3),count*2+2)
 local triangles=CS.System.Array.CreateInstance(typeof(CS.System.Int32),count*12)
 vertices[0]=V3.zero;vertices[count+1]=V3(0,-.18,0)
 for i=0,count-1 do
  local angle=i/count*math.pi*2;local v=V3(math.cos(angle)*diameter*.485,0,math.sin(angle)*diameter*.485)
  vertices[i+1]=v;vertices[count+2+i]=v-V3(0,.18,0)
 end
 local at=0
 local function tri(a,b,c)triangles[at]=a;triangles[at+1]=b;triangles[at+2]=c;at=at+3 end
 for i=0,count-1 do
  local a=1+i;local b=1+(i+1)%count;local c=count+1+a;local d=count+1+b
  tri(0,b,a);tri(count+1,c,d);tri(a,b,d);tri(a,d,c)
 end
 local mesh=U.Mesh();mesh.name=name;mesh.vertices=vertices;mesh.triangles=triangles;mesh:RecalculateBounds()
 s.meshes[#s.meshes+1]=mesh
 local solid=U.GameObject(name.." · 圆盘碰撞");solid.transform:SetParent(s.root.transform,true);solid.transform.position=p
 local c=solid:AddComponent(typeof(U.MeshCollider));c.sharedMesh=mesh;c.convex=true
 local visual=Model("platform",name,p-V3(0,.18,0),diameter,.18,diameter,0,false)
 return {solid=solid,collider=c,visual=visual,p=p}
end
function BridgeState(part,alpha,warning,state)
 local enabled=alpha>0
 if part.edgeRenderer then part.edgeRenderer.enabled=enabled and (not warning or alpha>.53) end
 for i=0,part.visual.renderers.Length-1 do part.visual.renderers[i].enabled=enabled end
 if enabled then for _,m in ipairs(part.visual.materials)do
  if m:HasProperty("_BaseColor")then m:SetColor("_BaseColor",warning and U.Color(1,.88,.52,alpha*.78)or U.Color(.89,.97,1,alpha*.78))end
  if m:HasProperty("_EmissionColor")then m:SetColor("_EmissionColor",warning and U.Color(1,.73,.28,1)or U.Color.white)end
 end end
 part.state=state;part.visible=enabled
end
function RoofWash(name,points,faces)
 local vertices=CS.System.Array.CreateInstance(typeof(V3),#points)
 local uv=CS.System.Array.CreateInstance(typeof(U.Vector2),#points)
 local indices=CS.System.Array.CreateInstance(typeof(CS.System.Int32),#faces)
 for i,p in ipairs(points)do vertices[i-1]=V3(p[1],p[2],p[3]);uv[i-1]=U.Vector2(p[1]/9,p[3]/9)end
 for i,v in ipairs(faces)do indices[i-1]=v end
 local mesh=U.Mesh();mesh.name=name;mesh.vertices=vertices;mesh.uv=uv;mesh.triangles=indices;mesh:RecalculateNormals();mesh:RecalculateBounds();s.meshes[#s.meshes+1]=mesh
 if not s.washMaterial then
  local rs=s.templates.track:GetComponentsInChildren(typeof(U.Renderer),true)
  s.washMaterial=U.Material(rs[0].sharedMaterial)
  local tex=U.Texture2D(2,2,U.TextureFormat.RGBA32,false)
  local ok,loaded=pcall(function()return U.ImageConversion.LoadImage(tex,CS.System.Convert.FromBase64String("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"),false)end)
  if ok and loaded then
   s.roofTexture=tex;tex.wrapMode=U.TextureWrapMode.Repeat;tex.filterMode=U.FilterMode.Bilinear
   for _,name in ipairs({"_BaseTex","_MainTex","_BaseMap","_EmissionTex"})do
    if s.washMaterial:HasProperty(name)then s.washMaterial:SetTexture(name,tex)end
   end
  else U.Object.Destroy(tex)end
  if s.washMaterial:HasProperty("_BaseColor")then s.washMaterial:SetColor("_BaseColor",U.Color(.68,.84,.91,.70))end
  if s.washMaterial:HasProperty("_Alpha")then s.washMaterial:SetFloat("_Alpha",.70)end
  if s.washMaterial:HasProperty("_EmissionColor")then s.washMaterial:SetColor("_EmissionColor",U.Color(.33,.50,.59,1))end
  if s.washMaterial:HasProperty("_EmissionPower")then s.washMaterial:SetFloat("_EmissionPower",.12)end
  if s.washMaterial:HasProperty("_EmissionTexSpeed")then s.washMaterial:SetVector("_EmissionTexSpeed",U.Vector4(.014,.006,0,0))end
  s.materials[#s.materials+1]=s.washMaterial
 end
 local o=U.GameObject(name.." · 全覆盖星光屋顶");o.transform:SetParent(s.root.transform,true)
 o:AddComponent(typeof(U.MeshFilter)).sharedMesh=mesh
 local r=o:AddComponent(typeof(U.MeshRenderer));r.sharedMaterial=s.washMaterial;r.shadowCastingMode=U.Rendering.ShadowCastingMode.Off;r.receiveShadows=false
 s.washPatches=(s.washPatches or 0)+1
end
function Pulse(p,scale)
 if not s.energy.core or #s.effects>=8 then return end
 local h,why=Effect.create(self,s.energy.core,p,{scale=scale or .28,parent=s.root.transform})
 if h then s.effects[#s.effects+1]={handle=h,untilTime=s.time+1.8}else s.effectError=tostring(why)end
end
function Aura(p,forward)
 if not s.energy.vein then return end
 local right=V3(forward.z,0,-forward.x)
 local list={{ref=s.energy.vein,at=p+forward*2.2+right*2.4,scale=.28},
  {ref=s.energy.vein,at=p+forward*2.2-right*2.4,scale=.28},
  {ref=s.energy.ring,at=p-forward*1.15-V3(0,.038,0),scale=.23}}
 for i,q in ipairs(list)do
  local effect=s.aura[i]
  if not effect and q.ref and s.time>=(s.auraRetry or 0)then
   local h,why=Effect.create(self,q.ref,q.at,{scale=q.scale,parent=s.root.transform})
   if h then effect={handle=h,played=s.time};s.aura[i]=effect else s.effectError=tostring(why);s.auraRetry=s.time+.8 end
  end
  if effect then
   local go=effect.handle:GetGameObject()
   if go then go.transform.position=q.at;go.transform.rotation=U.Quaternion.LookRotation(forward,V3.up)end
   if not effect.handle:IsLooping()and s.time-effect.played>2.4 then effect.handle:Play();effect.played=s.time end
  end
 end
end
function Tick(dt)
 s.time=s.time+dt
 if s.routeInk then TickRouteInk(s.routeInk,s.time)end
 local q=s.parachute
 if q and q.dissolving then
  local k=clamp((s.time-q.dissolveAt)/.8,0,1)
  q.wing.transform.localScale=q.wing.transform.localScale*(1-dt*1.4)
  for _,m in ipairs(q.materials)do
   if m:HasProperty("_Alpha")then m:SetFloat("_Alpha",1-k)end
   if m:HasProperty("_BaseColor")then local c=m:GetColor("_BaseColor");m:SetColor("_BaseColor",U.Color(c.r,c.g,c.b,1-k))end
  end
  for _,l in ipairs(q.straps)do l.startWidth=.022*(1-k);l.endWidth=.016*(1-k)end
  if k>=1 then HideParachute()end
 end
 for i=#s.effects,1,-1 do if s.time>s.effects[i].untilTime then s.effects[i].handle:Release();table.remove(s.effects,i)end end
end
function SetUIVisible(enabled)if s.ui then s.ui.root:SetActive(enabled==true)end end
function SetActive(enabled)if s.root then s.root:SetActive(enabled==true)end;if s.ui then s.ui.root:SetActive(enabled==true)end end
local function font()
 local all=U.Resources.FindObjectsOfTypeAll(typeof(U.Font))
 for i=0,all.Length-1 do if all[i].name=="NotoSansSC-Medium"then return all[i]end end
 return all.Length>0 and all[0]or nil
end
local function rect(t,ax,ay,x,y,w,h)
 t.anchorMin=U.Vector2(ax,ay);t.anchorMax=t.anchorMin;t.pivot=U.Vector2(0,1)
 t.anchoredPosition=U.Vector2(x,y);t.sizeDelta=U.Vector2(w,h)
end
function CreateUI(callbacks)
 local f=font();if not f then return nil,"stage2-font-unavailable"end
 local root=U.GameObject("丽娃星图 · 第二段清新界面")
 local canvas=root:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.ScreenSpaceOverlay;canvas.sortingOrder=63
 local sc=root:AddComponent(typeof(U.UI.CanvasScaler));sc.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize
 sc.referenceResolution=U.Vector2(1920,1080);sc.matchWidthOrHeight=.5
 root:AddComponent(typeof(U.UI.GraphicRaycaster))
 local function panel(name,parent,ax,ay,x,y,w,h,col)
  local o=U.GameObject(name);local im=o:AddComponent(typeof(U.UI.Image));im.color=col or U.Color(.965,.983,.972,.95)
  im.raycastTarget=false;o.transform:SetParent(parent.transform,false)
  rect(o:GetComponent(typeof(U.RectTransform)),ax,ay,x,y,w,h);return o
 end
 local function text(name,parent,x,y,w,h,size,col)
  local o=U.GameObject(name);local t=o:AddComponent(typeof(U.UI.Text));o.transform:SetParent(parent.transform,false)
  rect(o:GetComponent(typeof(U.RectTransform)),0,1,x,y,w,h);t.font=f;t.fontSize=size
  t.color=col or U.Color(.06,.22,.27,1);t.raycastTarget=false;t.verticalOverflow=U.VerticalWrapMode.Overflow;return t
 end
 local h={root=root}
 local card=panel("第二段当前目标",root,0,1,22,-100,460,150);h.card=card
 panel("细蓝边",card,0,1,0,0,5,150,U.Color(.15,.61,.82,.9))
 h.title=text("区域",card,20,-12,420,32,22)
 h.goal=text("当前操作",card,20,-48,420,52,18)
 h.controls=text("一致按键",card,20,-113,420,30,15)
 local score=panel("本段星光与正式碎片",root,1,1,-292,-25,268,108);h.scorePanel=score
 h.score=text("星光积分",score,15,-13,240,30,22,U.Color(.56,.35,.06,1))
 h.fragments=text("正式碎片",score,15,-50,240,30,19)
 local note=panel("及时反馈",root,.5,0,-370,147,740,48)
 h.note=note;h.notice=text("反馈",note,15,-10,710,31,18)
 local launch=panel("主动启动",root,.5,0,-200,82,400,53,U.Color(.88,.96,1,.97))
 launch:GetComponent(typeof(U.UI.Image)).raycastTarget=true
 local lb=launch:AddComponent(typeof(U.UI.Button));lb.onClick:AddListener(callbacks.start)
 h.launch=launch;h.launchText=text("主动启动文字",launch,10,-11,380,35,21);h.launchText.alignment=U.TextAnchor.MiddleCenter
 local controls=panel("跑道操作",root,.5,0,-167.5,80,335,54)
 local function button(x,name,caption,fn)
  local b=panel(name,controls,0,1,x,0,105,50);b:GetComponent(typeof(U.UI.Image)).raycastTarget=true
  b:AddComponent(typeof(U.UI.Button)).onClick:AddListener(fn)
  local t=text(name.."文",b,5,-10,95,30,20);t.text=caption;t.alignment=U.TextAnchor.MiddleCenter
 end
 button(0,"左移","←",callbacks.left);button(115,"右移","→",callbacks.right);button(230,"单次跳跃","跳跃",callbacks.jump)
 h.touch=controls
 local flight=panel("重要星图片段操作提示",root,.5,1,-390,-76,780,210,U.Color(.93,.975,1,.98))
 panel("提示金色细边",flight,0,1,0,0,6,210,U.Color(.92,.66,.16,1))
 h.flight=flight;h.flightTitle=text("飞跃准备",flight,20,-12,740,35,26)
 local function key(x,label)
  local q=panel("按键 "..label,flight,0,1,x,-62,66,66,U.Color(.96,.99,1,1))
  local t=text("键帽文字",q,0,-10,66,46,33);t.text=label;t.alignment=U.TextAnchor.MiddleCenter;return q:GetComponent(typeof(U.UI.Image))
 end
 h.keyW=key(20,"W");text("加号",flight,93,-75,30,40,28).text="+";h.keyD=key(130,"D")
 h.flightGoal=text("关键操作",flight,214,-61,544,78,24,U.Color(.06,.26,.37,1))
 h.flightGoal.text="同时按住 W + D，向右前方飞跃，收集星图碎片！"
 h.flightDetail=text("输入真实说明",flight,20,-150,740,47,18)
 h.flightDetail.text="飞跃自动向前，D 负责右移，W 可同时按住。\n到达星台后松开方向，再按 W + D 即可起跳；也可按 E。"
 flight:SetActive(false)
 local result=panel("第二段半互动结算",root,1,0,-500,310,476,228)
 panel("完成细金边",result,0,1,0,0,5,228,U.Color(.88,.64,.16,.95))
 text("完成标题",result,20,-15,430,36,28).text="第二段完成！"
 text("固定路线",result,20,-58,430,48,17).text="群贤堂楼顶 → 河东食堂楼顶\n→ 丽虹桥桥面"
 h.resultScore=text("分数碎片",result,20,-114,430,42,19,U.Color(.55,.35,.06,1))
 text("下一站",result,20,-169,430,44,17).text="降落地点：丽虹桥\n桥面自由活动，第三段从这里衔接。"
 h.result=result;h.launch:SetActive(false);h.touch:SetActive(false);h.note:SetActive(false);result:SetActive(false)
 s.ui=h;root:SetActive(false);return h
end
function UpdateUI(v)
 local h=s.ui;if not h then return end
 h.root:SetActive(v.active==true);if not v.active then return end
 h.card:SetActive(not v.offer);h.scorePanel:SetActive(not v.offer)
 h.title.text=v.title or "第二段 · 屋顶跑酷";h.goal.text=v.goal or "";h.controls.text=v.controls or ""
 h.score.text=string.format("本段 %d · 总计 %d",v.score or 0,v.total or 0)
 h.fragments.text="星图碎片："..tostring(v.fragments or 1).." 块"
 h.note:SetActive(v.notice~=nil and v.notice~="");h.notice.text=v.notice or ""
 h.launch:SetActive(v.canStart==true);h.launchText.text=v.startCaption or "E · 主动启动高速跑酷"
 h.touch:SetActive(v.runner==true);h.result:SetActive(v.complete==true)
 h.flight:SetActive(false)
 h.flightTitle.text=v.flightApproach and "前方重要星图碎片 · 提前准备"or v.flightAir and "向右微调，触碰金蓝星图核心"or "看清操作后出发 · W + D"
 h.keyW.color=(v.forward or 0)>.5 and U.Color(.69,.91,1,1)or U.Color(.96,.99,1,1)
 h.keyD.color=(v.side or 0)>.5 and U.Color(1,.88,.56,1)or U.Color(.96,.99,1,1)
 h.resultScore.text=string.format("本段星光：%d   星图碎片：%d 块\n第二段已完成 · 探索不中断",v.score or 0,v.fragments or 1)
end
-- Generated paid topology wing; only suspension lines are authored geometry.
function CreateParachute(owner)
 if s.parachute then return true end
 local art=U.GameObject.Find("丽娃星图 · 第三段星光场景");local template=art and art.transform:Find("轻纱星图伞翼")
 if not template then error("parachute-template-not-attached")end
 local root=U.GameObject("丽虹桥 · 星图滑翔翼伞");root.transform:SetParent(s.root.transform,true)
 local wing=U.Object.Instantiate(template.gameObject,root.transform);wing.name="浅青轻纱 · 金星刺绣";wing:SetActive(true);clean(wing)
 wing.transform.localPosition=V3.zero;wing.transform.localRotation=U.Quaternion.Euler(0,90,0);wing.transform.localScale=V3.one
 local rs=wing:GetComponentsInChildren(typeof(U.Renderer),true);local box=nil
 for i=0,rs.Length-1 do if not box then box=rs[i].bounds else box:Encapsulate(rs[i].bounds)end end
 if not box or box.size.x<.001 then error("parachute-empty-bounds")end
 -- Preserve the authored proportions and suspend the lowest native attachment above the shoulders.
 local scale=5.45/box.size.x
 wing.transform.localScale=V3(scale,scale*.59,scale)
 wing.transform.localPosition=V3(-box.center.x*scale,2.88-box.min.y*scale*.59,-box.center.z*scale)
 local renderers,mats=materials(wing,"parachute",true)
 for _,m in ipairs(mats)do
  if m:HasProperty("_EmissionPower")then m:SetFloat("_EmissionPower",.16)end
  if m:HasProperty("_Metallic")then m:SetFloat("_Metallic",.08)end
 end
 local straps={}
 local material=U.Material(mats[1]);s.materials[#s.materials+1]=material
 if material:HasProperty("_BaseColor")then material:SetColor("_BaseColor",U.Color(.94,.80,.34,1))end
 if material:HasProperty("_EmissionPower")then material:SetFloat("_EmissionPower",.22)end
 for i=1,4 do
  local o=U.GameObject("翼伞 · 真实悬挂连线 "..i);o.transform:SetParent(s.root.transform,true)
  local line=o:AddComponent(typeof(U.LineRenderer));line.positionCount=3;line.useWorldSpace=true
  line.startWidth=.014;line.endWidth=.010;line.sharedMaterial=material;line.shadowCastingMode=U.Rendering.ShadowCastingMode.Off
  straps[i]=line
 end
 s.parachute={root=root,wing=wing,scale=scale,position=wing.transform.localPosition,baseHeight=box.size.y*scale*.59,
  anchors={V3(0.081055,0.111328,-0.463867),V3(-0.083008,0.109375,-0.461914),V3(0.073242,0.089844,0.436523),V3(-0.073242,0.089844,0.436523)},renderers=renderers,materials=mats,straps=straps,visible=false,open=0,dissolving=false}
 root:SetActive(false);for _,l in ipairs(straps)do l.gameObject:SetActive(false)end
 return true
end
function UpdateParachute(p,heading,open,side,actions)
 local q=s.parachute;if not q then return end
 q.visible=true;q.open=open;q.dissolving=false;q.root:SetActive(true)
 q.root.transform.position=p;q.root.transform.rotation=U.Quaternion.Euler(0,heading,0)
 local k=open*open*(3-2*open)
 q.wing.transform.localPosition=q.position-V3(0,1.35*(1-k),0)
 q.wing.transform.localScale=V3(q.scale*(.17+.83*k),q.scale*.59*(.24+.76*k)*(1+.012*math.sin(s.time*2.5)),q.scale*(.17+.83*k))
 q.wing.transform.localRotation=U.Quaternion.Euler(0,0,-side*2+1.2*math.sin(s.time*1.7))*U.Quaternion.Euler(0,90,0)
 for i,line in ipairs(q.straps)do
  line.gameObject:SetActive(true)
  local left=i<=2;local anchor=actions.GetParachuteAnchor(left and "left"or "right")
  local endPoint=q.anchors[i]
  local finish=q.wing.transform:TransformPoint(endPoint)
  line:SetPosition(0,anchor);line:SetPosition(1,V3.Lerp(anchor,finish,.5)+V3(0,-.018*(1-k),0));line:SetPosition(2,finish)
 end
end
function DissolveParachute()
 local q=s.parachute;if not q then return end
 q.dissolving=true;q.dissolveAt=s.time
 Pulse(q.root.transform.position+V3(0,2.4,0),.72)
end
function HideParachute()
 local q=s.parachute;if not q then return end;q.visible=false;q.dissolving=false;q.root:SetActive(false)
 for _,l in ipairs(q.straps)do l.gameObject:SetActive(false)end
end
function GetParachuteState()
 local q=s.parachute
 return q and {created=true,visible=q.visible,open=q.open,dissolving=q.dissolving,source="paid-tripo-topology",
  height=q.baseHeight,width=5.45,ropes=#q.straps}or {created=false}
end

function GetState()
 return {ready=s.ready,objects=#s.objects,materials=#s.materials,effects=#s.effects,aura=#s.aura,
  washPatches=s.washPatches or 0,roofInk=RouteInkState(s.routeInk),flightHint=s.ui and s.ui.flight.activeSelf or false,effectError=s.effectError,meshes=#s.meshes,ui=s.ui~=nil}
end
function OnDestroy()
 if s.deck then DisposeContinuousDeck(s.deck)end
 if not s.ready then return end;s.ready=false
 for _,e in ipairs(s.effects)do e.handle:Release()end;for _,e in ipairs(s.aura)do e.handle:Release()end
 if s.roofTexture then U.Object.Destroy(s.roofTexture)end
 if s.warningTexture then U.Object.Destroy(s.warningTexture);s.warningTexture=nil;s.warningMaterial=nil end
 DisposeRouteInk(s.routeInk);s.routeInk=nil
 for _,m in ipairs(s.materials)do U.Object.Destroy(m)end;for _,m in ipairs(s.meshes)do U.Object.Destroy(m)end
 if s.ui then U.Object.Destroy(s.ui.root)end;if s.root then U.Object.Destroy(s.root)end
 s.effects={};s.aura={};s.materials={};s.meshes={};s.root=nil;s.ui=nil
end
