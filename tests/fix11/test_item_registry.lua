-- Full entrypoint test, without the actual game: simulate registry and save validation.
local path=arg[1] or "main.lua";local integrated=arg[2]=="complete"
local n=0;local function eq(a,b,msg)n=n+1;assert(a==b,(msg or "").." check "..n.." "..tostring(a).." != "..tostring(b))end
love={graphics={},math={random=math.random},filesystem={}}
local function registry(seed)
 local r={rows=seed or {}}
 function r:get(k)return self.rows[k]end
 function r:each()return pairs(self.rows)end
 function r:register(k,v)assert(not self.rows[k],"duplicate "..k);self.rows[k]=v;return true end
 function r:patch(k,v)assert(self.rows[k],"patch missing "..k);for a,b in pairs(v)do self.rows[k][a]=b end end
 function r:override(k,v)self.rows[k]=v end
 return r
end
local ids={"LINK_CORD","BOTTLE_CAP","GOLD_BOTTLE_CAP"}
for _,game in ipairs({"red","blue","yellow"})do
 for _,mode in ipairs(integrated and {"default","ohgrimm","viola","original","off","off-string"} or {"default","ohgrimm","viola","original"})do
  local options={}
  if integrated then options.complete_exploration=true;options.complete_battle=true;options.complete_items=mode=="off" and false or mode=="off-string" and "off" or true
   if mode=="off" then options.complete_items=false end
  end
  local key=integrated and "items_edition_profile" or "edition_profile"
  if mode=="ohgrimm" or mode=="viola" or mode=="original" then options[key]=mode end
  local items=registry({MOON_STONE={id="MOON_STONE",price=1000},FIRE_STONE={},WATER_STONE={},THUNDER_STONE={},LEAF_STONE={},POKE_BALL={},REPEL={},POTION={}})
  local effects=registry()
  local shop=registry({CeladonMart4F={TEXT_CELADONMART4F_CLERK={mart={"MOON_STONE","FIRE_STONE"}}}})
  local mod={options={define=function()end,get=function(_,k)return options[k]end,set=function(_,k,v)options[k]=v end},save={get=function(_,k,d)return d end,set=function()return true end},exports={},content={items=items,item_effects=effects,text_pointers=shop,map_scripts=registry(),sprites=registry()},events={on=function()end},hooks={wrap=function()end},log={warn=function()end,info=function()end},supports=function()return true end,ui={},world={}}
  local save={version=game,inventory={LINK_CORD=3,BOTTLE_CAP=2,GOLD_BOTTLE_CAP=1},pcItems={LINK_CORD=4,BOTTLE_CAP=5,GOLD_BOTTLE_CAP=6}}
  assert(loadfile(path))()(mod)
  local enabled=mode~="original" and mode~="off" and mode~="off-string"
  if integrated then eq(mod.exports.status().enabled.items,mode~="off" and mode~="off-string")end
  -- Simulated native validator removes only IDs absent from the early merged registry.
  for _,box in ipairs({save.inventory,save.pcItems})do for id in pairs(box)do if not items:get(id) then box[id]=nil end end end
  for i,id in ipairs(ids)do
   local d=items:get(id);eq(d~=nil,true,mode..":"..id);eq(d.id,id);eq(save.inventory[id],4-i);eq(save.pcItems[id],3+i)
   eq(effects:get(d.effect)~=nil,true);eq(d.needsTarget,enabled);eq(d.tossable,enabled)
  end
  local link=items:get("LINK_CORD")
  eq(link.price,enabled and (mode=="viola" and 3500 or 2500) or 0)
  local stock=shop:get("CeladonMart4F").TEXT_CELADONMART4F_CLERK.mart
  local seen={};for _,id in ipairs(stock)do eq(not seen[id],true);seen[id]=true end
  eq(#stock<=10,true)
  if enabled then
   eq(seen.LINK_CORD,true)
   if mode~="viola" then eq(seen.MOON_STONE,true)end
   local evolve=effects:get(link.effect).use
   for _,row in ipairs({{"KADABRA","ALAKAZAM"},{"MACHOKE","MACHAMP"},{"GRAVELER","GOLEM"},{"HAUNTER","GENGAR"}})do
    local ctx={target={species=row[1]},data={pokemon={[row[2]]={}}}}
    local result,_,extra=evolve(ctx);eq(result,"consumed");eq(extra.evolveTo,row[2]);eq(ctx.target.species,row[1])
   end
   local result=evolve({target={species="PIKACHU"},data={pokemon={}}});eq(result,"failed")
  else
   eq(link.effect,"CP_ORIGINAL_RESERVED");eq(effects:get(link.effect).use(),"failed");eq(seen.LINK_CORD,nil)
  end
 end
end
print("PASS pre-save registry, inventory/PC preservation, profiles, Celadon stock and Link Cord use: "..n.." assertions")
