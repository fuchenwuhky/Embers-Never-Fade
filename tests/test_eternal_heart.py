from pathlib import Path

from lupa import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]


def load_component():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(
        r'''
        TUNING = { WILLOW_LUNAR_FIRE_COOLDOWN = 5 }
        TheSim = { FindEntities = function() return {} end }
        function Class(constructor)
            local cls = {}
            cls.__index = cls
            setmetatable(cls, {
                __call = function(c, ...)
                    local obj = setmetatable({}, c)
                    constructor(obj, ...)
                    return obj
                end
            })
            return cls
        end
        function SpawnPrefab(name)
            local fx = { valid = true }
            fx.entity = { SetParent = function() end }
            function fx:IsValid() return self.valid end
            function fx:Kill() self.valid = false end
            function fx:Remove() self.valid = false end
            return fx
        end
        function make_inst(embers)
            local inst = { tags = {}, listeners = {}, tasks = {}, valid = true }
            inst.entity = {}
            function inst:IsValid() return self.valid end
            function inst:HasTag(tag) return self.tags[tag] == true end
            function inst:AddTag(tag) self.tags[tag] = true end
            function inst:RemoveTag(tag) self.tags[tag] = nil end
            function inst:ListenForEvent(name, fn) self.listeners[name] = fn end
            function inst:PushEvent(name, data) self.last_event = name end
            function inst:DoPeriodicTask(period, fn, delay)
                local task = { cancelled = false, fn = fn }
                function task:Cancel() self.cancelled = true end
                table.insert(self.tasks, task)
                return task
            end
            function inst:DoTaskInTime(delay, fn)
                local task = { cancelled = false, fn = fn, delay = delay }
                function task:Cancel() self.cancelled = true end
                table.insert(self.tasks, task)
                return task
            end
            inst.components = {
                health = {
                    maxhealth = 150,
                    dead = false,
                    IsDead = function(self) return self.dead end,
                },
                sanity = { current = 100 },
                temperature = {
                    SetTemperature = function(self, value) self.value = value end,
                },
                locomotor = {
                    SetExternalSpeedMultiplier = function(self, source, key, value) self.value = value end,
                    RemoveExternalSpeedMultiplier = function(self, source, key) self.value = nil end,
                },
                grogginess = {
                    AddImmunitySource = function(self, source) self.immune = true end,
                    RemoveImmunitySource = function(self, source) self.immune = false end,
                },
                et_ember_reservoir = {
                    count = embers,
                    Has = function(self, amount) return self.count >= amount end,
                    Consume = function(self, amount)
                        if self.count < amount then return false end
                        self.count = self.count - amount
                        return true
                    end,
                },
                spellbookcooldowns = {
                    StopSpellCooldown = function(self, name) self.stopped = name end,
                    RestartSpellCooldown = function(self, name, duration)
                        self.restarted = name
                        self.duration = duration
                    end,
                },
            }
            return inst
        end
        '''
    )
    source = (ROOT / "scripts/components/et_eternal_heart.lua").read_text(encoding="utf-8")
    component_class = lua.execute(source)
    return lua, component_class


def test_start_drain_escalation_and_stop_cleanup():
    lua, component_class = load_component()
    inst = lua.globals().make_inst(100)
    heart = component_class(inst)
    inst.components.et_eternal_heart = heart

    assert heart.Start(heart) is True
    assert heart.IsActive(heart) is True
    assert inst.tags["et_eternal_heart"] is True
    assert inst.tags["firefrenzy"] is True
    assert inst.components.locomotor.value == 1.25

    for _ in range(30):
        heart.DrainTick(heart)
    assert inst.components.et_ember_reservoir.count == 70

    heart.DrainTick(heart)
    assert inst.components.et_ember_reservoir.count == 68

    heart.Maintain(heart)
    assert inst.components.temperature.value == 35
    assert heart.Stop(heart, "test") is True
    assert heart.IsActive(heart) is False
    assert inst.tags["et_eternal_heart"] is None
    assert inst.tags["firefrenzy"] is None
    assert inst.components.locomotor.value is None
    assert inst.components.grogginess.immune is False


def test_stop_preserves_preexisting_firefrenzy_tag():
    lua, component_class = load_component()
    inst = lua.globals().make_inst(100)
    inst.tags["firefrenzy"] = True
    heart = component_class(inst)
    inst.components.et_eternal_heart = heart

    heart.Start(heart)
    heart.Stop(heart, "test")
    assert inst.tags["firefrenzy"] is True


def test_spell_lock_restarts_three_seconds_after_effect():
    lua, component_class = load_component()
    inst = lua.globals().make_inst(100)
    heart = component_class(inst)
    inst.components.et_eternal_heart = heart
    heart.Start(heart)

    heart.BeginSpellLock(heart, "lunar_fire")
    assert heart.lunarendtask is not None
    heart.EndSpellLock(heart, "lunar_fire")
    assert heart.lunarendtask is None
    cooldowns = inst.components.spellbookcooldowns
    assert cooldowns.stopped == "lunar_fire"
    assert cooldowns.restarted == "lunar_fire"
    assert cooldowns.duration == 3


def test_lunar_and_shadow_gaps_are_independent():
    lua, component_class = load_component()
    lua.globals().TUNING.ETERNAL_HEART_LUNAR_GAP = 4
    lua.globals().TUNING.ETERNAL_HEART_SHADOW_GAP = 7
    inst = lua.globals().make_inst(100)
    heart = component_class(inst)
    inst.components.et_eternal_heart = heart
    heart.Start(heart)

    heart.BeginSpellLock(heart, "lunar_fire")
    heart.EndSpellLock(heart, "lunar_fire")
    assert inst.components.spellbookcooldowns.duration == 4

    heart.BeginSpellLock(heart, "shadow_fire")
    heart.EndSpellLock(heart, "shadow_fire")
    assert inst.components.spellbookcooldowns.duration == 7


def test_lunar_fallback_follows_configured_effect_duration():
    lua, component_class = load_component()
    lua.globals().TUNING.WILLOW_LUNAR_FIRE_TIME = 10
    inst = lua.globals().make_inst(100)
    heart = component_class(inst)
    inst.components.et_eternal_heart = heart
    heart.Start(heart)

    heart.BeginSpellLock(heart, "lunar_fire")
    assert heart.lunarendtask.delay == 11
