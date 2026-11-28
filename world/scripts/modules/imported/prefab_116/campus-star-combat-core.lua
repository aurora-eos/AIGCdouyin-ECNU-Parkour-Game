---@id 8f4f853e-c119-4ca9-9081-f02d0c23bf3d
---@sourceScriptId 08052bf3-d11e-47b6-90f6-d32e3cc9ac30
---@referenceName campus-star-combat-core.lua
---@displayName 丽娃星鳞兽战斗与星光余额核心
-- Pure Lua. No scene, UI, storage, character movement or automatic fragment grant.
-- The controller is the authority for real projectile/hazard/pickup contacts.
local VERSION=1
local ids={"pistol","dynamite","boomerang","cannon"}
local defaults={
 pistol={id="pistol",name="星光水弹枪",price=0,kind="projectile",damage=.75,cooldown=.68,speed=20,range=46,radius=.18,lifetime=2.7},
 dynamite={id="dynamite",name="星爆炸药包",price=40,kind="bomb",damage=7.2,cooldown=4.8,speed=10,range=16,radius=5.0,fuse=1.25,lifetime=2.3},
 boomerang={id="boomerang",name="回旋星刃",price=80,kind="boomerang",damage=3.0,cooldown=3.4,speed=14,range=14,radius=.55,returnAfter=.85,lifetime=2.3},
 cannon={id="cannon",name="丽娃星光炮",price=120,kind="charged",damage=13.5,cooldown=6.2,speed=25,range=55,radius=.42,minCharge=.18,fullCharge=1.2,lifetime=2.7},
}
local aliases={gun="pistol",water_gun="pistol",star_pistol="pistol",bomb="dynamite",star_bomb="dynamite",blade="boomerang",star_blade="boomerang",star_cannon="cannon"}
local enemySpecs={
 bubbles={warning=1.25,active=3.15,burstCount=3,burstSpacing=.28,speed=8.2,radius=.50,avoid="horizontal"},
 wave={warning=1.40,active=1.65,speed=6.0,radius=.60,jumpClearance=.42,avoid="jump"},
 dive={warning=1.50,active=.80,radius=2.45,avoid="leave_marked_area"},
 shield={warning=1.10,active=2.60,damageReduction=.35,coreSeconds=2.15,coreMultiplier=1.35,avoid="core_opportunity"},
}
local patterns={
 {"bubbles","wave"},
 {"bubbles","dive","wave","shield","bubbles","wave"},
 {"wave","dive","bubbles","shield","dive","wave"},
}
local s,config,weapons
local function finite(v)return type(v)=="number"and v==v and v~=math.huge and v~=-math.huge end
local function clamp(v,a,b)return math.max(a,math.min(b,v))end
local function integer(v)return finite(v)and v>=0 and v<=1000000000 and v==math.floor(v)end
local function copy(v)
 if type(v)~="table"then return v end
 local r={};for k,x in pairs(v)do r[k]=copy(x)end;return r
end
local function vector(v)
 if not v then return nil end
 local ok,x,y,z=pcall(function()return v.x,v.y,v.z end)
 if not ok or not finite(x)or not finite(y)or not finite(z)then return nil end
 return {x=x,y=y,z=z}
end
local function weaponId(id)return aliases[id]or id end
local function ready()return s~=nil end
local function emit(kind,data)
 s.eventSerial=s.eventSerial+1
 local e={type=kind,seq=s.eventSerial,at=s.time,battleId=s.battleId}
 for k,v in pairs(data or {})do e[k]=copy(v)end
 s.events[#s.events+1]=e;return e
end
local function fail(reason)return false,reason end
local function economyEvent(reason)
 emit("economy_changed",{reason=reason,balance=s.balance,historicalTotal=s.historicalTotal,owned=s.owned,equipped=s.equipped})
end
local function currentPhase(hp)
 if hp>config.bossHP*.70 then return 1 elseif hp>config.bossHP*.30 then return 2 else return 3 end
end
local function cancelCharge(reason)
 if not s.charge then return end
 emit("charge_cancelled",{attackId=s.charge.id,weaponId="cannon",reason=reason})
 s.charge=nil
end
local function resetCombat()
 s.health=5;s.bossHP=config.bossHP;s.phase=1;s.invulnerableUntil=-1
 s.battleStarted=nil;s.finishedAt=nil
 s.shieldUntil=-1;s.coreUntil=-1;s.charge=nil;s.nextBossAt=s.time+1.25
 s.bossCursor=0;s.bossAttack=nil;s.playerAttacks={};s.playerAttackOrder={};s.enemyAttacks={};s.heals={};s.healThresholds={}
 s.playerHitIds={};s.cooldowns={};s.battleDamage=0;s.shots=0;s.damageEvents=0;s.successfulHits=0
 for _,id in ipairs(ids)do s.cooldowns[id]=-1 end
end
local function safeOverrides(src)
 local result=copy(defaults)
 for _,id in ipairs(ids)do
  for k,v in pairs((src or {})[id]or {})do
   if k~="id"and k~="price"and k~="name"and k~="kind"and finite(v)and v>0 and v<1000 then result[id][k]=v end
  end
 end
 return result
end
function Initialize(options)
 options=options or {}
 local total=options.historicalTotal or options.totalScore or 0
 local balance=options.initialBalance
 if balance==nil then balance=options.balance end;if balance==nil then balance=total end
 if not integer(total)or not integer(balance)or balance>total then return fail("invalid_initial_economy")end
 local hp=finite(options.bossHP)and clamp(options.bossHP,10,10000)or 100
 config={bossHP=hp,invulnerableSeconds=finite(options.invulnerableSeconds)and clamp(options.invulnerableSeconds,.75,2.5)or 1.25,
  dropHeals=options.dropHeals~=false,weapons=copy(options.weapons or {})}
 weapons=safeOverrides(options.weapons)
 local owned={pistol=true,dynamite=false,boomerang=false,cannon=false}
 for _,id in ipairs(ids)do if options.owned and options.owned[id]==true then owned[id]=true end end
 local equipped=weaponId(options.equipped or "pistol");if not owned[equipped]then equipped="pistol"end
 s={status="SHOP",time=0,frame=0,eventSerial=0,events={},battleSerial=0,battleId="battle-0",attackSerial=0,enemySerial=0,
  balance=balance,historicalTotal=total,owned=owned,equipped=equipped,playerPosition=vector(options.playerPosition)}
 resetCombat();return true,nil,{version=VERSION,status=s.status}
end
function IsReady()return ready()end
function DrainEvents()
 if not ready()then return {}end
 local e=s.events;s.events={};return e
end
-- External scores are cumulative, never a replacement for the spendable wallet.
function SyncHistoricalTotal(total)
 if not ready()then return fail("not_initialized")end
 if not integer(total)then return fail("invalid_total")end
 if total<s.historicalTotal then return fail("historical_total_regressed")end
 local delta=total-s.historicalTotal
 s.historicalTotal=total;s.balance=s.balance+delta
 if delta>0 then economyEvent("new_collected_starlight")end
 return true,nil,{credited=delta,balance=s.balance,historicalTotal=s.historicalTotal}
end
function Purchase(id)
 if not ready()then return fail("not_initialized")end
 id=weaponId(id);local w=weapons[id];if not w then return fail("unknown_weapon")end
 if s.owned[id]then return true,"already_owned",{weaponId=id,spent=0,balance=s.balance}end
 if s.status=="BATTLE"then return fail("battle_active")end
 if s.balance<w.price then return fail("insufficient_starlight")end
 s.balance=s.balance-w.price;s.owned[id]=true
 emit("purchase",{weaponId=id,price=w.price,balance=s.balance,name=w.name});economyEvent("purchase")
 return true,nil,{weaponId=id,spent=w.price,balance=s.balance}
end
function Equip(id)
 if not ready()then return fail("not_initialized")end
 id=weaponId(id);if not weapons[id]then return fail("unknown_weapon")end
 if not s.owned[id]then return fail("weapon_locked")end
 if id==s.equipped then return true,nil,{weaponId=id}end
 cancelCharge("weapon_changed");s.equipped=id
 emit("equip",{weaponId=id,name=weapons[id].name})
 return true,nil,{weaponId=id}
end
-- Resets a combat attempt. Wallet/unlocks are preserved; Initialize starts a new run.
function ResetRun()
 if not ready()then return fail("not_initialized")end
 cancelCharge("attempt_reset");s.status="SHOP";resetCombat()
 emit("combat_reset",{health=5,bossHP=s.bossHP,balance=s.balance,owned=s.owned})
 return true,nil,{status=s.status}
end
function StartBattle()
 if not ready()then return fail("not_initialized")end
 if s.status=="BATTLE"then return fail("already_in_battle")end
 if s.status=="BOSS_DEFEATED"then return fail("already_defeated")end
 resetCombat();s.battleSerial=s.battleSerial+1;s.battleId="battle-"..s.battleSerial;s.status="BATTLE";s.battleStarted=s.time
 emit("battle_started",{health=5,bossHP=s.bossHP,phase=1,weaponId=s.equipped,balance=s.balance,owned=s.owned})
 return true,nil,{battleId=s.battleId}
end
local function attackId()
 s.attackSerial=s.attackSerial+1;return s.battleId.."/player/"..s.attackSerial
end
local function attackPayload(a)
 local w=weapons[a.weaponId]
 return {attackId=a.id,weaponId=a.weaponId,kind=w.kind,name=w.name,damage=a.damage,speed=w.speed,range=w.range,radius=w.radius,
  fuse=w.fuse,returnAfter=w.returnAfter,lifetime=w.lifetime,origin=a.origin,aim=a.aim,charge=a.charge or 0,expiresAt=a.expiresAt}
end
local function fire(w,context,id,charge)
 local a={id=id or attackId(),weaponId=w.id,spawnedAt=s.time,origin=vector(context and context.origin),aim=vector(context and context.aim),
  damage=w.damage,used={},expiresAt=s.time+w.lifetime,charge=charge}
 if charge then a.damage=w.damage*(.40+.60*charge)end
 if w.kind=="bomb"then a.detonateAt=s.time+w.fuse;a.expiresAt=a.detonateAt+.55 end
 if w.kind=="boomerang"then a.returnAt=s.time+w.returnAfter end
 s.playerAttacks[a.id]=a;s.playerAttackOrder[#s.playerAttackOrder+1]=a.id;s.cooldowns[w.id]=s.time+w.cooldown;s.shots=s.shots+1
 -- Keep a small dead-ID history; an ancient attack cannot become valid again.
 while #s.playerAttackOrder>160 do local old=table.remove(s.playerAttackOrder,1);s.playerAttacks[old]=nil end
 local payload=attackPayload(a);emit("player_attack",payload);return true,nil,payload
end
function BeginAttack(context)
 if not ready()then return fail("not_initialized")end
 if s.status~="BATTLE"then return fail("not_in_battle")end
 local w=weapons[s.equipped]
 if s.time<(s.cooldowns[w.id]or -1)then return fail("cooldown")end
 if s.charge then return fail("already_charging")end
 if w.kind=="charged"then
  s.charge={id=attackId(),startedAt=s.time,context=copy(context or {}),ready=false}
  local payload={attackId=s.charge.id,weaponId=w.id,minCharge=w.minCharge,fullCharge=w.fullCharge}
  emit("charge_started",payload);return true,nil,payload
 end
 return fire(w,context)
end
function ReleaseAttack(context)
 if not ready()then return fail("not_initialized")end
 if s.status~="BATTLE"then return fail("not_in_battle")end
 local c=s.charge;if not c then return fail("not_charging")end
 local w=weapons.cannon;local duration=s.time-c.startedAt
 if duration<w.minCharge then cancelCharge("short_hold");return fail("charge_too_short")end
 s.charge=nil
 local ratio=clamp(duration/w.fullCharge,0,1)
 return fire(w,context or c.context,c.id,ratio)
end
local function healDrops(oldHP,newHP)
 if not config.dropHeals then return end
 for i,ratio in ipairs({.80,.50,.20})do
  if not s.healThresholds[i]and oldHP>config.bossHP*ratio and newHP<=config.bossHP*ratio then
   s.healThresholds[i]=true;local id=s.battleId.."/heal/"..i
   s.heals[id]={id=id,consumed=false,created=s.time,threshold=ratio}
   emit("heal_spawn",{id=id,amount=1,threshold=ratio})
  end
 end
end
function DamageBoss(id,hit)
 if not ready()then return fail("not_initialized")end
 if s.status~="BATTLE"then return fail("not_in_battle")end
 local a=s.playerAttacks[id];if not a then return fail("unknown_attack")end
 local w=weapons[a.weaponId]
 if s.time>a.expiresAt and a.explosionFrame~=s.frame then return fail("attack_expired")end
 local slot="impact"
 if w.kind=="boomerang"then
  local leg=type(hit)=="table"and hit.leg or type(hit)=="string"and hit or "outbound"
  if leg~="outbound"and leg~="return"then return fail("invalid_boomerang_leg")end
  if leg=="return"and not a.returning then return fail("not_returning")end
  if leg=="outbound"and a.returning then return fail("outbound_finished")end
  slot=leg
 elseif w.kind=="bomb"and not a.exploded then return fail("bomb_not_exploded")end
 if a.used[slot]then return fail("duplicate_hit")end
 a.used[slot]=true
 local shielded=s.shieldUntil>s.time;local exposed=s.coreUntil>s.time
 local factor=shielded and enemySpecs.shield.damageReduction or exposed and enemySpecs.shield.coreMultiplier or 1
 local damage=math.min(s.bossHP,a.damage*factor);local old=s.bossHP
 s.bossHP=math.max(0,s.bossHP-damage);s.battleDamage=s.battleDamage+damage;s.successfulHits=s.successfulHits+1;s.damageEvents=s.damageEvents+1
 emit("boss_hit",{attackId=id,weaponId=a.weaponId,leg=slot,rawDamage=a.damage,damage=damage,shielded=shielded,exposed=exposed,bossHP=s.bossHP,maxBossHP=config.bossHP})
 healDrops(old,s.bossHP)
 local phase=currentPhase(s.bossHP)
 if phase~=s.phase then local previous=s.phase;s.phase=phase;s.bossCursor=0;emit("boss_phase_changed",{from=previous,to=phase,bossHP=s.bossHP})end
 if s.bossHP<=0 then
  s.status="BOSS_DEFEATED";s.finishedAt=s.time;cancelCharge("boss_defeated")
  if s.bossAttack then emit("boss_attack_cancelled",{attackId=s.bossAttack.id,kind=s.bossAttack.kind,reason="boss_defeated"})end
  s.bossAttack=nil;s.shieldUntil=-1;s.coreUntil=-1
  emit("boss_defeated",{normalSeconds=s.time-s.battleStarted,balance=s.balance,historicalTotal=s.historicalTotal,fragmentGranted=false})
 end
 return true,nil,{damage=damage,bossHP=s.bossHP,phase=s.phase,defeated=s.status=="BOSS_DEFEATED"}
end
function ApplyPlayerHit(id)
 if not ready()then return fail("not_initialized")end
 if s.status~="BATTLE"then return fail("not_in_battle")end
 local a=s.enemyAttacks[id]
 if not a then return fail("unknown_boss_attack")end
 if a.kind=="shield"then return fail("non_damaging_attack")end
 if a.status~="ACTIVE"or s.time>a.activeUntil then return fail("attack_not_active")end
 if s.playerHitIds[id]then return fail("duplicate_hit")end
 if s.time<s.invulnerableUntil then return fail("invulnerable")end
 s.playerHitIds[id]=true;s.health=math.max(0,s.health-1);s.invulnerableUntil=s.time+config.invulnerableSeconds
 emit("player_hit",{attackId=id,health=s.health,maxHealth=5,invulnerableSeconds=config.invulnerableSeconds})
 if s.health==0 then
  s.status="FAILED";s.finishedAt=s.time;cancelCharge("player_defeated")
  if s.bossAttack then emit("boss_attack_cancelled",{attackId=s.bossAttack.id,kind=s.bossAttack.kind,reason="player_defeated"})end
  s.bossAttack=nil;s.shieldUntil=-1;s.coreUntil=-1
  emit("player_defeated",{reason="health_zero",balance=s.balance,historicalTotal=s.historicalTotal,owned=s.owned})
 end
 return true,nil,{health=s.health,failed=s.status=="FAILED"}
end
function PickupHeal(id)
 if not ready()then return fail("not_initialized")end
 if s.status~="BATTLE"then return fail("not_in_battle")end
 local h=s.heals[id];if not h then return fail("unknown_heal")end
 if h.consumed then return fail("already_collected")end
 if s.health>=5 then return fail("health_full")end
 h.consumed=true;s.health=math.min(5,s.health+1)
 emit("heal_pickup",{id=id,health=s.health,amount=1});return true,nil,{health=s.health}
end
local function beginBossAttack()
 local pattern=patterns[s.phase];s.bossCursor=s.bossCursor+1
 local kind=pattern[(s.bossCursor-1)%#pattern+1];local spec=enemySpecs[kind]
 local warning=math.max(.8,spec.warning-(s.phase-1)*.12)
 s.enemySerial=s.enemySerial+1;local id=s.battleId.."/boss/"..s.enemySerial
 local a={id=id,kind=kind,status="WARNING",warnedAt=s.time,warningUntil=s.time+warning,target=copy(s.playerPosition),phase=s.phase}
 s.bossAttack=a;s.enemyAttacks[id]=a
 emit("boss_telegraph",{attackId=id,kind=kind,warningSeconds=warning,warningUntil=a.warningUntil,target=a.target,phase=s.phase,
  radius=spec.radius,avoid=spec.avoid,burstCount=spec.burstCount,burstSpacing=spec.burstSpacing,jumpClearance=spec.jumpClearance})
end
local function playerTimers()
 for _,id in ipairs(s.playerAttackOrder)do
  local a=s.playerAttacks[id];local w=weapons[a.weaponId]
  if w.kind=="boomerang"and not a.returning and s.time>=a.returnAt then
   a.returning=true;emit("boomerang_return",attackPayload(a))
  elseif w.kind=="bomb"and not a.exploded and s.time>=a.detonateAt then
   a.exploded=true;a.explosionFrame=s.frame
   emit("player_attack_explode",attackPayload(a))
  end
  if not a.expirySent and s.time>a.expiresAt and a.explosionFrame~=s.frame then
   a.expirySent=true;emit("player_attack_expired",{attackId=id,weaponId=a.weaponId})
  end
 end
 if s.charge and not s.charge.ready and s.time-s.charge.startedAt>=weapons.cannon.fullCharge then
  s.charge.ready=true;emit("charge_ready",{attackId=s.charge.id,weaponId="cannon"})
 end
end
local function bossTimers()
 local a=s.bossAttack
 if a and a.status=="WARNING"and s.time>=a.warningUntil then
  local spec=enemySpecs[a.kind];a.status="ACTIVE";a.activeUntil=s.time+spec.active
  if a.kind=="shield"then
   s.shieldUntil=a.activeUntil
   emit("boss_shield",{active=true,attackId=a.id,seconds=spec.active,damageMultiplier=spec.damageReduction})
  end
  emit("boss_attack",{attackId=a.id,kind=a.kind,activeSeconds=spec.active,activeUntil=a.activeUntil,target=a.target,phase=a.phase,
   radius=spec.radius,speed=spec.speed,burstCount=spec.burstCount,burstSpacing=spec.burstSpacing,jumpClearance=spec.jumpClearance})
 elseif a and a.status=="ACTIVE"and s.time>=a.activeUntil then
  a.status="ENDED";emit("boss_attack_ended",{attackId=a.id,kind=a.kind})
  local breath=math.max(.50,1.10-(s.phase-1)*.22)
  if a.kind=="shield"then
   s.shieldUntil=-1;s.coreUntil=s.time+enemySpecs.shield.coreSeconds
   emit("boss_shield",{active=false,attackId=a.id})
   emit("boss_core_exposed",{seconds=enemySpecs.shield.coreSeconds,damageMultiplier=enemySpecs.shield.coreMultiplier})
   breath=breath+enemySpecs.shield.coreSeconds
  end
  s.bossAttack=nil;s.nextBossAt=s.time+breath
 end
 if not s.bossAttack and s.time>=s.nextBossAt then beginBossAttack()end
end
function Tick(dt,input)
 if not ready()then return {}end
 input=input or {}
 if not finite(dt)or dt<0 then emit("core_input_error",{reason="invalid_delta_time"});return DrainEvents()end
 if input.paused then return DrainEvents()end
 s.frame=s.frame+1
 if vector(input.playerPosition)then s.playerPosition=vector(input.playerPosition)end
 if s.status=="BATTLE"then
  -- Input is sampled once per controller frame. Large dt does not create auto-fire bursts.
  if input.attackPressed or input.attackHeld and s.equipped~="cannon"then BeginAttack(input.attackContext or {origin=input.origin,aim=input.aim})end
  if s.equipped=="cannon"and input.attackHeld and not s.charge then BeginAttack(input.attackContext or {origin=input.origin,aim=input.aim})end
  if input.attackReleased then ReleaseAttack(input.attackContext)end
  s.time=s.time+dt;playerTimers();bossTimers()
 else s.time=s.time+dt end
 return DrainEvents()
end
function GetState()
 if not ready()then return {ready=false,version=VERSION}end
 local cooldowns,definitions={},{}
 for _,id in ipairs(ids)do cooldowns[id]=math.max(0,(s.cooldowns[id]or -1)-s.time);local w=copy(weapons[id]);w.owned=s.owned[id];definitions[#definitions+1]=w end
 local heals={};for id,h in pairs(s.heals)do if not h.consumed then heals[#heals+1]={id=id,amount=1,threshold=h.threshold}end end
 table.sort(heals,function(a,b)return a.id<b.id end)
 local attack=s.bossAttack and copy(s.bossAttack)or nil
 if attack then attack.attackId=attack.id end
 return {ready=true,version=VERSION,status=s.status,time=s.time,clock=s.time,battleId=s.battleId,health=s.health,maxHealth=5,
  bossHP=s.bossHP,maxBossHP=config.bossHP,bossPhase=s.phase,bossAttack=attack,
  shieldRemaining=math.max(0,s.shieldUntil-s.time),coreExposedRemaining=math.max(0,s.coreUntil-s.time),
  invulnerabilityRemaining=math.max(0,s.invulnerableUntil-s.time),balance=s.balance,historicalTotal=s.historicalTotal,
  owned=copy(s.owned),unlocked=copy(s.owned),equipped=s.equipped,weapons=definitions,cooldownsRemaining=cooldowns,
  charge={active=s.charge~=nil,attackId=s.charge and s.charge.id,weaponId=s.charge and "cannon",progress=s.charge and clamp((s.time-s.charge.startedAt)/weapons.cannon.fullCharge,0,1)or 0},
  heals=heals,eventsPending=#s.events,shots=s.shots,successfulHits=s.successfulHits,damageEvents=s.damageEvents,battleDamage=s.battleDamage,
  battleSeconds=s.battleStarted and (s.finishedAt or s.time)-s.battleStarted or 0,won=s.status=="BOSS_DEFEATED",failed=s.status=="FAILED",fragmentGranted=false}
end
local function checksum(blob)
 local flags={};for _,id in ipairs(ids)do flags[#flags+1]=blob.owned[id]and "1"or "0"end
 local text=table.concat({tostring(blob.version),tostring(blob.historicalTotal),tostring(blob.balance),table.concat(flags),blob.equipped},"|")
 local h=5381.0;for i=1,#text do h=(h*131.0+string.byte(text,i))%2147483647.0 end
 return string.format("%.0f",h)
end
function Serialize()
 if not ready()then return nil,"not_initialized"end
 local blob={version=VERSION,historicalTotal=s.historicalTotal,balance=s.balance,owned=copy(s.owned),equipped=s.equipped}
 blob.checksum=checksum(blob);return blob
end
function Restore(blob)
 if not ready()then return fail("not_initialized")end
 if s.status=="BATTLE"then return fail("battle_active")end
 if type(blob)~="table"or blob.version~=VERSION then return fail("unsupported_save_version")end
 if not integer(blob.historicalTotal)or not integer(blob.balance)or blob.balance>blob.historicalTotal or type(blob.owned)~="table"then return fail("invalid_save_economy")end
 for _,id in ipairs(ids)do if type(blob.owned[id])~="boolean"then return fail("invalid_save_unlocks")end end
 for id in pairs(blob.owned)do if not weapons[id]then return fail("unknown_saved_weapon")end end
 if not blob.owned.pistol or not weapons[blob.equipped]or not blob.owned[blob.equipped]then return fail("invalid_saved_equipment")end
 if type(blob.checksum)~="string"or blob.checksum~=checksum(blob)then return fail("save_checksum_mismatch")end
 s.historicalTotal=blob.historicalTotal;s.balance=blob.balance;s.owned=copy(blob.owned);s.equipped=blob.equipped;s.status="SHOP";resetCombat()
 economyEvent("restore");return true,nil,{status=s.status,balance=s.balance}
end
