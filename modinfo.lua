name = "余烬不熄：薇洛强化"
description = [[
为薇洛打造的可配置服务器强化模组。

◆ 技能树可点满，兼容暗影与月亮双修
◆ 打火机、伯尼耐久恢复且耗尽不消失
◆ 强化伯尼、燃烧、自燃术、月火与影火
◆ 余烬增产、自动吸取、无限专属储存槽
◆ 火球不引燃杂物，受控燃烧不焚毁战利品
◆ 永燃之心：持续消耗余烬的薇洛狂暴形态

所有功能均可在世界模组设置中独立开关。
]]
author = "伏辰乄"
version = "0.4.1"

icon_atlas = "modicon.xml"
icon = "modicon.tex"

api_version = 10
dst_compatible = true
dont_starve_compatible = false
reign_of_giants_compatible = false
shipwrecked_compatible = false

all_clients_require_mod = true
client_only_mod = false
server_only_mod = false
priority = 10

local ON_OFF =
{
    { description = "开启", data = true },
    { description = "关闭", data = false },
}

local function Toggle(name, label, hover, default)
    return { name = name, label = label, hover = hover, options = ON_OFF, default = default ~= false }
end

local function RangeOptions(minimum, maximum, step, suffix, displaymult)
    local options = {}
    local count = (maximum - minimum) / step
    for i = 0, count do
        local value = minimum + i * step
        local shown = value * (displaymult or 1)
        options[#options + 1] = { description = shown..(suffix or ""), data = value }
    end
    return options
end

local function NumberSetting(name, label, hover, minimum, maximum, step, default, suffix, displaymult)
    return {
        name = name,
        label = label,
        hover = hover,
        options = RangeOptions(minimum, maximum, step, suffix, displaymult),
        default = default,
    }
end

configuration_options =
{
    Toggle("skill_points", "[技能树] 技能点强化", "启用下方可配置的技能点数量。", nil),
    NumberSetting("skill_point_limit", "[技能树] 技能点数量", "启用技能点强化时可分配的技能点。", 15, 24, 1, 24),
    Toggle("dual_alignment", "[技能树] 暗影月亮双修", "解除阵营互斥并兼容双阵营效果。", nil),
    Toggle("lighter_brightness", "[打火机] 技能照明强化", "强化两个打火机照明技能的光照范围。", nil),
    {
        name = "lighter_brightness_level",
        label = "[打火机] 照明亮度档位",
        hover = "保持原版圆形范围，通过叠加光源提高实际亮度。",
        options =
        {
            { description = "原版", data = "vanilla" },
            { description = "增强补光", data = "enhanced" },
            { description = "高亮补光", data = "bright" },
        },
        default = "enhanced",
    },
    Toggle("lighter_indestructible", "[打火机] 耗尽不报废", "耐久归零后保留物品。", nil),
    Toggle("lighter_regen", "[打火机] 自动恢复耐久", "仅在薇洛物品栏内且未装备时恢复。", nil),
    {
        name = "lighter_regen_days", label = "[打火机] 回满时间",
        options = RangeOptions(.25, 5, .25, "天"),
        default = 1,
    },
    Toggle("bernie_indestructible", "[伯尼] 耗尽不报废", "阻止物品形态的伯尼因耐久耗尽消失。", nil),
    Toggle("bernie_regen_item", "[伯尼] 自动恢复耐久", "仅在薇洛物品栏内且为物品形态时恢复。", nil),
    {
        name = "bernie_regen_days", label = "[伯尼] 回满时间",
        options = RangeOptions(.5, 10, .5, "天"),
        default = 2,
    },
    Toggle("bernie_low_health", "[伯尼] 薇洛低血量变大", "薇洛生命低于配置阈值时伯尼也会变大。", nil),
    NumberSetting("bernie_low_health_threshold", "[伯尼] 低血量阈值", "薇洛生命不高于该比例时伯尼变大。", .10, .60, .05, .30, "%", 100),
    Toggle("bernie_sanity", "[伯尼] 理智阈值强化", "使用下方配置的两档理智阈值。", nil),
    NumberSetting("bernie_sanity_1", "[伯尼] 理智阈值Ⅰ", "第一级理智触发阈值。", .20, .60, .05, .40, "%", 100),
    NumberSetting("bernie_sanity_2", "[伯尼] 理智阈值Ⅱ", "第二级阈值会自动保证高于第一级。", .40, .90, .05, .70, "%", 100),
    Toggle("bernie_heal", "[伯尼] 修补强化", "使用下方配置的两档生命恢复。", nil),
    NumberSetting("bernie_heal_1", "[伯尼] 修补Ⅰ", "每秒恢复最大生命比例。", .005, .05, .005, .01, "%/秒", 100),
    NumberSetting("bernie_heal_2", "[伯尼] 修补Ⅱ", "自动保证不低于修补Ⅰ。", .01, .10, .005, .03, "%/秒", 100),
    Toggle("controlled_burn_damage", "[火焰] 燃烧伤害强化", "使用下方配置的受控燃烧伤害倍率。", nil),
    NumberSetting("controlled_burn_multiplier", "[火焰] 燃烧伤害倍率", "受控燃烧的伤害倍率。", 1, 5, .5, 3, "倍"),
    Toggle("controlled_burn_loot", "[火焰] 不焚烧战利品", "薇洛受控燃烧产生的战利品不会闷烧。", nil),
    Toggle("fireball_safe", "[火球] 不引燃周围物品", "移除火球余火的传播引燃能力，保留光照与温度。", nil),
    Toggle("fire_burst_range", "[自燃术] 范围强化", "使用下方配置的自燃术作用半径。", nil),
    NumberSetting("fire_burst_radius", "[自燃术] 作用半径", "自燃术搜索目标的半径。", 5, 20, 1, 13),
    Toggle("shadow_fire_damage", "[影火] 伤害与冷却强化", "每条影火100普通+130位面伤害，冷却由档位决定。", nil),
    NumberSetting("shadow_fire_damage_value", "[影火] 普通伤害", "每条影火造成的普通伤害。", 20, 200, 10, 100),
    NumberSetting("shadow_fire_planar_damage", "[影火] 位面伤害", "每条影火造成的位面伤害。", 0, 250, 10, 130),
    Toggle("lunar_fire_damage", "[月火] 伤害与冷却强化", "每秒100普通+130位面伤害，冷却由档位决定。", nil),
    NumberSetting("lunar_fire_damage_value", "[月火] 普通伤害/秒", "月火每秒造成的普通伤害。", 20, 200, 10, 100),
    NumberSetting("lunar_fire_planar_damage", "[月火] 位面伤害/秒", "月火每秒造成的位面伤害。", 0, 250, 10, 130),
    NumberSetting("shadow_fire_cooldown", "[影火] 常态冷却", "永燃之心外的冷却时间。", 4, 13, 1, 5, "秒"),
    NumberSetting("lunar_fire_cooldown", "[月火] 常态冷却", "永燃之心外的冷却时间。", 4, 13, 1, 5, "秒"),
    Toggle("ember_drops", "[余烬] 掉落量强化", "普通2、大型4、Boss随机10-11。", nil),
    NumberSetting("ember_drop_normal", "[余烬] 普通掉落", "普通生物掉落数量。", 1, 5, 1, 2),
    NumberSetting("ember_drop_large", "[余烬] 大型掉落", "大型生物掉落数量。", 2, 10, 1, 4),
    NumberSetting("ember_drop_boss_min", "[余烬] Boss最低掉落", "Boss随机掉落的最低值。", 5, 30, 1, 10),
    NumberSetting("ember_drop_boss_max", "[余烬] Boss最高掉落", "自动保证不低于最低值。", 5, 30, 1, 11),
    Toggle("spell_kill_embers", "[余烬] 月火影火击杀掉落", "让月火和影火击杀也可生成余烬。", nil),
    Toggle("ember_storage", "[余烬] 专属无限储存槽", "启用独立物品栏槽、无限储存及法术消耗兼容。", nil),
    Toggle("ember_attraction", "[余烬] 自动吸取", "开启专属槽时吸入无限储存；关闭专属槽时吸入薇洛普通物品栏。", nil),
    Toggle("eternal_heart", "[永燃之心] 狂暴模式", "将火焰狂热改造成消耗30余烬和50理智开启、持续消耗余烬的永燃状态。", nil),
    NumberSetting("eternal_start_embers", "[永燃] 开启余烬", "开启永燃之心时消耗的余烬。", 5, 100, 5, 30),
    NumberSetting("eternal_start_sanity", "[永燃] 开启理智", "开启永燃之心时消耗的理智。", 0, 100, 5, 50),
    NumberSetting("eternal_phase1_time", "[永燃] 第一阶段时间", "之后进入更高余烬消耗与强化特效。", 10, 120, 10, 30, "秒"),
    NumberSetting("eternal_phase1_drain", "[永燃] 第一阶段余烬", "第一阶段每秒消耗；0表示该阶段不消耗。", 0, 5, 1, 1, "/秒"),
    NumberSetting("eternal_phase2_drain", "[永燃] 第二阶段余烬", "第二阶段每秒消耗。", 1, 10, 1, 2, "/秒"),
    NumberSetting("eternal_speed_bonus", "[永燃] 薇洛移速加成", "永燃期间的移动速度加成。", 0, .50, .05, .25, "%", 100),
    NumberSetting("eternal_temperature", "[永燃] 维持体温", "永燃期间维持的体温。", 20, 50, 5, 35, "℃"),
    NumberSetting("eternal_spell_gap", "[永燃] 法术空窗", "月火、影火实际结束后的空窗。", 1, 10, 1, 3, "秒"),
    NumberSetting("eternal_lunar_coldness", "[永燃] 月火寒冷值", "月火每秒附加的寒冷积累；0表示关闭。", 0, 5, .5, 1),
    NumberSetting("eternal_fallback_damage", "[永燃] 火免目标伤害", "兼容火焰每秒造成的火焰伤害。", 0, 50, 5, 15, "/秒"),
    NumberSetting("eternal_bernie_damage", "[永燃伯尼] 伤害加成", "伯尼伤害加成。", 0, 1, .1, .3, "%", 100),
    NumberSetting("eternal_bernie_speed", "[永燃伯尼] 移速加成", "伯尼移动速度加成。", 0, .5, .05, .2, "%", 100),
    NumberSetting("eternal_bernie_attack_speed", "[永燃伯尼] 攻速加成", "伯尼攻击速度加成。", 0, .5, .05, .2, "%", 100),
    NumberSetting("eternal_bernie_heal", "[永燃伯尼] 生命恢复", "每秒恢复最大生命比例。", 0, .10, .01, .05, "%/秒", 100),
    NumberSetting("eternal_bernie_taunt_period", "[永燃伯尼] 嘲讽间隔", "强化嘲讽的检查间隔。", .5, 5, .5, 1, "秒"),
    NumberSetting("eternal_bernie_taunt_radius", "[永燃伯尼] 嘲讽半径", "强化嘲讽的搜索半径。", 6, 20, 2, 16),
    NumberSetting("eternal_bernie_reflect", "[永燃伯尼] 燃烧反伤", "伯尼燃烧时的反伤。", 0, 150, 10, 50),
    {
        name = "ember_absorb_range", label = "[余烬] 自动吸取范围",
        options = RangeOptions(5, 40, 5),
        default = 20,
    },
}
