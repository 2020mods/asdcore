// Execute production session modules with bounded engine mocks; not a Studio test.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const spec = process.env.LUAU_WEB_MODULE;
const { LuauState } = await import(spec ? pathToFileURL(path.resolve(spec)).href : 'luau-web');
const read = p => fs.readFileSync(p, 'utf8');
const state = await LuauState.createAsync();
try {
 const fn = state.loadstring(`
local Journal=(function() ${read('src/diagnostics/shared/SessionJournal.luau')} end)()
local now=0
local j=Journal.new(3,function() return now end)
for i=1,8 do now=i; j.record('shot',tostring(i)) end
local s=j.snapshot()
assert(#s.events==3 and s.events[1].detail=='6' and s.events[3].detail=='8')
assert(s.counts.shot==8 and s.elapsed==8)
s.events[1].detail='mutated'; s.counts.shot=0
assert(j.snapshot().events[1].detail=='6' and j.snapshot().counts.shot==8)
j.record('log',string.rep('x',300)..'\\n')
assert(#j.snapshot().events[3].detail==180)
assert(not string.find(j.report(0), '+8.00', 1, true))
for i=1,1000 do j.record('key'..i) end
local count=0; for _ in pairs(j.snapshot().counts) do count+=1 end
assert(count<=65 and #j.snapshot().events==3)
local signals={}
local function event()
 local e={handlers={}}
 function e:Connect(fn)
  local c={Connected=true}; function c:Disconnect() self.Connected=false end
  table.insert(self.handlers,{c=c,fn=fn}); return c
 end
 function e:Fire(...) for _,h in ipairs(self.handlers) do if h.c.Connected then h.fn(...) end end end
 table.insert(signals,e); return e
end
local studio=true
local rs={Heartbeat=event(),IsStudio=function() return studio end}
local attrs={ASDCPhase='Playing'}
local player={CharacterAdded=event()}
local changes={}
function player:GetAttribute(k) return attrs[k] end
function player:GetAttributeChangedSignal(k) changes[k]=changes[k] or event(); return changes[k] end
local logs={MessageOut=event()}
local output={}
local print=function(s) table.insert(output,s) end
local moduleToken={}
local script={Parent={Parent={Shared={WaitForChild=function() return moduleToken end}}}}
local require=function(token) assert(token==moduleToken); return Journal end
local game={GetService=function(_,name)
 return ({RunService=rs,Players={LocalPlayer=player},LogService=logs})[name]
end}
local Enum={RaycastFilterType={Exclude='Exclude'},MessageType={MessageOutput='Output'}}
local RaycastParams={new=function() return {} end}
local target={GetAttribute=function(_,k) return k=='Interactable' end,GetFullName=function() return 'Workspace.Panel' end}
local vector=setmetatable({}, {__mul=function(a,b) return a end})
local workspace={CurrentCamera={CFrame={Position={},LookVector=vector}}}
local rays=0
function workspace:Raycast() rays+=1; return {Instance=target} end
local Session=(function() ${read('src/diagnostics/client/SessionDiagnostics.luau')} end)()
Session.start(); Session.start()
assert(#rs.Heartbeat.handlers==1,'idempotent startup')
for i=1,8 do rs.Heartbeat:Fire(0.125) end
assert(rays==4 and Session.snapshot().dwell['Workspace.Panel']==1)
attrs.ASDCPhase='Menu'; changes.ASDCPhase:Fire(); rs.Heartbeat:Fire(1)
assert(rays==4,'no menu raycast')
logs.MessageOut:Fire('bad asset','Warning'); logs.MessageOut:Fire('[ASDC diagnostics] own','Warning')
assert(Session.snapshot().counts['log.warningOrError']==1,'filter own logs')
assert(#output==0,'observing must never print')
local died=event()
local humanoid={IsA=function(_,k) return k=='Humanoid' end,Died=died}
local char={Name='R6',ChildAdded=event(),ChildRemoved=event()}
function char:GetChildren() return {humanoid} end
function char:GetAttributeChangedSignal() return event() end
player.Character=char; player.CharacterAdded:Fire(char); died:Fire()
assert(Session.snapshot().counts['character.died']==1)
local nextChar={Name='R6next',ChildAdded=event(),ChildRemoved=event(),GetChildren=function() return {} end,GetAttributeChangedSignal=function() return event() end}
player.Character=nextChar; player.CharacterAdded:Fire(nextChar); died:Fire()
assert(Session.snapshot().counts['character.died']==1,'old character disconnected')
Session.run(); assert(#output>=1)
Session.stop(); local n=Session.snapshot().counts['log.warningOrError']; logs.MessageOut:Fire('ignored','Warning')
assert(Session.snapshot().counts['log.warningOrError']==n)
for _,signal in ipairs(signals) do for _,h in ipairs(signal.handlers) do assert(not h.c.Connected,'cleanup leak') end end
studio=false; local before=Session.snapshot().counts['session.started']; Session.start(); Session.record('blocked')
assert(Session.snapshot().counts.blocked==nil and Session.snapshot().counts['session.started']==before)
return 'PASS: session ring chronology/bounds/isolation, counters, aim sampling, warning filter, no auto output, respawn cleanup, Studio gate'
`, 'session-regression', true);
 console.log(await fn());
} finally { state.destroy(); }
