local f=assert(io.open(arg[1] or "main.lua"));local src=f:read("*a");f:close()
local function grab(a,b)local i=assert(src:find(a,1,true));local j=assert(src:find(b,i+#a,true));return src:sub(i,j-1)end
local checks=0;local function eq(a,b)checks=checks+1;assert(a==b,"check "..checks..": "..tostring(a).." ~= "..tostring(b))end
local code=grab("local CP_SUPPORT={","local function weights(")
local W=grab("local function weights(","local function ")
-- use full weights function until the next top-level local declaration
local R=grab(" local function treasure(g,b,ev)"," local function healParty(g)")
local fish=grab("local function rescueFishing(","local function catchMultiplier(")
local prefix=[[
local support,supportCount;local treasureUsed,aquaticBattles,treasureContexts={},{},{};local pendingTreasure
local cpViola=false;local roll=25;love={math={random=function(lo,hi)if hi==100 then return roll end;return lo end}}
local flags={};local function enabled(k)return flags[k]~=false end
local function cpIsUnique()return false end
local function safeRequire()return {add=function(save,id,qty)save.inventory[id]=(save.inventory[id] or 0)+qty;return true end}end
local function count(s,id)return s.inventory[id] or 0 end
local function fitsPocket()return true end
local function event()end
local Rocket={reset=function()end}
local function strongest()return 0 end
local ROD_BOOST={}
local function copy(t)local d={};for k,v in pairs(t)do d[k]=v end;return d end
local function bagSet()return {} end
local REPEL_ORDER={}
local function isOwned()return false end
]]
local supportAt,supportCount,support,habitat,try,rescue,weights=assert(load(prefix..fish..code..W..R..[[
return supportAt,supportCount,support,treasureHabitat,function(g,b,ev,r,viola,water,enabledFlag,stale)
 roll=r;cpViola=viola;flags.party_treasure=enabledFlag;flags.party_aquatic=enabledFlag
 if water then aquaticBattles[b]=g.save end
 treasureContexts[b]={save=stale and {} or g.save,habitat=treasureHabitat(g)}
 pendingTreasure=nil;treasure(g,b,ev);return pendingTreasure
end,function(g,pool,r,viola)
 cpViola=viola;flags.party_aquatic=true
 return rescueFishing(g,nil,pool,enabled,function(lo,hi)if hi==100 then return r end;return lo end)
end,function(g,viola)
 cpViola=viola;return weights(g,{RARE=5,COMMON=95},false,false,false,true)
end
]]))()
local g={save={inventory={},party={}},data={items={POTION={name="POTION"},FRESH_WATER={name="FRESH WATER"}}},overworld={map={id="ROUTE_1",def={tileset="OVERWORLD"}},player={}}}
local function mon(id,hp)return {species=id,hp=hp or 1}end
local function set(a,b,c)g.save.party={mon("MEOWTH"),mon("PERSIAN"),mon("DIGLETT"),mon(a),mon(b),mon(c)}end
local function area(id,ts,surf)g.overworld.map.id=id;g.overworld.map.def.tileset=ts;g.overworld.player.surfing=surf end
for _,case in ipairs({
 {"MEOWTH","PERSIAN","ROUTE_1","OVERWORLD","overworld"},
 {"DIGLETT","DUGTRIO","DIGLETTS_CAVE","CAVERN","cave"},
 {"PARAS","PARASECT","VIRIDIAN_FOREST","FOREST","forest"},
 {"RATTATA","RATICATE","SILPH_CO_1F","FACILITY","dungeon"}
})do
 local a,b,id,ts,h=table.unpack(case);set(a,b,b);area(id,ts)
 eq(supportAt(g,4).habitat,h);eq(supportAt(g,5).habitat,h);eq(habitat(g),h)
 eq(supportCount(g,"party_treasure",h),3);eq(supportCount(g,"party_treasure","not-this"),0)
 local _,_,active=supportAt(g,1);eq(not not active,false)
 local r=try(g,{kind="trainer"},{result="win"},75,false,false,true);eq(r.source,b)
 eq(try(g,{kind="trainer"},{result="win"},76,false,false,true),nil)
 r=try(g,{kind="trainer"},{result="win"},30,true,false,true);eq(r.source,b)
 eq(try(g,{kind="trainer"},{result="win"},31,true,false,true),nil)
 g.save.party[6].hp=0;eq(supportCount(g,"party_treasure",h),2)
 eq(try(g,{kind="trainer"},{result="win"},51,false,false,true),nil)
 eq(try(g,{kind="trainer"},{result="win"},1,false,false,false),nil)
end
set("MEOWTH","PERSIAN","RATTATA");area("ROUTE_1","OVERWORLD");eq(supportCount(g,"party_treasure",habitat(g)),2)
area("POKEMON_CENTER","INTERIOR");eq(habitat(g),nil);eq(try(g,{kind="trainer"},{result="win"},1,false,false,true),nil)
area("ROCKET_HIDEOUT_B1F","CEMETERY");eq(habitat(g),"dungeon");eq(supportCount(g,"party_treasure",habitat(g)),1)
area("ROUTE_1","OVERWORLD");eq(try(g,{kind="trainer"},{result="win"},1,false,false,true,true),nil)
local b={kind="wild"};local r=try(g,b,{result="catch"},1,false,false,true);eq(r.source,"MEOWTH");eq(try(g,b,{result="catch"},1,false,false,true),nil)
eq(try(g,{kind="wild",safari=true},{result="win"},1,false,false,true),nil)
eq(try(g,{kind="wild"},{result="flee"},1,false,false,true),nil)
set("PSYDUCK","GOLDUCK","GOLDUCK");eq(supportCount(g,"party_aquatic"),3)
area("ROUTE_1","OVERWORLD",true);eq(habitat(g),"aquatic")
r=try(g,{kind="wild"},{result="win"},75,false,true,true);eq(r.source,"GOLDUCK");eq(r.id,"FRESH_WATER")
eq(try(g,{kind="wild"},{result="win"},76,false,true,true),nil)
eq(try(g,{kind="trainer"},{result="win"},1,false,false,true),nil)
area("ROUTE_1","OVERWORLD");r=try(g,{kind="wild"},{result="catch"},1,false,true,true);eq(r.source,"PSYDUCK")
local pool={{species="FISH",level=5}};eq(rescue(g,pool,75,false).species,"FISH");eq(rescue(g,pool,76,false),nil);eq(rescue(g,pool,45,true).species,"FISH");eq(rescue(g,pool,46,true),nil)
set("DITTO","DITTO","DITTO");eq(supportCount(g,"party_rare"),3);eq(weights(g,false).RARE,20);eq(weights(g,true).RARE,12.5);eq(weights(g,false).COMMON,95)
g.save.party[5].hp=0;eq(weights(g,false).RARE,15)
set("GASTLY","HAUNTER","GENGAR");eq(support(g,"party_repel").rank,3)
set("CHANSEY","ABRA","ALAKAZAM");eq(support(g,"chansey_healer").label,"TRAINER WIN HEAL");eq(support(g,"party_escape").rank,3)
set("DROWZEE","HYPNO","KADABRA");eq(support(g,"party_sleep").rank,2);eq(support(g,"party_escape").rank,2)
print("PASS habitat support families, stackable treasure, fishing, rare weights, and legacy support: "..checks.." assertions")
