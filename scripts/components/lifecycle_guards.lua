local Guards = {}

local function EnsureOwnerBucket(inst, owner)
    inst._et_lifecycle_guards = inst._et_lifecycle_guards or {}
    inst._et_lifecycle_guards[owner] = inst._et_lifecycle_guards[owner] or {}
    return inst._et_lifecycle_guards[owner]
end

function Guards.Listen(inst, owner, event, fn)
    if inst == nil or owner == nil or event == nil or fn == nil then
        return
    end
    inst:ListenForEvent(event, fn)
    local bucket = EnsureOwnerBucket(inst, owner)
    bucket[#bucket + 1] = { event = event, fn = fn }
end

function Guards.Clear(inst, owner)
    if inst == nil or inst._et_lifecycle_guards == nil then
        return
    end
    local bucket = inst._et_lifecycle_guards[owner]
    if bucket == nil then
        return
    end
    for _, handle in ipairs(bucket) do
        inst:RemoveEventCallback(handle.event, handle.fn)
    end
    inst._et_lifecycle_guards[owner] = nil
end

function Guards.BindCommonCharacterStops(inst, owner, stopfn)
    if inst == nil or owner == nil or stopfn == nil then
        return
    end

    Guards.Listen(inst, owner, "death", function()
        stopfn("death")
    end)

    Guards.Listen(inst, owner, "ms_becameghost", function()
        stopfn("ghost")
    end)

    Guards.Listen(inst, owner, "monkeycursehit", function(_, data)
        if data == nil or not data.uncurse then
            stopfn("monkey_curse")
        end
    end)

    Guards.Listen(inst, owner, "onremove", function()
        stopfn("remove")
    end)
end

return Guards
