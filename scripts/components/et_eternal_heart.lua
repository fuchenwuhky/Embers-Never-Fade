local ok, LifecycleGuards = pcall(require, "core/lifecycle_guards")
if not ok then
    LifecycleGuards = require("lifecycle_guards")
end

local EternalHeart = Class(function(self, inst)
    self.inst = inst
    self.active = false
    self.elapsed = 0
    self.draintask = nil
    self.maintaintask = nil
    self.fx = nil
    self.freeze_redirect = nil
    self.old_freeze_redirect = nil
    self.old_can_be_pinned = nil
    self.spelllocks = {}
    self.shadowflames = 0
    self.shadowendtask = nil
    self.lunarendtask = nil
    self.boostedbernies = {}
    self.bernietaunttask = nil
    self.had_firefrenzy_tag = false

    LifecycleGuards.BindCommonCharacterStops(inst, self, function(reason)
        self:Stop(reason)
    end)
    LifecycleGuards.Listen(inst, self, "stopchannelcast", function()
        if self.active and self.spelllocks.lunar_fire then
            self:EndSpellLock("lunar_fire")
        end
    end)
end)

local SPEED_KEY = "et_eternal_heart"
local COMFORTABLE_TEMPERATURE = TUNING.ETERNAL_HEART_TEMPERATURE or 35
local function Enabled(name) return TUNING[name] ~= false end

function EternalHeart:IsActive()
    return self.active
end

function EternalHeart:Start()
    if self.active or self.inst:HasTag("playerghost") then
        return false
    end

    self.active = true
    self.elapsed = 0
    self.had_firefrenzy_tag = self.inst:HasTag("firefrenzy")
    self.inst:AddTag("et_eternal_heart")
    self.inst:AddTag("firefrenzy")

    if self.inst.components.locomotor ~= nil then
        self.inst.components.locomotor:SetExternalSpeedMultiplier(
            self.inst, SPEED_KEY, 1 + (TUNING.ETERNAL_HEART_SPEED_BONUS or .25))
    end
    if Enabled("ETERNAL_HEART_SLEEP_IMMUNITY") and self.inst.components.grogginess ~= nil then
        self.inst.components.grogginess:AddImmunitySource(self)
    end
    if Enabled("ETERNAL_HEART_FREEZE_IMMUNITY") and self.inst.components.freezable ~= nil then
        self.old_freeze_redirect = self.inst.components.freezable.redirectfn
        self.freeze_redirect = function(target, coldness, freezetime, nofreeze)
            if self.active then
                return true
            end
            return self.old_freeze_redirect ~= nil
                and self.old_freeze_redirect(target, coldness, freezetime, nofreeze)
                or false
        end
        self.inst.components.freezable:SetRedirectFn(self.freeze_redirect)
        self.inst.components.freezable:Unfreeze()
    end
    if Enabled("ETERNAL_HEART_PIN_IMMUNITY") and self.inst.components.pinnable ~= nil then
        self.old_can_be_pinned = self.inst.components.pinnable.canbepinned
        self.inst.components.pinnable.canbepinned = false
        if self.inst.components.pinnable:IsStuck() then
            self.inst.components.pinnable:Unstick()
        end
    end

    self.fx = Enabled("ETERNAL_HEART_FX_ENABLED") and SpawnPrefab("et_eternal_heart_fx") or nil
    if self.fx ~= nil then
        self.fx.entity:SetParent(self.inst.entity)
    end

    self.draintask = self.inst:DoPeriodicTask(1, function() self:DrainTick() end, 1)
    self.maintaintask = self.inst:DoPeriodicTask(.5, function() self:Maintain() end, 0)
    if Enabled("ETERNAL_HEART_BERNIE_ENABLED") and self.inst.bigbernies ~= nil then
        for bernie in pairs(self.inst.bigbernies) do
            self:ApplyBernieBoost(bernie)
        end
    end
    if Enabled("ETERNAL_HEART_BERNIE_ENABLED") and Enabled("ETERNAL_HEART_BERNIE_TAUNT_ENABLED") then
        self.bernietaunttask = self.inst:DoPeriodicTask(
            TUNING.ETERNAL_HEART_BERNIE_TAUNT_PERIOD or 1,
            function() self:TauntWithBernies() end, 0)
    end
    self.inst:PushEvent("et_eternal_heart_started")
    return true
end

function EternalHeart:DrainTick()
    if not self.active then
        return
    end

    self.elapsed = self.elapsed + 1
    local phase1time = TUNING.ETERNAL_HEART_PHASE1_TIME or 30
    if Enabled("ETERNAL_HEART_PHASE2_FX_ENABLED") and self.elapsed == phase1time and self.fx ~= nil and self.fx:IsValid()
        and self.fx.SetPhase2 ~= nil then
        self.fx:SetPhase2(true)
    end
    local cost = self.elapsed > phase1time
        and (TUNING.ETERNAL_HEART_PHASE2_DRAIN or 2)
        or (TUNING.ETERNAL_HEART_PHASE1_DRAIN or 1)
    local storage = self.inst.components.et_ember_storage
    local legacy = storage == nil and self.inst.components.et_ember_reservoir or nil
    local inventory = self.inst.components.inventory

    local stored = storage ~= nil and storage:GetCount()
        or legacy ~= nil and (legacy.GetCount ~= nil and legacy:GetCount() or legacy.count or 0)
        or 0
    local pockets = 0
    if inventory ~= nil then
        for _, item in pairs(inventory.itemslots) do
            if item.prefab == "willow_ember" then
                pockets = pockets + (item.components.stackable ~= nil and item.components.stackable:StackSize() or 1)
            end
        end
        local active = inventory:GetActiveItem()
        if active ~= nil and active.prefab == "willow_ember" then
            pockets = pockets + (active.components.stackable ~= nil and active.components.stackable:StackSize() or 1)
        end
    end
    if stored + pockets < cost then
        self:Stop("no_embers")
    else
        local take = math.min(stored, cost)
        if take > 0 then
            if storage ~= nil then storage:Consume(take) else legacy:Consume(take) end
        end
        if cost > take then inventory:ConsumeByName("willow_ember", cost - take) end
    end
end

function EternalHeart:BeginSpellLock(spellname)
    self.spelllocks[spellname] = true
    if spellname == "lunar_fire" then
        if self.lunarendtask ~= nil then
            self.lunarendtask:Cancel()
        end
        -- Vanilla starts cooldown before StartChanneling. If channel start
        -- loses a same-frame race, stopchannelcast is never emitted.
        -- The configurable lunar stream can last up to ten seconds.  Keep the
        -- fallback beyond its real duration; a fixed six-second timeout would
        -- unlock recasting while a long stream was still active.
        self.lunarendtask = self.inst:DoTaskInTime(
            (TUNING.WILLOW_LUNAR_FIRE_TIME or 5) + 1,
            function()
            self.lunarendtask = nil
            if self.spelllocks.lunar_fire then
                self:EndSpellLock("lunar_fire")
            end
        end)
    elseif spellname == "shadow_fire" then
        self.shadowflames = 0
        if self.shadowendtask ~= nil then
            self.shadowendtask:Cancel()
        end
        -- Safety fallback for a cast that is interrupted before its flames
        -- are spawned. Normal completion is driven by flame removal below.
        self.shadowendtask = self.inst:DoTaskInTime(6, function()
            self.shadowendtask = nil
            if self.spelllocks.shadow_fire then
                self:EndSpellLock("shadow_fire")
            end
        end)
    end
end

function EternalHeart:RegisterShadowFlame(flame)
    if not self.active or not self.spelllocks.shadow_fire or flame._et_shadow_registered then
        return
    end
    flame._et_shadow_registered = true
    self.shadowflames = self.shadowflames + 1
    flame:ListenForEvent("onremove", function()
        self:UnregisterShadowFlame()
    end)
end

function EternalHeart:UnregisterShadowFlame()
    self.shadowflames = math.max(0, self.shadowflames - 1)
    if self.shadowflames == 0 and self.spelllocks.shadow_fire then
        if self.shadowendtask ~= nil then
            self.shadowendtask:Cancel()
        end
        -- Initial flames are staggered by up to .2 seconds. A short grace
        -- period prevents a transient zero count from ending the group early.
        self.shadowendtask = self.inst:DoTaskInTime(.25, function()
            self.shadowendtask = nil
            if self.shadowflames == 0 and self.spelllocks.shadow_fire then
                self:EndSpellLock("shadow_fire")
            end
        end)
    end
end

function EternalHeart:EndSpellLock(spellname)
    self.spelllocks[spellname] = nil
    if spellname == "lunar_fire" and self.lunarendtask ~= nil then
        self.lunarendtask:Cancel()
        self.lunarendtask = nil
    elseif spellname == "shadow_fire" and self.shadowendtask ~= nil then
        self.shadowendtask:Cancel()
        self.shadowendtask = nil
    end
    local cooldowns = self.inst.components.spellbookcooldowns
    if cooldowns ~= nil then
        self._ending_spell_lock = true
        cooldowns:StopSpellCooldown(spellname)
        local gap = spellname == "lunar_fire"
            and (TUNING.ETERNAL_HEART_LUNAR_GAP or 3)
            or (TUNING.ETERNAL_HEART_SHADOW_GAP or 3)
        cooldowns:RestartSpellCooldown(spellname, gap)
        self._ending_spell_lock = nil
    end
end

function EternalHeart:Maintain()
    if not self.active then
        return
    end
    if self.inst.components.health ~= nil and self.inst.components.health:IsDead() then
        self:Stop("death")
        return
    end
    if Enabled("ETERNAL_HEART_TEMPERATURE_ENABLED") and self.inst.components.temperature ~= nil then
        self.inst.components.temperature:SetTemperature(COMFORTABLE_TEMPERATURE)
    end
    if Enabled("ETERNAL_HEART_BERNIE_ENABLED") and self.inst.bigbernies ~= nil then
        for bernie in pairs(self.inst.bigbernies) do
            self:ApplyBernieBoost(bernie)
        end
    end
    for bernie in pairs(self.boostedbernies) do
        if not bernie:IsValid() then
            self.boostedbernies[bernie] = nil
        elseif bernie.bernieleader ~= self.inst then
            local data = self.boostedbernies[bernie]
            self:RemoveBernieBoost(bernie, data)
            self.boostedbernies[bernie] = nil
        elseif bernie.components.health ~= nil and not bernie.components.health:IsDead() then
            -- Maintain runs twice per second; the setting is expressed per second.
            bernie.components.health:DoDelta(
                bernie.components.health.maxhealth * (TUNING.ETERNAL_HEART_BERNIE_HEAL or .05) * .5,
                true,
                "eternal_heart")
            local data = self.boostedbernies[bernie]
            if Enabled("ETERNAL_HEART_BERNIE_FIRE_ENABLED") then self:MaintainBernieFire(bernie, data) end
        end
    end
end

function EternalHeart:MaintainBernieFire(bernie, data)
    if not Enabled("ETERNAL_HEART_BERNIE_FIRE_ENABLED") then return end
    if bernie.fire_thorns_task ~= nil then
        if GetTime() >= (data.nextfirerefresh or 0) then
            -- Refresh Bernie's original 20-second fire without duplicating FX.
            bernie:PushEvent("onlighterlight")
            data.nextfirerefresh = GetTime() + 10
        end
        return
    end

    if bernie.fire_fx ~= nil and bernie.fire_fx:IsValid() then
        return -- Our fallback fire has no expiry task and needs no refresh.
    end

    -- Prefer Bernie's original event. It creates fire_thorns_task when the
    -- vanilla Burning Bernie skill is active.
    if bernie:HasTag("canlight") then
        bernie:PushEvent("onlighterlight")
        if bernie.fire_thorns_task ~= nil then
            data.startedvanillafire = true
            data.nextfirerefresh = GetTime() + 10
            return
        end
    end

    -- Eternal Heart promises a burning Bernie even if that separate vanilla
    -- skill was not selected. Reuse the original FX and reflect component.
    bernie.fire_fx = SpawnPrefab("bernie_big_fire")
    if bernie.fire_fx ~= nil then
        bernie.fire_fx.entity:SetParent(bernie.entity)
        if bernie:HasTag("shadow_aligned") then
            bernie.fire_fx.AnimState:SetBuild("bernie_fire_fx_shadow_build")
            bernie.fire_fx.AnimState:SetMultColour(0, 0, 0, .5)
        elseif bernie:HasTag("lunar_aligned") then
            bernie.fire_fx.AnimState:SetBuild("bernie_fire_fx_lunar_build")
            bernie.fire_fx.AnimState:SetMultColour(.3, .3, .3, .3)
        end
        bernie.fire_fx.AnimState:SetFinalOffset(-3)
    end
    if bernie.components.damagereflect == nil then
        bernie:AddComponent("damagereflect")
        bernie.components.damagereflect:SetDefaultDamage(
            TUNING.ETERNAL_HEART_BERNIE_REFLECT or TUNING.BERNIE_BURNING_REFLECT_DAMAGE)
        data.addedreflect = true
    end
    bernie:RemoveTag("canlight")
    data.customfire = true
end

function EternalHeart:ApplyBernieBoost(bernie)
    if not Enabled("ETERNAL_HEART_BERNIE_ENABLED") or bernie == nil or not bernie:IsValid() or self.boostedbernies[bernie] ~= nil then
        return
    end
    local data = {
        -- Do not destroy a vanilla Burning Bernie state which was already
        -- active before Eternal Heart took temporary control of it.
        hadfiretask = bernie.fire_thorns_task ~= nil,
        hadreflect = bernie.components.damagereflect ~= nil,
        hadcanlight = bernie:HasTag("canlight"),
    }
    self.boostedbernies[bernie] = data
    if bernie.components.combat ~= nil then
        bernie.components.combat.externaldamagemultipliers:SetModifier(
            self.inst,
            1 + (TUNING.ETERNAL_HEART_BERNIE_DAMAGE or .3),
            "et_eternal_heart")
        data.attackperiod = bernie.components.combat.min_attack_period
        bernie.components.combat:SetAttackPeriod(
            data.attackperiod / (1 + (TUNING.ETERNAL_HEART_BERNIE_ATTACK_SPEED or .2)))
    end
    if bernie.components.locomotor ~= nil then
        bernie.components.locomotor:SetExternalSpeedMultiplier(
            self.inst,
            "et_eternal_heart",
            1 + (TUNING.ETERNAL_HEART_BERNIE_SPEED or .2))
    end
    if Enabled("ETERNAL_HEART_BERNIE_FIRE_ENABLED") then self:MaintainBernieFire(bernie, data) end
end

function EternalHeart:TauntWithBernies()
    local canttags = { "INLIMBO", "player", "companion", "notaunt" }
    for bernie in pairs(self.boostedbernies) do
        if bernie:IsValid() and bernie.components.health ~= nil and not bernie.components.health:IsDead() then
            local x, y, z = bernie.Transform:GetWorldPosition()
            for _, target in ipairs(TheSim:FindEntities(
                x, y, z, TUNING.ETERNAL_HEART_BERNIE_TAUNT_RADIUS or 16,
                { "_combat" }, canttags)) do
                local combat = target.components.combat
                local current = combat ~= nil and combat.target or nil
                local isengaged = current ~= nil
                    and (current:HasTag("player") or current:HasTag("companion"))
                local iswillowtarget = self.inst.components.combat ~= nil
                    and self.inst.components.combat.target == target
                if combat ~= nil and (isengaged or iswillowtarget)
                    and combat:CanTarget(bernie) and not combat:IsAlly(bernie) then
                    combat:SetTarget(bernie)
                end
            end
        end
    end
end

function EternalHeart:RemoveBernieBoost(bernie, data)
    if bernie == nil or not bernie:IsValid() then
        return
    end
    if bernie.components.combat ~= nil then
        bernie.components.combat.externaldamagemultipliers:RemoveModifier(self.inst, "et_eternal_heart")
        if data.attackperiod ~= nil then
            bernie.components.combat:SetAttackPeriod(data.attackperiod)
        end
    end
    if bernie.components.locomotor ~= nil then
        bernie.components.locomotor:RemoveExternalSpeedMultiplier(self.inst, "et_eternal_heart")
    end
    -- Eternal Heart repeatedly refreshes Bernie's vanilla 20-second fire.
    -- End that same vanilla state when the mode ends instead of leaving a
    -- refreshed timer burning after the owner has returned to normal.
    if data.startedvanillafire and not data.hadfiretask and bernie.fire_thorns_task ~= nil then
        bernie.fire_thorns_task:Cancel()
        bernie.fire_thorns_task = nil
    end
    if (data.customfire or data.startedvanillafire and not data.hadfiretask)
        and bernie.fire_fx ~= nil and bernie.fire_fx:IsValid()
        and bernie.fire_fx.EndBernieFire ~= nil then
        bernie.fire_fx:EndBernieFire()
        bernie.fire_fx = nil
    end
    if (data.addedreflect or data.startedvanillafire and not data.hadreflect)
        and bernie.components.damagereflect ~= nil then
        bernie:RemoveComponent("damagereflect")
    end
    local updater = self.inst.components.skilltreeupdater
    if data.hadfiretask then
        -- The original timer was refreshed while the mode was active. Leave
        -- that native state to expire through Klei's own cleanup callback.
    elseif updater ~= nil and updater:IsActivated("willow_burnignbernie") then
        bernie:AddTag("canlight")
    elseif data.hadcanlight then
        bernie:AddTag("canlight")
    else
        bernie:RemoveTag("canlight")
    end
end

function EternalHeart:Stop(reason)
    if not self.active then
        return false
    end

    self.active = false
    self.elapsed = 0
    self.inst:RemoveTag("et_eternal_heart")
    if not self.had_firefrenzy_tag then
        self.inst:RemoveTag("firefrenzy")
    end
    self.had_firefrenzy_tag = false

    if self.inst.components.locomotor ~= nil then
        self.inst.components.locomotor:RemoveExternalSpeedMultiplier(self.inst, SPEED_KEY)
    end
    if self.inst.components.grogginess ~= nil then
        self.inst.components.grogginess:RemoveImmunitySource(self)
    end
    if self.inst.components.freezable ~= nil
        and self.inst.components.freezable.redirectfn == self.freeze_redirect then
        self.inst.components.freezable:SetRedirectFn(self.old_freeze_redirect)
    end
    self.freeze_redirect = nil
    self.old_freeze_redirect = nil
    if self.inst.components.pinnable ~= nil and self.old_can_be_pinned ~= nil then
        self.inst.components.pinnable.canbepinned = self.old_can_be_pinned
    end
    self.old_can_be_pinned = nil
    if self.shadowendtask ~= nil then
        self.shadowendtask:Cancel()
        self.shadowendtask = nil
    end
    if self.lunarendtask ~= nil then
        self.lunarendtask:Cancel()
        self.lunarendtask = nil
    end
    self.shadowflames = 0
    local cooldowns = self.inst.components.spellbookcooldowns
    if cooldowns ~= nil then
        for spellname in pairs(self.spelllocks) do
            local spellhash = type(spellname) == "string" and hash(spellname) or spellname
            local current = cooldowns.cooldowns ~= nil and cooldowns.cooldowns[spellhash] or nil
            local cooldown = current ~= nil and current.GetLength ~= nil and current:GetLength() or nil
            if cooldown == nil then
                cooldown = spellname == "lunar_fire"
                    and TUNING.WILLOW_LUNAR_FIRE_COOLDOWN
                    or TUNING.WILLOW_SHADOW_FIRE_COOLDOWN
            end
            cooldowns:StopSpellCooldown(spellname)
            cooldowns:RestartSpellCooldown(spellname, cooldown)
        end
    end
    self.spelllocks = {}
    if self.draintask ~= nil then
        self.draintask:Cancel()
        self.draintask = nil
    end
    if self.maintaintask ~= nil then
        self.maintaintask:Cancel()
        self.maintaintask = nil
    end
    if self.bernietaunttask ~= nil then
        self.bernietaunttask:Cancel()
        self.bernietaunttask = nil
    end
    for bernie, data in pairs(self.boostedbernies) do
        self:RemoveBernieBoost(bernie, data)
    end
    self.boostedbernies = {}
    if self.fx ~= nil and self.fx:IsValid() then
        if self.fx.Kill ~= nil then
            self.fx:Kill()
        else
            self.fx:Remove()
        end
    end
    self.fx = nil
    self.inst:PushEvent("et_eternal_heart_stopped", { reason = reason })
    return true
end

function EternalHeart:OnRemoveFromEntity()
    LifecycleGuards.Clear(self.inst, self)
    self:Stop("component_removed")
end

return EternalHeart
