local function ItemTest(inst, item, slot)
    return item ~= nil and item.prefab == "willow_ember"
end

local containers = require("containers")
containers.params.et_ember_pouch = containers.params.et_ember_pouch or
{
    widget = { numslots = 1 },
    itemtestfn = ItemTest,
    type = "et_ember_pouch",
}

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    inst:AddTag("et_ember_pouch")
    inst:AddTag("INLIMBO")
    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst:AddComponent("inventoryitem")
    inst.components.inventoryitem.canbepickedup = false
    inst:AddComponent("container")
    inst.components.container:WidgetSetup("et_ember_pouch")
    inst.components.container:EnableInfiniteStackSize(true)
    inst.components.container.canbeopened = false
    inst.components.container.skipopensnd = true
    inst.components.container.skipclosesnd = true
    -- Container RPCs normally require an explicitly opened chest. This pouch
    -- is an always-visible HUD slot, so treat it as opened only for the Willow
    -- it is bound to without firing the normal OpenContainer UI.
    inst.components.container.IsOpenedBy = function(container, player)
        local inventoryitem = inst.components.inventoryitem
        return player ~= nil
            and inventoryitem ~= nil
            and inventoryitem:GetGrandOwner() == player
    end
    return inst
end

return Prefab("et_ember_pouch", fn)
