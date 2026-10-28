from pathlib import Path
from lupa import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]


def load_config(values=None):
    lua = LuaRuntime(unpack_returned_tuples=True)
    values = values or {}
    table = lua.table_from(values)
    lua.globals().CONFIG_VALUES = table
    lua.execute("function getcfg(name) return CONFIG_VALUES[name] end")
    cls = lua.execute((ROOT / "scripts/et_config.lua").read_text(encoding="utf-8"))
    return cls.Load(cls, lua.globals().getcfg) if False else cls.Load(lua.globals().getcfg)


def test_v050_defaults_preserve_old_balance_and_vanilla_new_stats():
    cfg = load_config()
    v = cfg["values"]
    assert v.WILLOW_HEALTH == 150
    assert v.WILLOW_HUNGER == 150
    assert v.WILLOW_SANITY == 120
    assert v.LUNAR_DAMAGE == 100
    assert v.SHADOW_DAMAGE == 100
    assert v.ETERNAL_LUNAR_GAP == 3
    assert v.ETERNAL_SHADOW_GAP == 3


def test_linked_constraints_prevent_inverted_skill_tiers():
    cfg = load_config({
        "bernie_sanity_1": .6, "bernie_sanity_2": .5,
        "bernie_heal_1": .03, "bernie_heal_2": .001,
        "lighter_consumption_1": .5, "lighter_consumption_2": .68,
        "lighter_consumption_3": .5,
        "ember_drop_boss_min": 30, "ember_drop_boss_max": 8,
    })
    v = cfg["values"]
    assert v.BERNIE_SANITY_2 >= .65
    assert v.BERNIE_HEAL_2 >= v.BERNIE_HEAL_1
    assert v.LIGHTER_CONSUMPTION_2 <= v.LIGHTER_CONSUMPTION_1
    assert v.LIGHTER_CONSUMPTION_3 <= v.LIGHTER_CONSUMPTION_2
    assert v.EMBER_DROP_BOSS_MAX == 30


def test_master_switches_are_independent():
    cfg = load_config({
        "lunar_fire_damage": False,
        "shadow_fire_damage": True,
        "ember_storage": False,
        "ember_attraction": True,
        "eternal_bernie_enabled": False,
        "eternal_burn_enabled": True,
    })
    assert cfg.flags.LUNAR_FIRE_DAMAGE is False
    assert cfg.flags.SHADOW_FIRE_DAMAGE is True
    assert cfg.flags.EMBER_STORAGE is False
    assert cfg.flags.EMBER_ATTRACTION is True
    assert cfg.flags.ETERNAL_BERNIE is False
    assert cfg.flags.ETERNAL_BURN is True


def test_multiplayer_ember_and_spellbook_defaults_and_ranges():
    cfg = load_config()
    assert cfg.flags.NATIVE_SPELLBOOK_LINK is True
    assert cfg.flags.R_SPELLBOOK_SHORTCUT is False
    assert cfg["values"].EMBER_KILL_PRIORITY_TIME == 2
    assert cfg["values"].EMBER_TRANSFER_GRACE_TIME == 2

    cfg = load_config({
        "native_spellbook_link": False,
        "r_spellbook_shortcut": False,
        "ember_kill_priority_time": 99,
        "ember_transfer_grace_time": -1,
    })
    assert cfg.flags.NATIVE_SPELLBOOK_LINK is False
    assert cfg.flags.R_SPELLBOOK_SHORTCUT is False
    assert cfg["values"].EMBER_KILL_PRIORITY_TIME == 5
    assert cfg["values"].EMBER_TRANSFER_GRACE_TIME == 0


def test_eternal_shadow_fear_defaults_and_clamp():
    cfg = load_config()
    assert cfg.flags.ETERNAL_SHADOW_FEAR is True
    assert cfg["values"].ETERNAL_SHADOW_FEAR_DURATION == 3

    cfg = load_config({
        "eternal_shadow_fear_enabled": False,
        "eternal_shadow_fear_duration": 99,
    })
    assert cfg.flags.ETERNAL_SHADOW_FEAR is False
    assert cfg["values"].ETERNAL_SHADOW_FEAR_DURATION == 8


def test_eternal_armour_break_defaults_and_clamps():
    cfg = load_config()
    assert cfg.flags.ETERNAL_ARMOR_BREAK is True
    assert cfg.flags.ETERNAL_ARMOR_BREAK_BERNIE is True
    assert cfg["values"].ETERNAL_ARMOR_BREAK_NORMAL == .30
    assert cfg["values"].ETERNAL_ARMOR_BREAK_BOSS == .15
    assert cfg["values"].ETERNAL_FIREIMMUNE_NORMAL_DAMAGE == .75
    assert cfg["values"].ETERNAL_FIREIMMUNE_BOSS_DAMAGE == .50

    cfg = load_config({
        "eternal_armor_break_normal": 9,
        "eternal_armor_break_boss": -1,
        "eternal_fireimmune_normal_damage": 5,
        "eternal_fireimmune_boss_damage": -2,
    })
    assert cfg["values"].ETERNAL_ARMOR_BREAK_NORMAL == .50
    assert cfg["values"].ETERNAL_ARMOR_BREAK_BOSS == 0
    assert cfg["values"].ETERNAL_FIREIMMUNE_NORMAL_DAMAGE == 1
    assert cfg["values"].ETERNAL_FIREIMMUNE_BOSS_DAMAGE == 0


def test_legacy_lighter_level_is_still_loaded():
    for mode in ("vanilla", "enhanced", "bright"):
        cfg = load_config({"lighter_brightness_level": mode})
        assert cfg["values"].LIGHTER_LEGACY_MODE == mode


def test_compatibility_fixes_remain_wired():
    main = (ROOT / "modmain.lua").read_text(encoding="utf-8")
    heart = (ROOT / "scripts/components/et_eternal_heart.lua").read_text(encoding="utf-8")
    stategraph = (ROOT / "scripts/features/eternal_heart/stategraph_guard.lua").read_text(encoding="utf-8")
    assert "OldValidateCharacterData, self, characterprefab, activatedskills, skillxp" in main
    assert "TUNING.EMBER_STAR_DURATION = 480 * V.EMBER_STAR_DAYS" in main
    assert 'inst:ListenForEvent("ondropped"' in main
    assert "V.BERNIE_PLANAR_DAMAGE" in main
    assert "hadfiretask = bernie.fire_thorns_task ~= nil" in heart
    assert "data.addedreflect" in heart
    assert 'snared = "pin"' in stategraph
    assert "needs_leader_compat" in main


def test_modinfo_contains_all_seven_sections_and_new_keys():
    text = (ROOT / "modinfo.lua").read_text(encoding="utf-8")
    assert text.count('Section("') >= 7
    for key in ("willow_health", "lighter_radius_1", "bernie_combat", "lunar_fire_duration", "spell_cost_lunar", "ember_kill_priority_time", "native_spellbook_link", "r_spellbook_shortcut", "eternal_shadow_fear_enabled", "eternal_shadow_fear_duration", "eternal_armor_break_enabled", "eternal_armor_break_normal", "eternal_armor_break_boss", "eternal_fireimmune_normal_damage", "eternal_fireimmune_boss_damage", "eternal_lunar_gap", "eternal_shadow_gap"):
        assert f'"{key}"' in text


def test_eternal_shadow_fear_uses_vanilla_scare_event_and_immunities():
    main = (ROOT / "modmain.lua").read_text(encoding="utf-8")
    assert "target.components.health:DoFireDamage(0, willow, false)" in main
    assert 'target:PushEvent("epicscare"' in main
    assert 'weapon:HasTag("willow_shadow_flame")' in main
    assert "not self.AOEarc" not in main
    assert 'target:HasAnyTag("epic", "player", "companion", "INLIMBO", "notarget")' in main
    assert "heart:IsActive()" in main


def test_p0_audit_contracts_are_covered():
    main = (ROOT / "modmain.lua").read_text(encoding="utf-8")
    modinfo = (ROOT / "modinfo.lua").read_text(encoding="utf-8")
    heart = (ROOT / "scripts/components/et_eternal_heart.lua").read_text(encoding="utf-8")
    routing = (ROOT / "scripts/et_ember_routing.lua").read_text(encoding="utf-8")
    stategraph = (ROOT / "scripts/features/eternal_heart/stategraph_guard.lua").read_text(encoding="utf-8")
    assert "local function IsBernieTauntable" in main
    assert 'updater:IsActivated("willow_bernieai")' in main
    assert 'target:HasTag("hostile")' in main
    assert 'startled = "fear"' in stategraph
    assert 'epicscare = "fear"' in stategraph
    assert 'self.inst:AddTag("firefrenzy")' in heart
    lifecycle = (ROOT / "scripts/core/lifecycle_guards.lua").read_text(encoding="utf-8")
    assert 'monkeycursehit' in lifecycle
    assert 'and not player:HasTag("wonkey")' in routing
    assert 'if player == nil or player:HasTag("wonkey") then return nil end' in main
    assert "lunar_fire_damage_value" in modinfo
