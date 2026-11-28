---@id 502f4e5e-6cef-498f-80fb-d1b104db5c7a
---@sourceScriptId e470511c-5101-44d5-82e3-9ad4cca7f655
---@referenceName flower-lion-actions.lua
---@displayName 仔仔动作与触屏控制
-- Stage scripts keep their control interface. The visible player and camera are always native.
local U = CS.UnityEngine
local V3, V2, Q = U.Vector3, U.Vector2, U.Quaternion
local scope = require("official.core.runtime_scope").from(self)
local logger = require("official.core.logger").create("zaizai-controls")
local s = { controlsEnabled = true, now = 0, jumps = 0, landings = 0, launches = 0,
    vx = 0, vy = 0, vz = 0, radius = .43, height = 1.74, requests = {} }
local gravity, jumpBuffer, coyote = 22, .22, .13
local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
local function approach(x, target, delta)
    return x < target and math.min(target, x + delta) or math.max(target, x - delta)
end
local function live(go) return go ~= nil and not go:IsNull() end
local function actorAlive()
    if s.actor == nil then return false end
    local ok, result = pcall(function() return live(s.actor.gameObject) end)
    return ok and result
end
local function grounded()
    if not actorAlive() then return false end
    if s.scripted then return s.cc.isGrounded end
    return s.actor:IsGrounded()
end
local function plain(p) return { x = p.x, y = p.y, z = p.z } end
local function play(name, where)
    local mixer = scope and scope:GetScript("campus-soundscape.lua")
    if mixer and mixer.Sound then pcall(mixer.Sound, name, where) end
end

function IsReady() return s.ready == true and actorAlive() end
function RequestJump(high)
    if not IsReady() or s.paused or not s.controlsEnabled then return false end
    s.requests.jump = s.now + jumpBuffer
    s.requests.big = high == true
    return true
end

local function canUseTouch()
 if U.Application.isMobilePlatform then return true end
 local ok,supported=pcall(function()return U.Input.touchSupported end)
 return ok and supported==true
end

local touchIdle=U.Color(.06,.20,.29,.90)
local touchPressed=U.Color(.10,.43,.59,.98)
local jumpIdle=U.Color(.13,.29,.42,.94)
local jumpPressed=U.Color(.16,.48,.62,1)
local function touchHeld(q)
 return q.pointer~=nil or q.raw~=nil or U.Time.unscaledTime<(q.heldUntil or 0)
end
local function resetTouch()
 if not s.touch then return end
 for _,button in ipairs(s.touch.buttons)do
  button.pointer=nil;button.raw=nil;button.flashUntil=nil;button.heldUntil=nil
  button.image.color=button.idle;button.scale=1
  button.face.localScale=V3.one;button.rim.color=button.rimIdle
 end
 s.touch.jump=false
end

local function pressTouch(button)
 if not s.controlsEnabled or s.paused or s.opening then return end
 button.flashUntil=U.Time.unscaledTime+.07
 if button.name=="jump" then s.touch.jump=true else button.heldUntil=U.Time.unscaledTime+.085 end
end

local function touchFont()
 local fonts=U.Resources.FindObjectsOfTypeAll(typeof(U.Font))
 local fallback=nil
 for i=0,fonts.Length-1 do
  local f=fonts[i]
  if f.name=="NotoSansSC-Medium" then return f end
  if f.name=="DouyinSansBold" then fallback=f end
 end
 return fallback
end

function EnableTouchControls()
 if s.touch then return true end
 local font=touchFont()
 if not font then return false end
 local root=U.GameObject("丽娃星图 · 常驻触屏控制")
 local canvas=root:AddComponent(typeof(U.Canvas))
 canvas.renderMode=U.RenderMode.ScreenSpaceOverlay;canvas.sortingOrder=95
 local scaler=root:AddComponent(typeof(U.UI.CanvasScaler))
 scaler.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize
 scaler.referenceResolution=V2(1920,1080);scaler.matchWidthOrHeight=.5
 root:AddComponent(typeof(U.UI.GraphicRaycaster))
 s.touch={root=root,buttons={},byName={},raw=canUseTouch()}
 local style=scope and scope:GetScript("campus-starlight-polish.lua")
 local sprite
 if style and style.GetTouchButtonSprite then
  local ok,result=pcall(style.GetTouchButtonSprite)
  if ok then sprite=result end
 end
 local function skinImage(parent,name,inset,color)
  local object=U.GameObject(name)
  local image=object:AddComponent(typeof(U.UI.Image));image.color=color;image.raycastTarget=false
  if sprite then image.sprite=sprite;image.type=U.UI.Image.Type.Sliced end
  object.transform:SetParent(parent,false)
  local rt=image.rectTransform
  rt.anchorMin=V2.zero;rt.anchorMax=V2.one;rt.offsetMin=V2(inset,inset);rt.offsetMax=V2(-inset,-inset)
  return image
 end
 local function make(name,caption,anchor,x,y,w,h)
  local object=U.GameObject("触屏 · "..caption)
  local hit=object:AddComponent(typeof(U.UI.Image));hit.color=U.Color(0,0,0,0);hit.raycastTarget=true
  object.transform:SetParent(root.transform,false)
  local rt=hit.rectTransform
  rt.anchorMin=V2(anchor,0);rt.anchorMax=V2(anchor,0);rt.anchoredPosition=V2(x,y);rt.sizeDelta=V2(w,h)
  local jump=name=="jump"
  local rimIdle=jump and U.Color(.98,.79,.39,.98) or U.Color(.49,.74,.82,.84)
  local rim=skinImage(object.transform,"星色镶边",0,rimIdle)
  local shadow=rim.gameObject:AddComponent(typeof(U.UI.Shadow))
  shadow.effectColor=U.Color(.015,.05,.08,.40);shadow.effectDistance=V2(0,-4)
  local idle=jump and jumpIdle or touchIdle
  local image=skinImage(rim.transform,"蓝色键面",2,idle)
  local child=U.GameObject("键面");local label=child:AddComponent(typeof(U.UI.Text))
  child.transform:SetParent(image.transform,false)
  label.rectTransform.anchorMin=V2.zero;label.rectTransform.anchorMax=V2.one
  label.rectTransform.offsetMin=V2.zero;label.rectTransform.offsetMax=V2.zero
  label.font=font;label.fontSize=jump and 34 or 29;label.fontStyle=U.FontStyle.Bold
  label.alignment=U.TextAnchor.MiddleCenter;label.color=U.Color(1,.96,.83,1)
  label.text=caption;label.raycastTarget=false
  local q={name=name,rect=rt,image=image,face=rim.transform,rim=rim,rimIdle=rimIdle,
   idle=idle,pressed=jump and jumpPressed or touchPressed,scale=1}
  s.touch.buttons[#s.touch.buttons+1]=q;s.touch.byName[name]=q
  local trigger=object:AddComponent(typeof(U.EventSystems.EventTrigger))
  local function bind(kind,fn)
   local entry=U.EventSystems.EventTrigger.Entry();entry.eventID=kind
   entry.callback:AddListener(fn);trigger.triggers:Add(entry)
  end
  local t=U.EventSystems.EventTriggerType
  bind(t.PointerDown,function(event)
   if s.touch.raw and not s.touch.rawError then
    local ok,count=pcall(function()return U.Input.touchCount end)
    if ok and count>0 then return end
   end
   q.pointer=event.pointerId;pressTouch(q)
  end)
  local function release(event)
   if q.pointer==event.pointerId then q.pointer=nil end
  end
  bind(t.PointerUp,release);bind(t.PointerExit,release)
  bind(t.Cancel,function()q.pointer=nil;q.raw=nil;q.heldUntil=nil end)
 end
 make("forward","↑ 前",0,182,340,104,94)
 make("left","← 左",0,70,238,104,94)
 make("right","右 →",0,294,238,104,94)
 make("back","↓ 后",0,182,136,104,94)
 make("jump","↑ 大跳",1,-110,520,148,110)
 return true
end

function HasTouchControls() return s.touch~=nil end
function SetTouchJumpHandler(handler) s.touchJumpHandler=handler end
function IsTouchMovementHeld()
 local b=s.touch and s.touch.byName
 if not b then return false end
 for _,name in ipairs({"left","right","forward","back"})do
  if touchHeld(b[name]) then return true end
 end
 return false
end

local function touchAxes()
 local b=s.touch and s.touch.byName
 if not b then return 0,0 end
 local function held(q)return touchHeld(q) and 1 or 0 end
 return held(b.right)-held(b.left),held(b.forward)-held(b.back)
end

local function sampleRawTouches(touch)
 local seen={}
 for i=0,U.Input.touchCount-1 do
  local finger=U.Input.GetTouch(i)
  if finger.phase~=U.TouchPhase.Ended and finger.phase~=U.TouchPhase.Canceled then
   for _,q in ipairs(touch.buttons)do
    if (q.raw==finger.fingerId or q.raw==nil and finger.phase==U.TouchPhase.Began)
     and U.RectTransformUtility.RectangleContainsScreenPoint(q.rect,finger.position,nil) then
     seen[q]=true
     if q.raw==nil then q.raw=finger.fingerId;pressTouch(q)end
     break
    end
   end
  end
 end
 for _,q in ipairs(touch.buttons)do if not seen[q] then q.raw=nil end end
end

local function tickTouch()
 local touch=s.touch
 if not touch then
  if not s.touchMode or U.Time.unscaledTime<(s.touchRetry or 0)then return end
  s.touchRetry=U.Time.unscaledTime+1
  local ok,why=pcall(EnableTouchControls)
  if not ok then logger:warnOnce("touch-controls",tostring(why));s.touchMode=false end
  return
 end
 if touch.raw and not touch.rawError then
  local ok,why=pcall(sampleRawTouches,touch)
  if not ok then
   touch.rawError=true
   for _,q in ipairs(touch.buttons)do q.raw=nil end
   logger:warnOnce("raw-touch",tostring(why))
  end
 end
 local dt=math.min(.1,U.Time.unscaledDeltaTime)
 for _,q in ipairs(touch.buttons)do
  local isHeld=q.raw~=nil or q.pointer~=nil or U.Time.unscaledTime<(q.flashUntil or 0)
  local scale=isHeld and .93 or 1
  q.scale=approach(q.scale,scale,dt*(isHeld and 2.2 or .72))
  q.face.localScale=V3(q.scale,q.scale,1)
  q.image.color=isHeld and q.pressed or q.idle
  q.rim.color=isHeld and U.Color(1,.88,.61,1) or q.rimIdle
 end
 if touch.jump then
  touch.jump=false
  if s.touchJumpHandler then s.touchJumpHandler() else RequestJump(true) end
 end
end



function GetTraversalInput()
    local K, input = U.KeyCode, U.Input
    local left = input.GetKey(K.A) or input.GetKey(K.LeftArrow)
    local right = input.GetKey(K.D) or input.GetKey(K.RightArrow)
    local up = input.GetKey(K.W) or input.GetKey(K.UpArrow)
    local down = input.GetKey(K.S) or input.GetKey(K.DownArrow)
    local x, z = touchAxes()
    local touch = IsTouchMovementHeld()
    if not touch then
        x, z = (right and 1 or 0) - (left and 1 or 0), (up and 1 or 0) - (down and 1 or 0)
        if x == 0 and z == 0 and s.scripted then
            x, z = input.GetAxisRaw("Horizontal"), input.GetAxisRaw("Vertical")
        end
    end
    return { x = clamp(x,-1,1), forward = clamp(z,-1,1), touch = touch,
        left = input.GetKeyDown(K.A) or input.GetKeyDown(K.LeftArrow),
        right = input.GetKeyDown(K.D) or input.GetKeyDown(K.RightArrow),
        confirm = input.GetKeyDown(K.E) or input.GetKeyDown(K.Return) }
end

local function keyboardJump()
    if not s.scripted then return end -- The platform handles native Space in free movement.
    if U.Input.GetKeyDown(U.KeyCode.Space) then
        if s.touchJumpHandler then s.touchJumpHandler() else RequestJump(false) end
    end
end

local function setupMotor()
    s.motor = U.GameObject("仔仔 · 跑酷碰撞")
    s.motor.transform:SetParent(self.transform, true)
    s.cc = s.motor:AddComponent(typeof(U.CharacterController))
    s.cc.enabled = false
    s.cc.radius = s.radius
    s.cc.height = s.height
    s.cc.center = V3(0, s.height / 2, 0)
    s.cc.stepOffset = .32
    s.cc.skinWidth = .045
    s.cc.slopeLimit = 49
    s.cc.minMoveDistance = 0
    -- Layer 9 is CameraNoCollision in the Creator runtime. Scene collisions still apply.
    s.motor.layer = 9
end

local function changeMotor(scripted)
    if scripted == s.scripted then return end
    local a = s.actor
    if scripted then
        a:StopMove()
        s.touchMoving = false
        a:Immobilize(true)
        s.colliders = {}
        local children = a.gameObject:GetComponentsInChildren(typeof(U.CapsuleCollider), true)
        for i = 0, children.Length - 1 do
            local c = children[i]
            s.colliders[#s.colliders + 1] = { collider = c, enabled = c.enabled }
            c.enabled = false
        end
        s.motor.transform.position = a.position
        s.cc.enabled = true
        s.cc:Move(V3(0, -.02, 0))
        s.vy = -.8
    else
        s.cc.enabled = false
        for _, child in ipairs(s.colliders or {}) do
            if live(child.collider) then child.collider.enabled = child.enabled end
        end
        s.colliders = nil
        a:Immobilize(false)
        a:SetSpeed(s.runSpeed, .9)
    end
    s.scripted = scripted
    s.lastPosition = a.position
    s.wasGrounded = grounded()
    if s.wasGrounded then s.lastGround = s.now end
end

function Initialize(a, guide)
    if IsReady() then return true end
    if not a or not a.isLocal or not guide or not live(guide.t) then return false end
    s.actor, s.guide, s.scripted = a, guide, false
    s.savedSpeed = a.speed
    s.savedJump = a.jumpHeight
    s.runSpeed = math.max(4.5, math.min(6.1, tonumber(a.speed) or 4.6))
    s.lastPosition = a.position
    s.wasGrounded = a:IsGrounded()
    s.lastGround = s.wasGrounded and s.now or -10
    s.touchMode, s.ready, s.cleaned = true, true, false
    a:SetSpeed(s.runSpeed, .9)
    a.jumpHeight = 1.25
    setupMotor()
    return true
end

function BeginTraversal(mode)
    if not IsReady() then return false end
    if mode ~= "runner" and mode ~= "bounce" and mode ~= "flight" and mode ~= "cinematic" then return false end
    changeMotor(true)
    s.traversal = { mode = mode, vx = 0, vz = 0 }
    if mode ~= "runner" then s.requests = {} end
    return true
end

function SetTraversalMotion(x, z, yaw)
    local tr = s.traversal
    if not tr then return false end
    tr.vx, tr.vz, tr.yaw = clamp(x or 0,-22,22), clamp(z or 0,-22,22), yaw
    return true
end

function SetTraversalPose(pose)
    if not s.traversal then return false end
    s.traversal.pose = pose
    return true
end

function LaunchTraversal(x, y, z)
    if not IsReady() or not grounded() then return false, "bounce-requires-ground" end
    BeginTraversal("bounce")
    s.vx, s.vy, s.vz = clamp(x,-22,22), clamp(y,1,38), clamp(z,-22,22)
    s.traversal.vx, s.traversal.vz = s.vx, s.vz
    s.jumpConsumed, s.wasGrounded = true, true
    s.launches = s.launches + 1
    play("high_jump", s.actor.position)
    return true
end

function SetTraversalGlide(on, speed)
    if not s.traversal or s.traversal.mode ~= "bounce" then return false end
    s.traversal.glide = on == true
    s.traversal.descent = clamp(speed or 2, 1.3, 3)
    return true
end

function SetFlightMotion(x, y, z, yaw)
    if not s.traversal or s.traversal.mode ~= "flight" then return false end
    SetTraversalMotion(x, z, yaw)
    s.traversal.flightVy = clamp(y or 0, -12, 12)
    return true
end

function SetFlightSeated(on)
    if not s.traversal then return false end
    s.traversal.seated = on == true
    return true
end

function EjectFlight(x, y, z)
    if not s.traversal or s.traversal.mode ~= "flight" then return false end
    BeginTraversal("bounce")
    s.vx, s.vy, s.vz = clamp(x,-16,16), clamp(y,1,16), clamp(z,-16,16)
    s.traversal.vx, s.traversal.vz = s.vx, s.vz
    return true
end

function SetTraversalSurface(on)
    if s.traversal then s.traversal.surface = on == true end
    return true
end

function EndTraversal(preserve)
    s.traversal = nil
    s.requests = preserve and s.requests or {}
    if not preserve then s.vx, s.vz = 0, 0 end
    if s.scripted and not s.support then changeMotor(false) end
    return true
end

function SetMovementCamera(camera)
    s.movementCamera=camera
end

local function isCampusWall(collider)
    if not live(collider) or collider.isTrigger or OwnsCollider(collider) then return false end
    local t=collider.transform
    for _=1,4 do
        if not live(t) then return false end
        local name=t.name
        if name=="v4-gate" or name=="v4-qunxian" or name=="河东食堂 Hedong Cafeteria"
            or name=="图书馆（逸夫楼） Library" or name=="河西食堂 · 河东内饰完整迁移"
            or name=="河东食堂 · 星光加速门" or string.find(name,"星门",1,true)
            or string.find(name,"校园通行门框",1,true) then return true end
        t=t.parent
    end
    return false
end

local function clearCameraDistance(focus, offset)
    local length=offset.magnitude
    local hits=U.Physics.RaycastAll(focus,offset/length,length)
    local limit=length
    for i=0,hits.Length-1 do
        local hit=hits[i]
        if hit.distance>.12 and hit.distance<limit and isCampusWall(hit.collider) then
            limit=math.max(.14,hit.distance-.26)
        end
    end
    return limit
end

function ResolveFollowCamera(focus,current,desired,blend)
    local before,target=current-focus,desired-focus
    local horizontal=V3(before.x,0,before.z).magnitude
    local radius=V3(target.x,0,target.z).magnitude
    if radius<.2 then target=V3(0,target.y,-3);radius=3 end
    local want=math.atan(target.x,target.z)
    local from=horizontal>.2 and math.atan(before.x,before.z) or want
    local turn=(want-from+math.pi)%(2*math.pi)-math.pi
    local yaw=from+turn*blend
    local reach=clamp(horizontal+(radius-horizontal)*blend,math.min(2.6,radius),radius+2.2)
    local height=clamp(before.y+(target.y-before.y)*blend,.55,math.max(8,target.y+1.4))
    local offset=V3(math.sin(yaw)*reach,height,math.cos(yaw)*reach)
    local distance=clearCameraDistance(focus,offset)
    if distance<2.85 then
        -- A gatepost can close the rear view on a turn. Keep a usable shot from above.
        local shoulder=V3(-offset.z,0,offset.x).normalized
        for _,side in ipairs({0,1,-1}) do
            local raised=offset*.82+V3.up*2.05+shoulder*(side*1.65)
            local clear=clearCameraDistance(focus,raised)
            if clear>=math.min(3.35,raised.magnitude) then return focus+raised.normalized*clear end
            if clear>distance then offset,distance=raised,clear end
        end
    end
    return focus+offset.normalized*distance
end

function KeepFollowSubject(camera,focus)
    local p=camera:WorldToViewportPoint(focus)
    if p.z>0 and p.x>=.25 and p.x<=.75 and p.y>=.26 and p.y<=.73 then return end
    local x=clamp(p.x,.30,.70)
    local y=clamp(p.y,.32,.69)
    if p.z<=0 then x,y=.5,.46 end
    local ray=camera:ViewportPointToRay(V3(x,y,0))
    local correction=Q.FromToRotation(ray.direction,(focus-camera.transform.position).normalized)
    camera.transform.rotation=Q.LookRotation(correction*camera.transform.forward,V3.up)
end

function SetSupportMotionProvider(provider)
    s.support = provider
    if not s.traversal and IsReady() then changeMotor(provider ~= nil) end
    return true
end

function OwnsCollider(c)
    if c == s.cc then return true end
    return live(c) and actorAlive() and c.transform:IsChildOf(s.actor.gameObject.transform)
end

function SetSafeArea(limits, checkpoint)
    s.limits, s.fallback = limits, checkpoint
end

local function within(p)
    local b = s.limits
    return not b or (p.x >= b.minX and p.x <= b.maxX and p.z >= b.minZ and p.z <= b.maxZ)
end

function WarpTo(p)
    if not IsReady() or not within(p) then return false end
    if s.touchMoving then s.actor:StopMove(); s.touchMoving = false end
    s.actor.position = p
    if s.scripted then
        s.cc.enabled = false
        s.motor.transform.position = p
        s.cc.enabled = true
        s.cc:Move(V3(0, -.02, 0))
    end
    s.vx, s.vy, s.vz = 0, -.7, 0
    s.jumpConsumed = false
    s.lastPosition = p
    s.wasGrounded = grounded()
    return true
end

function ResetFromActor() return WarpTo(s.actor.position) end

function SetControlsEnabled(on)
    s.controlsEnabled = on ~= false
    if not s.controlsEnabled then
        resetTouch()
        if actorAlive() and s.touchMoving then s.actor:StopMove(); s.touchMoving = false end
    end
end

function SetPaused(on)
    s.paused = on == true
    if s.paused then
        resetTouch()
        if actorAlive() and s.touchMoving then s.actor:StopMove(); s.touchMoving = false end
    end
end

local function direction(input)
    local camera = live(s.movementCamera) and s.movementCamera or CS.DouyinCameraService.GetCamera()
    local f = camera and camera.transform.forward or s.actor.gameObject.transform.forward
    f = V3(f.x, 0, f.z)
    if f.sqrMagnitude < .001 then f = V3.forward else f = f.normalized end
    local right = V3(f.z, 0, -f.x)
    local d = f * input.forward + right * input.x
    return d.sqrMagnitude > 1 and d.normalized or d
end

local function newJump(isGrounded)
    local deadline = s.requests.jump
    if not deadline or deadline < s.now or s.jumpConsumed then return false end
    if not isGrounded and s.now - (s.lastGround or -10) > coyote then return false end
    local big = s.requests.big
    s.requests, s.jumpConsumed, s.jumps = {}, true, s.jumps + 1
    s.launchAt = s.now
    if s.scripted then
        s.vy = math.sqrt(2 * gravity * (big and 1.64 or 1.48))
    else
        s.actor.jumpHeight = big and 1.68 or 1.25
        s.actor:Jump()
    end
    play(big and "high_jump" or "jump", s.actor.position)
    return true
end

local function groundEvents(onGround, vertical)
    if onGround then
        s.lastGround = s.now
        if not s.wasGrounded then
            s.landings = s.landings + 1
            s.jumpConsumed = false
            play("landing", s.actor.position)
        elseif s.jumpConsumed and s.launchAt and s.now - s.launchAt > .25 then
            s.jumpConsumed = false
        end
    elseif s.wasGrounded and not s.jumpConsumed and not s.scripted and vertical > .48 then
        s.jumps = s.jumps + 1
        s.jumpConsumed = true
        s.launchAt = s.now
    end
    s.wasGrounded = onGround
end

local function updateNative(dt, input)
    local a, p = s.actor, s.actor.position
    local delta = p - s.lastPosition
    s.vx, s.vy, s.vz = delta.x / dt, delta.y / dt, delta.z / dt
    local support = a:IsGrounded()
    groundEvents(support, s.vy)
    if input.touch and (input.x ~= 0 or input.forward ~= 0) then
        local heading = direction(input)
        a:MoveContinuously(V2(heading.x, heading.z))
        s.touchMoving = true
    elseif s.touchMoving then
        a:StopMove()
        s.touchMoving = false
    end
    newJump(support)
end

local function updateScripted(dt, input)
    local tr = s.traversal
    local supports = s.support
    if supports then
        local displacement = supports(dt, GetState())
        if displacement and displacement.sqrMagnitude > 1e-10 and displacement.sqrMagnitude <= .64 then
            s.cc:Move(displacement)
        end
    end
    local before = s.motor.transform.position
    local canJump = not tr or tr.mode == "runner"
    if canJump then newJump(grounded()) end
    local dx, dz, yaw
    if tr then dx, dz, yaw = tr.vx or 0, tr.vz or 0, tr.yaw
    else local d = direction(input) * s.runSpeed; dx, dz = d.x, d.z end
    local n = math.max(1, math.ceil(dt / .012), math.ceil((math.abs(s.vy) + math.abs(dx) + math.abs(dz)) * dt / .22))
    local step = dt / n
    for i = 1, n do
        s.vx = approach(s.vx, dx, step * 58)
        s.vz = approach(s.vz, dz, step * 58)
        if tr and tr.mode == "flight" then
            s.vy = approach(s.vy,tr.flightVy or 0,step * 22)
        elseif s.cc.isGrounded and s.vy <= 0 then s.vy = -1
        elseif tr and tr.glide then s.vy = approach(s.vy, -tr.descent, step * 12)
        else s.vy = math.max(-24, s.vy - gravity * step) end
        local p = s.motor.transform.position
        local motion = V3(s.vx * step, s.vy * step, s.vz * step)
        if not within(p + motion) then motion = V3(0, motion.y, 0) end
        s.cc:Move(motion)
        if motion.y > .01 and s.motor.transform.position.y - p.y < motion.y * .25 then s.vy = 0 end
    end
    local p = s.motor.transform.position
    s.actor.position = p
    if yaw == nil and math.abs(dx) + math.abs(dz) > .12 then yaw = U.Mathf.Atan2(dx,dz) * U.Mathf.Rad2Deg end
    if yaw ~= nil then
        s.actor.rotation = Q.Slerp(s.actor.rotation, Q.Euler(0,yaw,0), math.min(1,dt * 16))
    end
    groundEvents(s.cc.isGrounded, s.vy)
    s.actualSpeed = V3(p.x - before.x, 0, p.z - before.z).magnitude / dt
end

function Tick(a, guide, dt, opening)
    if not IsReady() and not Initialize(a, guide) then return false end
    if a ~= s.actor or not actorAlive() then return false end
    s.now = s.now + math.max(0, dt)
    tickTouch()
    if s.paused or not s.controlsEnabled or dt <= 0 then return true end
    local input = GetTraversalInput()
    keyboardJump()
    if s.scripted then updateScripted(dt, input) else updateNative(dt, input) end
    local p = a.position
    if not within(p) and s.fallback then
        WarpTo(s.lastSafe and within(s.lastSafe) and s.lastSafe or s.fallback)
    elseif grounded() then s.lastSafe = p end
    s.lastPosition = a.position
    return true
end

function GetState()
    local p = actorAlive() and s.actor.position or nil
    local g = grounded()
    local speed = s.scripted and s.actualSpeed or math.sqrt(s.vx*s.vx+s.vz*s.vz)
    return { ready = s.ready == true, paused = s.paused == true, grounded = g,
        state = g and ((speed or 0) > 1 and "Run" or "Idle") or (s.vy > 0 and "Jump" or "Fall"),
        speed = speed or 0, verticalSpeed = s.vy, colliderRadius = s.radius,
        position = p and plain(p), horizontalVelocity = { x = s.vx, z = s.vz },
        launches = s.launches, jumps = s.jumps, landings = s.landings,
        traversal = s.traversal and s.traversal.mode, gliding = s.traversal and s.traversal.glide or false,
        nativeAvatar = true, error = s.error }
end

local function bone(name)
    if not actorAlive() then return nil end
    local key = U.HumanBodyBones[name]
    local ok, t = pcall(function() return s.actor:GetBoneTransform(key) end)
    if ok and live(t) and t ~= s.actor.gameObject.transform then return t end
    return nil
end

local function bonePosition(name, fallback)
    local t = bone(name)
    return t and t.position or (s.actor.position + fallback)
end

function GetPilotAnchor() return bonePosition("Hips", V3(0,.82,0)) end
function GetEquipmentAnchor() return bonePosition("RightHand", V3(.24,.9,0)) end
function GetEquipmentSocket() return bone("RightHand") end
function GetParachuteAnchor(side) return bonePosition(side == "left" and "LeftUpperArm" or "RightUpperArm", V3(0,1.1,0)) end
function GetLunchHand(side) return bonePosition(side == "L" and "LeftHand" or "RightHand", V3(0,.75,0)) end
function GetLunchShoulder() return bonePosition("RightUpperArm", V3(0,.44,0)) end
function GetLunchMouth()
    return bonePosition("Head", V3(0,.54,0)) + V3.up*.047 + s.guide.t.forward*.093
end
function PlayCollection(id) s.collection = id; return true end
function WinkOnce() return false end
function SetEmbrace(weight) return weight == 0 end
function SetLunchPose(kind)
    s.mealPose = kind
    if not kind then
        s.mealSeat, s.mealTray, s.mealCarryHeight, s.grip = nil,nil,nil,nil
        s.lunchFeedback,s.seatWeight,s.gripWeight,s.lunchChew = nil,0,0,0
    end
    return true
end
function LockForLunch(locked)
    if not IsReady() or s.lunchLocked==locked then return end
    if locked then
        s.actor:StopMove()
        s.touchMoving=false
    end
    s.actor:Immobilize(locked)
    s.lunchLocked=locked
    SetControlsEnabled(not locked)
end
function SetLunchSeat(pelvis, weight)
    s.mealSeat, s.seatWeight = pelvis, weight
    return true
end
function SetLunchTray(tray, carry, weight)
    if live(tray) then
        local t=tray.transform
        if carry and t.parent~=s.guide.t then t:SetParent(s.guide.t,true)
        elseif not carry and t.parent==s.guide.t then t:SetParent(nil,true) end
    end
    s.mealTray,s.mealCarry,s.mealTrayWeight = tray, carry, weight or 0
end
function GetLunchCarryFrame()
    local p=s.actor.position
    local f=s.guide.t.forward
    f=V3(f.x,0,f.z).normalized
    if s.mealSeat and s.seatWeight>.01 then
        return GetPilotAnchor()+f*.204+V3.up*.115,Q.LookRotation(f,V3.up)
    end
    if not s.mealCarryHeight then
        local l=bonePosition("LeftUpperArm",V3(0,.44,0))
        local r=GetLunchShoulder()
        s.mealCarryHeight=clamp((l.y+r.y)*.5-p.y-.045,.28,.83)
    end
    return p+f*.204+V3.up*s.mealCarryHeight,Q.LookRotation(f,V3.up)
end
function PlaceLunchGrip(p, w, callback, chew)
    s.grip,s.gripWeight,s.lunchFeedback,s.lunchChew=p,w,callback,chew or 0
end

-- Keep camera ownership on the Actor and pose only the existing human bones for dining/riding.
local function joint(joints, name, childName)
    local t, child = bone(name), bone(childName)
    if not t or not child then return end
    joints[#joints+1] = { name = name, t = t, child = child, baseline = t.localRotation }
end

local function aimJoint(j, target, weight)
    if not live(j.t) or not live(j.child) then return end
    local a, b = j.child.position - j.t.position, target - j.t.position
    if a.sqrMagnitude > .0001 and b.sqrMagnitude > .0001 then
        j.t.rotation = Q.Slerp(j.t.rotation,Q.FromToRotation(a,b) * j.t.rotation,weight)
    end
end

local function poseLimb(upper,lower,endBone,target,bend,weight)
    local a,b,c=bone(upper),bone(lower),bone(endBone)
    if not a or not b or not c then return end
    local first,second=b.position-a.position,c.position-b.position
    local l1,l2=first.magnitude,second.magnitude
    local line=target-a.position
    if l1<.01 or l2<.01 or line.sqrMagnitude<.0001 then return end
    local axis=line.normalized
    local reach=clamp(line.magnitude,math.abs(l1-l2)+.003,l1+l2-.003)
    local pole=bend-axis*V3.Dot(bend,axis)
    if pole.sqrMagnitude<.001 then pole=V3.Cross(axis,V3.right) end
    local along=(l1*l1-l2*l2+reach*reach)/(2*reach)
    local elbow=axis*along+pole.normalized*math.sqrt(math.max(0,l1*l1-along*along))
    local aim=Q.FromToRotation(first,elbow)*a.rotation
    a.rotation=Q.Slerp(a.rotation,aim,weight)
    aimJoint({t=b,child=c},target,weight)
end

function LateUpdate()
    if not IsReady() then return end
    local tr = s.traversal
    local seated = (s.mealSeat and (s.seatWeight or 0) > 0) or (tr and tr.seated)
    local riding = tr and tr.surface
    local stride = s.scripted and (not tr or tr.mode == "runner" and not tr.surface) and (s.actualSpeed or 0) > .8
    if not seated and not stride and not riding and not s.mealPose then return end
    local forward, right = s.guide.t.forward, s.guide.t.right
    if riding then
        for _,side in ipairs({-1,1}) do
            local prefix=side<0 and "Left" or "Right"
            local foot=s.guide.t.position + V3.up*.070 + forward*(side*.052) + right*(side*.082)
            poseLimb(prefix.."UpperLeg",prefix.."LowerLeg",prefix.."Foot",foot,
                forward+right*(side*.25),.92)
        end
        return
    end
    local joints, pelvis = {}, GetPilotAnchor()
    local tray=live(s.mealTray) and s.mealTray.transform or nil
    local holding=tray and s.mealTrayWeight>.01
    local eating=s.grip and s.gripWeight>.01 and s.mealPose
    joint(joints,"LeftUpperLeg","LeftLowerLeg"); joint(joints,"RightUpperLeg","RightLowerLeg")
    joint(joints,"LeftLowerLeg","LeftFoot"); joint(joints,"RightLowerLeg","RightFoot")
    joint(joints,"LeftUpperArm","LeftLowerArm"); joint(joints,"RightUpperArm","RightLowerArm")
    joint(joints,"LeftLowerArm","LeftHand"); joint(joints,"RightLowerArm","RightHand")
    if seated and s.mealSeat then
        local shift = (s.mealSeat - pelvis) * clamp(s.seatWeight,0,1)
        local hips = bone("Hips")
        if hips and shift.magnitude < 1 then hips.position = hips.position + shift; pelvis = hips.position end
    end
    if holding and s.mealCarry then
        local p,q=GetLunchCarryFrame()
        tray.position=p;tray.rotation=q
    end
    local step = math.sin(s.now * 10.5)
    for _, j in ipairs(joints) do
        local side = string.sub(j.name, 1, 4) == "Left" and -1 or 1
        if seated and string.find(j.name,"Leg",1,true) and not s.mealSeat then
            local target = pelvis + forward*.32 + right*(side*.132) - V3(0,.04,0)
            if string.find(j.name,"Lower",1,true) then target = target - V3(0,.39,0) end
            aimJoint(j,target,.94)
        elseif s.mealPose and string.find(j.name,"Arm",1,true) and not holding and not (eating and side==1) then
            local target = pelvis + forward*.11 + V3(0,.135,0) + right*(side*.105)
            if string.find(j.name,"Upper",1,true) then target = V3.Lerp(j.t.position,target,.55) + right*(side*.14) - V3(0,.12,0) end
            aimJoint(j,target,side == 1 and .82 or .42)
        elseif stride and not (holding and string.find(j.name,"Arm",1,true)) then
            local motion = string.find(j.name,"Arm",1,true) and -step or step
            local target = j.child.position + forward * (motion * side * .16)
            aimJoint(j,target,.78)
        end
    end
    for _,side in ipairs({-1,1}) do
        local prefix=side<0 and "Left" or "Right"
        if holding then
            local hand=tray:TransformPoint(V3(side*.104,.011,-.108))
            poseLimb(prefix.."UpperArm",prefix.."LowerArm",prefix.."Hand",hand,
                right*(side*.52)-V3.up*.82-forward*.15,s.mealTrayWeight)
        elseif eating and side==1 then
            poseLimb("RightUpperArm","RightLowerArm","RightHand",s.grip,right*.65-V3.up*.9,s.gripWeight)
        end
        if seated and s.mealSeat then
            local foot=s.mealSeat+forward*.148+right*(side*.070)
            foot.y=s.mealSeat.y-.155
            poseLimb(prefix.."UpperLeg",prefix.."LowerLeg",prefix.."Foot",foot,
                forward+right*(side*.20),s.seatWeight)
        end
    end
    if s.lunchFeedback then s.lunchFeedback(GetLunchHand("R")) end
    if s.lunchChew and s.lunchChew>.01 then
        local head=bone("Head")
        if head then head.rotation=Q.AngleAxis(-1.7*(1+math.sin(s.now*20))*s.lunchChew,right)*head.rotation end
    end
end

function FailSafely(reason)
    s.error = tostring(reason)
    logger:warnOnce("zaizai-motor",s.error)
    OnDestroy()
    return false
end

function OnDisable() OnDestroy() end
function OnDestroy()
    if s.cleaned then return end
    s.cleaned = true
    if actorAlive() then
        if s.scripted then pcall(changeMotor,false) end
        if s.lunchLocked then pcall(function() s.actor:Immobilize(false) end) end
        if s.touchMoving then pcall(function() s.actor:StopMove() end) end
        pcall(function() s.actor:SetSpeed(s.savedSpeed,1); s.actor.jumpHeight = s.savedJump end)
    end
    if s.touch and live(s.touch.root) then U.Object.Destroy(s.touch.root) end
    if live(s.motor) then U.Object.Destroy(s.motor) end
    s.ready, s.touch, s.motor, s.cc, s.actor, s.scripted = false, nil, nil, nil, nil, false
end
