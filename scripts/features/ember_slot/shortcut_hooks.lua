local Installer = {}

function Installer.Install(cfg, tryOpenDedicatedEmberSpellbook)
    if tryOpenDedicatedEmberSpellbook == nil then
        return
    end

    local PlayerController = require("components/playercontroller")
    if cfg.NATIVE_SPELLBOOK_LINK
        and (TheNet == nil or not TheNet:IsDedicated())
        and not PlayerController._et_ember_spellbook_shortcut_patched then
        PlayerController._et_ember_spellbook_shortcut_patched = true
        local OldDoCharacterCommandWheelButton = PlayerController.DoCharacterCommandWheelButton
        function PlayerController:DoCharacterCommandWheelButton(...)
            if self.inst ~= nil and self.inst.prefab == "willow"
                and tryOpenDedicatedEmberSpellbook(self.inst) then
                return
            end
            return OldDoCharacterCommandWheelButton(self, ...)
        end
    end

    if cfg.R_SPELLBOOK_SHORTCUT
        and (TheNet == nil or not TheNet:IsDedicated()) then
        TheInput:AddKeyDownHandler(KEY_R, function()
            local player = ThePlayer
            local hud = player ~= nil and player.HUD or nil
            local controller = player ~= nil and player.components.playercontroller or nil
            if player == nil or player.prefab ~= "willow" or player:HasTag("playerghost")
                or hud == nil or controller == nil or hud:HasInputFocus()
                or TheFrontEnd:GetActiveScreen() ~= hud
                or TheInput:IsKeyDown(KEY_CTRL)
                or TheInput:IsKeyDown(KEY_SHIFT)
                or TheInput:IsKeyDown(KEY_ALT) then
                return
            end
            if hud:GetCurrentOpenSpellBook() ~= nil then
                hud:CloseSpellWheel()
            elseif tryOpenDedicatedEmberSpellbook(player) then
                return
            else
                controller:DoCharacterCommandWheelButton()
            end
        end)
    end
end

return Installer
