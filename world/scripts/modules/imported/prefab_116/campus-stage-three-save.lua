---@id 61eedeb6-d5d8-4d01-9d88-37e3f8e6d49c
---@sourceScriptId 751c1408-8c00-45a7-9465-aa3585007dbe
---@referenceName campus-stage-three-save.lua
---@displayName 丽娃星图用户云存档
-- Public DataStore only. The controller owns all economy/progress decisions.
-- Load: callback(ok, recordOrNil, reason). A new key is (true, nil, "new").
-- Save: callback(ok, reason, metadata). Coalesced calls finish only after the
-- latest immutable snapshot is confirmed by SetData(code==0).
local STORE_NAME="liva_star_v4"
local DEFAULT_SLOT="campaign-v4"
local MAX_BYTES=6000
local DEBOUNCE_MS=250
local RETRY_MS={1000,2000,4000}
local s={initialized=false,ready=false,destroyed=false,slot=DEFAULT_SLOT,error="",lastCode=nil,
 loaded=false,newRecord=false,sequence=0,persistedSequence=0,confirmedSaves=0,confirmedLoads=0,
 retries=0,bytes=0,callbackErrors=0,lastOperation="none"}
local scope,store,json,current,pendingWrite,debounceTimer
local pendingLoads={}
local debounceReady=false
local epoch=0
local pump,attempt,finish

local function finite(n)return n==n and n~=math.huge and n~=-math.huge end
-- Native timer delegates are callable userdata in the editor/player VM.
local function callable(value)return type(value)=="function"or type(value)=="userdata"end
local function failState(reason,code)s.error=reason;s.lastCode=code end
local function safeCallback(fn,...)
 if type(fn)~="function"then return end
 local ok=pcall(fn,...)
 if not ok then s.callbackErrors=s.callbackErrors+1 end
end
local function cancelTimer(id)
 if id~=nil and callable(clearTimeout)then pcall(clearTimeout,id)end
end
local function identity()
 if DouyinPlayerService==nil or DouyinPlayerService.GetLocalPlayer==nil then return nil,"player_api_unavailable"end
 local ok,player=pcall(function()return DouyinPlayerService.GetLocalPlayer()end)
 if not ok or player==nil then return nil,"local_player_unavailable"end
 local read,id=pcall(function()return player.playerOpenID end)
 if not read or type(id)~="string"or id==""then return nil,"local_player_identity_unavailable"end
 local value="player_"..id
 if #value>50 then return nil,"player_scope_too_long"end
 return value
end
local function environment(requireInit)
 if s.destroyed then return false,"destroyed"end
 if requireInit and not s.initialized then return false,"not_initialized"end
 if type(DATASTORE)~="function"or DouyinDataService==nil or DouyinDataService.GetDataStore==nil then return false,"datastore_api_unavailable"end
 if not callable(setTimeout)or not callable(clearTimeout)then return false,"timer_api_unavailable"end
 if not json then
  json=dkjson
  if json==nil then local ok,lib=pcall(require,"dkjson");if ok then json=lib end end
 end
 if json==nil or type(json.encode)~="function"or type(json.decode)~="function"then return false,"dkjson_unavailable"end
 local who,reason=identity();if not who then return false,reason end
 if scope~=nil and who~=scope then return false,"local_player_changed"end
 return true,nil,who
end
local function validJsonValue(value,seen,depth)
 local kind=type(value)
 if kind=="number"then return finite(value)end
 if kind=="string"or kind=="boolean"or kind=="nil"then return true end
 if kind~="table"or seen[value]or depth>48 then return false end
 seen[value]=true
 for k,v in pairs(value)do
  local keyType=type(k)
  if keyType~="string"and (keyType~="number"or not finite(k)or k<1 or k~=math.floor(k))then seen[value]=nil;return false end
  if not validJsonValue(v,seen,depth+1)then seen[value]=nil;return false end
 end
 seen[value]=nil;return true
end
local function encodeRecord(record)
 if type(record)~="table"or not validJsonValue(record,{},0)then return nil,"invalid_record"end
 local ok,payload=pcall(json.encode,record)
 if not ok or type(payload)~="string"then return nil,"record_encode_failed"end
 if #payload>MAX_BYTES then return nil,"record_too_large"end
 return payload
end
local function decodeRecord(payload)
 if type(payload)~="string"then return nil,"stored_record_not_json_string"end
 if #payload>MAX_BYTES then return nil,"stored_record_too_large"end
 local ok,record,pos,why=pcall(json.decode,payload)
 if not ok or why~=nil or type(record)~="table"or not validJsonValue(record,{},0)then return nil,"stored_record_invalid"end
 if type(pos)=="number"and payload:sub(pos):find("%S")then return nil,"stored_json_trailing_data"end
 return record
end
local function alive(job)return not s.destroyed and current==job and job.epoch==epoch end
local function requestCode(kind,code)
 return kind.."_failed:"..(type(code)=="number"and string.format("%.0f",code)or "unknown")
end
local function notifyWrite(job,ok,reason)
 local callbacks=job.callbacks or {};job.callbacks={}
 for _,entry in ipairs(callbacks)do
  safeCallback(entry.fn,ok,ok and (entry.sequence<job.sequence and "saved_latest"or "saved")or reason,
   {requestSequence=entry.sequence,savedSequence=ok and job.sequence or nil,superseded=entry.sequence<job.sequence})
 end
end
finish=function(job,ok,value,reason,code)
 if not alive(job)then return end
 cancelTimer(job.retryTimer);job.retryTimer=nil;current=nil
 s.lastOperation=job.kind;s.lastCode=code
 if ok then s.error=""else failState(reason or "storage_failed",code)end
 if job.kind=="save"then
  if ok then s.confirmedSaves=s.confirmedSaves+1;s.persistedSequence=job.sequence;s.bytes=#job.payload;s.newRecord=false end
  notifyWrite(job,ok,reason)
 else
  if ok then s.confirmedLoads=s.confirmedLoads+1;s.loaded=true;s.newRecord=reason=="new";s.bytes=value and #value or 0 end
  local callbacks=job.callbacks or {};job.callbacks={}
  for _,fn in ipairs(callbacks)do
   -- Each consumer receives its own decoded table; no mutable save cache leaks.
   local record=ok and value and decodeRecord(value)or nil
   safeCallback(fn,ok,record,reason)
  end
 end
 pump()
end
local function startTimer(fn,ms)
 local ok,id=pcall(setTimeout,fn,ms)
 if not ok or id==nil or id==false then return nil end
 return id
end
local function result(job,code,value)
 if not alive(job)then return end
 if code==0 then
  if job.kind=="load"then
   local record,why=decodeRecord(value)
   if not record then finish(job,false,nil,why,code)else finish(job,true,value,"loaded",code)end
  else finish(job,true,nil,"saved",code)end
 elseif job.kind=="load"and code==-10001 then
  -- No automatic initialization/write: parent owns schema/defaults and wallet.
  finish(job,true,nil,"new",code)
 elseif code==-10050 and job.attempt<=#RETRY_MS then
  store=nil;s.retries=s.retries+1;failState("network_retry",code)
  job.retryTimer=startTimer(function()
   if alive(job)then job.retryTimer=nil;attempt(job)end
  end,RETRY_MS[job.attempt])
  if not job.retryTimer then finish(job,false,nil,"retry_timer_failed",code)end
 else finish(job,false,nil,requestCode(job.kind,code),code)end
end
attempt=function(job)
 if not alive(job)then return end
 local ok,reason=environment(true)
 if not ok then finish(job,false,nil,reason,nil);return end
 job.attempt=job.attempt+1
 local entered=pcall(function()
  DATASTORE(function()
   if not alive(job)then return end
   -- This pcall is yieldable in the platform Lua coroutine. Errors are reduced
   -- to a fixed reason, never player IDs, backend messages or save contents.
   local success,code,value=pcall(function()
    if not store then
     local status,handle=DouyinDataService.GetDataStore(STORE_NAME,scope,false)
     if status~=0 then return status end
     if handle==nil then return nil end
     store=handle
    end
    if not alive(job)then return nil end
    if job.kind=="save"then
     if store.SetData==nil then return nil end
     return store:SetData(s.slot,job.payload)
    end
    if store.GetData==nil then return nil end
    return store:GetData(s.slot)
   end)
   if not alive(job)then return end
   if not success then store=nil;finish(job,false,nil,"datastore_exception",nil)
   else result(job,code,value)end
  end)
 end)
 if not entered and alive(job)then store=nil;finish(job,false,nil,"datastore_start_failed",nil)end
end
pump=function()
 if s.destroyed or current then return end
 if pendingWrite then
  if not debounceReady then return end
  current=pendingWrite;pendingWrite=nil;debounceReady=false
 elseif #pendingLoads>0 then
  current={kind="load",callbacks=pendingLoads,epoch=epoch,attempt=0};pendingLoads={}
 else return end
 attempt(current)
end

function Initialize(slot)
 if s.destroyed then failState("destroyed");return false end
 slot=slot==nil and DEFAULT_SLOT or slot
 if type(slot)~="string"or slot==""or #slot>128 then failState("invalid_slot");return false end
 if s.initialized and slot~=s.slot and (current or pendingWrite or #pendingLoads>0)then failState("storage_busy");return false end
 local ok,reason,who=environment(false)
 if not ok then s.ready=false;failState(reason);return false,reason end
 if not s.initialized or slot~=s.slot then
  epoch=epoch+1;scope=who;store=nil;s.slot=slot;s.loaded=false;s.newRecord=false
  s.sequence=0;s.persistedSequence=0;s.confirmedSaves=0;s.confirmedLoads=0;s.bytes=0
 end
 s.initialized=true;s.ready=true;s.error="";s.lastCode=nil;return true
end
function Load(callback)
 local ok,reason=environment(true)
 if not ok then s.ready=false;failState(reason);safeCallback(callback,false,nil,reason);return false end
 s.ready=true;pendingLoads[#pendingLoads+1]=type(callback)=="function"and callback or function()end
 pump();return true
end
function Save(record,callback)
 local ok,reason=environment(true)
 if not ok then s.ready=false;failState(reason);safeCallback(callback,false,reason);return false end
 local payload,why=encodeRecord(record)
 if not payload then failState(why);safeCallback(callback,false,why);return false end
 s.ready=true;s.sequence=s.sequence+1
 if pendingWrite then
  pendingWrite.payload=payload;pendingWrite.sequence=s.sequence
 else pendingWrite={kind="save",payload=payload,sequence=s.sequence,callbacks={},epoch=epoch,attempt=0}end
 pendingWrite.callbacks[#pendingWrite.callbacks+1]={fn=callback,sequence=s.sequence}
 cancelTimer(debounceTimer);debounceTimer=nil;debounceReady=false
 debounceTimer=startTimer(function()
  debounceTimer=nil;if s.destroyed then return end
  debounceReady=true;pump()
 end,DEBOUNCE_MS)
 if not debounceTimer then
  local dropped=pendingWrite;pendingWrite=nil;failState("debounce_timer_failed")
  notifyWrite(dropped,false,"debounce_timer_failed");pump();return false
 end
 return true
end
function GetState()
 return {initialized=s.initialized,ready=s.ready,destroyed=s.destroyed,slot=s.slot,
  loaded=s.loaded,newRecord=s.newRecord,loading=current~=nil and current.kind=="load",
  saving=current~=nil and current.kind=="save",pendingSave=pendingWrite~=nil,pendingLoads=#pendingLoads,
  busy=current~=nil,debouncing=debounceTimer~=nil,attempt=current and current.attempt or 0,
  sequence=s.sequence,persistedSequence=s.persistedSequence,confirmedSaves=s.confirmedSaves,
  confirmedLoads=s.confirmedLoads,retries=s.retries,bytes=s.bytes,callbackErrors=s.callbackErrors,
  lastOperation=s.lastOperation,lastCode=s.lastCode,error=s.error}
end
function OnDestroy()
 if s.destroyed then return end
 s.destroyed=true;s.ready=false;epoch=epoch+1;failState("destroyed")
 cancelTimer(debounceTimer);debounceTimer=nil
 local active,write,reads=current,pendingWrite,pendingLoads
 current=nil;pendingWrite=nil;pendingLoads={};debounceReady=false;store=nil;scope=nil
 if active then
  cancelTimer(active.retryTimer);active.retryTimer=nil
  if active.kind=="save"then notifyWrite(active,false,"destroyed")
  else for _,cb in ipairs(active.callbacks or {})do safeCallback(cb,false,nil,"destroyed")end;active.callbacks={}end
 end
 if write then notifyWrite(write,false,"destroyed")end
 for _,cb in ipairs(reads)do safeCallback(cb,false,nil,"destroyed")end
 -- An already issued remote request cannot be cancelled or promised flushed.
end
