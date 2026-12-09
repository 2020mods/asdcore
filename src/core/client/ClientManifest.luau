--!strict
-- Legacy factories are API-checked providers, NOT lifecycle services.
-- Never call HUDManager.Init(player) as if it were Init(self, manager).
return {
 {Name = "Setup", Required = {"Run", "CloseSettings", "ToggleSettings"}},
 {Name = "Shop", Required = {}},
 {Name = "MainMenu", Dependencies = {"Setup", "Shop"}, Required = {"Run"}},
 {Name = "CameraManager", Required = {"new"}},
 {Name = "HUDManager", Required = {"Init", "UpdateHUD", "DestroyAll"}},
 {Name = "InventoryManager", Required = {"Init", "Destroy"}},
 {Name = "MovementSystem", Required = {"new"}},
 {Name = "ActionNotifier", Required = {"Init", "Destroy"}},
 {Name = "GestureComms", Required = {"Init", "Destroy"}},
 {Name = "SceneManager", Required = {"Init", "Destroy"}},
 {Name = "GameplayController", Dependencies = {"CameraManager", "HUDManager"}, Required = {"Init", "Shutdown", "PerformInteraction"}},
}
