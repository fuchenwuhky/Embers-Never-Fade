from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def test_slot_is_backed_by_a_real_container_replica():
    widget = read("scripts/widgets/etemberslot.lua")
    prefab = read("scripts/prefabs/et_ember_pouch.lua")
    assert "Class(InvSlot" in widget
    assert "container:GetItemInSlot(1)" in widget
    assert 'AddComponent("container")' in prefab
    assert 'WidgetSetup("et_ember_pouch")' in prefab
    assert "numslots = 1" in prefab
    assert "EnableInfiniteStackSize(true)" in prefab
    assert "container.IsOpenedBy" in prefab
    assert 'item.prefab == "willow_ember"' in prefab


def test_fake_slot_rpc_and_proxy_paths_are_not_registered():
    main = read("modmain.lua")
    assert 'AddModRPCHandler(modname, "withdraw_ember"' not in main
    assert 'AddModRPCHandler(modname, "deposit_ember"' not in main
    assert 'AddModRPCHandler(modname, "fuel_lighter"' not in main
    assert "EnsureLinkedSpellBookFn" not in main


def test_spellbook_shortcuts_use_the_native_command_wheel_path():
    main = read("modmain.lua")
    shortcuts = read("scripts/features/ember_slot/shortcut_hooks.lua")
    assert "getlinkedspellbookfn" in main
    assert "EmberSlotShortcutHooks.Install(CFG, TryOpenDedicatedEmberSpellbook)" in main
    assert "DoCharacterCommandWheelButton" in shortcuts
    assert "PlayerController._et_ember_spellbook_shortcut_patched" in shortcuts
    assert "TryOpenDedicatedEmberSpellbook" in main
    assert "_G.BufferedAction(player, nil, _G.ACTIONS.USESPELLBOOK, ember)" in main
    assert "controller:DoAction(action)" in main
    assert "TheInput:AddKeyDownHandler(KEY_R" in shortcuts
    assert "SendModRPCToServer" not in main


def test_r_shortcut_does_not_trigger_strict_mode_on_dedicated_servers():
    # AddKeyDownHandler is NOT a global -- it is a method on the Input
    # component (scripts/input.lua: Input:AddKeyDownHandler), so it must be
    # called as TheInput:AddKeyDownHandler(...). A bare AddKeyDownHandler(...)
    # call is a nil global and crashes mod load. The dedicated-server guard
    # must come first so the name is never touched on dedicated servers
    # (strict.lua's __index on _G would otherwise raise "is not declared").
    shortcuts = read("scripts/features/ember_slot/shortcut_hooks.lua")
    block = shortcuts.split("if cfg.R_SPELLBOOK_SHORTCUT", 1)[1]
    block = block.split("\nend\n", 1)[0]
    head = block.split("AddKeyDownHandler(")[0]
    assert "not TheNet:IsDedicated()" in head
    assert "rawget" not in block
    assert "_G.AddKeyDownHandler" not in block
    # The bare call form (AddKeyDownHandler at line start) is a nil global and
    # crashes mod load; the method form _G.TheInput:AddKeyDownHandler is required.
    assert "\n    AddKeyDownHandler(_G.KEY_R" not in block
    assert "TheInput:AddKeyDownHandler(KEY_R" in block


def test_controller_navigation_uses_the_real_slot_widget():
    main = read("modmain.lua")
    assert "GetInventoryLists" in main
    assert "et_ember_list" in main
    assert "pouch.replica.container" in main


def test_storage_is_prioritized_for_spell_costs():
    main = read("modmain.lua")
    assert "local function ConsumeEmbers" in main
    assert "storage:Consume(fromstorage)" in main
    assert 'ConsumeByName("willow_ember", left)' in main
    assert "NOT_ENOUGH_EMBERS" in main


def test_old_reservoir_is_migration_only():
    migration = read("scripts/components/et_ember_reservoir.lua")
    assert "function Migration:OnLoad" in migration
    assert "function Migration:OnSave" not in migration
    assert 'SpawnPrefab("willow_ember")' in migration


def test_attraction_is_independent_from_storage():
    main = read("modmain.lua")
    assert "owner.components.et_ember_storage" in main
    assert "storage:GiveItem(inst)" in main
    assert "owner.components.inventory:GiveItem(inst)" in main


def test_vanilla_pocket_only_rule_is_bypassed_only_for_the_pouch():
    main = read("modmain.lua")
    assert 'self.inst:HasTag("et_ember_pouch")' in main
    assert "PouchCanTake(self, item, slot)" in main
    assert 'item.prefab ~= "willow_ember"' in main


def test_unslotted_pickups_prioritize_storage_but_manual_slots_remain_free():
    main = read("modmain.lua")
    assert 'slot == nil and self.inst.prefab == "willow"' in main
    assert "storage:GiveItem(item)" in main
    assert "OldGiveItem(self, item, slot" in main


def test_pouch_put_event_uses_willow_without_changing_real_owner():
    main = read("modmain.lua")
    assert "InventoryItem._et_ember_pouch_put_patch" in main
    assert 'owner:HasTag("et_ember_pouch")' in main
    assert "self:SetOwner(owner)" in main
    assert "local canroute = willow ~= nil and willow.prefab == \"willow\"" in main
    assert "if canroute then" in main
    assert 'self.inst:PushEvent("onputininventory", willow)' in main
    assert "if canroute and self.inst.replica.inventoryitem ~= nil then" in main
    assert "willow.components.skilltreeupdater ~= nil" in main


def test_pouch_classified_is_routed_without_opening_duplicate_ui():
    storage = read("scripts/components/et_ember_storage.lua")
    classified = read("scripts/prefabs/et_ember_classified.lua")
    pouch = read("scripts/prefabs/et_ember_pouch.lua")
    assert "container.classified.Network:SetClassifiedTarget(self.inst)" in storage
    assert "container.opener = inst" in classified
    assert "container._isopen = true" in classified
    assert "OpenContainer" not in classified
    assert "local inventoryitem = inst.components.inventoryitem" in pouch
    assert "and inventoryitem ~= nil" in pouch


def test_pouch_detach_does_not_assert_on_nil_fn_during_shard_travel():
    # Vanilla container_replica:DetachOpener calls
    # RemoveEventCallback("onremove", self.ondetachopener, self.opener), and
    # entityscript:RemoveEventCallback asserts that fn is a function. The pouch
    # sets opener manually (no AttachOpener), so it MUST also mirror
    # AttachOpener's ondetachopener wiring or cave travel asserts on a nil fn.
    classified = read("scripts/prefabs/et_ember_classified.lua")
    assert "container.ondetachopener = function() container:DetachOpener() end" in classified
    assert 'pouch:ListenForEvent("onremove", container.ondetachopener, inst)' in classified
    assert "container.opener ~= inst" in classified


def test_prefilled_pouch_refreshes_after_hud_creation():
    main = read("modmain.lua")
    assert "Existing saves can deliver" in main
    assert "{ 0, .1, .35, 1 }" in main
    assert "invbar.et_ember_slot:RefreshTile()" in main
    widget = read("scripts/widgets/etemberslot.lua")
    assert "ItemTile.sSetImageFromItem(tile.image, item)" in widget
    assert 'tile.image:SetTexture(EMBER_ATLAS, EMBER_IMAGE)' in widget
    assert 'EMBER_IMAGE = "willow_ember.tex"' in widget
    assert "self.et_fallback_icon" in widget


def test_shard_travel_uses_component_count_as_the_only_persistent_copy():
    storage = read("scripts/components/et_ember_storage.lua")
    main = read("modmain.lua")
    assert "self.last_count" in storage
    assert "item.persists = false" in storage
    assert "self.inst.persists = true" in main
    savebody = storage.split("function EmberStorage:OnSave()", 1)[1].split(
        "function EmberStorage:OnLoad", 1
    )[0]
    assert "EnsurePouch" not in savebody
    assert "SpawnPrefab" not in savebody


def test_classified_retries_binding_after_shard_hud_rebuild():
    classified = read("scripts/prefabs/et_ember_classified.lua")
    assert "local function RetryAttach" in classified
    assert "DoPeriodicTask(.1" in classified
    assert "attempts >= 50" in classified
    assert "inst:DoTaskInTime(0, RetryAttach)" in classified
