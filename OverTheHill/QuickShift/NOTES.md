# QuickShift — session notes (2026-11-29)

MelonLoader mod for **Over the Hill** (Funselektor). Goals:
1. Cut the dead time on manual shifts (esp. 1→2) — PDK/DSG-like.
2. Make neutral its own gear: **R ↔ N ↔ 1 ↔ 2 …** (game does R ↔ 1).

## Status
- Built + deployed to `Mods/QuickShift.dll`. **Not yet tested in-game.**
- Nothing committed to git yet.

## Next steps
1. Launch, drive in manual, check `MelonLoader/Latest.log` for
   `[QuickShift] <vehicle>: manualShiftTime X s -> 0.05 s` (records the game's original value).
2. Test 1→2 under throttle; test down from 1 → should stop at N, then R.
3. If shifts still feel slow: next suspect is the engine's auto-clutch re-engagement
   (`Engine.ClutchSettings`: `lockRpm`, `unlockRpm`, `maxTorqueTransfer`; `VPVehicleController.clutch`).
4. Config lives in `UserData/MelonPreferences.cfg` → `[QuickShift]`
   (`Enabled`, `ShiftTime` default 0.05, `NeutralGear`, `Verbose`).

## Build
```
cd ~/projects/OverTheHill/QuickShift
dotnet build -c Release     # auto-copies DLL into the game's Mods/
```
Game path: `~/.local/share/Steam/steamapps/common/over the hill` (override with `-p:GamePath=...`).

## Toolchain (installed this session)
- `dotnet-sdk` 10 + `dotnet-runtime` (paru). Mod targets **net6.0** (IL2CPP game, not .NET Framework).
- `ilspycmd` (global dotnet tool, `~/.dotnet/tools/ilspycmd`) — decompiles the interop DLLs in
  `MelonLoader/Il2CppAssemblies/`. These are **stubs only** (signatures/fields, no method bodies).
- **Cpp2IL** (ships with MelonLoader) — gives the real native logic as ISIL/asm.

## How the game works (findings)
Game uses **Vehicle Physics Pro** (`Il2CppVehiclePhysics` namespace) wrapped by Funselektor's
`FunselektorFusionVPStandardInput` (Photon Fusion networked).

**Shift delay** — `Gearbox.StandardProcessInput`: after a manual shift the gearbox stays disengaged
until `time - lastEngagedTime >= settings.manualShiftTime` (`Gearbox.Settings.manualShiftTime`, offset 0x30).
Settings reachable via `vpVehicleController.gearbox` and `vpVehicleController.m_gearbox.settings`.

**Gear selection** — `FunselektorFusionVPStandardInput.SelectedManualGear` (networked int: -1=R, 0=N, 1+=gears).
`ApplyVehicleInput` passes it straight into VPP's ManualGear input; VPP treats 0 as neutral natively.
- `GearUp()`: gear ≤0 → 1; else +1 up to `forwardGearRatios.Length`.
- `GearDown()`: gear >1 → −1; gear 1 or 0 → R (−1). **Inlined into `ReadInputButtons`** in the native
  build, so patching `GearDown` directly does nothing.
- Also: forward ratios swap between `forwardAllGears` / `forwardSecondGearOnly` based on `GearboxIsLowTransferCase`.

## What the mod does
- `ShiftTimePatch` — Harmony postfix on `ApplyVehicleInput`, sets `manualShiftTime` to config value every tick.
- `NeutralGearPatch` — prefix/postfix on `ReadInputButtons`: snapshots gear before, then rewrites
  1→R to 1→N and R→1 to R→N.
- Multiplayer caveat: gear logic runs on the host; neutral fix only applies if the host has the mod.

## Regenerating the decompiled sources (scratchpad is wiped on reboot)
```
G="$HOME/.local/share/Steam/steamapps/common/over the hill"; OUT=~/otl-decomp
# Stubs (fields, signatures):
~/.dotnet/tools/ilspycmd -p -o $OUT/acs "$G/MelonLoader/Il2CppAssemblies/Assembly-CSharp.dll"
# Native logic (ISIL) + field offsets (diffable-cs):
UV=$(strings "$G/over the hill_Data/globalgamemanagers" | grep -m1 -E '^[0-9]{4}\.[0-9]+\.[0-9]+f[0-9]+')
for fmt in isil diffable-cs; do
  "$G/MelonLoader/Dependencies/Il2CppAssemblyGenerator/Cpp2IL/Cpp2IL" \
    --force-binary-path "$G/GameAssembly.so" \
    --force-metadata-path "$G/over the hill_Data/il2cpp_data/Metadata/global-metadata.dat" \
    --force-unity-version "$UV" --output-as $fmt --output-to $OUT/$fmt
done
# Key files: $OUT/isil/IsilDump/Assembly-CSharp/VehiclePhysics/{FunselektorFusionVPStandardInput,Gearbox}.txt
```
