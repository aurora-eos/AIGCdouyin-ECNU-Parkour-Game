---@id eebaecc5-1bed-4819-8c5e-c25d1b7652d1
---@sourceScriptId 7aca00dc-9b35-42c5-bc2d-616cc89c1f9d
---@referenceName campus-stage-one-lighting.lua
---@displayName 第一段能量设施模板与碰撞隔离
-- Animated transparent/emissive energy is not a diffuse GI receiver.
-- Existing campus building/ground light maps are preserved in their own layers.
local U=CS.UnityEngine
local state={templates=0,collidersDisabled=0,mode="animated-transparent-starlight"}
function Start()
 local cols=self.gameObject:GetComponentsInChildren(typeof(U.Collider),true)
 for i=0,cols.Length-1 do cols[i].enabled=false;state.collidersDisabled=state.collidersDisabled+1 end
 local t=self.transform:Find("第一段星光模型模板")
 state.templates=t and t.childCount or 0
end
function GetState()
 return {templates=state.templates,collidersDisabled=state.collidersDisabled,
  mode=state.mode,bakeReceiver=false,campusGIChanged=false,
  collisionOwner="flower-stage-runtime-colliders"}
end
