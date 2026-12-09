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
assert(sections[#sections].title == 'LOG')
local failures = 0
for _, section in ipairs(sections) do
 assert(type(section.lines) == 'table')
 if string.find(section.lines[1] or '', 'section failed', 1, true) then failures += 1 end
end
assert(failures > 0, 'mock must exercise section failures')
local lines = {}
for i=1,261 do lines[i] = 'line'..i end
dump.emit({{title='CHUNK_TEST',lines=lines}}, '[test]')
assert(#messages == 4, 'header plus three line chunks expected')
assert(string.find(messages[2], 'line130', 1, true))
assert(messages[4] == 'line261')
messages = {}
dump.run(nil)
assert(#messages > 0)
return 'PASS: dump section fault isolation, final section retained, 130-line output chunks, guarded run'
`, 'place-dump-regression', true);
 console.log(await fn());
} finally { state.destroy(); }
