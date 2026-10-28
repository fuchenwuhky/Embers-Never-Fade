from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def test_core_registry_and_guard_modules_exist_and_are_used():
    patch_registry = read("scripts/core/patch_registry.lua")
    lifecycle = read("scripts/core/lifecycle_guards.lua")
    modmain = read("modmain.lua")
    heart = read("scripts/components/et_eternal_heart.lua")

    assert "function Registry.Once" in patch_registry
    assert "function Guards.BindCommonCharacterStops" in lifecycle
    assert 'require("core/patch_registry")' in modmain
    assert 'core/lifecycle_guards' in heart
    assert "LifecycleGuards.BindCommonCharacterStops" in heart


def test_feature_installers_exist_and_bootstrap_is_wired():
    stategraph_guard = read("scripts/features/eternal_heart/stategraph_guard.lua")
    shortcuts = read("scripts/features/ember_slot/shortcut_hooks.lua")
    modmain = read("modmain.lua")

    assert "function Installer.Install(cfg)" in stategraph_guard
    assert "AddStategraphPostInit(\"wilson\"" in stategraph_guard
    assert "function Installer.Install(cfg, tryOpenDedicatedEmberSpellbook)" in shortcuts
    assert "TheInput:AddKeyDownHandler(KEY_R" in shortcuts
    assert "EternalStategraphGuard.Install(CFG)" in modmain
    assert "EmberSlotShortcutHooks.Install(CFG, TryOpenDedicatedEmberSpellbook)" in modmain
