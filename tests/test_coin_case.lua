-- Synthetic instance of the native screen contract. No game code/assets.
local n=0
local function ck(v)n=n+1;assert(v,tostring(n))end
local function eq(a,b)ck(a==b)end
local events,options={},{}
local stub={events={on=function(_,k,v)events[k]=v end},hooks={wrap=function()end},options={define=function()end,get=function(_,k)return options[k]end},log={warn=function()end},content={items={get=function()return nil end,register=function()end,patch=function()end},shops={register=function()end},marts={register=function()end},market_stocks={register=function()end}}}
-- Only the screen listener and its runtime helpers are under test, with the
-- actual production implementation (other setup isn't relevant to this seam).
local f=assert(io.open("main.lua"));local src=f:read("*a");f:close()
local a=assert(src:find("local slotWrapped=",1,true));local b=assert(src:find(" -- Native Rope warp",a,true))
local ar=assert(src:find("local function safeRequire",1,true));local br=assert(src:find("local function isOwned",ar,true))
local setup="local BAG_SLOTS=3\nlocal Rocket={hall=function()end}\n"..src:sub(ar,br-1).."\nreturn function(event,enabled)\n"..src:sub(a,b-1).."\nend"
assert(load(setup))()(function(k,v)events[k]=v end,function(k)return options[k]~="off"end)
package.loaded["src.inventory.Bag"]={rows=function(s)
 local rows={};for _,id in ipairs(s.bagOrder)do if (s.inventory[id] or 0)>0 then rows[#rows+1]={id=id}end end;return rows
end}
for _,version in ipairs({"red","blue","yellow"})do
 for pos=1,5 do
  for _,val in ipairs({8,15,100,300})do
   local order={"A","B","C","D"};table.insert(order,pos,"COIN_CASE")
   local save={version=version,coins=9995,bagOrder=order,inventory={A=1,B=1,C=1,D=1,COIN_CASE=1}}
   local calls=0;local st={screenId="SlotMachine",game={save=save}}
   function st:resolveWin(win)calls=calls+1;self.stage="flash";self.payoutRemaining=win.payout;self.payoutDisplay=win.payout;self.message="native";self.win=win;return "native" end
   function st:update()
    if self.stage=="payout" and self.payoutRemaining>0 then
     save.coins=math.min(9999,save.coins+1)
     self.payoutRemaining=self.payoutRemaining-1
     self.payoutDisplay=self.payoutRemaining
    end
   end
   events["screen.pushed"]({state=st});events["screen.pushed"]({state=st})
   local w={payout=val,symbol="TEST"};eq(st:resolveWin(w),"native");eq(calls,1);eq(w.payout,val)
   eq(st.payoutRemaining,pos<=3 and val*10 or val);eq(st.payoutDisplay,st.payoutRemaining);eq(save.coins,9995)
   -- Native credit accounting is unchanged, including the cap.
   st.stage="payout";for _=1,val do st:update() end
   eq(save.coins,9999);eq(st.payoutRemaining,0);eq(st.payoutDisplay,0)
   save.coins=20;st:resolveWin(w);st.stage="payout"
   for _=1,val do st:update() end
   eq(save.coins,20+(pos<=3 and val*10 or val));eq(st.payoutRemaining,0)
   options.trainer_payout="off";st:resolveWin(w);eq(st.payoutRemaining,val);options.trainer_payout=nil
   save.inventory.COIN_CASE=0;st:resolveWin(w);eq(st.payoutRemaining,val)
  end
 end
end
local st={screenId="Other",resolveWin=function()return "original"end}
local old=st.resolveWin;events["screen.pushed"]({state=st});eq(old,st.resolveWin)
print("PASS: "..n.." Coin Case virtual reward assertions")
