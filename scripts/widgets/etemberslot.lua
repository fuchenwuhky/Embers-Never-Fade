local InvSlot = require "widgets/invslot"
local ItemTile = require "widgets/itemtile"
local Image = require "widgets/image"

local EMBER_IMAGE = "willow_ember.tex"
local EMBER_ATLAS = GetInventoryItemAtlas(EMBER_IMAGE)

local EmberSlot = Class(InvSlot, function(self, owner, container)
    InvSlot._ctor(self, 1, HUD_ATLAS, "inv_slot.tex", owner, container)
    self.owner = owner
    self.container = container
    self.et_fallback_icon = self:AddChild(Image(EMBER_ATLAS, EMBER_IMAGE))
    self.et_fallback_icon:SetScale(.72)
    self.et_fallback_icon:Hide()
    self:RefreshTile()
end)

local function ForceEmberImage(tile, item)
    if tile == nil or tile.image == nil or item == nil then
        return
    end
    if item.replica.inventoryitem ~= nil then
        ItemTile.sSetImageFromItem(tile.image, item)
    end
    -- Hidden pouch items can build their ItemTile before inventory image
    -- netvars have arrived after reload/shard travel. The prefab has a fixed
    -- vanilla icon, so keep the slot visible while replication catches up.
    if item.prefab == "willow_ember" then
        tile.image:SetTexture(EMBER_ATLAS, EMBER_IMAGE)
    end
end

function EmberSlot:RefreshTile()
    local item = self.container ~= nil and self.container:GetItemInSlot(1) or nil
    if self.et_fallback_icon ~= nil then
        if item ~= nil and item.prefab == "willow_ember" then
            self.et_fallback_icon:Show()
        else
            self.et_fallback_icon:Hide()
        end
    end
    if self.tile == nil or self.tile.item ~= item then
        self:SetTile(item ~= nil and ItemTile(item) or nil)
        ForceEmberImage(self.tile, item)
        if item ~= nil then
            for _, delay in ipairs({ 0, .1, .35, 1 }) do
                self.inst:DoTaskInTime(delay, function()
                    if self.inst:IsValid() then
                        self:RefreshTile()
                    end
                end)
            end
        end
    elseif self.tile.Refresh ~= nil then
        self.tile:Refresh()
        ForceEmberImage(self.tile, item)
    end
end

return EmberSlot
