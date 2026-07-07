from pathlib import Path

from lupa import LuaRuntime


ROOT = Path(__file__).resolve().parents[1]


def load_storage():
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
        function make_inst()
            local inst = { _et_ember_storage_disabled = false, tasks = {} }
            function inst:DoTaskInTime(delay, fn)
                table.insert(self.tasks, fn)
                return { Cancel = function() end }
            end
            return inst
        end
        '''
    )
    source = (ROOT / "scripts/components/et_ember_storage.lua").read_text(encoding="utf-8")
    return lua, lua.execute(source)


def test_migration_save_does_not_spawn_a_pouch_and_keeps_last_count():
    lua, cls = load_storage()
    inst = lua.globals().make_inst()
    storage = cls(inst)
    storage.last_count = 37
    data = storage.OnSave(storage)
    assert data.count == 37
    assert storage.pouch is None


def test_loaded_count_survives_the_pre_spawn_migration_window():
    lua, cls = load_storage()
    inst = lua.globals().make_inst()
    storage = cls(inst)
    storage.OnLoad(storage, lua.table_from({"count": 23}))
    data = storage.OnSave(storage)
    assert data.count == 23
    assert storage.GetCount(storage) == 23
