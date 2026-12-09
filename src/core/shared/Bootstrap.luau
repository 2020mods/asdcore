--!strict
-- Loader boundary: hierarchy lookup happens here, dependencies are declared by the manifest.
local Bootstrap = {}
function Bootstrap.requireModule(folder: Instance, name: string, methods: {string}?): any
 local object = folder:FindFirstChild(name) or folder:WaitForChild(name, 10)
 assert(object and object:IsA("ModuleScript"), "ASDC: expected ModuleScript " .. folder:GetFullName() .. "." .. name .. "; check Rojo mapping")
 local ok, result = pcall(require, object)
 assert(ok, "ASDC: module " .. name .. " failed: " .. tostring(result))
 assert(type(result) == "table", "ASDC: " .. name .. " must return a table; check source and sync")
 for _, method in ipairs(methods or {}) do
  assert(type(result[method]) == "function", "ASDC: " .. name .. " missing API " .. method .. "; check implementation and sync")
 end
 return result
end
function Bootstrap.resolve(folder: Instance, manifest: {any}, manager: any): {[string]: any}
 for _, descriptor in ipairs(manifest) do
  local item = descriptor
  manager:register({Name = item.Name, Dependencies = item.Dependencies,
   Init = function(self: any, _manager: any)
    self.Value = Bootstrap.requireModule(folder, item.Name, item.Required)
   end,
  })
 end
 manager:start()
 local report = manager:snapshot()
 assert(#report.failures == 0, "ASDC: module graph failed; first failure: " .. (#report.failures > 0 and report.failures[1].name .. ": " .. report.failures[1].message or "unknown"))
 local result = {}
 for _, item in ipairs(manifest) do result[item.Name] = manager:get(item.Name).Value end
 return result
end
return Bootstrap
