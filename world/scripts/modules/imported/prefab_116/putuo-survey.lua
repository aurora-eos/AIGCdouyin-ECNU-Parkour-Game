---@id 0a71d31d-71b1-4296-b791-6ced057e5913
---@sourceScriptId 269e1e4c-8165-4a6d-8c8e-3f5d347f752d
---@referenceName putuo-survey.lua
---@displayName 丽娃星图 · 仔仔开场与岛内路线
-- The native BornPoint is the single entry point. Gameplay modules own their normal phase transitions.
local U = CS.UnityEngine
local V, Q, C = U.Vector3, U.Quaternion, U.Color
local scope = require("official.core.runtime_scope").from(self)
local log = require("official.core.logger").create("liva-island")
local s = { status = "WAIT_ACTOR", nextRecover = 0, endSeen = 0 }

local map = {["spawn"]={["x"]=144.59,["y"]=78.93,["z"]=120.45},["bounds"]={["minX"]=48,["maxX"]=207,["minZ"]=93,["maxZ"]=205},["minY"]=75.7,["roadEnd"]={["x"]=162,["y"]=79.03,["z"]=120.45},["roof"]={["x"]=193,["y"]=89.67,["z"]=158.8},["bridge"]={["x"]=134.94,["y"]=79.64,["z"]=122.75},["riverExit"]={["x"]=110,["y"]=79.622,["z"]=168.8},["riverBanks"]={{116.5,133.2,99},{111.8,134.6,109},{109,136.7,122.75},{108.8,140.3,133},{107.6,149.3,140},{107.5,146.4,154},{105.2,140.5,168},{111.3,133.7,177},{117.6,127.6,184}},["riverRetry"]={["x"]=148,["y"]=79.622,["z"]=155},["landing"]={["x"]=96.551,["y"]=79.134,["z"]=183.212},["mealDoor"]={["x"]=86,["y"]=79.55,["z"]=181},["ends"]={{["position"]={["x"]=194.65,["y"]=89.67,["z"]=159.85},["look"]={["x"]=193,["y"]=89.67,["z"]=158.8}},{["position"]={["x"]=137.19,["y"]=79.64,["z"]=122},["look"]={["x"]=134.94,["y"]=79.64,["z"]=122.75}},{["position"]={["x"]=107.55,["y"]=79.622,["z"]=168.9},["look"]={["x"]=110,["y"]=79.622,["z"]=168.8}},{["position"]={["x"]=86.85,["y"]=79.42,["z"]=182.3},["look"]={["x"]=96.551,["y"]=79.134,["z"]=183.212}}}}
local function supports(m)
 if m.shader.name~='Douyin/AI/PBR/EnvLit_AI' then return false end
 for _,key in ipairs({'_BaseTex','_BaseColor','_ColorPower','_UseVertexColor',
       '_RimPower','_EmissionTex','_EmissionMask','_EmissionColor','_EmissionPower',
       '_ORM','_Metallic','_Smoothness','_AOIntensity'}) do
   if not m:HasProperty(key) then return false end
 end
 return true
end

local function applyMaterial(mat,power)
 local copy=U.Material(mat)
 copy:SetTexture('_EmissionTex',mat:GetTexture('_BaseTex'))
 copy:SetTextureScale('_EmissionTex',mat:GetTextureScale('_BaseTex'))
 copy:SetTextureOffset('_EmissionTex',mat:GetTextureOffset('_BaseTex'))
 copy:SetTexture('_EmissionMask',U.Texture2D.whiteTexture)
 copy:SetColor('_EmissionColor',U.Color.white)
 copy:SetFloat('_EmissionPower',power)
 copy:EnableKeyword('_EMISSION')
 copy:SetColor('_BaseColor',U.Color.black)
 copy:SetFloat('_ColorPower',0)
 copy:SetFloat('_UseVertexColor',0)
 copy:SetFloat('_RimPower',0)
 copy:SetTexture('_ORM',U.Texture2D.whiteTexture)
 copy:SetFloat('_Metallic',1)
 copy:SetFloat('_Smoothness',0)
 copy:SetFloat('_AOIntensity',0)
 return copy
end



local function live(o) return o ~= nil and not o:IsNull() end
local function vec(p) return V(p.x, p.y, p.z) end
local function flatDistance(a,b) return V(a.x-b.x,0,a.z-b.z).magnitude end

local function floorAt(p)
    local hits = U.Physics.RaycastAll(p + V(0,.9,0), V.down, 3)
    local floor
    for i = 0, hits.Length - 1 do
        local h = hits[i]
        if not h.collider.isTrigger and h.normal.y > .56 and not s.actions.OwnsCollider(h.collider) then
            if not floor or h.point.y > floor.y then floor = h.point end
        end
    end
    return floor
end

local function deck(name, top, w, length, rotation, material)
    local o = U.GameObject(name)
    o.transform:SetParent(s.terrainSupport.transform,true)
    o.transform.position = top
    if rotation then o.transform.rotation = rotation end
    local box = o:AddComponent(typeof(U.BoxCollider))
    box.center, box.size = V(0,-.13,0), V(w,.26,length)
    if material then
        local surface = U.GameObject.CreatePrimitive(U.PrimitiveType.Cube)
        surface.name = "路线表面"
        surface.transform:SetParent(o.transform,false)
        surface.transform.localPosition = V(0,-.055,0)
        surface.transform.localScale = V(w,.11,length)
        surface:GetComponent(typeof(U.Collider)).enabled = false
        surface:GetComponent(typeof(U.Renderer)).sharedMaterial = material
    end
    return o
end

local function material(name, tint)
    local shaders = { "Universal Render Pipeline/Lit", "Standard" }
    for _, shaderName in ipairs(shaders) do
        local shader = U.Shader.Find(shaderName)
        if live(shader) then
            local m = U.Material(shader)
            m.name, m.color = name, tint
            if m:HasProperty("_Smoothness") then m:SetFloat("_Smoothness", .27) end
            s.materials[#s.materials+1] = m
            return m
        end
    end
end

local function segment(name, a, b, w, surface)
    local d = b-a
    return deck(name,(a+b)*.5,w,d.magnitude+.22,Q.LookRotation(d,V.up),surface)
end

local function useIslandSurface()
    s.terrainSupport = U.GameObject("丽娃星图 · 岛内衔接地面")
    s.terrainSupport.transform:SetParent(self.transform,false)
    s.materials = {}
    local stone = material("校园浅砂石铺面", C(.71,.70,.62,1))
    local campus = self.transform.parent
    local paving = campus and campus:Find("岛内校园 · 原场景恢复/校门与大草坪/校门前 · 原浅色石材铺装")
    local pavingRenderer = live(paving) and paving:GetComponentInChildren(typeof(U.Renderer),true)
    if live(stone) and pavingRenderer and live(pavingRenderer) then
        local original = pavingRenderer.sharedMaterial
        if live(original) and original:HasProperty("_BaseTex") then
            local tex = original:GetTexture("_BaseTex")
            if live(tex) then
                local property = stone:HasProperty("_BaseMap") and "_BaseMap" or "_MainTex"
                stone:SetTexture(property,tex)
                stone:SetTextureScale(property,U.Vector2(1.18,2.3))
                stone.color = C(.96,.95,.90,1)
            end
        end
    end
    local terminal = vec(map.landing)
    local born = vec(map.spawn)
    local ground = floorAt(born)
    local startY = ground and ground.y or born.y - .10
    local path = V(born.x + .5,startY + .018,born.z)
    segment("原生出生点至校门", path, V(152.3,map.roadEnd.y-.10,born.z),5.4,stone)
    segment("校门内草坪热身", V(152.3,map.roadEnd.y-.10,born.z), vec(map.roadEnd),5.4,stone)
    deck("群贤堂楼顶 · 安全落脚面",vec(map.roof),7.8,8.0,nil,nil)
    deck("丽虹桥 · 梯前落脚面",vec(map.bridge),10.4,6.3,nil,stone)
    deck("丽娃河 · 战败返回岸边",vec(map.riverRetry),5.5,5.4,nil,stone)
    deck("丽娃河岸 · 起飞机位",vec(map.riverExit),7.8,7.4,nil,stone)
    deck("河西食堂 · 降落平台",terminal,7,7,nil,stone)
    local door = vec(map.mealDoor)
    local ramp = V(90.9,79.21,181.6)
    segment("食堂门前连续通道",terminal,ramp,3.25,stone)
    segment("食堂入口 · 石阶缓坡接缝",ramp,V(door.x + .25,door.y - .09,door.z),3.25,stone)
end

local function useRiverSurface()
    local campus = self.transform.parent
    local source = campus and campus:Find("岛内校园 · 原场景恢复/丽娃河与丽虹桥 · 原有水岸资产/丽娃河 · 原有水面样式")
    if not live(source) then return end
    local renderer = source:GetComponentInChildren(typeof(U.Renderer),true)
    if not live(renderer) or not live(renderer.sharedMaterial) then return end
    local rows = {}
    for index, row in ipairs(map.riverBanks) do
        if index>1 then
            local before=map.riverBanks[index-1]
            local steps=math.ceil((row[3]-before[3])/2.1)
            for i=1,steps-1 do
                local t=i/steps
                local k=t*t*(3-2*t)
                rows[#rows+1]={before[1]+(row[1]-before[1])*k,before[2]+(row[2]-before[2])*k,before[3]+(row[3]-before[3])*t}
            end
        end
        rows[#rows+1]=row
    end
    local v=CS.System.Array.CreateInstance(typeof(V),#rows*2)
    local uv=CS.System.Array.CreateInstance(typeof(U.Vector2),#rows*2)
    local triangles=CS.System.Array.CreateInstance(typeof(CS.System.Int32),(#rows-1)*6)
    for i,row in ipairs(rows) do
        local a=(i-1)*2
        v[a],v[a+1]=V(row[1],78.905,row[3]),V(row[2],78.905,row[3])
        uv[a],uv[a+1]=U.Vector2((row[1]-108)/19,(row[3]-99)/25),U.Vector2((row[2]-108)/19,(row[3]-99)/25)
        if i<#rows then
            local j=(i-1)*6
            triangles[j],triangles[j+1],triangles[j+2]=a,a+2,a+3
            triangles[j+3],triangles[j+4],triangles[j+5]=a,a+3,a+1
        end
    end
    local mesh=U.Mesh()
    mesh.name="丽娃河 · 连续河岸轮廓"
    mesh.vertices=v
    mesh.uv=uv
    mesh.triangles=triangles
    mesh:RecalculateNormals()
    mesh:RecalculateBounds()
    local water=U.GameObject("丽娃河 · 原有水面")
    water.transform:SetParent(s.terrainSupport.transform,true)
    water:AddComponent(typeof(U.MeshFilter)).sharedMesh=mesh
    local surface=water:AddComponent(typeof(U.MeshRenderer))
    surface.sharedMaterial=renderer.sharedMaterial
    surface.shadowCastingMode=U.Rendering.ShadowCastingMode.Off
    s.water,s.waterMesh=water,mesh
end

local bakedReceivers = {
    {"岛内校园 · 原场景恢复/群贤堂、思群堂与校园建筑群/大夏大学旧址西侧配楼",2},
    {"岛内校园 · 原场景恢复/群贤堂、思群堂与校园建筑群/大夏大学旧址东侧配楼",2},
    {"岛内校园 · 原场景恢复/群贤堂、思群堂与校园建筑群/校史风貌区 · 办公楼",2},
    {"岛内校园 · 原场景恢复/群贤堂、思群堂与校园建筑群/老图书馆",2},
    {"岛内校园 · 原场景恢复/群贤堂、思群堂与校园建筑群/科学会堂",2},
    {"岛内校园 · 原场景恢复/群贤堂、思群堂与校园建筑群/林荫道远景 · 校园配楼",2},
    {"岛内校园 · 原场景恢复/共青场与食堂前庭/体育馆 · 共青场西侧",2},
    {"岛内校园 · 原场景恢复/共青场与食堂前庭/理科大楼",2},
    {"岛内校园 · 原场景恢复/共青场与食堂前庭/理科三馆",3},
    {"河西食堂 · 河东内饰完整迁移",10}
}

local function showBakedLighting()
    s.baked = s.baked or {}
    local campus = self.transform.parent
    if not live(campus) then return end
    for _, row in ipairs(bakedReceivers) do
        local path, index = row[1], row[2]
        if not s.baked[path] then
            local model = campus:Find(path)
            local renderer = live(model) and model:GetComponentInChildren(typeof(U.Renderer),true)
            if renderer and live(renderer) then
                local original, changed = renderer.sharedMaterials, renderer.sharedMaterials
                local source = index < original.Length and original[index] or nil
                if live(source) and supports(source) and source:GetTexture("_BaseTex") then
                    local copy = applyMaterial(source,1.0)
                    changed[index] = copy
                    renderer.sharedMaterials = changed
                    s.baked[path] = { renderer=renderer, materials=original }
                    s.materials[#s.materials+1] = copy
                    s.bakedCount = (s.bakedCount or 0) + 1
                end
            end
        end
    end
end

local function openGateCamera(actor)
    local base = CS.DouyinCameraService.GetCamera()
    if not live(base) then return end
    local o=U.GameObject("丽娃星图 · 校门全景")
    o.transform:SetParent(self.transform,true)
    local camera=o:AddComponent(typeof(U.Camera))
    camera:CopyFrom(base)
    camera.depth, camera.fieldOfView=base.depth+6,64
    local point=vec(map.spawn)
    camera.transform.position=point+V(-7.65,2.03,0)
    local look=point+V(7,3.64,0)
    camera.transform.rotation=Q.LookRotation(look-camera.transform.position,V.up)
    s.introCamera,s.mainCamera,s.introStart=camera,base,U.Time.unscaledTime
    actor.rotation=Q.Euler(0,-90,0)
end

local function tickGateCamera(position, dt)
    local camera=s.introCamera
    if not live(camera) then return end
    if not s.introRelease then
        local moving=flatDistance(position,vec(map.spawn))>.16 or s.actions.IsTouchMovementHeld()
        local jumping=position.y>map.spawn.y+.14
        if moving or jumping or U.Time.unscaledTime-s.introStart>8.7 then s.introRelease=0 end
    end
    if s.introRelease then
        s.introRelease=s.introRelease+dt
        local target=s.mainCamera
        if live(target) then
            local k=1-math.exp(-dt*10)
            camera.transform.position=V.Lerp(camera.transform.position,target.transform.position,k)
            camera.transform.rotation=Q.Slerp(camera.transform.rotation,target.transform.rotation,k)
            camera.fieldOfView=camera.fieldOfView+(target.fieldOfView-camera.fieldOfView)*k
        end
        if s.introRelease>=.48 then U.Object.Destroy(camera.gameObject);s.introCamera=nil end
    end
end

local function markGuidance(index)
    if index <= s.endSeen or not s.npc then return end
    s.endSeen = index
    local item = map.ends[index]
    s.npc.ShowGuide(vec(item.position),vec(item.look))
    if index == 3 and s.first then s.first.Say("仔仔，战机就在河岸，下一站去河西食堂。",3.0,"flower") end
end

local function presentMilestones()
    local one, two, three, four = s.one, s.two, s.three, s.four
    local first = one and one.GetState()
    local second = two and two.GetState()
    if first and (first.phase == "CINEMATIC" or first.complete) then markGuidance(1) end
    if second and second.complete then markGuidance(2) end
    if three and three.GetState().complete then markGuidance(3) end
    if four and four.IsComplete() then markGuidance(4) end
end

local function guideToShard(a)
    if s.openingEnded or not s.npc then return end
    local target,collected=s.first.GetOpeningTarget()
    if collected then
        s.npc.FinishOpeningGuide()
        if live(s.openingRing) then U.Object.Destroy(s.openingRing) end
        s.openingEnded=true
    elseif target and not s.openingGuideStarted then
        local position=vec(map.spawn)+V(2.15,0,-1.92)
        local ground=floorAt(position)
        position.y=ground and ground.y or position.y-.52
        s.npc.ShowOpeningGuide(position,a.position,target)
        local shader=U.Shader.Find("Sprites/Default")
        if live(shader) then
            local ring=U.GameObject("校门 · 首枚碎片的金色起跳标记")
            ring.transform:SetParent(s.terrainSupport.transform,true)
            local line=ring:AddComponent(typeof(U.LineRenderer))
            line.useWorldSpace=true
            line.loop=true
            line.positionCount=56
            line.startWidth=.058
            line.endWidth=.058
            line.numCapVertices=4
            local material=U.Material(shader)
            material.color=C(1,.79,.30,.89)
            line.sharedMaterial=material
            s.materials[#s.materials+1]=material
            for i=0,55 do
                local angle=i*2*math.pi/56
                local p=target+V(math.cos(angle)*1.04,-1.5,math.sin(angle)*1.04)
                local below=floorAt(p)
                if below then p.y=below.y+.022 end
                line:SetPosition(i,p)
            end
            s.openingRing=ring
        end
        s.openingGuideStarted=true
    end
end

local function setup(a)
    if not scope or not live(a.gameObject) then return false end
    s.actions = scope:GetScript("flower-lion-actions.lua")
    s.first = scope:GetScript("campus-first-segment.lua")
    s.npc = scope:GetScript("campus-route-v5.lua")
    s.one = scope:GetScript("campus-stage-one.lua")
    s.two = scope:GetScript("campus-stage-two.lua")
    s.three = scope:GetScript("campus-stage-three.lua")
    s.four = scope:GetScript("campus-stage-four.lua")
    local campus = self.transform.parent
    s.shard = campus and campus:Find("校门金蓝星图碎片模板") or nil
    if not s.actions or not s.first or not live(s.shard) then return false end
    s.actor, s.guide = a, {t = a.gameObject.transform}
    if not s.actions.Initialize(a,s.guide) then return false end
    s.actions.SetSafeArea(map.bounds, vec(map.spawn))
    if not live(s.terrainSupport) then useIslandSurface() end
    pcall(function() CS.DouyinCameraService.SetYaw(90); CS.DouyinCameraService.SetDistance(5.2) end)
    pcall(openGateCamera,a)
    s.status = "READY"
    return true
end

function Update()
    local a = CS.DouyinActorService.GetLocalActor()
    if not a or not live(a.gameObject) then return end
    if s.status ~= "READY" and not setup(a) then return end
    if not live(s.water) and U.Time.unscaledTime >= (s.nextWaterTry or 0) then
        s.nextWaterTry = U.Time.unscaledTime + 1
        local ok, why=pcall(useRiverSurface)
        if not ok then s.waterError=tostring(why);log:warnOnce("river",s.waterError) end
    end
    if (s.bakedCount or 0) < #bakedReceivers and U.Time.unscaledTime >= (s.nextBakeTry or 0) then
        s.nextBakeTry = U.Time.unscaledTime + 2
        local ok, why = pcall(showBakedLighting)
        if not ok then log:warnOnce("baked-campus",tostring(why)) end
    end
    local dt = math.min(.08, math.max(0,U.Time.deltaTime))
    local ok, why = pcall(s.actions.Tick,a,s.guide,dt,false)
    if not ok then
        s.actions.FailSafely(why)
        s.status = "ACTOR_RECOVERY"
        log:warnOnce("native-avatar",tostring(why))
        return
    end
    tickGateCamera(a.position,dt)
    local ran, errorText = pcall(s.first.Tick,a,s.guide,true,s.shard,s.introCamera,s.npc)
    if not ran then log:warnOnce("journey",tostring(errorText)); s.error = tostring(errorText) end
    if ran then guideToShard(a) end
    presentMilestones()
    if s.npc then
        s.npc.TickGuide(dt)
        if not s.castError then
            local ok, why = pcall(s.npc.TickCampusLife,a.position,dt)
            if not ok then s.castError=tostring(why);log:warnOnce("campus-life",s.castError) end
        end
    end
    if a.position.y < map.minY and U.Time.unscaledTime >= s.nextRecover then
        s.nextRecover = U.Time.unscaledTime + 1
        local progress = s.endSeen
        local at = progress == 3 and map.riverExit or progress == 4 and map.landing
            or progress == 2 and map.bridge or progress == 1 and map.roof or map.spawn
        s.actions.WarpTo(vec(at) + V(0,.03,0))
    end
end

function LateUpdate()
    if s.first then s.first.LateTick() end
end

function GetIslandState()
    local terrain = U.Terrain.activeTerrain
    local size = live(terrain) and terrain.terrainData.size or nil
    local p = s.actor and s.actor.position
    return { status = s.status, nativeAvatar = true, lastGuide = s.endSeen, error = s.error, castError=s.castError,
        restoredWater=live(s.water),waterError=s.waterError,bakedCampusMaterials=s.bakedCount or 0,
        introCamera=live(s.introCamera),
        spawn = map.spawn, position = p and { x=p.x,y=p.y,z=p.z }, bounds = map.bounds,
        terrain = size and { x=size.x,y=size.y,z=size.z } }
end

function OnDestroy()
    if s.actions then pcall(s.actions.OnDestroy) end
    if s.npc then pcall(s.npc.OnDestroy) end
    if live(s.terrainSupport) then U.Object.Destroy(s.terrainSupport) end
    if live(s.waterMesh) then U.Object.Destroy(s.waterMesh) end
    if live(s.introCamera) then U.Object.Destroy(s.introCamera.gameObject) end
    for _, item in pairs(s.baked or {}) do
        if live(item.renderer) then item.renderer.sharedMaterials = item.materials end
    end
    for _, m in ipairs(s.materials or {}) do if live(m) then U.Object.Destroy(m) end end
end
