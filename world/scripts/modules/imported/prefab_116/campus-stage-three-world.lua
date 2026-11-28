---@id 32a2c2f5-0aa8-422a-9611-3e3a8799d099
---@sourceScriptId f06306c6-2d8e-406d-bde3-85874090d2e4
---@referenceName campus-stage-three-world.lua
---@displayName 丽娃河战斗星光美术与实际水面
local U=CS.UnityEngine
local V=U.Vector3
local Effect=require("official.effect.playback")
local function fresh()return {ready=false,models={},objects={},materials={},materialCache={},meshes={},effects={},previews={},previewTextures={},time=0,removed=0,created=0}end
local s=fresh()
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function count(t)local n=0;for _ in pairs(t)do n=n+1 end;return n end
-- Exact source-GLB contract, generated from the two archived skinned resources.
-- The local axes are joint-rest-relative, not Unity Euler axes.
local RIG={
 boss={
  root={q={0,0,0,1},p={1,0,0},y={0,1,0},r={0,0,1}},
  body={q={0.214523494,5.8216969e-08,1.27865922e-08,0.976718843},p={1.00000003,4.10216267e-15,1.1920927e-07},y={4.99556264e-08,0.907959369,-0.419058278},r={-1.08237172e-07,0.419058278,0.907959369}},
  spine={q={0.0156192305,6.77026577e-08,2.91954927e-09,0.999878049},p={1.0000001,4.35981649e-15,2.54631123e-07},y={1.13874495e-07,0.894427284,-0.447213636},r={-2.27749002e-07,0.447213636,0.894427284}},
  chest={q={0.0277456939,-6.58511397e-08,5.23712362e-09,0.999615014},p={1.0000001,1.15820123e-14,1.22878106e-07},y={6.09646031e-08,0.868243229,-0.496138988},r={-1.06688079e-07,0.496138988,0.868243229}},
  head={q={0.402354091,8.69920029e-08,8.76733921e-08,0.91548413},p={1.00000011,-2.03887125e-14,3.12924032e-07},y={3.0514251e-07,0.221621114,-0.975132964},r={-6.93505453e-08,0.975132964,0.221621114}},
  jaw={q={2.03706811e-08,0.985535204,0.169470713,4.26860709e-07},p={-1.00000007,-2.15899766e-14,5.53327602e-07},y={5.49537654e-07,-0.116841108,0.99315069},r={6.46513842e-08,0.99315069,0.116841108}},
  arm_R={q={-0.067188412,-0.244391963,-0.93471086,0.249146461},p={-0.866823638,0.498600524,0.0038247986},y={-0.498615194,-0.866798134,-0.0066493126},r={-2.2453435e-08,-0.00767088276,0.999970744}},
  forearm_R={q={0.285131454,-0.0387328863,-0.132524103,0.94849205},p={-0.970142641,0.203352949,-0.132178458},y={-0.242535702,-0.813411673,0.528713716},r={-7.11751096e-09,0.544985632,0.838445569}},
  arm_L={q={-0.0671884865,0.244391933,0.93471086,0.249146625},p={-0.866823592,-0.498600759,-0.00382465844},y={0.498615428,-0.866798089,-0.00664935286},r={1.65760253e-07,-0.00767084777,0.999970821}},
  forearm_L={q={0.285131544,0.0387329087,0.132524163,0.948491991},p={-0.970142651,-0.203352915,0.132178687},y={0.242535798,-0.813411598,0.52871385},r={1.73697725e-07,0.544985817,0.838445487}},
  tail_a={q={3.90824333e-08,0.4478634,-0.894101977,3.38127677e-08},p={-0.999999999,4.83518587e-14,3.17865245e-08},y={-3.10905974e-08,-0.208107746,-0.978105906},r={6.61497466e-09,-0.978105906,0.208107746}},
  tail_b={q={-6.18517149e-08,-0.992915809,0.118820295,5.48422065e-07},p={1.00000007,4.27125609e-14,1.07288336e-06},y={-1.07244572e-06,0.0285595115,0.999592159},r={-3.06409799e-08,-0.999592159,0.0285595115}},
  tail_c={q={0.250981241,-4.54764603e-07,1.51362116e-07,0.967991948},p={1.00000006,-3.73688402e-14,1.33279191e-07},y={-1.14591213e-07,0.510658967,0.859783426},r={-6.80602419e-08,-0.859783426,0.510658967}},
  thigh_R={q={-0.0124303801,-0.317696989,-0.940995097,0.115941316},p={-0.972806262,0.226098685,-0.0502744667},y={-0.231620676,-0.949614094,0.211151831},r={-1.90596983e-07,0.217054412,0.976159589}},
  shin_R={q={0.261714697,-0.0416106582,-0.0790211931,0.961004496},p={-0.998493999,0.040121044,-0.0374197045},y={-0.0548628513,-0.730199733,0.681027618},r={-3.1919759e-07,0.682054874,0.731301134}},
  thigh_L={q={-0.0124305636,0.317697018,0.940995097,0.115941249},p={-0.972806315,-0.226098535,0.0502742759},y={0.231620488,-0.949614124,0.211151941},r={1.80392063e-08,0.217054474,0.976159583}},
  shin_L={q={0.261714518,0.0416106582,0.0790212527,0.961004496},p={-0.99849394,-0.0401209162,0.0374193827},y={0.0548625384,-0.730199859,0.681027395},r={1.84929695e-07,0.682054634,0.731301253}}
 },
 river_spirit={
  root={q={0,0,0,1},p={1,0,0},y={0,1,0},r={0,0,1}},
  body={q={0.226530552,0.147251561,0.147251561,0.951481938},p={0.91326791,-0.21350044,0.34692836},y={0.34692836,0.85400182,-0.3877134},r={-0.21350044,0.47444552,0.85400182}},
  spine={q={-0.0457381494,0.0293720327,0.00664106524,0.998499513},p={0.88879347,-0.25870684,0.37830776},y={0.37830773,0.88008225,-0.28694674},r={-0.25870687,0.39815316,0.88008225}},
  head={q={-0.104982562,-0.245851845,-0.198986888,0.942836046},p={0.98587221,0.10898343,-0.12719722},y={-0.12719719,0.98119563,-0.14517695},r={0.10898346,0.15930499,0.98119563}},
  cheek_L={q={-0.699430227,0.497289956,0.503768742,0.0985760093},p={0.0349879,-0.88288063,-0.46829221},y={-0.46829191,-0.42843628,0.77275163},r={-0.88288087,0.1922605,-0.42843595}},
  cheek_R={q={-0.802486956,-0.380871594,-0.237199664,0.393303812},p={0.54866093,0.80026138,0.24197578},y={0.2419754,-0.42904311,0.87026978},r={0.8002615,-0.41893095,-0.42904288}},
  arm_L={q={0.855808735,-0.238262609,0.0886348188,0.450517803},p={0.99736905,-0.03338847,-0.06434794},y={-0.0643478,-0.81654668,-0.57368219},r={-0.03338872,0.57631338,-0.81654668}},
  forearm_L={q={0.144780651,0.395817935,-0.211300552,0.881883681},p={0.65326577,0.45134103,0.60789424},y={0.60789418,-0.79129058,-0.06575906},r={0.45134112,0.41249344,-0.79129052}},
  arm_R={q={0.847877026,0.116106741,0.328639895,0.399524182},p={0.72970164,0.39591113,0.5574857},y={0.55748558,-0.81655943,-0.14980328},r={0.39591131,0.42010182,-0.81655931}},
  forearm_R={q={-0.143544704,-0.396719366,0.212141246,0.881478727},p={0.983446,-0.08075218,-0.16221343},y={-0.1622135,-0.7912904,-0.58953071},r={-0.08075203,0.60608482,-0.7912904}},
  dorsal_a={q={-0.448744357,0.0151010379,-0.121584892,0.885221779},p={0.95247287,-0.26953638,0.14193645},y={0.14193648,0.80494839,0.57611853},r={-0.26953635,-0.52859122,0.80494839}},
  thigh_L={q={0.919587433,-0.215749487,0.0971242487,0.313652664},p={0.9916507,-0.08082052,-0.1004817},y={-0.10048188,-0.97267497,-0.20930012},r={-0.08082031,0.21764924,-0.97267497}},
  shin_L={q={-0.193174884,0.323671609,-0.244287327,0.893444955},p={0.75953513,0.29429555,0.58008307},y={0.58008289,-0.70994157,-0.3993578},r={0.29429585,0.6398226,-0.70994145}},
  thigh_R={q={0.92890048,-0.0259075575,0.216281593,0.299491137},p={0.95400041,0.20178591,0.22173359},y={0.2217335,-0.97267514,-0.06882901},r={0.201786,0.11482866,-0.97267509}},
  shin_R={q={-0.297066867,0.0350334048,-0.0935096443,0.949620903},p={0.89250368,0.18565804,0.41105765},y={0.41105759,-0.7099418,-0.57185173},r={0.1856581,0.67934811,-0.70994174}},
  tail_a={q={-0.851240396,-0.1616451,-0.312286884,0.389535099},p={0.90873951,0.41602349,0.03341936},y={0.03341922,-0.15234657,0.98776197},r={0.41602349,-0.89650148,-0.15234655}},
  tail_b={q={0.134144142,0.0329947919,-0.0444225594,0.989415646},p={0.86770606,0.49610895,-0.03100637},y={-0.03100631,0.1162757,0.99273258},r={0.49610898,-0.86043894,0.11627561}},
  tail_c={q={0.16437839,0.0463369042,0.040054556,0.984493971},p={0.91030049,0.40234154,-0.09733331},y={-0.09733331,0.43658385,0.89438266},r={0.40234154,-0.80468339,0.43658385}},
  fluke={q={0.321174175,0.083937332,0.0509834066,0.94191426},p={0.96527982,0.21917304,-0.14211786},y={-0.14211798,0.8971343,0.41827276},r={0.21917298,-0.38355285,0.8971343}},
  dorsal_b={q={-0.577611327,-0.0115697067,-0.151522845,0.802042484},p={0.98729217,-0.14727908,0.0596876},y={0.05968761,0.69176924,0.71964747},r={-0.14727907,-0.70693982,0.69176924}}
 }
}
local reflectionModes={{name="none",1,1,1},{name="mirrorX",1,-1,-1},{name="mirrorY",-1,1,-1},{name="mirrorZ",-1,-1,1}}
local function clean(o)
 for _,typ in ipairs({typeof(U.Collider),typeof(U.Animator),typeof(U.Animation)})do
  local list=o:GetComponentsInChildren(typ,true);for i=0,list.Length-1 do list[i].enabled=false end
 end
end
local function cacheBones(model)
 local contract=RIG[model.key];local map={}
 if not contract then return map end
 local ts=model.model:GetComponentsInChildren(typeof(U.Transform),true)
 for i=0,ts.Length-1 do local t=ts[i];if contract[t.name]then map[t.name]={t=t,q=t.localRotation,data=contract[t.name]}end end
 -- A GLTF importer can reflect one coordinate axis. Infer its quaternion
 -- convention from all actual rest joints, including the asymmetric arms/tail.
 local best,bestCost=reflectionModes[1],math.huge
 for _,mode in ipairs(reflectionModes)do
  local cost,n=0,0
  for _,b in pairs(map)do local q,r=b.q,b.data.q
   local dot=math.abs(q.x*r[1]*mode[1]+q.y*r[2]*mode[2]+q.z*r[3]*mode[3]+q.w*r[4])
   cost=cost+1-clamp(dot,0,1);n=n+1
  end
  cost=n>0 and cost/n or math.huge;if cost<bestCost then best,bestCost=mode,cost end
 end
 local function axis(a)return V(a[1]*best[1],a[2]*best[2],a[3]*best[3]).normalized end
 for _,b in pairs(map)do b.pitch=axis(b.data.p);b.yaw=axis(b.data.y);b.roll=axis(b.data.r)end
 model.rig={bones=count(map),reflection=best.name,restFitError=bestCost<math.huge and bestCost or -1,restFitAccepted=bestCost<.0005,nativePoseVerified=false}
 if count(map)==0 then s.rigError="stage3-skinned-joints-not-found:"..model.key
 elseif bestCost>=.0005 then s.rigError="stage3-joint-basis-needs-native-review:"..model.key end
 return map
end
local function pose(model,kind,time,weight)
 if not model.bones then model.bones=cacheBones(model)end
 local cue=kind or "swim"
 if model.key=="river_spirit"and cue=="look"and s.speech and s.time<s.speech.expires then cue="bubble" end
 if model.poseKind~=cue then
  model.poseKind=cue;model.poseStart=time;model.poseFrom={}
  for name,b in pairs(model.bones)do model.poseFrom[name]=b.t.localRotation end
 end
 local age=math.max(0,time-(model.poseStart or time));local phase=time*math.pi*2/2.4
 local rotations={};local function rot(n,x,y,z)rotations[n]={x or 0,y or 0,z or 0}end
 if model.key=="boss"then
  for i,n in ipairs({"tail_a","tail_b","tail_c"})do rot(n,0,(5+i*4)*math.sin(phase-(i-1)*.5),0)end
  rot("spine",0,2*math.sin(phase),0);rot("head",0,-2.8*math.sin(phase),0)
  local k=clamp(age/.62,0,1);local burst=math.exp(-age*3.3)
  if cue=="bubbles_windup"then
   rot("head",-12*k,0,0);rot("jaw",20*k,0,0);rot("chest",-9*k,0,0)
  elseif cue=="bubbles_strike"then
   local beat=math.exp(-((age%.28)/.11)^2)
   rot("chest",14+5*beat,0,0);rot("head",8*beat,0,0);rot("jaw",12+20*beat,0,0)
   rot("arm_L",-12,0,-12);rot("arm_R",-12,0,12)
  elseif cue=="wave_windup"or cue=="wave_strike"then
   local bend=cue=="wave_windup"and k or -burst
   rot("tail_a",32*bend,0,0);rot("tail_b",29*bend,0,0);rot("tail_c",19*bend,0,0)
   rot("spine",-8*bend,0,0);rot("arm_L",-12,0,-17);rot("arm_R",-12,0,17)
  elseif cue=="dive_windup"or cue=="dive_strike"then
   local tilt=cue=="dive_windup"and 26*k or -25*burst
   rot("spine",tilt,0,0);rot("head",tilt*.46,0,0);rot("jaw",15*burst,0,0)
   rot("arm_L",-tilt,0,16);rot("arm_R",-tilt,0,-16)
  elseif cue=="shield_windup"or cue=="shield_strike"then
   rot("arm_L",-30,0,-25*k);rot("arm_R",-30,0,25*k);rot("head",-11*k,0,0);rot("jaw",9*k,0,0)
  end
 else
  local wobble=math.sin(phase)
  rot("head",-2,5*wobble,2*math.sin(phase*.64));rot("spine",2*math.sin(phase*.5),0,0)
  for i,n in ipairs({"tail_a","tail_b","tail_c","fluke"})do rot(n,1.3*math.sin(phase-i*.3),(4+i*1.7)*math.sin(phase-i*.48),0)end
  rot("cheek_L",0,0,3*wobble);rot("cheek_R",0,0,-3*wobble)
  rot("dorsal_a",0,3*wobble,1.5*wobble);rot("dorsal_b",0,4*math.sin(phase-.5),0)
  if cue=="embrace"then
   rot("head",5,-4,7);rot("body",6,0,0);rot("cheek_L",0,0,8);rot("cheek_R",0,0,-6)
   rot("arm_L",-26,5,-9);rot("arm_R",-26,-5,9)
   rot("forearm_L",-8,10,0);rot("forearm_R",-8,-10,0)
  elseif cue=="goodbye"or cue=="wave"then
   local k=clamp(age/.28,0,1);rot("arm_R",-12*k,-3,32*k)
   rot("forearm_R",-7*k,7*math.sin(age*10)*k,9*math.sin(age*10)*k)
   rot("head",-2,0,-7*k);rot("cheek_R",0,0,-8*k)
  elseif cue=="bubble"then
   local k=.5+.5*math.sin(age*4);rot("head",-7-5*k,0,2);rot("body",-3,0,0)
   rot("cheek_L",0,0,-7*k);rot("cheek_R",0,0,7*k);rot("arm_L",-13,0,-7);rot("arm_R",-13,0,7)
  elseif cue=="swim"then
   rot("body",18,0,0);rot("spine",8,0,0);rot("head",-17,2*wobble,0)
   rot("arm_L",12+14*wobble,0,-13);rot("arm_R",12-14*wobble,0,13)
   rot("thigh_L",8-10*wobble,0,0);rot("thigh_R",8+10*wobble,0,0)
   rot("tail_b",6,16*wobble,0);rot("tail_c",4,17*math.sin(phase-.6),0);rot("fluke",4,19*math.sin(phase-1.1),0)
  end
 end
 local blend=clamp(age/.14,0,1);blend=blend*blend*(3-2*blend);weight=weight or 1
 for name,b in pairs(model.bones)do
  local a=rotations[name]or {0,0,0}
  local target=b.q*U.Quaternion.AngleAxis(a[1]*weight,b.pitch)*U.Quaternion.AngleAxis(a[2]*weight,b.yaw)*U.Quaternion.AngleAxis(a[3]*weight,b.roll)
  b.t.localRotation=blend<1 and U.Quaternion.Slerp(model.poseFrom[name]or b.q,target,blend)or target
 end
end
function Initialize(owner,shared,config)
 if s.ready then return true end
 s.cfg=config;s.energy=shared.energy or {};s.templates={};s.time=0
 for k,v in pairs(shared.templates or {})do s.templates[k]=v end
 local assets=owner:Find("第三段星光资源")
 if not assets then
  local pack=U.GameObject.Find("丽娃星图 · 第三段星光场景")
  if not pack then local ts=owner.root:GetComponentsInChildren(typeof(U.Transform),true);for i=0,ts.Length-1 do if ts[i].name=="丽娃星图 · 第三段星光场景"then pack=ts[i].gameObject;break end end end
  if pack then assets=pack.transform:Find("第三段星光资源");if not assets and pack.transform:Find("boss")then assets=pack.transform end end
 end
 if not assets then return false,"stage-three-assets-missing"end
 s.assets={};for _,key in ipairs({"boss","river_spirit","pistol","dynamite","boomerang","cannon"})do
  s.assets[key]=assets:Find(key);if not s.assets[key]then return false,"stage-three-asset:"..key end
 end
 -- The formal fragment is in stage two, not the first-stage template pack.
 if not s.templates.fragment then
  local layer=U.GameObject.Find("丽娃星图 · 第二段星光场景")
  local templates=layer and layer.transform:Find("第二段星光模型模板")
  s.templates.fragment=templates and templates:Find("fragment")
 end
 if not s.templates.fragment then return false,"stage-three-formal-fragment-template-missing"end
 if not s.templates.platform then return false,"stage-three-paid-platform-template-missing"end
 s.root=U.GameObject("丽娃星图 · 第三段真实战斗对象");s.root.transform:SetParent(owner,true)
 s.ready=true;return true
end
local function propertyFloat(m,key,value)if m:HasProperty(key)then m:SetFloat(key,value);return true end;return false end
local function propertyColor(m,key,value)if m:HasProperty(key)then m:SetColor(key,value);return true end;return false end
local function rememberMaterial(m)s.materials[m]=true;return m end
local function modelMaterials(o,key,unique)
 local rs=o:GetComponentsInChildren(typeof(U.Renderer),true);local own,private={},{}
 for i=0,rs.Length-1 do local r=rs[i];local arr=r.sharedMaterials
  for j=0,arr.Length-1 do local source=arr[j]
   if source then
    local cacheKey=key..":"..source:GetInstanceID();local m=not unique and s.materialCache[cacheKey]or nil
    if not m then
     m=rememberMaterial(U.Material(source))
     if not unique then s.materialCache[cacheKey]=m else private[#private+1]=m end
     propertyFloat(m,"_Metallic",key=="river_spirit"and 0 or .12)
     propertyFloat(m,"_EmissionPower",key=="river_spirit"and .025 or key=="platform"and .28 or .16)
     if key=="boss"then
      propertyColor(m,"_BaseColor",U.Color(.92,.87,.80,1));propertyFloat(m,"_Alpha",.88)
      propertyColor(m,"_EmissionColor",U.Color(.12,.12,.10,1))
     elseif key=="platform"or key=="bounce"then
      propertyColor(m,"_BaseColor",U.Color(.72,.92,1,.76));propertyFloat(m,"_Alpha",.76)
      propertyColor(m,"_EmissionColor",U.Color(.40,.80,1,1))
     end
    end
    arr[j]=m;own[#own+1]=m
   end
  end;r.sharedMaterials=arr
 end
 return rs,own,private
end
function Model(key,name,p,span,options)
 options=options or {};local template=options.template or s.assets[key]or s.templates[key]
 if not template then error("stage-three-model-missing:"..key)end
 local root=U.GameObject(name);root.transform:SetParent(s.root.transform,true)
 local o=U.Object.Instantiate(template.gameObject,root.transform);o:SetActive(true);clean(o)
 o.transform.localPosition=V.zero;o.transform.localRotation=U.Quaternion.identity;o.transform.localScale=V.one
 local rs=o:GetComponentsInChildren(typeof(U.Renderer),true);local bounds=nil
 for i=0,rs.Length-1 do if not bounds then bounds=rs[i].bounds else bounds:Encapsulate(rs[i].bounds)end end
 if not bounds then U.Object.Destroy(root);error("stage-three-empty-model:"..key)end
 local size=bounds.size;local factor=span/math.max(size.x,size.y,size.z)
 local scale=V.one*factor
 if options.flat then scale=V(span/math.max(.001,size.x),options.flat/math.max(.001,size.y),span/math.max(.001,size.z))end
 o.transform.localScale=scale
 o.transform.localPosition=V(-bounds.center.x*scale.x,-bounds.min.y*scale.y,-bounds.center.z*scale.z)
 root.transform.position=p
 local renderers,own,private=modelMaterials(o,key,options.unique==true or key=="boss"or key=="river_spirit")
 local layer=options.preview and 29 or 0
 local ts=root:GetComponentsInChildren(typeof(U.Transform),true);for i=0,ts.Length-1 do ts[i].gameObject.layer=layer end
 local result={object=root,transform=root.transform,model=o,renderers=renderers,materials=own,privateMaterials=private,key=key,span=span,originalScale=scale,depth=size.z*scale.z}
 s.models[result]=true;s.objects[result]=true;s.created=s.created+1;return result
end
function SetVisible(q,enabled)
 if q and not q.removed then q.object:SetActive(enabled==true);for _,r in ipairs(q.waterRings or {})do r.object:SetActive(enabled==true)end end
end
function Remove(q)
 if not q or q.removed then return end;q.removed=true
 for _,r in ipairs(q.waterRings or {})do Remove(r)end
 for _,m in ipairs(q.privateMaterials or {})do s.materials[m]=nil;U.Object.Destroy(m)end
 if q.object then U.Object.Destroy(q.object)end
 s.models[q]=nil;s.objects[q]=nil;if s.speech==q then s.speech=nil end;s.removed=s.removed+1
 q.bones=nil;q.poseFrom=nil;q.privateMaterials=nil
end
function Pulse(p,scale)
 if not s.energy.core or #s.effects>=12 or s.time<(s.nextPulse or 0)then return end
 s.nextPulse=s.time+.10
 local h=Effect.create(self,s.energy.core,p,{scale=scale or .25,parent=s.root.transform})
 if h then s.effects[#s.effects+1]={h=h,at=s.time}else s.effectError="stage3-energy-effect-unavailable"end
end
function Ring(name,p,radius,col)
 if not s.lineMaterial then
  local list=s.templates.platform:GetComponentsInChildren(typeof(U.Renderer),true)
  s.lineMaterial=rememberMaterial(U.Material(list[0].sharedMaterial))
  for _,n in ipairs({"_BaseTex","_EmissionTex"})do if s.lineMaterial:HasProperty(n)then s.lineMaterial:SetTexture(n,U.Texture2D.whiteTexture)end end
  if s.lineMaterial:HasProperty("_EmissionPower")then s.lineMaterial:SetFloat("_EmissionPower",.45)end
 end
 local o=U.GameObject(name);o.transform:SetParent(s.root.transform,true);o.transform.position=p
 local line=o:AddComponent(typeof(U.LineRenderer));line.positionCount=49;line.loop=true;line.useWorldSpace=false
 line.startWidth=.065;line.endWidth=.065;line.sharedMaterial=s.lineMaterial;line.startColor=col or U.Color(.22,.79,1,.75);line.endColor=line.startColor
 for i=0,48 do local a=i/48*math.pi*2;line:SetPosition(i,V(math.cos(a)*radius,0,math.sin(a)*radius))end
 local q={object=o,transform=o.transform,line=line,radius=radius};s.objects[q]=true;return q
end
function Beam(name,a,b,width,col)
 local q=Ring(name,a,1,col);q.line.loop=false;q.line.positionCount=2;q.line.useWorldSpace=true
 q.line.startWidth=width;q.line.endWidth=width*.65;q.line:SetPosition(0,a);q.line:SetPosition(1,b);return q
end
function WaterFloor(polygon,y)
 local n=#polygon;local vv=CS.System.Array.CreateInstance(typeof(V),n)
 local tt=CS.System.Array.CreateInstance(typeof(CS.System.Int32),(n-2)*3)
 local area=0;for i,q in ipairs(polygon)do vv[i-1]=V(q[1],y,q[2]);local b=polygon[i%n+1];area=area+q[1]*b[2]-b[1]*q[2]end
 local k=0;for i=1,n-2 do tt[k]=0;tt[k+1]=area>0 and i+1 or i;tt[k+2]=area>0 and i or i+1;k=k+3 end
 local m=U.Mesh();m.name="丽娃河 · 浮板原生支撑面";m.vertices=vv;m.triangles=tt;m:RecalculateBounds();s.meshes[m]=true
 local o=U.GameObject("丽娃河 · 无可见墙的水面支撑");o.transform:SetParent(s.root.transform,true)
 local c=o:AddComponent(typeof(U.MeshCollider));c.sharedMesh=m;c.enabled=false
 if not s.floor and not U.GameObject.Find("丽娃河 · 原有水面") then
  m:RecalculateNormals()
  local art=U.GameObject("丽娃河 · 战斗河面")
  art.transform:SetParent(s.root.transform,true);art.transform.position=V(0,-.16,0)
  art:AddComponent(typeof(U.MeshFilter)).sharedMesh=m
  local render=art:AddComponent(typeof(U.MeshRenderer))
  local shader=U.Shader.Find("Universal Render Pipeline/Lit") or U.Shader.Find("Standard")
  if shader and not shader:IsNull() then
   local mat=rememberMaterial(U.Material(shader));mat.color=U.Color(.145,.48,.54,1)
   if mat:HasProperty("_Smoothness")then mat:SetFloat("_Smoothness",.77)end
   render.sharedMaterial=mat
  end
  render.shadowCastingMode=U.Rendering.ShadowCastingMode.Off
 end
 s.floor=s.floor or c;s.floors=s.floors or {};s.floors[#s.floors+1]=c;return c
end
function SetWaterFloor(enabled)for _,c in ipairs(s.floors or {})do c.enabled=enabled==true end end
function SurfaceAura(p,forward,enabled,lowWake)
 s.surfaceAura=s.surfaceAura or {}
 local right=V(forward.z,0,-forward.x)
 local placements={{ref=s.energy.vein,p=p-forward*.85+right*.80,scale=.20},{ref=s.energy.vein,p=p-forward*.85-right*.80,scale=.20},{ref=s.energy.ring,p=p+V(0,.015,0),scale=lowWake and .19 or .34}}
 for i,q in ipairs(placements)do
  local a=s.surfaceAura[i]
  if enabled and not a and q.ref then local h=Effect.create(self,q.ref,q.p,{scale=q.scale,parent=s.root.transform});if h then a={h=h,played=s.time};s.surfaceAura[i]=a end end
  if a then local go=a.h:GetGameObject();if go then go:SetActive(enabled==true);if enabled then go.transform.position=q.p;go.transform.rotation=U.Quaternion.LookRotation(forward,V.up)end end
   if enabled and not a.h:IsLooping()and s.time-a.played>2.4 then a.h:Play();a.played=s.time end
  end
 end
end
function FlashBossHit(q,time,strength)
 q.hitAt=time;q.hitStrength=strength;q.nextWaterMaterial=0
end
local function waterSurface(q,p,time)
 if not q.object.activeSelf then for _,r in ipairs(q.waterRings or {})do r.object:SetActive(false)end;return end
 if not q.waterRings then
  q.waterRings={Ring("水龙 · 青蓝水流涟漪",p,1.9,U.Color(.23,.76,1,.35)),Ring("水龙 · 金色星鳞波纹",p,2.4,U.Color(1,.79,.37,.21))}
 end
 for i,r in ipairs(q.waterRings)do
  r.object:SetActive(true);r.transform.position=V(p.x,(s.cfg.waterY or p.y)+.035+i*.009,p.z)
  local k=(time*.36+i*.47)%1;local size=.78+k*.34;r.transform.localScale=V.one*size
  local alpha=(1-k)*(i==1 and .35 or .22)
  r.line.startColor=i==1 and U.Color(.23,.76,1,alpha)or U.Color(1,.79,.37,alpha);r.line.endColor=r.line.startColor
 end
 -- Update supported shader properties only; no replacement character geometry.
 if time>=(q.nextWaterMaterial or 0)then
  local flash=q.hitAt and math.max(0,1-(time-q.hitAt)/.20)*(q.hitStrength or 0) or 0
  q.nextWaterMaterial=time+(flash>0 and .028 or .08)
  local base=U.Color(.92+flash*.9,.87+flash*.58,.80+flash*.27,1)
  local emission=U.Color(.12+flash,.12+flash*.80,.10+flash*.42,1)
  for _,m in ipairs(q.materials)do
   local supported=propertyFloat(m,"_Alpha",1);q.alphaPropertySupported=q.alphaPropertySupported or supported
   propertyColor(m,"_BaseColor",base)
   propertyColor(m,"_EmissionColor",emission)
   propertyFloat(m,"_EmissionPower",.035+.015*math.sin(time*1.7)+flash*.85)
  end
 end
end
function SetBoss(q,p,heading,kind,time,scale)
 q.transform.position=p;q.transform.rotation=U.Quaternion.Euler(0,heading,0)
 q.model.transform.localScale=q.originalScale*(scale or 1);pose(q,kind,time,1);waterSurface(q,p,time)
end
function SetRiverSpirit(q,p,heading,kind,time)
 q.transform.position=p;q.transform.rotation=U.Quaternion.Euler(0,heading,0);pose(q,kind,time,1)
end
-- Both imported figures are framed from their rendered world-space extents, including
-- the mascot's ears and backpack. This also handles aspect changes during the shot.
function FramePair(guide,river_spirit,view,aspect,fov,occupancy)
 if not s.pairMeshes then
  s.pairMeshes={}
  for _,obj in ipairs({guide.gameObject,river_spirit.object})do
   local rs=obj:GetComponentsInChildren(typeof(U.Renderer),true)
   for i=0,rs.Length-1 do
    local r=rs[i]
    if r:GetComponent(typeof(U.SkinnedMeshRenderer))or r:GetComponent(typeof(U.MeshRenderer))then s.pairMeshes[#s.pairMeshes+1]=r end
   end
  end
 end
 local b
 for _,r in ipairs(s.pairMeshes)do
  if r.enabled and r.gameObject.activeInHierarchy then
   if not b then b=r.bounds else b:Encapsulate(r.bounds)end
  end
 end
 if not b then return nil end
 local ahead=-view.normalized
 local right=V.Cross(V.up,ahead).normalized;local up=V.Cross(ahead,right).normalized
 local ext=b.extents;local tanY=math.tan(fov*math.pi/360);local tanX=tanY*math.max(.25,aspect)
 local distance=1.0
 for _,x in ipairs({-ext.x,ext.x})do for _,y in ipairs({-ext.y,ext.y})do for _,z in ipairs({-ext.z,ext.z})do
  local off=V(x,y,z);local depth=V.Dot(off,ahead)
  distance=math.max(distance,math.abs(V.Dot(right,off))/(tanX*.78)-depth,math.abs(V.Dot(up,off))/(tanY*occupancy)-depth)
 end end end
 return b.center+view.normalized*distance,b.center,distance
end
function GetRigReflection(q)
 if q and not q.bones and RIG[q.key]then q.bones=cacheBones(q)end
 return q and q.rig and q.rig.reflection or "none"
end
local grips={
 pistol={span=.72,grip={.2192316753,.1603416797,.2184889937},muzzle={-.2859358,.5146079,-.2749915},axis={-.70710678,0,-.70710678}},
 cannon={span=1.13,grip={.3390054645,.268529,-.001133},muzzle={-.560157,.68763,-.001496},axis={-1,0,0}}
}
function Attach(q,parent)
 if not q or not parent or parent:IsNull()then return end
 if q.transform.parent~=parent then q.transform:SetParent(parent,true)end
 q.attached=true
end
function PlaceWeapon(q,hand,aim,reflection,handBone)
 if handBone then Attach(q,handBone)end
 local data=grips[q.key];local rotation=U.Quaternion.LookRotation((aim-hand).normalized,V.up);local grip=V(0,.16,0)
 if data then
  local fx=reflection=="mirrorX"and -1 or 1;local fz=reflection=="mirrorZ"and -1 or 1
  local factor=q.span/data.span;grip=V(data.grip[1]*fx,data.grip[2],data.grip[3]*fz)*factor
  local sourceAxis=V(data.axis[1]*fx,0,data.axis[3]*fz)
  rotation=rotation*U.Quaternion.FromToRotation(sourceAxis,V.forward)
  q.muzzleLocal=V(data.muzzle[1]*fx,data.muzzle[2],data.muzzle[3]*fz)*factor
 end
 q.transform.rotation=rotation;q.transform.position=hand-rotation*grip;q.equipmentReflection=reflection
end
function GetWeaponMuzzle(q)if q and q.muzzleLocal then return q.transform:TransformPoint(q.muzzleLocal)end;return nil end
function GetResourceBundle()return {templates=s.templates,assets=s.assets,energy=s.energy,root=s.root and s.root.transform}end
local function releaseTexture(q)
 if q.camera then q.camera.enabled=false;q.camera.targetTexture=nil end
 if q.texture then q.texture:Release();U.Object.Destroy(q.texture);q.texture=nil end
end
local function clearPreviews()
 for _,q in ipairs(s.previews)do releaseTexture(q);Remove(q.model);if q.cameraObject then U.Object.Destroy(q.cameraObject)end end
 s.previews={};s.previewTextures={}
end
local function renderTexture()
 local errors={}
 for _,depth in ipairs({16,24,0})do
  local tex=nil;local ok,why=pcall(function()
   tex=U.RenderTexture(256,256,depth);tex.name="丽娃星图 · 武器透明预览";tex:Create()
   if not tex:IsCreated()then error("RenderTexture.Create returned an uncreated texture")end
  end)
  if ok then return tex end
  if tex then pcall(function()tex:Release();U.Object.Destroy(tex)end)end
  errors[#errors+1]=tostring(why)
 end
 error("stage3-preview-rendertexture:"..table.concat(errors," | "))
end
function CreatePreviews()
 if #s.previews==4 then return s.previewTextures end
 clearPreviews();s.previewError=nil
 local ok,why=pcall(function()
  for i,key in ipairs({"pistol","dynamite","boomerang","cannon"})do
   local base=V(1000+i*9,1000,1000)
   local q={key=key,base=base};s.previews[#s.previews+1]=q
   q.model=Model(key,"商店真实武器预览 · "..key,base,2.1,{preview=true})
   q.cameraObject=U.GameObject("星光商店预览镜头 "..key);q.cameraObject.transform:SetParent(s.root.transform,true)
   q.cameraObject.layer=29
   local cam=q.cameraObject:AddComponent(typeof(U.Camera));q.camera=cam;cam.enabled=false
   cam.clearFlags=U.CameraClearFlags.SolidColor;cam.backgroundColor=U.Color(.02,.12,.20,0)
   cam.cullingMask=536870912;cam.fieldOfView=36;cam.nearClipPlane=.05;cam.farClipPlane=12
   q.cameraObject.transform.position=base+V(2.8,1.8,3.2)
   q.cameraObject.transform.rotation=U.Quaternion.LookRotation(base+V(0,.9,0)-q.cameraObject.transform.position,V.up)
   q.texture=renderTexture();cam.targetTexture=q.texture;s.previewTextures[key]=q.texture
   -- Prime the target once; normal rendering is enabled only while the shop is open.
   cam:Render();q.model.object:SetActive(false)
  end
 end)
 if not ok then s.previewError=tostring(why);clearPreviews();error(s.previewError)end
 return s.previewTextures
end
function SetPreviews(enabled)
 local ok,why=pcall(function()for _,q in ipairs(s.previews)do
  if enabled and q.texture and not q.texture:IsCreated()then q.texture:Create();if not q.texture:IsCreated()then error("preview-target-lost:"..q.key)end end
  q.camera.enabled=enabled==true;q.model.object:SetActive(enabled==true)
 end end)
 if not ok then s.previewError=tostring(why);for _,q in ipairs(s.previews)do q.camera.enabled=false;q.model.object:SetActive(false)end end
 return ok,why
end
local function speechFont()
 if s.font then return s.font end
 local all=U.Resources.FindObjectsOfTypeAll(typeof(U.Font));local fallback=nil
 for i=0,all.Length-1 do local f=all[i]
  if f.name=="NotoSansSC-Medium"then s.font=f;return f end
  if string.find(f.name,"NotoSansSC",1,true)then fallback=f end
 end
 s.font=fallback;return fallback
end
function Speech(p,text,duration,style)
 local font=speechFont();if not font then s.speechError="stage3-speech-chinese-font-unavailable";return false,s.speechError end
 if s.speech then Remove(s.speech)end
 if not s.whiteSprite then local w=U.Texture2D.whiteTexture;s.whiteSprite=U.Sprite.Create(w,U.Rect(0,0,w.width,w.height),U.Vector2(.5,.5),100)end
 local root=U.GameObject("汀穗 · 独立短气泡");root.transform:SetParent(s.root.transform,true)
 local canvas=root:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.WorldSpace;canvas.sortingOrder=72
 root.transform.position=p;root.transform.localScale=V.one*.008
 local rt=root:GetComponent(typeof(U.RectTransform));rt.sizeDelta=U.Vector2(286,82)
 local panel=U.GameObject("汀穗气泡底");local bg=panel:AddComponent(typeof(U.UI.Image));bg.sprite=s.whiteSprite;bg.color=U.Color(.98,.985,.94,.97);bg.raycastTarget=false
 panel.transform:SetParent(root.transform,false);panel:GetComponent(typeof(U.RectTransform)).sizeDelta=U.Vector2(286,82)
 local edge=panel:AddComponent(typeof(U.UI.Outline));edge.effectColor=U.Color(.27,.62,.74,.90);edge.effectDistance=U.Vector2(2,-2)
 local tail=U.GameObject("气泡小尾角");local ti=tail:AddComponent(typeof(U.UI.Image));ti.sprite=s.whiteSprite;ti.color=bg.color;ti.raycastTarget=false
 tail.transform:SetParent(root.transform,false);local tr=tail:GetComponent(typeof(U.RectTransform));tr.sizeDelta=U.Vector2(16,16);tr.anchoredPosition=U.Vector2(0,-40);tail.transform.localRotation=U.Quaternion.Euler(0,0,45)
 local label=U.GameObject("汀穗对白");local caption=label:AddComponent(typeof(U.UI.Text));label.transform:SetParent(root.transform,false)
 label:GetComponent(typeof(U.RectTransform)).sizeDelta=U.Vector2(266,72)
 caption.font=font;caption.fontSize=30;caption.text=text or "";caption.alignment=U.TextAnchor.MiddleCenter;caption.color=U.Color(.08,.23,.29,1)
 caption.raycastTarget=false;caption.horizontalOverflow=U.HorizontalWrapMode.Wrap;caption.verticalOverflow=U.VerticalWrapMode.Truncate
 if style then
  label.transform:SetParent(panel.transform,false)
  local width,height=style.FitSpeech(panel,caption,text,false,270)
  rt.sizeDelta=U.Vector2(width,height);tr.anchoredPosition=U.Vector2(0,-height*.5+2)
 end
 local q={object=root,transform=root.transform,started=s.time,expires=s.time+clamp(duration or 1.15,.25,2.5),p=p,caption=caption,panel=bg,tail=ti}
 s.objects[q]=true;s.speech=q;return true
end
local function viewCamera()
 local child=s.root and s.root.transform:Find("丽娃河 · 战斗与校园跟随镜头")
 if child then local camera=child:GetComponent(typeof(U.Camera));if camera and camera.enabled then return camera end end
 return CS.DouyinCameraService.GetCamera()or U.Camera.main
end
function Tick(dt)
 if not s.ready then return end
 s.time=s.time+math.max(0,dt or 0)
 for i=#s.effects,1,-1 do local q=s.effects[i];if s.time-q.at>2.0 then q.h:Release();table.remove(s.effects,i)end end
 for _,q in ipairs(s.previews)do if q.camera.enabled then q.model.transform.rotation=U.Quaternion.Euler(0,s.time*15,0)end end
 if s.speech then local q=s.speech
  if s.time>=q.expires then Remove(q)
  else
   local cam=viewCamera();if cam then q.transform.rotation=cam.transform.rotation end
   local k=clamp((s.time-q.started)/.09,0,1)*clamp((q.expires-s.time)/.12,0,1)
   q.caption.color=U.Color(.08,.23,.29,k);q.panel.color=U.Color(.98,.985,.94,.97*k);q.tail.color=q.panel.color
   q.transform.position=q.p+V(0,.06*clamp((s.time-q.started)/.25,0,1),0)
  end
 end
end
function GetRoot()return s.root and s.root.transform end
function GetState()
 local bones,rigs,waterAlpha=0,{},false;for m in pairs(s.models)do
  if m.bones then bones=bones+count(m.bones);rigs[m.key]=m.rig end
  if m.key=="boss"then waterAlpha=m.alphaPropertySupported==true end
 end
 return {ready=s.ready,models=count(s.models),objects=count(s.objects),materials=count(s.materials),sharedMaterials=count(s.materialCache),effects=#s.effects,meshes=count(s.meshes),previews=#s.previews,bonesDriven=bones,rigs=rigs,rigError=s.rigError,
  previewError=s.previewError,speechError=s.speechError,speechActive=s.speech~=nil,effectError=s.effectError,created=s.created,removed=s.removed,waterAlphaPropertySupported=waterAlpha,waterFloor=s.floor and s.floor.enabled or false}
end
function OnDestroy()
 for _,a in ipairs(s.surfaceAura or {})do a.h:Release()end
 for _,q in ipairs(s.effects)do q.h:Release()end
 clearPreviews()
 for m in pairs(s.materials)do U.Object.Destroy(m)end;for m in pairs(s.meshes)do U.Object.Destroy(m)end
 if s.whiteSprite then U.Object.Destroy(s.whiteSprite)end
 for q in pairs(s.models)do
  if q.attached and q.object and not q.object:IsNull()then U.Object.Destroy(q.object)end
 end
 if s.root then U.Object.Destroy(s.root)end;s=fresh()
end
