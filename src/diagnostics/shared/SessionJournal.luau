--!strict
-- Pure bounded journal. No networking, instances, persistence or automatic output.
export type Event = {time: number, kind: string, detail: string}
export type Journal = {
 record: (string, string?) -> (), snapshot: () -> any, report: (number?) -> string,
}
local Journal = {}
function Journal.new(capacity: number?, clock: (() -> number)?): Journal
 local limit = math.clamp(math.floor(capacity or 128), 1, 256)
 local now = clock or os.clock
 local started = now()
 local events: {Event} = {}
 local counts: {[string]: number} = {}
 local nextIndex = 1
 local total = 0
 local function record(kind: string, detail: string?)
  -- Callers use a fixed vocabulary, never untrusted remote action names as keys.
  kind = string.sub(kind, 1, 64)
  if counts[kind] == nil and total >= 64 then kind = "other" end
  if counts[kind] == nil then total += 1 end
  counts[kind] = (counts[kind] or 0) + 1
  events[nextIndex] = {time=now()-started, kind=kind, detail=string.sub(string.gsub(detail or "", "[%c]", " "), 1, 180)}
  nextIndex = nextIndex % limit + 1
 end
 local function snapshot(): any
  local copy = {}
  local n = #events
  local first = if n == limit then nextIndex else 1
  for i=0,n-1 do
   local e = events[(first+i-1)%limit+1]
   table.insert(copy, {time=e.time, kind=e.kind, detail=e.detail})
  end
  return {elapsed=now()-started, events=copy, counts=table.clone(counts), capacity=limit}
 end
 local function report(recent: number?): string
  local s = snapshot()
  local lines = {string.format("elapsed=%.1fs | retained=%d/%d", s.elapsed, #s.events, limit)}
  local keys = {}
  for key in pairs(s.counts) do table.insert(keys, key) end
  table.sort(keys)
  for _, key in ipairs(keys) do table.insert(lines, key .. "=" .. tostring(s.counts[key])) end
  local first = math.max(1, #s.events - math.max(0, recent or limit) + 1)
  for i=first,#s.events do
   local e = s.events[i]
   table.insert(lines, string.format("+%.2f %s %s", e.time, e.kind, e.detail))
  end
  return table.concat(lines, "\n")
 end
 return {record=record, snapshot=snapshot, report=report}
end
return Journal
