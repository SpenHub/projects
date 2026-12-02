using System;
using System.Collections.Generic;
using HarmonyLib;
using Il2CppVehiclePhysics;
using MelonLoader;

[assembly: MelonInfo(typeof(QuickShift.QuickShiftMod), "QuickShift", "0.1.0", "Spencer")]
[assembly: MelonGame("Funselektor", "over the hill")]

namespace QuickShift
{
    public class QuickShiftMod : MelonMod
    {
        internal static MelonPreferences_Entry<bool> Enabled;
        internal static MelonPreferences_Entry<float> ShiftTime;
        internal static MelonPreferences_Entry<bool> NeutralGear;
        internal static MelonPreferences_Entry<bool> Verbose;

        internal static MelonLogger.Instance Log;

        public override void OnInitializeMelon()
        {
            Log = LoggerInstance;
            var cat = MelonPreferences.CreateCategory("QuickShift");
            Enabled = cat.CreateEntry("Enabled", true,
                description: "Master switch for the mod.");
            ShiftTime = cat.CreateEntry("ShiftTime", 0.05f,
                description: "Seconds the gearbox spends out of gear during a manual shift (the game's per-vehicle value is logged on first drive). 0 = instant.");
            NeutralGear = cat.CreateEntry("NeutralGear", true,
                description: "Make neutral its own position in the manual sequence: R <-> N <-> 1 <-> 2 ... (game default skips N: R <-> 1).");
            Verbose = cat.CreateEntry("Verbose", false,
                description: "Log every gear change and shift-time override.");

            Log.Msg($"Loaded. ShiftTime={ShiftTime.Value:0.###}s, NeutralGear={NeutralGear.Value}");
        }
    }

    /// <summary>
    /// The game's gear buttons are handled in ReadInputButtons. GearDown is inlined into it in
    /// the native build, so instead of replacing GearUp/GearDown we snapshot the gear before the
    /// call and fix up the result afterwards:
    ///   game: 1 -> R on down, R -> 1 on up
    ///   mod:  1 -> N on down, R -> N on up   (N -> R and N -> 1 are already what the game does)
    /// </summary>
    [HarmonyPatch(typeof(FunselektorFusionVPStandardInput), nameof(FunselektorFusionVPStandardInput.ReadInputButtons))]
    internal static class NeutralGearPatch
    {
        private static void Prefix(FunselektorFusionVPStandardInput __instance, out int __state)
        {
            __state = int.MinValue;
            if (!QuickShiftMod.Enabled.Value || !QuickShiftMod.NeutralGear.Value) return;
            try { __state = __instance.SelectedManualGear; }
            catch { /* not spawned / no network state yet */ }
        }

        private static void Postfix(FunselektorFusionVPStandardInput __instance, int __state)
        {
            if (__state == int.MinValue) return;
            try
            {
                int after = __instance.SelectedManualGear;
                if (after == __state) return;

                int fixedGear = after;
                if (__state == 1 && after == -1) fixedGear = 0;      // 1 -> N instead of 1 -> R
                else if (__state == -1 && after == 1) fixedGear = 0; // R -> N instead of R -> 1

                if (fixedGear != after)
                    __instance.SelectedManualGear = fixedGear;

                if (QuickShiftMod.Verbose.Value)
                    QuickShiftMod.Log.Msg($"Gear {Name(__state)} -> {Name(fixedGear)}" +
                                          (fixedGear != after ? $" (game wanted {Name(after)})" : ""));
            }
            catch (Exception e)
            {
                QuickShiftMod.Log.Warning($"Neutral patch failed: {e.Message}");
            }
        }

        private static string Name(int g) => g < 0 ? "R" : g == 0 ? "N" : g.ToString();
    }

    /// <summary>
    /// VPP's Gearbox stays disengaged after a manual shift until
    /// time - lastEngagedTime >= settings.manualShiftTime. We override that setting on the
    /// player's vehicle every input tick (cheap, and survives vehicle swaps / upgrades
    /// re-initialising the settings).
    /// </summary>
    [HarmonyPatch(typeof(FunselektorFusionVPStandardInput), nameof(FunselektorFusionVPStandardInput.ApplyVehicleInput))]
    internal static class ShiftTimePatch
    {
        private static readonly HashSet<IntPtr> Seen = new();

        private static void Postfix(FunselektorFusionVPStandardInput __instance)
        {
            if (!QuickShiftMod.Enabled.Value) return;
            try
            {
                var vc = __instance.vpVehicleController;
                if (vc == null) return;

                float target = Math.Max(0f, QuickShiftMod.ShiftTime.Value);
                Apply(vc.gearbox, target, vc.name);
                var gb = vc.m_gearbox;
                if (gb != null) Apply(gb.settings, target, vc.name);
            }
            catch (Exception e)
            {
                QuickShiftMod.Log.Warning($"Shift time patch failed: {e.Message}");
            }
        }

        private static void Apply(Gearbox.Settings s, float target, string vehicle)
        {
            if (s == null) return;
            float current = s.manualShiftTime;
            if (Math.Abs(current - target) < 1e-4f) return;

            if (Seen.Add(s.Pointer) || QuickShiftMod.Verbose.Value)
                QuickShiftMod.Log.Msg($"{vehicle}: manualShiftTime {current:0.###}s -> {target:0.###}s");
            s.manualShiftTime = target;
        }
    }
}
