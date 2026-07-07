local function PreparePouch(inst, owner)
    local pouch = inst._pouch:value()
    local container = pouch ~= nil and pouch.replica.container or nil
    if container ~= nil then
        -- ContainerReplica normally receives these through container_opener.
        -- We deliberately avoid that prefab because it would open a second,
        -- ordinary container widget on top of our inventory-bar slot.
        container.opener = inst
        container._isopen = true
    end
end

local function Attach(inst)
    local owner = inst._owner:value()
    if owner ~= nil then
        owner._et_ember_classified = inst
        PreparePouch(inst, owner)
        owner:PushEvent("et_ember_pouch_dirty")
    end
end

local function RetryAttach(inst)
    if inst._et_attach_task ~= nil then return end
    local attempts = 0
    inst._et_attach_task = inst:DoPeriodicTask(.1, function()
        attempts = attempts + 1
        local owner = inst._owner:value()
        local pouch = inst._pouch:value()
        if owner ~= nil and pouch ~= nil and pouch.replica.container ~= nil then
            Attach(inst)
            inst._et_attach_task:Cancel()
            inst._et_attach_task = nil
        elseif attempts >= 50 then
            inst._et_attach_task:Cancel()
            inst._et_attach_task = nil
        end
    end)
end

local function Dirty(inst)
    local owner = inst._owner:value()
    if owner ~= nil then
        PreparePouch(inst, owner)
        owner:PushEvent("et_ember_pouch_dirty")
    end
end

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    inst:AddTag("CLASSIFIED")
    inst._owner = net_entity(inst.GUID, "et_ember_classified.owner", "et_ember_owner_dirty")
    inst._pouch = net_entity(inst.GUID, "et_ember_classified.pouch", "et_ember_pouch_net_dirty")
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        inst:ListenForEvent("et_ember_owner_dirty", Attach)
        inst:ListenForEvent("et_ember_pouch_net_dirty", Dirty)
        -- Initial net values can arrive before the inventory HUD finishes
        -- rebuilding during shard travel, so do not rely on one dirty event.
        inst:DoTaskInTime(0, RetryAttach)
    end
    inst.persists = false
    return inst
end

return Prefab("et_ember_classified", fn)
