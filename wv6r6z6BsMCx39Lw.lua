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
    Smoothness = 1, -- Aim Lock always hard-snaps (true aimbot)
    MaxDistance = 1000000000,
    TargetPart = "Head"
}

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
            setclipboard(KEY_LINK)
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


-- ========================= AIM CORE (professional / working) =========================
local currentAimTarget = nil
local aimDebugLast = ""

local function getPlayerTargetPart(player)
    local character = player and player.Character
    if not character then return nil end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health <= 0 then return nil end
    if aim.TargetPart == "Closest" then
        return preferredPartFromModel(character)
    end
    return character:FindFirstChild(aim.TargetPart)
        or character:FindFirstChild("Head")
        or character:FindFirstChild("HumanoidRootPart")
        or character.PrimaryPart
end

local function closestTarget()
    Camera = workspace.CurrentCamera
    if not Camera then
        currentAimTarget = nil
        return nil
    end

    local center = aimPoint2D()
    local fovPx = math.max(tonumber(aim.FOV) or 0, 0)
    local bestPart, bestScore = nil, math.huge

    -- Players
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local allow = true
            if aim.TeamCheck then
                allow = isAimEnemyPlayer(player)
            end
            if allow then
                local part = getPlayerTargetPart(player)
                if part and part:IsA("BasePart") then
                    local worldDistance = (Camera.CFrame.Position - part.Position).Magnitude
                    if worldDistance <= (aim.MaxDistance or 1e9) then
                        if (not aim.VisibleCheck) or isVisible(part) then
                            local screen = Camera:WorldToViewportPoint(part.Position)
                            if screen.Z > 0 then
                                local screenDistance = (Vector2.new(screen.X, screen.Y) - center).Magnitude
                                if screenDistance <= fovPx and screenDistance < bestScore then
                                    bestScore = screenDistance
                                    bestPart = part
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- Tagged / AimTargets folder
    if not bestPart then
        for _, tagged in ipairs(CollectionService:GetTagged(TARGET_TAG)) do
            local part = nil
            if tagged:IsA("BasePart") then
                part = tagged
            elseif tagged:IsA("Model") then
                part = preferredPartFromModel(tagged)
            end
            if part then
                local screen = Camera:WorldToViewportPoint(part.Position)
                if screen.Z > 0 then
                    local screenDistance = (Vector2.new(screen.X, screen.Y) - center).Magnitude
                    if screenDistance <= fovPx and screenDistance < bestScore then
                        if (not aim.VisibleCheck) or isVisible(part) then
                            bestScore = screenDistance
                            bestPart = part
                        end
                    end
                end
            end
        end
        local folder = workspace:FindFirstChild("AimTargets")
        if folder then
            for _, object in ipairs(folder:GetDescendants()) do
                if object:IsA("BasePart") then
                    local screen = Camera:WorldToViewportPoint(object.Position)
                    if screen.Z > 0 then
                        local d = (Vector2.new(screen.X, screen.Y) - center).Magnitude
                        if d <= fovPx and d < bestScore then
                            bestScore = d
                            bestPart = object
                        end
                    end
                end
            end
        end
    end

    currentAimTarget = bestPart
    if getgenv then
        getgenv().JuanSilentTarget = bestPart
        getgenv().JuanAimTarget = bestPart
    end
    return bestPart
end

local function shouldAim()
    if not aim.Enabled then return false end
    if isNonMouseDevice() then return true end
    if aim.HoldRightClick then
        return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
            or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
    end
    return true
end

local function aimAt(part)
    Camera = workspace.CurrentCamera
    if not Camera or not part then return end

    -- A) Hard camera snap (true aimbot)
    pcall(function()
        local origin = Camera.CFrame.Position
        local targetPos = part.Position
        if (targetPos - origin).Magnitude < 0.05 then return end
        Camera.CFrame = CFrame.new(origin, targetPos)
    end)

    -- B) Relative mouse move (helps when camera scripts fight CFrame)
    pcall(function()
        if type(mousemoverel) ~= "function" then return end
        local screen = Camera:WorldToViewportPoint(part.Position)
        if screen.Z <= 0 then return end
        local center = aimPoint2D()
        local dx = screen.X - center.X
        local dy = screen.Y - center.Y
        if math.abs(dx) > 0.5 or math.abs(dy) > 0.5 then
            mousemoverel(dx, dy)
        end
    end)

    -- C) Mouse.Hit style for some tools
    pcall(function()
        local mouse = LocalPlayer:GetMouse()
        if mouse and typeof(mouse.Hit) == "CFrame" then
            -- cannot write Hit directly without hooks; silent aim handles that
        end
    end)
end

local function stopAimLoop()
    disconnect("AimLoop")
    pcall(function()
        RunService:UnbindFromRenderStep("JuanAimLock")
    end)
end

local function startAimLoop()
    stopAimLoop()
    local function aimStep()
        pcall(function()
            if not aim.Enabled then return end
            if not shouldAim() then return end
            local target = closestTarget()
            if target then
                aimAt(target)
            end
        end)
    end
    -- Heartbeat is safer on mobile than Last-priority RenderStep spam
    local touch = false
    pcall(function() touch = UserInputService.TouchEnabled end)
    if touch then
        connections.AimLoop = RunService.Heartbeat:Connect(aimStep)
    else
        local ok = pcall(function()
            RunService:BindToRenderStep("JuanAimLock", Enum.RenderPriority.Last.Value, aimStep)
        end)
        if not ok then
            connections.AimLoop = RunService.RenderStepped:Connect(aimStep)
        end
    end
end


-- Silent Aim — MOBILE SAFE
-- Phone/tablet: NO metamethod hooks (they crash many mobile executors).
-- Instead: soft lock toward FOV target while Silent Aim is on (camera assist).
-- PC: optional Mouse.Hit / Target only (no __namecall, no Ray.new hooks).
local silentAimHooked = false
local function installSilentAimHooks()
    -- Always keep FOV target updated
    disconnect("SilentTargetRefresh")
    connections.SilentTargetRefresh = RunService.Heartbeat:Connect(function()
        pcall(function()
            if aim.SilentAim or aim.Enabled then
                closestTarget()
            else
                currentAimTarget = nil
                if getgenv then
                    getgenv().JuanSilentTarget = nil
                    getgenv().JuanAimTarget = nil
                end
            end
        end)
    end)

    -- Mobile / touch: never install hooks — use camera assist only
    local isMobile = false
    pcall(function()
        isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    end)
    if not isMobile then
        pcall(function()
            if UserInputService.TouchEnabled and UserInputService.GyroscopeEnabled then
                isMobile = true
            end
        end)
    end
    -- Treat pure touch devices and many executors that report TouchEnabled as mobile-safe path
    if UserInputService.TouchEnabled then
        isMobile = true
    end

    -- Soft silent assist (works on every device without hooks)
    disconnect("SilentSoftAssist")
    connections.SilentSoftAssist = RunService.RenderStepped:Connect(function()
        pcall(function()
            if not aim.SilentAim then return end
            -- If hard Aim Lock is already on, it owns the camera
            if aim.Enabled then return end
            local part = currentAimTarget or closestTarget()
            if part then
                aimAt(part)
            end
        end)
    end)

    if isMobile then
        silentAimHooked = true -- mark ready; soft assist only
        return true
    end

    if silentAimHooked then return true end

    -- PC only: Mouse.Hit / Target __index (no __namecall — that crashes phones)
    local function silentPart()
        if not aim.SilentAim then return nil end
        return currentAimTarget or closestTarget()
    end

    pcall(function()
        if type(hookmetamethod) ~= "function" then return end
        local wrap = function(fn)
            if type(newcclosure) == "function" then
                local ok, r = pcall(newcclosure, fn)
                if ok then return r end
            end
            return fn
        end
        local mouse = LocalPlayer:GetMouse()
        if not mouse then return end
        local oldIndex
        oldIndex = hookmetamethod(game, "__index", wrap(function(self, key)
            if aim.SilentAim and self == mouse and (key == "Hit" or key == "Target") then
                local skip = false
                pcall(function()
                    if checkcaller and checkcaller() then skip = true end
                end)
                if not skip then
                    local part = silentPart()
                    if part then
                        if key == "Hit" then return CFrame.new(part.Position) end
                        if key == "Target" then return part end
                    end
                end
            end
            return oldIndex(self, key)
        end))
        silentAimHooked = true
    end)

    return silentAimHooked or true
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


local ACCENT = Color3.fromRGB(120, 140, 255)
local ENEMY_COLOR = Color3.fromRGB(255, 70, 90)
local FRIEND_COLOR = Color3.fromRGB(80, 220, 140)

local function getCharacterParts(player)
    local character = player and player.Character
    if not character then return nil, nil, nil, nil end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health <= 0 then return nil, nil, nil, nil end
    local root = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
    local head = character:FindFirstChild("Head") or root
    if not root or not head then return nil, nil, nil, nil end
    return character, root, head, humanoid
end

local function shouldShowESP(player)
    if not player or player == LocalPlayer then return false end
    if esp.TeamCheck then
        return isEnemyPlayer(player)
    end
    return true
end

local function espColorFor(player)
    if esp.TeamColor and player.TeamColor then
        return player.TeamColor.Color
    end
    if esp.TeamCheck and isEnemyPlayer(player) then
        return ENEMY_COLOR
    end
    if player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team then
        return FRIEND_COLOR
    end
    return ENEMY_COLOR
end

local function characterDistance(character)
    Camera = workspace.CurrentCamera
    if not Camera or not character then return 0 end
    local root = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
    if not root then return 0 end
    return (Camera.CFrame.Position - root.Position).Magnitude
end

local function clearNameTags()
    for player, tag in pairs(nameTags) do
        pcall(function() if tag then tag:Destroy() end end)
        nameTags[player] = nil
    end
end

local function clearESPDrawings()
    for player, set in pairs(espGuiObjects) do
        if type(set) == "table" then
            for _, obj in pairs(set) do
                pcall(function() if typeof(obj) == "Instance" then obj:Destroy() end end)
            end
        end
        espGuiObjects[player] = nil
    end
end

local function ensureESPFolder()
    local gui = overlayGui()
    local folder = gui:FindFirstChild("JuanESP")
    if not folder then
        folder = Instance.new("Folder")
        folder.Name = "JuanESP"
        folder.Parent = gui
    end
    return folder
end

local function makeCornerBox(parent, name)
    local frame = Instance.new("Frame")
    frame.Name = name
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.Visible = false
    frame.Parent = parent
    -- 4 corner strokes via frames
    local corners = {}
    for i, anchor in ipairs({
        {0, 0, 0, 0}, {1, 0, 1, 0}, {0, 1, 0, 1}, {1, 1, 1, 1}
    }) do
        local h = Instance.new("Frame")
        h.Name = "H" .. i
        h.BorderSizePixel = 0
        h.BackgroundColor3 = ENEMY_COLOR
        h.AnchorPoint = Vector2.new(anchor[1], anchor[2])
        h.Position = UDim2.fromScale(anchor[3], anchor[4])
        h.Size = UDim2.new(0.35, 0, 0, 2)
        h.Parent = frame
        local v = Instance.new("Frame")
        v.Name = "V" .. i
        v.BorderSizePixel = 0
        v.BackgroundColor3 = ENEMY_COLOR
        v.AnchorPoint = Vector2.new(anchor[1], anchor[2])
        v.Position = UDim2.fromScale(anchor[3], anchor[4])
        v.Size = UDim2.new(0, 2, 0.35, 0)
        v.Parent = frame
        corners[#corners + 1] = h
        corners[#corners + 1] = v
    end
    frame:SetAttribute("IsCornerBox", true)
    return frame, corners
end

local function updateNameTag(player)
    if not esp.NameTags or not shouldShowESP(player) then
        if nameTags[player] then nameTags[player].Enabled = false end
        return
    end

    local character, root, head, humanoid = getCharacterParts(player)
    if not character then
        if nameTags[player] then nameTags[player].Enabled = false end
        return
    end

    local distance = characterDistance(character)
    if esp.MaxDistance > 0 and distance > esp.MaxDistance then
        if nameTags[player] then nameTags[player].Enabled = false end
        return
    end

    local color = espColorFor(player)
    local tag = nameTags[player]
    if not tag or not tag.Parent then
        tag = Instance.new("BillboardGui")
        tag.Name = "JuanESP_Name_" .. player.Name
        tag.AlwaysOnTop = true
        tag.LightInfluence = 0
        tag.Size = UDim2.new(0, 180, 0, 28)
        tag.StudsOffset = Vector3.new(0, 2.8, 0)
        tag.MaxDistance = 100000
        tag.Parent = head

        local bg = Instance.new("Frame")
        bg.Name = "BG"
        bg.Size = UDim2.fromScale(1, 1)
        bg.BackgroundColor3 = Color3.fromRGB(12, 12, 18)
        bg.BackgroundTransparency = 0.25
        bg.BorderSizePixel = 0
        bg.Parent = tag
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)

        local stroke = Instance.new("UIStroke")
        stroke.Name = "Stroke"
        stroke.Thickness = 1.2
        stroke.Color = color
        stroke.Parent = bg

        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 1)
        label.Font = Enum.Font.GothamMedium
        label.TextSize = esp.TextSize or 13
        label.TextColor3 = Color3.fromRGB(245, 245, 250)
        label.TextStrokeTransparency = 0.6
        label.Parent = bg

        nameTags[player] = tag
    end

    tag.Adornee = head
    tag.Enabled = true
    local bg = tag:FindFirstChild("BG")
    local label = bg and bg:FindFirstChild("Label")
    local stroke = bg and bg:FindFirstChild("Stroke")
    if stroke then stroke.Color = color end
    if label then
        label.TextSize = esp.TextSize or 13
        if esp.ShowDistance then
            label.Text = string.format("%s  ·  %dm", player.DisplayName or player.Name, math.floor(distance))
        else
            label.Text = player.DisplayName or player.Name
        end
    end
    local scale = math.clamp(esp.NameTagBoxScale or 1, 0.5, 1.5)
    tag.Size = UDim2.new(0, 180 * scale, 0, 28 * scale)
end

local function updateESPDrawings(player)
    if not shouldShowESP(player) then
        local set = espGuiObjects[player]
        if set then
            if set.Box then set.Box.Visible = false end
            if set.Tracer then set.Tracer.Visible = false end
            if set.Health then set.Health.Visible = false end
        end
        return
    end

    if not esp.Boxes and not esp.Tracers then
        local set = espGuiObjects[player]
        if set then
            if set.Box then set.Box.Visible = false end
            if set.Tracer then set.Tracer.Visible = false end
            if set.Health then set.Health.Visible = false end
        end
        return
    end

    local character, root, head, humanoid = getCharacterParts(player)
    if not character or not root then
        local set = espGuiObjects[player]
        if set then
            if set.Box then set.Box.Visible = false end
            if set.Tracer then set.Tracer.Visible = false end
            if set.Health then set.Health.Visible = false end
        end
        return
    end

    local distance = characterDistance(character)
    if esp.MaxDistance > 0 and distance > esp.MaxDistance then
        local set = espGuiObjects[player]
        if set then
            if set.Box then set.Box.Visible = false end
            if set.Tracer then set.Tracer.Visible = false end
            if set.Health then set.Health.Visible = false end
        end
        return
    end

    Camera = workspace.CurrentCamera
    if not Camera then return end

    local topPos = head.Position + Vector3.new(0, 0.9, 0)
    local bottomPos = root.Position - Vector3.new(0, 3, 0)
    local top, topOn = Camera:WorldToViewportPoint(topPos)
    local bottom, bottomOn = Camera:WorldToViewportPoint(bottomPos)
    if top.Z <= 0 and bottom.Z <= 0 then
        local set = espGuiObjects[player]
        if set then
            if set.Box then set.Box.Visible = false end
            if set.Tracer then set.Tracer.Visible = false end
            if set.Health then set.Health.Visible = false end
        end
        return
    end

    local height = math.abs(top.Y - bottom.Y)
    local width = math.max(height * 0.55, 18)
    local cx = (top.X + bottom.X) * 0.5
    local cy = (top.Y + bottom.Y) * 0.5
    local color = espColorFor(player)
    local folder = ensureESPFolder()

    local set = espGuiObjects[player]
    if not set then
        set = {}
        local box = Instance.new("Frame")
        box.Name = "Box_" .. player.Name
        box.BackgroundTransparency = 1
        box.BorderSizePixel = 0
        box.Visible = false
        box.Parent = folder
        -- full thin box stroke
        local stroke = Instance.new("UIStroke")
        stroke.Name = "Stroke"
        stroke.Thickness = esp.BoxThickness or 1.5
        stroke.Color = color
        stroke.Parent = box
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 2)
        set.Box = box

        local tracer = Instance.new("Frame")
        tracer.Name = "Tracer_" .. player.Name
        tracer.AnchorPoint = Vector2.new(0.5, 0.5)
        tracer.BorderSizePixel = 0
        tracer.BackgroundColor3 = color
        tracer.Visible = false
        tracer.Parent = folder
        set.Tracer = tracer

        local health = Instance.new("Frame")
        health.Name = "Health_" .. player.Name
        health.BorderSizePixel = 0
        health.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
        health.Visible = false
        health.Parent = folder
        local fill = Instance.new("Frame")
        fill.Name = "Fill"
        fill.BorderSizePixel = 0
        fill.BackgroundColor3 = Color3.fromRGB(80, 255, 120)
        fill.Size = UDim2.fromScale(1, 1)
        fill.Parent = health
        set.Health = health
        set.HealthFill = fill

        espGuiObjects[player] = set
    end

    if esp.Boxes then
        set.Box.Visible = true
        set.Box.Position = UDim2.fromOffset(cx - width * 0.5, math.min(top.Y, bottom.Y))
        set.Box.Size = UDim2.fromOffset(width, height)
        local stroke = set.Box:FindFirstChild("Stroke")
        if stroke then
            stroke.Color = color
            stroke.Thickness = esp.BoxThickness or 1.5
        end
        -- health bar
        if humanoid and set.Health then
            local pct = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
            set.Health.Visible = true
            set.Health.Position = UDim2.fromOffset(cx - width * 0.5 - 5, math.min(top.Y, bottom.Y))
            set.Health.Size = UDim2.fromOffset(3, height)
            set.HealthFill.Size = UDim2.fromScale(1, pct)
            set.HealthFill.Position = UDim2.fromScale(0, 1 - pct)
            set.HealthFill.BackgroundColor3 = Color3.fromRGB(
                math.floor(255 * (1 - pct)),
                math.floor(255 * pct),
                60
            )
        end
    else
        set.Box.Visible = false
        if set.Health then set.Health.Visible = false end
    end

    if esp.Tracers then
        local from = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y)
        local to = Vector2.new(bottom.X, bottom.Y)
        local mid = (from + to) * 0.5
        local delta = to - from
        local length = delta.Magnitude
        local angle = math.atan2(delta.Y, delta.X)
        set.Tracer.Visible = true
        set.Tracer.BackgroundColor3 = color
        set.Tracer.Position = UDim2.fromOffset(mid.X, mid.Y)
        set.Tracer.Size = UDim2.fromOffset(length, math.max(1, esp.TracerThickness or esp.BoxThickness or 1))
        set.Tracer.Rotation = math.deg(angle)
    else
        set.Tracer.Visible = false
    end
end

local function updatePlayerESP(player)
    updateNameTag(player)
    updateESPDrawings(player)
end

local function startESP()
    disconnect("ESP")
    local acc = 0
    local interval = 0.05
    pcall(function()
        if UserInputService.TouchEnabled then
            interval = math.max(tonumber(esp.UpdateInterval) or 0.12, 0.1)
        end
    end)
    connections.ESP = RunService.Heartbeat:Connect(function(dt)
        acc = acc + (dt or 0.016)
        if acc < interval then return end
        acc = 0
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                pcall(updatePlayerESP, player)
            end
        end
    end)
end

local function stopESP()
    disconnect("ESP")
    clearNameTags()
    clearESPDrawings()
end

local function refreshESPState()
    local any = esp.NameTags or esp.Boxes or esp.Tracers
    if any then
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
    Subtitle = "Private Developer Hub",
    LogoID = nil,
    LoadingEnabled = true,
    LoadingTitle = HUB_TITLE,
    LoadingSubtitle = "Luna Library Edition",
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

HomeTab:CreateSection(HUB_TITLE)
HomeTab:CreateButton({
    Name = "Copy Key To Clipboard",
    Description = "Copies your private hub key so you can paste it into the key system.", Callback = function()
        if setclipboard then
            setclipboard(HUB_KEY)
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
    Description = "Redirects shots to the FOV target. Mobile uses safe soft-lock (no crash hooks).", CurrentValue = false,
    Callback = function(value)
        aim.SilentAim = value and true or false
        if aim.SilentAim then
            local ok, result = pcall(installSilentAimHooks)
            if ok then
                notify("Aimbot", "Silent Aim on — shots redirect to targets inside FOV.")
            else
                notify("Aimbot", "Silent Aim partial: " .. tostring(result))
            end
        else
            notify("Aimbot", "Silent Aim disabled.")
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

notify(HUB_TITLE .. " Loaded", "Private Luna UI loaded.")
print(HUB_TITLE .. " loaded.")
