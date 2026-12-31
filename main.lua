-- Classic Plus - Items Edition, CP01 + CP02. Original mod code.
-- Gen1recomp native mod API 3. No ROM, assets, or save data included.
local PRICE_CAP, PRICE_GOLD = 5000, 100000 -- provisional
local DOLL_MULT, FLUTE_MULT = 2, 2 -- provisional
local PARTY_AFFINITY = true -- provisional design, see README
local LEADS, BAG_SLOTS = 3, 3
local REPEL_STEPS={REPEL=85,SUPER_REPEL=170,MAX_REPEL=255}
local REPEL_FACTOR={REPEL=.50,SUPER_REPEL=.25,MAX_REPEL=0}
local REPEL_ORDER={"MAX_REPEL","SUPER_REPEL","REPEL"}
local BASE_BUCKETS={51,102,141,166,191,216,229,242,253,256}
local STONES={FIRE_STONE=true,WATER_STONE=true,THUNDER_STONE=true,LEAF_STONE=true,MOON_STONE=true}
local DV_KEYS={"attack","defense","speed","special"}
local EVOLVE_TRADE={KADABRA="ALAKAZAM",MACHOKE="MACHAMP",GRAVELER="GOLEM",HAUNTER="GENGAR"}
local PRICES={
 POKE_BALL=100,GREAT_BALL=200,ULTRA_BALL=300,MASTER_BALL=100000,SAFARI_BALL=5000,
 POTION=100,SUPER_POTION=200,HYPER_POTION=400,MAX_POTION=2500,FULL_RESTORE=4500,
 REVIVE=2500,MAX_REVIVE=5000,
 ANTIDOTE=100,BURN_HEAL=100,ICE_HEAL=100,AWAKENING=100,PARLYZ_HEAL=100,FULL_HEAL=1500,
 ETHER=1000,MAX_ETHER=2000,ELIXER=4000,MAX_ELIXER=8000,
 FRESH_WATER=150,SODA_POP=300,LEMONADE=600,
 HP_UP=1000,PROTEIN=1000,IRON=1000,CARBOS=1000,CALCIUM=1000,PP_UP=1000,RARE_CANDY=24000,
 FIRE_STONE=1000,WATER_STONE=1000,THUNDER_STONE=1000,LEAF_STONE=1000,MOON_STONE=1000,
 X_ATTACK=10000,X_DEFEND=10000,X_SPEED=10000,X_SPECIAL=10000,X_ACCURACY=10000,DIRE_HIT=10000,GUARD_SPEC=10000,
 REPEL=100,SUPER_REPEL=250,MAX_REPEL=500,ESCAPE_ROPE=0,POKE_DOLL=100,NUGGET=48000,
}
local HEAL={POTION=50,SUPER_POTION=100,HYPER_POTION=200,FRESH_WATER=75,SODA_POP=150,LEMONADE=300}
local SHOPS={
 ViridianMart={"POKE_BALL","POTION","ANTIDOTE","PARLYZ_HEAL","REPEL","POKE_DOLL"},
 PewterMart={"POKE_BALL","POTION","ANTIDOTE","PARLYZ_HEAL","AWAKENING","REPEL","POKE_DOLL"},
 CeruleanMart={"POKE_BALL","GREAT_BALL","POTION","SUPER_POTION","ANTIDOTE","AWAKENING","PARLYZ_HEAL","REPEL","POKE_DOLL"},
 VermilionMart={"GREAT_BALL","SUPER_POTION","REVIVE","ANTIDOTE","BURN_HEAL","ICE_HEAL","AWAKENING","PARLYZ_HEAL","SUPER_REPEL","POKE_DOLL"},
 LavenderMart={"ETHER","MAX_ETHER","ELIXER","MAX_ELIXER","REVIVE","MAX_REVIVE","FULL_RESTORE","FULL_HEAL","MAX_POTION","MAX_REPEL"},
 FuchsiaMart={"ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL","POKE_DOLL"},
 SaffronMart={"ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL","POKE_DOLL"},
 CinnabarMart={"ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL","POKE_DOLL"},
 IndigoPlateauLobby={"FULL_RESTORE","MAX_POTION","MAX_REVIVE","FULL_HEAL","MAX_ETHER","MAX_ELIXER","MAX_REPEL","SAFARI_BALL","BOTTLE_CAP","GOLD_BOTTLE_CAP"},
}
local CELADON={
 CeladonMart2F={
  TEXT_CELADONMART2F_CLERK1={"POKE_BALL","GREAT_BALL","ULTRA_BALL","POTION","SUPER_POTION","HYPER_POTION","REVIVE","FULL_HEAL","POKE_DOLL","SUPER_REPEL"},
  TEXT_CELADONMART2F_CLERK2={"TM_MEGA_PUNCH","TM_RAZOR_WIND","TM_SWORDS_DANCE","TM_WHIRLWIND","TM_MEGA_KICK","TM_TAKE_DOWN","TM_DOUBLE_EDGE","TM_SUBMISSION","TM_REFLECT"},
 },
 CeladonMart4F={TEXT_CELADONMART4F_CLERK={"FIRE_STONE","WATER_STONE","THUNDER_STONE","LEAF_STONE","MOON_STONE","LINK_CORD"}},
 CeladonMart5F={
  TEXT_CELADONMART5F_CLERK1={"X_ATTACK","X_DEFEND","X_SPEED","X_SPECIAL","X_ACCURACY","DIRE_HIT","GUARD_SPEC"},
  TEXT_CELADONMART5F_CLERK2={"RARE_CANDY","PP_UP","HP_UP","PROTEIN","IRON","CARBOS","CALCIUM","BOTTLE_CAP","GOLD_BOTTLE_CAP"},
 }
}
local function safeRequire(name)
 local ok,m=pcall(require,name); if ok then return m end
end
local function count(save,id)
 local n=save and save.inventory and save.inventory[id]
 return type(n)=="number" and n or 0
end
local function copy(t)
 local r={}; for k,v in pairs(t or {}) do r[k]=v end; return r
end
local function bagSet(game)
 local s=game and game.save; local set={}
 if not s then return set end
 local Bag=safeRequire("src.inventory.Bag")
 local rows
 if Bag and Bag.rows then local ok,r=pcall(Bag.rows,s,game.data); if ok then rows=r end end
 if type(rows)=="table" then
  for i=1,BAG_SLOTS do local row=rows[i]; if row and row.id then set[row.id]=true end end
 else
  local n=0; for _,id in ipairs(s.bagOrder or {}) do
   if count(s,id)>0 then n=n+1; set[id]=true; if n>=BAG_SLOTS then break end end
  end
 end
 return set
end
local function isOwned(game,species)
 local dex=game and game.save and game.save.pokedex
 return dex and dex.owned and (dex.owned[species]==true or dex.owned[species]==1) or false
end
local function commonTypes(a,b)
 local t,n={},0
 for _,v in pairs(a and a.types or {}) do t[v]=true end
 local seen={};for _,v in pairs(b and b.types or {}) do if t[v] and not seen[v] then n=n+1; seen[v]=true end end
 return n
end
local function buildFamilies(mons)
 local parent={}
 for id in pairs(mons or {}) do parent[id]=id end
 local function root(id)
  if not parent[id] then return id end
  while parent[id]~=id do id=parent[id] end
  return id
 end
 for id,mon in pairs(mons or {}) do
  for _,e in ipairs(mon.evolutions or {}) do
   if parent[e.species] then parent[root(e.species)]=root(id) end
  end
 end
 local out={}; for id in pairs(mons or {}) do out[id]=root(id) end; return out
end
local familyCache=setmetatable({},{__mode="k"})
local function families(mons)
 if not familyCache[mons] then familyCache[mons]=buildFamilies(mons) end
 return familyCache[mons]
end
local function weights(game,native,partyEnabled,bagEnabled)
 local w=copy(native)
 if not game or not game.save or not game.data then return w end
 local bag=bagEnabled and bagSet(game) or {}; local mons=game.data.pokemon or {};local f=partyEnabled and families(mons) or {}
 if bag.RARE_CANDY then
  local ids={}
  for id,x in pairs(w) do if x>0 then ids[#ids+1]=id end end
  table.sort(ids,function(a,b) if w[a]==w[b] then return a<b end return w[a]<w[b] end)
  if #ids>1 then local lo,hi=ids[1],ids[#ids];w[lo],w[hi]=w[hi],w[lo] end
 end
 local rf
 for _,id in ipairs(REPEL_ORDER) do if bag[id] then rf=REPEL_FACTOR[id];break end end
 for id,x in pairs(w) do
  local m=1; local d=mons[id]
  if partyEnabled then
   local party=game.save.party or {}
   for i=1,LEADS do
    local p=party[i]
    if p and p.species and (p.hp==nil or p.hp>0) and mons[p.species] then
     local shared=commonTypes(d,mons[p.species])
     if p.species==id then m=m*4
     elseif f[id] and f[id]==f[p.species] then m=m*3
     elseif shared>=2 then m=m*2
     elseif shared==1 then m=m*1.5 end
    end
   end
  end
  for _,e in ipairs(d and d.evolutions or {}) do
   if STONES[e.item] and bag[e.item] then m=m*3;break end
  end
  if isOwned(game,id) then
   -- Repel wins when the antagonistic items are combined.
   if rf~=nil then m=m*rf elseif bag.POKE_FLUTE then m=m*FLUTE_MULT end
  end
  w[id]=x*m
 end
 return w
end
local function nativeRows(game,raw,fish)
 local rows={}
 if type(raw)~="table" then return rows end
 if fish then
  for _,r in ipairs(raw) do if r.species and r.level then rows[#rows+1]={species=r.species,level=r.level,weight=1} end end
 else
  if (tonumber(raw.rate) or 0)<=0 then return rows end
  local prev=0
  for i,b in ipairs(raw.buckets or (game.data.constants or {}).encounterBuckets or BASE_BUCKETS) do
   local bound=math.min(256,tonumber(b) or prev);local r=(raw.slots or {})[i]
   if bound>prev and r and r.species and r.level then rows[#rows+1]={species=r.species,level=r.level,weight=bound-prev} end
   prev=bound
  end
 end
 return rows
end
local function rollWeighted(game,rows,original,rng,partyEnabled,bagEnabled)
 if not original or not original.species or #rows==0 then return original end
 local raw={};local native=false
 for _,r in ipairs(rows) do
  raw[r.species]=(raw[r.species] or 0)+r.weight
  if r.species==original.species and r.level==original.level then native=true end
 end
 if not native then return original end
 local w=weights(game,raw,partyEnabled,bagEnabled);local total=0;local changed=false
 for id,x in pairs(w) do total=total+x;if math.abs(x-raw[id])>1e-9 then changed=true end end
 if total<=0 then return nil end
 if not changed or type(rng)~="function" then return original end
 local v=(rng(1,1000000)-.5)*total/1000000
 for _,r in ipairs(rows) do
  v=v-(w[r.species] or 0)*r.weight/raw[r.species]
  if v<0 then return {species=r.species,level=r.level} end
 end
 return original
end
local function healEffect(amount)
 return function(ctx)
  local m=ctx.target
  local max=m and (m.stats and m.stats.hp or m.maxHp)
  if not max or not m.hp or m.hp<=0 or m.hp>=max then return "failed",{"It had no effect."} end
  local before=m.hp;m.hp=math.min(max,before+amount)
  return "consumed",{"Restored "..(m.hp-before).." HP!"},{healedFrom=before}
 end
end
local function reDV(data,mon,dvs)
 local Stats=safeRequire("src.pokemon.Stats")
 local def=data and data.pokemon and mon and data.pokemon[mon.species]
 if not Stats or not def or not mon.stats or not mon.stats.hp then return false end
 local d=copy(dvs)
 for _,k in ipairs(DV_KEYS) do d[k]=math.max(0,math.min(15,math.floor(tonumber(d[k]) or 0))) end
 d.hp=(d.attack%2)*8+(d.defense%2)*4+(d.speed%2)*2+d.special%2
 local ok,stats=pcall(Stats.calc,def,mon.level,d,mon.statExp)
 if not ok or not stats or not stats.hp then return false end
 local oldhp,oldmax=mon.hp or 0,mon.stats.hp
 mon.dvs=d;mon.stats=stats
 mon.hp=oldhp<=0 and 0 or math.max(1,math.min(stats.hp,oldhp+stats.hp-oldmax))
 return true
end
local function maxDVs(ctx,gold,selected)
 local m=ctx.target
 if not m or not m.dvs then return "failed",{"It had no effect."} end
 local d=copy(m.dvs);local changed=false
 if gold then for _,k in ipairs(DV_KEYS) do if d[k]~=15 then d[k]=15;changed=true end end
 else
  local key=selected
  if not key then for _,k in ipairs(DV_KEYS) do if not key or (d[k] or 0)<(d[key] or 0) then key=k end end end
  if key and d[key]~=15 then d[key]=15;changed=true end
 end
 if not changed or not reDV(ctx.data,m,d) then return "failed",{"It had no effect."} end
 return "consumed",{gold and "All DVs maximized!" or "One DV maximized!"}
end
local function tmEffect(ctx)
 local m=ctx.target;local def=ctx.data and ctx.data.pokemon and m and ctx.data.pokemon[m.species]
 local tm=ctx.item and ctx.item.machine
 if not def or not tm then return "failed",{"It had no effect."} end
 local legal=false
 for _,id in ipairs(def.tmhm or {}) do if id==tm.move then legal=true;break end end
 if not legal then return "failed",{"This Pokemon cannot learn that move."} end
 for _,mv in ipairs(m.moves or {}) do if mv.id==tm.move then return "failed",{"It already knows that move."} end end
 return "learnkept",tm.move
end
local function linkEffect(ctx)
 local m=ctx.target;local to=m and EVOLVE_TRADE[m.species]
 if not to or not ctx.data.pokemon[to] then return "failed",{"It had no effect."} end
 return "consumed",nil,{evolveTo=to}
end
local function show(game,msg,opts)
 local TextBox=safeRequire("src.render.TextBox")
 if not (TextBox and game and game.stack and game.stack.push) then return false end
 game.stack:push(TextBox.new(game,msg,nil,opts));return true
end
local MAX_MART_ITEMS=10
local function availableStock(mod,wanted)
 local stock,seen={},{}
 for _,id in ipairs(wanted) do
  if id~="ESCAPE_ROPE" and not seen[id] and mod.content.items:get(id) then
   stock[#stock+1]=id;seen[id]=true
   if #stock==MAX_MART_ITEMS then break end
  end
 end
 return stock
end
local function sameStock(a,b)
 if #a~=#b then return false end
 for i=1,#a do if a[i]~=b[i] then return false end end
 return true
end
return function(mod)
 local game, lastRepel, pending, lastWild, lastFishing
 local installed=setmetatable({},{__mode="k"})
 local seenBattles=setmetatable({},{__mode="k"})
 local hikerIds={}
 -- Per-edition settings. Runtime changes do not mutate registry prices/items.
 local menuRows={
  {key="bag_encounters",label="BAG ENCOUNTER EFFECTS",default="on"},
  {key="auto_repel",label="REPEL AUTO REUSE",default="on"},
  {key="catch_assist",label="POKE DOLL CATCH BOOST",default="on"},
  {key="escape_prevention",label="ROPE ESCAPE BLOCK",default="on"},
  {key="trainer_payout",label="COIN CASE PAYOUT",default="on"},
  {key="wild_dvs",label="BOTTLE CAP WILD DVs",default="on"}
 }
 for _,r in ipairs(menuRows) do r.type="choice";r.choices={{"ON","on"},{"OFF","off"}} end
 if mod.options and mod.options.define then pcall(function() mod.options:define(menuRows) end) end
 local function nativeOption(k)
  if mod.options and mod.options.get then local ok,v=pcall(function() return mod.options:get(k) end);if ok and (v=="on" or v=="off") then return v end end
  return "on"
 end
 local fallback={}
 local function savedOptions()
  if mod.save and mod.save.get then local ok,v=pcall(function() return mod.save:get("dexnavItemsSettingsV1",{}) end);if ok and type(v)=="table" then return v end end
  return fallback
 end
 local function option(k)
  local native=nativeOption(k);local r=savedOptions()[k]
  if type(r)=="table" and r.native==native then return r.value end
  return native
 end
 local function setOption(k,v)
  local valid=false;for _,r in ipairs(menuRows) do if r.key==k then valid=true end end
  if not valid or (v~="on" and v~="off") then return false end
  if mod.options and type(mod.options.set)=="function" then
   pcall(function() mod.options:set(k,v) end)
  end
  local t=copy(savedOptions());local native=nativeOption(k)
  t[k]=native~=v and {native=native,value=v} or nil
  if mod.save and mod.save.set then local ok=pcall(function() mod.save:set("dexnavItemsSettingsV1",t) end);if not ok then return false end else fallback=t end
  return true
 end
 local function enabled(k) return option(k)~="off" end
 local function record(enc,fish)
  local token=enc and {save=game.save,species=enc.species,level=enc.level} or nil
  if fish then lastFishing=token;lastWild=nil else lastWild=token;lastFishing=nil end
 end
 local bridge={rows=function() return menuRows end,get=option,set=setOption,
  bagWeights=function(g,native) return weights(g,native,false,enabled("bag_encounters")) end,
  record=record,
  signature=function(g)
   local parts={option("bag_encounters")};local bag=bagSet(g)
   local ids={};for id in pairs(bag) do ids[#ids+1]=id end;table.sort(ids)
   for _,id in ipairs(ids) do parts[#parts+1]=id end
   if enabled("bag_encounters") and (bag.REPEL or bag.SUPER_REPEL or bag.MAX_REPEL or bag.POKE_FLUTE) then
    local own={};for id,v in pairs(g.save.pokedex and g.save.pokedex.owned or {}) do if v==true or v==1 then own[#own+1]=tostring(id) end end
    table.sort(own);parts[#parts+1]=table.concat(own,",")
   end
   return table.concat(parts,"|")
  end}
 local function exploration(g)
  local b=g and g.cpEditionBridgeV1
  return type(b)=="table" and b.exploration==true
 end
 local function wrap(name,fn)
  local ok,err=pcall(function() mod.hooks:wrap(name,fn) end)
  if not ok and mod.log then mod.log:warn("Items: hook %s unavailable: %s",name,tostring(err)) end
 end
 local function event(name,fn)
  local ok,err=pcall(function() mod.events:on(name,fn) end)
  if not ok and mod.log then mod.log:warn("Items: event %s unavailable: %s",name,tostring(err)) end
 end
 local function patch(id,fields) if mod.content.items:get(id) then mod.content.items:patch(id,fields) end end
 for id,price in pairs(PRICES) do patch(id,{price=price}) end
 for id,amount in pairs(HEAL) do
  if mod.content.items:get(id) then
   local effect="CP_ITEMS_HEAL_"..id
   mod.content.item_effects:register(effect,{field=true,battle=true,needsTarget=true,use=healEffect(amount)})
   patch(id,{effect=effect,needsTarget=true})
  end
 end
 for id,steps in pairs(REPEL_STEPS) do
  if mod.content.items:get(id) then
   local effect="CP_ITEMS_USE_"..id
   mod.content.item_effects:register(effect,{field=true,battle=false,needsTarget=false,use=function(ctx)
    ctx.save.repelSteps=steps;lastRepel={save=ctx.save,id=id};pending=nil
    return "consumed",{"Used "..(ctx.item.name or id).."!"}
   end})
   patch(id,{effect=effect,needsTarget=false})
  end
 end
 mod.content.item_effects:register("CP_ITEMS_TM",{field=true,battle=false,needsTarget=true,use=tmEffect})
 -- Retain TM machine.kind, move and number (including TM compatibility/UI).
 local tms={}
 for id,def in mod.content.items:each() do
  if id:match("^TM_") or (def.machine and def.machine.kind=="TM") then tms[#tms+1]=id end
 end
 for _,id in ipairs(tms) do patch(id,{price=0,tossable=false,effect="CP_ITEMS_TM",needsTarget=true}) end
 for id,def in mod.content.items:each() do if id:match("^HM_") or (def.machine and def.machine.kind=="HM") then patch(id,{price=0,tossable=false}) end end
 patch("ESCAPE_ROPE",{price=0,tossable=false})
 local function addItem(id,name,price,effect,fn)
  mod.content.item_effects:register(effect,{field=true,battle=false,needsTarget=true,use=fn})
  if mod.content.items:get(id) then patch(id,{price=price,effect=effect,needsTarget=true})
  else mod.content.items:register(id,{id=id,name=name,price=price,effect=effect,needsTarget=true,tossable=true}) end
 end
 addItem("LINK_CORD","LINK CORD",2500,"CP_ITEMS_LINK",linkEffect)
 addItem("BOTTLE_CAP","BOTTLE CAP",PRICE_CAP,"CP_ITEMS_CAP",function(ctx) return maxDVs(ctx,false) end)
 addItem("GOLD_BOTTLE_CAP","GOLD B.CAP",PRICE_GOLD,"CP_ITEMS_GOLD",function(ctx) return maxDVs(ctx,true) end)
 -- CP02 FIX 1: text_pointers is a deep/array-appending registry.
 -- patch() concatenates the vanilla/custom mart arrays. Instead, override()
 -- replaces the complete map record once, with non-mart bindings preserved.
 -- Build new records before submitting any override, never mutate the base.
 local registry=mod.content.text_pointers
 local replacements={}
 for map,bindings in registry:each() do
  if type(bindings)=="table" then
   local record,changed=copy(bindings),false
   local clerks=CELADON[map]
   for key,binding in pairs(bindings) do
    if type(binding)=="table" and type(binding.mart)=="table" then
     local wanted=(clerks and clerks[key]) or SHOPS[map]
     local stock=availableStock(mod,wanted or binding.mart)
     -- Also sanitize unlisted shops (deduplicate, remove Rope, cap to 10).
     -- A configured shop is always replaced, preserving the exact order.
     if wanted or not sameStock(binding.mart,stock) then
      local replacement=copy(binding)
      replacement.mart=stock
      record[key]=replacement
      changed=true
      if wanted and #stock~=#wanted and mod.log then
       mod.log:warn("Items: %s/%s: expected %d products, got %d",map,key,#wanted,#stock)
      end
     end
    end
   end
   if changed then replacements[#replacements+1]={map=map,record=record} end
  end
 end
 for _,entry in ipairs(replacements) do registry:override(entry.map,entry.record) end
 -- Native seller tests keyItem rather than the portable tossable flag.
 -- Set it on the live, merged dataset without changing TM machine identity.
 local function init(g)
  if not g or not g.data or not g.data.items then return end
  game=g
  g.cpEditionBridgeV1=g.cpEditionBridgeV1 or {};g.cpEditionBridgeV1.items=bridge
  if installed[g.data] then return end
  installed[g.data]=true
  local defs=g.data.items
  for id,d in pairs(defs) do
   if id=="ESCAPE_ROPE" or id:match("^TM_") or (d.machine and d.machine.kind=="TM") then
    d.keyItem=true;d.tossable=false;d.price=0
   end
  end
  -- Wild escape move effect, leaving the player's and all trainer moves alone.
  local record=g.data.move_effects and g.data.move_effects.SWITCH_AND_TELEPORT_EFFECT
  if record and type(record.perform)=="function" then
   local original=record.perform
   record.perform=function(ctx)
    local b=ctx.battle
    if b and b.kind=="wild" and not b.demo and ctx.user and not ctx.user.isPlayer
      and enabled("escape_prevention") and bagSet(game).ESCAPE_ROPE then
     if b.cancelMoveAnim then b:cancelMoveAnim() end
     ctx.say("The ESCAPE ROPE prevented escape!")
     return
    end
    return original(ctx)
   end
  end
 end
 -- Persistent entitlement for the original post-League Rocket merchant.
 -- Battle remains authoritative whenever installed. Standalone wins are
 -- tracked only when Battle is absent, so a single Hall of Fame never pays
 -- both sources. Each purchase consumes exactly one recorded entitlement.
 local Rocket={map="SILPH_CO_1F",text="CP_ITEMS_ROCKET_VENDOR",price=100000,
   ledgerKey="rocketMasterBallLedgerV1",needsSync=true}
 local function whole(n)
  return type(n)=="number" and n>=0 and n<math.huge and n==math.floor(n)
 end
 function Rocket.read()
  if not mod.save or type(mod.save.get)~="function" or type(mod.save.set)~="function" then return end
  local ok,r=pcall(function()return mod.save:get(Rocket.ledgerKey,{battle=0,standalone=0,spent=0})end)
  if not ok or type(r)~="table" or not whole(r.battle) or not whole(r.standalone) or not whole(r.spent)
    or r.spent>r.battle+r.standalone then return end
  return {battle=r.battle,standalone=r.standalone,spent=r.spent}
 end
 function Rocket.write(r)
  local ok,v=pcall(function()return mod.save:set(Rocket.ledgerKey,r)end)
  return ok and v~=false
 end
 function Rocket.peer(g)
  if type(mod.find)=="function" then
   local ok,p=pcall(mod.find,"classic_plus_battle")
   if not ok then return nil,true end
   if p then
    local e=p.exports
    if e and type(e.leagueWins)=="function" then
     local success,n=pcall(e.leagueWins)
     if success and whole(n) then return n,true end
    end
    return nil,true
   end
  end
  local b=g and g.cpEditionBridgeV1
  return nil,b and b.battle~=nil or false
 end
 function Rocket.sync(g)
  local r=Rocket.read()
  if not r then return end
  local wins=Rocket.peer(g)
  if wins and wins>r.battle then
   r.battle=wins
   if not Rocket.write(r) then return end
  end
  return r
 end
 function Rocket.balance(r)
  return r and (r.battle+r.standalone-r.spent) or 0
 end
 function Rocket.reset()
  Rocket.pending=nil;Rocket.lastSave=nil;Rocket.needsSync=true;Rocket.spawnMap=nil;Rocket.spawnId=nil
 end
 function Rocket.refresh(g)
  if not g or not g.save then return end
  if Rocket.lastSave~=g.save then Rocket.reset();Rocket.lastSave=g.save end
  if Rocket.needsSync then
   Rocket.needsSync=false;Rocket.sync(g)
  end
 end
 function Rocket.champion(ev)
  local b=ev and ev.battle
  local g=b and (b.game or game)
  local map=g and g.overworld and g.overworld.map
  Rocket.pending=nil
  if not (g and g.save and b.kind=="trainer" and ev.result=="win" and not b.cpbRematch
    and (b.oppClass=="OPP_RIVAL3" or b.trainer and b.trainer.id=="OPP_RIVAL3")
    and (b.musicKind=="final" or map and map.id=="CHAMPIONS_ROOM")) then return end
  local hall=g.save.hallOfFame
  local _,peer=Rocket.peer(g)
  Rocket.pending={save=g.save,previous=hall and hall[#hall],standalone=not peer}
 end
 function Rocket.hall(ev)
  local state=ev and ev.state
  if not state or state.screenId~="HallOfFame" then return end
  local g=state.game or game
  local pending=Rocket.pending;Rocket.pending=nil;Rocket.needsSync=true
  if not (g and g.save and pending and pending.save==g.save) then return end
  local hall=g.save.hallOfFame
  local entry=hall and hall[#hall]
  if not entry or entry==pending.previous then return end
  local _,peer=Rocket.peer(g)
  if pending.standalone and not peer then
   local r=Rocket.read()
   if r then r.standalone=r.standalone+1;Rocket.write(r) end
  end
  -- The Battle listener may run after us. Sync once on next input, after
  -- all screen.pushed listeners have completed, not by guessing Hall size.
 end
 function Rocket.unlocked(g,r)
  local save=g and g.save
  local flags=save and save.flags
  return save and ((r and r.battle+r.standalone>0) or flags and flags.EVENT_BEAT_CHAMPION_RIVAL
     or type(save.hallOfFame)=="table" and #save.hallOfFame>0)
 end
 local function bagSnapshot(v)
  if type(v)~="table" then return v end
  local out={};for k,x in pairs(v)do out[k]=bagSnapshot(x)end;return out
 end
 function Rocket.buy(g)
  local save=g and g.save
  local r=save and Rocket.sync(g)
  if not r then return false,"CREDITS UNAVAILABLE." end
  if not Rocket.unlocked(g,r) or Rocket.balance(r)<=0 then return false,"WIN THE LEAGUE AGAIN." end
  if type(save.money)~="number" or save.money<Rocket.price then return false,"NOT ENOUGH MONEY." end
  local bag=safeRequire("src.inventory.Bag")
  if not (bag and bag.add and g.data and g.data.items and g.data.items.MASTER_BALL) then return false,"ITEM UNAVAILABLE." end
  local inventory,order,stacks=bagSnapshot(save.inventory),bagSnapshot(save.bagOrder),bagSnapshot(save.bagStacks)
  local function rollback()
   save.inventory,save.bagOrder,save.bagStacks=inventory,order,stacks
  end
  local ok,added=pcall(bag.add,save,"MASTER_BALL",1,g.data)
  if not ok or not added then rollback();return false,"MAKE ROOM IN YOUR BAG." end
  r.spent=r.spent+1
  if not Rocket.write(r) then rollback();return false,"CREDITS UNAVAILABLE." end
  save.money=save.money-Rocket.price
  return true,"DEAL DONE.\nMASTER BALL RECEIVED!"
 end
 function Rocket.talk(g,ow)
  if not (g and g.save and g.overworld==ow) then return end
  local r=Rocket.sync(g);local n=Rocket.balance(r)
  if not r then show(g,"CREDITS UNAVAILABLE.");return end
  if not Rocket.unlocked(g,r) or n==0 then show(g,"WIN THE LEAGUE AGAIN.\nONE BALL PER VICTORY.");return end
  if (g.save.money or 0)<Rocket.price then show(g,"MASTER BALL $100000.\nNOT ENOUGH MONEY.");return end
  local save=g.save;local answered=false
  show(g,"MASTER BALL $100000.\nCREDITS "..n..". BUY?",{choice=function(yes)
   if answered then return end;answered=true
   if not yes or g.save~=save or g.overworld~=ow or not ow.map or ow.map.id~=Rocket.map then return end
   local _,msg=Rocket.buy(g);show(g,msg)
  end})
 end
 event("save.loaded",Rocket.reset)
 event("save.created",Rocket.reset)
 event("battle.ended",Rocket.champion)
 event("game.ready",function(ev) if ev and ev.game then init(ev.game) end end)
 -- Coin Case: only virtual Game Corner rewards, not coin purchases,
 -- trades, scripted gifts or ordinary world coin pickups. The native
 -- result resolves first; retain its symbol, flash and chance logic.
 local slotWrapped=setmetatable({},{__mode="k"})
 local COIN_CASE_MULT=10
 event("screen.pushed",function(ev)
  Rocket.hall(ev)
  local state=ev and ev.state
  if not state or state.screenId~="SlotMachine" or slotWrapped[state] or type(state.resolveWin)~="function" then return end
  local original,baseUpdate=state.resolveWin,state.update
  slotWrapped[state]=true
  local boostedSave
  state.resolveWin=function(self,win,...)
   boostedSave=nil
   local result=original(self,win,...)
   local g=self.game;local remaining=tonumber(self.payoutRemaining)
   if g and g.save and enabled("trainer_payout") and bagSet(g).COIN_CASE
      and count(g.save,"COIN_CASE")>0 and self.stage=="flash" and remaining and remaining>0 then
    local total=math.floor(remaining)*COIN_CASE_MULT
    self.payoutRemaining=total;self.payoutDisplay=total;boostedSave=g.save
    self.message="COIN CASE x10!\n"..total.." COINS."
   end
   return result
  end
  -- Credit the virtual bonus in the same native reward animation instead
  -- of making a large visual award take ten times as long. No change to
  -- the minigame's stake, spin, result or native currency cap.
  if type(baseUpdate)=="function" then
   state.update=function(self,...)
    local g=self.game;local save=g and g.save
    local before=self.stage=="payout" and self.payoutRemaining
    local result=baseUpdate(self,...)
    if boostedSave and save==boostedSave and g.save==save and type(before)=="number"
       and self.stage=="payout" and self.payoutRemaining==before-1 then
     local extra=math.min(COIN_CASE_MULT-1,self.payoutRemaining)
     self.payoutRemaining=self.payoutRemaining-extra
     self.payoutDisplay=self.payoutRemaining
     save.coins=math.min(9999,(save.coins or 0)+extra)
    end
    return result
   end
  end
 end)
 -- Native Rope warp without consumption. An invalid use is still vanilla.
 wrap("item.use",function(next,g,battle,id,target,list,...)
  init(g)
  if id=="ESCAPE_ROPE" and not battle and count(g.save,id)>0 then
   local ow=g.overworld;local map=ow and ow.map;local ts=map and map.def and map.def.tileset
   local allowed={FOREST=true,CEMETERY=true,CAVERN=true,FACILITY=true,INTERIOR=true}
   if map and allowed[ts] and map.id~="AGATHAS_ROOM" and ow.beginTeleportOut and list and list.close then
    list:close();if list.closeStartMenu then list.closeStartMenu() end
    ow:beginTeleportOut();return
   end
  end
  return next(g,battle,id,target,list,...)
 end)
 -- One authoritative reroll. Exploration R26 owns the rolls and Radar
 -- when present; otherwise Items keeps its original standalone behavior.
 -- Do not modify encounter.table: it may also feed the native roll/query.
 wrap("encounter.roll",function(next,def,ctx)
  local original=next(def,ctx)
  if not game or not game.save or exploration(game) then return original end
  local raw=type(def)=="table" and (def.grass or def) or nil
  if type(def)=="table" and def.water then
   local player=game.overworld and game.overworld.player
   if (ctx and (ctx.terrain=="water" or ctx.surfing==true)) or (player and player.surfing==true) or not def.grass then raw=def.water end
  end
  local enc=rollWeighted(game,nativeRows(game,raw,false),original,ctx and ctx.rng,PARTY_AFFINITY,enabled("bag_encounters"))
  record(enc,false);return enc
 end)
 wrap("encounter.fishing",function(next,rod,map,pool)
  local original=next(rod,map,pool)
  if not game or not game.save or exploration(game) then return original end
  local raw=type(pool)=="table" and #pool>0 and pool or (rod=="OLD_ROD" and original and {original} or {})
  local enc=rollWeighted(game,nativeRows(game,raw,true),original,love and love.math and love.math.random,PARTY_AFFINITY,enabled("bag_encounters"))
  record(enc,true);return enc
 end)
 wrap("catch.rate",function(next,ball,mon,def,ctx)
  if game and enabled("catch_assist") and bagSet(game).POKE_DOLL and ctx and ctx.battle and ctx.battle.kind=="wild" and not ctx.battle.demo then
   local c=copy(ctx);local rate=c.rateOverride or (def and def.catchRate)
   if type(rate)=="number" then c.rateOverride=math.min(255,math.floor(rate*DOLL_MULT));return next(ball,mon,def,c) end
  end
  return next(ball,mon,def,ctx)
 end)
 event("battle.started",function(ev)
  if not game or not game.save then return end
  local b=game.stack and game.stack:top()
  if not (b and b.enemy and b.kind) then b=ev and ev.battle end
  if not b or seenBattles[b] then return end
  seenBattles[b]=true
  local bag=bagSet(game)
  if b.kind=="trainer" and b.trainer and enabled("trainer_payout") and bag.COIN_CASE then
   local base=tonumber(b.trainer.baseMoney)
   if base then b.trainer=setmetatable({baseMoney=base*10},{__index=b.trainer}) end
  elseif b.kind=="wild" and not b.demo and b.enemy and b.enemy.mon then
   -- Random encounters only; native static battles are identified by a
   -- checkpoint origin when this engine provides it. Avoid fixed gifts.
   local origin=b.checkpointOrigin
   local function matches(token)
    return token and token.save==game.save and token.species==b.enemy.mon.species and token.level==b.enemy.mon.level
   end
   local wild=(origin and origin.kind=="wild_encounter") or b.safari or matches(lastWild) or matches(lastFishing)
   if enabled("wild_dvs") and (bag.GOLD_BOTTLE_CAP or bag.BOTTLE_CAP) and wild then
    local m=b.enemy.mon;local d={}
    if bag.GOLD_BOTTLE_CAP then for _,k in ipairs(DV_KEYS) do d[k]=15 end
    else
     local rng=b.rng or (love and love.math and love.math.random) or math.random
     for _,k in ipairs(DV_KEYS) do d[k]=rng(8,15) end
     d[DV_KEYS[rng(1,4)]]=15
    end
    if reDV(game.data,m,d) then b.enemy.curStats=m.stats end
   end
   if b.safari and enabled("escape_prevention") and bag.ESCAPE_ROPE and type(b.safariEnemyTurn)=="function" then
    local vanilla=b.safariEnemyTurn
    b.safariEnemyTurn=function(self)
     if not enabled("escape_prevention") or not bagSet(game).ESCAPE_ROPE then return vanilla(self) end
     if (self.baitFactor or 0)>0 then
      self.baitFactor=self.baitFactor-1
      self:sayNext(self:romLine("_SafariZoneEatingText",self.enemy.name))
     elseif (self.escapeFactor or 0)>0 then
      self.escapeFactor=self.escapeFactor-1
      if self.escapeFactor==0 then self.safariCatchRate=self.enemy.def.catchRate end
      self:sayNext(self:romLine("_SafariZoneAngryText",self.enemy.name))
     end
     -- Keep the turn and all player choices, but omit only the flee roll.
    end
   end
  end
  lastWild,lastFishing=nil,nil
 end)
 event("map.entered",function() lastWild,lastFishing=nil,nil end)
 -- Repel re-use after native expiration message, using native Bag accounting.
 event("world.stepped",function()
  lastWild=nil
  if game and game.save and game.save.repelSteps==1 then pending={save=game.save} end
 end)
 local function autoRepel(g)
  if not enabled("auto_repel") then pending=nil;return end
  if not pending or pending.save~=g.save or not g.save then pending=nil;return end
  if (g.save.repelSteps or 0)>0 then return end
  if not g.overworld or not g.stack or g.stack:top()~=g.overworld then return end
  pending=nil
  local Bag=safeRequire("src.inventory.Bag");if not Bag then return end
  local id=lastRepel and lastRepel.save==g.save and lastRepel.id
  if not id or count(g.save,id)<=0 then
   id=nil;for _,candidate in ipairs(REPEL_ORDER) do if count(g.save,candidate)>0 then id=candidate;break end end
  end
  if not id then return end
  local choice=id;local save=g.save
  show(g,"Use another "..choice:gsub("_"," ").."?",{choice=function(yes)
   if yes and enabled("auto_repel") and g.save==save and count(save,choice)>0 and (save.repelSteps or 0)==0 then
    Bag.remove(save,choice,1,g.data);save.repelSteps=REPEL_STEPS[choice];lastRepel={save=save,id=choice}
   end
  end})
 end
  local dirs={{1,0},{-1,0},{0,1},{0,-1}}
  local function rocketCell(ow)
    local map=ow and ow.map;local d=map and map.def
    local w,h=map and map.widthCells,map and map.heightCells
    if not (d and w and h and map.isWalkableCell) or w*h>100000 then return end
    local function key(x,y)return y*w+x end
    local blocked,protected={},{}
    local function mark(o,target) if type(o.x)=="number" and type(o.y)=="number" then target[key(o.x,o.y)]=true end end
    for _,o in ipairs(d.objects or {}) do mark(o,blocked) end
    for _,o in ipairs(d.warps or {}) do mark(o,protected) end
    for _,o in ipairs(d.signs or {}) do mark(o,protected) end
    local p=ow.player or {};local player=p.cellX and p.cellY and key(p.cellX,p.cellY)
    local function valid(x,y)
      return x>=0 and y>=0 and x<w and y<h and not blocked[key(x,y)] and map:isWalkableCell(x,y)
    end
    local function nearProtected(x,y)
      for dx=-1,1 do for dy=-1,1 do if x+dx>=0 and y+dy>=0 and x+dx<w and y+dy<h and protected[key(x+dx,y+dy)] then return true end end end
    end
    local function openAround(x,y)
      local cells={}; for _,delta in ipairs(dirs) do if valid(x+delta[1],y+delta[2]) then cells[#cells+1]={x+delta[1],y+delta[2]} end end;return cells
    end
    -- Preserve the only approach tile to existing NPCs and require an
    -- approach from the current player's walkable connected component.
    local adjacentOnly={}
    for _,o in ipairs(d.objects or {}) do if type(o.x)=="number" and type(o.y)=="number" then
      local a=openAround(o.x,o.y);if #a==1 then adjacentOnly[key(a[1][1],a[1][2])]=true end
    end end
    local reachable
    if p.cellX and p.cellY and valid(p.cellX,p.cellY) then
      local q={{p.cellX,p.cellY}};reachable={[player]=true};local i=1
      while i<=#q do local c=q[i];i=i+1;for _,z in ipairs(openAround(c[1],c[2]))do local k=key(z[1],z[2]);if not reachable[k] then reachable[k]=true;q[#q+1]=z end end end
    end
    local candidates={}
    for y=1,h-2 do for x=1,w-2 do
      local k=key(x,y)
      if valid(x,y) and k~=player and not adjacentOnly[k] and (not reachable or reachable[k]) and not (p.targetX==x and p.targetY==y) and not nearProtected(x,y)
        and not (map.isGrassCell and map:isGrassCell(x,y)) and not (map.isWaterCell and map:isWaterCell(x,y))
        and not (map.isCounterCell and map:isCounterCell(x,y)) and not (ow.npcAtCell and ow:npcAtCell(x,y)) then
        local cells=openAround(x,y);local n=#cells
        if n>0 and n<4 then candidates[#candidates+1]={x=x,y=y,cells=cells,score=n*1000+math.abs(x-w/2)+math.abs(y-h/2)} end
      end
    end end
    table.sort(candidates,function(a,b) if a.score==b.score then return key(a.x,a.y)<key(b.x,b.y) end;return a.score<b.score end)
    for _,c in ipairs(candidates) do
      local target=key(c.x,c.y);local q={c.cells[1]};local seen={[key(q[1][1],q[1][2])]=true};local i=1
      while i<=#q do local cur=q[i];i=i+1;for _,z in ipairs(openAround(cur[1],cur[2])) do local k=key(z[1],z[2]);if not seen[k] and k~=target then seen[k]=true;q[#q+1]=z end end end
      local connected=true;for _,z in ipairs(c.cells)do if not seen[key(z[1],z[2])] then connected=false end end
      if connected then return c.x,c.y end
    end
  end
 -- A single non-passable NPC in accessible Silph Co. 1F, only post-League.
 local rocketRetry=setmetatable({},{__mode="k"})
 local function rocketSpawn(g)
  local ow=g and g.overworld;local map=ow and ow.map
  if not (map and map.id==Rocket.map and mod.world and mod.world.spawnNpc and g.data and g.data.sprites) then return end
  for _,o in ipairs(map.def and map.def.objects or {})do
   if o.text==Rocket.text then
    if o.runtime and mod.world.npc then
     local h=mod.world:npc(map.id,map.id.."_obj_"..o.index)
     if h and h.setPassable then h:setPassable(false)end
    end
    return
   end
  end
  if Rocket.spawnMap==map and Rocket.spawnId then return end
  if (rocketRetry[map] or 0)>0 then rocketRetry[map]=rocketRetry[map]-1;return end
  rocketRetry[map]=60
  if not Rocket.unlocked(g,Rocket.sync(g)) or not g.data.sprites.SPRITE_ROCKET then return end
  if ow.player and ow.player.moving or ow.runner and ow.runner.isRunning and ow.runner:isRunning() then return end
  local x,y=rocketCell(ow)
  if not x then return end
  local ok,npc=pcall(function()return mod.world:spawnNpc(map.id,{x=x,y=y,sprite="SPRITE_ROCKET",movement="STAY",range="DOWN",text=Rocket.text,passable=false})end)
  if ok and npc then
   Rocket.spawnMap,Rocket.spawnId=map,npc
   if mod.world.npc then local h=mod.world:npc(map.id,npc);if h and h.setPassable then h:setPassable(false)end end
  end
 end
 -- Hiker: spawn a single interaction in the Pokemon Center by Mt Moon.
 -- Coordinates are picked from actual map cells, avoiding NPC/warp cells.
 local function hiker(g)
  local ow=g.overworld;local map=ow and ow.map;local id=map and map.id
  if not id or tostring(id):gsub("_",""):upper()~="MTMOONPOKECENTER" then return end
  if hikerIds[id] or not mod.world or not mod.world.spawnNpc or not g.data.sprites then return end
  local sprite
  for k in pairs(g.data.sprites) do if k=="SPRITE_HIKER" then sprite=k;break end end
  if not sprite then for k in pairs(g.data.sprites) do if tostring(k):find("HIKER") then sprite=k;break end end end
  if not sprite then return end
  local used={}
  for _,o in ipairs(map.def.objects or {}) do used[tostring(o.x)..":"..tostring(o.y)]=true end
  for _,o in ipairs(map.def.warps or {}) do used[tostring(o.x)..":"..tostring(o.y)]=true end
  local pos
  local cand={{1,4},{1,3},{2,4},{8,4},{7,4},{2,2},{4,4},{5,4}}
  for _,p in ipairs(cand) do
   if not used[p[1]..":"..p[2]] and not (ow.player and ow.player.cellX==p[1] and ow.player.cellY==p[2])
    and map.isWalkableCell and map:isWalkableCell(p[1],p[2]) then pos=p;break end
  end
  if not pos then return end
  local ok,npc=pcall(function() return mod.world:spawnNpc(id,{x=pos[1],y=pos[2],sprite=sprite,movement="STAY",range="DOWN"}) end)
  if ok and npc then
   hikerIds[id]=npc
   -- Fix 2: ordinary NPC collision, verified gift flow unchanged.
   local handle=mod.world:npc(id,npc);if handle and handle.setPassable then handle:setPassable(false) end
  end
 end
 wrap("world.talk",function(next,ow,target)
  lastWild,lastFishing=nil,nil
  local map=ow and ow.map
  if map and map.id==Rocket.map and target and game and game.save and
    ((target.def and target.def.text==Rocket.text) or (Rocket.spawnMap==map and Rocket.spawnId and target.id==Rocket.spawnId)) then
   Rocket.talk(game,ow);return
  end
  if map and hikerIds[map.id] and target and target.id==hikerIds[map.id] and game and game.save then
   local save=game.save;local already=mod.world:getFlag("mod:cp_items_rope_gift")
   if already or count(save,"ESCAPE_ROPE")>0 then
    show(game,"Keep that rope handy in caves!");return
   end
   local Bag=safeRequire("src.inventory.Bag")
   if Bag and Bag.add(save,"ESCAPE_ROPE",1,game.data) then
    mod.world:setFlag("mod:cp_items_rope_gift",true)
    show(game,"Take this ESCAPE ROPE! You can use it again and again.")
   else show(game,"Make room in your BAG first.") end
   return
  end
  return next(ow,target)
 end)
 wrap("input.step",function(next,g,dt)
  init(g)
  Rocket.refresh(g)
  if g and g.overworld and g.stack and g.stack:top()==g.overworld then
   autoRepel(g)
   hiker(g)
   rocketSpawn(g)
  end
  return next(g,dt)
 end)
end
