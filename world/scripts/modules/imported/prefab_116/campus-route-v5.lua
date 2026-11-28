---@id 707d0d0a-8fe3-4dcd-9a88-6d15c0f3fcc6
---@sourceScriptId 02a74266-26db-46ad-8c2d-9ff0c357f6c2
---@referenceName campus-route-v5.lua
---@displayName 花狮娘段末指引与双人用餐
-- The original Flower Lion rig serves as the checkpoint guide and dining companion.
local U = CS.UnityEngine
local V, Q = U.Vector3, U.Quaternion
local scope = require("official.core.runtime_scope").from(self)
local s = {time = 0}
local function live(o) return o ~= nil and not o:IsNull() end

local function disablePhysics(object)
    for _, kind in ipairs({typeof(U.Collider),typeof(U.Animator),typeof(U.Animation)}) do
        local parts = object:GetComponentsInChildren(kind,true)
        for i = 0, parts.Length-1 do parts[i].enabled = false end
    end
end

local function captureBones(model)
    local bones = {}
    local renderers = model:GetComponentsInChildren(typeof(U.SkinnedMeshRenderer),true)
    for i = 0, renderers.Length-1 do
        local r = renderers[i]
        r.enabled = true
        for j = 0, r.bones.Length-1 do
            local t = r.bones[j]
            if live(t) then
                bones[t.name] = { t=t, rest=t.localRotation,
                    pitch=t:InverseTransformDirection(model.transform.right),
                    yaw=t:InverseTransformDirection(model.transform.up),
                    roll=t:InverseTransformDirection(model.transform.forward) }
            end
        end
    end
    return bones
end

local function create()
    if live(s.model) then return true end
    local campus = self.transform.parent
    local template = campus and campus:Find("花狮娘角色模板") or nil
    if not live(template) then return false end
    local model = U.Object.Instantiate(template.gameObject,self.transform)
    model.name = "花狮娘 · 校园引导员"
    model.transform.localScale = V.one*.88
    disablePhysics(model)
    local bones = captureBones(model)
    if not bones.pelvis then U.Object.Destroy(model); return false end
    s.library = scope and scope:GetScript("flower-lion-pose-library.lua")
    if not s.library then U.Object.Destroy(model); return false end
    s.model, s.bones, s.start = model, bones, s.time
    model:SetActive(true)
    return true
end

local function orient(p, facing)
    local d = V(facing.x,0,facing.z)
    s.model.transform.position = p
    if d.sqrMagnitude > .001 then s.model.transform.rotation = Q.LookRotation(d,V.up) end
end

function ShowGuide(position, target)
    if s.dining then return end
    s.pending = { position=position, facing=target-position }
end

function ShowOpeningGuide(position, player, target)
    if s.opening or s.dining then return end
    s.pending = {position=position, facing=player-position, target=target}
end

function GetOpeningSpeechAnchor()
    if s.opening and live(s.model) then
        local head = s.bones.hood and s.bones.hood.t
        if live(head) then return head.position+V.up*.57 end
    end
end

function FinishOpeningGuide()
    if s.pending and s.pending.target then s.pending=nil end
    if s.opening and live(s.model) then s.model:SetActive(false) end
    s.opening=nil
end

local function setPose(bones, rotations)
    for name, b in pairs(bones) do
        local e = rotations[name]
        if live(b.t) then
            b.t.localRotation = e and b.rest * Q.AngleAxis(e[1],b.pitch)
                * Q.AngleAxis(-e[2],b.yaw) * Q.AngleAxis(-e[3],b.roll) or b.rest
        end
    end
end

local function openingPose(t, rotations)
    local opening=s.opening
    local turn=math.min(1,math.max(0,(t-1.35)/1.05))
    local toward=opening.target-opening.position
    toward.y=0
    local face=(opening.facing.normalized+toward.normalized*turn).normalized
    orient(opening.position,face)
    setPose(s.bones,rotations)
    if turn<=0 or not s.bones.arm_R or not s.bones.forearm_R then return end
    local arm=s.bones.arm_R.t
    local forearm=s.bones.forearm_R.t
    local current=forearm.position-arm.position
    local target=opening.target-arm.position+V(0,-.24,0)
    if current.sqrMagnitude>.001 and target.sqrMagnitude>.001 then
        arm.rotation=Q.Slerp(arm.rotation,Q.FromToRotation(current,target)*arm.rotation,turn*.91)
    end
end

local campusGroups = {
    {name="入口林荫道", center=V(161,78.31,120), rows={
        {157,78.31,110.9,1,38},{158,78.31,112.4,2,196},
        {163,78.31,129.3,3,80,3.5},{167,78.31,131.5,6,245}}},
    {name="大草坪与礼堂外", center=V(190,78.31,139), rows={
        {170.4,78.32,130.2,6,54},{171.6,78.32,131.3,3,234},{177.2,78.31,114.1,2,87,5},
        {195.7,78.31,136.8,1,187},{197.4,78.31,137.6,6,293},
        {204.5,78.31,147.1,2,199,2.3}}},
    {name="图书馆与水岸", center=V(131,78.31,140), rows={
        {115.6,78.31,124.6,1,91},{116.8,78.31,125.6,3,254},
        {151.0,78.31,137.3,2,185,3.2},{151.1,78.31,154.0,6,353,3.6},
        {149.9,78.31,168,3,190},{145.6,78.31,171,1,12}}},
    {name="共青场", center=V(87,79.06,132), rows={
        {78.6,79.04,130.7,4,0,10,true},{89.4,79.04,121.5,5,180,9,true},
        {83.4,79.04,135.8,4,90,7,true},{90.2,79.04,136.1,5,267},
        {94.8,79.04,137.6,4,88},{85.1,79.04,141.8,5,199},
        {81.6,79.04,138.8,6,112},{95.8,79.04,127.8,5,180,7,true}}},
    {name="河西食堂外", center=V(94,78.31,186), rows={
        {97.8,78.31,177.4,1,56},{98.8,78.31,177.9,2,232},
        {101.8,78.31,189.3,3,175,2.9},{94.2,78.31,192.4,6,92}}}
}
local studentNames = {"象牙开衫","燕麦卫衣","蓝灰背包","薄荷运动服","砖红运动服","珊瑚卫衣"}
s.peopleClock, s.people = 0, {}

local function campusStudent(template, section, data, phase)
    if not live(template) then return nil end
    local model = U.Object.Instantiate(template.gameObject, self.transform)
    model.name = section.." · "..studentNames[data[4]]
    model.transform.localScale = V.one
    disablePhysics(model)
    local bones = captureBones(model)
    if not bones.thigh_L or not bones.forearm_R then U.Object.Destroy(model); return nil end
    model:SetActive(true)
    return {model=model,bones=bones,base=V(data[1],data[2],data[3]),heading=data[5],
        distance=data[6],run=data[7],phase=phase,time=0}
end

local function poseCampusStudent(person, dt)
    local model, bones = person.model, person.bones
    local t = person.time + person.phase
    local direction = (Q.Euler(0, person.heading, 0) * V.forward)
    local walking, stride, bob = person.distance ~= nil, 0, 0
    if walking then
        local length = person.distance
        local speed = person.run and 2.0 or .82
        local elapsed = t % ((length/speed)*2 + 2.0)
        local goingBack = elapsed > length/speed+1
        local travelled = math.max(0,math.min(length,goingBack and (elapsed-length/speed-1)*speed or elapsed*speed))
        local moving = travelled > .03 and travelled < length-.03
        if goingBack then travelled = length - travelled end
        local strideRate = person.run and 13 or 8.4
        stride = moving and math.sin(t*strideRate) or 0
        bob = math.abs(stride)*(person.run and .045 or .024)
        model.transform.position = person.base + direction*travelled + V(0,bob,0)
        model.transform.rotation = Q.Euler(0,person.heading + (goingBack and 180 or 0),0)
    else
        model.transform.position = person.base
        model.transform.rotation = Q.Euler(0,person.heading,0)
    end
    local leg = stride*(person.run and 29 or 19)
    local arm = stride*(person.run and 22 or 13)
    local bend = person.run and -42 or -10
    local look = 8*math.sin(t*.51)
    setPose(bones,{
        thigh_L={leg,0,0},thigh_R={-leg,0,0},shin_L={math.max(0,leg),0,0},shin_R={math.max(0,-leg),0,0},
        arm_L={-arm-2,0,0},arm_R={arm-3,0,0},forearm_L={bend,0,0},forearm_R={bend,0,0},
        chest={person.run and 6 or 1.5*math.sin(t*1.1),look*.18,0},hood={2*math.sin(t*.9),look,-1.5*math.sin(t*.63)}
    })
    person.time = person.time + dt
end

function TickCampusLife(position, dt)
    s.peopleClock = s.peopleClock + dt
    if s.peopleClock < .075 then return end
    local step = s.peopleClock
    s.peopleClock = 0
    if not live(s.campusTemplates) then
        local parent = self.transform.parent
        s.campusTemplates = parent and parent:Find("岛内校园 · 原场景恢复/校园学生 · 远近分区模板")
        if not live(s.campusTemplates) then return end
    end
    for index, group in ipairs(campusGroups) do
        local offset = position - group.center
        local distance = offset.x*offset.x + offset.z*offset.z
        local showing = distance < 64^2
        local people = s.people[index]
        if showing and not people then
            people = { entries={} }
            s.people[index] = people
        end
        if people then
            if not showing and distance>76^2 then
                for _,person in ipairs(people.entries) do
                    if live(person.model) then U.Object.Destroy(person.model) end
                end
                s.people[index] = nil
            else
                if showing and #people.entries < #group.rows then
                    local i = #people.entries + 1
                    local row = group.rows[i]
                    local kind = row[4]
                    local template = s.campusTemplates:Find("校园生活模板 "..kind.." · "..studentNames[kind])
                    local added = campusStudent(template,group.name,row,1.27*i)
                    if added then people.entries[i] = added end
                end
                for _,person in ipairs(people.entries) do
                    if live(person.model) then poseCampusStudent(person,step) end
                end
            end
        end
    end
end

local function trayForCompanion(tableAt, facing)
    local objects = U.Resources.FindObjectsOfTypeAll(typeof(U.Transform))
    local fallback
    for i = 0, objects.Length-1 do
        local t = objects[i]
        if t.name == "花狮娘能量套餐模板" and t.gameObject.scene:IsValid() then fallback=t end
        if t.name == "花狮娘能量套餐 · 可夹取分件模板" and t.gameObject.scene:IsValid() then
            fallback = t
            break
        end
    end
    if fallback then
            local t = fallback
            local tray = U.Object.Instantiate(t.gameObject,self.transform)
            tray.name = "花狮娘的餐盘"
            tray:SetActive(true)
            disablePhysics(tray)
            local renderers = tray:GetComponentsInChildren(typeof(U.Renderer),true)
            if renderers.Length > 0 then
                local b = renderers[0].bounds
                for n = 1, renderers.Length-1 do b:Encapsulate(renderers[n].bounds) end
                local span = math.max(b.size.x,b.size.z)
                if span > .01 then tray.transform.localScale = tray.transform.localScale*(.47/span) end
                tray.transform.rotation = Q.LookRotation(facing,V.up)
                local box = renderers[0].bounds
                for n = 1, renderers.Length-1 do box:Encapsulate(renderers[n].bounds) end
                tray.transform.position = tray.transform.position + tableAt - V(box.center.x,box.min.y,box.center.z)
            end
            s.portions = {}
            local names={lionlunch_ricebitea="first",lionlunch_ricebiteb="rice",lionlunch_drumstick="leg",lionlunch_carrot="greens"}
            local parts=tray:GetComponentsInChildren(typeof(U.Transform),true)
            for j=0,parts.Length-1 do
                local part=parts[j]
                local name=names[string.lower(part.name)]
                if name then s.portions[name]={t=part,base=part.localPosition,scale=part.localScale} end
            end
            return tray
    end
end

function SeatCompanion(pelvis, facing, tableAt)
    if not create() then return false end
    s.dining = {pelvis=pelvis, facing=facing, table=tableAt, age=0, pose="place"}
    s.pending = nil
    orient(pelvis,facing)
    if not live(s.tray) then s.tray = trayForCompanion(tableAt,facing) end
    return true
end

function TickMeal(phase, age)
    if not s.dining then return end
    if phase == "FIRST_BITE" or phase == "FEAST" then
        local staggered = math.max(0,age-.35)
        s.dining.pose = phase == "FIRST_BITE" and "rice" or staggered < 2.35 and "rice" or staggered < 5.2 and "leg" or "greens"
        s.dining.age = s.dining.pose == "greens" and staggered-5.2 or s.dining.pose == "leg" and staggered-2.35 or staggered
        s.dining.portion = phase == "FIRST_BITE" and "first" or s.dining.pose
    else
        s.dining.pose = (phase == "FAREWELL" and "farewell") or (phase == "FULL" and "full") or "place"
        s.dining.age = age
        s.dining.portion = nil
    end
end

local function bite()
    local item = s.portions and s.portions[s.dining.portion]
    local head = s.bones.hood and s.bones.hood.t
    if not item or not live(item.t) or not live(head) then return end
    local t = math.min(1, s.dining.age / (s.dining.pose == "leg" and 2.85 or 2.35))
    local function smooth(lo,hi)
        local q=math.max(0,math.min(1,(t-lo)/(hi-lo)))
        return q*q*(3-2*q)
    end
    local k=smooth(.18,.53)*(1-smooth(.68,.94))
    local mouth=s.model.transform:TransformPoint(V(-.0013,1.1175,.2529))
    local fore=s.bones.forearm_R and s.bones.forearm_R.t
    if live(fore) then mouth=V.Lerp(fore.position+s.model.transform.forward*.16,mouth,smooth(.34,.53)) end
    item.t.position=V.Lerp(item.t.parent:TransformPoint(item.base),mouth,k)+V.up*math.sin(k*math.pi)*.035
    item.t.localScale=item.scale*(1-smooth(.56,.68)*.99)
end

function TickGuide(dt)
    s.time = s.time + dt
    if s.pending and (not s.nextTry or s.time >= s.nextTry) then
        s.nextTry = s.time + .7
        if create() then
            orient(s.pending.position,s.pending.facing)
            s.model:SetActive(true)
            s.opening=s.pending.target and s.pending or nil
            s.start, s.pending = s.time, nil
        end
    end
    if not live(s.model) then return end
    if s.dining then
        setPose(s.bones,s.library.SampleLunch(s.dining.pose,s.dining.age))
        local pelvis = s.bones.pelvis.t
        if live(pelvis) then s.model.transform.position = s.model.transform.position + s.dining.pelvis - pelvis.position end
        bite()
    else
        local t = s.time-s.start
        local wave = s.library.GetDefinitions().Wave
        local pose=s.library.Sample(wave and t < wave.duration and "Wave" or "Idle",t).rotations
        if s.opening then openingPose(t,pose)
        elseif s.model.activeSelf then setPose(s.bones,pose) end
    end
end

function GetGuideState()
    local count=0
    for _,cluster in pairs(s.people) do count=count+#cluster.entries end
    return { ready=live(s.model), opening=s.opening~=nil, dining=s.dining~=nil, meal=s.dining and s.dining.pose,
        trays=live(s.tray) and 2 or nil, outdoorStudents=count }
end

function OnDestroy()
    for _,cluster in pairs(s.people) do
        for _,person in ipairs(cluster.entries) do if live(person.model) then U.Object.Destroy(person.model) end end
    end
    s.people={}
    if live(s.tray) then U.Object.Destroy(s.tray) end
    if live(s.model) then U.Object.Destroy(s.model) end
    s.model,s.tray,s.dining,s.pending = nil,nil,nil,nil
end
