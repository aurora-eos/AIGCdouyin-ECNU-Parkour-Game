---@id cc071d2a-6647-491c-bee5-1dc3ab09fd72
---@sourceScriptId 59d075e8-25d0-47f9-b010-6d87b6bd4824
---@referenceName campus-stage-three-ui.lua
---@displayName 丽娃河冒险与星光武器商店界面
-- Native runtime UI only. All models, scores, purchases and combat belong to the controller.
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
local V2,V3=U.Vector2,U.Vector3
local s={ready=false,callbacks={},previews={},cards={},slots={},listeners={},triggers={},clicks={},updates=0,error="",holding=false}
local weapons={
 {id="pistol",name="星光水弹枪",price=0,tag="清亮连发",detail="无需弹药，持续输出。\n保持移动，稳稳命中。"},
 {id="dynamite",name="星爆炸药包",price=40,tag="延时星爆",detail="投掷后延时爆发。\n范围冲击，把握时机。"},
 {id="boomerang",name="回旋星刃",price=80,tag="往返星刃",detail="往返两段有限命中。\n来去之间，星光成刃。"},
 {id="cannon",name="丽娃星光炮",price=120,tag="蓄力一击",detail="按住蓄力，松开发射。\n凝聚星芒，强力一击。"},
}
local palette={glass=U.Color(.055,.145,.205,.90),deep=U.Color(.035,.105,.16,.96),card=U.Color(.075,.205,.285,.96),
 white=U.Color(.975,.985,.96,1),muted=U.Color(.66,.80,.86,1),blue=U.Color(.36,.78,.94,1),
 gold=U.Color(1,.79,.33,1),line=U.Color(.45,.80,.91,.42),ink=U.Color(.055,.19,.25,1),
 cream=U.Color(.96,.985,.965,.96),coral=U.Color(1,.43,.29,1)}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function number(v,fallback)return type(v)=="number"and v==v and v~=math.huge and v~=-math.huge and v or fallback end
local function value(t,v)if t and t.text~=v then t.text=v end end
local function active(o,on)if o and o.activeSelf~=on then o:SetActive(on)end end
local function rect(t,ax,ay,x,y,w,h)
 t.anchorMin=V2(ax,ay);t.anchorMax=V2(ax,ay);t.pivot=V2(0,1)
 t.anchoredPosition=V2(x,y);t.sizeDelta=V2(w,h)
end
local function font()
 local all=U.Resources.FindObjectsOfTypeAll(typeof(U.Font))
 for i=0,all.Length-1 do if all[i].name=="NotoSansSC-Medium"then return all[i]end end
 return nil
end
local function dispatch(name,arg)
 local fn=s.callbacks[name]
 if type(fn)~="function"then s.error="stage3-ui-callback-unbound:"..name;return false end
 s.clicks[name]=(s.clicks[name]or 0)+1
 local ok,result,reason=pcall(fn,arg)
 if not ok then s.error="stage3-ui-callback-error:"..name..":"..tostring(result);return false end
 return result~=false,reason
end
local function held(on)
 if s.holding==on then return end
 s.holding=on;dispatch("attack",on)
end
local function panel(name,parent,ax,ay,x,y,w,h,col,clickable)
 local o=U.GameObject(name);local im=o:AddComponent(typeof(U.UI.Image));im.sprite=s.whiteSprite
 im.color=col or palette.glass;im.raycastTarget=clickable==true
 o.transform:SetParent(parent.transform,false);rect(o:GetComponent(typeof(U.RectTransform)),ax,ay,x,y,w,h)
 return o,im
end
local function text(name,parent,x,y,w,h,size,col,caption,center)
 local o=U.GameObject(name);local t=o:AddComponent(typeof(U.UI.Text));o.transform:SetParent(parent.transform,false)
 rect(o:GetComponent(typeof(U.RectTransform)),0,1,x,y,w,math.max(h,math.ceil(size*1.6)));t.font=s.font;t.fontSize=size;t.color=col or palette.white
 t.raycastTarget=false;t.horizontalOverflow=U.HorizontalWrapMode.Wrap;t.verticalOverflow=U.VerticalWrapMode.Truncate
 t.alignment=center and U.TextAnchor.MiddleCenter or U.TextAnchor.UpperLeft;t.text=caption or "";return t
end
local function border(parent,w,h,col)
 col=col or palette.line
 panel("上沿",parent,0,1,0,0,w,1.5,col);panel("下沿",parent,0,1,0,-h+1.5,w,1.5,col)
 panel("左沿",parent,0,1,0,0,1.5,h,col);panel("右沿",parent,0,1,w-1.5,0,1.5,h,col)
end
local function button(name,parent,x,y,w,h,caption,fn,gold)
 local o,im=panel(name,parent,0,1,x,y,w,h,gold and palette.gold or U.Color(.17,.39,.49,.98),true)
 local b=o:AddComponent(typeof(U.UI.Button));b.targetGraphic=im;if fn then gameAudio("WireButton",b)end;border(o,w,h,gold and U.Color(1,.91,.62,.88)or palette.line)
 local label=text("按钮文字",o,8,-3,w-16,h-6,20,gold and palette.ink or palette.white,caption,true)
 if fn then
  b.onClick:AddListener(fn);s.listeners[#s.listeners+1]={event=b.onClick,fn=fn}
 end
 return {object=o,image=im,button=b,label=label}
end
local function rawPreview(name,parent,x,y,w,h)
 local o=U.GameObject(name);local raw=o:AddComponent(typeof(U.UI.RawImage));o.transform:SetParent(parent.transform,false)
 rect(o:GetComponent(typeof(U.RectTransform)),0,1,x,y,w,h);raw.raycastTarget=false;raw.color=U.Color.white
 o:SetActive(false);return {object=o,raw=raw,bounds={x=x,y=y,w=w,h=h}}
end
local function fillBar(name,parent,x,y,w,h,col)
 local bg=panel(name.."底",parent,0,1,x,y,w,h,U.Color(.025,.09,.13,.92))
 local o,im=panel(name.."填充",bg,0,1,0,0,w,h,col)
 im.type=U.UI.Image.Type.Filled;im.fillMethod=U.UI.Image.FillMethod.Horizontal
 im.fillOrigin=U.UI.Image.OriginHorizontal.Left;im.fillAmount=1
 return {object=bg,fill=im}
end
local function bindHold(control)
 local trigger=control.object:GetComponent(typeof(U.EventSystems.EventTrigger))or control.object:AddComponent(typeof(U.EventSystems.EventTrigger))
 local function bind(kind,fn)
  local entry=U.EventSystems.EventTrigger.Entry();entry.eventID=kind;entry.callback:AddListener(fn);trigger.triggers:Add(entry)
  s.triggers[#s.triggers+1]={trigger=trigger,entry=entry,fn=fn}
 end
 bind(U.EventSystems.EventTriggerType.PointerDown,function()if s.attackAllowed then held(true)end end)
 bind(U.EventSystems.EventTriggerType.PointerUp,function()held(false)end)
 bind(U.EventSystems.EventTriggerType.PointerExit,function()held(false)end)
end
local function fitPreview(preview,texture)
 local valid=false;local width,height=0,0
 if texture then local ok,w,h=pcall(function()return texture.width,texture.height end);if ok and w>0 and h>0 then valid=true;width=w;height=h end end
 if not valid then preview.raw.texture=nil;active(preview.object,false);return false end
 if preview.raw.texture~=texture then preview.raw.texture=texture end
 local b=preview.bounds;local scale=math.min(b.w/width,b.h/height);local w,h=width*scale,height*scale
 rect(preview.object:GetComponent(typeof(U.RectTransform)),0,1,b.x+(b.w-w)*.5,b.y-(b.h-h)*.5,w,h)
 active(preview.object,true);return true
end
local function applyPreviews()
 for _,w in ipairs(weapons)do
  local c=s.cards[w.id];if c then c.previewReady=fitPreview(c.preview,s.previews[w.id]);active(c.pending.gameObject,not c.previewReady)end
  local slot=s.slots[w.id];if slot then slot.previewReady=fitPreview(slot.preview,s.previews[w.id])end
 end
end
local function build()
 s.font=font();if not s.font then error("stage3-ui-font-unavailable")end
 local white=U.Texture2D.whiteTexture
 s.whiteSprite=U.Sprite.Create(white,U.Rect(0,0,white.width,white.height),V2(.5,.5),100)
 s.root=U.GameObject("丽娃星图 · 第三段星光水战界面")
 local canvas=s.root:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.ScreenSpaceOverlay;canvas.sortingOrder=68
 local scaler=s.root:AddComponent(typeof(U.UI.CanvasScaler));scaler.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize
 scaler.referenceResolution=V2(1920,1080);scaler.matchWidthOrHeight=.5;s.root:AddComponent(typeof(U.UI.GraphicRaycaster))
 s.canvas=canvas

 s.healthPanel=panel("生命与入水准备",s.root,0,1,28,-30,340,68,palette.glass);border(s.healthPanel,340,68)
 text("生命标签",s.healthPanel,16,-19,66,30,18,palette.muted,"生命")
 s.hearts={}
 for i=1,5 do
  local gem,im=panel("生命星格 "..i,s.healthPanel,0,1,101+(i-1)*43,-33,19,19,palette.gold)
  local tr=gem:GetComponent(typeof(U.RectTransform));tr.pivot=V2(.5,.5);tr.localRotation=U.Quaternion.Euler(0,0,45)
  s.hearts[i]=im
 end
 s.task=panel("第三段当前目标",s.root,0,1,28,-116,390,172,palette.glass);border(s.task,390,172)
 panel("目标细蓝边",s.task,0,1,0,0,4,172,palette.blue)
 s.title=text("区域标题",s.task,18,-13,354,32,23,palette.white)
 s.goal=text("目标正文",s.task,18,-53,354,103,18,palette.muted)

 s.economy=panel("累计成绩与可用余额",s.root,1,1,-322,-30,294,119,palette.glass);border(s.economy,294,119)
 text("余额标签",s.economy,18,-12,150,26,17,palette.muted,"可用星光")
 s.balance=text("可用余额",s.economy,18,-39,258,38,30,palette.gold)
 s.total=text("累计成绩",s.economy,18,-84,258,25,17,palette.white)
 s.shopEntry=button("打开星光商店",s.economy,0,-131,294,43,"星光武器商店",function()dispatch("openShop")end,false)
 s.boss=panel("丽娃星鳞兽血量",s.root,.5,1,-310,-65,620,79,palette.glass);border(s.boss,620,79)
 s.bossTitle=text("水龙名称与阶段",s.boss,18,-10,480,30,21,palette.white)
 s.bossPercent=text("生命百分比",s.boss,506,-12,96,26,18,palette.blue,"100%",true)
 s.bossBar=fillBar("水龙血量条",s.boss,18,-51,584,10,palette.blue)
 s.art=panel("资源准备状态",s.root,.5,1,-350,-158,700,45,U.Color(.055,.145,.205,.90))
 s.artText=text("准备说明",s.art,12,-7,676,31,17,palette.muted,"资源准备中",true)

 s.weaponBar=panel("已解锁武器栏",s.root,.5,0,-344,178,688,89,U.Color(0,0,0,0))
 for i,w in ipairs(weapons)do
  local wid=w.id
  local slot=button("武器槽 · "..wid,s.weaponBar,(i-1)*174,0,166,87,"",function()dispatch("equip",wid)end,false)
  slot.label.gameObject:SetActive(false)
  slot.selection=panel("装备金沿",slot.object,0,1,0,0,166,3,palette.gold)
  slot.preview=rawPreview("真实武器缩略预览",slot.object,7,-22,47,47)
  text("键位",slot.object,8,-5,24,18,14,palette.gold,tostring(i),true)
  slot.name=text("武器名",slot.object,59,-15,100,34,15,palette.white,w.name)
  slot.state=text("冷却或解锁",slot.object,59,-53,100,21,14,palette.muted)
  slot.cooldown=fillBar("武器冷却",slot.object,8,-78,150,3,palette.gold)
  s.slots[wid]=slot
 end
 s.chargePanel=panel("星光炮蓄力",s.root,.5,0,-344,223,688,33,palette.glass)
 s.chargeLabel=text("蓄力说明",s.chargePanel,10,-5,195,25,17,palette.gold,"凝聚星光…")
 s.chargeBar=fillBar("炮蓄力条",s.chargePanel,205,-13,465,8,palette.gold)
 s.noticePanel=panel("及时行动提醒",s.root,.5,1,-315,-188,630,40,palette.glass)
 s.notice=text("提醒",s.noticePanel,12,-5,606,29,18,palette.white,"",true)
 s.controls=panel("第三段操作说明",s.root,.5,0,-344,72,688,28,U.Color(.055,.145,.205,.72))
 text("按键说明",s.controls,8,-4,672,23,14,palette.muted,"WASD 移动 · Space 跳跃 · 左键 / J 攻击 · 1 至 4 / 滚轮换武器",true)
 s.touch=panel("水上战斗操作",s.root,1,0,-206,420,178,159,U.Color(0,0,0,0))
 s.attack=button("按住攻击",s.touch,0,0,178,87,"按住攻击\n松开释放星光炮",nil,true);bindHold(s.attack)
 s.jump=button("普通跳跃",s.touch,0,-101,178,52,"Space · 跳跃",function()dispatch("jump")end,false)
 s.skip=button("跳过已看登场",s.root,0,0,242,49,"跳过已看登场",function()dispatch("skipIntro")end,false)
 -- The skip control anchors to the lower right, outside the combat centre.
 rect(s.skip.object:GetComponent(typeof(U.RectTransform)),1,0,-270,96,242,49)

 s.failedPanel=panel("岸边休整",s.root,.5,.5,-330,195,660,390,palette.deep,true);border(s.failedPanel,660,390,palette.line)
 panel("失败金沿",s.failedPanel,0,1,0,0,5,390,palette.gold)
 text("休整标题",s.failedPanel,30,-24,600,45,31,palette.white,"先回岸边歇一歇")
 text("保留状态说明",s.failedPanel,30,-87,600,67,21,palette.muted,"已购武器、星光余额和累计成绩都会保留。\n准备好后，再向丽娃星鳞兽发起挑战。")
 s.failedStats=text("失败后的经济",s.failedPanel,30,-181,600,48,21,palette.gold)
 s.retry=button("重新挑战",s.failedPanel,30,-280,285,60,"再跳一次",function()dispatch("retry")end,true)
 s.failedShop=button("回到商店",s.failedPanel,345,-280,285,60,"整理武器装备",function()dispatch("openShop")end,false)

 s.completePanel=panel("第三段岸边结算",s.root,1,0,-495,430,467,354,palette.cream);border(s.completePanel,467,354,U.Color(.83,.65,.27,.8))
 panel("结算金沿",s.completePanel,0,1,0,0,5,354,palette.gold)
 s.completeTitle=text("结算标题",s.completePanel,24,-20,419,40,29,palette.ink)
 s.completeStory=text("净化与碎片",s.completePanel,24,-80,419,75,20,palette.ink)
 s.completeStats=text("本段分与余额",s.completePanel,24,-181,419,102,20,palette.ink)
 text("岸边自由活动",s.completePanel,24,-306,419,30,17,U.Color(.22,.41,.45,1),"已留在桥旁岸边，可继续自由活动。")

 -- The shop owns a modal backdrop. Ordinary HUD panels never intercept the playfield.
 s.shopShade=panel("星光武器商店遮罩",s.root,.5,.5,-2000,1500,4000,3000,U.Color(.025,.09,.13,.52),true)
 s.shop=panel("星光武器商店",s.shopShade,.5,.5,-730,380,1460,760,palette.deep,true);border(s.shop,1460,760,U.Color(.41,.76,.88,.65))
 panel("商店顶金沿",s.shop,0,1,0,0,1460,3,palette.gold)
 text("商店标题",s.shop,52,-29,900,45,33,palette.white,"星光武器商店")
 text("商店导语",s.shop,52,-83,940,32,19,palette.muted,"把收集的星光化作力量，带着喜欢的武器走进丽娃河。")
 s.shopBalance=text("商店可用余额",s.shop,1084,-25,324,42,28,palette.gold,"",true)
 s.shopTotal=text("商店累计成绩",s.shop,1084,-74,324,30,18,palette.muted,"",true)
 for i,w in ipairs(weapons)do
  local wid=w.id
  local card=panel("武器卡 · "..wid,s.shop,0,1,52+(i-1)*344,-145,324,420,palette.card)
  border(card,324,420,U.Color(.32,.61,.74,.52))
  text("序号",card,24,-15,34,25,16,palette.gold,string.format("%02d",i))
  text("功能类别",card,65,-15,235,25,16,palette.muted,w.tag)
  local well=panel("真实模型预览区",card,0,1,16,-53,292,174,U.Color(.035,.13,.195,.86))
  local preview=rawPreview("真实3D武器预览",well,8,-2,276,170)
  local pending=text("预览资源准备",well,14,-62,264,54,18,palette.muted,"资源准备中\n正在载入武器预览",true)
  text("武器名称",card,24,-244,276,32,24,palette.white,w.name)
  text("武器功能",card,24,-286,276,49,17,palette.muted,w.detail)
  text("固定星光价格",card,24,-342,157,28,22,palette.gold,w.price==0 and "免费 · 0 星光"or tostring(w.price).." 星光")
  local own=text("永久解锁状态",card,184,-346,116,25,15,palette.blue,"",true)
  local choice=button("购买或装备",card,24,-375,276,39,"",function()
   local v=s.view or {};local owned=v.owned or {pistol=true}
   if owned[wid]then dispatch("equip",wid)else dispatch("purchase",wid)end
  end,w.price==0)
  s.cards[wid]={object=card,preview=preview,pending=pending,own=own,choice=choice}
 end
 text("永久解锁说明",s.shop,52,-597,1050,31,19,palette.white,"永久解锁 · 失败重试不重复扣费 · 武器可全部购买")
 s.shopArt=text("商店资源说明",s.shop,52,-641,1030,63,18,palette.muted)
 s.leave=button("离开商店前往入水点",s.shop,1112,-648,296,62,"准备好了 · 前往河边",function()dispatch("leaveShop")end,true)
 s.panels={s.healthPanel,s.task,s.economy,s.boss,s.art,s.weaponBar,s.chargePanel,s.noticePanel,s.controls,s.touch,s.skip.object,s.failedPanel,s.completePanel,s.shopShade}
 for _,o in ipairs(s.panels)do active(o,false)end
end
function Initialize(callbacks)
 s.callbacks=callbacks or s.callbacks
 if s.ready then return true,nil end
 local ok,why=pcall(build)
 if not ok then
  local errorText=tostring(why);OnDestroy();s.error="stage3-ui-build:"..errorText;return false,s.error
 end
 s.ready=true;s.error="";applyPreviews();return true,nil
end
function SetWeaponPreviews(texturesById)
 texturesById=texturesById or {}
 for _,w in ipairs(weapons)do s.previews[w.id]=texturesById[w.id]end
 if s.ready then applyPreviews()end
end
local function isBattle(v)
 local phase=string.upper(tostring(v.phase or ""))
 return v.inBattle==true or phase=="BATTLE"or phase=="COMBAT"or phase=="BOSS_BATTLE"
end
function UpdateUI(v)
 if not s.ready then return false,"not_initialized"end
 v=v or {};s.view=v;s.updates=s.updates+1
 local show=v.active~=false;local battle=isBattle(v);local shop=show and v.shopOpen==true and not battle
 local failed=show and v.failed==true and not shop;local complete=show and v.complete==true and not shop
 local count=math.floor(clamp(number(v.fragmentCount,0),0,3));local owned=v.owned or {pistol=true}
 local balance=math.floor(math.max(0,number(v.balance,0)));local total=math.floor(math.max(0,number(v.historicalTotal,0)))
 local health=math.floor(clamp(number(v.health,5),0,5));local hp=clamp(number(v.bossHP,100),0,100)
 local closeup=v.phase=="RIVER_SPIRIT"or v.phase=="FAREWELL"
 local normal=show and not shop and not closeup
 s.attackAllowed=normal and battle and not failed and not complete and v.paused~=true
 if not s.attackAllowed then held(false)end
 active(s.healthPanel,normal and not complete);active(s.task,normal and not failed and not complete)
 active(s.economy,normal and not complete);active(s.boss,normal and battle and not failed and not complete)
 active(s.weaponBar,normal and not failed and not complete);active(s.controls,false)
 local contextJump=normal and v.paused~=true and (v.diveReady==true or v.flightReady==true)
 active(s.touch,s.attackAllowed or contextJump and not v.persistentTouch)
 active(s.attack.object,s.attackAllowed)
 active(s.jump.object,not v.persistentTouch)
 value(s.jump.label,v.diveReady and "跃入丽娃河" or v.flightReady and "飞跃上岸" or U.Application.isMobilePlatform and "跳跃" or "Space · 跳跃")
 active(s.skip.object,normal and v.canSkipIntro==true)
 active(s.failedPanel,failed);active(s.completePanel,complete);active(s.shopShade,shop)
 active(s.art,show and not shop and v.artReady==false)
 value(s.artText,v.artNote or "星光资源准备中，真实模型就绪后继续。")
 value(s.title,v.title or "07 丽娃河 · 星光水上冒险");value(s.goal,v.goal or "在丽虹桥星纹处主动跳跃，落水展开浮板。")
 value(s.balance,tostring(balance));value(s.total,"累计成绩："..total.."  ·  碎片 "..count.." / 3")
 for i,im in ipairs(s.hearts)do im.color=i<=health and palette.gold or U.Color(.19,.32,.39,.72)end
 value(s.bossTitle,"丽娃星鳞兽  ·  第 "..tostring(v.bossPhase or 1).." 阶段");value(s.bossPercent,string.format("%.0f%%",hp));s.bossBar.fill.fillAmount=hp/100
 local phase=string.upper(tostring(v.phase or ""));local canOpen=v.canOpenShop
 if canOpen==nil then canOpen=phase=="BRIDGE"or phase=="BRIDGE_READY"or phase=="SHORE"or phase=="BANK"or phase=="SHOP"end
 active(s.shopEntry.object,normal and canOpen==true and not battle and not failed and not complete)
 local maxCooldown={pistol=.68,dynamite=4.8,boomerang=3.4,cannon=6.2}
 for _,w in ipairs(weapons)do
  local slot=s.slots[w.id];local cd=math.max(0,number(v.cooldownsRemaining and v.cooldownsRemaining[w.id],0))
  active(slot.selection,owned[w.id]==true and v.equipped==w.id)
  slot.button.interactable=normal and owned[w.id]==true and not failed and not complete
  if not owned[w.id]then value(slot.state,"未解锁")
  elseif cd>.05 then value(slot.state,string.format("冷却 %.1fs",cd))
  else value(slot.state,v.equipped==w.id and "已装备"or "点击装备")end
  slot.cooldown.fill.fillAmount=1-clamp(cd/maxCooldown[w.id],0,1)
  local card=s.cards[w.id];value(card.own,owned[w.id]and "已解锁"or "")
  local enabled=shop and v.artReady~=false and (owned[w.id]and v.equipped~=w.id or not owned[w.id]and balance>=w.price)
  card.choice.button.interactable=enabled==true
  if owned[w.id]then value(card.choice.label,v.equipped==w.id and "已装备"or "装备")
  elseif balance<w.price then value(card.choice.label,"还差 "..tostring(w.price-balance).." 星光")
  else value(card.choice.label,"解锁 · "..tostring(w.price).." 星光")end
 end
 local charge=v.charge or {};active(s.chargePanel,normal and charge.active==true and battle)
 value(s.attack.label,v.equipped=="cannon"and "按住蓄力\n松开发射"or "按住攻击\n松开停止")
 s.chargeBar.fill.fillAmount=clamp(number(charge.progress,0),0,1)
 value(s.chargeLabel,number(charge.progress,0)>=1 and "已蓄满 · 松开发射"or "凝聚星光…")
 local notice=v.notice or "";active(s.noticePanel,normal and notice~=""and not failed);value(s.notice,notice)
 value(s.shopBalance,"可用星光  "..balance);value(s.shopTotal,"累计成绩  "..total)
 local diveHint=v.persistentTouch and "关闭商店后，在桥面点按大跳入水。" or U.Application.isMobilePlatform and "关闭商店后，点击「跃入丽娃河」。" or "关闭商店后，在丽虹桥上按 Space 跃入河中。"
 if v.retryFromBank then diveHint="关闭商店后，在岸边按大跳重新入水。" end
 value(s.shopArt,v.artReady==false and (v.artNote or "星光装备正在准备中，请稍候。")or "累计成绩记录探索；可用星光用于购买。"..diveHint)
 s.leave.button.interactable=shop and v.artReady~=false
 value(s.leave.label,v.artReady==false and "正在准备星光资源"or "准备好了 · 前往河边")
 value(s.failedStats,"可用星光 "..balance.."    累计成绩 "..total.."\n已购武器保留，Boss重新挑战时恢复满血。")
 s.retry.button.interactable=failed and v.artReady~=false
 value(s.completeTitle,count>=3 and "第三段完成！"or "岸边星图待找回")
 value(s.completeStory,count>=3 and "丽娃星鳞兽已净化\n第三块星图碎片已找回\n丽娃河恢复平静。"or "第三块星图碎片尚未拾取。\n请先真实触碰泡泡中的星图碎片。")
 value(s.completeStats,"本段普通星光："..math.floor(math.max(0,number(v.score,0))).."\n累计成绩："..total.."\n可用星光："..balance.."    星图碎片："..count.." / 3")
 return true,nil
end
function GetState()
 if not s.ready then return {ready=false,error=s.error,updates=s.updates,listenerCount=#s.listeners,triggerCount=#s.triggers,holdingAttack=false}end
 local previews,cardButtons,slots,clicks={}, {}, {}, {}
 for _,w in ipairs(weapons)do
  local card=s.cards[w.id];local slot=s.slots[w.id]
  previews[w.id]=card and card.previewReady==true or false
  if card then cardButtons[w.id]={enabled=card.choice.button.interactable,nodeId=card.choice.object:GetInstanceID()}end
  if slot then slots[w.id]={enabled=slot.button.interactable,nodeId=slot.object:GetInstanceID()}end
 end
 for k,v in pairs(s.clicks)do clicks[k]=v end
 local buttons={}
 for name,control in pairs({leaveShop=s.leave,retry=s.retry,openShop=s.shopEntry,failedShop=s.failedShop,
  skipIntro=s.skip,jump=s.jump,attack=s.attack})do buttons[name]={nodeId=control.object:GetInstanceID(),enabled=control.button.interactable}end
 return {ready=s.ready,error=s.error,updates=s.updates,holdingAttack=s.holding,attackAllowed=s.attackAllowed==true,
  shopVisible=s.shopShade and s.shopShade.activeSelf or false,failedVisible=s.failedPanel and s.failedPanel.activeSelf or false,
  completionVisible=s.completePanel and s.completePanel.activeSelf or false,previews=previews,cardButtons=cardButtons,weaponButtons=slots,
  listenerCount=#s.listeners,triggerCount=#s.triggers,clicks=clicks,phase=s.view and s.view.phase,buttons=buttons,
  shownBalance=s.shopShade.activeSelf and s.shopBalance.text or s.balance.text,shownTotal=s.shopShade.activeSelf and s.shopTotal.text or s.total.text,
  bossFill=s.bossBar.fill.fillAmount}
end
function OnDestroy()
 held(false)
 for _,r in ipairs(s.listeners)do r.event:RemoveListener(r.fn)end
 for _,r in ipairs(s.triggers)do r.entry.callback:RemoveListener(r.fn);r.trigger.triggers:Remove(r.entry)end
 s.listeners={};s.triggers={}
 if s.root then U.Object.Destroy(s.root)end
 if s.whiteSprite then U.Object.Destroy(s.whiteSprite)end
 s.root=nil;s.whiteSprite=nil;s.ready=false;s.cards={};s.slots={};s.panels={};s.previews={};s.view=nil
end
