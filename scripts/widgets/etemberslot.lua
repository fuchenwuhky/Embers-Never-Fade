local InvSlot = require "widgets/invslot"
local ItemTile = require "widgets/itemtile"

local EmberSlot = Class(InvSlot, function(self, owner, container)
    InvSlot._ctor(self, 1, HUD_ATLAS, "inv_slot.tex", owner, container)
    self.owner = owner
    self.container = container
    self:RefreshTile()
end)

function EmberSlot:RefreshTile()
    local item = self.container ~= nil and self.container:GetItemInSlot(1) or nil
    if self.tile == nil or self.tile.item ~= item then
        self:SetTile(item ~= nil and ItemTile(item) or nil)
    elseif self.tile.Refresh ~= nil then
        self.tile:Refresh()
        -- ItemTile:Refresh updates quantity/usage but not its image. Existing
        -- saves may finish inventory-image replication before this widget has
        -- registered the imagechange listener, so explicitly reread it.
        if self.tile.image ~= nil and item.replica.inventoryitem ~= nil then
            ItemTile.sSetImageFromItem(self.tile.image, item)
        end
    end
end

return EmberSlot
