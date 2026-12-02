-- ============================================================
-- NEVERWIN UI REBUILD
-- Replaces lines 667–13132 of the original script.
-- Drop this block in place of the LinoriaLib loader + all UI do-blocks.
-- All silent aim, aimbot, ragebot, visuals, world, character, misc,
-- and settings sections preserved. Skin changer (UnlockAll) removed.
-- Z.Toggles / Z.Options shims kept so internals that reference them
-- still resolve — they now read from library.flags.
-- ============================================================

do
    -- ── Load neverwin library ──────────────────────────────────
    local lib = loadstring(game:HttpGet(
        "https://raw.githubusercontent.com/larpsent/neverwin/refs/heads/main/library.lua"
    ))()

    -- Notify bridge (keeps Z.Library:Notify() working for internals)
    local function notify(text, duration)
        lib.notifications:create_notification({ name = "zynx", info = tostring(text), lifetime = duration or 3 })
    end

    -- Shim so code that does Z.Library:Notify() still works
    Z.Library = setmetatable({}, {
        __index = function(_, k)
            if k == "Notify" then return notify end
            return nil
        end
    })

    -- Shim so Z.Toggles[x] and Z.Options[x] resolve to flag values
    local flagMeta = {
        __index = function(_, key)
            local val = lib.flags[key]
            if val == nil then return nil end
            -- return a wrapper that behaves like a Linoria toggle/option
            return setmetatable({}, {
                __index = function(_, prop)
                    if prop == "Value" then return lib.flags[key] end
                    if prop == "SetValue" then
                        return function(_, v)
                            local setter = lib.config_flags[key]
                            if setter then setter(v) end
                        end
                    end
                    return nil
                end
            })
        end
    }
    Z.Toggles = setmetatable({}, flagMeta)
    Z.Options  = setmetatable({}, flagMeta)

    -- Menu open tracking (blur kept, Holder replaced with library items)
    local menuBlur = Instance.new("BlurEffect")
    menuBlur.Size  = 0
    menuBlur.Name  = "ZynxMenuBlur"
    pcall(function() menuBlur.Parent = Z.Lighting end)
    if not menuBlur.Parent then
        pcall(function() menuBlur.Parent = Z.Workspace.CurrentCamera end)
    end
    Z.menuBlurRef = menuBlur

    Z.MenuOpen = false
    Z.RunService.RenderStepped:Connect(function()
        local items = lib["items"]
        local open  = items and items.Enabled == true
        Z.MenuOpen  = open
        if menuBlur and menuBlur.Parent then
            pcall(function() menuBlur.Size = open and 12 or 0 end)
        end
    end)

    -- Unload hooks
    Z.UnloadHooks = {}
    function Z.OnUnload(fn)
        table.insert(Z.UnloadHooks, fn)
    end

    -- ── Build window ──────────────────────────────────────────
    local W = lib:window({
        name   = "zynx",
        suffix = ".cc",
        gameInfo = "zynx.cc | discord.gg/vsz5SwAPvn",
        size   = UDim2.fromOffset(700, 565),
    })

    Z.Window = W

    -- helper: keybind flag key → library.flags value accessor
    local function kbActive(flag)
        local v = lib.flags[flag]
        return type(v) == "table" and v.active or false
    end

    -- ── Tabs ──────────────────────────────────────────────────
    -- neverwin:tab() returns one page-object per multi-tab entry.
    -- We get Combat, Visuals, World, Character, Misc, Settings.
    local Combat, Visuals, World, Character, Misc, Settings = W:tab({
        name = "combat",   icon = "rbxassetid://6031094678",
        tabs = { "Main", "Ragebot", "Gun Mods" },
    })

    local VisualsMain, VisualsWorld2 = W:tab({
        name = "visuals",  icon = "rbxassetid://6031094678",
        tabs = { "ESP", "FOV", "Target HUD", "Viewmodel" },
    })

    local WorldMain, WorldAmbience, WorldPost, WorldMisc2 = W:tab({
        name = "world",    icon = "rbxassetid://6031094678",
        tabs = { "Lighting", "Ambience", "Post FX", "Misc" },
    })

    local CharMain, CharExtra = W:tab({
        name = "character", icon = "rbxassetid://6031094678",
        tabs = { "Movement", "Misc" },
    })

    local MiscMain, MiscExtra = W:tab({
        name = "misc",     icon = "rbxassetid://6031094678",
        tabs = { "Main", "Spoof" },
    })

    local SettingsMain = W:tab({
        name = "settings", icon = "rbxassetid://6031094678",
        tabs = { "Settings" },
    })

    -- Alias for internals that reference Z.Tabs
    Z.Tabs = {
        Combat    = Combat,
        Visuals   = VisualsMain,
        World     = WorldMain,
        Character = CharMain,
        Misc      = MiscMain,
        Settings  = SettingsMain,
    }

    pcall(function()
        Z.camera_controller = require(
            Z.LocalPlayer:WaitForChild("PlayerScripts")
                :WaitForChild("Controllers")
                :WaitForChild("CameraController", 10)
        )
    end)

    -- ============================================================
    -- COMBAT — Main tab
    -- ============================================================
    do
        local ELI = Z.ZX
        local col  = Combat:column({})

        -- ── Aimbot ───────────────────────────────────────────
        local aimSection = col:section({ name = "Aimbot", size = 0.5, icon = "rbxassetid://6031094678" })
        aimSection:toggle({ name = "enabled",    flag = "AimbotEnabled",   default = false, callback = function(v) ELI.aimbot.enable    = v end })
        aimSection:toggle({ name = "hard lock",  flag = "AimbotHardLock",  default = false, callback = function(v) ELI.aimbot.hard_lock = v end })
        aimSection:slider({ name = "speed",      flag = "AimbotSpeed",     default = 100,  min = 1,   max = 100,  interval = 1,    suffix = "%",    callback = function(v) ELI.aimbot.speed      = v end })
        aimSection:slider({ name = "fov radius", flag = "AimbotFOV",       default = 100,  min = 1,   max = 2000, interval = 1,    callback = function(v) ELI.aimbot.fov_radius = v end })
        aimSection:keybind({ name = "keybind",   flag = "AimbotKeybind",   key = nil, mode = "Always", callback = function(v)
            ELI.aimbot.enable = v
        end })

        -- ── Silent Aim ───────────────────────────────────────
        local saSection = col:section({ name = "Silent Aim", size = 0.5, icon = "rbxassetid://6031094678" })
        saSection:toggle({ name = "enabled",     flag = "SilentAimEnabled",  default = false, callback = function(v) ELI.silent_aim.enable    = v end })
        saSection:toggle({ name = "visualize",   flag = "SilentAimVisualize",default = false, callback = function(v) ELI.silent_aim.visualize = v end })
        saSection:slider({ name = "fov radius",  flag = "SilentAimFOV",      default = 150,  min = 1,   max = 2000, interval = 1, callback = function(v) ELI.silent_aim.fov_radius = v end })
        saSection:slider({ name = "hit chance %",flag = "SilentAimHitChance",default = 100,  min = 1,   max = 100,  interval = 1, callback = function(v) ELI.silent_aim.hit_chance = v end })
        saSection:keybind({ name = "keybind",    flag = "SilentAimKeybind",  key = nil, mode = "Always", callback = function(v)
            ELI.silent_aim.enable = v
        end })

        local col2 = Combat:column({})

        -- ── Triggerbot ───────────────────────────────────────
        local tbSection = col2:section({ name = "Triggerbot", size = 0.5, icon = "rbxassetid://6031094678" })
        tbSection:toggle({ name = "enabled",         flag = "TriggerbotEnabled",     default = false, callback = function(v) ELI.triggerbot.enable         = v end })
        tbSection:slider({ name = "reaction time (s)",flag = "TriggerbotReaction",   default = 0.05, min = 0, max = 1,   interval = 0.01, callback = function(v) ELI.triggerbot.reaction_time = v end })
        tbSection:slider({ name = "shoot delay (s)",  flag = "TriggerbotShootDelay", default = 0.1,  min = 0, max = 1,   interval = 0.01, callback = function(v) ELI.triggerbot.shoot_delay   = v end })
        tbSection:slider({ name = "release delay (s)",flag = "TriggerbotReleaseDelay",default= 0.1,  min = 0, max = 1,   interval = 0.01, callback = function(v) ELI.triggerbot.release_delay = v end })
        tbSection:keybind({ name = "keybind",         flag = "TriggerbotKeybind",    key = nil, mode = "Always", callback = function(v)
            ELI.triggerbot.enable = v
        end })

        -- ── Targeting ────────────────────────────────────────
        local tgSection = col2:section({ name = "Targeting", size = 0.5, icon = "rbxassetid://6031094678" })
        tgSection:dropdown({ name = "target part",         flag = "TargetPart",               items = { "Head","HumanoidRootPart","UpperTorso","LowerTorso","Chest" }, default = "Head",    callback = function(v) ELI.targeting.part           = v end })
        tgSection:toggle({   name = "target closest part", flag = "ClosestPart",               default = false, callback = function(v) ELI.silent_aim.closest_part = v end })
        tgSection:toggle({   name = "visibility check",    flag = "VisCheck",                  default = false, callback = function(v) ELI.targeting.visible_only  = v end })
        tgSection:toggle({   name = "ignore katana",       flag = "AntiKatana",                default = false, callback = function(v) ELI.targeting.anti_katana   = v end })
        tgSection:toggle({   name = "ignore riot shield",  flag = "IgnoreRiot",                default = false, callback = function(v) ELI.targeting.riot_shield   = v end })
        tgSection:slider({   name = "prediction",          flag = "TargetingPrediction",       default = 0,     min = 0, max = 30, interval = 0.1, callback = function(v) Z.ZX.targeting.prediction = v end })
        tgSection:dropdown({ name = "prediction applies to",flag = "TargetingPredictionApply", items = { "silent aim","aimbot","triggerbot" }, default = {}, multi = true, callback = function(v) Z.ZX.targeting.prediction_targets = v end })
        tgSection:toggle({   name = "target training",     flag = "TargetTraining",            default = false, callback = function(v) getgenv().ZynxTargetTraining = v end })
    end

    -- ============================================================
    -- COMBAT — Ragebot tab
    -- ============================================================
    do
        local RAGE = Z.RAGE or {}
        local col  = Combat.pages[2]:column({})
        local rageSection = col:section({ name = "Ragebot", size = 1, icon = "rbxassetid://6031094678" })

        rageSection:toggle({ name = "enabled", flag = "RageEnabled", default = false, callback = function(v)
            RAGE.enabled = v
            if not v then
                Z.restoreClient2()
                Z.fullDesyncReset2()
                Z.ffaInitialWait = false
                getgenv().ragebot_status_text = "off"
            end
        end })

        rageSection:dropdown({ name = "method", flag = "RageMethod",
            items = { "Strafe","Underground","Bait","FFA" }, default = "Strafe",
            callback = function(v)
                RAGE.method = Z.zynxNormalizeMethod(v)
                Z.fullDesyncReset2()
                Z.ffaInitialWait = false
            end
        })

        -- Voidspam
        rageSection:toggle({ name = "voidspam",     flag = "RageVoidSpam",       default = false, callback = function(v)
            local c = Z.zynxVsCfg(); if c then c.enabled = v end
            Z.voidPhase2 = "attack"; Z.voidTimer2 = 0
        end })
        rageSection:slider({ name = "attack time",  flag = "RageVoidAttackTime", default = 0.15, min = 0.01, max = 1, interval = 0.01, suffix = "s", callback = function(v)
            local c = Z.zynxVsCfg(); if c then c.attack_time = v end
        end })
        rageSection:slider({ name = "void time",    flag = "RageVoidTime",       default = 0.15, min = 0.01, max = 1, interval = 0.01, suffix = "s", callback = function(v)
            local c = Z.zynxVsCfg(); if c then c.void_time = v end
        end })

        -- Strafe (gun) settings
        rageSection:dropdown({ name = "weapon (strafe)",   flag = "RageGunSlot",        items = { "Primary","Secondary","Melee" }, default = "Primary",    callback = function(v) RAGE.gun_slot           = v; Z.swapOverride2 = nil end })
        rageSection:dropdown({ name = "prioritize",        flag = "RagePriorityTarget",  items = { "Auto" },                       default = "Auto",        callback = function(v) RAGE.priority_player   = v end })
        rageSection:toggle({   name = "prioritize hackers",flag = "RageHackerPriority",  default = false,  callback = function(v) RAGE.prioritize_hackers = v end })
        rageSection:toggle({   name = "anti katana",       flag = "RageAntiKatana",      default = false,  callback = function(v) RAGE.anti_katana         = v end })
        rageSection:dropdown({ name = "strafe",            flag = "RageStrafe",          items = { "Under","Inside","Upper","Random" }, default = "Upper",   callback = function(v) RAGE.strafe           = v end })
        rageSection:slider({   name = "under offset",      flag = "RageUnderOffset",     default = 4,    min = 1,   max = 25,  interval = 0.1, suffix = " studs", callback = function(v) RAGE.under_offset  = v end })
        rageSection:slider({   name = "upper height",      flag = "RageUpperHeight",     default = 2,    min = 1,   max = 15,  interval = 0.1, suffix = " studs", callback = function(v) RAGE.upper_height  = v end })
        rageSection:toggle({   name = "swap on empty",     flag = "RageSwapOnEmpty",     default = false, callback = function(v) RAGE.swap_on_empty        = v end })
        rageSection:toggle({   name = "health save",       flag = "RageHealthSave",      default = false, callback = function(v) RAGE.vs.Strafe.health_save = v end })
        rageSection:toggle({   name = "prediction",        flag = "RagePrediction",      default = true,  callback = function(v) RAGE.prediction            = v end })
        rageSection:slider({   name = "prediction strength",flag = "RagePredictionAmount",default=1.2,   min = 0, max = 3, interval = 0.01, callback = function(v) RAGE.prediction_amount = v end })
        rageSection:slider({   name = "shoot attempts",    flag = "RageShootAttempts",   default = 1,    min = 1,   max = 2,   interval = 1,   suffix = "x", callback = function(v) RAGE.shoot_attempts   = v end })

        -- Underground settings
        local col2 = Combat.pages[2]:column({})
        local ugSection = col2:section({ name = "Underground", size = 0.5, icon = "rbxassetid://6031094678" })
        ugSection:dropdown({ name = "weapon",             flag = "RageUndergroundSlot",    items = { "Primary","Secondary","Melee" }, default = "Melee",   callback = function(v) RAGE.underground_slot = v; Z.swapOverride2 = nil end })
        ugSection:slider({   name = "underground offset", flag = "RageUndergroundOffset",  default = -6, min = -9, max = -1, interval = 0.1, suffix = " studs", callback = function(v) RAGE.underground_offset = v; Z.VST.anchorFor = nil; Z.VST.anchorBase = nil end })
        ugSection:toggle({   name = "jitter",             flag = "RageUndergroundJitter",  default = false, callback = function(v) RAGE.underground_jitter = v end })
        ugSection:toggle({   name = "health save",        flag = "RageMeleeHealthSave",    default = false, callback = function(v) RAGE.vs.Underground.health_save = v end })
        ugSection:toggle({   name = "prediction",         flag = "RageMeleePrediction",    default = true,  callback = function(v) RAGE.prediction = v end })
        ugSection:slider({   name = "prediction strength",flag = "RageMeleePredictionAmount",default=1.2,  min = 0, max = 3, interval = 0.01, callback = function(v) RAGE.prediction_amount = v end })
        ugSection:slider({   name = "shoot attempts",     flag = "RageMeleeShootAttempts", default = 1,    min = 1, max = 2,  interval = 1, suffix = "x", callback = function(v) RAGE.shoot_attempts = v end })

        -- Bait settings
        local baitSection = col2:section({ name = "Bait", size = 0.5, icon = "rbxassetid://6031094678" })
        baitSection:dropdown({ name = "weapon",        flag = "RageBaitWeapon", items = { "Primary","Secondary","Melee" }, default = "Primary", callback = function(v) RAGE.bait_weapon = v; Z.swapOverride2 = nil end })
        baitSection:slider({   name = "speed",         flag = "RageBaitSpeed",  default = 1000, min = 100,  max = 10000,  interval = 1,   suffix = " studs/s", callback = function(v) RAGE.bait_speed = v end })
        baitSection:slider({   name = "low point",     flag = "RageBaitMin",    default = 1000, min = 100,  max = 250000, interval = 1,   suffix = " studs",   callback = function(v) RAGE.bait_min   = v end })
        baitSection:slider({   name = "high point",    flag = "RageBaitMax",    default = 70000,min = 100,  max = 250000, interval = 1,   suffix = " studs",   callback = function(v) RAGE.bait_max   = v end })
        baitSection:dropdown({ name = "movement",      flag = "RageBaitMove",   items = { "Smart","Linear","Random" },  default = "Smart",   callback = function(v) RAGE.bait_move   = v end })
        baitSection:slider({   name = "orbit radius",  flag = "RageBaitOrbit",  default = 25,   min = 0,    max = 150,    interval = 1,   suffix = " studs",   callback = function(v) RAGE.bait_orbit  = v end })
        baitSection:slider({   name = "top dwell",     flag = "RageBaitDwell",  default = 2,    min = 0.5,  max = 5,      interval = 0.1, suffix = "s",        callback = function(v) RAGE.bait_dwell  = v end })
        baitSection:toggle({   name = "aim dodge",     flag = "RageBaitDodge",  default = true,  callback = function(v) RAGE.bait_dodge = v end })
        baitSection:toggle({   name = "health save",   flag = "RageBaitHealthSave", default = false, callback = function(v) RAGE.bait_health_save = v end })

        -- FFA settings
        local ffaSection = col2:section({ name = "FFA", size = 0.5, icon = "rbxassetid://6031094678" })
        ffaSection:dropdown({ name = "weapon",             flag = "RageFFAWeapon",         items = { "Primary","Secondary","Melee" },        default = "Primary", callback = function(v) RAGE.ffa_weapon          = v end })
        ffaSection:dropdown({ name = "strafe",             flag = "RageFFAStrafe",         items = { "Under","Inside","Upper","Random" },     default = "Upper",   callback = function(v) RAGE.strafe              = v end })
        ffaSection:toggle({   name = "prioritize hackers", flag = "RageFFAHackerPriority", default = false, callback = function(v) RAGE.prioritize_hackers  = v end })
        ffaSection:slider({   name = "target range",       flag = "RageFFARange",          default = 2000, min = 100, max = 5000, interval = 1, suffix = " studs", callback = function(v) RAGE.ffa_range = v end })
        ffaSection:toggle({   name = "auto collect drops", flag = "RageFFACollect",        default = false, callback = function(v) RAGE.ffa_collect         = v end })
        ffaSection:toggle({   name = "auto respawn",       flag = "RageFFARespawn",        default = false, callback = function(v) RAGE.ffa_respawn         = v end })
        ffaSection:toggle({   name = "no reload",          flag = "RageFFANoReload",       default = true,  callback = function(v) RAGE.ffa_no_reload       = v end })
        ffaSection:toggle({   name = "prediction",         flag = "RageFFAPrediction",     default = true,  callback = function(v) RAGE.prediction          = v end })
        ffaSection:slider({   name = "prediction strength",flag = "RageFFAPredictionAmount",default=1.2,   min = 0, max = 3, interval = 0.01, callback = function(v) RAGE.prediction_amount = v end })
        ffaSection:slider({   name = "shoot attempts",     flag = "RageFFAShootAttempts",  default = 1,    min = 1, max = 2,  interval = 1, suffix = "x",  callback = function(v) RAGE.shoot_attempts = v end })
    end

    -- ============================================================
    -- COMBAT — Gun Mods tab
    -- ============================================================
    do
        local CM = Z.ZX and Z.ZX.visuals or {}
        local col = Combat.pages[3]:column({})
        local gmSection = col:section({ name = "Gun Mods", size = 1, icon = "rbxassetid://6031094678" })

        gmSection:toggle({ name = "melee hitbox",    flag = "MeleeHitbox",          default = false, callback = function(v) CM.MeleeHitbox  = v end })
        gmSection:slider({ name = "hitbox size",     flag = "MeleeHitboxSize",      default = 5,    min = 1,   max = 50,  interval = 0.1, callback = function(v) CM.MeleeHitboxSize = v end })
        gmSection:toggle({ name = "rapid attack",    flag = "RapidAttack",          default = false, callback = function(v) CM.RapidAttack  = v end })
        gmSection:slider({ name = "rapid attack rate",flag = "RapidAttackRate",     default = 0,    min = 0,   max = 1,   interval = 0.01,callback = function(v) CM.RapidAttackRate = v end })
        gmSection:toggle({ name = "rapid fire",      flag = "NoCooldown",           default = false, callback = function(v) CM.RapidFire    = v end })
        gmSection:slider({ name = "rapid fire rate", flag = "RapidFireRate",        default = 0,    min = 0,   max = 1,   interval = 0.01,callback = function(v) CM.RapidFireRate   = v end })
        gmSection:toggle({ name = "full auto",       flag = "FullAuto",             default = false, callback = function(v) CM.FullAuto     = v end })
        gmSection:toggle({ name = "no spread",       flag = "NoSpread",             default = false, callback = function(v) CM.NoSpread     = v end })
        gmSection:slider({ name = "camera recoil reduction", flag = "CameraRecoilReduction", default = 0, min = 0, max = 1, interval = 0.01, callback = function(v) CM.CamRecoil = v end })
        gmSection:slider({ name = "shake recoil reduction",  flag = "ShakeRecoilReduction",  default = 0, min = 0, max = 1, interval = 0.01, callback = function(v) CM.ShakeRecoil = v end })
        gmSection:toggle({ name = "no muzzle flash", flag = "NoMuzzleFlash",        default = false, callback = function(v) Z.ZX.visuals.remove_muzzle_flash = v end })
        gmSection:toggle({ name = "remove tracers",  flag = "VisualsRemoveTracers", default = false, callback = function(v) Z.ZX.visuals.remove_tracers       = v end })
    end

    -- ============================================================
    -- VISUALS — ESP tab
    -- ============================================================
    do
        local cfg = _G.Config or {}
        local col = VisualsMain:column({})
        local espSection = col:section({ name = "ESP", size = 1, icon = "rbxassetid://6031094678" })

        espSection:toggle({ name = "enable",          flag = "box_enabled",          default = false, callback = function(v) if cfg.Box then cfg.Box.MasterEnabled = v end end })
        espSection:slider({ name = "refresh rate",    flag = "esp_refresh_rate",     default = 100,  min = 15,  max = 240, interval = 1, suffix = "hz", callback = function(v) if cfg.ESP then cfg.ESP.TargetHz = v end end })
        espSection:toggle({ name = "boxes",           flag = "box_enabled2",         default = false, callback = function(v) if cfg.Box then cfg.Box.Enable = v end end })
        espSection:toggle({ name = "box fill",        flag = "box_filled",           default = false, callback = function(v) if cfg.Filled then cfg.Filled.Enable = v end end })
        espSection:toggle({ name = "fill rotation",   flag = "box_filled_animated",  default = false, callback = function(v) if cfg.Filled then cfg.Filled.Animated = v end end })
        espSection:slider({ name = "fill transparency",flag = "box_filled_transparency",default = 0.7,min = 0,  max = 1,   interval = 0.01, callback = function(v) if cfg.Filled then cfg.Filled.Transparency = v end end })
        espSection:toggle({ name = "box glow",        flag = "box_glow",             default = false, callback = function(v) if cfg.Glow then cfg.Glow.Enable = v end end })
        espSection:slider({ name = "glow transparency",flag = "box_glow_transparency",default = 0.8, min = 0,  max = 1,   interval = 0.01, callback = function(v) if cfg.Glow then cfg.Glow.Transparency = v end end })
        espSection:toggle({ name = "healthbar",       flag = "healthbar",            default = false, callback = function(v) if cfg.Box and cfg.Box.Healthbar then cfg.Box.Healthbar.Enable = v end end })
        espSection:toggle({ name = "names",           flag = "textesp",              default = false, callback = function(v) if cfg.TextESP then cfg.TextESP.Names = v end end })
        espSection:slider({ name = "name size",       flag = "textesp_namesize",     default = 14,  min = 10,  max = 24,  interval = 1,    callback = function(v) if cfg.TextESP then cfg.TextESP.NameSize = v end end })
        espSection:toggle({ name = "distance",        flag = "textesp_distance",     default = false, callback = function(v) if cfg.TextESP then cfg.TextESP.Distance = v end end })
        espSection:slider({ name = "distance size",   flag = "textesp_distancesize", default = 13,  min = 10,  max = 24,  interval = 1,    callback = function(v) if cfg.TextESP then cfg.TextESP.DistanceSize = v end end })
        espSection:toggle({ name = "tools",           flag = "textesp_tools",        default = false, callback = function(v) if cfg.TextESP then cfg.TextESP.Tools = v end end })
        espSection:slider({ name = "tool size",       flag = "textesp_toolsize",     default = 13,  min = 10,  max = 24,  interval = 1,    callback = function(v) if cfg.TextESP then cfg.TextESP.ToolsSize = v end end })
        espSection:toggle({ name = "skeleton",        flag = "skeleton",             default = false, callback = function(v) if cfg.Skeleton then cfg.Skeleton.Enable = v end end })
        espSection:toggle({ name = "skeleton border", flag = "skeleton_outline",     default = true,  callback = function(v) if cfg.Skeleton then cfg.Skeleton.Outline = v end end })
        espSection:slider({ name = "skeleton thickness",flag = "skeleton_thickness", default = 1,   min = 0.5, max = 5,   interval = 0.1,  callback = function(v) if cfg.Skeleton then cfg.Skeleton.Thickness = v end end })
        espSection:toggle({ name = "tracers",         flag = "tracers",              default = false, callback = function(v) if cfg.Tracers then cfg.Tracers.Enable = v end end })
        espSection:slider({ name = "tracer thickness",flag = "tracers_thickness",    default = 1,   min = 0.5, max = 5,   interval = 0.1,  callback = function(v) if cfg.Tracers then cfg.Tracers.Thickness = v end end })
        espSection:dropdown({ name = "tracer origin", flag = "tracer_origin",        items = { "bottom","middle","top","mouse","muzzle" }, default = "bottom", callback = function(v) Z.ZX.visuals.tracer_origin = v end })
        espSection:slider({ name = "tracer lerp",     flag = "tracer_lerp",          default = 0.15,min = 0,   max = 1,   interval = 0.01, callback = function(v) Z.ZX.visuals.tracer_lerp   = v end })
        espSection:toggle({ name = "chams",           flag = "chams",                default = false, callback = function(v) if cfg.Chams then cfg.Chams.Enable = v end end })
        espSection:slider({ name = "chams transparency",flag = "chams_transparency", default = 0,   min = 0,   max = 1,   interval = 0.01, callback = function(v) if cfg.Chams then cfg.Chams.Transparency = v end end })
        espSection:toggle({ name = "offscreen arrows",flag = "offscreen_arrows_enabled",default = false, callback = function(v) getgenv().offscreen_arrows_enabled = v end })
        espSection:slider({ name = "arrow size",      flag = "offscreen_arrows_size",  default = 10,  min = 5,   max = 50,  interval = 1, callback = function(v) getgenv().offscreen_arrows_size = v end })
        espSection:toggle({ name = "arrows filled",   flag = "offscreen_arrows_filled",default = true,  callback = function(v) getgenv().offscreen_arrows_filled = v end })
        espSection:slider({ name = "arrow thickness", flag = "offscreen_arrows_thickness",default=1,   min = 1,   max = 10,  interval = 0.1, callback = function(v) getgenv().offscreen_arrows_thickness = v end })
        espSection:slider({ name = "arrow transparency",flag="offscreen_arrows_transparency",default=1,min=0,    max = 1,   interval = 0.01,callback = function(v) getgenv().offscreen_arrows_transparency = v end })
        espSection:slider({ name = "arrow distance",  flag = "offscreen_arrows_distance",default=50,   min = 10,  max = 200, interval = 1, callback = function(v) getgenv().offscreen_arrows_distance = v end })
    end

    -- ============================================================
    -- VISUALS — FOV tab
    -- ============================================================
    do
        local col = VisualsMain.pages[2]:column({})
        local saFov = col:section({ name = "Silent Aim FOV", size = 0.5, icon = "rbxassetid://6031094678" })
        saFov:toggle({ name = "show fov",            flag = "FOVShowSilent",             default = false, callback = function(v) Z.ZX.silent_aim.show_fov              = v end })
        saFov:slider({ name = "outline transparency",flag = "FOVOutlineTransparency",    default = 0.1,  min=0, max=1, interval=0.01, callback = function(v) Z.ZX.silent_aim.fov_outline_transparency = v end })
        saFov:toggle({ name = "filled",              flag = "FOVFilled",                 default = false, callback = function(v) Z.ZX.silent_aim.show_fill             = v end })
        saFov:slider({ name = "fill transparency",   flag = "FOVFillTransparency",       default = 0.7,  min=0, max=1, interval=0.01, callback = function(v) Z.ZX.silent_aim.fov_fill_transparency   = v end })
        saFov:toggle({ name = "rainbow",             flag = "FOVRainbow",                default = false, callback = function(v) Z.ZX.silent_aim.rainbow               = v end })
        saFov:slider({ name = "rainbow speed",       flag = "FOVRainbowSpeed",           default = 0.5,  min=0.1, max=5, interval=0.1, callback = function(v) Z.ZX.silent_aim.rainbow_speed         = v end })
        saFov:dropdown({ name = "animation",         flag = "FOVAnimation",              items = {"None","Spin","Pulse","Breathe","Orbit","Flicker"}, default = "None", callback = function(v) Z.ZX.silent_aim.animation = v end })
        saFov:slider({ name = "animation speed",     flag = "FOVAnimationSpeed",         default = 90,   min=1, max=360, interval=1, callback = function(v) Z.ZX.silent_aim.animation_speed         = v end })
        saFov:slider({ name = "movement lerp",       flag = "FOVLerp",                   default = 0.15, min=0, max=1,   interval=0.01, callback = function(v) Z.ZX.silent_aim.lerp                 = v end })
        saFov:dropdown({ name = "position",          flag = "FOVPosition",               items = {"Center","Barrel","Target"}, default = "Center", callback = function(v) Z.ZX.silent_aim.position   = v end })
        saFov:slider({ name = "thickness",           flag = "FOVThickness",              default = 2,    min=1, max=10,  interval=1, callback = function(v) Z.ZX.silent_aim.fov_thickness            = v end })

        local col2 = VisualsMain.pages[2]:column({})
        local abFov = col2:section({ name = "Aimbot FOV", size = 0.5, icon = "rbxassetid://6031094678" })
        abFov:toggle({ name = "show fov",            flag = "FOVShowAimbot",             default = false, callback = function(v) Z.ZX.aimbot.show_fov              = v end })
        abFov:slider({ name = "outline transparency",flag = "FOVAimbotOutlineTransparency",default=0.1, min=0, max=1, interval=0.01, callback = function(v) Z.ZX.aimbot.fov_outline_transparency = v end })
        abFov:toggle({ name = "filled",              flag = "FOVAimbotFilled",           default = false, callback = function(v) Z.ZX.aimbot.show_fill             = v end })
        abFov:slider({ name = "fill transparency",   flag = "FOVAimbotFillTransparency", default = 0.7,  min=0, max=1, interval=0.01, callback = function(v) Z.ZX.aimbot.fov_fill_transparency   = v end })
        abFov:toggle({ name = "rainbow",             flag = "FOVAimbotRainbow",          default = false, callback = function(v) Z.ZX.aimbot.rainbow               = v end })
        abFov:slider({ name = "rainbow speed",       flag = "FOVAimbotRainbowSpeed",     default = 0.5,  min=0.1,max=5, interval=0.1, callback = function(v) Z.ZX.aimbot.rainbow_speed            = v end })
        abFov:dropdown({ name = "animation",         flag = "FOVAimbotAnimation",        items = {"None","Spin","Pulse","Breathe","Orbit","Flicker"}, default = "None", callback = function(v) Z.ZX.aimbot.animation = v end })
        abFov:slider({ name = "animation speed",     flag = "FOVAimbotAnimationSpeed",   default = 90,   min=1, max=360, interval=1, callback = function(v) Z.ZX.aimbot.animation_speed            = v end })
        abFov:slider({ name = "movement lerp",       flag = "FOVAimbotLerp",             default = 0.15, min=0, max=1,   interval=0.01, callback = function(v) Z.ZX.aimbot.lerp                   = v end })
        abFov:dropdown({ name = "position",          flag = "FOVAimbotPosition",         items = {"Center","Barrel","Target"}, default = "Center", callback = function(v) Z.ZX.aimbot.position     = v end })
        abFov:slider({ name = "thickness",           flag = "FOVAimbotThickness",        default = 2,    min=1, max=10,  interval=1, callback = function(v) Z.ZX.aimbot.fov_thickness              = v end })
    end

    -- ============================================================
    -- VISUALS — Target HUD tab
    -- ============================================================
    do
        local thcfg = {}
        local col = VisualsMain.pages[3]:column({})
        local hudSection = col:section({ name = "Target HUD", size = 1, icon = "rbxassetid://6031094678" })
        hudSection:toggle({ name = "enabled",    flag = "TargetHudEnabled",   default = false, callback = function(v) thcfg.enabled = v end })
        hudSection:slider({ name = "offset x",   flag = "TargetHudOffsetX",   default = 0,    min=-500, max=500, interval=1, callback = function(v) thcfg.offset_x = v end })
        hudSection:slider({ name = "offset y",   flag = "TargetHudOffsetY",   default = 0,    min=-500, max=500, interval=1, callback = function(v) thcfg.offset_y = v end })
        hudSection:slider({ name = "item scale", flag = "TargetHudItemScale", default = 1,    min=0.5,  max=2,   interval=0.05,callback = function(v) thcfg.item_scale = v end })
        hudSection:slider({ name = "ui scale",   flag = "TargetHudUiScale",   default = 1,    min=0.5,  max=2,   interval=0.05,callback = function(v) thcfg.ui_scale = v end })
        hudSection:dropdown({ name = "show",     flag = "TargetHudShow",      items = {"Always","On Target","When ADS"}, default = "Always", callback = function(v) thcfg.show = v end })
    end

    -- ============================================================
    -- VISUALS — Viewmodel tab
    -- ============================================================
    do
        local col = VisualsMain.pages[4]:column({})
        local vmSection = col:section({ name = "Viewmodel Offsets", size = 0.5, icon = "rbxassetid://6031094678" })
        vmSection:toggle({ name = "offsets enabled", flag = "VM_Enabled", default = false, callback = function(v) Z.ZX.viewmodel.offsets_enabled = v end })
        vmSection:slider({ name = "position x", flag = "VM_X",  default = 0, min=-5, max=5, interval=0.01, callback = function(v) Z.ZX.viewmodel.x = v end })
        vmSection:slider({ name = "position y", flag = "VM_Y",  default = 0, min=-5, max=5, interval=0.01, callback = function(v) Z.ZX.viewmodel.y = v end })
        vmSection:slider({ name = "position z", flag = "VM_Z",  default = 0, min=-5, max=5, interval=0.01, callback = function(v) Z.ZX.viewmodel.z = v end })
        vmSection:slider({ name = "rotation x", flag = "VM_RX", default = 0, min=-180, max=180, interval=1, suffix="°", callback = function(v) Z.ZX.viewmodel.rx = v end })
        vmSection:slider({ name = "rotation y", flag = "VM_RY", default = 0, min=-180, max=180, interval=1, suffix="°", callback = function(v) Z.ZX.viewmodel.ry = v end })
        vmSection:slider({ name = "rotation z", flag = "VM_RZ", default = 0, min=-180, max=180, interval=1, suffix="°", callback = function(v) Z.ZX.viewmodel.rz = v end })
        vmSection:toggle({ name = "disable arms",    flag = "DisableArms",   default = false, callback = function(v) Z.ZX.viewmodel.disable_arms = v end })
        vmSection:dropdown({ name = "disable animation", flag = "AnimDisable", items = { "None","Walk","Idle","Both" }, default = "None", callback = function(v) Z.ZX.viewmodel.disable_anim = v end })

        local col2 = VisualsMain.pages[4]:column({})
        local mats = { "Neon","ForceField","SmoothPlastic","Glass","Metal","Wood" }
        local vmcSection = col2:section({ name = "Viewmodel Chams", size = 0.5, icon = "rbxassetid://6031094678" })
        vmcSection:toggle({ name = "gun chams",          flag = "GunChams",             default = false, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.gun = v end })
        vmcSection:dropdown({ name = "gun material",     flag = "GunMaterial",          items = mats, default = "Neon",        callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.gun_mat = Enum.Material[v] end })
        vmcSection:slider({ name = "gun transparency",   flag = "GunChamTransparency",  default = 0, min=0, max=1, interval=0.01, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.gun_trans = v end })
        vmcSection:toggle({ name = "arm chams",          flag = "ArmChams",             default = false, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.arm = v end })
        vmcSection:dropdown({ name = "arm material",     flag = "ArmMaterial",          items = mats, default = "ForceField",  callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.arm_mat = Enum.Material[v] end })
        vmcSection:slider({ name = "arm transparency",   flag = "ArmChamTransparency",  default = 0, min=0, max=1, interval=0.01, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.arm_trans = v end })
        vmcSection:toggle({ name = "gun highlight",      flag = "GunHighlight",         default = false, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.gun_hl = v end })
        vmcSection:slider({ name = "gun fill transparency", flag = "GunHighlightFillTransparency", default = 0, min=0, max=1, interval=0.01, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.gun_hl_fill = v end })
        vmcSection:slider({ name = "gun outline transparency",flag = "GunHighlightOutlineTransparency",default=0, min=0,max=1,interval=0.01, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.gun_hl_outline = v end })
        vmcSection:toggle({ name = "arm highlight",      flag = "ArmHighlight",         default = false, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.arm_hl = v end })
        vmcSection:slider({ name = "arm fill transparency",   flag = "ArmHighlightFillTransparency",    default = 0, min=0, max=1, interval=0.01, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.arm_hl_fill = v end })
        vmcSection:slider({ name = "arm outline transparency", flag = "ArmHighlightOutlineTransparency", default = 0, min=0, max=1, interval=0.01, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.arm_hl_outline = v end })
        vmcSection:toggle({ name = "highlight through walls", flag = "VMHighlightThroughWalls", default = false, callback = function(v) Z.ZX.viewmodel_chams = Z.ZX.viewmodel_chams or {}; Z.ZX.viewmodel_chams.through_walls = v end })
    end

    -- ============================================================
    -- WORLD — Lighting tab
    -- ============================================================
    do
        local col = WorldMain:column({})
        local lightSection = col:section({ name = "Lighting", size = 1, icon = "rbxassetid://6031094678" })
        lightSection:toggle({ name = "fog",          flag = "WorldFogEnabled",         default = false, callback = function(v) Z.ZX.world.fog_enabled = v end })
        lightSection:slider({ name = "fog start",    flag = "WorldFogStart",           default = 150,  min=0, max=1000, interval=1, callback = function(v) Z.ZX.world.fog_start = v end })
        lightSection:slider({ name = "fog end",      flag = "WorldFogEnd",             default = 550,  min=0, max=5000, interval=1, callback = function(v) Z.ZX.world.fog_end   = v end })
        lightSection:toggle({ name = "ambient",      flag = "WorldAmbientEnabled",     default = false, callback = function(v) Z.ZX.world.ambient_enabled = v end })
        lightSection:toggle({ name = "clock time",   flag = "WorldClockEnabled",       default = false, callback = function(v) Z.ZX.world.clock_enabled    = v end })
        lightSection:slider({ name = "time",         flag = "WorldClockTime",          default = 14,   min=0, max=24,   interval=0.1, callback = function(v) Z.ZX.world.clock_time        = v end })
        lightSection:toggle({ name = "brightness",   flag = "WorldBrightnessEnabled",  default = false, callback = function(v) Z.ZX.world.brightness_enabled = v end })
        lightSection:slider({ name = "brightness level",flag="WorldBrightnessLevel",   default = 1,    min=0, max=5,    interval=0.1, callback = function(v) Z.ZX.world.brightness_level = v end })
        lightSection:toggle({ name = "exposure",     flag = "WorldExposureEnabled",    default = false, callback = function(v) Z.ZX.world.exposure_enabled = v end })
        lightSection:slider({ name = "exposure level",flag="WorldExposureLevel",       default = 0,    min=-3,max=3,    interval=0.1, callback = function(v) Z.ZX.world.exposure_level  = v end })

        local col2 = WorldMain:column({})
        local skySection = col2:section({ name = "Skybox", size = 0.5, icon = "rbxassetid://6031094678" })
        skySection:toggle({ name = "custom skybox",  flag = "WorldSkyboxEnabled",      default = false, callback = function(v) Z.ZX.world.skybox_enabled = v; pcall(function() UpdateSkybox() end) end })
        skySection:dropdown({ name = "skybox",       flag = "WorldSkyboxSelected",     items = pcall(function() return skyboxList end) and skyboxList or {}, default = 1, callback = function(v) Z.ZX.world.skybox_selected = v; pcall(function() UpdateSkybox() end) end })

        local aspectSection = col2:section({ name = "Aspect Ratio", size = 0.5, icon = "rbxassetid://6031094678" })
        aspectSection:toggle({ name = "enable",   flag = "aspect_ratio_master", default = false, callback = function(v) if _G.AspectRatioSettings then _G.AspectRatioSettings.Enabled = v; if v then pcall(aspectratioupdater) else pcall(stopaspectratio) end end end })
        aspectSection:slider({ name = "x ratio",  flag = "aspect_ratio_x",     default = 16,   min=1, max=13,  interval=1, callback = function(v) if _G.AspectRatioSettings then _G.AspectRatioSettings.X = v end end })
        aspectSection:slider({ name = "y ratio",  flag = "aspect_ratio_y",     default = 9,    min=10,max=32,  interval=1, callback = function(v) if _G.AspectRatioSettings then _G.AspectRatioSettings.Y = v end end })
    end

    -- ============================================================
    -- WORLD — Ambience tab
    -- ============================================================
    do
        local col = WorldAmbience:column({})
        local atmoSection = col:section({ name = "Atmosphere", size = 0.5, icon = "rbxassetid://6031094678" })
        atmoSection:toggle({ name = "atmosphere",  flag = "WorldAtmosphereEnabled",  default = false, callback = function(v) Z.ZX.world.atmosphere_enabled = v end })
        atmoSection:slider({ name = "density",     flag = "WorldAtmosphereDensity",  default = 0.5,  min=0,max=1,interval=0.01, callback = function(v) Z.ZX.world.atmosphere_density = v end })

        local soundSection = col:section({ name = "Ambient Sound", size = 0.5, icon = "rbxassetid://6031094678" })
        soundSection:dropdown({ name = "sound",   flag = "AmbientSoundDropdown", items = {"None","Rain","Night","Birds Chirping","Jungle Birds","Campfire Crackling","Night Crickets","Snow Storm"}, default = "None", callback = function(v) pcall(playambientsound, v) end })
        soundSection:slider({  name = "volume",   flag = "AmbientSoundVolume",   default = 6, min=0, max=10, interval=0.1, callback = function(v) if curambientsound then curambientsound.Volume = v/10 end end })
    end

    -- ============================================================
    -- WORLD — Post FX tab
    -- ============================================================
    do
        local col = WorldPost:column({})
        local postSection = col:section({ name = "Post Processing", size = 1, icon = "rbxassetid://6031094678" })
        postSection:toggle({ name = "bloom",           flag = "WorldBloomEnabled",          default = false, callback = function(v) Z.ZX.world.bloom_enabled = v end })
        postSection:slider({ name = "bloom intensity", flag = "WorldBloomIntensity",        default = 1,  min=0, max=5,   interval=0.1, callback = function(v) Z.ZX.world.bloom_intensity = v end })
        postSection:slider({ name = "bloom size",      flag = "WorldBloomSize",             default = 24, min=0, max=100, interval=1,   callback = function(v) Z.ZX.world.bloom_size      = v end })
        postSection:slider({ name = "bloom threshold", flag = "WorldBloomThreshold",        default = 0.9,min=0, max=1,   interval=0.01,callback = function(v) Z.ZX.world.bloom_threshold = v end })
        postSection:toggle({ name = "blur",            flag = "WorldBlurEnabled",           default = false, callback = function(v) Z.ZX.world.blur_enabled = v end })
        postSection:slider({ name = "blur size",       flag = "WorldBlurSize",              default = 12, min=0, max=50,  interval=1,   callback = function(v) Z.ZX.world.blur_size       = v end })
        postSection:toggle({ name = "sun rays",        flag = "WorldSunRaysEnabled",        default = false, callback = function(v) Z.ZX.world.sun_rays_enabled = v end })
        postSection:slider({ name = "sun rays intensity",flag="WorldSunRaysIntensity",      default = 0.25,min=0,max=1,  interval=0.01,callback = function(v) Z.ZX.world.sun_rays_intensity = v end })
        postSection:slider({ name = "sun rays spread", flag = "WorldSunRaysSpread",         default = 1,  min=0, max=1,   interval=0.01,callback = function(v) Z.ZX.world.sun_rays_spread   = v end })
        postSection:toggle({ name = "color correction",flag = "WorldColorCorrectionEnabled",default = false, callback = function(v) Z.ZX.world.color_correction_enabled = v end })
        postSection:slider({ name = "saturation",      flag = "WorldSaturation",            default = 0,  min=-1,max=1,   interval=0.1, callback = function(v) Z.ZX.world.saturation = v end })
        postSection:slider({ name = "contrast",        flag = "WorldContrast",              default = 0,  min=-1,max=1,   interval=0.1, callback = function(v) Z.ZX.world.contrast   = v end })
    end

    -- ============================================================
    -- WORLD — Misc (Tracers, Hit Sounds, Weather, Bullet Tracers)
    -- ============================================================
    do
        local col = WorldMisc2:column({})
        local tracSection = col:section({ name = "Bullet Tracers", size = 0.5, icon = "rbxassetid://6031094678" })
        tracSection:toggle({ name = "enabled",     flag = "TracerEnabled",  default = false, callback = function(v) pcall(function() tracerEnabled = v end) end })
        tracSection:dropdown({ name = "style",     flag = "TracerStyle",    items = {"Beam","Line","Cone"}, default = "Line", callback = function(v) pcall(function() tracerStyle = v end) end })
        tracSection:slider({ name = "duration",    flag = "TracerDuration", default = 3,   min=0.1, max=10, interval=0.1, callback = function(v) pcall(function() tracerDuration = v end) end })
        tracSection:slider({ name = "size",        flag = "TracerSize",     default = 1,   min=0.5, max=5,  interval=0.1, callback = function(v) pcall(function() tracerSize = v end) end })
        tracSection:slider({ name = "fade time",   flag = "TracerFade",     default = 0.5, min=0,   max=2,  interval=0.1, callback = function(v) pcall(function() tracerFadeTime = v end) end })

        local hitSection = col:section({ name = "Hit Sounds", size = 0.5, icon = "rbxassetid://6031094678" })
        local HitFX = {}
        hitSection:toggle({   name = "enabled",          flag = "HitSoundEnabled",   default = false, callback = function(v) pcall(function() HitFX.Enabled = v end) end })
        hitSection:dropdown({ name = "head hit sound",   flag = "HitSoundHead",      items = {"Default","Crack","Pop","Ping"}, default = "Default", callback = function(v) HitFX.Head = v end })
        hitSection:slider({   name = "head volume",      flag = "HitSoundHeadVol",   default = 1,   min=0.1,max=1.5,interval=0.1, callback = function(v) HitFX.HeadVol   = v end })
        hitSection:slider({   name = "head pitch",       flag = "HitSoundHeadPitch", default = 1,   min=0.1,max=3,  interval=0.1, callback = function(v) HitFX.HeadPitch = v end })
        hitSection:dropdown({ name = "body hit sound",   flag = "HitSoundBody",      items = {"Default","Thud","Slap","Ping"}, default = "Default", callback = function(v) HitFX.Body = v end })
        hitSection:slider({   name = "body volume",      flag = "HitSoundBodyVol",   default = 1,   min=0.1,max=1.5,interval=0.1, callback = function(v) HitFX.BodyVol   = v end })
        hitSection:slider({   name = "body pitch",       flag = "HitSoundBodyPitch", default = 1,   min=0.1,max=3,  interval=0.1, callback = function(v) HitFX.BodyPitch = v end })
        hitSection:toggle({   name = "kill sound",       flag = "KillSoundEnabled",  default = false, callback = function(v) HitFX.KillEnabled = v end })
        hitSection:dropdown({ name = "kill sound",       flag = "KillSoundName",     items = {"Default","Explosion","Bell","Yell"}, default = "Default", callback = function(v) HitFX.Kill = v end })
        hitSection:slider({   name = "kill volume",      flag = "KillSoundVol",      default = 1,   min=0.1,max=1.5,interval=0.1, callback = function(v) HitFX.KillVol   = v end })
        hitSection:slider({   name = "kill pitch",       flag = "KillSoundPitch",    default = 1,   min=0.1,max=3,  interval=0.1, callback = function(v) HitFX.KillPitch = v end })
        hitSection:toggle({   name = "mute game hitmarker",flag="MuteGameHitmarker", default = false, callback = function(v) pcall(function() HitFX.MuteNative = v end) end })

        local col2 = WorldMisc2:column({})
        local weatherSection = col2:section({ name = "Weather", size = 1, icon = "rbxassetid://6031094678" })
        weatherSection:toggle({ name = "enable",       flag = "ZWeatherEnable",   default = false, callback = function(v) pcall(function() ZWeather.enabled = v end) end })
        weatherSection:dropdown({ name = "preset",     flag = "ZWeatherPreset",   items = {"Rain","Snow","Fog","Hail","Ash"}, default = "Rain", callback = function(v) pcall(function() ZWeather.preset = v end) end })
        weatherSection:slider({ name = "intensity",    flag = "ZWeatherIntensity",default = 1,  min=0, max=2,   interval=0.01, callback = function(v) pcall(function() ZWeather.intensity    = v end) end })
        weatherSection:slider({ name = "rate",         flag = "ZWeatherRate",     default = 1,  min=0, max=3,   interval=0.01, callback = function(v) pcall(function() ZWeather.rate         = v end) end })
        weatherSection:slider({ name = "speed",        flag = "ZWeatherSpeed",    default = 1,  min=0.5,max=3,  interval=0.01, callback = function(v) pcall(function() ZWeather.speed        = v end) end })
        weatherSection:slider({ name = "size",         flag = "ZWeatherSize",     default = 1,  min=0.5,max=2,  interval=0.01, callback = function(v) pcall(function() ZWeather.size         = v end) end })
        weatherSection:slider({ name = "glow",         flag = "ZWeatherGlow",     default = 0.6,min=0, max=1,   interval=0.01, callback = function(v) pcall(function() ZWeather.glow         = v end) end })
        weatherSection:slider({ name = "spread",       flag = "ZWeatherSpread",   default = 3,  min=0, max=3,   interval=0.01, callback = function(v) pcall(function() ZWeather.spread       = v end) end })
        weatherSection:slider({ name = "height",       flag = "ZWeatherHeight",   default = 45, min=10,max=100, interval=1,    callback = function(v) pcall(function() ZWeather.height       = v end) end })
        weatherSection:slider({ name = "wind strength",flag = "ZWeatherWindStrength",default=0, min=0, max=20,  interval=0.1,  callback = function(v) pcall(function() ZWeather.wind_strength = v end) end })
        weatherSection:slider({ name = "wind angle",   flag = "ZWeatherWindAngle",default = 0,  min=0, max=360, interval=1,    callback = function(v) pcall(function() ZWeather.wind_angle   = v end) end })
    end

    -- ============================================================
    -- CHARACTER — Movement tab
    -- ============================================================
    do
        local col = CharMain:column({})
        local movSection = col:section({ name = "Movement", size = 0.5, icon = "rbxassetid://6031094678" })
        movSection:toggle({ name = "walkspeed",         flag = "WalkspeedEnabled",    default = false, callback = function(v) Z.ZX.character.walkspeed.enable     = v end })
        movSection:slider({ name = "multiplier",        flag = "WalkspeedMultiplier", default = 1.5,  min=1, max=5, interval=0.01, callback = function(v) Z.ZX.character.walkspeed.multiplier = v end })
        movSection:toggle({ name = "fly",               flag = "FlyEnabled",          default = false, callback = function(v) Z.ZX.character.fly.enable           = v end })
        movSection:slider({ name = "fly speed",         flag = "FlySpeed",            default = 50,   min=10,max=200,interval=1,   callback = function(v) Z.ZX.character.fly.speed             = v end })
        movSection:keybind({ name = "fly keybind",      flag = "FlyKeybind",          key = nil, mode = "Toggle", callback = function(v) Z.ZX.character.fly.enable = v end })
        movSection:toggle({ name = "slide boost",       flag = "SlideBoost",          default = false, callback = function(v) Z.ZX.character.slide_boost.enable   = v end })
        movSection:slider({ name = "slide speed",       flag = "SlideBoostSpeed",     default = 60,   min=20,max=150,interval=1,   callback = function(v) Z.ZX.character.slide_boost.speed    = v end })
        movSection:toggle({ name = "double jump height",flag = "DoubleJumpHeightEnable",default=false, callback = function(v) pcall(function() Z.ZX.character.double_jump_height_enabled = v end) end })
        movSection:slider({ name = "height",            flag = "DoubleJumpHeight",    default = 50,   min=5, max=200,interval=0.1, suffix=" vel", callback = function(v) pcall(function() Z.ZX.character.double_jump_height = v end) end })
        movSection:toggle({ name = "noclip",            flag = "NoclipEnabled",       default = false, callback = function(v) Z.ZX.character.noclip.enable         = v end })
        movSection:keybind({ name = "noclip keybind",   flag = "NoclipKeybind",       key = nil, mode = "Toggle", callback = function(v) Z.ZX.character.noclip.enable = v end })
        movSection:toggle({ name = "infinite double jumps",flag="InfDoubleJumps",     default = false, callback = function(v) pcall(function() Z.ZX.character.inf_jumps = v end) end })

        local col2 = CharMain:column({})
        local spinSection = col2:section({ name = "Spinbot", size = 0.5, icon = "rbxassetid://6031094678" })
        spinSection:toggle({ name = "enabled",    flag = "SpinbotEnabled",    default = false, callback = function(v) pcall(function() SPINBOT.enabled = v end) end })
        spinSection:dropdown({ name = "mode",     flag = "SpinbotMode",       items = {"Spin","Jitter","Static"}, default = "Spin", callback = function(v) pcall(function() SPINBOT.mode = v end) end })
        spinSection:slider({ name = "speed",      flag = "SpinbotSpeed",      default = 360,  min=1,   max=3600, interval=1,    suffix="°/s", callback = function(v) pcall(function() SPINBOT.speed = v end) end })
        spinSection:slider({ name = "jitter min", flag = "SpinbotJitterMin",  default = -90,  min=-180,max=0,    interval=1,    suffix="°",   callback = function(v) pcall(function() SPINBOT.jitter_min = v end) end })
        spinSection:slider({ name = "jitter max", flag = "SpinbotJitterMax",  default = 90,   min=0,   max=180,  interval=1,    suffix="°",   callback = function(v) pcall(function() SPINBOT.jitter_max = v end) end })
        spinSection:slider({ name = "jitter speed",flag="SpinbotJitterSpeed", default = 15,   min=1,   max=60,   interval=1,    callback = function(v) pcall(function() SPINBOT.jitter_speed = v end) end })

        local orbitSection = col2:section({ name = "Orbit", size = 0.5, icon = "rbxassetid://6031094678" })
        orbitSection:toggle({ name = "enabled",        flag = "OrbitEnabled",  default = false, callback = function(v) pcall(function() ORBIT.enabled = v end) end })
        orbitSection:slider({ name = "orbit speed",    flag = "OrbitSpeed",    default = 90,  min=10, max=360, interval=1,   suffix="°/s",    callback = function(v) pcall(function() ORBIT.speed    = v end) end })
        orbitSection:slider({ name = "orbit distance", flag = "OrbitDistance", default = 12,  min=3,  max=60,  interval=0.1, suffix=" studs", callback = function(v) pcall(function() ORBIT.distance = v end) end })
        orbitSection:slider({ name = "orbit height",   flag = "OrbitHeight",   default = 3,   min=-10,max=30,  interval=0.1, suffix=" studs", callback = function(v) pcall(function() ORBIT.height   = v end) end })
    end

    -- ============================================================
    -- CHARACTER — Misc (Anti Aim)
    -- ============================================================
    do
        local ZAA = Z.ZAA or {}
        local col = CharExtra:column({})
        local aaSection = col:section({ name = "Anti Aim", size = 1, icon = "rbxassetid://6031094678" })
        aaSection:toggle({ name = "enabled",        flag = "ZAAEnabled",        default = false, callback = function(v) ZAA.enabled = v; getgenv().ZynxZAAOn = v end })
        aaSection:dropdown({ name = "pitch type",   flag = "ZAAPitchType",      items = {"Off","Up","Down","Custom"}, default = "Off", callback = function(v) ZAA.pitch_type = v end })
        aaSection:slider({ name = "pitch offset",   flag = "ZAAPitchOffset",    default = 45,   min=-89,max=89,  interval=1, suffix="°", callback = function(v) ZAA.pitch_offset  = v end })
        aaSection:slider({ name = "pitch custom",   flag = "ZAAPitchCustom",    default = 0,    min=-89,max=89,  interval=1, suffix="°", callback = function(v) ZAA.pitch_custom  = v end })
        aaSection:dropdown({ name = "yaw type",     flag = "ZAAYawType",        items = {"Off","Spin","Jitter","Custom","Flood"}, default = "Off", callback = function(v) ZAA.yaw_type = v end })
        aaSection:slider({ name = "yaw custom",     flag = "ZAAYawCustom",      default = 0,    min=-180,max=180,interval=1, suffix="°", callback = function(v) ZAA.yaw_custom     = v end })
        aaSection:slider({ name = "speed",          flag = "ZAASpeed",          default = 500,  min=1,  max=500, interval=1, callback = function(v) ZAA.speed        = v end })
        aaSection:slider({ name = "spin min",       flag = "ZAASpinMin",        default = -90,  min=-180,max=0,  interval=1, suffix="°", callback = function(v) ZAA.spin_min     = v end })
        aaSection:slider({ name = "spin max",       flag = "ZAASpinMax",        default = 90,   min=0,  max=180, interval=1, suffix="°", callback = function(v) ZAA.spin_max     = v end })
        aaSection:slider({ name = "jitter min",     flag = "ZAAJitterMin",      default = -60,  min=-180,max=0,  interval=1, suffix="°", callback = function(v) ZAA.jitter_min   = v end })
        aaSection:slider({ name = "jitter max",     flag = "ZAAJitterMax",      default = 60,   min=0,  max=180, interval=1, suffix="°", callback = function(v) ZAA.jitter_max   = v end })
        aaSection:slider({ name = "jitter speed",   flag = "ZAAJitterSpeed",    default = 60,   min=1,  max=60,  interval=1, callback = function(v) ZAA.jitter_speed = v end })
        aaSection:slider({ name = "flood amount",   flag = "ZAAFloodAmount",    default = 5,    min=1,  max=10,  interval=1, suffix="x", callback = function(v) ZAA.flood_amount = v end })
    end

    -- ============================================================
    -- MISC — Main tab
    -- ============================================================
    do
        local col = MiscMain:column({})
        local exploitSection = col:section({ name = "Exploits", size = 0.5, icon = "rbxassetid://6031094678" })
        exploitSection:toggle({ name = "auto tripmine",   flag = "TripmineAuto",   default = false, callback = function(v) pcall(function() _G.ZynxTripmine and _G.ZynxTripmine.SetEnabled(v) end); getgenv().ZynxTripmineOn = v end })
        exploitSection:toggle({ name = "no flashbang",    flag = "NoFlashbang",    default = false, callback = function(v) pcall(function() if _G.ZynxExploits then _G.ZynxExploits.SetFlashbang(v) end end) end })
        exploitSection:toggle({ name = "no ads vignette", flag = "NoADSVignette",  default = false, callback = function(v) pcall(function() if _G.ZynxExploits then _G.ZynxExploits.SetVignette(v) end end) end })

        local loadoutSection = col:section({ name = "Auto Select Loadout", size = 0.5, icon = "rbxassetid://6031094678" })
        loadoutSection:toggle({ name = "enable", flag = "AutoLoadoutEnable", default = false, callback = function(v) Z.ZX.auto_loadout.enable = v end })
        local function getClassList(c) local ok,r = pcall(function() return Z.item_lib and Z.item_lib.GetClassList and Z.item_lib:GetClassList(c) or {} end); return ok and r or {} end
        loadoutSection:dropdown({ name = "primary",   flag = "LoadoutPrimary",   items = getClassList("primary"),   default = 1, callback = function(v) Z.ZX.auto_loadout.loadout[1] = v end })
        loadoutSection:dropdown({ name = "secondary", flag = "LoadoutSecondary", items = getClassList("secondary"), default = 1, callback = function(v) Z.ZX.auto_loadout.loadout[2] = v end })
        loadoutSection:dropdown({ name = "melee",     flag = "LoadoutMelee",     items = getClassList("melee"),     default = 1, callback = function(v) Z.ZX.auto_loadout.loadout[3] = v end })
        loadoutSection:dropdown({ name = "utility",   flag = "LoadoutUtility",   items = getClassList("utility"),   default = 1, callback = function(v) Z.ZX.auto_loadout.loadout[4] = v end })

        local col2 = MiscMain:column({})
        local queueSection = col2:section({ name = "Auto Queue", size = 0.5, icon = "rbxassetid://6031094678" })
        queueSection:toggle({ name = "enable",     flag = "queueenabled", default = false, callback = function(v) pcall(function() queueenabled = v; if v then queuestart() else queuestop() end end) end })
        queueSection:dropdown({ name = "mode",     flag = "queuemode",    items = {"1v1","2v2","3v3","4v4","5v5"}, default = "1v1", callback = function(v) pcall(function() queuemode = v; if queueenabled then queuestop(); queuestart() end end) end })
        queueSection:toggle({ name = "ranked",     flag = "ranked",       default = false, callback = function(v) pcall(function() ranked = v; if queueenabled then queuestop(); queuestart() end end) end })

        local autobanSection = col2:section({ name = "Auto Ban & Vote", size = 0.5, icon = "rbxassetid://6031094678" })
        autobanSection:toggle({ name = "auto ban",     flag = "AutoBanEnabled", default = false, callback = function(v) pcall(function() autoban_enabled = v end) end })
        autobanSection:dropdown({ name = "ban first",  flag = "AutoBanFirst",   items = {"None","Map1","Map2","Map3"}, default = "None", callback = function(v) pcall(function() autoban_first = v end) end })
        autobanSection:dropdown({ name = "ban second", flag = "AutoBanSecond",  items = {"None","Map1","Map2","Map3"}, default = "None", callback = function(v) pcall(function() autoban_second = v end) end })
        autobanSection:toggle({ name = "auto vote maps", flag = "AutoVoteMaps", default = false, callback = function(v) pcall(function() autovote_enabled = v end) end })
        autobanSection:dropdown({ name = "vote map",   flag = "AutoVoteMapList",items = {"None","Map1","Map2","Map3"}, default = "None", callback = function(v) pcall(function() autovote_map = v end) end })

        local staffSection = col2:section({ name = "Staff Detector", size = 0.5, icon = "rbxassetid://6031094678" })
        staffSection:toggle({ name = "enabled",         flag = "StaffDetectorEnabled", default = false, callback = function(v) pcall(function() StaffDetector.SetEnabled(v) end) end })
        staffSection:dropdown({ name = "mod action",    flag = "StaffModActions",      items = {"None","Notify","Log"},  default = "Notify", callback = function(v) pcall(function() StaffDetector.SetModAction(v) end) end })
        staffSection:dropdown({ name = "friend action", flag = "StaffFriendActions",   items = {"None","Notify","Log"},  default = "None",   callback = function(v) pcall(function() StaffDetector.SetFriendAction(v) end) end })
        Z.OnUnload(function() pcall(function() StaffDetector.Destroy(true) end) end)
    end

    -- ============================================================
    -- MISC — Spoof tab
    -- ============================================================
    do
        local S = {}
        local col = MiscExtra:column({})
        local youSection = col:section({ name = "Spoof You", size = 0.5, icon = "rbxassetid://6031094678" })
        youSection:toggle({   name = "enabled",         flag = "SpoofYouEnabled",    default = false, callback = function(v) S.you = S.you or {}; S.you.enabled = v end })
        youSection:textbox({  name = "username",         flag = "SpoofYouUsername",   default = "", placeholder = "username...",    callback = function(v) S.you = S.you or {}; S.you.username = v end })
        youSection:textbox({  name = "display name",     flag = "SpoofYouDisplay",    default = "", placeholder = "display name...",callback = function(v) S.you = S.you or {}; S.you.display  = v end })
        youSection:textbox({  name = "level",            flag = "SpoofYouLevel",      default = "", placeholder = "level...",       callback = function(v) S.you = S.you or {}; S.you.level    = v end })
        youSection:textbox({  name = "win streak",       flag = "SpoofYouStreak",     default = "", placeholder = "streak...",      callback = function(v) S.you = S.you or {}; S.you.streak   = v end })
        youSection:textbox({  name = "wins",             flag = "SpoofYouWins",       default = "", placeholder = "wins...",        callback = function(v) S.you = S.you or {}; S.you.wins     = v end })
        youSection:textbox({  name = "win %",            flag = "SpoofYouWinPercent", default = "", placeholder = "win %...",       callback = function(v) S.you = S.you or {}; S.you.winpercent = v end })
        youSection:dropdown({ name = "rank",             flag = "SpoofYouRank",       items = {"Bronze","Silver","Gold","Platinum","Diamond","Champion"}, default = "Bronze", callback = function(v) S.you = S.you or {}; S.you.rank = v end })
        youSection:textbox({  name = "custom rank name", flag = "SpoofYouRankName",   default = "", placeholder = "overrides dropdown...", callback = function(v) S.you = S.you or {}; S.you.custom_rank_name = v end })
        youSection:textbox({  name = "keys",             flag = "SpoofYouKeys",       default = "", placeholder = "amount...",      callback = function(v) S.you = S.you or {}; S.you.keys = v end })
        youSection:toggle({   name = "device spoof",     flag = "DeviceSpoofEnable",  default = false, callback = function(v) pcall(function() DeviceSpoof.enabled = v end) end })
        youSection:dropdown({ name = "device type",      flag = "DeviceSpoofType",    items = {"PC","Console","Mobile"}, default = "PC", callback = function(v) pcall(function() DeviceSpoof.type = v end) end })

        local col2 = MiscExtra:column({})
        local othersSection = col2:section({ name = "Spoof Others", size = 0.5, icon = "rbxassetid://6031094678" })
        othersSection:toggle({   name = "enabled",       flag = "SpoofOthersEnabled", default = false, callback = function(v) S.others = S.others or {}; S.others.enabled = v end })
        othersSection:dropdown({ name = "target",        flag = "SpoofOthersTarget",  items = {}, default = {}, multi = true, callback = function(v) S.others = S.others or {}; S.others.targets = v end })
        othersSection:textbox({  name = "username",      flag = "SpoofOtherUsername", default = "", placeholder = "username...",    callback = function(v) S.others = S.others or {}; S.others.username = v end })
        othersSection:textbox({  name = "display name",  flag = "SpoofOtherDisplay",  default = "", placeholder = "display name...",callback = function(v) S.others = S.others or {}; S.others.display  = v end })
        othersSection:textbox({  name = "level",         flag = "SpoofOtherLevel",    default = "", placeholder = "level...",       callback = function(v) S.others = S.others or {}; S.others.level    = v end })
        othersSection:textbox({  name = "win streak",    flag = "SpoofOtherStreak",   default = "", placeholder = "streak...",      callback = function(v) S.others = S.others or {}; S.others.streak   = v end })
    end

    -- ============================================================
    -- SETTINGS tab
    -- ============================================================
    do
        local col = SettingsMain:column({})
        local menuSection = col:section({ name = "Menu", size = 0.5, icon = "rbxassetid://6031094678" })

        menuSection:button({ name = "unload", callback = function()
            Z.RAGE.enabled = false
            Z.ZAA.enabled  = false
            getgenv().ZynxZAAOn        = false
            getgenv().ZynxUnlockAllOn  = false
            Z.fullDesyncReset2()
            Z.Genv.__ZynxLiteExecuted  = nil
            pcall(function() Z.RunService:UnbindFromRenderStep("ZynxLiteRBVis") end)
            pcall(function() Z.RunService:UnbindFromRenderStep("ZynxLiteDesyncVis") end)
            pcall(function() Z.RunService:UnbindFromRenderStep("ZynxOrbitAim") end)
            pcall(function() if _G.ZynxExploits then _G.ZynxExploits.SetFlashbang(false) end end)
            pcall(function() if _G.ZynxExploits then _G.ZynxExploits.SetVignette(false) end end)
            pcall(function() if _G.ZynxTripmine then _G.ZynxTripmine.Unbind() end end)
            getgenv().ZynxTripmineOn   = false
            pcall(function() if Z.ZynxInfJumpRestore then Z.ZynxInfJumpRestore() end end)
            if Z.menuBlurRef then Z.menuBlurRef:Destroy() end
            for _, fn in ipairs(Z.UnloadHooks or {}) do pcall(fn) end
            lib:unload_menu()
        end })

        menuSection:keybind({ name = "menu keybind", flag = "MenuKeybind", key = nil, mode = "Toggle", callback = function(v)
            W.toggle_menu(v)
        end })

        menuSection:toggle({ name = "show keybind list", flag = "ShowKeybindList", default = false, callback = function(v)
            pcall(function()
                local gui = game:GetService("CoreGui"):FindFirstChild("ZynxKeybindList")
                if gui then gui.Enabled = v end
            end)
        end })

        menuSection:colorpicker({ name = "accent color", flag = "MenuAccent",
            color = Color3.fromRGB(155, 150, 219),
            callback = function(c, _) lib:update_theme("accent", c) end
        })

        -- Config section
        local col2 = SettingsMain:column({})
        local cfgSection = col2:section({ name = "Configuration", size = 1, icon = "rbxassetid://6031094678" })

        cfgSection:textbox({ name = "config name", flag = "config_name_text", default = "", placeholder = "config name..." })

        local function getConfigName()
            local sel  = lib.flags["config_name_list"]
            local typed= lib.flags["config_name_text"]
            local name = (sel and sel ~= "" and sel) or (typed and typed ~= "" and typed)
            if not name or name:gsub(" ","") == "" then
                notify("enter or select a config name", 2)
                return nil
            end
            return name
        end

        local cfgListElement = cfgSection:list({ options = {}, flag = "config_name_list", callback = function() end })
        config_holder = cfgListElement
        lib:update_config_list()

        cfgSection:button({ name = "save config", callback = function()
            local name = lib.flags["config_name_text"]
            if not name or name:gsub(" ","") == "" then notify("invalid name", 2); return end
            local ok, err = pcall(function() writefile(lib.directory.."/configs/"..name..".cfg", lib:get_config()) end)
            if ok then notify("saved: "..name); lib:update_config_list() else notify("failed: "..tostring(err)) end
        end })

        cfgSection:button({ name = "load config", callback = function()
            local name = getConfigName(); if not name then return end
            local ok, err = pcall(function() lib:load_config(readfile(lib.directory.."/configs/"..name..".cfg")) end)
            if ok then notify("loaded: "..name) else notify("failed: "..tostring(err)) end
        end })

        cfgSection:button({ name = "delete config", callback = function()
            local name = getConfigName(); if not name then return end
            local ok, err = pcall(function() delfile(lib.directory.."/configs/"..name..".cfg") end)
            if ok then notify("deleted: "..name); lib:update_config_list() else notify("failed: "..tostring(err)) end
        end })

        cfgSection:button({ name = "restore defaults", callback = function()
            if not Z.DefaultReset or not Z.DefaultReset.apply then notify("defaults not captured yet", 2); return end
            Z.DefaultReset.apply()
            notify("restored default settings", 3)
        end })
    end

    -- ── Keybind list HUD (manual since we dropped Linoria's KeybindFrame) ─
    do
        local gui = Instance.new("ScreenGui")
        gui.Name           = "ZynxKeybindList"
        gui.ResetOnSpawn   = false
        gui.DisplayOrder   = 999998
        gui.IgnoreGuiInset = true
        gui.Enabled        = false
        pcall(function() gui.Parent = gethui() end)
        if not gui.Parent then pcall(function() gui.Parent = Z.CoreGui end) end

        local frame = Instance.new("Frame")
        frame.AnchorPoint      = Vector2.new(0, 0.5)
        frame.Position         = UDim2.new(0, 12, 0.5, 0)
        frame.BackgroundColor3 = Color3.fromHex("1a1b26")
        frame.BorderSizePixel  = 0
        frame.AutomaticSize    = Enum.AutomaticSize.Y
        frame.Size             = UDim2.fromOffset(190, 0)
        frame.Parent           = gui
        local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0,6); corner.Parent = frame
        local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromHex("1f2335"); stroke.Parent = frame
        local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0,4); pad.PaddingBottom = UDim.new(0,8); pad.PaddingLeft = UDim.new(0,10); pad.PaddingRight = UDim.new(0,10); pad.Parent = frame
        local layout = Instance.new("UIListLayout"); layout.Padding = UDim.new(0,4); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Parent = frame

        local KbDefs = {
            { label = "aimbot",     flag = "AimbotEnabled",    kbflag = "AimbotKeybind" },
            { label = "silent aim", flag = "SilentAimEnabled", kbflag = "SilentAimKeybind" },
            { label = "triggerbot", flag = "TriggerbotEnabled",kbflag = "TriggerbotKeybind" },
            { label = "fly",        flag = "FlyEnabled",       kbflag = "FlyKeybind" },
            { label = "noclip",     flag = "NoclipEnabled",    kbflag = "NoclipKeybind" },
        }

        local rows = {}
        for i, def in ipairs(KbDefs) do
            local row = Instance.new("Frame"); row.BackgroundTransparency=1; row.Size=UDim2.new(1,0,0,16); row.LayoutOrder=i; row.Visible=false; row.Parent=frame
            local nl = Instance.new("TextLabel"); nl.BackgroundTransparency=1; nl.Size=UDim2.new(0.5,0,1,0); nl.Font=Enum.Font.GothamMedium; nl.TextSize=12; nl.TextColor3=Color3.fromHex("a9b1d6"); nl.Text=def.label; nl.TextXAlignment=Enum.TextXAlignment.Left; nl.TextTruncate=Enum.TextTruncate.AtEnd; nl.Parent=row
            local kl = Instance.new("TextLabel"); kl.BackgroundTransparency=1; kl.AnchorPoint=Vector2.new(1,0); kl.Position=UDim2.new(1,0,0,0); kl.Size=UDim2.new(0.5,0,1,0); kl.Font=Enum.Font.GothamBold; kl.TextSize=12; kl.TextColor3=Color3.fromHex("7aa2f7"); kl.TextXAlignment=Enum.TextXAlignment.Right; kl.TextTruncate=Enum.TextTruncate.AtEnd; kl.Parent=row
            rows[i] = { def=def, row=row, nl=nl, kl=kl }
        end

        Z.RunService.Heartbeat:Connect(function()
            if not lib.flags["ShowKeybindList"] then
                gui.Enabled = false; return
            end
            gui.Enabled = true
            local any = false
            for _, r in ipairs(rows) do
                local enabled = lib.flags[r.def.flag] == true
                local kb      = lib.flags[r.def.kbflag]
                local hasKey  = type(kb) == "table" and kb.key and tostring(kb.key) ~= "Enums"
                local show    = enabled and hasKey
                r.row.Visible = show
                if show then
                    any = true
                    local keyStr = tostring(kb.key):gsub("Enum.KeyCode.",""):gsub("Enum.UserInputType.","")
                    local mode   = string.lower(tostring(kb.mode or "toggle"))
                    r.kl.Text = keyStr.." ("..mode..")"
                    local active = type(kb) == "table" and kb.active == true
                    local trans  = active and 0 or 0.55
                    r.nl.TextTransparency = trans
                    r.kl.TextTransparency = trans
                end
            end
            frame.Visible = any
        end)

        Z.OnUnload(function() pcall(function() gui:Destroy() end) end)
    end

    -- ── Default snapshot for restore ──────────────────────────
    do
        local function copyVal(v)
            if type(v) == "table" then
                local c = {}
                for k, val in pairs(v) do c[k] = type(val)=="table" and copyVal(val) or val end
                return c
            end
            return v
        end

        local snap = {}
        for k, v in pairs(lib.flags) do snap[k] = copyVal(v) end

        Z.DefaultReset = Z.DefaultReset or {}
        Z.DefaultReset.apply = function()
            for k, v in pairs(snap) do
                local setter = lib.config_flags[k]
                if setter then pcall(setter, type(v)=="table" and copyVal(v) or v) end
            end
        end
    end

    -- ── Global unload function ────────────────────────────────
    getgenv().__ZynxLiteUnload = function()
        Z.RAGE.enabled = false
        Z.ZAA.enabled  = false
        getgenv().ZynxZAAOn        = false
        getgenv().ZynxUnlockAllOn  = false
        Z.fullDesyncReset2()
        Z.Genv.__ZynxLiteExecuted  = nil
        pcall(function() Z.RunService:UnbindFromRenderStep("ZynxLiteRBVis") end)
        pcall(function() Z.RunService:UnbindFromRenderStep("ZynxLiteDesyncVis") end)
        pcall(function() Z.RunService:UnbindFromRenderStep("ZynxOrbitAim") end)
        pcall(function() if _G.ZynxExploits then _G.ZynxExploits.SetFlashbang(false) end end)
        pcall(function() if _G.ZynxExploits then _G.ZynxExploits.SetVignette(false) end end)
        pcall(function() if _G.ZynxTripmine then _G.ZynxTripmine.Unbind() end end)
        getgenv().ZynxTripmineOn   = false
        pcall(function() if Z.ZynxInfJumpRestore then Z.ZynxInfJumpRestore() end end)
    end

    -- Show menu after 1s
    task.spawn(function()
        task.wait(1)
        W.toggle_menu(true)
    end)
end
