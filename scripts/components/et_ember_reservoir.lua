-- One-release compatibility shim. It reads old virtual-reservoir saves but
-- never writes that format again.
local Migration = Class(function(self, inst)
    self.inst = inst
end)

function Migration:OnLoad(data)
    local count = data ~= nil and math.max(0, math.floor(data.count or 0)) or 0
    if count <= 0 then return end
    self.inst:DoTaskInTime(0, function(inst)
        local storage = inst.components.et_ember_storage
        if storage ~= nil then
            storage:Add(count)
            return
        end
        local ember = SpawnPrefab("willow_ember")
        if ember == nil then return end
        ember.components.stackable:SetStackSize(count)
        local inventory = inst.components.inventory
        if inventory == nil or not inventory:GiveItem(ember) then
            ember.Transform:SetPosition(inst.Transform:GetWorldPosition())
        end
    end)
end

return Migration
