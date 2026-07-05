from pathlib import Path

from lupa import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]


def load_routing():
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(
        r'''
        function make_player(userid, guid, x, z)
            local player = {
                prefab = "willow", userid = userid, GUID = guid, valid = true,
                x = x, z = z, tags = {}, components = {},
            }
            function player:IsValid() return self.valid end
            function player:HasTag(tag) return self.tags[tag] == true end
            function player:GetDistanceSqToPoint(px, py, pz)
                local dx, dz = self.x - px, self.z - pz
                return dx * dx + dz * dz
            end
            player.components.health = { IsDead = function() return false end }
            player.components.inventory = {}
            player.components.skilltreeupdater = {
                IsActivated = function(self, skill) return skill == "willow_embers" end,
            }
            return player
        end

        function make_ember(x, z)
            local ember = { x = x, z = z }
            ember.Transform = {
                GetWorldPosition = function() return ember.x, 0, ember.z end,
            }
            return ember
        end

        function make_bernie(owner)
            local bernie = { prefab = "bernie_big", valid = true, bernieleader = owner }
            function bernie:IsValid() return self.valid end
            return bernie
        end
        '''
    )
    routing = lua.execute((ROOT / "scripts/et_ember_routing.lua").read_text(encoding="utf-8"))
    return lua, routing


def players(lua, *items):
    return lua.table_from(list(items))


def test_whole_batch_priority_requires_owner_inside_range():
    lua, routing = load_routing()
    killer = lua.globals().make_player("killer", 1, 10, 0)
    nearer = lua.globals().make_player("nearer", 2, 1, 0)
    ember = lua.globals().make_ember(0, 0)
    routing.MarkPriority(ember, killer, 2, 100)
    assert routing.SelectOwner(ember, players(lua, nearer, killer), 101, 20).userid == "killer"

    killer.x = 30
    assert routing.SelectOwner(ember, players(lua, killer, nearer), 101, 20).userid == "nearer"


def test_priority_expiry_switches_to_nearest_willow():
    lua, routing = load_routing()
    killer = lua.globals().make_player("killer", 1, 10, 0)
    nearer = lua.globals().make_player("nearer", 2, 1, 0)
    ember = lua.globals().make_ember(0, 0)
    routing.MarkPriority(ember, killer, 2, 100)
    assert routing.SelectOwner(ember, players(lua, killer, nearer), 102.1, 20).userid == "nearer"
    assert ember._et_priority_owner is None


def test_dead_or_ghost_priority_owner_is_skipped_immediately():
    lua, routing = load_routing()
    killer = lua.globals().make_player("killer", 1, 1, 0)
    other = lua.globals().make_player("other", 2, 2, 0)
    ember = lua.globals().make_ember(0, 0)
    routing.MarkPriority(ember, killer, 2, 100)
    killer.tags["playerghost"] = True
    assert routing.SelectOwner(ember, players(lua, killer, other), 100.5, 20).userid == "other"


def test_manual_drop_excludes_only_dropper_during_grace():
    lua, routing = load_routing()
    donor = lua.globals().make_player("donor", 1, 0, 0)
    receiver = lua.globals().make_player("receiver", 2, 3, 0)
    ember = lua.globals().make_ember(0, 0)
    routing.MarkDropped(ember, donor, 2, 50)
    assert routing.SelectOwner(ember, players(lua, donor, receiver), 51, 20).userid == "receiver"
    assert routing.SelectOwner(ember, players(lua, donor), 51, 20) is None
    assert routing.SelectOwner(ember, players(lua, donor), 52.1, 20).userid == "donor"


def test_equal_distance_uses_stable_player_key_not_join_order():
    lua, routing = load_routing()
    a = lua.globals().make_player("a", 10, -2, 0)
    b = lua.globals().make_player("b", 5, 2, 0)
    ember = lua.globals().make_ember(0, 0)
    assert routing.SelectOwner(ember, players(lua, b, a), 0, 20).userid == "a"
    assert routing.SelectOwner(ember, players(lua, a, b), 0, 20).userid == "a"


def test_bernie_credit_resolves_to_its_willow_and_split_copies_state():
    lua, routing = load_routing()
    willow = lua.globals().make_player("owner", 1, 0, 0)
    bernie = lua.globals().make_bernie(willow)
    assert routing.ResolveWillow(bernie).userid == "owner"

    source = lua.globals().make_ember(0, 0)
    child = lua.globals().make_ember(0, 0)
    routing.MarkDropped(source, willow, 2, 10)
    routing.CopyState(source, child)
    assert child._et_transfer_dropper.userid == "owner"
    assert child._et_transfer_until == 12
