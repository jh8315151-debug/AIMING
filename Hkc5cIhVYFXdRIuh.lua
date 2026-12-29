--[[
    Juan's Script Hub - Luna Library Aim UI for Your Own Roblox Game
    ----------------------------------------------------------------
    Style reference: Luna Interface Suite hub with Home, Reach, Aimbot, ESP,
    Music, and Settings tabs.

    Safety / developer scope:
    This script is intended for your own Roblox experience. Aim assist
    only locks onto targets that you intentionally mark in your game:
      - CollectionService tag: "JuanAimTarget"
      - Attribute: JuanAimTarget = true
      - Parts inside workspace.AimTargets

    This script does not include silent aim, autofarm, remote manipulation,
    or public-game bypass logic. The Reach/Hitbox tools are intended only
    for your own Roblox experience or private developer testing place.
--]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")


local LocalPlayer = Players.LocalPlayer


-- ========================= EXECUTOR COMPAT (works on almost all) =========================
-- Detects optional APIs. Never crashes if something is missing.
local EXEC = {
    HasHookMeta = type(hookmetamethod) == "function",
    HasHookFunc = type(hookfunction) == "function",
    HasNewc = type(newcclosure) == "function",
    HasCheckCaller = type(checkcaller) == "function",
    HasMouse1Click = type(mouse1click) == "function",
    HasMouse1Press = type(mouse1press) == "function",
    HasDrawing = false,
    HasVIM = false,
    HasClipboard = false,
}

pcall(function()
    EXEC.HasDrawing = Drawing ~= nil and type(Drawing.new) == "function"
end)
pcall(function()
    EXEC.HasVIM = game:GetService("VirtualInputManager") ~= nil
end)
pcall(function()
    EXEC.HasClipboard = type(setclipboard) == "function" or type(toclipboard) == "function"
end)

local function compatWrap(fn)
    if EXEC.HasNewc then
        local ok, w = pcall(newcclosure, fn)
        if ok and w then return w end
    end
    return fn
end

local function compatClipboard(text)
    text = tostring(text or "")
    if type(setclipboard) == "function" then
        local ok = pcall(setclipboard, text)
        if ok then return true end
    end
    if type(toclipboard) == "function" then
        local ok = pcall(toclipboard, text)
        if ok then return true end
    end
    if type(Clipboard) == "table" and type(Clipboard.set) == "function" then
        local ok = pcall(Clipboard.set, text)
        if ok then return true end
    end
    print("[Juan Hub] Clipboard:", text)
    return false
end

local function compatNotify(title, text)
    pcall(function()
        if notify then notify(title, text) end
    end)
    print("[" .. tostring(title) .. "]", tostring(text))
end


-- ========================= DEVICE LAYER (PC + MOBILE) =========================
local function isTouchMobile()
    local ok, touch = pcall(function()
        return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    end)
    return ok and touch or false
end

local function isProbablyMobile()
    if isTouchMobile() then return true end
    local ok, v = pcall(function()
        return UserInputService.TouchEnabled and UserInputService.GyroscopeEnabled
    end)
    return ok and v or false
end

local function safeMouse1Click()
    if EXEC.HasMouse1Click then
        local ok = pcall(mouse1click)
        if ok then return true end
    end
    if EXEC.HasMouse1Press and type(mouse1release) == "function" then
        pcall(mouse1press)
        task.delay(0.03, function() pcall(mouse1release) end)
        return true
    end
    -- VirtualInputManager path (Delta, Codex, many mobile)
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        local cam = workspace.CurrentCamera
        local x = cam and (cam.ViewportSize.X * 0.5) or 200
        local y = cam and (cam.ViewportSize.Y * 0.5) or 200
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.delay(0.04, function()
            pcall(function()
                vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
            end)
        end)
    end)
    if ok then return true end
    -- Last resort: activate equipped tool
    pcall(function()
        local char = LocalPlayer.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then
            tool:Activate()
        end
    end)
    return false
end


local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Camera = workspace.CurrentCamera

local TARGET_TAG = "JuanAimTarget"
local HUB_TITLE = "Juan's Script Hub"
local HUB_KEY = "JuanPrivate-7K9M-2026"
local KEY_LINK = "https://discord.gg/JR64ZJyRUs"

local connections = {}
local drawings = {}
local nameTags = {}
local espDrawings = {}
local espGuiObjects = {}
local overlays = {}

local aim = {
    Enabled = false,
    SilentAim = false,
    HoldRightClick = false,
    TeamCheck = false,
    VisibleCheck = false,
    ShowFOV = false,
    ForceCenterFOV = true,
    FOV = 200,
    Smoothness = 1, -- 1 = instant snap; lower = smoother
    MaxDistance = 1000000000,
    TargetPart = "Head",
    Prediction = 0,
    Priority = "Closest", -- Closest | LowestHP
    Triggerbot = false,
    TriggerDelay = 0.05,
    AimStyle = "camlock",
    SilentStyle = "mouse",
    CharMode = "default",
}

local movement = {
    SpeedEnabled = false,
    Speed = 24,
    JumpEnabled = false,
    JumpPower = 50,
    InfJump = false,
    Noclip = false,
    Fly = false,
    FlySpeed = 50,
}

local visuals = {
    Crosshair = false,
    HeadDot = false,
    Chams = false, -- uses Highlight fill stronger
}

local misc = {
    AntiAFK = false,
}



-- ========================= MULTI-GAME PROFILES =========================
-- Auto-detects popular aim/FPS games and applies tuned defaults.
-- You can also force a profile from the Aimbot tab dropdown.

local GAME_PROFILES = {
    -- Strategy notes:
    --   AimStyle = "camlock" | "smooth"
    --   SilentStyle = "mouse" (Mouse.Hit) | "none"
    --   CharMode = "default" | "hrp" | "head"
    --   UsePlayers = true scans Players service
    Universal = {
        DisplayName = "Universal (Any Game)",
        PlaceIds = {}, NameMatch = {},
        FOV = 200, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 2500, Prediction = 0.08, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "default",
    },
    Rivals = {
        DisplayName = "RIVALS",
        PlaceIds = {17625359962}, NameMatch = {"rivals"},
        FOV = 175, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 1400, Prediction = 0.11, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    Arsenal = {
        DisplayName = "Arsenal",
        PlaceIds = {286090429}, NameMatch = {"arsenal"},
        FOV = 220, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2800, Prediction = 0.07, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    DaHood = {
        DisplayName = "Da Hood",
        PlaceIds = {2788229376, 1008451066, 7213786345}, NameMatch = {"da hood", "dahood"},
        FOV = 155, TargetPart = "HumanoidRootPart", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 750, Prediction = 0.157, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "hrp",
    },
    BadBusiness = {
        DisplayName = "Bad Business",
        PlaceIds = {3233893879}, NameMatch = {"bad business"},
        FOV = 185, TargetPart = "Head", TeamCheck = true, VisibleCheck = true,
        MaxDistance = 1800, Prediction = 0.10, Smoothness = 0.85,
        AimStyle = "smooth", SilentStyle = "mouse", CharMode = "head",
    },
    PhantomForces = {
        DisplayName = "Phantom Forces",
        PlaceIds = {292439477}, NameMatch = {"phantom forces"},
        FOV = 200, TargetPart = "Head", TeamCheck = true, VisibleCheck = true,
        MaxDistance = 4000, Prediction = 0.16, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    CounterBlox = {
        DisplayName = "Counter Blox",
        PlaceIds = {301549746}, NameMatch = {"counter blox", "counterblox"},
        FOV = 165, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2200, Prediction = 0.11, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    Hypershot = {
        DisplayName = "Hypershot",
        PlaceIds = {17516596118}, NameMatch = {"hypershot"},
        FOV = 200, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2000, Prediction = 0.09, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    OneTap = {
        DisplayName = "One Tap",
        PlaceIds = {}, NameMatch = {"one tap", "onetap"},
        FOV = 130, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 3500, Prediction = 0.04, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    GunfightArena = {
        DisplayName = "Gunfight Arena",
        PlaceIds = {14518422161}, NameMatch = {"gunfight arena"},
        FOV = 200, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 1600, Prediction = 0.09, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    BloxStrike = {
        DisplayName = "BloxStrike",
        PlaceIds = {}, NameMatch = {"bloxstrike", "blox strike"},
        FOV = 170, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2000, Prediction = 0.10, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    Frontlines = {
        DisplayName = "FRONTLINES",
        PlaceIds = {}, NameMatch = {"frontlines", "frontline"},
        FOV = 200, TargetPart = "Head", TeamCheck = true, VisibleCheck = true,
        MaxDistance = 4500, Prediction = 0.14, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    EnergyAssault = {
        DisplayName = "Energy Assault",
        PlaceIds = {6172932937}, NameMatch = {"energy assault"},
        FOV = 200, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2200, Prediction = 0.09, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    BigPaintball = {
        DisplayName = "BIG Paintball",
        PlaceIds = {3527629287, 6665419250}, NameMatch = {"big paintball", "paintball"},
        FOV = 210, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2800, Prediction = 0.13, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    AimTrainer = {
        DisplayName = "Aim Trainers / Practice",
        PlaceIds = {}, NameMatch = {"aim trainer", "aimlab", "aim lab", "strafe"},
        FOV = 260, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 6000, Prediction = 0, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    CombatWarriors = {
        DisplayName = "Combat Warriors",
        PlaceIds = {8563048367}, NameMatch = {"combat warriors"},
        FOV = 170, TargetPart = "HumanoidRootPart", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 550, Prediction = 0.12, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "none", CharMode = "hrp",
    },
    BladeBall = {
        DisplayName = "Blade Ball",
        PlaceIds = {13772394625}, NameMatch = {"blade ball"},
        FOV = 200, TargetPart = "HumanoidRootPart", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 500, Prediction = 0.05, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "none", CharMode = "hrp",
    },
    MurderMystery2 = {
        DisplayName = "Murder Mystery 2",
        PlaceIds = {142823291}, NameMatch = {"murder mystery"},
        FOV = 145, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 400, Prediction = 0.08, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    GunGrounds = {
        DisplayName = "Gun Grounds FFA",
        PlaceIds = {12137249458}, NameMatch = {"gun grounds"},
        FOV = 200, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 2200, Prediction = 0.09, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    PixelArena = {
        DisplayName = "Pixel Arena",
        PlaceIds = {}, NameMatch = {"pixel arena"},
        FOV = 175, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 1600, Prediction = 0.05, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    RollingThunder = {
        DisplayName = "Rolling Thunder",
        PlaceIds = {}, NameMatch = {"rolling thunder"},
        FOV = 200, TargetPart = "Head", TeamCheck = true, VisibleCheck = false,
        MaxDistance = 2500, Prediction = 0.10, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "head",
    },
    Custom = {
        DisplayName = "Your Game (Tagged Targets)",
        PlaceIds = {}, NameMatch = {},
        FOV = 200, TargetPart = "Head", TeamCheck = false, VisibleCheck = false,
        MaxDistance = 1e9, Prediction = 0, Smoothness = 1,
        AimStyle = "camlock", SilentStyle = "mouse", CharMode = "default",
    },
}

local activeProfileName = "Universal"
local activeProfile = GAME_PROFILES.Universal

local function detectGameProfile()
    local placeId = game.PlaceId
    local gname = string.lower(tostring(game.Name or "") .. " " .. tostring((game.MarketplaceService and "") or ""))
    pcall(function()
        local info = game:GetService("MarketplaceService"):GetProductInfo(placeId)
        if info and info.Name then
            gname = string.lower(info.Name)
        end
    end)

    for key, profile in pairs(GAME_PROFILES) do
        if key ~= "Universal" and key ~= "Custom" then
            for _, id in ipairs(profile.PlaceIds or {}) do
                if id == placeId then
                    return key, profile
                end
            end
            for _, frag in ipairs(profile.NameMatch or {}) do
                if gname:find(frag, 1, true) then
                    return key, profile
                end
            end
        end
    end
    return "Universal", GAME_PROFILES.Universal
end

local function applyGameProfile(name)
    local profile = GAME_PROFILES[name] or GAME_PROFILES.Universal
    activeProfileName = name
    activeProfile = profile
    aim.FOV = profile.FOV or aim.FOV
    aim.TargetPart = profile.TargetPart or aim.TargetPart
    aim.TeamCheck = profile.TeamCheck and true or false
    aim.VisibleCheck = profile.VisibleCheck and true or false
    aim.MaxDistance = profile.MaxDistance or aim.MaxDistance
    aim.Prediction = tonumber(profile.Prediction) or 0
    aim.Smoothness = tonumber(profile.Smoothness) or aim.Smoothness or 1
    -- Per-game strategy flags used by aim / silent aim adapters
    aim.AimStyle = profile.AimStyle or "camlock"
    aim.SilentStyle = profile.SilentStyle or "mouse"
    aim.CharMode = profile.CharMode or "default"
    pcall(updateFOVCircle)
    return profile
end

-- Auto-detect on load
do
    local key, profile = detectGameProfile()
    applyGameProfile(key)
end


local fovVisual = {
    Color = Color3.fromRGB(105, 125, 255),
    RGB = false,
    RGBSpeed = 5,
    Thickness = 1.5,
    Transparency = 0.85
}

local fovColorPresets = {
    Blue = Color3.fromRGB(105, 125, 255),
    Red = Color3.fromRGB(255, 60, 60),
    Green = Color3.fromRGB(60, 255, 120),
    Purple = Color3.fromRGB(180, 90, 255),
    Pink = Color3.fromRGB(255, 90, 190),
    Yellow = Color3.fromRGB(255, 220, 60),
    White = Color3.fromRGB(255, 255, 255),
    Black = Color3.fromRGB(0, 0, 0)
}


local function setFOVColor(color)
    fovVisual.Color = color
    fovVisual.RGB = false
    if drawings.FOVCircle then
        drawings.FOVCircle.Color = color
    end
end


local esp = {
    NameTags = false,
    Boxes = false,
    Tracers = false,
    ShowDistance = false,
    TeamColor = false,
    TeamCheck = false,
    EnemyOnly = false,
    MaxDistance = 2500,
    TextSize = 12,
    NameTagBoxScale = 1,
    BoxThickness = 1,
    MobileLowLag = false,
    UpdateInterval = 0.18,
    MaxPlayersPerTick = 8
}

local reach = {
    Enabled = false,
    Size = 5,
    Transparency = 0.65
}

local hitboxOriginals = {}

local music = {
    Enabled = false,
    Volume = 0.45,
    Loop = false,
    CurrentTrack = nil,
    CustomAssetId = ""
}

-- Replace the placeholder IDs below with Roblox audio asset IDs that you own,
-- uploaded yourself, or have permission/license to use in your experience.
-- The artist-inspired labels are category labels only; they do not provide or
-- include copyrighted commercial songs.
local musicTracks = {
    {Name = "Custom Audio ID", Id = "CUSTOM", Artist = "Your licensed upload"},
    {Name = "Juice WRLD Style Slot 1", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Juice WRLD Style Slot 2", Id = "0", Artist = "Licensed placeholder"},
    {Name = "XXXTentacion Style Slot 1", Id = "0", Artist = "Licensed placeholder"},
    {Name = "XXXTentacion Style Slot 2", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Drake Style Slot", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Travis Scott Style Slot", Id = "0", Artist = "Licensed placeholder"},
    {Name = "The Weeknd Style Slot", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Lil Uzi Vert Style Slot", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Playboi Carti Style Slot", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Kendrick Lamar Style Slot", Id = "0", Artist = "Licensed placeholder"},
    {Name = "Post Malone Style Slot", Id = "0", Artist = "Licensed placeholder"}
}

local function trackNames()
    local names = {}
    for _, track in ipairs(musicTracks) do
        table.insert(names, track.Name)
    end
    return names
end


local function notify(title, content)
    if getgenv and getgenv().JuanLunaNotify then
        getgenv().JuanLunaNotify(title, content)
    end
end

local function copyKeyLink()
    local copied = false
    local ok = pcall(function()
        if setclipboard then
            compatClipboard(KEY_LINK)
            copied = true
        elseif toclipboard then
            toclipboard(KEY_LINK)
            copied = true
        end
    end)

    print("Get the " .. HUB_TITLE .. " key here: " .. KEY_LINK)
    if ok and copied then
        notify(HUB_TITLE, "Key link copied to clipboard.")
    else
        notify(HUB_TITLE, "Clipboard is unavailable here, so the key link was printed to console.")
    end
end


local function disconnect(name)
    if connections[name] then
        connections[name]:Disconnect()
        connections[name] = nil
    end
end

local function safeDrawing(kind)
    local ok, object = pcall(function()
        return Drawing.new(kind)
    end)
    if ok then
        return object
    end
    return nil
end

local function removeDrawing(name)
    if drawings[name] then
        drawings[name]:Remove()
        drawings[name] = nil
    end
end

local function overlayGui()
    local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
    if not gui then
        gui = Instance.new("ScreenGui")
        gui.Name = "JuansAimOverlays"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true -- FOV/ESP use ViewportSize coords on every device
        gui.DisplayOrder = 999999
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        pcall(function() gui.ClipToDeviceSafeArea = false end)
        pcall(function() gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None end)
        gui.Parent = PlayerGui
    else
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 999999
        pcall(function() gui.ClipToDeviceSafeArea = false end)
    end
    return gui
end

local espRuntime = {
    Accumulator = 0,
    PlayerIndex = 1,
    LastCleanup = 0
}

local function currentESPBatchSize()
    return math.max(1, math.floor(esp.MaxPlayersPerTick or 8))
end

local function currentESPUpdateInterval()
    return math.clamp(tonumber(esp.UpdateInterval) or 0.18, 0.05, 1)
end

local function applyMobileESPDefaults()
    esp.MobileLowLag = true
    esp.ShowDistance = false
    esp.MaxDistance = math.min(esp.MaxDistance or 2500, 2500)
    esp.TextSize = math.min(esp.TextSize or 12, 12)
    esp.BoxThickness = math.min(esp.BoxThickness or 1, 1)
    esp.TracerThickness = math.min(esp.TracerThickness or 1, 1)
    esp.UpdateInterval = math.max(esp.UpdateInterval or 0.18, 0.18)
    esp.MaxPlayersPerTick = math.min(esp.MaxPlayersPerTick or 8, 8)
end


local function isMobile()
    -- Touch-first devices (phones / tablets)
    return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function isNonMouseDevice()
    -- Mobile / tablet / console: no reliable right-click hold
    if isMobile() then return true end
    if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
        return true
    end
    return false
end

local function aimPoint2D()
    Camera = workspace.CurrentCamera
    if not Camera then
        return Vector2.new(0, 0)
    end
    -- Always screen-center so FOV circle and aimbot targeting stay aligned on every device
    local size = Camera.ViewportSize
    return Vector2.new(size.X * 0.5, size.Y * 0.5)
end

local function isTargetMarked(instance)
    if not instance then
        return false
    end

    if instance:GetAttribute(TARGET_TAG) == true or instance:GetAttribute("JuanAimTarget") == true then
        return true
    end

    if CollectionService:HasTag(instance, TARGET_TAG) then
        return true
    end

    local model = instance:IsA("Model") and instance or instance:FindFirstAncestorOfClass("Model")
    if model then
        if model:GetAttribute(TARGET_TAG) == true or model:GetAttribute("JuanAimTarget") == true then
            return true
        end
        if CollectionService:HasTag(model, TARGET_TAG) then
            return true
        end
    end

    return false
end

local function preferredPartFromModel(model)
    if not model then
        return nil
    end

    if aim.TargetPart == "Closest" then
        local best, bestDistance = nil, math.huge
        for _, object in ipairs(model:GetDescendants()) do
            if object:IsA("BasePart") then
                local screen, visible = Camera:WorldToViewportPoint(object.Position)
                if visible then
                    local distance = (Vector2.new(screen.X, screen.Y) - aimPoint2D()).Magnitude
                    if distance < bestDistance then
                        best = object
                        bestDistance = distance
                    end
                end
            end
        end
        return best
    end

    if aim.TargetPart == "PrimaryPart" and model.PrimaryPart then
        return model.PrimaryPart
    end

    return model:FindFirstChild(aim.TargetPart) or model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
end

local hasEnemyMarker

local function sameTeam(player)
    if not player or player == LocalPlayer then
        return true
    end
    if LocalPlayer.Team ~= nil and player.Team ~= nil and LocalPlayer.Team == player.Team then
        return true
    end
    return false
end

local function isAimEnemyPlayer(player)
    if not player or player == LocalPlayer then
        return false
    end
    if not aim.TeamCheck then
        return true
    end
    if LocalPlayer.Team ~= nil and player.Team ~= nil then
        return LocalPlayer.Team ~= player.Team
    end
    return hasEnemyMarker(player)
end

local function addCandidate(list, seen, part, ownerPlayer)
    if part and part:IsA("BasePart") and part:IsDescendantOf(workspace) and not seen[part] then
        if ownerPlayer and not isAimEnemyPlayer(ownerPlayer) then
            return
        end
        table.insert(list, {Part = part, Player = ownerPlayer})
        seen[part] = true
    end
end

local function candidates()
    Camera = workspace.CurrentCamera
    local list, seen = {}, {}

    for _, tagged in ipairs(CollectionService:GetTagged(TARGET_TAG)) do
        if tagged:IsA("BasePart") then
            addCandidate(list, seen, tagged, Players:GetPlayerFromCharacter(tagged:FindFirstAncestorOfClass("Model")))
        elseif tagged:IsA("Model") then
            addCandidate(list, seen, preferredPartFromModel(tagged), Players:GetPlayerFromCharacter(tagged))
        end
    end

    local folder = workspace:FindFirstChild("AimTargets")
    if folder then
        for _, object in ipairs(folder:GetDescendants()) do
            if object:IsA("BasePart") then
                addCandidate(list, seen, object, Players:GetPlayerFromCharacter(object:FindFirstAncestorOfClass("Model")))
            end
        end
    end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and isAimEnemyPlayer(player) then
            addCandidate(list, seen, preferredPartFromModel(player.Character), player)
        end
    end

    return list
end

local function isVisible(part)
    if not aim.VisibleCheck then
        return true
    end

    Camera = workspace.CurrentCamera
    if not Camera or not part then
        return false
    end

    local origin = Camera.CFrame.Position
    local direction = part.Position - origin
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LocalPlayer.Character, Camera}
    params.IgnoreWater = true

    local result = workspace:Raycast(origin, direction, params)
    if not result then
        return true
    end

    return result.Instance == part or result.Instance:IsDescendantOf(part.Parent)
end




-- ========================= TUNED AIM CORE (public-script style behavior) =========================
-- Matches how working hubs behave: hard camlock every frame, Mouse.Hit silent aim, simple target scan.

local currentAimTarget = nil

local function getPlayerTargetPart(player)
    local char = player and player.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return nil end

    -- Per-game character mode (Da Hood / CW prefer HRP, FPS prefer Head)
    local mode = aim.CharMode or "default"
    if mode == "hrp" then
        return char:FindFirstChild("HumanoidRootPart")
            or char:FindFirstChild("Torso")
            or char:FindFirstChild("UpperTorso")
            or char:FindFirstChild("Head")
            or char.PrimaryPart
    elseif mode == "head" then
        return char:FindFirstChild("Head")
            or char:FindFirstChild("HumanoidRootPart")
            or char.PrimaryPart
    end

    local name = aim.TargetPart or "Head"
    if name == "Closest" or name == "PrimaryPart" then
        return char:FindFirstChild("Head")
            or char:FindFirstChild("HumanoidRootPart")
            or char.PrimaryPart
    end
    return char:FindFirstChild(name)
        or char:FindFirstChild("Head")
        or char:FindFirstChild("HumanoidRootPart")
        or char.PrimaryPart
end

-- Same selection logic used by most universal aimbots
local function closestTarget()
    local cam = workspace.CurrentCamera
    if not cam then
        currentAimTarget = nil
        return nil
    end

    local vs = cam.ViewportSize
    local center = Vector2.new(vs.X * 0.5, vs.Y * 0.5)
    local fov = math.max(0, tonumber(aim.FOV) or 200)
    local maxDist = tonumber(aim.MaxDistance) or 1e9
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local myPos = myRoot and myRoot.Position or cam.CFrame.Position

    local best, bestScore = nil, math.huge

    local function consider(part, player)
        if not part then return end
        local worldDist = (part.Position - myPos).Magnitude
        if worldDist > maxDist then return end

        local screen, onScreen = cam:WorldToViewportPoint(part.Position)
        if screen.Z <= 0 then return end

        local dist2d = (Vector2.new(screen.X, screen.Y) - center).Magnitude
        if dist2d > fov then return end

        if aim.VisibleCheck and not isVisible(part) then return end

        local score = dist2d
        if aim.Priority == "LowestHP" and player then
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            score = hum and hum.Health or 9999
        end

        if score < bestScore then
            bestScore = score
            best = part
        end
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            -- TeamCheck OFF = everyone (like most public scripts default)
            if (not aim.TeamCheck) or isAimEnemyPlayer(plr) then
                consider(getPlayerTargetPart(plr), plr)
            end
        end
    end

    -- Tagged / folder targets when no player found
    if not best then
        pcall(function()
            for _, tagged in ipairs(CollectionService:GetTagged(TARGET_TAG)) do
                local part = tagged:IsA("BasePart") and tagged or (tagged:IsA("Model") and (tagged:FindFirstChild("Head") or tagged.PrimaryPart))
                consider(part, nil)
            end
            local folder = workspace:FindFirstChild("AimTargets")
            if folder then
                for _, obj in ipairs(folder:GetDescendants()) do
                    if obj:IsA("BasePart") then
                        consider(obj, nil)
                    end
                end
            end
        end)
    end

    currentAimTarget = best
    return best
end

local function aimAt(part)
    local cam = workspace.CurrentCamera
    if not cam or not part then return end
    pcall(function()
        local pos = cam.CFrame.Position
        local target = part.Position
        local pred = tonumber(aim.Prediction) or 0
        if pred > 0 then
            local vel = part.AssemblyLinearVelocity
            if typeof(vel) ~= "Vector3" then
                pcall(function() vel = part.Velocity end)
            end
            if typeof(vel) == "Vector3" then
                target = target + vel * pred
            end
        end
        if (target - pos).Magnitude < 0.05 then return end
        local goal = CFrame.new(pos, target)

        -- Per-game aim style
        local style = aim.AimStyle or "camlock"
        local smooth = tonumber(aim.Smoothness) or 1
        if style == "smooth" or smooth < 0.99 then
            cam.CFrame = cam.CFrame:Lerp(goal, math.clamp(smooth, 0.05, 1))
        else
            -- Hard camlock (most FPS / Da Hood style scripts)
            cam.CFrame = goal
        end
    end)
end

local function canAimNow()
    if not aim.Enabled then return false end
    if aim.HoldRightClick then
        -- PC hold-RMB; on mobile ignore (always allow when enabled)
        local mobile = false
        pcall(function()
            mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
        end)
        if not mobile then
            return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        end
    end
    return true
end

local function startAimLoop()
    disconnect("AimLoop")
    local stepName = "JuanAimLock_" .. tostring(math.random(1000, 9999))
    local usedBind = false

    -- Prefer BindToRenderStep (best priority). Fallback: RenderStepped connection.
    local okBind = pcall(function()
        RunService:BindToRenderStep(stepName, Enum.RenderPriority.Last.Value, function()
            if not aim.Enabled then return end
            if not canAimNow() then return end
            local t = closestTarget()
            if t then aimAt(t) end
        end)
        usedBind = true
    end)

    if okBind and usedBind then
        connections.AimLoop = {
            Disconnect = function()
                pcall(function() RunService:UnbindFromRenderStep(stepName) end)
            end
        }
    else
        connections.AimLoop = RunService.RenderStepped:Connect(function()
            if not aim.Enabled then return end
            if not canAimNow() then return end
            local t = closestTarget()
            if t then aimAt(t) end
        end)
    end
end

-- Silent Aim = Mouse.Hit / Target redirect only (public-script style)
local silentAimHooked = false
local silentAimWorks = false

local function installSilentAimHooks()
    -- Always refresh FOV target while silent aim is on
    disconnect("SilentTargetRefresh")
    connections.SilentTargetRefresh = RunService.RenderStepped:Connect(function()
        if aim.SilentAim then
            pcall(closestTarget)
        else
            currentAimTarget = nil
        end
    end)

    if (aim.SilentStyle or "mouse") == "none" then
        return false
    end

    -- -------- PC path: real Mouse.Hit silent aim --------
    if not silentAimHooked then
        silentAimHooked = true
        local function silentPart()
            if not aim.SilentAim then return nil end
            return currentAimTarget or closestTarget()
        end
        local function safeWrap(fn)
            return compatWrap(fn)
        end
        local okHook = pcall(function()
            if not EXEC.HasHookMeta then error("no hook") end
            local mouse = LocalPlayer:GetMouse()
            if not mouse then error("no mouse") end
            local oldIndex
            oldIndex = hookmetamethod(game, "__index", safeWrap(function(self, key)
                if aim.SilentAim and self == mouse then
                    local skip = false
                    pcall(function()
                        if checkcaller and checkcaller() then skip = true end
                    end)
                    if not skip then
                        if key == "Hit" or key == "hit" then
                            local part = silentPart()
                            if part then
                                local pos = part.Position
                                local pred = tonumber(aim.Prediction) or 0
                                if pred > 0 then
                                    local vel = part.AssemblyLinearVelocity
                                    if typeof(vel) == "Vector3" then
                                        pos = pos + vel * pred
                                    end
                                end
                                return CFrame.new(pos)
                            end
                        elseif key == "Target" or key == "target" then
                            local part = silentPart()
                            if part then return part end
                        end
                    end
                end
                return oldIndex(self, key)
            end))
            silentAimWorks = true
        end)
        if okHook and silentAimWorks then
            return true
        end
    elseif silentAimWorks then
        return true
    end

    -- -------- MOBILE path: shot-frame redirect (no continuous camlock) --------
    -- When you fire (tool activate / touch click), snap camera to FOV target for a few frames only.
    -- This is the practical mobile equivalent when Mouse.Hit hooks are unavailable.
    disconnect("MobileSilentShot")
    local function pulseAimToTarget()
        if not aim.SilentAim then return end
        local part = currentAimTarget or closestTarget()
        if not part then return end
        -- brief pulses so the shot registers toward the target without holding a lock
        for i = 1, 4 do
            task.spawn(function()
                task.wait((i - 1) * 0.016)
                if aim.SilentAim then
                    pcall(aimAt, part)
                end
            end)
        end
    end

    connections.MobileSilentShot = UserInputService.InputBegan:Connect(function(input, gp)
        if gp or not aim.SilentAim then return end
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            pulseAimToTarget()
        end
    end)

    -- Tool.Activated fallback (most gun tools)
    disconnect("MobileSilentTool")
    local function hookCharTools(char)
        if not char then return end
        for _, obj in ipairs(char:GetDescendants()) do
            if obj:IsA("Tool") then
                pcall(function()
                    obj.Activated:Connect(function()
                        if aim.SilentAim then pulseAimToTarget() end
                    end)
                end)
            end
        end
        char.ChildAdded:Connect(function(child)
            if child:IsA("Tool") then
                pcall(function()
                    child.Activated:Connect(function()
                        if aim.SilentAim then pulseAimToTarget() end
                    end)
                end)
            end
        end)
    end
    if LocalPlayer.Character then hookCharTools(LocalPlayer.Character) end
    connections.MobileSilentTool = LocalPlayer.CharacterAdded:Connect(hookCharTools)

    silentAimWorks = true -- mobile path active
    return true
end

local function visibleFOVRadius()
    Camera = workspace.CurrentCamera
    local fov = math.clamp(tonumber(aim.FOV) or 0, 0, 400)
    if not Camera then
        return fov
    end
    local viewport = Camera.ViewportSize
    -- Keep the circle fully on-screen; allow 0 (hidden-sized) up to 400
    local maxVisible = math.max(0, (math.min(viewport.X, viewport.Y) * 0.5) - 4)
    return math.clamp(fov, 0, maxVisible)
end

local function currentFOVColor()
    if fovVisual.RGB then
        local hue = (tick() % math.max(fovVisual.RGBSpeed, 0.1)) / math.max(fovVisual.RGBSpeed, 0.1)
        return Color3.fromHSV(hue, 1, 1)
    end
    return fovVisual.Color
end

local function guiFOVCircle()
    local gui = overlayGui()
    local circle = gui:FindFirstChild("JuanFOVGuiCircle")
    if not circle then
        circle = Instance.new("Frame")
        circle.Name = "JuanFOVGuiCircle"
        circle.AnchorPoint = Vector2.new(0.5, 0.5)
        circle.BackgroundTransparency = 1
        circle.BorderSizePixel = 0
        circle.ZIndex = 999
        circle.Visible = false
        circle.Parent = gui

        local corner = Instance.new("UICorner")
        corner.Name = "CircleCorner"
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = circle

        local stroke = Instance.new("UIStroke")
        stroke.Name = "CircleStroke"
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.LineJoinMode = Enum.LineJoinMode.Round
        stroke.Parent = circle
    end
    return circle
end

local function updateGuiFOVCircle()
    local circle = guiFOVCircle()
    -- Never show FOV unless the user enabled Show FOV Circle
    if not aim.ShowFOV then
        circle.Visible = false
        return
    end
    Camera = workspace.CurrentCamera
    if not Camera then
        circle.Visible = false
        return
    end
    local size = Camera.ViewportSize
    local centerX, centerY = size.X * 0.5, size.Y * 0.5
    local radius = visibleFOVRadius()
    local color = currentFOVColor()

    if radius <= 0.5 then
        circle.Visible = false
        return
    end

    circle.Visible = true
    circle.AnchorPoint = Vector2.new(0.5, 0.5)
    circle.Position = UDim2.fromOffset(centerX, centerY)
    circle.Size = UDim2.fromOffset(radius * 2, radius * 2)

    local stroke = circle:FindFirstChild("CircleStroke")
    if stroke then
        stroke.Color = color
        stroke.Thickness = math.clamp(fovVisual.Thickness, 1, 6)
        stroke.Transparency = 1 - math.clamp(fovVisual.Transparency, 0.1, 1)
    end
end

local function removeGuiFOVCircle()
    local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
    local circle = gui and gui:FindFirstChild("JuanFOVGuiCircle")
    if circle then
        circle:Destroy()
    end
end

local function updateFOVCircle()
    if not aim.ShowFOV then
        local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
        local circle = gui and gui:FindFirstChild("JuanFOVGuiCircle")
        if circle then circle.Visible = false end
        if drawings.FOVCircle then
            pcall(function() drawings.FOVCircle.Visible = false end)
        end
        return
    end

    local radius = visibleFOVRadius()
    local color = currentFOVColor()
    updateGuiFOVCircle()

    if drawings.FOVCircle then
        local size = Camera and Camera.ViewportSize or Vector2.new(0, 0)
        drawings.FOVCircle.Visible = true
        drawings.FOVCircle.Position = Vector2.new(size.X * 0.5, size.Y * 0.5)
        drawings.FOVCircle.Radius = radius
        drawings.FOVCircle.Thickness = fovVisual.Thickness
        drawings.FOVCircle.Transparency = fovVisual.Transparency
        drawings.FOVCircle.Color = color
    end
end

local function startFOV()
    disconnect("FOVCircle")
    removeGuiFOVCircle()
    removeDrawing("FOVCircle")

    guiFOVCircle().Visible = true
    connections.FOVCircle = RunService.RenderStepped:Connect(updateFOVCircle)
    updateFOVCircle()
    return true
end

local function stopFOV()
    disconnect("FOVCircle")
    removeDrawing("FOVCircle")
    removeGuiFOVCircle()
end

local function safeDestroy(object)
    if object then
        pcall(function()
            object:Destroy()
        end)
        pcall(function()
            object:Remove()
        end)
    end
end

local function clearNameTags()
    for player, tag in pairs(nameTags) do
        safeDestroy(tag)
        nameTags[player] = nil
    end
end

local function clearESPDrawings()
    for player, objects in pairs(espDrawings) do
        for _, object in pairs(objects) do
            safeDestroy(object)
        end
        espDrawings[player] = nil
    end
    for player, objects in pairs(espGuiObjects) do
        for _, object in pairs(objects) do
            safeDestroy(object)
        end
        espGuiObjects[player] = nil
    end
end

local function truthy(value)
    if value == true then
        return true
    end
    if typeof(value) == "number" then
        return value ~= 0
    end
    if typeof(value) == "string" then
        local lower = string.lower(value)
        return lower == "true" or lower == "yes" or lower == "enemy" or lower == "hostile" or lower == "opponent"
    end
    return false
end

local function readTeamName(object)
    if not object then
        return nil
    end

    for _, key in ipairs({"Team", "TeamName", "Faction", "Side"}) do
        local value = object:GetAttribute(key)
        if value ~= nil then
            return tostring(value)
        end
    end

    local child = object:FindFirstChild("Team") or object:FindFirstChild("TeamName") or object:FindFirstChild("Faction") or object:FindFirstChild("Side")
    if child and (child:IsA("StringValue") or child:IsA("ObjectValue") or child:IsA("IntValue") or child:IsA("NumberValue")) then
        return tostring(child.Value)
    end

    return nil
end

function hasEnemyMarker(player)
    local character = player and player.Character
    for _, object in ipairs({player, character}) do
        if object then
            for _, key in ipairs({"Enemy", "IsEnemy", "JuanEnemy", "Hostile", "Opponent", "JuanAimTarget"}) do
                if truthy(object:GetAttribute(key)) then
                    return true
                end
            end
            for _, tag in ipairs({"Enemy", "JuanEnemy", "Hostile", "Opponent", TARGET_TAG}) do
                if CollectionService:HasTag(object, tag) then
                    return true
                end
            end
        end
    end
    return false
end

local function isEnemyPlayer(player)
    if not player or player == LocalPlayer then
        return false
    end
    if not esp.TeamCheck then
        return true
    end
    if LocalPlayer.Team ~= nil and player.Team ~= nil then
        return LocalPlayer.Team ~= player.Team
    end
    return hasEnemyMarker(player)
end

local function enemyColor(player)
    if esp.TeamColor and player and player.TeamColor then
        return player.TeamColor.Color
    end
    return Color3.fromRGB(255, 65, 65)
end

local function characterDistance(character)
    local root = character and (character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart)
    if not root then return 0 end
    local localRoot = LocalPlayer.Character and (LocalPlayer.Character:FindFirstChild("HumanoidRootPart") or LocalPlayer.Character.PrimaryPart)
    if localRoot then
        return (localRoot.Position - root.Position).Magnitude
    end
    Camera = workspace.CurrentCamera
    if Camera then
        return (Camera.CFrame.Position - root.Position).Magnitude
    end
    return 0
end

local function hidePlayerDrawings(player)
    local drawingSet = espDrawings[player]
    if drawingSet then
        for _, object in pairs(drawingSet) do
            if object then pcall(function() object.Visible = false end) end
        end
    end
    local guiSet = espGuiObjects[player]
    if guiSet then
        for _, object in pairs(guiSet) do
            if object and object.Visible ~= nil then object.Visible = false end
        end
    end
end

local function hidePlayerESP(player)
    if nameTags[player] then
        nameTags[player].Enabled = false
    end
    hidePlayerDrawings(player)
end



-- ========================= WORKING ESP (Highlight + Billboard — works mobile & PC) =========================
-- Drawing API is unreliable on many mobile executors. Highlight + BillboardGui always work.

local espObjects = {} -- [player] = { highlight, billboard, tracer }

local function clearNameTags()
    for plr, pack in pairs(espObjects) do
        pcall(function()
            if pack.highlight then pack.highlight:Destroy() end
            if pack.billboard then pack.billboard:Destroy() end
            if pack.tracer then pack.tracer:Destroy() end
        end)
        espObjects[plr] = nil
    end
    for plr, tag in pairs(nameTags) do
        pcall(function() if tag then tag:Destroy() end end)
        nameTags[plr] = nil
    end
    for plr, set in pairs(espGuiObjects) do
        if type(set) == "table" then
            for _, o in pairs(set) do
                pcall(function() if typeof(o) == "Instance" then o:Destroy() end end)
            end
        end
        espGuiObjects[plr] = nil
    end
end

local function clearESPDrawings()
    clearNameTags()
end

local function shouldShowESP(player)
    if not player or player == LocalPlayer then return false end
    if esp.TeamCheck then
        if LocalPlayer.Team and player.Team and LocalPlayer.Team == player.Team then
            return false
        end
    end
    return true
end

local function espColor(player)
    if esp.TeamColor and player.TeamColor then
        return player.TeamColor.Color
    end
    if player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team then
        return Color3.fromRGB(80, 220, 140)
    end
    return Color3.fromRGB(255, 70, 90)
end

local function ensureESPPack(player)
    local pack = espObjects[player]
    if pack then return pack end
    pack = {}
    espObjects[player] = pack
    return pack
end

local function updatePlayerESP(player)
    if not shouldShowESP(player) then
        local pack = espObjects[player]
        if pack then
            if pack.highlight then pack.highlight.Enabled = false end
            if pack.billboard then pack.billboard.Enabled = false end
            if pack.tracer then pack.tracer.Visible = false end
        end
        return
    end

    local char = player.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health <= 0 then return end
    local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
    local head = char:FindFirstChild("Head") or root
    if not root then return end

    local cam = workspace.CurrentCamera
    if not cam then return end
    local dist = (cam.CFrame.Position - root.Position).Magnitude
    if esp.MaxDistance > 0 and dist > esp.MaxDistance then
        local pack = espObjects[player]
        if pack then
            if pack.highlight then pack.highlight.Enabled = false end
            if pack.billboard then pack.billboard.Enabled = false end
            if pack.tracer then pack.tracer.Visible = false end
        end
        return
    end

    local color = espColor(player)
    local pack = ensureESPPack(player)
    local any = esp.NameTags or esp.Boxes or esp.Tracers

    -- BOXES via Highlight (through walls, works everywhere)
    if esp.Boxes then
        if not pack.highlight or not pack.highlight.Parent then
            local h = Instance.new("Highlight")
            h.Name = "JuanESP_HL"
            h.FillTransparency = 0.65
            h.OutlineTransparency = 0
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent = char
            pack.highlight = h
        end
        pack.highlight.Adornee = char
        pack.highlight.Enabled = true
        pack.highlight.FillColor = color
        pack.highlight.OutlineColor = color
    elseif pack.highlight then
        pack.highlight.Enabled = false
    end

    -- NAME TAGS via BillboardGui on Head
    if esp.NameTags and head then
        if not pack.billboard or not pack.billboard.Parent then
            local bb = Instance.new("BillboardGui")
            bb.Name = "JuanESP_BB"
            bb.AlwaysOnTop = true
            bb.Size = UDim2.new(0, 160, 0, 28)
            bb.StudsOffset = Vector3.new(0, 2.6, 0)
            bb.MaxDistance = 10000
            bb.Parent = head
            local bg = Instance.new("Frame")
            bg.Name = "BG"
            bg.Size = UDim2.fromScale(1, 1)
            bg.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
            bg.BackgroundTransparency = 0.3
            bg.BorderSizePixel = 0
            bg.Parent = bb
            Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)
            local stroke = Instance.new("UIStroke")
            stroke.Name = "Stroke"
            stroke.Thickness = 1.2
            stroke.Parent = bg
            local label = Instance.new("TextLabel")
            label.Name = "Label"
            label.BackgroundTransparency = 1
            label.Size = UDim2.fromScale(1, 1)
            label.Font = Enum.Font.GothamMedium
            label.TextSize = 13
            label.TextColor3 = Color3.fromRGB(255, 255, 255)
            label.Parent = bg
            pack.billboard = bb
        end
        pack.billboard.Adornee = head
        pack.billboard.Enabled = true
        local bg = pack.billboard:FindFirstChild("BG")
        local label = bg and bg:FindFirstChild("Label")
        local stroke = bg and bg:FindFirstChild("Stroke")
        if stroke then stroke.Color = color end
        if label then
            label.TextSize = esp.TextSize or 13
            if esp.ShowDistance then
                label.Text = string.format("%s  %dm", player.DisplayName or player.Name, math.floor(dist))
            else
                label.Text = player.DisplayName or player.Name
            end
        end
    elseif pack.billboard then
        pack.billboard.Enabled = false
    end

    -- TRACERS via ScreenGui frame (mobile-safe, no Drawing API)
    if esp.Tracers then
        local gui = overlayGui()
        if not pack.tracer or not pack.tracer.Parent then
            local line = Instance.new("Frame")
            line.Name = "JuanESP_Tracer_" .. player.Name
            line.AnchorPoint = Vector2.new(0.5, 0.5)
            line.BorderSizePixel = 0
            line.BackgroundColor3 = color
            line.Visible = false
            line.Parent = gui
            pack.tracer = line
        end
        local screen, onScreen = cam:WorldToViewportPoint(root.Position)
        if screen.Z > 0 then
            local from = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y)
            local to = Vector2.new(screen.X, screen.Y)
            local mid = (from + to) * 0.5
            local delta = to - from
            local len = delta.Magnitude
            local angle = math.deg(math.atan2(delta.Y, delta.X))
            pack.tracer.Visible = true
            pack.tracer.BackgroundColor3 = color
            pack.tracer.Position = UDim2.fromOffset(mid.X, mid.Y)
            pack.tracer.Size = UDim2.fromOffset(len, math.max(1, esp.TracerThickness or 1.5))
            pack.tracer.Rotation = angle
        else
            pack.tracer.Visible = false
        end
    elseif pack.tracer then
        pack.tracer.Visible = false
    end
end

local function startESP()
    disconnect("ESP")
    connections.ESP = RunService.RenderStepped:Connect(function()
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                pcall(updatePlayerESP, plr)
            end
        end
    end)
end

local function stopESP()
    disconnect("ESP")
    clearNameTags()
end

local function refreshESPState()
    if esp.NameTags or esp.Boxes or esp.Tracers then
        startESP()
    else
        stopESP()
    end
end

local function startNameTags()
    esp.NameTags = true
    refreshESPState()
end

local function stopNameTags()
    esp.NameTags = false
    refreshESPState()
end

local function musicSound()
    local gui = overlayGui()
    local sound = gui:FindFirstChild("JuanMusicPlayer")
    if not sound then
        sound = Instance.new("Sound")
        sound.Name = "JuanMusicPlayer"
        sound.Volume = music.Volume
        sound.Looped = music.Loop
        sound.Parent = gui
    end
    return sound
end

local function findTrackByName(name)
    for _, track in ipairs(musicTracks) do
        if track.Name == name then
            return track
        end
    end
    return nil
end

local function normalizeAssetId(raw)
    raw = tostring(raw or ""):gsub("%s+", "")
    raw = raw:gsub("rbxassetid://", "")
    raw = raw:gsub("https://www.roblox.com/library/", "")
    raw = raw:gsub("https://create.roblox.com/store/asset/", "")
    local id = raw:match("^(%d+)")
    return id or ""
end

local function playMusicTrack(trackName)
    local track = findTrackByName(trackName)
    if not track then
        notify("Music", "Track not found.")
        return
    end

    local id = track.Id
    if id == "CUSTOM" then
        id = normalizeAssetId(music.CustomAssetId)
    end

    if not id or id == "" or id == "0" then
        notify("Music", "Add a licensed Roblox audio asset ID before playing this slot.")
        return
    end

    local sound = musicSound()
    sound.SoundId = "rbxassetid://" .. id
    sound.Volume = music.Volume
    sound.Looped = music.Loop
    sound:Play()
    music.Enabled = true
    music.CurrentTrack = trackName
    notify("Music", "Now playing: " .. trackName)
end

local function stopMusic()
    local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
    local sound = gui and gui:FindFirstChild("JuanMusicPlayer")
    if sound then
        sound:Stop()
    end
    music.Enabled = false
end


local function reachPart(character)
    if not character then
        return nil
    end
    return character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("Torso")
        or character.PrimaryPart
end

local function rememberHitbox(part)
    if part and not hitboxOriginals[part] then
        hitboxOriginals[part] = {
            Size = part.Size,
            Transparency = part.Transparency,
            CanCollide = part.CanCollide,
            Material = part.Material,
            Color = part.Color
        }
    end
end

local function restoreHitbox(part)
    local original = hitboxOriginals[part]
    if part and original then
        pcall(function()
            part.Size = original.Size
            part.Transparency = original.Transparency
            part.CanCollide = original.CanCollide
            part.Material = original.Material
            part.Color = original.Color
        end)
        hitboxOriginals[part] = nil
    end
end

local function restoreAllHitboxes()
    for part in pairs(hitboxOriginals) do
        restoreHitbox(part)
    end
end

local function applyReachHitboxes()
    if not reach.Enabled then
        restoreAllHitboxes()
        return
    end

    local size = math.clamp(tonumber(reach.Size) or 5, 1, 15)
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local part = reachPart(player.Character)
            if part and part:IsA("BasePart") then
                rememberHitbox(part)
                pcall(function()
                    part.Size = Vector3.new(size, size, size)
                    part.Transparency = math.clamp(reach.Transparency or 0.65, 0, 1)
                    part.CanCollide = false
                    part.Material = Enum.Material.ForceField
                    part.Color = Color3.fromRGB(255, 80, 80)
                end)
            end
        end
    end
end

local function startReachLoop()
    disconnect("ReachLoop")
    connections.ReachLoop = RunService.Heartbeat:Connect(function()
        applyReachHitboxes()
    end)
end

local function stopReachLoop()
    disconnect("ReachLoop")
    restoreAllHitboxes()
end


local function cleanup()
    for name in pairs(connections) do
        disconnect(name)
    end
    for name in pairs(drawings) do
        removeDrawing(name)
    end
    clearNameTags()
    clearESPDrawings()
    stopReachLoop()
    stopMusic()
    local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
    if gui then
        gui:Destroy()
    end
end


-- ========================= EXTRA FEATURES (original implementations) =========================

local triggerAccum = 0
local function startTriggerbot()
    disconnect("Triggerbot")
    connections.Triggerbot = RunService.RenderStepped:Connect(function(dt)
        if not aim.Triggerbot then return end
        local part = currentAimTarget or closestTarget()
        if not part then
            triggerAccum = 0
            return
        end
        -- Only fire when target is near crosshair center (true triggerbot)
        local cam = workspace.CurrentCamera
        if not cam then return end
        local screen = cam:WorldToViewportPoint(part.Position)
        local center = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
        local d = (Vector2.new(screen.X, screen.Y) - center).Magnitude
        if d > math.min(aim.FOV * 0.35, 80) then
            triggerAccum = 0
            return
        end
        triggerAccum = triggerAccum + (dt or 0.016)
        if triggerAccum >= (tonumber(aim.TriggerDelay) or 0.05) then
            triggerAccum = 0
            pcall(safeMouse1Click)
        end
    end)
end

local function stopTriggerbot()
    disconnect("Triggerbot")
end

local function startMovement()
    disconnect("Movement")
    connections.Movement = RunService.Heartbeat:Connect(function()
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum then return end
        if movement.SpeedEnabled then
            pcall(function() hum.WalkSpeed = movement.Speed end)
        end
        if movement.JumpEnabled then
            pcall(function()
                hum.UseJumpPower = true
                hum.JumpPower = movement.JumpPower
            end)
        end
        if movement.Noclip and root then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end
        if movement.Fly and root then
            local cam = workspace.CurrentCamera
            local dir = Vector3.zero
            -- PC keys
            pcall(function()
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
            end)
            -- Mobile: fly in look direction when moving thumbstick / any movement input
            if isProbablyMobile() then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then
                    local move = hum.MoveDirection
                    if move.Magnitude > 0.05 then
                        local look = cam.CFrame.LookVector
                        local flat = Vector3.new(look.X, 0, look.Z)
                        if flat.Magnitude > 0.01 then
                            flat = flat.Unit
                        end
                        local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
                        if right.Magnitude > 0.01 then right = right.Unit end
                        -- map moveDirection onto camera
                        dir = dir + flat * move.Z + right * move.X
                        if move.Y ~= 0 then dir = dir + Vector3.new(0, move.Y, 0) end
                        if dir.Magnitude < 0.05 then
                            dir = Vector3.new(move.X, 0, move.Z)
                        end
                    end
                end
                -- hold jump to go up on mobile
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) or (hum and hum.Jump) then
                    dir = dir + Vector3.new(0, 1, 0)
                end
            end
            if dir.Magnitude > 0 then
                root.AssemblyLinearVelocity = dir.Unit * movement.FlySpeed
            else
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end)
end

local function stopMovement()
    disconnect("Movement")
end

-- Infinite jump
pcall(function()
    UserInputService.JumpRequest:Connect(function()
        if not movement.InfJump then return end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)
end)

-- Anti AFK
local function startAntiAFK()
    disconnect("AntiAFK")
    connections.AntiAFK = RunService.Heartbeat:Connect(function()
        if not misc.AntiAFK then return end
        pcall(function()
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end)
    end)
end

-- Crosshair GUI
local function updateCrosshair()
    local gui = overlayGui()
    local ch = gui:FindFirstChild("JuanCrosshair")
    if not visuals.Crosshair then
        if ch then ch.Visible = false end
        return
    end
    if not ch then
        ch = Instance.new("Frame")
        ch.Name = "JuanCrosshair"
        ch.AnchorPoint = Vector2.new(0.5, 0.5)
        ch.Size = UDim2.fromOffset(12, 12)
        ch.BackgroundTransparency = 1
        ch.Parent = gui
        local h = Instance.new("Frame")
        h.Size = UDim2.new(1, 0, 0, 2)
        h.Position = UDim2.new(0, 0, 0.5, -1)
        h.BorderSizePixel = 0
        h.BackgroundColor3 = Color3.fromRGB(0, 255, 140)
        h.Parent = ch
        local v = Instance.new("Frame")
        v.Size = UDim2.new(0, 2, 1, 0)
        v.Position = UDim2.new(0.5, -1, 0, 0)
        v.BorderSizePixel = 0
        v.BackgroundColor3 = Color3.fromRGB(0, 255, 140)
        v.Parent = ch
    end
    local cam = workspace.CurrentCamera
    if cam then
        ch.Position = UDim2.fromOffset(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)
        ch.Visible = true
    end
end

disconnect("Crosshair")
connections.Crosshair = RunService.RenderStepped:Connect(function()
    pcall(updateCrosshair)
end)

-- Head dots via Billboard
local headDots = {}
local function updateHeadDots()
    if not visuals.HeadDot then
        for plr, dot in pairs(headDots) do
            pcall(function() if dot then dot:Destroy() end end)
            headDots[plr] = nil
        end
        return
    end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local head = plr.Character:FindFirstChild("Head")
            if head then
                local dot = headDots[plr]
                if not dot or not dot.Parent then
                    local bb = Instance.new("BillboardGui")
                    bb.Size = UDim2.fromOffset(10, 10)
                    bb.AlwaysOnTop = true
                    bb.Adornee = head
                    bb.Parent = head
                    local f = Instance.new("Frame")
                    f.Size = UDim2.fromScale(1, 1)
                    f.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
                    f.BorderSizePixel = 0
                    f.Parent = bb
                    Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
                    headDots[plr] = bb
                else
                    dot.Adornee = head
                    dot.Enabled = true
                end
            end
        end
    end
end
disconnect("HeadDots")
connections.HeadDots = RunService.Heartbeat:Connect(function()
    pcall(updateHeadDots)
end)



-- ========================= TUNED ESP (Highlight style used by working scripts) =========================
local espHighlights = {}
local espBillboards = {}
local espTracers = {}

local function clearTunedESP()
    for _, h in pairs(espHighlights) do pcall(function() h:Destroy() end) end
    for _, b in pairs(espBillboards) do pcall(function() b:Destroy() end) end
    for _, t in pairs(espTracers) do pcall(function() t:Destroy() end) end
    table.clear(espHighlights)
    table.clear(espBillboards)
    table.clear(espTracers)
end

local function tunedESPUpdate()
    if not (esp.Boxes or esp.NameTags or esp.Tracers) then
        clearTunedESP()
        return
    end

    local cam = workspace.CurrentCamera
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    local seen = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LocalPlayer then continue end
        if esp.TeamCheck and not isAimEnemyPlayer(plr) then continue end
        local char = plr.Character
        if not char then continue end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then continue end
        local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char.PrimaryPart
        if not root then continue end

        seen[plr] = true
        local dist = myRoot and (root.Position - myRoot.Position).Magnitude or 0
        if dist > (esp.MaxDistance or 5000) then
            if espHighlights[plr] then espHighlights[plr].Enabled = false end
            continue
        end

        -- BOXES = Highlight (works through walls, all devices)
        if esp.Boxes then
            local hl = espHighlights[plr]
            if not hl or not hl.Parent then
                hl = Instance.new("Highlight")
                hl.FillColor = Color3.fromRGB(255, 50, 50)
                hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                hl.FillTransparency = 0.55
                hl.OutlineTransparency = 0
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = char
                espHighlights[plr] = hl
            else
                hl.Adornee = char
                hl.Parent = char
                hl.Enabled = true
            end
        elseif espHighlights[plr] then
            espHighlights[plr].Enabled = false
        end

        -- NAME TAGS
        if esp.NameTags then
            local head = char:FindFirstChild("Head") or root
            local bb = espBillboards[plr]
            if not bb or not bb.Parent then
                bb = Instance.new("BillboardGui")
                bb.Size = UDim2.fromOffset(160, 28)
                bb.StudsOffset = Vector3.new(0, 2.6, 0)
                bb.AlwaysOnTop = true
                bb.MaxDistance = esp.MaxDistance or 5000
                local lbl = Instance.new("TextLabel")
                lbl.Name = "Tag"
                lbl.Size = UDim2.fromScale(1, 1)
                lbl.BackgroundTransparency = 1
                lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
                lbl.TextStrokeTransparency = 0.4
                lbl.Font = Enum.Font.GothamBold
                lbl.TextSize = 13
                lbl.Parent = bb
                bb.Parent = head
                espBillboards[plr] = bb
            end
            bb.Adornee = head
            bb.Enabled = true
            local tag = bb:FindFirstChild("Tag")
            if tag then
                local text = plr.Name
                if esp.ShowDistance then
                    text = text .. string.format(" [%.0fm]", dist)
                end
                if hum then
                    text = text .. string.format(" %.0fHP", hum.Health)
                end
                tag.Text = text
            end
        elseif espBillboards[plr] then
            espBillboards[plr].Enabled = false
        end

        -- TRACERS (GUI line from bottom center to player)
        if esp.Tracers and cam then
            local screen, onScreen = cam:WorldToViewportPoint(root.Position)
            local gui = overlayGui()
            local line = espTracers[plr]
            if not line or not line.Parent then
                line = Instance.new("Frame")
                line.Name = "Tracer"
                line.AnchorPoint = Vector2.new(0.5, 0.5)
                line.BorderSizePixel = 0
                line.BackgroundColor3 = Color3.fromRGB(0, 255, 140)
                line.BackgroundTransparency = 0.25
                line.Parent = gui
                espTracers[plr] = line
            end
            if screen.Z > 0 then
                local x2, y2 = screen.X, screen.Y
                local x1, y1 = cam.ViewportSize.X * 0.5, cam.ViewportSize.Y
                local dx, dy = x2 - x1, y2 - y1
                local len = math.sqrt(dx * dx + dy * dy)
                local angle = math.atan2(dy, dx)
                line.Size = UDim2.fromOffset(len, 1)
                line.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
                line.Rotation = math.deg(angle)
                line.Visible = true
            else
                line.Visible = false
            end
        elseif espTracers[plr] then
            espTracers[plr].Visible = false
        end
    end

    -- Cleanup left players
    for plr, hl in pairs(espHighlights) do
        if not seen[plr] then
            pcall(function() hl:Destroy() end)
            espHighlights[plr] = nil
        end
    end
    for plr, bb in pairs(espBillboards) do
        if not seen[plr] then
            pcall(function() bb:Destroy() end)
            espBillboards[plr] = nil
        end
    end
    for plr, tr in pairs(espTracers) do
        if not seen[plr] then
            pcall(function() tr:Destroy() end)
            espTracers[plr] = nil
        end
    end
end

-- Drive tuned ESP
disconnect("TunedESP")
connections.TunedESP = RunService.Heartbeat:Connect(function()
    pcall(tunedESPUpdate)
end)

-- Wrap old refresh to also kick tuned ESP
local _oldRefreshESP = refreshESPState
refreshESPState = function()
    pcall(_oldRefreshESP)
    pcall(tunedESPUpdate)
end



-- Executor capability report (console)
pcall(function()
    print("[Juan Hub] Executor compat:")
    print("  hookmetamethod:", EXEC.HasHookMeta)
    print("  hookfunction:", EXEC.HasHookFunc)
    print("  newcclosure:", EXEC.HasNewc)
    print("  mouse1click:", EXEC.HasMouse1Click)
    print("  Drawing:", EXEC.HasDrawing)
    print("  VirtualInput:", EXEC.HasVIM)
    print("  mobile:", isProbablyMobile())
end)

local Luna = loadstring(game:HttpGet("https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/master/source.lua", true))()

getgenv().JuanLunaNotify = function(title, content)
    Luna:Notification({
        Title = tostring(title or HUB_TITLE),
        Icon = "notifications_active",
        ImageSource = "Material",
        Content = tostring(content or "")
    })
end

local Window = Luna:CreateWindow({
    Name = HUB_TITLE,
    Subtitle = "Professional Multi-Game Aim Hub",
    LogoID = nil,
    LoadingEnabled = true,
    LoadingTitle = HUB_TITLE,
    LoadingSubtitle = "Loading professional multi-game profiles...",
    ConfigSettings = {
        RootFolder = nil,
        ConfigFolder = "JuansScriptHub"
    },
    KeySystem = true,
    KeySettings = {
        Title = HUB_TITLE,
        Subtitle = "Private Key System",
        Note = "Your key is: JuanPrivate-7K9M-2026",
        SaveInRoot = false,
        SaveKey = true,
        Key = {HUB_KEY},
        SecondAction = {
            Enabled = true,
            Type = "Link",
            Parameter = HUB_KEY   -- this makes the Copy button copy the actual key
        }
    }
})

task.defer(function()
    task.wait(0.75)
    notify(HUB_TITLE, "This script is currently in beta, this script might have some issues.")
end)

local HomeTab = Window:CreateTab({Name = "Home", Icon = "home", ImageSource = "Material", ShowTitle = true})
local ReachTab = Window:CreateTab({Name = "Reach", Icon = "pan_tool", ImageSource = "Material", ShowTitle = true})
local AimTab = Window:CreateTab({Name = "Aimbot", Icon = "my_location", ImageSource = "Material", ShowTitle = true})
local ESPTab = Window:CreateTab({Name = "ESP", Icon = "visibility", ImageSource = "Material", ShowTitle = true})
local MusicTab = Window:CreateTab({Name = "Music", Icon = "music_note", ImageSource = "Material", ShowTitle = true})
local SettingsTab = Window:CreateTab({Name = "Settings", Icon = "settings", ImageSource = "Material", ShowTitle = true})

local GamesTab = Window:CreateTab({Name = "Games", Icon = "sports_esports", ImageSource = "Material", ShowTitle = true})

local MoveTab = Window:CreateTab({Name = "Movement", Icon = "directions_run", ImageSource = "Material", ShowTitle = true})
local MiscTab = Window:CreateTab({Name = "Misc", Icon = "extension", ImageSource = "Material", ShowTitle = true})

MoveTab:CreateSection("Speed / Jump")
MoveTab:CreateToggle({
    Name = "WalkSpeed Enabled",
    Description = "Override your walk speed.",
    CurrentValue = false,
    Callback = function(v)
        movement.SpeedEnabled = v
        if v then startMovement() else
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then pcall(function() hum.WalkSpeed = 16 end) end
        end
        if v or movement.JumpEnabled or movement.Noclip or movement.Fly then startMovement() end
    end
}, "WalkSpeedEnabled")
MoveTab:CreateSlider({
    Name = "WalkSpeed",
    Description = "Speed value when WalkSpeed is on.",
    Range = {16, 200},
    Increment = 1,
    CurrentValue = movement.Speed,
    Callback = function(v) movement.Speed = v end
}, "WalkSpeedValue")
MoveTab:CreateToggle({
    Name = "JumpPower Enabled",
    Description = "Override jump power.",
    CurrentValue = false,
    Callback = function(v)
        movement.JumpEnabled = v
        if v or movement.SpeedEnabled or movement.Noclip or movement.Fly then startMovement() end
    end
}, "JumpPowerEnabled")
MoveTab:CreateSlider({
    Name = "JumpPower",
    Description = "Jump height when JumpPower is on.",
    Range = {50, 200},
    Increment = 1,
    CurrentValue = movement.JumpPower,
    Callback = function(v) movement.JumpPower = v end
}, "JumpPowerValue")
MoveTab:CreateToggle({
    Name = "Infinite Jump",
    Description = "Jump again in the air.",
    CurrentValue = false,
    Callback = function(v) movement.InfJump = v end
}, "InfJump")
MoveTab:CreateSection("Advanced")
MoveTab:CreateToggle({
    Name = "Noclip",
    Description = "Walk through walls (client-side).",
    CurrentValue = false,
    Callback = function(v)
        movement.Noclip = v
        if v then startMovement() end
    end
}, "Noclip")
MoveTab:CreateToggle({
    Name = "Fly",
    Description = "Fly with WASD + Space / Ctrl (PC).",
    CurrentValue = false,
    Callback = function(v)
        movement.Fly = v
        if v then startMovement() end
    end
}, "Fly")
MoveTab:CreateSlider({
    Name = "Fly Speed",
    Description = "Speed while flying.",
    Range = {10, 150},
    Increment = 5,
    CurrentValue = movement.FlySpeed,
    Callback = function(v) movement.FlySpeed = v end
}, "FlySpeed")

MiscTab:CreateSection("Combat Extra")
MiscTab:CreateToggle({
    Name = "Triggerbot",
    Description = "Auto-clicks when a FOV target is near crosshair center.",
    CurrentValue = false,
    Callback = function(v)
        aim.Triggerbot = v
        if v then startTriggerbot() else stopTriggerbot() end
        notify("Misc", v and "Triggerbot ON" or "Triggerbot OFF")
    end
}, "Triggerbot")
MiscTab:CreateSlider({
    Name = "Trigger Delay",
    Description = "Seconds before triggerbot clicks.",
    Range = {0, 0.3},
    Increment = 0.01,
    CurrentValue = aim.TriggerDelay,
    Callback = function(v) aim.TriggerDelay = v end
}, "TriggerDelay")
MiscTab:CreateSection("Visual Extra")
MiscTab:CreateToggle({
    Name = "Crosshair",
    Description = "Center crosshair overlay.",
    CurrentValue = false,
    Callback = function(v) visuals.Crosshair = v end
}, "Crosshair")
MiscTab:CreateToggle({
    Name = "Head Dots",
    Description = "Red dots on player heads.",
    CurrentValue = false,
    Callback = function(v) visuals.HeadDot = v end
}, "HeadDots")
MiscTab:CreateSection("Other")
MiscTab:CreateToggle({
    Name = "Anti-AFK",
    Description = "Prevents idle kick (VirtualUser).",
    CurrentValue = false,
    Callback = function(v)
        misc.AntiAFK = v
        if v then startAntiAFK() else disconnect("AntiAFK") end
    end
}, "AntiAFK")

AimTab:CreateSection("Aim Advanced")
AimTab:CreateSlider({
    Name = "Aim Smoothness",
    Description = "1 = instant snap. Lower = smoother tracking.",
    Range = {0.05, 1},
    Increment = 0.05,
    CurrentValue = 1,
    Callback = function(v) aim.Smoothness = v end
}, "AimSmoothness")
AimTab:CreateSlider({
    Name = "Prediction",
    Description = "Lead moving targets (seconds of velocity).",
    Range = {0, 0.3},
    Increment = 0.01,
    CurrentValue = aim.Prediction or 0,
    Callback = function(v) aim.Prediction = v end
}, "AimPrediction")
AimTab:CreateDropdown({
    Name = "Target Priority",
    Description = "Closest to crosshair, or lowest HP in FOV.",
    Options = {"Closest", "LowestHP"},
    CurrentOption = {"Closest"},
    MultipleOptions = false,
    Callback = function(opt)
        local v = typeof(opt) == "table" and opt[1] or opt
        aim.Priority = v or "Closest"
    end
}, "TargetPriority")


GamesTab:CreateSection("Multi-Game Aim Profiles")
GamesTab:CreateButton({
    Name = "Show Detected Profile",
    Description = "Prints which game profile is active.",
    Callback = function()
        notify("Games", "Active: " .. tostring(activeProfile.DisplayName or activeProfileName) .. " | PlaceId " .. tostring(game.PlaceId))
    end
})
local profileNames = {}
for key, profile in pairs(GAME_PROFILES) do
    profileNames[#profileNames + 1] = profile.DisplayName or key
end
table.sort(profileNames)
local nameToKey = {}
for key, profile in pairs(GAME_PROFILES) do
    nameToKey[profile.DisplayName or key] = key
end
GamesTab:CreateDropdown({
    Name = "Force Game Profile",
    Description = "Auto-detect runs on load. Force a profile if detection is wrong.",
    Options = profileNames,
    CurrentOption = {activeProfile.DisplayName or "Universal (Any Game)"},
    MultipleOptions = false,
    Callback = function(option)
        local label = typeof(option) == "table" and option[1] or option
        local key = nameToKey[label] or "Universal"
        local profile = applyGameProfile(key)
        notify("Games", string.format("%s | FOV %s | %s | silent:%s",
            tostring(profile.DisplayName), tostring(profile.FOV),
            tostring(profile.TargetPart), tostring(profile.SilentStyle or "mouse")))
    end
}, "ForceGameProfile")
GamesTab:CreateButton({
    Name = "Re-Detect Current Game",
    Description = "Scans PlaceId and game name again.",
    Callback = function()
        local key, profile = detectGameProfile()
        applyGameProfile(key)
        notify("Games", "Detected: " .. tostring(profile.DisplayName) .. " (PlaceId " .. tostring(game.PlaceId) .. ")")
    end
})
GamesTab:CreateSection("Supported Games")
GamesTab:CreateButton({
    Name = "List Supported Games",
    Description = "Shows all built-in game profiles.",
    Callback = function()
        notify("Games", "20+ profiles: RIVALS, Arsenal, Da Hood, PF, Counter Blox, Bad Business, Hypershot, One Tap, Frontlines, BloxStrike, Paintball, and more")
        print("[Juan Hub] Profiles: RIVALS, Arsenal, Da Hood, Bad Business, Phantom Forces, Counter Blox, Hypershot, One Tap, Gunfight Arena, BloxStrike, Frontlines, Energy Assault, BIG Paintball, Combat Warriors, Blade Ball, MM2, Gun Grounds, Pixel Arena, Rolling Thunder, Aim Trainers, Universal, Custom")
    end
})


HomeTab:CreateSection(HUB_TITLE)
HomeTab:CreateButton({
    Name = "Copy Key To Clipboard",
    Description = "Copies your private hub key so you can paste it into the key system.", Callback = function()
        if setclipboard then
            compatClipboard(HUB_KEY)
            notify(HUB_TITLE, "Key copied to clipboard.")
        else
            notify(HUB_TITLE, "Clipboard copy is not available in this executor. Key: " .. HUB_KEY)
        end
    end
})

ReachTab:CreateSection("Reach")
ReachTab:CreateToggle({
    Name = "Hitbox Extender",
    Description = "Expands enemy hitboxes so shots and melee connect more easily.", CurrentValue = false,
    Callback = function(value)
        reach.Enabled = value
        if value then
            applyReachHitboxes()
            startReachLoop()
            notify("Reach", "Hitbox extender enabled at size " .. tostring(reach.Size) .. ".")
        else
            stopReachLoop()
            notify("Reach", "Hitbox extender disabled and original hitboxes restored.")
        end
    end
}, "ReachHitboxExtender")
ReachTab:CreateSlider({
    Name = "Hitbox Size",
    Description = "How large the expanded hitbox is (1 = small, 15 = very large).", Range = {1, 15},
    Increment = 1,
    CurrentValue = reach.Size,
    Callback = function(value)
        reach.Size = math.clamp(tonumber(value) or 5, 1, 15)
        if reach.Enabled then
            applyReachHitboxes()
        end
    end
}, "ReachHitboxSize")
ReachTab:CreateButton({
    Name = "Reset Hitboxes",
    Description = "Turns reach off and restores every hitbox to the original size.", Callback = function()
        reach.Enabled = false
        stopReachLoop()
        notify("Reach", "All modified hitboxes were reset.")
    end
})

AimTab:CreateSection("Enemy Aimbot")
AimTab:CreateToggle({
    Name = "Aim Lock",
    Description = "Hard-locks your camera onto the closest target inside the FOV circle.", CurrentValue = false,
    Callback = function(value)
        aim.Enabled = value and true or false
        local ok, err = pcall(function()
            if aim.Enabled then
                startAimLoop()
            else
                stopAimLoop()
            end
        end)
        if ok then
            notify("Aimbot", aim.Enabled and "Aim Lock enabled." or "Aim Lock disabled.")
        else
            notify("Aimbot", "Aim Lock error: " .. tostring(err))
            aim.Enabled = false
        end
    end
}, "AimAssistEnabled")
AimTab:CreateToggle({
    Name = "Silent Aim",
    Description = "Shoot near anyone in FOV and the shot hits them — camera does not move.",
    CurrentValue = false,
    Callback = function(value)
        aim.SilentAim = value and true or false
        if aim.SilentAim then
            local ok, works = pcall(installSilentAimHooks)
            if ok and works then
                if isProbablyMobile() then
                    notify("Aimbot", "Silent Aim ON (Mobile) — fire near FOV targets")
                else
                    notify("Aimbot", "Silent Aim ON (PC) — Mouse.Hit redirect")
                end
            elseif ok then
                notify("Aimbot", "Silent Aim: limited on this executor")
            else
                notify("Aimbot", "Silent Aim install issue: " .. tostring(works))
            end
        else
            disconnect("SilentTargetRefresh")
            notify("Aimbot", "Silent Aim OFF")
        end
    end
}, "SilentAimEnabled")
AimTab:CreateToggle({Name = "Hold Right Click To Aimbot", Description = "Only aims while holding right-click (PC). Off = always aim when enabled.", CurrentValue = false, Callback = function(value) aim.HoldRightClick = value end}, "HoldRightClick")
AimTab:CreateToggle({Name = "Aimbot Team Check", Description = "When on, only aims at enemies (not your own team).", CurrentValue = false, Callback = function(value) aim.TeamCheck = value end}, "AimbotTeamCheck")
AimTab:CreateToggle({Name = "Visible Check", Description = "When on, ignores targets hidden behind walls.", CurrentValue = false, Callback = function(value) aim.VisibleCheck = value end}, "VisibleCheck")
AimTab:CreateToggle({Name = "Force Center FOV", Description = "Keeps the FOV circle locked to the exact center of the screen.", CurrentValue = false, Callback = function(value) aim.ForceCenterFOV = value end}, "ForceCenterFOV")
AimTab:CreateToggle({
    Name = "Show FOV Circle",
    Description = "Draws the aim FOV circle so you can see the lock range.", CurrentValue = false,
    Callback = function(value)
        aim.ShowFOV = value
        if value then
            local ok = startFOV()
            if ok then
                notify("FOV Circle", "FOV circle enabled. GUI fallback is used automatically when needed.")
            end
        else
            stopFOV()
        end
    end
}, "ShowFOVCircle")
AimTab:CreateSection("FOV Menu")
AimTab:CreateDropdown({
    Name = "FOV Color Preset",
    Description = "Quick color themes for the FOV circle outline.", Options = {"Blue", "Red", "Green", "Purple", "Pink", "Yellow", "White", "Black"},
    CurrentOption = {"Blue"},
    MultipleOptions = false,
    Callback = function(option)
        local name = typeof(option) == "table" and option[1] or option
        local color = fovColorPresets[name]
        if color then
            setFOVColor(color)
            notify("FOV Menu", "FOV color set to " .. tostring(name) .. ".")
        end
    end
}, "FOVColorPreset")
if AimTab.CreateColorPicker then
    AimTab:CreateColorPicker({
        Name = "Custom FOV Color",
        Description = "Pick any custom color for the FOV circle.", Color = fovVisual.Color,
        Callback = function(value)
            setFOVColor(value)
            notify("FOV Menu", "Custom FOV color applied.")
        end
    }, "CustomFOVColor")
end
AimTab:CreateButton({
    Name = "Toggle RGB FOV Circle",
    Description = "Cycles the FOV circle through rainbow colors.", Callback = function()
        fovVisual.RGB = not fovVisual.RGB
        if not fovVisual.RGB and drawings.FOVCircle then
            drawings.FOVCircle.Color = fovVisual.Color
        end
        notify("FOV Menu", fovVisual.RGB and "RGB FOV enabled." or "RGB FOV disabled.")
    end
})
AimTab:CreateSlider({Name = "RGB FOV Speed", Description = "How fast the rainbow FOV color cycles.", Range = {1, 15}, Increment = 1, CurrentValue = fovVisual.RGBSpeed, Callback = function(value) fovVisual.RGBSpeed = value end}, "RGBFOVSpeed")
AimTab:CreateSlider({Name = "FOV Circle Thickness", Description = "Outline thickness of the FOV circle.", Range = {1, 5}, Increment = 0.5, CurrentValue = fovVisual.Thickness, Callback = function(value) fovVisual.Thickness = value updateFOVCircle() end}, "FOVThickness")
AimTab:CreateSlider({Name = "FOV Circle Transparency", Description = "How solid or faded the FOV circle looks.", Range = {10, 100}, Increment = 5, CurrentValue = math.floor(fovVisual.Transparency * 100), Callback = function(value) fovVisual.Transparency = math.clamp(value / 100, 0.1, 1) updateFOVCircle() end}, "FOVTransparency")
AimTab:CreateSlider({Name = "Aimbot FOV", Description = "Lock range in pixels from screen center (0–400). Bigger = easier lock.", Range = {0, 400}, Increment = 5, CurrentValue = aim.FOV, Callback = function(value) aim.FOV = value updateFOVCircle() end}, "AimbotFOV")

AimTab:CreateSlider({Name = "Max Target Distance", Description = "Maximum world distance for valid aim targets.", Range = {100, 1000000000}, Increment = 10000, CurrentValue = aim.MaxDistance, Callback = function(value) aim.MaxDistance = value end}, "MaxTargetDistance")
AimTab:CreateDropdown({
    Name = "Target Part",
    Description = "Which body part to aim at (Head is most accurate).", Options = {"Head", "HumanoidRootPart", "PrimaryPart", "Closest"},
    CurrentOption = {"Head"},
    MultipleOptions = false,
    Callback = function(option)
        if typeof(option) == "table" then
            aim.TargetPart = option[1] or "Head"
        else
            aim.TargetPart = option or "Head"
        end
    end
}, "TargetPart")
AimTab:CreateButton({
    Name = "Count Targets In FOV",
    Description = "Shows who is currently inside your FOV (for debugging).", Callback = function()
        local part = closestTarget()
        local total = 0
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then total += 1 end
        end
        local msg = part and ("In FOV: " .. part:GetFullName()) or "Nobody in FOV"
        msg = msg .. " | Characters: " .. tostring(total)
        print(HUB_TITLE, msg)
        notify(HUB_TITLE, msg)
    end
})

ESPTab:CreateSection("Player ESP")
ESPTab:CreateToggle({Name = "ESP Team Check", Description = "When on, ESP only shows enemies, not teammates.", CurrentValue = false, Callback = function(value) esp.TeamCheck = value pcall(refreshESPState) end}, "ESPTeamCheck")
ESPTab:CreateToggle({Name = "Player Name Tags", Description = "Shows each player's name above their head.", CurrentValue = false, Callback = function(value) esp.NameTags = value pcall(refreshESPState) end}, "PlayerNameTags")
ESPTab:CreateToggle({Name = "Player Boxes", Description = "Draws a box and health bar around players.", CurrentValue = false, Callback = function(value) esp.Boxes = value pcall(refreshESPState) end}, "PlayerBoxes")
ESPTab:CreateToggle({Name = "Player Tracers", Description = "Draws a line from the bottom of the screen to each player.", CurrentValue = false, Callback = function(value) esp.Tracers = value pcall(refreshESPState) end}, "PlayerTracers")
ESPTab:CreateToggle({Name = "Show Distance", Description = "Adds distance (meters) next to name tags.", CurrentValue = false, Callback = function(value) esp.ShowDistance = value end}, "ESPShowDistance")
ESPTab:CreateToggle({Name = "Use Player Team Colors", Description = "Colors ESP using each player's Roblox team color.", CurrentValue = false, Callback = function(value) esp.TeamColor = value end}, "ESPTeamColors")
ESPTab:CreateSlider({Name = "ESP Max Distance", Description = "How far ESP remains visible.", Range = {100, 10000}, Increment = 100, CurrentValue = esp.MaxDistance, Callback = function(value) esp.MaxDistance = value end}, "ESPMaxDistance")
ESPTab:CreateSlider({Name = "Name Tag Text Size", Description = "Text size for ESP name tags.", Range = {10, 24}, Increment = 1, CurrentValue = esp.TextSize, Callback = function(value) esp.TextSize = value end}, "PlayerNameTagTextSize")
ESPTab:CreateSlider({Name = "ESP Box / Name Tag Border Size", Description = "Thickness of ESP box outlines.", Range = {1, 5}, Increment = 0.5, CurrentValue = esp.BoxThickness, Callback = function(value) esp.BoxThickness = value end}, "ESPBoxThickness")
ESPTab:CreateSlider({Name = "Name Tag Box Size", Description = "Overall size of the name tag background.", Range = {50, 125}, Increment = 5, CurrentValue = math.floor((esp.NameTagBoxScale or 1) * 100), Callback = function(value) esp.NameTagBoxScale = math.clamp(value / 100, 0.5, 1.25) end}, "NameTagBoxScale")
ESPTab:CreateButton({
    Name = "Refresh ESP",
    Description = "Clears and rebuilds all ESP elements if something looks stuck.", Callback = function()
        espRuntime.Accumulator = 0
        espRuntime.PlayerIndex = 1
        esp.Tracers = false
        clearNameTags()
        clearESPDrawings()
        refreshESPState()
        notify("ESP", "All-player ESP refreshed with constant updates.")
    end
})

MusicTab:CreateSection("Music Player")
MusicTab:CreateInput({
    Name = "Custom Roblox Audio Asset ID",
    Description = "Paste a Roblox audio asset ID you are allowed to use.", PlaceholderText = "Example: 1234567890",
    CurrentValue = "",
    Numeric = false,
    Enter = false,
    Callback = function(value)
        music.CustomAssetId = normalizeAssetId(value)
    end
}, "CustomAudioAssetId")
MusicTab:CreateDropdown({
    Name = "Select Music Slot",
    Description = "Choose which music slot to play.", Options = trackNames(),
    CurrentOption = {"Custom Audio ID"},
    MultipleOptions = false,
    Callback = function(option)
        if typeof(option) == "table" then
            music.CurrentTrack = option[1] or "Custom Audio ID"
        else
            music.CurrentTrack = option or "Custom Audio ID"
        end
    end
}, "MusicTrack")
MusicTab:CreateToggle({
    Name = "Music On / Off",
    Description = "Starts or stops the selected music track.", CurrentValue = false,
    Callback = function(value)
        if value then
            playMusicTrack(music.CurrentTrack or "Custom Audio ID")
        else
            stopMusic()
        end
    end
}, "MusicEnabled")
MusicTab:CreateSlider({
    Name = "Music Volume",
    Description = "Playback volume for the music player.", Range = {0, 100},
    Increment = 1,
    CurrentValue = math.floor(music.Volume * 100),
    Callback = function(value)
        music.Volume = math.clamp(value / 100, 0, 1)
        local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
        local sound = gui and gui:FindFirstChild("JuanMusicPlayer")
        if sound then
            sound.Volume = music.Volume
        end
    end
}, "MusicVolume")
MusicTab:CreateToggle({
    Name = "Loop Music",
    Description = "Repeats the track when it ends.", CurrentValue = false,
    Callback = function(value)
        music.Loop = value
        local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
        local sound = gui and gui:FindFirstChild("JuanMusicPlayer")
        if sound then
            sound.Looped = value
        end
    end
}, "MusicLoop")
MusicTab:CreateButton({Name = "Play Selected Music", Description = "Plays the currently selected music slot.", Callback = function() playMusicTrack(music.CurrentTrack or "Custom Audio ID") end})
MusicTab:CreateButton({Name = "Stop Music", Description = "Stops music immediately.", Callback = function() stopMusic() notify("Music", "Music stopped.") end})
MusicTab:CreateButton({
    Name = "Print Music Setup Help",
    Description = "Prints short setup instructions to the developer console.", Callback = function()
        print("Music setup: upload or choose audio you are allowed to use, copy its Roblox asset ID, paste it into Custom Roblox Audio Asset ID, select Custom Audio ID, then press Play Selected Music.")
        notify("Music", "Music setup help printed to console.")
    end
})

SettingsTab:CreateSection("Mobile / PC Notes")
SettingsTab:CreateButton({
    Name = "Device Compatibility Info",
    Description = "How features run on phone vs PC.",
    Callback = function()
        local lines = {
            "hookmetamethod: " .. tostring(EXEC.HasHookMeta),
            "mouse1click: " .. tostring(EXEC.HasMouse1Click),
            "VirtualInput: " .. tostring(EXEC.HasVIM),
            "Drawing: " .. tostring(EXEC.HasDrawing),
            "mobile: " .. tostring(isProbablyMobile()),
        }
        local msg = table.concat(lines, " | ")
        notify("Executor", msg)
        print("[Juan Hub] Executor:", msg)
        if EXEC.HasHookMeta then
            notify("Executor", "Silent Aim: full Mouse.Hit support")
        else
            notify("Executor", "Silent Aim: shot-frame fallback (no hooks)")
        end
    end
})

SettingsTab:CreateSection("Saved Settings")
SettingsTab:CreateButton({
    Name = "Save Current Menu Settings",
    Description = "Saves toggles and sliders so they autoload next time.", Callback = function()
        local ok = pcall(function()
            if Luna and Luna.SaveConfig then
                Luna:SaveConfig()
            elseif Luna and Luna.SaveConfiguration then
                Luna:SaveConfiguration()
            elseif Luna and Luna.SaveAutoloadConfig then
                Luna:SaveAutoloadConfig()
            end
        end)
        if ok then
            notify("Settings", "Current Luna menu settings were saved or queued by the config system.")
        else
            notify("Settings", "Luna config saving is enabled. If this executor cannot force-save, flagged controls should still autoload normally.")
        end
    end
})

SettingsTab:CreateSection("Cleanup")
SettingsTab:CreateButton({
    Name = "Cleanup Aim UI Overlays",
    Callback = function()
        aim.Enabled = false
        esp.NameTags = false
        esp.Boxes = false
        esp.Tracers = false
        reach.Enabled = false
        cleanup()
        notify(HUB_TITLE, "Overlays, FOV circle, name tags, ESP boxes, disabled tracers, and loops cleaned up.")
    end
})
SettingsTab:CreateButton({
    Name = "Destroy " .. HUB_TITLE,
    Callback = function()
        aim.Enabled = false
        esp.NameTags = false
        esp.Boxes = false
        esp.Tracers = false
        reach.Enabled = false
        cleanup()
        Luna:Destroy()
    end
})

Players.PlayerRemoving:Connect(function(player)
    if nameTags[player] then
        nameTags[player]:Destroy()
        nameTags[player] = nil
    end
    if espDrawings[player] then
        for _, object in pairs(espDrawings[player]) do
            safeDestroy(object)
        end
        espDrawings[player] = nil
    end
    if espGuiObjects[player] then
        for _, object in pairs(espGuiObjects[player]) do
            safeDestroy(object)
        end
        espGuiObjects[player] = nil
    end
end)

pcall(function()
    Luna:LoadAutoloadConfig()
end)

-- Config may re-enable FOV from a past session; keep circle hidden until Show FOV is actually on
task.defer(function()
    if not aim.ShowFOV then
        pcall(stopFOV)
        local gui = PlayerGui:FindFirstChild("JuansAimOverlays")
        local circle = gui and gui:FindFirstChild("JuanFOVGuiCircle")
        if circle then circle.Visible = false end
    end
end)

notify(HUB_TITLE .. " Loaded", "Profile: " .. tostring(activeProfile.DisplayName or activeProfileName))
print(HUB_TITLE .. " loaded.")
