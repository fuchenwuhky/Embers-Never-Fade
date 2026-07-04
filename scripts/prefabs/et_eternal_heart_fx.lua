local assets =
{
    Asset("ANIM", "anim/frenzy_fx.zip"),
    Asset("ANIM", "anim/fire.zip"),
}

local function CreateAnim(parent, bank, build, anim, loop)
    local fx = CreateEntity()
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists = false
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    parent:AddChild(fx)
    fx.AnimState:SetBank(bank)
    fx.AnimState:SetBuild(build)
    fx.AnimState:PlayAnimation(anim, loop)
    fx.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    return fx
end

local function CreateGroundRing(parent, scale, colour, rotation)
    local ring = CreateAnim(parent, "frenzy_fx", "frenzy_fx", "pre", false)
    ring.AnimState:PushAnimation("loop", true)
    ring.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    ring.AnimState:SetLayer(LAYER_BACKGROUND)
    ring.AnimState:SetSortOrder(3)
    ring.AnimState:SetMultColour(colour[1], colour[2], colour[3], colour[4])
    ring.Transform:SetScale(scale, scale, scale)
    ring.Transform:SetRotation(rotation)
    return ring
end

local function CreateFireWisp(parent, colour, scale)
    local wisp = CreateAnim(parent, "fire", "fire", "level1", true)
    wisp.AnimState:SetFinalOffset(2)
    wisp.AnimState:SetMultColour(colour[1], colour[2], colour[3], colour[4])
    wisp.Transform:SetScale(scale, scale, scale)
    return wisp
end

local function CreateVisualController(owner)
    local ctrl = CreateEntity()
    ctrl:AddTag("FX")
    ctrl:AddTag("NOCLICK")
    ctrl.persists = false
    ctrl.entity:AddTransform()
    owner:AddChild(ctrl)

    ctrl.base = CreateGroundRing(ctrl, .88, { 1, .42, .08, .42 }, 0)
    ctrl.lunar = CreateGroundRing(ctrl, 1.06, { .22, .62, 1, .28 }, 120)
    ctrl.shadow = CreateGroundRing(ctrl, .70, { .55, .18, .82, .34 }, 240)
    ctrl.base.AnimState:SetAddColour(.18, .03, 0, 0)
    ctrl.lunar.AnimState:SetAddColour(0, .14, .48, 0)
    ctrl.shadow.AnimState:SetAddColour(.22, 0, .38, 0)

    ctrl.heart = CreateFireWisp(ctrl, { 1, .28, .04, .58 }, .26)
    ctrl.heart.Transform:SetPosition(0, 1.15, 0)

    ctrl.wisps =
    {
        CreateFireWisp(ctrl, { 1, .34, .06, .48 }, .15),
        CreateFireWisp(ctrl, { .20, .65, 1, .42 }, .14),
        CreateFireWisp(ctrl, { .62, .18, .88, .44 }, .14),
    }
    ctrl.wisps[1].AnimState:SetAddColour(.20, .02, 0, 0)
    ctrl.wisps[2].AnimState:SetAddColour(0, .18, .52, 0)
    ctrl.wisps[3].AnimState:SetAddColour(.28, 0, .45, 0)

    ctrl.time = 0
    ctrl.phase2 = false
    ctrl.dying = false
    ctrl.starttime = 0

    function ctrl:SetPhase2(enabled)
        self.phase2 = enabled == true
    end

    function ctrl:BeginEnding()
        if self.dying then
            return
        end
        self.dying = true
        self.endtime = 0
        self.base.AnimState:PlayAnimation("post", false)
        self.lunar.AnimState:PlayAnimation("post", false)
        self.shadow.AnimState:PlayAnimation("post", false)
    end

    ctrl:AddComponent("updatelooper")
    ctrl.components.updatelooper:AddOnUpdateFn(function(_, dt)
        ctrl.time = ctrl.time + dt
        ctrl.starttime = math.min(1, ctrl.starttime + dt * 1.8)

        local speed = ctrl.phase2 and 1.65 or 1
        local collapse = 1
        if ctrl.dying then
            ctrl.endtime = ctrl.endtime + dt
            collapse = math.max(0, 1 - ctrl.endtime / .55)
        end

        ctrl.base.Transform:SetRotation(ctrl.time * 22 * speed)
        ctrl.lunar.Transform:SetRotation(120 - ctrl.time * 29 * speed)
        ctrl.shadow.Transform:SetRotation(240 + ctrl.time * 37 * speed)

        local pulsefreq = ctrl.phase2 and 7.2 or 3.2
        local pulse = .88 + .18 * math.sin(ctrl.time * pulsefreq)
        local heartscale = .26 * pulse * ctrl.starttime * collapse
        ctrl.heart.Transform:SetScale(heartscale, heartscale, heartscale)

        local radius = (ctrl.phase2 and .92 or .72) * ctrl.starttime * collapse
        local orbit = ctrl.time * (ctrl.phase2 and 2.5 or 1.65)
        for i, wisp in ipairs(ctrl.wisps) do
            local angle = orbit + (i - 1) * PI2 / #ctrl.wisps
            local height = .45 + (i - 1) * .22 + .10 * math.sin(ctrl.time * 3 + i)
            wisp.Transform:SetPosition(radius * math.cos(angle), height, radius * math.sin(angle))
            local s = (ctrl.phase2 and .18 or .14) * collapse
            wisp.Transform:SetScale(s, s, s)
        end
    end)

    return ctrl
end

local function RefreshPhase(inst)
    if inst._visual ~= nil then
        inst._visual:SetPhase2(inst._phase2:value())
    end
end

local function OnKillDirty(inst)
    if inst._visual ~= nil then
        inst._visual:BeginEnding()
    end
end

local function Kill(inst)
    inst._kill:push()
    OnKillDirty(inst)
    inst:DoTaskInTime(.6, inst.Remove)
end

local function SetPhase2(inst, enabled)
    inst._phase2:set(enabled == true)
    RefreshPhase(inst)
end

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")

    inst._phase2 = net_bool(inst.GUID, "et_eternal_heart_fx.phase2", "phase2dirty")
    inst._kill = net_event(inst.GUID, "et_eternal_heart_fx.kill", "killdirty")

    if not TheNet:IsDedicated() then
        inst._visual = CreateVisualController(inst)
        inst:ListenForEvent("phase2dirty", RefreshPhase)
        inst:ListenForEvent("killdirty", OnKillDirty)
        inst:DoTaskInTime(0, RefreshPhase)
    end

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst.persists = false
    inst.Kill = Kill
    inst.SetPhase2 = SetPhase2
    return inst
end

return Prefab("et_eternal_heart_fx", fn, assets)
