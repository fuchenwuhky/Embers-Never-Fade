local EmberStorage = Class(function(self, inst)
    self.inst = inst
    self.pouch = nil
    self.classified = nil
    self.pending_count = nil
    self.last_count = 0
    self.disabled = inst._et_ember_storage_disabled == true
    if not self.disabled then
        inst:DoTaskInTime(0, function() self:EnsurePouch() end)
    end
end)

function EmberStorage:UnwatchSlotEmber()
    if self._slot_ember ~= nil and self._slot_ember:IsValid()
        and self._slot_ember_stackfn ~= nil then
        self._slot_ember:RemoveEventCallback("stacksizechange", self._slot_ember_stackfn)
    end
    self._slot_ember = nil
    self._slot_ember_stackfn = nil
end

function EmberStorage:WatchSlotEmber(item)
    if self._slot_ember == item then
        return
    end
    self:UnwatchSlotEmber()
    if item == nil or not item:IsValid() or item.prefab ~= "willow_ember" then
        return
    end
    self._slot_ember = item
    self._slot_ember_stackfn = function()
        self:SyncCount()
    end
    item:ListenForEvent("stacksizechange", self._slot_ember_stackfn)
end

function EmberStorage:PublishCount()
    if self.disabled then
        return 0
    end
    local container = self.pouch ~= nil and self.pouch:IsValid()
        and self.pouch.components.container or nil
    local item = container ~= nil and container:GetItemInSlot(1) or nil
    local count = item ~= nil and item.components.stackable ~= nil
        and item.components.stackable:StackSize() or (item ~= nil and 1 or 0)
    self.last_count = count
    if self.classified ~= nil and self.classified:IsValid() and self.classified._count ~= nil then
        self.classified._count:set(count)
    end
    return count
end

function EmberStorage:SyncCount()
    self:PublishCount()
    self.inst:PushEvent("et_ember_pouch_dirty")
end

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
    pouch:ListenForEvent("itemget", function(containerinst, data)
        local item = data ~= nil and data.item or nil
        if item ~= nil and item.prefab == "willow_ember" then
            item.persists = false
            self:WatchSlotEmber(item)
        end
        self:SyncCount()
    end)
    pouch:ListenForEvent("itemlose", function(containerinst, data)
        local item = data ~= nil and data.prev_item or nil
        if item ~= nil and item:IsValid() and item.prefab == "willow_ember" then
            -- Once the item leaves the hidden pouch it must return to normal
            -- inventory/world persistence.
            item.persists = true
        end
        if self._slot_ember == item then
            self:UnwatchSlotEmber()
        end
        self:SyncCount()
    end)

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
            -- The component count is the canonical cross-shard save. Never
            -- let the hidden real item persist independently on the old shard.
            ember.persists = false
        end
        self.last_count = self.pending_count
    end
    self.pending_count = nil
    local container = pouch.components.container
    local existing = container ~= nil and container:GetItemInSlot(1) or nil
    if existing ~= nil then
        self:WatchSlotEmber(existing)
    end
    self:SyncCount()
    return pouch
end

function EmberStorage:GetContainer()
    local pouch = self:EnsurePouch()
    return pouch ~= nil and pouch.components.container or nil
end

function EmberStorage:GetCount()
    local container = self.pouch ~= nil and self.pouch:IsValid()
        and self.pouch.components.container or nil
    local item = container ~= nil and container:GetItemInSlot(1) or nil
    local count = item ~= nil and item.components.stackable ~= nil
        and item.components.stackable:StackSize() or (item ~= nil and 1 or 0)
    if container ~= nil then self.last_count = count end
    return container ~= nil and count or math.max(self.pending_count or 0, self.last_count or 0)
end

function EmberStorage:Has(amount)
    return self:GetCount() >= (amount or 1)
end

function EmberStorage:GiveItem(item)
    if item == nil or not item:IsValid() or item.prefab ~= "willow_ember" then return false end
    local container = self:GetContainer()
    local accepted = container ~= nil and container:GiveItem(item, 1, nil, false) or false
    if accepted then
        local stored = container:GetItemInSlot(1)
        if stored ~= nil then stored.persists = false end
        self:SyncCount()
    end
    return accepted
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
    self:SyncCount()
    return true
end

function EmberStorage:OnSave()
    if self.disabled then return nil end
    -- OnSave is called during shard migration. It must be read-only: spawning
    -- a replacement pouch here can race player despawn and lose/duplicate its
    -- contents between Master and Caves.
    local count = self:GetCount()
    return count > 0 and { count = count } or nil
end

function EmberStorage:OnLoad(data)
    -- `count` is intentionally compatible with the former reservoir component.
    self.pending_count = data ~= nil and math.max(0, math.floor(data.count or 0)) or 0
    self.last_count = self.pending_count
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
    self:UnwatchSlotEmber()
    if self.pouch ~= nil and self.pouch:IsValid() then
        self.pouch:Remove()
    end
    if self.classified ~= nil and self.classified:IsValid() then self.classified:Remove() end
end

return EmberStorage
