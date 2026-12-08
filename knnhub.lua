-- knn-slay steal an egg | Slay and Steal an Egg | Delta
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local lp = Players.LocalPlayer

local TITLE = "knn-slay steal an egg"
local LOGO_URL = "https://files.catbox.moe/i8ew6o.png"

-- pengaturan tersimpan (nggak ditampilin di UI, ubah di sini kalau perlu)
local DASH_SPEED = 150     -- stud/detik buat tipe Dash
local MOVE_DELAY = 1.5     -- jeda setelah egg pecah sebelum pindah
local HIT_DELAY = 0.15     -- jeda antar pukulan
local NEXT_MODE = 1        -- 1 = egg terdekat, 2 = HP terkecil
local SKIP_STUCK = false   -- true = egg nyangkut 20 detik di-skip

local env = (getgenv and getgenv()) or _G
if env.KNN_SLAY_CLEANUP then pcall(env.KNN_SLAY_CLEANUP) end

local Remote = RS:WaitForChild("Remotes"):WaitForChild("Guardian")
local Folder = workspace:WaitForChild("GameWorld"):WaitForChild("GuardianGrove"):WaitForChild("Eggs")

local ZONES = {
    {id = "All", label = "Semua zone"},
    {id = "Meadow", label = "Meadow · Common"},
    {id = "Sahara", label = "Sahara · Uncommon"},
    {id = "Frost", label = "Frost · Rare"},
    {id = "Clouds", label = "Clouds · Epic"},
    {id = "Lake", label = "Lake · Legendary"},
    {id = "Coral", label = "Coral · Mythic"},
    {id = "Volcanic", label = "Volcanic · Divine"},
    {id = "CherryBlossom", label = "Cherry Blossom · Cosmic"},
    {id = "Space", label = "Space · Secret"},
    {id = "Shroom", label = "Shroom · Celestial"},
    {id = "Paradise", label = "Paradise · Impossible"},
    {id = "Rift", label = "Rift · Abyssal"},
    {id = "Prismatic", label = "Prismatic · Demonic"},
}
local MOVES = {"Dash", "Jalan", "TP", "Diam"}

-- ===== LOGIKA =====
local on, zi, mi = false, 1, 1
local status = "siap"
local target, cooldown, lastAtk, startT = nil, 0, 0, 0
local skip = {}

local function char()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function hpOk(e)
    return e and e.Parent == Folder and (e:GetAttribute("HP") or 0) > 0
end

local function pick(r)
    local best, bv
    for _, e in ipairs(Folder:GetChildren()) do
        if e:IsA("Model") and hpOk(e) and e:GetAttribute("State") == "Idle"
            and not (skip[e] and tick() < skip[e]) then
            if ZONES[zi].id == "All" or e:GetAttribute("ZoneId") == ZONES[zi].id then
                local d = (e:GetPivot().Position - r.Position).Magnitude
                local v = (NEXT_MODE == 1) and d or e:GetAttribute("HP")
                if not bv or v < bv then best, bv = e, v end
            end
        end
    end
    return best
end

local conn = RunService.Heartbeat:Connect(function(dt)
    local r, hum = char()
    if not on or not r or not hum then target = nil return end

    if target and not hpOk(target) then
        target = nil
        cooldown = tick() + MOVE_DELAY
    end

    if not target then
        if tick() < cooldown then
            status = string.format("pecah! tunggu %.1fs", cooldown - tick())
            return
        end
        target = pick(r)
        startT = tick()
        if not target then status = "nggak ada egg di zone ini" return end
    end

    local pos = target:GetPivot().Position
    local hr = target:GetAttribute("HitRadius") or 5
    local goal = pos + Vector3.new(hr + 2, 3, 0)
    local dist = (r.Position - pos).Magnitude
    local mv = MOVES[mi]
    local near = (mv == "Diam") or dist <= hr + 6

    if not near then
        if mv == "Dash" then
            local d = goal - r.Position
            local step = math.min(DASH_SPEED * dt, d.Magnitude)
            r.CFrame = CFrame.new(r.Position + d.Unit * step)
            r.AssemblyLinearVelocity = Vector3.zero
        elseif mv == "Jalan" then
            hum:MoveTo(pos)
        else
            r.CFrame = CFrame.new(goal)
        end
        if SKIP_STUCK and tick() - startT > 20 then
            skip[target] = tick() + 60
            target = nil
            return
        end
        status = mv .. " ke " .. target.Name .. " (" .. math.floor(dist) .. "m)"
        return
    end

    if tick() - lastAtk >= HIT_DELAY then
        lastAtk = tick()
        pcall(function()
            Remote:FireServer("Attack", {At = pos, Eggs = {target}})
        end)
    end
    status = target.Name .. " · " .. tostring(target:GetAttribute("ZoneId"))
        .. "\nHP " .. tostring(target:GetAttribute("HP")) .. "/" .. tostring(target:GetAttribute("MaxHP"))
end)

-- ===== UI =====
local BG = Color3.fromRGB(16, 16, 26)
local PANEL = Color3.fromRGB(28, 28, 42)
local MUTED = Color3.fromRGB(150, 150, 178)
local A1, A2 = Color3.fromRGB(140, 90, 255), Color3.fromRGB(60, 150, 255)
local GREEN, OFFC = Color3.fromRGB(60, 200, 110), Color3.fromRGB(62, 62, 84)

local conns = {}
local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r) c.Parent = o return c end
local function stroke(o, col, th, tr)
    local s = Instance.new("UIStroke") s.Color = col s.Thickness = th s.Transparency = tr or 0 s.Parent = o return s
end
local function grad(o, c1, c2, rot)
    local g = Instance.new("UIGradient") g.Color = ColorSequence.new(c1, c2) g.Rotation = rot or 0 g.Parent = o return g
end

local gui = Instance.new("ScreenGui")
gui.Name = "KnnSlayStealEgg"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")

-- drag (handle menggeser target; tap tanpa geser = onTap)
local function makeDrag(handle, targetFrame, onTap)
    local dragging, moved, startPos, startIn
    handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, moved = true, false
            startPos, startIn = targetFrame.Position, i.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if not moved and onTap then onTap() end
                end
            end)
        end
    end)
    table.insert(conns, UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - startIn
            if d.Magnitude > 6 then moved = true end
            if moved then
                targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                    startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end
    end))
end

-- logo
local logo = Instance.new("TextButton")
logo.Size = UDim2.fromOffset(54, 54)
logo.Position = UDim2.new(0, 12, 0.35, 0)
logo.Text = ""
logo.AutoButtonColor = false
logo.BackgroundColor3 = Color3.new(1, 1, 1)
logo.ZIndex = 10
logo.Parent = gui
corner(logo, 16)
grad(logo, A1, A2, 45)
stroke(logo, Color3.new(1, 1, 1), 1.5, 0.6)

local logoTxt = Instance.new("TextLabel", logo)
logoTxt.Size = UDim2.fromScale(1, 1)
logoTxt.BackgroundTransparency = 1
logoTxt.Text = "knn"
logoTxt.Font = Enum.Font.GothamBlack
logoTxt.TextSize = 18
logoTxt.TextColor3 = Color3.new(1, 1, 1)
logoTxt.ZIndex = 11

local logoImg = Instance.new("ImageLabel", logo)
logoImg.Size = UDim2.fromScale(1, 1)
logoImg.BackgroundTransparency = 1
logoImg.ScaleType = Enum.ScaleType.Crop
logoImg.Visible = false
logoImg.ZIndex = 12
corner(logoImg, 16)

task.spawn(function()
    if not (writefile and getcustomasset and LOGO_URL ~= "") then return end
    pcall(function()
        writefile("knn_slay_logo.png", game:HttpGet(LOGO_URL))
        logoImg.Image = getcustomasset("knn_slay_logo.png")
        logoImg.Visible = true
        logoTxt.Visible = false
    end)
end)

-- window
local win = Instance.new("Frame")
win.Size = UDim2.fromOffset(250, 290)
win.Position = UDim2.new(0, 78, 0.25, 0)
win.BackgroundColor3 = BG
win.ZIndex = 2
win.Visible = false
win.Parent = gui
corner(win, 14)
stroke(win, A1, 1.5, 0.35)
local scale = Instance.new("UIScale", win)

local bar = Instance.new("Frame", win)
bar.Size = UDim2.new(1, 0, 0, 40)
bar.BackgroundColor3 = Color3.new(1, 1, 1)
bar.ZIndex = 3
corner(bar, 14)
grad(bar, A1, A2, 0)
local barFix = Instance.new("Frame", bar) -- nutup sudut bawah bar biar rata
barFix.Size = UDim2.new(1, 0, 0, 14)
barFix.Position = UDim2.new(0, 0, 1, -14)
barFix.BackgroundColor3 = Color3.new(1, 1, 1)
barFix.BorderSizePixel = 0
barFix.ZIndex = 3
grad(barFix, A1, A2, 0)

local dragArea = Instance.new("Frame", bar)
dragArea.Size = UDim2.new(1, -78, 1, 0)
dragArea.BackgroundTransparency = 1
dragArea.Active = true
dragArea.ZIndex = 4

local title = Instance.new("TextLabel", dragArea)
title.Size = UDim2.new(1, -14, 1, 0)
title.Position = UDim2.fromOffset(12, 0)
title.BackgroundTransparency = 1
title.Text = TITLE
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextTruncate = Enum.TextTruncate.AtEnd
title.ZIndex = 5

local function barBtn(text, xOff)
    local b = Instance.new("TextButton", bar)
    b.Size = UDim2.fromOffset(28, 28)
    b.AnchorPoint = Vector2.new(1, 0.5)
    b.Position = UDim2.new(1, xOff, 0.5, 0)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 16
    b.TextColor3 = Color3.new(1, 1, 1)
    b.BackgroundColor3 = Color3.new(0, 0, 0)
    b.BackgroundTransparency = 0.7
    b.ZIndex = 5
    corner(b, 8)
    return b
end
local btnMin = barBtn("–", -42)
local btnClose = barBtn("✕", -8)

local body = Instance.new("ScrollingFrame", win)
body.Position = UDim2.fromOffset(0, 40)
body.Size = UDim2.new(1, 0, 1, -40)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.ScrollBarThickness = 3
body.CanvasSize = UDim2.new()
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.ZIndex = 3
local list = Instance.new("UIListLayout", body)
list.Padding = UDim.new(0, 8)
list.SortOrder = Enum.SortOrder.LayoutOrder
local pad = Instance.new("UIPadding", body)
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 26)
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)

-- row: Auto Break
local rowT = Instance.new("Frame", body)
rowT.Size = UDim2.new(1, 0, 0, 46)
rowT.BackgroundColor3 = PANEL
rowT.LayoutOrder = 1
rowT.ZIndex = 4
corner(rowT, 10)

local lblT = Instance.new("TextLabel", rowT)
lblT.Size = UDim2.new(1, -80, 1, 0)
lblT.Position = UDim2.fromOffset(12, 0)
lblT.BackgroundTransparency = 1
lblT.Text = "Auto Break"
lblT.Font = Enum.Font.GothamBold
lblT.TextSize = 15
lblT.TextColor3 = Color3.new(1, 1, 1)
lblT.TextXAlignment = Enum.TextXAlignment.Left
lblT.ZIndex = 5

local track = Instance.new("Frame", rowT)
track.Size = UDim2.fromOffset(48, 26)
track.AnchorPoint = Vector2.new(1, 0.5)
track.Position = UDim2.new(1, -12, 0.5, 0)
track.BackgroundColor3 = OFFC
track.ZIndex = 5
corner(track, 13)
local knob = Instance.new("Frame", track)
knob.Size = UDim2.fromOffset(20, 20)
knob.Position = UDim2.fromOffset(3, 3)
knob.BackgroundColor3 = Color3.new(1, 1, 1)
knob.ZIndex = 6
corner(knob, 10)

local tglBtn = Instance.new("TextButton", rowT)
tglBtn.Size = UDim2.fromScale(1, 1)
tglBtn.BackgroundTransparency = 1
tglBtn.Text = ""
tglBtn.ZIndex = 7

local function setOn(v)
    on = v
    target, cooldown = nil, 0
    status = v and "mulai..." or "berhenti"
    local ti = TweenInfo.new(0.18, Enum.EasingStyle.Quad)
    TweenService:Create(track, ti, {BackgroundColor3 = v and GREEN or OFFC}):Play()
    TweenService:Create(knob, ti, {Position = v and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)}):Play()
end
tglBtn.MouseButton1Click:Connect(function() setOn(not on) end)

-- row: selector ◀ ▶
local function selector(order, name, count, getLabel, getI, setI)
    local row = Instance.new("Frame", body)
    row.Size = UDim2.new(1, 0, 0, 62)
    row.BackgroundColor3 = PANEL
    row.LayoutOrder = order
    row.ZIndex = 4
    corner(row, 10)

    local nm = Instance.new("TextLabel", row)
    nm.Size = UDim2.new(1, -20, 0, 16)
    nm.Position = UDim2.fromOffset(12, 6)
    nm.BackgroundTransparency = 1
    nm.Text = name
    nm.Font = Enum.Font.GothamBold
    nm.TextSize = 11
    nm.TextColor3 = MUTED
    nm.TextXAlignment = Enum.TextXAlignment.Left
    nm.ZIndex = 5

    local val = Instance.new("TextLabel", row)
    val.Size = UDim2.new(1, -100, 0, 28)
    val.Position = UDim2.fromOffset(50, 26)
    val.BackgroundTransparency = 1
    val.Font = Enum.Font.GothamBold
    val.TextSize = 13
    val.TextColor3 = Color3.new(1, 1, 1)
    val.TextTruncate = Enum.TextTruncate.AtEnd
    val.ZIndex = 5

    local function refresh() val.Text = getLabel(getI()) end
    local function arrow(txt, anchor, posx, delta)
        local b = Instance.new("TextButton", row)
        b.Size = UDim2.fromOffset(34, 28)
        b.AnchorPoint = Vector2.new(anchor, 0)
        b.Position = UDim2.new(anchor, posx, 0, 26)
        b.Text = txt
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.TextColor3 = Color3.new(1, 1, 1)
        b.BackgroundColor3 = BG
        b.ZIndex = 5
        corner(b, 8)
        b.MouseButton1Click:Connect(function()
            setI((getI() - 1 + delta) % count + 1)
            target = nil
            refresh()
        end)
    end
    arrow("◀", 0, 10, -1)
    arrow("▶", 1, -10, 1)
    refresh()
end

selector(2, "ZONE", #ZONES, function(i) return ZONES[i].label end,
    function() return zi end, function(v) zi = v end)
selector(3, "TIPE PINDAH KE EGG", #MOVES, function(i) return MOVES[i] end,
    function() return mi end, function(v) mi = v end)

-- row: status
local rowS = Instance.new("Frame", body)
rowS.Size = UDim2.new(1, 0, 0, 54)
rowS.BackgroundColor3 = PANEL
rowS.LayoutOrder = 4
rowS.ZIndex = 4
corner(rowS, 10)
local st = Instance.new("TextLabel", rowS)
st.Size = UDim2.new(1, -20, 1, -10)
st.Position = UDim2.fromOffset(10, 5)
st.BackgroundTransparency = 1
st.Font = Enum.Font.Code
st.TextSize = 12
st.TextColor3 = Color3.fromRGB(190, 220, 255)
st.TextWrapped = true
st.TextXAlignment = Enum.TextXAlignment.Left
st.TextYAlignment = Enum.TextYAlignment.Top
st.ZIndex = 5
task.spawn(function()
    while gui.Parent do
        st.Text = status
        task.wait(0.25)
    end
end)

-- resize grip
local grip = Instance.new("TextButton", win)
grip.Size = UDim2.fromOffset(26, 26)
grip.AnchorPoint = Vector2.new(1, 1)
grip.Position = UDim2.new(1, -2, 1, -2)
grip.BackgroundTransparency = 1
grip.Text = "◢"
grip.Font = Enum.Font.GothamBold
grip.TextSize = 18
grip.TextColor3 = MUTED
grip.ZIndex = 20

local MINW, MINH, MAXW, MAXH = 210, 200, 480, 480
local resizing, rStart, rSize
grip.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        resizing, rStart, rSize = true, i.Position, win.AbsoluteSize
        i.Changed:Connect(function()
            if i.UserInputState == Enum.UserInputState.End then resizing = false end
        end)
    end
end)
table.insert(conns, UIS.InputChanged:Connect(function(i)
    if resizing and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        local d = i.Position - rStart
        win.Size = UDim2.fromOffset(
            math.clamp(rSize.X + d.X, MINW, MAXW),
            math.clamp(rSize.Y + d.Y, MINH, MAXH))
    end
end))

-- buka / tutup
local open = false
local function setOpen(v)
    open = v
    if v then
        win.Visible = true
        scale.Scale = 0.85
        TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
    else
        local t = TweenService:Create(scale, TweenInfo.new(0.12), {Scale = 0.85})
        t:Play()
        t.Completed:Connect(function() if not open then win.Visible = false end end)
    end
end

makeDrag(logo, logo, function() setOpen(not open) end)
makeDrag(dragArea, win)
btnMin.MouseButton1Click:Connect(function() setOpen(false) end)

local function cleanup()
    on = false
    if conn then conn:Disconnect() end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    gui:Destroy()
end
btnClose.MouseButton1Click:Connect(cleanup)
env.KNN_SLAY_CLEANUP = cleanup

setOpen(true)
