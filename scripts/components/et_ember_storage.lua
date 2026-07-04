local EmberStorage = Class(function(self, inst)
    self.inst = inst
    self.pouch = nil
    self.classified = nil
    self.pending_count = nil
    self.disabled = inst._et_ember_storage_disabled == true
    if not self.disabled then
        inst:DoTaskInTime(0, function() self:EnsurePouch() end)
    end
end)

function EmberStorage:EnsurePouch()
    if self.disabled then return nil end
    if self.pouch ~= nil and self.pouch:IsValid() then
        return self.pouch
    end
    local pouch = SpawnPrefab("et_ember_pouch")
    if pouch == nil then return nil end
    pouch.entity:SetParent(self.inst.entity)
    pouch.Transform:SetPosition(0, 0, 0)
    pouch.components.inventoryitem.owner = self.inst
    pouch:PushEvent("onputininventory", self.inst)
    -- This HUD slot is not opened through Container:Open, so explicitly send
    -- its native container classified to the owning Willow client.
    if pouch.replica.container ~= nil and pouch.replica.container.classified ~= nil then
        pouch.replica.container.classified.Network:SetClassifiedTarget(self.inst)
    end
    self.pouch = pouch

    if self.classified == nil or not self.classified:IsValid() then
        self.classified = SpawnPrefab("et_ember_classified")
        self.classified.entity:SetParent(self.inst.entity)
        self.classified.Network:SetClassifiedTarget(self.inst)
        self.classified._owner:set(self.inst)
        self.inst._et_ember_classified = self.classified
    end
    self.classified._pouch:set(pouch)

    if self.pending_count ~= nil and self.pending_count > 0 then
        local ember = SpawnPrefab("willow_ember")
        if ember ~= nil then
            ember.components.stackable:SetStackSize(self.pending_count)
            pouch.components.container:GiveItem(ember, 1)
        end
        self.pending_count = nil
    end
    self.inst:PushEvent("et_ember_pouch_dirty")
    return pouch
end

function EmberStorage:GetContainer()
    local pouch = self:EnsurePouch()
    return pouch ~= nil and pouch.components.container or nil
end

function EmberStorage:GetCount()
    local container = self:GetContainer()
    local item = container ~= nil and container:GetItemInSlot(1) or nil
    return item ~= nil and item.components.stackable ~= nil and item.components.stackable:StackSize() or (item ~= nil and 1 or 0)
end

function EmberStorage:Has(amount)
    return self:GetCount() >= (amount or 1)
end

function EmberStorage:GiveItem(item)
    if item == nil or not item:IsValid() or item.prefab ~= "willow_ember" then return false end
    local container = self:GetContainer()
    return container ~= nil and container:GiveItem(item, 1, nil, false) or false
end

function EmberStorage:Add(amount)
    amount = math.max(0, math.floor(amount or 0))
    if amount <= 0 then return 0 end
    local ember = SpawnPrefab("willow_ember")
    if ember == nil then return 0 end
    ember.components.stackable:SetStackSize(amount)
    if self:GiveItem(ember) then return amount end
    ember:Remove()
    return 0
end

function EmberStorage:Consume(amount)
    amount = math.max(0, math.floor(amount or 0))
    if amount <= 0 then return true end
    local container = self:GetContainer()
    if container == nil or not self:Has(amount) then return false end
    container:ConsumeByName("willow_ember", amount)
    return true
end

function EmberStorage:OnSave()
    if self.disabled then return nil end
    local count = self:GetCount()
    return count > 0 and { count = count } or nil
end

function EmberStorage:OnLoad(data)
    -- `count` is intentionally compatible with the former reservoir component.
    self.pending_count = data ~= nil and math.max(0, math.floor(data.count or 0)) or 0
    if self.disabled then
        local count = self.pending_count
        self.pending_count = nil
        if count > 0 then
            self.inst:DoTaskInTime(0, function(inst)
                local ember = SpawnPrefab("willow_ember")
                if ember == nil then return end
                ember.components.stackable:SetStackSize(count)
                if inst.components.inventory == nil or not inst.components.inventory:GiveItem(ember) then
                    ember.Transform:SetPosition(inst.Transform:GetWorldPosition())
                end
            end)
        end
        return
    end
    self.inst:DoTaskInTime(0, function() self:EnsurePouch() end)
end

function EmberStorage:OnRemoveFromEntity()
    if self.pouch ~= nil and self.pouch:IsValid() then
        self.pouch:Remove()
    end
    if self.classified ~= nil and self.classified:IsValid() then self.classified:Remove() end
end

return EmberStorage
