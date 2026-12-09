--!strict
-- Singleton per client VM. Requiring does not boot gameplay or take camera ownership.
local Runtime = {}
local manager: any = nil
local values: any = nil
local loading = false
local bootFailure: string? = nil
function Runtime.resolve(folder: Instance, bootstrap: any, managerFactory: any, manifest: {any}): any
 if values then return values end
 assert(not loading, "ASDC: client graph is already loading")
 loading = true
 bootFailure = nil
 manager = nil
 local ok, result = pcall(function()
  manager = managerFactory.new()
  return bootstrap.resolve(folder, manifest, manager)
 end)
 loading = false
 if not ok then bootFailure = tostring(result); error(result, 2) end
 values = result
 return values
end
function Runtime.snapshot(): any
 local report = if manager then manager:snapshot() else {phase = "not booted", order = {}, failures = {}}
 if bootFailure and #report.failures == 0 then
  report.phase = "failed"
  table.insert(report.failures, {name = "ClientRuntime", phase = "Boot", message = bootFailure})
 end
 return report
end
return Runtime
