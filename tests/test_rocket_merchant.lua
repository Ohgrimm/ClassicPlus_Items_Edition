-- Original synthetic fixture using the real Items entry point.
local n=0
local function ck(v,msg)n=n+1;assert(v,msg or tostring(n))end
local function eq(a,b,msg)ck(a==b,(msg or "").." expected "..tostring(b).." got "..tostring(a))end
local ledgerKey="rocketMasterBallLedgerV1"
local function fixture(version,storage,initialBattle)
 local save={version=version,inventory={},money=900000,flags={},hallOfFame={},bagOrder={}}
 local hooks,events,world,logs={},{},{},{}
 local peerEnabled=initialBattle~=nil
 local wins=initialBattle or 0
 local full,failWrite=false,false
 local spawned,collisions,nativeTalk=0,0,0
 local stack={}
 function stack:top()return self[#self]end
 function stack:push(s)self[#self+1]=s end
 function stack:pop()return table.remove(self)end
 local map={id="SILPH_CO_1F",widthCells=12,heightCells=10,
  def={objects={{x=2,y=3,index=1}},warps={{x=4,y=8}},signs={{x=6,y=2}}}}
 function map:isWalkableCell(x,y)return x>=1 and x<=10 and y>=1 and y<=8 end
 local ow={map=map,player={cellX=5,cellY=7},runner={isRunning=function()return false end}}
 function ow:npcAtCell(x,y)for _,o in ipairs(map.def.objects)do if o.x==x and o.y==y then return o end end end
 local game={save=save,stack=stack,overworld=ow,data={items={MASTER_BALL={price=100000}},sprites={SPRITE_ROCKET=true}}}
 stack:push(ow)
 local function registry()
  return {get=function()end,each=function()return function()end end,patch=function()end,register=function()end,override=function()end}
 end
 function world:spawnNpc(id,d)
  eq(id,"SILPH_CO_1F");eq(d.sprite,"SPRITE_ROCKET");eq(d.passable,false);eq(d.text,"CP_ITEMS_ROCKET_VENDOR")
  ck(map:isWalkableCell(d.x,d.y));ck(not ow:npcAtCell(d.x,d.y));ck(math.abs(d.x-4)>1 or math.abs(d.y-8)>1)
  ck(d.x~=ow.player.cellX or d.y~=ow.player.cellY)
  spawned=spawned+1;d.index=2;d.runtime=true;map.def.objects[#map.def.objects+1]=d
  return "SILPH_CO_1F_obj_2"
 end
 function world:npc(mid,id)return {setPassable=function(_,v)eq(v,false);collisions=collisions+1 end}end
 package.loaded["src.inventory.Bag"]={add=function(s,id,qty)
  if full then return false end
  s.inventory[id]=(s.inventory[id] or 0)+qty
  if s.inventory[id]==qty then s.bagOrder[#s.bagOrder+1]=id end
  return true
 end}
 package.loaded["src.render.TextBox"]={new=function(g,msg,cb,opts)return {msg=msg,opts=opts}end}
 local mod={world=world,content={items=registry(),item_effects=registry(),text_pointers=registry()},
  hooks={wrap=function(_,k,fn)hooks[k]=fn end},
  events={on=function(_,k,fn)events[k]=fn end},
  save={get=function(_,k,d)if storage[k]==nil then return d end;return storage[k]end,
   set=function(_,k,v)if failWrite and k==ledgerKey then return false end;storage[k]=v end},
  find=function(id)if peerEnabled and id=="classic_plus_battle" then return {exports={leagueWins=function()return wins end}}end end,
  log={warn=function(_,msg)logs[#logs+1]=msg end}}
 assert(loadfile("main.lua"))()(mod)
 events["game.ready"]({game=game})
 local function step()hooks["input.step"](function()end,game,0)end
 local function talk()
  hooks["world.talk"](function()nativeTalk=nativeTalk+1 end,ow,{id="SILPH_CO_1F_obj_2",def=map.def.objects[#map.def.objects]})
  return stack:pop()
 end
 local function finish(result,champion,hall,latePeer)
  ow.map.id=champion and "CHAMPIONS_ROOM" or "ROUTE_22"
  events["battle.ended"]({result=result,battle={game=game,kind="trainer",oppClass="OPP_RIVAL3",musicKind=champion and "final" or "trainer"}})
  if hall then
   save.hallOfFame[#save.hallOfFame+1]={index=#save.hallOfFame+1}
   save.flags.EVENT_BEAT_CHAMPION_RIVAL=true
   if peerEnabled and not latePeer and result=="win" and champion then wins=wins+1 end
   events["screen.pushed"]({state={screenId="HallOfFame",game=game}})
   if peerEnabled and latePeer and result=="win" and champion then wins=wins+1 end
   events["screen.pushed"]({state={screenId="HallOfFame",game=game}}) -- duplicate never increments
  end
  ow.map.id="SILPH_CO_1F";step()
 end
 local function untilSpawn()for _=1,65 do step()end end
 local function purchase(yes,repeatCb)
  local b=talk();ck(b and b.opts and b.opts.choice,b and b.msg or "missing dialogue")
  b.opts.choice(yes);if repeatCb then b.opts.choice(yes)end
  return stack:pop()
 end
 return {save=save,game=game,ow=ow,storage=storage,events=events,step=step,talk=talk,finish=finish,buy=purchase,
  untilSpawn=untilSpawn,spawned=function()return spawned end,collisions=function()return collisions end,
  full=function(v)full=v end,writeFails=function(v)failWrite=v end,
  setPeer=function(v)peerEnabled=v end,setWins=function(v)wins=v end,
  nativeTalk=function()return nativeTalk end}
end
for _,version in ipairs({"red","blue","yellow"})do
 local state={}
 local f=fixture(version,state,0)
 f.step();eq(f.spawned(),0);eq(state[ledgerKey],nil)
 f.finish("lose",true,false);eq(f.spawned(),0)
 f.finish("win",false,false);eq(f.spawned(),0)
 f.finish("win",true,true,true);eq(state[ledgerKey].battle,1);eq(state[ledgerKey].standalone,0)
 f.untilSpawn();eq(f.spawned(),1);ck(f.collisions()>0)
 f.untilSpawn();eq(f.spawned(),1)
 f.finish("win",true,true,false);eq(state[ledgerKey].battle,2)
 f.buy(false);eq(f.save.money,900000);eq(state[ledgerKey].spent,0)
 f.full(true);local b=f.buy(true);ck(b.msg:find("ROOM"));eq(f.save.money,900000);eq(state[ledgerKey].spent,0)
 f.full(false);f.writeFails(true);b=f.buy(true);ck(b.msg:find("UNAVAILABLE"));eq(f.save.money,900000);eq(f.save.inventory.MASTER_BALL,nil);eq(state[ledgerKey].spent,0)
 f.writeFails(false);f.buy(true,true);eq(f.save.money,800000);eq(f.save.inventory.MASTER_BALL,1);eq(state[ledgerKey].spent,1)
 f.save.money=99999;b=f.talk();ck(b.msg:find("NOT ENOUGH"));eq(state[ledgerKey].spent,1)
 f.save.money=100000;f.buy(true);eq(f.save.money,0);eq(f.save.inventory.MASTER_BALL,2);eq(state[ledgerKey].spent,2)
 b=f.talk();ck(b.msg:find("WIN THE LEAGUE"));eq(f.save.inventory.MASTER_BALL,2)
 -- Existing ledger survives mod reload; no replay of Hall records.
 local reload=fixture(version,state,2);reload.save.flags.EVENT_BEAT_CHAMPION_RIVAL=true
 reload.untilSpawn();eq(reload.spawned(),1);b=reload.talk();ck(b.msg:find("WIN THE LEAGUE"))
 -- With Battle unavailable, independently confirm a new native League win.
 reload.setPeer(false);reload.finish("win",true,true);eq(state[ledgerKey].standalone,1);eq(state[ledgerKey].battle,2)
 reload.buy(true);eq(state[ledgerKey].spent,3)
 reload.setPeer(true);reload.setWins(3);reload.finish("win",true,true,true)
 eq(state[ledgerKey].battle,4);eq(state[ledgerKey].standalone,1)
 reload.buy(true);eq(state[ledgerKey].spent,4)
 -- Genuine standalone from a fresh save, no imported Hall of Fame entries.
 local own={};local x=fixture(version,own,nil)
 x.step();x.finish("win",true,true);x.untilSpawn();eq(own[ledgerKey].standalone,1);eq(x.spawned(),1)
 x.buy(true);eq(own[ledgerKey].spent,1)
 x.finish("win",true,false);eq(own[ledgerKey].standalone,1)
 x.events["save.loaded"]({});x.events["screen.pushed"]({state={screenId="HallOfFame",game=x.game}})
 eq(own[ledgerKey].standalone,1)
 -- A previously recorded Battle win is available immediately after update.
 local old={};local y=fixture(version,old,4);y.untilSpawn();eq(old[ledgerKey].battle,4);eq(y.spawned(),1)
 y.buy(true);eq(old[ledgerKey].spent,1)
end
print("PASS: "..n.." Rocket merchant purchase, ledger, lifecycle and collision assertions")
