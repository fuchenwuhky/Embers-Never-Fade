local Registry = {}

-- Registers a patch exactly once on a mutable sentinel table
-- (typically a Klei component table or any shared module table).
function Registry.Once(sentinel, key, installer)
    if sentinel == nil or key == nil or installer == nil then
        return false
    end
    if sentinel[key] then
        return false
    end
    sentinel[key] = true
    installer()
    return true
end

return Registry
