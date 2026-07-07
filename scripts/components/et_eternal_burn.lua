local EternalBurn = Class(function(self, inst)
    self.inst = inst
    self.owner = nil
    self.source = nil
    self.owners = {}
    self.task = nil
    self.fallbackfx = nil
    self.fallback = false
    self.fireimmune = false
    self.armourbreakfn = nil
    self.hadfiretag = false
    self.startedburning = false
    self.stopping = false
end)

local FALLBACK_FIRE_DAMAGE = TUNING ~= nil and TUNING.ETERNAL_HEART_FALLBACK_DAMAGE or 15

local function Setting(name, default)
    local value = TUNING ~= nil and TUNING[name] or nil
    return value == nil and default or value
end

local function IsOwnerActive(owner)
    return owner ~= nil and owner:IsValid()
        and owner.components.et_eternal_heart ~= nil
        and owner.components.et_eternal_heart:IsActive()
end

local function IsOwnedBernie(attacker, owner)
    return attacker ~= nil and attacker.prefab == "bernie_big"
        and (attacker.bernieleader == owner
            or attacker.components ~= nil and attacker.components.follower ~= nil
                and attacker.components.follower.leader == owner)
end

function EternalBurn:IsArmourBreakAttacker(attacker, weapon)
    for owner in pairs(self.owners) do
        if IsOwnerActive(owner) then
            if attacker == owner then
                if weapon ~= nil and weapon.prefab == "flamethrower_fx" then
                    return Setting("ETERNAL_HEART_ARMOR_BREAK_LUNAR", true) ~= false
                elseif weapon ~= nil and weapon:HasTag("willow_shadow_flame") then
                    return Setting("ETERNAL_HEART_ARMOR_BREAK_SHADOW", true) ~= false
                end
                return true
            elseif Setting("ETERNAL_HEART_ARMOR_BREAK_BERNIE", true) ~= false
                and IsOwnedBernie(attacker, owner) then
                return true
            end
        end
    end
    return false
end

function EternalBurn:InstallArmourBreak()
    local combat = self.inst.components.combat
    if self.armourbreakfn ~= nil or combat == nil
        or Setting("ETERNAL_HEART_ARMOR_BREAK_ENABLED", true) == false then
        return
    end
    self.armourbreakfn = function(target, attacker, weapon)
        if not self:IsOwnerActive() or not self:IsArmourBreakAttacker(attacker, weapon) then
            return 1
        end
        local penetration = target:HasTag("epic")
            and Setting("ETERNAL_HEART_ARMOR_BREAK_BOSS", .15)
            or Setting("ETERNAL_HEART_ARMOR_BREAK_NORMAL", .30)
        return 1 + penetration
    end
    combat:AddConditionExternalDamageTakenMultiplier(self.armourbreakfn)
end

function EternalBurn:RemoveArmourBreak()
    if self.armourbreakfn ~= nil and self.inst.components.combat ~= nil then
        self.inst.components.combat:RemoveConditionExternalDamageTakenMultiplier(self.armourbreakfn)
    end
    self.armourbreakfn = nil
end

function EternalBurn:IsOwnerActive()
    if self.stopping then return false end
    if IsOwnerActive(self.owner) then return true end
    for owner in pairs(self.owners) do
        if IsOwnerActive(owner) then
            self.owner = owner
            self.source = self.owners[owner] or owner
            return true
        end
    end
    return false
end

function EternalBurn:Start(owner, source)
    if owner == nil or not owner:IsValid() then
        return false
    end
    self.owner = owner
    self.source = source or owner
    self.owners[owner] = self.source
    self:InstallArmourBreak()

    local burnable = self.inst.components.burnable
    local health = self.inst.components.health
    self.fireimmune = self.inst:HasTag("fireimmune")
        or health ~= nil and health.GetFireDamageScale ~= nil and health:GetFireDamageScale() <= 0
    self.fallback = burnable == nil or self.fireimmune
    if self.fallback then
        self:StartFallback()
    else
        local wasburning = burnable:IsBurning()
        if not wasburning then
            burnable:Ignite(nil, self.source, owner)
        end
        if burnable:IsBurning() then
            if not wasburning then
                self.startedburning = true
            end
            burnable:ExtendBurning()
        end
    end

    if self.task == nil then
        self.task = self.inst:DoPeriodicTask(.5, function() self:Maintain() end, .5)
    end
    return true
end

function EternalBurn:StartFallback()
    if not self.inst:HasTag("et_eternal_fire_fallback") then
        self.hadfiretag = self.inst:HasTag("fire")
        self.inst:AddTag("et_eternal_fire_fallback")
        self.inst:AddTag("fire")
        if not self.hadfiretag then
            self.inst:PushEvent("onignite", { source = self.source, doer = self.owner })
        end
    end
    if self.fallbackfx == nil or not self.fallbackfx:IsValid() then
        self.fallbackfx = SpawnPrefab("fire")
        if self.fallbackfx ~= nil then
            self.fallbackfx.persists = false
            self.fallbackfx.entity:SetParent(self.inst.entity)
            self.fallbackfx.Transform:SetPosition(0, 0, 0)
            if self.fallbackfx.components.firefx ~= nil then
                self.fallbackfx.components.firefx:SetLevel(1, true)
            end
        end
    end
end

function EternalBurn:Maintain()
    if not self:IsOwnerActive()
        or not self.inst:IsValid()
        or self.inst.components.health ~= nil and self.inst.components.health:IsDead() then
        self:Stop()
        return
    end

    if self.fallback then
        -- DoFireDamage preserves takingfiredamage/startfiredamage, so creatures
        -- whose vanilla brains fear fire retain that behaviour.
        if (TUNING == nil or TUNING.ETERNAL_HEART_COMPAT_DAMAGE_ENABLED ~= false) and self.inst.components.health ~= nil then
            -- instant=false is important: Health:DoFireDamage still establishes
            -- takingfiredamage(low) when the target's fire multiplier is zero.
            -- instant=true would skip fire-immune targets entirely.
            local health = self.inst.components.health
            local amount = FALLBACK_FIRE_DAMAGE * .5
            if self.fireimmune then
                -- Keep the original immunity and low-fire state. Compatibility
                -- damage still respects redirects, absorption and invincibility.
                health:DoFireDamage(0, self.owner, false)
                local ratio = self.inst:HasTag("epic")
                    and Setting("ETERNAL_HEART_FIREIMMUNE_BOSS_DAMAGE", .50)
                    or Setting("ETERNAL_HEART_FIREIMMUNE_NORMAL_DAMAGE", .75)
                if amount > 0 and ratio > 0 then
                    health:DoDelta(-amount * ratio, true,
                        self.owner.nameoverride or self.owner.prefab or "fire",
                        false, self.owner, false)
                end
            else
                health:DoFireDamage(amount, self.owner, false)
            end
        end
    else
        local burnable = self.inst.components.burnable
        if burnable == nil or self.inst:HasTag("fireimmune") then
            self.fallback = true
            self:StartFallback()
        else
            if not burnable:IsBurning() then
                burnable:Ignite(nil, self.source, self.owner)
                if burnable:IsBurning() then
                    self.startedburning = true
                end
            end
            if burnable:IsBurning() then
                burnable:ExtendBurning()
            end
        end
    end
end

function EternalBurn:Stop()
    self.stopping = true
    self:RemoveArmourBreak()
    if self.task ~= nil then
        self.task:Cancel()
        self.task = nil
    end
    if self.fallbackfx ~= nil and self.fallbackfx:IsValid() then
        if self.fallbackfx.components.firefx ~= nil then
            self.fallbackfx.components.firefx:Extinguish(true)
        end
        self.fallbackfx:DoTaskInTime(1, self.fallbackfx.Remove)
    end
    self.fallbackfx = nil
    self.inst:RemoveTag("et_eternal_fire_fallback")
    if not self.hadfiretag then
        self.inst:RemoveTag("fire")
        if self.fallback then
            self.inst:PushEvent("onextinguish")
        end
    end
    self.hadfiretag = false
    local burnable = self.inst.components.burnable
    if self.startedburning and burnable ~= nil and burnable:IsBurning() then
        burnable:Extinguish()
    end
    self.startedburning = false
    self.owner = nil
    self.source = nil
    self.owners = {}
    self.fallback = false
    self.fireimmune = false
    self.stopping = false
end

function EternalBurn:OnRemoveFromEntity()
    self:Stop()
end

return EternalBurn
