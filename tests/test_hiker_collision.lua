-- Original synthetic fixture; run from Items root using texlua.
local n=0
local function eq(a,b,msg)n=n+1;assert(a==b,(msg or "").." expected "..tostring(b).." got "..tostring(a))end
local function runCase(full,already)
 local hooks,events={},{}
 local flags,spawned,passable,nativeTalk,nativeStep,adds={},0,nil,0,0,0
 local stack={states={}}
 function stack:top()return self.states[#self.states]end
 function stack:push(x) self.states[#self.states+1]=x end
 function stack:pop()return table.remove(self.states)end
 local function registry()
  return {get=function()end,each=function()return function()end end,patch=function()end,register=function()end,override=function()end}
 end
 package.loaded["src.inventory.Bag"]={add=function(save,id,count)
  adds=adds+1;if full then return false end
  save.inventory[id]=(save.inventory[id] or 0)+count;return true
 end}
 package.loaded["src.render.TextBox"]={new=function(g,msg) return {msg=msg} end}
 local world={}
 function world:spawnNpc(id,def) spawned=spawned+1;eq(id,"MT_MOON_POKECENTER");eq(def.sprite,"SPRITE_HIKER");eq(def.movement,"STAY");eq(def.x,1);eq(def.y,4);return "HIKER_TEST" end
 function world:npc(map,id) eq(map,"MT_MOON_POKECENTER");eq(id,"HIKER_TEST");return {setPassable=function(_,v)passable=v end} end
 function world:getFlag(k)return flags[k]end
 function world:setFlag(k,v)flags[k]=v end
 local mod={world=world,content={items=registry(),item_effects=registry(),text_pointers=registry()},
  hooks={wrap=function(_,k,fn)hooks[k]=fn end},
  events={on=function(_,k,fn)events[k]=fn end},
  log={warn=function()end}}
 assert(loadfile("main.lua"))()(mod)
 local ow={map={id="MT_MOON_POKECENTER",def={objects={},warps={}},isWalkableCell=function()return true end},player={cellX=0,cellY=0}}
 local save={inventory=already and {ESCAPE_ROPE=1} or {}}
 local game={data={items={ESCAPE_ROPE={price=0}},sprites={SPRITE_HIKER=true}},save=save,stack=stack,overworld=ow}
 stack:push(ow);events["game.ready"]({game=game})
 local function step()hooks["input.step"](function()nativeStep=nativeStep+1 end,game,0)end
 step();eq(spawned,1);eq(passable,false,"Hiker must collide")
 step();eq(spawned,1);eq(nativeStep,2)
 eq(game.data.items.ESCAPE_ROPE.keyItem,true);eq(game.data.items.ESCAPE_ROPE.tossable,false);eq(game.data.items.ESCAPE_ROPE.price,0)
 local function talk(target)hooks["world.talk"](function()nativeTalk=nativeTalk+1 end,ow,{id=target})end
 talk("OTHER");eq(nativeTalk,1)
 talk("HIKER_TEST");eq(nativeTalk,1)
 if already then
  eq(adds,0);eq(save.inventory.ESCAPE_ROPE,1)
 elseif full then
  eq(adds,1);eq(save.inventory.ESCAPE_ROPE,nil);eq(flags["mod:cp_items_rope_gift"],nil)
  stack:pop();full=false;talk("HIKER_TEST");eq(adds,2);eq(save.inventory.ESCAPE_ROPE,1);eq(flags["mod:cp_items_rope_gift"],true)
 else
  eq(adds,1);eq(save.inventory.ESCAPE_ROPE,1);eq(flags["mod:cp_items_rope_gift"],true)
 end
 stack:pop();local prior=adds;talk("HIKER_TEST");eq(adds,prior);eq(save.inventory.ESCAPE_ROPE,1);eq(nativeTalk,1)
end
runCase(false,false);runCase(true,false);runCase(false,true)
print("PASS: "..n.." synthetic Hiker collision/gift assertions")
