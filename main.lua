-- Preserve CP item IDs before the game validates a loaded save. This is
-- intentionally independent of gameplay modules and never creates quantities.
local function cpReserveCustomItems(raw)
 local c=raw and raw.content;local items=c and c.items;local effects=c and c.item_effects
 if not (items and effects and type(items.get)=="function" and type(items.register)=="function" and type(effects.register)=="function") then return end
 local missing={}
 for _,r in ipairs({{"LINK_CORD","LINK CORD"},{"BOTTLE_CAP","BOTTLE CAP"},{"GOLD_BOTTLE_CAP","GOLD B.CAP"}}) do
  if not items:get(r[1]) then missing[#missing+1]=r end
 end
 if #missing==0 then return end
 local effect="CP_ORIGINAL_RESERVED"
 if not (type(effects.get)=="function" and effects:get(effect)) then
  effects:register(effect,{field=true,battle=false,needsTarget=false,use=function()return "failed",{"CP item: enable Items and select an active CP profile to use."}end})
 end
 for _,r in ipairs(missing) do
  items:register(r[1],{id=r[1],name=r[2],price=0,effect=effect,needsTarget=false,tossable=false})
 end
end

-- Profile switch is launcher/restart-only. Preference namespaces are separate;
-- reward flags, native items, records, league counters and other progression are shared.
local function cpProfileAttach(raw,edition,defaults,preferenceKeys)
 local row={key="edition_profile",label="PROFILE (RESTART)",type="choice",default="ohgrimm",choices={{"ORIGINAL","original"},{"OHGRIMM","ohgrimm"},{"VIOLA","viola"}}}
 local native=raw.options or {}
 if type(native.define)=="function" then pcall(function()native:define({row})end) end
 local ok,selected=pcall(function()return native:get(row.key)end)
 if not ok or (selected~="original" and selected~="viola" and selected~="ohgrimm") then selected="ohgrimm" end
 local function clone(t) local a={} for k,v in pairs(t or {})do a[k]=v end return a end
 local prefix=selected=="viola" and "viola_" or ""
 local actualDefaults={}
 local opts={}
 function opts:define(rows)
  local out={row}
  for _,r in ipairs(rows or {}) do
   local x=clone(r);x.key=prefix..r.key
   if selected=="viola" and defaults[r.key]~=nil then x.default=defaults[r.key] end
   if r.visible_if and r.visible_if.key then x.visible_if=clone(r.visible_if);x.visible_if.key=prefix..r.visible_if.key end
   actualDefaults[r.key]=x.default
   out[#out+1]=x
  end
  if type(native.define)=="function" then return native:define(out) end
 end
 function opts:get(k)
  if k==row.key then return selected end
  local v
  if type(native.get)=="function" then v=native:get(prefix..k) end
  if v==nil and selected=="viola" then return actualDefaults[k] end
  return v
 end
 if type(native.set)=="function" then function opts:set(k,v)if k==row.key then return native:set(k,v) end return native:set(prefix..k,v)end end
 local save=raw.save
 if selected=="viola" and save then
  local original=save
  save={
   get=function(_,k,d)return original:get(preferenceKeys[k] and "viola."..k or k,d)end,
   set=function(_,k,v)return original:set(preferenceKeys[k] and "viola."..k or k,v)end,
  }
 end
 local mod=setmetatable({options=opts,save=save,cpEditionProfile=selected},{__index=raw})
 if raw.exports then raw.exports.editionProfile=function()return selected end end
 if selected=="original" then
  -- Original suppresses the module entirely. Keep custom IDs available as inert
  -- placeholders so a preexisting campaign can retain them.
  opts:define({})
  if edition=="items" then cpReserveCustomItems(raw) end
  -- Explicit, irreversible conversion via launcher, only when requested.
  if edition=="items" then
   opts:define({{key="original_convert",label="CONVERT CP ITEMS (PERMANENT)",type="choice",default="off",choices={{"KEEP","off"},{"CONVERT","on"}}}})
   local seen=setmetatable({},{__mode="k"})
   local conversion={LINK_CORD={"RARE_CANDY",2},BOTTLE_CAP={"PP_UP",1},GOLD_BOTTLE_CAP={"RARE_CANDY",5}}
   local function convert(g)
    local s=g and g.save;if not s or seen[s] or opts:get("original_convert")~="on" then return end
    seen[s]=true
    local ok,Bag=pcall(require,"src.inventory.Bag");if not ok or not Bag then return end
    -- One source unit per operation; never remove it before receiving compensation.
    -- If native storage is full, keep the source untouched and retry on later reload.
    for _,spec in ipairs({{s.inventory,Bag.add,Bag.remove},{s.pcItems,Bag.pcAdd,Bag.pcRemove}}) do
     local inventory,add,remove=spec[1],spec[2],spec[3]
     if type(inventory)=="table" and type(add)=="function" and type(remove)=="function" then
      for _,src in ipairs({"LINK_CORD","BOTTLE_CAP","GOLD_BOTTLE_CAP"}) do
       local r=conversion[src];local n=math.min(9999,math.floor(tonumber(inventory[src]) or 0))
       if g.data and g.data.items and g.data.items[r[1]] then
        for _=1,n do
         local before=tonumber(inventory[src]) or 0;local dst=tonumber(inventory[r[1]]) or 0
         local added,res=pcall(add,s,r[1],r[2],g.data)
         if not added or (tonumber(inventory[r[1]]) or 0)~=dst+r[2] then break end
         local removed=pcall(remove,s,src,1,g.data)
         if not removed or (tonumber(inventory[src]) or 0)~=before-1 then
          pcall(remove,s,r[1],r[2],g.data);break
         end
        end
       end
      end
     end
    end
   end
   if raw.events and raw.events.on then raw.events:on("game.ready",function(ev)convert(ev and ev.game)end) end
   if raw.hooks and raw.hooks.wrap then raw.hooks:wrap("input.step",function(next,g,dt)convert(g);return next(g,dt)end)end
  end
 end
 return mod,selected
end

local cpViola=false
local cpCornerCoins=10000
-- Classic Plus - Items Edition, CP01 + CP02. Original mod code.
-- Gen1recomp native mod API 3. No ROM, assets, or save data included.
local PRICE_CAP, PRICE_GOLD = 5000, 100000 -- provisional
local DOLL_MULT = 2
local BALL_BOOST={POKE_BALL=.10,GREAT_BALL=.20,ULTRA_BALL=.30,SAFARI_BALL=.40,MASTER_BALL=.50}
local ROD_BOOST={OLD_ROD=.33,GOOD_ROD=.66,SUPER_ROD=1}
local PARTY_AFFINITY = true -- provisional design, see README
local LEADS, BAG_SLOTS = 3, 6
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
 HP_UP=1000,PROTEIN=1000,IRON=1000,CARBOS=1000,CALCIUM=1000,PP_UP=1000,RARE_CANDY=10000,
 FIRE_STONE=1000,WATER_STONE=1000,THUNDER_STONE=1000,LEAF_STONE=1000,MOON_STONE=1000,
 X_ATTACK=10000,X_DEFEND=10000,X_SPEED=10000,X_SPECIAL=10000,X_ACCURACY=10000,DIRE_HIT=10000,GUARD_SPEC=10000,
 REPEL=100,SUPER_REPEL=250,MAX_REPEL=500,ESCAPE_ROPE=0,POKE_DOLL=0,NUGGET=48000,
}
local HEAL={POTION=50,SUPER_POTION=100,HYPER_POTION=200,FRESH_WATER=75,SODA_POP=150,LEMONADE=300}
local SHOPS={
 ViridianMart={"POKE_BALL","POTION","ANTIDOTE","PARLYZ_HEAL","REPEL"},
 PewterMart={"POKE_BALL","POTION","ANTIDOTE","PARLYZ_HEAL","AWAKENING","REPEL"},
 CeruleanMart={"POKE_BALL","GREAT_BALL","POTION","SUPER_POTION","ANTIDOTE","AWAKENING","PARLYZ_HEAL","REPEL"},
 VermilionMart={"GREAT_BALL","SUPER_POTION","REVIVE","ANTIDOTE","BURN_HEAL","ICE_HEAL","AWAKENING","PARLYZ_HEAL","SUPER_REPEL"},
 LavenderMart={"ETHER","MAX_ETHER","ELIXER","MAX_ELIXER","REVIVE","MAX_REVIVE","FULL_RESTORE","FULL_HEAL","MAX_POTION","MAX_REPEL"},
 FuchsiaMart={"ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL"},
 SaffronMart={"ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL"},
 CinnabarMart={"ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL"},
 IndigoPlateauLobby={"FULL_RESTORE","MAX_POTION","MAX_REVIVE","FULL_HEAL","MAX_ETHER","MAX_ELIXER","MAX_REPEL","SAFARI_BALL","BOTTLE_CAP","GOLD_BOTTLE_CAP"},
}
local CELADON={
 CeladonMart2F={
  TEXT_CELADONMART2F_CLERK1={"POKE_BALL","GREAT_BALL","ULTRA_BALL","POTION","SUPER_POTION","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL"},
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
local function caveMap(id,def)
 if type(def)~="table" or type(id)~="string" then return false end
 local name=id:upper()
 local tileset=tostring(def.tileset or ""):upper()
 -- Do not darken outdoor entrances, routes, Pokémon Centers or gates.
 if def.outdoor==true or tileset=="OVERWORLD" or tileset=="PLATEAU"
  or name:find("POKECENTER",1,true) or name:find("GATE",1,true) then return false end
 -- Canonical cavern tileset plus compatible cave/mountain variants.
 if tileset:find("CAVERN",1,true) or tileset=="CAVE" or tileset=="MOUNTAIN" or tileset=="MOUNTAIN_CAVE" then return true end
 for _,prefix in ipairs({"MT_MOON","ROCK_TUNNEL","SEAFOAM_ISLANDS","VICTORY_ROAD","CERULEAN_CAVE","UNKNOWN_DUNGEON","DIGLETTS_CAVE","DIGLETT_CAVE"}) do
  if name:sub(1,#prefix)==prefix then return true end
 end
 -- Also cover additional cave maps from a compatible map pack.
 return name:match("^CAVE_")~=nil or name:find("_CAVE",1,true)~=nil
end
local function dungeonMap(id,def)
 if not def or type(id)~="string" or id:find("POKECENTER",1,true) or id:find("GATE",1,true)
    or id:find("SAFARI_ZONE",1,true) then return false end
 if caveMap(id,def) or id=="VIRIDIAN_FOREST" or id=="POWER_PLANT" then return true end
 for _,prefix in ipairs({"POKEMON_TOWER","ROCKET_HIDEOUT","SILPH_CO","POKEMON_MANSION","CINNABAR_MANSION","SS_ANNE"}) do
  if id:sub(1,#prefix)==prefix then return true end
 end
 return false
end
-- Rope and Dig share one permission check. Dungeon families override
-- tileset labels (e.g. Silph offices, ship deck, forest), then any indoor
-- tileset is eligible. Preserve scripted League/Safari sequences.
local leagueRooms={LORELEIS_ROOM=true,BRUNOS_ROOM=true,AGATHAS_ROOM=true,LANCES_ROOM=true,
 CHAMPIONS_ROOM=true,CHAMPION_ROOM=true,HALL_OF_FAME=true}
local function restrictedEscape(g,id)
 return type(id)~="string" or leagueRooms[id]==true or id:find("SAFARI_ZONE",1,true)~=nil
  or (g and g.save and g.save.safari~=nil and g.save.safari~=false)
end
local function ropeMap(id,def,g)
 if type(def)~="table" or restrictedEscape(g,id) then return false end
 if dungeonMap(id,def) then return true end
 if type(def.tileset)~="string" or def.tileset=="" then return false end
 -- Ask the native map classifier when present; preserve outdoor cities,
 -- routes and plateaus. Fall back to the original exterior tilesets.
 local Map=safeRequire("src.world.Map")
 local defaults=safeRequire("src.world.FieldDefaults")
 local outside
 if defaults and defaults.field and g and g.data then
  local ok,v=pcall(defaults.field,g.data,"outsideTilesets");if ok then outside=v end
 end
 if Map and type(Map.isOutside)=="function" then
  local ok,v=pcall(Map.isOutside,def,outside)
  if ok and type(v)=="boolean" then return not v end
 end
 return def.tileset~="OVERWORLD" and def.tileset~="PLATEAU" and def.outdoor~=true
end
local function fieldEscapeMap(g,map,move)
 if not map or restrictedEscape(g,map.id) then return false end
 if move=="TELEPORT" then return dungeonMap(map.id,map.def) end
 return ropeMap(map.id,map.def,g)
end
-- CP virtual pockets: native inventory IDs, order, stacks and use callbacks.
local POCKETS={"misc","medicine","balls","machines","keys"}
local POCKET_CAP={misc=10,medicine=20,balls=5,machines=55,keys=15}
local MEDICINE={}
for id in ("POTION SUPER_POTION HYPER_POTION MAX_POTION FULL_RESTORE REVIVE MAX_REVIVE ANTIDOTE BURN_HEAL ICE_HEAL AWAKENING PARLYZ_HEAL PARALYZE_HEAL FULL_HEAL ETHER MAX_ETHER ELIXER MAX_ELIXER ELIXIR MAX_ELIXIR FRESH_WATER SODA_POP LEMONADE HP_UP PROTEIN IRON CARBOS CALCIUM PP_UP X_ATTACK X_DEFEND X_SPEED X_SPECIAL X_ACCURACY DIRE_HIT GUARD_SPEC"):gmatch("%S+") do MEDICINE[id]=true end
local KEY_ITEMS={}
for id in ("POKE_DOLL ESCAPE_ROPE TOWN_MAP BICYCLE ITEMFINDER OLD_ROD GOOD_ROD SUPER_ROD COIN_CASE POKE_FLUTE EXP_ALL OAKS_PARCEL S_S_TICKET SS_TICKET BIKE_VOUCHER CARD_KEY LIFT_KEY SECRET_KEY SILPH_SCOPE POKEDEX GOLD_TEETH"):gmatch("%S+") do KEY_ITEMS[id]=true end
local function pocketOf(game,id)
 local def=game and game.data and game.data.items and game.data.items[id] or {}
 if not id or type(id)~="string" then return "misc" end
 if def.machine or id:match("^TM_") or id:match("^HM_") or id:match("^TM%d+$") or id:match("^HM%d+$") then return "machines" end
 if def.ball or BALL_BOOST and BALL_BOOST[id] then return "balls" end
 if def.keyItem or KEY_ITEMS[id] or (def.tossable==false and (def.stackable==false or def.maxStack==1) and (def.sellable==false or tonumber(def.price or 0)==0)) then return "keys" end
 if MEDICINE[id] then return "medicine" end
 return "misc"
end
local function bagRows(game)
 local s=game and game.save;local out={}
 if not s then return out end
 local Bag=safeRequire("src.inventory.Bag")
 local snapshot={inventory=copy(s.inventory),bagOrder=copy(s.bagOrder),bagStacks={}}
 for id,stacks in pairs(s.bagStacks or {}) do if type(stacks)=="table" then snapshot.bagStacks[id]=copy(stacks) end end
 local rows
 if Bag and Bag.rows then local ok,r=pcall(Bag.rows,snapshot,game.data);if ok then rows=r end end
 if type(rows)~="table" then
  rows={};for i,id in ipairs(s.bagOrder or {}) do rows[#rows+1]={id=id,index=i} end
 end
 local seen={}
 for i,row in ipairs(rows) do
  local id=row.id;local def=game.data and game.data.items and game.data.items[id]
  if type(id)=="string" and count(s,id)>0 and not id:find("BADGE",1,true) and not (def and (def.badge or def.kind=="badge")) then
   seen[id]=(seen[id] or 0)+1
   out[#out+1]={id=id,index=row.index or i,slot=row.slot or seen[id],count=row.count or count(s,id),pocket=pocketOf(game,id)}
  end
 end
 return out
end
local function bagSlots(game)
 local positions,active={},{}
 local rows=bagRows(game);local bridge=game and game.cpEditionBridgeV1 and game.cpEditionBridgeV1.items
 if bridge and bridge.bagProfiles then rows=bridge.bagProfiles.rowsFor(game,rows,true) end
 for _,row in ipairs(rows) do
  local p=row.pocket;positions[p]=(positions[p] or 0)+1
  if positions[p]<=BAG_SLOTS then active[#active+1]=row.id end
 end
 return active
end
local function pocketCounts(game)
 local counts={misc=0,medicine=0,balls=0,machines=0,keys=0,total=0}
 for _,row in ipairs(bagRows(game)) do counts[row.pocket]=counts[row.pocket]+1;counts.total=counts.total+1 end
 return counts
end
-- Predict new physical stacks on a copied native save, using native add semantics.
-- Existing over-cap saves retain everything and may fill an existing stack.
local function fitsPocket(game,save,id,qty,data,baseAdd)
 if type(id)~="string" then return false end
 if id:find("BADGE",1,true) then return true end
 local snapshot={inventory=copy(save.inventory),bagOrder=copy(save.bagOrder),bagStacks={}}
 for key,stacks in pairs(save.bagStacks or {}) do if type(stacks)=="table" then snapshot.bagStacks[key]=copy(stacks) end end
 local testGame={save=snapshot,data=data or game.data}
 local before=pocketCounts(testGame);local p=pocketOf(testGame,id)
 local Bag=safeRequire("src.inventory.Bag")
 if Bag and type(Bag.addTo)=="function" and type(Bag.order)=="function" then
  local order=Bag.order(snapshot,testGame.data)
  local ok,added=pcall(Bag.addTo,snapshot.inventory,order,id,qty,testGame.data,before.total,math.max(100,before.total),snapshot.bagStacks)
  if not ok or not added then return false end
  local after=pocketCounts(testGame)
  return after.total<=math.max(100,before.total) and after[p]<=math.max(POCKET_CAP[p],before[p])
 end
 -- Compatibility fallback without invoking native add twice.
 local free=0
 for _,r in ipairs(bagRows(testGame)) do if r.id==id then free=free+math.max(0,99-r.count) end end
 local extra=math.ceil(math.max(0,qty-free)/99)
 return before.total+extra<=math.max(100,before.total) and before[p]+extra<=math.max(POCKET_CAP[p],before[p])
end
local function bagSet(game)
 local set={};for _,id in ipairs(bagSlots(game)) do set[id]=true end;return set
end
local function strongest(game,bonuses)
 local best=0;for _,id in ipairs(bagSlots(game)) do best=math.max(best,bonuses[id] or 0) end;return best
end
local function currencyFactor(game,enabled)
 local bag=bagSlots(game);local factor=1
 if enabled("trainer_payout") then for _,id in ipairs(bag) do if id=="COIN_CASE" then factor=factor*(cpViola and 2 or 10);break end end end
 return factor
end
-- Recover a failed fishing roll only in a real pool; no invented species.
-- The Old Rod already bites every time in the engine. Rescue rolls use
-- the engine RNG without retrying downstream hooks or changing the pool.
local support,supportCount
local function rescueFishing(game,enc,pool,enabled,rng)
 if enc or type(pool)~="table" or #pool==0 then return enc end
 local bonus=enabled("rod_bite") and strongest(game,ROD_BOOST) or 0
 if enabled("party_aquatic") and supportCount then
  local aquatic=math.min(1,(cpViola and .15 or .25)*supportCount(game,"party_aquatic"))
  bonus=1-(1-bonus)*(1-aquatic)
 end
 if bonus<=0 then return nil end
 if bonus<1 and rng(1,100)>math.floor(bonus*100+.5) then return nil end
 local r=pool[rng(1,#pool)]
 if r and r.species and r.level then return {species=r.species,level=r.level} end
end
local function catchMultiplier(game,enabled)
 local m=1
 if cpViola then
  local doll=enabled("catch_assist") and bagSet(game).POKE_DOLL and DOLL_MULT or 1
  local ball=enabled("ball_factor") and 1+strongest(game,BALL_BOOST) or 1
  return math.max(doll,ball)
 end
 if enabled("catch_assist") and bagSet(game).POKE_DOLL then m=m*DOLL_MULT end
 if enabled("ball_factor") then m=m*(1+strongest(game,BALL_BOOST)) end
 return m
end
-- EXP.ALL is the native Gen 1 item; no new item ID, save field or
-- direct EXP/level writes. Keep stat experience shared as a single pool.
-- Native BagMenu retains the real use, toss, target, battle and consumption paths.
local pocketMenus,shopLists,quantityMenus=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"})
local function cpLocale(g)
 local b=g and g.cpEditionBridgeV1
 return b and b.language=="pt" and true or false
end
local function pocketTitle(g,p)
 local en={misc="MISC",medicine="MEDICINE",balls="POKE BALLS",machines="TM / HM",keys="KEY ITEMS",passives="PASSIVES"}
 local pt={misc="OUTROS",medicine="MEDICINA",balls="POKE BOLAS",machines="TM / HM",keys="CHAVES",passives="PASSIVOS"}
 return (cpLocale(g) and pt or en)[p]
end
local show
local function cpItemDescription(g,id)
 local d=g.data.items[id] or {}
 local name=tostring(d.name or id)
 local details={}
 if HEAL[id] then details[#details+1]="RECOVERS "..HEAL[id].." HP."
 elseif id=="MAX_POTION" then details[#details+1]="RESTORES ALL HP."
 elseif id=="FULL_RESTORE" then details[#details+1]="RESTORES HP AND STATUS."
 elseif id=="REVIVE" then details[#details+1]="REVIVES WITH HALF HP."
 elseif id=="MAX_REVIVE" then details[#details+1]="REVIVES WITH FULL HP."
 elseif id=="RARE_CANDY" then details[#details+1]="RAISES LEVEL BY 1. ACTIVE SLOT: "..(cpViola and "2X RAREST ENCOUNTER WEIGHT." or "SWAPS RAREST/COMMONEST WEIGHT.")
 elseif id=="BOTTLE_CAP" then details[#details+1]="MAXIMIZES ONE DV. ACTIVE SLOT: "..(cpViola and "20% WILD DV CHECK." or "IMPROVES WILD DVs.")
 elseif id=="GOLD_BOTTLE_CAP" then details[#details+1]="MAXIMIZES ALL DVs. ACTIVE SLOT: "..(cpViola and "25% PERFECT WILD CHECK." or "PERFECT WILD DVs.")
 elseif id=="LINK_CORD" then details[#details+1]="EVOLVES ELIGIBLE TRADE SPECIES."
 elseif id=="NUGGET" then details[#details+1]="SELL FOR MONEY. NO PASSIVE EFFECT."
 elseif id=="TOWN_MAP" then details[#details+1]="OPENS THE WORLD MAP."
 elseif id=="ITEMFINDER" then details[#details+1]="LOCATES GROUND OR HIDDEN ITEMS; ACTIVE SLOT AUTO MODE."
 elseif id=="BICYCLE" then details[#details+1]="FASTER TRAVEL WHERE RIDING IS ALLOWED."
 elseif id=="POKEDEX" then details[#details+1]="RECORDS SEEN AND CAUGHT SPECIES."
 elseif id=="OLD_AMBER" or id=="HELIX_FOSSIL" or id=="DOME_FOSSIL" then details[#details+1]="REVIVE AT CINNABAR LAB."
 elseif id=="LUCKY_EGG" then details[#details+1]="ACTIVE SLOT: "..(cpViola and "1.25X" or "1.5X").." XP. DOES NOT STACK WITH EXP BOOST."
 elseif id=="CARD_KEY" then details[#details+1]="OPENS THE SILPH CO. LOCKED DOORS."
 elseif id=="LIFT_KEY" then details[#details+1]="OPERATES ROCKET HIDEOUT LIFT."
 elseif id=="SECRET_KEY" then details[#details+1]="OPENS CINNABAR GYM."
 elseif id=="SILPH_SCOPE" then details[#details+1]="REVEALS GHOSTS IN POKEMON TOWER."
 elseif id=="GOLD_TEETH" then details[#details+1]="RETURN TO THE SAFARI WARDEN."
 elseif id=="SS_TICKET" or id=="S_S_TICKET" then details[#details+1]="BOARDS S.S. ANNE."
 elseif id=="BIKE_VOUCHER" then details[#details+1]="EXCHANGE FOR A BICYCLE."
 elseif id=="OAKS_PARCEL" then details[#details+1]="DELIVER TO PROFESSOR OAK."
 elseif id=="POKE_DOLL" then details[#details+1]="ACTIVE SLOT: CATCH FACTOR X"..DOLL_MULT.."."
 elseif id=="COIN_CASE" then details[#details+1]="STORES COINS. ACTIVE SLOT: PAYOUT X"..(cpViola and 2 or 10).."."
 elseif id=="ESCAPE_ROPE" then details[#details+1]="REUSABLE DUNGEON EXIT. OPTIONAL WILD ESCAPE BLOCK."
 elseif id=="POKE_FLUTE" then details[#details+1]="WAKES SLEEPING POKEMON. ACTIVE SLOT: AUTO WAKE."
 elseif id=="EXP_ALL" then details[#details+1]=cpViola and "ACTIVE SLOT: 75% BASE XP PER LIVING PARTY MEMBER; SOLO FULL XP." or "ACTIVE SLOT: FULL PARTY XP; OPTIONAL 1.5X BOOST."
 elseif BALL_BOOST[id] then details[#details+1]="ACTIVE SLOT: +"..math.floor(BALL_BOOST[id]*100+.5).."% CATCH FACTOR. STRONGEST ONLY."
 elseif ROD_BOOST[id] then details[#details+1]="ACTIVE SLOT: "..math.floor(ROD_BOOST[id]*100+.5).."% FAILED BITE RESCUE. STRONGEST ONLY."
 elseif REPEL_STEPS[id] then details[#details+1]="REPELS LOWER LEVEL WILD POKEMON FOR "..REPEL_STEPS[id].." STEPS. STRONGEST PASSIVE ONLY."
 elseif STONES[id] then details[#details+1]="EVOLUTION STONE. ACTIVE SLOT: "..(cpViola and "1.6X" or "3X").." MATCHING ENCOUNTER WEIGHT."
 elseif d.machine then details[#details+1]="TEACHES "..tostring(d.machine.move or "A MOVE")..". REUSABLE."
 elseif MEDICINE[id] then
  local effects={ANTIDOTE="CURES POISON.",BURN_HEAL="CURES BURN.",ICE_HEAL="CURES FREEZE.",AWAKENING="CURES SLEEP.",PARLYZ_HEAL="CURES PARALYSIS.",PARALYZE_HEAL="CURES PARALYSIS.",FULL_HEAL="CURES STATUS.",ETHER="RESTORES 10 PP OF ONE MOVE.",MAX_ETHER="RESTORES ALL PP OF ONE MOVE.",ELIXER="RESTORES 10 PP PER MOVE.",ELIXIR="RESTORES 10 PP PER MOVE.",MAX_ELIXER="RESTORES ALL MOVE PP.",MAX_ELIXIR="RESTORES ALL MOVE PP.",HP_UP="TRAINS HP.",PROTEIN="TRAINS ATTACK.",IRON="TRAINS DEFENSE.",CARBOS="TRAINS SPEED.",CALCIUM="TRAINS SPECIAL.",PP_UP="INCREASES MAX PP."}
  details[#details+1]=effects[id] or "BATTLE / TRAINING ITEM."
 else details[#details+1]=tostring(d.description or (d.keyItem and "KEY ITEM." or "GENERAL ITEM.")) end
 return name.."\n"..table.concat(details,"\n")
end
local function normalizedPockets(raw)
 local out,seen={},{}
 for _,p in ipairs(type(raw)=="table" and raw or {}) do
  if POCKET_CAP[p] and not seen[p] then seen[p]=true;out[#out+1]=p end
 end
 for _,p in ipairs(POCKETS) do if not seen[p] then out[#out+1]=p end end
 return out
end
-- Contextual virtual bag views. Never edit native inventory, order or stacks.
local function cpBagProfiles(mod,legacyGet,legacySet)
 local contexts={"overworld","cave","water","forest","dungeon","trainer","wild"}
 local ctxNames={"OVERWORLD","CAVE","WATER","FOREST","DUNGEON","TRAINER BATTLE","WILD BATTLE"}
 local criteria={{"MANUAL","manual"},{"BATTLE","battle"},{"CAPTURE","capture"},{"EXPLORATION","exploration"},{"PRICE","price"},{"EFFICIENCY","efficiency"},{"MOST USED","frequency"},{"ALPHABETICAL","name"},{"QUANTITY","quantity"}}
 local toggles={{"OFF",false},{"ON",true}}
 local C={};local game,save,mem,battle,ending
 local edit,pocket,criterion,direction,protect="overworld","misc","manual","desc",true
 local function clone(t)
  if type(t)~="table" then return t end
  local out={};for k,v in pairs(t) do out[k]=clone(v) end;return out
 end
 local function validCtx(x) for _,v in ipairs(contexts) do if x==v then return true end end end
 local function attach(g)
  if game~=g or save~=g.save then
   game,save=g,g.save;mem=nil;battle=nil;ending=nil
   edit,pocket,criterion,direction,protect="overworld","misc","manual","desc",true
  end
 end
 local function loadState()
  if not mem then
   local ok,v=pcall(function()return mod.save:get("cpBagProfilesV1",{})end)
   mem=ok and type(v)=="table" and clone(v) or {}
   if type(mem.profiles)~="table" then mem.profiles={} end
   if type(mem.used)~="table" then mem.used={} end
  end
  return mem
 end
 local function persist()
  if mod.save and mod.save.set then pcall(function()mod.save:set("cpBagProfilesV1",clone(loadState()))end) end
 end
 local function rawProfile(ctx)
  local s=loadState();local p=s.profiles[ctx]
  if type(p)~="table" then p={};s.profiles[ctx]=p end
  p.pockets=normalizedPockets(p.pockets or legacyGet())
  if type(p.sort)~="table" then p.sort={} end
  return p
 end
 local function effective(ctx)
  local p=rawProfile(ctx)
  return ctx~="overworld" and p.inherit~=false and rawProfile("overworld") or p
 end
 local function editable(ctx)
  local p=rawProfile(ctx)
  if ctx~="overworld" and p.inherit~=false then p=clone(rawProfile("overworld"));p.inherit=false;loadState().profiles[ctx]=p end
  return p
 end
 local function field(g)
  local ow=g and g.overworld;local map=ow and ow.map
  if ow and ow.player and ow.player.surfing then return "water" end
  local id=tostring(map and map.id or ""):upper();local def=map and map.def or {}
  local tiles=tostring(def.tileset or ""):upper()
  if tiles=="FOREST" or id:find("FOREST",1,true) then return "forest" end
  if caveMap(id,def) then return "cave" end
  if def.isDungeon==true or dungeonMap(id,def) then return "dungeon" end
  return "overworld"
 end
 function C.context(g)
  attach(g)
  if battle and not battle.demo and not battle.safari and (battle.kind=="trainer" or battle.kind=="wild") then return battle.kind end
  return field(g)
 end
 function C.battleStart(g,b) attach(g);battle=b;ending=nil end
 function C.battleEnd(g,b) attach(g);if battle==b then ending=true end end
 function C.tick(g)
  attach(g);if ending then battle,ending=nil,nil end
 end
 function C.reset() mem=nil;game=nil;save=nil;battle=nil;ending=nil end
 local function token(row) return row.id.."#"..tostring(row.slot) end
 local function score(g,r,k)
  local id=r.id;local def=g.data.items[id] or {};local price=tonumber(def.price or PRICES[id])
  if k=="name" then return tostring(def.name or id):upper()
  elseif k=="price" then return price
  elseif k=="quantity" then return tonumber(r.count) or 0
  elseif k=="frequency" then return tonumber(loadState().used[id]) or 0
  elseif k=="efficiency" then
   if not price or price<=0 then return nil end
   local effect=HEAL[id] or REPEL_STEPS[id] or BALL_BOOST[id]
   return effect and effect/price or nil
  elseif k=="capture" then return BALL_BOOST[id] and 100+BALL_BOOST[id] or id=="POKE_DOLL" and 90 or STONES[id] and 50 or id=="RARE_CANDY" and 40 or 0
  elseif k=="battle" then return MEDICINE[id] and (HEAL[id] and 100+HEAL[id]/100 or 90) or r.pocket=="machines" and 50 or id=="EXP_ALL" and 30 or 0
  elseif k=="exploration" then return (id=="ITEMFINDER" or id=="BICYCLE" or id=="ESCAPE_ROPE") and 100 or ROD_BOOST[id] and 90+ROD_BOOST[id] or REPEL_STEPS[id] and 70+REPEL_STEPS[id]/100 or r.pocket=="keys" and 30 or 0 end
  return 0
 end
 local function ordered(g,p,rows)
  local out={}
  for _,pk in ipairs(p.pockets) do
   local group,lookup={},{}
   for _,r in ipairs(rows) do if r.pocket==pk then group[#group+1]=r;lookup[token(r)]=r end end
   local config=type(p.sort[pk])=="table" and p.sort[pk] or {}
   local mode=config.criterion or "manual"
   local front=mode=="manual" and config.order or config.pins
   local seen={}
   for _,id in ipairs(type(front)=="table" and front or {}) do if lookup[id] and not seen[id] then out[#out+1]=lookup[id];seen[id]=true end end
   local rest={};for _,r in ipairs(group) do if not seen[token(r)] then rest[#rest+1]=r end end
   if mode~="manual" then table.sort(rest,function(a,b)
    local x,y=score(g,a,mode),score(g,b,mode)
    if x==nil and y~=nil then return false elseif y==nil and x~=nil then return true end
    if x~=y then if config.direction=="asc" then return x<y else return x>y end end
    return a.index<b.index
   end) end
   for _,r in ipairs(rest) do out[#out+1]=r end
  end
  return out
 end
 function C.enabled(g) attach(g);return loadState().auto==true end
 function C.rowsFor(g,raw,passive)
  if not C.enabled(g) then return raw end
  local p=effective(C.context(g))
  if passive and (not loadState().passives or p.passives==false) then return raw end
  return ordered(g,p,raw)
 end
 function C.getOrder(g) if not g or not C.enabled(g) then return legacyGet() end;return clone(effective(C.context(g)).pockets) end
 function C.setOrder(g,v)
  if not g or not C.enabled(g) then return legacySet(v) end
  editable(C.context(g)).pockets=normalizedPockets(v);persist()
 end
 local function group(g,p,pk)
  local a={};for _,r in ipairs(ordered(g,p,bagRows(g))) do if r.pocket==pk then a[#a+1]=r end end;return a
 end
 local function manual(p,pk,rows)
  local ids={};for _,r in ipairs(rows) do ids[#ids+1]=token(r) end
  p.sort[pk]={criterion="manual",order=ids}
 end
 function C.swap(g,pk,a,b)
  if not C.enabled(g) then return nil end
  local p=editable(C.context(g));local rows=group(g,p,pk);local x,y
  for i,r in ipairs(rows) do if r.index==a then x=i elseif r.index==b then y=i end end
  if not x or not y then return false end
  rows[x],rows[y]=rows[y],rows[x];manual(p,pk,rows);persist();return true
 end
 function C.used(g,id)
  attach(g);local s=loadState();s.used[id]=math.min(1000000,(tonumber(s.used[id]) or 0)+1);persist()
 end
 local function pChoices(all)
  local a={};if all then a[1]={"ALL POCKETS","all"} end
  for _,p in ipairs(POCKETS) do a[#a+1]={pocketTitle(game,p),p} end;return a
 end
 function C.rows()
  local r={};local function add(k,l,c,h)r[#r+1]={key=k,label=l,choices=c,help=h}end
  local cs={};for i,c in ipairs(contexts) do cs[i]={ctxNames[i],c}end
  add("auto","CONTEXT PROFILES",toggles,"Enable virtual per-context Bag order. Native inventory remains unchanged.")
  add("passives","CONTEXTUAL PASSIVES",toggles,"Use the first six slots of each active profile instead of native order.")
  add("current","ACTIVE CONTEXT",nil)
  add("edit","EDIT PROFILE",cs)
  if edit~="overworld" then add("inherit","INHERIT OVERWORLD",toggles)end
  add("profile_passives","PROFILE PASSIVES",toggles)
  for i=1,5 do add("pocket_"..i,"POCKET "..i,pChoices(false)) end
  add("sort_pocket","SORT POCKET",pChoices(true))
  add("criterion","SORT BY",criteria)
  add("direction","SORT DIRECTION",{{"ASCENDING","asc"},{"DESCENDING","desc"}})
  add("protect","PROTECT FIRST 6",toggles)
  r[#r+1]={key="apply_sort",label="APPLY SORT",action=true}
  if pocket~="all" and game and game.save then
   local a=group(game,effective(edit),pocket);local opts={}
   for _,row in ipairs(a) do opts[#opts+1]={(game.data.items[row.id] or {}).name or row.id,token(row)} end
   for i=1,math.min(BAG_SLOTS,#a) do add("slot_"..i,"PASSIVE SLOT "..i,opts,"Move this item to the selected profile slot; other items stay in the Bag.")end
  end
  return r
 end
 function C.get(k)
  local s=loadState();local p=effective(edit)
  if k=="auto" then return s.auto==true elseif k=="passives" then return s.passives==true
  elseif k=="current" then return game and C.context(game):upper() or "OVERWORLD"
  elseif k=="edit" then return edit elseif k=="inherit" then return rawProfile(edit).inherit~=false
  elseif k=="profile_passives" then return p.passives~=false
  elseif k=="sort_pocket" then return pocket elseif k=="criterion" then return criterion elseif k=="direction" then return direction elseif k=="protect" then return protect
  elseif k:match("^pocket_%d$") then return p.pockets[tonumber(k:sub(-1))]
  elseif k:match("^slot_%d$") and game then local row=group(game,p,pocket)[tonumber(k:sub(-1))];return row and token(row) end
  return ""
 end
 function C.set(k,v)
  local s=loadState()
  if k=="auto" then s.auto=v==true
  elseif k=="passives" then s.passives=v==true
  elseif k=="edit" and validCtx(v) then edit=v;return
  elseif k=="inherit" and edit~="overworld" then if v==false then editable(edit) else rawProfile(edit).inherit=true end
  elseif k=="profile_passives" then editable(edit).passives=v==true
  elseif k=="sort_pocket" then pocket=v;return
  elseif k=="criterion" then criterion=v;direction=v=="name" and "asc" or "desc";return
  elseif k=="direction" then direction=v;return
  elseif k=="protect" then protect=v;return
  elseif k:match("^pocket_%d$") then
   local p=editable(edit);local i=tonumber(k:sub(-1))
   for j,pk in ipairs(p.pockets) do if pk==v then p.pockets[i],p.pockets[j]=p.pockets[j],p.pockets[i];break end end
  elseif k:match("^slot_%d$") and game and pocket~="all" then
   local p=editable(edit);local a=group(game,p,pocket);local i=tonumber(k:sub(-1))
   for j,row in ipairs(a) do if token(row)==v and a[i] then a[i],a[j]=a[j],a[i];manual(p,pocket,a);break end end
  else return end
  persist()
 end
 function C.apply()
  if not game or not game.save then return end
  local p=editable(edit)
  for _,pk in ipairs(POCKETS) do if pocket=="all" or pocket==pk then
   local a=group(game,p,pk)
   if criterion=="manual" then manual(p,pk,a)
   else
    local pins={};if protect then for i=1,math.min(BAG_SLOTS,#a) do pins[i]=token(a[i]) end end
    p.sort[pk]={criterion=criterion,direction=direction,pins=pins}
   end
  end end
  persist()
 end
 C.attach=attach
 return C
end

local function swapPhysical(game,Bag,first,second)
 local s=game.save
 if type(Bag.swap)~="function" or not s or not first or not second or first==second then return false end
 local scratch={inventory=copy(s.inventory),bagOrder=copy(s.bagOrder),bagStacks={}}
 for id,stacks in pairs(s.bagStacks or {}) do if type(stacks)=="table" then scratch.bagStacks[id]=copy(stacks) end end
 local ok,changed=pcall(Bag.swap,scratch,first,second,game.data)
 if not ok or changed==false then return false end
 for id,n in pairs(s.inventory or {}) do if scratch.inventory[id]~=n then return false end end
 for id,n in pairs(scratch.inventory) do if (s.inventory or {})[id]~=n then return false end end
 if type(scratch.bagOrder)~="table" then return false end
 local differs=#scratch.bagOrder~=#(s.bagOrder or {})
 for i,id in ipairs(scratch.bagOrder) do if id~=(s.bagOrder or {})[i] then differs=true end end
 for id,v in pairs(scratch.bagStacks or {}) do
  local old=(s.bagStacks or {})[id] or {}
  if #v~=#old then differs=true end
  for i,n in ipairs(v) do if n~=old[i] then differs=true end end
 end
 if not differs then return false end
 s.bagOrder,s.bagStacks=scratch.bagOrder,scratch.bagStacks
 return true
end
local pocketInstances=setmetatable({},{__mode="k"})
local last,positions=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"})
local function attachPocketMenu(game,list,opts,enabled)
  local Bag=safeRequire("src.inventory.Bag")
  if not Bag or not list or pocketInstances[list] or list.cpBagUnfiltered then return list end
  local bridge=game and game.cpEditionBridgeV1 and game.cpEditionBridgeV1.items
  if not bridge or not bridge.pockets or opts and (opts.cpAll or opts.battle and (opts.battle.demo or opts.battle.safari)) or not list or type(list.items)~="table" or type(list.onChoose)~="function" or type(list.update)~="function" or type(list.draw)~="function" then return list end
  local tabs=normalizedPockets(bridge.getPocketOrder and bridge.getPocketOrder())
  tabs[6]="passives"
  local function tabFor(p) for i=1,5 do if tabs[i]==p then return i end end return 1 end
  pocketInstances[list]=true
  local tab=opts and opts.passives and 6 or opts and opts.battle and tabFor("balls") or tabFor(last[game.save] or "misc")
  local nativeChoose,baseUpdate,baseDraw=list.onChoose,list.update,list.draw
  local cancel=list.items[#list.items]
  local displayed,anchor;local headerFocus=false
  local profiles=bridge.bagProfiles
  local function remember()
   if tab==6 or opts and opts.battle then return end
   local row=list.items and list.items[list.index]
   positions[game.save]=positions[game.save] or {}
   local p={id=row and row.value,slot=row and row.slot,index=list.index,scroll=list.scroll}
   positions[game.save][tabs[tab]]=p;anchor=p
  end
  local function refresh(reset)
   local rows=bagRows(game);if profiles then rows=profiles.rowsFor(game,rows,false) end;local all={};local counts=pocketCounts(game)
   local p=tabs[tab];local active=bagSlots(game);local activeSet={};for _,id in ipairs(active) do activeSet[id]=true end
   local bestBall,bestRod=strongest(game,BALL_BOOST),strongest(game,ROD_BOOST)
   local used={}
   for _,r in ipairs(rows) do
    local id,d=r.id,game.data.items[r.id] or {};local entry={value=id,label=d.name or id,slot=r.slot,stack=r.count,cpPhysical=r.index}
    if not d.keyItem and not KEY_ITEMS[id] and r.pocket~="machines" then entry.count=r.count end
    if p==r.pocket then all[#all+1]=entry
    elseif p=="passives" and activeSet[id] and not used[id] then
     local effect
     if BALL_BOOST[id] and enabled("ball_factor") and BALL_BOOST[id]==bestBall then effect="+"..math.floor(bestBall*100+.5).."%"
     elseif ROD_BOOST[id] and enabled("rod_bite") and ROD_BOOST[id]==bestRod then effect=math.floor(bestRod*100+.5).."%"
     elseif id=="POKE_DOLL" and enabled("catch_assist") then effect=tostring(DOLL_MULT).."X"
     elseif id=="COIN_CASE" and enabled("trainer_payout") then effect=cpViola and "2X" or "10X"
     elseif id=="POKE_FLUTE" and enabled("flute_wake") then effect="WAKE"
     elseif id=="ESCAPE_ROPE" and enabled("escape_prevention") then effect="BLOCK"
     elseif id=="EXP_ALL" and enabled("exp_share") then effect=cpViola and "75% XP" or enabled("exp_share_boost") and "1.5X" or "XP"
     elseif id=="LUCKY_EGG" and game.data.items.LUCKY_EGG then effect=cpViola and "1.25X" or "1.5X"
     elseif enabled("bag_encounters") and (STONES[id] or id=="RARE_CANDY" or id=="REPEL" or id=="SUPER_REPEL" or id=="MAX_REPEL") then effect="ODDS"
     elseif enabled("wild_dvs") and (id=="GOLD_BOTTLE_CAP" or id=="BOTTLE_CAP" and not activeSet.GOLD_BOTTLE_CAP) then effect="DVs"
     elseif id=="ITEMFINDER" or id=="BICYCLE" then effect="SLOT" end
     if effect then entry.sub=effect;entry.count=nil;entry.readOnly=true;all[#all+1]=entry;used[id]=true end
    end
   end
   if p=="passives" and #all==0 then all[1]={label=cpLocale(game) and "SEM EFEITOS" or "NO EFFECTS",readOnly=true} end
   if p=="passives" then all[#all+1]={label="PASSIVE GUIDE",guide=true,readOnly=true} end
   all[#all+1]=cancel and cancel.cancel and cancel or {cancel=true,label="CANCEL"}
   list.items=all;displayed=all;list.title=pocketTitle(game,p)
   if reset then
    list.index,list.scroll,list.swapIndex=1,0,nil
    anchor=not (opts and opts.battle) and positions[game.save] and positions[game.save][tabs[tab]] or nil
   end
   if anchor then
    local found
    for i,row in ipairs(all) do if row.value==anchor.id and row.slot==anchor.slot then found=i;break end end
    list.index=found or anchor.index or 1;list.scroll=anchor.scroll or 0
    anchor=nil
   end
   local maxRows=list.cursorRows or list.rows or 3
   list.index=math.max(1,math.min(list.index or 1,#all))
   list.scroll=math.max(0,math.min(list.scroll or 0,list.index-1,math.max(0,#all-maxRows)))
   list.scroll=math.max(list.scroll,list.index-maxRows)
  end
  local function ensure() if list.items~=displayed then refresh(false) end end
  local function info(item)
   if not item or item.cancel then return end
   if item.guide then return show(game,"FIRST 6 SLOTS PER POCKET.\nSTRONGEST IN EACH FAMILY ONLY.\nA / START: ITEM DETAILS.") end
   if item.value then return show(game,cpItemDescription(game,item.value)) end
  end
  local function swap(item,l)
   if tab==6 then return info(item) end
   if not item or item.cancel then return end
   if not l.swapIndex then l.swapIndex=l.index;return end
   local from=l.items[l.swapIndex]
   if l.swapIndex==l.index then l.swapIndex=nil;return end
   if from and from.cpPhysical and item.cpPhysical then
    local changed=profiles and profiles.swap(game,tabs[tab],from.cpPhysical,item.cpPhysical)
    if changed==nil then changed=swapPhysical(game,Bag,from.cpPhysical,item.cpPhysical) end
    l.swapIndex=nil;anchor=nil;refresh(false)
    if changed then
     local Sound=safeRequire("src.core.Sound");if Sound and Sound.play then pcall(Sound.play,game.data,"Swap") end
    else show(game,"SWAP NOT COMPLETED. ITEMS UNCHANGED.") end
   end
  end
  list.onSelectKey=swap
  list.onChoose=function(item,l)
   if item and item.cancel then return nativeChoose(item,l) end
   if tab==6 or item and item.readOnly then return info(item) end
   if list.swapIndex then return swap(item,list) end
   remember()
   return nativeChoose(item,l)
  end
  list.update=function(self,dt)
   ensure()
   local input=game.input
   if tab~=6 and not self.swapIndex and self.index==1 and input:wasPressed("up") then headerFocus=true;return end
   if headerFocus and (input:wasPressed("down") or input:wasPressed("b")) then headerFocus=false;return end
   if headerFocus and (input:wasPressed("a") or input:wasPressed("select")) and not (input:wasPressed("left") or input:wasPressed("right")) then return end
   if input:wasPressed("start") or input:wasPressed("y") then return info(self.items[self.index]) end
   local delta=input:wasPressed("left") and -1 or input:wasPressed("right") and 1 or 0
   if delta~=0 then
    if tab==6 then return end
    local reorder=headerFocus and not (opts and opts.battle) and (input:wasPressed("select") or (type(input.isDown)=="function" and input:isDown("select")))
    if reorder then
     remember()
     local other=tab+delta
     self.swapIndex=nil
     if other>=1 and other<=5 then
      tabs[tab],tabs[other]=tabs[other],tabs[tab];tab=other
      if bridge.setPocketOrder then bridge.setPocketOrder(tabs) end
      last[game.save]=tabs[tab];anchor=nil;refresh(true)
     end
     return
    end
    remember();tab=(tab-1+delta)%5+1;last[game.save]=tabs[tab];refresh(true)
    game.bagSavedMenuItem,game.bagListScrollOffset=0,0
    return
   end
   -- Own SELECT in this virtual list; never let the native callback use
   -- filtered row positions as native physical indexes.
   if input:wasPressed("select") then return swap(self.items[self.index],self) end
   if self.swapIndex and input:wasPressed("b") then self.swapIndex=nil;return end
   local result=baseUpdate(self,dt)
   if game.stack and game.stack:top()==self then remember();anchor=nil end
   return result
  end
  list.draw=function(self,...)
   ensure()
   local oldBlank=self.cursorBlank
   if headerFocus then self.cursorBlank=1 end
   baseDraw(self,...)
   self.cursorBlank=oldBlank
   local Font=safeRequire("src.render.Font")
   if Font and Font.draw and love and love.graphics and game.stack:top()==self then
    local graphics=love.graphics
    graphics.push("all")
    graphics.setColor(0,0,0,1)
    if headerFocus and tab~=6 then Font.draw(">",40,24) end
    Font.draw(tab==6 and pocketTitle(game,"passives") or (string.format("%02d",tab).." "..pocketTitle(game,tabs[tab])),48,24)
    if graphics.line then graphics.line(40,31,151,31) end
    graphics.pop()
   end
  end
  list.cpOpenPassives=function() remember();tab=6;refresh(true) end
  list.cpFocusItem=function(id)
   if not game.data.items[id] then return false end
   tab=tabFor(pocketOf(game,id));refresh(true)
   for i,r in ipairs(list.items) do if r.value==id then
    list.index=i;list.scroll=math.max(0,i-(list.cursorRows or list.rows or 3));return true
   end end
   return false
  end
  refresh(true)
  return list
end
local function attachVisibleBag(g,list,enabled,force)
 if not list or list.cpBagUnfiltered then return end
 if not (list.screenId=="BagMenu" or (list.kind=="bag" and list.closeStartMenu)) then return end
 if not force and not list.closeStartMenu then return end
 attachPocketMenu(g,list,{passives=g.cpOpenPassives==true},enabled)
 if g.cpOpenPassives and list.cpOpenPassives then list.cpOpenPassives();g.cpOpenPassives=nil end
end
local function installPocketMenu(g,enabled)
 local BagMenu=safeRequire("src.ui.BagMenu")
 if not BagMenu or not BagMenu.new or pocketMenus[BagMenu] then return end
 local nativeNew=BagMenu.new
 local ok=pcall(function()
  BagMenu.new=function(game,opts)
   local list=nativeNew(game,opts)
   if opts and opts.cpAll then if list then list.cpBagUnfiltered=true end;return list end
   if opts and opts.battle and (opts.battle.demo or opts.battle.safari) then if list then list.cpBagUnfiltered=true end;return list end
   return attachPocketMenu(game,list,opts or {passives=game.cpOpenPassives==true},enabled)
  end
 end)
 if ok then pocketMenus[BagMenu]=true end
end
-- The native shop performs all purchase/sale validation and money changes.
-- Restore the list cursor only when it becomes active after a transaction.
local function installShopUX()
 local List=safeRequire("src.ui.ListMenu")
 if List and List.new and not shopLists[List] then
  shopLists[List]=true
  local new=List.new
  List.new=function(game,title,items,opts)
   local list=new(game,title,items,opts)
   local b=game and game.cpEditionBridgeV1 and game.cpEditionBridgeV1.items
   if not (b and opts and opts.dialogue and opts.itemBox and type(opts.money)=="function" and type(list.onChoose)=="function" and type(list.update)=="function") then return list end
   local choose,update=list.onChoose,list.update
   local anchor
   list.onChoose=function(item,...)
    if item and not item.cancel and item.value then anchor={id=item.value,slot=item.slot,index=list.index,scroll=list.scroll} end
    return choose(item,...)
   end
   list.update=function(self,dt)
    if anchor and game.stack:top()==self then
     local index
     for i,row in ipairs(self.items or {}) do if row.value==anchor.id and row.slot==anchor.slot then index=i;break end end
     local maxRows=self.cursorRows or self.rows or 3
     self.index=index or math.max(1,math.min(anchor.index,#self.items))
     self.scroll=math.max(0,math.min(anchor.scroll or 0,self.index-1,math.max(0,#self.items-maxRows)))
     self.scroll=math.max(self.scroll,self.index-maxRows)
     anchor=nil
    end
    return update(self,dt)
   end
   return list
  end
 end
 local Q=safeRequire("src.ui.QuantityBox")
 if Q and Q.new and not quantityMenus[Q] then
  quantityMenus[Q]=true
  local new=Q.new
  Q.new=function(game,opts)
   local box=new(game,opts)
   local b=game and game.cpEditionBridgeV1 and game.cpEditionBridgeV1.items
   if b and opts and opts.unitPrice~=nil and type(box.update)=="function" then
    local update=box.update
    box.update=function(self,dt)
     local input=game.input
     if input:wasPressed("right") then self.qty=math.min(self.max,self.qty==1 and 10 or self.qty+10);return end
     if input:wasPressed("left") then self.qty=math.max(1,self.qty-10);return end
     return update(self,dt)
    end
   end
   return box
  end
 end
end

local function installExpShare(wrap,enabled)
 local awardedMon=nil
 local luckyAward=false
 local recipientCount=1
 local gainHook=wrap("exp.gain",function(next,ctx)
  if awardedMon and type(ctx)=="table" and ctx.mon==awardedMon then
   local full=copy(ctx);full.participants=1
   local xp=next(full)
   if cpViola and type(xp)=="number" then
    local factor=recipientCount>1 and .75 or 1
    if enabled("exp_share_boost") or luckyAward then factor=factor*1.25 end
    return math.floor(xp*factor)
   end
   if type(xp)=="number" and (enabled("exp_share_boost") or luckyAward) then return math.floor(xp*1.5) end
   return xp
  end
  local xp=next(ctx)
  if luckyAward and type(xp)=="number" then return math.floor(xp*(cpViola and 1.25 or 1.5)) end
  return xp
 end)
 if not gainHook then return false end
 return wrap("battle.exp_award",function(next,ctx)
  local battle=ctx and ctx.battle
  local g=battle and battle.game
  if not g or not g.save or battle.demo or (battle.kind~="wild" and battle.kind~="trainer") then return next(ctx) end
  local oldLucky=luckyAward
  luckyAward=g.data and g.data.items and g.data.items.LUCKY_EGG~=nil and bagSet(g).LUCKY_EGG==true or false
  local function award()
  if not enabled("exp_share") or count(g.save,"EXP_ALL")<=0
    or type(ctx.applyShare)~="function" then return next(ctx) end
  if not bagSet(g).EXP_ALL then
   -- The item is inactive outside the passive slots. Do not fall into
   -- vanilla's EXP.ALL two-pass penalty merely because it is carried.
   if type(ctx.alive)~="table" or type(ctx.participants)~="number" then return next(ctx) end
   for _,mon in ipairs(ctx.alive) do ctx.applyShare(mon,math.max(1,ctx.participants),true) end
   return
  end
  if type(battle.playerPartyView)~="function" then return next(ctx) end
  local ok,party=pcall(battle.playerPartyView,battle)
  if not ok or type(party)~="table" then return next(ctx) end
  local recipients,seen={},{}
  for _,mon in ipairs(party) do
   if type(mon)=="table" and type(mon.hp)=="number" and mon.hp>0 and not seen[mon] then
    seen[mon]=true;recipients[#recipients+1]=mon
   end
  end
  recipientCount=#recipients
  for _,mon in ipairs(recipients) do
   local previous=awardedMon;awardedMon=mon
   local applied,err=pcall(ctx.applyShare,mon,#recipients,"expAll")
   awardedMon=previous
   if not applied then error(err,0) end
  end
  end
  local result=table.pack(pcall(award))
  luckyAward=oldLucky
  if not result[1] then error(result[2],0) end
  return table.unpack(result,2,result.n)
 end)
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
local CP_SUPPORT={
 GASTLY={kind="party_repel",rank=1,label="REPEL"},
 HAUNTER={kind="party_repel",rank=2,label="SUPER REPEL"},
 GENGAR={kind="party_repel",rank=3,label="MAX REPEL"},
 ABRA={kind="party_escape",rank=1,label="ESCAPE BLOCK"},
 KADABRA={kind="party_escape",rank=2,label="ESCAPE BLOCK"},
 ALAKAZAM={kind="party_escape",rank=3,label="ESCAPE BLOCK"},
 DROWZEE={kind="party_sleep",rank=1,label="WILD SLEEP"},
 HYPNO={kind="party_sleep",rank=2,label="WILD SLEEP"},
 CHANSEY={kind="chansey_healer",rank=1,label="TRAINER WIN HEAL"},
 MEOWTH={kind="party_treasure",rank=1,label="OVERWORLD TREASURE",habitat="overworld",stackable=true},
 PERSIAN={kind="party_treasure",rank=1,label="OVERWORLD TREASURE",habitat="overworld",stackable=true},
 DIGLETT={kind="party_treasure",rank=1,label="CAVE TREASURE",habitat="cave",stackable=true},
 DUGTRIO={kind="party_treasure",rank=1,label="CAVE TREASURE",habitat="cave",stackable=true},
 PARAS={kind="party_treasure",rank=1,label="FOREST TREASURE",habitat="forest",stackable=true},
 PARASECT={kind="party_treasure",rank=1,label="FOREST TREASURE",habitat="forest",stackable=true},
 RATTATA={kind="party_treasure",rank=1,label="DUNGEON TREASURE",habitat="dungeon",stackable=true},
 RATICATE={kind="party_treasure",rank=1,label="DUNGEON TREASURE",habitat="dungeon",stackable=true},
 PSYDUCK={kind="party_aquatic",rank=1,label="AQUATIC EXPERT",stackable=true},
 GOLDUCK={kind="party_aquatic",rank=1,label="AQUATIC EXPERT",stackable=true},
 DITTO={kind="party_rare",rank=1,label="ADAPTABILITY",stackable=true}
}
local function supportAt(game,index)
 local party=game and game.save and game.save.party
 local mon=party and party[index]
 local def=mon and CP_SUPPORT[mon.species]
 return def,mon,index>=4 and index<=6 and mon and (tonumber(mon.hp) or 0)>0
end
support=function(game,kind)
 local best,source
 for i=4,6 do
  local d,mon,active=supportAt(game,i)
  if active and d and d.kind==kind and (not best or d.rank>best.rank) then best,source=d,mon end
 end
 return best,source
end
supportCount=function(game,kind,habitat)
 local n=0;local mons={}
 for i=4,6 do local d,mon,active=supportAt(game,i)
  if active and d and d.kind==kind and d.stackable and (not d.habitat or d.habitat==habitat) then n=n+1;mons[n]=mon end
 end
 return n,mons
end
local function treasureHabitat(game)
 local ow=game and game.overworld;local map=ow and ow.map
 if not map or (game.save and game.save.safari) then return nil end
 local id=tostring(map.id or ""):upper();local ts=tostring(map.def and map.def.tileset or ""):upper()
 if id:find("SAFARI_ZONE",1,true) then return nil end
 if ow.player and ow.player.surfing then return "aquatic" end
 if ts=="FOREST" or id:find("FOREST",1,true) then return "forest" end
 if ts=="CAVERN" or ts=="CAVE" or id:find("CAVE",1,true) or id:find("MT_MOON",1,true) or id:find("ROCK_TUNNEL",1,true) or id:find("SEAFOAM",1,true) or id:find("VICTORY_ROAD",1,true) then return "cave" end
 if ts=="FACILITY" or ts=="CEMETERY" or id:find("POKEMON_TOWER",1,true) or id:find("ROCKET_HIDEOUT",1,true) or id:find("SILPH_CO",1,true) or id:find("POWER_PLANT",1,true) or id:find("POKEMON_MANSION",1,true) or id:find("CINNABAR_MANSION",1,true) or id:find("SS_ANNE",1,true) then return "dungeon" end
 if ts=="OVERWORLD" or ts=="PLATEAU" then return "overworld" end
 -- Ordinary houses, shops, centers, gyms and unsupported interiors are not dungeons.
 return nil
end
local function weights(game,native,partyEnabled,bagEnabled,repelEnabled,rareEnabled)
 local w=copy(native)
 if not game or not game.save or not game.data then return w end
 local bag=bagEnabled and bagSet(game) or {}; local mons=game.data.pokemon or {};local f=partyEnabled and families(mons) or {}
 if bag.RARE_CANDY then
  local ids={}
  for id,x in pairs(w) do if x>0 then ids[#ids+1]=id end end
  table.sort(ids,function(a,b) if w[a]==w[b] then return a<b end return w[a]<w[b] end)
  if #ids>1 then local lo,hi=ids[1],ids[#ids];if cpViola then w[lo]=w[lo]*2 else w[lo],w[hi]=w[hi],w[lo] end end
 end
 local rareCount=rareEnabled and not bag.RARE_CANDY and supportCount(game,"party_rare") or 0
 if rareCount>0 then
  local lo,hi=math.huge,0
  for _,n in pairs(native) do if n>0 then lo=math.min(lo,n);hi=math.max(hi,n) end end
  if lo<hi then
   for id,n in pairs(native) do if n==lo then w[id]=w[id]*(1+rareCount*(cpViola and .5 or 1)) end end
  end
 end
 local rf
 for _,id in ipairs(REPEL_ORDER) do if bag[id] then rf=REPEL_FACTOR[id];break end end
 if repelEnabled then
  local d=support(game,"party_repel")
  if d then
   local factor=REPEL_FACTOR[REPEL_ORDER[4-d.rank]]
   rf=rf~=nil and math.min(rf,factor) or factor
  end
 end
 for id,x in pairs(w) do
  local m=1; local d=mons[id]
  if partyEnabled then
   local party=game.save.party or {}
   for i=1,LEADS do
    local p=party[i]
    if p and p.species and (p.hp==nil or p.hp>0) and mons[p.species] then
     local shared=commonTypes(d,mons[p.species])
     if p.species==id then m=m*(cpViola and 1.75 or 4)
     elseif f[id] and f[id]==f[p.species] then m=m*(cpViola and 1.5 or 3)
     elseif shared>=2 then m=m*(cpViola and 1.3 or 2)
     elseif shared==1 then m=m*(cpViola and 1.15 or 1.5) end
    end
   end
  end
  for _,e in ipairs(d and d.evolutions or {}) do
   if STONES[e.item] and bag[e.item] then m=m*(cpViola and 1.6 or 3);break end
  end
  if isOwned(game,id) then
   -- Repel wins when the antagonistic items are combined.
   if rf~=nil then m=m*rf end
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
local function rollWeighted(game,rows,original,rng,partyEnabled,bagEnabled,repelEnabled,rareEnabled)
 if not original or not original.species or #rows==0 then return original end
 local raw={};local native=false
 for _,r in ipairs(rows) do
  raw[r.species]=(raw[r.species] or 0)+r.weight
  if r.species==original.species and r.level==original.level then native=true end
 end
 if not native then return original end
 local w=weights(game,raw,partyEnabled,bagEnabled,repelEnabled,rareEnabled);local total=0;local changed=false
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
show=function(game,msg,opts)
 local TextBox=safeRequire("src.render.TextBox")
 if not (TextBox and game and game.stack and game.stack.push) then return false end
 game.stack:push(TextBox.new(game,msg,nil,opts));return true
end
local MAX_MART_ITEMS=10
local function availableStock(mod,wanted)
 local stock,seen={},{}
 for _,id in ipairs(wanted) do
  if id~="ESCAPE_ROPE" and id~="POKE_DOLL" and not seen[id] and mod.content.items:get(id) then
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
-- Original CP reward rules derived from Arthur's approved list; native maps are not embedded.
local CP_REWARDS={
 {51,"CERULEAN_CAVE_1F","ground","MAX_ELIXER","MAX_ELIXER",6,"all"},
 {52,"CERULEAN_CAVE_2F","ground","FULL_RESTORE","FULL_RESTORE",6,"all"},
 {53,"CERULEAN_CAVE_2F","ground","ULTRA_BALL","NUGGET",5,"all"},
 {54,"CERULEAN_CAVE_B1F","ground","MAX_REVIVE","MAX_REVIVE",6,"all"},
 {55,"CERULEAN_CAVE_B1F","ground","ULTRA_BALL","SAFARI_BALL",20,"all"},
 {56,"MT_MOON_1F","ground","ESCAPE_ROPE","FULL_HEAL",6,"all"},
 {57,"MT_MOON_1F","ground","MOON_STONE","MOON_STONE",5,"all"},
 {58,"MT_MOON_1F","ground","POTION","NUGGET",5,"all"},
 {59,"MT_MOON_1F","ground","POTION","SUPER_POTION",6,"all"},
 {60,"MT_MOON_1F","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {61,"MT_MOON_1F","ground","TM12","TM12",1,"all"},
 {62,"MT_MOON_B2F","ground","HP_UP","HP_UP",24,"all"},
 {63,"MT_MOON_B2F","ground","TM01","TM01",1,"all"},
 {64,"POKEMON_MANSION_1F","ground","CARBOS","CARBOS",6,"all"},
 {65,"POKEMON_MANSION_1F","ground","ESCAPE_ROPE","MAX_ELIXER",6,"all"},
 {66,"POKEMON_MANSION_2F","ground","CALCIUM","CALCIUM",6,"all"},
 {67,"POKEMON_MANSION_3F","ground","IRON","IRON",6,"all"},
 {68,"POKEMON_MANSION_3F","ground","MAX_POTION","MAX_REVIVE",6,"all"},
 {69,"POKEMON_MANSION_B1F","ground","FULL_RESTORE","FULL_RESTORE",6,"all"},
 {70,"POKEMON_MANSION_B1F","ground","RARE_CANDY","NUGGET",5,"all"},
 {71,"POKEMON_MANSION_B1F","ground","SECRET_KEY","SECRET_KEY",1,"all"},
 {72,"POKEMON_MANSION_B1F","ground","TM14","TM14",1,"all"},
 {73,"POKEMON_MANSION_B1F","ground","TM22","TM22",1,"all"},
 {74,"POKEMON_TOWER_3F","ground","ESCAPE_ROPE","RARE_CANDY",5,"all"},
 {75,"POKEMON_TOWER_4F","ground","AWAKENING","NUGGET",5,"all"},
 {76,"POKEMON_TOWER_4F","ground","ELIXER","MAX_ELIXER",6,"all"},
 {77,"POKEMON_TOWER_4F","ground","HP_UP","FULL_RESTORE",6,"all"},
 {78,"POKEMON_TOWER_5F","ground","NUGGET","NUGGET",5,"all"},
 {79,"POKEMON_TOWER_6F","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {80,"POKEMON_TOWER_6F","ground","X_ACCURACY","GOLD_BOTTLE_CAP",1,"all"},
 {81,"POWER_PLANT","ground","CARBOS","NUGGET",5,"all"},
 {82,"POWER_PLANT","ground","HP_UP","BOTTLE_CAP",5,"all"},
 {83,"POWER_PLANT","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {84,"POWER_PLANT","ground","TM25","TM25",1,"all"},
 {85,"POWER_PLANT","ground","TM33","TM33",1,"all"},
 {86,"ROCKET_HIDEOUT_B1F","ground","ESCAPE_ROPE","RARE_CANDY",5,"all"},
 {87,"ROCKET_HIDEOUT_B1F","ground","HYPER_POTION","BOTTLE_CAP",5,"all"},
 {88,"ROCKET_HIDEOUT_B2F","ground","MOON_STONE","GOLD_BOTTLE_CAP",1,"all"},
 {89,"ROCKET_HIDEOUT_B2F","ground","NUGGET","NUGGET",5,"all"},
 {90,"ROCKET_HIDEOUT_B2F","ground","SUPER_POTION","MAX_REVIVE",6,"all"},
 {91,"ROCKET_HIDEOUT_B2F","ground","TM07","TM07",1,"all"},
 {92,"ROCKET_HIDEOUT_B3F","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {93,"ROCKET_HIDEOUT_B3F","ground","TM10","TM10",1,"all"},
 {94,"ROCKET_HIDEOUT_B4F","ground","HP_UP","NUGGET",5,"all"},
 {95,"ROCKET_HIDEOUT_B4F","ground","IRON","BOTTLE_CAP",5,"all"},
 {96,"ROCKET_HIDEOUT_B4F","ground","LIFT_KEY","LIFT_KEY",1,"all"},
 {97,"ROCKET_HIDEOUT_B4F","ground","SILPH_SCOPE","SILPH_SCOPE",1,"all"},
 {98,"ROCKET_HIDEOUT_B4F","ground","TM02","TM02",1,"all"},
 {99,"ROUTE_2","ground","HP_UP","BOTTLE_CAP",1,"all"},
 {100,"ROUTE_2","ground","MOON_STONE","NUGGET",5,"all"},
 {101,"ROUTE_4","ground","TM04","TM04",1,"all"},
 {102,"ROUTE_9","ground","TM30","TM30",1,"all"},
 {103,"ROUTE_12","ground","IRON","NUGGET",5,"all"},
 {104,"ROUTE_12","ground","TM16","TM16",1,"all"},
 {105,"ROUTE_15","ground","TM20","TM20",1,"all"},
 {106,"ROUTE_24","ground","TM45","TM45",1,"all"},
 {107,"ROUTE_25","ground","TM19","TM19",1,"all"},
 {108,"SS_ANNE_1F_ROOMS","ground","TM08","TM08",1,"all"},
 {109,"SS_ANNE_2F_ROOMS","ground","MAX_ETHER","MAX_ELIXER",6,"all"},
 {110,"SS_ANNE_2F_ROOMS","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {111,"SS_ANNE_B1F_ROOMS","ground","ETHER","FULL_RESTORE",6,"all"},
 {112,"SS_ANNE_B1F_ROOMS","ground","MAX_POTION","MAX_REVIVE",6,"all"},
 {113,"SS_ANNE_B1F_ROOMS","ground","TM44","TM44",1,"all"},
 {114,"SAFARI_ZONE_CENTER","ground","NUGGET","NUGGET",5,"all"},
 {115,"SAFARI_ZONE_EAST","ground","CARBOS","CARBOS",6,"all"},
 {116,"SAFARI_ZONE_EAST","ground","FULL_RESTORE","FULL_RESTORE",6,"all"},
 {117,"SAFARI_ZONE_EAST","ground","MAX_POTION","MAX_POTION",6,"all"},
 {118,"SAFARI_ZONE_EAST","ground","TM37","TM37",1,"all"},
 {119,"SAFARI_ZONE_NORTH","ground","PROTEIN","PROTEIN",6,"all"},
 {120,"SAFARI_ZONE_NORTH","ground","TM40","TM40",1,"all"},
 {121,"SAFARI_ZONE_WEST","ground","GOLD_TEETH","GOLD_TEETH",1,"all"},
 {122,"SAFARI_ZONE_WEST","ground","MAX_POTION","MAX_POTION",6,"all"},
 {123,"SAFARI_ZONE_WEST","ground","MAX_REVIVE","MAX_REVIVE",6,"all"},
 {124,"SAFARI_ZONE_WEST","ground","TM32","TM32",1,"all"},
 {125,"SILPH_CO_3F","ground","HYPER_POTION","MAX_POTION",6,"all"},
 {126,"SILPH_CO_4F","ground","ESCAPE_ROPE","RARE_CANDY",5,"all"},
 {127,"SILPH_CO_4F","ground","FULL_HEAL","FULL_HEAL",6,"all"},
 {128,"SILPH_CO_4F","ground","MAX_REVIVE","MAX_REVIVE",6,"all"},
 {129,"SILPH_CO_5F","ground","CARD_KEY","CARD_KEY",1,"all"},
 {130,"SILPH_CO_5F","ground","PROTEIN","PROTEIN",6,"all"},
 {131,"SILPH_CO_5F","ground","TM09","TM09",1,"all"},
 {132,"SILPH_CO_6F","ground","HP_UP","HP_UP",12,"all"},
 {133,"SILPH_CO_6F","ground","X_ACCURACY","NUGGET",5,"all"},
 {134,"SILPH_CO_7F","ground","CALCIUM","CALCIUM",6,"all"},
 {135,"SILPH_CO_7F","ground","TM03","TM03",1,"all"},
 {136,"SILPH_CO_10F","ground","CARBOS","CARBOS",6,"all"},
 {137,"SILPH_CO_10F","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {138,"SILPH_CO_10F","ground","TM26","TM26",1,"all"},
 {139,"VICTORY_ROAD_1F","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {140,"VICTORY_ROAD_1F","ground","TM43","TM43",1,"all"},
 {141,"VICTORY_ROAD_2F","ground","FULL_HEAL","FULL_HEAL",6,"all"},
 {142,"VICTORY_ROAD_2F","ground","GUARD_SPEC","NUGGET",5,"all"},
 {143,"VICTORY_ROAD_2F","ground","TM05","TM05",1,"all"},
 {144,"VICTORY_ROAD_2F","ground","TM17","TM17",1,"all"},
 {145,"VICTORY_ROAD_3F","ground","MAX_REVIVE","MAX_REVIVE",6,"all"},
 {146,"VICTORY_ROAD_3F","ground","TM47","TM47",1,"all"},
 {147,"VIRIDIAN_FOREST","ground","POKE_BALL","GREAT_BALL",10,"all"},
 {148,"VIRIDIAN_FOREST","ground","POTION","SUPER_POTION",6,"all"},
 {149,"VIRIDIAN_GYM","ground","REVIVE","MAX_ELIXIR",6,"all"},
 {150,"WARDENS_HOUSE","ground","RARE_CANDY","RARE_CANDY",5,"all"},
 {151,"CELADON_CITY","hidden","PP_UP","NUGGET",10,"all"},
 {153,"CERULEAN_CITY","hidden","RARE_CANDY","RARE_CANDY",10,"all"},
 {154,"COPYCATS_HOUSE_2F","hidden","NUGGET","NUGGET",10,"all"},
 {155,"MT_MOON_B2F","hidden","ETHER","MAX_ELIXER",12,"all"},
 {156,"MT_MOON_B2F","hidden","MOON_STONE","ULTRA_BALL",10,"all"},
 {157,"POKEMON_MANSION_1F","hidden","MOON_STONE","NUGGET",10,"all"},
 {158,"POKEMON_MANSION_3F","hidden","MAX_REVIVE","MAX_REVIVE",12,"all"},
 {159,"POKEMON_MANSION_B1F","hidden","RARE_CANDY","RARE_CANDY",10,"all"},
 {160,"POKEMON_TOWER_5F","hidden","ELIXER","MAX_ELIXER",12,"all"},
 {161,"POWER_PLANT","hidden","MAX_ELIXER","MAX_ELIXER",12,"all"},
 {162,"POWER_PLANT","hidden","PP_UP","NUGGET",10,"all"},
 {163,"ROCKET_HIDEOUT_B1F","hidden","PP_UP","MAX_ELIXER",12,"all"},
 {164,"ROCKET_HIDEOUT_B3F","hidden","NUGGET","NUGGET",10,"all"},
 {165,"ROCKET_HIDEOUT_B4F","hidden","SUPER_POTION","FULL_RESTORE",12,"all"},
 {166,"ROUTE_4","hidden","GREAT_BALL","ULTRA_BALL",10,"all"},
 {167,"ROUTE_9","hidden","ETHER","MAX_ELIXER",12,"all"},
 {168,"ROUTE_10","hidden","MAX_ETHER","MAX_ELIXER",12,"all"},
 {169,"ROUTE_10","hidden","SUPER_POTION","MAX_POTION",12,"all"},
 {170,"ROUTE_11","hidden","ESCAPE_ROPE","RARE_CANDY",10,"all"},
 {171,"ROUTE_12","hidden","HYPER_POTION","FULL_RESTORE",12,"all"},
 {172,"ROUTE_13","hidden","CALCIUM","CALCIUM",12,"all"},
 {173,"ROUTE_13","hidden","PP_UP","PP_UP",12,"all"},
 {174,"ROUTE_17","hidden","FULL_RESTORE","FULL_RESTORE",12,"all"},
 {175,"ROUTE_17","hidden","MAX_ELIXER","MAX_ELIXER",12,"all"},
 {176,"ROUTE_17","hidden","MAX_REVIVE","MAX_REVIVE",12,"all"},
 {177,"ROUTE_17","hidden","PP_UP","PP_UP",12,"all"},
 {178,"ROUTE_17","hidden","RARE_CANDY","RARE_CANDY",10,"all"},
 {179,"ROUTE_23","hidden","FULL_RESTORE","FULL_RESTORE",12,"all"},
 {180,"ROUTE_23","hidden","MAX_ETHER","MAX_ELIXER",12,"all"},
 {181,"ROUTE_23","hidden","ULTRA_BALL","ULTRA_BALL",12,"all"},
 {182,"ROUTE_25","hidden","ELIXER","MAX_ELIXER",12,"all"},
 {183,"ROUTE_25","hidden","ETHER","MAX_ELIXER",12,"all"},
 {184,"SS_ANNE_B1F_ROOMS","hidden","HYPER_POTION","MAX_POTION",12,"all"},
 {185,"SS_ANNE_KITCHEN","hidden","GREAT_BALL","ULTRA_BALL",10,"all"},
 {186,"SAFARI_ZONE_GATE","hidden","NUGGET","NUGGET",10,"all"},
 {187,"SAFARI_ZONE_WEST","hidden","REVIVE","MAX_REVIVE",12,"all"},
 {188,"SEAFOAM_ISLANDS_B2F","hidden","NUGGET","NUGGET",10,"all"},
 {189,"SEAFOAM_ISLANDS_B3F","hidden","MAX_ELIXER","MAX_ELIXER",12,"all"},
 {190,"SEAFOAM_ISLANDS_B4F","hidden","ULTRA_BALL","ULTRA_BALL",10,"all"},
 {191,"SILPH_CO_5F","hidden","ELIXER","MAX_ELIXER",12,"all"},
 {192,"SILPH_CO_9F","hidden","MAX_POTION","MAX_POTION",12,"all"},
 {193,"UNDERGROUND_PATH_NORTH_SOUTH","hidden","FULL_RESTORE","FULL_RESTORE",12,"all"},
 {194,"UNDERGROUND_PATH_NORTH_SOUTH","hidden","X_SPECIAL","MAX_REVIVE",12,"all"},
 {195,"UNDERGROUND_PATH_WEST_EAST","hidden","ELIXER","MAX_ELIXER",12,"all"},
 {196,"UNDERGROUND_PATH_WEST_EAST","hidden","NUGGET","NUGGET",10,"all"},
 {197,"UNUSED_MAP_6F","hidden","MAX_ELIXER","MAX_ELIXER",12,"all"},
 {198,"VERMILION_CITY","hidden","MAX_ETHER","MAX_ELIXER",12,"all"},
 {199,"VICTORY_ROAD_2F","hidden","FULL_RESTORE","FULL_RESTORE",12,"all"},
 {200,"VICTORY_ROAD_2F","hidden","ULTRA_BALL","SAFARI_BALL",10,"all"},
 {201,"VIRIDIAN_CITY","hidden","POTION","MAX_POTION",12,"all"},
 {202,"VIRIDIAN_FOREST","hidden","ANTIDOTE","FULL_HEAL",12,"all"},
 {203,"VIRIDIAN_FOREST","hidden","POTION","REVIVE",12,"all"},
 {204,"CERULEAN_CAVE_1F","ground","FULL_RESTORE","FULL_RESTORE",12,"rb"},
 {205,"CERULEAN_CAVE_1F","ground","NUGGET","NUGGET",10,"rb"},
 {206,"CERULEAN_CAVE_1F","hidden","RARE_CANDY","RARE_CANDY",10,"rb"},
 {207,"CERULEAN_CAVE_2F","ground","PP_UP","PP_UP",24,"rb"},
 {208,"CERULEAN_CAVE_B1F","hidden","ULTRA_BALL","SAFARI_BALL",20,"rb"},
 {209,"VIRIDIAN_FOREST","ground","ANTIDOTE","FULL_HEAL",12,"rb"},
 {210,"CERULEAN_CAVE_1F","ground","MAX_REVIVE","MAX_REVIVE",12,"yellow"},
 {211,"CERULEAN_CAVE_1F","ground","RARE_CANDY","RARE_CANDY",10,"yellow"},
 {212,"CERULEAN_CAVE_1F","ground","ULTRA_BALL","SAFARI_BALL",20,"yellow"},
 {213,"CERULEAN_CAVE_1F","hidden","PP_UP","PP_UP",24,"yellow"},
 {214,"CERULEAN_CAVE_2F","ground","MAX_REVIVE","MAX_REVIVE",12,"yellow"},
 {215,"CERULEAN_CAVE_2F","ground","RARE_CANDY","RARE_CANDY",10,"yellow"},
 {216,"CERULEAN_CAVE_2F","hidden","PP_UP","PP_UP",12,"yellow"},
 {217,"CERULEAN_CAVE_B1F","ground","MAX_ELIXER","MAX_ELIXER",12,"yellow"},
 {218,"CERULEAN_CAVE_B1F","ground","ULTRA_BALL","SAFARI_BALL",20,"yellow"},
 {219,"CERULEAN_CAVE_B1F","hidden","PP_UP","HP_UP",24,"yellow"},
 {220,"VIRIDIAN_FOREST","ground","POTION","FULL_RESTORE",1,"yellow"},
}

-- Runtime-only CP reward adapters; no native map data, text or asset is shipped.
local CP_VIOLA_REWARDS={
 {51,"CERULEAN_CAVE_1F","ground","MAX_ELIXER","MAX_ELIXER",2,"all"},
 {52,"CERULEAN_CAVE_2F","ground","FULL_RESTORE","FULL_RESTORE",3,"all"},
 {53,"CERULEAN_CAVE_2F","ground","ULTRA_BALL","BOTTLE_CAP",1,"all"},
 {54,"CERULEAN_CAVE_B1F","ground","MAX_REVIVE","MAX_REVIVE",2,"all"},
 {55,"CERULEAN_CAVE_B1F","ground","ULTRA_BALL","SAFARI_BALL",5,"all"},
 {56,"MT_MOON_1F","ground","ESCAPE_ROPE","ANTIDOTE",2,"all"},
 {57,"MT_MOON_1F","ground","MOON_STONE","MOON_STONE",1,"all"},
 {58,"MT_MOON_1F","ground","POTION","POTION",2,"all"},
 {59,"MT_MOON_1F","ground","POTION","SUPER_POTION",1,"all"},
 {60,"MT_MOON_1F","ground","RARE_CANDY","RARE_CANDY",1,"all"},
 {61,"MT_MOON_1F","ground","TM12","TM12",1,"all"},
 {62,"MT_MOON_B2F","ground","HP_UP","HP_UP",1,"all"},
 {63,"MT_MOON_B2F","ground","TM01","TM01",1,"all"},
 {64,"POKEMON_MANSION_1F","ground","CARBOS","CARBOS",2,"all"},
 {65,"POKEMON_MANSION_1F","ground","ESCAPE_ROPE","ELIXER",2,"all"},
 {66,"POKEMON_MANSION_2F","ground","CALCIUM","CALCIUM",2,"all"},
 {67,"POKEMON_MANSION_3F","ground","IRON","IRON",2,"all"},
 {68,"POKEMON_MANSION_3F","ground","MAX_POTION","MAX_POTION",3,"all"},
 {69,"POKEMON_MANSION_B1F","ground","FULL_RESTORE","FULL_RESTORE",2,"all"},
 {70,"POKEMON_MANSION_B1F","ground","RARE_CANDY","RARE_CANDY",2,"all"},
 {71,"POKEMON_MANSION_B1F","ground","SECRET_KEY","SECRET_KEY",1,"all"},
 {72,"POKEMON_MANSION_B1F","ground","TM14","TM14",1,"all"},
 {73,"POKEMON_MANSION_B1F","ground","TM22","TM22",1,"all"},
 {74,"POKEMON_TOWER_3F","ground","ESCAPE_ROPE","AWAKENING",3,"all"},
 {75,"POKEMON_TOWER_4F","ground","AWAKENING","AWAKENING",2,"all"},
 {76,"POKEMON_TOWER_4F","ground","ELIXER","ELIXER",1,"all"},
 {77,"POKEMON_TOWER_4F","ground","HP_UP","HP_UP",1,"all"},
 {78,"POKEMON_TOWER_5F","ground","NUGGET","NUGGET",1,"all"},
 {79,"POKEMON_TOWER_6F","ground","RARE_CANDY","RARE_CANDY",1,"all"},
 {80,"POKEMON_TOWER_6F","ground","X_ACCURACY","BOTTLE_CAP",1,"all"},
 {81,"POWER_PLANT","ground","CARBOS","CARBOS",2,"all"},
 {82,"POWER_PLANT","ground","HP_UP","BOTTLE_CAP",1,"all"},
 {83,"POWER_PLANT","ground","RARE_CANDY","RARE_CANDY",2,"all"},
 {84,"POWER_PLANT","ground","TM25","TM25",1,"all"},
 {85,"POWER_PLANT","ground","TM33","TM33",1,"all"},
 {86,"ROCKET_HIDEOUT_B1F","ground","ESCAPE_ROPE","FULL_HEAL",2,"all"},
 {87,"ROCKET_HIDEOUT_B1F","ground","HYPER_POTION","HYPER_POTION",2,"all"},
 {88,"ROCKET_HIDEOUT_B2F","ground","MOON_STONE","MOON_STONE",1,"all"},
 {89,"ROCKET_HIDEOUT_B2F","ground","NUGGET","NUGGET",1,"all"},
 {90,"ROCKET_HIDEOUT_B2F","ground","SUPER_POTION","SUPER_POTION",2,"all"},
 {91,"ROCKET_HIDEOUT_B2F","ground","TM07","TM07",1,"all"},
 {92,"ROCKET_HIDEOUT_B3F","ground","RARE_CANDY","RARE_CANDY",1,"all"},
 {93,"ROCKET_HIDEOUT_B3F","ground","TM10","TM10",1,"all"},
 {94,"ROCKET_HIDEOUT_B4F","ground","HP_UP","HP_UP",1,"all"},
 {95,"ROCKET_HIDEOUT_B4F","ground","IRON","IRON",1,"all"},
 {96,"ROCKET_HIDEOUT_B4F","ground","LIFT_KEY","LIFT_KEY",1,"all"},
 {97,"ROCKET_HIDEOUT_B4F","ground","SILPH_SCOPE","SILPH_SCOPE",1,"all"},
 {98,"ROCKET_HIDEOUT_B4F","ground","TM02","TM02",1,"all"},
 {99,"ROUTE_2","ground","HP_UP","HP_UP",1,"all"},
 {100,"ROUTE_2","ground","MOON_STONE","MOON_STONE",1,"all"},
 {101,"ROUTE_4","ground","TM04","TM04",1,"all"},
 {102,"ROUTE_9","ground","TM30","TM30",1,"all"},
 {103,"ROUTE_12","ground","IRON","IRON",1,"all"},
 {104,"ROUTE_12","ground","TM16","TM16",1,"all"},
 {105,"ROUTE_15","ground","TM20","TM20",1,"all"},
 {106,"ROUTE_24","ground","TM45","TM45",1,"all"},
 {107,"ROUTE_25","ground","TM19","TM19",1,"all"},
 {108,"SS_ANNE_1F_ROOMS","ground","TM08","TM08",1,"all"},
 {109,"SS_ANNE_2F_ROOMS","ground","MAX_ETHER","MAX_ETHER",1,"all"},
 {110,"SS_ANNE_2F_ROOMS","ground","RARE_CANDY","RARE_CANDY",1,"all"},
 {111,"SS_ANNE_B1F_ROOMS","ground","ETHER","ETHER",2,"all"},
 {112,"SS_ANNE_B1F_ROOMS","ground","MAX_POTION","HYPER_POTION",2,"all"},
 {113,"SS_ANNE_B1F_ROOMS","ground","TM44","TM44",1,"all"},
 {114,"SAFARI_ZONE_CENTER","ground","NUGGET","NUGGET",1,"all"},
 {115,"SAFARI_ZONE_EAST","ground","CARBOS","CARBOS",1,"all"},
 {116,"SAFARI_ZONE_EAST","ground","FULL_RESTORE","FULL_RESTORE",1,"all"},
 {117,"SAFARI_ZONE_EAST","ground","MAX_POTION","HYPER_POTION",2,"all"},
 {118,"SAFARI_ZONE_EAST","ground","TM37","TM37",1,"all"},
 {119,"SAFARI_ZONE_NORTH","ground","PROTEIN","PROTEIN",1,"all"},
 {120,"SAFARI_ZONE_NORTH","ground","TM40","TM40",1,"all"},
 {121,"SAFARI_ZONE_WEST","ground","GOLD_TEETH","GOLD_TEETH",1,"all"},
 {122,"SAFARI_ZONE_WEST","ground","MAX_POTION","MAX_POTION",1,"all"},
 {123,"SAFARI_ZONE_WEST","ground","MAX_REVIVE","MAX_REVIVE",1,"all"},
 {124,"SAFARI_ZONE_WEST","ground","TM32","TM32",1,"all"},
 {125,"SILPH_CO_3F","ground","HYPER_POTION","HYPER_POTION",3,"all"},
 {126,"SILPH_CO_4F","ground","ESCAPE_ROPE","FULL_HEAL",2,"all"},
 {127,"SILPH_CO_4F","ground","FULL_HEAL","FULL_HEAL",2,"all"},
 {128,"SILPH_CO_4F","ground","MAX_REVIVE","MAX_REVIVE",1,"all"},
 {129,"SILPH_CO_5F","ground","CARD_KEY","CARD_KEY",1,"all"},
 {130,"SILPH_CO_5F","ground","PROTEIN","PROTEIN",2,"all"},
 {131,"SILPH_CO_5F","ground","TM09","TM09",1,"all"},
 {132,"SILPH_CO_6F","ground","HP_UP","HP_UP",2,"all"},
 {133,"SILPH_CO_6F","ground","X_ACCURACY","BOTTLE_CAP",1,"all"},
 {134,"SILPH_CO_7F","ground","CALCIUM","CALCIUM",2,"all"},
 {135,"SILPH_CO_7F","ground","TM03","TM03",1,"all"},
 {136,"SILPH_CO_10F","ground","CARBOS","CARBOS",2,"all"},
 {137,"SILPH_CO_10F","ground","RARE_CANDY","RARE_CANDY",2,"all"},
 {138,"SILPH_CO_10F","ground","TM26","TM26",1,"all"},
 {139,"VICTORY_ROAD_1F","ground","RARE_CANDY","RARE_CANDY",2,"all"},
 {140,"VICTORY_ROAD_1F","ground","TM43","TM43",1,"all"},
 {141,"VICTORY_ROAD_2F","ground","FULL_HEAL","FULL_HEAL",3,"all"},
 {142,"VICTORY_ROAD_2F","ground","GUARD_SPEC","FULL_RESTORE",2,"all"},
 {143,"VICTORY_ROAD_2F","ground","TM05","TM05",1,"all"},
 {144,"VICTORY_ROAD_2F","ground","TM17","TM17",1,"all"},
 {145,"VICTORY_ROAD_3F","ground","MAX_REVIVE","MAX_REVIVE",2,"all"},
 {146,"VICTORY_ROAD_3F","ground","TM47","TM47",1,"all"},
 {147,"VIRIDIAN_FOREST","ground","POKE_BALL","POKE_BALL",3,"all"},
 {148,"VIRIDIAN_FOREST","ground","POTION","POTION",2,"all"},
 {149,"VIRIDIAN_GYM","ground","REVIVE","REVIVE",2,"all"},
 {150,"WARDENS_HOUSE","ground","RARE_CANDY","RARE_CANDY",1,"all"},
 {151,"CELADON_CITY","hidden","PP_UP","PP_UP",1,"all"},
 {153,"CERULEAN_CITY","hidden","RARE_CANDY","RARE_CANDY",1,"all"},
 {154,"COPYCATS_HOUSE_2F","hidden","NUGGET","NUGGET",1,"all"},
 {155,"MT_MOON_B2F","hidden","ETHER","ETHER",2,"all"},
 {156,"MT_MOON_B2F","hidden","MOON_STONE","MOON_STONE",1,"all"},
 {157,"POKEMON_MANSION_1F","hidden","MOON_STONE","MOON_STONE",1,"all"},
 {158,"POKEMON_MANSION_3F","hidden","MAX_REVIVE","MAX_REVIVE",2,"all"},
 {159,"POKEMON_MANSION_B1F","hidden","RARE_CANDY","RARE_CANDY",2,"all"},
 {160,"POKEMON_TOWER_5F","hidden","ELIXER","ELIXER",2,"all"},
 {161,"POWER_PLANT","hidden","MAX_ELIXER","MAX_ELIXER",2,"all"},
 {162,"POWER_PLANT","hidden","PP_UP","PP_UP",1,"all"},
 {163,"ROCKET_HIDEOUT_B1F","hidden","PP_UP","PP_UP",1,"all"},
 {164,"ROCKET_HIDEOUT_B3F","hidden","NUGGET","NUGGET",1,"all"},
 {165,"ROCKET_HIDEOUT_B4F","hidden","SUPER_POTION","HYPER_POTION",2,"all"},
 {166,"ROUTE_4","hidden","GREAT_BALL","GREAT_BALL",2,"all"},
 {167,"ROUTE_9","hidden","ETHER","ETHER",2,"all"},
 {168,"ROUTE_10","hidden","MAX_ETHER","MAX_ETHER",1,"all"},
 {169,"ROUTE_10","hidden","SUPER_POTION","SUPER_POTION",2,"all"},
 {170,"ROUTE_11","hidden","ESCAPE_ROPE","GREAT_BALL",3,"all"},
 {171,"ROUTE_12","hidden","HYPER_POTION","HYPER_POTION",2,"all"},
 {172,"ROUTE_13","hidden","CALCIUM","CALCIUM",1,"all"},
 {173,"ROUTE_13","hidden","PP_UP","PP_UP",1,"all"},
 {174,"ROUTE_17","hidden","FULL_RESTORE","FULL_RESTORE",2,"all"},
 {175,"ROUTE_17","hidden","MAX_ELIXER","MAX_ELIXER",1,"all"},
 {176,"ROUTE_17","hidden","MAX_REVIVE","MAX_REVIVE",1,"all"},
 {177,"ROUTE_17","hidden","PP_UP","PP_UP",1,"all"},
 {178,"ROUTE_17","hidden","RARE_CANDY","RARE_CANDY",1,"all"},
 {179,"ROUTE_23","hidden","FULL_RESTORE","FULL_RESTORE",3,"all"},
 {180,"ROUTE_23","hidden","MAX_ETHER","MAX_ETHER",2,"all"},
 {181,"ROUTE_23","hidden","ULTRA_BALL","ULTRA_BALL",3,"all"},
 {182,"ROUTE_25","hidden","ELIXER","ELIXER",1,"all"},
 {183,"ROUTE_25","hidden","ETHER","ETHER",2,"all"},
 {184,"SS_ANNE_B1F_ROOMS","hidden","HYPER_POTION","HYPER_POTION",1,"all"},
 {185,"SS_ANNE_KITCHEN","hidden","GREAT_BALL","GREAT_BALL",3,"all"},
 {186,"SAFARI_ZONE_GATE","hidden","NUGGET","NUGGET",1,"all"},
 {187,"SAFARI_ZONE_WEST","hidden","REVIVE","REVIVE",2,"all"},
 {188,"SEAFOAM_ISLANDS_B2F","hidden","NUGGET","NUGGET",1,"all"},
 {189,"SEAFOAM_ISLANDS_B3F","hidden","MAX_ELIXER","MAX_ELIXER",1,"all"},
 {190,"SEAFOAM_ISLANDS_B4F","hidden","ULTRA_BALL","ULTRA_BALL",3,"all"},
 {191,"SILPH_CO_5F","hidden","ELIXER","ELIXER",2,"all"},
 {192,"SILPH_CO_9F","hidden","MAX_POTION","MAX_POTION",2,"all"},
 {193,"UNDERGROUND_PATH_NORTH_SOUTH","hidden","FULL_RESTORE","FULL_RESTORE",1,"all"},
 {194,"UNDERGROUND_PATH_NORTH_SOUTH","hidden","X_SPECIAL","X_SPECIAL",1,"all"},
 {195,"UNDERGROUND_PATH_WEST_EAST","hidden","ELIXER","ELIXER",2,"all"},
 {196,"UNDERGROUND_PATH_WEST_EAST","hidden","NUGGET","NUGGET",1,"all"},
 {197,"UNUSED_MAP_6F","hidden","MAX_ELIXER","MAX_ELIXER",1,"all"},
 {198,"VERMILION_CITY","hidden","MAX_ETHER","MAX_ETHER",1,"all"},
 {199,"VICTORY_ROAD_2F","hidden","FULL_RESTORE","FULL_RESTORE",2,"all"},
 {200,"VICTORY_ROAD_2F","hidden","ULTRA_BALL","ULTRA_BALL",3,"all"},
 {201,"VIRIDIAN_CITY","hidden","POTION","POTION",2,"all"},
 {202,"VIRIDIAN_FOREST","hidden","ANTIDOTE","ANTIDOTE",2,"all"},
 {203,"VIRIDIAN_FOREST","hidden","POTION","POTION",2,"all"},
 {204,"CERULEAN_CAVE_1F","ground","FULL_RESTORE","FULL_RESTORE",3,"rb"},
 {205,"CERULEAN_CAVE_1F","ground","NUGGET","NUGGET",2,"rb"},
 {206,"CERULEAN_CAVE_1F","hidden","RARE_CANDY","RARE_CANDY",2,"rb"},
 {207,"CERULEAN_CAVE_2F","ground","PP_UP","PP_UP",2,"rb"},
 {208,"CERULEAN_CAVE_B1F","hidden","ULTRA_BALL","GOLD_BOTTLE_CAP",1,"rb"},
 {209,"VIRIDIAN_FOREST","ground","ANTIDOTE","ANTIDOTE",2,"rb"},
 {210,"CERULEAN_CAVE_1F","ground","MAX_REVIVE","MAX_REVIVE",2,"yellow"},
 {211,"CERULEAN_CAVE_1F","ground","RARE_CANDY","RARE_CANDY",2,"yellow"},
 {212,"CERULEAN_CAVE_1F","ground","ULTRA_BALL","SAFARI_BALL",5,"yellow"},
 {213,"CERULEAN_CAVE_1F","hidden","PP_UP","PP_UP",2,"yellow"},
 {214,"CERULEAN_CAVE_2F","ground","MAX_REVIVE","MAX_REVIVE",2,"yellow"},
 {215,"CERULEAN_CAVE_2F","ground","RARE_CANDY","RARE_CANDY",2,"yellow"},
 {216,"CERULEAN_CAVE_2F","hidden","PP_UP","PP_UP",1,"yellow"},
 {217,"CERULEAN_CAVE_B1F","ground","MAX_ELIXER","MAX_ELIXER",2,"yellow"},
 {218,"CERULEAN_CAVE_B1F","ground","ULTRA_BALL","SAFARI_BALL",5,"yellow"},
 {219,"CERULEAN_CAVE_B1F","hidden","PP_UP","GOLD_BOTTLE_CAP",1,"yellow"},
 {220,"VIRIDIAN_FOREST","ground","POTION","POTION",2,"yellow"},
}

local function cpNorm(s)
 return tostring(s or ""):upper():gsub("[^A-Z0-9]","")
end
local cpAliases={
 CERULEAN_CAVE_1F={"UNKNOWN_DUNGEON_1F"},CERULEAN_CAVE_2F={"UNKNOWN_DUNGEON_2F"},CERULEAN_CAVE_B1F={"UNKNOWN_DUNGEON_B1F"},
 POKEMON_MANSION_1F={"CINNABAR_MANSION_1F"},POKEMON_MANSION_2F={"CINNABAR_MANSION_2F"},
 POKEMON_MANSION_3F={"CINNABAR_MANSION_3F"},POKEMON_MANSION_B1F={"CINNABAR_MANSION_B1F"},
 UNDERGROUND_PATH_NORTH_SOUTH={"UNDERGROUND_PATH_NS","UNDERGROUND_PATH_N_S"},
 UNDERGROUND_PATH_WEST_EAST={"UNDERGROUND_PATH_WE","UNDERGROUND_PATH_W_E"},
 SAFARI_ZONE_CENTER={"SAFARI_ZONE_CENTER_AREA"}, SAFARI_ZONE_EAST={"SAFARI_ZONE_EAST_AREA"},
 SAFARI_ZONE_NORTH={"SAFARI_ZONE_NORTH_AREA"},SAFARI_ZONE_WEST={"SAFARI_ZONE_WEST_AREA"},
 SS_ANNE_1F_ROOMS={"SS_ANNE_1F_ROOMS"},SS_ANNE_2F_ROOMS={"SS_ANNE_2F_ROOMS"},SS_ANNE_B1F_ROOMS={"SS_ANNE_B1F_ROOMS"},
 UNUSED_MAP_6F={"UNUSED_MAP_6F"},WARDENS_HOUSE={"WARDEN_HOUSE"},
}
local function cpMap(data,name)
 local candidates={}
 local names={[cpNorm(name)]=true}
 for _,a in ipairs(cpAliases[name] or {}) do names[cpNorm(a)]=true end
 for id,d in pairs(data.maps or {}) do
  if type(id)=="string" and type(d)=="table" and (names[cpNorm(id)] or names[cpNorm(d.label)] or names[cpNorm(d.id)]) then candidates[#candidates+1]=id end
 end
 if #candidates==1 then return candidates[1] end
end
local function cpItem(data,id)
 if data.items[id] then return id end
 local normalized=cpNorm(id):gsub("ELIXER","ELIXIR")
 local match
 for k,v in pairs(data.items or {}) do
  if cpNorm(k):gsub("ELIXER","ELIXIR")==normalized or cpNorm(v.name):gsub("ELIXER","ELIXIR")==normalized then
   if match and match~=k then return nil end
   match=k
  end
 end
 return match
end
local function cpIsUnique(g,id)
 if type(id)~="string" or id=="OLD_AMBER" or id=="DOME_FOSSIL" or id=="HELIX_FOSSIL" or id:find("BADGE",1,true) then return false end
 local d=g and g.data and g.data.items and g.data.items[id]
 if not d then return false end
 return KEY_ITEMS[id] or d.keyItem==true or d.machine~=nil or id:match("^TM_")~=nil or id:match("^HM_")~=nil or (d.tossable==false and (d.stackable==false or d.maxStack==1) and (d.sellable==false or tonumber(d.price or 0)==0))
end
local function cpPCCount(s,id)
 local n=s and s.pcItems and s.pcItems[id]
 return n==true and 1 or tonumber(n) or 0
end
local function cpOwned(s,id) return count(s,id)>0 or cpPCCount(s,id)>0 end
local function cpTopKind(g)
 local t=g and g.stack and g.stack.top and g.stack:top()
 return t and t.kind
end
local function cpLog(mod,fmt,...)
 if mod.log and mod.log.warn then mod.log:warn(fmt,...) end
end
local function cpVersion(g)
 local v=g.save and g.save.version
 if not v then local V=safeRequire("src.core.GameVersion");if V and V.get then v=V.get() end end
 return type(v)=="string" and v:lower() or "red"
end
local function cpPlanRewards(g,mod,enabled)
 local plan={ground={},hidden={},coins={},applied={},skipped={},rewrites={}}
 local data=g.data
 local ver=cpVersion(g)
 if not (ver=="red" or ver=="blue" or ver=="yellow" or ver=="green") then return plan end
 local function skip(r,reason)
  plan.skipped[r[1]]=reason
 end
 if enabled("custom_rewards") then
  local groups={}
  for _,r in ipairs(CP_REWARDS) do
   if r[7]=="all" or (r[7]=="yellow" and ver=="yellow") or (r[7]=="rb" and ver~="yellow") then
    local key=r[2]..":"..r[3]..":"..r[4]
    groups[key]=groups[key] or {};groups[key][#groups[key]+1]=r
   end
  end
  for _,rows in pairs(groups) do
   local first=rows[1];local changed=false
   for _,r in ipairs(rows) do if r[4]~=r[5] or r[6]~=1 then changed=true end end
   if changed then
    local map=cpMap(data,first[2]);local old=cpItem(data,first[4]);local matches={}
    -- Never enable an unused map or fabricate a point that isn't on the installed edition.
    if map and old and first[2]~="UNUSED_MAP_6F" then
     local list=first[3]=="ground" and data.maps[map].objects or data.field and data.field.hiddenItems and data.field.hiddenItems[map]
     for i,o in ipairs(list or {}) do
      if o.item==old and not o.pokemon then
       local key
       if first[3]=="ground" then key=map.."_obj_"..tostring(o.index or i)
       elseif type(o.x)=="number" and type(o.y)=="number" then key=map.."_"..o.x.."_"..o.y end
       if key then matches[#matches+1]={o=o,key=key,index=tonumber(o.index) or i} end
      end
     end
    end
    table.sort(matches,function(a,b)return a.index<b.index end)
    table.sort(rows,function(a,b)return a[1]<b[1] end)
    -- Cardinality check prevents matching the wrong pickup if a release has different data.
    if #matches~=#rows then
     for _,r in ipairs(rows) do if r[4]~=r[5] or r[6]~=1 then skip(r,"map/item/count mismatch or inaccessible") end end
    else
     for i,r in ipairs(rows) do
      local m=matches[i];local new=cpItem(data,r[5])
      if not new then skip(r,"new item unavailable")
      elseif r[4]~=r[5] or r[6]~=1 then
       local dst=plan[r[3]]
       if dst[m.key] then skip(r,"ambiguous point")
       else
        local entry={id=new,old=old,qty=r[6],number=r[1],key=m.key,object=m.o}
        dst[m.key]=entry;plan.applied[r[1]]=true
        -- Keep the native object index / coordinates and native collected flags.
        plan.rewrites[#plan.rewrites+1]={object=m.o,old=m.o.item,new=new,qty=r[6]}
       end
      end
     end
    end
   end
  end
 end
 for _,r in ipairs(plan.rewrites) do r.object.item=r.new;r.object.cpRewardQty=r.qty end
 if enabled("custom_corner_coins") then
  local field=data.field or {}
  local map=cpMap(data,"GAME_CORNER") or cpMap(data,"CELADON_GAME_CORNER")
  local rows=map and field.hiddenCoins and field.hiddenCoins[map]
  local spots,seen,blocked={},{},{}
  for _,h in ipairs(map and field.slotMachines and field.slotMachines[map] or {}) do blocked[tostring(h.x)..":"..tostring(h.y)]=true end
  -- Preserve seat interactions and count only native coin coordinates.
  for _,h in ipairs(rows or {}) do
   local k=tostring(h.x)..":"..tostring(h.y)
   if type(h.x)=="number" and type(h.y)=="number" and not seen[k] and not blocked[k] then
    seen[k]=true;spots[#spots+1]=h
   end
  end
  if #spots>0 then
   local base,rem=math.floor(cpCornerCoins/#spots),cpCornerCoins%#spots
   for i,h in ipairs(spots) do
    local k=map.."_"..h.x.."_"..h.y
    local qty=base+(i<=rem and 1 or 0)
    plan.coins[k]={qty=qty,number=152};h.cpRewardQty=qty
   end
   plan.applied[152]=true
  else plan.skipped[152]="no native hidden coin points" end
 end
 local ok,missing=0,0
 for _ in pairs(plan.applied) do ok=ok+1 end
 for _ in pairs(plan.skipped) do missing=missing+1 end
 if missing>0 then cpLog(mod,"CP rewards: %d data matches, %d skipped; see bridge.rewardAudit.",ok,missing) end
 return plan
end
local function cpUndoPlan(plan)
 for _,r in ipairs(plan and plan.rewrites or {}) do r.object.item=r.old;r.object.cpRewardQty=nil end
end
local function cpGrant(g,r,flags,unique)
 local s=g.save
 if flags[r.key] then return false,"already" end
 if unique and cpOwned(s,r.id) then flags[r.key]=true;show(g,"ALREADY OWNED.");return true end
 local Bag=safeRequire("src.inventory.Bag")
 if not Bag or not Bag.add or not Bag.add(s,r.id,r.qty,g.data) then
  show(g,"MAKE ROOM IN YOUR BAG.");return false,"full"
 end
 flags[r.key]=true
 local def=g.data.items[r.id]
 show(g,"FOUND "..tostring(def and def.name or r.id).." x"..r.qty.."!")
 return true
end

local function cpConfigureItems(mod)
 local raw=mod
 local profileName
 mod,profileName=cpProfileAttach(raw,"items",{
  chansey_healer="on",escape_prevention="off",running_mode="hold",
  running_speed="1.5",bike_speed="1.5",surf_speed="1",
  exp_share_boost="off",dark_caves="on"
 },{dexnavItemsSettingsV1=true,cpPocketOrderV1=true,cpBagProfilesV1=true})
 if profileName=="original" then return mod,profileName end
 cpViola=profileName=="viola"
 if cpViola then
  CP_REWARDS=CP_VIOLA_REWARDS;cpCornerCoins=650
  DOLL_MULT=1.20;BALL_BOOST={POKE_BALL=.05,GREAT_BALL=.10,ULTRA_BALL=.15,SAFARI_BALL=.20,MASTER_BALL=.25}
  ROD_BOOST={OLD_ROD=.15,GOOD_ROD=.30,SUPER_ROD=.50}
  REPEL_FACTOR={REPEL=.8,SUPER_REPEL=.5,MAX_REPEL=.25};LEADS=1
  PRICE_CAP=12000;PRICE_GOLD=75000
  PRICES={
   POKE_BALL=200,GREAT_BALL=600,ULTRA_BALL=1200,SAFARI_BALL=2000,MASTER_BALL=100000,
   POTION=300,SUPER_POTION=750,HYPER_POTION=1500,MAX_POTION=2500,FULL_RESTORE=3500,
   REVIVE=1500,MAX_REVIVE=4000,ANTIDOTE=150,BURN_HEAL=250,ICE_HEAL=250,AWAKENING=250,PARLYZ_HEAL=200,FULL_HEAL=800,
   ETHER=1500,MAX_ETHER=3500,ELIXER=4500,MAX_ELIXER=9000,FRESH_WATER=450,SODA_POP=750,LEMONADE=1100,
   HP_UP=5000,PROTEIN=5000,IRON=5000,CARBOS=5000,CALCIUM=5000,PP_UP=10000,RARE_CANDY=12000,
   FIRE_STONE=2500,WATER_STONE=2500,THUNDER_STONE=2500,LEAF_STONE=2500,MOON_STONE=5000,
   X_ATTACK=800,X_DEFEND=800,X_SPEED=800,X_SPECIAL=800,X_ACCURACY=1200,DIRE_HIT=900,GUARD_SPEC=900,
   REPEL=200,SUPER_REPEL=450,MAX_REPEL=750,ESCAPE_ROPE=0,POKE_DOLL=0,NUGGET=10000
  }
  HEAL={POTION=30,SUPER_POTION=65,HYPER_POTION=150,FRESH_WATER=40,SODA_POP=70,LEMONADE=100}
  SHOPS={
   ViridianMart={"POKE_BALL","POTION","ANTIDOTE","PARLYZ_HEAL","REPEL"},
   PewterMart={"POKE_BALL","POTION","ANTIDOTE","PARLYZ_HEAL","AWAKENING","REPEL"},
   CeruleanMart={"POKE_BALL","GREAT_BALL","POTION","SUPER_POTION","ANTIDOTE","AWAKENING","PARLYZ_HEAL","REPEL"},
   VermilionMart={"POKE_BALL","GREAT_BALL","SUPER_POTION","REVIVE","ANTIDOTE","BURN_HEAL","AWAKENING","SUPER_REPEL"},
   LavenderMart={"GREAT_BALL","SUPER_POTION","HYPER_POTION","REVIVE","AWAKENING","FULL_HEAL","SUPER_REPEL"},
   FuchsiaMart={"GREAT_BALL","ULTRA_BALL","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL","MAX_REPEL"},
   SaffronMart={"ULTRA_BALL","HYPER_POTION","MAX_POTION","REVIVE","FULL_HEAL","SUPER_REPEL","MAX_REPEL"},
   CinnabarMart={"ULTRA_BALL","HYPER_POTION","MAX_POTION","FULL_RESTORE","REVIVE","FULL_HEAL","MAX_REPEL"},
   IndigoPlateauLobby={"ULTRA_BALL","FULL_RESTORE","MAX_POTION","REVIVE","MAX_REVIVE","FULL_HEAL","MAX_ETHER","MAX_ELIXER","MAX_REPEL","BOTTLE_CAP"}
  }
  CELADON.CeladonMart2F.TEXT_CELADONMART2F_CLERK1={"POKE_BALL","GREAT_BALL","SUPER_POTION","HYPER_POTION","REVIVE","FULL_HEAL","SUPER_REPEL"}
  CELADON.CeladonMart4F.TEXT_CELADONMART4F_CLERK={"FIRE_STONE","WATER_STONE","THUNDER_STONE","LEAF_STONE","LINK_CORD"}
  CELADON.CeladonMart5F.TEXT_CELADONMART5F_CLERK2={"HP_UP","PROTEIN","IRON","CARBOS","CALCIUM","PP_UP"}
 end
 local function addItem(id,name,price,effect,fn)
  mod.content.item_effects:register(effect,{field=true,battle=false,needsTarget=true,use=fn})
  if mod.content.items:get(id) then mod.content.items:patch(id,{name=name,price=price,effect=effect,needsTarget=true,tossable=true,keyItem=false})
  else mod.content.items:register(id,{id=id,name=name,price=price,effect=effect,needsTarget=true,tossable=true}) end
 end
 addItem("LINK_CORD","LINK CORD",cpViola and 3500 or 2500,"CP_ITEMS_LINK",linkEffect)
 addItem("BOTTLE_CAP","BOTTLE CAP",PRICE_CAP,"CP_ITEMS_CAP",function(ctx) return maxDVs(ctx,false) end)
 addItem("GOLD_BOTTLE_CAP","GOLD B.CAP",PRICE_GOLD,"CP_ITEMS_GOLD",function(ctx) return maxDVs(ctx,true) end)
 return mod,profileName
end

return function(mod)
 local profileName
 mod,profileName=cpConfigureItems(mod)
 if profileName=="original" then return end
 local game, lastRepel, pending, lastWild, lastFishing
 local rewardsOn=true
 local installed=setmetatable({},{__mode="k"})
 local dollBagGuard=setmetatable({},{__mode="k"})
 local dollMigrated=setmetatable({},{__mode="k"})
 local function uniqueDoll(g)
  local s=g and g.save;if not s then return end
  local Bag=safeRequire("src.inventory.Bag");if not Bag or type(Bag.add)~="function" then return end
  if not dollBagGuard[Bag] then
   dollBagGuard[Bag]=true
   local originalAdd=Bag.add
   Bag.add=function(save,id,qty,data,...)
    qty=qty or 1
    if game and game.save==save then
     if cpIsUnique(game,id) then
      if qty~=1 or count(save,id)>0 then return false end
      if cpPCCount(save,id)>0 and cpTopKind(game)~="pc_item_withdraw" then return false end
     end
     local map=game.overworld and game.overworld.map and game.overworld.map.id
     -- The native bridge recruiter grants asynchronously; its own event flag
     -- is set only after the one native Bag.add succeeds.
     if rewardsOn and map=="ROUTE_24" and id=="NUGGET" and qty==1 and not (save.flags and save.flags.EVENT_GOT_NUGGET)
        and cpTopKind(game)~="pc_item_withdraw" then qty=cpViola and 1 or 5 end
     if type(id)=="string" and not fitsPocket(game,save,id,qty,data,originalAdd) then return false end
    end
    return originalAdd(save,id,qty,data,...)
   end
   if type(Bag.pcAdd)=="function" then
    local base=Bag.pcAdd
    Bag.pcAdd=function(save,id,qty,...)
     if game and game.save==save and cpIsUnique(game,id) then
      if (qty or 1)~=1 or cpPCCount(save,id)>0 then return false end
      if count(save,id)>0 and cpTopKind(game)~="pc_item_deposit" then return false end
     end
     return base(save,id,qty,...)
    end
   end
  end
  if dollMigrated[s] then return end
  -- Migration: reconcile only the unique IDs; never remove consumables or fossils.
  for id in pairs(g.data.items or {}) do
   if cpIsUnique(g,id) then
    local held,pc=count(s,id),cpPCCount(s,id)
    if held>1 and Bag.remove then Bag.remove(s,id,held-1,g.data) end
    local excess=math.max(0,pc-(held>0 and 0 or 1))
    if excess>0 and Bag.pcRemove then Bag.pcRemove(s,id,excess,g.data) end
   end
  end
  dollMigrated[s]=true
 end
 local seenBattles=setmetatable({},{__mode="k"})
 local hikerIds={}
 -- Per-edition settings. Runtime changes do not mutate registry prices/items.
 local menuRows={
  {key="custom_rewards",label="CUSTOM ITEMS / GIFTS (RESTART)",default="on"},
  {key="custom_corner_coins",label="HIDDEN GAME CORNER COINS (RESTART)",default="on"},
  {key="custom_prices",label="CUSTOM PRICES (RESTART)",default="on"},
  {key="custom_markets",label="CUSTOM MARTS (RESTART)",default="on"},
  {key="chansey_healer",label="PARTY 4-6 CHANSEY HEAL",default="on"},
  {key="party_repel",label="PARTY 4-6 GHOST REPEL",default="on"},
  {key="party_escape",label="PARTY 4-6 ESCAPE BLOCK",default="on"},
  {key="party_sleep",label="PARTY 4-6 WILD SLEEP",default="on"},
  {key="party_treasure",label="HABITAT TREASURE HUNTERS",default="on"},
  {key="party_aquatic",label="PSYDUCK/GOLDUCK: AQUATIC EXPERT",default="on"},
  {key="party_rare",label="DITTO: ADAPTABILITY",default="on"},
  {key="bag_encounters",label="BAG ENCOUNTER EFFECTS",default="on"},
  {key="auto_repel",label="REPEL AUTO REUSE",default="on"},
  {key="catch_assist",label="POKE DOLL CATCH BOOST",default="on"},
  {key="escape_prevention",label="ROPE ESCAPE BLOCK",default="on"},
  {key="trainer_payout",label="COIN CASE PAYOUT",default="on"},
  {key="ball_factor",label="BALL FACTOR BONUS",default="on"},
  {key="rod_bite",label="ROD BITE BONUS",default="on"},
  {key="flute_wake",label="POKE FLUTE AUTO WAKE",default="on"},

  {key="running_mode",label="RUNNING SHOES MODE",default="auto",choices={{"AUTO","auto"},{"PRESS B","hold"}}},
  {key="running_speed",label="RUNNING SHOES",default="1.5",choices={{"1x","1"},{"1.5x","1.5"},{"2x","2"}}},
  {key="bike_speed",label="BICYCLE SPEED",default="1.5",choices={{"1x","1"},{"1.5x","1.5"},{"2x","2"}}},
  {key="surf_speed",label="SURF SPEED",default="1.5",choices={{"1x","1"},{"1.5x","1.5"},{"2x","2"}}},
  {key="dark_caves",label="DARK CAVES (RESTART)",default="on"},
  {key="wild_dvs",label="BOTTLE CAP WILD DVs",default="on"},
  {key="exp_share",label="EXP.ALL FULL SHARE",default="on"},
  {key="exp_share_boost",label="EXP.ALL LUCKY BOOST x1.5",default="on"}
 }
 local byKey={}
 for _,r in ipairs(menuRows) do r.type="choice";r.choices=r.choices or {{"ON","on"},{"OFF","off"}};byKey[r.key]=r end
 local function validChoice(k,v)
  local r=byKey[k];if not r then return false end
  for _,c in ipairs(r.choices) do if c[2]==v then return true end end;return false
 end
 if mod.options and mod.options.define then pcall(function() mod.options:define(menuRows) end) end
 local function nativeOption(k)
  if mod.options and mod.options.get then local ok,v=pcall(function() return mod.options:get(k) end);if ok and validChoice(k,v) then return v end end
  return byKey[k] and byKey[k].default or "on"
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
  if not validChoice(k,v) then return false end
  if mod.options and type(mod.options.set)=="function" then
   pcall(function() mod.options:set(k,v) end)
  end
  local t=copy(savedOptions());local native=nativeOption(k)
  t[k]=native~=v and {native=native,value=v} or nil
  if mod.save and mod.save.set then local ok=pcall(function() mod.save:set("dexnavItemsSettingsV1",t) end);if not ok then return false end else fallback=t end
  return true
 end
 local function enabled(k) return option(k)~="off" end
 local function escapeBlock(g)
  if enabled("party_escape") then
   local _,mon=support(g,"party_escape")
   if mon then return mon.species end
  end
  if enabled("escape_prevention") and bagSet(g).ESCAPE_ROPE then return "ESCAPE ROPE" end
 end
 local function record(enc,fish)
  local token=enc and {save=game.save,species=enc.species,level=enc.level} or nil
  if fish then lastFishing=token;lastWild=nil else lastWild=token;lastFishing=nil end
 end
 local pocketFallback
 local function getPocketOrder()
  if mod.save and mod.save.get then
   local ok,value=pcall(function()return mod.save:get("cpPocketOrderV1",{})end)
   if ok and type(value)=="table" then return normalizedPockets(value) end
  end
  return normalizedPockets(pocketFallback)
 end
 local function setPocketOrder(v)
  local order=normalizedPockets(v);pocketFallback=order
  if mod.save and mod.save.set then pcall(function()mod.save:set("cpPocketOrderV1",order)end) end
 end
 local profiles=cpBagProfiles(mod,getPocketOrder,setPocketOrder)
 local bridge={profile=profileName,fieldEscapeMap=fieldEscapeMap,bagProfiles=profiles,getPocketOrder=function()return profiles.getOrder(game)end,setPocketOrder=function(v)return profiles.setOrder(game,v)end,rows=function() return menuRows end,get=option,set=setOption,pockets=true,activeSlots=bagSlots,pocketOf=pocketOf,pocketCounts=pocketCounts,
  bagWeights=function(g,native) return weights(g,native,false,enabled("bag_encounters"),enabled("party_repel"),enabled("party_rare")) end,
  supportLabel=function(g,index)
   local d,_,active=supportAt(g,index)
   if not d then return nil end
   if not active or not enabled(d.kind) then return d.label.." [OFF]" end
   if d.stackable then return d.label..(d.habitat and d.habitat~=treasureHabitat(g) and " [AREA OFF]" or " [ON]") end
   local best,mon=support(g,d.kind)
   local _,this=supportAt(g,index)
   return d.label..(best and mon==this and " [ON]" or " [SUPPRESSED]")
  end,
  record=record,
  rescueFishing=function(g,enc,pool,rng) return rescueFishing(g,enc,pool,enabled,rng) end,
  signature=function(g)
   local parts={option("bag_encounters"),option("party_repel"),option("party_rare")};local bag=bagSet(g)
   parts[#parts+1]="DITTO:"..tostring(enabled("party_rare") and supportCount(g,"party_rare") or 0)
   local repel=enabled("party_repel") and support(g,"party_repel")
   parts[#parts+1]=repel and tostring(repel.rank) or "0"
   local ids={};for id in pairs(bag) do ids[#ids+1]=id end;table.sort(ids)
   for _,id in ipairs(ids) do parts[#parts+1]=id end
   if repel or (enabled("bag_encounters") and (bag.REPEL or bag.SUPER_REPEL or bag.MAX_REPEL)) then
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
  return ok
 end
 local function event(name,fn)
  local ok,err=pcall(function() mod.events:on(name,fn) end)
  if not ok and mod.log then mod.log:warn("Items: event %s unavailable: %s",name,tostring(err)) end
 end -- Reward data is attached to the active dataset, never to the ROM or prior save.
 local rewardPlans=setmetatable({},{__mode="k"})
 local hiddenWrapped=setmetatable({},{__mode="k"})
 local commandsWrapped=setmetatable({},{__mode="k"})
 local activeRewardPlan
 local function refreshRewards(g)
  local p=rewardPlans[g.data]
  if not p then p=cpPlanRewards(g,mod,enabled);rewardPlans[g.data]=p end
  activeRewardPlan=p
  bridge.rewardAudit=function() return {applied=copy(p.applied),skipped=copy(p.skipped)} end
  bridge.rewardPlan=p
  local ow=g.overworld
  if ow and type(ow.tryHiddenObject)=="function" and not hiddenWrapped[ow] then
   local base=ow.tryHiddenObject
   hiddenWrapped[ow]=true
   ow.tryHiddenObject=function(self,x,y,...)
    local s=g.save;local plan=rewardPlans[g.data]
    if s and self.map and plan then
     local key=self.map.id.."_"..x.."_"..y
     local r=plan.hidden[key]
     if r then
      s.hiddenTaken=s.hiddenTaken or {}
      if s.hiddenTaken[key] then return false end
      cpGrant(g,r,s.hiddenTaken,cpIsUnique(g,r.id));return true
     end
     local c=plan.coins[key]
     if c then
      s.hiddenTaken=s.hiddenTaken or {}
      if s.hiddenTaken[key] then return false end
      if count(s,"COIN_CASE")==0 then return false end
      local cap=tonumber(g.data.constants and g.data.constants.coinCap) or 9999
      -- Retain the complete uncollected reward until there is room; no overflow loss.
      if (tonumber(s.coins) or 0)+c.qty>cap then show(g,"MAKE ROOM IN YOUR COIN CASE.");return true end
      s.coins=(tonumber(s.coins) or 0)+c.qty;s.hiddenTaken[key]=true
      show(g,"FOUND "..c.qty.." COINS!");return true
     end
    end
    return base(self,x,y,...)
   end
  end
  local C=safeRequire("src.script.Commands")
  if C and type(C.give_item)=="function" and not commandsWrapped[C] then
   local base=C.give_item
   commandsWrapped[C]=true
   C.give_item=function(ctx,id,qty,got,full,...)
    local cg=ctx and ctx.game;local s=ctx and ctx.save
    if cg and cg==game and s==cg.save then
     local map=ctx.overworld and ctx.overworld.map and ctx.overworld.map.id
     if cpIsUnique(cg,id) and cpOwned(s,id) then
      -- A quest can advance if the item already exists, but never grant a second copy.
      local d=cg.data.items[id];cg.stringBuffer=d and d.name or id
      return
     end
     if enabled("custom_rewards") then
      if map=="OAKS_LAB" and id=="POKE_BALL" and qty==5 then
       if full==false then full=nil end
       local result=base(ctx,id,cpViola and 5 or 10,got,full,...)
       if result==math.huge and s.flags then s.flags.EVENT_GOT_POKEBALLS_FROM_OAK=nil end
       return result
      elseif map=="SILPH_CO_11F" and id=="MASTER_BALL" and qty==1 then
       return base(ctx,id,cpViola and 1 or 6,got,full,...)
      end
     end
    end
    return base(ctx,id,qty,got,full,...)
   end
  end
 end
 wrap("save.new_game",function(next,s,...)
  local result=next(s,...)
  if enabled("custom_rewards") and type(result)=="table" and result.pcItems and result.pcItems.POTION==1 then result.pcItems.POTION=cpViola and 3 or 10 end
  return result
 end)
 local function rewardTalk(g,ow,target)
  if not (g and g.save and ow and ow.map and target and target.def) then return false end
  local s=g.save;local map=ow.map.id;local plan=rewardPlans[g.data]
  local key=target.id or (target.def.index and (map.."_obj_"..target.def.index))
  local r=plan and key and plan.ground[key]
  if r and (target.def.item==r.id or target.def.item==r.old) then
   s.itemsTaken=s.itemsTaken or {}
   local done=cpGrant(g,r,s.itemsTaken,cpIsUnique(g,r.id))
   if done or s.itemsTaken[key] then
    for _,list in ipairs({ow.npcs or {},ow.entities or {}}) do
     for i=#list,1,-1 do if list[i]==target then table.remove(list,i) end end
    end
   end
   return true
  end
  if enabled("custom_rewards") and map=="ROUTE_1" and target.def.text=="TEXT_ROUTE1_YOUNGSTER1" and not (s.flags and s.flags.EVENT_GOT_POTION_SAMPLE) then
   local Bag=safeRequire("src.inventory.Bag")
   local gift=cpViola and "POTION" or "BOTTLE_CAP";local qty=cpViola and 2 or 5
   if g.data.items[gift] and Bag and Bag.add and Bag.add(s,gift,qty,g.data) then
    s.flags=s.flags or {};s.flags.EVENT_GOT_POTION_SAMPLE=true
    show(g,"A SAMPLE FOR YOU!\n"..(cpViola and "POTION x2!" or "BOTTLE CAP x5!"))
   else show(g,"MAKE ROOM IN YOUR BAG.") end
   return true
  end
  return false
 end

 installExpShare(wrap,enabled)
 wrap("movement.speed",function(next,frames,ctx)
  local base=next(frames,ctx)
  local player=ctx and ctx.player
  if not ctx or not player or player.spinning or player.ledgeHop or player.inputLocked or ctx.slope then return base end
  -- Walking speed applies everywhere (indoors, caves, city, route).
  -- The native per-step hook deliberately has no map restriction.
  local k=ctx.surfing and "surf_speed" or ctx.onBike and "bike_speed" or "running_speed"
  if k=="running_speed" and option("running_mode")=="hold" then
   local input=(ctx.game or game) and (ctx.game or game).input
   if not input or type(input.isDown)~="function" or not input:isDown("b") then return base end
  end
  local factor=tonumber(option(k)) or 1
  if ctx.surfing and enabled("party_aquatic") then local n=supportCount(ctx.game or game,"party_aquatic");if n>0 then factor=math.min(2,factor*(1+n*(cpViola and .15 or .25))) end end
  if factor>1 and type(base)=="number" then return math.max(1,math.floor(base/factor+.5)) end
  return base
 end)
 local function patch(id,fields) if mod.content.items:get(id) then mod.content.items:patch(id,fields) end end
 if enabled("custom_prices") then for id,price in pairs(PRICES) do patch(id,{price=price}) end end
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
 patch("POKE_DOLL",{tossable=false})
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
 if enabled("custom_markets") then for _,entry in ipairs(replacements) do registry:override(entry.map,entry.record) end end
 -- Native seller tests keyItem rather than the portable tossable flag.
 -- Set it on the live, merged dataset without changing TM machine identity.
 local function init(g)
  if not g or not g.data or not g.data.items then return end
  game=g;profiles.attach(g)
  g.cpEditionBridgeV1=g.cpEditionBridgeV1 or {};g.cpEditionBridgeV1.items=bridge
  g.data.constants=g.data.constants or {};g.data.constants.bagSize=100
  rewardsOn=enabled("custom_rewards")
  uniqueDoll(g)
  installPocketMenu(g,enabled);installShopUX()
  refreshRewards(g)
  local map=g.data.items.TOWN_MAP
  if map then
   map.keyItem=true;map.tossable=false;map.price=0
   local save=g.save;local f=save and save.flags or {}
   if save and (f.EVENT_GOT_TOWN_MAP or f.CLASSIC_PLUS_TOWN_MAP_RECEIVED) and count(save,"TOWN_MAP")==0
       and (tonumber(save.pcItems and save.pcItems.TOWN_MAP) or 0)==0 then
    local Bag=safeRequire("src.inventory.Bag");if Bag and Bag.add then Bag.add(save,"TOWN_MAP",1,g.data) end
   end
  end
  if installed[g.data] then return end
  installed[g.data]=true
  local defs=g.data.items
  -- Native darkness is data-driven. Extend only cave/mountain interiors.
  local field=g.data.field
  if enabled("dark_caves") and type(field)=="table" and type(g.data.maps)=="table" then
   local dark=field.darkMaps or {};local list,seen={},{}
   for _,id in ipairs(dark.maps or {}) do if not seen[id] then list[#list+1]=id;seen[id]=true end end
   local extra={}
   for id,def in pairs(g.data.maps) do if not seen[id] and caveMap(id,def) then extra[#extra+1]=id end end
   table.sort(extra);for _,id in ipairs(extra) do list[#list+1]=id;seen[id]=true end
   local merged=copy(dark);merged.maps=list;field.darkMaps=merged
   local ow=g.overworld
   if ow and ow.map and seen[ow.map.id] and g.save and type(ow.setDark)=="function"
      and not ow.transitioning then
    local want=not g.save.flashLit
    if ow.dark~=want then pcall(ow.setDark,ow,want) end
   end
  end
  for id,d in pairs(defs) do
   if id=="ESCAPE_ROPE" or id:match("^TM_") or (d.machine and d.machine.kind=="TM") then
    d.keyItem=true;d.tossable=false;d.price=0
   end
  end
  -- Native Bag, Mart and PC consult this live field; never submit it to registry.
  for id,d in pairs(defs) do
   if cpIsUnique(g,id) then d.keyItem=true;d.tossable=false end
  end
  local doll=defs.POKE_DOLL
  if doll then doll.keyItem=true;doll.tossable=false;doll.price=0 end
  -- Wild escape move effect, leaving the player's and all trainer moves alone.
  local record=g.data.move_effects and g.data.move_effects.SWITCH_AND_TELEPORT_EFFECT
  if record and type(record.perform)=="function" then
   local original=record.perform
   record.perform=function(ctx)
    local b=ctx.battle
    local source=b and b.kind=="wild" and not b.demo and ctx.user and not ctx.user.isPlayer and escapeBlock(b.game or game)
    if source then
     if b.cancelMoveAnim then b:cancelMoveAnim() end
     ctx.say(source.." prevented escape!")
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
 -- Rocket reset is coordinated with pending treasure notification below.
 local partyHealUsed=setmetatable({},{__mode="k"})
 local treasureUsed=setmetatable({},{__mode="k"})
 local aquaticBattles=setmetatable({},{__mode="k"})
 local treasureContexts=setmetatable({},{__mode="k"})
 local pendingTreasure
 -- Only low-value repeatable consumables, using native Bag capacity.
 -- Roll once per completed battle; visual feedback waits for an idle field state.
 local function treasure(g,b,ev)
  if treasureUsed[b] or b.demo or b.safari then return end
  if not ((b.kind=="trainer" and ev.result=="win") or (b.kind=="wild" and (ev.result=="win" or ev.result=="catch" or ev.result=="caught"))) then return end
  local record=treasureContexts[b]
  if not record or record.save~=g.save then return end
  local habitat=record.habitat
  local aquatic=b.kind=="wild" and aquaticBattles[b]==g.save
  if aquatic then habitat="aquatic" end
  local countTreasure,treasureMons=0,{}
  if habitat=="aquatic" then
   if aquatic and enabled("party_aquatic") then countTreasure,treasureMons=supportCount(g,"party_aquatic") end
  elseif habitat and enabled("party_treasure") then countTreasure,treasureMons=supportCount(g,"party_treasure",habitat) end
  if countTreasure==0 then return end
  treasureUsed[b]=true
  local rng=(love and love.math and love.math.random) or math.random
  -- One additive chance per qualifying, conscious support slot. Preserve
  -- the original cap of a single low-value, repeatable item per battle.
  local roll=rng(1,100);local rate=cpViola and 10 or 25
  if roll>math.min(100,rate*countTreasure) then return end
  local mon=treasureMons[math.ceil(roll/rate)]
  local pool={}
  local source=mon.species
  local candidates=habitat=="aquatic" and {"FRESH_WATER","POTION","ANTIDOTE","GREAT_BALL","SUPER_POTION"} or {"POTION","POKE_BALL","ANTIDOTE","AWAKENING","PARLYZ_HEAL","BURN_HEAL","ICE_HEAL"}
  for _,id in ipairs(candidates) do
   if g.data.items[id] and not cpIsUnique(g,id) then pool[#pool+1]=id end
  end
  if #pool==0 then return end
  local id=pool[rng(1,#pool)]
  local Bag=safeRequire("src.inventory.Bag")
  if not Bag or type(Bag.add)~="function" then return end
  local before=count(g.save,id)
  if not fitsPocket(g,g.save,id,1,g.data,Bag.add) then return end
  local ok,added=pcall(Bag.add,g.save,id,1,g.data)
  if ok and added and count(g.save,id)==before+1 then pendingTreasure={save=g.save,id=id,source=source} end
 end
 event("save.loaded",function(...) pendingTreasure=nil;Rocket.reset(...) end)
 event("save.created",function(...) pendingTreasure=nil;Rocket.reset(...) end)
 local function treasureNotice(g)
  local r=pendingTreasure
  if not r then return end
  if r.save~=g.save then pendingTreasure=nil;return end
  local ow=g.overworld
  if not ow or ow.transitioning or not g.stack or g.stack:top()~=ow
     or (ow.player and (ow.player.moving or ow.player.inputLocked))
     or (ow.runner and ow.runner.isRunning and ow.runner:isRunning())
     or #(ow.scriptMoves or {})>0 then return end
  pendingTreasure=nil
  local d=g.data.items[r.id]
  show(g,r.source..(cpLocale(g) and " ACHOU " or " FOUND ")..tostring(d and d.name or r.id).."!")
 end
 local function healParty(g)
  local party=g.save.party or {}
  local Pokemon=safeRequire("src.pokemon.Pokemon")
  for _,mon in ipairs(party) do
   if mon.stats and tonumber(mon.stats.hp) then
    if cpViola then
     if (tonumber(mon.hp) or 0)>0 then mon.hp=math.min(mon.stats.hp,mon.hp+math.max(1,math.floor(mon.stats.hp/4)));mon.status=nil;mon.sleepTurns=nil;mon.toxicCounter=nil end
    elseif Pokemon and Pokemon.heal then Pokemon.heal(mon) else
     mon.hp=mon.stats.hp;mon.status=nil
     for _,mv in ipairs(mon.moves or {}) do
      local d=g.data.moves and g.data.moves[mv.id]
      if d and tonumber(d.pp) then mv.pp=d.pp+(tonumber(mv.ppUps) or 0)*math.min(7,math.floor(d.pp/5)) end
     end
    end
    mon.sleepTurns=nil;mon.toxicCounter=nil
   end
  end
 end
 event("battle.ended",function(ev)
  Rocket.champion(ev)
  local b=ev and ev.battle;local g=b and (b.game or game)
  if b and g then profiles.battleEnd(g,b) end
  if b and g and g.save then treasure(g,b,ev) end
  if not enabled("chansey_healer") or not b or not g or not g.save or b.demo or b.kind~="trainer" or b.safari
     or partyHealUsed[b] or ev.result~="win" then return end
  if support(g,"chansey_healer") then partyHealUsed[b]=true;healParty(g) end
 end)
 event("game.ready",function(ev) if ev and ev.game then init(ev.game) end end)
 event("save.loaded",profiles.reset);event("save.created",profiles.reset)
 -- Coin Case: only virtual Game Corner rewards, not coin purchases,
 -- trades, scripted gifts or ordinary world coin pickups. The native
 -- result resolves first; retain its symbol, flash and chance logic.
 local slotWrapped=setmetatable({},{__mode="k"})
 event("screen.pushed",function(ev)
  Rocket.hall(ev)
  local state=ev and ev.state
  local g=state and state.game or game
  if g and state then attachVisibleBag(g,state,enabled,false) end
  if not state or state.screenId~="SlotMachine" or slotWrapped[state] or type(state.resolveWin)~="function" then return end
  local original,baseUpdate=state.resolveWin,state.update
  slotWrapped[state]=true
  local boostedSave,boostedFactor
  state.resolveWin=function(self,win,...)
   boostedSave,boostedFactor=nil,nil
   local result=original(self,win,...)
   local g=self.game;local remaining=tonumber(self.payoutRemaining)
   local factor=g and g.save and currencyFactor(g,enabled) or 1
   if factor>1 and self.stage=="flash" and remaining and remaining>0 then
    local total=math.floor(remaining)*factor
    self.payoutRemaining=total;self.payoutDisplay=total;boostedSave=g.save;boostedFactor=factor
    self.message="PAYOUT x"..factor.."!\n"..total.." COINS."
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
     local extra=math.min(boostedFactor-1,self.payoutRemaining)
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
  -- Native BagMenu consumes the doll synchronously before its escape animation.
  -- Scope the exception to this use, save and ID; restore even on errors.
  if id=="POKE_DOLL" and battle and battle.kind=="wild" and not battle.demo and count(g.save,id)>0 then
   local Bag=safeRequire("src.inventory.Bag")
   if Bag and type(Bag.remove)=="function" then
    local original=Bag.remove
    Bag.remove=function(save,item,...)
     if save==g.save and item=="POKE_DOLL" then return end
     return original(save,item,...)
    end
    local results=table.pack(pcall(next,g,battle,id,target,list,...))
    Bag.remove=original
    if not results[1] then error(results[2],0) end
    return table.unpack(results,2,results.n)
   end
  end
  if id=="ESCAPE_ROPE" and not battle and count(g.save,id)>0 then
   local ow=g.overworld;local map=ow and ow.map
   if map and fieldEscapeMap(g,map,"DIG") and ow.beginTeleportOut and list and list.close then
    list:close();if list.closeStartMenu then list.closeStartMenu() end
    ow:beginTeleportOut();profiles.used(g,id);return
   end
  end
  local before=count(g.save,id);local oldSave=g.save
  local result=table.pack(next(g,battle,id,target,list,...))
  if g.save==oldSave and count(g.save,id)<before then profiles.used(g,id) end
  return table.unpack(result,1,result.n)
 end)
 -- Both Dig and Rope can leave any supported interior. Teleport
 -- retains the earlier additional dungeon-only policy and vanilla outdoors.
 wrap("ui.party.submenu",function(next,g,rows,mon,ctx)
  local out=next(g,rows,mon,ctx)
  local ow=ctx and ctx.overworld;local map=ow and ow.map
  if not map or ctx.battle or not ow.beginTeleportOut or type(out)~="table" then return out end
  local new,changed={},false
  for _,r in ipairs(out) do
   if r.action=="escape" and (r.move=="DIG" or r.move=="TELEPORT") and fieldEscapeMap(g,map,r.move) then
    local move=r.move
    local v=copy(r);v.action=nil;v.onSelect=function(_,actual)
     actual=actual or g
     local current=actual.overworld
     if not current or not current.beginTeleportOut or not fieldEscapeMap(actual,current.map,move) then return end
     actual.stack:pop();current:beginTeleportOut()
    end;new[#new+1]=v;changed=true
   else new[#new+1]=r end
  end
  return changed and new or out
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
  local enc=rollWeighted(game,nativeRows(game,raw,false),original,ctx and ctx.rng,PARTY_AFFINITY,enabled("bag_encounters"),enabled("party_repel"),enabled("party_rare"))
  record(enc,false);return enc
 end)
 wrap("encounter.fishing",function(next,rod,map,pool)
  local original=next(rod,map,pool)
  if not game or not game.save or exploration(game) then return original end
  original=rescueFishing(game,original,pool,enabled,(love and love.math and love.math.random) or math.random)
  if not original then record(nil,true);return nil end
  local raw=type(pool)=="table" and #pool>0 and pool or (rod=="OLD_ROD" and original and {original} or {})
  local enc=rollWeighted(game,nativeRows(game,raw,true),original,love and love.math and love.math.random,PARTY_AFFINITY,enabled("bag_encounters"),enabled("party_repel"),enabled("party_rare"))
  record(enc,true);return enc
 end)
 wrap("catch.rate",function(next,ball,mon,def,ctx)
  if game and ctx and ctx.battle and (ctx.battle.kind=="wild" or ctx.battle.safari) and not ctx.battle.demo then
   local b=ctx.battle
   local c=copy(ctx);local rate=c.rateOverride or (b.safari and tonumber(b.safariCatchRate)) or (def and def.catchRate)
   local m=catchMultiplier(game,enabled)
   local ballId=type(ball)=="table" and (ball.id or ball.name) or ball
   ballId=type(ballId)=="string" and ballId:upper():gsub("[^A-Z]","") or ""
   local target=type(mon)=="table" and (mon.mon or mon) or nil
   if (not target or target.hp==nil) and b.enemy then target=b.enemy.mon end
   local hp=target and tonumber(target.hp)
   local max=target and tonumber(target.maxHP or target.maxHp or (target.stats and target.stats.hp))
   if ballId=="SAFARIBALL" and hp and max and max>0 and hp>=max then m=m*(cpViola and 1.75 or 3) end
   if m>1 and type(rate)=="number" then c.rateOverride=math.min(255,math.floor(rate*m+1e-9));return next(ball,mon,def,c) end
  end
  return next(ball,mon,def,ctx)
 end)
 event("battle.started",function(ev)
  if not game or not game.save then return end
  local b=game.stack and game.stack:top()
  if not (b and b.enemy and b.kind) then b=ev and ev.battle end
  if not b or seenBattles[b] then return end
  seenBattles[b]=true;profiles.battleStart(game,b)
  treasureContexts[b]={save=game.save,habitat=treasureHabitat(game)}
  if (b.kind=="wild" or b.kind=="trainer") and not b.demo then
   local function protect(method)
    local original=b[method]
    if type(original)~="function" then return end
    b[method]=function(self,user,...)
     if user and user.isPlayer and user.mon and user.mon.status=="SLP"
        and enabled("flute_wake") and bagSet(self.game or game).POKE_FLUTE then
      user.mon.status=nil;user.mon.sleepTurns=nil;user.sleepTurns=nil
      if self.sayNext then self:sayNext("POKE FLUTE woke up "..(user.name or user.mon.nickname or user.mon.species or "your POKEMON").."!") end
     end
     return original(self,user,...)
    end
   end
   protect("statusInterrupt");protect("preRechargeChecks")
  end
  local bag=bagSet(game)
  if b.kind=="trainer" and b.trainer then
   local base=tonumber(b.trainer.baseMoney);local multiplier=currencyFactor(game,enabled)
   if base and multiplier>1 then b.trainer=setmetatable({baseMoney=base*multiplier},{__index=b.trainer}) end
  elseif b.kind=="wild" and not b.demo and b.enemy and b.enemy.mon then
   -- Random encounters only; native static battles are identified by a
   -- checkpoint origin when this engine provides it. Avoid fixed gifts.
   local origin=b.checkpointOrigin
   local function matches(token)
    return token and token.save==game.save and token.species==b.enemy.mon.species and token.level==b.enemy.mon.level
   end
   local wild=(origin and origin.kind=="wild_encounter") or b.safari or matches(lastWild) or matches(lastFishing)
   local player=game.overworld and game.overworld.player
   if not b.safari and (matches(lastFishing) or (origin and (origin.kind=="fishing" or origin.kind=="fish_encounter"))
       or (wild and player and player.surfing==true)) then aquaticBattles[b]=game.save end
   if enabled("wild_dvs") and (bag.GOLD_BOTTLE_CAP or bag.BOTTLE_CAP) and wild then
    local m=b.enemy.mon;local d={}
    local chanceRng=b.rng or (love and love.math and love.math.random) or math.random
    if cpViola and chanceRng(1,100)>(bag.GOLD_BOTTLE_CAP and 25 or 20) then d=nil
    elseif bag.GOLD_BOTTLE_CAP then for _,k in ipairs(DV_KEYS) do d[k]=15 end
    else
     local rng=b.rng or (love and love.math and love.math.random) or math.random
     for _,k in ipairs(DV_KEYS) do d[k]=rng(8,15) end
     d[DV_KEYS[rng(1,4)]]=15
    end
    if d and reDV(game.data,m,d) then b.enemy.curStats=m.stats end
   end
   -- Apply exactly once on a normal wild battle's start. Preserve
   -- any already-existing major status, demos and Safari's special rules.
   if enabled("party_sleep") and not b.safari and support(game,"party_sleep") then
    local target=b.enemy.mon
    if not target.status and (tonumber(target.hp) or 0)>0 then
     local turns=cpViola and 2 or 3
     target.status="SLP";target.sleepTurns=turns;b.enemy.sleepTurns=turns
    end
   end
   if b.safari and type(b.safariEnemyTurn)=="function" then
    local vanilla=b.safariEnemyTurn
    b.safariEnemyTurn=function(self)
     if not escapeBlock(self.game or game) then return vanilla(self) end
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
  local cand={{1,3},{1,4},{2,4},{8,4},{7,4},{2,2},{4,4},{5,4}}
  for _,p in ipairs(cand) do
   if not used[p[1]..":"..p[2]] and not (ow.player and ow.player.cellX==p[1] and ow.player.cellY==p[2])
    and not (ow.npcAtCell and ow:npcAtCell(p[1],p[2]))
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
  if rewardTalk(game,ow,target) then return end
  if map and map.id==Rocket.map and target and game and game.save and
    ((target.def and target.def.text==Rocket.text) or (Rocket.spawnMap==map and Rocket.spawnId and target.id==Rocket.spawnId)) then
   Rocket.talk(game,ow);return
  end
  if map and map.id=="NAME_RATERS_HOUSE" and target and target.def and target.def.text=="TEXT_NAMERATERSHOUSE_NAME_RATER" and game and game.save then
   local List=safeRequire("src.ui.ListMenu");local Bag=safeRequire("src.inventory.Bag")
   if not List or not List.new or not Bag or not Bag.add or not Bag.remove then return next(ow,target) end
   local offers={{from="LINK_CORD",qty=2,to="BOTTLE_CAP",label="2 LINK CORD > CAP"},{from="BOTTLE_CAP",qty=20,to="GOLD_BOTTLE_CAP",label="20 CAPS > GOLD CAP"}}
   local rows={}
   for _,r in ipairs(offers) do if game.data.items[r.from] and game.data.items[r.to] then rows[#rows+1]={label=r.label,value=r} end end
   rows[#rows+1]={label="CANCEL",cancel=true}
   local save=game.save
   game.stack:push(List.new(game,"RARE TRADE",rows,{onChoose=function(row,list)
    if not row or row.cancel then list:close();return end
    local r=row.value
    if game.save~=save or count(save,r.from)<r.qty then show(game,"Not enough items in your BAG.");return end
    local scratch={inventory=copy(save.inventory),bagOrder=copy(save.bagOrder),bagStacks={}}
    for id,stacks in pairs(save.bagStacks or {}) do if type(stacks)=="table" then scratch.bagStacks[id]=copy(stacks) end end
    local before=count(scratch,r.from)
    local ok=pcall(Bag.remove,scratch,r.from,r.qty,game.data)
    if not ok or count(scratch,r.from)~=before-r.qty then show(game,"Trade failed. No items lost.");return end
    if not fitsPocket(game,scratch,r.to,1,game.data,Bag.add) or not Bag.add(scratch,r.to,1,game.data) then show(game,"Make room in your BAG.");return end
    save.inventory,save.bagOrder,save.bagStacks=scratch.inventory,scratch.bagOrder,scratch.bagStacks
    show(game,"Trade complete!")
   end}))
   return
  end
  -- Mother gift: keep original dialogue for all other cases.
  if map and (map.id=="REDS_HOUSE_1F" or map.id=="RedsHouse1F") and target and target.def
     and target.def.text=="TEXT_REDSHOUSE1F_MOM" and game and game.save then
   local save=game.save;local f=save.flags or {}
   local dex=f.EVENT_GOT_POKEDEX or f.CLASSIC_PLUS_POKEDEX_RECEIVED or count(save,"POKEDEX")>0
   local townMap=f.EVENT_GOT_TOWN_MAP or f.CLASSIC_PLUS_TOWN_MAP_RECEIVED or count(save,"TOWN_MAP")>0
   local given=mod.world:getFlag("mod:cp_items_doll_gift")
   if dex and townMap and not given and game.data.items.POKE_DOLL then
    if count(save,"POKE_DOLL")>0 or (save.pcItems and (tonumber(save.pcItems.POKE_DOLL) or 0)>0) then
     mod.world:setFlag("mod:cp_items_doll_gift",true)
    else
     local Bag=safeRequire("src.inventory.Bag")
     if Bag and Bag.add and Bag.add(save,"POKE_DOLL",1,game.data) then
      mod.world:setFlag("mod:cp_items_doll_gift",true)
      show(game,"Before you go, take this POKE DOLL! It will help you catch POKEMON.")
     else show(game,"Make room in your BAG for a little gift.") end
     return
    end
   end
  end
  if map and hikerIds[map.id] and target and target.id==hikerIds[map.id] and game and game.save then
   local save=game.save;local already=mod.world:getFlag("mod:cp_items_rope_gift")
   if already or count(save,"ESCAPE_ROPE")>0 or (tonumber(save.pcItems and save.pcItems.ESCAPE_ROPE) or 0)>0 then
    mod.world:setFlag("mod:cp_items_rope_gift",true)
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
  init(g);profiles.tick(g)
  Rocket.refresh(g)
  local top=g and g.stack and g.stack.top and g.stack:top()
  if top then attachVisibleBag(g,top,enabled,false) end
  if top and top.startCloses and top.items and g.input and g.input.wasPressed and g.input:wasPressed("select") then
   local row=top.items[top.index]
   if row and type(row.onSelect)=="function" and (cpNorm(row.label)=="ITEM" or cpNorm(row.label)=="BAG") then
    g.cpOpenPassives=true;row.onSelect()
    local list=g.stack:top()
    if list~=top then attachVisibleBag(g,list,enabled,true);g.cpOpenPassives=nil;return end
    g.cpOpenPassives=nil
   end
  end
  if g and g.overworld and g.stack and g.stack:top()==g.overworld then
   treasureNotice(g)
   if g.stack:top()==g.overworld then autoRepel(g) end
   hiker(g)
   rocketSpawn(g)
  end
  return next(g,dt)
 end)
end
