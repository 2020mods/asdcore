// Fault isolation and emission tests for the actual adapted module; not an engine test.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const specifier = process.env.LUAU_WEB_MODULE;
const { LuauState } = await import(specifier ? pathToFileURL(path.resolve(specifier)).href : 'luau-web');
const source = fs.readFileSync('src/diagnostics/client/PlaceDump.luau', 'utf8');
const state = await LuauState.createAsync();
try {
 const fn = state.loadstring(`
local yields = 0
local task = {wait = function() yields += 1 end}
local messages = {}
local print = function(message) table.insert(messages, message) end
local warn = print
local unavailable = setmetatable({}, {__index = function() error('restricted mock service') end})
local game = { GetService = function() return unavailable end }
local workspace = unavailable
local dump = (function()
${source}
end)()
local sections = dump.collect(nil)
assert(#sections >= 14, 'one failed section must not prevent later sections')
assert(sections[#sections].title == 'SUMMARY')
assert(sections[#sections-1].title == 'LOG')
assert(yields > 0, 'collection must yield')
local failures = 0
for _, section in ipairs(sections) do
 assert(type(section.lines) == 'table')
 if string.find(section.lines[1] or '', 'section failed', 1, true) then failures += 1 end
end
assert(failures > 0, 'mock must exercise section failures')
local lines = {}
for i=1,261 do lines[i] = 'line'..i end
dump.emit({{title='CHUNK_TEST',lines=lines}}, '[test]')
assert(#messages == 67, 'header plus 66 bounded chunks expected')
assert(string.find(messages[2], 'line4', 1, true))
assert(messages[67] == 'line261')
messages = {}
dump.emit({{title='LONG',lines={string.rep('a', 10000)}}})
assert(#messages[2] < 2100, 'individual lines must be bounded')
messages = {}
dump.run(nil)
assert(#messages > 0)
return 'PASS: dump section fault isolation, final section retained, bounded output chunks/long lines, cooperative yields, summary, guarded run'
`, 'place-dump-regression', true);
 console.log(await fn());
 const launcher = fs.readFileSync('src/diagnostics/player/PlaceDumpHotkey.client.luau', 'utf8');
 const auto = state.loadstring(`
local now = 0
local os = {clock=function() return now end}
local pending = {}
local calls = 0
local connected = true
local onCharacter, onDestroy
local player = {Character=nil, CharacterAdded={Connect=function(_, callback)
 onCharacter = callback
 return {Disconnect=function() connected=false end}
end}}
player.GetAttributeChangedSignal=function() return {Connect=function() return {Disconnect=function() end} end} end
local script = {Destroying={Once=function(_, callback) onDestroy=callback end}}
local module = {IsA=function() return true end}
local container = {WaitForChild=function() return module end}
local storage = {WaitForChild=function() return container end}
container.WaitForChild=function() return container end
container.IsA=function() return true end
container.FindFirstChild=function() return nil end
local game = {GetService=function(_, name)
 if name=='RunService' then return {IsStudio=function() return true end} end
 if name=='Players' then return {LocalPlayer=player} end
 if name=='ReplicatedStorage' then return storage end
 error('unexpected service '..name)
end}
local task = {delay=function(_, callback) table.insert(pending, callback) end,
 wait=function(dt) now += dt or 0 end}
local require=function() return {run=function() calls+=1 end} end
local warn=function(message) error(message) end
(function()
${launcher}
end)()
assert(#pending==1 and calls==0, 'startup must schedule automatically, without input')
player.Character={}; onCharacter(player.Character)
pending[1](); assert(calls==0, 'stale startup must be cancelled')
pending[2](); assert(calls==1)
for i=1,6 do
 player.Character={}; onCharacter(player.Character)
 pending[#pending]()
end
assert(calls==4, 'automatic output must be bounded to four reports')
player.Character={}; onCharacter(player.Character)
onDestroy(); pending[#pending]()
assert(calls==4 and not connected, 'destroy must cancel pending work and disconnect lifecycle')
return 'PASS: automatic startup/respawn, stale cancellation, four-report budget, destruction cleanup'
 `, 'automatic-dump-regression', true);
 console.log(await auto());

} finally { state.destroy(); }
