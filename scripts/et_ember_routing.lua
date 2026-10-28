local Routing = {}

local function IsWillow(inst)
    return inst ~= nil and inst:IsValid() and inst.prefab == "willow"
end

function Routing.ResolveWillow(source)
    local current = source
    local visited = {}
    for _ = 1, 4 do
        if current == nil or visited[current] then
            return nil
        end
        visited[current] = true
        if IsWillow(current) then
            return current
        end

        local nextowner = current.bernieleader or current._et_willow_owner
        if nextowner == nil and current.components ~= nil then
            local follower = current.components.follower
            nextowner = follower ~= nil and follower:GetLeader() or nil
            if nextowner == nil then
                local inventoryitem = current.components.inventoryitem
                nextowner = inventoryitem ~= nil and inventoryitem:GetGrandOwner() or nil
            end
        end
        current = nextowner
    end
    return nil
end

function Routing.IsEligible(player)
    return IsWillow(player)
        and not player:HasTag("playerghost")
        and not player:HasTag("wonkey")
        and player.components ~= nil
        and player.components.health ~= nil
        and not player.components.health:IsDead()
        and player.components.skilltreeupdater ~= nil
        and player.components.skilltreeupdater:IsActivated("willow_embers")
        and (player.components.et_ember_storage ~= nil or player.components.inventory ~= nil)
end

local function IsInRange(ember, player, rangesq)
    return player:GetDistanceSqToPoint(ember.Transform:GetWorldPosition()) <= rangesq
end

local function StablePlayerKey(player)
    return player.userid ~= nil and tostring(player.userid)
        or string.format("%012d", player.GUID or 0)
end

function Routing.MarkPriority(ember, owner, duration, now)
    owner = Routing.ResolveWillow(owner)
    if owner ~= nil and duration > 0 then
        ember._et_priority_owner = owner
        ember._et_priority_until = now + duration
    else
        ember._et_priority_owner = nil
        ember._et_priority_until = nil
    end
end

function Routing.MarkDropped(ember, dropper, duration, now)
    ember._et_priority_owner = nil
    ember._et_priority_until = nil
    dropper = Routing.ResolveWillow(dropper)
    if dropper ~= nil and duration > 0 then
        ember._et_transfer_dropper = dropper
        ember._et_transfer_until = now + duration
    else
        ember._et_transfer_dropper = nil
        ember._et_transfer_until = nil
    end
end

function Routing.CopyState(source, dest)
    dest._et_priority_owner = source._et_priority_owner
    dest._et_priority_until = source._et_priority_until
    dest._et_transfer_dropper = source._et_transfer_dropper
    dest._et_transfer_until = source._et_transfer_until
end

function Routing.SelectOwner(ember, players, now, range)
    local rangesq = range * range
    local excluded = ember._et_transfer_until ~= nil
        and now < ember._et_transfer_until
        and ember._et_transfer_dropper
        or nil

    local priority = ember._et_priority_until ~= nil
        and now < ember._et_priority_until
        and ember._et_priority_owner
        or nil
    if priority ~= nil and priority ~= excluded
        and Routing.IsEligible(priority) and IsInRange(ember, priority, rangesq) then
        return priority
    end
    if ember._et_priority_until ~= nil and now >= ember._et_priority_until then
        ember._et_priority_owner = nil
        ember._et_priority_until = nil
    end
    if ember._et_transfer_until ~= nil and now >= ember._et_transfer_until then
        ember._et_transfer_dropper = nil
        ember._et_transfer_until = nil
    end

    local best, bestdsq, bestkey
    for _, player in ipairs(players) do
        if player ~= excluded and Routing.IsEligible(player) then
            local dsq = player:GetDistanceSqToPoint(ember.Transform:GetWorldPosition())
            if dsq <= rangesq then
                local key = StablePlayerKey(player)
                if best == nil or dsq < bestdsq - .0001
                    or math.abs(dsq - bestdsq) <= .0001 and key < bestkey then
                    best, bestdsq, bestkey = player, dsq, key
                end
            end
        end
    end
    return best
end

return Routing
