// Graph, loader and summary logic tests using actual production modules; no Roblox engine.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const specifier = process.env.LUAU_WEB_MODULE;
const { LuauState } = await import(specifier ? pathToFileURL(path.resolve(specifier)).href : 'luau-web');
const read = p => fs.readFileSync(p, 'utf8');
const manager = read('src/core/shared/ModuleManager.luau');
const bootstrap = read('src/core/shared/Bootstrap.luau');
const runtimeSource = read('src/core/client/ClientRuntime.luau');
const summary = read('src/diagnostics/client/DiagnosticsSummary.luau');
const manifest = read('src/core/client/ClientManifest.luau');
const state = await LuauState.createAsync();
try {
 const fn = state.loadstring(`
local print = function() end
local Manager = (function() ${manager} end)()
local trace = {}
local a = {Name='A', Init=function() table.insert(trace,'initA') end, Start=function() table.insert(trace,'startA') end, Stop=function() table.insert(trace,'stopA') end}
local b = {Name='B', Dependencies={'A'}, Init=function() table.insert(trace,'initB') end, Start=function() table.insert(trace,'startB') end, Stop=function() table.insert(trace,'stopB') end}
local m = Manager.new(); m:register(b); m:register(a); m:start(); m:start(); m:stop(); m:stop()
assert(table.concat(trace,',')=='initA,initB,startA,startB,stopB,stopA')
local bad = Manager.new()
bad:register({Name='A', Init=function() error('bad init') end})
bad:register({Name='B', Dependencies={'A'}, Init=function() error('must not run') end})
bad:register({Name='Independent', Init=function(self) self.Value=42 end})
bad:start()
assert(#bad:snapshot().failures==2 and bad:get('Independent').Value==42)
assert(not pcall(function() bad:get('A') end))
local cycle = Manager.new()
cycle:register({Name='A',Dependencies={'B'}}); cycle:register({Name='B',Dependencies={'A'}})
assert(not pcall(function() cycle:start() end))
assert(cycle:snapshot().phase=='failed' and cycle:snapshot().failures[1].phase=='Resolve')
local report = cycle:snapshot(); report.failures[1].message='modified'
assert(cycle:snapshot().failures[1].message ~= 'modified', 'snapshot must not mutate internal errors')
local missing = Manager.new(); missing:register({Name='A',Dependencies={'Gone'}})
assert(not pcall(function() missing:start() end))
local duplicate = Manager.new(); duplicate:register({Name='A'})
assert(not pcall(function() duplicate:register({Name='A'}) end))
local require = function(object) return object.export end
local Bootstrap = (function() ${bootstrap} end)()
local api = table.freeze({new=function() end})
local object = {export=api, IsA=function() return true end}
local folder = {FindFirstChild=function(_,name) return if name=='Valid' then object else nil end, WaitForChild=function() return nil end, GetFullName=function() return 'Client' end}
assert(Bootstrap.requireModule(folder,'Valid',{'new'})==api)
assert(not pcall(function() Bootstrap.requireModule(folder,'Missing') end))
assert(not pcall(function() Bootstrap.requireModule(folder,'Valid',{'Unknown'}) end))
local providers = Manager.new()
assert(Bootstrap.resolve(folder,{{Name='Valid',Required={'new'}}},providers).Valid==api)
local Runtime = (function() ${runtimeSource} end)()
assert(not pcall(function() Runtime.resolve(folder,Bootstrap,{new=function() error('constructor failed') end},{}) end))
assert(Runtime.snapshot().phase=='failed' and #Runtime.snapshot().failures==1)
local resolved = Runtime.resolve(folder,Bootstrap,Manager,{{Name='Valid',Required={'new'}}})
assert(resolved.Valid==api, 'failed constructor must not leave loading latched')
assert(Runtime.resolve(folder,nil,nil,{})==resolved, 'successful runtime must reuse providers')
local invalid = Manager.new()
assert(not pcall(function() invalid:register({Name='Bad',Dependencies={42}}) end))
assert(not pcall(function() invalid:register({Name='Bad',Start=true}) end))
local Summary = (function() ${summary} end)()
local function contains(lines, text) return string.find(table.concat(lines,'\\n'),text,1,true) ~= nil end
local menu = Summary.analyze({phase='Menu',missing={},rig='R6',jumping=false,trackerCount=0,active=false,cameraType='Custom'})
assert(not contains(menu,'[FAIL]') and contains(menu,'[INFO] helmet may be inactive'))
local playing = Summary.analyze({phase='Playing',missing={},rig='R6',jumping=false,trackerCount=0,active=false})
assert(contains(playing,'[FAIL] gameplay camera'))
local broken = Summary.analyze({phase='Menu',missing={'HUD'},rig='R15',jumping=true,runtime={phase='started',order={},failures={{name='X',phase='Init',message='broken'}}}})
assert(contains(broken,'missing/wrong') and contains(broken,'X/Init'))
local printed = 0
local originalCollect = Summary.collect
Summary.collect = function() return {phase='Menu',missing={},rig='R6',jumping=false} end
assert(Summary.run(nil)==true)
assert(Summary.run(nil)==false, 'unchanged summary must not print twice')
Summary.collect = function() return {phase='Playing',missing={},rig='R6',jumping=false,trackerCount=1,active=true,scriptable=true} end
assert(Summary.run(nil)==true, 'phase change must update summary')
Summary.collect = originalCollect
return 'PASS: dependency order, once-only lifecycle, reverse stop, blocked dependents, cycles/missing/duplicate, checked loader, phase-aware summary'
`, 'architecture-regression', true);
 console.log(await fn());
 // Verify declared legacy APIs against the actual export function names, without requiring engine code.
 const manifestNames = [...manifest.matchAll(/Name = "([^"]+)"[^\n]*Required = \{([^}]*)\}/g)];
 const layout = JSON.parse(read('source-layout.json')).scripts;
 for (const [, name, fields] of manifestNames) {
   const entry = layout.find(e => e.destination === `ReplicatedStorage.Modules.Client.${name}`);
   if (!entry) throw new Error(`Missing provider ${name}`);
   const source = read(entry.source);
   for (const [, method] of fields.matchAll(/"([^"]+)"/g)) {
     if (!new RegExp(`function\\s+${name}\\.${method}\\s*\\(`).test(source)) throw new Error(`Manifest API not found: ${name}.${method}`);
   }
 }
 console.log(`PASS: ${manifestNames.length} legacy provider API declarations match source exports`);
} finally { state.destroy(); }
