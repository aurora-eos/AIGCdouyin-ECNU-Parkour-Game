---@id cb05b8c0-539d-46e4-863b-ad5fd0725fa5
---@sourceScriptId 5a76bbb9-8def-4b4c-8e76-f3f67a60332e
---@referenceName campus-hexi-interior.lua
-- Uses the migrated Hexi interior, its actual speciality counter and north-window table.
---@displayName 河西食堂 · 花狮娘的午餐时间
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
local lamps={}
local initialized=false
local visible=false
local elapsed=0
local angle=1.8274212736235713
local cx,cz=-344.2688647510427,402.88337817482596
local mealScope=require("official.core.runtime_scope").from(self)
local roomDelta=U.Vector3(-396.449,0.412,453.212)
local function at(x,z,y)
 local dx,dz=(x-46)*5.03*.92,(z+22.25)*4.4*.92
 return self.transform:TransformPoint(U.Vector3(-(cx+dx*math.cos(angle)-dz*math.sin(angle)),y,
  -(cz+dx*math.sin(angle)+dz*math.cos(angle))))+roomDelta
end
local function initialize()
 for _,x in ipairs({41.5,46,50.5}) do
  for _,z in ipairs({-20.9,-23.1}) do
   local o=U.GameObject("河西食堂 · 迁移顶灯补光")
   o.transform:SetParent(self.transform,true);o.transform.position=at(x,z,5.65)
   local l=o:AddComponent(typeof(U.Light));l.type=U.LightType.Point
   l.range=12;l.intensity=.65;l.color=U.Color(1,.956,.86,1);l.shadows=U.LightShadows.None
   l.enabled=false;lamps[#lamps+1]=l
  end
 end
 initialized=true
end
function Update()
 if not initialized then initialize() end
 elapsed=elapsed+U.Time.deltaTime
 if elapsed<.35 then return end
 elapsed=0
 local actor=CS.DouyinActorService.GetLocalActor()
 local active=actor and (actor.position-at(46,-22.25,.5)).sqrMagnitude<90*90 or false
 if active~=visible then
  visible=active;for _,l in ipairs(lamps) do l.enabled=active end
 end
end
function GetHexiRoomState()
 return {node="13",lightingReady=initialized,lights=#lamps,active=visible,
  staticLighting="Colour + Direct + Indirect GI",newStory=true,buildingMoved=false}
end
local V,V2,Q,C=U.Vector3,U.Vector2,U.Quaternion,U.Color
local L={phase="LOCKED",age=0,time=0,frames={},captureErrors={},lines={},shots={},orders=0,servings=0,
 autoSeats=0,mouthContacts=0,portionsFinished=0}
local A={door=V(86,79.55,181),counter=V(67.339,79.609,188.16),
 hatch=V(65.89,80.559,187.779),prep=V(63.463,79.609,187.142),
 aisle=V(88.005,79.609,166.982),seat=V(86.231,80.102,166.516),table=V(85.538,80.323,166.335)}
local facing=V(A.table.x-A.seat.x,0,A.table.z-A.seat.z).normalized
local right=V(facing.z,0,-facing.x)
A.shelf=V(A.hatch.x,A.prep.y+.407,A.hatch.z)-facing*.20
A.takeout=A.shelf-facing*.111+V.up*.005
A.pickup=V(A.hatch.x,A.prep.y,A.hatch.z)-facing*.70
A.chairApproach=V(A.seat.x,A.aisle.y,A.seat.z)+right*.48-facing*.038
A.onTable=A.table-facing*.432
-- Intermediate points lie on the open aisle between the queue rails and tables.
local toCounter={V(85.551,79.609,182.712),V(82.051,79.609,183.212),A.pickup}
local toChair={V(71.051,79.609,178.712),A.aisle,A.chairApproach}
local function sat(v)return math.max(0,math.min(1,v))end
local function ease(v)v=sat(v);return v*v*(3-2*v)end
local function horizontal(p,q)return V(p.x-q.x,0,p.z-q.z).magnitude end
local function phase(p)L.phase=p;L.age=0;gameAudio("Phase","meal",p,L.actor and L.actor.position);L.step=nil;L.shots[#L.shots+1]=p end
local function destroy(o)if o then U.Object.Destroy(o)end end
local function cleanModel(o)
 for _,typ in ipairs({typeof(U.Collider),typeof(U.Animator),typeof(U.Animation)})do
  local list=o:GetComponentsInChildren(typ,true)
  for i=0,list.Length-1 do list[i].enabled=false end
 end
end
local function templateByName(name)
 local root=self.transform.root
 local ts=root:GetComponentsInChildren(typeof(U.Transform),true)
 for i=0,ts.Length-1 do if ts[i].name==name then return ts[i]end end
 -- Generated templates may be attached to their own WPrefab alongside the campus.
 local resources=U.Resources.FindObjectsOfTypeAll(typeof(U.Transform))
 for i=0,resources.Length-1 do local t=resources[i];if t.name==name and t.gameObject.scene:IsValid()then return t end end
end
local function bounds(go)
 local rr=go:GetComponentsInChildren(typeof(U.Renderer),false);local b=nil
 for i=0,rr.Length-1 do if rr[i].enabled then if b then b:Encapsulate(rr[i].bounds)else b=rr[i].bounds end end end
 return b
end
local function prepareModels()
 if not L.aunt then
  -- Clone the whole rig, including its sibling skeleton. The similarly named inner
  -- mesh has an external pelvis and would animate another campus person's bones.
  local t=templateByName("星光师生模板 · 藕紫衬衣女教师")or templateByName("校园师生模板 · 米色衬衣女教师")or templateByName("米白上衣学生")
  if not t then return false,"未载入食堂窗口工作人员角色"end
  local aunt=U.Object.Instantiate(t.gameObject);cleanModel(aunt);aunt.name="河西食堂 · 套餐窗口阿姨";aunt:SetActive(true)
  local dir=V(A.counter.x-A.prep.x,0,A.counter.z-A.prep.z).normalized
  aunt.transform.rotation=Q.LookRotation(dir,V.up);aunt.transform.position=A.prep
  local b=bounds(aunt)
  if not b or b.size.y<.001 then destroy(aunt);return false,"窗口阿姨模型未就绪"end
  aunt.transform.localScale=aunt.transform.localScale*(1.63/b.size.y);b=bounds(aunt)
  local floor=V(A.hatch.x,A.prep.y,A.hatch.z)-dir*.77
  aunt.transform.position=aunt.transform.position+V(floor.x-b.center.x,floor.y-b.min.y,floor.z-b.center.z)
  L.aunt=aunt;L.auntSource=t.name;L.arms={}
  local joints=aunt:GetComponentsInChildren(typeof(U.Transform),true)
  for i=0,joints.Length-1 do local j=joints[i]
   if j.name=="forearm_R"or j.name=="arm_R"or j.name=="forearm_L"or j.name=="arm_L"or j.name=="hood"or j.name=="chest"then
    L.arms[j.name]={t=j,rest=j.localRotation,axis=j:InverseTransformDirection(aunt.transform.right)}
   end
  end
 end
 if L.tray then return true end
 local t=templateByName("花狮娘能量套餐 · 可夹取分件模板")
 if not t then return false,"可夹取的花狮娘套餐正在载入"end
 L.studentMeal=templateByName("花狮娘能量套餐模板")
 local root=U.GameObject("河西食堂 · 花狮娘能量套餐");root.transform.position=A.takeout;root.transform.rotation=Q.LookRotation(facing,V.up)
 local dish=U.Object.Instantiate(t.gameObject,root.transform);cleanModel(dish);dish.transform.localPosition=V.zero;dish:SetActive(true)
 local b=bounds(dish);if not b or math.max(b.size.x,b.size.z)<.001 then destroy(root);return false,"花狮娘能量套餐模型无可见表面"end
 dish.transform.localScale=dish.transform.localScale*(.318/math.max(b.size.x,b.size.z));b=bounds(dish)
 dish.transform.position=dish.transform.position+root.transform.position-V(b.center.x,b.min.y,b.center.z)
 local portions={};local names={lionlunch_ricebitea="first",lionlunch_ricebiteb="rice",lionlunch_drumstick="leg",lionlunch_carrot="greens"}
 local foodNodes=dish:GetComponentsInChildren(typeof(U.Transform),false)
 for i=0,foodNodes.Length-1 do local n=foodNodes[i];local name=string.lower(n.name)
  local kind=names[name]
  if kind then
   portions[kind]={t=n,p=n.localPosition,q=n.localRotation,scale=n.localScale,parent=n.parent}
  end
 end
 for _,kind in ipairs({"first","rice","leg","greens"})do
  if not portions[kind]then destroy(root);return false,"套餐分件未就绪 · "..kind end
 end
 L.tray=root;L.model=dish;L.bites=portions
 return true
end
function CaptureMemory(tag,camera)
 local accepted={discs=true,rooftop=true,boss=true,river_spirit=true,stadium=true}
 if not accepted[tag]then return false,"unknown-memory"end
 if L.frames[tag]then return true end
 local base=camera or CS.DouyinCameraService.GetCamera();if not base then return false,"camera-not-ready"end
 local obj,tex
 local ok,why=pcall(function()
  obj=U.GameObject("河西食堂回忆取景 · "..tag)
  local cam=obj:AddComponent(typeof(U.Camera));cam.enabled=false;cam:CopyFrom(base);cam.enabled=false
  obj.transform.position=base.transform.position;obj.transform.rotation=base.transform.rotation
  local width=U.Application.isMobilePlatform and 512 or 768
  tex=U.RenderTexture(width,width*9/16,16);tex:Create();if not tex:IsCreated()then error("render-texture-unavailable")end
  cam.targetTexture=tex;cam.aspect=16/9;cam:Render();cam.targetTexture=nil
 end)
 destroy(obj)
 if not ok then if tex then tex:Release();destroy(tex)end;L.captureErrors[tag]=tostring(why);return false,tostring(why)end
 L.captureErrors[tag]=nil;L.frames[tag]=tex;return true
end

local function rect(go,ax,ay,x,y,w,h)
 local r=go:GetComponent(typeof(U.RectTransform))
 r.anchorMin=V2(ax,ay);r.anchorMax=V2(ax,ay);r.pivot=V2(.5,.5);r.anchoredPosition=V2(x,y);r.sizeDelta=V2(w,h);return r
end
local function stretch(go)
 local t=go:GetComponent(typeof(U.RectTransform));t.anchorMin=V2.zero;t.anchorMax=V2.one;t.offsetMin=V2.zero;t.offsetMax=V2.zero
end
local function image(parent,name,col,raw)
 local go=U.GameObject(name)
 local g=go:AddComponent(raw and typeof(U.UI.RawImage)or typeof(U.UI.Image))
 go.transform:SetParent(parent.transform,false);g.color=col;g.raycastTarget=false;return go,g
end
local function label(parent,name,x,y,w,h,size,ink)
 local go=U.GameObject(name);local g=go:AddComponent(typeof(U.UI.Text));go.transform:SetParent(parent.transform,false)
 rect(go,.5,.5,x,y,w,h);g.raycastTarget=false;g.font=L.font;g.fontSize=size;g.alignment=U.TextAnchor.MiddleCenter
 g.horizontalOverflow=U.HorizontalWrapMode.Wrap;g.verticalOverflow=U.VerticalWrapMode.Truncate;g.color=ink;return g
end
local function buildUI()
 local fs=U.Resources.FindObjectsOfTypeAll(typeof(U.Font))
 for i=0,fs.Length-1 do if fs[i].name=="NotoSansSC-Medium"then L.font=fs[i];break end end
 local root=U.GameObject("丽娃星图 · 河西食堂结局界面");L.ui=root
 local canvas=root:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.ScreenSpaceOverlay;canvas.sortingOrder=86
 local scaler=root:AddComponent(typeof(U.UI.CanvasScaler));scaler.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize;scaler.referenceResolution=V2(1600,900);scaler.matchWidthOrHeight=.5
 root:AddComponent(typeof(U.UI.GraphicRaycaster))
 L.orderButton=image(root,"窗口点餐",C(.95,.79,.47,.98))
 rect(L.orderButton,.5,0,0,132,226,67)
 local graphic=L.orderButton:GetComponent(typeof(U.UI.Image));graphic.raycastTarget=true
 local button=L.orderButton:AddComponent(typeof(U.UI.Button));button.targetGraphic=graphic
 label(L.orderButton,"点餐按钮文字",0,0,204,62,28,C(.17,.23,.25,1)).text="点餐"
 button.onClick:AddListener(function()RequestInteract()end)
 L.orderButton:SetActive(false)
 L.photo,L.photoImage=image(root,"四幕校园留影",C.white,true);stretch(L.photo)
 L.photo:SetActive(false)
 L.hint=image(root,"窗边午餐 · 互动提示",C(.075,.22,.29,.9));rect(L.hint,.5,0,0,56,560,54)
 L.hintText=label(L.hint,"食堂指引",0,0,534,47,22,C(.99,.94,.75,1))
 L.bubble=image(root,"河西食堂对白气泡",C(.97,.985,1,.96));rect(L.bubble,.5,0,0,130,680,99)
 L.bubbleText=label(L.bubble,"点餐与告别对白",37,-7,557,72,25,C(.075,.21,.27,1))
 L.group=L.bubble:AddComponent(typeof(U.CanvasGroup));L.bubble:SetActive(false)
 L.fade,L.wash=image(root,"窗上映出的柔光",C(.73,.87,.94,0));stretch(L.fade)
 L.endCard=image(root,"河西食堂 · 最终谢幕",C(.055,.164,.218,.95));stretch(L.endCard)
 L.endGroup=L.endCard:AddComponent(typeof(U.CanvasGroup));L.endCard:SetActive(false)
 L.stars={};for i=1,24 do
  local x=(i*347%1440)-720;local y=(i*197%790)-395
  if math.abs(x)>290 or math.abs(y)>180 then
   local star=label(L.endCard,"谢幕星点",x,y,34,38,10+(i%4)*3,C(.91,.77,.44,1));star.text="✦";L.stars[#L.stars+1]={t=star,seed=i,x=x,y=y}
  end
 end
 local gold=C(1,.83,.49,1)
 label(L.endCard,"丽娃星图标题",0,85,750,135,77,gold).text="《丽娃星图》"
 label(L.endCard,"谢幕结语",0,-17,710,60,30,C(.92,.97,1,1)).text="今日旅程，圆满结束！"
 label(L.endCard,"结束",0,-95,520,45,22,gold).text="THE END"
end
local function hint(text)
 L.hint:SetActive(text~=nil);if text then L.hintText.text=text end
end
local function speak(who,text,duration)
 gameAudio("Duck",math.min(duration or 1.5,2))
 L.lines[#L.lines+1]={speaker=who,text=text};L.lineTime=L.time;L.lineDuration=duration or 2.3
 L.bubble:SetActive(true);L.bubbleText.text=text
 if L.host.skin and L.host.skin.StyleSpeech then L.host.skin.StyleSpeech(L.bubble,L.bubbleText,who)end
end
local function speechTick()
 if L.bubble.activeSelf and L.lineTime then local age=L.time-L.lineTime
  L.group.alpha=sat(age/.15)*sat((L.lineDuration-age)/.2)
  local v=.96+.04*ease(age/.16)+.012*math.sin(sat(age/.28)*math.pi)
  L.bubble.transform.localScale=V.one*v;if age>=L.lineDuration then L.bubble:SetActive(false)end
 end
end
local roomCenter=V(75.8199,79.609,178.3286)
local roomU,roomV=V(.253817,0,-.967252),V(.967252,0,.253817)
local function indoorPoint(where)
 local d=where-roomCenter
 local function limit(n,a,b)return math.max(a,math.min(b,n))end
 -- Camera stays on the dining-room side of the glazed front and away from
 -- the kitchen wall. Working in the real rotated building frame also keeps
 -- the interpolated path inside the same convex interior.
 return roomCenter+roomU*limit(d.x*roomU.x+d.z*roomU.z,-27.0,27.2)+
  roomV*limit(d.x*roomV.x+d.z*roomV.z,-8.95,9.45)+V.up*limit(d.y,.42,4.38)
end
local function cameraShot(where,look,fov,dt)
 local base=L.base or CS.DouyinCameraService.GetCamera();if not base then return end
 where=indoorPoint(where)
 if not L.camera then
  local obj=U.GameObject("窗边午餐 · 剧情镜头");local cam=obj:AddComponent(typeof(U.Camera));cam:CopyFrom(base);cam.depth=base.depth+20
  cam.nearClipPlane=.07;cam.farClipPlane=68
  if math.floor(cam.cullingMask/536870912)%2==1 then cam.cullingMask=cam.cullingMask-536870912 end
  obj.transform.position=where;obj.transform.rotation=Q.LookRotation(look-where,V.up)
  L.camera=cam;L.base=base;L.outsideMask=base.cullingMask; base.cullingMask=0
 end
 local cam=L.camera;local k=1-math.exp(-dt*5.5)
 cam.transform.position=V.Lerp(cam.transform.position,where,k)
 cam.transform.rotation=Q.Slerp(cam.transform.rotation,Q.LookRotation(look-cam.transform.position,V.up),k)
 cam.fieldOfView=cam.fieldOfView+(fov-cam.fieldOfView)*k
 if L.host.SetCamera then L.host.SetCamera(cam)end
end
local function insideWalkCamera(p,dt,bringingFood)
 local cam=CS.DouyinCameraService.GetCamera();if not cam then return end
 local h=(CS.DouyinCameraService.GetYaw()or 0)*math.pi/180
 local forward=V(math.sin(h),0,math.cos(h));local side=V(forward.z,0,-forward.x)
 local head=p+V.up*1.03
 local pos=head-forward*(bringingFood and 2.75 or 3.35)+V.up*(bringingFood and .68 or .83)+side*.34
 local look=head+forward*.62
 cameraShot(pos,look,bringingFood and 56 or 60,dt)
end
local function hideOldHUD()
 if not U.Resources then return end
 local names={["丽娃星图 · 第一段提示"]=true,["丽娃星图 · 第一段跑酷界面"]=true,
  ["丽娃星图 · 第二段清新界面"]=true,["丽娃星图 · 第三段星光水战界面"]=true,["丽娃星图 · 第四段星光巡航界面"]=true}
 L.oldCanvases={}
 local cv=U.Resources.FindObjectsOfTypeAll(typeof(U.Canvas))
 for i=0,cv.Length-1 do local c=cv[i]
  if names[c.gameObject.name] and c.gameObject.scene:IsValid() and c.enabled then
   c.enabled=false;L.oldCanvases[#L.oldCanvases+1]=c
  end
 end
end
local function releaseCamera()
 if L.camera then
  if L.base and L.outsideMask~=nil then L.base.cullingMask=L.outsideMask end
  destroy(L.camera.gameObject);L.camera=nil;L.base=nil;L.outsideMask=nil
  if L.host.SetCamera then L.host.SetCamera(nil)end
 end
end
local function keepTrayNonSolid()
 -- The world importer can attach its mesh collider after the template first becomes visible.
 -- A raised tray moves with the wrists and must never depenetrate the player's capsule.
 if not L.tray then return end
 if L.time>=(L.trayScanAt or 0)then
  L.traySolids=L.tray:GetComponentsInChildren(typeof(U.Collider),true)
  L.trayScanAt=L.time+.20
 end
 if L.traySolids then
  for i=0,L.traySolids.Length-1 do local c=L.traySolids[i]
   if c and not c:IsNull() and c.enabled then c.enabled=false end
  end
 end
end
local function putTray(where,q)
 keepTrayNonSolid()
 L.tray.transform.position=where;L.tray.transform.rotation=q
end
local function yaw(d)return U.Mathf.Atan2(d.x,d.z)*U.Mathf.Rad2Deg end
local function guideHint(goal,message,p)
 local d=horizontal(p,goal)
 if d<2 then hint(message);return true end
 local h=CS.DouyinCameraService.GetYaw()or 0
 local a=(yaw(goal-p)-h+180)%360-180
 local direction=math.abs(a)<32 and "↑"or math.abs(a)>151 and "↓"or a<0 and "←"or "→"
 hint(string.format("%s   %s   %.0f m",direction,message,d));return false
end
local function aisleHint(p,path,message)
 if horizontal(p,path[#path])<2 then return guideHint(path[#path],message,p)end
 local i=L.aisleIndex or 1
 while i<#path and horizontal(p,path[i])<2.3 do i=i+1 end
 -- Players remain free to take another open aisle and approach the end directly.
 if i<#path and horizontal(p,path[#path])<horizontal(path[i],path[#path])-1 then i=i+1 end
 L.aisleIndex=i;guideHint(path[i],message,p);return false
end
local function auntPose(reach)
 for name,j in pairs(L.arms or {})do
  local a=name=="arm_R"and -47 or name=="arm_L"and -36 or name=="forearm_R"and -43 or name=="forearm_L"and -38 or 6
  j.t.localRotation=j.rest*Q.AngleAxis(a*reach+math.sin(L.time*1.8)*1.4,j.axis)
 end
end
local function makeLines()
 local shader=U.Shader.Find("Sprites/Default");if not shader then return end
 L.lineMat=U.Material(shader);L.tools={}
 for i=1,2 do
  local go=U.GameObject("餐具 · 乌木筷 "..i);go.transform:SetParent(L.tray.transform,true)
  local line=go:AddComponent(typeof(U.LineRenderer));line.useWorldSpace=true;line.sharedMaterial=L.lineMat;line.positionCount=2
  line.startWidth=.008;line.endWidth=.003;line.numCapVertices=3;line.startColor=C(.31,.17,.085,1);line.endColor=C(.61,.37,.17,1)
  L.tools[#L.tools+1]=line
 end
 L.steam={}
 for i=1,3 do local g=U.GameObject("热菜 · 蒸汽");g.transform:SetParent(L.tray.transform,false)
  local l=g:AddComponent(typeof(U.LineRenderer));l.useWorldSpace=false;l.sharedMaterial=L.lineMat;l.positionCount=9
  l.startWidth=.011;l.endWidth=.004;l.numCapVertices=3;L.steam[i]=l
 end
end
local function utensilsOnTray()
 for i,line in ipairs(L.tools or {})do
  local x=.101+(i-1.5)*.012
  line.useWorldSpace=false
  line:SetPosition(0,V(x,.025,-.073));line:SetPosition(1,V(x,.027,.080))
 end
end

local function foodFX()
 for i,line in ipairs(L.steam or {})do
  local k=(L.time*.46+i/3)%1;local f=math.sin(k*math.pi)
  line.startColor=C(1,.962,.88,.15*f);line.endColor=C(1,.99,.94,0)
  for n=0,8 do
   local u=n/8
   line:SetPosition(n,V((i-2)*.035+math.sin(u*5+k*6+i)*.013,.070+k*.07+u*.14,.024))
  end
 end
 local first=L.phase=="FIRST_BITE"
 local kind=first and "first" or L.phase=="FEAST"and L.step
 local item=L.bites and L.bites[kind]
 if not item then
  L.actions.PlaceLunchGrip(nil,0)
  utensilsOnTray()
  return
 end
 local leg=kind=="leg"
 local begin=leg and 2.35 or kind=="greens"and 5.2 or 0
 local u=sat((L.age-begin)/(leg and 2.85 or 2.35))
 local from=item.parent:TransformPoint(item.p)
 local mouth=L.actions.GetLunchMouth()
 local lift=ease((u-.17)/.37)
 local release=ease((u-.72)/.21)
 local tip=V.Lerp(from,mouth,lift)+V.up*(.025*math.sin(lift*math.pi))
 local newReach=(tip-L.actions.GetLunchShoulder()).normalized
 local length=.136
 local wrist=tip-newReach*length
 local weight=ease(u/.16)*(1-release)
 local chew=ease((u-.56)/.07)*(1-ease((u-.83)/.14))
 local function grip(hand)
  local d=tip-hand
  if d.sqrMagnitude<.00001 then d=facing end
  local edge=hand+d.normalized*length
  for i,line in ipairs(L.tools or {})do
   local gap=right*((i-1.5)*.009)
   line.useWorldSpace=true
   line:SetPosition(0,hand+gap);line:SetPosition(1,edge+gap*.34)
  end
  if not item.finished then
   local engaged=ease((u-.14)/.08)
   item.t.position=V.Lerp(from,edge,engaged)
   if u>=.20 and not item.soundedLift then item.soundedLift=true;gameAudio("Sound","sticks",edge)end
   if u>=.52 and (edge-mouth).magnitude<.043 and not item.touched then
    item.touched=true;L.mouthContacts=L.mouthContacts+1;L.lastMouthError=(edge-mouth).magnitude
    gameAudio("Sound","bite",mouth)
   end
   local shrink=ease((u-.57)/.16)
   item.t.localScale=item.scale*(1-shrink)
   if shrink>=.99 then
    item.finished=true;L.portionsFinished=L.portionsFinished+1;item.t.gameObject:SetActive(false)
   end
  end
 end
 if u>=.93 then L.actions.PlaceLunchGrip(nil,0);utensilsOnTray()
 else L.actions.PlaceLunchGrip(wrist,weight,grip,chew) end
end

local function receivingShelf()
 if L.pickupShelf then return end
 local o=U.GameObject("河西食堂 · 浅木取餐托台")
 o.transform.position=A.shelf
 o.transform.rotation=Q.LookRotation(facing,V.up)
 L.pickupShelf=o
 local shader=U.Shader.Find("Universal Render Pipeline/Lit") or U.Shader.Find("Standard")
 local function trim(name,size,at,color,solid)
  local part=U.GameObject.CreatePrimitive(U.PrimitiveType.Cube)
  part.name=name;part.transform:SetParent(o.transform,false)
  part.transform.localScale=size;part.transform.localPosition=at
  part:GetComponent(typeof(U.BoxCollider)).enabled=solid
  if shader and not shader:IsNull()then
   local mat=U.Material(shader);mat.color=color
   part:GetComponent(typeof(U.Renderer)).sharedMaterial=mat
   L.shelfMats=L.shelfMats or {};L.shelfMats[#L.shelfMats+1]=mat
  end
 end
 trim("浅木托面",V(.75,.053,.51),V(0,-.027,.043),C(.76,.53,.32,1),true)
 trim("手扶圆边饰条",V(.748,.021,.027),V(0,-.033,-.216),C(.84,.63,.42,1),false)
 for _,side in ipairs({-1,1})do
  trim("深色承托",V(.038,.124,.31),V(side*.30,-.103,.118),C(.17,.19,.19,1),false)
 end
end

local function moveLunchFacing(dt)
 L.actor.rotation=Q.Slerp(L.actor.rotation,Q.LookRotation(facing,V.up),1-math.exp(-dt*18))
end

local function advanceOrder(actor,dt)
 moveLunchFacing(dt)
 local p=actor.position
 local eye=A.shelf-facing*.82+right*1.60+V.up*.77
 cameraShot(eye,V.Lerp(A.shelf+V.up*.11,p+V.up*.43,.55),48,dt)
 local reach=ease((L.age-.09)/.27)
 local transfer=ease((L.age-.34)/.53)
 local target,heading=L.actions.GetLunchCarryFrame()
 L.pickupTravel=(target-A.takeout).magnitude
 putTray(V.Lerp(A.takeout,target,transfer)+V.up*(.031*math.sin(transfer*math.pi)),
  Q.Slerp(Q.LookRotation(facing,V.up),heading,transfer))
 L.actions.SetLunchTray(L.tray,false,reach)
 if L.age>=.96 then
  phase("CARRY");L.aisleIndex=1;L.servings=L.servings+1
  L.actions.SetLunchPose("carry");L.actions.SetLunchTray(L.tray,true,1)
  L.actions.LockForLunch(false)
 end
end

local function takeSeat(actor)
 L.autoSeats=L.autoSeats+1
 phase("PLACE");L.seatStart=actor.position;L.seatApproach=horizontal(L.seatStart,A.seat)
 L.tableQ=Q.LookRotation(facing,V.up);L.handoff=nil
 L.actions.LockForLunch(true);L.actions.SetLunchPose("place");hint(nil)
end

local function canCollectMeal(p)
 if not L.tray or L.error or not L.actions.GetState().grounded then return false end
 local delta=p-A.pickup
 return math.abs(V.Dot(delta,right))<.22 and math.abs(V.Dot(delta,facing))<.18 and math.abs(p.y-A.pickup.y)<.22
end

function RequestInteract()
 if not L.actions or not L.actor or L.actions.GetState().paused or not L.actions.GetState().grounded then return false end
 local p=L.actor.position
 if L.phase=="COUNTER"and canCollectMeal(p) then
  L.orderButton:SetActive(false)
  L.pickupDistance=horizontal(p,A.takeout)
  L.actions.LockForLunch(true);L.actions.SetLunchPose("receive")
  phase("ORDER");L.orders=L.orders+1;hint(nil);speak("aunt","来，拿稳咯！",1.05)
  return true
 end
 return false
end
local function lunchMusic()
 if gameAudio("Present")then return end
 if L.music then return end
 local all=U.Resources.FindObjectsOfTypeAll(typeof(U.AudioClip));local calm,ending
 for i=0,all.Length-1 do if all[i].name=="Liva Star Map calm"then calm=all[i]elseif all[i].name=="Liva Star Map ending"then ending=all[i]end end
 if not calm then return end
 L.music=L.ui:AddComponent(typeof(U.AudioSource));L.music.playOnAwake=false;L.music.spatialBlend=0
 L.music.volume=0;L.music.loop=true;L.music.clip=calm;L.music.pitch=.86;L.music:Play();L.chime=ending
end
local function film(dt)
 local t=L.age;local scene=L.phase
 L.companion=L.companion or (mealScope and mealScope:GetScript("campus-route-v5.lua"))
 if L.companion and not L.companionReady then
  local companionSeat=A.table+(A.table-A.seat)
  companionSeat.y=A.seat.y+.02
  L.companionReady=L.companion.SeatCompanion(companionSeat,-facing,A.table+facing*.288+right*.024)
 end
 if L.companionReady then L.companion.TickMeal(scene,t)end
 local settle=scene=="PLACE"and ease((t-.14)/.52)or 1
 local seat=A.seat+V.up*(.103+(scene=="PLACE"and .025*math.sin(settle*math.pi)or 0))
 L.actions.SetLunchSeat(seat,settle)
 local framed=A.table+V.up*.365
 local medium=A.table+right*3.06-facing*.26+V.up*.95
 if scene~="END"then
  moveLunchFacing(dt)
  cameraShot(medium,framed,49,dt)
 end
 if scene=="PLACE"then
  if t<.66 then
   L.actions.SetLunchTray(L.tray,true,1)
  else
   if not L.handoff then L.handoff=L.tray.transform.position;L.handoffQ=L.tray.transform.rotation end
   local place=ease((t-.66)/.44)
   L.actions.SetLunchTray(L.tray,false,1-ease((t-1.00)/.23))
   putTray(V.Lerp(L.handoff,A.onTable,place)+V.up*(.025*math.sin(place*math.pi)),Q.Slerp(L.handoffQ,L.tableQ,place))
  end
  if t>=1.32 then
   L.actions.SetLunchTray(nil,false,0)
   phase("FIRST_BITE");L.actions.SetLunchPose("rice")
  end
 elseif scene=="FIRST_BITE"then
  if t>=2.35 then phase("FEAST")end
 elseif scene=="FEAST"then
  local kind=t<2.35 and "rice"or t<5.2 and "leg"or "greens"
  if kind~=L.step then L.step=kind;L.actions.SetLunchPose(kind)end
  if t>=7.65 then phase("FULL");L.actions.SetLunchPose("full")end
 elseif scene=="FULL"then
  if t>=1.05 then phase("FAREWELL");L.actions.SetLunchPose("farewell");speak("flower","呼～今天的校园冒险就到这里啦！",2.75)end
 elseif scene=="FAREWELL"then
  if t>=3.05 and not L.step then L.step=1;speak("flower","仔仔，下次还一起跑酷、一起吃饭！",3.05)end
  L.wash.color=C(.80,.91,.96,ease((t-6.1)/1.3))
  if t>=7.45 then phase("END");L.endCard:SetActive(true);if L.music and L.chime then L.music:PlayOneShot(L.chime,.7)end end
 elseif scene=="END"then
  L.endGroup.alpha=ease(t/.8)
  for _,q in ipairs(L.stars)do q.t.color=C(1,.85,.55,.48+.3*math.sin(t*1.1+q.seed))
   q.t.rectTransform.anchoredPosition=V2(q.x,q.y+4*math.sin(t*.54+q.seed))
  end
 end
end
function TickEnding(dt,actor,guide,actions,fourth,host)
 if not actor or not guide or not actions or not fourth or not fourth.GetState().complete then return false end
 if actions.GetState().paused then return L.phase~="LOCKED"end
 L.actor=actor;L.actions=actions;L.guide=guide;L.host=host or {};dt=math.min(.10,math.max(0,dt));L.time=L.time+dt;L.age=L.age+dt
 local p=actor.position;local interact=U.Input.GetKeyDown(U.KeyCode.E)
 if L.phase=="LOCKED"then
  if fourth.GetState().age<1.15 then return false end
  if not L.ui then buildUI()end
  phase("DOOR")
 end
 if L.phase=="DOOR"then
  guideHint(A.door,"前往河西食堂入口",p)
  local inside=(p.x-A.door.x)*facing.x+(p.z-A.door.z)*facing.z
  if inside>.45 and inside<43 and math.abs(p.y-A.door.y)<1.15 and horizontal(p,A.door)<7 then
   fourth.DismissResult();hideOldHUD();phase("COUNTER");speak("flower","呼～折腾了这么久，终于可以吃饭啦！",2.65)
  end
 elseif L.phase=="COUNTER"then
  insideWalkCamera(p,dt,false)
  if not L.tray and L.time>=(L.retry or 0)then
   L.retry=L.time+2;local ok,why=prepareModels();L.error=why;if ok then receivingShelf();makeLines()end
  end
  local canOrder=canCollectMeal(p)
  if canOrder then hint(nil)
  elseif horizontal(p,A.pickup)<1.75 then guideHint(A.pickup,"再靠近一点，走到浅木取餐台前",p)
  else aisleHint(p,toCounter,"前往精选套餐窗口")end
  if L.orderButton.activeSelf~=canOrder then L.orderButton:SetActive(canOrder)end
  if canOrder and interact then RequestInteract()end
 elseif L.phase=="ORDER"then advanceOrder(actor,dt)
 elseif L.phase=="CARRY"then
  insideWalkCamera(p,dt,true)
  aisleHint(p,toChair,"端餐靠近窗边空座，即可入座")
  local rel=p-A.seat
  local side=math.abs(V.Dot(rel,right))
  local atSeat=side>=.19 and side<.59 and math.abs(V.Dot(rel,facing)+.037)<.18
  if atSeat and math.abs(p.y-A.aisle.y)<.55 and actions.GetState().grounded then takeSeat(actor)end
 else
  if not L.musicTried then L.musicTried=true;lunchMusic()end
  if L.music then
   local goal=L.phase=="MEMORY"and .24 or L.phase=="END"and .06 or .15
   L.music.volume=L.music.volume+(goal-L.music.volume)*(1-math.exp(-dt*2))
  end
  film(dt)
 end
 if L.aunt and L.phase~="ORDER"then auntPose(0)end
 if L.model and fourth.GetDiningService then
  L.dining=L.dining or fourth.GetDiningService()
  if L.dining then
   if not L.populationReady and L.time>=(L.populationRetry or 0)then
    L.populationRetry=L.time+2
    L.populationReady,L.populationError=L.dining.InitializeDining(self.transform,at,L.studentMeal or L.model.transform)
   end
   if L.populationReady then L.dining.TickDining(dt,L.camera and L.camera.transform.position or p)end
  end
 end
 if L.tray then keepTrayNonSolid();foodFX()end
 speechTick();return true
end
function GetEndingState()
 local n=0;for _ in pairs(L.frames)do n=n+1 end
 return {phase=L.phase,age=L.age,active=L.phase~="LOCKED",complete=L.phase=="END",error=L.error,
  shot=L.phase,lines=L.lines,shots=L.shots,orders=L.orders,servings=L.servings,memoryFrames=n,captureErrors=L.captureErrors,
  mealAttached=L.tray~=nil,auntAttached=L.aunt~=nil,auntSource=L.auntSource,
  pickupDistance=L.pickupDistance,pickupTravel=L.pickupTravel,seatApproach=L.seatApproach,seat=(function()
  if not L.seatStart then return nil end
  return {x=L.seatStart.x,y=L.seatStart.y,z=L.seatStart.z}
 end)(),autoSeats=L.autoSeats,mouthContacts=L.mouthContacts,portionsFinished=L.portionsFinished,lastMouthError=L.lastMouthError,
  dining=L.dining and L.dining.GetDiningState()or nil,diningError=L.populationError,
  camera=L.camera and {x=L.camera.transform.position.x,y=L.camera.transform.position.y,z=L.camera.transform.position.z}or nil}
end
function OnDestroy()
 if L.dining then L.dining.DisposeDining()end
 for _,c in ipairs(L.oldCanvases or {})do if c then c.enabled=true end end
 if L.actions and L.phase~="LOCKED"then L.actions.LockForLunch(false);L.actions.SetLunchPose(nil)end
 destroy(L.pickupShelf);for _,mat in ipairs(L.shelfMats or {})do destroy(mat)end
 releaseCamera();destroy(L.aunt);destroy(L.tray);destroy(L.ui);destroy(L.lineMat)
 for _,tex in pairs(L.frames)do tex:Release();destroy(tex)end;L.frames={}
 for _,l in ipairs(lamps) do U.Object.Destroy(l.gameObject) end
 lamps={};initialized=false
end
