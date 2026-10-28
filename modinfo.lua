name = "浣欑儸涓嶇唲锛氳枃娲涘己鍖?
description = [[
涓鸿枃娲涙墦閫犵殑鍙厤缃湇鍔″櫒寮哄寲妯＄粍銆?

鈼?鎶€鑳芥爲銆佽鑹插睘鎬т笌鍙岄樀钀?
鈼?鎵撶伀鏈恒€佷集灏笺€佹湀鐏笌褰辩伀缁嗗垎閰嶇疆
鈼?浣欑儸寰幆銆佸師鐢熶笓灞炴Ы涓庤嚜鍔ㄥ惛鍙?
鈼?姘哥噧涔嬪績鍙婂叾鎺у埗銆佺伀鐒般€佷集灏煎拰鐗规晥鐙珛寮€鍏?

0.5.0锛氶厤缃郴缁熷叏闈㈣В鑰︺€俔]
author = "浼忚景涔?
version = "0.6.0"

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
    { description = "寮€鍚?, data = true },
    { description = "鍏抽棴", data = false },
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
    return {name="section_"..label,label="鈹佲攣 "..label.." 鈹佲攣",options={{description="",data=0}},default=0}
end

configuration_options = {
    Section("姘哥噧涔嬪績锛氱伡鐢蹭笌鐏厤"),
    Toggle("eternal_armor_break_enabled", "姘哥噧鐏肩敳", "姘哥噧鐩爣鍙楀埌钖囨礇浣撶郴鏀诲嚮鏃堕檷浣庢湁鏁堟姉鎬э紝涓嶆斁澶у叏闃熶激瀹炽€?, true),
    Num("eternal_armor_break_normal", "鏅€氱洰鏍囩牬鐢?, "0鍒?0%锛涗粎鍦ㄦ案鐕冩湡闂寸敓鏁堛€?,0,.5,.05,.3,"%",100),
    Num("eternal_armor_break_boss", "Boss鐮寸敳", "0鍒?0%锛涗笉缁曡繃鏃犳晫銆侀攣琛€鍜岄樁娈垫満鍒躲€?,0,.3,.05,.15,"%",100),
    Num("eternal_fireimmune_normal_damage", "鐏厤鐩爣浼ゅ", "鏅€氱伀鍏嶇洰鏍囨壙鍙楃殑鍏煎浼ゅ姣斾緥銆?,0,1,.05,.75,"%",100),
    Num("eternal_fireimmune_boss_damage", "鐏厤Boss浼ゅ", "榫欒潎绛夌伀鍏岯oss鎵垮彈鐨勫吋瀹逛激瀹虫瘮渚嬨€?,0,1,.05,.5,"%",100),
    Toggle("eternal_armor_break_bernie", "鐏肩敳褰卞搷浼凹", "浼凹鏀诲嚮鍙韩鍙楁案鐕冪伡鐢层€?, true),
    Toggle("eternal_armor_break_lunar", "鐏肩敳褰卞搷鏈堢伀", "鏈堢伀鏅€氫激瀹冲彲浜彈姘哥噧鐏肩敳銆?, true),
    Toggle("eternal_armor_break_shadow", "鐏肩敳褰卞搷褰辩伀", "褰辩伀鏅€氫激瀹冲彲浜彈姘哥噧鐏肩敳銆?, true),
    Section("鎶€鑳芥爲涓庤枃娲涘睘鎬?),
    Toggle("skill_points", "鎶€鑳界偣寮哄寲", "鍚敤鍙厤缃妧鑳界偣銆?, true),
    Num("skill_point_limit", "鎶€鑳界偣鏁伴噺", "鍘熺増鏈€澶?5锛涘己鍖栨渶澶?4銆?,15,24,1,24),
    Toggle("dual_alignment", "鏆楀奖/鏈堜寒鍙屼慨", "瑙ｉ櫎闃佃惀浜掓枼锛屼繚鐣橞oss杩涘害瑕佹眰銆?, true),
    Toggle("willow_stats", "钖囨礇鍩虹灞炴€?, "鍚敤涓嬫柟鐢熷懡銆侀ゥ楗垮拰鐞嗘櫤璁剧疆銆?, true),
    Num("willow_health", "鏈€澶х敓鍛?, "鍘熺増150銆?,150,300,25,150),
    Num("willow_hunger", "鏈€澶чゥ楗?, "鍘熺増150銆?,150,300,25,150),
    Num("willow_sanity", "鏈€澶х悊鏅?, "鍘熺増120銆?,120,240,20,120),

    Section("鎵撶伀鏈?),
    Toggle("lighter_brightness", "鐓ф槑寮哄寲", "鍚敤涓ょ骇鎶€鑳界殑鐙珛琛ュ厜鍙傛暟銆?, true),
    Num("lighter_radius_1", "鐓ф槑鎶€鑳解厾鍗婂緞", "鍘熺増2.5锛涘畨鍏ㄦ渶澶?銆?,2.5,6,.5,5),
    Num("lighter_radius_2", "鐓ф槑鎶€鑳解叀鍗婂緞", "鍘熺増4锛涘畨鍏ㄦ渶澶?銆?,4,7,.5,6),
    Num("lighter_intensity", "琛ュ厜寮哄害", "鍘熺増0.75锛涙渶澶?.95銆?,.75,.95,.05,.9),
    Num("lighter_falloff", "琛ュ厜琛板噺", "瓒婁綆鐓у皠瓒婂锛涘師鐗?.5銆?,.2,.5,.05,.25,nil,nil,true),
    Toggle("lighter_consumption", "鐕冩枡娑堣€楁妧鑳?, "鍚敤涓変釜鎶€鑳界瓑绾х殑鐙珛鍊嶇巼銆?, true),
    Num("lighter_consumption_1", "鑺傜害鐕冩枡鈪?, "鍘熺増0.84锛涜秺浣庤秺鐪併€?,.5,.84,.01,.84,nil,nil,true),
    Num("lighter_consumption_2", "鑺傜害鐕冩枡鈪?, "鍘熺増0.68锛涜嚜鍔ㄤ笉寮变簬鈪犮€?,.35,.68,.01,.68,nil,nil,true),
    Num("lighter_consumption_3", "鑺傜害鐕冩枡鈪?, "鍘熺増0.5锛涜嚜鍔ㄤ笉寮变簬鈪°€?,.25,.5,.01,.5,nil,nil,true),
    Toggle("lighter_indestructible", "鑰楀敖涓嶆秷澶?, "鑰愪箙褰掗浂鍚庤繘鍏ヤ笉鍙敤鐘舵€併€?, true),
    Toggle("lighter_regen", "鑷姩鎭㈠鑰愪箙", "浠呭湪钖囨礇鐗╁搧鏍忎笖鏈澶囨椂鎭㈠銆?, true),
    Num("lighter_regen_days", "鍥炴弧鏃堕棿", "瓒婄煭瓒婂己銆?,.25,5,.25,1,"澶?),

    Section("浼凹"),
    Toggle("bernie_indestructible", "鑰楀敖涓嶆秷澶?, "闃叉鐗╁搧褰㈡€佷集灏兼姤搴熴€?, true),
    Toggle("bernie_regen_item", "鐗╁搧鑰愪箙鎭㈠", "浠呴殢韬惡甯︽椂鎭㈠銆?, true),
    Num("bernie_regen_days", "鐗╁搧鍥炴弧鏃堕棿", "瓒婄煭瓒婂己銆?,.5,10,.5,2,"澶?),
    Toggle("bernie_low_health", "浣庣敓鍛借Е鍙戝彉澶?, "钖囨礇浣庣敓鍛芥椂婵€娲讳集灏笺€?, true),
    Num("bernie_low_health_threshold", "浣庣敓鍛介槇鍊?, "10%鍒?0%銆?,.1,.6,.05,.3,"%",100),
    Toggle("bernie_sanity", "鐞嗘櫤闃堝€煎己鍖?, "鍚敤涓ゆ。闃堝€笺€?, true),
    Num("bernie_sanity_1", "鐞嗘櫤闃堝€尖厾", "鍘熺増30%銆?,.3,.6,.05,.4,"%",100),
    Num("bernie_sanity_2", "鐞嗘櫤闃堝€尖叀", "鍘熺増50%锛涜嚜鍔ㄩ珮浜庘厾銆?,.5,.9,.05,.7,"%",100),
    Toggle("bernie_heal", "浼凹娌荤枟寮哄寲", "鍚敤娌荤枟妯″紡鍜屼袱妗ｆ暟鍊笺€?, true),
    Choice("bernie_heal_mode","娌荤枟妯″紡","鍘熺増鍥哄畾鐐规暟鎴栨渶澶х敓鍛界櫨鍒嗘瘮銆?,{{description="鍘熺増鍥哄畾鍊?,data="fixed"},{description="鐧惧垎姣?,data="percent"}},"percent"),
    Num("bernie_heal_1", "娌荤枟鈪?, "鐧惧垎姣旀ā寮忔瘡绉掓仮澶嶃€?,.0005,.03,.0005,.01,"%",100),
    Num("bernie_heal_2", "娌荤枟鈪?, "鑷姩涓嶄綆浜庘厾銆?,.001,.05,.001,.03,"%",100),
    Toggle("bernie_combat", "鍩虹鎴樻枟灞炴€?, "鍚敤鐢熷懡銆佷激瀹炽€佹敾閫熷拰浣嶉潰灞炴€с€?, true),
    Num("bernie_health", "鍩虹鐢熷懡", "鍘熺増2000銆?,2000,4000,250,2000),
    Num("bernie_damage", "鍩虹浼ゅ", "鍘熺増50銆?,50,100,5,50),
    Num("bernie_attack_period", "鏀诲嚮闂撮殧", "鍘熺増2绉掞紱瓒婁綆瓒婂揩銆?,1,2,.1,2,"绉?,nil,true),
    Num("bernie_planar_damage", "浣嶉潰浼ゅ", "鍘熺増5銆?,5,25,5,5),
    Num("bernie_planar_defence", "浣嶉潰闃插尽", "鍘熺増15銆?,15,40,5,15),
    Toggle("bernie_ai", "AI涓庢妧鑳藉€嶇巼", "鍚敤鍢茶鍜屾妧鑳藉€嶇巼閰嶇疆銆?, true),
    Num("bernie_taunt_radius", "鍢茶鍗婂緞", "鍘熺増16銆?,16,24,2,16),
    Num("bernie_taunt_period", "鍢茶鍛ㄦ湡", "鍘熺増2绉掞紱瓒婁綆瓒婇绻併€?,.5,2,.5,2,"绉?,nil,true),
    Num("bernie_health_mult_1", "鐢熷懡鎶€鑳解厾鍊嶇巼", "鍘熺増1.15銆?,1.15,1.5,.05,1.15,"鍊?),
    Num("bernie_health_mult_2", "鐢熷懡鎶€鑳解叀鍊嶇巼", "鍘熺増1.3銆?,1.3,2,.1,1.3,"鍊?),
    Num("bernie_speed_mult_1", "閫熷害鎶€鑳解厾鍊嶇巼", "鍘熺増1.15銆?,1.15,1.5,.05,1.15,"鍊?),
    Num("bernie_speed_mult_2", "閫熷害鎶€鑳解叀鍊嶇巼", "鍘熺増1.3銆?,1.3,2,.1,1.3,"鍊?),

    Section("鐏劙涓庢硶鏈?),
    Toggle("controlled_burn_damage", "鐕冪儳浼ゅ寮哄寲", "鍚敤鍙楁帶鐕冪儳鍊嶇巼銆?, true),
    Num("controlled_burn_multiplier", "鐕冪儳浼ゅ鍊嶇巼", "鍘熺増1.5鍊嶃€?,1.5,5,.5,3,"鍊?),
    Toggle("controlled_burn_loot", "鎴樺埄鍝侀槻鐒氭瘉", "鍙楁帶鐕冪儳鎴樺埄鍝佷笉浼氱户缁噧鐑с€?, true),
    Toggle("fireball_safe", "鐏悆涓嶅紩鐕冪墿鍝?, "绉婚櫎鐏悆浣欑伀鐨勪紶鎾偣鐕冦€?, true),
    Num("ember_star_days", "鐏悆浣欑伀鎸佺画", "鍘熺増1澶┿€?,1,2,.25,1,"澶?),
    Toggle("fire_burst_range", "鑷噧鏈寖鍥村己鍖?, "鍚敤鍙皟鍗婂緞銆?, true),
    Num("fire_burst_radius", "鑷噧鏈崐寰?, "鍘熺増10銆?,10,20,1,13),
    Toggle("lunar_fire_damage", "鏈堢伀寮哄寲", "浼ゅ銆佹寔缁拰鍐峰嵈鍒嗗埆璇诲彇銆?, true),
    Num("lunar_fire_damage_value", "鏈堢伀鏅€氫激瀹?绉?, "鎸夊師鐗堟湀鐏瘡绉掑懡涓妭濂忕粨绠楋紱鍘熺増20銆?,20,200,10,100),
    Num("lunar_fire_planar_damage", "鏈堢伀浣嶉潰浼ゅ/绉?, "鎸夊師鐗堟湀鐏瘡绉掑懡涓妭濂忕粨绠楋紱鍘熺増30銆?,30,250,10,130),
    Num("lunar_fire_cooldown", "鏈堢伀鍐峰嵈", "鍘熺増13绉掞紱鏈€浣?绉掋€?,4,13,1,5,"绉?,nil,true),
    Num("lunar_fire_duration", "鏈堢伀鎸佺画鏃堕棿", "鍘熺増5绉掋€?,5,10,1,5,"绉?),
    Toggle("shadow_fire_damage", "褰辩伀寮哄寲", "涓ょ浼ゅ涓庡喎鍗村垎鍒鍙栥€?, true),
    Num("shadow_fire_damage_value", "褰辩伀鏅€氫激瀹?, "鍘熺増60銆?,60,200,10,100),
    Num("shadow_fire_planar_damage", "褰辩伀浣嶉潰浼ゅ", "鍘熺増90銆?,90,250,10,130),
    Num("shadow_fire_cooldown", "褰辩伀鍐峰嵈", "鍘熺増8绉掞紱鏈€浣?绉掋€?,4,8,1,5,"绉?,nil,true),
    Toggle("spell_costs", "娉曟湳浣欑儸娑堣€?, "鍚敤甯哥敤娉曟湳娑堣€楅厤缃€?, true),
    Num("spell_cost_burst", "鑷噧鏈秷鑰?, "鍘熺増4銆?,1,4,1,4,nil,nil,true),
    Num("spell_cost_ball", "鐏悆娑堣€?, "鍘熺増2銆?,1,2,1,2,nil,nil,true),
    Num("spell_cost_lunar", "鏈堢伀娑堣€?, "鍘熺増5銆?,1,5,1,5,nil,nil,true),
    Num("spell_cost_shadow", "褰辩伀娑堣€?, "鍘熺増5銆?,1,5,1,5,nil,nil,true),

    Section("浣欑儸"),
    Toggle("ember_drops", "浣欑儸鎺夎惤寮哄寲", "鍚敤涓夌被鎺夎惤鏁伴噺銆?, true),
    Num("ember_drop_normal", "鏅€氱敓鐗╂帀钀?, "鍘熺増1銆?,1,5,1,2),
    Num("ember_drop_large", "澶у瀷鐢熺墿鎺夎惤", "鍘熺増3銆?,3,10,1,4),
    Num("ember_drop_boss_min", "Boss鏈€浣庢帀钀?, "鍘熺増7銆?,7,30,1,10),
    Num("ember_drop_boss_max", "Boss鏈€楂樻帀钀?, "鍘熺増8锛涜嚜鍔ㄤ笉浣庝簬鏈€浣庡€笺€?,8,30,1,11),
    Toggle("spell_kill_embers", "鏈堢伀/褰辩伀鍑绘潃鎺夎惤", "娉曟湳鍑绘潃涔熺敓鎴愪綑鐑€?, true),
    Toggle("ember_storage", "涓撳睘鏃犻檺浣欑儸妲?, "鍘熺敓鍗曟牸瀹瑰櫒銆?, true),
    Toggle("ember_attraction", "鑷姩鍚稿彇", "涓庝笓灞炴Ы寮€鍏崇浉浜掔嫭绔嬨€?, true),
    Num("ember_absorb_range", "鑷姩鍚稿彇鑼冨洿", "5鍒?0銆?,5,40,5,20),
    Num("ember_kill_priority_time", "鍑绘潃鑰呬紭鍏堟椂闂?, "鏁存壒浣欑儸鐭殏浼樺厛鍑绘潃鑰咃紱0琛ㄧず瀹屽叏鎸夋渶杩戣窛绂汇€?,0,5,.5,2,"绉?),
    Num("ember_transfer_grace_time", "杞氦闃插洖鍚告椂闂?, "涓诲姩涓㈠純鍚庯紝鍘熸寔鏈夎€呮殏鏃朵笉浼氳嚜鍔ㄥ惛鍥炪€?,0,5,.5,2,"绉?),
    Toggle("native_spellbook_link", "鍘熺敓蹇嵎鏂芥硶鍏ュ彛", "鎺ュ叆鍘熺増瑙掕壊鎸囦护杞強鎵嬫焺娴佺▼銆?, true),
    Toggle("r_spellbook_shortcut", "R閿墦寮€娉曟湳涔?, "浣跨敤鍘熺増瑙掕壊鎸囦护杞祦绋嬫墦寮€鎴栧叧闂綑鐑硶鏈功銆?, false),

    Section("姘哥噧涔嬪績锛氭秷鑰椾笌鏈綋"),
    Toggle("eternal_heart", "鍚敤姘哥噧涔嬪績", "灏嗙伀鐒扮媯鐑敼閫犱负鎸佺画褰㈡€併€?, true),
    Num("eternal_start_embers", "寮€鍚綑鐑?, "鍚姩娑堣€椼€?,5,100,5,30),
    Num("eternal_start_sanity", "寮€鍚悊鏅?, "鍚姩娑堣€椼€?,0,100,5,50),
    Num("eternal_phase1_time", "绗竴闃舵鏃堕棿", "涔嬪悗杩涘叆绗簩娑堣€楅樁娈点€?,10,120,10,30,"绉?),
    Num("eternal_phase1_drain", "绗竴闃舵浣欑儸/绉?, "鍏佽0銆?,0,5,1,1),
    Num("eternal_phase2_drain", "绗簩闃舵浣欑儸/绉?, "鍏佽0銆?,0,10,1,2),
    Num("eternal_speed_bonus", "钖囨礇绉婚€熷姞鎴?, "0鍒?0%銆?,0,.5,.05,.25,"%",100),
    Toggle("eternal_temperature_enabled", "缁存寔鑸掗€備綋娓?, "鍙嫭绔嬪叧闂€?, true),
    Num("eternal_temperature", "缁存寔浣撴俯", "20鍒?0鈩冦€?,20,50,5,35,"鈩?),
    Toggle("eternal_sleep_immunity", "鍏嶇柅鏄忕潯", "鐙珛鎺у埗鏄忕潯/鍌湢鍏嶇柅銆?, true),
    Toggle("eternal_freeze_immunity", "鍏嶇柅鍐板喕", "鐙珛鎺у埗鍐板喕鍏嶇柅銆?, true),
    Toggle("eternal_pin_immunity", "鍏嶇柅瀹氳韩", "鐙珛鎺у埗瀹氳韩鍏嶇柅銆?, true),
    Toggle("eternal_hitstun_immunity", "鍏嶇柅鍙楀嚮鎺у埗", "鑱斿姩鎷︽埅鍑婚€€銆佺‖鐩寸瓑鐘舵€佸浘浜嬩欢銆?, true),

    Section("姘哥噧涔嬪績锛氱伀鐒颁笌鍐峰嵈"),
    Toggle("eternal_burn_enabled", "鏁屼汉姘哥噧", "鎶€鑳芥湡闂寸偣鐕冪洰鏍囦笖涓嶅彲鑷劧鐔勭伃銆?, true),
    Toggle("eternal_shadow_fear_enabled", "褰辩伀闄勫姞鎭愭儳", "姘哥噧鏈熼棿褰辩伀鍛戒腑鏅€氭晫浜烘椂寤虹珛鍘熺増鍙楃伀鎭愭厡鐘舵€併€?, true),
    Num("eternal_shadow_fear_duration", "褰辩伀鎭愭儳鏃堕棿", "Boss銆佺帺瀹跺強鍙嬫柟鍗曚綅涓嶄細鍙楀埌褰卞搷銆?,1,8,1,3,"绉?),
    Toggle("eternal_lunar_cold_enabled", "鏈堢伀闄勫姞瀵掑喎", "鍙嫭绔嬪叧闂€?, true),
    Num("eternal_lunar_coldness", "鏈堢伀瀵掑喎鍊?, "姣忕绉疮銆?,0,5,.5,1),
    Toggle("eternal_compat_damage_enabled", "鐏厤鐩爣鍏煎浼ゅ", "鏃犳硶姝ｅ父鐕冪儳鐨勭洰鏍囧彈鍒板吋瀹逛激瀹炽€?, true),
    Num("eternal_fallback_damage", "鍏煎浼ゅ/绉?, "0鍒?0銆?,0,50,5,15),
    Num("eternal_lunar_gap", "鏈堢伀缁撴潫绌虹獥", "鏁堟灉缁撴潫鍚庤绠椼€?,1,10,1,3,"绉?),
    Num("eternal_shadow_gap", "褰辩伀缁撴潫绌虹獥", "鏁堟灉缁撴潫鍚庤绠椼€?,1,10,1,3,"绉?),

    Section("姘哥噧涔嬪績锛氫集灏间笌鐗规晥"),
    Toggle("eternal_bernie_enabled", "寮哄寲浼凹", "浼凹寮哄寲鎬诲紑鍏炽€?, true),
    Num("eternal_bernie_damage", "浼凹浼ゅ鍔犳垚", "0鍒?00%銆?,0,1,.1,.3,"%",100),
    Num("eternal_bernie_speed", "浼凹绉婚€熷姞鎴?, "0鍒?0%銆?,0,.5,.05,.2,"%",100),
    Num("eternal_bernie_attack_speed", "浼凹鏀婚€熷姞鎴?, "0鍒?0%銆?,0,.5,.05,.2,"%",100),
    Num("eternal_bernie_heal", "浼凹鎭㈠/绉?, "鏈€澶х敓鍛界櫨鍒嗘瘮銆?,0,.1,.01,.05,"%",100),
    Toggle("eternal_bernie_taunt_enabled", "寮哄寲鍢茶", "鍙嫭绔嬪叧闂€?, true),
    Num("eternal_bernie_taunt_period", "姘哥噧鍢茶鍛ㄦ湡", "瓒婁綆瓒婇绻併€?,.5,5,.5,1,"绉?,nil,true),
    Num("eternal_bernie_taunt_radius", "姘哥噧鍢茶鍗婂緞", "6鍒?0銆?,6,20,2,16),
    Toggle("eternal_bernie_fire_enabled", "浼凹鎸佺画鐕冪儳", "缁存寔鐕冪儳涓庡弽浼ゃ€?, true),
    Num("eternal_bernie_reflect", "浼凹鐕冪儳鍙嶄激", "鍘熺増50锛涙渶澶?50銆?,50,150,10,50),
    Toggle("eternal_fx_enabled", "姘哥噧鐗规晥", "鎬荤壒鏁堝紑鍏炽€?, true),
    Toggle("eternal_phase2_fx_enabled", "绗簩闃舵寮哄寲鐗规晥", "杩涘叆绗簩闃舵鏃跺己鍖栬〃鐜般€?, true),
}
