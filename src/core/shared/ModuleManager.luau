--!strict
-- Adapted design from 2020mods/godlike: declared graph and explicit lifecycle.
-- ASDC additionally blocks failed dependents and stops in reverse dependency order.
local ModuleManager = {}
ModuleManager.__index = ModuleManager
export type Service = {
 Name: string, Dependencies: {string}?,
 Init: ((any, any) -> ())?, Start: ((any, any) -> ())?, Stop: ((any, any) -> ())?,
 Value: any?,
}
function ModuleManager.new()
 return setmetatable({modules = {} :: {[string]: Service}, order = {} :: {string},
  failed = {} :: {[string]: boolean}, errors = {} :: {any}, touched = {} :: {[string]: boolean}, phase = "registering"}, ModuleManager)
end
function ModuleManager.register(self: any, service: Service)
 assert(self.phase == "registering", "ASDC: registration closed")
 assert(type(service) == "table", "ASDC: service must be a table")
 assert(type(service.Name) == "string" and service.Name ~= "", "ASDC: service needs a name")
 assert(not self.modules[service.Name], "ASDC: duplicate service " .. service.Name)
 assert(service.Dependencies == nil or type(service.Dependencies) == "table", "ASDC: Dependencies must be a list for " .. service.Name)
 for _, dependency in ipairs(service.Dependencies or {}) do
  assert(type(dependency) == "string" and dependency ~= "", "ASDC: dependency names must be nonempty strings")
 end
 for _, phase in ipairs({"Init", "Start", "Stop"}) do
  assert((service :: any)[phase] == nil or type((service :: any)[phase]) == "function", "ASDC: invalid lifecycle hook " .. service.Name .. "." .. phase)
 end
 self.modules[service.Name] = service
end
function ModuleManager.get(self: any, name: string): any
 assert(self.modules[name], "ASDC: unknown dependency " .. name)
 assert(not self.failed[name], "ASDC: dependency failed " .. name)
 return self.modules[name]
end
function ModuleManager.resolveOrder(self: any): {string}
 local marks: {[string]: number} = {}
 local stack: {string} = {}
 local order: {string} = {}
 local function visit(name: string)
  if marks[name] == 2 then return end
  assert(marks[name] ~= 1, "ASDC: dependency cycle " .. table.concat(stack, " -> ") .. " -> " .. name)
  local service = self.modules[name]
  assert(service, "ASDC: missing dependency " .. name .. " requested by " .. (stack[#stack] or "root"))
  marks[name] = 1
  table.insert(stack, name)
  for _, dependency in ipairs(service.Dependencies or {}) do visit(dependency) end
  table.remove(stack)
  marks[name] = 2
  table.insert(order, name)
 end
 local names = {}
 for name in pairs(self.modules) do table.insert(names, name) end
 table.sort(names)
 for _, name in ipairs(names) do visit(name) end
 self.order = order
 return order
end
function ModuleManager.record(self: any, name: string, phase: string, message: any)
 self.failed[name] = true
 table.insert(self.errors, {name = name, phase = phase, message = tostring(message)})
end
function ModuleManager.start(self: any)
 if self.phase == "started" then return end
 assert(self.phase == "registering", "ASDC: manager cannot restart; construct a new instance")
 local resolved, message = pcall(self.resolveOrder, self)
 if not resolved then
  self:record("<graph>", "Resolve", message)
  self.phase = "failed"
  error(message, 2)
 end
 for _, phase in ipairs({"Init", "Start"}) do
  self.phase = phase
  for _, name in ipairs(self.order) do
   local service = self.modules[name]
   for _, dependency in ipairs(service.Dependencies or {}) do
    if self.failed[dependency] and not self.failed[name] then self:record(name, phase, "blocked by " .. dependency) end
   end
   if not self.failed[name] and service[phase] then
    self.touched[name] = true
    local ok, message = pcall(service[phase], service, self)
    if not ok then self:record(name, phase, message) end
   end
  end
 end
 self.phase = "started"
end
function ModuleManager.stop(self: any)
 if self.phase == "stopped" then return end
 for i = #self.order, 1, -1 do
  local name = self.order[i]
  local service = self.modules[name]
  if self.touched[name] and service.Stop then
   local ok, message = pcall(service.Stop, service, self)
   if not ok then self:record(name, "Stop", message) end
  end
 end
 self.phase = "stopped"
end
function ModuleManager.snapshot(self: any): any
 local failures = {}
 for _, failure in ipairs(self.errors) do table.insert(failures, table.clone(failure)) end
 return {phase = self.phase, order = table.clone(self.order), failures = failures}
end
return ModuleManager
