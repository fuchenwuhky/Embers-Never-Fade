local M = {}

local function clamp(value, minimum, maximum)
    value = tonumber(value)
    if value == nil then return minimum end
    return math.max(minimum, math.min(maximum, value))
end

function M.Load(get)
    local function enabled(name, default)
        local value = get(name)
        if value == nil then return default ~= false end
        return value ~= false
    end
    local function number(name, default, minimum, maximum)
        local value = get(name)
        if value == nil then value = default end
        return clamp(value, minimum, maximum)
    end

    local flags = {
        SKILL_POINTS = enabled("skill_points"), DUAL_ALIGNMENT = enabled("dual_alignment"),
        WILLOW_STATS = enabled("willow_stats"),
        LIGHTER_BRIGHTNESS = enabled("lighter_brightness"),
        LIGHTER_CONSUMPTION = enabled("lighter_consumption"),
        LIGHTER_INDESTRUCTIBLE = enabled("lighter_indestructible"), LIGHTER_REGEN = enabled("lighter_regen"),
        BERNIE_INDESTRUCTIBLE = enabled("bernie_indestructible"), BERNIE_REGEN_ITEM = enabled("bernie_regen_item"),
        BERNIE_LOW_HEALTH = enabled("bernie_low_health"), BERNIE_SANITY = enabled("bernie_sanity"),
        BERNIE_HEAL = enabled("bernie_heal"), BERNIE_COMBAT = enabled("bernie_combat"), BERNIE_AI = enabled("bernie_ai"),
        CONTROLLED_BURN_DAMAGE = enabled("controlled_burn_damage"), CONTROLLED_BURN_LOOT = enabled("controlled_burn_loot"),
        FIREBALL_SAFE = enabled("fireball_safe"), FIRE_BURST_RANGE = enabled("fire_burst_range"),
        SHADOW_FIRE_DAMAGE = enabled("shadow_fire_damage"), LUNAR_FIRE_DAMAGE = enabled("lunar_fire_damage"),
        SPELL_COSTS = enabled("spell_costs"),
        EMBER_DROPS = enabled("ember_drops"), SPELL_KILL_EMBERS = enabled("spell_kill_embers"),
        EMBER_STORAGE = enabled("ember_storage"), EMBER_ATTRACTION = enabled("ember_attraction"),
        NATIVE_SPELLBOOK_LINK = enabled("native_spellbook_link", true),
        R_SPELLBOOK_SHORTCUT = enabled("r_spellbook_shortcut", false),
        ETERNAL_HEART = enabled("eternal_heart"),
        ETERNAL_TEMPERATURE = enabled("eternal_temperature_enabled"),
        ETERNAL_SLEEP_IMMUNITY = enabled("eternal_sleep_immunity"),
        ETERNAL_FREEZE_IMMUNITY = enabled("eternal_freeze_immunity"),
        ETERNAL_PIN_IMMUNITY = enabled("eternal_pin_immunity"),
        ETERNAL_HITSTUN_IMMUNITY = enabled("eternal_hitstun_immunity"),
        ETERNAL_BURN = enabled("eternal_burn_enabled"),
        ETERNAL_SHADOW_FEAR = enabled("eternal_shadow_fear_enabled"),
        ETERNAL_LUNAR_COLD = enabled("eternal_lunar_cold_enabled"),
        ETERNAL_COMPAT_DAMAGE = enabled("eternal_compat_damage_enabled"),
        ETERNAL_ARMOR_BREAK = enabled("eternal_armor_break_enabled"),
        ETERNAL_ARMOR_BREAK_BERNIE = enabled("eternal_armor_break_bernie"),
        ETERNAL_ARMOR_BREAK_LUNAR = enabled("eternal_armor_break_lunar"),
        ETERNAL_ARMOR_BREAK_SHADOW = enabled("eternal_armor_break_shadow"),
        ETERNAL_BERNIE = enabled("eternal_bernie_enabled"),
        ETERNAL_BERNIE_TAUNT = enabled("eternal_bernie_taunt_enabled"),
        ETERNAL_BERNIE_FIRE = enabled("eternal_bernie_fire_enabled"),
        ETERNAL_FX = enabled("eternal_fx_enabled"),
        ETERNAL_PHASE2_FX = enabled("eternal_phase2_fx_enabled"),
    }

    local v = {
        SKILL_POINT_LIMIT = number("skill_point_limit", 24, 15, 24),
        WILLOW_HEALTH = number("willow_health", 150, 150, 300),
        WILLOW_HUNGER = number("willow_hunger", 150, 150, 300),
        WILLOW_SANITY = number("willow_sanity", 120, 120, 240),
        LIGHTER_REGEN_DAYS = number("lighter_regen_days", 1, .25, 5),
        LIGHTER_RADIUS_1 = number("lighter_radius_1", 5, 2.5, 6),
        LIGHTER_RADIUS_2 = number("lighter_radius_2", 6, 4, 7),
        LIGHTER_INTENSITY = number("lighter_intensity", .9, .75, .95),
        LIGHTER_FALLOFF = number("lighter_falloff", .25, .2, .5),
        -- Removed from the 0.5.0 UI, but still read so existing 0.4.1
        -- modoverrides keep their vanilla/enhanced/bright rendering choice.
        LIGHTER_LEGACY_MODE = get("lighter_brightness_level"),
        LIGHTER_CONSUMPTION_1 = number("lighter_consumption_1", .84, .5, .84),
        LIGHTER_CONSUMPTION_2 = number("lighter_consumption_2", .68, .35, .68),
        LIGHTER_CONSUMPTION_3 = number("lighter_consumption_3", .5, .25, .5),
        BERNIE_REGEN_DAYS = number("bernie_regen_days", 2, .5, 10),
        BERNIE_LOW_HEALTH_THRESHOLD = number("bernie_low_health_threshold", .30, .10, .60),
        BERNIE_SANITY_1 = number("bernie_sanity_1", .40, .30, .60),
        BERNIE_SANITY_2 = number("bernie_sanity_2", .70, .50, .90),
        BERNIE_HEAL_1 = number("bernie_heal_1", .01, .0005, .03),
        BERNIE_HEAL_2 = number("bernie_heal_2", .03, .001, .05),
        BERNIE_HEAL_MODE = get("bernie_heal_mode") or "percent",
        BERNIE_HEALTH = number("bernie_health", 2000, 2000, 4000),
        BERNIE_DAMAGE = number("bernie_damage", 50, 50, 100),
        BERNIE_ATTACK_PERIOD = number("bernie_attack_period", 2, 1, 2),
        BERNIE_PLANAR_DAMAGE = number("bernie_planar_damage", 5, 5, 25),
        BERNIE_PLANAR_DEFENCE = number("bernie_planar_defence", 15, 15, 40),
        BERNIE_TAUNT_RADIUS = number("bernie_taunt_radius", 16, 16, 24),
        BERNIE_TAUNT_PERIOD = number("bernie_taunt_period", 2, .5, 2),
        BERNIE_HEALTH_MULT_1 = number("bernie_health_mult_1", 1.15, 1.15, 1.5),
        BERNIE_HEALTH_MULT_2 = number("bernie_health_mult_2", 1.30, 1.30, 2),
        BERNIE_SPEED_MULT_1 = number("bernie_speed_mult_1", 1.15, 1.15, 1.5),
        BERNIE_SPEED_MULT_2 = number("bernie_speed_mult_2", 1.30, 1.30, 2),
        CONTROLLED_BURN_MULTIPLIER = number("controlled_burn_multiplier", 3, 1.5, 5),
        FIRE_BURST_RADIUS = number("fire_burst_radius", 13, 10, 20),
        LUNAR_DAMAGE = number("lunar_fire_damage_value", 100, 20, 200),
        LUNAR_PLANAR = number("lunar_fire_planar_damage", 130, 30, 250),
        LUNAR_COOLDOWN = number("lunar_fire_cooldown", 5, 4, 13),
        LUNAR_DURATION = number("lunar_fire_duration", 5, 5, 10),
        SHADOW_DAMAGE = number("shadow_fire_damage_value", 100, 60, 200),
        SHADOW_PLANAR = number("shadow_fire_planar_damage", 130, 90, 250),
        SHADOW_COOLDOWN = number("shadow_fire_cooldown", 5, 4, 8),
        SPELL_COST_THROW = 1,
        SPELL_COST_BURST = number("spell_cost_burst", 4, 1, 4),
        SPELL_COST_BALL = number("spell_cost_ball", 2, 1, 2),
        SPELL_COST_LUNAR = number("spell_cost_lunar", 5, 1, 5),
        SPELL_COST_SHADOW = number("spell_cost_shadow", 5, 1, 5),
        EMBER_STAR_DAYS = number("ember_star_days", 1, 1, 2),
        EMBER_DROP_NORMAL = number("ember_drop_normal", 2, 1, 5),
        EMBER_DROP_LARGE = number("ember_drop_large", 4, 3, 10),
        EMBER_DROP_BOSS_MIN = number("ember_drop_boss_min", 10, 7, 30),
        EMBER_DROP_BOSS_MAX = number("ember_drop_boss_max", 11, 8, 30),
        EMBER_ABSORB_RANGE = number("ember_absorb_range", 20, 5, 40),
        EMBER_KILL_PRIORITY_TIME = number("ember_kill_priority_time", 2, 0, 5),
        EMBER_TRANSFER_GRACE_TIME = number("ember_transfer_grace_time", 2, 0, 5),
        ETERNAL_START_EMBERS = number("eternal_start_embers", 30, 5, 100),
        ETERNAL_START_SANITY = number("eternal_start_sanity", 50, 0, 100),
        ETERNAL_PHASE1_TIME = number("eternal_phase1_time", 30, 10, 120),
        ETERNAL_PHASE1_DRAIN = number("eternal_phase1_drain", 1, 0, 5),
        ETERNAL_PHASE2_DRAIN = number("eternal_phase2_drain", 2, 0, 10),
        ETERNAL_SPEED_BONUS = number("eternal_speed_bonus", .25, 0, .50),
        ETERNAL_TEMPERATURE = number("eternal_temperature", 35, 20, 50),
        ETERNAL_LUNAR_GAP = number("eternal_lunar_gap", get("eternal_spell_gap") or 3, 1, 10),
        ETERNAL_SHADOW_GAP = number("eternal_shadow_gap", get("eternal_spell_gap") or 3, 1, 10),
        ETERNAL_LUNAR_COLDNESS = number("eternal_lunar_coldness", 1, 0, 5),
        ETERNAL_SHADOW_FEAR_DURATION = number("eternal_shadow_fear_duration", 3, 1, 8),
        ETERNAL_FALLBACK_DAMAGE = number("eternal_fallback_damage", 15, 0, 50),
        ETERNAL_ARMOR_BREAK_NORMAL = number("eternal_armor_break_normal", .30, 0, .50),
        ETERNAL_ARMOR_BREAK_BOSS = number("eternal_armor_break_boss", .15, 0, .30),
        ETERNAL_FIREIMMUNE_NORMAL_DAMAGE = number("eternal_fireimmune_normal_damage", .75, 0, 1),
        ETERNAL_FIREIMMUNE_BOSS_DAMAGE = number("eternal_fireimmune_boss_damage", .50, 0, 1),
        ETERNAL_BERNIE_DAMAGE = number("eternal_bernie_damage", .30, 0, 1),
        ETERNAL_BERNIE_SPEED = number("eternal_bernie_speed", .20, 0, .50),
        ETERNAL_BERNIE_ATTACK_SPEED = number("eternal_bernie_attack_speed", .20, 0, .50),
        ETERNAL_BERNIE_HEAL = number("eternal_bernie_heal", .05, 0, .10),
        ETERNAL_BERNIE_TAUNT_PERIOD = number("eternal_bernie_taunt_period", 1, .5, 5),
        ETERNAL_BERNIE_TAUNT_RADIUS = number("eternal_bernie_taunt_radius", 16, 6, 20),
        ETERNAL_BERNIE_REFLECT = number("eternal_bernie_reflect", 50, 50, 150),
    }

    v.BERNIE_SANITY_2 = math.max(v.BERNIE_SANITY_1 + .05, v.BERNIE_SANITY_2)
    v.BERNIE_HEAL_2 = math.max(v.BERNIE_HEAL_1, v.BERNIE_HEAL_2)
    v.BERNIE_HEALTH_MULT_2 = math.max(v.BERNIE_HEALTH_MULT_1, v.BERNIE_HEALTH_MULT_2)
    v.BERNIE_SPEED_MULT_2 = math.max(v.BERNIE_SPEED_MULT_1, v.BERNIE_SPEED_MULT_2)
    v.LIGHTER_CONSUMPTION_2 = math.min(v.LIGHTER_CONSUMPTION_1, v.LIGHTER_CONSUMPTION_2)
    v.LIGHTER_CONSUMPTION_3 = math.min(v.LIGHTER_CONSUMPTION_2, v.LIGHTER_CONSUMPTION_3)
    v.EMBER_DROP_BOSS_MAX = math.max(v.EMBER_DROP_BOSS_MIN, v.EMBER_DROP_BOSS_MAX)
    return { flags = flags, values = v }
end

return M
