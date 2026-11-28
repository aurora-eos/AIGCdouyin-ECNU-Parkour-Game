---@id a302ec81-24c2-42b3-ab44-b04715ad9ee2
---@sourceScriptId 1a90b74c-520a-41c9-ad48-bc0256f0bb81
---@referenceName campus-first-segment.lua
-- 定稿校门序章与01→12→02；仅扩展至群贤堂，不开发后续区域。
---@displayName 校门异变与群贤堂第一段
---@start
---@var AwakeningEffect:UnityEngine.GameObject=nil
---@name 校园星光异变
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@var RouteGuideEffect:UnityEngine.GameObject=nil
---@name 校园路线方向指引
---@refFrom asset
---@assetCategory Effect
---@dataType Prefab
---@end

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
local RuntimeScope=require("official.core.runtime_scope")
local Logger=require("official.core.logger")
local scope,scopeError=RuntimeScope.from(self)
local logger=Logger.create("campus-first-segment")
local s={ready=false,phase="WELCOME",elapsed=0,phaseAge=0,collected=false,waypoint=1,
 effects={},history={},distance=0,guideReady=false,error="",effectStarts=0,pickups=0,
 collectedReaction=false,arrived=false,started=false,reached={},groundVerified=0,
 introFinished=false,introStep=1,lawnReached=false,qunxianJumpDone=false,presentationRunning=false}

-- These are existing navigation anchors/edges from putuo-navigation.json.
-- The existing prefix is retained. The extension follows existing forecourt paving and central steps only.
local route={{id="gate",name="01 校门 · 穿过校门",x=-22.7,z=7.55,r=1.65,height=.28},{id="lawn",name="12 大草坪 · 星光跑道",x=-32,z=7.55,r=2.35,height=0.33}}

local intro={line1="欢迎来到华东师范大学！",line2="仔仔，走到金光下的圈里，再点大跳。"}

local function distance(a,b) local x,z=a.x-b.x,a.z-b.z;return math.sqrt(x*x+z*z) end
local function transition(phase)
 s.history[#s.history+1]={phase=phase,time=s.elapsed}
 s.phase=phase;s.phaseAge=0;gameAudio("Phase","gate",phase,s.actor and s.actor.position)
end
local function toast(t) s.notice=t;s.noticeUntil=s.elapsed+2.5 end
local function ownCollider(c)
 if s.actions and s.actions.OwnsCollider(c) then return true end
 local t=c.transform
 return (s.actor and (t==s.actor.gameObject.transform or t:IsChildOf(s.actor.gameObject.transform)))
  or (s.guide and (t==s.guide.t or t:IsChildOf(s.guide.t)))
  or (t.parent==nil and t.name=="Player(Clone)" and distance(t.position,s.actor.position)<.3)
end
local function groundAt(p)
 local hits=U.Physics.RaycastAll(p+V3(0,.50,0),V3.down,1.5,-1,U.QueryTriggerInteraction.Ignore)
 local best=nil
 for i=0,hits.Length-1 do
  local h=hits[i]
  if not ownCollider(h.collider) and h.normal.y>.7 and (not best or h.point.y>best) then best=h.point.y end
 end
 return best
end
local function releaseGuide()
 if s.direction then s.direction:Release();s.direction=nil end
 s.guideReady=false
end
local function releaseEffects()
 for _,h in ipairs(s.effects) do h:Release() end
 s.effects={}
 if s.presentation then pcall(s.presentation.Finish)end
 s.presentationRunning=false
end
local function font()
 local fonts=U.Resources.FindObjectsOfTypeAll(typeof(U.Font));local fallback=nil
 for i=0,fonts.Length-1 do
  local f=fonts[i]
  if f.name=="NotoSansSC-Medium" then return f end
  if f.name=="DouyinSansBold" then fallback=f end
 end
 return fallback
end
local function rect(t,ax,ay,x,y,w,h)
 t.anchorMin=U.Vector2(ax,ay);t.anchorMax=U.Vector2(ax,ay)
 t.pivot=U.Vector2(0,1);t.anchoredPosition=U.Vector2(x,y);t.sizeDelta=U.Vector2(w,h)
end
local function hideUnusedPreviewChat()
 if not s.previewChat then
  local layer=U.GameObject.Find("ObserverNotHideLayer")
  local t=layer and layer.transform:Find("BottomLeft/chat")
  if t then s.previewChat={object=t.gameObject,active=t.gameObject.activeSelf}end
 end
 if s.previewChat then pcall(function()s.previewChat.object:SetActive(false)end)end
end
local function makeHUD()
 hideUnusedPreviewChat()
 if s.hud then return true end
 local f=font();if not f then return false end
 local o=U.GameObject("丽娃星图 · 第一段提示")
 local c=o:AddComponent(typeof(U.Canvas));c.renderMode=U.RenderMode.ScreenSpaceOverlay;c.sortingOrder=60
 local scaler=o:AddComponent(typeof(U.UI.CanvasScaler))
 scaler.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize
 scaler.referenceResolution=U.Vector2(1920,1080);scaler.matchWidthOrHeight=.5
 local card=U.GameObject("第一段任务卡")
 local bg=card:AddComponent(typeof(U.UI.Image));bg.color=U.Color(.97,.985,.95,.95);bg.raycastTarget=false
 card.transform:SetParent(o.transform,false);rect(card:GetComponent(typeof(U.RectTransform)),0,1,24,-105,426,112)
 local function label(name,x,y,w,h,size,col)
  local a=U.GameObject(name);local t=a:AddComponent(typeof(U.UI.Text))
  a.transform:SetParent(card.transform,false);rect(a:GetComponent(typeof(U.RectTransform)),0,1,x,y,w,h)
  t.font=f;t.fontSize=size;t.color=col;t.alignment=U.TextAnchor.UpperLeft
  t.raycastTarget=false;t.verticalOverflow=U.VerticalWrapMode.Overflow
  return t
 end
 s.hud={root=o,card=card,title=label("段落",18,-12,450,30,22,U.Color(.09,.28,.26,1)),
  objective=label("当前目标",18,-50,450,44,18,U.Color(.13,.31,.31,1)),
  progress=label("状态",18,-85,395,22,15,U.Color(.50,.34,.14,1)),
  controls=label("操作",18,-133,452,22,14,U.Color(.28,.39,.37,1))}
 local note=U.GameObject("第一段 · 简短状态提示")
 local bgNote=note:AddComponent(typeof(U.UI.Image));bgNote.color=U.Color(.10,.26,.27,.90);bgNote.raycastTarget=false
 note.transform:SetParent(o.transform,false)
 local noteRect=note:GetComponent(typeof(U.RectTransform));rect(noteRect,.5,0,0,94,820,50);noteRect.pivot=U.Vector2(.5,1)
 local nt=U.GameObject("提示文字");local nl=nt:AddComponent(typeof(U.UI.Text));nt.transform:SetParent(note.transform,false)
 rect(nt:GetComponent(typeof(U.RectTransform)),0,1,14,-10,792,32)
 nl.font=f;nl.fontSize=19;nl.color=U.Color(1,.98,.88,1);nl.alignment=U.TextAnchor.MiddleCenter;nl.raycastTarget=false
 s.hud.notice={root=note,label=nl,group=note:AddComponent(typeof(U.CanvasGroup))}
 s.hud.notice.group.blocksRaycasts=false;note:SetActive(false)
 s.hud.title.text="丽娃星图 · 校门序章"
 if U.Application.isMobilePlatform then
  o:AddComponent(typeof(U.UI.GraphicRaycaster))
  local control=U.GameObject("暂停或继续")
  local graphic=control:AddComponent(typeof(U.UI.Image));graphic.color=U.Color(.075,.22,.29,.90)
  control.transform:SetParent(o.transform,false)
  rect(control:GetComponent(typeof(U.RectTransform)),.5,1,-65,-40,130,54)
  local text=label("暂停",0,0,130,54,25,U.Color(1,.98,.88,1))
  text.transform:SetParent(control.transform,false)
  rect(text.rectTransform,0,1,0,0,130,54);text.alignment=U.TextAnchor.MiddleCenter;text.text="暂停"
  local button=control:AddComponent(typeof(U.UI.Button));button.targetGraphic=graphic
  button.onClick:AddListener(function()
   if s.actions then
    local paused=s.actions.SetPaused(not s.actions.GetState().paused)
    text.text=paused and "继续" or "暂停"
   end
  end)
 end
 return true
end
-- All mascot speech uses this short-lived head-anchored bubble.
-- Task directions are a separate system and never carry mascot dialogue.
function Say(text,duration,speaker)
 text=tostring(text)
 s.speech={text=text,speaker=speaker or (text:find("^远处学生") and "student" or "lion"),age=0,duration=math.max(.8,math.min(4.5,duration or 1.6))}
end
local function updateSpeech(dt)
 local h=s.hud;if not h then return end
 if not s.speechBubble then
  local o=U.GameObject("花狮娘 · 短对白气泡")
  local bg=o:AddComponent(typeof(U.UI.Image));bg.color=U.Color(1,.995,.94,1);bg.raycastTarget=false
  o.transform:SetParent(h.root.transform,false)
  local rt=o:GetComponent(typeof(U.RectTransform));rect(rt,.5,.5,0,0,470,62);rt.pivot=U.Vector2(.5,.5)
  local outline=o:AddComponent(typeof(U.UI.Outline));outline.effectColor=U.Color(.46,.31,.12,.85);outline.effectDistance=U.Vector2(1.4,-1.4)
  local group=o:AddComponent(typeof(U.CanvasGroup));group.blocksRaycasts=false;group.interactable=false
  local t=U.GameObject("短对白");local label=t:AddComponent(typeof(U.UI.Text));t.transform:SetParent(o.transform,false)
  rect(t:GetComponent(typeof(U.RectTransform)),0,1,74,-10,392,48)
  label.font=font();label.fontSize=22;label.color=U.Color(.24,.23,.16,1);label.alignment=U.TextAnchor.MiddleCenter;label.raycastTarget=false
  local tail=U.GameObject("气泡指向");local ti=tail:AddComponent(typeof(U.UI.Image));ti.color=bg.color;ti.raycastTarget=false
  tail.transform:SetParent(o.transform,false);local tr=tail:GetComponent(typeof(U.RectTransform));rect(tr,.5,0,-6,5,12,12);tr.localRotation=U.Quaternion.Euler(0,0,45)
  s.speechBubble={root=o,rt=rt,label=label,textRect=t:GetComponent(typeof(U.RectTransform)),group=group};o:SetActive(false)
 end
 local b=s.speechBubble;local line=s.speech
 if not line then b.root:SetActive(false);return end
 line.age=line.age+dt
 if line.age>=line.duration then s.speech=nil;b.root:SetActive(false);return end
 local effectCamera=s.presentation and s.presentation.GetCamera()
 local camera=effectCamera or s.speechCamera or CS.DouyinCameraService.GetCamera() or U.Camera.main
 if not camera then b.root:SetActive(false);return end
 local anchor=not s.collected and s.openingGuide and s.openingGuide.GetOpeningSpeechAnchor()
 local screen=camera:WorldToScreenPoint(anchor or s.guide.t.position+V3(0,1.92,0))
 if screen.z<=0 then b.root:SetActive(false);return end
 local factor=h.root:GetComponent(typeof(U.Canvas)).scaleFactor
 local x=(screen.x-U.Screen.width*.5)/factor;local y=(screen.y-U.Screen.height*.5)/factor+38
 local half=U.Screen.width*.5/factor
 if b.line~=line or b.half~=half then
  b.label.text=line.text
   if s.skin and not s.speechStyleFailed then
    local ok,why=pcall(s.skin.StyleSpeech,b.root,b.label,line.speaker,math.min(575,half*1.48))
    if not ok then s.speechStyleFailed=true;logger:warnOnce("speech-style",tostring(why)) end
   end
   b.line=line;b.half=half
 end
 local width=b.rt.sizeDelta.x
 local enter=math.min(1,line.age/.21)
 local scale=1-.12*(1-enter)^2+.038*math.sin(enter*math.pi)
 b.rt.localScale=V3(scale,scale,1)
 local edge=width*.5+12
 local top=U.Screen.height*.5/factor-b.rt.sizeDelta.y*.5-10
 b.rt.anchoredPosition=U.Vector2(math.max(-half+edge,math.min(half-edge,x)),math.max(-top,math.min(top,y)))
 b.group.alpha=math.min(1,line.age/.08,(line.duration-line.age)/.14);b.root:SetActive(true)
end

local function updateIntro()
 if not s.hud or s.introFinished then return end
 if s.elapsed>=.65 and not s.welcomed then
  s.welcomed=true
  s.actions.WinkOnce()
 end
 if s.elapsed>=2.35 and not s.replyShown then
  s.replyShown=true;s.introStep=2;Say(intro.line2,3.3)
 end
 if s.elapsed>=5.8 then s.introFinished=true;s.introStep=3 end
end
local function countdown(dt)
 local h=s.hud
 if not h.count then
  local obj=U.GameObject("星光起跑倒数")
  local label=obj:AddComponent(typeof(U.UI.Text))
  obj.transform:SetParent(h.root.transform,false)
  local tr=obj:GetComponent(typeof(U.RectTransform));rect(tr,.5,.59,0,0,490,214);tr.pivot=U.Vector2(.5,.5)
  label.font=font();label.fontSize=130;label.fontStyle=U.FontStyle.Bold;label.alignment=U.TextAnchor.MiddleCenter
  label.raycastTarget=false;h.count={obj=obj,label=label,tr=tr}
  if s.skin then s.skin.StyleCountdown(label)end
  s.beats=scope:GetScript("campus-stage-three-audio.lua")
  if s.beats then s.beats.Initialize(s.guide.t)end
 end
 local age=s.elapsed-s.countStart;local n=math.min(3,math.floor(age));local go=n==3
 if n~=s.lastBeat then
  s.lastBeat=n;h.count.label.text=go and "GO!" or tostring(3-n)
  h.count.label.color=go and U.Color(1,.85,.40,1) or U.Color(.83,.96,1,1)
  if not gameAudio("Sound",go and "go" or "count",s.actor.position)and s.beats then s.beats.Play(go and "heal" or "hit",s.actor.position)end
  if go then
   s.actions.EndTraversal(true)
   s.stage.Awaken();transition("RUN_SEGMENT")
   local f=s.forward
   if RouteGuideEffect then
    local e=Effect.create(self,RouteGuideEffect,s.actor.position+f*2.4+V3(0,.12,0),{scale=1.1})
    if e then s.goBurst=e end
   end
  end
 end
 local frac=age-n;local k=1+.14*math.exp(-frac*7)*math.cos(8*frac)
 h.count.tr.localScale=V3(k,k,1)
 if go and frac>=.58 then
  h.count.obj:SetActive(false);s.countStart=nil
  if s.goBurst then s.goBurst:Release();s.goBurst=nil end
 end
end
local function recall()
 if not s.lunch or s.elapsed<(s.nextRecall or 0)then return end
 s.nextRecall=s.elapsed+.36;s.memories=s.memories or {}
 local tag
 if (not s.memories.discs or not s.padLearned) and s.stage then
  local v=s.stage.GetState()
  if v.phase=="ASCENT" then
   if v.checkpointIndex>=1 and not s.memories.discs then tag="discs"end
   if s.skin and v.checkpointIndex==1 then s.skin.OfferActionCue("moving_pad",v.ascentRetries)
   elseif s.skin and v.checkpointIndex>=2 and not s.padLearned then s.skin.CompleteActionCue("moving_pad");s.padLearned=true end
  end
 end
 if not tag and not s.memories.rooftop and s.secondStage then
  local v=s.secondStage.GetState();if v.active and v.mode=="FLIGHT" and v.index==9 and v.parachute and v.parachute.deployed then tag="rooftop"end
 end
 if not tag and (not s.memories.boss or not s.memories.river_spirit) and s.thirdStage and s.thirdStage.HasStarted()then
  local v=s.thirdStage.GetState()
  if not s.memories.boss and v.phase=="BATTLE" and v.age>2 then tag="boss"
  elseif not s.memories.river_spirit and v.riverSpiritVisible and ((v.phase=="RIVER_SPIRIT" and v.hugHold>.10) or (v.phase=="FRAGMENT" and v.age>.45)) then tag="river_spirit"end
 end
 if not tag and not s.memories.stadium and s.fourthStage then
  local v=s.fourthStage.GetState();if v.phase=="CRUISE" and v.core and (v.core.cameraWeight or 0)>.75 then tag="stadium"end
 end
 if tag then s.memories[tag]=s.lunch.CaptureMemory(tag,s.speechCamera)end
end
function IsIntroFinished()return s.introFinished==true end

local function updateHUD()
 if not makeHUD() then return end
 local h=s.hud
 if s.stage and s.stage.HasStarted() then
  h.card:SetActive(false);h.notice.root:SetActive(false);return
 end
 h.card:SetActive(true)
 if h.notice then
  local remaining=(s.noticeUntil or 0)-s.elapsed
  h.notice.root:SetActive(remaining>0)
  if remaining>0 then h.notice.label.text=s.notice or "";h.notice.group.alpha=math.min(1,remaining/.18)end
 end
 h.controls.gameObject:SetActive(false)
 if s.phase=="WELCOME" then
  h.objective.text="跟着花狮娘的指引，走向校门里的金色光圈。"
 elseif s.phase=="JUMP_TUTORIAL" then
  local close=s.shardWorld and distance(s.actor.position,s.shardWorld)<1.36
  h.objective.text=close and "到啦！按「↑ 大跳」触碰星图碎片。" or "朝花狮娘指的金色光圈前进。"
 elseif s.phase=="ANOMALY" then
  h.objective.text="星光正在唤醒校园……"
 elseif s.phase=="PREPARING_RUN" then
  h.objective.text="正在准备前方的星光跑道。"
 elseif s.phase=="RUN_SEGMENT" then
  h.title.text=s.lawnReached and "第一段 · 群贤堂：穿梭建筑，跳跃前行" or "第一段 · 奔跑加速，感受开阔"
  local q=route[s.waypoint]
  local p=s.actor.position
  local bearing=U.Mathf.Atan2(q.world.x-p.x,q.world.z-p.z)*U.Mathf.Rad2Deg
  local turn=(bearing-(CS.DouyinCameraService.GetYaw() or bearing)+180)%360-180
  local side=turn>=0 and "右" or "左"
  local angle=math.abs(turn)
  local direction=angle<22.5 and "前方" or angle<67.5 and side.."前方" or angle<112.5 and side.."侧" or angle<157.5 and side.."后方" or "后方"
  local goal=s.lawnReached and "沿星光路线进入02群贤堂。" or "正在自动前往12号草坪，欣赏校园并准备跳跃。"
  if q.requiresJump and not s.qunxianJumpDone then goal="群贤堂台阶：按 Space 普通跳跃前行。" end
  h.objective.text=goal.."\n"..direction.." "..math.floor(distance(p,q.world)+.5).."米 · "..q.name
 elseif s.phase=="ARRIVED" then
  h.title.text="第一段完成 · 02 群贤堂"
  h.objective.text="已完成校门→大草坪→群贤堂。\n本段在这里结束，后续路线尚未开放。"
 end
 h.progress.text=s.collected and "开场碎片　1 / 1" or "开场碎片　0 / 1"
end

local function disableModelWriters(model)
 local cs=model:GetComponentsInChildren(typeof(U.Collider),true)
 for i=0,cs.Length-1 do cs[i].enabled=false end
 local legacy=model:GetComponentsInChildren(typeof(U.Animation),true)
 for i=0,legacy.Length-1 do legacy[i]:Stop();legacy[i].enabled=false end
 local animators=model:GetComponentsInChildren(typeof(U.Animator),true)
 for i=0,animators.Length-1 do animators[i].enabled=false end
end
local function makeShard(template)
 local pivot=U.GameObject("校门首块金蓝星图碎片 · 唯一拾取物")
 pivot.transform:SetParent(self.transform,true)
 local copy=U.Object.Instantiate(template.gameObject,pivot.transform)
 copy.name="金蓝星图碎片模型";copy:SetActive(true);disableModelWriters(copy)
 local rs=copy:GetComponentsInChildren(typeof(U.Renderer),true)
 if rs.Length==0 then U.Object.Destroy(pivot);return false end
 local b=rs[0].bounds
 for i=1,rs.Length-1 do b:Encapsulate(rs[i].bounds) end
 local size=math.max(b.size.x,b.size.y,b.size.z)
 if size<.0001 then U.Object.Destroy(pivot);return false end
 copy.transform.localScale=copy.transform.localScale*(.55/size)
 b=rs[0].bounds;for i=1,rs.Length-1 do b:Encapsulate(rs[i].bounds) end
 copy.transform.position=copy.transform.position+(pivot.transform.position-b.center)
 local takeoff=s.start+s.forward*5.5
 s.shardGround=groundAt(takeoff) or (takeoff.y-.22)
 s.shardHalfHeight=math.min(.30,b.extents.y)
 s.shard=pivot;s.shardModel=copy
 s.shardWorld=V3(takeoff.x,s.shardGround+1.45,takeoff.z)
 pivot.transform.position=s.shardWorld
 return true
end
local function startAnomaly(p)
 if s.skin then s.skin.CompleteActionCue("first_jump")end
 s.collected=true;s.introFinished=true;s.speech=nil;s.pickups=s.pickups+1;s.pickupAt=s.elapsed
 s.shard:SetActive(false);s.effectStarts=s.effectStarts+1
 transition("ANOMALY")
 toast("获得开场星图碎片！校园星光正在苏醒……")
 s.effectLocations={p,p+s.forward*7,p+s.forward*13+V3(-s.forward.z,0,s.forward.x)*3.5}
 s.effectCreated={}
 if s.presentation then
  local origin=V3(p.x,groundAt(p) or p.y,p.z)
  local ok,why=pcall(s.presentation.Begin,origin,s.forward,s.shardWorld,route[#route].world,V3(193,89.67,158.8))
  s.presentationRunning=ok and why==true
  if not ok then s.presentationError=tostring(why)end
 end
end
local function ensureDirection(p)
 if s.phase~="RUN_SEGMENT" then return end
 local q=route[s.waypoint];if not q then return end
 if s.directionIndex~=s.waypoint then releaseGuide();s.directionIndex=s.waypoint end
 local goal=q.world
 local from=s.waypoint>1 and route[s.waypoint-1].world or s.start
 local direction=V3(goal.x-from.x,0,goal.z-from.z).normalized
 local along=math.max(0,math.min(distance(from,goal),U.Vector3.Dot(p-from,direction)+5))
 local location=from+direction*along+V3(0,.08,0)
 if not s.direction and RouteGuideEffect~=nil then
  -- Place an arrow on the existing path ahead, never a traversable platform.
  local h,reason=Effect.create(self,RouteGuideEffect,location,
   {rotation=U.Quaternion.LookRotation(direction,V3.up),scale=.68})
  if h then s.direction=h;s.guideReady=h:IsReady() else s.guideError=tostring(reason) end
 elseif s.direction then
  s.guideReady=s.direction:IsReady()
  local go=s.direction:GetGameObject()
  if go then go.transform.position=location end
 end
end
local function handleTouchJump()
 if s.fourthStage and s.fourthStage.HasStarted() and not s.fourthStage.IsComplete() then
  return s.fourthStage.Eject()
 end
 if s.thirdStage and s.thirdStage.OwnsRescue() then return s.thirdStage.RequestJump(true) end
 if s.secondStage and s.secondStage.StartCurrent() then return true end
 return s.actions.RequestJump(true)
end

local function initialize(a,guide,template)
 if not scope then s.error=tostring(scopeError);return false end
 local actions=scope:GetScript("flower-lion-actions.lua")
 if not actions or not actions.IsReady() or not template then return false end
 s.actions=actions;s.actor=a;s.guide=guide;s.start=a.position
 actions.SetTouchJumpHandler(handleTouchJump)
 s.presentation=scope:GetScript("campus-anomaly-presentation.lua")
 local yaw=CS.DouyinCameraService.GetYaw()
 -- Existing opening faces outward; its opposite points through the gate.
 s.forward=V3.right;s.start=V3(144.59,78.93,120.45)
 s.initialJumps=actions.GetState().jumps
 for _,q in ipairs(route) do
  local at=self.transform:TransformPoint(V3(-q.x,q.height or .055,-q.z))
  local y=groundAt(at)
  if y then if not q.height then at.y=y+.055 end;s.groundVerified=s.groundVerified+1 end
  q.world=at
 end
 if not makeShard(template) then return false end
 s.ready=true;s.previous=a.position
 makeHUD();updateHUD();Say(intro.line1,2.15)
 return true
end

function GetOpeningTarget()return s.shardWorld,s.collected end

function Tick(a,guide,openingFinished,template,activeCamera,openingGuide)
 s.openingGuide=openingGuide
 if activeCamera or not s.stage or not s.stage.HasStarted()then s.speechCamera=activeCamera end
 if not s.ready and not initialize(a,guide,template) then return false end
 local state=s.actions.GetState()
 if s.skin then
  local portraitGuide=(not U.Application.isMobilePlatform or s.introFinished) and guide.t or nil
  local ok,why=pcall(s.skin.TickCampusUI,math.min(.1,U.Time.unscaledDeltaTime),portraitGuide)
  if not ok then
   logger:warnOnce("ui-skin",tostring(why));s.skin=nil;s.skinFailed=true
  end
 end
 if state.paused then return true end
 local dt=math.min(.1,math.max(0,U.Time.deltaTime));s.elapsed=s.elapsed+dt;s.phaseAge=s.phaseAge+dt
 if not s.skin and not s.skinFailed then s.skin=scope:GetScript("campus-starlight-polish.lua")end
 if s.skin and s.hud and not s.hintBound then
  s.hintBound=true
  local ok,why=pcall(s.skin.AttachActionCues,s.hud.root,s.hud.title.font)
  if not ok then logger:warnOnce("action-cues",tostring(why)) end
 end
 if not s.lunch then s.lunch=scope:GetScript("campus-hexi-interior.lua")end

 updateIntro()
 if s.countStart then
  if s.beats then s.beats.Tick(dt)end
  countdown(dt)
 end
 if openingFinished and not s.followInitialized then
  local camera=CS.DouyinCameraService.GetCamera()
  if camera then
   camera.fieldOfView=58
   local ok,why=pcall(function()CS.DouyinCameraService.SetDistance(5.2)end)
   if not ok then logger:warnOnce("follow-distance",tostring(why)) end
   s.followInitialized=true
  end
 end
 updateSpeech(dt)
 local p=a.position
 if not s.stage then s.stage=scope:GetScript("campus-stage-one.lua") end
 if s.stage and s.collected then
  if not s.stage.GetState().ready and s.elapsed>=(s.nextStageCheck or 0) then
   local warmup={}
   -- Preserve all 24 original road-star IDs and their one-point value.
   for j=1,24 do warmup[#warmup+1]=V3.Lerp(route[1].world,route[#route].world,j/25)end
   local shard=s.shardWorld;local entrance={V3(shard.x,route[1].world.y,shard.z),route[1].world,route[#route].world}
   local context={Say=Say,ClearSpeech=function()s.speech=nil end,SetCamera=function(c)s.speechCamera=c end,
    effect=AwakeningEffect,energy=s.presentation and s.presentation.GetEnergyEffectReferences(),entrancePath=entrance}
   local ok,ready=pcall(s.stage.Initialize,a,guide,s.actions,context,warmup)
   if not ok then
    s.stageInitError=tostring(ready);logger:warnOnce("stage-one-init",s.stageInitError)
   end
   if not ok or not ready then
    s.nextStageCheck=s.elapsed+(U.Application.isMobilePlatform and .07 or .25)
   end
  end
  s.stage.Tick(dt)
 end
 if not s.secondStage then s.secondStage=scope:GetScript("campus-stage-two.lua")end
 if s.secondStage then
  local needsRooftop=s.stage and s.stage.GetState().ready and s.phase=="STAGE_ONE"
  if needsRooftop and not s.secondStage.GetState().ready then
   s.secondStage.Initialize(a,guide,s.actions,s.stage,{Say=Say,
    SetCamera=function(c)s.speechCamera=c end,GetOpeningFragmentCount=function()return s.collected and 1 or 0 end})
  end
  if s.secondStage.GetState().ready then s.stage.SetSecondStageAvailable(true);s.secondStage.Tick(dt)end
 end
 if not s.thirdStage then s.thirdStage=scope:GetScript("campus-stage-three.lua")end
 if s.thirdStage and s.thirdStage.HasStarted()then
  s.thirdStage.Tick(dt)
  if not s.fourthStage then s.fourthStage=scope:GetScript("campus-stage-four.lua")end
  if s.fourthStage then
   if not s.fourthStage.IsReady() and s.elapsed>=(s.fourthAttemptAt or 0)then
    local ctx=s.thirdStage.GetFollowupContext()
    if ctx then
     s.fourthAttemptAt=s.elapsed+1
     local called,ok,why=pcall(s.fourthStage.Initialize,ctx)
     s.fourthError=called and not ok and tostring(why)or not called and tostring(ok)or nil
    end
   end
   if s.fourthStage.IsReady() then
    s.fourthStage.Tick(dt)
    if s.fourthStage.IsComplete() and s.lunch then
     s.lunchHost=s.lunchHost or {Say=Say,SetCamera=function(c)s.speechCamera=c end,skin=s.skin}
     s.inEnding=s.lunch.TickEnding(dt,a,guide,s.actions,s.fourthStage,s.lunchHost)
     if s.inEnding then
      s.hud.card:SetActive(false);s.hud.notice.root:SetActive(false)
      return true
     end
    end
   end
  end
 end
 recall()
 s.distance=s.distance+distance(p,s.previous);s.previous=p
 if not s.collected then
  disableModelWriters(s.shardModel)
  s.shard.transform.position=s.shardWorld+V3(0,.065*math.sin(s.elapsed*1.7),0)
  s.shard.transform.rotation=U.Quaternion.Euler(0,s.elapsed*36,0)
 end
 if s.phase=="WELCOME" and s.introFinished and openingFinished and s.skin then s.skin.OfferActionCue("walk",0)end
 if s.phase=="WELCOME" and openingFinished and distance(p,s.start)>.30 then
  if s.skin then s.skin.CompleteActionCue("walk")end
  s.started=true;transition("JUMP_TUTORIAL")
 end
 if s.phase=="JUMP_TUTORIAL" then
  local center=s.shard.transform.position
  if s.skin and distance(p,center)<5.8 then s.skin.OfferActionCue("first_jump",0)end
  local inAir=p.y>s.shardGround+.22
   and ((state.jumps>s.initialJumps and not state.grounded) or state.verticalSpeed>.45)
  if inAir and distance(p,center)<1.25 then
   local ok,headY=pcall(function()
    local head=a:GetBoneTransform(U.HumanBodyBones.Head)
    return head and head.position.y
   end)
   local reach=(ok and tonumber(headY) or (p.y+.53))+.17
   local edge=s.shardHalfHeight+.07
   if reach>=center.y-edge and p.y<=center.y+edge then startAnomaly(p)end
  end
 elseif s.phase=="ANOMALY" then
  if s.presentationRunning then
   local ok,why=pcall(s.presentation.Tick,s.phaseAge)
   if not ok then s.presentationError=tostring(why);pcall(s.presentation.Finish);s.presentationRunning=false end
  end
  if not s.presentationRunning and s.phaseAge<3.6 and s.elapsed>=(s.effectRetryAt or 0) then
   s.effectRetryAt=s.elapsed+.15
   for i,at in ipairs(s.effectLocations or {}) do
    if not s.effectCreated[i] and AwakeningEffect~=nil then
     local h,reason=Effect.create(self,AwakeningEffect,at,{scale=i==1 and 1.35 or 2.0})
     if h then s.effects[#s.effects+1]=h;s.effectCreated[i]=true;s.effectError=nil
     else s.effectError=tostring(reason) end
    end
   end
  end
  if not s.collectedReaction and state.grounded then
   s.collectedReaction=s.actions.PlayCollection("prologue_gate") == true
  end
  if s.phaseAge>=3.9 and not s.effectsStopping then
   s.effectsStopping=true;for _,h in ipairs(s.effects) do h:Stop(false) end
   if s.presentationRunning then s.presentation.StopEmission()end
  end
  if s.phaseAge>=5 then
   releaseEffects();s.anomalyDuration=s.elapsed-s.pickupAt
   transition("PREPARING_RUN")
  end
 elseif s.phase=="PREPARING_RUN" then
  local stage=s.stage and s.stage.GetState()
  if stage and stage.ready then
   s.actions.BeginTraversal("cinematic");s.actions.SetTraversalMotion(0,0,nil)
   s.actions.SetTraversalPose("ReadyRun")
   transition("COUNTDOWN");s.countStart=s.elapsed;countdown(0)
  elseif s.phaseAge>2 and not s.runLoadNotice then
   s.runLoadNotice=true
   toast(stage and stage.buildFailure and ("星光跑道加载失败 · "..stage.buildFailure) or "星光跑道正在加载，请稍候。")
  end
 elseif s.phase=="RUN_SEGMENT" then
  local q=route[s.waypoint]
  local auto=s.stage and s.stage.GetState()
  local close=(distance(p,q.world)<q.r or q.id=="gate"and auto and auto.roadPassedGate)and math.abs(p.y-q.world.y)<.75
  if close then
   if q.id=="lawn" then
    if s.stage and s.stage.Begin() then
     s.lawnReached=true;s.lawnArrivalAt=s.elapsed;releaseGuide();transition("STAGE_ONE")
    end
   else s.reached[#s.reached+1]=q.id;s.waypoint=s.waypoint+1 end
  end
  ensureDirection(p)
 elseif s.phase=="STAGE_ONE" then
  releaseGuide()
  local stage=s.stage and s.stage.GetState()
  if stage and stage.complete then s.arrived=true;s.arrivalAt=s.arrivalAt or s.elapsed end
 end
 if s.elapsed>=(s.nextUI or 0) then s.nextUI=s.elapsed+.12;updateHUD() end
 return true
end

function LateTick()
 if s.presentationRunning and s.presentation then
  local ok,why=pcall(s.presentation.LateTick)
  if not ok then s.presentationError=tostring(why);pcall(s.presentation.Finish);s.presentationRunning=false end
 end
end
function GetSegmentState()
 local q=route[s.waypoint]
 local point=q and q.world
 local shard=s.shard and s.shard.transform.position
 local p=s.actor and s.actor.position
 local stage=s.stage and s.stage.GetState()
 local second=s.secondStage and s.secondStage.GetState()
 local secondBrief=second and {ready=second.ready,active=second.active,mode=second.mode,index=second.index,complete=second.complete,score=second.score,fragmentCollected=second.fragmentCollected,error=second.error}
 return {countdownBeat=s.lastBeat,ending=s.lunch and s.lunch.GetEndingState(),stage=stage,secondStage=secondBrief,thirdStage=s.thirdStage and s.thirdStage.GetState(),fourthStage=s.fourthStage and s.fourthStage.GetState(),fourthError=s.fourthError,ready=s.ready,error=s.error,stageInitError=s.stageInitError,phase=s.phase,phaseAge=s.phaseAge,collected=s.collected,
  pickups=s.pickups,formalOpeningFragments=1,additionalFormalFragments=second and second.fragmentCollected and 1 or 0,effectStarts=s.effectStarts,
  effectInstances=#s.effects+(s.presentationRunning and s.presentation.GetState().ownedEffects or 0),effectError=s.effectError,anomalyDuration=s.anomalyDuration,
  presentation=s.presentation and s.presentation.GetState(),presentationError=s.presentationError,
  collectedReaction=s.collectedReaction,waypoint=s.waypoint,waypoints=#route,
  nextId=q and q.id,nextName=q and q.name,nextPoint=point and {x=point.x,y=point.y,z=point.z},
  shardPoint=shard and {x=shard.x,y=shard.y,z=shard.z},
  guideReady=s.guideReady,guideError=s.guideError,groundVerified=s.groundVerified,
  elapsed=s.elapsed,distance=s.distance,arrived=s.arrived,reached=s.reached,
  hud=s.hud~=nil,speechActive=s.speech~=nil,speechVisible=s.speechBubble and s.speechBubble.root.activeSelf or false,
  speechText=s.speech and s.speech.text or nil,speechRemaining=s.speech and math.max(0,s.speech.duration-s.speech.age) or 0,
  position=p and {x=p.x,y=p.y,z=p.z},
  nextStage={node="04",name="河东食堂楼顶",previewOnly=true},stopAt="02楼顶",introFinished=s.introFinished,introStep=s.introStep,lawnReached=s.lawnReached,qunxianJumpDone=s.qunxianJumpDone,
  canonicalRouteVersion="4.0-stage1-complete",canonicalFinish="02楼顶"}
end
function GetRouteConfiguration()
 if s.fourthStage and s.fourthStage.HasStarted()then return s.fourthStage.GetRouteConfiguration()end
 if s.thirdStage and s.thirdStage.HasStarted()then return s.thirdStage.GetRouteConfiguration()end
 if s.secondStage and s.secondStage.GetState().active then return s.secondStage.GetRouteConfiguration()end
 local out={}
 for _,q in ipairs(route) do out[#out+1]={id=q.id,name=q.name,x=q.x,z=q.z,requiresJump=q.requiresJump or false,finish=q.finish or false} end
 return {segment="01→12→02楼顶",points=out,source="existing campus roads and surveyed lawn, real Qunxian roof",canonicalVersion="4.0-stage1-complete",stopAt="02楼顶",nextStage={node="04",target="河东食堂楼顶",previewOnly=true},additionalFragments={}}
end
function OwnsTraversalRescue()
 return s.fourthStage and s.fourthStage.OwnsRescue()or s.thirdStage and s.thirdStage.OwnsRescue()or s.secondStage and s.secondStage.OwnsRescue()or s.stage and s.stage.OwnsRescue()or false
end
function OnDestroy()
 if s.goBurst then s.goBurst:Release();s.goBurst=nil end
 if s.fourthStage then s.fourthStage.OnDestroy()end
 if s.thirdStage then s.thirdStage.OnDestroy()end
 if s.secondStage then s.secondStage.OnDestroy()end
 if s.previewChat then pcall(function()s.previewChat.object:SetActive(s.previewChat.active)end);s.previewChat=nil end
 if s.stage then s.stage.OnDestroy()end
 releaseGuide();releaseEffects()
 if s.shard then U.Object.Destroy(s.shard);s.shard=nil end
 if s.hud then U.Object.Destroy(s.hud.root);s.hud=nil end
 s.ready=false
end
