# ASD Core (ASDC) — Technical Specification

## What is ASDC?

**ASD Core is an open-source framework for Roblox experiences, focused on making cameras faster to build and easier to configure.** Its direction is a library of reusable camera templates: choose a starting point, adjust its behavior, and adapt it to your experience instead of writing every controller from scratch.

The current codebase provides a modular helmet camera runtime (bootstrap, controller, configuration and math) and supporting gameplay systems. A general-purpose template selection API is not implemented yet; the planned camera library is described below. Movement, weapons, UI, audio, and world systems are supporting components, not the project's primary focus.

## Creator

ASDC was created by **rap_god20**.

## Where is it used?

ASDC is used in **Camera Test Place**, a Roblox experience where its camera and supporting gameplay systems are developed and tested.

## Available cameras

### Helmet / Shoulder Camera

The current camera implementation is a **HELLMET-inspired, R6 shoulder camera** with:

- Immediate left/right shoulder switching and hold-to-lean controls.
- Configurable field of view and mouse sensitivity.
- Camera collision handling, recoil response, and character-linked motion.
- Integration with the existing body-anchored ViewModel, menus, and scene lifecycle.

Source: [`src/camera/character/HelmetCamTracker.client.luau`](src/camera/character/HelmetCamTracker.client.luau).

**Supporting camera components:** `CameraManager` manages the helmet camera lifecycle and interaction queries. `CinematicCameraEffects` adds film grain and simulated exposure response; it is an effects layer, not a separate cinematic camera controller.

The existing camera depends on the project's R6 character setup and Studio hierarchy. It is not yet a standalone, rig-independent template. See the deployment map below before installing it.

## Planned cameras

The following templates are planned directions, **not currently available implementations**. Scope and delivery order may change; there are no release dates yet.

| Template | Intended use |
| --- | --- |
| **First Person** | A dedicated first-person view with configurable look limits, sensitivity, and motion. |
| **Third Person / Orbit** | A character-following camera with adjustable distance, orbit controls, and collision handling. |
| **Shoulder** | A general-purpose over-the-shoulder template, separate from the existing helmet-specific behavior. |
| **Fixed / Tracking** | A camera at a fixed position, with optional target tracking for rooms, security views, and static scenes. |
| **Top Down** | An overhead camera with adjustable height, angle, and target following. |
| **Side Scroller** | A side-on camera with constrained movement axes and configurable framing. |
| **Cinematic** | Scripted camera movement between defined points for introductions, transitions, and cutscenes. |

## External links

- [rap_god20 on Twitter / X](https://x.com/rap_god20)
- [ASDC source repository](https://github.com/2020mods/asdcore)
- [Bug reports and feature requests](https://github.com/2020mods/asdcore/issues)
- [Roblox camera documentation](https://create.roblox.com/docs/workspace/camera)


## Document contract

This is the repository's single Markdown specification. It consolidates the former README, technical specification, source structure, core integration review and historical camera review. Requirements describe either current behavior or explicitly labelled future work; historical reference notes are not acceptance evidence. All project documentation and source comments remain English-only.

**Scope: strictly R6; no player jumping. Crouching and vaulting/clambering are future work, not implemented mechanics.** No R15 compatibility work is planned for this place.

### Contents

- Project overview, creator, usage, available/planned cameras and external links
- Purpose, mandatory traversal scope and deployment contract
- Complete script inventory and repository tools
- Runtime boundaries and corrected helmet-camera requirements
- Delivery stages, configuration and acceptance criteria
- Source organization and deployment map
- Core integration details, test commands and known limitations
- Historical camera reference notes and verification record

## 1. Purpose and status

ASD Core is a camera-focused Roblox source framework by rap_god20, used in Camera Test Place. Its intended direction is configurable camera templates. The current implementation is a coupled R6 helmet/shoulder prototype with supporting gameplay systems, not a completed universal template API or a complete place.

This specification supersedes conflicting requirements in the supplied helmet-bodycam proposal. It records the current checkout and separates delivered work from future acceptance targets. Source and documentation must remain English-only. Do not rewrite Git history as part of language cleanup.

### Mandatory character and traversal scope

This place is **strictly R6**. R15 support is out of scope, not a planned compatibility stage. Player jumping is disabled and must remain disabled; do not add jump input, jump impulses, or jump-specific camera effects.

**Crouching and vaulting/clambering are planned future mechanics, not implemented features.** Their later design must specify R6 collision clearance, camera height transitions, animation, input locks, server validation, interruption and recovery. Do not enable Roblox automatic climbing as a substitute for a deliberate vaulting system.

Falling from ledges or moving geometry can still occur without jumping. Ground-contact detection and any future landing response refer only to such falls or explicitly implemented traversal, not to an available jump action.

## 2. Repository and deployment contract

Sources are grouped by subsystem, not by Roblox service. `source-layout.json` is the authoritative file-to-instance inventory; the deployment map below is its human-readable companion. ModuleScripts from different source folders still share ReplicatedStorage.Modules.Client in Studio. Shared Config stays under ReplicatedStorage.Modules.Shared. Never mirror src folders into Studio without updating all consumers together.

No place file, model bundle, external scene templates, animation source assets, is included. Existing Tools, R6 rig, Events, UI/model dependencies and animation permissions require Studio inspection. Replace existing Tool controllers instead of installing duplicates. Restart Play after changing templates. Do not deploy AI stubs.

### Script inventory

#### `src/ai/behaviors/ALLY_COMMS.server.luau`

- Type: Script.
- Responsibility: Reserved ally communications import stub; no executable AI.
- Studio destination: Not deployed; placeholder.

#### `src/ai/behaviors/ALLY_EXEC.server.luau`

- Type: Script.
- Responsibility: Reserved ally execution import stub; no executable AI.
- Studio destination: Not deployed; placeholder.

#### `src/ai/behaviors/ENEMY_COMBAT.server.luau`

- Type: Script.
- Responsibility: Reserved enemy combat import stub; no executable AI.
- Studio destination: Not deployed; placeholder.

#### `src/ai/behaviors/ENEMY_PATROL.server.luau`

- Type: Script.
- Responsibility: Reserved enemy patrol import stub; no executable AI.
- Studio destination: Not deployed; placeholder.

#### `src/ai/brain/AIDebugBrain.server.luau`

- Type: Script.
- Responsibility: Reserved AI brain import stub; no executable AI.
- Studio destination: Not deployed; placeholder.

#### `src/audio/player/MasterVolumeController.client.luau`

- Type: LocalScript.
- Responsibility: Client master SoundGroup routing, existing group gain preservation, late-created Sound handling.
- Studio destination: `StarterPlayer.StarterPlayerScripts.MasterVolumeController`.

#### `src/camera/character/CinematicCameraEffects.client.luau`

- Type: LocalScript.
- Responsibility: Film grain and simulated exposure/post-processing; not a cinematic camera controller.
- Studio destination: `StarterPlayer.StarterCharacterScripts.CinematicCameraEffects`.

#### `src/camera/character/HelmetCamTracker.client.luau`

- Type: LocalScript.
- Responsibility: Compatibility bootstrap for the injected HelmetCameraController runtime; retains its original instance name and location.
- Studio destination: `StarterPlayer.StarterCharacterScripts.HelmetCamTracker`.

#### `src/camera/client/CameraManager.luau`

- Type: ModuleScript.
- Responsibility: Helmet tracker lifecycle and client interaction target queries.
- Studio destination: `ReplicatedStorage.Modules.Client.CameraManager`.

#### `src/gameplay/client/GameplayController.luau`

- Type: ModuleScript.
- Responsibility: Character gameplay coordination and camera/HUD integration.
- Studio destination: `ReplicatedStorage.Modules.Client.GameplayController`.

#### `src/gameplay/client/GestureComms.luau`

- Type: ModuleScript.
- Responsibility: Preset tactical communication UI/input and animation integration.
- Studio destination: `ReplicatedStorage.Modules.Client.GestureComms`.

#### `src/gameplay/client/SceneManager.luau`

- Type: ModuleScript.
- Responsibility: Token-based local scene lifecycle, temporary object and camera restoration.
- Studio destination: `ReplicatedStorage.Modules.Client.SceneManager`.

#### `src/gameplay/player/ClientGameplayManager.client.luau`

- Type: LocalScript.
- Responsibility: Client bootstrap, menu/gameplay transitions, generation-guarded character initialization.
- Studio destination: `StarterPlayer.StarterPlayerScripts.ClientGameplayManager`.

#### `src/gameplay/server/CharacterSwitcher.server.luau`

- Type: Script.
- Responsibility: Server character switching and spawn integration.
- Studio destination: `ServerScriptService.CharacterSwitcher`.

#### `src/gameplay/server/ServerInteractionEngine.server.luau`

- Type: Script.
- Responsibility: Server interactions, combat validation/ammo/reload/melee, scene tokens, and filtered tactical communications. This is still a combined service.
- Studio destination: `ServerScriptService.ServerInteractionEngine`.

#### `src/gameplay/server/TestObjectivesHandler.server.luau`

- Type: Script.
- Responsibility: Prototype server objective handling; not a complete mission framework.
- Studio destination: `ServerScriptService.TestObjectivesHandler`.

#### `src/physics/character/LocalAnimationOverrider.client.luau`

- Type: LocalScript.
- Responsibility: Locomotion/idle track ownership and cleanup.
- Studio destination: `StarterPlayer.StarterCharacterScripts.LocalAnimationOverrider`.

#### `src/physics/client/MovementSystem.luau`

- Type: ModuleScript.
- Responsibility: Character movement states, sprint/input locks, animation integration and local noise attributes; not a general rigid-body engine.
- Studio destination: `ReplicatedStorage.Modules.Client.MovementSystem`.

#### `src/shared/Config.luau`

- Type: ModuleScript.
- Responsibility: Shared combat, interactions, movement/preset configuration and protocol-related constants.
- Studio destination: `ReplicatedStorage.Modules.Shared.Config`.

#### `src/ui/character/MouseUnlockController.client.luau`

- Type: LocalScript.
- Responsibility: Cursor and mouse unlock lifecycle.
- Studio destination: `StarterPlayer.StarterCharacterScripts.MouseUnlockController`.

#### `src/ui/client/ActionNotifier.luau`

- Type: ModuleScript.
- Responsibility: Client action notifications.
- Studio destination: `ReplicatedStorage.Modules.Client.ActionNotifier`.

#### `src/ui/client/HUDManager.luau`

- Type: ModuleScript.
- Responsibility: Gameplay HUD updates.
- Studio destination: `ReplicatedStorage.Modules.Client.HUDManager`.

#### `src/ui/client/InventoryManager.luau`

- Type: ModuleScript.
- Responsibility: Weapon slots and radial equipment selection; explicit ItemCategory classification and English name fallback.
- Studio destination: `ReplicatedStorage.Modules.Client.InventoryManager`.

#### `src/ui/client/MainMenu.luau`

- Type: ModuleScript.
- Responsibility: Main-menu presentation and settings/shop integration.
- Studio destination: `ReplicatedStorage.Modules.Client.MainMenu`.

#### `src/ui/client/Setup.luau`

- Type: ModuleScript.
- Responsibility: Settings UI and persisted-in-session player attributes, including sensitivity/FOV/master volume.
- Studio destination: `ReplicatedStorage.Modules.Client.Setup`.

#### `src/ui/client/Shop.luau`

- Type: ModuleScript.
- Responsibility: Existing equipment/shop UI; not a production economy/security guarantee.
- Studio destination: `ReplicatedStorage.Modules.Client.Shop`.

#### `src/weapons/character/ViewModelController.client.luau`

- Type: LocalScript.
- Responsibility: Body-anchored R6 local visual rig, appearance/equipment and joint synchronization.
- Studio destination: `StarterPlayer.StarterCharacterScripts.ViewModelController`.

#### `src/weapons/fists/FistsClient.client.luau`

- Type: LocalScript.
- Responsibility: Melee input, charge/block requests and predicted feedback.
- Studio destination: `StarterPack.Fists.FistsClient`.

#### `src/weapons/pistol/HandgunScript.client.luau`

- Type: LocalScript.
- Responsibility: Pistol input, predicted shots, server acknowledgement reconciliation, muzzle-ray targeting and effects.
- Studio destination: `ServerStorage.Weapons.PistolA1.HandgunScript`.

#### `src/weapons/pistol/ShootServer.server.luau`

- Type: Script.
- Responsibility: Tool-local accepted-shot shell/impact effects; does not authorize damage from client effect events.
- Studio destination: `ServerStorage.Weapons.PistolA1.ShootServer`.

#### `src/world/character/FlashlightHelmet.client.luau`

- Type: LocalScript.
- Responsibility: Helmet flashlight and input cleanup.
- Studio destination: `StarterPlayer.StarterCharacterScripts.FlashlightHelmet`.

#### `src/world/server/environment.server.luau`

- Type: Script.
- Responsibility: Server lighting/atmosphere and existing global no-jump behavior.
- Studio destination: `ServerScriptService.environment`.

### Root files and maintenance

- `README.md`: this consolidated technical specification, public overview, deployment guide and verification record.
- `source-layout.json`: complete source paths, script kinds, Studio destinations and placeholder status; not a Rojo project.
- `core-regression.mjs`: recursive syntax compilation and eight mock-based core suites.
- `helmet-camera-regression.mjs`: tests extracted camera math and setting validation, not engine lifecycle.
- `check_language.py`: current text/path/archive Cyrillic scanner; Git history and generated caches excluded.
- `verify_repository.py`: unified offline verification, single-document checks, archive consistency and regression execution.
- `build_distribution.py`: layout validation and source ZIP assembly. Archive timestamps are not normalized.
- `core-gameplay-update.zip`: deployable sources, this specification and tools; five AI placeholders excluded.

## 3. Runtime boundaries and compatibility

Client input and presentation are not trusted damage authority. Handgun/Fists, Config and ServerInteractionEngine must be upgraded together. CombatState sequence/revision and reload acknowledgements reconcile prediction. ServerShotAccepted is a Tool-local BindableEvent for accepted shell/impact effects, not a client authorization channel. Existing InteractEvent carries requests and acknowledgements. Maintain current payloads unless all producers, consumers and tests change together.

Scenes require server-issued tokens. Client and server timeouts remain 170 and 180 seconds. Tactical preset text is server-filtered fail-closed, with a 10-second interval and radius-42 delivery. These are not a guarantee of Roblox moderation approval. Master volume covers legacy Sound/SoundGroup, not arbitrary new Audio API graphs.

Do not remove server components, redesign working UI, change economy assumptions, or invent AI as part of camera work. Preserve working camera ownership during scene transitions.

## 4. Resolved helmet-camera requirements

### 4.1 Aim, displayed view and ballistics

Unsmoothed input yaw/pitch are the logical look target. The displayed camera includes the current lean and visual recoil; the pistol obtains its target from that displayed camera and computes a muzzle-to-target ray, with existing spread and server validation. Therefore visual rotation currently changes aiming. Do not claim an independent aim vector that still always hits screen center.

For a future lagged head layer, choose a single screen-ray contract: calculate the shot target from the final displayed view, keeping input targets independent for integration only. If truly independent ballistics are desired later, project a world-space reticle and accept that it can leave screen center. Never silently mix the two approaches. Cover, muzzle obstruction, spread, and server rejection can prevent a center-screen hit.

### 4.2 Transform and rig contract

Keep the existing R6 mount geometry `(1.28, 0.48, -0.12)` for this first increment. The proposal's head-relative `(0.38, 0.30, -0.08)` is a different composition, not a safe constant replacement in the existing root-relative anchor calculation. Future head-relative mounting needs an explicit R6 mount calculation, measured head scale, no feedback through animated neck transforms, and visual approval.

The ViewModel remains body-anchored. It must not be called camera-anchored. A future delayed weapon layer must be applied once in the ViewModel controller, not by multiplying camera motion into the body rig twice. The place is strictly R6; do not implement R15 joint discovery, pose mapping or compatibility adapters.

### 4.3 FOV and optics

Use vertical FieldOfView in the current camera mode. Horizontal FOV depends on aspect ratio: `2 * atan(tan(vertical / 2) * aspect)`. At 16:9, 86 vertical is approximately 118 degrees horizontal; do not promise fixed horizontal coverage across devices. A future vertical-FOV mode must explicitly own and restore FieldOfViewMode.

Preserve the existing default 94 and validated 40..120 settings range in phase 1. The proposal's 86/74/88/67 values are future visual tuning candidates, not measurements. Settings must transition through an exact critically damped spring, with no per-frame Tween creation. Do not write Camera.NearPlaneZ or invent a writable FarPlaneZ setting. Solve clipping through mount/viewmodel composition and collision checks within engine constraints.

### 4.4 Time integration

Do not truncate all elapsed time to 1/30: that slows simulation below 30 FPS. Phase 1 uses a closed-form critical spring for piecewise-constant targets and exponential blends using elapsed seconds. Invalid negative/non-finite dt must be rejected. Stable math alone does not prove identical collision/input sampling at all frame rates. Future nonlinear springs may use bounded accumulator substeps with a documented hitch/reset policy; never force two full 1/120 steps into a 1/144 frame.

A damping ratio of 0.92 is slightly underdamped, not critical. Hard maximum look lag and claimed 55-ms response must be measured if head lag is introduced. No head-lag promise is made in phase 1.

### 4.5 Motion and accessibility

Phase 1 walking bob uses smooth bounded harmonics, grounded horizontal velocity, and exponential amplitude blending. Phase is retained across stops; there must be no hard reset snap. Bob is suppressed in the air. CameraShakeScale and BobScale are finite, clamped player attributes (0..1.5, default 1). Bob uses their product; cosmetic recoil uses CameraShakeScale. User-requested lean and logical input are not disabled by accessibility settings.

Future idle breathing, sprint impulses, landing, stop inertia, damage and concussion must have separate bounded state and springs. They must not write input yaw/pitch by accident. Deterministic continuous noise replaces frame-random noise; shot-event randomness is allowed. No effects should create per-frame Instances or audio.

### 4.6 Overlay and composition

A future helmet mask must have its own dynamics and edge-only coverage, disappear during external scenes/death transitions, and be destroyed on cleanup. Asset-free placeholders must not be passed off as the final art. Require explicit overlay assets or a separately approved procedural treatment. HUD layering must be checked against existing ScreenGui DisplayOrder values, not just ImageLabel.ZIndex.

The proposed 55% by 60% central clear area is a visual target outside ADS, not a universal guarantee for current animations or gameplay UI. Deliberate reticles, prompts, hit feedback and ADS sights are exceptions. Confirm weapon visibility with actual assets at supported aspect ratios.

### 4.7 Collision, lifecycle and death

Use no more than one camera Spherecast per rendered frame. The current sweep does not detect initial overlap; do not claim full wall protection. Caches for rig/accessory classification are a future optimization; existing visibility traversal is not yet a certified 0.6-ms hot path.

Retain existing binding name/priority until camera, procedural pose and ViewModel ordering are evaluated together. One owner writes camera CFrame once per camera update; external scenes suspend that owner. Death currently cleans up and returns control; it does not implement a killcam. Cleanup restores camera type/FOV, AutoRotate, mouse state and joint offsets unless a scene owns the camera. CurrentCamera replacement must refresh references and collision exclusions.

A future killcam is a separate camera owner with collision-safe travel and cancellation on respawn/menu/scene. Killer identity requires a defined trusted server payload; never guess an attacker. Do not delay respawn or invent a respawn screen without an explicit game integration contract.

## 5. Delivery stages

1. **Implemented in this increment:** unified local HELMET_CAM_CONFIG; exact FOV spring; validated accessibility attributes; smooth velocity-based grounded bob; isolated camera math regression tests. Existing shoulder/lean/shot protocols and R6 geometry are retained.
2. **Next, not implemented:** visibility-cache optimization, R6 mount refinement, collision initial-overlap strategy, optional head lag with screen-ray targeting tests.
3. **Not implemented:** dynamic helmet overlay, distinct sprint/landing/idle layers, separate delayed weapon motion and ADS poses. Requires asset and animation verification.
4. **Not implemented:** damage/concussion events, killcam controller, crouching and vaulting/clambering. Requires agreed server/traversal contracts, R6 animation assets and dedicated tests. Jumping and R15 remain out of scope.
5. **Future framework work:** a generic camera-template registry and other README templates. Do not describe these as available now.

## 6. Configuration contract for this increment

All values below are in HELMET_CAM_CONFIG in HelmetCameraConfig; angles are stored in radians unless stated otherwise.

| Group | Defaults | Application |
| --- | --- | --- |
| Sensitivity | 0.0022, range 0.0001..0.02 | Mouse delta to input yaw/pitch |
| Fov | 94 degrees, range 40..120, omega 18/s | Exact critical spring to CustomFOV |
| Pitch | up 72, down 82 degrees | Input pitch clamp |
| Body | torso 0.25, neck 0.75 | Existing R6 C0 pitch split |
| Mount | (1.28, 0.48, -0.12) studs | Existing shoulder composition |
| Lean | hold 0.14s, angle 18 degrees, shift 0.45, drop 0.06 studs, rates 2.6/6 per second | Preserved Q/E behavior |
| Collision | radius 0.18, padding 0.03 studs | Camera sphere sweep |
| Bob | frequency 9.5 radians/s at reference speed 10.5; Y 0.024, X 0.014 studs | Grounded harmonics |
| Bob blending | rate 12/s, minimum speed 0.6, speed scale 0.45..1.55 | Movement amplitude and cadence |
| Recoil | pitch 2.4, roll 1.4, cap 9 degrees; aim multiplier 0.65; decay 18/s | Existing shot feedback, accessibility-scaled |
| Accessibility | default 1, range 0..1.5 | CameraShakeScale and BobScale |
| FocusDistance | 12 studs | Scriptable Camera.Focus |

FOV changes are continuous in simulation time, not guaranteed to move less than two degrees after an arbitrarily long stalled frame. A strict per-frame cap would itself create FPS-dependent timing; no such guarantee is made. Initial camera acquisition may adopt the configured FOV immediately; this is initialization, not an animated setting transition.

## 7. Validation and acceptance

Automated requirements:
- Manifest covers every Luau source exactly once and keeps stubs out of the distribution.
- All Luau files compile syntactically; this is not strict Roblox static type checking.
- Existing eight mock suites remain green after camera changes.
- Camera spring tests compare constant-target elapsed-time results at 30/60/144 FPS and irregular frame intervals, including a hitch; check no FOV overshoot from rest.
- Harmonic bob is bounded, continuous at cycle wrap and has no abs(cos) cusp.
- Language scanner and git diff --check pass.

Studio acceptance (not performed in this environment):
- At 30/60/144 FPS change FOV while moving, stopping and firing; check continuity and subjective comfort.
- Set CameraShakeScale/BobScale to 0, 1, 1.5 and invalid values; verify intended suppression/clamping and unchanged mouse input/lean.
- Walk, sprint, hit a wall, ride moving geometry, fall and land; bob should follow grounded velocity without mid-air walking.
- Test Q/E taps/holds/both keys, TextBox entry, menus, Alt-Tab, scenes and CurrentCamera replacement.
- Fire at center targets with recoil, spread and muzzle cover; verify client targeting and authoritative server rejection without false guarantees.
- Repeat five deaths/respawns and scene entries; inspect camera ownership, mouse state, transparency, pose restoration and Output.
- Review real weapon animations and all supported aspect ratios before accepting center-clear composition.
- Use MicroProfiler to measure camera cost; the 0.6-ms target is not certified here.
- Overlay, damage effects, killcam, crouching and vaulting acceptance remain blocked until their implementation stages. Do not add R15 or jumping to the acceptance matrix.

## 8. Known limitations

This increment does not implement the complete attached proposal. The camera is intentionally R6-only, the ViewModel remains body-anchored, and the original head-anchor geometry remains. Settings UI has no new accessibility sliders yet; attributes are the initial integration interface. Recoil still participates in displayed-view aiming. Existing subsystem mock tests do not exercise the entire camera lifecycle in the Roblox engine. No new camera art, animation assets, sound, map, NPC implementation or external dependency is introduced.

## Source organization

ASDC source is organized by subsystem. Folder names and documentation use English.

```text
src/
  camera/     # Helmet camera, camera management, cinematic camera effects
  physics/    # Existing character movement and locomotion animation
  ai/         # Existing placeholders only; no deployable AI implementation
  weapons/    # Pistol, fists, body-anchored viewmodel
  ui/         # HUD, inventory, menus, settings, shop, cursor, notifications
  gameplay/   # Client lifecycle, scenes, gestures, server interactions, characters, objectives
  audio/      # Master volume routing
  world/      # Lighting, atmosphere, helmet flashlight
  shared/     # Cross-system configuration
```

## Execution roles

- `client/`: client ModuleScripts loaded by the gameplay bootstrap.
- `character/`: LocalScripts installed directly in StarterCharacterScripts.
- `player/`: LocalScripts installed directly in StarterPlayerScripts.
- `server/`: Scripts installed directly in ServerScriptService.
- `weapons/pistol/` and `weapons/fists/`: scripts installed inside their existing Tools, not player/character script containers.
- `ai/behaviors/` and `ai/brain/`: preserved import placeholders, excluded from the distribution archive.

`physics` currently means character motion and animation. This reorganization does not add a rigid-body simulation or new procedural motion. ServerInteractionEngine still coordinates multiple gameplay protocols; it has not been split into independent services. There are no invented AI implementations or new runtime dependencies.

## Important: source folders are not Studio folders

**Only repository paths changed. The existing Roblox object hierarchy stays unchanged.** Do not drag the entire src tree into Studio or create matching subsystem folders under Modules.Client. Existing `script.Parent`, sibling lookups, and `WaitForChild` calls rely on the deployment destinations below.

For an existing place, no Roblox object moves are required: replace script contents at the same destinations as before. Remove obsolete duplicate scripts if importing again. Restart Play after replacing Tool templates. Tool assets, models, animations, RemoteEvents, and external scene templates must already exist in the place; they are not supplied by a source-folder reorganization.

`source-layout.json` is the machine-readable inventory of source files, script kinds, destinations, and placeholder status. It is documentation/build metadata, **not a Rojo project file**. The checked-in `default.project.json` explicitly maps each deployable source to its existing Studio destination.

## Deployment map

Replace the existing controller even if its instance name differs (for example, PistolClient instead of HandgunScript). Do not add a second controller to the Tool.

| Source | Kind | Studio destination |
| --- | --- | --- |
| `src/ai/behaviors/ALLY_COMMS.server.luau` | Script | Not deployed: import placeholder |
| `src/ai/behaviors/ALLY_EXEC.server.luau` | Script | Not deployed: import placeholder |
| `src/ai/behaviors/ENEMY_COMBAT.server.luau` | Script | Not deployed: import placeholder |
| `src/ai/behaviors/ENEMY_PATROL.server.luau` | Script | Not deployed: import placeholder |
| `src/ai/brain/AIDebugBrain.server.luau` | Script | Not deployed: import placeholder |
| `src/audio/player/MasterVolumeController.client.luau` | LocalScript | `StarterPlayer.StarterPlayerScripts.MasterVolumeController` |
| `src/camera/character/CinematicCameraEffects.client.luau` | LocalScript | `StarterPlayer.StarterCharacterScripts.CinematicCameraEffects` |
| `src/camera/character/HelmetCamTracker.client.luau` | LocalScript | `StarterPlayer.StarterCharacterScripts.HelmetCamTracker` |
| `src/camera/client/CameraManager.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.CameraManager` |
| `src/gameplay/client/GameplayController.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.GameplayController` |
| `src/gameplay/client/GestureComms.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.GestureComms` |
| `src/gameplay/client/SceneManager.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.SceneManager` |
| `src/gameplay/player/ClientGameplayManager.client.luau` | LocalScript | `StarterPlayer.StarterPlayerScripts.ClientGameplayManager` |
| `src/gameplay/server/CharacterSwitcher.server.luau` | Script | `ServerScriptService.CharacterSwitcher` |
| `src/gameplay/server/ServerInteractionEngine.server.luau` | Script | `ServerScriptService.ServerInteractionEngine` |
| `src/gameplay/server/TestObjectivesHandler.server.luau` | Script | `ServerScriptService.TestObjectivesHandler` |
| `src/physics/character/LocalAnimationOverrider.client.luau` | LocalScript | `StarterPlayer.StarterCharacterScripts.LocalAnimationOverrider` |
| `src/physics/client/MovementSystem.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.MovementSystem` |
| `src/shared/Config.luau` | ModuleScript | `ReplicatedStorage.Modules.Shared.Config` |
| `src/ui/character/MouseUnlockController.client.luau` | LocalScript | `StarterPlayer.StarterCharacterScripts.MouseUnlockController` |
| `src/ui/client/ActionNotifier.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.ActionNotifier` |
| `src/ui/client/HUDManager.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.HUDManager` |
| `src/ui/client/InventoryManager.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.InventoryManager` |
| `src/ui/client/MainMenu.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.MainMenu` |
| `src/ui/client/Setup.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.Setup` |
| `src/ui/client/Shop.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.Shop` |
| `src/weapons/character/ViewModelController.client.luau` | LocalScript | `StarterPlayer.StarterCharacterScripts.ViewModelController` |
| `src/weapons/fists/FistsClient.client.luau` | LocalScript | `StarterPack.Fists.FistsClient` |
| `src/weapons/pistol/HandgunScript.client.luau` | LocalScript | `ServerStorage.Weapons.PistolA1.HandgunScript` |
| `src/weapons/pistol/ShootServer.server.luau` | Script | `ServerStorage.Weapons.PistolA1.ShootServer` |
| `src/world/character/FlashlightHelmet.client.luau` | LocalScript | `StarterPlayer.StarterCharacterScripts.FlashlightHelmet` |
| `src/world/server/environment.server.luau` | Script | `ServerScriptService.environment` |


## Core integration details

## Installation

**Deploy these scripts together. The new ServerInteractionEngine is incompatible with older HandgunScript and SceneManager versions.** Old weapon clients do not send the Tool identity and shot sequence. Old scene clients do not send a completion token. Mixed versions can reject shots or leave a scene waiting for its timeout.

The repository is grouped by subsystem. See the deployment map below and `source-layout.json` for machine-readable destinations. **Repository folders do not mirror Roblox containers.** Keep the existing Studio object hierarchy; this change does not alter runtime module paths.

Install **MasterVolumeController** in StarterPlayerScripts. Without it, the updated Setup only stores the volume setting and does not apply master gain.

Replace old Tool scripts rather than running both versions. Existing LocalScript names may differ (`PistolClient` versus `HandgunScript`); replace the appropriate controller's contents. Restart Play after updating Tool templates so existing Tool instances receive the new code.

ShootServer creates a `ServerShotAccepted` **BindableEvent inside the Tool**. The legacy `Tool.Events.CreateBullet` may remain, but the server no longer trusts its client requests. Weapon acknowledgements use the existing `ReplicatedStorage.Events.InteractEvent.OnClientEvent`; no additional weapon RemoteEvent is needed.

Five AI placeholder scripts are excluded from the distribution archive. **Do not overwrite actual Studio AI implementations with placeholders.**

This checkout does not contain `.rbxl/.rbxlx` files, models, animation assets, . It is a source bundle, not a verified complete Roblox place; Rojo mapping is provided separately. Tool scripts under `src/weapons/pistol/` and `src/weapons/fists/` must not be installed in StarterPlayerScripts.

## Implemented changes

### Firearms

- The server tracks ammunition and four spare magazines. A tactical reload consumes one spare magazine and discards remaining rounds in the old magazine, matching the supplied client's original behavior.
- Config defines 6.5 pistol shots per second instead of mismatched client/server rates. Server timing includes a 5% jitter allowance.
- Reload completion is server-timed, including while the same living character carries the Tool in Backpack. Reloads do not carry over to another character.
- `CombatState` includes a revision, acknowledged request sequence, ammunition, spare magazines, and reload state. The client accounts for pending predicted shots and ignores stale revisions.
- Tool identity prevents a delayed request for one weapon from applying to a different equipped Tool.
- `ReloadAck` prevents a delayed shot acknowledgement from cancelling a predicted reload start.
- Hitmarker and HitSound require `CombatHit` after a server-observed Health decrease. ForceField-protected hits should not produce false damage confirmation.
- Server-accepted shots trigger impact marks and shell effects through a BindableEvent. Misses also eject a shell. Client CreateBullet requests no longer authorize object creation.
- Local muzzle flash, recoil, and tracers remain predicted for responsiveness and can appear for a subsequently rejected request. Lag compensation is not implemented.
- Dead or locked attackers, non-finite vectors, invalid origins, and attacks during scenes are rejected. The path between the head and the submitted origin is checked for cover.
- Target Humanoids are found through ancestor models. Fist blocking no longer reduces bullet damage. Existing friendly-fire behavior is preserved.
- InteractEvent has a per-player request budget of 90 per second. BulletsFolder is limited to 256 effect objects.

### Melee

- `MeleeChargeStart` and `MeleeChargeCancel` let the server bound reported charge by elapsed time. This limits heavy-attack timing; it cannot prove that a physical mouse button was held.
- Without a registered charge, only light-attack damage is available. NaN and infinite charge values are rejected.
- A previous heavy attack retains its recovery deadline even if the next request claims to be light.
- Attack origins are restricted to the head area. Range and damage are server-controlled.
- Server blocking can be cleared after unequip and is also cleared on Tool changes and death.
- Knockback applies an impulse instead of replacing the target's entire velocity.

### Scenes and lifecycle

- Scene completion requires the active server-issued token. Unsolicited or stale completion requests no longer eject a player from an ordinary seat.
- Server ejection occurs once and only while the same Humanoid occupies the registered seat. Another occupant's SeatWeld is not removed.
- SceneManager cleans up the running script, temporary objects, and camera binding on completion, Destroy, character changes, death, launch errors, and timeout.
- Client timeout is 170 seconds; server timeout is 180 seconds. Longer scenes require coordinated changes to both limits.
- Previous UI, mouse, and camera state is restored instead of unconditionally forcing gameplay mode.
- ClientGameplayManager and GameplayController check initialization generations after waits to prevent stale character setup from attaching over newer controllers.
- Locomotion uses three distinct asset IDs already referenced by the original LocalAnimationOverrider, rather than one ID for all movement modes. Asset access and joint channels still require Studio verification.
- MouseUnlockController removes stale cursor UI and cleans up its binding. FlashlightHelmet disconnects input handlers, excludes CurrentCamera from queries, and ignores menu/cutscene input.

### Master volume

- MasterVolumeController creates one client master SoundGroup. Existing top-level SoundService groups are nested under it while retaining their own gain. Ungrouped Sound objects are routed to the master.
- Newly created Sound objects are included. Setup no longer overwrites every group's Volume or attempts to modify RespectFilteringEnabled.
- This covers legacy `Sound`/`SoundGroup`. New Audio API graphs using AudioPlayer/AudioFader are not automatically supported or verified.

### QPC

- Target range is checked on the server; broadcasts are restricted to a radius of 42 instead of sent to every client.
- The 11 existing preset IDs retain their branches and animation attributes. Phrases use gameplay wording without terminal punctuation.
- Text passes through TextService:FilterStringAsync and GetNonChatStringForBroadcastAsync. Filtering errors fail closed, without an unfiltered fallback. Clients display the server-provided filtered string.
- `[TACTICAL]` and `[QPC]` identify system presets without changing the UI layout.
- **The client and server send interval is 10 seconds.** This is an intentional pacing change and does not support the former 0.3-second text-command queue.
- Reference: https://create.roblox.com/docs/chat/preset-system-guidelines. Filtering, a 10-second send interval, and a maximum of 12 displayed presets per Universe are documented requirements. These changes are not a guarantee of Roblox approval; presets elsewhere in the Universe must also be considered.

### English-only source cleanup

- Runtime warnings and documentation use English. Non-English comments were removed and affected modules received concise English descriptions.
- Inventory name fallback now recognizes English names only: `wedge`, `med`, `heal`, and `stim`. Use the existing `ItemCategory` attribute (`Wedge`, `Medical`, or `Gadget`) for explicit classification independent of item names.
- `check_language.py` scans working-tree filenames, UTF-8 text, ZIP entry names, archive comments, and nested ZIP contents for Cyrillic characters. It excludes Git internals and generated dependency/cache folders. Git history is not rewritten.
- The distribution archive is rebuilt from the current source and documentation rather than retaining older text. Run `python3 build_distribution.py` from a full checkout to validate the layout and rebuild it.

## Validation

- Syntax compilation covers **all 42 Luau files**: all under src, including five AI placeholders and three Tool scripts.
- `core-regression.mjs` contains eight mock-based suites: animation ownership, movement, handgun, fists, server combat/QPC, accepted-shot effects, master volume, and scene lifecycle.
- Coverage includes delayed/stale ammunition acknowledgements, reload acknowledgement, cooldowns, empty magazines, invalid vectors, obstructed origins, Tool identity, charge timing, block cleanup, scene tokens, fail-closed text filtering, QPC range/cooldown, shell effects on misses, effect budgets, late-created sounds, and cleanup.
- **These are not Roblox type checks or engine integration tests.** Mocks do not verify physics, replication, live network ordering, asset permissions, animation channels, audio mixing, or visual feel.
- UI, Shop, MainMenu, HUD, and environment were not redesigned. Successful syntax compilation is not a complete functional audit of every subsystem.

### Running tests

Install the test dependency outside the checkout; no project package.json or node_modules is required:

```bash
npm install --prefix /tmp/arena-luau-check --no-audit --no-fund luau-web@1.5.1
LUAU_WEB_MODULE=/tmp/arena-luau-check/node_modules/luau-web/src/index.js node core-regression.mjs
python3 check_language.py
LUAU_WEB_MODULE=/tmp/arena-luau-check/node_modules/luau-web/src/index.js python3 verify_repository.py
```

In PowerShell, set `$env:LUAU_WEB_MODULE` to the absolute installed `luau-web/src/index.js` path, then run `node core-regression.mjs`. Run the tests from the repository root, not Roblox Studio.

## Known limitations

1. Animation asset contents are not in Git. Shoulder/neck channels may still combine with procedural C0 offsets. Inspect them in Animation Editor; priorities alone do not prove correct hand poses.
2. Shot origin validation retains the project's ShotOriginTolerance of 10 and a visibility check. Separate server-muzzle reconciliation, speed/fly protection, lag compensation, and network-ownership validation are not implemented.
3. An ordinary seat configured with IsCutscene=false and CanMove=false has no defined exit protocol. Avoid that combination until an explicit interaction is implemented.
4. Client NoiseRadius and procedural poses are not automatically authoritative NPC hearing input. A complete server noise/light model is not implemented.
5. Tracers and muzzle flash remain local. Other clients see server shell/impact objects; the effect budget can intentionally omit cosmetics under load.
6. QPC text may not appear if TextService is unavailable in Studio. Test with two accounts in a published test experience; do not bypass filtering. Target distance does not replace squad membership or NPC command authorization.
7. Environment darkness and CinematicCameraEffects were not retuned without the actual level and flashlight for visual comparison.
8. Five AI files remain ROJO_PLACEHOLDER stubs; no actual AI behavior was reviewed or invented.
9. External scene LocalScripts and model contents are absent. Their internal assumptions require Studio verification.

## Studio smoke test: Start Server with two players

- Fire 17 rounds, reload four times, and exhaust the supply: no fifth free reload. Repeat with network latency, tactical reloads, and rapid Tool changes.
- Rejected shots must not create server shell/impact effects or damage hitmarkers. Accepted misses must eject shells.
- Hold LMB/RMB/R, open TAB/C/settings, and Alt-Tab: no continued fire, stuck aiming, or unintended reload.
- Test light/heavy punches, blocking, switching weapons during block, and death. Blocking reduces melee damage, not bullet damage.
- Test normal scene completion, missing templates, death, character changes, return to the menu, and replay. Camera/cursor/CanMove must recover; old tokens must not complete new scenes.
- Test QPC filtering, distance, and the 10-second interval with two accounts.
- Test MasterVolume at 0/25/100% for footsteps, weapons, menus, and sounds created after the setting changes. Master gain must not be applied twice.
- Respawn five times: one cursor, one ViewModel, no stale render connections, and no Output errors.


## Historical camera references

## Scope and references

The initial pass changed `src/camera/character/HelmetCamTracker.client.luau`. It adapts the existing camera; it is not HELLMET source code or a verified one-to-one recreation.

Public control descriptions:

- https://hellmet.miraheze.org/Controls - Q/E side switching and hold-to-lean controls.
- https://hellmet-roblox.fandom.com/wiki/Controls - aiming, sprinting, slow walking, and camera controls.
- https://bloxscape.com/games/hellmet - methodical tactical gameplay description.

The original game was not run and video footage was not analyzed. These references do not establish exact camera offsets, angles, FOV, or recoil curves. Existing project values were preserved rather than presented as measurements of the original game.


## Studio checks

1. Tap Q/E to switch shoulders immediately; hold to lean linearly; release to return upright without changing shoulders. Test both keys together.
2. Exercise all sensitivity/FOV presets, attribute removal, and invalid values. CFrame must remain valid.
3. Hold Q, open settings/TAB/C, release Q, and close the menu. Repeat with Alt-Tab and TextBox focus; lean must not remain stuck.
4. Move the mouse during a scene and exit after a server-side turn or teleport. Hidden yaw must not accumulate or turn the body back.
5. Walk along doors, walls, corners, and allies on both shoulders at FOV 86/94/102/110. Test non-collidable decoration and initial wall overlap.
6. Check shooting, point-shooting, and gestures: viewmodel poses, shot direction, and target pings must remain consistent.
7. Compare recoil decay and lean at 30/60/144 FPS. Existing headbob was preserved, not calibrated against original-game footage.
8. Test death, five respawns, return to the main menu, and CurrentCamera replacement. Check Output, render bindings, and AutoRotate restoration.

## Repository verification record

Automated verification is rerun after consolidation: recursive Luau syntax compilation, eight core mock suites, extracted helmet math/settings tests, Python/JavaScript syntax, manifest/source/archive consistency, local documentation references, English-only scan and whitespace checks. Results must not be interpreted as Roblox engine testing or a security audit of every gameplay feature.

Outstanding engine-only checks include real assets and UI, animation channels, character physics, camera wall overlap, camera/scene ownership, replication and network latency, TextService permissions, SoundGroup mixing and actual performance. No Studio checks have been performed in this environment. R15 and jump-action tests are intentionally excluded. Historical initial-pass notes do not override the corrected camera requirements above.

## Modularization contract and first migration

The design reference is [2020mods/godlike](https://github.com/2020mods/godlike): its inspected ModuleManager, camera service and project mapping demonstrate explicit dependencies and separation of configuration, controller and lifecycle. ASDC adopts those boundaries incrementally; it does not import that project's movement, jumping, game modes or Roblox hierarchy. That camera migration used the reference architecture; the separate PlaceDump module is explicitly adapted from the reference implementation.

### Compatibility layout

Keep all existing instances shown in the current place: ReplicatedStorage.Modules, Events, Characters, NPCs, Scenes and ViewModel; the four ServerScriptService scripts; ServerStorage.Weapons; and the existing StarterCharacterScripts/StarterPlayerScripts. Source directories still do not imply Studio folders. Do not relocate or delete models, UI, Tool assets, RemoteEvents or external scenes.

**Required installation for this increment:** add three ModuleScripts directly under `ReplicatedStorage.Modules.Client`, then replace the contents of the existing `StarterCharacterScripts.HelmetCamTracker`. Deploy all four changes together. The old monolithic tracker must not run alongside its replacement. No server, weapon or ViewModel instance moves are required. The later provider-graph migration additionally requires Shared.Bootstrap and Shared.ModuleManager plus the new client modules; sync the current full Rojo mapping together.

| Source | Kind | Studio destination |
| --- | --- | --- |
| `src/camera/client/HelmetCameraController.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.HelmetCameraController` |
| `src/camera/client/HelmetCameraConfig.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.HelmetCameraConfig` |
| `src/camera/client/HelmetCameraMath.luau` | ModuleScript | `ReplicatedStorage.Modules.Client.HelmetCameraMath` |

### Implemented module boundaries

- `HelmetCamTracker` is now only a compatibility bootstrap. It resolves dependencies at the existing Modules.Client location, passes them to the controller and disposes its handle on destruction. Its name, Enabled behavior and location remain compatible with CameraManager/SceneManager.
- `HelmetCameraController.Start(host, config, cameraMath)` creates instance-local runtime state. Requiring the module does not look up the character, bind input, write camera state or connect events. The host remains the original LocalScript, not the ModuleScript's parent.
- `HelmetCameraConfig` owns the existing tuning table. Treat the returned configuration as read-only; runtime changes belong in validated player attributes. No new visual tuning is introduced in this migration.
- `HelmetCameraMath` owns the pure critical spring and harmonic functions; it does not access Roblox services. Tests run this actual module.
- The returned handle exposes an idempotent `Destroy()` function. It removes runtime and host-lifecycle connections. Enable/disable uses runtime cleanup without discarding the host listeners needed for re-enable.

### Remaining migration work

This is **not complete repository-wide modularity**. GameplayController and ServerInteractionEngine still combine multiple responsibilities. Existing UI, weapon, movement, sound and world controllers retain their interfaces. Next steps require separately tested extraction of server combat/interactions/scenes/QPC, client procedural poses and UI lifecycle. Future services should declare dependencies, separate initialization from activation, and stop in reverse dependency order. A checked provider graph is now used by ClientGameplayManager (see the migration section below); legacy subsystem internals are not yet all lifecycle services.

### Acceptance for the migration

Offline checks cover all 42 Luau files, the existing core suites, standalone camera math/settings, module import side-effect isolation, source-layout coverage and the distribution. Studio must still verify Enable toggling, menus, cutscenes, CurrentCamera replacement, five respawns and script destruction after the coordinated installation. The screenshots establish container names, not the contents or correctness of every model.

## Automatic diagnostics: concise summary, manual full dump

Deployment remains `src/diagnostics/client/PlaceDump.luau` to ReplicatedStorage.Modules.Client.PlaceDump and `src/diagnostics/player/PlaceDumpHotkey.client.luau` to StarterPlayer.StarterPlayerScripts.PlaceDumpHotkey.

The Studio-only automatic launcher now requires **DiagnosticsSummary**, not PlaceDump. It runs after startup, character changes and ASDCPhase changes, with a 10-second debounce and 30-second cooldown throughout the session. Unchanged summaries are suppressed. The historical PlaceDumpHotkey instance name is retained; no key is bound. No automatic workspace/asset tree traversal occurs.

The summary prints one compact message: phase, required client ModuleScript checks, R6, active jump strength, expected camera state, provider-graph failures and up to three deduplicated recent warnings/errors. Log messages are clipped to 180 characters. In Menu/Setup/Scene an inactive helmet is informational; in Playing it is an error. Phase is published by ClientGameplayManager as ASDCPhase (Menu, Setup, Loading, Playing); scene/death observations override it for diagnostics only. This does not replace existing input or server authorization attributes. A missing phase remains Unknown rather than being guessed as gameplay.

The auto-launcher no longer has a four-attempt lifetime limit. Changed-phase triggers are debounced with character triggers, not an unlimited periodic loop. Published clients do not auto-print. A bounded session-only LogService observer records warnings/errors without printing or scheduling reports; ASDC output is filtered to avoid self-capture. Private metadata/logs must still be reviewed before sharing.

`PlaceDump` remains the explicit **full report** API with its existing fault-isolated sections, cooperative yielding and documented limits. It is not called by automatic summaries. For targeted investigation in Studio Command Bar:

```lua
require(game.ReplicatedStorage.Modules.Client.PlaceDump).run(nil, "[ASDC manual dump]")
```

Select server context for server-only containers or client context for live camera/UI. Neither view is a complete place backup. Full reports remain bounded (2,000 nodes/tree; asset scan 10,000 nodes/500 fields/depth 40; script/attribute index limits; 120 recent log entries; four output lines/chunk with individual 2,000-byte line caps). Read truncation/failure messages. Self-check PASS only proves an observed invariant; asset availability, type permission and visual correctness are not certified. Raw CoreScript timeout logs do not establish an ASDC root cause.

## Rojo connection

`default.project.json` maps all 37 deployable scripts to the existing Studio hierarchy, not to subsystem folders. Five AI placeholders are excluded. `aftman.toml` pins Rojo 7.7.1; use a compatible Rojo Studio plugin. No runtime package dependency is added.

### Setup and sync

1. Back up the existing place with Save to File. Install Aftman and the Rojo Studio plugin from their official distributions.
2. From the repository root, run `aftman install`, then `rojo serve default.project.json` (port 34872).
3. Open the existing place in Studio, stop Play, and connect the Rojo plugin to `localhost:34872` on the machine running Rojo. This is a local Studio workflow, not an Arena browser preview.
4. **Review the proposed changes before accepting.** Existing Modules.Client/Shared and script containers remain at their current paths. The named PistolA1 and Fists Tools must already contain their real assets. If your existing weapon controller has a different name, reconcile it before syncing: Rojo could otherwise add the mapped script alongside the old one.
5. Accept only the expected script changes, disconnect/reconnect if necessary, and restart Play. Verify R6/no jumping, camera/scene transitions, weapons, UI, audio and automatic diagnostics.

All mapped nodes use `$ignoreUnknownInstances: true` to preserve children not represented by this project: models, remotes, animations, UI, Tool parts, and existing unrelated scripts. This does **not** protect mapped script Source from replacement or fix conflicting instance classes/names. Inspect the plugin diff; do not blindly accept changes in a production place. Do not run duplicate old/new controllers.

The project is for syncing source into the existing place, not reproducing a complete game. `rojo build default.project.json -o /tmp/asdc-source-only.rbxlx` can create a source-only verification place but cannot recreate missing models, assets or scene templates. Never overwrite the real place with that incomplete build. Install the ZIP as a complete tree if using the distribution: its Rojo project uses relative source paths.

Offline verification compares every Rojo path against source-layout.json and checks preservation flags. The native Rojo binary could not be downloaded in this environment, so actual Rojo build/serve and Studio synchronization remain unverified. The Studio connection must be completed locally; no active Studio connection is claimed.

## godlike architecture study and compatibility migration

Reference revision: `2020mods/godlike@afedc53426938ec613b5e7ef1902275879629f8c`. The repository tree and every source file were inventoried for imports, exports and responsibility. Bootstrap, Initializer, ModuleManager, client/server entry points, camera service, GameMode and Diagnostics were inspected in depth. This is an architecture study, not a claim that all reference gameplay algorithms were independently verified or reproduced.

### Reference structure and transfer decisions

| Reference area | Design observed | ASDC treatment |
| --- | --- | --- |
| client/server init | Explicit manifests and initializer | Client uses a checked provider manifest; existing entry-point instances stay put |
| core Bootstrap/ModuleManager/Initializer | Named dependencies, load/API checks, Init/Start and graph diagnostics | Adapted as Bootstrap, ModuleManager and ClientRuntime; failed dependencies block consumers; Stop is reverse order |
| client services | Services resolve dependencies through manager; factories create UI/controllers | Provider adapters prevent legacy Init(player) APIs from being called as Init(self, manager) |
| GameMode | Reactive explicit phase attribute | ASDCPhase is published for diagnostics; existing gameplay permissions remain unchanged |
| Diagnostics/PlaceDump/ActionLog | Wiring self-checks, detailed report, bounded history | Compact automatic summary + manual full report; no fabricated action log or movement telemetry |
| camera/movement adapters | Separate camera, body, collider and collision adapter; injectable math | Existing helmet split retained; no GoldSrc replacement or jumping imported |
| config/data/settings | Separate definitions, validation and conversions | Existing ASDC Config and camera config preserved; no foreign balance/data tables imported |
| UI/UiRegistry | Factory vs service ownership; GUI auditing | Existing UI preserved; full UI lifecycle migration remains pending |
| maps/services | Map loading, physics configuration, timers, records and settings authority | Not transplanted: those are different gameplay features, not prerequisites for ASDC modularity |
| tests/Rojo/style | Offline pure-core tests and explicit deployment | New graph/loader/summary tests, existing Rojo paths preserved |

The reference itself still contains some direct requires in controllers/widgets; copying every lookup literally would import its hierarchy assumptions. ASDC instead keeps its current ReplicatedStorage.Modules.Client/Shared locations and moves orchestration dependencies into a manifest. No existing Tool, model, RemoteEvent, UI or server Script is relocated.

### New files and contracts

| Source | Studio destination | Responsibility |
| --- | --- | --- |
| `src/core/shared/ModuleManager.luau` | `ReplicatedStorage.Modules.Shared.ModuleManager` | Pure named dependency graph, two-phase lifecycle, blocked dependents, reverse cleanup, snapshot |
| `src/core/shared/Bootstrap.luau` | `ReplicatedStorage.Modules.Shared.Bootstrap` | Bounded child lookup, ModuleScript/table/API checks and graph-backed provider loading |
| `src/core/client/ClientManifest.luau` | `ReplicatedStorage.Modules.Client.ClientManifest` | Explicit legacy factory APIs and known intra-client dependencies |
| `src/core/client/ClientRuntime.luau` | `ReplicatedStorage.Modules.Client.ClientRuntime` | Per-VM provider cache and graph diagnostics; require alone does not boot |
| `src/diagnostics/client/DiagnosticsSummary.luau` | `ReplicatedStorage.Modules.Client.DiagnosticsSummary` | Cheap collection, pure phase-aware analysis and unchanged-summary suppression |

Deploy these modules and the updated ClientGameplayManager/PlaceDumpHotkey together via Rojo. Bootstrap requires Config's existing Shared container but does not move Config. Missing/incorrect API errors name the provider and suggest checking implementation AND synchronization; they do not falsely assert every failure is a Rojo problem.

Managed service callbacks use `Init(self, manager)`, `Start(self, manager)` and `Stop(self, manager)`. Legacy tables remain provider Values; their Init/Destroy are still called by the existing session controller with the original arguments. The manager topologically orders providers, rejects missing/cyclic/duplicate declarations, records hook failures, blocks dependents, leaves independent nodes inspectable and exposes an ordered failure snapshot. It does not stop external scripts or enforce declared access inside legacy module internals. Snapshot is diagnostic data, not a security boundary.

`ClientRuntime.resolve` reuses successfully resolved providers, rejects simultaneous reentry and retains failed graph diagnostics. It does not claim to own all character, GUI, server or weapon lifecycles. ServerInteractionEngine and procedural GameplayController remain combined implementations; splitting them safely is further work. No automatic loading of every folder child, arbitrary ModuleScript or untrusted asset is introduced.

`architecture-regression.mjs` tests real manager order/idempotence/reverse cleanup, failed dependency blocking, cycle/missing/duplicate errors, checked API loading, frozen provider tables and phase-aware summary classification. Static export checks compare all manifest Required entries to actual legacy functions. These checks do not replace Studio transitions, camera ordering, permissions, networking or a Roblox type checker.

### Migration acceptance and outstanding work

Current verification covers 42 Luau sources (37 deployable and five AI import stubs), 11 API-checked client providers, the existing eight gameplay suites, camera math/settings/import tests, manual dumper fault isolation, automatic scheduler limits and the new graph/summary tests. `verify_repository.py` runs the complete offline sequence and rebuilds the distribution.

Before syncing: save a backup and review the Rojo plugin diff. Keep Modules.Client and Modules.Shared flat at their current paths; add the five new ModuleScripts listed above. Sync the changed ClientGameplayManager, HelmetCamTracker and diagnostic launcher together with their dependencies. Do not sync only the entry points. Existing names and container locations remain unchanged.

Studio acceptance remains outstanding: startup to Menu, Setup to Playing, return to Menu, scene ownership, death/respawn, module-missing error clarity, provider load failure summaries, unchanged-summary suppression and actual Output cost. The old report's 9.746-second full collection is not a performance measurement of the new summary; the latter must be measured in Studio. No whole-project modularity or frame-time guarantee is claimed.

## Latest offline audit and corrections

The repository verification sequence was rerun against the current working tree, including every Luau source, all mock suites, the actual client provider manifest/API declarations, Python/JavaScript syntax, Rojo/source inventory correspondence, English-only documentation, archive payload equality and whitespace validation.

Additional failure-path review found and corrected:

1. Dependency resolution errors (cycles/missing modules) could escape before the graph recorded them. They now produce a failed graph snapshot with a Resolve error, while still raising to stop an invalid startup.
2. A manager-construction error could leave ClientRuntime's loading flag permanently set. Construction and resolution now share the protected boundary; failed boot diagnostics survive, and a deliberate retry is possible. Successful providers are still cached.
3. Failure snapshots exposed references to internal error records. Records are now copied so diagnostic consumers cannot rewrite the manager's error messages.
4. Service registration now rejects invalid dependency entries and non-function lifecycle hooks before startup.
5. Shop icon placeholders used asset ID zero. Empty icon strings now represent missing artwork instead of issuing requests for asset zero. Existing sound helpers already ignore their optional zero-ID placeholders; no replacement artwork is guessed.

Regression cases cover graph-error reporting, snapshot isolation, failed-constructor retry, cached runtime resolution, invalid declarations and the existing loader/lifecycle/summary scenarios. The eight gameplay suites, camera tests and diagnostic scheduler tests also remain part of verification. The Shop correction is syntax/static-checked, not a Studio UI acceptance test.

Open limitations after review: legacy direct requires and unbounded WaitForChild calls remain in older subsystems, live camera/scene and respawn ordering need Studio tests, character/model/animation assets are external, server authorization and adversarial networking are not exhaustively audited, and strict Roblox type analysis is not available. The reported asset 203785492 is not referenced literally by repository scripts; its owner/type cannot be corrected from this checkout alone. The source-only Rojo project cannot certify the external place contents. Offline PASS does not mean every feature has been functionally exercised in Roblox.


## Bounded Studio session diagnostics

- `src/diagnostics/shared/SessionJournal.luau`: pure 128-event chronological ring, bounded labels/details, lifetime counters and isolated snapshots.
- `src/diagnostics/client/SessionDiagnostics.luau`: Studio singleton observing character/tool lifecycle, phase/scene/helmet attributes and replicated authoritative counters. Manual client report: `require(game.ReplicatedStorage.Modules.Client.SessionDiagnostics).run()`.
- `src/diagnostics/player/SessionObserver.client.luau`: automatic observer startup and destruction cleanup. Collection continues independently of summary attempts; no hotkey, persistence, external upload or new RemoteEvent.

Deploy the entire current mapping together. Pistol requests and interaction requests are client observations. The server separately records received pistol requests, accepted shots, actual bullet damage, lethal bullet transitions and validated interactions, and prints counters and the last 16 events when a player leaves. Replicated Studio counters feed the client summary; they are not gameplay authority. Interactions are validated/dispatched, not proof that an external handler completed. Counters display unavailable until the Studio server diagnostics-ready flag is observed. A ready flag only proves the instrumented engine started; counts do not prove all gameplay paths are covered. Bullet and melee hits/kills have separate counters; environment and independent NPC scripts are not attributed. Pistol and generic interaction validation refusals record bounded reason codes. Remote flood-budget drops are not logged per packet. Request/accept differences alone must not be treated as rejection.

Aim dwell samples the camera forward ray at most four times per second, up to 100 studs, only during Playing, excluding the character. It aggregates up to 32 named interactable/humanoid paths plus an overflow bucket; it is approximate aim time, not eye tracking. Large frame gaps contribute at most 0.5 seconds. Paths are clipped and may collide; no per-frame history is stored. Manual reports can contain object/player names: review before sharing. Client snapshots retain recent events and cumulative counters; top-three aim totals appear in the summary and all bounded aim totals appear in the manual report. Manual client history is emitted in eight-line chunks. No automatic workspace/asset scan was added. Asset-type warnings still do not identify their requesting instance.

Offline tests do not replace Studio checks: test respawns, Tool changes, repeated requests, rejected shots, ForceField hits, bullet kills, scene flags, more than four phase transitions, and observer destruction. Live aim accuracy, attribute replication and multiplayer behavior remain unverified outside Studio.

Session regression coverage (`session-regression.mjs`) exercises ring wraparound, chronological order, clipped details, bounded counter keys, snapshot isolation, aim sampling/menu suppression, warning self-filtering, no automatic observer output, character replacement, disconnect cleanup and Studio gating. Core combat regression additionally checks authoritative shot/refusal/hit counts and bullet/melee lethal transitions.
