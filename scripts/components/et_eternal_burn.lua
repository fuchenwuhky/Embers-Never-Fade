local EternalBurn = Class(function(self, inst)
    self.inst = inst
    self.owner = nil
    self.source = nil
    self.task = nil
    self.fallbackfx = nil
    self.fallback = false
    self.hadfiretag = false
    self.stopping = false
end)

local FALLBACK_FIRE_DAMAGE = TUNING ~= nil and TUNING.ETERNAL_HEART_FALLBACK_DAMAGE or 15

function EternalBurn:IsOwnerActive()
    return not self.stopping
        and self.owner ~= nil
        and self.owner:IsValid()
        and self.owner.components.et_eternal_heart ~= nil
        and self.owner.components.et_eternal_heart:IsActive()
end

function EternalBurn:Start(owner, source)
    if owner == nil or not owner:IsValid() then
        return false
    end
    self.owner = owner
    self.source = source or owner

    local burnable = self.inst.components.burnable
    self.fallback = burnable == nil or self.inst:HasTag("fireimmune")
    if self.fallback then
        self:StartFallback()
    else
        if not burnable:IsBurning() then
            burnable:Ignite(nil, self.source, owner)
        end
        if burnable:IsBurning() then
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
            self.inst.components.health:DoFireDamage(FALLBACK_FIRE_DAMAGE * .5, self.owner, false)
        end
    else
        local burnable = self.inst.components.burnable
        if burnable == nil or self.inst:HasTag("fireimmune") then
            self.fallback = true
            self:StartFallback()
        else
            if not burnable:IsBurning() then
                burnable:Ignite(nil, self.source, self.owner)
            end
            if burnable:IsBurning() then
                burnable:ExtendBurning()
            end
        end
    end
end

function EternalBurn:Stop()
    self.stopping = true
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
    if burnable ~= nil and burnable:IsBurning() then
        burnable:Extinguish()
    end
    self.owner = nil
    self.source = nil
    self.fallback = false
    self.stopping = false
end

function EternalBurn:OnRemoveFromEntity()
    self:Stop()
end

return EternalBurn
