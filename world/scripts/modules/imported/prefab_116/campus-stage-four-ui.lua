---@id d6b17062-11da-4e83-97d8-b2bc4bdc4744
---@sourceScriptId 7203a170-e86e-4379-978a-31e2387ad15a
---@referenceName campus-stage-four-ui.lua
---@displayName 星光战机校园巡航界面
-- Presentation only: three real buttons dispatch intentions, never move or reward the player.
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
local V2=U.Vector2
local s={ready=false,callbacks={},listeners={},clicks={},error="",updates=0,dismissed=false,startPending=false,ejectPending=false}
local col={glass=U.Color(.045,.145,.205,.90),paper=U.Color(.965,.985,.97,.96),ink=U.Color(.055,.19,.25,1),
 white=U.Color(.97,.985,.96,1),muted=U.Color(.67,.82,.88,1),blue=U.Color(.35,.79,.96,1),gold=U.Color(1,.80,.34,1),line=U.Color(.40,.76,.88,.50)}
local function number(v,otherwise)return type(v)=="number"and v==v and v~=math.huge and v~=-math.huge and v or otherwise end
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function textValue(t,value)if t and t.text~=value then t.text=value end end
local function visible(o,on)if o and o.activeSelf~=on then o:SetActive(on)end end
local function rect(t,ax,ay,x,y,w,h)
 t.anchorMin=V2(ax,ay);t.anchorMax=V2(ax,ay);t.pivot=V2(0,1);t.anchoredPosition=V2(x,y);t.sizeDelta=V2(w,h)
end
local function font()
 local fonts=U.Resources.FindObjectsOfTypeAll(typeof(U.Font))
 for i=0,fonts.Length-1 do if fonts[i].name=="NotoSansSC-Medium"then return fonts[i]end end
 return nil
end
local function dispatch(name)
 local fn=s.callbacks[name];if type(fn)~="function"then s.error="stage4-ui-callback-unbound:"..name;return false end
 s.clicks[name]=(s.clicks[name]or 0)+1
 local ok,result,reason=pcall(fn)
 if not ok then s.error="stage4-ui-callback-error:"..name..":"..tostring(result);return false end
 return result~=false,reason
end
local function panel(name,parent,ax,ay,x,y,w,h,color,raycast)
 local o=U.GameObject(name);local im=o:AddComponent(typeof(U.UI.Image));im.sprite=s.sprite;im.color=color or col.glass;im.raycastTarget=raycast==true
 o.transform:SetParent(parent.transform,false);rect(o:GetComponent(typeof(U.RectTransform)),ax,ay,x,y,w,h);return o,im
end
local function text(name,parent,x,y,w,h,size,color,value,center)
 local o=U.GameObject(name);local t=o:AddComponent(typeof(U.UI.Text));o.transform:SetParent(parent.transform,false)
 rect(o:GetComponent(typeof(U.RectTransform)),0,1,x,y,w,math.max(h,math.ceil(size*1.6)));t.font=s.font;t.fontSize=size;t.color=color or col.white
 t.raycastTarget=false;t.horizontalOverflow=U.HorizontalWrapMode.Wrap;t.verticalOverflow=U.VerticalWrapMode.Truncate
 t.alignment=center and U.TextAnchor.MiddleCenter or U.TextAnchor.UpperLeft;t.text=value or "";return t
end
local function frame(parent,w,h,paper)
 local line=paper and U.Color(.83,.65,.27,.7)or col.line
 panel("上沿细纹",parent,0,1,0,0,w,1.5,line);panel("下沿细纹",parent,0,1,0,-h+1.5,w,1.5,line)
 panel("左沿细纹",parent,0,1,0,0,1.5,h,line);panel("右沿细纹",parent,0,1,w-1.5,0,1.5,h,line)
 panel("金色短沿",parent,0,1,15,0,58,2,col.gold)
end
local function button(name,parent,x,y,w,h,caption,fn)
 local o,im=panel(name,parent,0,1,x,y,w,h,col.gold,true);frame(o,w,h,true)
 local b=o:AddComponent(typeof(U.UI.Button));b.targetGraphic=im;gameAudio("WireButton",b);b.onClick:AddListener(fn);s.listeners[#s.listeners+1]={event=b.onClick,fn=fn}
 local label=text("按钮文字",o,8,-3,w-16,h-6,21,col.ink,caption,true)
 return {object=o,button=b,label=label}
end
local function build()
 s.font=font();if not s.font then error("stage4-ui-font-unavailable")end
 local white=U.Texture2D.whiteTexture;s.sprite=U.Sprite.Create(white,U.Rect(0,0,white.width,white.height),V2(.5,.5),100)
 s.root=U.GameObject("丽娃星图 · 第四段星光巡航界面")
 local canvas=s.root:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.ScreenSpaceOverlay;canvas.sortingOrder=70
 local scaler=s.root:AddComponent(typeof(U.UI.CanvasScaler));scaler.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize
 scaler.referenceResolution=V2(1920,1080);scaler.matchWidthOrHeight=.5;s.root:AddComponent(typeof(U.UI.GraphicRaycaster))

 -- Only this lower strip appears while stage three's completion is still present.
 s.offer=panel("汀穗的星光战机礼物",s.root,.5,0,-350,158,700,112);frame(s.offer,700,112)
 text("领取标题",s.offer,22,-15,418,32,24,col.white,"星光战机 · 校园巡航")
 text("领取简述",s.offer,22,-59,418,31,17,col.muted,"自动前进。W 升、S 降，A/D 左右；摇杆同向。")
 s.start=button("领取星光战机",s.offer,456,-28,220,54,"E · 领取战机",function()
  if s.startPending then return end
  if dispatch("start")then s.startPending=true;s.dismissed=false end
 end)
 s.route=panel("第四段航线与目标",s.root,0,1,30,-104,404,124);frame(s.route,404,124)
 panel("航线细蓝边",s.route,0,1,0,0,4,124,col.blue)
 s.title=text("巡航地点",s.route,18,-12,280,30,23,col.white,"第四段 · 星光校园巡航")
 s.speed=text("巡航速度",s.route,300,-14,86,25,17,col.blue,"",true)
 s.goal=text("当前飞行目标",s.route,18,-45,368,28,18,col.muted)
 local bg=panel("航程底纹",s.route,0,1,18,-84,368,6,U.Color(.025,.09,.13,.95))
 local bar,fill=panel("航程星纹",bg,0,1,0,0,368,6,col.blue);fill.type=U.UI.Image.Type.Filled
 fill.fillMethod=U.UI.Image.FillMethod.Horizontal;fill.fillOrigin=U.UI.Image.OriginHorizontal.Left;fill.fillAmount=0;s.progressFill=fill
 s.progress=text("航程百分比",s.route,18,-94,368,23,14,col.muted,"",false)
 s.economy=panel("飞行收集与可用星光",s.root,1,1,-330,-30,300,160);frame(s.economy,300,160)
 s.score=text("本段普通星光",s.economy,18,-13,264,31,23,col.gold)
 s.total=text("累计成绩",s.economy,18,-55,264,25,18,col.white)
 s.balance=text("可用余额",s.economy,18,-90,264,27,20,col.blue)
 s.fragments=text("正式星图进度",s.economy,18,-127,264,25,17,col.muted)
 s.noticePanel=panel("巡航及时反馈",s.root,0,1,30,-244,404,68);frame(s.noticePanel,404,68)
 s.notice=text("反馈文字",s.noticePanel,16,-12,372,45,18,col.white)

 s.ejectPanel=panel("主动跳机准备",s.root,.5,0,-350,305,700,143);frame(s.ejectPanel,700,143)
 text("安全等待",s.ejectPanel,20,-12,660,30,22,col.white,"安全悬停中 · 准备好再跳",true)
 s.eject=button("主动跳机",s.ejectPanel,142,-66,416,56,"Space · 主动跳机",function()
  if s.ejectPending then return end
  if dispatch("eject")then s.ejectPending=true end
 end)

 s.result=panel("第四段河西食堂门口结算",s.root,1,0,-500,406,470,330,col.paper);frame(s.result,470,330,true)
 panel("结算金沿",s.result,0,1,0,0,5,330,col.gold)
 text("第四段完成",s.result,24,-20,422,40,30,col.ink,"第四段完成！")
 text("河西食堂门口",s.result,24,-76,422,31,23,col.ink,"河西食堂门口 · 自由活动")
 s.resultStats=text("本段记录",s.result,24,-125,422,117,20,col.ink)
 s.dismiss=button("收起第四段结算",s.result,24,-265,422,43,"收起结算，继续逛逛",function()
  if dispatch("dismiss")then s.dismissed=true;visible(s.result,false)end
 end)
 s.panels={s.offer,s.route,s.economy,s.noticePanel,s.ejectPanel,s.result}
 for _,o in ipairs(s.panels)do visible(o,false)end
end
function Initialize(callbacks)
 s.callbacks=callbacks or s.callbacks
 if s.ready then return true,nil end
 local ok,why=pcall(build)
 if not ok then local e=tostring(why);OnDestroy();s.error="stage4-ui-build:"..e;return false,s.error end
 s.ready=true;s.error="";return true,nil
end
local function duration(seconds)
 seconds=math.floor(math.max(0,number(seconds,0)));return string.format("%02d:%02d",math.floor(seconds/60),seconds%60)
end
local flightGoals={GIFT="等候汀穗的星光礼物。",BOARDING="准备登上星光战机。",TAKEOFF="自动起飞，随后可手动升降。",
 CRUISE="穿过星环，飞向共青场。",STADIUM="俯瞰共青场。",APPROACH="接近河西食堂。",HOLD="已到河西食堂上空。",EJECT="向食堂门前平稳降落。"}
function UpdateUI(v)
 if not s.ready then return false,"not_initialized"end
 v=v or {};s.view=v;s.updates=s.updates+1
 local flying=v.active==true;local complete=v.complete==true;local offer=v.available==true and not flying and not complete
 local hud=flying and not complete
 local eject=hud and v.canEject==true
 local phase=string.upper(tostring(v.phase or ""))
 local scenic=phase=="STADIUM"or phase=="STADIUM_SAFE"or phase=="SCENIC"or v.stadiumSafe==true
 if flying or not v.available then s.startPending=false end
 if not v.canEject then s.ejectPending=false end
 if offer then s.dismissed=false end
 visible(s.offer,offer);visible(s.route,hud);visible(s.economy,hud)
 visible(s.ejectPanel,eject);visible(s.result,complete and not s.dismissed)
 s.start.button.interactable=offer and not s.startPending;s.eject.button.interactable=eject and not s.ejectPending
 s.dismiss.button.interactable=complete and not s.dismissed
 textValue(s.start.label,s.startPending and "战机准备中…"or U.Application.isMobilePlatform and "领取战机"or "E · 领取战机")
 textValue(s.eject.label,s.ejectPending and "正在跃出驾驶舱…"or U.Application.isMobilePlatform and "跳机"or "Space · 主动跳机")
 textValue(s.title,eject and "河西食堂 · 跳机准备"or scenic and "共青场 · 安全观景"or "第四段 · 星光校园巡航")
 textValue(s.speed,string.format("%.1f m/s",math.max(0,number(v.speed,0))))
 textValue(s.goal,eject and flightGoals.HOLD or scenic and flightGoals.STADIUM or flightGoals[phase]or "沿校园航线前进。")
 local progress=clamp(number(v.progress,0),0,1);s.progressFill.fillAmount=progress
 if phase=="CRUISE" and not scenic then
  local controls=v.touchPilot and "摇杆上推升、下拉降" or "W 升 / S 降"
  textValue(s.progress,string.format("航程 %.0f%%    %s    相对航线 %+.1f m",progress*100,controls,number(v.upOffset,0)))
 else
  textValue(s.progress,string.format("航程 %.0f%%   ·   用时 %s",progress*100,duration(v.time)))
 end
 local score=math.floor(math.max(0,number(v.score,0)));local total=math.floor(math.max(0,number(v.total,0)))
 local balance=math.floor(math.max(0,number(v.balance,0)));local fragments=math.floor(clamp(number(v.fragments,0),0,3))
 textValue(s.score,"本段普通星光："..score);textValue(s.total,"累计成绩："..total)
 textValue(s.balance,"可用星光："..balance);textValue(s.fragments,"星图碎片："..fragments.." / 3")
 local note=v.notice or "";visible(s.noticePanel,hud and note~="");textValue(s.notice,note)
 textValue(s.resultStats,"普通星光："..score.."    用时："..duration(v.time).."\n累计成绩："..total.."\n可用星光："..balance.."    星图碎片："..fragments.." / 3\n可停留在食堂门口继续自由活动。")
 return true,nil
end
function GetState()
 if not s.ready then return {ready=false,error=s.error,listenerCount=#s.listeners}end
 local clicks={};for k,v in pairs(s.clicks)do clicks[k]=v end
 local buttons={}
 for name,control in pairs({start=s.start,eject=s.eject,dismiss=s.dismiss})do
  buttons[name]={nodeId=control.object:GetInstanceID(),enabled=control.button.interactable,visible=control.object.activeInHierarchy}
 end
 return {ready=s.ready,error=s.error,updates=s.updates,listenerCount=#s.listeners,clicks=clicks,buttons=buttons,
  offerVisible=s.offer.activeSelf,hudVisible=s.route.activeSelf,ejectVisible=s.ejectPanel.activeSelf,
  completeVisible=s.result.activeSelf,dismissed=s.dismissed,startPending=s.startPending,ejectPending=s.ejectPending,
  progressFill=s.progressFill.fillAmount,progressCaption=s.progress.text,phase=s.view and s.view.phase,goal=s.goal.text,shownScore=s.score.text,shownTotal=s.total.text,shownBalance=s.balance.text}
end
function OnDestroy()
 for _,r in ipairs(s.listeners)do r.event:RemoveListener(r.fn)end;s.listeners={}
 if s.root then U.Object.Destroy(s.root)end;if s.sprite then U.Object.Destroy(s.sprite)end
 s.root=nil;s.sprite=nil;s.ready=false;s.panels={};s.view=nil;s.startPending=false;s.ejectPending=false
end
