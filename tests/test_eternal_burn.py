from pathlib import Path

from lupa import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]


def load_component():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(
        r'''
        function Class(constructor)
            local cls = {}; cls.__index = cls
            setmetatable(cls, { __call = function(c, ...)
                local obj = setmetatable({}, c); constructor(obj, ...); return obj
            end })
            return cls
        end
        function SpawnPrefab(name)
            local fx = { valid = true, persists = true }
            fx.entity = { SetParent = function() end }
            fx.Transform = { SetPosition = function() end }
            fx.components = { firefx = {
                SetLevel = function(self, level, immediate) self.level = level end,
                Extinguish = function(self, fast) self.out = true end,
            } }
            function fx:IsValid() return self.valid end
            function fx:Remove() self.valid = false end
            function fx:DoTaskInTime(delay, fn) fn(self); return { Cancel = function() end } end
            return fx
        end
        function make_owner(active)
            local owner = { valid = true, components = {}, prefab = "willow" }
            function owner:IsValid() return self.valid end
            owner.components.et_eternal_heart = { IsActive = function() return active end }
            return owner
        end
        function make_target(fallback)
            local inst = { valid = true, tags = {}, events = {}, components = {} }
            function inst:IsValid() return self.valid end
            function inst:HasTag(tag) return self.tags[tag] == true end
            function inst:AddTag(tag) self.tags[tag] = true end
            function inst:RemoveTag(tag) self.tags[tag] = nil end
            function inst:PushEvent(name, data) table.insert(self.events, name) end
            function inst:DoPeriodicTask(period, fn, delay)
                local task = { cancelled = false, fn = fn }
                function task:Cancel() self.cancelled = true end
                self.task = task; return task
            end
            inst.components.health = {
                dead = false, firecalls = 0, deltacalls = 0,
                IsDead = function(self) return self.dead end,
                GetFireDamageScale = function(self) return fallback and 0 or 1 end,
                DoFireDamage = function(self, amount, owner, instant)
                    self.firecalls = self.firecalls + 1
                    self.lastamount = amount
                    self.lastinstant = instant
                end,
                DoDelta = function(self, amount, overtime, cause, ignore_invincible, afflicter, ignore_absorb)
                    self.deltacalls = self.deltacalls + 1
                    self.lastdelta = amount
                    self.ignore_invincible = ignore_invincible
                    self.ignore_absorb = ignore_absorb
                end,
            }
            inst.components.combat = {
                AddConditionExternalDamageTakenMultiplier = function(self, fn) self.fn = fn end,
                RemoveConditionExternalDamageTakenMultiplier = function(self, fn)
                    if self.fn == fn then self.fn = nil end
                end,
            }
            if fallback then
                inst.tags.fireimmune = true
            else
                inst.components.burnable = {
                    burning = false, ignites = 0, extends = 0,
                    IsBurning = function(self) return self.burning end,
                    Ignite = function(self, immediate, source, owner)
                        self.burning = true; self.ignites = self.ignites + 1
                    end,
                    ExtendBurning = function(self) self.extends = self.extends + 1 end,
                    Extinguish = function(self)
                        self.burning = false; self.extinguishes = (self.extinguishes or 0) + 1
                    end,
                }
            end
            return inst
        end
        '''
    )
    source = (ROOT / "scripts/components/et_eternal_burn.lua").read_text(encoding="utf-8")
    return lua, lua.execute(source)


def test_normal_target_uses_real_burnable_and_extends_it():
    lua, cls = load_component()
    owner = lua.globals().make_owner(True)
    target = lua.globals().make_target(False)
    burn = cls(target)
    burn.Start(burn, owner, owner)
    assert target.components.burnable.ignites == 1
    assert target.components.burnable.extends == 1
    burn.Maintain(burn)
    assert target.components.burnable.extends == 2
    burn.Stop(burn)
    assert target.components.burnable.burning is False
    assert target.components.burnable.extinguishes == 1


def test_burnable_stop_preserves_foreign_preexisting_fire():
    lua, cls = load_component()
    owner = lua.globals().make_owner(True)
    target = lua.globals().make_target(False)
    target.components.burnable.burning = True
    burn = cls(target)
    burn.Start(burn, owner, owner)
    assert target.components.burnable.ignites == 0
    assert target.components.burnable.extends == 1
    burn.Stop(burn)
    assert target.components.burnable.burning is True
    assert target.components.burnable.extinguishes is None


def test_fireimmune_fallback_pushes_ignite_and_fire_damage_state():
    lua, cls = load_component()
    owner = lua.globals().make_owner(True)
    target = lua.globals().make_target(True)
    burn = cls(target)
    burn.Start(burn, owner, owner)
    assert target.tags["et_eternal_fire_fallback"] is True
    assert target.events[1] == "onignite"
    burn.Maintain(burn)
    assert target.components.health.firecalls == 1
    assert target.components.health.lastamount == 0
    assert target.components.health.lastinstant is False
    assert target.components.health.deltacalls == 1
    assert target.components.health.lastdelta == -5.625
    assert target.components.health.ignore_invincible is False
    assert target.components.health.ignore_absorb is False
    burn.Stop(burn)
    assert target.tags["et_eternal_fire_fallback"] is None
    assert target.tags["fire"] is None
    assert target.events[2] == "onextinguish"


def test_fireimmune_boss_uses_reduced_compatibility_ratio():
    lua, cls = load_component()
    owner = lua.globals().make_owner(True)
    target = lua.globals().make_target(True)
    target.tags["epic"] = True
    burn = cls(target)
    burn.Start(burn, owner, owner)
    burn.Maintain(burn)
    assert target.components.health.lastdelta == -3.75


def test_fallback_preserves_an_existing_foreign_fire_state():
    lua, cls = load_component()
    owner = lua.globals().make_owner(True)
    target = lua.globals().make_target(True)
    target.tags["fire"] = True
    burn = cls(target)
    burn.Start(burn, owner, owner)
    assert len(target.events) == 0
    burn.Stop(burn)
    assert target.tags["fire"] is True
    assert len(target.events) == 0


def test_armour_break_is_owner_scoped_and_removed_cleanly():
    lua, cls = load_component()
    lua.execute("TUNING = { ETERNAL_HEART_ARMOR_BREAK_NORMAL=.30, ETERNAL_HEART_ARMOR_BREAK_BOSS=.15 }")
    owner = lua.globals().make_owner(True)
    stranger = lua.globals().make_owner(True)
    target = lua.globals().make_target(False)
    burn = cls(target)
    burn.Start(burn, owner, owner)
    fn = target.components.combat.fn
    assert fn(target, owner, None) == 1.30
    assert fn(target, stranger, None) == 1
    target.tags["epic"] = True
    assert fn(target, owner, None) == 1.15
    burn.Stop(burn)
    assert target.components.combat.fn is None


def test_multiple_willows_keep_independent_eternal_ownership():
    lua, cls = load_component()
    first = lua.globals().make_owner(True)
    second = lua.globals().make_owner(True)
    target = lua.globals().make_target(False)
    burn = cls(target)
    burn.Start(burn, first, first)
    burn.Start(burn, second, second)
    fn = target.components.combat.fn
    assert fn(target, first, None) == 1.30
    assert fn(target, second, None) == 1.30
    second.valid = False
    assert burn.IsOwnerActive(burn) is True
    assert burn.owner.IsValid(burn.owner) is True
    assert fn(target, first, None) == 1.30
    assert fn(target, second, None) == 1
