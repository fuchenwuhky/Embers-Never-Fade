name = "余烬不熄：薇洛强化"
description = [[
为薇洛打造的可配置服务器强化模组。

◆ 技能树、角色属性与双阵营
◆ 打火机、伯尼、月火与影火细分配置
◆ 余烬循环、原生专属槽与自动吸取
◆ 永燃之心及其控制、火焰、伯尼和特效独立开关

0.5.0：配置系统全面解耦。]]
author = "伏辰乄"
version = "0.5.0"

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

local ON_OFF = {
    { description = "开启", data = true },
    { description = "关闭", data = false },
}
local function Toggle(name, label, hover, default)
    return { name=name, label=label, hover=hover, options=ON_OFF, default=default ~= false }
end
local function Round(value, scale)
    local scaled = value * scale + .5
    return (scaled - scaled % 1) / scale
end
local function Options(minimum, maximum, step, suffix, mult, reverse)
    local rawcount = (maximum - minimum) / step + .5
    local out, count = {}, rawcount - rawcount % 1
    for i=0,count do
        local n = reverse and (maximum - i * step) or (minimum + i * step)
        n = Round(n, 1000000)
        local shown = n * (mult or 1)
        local integer = shown - shown % 1
        local text = integer == shown and integer or Round(shown, 100)
        out[#out+1] = { description=text..(suffix or ""), data=n }
    end
    return out
end
local function Num(name,label,hover,min,max,step,default,suffix,mult,reverse)
    return {name=name,label=label,hover=hover,options=Options(min,max,step,suffix,mult,reverse),default=default}
end
local function Choice(name,label,hover,options,default)
    return {name=name,label=label,hover=hover,options=options,default=default}
end
local function Section(label)
    return {name="section_"..label,label="━━ "..label.." ━━",options={{description="",data=0}},default=0}
end

configuration_options = {
    Section("永燃之心：灼甲与火免"),
    Toggle("eternal_armor_break_enabled", "永燃灼甲", "永燃目标受到薇洛体系攻击时降低有效抗性，不放大全队伤害。", true),
    Num("eternal_armor_break_normal", "普通目标破甲", "0到50%；仅在永燃期间生效。",0,.5,.05,.3,"%",100),
    Num("eternal_armor_break_boss", "Boss破甲", "0到30%；不绕过无敌、锁血和阶段机制。",0,.3,.05,.15,"%",100),
    Num("eternal_fireimmune_normal_damage", "火免目标伤害", "普通火免目标承受的兼容伤害比例。",0,1,.05,.75,"%",100),
    Num("eternal_fireimmune_boss_damage", "火免Boss伤害", "龙蝇等火免Boss承受的兼容伤害比例。",0,1,.05,.5,"%",100),
    Toggle("eternal_armor_break_bernie", "灼甲影响伯尼", "伯尼攻击可享受永燃灼甲。", true),
    Toggle("eternal_armor_break_lunar", "灼甲影响月火", "月火普通伤害可享受永燃灼甲。", true),
    Toggle("eternal_armor_break_shadow", "灼甲影响影火", "影火普通伤害可享受永燃灼甲。", true),
    Section("技能树与薇洛属性"),
    Toggle("skill_points", "技能点强化", "启用可配置技能点。", true),
    Num("skill_point_limit", "技能点数量", "原版最多15；强化最多24。",15,24,1,24),
    Toggle("dual_alignment", "暗影/月亮双修", "解除阵营互斥，保留Boss进度要求。", true),
    Toggle("willow_stats", "薇洛基础属性", "启用下方生命、饥饿和理智设置。", true),
    Num("willow_health", "最大生命", "原版150。",150,300,25,150),
    Num("willow_hunger", "最大饥饿", "原版150。",150,300,25,150),
    Num("willow_sanity", "最大理智", "原版120。",120,240,20,120),

    Section("打火机"),
    Toggle("lighter_brightness", "照明强化", "启用两级技能的独立补光参数。", true),
    Num("lighter_radius_1", "照明技能Ⅰ半径", "原版2.5；安全最大6。",2.5,6,.5,5),
    Num("lighter_radius_2", "照明技能Ⅱ半径", "原版4；安全最大7。",4,7,.5,6),
    Num("lighter_intensity", "补光强度", "原版0.75；最大0.95。",.75,.95,.05,.9),
    Num("lighter_falloff", "补光衰减", "越低照射越宽；原版0.5。",.2,.5,.05,.25,nil,nil,true),
    Toggle("lighter_consumption", "燃料消耗技能", "启用三个技能等级的独立倍率。", true),
    Num("lighter_consumption_1", "节约燃料Ⅰ", "原版0.84；越低越省。",.5,.84,.01,.84,nil,nil,true),
    Num("lighter_consumption_2", "节约燃料Ⅱ", "原版0.68；自动不弱于Ⅰ。",.35,.68,.01,.68,nil,nil,true),
    Num("lighter_consumption_3", "节约燃料Ⅲ", "原版0.5；自动不弱于Ⅱ。",.25,.5,.01,.5,nil,nil,true),
    Toggle("lighter_indestructible", "耗尽不消失", "耐久归零后进入不可用状态。", true),
    Toggle("lighter_regen", "自动恢复耐久", "仅在薇洛物品栏且未装备时恢复。", true),
    Num("lighter_regen_days", "回满时间", "越短越强。",.25,5,.25,1,"天"),

    Section("伯尼"),
    Toggle("bernie_indestructible", "耗尽不消失", "防止物品形态伯尼报废。", true),
    Toggle("bernie_regen_item", "物品耐久恢复", "仅随身携带时恢复。", true),
    Num("bernie_regen_days", "物品回满时间", "越短越强。",.5,10,.5,2,"天"),
    Toggle("bernie_low_health", "低生命触发变大", "薇洛低生命时激活伯尼。", true),
    Num("bernie_low_health_threshold", "低生命阈值", "10%到60%。",.1,.6,.05,.3,"%",100),
    Toggle("bernie_sanity", "理智阈值强化", "启用两档阈值。", true),
    Num("bernie_sanity_1", "理智阈值Ⅰ", "原版30%。",.3,.6,.05,.4,"%",100),
    Num("bernie_sanity_2", "理智阈值Ⅱ", "原版50%；自动高于Ⅰ。",.5,.9,.05,.7,"%",100),
    Toggle("bernie_heal", "伯尼治疗强化", "启用治疗模式和两档数值。", true),
    Choice("bernie_heal_mode","治疗模式","原版固定点数或最大生命百分比。",{{description="原版固定值",data="fixed"},{description="百分比",data="percent"}},"percent"),
    Num("bernie_heal_1", "治疗Ⅰ", "百分比模式每秒恢复。",.0005,.03,.0005,.01,"%",100),
    Num("bernie_heal_2", "治疗Ⅱ", "自动不低于Ⅰ。",.001,.05,.001,.03,"%",100),
    Toggle("bernie_combat", "基础战斗属性", "启用生命、伤害、攻速和位面属性。", true),
    Num("bernie_health", "基础生命", "原版2000。",2000,4000,250,2000),
    Num("bernie_damage", "基础伤害", "原版50。",50,100,5,50),
    Num("bernie_attack_period", "攻击间隔", "原版2秒；越低越快。",1,2,.1,2,"秒",nil,true),
    Num("bernie_planar_damage", "位面伤害", "原版5。",5,25,5,5),
    Num("bernie_planar_defence", "位面防御", "原版15。",15,40,5,15),
    Toggle("bernie_ai", "AI与技能倍率", "启用嘲讽和技能倍率配置。", true),
    Num("bernie_taunt_radius", "嘲讽半径", "原版16。",16,24,2,16),
    Num("bernie_taunt_period", "嘲讽周期", "原版2秒；越低越频繁。",.5,2,.5,2,"秒",nil,true),
    Num("bernie_health_mult_1", "生命技能Ⅰ倍率", "原版1.15。",1.15,1.5,.05,1.15,"倍"),
    Num("bernie_health_mult_2", "生命技能Ⅱ倍率", "原版1.3。",1.3,2,.1,1.3,"倍"),
    Num("bernie_speed_mult_1", "速度技能Ⅰ倍率", "原版1.15。",1.15,1.5,.05,1.15,"倍"),
    Num("bernie_speed_mult_2", "速度技能Ⅱ倍率", "原版1.3。",1.3,2,.1,1.3,"倍"),

    Section("火焰与法术"),
    Toggle("controlled_burn_damage", "燃烧伤害强化", "启用受控燃烧倍率。", true),
    Num("controlled_burn_multiplier", "燃烧伤害倍率", "原版1.5倍。",1.5,5,.5,3,"倍"),
    Toggle("controlled_burn_loot", "战利品防焚毁", "受控燃烧战利品不会继续燃烧。", true),
    Toggle("fireball_safe", "火球不引燃物品", "移除火球余火的传播点燃。", true),
    Num("ember_star_days", "火球余火持续", "原版1天。",1,2,.25,1,"天"),
    Toggle("fire_burst_range", "自燃术范围强化", "启用可调半径。", true),
    Num("fire_burst_radius", "自燃术半径", "原版10。",10,20,1,13),
    Toggle("lunar_fire_damage", "月火强化", "伤害、持续和冷却分别读取。", true),
    Num("lunar_fire_damage_value", "月火普通伤害/秒", "按原版月火每秒命中节奏结算；原版20。",20,200,10,100),
    Num("lunar_fire_planar_damage", "月火位面伤害/秒", "按原版月火每秒命中节奏结算；原版30。",30,250,10,130),
    Num("lunar_fire_cooldown", "月火冷却", "原版13秒；最低4秒。",4,13,1,5,"秒",nil,true),
    Num("lunar_fire_duration", "月火持续时间", "原版5秒。",5,10,1,5,"秒"),
    Toggle("shadow_fire_damage", "影火强化", "两种伤害与冷却分别读取。", true),
    Num("shadow_fire_damage_value", "影火普通伤害", "原版60。",60,200,10,100),
    Num("shadow_fire_planar_damage", "影火位面伤害", "原版90。",90,250,10,130),
    Num("shadow_fire_cooldown", "影火冷却", "原版8秒；最低4秒。",4,8,1,5,"秒",nil,true),
    Toggle("spell_costs", "法术余烬消耗", "启用常用法术消耗配置。", true),
    Num("spell_cost_burst", "自燃术消耗", "原版4。",1,4,1,4,nil,nil,true),
    Num("spell_cost_ball", "火球消耗", "原版2。",1,2,1,2,nil,nil,true),
    Num("spell_cost_lunar", "月火消耗", "原版5。",1,5,1,5,nil,nil,true),
    Num("spell_cost_shadow", "影火消耗", "原版5。",1,5,1,5,nil,nil,true),

    Section("余烬"),
    Toggle("ember_drops", "余烬掉落强化", "启用三类掉落数量。", true),
    Num("ember_drop_normal", "普通生物掉落", "原版1。",1,5,1,2),
    Num("ember_drop_large", "大型生物掉落", "原版3。",3,10,1,4),
    Num("ember_drop_boss_min", "Boss最低掉落", "原版7。",7,30,1,10),
    Num("ember_drop_boss_max", "Boss最高掉落", "原版8；自动不低于最低值。",8,30,1,11),
    Toggle("spell_kill_embers", "月火/影火击杀掉落", "法术击杀也生成余烬。", true),
    Toggle("ember_storage", "专属无限余烬槽", "原生单格容器。", true),
    Toggle("ember_attraction", "自动吸取", "与专属槽开关相互独立。", true),
    Num("ember_absorb_range", "自动吸取范围", "5到40。",5,40,5,20),
    Num("ember_kill_priority_time", "击杀者优先时间", "整批余烬短暂优先击杀者；0表示完全按最近距离。",0,5,.5,2,"秒"),
    Num("ember_transfer_grace_time", "转交防回吸时间", "主动丢弃后，原持有者暂时不会自动吸回。",0,5,.5,2,"秒"),
    Toggle("native_spellbook_link", "原生快捷施法入口", "接入原版角色指令轮及手柄流程。", true),
    Toggle("r_spellbook_shortcut", "R键打开法术书", "使用原版角色指令轮流程打开或关闭余烬法术书。", true),

    Section("永燃之心：消耗与本体"),
    Toggle("eternal_heart", "启用永燃之心", "将火焰狂热改造为持续形态。", true),
    Num("eternal_start_embers", "开启余烬", "启动消耗。",5,100,5,30),
    Num("eternal_start_sanity", "开启理智", "启动消耗。",0,100,5,50),
    Num("eternal_phase1_time", "第一阶段时间", "之后进入第二消耗阶段。",10,120,10,30,"秒"),
    Num("eternal_phase1_drain", "第一阶段余烬/秒", "允许0。",0,5,1,1),
    Num("eternal_phase2_drain", "第二阶段余烬/秒", "允许0。",0,10,1,2),
    Num("eternal_speed_bonus", "薇洛移速加成", "0到50%。",0,.5,.05,.25,"%",100),
    Toggle("eternal_temperature_enabled", "维持舒适体温", "可独立关闭。", true),
    Num("eternal_temperature", "维持体温", "20到50℃。",20,50,5,35,"℃"),
    Toggle("eternal_sleep_immunity", "免疫昏睡", "独立控制昏睡/催眠免疫。", true),
    Toggle("eternal_freeze_immunity", "免疫冰冻", "独立控制冰冻免疫。", true),
    Toggle("eternal_pin_immunity", "免疫定身", "独立控制定身免疫。", true),
    Toggle("eternal_hitstun_immunity", "免疫受击控制", "联动拦截击退、硬直等状态图事件。", true),

    Section("永燃之心：火焰与冷却"),
    Toggle("eternal_burn_enabled", "敌人永燃", "技能期间点燃目标且不可自然熄灭。", true),
    Toggle("eternal_shadow_fear_enabled", "影火附加恐惧", "永燃期间影火命中普通敌人时建立原版受火恐慌状态。", true),
    Num("eternal_shadow_fear_duration", "影火恐惧时间", "Boss、玩家及友方单位不会受到影响。",1,8,1,3,"秒"),
    Toggle("eternal_lunar_cold_enabled", "月火附加寒冷", "可独立关闭。", true),
    Num("eternal_lunar_coldness", "月火寒冷值", "每秒积累。",0,5,.5,1),
    Toggle("eternal_compat_damage_enabled", "火免目标兼容伤害", "无法正常燃烧的目标受到兼容伤害。", true),
    Num("eternal_fallback_damage", "兼容伤害/秒", "0到50。",0,50,5,15),
    Num("eternal_lunar_gap", "月火结束空窗", "效果结束后计算。",1,10,1,3,"秒"),
    Num("eternal_shadow_gap", "影火结束空窗", "效果结束后计算。",1,10,1,3,"秒"),

    Section("永燃之心：伯尼与特效"),
    Toggle("eternal_bernie_enabled", "强化伯尼", "伯尼强化总开关。", true),
    Num("eternal_bernie_damage", "伯尼伤害加成", "0到100%。",0,1,.1,.3,"%",100),
    Num("eternal_bernie_speed", "伯尼移速加成", "0到50%。",0,.5,.05,.2,"%",100),
    Num("eternal_bernie_attack_speed", "伯尼攻速加成", "0到50%。",0,.5,.05,.2,"%",100),
    Num("eternal_bernie_heal", "伯尼恢复/秒", "最大生命百分比。",0,.1,.01,.05,"%",100),
    Toggle("eternal_bernie_taunt_enabled", "强化嘲讽", "可独立关闭。", true),
    Num("eternal_bernie_taunt_period", "永燃嘲讽周期", "越低越频繁。",.5,5,.5,1,"秒",nil,true),
    Num("eternal_bernie_taunt_radius", "永燃嘲讽半径", "6到20。",6,20,2,16),
    Toggle("eternal_bernie_fire_enabled", "伯尼持续燃烧", "维持燃烧与反伤。", true),
    Num("eternal_bernie_reflect", "伯尼燃烧反伤", "原版50；最大150。",50,150,10,50),
    Toggle("eternal_fx_enabled", "永燃特效", "总特效开关。", true),
    Toggle("eternal_phase2_fx_enabled", "第二阶段强化特效", "进入第二阶段时强化表现。", true),
}
