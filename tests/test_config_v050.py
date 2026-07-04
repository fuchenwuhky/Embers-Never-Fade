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


def test_modinfo_contains_all_seven_sections_and_new_keys():
    text = (ROOT / "modinfo.lua").read_text(encoding="utf-8")
    for section in ("技能树与薇洛属性", "打火机", "伯尼", "火焰与法术", "余烬", "永燃之心：消耗与本体", "永燃之心：伯尼与特效"):
        assert f'Section("{section}")' in text
    for key in ("willow_health", "lighter_radius_1", "bernie_combat", "lunar_fire_duration", "spell_cost_lunar", "eternal_lunar_gap", "eternal_shadow_gap"):
        assert f'"{key}"' in text
