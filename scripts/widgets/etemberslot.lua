local InvSlot = require "widgets/invslot"
local ItemTile = require "widgets/itemtile"
local Image = require "widgets/image"
local Text = require "widgets/text"

local EMBER_IMAGE = "willow_ember.tex"
local EMBER_ATLAS = GetInventoryItemAtlas(EMBER_IMAGE)

local function GetAuthoritativeCount(owner)
    local classified = owner ~= nil and owner._et_ember_classified or nil
    if classified ~= nil and classified:IsValid() and classified._count ~= nil then
        return classified._count:value()
    end
    return nil
end

local EmberSlot = Class(InvSlot, function(self, owner, container)
    InvSlot._ctor(self, 1, HUD_ATLAS, "inv_slot.tex", owner, container)
    self.owner = owner
    self.container = container
    self.et_fallback_icon = self:AddChild(Image(EMBER_ATLAS, EMBER_IMAGE))
    self.et_fallback_icon:SetScale(.72)
    self.et_fallback_icon:Hide()
    self.et_quantity = self:AddChild(Text(NUMBERFONT, 42))
    self.et_quantity:SetPosition(2, 16, 0)
    self.et_quantity:Hide()
    self:RefreshTile()
end)

local function ForceEmberImage(tile, item)
    if tile == nil or tile.image == nil or item == nil then
        return
    end
    if item.replica.inventoryitem ~= nil then
        ItemTile.sSetImageFromItem(tile.image, item)
    end
    if item.prefab == "willow_ember" then
        tile.image:SetTexture(EMBER_ATLAS, EMBER_IMAGE)
    end
end

function EmberSlot:RefreshCountDisplay(count)
    count = math.max(0, count or 0)
    if count > 1 then
        self.et_quantity:Show()
        self.et_quantity:MoveToFront()
        if count > 999 then
            self.et_quantity:SetSize(36)
            self.et_quantity:SetPosition(3.5, 16, 0)
            self.et_quantity:SetString("999+")
        else
            self.et_quantity:SetSize(42)
            self.et_quantity:SetPosition(2, 16, 0)
            self.et_quantity:SetString(tostring(count))
        end
    else
        self.et_quantity:Hide()
    end
end

function EmberSlot:RefreshTile()
    local item = self.container ~= nil and self.container:GetItemInSlot(1) or nil
    local count = GetAuthoritativeCount(self.owner)
    if count == nil then
        count = 0
    end

    if self.et_fallback_icon ~= nil then
        if count > 0 then
            self.et_fallback_icon:Show()
        else
            self.et_fallback_icon:Hide()
        end
    end

    if count <= 0 and item == nil then
        self:SetTile(nil)
        self:RefreshCountDisplay(0)
        return
    end

    if item ~= nil and item.prefab == "willow_ember" then
        if self.tile == nil or self.tile.item ~= item then
            self:SetTile(ItemTile(item))
            if self.tile ~= nil then
                -- Hidden pouch stack replication is unreliable on clients, so
                -- keep ItemTile for the icon only and render count ourselves.
                self.tile:SetOnQuantityChangedFn(function()
                    return true
                end)
            end
        end
        ForceEmberImage(self.tile, item)
    else
        self:SetTile(nil)
    end

    self:RefreshCountDisplay(count)
end

return EmberSlot
