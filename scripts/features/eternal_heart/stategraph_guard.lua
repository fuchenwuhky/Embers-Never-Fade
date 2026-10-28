local Installer = {}

function Installer.Install(cfg)
    if not (cfg ~= nil and cfg.ETERNAL_HEART) then
        return
    end

    local function BlocksControl(kind)
        return (kind == "hit" and cfg.ETERNAL_HITSTUN_IMMUNITY)
            or (kind == "sleep" and cfg.ETERNAL_SLEEP_IMMUNITY)
            or (kind == "freeze" and cfg.ETERNAL_FREEZE_IMMUNITY)
            or (kind == "pin" and cfg.ETERNAL_PIN_IMMUNITY)
            or kind == "fear"
    end

    local eventKinds = {
        attacked = "hit", knockback = "hit", repelled = "hit",
        snared = "pin",
        knockedout = "sleep", freeze = "freeze", pinned = "pin",
        startled = "fear", epicscare = "fear", panic = "fear",
    }

    local function PatchEternalHeartStategraph(sg)
        for eventname, event in pairs(sg.events) do
            local kind = eventKinds[eventname]
            if kind ~= nil and BlocksControl(kind) and not event._et_eternal_heart_wrapped then
                event._et_eternal_heart_wrapped = true
                local oldfn = event.fn
                event.fn = function(inst, data, ...)
                    if inst:HasTag("et_eternal_heart") then
                        return
                    end
                    return oldfn(inst, data, ...)
                end
            end
        end
    end

    AddStategraphPostInit("wilson", PatchEternalHeartStategraph)
    AddStategraphPostInit("wilson_client", PatchEternalHeartStategraph)
end

return Installer
