local _G = GLOBAL
local TUNING = _G.TUNING
local math = _G.math
local string = _G.string
local table = _G.table
local tonumber = _G.tonumber
local pairs = _G.pairs
local ipairs = _G.ipairs
local TheSim = _G.TheSim
local AllPlayers = _G.AllPlayers
local SpawnPrefab = _G.SpawnPrefab
local GetTime = _G.GetTime
local EQUIPSLOTS = _G.EQUIPSLOTS
local BERNIEALLEGIANCE = _G.BERNIEALLEGIANCE

local CONFIG = require("et_config").Load(GetModConfigData)
local CFG = CONFIG.flags
local V = CONFIG.values
local EmberRouting = require("et_ember_routing")
local PatchRegistry = require("core/patch_registry")
local EternalStategraphGuard = require("features/eternal_heart/stategraph_guard")
local EmberSlotShortcutHooks = require("features/ember_slot/shortcut_hooks")

PrefabFiles = { "et_ember_classified", "et_ember_pouch", "et_eternal_heart_fx" }

-- Willow embers are vanilla `canonlygoinpocket` items. Bypass that one base
-- restriction only for our dedicated pouch; all ordinary containers keep the
-- original prohibition.
local function PouchCanTake(self, item, slot)
    if item == nil or item.prefab ~= "willow_ember" or (slot ~= nil and slot ~= 1) then
        return false
    end
    local existing = self:GetItemInSlot(1)
    if existing == nil then return true end
    local stackable = existing.replica ~= nil and existing.replica.stackable
        or existing.components ~= nil and existing.components.stackable
    local incoming = item.replica ~= nil and item.replica.stackable
        or item.components ~= nil and item.components.stackable
    return stackable ~= nil and incoming ~= nil
        and stackable:CanStackWith(item)
        and not stackable:IsFull()
end

local Container = require("components/container")
if not Container._et_ember_pouch_accept_patch then
    Container._et_ember_pouch_accept_patch = true
    local OldCanTakeItemInSlot = Container.CanTakeItemInSlot
    function Container:CanTakeItemInSlot(item, slot)
        if self.inst:HasTag("et_ember_pouch") then
            return PouchCanTake(self, item, slot)
        end
        return OldCanTakeItemInSlot(self, item, slot)
    end
end

local ContainerReplica = require("components/container_replica")
if not ContainerReplica._et_ember_pouch_accept_patch then
    ContainerReplica._et_ember_pouch_accept_patch = true
    local OldCanTakeItemInSlot = ContainerReplica.CanTakeItemInSlot
    function ContainerReplica:CanTakeItemInSlot(item, slot)
        if self.inst:HasTag("et_ember_pouch") then
            return PouchCanTake(self, item, slot)
        end
        return OldCanTakeItemInSlot(self, item, slot)
    end
end

local InventoryItemReplica = require("components/inventoryitem_replica")
if not InventoryItemReplica._et_ember_pouch_owner_patch then
    InventoryItemReplica._et_ember_pouch_owner_patch = true
    local OldIsHeldBy = InventoryItemReplica.IsHeldBy
    local OldIsGrandOwner = InventoryItemReplica.IsGrandOwner
    local function IsInEmberPouch(self, guy)
        if self.inst.prefab ~= "willow_ember" or guy == nil then return false end
        local classified = guy._et_ember_classified
        local pouch = classified ~= nil and classified._pouch:value() or nil
        local container = pouch ~= nil and pouch.replica.container or nil
        return container ~= nil and container:GetItemInSlot(1) == self.inst
    end
    function InventoryItemReplica:IsHeldBy(guy)
        if IsInEmberPouch(self, guy) then return true end
        return OldIsHeldBy(self, guy)
    end
    function InventoryItemReplica:IsGrandOwner(guy)
        if IsInEmberPouch(self, guy) then return true end
        return OldIsGrandOwner(self, guy)
    end
end

-- Vanilla willow_ember assumes the argument of its onputininventory event is
-- always a player and immediately reads owner.components.skilltreeupdater.
-- Keep the real direct owner as our pouch, but deliver the grand owner to that
-- event so vanilla spell setup and skill refresh listeners bind to Willow.
local InventoryItem = require("components/inventoryitem")
if not InventoryItem._et_ember_pouch_put_patch then
    InventoryItem._et_ember_pouch_put_patch = true
    local OldOnPutInInventory = InventoryItem.OnPutInInventory
    local OldOnRemoved = InventoryItem.OnRemoved
    function InventoryItem:OnPutInInventory(owner)
        if self.inst.prefab ~= "willow_ember"
            or owner == nil
            or not owner:HasTag("et_ember_pouch") then
            return OldOnPutInInventory(self, owner)
        end

        local willow = owner.components.inventoryitem ~= nil
            and owner.components.inventoryitem:GetGrandOwner() or nil
        local canroute = willow ~= nil and willow.prefab == "willow"
            and willow.components ~= nil and willow.components.skilltreeupdater ~= nil

        -- This mirrors the base method, except for the final event argument.
        self:SetOwner(owner)
        owner:AddChild(self.inst)
        self.inst:RemoveFromScene()
        self.inst.Transform:SetPosition(0, 0, 0)
        self:HibernateLivingItem()
        if self.onputininventoryfn ~= nil then
            self.onputininventoryfn(self.inst, owner)
        end
        if canroute then
            self.inst:PushEvent("onputininventory", willow)
        end
        -- Component ownership remains the pouch, while the replica is routed
        -- to Willow so the owning client receives the item and its spellbook.
        if canroute and self.inst.replica.inventoryitem ~= nil then
            self.inst.replica.inventoryitem:SetOwner(willow)
        end

        if self.inst.components.container ~= nil then
            for _, item in pairs(self.inst.components.container.slots) do
                item:PushEvent("onownerputininventory", owner)
            end
        end
    end

    function InventoryItem:OnRemoved(...)
        local owner = self.owner
        local leavingpouch = self.inst.prefab == "willow_ember"
            and owner ~= nil and owner:HasTag("et_ember_pouch")
        local result = OldOnRemoved(self, ...)
        if leavingpouch and self.inst:IsValid() then
            self.inst.persists = true
        end
        return result
    end
end

local LIGHTER_REGEN_SECONDS = 480 * V.LIGHTER_REGEN_DAYS
local BERNIE_REGEN_SECONDS = 480 * V.BERNIE_REGEN_DAYS
local EMBER_ABSORB_RANGE = V.EMBER_ABSORB_RANGE
local SKILL_POINT_LIMIT = V.SKILL_POINT_LIMIT
local BERNIE_LOW_HEALTH_THRESHOLD = V.BERNIE_LOW_HEALTH_THRESHOLD
local BERNIE_SANITY_1, BERNIE_SANITY_2 = V.BERNIE_SANITY_1, V.BERNIE_SANITY_2
local BERNIE_HEAL_1, BERNIE_HEAL_2 = V.BERNIE_HEAL_1, V.BERNIE_HEAL_2
local CONTROLLED_BURN_MULTIPLIER, FIRE_BURST_RADIUS = V.CONTROLLED_BURN_MULTIPLIER, V.FIRE_BURST_RADIUS
local SHADOW_FIRE_DAMAGE, SHADOW_FIRE_PLANAR_DAMAGE = V.SHADOW_DAMAGE, V.SHADOW_PLANAR
local LUNAR_FIRE_DAMAGE, LUNAR_FIRE_PLANAR_DAMAGE = V.LUNAR_DAMAGE, V.LUNAR_PLANAR
local SHADOW_FIRE_COOLDOWN, LUNAR_FIRE_COOLDOWN = V.SHADOW_COOLDOWN, V.LUNAR_COOLDOWN
local EMBER_DROP_NORMAL, EMBER_DROP_LARGE = V.EMBER_DROP_NORMAL, V.EMBER_DROP_LARGE
local EMBER_DROP_BOSS_MIN, EMBER_DROP_BOSS_MAX = V.EMBER_DROP_BOSS_MIN, V.EMBER_DROP_BOSS_MAX
local ETERNAL_HEART_START_EMBERS, ETERNAL_HEART_START_SANITY = V.ETERNAL_START_EMBERS, V.ETERNAL_START_SANITY

TUNING.ETERNAL_HEART_PHASE1_TIME = V.ETERNAL_PHASE1_TIME
TUNING.ETERNAL_HEART_PHASE1_DRAIN = V.ETERNAL_PHASE1_DRAIN
TUNING.ETERNAL_HEART_PHASE2_DRAIN = V.ETERNAL_PHASE2_DRAIN
TUNING.ETERNAL_HEART_SPEED_BONUS = V.ETERNAL_SPEED_BONUS
TUNING.ETERNAL_HEART_TEMPERATURE = V.ETERNAL_TEMPERATURE
TUNING.ETERNAL_HEART_LUNAR_GAP = V.ETERNAL_LUNAR_GAP
TUNING.ETERNAL_HEART_SHADOW_GAP = V.ETERNAL_SHADOW_GAP
TUNING.ETERNAL_HEART_LUNAR_COLDNESS = V.ETERNAL_LUNAR_COLDNESS
TUNING.ETERNAL_HEART_SHADOW_FEAR_DURATION = V.ETERNAL_SHADOW_FEAR_DURATION
TUNING.ETERNAL_HEART_FALLBACK_DAMAGE = V.ETERNAL_FALLBACK_DAMAGE
TUNING.ETERNAL_HEART_ARMOR_BREAK_ENABLED = CFG.ETERNAL_ARMOR_BREAK
TUNING.ETERNAL_HEART_ARMOR_BREAK_NORMAL = V.ETERNAL_ARMOR_BREAK_NORMAL
TUNING.ETERNAL_HEART_ARMOR_BREAK_BOSS = V.ETERNAL_ARMOR_BREAK_BOSS
TUNING.ETERNAL_HEART_ARMOR_BREAK_BERNIE = CFG.ETERNAL_ARMOR_BREAK_BERNIE
TUNING.ETERNAL_HEART_ARMOR_BREAK_LUNAR = CFG.ETERNAL_ARMOR_BREAK_LUNAR
TUNING.ETERNAL_HEART_ARMOR_BREAK_SHADOW = CFG.ETERNAL_ARMOR_BREAK_SHADOW
TUNING.ETERNAL_HEART_FIREIMMUNE_NORMAL_DAMAGE = V.ETERNAL_FIREIMMUNE_NORMAL_DAMAGE
TUNING.ETERNAL_HEART_FIREIMMUNE_BOSS_DAMAGE = V.ETERNAL_FIREIMMUNE_BOSS_DAMAGE
TUNING.ETERNAL_HEART_BERNIE_DAMAGE = V.ETERNAL_BERNIE_DAMAGE
TUNING.ETERNAL_HEART_BERNIE_SPEED = V.ETERNAL_BERNIE_SPEED
TUNING.ETERNAL_HEART_BERNIE_ATTACK_SPEED = V.ETERNAL_BERNIE_ATTACK_SPEED
TUNING.ETERNAL_HEART_BERNIE_HEAL = V.ETERNAL_BERNIE_HEAL
TUNING.ETERNAL_HEART_BERNIE_TAUNT_PERIOD = V.ETERNAL_BERNIE_TAUNT_PERIOD
TUNING.ETERNAL_HEART_BERNIE_TAUNT_RADIUS = V.ETERNAL_BERNIE_TAUNT_RADIUS
TUNING.ETERNAL_HEART_BERNIE_REFLECT = V.ETERNAL_BERNIE_REFLECT
TUNING.ETERNAL_HEART_TEMPERATURE_ENABLED = CFG.ETERNAL_TEMPERATURE
TUNING.ETERNAL_HEART_SLEEP_IMMUNITY = CFG.ETERNAL_SLEEP_IMMUNITY
TUNING.ETERNAL_HEART_FREEZE_IMMUNITY = CFG.ETERNAL_FREEZE_IMMUNITY
TUNING.ETERNAL_HEART_PIN_IMMUNITY = CFG.ETERNAL_PIN_IMMUNITY
TUNING.ETERNAL_HEART_HITSTUN_IMMUNITY = CFG.ETERNAL_HITSTUN_IMMUNITY
TUNING.ETERNAL_HEART_BURN_ENABLED = CFG.ETERNAL_BURN
TUNING.ETERNAL_HEART_SHADOW_FEAR_ENABLED = CFG.ETERNAL_SHADOW_FEAR
TUNING.ETERNAL_HEART_LUNAR_COLD_ENABLED = CFG.ETERNAL_LUNAR_COLD
TUNING.ETERNAL_HEART_COMPAT_DAMAGE_ENABLED = CFG.ETERNAL_COMPAT_DAMAGE
TUNING.ETERNAL_HEART_BERNIE_ENABLED = CFG.ETERNAL_BERNIE
TUNING.ETERNAL_HEART_BERNIE_TAUNT_ENABLED = CFG.ETERNAL_BERNIE_TAUNT
TUNING.ETERNAL_HEART_BERNIE_FIRE_ENABLED = CFG.ETERNAL_BERNIE_FIRE
TUNING.ETERNAL_HEART_FX_ENABLED = CFG.ETERNAL_FX
TUNING.ETERNAL_HEART_PHASE2_FX_ENABLED = CFG.ETERNAL_PHASE2_FX

if CFG.ETERNAL_HEART then
    _G.STRINGS.PYROMANCY.FIRE_FRENZY = string.format(
        "婵犵數濮甸鏍窗濡ゅ懏鏅梻浣侯攰婵倗鍒掗幘宕囨殾閻庡湱濯Σ鑲╃磽娴ｅ壊鍎忛柨鏇畵閸┾偓妞ゆ帒锕︾粔闈浢瑰鍛沪濞ｅ洤锕畷鍫曨敆娴ｅ搫寮?d濠电姷鏁搁崑鐘诲箵椤忓棗绶ゅΔ锝呭暞閸嬶紕鎲搁弬璺ㄦ殾闁哄洢鍨圭粻鐟懊归敐鍫濃偓?d闂傚倸鍊峰ù鍥х暦閻㈢纾绘繛鎴烆焸濞戞ǚ鏋庨煫鍥э攻閻庢椽姊洪棃娑氬妞わ缚鍗冲?,
        ETERNAL_HEART_START_EMBERS,
        ETERNAL_HEART_START_SANITY)
    _G.STRINGS.SKILLTREE.WILLOW.WILLOW_FIRE_FRENZY_TITLE = "婵犵數濮甸鏍窗濡ゅ懏鏅梻浣侯攰婵倗鍒掗幘宕囨殾閻庡湱濯Σ鑲╃磽娴ｅ壊鍎忛柨鏇畵閸┾偓妞ゆ帒锕︾粔闈浢瑰鍛沪濞?
    _G.STRINGS.SKILLTREE.WILLOW.WILLOW_FIRE_FRENZY_DESC =
        string.format(
            "婵犵數濮烽弫鎼佸磻閻愬搫鍨傞柣銏犳啞閸嬪鏌熼悧鍫熺凡闁?d濠电姷鏁搁崑鐘诲箵椤忓棗绶ゅΔ锝呭暞閸嬶紕鎲搁弬璺ㄦ殾闁哄洢鍨圭粻鐟懊归敐鍛暈闁?d闂傚倸鍊峰ù鍥х暦閻㈢纾绘繛鎴烆焸濞戞ǚ鏋庨煫鍥э攻閻庢椽姊洪棃娑氬婵☆偅鐟︾粋宥夊Χ閸℃瑧顔曢梺鐟邦嚟娴兼繈顢旈崟闈涙闂佹儳娴氶崑鍛村矗韫囨柧绻嗘い鏍ㄧ矊閸斿鏌熼崣澶嬪€愰柡灞剧洴閺佸秹宕￠悙鏉戭槱闂佺顑嗛崝娆撳蓟閵堝浼犻柕澶樺枟濮ｅ矂姊虹粙娆惧剱闁规瓕宕电划顓㈡偄閸濄儳鐦堥梺鍛婃处閸嬪鍩€椤掆偓濞尖€愁潖濞差亜宸濆┑鐘插€搁～宀€绱撴担鍓叉Ш闁轰礁顭烽妴渚€寮撮悢娲闂佸憡绋戦敃锕傚储閹烘挾绡€闁汇垽娼у瓭闂佸摜鍣ラ崹璺侯嚕閹埇浜归柟鐑樻尵閸樺崬鈹戦悙鍙夘棡闁挎岸鏌ｈ箛鏇炴灈闁诡喗顨婂Λ鍐ㄢ槈濮樺崬濮遍柣搴ゎ潐濞叉鎹㈤崼鐔剁箚闁归棿绀佸敮闂侀潧顦崕宕囩矙閹达附鈷掗柛灞捐壘閳ь剚鎮傚畷鎴﹀幢濞戞ê鍋嶉悷婊呭鐢帡鎮?,
            ETERNAL_HEART_START_EMBERS,
            ETERNAL_HEART_START_SANITY)
    _G.STRINGS.CHARACTERS.GENERIC.ACTIONFAIL.CASTAOE.LOW_SANITY = "闂傚倸鍊峰ù鍥х暦閻㈢纾绘繛鎴烆焸濞戞ǚ鏋庨煫鍥э攻閻庢椽姊洪棃娑氬婵☆偅鐩崺銏ゅ籍閸屾浜炬鐐茬仢閸旀岸鏌ｅΔ鈧Λ婵嗙暦娴兼潙鍗抽柕蹇ョ磿閸欏棗鈹戦悙鏉戠仸閽冭鲸绻濋埀顒勬偋閸粎绠氬銈嗗姉婵挳鍩€椤掍焦绀嬮柛鈹垮灲瀵噣宕煎┑鍡楃ギ闂備胶绮…鍫濐嚕閹捐绀岄柡宥庡幗閳锋垹绱撴担鑲℃垹绮堥埀顒勬⒑閸濄儱娅忛柛銊ゅ嵆閵嗗懏绺界粙鍧楀敹闂侀潧顧€缁犳垶绂嶉悙鐑樷拺闁告稑锕ゆ竟鍐煕濠娾偓缁€渚€骞冮崼銉︹拻濠电姴楠告禍婊勭箾鐏炲倸鈧繂鐣烽鐐参╅柍杞拌兌閸?
    _G.STRINGS.CHARACTERS.WILLOW.ACTIONFAIL.CASTAOE.LOW_SANITY = "闂傚倸鍊烽懗鍫曞箠閹剧粯鍋ら柕濞炬櫅閸ㄥ倿鏌ｉ悢绋款棎闁哄妫冮弻鐔告綇妤ｅ啯顎嶉梺鎼炲€曞ú顓㈠蓟閻斿憡缍囬柛鎾楀憛锝夋⒑閸濆嫭顥犻柛鐘崇墪椤曪綁宕奸弴鐐靛幐闂佺顑愰崹鐢稿磻閹邦喖鍨濇い鎾跺枎缁剁偤鎮楅敐搴濈敖缂佹劗鍋ゅ铏圭磼濡崵鍙嗛梺鍦拡閸嬪﹤鐣峰┑鍥ь嚤閻庢稒顭囬崣?
end

-- Willow still receives damage during Eternal Heart, but player-control state
-- transitions are suppressed. Component-level freeze/sleep/pin prevention is
-- handled by et_eternal_heart; these are the remaining SG-driven reactions.
EternalStategraphGuard.Install(CFG)

local SpellBookCooldowns = require("components/spellbookcooldowns")
if CFG.ETERNAL_HEART then
    PatchRegistry.Once(SpellBookCooldowns, "_et_eternal_heart_patched", function()
        local OldRestartSpellCooldown = SpellBookCooldowns.RestartSpellCooldown
        function SpellBookCooldowns:RestartSpellCooldown(spellname, duration)
            local heart = self.inst.components.et_eternal_heart
            if heart ~= nil and heart:IsActive() and not heart._ending_spell_lock
                and (spellname == "lunar_fire" or spellname == "shadow_fire") then
                heart:BeginSpellLock(spellname)
                return OldRestartSpellCooldown(self, spellname, 3600)
            end
            return OldRestartSpellCooldown(self, spellname, duration)
        end
    end)
end

-- Tunable skill values selected in the design document.
if CFG.WILLOW_STATS then
    TUNING.WILLOW_HEALTH, TUNING.WILLOW_HUNGER, TUNING.WILLOW_SANITY = V.WILLOW_HEALTH, V.WILLOW_HUNGER, V.WILLOW_SANITY
end
if CFG.CONTROLLED_BURN_DAMAGE then TUNING.CONTROLLED_BURN_DAMAGE_MULT = CONTROLLED_BURN_MULTIPLIER end
if CFG.FIRE_BURST_RANGE then TUNING.FIRE_BURST_RANGE = FIRE_BURST_RADIUS end
if CFG.BERNIE_SANITY then
    TUNING.SKILLS.WILLOW_BERNIESANITY_1 = BERNIE_SANITY_1
    TUNING.SKILLS.WILLOW_BERNIESANITY_2 = BERNIE_SANITY_2
end
if CFG.SHADOW_FIRE_DAMAGE then
    TUNING.WILLOW_SHADOW_FIRE_COOLDOWN = SHADOW_FIRE_COOLDOWN
end
if CFG.LUNAR_FIRE_DAMAGE then
    TUNING.WILLOW_LUNAR_FIRE_COOLDOWN = LUNAR_FIRE_COOLDOWN
end
if CFG.LUNAR_FIRE_DAMAGE then
    TUNING.WILLOW_LUNAR_FIRE_DAMAGE = LUNAR_FIRE_DAMAGE
    TUNING.WILLOW_LUNAR_FIRE_PLANAR_DAMAGE = LUNAR_FIRE_PLANAR_DAMAGE
    TUNING.WILLOW_LUNAR_FIRE_TIME = V.LUNAR_DURATION
end
if CFG.LIGHTER_CONSUMPTION then
    TUNING.SKILLS.WILLOW_CONSUMPTION_1 = V.LIGHTER_CONSUMPTION_1
    TUNING.SKILLS.WILLOW_CONSUMPTION_2 = V.LIGHTER_CONSUMPTION_2
    TUNING.SKILLS.WILLOW_CONSUMPTION_3 = V.LIGHTER_CONSUMPTION_3
end
if CFG.BERNIE_COMBAT then
    TUNING.BERNIE_BIG_HEALTH, TUNING.BERNIE_BIG_DAMAGE = V.BERNIE_HEALTH, V.BERNIE_DAMAGE
    TUNING.BERNIE_BIG_ATTACK_PERIOD = V.BERNIE_ATTACK_PERIOD
    TUNING.BERNIE_PLANAR_DAMAGE, TUNING.BERNIE_PLANAR_DEFENCE = V.BERNIE_PLANAR_DAMAGE, V.BERNIE_PLANAR_DEFENCE
end
if CFG.BERNIE_AI then
    TUNING.SKILLS.WILLOW_BERNIEHEALTH_1, TUNING.SKILLS.WILLOW_BERNIEHEALTH_2 = V.BERNIE_HEALTH_MULT_1, V.BERNIE_HEALTH_MULT_2
    TUNING.SKILLS.WILLOW_BERNIESPEED_1, TUNING.SKILLS.WILLOW_BERNIESPEED_2 = V.BERNIE_SPEED_MULT_1, V.BERNIE_SPEED_MULT_2
end
if CFG.SPELL_COSTS then
    TUNING.WILLOW_EMBER_BURST, TUNING.WILLOW_EMBER_BALL = V.SPELL_COST_BURST, V.SPELL_COST_BALL
    TUNING.WILLOW_EMBER_LUNAR, TUNING.WILLOW_EMBER_SHADOW = V.SPELL_COST_LUNAR, V.SPELL_COST_SHADOW
end
-- Ember-star lifetime is a separate numeric setting.  It must not silently
-- stop working when the unrelated safe-burning switch is disabled.
TUNING.EMBER_STAR_DURATION = 480 * V.EMBER_STAR_DAYS
if CFG.LIGHTER_BRIGHTNESS then
    -- Keep the replicated skill tiers exactly vanilla. Values above tier 4
    -- either exceed the original lookup tables or reveal the square boundary
    -- of the engine's point-light render texture. Extra brightness is supplied
    -- with an overlapping radius-5 light instead.
    TUNING.SKILLS.WILLOW_BRIGHTNESS_1 = 2.5
    TUNING.SKILLS.WILLOW_BRIGHTNESS_2 = 4
end

-- Range alone does not guarantee a visibly brighter light. Apply a modest
-- intensity boost to every lighter skin, keyed by the replicated light tier.
-- Vanilla tiers remain exactly at the base intensity (.75).
if CFG.LIGHTER_BRIGHTNESS then
    local lighter_fire_prefabs =
    {
        "lighterfire",
        "lighterfire_glass",
        "lighterfire_haunteddoll",
        "lighterfire_heart",
        "lighterfire_old",
        "lighterfire_ragged",
        "lighterfire_rose",
    }

    local function EnsureSupplementalLighterLight(inst)
        if inst._et_supplemental_light ~= nil and inst._et_supplemental_light:IsValid() then
            return inst._et_supplemental_light
        end
        if _G.TheNet ~= nil and _G.TheNet:IsDedicated() then
            return nil
        end

        local light = _G.CreateEntity()
        light:AddTag("FX")
        light.entity:SetCanSleep(false)
        light.persists = false
        light.entity:AddTransform()
        light.entity:AddLight()
        light.entity:SetParent(inst._light.entity)
        light.Transform:SetPosition(0, 0, 0)
        light.Light:SetColour(255 / 255, 190 / 255, 80 / 255)
        light.Light:Enable(false)
        inst._et_supplemental_light = light
        return light
    end

    local function RefreshEnhancedLighterLight(inst, requested_tier)
        if inst._light == nil or inst._light.Light == nil or inst._lightrange == nil then
            return
        end
        local tier = requested_tier or inst._lightrange:value()
        -- net_tinybyte quantizes the vanilla 2.5 tier; always render from the
        -- replicated value so host and remote clients agree.
        tier = inst._lightrange:value()
        local supplemental = EnsureSupplementalLighterLight(inst)
        local legacy_mode = V.LIGHTER_LEGACY_MODE
        local enhanced = legacy_mode ~= "vanilla" and tier >= 3
        if supplemental ~= nil and enhanced then
            local tier2 = tier >= 4
            -- Forest fires use a low falloff (.2) and radius up to 7. This is
            -- what gives them a broad natural circle. Disable the lighter's
            -- concentrated .75/.9 light entirely so no square core remains.
            inst._light.Light:Enable(false)
            supplemental.Light:SetRadius(legacy_mode == "bright"
                and (tier2 and 7 or 6)
                or (tier2 and V.LIGHTER_RADIUS_2 or V.LIGHTER_RADIUS_1))
            supplemental.Light:SetFalloff(legacy_mode == "bright"
                and (tier2 and .2 or .25)
                or V.LIGHTER_FALLOFF)
            supplemental.Light:SetIntensity(legacy_mode ~= nil and .9 or V.LIGHTER_INTENSITY)
            supplemental.Light:SetColour(255 / 255, 190 / 255, 121 / 255)
            supplemental.Light:Enable(true)
        else
            inst._light.Light:SetRadius(TUNING.TORCH_RADIUS[tier] or 2)
            inst._light.Light:SetFalloff(TUNING.TORCH_FALLOFF[tier] or .5)
            inst._light.Light:SetIntensity(.75)
            inst._light.Light:Enable(true)
            if supplemental ~= nil then
                supplemental.Light:Enable(false)
            end
        end
    end

    -- A stable top-level replacement for the server/host path. Unlike the
    -- previous closure, this captures no per-entity old function and remains
    -- safe for rollback/save serialization.
    local function SetEnhancedLighterLightRange(inst, value)
        if value ~= inst._lightrange:value() then
            inst._lightrange:set(value)
        end
        RefreshEnhancedLighterLight(inst)
    end

    for _, prefab in ipairs(lighter_fire_prefabs) do
        AddPrefabPostInit(prefab, function(inst)
            if _G.TheWorld ~= nil and _G.TheWorld.ismastersim then
                -- A local host renders from the master simulation, so this
                -- path must also apply the visual light values.
                inst.SetLightRange = SetEnhancedLighterLightRange
            else
                inst:ListenForEvent("lightrangedirty", function(fx)
                    -- Run after lighterfire_common has applied its vanilla
                    -- table values, regardless of listener ordering.
                    fx:DoTaskInTime(0, RefreshEnhancedLighterLight)
                end)
                inst:DoTaskInTime(0, RefreshEnhancedLighterLight)
            end
        end)
    end
end

--------------------------------------------------------------------------
-- Bernie activation and Controlled Burning loot protection.

local berniecommon = require("prefabs/bernie_common")
local OldIsLeaderCrazy = berniecommon.isleadercrazy
local OldHotHeaded = berniecommon.hotheaded
berniecommon.isleadercrazy = function(inst, leader)
    if CFG.ETERNAL_HEART and leader ~= nil
        and leader.components.et_eternal_heart ~= nil
        and leader.components.et_eternal_heart:IsActive() then
        return true
    end
    if CFG.BERNIE_LOW_HEALTH and leader ~= nil
        and leader.prefab == "willow"
        and leader.components.health ~= nil
        and leader.components.health:GetPercent() <= BERNIE_LOW_HEALTH_THRESHOLD then
        return true
    end
    return OldIsLeaderCrazy(inst, leader)
end

berniecommon.hotheaded = function(inst, leader)
    -- BernieBigBrain's follow check only knows the original 50% sanity rule
    -- plus hotheaded(). Mirror all of our activation conditions here so an
    -- activated Bernie keeps Willow as leader at 50%-70% sanity or low health.
    if berniecommon.isleadercrazy(inst, leader) then
        return true
    end
    return OldHotHeaded(inst, leader)
end

local LootDropper = require("components/lootdropper")
if CFG.CONTROLLED_BURN_LOOT and not LootDropper._et_controlled_burn_loot_patched then
    LootDropper._et_controlled_burn_loot_patched = true
    local OldSpawnLootPrefab = LootDropper.SpawnLootPrefab
    function LootDropper:SpawnLootPrefab(...)
        local controlled_burn = self.inst.components.burnable ~= nil
            and self.inst.components.burnable:GetControlledBurn()
        local loot = OldSpawnLootPrefab(self, ...)
        if controlled_burn and loot ~= nil and loot.components.burnable ~= nil then
            -- The base game deliberately starts controlled-burn loot smouldering.
            -- Willow's Controlled Burning skill now leaves that loot intact instead.
            loot.components.burnable:Extinguish()
        end
        return loot
    end
end

-- Fire Ball creates an emberlight. Keep its light, warmth and lifetime, but
-- remove the heat propagator that ignites nearby flammable world objects.
if CFG.FIREBALL_SAFE then AddPrefabPostInit("emberlight", function(inst)
    if _G.TheWorld ~= nil and _G.TheWorld.ismastersim and inst.components.propagator ~= nil then
        inst:RemoveComponent("propagator")
    end
end) end

--------------------------------------------------------------------------
-- Skill tree: configurable Willow points and both allegiances.

local SkillTreeData = require("skilltreedata")
local skilltreedefs = require("prefabs/skilltree_defs")

if CFG.SKILL_POINTS and not SkillTreeData._et_willow_patched then
    SkillTreeData._et_willow_patched = true

    local OldGetAvailableSkillPoints = SkillTreeData.GetAvailableSkillPoints
    function SkillTreeData:GetAvailableSkillPoints(characterprefab)
        if characterprefab == "willow" then
            local activated = self.activatedskills[characterprefab]
            return SKILL_POINT_LIMIT - (activated ~= nil and _G.table.count(activated) or 0)
        end
        return OldGetAvailableSkillPoints(self, characterprefab)
    end

    local OldValidateCharacterData = SkillTreeData.ValidateCharacterData
    function SkillTreeData:ValidateCharacterData(characterprefab, activatedskills, skillxp)
        if characterprefab == "willow" then
            if activatedskills == nil or skillxp == nil or skillxp < 0
                or _G.table.count(activatedskills) > SKILL_POINT_LIMIT then
                return false
            end
            local defs = skilltreedefs.SKILLTREE_DEFS.willow
            if defs == nil then
                return false
            end
            for skillname in pairs(activatedskills) do
                local def = defs[skillname]
                if def == nil or def.lock_open ~= nil then
                    return false
                end
            end

            -- Keep Klei's dependency validation (must_have_one_of/all_of) and
            -- any validation another mod installed before us.  Only replace
            -- the XP-derived point cap for this call, since Willow's extra
            -- points intentionally exceed the vanilla 15-point XP table.
            local previous = _G.rawget(self, "GetPointsForSkillXP")
            self.GetPointsForSkillXP = function() return SKILL_POINT_LIMIT end
            local ok, result = _G.pcall(OldValidateCharacterData, self, characterprefab, activatedskills, skillxp)
            self.GetPointsForSkillXP = previous
            if not ok then
                _G.error(result)
            end
            return result
        end
        return OldValidateCharacterData(self, characterprefab, activatedskills, skillxp)
    end
end

local willowdefs = skilltreedefs.SKILLTREE_DEFS.willow
if CFG.ETERNAL_HEART and willowdefs ~= nil and willowdefs.willow_fire_frenzy ~= nil then
    -- Skill-tree definitions cache their localized strings when the module is
    -- loaded, which may happen before modmain changes STRINGS. Replace the
    -- cached values as well so both new and existing worlds show the new name.
    willowdefs.willow_fire_frenzy.title = "婵犵數濮甸鏍窗濡ゅ懏鏅梻浣侯攰婵倗鍒掗幘宕囨殾閻庡湱濯Σ鑲╃磽娴ｅ壊鍎忛柨鏇畵閸┾偓妞ゆ帒锕︾粔闈浢瑰鍛沪濞?
    willowdefs.willow_fire_frenzy.desc =
        string.format(
            "婵犵數濮烽弫鎼佸磻閻愬搫鍨傞柣銏犳啞閸嬪鏌熼悧鍫熺凡闁?d濠电姷鏁搁崑鐘诲箵椤忓棗绶ゅΔ锝呭暞閸嬶紕鎲搁弬璺ㄦ殾闁哄洢鍨圭粻鐟懊归敐鍛暈闁?d闂傚倸鍊峰ù鍥х暦閻㈢纾绘繛鎴烆焸濞戞ǚ鏋庨煫鍥э攻閻庢椽姊洪棃娑氬婵☆偅鐟︾粋宥夊Χ閸℃瑧顔曢梺鐟邦嚟娴兼繈顢旈崟闈涙闂佹儳娴氶崑鍛村矗韫囨柧绻嗘い鏍ㄧ矊閸斿鏌熼崣澶嬪€愰柡灞剧洴閺佸秹宕￠悙鏉戭槱闂佺顑嗛崝娆撳蓟閵堝浼犻柕澶樺枟濮ｅ矂姊虹粙娆惧剱闁规瓕宕电划顓㈡偄閸濄儳鐦堥梺鍛婃处閸嬪鍩€椤掆偓濞尖€愁潖濞差亜宸濆┑鐘插€搁～宀€绱撴担鍓叉Ш闁轰礁顭烽妴渚€寮撮悢娲闂佸憡绋戦敃锕傚储閹烘挾绡€闁汇垽娼у瓭闂佸摜鍣ラ崹璺侯嚕閹埇浜归柟鐑樻尵閸樺崬鈹戦悙鍙夘棡闁挎岸鏌ｈ箛鏇炴灈闁诡喗顨婂Λ鍐ㄢ槈濮樺崬濮遍柣搴ゎ潐濞叉鎹㈤崼鐔剁箚闁归棿绀佸敮闂侀潧顦崕宕囩矙閹达附鈷掗柛灞捐壘閳ь剚鎮傚畷鎴﹀幢濞戞ê鍋嶉悷婊呭鐢帡鎮?,
            ETERNAL_HEART_START_EMBERS,
            ETERNAL_HEART_START_SANITY)
end
if CFG.DUAL_ALIGNMENT and willowdefs ~= nil then
    -- Preserve boss progression, remove only the opposite-allegiance exclusion.
    if willowdefs.willow_allegiance_lock_1 ~= nil then
        willowdefs.willow_allegiance_lock_1.lock_open = function(prefabname, activatedskills, readonly)
            if readonly then
                return "question"
            end
            return _G.TheGenericKV:GetKV("fuelweaver_killed") == "1"
        end
    end
    if willowdefs.willow_allegiance_lock_4 ~= nil then
        willowdefs.willow_allegiance_lock_4.lock_open = function(prefabname, activatedskills, readonly)
            if readonly then
                return "question"
            end
            return _G.TheGenericKV:GetKV("celestialchampion_killed") == "1"
        end
    end
end

--------------------------------------------------------------------------
-- Ember inventory integration using a real one-slot container.

local function GetReservoirCount(inst)
    if inst == nil or inst.prefab ~= "willow" then
        return 0
    end
    if inst.components ~= nil and inst.components.et_ember_storage ~= nil then
        return inst.components.et_ember_storage:GetCount()
    end
    return 0
end

local Inventory = require("components/inventory")
local ET_NOOP_EMBER_REMOVAL = { Remove = function() end }
if not Inventory._et_ember_has_patched then
    Inventory._et_ember_has_patched = true
    local OldGiveItem = Inventory.GiveItem
    function Inventory:GiveItem(item, slot, ...)
        if CFG.EMBER_STORAGE and slot == nil and self.inst.prefab == "willow"
            and item ~= nil and item.prefab == "willow_ember" then
            local storage = self.inst.components.et_ember_storage
            if storage ~= nil and storage:GiveItem(item) then
                return true
            end
        end
        return OldGiveItem(self, item, slot, ...)
    end

    local OldHas = Inventory.Has
    function Inventory:Has(prefab, amount, checkallcontainers)
        if CFG.EMBER_STORAGE and prefab == "willow_ember" and self.inst.prefab == "willow" then
            local _, pocketcount = OldHas(self, prefab, amount, checkallcontainers)
            local count = GetReservoirCount(self.inst) + (pocketcount or 0)
            return count >= amount, count
        end
        return OldHas(self, prefab, amount, checkallcontainers)
    end

    local OldRemoveItem = Inventory.RemoveItem
    function Inventory:RemoveItem(item, ...)
        if CFG.EMBER_STORAGE and self.inst._et_consume_slot_embers_only
            and item ~= nil and item.prefab == "willow_ember"
            then
            -- Vanilla's private Willow consumer immediately calls :Remove()
            -- on this return value. A no-op removal object safely suppresses
            -- that first pass; ConsumeEmbers performs the real dedicated-first
            -- deduction after the spell succeeds.
            return ET_NOOP_EMBER_REMOVAL
        end
        return OldRemoveItem(self, item, ...)
    end
end

local Stackable = require("components/stackable")
if CFG.EMBER_STORAGE and not Stackable._et_slot_cast_patched then
    Stackable._et_slot_cast_patched = true
    local OldSetStackSize = Stackable.SetStackSize
    function Stackable:SetStackSize(size)
        local item = self.inst
        local inventoryitem = item.components.inventoryitem
        local owner = inventoryitem ~= nil and inventoryitem:GetGrandOwner() or nil
        if owner ~= nil and owner._et_consume_slot_embers_only
            and item.prefab == "willow_ember" then
            return self.stacksize
        end
        return OldSetStackSize(self, size)
    end
end

local InventoryReplica = require("components/inventory_replica")
if not InventoryReplica._et_ember_has_patched then
    InventoryReplica._et_ember_has_patched = true
    local OldHas = InventoryReplica.Has
    function InventoryReplica:Has(prefab, amount, checkallcontainers)
        if CFG.EMBER_STORAGE and prefab == "willow_ember" and self.inst.prefab == "willow" then
            local _, pocketcount = OldHas(self, prefab, amount, checkallcontainers)
            local classified = self.inst._et_ember_classified
            local pouch = classified ~= nil and classified._pouch:value() or nil
            local slotitem = pouch ~= nil and pouch.replica.container ~= nil
                and pouch.replica.container:GetItemInSlot(1) or nil
            local stored = slotitem ~= nil and slotitem.replica.stackable ~= nil
                and slotitem.replica.stackable:StackSize() or (slotitem ~= nil and 1 or 0)
            local count = stored + (pocketcount or 0)
            return count >= amount, count
        end
        return OldHas(self, prefab, amount, checkallcontainers)
    end

end

local function GetEmberStorage(inst)
    return inst ~= nil and inst.components ~= nil and inst.components.et_ember_storage or nil
end

local function HasEmbers(inst, amount)
    local inventory = inst ~= nil and inst.components.inventory or nil
    return inventory ~= nil and inventory:Has("willow_ember", amount) or false
end

local function ConsumeEmbers(inst, amount)
    local storage = GetEmberStorage(inst)
    local count = storage ~= nil and storage:GetCount() or 0
    local fromstorage = math.min(count, amount)
    if fromstorage > 0 then storage:Consume(fromstorage) end
    local left = amount - fromstorage
    if left > 0 and inst.components.inventory ~= nil then
        inst.components.inventory:ConsumeByName("willow_ember", left)
    end
end

local SPELL_COST_BY_ANIM =
{
    fire_throw = TUNING.WILLOW_EMBER_THROW,
    fire_burst = TUNING.WILLOW_EMBER_BURST,
    fire_ball = TUNING.WILLOW_EMBER_BALL,
    fire_frenzy = TUNING.WILLOW_EMBER_FRENZY,
    lunar_fire = TUNING.WILLOW_EMBER_LUNAR,
    shadow_fire = TUNING.WILLOW_EMBER_SHADOW,
}

local function WrapSpellItem(item)
    if item == nil or item._et_wrapped or item.anims == nil or item.anims.idle == nil then
        return
    end
    local cost = SPELL_COST_BY_ANIM[item.anims.idle.anim]
    if cost == nil then
        return
    end
    item._et_wrapped = true
    if CFG.ETERNAL_HEART and item.anims.idle.anim == "fire_frenzy" then
        -- Willow's spell item also caches its label at module load time.
        item.label = string.format(
            "婵犵數濮甸鏍窗濡ゅ懏鏅梻浣侯攰婵倗鍒掗幘宕囨殾閻庡湱濯Σ鑲╃磽娴ｅ壊鍎忛柨鏇畵閸┾偓妞ゆ帒锕︾粔闈浢瑰鍛沪濞ｅ洤锕畷鍫曨敆娴ｅ搫寮?d濠电姷鏁搁崑鐘诲箵椤忓棗绶ゅΔ锝呭暞閸嬶紕鎲搁弬璺ㄦ殾闁哄洢鍨圭粻鐟懊归敐鍫濃偓?d闂傚倸鍊峰ù鍥х暦閻㈢纾绘繛鎴烆焸濞戞ǚ鏋庨煫鍥э攻閻庢椽姊洪棃娑氬妞わ缚鍗冲?,
            ETERNAL_HEART_START_EMBERS,
            ETERNAL_HEART_START_SANITY)
    end
    local oldonselect = item.onselect
    item.onselect = function(inst, ...)
        inst._et_selected_spell_cost = cost
        inst._et_selecting_spell_anim = item.anims.idle.anim
        local result = oldonselect ~= nil and oldonselect(inst, ...) or nil
        if CFG.ETERNAL_HEART and item.anims.idle.anim == "fire_frenzy"
            and inst.components.spellbook ~= nil then
            -- CASTAOE's right-click prompt reads SpellBook:GetSpellName().
            -- Set it after the vanilla callback so cached vanilla text cannot
            -- overwrite the Eternal Heart action name.
            inst.components.spellbook:SetSpellName("婵犵數濮甸鏍窗濡ゅ懏鏅梻浣侯攰婵倗鍒掗幘宕囨殾閻庡湱濯Σ鑲╃磽娴ｅ壊鍎忛柨鏇畵閸┾偓妞ゆ帒锕︾粔闈浢瑰鍛沪濞?)
        end
        inst._et_selecting_spell_anim = nil
        return result
    end
end

local function EternalHeartSpellFn(item, doer, pos)
    local heart = doer ~= nil and doer.components.et_eternal_heart or nil
    if heart == nil then
        return false
    end

    -- Casting the same spell while active is the controller-compatible toggle
    -- off action. It intentionally has no additional resource cost.
    if heart:IsActive() then
        heart:Stop("manual")
        return true
    end

    if not HasEmbers(doer, ETERNAL_HEART_START_EMBERS) then
        return false, "NOT_ENOUGH_EMBERS"
    end
    if doer.components.sanity == nil or doer.components.sanity.current < ETERNAL_HEART_START_SANITY then
        return false, "LOW_SANITY"
    end

    ConsumeEmbers(doer, ETERNAL_HEART_START_EMBERS)
    doer.components.sanity:DoDelta(-ETERNAL_HEART_START_SANITY)
    heart:Start()
    return true
end

AddPrefabPostInit("willow_ember", function(inst)
    if _G.TheWorld ~= nil and _G.TheWorld.ismastersim and inst.components.inventoryitem ~= nil then
        local inventoryitem = inst.components.inventoryitem
        local OldOnDropped = inventoryitem.OnDropped
        inventoryitem.OnDropped = function(self, ...)
            local owner = self:GetGrandOwner()
            if owner ~= nil and owner.prefab == "willow" then
                EmberRouting.MarkDropped(inst, owner, V.EMBER_TRANSFER_GRACE_TIME, GetTime())
            end
            return OldOnDropped(self, ...)
        end

        local stackable = inst.components.stackable
        if stackable ~= nil then
            local OldOnDeStack = stackable.ondestack
            stackable:SetOnDeStack(function(newitem, olditem)
                EmberRouting.CopyState(olditem, newitem)
                if OldOnDeStack ~= nil then
                    OldOnDeStack(newitem, olditem)
                end
            end)
        end

        local OldOnDroppedFn = inst.components.inventoryitem.ondroppedfn
        inst.components.inventoryitem:SetOnDroppedFn(function(item, ...)
            item:RemoveTag("et_reservoir_hold")
            if OldOnDroppedFn ~= nil then
                return OldOnDroppedFn(item, ...)
            end
        end)
    end

    local spellbook = inst.components.spellbook
    if spellbook ~= nil then
        local OldSetItems = spellbook.SetItems
        function spellbook:SetItems(items)
            if items ~= nil then
                for _, item in ipairs(items) do
                    WrapSpellItem(item)
                end
            end
            return OldSetItems(self, items)
        end
        if spellbook.items ~= nil then
            for _, item in ipairs(spellbook.items) do
                WrapSpellItem(item)
            end
        end
    end

    if _G.TheWorld ~= nil and _G.TheWorld.ismastersim and inst.components.aoespell ~= nil then
        local aoespell = inst.components.aoespell
        local OldSetSpellFn = aoespell.SetSpellFn
        function aoespell:SetSpellFn(fn)
            local selectedanim = inst._et_selecting_spell_anim
            if CFG.ETERNAL_HEART and selectedanim == "fire_frenzy" then
                OldSetSpellFn(self, EternalHeartSpellFn)
            elseif fn ~= nil and CFG.EMBER_STORAGE then
                OldSetSpellFn(self, function(item, doer, pos)
                    local cost = item._et_selected_spell_cost or 0
                    if cost > 0 and not HasEmbers(doer, cost) then
                        return false, "NOT_ENOUGH_EMBERS"
                    end
                    doer._et_consume_slot_embers_only = true
                    local success, reason = fn(item, doer, pos)
                    doer._et_consume_slot_embers_only = nil
                    if success and cost > 0 then
                        ConsumeEmbers(doer, cost)
                    end
                    return success, reason
                end)
            else
                OldSetSpellFn(self, fn)
            end
        end
    end

    if CFG.EMBER_ATTRACTION and _G.TheWorld ~= nil and _G.TheWorld.ismastersim then
        QueueEmberAttraction(inst, .35)
        -- A held ember cancels its attraction task. Re-arm it whenever the
        -- real item is manually dropped again.
        inst:ListenForEvent("ondropped", function(item)
            QueueEmberAttraction(item, .1)
        end)
    end

end)

--------------------------------------------------------------------------
-- HUD special ember slot.

AddClassPostConstruct("widgets/inventorybar", function(self)
    if not CFG.EMBER_STORAGE then
        return
    end
    local EmberSlot = require("widgets/etemberslot")

    local function GetEmberSlotOffset(invbar)
        if invbar ~= nil and invbar.inv ~= nil and invbar.inv[1] ~= nil and invbar.inv[2] ~= nil then
            local p1 = invbar.inv[1]:GetPosition()
            local p2 = invbar.inv[2]:GetPosition()
            local spacing = math.abs(p2.x - p1.x)
            if spacing > 0 then
                return spacing
            end
        end
        return 82
    end

    local function HasExtendedInventoryLayout(invbar)
        -- Compatibility guard for inventory overhaul mods (e.g. 45-slot packs):
        -- when they add extra rows/slots, injecting our custom list navigation
        -- can interfere with their own layout math and focus routing.
        return invbar ~= nil and invbar.inv ~= nil and #invbar.inv > 15
    end

    local function AttachSlot(invbar)
        if invbar.owner == nil or invbar.owner.prefab ~= "willow" or invbar.toprow == nil or invbar.inv[1] == nil then
            return
        end
        local classified = invbar.owner._et_ember_classified
        local pouch = classified ~= nil and classified:IsValid() and classified._pouch:value() or nil
        local container = pouch ~= nil and pouch.replica.container or nil
        if container == nil then return end
        local function RefreshEmberSlot()
            if invbar.et_ember_slot ~= nil and invbar.et_ember_slot.inst:IsValid() then
                invbar.et_ember_slot:RefreshTile()
            end
        end
        if invbar.et_ember_slot ~= nil and invbar.et_ember_slot.inst:IsValid() then
            invbar.et_ember_slot:RefreshTile()
            local pos = invbar.inv[1]:GetPosition()
            invbar.et_ember_slot:SetPosition(pos.x - GetEmberSlotOffset(invbar), pos.y, pos.z)
            return
        end
        -- Attach to inventorybar root so this overlay slot does not participate
        -- in third-party toprow size/layout calculations.
        invbar.et_ember_slot = invbar:AddChild(EmberSlot(invbar.owner, container))
        invbar.et_ember_slot.top_align_tip = invbar.inv[1].top_align_tip
        invbar.et_ember_list = HasExtendedInventoryLayout(invbar)
            and nil
            or { invbar.et_ember_slot }
        local pos = invbar.inv[1]:GetPosition()
        invbar.et_ember_slot:SetPosition(pos.x - GetEmberSlotOffset(invbar), pos.y, pos.z)
        invbar.inst:ListenForEvent("itemget", RefreshEmberSlot, pouch)
        invbar.inst:ListenForEvent("itemlose", RefreshEmberSlot, pouch)
        invbar.inst:ListenForEvent("refresh", RefreshEmberSlot, pouch)
        invbar.inst:ListenForEvent("refreshinventory", RefreshEmberSlot, invbar.owner)
        invbar.inst:ListenForEvent("itemget", RefreshEmberSlot, invbar.owner)
        invbar.inst:ListenForEvent("itemlose", RefreshEmberSlot, invbar.owner)

        -- Existing saves can deliver the container's initial itemget before
        -- this HUD widget is constructed. Recheck across the first second so
        -- a pre-filled pouch is visible without requiring a click.
        for _, delay in ipairs({ 0, .1, .35, 1 }) do
            invbar.inst:DoTaskInTime(delay, function()
                if invbar.et_ember_slot ~= nil and invbar.et_ember_slot.inst:IsValid() then
                    invbar.et_ember_slot:RefreshTile()
                end
            end)
        end
    end

    -- Include the native ember slot in directional controller navigation.
    -- From inventory slot 1, LEFT selects it; RIGHT returns to slot 1.
    local OldGetInventoryLists = self.GetInventoryLists
    self.GetInventoryLists = function(invbar, same_container_only)
        local lists = OldGetInventoryLists(invbar, same_container_only)
        if HasExtendedInventoryLayout(invbar) then
            return lists
        end
        local special = invbar.et_ember_list
        if special == nil or special[1] == nil or not special[1].inst:IsValid() then
            return lists
        end

        if not same_container_only
            or invbar.current_list == invbar.inv
            or invbar.current_list == invbar.equip
            or invbar.current_list == special then
            if invbar.current_list == special then
                table.insert(lists, invbar.inv)
            else
                table.insert(lists, special)
            end
        end
        return lists
    end

    local OldRebuild = self.Rebuild
    self.Rebuild = function(invbar, ...)
        local result = OldRebuild(invbar, ...)
        AttachSlot(invbar)
        return result
    end

    if self.toprow ~= nil then
        AttachSlot(self)
    end
    self.inst:ListenForEvent("et_ember_pouch_dirty", function() AttachSlot(self) end, self.owner)
end)

--------------------------------------------------------------------------
-- Damage attribution and one-second Lunar Fire ticks.

local Combat = require("components/combat")
local SPELL_KILL_CREDIT_WINDOW = 2
local function MarkWillowSpellSource(target, willow)
    target._et_ember_spell_source = willow
    target._et_ember_spell_source_until = GetTime() + SPELL_KILL_CREDIT_WINDOW
    if target._et_ember_spell_source_task ~= nil then
        target._et_ember_spell_source_task:Cancel()
    end
    target._et_ember_spell_source_task = target:DoTaskInTime(SPELL_KILL_CREDIT_WINDOW, function(victim)
        victim._et_ember_spell_source = nil
        victim._et_ember_spell_source_until = nil
        victim._et_ember_spell_source_task = nil
    end)
end

local function GetFreshSpellSource(victim)
    if victim ~= nil and victim._et_ember_spell_source_until ~= nil
        and GetTime() <= victim._et_ember_spell_source_until then
        return EmberRouting.ResolveWillow(victim._et_ember_spell_source)
    end
    return nil
end

local function ApplyEternalShadowFear(target, willow)
    local heart = willow ~= nil and willow.components.et_eternal_heart or nil
    if not CFG.ETERNAL_SHADOW_FEAR or heart == nil or not heart:IsActive()
        or target == nil or not target:IsValid()
        or target:HasAnyTag("epic", "player", "companion", "INLIMBO", "notarget")
        or target.components.health == nil or target.components.health:IsDead()
        or target.components.combat == nil
        or willow.components.combat ~= nil and willow.components.combat:IsAlly(target) then
        return
    end
    target.components.health:DoFireDamage(0, willow, false)
    target:PushEvent("epicscare", {
        scarer = willow,
        duration = TUNING.ETERNAL_HEART_SHADOW_FEAR_DURATION or 3,
    })
end

local function ApplyEternalBurn(target, owner, source)
    if not CFG.ETERNAL_HEART or not CFG.ETERNAL_BURN
        or target == nil
        or not target:IsValid()
        or target.components.health == nil
        or target.components.health:IsDead()
        or owner == nil
        or owner.components.et_eternal_heart == nil
        or not owner.components.et_eternal_heart:IsActive() then
        return
    end
    if target.components.et_eternal_burn == nil then
        target:AddComponent("et_eternal_burn")
    end
    target.components.et_eternal_burn:Start(owner, source)
end

local function ResolveEternalHeartOwner(source, doer)
    local candidate = doer ~= nil and doer.prefab == "willow" and doer
        or source ~= nil and source.prefab == "willow" and source
        or source ~= nil and source.prefab == "bernie_big" and source.bernieleader
        or nil
    return candidate ~= nil
        and candidate.components.et_eternal_heart ~= nil
        and candidate.components.et_eternal_heart:IsActive()
        and candidate
        or nil
end

local Burnable = require("components/burnable")
if CFG.ETERNAL_HEART and not Burnable._et_eternal_heart_patched then
    Burnable._et_eternal_heart_patched = true
    local OldIgnite = Burnable.Ignite
    local OldExtinguish = Burnable.Extinguish
    local OldLongUpdate = Burnable.LongUpdate

    function Burnable:Ignite(immediate, source, doer)
        local result = OldIgnite(self, immediate, source, doer)
        local owner = ResolveEternalHeartOwner(source, doer)
        if owner ~= nil then
            ApplyEternalBurn(self.inst, owner, source or owner)
        end
        return result
    end

    function Burnable:Extinguish(...)
        local eternal = self.inst.components.et_eternal_burn
        if eternal ~= nil and eternal:IsOwnerActive() then
            return
        end
        return OldExtinguish(self, ...)
    end

    function Burnable:LongUpdate(dt)
        local eternal = self.inst.components.et_eternal_burn
        if eternal ~= nil and eternal:IsOwnerActive() then
            self:ExtendBurning()
            return
        end
        return OldLongUpdate(self, dt)
    end
end

if not Combat._et_willow_spell_patched then
    Combat._et_willow_spell_patched = true
    local OldDoAttack = Combat.DoAttack
    function Combat:DoAttack(target, weapon, projectile, stimuli, instancemult, instrangeoverride, instpos)
        local eternalshadowfear = CFG.ETERNAL_SHADOW_FEAR
            and self.inst.prefab == "willow"
            and target ~= nil and weapon ~= nil
            and weapon:HasTag("willow_shadow_flame")
            and self:CanHitTarget(target, weapon)
        if (CFG.SPELL_KILL_EMBERS or CFG.LUNAR_FIRE_DAMAGE) and self.inst.prefab == "willow" and target ~= nil and weapon ~= nil then
            if weapon.prefab == "flamethrower_fx" or weapon:HasTag("willow_shadow_flame") then
                MarkWillowSpellSource(target, self.inst)
                target._embersource = self.inst
            end
            if CFG.LUNAR_FIRE_DAMAGE and weapon.prefab == "flamethrower_fx" then
                target._et_lunar_hit_times = target._et_lunar_hit_times or {}
                local last = target._et_lunar_hit_times[self.inst.GUID]
                local now = GetTime()
                if last ~= nil and now - last < 1 then
                    return false
                end
                target._et_lunar_hit_times[self.inst.GUID] = now
                if CFG.ETERNAL_HEART and CFG.ETERNAL_LUNAR_COLD
                    and self.inst.components.et_eternal_heart ~= nil
                    and self.inst.components.et_eternal_heart:IsActive()
                    and target.components.freezable ~= nil then
                    target.components.freezable:AddColdness(TUNING.ETERNAL_HEART_LUNAR_COLDNESS)
                end
            end
        end
        local result = OldDoAttack(self, target, weapon, projectile, stimuli, instancemult, instrangeoverride, instpos)
        if eternalshadowfear and result ~= false then
            ApplyEternalShadowFear(target, self.inst)
        end
        return result
    end
end

AddPrefabPostInit("willow_shadow_flame", function(inst)
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    if CFG.SHADOW_FIRE_DAMAGE and inst.components.weapon ~= nil then
        inst.components.weapon:SetDamage(SHADOW_FIRE_DAMAGE)
    end
    if CFG.SHADOW_FIRE_DAMAGE and inst.components.planardamage ~= nil then
        inst.components.planardamage:SetBaseDamage(SHADOW_FIRE_PLANAR_DAMAGE)
    end
    if CFG.ETERNAL_HEART and inst.settarget ~= nil then
        local OldSetTarget = inst.settarget
        inst.settarget = function(flame, target, life, source)
            local result = OldSetTarget(flame, target, life, source)
            local heart = source ~= nil and source.components.et_eternal_heart or nil
            if heart ~= nil and heart:IsActive() then
                heart:RegisterShadowFlame(flame)
            end
            return result
        end
    end
end)

--------------------------------------------------------------------------
-- Ember quantities, spell kills, and automatic attraction.

local embercommon = require("prefabs/willow_ember_common")
if CFG.EMBER_DROPS then
    embercommon.GetNumEmbers = function(victim)
        return (victim:HasTag("epic") and math.random(EMBER_DROP_BOSS_MIN, EMBER_DROP_BOSS_MAX))
            or (victim:HasTag("largecreature") and EMBER_DROP_LARGE)
            or EMBER_DROP_NORMAL
    end
end

if CFG.SPELL_KILL_EMBERS or CFG.EMBER_ATTRACTION then
embercommon.SpawnEmberAt = function(x, y, z, victim, marksource)
    local ember = SpawnPrefab("willow_ember")
    if ember == nil then
        return
    end
    if marksource then
        ember._embersource = victim ~= nil and victim._embersource or nil
    end
    if victim ~= nil then
        local owner = GetFreshSpellSource(victim)
            or EmberRouting.ResolveWillow(victim._embersource)
        EmberRouting.MarkPriority(ember, owner, V.EMBER_KILL_PRIORITY_TIME, GetTime())
    end
    ember.Transform:SetPosition(x, y, z)
end
end

local EMBER_CREATURE_TAGS = { "animal", "character", "largecreature", "monster", "smallcreature" }

local StartEmberAttraction
local function QueueEmberAttraction(inst, delay)
    if not inst:IsValid() or inst._et_attract_task ~= nil or inst._et_attract_retry_task ~= nil then
        return
    end
    inst._et_attract_retry_task = inst:DoTaskInTime(delay or .5, function(item)
        item._et_attract_retry_task = nil
        StartEmberAttraction(item)
    end)
end

StartEmberAttraction = function(inst)
    if not inst:IsValid() then
        return
    end
    if inst._et_attract_task ~= nil then
        return
    end
    if inst.components.inventoryitem ~= nil and inst.components.inventoryitem:IsHeld() then
        return
    end

    local owner = EmberRouting.SelectOwner(inst, AllPlayers, GetTime(), EMBER_ABSORB_RANGE)
    if owner == nil then
        QueueEmberAttraction(inst, .25)
        return
    end

    local nextretarget = 0
    inst._et_attract_task = inst:DoPeriodicTask(.05, function()
        if not inst:IsValid() then
            return
        end
        if inst.components.inventoryitem ~= nil and inst.components.inventoryitem:IsHeld() then
            inst._et_attract_task:Cancel()
            inst._et_attract_task = nil
            return
        end

        local now = GetTime()
        if now >= nextretarget or not EmberRouting.IsEligible(owner) then
            owner = EmberRouting.SelectOwner(inst, AllPlayers, now, EMBER_ABSORB_RANGE)
            nextretarget = now + .2
            if owner == nil then
                inst._et_attract_task:Cancel()
                inst._et_attract_task = nil
                QueueEmberAttraction(inst, .25)
                return
            end
        end

        local x, y, z = inst.Transform:GetWorldPosition()
        local ox, oy, oz = owner.Transform:GetWorldPosition()
        local dx, dz = ox - x, oz - z
        local dsq = dx * dx + dz * dz
        if dsq > EMBER_ABSORB_RANGE * EMBER_ABSORB_RANGE then
            owner = EmberRouting.SelectOwner(inst, AllPlayers, now, EMBER_ABSORB_RANGE)
            nextretarget = now + .2
            if owner == nil then
                inst._et_attract_task:Cancel()
                inst._et_attract_task = nil
                QueueEmberAttraction(inst, .25)
                return
            end
            ox, oy, oz = owner.Transform:GetWorldPosition()
            dx, dz = ox - x, oz - z
            dsq = dx * dx + dz * dz
        end
        if dsq <= 1 then
            local storage = CFG.EMBER_STORAGE and owner.components.et_ember_storage or nil
            if storage ~= nil then
                inst._et_attract_task:Cancel()
                inst._et_attract_task = nil
                if not storage:GiveItem(inst) and inst:IsValid() then
                    QueueEmberAttraction(inst)
                end
            else
                -- Without the dedicated reservoir, attraction remains useful:
                -- hand the real ember item to Willow's normal inventory. The
                -- base inventory component drops leftovers back to the ground
                -- when a controller player has no available slot.
                inst._et_attract_task:Cancel()
                inst._et_attract_task = nil
                owner.components.inventory:GiveItem(inst)
                if inst:IsValid() and (inst.components.inventoryitem == nil
                    or not inst.components.inventoryitem:IsHeld()) then
                    QueueEmberAttraction(inst)
                end
            end
            return
        end
        local dist = math.sqrt(dsq)
        local step = math.min(dist, .9)
        inst.Transform:SetPosition(x + dx / dist * step, y, z + dz / dist * step)
    end)
end

--------------------------------------------------------------------------
-- Lighter and Bernie durability.

local Fueled = require("components/fueled")
local BaseFueledDoDelta = Fueled.DoDelta
local LIGHTER_FUEL_FLOOR_PERCENT = .001

local function IsCarriedByWillow(inst)
    local item = inst.components.inventoryitem
    local owner = item ~= nil and item:GetGrandOwner() or nil
    return owner ~= nil and owner.prefab == "willow" and not owner:HasTag("playerghost")
end

local function OnLighterFuelPercentChanged(inst, data)
    if inst:HasTag("et_lighter_empty")
        and data ~= nil
        and data.percent ~= nil
        and data.percent > 0.00001 then
        inst:RemoveTag("et_lighter_empty")
    end
end

local function ReturnLighterToInventory(inst, owner)
    local inventory = owner ~= nil and owner.components.inventory or nil
    local equippable = inst.components.equippable
    if inventory == nil or equippable == nil or not equippable:IsEquipped() then
        return
    end

    local preferred_slot = inst.prevslot
    local item = inventory:Unequip(equippable.equipslot)
    if item ~= nil and item:IsValid() then
        -- Unequip only clears the equipment slot; it does not put the entity
        -- back into itemslots. GiveItem restores it to its previous slot when
        -- possible, otherwise the inventory chooses another valid slot.
        inventory:GiveItem(item, preferred_slot, owner:GetPosition())
    end
end

local function EnterEmptyLighterState(inst)
    local fueled = inst.components.fueled
    if fueled == nil then
        return
    end
    fueled.currentfuel = math.max(fueled.currentfuel, fueled.maxfuel * LIGHTER_FUEL_FLOOR_PERCENT)
    fueled:StopConsuming()
    inst:AddTag("et_lighter_empty")
    if inst.components.burnable ~= nil then
        inst.components.burnable:Extinguish()
    end
    local equippable = inst.components.equippable
    if equippable ~= nil and equippable:IsEquipped() then
        local owner = inst.components.inventoryitem ~= nil and inst.components.inventoryitem:GetGrandOwner() or nil
        ReturnLighterToInventory(inst, owner)
    end
end

local function SafeLighterDoDelta(self, amount, doer)
    if amount ~= nil and amount < 0 and self.maxfuel > 0 then
        local floor = self.maxfuel * LIGHTER_FUEL_FLOOR_PERCENT
        if self.currentfuel + amount <= floor then
            amount = floor - self.currentfuel
        end
    end

    local result = BaseFueledDoDelta(self, amount, doer)
    if self.currentfuel <= self.maxfuel * LIGHTER_FUEL_FLOOR_PERCENT * 1.001 then
        EnterEmptyLighterState(self.inst)
    end
    return result
end

AddPrefabPostInit("lighter", function(inst)
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    local fueled = inst.components.fueled
    if fueled == nil then
        return
    end

    inst:ListenForEvent("percentusedchange", OnLighterFuelPercentChanged)

    if CFG.LIGHTER_INDESTRUCTIBLE then
    fueled.DoDelta = SafeLighterDoDelta
    fueled:SetDepletedFn(function() end)
    fueled:SetSectionCallback(function(newsection, oldsection, item)
        if newsection <= 0 then
            -- Fueled:DoDelta checks currentfuel again immediately after this
            -- callback and may call a deletion callback installed by another
            -- mod. Keep a tiny non-zero floor so that removal is impossible,
            -- while the tag below still treats the lighter as empty.
            EnterEmptyLighterState(item)
        else
            item:RemoveTag("et_lighter_empty")
        end
      end)

      if inst.components.equippable ~= nil then
        local equippable = inst.components.equippable
        local oldequip = equippable.onequipfn
        equippable:SetOnEquip(function(item, owner)
            if item:HasTag("et_lighter_empty") or item.components.fueled:IsEmpty() then
                item:DoTaskInTime(0, function()
                    if item:IsValid() and owner:IsValid() and owner.components.inventory ~= nil then
                        ReturnLighterToInventory(item, owner)
                    end
                end)
                return
            end
            if oldequip ~= nil then
                oldequip(item, owner)
            end
        end)
      end
    end

    if CFG.LIGHTER_REGEN then inst:DoPeriodicTask(1, function(item)
        local equippable = item.components.equippable
        if IsCarriedByWillow(item) and (equippable == nil or not equippable:IsEquipped()) and not item.components.fueled:IsFull() then
            item.components.fueled:DoDelta(item.components.fueled.maxfuel / LIGHTER_REGEN_SECONDS)
        end
    end) end
end)

AddPrefabPostInit("bernie_inactive", function(inst)
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    if not (CFG.BERNIE_INDESTRUCTIBLE or CFG.BERNIE_REGEN_ITEM) then
        return
    end
    inst:DoPeriodicTask(1, function(item)
        if CFG.BERNIE_INDESTRUCTIBLE and item._decaytask ~= nil then
            item._decaytask:Cancel()
            item._decaytask = nil
        end
        local equippable = item.components.equippable
        if CFG.BERNIE_REGEN_ITEM and IsCarriedByWillow(item) and (equippable == nil or not equippable:IsEquipped()) and not item.components.fueled:IsFull() then
            item.components.fueled:DoDelta(item.components.fueled.maxfuel / BERNIE_REGEN_SECONDS)
        end
    end)
end)

--------------------------------------------------------------------------
-- Allegiance normalization and percentage Bernie regeneration.

local function HasSkill(updater, name)
    return updater ~= nil and updater:IsActivated(name)
end

local function RefreshPlayerAlignment(inst)
    if not CFG.DUAL_ALIGNMENT or _G.TheWorld == nil or not _G.TheWorld.ismastersim or inst.components.skilltreeupdater == nil then
        return
    end
    local updater = inst.components.skilltreeupdater
    local shadow = HasSkill(updater, "willow_allegiance_shadow_fire") or HasSkill(updater, "willow_allegiance_shadow_bernie")
    local lunar = HasSkill(updater, "willow_allegiance_lunar_fire") or HasSkill(updater, "willow_allegiance_lunar_bernie")
    local resist = inst.components.damagetyperesist
    local bonus = inst.components.damagetypebonus

    inst:RemoveTag("player_shadow_aligned")
    inst:RemoveTag("player_lunar_aligned")
    if resist ~= nil then
        resist:RemoveResist("shadow_aligned", inst, "willow_allegiance_shadow")
        resist:RemoveResist("lunar_aligned", inst, "willow_allegiance_lunar")
    end
    if bonus ~= nil then
        bonus:RemoveBonus("lunar_aligned", inst, "willow_allegiance_shadow")
        bonus:RemoveBonus("shadow_aligned", inst, "willow_allegiance_lunar")
        bonus:RemoveBonus("lunar_aligned", inst, "et_dual_shadow")
        bonus:RemoveBonus("shadow_aligned", inst, "et_dual_lunar")
    end

    if shadow and lunar then
        if bonus ~= nil then
            bonus:AddBonus("lunar_aligned", inst, 1.1, "et_dual_shadow")
            bonus:AddBonus("shadow_aligned", inst, 1.1, "et_dual_lunar")
        end
    elseif shadow then
        inst:AddTag("player_shadow_aligned")
        if resist ~= nil then
            resist:AddResist("shadow_aligned", inst, 0.9, "willow_allegiance_shadow")
        end
        if bonus ~= nil then
            bonus:AddBonus("lunar_aligned", inst, 1.1, "willow_allegiance_shadow")
        end
    elseif lunar then
        inst:AddTag("player_lunar_aligned")
        if resist ~= nil then
            resist:AddResist("lunar_aligned", inst, 0.9, "willow_allegiance_lunar")
        end
        if bonus ~= nil then
            bonus:AddBonus("shadow_aligned", inst, 1.1, "willow_allegiance_lunar")
        end
    end
end

local function RefreshDualBernie(inst)
    if not CFG.DUAL_ALIGNMENT then
        return
    end
    local leader = inst.bernieleader
    if leader == nil or leader.components.skilltreeupdater == nil then
        return
    end
    local updater = leader.components.skilltreeupdater
    local shadow = HasSkill(updater, "willow_allegiance_shadow_bernie")
    local lunar = HasSkill(updater, "willow_allegiance_lunar_bernie")
    local bonus = inst.components.damagetypebonus
    if bonus ~= nil then
        bonus:RemoveBonus("lunar_aligned", inst, "et_dual_shadow")
        bonus:RemoveBonus("shadow_aligned", inst, "et_dual_lunar")
    end
    if not (shadow and lunar) then
        return
    end

    inst:RemoveTag("shadow_aligned")
    inst:RemoveTag("lunar_aligned")
    local resist = inst.components.damagetyperesist
    if resist ~= nil then
        resist:RemoveResist("shadow_aligned", inst, "willow_allegiance_shadow")
        resist:RemoveResist("lunar_aligned", inst, "willow_allegiance_lunar")
    end
    if bonus ~= nil then
        bonus:RemoveBonus("lunar_aligned", inst, "willow_allegiance_shadow")
        bonus:RemoveBonus("shadow_aligned", inst, "willow_allegiance_lunar")
        bonus:AddBonus("lunar_aligned", inst, 1.1, "et_dual_shadow")
        bonus:AddBonus("shadow_aligned", inst, 1.1, "et_dual_lunar")
    end
    if inst.components.planarentity == nil then
        inst:AddComponent("planarentity")
    end
    if inst.components.planardamage == nil then
        inst:AddComponent("planardamage")
    end
    if inst.components.planardefense == nil then
        inst:AddComponent("planardefense")
    end
    inst.components.planardamage:SetBaseDamage(CFG.BERNIE_COMBAT and V.BERNIE_PLANAR_DAMAGE or TUNING.BERNIE_PLANAR_DAMAGE)
    inst.components.planardefense:SetBaseDefense(CFG.BERNIE_COMBAT and V.BERNIE_PLANAR_DEFENCE or TUNING.BERNIE_PLANAR_DEFENCE)
    if inst.current_allegiance ~= nil and inst.current_allegiance:value() == 0 then
        -- Zero tells the original state machine to shrink and re-transform. Keep
        -- Shadow as the stable presentation state while applying both bonuses.
        inst.current_allegiance:set(BERNIEALLEGIANCE.SHADOW)
    end
end

local function IsBernieTauntable(bernie, target)
    local combat = target ~= nil and target.components.combat or nil
    if target == nil
        or target.components.health ~= nil and target.components.health:IsDead()
        or combat == nil
        or combat:TargetIs(bernie)
        or not combat:CanTarget(bernie) then
        return false
    end

    if target:HasTag("shadowcreature") then
        return true
    end

    local leader = bernie.bernieleader
    local updater = leader ~= nil and leader.components.skilltreeupdater or nil
    if updater ~= nil and updater:IsActivated("willow_bernieai")
        and target:HasTag("hostile")
        and (target:HasTag("brightmare")
            or target:HasTag("lunar_aligned")
            or target:HasTag("shadow_aligned")) then
        return true
    end

    local current = combat.target
    return current ~= nil
        and (current:HasTag("player")
            or current:HasTag("companion") and current.prefab ~= bernie.prefab)
end

AddPrefabPostInit("bernie_big", function(inst)
    if _G.TheWorld == nil or not _G.TheWorld.ismastersim then
        return
    end
    if CFG.ETERNAL_HEART and CFG.ETERNAL_BERNIE then
        inst:ListenForEvent("onhitother", function(bernie, data)
            local owner = bernie.bernieleader
            local target = data ~= nil and data.target or nil
            if owner ~= nil and target ~= nil then
                ApplyEternalBurn(target, owner, bernie)
            end
        end)
    end
    if CFG.BERNIE_AI then
        local function Taunt(bernie)
            if bernie.components.health == nil or bernie.components.health:IsDead() then return end
            local x,y,z = bernie.Transform:GetWorldPosition()
            for _, target in ipairs(TheSim:FindEntities(x,y,z,V.BERNIE_TAUNT_RADIUS,{"_combat"},{"INLIMBO","player","companion","epic","notaunt"},{"locomotor","lunarthrall_plant"})) do
                if IsBernieTauntable(bernie, target) then
                    target.components.combat:SetTarget(bernie)
                end
            end
        end
        local function ScheduleTaunt(bernie)
            if bernie._taunttask ~= nil then bernie._taunttask:Cancel() end
            bernie._taunttask = bernie:DoPeriodicTask(V.BERNIE_TAUNT_PERIOD, Taunt, 0)
        end
        ScheduleTaunt(inst)
        local oldload = inst.OnLoad
        inst.OnLoad = function(bernie, data)
            if oldload ~= nil then oldload(bernie, data) end
            ScheduleTaunt(bernie)
        end
    end
    local needs_leader_compat = CFG.DUAL_ALIGNMENT or CFG.BERNIE_HEAL
        or CFG.ETERNAL_HEART or CFG.BERNIE_LOW_HEALTH or CFG.BERNIE_SANITY
    local oldleaderchanged = inst.onLeaderChanged
    if needs_leader_compat and oldleaderchanged ~= nil then
        inst.onLeaderChanged = function(bernie, leader)
            oldleaderchanged(bernie, leader)
            if leader ~= nil then
                bernie._et_willow_owner = leader
            end
            if CFG.BERNIE_HEAL and leader ~= nil and bernie.components.health ~= nil then
                local updater = leader.components.skilltreeupdater
                bernie.components.health:StopRegen()
                if HasSkill(updater, "willow_bernieregen_2") then
                    bernie.components.health:StartRegen(V.BERNIE_HEAL_MODE == "fixed" and 2 or bernie.components.health.maxhealth * BERNIE_HEAL_2, 1)
                elseif HasSkill(updater, "willow_bernieregen_1") then
                    bernie.components.health:StartRegen(V.BERNIE_HEAL_MODE == "fixed" and 1 or bernie.components.health.maxhealth * BERNIE_HEAL_1, 1)
                end
            end
            RefreshDualBernie(bernie)
            if CFG.ETERNAL_HEART and leader ~= nil
                and leader.components.et_eternal_heart ~= nil
                and leader.components.et_eternal_heart:IsActive() then
                leader.components.et_eternal_heart:ApplyBernieBoost(bernie)
            end
        end
    end

    -- Preserve the original owner's ability to soothe Bernie even if the
    -- brain has temporarily released its active follow target.
    local activatable = inst.components.activatable
    if needs_leader_compat and activatable ~= nil then
        local OldCanActivate = activatable.CanActivateFn
        activatable.CanActivateFn = function(bernie, doer)
            if doer ~= nil and doer == bernie._et_willow_owner then
                return true
            end
            return OldCanActivate ~= nil and OldCanActivate(bernie, doer) or false
        end
    end
end)

local function OnWillowEntityDeath(inst, data)
    if not CFG.SPELL_KILL_EMBERS then
        return
    end
    local victim = data ~= nil and data.inst or nil
    if victim == nil or not victim:IsValid() or GetFreshSpellSource(victim) ~= inst or victim.noembertask ~= nil then
        return
    end
    if inst.components.skilltreeupdater == nil or not inst.components.skilltreeupdater:IsActivated("willow_embers") then
        return
    end
    if victim:HasTag("noember") or not victim:HasOneOfTags(EMBER_CREATURE_TAGS) then
        return
    end
    victim.noembertask = victim:DoTaskInTime(5, function(target) target.noembertask = nil end)
    victim._embersource = inst
    embercommon.SpawnEmbersAt(victim, embercommon.GetNumEmbers(victim))
end

local function GetDedicatedEmberSpellbook(player)
    if player == nil or player:HasTag("wonkey") then return nil end
    if _G.TheWorld ~= nil and _G.TheWorld.ismastersim
        and player.components ~= nil and player.components.et_ember_storage ~= nil then
        local container = player.components.et_ember_storage:GetContainer()
        return container ~= nil and container:GetItemInSlot(1) or nil
    end
    local classified = player._et_ember_classified
    local pouch = classified ~= nil and classified:IsValid() and classified._pouch:value() or nil
    local container = pouch ~= nil and pouch.replica.container or nil
    return container ~= nil and container:GetItemInSlot(1) or nil
end

local function TryOpenDedicatedEmberSpellbook(player)
    local hud = player ~= nil and player.HUD or nil
    local controller = player ~= nil and player.components ~= nil and player.components.playercontroller or nil
    local ember = GetDedicatedEmberSpellbook(player)
    if player == nil or player:HasTag("wonkey")
        or hud == nil or controller == nil or ember == nil or not ember:IsValid() then
        return false
    end

    local spellbook = ember.components ~= nil and ember.components.spellbook or nil
    local canuse = spellbook ~= nil and spellbook:CanBeUsedBy(player)
    if not canuse and ember.replica ~= nil and ember.replica.inventoryitem ~= nil then
        canuse = ember.replica.inventoryitem:IsGrandOwner(player)
    end
    if not canuse then
        return false
    end

    ember:PushEvent("willow_ember._updatespells")
    if hud:GetCurrentOpenSpellBook() == ember then
        hud:CloseSpellWheel()
        return true
    end

    local action = _G.BufferedAction(player, nil, _G.ACTIONS.USESPELLBOOK, ember)
    controller:DoAction(action)
    return true
end

EmberSlotShortcutHooks.Install(CFG, TryOpenDedicatedEmberSpellbook)

AddPlayerPostInit(function(inst)
    if inst.prefab ~= "willow" then
        return
    end

    if CFG.NATIVE_SPELLBOOK_LINK then
        local OldGetLinkedSpellbook = inst.getlinkedspellbookfn
        inst.getlinkedspellbookfn = function(player)
            local ember = GetDedicatedEmberSpellbook(player)
            if ember ~= nil and ember:IsValid() and ember.components.spellbook ~= nil
                and ember.components.spellbook:CanBeUsedBy(player) then
                return ember
            end
            return OldGetLinkedSpellbook ~= nil and OldGetLinkedSpellbook(player) or nil
        end
    end

    if _G.TheWorld ~= nil and _G.TheWorld.ismastersim then
        -- Keep this shim for old saves; it has no OnSave data of its own.
        if inst.components.et_ember_reservoir == nil then
            inst:AddComponent("et_ember_reservoir")
        end
        if CFG.ETERNAL_HEART and inst.components.et_eternal_heart == nil then
            inst:AddComponent("et_eternal_heart")
        end
        inst._et_ember_storage_disabled = not CFG.EMBER_STORAGE
        if inst.components.et_ember_storage == nil then
            inst:AddComponent("et_ember_storage")
        end
        if CFG.DUAL_ALIGNMENT then
            inst:ListenForEvent("onactivateskill_server", function()
                inst:DoTaskInTime(0, RefreshPlayerAlignment)
            end)
            inst:ListenForEvent("ondeactivateskill_server", function()
                inst:DoTaskInTime(0, RefreshPlayerAlignment)
            end)
            inst:DoTaskInTime(1, RefreshPlayerAlignment)
        end
        if CFG.SPELL_KILL_EMBERS then
            inst:ListenForEvent("entity_death", function(src, data)
                OnWillowEntityDeath(inst, data)
            end, _G.TheWorld)
        end
        if CFG.ETERNAL_HEART then
            inst:ListenForEvent("onhitother", function(willow, data)
                local weapon = data ~= nil and data.weapon or nil
                local target = data ~= nil and data.target or nil
                if target ~= nil and weapon ~= nil
                    and (weapon.prefab == "flamethrower_fx" or weapon:HasTag("willow_shadow_flame")) then
                    ApplyEternalBurn(target, willow, willow)
                end
            end)
        end
    end
end)
