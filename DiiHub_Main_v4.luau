-- DiiUi HUB | safe-run wrapper (V4.0)
-- Kalau ada error di executor mana pun, pesan error ditampilkan di layar + console (F9),
-- jadi gampang di-screenshot dan dilaporkan ke owner.
local __DiiUiOk, __DiiUiErr = xpcall(function()
--==================================================
-- DiiUi HUB V2 | REAL EXECUTOR
-- Client-side GUI and visual utilities
--==================================================

--==================================================
-- AUTO SAVE: pengaturan tersimpan otomatis ke file DiiUi_Settings.json (butuh writefile/readfile)
-- Disimpan di `shared` supaya tidak menambah variabel local di level atas.
--==================================================
shared.DiiUiPersist = (function()
    local HttpService = game:GetService("HttpService")
    local FILE = "DiiUi_Settings.json"
    local P = {Reg = {}, Replaying = false}
    local D = {enabled = true, restoreActions = false, toggles = {}, sliders = {}, anim = {}, favs = {}, sets = {}}
    P.Data = D
    -- aksi sesaat: baru dipulihkan kalau "Pulihkan juga aksi" dinyalakan
    local ACTION_KEYS = {"FLY", "Tornado Spin", "Gravity 0", "Auto Aim", "Auto Parry"}

    local canIO = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    P.CanSave = canIO

    if canIO then
        pcall(function()
            if isfile(FILE) then
                local t = HttpService:JSONDecode(readfile(FILE))
                if type(t) == "table" then
                    for k, v in pairs(t) do D[k] = v end
                end
            end
        end)
    end
    if type(D.toggles) ~= "table" then D.toggles = {} end
    if type(D.sliders) ~= "table" then D.sliders = {} end
    if type(D.anim) ~= "table" then D.anim = {} end
    if type(D.favs) ~= "table" then D.favs = {} end
    if type(D.sets) ~= "table" then D.sets = {} end

    local pending = false
    function P.Save(now)
        if not canIO then return end
        local function write()
            pending = false
            pcall(function() writefile(FILE, HttpService:JSONEncode(D)) end)
        end
        if now then write() return end
        if pending then return end
        pending = true
        task.delay(0.6, write)
    end

    local function on() return D.enabled and not P.Replaying end
    function P.Toggle(key, state)
        if not on() then return end
        D.toggles[key] = state and true or false
        P.Save()
    end
    function P.Slider(key, v)
        if not on() then return end
        D.sliders[key] = v
        P.Save()
    end
    function P.SetPreset(name)
        if not D.enabled then return end
        D.preset = (name ~= "Reset") and name or nil
        P.Save()
    end
    function P.SetPack(name)
        if not on() then return end
        D.pack, D.anim = name, {}
        P.Save()
    end
    function P.SetAnim(cat, id)
        if not on() then return end
        D.anim[cat] = id
        P.Save()
    end
    -- DAFTAR ANIMASI TERSIMPAN (banyak): otomatis bertambah tiap animasi katalog dipakai
    local MAX_FAVS = 300
    function P.AddFav(cat, id, name)
        if not D.enabled or P.Replaying then return false end
        id = tonumber(id)
        if not id then return false end
        for _, f in ipairs(D.favs) do
            if f.cat == cat and tonumber(f.id) == id then return false end
        end
        D.favs[#D.favs + 1] = {cat = cat, id = id, name = tostring(name or id)}
        while #D.favs > MAX_FAVS do table.remove(D.favs, 1) end
        P.Save()
        return true
    end
    function P.DelFav(cat, id)
        for i, f in ipairs(D.favs) do
            if f.cat == cat and tonumber(f.id) == tonumber(id) then
                table.remove(D.favs, i)
                P.Save()
                return true
            end
        end
        return false
    end
    -- SET ANIMASI BERNAMA: simpan kombinasi animasi yang sedang dipakai dengan nama bebas
    function P.AddSet(name)
        local anim = {}
        for k, v in pairs(D.anim) do anim[k] = v end
        if not D.pack and next(anim) == nil then return false, "empty" end
        local set = {name = name, pack = D.pack, anim = anim}
        for i, x in ipairs(D.sets) do
            if x.name == name then D.sets[i] = set P.Save() return true end
        end
        D.sets[#D.sets + 1] = set
        P.Save()
        return true
    end
    function P.DelSet(name)
        for i, x in ipairs(D.sets) do
            if x.name == name then table.remove(D.sets, i) P.Save() return true end
        end
        return false
    end
    function P.ClearFavs()
        D.favs = {}
        P.Save(true)
    end
    function P.ClearAnim()
        if not on() then return end
        D.pack, D.anim = nil, {}
        P.Save()
    end
    function P.ClearAll()
        D.toggles, D.sliders, D.anim = {}, {}, {}
        D.preset, D.pack = nil, nil
        P.Save(true)
    end

    -- dipanggil setelah tab-tab pengaturan dirender sekali (supaya semua callback terdaftar)
    function P.Replay()
        if not D.enabled then return end
        P.Replaying = true
        for key, v in pairs(D.sliders) do
            local fn = P.Reg["s:" .. key]
            if fn then pcall(fn, v) end
        end
        for key, want in pairs(D.toggles) do
            local r = P.Reg["t:" .. key]
            if r then
                local isAction = false
                for _, a in ipairs(ACTION_KEYS) do
                    if key:find(a, 1, true) then isAction = true break end
                end
                if (not isAction or D.restoreActions) and want ~= r.get() then
                    pcall(r.set)
                end
            end
        end
        P.Replaying = false
    end
    return P
end)()

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
if not LP then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LP = Players.LocalPlayer
end

--====================================
-- DiiUi HUB | WHITELIST USERNAME
-- Hanya username di daftar ini yang boleh memakai script.
-- Kalau username TIDAK ada di daftar, pemain langsung di-kick dari map.
--
-- CARA MENAMBAH USER:
--   Tambah satu baris baru berisi username Roblox (huruf besar/kecil bebas),
--   pisahkan dengan koma. Contoh:
--       "UsernameTeman1",
--       "UsernameTeman2",
-- Opsional: tambah UserId di AllowedUserIds (lebih aman kalau username bisa diganti).
--====================================
local AllowedUsernames = {
    "Bapex1708",
    "Celvin_tin",
    "Hantu_belau2",
    "adefabian7",
    "rridho_66",
    "nasss_TH",
    "bbymloo",
    "ell4voraa",
    "budakkaseppp",
    "flesss377",
    "haushh42",
    "AYELxzy978",
    "junvy7",
}

local AllowedUserIds = {
    -- 123456789,
}

local KICK_MESSAGE = "DiiUi HUB: username kamu belum terdaftar. Hubungi owner untuk didaftarkan."

local function hasAccess(player)
    local wanted = string.lower(player.Name)
    for _, name in ipairs(AllowedUsernames) do
        if string.lower((string.gsub(tostring(name), "%s+", ""))) == wanted then
            return true
        end
    end
    for _, id in ipairs(AllowedUserIds) do
        if id == player.UserId then
            return true
        end
    end
    return false
end

if not hasAccess(LP) then
    warn("[DiiUi HUB] ACCESS DENIED: " .. LP.Name .. " tidak terdaftar.")
    LP:Kick(KICK_MESSAGE)
    return
end

print("[DiiUi HUB] ACCESS GRANTED: " .. LP.Name)
local PG = LP:FindFirstChildOfClass("PlayerGui") or LP:WaitForChild("PlayerGui", 15)
local Camera = workspace.CurrentCamera or workspace:GetPropertyChangedSignal("CurrentCamera"):Wait() and workspace.CurrentCamera

-- REMOVE OLD GUI
do
    local places = {PG}
    pcall(function() table.insert(places, game:GetService("CoreGui")) end)
    pcall(function() if gethui then table.insert(places, gethui()) end end)
    for _, place in ipairs(places) do
        pcall(function()
            local old = place and place:FindFirstChild("DiiUiHUB")
            if old then old:Destroy() end
        end)
    end
end

-- COLORS
local PURPLE = Color3.fromRGB(145, 70, 255)
local DARK = Color3.fromRGB(17, 14, 27)
local PANEL = Color3.fromRGB(27, 22, 41)
local WHITE = Color3.fromRGB(240, 235, 255)
local GREY = Color3.fromRGB(160, 150, 180)

-- GUI
local Gui = Instance.new("ScreenGui")
Gui.Name = "DiiUiHUB"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = false
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
-- Pasang GUI: coba gethui / CoreGui dulu (aman di banyak executor), kalau gagal pakai PlayerGui
do
    local mounted = false
    pcall(function()
        if gethui then
            Gui.Parent = gethui()
        elseif syn and syn.protect_gui then
            syn.protect_gui(Gui)
            Gui.Parent = game:GetService("CoreGui")
        else
            Gui.Parent = game:GetService("CoreGui")
        end
        mounted = Gui.Parent ~= nil
    end)
    if not mounted and PG then
        Gui.Parent = PG
    end
end

local Main = Instance.new("Frame")
Main.Name = "Main"
local vp = Camera.ViewportSize
local compact = vp.X < 700
local mainW = math.min(650, vp.X - 30)
local mainH = math.min(420, vp.Y - 40)
local sideW = compact and 112 or 145
Main.Size = UDim2.fromOffset(mainW, mainH)
Main.Position = UDim2.new(0.5, -mainW / 2, 0.5, -mainH / 2)
Main.BackgroundColor3 = DARK
Main.BorderSizePixel = 0
Main.Active = true -- sink input: tap di menu TIDAK tembus ke game / tool
Main.Parent = Gui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = Main

local Stroke = Instance.new("UIStroke")
Stroke.Color = PURPLE
Stroke.Thickness = 1.5
Stroke.Parent = Main

-- TOP BAR
local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 48)
Top.BackgroundColor3 = PANEL
Top.BorderSizePixel = 0
Top.Active = true
Top.Parent = Main

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 12)
TopCorner.Parent = Top

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -110, 1, 0)
Title.Position = UDim2.fromOffset(15, 0)
Title.BackgroundTransparency = 1
Title.Text = "✨ DiiUi HUB"
Title.TextColor3 = WHITE
Title.Font = Enum.Font.GothamBold
Title.TextSize = 19
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Top

local function topButton(txt, x)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(35, 30)
    b.Position = UDim2.new(1, x, 0, 9)
    b.BackgroundColor3 = PURPLE
    b.Text = txt
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 16
    b.Parent = Top
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    return b
end

local MinButton = topButton("-", -82)
local CloseButton = topButton("❌", -42)

--====================================
-- DiiUi HUB: DRAG (semua jendela & tombol mini bisa digeser)
--====================================
local function makeDraggable(handle, target, onTap)
    handle.Active = true
    local dragging, dragInput, dragStart, startUI, startAbs, moved = false, nil, nil, nil, nil, false

    handle.InputBegan:Connect(function(input)
        if shared.DiiUiAnimBusy then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragInput = input
            dragStart = input.Position
            startUI = target.Position
            startAbs = target.AbsolutePosition
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if onTap and not moved then onTap() end
                end
            end)
        end
    end)

    UIS.InputChanged:Connect(function(input)
        if not dragging then return end
        local isMine = input == dragInput
            or (input.UserInputType == Enum.UserInputType.MouseMovement
                and dragInput.UserInputType == Enum.UserInputType.MouseButton1)
        if not isMine then return end
        local d = input.Position - dragStart
        if d.Magnitude > 6 then moved = true end
        if not moved then return end
        -- jaga agar tidak keluar layar
        local lo = Gui.AbsolutePosition
        local hi = lo + Gui.AbsoluteSize - target.AbsoluteSize
        local want = Vector2.new(startAbs.X + d.X, startAbs.Y + d.Y)
        local clamped = Vector2.new(
            math.clamp(want.X, lo.X, math.max(lo.X, hi.X)),
            math.clamp(want.Y, lo.Y, math.max(lo.Y, hi.Y))
        )
        local fix = clamped - startAbs
        target.Position = UDim2.new(
            startUI.X.Scale, startUI.X.Offset + fix.X,
            startUI.Y.Scale, startUI.Y.Offset + fix.Y
        )
    end)
end

makeDraggable(Top, Main)
makeDraggable(Title, Main)

-- MINIMIZE TO SMALL BUTTON (bisa digeser, ketuk untuk membuka)
-- LOGO (foto DiiHub) untuk tombol mini
-- Opsional: upload fotonya ke Roblox lalu isi LOGO_ASSET_ID dengan angkanya.
local miniButton
do
local LOGO_ASSET_ID = nil
local LOGO_B64 = table.concat({
    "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",
    "2D8249a1Oc5NSUqRyX//2Q=="
})

local B64CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64MAP = {}
for i = 1, #B64CHARS do B64MAP[string.byte(B64CHARS, i)] = i - 1 end
local function b64decode(data)
    local chunk, n, buf, bits = {}, 0, 0, 0
    for i = 1, #data do
        local v = B64MAP[string.byte(data, i)]
        if v then
            buf = buf * 64 + v
            bits = bits + (6)
            if bits >= 8 then
                bits = bits - (8)
                local p = 2 ^ bits
                n = n + (1)
                chunk[n] = string.char(math.floor(buf / p) % 256)
                buf = buf % p
            end
        end
    end
    return table.concat(chunk)
end

local function resolveLogo()
    if LOGO_ASSET_ID then return "rbxassetid://" .. tostring(LOGO_ASSET_ID) end
    local ok, res = pcall(function()
        local wf = writefile
        local gca = getcustomasset or getsynasset
        if not (wf and gca) then return nil end
        local name = "DiiUi_logo_v1.jpg"
        if not (isfile and isfile(name)) then wf(name, b64decode(LOGO_B64)) end
        return gca(name)
    end)
    if ok and res and res ~= "" then return res end
    return nil
end

miniButton = Instance.new("ImageButton")
miniButton.Name = "DiiUiMini"
miniButton.Size = UDim2.fromOffset(42, 42)
miniButton.Position = UDim2.new(0, 12, 0.4, 0)
miniButton.BackgroundColor3 = Color3.fromRGB(30, 10, 25)
miniButton.AutoButtonColor = false
miniButton.ScaleType = Enum.ScaleType.Crop
miniButton.Visible = false
miniButton.ZIndex = 5
local logoImage = resolveLogo()
if logoImage then
    miniButton.Image = logoImage
else
    local fallback = Instance.new("TextLabel")
    fallback.Size = UDim2.fromScale(1, 1)
    fallback.BackgroundTransparency = 1
    fallback.Text = "✨"
    fallback.TextColor3 = Color3.fromRGB(255, 90, 160)
    fallback.Font = Enum.Font.GothamBold
    fallback.TextSize = 20
    fallback.ZIndex = 6
    fallback.Parent = miniButton
end
miniButton.Parent = Gui
Instance.new("UICorner", miniButton).CornerRadius = UDim.new(1, 0)
local miniStroke = Instance.new("UIStroke")
miniStroke.Color = Color3.fromRGB(255, 60, 140)
miniStroke.Thickness = 1.5
miniStroke.Parent = miniButton
end -- do logo

-- HOLOGRAM: animasi buka / perkecil menu (skala dari tengah + kilatan cyan + garis scan)
-- AnchorPoint TIDAK diubah; posisi dikompensasi tiap frame lalu dikembalikan persis ke posisi awal,
-- jadi menu tidak bisa melenceng. Menggeser menu dikunci selama animasi (< 0.5 detik).
do
    local RS = game:GetService("RunService")
    local HOLO = Color3.fromRGB(80, 235, 255)
    local scale = Instance.new("UIScale")
    scale.Name = "HoloScale"
    scale.Parent = Main
    local flash = Instance.new("Frame")
    flash.Name = "HoloFlash"
    flash.Size = UDim2.fromScale(1, 1)
    flash.BackgroundColor3 = HOLO
    flash.BackgroundTransparency = 1
    flash.BorderSizePixel = 0
    flash.Active = false
    flash.ZIndex = 200
    flash.Parent = Main
    Instance.new("UICorner", flash).CornerRadius = UDim.new(0, 12)
    local scan = Instance.new("Frame")
    scan.Name = "HoloScan"
    scan.Size = UDim2.new(1, 0, 0, 3)
    scan.BackgroundColor3 = HOLO
    scan.BackgroundTransparency = 1
    scan.BorderSizePixel = 0
    scan.Active = false
    scan.ZIndex = 201
    scan.Parent = Main
    local origStroke = Stroke.Color
    local token, state, base = 0, "open", nil

    local function setScale(sc)
        sc = math.max(0.01, sc)
        scale.Scale = sc
        if base then
            local sz = Main.Size
            Main.Position = UDim2.new(base.X.Scale, base.X.Offset + (1 - sc) * sz.X.Offset / 2,
                base.Y.Scale, base.Y.Offset + (1 - sc) * sz.Y.Offset / 2)
        end
    end
    local function settle() -- kembalikan semuanya ke kondisi normal
        token = token + 1
        if base then Main.Position = base base = nil end
        scale.Scale = 1
        flash.BackgroundTransparency = 1
        scan.BackgroundTransparency = 1
        Stroke.Color = origStroke
        shared.DiiUiAnimBusy = false
    end
    local function easeOutBack(x) local c1 = 1.70158 local c3 = c1 + 1 return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2 end
    local function easeInBack(x) local c1 = 1.70158 local c3 = c1 + 1 return c3 * x ^ 3 - c1 * x ^ 2 end

    local function animate(dur, s0, s1, ease, f0, f1, scanDown, onDone)
        settle()
        local my = token
        base = Main.Position
        shared.DiiUiAnimBusy = true
        Stroke.Color = HOLO
        setScale(s0)
        flash.BackgroundTransparency = f0
        local t0 = os.clock()
        local conn
        conn = RS.RenderStepped:Connect(function()
            if token ~= my then conn:Disconnect() return end
            local x = math.clamp((os.clock() - t0) / dur, 0, 1)
            setScale(s0 + (s1 - s0) * ease(x))
            flash.BackgroundTransparency = f0 + (f1 - f0) * x
            local y = scanDown and x or (1 - x)
            scan.Position = UDim2.new(0, 0, y, -3 * y)
            scan.BackgroundTransparency = 0.1 + 0.9 * math.clamp((x - 0.8) / 0.2, 0, 1)
            if x >= 1 then
                conn:Disconnect()
                onDone()
            end
        end)
    end

    local function openMenu()
        if state == "open" or state == "opening" then return end
        state = "opening"
        miniButton.Visible = false
        animate(0.4, 0.2, 1, easeOutBack, 0.55, 1, true, function()
            settle()
            state = "open"
        end)
        Main.Visible = true
    end

    local function closeMenu()
        if state == "closed" or state == "closing" then return end
        state = "closing"
        animate(0.3, 1, 0.05, easeInBack, 1, 0.45, false, function()
            Main.Visible = false
            settle()
            state = "closed"
            miniButton.Visible = true
            local ms = miniButton:FindFirstChild("HoloScale")
            if not ms then
                ms = Instance.new("UIScale")
                ms.Name = "HoloScale"
                ms.Parent = miniButton
            end
            ms.Scale = 0.2
            TweenService:Create(ms, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
        end)
    end

    shared.DiiUiAnim = {Open = openMenu, Close = closeMenu}

    makeDraggable(miniButton, miniButton, function()
        task.defer(openMenu)
    end)

    -- KEYBOARD M: SHOW / HIDE MENU
    UIS.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed or UIS:GetFocusedTextBox() then
            return
        end
        if input.KeyCode == Enum.KeyCode.M then
            if state == "closed" or state == "closing" then
                openMenu()
            else
                closeMenu()
            end
        end
    end)

    MinButton.MouseButton1Click:Connect(closeMenu)
end

-- CLOSE GUI
CloseButton.MouseButton1Click:Connect(function()
    Gui:Destroy()
end)

-- SIDEBAR (bisa di-scroll agar muat di HP)
local Side = Instance.new("ScrollingFrame")
Side.Position = UDim2.fromOffset(8, 56)
Side.Size = UDim2.new(0, sideW, 1, -64)
Side.BackgroundColor3 = PANEL
Side.BorderSizePixel = 0
Side.ScrollBarThickness = 3
Side.ScrollBarImageColor3 = PURPLE
Side.CanvasSize = UDim2.new()
Side.Active = true
Side.AutomaticCanvasSize = Enum.AutomaticSize.Y
Side.Parent = Main
Instance.new("UICorner", Side).CornerRadius = UDim.new(0, 9)

local SideList = Instance.new("UIListLayout")
SideList.Padding = UDim.new(0, 6)
SideList.HorizontalAlignment = Enum.HorizontalAlignment.Center
SideList.SortOrder = Enum.SortOrder.LayoutOrder
SideList.Parent = Side

local SidePad = Instance.new("UIPadding")
SidePad.PaddingTop = UDim.new(0, 8)
SidePad.PaddingBottom = UDim.new(0, 8)
SidePad.Parent = Side

-- CONTENT
local Content = Instance.new("ScrollingFrame")
Content.Position = UDim2.fromOffset(sideW + 16, 56)
Content.Size = UDim2.new(1, -(sideW + 24), 1, -64)
Content.BackgroundColor3 = PANEL
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 4
Content.ScrollBarImageColor3 = PURPLE
Content.CanvasSize = UDim2.new()
Content.Active = true
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.Parent = Main
Instance.new("UICorner", Content).CornerRadius = UDim.new(0, 9)

local ContentList = Instance.new("UIListLayout")
ContentList.Padding = UDim.new(0, 8)
ContentList.SortOrder = Enum.SortOrder.LayoutOrder
ContentList.Parent = Content

local ContentPad = Instance.new("UIPadding")
ContentPad.PaddingTop = UDim.new(0, 10)
ContentPad.PaddingLeft = UDim.new(0, 8)
ContentPad.PaddingRight = UDim.new(0, 8)
ContentPad.PaddingBottom = UDim.new(0, 10)
ContentPad.Parent = Content

-- KLIK AMAN: abaikan klik kalau itu sebenarnya geseran (scroll) / klik beruntun
local function guardedClick(btn, scroller, callback, cooldown)
    local downPos, downCanvas, last = nil, nil, 0
    btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            downPos = input.Position
            downCanvas = scroller and scroller.CanvasPosition or Vector2.zero
        end
    end)
    btn.Activated:Connect(function(input)
        if downPos and input and input.Position then
            if (input.Position - downPos).Magnitude > 10 then return end
        end
        if scroller and downCanvas and (scroller.CanvasPosition - downCanvas).Magnitude > 6 then return end
        local now = os.clock()
        if now - last < (cooldown or 0.2) then return end
        last = now
        callback()
    end)
end

local function clearContent()
    for _, v in ipairs(Content:GetChildren()) do
        if v:IsA("GuiObject") and v ~= ContentList
        and v ~= ContentPad then
            v:Destroy()
        end
    end
    -- menu gabungan: header pilihan sub-menu dibuat ulang setiap konten dibersihkan
    if shared.DiiMergeHeader then
        local ok, err = pcall(shared.DiiMergeHeader)
        if not ok then warn("[DiiUi HUB] header menu gabungan: " .. tostring(err)) end
    end
end

local function label(txt)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -5, 0, 28)
    l.BackgroundTransparency = 1
    l.Text = txt
    l.TextColor3 = WHITE
    l.Font = Enum.Font.GothamBold
    l.TextSize = compact and 13 or 15
    l.TextWrapped = true
    l.AutomaticSize = Enum.AutomaticSize.Y
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = Content
    return l
end

--==================================================
-- KEYBIND: tiap tombol / toggle fitur punya chip ⌨ di sisi kanan.
-- Ketuk chip -> tekan tombol keyboard. Esc = batal, Backspace/Delete = hapus.
-- Tersimpan otomatis ke DiiUi_Keybinds.json (kalau executor punya writefile).
--==================================================
shared.DiiKB = (function()
    local HttpService = game:GetService("HttpService")
    local FILE = "DiiUi_Keybinds.json"
    local K = {Binds = {}, Reg = {}, Last = {}, Listening = nil}

    if shared.DiiKBConn then
        pcall(function() shared.DiiKBConn:Disconnect() end)
        shared.DiiKBConn = nil
    end

    local function validKey(name)
        local ok, v = pcall(function() return Enum.KeyCode[name] end)
        return ok and v ~= nil
    end

    local canIO = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    if canIO then
        pcall(function()
            if isfile(FILE) then
                local t = HttpService:JSONDecode(readfile(FILE))
                if type(t) == "table" then
                    for id, key in pairs(t) do
                        if type(id) == "string" and type(key) == "string" and validKey(key) then
                            K.Binds[id] = key
                        end
                    end
                end
            end
        end)
    end

    local pending = false
    function K.Save()
        if not canIO or pending then return end
        pending = true
        task.delay(0.4, function()
            pending = false
            pcall(function() writefile(FILE, HttpService:JSONEncode(K.Binds)) end)
        end)
    end

    local SHORT = {
        LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
        LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backquote = "`",
        Zero = "0", One = "1", Two = "2", Three = "3", Four = "4",
        Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
        KeypadZero = "Num0", KeypadOne = "Num1", KeypadTwo = "Num2", KeypadThree = "Num3",
        KeypadFour = "Num4", KeypadFive = "Num5", KeypadSix = "Num6", KeypadSeven = "Num7",
        KeypadEight = "Num8", KeypadNine = "Num9", Semicolon = ";", Comma = ",", Period = ".",
        Slash = "/", LeftBracket = "[", RightBracket = "]", Minus = "-", Equals = "=",
    }
    function K.Short(name)
        return SHORT[name] or name
    end
    function K.Text(id)
        local k = K.Binds[id]
        return k and ("⌨ " .. K.Short(k)) or "⌨"
    end

    function K.Set(id, keyName)
        if keyName == nil then
            K.Binds[id] = nil
        elseif validKey(keyName) then
            K.Binds[id] = keyName
        end
        K.Save()
    end

    function K.Listen(id, done)
        K.Listening = {id = id, done = done}
    end

    function K.MakeChip(parent, id)
        local chip = Instance.new("TextButton")
        chip.Name = "DiiUiKeyChip"
        chip.Size = UDim2.fromOffset(58, 22)
        chip.AnchorPoint = Vector2.new(1, 0.5)
        chip.Position = UDim2.new(1, 62, 0.5, 0)
        chip.TextColor3 = Color3.fromRGB(215, 205, 240)
        chip.Font = Enum.Font.GothamBold
        chip.TextSize = 11
        chip.AutoButtonColor = true
        chip.ZIndex = parent.ZIndex + 1
        chip.Parent = parent
        Instance.new("UICorner", chip).CornerRadius = UDim.new(0, 6)
        local function paint()
            chip.Text = K.Text(id)
            chip.BackgroundColor3 = K.Binds[id] and Color3.fromRGB(40, 150, 90) or Color3.fromRGB(38, 29, 58)
        end
        paint()
        chip.Activated:Connect(function()
            if K.Listening and K.Listening.id == id then
                K.Listening = nil
                paint()
                return
            end
            K.Listening = {id = id, done = function() if chip.Parent then paint() end end}
            chip.Text = "tekan…"
            chip.BackgroundColor3 = Color3.fromRGB(190, 120, 30)
        end)
        return chip
    end

    -- id stabil untuk tombol yang teksnya berubah menurut status (ON/OFF, ✅, ▶, dst.)
    local PREFIX = {"✅", "📍", "▶", "◻", "🚫", "👁", "🧍", "⭐", "🎵", "🎯"}
    function K.StableId(txt)
        local s = tostring(txt)
        s = s:gsub("%s*:%s*ON.*$", "")
        s = s:gsub("%s*:%s*OFF.*$", "")
        s = s:gsub("%b()", "")
        s = s:gsub("^Matikan%s+", "")
        s = s:gsub("^Aktifkan%s+", "")
        s = s:gsub("^%s+", "")
        for _, p in ipairs(PREFIX) do
            if s:sub(1, #p) == p then s = s:sub(#p + 1) end
        end
        s = s:gsub("^%s+", ""):gsub("%s+$", "")
        if s == "" then s = tostring(txt) end
        return s
    end

    local UIS_ = game:GetService("UserInputService")
    local conn
    conn = UIS_.InputBegan:Connect(function(input, gp)
        if not (Gui and Gui.Parent) then
            conn:Disconnect()
            return
        end
        local L = K.Listening
        if L then
            if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
            K.Listening = nil
            local kc = input.KeyCode
            if kc == Enum.KeyCode.Escape then
                -- batal
            elseif kc == Enum.KeyCode.Backspace or kc == Enum.KeyCode.Delete then
                K.Set(L.id, nil)
            elseif kc ~= Enum.KeyCode.Unknown then
                K.Set(L.id, kc.Name)
            end
            if L.done then pcall(L.done) end
            return
        end
        if gp or UIS_:GetFocusedTextBox() then return end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        local name = input.KeyCode.Name
        local now = os.clock()
        for id, key in pairs(K.Binds) do
            if key == name and string.sub(id, 1, 2) ~= "__" then
                local fn = K.Reg[id]
                if fn and now - (K.Last[id] or 0) > 0.15 then
                    K.Last[id] = now
                    task.spawn(function()
                        local ok, err = pcall(fn)
                        if not ok then warn("[DiiUi HUB] keybind '" .. id .. "': " .. tostring(err)) end
                    end)
                end
            end
        end
    end)
    shared.DiiKBConn = conn
    return K
end)()

local function button(txt, callback, opts)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -5, 0, 36)
    b.BackgroundColor3 = Color3.fromRGB(65, 39, 105)
    b.Text = txt
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 13
    b.TextWrapped = true
    b.AutomaticSize = Enum.AutomaticSize.Y
    b.Parent = Content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    local bp = Instance.new("UIPadding")
    bp.PaddingTop = UDim.new(0, 6)
    bp.PaddingBottom = UDim.new(0, 6)
    bp.PaddingLeft = UDim.new(0, 8)
    bp.PaddingRight = UDim.new(0, 8)
    bp.Parent = b

    -- chip keybind ⌨ (dilewati untuk tombol dinamis: daftar server, teks panjang)
    local KB = shared.DiiKB
    if KB and not (opts and opts.noKey) and not txt:find("→", 1, true) and not txt:find("\n", 1, true) then
        local id = (opts and opts.id) or KB.StableId(txt)
        bp.PaddingRight = UDim.new(0, 66)
        KB.Reg[id] = callback
        KB.MakeChip(b, id)
    end

    guardedClick(b, Content, function()
        if callback then
            local ok, err = pcall(callback)
            if not ok then warn("[DiiUi HUB] " .. tostring(err)) end
        end
    end)
    return b
end

local function textbox(placeholder)
    local t = Instance.new("TextBox")
    t.Size = UDim2.new(1, -5, 0, 36)
    t.BackgroundColor3 = DARK
    t.TextColor3 = WHITE
    t.PlaceholderColor3 = GREY
    t.PlaceholderText = placeholder
    t.Text = ""
    t.Font = Enum.Font.Gotham
    t.TextSize = 13
    t.ClearTextOnFocus = false
    t.Parent = Content
    Instance.new("UICorner", t).CornerRadius = UDim.new(0, 7)
    return t
end

-- SLIDER GESER KE SAMPING (mouse & sentuh) + tombol halus ⏪ ⏩
local function slider(titleText, minV, maxV, startV, step, onChange, fmt)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, -5, 0, 58)
    holder.BackgroundColor3 = DARK
    holder.BorderSizePixel = 0
    holder.Parent = Content
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 7)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -76, 0, 24)
    lbl.Position = UDim2.fromOffset(8, 3)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = WHITE
    lbl.Font = Enum.Font.GothamSemibold
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = holder

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, -28, 0, 8)
    track.Position = UDim2.new(0, 14, 0, 40)
    track.BackgroundColor3 = Color3.fromRGB(60, 48, 90)
    track.BorderSizePixel = 0
    track.Parent = holder
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.BackgroundColor3 = PURPLE
    fill.BorderSizePixel = 0
    fill.Parent = track
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(20, 20)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.BackgroundColor3 = WHITE
    knob.BorderSizePixel = 0
    knob.Parent = track
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, 0, 0, 30)
    hit.Position = UDim2.fromOffset(0, 28)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.Parent = holder

    local function mini(txt, x)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(28, 22)
        b.Position = UDim2.new(1, x, 0, 4)
        b.BackgroundColor3 = Color3.fromRGB(65, 39, 105)
        b.Text = txt
        b.TextColor3 = WHITE
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.Parent = holder
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        return b
    end
    local minus = mini("⏪", -68)
    local plus = mini("⏩", -36)

    do local PS = shared.DiiUiPersist if PS then PS.Reg["s:" .. titleText] = onChange end end
    local value = math.clamp(tonumber(startV) or minV, minV, maxV)
    local function render()
        local a = (value - minV) / (maxV - minV)
        fill.Size = UDim2.new(a, 0, 1, 0)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        lbl.Text = titleText .. ": " .. (fmt and string.format(fmt, value) or tostring(value))
    end
    local function setValue(v)
        v = math.clamp(math.floor(v / step + 0.5) * step, minV, maxV)
        v = tonumber(string.format("%.4f", v))
        if v ~= value then
            value = v
            render()
            if onChange then
                local ok, err = pcall(onChange, v)
                if not ok then warn("[DiiUi HUB] " .. tostring(err)) end
            end
            local PS = shared.DiiUiPersist
            if PS then PS.Slider(titleText, v) end
        end
    end
    local function setFromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        setValue(minV + a * (maxV - minV))
    end
    minus.MouseButton1Click:Connect(function() setValue(value - step) end)
    plus.MouseButton1Click:Connect(function() setValue(value + step) end)

    local dragging, active = false, nil
    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            active = input
            Content.ScrollingEnabled = false
            setFromX(input.Position.X)
        end
    end)
    local c1 = UIS.InputChanged:Connect(function(input)
        if dragging and (input == active
            or (input.UserInputType == Enum.UserInputType.MouseMovement
                and active.UserInputType == Enum.UserInputType.MouseButton1)) then
            setFromX(input.Position.X)
        end
    end)
    local c2 = UIS.InputEnded:Connect(function(input)
        if dragging and (input == active or input.UserInputType == Enum.UserInputType.MouseButton1) then
            dragging = false
            Content.ScrollingEnabled = true
        end
    end)
    holder.Destroying:Connect(function()
        c1:Disconnect()
        c2:Disconnect()
        Content.ScrollingEnabled = true
    end)

    render()
    return holder
end

local function notify(msg)
    label("✨ " .. msg)
end

-- PLAYER CHARACTER
local function getCharacter()
    return LP.Character or LP.CharacterAdded:Wait()
end

local function getHumanoid()
    return getCharacter():WaitForChild("Humanoid")
end

-- GRAPHICS
local preset
do
local LIGHT_PROPS = {"Brightness", "ClockTime", "FogEnd", "FogStart", "FogColor", "GlobalShadows",
    "Ambient", "OutdoorAmbient", "ExposureCompensation", "EnvironmentDiffuseScale",
    "EnvironmentSpecularScale", "ColorShift_Top", "ColorShift_Bottom", "ShadowSoftness"}
local oldLighting = {}
for _, k in ipairs(LIGHT_PROPS) do
    local ok, v = pcall(function() return Lighting[k] end)
    if ok then oldLighting[k] = v end
end

local dlssRestore -- diisi preset DLSS5; mengembalikan Technology/material saat preset diganti
local function clearDiiEffects()
    if dlssRestore then local f = dlssRestore dlssRestore = nil pcall(f) end
    for _, v in ipairs(Lighting:GetChildren()) do
        if v.Name:match("^DiiUi_") then
            v:Destroy()
        end
    end
end

-- Atmosphere milik game disimpan dulu, lalu dikembalikan saat Reset
local atmoSaved
local ATMO_PROPS = {"Density", "Offset", "Color", "Decay", "Glare", "Haze"}
local function getAtmo()
    local a = Lighting:FindFirstChildOfClass("Atmosphere")
    if a and not a.Name:match("^DiiUi_") then
        if not atmoSaved then
            atmoSaved = {inst = a}
            for _, k in ipairs(ATMO_PROPS) do atmoSaved[k] = a[k] end
        end
        return a
    end
    if a then return a end
    a = Instance.new("Atmosphere")
    a.Name = "DiiUi_Atmosphere"
    a.Parent = Lighting
    return a
end

local function setLight(props)
    for k, v in pairs(props) do pcall(function() Lighting[k] = v end) end
end

local function addFx(className, name, props)
    local fx = Instance.new(className)
    fx.Name = "DiiUi_" .. name
    for k, v in pairs(props) do pcall(function() fx[k] = v end) end
    fx.Parent = Lighting
    return fx
end


-- ===== CUACA / PARTIKEL (hanya terlihat di layar sendiri) =====
local weather = {}
local cloudSaved

local function ns(...)
    local pts = {}
    for i, p in ipairs({...}) do pts[i] = NumberSequenceKeypoint.new(p[1], p[2]) end
    return NumberSequence.new(pts)
end

-- ===== SALJU DI TANAH: tanah/rumput diputihkan (hanya terlihat di layarmu) =====
local snowGround = {Parts = {}, Terrain = {}, Conn = nil, Deco = nil, Token = 0}
local SNOW_COLOR = Color3.fromRGB(238, 243, 252)
local SNOW_MATS = {
    [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true,
    [Enum.Material.Mud] = true, [Enum.Material.Sand] = true, [Enum.Material.Sandstone] = true,
}
local SNOW_TERRAIN = {
    Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground, Enum.Material.Mud,
    Enum.Material.Sand, Enum.Material.Sandstone, Enum.Material.Rock, Enum.Material.Slate,
}

local function snowifyPart(d)
    if not d:IsA("BasePart") or d:IsA("Terrain") then return end
    if snowGround.Parts[d] or d.Transparency > 0.9 then return end
    if d:FindFirstChildOfClass("SurfaceAppearance") then return end
    -- HANYA lantai/tanah yang besar dan padat. Item, aksesoris, koin, tanaman kecil, dan
    -- benda tanpa tabrakan TIDAK disentuh (dulu ikut jadi putih lalu "hilang" di salju).
    if not d.CanCollide then return end
    local s = d.Size
    if s.X < 8 or s.Z < 8 or s.Y > 10 then return end
    if d:IsA("MeshPart") and s.Y > 6 then return end
    local p = d.Parent
    while p and p ~= workspace do
        if p:IsA("Accessory") or p:IsA("Tool") or p:IsA("Accoutrement")
            or (p:IsA("Model") and p:FindFirstChildOfClass("Humanoid"))
            or p.Name:sub(1, 6) == "DiiUi_" then
            return
        end
        p = p.Parent
    end
    local c = d.Color
    local flatLarge = s.Y <= 6 and s.X >= 30 and s.Z >= 30 and c.G > c.R and c.G > c.B
    if not (SNOW_MATS[d.Material] or flatLarge) then return end
    snowGround.Parts[d] = {d.Color, d.Material}
    if d.Material == Enum.Material.Grass or d.Material == Enum.Material.LeafyGrass
        or (flatLarge and not SNOW_MATS[d.Material]) then
        -- RUMPUT tetap ada: hanya diberi warna hijau pucat berembun salju (tekstur rumput tidak dibuang)
        d.Color = Color3.fromRGB(176, 210, 168)
    else
        d.Color = SNOW_COLOR
        d.Material = Enum.Material.Snow
    end
end

local function applySnowGround()
    snowGround.Token = snowGround.Token + 1
    local token = snowGround.Token
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        pcall(function()
            if snowGround.Deco == nil then snowGround.Deco = terrain.Decoration end
            terrain.Decoration = true    -- rumput 3D ditampilkan di antara salju
        end)
        for _, mat in ipairs(SNOW_TERRAIN) do
            pcall(function()
                if snowGround.Terrain[mat] == nil then snowGround.Terrain[mat] = terrain:GetMaterialColor(mat) end
                local col = SNOW_COLOR
                if mat == Enum.Material.Rock or mat == Enum.Material.Slate then
                    col = Color3.fromRGB(225, 232, 245)
                elseif mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then
                    col = Color3.fromRGB(176, 210, 168)   -- rumput hijau pucat berembun
                end
                terrain:SetMaterialColor(mat, col)
            end)
        end
    end
    if snowGround.Conn then snowGround.Conn:Disconnect() end
    snowGround.Conn = workspace.DescendantAdded:Connect(snowifyPart)
    task.spawn(function()
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            if snowGround.Token ~= token then return end
            snowifyPart(d)
            n = n + 1
            if n % 1500 == 0 then task.wait() end
        end
    end)
end

local function restoreSnowGround()
    snowGround.Token = snowGround.Token + 1
    if snowGround.Conn then snowGround.Conn:Disconnect() end
    for part, orig in pairs(snowGround.Parts) do
        if part.Parent then
            pcall(function()
                part.Color = orig[1]
                part.Material = orig[2]
            end)
        end
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for mat, col in pairs(snowGround.Terrain) do
            pcall(function() terrain:SetMaterialColor(mat, col) end)
        end
        if snowGround.Deco ~= nil then
            pcall(function() terrain.Decoration = snowGround.Deco end)
        end
    end
    snowGround = {Parts = {}, Terrain = {}, Conn = nil, Deco = nil, Token = snowGround.Token}
end

-- ===== TANAH BASAH (efek hujan): tanah digelapkan + mengkilap, hanya terlihat di layarmu =====
local wetGround = {Parts = {}, Terrain = {}, Conn = nil, Token = 0, S = 1}
local WET_MATS = {
    [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true,
    [Enum.Material.Mud] = true, [Enum.Material.Sand] = true, [Enum.Material.Sandstone] = true,
    [Enum.Material.Asphalt] = true, [Enum.Material.Pavement] = true, [Enum.Material.Cobblestone] = true,
}
local WET_TERRAIN = {
    Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground, Enum.Material.Mud,
    Enum.Material.Sand, Enum.Material.Sandstone, Enum.Material.Rock, Enum.Material.Slate,
    Enum.Material.Asphalt, Enum.Material.Pavement, Enum.Material.Cobblestone,
}

local function wetColor(c, s)
    local k = 1 - 0.38 * s
    return Color3.new(c.R * k * 0.96, c.G * k * 0.98, c.B * k)   -- gelap + sedikit kebiruan
end

local function wetifyPart(d)
    if not d:IsA("BasePart") or d:IsA("Terrain") then return end
    if wetGround.Parts[d] or d.Transparency > 0.9 then return end
    if d:FindFirstChildOfClass("SurfaceAppearance") then return end
    local flatLarge = d.Size.Y <= 6 and d.Size.X >= 20 and d.Size.Z >= 20
    if not (WET_MATS[d.Material] or flatLarge) then return end
    local m = d:FindFirstAncestorOfClass("Model")
    if m and Players:GetPlayerFromCharacter(m) then return end
    wetGround.Parts[d] = {d.Color, d.Reflectance}
    d.Color = wetColor(d.Color, wetGround.S)
    d.Reflectance = math.clamp(math.max(d.Reflectance, 0.06 + 0.16 * wetGround.S), 0, 0.3)
end

local function restoreWetGround()
    wetGround.Token = wetGround.Token + 1
    if wetGround.Conn then wetGround.Conn:Disconnect() end
    for part, orig in pairs(wetGround.Parts) do
        if part.Parent then
            pcall(function()
                part.Color = orig[1]
                part.Reflectance = orig[2]
            end)
        end
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for mat, col in pairs(wetGround.Terrain) do
            pcall(function() terrain:SetMaterialColor(mat, col) end)
        end
    end
    wetGround = {Parts = {}, Terrain = {}, Conn = nil, Token = wetGround.Token, S = 1}
end

local function applyWetGround(strength)
    restoreWetGround()
    wetGround.S = strength or 1
    local token = wetGround.Token
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for _, mat in ipairs(WET_TERRAIN) do
            pcall(function()
                local orig = terrain:GetMaterialColor(mat)
                wetGround.Terrain[mat] = orig
                terrain:SetMaterialColor(mat, wetColor(orig, wetGround.S))
            end)
        end
    end
    wetGround.Conn = workspace.DescendantAdded:Connect(wetifyPart)
    task.spawn(function()
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            if wetGround.Token ~= token then return end
            wetifyPart(d)
            n = n + 1
            if n % 1500 == 0 then task.wait() end
        end
    end)
end

--====================================
-- SUARA CUACA: suara hujan / salju yang menyala otomatis bersama preset grafiknya.
-- Hanya terdengar olehmu. ID audio sudah tertanam di sini (tidak ada menu / input ID).
--====================================
shared.DiiWSnd = (function()
    local HttpService = game:GetService("HttpService")
    local SoundService = game:GetService("SoundService")
    local W = {
        Enabled = true, Volume = 0.8, Custom = {}, Kind = nil, Mul = 1, Token = 0, Sound = nil,
        Status = "Belum ada suara cuaca aktif.", ThunderStatus = "",
        -- ID tertanam: dicoba berurutan, kalau satu gagal dimuat (privat / dihapus) otomatis lanjut ke berikutnya
        Defaults = {
            -- hujan: efek suara hujan murni (tanpa musik)
            rain = {"9112793880", "9112793871", "184352854", "2304892796", "132152136", "138155344", "1516791621", "5828281985", "5808527322"},
            snow = {"8355232958", "6670282148", "6994079630", "238895410", "336392497", "665381802"},
            -- petir menggelegar (sekali putar, bukan loop)
            thunder = {"598635828", "4305545740", "2304996195", "6365158566", "9120019553", "4961240438"},
            -- kicau burung untuk suasana tenang (Sakura)
            -- suasana malam (jangkrik), api unggun, ombak pantai
            crickets = {"183785165"},
            fire = {"9046049257", "9114389014", "1837033588"},
            ocean = {"1837772740"},
            wind = {"8355232958", "6670282148", "6994079630", "238895410", "336392497", "665381802"},
            deep = {"1837772740"},
            rumble = {"9046049257", "9114389014", "1837033588"},
            space = {}, magic = {},
            birds = {"1237969272", "6364729754", "7149428469", "9056670230", "138141118", "169736440"},
        },
        Rumbles = {}, Good = {},
        MEnabled = true, MVol = 0.55, MusicKind = nil, MToken = 0, MSound = nil, MStatus = "",
    }
    for _, old in ipairs(SoundService:GetChildren()) do
        if old.Name == "DiiUiWeatherSound" then pcall(function() old:Destroy() end) end
    end
    local function idList(kind)
        local list = {}
        local c = W.Custom[kind]
        if c and c ~= "" then list[1] = c end
        for _, id in ipairs(W.Defaults[kind] or {}) do list[#list + 1] = id end
        return list
    end
    -- ===== SUARA SINTESIS LOKAL =====
    -- Suara dibuat dari rumus (noise + filter) menjadi file .wav di folder executor, lalu dimuat lewat
    -- getcustomasset. Tidak bergantung pada ID audio Roblox yang bisa privat / dihapus, jadi pasti bunyi
    -- selama executor mendukung writefile + getcustomasset. Kalau tidak, dipakai ID audio Roblox sebagai cadangan.
    local SR = 22050
    local SYN_VER = "v1"
    local TAU = 6.2831853
    local GEN = {}
    W.Assets, W.Making = {}, {}
    local function asrc(id)
        if tostring(id):find("rbxasset", 1, true) then return id end
        return "rbxassetid://" .. id
    end
    local function canSynth()
        return type(writefile) == "function" and (type(getcustomasset) == "function" or type(getsynasset) == "function")
    end
    local function brk(i)
        if i % 14000 == 0 then task.wait() end
    end
    local function soft(x) return x / (1 + math.abs(x)) end
    -- sambungan mulus untuk suara loop: ujung dicampur dengan awal
    local function seam(buf, n, f)
        local out = {}
        for i = 1, n do
            if i <= f then
                local a = i / f
                out[i] = buf[i] * a + buf[n + i] * (1 - a)
            else
                out[i] = buf[i]
            end
        end
        return out, n
    end
    local function le(v, bytes)   -- bilangan bulat -> string little-endian
        local t = {}
        for k = 1, bytes do
            t[k] = v % 256
            v = math.floor(v / 256)
        end
        return string.char(table.unpack(t))
    end
    local function toWav(buf, n)
        local bytes = {}
        for i = 1, n do
            local v = math.floor(math.clamp(buf[i] * 0.95, -1, 1) * 32767 + 0.5)
            if v < 0 then v = v + 65536 end
            bytes[#bytes + 1] = v % 256
            bytes[#bytes + 1] = math.floor(v / 256)
            if i % 14000 == 0 then task.wait() end
        end
        local head = "RIFF" .. le(36 + n * 2, 4) .. "WAVEfmt " .. le(16, 4) .. le(1, 2) .. le(1, 2)
            .. le(SR, 4) .. le(SR * 2, 4) .. le(2, 2) .. le(16, 2) .. "data" .. le(n * 2, 4)
        local parts, i, total = {head}, 1, #bytes
        while i <= total do
            local j = math.min(i + 199, total)
            parts[#parts + 1] = string.char(table.unpack(bytes, i, j))
            i = j + 1
        end
        return table.concat(parts)
    end

    GEN.rain = function()   -- hujan: desis air + tetesan acak
        local n, f = SR * 8, math.floor(SR * 0.3)
        local buf, lp1, lp2, drop = {}, 0, 0, 0
        for i = 1, n + f do
            local w = math.random() * 2 - 1
            lp1 = lp1 + 0.55 * (w - lp1)
            lp2 = lp2 + 0.04 * (lp1 - lp2)
            if math.random() < 0.003 then drop = 0.5 end
            drop = drop * 0.9
            local gust = 0.88 + 0.12 * math.sin(i / SR * 0.9)
            buf[i] = (lp1 - lp2) * 1.0 * gust + drop * (math.random() * 2 - 1) * 0.5
            brk(i)
        end
        return seam(buf, n, f)
    end
    GEN.thunder = function()   -- petir: retakan keras + gemuruh dalam yang bergulung
        local n = SR * 7
        local buf, b, l, lc = {}, 0, 0, 0
        local ph1, ph2 = math.random() * TAU, math.random() * TAU
        for i = 1, n do
            local t = i / SR
            local w = math.random() * 2 - 1
            b = b * 0.985 + w * 0.12
            l = l + 0.07 * (b - l)
            lc = lc + 0.35 * (w - lc)
            local env = math.min(t / 0.04, 1) * math.exp(-t * 0.5)
                * (0.65 + 0.35 * math.sin(TAU * 0.9 * t + ph1)) * (0.8 + 0.2 * math.sin(TAU * 2.3 * t + ph2))
            env = env + 0.55 * math.exp(-((t - 2.4) ^ 2) / 0.6) + 0.4 * math.exp(-((t - 4.1) ^ 2) / 0.8)
            local crack = (t < 0.8) and (lc * math.exp(-t * 9) * 1.1) or 0
            local fade = math.min(1, (n - i) / (SR * 0.4))
            buf[i] = soft(l * 5 * env + crack) * fade
            brk(i)
        end
        return buf, n
    end
    GEN.fire = function()   -- api unggun: gemuruh rendah + letupan kecil
        local n, f = SR * 8, math.floor(SR * 0.3)
        local buf, b, pop = {}, 0, 0
        for i = 1, n + f do
            local w = math.random() * 2 - 1
            b = b * 0.97 + w * 0.05
            if math.random() < 0.0011 then pop = 0.3 + math.random() * 0.7 end
            pop = pop * 0.985
            buf[i] = b * 1.4 + pop * w * 0.9
            brk(i)
        end
        return seam(buf, n, f)
    end
    GEN.ocean = function()   -- ombak: desir yang naik turun tiap 8 detik
        local n, f = SR * 16, math.floor(SR * 0.3)
        local buf, l1, l2 = {}, 0, 0
        for i = 1, n + f do
            local t = i / SR
            local w = math.random() * 2 - 1
            l1 = l1 + 0.12 * (w - l1)
            l2 = l2 + 0.5 * (w - l2)
            local wave = 0.5 + 0.5 * math.sin(TAU * t / 8 - 1.2)
            wave = wave * wave
            buf[i] = l1 * 1.8 * (0.25 + 0.75 * wave) + (l2 - l1) * 0.9 * wave * wave
            brk(i)
        end
        return seam(buf, n, f)
    end
    GEN.snow = function()   -- salju / angin dingin: desau lembut
        local n, f = SR * 12, math.floor(SR * 0.3)
        local buf, l = {}, 0
        for i = 1, n + f do
            local t = i / SR
            local w = math.random() * 2 - 1
            l = l + 0.05 * (w - l)
            local mod = 0.5 + 0.3 * math.sin(TAU * t / 6) + 0.2 * math.sin(TAU * t / 4 + 1)
            buf[i] = l * 3.2 * mod + w * 0.01
            brk(i)
        end
        return seam(buf, n, f)
    end
    GEN.crickets = function()   -- jangkrik malam: 4 jangkrik dengan nada dan irama berbeda
        local n = SR * 8
        local C = {{4300, 0.8, 0}, {4700, 1.0, 0.31}, {5100, 1.6, 0.57}, {3900, 0.8, 0.12}}
        local buf = {}
        for i = 1, n do
            local t = i / SR
            local v = (math.random() * 2 - 1) * 0.006
            for _, c in ipairs(C) do
                local tp = (t + c[3]) % c[2]
                if tp < 0.32 then
                    local u = tp % 0.08
                    if u < 0.05 then
                        v = v + math.sin(TAU * c[1] * t) * math.sin(3.1416 * u / 0.05) * 0.11
                    end
                end
            end
            buf[i] = v
            brk(i)
        end
        return buf, n
    end
    GEN.birds = function()   -- kicau burung: nada meluncur naik / turun
        local L = 10
        local n = SR * L
        local buf = {}
        for i = 1, n do buf[i] = (math.random() * 2 - 1) * 0.01 end
        for _ = 1, 16 do
            local start = 0.3 + math.random() * (L - 1.6)
            local reps = math.random(1, 3)
            local f0 = 2600 + math.random() * 1800
            local sweep = (math.random() < 0.5 and 1 or -1) * (500 + math.random() * 1200)
            local dur = 0.07 + math.random() * 0.1
            for r = 0, reps - 1 do
                local s0 = math.floor((start + r * (dur + 0.05)) * SR)
                local len = math.floor(dur * SR)
                local ph = 0
                for k = 0, len - 1 do
                    local u = k / len
                    ph = ph + TAU * (f0 + sweep * u + 120 * math.sin(u * 40)) / SR
                    local idx = s0 + k + 1
                    if idx <= n then buf[idx] = buf[idx] + math.sin(ph) * math.sin(3.1416 * u) * 0.28 end
                end
            end
            task.wait()
        end
        return buf, n
    end

    -- ===== SUARA BARU: angin, bawah laut, gemuruh lava, ruang angkasa, kilau sihir =====
    GEN.wind = function()   -- angin gurun / dingin: desau naik turun + siulan tipis
        local n, f = SR * 12, math.floor(SR * 0.3)
        local buf, l1, l2, ph = {}, 0, 0, 0
        for i = 1, n + f do
            local t = i / SR
            local w = math.random() * 2 - 1
            l1 = l1 + 0.045 * (w - l1)
            l2 = l2 + 0.2 * (w - l2)
            local gust = 0.45 + 0.35 * math.sin(TAU * t / 6) + 0.2 * math.sin(TAU * t / 4 + 1)
            ph = ph + TAU * (820 + 260 * math.sin(TAU * t / 6 + 0.5)) / SR
            local whistle = math.sin(ph) * 0.035 * gust * gust * (0.6 + 0.4 * math.sin(TAU * t / 3))
            buf[i] = l1 * 5.0 * gust + (l2 - l1) * 0.5 * gust * gust + whistle
            brk(i)
        end
        return seam(buf, n, f)
    end
    GEN.deep = function()   -- bawah laut: dengung dalam + gelembung naik
        local n, f = SR * 10, math.floor(SR * 0.3)
        local total = n + f
        local buf, b, l = {}, 0, 0
        for i = 1, total do
            local t = i / SR
            local w = math.random() * 2 - 1
            b = b * 0.98 + w * 0.06
            l = l + 0.06 * (b - l)
            buf[i] = l * 3.0 * (0.8 + 0.2 * math.sin(TAU * t / 5))
            brk(i)
        end
        for _ = 1, 26 do
            local s0 = math.random(1, n)
            local len = math.floor((0.05 + math.random() * 0.12) * SR)
            local f0 = 350 + math.random() * 700
            local ph = 0
            for k = 0, len - 1 do
                local u = k / len
                ph = ph + TAU * f0 * (1 + 1.6 * u) / SR
                local idx = s0 + k
                if idx <= total then
                    buf[idx] = buf[idx] + math.sin(ph) * math.sin(3.1416 * u) * math.exp(-3 * u) * 0.22
                end
            end
            task.wait()
        end
        return seam(buf, n, f)
    end
    GEN.rumble = function()   -- gunung berapi: gemuruh bumi + letupan lava
        local n, f = SR * 10, math.floor(SR * 0.3)
        local buf, b, l, pop = {}, 0, 0, 0
        for i = 1, n + f do
            local t = i / SR
            local w = math.random() * 2 - 1
            b = b * 0.985 + w * 0.07
            l = l + 0.05 * (b - l)
            if math.random() < 0.0016 then pop = 0.4 + math.random() * 0.8 end
            pop = pop * 0.982
            local swell = 0.7 + 0.3 * math.sin(TAU * t / 5)
            buf[i] = soft(l * 3.5 * swell) + pop * w * 0.7
            brk(i)
        end
        return seam(buf, n, f)
    end
    GEN.space = function()   -- luar angkasa: dengung kosmik yang bernapas (loop sempurna)
        local n = SR * 12
        local buf = {}
        local lp = 0
        for i = 1, n do
            local t = i / SR
            local w = math.random() * 2 - 1
            lp = lp + 0.3 * (w - lp)
            buf[i] = math.sin(TAU * 55 * t) * 0.30 * (0.8 + 0.2 * math.sin(TAU * t / 6))
                + math.sin(TAU * 82.5 * t) * 0.20 * (0.8 + 0.2 * math.sin(TAU * t / 4))
                + math.sin(TAU * 110 * t) * 0.16
                + math.sin(TAU * 165 * t + 0.5 * math.sin(TAU * t / 3)) * 0.08
                + math.sin(TAU * 220.5 * t) * 0.05 * (0.5 + 0.5 * math.sin(TAU * t / 12))
                + (lp - w * 0.2) * 0.02
            brk(i)
        end
        return buf, n
    end
    GEN.magic = function()   -- sihir: lonceng kecil berkilau di atas dengung lembut (loop sempurna)
        local n = SR * 12
        local buf = {}
        for i = 1, n do
            local t = i / SR
            buf[i] = (math.sin(TAU * 131.25 * t) + 0.7 * math.sin(TAU * 197.5 * t))
                * 0.05 * (0.75 + 0.25 * math.sin(TAU * t / 6))
            brk(i)
        end
        local notes = {1046.5, 1174.7, 1318.5, 1568.0, 1760.0, 2093.0}
        for _ = 1, 16 do
            local s0 = math.random(0, n - 1)
            local hz = notes[math.random(1, #notes)]
            local amp = 0.07 + math.random() * 0.07
            for k = 0, math.floor(1.6 * SR) - 1 do
                local t = k / SR
                local idx = (s0 + k) % n + 1
                buf[idx] = buf[idx] + (math.sin(TAU * hz * t) + 0.35 * math.sin(TAU * hz * 2.76 * t) * math.exp(-t * 4))
                    * math.exp(-t * 3.2) * math.min(t / 0.004, 1) * amp
            end
            task.wait()
        end
        return buf, n
    end

    -- ===== LAGU SINTESIS (musik latar loop) =====
    local function noteHz(root, scale, deg)
        local len = #scale
        local oct = math.floor(deg / len)
        local idx = deg - oct * len
        return root * 2 ^ ((scale[idx + 1] + 12 * oct) / 12)
    end
    local function voice(buf, n, s0, hz, dur, amp, kind)
        local len = math.floor(dur * SR)
        local ph1, ph2 = 0, 0
        for k = 0, len - 1 do
            local t = k / SR
            local fade = math.min(1, (dur - t) / 0.06)
            local v, env = 0, 1
            if kind == "bell" then
                env = math.min(t / 0.004, 1) * math.exp(-t * 3.2)
                v = math.sin(TAU * hz * t) + 0.45 * math.sin(TAU * hz * 2.76 * t) * math.exp(-t * 5)
                    + 0.25 * math.sin(TAU * hz * 5.4 * t) * math.exp(-t * 9)
            elseif kind == "pluck" then
                env = math.min(t / 0.003, 1) * math.exp(-t * 4.5)
                v = math.sin(TAU * hz * t) + 0.5 * math.sin(TAU * hz * 2 * t) * math.exp(-t * 6)
                    + 0.2 * math.sin(TAU * hz * 3 * t)
            elseif kind == "flute" then
                env = math.min(t / 0.09, 1) * math.min(1, (dur - t) / 0.2)
                ph1 = ph1 + TAU * hz * (1 + 0.006 * math.sin(TAU * 5.2 * t) * math.min(t / 0.3, 1)) / SR
                v = math.sin(ph1) + 0.18 * math.sin(2 * ph1) + 0.06 * math.sin(3 * ph1) + (math.random() * 2 - 1) * 0.03
            elseif kind == "pad" then
                env = math.min(t / 0.5, 1) * math.min(1, (dur - t) / 0.6)
                v = math.sin(TAU * hz * t) + 0.8 * math.sin(TAU * hz * 1.004 * t)
                    + 0.3 * math.sin(TAU * hz * 2 * t) + 0.15 * math.sin(TAU * hz * 0.5 * t)
            elseif kind == "saw" then
                env = math.min(t / 0.03, 1) * math.min(1, (dur - t) / 0.12)
                for h = 1, 5 do v = v + math.sin(TAU * hz * h * t) / h end
            elseif kind == "choir" then
                env = math.min(t / 0.35, 1) * math.min(1, (dur - t) / 0.5)
                local vib = 1 + 0.005 * math.sin(TAU * 5 * t)
                ph1 = ph1 + TAU * hz * vib / SR
                ph2 = ph2 + TAU * hz * 1.006 * vib / SR
                v = math.sin(ph1) + 0.5 * math.sin(2 * ph1) + 0.25 * math.sin(3 * ph1) + 0.7 * math.sin(ph2)
            end
            local idx = (s0 + k) % n + 1
            buf[idx] = buf[idx] + v * env * fade * amp
        end
    end
    local function kick(buf, n, s0, amp)
        local ph = 0
        for k = 0, math.floor(0.3 * SR) - 1 do
            local t = k / SR
            ph = ph + TAU * (42 + 120 * math.exp(-t * 28)) / SR
            local idx = (s0 + k) % n + 1
            buf[idx] = buf[idx] + math.sin(ph) * math.exp(-t * 12) * amp
        end
    end
    local function tom(buf, n, s0, amp)
        local ph = 0
        for k = 0, math.floor(0.22 * SR) - 1 do
            local t = k / SR
            ph = ph + TAU * (95 + 90 * math.exp(-t * 22)) / SR
            local idx = (s0 + k) % n + 1
            buf[idx] = buf[idx] + math.sin(ph) * math.exp(-t * 16) * amp
                + (math.random() * 2 - 1) * math.exp(-t * 40) * amp * 0.35
        end
    end
    local function hat(buf, n, s0, amp)
        local prev = 0
        for k = 0, math.floor(0.05 * SR) - 1 do
            local t = k / SR
            local w = math.random() * 2 - 1
            local h = w - prev
            prev = w
            local idx = (s0 + k) % n + 1
            buf[idx] = buf[idx] + h * math.exp(-t * 70) * amp
        end
    end
    local function snare(buf, n, s0, amp)
        for k = 0, math.floor(0.18 * SR) - 1 do
            local t = k / SR
            local idx = (s0 + k) % n + 1
            buf[idx] = buf[idx] + (math.random() * 2 - 1) * math.exp(-t * 22) * amp
                + math.sin(TAU * 190 * t) * math.exp(-t * 30) * amp * 0.6
        end
    end
    local DEFAULT_RHYTHM = {{1, 1, 1, 1}, {1.5, 0.5, 1, 1}, {0.5, 0.5, 1, 2}, {2, 1, 1}, {1, 0.5, 0.5, 2}}
    local function makeMusic(cfg)
        return function()
            local rnd = Random.new(cfg.seed)
            local beat = 60 / cfg.bpm
            local bars = cfg.bars or 8
            local n = math.floor(bars * 4 * beat * SR)
            local buf = {}
            for i = 1, n do buf[i] = 0 end
            local sc, root = cfg.scale, cfg.root
            local L = #sc
            local function S(b) return math.floor(b * beat * SR) end
            -- akor (pad) + bass
            for bar = 0, bars - 1 do
                local cd = cfg.prog[(bar % #cfg.prog) + 1]
                local s0 = S(bar * 4)
                if cfg.pad then
                    for _, o in ipairs({0, 2, 4}) do
                        voice(buf, n, s0, noteHz(root, sc, cd + o), beat * 4.2, cfg.pad.amp, cfg.pad.kind)
                    end
                end
                if cfg.bass then
                    local st = cfg.bass.step or 2
                    local b4 = 0
                    while b4 < 4 do
                        voice(buf, n, s0 + S(b4), noteHz(root / 2, sc, cd), beat * st * 0.95, cfg.bass.amp, cfg.bass.kind)
                        b4 = b4 + st
                    end
                end
                task.wait()
            end
            -- melodi
            local patterns = cfg.rhythm or DEFAULT_RHYTHM
            local deg = L + 2
            local lo, hi = cfg.lo or (L - 1), cfg.hi or (2 * L + 2)
            for bar = 0, bars - 1 do
                local cd = cfg.prog[(bar % #cfg.prog) + 1]
                local pat = patterns[rnd:NextInteger(1, #patterns)]
                local pos = 0
                for _, dur in ipairs(pat) do
                    if rnd:NextNumber() > (cfg.rest or 0.1) then
                        deg = deg + rnd:NextInteger(-2, 2)
                        if rnd:NextNumber() < 0.35 then
                            deg = cd + L + ({0, 2, 4})[rnd:NextInteger(1, 3)]
                        end
                        deg = math.clamp(deg, lo, hi)
                        voice(buf, n, S(bar * 4 + pos), noteHz(root, sc, deg), dur * beat * (cfg.hold or 1.6), cfg.mel.amp, cfg.mel.kind)
                    end
                    pos = pos + dur
                end
                task.wait()
            end
            -- drum
            if cfg.drums then
                local pat = cfg.drums
                for bar = 0, bars - 1 do
                    for i = 1, #pat do
                        local c = pat:sub(i, i)
                        local s0 = S(bar * 4 + (i - 1) * 4 / #pat)
                        if c == "k" then kick(buf, n, s0, 0.55)
                        elseif c == "t" then tom(buf, n, s0, 0.4)
                        elseif c == "h" then hat(buf, n, s0, 0.12)
                        elseif c == "s" then snare(buf, n, s0, 0.25) end
                    end
                    task.wait()
                end
            end
            -- gema (echo) yang menyambung ke awal supaya loop mulus
            local d = math.floor(beat * 0.75 * SR)
            local out = {}
            for i = 1, n do out[i] = buf[i] end
            for _ = 1, 2 do
                for i = 1, n do
                    out[i] = buf[i] + (cfg.echo or 0.3) * out[(i - 1 - d) % n + 1]
                    brk(i)
                end
            end
            local peak = 0.001
            for i = 1, n do
                local a = math.abs(out[i])
                if a > peak then peak = a end
            end
            local g = 0.8 / peak
            for i = 1, n do out[i] = out[i] * g end
            return out, n
        end
    end
    local DORIAN, PHRYG = {0, 2, 3, 5, 7, 9, 10}, {0, 1, 3, 5, 7, 8, 10}
    GEN.m_fantasi = makeMusic({seed = 11, bpm = 84, root = 261.63, scale = {0, 2, 4, 6, 7, 9, 11},
        prog = {0, 3, 4, 2, 5, 3, 4, 0}, mel = {kind = "bell", amp = 0.16}, pad = {kind = "pad", amp = 0.05},
        bass = {kind = "pluck", amp = 0.12, step = 2}, hold = 2.2, rest = 0.08, echo = 0.38})
    GEN.m_gurun = makeMusic({seed = 23, bpm = 92, root = 293.66, scale = {0, 1, 4, 5, 7, 8, 10},
        prog = {0, 0, 3, 0, 0, 1, 3, 0}, mel = {kind = "flute", amp = 0.2}, pad = {kind = "pad", amp = 0.04},
        bass = {kind = "saw", amp = 0.09, step = 1}, drums = "t.ht.sh.", hold = 1.5, rest = 0.12, echo = 0.35})
    GEN.m_galaksi = makeMusic({seed = 5, bpm = 64, root = 220, scale = DORIAN,
        prog = {0, 5, 3, 4, 0, 5, 6, 4}, mel = {kind = "bell", amp = 0.13}, pad = {kind = "pad", amp = 0.07},
        bass = {kind = "pad", amp = 0.08, step = 4}, rhythm = {{2, 2}, {4}, {1, 1, 2}, {3, 1}},
        hold = 3.5, rest = 0.3, echo = 0.5})
    GEN.m_laut = makeMusic({seed = 31, bpm = 78, root = 329.63, scale = {0, 2, 4, 7, 9},
        prog = {0, 3, 4, 2, 0, 3, 1, 0}, mel = {kind = "pluck", amp = 0.2}, pad = {kind = "pad", amp = 0.05},
        bass = {kind = "pluck", amp = 0.1, step = 2},
        rhythm = {{0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5}, {0.5, 0.5, 1, 0.5, 0.5, 1}},
        hold = 3, rest = 0.05, echo = 0.4})
    GEN.m_lava = makeMusic({seed = 47, bpm = 102, root = 146.83, scale = PHRYG,
        prog = {0, 0, 1, 0, 0, 1, 4, 0}, mel = {kind = "saw", amp = 0.12}, pad = {kind = "pad", amp = 0.05},
        bass = {kind = "saw", amp = 0.14, step = 1}, drums = "k.hk.tsh", hold = 1.1, rest = 0.15, echo = 0.25})
    GEN.m_hutan = makeMusic({seed = 59, bpm = 90, root = 293.66, scale = {0, 2, 4, 5, 7, 9, 10},
        prog = {0, 3, 4, 3, 0, 5, 4, 0}, mel = {kind = "flute", amp = 0.2}, pad = {kind = "pad", amp = 0.04},
        bass = {kind = "pluck", amp = 0.09, step = 2}, hold = 1.4, rest = 0.1, echo = 0.35})
    GEN.m_es = makeMusic({seed = 71, bpm = 80, root = 392, scale = {0, 2, 4, 6, 7, 9, 11},
        prog = {0, 4, 5, 3, 0, 4, 2, 0}, mel = {kind = "bell", amp = 0.15}, pad = {kind = "pad", amp = 0.05},
        rhythm = {{0.5, 0.5, 0.5, 0.5, 1, 1}, {1, 0.5, 0.5, 1, 1}, {0.5, 0.5, 1, 2}},
        hold = 3, rest = 0.1, echo = 0.5})
    GEN.m_bulan = makeMusic({seed = 83, bpm = 66, root = 246.94, scale = {0, 2, 3, 5, 7, 8, 11},
        prog = {0, 0, 5, 4, 0, 0, 5, 4}, mel = {kind = "bell", amp = 0.15}, pad = {kind = "pad", amp = 0.06},
        bass = {kind = "saw", amp = 0.1, step = 4}, drums = "k.k.....",
        rhythm = {{2, 2}, {3, 1}, {1, 1, 2}, {4}}, hold = 3, rest = 0.25, echo = 0.45})
    GEN.m_surga = makeMusic({seed = 97, bpm = 72, root = 261.63, scale = {0, 2, 4, 5, 7, 9, 11},
        prog = {0, 4, 5, 3, 0, 4, 3, 0}, mel = {kind = "choir", amp = 0.12}, pad = {kind = "pad", amp = 0.05},
        bass = {kind = "pluck", amp = 0.1, step = 2}, hold = 2, rest = 0.08, echo = 0.45})

    -- Mengembalikan alamat suara sintesis (rbxasset://...) atau nil kalau executor tidak mendukung.
    function W.Synth(kind)
        if not GEN[kind] or not canSynth() then return nil end
        if W.Assets[kind] then return W.Assets[kind] end
        if W.Making[kind] then
            local t = 0
            while W.Making[kind] and t < 20 do
                task.wait(0.1)
                t = t + 0.1
            end
            return W.Assets[kind]
        end
        W.Making[kind] = true
        local path = "DiiUi_Sounds/" .. kind .. "_" .. SYN_VER .. ".wav"
        local ok, asset = pcall(function()
            pcall(function()
                if makefolder and not (isfolder and isfolder("DiiUi_Sounds")) then makefolder("DiiUi_Sounds") end
            end)
            local exists = false
            pcall(function() exists = isfile and isfile(path) end)
            if not exists then
                W.Status = "🎛 Membuat suara " .. kind .. " (sekali saja, tunggu sebentar)..."
                local buf, n = GEN[kind]()
                writefile(path, toWav(buf, n))
            end
            return (getcustomasset or getsynasset)(path)
        end)
        W.Making[kind] = nil
        if ok and type(asset) == "string" and asset ~= "" then
            W.Assets[kind] = asset
            return asset
        end
        W.SynthErr = tostring(asset)
        return nil
    end

    function W.Halt()
        W.Token = W.Token + 1
        if W.Sound then pcall(function() W.Sound:Destroy() end) W.Sound = nil end
        for _, r in ipairs(W.Rumbles) do pcall(function() r:Destroy() end) end
        W.Rumbles = {}
    end
    -- Petir menggelegar "GRUDUG": 2 lapis (gledek keras + gemuruh dalam yang menyusul), bass dinaikkan.
    -- Dimainkan sekali (bukan loop). ID yang sudah terbukti jalan dipakai lebih dulu.
    local function thunderLayer(mul, speed, delay)
        task.delay(delay, function()
            if not W.Enabled then return end
            local snd = Instance.new("Sound")
            snd.Name = "DiiUiWeatherSound"
            snd.Looped = false
            snd.PlaybackSpeed = speed
            snd.Volume = math.clamp(W.Volume * (mul or 1), 0, 10)
            snd.Parent = SoundService
            pcall(function()
                local eq = Instance.new("EqualizerSoundEffect")
                eq.LowGain, eq.MidGain, eq.HighGain = 6, -3, -9
                eq.Parent = snd
            end)
            W.Rumbles[#W.Rumbles + 1] = snd
            local list = {}
            local c = W.Custom.thunder
            if c and c ~= "" then list[1] = c end
            if W.Good.thunder then list[#list + 1] = W.Good.thunder end
            for _, id in ipairs(W.Defaults.thunder) do
                if id ~= W.Good.thunder then list[#list + 1] = id end
            end
            task.spawn(function()
                local sy = W.Synth("thunder")
                if sy then table.insert(list, 1, sy) end
                for _, id in ipairs(list) do
                    if not snd.Parent then return end
                    snd.SoundId = asrc(id)
                    snd:Play()
                    local t = 0
                    while snd.Parent and t < 4 and not (snd.IsLoaded and snd.TimeLength > 0) do
                        task.wait(0.2)
                        t = t + 0.2
                    end
                    if not snd.Parent then return end
                    if snd.IsLoaded and snd.TimeLength > 0 then
                        W.Good.thunder = id
                        W.ThunderStatus = "⚡ Petir OK (" .. (tostring(id):find("rbxasset", 1, true) and "suara sintesis lokal" or ("ID " .. id)) .. ")"
                        task.delay(snd.TimeLength / math.max(speed, 0.1) + 1, function() pcall(function() snd:Destroy() end) end)
                        return
                    end
                    snd:Stop()
                end
                W.ThunderStatus = "⚠ Semua ID petir gagal dimuat (audio privat / dihapus)."
                pcall(function() snd:Destroy() end)
            end)
        end)
    end
    function W.Thunder(mul)
        if not W.Enabled then return end
        mul = mul or 1
        thunderLayer(mul, 0.9 + math.random() * 0.1, 0)      -- gledek
        thunderLayer(mul * 0.75, 0.6 + math.random() * 0.1, 0.3 + math.random() * 0.4) -- grudug dalam menyusul
    end
    function W.SetEnabled(on)
        W.Enabled = on and true or false
        if W.Enabled then
            if W.Kind then W.Play() end
        else
            W.Halt()
        end
    end
    function W.Stop()
        W.Halt()
        W.Kind = nil
        W.HaltMusic()
        W.MusicKind = nil
    end
    function W.Play()
        W.Halt()
        local kind = W.Kind
        if not kind or not W.Enabled then return end
        local list = idList(kind)
        if #list == 0 and not GEN[kind] then
            W.Status = "Tidak ada ID suara " .. kind .. "."
            return
        end
        local token = W.Token
        local snd = Instance.new("Sound")
        snd.Name = "DiiUiWeatherSound"
        snd.Looped = true
        snd.Volume = math.clamp(W.Volume * (W.Mul or 1), 0, 10)
        snd.Parent = SoundService
        W.Sound = snd
        task.spawn(function()
            local sy = W.Synth(kind)
            if W.Token ~= token then return end
            if sy then table.insert(list, 1, sy) end
            for _, id in ipairs(list) do
                if W.Token ~= token then return end
                snd.SoundId = asrc(id)
                snd:Play()
                local t = 0
                while W.Token == token and t < 4 and not (snd.IsLoaded and snd.TimeLength > 0) do
                    task.wait(0.2)
                    t = t + 0.2
                end
                if W.Token ~= token then return end
                if snd.IsLoaded and snd.TimeLength > 0 then
                    W.Status = "🔊 Memutar suara " .. kind .. (tostring(id):find("rbxasset", 1, true) and " (sintesis lokal)" or (" (ID " .. id .. ")"))
                    return
                end
                snd:Stop()
            end
            if W.Token == token then
                W.Status = "⚠ Semua ID suara " .. kind .. " gagal dimuat (audio privat / dihapus)."
            end
        end)
    end
    function W.Start(kind, mul)
        W.Kind, W.Mul = kind, mul or 1
        W.Play()
    end
    -- ===== LAGU LATAR (loop) =====
    function W.HaltMusic()
        W.MToken = W.MToken + 1
        if W.MSound then pcall(function() W.MSound:Destroy() end) W.MSound = nil end
    end
    function W.PlayMusic()
        W.HaltMusic()
        local kind = W.MusicKind
        if not kind or not W.MEnabled then return end
        local token = W.MToken
        local snd = Instance.new("Sound")
        snd.Name = "DiiUiWeatherSound"
        snd.Looped = true
        snd.Volume = math.clamp(W.MVol, 0, 10)
        snd.Parent = SoundService
        W.MSound = snd
        task.spawn(function()
            W.MStatus = "🎛 Menyiapkan lagu (sekali saja, tunggu sebentar)..."
            local sy = W.Synth(kind)
            if W.MToken ~= token then return end
            if not sy then
                W.MStatus = "⚠ Lagu butuh executor dengan writefile + getcustomasset."
                return
            end
            snd.SoundId = sy
            snd:Play()
            local t = 0
            while W.MToken == token and t < 8 and not (snd.IsLoaded and snd.TimeLength > 0) do
                task.wait(0.2)
                t = t + 0.2
            end
            if W.MToken ~= token then return end
            if snd.IsLoaded and snd.TimeLength > 0 then
                W.MStatus = "🎵 Memutar lagu: " .. kind
            else
                W.MStatus = "⚠ Lagu gagal dimuat oleh executor."
            end
        end)
    end
    function W.StartMusic(kind)
        W.MusicKind = kind
        W.PlayMusic()
    end
    function W.SetMusicEnabled(on)
        W.MEnabled = on and true or false
        if W.MEnabled then
            if W.MusicKind then W.PlayMusic() end
        else
            W.HaltMusic()
            W.MStatus = "Lagu dimatikan."
        end
    end
    function W.SetMusicVolume(v)
        W.MVol = math.clamp(v, 0, 1)
        if W.MSound then W.MSound.Volume = math.clamp(W.MVol, 0, 10) end
    end
    function W.SetVolume(v)
        W.Volume = math.clamp(v, 0, 1)
        if W.Sound then W.Sound.Volume = math.clamp(W.Volume * (W.Mul or 1), 0, 10) end
    end
    Gui.Destroying:Connect(W.Stop)
    return W
end)()

local function stopWeather()
    if shared.DiiWSnd then shared.DiiWSnd.Stop() end
    restoreSnowGround()
    restoreWetGround()
    if weather.Conn then weather.Conn:Disconnect() end
    if weather.Conn2 then weather.Conn2:Disconnect() end
    if weather.Part then pcall(function() weather.Part:Destroy() end) end
    if weather.Bars then pcall(function() weather.Bars:Destroy() end) end
    weather = {}
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    local clouds = terrain and terrain:FindFirstChildOfClass("Clouds")
    if clouds then
        if clouds.Name == "DiiUi_Clouds" then
            clouds:Destroy()
        elseif cloudSaved then
            for k, v in pairs(cloudSaved) do pcall(function() clouds[k] = v end) end
        end
    end
    cloudSaved = nil
end

local function setClouds(cover, density, color)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    local c = terrain:FindFirstChildOfClass("Clouds")
    if not c then
        c = Instance.new("Clouds")
        c.Name = "DiiUi_Clouds"
        c.Parent = terrain
    elseif c.Name ~= "DiiUi_Clouds" and not cloudSaved then
        cloudSaved = {Cover = c.Cover, Density = c.Density, Color = c.Color, Enabled = c.Enabled}
    end
    c.Enabled = true
    c.Cover, c.Density, c.Color = cover, density, color
end

-- Part transparan mengikuti kamera + ParticleEmitter (hujan / salju / debu)
local function startWeather(opts)
    local cam = workspace.CurrentCamera
    if not cam then return end
    local height = opts.Height or 22
    local part = Instance.new("Part")
    part.Name = "DiiUi_Weather"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Transparency = 1
    part.Size = opts.Size or Vector3.new(80, 1, 80)
    part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, height, 0))
    part.Parent = cam
    -- batas rate per emitter: 400 di PC, 100 di HP
    local maxRate = UIS.TouchEnabled and 100 or 400
    for _ = 1, opts.Count or 1 do
        local e = Instance.new("ParticleEmitter")
        for k, v in pairs(opts.Props) do pcall(function() e[k] = v end) end
        pcall(function() e.Rate = math.min(opts.Props.Rate or 100, maxRate) end)
        e.EmissionDirection = opts.Dir or Enum.NormalId.Bottom
        e.Parent = part
    end
    -- emitter tambahan: benda lain di scene yang sama (bintang, kabut, percikan, dll)
    for _, ex in ipairs(opts.Extra or {}) do
        for _ = 1, ex.Count or 1 do
            local e = Instance.new("ParticleEmitter")
            for k, v in pairs(ex.Props) do pcall(function() e[k] = v end) end
            pcall(function() e.Rate = math.min(ex.Props.Rate or 20, maxRate) end)
            e.EmissionDirection = ex.Dir or Enum.NormalId.Bottom
            e.Parent = part
        end
    end
    weather.Part = part
    weather.Conn = RunService.RenderStepped:Connect(function()
        local c = workspace.CurrentCamera
        if not c or not part.Parent then return end
        if part.Parent ~= c then part.Parent = c end
        part.CFrame = CFrame.new(c.CFrame.Position + Vector3.new(0, height, 0))
    end)
    -- suara cuaca (hujan / salju) ikut menyala bersama efek visualnya
    if opts.Sound and shared.DiiWSnd then
        pcall(shared.DiiWSnd.Start, opts.Sound[1], opts.Sound[2])
    end
    if opts.Music and shared.DiiWSnd then
        pcall(shared.DiiWSnd.StartMusic, opts.Music)
    end
end

-- Garis hitam atas-bawah ala film (di bawah UI game)
local function startLetterbox(frac)
    local sg = Instance.new("ScreenGui")
    sg.Name = "DiiUi_Letterbox"
    sg.IgnoreGuiInset = true
    sg.ResetOnSpawn = false
    sg.DisplayOrder = -1
    sg.Parent = LP:WaitForChild("PlayerGui")
    for i = 0, 1 do
        local f = Instance.new("Frame")
        f.BackgroundColor3 = Color3.new(0, 0, 0)
        f.BorderSizePixel = 0
        f.Size = UDim2.new(1, 0, frac, 0)
        f.Position = UDim2.new(0, 0, i == 0 and 0 or 1 - frac, 0)
        f.Parent = sg
    end
    weather.Bars = sg
end

local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"

-- Properti emitter hujan: partikel dipanjangkan (Squash) jadi garis air
local function rainProps(rate, smin, smax, size, tr)
    return {
        Rate = rate,
        Lifetime = NumberRange.new(0.45, 0.6),
        Speed = NumberRange.new(smin, smax),
        Acceleration = Vector3.new(0, -40, 0),
        SpreadAngle = Vector2.new(3, 3),
        Size = NumberSequence.new(size),
        Squash = NumberSequence.new(3),
        Rotation = NumberRange.new(-6, 6),
        Color = ColorSequence.new(Color3.fromRGB(190, 205, 225)),
        Transparency = ns({0, 1}, {0.1, tr}, {0.85, tr}, {1, 1}),
        LightInfluence = 0.6,
        LightEmission = 0.1,
    }
end


-- Matikan blur / depth-of-field milik game (untuk mode HD anti blur), dipulihkan saat Reset
local blurSaved = {}
local function disableGameBlur()
    local function scan(parent)
        for _, v in ipairs(parent:GetChildren()) do
            if (v:IsA("BlurEffect") or v:IsA("DepthOfFieldEffect")) and not v.Name:match("^DiiUi_") then
                if blurSaved[v] == nil then blurSaved[v] = v.Enabled end
                v.Enabled = false
            end
        end
    end
    scan(Lighting)
    if workspace.CurrentCamera then scan(workspace.CurrentCamera) end
end
local function restoreGameBlur()
    for v, was in pairs(blurSaved) do
        if v.Parent then pcall(function() v.Enabled = was end) end
    end
    blurSaved = {}
end

local removeXmasDeco -- diisi di bawah, dekat preset Salju

local function resetLighting()
    stopWeather()
    restoreGameBlur()
    clearDiiEffects()
    if removeXmasDeco then pcall(removeXmasDeco) end
    setLight(oldLighting)
    if atmoSaved and atmoSaved.inst and atmoSaved.inst.Parent then
        for _, k in ipairs(ATMO_PROPS) do pcall(function() atmoSaved.inst[k] = atmoSaved[k] end) end
    end
end

local function setQuality(level)
    pcall(function() settings().Rendering.QualityLevel = level end)
end

local GraphicsPresets = {}

GraphicsPresets.HD = function()
    setLight({Brightness = 3, GlobalShadows = true, FogEnd = 100000})
    addFx("ColorCorrectionEffect", "HD", {Contrast = 0.1, Saturation = 0.15})
end
GraphicsPresets.Low = function()
    setLight({Brightness = 1, GlobalShadows = false, FogEnd = 100000})
    setQuality(1)
end
GraphicsPresets.Horror = function()
    setLight({Brightness = 0.5, ClockTime = 0, FogEnd = 100})
    addFx("ColorCorrectionEffect", "Horror", {TintColor = Color3.fromRGB(180, 190, 210), Contrast = 0.35, Saturation = -0.7})
end
GraphicsPresets.Sunset = function()
    setLight({ClockTime = 18, Brightness = 2})
    addFx("ColorCorrectionEffect", "Sunset", {TintColor = Color3.fromRGB(255, 170, 110)})
end
GraphicsPresets.Night = function()
    setLight({ClockTime = 0, Brightness = 0.5})
end

-- ===== GRAFIK BARU =====
-- 1) Cinematic: warna film, vignette-ish blur halus, bloom, DOF, sun rays
GraphicsPresets.Cinematic = function()
    setLight({Brightness = 2.2, GlobalShadows = true, ExposureCompensation = -0.15,
        ShadowSoftness = 0.3, FogEnd = 100000})
    addFx("ColorCorrectionEffect", "Cinematic", {TintColor = Color3.fromRGB(255, 238, 218),
        Contrast = 0.22, Saturation = -0.08, Brightness = -0.02})
    addFx("BloomEffect", "CinematicBloom", {Intensity = 0.45, Size = 32, Threshold = 1.0})
    addFx("DepthOfFieldEffect", "CinematicDOF", {FarIntensity = 0.18, FocusDistance = 40,
        InFocusRadius = 45, NearIntensity = 0})
    addFx("SunRaysEffect", "CinematicRays", {Intensity = 0.12, Spread = 0.8})
end

-- 2) Kabut: Atmosphere tebal + warna abu kebiruan
GraphicsPresets.Kabut = function()
    setLight({Brightness = 1.6, FogStart = 10, FogEnd = 450, FogColor = Color3.fromRGB(190, 200, 212)})
    local a = getAtmo()
    a.Density = 0.55
    a.Offset = 0.25
    a.Color = Color3.fromRGB(196, 205, 218)
    a.Decay = Color3.fromRGB(150, 160, 175)
    a.Glare = 0
    a.Haze = 2.6
    addFx("ColorCorrectionEffect", "Kabut", {TintColor = Color3.fromRGB(225, 232, 245),
        Saturation = -0.18, Contrast = -0.04})
end

-- 3) Ultra HD: tajam, jernih, bayangan halus, kualitas maks
GraphicsPresets.UltraHD = function()
    setLight({Brightness = 3, GlobalShadows = true, ShadowSoftness = 0.15,
        EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, FogEnd = 100000})
    addFx("ColorCorrectionEffect", "UltraHD", {Contrast = 0.18, Saturation = 0.22, Brightness = 0.02})
    addFx("BloomEffect", "UltraHDBloom", {Intensity = 0.25, Size = 20, Threshold = 1.4})
    addFx("SunRaysEffect", "UltraHDRays", {Intensity = 0.08, Spread = 0.6})
    setQuality(21)
end

-- DLSS 5 / RTX ULTRA HD (simulasi). Roblox tidak punya DLSS atau ray tracing sungguhan; ini memakai
-- pencahayaan Future (paling mendekati RTX), bayangan halus, tone mapping sinematik, bloom, depth of
-- field halus, material 2022, dan kualitas render maksimal. Berat di HP kentang / laptop lemah.
GraphicsPresets.DLSS5 = function()
    local origTech, origMat
    pcall(function()
        if gethiddenproperty then origTech = gethiddenproperty(Lighting, "Technology") end
        if origTech == nil then origTech = Lighting.Technology end
    end)
    pcall(function()
        if sethiddenproperty then sethiddenproperty(Lighting, "Technology", Enum.Technology.Future)
        else Lighting.Technology = Enum.Technology.Future end
    end)
    local MS = game:GetService("MaterialService")
    pcall(function() origMat = MS.Use2022Materials MS.Use2022Materials = true end)
    dlssRestore = function()
        pcall(function()
            if origTech ~= nil then
                if sethiddenproperty then sethiddenproperty(Lighting, "Technology", origTech)
                else Lighting.Technology = origTech end
            end
        end)
        pcall(function() if origMat ~= nil then MS.Use2022Materials = origMat end end)
    end

    setLight({Brightness = 2.8, GlobalShadows = true, ShadowSoftness = 0.12, ExposureCompensation = 0.25,
        EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, FogEnd = 100000})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.22, 0.1, 0.15, 0.7
    a.Color = Color3.fromRGB(198, 214, 236)
    a.Decay = Color3.fromRGB(124, 152, 192)
    addFx("ColorCorrectionEffect", "DLSS5", {Contrast = 0.22, Saturation = 0.26, Brightness = 0.02,
        TintColor = Color3.fromRGB(255, 251, 246)})
    addFx("BloomEffect", "DLSS5Bloom", {Intensity = 0.35, Size = 20, Threshold = 1.0})
    addFx("SunRaysEffect", "DLSS5Rays", {Intensity = 0.1, Spread = 0.8})
    addFx("DepthOfFieldEffect", "DLSS5DOF", {FarIntensity = 0.12, FocusDistance = 45,
        InFocusRadius = 70, NearIntensity = 0})
    setQuality(21)
    pcall(function() settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04 end)
end

-- 4) Anime / Vibrant: warna pekat ceria
GraphicsPresets.Vibrant = function()
    setLight({Brightness = 2.6, GlobalShadows = true, FogEnd = 100000})
    addFx("ColorCorrectionEffect", "Vibrant", {Saturation = 0.55, Contrast = 0.12,
        TintColor = Color3.fromRGB(255, 248, 245)})
    addFx("BloomEffect", "VibrantBloom", {Intensity = 0.3, Size = 24, Threshold = 1.1})
end

-- 5) Cyberpunk Neon: ungu-cyan, gelap, bloom kuat
GraphicsPresets.Cyberpunk = function()
    setLight({Brightness = 1.2, ClockTime = 21, FogEnd = 100000,
        Ambient = Color3.fromRGB(60, 30, 110), OutdoorAmbient = Color3.fromRGB(70, 40, 130)})
    addFx("ColorCorrectionEffect", "Cyberpunk", {TintColor = Color3.fromRGB(220, 170, 255),
        Saturation = 0.35, Contrast = 0.3})
    addFx("BloomEffect", "CyberpunkBloom", {Intensity = 1.0, Size = 40, Threshold = 0.8})
end

-- 6) Vintage: sepia film lama
GraphicsPresets.Vintage = function()
    setLight({Brightness = 1.8, FogEnd = 100000})
    addFx("ColorCorrectionEffect", "Vintage", {TintColor = Color3.fromRGB(255, 224, 180),
        Saturation = -0.45, Contrast = 0.15})
    addFx("BlurEffect", "VintageBlur", {Size = 2})
end


-- ===== GRAFIK SUPER + CUACA =====
GraphicsPresets.SuperHD = function()
    setLight({Brightness = 3.2, GlobalShadows = true, ShadowSoftness = 0.1, ExposureCompensation = 0,
        EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, FogEnd = 100000})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.15, 0.1, 0.1, 0.5
    a.Color = Color3.fromRGB(190, 210, 235)
    a.Decay = Color3.fromRGB(120, 150, 190)
    addFx("ColorCorrectionEffect", "SuperHD", {Contrast = 0.25, Saturation = 0.3, Brightness = 0.02,
        TintColor = Color3.fromRGB(255, 250, 245)})
    addFx("BloomEffect", "SuperHDBloom", {Intensity = 0.3, Size = 24, Threshold = 1.2})
    addFx("SunRaysEffect", "SuperHDRays", {Intensity = 0.12, Spread = 0.7})
    setQuality(21)
end

GraphicsPresets.SuperCinematic = function()
    setLight({ClockTime = 17.4, Brightness = 2.1, GlobalShadows = true, ExposureCompensation = -0.2,
        ShadowSoftness = 0.25, FogEnd = 100000})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.2, 0.4, 1.8
    a.Color = Color3.fromRGB(255, 205, 160)
    a.Decay = Color3.fromRGB(230, 130, 80)
    addFx("ColorCorrectionEffect", "SuperCine", {TintColor = Color3.fromRGB(255, 226, 196),
        Contrast = 0.3, Saturation = 0.05, Brightness = -0.03})
    addFx("BloomEffect", "SuperCineBloom", {Intensity = 0.7, Size = 40, Threshold = 0.9})
    addFx("DepthOfFieldEffect", "SuperCineDOF", {FarIntensity = 0.25, FocusDistance = 35,
        InFocusRadius = 40, NearIntensity = 0})
    addFx("SunRaysEffect", "SuperCineRays", {Intensity = 0.25, Spread = 1})
    setQuality(21)
    startLetterbox(0.11)
end

--====================================
-- DEKORASI NATAL untuk preset Salju (hanya terlihat di layarmu)
-- Topi Santa di kepala + rusa kecil yang jalan di sampingmu + lampu kelap-kelip.
--====================================
local XmasDeco = {Hat = nil, Reindeer = nil, Lights = nil, Conn = nil, CharConn = nil}

-- ===== KEBUN SALJU: boneka salju, rusa & beruang kutub yang berjalan sendiri =====
-- Dibuat prosedural (tanpa Asset ID), hanya terlihat di layarmu. Muncul saat preset Salju aktif.
XmasDeco.Zoo = (function()
    local Z = {Folder = nil, Conn = nil, Animals = {}, Snowmen = {}, Params = nil, LastChar = nil}
    local rng = Random.new()
    local TAU = math.pi * 2

    local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

    local function part(parent, name, size, color, mat, shape)
        local p = Instance.new("Part")
        p.Name = name
        p.Size = size
        p.Color = color
        p.Material = mat or Enum.Material.SmoothPlastic
        if shape then p.Shape = shape end
        p.Anchored = false
        p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
        p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
        p.Parent = parent
        return p
    end

    local function weld(p0, p1, c0)
        local w = Instance.new("Weld")
        w.Part0, w.Part1, w.C0 = p0, p1, c0 or CFrame.new()
        w.Parent = p0
        return w
    end

    local function setFilter()
        local list = {Z.Folder}
        if LP.Character then list[#list + 1] = LP.Character end
        Z.Params.FilterDescendantsInstances = list
        Z.LastChar = LP.Character
    end

    -- tinggi tanah di (x, z); nil kalau air / tidak ada tanah
    local function groundAt(x, z, refY)
        local res = workspace:Raycast(Vector3.new(x, refY + 8, z), Vector3.new(0, -140, 0), Z.Params)
        if res and res.Material ~= Enum.Material.Water then return res.Position.Y end
        return nil
    end

    local function findSpot(center, rmin, rmax)
        for _ = 1, 12 do
            local ang = rng:NextNumber(0, TAU)
            local r = rng:NextNumber(rmin, rmax)
            local x, z = center.X + math.cos(ang) * r, center.Z + math.sin(ang) * r
            local gy = groundAt(x, z, center.Y)
            if gy and math.abs(gy - center.Y) < 14 then return Vector3.new(x, gy, z) end
        end
        return nil
    end

    ---------------- BONEKA SALJU ----------------
    local function poseArm(a, ang)
        a.W.C0 = CFrame.new(a.Side * 1.05, 2.7, 0) * CFrame.Angles(0, 0, a.Side * ang) * CFrame.new(a.Side * 0.95, 0, 0)
    end

    local function buildSnowman()
        local white, black = rgb(248, 250, 255), rgb(25, 25, 28)
        local m = Instance.new("Model")
        m.Name = "Snowman"
        local base = part(m, "Base", Vector3.new(3.4, 3.4, 3.4), white, Enum.Material.Snow, Enum.PartType.Ball)
        base.Anchored = true
        m.PrimaryPart = base
        local mid = part(m, "Mid", Vector3.new(2.5, 2.5, 2.5), white, Enum.Material.Snow, Enum.PartType.Ball)
        weld(base, mid, CFrame.new(0, 2.3, 0))
        local head = part(m, "Head", Vector3.new(1.8, 1.8, 1.8), white, Enum.Material.Snow, Enum.PartType.Ball)
        weld(base, head, CFrame.new(0, 4.1, 0))
        for _, s in ipairs({-1, 1}) do
            local eye = part(m, "Eye", Vector3.new(0.2, 0.2, 0.2), black, nil, Enum.PartType.Ball)
            weld(head, eye, CFrame.new(s * 0.32, 0.22, -0.8))
        end
        local nose = part(m, "Nose", Vector3.new(0.9, 0.22, 0.22), rgb(255, 140, 30), nil, Enum.PartType.Cylinder)
        weld(head, nose, CFrame.new(0, -0.05, -1.0) * CFrame.Angles(0, math.rad(90), 0))
        for i, y in ipairs({2.7, 2.3, 1.9}) do
            local b = part(m, "Button", Vector3.new(0.3, 0.3, 0.3), black, nil, Enum.PartType.Ball)
            weld(base, b, CFrame.new(0, y, i == 2 and -1.2 or -1.15))
        end
        local scarf = part(m, "Scarf", Vector3.new(0.4, 2.0, 2.0), rgb(200, 30, 40), Enum.Material.Fabric, Enum.PartType.Cylinder)
        weld(base, scarf, CFrame.new(0, 3.45, 0) * CFrame.Angles(0, 0, math.rad(90)))
        local brim = part(m, "Brim", Vector3.new(0.15, 1.9, 1.9), black, nil, Enum.PartType.Cylinder)
        weld(base, brim, CFrame.new(0, 4.95, 0) * CFrame.Angles(0, 0, math.rad(90)))
        local crown = part(m, "Crown", Vector3.new(1.0, 1.2, 1.2), black, nil, Enum.PartType.Cylinder)
        weld(base, crown, CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.rad(90)))
        local arms = {}
        for _, side in ipairs({-1, 1}) do
            local arm = part(m, "Arm", Vector3.new(1.9, 0.18, 0.18), rgb(92, 62, 38), Enum.Material.Wood)
            local a = {W = weld(base, arm), Side = side}
            poseArm(a, math.rad(30))
            arms[#arms + 1] = a
        end
        return m, arms
    end

    local function addSnowman(center)
        local spot = findSpot(center, 12, 70)
        if not spot then return end
        local m, arms = buildSnowman()
        local dx, dz = center.X - spot.X, center.Z - spot.Z
        local yaw = math.atan2(-dx, -dz) + rng:NextNumber(-0.6, 0.6) -- menghadap ke arahmu
        m:PivotTo(CFrame.new(spot.X, spot.Y + 1.6, spot.Z) * CFrame.Angles(0, yaw, 0))
        m.Parent = Z.Folder
        Z.Snowmen[#Z.Snowmen + 1] = {Arms = arms, Phase = rng:NextNumber(0, TAU)}
    end

    ---------------- HEWAN ----------------
    local function buildDeer()
        local brown, dark, cream = rgb(150, 105, 66), rgb(112, 76, 46), rgb(236, 224, 205)
        local fab, wood = Enum.Material.Fabric, Enum.Material.Wood
        local m = Instance.new("Model")
        m.Name = "Deer"
        local body = part(m, "Body", Vector3.new(1.4, 1.3, 2.8), brown, fab)
        body.Anchored = true
        m.PrimaryPart = body
        local neck = part(m, "Neck", Vector3.new(0.6, 1.4, 0.6), brown, fab)
        weld(body, neck, CFrame.new(0, 0.7, -1.25) * CFrame.Angles(math.rad(-35), 0, 0))
        local head = part(m, "Head", Vector3.new(0.7, 0.7, 1.1), brown, fab)
        weld(body, head, CFrame.new(0, 1.35, -2.1) * CFrame.Angles(math.rad(15), 0, 0))
        local nose = part(m, "Nose", Vector3.new(0.28, 0.28, 0.28), rgb(20, 20, 20), nil, Enum.PartType.Ball)
        weld(head, nose, CFrame.new(0, -0.05, -0.6))
        for _, s in ipairs({-1, 1}) do
            local ear = part(m, "Ear", Vector3.new(0.12, 0.5, 0.28), dark, fab)
            weld(head, ear, CFrame.new(s * 0.38, 0.4, 0.25) * CFrame.Angles(0, 0, -s * math.rad(35)))
            local ant = part(m, "Antler", Vector3.new(0.1, 1.1, 0.1), rgb(205, 185, 150), wood)
            weld(head, ant, CFrame.new(s * 0.22, 0.85, 0.1) * CFrame.Angles(0, 0, -s * math.rad(18)))
            local br = part(m, "AntlerBranch", Vector3.new(0.08, 0.55, 0.08), rgb(205, 185, 150), wood)
            weld(head, br, CFrame.new(s * 0.34, 0.95, -0.1) * CFrame.Angles(math.rad(-30), 0, -s * math.rad(50)))
        end
        local tail = part(m, "Tail", Vector3.new(0.3, 0.4, 0.25), cream, fab)
        weld(body, tail, CFrame.new(0, 0.4, 1.45))
        local legs = {}
        for _, dx in ipairs({-0.5, 0.5}) do
            for _, dz in ipairs({-1.0, 1.0}) do
                local leg = part(m, "Leg", Vector3.new(0.32, 1.8, 0.32), dark, fab)
                legs[#legs + 1] = {W = weld(body, leg), dx = dx, dz = dz, hy = -0.65, len = 1.8}
            end
        end
        return m, legs, 2.45
    end

    local function buildBear()
        local white, grey, black = rgb(240, 244, 250), rgb(222, 228, 238), rgb(20, 20, 22)
        local fab = Enum.Material.Fabric
        local m = Instance.new("Model")
        m.Name = "PolarBear"
        local body = part(m, "Body", Vector3.new(2.6, 2.2, 3.6), white, fab)
        body.Anchored = true
        m.PrimaryPart = body
        local head = part(m, "Head", Vector3.new(1.5, 1.3, 1.4), white, fab)
        weld(body, head, CFrame.new(0, 0.6, -2.3))
        local snout = part(m, "Snout", Vector3.new(0.8, 0.6, 0.8), grey, fab)
        weld(head, snout, CFrame.new(0, -0.2, -0.95))
        local nose = part(m, "Nose", Vector3.new(0.3, 0.3, 0.3), black, nil, Enum.PartType.Ball)
        weld(snout, nose, CFrame.new(0, 0.12, -0.42))
        for _, s in ipairs({-1, 1}) do
            local eye = part(m, "Eye", Vector3.new(0.16, 0.16, 0.16), black, nil, Enum.PartType.Ball)
            weld(head, eye, CFrame.new(s * 0.42, 0.2, -0.72))
            local ear = part(m, "Ear", Vector3.new(0.45, 0.45, 0.25), grey, fab, Enum.PartType.Ball)
            weld(head, ear, CFrame.new(s * 0.62, 0.72, 0.1))
        end
        local tail = part(m, "Tail", Vector3.new(0.5, 0.5, 0.5), white, fab, Enum.PartType.Ball)
        weld(body, tail, CFrame.new(0, 0.7, 1.85))
        local legs = {}
        for _, dx in ipairs({-0.85, 0.85}) do
            for _, dz in ipairs({-1.25, 1.25}) do
                local leg = part(m, "Leg", Vector3.new(0.95, 1.5, 0.95), white, fab)
                legs[#legs + 1] = {W = weld(body, leg), dx = dx, dz = dz, hy = -1.1, len = 1.5}
            end
        end
        return m, legs, 2.6
    end

    local function pose(a)
        local bob = math.sin(a.Phase * 2) * 0.05 * a.Mv
        for _, l in ipairs(a.Legs) do
            local off = ((l.dx * l.dz) > 0) and 0 or math.pi
            local ang = math.sin(a.Phase + off) * a.Amp * a.Mv
            l.W.C0 = CFrame.new(l.dx, l.hy, l.dz) * CFrame.Angles(ang, 0, 0) * CFrame.new(0, -l.len / 2, 0)
        end
        a.Model:PivotTo(CFrame.new(a.Pos.X, a.Pos.Y + a.BodyH + bob, a.Pos.Z) * CFrame.Angles(0, a.Yaw, 0))
    end

    local function placeAnimal(a, center)
        local spot = findSpot(center, 25, 85)
        if not spot then return false end
        a.Pos, a.GroundY, a.Good = spot, spot.Y, spot
        a.Yaw = rng:NextNumber(0, TAU)
        a.State, a.Timer, a.Mv = "idle", rng:NextNumber(0.5, 4), 0
        return true
    end

    local function addAnimal(kind, center)
        local m, legs, h
        if kind == "bear" then m, legs, h = buildBear() else m, legs, h = buildDeer() end
        local a = {Kind = kind, Model = m, Legs = legs, BodyH = h, Phase = 0, Mv = 0, LastRay = 0,
            Speed = (kind == "bear") and 5 or 7.5, Amp = (kind == "bear") and 0.45 or 0.6}
        if not placeAnimal(a, center) then m:Destroy() return end
        m.Parent = Z.Folder
        pose(a)
        Z.Animals[#Z.Animals + 1] = a
    end

    local function step(a, dt, t, ppos)
        if not a.Model.Parent then return end
        -- terlalu jauh dari kamu: pindah lagi ke sekitarmu
        if ppos and (a.Pos - ppos).Magnitude > 170 then
            if placeAnimal(a, ppos) then pose(a) end
            return
        end
        if a.State == "idle" then
            a.Timer = a.Timer - dt
            if a.Timer <= 0 then
                local picked = false
                for _ = 1, 6 do
                    local ang = rng:NextNumber(0, TAU)
                    local dist = rng:NextNumber(8, 24)
                    local tx, tz = a.Pos.X + math.cos(ang) * dist, a.Pos.Z + math.sin(ang) * dist
                    local gy = groundAt(tx, tz, a.Pos.Y)
                    if gy and math.abs(gy - a.Pos.Y) < 6 then
                        a.Target = Vector3.new(tx, gy, tz)
                        a.State = "walk"
                        picked = true
                        break
                    end
                end
                if not picked then a.Timer = 1.5 end
            end
        else
            local to = Vector3.new(a.Target.X - a.Pos.X, 0, a.Target.Z - a.Pos.Z)
            local d = to.Magnitude
            if d < 1.2 then
                a.State = "idle"
                a.Timer = rng:NextNumber(2.5, 7)
            else
                local dir = to.Unit
                local want = math.atan2(-dir.X, -dir.Z)
                local diff = (want - a.Yaw + math.pi) % TAU - math.pi
                a.Yaw = a.Yaw + math.clamp(diff, -3 * dt, 3 * dt)
                if math.abs(diff) < 1.2 then
                    local fx, fz = -math.sin(a.Yaw), -math.cos(a.Yaw)
                    a.Pos = Vector3.new(a.Pos.X + fx * a.Speed * dt, a.Pos.Y, a.Pos.Z + fz * a.Speed * dt)
                end
            end
        end
        -- ikut kontur tanah (cek tiap 0.1 detik); air / tebing = mundur dan berhenti
        if t - a.LastRay > 0.1 then
            a.LastRay = t
            local gy = groundAt(a.Pos.X, a.Pos.Z, a.Pos.Y)
            if gy and math.abs(gy - a.GroundY) < 7 then
                a.GroundY, a.Good = gy, a.Pos
            elseif a.Good then
                a.Pos = a.Good
                a.State, a.Timer = "idle", 1
            end
        end
        a.Pos = Vector3.new(a.Pos.X, a.Pos.Y + (a.GroundY - a.Pos.Y) * math.min(dt * 10, 1), a.Pos.Z)
        a.Mv = a.Mv + (((a.State == "walk") and 1 or 0) - a.Mv) * math.min(dt * 8, 1)
        a.Phase = a.Phase + dt * a.Speed * 1.5 * (0.2 + 0.8 * a.Mv)
        pose(a)
    end

    function Z.Stop()
        if Z.Conn then Z.Conn:Disconnect() Z.Conn = nil end
        if Z.Folder then pcall(function() Z.Folder:Destroy() end) Z.Folder = nil end
        Z.Animals, Z.Snowmen = {}, {}
    end

    function Z.Start()
        Z.Stop()
        local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        Z.Folder = Instance.new("Folder")
        Z.Folder.Name = "DiiUi_SnowZoo"
        Z.Folder.Parent = workspace
        Z.Params = RaycastParams.new()
        Z.Params.FilterType = Enum.RaycastFilterType.Exclude
        Z.Params.RespectCanCollide = true
        setFilter()
        local c = root.Position
        for _ = 1, 8 do addSnowman(c) end
        for _ = 1, 5 do addAnimal("deer", c) end
        for _ = 1, 3 do addAnimal("bear", c) end
        Z.Conn = RunService.Heartbeat:Connect(function(dt)
            dt = math.min(dt, 0.1)
            local t = os.clock()
            if LP.Character ~= Z.LastChar then setFilter() end
            local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            local ppos = r and r.Position
            for _, a in ipairs(Z.Animals) do
                pcall(step, a, dt, t, ppos)
            end
            -- boneka salju diam (tidak bergerak); hanya rusa & beruang yang berjalan
        end)
    end

    return Z
end)()


local function buildSantaHat()
    local hat = Instance.new("Model")
    hat.Name = "DiiUi_SantaHat"
    local brim = Instance.new("Part")
    brim.Name = "Brim"
    brim.Shape = Enum.PartType.Cylinder
    brim.Size = Vector3.new(0.35, 1.3, 1.3)
    brim.Color = Color3.new(1, 1, 1)
    brim.Material = Enum.Material.Fabric
    brim.CanCollide, brim.CanTouch, brim.CanQuery, brim.Massless, brim.Anchored = false, false, false, true, false
    brim.Parent = hat
    local cone = Instance.new("Part")
    cone.Name = "Cone"
    cone.Shape = Enum.PartType.Block
    local mesh = Instance.new("SpecialMesh")
    mesh.MeshType = Enum.MeshType.FileMesh
    mesh.MeshId = "rbxasset://fonts/cone.mesh" -- cone bawaan Roblox, tanpa perlu Asset ID luar
    mesh.Scale = Vector3.new(1.1, 1.6, 1.1)
    mesh.Parent = cone
    cone.Size = Vector3.new(1, 1, 1)
    cone.Color = Color3.fromRGB(196, 30, 40)
    cone.Material = Enum.Material.Fabric
    cone.CanCollide, cone.CanTouch, cone.CanQuery, cone.Massless, cone.Anchored = false, false, false, true, false
    cone.Parent = hat
    local pom = Instance.new("Part")
    pom.Name = "Pom"
    pom.Shape = Enum.PartType.Ball
    pom.Size = Vector3.new(0.55, 0.55, 0.55)
    pom.Color = Color3.new(1, 1, 1)
    pom.Material = Enum.Material.Fabric
    pom.CanCollide, pom.CanTouch, pom.CanQuery, pom.Massless, pom.Anchored = false, false, false, true, false
    pom.Parent = hat
    local w1 = Instance.new("Weld")
    w1.Part0, w1.Part1 = brim, cone
    w1.C0 = CFrame.new(0, 0.55, 0) * CFrame.Angles(math.rad(90), 0, 0)
    w1.Parent = brim
    local w2 = Instance.new("Weld")
    w2.Part0, w2.Part1 = brim, pom
    w2.C0 = CFrame.new(0, 1.6, -0.35)
    w2.Parent = brim
    hat.PrimaryPart = brim
    return hat, brim
end

local function attachSantaHat(char)
    local head = char and char:FindFirstChild("Head")
    if not head then return nil end
    local hat, brim = buildSantaHat()
    local weld = Instance.new("Weld")
    weld.Name = "DiiUi_Attach"
    weld.Part0, weld.Part1 = head, brim
    weld.C0 = CFrame.new(0, 0.5, 0.05) * CFrame.Angles(math.rad(-6), 0, 0)
    weld.Parent = brim
    hat.Parent = char
    return hat
end

-- Rusa kecil (prosedural, tanpa Asset ID) yang berjalan mengikutimu dari belakang
local function buildReindeer()
    local m = Instance.new("Model")
    m.Name = "DiiUi_Reindeer"
    local body = Instance.new("Part")
    body.Name = "Body"
    body.Size = Vector3.new(1.6, 1.1, 2.2)
    body.Shape = Enum.PartType.Block
    body.Color = Color3.fromRGB(120, 78, 48)
    body.Material = Enum.Material.Fabric
    body.Anchored = true
    body.CanCollide, body.CanTouch, body.CanQuery = false, false, false
    body.Parent = m
    local head = Instance.new("Part")
    head.Name = "Head"
    head.Size = Vector3.new(0.8, 0.8, 0.9)
    head.Color = Color3.fromRGB(132, 88, 54)
    head.Material = Enum.Material.Fabric
    head.Anchored = true
    head.CanCollide, head.CanTouch, head.CanQuery = false, false, false
    head.Parent = m
    local nose = Instance.new("Part")
    nose.Name = "Nose"
    nose.Shape = Enum.PartType.Ball
    nose.Size = Vector3.new(0.3, 0.3, 0.3)
    nose.Color = Color3.fromRGB(220, 30, 30)
    nose.Material = Enum.Material.Neon
    nose.Anchored = true
    nose.CanCollide, nose.CanTouch, nose.CanQuery = false, false, false
    nose.Parent = m
    local light = Instance.new("PointLight")
    light.Color = Color3.fromRGB(255, 60, 60)
    light.Range = 6
    light.Brightness = 2
    light.Parent = nose
    for i, side in ipairs({-1, 1}) do
        local antler = Instance.new("Part")
        antler.Name = "Antler" .. i
        antler.Size = Vector3.new(0.15, 0.7, 0.15)
        antler.Color = Color3.fromRGB(90, 60, 35)
        antler.Material = Enum.Material.Wood
        antler.Anchored = true
        antler.CanCollide, antler.CanTouch, antler.CanQuery = false, false, false
        antler.Parent = m
        antler:SetAttribute("Side", side)
    end
    for i, dx in ipairs({-0.55, 0.55}) do
        for j, dz in ipairs({-0.8, 0.8}) do
            local leg = Instance.new("Part")
            leg.Name = "Leg" .. i .. j
            leg.Size = Vector3.new(0.22, 1, 0.22)
            leg.Color = Color3.fromRGB(100, 68, 42)
            leg.Material = Enum.Material.Fabric
            leg.Anchored = true
            leg.CanCollide, leg.CanTouch, leg.CanQuery = false, false, false
            leg.Parent = m
            leg:SetAttribute("DX", dx)
            leg:SetAttribute("DZ", dz)
        end
    end
    m.PrimaryPart = body
    return m
end

local function spawnReindeer()
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local m = buildReindeer()
    local startCf = root.CFrame * CFrame.new(3, 0, 4)
    m:PivotTo(startCf)
    m.Parent = workspace
    return m
end

local function updateReindeer(m, t, dt)
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local body = m:FindFirstChild("Body")
    if not (root and body) then return end
    -- selalu mengikuti agak di belakang-samping kamu, dengan sedikit jeda biar hidup
    local targetCf = root.CFrame * CFrame.new(3.2, 0, 3.5)
    local cur = XmasDeco.ReindeerCF or body.CFrame
    local alpha = 1 - math.exp(-dt * 3.2)
    local newPos = cur.Position:Lerp(targetCf.Position, alpha)
    local lookDir = (targetCf.Position - newPos)
    local flat = Vector3.new(lookDir.X, 0, lookDir.Z)
    local facing = flat.Magnitude > 0.1 and CFrame.lookAt(newPos, newPos + flat) or CFrame.new(newPos)
    local bob = math.sin(t * 4) * 0.08
    local finalCf = facing * CFrame.new(0, 1.6 + bob, 0)
    XmasDeco.ReindeerCF = finalCf
    body.CFrame = finalCf
    local head = m:FindFirstChild("Head")
    if head then head.CFrame = finalCf * CFrame.new(0, 0.55, -1.3) end
    local nose = m:FindFirstChild("Nose")
    if nose then nose.CFrame = finalCf * CFrame.new(0, 0.5, -1.75) end
    for i = 1, 2 do
        local a = m:FindFirstChild("Antler" .. i)
        if a then
            local side = a:GetAttribute("Side") or 1
            a.CFrame = finalCf * CFrame.new(0.25 * side, 1.0, -1.3) * CFrame.Angles(math.rad(20 * side), 0, math.rad(25 * side))
        end
    end
    for i = 1, 2 do
        for j = 1, 2 do
            local leg = m:FindFirstChild("Leg" .. i .. j)
            if leg then
                local dx, dz = leg:GetAttribute("DX") or 0, leg:GetAttribute("DZ") or 0
                local step = math.sin(t * 6 + (dx + dz) * 2) * 0.15
                leg.CFrame = finalCf * CFrame.new(dx, -0.55 + math.abs(step), dz)
            end
        end
    end
end
-- Lampu natal kelap-kelip mengorbit pelan di atas kepalamu
local function spawnXmasLights()
    local holder = Instance.new("Part")
    holder.Name = "DiiUi_XmasLightsRig"
    holder.Size = Vector3.new(0.2, 0.2, 0.2)
    holder.Transparency = 1
    holder.Anchored = true
    holder.CanCollide, holder.CanTouch, holder.CanQuery = false, false, false
    holder.Parent = workspace
    local colors = {
        Color3.fromRGB(220, 40, 40), Color3.fromRGB(40, 170, 80),
        Color3.fromRGB(255, 210, 60), Color3.fromRGB(60, 140, 230),
    }
    local bulbs = {}
    for i = 1, 8 do
        local b = Instance.new("Part")
        b.Name = "Bulb"
        b.Shape = Enum.PartType.Ball
        b.Size = Vector3.new(0.22, 0.22, 0.22)
        b.Material = Enum.Material.Neon
        b.Color = colors[((i - 1) % #colors) + 1]
        b.Anchored = true
        b.CanCollide, b.CanTouch, b.CanQuery = false, false, false
        b.Parent = holder
        local pl = Instance.new("PointLight")
        pl.Color = b.Color
        pl.Range = 5
        pl.Brightness = 1.5
        pl.Parent = b
        table.insert(bulbs, {Part = b, Light = pl, Offset = (i - 1) / 8 * math.pi * 2})
    end
    return holder, bulbs
end

local function updateXmasLights(rig, t)
    local char = LP.Character
    local head = char and char:FindFirstChild("Head")
    if not (rig and head) then return end
    for _, b in ipairs(rig.Bulbs or {}) do
        local ang = b.Offset + t * 1.1
        local pos = head.CFrame.Position + Vector3.new(math.cos(ang) * 1.6, 1.3 + math.sin(t * 2 + b.Offset) * 0.1, math.sin(ang) * 1.6)
        b.Part.CFrame = CFrame.new(pos)
        b.Light.Brightness = 1 + math.sin(t * 5 + b.Offset * 3) * 0.9
    end
end

local function createXmasDeco()
    removeXmasDeco()
    -- topi Santa di kepala dihilangkan (permintaan)
    XmasDeco.Reindeer = spawnReindeer()
    -- lampu natal di atas kepala dihilangkan (permintaan)
    XmasDeco.Active = true
    pcall(XmasDeco.Zoo.Start)
    local t0 = os.clock()
    XmasDeco.Conn = RunService.Heartbeat:Connect(function(dt)
        local t = os.clock() - t0
        if XmasDeco.Reindeer and XmasDeco.Reindeer.Parent then
            pcall(updateReindeer, XmasDeco.Reindeer, t, dt)
        end
        if XmasDeco.Lights and XmasDeco.Lights.Parent then
            pcall(updateXmasLights, XmasDeco.Lights, t)
        end
    end)
end

Gui.Destroying:Connect(function() pcall(removeXmasDeco) end)

removeXmasDeco = function()
    XmasDeco.Active = false
    if XmasDeco.Conn then XmasDeco.Conn:Disconnect() XmasDeco.Conn = nil end
    if XmasDeco.CharConn then XmasDeco.CharConn:Disconnect() XmasDeco.CharConn = nil end
    if XmasDeco.Hat then pcall(function() XmasDeco.Hat:Destroy() end) XmasDeco.Hat = nil end
    if XmasDeco.Reindeer then pcall(function() XmasDeco.Reindeer:Destroy() end) XmasDeco.Reindeer = nil end
    if XmasDeco.Lights then pcall(function() XmasDeco.Lights:Destroy() end) XmasDeco.Lights = nil end
    pcall(XmasDeco.Zoo.Stop)
    XmasDeco.ReindeerCF = nil
end

-- Salju: salju turun + langit putih kebiruan + dekorasi Natal (topi, rusa, lampu)
GraphicsPresets.Salju = function()
    setLight({ClockTime = 13, Brightness = 2.2, GlobalShadows = true, ExposureCompensation = 0.15,
        FogStart = 30, FogEnd = 650, FogColor = Color3.fromRGB(215, 225, 238),
        Ambient = Color3.fromRGB(110, 125, 150), OutdoorAmbient = Color3.fromRGB(150, 165, 190)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.4, 0.15, 0, 1.8
    a.Color = Color3.fromRGB(225, 233, 245)
    a.Decay = Color3.fromRGB(180, 195, 215)
    addFx("ColorCorrectionEffect", "Salju", {TintColor = Color3.fromRGB(225, 236, 255),
        Saturation = -0.25, Contrast = 0.08, Brightness = 0.05})
    addFx("BloomEffect", "SaljuBloom", {Intensity = 0.35, Size = 28, Threshold = 1.1})
    setClouds(0.85, 0.7, Color3.fromRGB(235, 240, 248))
    applySnowGround()
    startWeather({Sound = {"snow", 0.8}, Size = Vector3.new(90, 1, 90), Height = 24, Count = 3, Props = {
        Texture = SMOKE_TEX, Rate = 140,
        Color = ColorSequence.new(Color3.new(1, 1, 1)),
        Size = NumberSequence.new(0.28),
        Transparency = ns({0, 1}, {0.08, 0.15}, {0.9, 0.15}, {1, 1}),
        Lifetime = NumberRange.new(7, 10), Speed = NumberRange.new(2, 4),
        SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(1.2, -1.2, 0.4),
        Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
        LightInfluence = 0.2, LightEmission = 0.3,
    }})
    pcall(createXmasDeco)
end

-- Kemarau: terik, kering, berdebu, langit hampir tanpa awan
GraphicsPresets.Kemarau = function()
    setLight({ClockTime = 12.5, Brightness = 3.4, GlobalShadows = true, ExposureCompensation = 0.1,
        FogStart = 200, FogEnd = 2500, FogColor = Color3.fromRGB(240, 215, 170),
        Ambient = Color3.fromRGB(120, 100, 75), OutdoorAmbient = Color3.fromRGB(150, 130, 100)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.28, 0.2, 0.6, 2.2
    a.Color = Color3.fromRGB(240, 215, 170)
    a.Decay = Color3.fromRGB(210, 150, 90)
    addFx("ColorCorrectionEffect", "Kemarau", {TintColor = Color3.fromRGB(255, 226, 170),
        Contrast = 0.2, Saturation = -0.05, Brightness = 0.03})
    addFx("BloomEffect", "KemarauBloom", {Intensity = 0.5, Size = 30, Threshold = 0.95})
    addFx("SunRaysEffect", "KemarauRays", {Intensity = 0.25, Spread = 1})
    setClouds(0.08, 0.2, Color3.fromRGB(255, 245, 225))
    -- debu tipis melayang di sekitar kamera
    startWeather({Size = Vector3.new(70, 8, 70), Height = 3, Count = 1, Props = {
        Texture = SMOKE_TEX, Rate = 30,
        Color = ColorSequence.new(Color3.fromRGB(205, 175, 125)),
        Size = ns({0, 0.2}, {0.5, 0.9}, {1, 0.2}),
        Transparency = ns({0, 1}, {0.2, 0.82}, {0.8, 0.82}, {1, 1}),
        Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(1, 3),
        SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(1.5, 0.3, 0.5),
        Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
        LightInfluence = 0.6,
    }})
end

-- Hujan gerimis: ringan, langit abu terang
GraphicsPresets.Gerimis = function()
    setLight({ClockTime = 16, Brightness = 1.7, ExposureCompensation = -0.1,
        FogStart = 40, FogEnd = 900, FogColor = Color3.fromRGB(175, 185, 196),
        Ambient = Color3.fromRGB(95, 105, 120), OutdoorAmbient = Color3.fromRGB(125, 135, 150)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.35, 0.1, 0, 1.6
    a.Color = Color3.fromRGB(180, 190, 202)
    a.Decay = Color3.fromRGB(140, 150, 165)
    addFx("ColorCorrectionEffect", "Gerimis", {TintColor = Color3.fromRGB(210, 222, 235),
        Saturation = -0.18, Contrast = 0.05})
    setClouds(0.7, 0.55, Color3.fromRGB(200, 206, 214))
    applyWetGround(0.6)
    startWeather({Sound = {"rain", 0.45}, Size = Vector3.new(70, 1, 70), Height = 22, Count = 2, Props = rainProps(55, 45, 60, 0.35, 0.55)})
end

-- Gemuruh petir berkala (suara "grudug" dari jauh) untuk preset hujan deras
GraphicsPresets._Rumble = function(minS, maxS, mul)
    local nextAt = os.clock() + math.random(minS, maxS)
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if os.clock() < nextAt then return end
        nextAt = os.clock() + math.random(minS, maxS)
        if shared.DiiWSnd then pcall(shared.DiiWSnd.Thunder, mul) end
    end)
end

-- Hujan deras: gelap, lebat, kabut tipis
GraphicsPresets.HujanDeras = function()
    setLight({ClockTime = 15, Brightness = 1.0, ExposureCompensation = -0.3,
        FogStart = 40, FogEnd = 350, FogColor = Color3.fromRGB(110, 120, 135),
        Ambient = Color3.fromRGB(80, 90, 105), OutdoorAmbient = Color3.fromRGB(100, 110, 125)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.45, 0.1, 0, 2.4
    a.Color = Color3.fromRGB(150, 160, 175)
    a.Decay = Color3.fromRGB(100, 110, 125)
    addFx("ColorCorrectionEffect", "HujanDeras", {TintColor = Color3.fromRGB(190, 203, 220),
        Saturation = -0.3, Contrast = 0.12})
    setClouds(0.95, 0.9, Color3.fromRGB(120, 128, 140))
    applyWetGround(1.0)
    startWeather({Sound = {"rain", 1.0}, Size = Vector3.new(80, 1, 80), Height = 22, Count = 4, Props = rainProps(400, 70, 90, 0.45, 0.45)})
    GraphicsPresets._Rumble(10, 25, 0.8)
end

-- Hujan deras + kabut tebal: jarak pandang pendek
GraphicsPresets.HujanKabut = function()
    setLight({ClockTime = 15, Brightness = 0.85, ExposureCompensation = -0.35,
        FogStart = 0, FogEnd = 140, FogColor = Color3.fromRGB(135, 145, 158),
        Ambient = Color3.fromRGB(85, 95, 110), OutdoorAmbient = Color3.fromRGB(105, 115, 130)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.7, 0.3, 0, 3.5
    a.Color = Color3.fromRGB(160, 170, 182)
    a.Decay = Color3.fromRGB(110, 120, 135)
    addFx("ColorCorrectionEffect", "HujanKabut", {TintColor = Color3.fromRGB(175, 190, 205),
        Saturation = -0.35, Contrast = 0.08})
    setClouds(0.95, 0.9, Color3.fromRGB(125, 133, 145))
    applyWetGround(1.0)
    startWeather({Sound = {"rain", 1.0}, Size = Vector3.new(80, 1, 80), Height = 22, Count = 4, Props = rainProps(400, 70, 90, 0.45, 0.5)})
    GraphicsPresets._Rumble(10, 25, 0.8)
end


-- ===== GRAFIK BARU 2 =====
-- Senja: matahari terbenam, langit oranye-pink
GraphicsPresets.Senja = function()
    setLight({ClockTime = 18.2, Brightness = 2.3, GlobalShadows = true, ExposureCompensation = -0.05,
        FogStart = 300, FogEnd = 4000, FogColor = Color3.fromRGB(255, 170, 120),
        Ambient = Color3.fromRGB(120, 85, 95), OutdoorAmbient = Color3.fromRGB(165, 110, 115),
        ColorShift_Top = Color3.fromRGB(255, 170, 110)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.25, 0.8, 1.6
    a.Color = Color3.fromRGB(255, 175, 120)
    a.Decay = Color3.fromRGB(255, 110, 95)
    addFx("ColorCorrectionEffect", "Senja", {TintColor = Color3.fromRGB(255, 200, 170),
        Contrast = 0.18, Saturation = 0.12})
    addFx("BloomEffect", "SenjaBloom", {Intensity = 0.6, Size = 36, Threshold = 0.9})
    addFx("SunRaysEffect", "SenjaRays", {Intensity = 0.3, Spread = 1})
    setClouds(0.35, 0.5, Color3.fromRGB(255, 190, 160))
end

-- HD anti blur: tajam maksimal, blur/DOF game dimatikan, kabut udara dihilangkan
GraphicsPresets.HDAntiBlur = function()
    disableGameBlur()
    setLight({Brightness = 3, GlobalShadows = true, ShadowSoftness = 0.05, ExposureCompensation = 0,
        EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, FogStart = 0, FogEnd = 100000})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.05, 0, 0, 0
    addFx("ColorCorrectionEffect", "HDAntiBlur", {Contrast = 0.22, Saturation = 0.2, Brightness = 0})
    setQuality(21)
end

-- Cinematic + kabut: warna film, garis film, kabut tebal melayang
GraphicsPresets.CinematicKabut = function()
    setLight({ClockTime = 17, Brightness = 1.8, ExposureCompensation = -0.2, GlobalShadows = true,
        ShadowSoftness = 0.3, FogStart = 15, FogEnd = 380, FogColor = Color3.fromRGB(205, 200, 205),
        Ambient = Color3.fromRGB(110, 100, 110), OutdoorAmbient = Color3.fromRGB(140, 130, 140)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.55, 0.25, 0.3, 2.8
    a.Color = Color3.fromRGB(215, 205, 205)
    a.Decay = Color3.fromRGB(190, 150, 130)
    addFx("ColorCorrectionEffect", "CineKabut", {TintColor = Color3.fromRGB(255, 232, 210),
        Contrast = 0.28, Saturation = -0.12, Brightness = -0.02})
    addFx("BloomEffect", "CineKabutBloom", {Intensity = 0.8, Size = 44, Threshold = 0.85})
    addFx("DepthOfFieldEffect", "CineKabutDOF", {FarIntensity = 0.3, FocusDistance = 30,
        InFocusRadius = 35, NearIntensity = 0})
    addFx("SunRaysEffect", "CineKabutRays", {Intensity = 0.15, Spread = 1})
    setClouds(0.5, 0.6, Color3.fromRGB(225, 220, 225))
    setQuality(21)
    startLetterbox(0.11)
    -- kabut tipis melayang di sekitar kamera
    startWeather({Size = Vector3.new(80, 6, 80), Height = 2, Count = 2, Props = {
        Texture = SMOKE_TEX, Rate = 18,
        Color = ColorSequence.new(Color3.fromRGB(225, 225, 232)),
        Size = ns({0, 6}, {0.5, 12}, {1, 14}),
        Transparency = ns({0, 1}, {0.25, 0.86}, {0.75, 0.86}, {1, 1}),
        Lifetime = NumberRange.new(9, 12), Speed = NumberRange.new(0.5, 1.5),
        SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.6, 0, 0.3),
        Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6),
        LightInfluence = 0.8,
    }})
end

-- Cinematic + hujan (suasana galau): biru gelap, murung, hujan, garis film
GraphicsPresets.CinematicGalau = function()
    setLight({ClockTime = 19.2, Brightness = 1.2, ExposureCompensation = -0.35, GlobalShadows = true,
        ShadowSoftness = 0.3, FogStart = 30, FogEnd = 500, FogColor = Color3.fromRGB(95, 110, 135),
        Ambient = Color3.fromRGB(60, 72, 95), OutdoorAmbient = Color3.fromRGB(80, 95, 120)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.45, 0.2, 0, 2.2
    a.Color = Color3.fromRGB(120, 135, 160)
    a.Decay = Color3.fromRGB(70, 85, 115)
    addFx("ColorCorrectionEffect", "CineGalau", {TintColor = Color3.fromRGB(190, 210, 240),
        Contrast = 0.3, Saturation = -0.35, Brightness = -0.03})
    addFx("BloomEffect", "CineGalauBloom", {Intensity = 0.9, Size = 44, Threshold = 0.8})
    addFx("DepthOfFieldEffect", "CineGalauDOF", {FarIntensity = 0.3, FocusDistance = 28,
        InFocusRadius = 30, NearIntensity = 0})
    setClouds(0.95, 0.85, Color3.fromRGB(90, 100, 118))
    setQuality(21)
    startLetterbox(0.12)
    applyWetGround(0.9)
    startWeather({Sound = {"rain", 0.7}, Size = Vector3.new(80, 1, 80), Height = 22, Count = 3, Props = rainProps(250, 60, 80, 0.4, 0.45)})
end

-- ===== GRAFIK BARU 3 =====
-- Aurora: malam berbintang, pita cahaya hijau-ungu menari di langit
GraphicsPresets.Aurora = function()
    setLight({ClockTime = 0, Brightness = 0.7, GlobalShadows = true, ExposureCompensation = 0.1,
        FogStart = 100, FogEnd = 2600, FogColor = Color3.fromRGB(12, 24, 44),
        Ambient = Color3.fromRGB(40, 62, 92), OutdoorAmbient = Color3.fromRGB(45, 78, 108),
        ColorShift_Top = Color3.fromRGB(70, 255, 170)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.25, 0.1, 0, 0.8
    a.Color = Color3.fromRGB(25, 45, 80)
    a.Decay = Color3.fromRGB(20, 70, 90)
    addFx("ColorCorrectionEffect", "Aurora", {TintColor = Color3.fromRGB(205, 255, 235),
        Saturation = 0.25, Contrast = 0.15, Brightness = -0.02})
    addFx("BloomEffect", "AuroraBloom", {Intensity = 0.85, Size = 42, Threshold = 0.9})
    setClouds(0.12, 0.3, Color3.fromRGB(110, 150, 190))
    -- pita aurora: partikel raksasa bercahaya tinggi di atas kamera, warna hijau > cyan > ungu > pink
    startWeather({Size = Vector3.new(520, 1, 520), Height = 150, Count = 3, Props = {
        Texture = SMOKE_TEX, Rate = 5,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 255, 160)),
            ColorSequenceKeypoint.new(0.4, Color3.fromRGB(60, 220, 255)),
            ColorSequenceKeypoint.new(0.75, Color3.fromRGB(170, 90, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 120, 200)),
        }),
        Size = ns({0, 60}, {0.5, 115}, {1, 70}),
        Transparency = ns({0, 1}, {0.25, 0.7}, {0.75, 0.78}, {1, 1}),
        Lifetime = NumberRange.new(14, 18), Speed = NumberRange.new(1, 3),
        SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(1.2, 0, 0.6),
        Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-3, 3),
        LightInfluence = 0, LightEmission = 1,
    }})
end

-- Sakura: sore keemasan berwarna pink, kelopak bunga berguguran
GraphicsPresets.Sakura = function()
    setLight({ClockTime = 16.8, Brightness = 2.4, GlobalShadows = true, ExposureCompensation = 0.1,
        FogStart = 120, FogEnd = 2200, FogColor = Color3.fromRGB(255, 214, 224),
        Ambient = Color3.fromRGB(125, 95, 105), OutdoorAmbient = Color3.fromRGB(170, 130, 140),
        ColorShift_Top = Color3.fromRGB(255, 190, 205)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.2, 0.5, 1.4
    a.Color = Color3.fromRGB(255, 218, 226)
    a.Decay = Color3.fromRGB(255, 160, 185)
    addFx("ColorCorrectionEffect", "Sakura", {TintColor = Color3.fromRGB(255, 226, 236),
        Saturation = 0.2, Contrast = 0.12, Brightness = 0.02})
    addFx("BloomEffect", "SakuraBloom", {Intensity = 0.55, Size = 34, Threshold = 0.95})
    addFx("SunRaysEffect", "SakuraRays", {Intensity = 0.2, Spread = 1})
    setClouds(0.4, 0.45, Color3.fromRGB(255, 225, 232))
    startWeather({Sound = {"birds", 0.7}, Size = Vector3.new(80, 1, 80), Height = 18, Count = 3, Props = {
        Texture = SMOKE_TEX, Rate = 45,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 190, 210)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 225, 234)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 170, 195)),
        }),
        Size = ns({0, 0.35}, {0.5, 0.5}, {1, 0.3}),
        Squash = NumberSequence.new(1.2),
        Transparency = ns({0, 1}, {0.1, 0.1}, {0.85, 0.15}, {1, 1}),
        Lifetime = NumberRange.new(7, 11), Speed = NumberRange.new(1, 3),
        SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(2.2, -1.6, 1.0),
        Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
        LightInfluence = 0.3, LightEmission = 0.25,
    }})
end

-- Badai Petir: hujan badai gelap + kilat menyambar acak dengan kilatan layar
GraphicsPresets.BadaiPetir = function()
    setLight({ClockTime = 18.5, Brightness = 0.9, ExposureCompensation = -0.4, GlobalShadows = true,
        FogStart = 20, FogEnd = 300, FogColor = Color3.fromRGB(70, 78, 95),
        Ambient = Color3.fromRGB(55, 62, 80), OutdoorAmbient = Color3.fromRGB(70, 80, 100)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.5, 0.1, 0, 2.8
    a.Color = Color3.fromRGB(110, 120, 140)
    a.Decay = Color3.fromRGB(60, 68, 90)
    addFx("ColorCorrectionEffect", "BadaiPetir", {TintColor = Color3.fromRGB(170, 185, 215),
        Saturation = -0.35, Contrast = 0.2})
    setClouds(1, 1, Color3.fromRGB(70, 76, 90))
    applyWetGround(1.0)
    startWeather({Sound = {"rain", 1.0}, Size = Vector3.new(80, 1, 80), Height = 22, Count = 4,
        Props = rainProps(400, 75, 95, 0.45, 0.45)})
    -- kilat: layar menyala putih kebiruan 1-3 kali, tiap 3-9 detik
    local flash = addFx("ColorCorrectionEffect", "PetirFlash", {Brightness = 0, TintColor = Color3.fromRGB(215, 225, 255)})
    local nextAt = os.clock() + 3
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if os.clock() < nextAt then return end
        nextAt = os.clock() + math.random(30, 90) / 10
        -- guntur menggelegar menyusul sesaat setelah kilat
        task.delay(0.3 + math.random() * 1.5, function()
            if flash.Parent and shared.DiiWSnd then pcall(shared.DiiWSnd.Thunder, 1.3) end
        end)
        task.spawn(function()
            for _ = 1, math.random(1, 3) do
                if not flash.Parent then return end
                flash.Brightness = 0.5 + math.random() * 0.25
                task.wait(0.05 + math.random() * 0.05)
                if not flash.Parent then return end
                flash.Brightness = 0.08
                task.wait(0.07)
            end
            if flash.Parent then flash.Brightness = 0 end
        end)
    end)
end

-- =====================================================================
-- EFEK SUPER BARU: scene lengkap = cahaya + partikel (benda) + suara
-- =====================================================================
-- Kembang api: ledakan warna-warni di langit, dipakai preset Lampion
GraphicsPresets._Firework = function(host)
    local cam = workspace.CurrentCamera
    if not cam or not host or not host.Parent then return end
    local ang = math.random() * math.pi * 2
    local dist = 110 + math.random() * 120
    local pos = cam.CFrame.Position + Vector3.new(math.cos(ang) * dist, 80 + math.random() * 60, math.sin(ang) * dist)
    local b = Instance.new("Part")
    b.Anchored = true
    b.CanCollide = false
    b.CanQuery = false
    b.CanTouch = false
    b.CastShadow = false
    b.Transparency = 1
    b.Size = Vector3.new(1, 1, 1)
    b.CFrame = CFrame.new(pos)
    b.Parent = host
    local h = math.random()
    local e = Instance.new("ParticleEmitter")
    e.Rate = 0
    e.Lifetime = NumberRange.new(1.5, 2.1)
    e.Speed = NumberRange.new(32, 52)
    e.SpreadAngle = Vector2.new(360, 360)
    e.Acceleration = Vector3.new(0, -14, 0)
    e.Drag = 1.6
    e.Size = ns({0, 4}, {0.6, 2.5}, {1, 0.3})
    e.Color = ColorSequence.new(Color3.fromHSV(h, 0.85, 1), Color3.fromHSV((h + 0.15) % 1, 0.7, 1))
    e.LightEmission = 1
    e.LightInfluence = 0
    e.Transparency = ns({0, 0}, {0.7, 0.2}, {1, 1})
    e.Parent = b
    e:Emit(130)
    game:GetService("Debris"):AddItem(b, 3.5)
end

-- 1) Hujan Meteor: langit malam, bintang berkelip, meteor melesat
GraphicsPresets.HujanMeteor = function()
    setLight({ClockTime = 0, Brightness = 0.35, GlobalShadows = true, ExposureCompensation = 0.25,
        FogStart = 200, FogEnd = 4000, FogColor = Color3.fromRGB(8, 12, 30),
        Ambient = Color3.fromRGB(35, 45, 85), OutdoorAmbient = Color3.fromRGB(40, 55, 100),
        ColorShift_Top = Color3.fromRGB(90, 120, 255)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.15, 0.1, 0, 0.4
    a.Color = Color3.fromRGB(20, 30, 65)
    a.Decay = Color3.fromRGB(15, 25, 70)
    addFx("ColorCorrectionEffect", "HujanMeteor", {TintColor = Color3.fromRGB(200, 215, 255),
        Saturation = 0.2, Contrast = 0.18})
    addFx("BloomEffect", "HujanMeteorBloom", {Intensity = 0.9, Size = 36, Threshold = 0.8})
    setClouds(0.1, 0.25, Color3.fromRGB(70, 90, 140))
    startWeather({Sound = {"crickets", 0.35}, Size = Vector3.new(520, 1, 520), Height = 130, Count = 1,
        Props = {
            Rate = 1.4, Lifetime = NumberRange.new(1.0, 1.5), Speed = NumberRange.new(110, 150),
            Acceleration = Vector3.new(70, -25, 20), SpreadAngle = Vector2.new(6, 6),
            Orientation = Enum.ParticleOrientation.VelocityParallel,
            Size = ns({0, 3.4}, {0.3, 2.4}, {1, 0}), Squash = NumberSequence.new(5),
            Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 200, 255)),
            Transparency = ns({0, 1}, {0.1, 0}, {0.7, 0.2}, {1, 1}),
            LightEmission = 1, LightInfluence = 0,
        },
        Extra = {{Count = 1, Props = {   -- bintang berkelip, terkunci seperti skybox
            Rate = 28, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(0, 0),
            LockedToPart = true, SpreadAngle = Vector2.new(0, 0),
            Size = ns({0, 0}, {0.5, 1.2}, {1, 0}),
            Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 215, 255)),
            Transparency = ns({0, 1}, {0.25, 0.05}, {0.75, 0.3}, {1, 1}),
            LightEmission = 1, LightInfluence = 0,
        }}},
    })
end

-- 2) Kunang-Kunang: malam sejuk, ratusan titik cahaya melayang + kabut tipis + jangkrik
GraphicsPresets.Kunang = function()
    setLight({ClockTime = 20.5, Brightness = 0.8, GlobalShadows = true, ExposureCompensation = 0.1,
        FogStart = 30, FogEnd = 700, FogColor = Color3.fromRGB(20, 40, 45),
        Ambient = Color3.fromRGB(40, 70, 75), OutdoorAmbient = Color3.fromRGB(45, 80, 85)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.4, 0.1, 0, 1.4
    a.Color = Color3.fromRGB(70, 110, 110)
    a.Decay = Color3.fromRGB(30, 70, 70)
    addFx("ColorCorrectionEffect", "Kunang", {TintColor = Color3.fromRGB(200, 235, 225),
        Saturation = 0.1, Contrast = 0.15})
    addFx("BloomEffect", "KunangBloom", {Intensity = 1.0, Size = 40, Threshold = 0.8})
    setClouds(0.25, 0.4, Color3.fromRGB(60, 85, 100))
    startWeather({Sound = {"crickets", 0.8}, Size = Vector3.new(70, 12, 70), Height = 3, Count = 2,
        Props = {
            Rate = 14, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.3, 1.4),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.3, 0.5, 0.2),
            Size = ns({0, 0}, {0.2, 0.5}, {0.5, 0.25}, {0.8, 0.5}, {1, 0}),
            Color = ColorSequence.new(Color3.fromRGB(235, 255, 110), Color3.fromRGB(150, 255, 130)),
            Transparency = ns({0, 1}, {0.15, 0.05}, {0.5, 0.3}, {0.85, 0.05}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-40, 40),
        },
        Extra = {{Count = 1, Props = {   -- kabut tipis ground-level
            Texture = SMOKE_TEX, Rate = 5, Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.4, 1),
            SpreadAngle = Vector2.new(180, 180), Size = ns({0, 14}, {1, 24}),
            Color = ColorSequence.new(Color3.fromRGB(150, 195, 200)),
            Transparency = ns({0, 1}, {0.3, 0.88}, {0.7, 0.9}, {1, 1}),
            LightInfluence = 0.2, LightEmission = 0.1, RotSpeed = NumberRange.new(-8, 8),
        }}},
    })
end

-- 3) Api Unggun: percikan bara naik, lampu oranye berkedip, suara api berderak
GraphicsPresets.ApiUnggun = function()
    setLight({ClockTime = 19.5, Brightness = 1.0, GlobalShadows = true, ExposureCompensation = 0,
        FogStart = 40, FogEnd = 900, FogColor = Color3.fromRGB(60, 35, 25),
        Ambient = Color3.fromRGB(95, 62, 45), OutdoorAmbient = Color3.fromRGB(105, 70, 55),
        ColorShift_Top = Color3.fromRGB(255, 150, 80)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.1, 0.3, 1.2
    a.Color = Color3.fromRGB(180, 120, 85)
    a.Decay = Color3.fromRGB(120, 60, 40)
    addFx("ColorCorrectionEffect", "ApiUnggun", {TintColor = Color3.fromRGB(255, 200, 150),
        Saturation = 0.15, Contrast = 0.15})
    addFx("BloomEffect", "ApiUnggunBloom", {Intensity = 0.8, Size = 34, Threshold = 0.9})
    setClouds(0.3, 0.4, Color3.fromRGB(120, 80, 65))
    startWeather({Sound = {"fire", 0.7}, Size = Vector3.new(50, 2, 50), Height = -4, Count = 2,
        Dir = Enum.NormalId.Top,
        Props = {   -- bara api melayang naik
            Rate = 24, Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(3, 7),
            SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(1.5, 2, 0.8),
            Size = ns({0, 0.28}, {0.5, 0.2}, {1, 0}),
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 120)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 40)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 30, 10)),
            }),
            Transparency = ns({0, 1}, {0.1, 0}, {0.8, 0.3}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-90, 90),
        },
        Extra = {{Count = 1, Dir = Enum.NormalId.Top, Props = {   -- asap hangat tipis
            Texture = SMOKE_TEX, Rate = 3, Lifetime = NumberRange.new(7, 10), Speed = NumberRange.new(1.5, 3),
            SpreadAngle = Vector2.new(15, 15), Acceleration = Vector3.new(1, 0.5, 0.5),
            Size = ns({0, 5}, {1, 15}),
            Color = ColorSequence.new(Color3.fromRGB(190, 140, 110)),
            Transparency = ns({0, 1}, {0.25, 0.9}, {0.8, 0.94}, {1, 1}),
            LightInfluence = 0.3, RotSpeed = NumberRange.new(-10, 10),
        }}},
    })
    -- lampu oranye yang berkedip seperti nyala api
    local pt = weather.Part
    if pt then
        local L = Instance.new("PointLight")
        L.Color = Color3.fromRGB(255, 150, 70)
        L.Range = 45
        L.Brightness = 2
        L.Shadows = false
        L.Parent = pt
        local t0 = os.clock()
        weather.Conn2 = RunService.Heartbeat:Connect(function()
            if not L.Parent then return end
            local t = os.clock() - t0
            L.Brightness = 1.6 + math.sin(t * 13) * 0.35 + math.sin(t * 29.7) * 0.25 + (math.random() - 0.5) * 0.3
        end)
    end
end

-- 4) Pantai Senja: sore keemasan, ombak, kilau emas, kabut garam
GraphicsPresets.PantaiSenja = function()
    setLight({ClockTime = 17.7, Brightness = 2.6, GlobalShadows = true, ExposureCompensation = 0.05,
        FogStart = 150, FogEnd = 2600, FogColor = Color3.fromRGB(255, 200, 150),
        Ambient = Color3.fromRGB(130, 95, 80), OutdoorAmbient = Color3.fromRGB(175, 130, 105),
        ColorShift_Top = Color3.fromRGB(255, 190, 120)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.25, 0.8, 1.6
    a.Color = Color3.fromRGB(255, 205, 160)
    a.Decay = Color3.fromRGB(255, 140, 90)
    addFx("ColorCorrectionEffect", "PantaiSenja", {TintColor = Color3.fromRGB(255, 220, 185),
        Saturation = 0.28, Contrast = 0.14})
    addFx("BloomEffect", "PantaiSenjaBloom", {Intensity = 0.65, Size = 36, Threshold = 0.95})
    addFx("SunRaysEffect", "PantaiSenjaRays", {Intensity = 0.3, Spread = 1})
    setClouds(0.4, 0.5, Color3.fromRGB(255, 205, 190))
    startWeather({Sound = {"ocean", 0.85}, Size = Vector3.new(80, 1, 80), Height = 6, Count = 2,
        Props = {   -- kilau emas melayang
            Rate = 22, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.5, 2),
            SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(1.2, 0.3, 0.6),
            Size = ns({0, 0}, {0.3, 0.32}, {0.7, 0.2}, {1, 0}),
            Color = ColorSequence.new(Color3.fromRGB(255, 225, 150), Color3.fromRGB(255, 170, 110)),
            Transparency = ns({0, 1}, {0.2, 0.1}, {0.8, 0.2}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-60, 60),
        },
        Extra = {{Count = 1, Props = {   -- kabut garam tipis dari laut
            Texture = SMOKE_TEX, Rate = 3, Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(1, 2),
            SpreadAngle = Vector2.new(90, 90), Acceleration = Vector3.new(2, 0, 1),
            Size = ns({0, 16}, {1, 28}),
            Color = ColorSequence.new(Color3.fromRGB(255, 225, 205)),
            Transparency = ns({0, 1}, {0.3, 0.92}, {0.7, 0.93}, {1, 1}),
            LightInfluence = 0, LightEmission = 0.3,
        }}},
    })
end

-- 5) Musim Gugur: daun oranye/merah berguguran tertiup angin
GraphicsPresets.Gugur = function()
    setLight({ClockTime = 16.2, Brightness = 1.9, GlobalShadows = true, ExposureCompensation = 0,
        FogStart = 100, FogEnd = 1800, FogColor = Color3.fromRGB(230, 190, 140),
        Ambient = Color3.fromRGB(115, 85, 60), OutdoorAmbient = Color3.fromRGB(150, 110, 80),
        ColorShift_Top = Color3.fromRGB(255, 180, 100)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.2, 0.3, 1.3
    a.Color = Color3.fromRGB(235, 195, 150)
    a.Decay = Color3.fromRGB(190, 120, 70)
    addFx("ColorCorrectionEffect", "Gugur", {TintColor = Color3.fromRGB(255, 218, 175),
        Saturation = 0.22, Contrast = 0.12})
    addFx("BloomEffect", "GugurBloom", {Intensity = 0.35, Size = 26, Threshold = 1.1})
    addFx("SunRaysEffect", "GugurRays", {Intensity = 0.15, Spread = 0.9})
    setClouds(0.5, 0.5, Color3.fromRGB(215, 190, 170))
    startWeather({Sound = {"birds", 0.45}, Size = Vector3.new(80, 1, 80), Height = 18, Count = 2,
        Props = {
            Rate = 28, Lifetime = NumberRange.new(7, 10), Speed = NumberRange.new(1, 4),
            SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(4, -2.2, 1.5),
            Size = ns({0, 0.4}, {0.5, 0.55}, {1, 0.35}), Squash = NumberSequence.new(0.8),
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(235, 140, 40)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(200, 70, 30)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 190, 60)),
            }),
            Transparency = ns({0, 1}, {0.1, 0}, {0.85, 0.1}, {1, 1}),
            Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180),
            LightInfluence = 0.5, LightEmission = 0.05,
        },
    })
end

-- 6) Lampion + Kembang Api: festival malam, lampion bercahaya naik, kembang api meledak
GraphicsPresets.Lampion = function()
    setLight({ClockTime = 21, Brightness = 0.9, GlobalShadows = true, ExposureCompensation = 0.2,
        FogStart = 60, FogEnd = 1800, FogColor = Color3.fromRGB(20, 14, 40),
        Ambient = Color3.fromRGB(70, 45, 90), OutdoorAmbient = Color3.fromRGB(75, 50, 100),
        ColorShift_Top = Color3.fromRGB(255, 160, 90)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.25, 0.1, 0, 0.9
    a.Color = Color3.fromRGB(60, 40, 90)
    a.Decay = Color3.fromRGB(70, 30, 70)
    addFx("ColorCorrectionEffect", "Lampion", {TintColor = Color3.fromRGB(255, 225, 245),
        Saturation = 0.25, Contrast = 0.18})
    addFx("BloomEffect", "LampionBloom", {Intensity = 1.1, Size = 44, Threshold = 0.8})
    addFx("DepthOfFieldEffect", "LampionDOF", {FarIntensity = 0.18, FocusDistance = 35,
        InFocusRadius = 40, NearIntensity = 0})
    setClouds(0.15, 0.3, Color3.fromRGB(90, 70, 120))
    startWeather({Size = Vector3.new(70, 2, 70), Height = -4, Count = 1, Dir = Enum.NormalId.Top,
        Props = {   -- lampion bercahaya melayang naik
            Texture = SMOKE_TEX, Rate = 2.2, Lifetime = NumberRange.new(14, 20), Speed = NumberRange.new(2.5, 4),
            SpreadAngle = Vector2.new(12, 12), Acceleration = Vector3.new(0.4, 0.2, 0.2),
            Size = ns({0, 1.2}, {0.5, 2.2}, {1, 1.6}),
            Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 120, 60)),
            Transparency = ns({0, 1}, {0.1, 0.15}, {0.8, 0.25}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-8, 8),
        },
        Extra = {{Count = 1, Dir = Enum.NormalId.Top, Props = {   -- percikan emas kecil
            Rate = 26, Lifetime = NumberRange.new(5, 9), Speed = NumberRange.new(1.5, 4),
            SpreadAngle = Vector2.new(35, 35),
            Size = ns({0, 0}, {0.3, 0.2}, {1, 0}),
            Color = ColorSequence.new(Color3.fromRGB(255, 230, 150)),
            Transparency = ns({0, 1}, {0.2, 0.1}, {0.8, 0.3}, {1, 1}),
            LightEmission = 1, LightInfluence = 0,
        }}},
    })
    -- kembang api acak tiap 2-5 detik
    local host = weather.Part
    local nextAt = os.clock() + 2
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if os.clock() < nextAt or not (host and host.Parent) then return end
        nextAt = os.clock() + 2 + math.random() * 3
        pcall(GraphicsPresets._Firework, host)
    end)
end

-- =====================================================================
-- GRAFIK FANTASI + 7 GRAFIK BARU (cahaya + benda + suara + lagu)
-- =====================================================================
GraphicsPresets._Rainbow = function()
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 140)),
        ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 190, 80)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 250, 120)),
        ColorSequenceKeypoint.new(0.6, Color3.fromRGB(110, 255, 160)),
        ColorSequenceKeypoint.new(0.8, Color3.fromRGB(100, 190, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 120, 255)),
    })
end

-- 1) FANTASI: senja ungu-pink, orb pelangi melayang, kilau sihir, kabut magis
GraphicsPresets.Fantasi = function()
    setLight({ClockTime = 18.9, Brightness = 1.6, GlobalShadows = true, ExposureCompensation = 0.15,
        FogStart = 80, FogEnd = 1600, FogColor = Color3.fromRGB(120, 80, 170),
        Ambient = Color3.fromRGB(110, 80, 150), OutdoorAmbient = Color3.fromRGB(140, 105, 185),
        ColorShift_Top = Color3.fromRGB(255, 150, 230)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.32, 0.2, 0.6, 1.8
    a.Color = Color3.fromRGB(200, 150, 255)
    a.Decay = Color3.fromRGB(255, 120, 200)
    local tint = addFx("ColorCorrectionEffect", "Fantasi", {TintColor = Color3.fromRGB(245, 225, 255),
        Saturation = 0.35, Contrast = 0.15})
    addFx("BloomEffect", "FantasiBloom", {Intensity = 0.9, Size = 40, Threshold = 0.85})
    addFx("SunRaysEffect", "FantasiRays", {Intensity = 0.25, Spread = 1})
    setClouds(0.55, 0.6, Color3.fromRGB(255, 190, 240))
    startWeather({Sound = {"magic", 0.8}, Music = "m_fantasi", Size = Vector3.new(90, 24, 90), Height = 6, Count = 2,
        Props = {   -- orb pelangi melayang
            Rate = 10, Lifetime = NumberRange.new(7, 11), Speed = NumberRange.new(0.5, 2),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.3, 0.6, 0.2),
            Size = ns({0, 0}, {0.2, 1.1}, {0.6, 0.8}, {1, 0}),
            Color = GraphicsPresets._Rainbow(),
            Transparency = ns({0, 1}, {0.2, 0.15}, {0.8, 0.3}, {1, 1}),
            LightEmission = 1, LightInfluence = 0,
        },
        Extra = {
            {Count = 1, Props = {   -- kilau bintang kecil
                Rate = 40, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 2),
                SpreadAngle = Vector2.new(180, 180),
                Size = ns({0, 0}, {0.3, 0.35}, {1, 0}),
                Color = ColorSequence.new(Color3.fromRGB(255, 190, 240), Color3.fromRGB(170, 240, 255)),
                Transparency = ns({0, 1}, {0.2, 0.05}, {0.8, 0.2}, {1, 1}),
                LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-120, 120),
            }},
            {Count = 1, Props = {   -- kabut magis
                Texture = SMOKE_TEX, Rate = 5, Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.4, 1),
                SpreadAngle = Vector2.new(180, 180), Size = ns({0, 18}, {1, 30}),
                Color = ColorSequence.new(Color3.fromRGB(200, 160, 255)),
                Transparency = ns({0, 1}, {0.3, 0.88}, {0.7, 0.9}, {1, 1}),
                LightInfluence = 0, LightEmission = 0.4, RotSpeed = NumberRange.new(-8, 8),
            }},
        },
    })
    local t0 = os.clock()
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if not tint.Parent then return end
        local t = os.clock() - t0
        tint.TintColor = Color3.fromHSV((0.8 + 0.12 * math.sin(t * 0.3)) % 1, 0.14, 1)
    end)
end

-- 2) GURUN: matahari terik, badai pasir tertiup angin, kabut panas
GraphicsPresets.Gurun = function()
    setLight({ClockTime = 12.8, Brightness = 3.4, GlobalShadows = true, ExposureCompensation = 0.35,
        FogStart = 40, FogEnd = 700, FogColor = Color3.fromRGB(236, 196, 130),
        Ambient = Color3.fromRGB(150, 115, 80), OutdoorAmbient = Color3.fromRGB(200, 160, 110),
        ColorShift_Top = Color3.fromRGB(255, 210, 140)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.38, 0.25, 0.9, 2.4
    a.Color = Color3.fromRGB(240, 200, 140)
    a.Decay = Color3.fromRGB(230, 150, 80)
    addFx("ColorCorrectionEffect", "Gurun", {TintColor = Color3.fromRGB(255, 230, 185),
        Saturation = 0.12, Contrast = 0.2})
    addFx("BloomEffect", "GurunBloom", {Intensity = 0.5, Size = 30, Threshold = 1.0})
    addFx("SunRaysEffect", "GurunRays", {Intensity = 0.35, Spread = 1})
    addFx("DepthOfFieldEffect", "GurunDOF", {FarIntensity = 0.12, FocusDistance = 60, InFocusRadius = 60, NearIntensity = 0})
    setClouds(0.05, 0.2, Color3.fromRGB(255, 240, 210))
    startWeather({Sound = {"wind", 1.0}, Music = "m_gurun", Size = Vector3.new(90, 30, 90), Height = 3, Count = 3,
        Props = {   -- pasir tertiup angin
            Texture = SMOKE_TEX, Rate = 160, Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(2, 6),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(40, 0, 6),
            Size = ns({0, 0.5}, {1, 1.6}), Squash = NumberSequence.new(2),
            Color = ColorSequence.new(Color3.fromRGB(225, 185, 120)),
            Transparency = ns({0, 1}, {0.1, 0.55}, {0.8, 0.65}, {1, 1}),
            LightInfluence = 0.6, LightEmission = 0.05,
        },
        Extra = {{Count = 1, Props = {   -- gumpalan debu badai
            Texture = SMOKE_TEX, Rate = 10, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(8, 14),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(22, 0, 3),
            Size = ns({0, 25}, {1, 45}),
            Color = ColorSequence.new(Color3.fromRGB(230, 190, 130)),
            Transparency = ns({0, 1}, {0.3, 0.85}, {0.7, 0.88}, {1, 1}),
            LightInfluence = 0.4, RotSpeed = NumberRange.new(-10, 10),
        }}},
    })
end

-- 3) GALAKSI: nebula warna-warni, ribuan bintang, meteor, dengung kosmik
GraphicsPresets.Galaksi = function()
    setLight({ClockTime = 0, Brightness = 0.5, GlobalShadows = true, ExposureCompensation = 0.3,
        FogStart = 150, FogEnd = 3500, FogColor = Color3.fromRGB(18, 8, 40),
        Ambient = Color3.fromRGB(60, 40, 110), OutdoorAmbient = Color3.fromRGB(70, 50, 130),
        ColorShift_Top = Color3.fromRGB(170, 100, 255)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.2, 0.1, 0, 0.6
    a.Color = Color3.fromRGB(80, 40, 140)
    a.Decay = Color3.fromRGB(40, 20, 100)
    local tint = addFx("ColorCorrectionEffect", "Galaksi", {TintColor = Color3.fromRGB(230, 210, 255),
        Saturation = 0.45, Contrast = 0.2})
    addFx("BloomEffect", "GalaksiBloom", {Intensity = 1.2, Size = 48, Threshold = 0.75})
    setClouds(0.3, 0.5, Color3.fromRGB(150, 80, 220))
    startWeather({Sound = {"space", 0.8}, Music = "m_galaksi", Size = Vector3.new(520, 1, 520), Height = 120, Count = 2,
        Props = {   -- nebula raksasa
            Texture = SMOKE_TEX, Rate = 5, Lifetime = NumberRange.new(14, 18), Speed = NumberRange.new(1, 3),
            SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(1, 0, 0.5),
            Size = ns({0, 70}, {0.5, 130}, {1, 80}),
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 200)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(70, 120, 255)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 230, 255)),
            }),
            Transparency = ns({0, 1}, {0.25, 0.72}, {0.75, 0.78}, {1, 1}),
            Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-3, 3),
            LightInfluence = 0, LightEmission = 1,
        },
        Extra = {
            {Count = 1, Props = {   -- bintang berkelip
                Rate = 40, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(0, 0),
                LockedToPart = true, SpreadAngle = Vector2.new(0, 0),
                Size = ns({0, 0}, {0.5, 1.4}, {1, 0}),
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 215, 255)),
                Transparency = ns({0, 1}, {0.25, 0.05}, {0.75, 0.3}, {1, 1}),
                LightEmission = 1, LightInfluence = 0,
            }},
            {Count = 1, Props = {   -- meteor
                Rate = 0.7, Lifetime = NumberRange.new(1.0, 1.5), Speed = NumberRange.new(110, 150),
                Acceleration = Vector3.new(70, -25, 20), SpreadAngle = Vector2.new(6, 6),
                Orientation = Enum.ParticleOrientation.VelocityParallel,
                Size = ns({0, 3.4}, {0.3, 2.4}, {1, 0}), Squash = NumberSequence.new(5),
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 160, 220)),
                Transparency = ns({0, 1}, {0.1, 0}, {0.7, 0.2}, {1, 1}),
                LightEmission = 1, LightInfluence = 0,
            }},
        },
    })
    local t0 = os.clock()
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if not tint.Parent then return end
        local t = os.clock() - t0
        tint.TintColor = Color3.fromHSV((0.77 + 0.08 * math.sin(t * 0.2)) % 1, 0.16, 1)
    end)
end

-- 4) BAWAH LAUT: biru kehijauan, gelembung naik, plankton bercahaya, sinar menari
GraphicsPresets.BawahLaut = function()
    setLight({ClockTime = 13, Brightness = 2.2, GlobalShadows = true, ExposureCompensation = 0.1,
        FogStart = 5, FogEnd = 160, FogColor = Color3.fromRGB(20, 110, 150),
        Ambient = Color3.fromRGB(30, 90, 120), OutdoorAmbient = Color3.fromRGB(50, 130, 160),
        ColorShift_Top = Color3.fromRGB(120, 230, 255)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.55, 0.1, 0, 3
    a.Color = Color3.fromRGB(40, 150, 190)
    a.Decay = Color3.fromRGB(10, 70, 110)
    addFx("ColorCorrectionEffect", "BawahLaut", {TintColor = Color3.fromRGB(170, 230, 255),
        Saturation = 0.3, Contrast = 0.1})
    addFx("BloomEffect", "BawahLautBloom", {Intensity = 0.6, Size = 34, Threshold = 0.95})
    local rays = addFx("SunRaysEffect", "BawahLautRays", {Intensity = 0.45, Spread = 1})
    addFx("DepthOfFieldEffect", "BawahLautDOF", {FarIntensity = 0.15, FocusDistance = 40, InFocusRadius = 30, NearIntensity = 0})
    setClouds(0, 0.1, Color3.fromRGB(180, 230, 255))
    startWeather({Sound = {"deep", 0.9}, Music = "m_laut", Size = Vector3.new(60, 2, 60), Height = -6, Count = 2,
        Dir = Enum.NormalId.Top,
        Props = {   -- gelembung naik
            Rate = 22, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(2, 5),
            SpreadAngle = Vector2.new(15, 15), Acceleration = Vector3.new(0.2, 1.5, 0.2),
            Size = ns({0, 0.2}, {0.5, 0.45}, {1, 0.3}),
            Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 235, 255)),
            Transparency = ns({0, 1}, {0.1, 0.45}, {0.8, 0.55}, {1, 1}),
            LightEmission = 0.6, LightInfluence = 0.3,
        },
        Extra = {
            {Count = 1, Dir = Enum.NormalId.Top, Props = {   -- plankton bercahaya
                Rate = 20, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.3, 1),
                SpreadAngle = Vector2.new(180, 180),
                Size = ns({0, 0}, {0.3, 0.3}, {1, 0}),
                Color = ColorSequence.new(Color3.fromRGB(120, 255, 220), Color3.fromRGB(100, 200, 255)),
                Transparency = ns({0, 1}, {0.2, 0.1}, {0.8, 0.3}, {1, 1}),
                LightEmission = 1, LightInfluence = 0,
            }},
            {Count = 1, Dir = Enum.NormalId.Top, Props = {   -- kabut cahaya
                Texture = SMOKE_TEX, Rate = 3, Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.5, 1),
                SpreadAngle = Vector2.new(180, 180), Size = ns({0, 18}, {1, 30}),
                Color = ColorSequence.new(Color3.fromRGB(120, 220, 255)),
                Transparency = ns({0, 1}, {0.3, 0.9}, {0.7, 0.92}, {1, 1}),
                LightInfluence = 0, LightEmission = 0.5,
            }},
        },
    })
    local t0 = os.clock()
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if not rays.Parent then return end
        rays.Intensity = 0.4 + 0.15 * math.sin((os.clock() - t0) * 0.9)
    end)
end

-- 5) LAVA: langit merah membara, bara api, abu, letusan + gemuruh berkala
GraphicsPresets.Lava = function()
    setLight({ClockTime = 17.5, Brightness = 1.4, GlobalShadows = true, ExposureCompensation = 0.1,
        FogStart = 20, FogEnd = 600, FogColor = Color3.fromRGB(90, 20, 10),
        Ambient = Color3.fromRGB(110, 40, 25), OutdoorAmbient = Color3.fromRGB(150, 55, 30),
        ColorShift_Top = Color3.fromRGB(255, 90, 30)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.45, 0.1, 0.4, 3
    a.Color = Color3.fromRGB(190, 60, 30)
    a.Decay = Color3.fromRGB(120, 25, 10)
    addFx("ColorCorrectionEffect", "Lava", {TintColor = Color3.fromRGB(255, 190, 160),
        Saturation = 0.25, Contrast = 0.25})
    addFx("BloomEffect", "LavaBloom", {Intensity = 1.0, Size = 40, Threshold = 0.85})
    setClouds(0.9, 0.8, Color3.fromRGB(90, 30, 20))
    startWeather({Sound = {"rumble", 1.0}, Music = "m_lava", Size = Vector3.new(80, 2, 80), Height = -4, Count = 2,
        Dir = Enum.NormalId.Top,
        Props = {   -- bara api
            Rate = 50, Lifetime = NumberRange.new(3, 6), Speed = NumberRange.new(6, 14),
            SpreadAngle = Vector2.new(25, 25), Acceleration = Vector3.new(2, 3, 1),
            Size = ns({0, 0.3}, {0.5, 0.22}, {1, 0}),
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 230, 120)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 110, 30)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 25, 10)),
            }),
            Transparency = ns({0, 1}, {0.1, 0}, {0.8, 0.3}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-90, 90),
        },
        Extra = {{Count = 1, Dir = Enum.NormalId.Top, Props = {   -- abu vulkanik
            Texture = SMOKE_TEX, Rate = 6, Lifetime = NumberRange.new(7, 10), Speed = NumberRange.new(4, 8),
            SpreadAngle = Vector2.new(30, 30), Acceleration = Vector3.new(2, 0, 1),
            Size = ns({0, 6}, {1, 12}),
            Color = ColorSequence.new(Color3.fromRGB(50, 40, 40)),
            Transparency = ns({0, 1}, {0.25, 0.8}, {0.8, 0.88}, {1, 1}),
            LightInfluence = 1, RotSpeed = NumberRange.new(-10, 10),
        }}},
    })
    local host = weather.Part
    local L
    if host then
        L = Instance.new("PointLight")
        L.Color = Color3.fromRGB(255, 80, 30)
        L.Range = 60
        L.Brightness = 2
        L.Shadows = false
        L.Parent = host
    end
    local t0 = os.clock()
    local nextErupt = os.clock() + 6
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        local now = os.clock()
        if L and L.Parent then
            local t = now - t0
            L.Brightness = 1.8 + math.sin(t * 9) * 0.4 + math.sin(t * 23.3) * 0.25 + (math.random() - 0.5) * 0.3
        end
        if now >= nextErupt and host and host.Parent then
            nextErupt = now + 7 + math.random() * 6
            local em = host:FindFirstChildOfClass("ParticleEmitter")
            if em then pcall(function() em:Emit(70) end) end
            if shared.DiiWSnd then pcall(shared.DiiWSnd.Thunder, 0.9) end
        end
    end)
end

-- 6) HUTAN AJAIB: malam hijau-toska, spora bercahaya warna-warni, kabut, jangkrik
GraphicsPresets.HutanAjaib = function()
    setLight({ClockTime = 20.8, Brightness = 0.9, GlobalShadows = true, ExposureCompensation = 0.15,
        FogStart = 20, FogEnd = 500, FogColor = Color3.fromRGB(10, 45, 40),
        Ambient = Color3.fromRGB(40, 95, 80), OutdoorAmbient = Color3.fromRGB(50, 120, 100),
        ColorShift_Top = Color3.fromRGB(100, 255, 200)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.42, 0.1, 0, 1.6
    a.Color = Color3.fromRGB(60, 140, 120)
    a.Decay = Color3.fromRGB(30, 90, 90)
    addFx("ColorCorrectionEffect", "HutanAjaib", {TintColor = Color3.fromRGB(205, 255, 235),
        Saturation = 0.3, Contrast = 0.18})
    addFx("BloomEffect", "HutanAjaibBloom", {Intensity = 1.1, Size = 42, Threshold = 0.8})
    setClouds(0.3, 0.4, Color3.fromRGB(90, 140, 130))
    startWeather({Sound = {"crickets", 0.7}, Music = "m_hutan", Size = Vector3.new(70, 14, 70), Height = 3, Count = 2,
        Props = {   -- spora cahaya hijau / toska / ungu
            Rate = 16, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.3, 1.4),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.3, 0.5, 0.2),
            Size = ns({0, 0}, {0.2, 0.55}, {0.5, 0.3}, {0.8, 0.55}, {1, 0}),
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 255, 170)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 255)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 130, 255)),
            }),
            Transparency = ns({0, 1}, {0.15, 0.05}, {0.5, 0.3}, {0.85, 0.05}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-40, 40),
        },
        Extra = {
            {Count = 1, Props = {   -- kabut hutan
                Texture = SMOKE_TEX, Rate = 5, Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.4, 1),
                SpreadAngle = Vector2.new(180, 180), Size = ns({0, 14}, {1, 24}),
                Color = ColorSequence.new(Color3.fromRGB(140, 215, 190)),
                Transparency = ns({0, 1}, {0.3, 0.88}, {0.7, 0.9}, {1, 1}),
                LightInfluence = 0.2, LightEmission = 0.2, RotSpeed = NumberRange.new(-8, 8),
            }},
            {Count = 1, Props = {   -- kilau peri
                Rate = 25, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 2),
                SpreadAngle = Vector2.new(180, 180),
                Size = ns({0, 0}, {0.3, 0.3}, {1, 0}),
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 200), Color3.fromRGB(200, 255, 230)),
                Transparency = ns({0, 1}, {0.2, 0.05}, {0.8, 0.2}, {1, 1}),
                LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-100, 100),
            }},
        },
    })
end

-- 7) KRISTAL ES: pagi beku kebiruan, kilau kristal, serpihan es tertiup angin dingin
GraphicsPresets.KristalEs = function()
    setLight({ClockTime = 9, Brightness = 2.8, GlobalShadows = true, ExposureCompensation = 0.2,
        FogStart = 60, FogEnd = 1400, FogColor = Color3.fromRGB(190, 225, 250),
        Ambient = Color3.fromRGB(110, 140, 175), OutdoorAmbient = Color3.fromRGB(150, 185, 220),
        ColorShift_Top = Color3.fromRGB(170, 235, 255)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.3, 0.2, 0.8, 1.6
    a.Color = Color3.fromRGB(205, 230, 255)
    a.Decay = Color3.fromRGB(140, 190, 235)
    addFx("ColorCorrectionEffect", "KristalEs", {TintColor = Color3.fromRGB(215, 240, 255),
        Saturation = 0.15, Contrast = 0.22})
    addFx("BloomEffect", "KristalEsBloom", {Intensity = 0.8, Size = 36, Threshold = 0.85})
    addFx("SunRaysEffect", "KristalEsRays", {Intensity = 0.3, Spread = 1})
    setClouds(0.6, 0.6, Color3.fromRGB(225, 240, 255))
    startWeather({Sound = {"wind", 0.55}, Music = "m_es", Size = Vector3.new(90, 1, 90), Height = 22, Count = 2,
        Props = {   -- serpihan es
            Texture = SMOKE_TEX, Rate = 70, Lifetime = NumberRange.new(8, 11), Speed = NumberRange.new(2, 5),
            SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(3, -3, 1),
            Size = ns({0, 0.3}, {1, 0.35}),
            Color = ColorSequence.new(Color3.fromRGB(235, 248, 255)),
            Transparency = ns({0, 1}, {0.1, 0.15}, {0.85, 0.2}, {1, 1}),
            Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
            LightInfluence = 0.3, LightEmission = 0.3,
        },
        Extra = {
            {Count = 1, Props = {   -- kilau kristal berkedip
                Rate = 40, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 2),
                SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(1, -1, 0.5),
                Size = ns({0, 0}, {0.3, 0.5}, {1, 0}),
                Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 230, 255)),
                Transparency = ns({0, 1}, {0.2, 0}, {0.4, 0.8}, {0.6, 0}, {1, 1}),
                LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-150, 150),
            }},
            {Count = 1, Props = {   -- kabut dingin
                Texture = SMOKE_TEX, Rate = 4, Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(1, 2),
                SpreadAngle = Vector2.new(90, 90), Acceleration = Vector3.new(2, 0, 1), Size = ns({0, 16}, {1, 28}),
                Color = ColorSequence.new(Color3.fromRGB(215, 235, 255)),
                Transparency = ns({0, 1}, {0.3, 0.9}, {0.7, 0.92}, {1, 1}),
                LightInfluence = 0.3, LightEmission = 0.2,
            }},
        },
    })
end

-- 8) BULAN DARAH: malam merah pekat, kabut darah, arwah melayang, denyut jantung
GraphicsPresets.BulanDarah = function()
    setLight({ClockTime = 0, Brightness = 0.6, GlobalShadows = true, ExposureCompensation = 0,
        FogStart = 10, FogEnd = 450, FogColor = Color3.fromRGB(50, 5, 10),
        Ambient = Color3.fromRGB(90, 20, 30), OutdoorAmbient = Color3.fromRGB(110, 25, 35),
        ColorShift_Top = Color3.fromRGB(255, 40, 50)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.5, 0.1, 0, 2.2
    a.Color = Color3.fromRGB(130, 25, 35)
    a.Decay = Color3.fromRGB(90, 10, 20)
    local tint = addFx("ColorCorrectionEffect", "BulanDarah", {TintColor = Color3.fromRGB(255, 170, 170),
        Saturation = -0.1, Contrast = 0.3})
    addFx("BloomEffect", "BulanDarahBloom", {Intensity = 0.9, Size = 36, Threshold = 0.85})
    setClouds(0.7, 0.8, Color3.fromRGB(90, 15, 20))
    startWeather({Sound = {"crickets", 0.45}, Music = "m_bulan", Size = Vector3.new(80, 10, 80), Height = 4, Count = 2,
        Props = {   -- arwah merah melayang
            Rate = 14, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(0.3, 1.2),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.2, 0.6, 0.2),
            Size = ns({0, 0}, {0.2, 0.7}, {0.6, 0.4}, {1, 0}),
            Color = ColorSequence.new(Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 200, 200)),
            Transparency = ns({0, 1}, {0.15, 0.1}, {0.8, 0.4}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-40, 40),
        },
        Extra = {{Count = 1, Props = {   -- kabut darah
            Texture = SMOKE_TEX, Rate = 6, Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.4, 1),
            SpreadAngle = Vector2.new(180, 180), Size = ns({0, 16}, {1, 28}),
            Color = ColorSequence.new(Color3.fromRGB(150, 25, 35)),
            Transparency = ns({0, 1}, {0.3, 0.8}, {0.7, 0.85}, {1, 1}),
            LightInfluence = 0.2, LightEmission = 0.1, RotSpeed = NumberRange.new(-8, 8),
        }}},
    })
    local t0 = os.clock()
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if not tint.Parent then return end
        local ph = ((os.clock() - t0) % 2.2) / 2.2   -- denyut jantung: dua detak tiap 2,2 detik
        local pulse = math.exp(-((ph - 0.08) ^ 2) / 0.002) + 0.6 * math.exp(-((ph - 0.28) ^ 2) / 0.003)
        local g = 0.66 - 0.14 * pulse
        tint.TintColor = Color3.new(1, g, g)
    end)
end

-- 9) SURGA PELANGI: pagi keemasan pastel, kilau pelangi, gelembung, sinar surga
GraphicsPresets.SurgaPelangi = function()
    setLight({ClockTime = 8.3, Brightness = 3, GlobalShadows = true, ExposureCompensation = 0.2,
        FogStart = 150, FogEnd = 3000, FogColor = Color3.fromRGB(255, 235, 220),
        Ambient = Color3.fromRGB(150, 130, 150), OutdoorAmbient = Color3.fromRGB(200, 180, 200),
        ColorShift_Top = Color3.fromRGB(255, 240, 190)})
    local a = getAtmo()
    a.Density, a.Offset, a.Glare, a.Haze = 0.25, 0.25, 1, 1.2
    a.Color = Color3.fromRGB(255, 235, 225)
    a.Decay = Color3.fromRGB(255, 190, 210)
    addFx("ColorCorrectionEffect", "SurgaPelangi", {TintColor = Color3.fromRGB(255, 240, 245),
        Saturation = 0.45, Contrast = 0.1, Brightness = 0.03})
    addFx("BloomEffect", "SurgaPelangiBloom", {Intensity = 0.9, Size = 44, Threshold = 0.9})
    local rays = addFx("SunRaysEffect", "SurgaPelangiRays", {Intensity = 0.5, Spread = 1})
    setClouds(0.55, 0.5, Color3.fromRGB(255, 235, 245))
    startWeather({Sound = {"birds", 0.6}, Music = "m_surga", Size = Vector3.new(90, 26, 90), Height = 8, Count = 2,
        Props = {   -- kilau pelangi
            Rate = 30, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.5, 2),
            SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.4, 0.5, 0.2),
            Size = ns({0, 0}, {0.3, 0.6}, {0.7, 0.4}, {1, 0}),
            Color = GraphicsPresets._Rainbow(),
            Transparency = ns({0, 1}, {0.2, 0.05}, {0.8, 0.2}, {1, 1}),
            LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-90, 90),
        },
        Extra = {
            {Count = 1, Props = {   -- gelembung pastel
                Texture = SMOKE_TEX, Rate = 4, Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(0.5, 1.5),
                SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.5, 0.4, 0.3),
                Size = ns({0, 1.2}, {0.5, 2}, {1, 1.4}),
                Color = ColorSequence.new(Color3.fromRGB(255, 200, 225), Color3.fromRGB(200, 230, 255)),
                Transparency = ns({0, 1}, {0.15, 0.6}, {0.8, 0.7}, {1, 1}),
                LightEmission = 0.6, LightInfluence = 0.2,
            }},
            {Count = 1, Props = {   -- debu emas jatuh
                Rate = 25, Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(1, 2),
                SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0.5, -1.2, 0.3),
                Size = ns({0, 0}, {0.3, 0.3}, {1, 0}),
                Color = ColorSequence.new(Color3.fromRGB(255, 235, 150), Color3.fromRGB(255, 200, 120)),
                Transparency = ns({0, 1}, {0.2, 0.1}, {0.8, 0.3}, {1, 1}),
                LightEmission = 1, LightInfluence = 0,
            }},
        },
    })
    local t0 = os.clock()
    weather.Conn2 = RunService.Heartbeat:Connect(function()
        if not rays.Parent then return end
        rays.Intensity = 0.45 + 0.15 * math.sin((os.clock() - t0) * 0.8)
    end)
end

-- fungsi internal untuk menu Pengaturan Grafik (dipakai di bagian bawah tab Graphics)
shared.DiiGfxInt = {
    disableGameBlur = disableGameBlur, restoreGameBlur = restoreGameBlur,
    oldLighting = oldLighting, setQuality = setQuality,
}

function preset(name)
    do local PS = shared.DiiUiPersist if PS then PS.SetPreset(name) end end
    resetLighting() -- selalu mulai dari kondisi asli supaya efek tidak numpuk
    if name == "Reset" then
        setQuality(0) -- 0 = Automatic
        return
    end
    local fn = GraphicsPresets[name]
    if fn then
        local ok, err = pcall(fn)
        if not ok then warn("[DiiUi HUB] graphics: " .. tostring(err)) end
    end
end

end -- do graphics

local Inv = {}

do
-- INVISIBLE (diri sendiri + sembunyikan pemain lain, hanya di client)
local invisible = false          -- diri sendiri
local hideAllPlayers = false     -- semua pemain lain
local HiddenPlayers = {}         -- [Player] = true (per pemain)
local savedDecals = setmetatable({}, {__mode = "k"})

local function applyHide(char, hide)
    if not char then return end
    for _, obj in ipairs(char:GetDescendants()) do
        if obj:IsA("BasePart") then
            obj.LocalTransparencyModifier = hide and 1 or 0
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            if hide then
                if savedDecals[obj] == nil then savedDecals[obj] = obj.Transparency end
                obj.Transparency = 1
            elseif savedDecals[obj] ~= nil then
                obj.Transparency = savedDecals[obj]
                savedDecals[obj] = nil
            end
        elseif obj:IsA("BillboardGui") then
            obj.Enabled = not hide
        end
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        pcall(function()
            hum.DisplayDistanceType = hide and Enum.HumanoidDisplayDistanceType.None
                or Enum.HumanoidDisplayDistanceType.Viewer
        end)
    end
end

local function shouldHide(p)
    return hideAllPlayers or HiddenPlayers[p] == true
end

local function refreshOthers()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then applyHide(p.Character, shouldHide(p)) end
    end
end

local function setInvisible(state)
    invisible = state
    applyHide(LP.Character, state)
end

local function setHideAll(state)
    hideAllPlayers = state
    refreshOthers()
end

local function setHidePlayer(p, state)
    HiddenPlayers[p] = state or nil
    applyHide(p.Character, shouldHide(p))
end

-- kamera dekat bisa mereset transparansi -> terapkan ulang berkala
task.spawn(function()
    while Gui.Parent do
        if invisible and LP.Character then
            for _, obj in ipairs(LP.Character:GetDescendants()) do
                if obj:IsA("BasePart") and obj.LocalTransparencyModifier ~= 1 then
                    obj.LocalTransparencyModifier = 1
                end
            end
        end
        if hideAllPlayers or next(HiddenPlayers) then refreshOthers() end
        task.wait(0.5)
    end
end)

local function hookPlayerHide(p)
    p.CharacterAdded:Connect(function(char)
        task.wait(0.8)
        if p ~= LP and shouldHide(p) then applyHide(char, true) end
    end)
end
for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LP then hookPlayerHide(p) end
end
Players.PlayerAdded:Connect(hookPlayerHide)
Players.PlayerRemoving:Connect(function(p) HiddenPlayers[p] = nil end)

-- INVISIBLE TAB
local function invisibleTab()
    clearContent()
    label("👻 INVISIBLE")
    button(invisible and "Diri Sendiri: ON  (tap untuk matikan)" or "Diri Sendiri: OFF  (tap untuk aktifkan)", function()
        setInvisible(not invisible)
        invisibleTab()
    end)
    button(hideAllPlayers and "Sembunyikan SEMUA Pemain: ON" or "Sembunyikan SEMUA Pemain: OFF", function()
        setHideAll(not hideAllPlayers)
        invisibleTab()
    end)
    label("DAFTAR PEMAIN  (tap = sembunyi / tampil)")
    local n = 0
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            n = n + (1)
            local hidden = shouldHide(p)
            button((hidden and "🚫  " or "👁  ") .. p.Name, function()
                if hideAllPlayers then
                    notify("Matikan 'Sembunyikan SEMUA' dulu")
                    return
                end
                setHidePlayer(p, not HiddenPlayers[p])
                invisibleTab()
            end)
        end
    end
    if n == 0 then label("Belum ada pemain lain di server.") end
    button("🔄  Refresh Daftar", invisibleTab)
    label("Efek hanya terlihat di layar kamu sendiri (client).")
end

Inv.tab = invisibleTab
Inv.set = setInvisible
Inv.isOn = function() return invisible end
end -- do invisible

-- SPECTATOR
local spectating = false
local function stopSpectate()
    spectating = false
    local cam = workspace.CurrentCamera
    if cam then cam.CameraSubject = getHumanoid() end
end

local function spectatePlayer(name)
    name = string.lower(tostring(name or ""))
    if name == "" then return end
    local target
    for _, p in ipairs(Players:GetPlayers()) do
        local n, d = string.lower(p.Name), string.lower(p.DisplayName)
        if n == name or d == name then target = p break end
        if not target and (n:sub(1, #name) == name or d:sub(1, #name) == name) then
            target = p
        end
    end
    local hum = target and target.Character
        and target.Character:FindFirstChildOfClass("Humanoid")
    local cam = workspace.CurrentCamera
    if hum and cam then
        spectating = true
        cam.CameraSubject = hum
    end
end

-- TABS
local ActiveTab
local function makeTab(name, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -12, 0, compact and 34 or 37)
    b.BackgroundColor3 = Color3.fromRGB(48, 35, 70)
    b.Text = name
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = compact and 11 or 13
    b.TextTruncate = Enum.TextTruncate.AtEnd
    b.Parent = Side
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    guardedClick(b, Side, function()
        ActiveTab = callback
        shared.DiiMergeHeader = nil
        shared.DiiMergeOwner = nil
        shared.DiiMergeCur = nil
        local ok, err = pcall(callback)
        if not ok then
            warn("[DiiUi HUB] tab error: " .. tostring(err))
            -- tampilkan error di layar supaya menu tidak terlihat "kosong"
            pcall(function()
                clearContent()
                label("⚠ Menu '" .. tostring(name) .. "' gagal dibuka:")
                local l = label(tostring(err))
                l.Font = Enum.Font.Code
                l.TextSize = 12
                l.TextColor3 = Color3.fromRGB(255, 150, 150)
            end)
        end
    end, 0.3)
end

-- HOME
local function homeTab()
    clearContent()
    label("WELCOME TO DiiUi HUB")
    label("Version 3.9 | Real Executor")
    label("Executor GUI test: successful!")
    label("M = Show / Hide GUI")
    label("⌨ Keybind: tiap tombol/toggle punya chip ⌨ di kanan. Ketuk chip lalu tekan tombol keyboard.")
    label("Pilih menu di sebelah kiri.")
    button("Refresh Character", function()
        getCharacter()
        notify("Character refreshed")
    end)
end

-- GRAPHICS TAB
local function graphicsTab()
    clearContent()
    label("GRAPHICS SETTINGS")
    label("🔮 GRAFIK FANTASI (ada lagu + suara)")
    button("🦄  Dunia Fantasi (orb pelangi + lagu sihir)", function() preset("Fantasi") notify("Dunia Fantasi aktif") end)
    button("🏜  Gurun (badai pasir + angin + lagu Arab)", function() preset("Gurun") notify("Gurun aktif") end)
    button("🌌  Galaksi Kosmik (nebula + bintang)", function() preset("Galaksi") notify("Galaksi aktif") end)
    button("🐠  Bawah Laut (gelembung + plankton)", function() preset("BawahLaut") notify("Bawah Laut aktif") end)
    button("🌋  Gunung Lava (bara + letusan)", function() preset("Lava") notify("Lava aktif") end)
    button("🍄  Hutan Ajaib (spora bercahaya)", function() preset("HutanAjaib") notify("Hutan Ajaib aktif") end)
    button("🧊  Kristal Es (kilau + angin dingin)", function() preset("KristalEs") notify("Kristal Es aktif") end)
    button("🩸  Bulan Darah (denyut jantung)", function() preset("BulanDarah") notify("Bulan Darah aktif") end)
    button("🌈  Surga Pelangi (sinar + kilau emas)", function() preset("SurgaPelangi") notify("Surga Pelangi aktif") end)
    label("🌟 GRAFIK SUPER")
    button("🖥  DLSS 5 / RTX Ultra HD (Future lighting)", function() preset("DLSS5") notify("DLSS 5 Ultra aktif") end)
    button("💎  Super HD", function() preset("SuperHD") notify("Super HD aktif") end)
    button("🎞  Super Cinematic", function() preset("SuperCinematic") notify("Super Cinematic aktif") end)
    button("🌇  Senja", function() preset("Senja") notify("Senja aktif") end)
    button("🔍  HD Anti Blur", function() preset("HDAntiBlur") notify("HD Anti Blur aktif") end)
    button("🌫  Cinematic + Kabut", function() preset("CinematicKabut") notify("Cinematic + Kabut aktif") end)
    button("🌧  Cinematic + Hujan (Galau)", function() preset("CinematicGalau") notify("Cinematic Galau aktif") end)
    label("🌦 CUACA")
    button("❄  Salju + Rumput", function() preset("Salju") notify("Salju aktif") end)
    button("☀  Kemarau", function() preset("Kemarau") notify("Kemarau aktif") end)
    button("🌦  Hujan Gerimis", function() preset("Gerimis") notify("Hujan gerimis aktif") end)
    button("🌧  Hujan Deras", function() preset("HujanDeras") notify("Hujan deras aktif") end)
    button("⛈  Hujan Deras + Kabut", function() preset("HujanKabut") notify("Hujan deras berkabut aktif") end)
    label("🔊 SUARA CUACA (hujan / petir)")
    do
        local W = shared.DiiWSnd
        if W then
            local st = label(W.Status)
            st.Font = Enum.Font.Gotham
            st.TextSize = 12
            task.spawn(function()
                while st.Parent do
                    local t = W.Status
                    if W.ThunderStatus and W.ThunderStatus ~= "" then t = t .. "\n" .. W.ThunderStatus end
                    if W.MStatus and W.MStatus ~= "" then t = t .. "\n" .. W.MStatus end
                    st.Text = t
                    task.wait(0.5)
                end
            end)
            local onBtn
            local function paintOn()
                if onBtn then onBtn.Text = W.Enabled and "🔊  Suara Cuaca: ON (tap untuk matikan)" or "🔇  Suara Cuaca: OFF (tap untuk nyalakan)" end
            end
            onBtn = button("", function() W.SetEnabled(not W.Enabled) paintOn() end, {noKey = true})
            paintOn()
            slider("🔊 Volume Suara Cuaca (%)", 0, 100, math.floor(W.Volume * 100 + 0.5), 5, function(v)
                W.SetVolume(v / 100)
            end)
            local mBtn
            local function paintM()
                if mBtn then mBtn.Text = W.MEnabled and "🎵  Lagu: ON (tap untuk matikan)" or "🔇  Lagu: OFF (tap untuk nyalakan)" end
            end
            mBtn = button("", function() W.SetMusicEnabled(not W.MEnabled) paintM() end, {noKey = true})
            paintM()
            slider("🎵 Volume Lagu (%)", 0, 100, math.floor(W.MVol * 100 + 0.5), 5, function(v)
                W.SetMusicVolume(v / 100)
            end)
            button("🌧  Tes suara hujan", function()
                if not W.Enabled then W.SetEnabled(true) paintOn() end
                W.Start("rain", 1.0)
                notify("Memutar suara hujan")
            end, {noKey = true})
            button("⚡  Tes petir / grudug", function()
                if not W.Enabled then W.SetEnabled(true) paintOn() end
                W.Thunder(1.3)
                notify("Petir!")
            end, {noKey = true})
            button("⏹  Stop suara cuaca", function() W.Stop() W.Status = "Suara cuaca dihentikan." end, {noKey = true})
        end
    end
    label("✨ GRAFIK BARU")
    button("🌌  Aurora", function() preset("Aurora") notify("Aurora aktif") end)
    button("🌸  Sakura", function() preset("Sakura") notify("Sakura aktif") end)
    button("⚡  Badai Petir", function() preset("BadaiPetir") notify("Badai Petir aktif") end)
    label("🎇 EFEK SUPER (ada suara + benda)")
    button("🌠  Hujan Meteor (bintang + meteor)", function() preset("HujanMeteor") notify("Hujan Meteor aktif") end)
    button("🪲  Kunang-Kunang Malam (+ jangkrik)", function() preset("Kunang") notify("Kunang-kunang aktif") end)
    button("🔥  Api Unggun (bara + suara api)", function() preset("ApiUnggun") notify("Api Unggun aktif") end)
    button("🏖  Pantai Senja (+ suara ombak)", function() preset("PantaiSenja") notify("Pantai Senja aktif") end)
    button("🍂  Musim Gugur (daun berguguran)", function() preset("Gugur") notify("Musim Gugur aktif") end)
    button("🏮  Lampion + Kembang Api", function() preset("Lampion") notify("Lampion aktif") end)
    label("🎨 GRAFIK LAINNYA")
    button("🎬  Cinematic", function() preset("Cinematic") notify("Cinematic aktif") end)
    button("🌫  Kabut", function() preset("Kabut") notify("Kabut aktif") end)
    button("💎  Ultra HD", function() preset("UltraHD") notify("Ultra HD aktif") end)
    button("🌈  Vibrant (Anime)", function() preset("Vibrant") notify("Vibrant aktif") end)
    button("🌃  Cyberpunk Neon", function() preset("Cyberpunk") notify("Cyberpunk aktif") end)
    button("📽  Vintage", function() preset("Vintage") notify("Vintage aktif") end)
    button("HD Graphics", function() preset("HD") end)
    button("Low Graphics", function() preset("Low") end)
    button("Horror Mode", function() preset("Horror") end)
    button("Sunset Mode", function() preset("Sunset") end)
    button("Night Mode", function() preset("Night") end)
    button("🔁  Reset Graphics", function() preset("Reset") notify("Graphics direset") end)
    -- PENGATURAN GRAFIK (blur, chat, dll) selalu paling bawah
    if Inv.gfxSettings then
        local ok, err = pcall(Inv.gfxSettings)
        if not ok then label("⚠ Pengaturan grafik error: " .. tostring(err)) end
    end
end

-- KARTU PEMAIN: avatar + "NamaTampilan (@username)" + keterangan kecil di bawahnya
-- (gaya sama dengan daftar di menu Tempel). Dipakai oleh TP, Spectator, dan Server.
function Inv.PlayerCard(player, subText, onClick)
    local card = Instance.new("TextButton")
    card.Size = UDim2.new(1, -5, 0, 54)
    card.BackgroundColor3 = Color3.fromRGB(38, 29, 58)
    card.Text = ""
    card.AutoButtonColor = true
    card.Parent = Content
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
    local img = Instance.new("ImageLabel")
    img.Size = UDim2.fromOffset(42, 42)
    img.Position = UDim2.fromOffset(8, 6)
    img.BackgroundColor3 = DARK
    img.BorderSizePixel = 0
    img.Parent = card
    Instance.new("UICorner", img).CornerRadius = UDim.new(1, 0)
    task.spawn(function()
        local ok, url = pcall(function()
            return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and url and img.Parent then img.Image = url end
    end)
    local nm = Instance.new("TextLabel")
    nm.Size = UDim2.new(1, -66, 0, 24)
    nm.Position = UDim2.fromOffset(58, 5)
    nm.BackgroundTransparency = 1
    nm.Text = player.DisplayName .. " (@" .. player.Name .. ")"
    nm.TextColor3 = WHITE
    nm.Font = Enum.Font.GothamBold
    nm.TextSize = 13
    nm.TextXAlignment = Enum.TextXAlignment.Left
    nm.TextTruncate = Enum.TextTruncate.AtEnd
    nm.Parent = card
    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -66, 0, 18)
    sub.Position = UDim2.fromOffset(58, 29)
    sub.BackgroundTransparency = 1
    sub.Text = subText or ""
    sub.TextColor3 = GREY
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 11
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.TextTruncate = Enum.TextTruncate.AtEnd
    sub.Parent = card
    if onClick then
        guardedClick(card, Content, function()
            local ok, err = pcall(onClick)
            if not ok then warn("[DiiUi HUB] " .. tostring(err)) end
        end)
    end
    return card, sub
end

-- TELEPORT TAB: AUTO PLAYER LIST
local function teleportTab()
    clearContent()

    label("📍 TELEPORT TO PLAYER")
    label("Pilih pemain dari daftar server:")

    local function refreshPlayers()
        clearContent()

        label("📍 TELEPORT TO PLAYER")
        label("PLAYER LIST - " .. #Players:GetPlayers() .. " PLAYERS")

        local any = false
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LP then
                any = true
                Inv.PlayerCard(player, "tap untuk teleport", function()
                    local target = player.Character
                    local targetRoot = target and
                        target:FindFirstChild("HumanoidRootPart")

                    local myRoot = getCharacter():FindFirstChild(
                        "HumanoidRootPart"
                    )

                    if targetRoot and myRoot then
                        myRoot.CFrame =
                            targetRoot.CFrame * CFrame.new(0, 0, 3)
                        notify("Teleport dicoba ke " .. player.Name)
                    else
                        notify("Character pemain belum tersedia")
                    end
                end)
            end
        end
        if not any then label("Belum ada pemain lain di server.") end

        button("🔄  Refresh Player List", refreshPlayers)
    end

    refreshPlayers()
end

-- SPECTATOR TAB
local function spectatorTab()
    clearContent()
    label("SPECTATOR")
    local nameBox = textbox("Masukkan username pemain")
    button("Spectate Player", function()
        spectatePlayer(nameBox.Text)
    end)
    button("Stop Spectating", stopSpectate)

    label("PLAYER LIST  (tap = spectate)")
    local any = false
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            any = true
            Inv.PlayerCard(player, "tap untuk spectate", function()
                spectatePlayer(player.Name)
            end)
        end
    end
    if not any then label("Belum ada pemain lain di server.") end
end

--====================================
-- LIMITED ITEM VISUAL (CLIENT-SIDE COSMETIC PREVIEW)
-- Item hanya terlihat di client sendiri; tidak memberikan item/inventory.
--====================================
local LimitedPresets = {
    {Name="Spec Beta Biograft Energy Sword", AssetId=14876573, MeshId="rbxassetid://11996935", TextureId="rbxassetid://14876424", Effect="Diamond", Gear=true},
    {Name="St Patrick's Day Fairy", AssetId=226189871, MeshId="rbxassetid://226143404", TextureId="rbxassetid://226143506", Effect="Green"},
    {Name="Winter Fairy", AssetId=141742418, MeshId="rbxassetid://128216670", TextureId="rbxassetid://141740743", Effect="Cyan"},
    {Name="8-Bit HP Bar", AssetId=10159610478, Effect="Native"},
    {Name="8-Bit Extra Life", AssetId=10159606132, Effect="Native"},
    {Name="8-Bit Tabby Cat", AssetId=10159617728, Effect="Native"},
    {Name="8-Bit Roblox Coin", AssetId=10159622004, Effect="Native"},
    {Name="8-Bit Crown", AssetId=10159600649, Effect="Native"},
    {Name="Fiery Horns of the Netherworld", AssetId=215718515, Effect="Orange"},
    {Name="Frozen Horns of the Frigid Planes", AssetId=74891470, Effect="Blue"},
    {Name="Poisoned Horns of the Toxic Wasteland", AssetId=1744060292, Effect="GreenFire"},
    {Name="Sparkle Time Fedora", AssetId=1285307, Effect="Sparkles"},
    {Name="Valkyrie Helm", AssetId=1365767, Effect="None"},
    {Name="Dominus Empyreus", AssetId=21070012, Effect="None"},
    {Name="💀 Headless Horseman (Headless)", Special="Headless"},
    {Name="🦴 Korblox Deathspeaker (kaki kanan)", Special="Korblox"},
}

local LimitedActive = {}
local LimitedConfig = {}
Inv.LSync = {Send = false, View = true}
local selectedLimited = LimitedPresets[1].Name
local function defaultLimitedConfig()
    return {Scale=100, X=0, Y=0, Z=0, RX=0, RY=0, RZ=0, Effects=true}
end
local function getLimitedConfig(name)
    if not LimitedConfig[name] then LimitedConfig[name] = defaultLimitedConfig() end
    return LimitedConfig[name]
end
local function muteNative(handle, mute)
    for _, d in ipairs(handle:GetDescendants()) do
        if d:IsA("ParticleEmitter") and string.sub(d.Name, 1, 13) ~= "DiiUi_Limited" then
            d:SetAttribute("DiiUiOff", mute)
            if mute then d.Enabled = false end
        end
    end
end
local function addLimitedEffect(handle, kind)
    if kind == "None" or kind == "Native" then return end
    if kind == "Pixel" then
        -- AURA HALUS HD: kubah cahaya cyan menempel di mahkota + serpihan kuning/oranye di atas
        local function emitter(name, tex)
            local e = Instance.new("ParticleEmitter")
            e.Name = name
            e.Texture = tex
            e.LightEmission = 1
            e.LightInfluence = 0
            e.EmissionDirection = Enum.NormalId.Top
            e.Shape = Enum.ParticleEmitterShape.Box
            e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
            e.Rotation = NumberRange.new(0, 360)
            e.RotSpeed = NumberRange.new(-20, 20)
            e.Parent = handle
            return e
        end
        local function seq(...) return NumberSequence.new({...}) end
        local K = NumberSequenceKeypoint.new
        local C = ColorSequenceKeypoint.new
        local cyan = Color3.fromRGB(40, 225, 235)
        local green = Color3.fromRGB(80, 230, 120)
        local yellow = Color3.fromRGB(235, 230, 60)
        local orange = Color3.fromRGB(255, 120, 40)

        -- 1) kubah cahaya lebar, rendah, menempel di mahkota
        local dome = emitter("DiiUi_LimitedHaze", "rbxasset://textures/particles/smoke_main.dds")
        dome.Color = ColorSequence.new({C(0, cyan), C(1, cyan:Lerp(green, 0.5))})
        dome.Size = seq(K(0, 1.8), K(0.5, 2.4), K(1, 2.8))
        dome.Transparency = seq(K(0, 1), K(0.2, 0.55), K(0.7, 0.8), K(1, 1))
        dome.Lifetime = NumberRange.new(0.9, 1.3)
        dome.Rate = 12
        dome.Speed = NumberRange.new(0.15, 0.5)
        dome.SpreadAngle = Vector2.new(45, 45)
        dome.Acceleration = Vector3.new(0, 0.5, 0)

        -- 2) inti terang cyan -> hijau (lembut, rendah)
        local core = emitter("DiiUi_LimitedAura", "rbxasset://textures/particles/fire_main.dds")
        core.Color = ColorSequence.new({C(0, cyan), C(0.6, cyan:Lerp(green, 0.6)), C(1, green)})
        core.Size = seq(K(0, 0.9), K(0.3, 1.5), K(1, 0.6))
        core.Transparency = seq(K(0, 1), K(0.15, 0.3), K(0.7, 0.65), K(1, 1))
        core.Lifetime = NumberRange.new(0.7, 1.1)
        core.Rate = 20
        core.Speed = NumberRange.new(0.4, 0.9)
        core.SpreadAngle = Vector2.new(25, 25)
        core.Acceleration = Vector3.new(0, 0.9, 0)

        -- 3) serpihan kuning -> oranye kecil di bagian atas
        local top = emitter("DiiUi_LimitedTop", "rbxasset://textures/particles/fire_main.dds")
        top.Color = ColorSequence.new({C(0, green), C(0.4, yellow), C(1, orange)})
        top.Size = seq(K(0, 0.45), K(0.4, 0.5), K(1, 0.15))
        top.Transparency = seq(K(0, 1), K(0.2, 0.35), K(0.7, 0.6), K(1, 1))
        top.Lifetime = NumberRange.new(1.0, 1.5)
        top.Rate = 9
        top.Speed = NumberRange.new(1.0, 1.8)
        top.SpreadAngle = Vector2.new(18, 18)
        top.Acceleration = Vector3.new(0, 0.6, 0)

        -- 4) butir cahaya halus
        local dust = emitter("DiiUi_LimitedDust", "rbxasset://textures/particles/sparkles_main.dds")
        dust.Color = ColorSequence.new({C(0, cyan), C(1, yellow)})
        dust.Size = seq(K(0, 0.16), K(1, 0))
        dust.Transparency = seq(K(0, 0.1), K(1, 1))
        dust.Lifetime = NumberRange.new(1.0, 1.8)
        dust.Rate = 6
        dust.Speed = NumberRange.new(0.6, 1.4)
        dust.SpreadAngle = Vector2.new(40, 40)

        -- cahaya lembut sekitar mahkota
        local glow = Instance.new("PointLight")
        glow.Name = "DiiUi_LimitedGlow"
        glow.Color = Color3.fromRGB(70, 230, 210)
        glow.Brightness = 1.5
        glow.Range = 6
        glow.Parent = handle
        return
    end
    if kind == "Diamond" or kind == "Crown" or kind == "Green" or kind == "Cyan" or kind == "Sparkles" then
        local color = kind == "Diamond" and Color3.fromRGB(190,240,255)
            or kind == "Green" and Color3.fromRGB(70,255,100)
            or kind == "Cyan" and Color3.fromRGB(130,230,255)
            or Color3.fromRGB(255,215,90)
        local pe = Instance.new("ParticleEmitter")
        pe.Name = "DiiUi_LimitedParticles"
        pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        pe.Color = ColorSequence.new(color)
        pe.LightEmission = 1
        pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0)})
        pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)})
        pe.Lifetime = NumberRange.new(0.6, 1.2)
        pe.Rate = 8
        pe.Speed = NumberRange.new(0.3, 1)
        pe.SpreadAngle = Vector2.new(180, 180)
        pe.Acceleration = Vector3.new(0, 1, 0)
        pe.Parent = handle
    else
        local fire = Instance.new("Fire")
        fire.Name = "DiiUi_LimitedFire"
        fire.Color = kind == "Orange" and Color3.fromRGB(255,140,30)
            or kind == "Blue" and Color3.fromRGB(60,170,255)
            or Color3.fromRGB(70,255,70)
        fire.SecondaryColor = fire.Color:Lerp(Color3.new(1,1,1), 0.35)
        fire.Size = 3
        fire.Heat = 5
        fire.Parent = handle
    end
end
local function applyLimitedTransform(name)
    local entry = LimitedActive[name]
    if not entry or not entry.Handle or not entry.Handle.Parent then return end
    local c = entry.Config
    local factor = math.clamp((tonumber(c.Scale) or 100) / 100, 0.1, 4)
    if entry.Weld then
        entry.Weld.C0 = entry.BaseC0
            * CFrame.new((c.X or 0)/10, (c.Y or 0)/10, (c.Z or 0)/10)
            * CFrame.Angles(math.rad(c.RX or 0), math.rad(c.RY or 0), math.rad(c.RZ or 0))
    end
    if entry.Mesh and entry.BaseMeshScale then
        entry.Mesh.Scale = entry.BaseMeshScale * factor
    elseif entry.BaseSize then
        entry.Handle.Size = entry.BaseSize * factor
    end
    entry.Handle:SetAttribute("DiiUiFXOn", c.Effects)
    for _, d in ipairs(entry.Handle:GetDescendants()) do
        if d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Sparkles") or d:IsA("Smoke") or d:IsA("PointLight") then
            d.Enabled = c.Effects and not d:GetAttribute("DiiUiOff")
        end
    end
end
local function removeLimitedItem(name)
    local entry = LimitedActive[name]
    if entry then
        pcall(function() entry.Model:Destroy() end)
        LimitedActive[name] = nil
    end
end
local AssetCache, AssetLoading = {}, {}
AssetCache.Err = {}   -- [id] = alasan gagal terakhir (disimpan di sini agar tidak menambah variabel lokal)
-- Muat aset dengan beberapa cara + batas waktu 15 detik (sebelumnya bisa menggantung selamanya
-- di executor yang GetObjects-nya macet, sehingga tombol item "tidak ada reaksi").
local function loadAsset(id)
    id = tonumber(id) or id
    if AssetCache[id] then return AssetCache[id] end
    if AssetLoading[id] then
        local t0 = os.clock()
        while AssetLoading[id] and os.clock() - t0 < 16 do task.wait(0.1) end
        return AssetCache[id]
    end
    AssetLoading[id] = true
    local finished = false
    task.spawn(function()
        local methods = {
            function() return game:GetObjects("rbxassetid://" .. tostring(id)) end,
            function() return game:GetObjects("http://www.roblox.com/asset/?id=" .. tostring(id)) end,
            function() return game:GetService("InsertService"):LoadAsset(tonumber(id)) end,
        }
        local lastErr = "tidak ada respon"
        for _, fn in ipairs(methods) do
            local ok, result = pcall(fn)
            local obj
            if ok then
                if type(result) == "table" then obj = result[1]
                elseif typeof(result) == "Instance" then obj = result end
                if not obj then lastErr = "aset kosong / tidak bisa diakses" end
            else
                lastErr = tostring(result)
            end
            if obj then
                -- InsertService membungkus aset di Model; ambil isinya kalau ada
                if obj:IsA("Model") and obj.Name == "Model" and #obj:GetChildren() == 1 and not obj:FindFirstChildWhichIsA("BasePart") then
                    local inner = obj:GetChildren()[1]
                    if inner then obj = inner end
                end
                AssetCache[id] = obj
                AssetCache.Err[id] = nil
                break
            end
        end
        if not AssetCache[id] then AssetCache.Err[id] = lastErr end
        finished = true
        AssetLoading[id] = nil
    end)
    local t0 = os.clock()
    while not finished and os.clock() - t0 < 15 do task.wait(0.1) end
    if not finished then
        AssetCache.Err[id] = "timeout (executor tidak merespon GetObjects)"
        AssetLoading[id] = nil
    end
    return AssetCache[id]
end
local function getAssetClone(id)
    local a = loadAsset(id)
    return a and a:Clone() or nil
end
local function preloadAsset(id)
    if id and not AssetCache[id] and not AssetLoading[id] then
        task.spawn(loadAsset, id)
    end
end
-- preload semua preset di latar belakang supaya saat ditekan langsung muncul
task.spawn(function()
    for _, it in ipairs(LimitedPresets) do
        preloadAsset(it.AssetId)
        task.wait(0.15)
    end
end)

-- HEADLESS & KORBLOX (visual lokal): bukan aksesori, tapi mengubah tampilan badan di layarmu.
-- Disimpan di LimitedPresets.Special supaya tidak menambah variabel lokal utama (batas 200).
do
    local SP = {}                 -- SP.Headless / SP.Korblox = state aktif
    LimitedPresets.Special = SP
    LimitedPresets.KorbloxId = ""
    local conn

    local function applyHeadless(char)
        local head = char:FindFirstChild("Head")
        if not head then return nil, "Head belum tersedia" end
        local oldT = head.Transparency
        local decals = {}
        for _, d in ipairs(head:GetChildren()) do
            if d:IsA("Decal") then decals[d] = d.Transparency end
        end
        head.Transparency = 1
        for d in pairs(decals) do d.Transparency = 1 end
        return {Char = char, Head = head, Undo = {function()
            if head.Parent then head.Transparency = oldT end
            for d, t in pairs(decals) do if d.Parent then d.Transparency = t end end
        end}}
    end

    local function applyKorblox(char)
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return nil, "Humanoid belum tersedia" end
        local id = tonumber(string.match(tostring(LimitedPresets.KorbloxId or ""), "%d+"))
        local obj = id and getAssetClone(id) or nil
        local undo = {}
        if hum.RigType == Enum.HumanoidRigType.R6 then
            local leg = char:FindFirstChild("Right Leg")
            if not leg then return nil, "Right Leg tidak ditemukan" end
            -- ID bawaan ini dari ingatan saya & BELUM dites; kalau kosong/tidak muncul, isi Asset ID sendiri.
            local meshId, texId = "rbxassetid://902942096", "rbxassetid://902843398"
            if obj then
                local cm = obj:FindFirstChildWhichIsA("CharacterMesh", true)
                if cm and cm.MeshId ~= 0 then
                    meshId = "rbxassetid://" .. cm.MeshId
                    if cm.BaseTextureId ~= 0 then texId = "rbxassetid://" .. cm.BaseTextureId end
                end
            end
            local m = leg:FindFirstChildOfClass("SpecialMesh")
            if m then
                local o = {m.MeshType, m.MeshId, m.TextureId, m.Scale}
                table.insert(undo, function()
                    if m.Parent then m.MeshType, m.MeshId, m.TextureId, m.Scale = o[1], o[2], o[3], o[4] end
                end)
            else
                m = Instance.new("SpecialMesh")
                m.Name = "DiiUi_Korblox"
                m.Parent = leg
                table.insert(undo, function() m:Destroy() end)
            end
            m.MeshType = Enum.MeshType.FileMesh
            m.MeshId = meshId
            m.TextureId = texId
            m.Scale = Vector3.one
        else
            -- R15: butuh Asset ID paket kaki kanan R15 (yang berisi MeshPart), lalu dipasang menimpa kaki asli
            if not obj then
                return nil, "R15: isi dulu Asset ID Korblox kaki kanan R15 di kolom atas"
            end
            local found = 0
            for _, nm in ipairs({"RightUpperLeg", "RightLowerLeg", "RightFoot"}) do
                local orig = char:FindFirstChild(nm)
                local src = obj:FindFirstChild(nm, true)
                if orig and src and src:IsA("BasePart") then
                    local c = src:Clone()
                    for _, d in ipairs(c:GetDescendants()) do
                        if d:IsA("Weld") or d:IsA("Motor6D") or d:IsA("WeldConstraint")
                        or d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
                    end
                    c.Name = "DiiUi_Korblox_" .. nm
                    c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.Massless = false, false, false, false, true
                    local w = Instance.new("Weld")
                    w.Part0, w.Part1 = orig, c
                    w.Parent = c
                    c.Parent = char
                    local oldT = orig.Transparency
                    orig.Transparency = 1
                    table.insert(undo, function()
                        c:Destroy()
                        if orig.Parent then orig.Transparency = oldT end
                    end)
                    found = found + (1)
                end
            end
            if found == 0 then
                if obj then obj:Destroy() end
                return nil, "Asset itu tidak berisi MeshPart kaki R15 (RightUpperLeg/LowerLeg/Foot)"
            end
        end
        if obj then obj:Destroy() end
        return {Char = char, Undo = undo}
    end

    local function removeSpecial(kind)
        local st = SP[kind]
        if not st then return end
        for _, f in ipairs(st.Undo) do pcall(f) end
        SP[kind] = nil
        if not next(SP) and conn then conn:Disconnect() conn = nil end
    end

    local function ensureConn()
        if conn then return end
        conn = RunService.Heartbeat:Connect(function()
            local char = LP.Character
            for kind, st in pairs(SP) do
                if st.Char ~= char then
                    -- karakter respawn: pasang ulang ke karakter baru (dicoba tiap 0.5 dtk sampai siap)
                    if char and char:FindFirstChildOfClass("Humanoid") and os.clock() - (st.Retry or 0) > 0.5 then
                        st.Retry = os.clock()
                        local fn = (kind == "Headless") and applyHeadless or applyKorblox
                        local ok, new = pcall(fn, char)
                        if ok and new then
                            for _, f in ipairs(st.Undo) do pcall(f) end
                            SP[kind] = new
                        end
                    end
                elseif kind == "Headless" and st.Head and st.Head.Parent then
                    if st.Head.Transparency ~= 1 then st.Head.Transparency = 1 end
                    for _, d in ipairs(st.Head:GetChildren()) do
                        if d:IsA("Decal") and d.Transparency ~= 1 then d.Transparency = 1 end
                    end
                end
            end
        end)
    end

    function LimitedPresets.Toggle(kind)
        if SP[kind] then
            removeSpecial(kind)
            return true, "off"
        end
        local char = LP.Character
        if not char then return false, "Karakter belum tersedia" end
        local fn = (kind == "Headless") and applyHeadless or applyKorblox
        local st, err = fn(char)
        if not st then return false, err or "Gagal memasang" end
        SP[kind] = st
        ensureConn()
        return true
    end

    function LimitedPresets.ClearSpecial()
        for kind in pairs(table.clone(SP)) do removeSpecial(kind) end
    end
end

local function attachLimitedItem(item)
    if item.Special then return LimitedPresets.Toggle(item.Special) end
    local char = LP.Character
    local head = char and char:FindFirstChild("Head")
    if not head then return false, "Karakter/Head belum tersedia" end
    removeLimitedItem(item.Name)
    local asset = getAssetClone(item.AssetId)
    local model = Instance.new("Model")
    model.Name = "DiiUi_Limited_" .. item.Name:gsub("[^%w]", "_")
    local handle
    if asset then
        if asset:IsA("BasePart") then
            handle = asset
            handle.Parent = model
        elseif asset:IsA("Model") or asset:IsA("Accessory") or asset:IsA("Hat") or asset:IsA("Tool") then
            local found = asset:FindFirstChild("Handle", true) or asset:FindFirstChildWhichIsA("BasePart", true)
            if found then
                handle = found:Clone()
                handle.Parent = model
            end
            asset:Destroy()
        end
    end
    if not handle and not item.MeshId then
        model:Destroy()
        do
            local why = tostring(AssetCache.Err[tonumber(item.AssetId) or item.AssetId] or "")
            if why:find("GetObjects") and (why:find("nil") or why:find("not")) then
                why = "executor kamu tidak mendukung GetObjects"
            end
            return false, "Aset gagal dimuat: " .. (why ~= "" and why:sub(1, 70) or "ID salah / tidak bisa diakses")
        end
    end
    if not handle then
        handle = Instance.new("Part")
        handle.Name = "Handle"
        handle.Size = Vector3.new(1,1,1)
        handle.Parent = model
        if item.MeshId then
            local mesh = Instance.new("SpecialMesh")
            mesh.MeshType = Enum.MeshType.FileMesh
            mesh.MeshId = item.MeshId
            mesh.TextureId = item.TextureId or ""
            mesh.Parent = handle
        end
    end
    for _, d in ipairs(handle:GetDescendants()) do
        if d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("Motor6D") or d:IsA("SurfaceGui")
        or d:IsA("BillboardGui") or d:IsA("Beam") or d:IsA("Trail") then
            d:Destroy()
        end
    end
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("TouchTransmitter") then
            d:Destroy()
        elseif d:IsA("BasePart") then
            d.CanCollide = false
            d.CanTouch = false
            d.CanQuery = false
            d.Massless = true
            d.Anchored = false
        end
    end
    local baseC0 = CFrame.new(0, 1.3 + (item.Lift or 0), 0) -- lebih tinggi agar tidak masuk kepala
    if item.Gear then baseC0 = CFrame.new(0.7, -0.7, -0.8) * CFrame.Angles(math.rad(-90), 0, 0) end
    if item.Effect == "Pixel" then muteNative(handle, true) end
    addLimitedEffect(handle, item.Effect)
    local weld = Instance.new("Weld")
    weld.Name = "DiiUi_Attach"
    weld.Part0 = item.Gear and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or head) or head
    weld.Part1 = handle
    weld.C0 = baseC0
    weld.Parent = handle
    model.Parent = char
    local mesh = handle:FindFirstChildOfClass("SpecialMesh")
    LimitedActive[item.Name] = {
        Model=model, Handle=handle, Weld=weld, BaseC0=baseC0,
        BaseSize=handle.Size, Mesh=mesh, BaseMeshScale=mesh and mesh.Scale or nil,
        Config=getLimitedConfig(item.Name), Item=item
    }
    applyLimitedTransform(item.Name)
    return true
end

local function limitedItemTab()
    local LSync = Inv.LSync
    local toggleButton = Inv.ToggleButton -- toggleButton baru didefinisikan di bawah; ambil lewat Inv supaya tidak jadi nil
    clearContent()
    label("LIMITED ITEM VISUAL")
    label("Preview kosmetik. Aktifkan Sinkron supaya terlihat oleh pengguna script ini lainnya.")
    toggleButton("🌐  Sinkron: kirim item saya ke pengguna lain", function() return LSync.Send end, function()
        LSync.SetSend(not LSync.Send)
        notify(LSync.Send and "Sinkron ON: item dikirim lewat 1 baris kode di chat" or "Sinkron OFF")
    end)
    toggleButton("👁  Lihat item pengguna script lain", function() return LSync.View end, function()
        LSync.SetView(not LSync.View)
    end)
    label("⚡ TEMPEL ASSET ID LALU GENERATE")
    local idBox = textbox("Tempel Asset ID atau link katalog")
    idBox:GetPropertyChangedSignal("Text"):Connect(function()
        preloadAsset(tonumber(string.match(idBox.Text or "", "%d%d%d+")))
    end)
    local function generate(gear)
        local id = tonumber(string.match(idBox.Text or "", "%d%d%d+"))
        if not id then notify("Tempel Asset ID yang valid dulu") return end
        local item = {Name = "Custom " .. id .. (gear and " (tangan)" or ""), AssetId = id, Effect = "None", Gear = gear}
        local ok, err = attachLimitedItem(item)
        if ok then
            selectedLimited = item.Name
            limitedItemTab()
            notify(item.Name .. " dipasang secara lokal")
        else
            notify(err)
        end
    end
    button("⚡ Generate & Pasang di Kepala", function() generate(false) end)
    button("⚡ Generate & Pasang di Tangan", function() generate(true) end)
    label("🦴 KORBLOX / 💀 HEADLESS")
    label("Ada di daftar preset paling bawah (tap = pasang, tap lagi = lepas). Korblox R15 butuh Asset ID kaki kanan R15 dari katalog; R6 boleh dikosongkan.")
    do
        local kbBox = textbox("Asset ID Korblox (opsional, wajib utk R15)")
        kbBox.Text = tostring(LimitedPresets.KorbloxId or "")
        LimitedPresets.KbBox = kbBox
        kbBox.FocusLost:Connect(function() LimitedPresets.KorbloxId = kbBox.Text end)
    end
    label("ITEM PRESET")
    for _, item in ipairs(LimitedPresets) do
        button("➕  " .. item.Name, function()
            if item.Special and LimitedPresets.KbBox and LimitedPresets.KbBox.Parent then
                LimitedPresets.KorbloxId = LimitedPresets.KbBox.Text
            end
            if not item.Special and not AssetCache[item.AssetId] then notify("Memuat " .. item.Name .. "...") end
            local ok, err = attachLimitedItem(item)
            if ok then
                if not item.Special then selectedLimited = item.Name end
                limitedItemTab()
                notify(item.Name .. (err == "off" and " dilepas" or " dipasang secara lokal"))
            else
                notify(err)
            end
        end)
    end
    button("LEPAS SEMUA LIMITED ITEM", function()
        for name in pairs(LimitedActive) do removeLimitedItem(name) end
        LimitedPresets.ClearSpecial()
        notify("Semua item visual dilepas")
    end)
    label("PENGATURAN ITEM AKTIF")
    local names = {}
    for name in pairs(LimitedActive) do table.insert(names, name) end
    table.sort(names)
    if #names == 0 then label("Pasang item terlebih dahulu untuk mengatur.") return end
    for _, name in ipairs(names) do
        button("Pilih: " .. name, function()
            selectedLimited = name
            limitedItemTab()
        end)
    end
    label("Terpilih: " .. selectedLimited)
    local cfg = getLimitedConfig(selectedLimited)
    label("Geser slider ke samping. ⏪ ⏩ untuk atur halus.")
    local fields = {
        {"Ukuran (%)", "Scale", 20, 300},
        {"Posisi X (kiri/kanan)", "X", -300, 300},
        {"Posisi Y (atas/bawah)", "Y", -300, 300},
        {"Posisi Z (depan/belakang)", "Z", -300, 300},
        {"Rotasi X", "RX", -180, 180},
        {"Rotasi Y", "RY", -180, 180},
        {"Rotasi Z", "RZ", -180, 180},
    }
    for _, field in ipairs(fields) do
        slider(field[1], field[3], field[4], cfg[field[2]], 1, function(v)
            cfg[field[2]] = v
            applyLimitedTransform(selectedLimited)
        end)
    end
    local effectChoices = {
        {"Asli (bawaan item)", "Native"}, {"Aura Halus HD", "Pixel"}, {"Sparkle Emas", "Crown"}, {"Sparkle Es", "Diamond"},
        {"Sparkle Hijau", "Green"}, {"Api Oranye", "Orange"}, {"Api Biru", "Blue"}, {"Tanpa Efek", "None"},
    }
    local entry = LimitedActive[selectedLimited]
    local function setEffectChoice(idx)
        if not entry or not entry.Handle then return end
        entry.EffectIdx = idx
        for _, d in ipairs(entry.Handle:GetDescendants()) do
            if string.sub(d.Name, 1, 13) == "DiiUi_Limited" then d:Destroy() end
        end
        muteNative(entry.Handle, effectChoices[idx][2] ~= "Native")
        addLimitedEffect(entry.Handle, effectChoices[idx][2])
        applyLimitedTransform(selectedLimited)
    end
    local curIdx = entry and (entry.EffectIdx or (entry.Item.Effect == "Pixel" and 2 or 1)) or 1
    local effBtn
    effBtn = button("Ganti Efek: " .. effectChoices[curIdx][1], function()
        curIdx = curIdx % #effectChoices + 1
        setEffectChoice(curIdx)
        effBtn.Text = "Ganti Efek: " .. effectChoices[curIdx][1]
    end)
    button("Efek: ON / OFF", function()
        cfg.Effects = not cfg.Effects
        applyLimitedTransform(selectedLimited)
        notify("Efek " .. (cfg.Effects and "ON" or "OFF"))
    end)
    button("Reset Transform", function()
        LimitedConfig[selectedLimited] = defaultLimitedConfig()
        if LimitedActive[selectedLimited] then
            LimitedActive[selectedLimited].Config = LimitedConfig[selectedLimited]
        end
        applyLimitedTransform(selectedLimited)
        limitedItemTab()
    end)
end

--====================================
-- LIMITED SYNC: dilihat sesama pengguna script ini
-- Cara kerja: item yang kamu pasang dikirim sebagai 1 baris kode singkat
-- "[DUI] ..." di chat. Pengguna script lain otomatis menyembunyikan baris itu
-- dan menampilkan item di karaktermu. Pemain tanpa script melihat baris kode
-- itu di chat dan TIDAK melihat itemnya.
--====================================
do
    local LSync = Inv.LSync
    local TextChatService = game:GetService("TextChatService")
    local TAG = "[DUI] "
    local EMPTY = TAG .. "-"
    local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
    local function toB36(n)
        n = math.floor(n)
        if n <= 0 then return "0" end
        local s = ""
        while n > 0 do
            local r = n % 36
            s = B36:sub(r + 1, r + 1) .. s
            n = (n - r) / 36
        end
        return s
    end
    local function fromB36(s)
        local n = 0
        for c in s:gmatch(".") do
            local i = B36:find(c, 1, true)
            if not i then return nil end
            n = n * 36 + (i - 1)
        end
        return n
    end

    ---------------- KIRIM ----------------
    local function build()
        local names = {}
        for name in pairs(LimitedActive) do names[#names + 1] = name end
        table.sort(names)
        local msg = TAG
        local count = 0
        for _, name in ipairs(names) do
            local e = LimitedActive[name]
            local it, c = e.Item, e.Config
            if it and it.AssetId and c then
                local part = table.concat({
                    toB36(it.AssetId), it.Gear and 1 or 0, c.Scale or 100,
                    c.X or 0, c.Y or 0, c.Z or 0, c.RX or 0, c.RY or 0, c.RZ or 0,
                }, ",")
                local nxt = msg .. (count > 0 and "." or "") .. part
                if #nxt > 190 then break end   -- batas panjang chat
                msg, count = nxt, count + 1
            end
        end
        return count > 0 and msg or EMPTY
    end

    local function sendText(text)
        pcall(function()
            local ch = TextChatService:FindFirstChild("TextChannels")
            local general = ch and ch:FindFirstChild("RBXGeneral")
            if general then
                general:SendAsync(text)
            else
                game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(text, "All")
            end
        end)
    end

    ---------------- TERIMA & TAMPILKAN ----------------
    local Remote = {}   -- [UserId] = {list=, models={}, token=0, conn=}

    local function parse(text)
        if type(text) ~= "string" or text:sub(1, #TAG) ~= TAG then return nil end
        local body = text:sub(#TAG + 1)
        local list = {}
        if body == "@" or body == "?" then return nil end -- ping/pong deteksi pengguna (tab Server)
        if body == "-" then return list end
        for item in body:gmatch("[^%.]+") do
            local f = {}
            for v in item:gmatch("[^,]+") do f[#f + 1] = v end
            local id = fromB36(f[1] or "")
            if id and #f >= 9 then
                list[#list + 1] = {
                    id = id, gear = f[2] == "1",
                    scale = math.clamp(tonumber(f[3]) or 100, 20, 300),
                    x = math.clamp(tonumber(f[4]) or 0, -300, 300),
                    y = math.clamp(tonumber(f[5]) or 0, -300, 300),
                    z = math.clamp(tonumber(f[6]) or 0, -300, 300),
                    rx = math.clamp(tonumber(f[7]) or 0, -180, 180),
                    ry = math.clamp(tonumber(f[8]) or 0, -180, 180),
                    rz = math.clamp(tonumber(f[9]) or 0, -180, 180),
                }
            end
            if #list >= 4 then break end
        end
        return list
    end

    local function clearRemote(uid)
        local r = Remote[uid]
        if not r then return end
        r.token = (r.token or 0) + 1
        for _, m in ipairs(r.models or {}) do pcall(function() m:Destroy() end) end
        r.models = {}
    end

    local function buildRemoteModel(id)
        local asset = getAssetClone(id)
        if not asset then return nil end
        local model = Instance.new("Model")
        model.Name = "DiiUi_RemoteLimited"
        local handle
        if asset:IsA("BasePart") then
            handle = asset
            handle.Parent = model
        else
            local found = asset:FindFirstChild("Handle", true) or asset:FindFirstChildWhichIsA("BasePart", true)
            if found then
                handle = found:Clone()
                handle.Parent = model
            end
            asset:Destroy()
        end
        if not handle then model:Destroy() return nil end
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("Motor6D") or d:IsA("SurfaceGui")
            or d:IsA("BillboardGui") or d:IsA("Beam") or d:IsA("Trail")
            or d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("TouchTransmitter") then
                d:Destroy()
            elseif d:IsA("BasePart") then
                d.CanCollide, d.CanTouch, d.CanQuery, d.Massless, d.Anchored = false, false, false, true, false
            end
        end
        return model, handle
    end

    local function render(plr)
        local r = Remote[plr.UserId]
        if not r or not LSync.View then return end
        clearRemote(plr.UserId)
        local token = r.token
        local char = plr.Character
        local head = char and char:FindFirstChild("Head")
        if not head then return end
        for _, d in ipairs(r.list) do
            task.spawn(function()
                local model, handle = buildRemoteModel(d.id)
                if not model then return end
                if token ~= r.token or not char.Parent then model:Destroy() return end
                local part0 = head
                local baseC0 = CFrame.new(0, 1.3, 0)
                if d.gear then
                    part0 = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or head
                    baseC0 = CFrame.new(0.7, -0.7, -0.8) * CFrame.Angles(math.rad(-90), 0, 0)
                end
                local factor = d.scale / 100
                local mesh = handle:FindFirstChildOfClass("SpecialMesh")
                if mesh then mesh.Scale = mesh.Scale * factor else handle.Size = handle.Size * factor end
                local weld = Instance.new("Weld")
                weld.Part0, weld.Part1 = part0, handle
                weld.C0 = baseC0 * CFrame.new(d.x / 10, d.y / 10, d.z / 10)
                    * CFrame.Angles(math.rad(d.rx), math.rad(d.ry), math.rad(d.rz))
                weld.Parent = handle
                model.Parent = char
                table.insert(r.models, model)
            end)
        end
    end

    local function onText(text, plr)
        if not plr or plr == LP then return end
        local list = parse(text)
        if not list then return end
        local r = Remote[plr.UserId]
        if not r then
            r = {models = {}, token = 0}
            Remote[plr.UserId] = r
        end
        r.list = list
        if not r.conn then
            r.conn = plr.CharacterAdded:Connect(function()
                task.wait(1)
                render(plr)
            end)
        end
        render(plr)
    end

    -- sembunyikan baris "[DUI] ..." dari chat milik pengguna script
    pcall(function()
        local old = TextChatService.OnIncomingMessage
        TextChatService.OnIncomingMessage = function(m)
            local props = old and old(m) or nil
            if type(m.Text) == "string" and m.Text:sub(1, #TAG) == TAG then
                props = props or Instance.new("TextChatMessageProperties")
                props.Text = ""
                props.PrefixText = ""
            end
            return props
        end
    end)
    pcall(function()
        TextChatService.MessageReceived:Connect(function(m)
            local src = m.TextSource
            if src then onText(m.Text, Players:GetPlayerByUserId(src.UserId)) end
        end)
    end)
    local function watch(plr)
        if plr == LP then return end
        plr.Chatted:Connect(function(msg) onText(msg, plr) end)
    end
    for _, p in ipairs(Players:GetPlayers()) do watch(p) end
    Players.PlayerAdded:Connect(function(p)
        watch(p)
        -- beri tahu pemain baru item apa yang sedang kamu pakai
        if LSync.Send and LSync.LastSent and LSync.LastSent ~= EMPTY then
            task.delay(8, function() sendText(LSync.LastSent) end)
        end
    end)
    Players.PlayerRemoving:Connect(function(p)
        clearRemote(p.UserId)
        local r = Remote[p.UserId]
        if r and r.conn then r.conn:Disconnect() end
        Remote[p.UserId] = nil
    end)

    -- pengatur kirim: kirim hanya kalau perubahan sudah stabil (hindari spam chat)
    LSync.LastSent, LSync.LastTime = EMPTY, 0
    LSync.SetSend = function(on)
        LSync.Send = on
        if on then LSync.LastSent = EMPTY end
    end
    LSync.SetView = function(on)
        LSync.View = on
        for uid, r in pairs(Remote) do
            if on then
                local plr = Players:GetPlayerByUserId(uid)
                if plr then render(plr) end
            else
                clearRemote(uid)
            end
        end
    end
    task.spawn(function()
        local pending, stable = nil, 0
        while true do
            task.wait(3)
            if LSync.Send then
                local msg = build()
                if msg ~= LSync.LastSent then
                    if msg == pending then stable = stable + (1) else pending, stable = msg, 1 end
                    if stable >= 2 and os.clock() - LSync.LastTime > 6 then
                        LSync.LastSent, LSync.LastTime = msg, os.clock()
                        pending, stable = nil, 0
                        sendText(msg)
                    end
                else
                    pending, stable = nil, 0
                end
            end
        end
    end)
end

LP.CharacterAdded:Connect(function()
    for name in pairs(LimitedActive) do LimitedActive[name] = nil end
    if Inv.isOn() then
        task.wait(1)
        pcall(Inv.set, true)
    end
end)

--====================================
-- FREE CAM (CLIENT CAMERA ONLY)
--====================================
local CAS = game:GetService("ContextActionService")
local freeCam = {Enabled=false, Speed=35, Sensitivity=0.22, FOV=70, Pitch=0, Yaw=0, CFrame=nil,
    SavedType=nil, SavedSubject=nil, SavedFOV=70, Rotating=false, Saved=nil, LookTouch=nil,
    Hold={X=0, Y=0, Z=0},
    -- fitur baru: kamera mengikuti & goyang
    Follow=false, FollowTarget=nil, FollowDist=12, FollowSmooth=8, FocusPos=nil,
    Shake=false, ShakeAmt=0.35, ShakeMove=false}
local freeCamConnection
local FREECAM_ACTION = "DiiUiFreeCamLock"
local lockKeys = {
    Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
    Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.Space,
    Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
}

-- Pad kontrol sentuh (HP) - bisa digeser lewat header
local Pad = Instance.new("Frame")
Pad.Name = "FreeCamPad"
Pad.Size = UDim2.fromOffset(150, 172)
Pad.Position = UDim2.new(0, 10, 1, -190)
Pad.BackgroundTransparency = 1
Pad.Visible = false
Pad.Parent = Gui
local PadHandle = Instance.new("TextButton")
PadHandle.Size = UDim2.new(1, 0, 0, 24)
PadHandle.BackgroundColor3 = PURPLE
PadHandle.BackgroundTransparency = 0.25
PadHandle.Text = "🎥 Free Cam"
PadHandle.TextColor3 = WHITE
PadHandle.Font = Enum.Font.GothamBold
PadHandle.TextSize = 11
PadHandle.AutoButtonColor = false
PadHandle.Parent = Pad
Instance.new("UICorner", PadHandle).CornerRadius = UDim.new(0, 7)
makeDraggable(PadHandle, Pad)

local function holdButton(txt, x, y, axis, dir)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(46, 46)
    b.Position = UDim2.fromOffset(x, y)
    b.BackgroundColor3 = Color3.fromRGB(40, 30, 65)
    b.BackgroundTransparency = 0.25
    b.Text = txt
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 18
    b.AutoButtonColor = false
    b.Parent = Pad
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            freeCam.Hold[axis] = dir
            b.BackgroundColor3 = PURPLE
        end
    end)
    b.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if freeCam.Hold[axis] == dir then freeCam.Hold[axis] = 0 end
            b.BackgroundColor3 = Color3.fromRGB(40, 30, 65)
        end
    end)
end
holdButton("🔼", 52, 28, "Z", -1)
holdButton("⏪", 4, 76, "X", -1)
holdButton("⏩", 100, 76, "X", 1)
holdButton("🔽", 52, 124, "Z", 1)
holdButton("⏫", 4, 28, "Y", 1)
holdButton("⏬", 100, 28, "Y", -1)

-- Kunci karakter: tombol gerak tidak menggerakkan karakter selama Free Cam
local function lockCharacter(state)
    if state then
        CAS:BindActionAtPriority(FREECAM_ACTION, function()
            return Enum.ContextActionResult.Sink
        end, false, Enum.ContextActionPriority.High.Value, table.unpack(lockKeys))
    else
        CAS:UnbindAction(FREECAM_ACTION)
        local sv = freeCam.Saved
        if sv and sv.Hum and sv.Hum.Parent then
            sv.Hum.WalkSpeed = sv.WS
            if sv.UJP then sv.Hum.JumpPower = sv.JP else sv.Hum.JumpHeight = sv.JH end
        end
        freeCam.Saved = nil
    end
end

local function holdCharacterStill()
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    if not freeCam.Saved or freeCam.Saved.Hum ~= hum then
        freeCam.Saved = {Hum=hum, WS=hum.WalkSpeed, JP=hum.JumpPower, JH=hum.JumpHeight, UJP=hum.UseJumpPower}
    end
    hum.WalkSpeed = 0
    if freeCam.Saved.UJP then hum.JumpPower = 0 else hum.JumpHeight = 0 end
end

local function startFreeCam()
    local cam = workspace.CurrentCamera
    if not cam then return end
    freeCam.SavedType = cam.CameraType
    freeCam.SavedSubject = cam.CameraSubject
    freeCam.SavedFOV = cam.FieldOfView
    freeCam.CFrame = cam.CFrame
    local pitch, yaw = cam.CFrame:ToOrientation()
    freeCam.Pitch, freeCam.Yaw = pitch, yaw
    cam.CameraType = Enum.CameraType.Scriptable
    cam.FieldOfView = freeCam.FOV
    freeCam.Enabled = true
    freeCam.Hold.X, freeCam.Hold.Y, freeCam.Hold.Z = 0, 0, 0
    lockCharacter(true)
    Pad.Visible = UIS.TouchEnabled
    if freeCamConnection then freeCamConnection:Disconnect() end
    freeCamConnection = RunService.RenderStepped:Connect(function(dt)
        if not freeCam.Enabled then return end
        cam = workspace.CurrentCamera
        if not cam then return end
        holdCharacterStill()
        local move = Vector3.new(freeCam.Hold.X, freeCam.Hold.Y, freeCam.Hold.Z)
        if not UIS:GetFocusedTextBox() then
            if UIS:IsKeyDown(Enum.KeyCode.W) then move = move + (Vector3.new(0,0,-1)) end
            if UIS:IsKeyDown(Enum.KeyCode.S) then move = move + (Vector3.new(0,0,1)) end
            if UIS:IsKeyDown(Enum.KeyCode.A) then move = move + (Vector3.new(-1,0,0)) end
            if UIS:IsKeyDown(Enum.KeyCode.D) then move = move + (Vector3.new(1,0,0)) end
            if UIS:IsKeyDown(Enum.KeyCode.E) then move = move + (Vector3.new(0,1,0)) end
            if UIS:IsKeyDown(Enum.KeyCode.Q) then move = move + (Vector3.new(0,-1,0)) end
        end
        local rotation = CFrame.fromOrientation(freeCam.Pitch, freeCam.Yaw, 0)
        local speed = freeCam.Speed * (UIS:IsKeyDown(Enum.KeyCode.LeftShift) and 0.35 or 1)
        local followRoot
        if freeCam.Follow then
            local fchar = (freeCam.FollowTarget and freeCam.FollowTarget.Character) or LP.Character
            followRoot = fchar and fchar:FindFirstChild("HumanoidRootPart")
        end
        if followRoot then
            -- MODE IKUTI: kamera mengorbit target, W/S = dekat/jauh, geser layar/klik kanan = putar
            freeCam.FollowDist = math.clamp(freeCam.FollowDist + move.Z * speed * 0.35 * dt, 3, 200)
            local focus = followRoot.Position + Vector3.new(0, 2, 0)
            local a = 1 - math.exp(-dt * freeCam.FollowSmooth)
            freeCam.FocusPos = freeCam.FocusPos and freeCam.FocusPos:Lerp(focus, a) or focus
            freeCam.CFrame = CFrame.new(freeCam.FocusPos) * rotation * CFrame.new(0, 0, freeCam.FollowDist)
        else
            freeCam.FocusPos = nil
            local delta = rotation:VectorToWorldSpace(move)
            if delta.Magnitude > 0 then delta = delta.Unit end
            freeCam.CFrame = CFrame.new(freeCam.CFrame.Position + delta * speed * dt) * rotation
        end
        local final = freeCam.CFrame
        if freeCam.Shake then
            -- GOYANG: noise halus (bukan acak kasar) supaya terasa seperti kamera genggam
            local amp = freeCam.ShakeAmt
            if freeCam.ShakeMove then
                local spd = followRoot and followRoot.AssemblyLinearVelocity.Magnitude or (move.Magnitude * speed)
                amp = amp * math.clamp(spd / 16, 0.15, 2.5)
            end
            local t = os.clock()
            local nx = math.noise(t * 7.3, 0.11, 0.31)
            local ny = math.noise(0.27, t * 7.9, 0.73)
            local nr = math.noise(0.51, 0.93, t * 6.1)
            final = final * CFrame.new(nx * amp * 0.9, ny * amp * 0.9, 0)
                * CFrame.Angles(math.rad(ny * amp * 3), math.rad(nx * amp * 3), math.rad(nr * amp * 4))
        end
        cam.CameraType = Enum.CameraType.Scriptable
        cam.CFrame = final
        cam.FieldOfView = freeCam.FOV
    end)
end

local function stopFreeCam()
    freeCam.Enabled = false
    freeCam.Rotating = false
    freeCam.LookTouch = nil
    freeCam.Hold.X, freeCam.Hold.Y, freeCam.Hold.Z = 0, 0, 0
    freeCam.FocusPos = nil
    Pad.Visible = false
    UIS.MouseBehavior = Enum.MouseBehavior.Default
    if freeCamConnection then freeCamConnection:Disconnect(); freeCamConnection = nil end
    lockCharacter(false)
    local cam = workspace.CurrentCamera
    if cam then
        cam.CameraType = freeCam.SavedType or Enum.CameraType.Custom
        cam.CameraSubject = freeCam.SavedSubject
            or (LP.Character and LP.Character:FindFirstChildOfClass("Humanoid"))
        cam.FieldOfView = freeCam.SavedFOV or 70
    end
end

Gui.Destroying:Connect(function()
    if freeCam.Enabled then pcall(stopFreeCam) end
    pcall(LimitedPresets.ClearSpecial)
    for name in pairs(LimitedActive) do pcall(removeLimitedItem, name) end
end)

UIS.InputBegan:Connect(function(input, processed)
    if not freeCam.Enabled or processed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        freeCam.Rotating = true
        UIS.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
    elseif input.UserInputType == Enum.UserInputType.Touch and not freeCam.LookTouch then
        freeCam.LookTouch = input -- geser di layar kosong untuk melihat sekitar
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        freeCam.Rotating = false
        UIS.MouseBehavior = Enum.MouseBehavior.Default
    elseif input == freeCam.LookTouch then
        freeCam.LookTouch = nil
    end
end)
UIS.InputChanged:Connect(function(input)
    if not freeCam.Enabled then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement and freeCam.Rotating then
        freeCam.Yaw = freeCam.Yaw - math.rad(input.Delta.X * freeCam.Sensitivity)
        freeCam.Pitch = math.clamp(freeCam.Pitch - math.rad(input.Delta.Y * freeCam.Sensitivity), -math.rad(89), math.rad(89))
    elseif input == freeCam.LookTouch then
        freeCam.Yaw = freeCam.Yaw - math.rad(input.Delta.X * freeCam.Sensitivity * 1.4)
        freeCam.Pitch = math.clamp(freeCam.Pitch - math.rad(input.Delta.Y * freeCam.Sensitivity * 1.4), -math.rad(89), math.rad(89))
    elseif input.UserInputType == Enum.UserInputType.MouseWheel then
        freeCam.FOV = math.clamp(freeCam.FOV - input.Position.Z * 4, 10, 120)
    end
end)

local function freeCamTab()
    clearContent()
    label("FREE CAM")
    label("PC: WASD + Q/E, tahan klik kanan untuk melihat.\nHP: pakai tombol panah di layar, geser layar kosong untuk melihat. Karakter tidak ikut bergerak.")
    button(freeCam.Enabled and "Matikan Free Cam" or "Aktifkan Free Cam", function()
        if freeCam.Enabled then stopFreeCam() else startFreeCam() end
        freeCamTab()
    end)
    slider("Kecepatan", 1, 150, freeCam.Speed, 1, function(v) freeCam.Speed = v end)
    slider("FOV", 10, 120, freeCam.FOV, 1, function(v)
        freeCam.FOV = v
        if freeCam.Enabled and workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = v end
    end)
    slider("Sensitivitas Kamera", 0.05, 1, freeCam.Sensitivity, 0.01, function(v) freeCam.Sensitivity = v end, "%.2f")
    -- helper lokal (toggleButton & dn didefinisikan setelah fungsi ini, jadi tidak terlihat di sini)
    local function tgl(text, getState, onToggle)
        local b
        local function paint()
            local on = getState()
            b.Text = text .. (on and "  :  ON ✅" or "  :  OFF")
            b.BackgroundColor3 = on and Color3.fromRGB(40, 150, 90) or Color3.fromRGB(65, 39, 105)
        end
        b = button(text, function() onToggle() paint() end)
        paint()
    end
    label("🎥 KAMERA IKUTI")
    tgl("🎯  Kamera Ngikutin Karakter",
        function() return freeCam.Follow end,
        function()
            freeCam.Follow = not freeCam.Follow
            freeCam.FocusPos = nil
            if freeCam.Follow and not freeCam.Enabled then startFreeCam() end
            freeCamTab()
        end)
    do
        local who = freeCam.FollowTarget and freeCam.FollowTarget.Parent == Players
            and freeCam.FollowTarget.Name or "Diri sendiri"
        button("👤  Target ikut: " .. who .. "  (tap = ganti)", function()
            local list = {false}
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LP then table.insert(list, pl) end
            end
            local cur = 1
            for i, v in ipairs(list) do
                if v == (freeCam.FollowTarget or false) then cur = i end
            end
            local nxt = list[cur % #list + 1]
            freeCam.FollowTarget = nxt or nil
            freeCam.FocusPos = nil
            freeCamTab()
        end)
    end
    slider("Jarak Kamera (mode ikuti)", 3, 80, freeCam.FollowDist, 1, function(v) freeCam.FollowDist = v end)
    slider("Kehalusan Ikut (kecil = lembut)", 2, 30, freeCam.FollowSmooth, 1, function(v) freeCam.FollowSmooth = v end)
    label("📳 KAMERA GOYANG")
    tgl("📳  Kamera Goyang",
        function() return freeCam.Shake end,
        function()
            freeCam.Shake = not freeCam.Shake
            if freeCam.Shake and not freeCam.Enabled then startFreeCam() end
        end)
    tgl("🏃  Goyang makin kuat saat bergerak",
        function() return freeCam.ShakeMove end,
        function() freeCam.ShakeMove = not freeCam.ShakeMove end)
    slider("Kekuatan Goyang", 0.05, 2, freeCam.ShakeAmt, 0.05, function(v) freeCam.ShakeAmt = v end, "%.2f")
    button("Reset Kamera", function()
        freeCam.Speed, freeCam.FOV, freeCam.Sensitivity = 35, 70, 0.22
        freeCam.Follow, freeCam.Shake, freeCam.ShakeMove = false, false, false
        freeCam.FollowDist, freeCam.FollowSmooth, freeCam.ShakeAmt = 12, 8, 0.35
        freeCam.FollowTarget, freeCam.FocusPos = nil, nil
        if freeCam.Enabled then stopFreeCam() end
        freeCamTab()
    end)
end

--====================================
-- COIN HUTAN
-- Saldo coin (read-only) + pencari koin di map (highlight / ambil).
-- Jumlah koin bisa diatur lewat slider.
--====================================
local coinHutanTab
do
local CoinHutan = {
    Amount = 10,
    Keywords = {"coin", "koin"},
    Running = false,
    Highlights = {},
}

local function coinMatches(name)
    name = name:lower()
    for _, k in ipairs(CoinHutan.Keywords) do
        if k ~= "" and name:find(k, 1, true) then return true end
    end
    return false
end

local function coinPart(obj)
    if obj:IsA("BasePart") then return obj end
    if obj:IsA("Model") then
        return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
    end
end

local function coinScan()
    local found, seen = {}, {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if (obj:IsA("BasePart") or obj:IsA("Model")) and coinMatches(obj.Name) then
            local part = coinPart(obj)
            local owner = part and part:FindFirstAncestorOfClass("Model")
            if part and not seen[part]
            and not (owner and Players:GetPlayerFromCharacter(owner)) then
                seen[part] = true
                table.insert(found, {obj = obj, part = part})
            end
        end
    end
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        table.sort(found, function(x, y)
            return (x.part.Position - hrp.Position).Magnitude
                < (y.part.Position - hrp.Position).Magnitude
        end)
    end
    return found
end

local function coinClearHighlights()
    for _, h in ipairs(CoinHutan.Highlights) do pcall(function() h:Destroy() end) end
    CoinHutan.Highlights = {}
end

local function coinHighlight(list)
    coinClearHighlights()
    for i = 1, math.min(CoinHutan.Amount, #list) do
        local h = Instance.new("Highlight")
        h.FillColor = Color3.fromRGB(255, 215, 0)
        h.OutlineColor = Color3.new(1, 1, 1)
        h.FillTransparency = 0.3
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Adornee = list[i].obj
        h.Parent = Gui
        table.insert(CoinHutan.Highlights, h)
    end
end

Gui.Destroying:Connect(function()
    CoinHutan.Running = false
    coinClearHighlights()
end)

coinHutanTab = function()
    clearContent()
    label("🪙 COIN HUTAN")

    -- saldo coin (read-only)
    local balanceLabel = label("Coins: memuat...")
    local function refreshCoinBalance()
        local stats = LP:FindFirstChild("leaderstats")
        local coins = stats and (
            stats:FindFirstChild("Coins")
            or stats:FindFirstChild("Coin")
            or stats:FindFirstChild("Cash")
        )
        if coins and (coins:IsA("IntValue") or coins:IsA("NumberValue")) then
            balanceLabel.Text = "Coins: " .. tostring(coins.Value)
        else
            balanceLabel.Text = "Coins: tidak ditemukan"
        end
    end
    button("🔄  Refresh Coin Balance", refreshCoinBalance)
    refreshCoinBalance()

    -- pencari koin
    label("🔍 CARI KOIN DI MAP")
    slider("Jumlah Koin", 1, 100, CoinHutan.Amount, 1, function(v)
        CoinHutan.Amount = math.floor(v)
    end)

    local kb = textbox("Kata kunci nama koin, pisah koma (contoh: coin,koin)")
    kb.Text = table.concat(CoinHutan.Keywords, ",")
    local function applyKeywords()
        local list = {}
        for k in kb.Text:gmatch("[^,]+") do
            k = k:gsub("^%s+", ""):gsub("%s+$", ""):lower()
            if k ~= "" then table.insert(list, k) end
        end
        if #list > 0 then CoinHutan.Keywords = list end
    end

    local status = label("Siap.")
    local function setStatus(t)
        if status and status.Parent then status.Text = t end
    end

    button("🔍  Cari & tandai koin", function()
        applyKeywords()
        local list = coinScan()
        coinHighlight(list)
        setStatus(("Ditemukan %d koin, %d ditandai."):format(
            #list, math.min(CoinHutan.Amount, #list)))
    end)

    button("🪙  Ambil koin", function()
        if CoinHutan.Running then return end
        applyKeywords()
        local list = coinScan()
        if #list == 0 then
            setStatus("Koin tidak ditemukan. Coba ganti kata kunci.")
            return
        end
        coinHighlight(list)
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        CoinHutan.Running = true
        task.spawn(function()
            local origin = hrp.CFrame
            local total = math.min(CoinHutan.Amount, #list)
            local got = 0
            for i = 1, total do
                if not CoinHutan.Running or not hrp.Parent then break end
                local item = list[i]
                if item.part and item.part.Parent then
                    hrp.CFrame = item.part.CFrame + Vector3.new(0, 2, 0)
                    if firetouchinterest then
                        pcall(function()
                            firetouchinterest(hrp, item.part, 0)
                            firetouchinterest(hrp, item.part, 1)
                        end)
                    end
                    got = got + (1)
                    setStatus(("Mengambil %d / %d"):format(got, total))
                    task.wait(0.25)
                end
            end
            if hrp.Parent then hrp.CFrame = origin end
            CoinHutan.Running = false
            setStatus(("Selesai: %d koin dikunjungi."):format(got))
        end)
    end)

    button("🛑  Stop / Hapus tanda", function()
        CoinHutan.Running = false
        coinClearHighlights()
        setStatus("Dihentikan.")
    end)

    label("Kalau koin tidak ketemu, ganti kata kunci sesuai nama koin di map.")
end
end

--====================================
-- SPEED & JUMP (1 menu: kecepatan lari + tinggi lompat)
-- Hanya mengubah Humanoid milik client sendiri.
--====================================
local Move = {Speed = nil, Jump = nil, Base = nil}
local function myHumanoid()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function applyMove()
    if freeCam.Enabled then return end
    local hum = myHumanoid()
    if not hum then return end
    if Move.Speed and hum.WalkSpeed ~= Move.Speed then
        hum.WalkSpeed = Move.Speed
    end
    if Move.Jump then
        if hum.UseJumpPower then
            if hum.JumpPower ~= Move.Jump then hum.JumpPower = Move.Jump end
        else
            local h = (Move.Jump ^ 2) / (2 * math.max(workspace.Gravity, 1))
            if math.abs(hum.JumpHeight - h) > 0.01 then hum.JumpHeight = h end
        end
    end
end
local function captureMoveBase()
    if Move.Base or freeCam.Enabled then return end
    local hum = myHumanoid()
    if hum then
        Move.Base = {WS = hum.WalkSpeed, JP = hum.JumpPower, JH = hum.JumpHeight, UJP = hum.UseJumpPower}
    end
end
local moveConn = RunService.Heartbeat:Connect(applyMove)
Gui.Destroying:Connect(function()
    moveConn:Disconnect()
    pcall(function()
        local hum, b = myHumanoid(), Move.Base
        if hum and b then
            hum.WalkSpeed = b.WS
            if b.UJP then hum.JumpPower = b.JP else hum.JumpHeight = b.JH end
        end
    end)
end)
LP.CharacterAdded:Connect(function() Move.Base = nil end)

local function moveSection()
    label("⚡ SPEED & JUMP")
    label("Kecepatan lari dan tinggi lompat dalam satu menu. Tetap aktif walau game mereset nilainya.")
    captureMoveBase()
    local hum = myHumanoid()
    local baseSpeed = Move.Speed or (Move.Base and Move.Base.WS) or (hum and hum.WalkSpeed) or 16
    local baseJump = Move.Jump or (Move.Base and Move.Base.JP) or (hum and hum.JumpPower) or 50
    slider("Kecepatan Lari", 0, 300, baseSpeed, 1, function(v)
        captureMoveBase()
        Move.Speed = v
        applyMove()
    end)
    slider("Tinggi Lompat", 0, 400, baseJump, 1, function(v)
        captureMoveBase()
        Move.Jump = v
        applyMove()
    end)
    button("Preset Normal (16 / 50)", function()
        captureMoveBase()
        Move.Speed, Move.Jump = 16, 50
        applyMove()
        Inv.movementTab()
    end)
    button("Preset Cepat (50 / 100)", function()
        captureMoveBase()
        Move.Speed, Move.Jump = 50, 100
        applyMove()
        Inv.movementTab()
    end)
    button("Preset Super (100 / 200)", function()
        captureMoveBase()
        Move.Speed, Move.Jump = 100, 200
        applyMove()
        Inv.movementTab()
    end)
    button("Reset ke Nilai Asli Game", function()
        local h, b = myHumanoid(), Move.Base
        Move.Speed, Move.Jump = nil, nil
        if h and b then
            h.WalkSpeed = b.WS
            if b.UJP then h.JumpPower = b.JP else h.JumpHeight = b.JH end
        end
        Inv.movementTab()
    end)
end

--====================================
-- UTIL: nama pemain
--====================================
local function dn(p)
    if p.DisplayName ~= p.Name then
        return p.DisplayName .. " (@" .. p.Name .. ")"
    end
    return p.Name
end

local PINK = Color3.fromRGB(255, 60, 140)
local CHIP = Color3.fromRGB(48, 35, 70)
local CARD = Color3.fromRGB(38, 29, 58)

-- forward declarations (dipakai lintas fitur)
local Fly = {Enabled = false, Speed = 60, Vel = Vector3.zero, Up = 0, Aura = 1, AuraOn = true, WingsOn = true, T = 0, Flat = Vector3.new(0, 0, -1), AnimOn = true, Style = 1, Spin = 0, TrickN = 0, Flip = 0, Drill = 0, Mode = "pose", Preset = 1}
local stopFly
local updateTempelUI
local tempelUI = {cards = {}, subs = {}}

local toastLabel, toastToken = nil, 0
local function toast(msg)
    if not Gui.Parent then return end
    if not toastLabel then
        toastLabel = Instance.new("TextLabel")
        toastLabel.Name = "DiiUiToast"
        toastLabel.Size = UDim2.fromOffset(300, 36)
        toastLabel.AnchorPoint = Vector2.new(0.5, 0)
        toastLabel.Position = UDim2.new(0.5, 0, 0, 12)
        toastLabel.BackgroundColor3 = PANEL
        toastLabel.TextColor3 = WHITE
        toastLabel.Font = Enum.Font.GothamSemibold
        toastLabel.TextSize = 13
        toastLabel.TextWrapped = true
        toastLabel.ZIndex = 20
        toastLabel.Visible = false
        toastLabel.Parent = Gui
        Instance.new("UICorner", toastLabel).CornerRadius = UDim.new(0, 9)
        local st = Instance.new("UIStroke")
        st.Color = PINK
        st.Thickness = 1.2
        st.Parent = toastLabel
    end
    toastToken = toastToken + (1)
    local my = toastToken
    toastLabel.Text = tostring(msg)
    toastLabel.Visible = true
    task.delay(2.4, function()
        if toastToken == my and toastLabel then toastLabel.Visible = false end
    end)
end

-- kotak pilihan (grid 2 kolom). onPick(i) dipanggil saat ditekan. Mengembalikan fungsi refresh.
local function chipGrid(items, getSel, onPick, cellH)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, -5, 0, 0)
    holder.AutomaticSize = Enum.AutomaticSize.Y
    holder.BackgroundTransparency = 1
    holder.Parent = Content
    local grid = Instance.new("UIGridLayout")
    grid.CellSize = UDim2.new(0.5, -4, 0, cellH or 46)
    grid.CellPadding = UDim2.fromOffset(6, 6)
    grid.SortOrder = Enum.SortOrder.LayoutOrder
    grid.Parent = holder
    local btns = {}
    local function refresh()
        local sel = getSel()
        for i, b in ipairs(btns) do
            b.BackgroundColor3 = (i == sel) and PURPLE or CHIP
        end
    end
    for i, name in ipairs(items) do
        local b = Instance.new("TextButton")
        b.Text = name
        b.TextColor3 = WHITE
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = compact and 11 or 12
        b.TextWrapped = true
        b.AutoButtonColor = true
        b.LayoutOrder = i
        b.Parent = holder
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(function()
            local ok, err = pcall(onPick, i)
            if not ok then warn("[DiiUi HUB] " .. tostring(err)) end
            refresh()
        end)
        btns[i] = b
    end
    refresh()
    return refresh
end

-- tombol ON/OFF dengan warna status
local function toggleButton(text, getState, onToggle)
    local b
    local function paint()
        local on = getState()
        b.Text = text .. (on and "  :  ON ✅" or "  :  OFF")
        b.BackgroundColor3 = on and Color3.fromRGB(40, 150, 90) or Color3.fromRGB(65, 39, 105)
    end
    b = button(text, function()
        onToggle()
        paint()
        local PS = shared.DiiUiPersist
        if PS then PS.Toggle(text, getState()) end
    end, {id = text})
    do local PS = shared.DiiUiPersist if PS then PS.Reg["t:" .. text] = {get = getState, set = onToggle} end end
    paint()
    return b, paint
end

--====================================
-- SALIN AVATAR (lokal, hanya terlihat di layarmu)
-- Cara kerja: menyalin Accessory, baju, celana, warna kulit, wajah
-- langsung dari karakter pemain (instan) atau dari data avatar online.
--====================================
local AVATAR_CLASSES = {"Accessory", "Hat", "Shirt", "Pants", "ShirtGraphic", "BodyColors", "CharacterMesh"}
local function isAvatarPiece(inst)
    for _, cn in ipairs(AVATAR_CLASSES) do
        if inst:IsA(cn) then return true end
    end
    return false
end

local avatarBackup
local avatarBox
LP.CharacterAdded:Connect(function() avatarBackup = nil end)

local function snapshotAvatar(char)
    if avatarBackup then return end
    local b = {Pieces = {}}
    for _, c in ipairs(char:GetChildren()) do
        if isAvatarPiece(c) then table.insert(b.Pieces, c:Clone()) end
    end
    local head = char:FindFirstChild("Head")
    if head then
        local f = head:FindFirstChildOfClass("Decal")
        local m = head:FindFirstChildOfClass("SpecialMesh")
        b.Face = f and f:Clone()
        b.HeadMesh = m and m:Clone()
    end
    avatarBackup = b
end

local function removeAvatarPieces(char)
    for _, c in ipairs(char:GetChildren()) do
        if isAvatarPiece(c) then c:Destroy() end
    end
end

local function putPiece(src, char, hum)
    local n = src:Clone()
    for _, d in ipairs(n:GetDescendants()) do
        if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
            d:Destroy()
        end
    end
    if n:IsA("Accessory") or n:IsA("Hat") then
        -- buang weld bawaan (masih menunjuk ke karakter asal), biar dipasang ulang ke karaktermu
        for _, d in ipairs(n:GetDescendants()) do
            if d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("Motor6D") then d:Destroy() end
        end
        pcall(function() hum:AddAccessory(n) end)
    end
    if n.Parent ~= char then n.Parent = char end
end

local function setHeadLook(head, face, mesh)
    if not head then return end
    if face then
        local old = head:FindFirstChildOfClass("Decal")
        if old then old:Destroy() end
        face:Clone().Parent = head
    end
    if mesh then
        local old = head:FindFirstChildOfClass("SpecialMesh")
        if old then old:Destroy() end
        mesh:Clone().Parent = head
    end
end

local function applyAvatarFrom(src, name)
    local char, hum = LP.Character, myHumanoid()
    if not (char and hum) then notify("Karakter belum tersedia") return false end
    local pieces = {}
    for _, c in ipairs(src:GetChildren()) do
        if isAvatarPiece(c) then table.insert(pieces, c) end
    end
    local sHead = src:FindFirstChild("Head")
    local sFace = sHead and sHead:FindFirstChildOfClass("Decal")
    local sMesh = sHead and sHead:FindFirstChildOfClass("SpecialMesh")
    if #pieces == 0 and not sFace then
        notify("Avatar " .. name .. " kosong / tidak bisa dibaca")
        return false
    end
    snapshotAvatar(char)
    removeAvatarPieces(char)
    for _, c in ipairs(pieces) do putPiece(c, char, hum) end
    setHeadLook(char:FindFirstChild("Head"), sFace, sMesh)
    notify("Avatar " .. name .. " disalin (" .. #pieces .. " item)")
    return true
end

local function restoreAvatar()
    local char, hum = LP.Character, myHumanoid()
    if not (char and hum and avatarBackup) then notify("Belum ada avatar yang disalin") return end
    removeAvatarPieces(char)
    for _, piece in ipairs(avatarBackup.Pieces) do putPiece(piece, char, hum) end
    setHeadLook(char:FindFirstChild("Head"), avatarBackup.Face, avatarBackup.HeadMesh)
    notify("Avatar asli dikembalikan")
end

local function copyAvatar(userId, name)
    -- 1) pemain ada di server -> salin langsung dari karakternya (instan)
    for _, p in ipairs(Players:GetPlayers()) do
        if p.UserId == userId and p ~= LP and p.Character and p.Character:FindFirstChild("Head") then
            applyAvatarFrom(p.Character, name)
            return
        end
    end
    -- 2) tidak di server -> ambil data avatar online
    notify("Mengambil avatar " .. name .. "...")
    local ok, model = pcall(function() return Players:GetCharacterAppearanceAsync(userId) end)
    if ok and model then
        applyAvatarFrom(model, name)
        pcall(function() model:Destroy() end)
        return
    end
    -- 3) cadangan terakhir
    local hum = myHumanoid()
    local ok2, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(userId) end)
    if hum and ok2 and desc then
        snapshotAvatar(LP.Character)
        local ok3 = pcall(function() hum:ApplyDescription(desc) end)
        notify(ok3 and ("Avatar " .. name .. " diterapkan") or "Gagal menerapkan avatar")
    else
        notify("Gagal mengambil avatar (cek username / UserId)")
    end
end

local function avatarTab()
    clearContent()
    label("SALIN AVATAR")
    label("Tinggal tap username pemain, avatar langsung disalin. Hanya terlihat di layarmu.")
    local any = false
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            any = true
            Inv.PlayerCard(player, "tap untuk salin avatar", function()
                copyAvatar(player.UserId, player.Name)
            end)
        end
    end
    if not any then label("Belum ada pemain lain di server.") end
    button("🔙  Kembalikan Avatar Asli", restoreAvatar)
    label("PEMAIN DI LUAR SERVER (opsional)")
    avatarBox = textbox("Username atau UserId")
    button("Salin dari yang diketik", function()
        local txt = tostring(avatarBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if txt == "" then notify("Isi username atau UserId dulu") return end
        local uid = tonumber(txt)
        if not uid then
            local ok, res = pcall(function() return Players:GetUserIdFromNameAsync(txt) end)
            if not ok or not res then notify("Username tidak ditemukan") return end
            uid = res
        end
        copyAvatar(uid, txt)
    end)
    label("Catatan: bentuk badan R15 khusus (bundle) tidak ikut tersalin.")
end

--====================================
-- TEMPEL / BACKPACK V3
-- Tap username -> langsung menempel. Gaya bisa diganti kapan saja saat menempel.
-- Lepas: lompat, tombol ❌ di layar, atau tombol di menu.
--====================================
local Tempel = {Target = nil, StyleIdx = 1, T = 0, Saved = nil, AnimOn = true, Tracks = {}, AnimKey = nil, Lead = 0.1, Tight = 0.7, ForOthers = true, Pred = 1, Vel = nil, MP = nil, MT = 0, MV = nil}
local TempelStyles = {
    {Name = "🎒 Backpack (di punggung)", Fn = function(t) return CFrame.new(0, 0.2, 1.3) end},
    {Name = "🐴 Gendong naik punggung", Fn = function(t) return CFrame.new(0, 1.0, 0.9) * CFrame.Angles(math.rad(-12), 0, 0) end},
    {Name = "🦸 Superman di punggung", Fn = function(t) return CFrame.new(0, 1.1 + math.sin(t * 3) * 0.15, 1.5) * CFrame.Angles(math.rad(-90), 0, 0) end},
    {Name = "🛌 Dibawa sambil tiduran", Fn = function(t) return CFrame.new(0, 0.4, 1.6) * CFrame.Angles(math.rad(90), 0, 0) end},
    {Name = "🦇 Gantung terbalik", Fn = function(t) return CFrame.new(0, -0.3 + math.sin(t * 2) * 0.2, 1.3) * CFrame.Angles(0, 0, math.pi) end},
    {Name = "🐒 Duduk di kepala", Fn = function(t) return CFrame.new(0, 3.6, 0) end},
    {Name = "🦜 Nangkring di bahu", Fn = function(t) return CFrame.new(1.5, 2.4, 0.2) * CFrame.Angles(0, 0, math.rad(-8)) end},
    {Name = "🤗 Peluk dari depan", Fn = function(t) return CFrame.new(0, 0, -1.3) * CFrame.Angles(0, math.pi, 0) end},
    {Name = "🚁 Melayang di atas kepala", Fn = function(t) return CFrame.new(0, 6 + math.sin(t * 2) * 0.6, 0) * CFrame.Angles(0, t * 2, 0) end},
    {Name = "🌀 Mengorbit pemain", Fn = function(t) return CFrame.Angles(0, t * 1.8, 0) * CFrame.new(0, math.sin(t * 3) * 0.8, -5) * CFrame.Angles(0, math.pi, 0) end},
    {Name = "💃 Muter-muter di depan", Fn = function(t) return CFrame.new(0, 0, -3.2) * CFrame.Angles(0, t * 8, 0) end},
    {Name = "🤝 Jalan bareng di samping", Fn = function(t) return CFrame.new(2.4, 0, 0.2) end},
    {Name = "🎢 Goyang-goyang di punggung", Fn = function(t) return CFrame.new(math.sin(t * 4) * 0.6, 0.2, 1.3) * CFrame.Angles(0, 0, math.sin(t * 4) * 0.3) end},
    {Name = "🐸 Loncat-loncat di kepala", Fn = function(t) return CFrame.new(0, 3.6 + math.abs(math.sin(t * 5)) * 2, 0) end},
    {Name = "👑 Duduk di pundak", Fn = function(t) return CFrame.new(0, 2.3, 0.35) end},
    {Name = "🏄 Surfing di atas kepala", Fn = function(t) return CFrame.new(0, 3.9, 0) * CFrame.Angles(0, math.rad(90), math.sin(t * 2.5) * 0.18) end},
    {Name = "🧲 Nempel di dada (depan)", Fn = function(t) return CFrame.new(0, 0.1, -1.05) end},
    {Name = "🕊 Sayap terbang di belakang", Fn = function(t) return CFrame.new(math.sin(t * 2) * 2.6, 1.6 + math.sin(t * 4) * 0.4, 2.3) * CFrame.Angles(math.rad(-25), 0, math.sin(t * 2) * 0.4) end},
    {Name = "🚶 Ngekor di belakang", Fn = function(t) return CFrame.new(0, 0, 3.6) end},
    {Name = "🌪 Spiral naik-turun", Fn = function(t) return CFrame.Angles(0, t * 3, 0) * CFrame.new(0, 3 + math.sin(t * 1.5) * 3, -3.5) * CFrame.Angles(0, math.pi, 0) end},
    {Name = "🗼 Totem (berdiri di atas kepala)", Fn = function(t) return CFrame.new(0, 5.2, 0) end},
    {Name = "💞 Gandengan tangan", Fn = function(t) return CFrame.new(-1.9, 0, -0.1) end},
    {Name = "🌀 Gasing di punggung", Fn = function(t) return CFrame.new(0, 0.2, 1.1) * CFrame.Angles(0, t * 9, 0) end},
    {Name = "🎈 Balon (ngambang di belakang atas)", Fn = function(t) return CFrame.new(0.8, 3.2 + math.sin(t * 2.2) * 0.5, 2.6) * CFrame.Angles(0, 0, math.sin(t * 2) * 0.15) end},
}
local TempelNames = {}
for i, st in ipairs(TempelStyles) do TempelNames[i] = st.Name end


-- ANIMASI GERAK saat menempel (animasi bawaan Roblox, ikut terlihat pemain lain)
Tempel.Ids = {
    R15 = {idle = 507766388, walk = 507777826, run = 507767714, jump = 507765000,
        fall = 507767968, climb = 507765644, sit = 2506281703, swim = 507784897,
        cheer = 507770677, laugh = 507770818, dance1 = 507771019, dance2 = 507776043},
    R6 = {idle = 180435571, walk = 180426354, run = 180426354, jump = 125750702,
        fall = 180436148, climb = 180436334, sit = 178130996, swim = 180436148,
        cheer = 129423030, laugh = 129423131, dance1 = 182435998, dance2 = 182436842},
}
-- per gaya: {animasi diam, animasi saat target bergerak, kecepatan diam, kecepatan gerak}
Tempel.AnimMap = {
    [1] = {"climb", "climb", 0.25, 1},    -- backpack: berpegangan di punggung
    [2] = {"climb", "climb", 0.25, 1},    -- gendong
    [3] = {"fall", "fall", 0.6, 1.2},     -- superman
    [4] = {"laugh", "laugh", 0.7, 1},     -- tiduran santai
    [5] = {"fall", "fall", 0.8, 1.4},     -- gantung terbalik
    [6] = {"sit", "sit", 1, 1},           -- duduk di kepala
    [7] = {"sit", "sit", 1, 1},           -- nangkring di bahu
    [8] = {"cheer", "cheer", 0.8, 1},     -- peluk
    [9] = {"swim", "swim", 0.8, 1.2},     -- melayang
    [10] = {"run", "run", 1, 1},          -- mengorbit
    [11] = {"dance1", "dance1", 1, 1},    -- muter-muter
    [12] = {"idle", "walk", 1, 1},        -- jalan bareng
    [13] = {"dance2", "dance2", 1, 1.2},  -- goyang-goyang
    [14] = {"jump", "jump", 1, 1.3},      -- loncat-loncat
    [15] = {"sit", "sit", 1, 1},          -- duduk di pundak
    [16] = {"idle", "idle", 1, 1},        -- surfing
    [17] = {"climb", "climb", 0.25, 1},   -- nempel di dada
    [18] = {"fall", "fall", 0.8, 1.3},    -- sayap terbang
    [19] = {"idle", "walk", 1, 1},        -- ngekor
    [20] = {"swim", "swim", 1, 1.2},      -- spiral
    [21] = {"idle", "idle", 1, 1},        -- totem
    [22] = {"idle", "walk", 1, 1},        -- gandengan tangan
    [23] = {"dance1", "dance1", 1.2, 1.4}, -- gasing
    [24] = {"swim", "swim", 0.7, 1},      -- balon
}

Tempel.StopAnim = function()
    for _, tr in pairs(Tempel.Tracks) do
        pcall(function() tr:Stop(0.15) end)
    end
    Tempel.Tracks = {}
    Tempel.AnimKey = nil
end

Tempel.UpdateAnim = function(hum, tr)
    if not Tempel.AnimOn then return end
    local ids = Tempel.Ids[hum.RigType == Enum.HumanoidRigType.R6 and "R6" or "R15"]
    local map = Tempel.AnimMap[Tempel.StyleIdx] or Tempel.AnimMap[1]
    local v = tr.AssemblyLinearVelocity
    local speed = Vector3.new(v.X, 0, v.Z).Magnitude
    local moving = speed > 1.5
    local name = moving and map[2] or map[1]
    -- jalan bareng: jalan pelan / lari sesuai kecepatan target
    if Tempel.StyleIdx == 12 and moving then name = speed > 18 and "run" or "walk" end
    local rate = (moving and map[4] or map[3])
    if Tempel.StyleIdx == 12 and moving then rate = math.clamp(speed / 16, 0.5, 1.8) end

    local track = Tempel.Tracks[name]
    if not track then
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then animator = Instance.new("Animator") animator.Parent = hum end
        local a = Instance.new("Animation")
        a.AnimationId = "rbxassetid://" .. tostring(ids[name] or ids.idle)
        local ok, t = pcall(function() return animator:LoadAnimation(a) end)
        if not ok or not t then return end
        t.Priority = Enum.AnimationPriority.Action4
        t.Looped = true
        Tempel.Tracks[name] = t
        track = t
    end
    if Tempel.AnimKey ~= name then
        local old = Tempel.AnimKey and Tempel.Tracks[Tempel.AnimKey]
        if old then old:Stop(0.2) end
        track:Play(0.2)
        Tempel.AnimKey = name
    end
    if not track.IsPlaying then track:Play(0.1) end
    if track.IsPlaying then track:AdjustSpeed(rate) end
end

local tempelConn
local stopTempel

local detachBtn = Instance.new("TextButton")
detachBtn.Name = "DiiUiDetach"
detachBtn.Size = UDim2.fromOffset(140, 40)
detachBtn.Position = UDim2.new(0.5, -70, 1, -90)
detachBtn.BackgroundColor3 = Color3.fromRGB(190, 50, 80)
detachBtn.Text = "❌ Lepas Tempel"
detachBtn.TextColor3 = Color3.new(1, 1, 1)
detachBtn.Font = Enum.Font.GothamBold
detachBtn.TextSize = 13
detachBtn.AutoButtonColor = false
detachBtn.Visible = false
detachBtn.ZIndex = 6
detachBtn.Parent = Gui
Instance.new("UICorner", detachBtn).CornerRadius = UDim.new(0, 10)
makeDraggable(detachBtn, detachBtn, function() stopTempel("Dilepas") end)

function stopTempel(msg)
    local was = Tempel.Target ~= nil
    Tempel.Target = nil
    detachBtn.Visible = false
    local hum = myHumanoid()
    if hum then
        hum.PlatformStand = Tempel.Saved and Tempel.Saved.PS or false
        hum.AutoRotate = (not Tempel.Saved) or Tempel.Saved.AR
    end
    Tempel.Saved = nil
    Tempel.Parts = nil
    Tempel.Cur = nil
    Tempel.From = nil
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    Tempel.StopAnim()
    if msg and was then toast(msg) end
    if updateTempelUI then updateTempelUI() end
end

Tempel.Pop = function()
    Tempel.From = nil
    Tempel.Intro = 0
end

local function startTempel(player)
    local hum = myHumanoid()
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not (player and hum and root) then toast("Karakter belum tersedia") return end
    if Fly.Enabled and stopFly then stopFly(true) end
    if not Tempel.Saved then
        Tempel.Saved = {PS = hum.PlatformStand, AR = hum.AutoRotate}
    end
    Tempel.Target = player
    Tempel.T = 0
    -- mulai dari posisi sekarang, nanti meluncur halus ke gaya tempel (tidak snap)
    Tempel.Cur = root.CFrame
    detachBtn.Visible = true
    -- langsung terkunci di frame pertama (tanpa animasi masuk)
    Tempel.From = nil
    Tempel.Intro = 0
    Tempel.Last = os.clock()
    Tempel.Lean = 0
    Tempel.Vel = nil
    Tempel.MP, Tempel.MV, Tempel.MT = nil, nil, 0
    if not Tempel.Step then
        Tempel.Step = function()
            local tgt = Tempel.Target
            if not tgt then return end
            if tgt.Parent ~= Players then
                stopTempel("Target keluar dari server")
                return
            end
            local char = LP.Character
            local h = char and char:FindFirstChildOfClass("Humanoid")
            local r = char and char:FindFirstChild("HumanoidRootPart")
            local tr = tgt.Character and tgt.Character:FindFirstChild("HumanoidRootPart")
            if not (h and r and tr) then return end
            if h.PlatformStand ~= true then h.PlatformStand = true end
            h.AutoRotate = false

            local now = os.clock()
            -- matikan tabrakan badan (lokal) supaya tidak saling dorong => tidak ada celah/getar
            if now - (Tempel.ScanAt or 0) > 0.5 then
                Tempel.ScanAt = now
                local list = {}
                for _, holder in ipairs({char, tgt.Character}) do
                    for _, d in ipairs(holder:GetDescendants()) do
                        if d:IsA("BasePart") then list[#list + 1] = d end
                    end
                end
                Tempel.Parts = list
            end
            for _, bp in ipairs(Tempel.Parts or {}) do
                if bp.Parent and bp.CanCollide then bp.CanCollide = false end
            end
            local dt = math.clamp(now - (Tempel.Last or now), 0, 0.1)
            Tempel.Last = now
            Tempel.T = Tempel.T + (dt)
            local t = Tempel.T

            -- velocity pemain lain sering 0/telat, jadi kita ukur sendiri dari selisih posisi
            -- (dihaluskan) dan dipakai kalau velocity bawaan tidak bisa dipercaya
            local rawV = tr.AssemblyLinearVelocity
            local trPos = tr.Position
            local mdt = now - (Tempel.MT or 0)
            if mdt >= 0.008 then
                if Tempel.MP and mdt < 0.3 then
                    local inst = (trPos - Tempel.MP) / mdt
                    if inst.Magnitude > 150 then inst = Vector3.zero end -- target teleport: abaikan
                    Tempel.MV = (Tempel.MV or inst):Lerp(inst, 1 - math.exp(-mdt * 14))
                else
                    Tempel.MV = Vector3.zero
                end
                Tempel.MP, Tempel.MT = trPos, now
            end
            local useV = (rawV.Magnitude > 1 and rawV.Magnitude < 150) and rawV or (Tempel.MV or Vector3.zero)
            if useV.Magnitude < 0.3 then useV = Vector3.zero end
            Tempel.Vel = useV
            -- ANTI DELAY: menempel ke posisi target sedikit ke depan (posisi + kecepatan x lead)
            -- lead = 0,1 detik + ping kamu, supaya tetap pas walau ping tinggi
            local okp, ping = pcall(function() return LP:GetNetworkPing() end)
            local pg = okp and ping or 0
            local lead
            if Tempel.ForOthers then
                -- mode layar teman: kompensasi delay di kedua arah (target -> kamu -> target), terlihat nempel di layar orang lain
                lead = math.clamp(0.15 + pg * 4, 0.15, 0.7) * Tempel.Pred
            else
                lead = math.clamp(Tempel.Lead + pg, Tempel.Lead, 0.6) * Tempel.Pred
            end
            -- batas jarak prediksi (6 stud x Pred): saat target belok/berhenti, kamu tidak terlempar jauh dari badannya
            local disp = Tempel.Vel * lead
            local cap = 6 * Tempel.Pred
            if disp.Magnitude > cap then disp = disp.Unit * cap end
            local base = tr.CFrame + disp

            -- offset gaya (Tight = rapat, tanpa celah), langsung di titik gaya tanpa goyang tambahan
            local off = TempelStyles[Tempel.StyleIdx].Fn(t)
            off = CFrame.new(off.Position * Tempel.Tight) * off.Rotation
            Tempel.Cur = base * off -- terkunci langsung ke target: tidak ada delay
            r.CFrame = Tempel.Cur
            r.AssemblyLinearVelocity = Tempel.Vel
            r.AssemblyAngularVelocity = Vector3.zero
            Tempel.UpdateAnim(h, tr)
        end
    end
    -- RenderStepped = posisi target paling baru (anti delay); Heartbeat = jaga sinkron fisika
    if not tempelConn then
        -- 150 = sebelum kamera membaca posisi (kamera ikut mulus), 2000 = pas sebelum frame digambar
        RunService:BindToRenderStep("DiiUiTempelA", 150, Tempel.Step)
        RunService:BindToRenderStep("DiiUiTempelB", 2000, Tempel.Step)
        tempelConn = {Disconnect = function()
            pcall(function() RunService:UnbindFromRenderStep("DiiUiTempelA") end)
            pcall(function() RunService:UnbindFromRenderStep("DiiUiTempelB") end)
        end}
    end
    if not Tempel.Conn2 then Tempel.Conn2 = RunService.Heartbeat:Connect(Tempel.Step) end
    -- sebelum fisika dihitung: posisi sudah benar saat server/replikasi mengambil posisimu
    if not Tempel.Conn3 then
        Tempel.Conn3 = (RunService.PreSimulation or RunService.Stepped):Connect(Tempel.Step)
    end
    toast("Menempel ke " .. player.Name .. "  •  gaya bisa diganti di menu")
    if updateTempelUI then updateTempelUI() end
end

UIS.JumpRequest:Connect(function()
    if Tempel.Target then stopTempel("Dilepas (lompat)") end
end)


Inv.Tempel, Inv.toast, Inv.dn = Tempel, toast, dn

updateTempelUI = function()
    local ui = tempelUI
    if not (ui.status and ui.status.Parent) then return end
    if Tempel.Target then
        ui.status.Text = "✅ Menempel ke  " .. dn(Tempel.Target) .. "\nGaya: " .. TempelStyles[Tempel.StyleIdx].Name
        ui.detach.Visible = true
    else
        ui.status.Text = "Belum menempel\nTap username pemain di bawah"
        ui.detach.Visible = false
    end
    if ui.chips then ui.chips() end
    for p, card in pairs(ui.cards) do
        local on = (Tempel.Target == p)
        card.BackgroundColor3 = on and PURPLE or CARD
        if ui.subs[p] then ui.subs[p].Text = on and "✅ sedang menempel" or "tap untuk menempel" end
    end
end

local function tempelTab()
    clearContent()
    tempelUI = {cards = {}, subs = {}}
    label("🎯 TEMPEL")
    toggleButton("🎞  Animasi gerak (tidak kaku)", function() return Tempel.AnimOn end, function()
        Tempel.AnimOn = not Tempel.AnimOn
        if not Tempel.AnimOn then Tempel.StopAnim() end
    end)
    toggleButton("👥  Nempel di layar orang lain (anti delay untuk teman)", function() return Tempel.ForOthers end, function()
        Tempel.ForOthers = not Tempel.ForOthers
    end)
    local predLbl = label("")
    local function paintPred() predLbl.Text = ("🎚 Kekuatan prediksi: %d%%  (tap ➖ / ➕ lalu coba lari bareng teman)"):format(math.floor(Tempel.Pred * 100 + 0.5)) end
    paintPred()
    button("➖  Prediksi lebih kecil (kalau kamu kelewat / melempar)", function()
        Tempel.Pred = math.max(0, Tempel.Pred - 0.25) paintPred()
    end, {id = "Tempel prediksi kurang"})
    button("➕  Prediksi lebih besar (kalau kamu masih tertinggal)", function()
        Tempel.Pred = math.min(3, Tempel.Pred + 0.25) paintPred()
    end, {id = "Tempel prediksi tambah"})
    label("ON: terlihat nempel di layar target & pemain lain (di layarmu bisa terlihat agak maju saat lari). OFF: nempel rapat di layarmu sendiri.")

    -- kartu status
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, -5, 0, 56)
    f.BackgroundColor3 = DARK
    f.BorderSizePixel = 0
    f.Parent = Content
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 9)
    local fs = Instance.new("UIStroke")
    fs.Color = PINK
    fs.Thickness = 1
    fs.Parent = f
    local st = Instance.new("TextLabel")
    st.Size = UDim2.new(1, -104, 1, 0)
    st.Position = UDim2.fromOffset(10, 0)
    st.BackgroundTransparency = 1
    st.TextColor3 = WHITE
    st.Font = Enum.Font.GothamSemibold
    st.TextSize = 12
    st.TextWrapped = true
    st.TextXAlignment = Enum.TextXAlignment.Left
    st.Parent = f
    local dt = Instance.new("TextButton")
    dt.Size = UDim2.fromOffset(88, 34)
    dt.Position = UDim2.new(1, -96, 0.5, -17)
    dt.BackgroundColor3 = Color3.fromRGB(190, 50, 80)
    dt.Text = "❌ Lepas"
    dt.TextColor3 = WHITE
    dt.Font = Enum.Font.GothamBold
    dt.TextSize = 13
    dt.Parent = f
    Instance.new("UICorner", dt).CornerRadius = UDim.new(0, 8)
    dt.MouseButton1Click:Connect(function() stopTempel("Dilepas") end)
    tempelUI.status, tempelUI.detach = st, dt

    -- gaya (selalu terlihat, bisa diganti saat sedang menempel)
    label("GAYA  (tap = langsung berganti)")
    tempelUI.chips = chipGrid(TempelNames, function() return Tempel.StyleIdx end, function(i)
        Tempel.StyleIdx = i
        Tempel.T = 0
        Tempel.Pop()
        updateTempelUI()
    end, 48)
    button("🎲  Gaya Acak", function()
        Tempel.StyleIdx = math.random(1, #TempelStyles)
        Tempel.T = 0
        Tempel.Pop()
        updateTempelUI()
    end)

    -- pemain
    label("PEMAIN  (tap = langsung nempel)")
    local any = false
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            any = true
            local card = Instance.new("TextButton")
            card.Size = UDim2.new(1, -5, 0, 54)
            card.BackgroundColor3 = CARD
            card.Text = ""
            card.AutoButtonColor = true
            card.Parent = Content
            Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
            local img = Instance.new("ImageLabel")
            img.Size = UDim2.fromOffset(42, 42)
            img.Position = UDim2.fromOffset(8, 6)
            img.BackgroundColor3 = DARK
            img.BorderSizePixel = 0
            img.Parent = card
            Instance.new("UICorner", img).CornerRadius = UDim.new(1, 0)
            task.spawn(function()
                local ok, url = pcall(function()
                    return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
                end)
                if ok and url and img.Parent then img.Image = url end
            end)
            local nm = Instance.new("TextLabel")
            nm.Size = UDim2.new(1, -66, 0, 24)
            nm.Position = UDim2.fromOffset(58, 5)
            nm.BackgroundTransparency = 1
            nm.Text = player.DisplayName .. " (@" .. player.Name .. ")"
            nm.TextColor3 = WHITE
            nm.Font = Enum.Font.GothamBold
            nm.TextSize = 13
            nm.TextXAlignment = Enum.TextXAlignment.Left
            nm.TextTruncate = Enum.TextTruncate.AtEnd
            nm.Parent = card
            local sub = Instance.new("TextLabel")
            sub.Size = UDim2.new(1, -66, 0, 18)
            sub.Position = UDim2.fromOffset(58, 29)
            sub.BackgroundTransparency = 1
            sub.Text = "tap untuk menempel"
            sub.TextColor3 = GREY
            sub.Font = Enum.Font.Gotham
            sub.TextSize = 11
            sub.TextXAlignment = Enum.TextXAlignment.Left
            sub.Parent = card
            card.MouseButton1Click:Connect(function() startTempel(player) end)
            tempelUI.cards[player] = card
            tempelUI.subs[player] = sub
        end
    end
    if not any then label("Belum ada pemain lain di server.") end

    label("Lepas: tekan lompat / tombol ❌ di layar / tombol ❌ Lepas.")
    updateTempelUI()
end

--====================================
-- FLY & NOCLIP (1 menu) + aura animasi
-- Pose/animasi badan (Motor6D), posisi & putaran tubuh terlihat SEMUA pemain.
-- Aura, sayap energi & partikel dibuat lokal, jadi hanya terlihat di layarmu.
--====================================
local NoClip = {Enabled = false}
local noclipSaved = setmetatable({}, {__mode = "k"})
local noclipActive = false
local noclipConn = RunService.Stepped:Connect(function()
    local want = NoClip.Enabled or Tempel.Target ~= nil
    local char = LP.Character
    if want and char then
        noclipActive = true
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then
                if noclipSaved[d] == nil then noclipSaved[d] = d.CanCollide end
                d.CanCollide = false
            end
        end
    elseif noclipActive and not want then
        noclipActive = false
        for part, was in pairs(noclipSaved) do
            if part.Parent then part.CanCollide = was end
            noclipSaved[part] = nil
        end
    end
end)

local AURAS = {
    {Name = "💗 Pink DiiHub", C1 = Color3.fromRGB(255, 60, 140), C2 = Color3.fromRGB(255, 190, 230)},
    {Name = "🔥 Api Neon", C1 = Color3.fromRGB(255, 80, 10), C2 = Color3.fromRGB(255, 220, 70)},
    {Name = "⚡ Petir Biru", C1 = Color3.fromRGB(40, 140, 255), C2 = Color3.fromRGB(200, 245, 255)},
    {Name = "🌌 Galaxy", C1 = Color3.fromRGB(140, 60, 255), C2 = Color3.fromRGB(60, 210, 255)},
    {Name = "🌈 Pelangi", Rainbow = true, C1 = Color3.fromRGB(255, 255, 255), C2 = Color3.fromRGB(255, 255, 255)},
    {Name = "❄ Es Kristal", C1 = Color3.fromRGB(130, 215, 255), C2 = Color3.fromRGB(255, 255, 255)},
    {Name = "🍀 Hijau Toxic", C1 = Color3.fromRGB(40, 255, 110), C2 = Color3.fromRGB(200, 255, 120)},
    {Name = "🖤 Dark Flame", C1 = Color3.fromRGB(110, 0, 160), C2 = Color3.fromRGB(255, 0, 80)},
}
local AuraNames = {}
for i, a in ipairs(AURAS) do AuraNames[i] = a.Name end

local function auraColor(a, k, t)
    if a.Rainbow then return Color3.fromHSV((t * 0.35 + k) % 1, 0.75, 1) end
    return a.C1:Lerp(a.C2, k)
end
local function auraSeq(a)
    if a.Rainbow then
        local kp = {}
        for i = 0, 6 do
            table.insert(kp, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 7, 0.75, 1)))
        end
        return ColorSequence.new(kp)
    end
    return ColorSequence.new(a.C1, a.C2)
end

local function clearAura()
    if Fly.Folder then pcall(function() Fly.Folder:Destroy() end) end
    if Fly.Parts then
        for _, o in ipairs(Fly.Parts) do pcall(function() o:Destroy() end) end
    end
    Fly.Folder, Fly.Parts, Fly.Orbs, Fly.Feathers, Fly.Emitter, Fly.Light, Fly.Haze = nil, nil, nil, nil, nil, nil, nil
end

local function buildAura(root)
    clearAura()
    if not Fly.AuraOn then return end
    local a = AURAS[Fly.Aura]
    local K = NumberSequenceKeypoint.new
    local folder = Instance.new("Folder")
    folder.Name = "DiiUi_FlyAura"
    folder.Parent = workspace.CurrentCamera or workspace
    local parts = {}
    local function keep(o) table.insert(parts, o) return o end
    local function att(x, y, z)
        local at = keep(Instance.new("Attachment"))
        at.Position = Vector3.new(x, y, z)
        at.Parent = root
        return at
    end
    local function trail(a0, a1, life, width)
        local tr = keep(Instance.new("Trail"))
        tr.Attachment0, tr.Attachment1 = a0, a1
        tr.Lifetime = life
        tr.Color = auraSeq(a)
        tr.LightEmission = 1
        tr.Transparency = NumberSequence.new({K(0, 0.1), K(1, 1)})
        tr.WidthScale = NumberSequence.new({K(0, width), K(1, 0)})
        tr.FaceCamera = true
        tr.Parent = root
    end
    -- 3 pita cahaya di belakang
    trail(att(0, 1.4, 0.6), att(0, -1.4, 0.6), 0.75, 1)
    trail(att(1.7, 0.9, 0), att(1.7, -0.9, 0), 0.55, 1)
    trail(att(-1.7, 0.9, 0), att(-1.7, -0.9, 0), 0.55, 1)

    -- percikan cahaya
    local em = keep(Instance.new("ParticleEmitter"))
    em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
    em.Color = auraSeq(a)
    em.LightEmission = 1
    em.LightInfluence = 0
    em.Size = NumberSequence.new({K(0, 0.9), K(1, 0)})
    em.Transparency = NumberSequence.new({K(0, 0), K(1, 1)})
    em.Lifetime = NumberRange.new(0.6, 1.1)
    em.Rate = 40
    em.Speed = NumberRange.new(1, 4)
    em.SpreadAngle = Vector2.new(180, 180)
    em.Rotation = NumberRange.new(0, 360)
    em.RotSpeed = NumberRange.new(-90, 90)
    em.Parent = root

    -- kabut cahaya
    local haze = keep(Instance.new("ParticleEmitter"))
    haze.Texture = "rbxasset://textures/particles/smoke_main.dds"
    haze.Color = auraSeq(a)
    haze.LightEmission = 0.9
    haze.LightInfluence = 0
    haze.Size = NumberSequence.new({K(0, 2.5), K(1, 5)})
    haze.Transparency = NumberSequence.new({K(0, 0.8), K(0.5, 0.88), K(1, 1)})
    haze.Lifetime = NumberRange.new(0.8, 1.3)
    haze.Rate = 14
    haze.Speed = NumberRange.new(0.2, 1)
    haze.SpreadAngle = Vector2.new(180, 180)
    haze.Parent = root

    local light = keep(Instance.new("PointLight"))
    light.Range = 16
    light.Brightness = 2.2
    light.Color = a.C1
    light.Parent = root

    local function neon(size)
        local p = Instance.new("Part")
        p.Anchored = true
        p.CanCollide = false
        p.CanTouch = false
        p.CanQuery = false
        p.CastShadow = false
        p.Material = Enum.Material.Neon
        p.Size = size
        p.Parent = folder
        return p
    end

    -- bola cahaya mengorbit
    local orbs = {}
    for i = 1, 8 do
        local p = neon(Vector3.new(0.55, 0.55, 0.55))
        p.Shape = Enum.PartType.Ball
        p.Transparency = 0.1
        orbs[i] = p
    end

    -- sayap energi
    local feathers = {}
    if Fly.WingsOn then
        for side = -1, 1, 2 do
            for i = 1, 5 do
                local p = neon(Vector3.new(1, 1, 1))
                p.Transparency = 0.3
                local len = 2.0 + (i - 1) * 0.5
                local m = Instance.new("SpecialMesh")
                m.MeshType = Enum.MeshType.Sphere
                m.Scale = Vector3.new(len, 0.12, 0.7)
                m.Parent = p
                feathers[#feathers + 1] = {Part = p, Side = side, Idx = i, Len = len}
            end
        end
    end

    Fly.Folder, Fly.Parts, Fly.Orbs, Fly.Feathers, Fly.Emitter, Fly.Light = folder, parts, orbs, feathers, em, light
    Fly.Haze = haze
end

local function updateAura(root, frac)
    if not Fly.Folder then return end
    local a = AURAS[Fly.Aura]
    local t = Fly.T
    local base = root.CFrame
    local orbs = Fly.Orbs
    for i, orb in ipairs(orbs) do
        local ang = t * 3 + i * (math.pi * 2 / #orbs)
        orb.CFrame = base * CFrame.new(math.cos(ang) * 3.2, math.sin(t * 4 + i) * 0.6, math.sin(ang) * 3.2)
        orb.Color = auraColor(a, i / #orbs, t)
    end
    local flap = math.sin(t * (5 + frac * 6)) * math.rad(10 + frac * 14)
    for _, f in ipairs(Fly.Feathers) do
        local ang = math.rad(34 - (f.Idx - 1) * 16) + flap
        f.Part.CFrame = base * CFrame.new(f.Side * 0.8, 1.0, 0.6)
            * CFrame.Angles(0, f.Side * math.rad(-30), f.Side * ang)
            * CFrame.new(f.Side * f.Len / 2, 0, 0)
        f.Part.Color = auraColor(a, f.Idx / 5, t)
    end
    if Fly.Emitter then Fly.Emitter.Rate = 25 + 90 * frac end
    if Fly.Haze then Fly.Haze.Rate = 10 + 30 * frac end
    if Fly.Light then
        Fly.Light.Color = auraColor(a, (math.sin(t * 2) + 1) / 2, t)
        Fly.Light.Brightness = 2 + frac * 2
    end
end

local function shockwave(root)
    local a = AURAS[Fly.Aura]
    local p = Instance.new("Part")
    p.Shape = Enum.PartType.Cylinder
    p.Anchored = true
    p.CanCollide = false
    p.CanTouch = false
    p.CanQuery = false
    p.CastShadow = false
    p.Material = Enum.Material.Neon
    p.Color = auraColor(a, 0, 0)
    p.Transparency = 0.15
    p.Size = Vector3.new(0.25, 2, 2)
    p.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
    p.Parent = workspace.CurrentCamera or workspace
    TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = Vector3.new(0.25, 22, 22),
        Transparency = 1,
    }):Play()
    task.delay(0.8, function() p:Destroy() end)
end

--====================================
-- ANIMASI GERAKAN FLY
-- Memutar sendi Motor6D karaktermu (Waist, Neck, bahu, siku, pinggul, lutut).
-- Posisi anggota badan ikut direplikasi fisika, jadi pemain lain ikut melihatnya.
--====================================
local FAL = (function()
local D2R = math.rad
local function dv(x, y, z) return Vector3.new(D2R(x or 0), D2R(y or 0), D2R(z or 0)) end
local function mir(v) return Vector3.new(v.X, -v.Y, -v.Z) end
local POSE_KEYS = {"RS", "LS", "RE", "LE", "RH", "LH", "RK", "LK", "Neck", "Waist"}

-- arm/fore/leg/shin = sisi kanan, sisi kiri otomatis dicerminkan
local function mk(arm, fore, leg, shin, neck, waist)
    return {
        RS = arm, LS = mir(arm), RE = fore, LE = mir(fore),
        RH = leg, LH = mir(leg), RK = shin, LK = mir(shin),
        Neck = neck or Vector3.zero, Waist = waist or Vector3.zero,
    }
end
local function blendPose(a, b, w)
    if w <= 0.001 then return a end
    w = math.min(w, 1)
    local o = {}
    for _, k in ipairs(POSE_KEYS) do o[k] = a[k]:Lerp(b[k], w) end
    return o
end


local POSE_UP    = mk(dv(172, 0, 10), dv(0, 0, 0), dv(-6, 0, 2), dv(-5, 0, 0))
local POSE_DOWN  = mk(dv(-30, 0, 20), dv(12, 0, 0), dv(14, 0, 8), dv(-30, 0, 0))
local POSE_BACK  = mk(dv(20, 0, 45), dv(25, 0, 0), dv(14, 0, 6), dv(-18, 0, 0))
local POSE_TUCK  = mk(dv(70, 0, 14), dv(105, 0, 0), dv(100, 0, 4), dv(-115, 0, 0))
local POSE_SPREAD = mk(dv(0, 0, 88), dv(0, 0, 0), dv(0, 0, 14), dv(-6, 0, 0))

local function idlePose(style, t)
    local sw = math.sin(t * 1.7)
    if style == 1 then
        return mk(dv(8 + sw * 4, 0, 30), dv(22, 0, 0), dv(-4, 0, 6), dv(10 + sw * 3, 0, 0), nil, dv(sw * 2, 0, 0))
    elseif style == 2 then
        return mk(dv(0, 0, 55 + math.sin(t * 3) * 22), dv(0, 0, 0), dv(-5, 0, 4), dv(8, 0, 0))
    elseif style == 3 then
        return mk(dv(-15, 0, 10), dv(10, 0, 0), dv(0, 0, 3), dv(6, 0, 0))
    elseif style == 4 then
        return mk(dv(-25 + sw * 3, 0, 22), dv(15, 0, 0), dv(78, 0, 6), dv(-85, 0, 0), nil, dv(-6, 0, 0))
    end
    return mk(dv(0, 0, 80 + sw * 4), dv(0, 0, 0), dv(0, 0, 14), dv(-6, 0, 0))
end

local function flyPose(style, t, frac)
    local rate = 10 + frac * 6
    local fl = math.sin(t * rate)
    if style == 1 then
        local p = mk(dv(165, 0, 6), dv(0, 0, 0), dv(-6 + fl * 14, 0, 2), dv(-8 - 14 * math.max(0, fl), 0, 0), nil, dv(-8, 0, 0))
        p.LH = dv(-6 - fl * 14, 0, -2)
        p.LK = dv(-8 - 14 * math.max(0, -fl), 0, 0)
        return p
    elseif style == 2 then
        local flap = math.sin(t * (7 + frac * 5)) * 38
        return mk(dv(18, 0, 62 + flap), dv(0, 0, 0), dv(-14, 0, 0), dv(-20, 0, 0))
    elseif style == 3 then
        return mk(dv(-72, 0, 6), dv(0, 0, 0), dv(-4, 0, 0), dv(-4, 0, 0), nil, dv(-6, 0, 0))
    elseif style == 4 then
        return mk(dv(-35, 0, 28), dv(20, 0, 0), dv(72, 0, 8), dv(-82, 0, 0))
    end
    return mk(dv(0, 0, 86), dv(0, 0, 0), dv(0, 0, 14), dv(-6, 0, 0))
end


--====================================
-- 30 GAYA POSE TERBANG (data-driven)
-- tiap gaya: idle(t) = pose saat diam, fly(t, f) = pose saat bergerak (f = 0..1)
-- opsi: fixed (jangan campur pose naik/turun), pitch (kemiringan tetap), spin / flip / drill (putaran terus),
--       bank (pengali miring saat belok), roll(t, fm) (goyang samping)
--====================================
local Z3 = Vector3.zero
local sin, abs, max = math.sin, math.abs, math.max
local DEFS = {}
local function def(name, lean, idle, fly, opt)
    local d = opt or {}
    d.name, d.lean, d.idle, d.fly = name, lean, idle, fly
    DEFS[#DEFS + 1] = d
end
local function full(p)
    for _, k in ipairs(POSE_KEYS) do
        if typeof(p[k]) ~= "Vector3" then p[k] = Z3 end
    end
    return p
end
local function pz(t)
    local o = {}
    for _, k in ipairs(POSE_KEYS) do o[k] = t[k] or Z3 end
    return o
end

def("🦸 Superman", 1, function(t) return idlePose(1, t) end, function(t, f) return flyPose(1, t, f) end)
def("🕊 Burung", 0.9, function(t) return idlePose(2, t) end, function(t, f) return flyPose(2, t, f) end)
def("🚀 Jet / Ninja", 1.12, function(t) return idlePose(3, t) end, function(t, f) return flyPose(3, t, f) end)
def("🧘 Santai", 0.35, function(t) return idlePose(4, t) end, function(t, f) return flyPose(4, t, f) end)
def("🌀 Gasing", 0.55, function(t) return idlePose(5, t) end, function(t, f) return flyPose(5, t, f) end, {spin = 2.5, spinF = 5})

def("🦾 Armor Terbang", 1.1,
    function(t) local s = sin(t * 1.7) return mk(dv(14 + s * 3, 0, 26), dv(38, 0, 0), dv(-4, 0, 4), dv(8, 0, 0), nil, dv(-2, 0, 0)) end,
    function(t, f) return mk(dv(-30, 0, 10), dv(10, 0, 0), dv(-6, 0, 2), dv(-6, 0, 0), nil, dv(-6, 0, 0)) end)

def("🐉 Naga Meliuk", 0.9,
    function(t) local s = sin(t * 2) return mk(dv(5, 0, 15), dv(10, 0, 0), dv(0, 0, 3), dv(-10, 0, 0), nil, dv(0, s * 18, s * 12)) end,
    function(t, f)
        local s = sin(t * (4 + f * 2))
        local p = mk(dv(6, 0, 12), dv(12, 0, 0), dv(0, 0, 2), dv(-14, 0, 0), dv(0, -s * 20, 0), dv(0, s * 28, s * 14))
        p.RH = dv(s * 22, 0, 3)
        p.LH = dv(-s * 22, 0, -3)
        return p
    end,
    {fixed = true, roll = function(t, fm) return sin(t * 3) * 0.35 * max(fm, 0.25) end})

def("💪 Pahlawan Tegak", 0.5,
    function(t) local s = sin(t * 1.6) return mk(dv(-15, 0, 12), dv(95, 0, 0), dv(-5, 0, 8), dv(8, 0, 0), nil, dv(-2 + s * 1.5, 0, 0)) end,
    function(t, f) return mk(dv(-18, 0, 14), dv(100, 0, 0), dv(-6, 0, 8), dv(10, 0, 0), nil, dv(-5, 0, 0)) end,
    {fixed = true})

def("✈ Pesawat Rentang", 1,
    function(t) return mk(dv(0, 0, 84 + sin(t * 1.5) * 3), dv(0, 0, 0), dv(0, 0, 4), dv(-4, 0, 0)) end,
    function(t, f) return mk(dv(-8, 0, 88), dv(0, 0, 0), dv(-6, 0, 3), dv(-6, 0, 0), nil, dv(-4, 0, 0)) end,
    {fixed = true, bank = 1.8})

def("🦋 Kupu-kupu", 0.6,
    function(t) return mk(dv(10, 0, 70 + sin(t * 3) * 30), dv(0, 0, 0), dv(-6, 0, 4), dv(8, 0, 0), nil, dv(sin(t * 3) * 3, 0, 0)) end,
    function(t, f) local s = sin(t * (8 + f * 3)) return mk(dv(25, 0, 62 + s * 50), dv(0, 0, 0), dv(-12, 0, 3), dv(-25, 0, 0), nil, dv(s * 4, 0, 0)) end,
    {fixed = true})

def("😇 Malaikat", 0.25,
    function(t) local s = sin(t * 2.2) return mk(dv(5, 0, 50 + s * 20), dv(10 + s * 10, 0, 0), dv(-3, 0, 5), dv(6, 0, 0), dv(-8, 0, 0)) end,
    function(t, f) local s = sin(t * (4 + f * 1.5)) return mk(dv(10, 0, 58 + s * 32), dv(15 + s * 15, 0, 0), dv(-10, 0, 3), dv(-12, 0, 0), dv(-10, 0, 0)) end,
    {fixed = true})

def("🚁 Helikopter", 0.25,
    function(t) return mk(dv(0, 0, 88), dv(0, 0, 0), dv(0, 0, 8), dv(-4, 0, 0)) end,
    function(t, f) return mk(dv(0, 0, 88), dv(0, 0, 0), dv(0, 0, 10), dv(-6, 0, 0)) end,
    {fixed = true, spin = 10, spinF = 6})

local function lotus(t)
    local s = sin(t * 1.5)
    return mk(dv(25, 0, 25), dv(45, 0, 0), dv(82, 0, 36), dv(-115, 0, 0), nil, dv(-5 + s * 2, 0, 0))
end
def("🕉 Lotus Melayang", 0.1, lotus, function(t, f) return lotus(t) end, {fixed = true, spin = 0.9, spinF = 0})

def("🚀 Roket Tegak", 0.12,
    function(t) return mk(dv(0, 0, 8), dv(0, 0, 0), dv(0, 0, 2), dv(0, 0, 0), nil, dv(-3, 0, 0)) end,
    function(t, f) return mk(dv(-14, 0, 6), dv(0, 0, 0), dv(-2, 0, 2), dv(-2, 0, 0), nil, dv(-6, 0, 0)) end,
    {fixed = true})

local function crawl(t, rate)
    local s = sin(t * rate)
    local k = sin(t * rate * 2.2)
    local p = pz({})
    p.RS, p.LS = dv(60 + s * 100, 0, 6), dv(60 - s * 100, 0, -6)
    p.RE, p.LE = dv(20 + max(0, s) * 40, 0, 0), dv(20 + max(0, -s) * 40, 0, 0)
    p.RH, p.LH = dv(k * 22, 0, 2), dv(-k * 22, 0, -2)
    p.RK, p.LK = dv(-8 - max(0, -k) * 30, 0, 0), dv(-8 - max(0, k) * 30, 0, 0)
    p.Waist = dv(-6, 0, 0)
    return p
end
def("🏊 Renang di Udara", 1.1, function(t) return crawl(t, 3) end, function(t, f) return crawl(t, 6 + f * 4) end, {fixed = true})

local function groove(t, r)
    local s = sin(t * r)
    local p = pz({})
    p.RS, p.LS = dv(60 + s * 50, 0, 20), dv(60 - s * 50, 0, -20)
    p.RE, p.LE = dv(80, 0, 0), dv(80, 0, 0)
    p.Waist = dv(0, sin(t * r * 0.5) * 20, s * 6)
    p.RH, p.LH = dv(s * 25, 0, 4), dv(-s * 25, 0, -4)
    p.RK, p.LK = dv(-max(0, -s) * 40, 0, 0), dv(-max(0, s) * 40, 0, 0)
    return p
end
def("🕺 Joget Melayang", 0.3, function(t) return groove(t, 4) end, function(t, f) return groove(t, 6 + f * 3) end, {fixed = true})

def("🦅 Elang Meluncur", 1.15,
    function(t) return mk(dv(0, 0, 80 + sin(t * 2) * 14), dv(0, 0, 0), dv(-4, 0, 3), dv(-4, 0, 0)) end,
    function(t, f) return mk(dv(-14, 0, 82 + sin(t * (2 + f * 2)) * 8), dv(0, 0, 0), dv(-8, 0, 2), dv(-8, 0, 0), nil, dv(-5, 0, 0)) end,
    {fixed = true, bank = 1.6})

local function lie(t)
    local s = sin(t * 1.4)
    return mk(dv(150, 0, 40), dv(110, 0, 0), dv(-4, 0, 4), dv(6, 0, 0), dv(-10, 0, 0), dv(s * 2, 0, 0))
end
def("🛌 Rebahan Santai", 0, lie, function(t, f) return lie(t) end, {fixed = true, pitch = math.rad(78)})

local function diveP(t) return mk(dv(-20, 0, 8), dv(0, 0, 0), dv(-4, 0, 2), dv(-4, 0, 0)) end
def("🤿 Menukik", 0, diveP, function(t, f) return diveP(t) end, {fixed = true, pitch = -math.rad(100)})

def("🤸 Salto Gila", 0, function(t) return POSE_TUCK end, function(t, f) return POSE_TUCK end, {fixed = true, flip = 5})

local function drillP(t) return mk(dv(172, 0, 4), dv(0, 0, 0), dv(-4, 0, 2), dv(-4, 0, 0), nil, dv(-6, 0, 0)) end
def("🔩 Bor (Drill)", 1.1, drillP, function(t, f) return drillP(t) end, {fixed = true, drill = 9})

local function ballet(t)
    local s = sin(t * 1.5)
    local p = mk(dv(160, 0, 10), dv(5, 0, 0), dv(-70 + s * 4, 0, 2), dv(-10, 0, 0), nil, dv(-8, 0, 0))
    p.LS = dv(-35, 0, 55)
    p.LH = dv(4, 0, -2)
    p.LK = Z3
    return p
end
def("🩰 Balet Arabesque", 0.55, ballet, function(t, f) return ballet(t) end, {fixed = true, spin = 2.2, spinF = 1.5})

def("🧟 Zombie Terbang", 0.35,
    function(t) return mk(dv(88, 0, 2), dv(0, 0, 0), dv(-3, 0, 3), dv(4, 0, 0), dv(0, 0, sin(t * 2) * 6)) end,
    function(t, f)
        local s = sin(t * 6)
        local p = mk(dv(90, 0, 2), dv(0, 0, 0), dv(s * 12, 0, 3), dv(-6, 0, 0), dv(0, 0, sin(t * 2) * 6))
        p.LH = dv(-s * 12, 0, -3)
        return p
    end,
    {fixed = true})

local function airRun(t, r)
    local s = sin(t * r)
    local p = mk(dv(-88, 0, 4), dv(5, 0, 0), dv(0, 0, 2), dv(0, 0, 0), nil, dv(-8, 0, 0))
    p.RH, p.LH = dv(s * 55, 0, 2), dv(-s * 55, 0, -2)
    p.RK, p.LK = dv(-max(0, -s) * 95, 0, 0), dv(-max(0, s) * 95, 0, 0)
    return p
end
def("🥷 Ninja Lari di Udara", 1.15, function(t) return airRun(t, 5) end, function(t, f) return airRun(t, 9 + f * 5) end, {fixed = true})

local function mer(t, r)
    local s = sin(t * r)
    return mk(dv(30 + s * 20, 0, 40), dv(15, 0, 0), dv(-10 + sin(t * r + 0.5) * 12, 0, 1), dv(-25 - abs(s) * 30, 0, 0))
end
def("🧜 Putri Duyung", 0.8, function(t) return mer(t, 2) end, function(t, f) return mer(t, 3 + f * 2) end,
    {fixed = true, roll = function(t, fm) return sin(t * 2.5) * 0.25 end})

def("🪁 Layang-layang", 0.4,
    function(t) local s = sin(t * 2) return mk(dv(170, 0, 32 + s * 6), dv(0, 0, 0), dv(-6 + s * 8, 0, 6), dv(-10, 0, 0)) end,
    function(t, f) local s = sin(t * 2.5) return mk(dv(172, 0, 32 + s * 8), dv(0, 0, 0), dv(-8 + s * 10, 0, 6), dv(-12, 0, 0)) end,
    {fixed = true, roll = function(t, fm) return sin(t * 2) * 0.2 end})

local function starP(t)
    local s = sin(t * 2.5)
    return mk(dv(10, 0, 55 + s * 10), dv(0, 0, 0), dv(0, 0, 28 + s * 6), dv(0, 0, 0))
end
def("⭐ Pose Bintang", 0.15, starP, function(t, f) return starP(t) end, {fixed = true, spin = 1.4, spinF = 0})

def("🧍 Dewa Melayang", 0.2,
    function(t) local s = sin(t * 1.5) return mk(dv(-30, 0, 5), dv(40, 0, 0), dv(-2, 0, 2), dv(0, 0, 0), dv(-5, 0, 0), dv(-3 + s * 1.5, 0, 0)) end,
    function(t, f) return mk(dv(-32, 0, 5), dv(42, 0, 0), dv(-4, 0, 2), dv(-2, 0, 0), dv(-6, 0, 0), dv(-6, 0, 0)) end,
    {fixed = true})

local function meteorP(t) return mk(dv(172, 0, 3), dv(0, 0, 0), dv(-6, 0, 2), dv(-6, 0, 0), nil, dv(-6, 0, 0)) end
def("☄ Meteor", 1.2, meteorP, function(t, f) return meteorP(t) end,
    {fixed = true, roll = function(t, fm) return sin(t * 30) * 0.04 * fm end})

local function kick(t, r)
    local s = sin(t * r)
    local p = mk(dv(55, 0, 25), dv(105, 0, 0), dv(0, 0, 5), dv(-10, 0, 0), nil, dv(-4, 0, 0))
    p.LS, p.LE = dv(35, 0, -30), dv(95, 0, 0)
    p.RH, p.LH = dv(40 + s * 55, 0, 5), dv(40 - s * 55, 0, -5)
    p.RK, p.LK = dv(-max(0, -s) * 40, 0, 0), dv(-max(0, s) * 40, 0, 0)
    return p
end
def("🥋 Tendangan Kungfu", 0.7, function(t) return kick(t, 3) end, function(t, f) return kick(t, 5 + f * 2) end, {fixed = true})

local FLY_STYLES, LEAN_SCALE = {}, {}
for i, d in ipairs(DEFS) do FLY_STYLES[i] = d.name LEAN_SCALE[i] = d.lean end

local FA = {Joint = {}, Orig = {}, Cur = {}, Active = false, Animate = nil, Clock = 0}

local function setScriptOn(sc, on)
    local ok = pcall(function() sc.Enabled = on end)
    if not ok then pcall(function() sc.Disabled = not on end) end
end

local function faKillTracks(hum)
    local animator = hum and hum:FindFirstChildOfClass("Animator")
    if not animator then return end
    for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
        pcall(function() tr:Stop(0.1) end)
    end
end

local function faStart(char, hum)
    if FA.Active then return end
    FA.Joint, FA.Orig, FA.Cur = {}, {}, {}
    local map
    if hum.RigType == Enum.HumanoidRigType.R15 then
        map = {
            Waist = {"UpperTorso", "Waist"}, Neck = {"Head", "Neck"},
            RS = {"RightUpperArm", "RightShoulder"}, LS = {"LeftUpperArm", "LeftShoulder"},
            RE = {"RightLowerArm", "RightElbow"}, LE = {"LeftLowerArm", "LeftElbow"},
            RH = {"RightUpperLeg", "RightHip"}, LH = {"LeftUpperLeg", "LeftHip"},
            RK = {"RightLowerLeg", "RightKnee"}, LK = {"LeftLowerLeg", "LeftKnee"},
        }
    else
        map = {
            Neck = {"Torso", "Neck"},
            RS = {"Torso", "Right Shoulder"}, LS = {"Torso", "Left Shoulder"},
            RH = {"Torso", "Right Hip"}, LH = {"Torso", "Left Hip"},
        }
    end
    local found, total = 0, 0
    for k, pr in pairs(map) do
        total = total + 1
        local part = char:FindFirstChild(pr[1], true)
        local m = part and part:FindFirstChild(pr[2])
        if not (m and m:IsA("Motor6D")) then
            -- cadangan: cari Motor6D bernama sama di mana pun di karakter
            m = nil
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("Motor6D") and d.Name == pr[2] then m = d break end
            end
        end
        if m then
            FA.Joint[k], FA.Orig[k] = m, m.C0
            found = found + 1
        end
    end
    pcall(function()
        toast("Pose badan: " .. (hum.RigType == Enum.HumanoidRigType.R15 and "R15" or "R6")
            .. " • sendi ketemu " .. found .. "/" .. total
            .. (hum.RigType == Enum.HumanoidRigType.R6 and " (R6: siku/lutut/pinggang tidak ada, gerak lebih sedikit)" or ""))
    end)
    if found == 0 then warn("[DiiUi HUB] animasi badan: tidak ada Motor6D yang cocok, rig karakter ini custom?") end
    for _, k in ipairs(POSE_KEYS) do FA.Cur[k] = Vector3.zero end
    -- tulis ulang pose tiap frame render supaya tidak ditimpa skrip game / Animator
    if FA.Render then FA.Render:Disconnect() end
    FA.Render = RunService.RenderStepped:Connect(function()
        for k, m in pairs(FA.Joint) do
            local o, v = FA.Orig[k], FA.Cur[k]
            if m.Parent and o and v then
                m.C0 = CFrame.new(o.Position) * CFrame.Angles(v.X, v.Y, v.Z) * (o - o.Position)
            end
        end
    end)
    -- matikan skrip Animate bawaan supaya tidak menimpa pose
    local an = char:FindFirstChild("Animate")
    if an and (an:IsA("LocalScript") or an:IsA("Script")) then
        FA.Animate = an
        setScriptOn(an, false)
    end
    faKillTracks(hum)
    FA.Active = true
end

local function faStop()
    if FA.Render then FA.Render:Disconnect() FA.Render = nil end
    if not FA.Active then return end
    for k, m in pairs(FA.Joint) do
        if m.Parent and FA.Orig[k] then m.C0 = FA.Orig[k] end
    end
    if FA.Animate and FA.Animate.Parent then setScriptOn(FA.Animate, true) end
    FA.Joint, FA.Orig, FA.Cur, FA.Animate = {}, {}, {}, nil
    FA.Active = false
end

local function faApply(pose, dt)
    local a = math.clamp(dt * 10, 0, 1)
    for _, k in ipairs(POSE_KEYS) do
        FA.Cur[k] = FA.Cur[k]:Lerp(pose[k], a)
        local m, o = FA.Joint[k], FA.Orig[k]
        if m and m.Parent and o then
            local v = FA.Cur[k]
            m.C0 = CFrame.new(o.Position) * CFrame.Angles(v.X, v.Y, v.Z) * (o - o.Position)
        end
    end
end

-- gabungan pose: diam -> maju -> mundur -> naik/turun -> strafe -> takeoff -> trik
local function computePose(t, frac, mv, vy, trick, trickW, takeoffW)
    local d = DEFS[Fly.Style] or DEFS[1]
    local f = math.min(frac, 1)
    local okI, idle = pcall(d.idle, t)
    local okF, fl = pcall(d.fly, t, f)
    if not okI or typeof(idle) ~= "table" then idle = idlePose(1, t) end
    if not okF or typeof(fl) ~= "table" then fl = flyPose(1, t, f) end
    idle, fl = full(idle), full(fl)
    local pose
    if d.fixed then
        pose = blendPose(idle, fl, f)
    else
        pose = blendPose(idle, fl, math.clamp(-mv.Z, 0, 1) * f)
        pose = blendPose(pose, POSE_BACK, math.clamp(mv.Z, 0, 1) * f)
        pose = blendPose(pose, POSE_UP, math.max(vy, 0) * 0.85)
        pose = blendPose(pose, POSE_DOWN, math.max(-vy, 0) * 0.85)
        local bank = mv.X * f * D2R(28)
        if math.abs(bank) > 0.001 then
            local o = {}
            for _, k in ipairs(POSE_KEYS) do o[k] = pose[k] end
            o.RS = o.RS + Vector3.new(0, 0, -bank)
            o.LS = o.LS + Vector3.new(0, 0, -bank)
            pose = o
        end
        if takeoffW > 0 then pose = blendPose(pose, POSE_UP, takeoffW) end
    end
    if trick and trickW > 0 then
        pose = blendPose(pose, (trick.Kind == 2) and POSE_TUCK or POSE_SPREAD, trickW * ((trick.Kind == 1) and 0 or 1))
    end
    return pose
end


--====================================
-- ANIMASI ROBLOX (AnimationTrack asli lewat Animator)
-- Track dimainkan di karaktermu sendiri, jadi SEMUA pemain ikut melihatnya.
-- Tiap animasi punya beberapa ID cadangan: yang pertama berhasil dimuat dipakai.
-- Kalau semuanya gagal, tidak ada error, cukup muncul notifikasi.
--====================================
local AN = {cur = nil, token = 0, wantList = nil, tracks = {}, bad = {}, active = false, warned = false}
local DANCE1, DANCE2, DANCE3 = {507771019}, {507776043}, {507777268}
local CHEER, LAUGH, WAVE, POINT = {507770677}, {507770818}, {507770239}, {507770453}
local SWIM, CLIMB, SIT, JUMP = {507784897}, {507765644}, {2506281703}, {507765000}
AN.P = {
    {name = "🌫 Levitasi", idle = {616006778, 10921132962}, move = {616005863, 10921136539, 616006778}, lean = 0.9},
    {name = "🧑‍🚀 Astronot", idle = {891621366}, move = {891617961, 891621366}, lean = 0.9},
    {name = "🥷 Ninja", idle = {656117400}, move = {656118852, 656115606}, lean = 1},
    {name = "🧙 Penyihir", idle = {707742142}, move = {707829716, 707742142}, lean = 0.8},
    {name = "🤖 Robot", idle = {616088211}, move = {616087089, 616088211}, lean = 0.8},
    {name = "🦸 Superhero", idle = {10921288909}, move = {10921293373, 10921288909}, lean = 1},
    {name = "🎈 Kartun", idle = {742637544}, move = {742637151, 742637544}, lean = 0.8},
    {name = "🧟 Zombie", idle = {616158929}, move = {616157476, 616158929}, lean = 0.6},
    {name = "🐺 Manusia Serigala", idle = {1083195517}, move = {1083189019, 1083195517}, lean = 0.8},
    {name = "🧛 Vampir", idle = {1083445855}, move = {1083443587, 1083445855}, lean = 0.8},
    {name = "🫧 Bubbly", idle = {910004836}, move = {910001910, 910004836}, lean = 0.7},
    {name = "🛡 Ksatria", idle = {657595757}, move = {657600338, 657595757}, lean = 0.8},
    {name = "🏴‍☠️ Bajak Laut", idle = {750781874}, move = {750780242, 750781874}, lean = 0.8},
    {name = "🧸 Mainan", idle = {782841498}, move = {782846423, 782841498}, lean = 0.7},
    {name = "😎 Stylish", idle = {616136790}, move = {616134815, 616136790}, lean = 0.8},
    {name = "💃 Joget 1", idle = DANCE1, move = DANCE1, lean = 0.25},
    {name = "🕺 Joget 2", idle = DANCE2, move = DANCE2, lean = 0.25},
    {name = "🪩 Joget 3", idle = DANCE3, move = DANCE3, lean = 0.25},
    {name = "🙌 Sorak", idle = CHEER, move = CHEER, lean = 0.3},
    {name = "😂 Tertawa", idle = LAUGH, move = LAUGH, lean = 0.3},
    {name = "👋 Salam", idle = WAVE, move = WAVE, lean = 0.3},
    {name = "👉 Tunjuk", idle = POINT, move = POINT, lean = 0.3},
    {name = "🏃 Lari di Udara", idle = {507766388}, move = {507767714}, lean = 1},
    {name = "🏊 Renang di Udara", idle = SWIM, move = SWIM, lean = 1.1},
    {name = "🧗 Manjat Udara", idle = CLIMB, move = CLIMB, lean = 0.4},
    {name = "🪑 Duduk Melayang", idle = SIT, move = SIT, lean = 0.2},
    {name = "🦘 Lompat Terus", idle = JUMP, move = JUMP, lean = 0.4},
}
AN.names = {}
for i, p in ipairs(AN.P) do AN.names[i] = p.name end

local function anLoad(animator, ids)
    for _, id in ipairs(ids) do
        if not AN.bad[id] then
            local tr = AN.tracks[id]
            if not tr then
                local a = Instance.new("Animation")
                a.AnimationId = "rbxassetid://" .. tostring(id)
                local ok, t = pcall(function() return animator:LoadAnimation(a) end)
                if ok and t then
                    local t0 = os.clock()
                    while t.Length == 0 and os.clock() - t0 < 1.5 do task.wait(0.05) end
                    if t.Length > 0 then
                        AN.tracks[id] = t
                        tr = t
                    else
                        AN.bad[id] = true
                        pcall(function() t:Destroy() end)
                    end
                else
                    AN.bad[id] = true
                end
            end
            if tr then return tr end
        end
    end
    return nil
end

function AN.set(i)
    Fly.Preset = i
    AN.wantList = nil
    AN.warned = false
end

function AN.begin(hum)
    AN.active = true
    AN.wantList = nil
    AN.warned = false
    AN.token = AN.token + 1
end

function AN.stop()
    AN.active = false
    AN.token = AN.token + 1
    AN.wantList = nil
    for _, tr in pairs(AN.tracks) do pcall(function() tr:Stop(0.2) end) end
    AN.cur = nil
    AN.tracks = {}
end

function AN.update(hum, moving)
    local p = AN.P[Fly.Preset]
    if not (AN.active and p and hum) then return end
    local want = (moving and p.move) or p.idle or p.move
    if want ~= AN.wantList then
        AN.wantList = want
        AN.token = AN.token + 1
        local my = AN.token
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = hum
        end
        task.spawn(function()
            local tr = anLoad(animator, want)
            if my ~= AN.token or not AN.active then return end
            if not tr then
                if not AN.warned then
                    AN.warned = true
                    pcall(Inv.toast, "Animasi \"" .. tostring(p.name) .. "\" gagal dimuat, coba yang lain")
                end
                return
            end
            if AN.cur and AN.cur ~= tr then pcall(function() AN.cur:Stop(0.25) end) end
            AN.cur = tr
            pcall(function()
                tr.Priority = Enum.AnimationPriority.Action4
                tr.Looped = true
                tr:Play(0.25)
            end)
        end)
    elseif AN.cur then
        pcall(function() if not AN.cur.IsPlaying then AN.cur:Play(0.1) end end)
    end
end

local function startAny(char, hum)
    if Fly.Mode == "anim" and hum.RigType == Enum.HumanoidRigType.R15 then
        faStop()
        AN.begin(hum)
    else
        AN.stop()
        faStart(char, hum)
    end
end
local function stopAny()
    faStop()
    AN.stop()
end

return {
    STYLES = FLY_STYLES, LEAN = LEAN_SCALE, KEYS = POSE_KEYS, FA = FA, DEFS = DEFS, AN = AN,
    start = startAny, stop = stopAny, apply = faApply, kill = faKillTracks,
    compute = computePose, blend = blendPose,
}
end)()
local FA = FAL.FA

local function startTrick()
    if not Fly.Enabled or Fly.Trick then return end
    Fly.TrickN = Fly.TrickN + (1)
    Fly.Trick = {Kind = ((Fly.TrickN - 1) % 3) + 1, T0 = os.clock(), Dur = 0.8}
end

-- kontrol di layar (HP): naik / turun / trik / stop
local FlyPad = Instance.new("Frame")
FlyPad.Name = "FlyPad"
FlyPad.Size = UDim2.fromOffset(150, 164)
FlyPad.Position = UDim2.new(1, -165, 1, -236)
FlyPad.BackgroundTransparency = 1
FlyPad.Visible = false
FlyPad.Parent = Gui
local FlyPadHandle = Instance.new("TextButton")
FlyPadHandle.Size = UDim2.new(1, 0, 0, 24)
FlyPadHandle.BackgroundColor3 = PINK
FlyPadHandle.BackgroundTransparency = 0.2
FlyPadHandle.Text = "✈ Fly  (geser)"
FlyPadHandle.TextColor3 = WHITE
FlyPadHandle.Font = Enum.Font.GothamBold
FlyPadHandle.TextSize = 11
FlyPadHandle.AutoButtonColor = false
FlyPadHandle.Parent = FlyPad
Instance.new("UICorner", FlyPadHandle).CornerRadius = UDim.new(0, 7)
makeDraggable(FlyPadHandle, FlyPad)

local function flyHold(txt, x, dir)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(64, 44)
    b.Position = UDim2.fromOffset(x, 30)
    b.BackgroundColor3 = Color3.fromRGB(40, 30, 65)
    b.BackgroundTransparency = 0.2
    b.Text = txt
    b.TextColor3 = WHITE
    b.Font = Enum.Font.GothamBold
    b.TextSize = 20
    b.AutoButtonColor = false
    b.Parent = FlyPad
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            Fly.Up = dir
            b.BackgroundColor3 = PINK
        end
    end)
    b.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if Fly.Up == dir then Fly.Up = 0 end
            b.BackgroundColor3 = Color3.fromRGB(40, 30, 65)
        end
    end)
end
flyHold("🔼", 8, 1)
flyHold("🔽", 78, -1)

local flyTrickBtn = Instance.new("TextButton")
flyTrickBtn.Size = UDim2.fromOffset(134, 32)
flyTrickBtn.Position = UDim2.fromOffset(8, 80)
flyTrickBtn.BackgroundColor3 = PURPLE
flyTrickBtn.BackgroundTransparency = 0.15
flyTrickBtn.Text = "🌀 Trik Akrobat"
flyTrickBtn.TextColor3 = WHITE
flyTrickBtn.Font = Enum.Font.GothamBold
flyTrickBtn.TextSize = 12
flyTrickBtn.Parent = FlyPad
Instance.new("UICorner", flyTrickBtn).CornerRadius = UDim.new(0, 9)
flyTrickBtn.MouseButton1Click:Connect(startTrick)

local flyStopBtn = Instance.new("TextButton")
flyStopBtn.Size = UDim2.fromOffset(134, 38)
flyStopBtn.Position = UDim2.fromOffset(8, 118)
flyStopBtn.BackgroundColor3 = Color3.fromRGB(190, 50, 80)
flyStopBtn.BackgroundTransparency = 0.15
flyStopBtn.Text = "❌ Stop Fly"
flyStopBtn.TextColor3 = WHITE
flyStopBtn.Font = Enum.Font.GothamBold
flyStopBtn.TextSize = 13
flyStopBtn.Parent = FlyPad
Instance.new("UICorner", flyStopBtn).CornerRadius = UDim.new(0, 9)
flyStopBtn.MouseButton1Click:Connect(function() if stopFly then stopFly() end end)

local flyConn
local controlsTried = false
local function getMoveLocal()
    if not controlsTried then
        controlsTried = true
        pcall(function()
            local pm = LP:FindFirstChild("PlayerScripts") and LP.PlayerScripts:FindFirstChild("PlayerModule")
            if pm then Fly.Controls = require(pm):GetControls() end
        end)
    end
    if Fly.Controls then
        local ok, v = pcall(function() return Fly.Controls:GetMoveVector() end)
        if ok and typeof(v) == "Vector3" then return v end
    end
    local hum, cam = myHumanoid(), workspace.CurrentCamera
    if hum and cam then
        local v = cam.CFrame:VectorToObjectSpace(hum.MoveDirection)
        local flat = Vector3.new(v.X, 0, v.Z)
        if flat.Magnitude > 0.01 then return flat.Unit * math.min(hum.MoveDirection.Magnitude, 1) end
    end
    return Vector3.zero
end

local function destroyFlyBody()
    if Fly.LV then pcall(function() Fly.LV:Destroy() end) end
    if Fly.Att then pcall(function() Fly.Att:Destroy() end) end
    Fly.LV, Fly.Att = nil, nil
end

function stopFly(silent)
    local was = Fly.Enabled
    Fly.Enabled = false
    FlyPad.Visible = false
    clearAura()
    destroyFlyBody()
    FAL.stop()
    Fly.Up = 0
    Fly.Hold = nil
    Fly.Trick = nil
    if flyConn then flyConn:Disconnect() flyConn = nil end
    local hum = myHumanoid()
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if hum then
        hum.PlatformStand = false
        hum.AutoRotate = true
    end
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = CFrame.lookAt(root.Position, root.Position + Fly.Flat)
    end
    if was and not silent then toast("Fly mati") end
    if Fly.OnChange then pcall(Fly.OnChange) end
end

-- nyalakan / matikan animasi saat sedang terbang
local function setFlyAnim(on)
    Fly.AnimOn = on
    if not Fly.Enabled then return end
    local char = LP.Character
    local hum = myHumanoid()
    if on then
        if char and hum then FAL.start(char, hum) end
    else
        FAL.stop()
    end
end

local function startFly()
    if Fly.Enabled then return end
    local hum = myHumanoid()
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not (hum and root) then toast("Karakter belum tersedia") return end
    if Tempel.Target then stopTempel() end
    Fly.Enabled = true
    Fly.Vel = Vector3.new(0, 28, 0)
    Fly.T = 0
    Fly.Up = 0
    Fly.Spin, Fly.Flip, Fly.Drill = 0, 0, 0
    Fly.Hold = nil
    Fly.Trick = nil
    local cam = workspace.CurrentCamera
    local look = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
    local flat = Vector3.new(look.X, 0, look.Z)
    Fly.Flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)
    buildAura(root)
    shockwave(root)

    -- penahan posisi: kecepatan dikunci lewat constraint, jadi tidak turun sendiri oleh gravitasi
    destroyFlyBody()
    local att = Instance.new("Attachment")
    att.Name = "DiiUi_FlyAtt"
    att.Parent = root
    local lv = Instance.new("LinearVelocity")
    lv.Name = "DiiUi_FlyLV"
    lv.Attachment0 = att
    lv.RelativeTo = Enum.ActuatorRelativeTo.World
    lv.MaxForce = math.huge
    lv.VectorVelocity = Fly.Vel
    lv.Parent = root
    Fly.Att, Fly.LV = att, lv

    root.AssemblyLinearVelocity = Fly.Vel
    if Fly.AnimOn and LP.Character then FAL.start(LP.Character, hum) end
    FlyPad.Visible = true

    flyConn = RunService.Heartbeat:Connect(function(dt)
        if not Fly.Enabled then return end
        local char = LP.Character
        local h = char and char:FindFirstChildOfClass("Humanoid")
        local r = char and char:FindFirstChild("HumanoidRootPart")
        local c = workspace.CurrentCamera
        if not (h and r and c) then return end
        if h.PlatformStand ~= true then h.PlatformStand = true end
        h.AutoRotate = false
        Fly.T = Fly.T + (dt)

        local mv = getMoveLocal()
        local up = Fly.Up
        if not UIS:GetFocusedTextBox() then
            if UIS:IsKeyDown(Enum.KeyCode.Space) then up = up + (1) end
            if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.C) then up = up - (1) end
        end
        up = math.clamp(up, -1, 1)
        local boost = UIS:IsKeyDown(Enum.KeyCode.LeftShift) and 1.8 or 1

        local dir = c.CFrame.RightVector * mv.X + c.CFrame.LookVector * (-mv.Z) + Vector3.new(0, up, 0)
        local moving = dir.Magnitude > 0.05
        local target = Vector3.zero
        if moving then
            target = dir.Unit * Fly.Speed * boost * math.min(dir.Magnitude, 1)
        end
        Fly.Vel = Fly.Vel:Lerp(target, math.clamp(dt * 8, 0, 1))

        -- berhenti = diam total di titik itu (tidak melorot, tidak naik-turun)
        local vel = Fly.Vel
        if moving then
            Fly.Hold = nil
        elseif Fly.Vel.Magnitude < 2 then
            if not Fly.Hold then Fly.Hold = r.Position end
            vel = (Fly.Hold - r.Position) * 12
            if vel.Magnitude > 25 then vel = vel.Unit * 25 end
            Fly.Vel = Vector3.zero
        end
        if Fly.LV then Fly.LV.VectorVelocity = vel end
        r.AssemblyLinearVelocity = vel
        r.AssemblyAngularVelocity = Vector3.zero

        local look2 = c.CFrame.LookVector
        local fl = Vector3.new(look2.X, 0, look2.Z)
        if fl.Magnitude > 0.05 then Fly.Flat = fl.Unit end
        local frac = math.clamp(Fly.Vel.Magnitude / math.max(Fly.Speed, 1), 0, 1.5)
        local fm = math.min(frac, 1)

        local animMode = (Fly.Mode == "anim") and FAL.AN.active
        local def
        if animMode then
            def = {lean = (FAL.AN.P[Fly.Preset] or {}).lean or 1}
        else
            def = FAL.DEFS[Fly.Style] or FAL.DEFS[1]
        end
        local ls = def.lean or 1
        local lean = (-math.rad(75) * fm * math.clamp(-mv.Z, 0, 1)
            + math.rad(25) * fm * math.clamp(mv.Z, 0, 1)) * ls
        if def.pitch then lean = def.pitch end
        local roll = -mv.X * math.rad(25) * fm * (def.bank or 1)
        if def.roll then
            local okr, rv = pcall(def.roll, Fly.T, fm)
            if okr and type(rv) == "number" then roll = roll + rv end
        end

        -- trik akrobat (putaran badan terlihat semua orang)
        local pre, post = CFrame.identity, CFrame.identity
        local trick, trickW = Fly.Trick, 0
        if trick then
            local p = (os.clock() - trick.T0) / trick.Dur
            if p >= 1 then
                Fly.Trick, trick = nil, nil
            else
                local e = p * p * (3 - 2 * p)
                local a = e * math.pi * 2
                trickW = math.sin(p * math.pi)
                if trick.Kind == 1 then post = CFrame.Angles(0, a, 0)       -- barrel roll
                elseif trick.Kind == 2 then pre = CFrame.Angles(-a, 0, 0)  -- salto
                else pre = CFrame.Angles(0, a * 2, 0) end                  -- putar 2x
            end
        end

        if def.spin then Fly.Spin = Fly.Spin + (dt * (def.spin + fm * (def.spinF or 0))) end
        if def.flip then
            Fly.Flip = Fly.Flip + (dt * def.flip)
            pre = pre * CFrame.Angles(-Fly.Flip, 0, 0)
        end
        if def.drill then
            Fly.Drill = Fly.Drill + (dt * def.drill)
            post = post * CFrame.Angles(0, Fly.Drill, 0)
        end
        local cf = CFrame.lookAt(r.Position, r.Position + Fly.Flat)
        if def.spin then cf = cf * CFrame.Angles(0, Fly.Spin, 0) end
        r.CFrame = cf * pre * CFrame.Angles(lean, 0, roll) * post

        -- animasi anggota badan (pose Motor6D, atau animasi Roblox asli)
        if Fly.AnimOn and animMode then
            local oka, erra = pcall(FAL.AN.update, h, moving)
            if not oka then warn("[DiiUi HUB] animasi fly: " .. tostring(erra)) end
        elseif Fly.AnimOn and FA.Active then
            FA.Clock = FA.Clock + (dt)
            if FA.Clock > 0.5 then
                FA.Clock = 0
                FAL.kill(h)
            end
            local vy = math.clamp(Fly.Vel.Y / math.max(Fly.Speed, 1), -1, 1)
            local takeoffW = math.clamp(1 - Fly.T / 0.9, 0, 1)
            local okp, pose = pcall(FAL.compute, Fly.T, frac, mv, vy, trick, trickW, takeoffW)
            if not okp and not Fly.__warnedPose then
                Fly.__warnedPose = true
                warn("[DiiUi HUB] pose badan error: " .. tostring(pose))
                pcall(toast, "Pose badan error, cek console (F9)")
            end
            if okp and pose then
                -- kepala tetap menghadap depan saat badan miring
                local neckFix = Vector3.new(-lean * 0.65, 0, 0)
                local fixed = {}
                for _, k in ipairs(FAL.KEYS) do fixed[k] = pose[k] end
                fixed.Neck = fixed.Neck + neckFix
                FAL.apply(fixed, dt)
            end
        end

        updateAura(r, fm)
    end)
    toast("Fly aktif  •  WASD/joystick, Space naik, Ctrl turun")
    if Fly.OnChange then pcall(Fly.OnChange) end
end

LP.CharacterAdded:Connect(function()
    if Fly.Enabled then stopFly(true) end
end)

-- Hotkey F / G / N sudah dihapus supaya tidak kepencet tidak sengaja.
-- Fly, Trik Fly, dan NoClip dinyalakan lewat menu (atau pasang tombol sendiri lewat chip ⌨ / menu Keybind).

Gui.Destroying:Connect(function()
    pcall(stopTempel)
    pcall(stopFly, true)
    if tempelConn then tempelConn:Disconnect() end
    if Tempel.Conn2 then Tempel.Conn2:Disconnect() end
    if flyConn then flyConn:Disconnect() end
    noclipConn:Disconnect()
    NoClip.Enabled = false
    for part, was in pairs(noclipSaved) do
        if part.Parent then part.CanCollide = was end
    end
end)

local function flySection()
    label("🕊 FLY & NOCLIP")
    local flyBtn, paintFly = toggleButton("✈  FLY", function() return Fly.Enabled end, function()
        if Fly.Enabled then stopFly() else startFly() end
    end)
    local ncBtn, paintNc = toggleButton("👻  NOCLIP (tembus tembok)", function() return NoClip.Enabled end, function()
        NoClip.Enabled = not NoClip.Enabled
        toast("NoClip " .. (NoClip.Enabled and "ON" or "OFF"))
    end)
    Fly.OnChange = function() if flyBtn.Parent then paintFly() end end
    NoClip.OnChange = function() if ncBtn.Parent then paintNc() end end
    slider("Kecepatan Terbang", 10, 300, Fly.Speed, 1, function(v) Fly.Speed = v end)

    label("🎬 ANIMASI GERAKAN  (terlihat semua pemain)")
    toggleButton("🎬  Animasi Badan", function() return Fly.AnimOn end, function()
        setFlyAnim(not Fly.AnimOn)
    end)
    local refPose, refAnim
    local function refreshChips()
        if refPose then refPose() end
        if refAnim then refAnim() end
    end
    local function applyMode(mode)
        local hum = myHumanoid()
        if mode == "anim" and hum and hum.RigType ~= Enum.HumanoidRigType.R15 then
            toast("Animasi Roblox butuh karakter R15, pakai pose badan saja")
            return false
        end
        local changed = (Fly.Mode ~= mode)
        Fly.Mode = mode
        Fly.Spin, Fly.Flip, Fly.Drill = 0, 0, 0
        if changed and Fly.Enabled and Fly.AnimOn and LP.Character and hum then
            FAL.stop()
            FAL.start(LP.Character, hum)
        end
        return true
    end
    label("🎭 POSE BADAN  (" .. #FAL.STYLES .. " gaya)")
    refPose = chipGrid(FAL.STYLES, function() return Fly.Mode == "pose" and Fly.Style or 0 end, function(i)
        Fly.Style = i
        applyMode("pose")
        refreshChips()
    end, 40)
    label("🌐 ANIMASI ROBLOX  (" .. #FAL.AN.names .. " animasi, terlihat semua pemain)")
    refAnim = chipGrid(FAL.AN.names, function() return Fly.Mode == "anim" and Fly.Preset or 0 end, function(i)
        if applyMode("anim") then
            FAL.AN.set(i)
            if Fly.Enabled and Fly.AnimOn then
                local hum = myHumanoid()
                if hum and not FAL.AN.active then FAL.start(LP.Character, hum) end
            end
        end
        refreshChips()
    end, 40)
    button("🌀  Trik Akrobat (barrel roll / salto / putar)  [G]", function() startTrick() end)

    label("AURA  (hanya terlihat di layarmu)")
    toggleButton("✨  Aura", function() return Fly.AuraOn end, function()
        Fly.AuraOn = not Fly.AuraOn
        local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if Fly.Enabled and r then buildAura(r) end
    end)
    toggleButton("🪽  Sayap Energi", function() return Fly.WingsOn end, function()
        Fly.WingsOn = not Fly.WingsOn
        local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if Fly.Enabled and r then buildAura(r) end
    end)
    chipGrid(AuraNames, function() return Fly.Aura end, function(i)
        Fly.Aura = i
        local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if Fly.Enabled and r then buildAura(r) end
    end, 44)
    label("PC: WASD gerak, Space naik, Ctrl turun, Shift ngebut.\nHP: joystick + tombol 🔼 🔽 🌀 di layar.\nFly / Trik / NoClip dinyalakan lewat tombol di menu ini.\nBerhenti = karakter diam di tempat (tidak turun sendiri).")
end

-- daftar pemain otomatis ter-refresh saat ada yang masuk / keluar
local function refreshPlayerTabs()
    task.delay(0.3, function()
        if not Gui.Parent then return end
        if Inv.isActive(tempelTab) then
            tempelTab()
        elseif ActiveTab == avatarTab and (not avatarBox or avatarBox.Text == "") then
            avatarTab()
        end
    end)
end
Players.PlayerAdded:Connect(refreshPlayerTabs)
Players.PlayerRemoving:Connect(refreshPlayerTabs)

--====================================
-- DiiUi HUB: ANTI LAG / ANTI CRASH (client-side)
-- Melindungi KLIENT kamu dari lag/crash akibat server atau pemain lain:
--   Safe Mode, Auto Guard (FPS watchdog), Anti Flood objek,
--   Batas suara, Anti Fling. Semua hanya berlaku di layarmu.
--====================================
local Stats = game:GetService("Stats")

local AntiLag = {
    SafeMode = false,
    AutoGuard = false,
    Flood = false,
    SoundCap = false,
    AntiFling = false,
    FpsLimit = 20,
    FloodLimit = 400,
    MaxSounds = 12,
    FPS = 60,
    Alive = true,
}

local alSaved = setmetatable({}, {__mode = "k"})   -- [efek] = Enabled asli
local alSounds = setmetatable({}, {__mode = "k"})  -- sound yang dilacak
local alQuality, alShadows
local alFloodCount, alFloodUntil, alFloodToast = 0, 0, false
local alLowTicks = 0

local EFFECT_CLASSES = {
    ParticleEmitter = true, Trail = true, Beam = true,
    Smoke = true, Fire = true, Sparkles = true,
    BloomEffect = true, BlurEffect = true, SunRaysEffect = true,
    DepthOfFieldEffect = true,
}

-- objek milik HUB / karaktermu sendiri tidak boleh disentuh
local function isOwnObject(inst)
    local char = LP.Character
    if char and inst:IsDescendantOf(char) then return true end
    local cur = inst
    for _ = 1, 8 do
        if not cur then return false end
        if string.sub(cur.Name, 1, 5) == "DiiUi" then return true end
        cur = cur.Parent
    end
    return false
end

local function isCharacterObject(inst)
    local m = inst:FindFirstAncestorWhichIsA("Model")
    while m do
        if m:FindFirstChildOfClass("Humanoid") then return true end
        m = m:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local function calmEffect(inst)
    if not EFFECT_CLASSES[inst.ClassName] then return end
    if isOwnObject(inst) then return end
    pcall(function()
        if alSaved[inst] == nil then alSaved[inst] = inst.Enabled end
        inst.Enabled = false
    end)
end

local function setSafeMode(on)
    if on == AntiLag.SafeMode then return end
    AntiLag.SafeMode = on
    if on then
        pcall(function()
            local r = settings().Rendering
            alQuality = r.QualityLevel
            r.QualityLevel = Enum.QualityLevel.Level01
        end)
        alShadows = Lighting.GlobalShadows
        Lighting.GlobalShadows = false
        task.spawn(function() -- dipindai bertahap supaya tidak freeze
            local n = 0
            for _, root in ipairs({workspace, Lighting}) do
                for _, d in ipairs(root:GetDescendants()) do
                    if not AntiLag.SafeMode then return end
                    calmEffect(d)
                    n = n + (1)
                    if n % 400 == 0 then task.wait() end
                end
            end
        end)
    else
        for inst, was in pairs(alSaved) do
            if inst.Parent then pcall(function() inst.Enabled = was end) end
            alSaved[inst] = nil
        end
        pcall(function()
            if alQuality then settings().Rendering.QualityLevel = alQuality end
        end)
        if alShadows ~= nil then Lighting.GlobalShadows = alShadows end
    end
    if AntiLag.OnChange then pcall(AntiLag.OnChange) end
end

local function seedSounds()
    task.spawn(function()
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("Sound") then alSounds[d] = true end
            n = n + (1)
            if n % 400 == 0 then task.wait() end
        end
    end)
end

-- pantau objek baru: matikan efek (Safe Mode) & tahan banjir objek (Anti Flood)
local alAddedConn = workspace.DescendantAdded:Connect(function(d)
    if AntiLag.SafeMode then calmEffect(d) end
    if d:IsA("Sound") then alSounds[d] = true end
    if not AntiLag.Flood then return end

    -- yang dihitung hanya objek "spam": part tidak anchored, efek, suara
    local spammy = EFFECT_CLASSES[d.ClassName] or d:IsA("Sound")
        or (d:IsA("BasePart") and not d.Anchored)
    if not spammy then return end

    alFloodCount = alFloodCount + (1)
    if alFloodCount > AntiLag.FloodLimit then
        alFloodUntil = os.clock() + 4
    end
    if os.clock() < alFloodUntil then
        task.defer(function()
            if d.Parent and not isOwnObject(d) and not isCharacterObject(d) then
                pcall(function() d:Destroy() end)
            end
        end)
        if not alFloodToast then
            alFloodToast = true
            toast("🌊 Banjir objek terdeteksi — dibersihkan")
        end
    end
end)

-- FPS counter
local alFrames, alAccum = 0, 0
local alHeartbeat = RunService.Heartbeat:Connect(function(dt)
    alFrames = alFrames + (1)
    alAccum = alAccum + (dt)
    if alAccum >= 0.5 then
        AntiLag.FPS = math.floor(alFrames / alAccum + 0.5)
        alFrames, alAccum = 0, 0
    end
end)

-- loop 1 detik: reset hitungan banjir, batas suara, Auto Guard
task.spawn(function()
    while AntiLag.Alive and Gui.Parent do
        task.wait(1)
        alFloodCount = 0
        if os.clock() >= alFloodUntil then alFloodToast = false end

        if AntiLag.SoundCap then
            local playing = {}
            for s in pairs(alSounds) do
                if s.Parent and s.IsPlaying and not isOwnObject(s) then
                    table.insert(playing, s)
                end
            end
            for i = AntiLag.MaxSounds + 1, #playing do
                pcall(function() playing[i]:Stop() end)
            end
        end

        if AntiLag.AutoGuard and not AntiLag.SafeMode then
            if AntiLag.FPS < AntiLag.FpsLimit then
                alLowTicks = alLowTicks + (1)
                if alLowTicks >= 3 then
                    alLowTicks = 0
                    AntiLag.SoundCap = true
                    if AntiLag.Piano then AntiLag.Piano.Set(true) end
                    setSafeMode(true)
                    toast("🛡 FPS rendah — Safe Mode otomatis aktif")
                end
            else
                alLowTicks = 0
            end
        end
    end
end)

-- Anti Fling: pemain lain tidak bisa menabrak + redam velocity ekstrem
local alFlingConn = RunService.Stepped:Connect(function()
    if not AntiLag.AntiFling then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            for _, part in ipairs(p.Character:GetChildren()) do
                if part:IsA("BasePart") and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and root) then return end
    if Fly.Enabled or Tempel.Target or hum.SeatPart then return end
    local v = root.AssemblyLinearVelocity
    local horiz = Vector3.new(v.X, 0, v.Z).Magnitude
    local limit = math.max(150, hum.WalkSpeed * 2)
    if horiz > limit or math.abs(v.Y) > 350 then
        root.AssemblyLinearVelocity = Vector3.zero
    end
    if root.AssemblyAngularVelocity.Magnitude > 30 then
        root.AssemblyAngularVelocity = Vector3.zero
    end
end)

Gui.Destroying:Connect(function()
    AntiLag.Alive = false
    AntiLag.AntiFling = false
    AntiLag.Flood = false
    pcall(setSafeMode, false)
    if AntiLag.Piano then pcall(AntiLag.Piano.Set, false) end
    alAddedConn:Disconnect()
    alHeartbeat:Disconnect()
    alFlingConn:Disconnect()
end)

-- ANTI PIANO LAG: pemain rusuh spam piano => ratusan Sound/efek baru per detik => layar patah-patah.
-- Perlindungan di KLIENT: (1) batasi jumlah Sound baru per detik, (2) hanya N suara terdekat yang boleh
-- bunyi, (3) matikan efek suara berat (reverb/echo). Dibungkus do-block agar tidak menambah variabel lokal.
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local SoundService = game:GetService("SoundService")
    local PS = {
        On = false, Rusuh = false, RateLimit = 30, MaxPlaying = 8, KillFX = true,
        Blocked = 0, Count = 0, Window = 0, BlockUntil = 0,
        FxSaved = setmetatable({}, {__mode = "k"}),
    }
    AntiLag.Piano = PS
    local conns = {}

    local function killFx(d)
        if d:IsA("SoundEffect") and not isOwnObject(d) then
            pcall(function()
                if PS.FxSaved[d] == nil then PS.FxSaved[d] = d.Enabled end
                d.Enabled = false
            end)
        end
    end

    local function onAdded(d)
        if not PS.On then return end
        if d:IsA("Sound") then
            if isOwnObject(d) then return end
            alSounds[d] = true
            local now = os.clock()
            if now - PS.Window >= 1 then PS.Window, PS.Count = now, 0 end
            PS.Count = PS.Count + (1)
            if PS.Count > PS.RateLimit then PS.BlockUntil = now + 2 end
            if now < PS.BlockUntil then
                PS.Blocked = PS.Blocked + (1)
                task.defer(function()
                    pcall(function() d.Volume = 0 d:Stop() d:Destroy() end)
                end)
            end
        elseif PS.KillFX then
            killFx(d)
        end
    end

    function PS.Set(on)
        if on == PS.On then return end
        PS.On = on
        if on then
            PS.Blocked, PS.Count, PS.BlockUntil = 0, 0, 0
            seedSounds()
            conns = {
                workspace.DescendantAdded:Connect(onAdded),
                SoundService.DescendantAdded:Connect(onAdded),
            }
            if PS.KillFX then
                task.spawn(function() -- efek yang sudah ada, dipindai bertahap
                    local n = 0
                    for _, root in ipairs({workspace, SoundService}) do
                        for _, d in ipairs(root:GetDescendants()) do
                            if not PS.On then return end
                            killFx(d)
                            n = n + (1)
                            if n % 400 == 0 then task.wait() end
                        end
                    end
                end)
            end
        else
            for _, c in ipairs(conns) do c:Disconnect() end
            conns = {}
            for fx, was in pairs(PS.FxSaved) do
                if fx.Parent then pcall(function() fx.Enabled = was end) end
                PS.FxSaved[fx] = nil
            end
        end
        if PS.OnChange then pcall(PS.OnChange) end
    end

    -- MODE ANTI-RUSUH: satu tombol untuk semua perlindungan
    function PS.SetRusuh(on)
        PS.Rusuh = on
        PS.Set(on)
        AntiLag.Flood = on
        AntiLag.SoundCap = on
        AntiLag.AutoGuard = on
        if on then
            AntiLag.MaxSounds = math.min(AntiLag.MaxSounds, PS.MaxPlaying)
            seedSounds()
        end
        setSafeMode(on)
        if PS.OnChange then pcall(PS.OnChange) end
        if AntiLag.OnChange then pcall(AntiLag.OnChange) end
    end

    -- batas suara aktif: hanya N suara TERDEKAT dari kamera yang boleh bunyi
    task.spawn(function()
        while AntiLag.Alive and Gui.Parent do
            task.wait(0.2)
            if PS.On then
                local cam = workspace.CurrentCamera
                local camPos = cam and cam.CFrame.Position
                local list = {}
                for snd in pairs(alSounds) do
                    if not snd.Parent then
                        alSounds[snd] = nil
                    elseif snd.IsPlaying and not isOwnObject(snd) then
                        local par, pos = snd.Parent, nil
                        if par:IsA("BasePart") then pos = par.Position
                        elseif par:IsA("Attachment") then pos = par.WorldPosition end
                        list[#list + 1] = {snd, (pos and camPos) and (pos - camPos).Magnitude or 60}
                    end
                end
                if #list > PS.MaxPlaying then
                    table.sort(list, function(a, b) return a[2] < b[2] end)
                    for i = PS.MaxPlaying + 1, #list do
                        pcall(function() list[i][1]:Stop() end)
                        PS.Blocked = PS.Blocked + (1)
                    end
                end
            end
        end
    end)
end)()

local function antiLagTab()
    clearContent()
    label("🛡 ANTI LAG / CRASH")

    local statLabel = label("Memuat statistik...")
    statLabel.Font = Enum.Font.Gotham
    statLabel.TextSize = 12
    task.spawn(function()
        while statLabel.Parent and AntiLag.Alive do
            local ping, mem = "?", "?"
            pcall(function()
                ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
            end)
            pcall(function() mem = math.floor(Stats:GetTotalMemoryUsageMb()) end)
            local f = AntiLag.FPS
            local icon = f >= 45 and "🟢" or (f >= 25 and "🟡" or "🔴")
            statLabel.Text = string.format("%s FPS: %d   |   Ping: %s ms   |   RAM: %s MB",
                icon, f, tostring(ping), tostring(mem))
                .. (AntiLag.Piano.On and ("   |   🎹 diblokir: " .. AntiLag.Piano.Blocked) or "")
            task.wait(0.5)
        end
    end)

    label("🎹 ANTI PIANO / ANTI RUSUH")
    local PS = AntiLag.Piano
    local _, paintPiano = toggleButton("🎹  Piano Shield (blok spam suara piano)",
        function() return PS.On end,
        function() PS.Set(not PS.On) end)
    local _, paintRusuh = toggleButton("🚨  MODE ANTI-RUSUH (aktifkan semua)",
        function() return PS.Rusuh end,
        function() PS.SetRusuh(not PS.Rusuh) end)
    PS.OnChange = function()
        if statLabel.Parent then paintPiano() paintRusuh() end
    end
    slider("Batas suara baru per detik", 5, 100, PS.RateLimit, 1, function(v) PS.RateLimit = v end)
    slider("Maks suara bunyi (terdekat dulu)", 2, 30, PS.MaxPlaying, 1, function(v) PS.MaxPlaying = v end)
    toggleButton("🎚  Matikan efek suara berat (reverb/echo)",
        function() return PS.KillFX end,
        function() PS.KillFX = not PS.KillFX end)
    label("🛡 PERLINDUNGAN UMUM")
    local _, paintSafe = toggleButton("🛡  Safe Mode (FPS Boost)",
        function() return AntiLag.SafeMode end,
        function() setSafeMode(not AntiLag.SafeMode) end)
    local _, paintAuto = toggleButton("🤖  Auto Guard (FPS drop → Safe Mode)",
        function() return AntiLag.AutoGuard end,
        function()
            AntiLag.AutoGuard = not AntiLag.AutoGuard
            alLowTicks = 0
        end)
    AntiLag.OnChange = function()
        if statLabel.Parent then paintSafe() paintAuto() end
    end
    slider("Batas FPS Auto Guard", 5, 240, AntiLag.FpsLimit, 1, function(v)
        AntiLag.FpsLimit = v
    end)

    label("⚡ UNLOCK FPS (buka batas FPS game)")
    local fpsCap = 240
    slider("FPS Cap", 30, 240, fpsCap, 10, function(v) fpsCap = v end)
    button("⚡  Terapkan FPS Cap", function()
        if setfpscap then
            setfpscap(fpsCap)
            toast("FPS cap: " .. fpsCap)
        else
            toast("Executor tidak mendukung setfpscap")
        end
    end)
    button("♾  Tanpa batas (uncapped)", function()
        if setfpscap then
            setfpscap(0)
            toast("FPS tanpa batas")
        else
            toast("Executor tidak mendukung setfpscap")
        end
    end)

    toggleButton("🌊  Anti Flood (spam part / efek)",
        function() return AntiLag.Flood end,
        function() AntiLag.Flood = not AntiLag.Flood end)
    slider("Batas objek baru per detik", 100, 2000, AntiLag.FloodLimit, 50, function(v)
        AntiLag.FloodLimit = v
    end)

    toggleButton("🔇  Batasi Suara (anti sound spam)",
        function() return AntiLag.SoundCap end,
        function()
            AntiLag.SoundCap = not AntiLag.SoundCap
            if AntiLag.SoundCap then seedSounds() end
        end)
    slider("Maks suara aktif", 4, 40, AntiLag.MaxSounds, 1, function(v)
        AntiLag.MaxSounds = v
    end)

    toggleButton("🚫  Anti Fling (tabrakan & velocity)",
        function() return AntiLag.AntiFling end,
        function() AntiLag.AntiFling = not AntiLag.AntiFling end)

    label("Catatan: semua fitur ini bekerja di KLIENT (layarmu) saja.\n"
        .. "Server tidak bisa diperbaiki dari sini — kalau server benar-benar "
        .. "mati/lag berat, kamu tetap bisa terkena. Fitur ini mengurangi "
        .. "efeknya ke FPS & stabilitas game-mu.\n"
        .. "Anti Flood hanya menghapus part tidak-anchored, efek & suara yang "
        .. "muncul massal; matikan jika ada objek game yang ikut hilang.")
end

--====================================
-- DiiUi HUB: GROBAK  (gaya "Auto Hover Cart")
--  * Auto Hover Cart : cari grobak terdekat -> TP -> duduk -> melayang + bisa dikendalikan
--  * Hover Cart      : melayang + kendali (kalau sudah duduk di grobak)
--  * Mendukung grobak model Seat/VehicleSeat DAN grobak dengan tombol "Duduk" (ProximityPrompt)
-- Hanya memengaruhi dirimu & grobak yang kamu naiki.
-- Dibungkus do-block agar tidak menambah jumlah variabel lokal utama
-- (batas Luau = 200 per fungsi).
--====================================
local cartTab
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local Cart = {
        Auto = false, Hover = false, Face = false, Speed = 40, Height = 0, Ground = true,
        AutoRespawn = false, Keyword = shared.DiiCartKeyword or "", Target = nil,
        Vel = Vector3.zero, BaseY = nil, Alive = true, Busy = false,
    }
    local DEFAULT_WORDS = {
        "grobak", "gerobak", "cart", "wagon", "troli", "trolley", "pedati", "gledek",
        "dorong", "minecart", "mine cart", "handcart", "pushcart", "wheelbarrow", "barrow",
    }
    -- objek duduk yang BUKAN grobak (dibuang kecuali kamu isi kata kunci sendiri)
    local NEG_WORDS = {
        "ayunan", "swing", "bench", "bangku", "kursi", "chair", "sofa", "gantung", "cable",
        "gondola", "hammock", "hamok", "bianglala", "ferris", "perahu", "boat", "toilet",
    }

    -- INDEKS: daftar semua Seat/ProximityPrompt disimpan & diperbarui otomatis,
    -- jadi mencari grobak instan (tidak memindai seluruh map tiap kali).
    local Index = {}
    local Looks = setmetatable({}, {__mode = "k"})
    local function indexAdd(d)
        if d:IsA("ProximityPrompt") or d:IsA("Seat") or d:IsA("VehicleSeat") then Index[d] = true end
    end
    local idxAdd = workspace.DescendantAdded:Connect(indexAdd)
    local idxRem
    local remember
    local Seen = {} -- posisi terakhir grobak yang pernah ter-load (untuk dicari lagi dari jauh)
    task.spawn(function()
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            indexAdd(d)
            n = n + 1
            if n % 4000 == 0 then task.wait() end
        end
    end)

    local function wordMatch(name)
        local n = string.lower(name)
        if Cart.Keyword ~= "" then
            return string.find(n, string.lower(Cart.Keyword), 1, true) ~= nil
        end
        for _, w in ipairs(DEFAULT_WORDS) do
            if string.find(n, w, 1, true) then return true end
        end
        return false
    end

    -- cocok kalau nama objek SENDIRI atau nama leluhurnya mengandung kata kunci
    local function matchOf(inst)
        if wordMatch(inst.Name) then return inst.Name end
        local cur = inst.Parent
        local depth = 0
        while cur and cur ~= workspace and depth < 6 do
            if wordMatch(cur.Name) then return cur.Name end
            cur = cur.Parent
            depth = depth + 1
        end
        return nil
    end

    local function chainText(inst)
        local t, cur, depth = {string.lower(inst.Name)}, inst.Parent, 0
        while cur and cur ~= workspace and depth < 6 do
            t[#t + 1] = string.lower(cur.Name)
            cur = cur.Parent
            depth = depth + 1
        end
        return table.concat(t, " ")
    end

    local function negHit(txt)
        if Cart.Keyword ~= "" then return false end
        for _, w in ipairs(NEG_WORDS) do
            if string.find(txt, w, 1, true) then return true end
        end
        return false
    end

    -- deteksi lewat bentuk: model kecil (<=60 part) yang punya roda
    local function looksLikeCart(inst)
        local mdl = inst:FindFirstAncestorOfClass("Model")
        if not mdl then return false end
        if Looks[mdl] ~= nil then return Looks[mdl] end
        local parts, wheel = 0, false
        for _, d in ipairs(mdl:GetDescendants()) do
            if d:IsA("BasePart") then
                parts = parts + 1
                if parts > 60 then Looks[mdl] = false return false end
                local n = string.lower(d.Name)
                if string.find(n, "wheel", 1, true) or string.find(n, "roda", 1, true) then wheel = true end
            end
        end
        Looks[mdl] = wheel
        return wheel
    end

    local function isSitPrompt(p)
        local t = string.lower(tostring(p.ActionText) .. " " .. tostring(p.ObjectText))
        return string.find(t, "duduk", 1, true) ~= nil or string.find(t, "sit", 1, true) ~= nil
    end

    local function instPos(c)
        local i = c.inst
        if i:IsA("ProximityPrompt") then
            local p = i.Parent
            if p and p:IsA("BasePart") then return p.Position end
            if p and p:IsA("Attachment") then return p.WorldPosition end
            local m = i:FindFirstAncestorOfClass("Model")
            if m then return m:GetPivot().Position end
            return nil
        end
        return i.Position
    end

    local function distTo(c)
        local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        local p = instPos(c)
        if root and p then return (p - root.Position).Magnitude end
        return math.huge
    end

    local function sortList(list)
        table.sort(list, function(a, b)
            if a.cart ~= b.cart then return a.cart end -- yang pasti grobak di atas
            return distTo(a) < distTo(b)
        end)
        return list
    end

    -- all=false : hanya grobak (nama cocok / berbentuk grobak)
    -- all=true  : semua objek "Duduk" yang bukan ayunan/kursi (dipakai fallback terdekat & tombol Tandai)
    local function scan(all)
        local list = {}
        for d in pairs(Index) do
            if not d.Parent then
                Index[d] = nil
            else
                local isPrompt = d:IsA("ProximityPrompt")
                local m = matchOf(d)
                if m or not isPrompt or isSitPrompt(d) then
                    if not negHit(chainText(d)) then
                        local cartLike = (m ~= nil) or looksLikeCart(d)
                        if cartLike or all then
                            local ent = {kind = isPrompt and "prompt" or "seat", inst = d,
                                cart = cartLike,
                                name = m or (d.Parent and d.Parent.Name) or d.Name}
                            list[#list + 1] = ent
                            if cartLike and remember then pcall(remember, ent) end
                        end
                    end
                end
            end
        end
        return sortList(list)
    end

    -- INGAT posisi grobak (maks 20) supaya bisa dicari lagi walau sekarang jauh / belum ter-load
    remember = function(c)
        local pos = instPos(c)
        if not pos then return end
        for _, e in ipairs(Seen) do
            if (e.pos - pos).Magnitude < 6 then e.pos, e.t = pos, os.clock() return end
        end
        Seen[#Seen + 1] = {pos = pos, t = os.clock()}
        if #Seen > 20 then table.remove(Seen, 1) end
    end

    idxRem = workspace.DescendantRemoving:Connect(function(d)
        if Index[d] then
            Index[d] = nil
            pcall(function()
                if d:IsA("ProximityPrompt") and not isSitPrompt(d) and not matchOf(d) then return end
                if matchOf(d) or looksLikeCart(d) then
                    remember({kind = d:IsA("ProximityPrompt") and "prompt" or "seat", inst = d})
                end
            end)
        end
    end)

    -- cari grobak yang jauh: minta Roblox memuat area tempat grobak terakhir terlihat
    -- + area pemain lain yang karakternya sedang ter-load, lalu cek lagi
    local function streamSearch()
        local spots = {}
        for i = #Seen, 1, -1 do spots[#spots + 1] = Seen[i].pos end
        for _, pl in ipairs(Players:GetPlayers()) do
            local r = pl ~= LP and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if r then spots[#spots + 1] = r.Position end
        end
        for i, pos in ipairs(spots) do
            if i > 10 then break end
            pcall(function() LP:RequestStreamAroundAsync(pos, 3) end)
            task.wait(0.1)
            local c = scan(false)[1]
            if c then return c end
        end
        return nil
    end

    local function seatedPart()
        local hum = myHumanoid()
        return hum and hum.SeatPart or nil
    end

    -- TP ke grobak lalu duduk (Seat:Sit atau tekan tombol "Duduk")
    local function goToCart(c)
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local pos = c and c.inst and c.inst.Parent and instPos(c)
        if not (pos and hum and root) then
            toast("Grobak / karakter tidak tersedia, coba pindai ulang")
            return false
        end
        if c.kind == "seat" then
            local occ = c.inst.Occupant
            if occ and occ ~= hum then toast("Grobak sedang dipakai pemain lain") return false end
        end

        Cart.Target = c
        pcall(function() if Fly.Enabled then stopFly(true) end end)
        pcall(function() if Tempel.Target then stopTempel() end end)

        local wasAnchored = root.Anchored
        root.Anchored = true
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        local dest = CFrame.new(pos + Vector3.new(0, 3, 0))
        if c.kind == "seat" then dest = c.inst.CFrame * CFrame.new(0, 3, 0) end
        local ok = pcall(function() char:PivotTo(dest) end)
        if not ok then root.CFrame = dest end
        RunService.Heartbeat:Wait()
        root.Anchored = wasAnchored

        local sat = false
        for _ = 1, 25 do
            if not (c.inst and c.inst.Parent) then break end
            if hum.SeatPart then sat = true break end
            if c.kind == "seat" then
                pcall(function() c.inst:Sit(hum) end)
            else
                pcall(function()
                    c.inst.RequiresLineOfSight = false
                    c.inst.HoldDuration = 0
                end)
                if type(fireproximityprompt) == "function" then
                    pcall(fireproximityprompt, c.inst)
                else
                    pcall(function() c.inst:InputHoldBegin() task.wait(0.05) c.inst:InputHoldEnd() end)
                end
            end
            task.wait(0.1)
        end
        if hum.SeatPart then sat = true end

        if sat then
            Cart.BaseY = nil -- ketinggian dasar di-set ulang saat mulai melayang
            toast("🛒 Duduk di " .. c.name .. (c.holder and (" (dipegang " .. c.holder.DisplayName .. ")") or "")
                .. (Cart.Hover and " • melayang aktif" or ""))
        else
            toast("🛒 TP dekat " .. c.name .. " — tekan tombol Duduk manual jika belum")
        end
        return sat
    end

    -- siapa yang sedang memegang grobak ini (grobak di karakternya / paling dekat dengannya)
    local function holderOf(c)
        local inst = c.inst
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and pl.Character and inst:IsDescendantOf(pl.Character) then return pl end
        end
        local p = instPos(c)
        if not p then return nil end
        local best, bd = nil, 12
        for _, pl in ipairs(Players:GetPlayers()) do
            local r = pl ~= LP and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - p).Magnitude
                if d < bd then best, bd = pl, d end
            end
        end
        return best
    end

    -- prioritas: grobak di tanganmu -> grobak dalam 8 stud darimu -> grobak yang dipegang orang
    -- (terdekat) -> grobak lain -> objek Duduk terdekat
    local function pickTarget()
        local list = scan(false)
        if #list == 0 then
            local far = streamSearch() -- grobak jauh: muat areanya dulu
            if far then list = scan(false) end
        end
        if #list == 0 then
            local near = scan(true)[1]
            if near and distTo(near) <= 30 then list = {near} end
        end
        local mine, close, held, hd = nil, nil, nil, nil
        for i, c in ipairs(list) do
            if i > 40 then break end
            if LP.Character and c.inst:IsDescendantOf(LP.Character) then
                mine = mine or c
            elseif distTo(c) <= 8 then
                close = close or c
            end
            c.holder = holderOf(c)
            if c.holder then
                local d = distTo(c)
                if not hd or d < hd then held, hd = c, d end
            end
        end
        return mine or close or held or list[1]
    end

    local function autoMount(quiet)
        if Cart.Busy then return false end
        Cart.Busy = true
        local c = pickTarget()
        local sat = false
        if c then
            if not quiet then toast("🛒 TP ke grobak" .. (c.holder and (" milik " .. c.holder.DisplayName) or "") .. "...") end
            sat = goToCart(c)
        elseif not quiet then
            toast("Belum ada grobak ter-load — terus mencoba otomatis...")
        end
        Cart.Busy = false
        return sat
    end

    -- Auto Hover Cart: begitu diaktifkan langsung TP + duduk; terus mencoba lagi kalau belum/lepas
    local function startAutoLoop()
        if Cart.Loop then return end
        Cart.Loop = true
        task.spawn(function()
            local first = true
            while Cart.Auto and Cart.Alive do
                if not seatedPart() then
                    local ok = autoMount(not first)
                    first = false
                    if not ok then task.wait(1.2) end
                end
                task.wait(0.6)
            end
            Cart.Loop = false
        end)
    end

    -- NEMPEL TANAH: raycast ke bawah, grobak ikut naik-turun permukaan (bukit, tangga, dll)
    local RP = RaycastParams.new()
    RP.FilterType = Enum.RaycastFilterType.Exclude
    local function refreshFilter(part)
        local f = {part}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character then f[#f + 1] = pl.Character end
        end
        local minB = part.Position.Y - part.Size.Y / 2
        local ok, conn = pcall(function() return part:GetConnectedParts(true) end)
        if ok and conn then
            for _, bp in ipairs(conn) do
                f[#f + 1] = bp
                local b = bp.Position.Y - bp.Size.Y / 2
                if b < minB then minB = b end
            end
        end
        RP.FilterDescendantsInstances = f
        Cart.Off = math.max(part.Position.Y - minB, 0.5) -- jarak pusat grobak ke dasarnya
    end

    local function groundTarget(part)
        local now = os.clock()
        if Cart.FPart ~= part or now - (Cart.FT or 0) > 1 then
            Cart.FPart, Cart.FT = part, now
            refreshFilter(part)
        end
        local r = workspace:Raycast(part.Position + Vector3.new(0, 4, 0), Vector3.new(0, -1500, 0), RP)
        if r then return r.Position.Y + (Cart.Off or 2) end
        return nil
    end

    -- melayang + kendali: gerakkan assembly dari seat yang sedang kamu duduki
    local driveConn = RunService.Heartbeat:Connect(function(dt)
        if not Cart.Hover then
            Cart.Vel = Vector3.zero
            Cart.BaseY = nil
            return
        end
        local seat = seatedPart()
        local cam = workspace.CurrentCamera
        if not (seat and cam) then
            Cart.BaseY = nil
            return
        end
        local part = seat.AssemblyRootPart or seat
        if not Cart.BaseY then Cart.BaseY = part.Position.Y end

        local mv = getMoveLocal()
        local look, right = cam.CFrame.LookVector, cam.CFrame.RightVector
        local fwd = Vector3.new(look.X, 0, look.Z)
        local rgt = Vector3.new(right.X, 0, right.Z)
        fwd = fwd.Magnitude > 0.01 and fwd.Unit or Vector3.new(0, 0, -1)
        rgt = rgt.Magnitude > 0.01 and rgt.Unit or Vector3.new(1, 0, 0)

        local dir = rgt * mv.X + fwd * (-mv.Z)
        local target = Vector3.zero
        if dir.Magnitude > 0.05 then
            target = dir.Unit * Cart.Speed * math.min(dir.Magnitude, 1)
        end
        Cart.Vel = Cart.Vel:Lerp(target, math.clamp(dt * 6, 0, 1))

        -- ketinggian: nempel tanah (ikuti permukaan) atau melayang tetap di titik awal
        local vy
        local gy = Cart.Ground and groundTarget(part) or nil
        if gy then
            vy = math.clamp((gy + Cart.Height - part.Position.Y) * 6, -60, 60)
        else
            vy = math.clamp((Cart.BaseY + Cart.Height - part.Position.Y) * 4, -40, 40)
        end

        if part.Anchored then
            part.CFrame = part.CFrame + Vector3.new(Cart.Vel.X, vy, Cart.Vel.Z) * dt
        else
            part.AssemblyLinearVelocity = Vector3.new(Cart.Vel.X, vy, Cart.Vel.Z)
            part.AssemblyAngularVelocity = Vector3.zero -- jaga grobak tetap tegak
        end

        if Cart.Face and dir.Magnitude > 0.2 then
            local pos = part.Position
            local want = CFrame.lookAt(pos, pos + dir.Unit)
            part.CFrame = part.CFrame:Lerp(want, math.clamp(dt * 5, 0, 1))
        end
    end)

    -- Duduk lagi otomatis saat respawn (grobak terakhir, atau yang terdekat)
    local charConn = LP.CharacterAdded:Connect(function()
        if not (Cart.AutoRespawn or Cart.Auto) then return end
        task.wait(1.2)
        if not Cart.Alive then return end
        local c = Cart.Target
        if not (c and c.inst and c.inst.Parent) then c = scan(false)[1] end
        if c then goToCart(c) end
    end)

    Gui.Destroying:Connect(function()
        Cart.Alive = false
        Cart.Hover = false
        Cart.Auto = false
        driveConn:Disconnect()
        charConn:Disconnect()
        idxAdd:Disconnect()
        idxRem:Disconnect()
    end)

    cartTab = function()
        clearContent()
        label("🛒 GROBAK")

        local info = label("")
        info.Font = Enum.Font.Gotham
        info.TextSize = 12
        info.TextColor3 = GREY
        local sp = seatedPart()
        info.Text = sp and ("✅ Sedang duduk di: " .. (sp.Parent and sp.Parent.Name or sp.Name))
            or "Belum duduk di grobak. Nyalakan Auto Hover Cart, atau pilih grobak di daftar bawah."

        local paintAuto, paintHover
        local _
        _, paintAuto = toggleButton("🛒  Auto Hover Cart",
            function() return Cart.Auto end,
            function()
                Cart.Auto = not Cart.Auto
                if Cart.Auto then
                    Cart.Hover = true
                    startAutoLoop()
                else
                    Cart.Hover = false
                end
                if paintHover then paintHover() end
            end)
        _, paintHover = toggleButton("🛸  Hover Cart  (melayang + WASD / joystick)",
            function() return Cart.Hover end,
            function()
                Cart.Hover = not Cart.Hover
                if not Cart.Hover then Cart.Auto = false end
                if paintAuto then paintAuto() end
            end)
        toggleButton("🔁  Auto duduk lagi saat respawn",
            function() return Cart.AutoRespawn end,
            function() Cart.AutoRespawn = not Cart.AutoRespawn end)
        toggleButton("🔄  Grobak menghadap arah gerak",
            function() return Cart.Face end,
            function() Cart.Face = not Cart.Face end)
        slider("Kecepatan Grobak", 10, 150, Cart.Speed, 1, function(v) Cart.Speed = v end)
        toggleButton("🌿  Nempel tanah (ikuti permukaan, tidak ngambang)",
            function() return Cart.Ground end,
            function() Cart.Ground = not Cart.Ground; Cart.FPart = nil end)
        slider("Tinggi di atas tanah (stud, 0 = nempel)", 0, 80, Cart.Height, 1, function(v) Cart.Height = v end)

        label("🔎 GROBAK TERDEKAT  (hanya grobak, seat lain diabaikan)")
        local status = label("Memindai grobak...")
        status.Font = Enum.Font.Gotham
        status.TextSize = 12
        status.TextColor3 = GREY

        local box = textbox("Kata kunci nama grobak (kosong = otomatis)")
        box.Text = Cart.Keyword
        box.FocusLost:Connect(function()
            Cart.Keyword = box.Text
            shared.DiiCartKeyword = box.Text ~= "" and box.Text or nil
        end)
        button("📍  Tandai grobak terdekat  (berdiri di dekat grobak, tap sekali)", function()
            task.spawn(function()
                local near = scan(true)[1]
                if not near or distTo(near) > 30 then
                    toast("Tidak ada objek Duduk dalam 30 stud — dekati grobaknya dulu")
                    return
                end
                local mdl = near.inst:FindFirstAncestorOfClass("Model")
                local nm = (mdl and mdl.Name) or (near.inst.Parent and near.inst.Parent.Name) or near.name
                Cart.Keyword = nm
                shared.DiiCartKeyword = nm
                toast("📍 Grobak ditandai: " .. nm .. " (dipakai untuk Auto Hover Cart)")
                cartTab()
            end)
        end)
        button("♻️  Hapus tanda / kata kunci", function()
            Cart.Keyword = ""
            shared.DiiCartKeyword = nil
            cartTab()
        end)
        button("🔍  Pindai ulang", function() cartTab() end)

        label("Catatan: melayang & kendali butuh grobak yang fisiknya dipegang klienmu "
            .. "(network ownership). Kalau grobak dikunci server, grobak tidak akan bergerak.")
        task.spawn(function()
            local found = scan(false)
            if ActiveTab ~= cartTab or not status.Parent then return end
            local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")

            if #found == 0 then
                local near = scan(true)[1]
                status.Text = "❌ Nama grobak tidak dikenali otomatis."
                    .. (near and (string.format("\nObjek Duduk terdekat: %s (%d stud).\nBerdiri dekat grobak lalu tekan 📍 Tandai grobak terdekat.",
                        near.inst:GetFullName(), math.floor(distTo(near)))) or
                        "\nTidak ada objek Duduk ter-load: jalan mendekat ke grobaknya lalu Pindai ulang.")
            else
                status.Text = string.format("✅ %d grobak ditemukan (terdekat di atas, tap = TP + duduk)", #found)
                for i, c in ipairs(found) do
                    if i > 12 then break end
                    local p = instPos(c)
                    local dist = (root and p) and math.floor((p - root.Position).Magnitude) or 0
                    local tag = c.kind == "prompt" and "Duduk" or "Seat"
                    button(string.format("🛒 %s  •  %d stud  •  %s", c.name, dist, tag), function()
                        task.spawn(function() goToCart(c) end)
                    end, {noKey = true})
                end
            end

        end)
    end
end)()

--====================================
-- EMOTE & ANIMASI KATALOG (cari langsung dari katalog Roblox)
-- Dibungkus fungsi sendiri supaya tidak menambah local di level atas.
--====================================
Inv.emoteTab, Inv.animTab = (function()
    local AvatarEditorService = game:GetService("AvatarEditorService")

    local EMOTE_CATS = {
        {"Emote", Enum.AvatarAssetType.EmoteAnimation},
    }
    local ANIM_CATS = {
        {"Idle", Enum.AvatarAssetType.IdleAnimation},
        {"Walk", Enum.AvatarAssetType.WalkAnimation},
        {"Run", Enum.AvatarAssetType.RunAnimation},
        {"Jump", Enum.AvatarAssetType.JumpAnimation},
        {"Fall", Enum.AvatarAssetType.FallAnimation},
        {"Climb", Enum.AvatarAssetType.ClimbAnimation},
        {"Swim", Enum.AvatarAssetType.SwimAnimation},
    }
    local CATS = EMOTE_CATS
    local SORTS = {
        {"Terbaru", Enum.CatalogSortType.RecentlyCreated},
        {"Relevan", Enum.CatalogSortType.Relevance},
        {"Terlaris", Enum.CatalogSortType.Bestselling},
        {"Favorit", Enum.CatalogSortType.MostFavorited},
    }
    -- kategori -> {folder di script Animate, nama Animation di dalamnya}
    local ANIMATE_MAP = {
        Idle = {"idle", {"Animation1", "Animation2"}},
        Walk = {"walk", {"WalkAnim"}},
        Run = {"run", {"RunAnim"}},
        Jump = {"jump", {"JumpAnim"}},
        Fall = {"fall", {"FallAnim"}},
        Climb = {"climb", {"ClimbAnim"}},
        Swim = {"swim", {"Swim"}},
        SwimIdle = {"swimidle", {"SwimIdle"}},
    }
    local MAX_RESULTS = 200 -- batas aman biar menu tidak berat di HP

    local catIdx, sortIdx = 1, 1
    local keyword = ""
    local searchId = 0
    local rows = {}
    local cache = {}      -- assetId -> daftar AnimationId
    local chosen = {}     -- kategori -> assetId (dipasang ulang saat respawn)
    local originals = {}  -- kategori -> {namaAnim = idAsli}
    local currentTrack
    local statusLabel

    local function isActive()
        return (ActiveTab == Inv.emoteTab or ActiveTab == Inv.animTab or ActiveTab == Inv.newEmoteTab) and statusLabel and statusLabel.Parent ~= nil
    end

    local function setStatus(t)
        if statusLabel and statusLabel.Parent then statusLabel.Text = t end
    end

    local function getHum()
        local char = LP.Character
        return char and char:FindFirstChildOfClass("Humanoid"), char
    end

    local function getAnimationIds(assetId)
        if type(assetId) == "table" then return assetId end
        if cache[assetId] then return cache[assetId] end
        local ok, objs = pcall(function()
            return game:GetObjects("rbxassetid://" .. tostring(assetId))
        end)
        if not ok or type(objs) ~= "table" then return nil end
        local ids = {}
        for _, o in ipairs(objs) do
            if o:IsA("Animation") and o.AnimationId ~= "" then
                table.insert(ids, o.AnimationId)
            end
            for _, d in ipairs(o:GetDescendants()) do
                if d:IsA("Animation") and d.AnimationId ~= "" then
                    table.insert(ids, d.AnimationId)
                end
            end
        end
        if #ids == 0 then return nil end
        cache[assetId] = ids
        return ids
    end

    local function stopEmote()
        if currentTrack then
            pcall(function() currentTrack:Stop(0.2) end)
            currentTrack = nil
        end
    end

    local function playEmote(assetId)
        local hum = getHum()
        if not hum then return false end
        local ids = getAnimationIds(assetId)
        if not ids then return false end
        local animator = hum:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = hum
        end
        stopEmote()
        local anim = Instance.new("Animation")
        anim.AnimationId = ids[1]
        local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
        if not ok or not track then return false end
        track.Priority = Enum.AnimationPriority.Action
        track:Play(0.2)
        currentTrack = track
        return true
    end

    local function restartAnimate(hum, animate)
        for _, t in ipairs(hum:GetPlayingAnimationTracks()) do
            pcall(function() t:Stop(0) end)
        end
        animate.Disabled = true
        task.wait()
        animate.Disabled = false
    end

    local function applyAnimation(category, assetId, noRestart)
        local map = ANIMATE_MAP[category]
        local hum, char = getHum()
        if not map or not hum then return false end
        local animate = char:FindFirstChild("Animate")
        local folder = animate and animate:FindFirstChild(map[1])
        if not folder then return false end
        local ids = getAnimationIds(assetId)
        if not ids then return false end

        originals[category] = originals[category] or {}
        for i, animName in ipairs(map[2]) do
            local a = folder:FindFirstChild(animName)
            if a then
                if originals[category][animName] == nil then
                    originals[category][animName] = a.AnimationId
                end
                a.AnimationId = ids[i] or ids[1]
            end
        end
        if not noRestart then restartAnimate(hum, animate) end
        chosen[category] = assetId
        if type(assetId) ~= "table" then
            local PS = shared.DiiUiPersist
            if PS then PS.SetAnim(category, assetId) end
        end
        return true
    end

    local function resetAnimations()
        do local PS = shared.DiiUiPersist if PS then PS.ClearAnim() end end
        chosen = {}
        local hum, char = getHum()
        local animate = char and char:FindFirstChild("Animate")
        if hum and animate then
            for cat, saved in pairs(originals) do
                local map = ANIMATE_MAP[cat]
                local folder = map and animate:FindFirstChild(map[1])
                if folder then
                    for animName, id in pairs(saved) do
                        local a = folder:FindFirstChild(animName)
                        if a then a.AnimationId = id end
                    end
                end
            end
            restartAnimate(hum, animate)
        end
        originals = {}
    end

    -- PAKET ANIMASI (ID dari dokumentasi resmi Roblox, khusus R15)
    local PACKS = {
        {Name = "🚀  Astronaut", Ids = {Idle = {891621366, 891633237}, Walk = {891636393}, Run = {891636393}, Jump = {891627522}, Fall = {891617961}, Climb = {891609353}, Swim = {891639666}, SwimIdle = {891663592}}},
        {Name = "🎈  Bubbly", Ids = {Idle = {910004836, 910009958}, Walk = {910034870}, Run = {910025107}, Jump = {910016857}, Fall = {910001910}, Climb = {909997997}, Swim = {910028158}, SwimIdle = {910030921}}},
        {Name = "🤡  Cartoony", Ids = {Idle = {742637544, 742638445}, Walk = {742640026}, Run = {742638842}, Jump = {742637942}, Fall = {742637151}, Climb = {742636889}, Swim = {742639220}, SwimIdle = {742639812}}},
        {Name = "👴  Elder", Ids = {Idle = {845397899, 845400520}, Walk = {845403856}, Run = {845386501}, Jump = {845398858}, Fall = {845396048}, Climb = {845392038}, Swim = {845401742}, SwimIdle = {845403127}}},
        {Name = "🏰  Knight", Ids = {Idle = {657595757, 657568135}, Walk = {657552124}, Run = {657564596}, Jump = {658409194}, Fall = {657600338}, Climb = {658360781}, Swim = {657560551}, SwimIdle = {657557095}}},
        {Name = "🧘  Levitation", Ids = {Idle = {616006778, 616008087}, Walk = {616013216}, Run = {616010382}, Jump = {616008936}, Fall = {616005863}, Climb = {616003713}, Swim = {616011509}, SwimIdle = {616012453}}},
        {Name = "🧙  Mage", Ids = {Idle = {707742142, 707855907}, Walk = {707897309}, Run = {707861613}, Jump = {707853694}, Fall = {707829716}, Climb = {707826056}, Swim = {707876443}, SwimIdle = {707894699}}},
        {Name = "🥷  Ninja", Ids = {Idle = {656117400, 656118341}, Walk = {656121766}, Run = {656118852}, Jump = {656117878}, Fall = {656115606}, Climb = {656114359}, Swim = {656119721}, SwimIdle = {656121397}}},
        {Name = "🦜  Pirate", Ids = {Idle = {750781874, 750782770}, Walk = {750785693}, Run = {750783738}, Jump = {750782230}, Fall = {750780242}, Climb = {750779899}, Swim = {750784579}, SwimIdle = {750785176}}},
        {Name = "🤖  Robot", Ids = {Idle = {616088211, 616089559}, Walk = {616095330}, Run = {616091570}, Jump = {616090535}, Fall = {616087089}, Climb = {616086039}, Swim = {616092998}, SwimIdle = {616094091}}},
        {Name = "🚶  Rthro", Ids = {Idle = {2510197257, 2510196951}, Walk = {2510202577}, Run = {2510198475}, Jump = {2510197830}, Fall = {2510195892}, Climb = {2510192778}, Swim = {2510199791}, SwimIdle = {2510201162}}},
        {Name = "😎  Stylish", Ids = {Idle = {616136790, 616138447}, Walk = {616146177}, Run = {616140816}, Jump = {616139451}, Fall = {616134815}, Climb = {616133594}, Swim = {616143378}, SwimIdle = {616144772}}},
        {Name = "🦸  Superhero", Ids = {Idle = {616111295, 616113536}, Walk = {616122287}, Run = {616117076}, Jump = {616115533}, Fall = {616108001}, Climb = {616104706}, Swim = {616119360}, SwimIdle = {616120861}}},
        {Name = "🧸  Toy", Ids = {Idle = {782841498, 782845736}, Walk = {782843345}, Run = {782842708}, Jump = {782847020}, Fall = {782846423}, Climb = {782843869}, Swim = {782844582}, SwimIdle = {782845186}}},
        {Name = "🧛  Vampire", Ids = {Idle = {1083445855, 1083450166}, Walk = {1083473930}, Run = {1083462077}, Jump = {1083455352}, Fall = {1083443587}, Climb = {1083439238}, Swim = {1083464683}, SwimIdle = {1083467779}}},
        {Name = "🐺  Werewolf", Ids = {Idle = {1083195517, 1083214717}, Walk = {1083178339}, Run = {1083216690}, Jump = {1083218792}, Fall = {1083189019}, Climb = {1083182000}, Swim = {1083222527}, SwimIdle = {1083225406}}},
        {Name = "🧟  Zombie", Ids = {Idle = {616158929, 616160636}, Walk = {616168032}, Run = {616163682}, Jump = {616161997}, Fall = {616157476}, Climb = {616156119}, Swim = {616165109}, SwimIdle = {616166655}}},
    }

    local function applyPack(pack)
        local hum, char = getHum()
        if not hum then return false, "Karakter belum tersedia." end
        if hum.RigType ~= Enum.HumanoidRigType.R15 then
            return false, "Paket animasi hanya untuk karakter R15."
        end
        local animate = char:FindFirstChild("Animate")
        if not animate then return false, "Script Animate tidak ditemukan." end
        local any = false
        for cat, ids in pairs(pack.Ids) do
            local list = {}
            for i, id in ipairs(ids) do list[i] = "rbxassetid://" .. tostring(id) end
            if applyAnimation(cat, list, true) then any = true end
        end
        if any then restartAnimate(hum, animate) end
        return any, "Gagal memasang paket ini."
    end

    -- pasang satu set animasi bernama (paket + animasi satuan)
    local function applySet(set)
        local PS = shared.DiiUiPersist
        if set.pack then
            for _, pk in ipairs(PACKS) do
                if pk.Name == set.pack then
                    local ok = applyPack(pk)
                    if ok and PS then PS.SetPack(pk.Name) end
                    break
                end
            end
        end
        local any = set.pack ~= nil
        for cat, id in pairs(set.anim or {}) do
            if applyAnimation(cat, tonumber(id) or id) then any = true end
        end
        return any
    end

    -- dipakai auto save: pasang lagi paket/animasi terakhir saat execute berikutnya
    Inv.RestoreAnim = function()
        local PS = shared.DiiUiPersist
        if not PS or not PS.Data.enabled then return end
        local D = PS.Data
        if not D.pack and next(D.anim) == nil then return end
        local char = LP.Character
        if not (char and char:WaitForChild("Humanoid", 10) and char:WaitForChild("Animate", 10)) then return end
        task.wait(1)
        PS.Replaying = true
        if D.pack then
            for _, pk in ipairs(PACKS) do
                if pk.Name == D.pack then pcall(applyPack, pk) break end
            end
        end
        for cat, id in pairs(D.anim) do
            pcall(applyAnimation, cat, tonumber(id) or id)
        end
        PS.Replaying = false
    end

    -- emote berhenti kalau karakter bergerak (seperti emote bawaan)
    RunService.Heartbeat:Connect(function()
        if currentTrack then
            local hum = getHum()
            if hum and hum.MoveDirection.Magnitude > 0.1 then stopEmote() end
        end
    end)

    -- pasang ulang animasi pilihan setelah respawn
    LP.CharacterAdded:Connect(function(char)
        currentTrack = nil
        originals = {}
        task.spawn(function()
            if not char:WaitForChild("Humanoid", 10) then return end
            if not char:WaitForChild("Animate", 10) then return end
            task.wait(1)
            for cat, id in pairs(chosen) do
                pcall(applyAnimation, cat, id)
            end
        end)
    end)

    local seen, orderLow, orderHigh = {}, 1000, 1000
    local curPages, loadingMore, renderId, scrollConn = nil, false, 0, nil
    local INITIAL_LOAD = 240
    local AutoAll, MAX_ALL, loadedCount, startAll = true, 3000, 0, nil
    local function clearRows()
        for _, r in ipairs(rows) do
            if r and r.Parent then r:Destroy() end
        end
        rows = {}
    end

    local function addItems(items, prepend)
        local added = 0
        local list = items
        if prepend then
            list = {}
            for i = #items, 1, -1 do list[#list + 1] = items[i] end
        end
        for _, item in ipairs(list) do
            if item.ItemType ~= Enum.AvatarItemType.Bundle and not seen[item.Id] then
                seen[item.Id] = true
                local b = Instance.new("TextButton")
                if prepend then
                    orderLow = orderLow - 1
                    b.LayoutOrder = orderLow
                else
                    orderHigh = orderHigh + 1
                    b.LayoutOrder = orderHigh
                end
                b.Size = UDim2.new(1, -5, 0, 54)
                b.BackgroundColor3 = Color3.fromRGB(65, 39, 105)
                b.Text = ""
                b.AutoButtonColor = true
                b.Parent = Content
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)

                local img = Instance.new("ImageLabel")
                img.Size = UDim2.fromOffset(44, 44)
                img.Position = UDim2.fromOffset(5, 5)
                img.BackgroundTransparency = 1
                img.Image = string.format("rbxthumb://type=Asset&id=%d&w=150&h=150", item.Id)
                img.Parent = b

                local nameLbl = Instance.new("TextLabel")
                nameLbl.Position = UDim2.fromOffset(56, 0)
                nameLbl.Size = UDim2.new(1, -62, 1, 0)
                nameLbl.BackgroundTransparency = 1
                nameLbl.Active = false
                nameLbl.Text = tostring(item.Name)
                nameLbl.TextColor3 = WHITE
                nameLbl.Font = Enum.Font.GothamSemibold
                nameLbl.TextSize = 12
                nameLbl.TextWrapped = true
                nameLbl.TextXAlignment = Enum.TextXAlignment.Left
                nameLbl.Parent = b

                guardedClick(b, Content, function()
                    setStatus("Memuat " .. tostring(item.Name) .. "...")
                    task.spawn(function()
                        local ok
                        if CATS[catIdx][1] == "Emote" then
                            ok = playEmote(item.Id)
                        else
                            ok = applyAnimation(CATS[catIdx][1], item.Id)
                            if ok then
                                local PS = shared.DiiUiPersist
                                if PS then PS.AddFav(CATS[catIdx][1], item.Id, item.Name) end
                            end
                        end
                        setStatus(ok and ("Dipakai: " .. tostring(item.Name))
                            or "Gagal memuat item ini (item berbayar yang belum dimiliki sering gagal). Coba item lain.")
                    end)
                end)

                table.insert(rows, b)
                added = added + 1
            end
        end
        return added
    end

    local function makeParams(limit)
        local params = CatalogSearchParams.new()
        params.SearchKeyword = keyword
        params.AssetTypes = {CATS[catIdx][2]}
        params.SortType = SORTS[sortIdx][2]
        params.IncludeOffSale = true
        params.Limit = limit
        return params
    end

    local moreBtn
    local loadMore, updateMoreBtn

    updateMoreBtn = function()
        if moreBtn and moreBtn.Parent then moreBtn:Destroy() end
        moreBtn = nil
        if curPages and not curPages.IsFinished and isActive() then
            moreBtn = button("⬇  Muat lebih banyak", function() task.spawn(loadMore) end)
            moreBtn.LayoutOrder = 10000000
            table.insert(rows, moreBtn)
        end
    end

    loadMore = function()
        if loadingMore or not curPages or curPages.IsFinished then return "skip" end
        loadingMore = true
        local my = searchId
        setStatus("Memuat lebih banyak...")
        local ok = pcall(function() curPages:AdvanceToNextPageAsync() end)
        if ok and my == searchId and isActive() then
            local n = addItems(curPages:GetCurrentPage())
            loadedCount = loadedCount + n
            setStatus("Memuat semua... " .. loadedCount .. " item")
            updateMoreBtn()
        end
        loadingMore = false
        return ok
    end

    -- muat halaman berikutnya terus sampai habis (atau sampai batas MAX_ALL)
    startAll = function(my)
        my = my or searchId
        local fails = 0
        while AutoAll and my == searchId and isActive() and curPages
            and not curPages.IsFinished and loadedCount < MAX_ALL do
            local r = loadMore()
            if r == false then
                fails = fails + 1
                if fails >= 6 then break end
                task.wait(1.5)
            else
                if r == true then fails = 0 end
                task.wait(0.25)
            end
        end
        if my == searchId and isActive() then
            if curPages and curPages.IsFinished then
                setStatus("✅ Semua sudah dimuat: " .. loadedCount .. " item.")
            elseif loadedCount >= MAX_ALL then
                setStatus("Batas " .. MAX_ALL .. " item tercapai (biar tidak berat). Pakai kolom cari untuk menyempit.")
            end
        end
    end

    local function doSearch()
        searchId = searchId + 1
        local my = searchId
        clearRows()
        seen, orderLow, orderHigh, curPages, moreBtn = {}, 1000, 1000, nil, nil
        setStatus("Mencari...")

        local ok, pages = pcall(function()
            return AvatarEditorService:SearchCatalog(makeParams(120))
        end)
        if my ~= searchId or not isActive() then return end
        if not ok or not pages then
            setStatus("Pencarian gagal. Coba lagi sebentar.")
            return
        end

        curPages = pages
        local total = addItems(pages:GetCurrentPage())
        while not pages.IsFinished and total < INITIAL_LOAD and my == searchId and isActive() do
            setStatus("Memuat hasil... (" .. total .. ")")
            local okNext = pcall(function() pages:AdvanceToNextPageAsync() end)
            if not okNext or my ~= searchId or not isActive() then break end
            total = total + addItems(pages:GetCurrentPage())
        end

        if my ~= searchId or not isActive() then return end
        loadedCount = total
        updateMoreBtn()
        setStatus(total == 0 and "Tidak ada hasil."
            or (total .. " hasil. Ketuk item untuk memakai."))
        if AutoAll and startAll and total > 0 then task.spawn(startAll, my) end
    end

    -- cek item paling baru; yang belum pernah tampil ditaruh di paling atas
    local function refreshNewest()
        local ok, pages = pcall(function()
            return AvatarEditorService:SearchCatalog(makeParams(120))
        end)
        if not ok or not pages or not isActive() then return 0 end
        local n = addItems(pages:GetCurrentPage(), true)
        loadedCount = loadedCount + n
        if n > 0 then setStatus("🆕 " .. n .. " item baru ditambahkan di atas.") end
        return n
    end

    local lastMode
    local function render(m)
        CATS = (m == "emote") and EMOTE_CATS or ANIM_CATS
        if lastMode ~= m then
            catIdx, keyword, lastMode = 1, "", m
        end
        clearContent()
        rows = {}
        renderId = renderId + 1
        local myRender = renderId
        if scrollConn then scrollConn:Disconnect() scrollConn = nil end
        pcall(function()
            scrollConn = Content:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
                if renderId ~= myRender or not isActive() then return end
                if Content.CanvasPosition.Y + Content.AbsoluteSize.Y >= Content.AbsoluteCanvasSize.Y - 300 then
                    task.spawn(loadMore)
                end
            end)
        end)
        task.spawn(function()
            while renderId == myRender do
                task.wait(15) -- cek item terbaru tiap 15 detik
                if renderId ~= myRender or not isActive() then break end
                if SORTS[sortIdx][1] == "Terbaru" and not loadingMore then pcall(refreshNewest) end
            end
        end)
        label(m == "emote" and "🎭 EMOTE" or "🏃 ANIMASI")
        statusLabel = label(m == "emote"
            and "Ketik nama emote, hasil muncul otomatis."
            or "Pilih paket (1 klik) atau cari animasi satuan.")
        statusLabel.Font = Enum.Font.Gotham
        statusLabel.TextSize = 12
        statusLabel.TextColor3 = GREY

        -- kolom cari: menyaring paket langsung saat mengetik + mencari animasi satuan di katalog
        local packBtns, noPackLbl = {}, nil
        local function filterPacks()
            local q = string.lower(keyword):gsub("^%s+", ""):gsub("%s+$", "")
            local shown = 0
            for _, e in ipairs(packBtns) do
                local ok = q == "" or string.find(string.lower(e.name), q, 1, true) ~= nil
                e.btn.Visible = ok
                if ok then shown = shown + 1 end
            end
            if noPackLbl then noPackLbl.Visible = (shown == 0) end
        end

        if m == "anim" then
            local sbox = textbox("🔎 Cari paket / animasi... (mis. zombie, ninja, run)")
            sbox.Text = keyword
            local sToken = 0
            sbox:GetPropertyChangedSignal("Text"):Connect(function()
                keyword = sbox.Text
                filterPacks()
                sToken = sToken + 1
                local my = sToken
                task.delay(0.6, function()
                    if my == sToken and isActive() then doSearch() end
                end)
            end)
            sbox.FocusLost:Connect(function(enter)
                if enter and isActive() then doSearch() end
            end)

            label("📦 PAKET ANIMASI  (ketuk = pasang semua gerakan)")
            for _, pack in ipairs(PACKS) do
                local pb = button(pack.Name, function()
                    setStatus("Memasang " .. pack.Name .. "...")
                    task.spawn(function()
                        local ok, why = applyPack(pack)
                        if ok then local PS = shared.DiiUiPersist if PS then PS.SetPack(pack.Name) end end
                        setStatus(ok and ("Paket dipakai: " .. pack.Name) or why)
                    end)
                end)
                table.insert(packBtns, {name = pack.Name, btn = pb})
            end
            noPackLbl = label("Tidak ada paket yang cocok. Hasil katalog ada di bawah.")
            noPackLbl.Font = Enum.Font.Gotham
            noPackLbl.TextSize = 12
            noPackLbl.TextColor3 = GREY
            noPackLbl.Visible = false
            filterPacks()
            button("🔁  Kembalikan semua animasi ke bawaan", function()
                resetAnimations()
                setStatus("Animasi dikembalikan ke bawaan.")
            end)
            -- ===== SET ANIMASI BERNAMA (tombol simpan manual) =====
            do
                local PS = shared.DiiUiPersist
                label("💾 SIMPAN SET ANIMASI")
                local hint = label("Pakai dulu animasi / paket yang kamu mau, beri nama, lalu tekan simpan. Semua animasi yang sedang dipakai ikut tersimpan jadi satu set.")
                hint.Font = Enum.Font.Gotham
                hint.TextSize = 12
                hint.TextColor3 = GREY
                local nameBox = textbox("Nama set (mis. Santai, Joget, Keren)")
                button("💾  Simpan animasi saat ini", function()
                    if not PS then return end
                    local nm = string.sub((nameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", ""), 1, 30)
                    if nm == "" then nm = "Set " .. (#PS.Data.sets + 1) end
                    local ok = PS.AddSet(nm)
                    if ok then
                        setStatus("Tersimpan sebagai: " .. nm)
                        render(m)
                    else
                        setStatus("Belum ada animasi yang dipakai. Pilih animasi / paket dulu, baru simpan.")
                    end
                end, {noKey = true})
                local sets = PS and PS.Data.sets or {}
                local setLbl = label("🎞 SET TERSIMPAN  (" .. #sets .. ")")
                for _, st in ipairs({table.unpack(sets)}) do
                    local row
                    local desc = (st.pack and "paket" or "") .. ((st.pack and next(st.anim or {})) and " + " or "")
                        .. (next(st.anim or {}) and "animasi satuan" or "")
                    row = button("🎞  " .. tostring(st.name) .. "   (" .. desc .. ")", function()
                        setStatus("Memasang set " .. tostring(st.name) .. "...")
                        task.spawn(function()
                            local ok = applySet(st)
                            setStatus(ok and ("Set dipakai: " .. tostring(st.name)) or "Gagal memasang set ini (butuh karakter R15).")
                        end)
                    end, {noKey = true})
                    row.TextXAlignment = Enum.TextXAlignment.Left
                    local pad = row:FindFirstChildOfClass("UIPadding")
                    if pad then pad.PaddingRight = UDim.new(0, 44) end
                    local del = Instance.new("TextButton")
                    del.Size = UDim2.fromOffset(34, 28)
                    del.AnchorPoint = Vector2.new(1, 0.5)
                    del.Position = UDim2.new(1, 36, 0.5, 0)
                    del.BackgroundColor3 = Color3.fromRGB(150, 45, 60)
                    del.Text = "✖"
                    del.TextColor3 = WHITE
                    del.Font = Enum.Font.GothamBold
                    del.TextSize = 13
                    del.Parent = row
                    Instance.new("UICorner", del).CornerRadius = UDim.new(0, 6)
                    guardedClick(del, Content, function()
                        if PS then PS.DelSet(st.name) end
                        if row.Parent then row:Destroy() end
                        if setLbl.Parent then setLbl.Text = "🎞 SET TERSIMPAN  (" .. (PS and #PS.Data.sets or 0) .. ")" end
                    end)
                end
            end
            -- ===== ANIMASI TERSIMPAN (otomatis, bisa banyak) =====
            do
                local PS = shared.DiiUiPersist
                local favs = PS and PS.Data.favs or {}
                local favLbl = label("💾 ANIMASI TERSIMPAN  (" .. #favs .. ")")
                local note = label(PS and PS.CanSave
                    and "Otomatis tersimpan tiap kamu memakai animasi dari katalog. Ketuk = pasang, ✖ = hapus."
                    or "Executor tidak punya writefile: daftar hanya tersimpan sampai game ditutup.")
                note.Font = Enum.Font.Gotham
                note.TextSize = 12
                note.TextColor3 = GREY
                local function refreshCount()
                    local n = PS and #PS.Data.favs or 0
                    if favLbl.Parent then favLbl.Text = "💾 ANIMASI TERSIMPAN  (" .. n .. ")" end
                end
                for _, f in ipairs({table.unpack(favs)}) do
                    local row
                    row = button("💾 [" .. tostring(f.cat) .. "]  " .. tostring(f.name), function()
                        setStatus("Memasang " .. tostring(f.name) .. "...")
                        task.spawn(function()
                            local ok = applyAnimation(f.cat, tonumber(f.id))
                            setStatus(ok and ("Dipakai: " .. tostring(f.name)) or "Gagal memasang animasi tersimpan ini.")
                        end)
                    end, {noKey = true})
                    row.TextXAlignment = Enum.TextXAlignment.Left
                    local pad = row:FindFirstChildOfClass("UIPadding")
                    if pad then pad.PaddingRight = UDim.new(0, 44) end
                    local del = Instance.new("TextButton")
                    del.Size = UDim2.fromOffset(34, 28)
                    del.AnchorPoint = Vector2.new(1, 0.5)
                    del.Position = UDim2.new(1, 36, 0.5, 0)
                    del.BackgroundColor3 = Color3.fromRGB(150, 45, 60)
                    del.Text = "✖"
                    del.TextColor3 = WHITE
                    del.Font = Enum.Font.GothamBold
                    del.TextSize = 13
                    del.Parent = row
                    Instance.new("UICorner", del).CornerRadius = UDim.new(0, 6)
                    guardedClick(del, Content, function()
                        if PS then PS.DelFav(f.cat, f.id) end
                        if row.Parent then row:Destroy() end
                        refreshCount()
                    end)
                end
                if #favs > 0 then
                    button("🗑  Hapus semua animasi tersimpan", function()
                        if PS then PS.ClearFavs() end
                        render(m)
                    end, {noKey = true})
                end
            end
            label("🔎 CARI ANIMASI SATUAN (katalog)")
            button("Kategori: " .. CATS[catIdx][1] .. "  (ketuk untuk ganti)", function()
                catIdx = catIdx % #CATS + 1
                render(m)
            end)
        end

        button("Urut: " .. SORTS[sortIdx][1] .. "  (ketuk untuk ganti)", function()
            sortIdx = sortIdx % #SORTS + 1
            render(m)
        end)
        toggleButton("⏬  Muat SEMUA otomatis (sampai habis)", function() return AutoAll end, function()
            AutoAll = not AutoAll
            if AutoAll and startAll then task.spawn(startAll, searchId) end
        end)

        if m == "emote" then
            local box = textbox("Cari nama emote...")
            box.Text = keyword
            local typeToken = 0
            box:GetPropertyChangedSignal("Text"):Connect(function()
                keyword = box.Text
                typeToken = typeToken + 1
                local my = typeToken
                task.delay(0.6, function()
                    if my == typeToken and isActive() then doSearch() end
                end)
            end)
            box.FocusLost:Connect(function(enter)
                if enter and isActive() then doSearch() end
            end)
        end

        if m == "emote" then
            button("🆕  Cek emote terbaru sekarang", function()
                task.spawn(function()
                    local n = refreshNewest()
                    if n == 0 then setStatus("Belum ada item baru.") end
                end)
            end)
            button("⏹  Stop Emote", stopEmote)
        end

        task.spawn(doSearch)
    end

    return function() render("emote") end, function() render("anim") end
end)()

--====================================
-- CINEMATIC CAM (kamera depan karakter + goyangan halus)
-- Kamera ada di depan karakter, karakter tetap di tengah frame,
-- ada sway pelan seperti kamera tangan. Hanya mengubah kamera client.
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local StarterGui = game:GetService("StarterGui")
    local C = {
        Enabled = false, Locked = false, HideUI = false,
        Dist = 9, Height = 1.5, Yaw = 0, FOV = 60,
        Sway = 0, SwaySpeed = 2, Smooth = 10, Follow = 1.5,
        TargetPlayer = nil, Filter = "", Orbit = 0, YawAuto = 0,
        T = 0, Pos = nil, Look = nil, OldFOV = nil, Conn = nil,
    }
    Inv.Cine = C

    local function cineTarget()
        local pl = C.TargetPlayer
        if pl and pl.Parent == Players then return pl.Character end
        return LP.Character
    end

    -- pilih pemain yang difokuskan (nil = diri sendiri)
    local function cineSelect(pl)
        C.TargetPlayer = pl
        C.Base, C.Anim, C.Pos = nil, nil, nil   -- kamera meluncur halus ke target baru
    end

    local function cineStop()
        C.Enabled = false
        if C.Conn then C.Conn:Disconnect() C.Conn = nil end
        local cam = workspace.CurrentCamera
        if cam then
            cam.CameraType = Enum.CameraType.Custom
            if C.OldFOV then cam.FieldOfView = C.OldFOV end
            local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
            if hum then cam.CameraSubject = hum end
        end
        pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
        C.HideUI, C.Pos, C.Look, C.Base, C.Anim, C.Cur = false, nil, nil, nil, nil, nil
    end

    local function cineStart()
        pcall(function() if freeCam.Enabled then stopFreeCam() end end)
        local cam = workspace.CurrentCamera
        if not cam then return end
        C.OldFOV = C.OldFOV or cam.FieldOfView
        cam.CameraType = Enum.CameraType.Scriptable
        C.Enabled, C.Pos, C.Look = true, nil, nil
        if C.Conn then C.Conn:Disconnect() end
        C.Conn = RunService.RenderStepped:Connect(function(dt)
            if C.TargetPlayer and C.TargetPlayer.Parent ~= Players then
                cineSelect(nil)
                toast("Target keluar, kamera kembali ke dirimu")
            end
            local char = cineTarget()
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            C.YawAuto = (C.YawAuto + C.Orbit * dt) % 360
            local cam2 = workspace.CurrentCamera
            if cam2.CameraType ~= Enum.CameraType.Scriptable then
                cam2.CameraType = Enum.CameraType.Scriptable
            end
            cam2.FieldOfView = C.FOV

            -- gerakan tubuh (emote / jalan): selisih posisi kepala terhadap
            -- posisi "diam"-nya, difilter agar yang terbaca hanya gerakan animasi
            local head = char:FindFirstChild("Head")
            local rel = head and (head.Position - hrp.Position) or Vector3.zero
            C.Base = C.Base and C.Base:Lerp(rel, 1 - math.exp(-dt * 0.8)) or rel
            local anim = (rel - C.Base) * C.Follow
            C.Anim = C.Anim and C.Anim:Lerp(anim, 1 - math.exp(-dt * 25)) or anim

            local pivot = hrp.Position + Vector3.new(0, C.Height, 0)
            local flat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
            if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
            local dir = (CFrame.Angles(0, math.rad(C.Yaw + C.YawAuto), 0) * CFrame.new(flat.Unit)).Position
            local wantPos = pivot + dir * C.Dist + Vector3.new(0, 0.6, 0)

            -- mode kunci: posisi kamera diam di tempat pertama dihitung
            if C.Locked then
                C.Pos = C.Pos or wantPos
                wantPos = C.Pos
            else
                C.Pos = nil
            end

            local a = 1 - math.exp(-dt * C.Smooth)
            C.Look = C.Look and C.Look:Lerp(pivot, a) or pivot
            local pos = C.Pos and wantPos or (C.Cur and C.Cur:Lerp(wantPos, a) or wantPos)
            C.Cur = pos

            -- kamera ikut bergeser mengikuti gerakan tubuh (latar bergeser, karakter tetap)
            local camPos = pos + C.Anim
            local lookAt = C.Look + C.Anim * 0.5

            -- goyangan konstan opsional (default mati)
            C.T = C.T + (dt * C.SwaySpeed)
            local base = CFrame.lookAt(camPos, lookAt)
            cam2.CFrame = base * CFrame.new(
                math.sin(C.T) * C.Sway,
                math.cos(C.T * 0.8) * C.Sway * 0.6,
                0
            )
        end)
    end

    Gui.Destroying:Connect(cineStop)

    Inv.cinemaTab = function()
        clearContent()
        label("🎬 CINEMATIC CAM")
        label("Kamera di depan karakter; goyangan mengikuti gerakan karakter saat jalan/emote.")

        toggleButton("🎬  Cinematic Cam", function() return C.Enabled end, function()
            if C.Enabled then cineStop() else cineStart() end
        end)
        toggleButton("📌  Kunci posisi kamera (diam)", function() return C.Locked end, function()
            C.Locked = not C.Locked
            C.Pos = nil
        end)
        toggleButton("🙈  Sembunyikan UI game", function() return C.HideUI end, function()
            C.HideUI = not C.HideUI
            pcall(function()
                StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, not C.HideUI)
            end)
        end)

        -- ===== DAFTAR PEMAIN: kunci kamera ke avatar orang lain =====
        local who = (C.TargetPlayer and C.TargetPlayer.Parent == Players) and dn(C.TargetPlayer) or "Diri sendiri"
        label("🎯 Kamera mengikuti: " .. who)
        label("👥 PILIH PEMAIN YANG DIREKAM")
        local tb = textbox("Cari nama pemain (filter daftar)")
        tb.Text = C.Filter or ""
        tb.FocusLost:Connect(function()
            C.Filter = tb.Text
            Inv.cinemaTab()
        end)
        button((C.TargetPlayer == nil and "✅  " or "🧍  ") .. "Diri sendiri", function()
            cineSelect(nil)
            if not C.Enabled then cineStart() end
            Inv.cinemaTab()
        end)
        local q = (C.Filter or ""):lower()
        local any = false
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and (q == "" or pl.Name:lower():find(q, 1, true)
                or pl.DisplayName:lower():find(q, 1, true)) then
                any = true
                local csub = (C.TargetPlayer == pl) and "✅ kamera sedang mengikuti" or "tap untuk diikuti kamera"
                Inv.PlayerCard(pl, csub, function()
                    cineSelect(pl)
                    if not C.Enabled then cineStart() end
                    toast("Kamera mengikuti " .. pl.Name)
                    Inv.cinemaTab()
                end)
            end
        end
        if not any then label("Tidak ada pemain lain yang cocok.") end
        button("🔄  Refresh daftar pemain", function() Inv.cinemaTab() end)

        label("🎥 FRAMING CEPAT (untuk konten dance)")
        button("🧍  Seluruh badan", function()
            C.Dist, C.Height, C.FOV = 11, 1.2, 60
            Inv.cinemaTab()
        end)
        button("🙂  Setengah badan", function()
            C.Dist, C.Height, C.FOV = 6.5, 1.8, 60
            Inv.cinemaTab()
        end)
        button("😀  Wajah (close up)", function()
            C.Dist, C.Height, C.FOV = 3.2, 2.4, 50
            Inv.cinemaTab()
        end)

        slider("Jarak kamera", 2, 40, C.Dist, 0.5, function(v) C.Dist = v end, "%.1f")
        slider("Tinggi fokus", -2, 8, C.Height, 0.1, function(v) C.Height = v end, "%.1f")
        slider("Sudut (0 = depan, 180 = belakang)", -180, 180, C.Yaw, 5, function(v) C.Yaw = v end, "%d")
        slider("FOV", 30, 100, C.FOV, 1, function(v) C.FOV = v end, "%d")
        slider("Putar kamera otomatis (derajat/detik, 0 = mati)", -90, 90, C.Orbit, 5, function(v) C.Orbit = v end, "%d")
        slider("Ikut gerakan karakter (emote/jalan)", 0, 5, C.Follow, 0.1, function(v) C.Follow = v end, "%.1f")
        slider("Goyangan konstan (0 = mati)", 0, 1.5, C.Sway, 0.05, function(v) C.Sway = v end, "%.2f")
        slider("Kecepatan goyang", 0.5, 6, C.SwaySpeed, 0.1, function(v) C.SwaySpeed = v end, "%.1f")
        slider("Kehalusan ikut", 2, 30, C.Smooth, 1, function(v) C.Smooth = v end, "%d")

        button("↩  Preset mirip video (depan, ikut gerakan)", function()
            C.Dist, C.Height, C.Yaw, C.FOV = 9, 1.5, 0, 60
            C.Sway, C.SwaySpeed, C.Smooth, C.Follow = 0, 2, 10, 1.5
            C.Orbit, C.YawAuto = 0, 0
            Inv.cinemaTab()
        end)
        label("Free Cam otomatis mati saat Cinematic Cam menyala. Kamera hanya berubah di layarmu.")
    end
end)()

--====================================
-- SERVER: REJOIN + CARI SERVER
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local TeleportService = game:GetService("TeleportService")
    local HttpService = game:GetService("HttpService")
    local S = {Sort = "Asc", Cursor = nil, List = {}, Busy = false, Msg = "Tekan Muat daftar server.",
        JobText = "", Friends = nil, FMsg = "Tekan Muat daftar teman.", FBusy = false}

    local function httpGet(url)
        local req = (syn and syn.request) or (http and http.request) or http_request or request
        if req then
            local ok, res = pcall(req, {Url = url, Method = "GET"})
            if ok and type(res) == "table" and res.Body then return res.Body end
        end
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok then return body end
    end

    local function joinServer(id)
        toast("Pindah server...")
        local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LP) end)
        if not ok then toast("Gagal pindah: " .. tostring(err):sub(1, 60)) end
    end

    -- ID pendek ala daftar server Roblox: 4 karakter awal + "-" + 4 karakter akhir dari Job ID (contoh: a8f3-4ad9)
    local function shortId(id)
        id = tostring(id or ""):lower()
        return id:sub(1, 4) .. "-" .. id:sub(-4)
    end

    local findByShort -- didefinisikan setelah fetch

    local function rejoin()
        toast("Rejoin...")
        local ok, err = pcall(function()
            if #Players:GetPlayers() <= 1 then
                TeleportService:Teleport(game.PlaceId, LP)   -- server sepi: otomatis dapat server baru
            else
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
            end
        end)
        if not ok then toast("Gagal rejoin: " .. tostring(err):sub(1, 60)) end
    end

    local function fetch(more)
        if S.Busy then return end
        S.Busy = true
        S.Msg = "Memuat server..."
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&excludeFullGames=true&limit=100")
            :format(game.PlaceId, S.Sort)
        if more and S.Cursor then url = url .. "&cursor=" .. S.Cursor end
        local body = httpGet(url)
        local ok, data = pcall(function() return HttpService:JSONDecode(body or "") end)
        if not ok or type(data) ~= "table" or type(data.data) ~= "table" then
            S.Msg = "Gagal memuat (executor tanpa HTTP, atau kena limit). Coba lagi sebentar."
        else
            if not more then S.List = {} end
            for _, sv in ipairs(data.data) do
                if sv.id ~= game.JobId and (sv.playing or 0) < (sv.maxPlayers or 0) then
                    table.insert(S.List, sv)
                end
            end
            S.Cursor = data.nextPageCursor
            S.Msg = #S.List .. " server ditemukan."
        end
        S.Busy = false
    end

    local function refresh()
        if Inv.isActive(Inv.serverTab) then Inv.serverTab() end
    end


    -- cari server di daftar publik yang ID pendeknya cocok (maks 20 halaman)
    findByShort = function(short)
        local function scan()
            for _, sv in ipairs(S.List) do
                if shortId(sv.id) == short then return sv end
            end
        end
        local hit = scan()
        if hit then return hit end
        S.Cursor = nil
        for page = 1, 20 do
            fetch(page > 1)
            hit = scan()
            if hit then return hit end
            if not S.Cursor then break end
            task.wait(0.4)
        end
    end


    -- DAFTAR TEMAN: username semua teman di akunmu + yang online sedang main di mana
    local function loadFriends()
        if S.FBusy then return end
        S.FBusy = true
        S.FMsg = "Memuat daftar teman..."
        refresh()
        local online, offline, onlineIds = {}, {}, {}
        local okOn, res = pcall(function() return LP:GetFriendsOnline(200) end)
        if okOn and type(res) == "table" then
            for _, f in ipairs(res) do
                onlineIds[f.VisitorId] = true
                online[#online + 1] = f
            end
        end
        local okAll = pcall(function()
            local pages = Players:GetFriendsAsync(LP.UserId)
            while true do
                for _, it in ipairs(pages:GetCurrentPage()) do
                    if not onlineIds[it.Id] then offline[#offline + 1] = it.Username end
                end
                if pages.IsFinished or #offline >= 300 then break end
                pages:AdvanceToNextPageAsync()
            end
        end)
        table.sort(offline, function(a, b) return a:lower() < b:lower() end)
        S.Friends = {Online = online, Offline = offline}
        if okOn or okAll then
            S.FMsg = ("%d teman online  •  %d offline"):format(#online, #offline)
        else
            S.FMsg = "Gagal memuat teman (coba lagi sebentar)."
        end
        S.FBusy = false
        refresh()
    end

    Inv.serverTab = function()
        clearContent()
        label("🌐 SERVER")
        local status = label(S.Msg)
        status.Font = Enum.Font.Gotham
        status.TextSize = 12
        status.TextColor3 = GREY

        button("🔁  Rejoin (masuk lagi ke server ini)", rejoin)
        button("🎲  Pindah ke server acak", function()
            toast("Pindah ke server acak...")
            pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
        end)
        button("🏝  Masuk server paling sepi", function()
            task.spawn(function()
                S.Sort = "Asc"
                fetch(false)
                if S.List[1] then joinServer(S.List[1].id) else refresh() end
            end)
        end)
        button("🎉  Masuk server paling ramai (belum penuh)", function()
            task.spawn(function()
                S.Sort = "Desc"
                fetch(false)
                if S.List[1] then joinServer(S.List[1].id) else refresh() end
            end)
        end)



        label("🔑 GABUNG LEWAT ID SERVER")
        local jobBox = textbox("Tempel ID server (contoh: a8f3-4ad9)")
        jobBox.Text = S.JobText or ""
        jobBox:GetPropertyChangedSignal("Text"):Connect(function() S.JobText = jobBox.Text end)
        button("🚪  Gabung ke ID ini", function()
            local id = ((S.JobText or ""):gsub("[%s\"']", "")):lower()
            if id == "" then toast("Isi ID server dulu") return end
            if id == game.JobId:lower() or id == shortId(game.JobId) then toast("Kamu sudah ada di server ini") return end
            if #id > 12 then
                joinServer(id) -- Job ID panjang (GUID lengkap) tetap didukung
                return
            end
            if not id:match("^%x%x%x%x%-%x%x%x%x$") then toast("Format ID salah, contoh: a8f3-4ad9") return end
            task.spawn(function()
                toast("Mencari server " .. id .. "...")
                local sv = findByShort(id)
                refresh()
                if sv then joinServer(sv.id) else toast("Server " .. id .. " tidak ditemukan (mungkin penuh/sudah tutup)") end
            end)
        end)
        button("📋  Salin ID server ini", function()
            if setclipboard then
                setclipboard(shortId(game.JobId))
                toast("ID disalin: " .. shortId(game.JobId))
            else
                toast("Executor tidak mendukung salin")
            end
        end)
        local jl = label("ID server sekarang:\n" .. shortId(game.JobId))
        jl.Font = Enum.Font.Gotham
        jl.TextSize = 11
        jl.TextColor3 = GREY
        label("ID harus dari game yang sama dengan yang kamu mainkan sekarang.")

        label("👥 TEMAN DI AKUNMU")
        local fl = label(S.FMsg)
        fl.Font = Enum.Font.Gotham
        fl.TextSize = 12
        fl.TextColor3 = GREY
        button("📥  Muat daftar teman", function() task.spawn(loadFriends) end)
        if S.Friends then
            for i, f in ipairs(S.Friends.Online) do
                if i > 60 then break end
                local uname = f.UserName or f.Username or "?"
                local dname = (f.DisplayName and f.DisplayName ~= "") and f.DisplayName or uname
                local where = f.LastLocation
                if not where or where == "" then where = "Online" end
                local inGame = f.GameId and f.GameId ~= "" and f.PlaceId and f.PlaceId ~= 0
                local tag = inGame and "   →  Susul" or ""
                Inv.PlayerCard({Name = uname, DisplayName = dname, UserId = tonumber(f.VisitorId or f.UserId or f.Id) or 0}, "🟢 " .. where .. tag, function()
                    if not inGame then toast(dname .. " tidak sedang di dalam game") return end
                    if f.GameId == game.JobId then toast("Kamu sudah satu server dengan " .. dname) return end
                    toast("Menyusul " .. dname .. "...")
                    local ok, err = pcall(function()
                        TeleportService:TeleportToPlaceInstance(f.PlaceId, f.GameId, LP)
                    end)
                    if not ok then toast("Gagal: " .. tostring(err):sub(1, 60)) end
                end)
            end
            if #S.Friends.Offline > 0 then
                local shown = {}
                for i, n in ipairs(S.Friends.Offline) do
                    if i > 80 then break end
                    shown[#shown + 1] = n
                end
                local extra = #S.Friends.Offline - #shown
                local ol = label("⚫ Offline: " .. table.concat(shown, ", ")
                    .. (extra > 0 and ("  … +" .. extra .. " lainnya") or ""))
                ol.Font = Enum.Font.Gotham
                ol.TextSize = 12
                ol.TextColor3 = GREY
            end
            label("Menyusul teman hanya bisa kalau dia main di game/experience yang sama denganmu.")
        end

        label("🔎 DAFTAR SERVER")
        button("Urut: " .. (S.Sort == "Asc" and "paling sepi" or "paling ramai") .. "  (ketuk untuk ganti)", function()
            S.Sort = S.Sort == "Asc" and "Desc" or "Asc"
            refresh()
        end)
        button("📥  Muat daftar server", function()
            task.spawn(function() fetch(false) refresh() end)
        end)

        for i, sv in ipairs(S.List) do
            if i > 40 then break end
            local ping = sv.ping and (" • " .. tostring(sv.ping) .. "ms") or ""
            button(("👥 %d/%d%s  •  %s   →  Masuk"):format(sv.playing or 0, sv.maxPlayers or 0, ping, shortId(sv.id)), function()
                joinServer(sv.id)
            end)
        end
        if S.Cursor and #S.List > 0 then
            button("⬇  Muat lebih banyak server", function()
                task.spawn(function() fetch(true) refresh() end)
            end)
        end
    end
end)()

--====================================
-- TELEPORT TEMPAT
-- Cara kerja baru (lebih akurat):
--  1. Lokasi yang kamu SIMPAN = koordinat pasti (disimpan per-map/PlaceId).
--  2. Kalau belum disimpan, ketuk nama -> script mencari objek asli di map
--     dan menampilkan DAFTAR HASIL (nama asli + jarak). Kamu pilih yang benar,
--     lalu otomatis tersimpan ke slot itu, jadi berikutnya langsung pas.
--  3. Kotak CARI: ketik nama objek apa saja di map, pilih hasilnya.
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local HttpService = game:GetService("HttpService")
    -- file per-map supaya koordinat map lain tidak ikut tercampur
    local FILE = "DiiUi_TeleportSpots_" .. tostring(game.PlaceId) .. ".json"
    local MODES = {"go", "save", "del"}
    local S = {Saved = {}, Mode = 1, Msg = "Ketuk lokasi untuk teleport.", Pick = nil}
    local MAX_RESULTS = 25

    pcall(function()
        if isfile and readfile and isfile(FILE) then
            local data = HttpService:JSONDecode(readfile(FILE))
            if type(data) == "table" then S.Saved = data end
        end
    end)
    local function persist()
        pcall(function()
            if writefile then writefile(FILE, HttpService:JSONEncode(S.Saved)) end
        end)
    end

    -- kw = kata kunci nama objek di map (dipakai untuk mencari kandidat)
    local PLACES = {
        {name = "Piano Konser", kw = {"piano"}},
        {name = "Tempat Nonton", kw = {"nonton", "theater", "theatre", "cinema", "bioskop"}},
        {name = "Rumah Ayam", kw = {"ayam", "chicken", "coop"}},
        {name = "Rumah Pohon", kw = {"treehouse", "rumah pohon", "rumahpohon"}},
        {name = "Tempat Santai", kw = {"santai", "chill", "lounge"}},
        {name = "Perosotan", kw = {"perosot", "slide"}},
        {name = "Picnic", kw = {"picnic", "piknik"}},
        {name = "Api Unggun", kw = {"campfire", "bonfire", "api unggun", "apiunggun"}},
        {name = "Papan Iklan", kw = {"billboard", "iklan"}},
        {name = "Jembatan", kw = {"bridge", "jembatan"}},
        {name = "Green House", kw = {"greenhouse", "green house"}},
        {name = "Kereta Gantung", kw = {"gondola", "cable", "kereta"}},
        {name = "Hutan Studio", kw = {"studio"}},
        {name = "Taman Bermain", kw = {"playground", "taman bermain", "tamanbermain"}},
        {name = "Labirin", kw = {"labirin", "maze"}},
        {name = "Spawn 1", spawn = true},
        {name = "Spawn 2", spawn = true},
        {name = "Isolasi Diri 1", kw = {"isolasi", "isolation"}},
        {name = "Isolasi Diri 2", kw = {"isolasi", "isolation"}},
        {name = "Carriage", kw = {"carriage"}},
        {name = "Leaderboard", kw = {"leaderboard"}},
        {name = "Market Stall", kw = {"market", "stall"}},
        {name = "Booth System", kw = {"booth"}},
    }

    local function inCharacter(inst)
        local p = inst
        while p and p ~= workspace do
            if p:IsA("Model") and Players:GetPlayerFromCharacter(p) then return true end
            p = p.Parent
        end
        return false
    end

    local function myPos()
        local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        return hrp and hrp.Position
    end

    local function centerOf(inst)
        if inst:IsA("Model") then
            local ok, cf = pcall(function() return (inst:GetBoundingBox()) end)
            if ok and cf then return cf.Position end
            return inst:GetPivot().Position
        end
        return inst.Position
    end

    local function sizeOf(inst)
        if inst:IsA("Model") then
            local ok, _, size = pcall(function() return inst:GetBoundingBox() end)
            if ok and size then return size end
            return Vector3.new(4, 4, 4)
        end
        return inst.Size
    end

    -- cari kandidat; hasil diurutkan dari yang terdekat denganmu
    local function findMatches(kw, spawnOnly)
        local found, set = {}, {}
        for _, d in ipairs(workspace:GetDescendants()) do
            if spawnOnly then
                if d:IsA("SpawnLocation") then found[#found + 1] = d; set[d] = true end
            elseif d:IsA("Model") or d:IsA("BasePart") then
                local n = d.Name:lower()
                for _, k in ipairs(kw) do
                    if n:find(k, 1, true) then
                        if not inCharacter(d) then found[#found + 1] = d; set[d] = true end
                        break
                    end
                end
            end
        end
        -- buang objek yang induknya sudah masuk hasil (hindari duplikat model + isinya)
        local list = {}
        for _, d in ipairs(found) do
            local skip, p = false, d.Parent
            while p and p ~= workspace do
                if set[p] then skip = true break end
                p = p.Parent
            end
            if not skip then list[#list + 1] = d end
        end
        local me = myPos()
        local dist = {}
        for _, d in ipairs(list) do
            local ok, c = pcall(centerOf, d)
            dist[d] = (ok and me) and (c - me).Magnitude or math.huge
        end
        table.sort(list, function(a, b) return dist[a] < dist[b] end)
        while #list > MAX_RESULTS do table.remove(list) end
        return list, dist
    end

    -- titik mendarat: tepat di tengah objek, turun ke lantai di bawahnya
    local function landingFor(inst)
        local c = centerOf(inst)
        local size = sizeOf(inst)
        if inst:IsA("SpawnLocation") then return c + Vector3.new(0, size.Y / 2 + 4, 0) end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {LP.Character}
        local hit = workspace:Raycast(c + Vector3.new(0, 1, 0), Vector3.new(0, -(size.Y / 2 + 60), 0), params)
        if hit then return hit.Position + Vector3.new(0, 3.5, 0) end
        return c + Vector3.new(0, 3.5, 0)
    end

    local function teleportTo(pos)
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        char:PivotTo(CFrame.new(pos))
        hrp.AssemblyLinearVelocity = Vector3.zero
        return true
    end

    Inv.teleportTab = function()
        clearContent()
        label("🏠 TELEPORT TEMPAT")
        local status = label(S.Msg)
        status.Font = Enum.Font.Gotham
        status.TextSize = 12
        status.TextColor3 = GREY
        local function setStatus(t)
            S.Msg = t
            if status and status.Parent then status.Text = t end
        end

        local function modeText()
            local m = MODES[S.Mode]
            if m == "go" then return "Mode: 🚀 PERGI (teleport)" end
            if m == "save" then return "Mode: 💾 SIMPAN posisiku ke lokasi" end
            return "Mode: 🗑 HAPUS lokasi tersimpan"
        end
        button(modeText() .. "  (ketuk untuk ganti)", function()
            S.Mode = S.Mode % #MODES + 1
            local m = MODES[S.Mode]
            S.Msg = (m == "go" and "Ketuk lokasi untuk teleport.")
                or (m == "save" and "Berdiri di lokasi yang diinginkan, lalu ketuk namanya.")
                or "Ketuk nama lokasi untuk menghapus simpanannya."
            Inv.teleportTab()
        end)

        -- CARI BEBAS
        label("🔎 CARI OBJEK DI MAP")
        local searchBox = textbox("Ketik nama objek (mis. piano, bridge)")
        button("🔎  Cari", function()
            local q = ((searchBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()
            if q == "" then setStatus("Isi kata kunci dulu.") return end
            local list, dist = findMatches({q}, false)
            if #list == 0 then setStatus("Tidak ada objek bernama '" .. q .. "' di map.") return end
            S.Pick = {title = "Hasil cari: " .. q, list = list, dist = dist}
            S.Msg = #list .. " hasil. Pilih yang benar."
            Inv.teleportTab()
        end)

        -- HASIL KANDIDAT (pilih yang benar)
        if S.Pick then
            label("✅ " .. S.Pick.title)
            for _, m in ipairs(S.Pick.list) do
                if m.Parent then
                    local parentName = (m.Parent ~= workspace) and ("  ‹" .. m.Parent.Name .. "›") or ""
                    local d = S.Pick.dist[m]
                    local dtxt = (d and d < math.huge) and ("  •  " .. math.floor(d) .. " studs") or ""
                    button("📍 " .. m.Name .. parentName .. dtxt, function()
                        local pos = landingFor(m)
                        if teleportTo(pos) then
                            if S.Pick and S.Pick.slot then
                                -- simpan koordinat pasti (go() menambah +3 di Y, jadi kurangi 3 di sini)
                                S.Saved[S.Pick.slot] = {pos.X, pos.Y - 3, pos.Z}
                                persist()
                                setStatus("Teleport ke " .. m.Name .. " dan disimpan ke '" .. S.Pick.slot .. "'.")
                            else
                                setStatus("Teleport ke " .. m.Name)
                            end
                        else
                            setStatus("Karakter belum tersedia.")
                        end
                    end)
                end
            end
            button("✖  Tutup hasil", function()
                S.Pick = nil
                Inv.teleportTab()
            end)
        end

        local function go(entry)
            local name = entry.name
            local sv = S.Saved[name]
            if sv then
                if teleportTo(Vector3.new(sv[1], sv[2] + 3, sv[3])) then
                    setStatus("Teleport ke " .. name .. " (lokasi tersimpan)")
                end
                return
            end
            setStatus("Mencari " .. name .. " di map...")
            local list, dist = findMatches(entry.kw or {}, entry.spawn)
            if #list == 0 then
                setStatus("'" .. name .. "' tidak ketemu. Berdiri di sana, ganti mode ke SIMPAN, lalu ketuk namanya. Atau pakai kotak CARI.")
                return
            end
            S.Pick = {title = "Pilih yang benar untuk: " .. name, list = list, dist = dist, slot = name}
            S.Msg = #list .. " kandidat untuk '" .. name .. "'. Pilih yang benar (otomatis tersimpan)."
            Inv.teleportTab()
        end

        local function saveHere(name)
            local p = myPos()
            if not p then setStatus("Karakter belum tersedia.") return false end
            S.Saved[name] = {p.X, p.Y, p.Z}
            persist()
            setStatus("Lokasi '" .. name .. "' disimpan.")
            return true
        end

        label("📌 DAFTAR LOKASI")
        for i, entry in ipairs(PLACES) do
            local text = i .. ". " .. entry.name
            button((S.Saved[entry.name] and "✅ " or "📍 ") .. text, function()
                local m = MODES[S.Mode]
                if m == "save" then
                    if saveHere(entry.name) then Inv.teleportTab() end
                elseif m == "del" then
                    S.Saved[entry.name] = nil
                    persist()
                    setStatus("Simpanan '" .. entry.name .. "' dihapus.")
                    Inv.teleportTab()
                else
                    go(entry)
                end
            end)
        end

        -- lokasi buatan sendiri
        local custom = {}
        for name in pairs(S.Saved) do
            local isDefault = false
            for _, e in ipairs(PLACES) do if e.name == name then isDefault = true break end end
            if not isDefault then custom[#custom + 1] = name end
        end
        table.sort(custom)
        if #custom > 0 then label("⭐ LOKASI BUATANMU") end
        for _, name in ipairs(custom) do
            button("⭐ " .. name, function()
                local m = MODES[S.Mode]
                if m == "save" then
                    if saveHere(name) then Inv.teleportTab() end
                elseif m == "del" then
                    S.Saved[name] = nil
                    persist()
                    setStatus("Lokasi '" .. name .. "' dihapus.")
                    Inv.teleportTab()
                else
                    local sv = S.Saved[name]
                    if sv and teleportTo(Vector3.new(sv[1], sv[2] + 3, sv[3])) then
                        setStatus("Teleport ke " .. name)
                    end
                end
            end)
        end

        label("➕ TAMBAH LOKASI BARU")
        local nameBox = textbox("Nama lokasi baru")
        button("💾  Simpan posisiku sebagai lokasi baru", function()
            local name = ((nameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
            if name == "" then setStatus("Isi nama lokasinya dulu.") return end
            if saveHere(name) then Inv.teleportTab() end
        end)
        button("🗑  Hapus semua lokasi tersimpan", function()
            S.Saved = {}
            persist()
            S.Msg = "Semua lokasi tersimpan dihapus."
            Inv.teleportTab()
        end)
    end
end)()

--====================================
-- TORNADO SPIN (karakter berputar + efek debu pusaran)
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local T = {On = false, Speed = 3000, Particles = true, Lift = true, LiftSpeed = 40, MaxH = 80,
        StartY = 0, Conn = nil, Emitter = nil, OldAuto = nil}

    local function stopTornado()
        T.On = false
        if T.Conn then T.Conn:Disconnect() T.Conn = nil end
        if T.Emitter then pcall(function() T.Emitter:Destroy() end) T.Emitter = nil end
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum and T.OldAuto ~= nil then hum.AutoRotate = T.OldAuto end
        T.OldAuto = nil
    end

    local function startTornado()
        stopTornado()
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp) then toast("Karakter belum tersedia") return end
        T.On = true
        T.StartY = hrp.Position.Y
        T.OldAuto = hum.AutoRotate
        hum.AutoRotate = false

        if T.Particles then
            local e = Instance.new("ParticleEmitter")
            e.Texture = "rbxasset://textures/particles/smoke_main.dds"
            e.Color = ColorSequence.new(Color3.fromRGB(200, 200, 210))
            e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 7)})
            e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1)})
            e.Lifetime = NumberRange.new(0.8, 1.4)
            e.Rate = 60
            e.Speed = NumberRange.new(10, 16)
            e.SpreadAngle = Vector2.new(25, 25)
            e.EmissionDirection = Enum.NormalId.Top
            e.Rotation = NumberRange.new(0, 360)
            e.RotSpeed = NumberRange.new(-180, 180)
            e.LightInfluence = 0.5
            e.Parent = hrp
            T.Emitter = e
        end

        T.Conn = RunService.RenderStepped:Connect(function(dt)
            local c = LP.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if not r then return end
            r.CFrame = r.CFrame * CFrame.Angles(0, math.rad(T.Speed * math.min(dt, 0.05)), 0)
            if T.Lift then
                -- terangkat ke atas seperti baling-baling; sampai tinggi maksimal lalu melayang diam
                local v = r.AssemblyLinearVelocity
                local targetY = T.StartY + T.MaxH
                local up
                if r.Position.Y < targetY - 1 then
                    up = T.LiftSpeed
                else
                    up = math.clamp((targetY - r.Position.Y) * 10, -20, 20)
                end
                r.AssemblyLinearVelocity = Vector3.new(v.X, up, v.Z)
            end
        end)
    end

    LP.CharacterAdded:Connect(function() if T.On then stopTornado() end end)
    Gui.Destroying:Connect(stopTornado)

    Inv.tornadoSection = function()
        label("🌪 TORNADO SPIN")
        label("Karakter berputar SUPER kencang sambil terangkat ke atas, dengan efek debu pusaran. Hanya untuk dirimu sendiri.")
        toggleButton("🌪  Tornado Spin", function() return T.On end, function()
            if T.On then stopTornado() else startTornado() end
        end)
        slider("Kecepatan putar (derajat/detik)", 60, 10000, T.Speed, 50, function(v) T.Speed = v end, "%d")
        toggleButton("⬆  Terangkat ke atas", function() return T.Lift end, function()
            T.Lift = not T.Lift
            if T.On and T.Lift then T.StartY = (LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
                and LP.Character.HumanoidRootPart.Position.Y) or T.StartY end
        end)
        slider("Kecepatan naik", 5, 150, T.LiftSpeed, 1, function(v) T.LiftSpeed = v end, "%d")
        slider("Tinggi maksimal (stud)", 10, 500, T.MaxH, 5, function(v) T.MaxH = v end, "%d")
        button("Preset Normal (360)", function() T.Speed = 360 Inv.movementTab() end)
        button("Preset Super (3000)", function() T.Speed = 3000 Inv.movementTab() end)
        button("Preset Ekstrem (8000)", function() T.Speed = 8000 Inv.movementTab() end)
        toggleButton("💨  Efek debu pusaran", function() return T.Particles end, function()
            T.Particles = not T.Particles
            if T.On then startTornado() end
        end)
    end
end)()



--====================================
-- SHIFT LOCK (karakter menghadap arah kamera + kamera geser ke bahu)
-- Hanya berlaku di layarmu. Tidak aktif saat Free Cam / Fly / Tempel / duduk.
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local SL = {On = false, Offset = 1.75, Cur = 0, Conn = nil}
    local touchOnly = UIS.TouchEnabled and not UIS.MouseEnabled

    local function stopSL()
        SL.On = false
        if SL.Conn then SL.Conn:Disconnect() SL.Conn = nil end
        local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.AutoRotate = true
            hum.CameraOffset = Vector3.zero
        end
        SL.Cur = 0
        pcall(function() UIS.MouseBehavior = Enum.MouseBehavior.Default end)
    end

    local function startSL()
        stopSL()
        SL.On = true
        SL.Conn = RunService.RenderStepped:Connect(function(dt)
            local c = LP.Character
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            local r = c and c:FindFirstChild("HumanoidRootPart")
            local cam = workspace.CurrentCamera
            if not (hum and r and cam) or hum.Health <= 0 then return end
            if freeCam.Enabled then return end

            -- kursor terkunci di tengah (PC) hanya saat menu DiiUi tertutup
            local menuOpen = Main.Visible and Gui.Enabled
            if not touchOnly and not menuOpen then
                UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
            elseif UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then
                UIS.MouseBehavior = Enum.MouseBehavior.Default
            end

            SL.Cur = SL.Cur + (SL.Offset - SL.Cur) * math.clamp(dt * 12, 0, 1)
            hum.CameraOffset = Vector3.new(SL.Cur, 0, 0)

            if hum.Sit or Fly.Enabled or Tempel.Target then return end
            hum.AutoRotate = false
            local look = cam.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude < 0.05 then return end
            r.CFrame = CFrame.lookAt(r.Position, r.Position + flat.Unit)
        end)
        toast("Shift Lock ON")
    end

    Gui.Destroying:Connect(stopSL)

    Inv.shiftLockTab = function()
        clearContent()
        label("🔒 SHIFT LOCK")
        label("Karakter selalu menghadap arah kamera dan kamera sedikit bergeser ke bahu, seperti Shift Lock bawaan Roblox.")
        toggleButton("🔒  Shift Lock", function() return SL.On end, function()
            if SL.On then stopSL() toast("Shift Lock OFF") else startSL() end
        end)
        slider("Geser kamera (+ kanan / - kiri)", -4, 4, SL.Offset, 0.25, function(v) SL.Offset = v end, "%.2f")
        label("PC: kursor terkunci di tengah saat menu DiiUi ditutup (tekan M), dan bebas lagi saat menu dibuka. "
            .. "HP: karakter ikut menghadap arah kamera.")
    end
end)()

--====================================
-- GRAVITY 0 (melayang) — hanya di klienmu
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local G = {On = false, Value = 0, Orig = nil, Conn = nil}

    local function applyG()
        pcall(function() workspace.Gravity = G.Value end)
    end

    local function stopG()
        G.On = false
        if G.Conn then G.Conn:Disconnect() G.Conn = nil end
        pcall(function() workspace.Gravity = G.Orig or 196.2 end)
        G.Orig = nil
    end

    local function startG()
        if G.On then return end
        G.Orig = workspace.Gravity
        G.On = true
        applyG()
        G.Conn = RunService.Heartbeat:Connect(function()
            if workspace.Gravity ~= G.Value then applyG() end
        end)
    end

    Gui.Destroying:Connect(function() if G.On then stopG() end end)

    Inv.gravitySection = function()
        label("🪐 GRAVITY")
        toggleButton("🪐  Gravity 0 (melayang)", function() return G.On end, function()
            if G.On then stopG() else startG() end
        end)
        slider("Nilai gravity (0 = melayang)", 0, 196.2, G.Value, 0.1, function(v) G.Value = v end, "%.1f")
        label("Gravity 0: lompat = terus melayang naik. Matikan tombolnya untuk kembali normal.")
    end
end)()

--====================================
-- MENU GABUNGAN: Fly, NoClip, Speed & Jump, Tornado Spin
--====================================
Inv.movementTab = function()
    clearContent()
    flySection()
    Inv.gravitySection()
    moveSection()
    Inv.tornadoSection()
end

--====================================
-- ANTI AFK & MIC GUARD (kode terbuka, bisa dibaca semua)
--  - Anti AFK : mencegah dikick karena idle 20 menit.
--  - Anti VC Ban tidak ada: ban voice chat ditentukan server Roblox.
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local VirtualUser = game:GetService("VirtualUser")
    local A = {AFK = false}

    LP.Idled:Connect(function()
        if not A.AFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)

    -- MIC GUARD: paksa mikrofon tetap mati (client-side, benar-benar berfungsi
    -- di game yang memakai AudioDeviceInput). Ini mengurangi risiko dilaporkan
    -- karena voice chat, tapi BUKAN pencegah ban dari server Roblox.
    A.Mic = false
    A.MicCount = 0
    local micConns = {}
    local function guardInput(inp)
        if not inp:IsA("AudioDeviceInput") or micConns[inp] then return end
        micConns[inp] = inp:GetPropertyChangedSignal("Muted"):Connect(function()
            if A.Mic and not inp.Muted then inp.Muted = true end
        end)
        A.MicCount = A.MicCount + 1
        if A.Mic then inp.Muted = true end
    end
    local function scanMic()
        for _, d in ipairs(LP:GetDescendants()) do guardInput(d) end
    end
    LP.DescendantAdded:Connect(guardInput)
    scanMic()

    Inv.antiTab = function()
        clearContent()
        label("🛡 ANTI AFK & MIC GUARD")
        local info = label("Anti AFK: cegah kick karena idle 20 menit.")
        info.Font = Enum.Font.Gotham
        info.TextSize = 12
        info.TextColor3 = GREY

        toggleButton("Anti AFK", function() return A.AFK end, function()
            A.AFK = not A.AFK
        end)

        local micMsg
        toggleButton("Mic Guard (mic dipaksa mati)", function() return A.Mic end, function()
            A.Mic = not A.Mic
            scanMic()
            if A.Mic then
                for inp in pairs(micConns) do if inp.Parent then inp.Muted = true end end
            end
            if micMsg then
                micMsg.Text = A.MicCount > 0
                    and ("Mic Guard menjaga " .. A.MicCount .. " input mikrofon.")
                    or "Tidak ada input mikrofon terdeteksi (game ini mungkin tanpa voice chat)."
            end
        end)
        micMsg = label("Mengurangi risiko dilaporkan lewat voice. Tidak mencegah ban dari server Roblox.")
        micMsg.Font = Enum.Font.Gotham
        micMsg.TextSize = 12
        micMsg.TextColor3 = GREY
    end
end)()

--====================================
-- MUSIK (playlist + share ID, mirip pemutar lagu)
-- Catatan: suara diputar lokal, hanya kamu yang dengar. "Share" = bagikan
-- ID/playlist lewat clipboard atau chat, lalu temanmu memutar di menunya.
-- Banyak audio Roblox kini privat; hanya audio publik yang bisa diputar.
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    --[[ =====================================================================
         DAFTAR LAGU BAWAAN  (ISI DI SINI)
         Semua pengguna script otomatis dapat lagu-lagu ini di menu Musik.
         Format tiap baris:   {"Judul Lagu", "ID_AUDIO"},   (ID pakai tanda kutip)
         Contoh (hapus tanda -- di depan untuk mengaktifkan):
             -- {"Nama Lagu Pertama", "1234567890"},
             -- {"Nama Lagu Kedua", "9876543210"},
         Tambah baris baru di bawah garis ini, jangan lupa koma di akhir.
         Pastikan audionya PUBLIK, kalau privat tidak akan bunyi.
       ===================================================================== ]]
    local DEFAULT_SONGS = {
        -- TAMBAH LAGU DI BAWAH INI --------------------------------------
        {"About You", "74244279298033"},
        {"No One Noticed", "135609653444873"},
        ------------------------------------------------------------------
    }

    local HttpService = game:GetService("HttpService")
    local SoundService = game:GetService("SoundService")
    local TextChatService = game:GetService("TextChatService")
    local FILE = "DiiUi_Playlist.json"
    local M = {User = {}, Index = 0, Loop = false, Shuffle = false, Volume = 0.5, Msg = "Tambah lagu lewat ID audio.", Status = nil, Token = 0}

    pcall(function()
        if isfile and readfile and isfile(FILE) then
            local d = HttpService:JSONDecode(readfile(FILE))
            if type(d) == "table" then M.User = d end
        end
    end)
    local function persist()
        pcall(function()
            if writefile then writefile(FILE, HttpService:JSONEncode(M.User)) end
        end)
    end


    -- gabungan: lagu bawaan (DEFAULT_SONGS) + lagu tambahan pengguna
    local function all()
        local out, seen = {}, {}
        for _, s in ipairs(DEFAULT_SONGS) do
            local raw = s[2]
            local id
            if type(raw) == "number" then
                id = string.format("%.0f", raw)
            else
                id = tostring(raw or ""):match("%d+")
            end
            if id and not seen[id] then
                seen[id] = true
                out[#out + 1] = {name = tostring(s[1] or ("Lagu " .. id)), id = id, default = true}
            end
        end
        for _, s in ipairs(M.User) do
            if not seen[s.id] then
                seen[s.id] = true
                out[#out + 1] = s
            end
        end
        return out
    end

    local sound = Instance.new("Sound")
    sound.Name = "DiiUiMusic"
    sound.Volume = M.Volume
    sound.Parent = SoundService

    local function parseId(text)
        return tostring(text or ""):match("%d+")
    end
    local function current()
        return all()[M.Index]
    end
    local function fmtTime(t)
        t = math.max(0, math.floor(t or 0))
        return string.format("%d:%02d", t // 60, t % 60)
    end

    local function setMsg(t)
        M.Msg = t
    end

    local function play(i)
        local song = all()[i]
        if not song then return end
        M.Index = i
        M.Token = M.Token + 1
        local token = M.Token
        sound:Stop()
        sound.SoundId = "rbxassetid://" .. song.id
        sound.Looped = M.Loop
        sound:Play()
        setMsg("Memuat: " .. song.name)
        task.delay(4, function()
            if token == M.Token and not sound.IsLoaded then
                setMsg("Gagal memuat '" .. song.name .. "' (audio privat / ID salah). Coba lagu lain.")
            end
        end)
    end

    local function nextSong()
        local n = #all()
        if n == 0 then return end
        local i
        if M.Shuffle and n > 1 then
            repeat i = math.random(n) until i ~= M.Index
        else
            i = (M.Index % n) + 1
        end
        play(i)
    end
    local function prevSong()
        local n = #all()
        if n == 0 then return end
        play(((M.Index - 2) % n) + 1)
    end

    sound.Ended:Connect(function()
        if not sound.Looped then nextSong() end
    end)

    -- update teks status tiap 0,5 detik
    task.spawn(function()
        while true do
            task.wait(0.5)
            local lbl = M.Status
            if lbl and lbl.Parent then
                local song = current()
                if song and sound.IsPlaying then
                    lbl.Text = "▶ " .. song.name .. "  " .. fmtTime(sound.TimePosition) .. " / " .. fmtTime(sound.TimeLength)
                elseif song and sound.IsPaused then
                    lbl.Text = "⏸ " .. song.name .. "  " .. fmtTime(sound.TimePosition)
                else
                    lbl.Text = M.Msg
                end
            end
        end
    end)

    local function copy(text, okMsg)
        if setclipboard then
            setclipboard(text)
            setMsg(okMsg)
        else
            setMsg("Executor tidak mendukung clipboard.")
        end
    end

    local function sendChat(text)
        local ok = pcall(function()
            local ch = TextChatService:FindFirstChild("TextChannels")
            local general = ch and ch:FindFirstChild("RBXGeneral")
            if general then
                general:SendAsync(text)
            else
                game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(text, "All")
            end
        end)
        setMsg(ok and "Terkirim ke chat." or "Gagal kirim ke chat.")
    end

    local function addSong(name, id)
        for _, s in ipairs(all()) do
            if s.id == id then return false end
        end
        M.User[#M.User + 1] = {name = name, id = id}
        return true
    end

    Inv.musicTab = function()
        clearContent()
        label("🎵 MUSIK")
        local st = label(M.Msg)
        st.Font = Enum.Font.Gotham
        st.TextSize = 12
        st.TextColor3 = GREY
        M.Status = st

        local ver = label("Musik v2 • bawaan: " .. #DEFAULT_SONGS .. " lagu • tambahan: " .. #M.User .. " lagu")
        ver.Font = Enum.Font.Gotham
        ver.TextSize = 11
        ver.TextColor3 = GREY

        button("⏮  Sebelumnya", function() prevSong() end)
        button("⏯  Putar / Jeda", function()
            if sound.IsPlaying then
                sound:Pause()
            elseif sound.IsPaused then
                sound:Resume()
            elseif current() then
                play(M.Index)
            elseif #all() > 0 then
                play(1)
            else
                setMsg("Playlist kosong. Tambah lagu dulu.")
            end
        end)
        button("⏭  Berikutnya", function() nextSong() end)
        button("⏹  Stop", function()
            M.Token = M.Token + 1
            sound:Stop()
            setMsg("Dihentikan.")
        end)

        slider("Volume", 0, 100, math.floor(M.Volume * 100), 1, function(v)
            M.Volume = v / 100
            sound.Volume = M.Volume
        end)
        toggleButton("Ulangi lagu ini", function() return M.Loop end, function()
            M.Loop = not M.Loop
            sound.Looped = M.Loop
        end)
        toggleButton("Acak (shuffle)", function() return M.Shuffle end, function()
            M.Shuffle = not M.Shuffle
        end)

        label("➕ TAMBAH LAGU")
        local nameBox = textbox("Judul lagu")
        local idBox = textbox("ID audio (angka atau rbxassetid://...)")
        button("➕  Tambah ke playlist", function()
            local id = parseId(idBox.Text)
            local name = ((nameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
            if not id then setMsg("ID audio tidak valid.") return end
            if name == "" then name = "Lagu " .. id end
            if addSong(name, id) then
                persist()
                setMsg("Ditambahkan: " .. name)
                Inv.musicTab()
            else
                setMsg("Lagu dengan ID itu sudah ada.")
            end
        end)

        label("📥 IMPOR PLAYLIST")
        local importBox = textbox("Tempel: Judul|ID;Judul|ID;...")
        button("📥  Impor", function()
            local added = 0
            for entry in tostring(importBox.Text or ""):gmatch("[^;\n]+") do
                local name, id = entry:match("^%s*(.-)%s*|%s*(%d+)%s*$")
                if not id then
                    id = parseId(entry)
                    name = id and ("Lagu " .. id)
                end
                if id and addSong(name ~= "" and name or ("Lagu " .. id), id) then added = added + 1 end
            end
            if added > 0 then
                persist()
                setMsg(added .. " lagu diimpor.")
                Inv.musicTab()
            else
                setMsg("Tidak ada lagu valid / semua sudah ada.")
            end
        end)

        label("📤 BAGIKAN")
        button("📋  Salin lagu yang diputar", function()
            local s = current()
            if not s then setMsg("Belum ada lagu yang dipilih.") return end
            copy(s.name .. "|" .. s.id, "Disalin: " .. s.name .. "|" .. s.id)
        end)
        button("📋  Salin seluruh playlist", function()
            local list = all()
            if #list == 0 then setMsg("Playlist kosong.") return end
            local parts = {}
            for _, s in ipairs(list) do parts[#parts + 1] = s.name:gsub("[|;]", " ") .. "|" .. s.id end
            copy(table.concat(parts, ";"), "Playlist (" .. #list .. " lagu) disalin.")
        end)
        button("💬  Kirim lagu yang diputar ke chat", function()
            local s = current()
            if not s then setMsg("Belum ada lagu yang dipilih.") return end
            sendChat("🎵 " .. s.name .. " | ID: " .. s.id)
        end)

        local list = all()
        label("📜 PLAYLIST (" .. #list .. ")")
        for i, s in ipairs(list) do
            button((i == M.Index and "▶ " or (s.default and "⭐ " or "🎵 ")) .. s.name, function() play(i) end)
            if not s.default then
                button("🗑  Hapus: " .. s.name, function()
                    for k, u in ipairs(M.User) do
                        if u.id == s.id then table.remove(M.User, k) break end
                    end
                    if M.Index == i then
                        M.Token = M.Token + 1
                        sound:Stop()
                    end
                    M.Index = 0
                    persist()
                    Inv.musicTab()
                end)
            end
        end
    end
end)()

--====================================
-- FLING
--  Memutar karaktermu dengan kecepatan tinggi lalu menempel ke target
--  sampai target terlempar. Posisimu otomatis dikembalikan setelah selesai.
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local RunService = game:GetService("RunService")
    local F = {Busy = false, Stop = false}

    local function flingPlayer(target)
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local tchar = target.Character
        local thrp = tchar and tchar:FindFirstChild("HumanoidRootPart")
        local thum = tchar and tchar:FindFirstChildOfClass("Humanoid")
        if not (hrp and hum and thrp and thum) then return false end

        local cam = workspace.CurrentCamera
        local origin = hrp.CFrame
        local head = tchar:FindFirstChild("Head")
        if head then cam.CameraSubject = head end

        local spin = Instance.new("BodyAngularVelocity")
        spin.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        spin.AngularVelocity = Vector3.new(0, 1e5, 0)
        spin.P = math.huge
        spin.Parent = hrp

        local flung = false
        local t0 = tick()
        while tick() - t0 < 2.5 and not F.Stop do
            if not (thrp.Parent and hrp.Parent and thum.Health > 0) then break end
            if thrp.AssemblyLinearVelocity.Magnitude > 300 or thrp.Position.Y < workspace.FallenPartsDestroyHeight + 50 then
                flung = true
                break
            end
            local lead = thum.MoveDirection * math.clamp(thrp.AssemblyLinearVelocity.Magnitude / 12, 0, 6)
            hrp.CFrame = CFrame.new(thrp.Position + lead)
            hrp.AssemblyLinearVelocity = Vector3.new(5e4, 5e4, 5e4)
            RunService.Heartbeat:Wait()
        end

        spin:Destroy()
        -- kembalikan diri sendiri dengan aman (reset kecepatan beberapa frame)
        for _ = 1, 12 do
            if not hrp.Parent then break end
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = origin
            RunService.Heartbeat:Wait()
        end
        cam.CameraSubject = hum
        return flung
    end

    Inv.flingTab = function()
        clearContent()
        label("💥 FLING")
        local status = label("Pilih pemain untuk di-fling.")
        status.Font = Enum.Font.Gotham
        status.TextSize = 12
        status.TextColor3 = GREY
        local function say(t)
            if status and status.Parent then status.Text = t end
        end

        local function run(list)
            if F.Busy then say("Masih memproses, tunggu atau tekan Stop.") return end
            F.Busy, F.Stop = true, false
            task.spawn(function()
                for _, plr in ipairs(list) do
                    if F.Stop then break end
                    say("Fling: " .. plr.DisplayName .. "...")
                    local ok = flingPlayer(plr)
                    say(ok and ("Berhasil melempar " .. plr.DisplayName) or ("Gagal / target terlalu kuat: " .. plr.DisplayName))
                    task.wait(0.4)
                end
                F.Busy = false
                if F.Stop then say("Dihentikan.") end
            end)
        end

        button("⏹  Stop", function()
            F.Stop = true
        end)
        button("🔄  Refresh daftar pemain", function() Inv.flingTab() end)
        button("💥  Fling semua pemain", function()
            local list = {}
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP then list[#list + 1] = p end
            end
            if #list == 0 then say("Tidak ada pemain lain.") return end
            run(list)
        end)

        label("👥 PILIH PEMAIN")
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                Inv.PlayerCard(p, "💥 tap untuk fling", function()
                    run({p})
                end)
            end
        end
    end
end)()

--====================================
-- TAMBAHAN V3.8: CARRY, JALAN DI ATAS AIR, TARGET (chat / emote / cek akun)
-- (menu Teleport Void sudah dihapus)
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local HttpService = game:GetService("HttpService")
    local TextChatService = game:GetService("TextChatService")
    local Tempel, toast, dn = Inv.Tempel, Inv.toast, Inv.dn

    local function setSmall(l)
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
        l.TextColor3 = GREY
        return l
    end

    ------------------------------------------------
    -- 🌊 JALAN DI ATAS AIR (client-side)
    ------------------------------------------------
    local Water = {On = false, Conn = nil, Part = nil}
    local function setWater(on)
        Water.On = on
        if Water.Conn then Water.Conn:Disconnect() Water.Conn = nil end
        if Water.Part then Water.Part:Destroy() Water.Part = nil end
        if not on then return end
        local part = Instance.new("Part")
        part.Name = "DiiUiWaterWalk"
        part.Anchored = true
        part.CanCollide = true
        part.Transparency = 1
        part.Size = Vector3.new(14, 1, 14)
        part.CFrame = CFrame.new(0, -5000, 0)
        part.Parent = workspace
        Water.Part = part
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = false
        Water.Conn = RunService.Heartbeat:Connect(function()
            local char = LP.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            params.FilterDescendantsInstances = {char, part}
            local res = workspace:Raycast(hrp.Position + Vector3.new(0, 3, 0), Vector3.new(0, -40, 0), params)
            if res and res.Material == Enum.Material.Water then
                part.CFrame = CFrame.new(hrp.Position.X, res.Position.Y - 0.5, hrp.Position.Z)
            else
                part.CFrame = CFrame.new(0, -5000, 0)
            end
        end)
    end

    Inv.waterTab = function()
        clearContent()
        label("🌊 JALAN DI ATAS AIR")
        button(Water.On and "Jalan di Air: ON ✅  (tap untuk matikan)" or "Jalan di Air: OFF  (tap untuk aktifkan)", function()
            setWater(not Water.On)
            Inv.waterTab()
        end)
        setSmall(label("Membuat pijakan tak terlihat di permukaan air Terrain (client-side). Air berupa Part biasa tidak diubah."))
    end

    ------------------------------------------------
    -- 🎯 TARGET: chat / emote / cek akun
    ------------------------------------------------
    local T = {
        Player = nil,
        ChatOn = false, ChatConn = nil, LastMsg = "", LastAt = 0,
        EmoteOn = false, EmoteToken = 0, Mine = nil, CurId = nil,
    }

    local function sendChat(msg)
        if os.clock() - T.LastAt < 0.4 then return end
        T.LastAt = os.clock()
        if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
            local chans = TextChatService:FindFirstChild("TextChannels")
            local ch = chans and (chans:FindFirstChild("RBXGeneral") or chans:FindFirstChildWhichIsA("TextChannel"))
            if ch then pcall(function() ch:SendAsync(msg) end) return end
        end
        local ev = game:GetService("ReplicatedStorage"):FindFirstChild("DefaultChatSystemChatEvents")
        local say = ev and ev:FindFirstChild("SayMessageRequest")
        if say then pcall(function() say:FireServer(msg, "All") end) end
    end

    local function stopChat()
        T.ChatOn = false
        if T.ChatConn then T.ChatConn:Disconnect() T.ChatConn = nil end
    end
    local function startChat()
        stopChat()
        local p = T.Player
        if not p then return end
        T.ChatOn = true
        if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
            T.ChatConn = TextChatService.MessageReceived:Connect(function(m)
                local src = m.TextSource
                if src and src.UserId == p.UserId and m.Text and m.Text ~= "" then
                    sendChat(m.Text)
                end
            end)
        else
            T.ChatConn = p.Chatted:Connect(function(msg) sendChat(msg) end)
        end
    end

    local function stopEmote()
        T.EmoteOn = false
        T.EmoteToken = T.EmoteToken + (1)
        if T.Mine then pcall(function() T.Mine:Stop() end) T.Mine = nil end
        T.CurId = nil
    end
    local function isEmoteTrack(tr)
        if not (tr and tr.Animation and tr.IsPlaying) then return false end
        local pr = tr.Priority
        if pr ~= Enum.AnimationPriority.Action and pr ~= Enum.AnimationPriority.Action2
        and pr ~= Enum.AnimationPriority.Action3 and pr ~= Enum.AnimationPriority.Action4 then
            return false
        end
        if tostring(tr.Animation.Name):lower():find("tool") then return false end
        return tr.Animation.AnimationId ~= ""
    end
    local function startEmote()
        stopEmote()
        local p = T.Player
        if not p then return end
        T.EmoteOn = true
        local token = T.EmoteToken
        task.spawn(function()
            while T.EmoteOn and T.EmoteToken == token do
                if not (p.Parent == Players) then stopEmote() break end
                local tHum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
                local tAnim = tHum and tHum:FindFirstChildOfClass("Animator")
                local myHum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
                if tAnim and myHum then
                    local myAnim = myHum:FindFirstChildOfClass("Animator") or Instance.new("Animator", myHum)
                    local found
                    for _, tr in ipairs(tAnim:GetPlayingAnimationTracks()) do
                        if isEmoteTrack(tr) then found = tr break end
                    end
                    if found then
                        local id = found.Animation.AnimationId
                        if id ~= T.CurId or not T.Mine then
                            if T.Mine then pcall(function() T.Mine:Stop() end) end
                            local a = Instance.new("Animation")
                            a.AnimationId = id
                            local ok, tr = pcall(function() return myAnim:LoadAnimation(a) end)
                            if ok and tr then
                                tr.Priority = Enum.AnimationPriority.Action4
                                tr.Looped = found.Looped
                                tr:Play()
                                tr.TimePosition = found.TimePosition
                                T.Mine, T.CurId = tr, id
                            end
                        elseif T.Mine and math.abs(T.Mine.TimePosition - found.TimePosition) > 0.35 then
                            T.Mine.TimePosition = found.TimePosition
                        end
                    elseif T.Mine then
                        pcall(function() T.Mine:Stop() end)
                        T.Mine, T.CurId = nil, nil
                    end
                end
                task.wait(0.15)
            end
        end)
    end

    Inv.targetTab = function()
        clearContent()
        label("🎯 TARGET")
        local p = T.Player
        if p and p.Parent ~= Players then
            stopChat() stopEmote() T.Player = nil p = nil
            if Inv.TI then Inv.TI.setPlayer(nil) end
        end
        setSmall(label(p and ("Target: " .. dn(p)) or "Pilih username target dari daftar server:"))

        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP then
                local sel = (pl == p)
                Inv.PlayerCard(pl, sel and "✅ target dipilih" or "tap untuk pilih sebagai target", function()
                    if T.Player ~= pl then
                        stopChat() stopEmote()
                        T.Player = pl
                        if Inv.TI then Inv.TI.setPlayer(pl) end
                    end
                    Inv.targetTab()
                end)
            end
        end
        button("🔄  Refresh daftar", Inv.targetTab)
        if not p then return end

        label("💬 THRU CHAT TARGET")
        button(T.ChatOn and "Ikuti chat target: ON ✅  (tap matikan)" or "Ikuti chat target: OFF  (tap aktifkan)", function()
            if T.ChatOn then stopChat() else startChat() end
            Inv.targetTab()
        end)
        setSmall(label("Setiap target mengetik, kamu otomatis mengirim kalimat yang sama."))

        label("🎭 EMOTE TARGET")
        button(T.EmoteOn and "Tiru emote target: ON ✅  (tap matikan)" or "Tiru emote target: OFF  (tap aktifkan)", function()
            if T.EmoteOn then stopEmote() else startEmote() end
            Inv.targetTab()
        end)
        setSmall(label("Saat target memainkan emote, karaktermu memainkan emote yang sama."))

        label("🔎 INFO & CEK TARGET")
        Inv.TI.section(p)
    end

    Players.PlayerRemoving:Connect(function(pl)
        if T.Player == pl then
            stopChat() stopEmote() T.Player = nil
            if Inv.TI then Inv.TI.setPlayer(nil) end
        end
    end)
end)()



--====================================
-- TARGET INFO: ESP target, Panel info (akun/karakter/lokasi), Outfit tersimpan (thumbnail),
-- Item / Gamepass yang dimiliki target di game ini
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local HttpService = game:GetService("HttpService")
    local MarketplaceService = game:GetService("MarketplaceService")
    local toast = Inv.toast
    local CYAN = Color3.fromRGB(70, 230, 210)
    local GREEN = Color3.fromRGB(110, 255, 160)
    local RED = Color3.fromRGB(255, 90, 90)

    local TI = {}
    Inv.TI = TI
    local V = {}     -- tampilan yang sedang terbuka: V.info / V.outfit / V.items / V.esp
    local cur = nil  -- target aktif

    ------------------------------------------------
    -- util
    ------------------------------------------------
    local function corner(o, r)
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, r or 8)
        c.Parent = o
        return c
    end

    local function copy(s)
        local f = setclipboard or toclipboard or (syn and syn.write_clipboard)
        if f then
            pcall(f, tostring(s))
            toast("Disalin: " .. tostring(s):sub(1, 40))
        else
            toast("Executor tidak mendukung clipboard")
        end
    end

    local function httpGetRaw(url)
        local req = (syn and syn.request) or http_request or request or (http and http.request)
        if req then
            local ok, res = pcall(req, {Url = url, Method = "GET"})
            if ok and res then
                if res.StatusCode and res.StatusCode ~= 200 then return nil, "HTTP " .. tostring(res.StatusCode) end
                return res.Body
            end
            return nil, "request gagal"
        end
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok and body then return body end
        return nil, "executor tidak punya fungsi request"
    end

    local function httpGetJson(url)
        local body, err = httpGetRaw(url)
        if not body then return nil, err end
        local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
        if not ok then return nil, "respon tidak valid" end
        return data
    end

    local function ageText(days)
        local y = math.floor(days / 365)
        local m = math.floor((days % 365) / 30)
        return string.format("%d hari (±%d thn %d bln)", days, y, m)
    end

    local function closeView(k)
        local v = V[k]
        if v then
            V[k] = nil
            pcall(v.close)
        end
    end

    ------------------------------------------------
    -- komponen UI panel melayang (bisa digeser, minimize, tutup)
    ------------------------------------------------
    local function makePanel(title, w, h, x, y, onClose, withSub)
        local vs = Gui.AbsoluteSize
        x = math.clamp(x, 0, math.max(0, vs.X - w))
        y = math.clamp(y, 0, math.max(0, vs.Y - h))

        local f = Instance.new("Frame")
        f.Name = "DiiUiTargetPanel"
        f.Size = UDim2.fromOffset(w, h)
        f.Position = UDim2.fromOffset(x, y)
        f.BackgroundColor3 = DARK
        f.BackgroundTransparency = 0.04
        f.BorderSizePixel = 0
        f.Active = true
        f.Parent = Gui
        corner(f, 10)
        local st = Instance.new("UIStroke")
        st.Color = PURPLE
        st.Thickness = 1.5
        st.Parent = f

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, 0, 0, 30)
        bar.BackgroundColor3 = PANEL
        bar.BorderSizePixel = 0
        bar.Parent = f
        corner(bar, 10)

        local ttl = Instance.new("TextLabel")
        ttl.BackgroundTransparency = 1
        ttl.Size = UDim2.new(1, -66, 1, 0)
        ttl.Position = UDim2.fromOffset(10, 0)
        ttl.Text = title
        ttl.TextColor3 = WHITE
        ttl.Font = Enum.Font.GothamBold
        ttl.TextSize = 14
        ttl.TextXAlignment = Enum.TextXAlignment.Left
        ttl.TextTruncate = Enum.TextTruncate.AtEnd
        ttl.Parent = bar

        local minB = Instance.new("TextButton")
        minB.Size = UDim2.fromOffset(22, 22)
        minB.Position = UDim2.new(1, -52, 0, 4)
        minB.BackgroundColor3 = Color3.fromRGB(70, 60, 100)
        minB.Text = "-"
        minB.TextColor3 = WHITE
        minB.Font = Enum.Font.GothamBold
        minB.TextSize = 14
        minB.Parent = bar
        corner(minB, 11)

        local xB = Instance.new("TextButton")
        xB.Size = UDim2.fromOffset(22, 22)
        xB.Position = UDim2.new(1, -26, 0, 4)
        xB.BackgroundColor3 = Color3.fromRGB(230, 50, 90)
        xB.Text = "X"
        xB.TextColor3 = WHITE
        xB.Font = Enum.Font.GothamBold
        xB.TextSize = 12
        xB.Parent = bar
        corner(xB, 11)

        local sub
        if withSub then
            sub = Instance.new("TextLabel")
            sub.BackgroundTransparency = 1
            sub.Size = UDim2.new(1, -20, 0, 18)
            sub.Position = UDim2.fromOffset(10, 32)
            sub.Text = ""
            sub.TextColor3 = CYAN
            sub.Font = Enum.Font.GothamBold
            sub.TextSize = 12
            sub.TextXAlignment = Enum.TextXAlignment.Left
            sub.TextTruncate = Enum.TextTruncate.AtEnd
            sub.Parent = f
        end

        local top = withSub and 52 or 34
        local body = Instance.new("ScrollingFrame")
        body.BackgroundTransparency = 1
        body.BorderSizePixel = 0
        body.Position = UDim2.fromOffset(6, top)
        body.Size = UDim2.new(1, -12, 1, -(top + 6))
        body.ScrollBarThickness = 4
        body.CanvasSize = UDim2.new()
        body.AutomaticCanvasSize = Enum.AutomaticSize.Y
        body.Parent = f

        makeDraggable(bar, f)

        local mini = false
        minB.MouseButton1Click:Connect(function()
            mini = not mini
            body.Visible = not mini
            if sub then sub.Visible = not mini end
            f.Size = UDim2.fromOffset(w, mini and 30 or h)
        end)
        xB.MouseButton1Click:Connect(function()
            if onClose then onClose() end
        end)

        return {frame = f, body = body, sub = sub}
    end

    local function newList(body)
        local l = Instance.new("UIListLayout")
        l.Padding = UDim.new(0, 4)
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Parent = body
        local n = 0
        return function() n = n + 1 return n end
    end

    local function mkLabel(parent, text, size, color, order)
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Size = UDim2.new(1, -4, 0, size + 6)
        l.AutomaticSize = Enum.AutomaticSize.Y
        l.Text = text
        l.TextColor3 = color or WHITE
        l.Font = Enum.Font.GothamBold
        l.TextSize = size
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextWrapped = true
        l.LayoutOrder = order or 0
        l.Parent = parent
        return l
    end

    local function mkRow(parent, key, order)
        local r = Instance.new("Frame")
        r.Size = UDim2.new(1, -4, 0, 24)
        r.BackgroundColor3 = PANEL
        r.BorderSizePixel = 0
        r.LayoutOrder = order
        r.Parent = parent
        corner(r, 6)
        local k = Instance.new("TextLabel")
        k.BackgroundTransparency = 1
        k.Size = UDim2.new(0.38, 0, 1, 0)
        k.Position = UDim2.fromOffset(8, 0)
        k.Text = key
        k.TextColor3 = GREY
        k.Font = Enum.Font.Gotham
        k.TextSize = 12
        k.TextXAlignment = Enum.TextXAlignment.Left
        k.TextTruncate = Enum.TextTruncate.AtEnd
        k.Parent = r
        local v = Instance.new("TextButton")
        v.BackgroundTransparency = 1
        v.AutoButtonColor = false
        v.Size = UDim2.new(0.62, -12, 1, 0)
        v.Position = UDim2.new(0.38, 0, 0, 0)
        v.Text = "..."
        v.TextColor3 = WHITE
        v.Font = Enum.Font.GothamBold
        v.TextSize = 12
        v.TextXAlignment = Enum.TextXAlignment.Right
        v.TextTruncate = Enum.TextTruncate.AtEnd
        v.Parent = r
        v.MouseButton1Click:Connect(function() copy(v.Text) end)
        return v
    end

    local function mkBtn(parent, text, size, pos, color, cb)
        local b = Instance.new("TextButton")
        b.Size = size
        b.Position = pos
        b.BackgroundColor3 = color
        b.Text = text
        b.TextColor3 = WHITE
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.Parent = parent
        corner(b, 7)
        b.MouseButton1Click:Connect(cb)
        return b
    end

    ------------------------------------------------
    -- data: outfit tersimpan
    ------------------------------------------------
    local outfitCache = {}
    local function getOutfits(uid)
        local c = outfitCache[uid]
        if c and os.clock() - c.at < 90 then return c.list end
        local list = {}
        for page = 1, 4 do
            local d, e = httpGetJson(("https://avatar.roblox.com/v1/users/%d/outfits?page=%d&itemsPerPage=50&isEditable=true"):format(uid, page))
            if not (d and d.data) then
                if page == 1 then return nil, e end
                break
            end
            for _, o in ipairs(d.data) do
                list[#list + 1] = {id = o.id, name = tostring(o.name)}
            end
            if #d.data < 50 then break end
        end
        outfitCache[uid] = {list = list, at = os.clock()}
        return list
    end

    ------------------------------------------------
    -- data: gamepass game ini + kepemilikan target
    ------------------------------------------------
    local passList = nil
    local function getPassList()
        if passList then return passList end
        local uni = game.GameId
        if not uni or uni == 0 then return nil, "game belum punya universe id" end
        local list, err = {}, nil

        local cursor = ""
        for _ = 1, 6 do
            local url = ("https://games.roblox.com/v1/games/%d/game-passes?limit=100&sortOrder=Asc%s"):format(
                uni, cursor ~= "" and ("&cursor=" .. cursor) or "")
            local d, e = httpGetJson(url)
            if not (d and d.data) then err = e break end
            for _, g in ipairs(d.data) do
                list[#list + 1] = {id = g.id or g.Id, name = tostring(g.displayName or g.name or "?"), price = g.price}
            end
            cursor = d.nextPageCursor or ""
            if cursor == "" then break end
        end

        if #list == 0 then
            local token = ""
            for _ = 1, 6 do
                local url = ("https://apis.roblox.com/game-passes/v1/universes/%d/game-passes?passView=Full&pageSize=100%s"):format(
                    uni, token ~= "" and ("&pageToken=" .. token) or "")
                local d, e = httpGetJson(url)
                if not (d and d.gamePasses) then err = err or e break end
                for _, g in ipairs(d.gamePasses) do
                    list[#list + 1] = {id = g.id or g.gamePassId, name = tostring(g.displayName or g.name or "?"),
                        price = g.price or g.priceInRobux}
                end
                token = d.nextPageToken or ""
                if token == "" then break end
            end
        end

        if #list == 0 then return nil, err or "game ini tidak punya gamepass" end
        passList = list
        return list
    end

    local function ownsPass(uid, passId)
        local ok, r = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(uid, passId) end)
        if ok and type(r) == "boolean" then return r end
        local body = httpGetRaw(("https://inventory.roblox.com/v1/users/%d/items/GamePass/%d/is-owned"):format(uid, passId))
        if body then
            body = tostring(body):lower():gsub("%s", "")
            if body == "true" then return true end
            if body == "false" then return false end
        end
        return "?"
    end

    local passState = {}
    local function loadPasses(uid, onUpdate)
        local st = passState[uid]
        if st and (st.running or (st.done and not st.failed and os.clock() - st.at < 60)) then
            st.cbs[#st.cbs + 1] = onUpdate
            onUpdate(st)
            return
        end
        st = {running = true, done = false, cbs = {onUpdate}, res = {}, checked = 0, at = os.clock()}
        passState[uid] = st
        local function fire()
            for _, f in ipairs(st.cbs) do pcall(f, st) end
        end
        task.spawn(function()
            local list, err = getPassList()
            if not list then
                st.err, st.failed, st.running, st.done = err, true, false, true
                fire()
                return
            end
            st.list = list
            fire()
            local nextI, finished = 0, 0
            local workers = math.min(4, #list)
            for _ = 1, workers do
                task.spawn(function()
                    while true do
                        nextI = nextI + 1
                        local i = nextI
                        if i > #list then break end
                        st.res[i] = ownsPass(uid, list[i].id)
                        st.checked = st.checked + 1
                        fire()
                    end
                    finished = finished + 1
                    if finished == workers then
                        st.running, st.done, st.at = false, true, os.clock()
                        fire()
                    end
                end)
            end
        end)
    end

    local function passSummary(st)
        local owned, total, spent, unknown = 0, 0, 0, 0
        for i, g in ipairs(st.list or {}) do
            total = total + 1
            local r = st.res[i]
            if r == true then
                owned = owned + 1
                spent = spent + (tonumber(g.price) or 0)
            elseif r == "?" then
                unknown = unknown + 1
            end
        end
        return owned, total, spent, unknown
    end

    ------------------------------------------------
    -- PANEL INFO TARGET
    ------------------------------------------------
    local function openInfo(p)
        closeView("info")
        local uid = p.UserId
        local pn = makePanel("Info target", 290, 470, 14, 70, function() closeView("info") end)
        local me = {rows = {}}
        me.close = function() pn.frame:Destroy() end
        V.info = me
        local function alive() return V.info == me and pn.frame.Parent ~= nil end

        local body = pn.body
        local ord = newList(body)

        -- kartu profil
        local head = Instance.new("Frame")
        head.Size = UDim2.new(1, -4, 0, 56)
        head.BackgroundColor3 = PANEL
        head.BorderSizePixel = 0
        head.LayoutOrder = ord()
        head.Parent = body
        corner(head, 8)
        local av = Instance.new("ImageLabel")
        av.Size = UDim2.fromOffset(44, 44)
        av.Position = UDim2.fromOffset(6, 6)
        av.BackgroundColor3 = DARK
        av.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(uid)
        av.Parent = head
        corner(av, 22)
        local nm = Instance.new("TextLabel")
        nm.BackgroundTransparency = 1
        nm.Size = UDim2.new(1, -62, 0, 22)
        nm.Position = UDim2.fromOffset(56, 6)
        nm.Text = p.DisplayName
        nm.TextColor3 = WHITE
        nm.Font = Enum.Font.GothamBold
        nm.TextSize = 15
        nm.TextXAlignment = Enum.TextXAlignment.Left
        nm.TextTruncate = Enum.TextTruncate.AtEnd
        nm.Parent = head
        local un = Instance.new("TextLabel")
        un.BackgroundTransparency = 1
        un.Size = UDim2.new(1, -62, 0, 18)
        un.Position = UDim2.fromOffset(56, 28)
        un.Text = "@" .. p.Name .. "  •  ID: " .. uid
        un.TextColor3 = CYAN
        un.Font = Enum.Font.Gotham
        un.TextSize = 11
        un.TextXAlignment = Enum.TextXAlignment.Left
        un.TextTruncate = Enum.TextTruncate.AtEnd
        un.Parent = head

        local R = {}
        local function sec(t) mkLabel(body, t, 12, CYAN, ord()) end
        local function row(id, key)
            local v = mkRow(body, key, ord())
            R[id] = v
            me.rows[#me.rows + 1] = {key, v}
            return v
        end

        sec("AKUN")
        row("age", "Umur akun")
        row("created", "Dibuat")
        row("status", "Status akun")
        row("member", "Membership")
        row("verif", "Verified")
        row("friends", "Teman")
        row("followers", "Pengikut")
        row("inv", "Inventory")
        row("outfits", "Outfit tersimpan")
        row("team", "Tim")
        sec("KARAKTER")
        row("rig", "Tipe")
        row("hp", "Kesehatan")
        row("speed", "Kecepatan")
        row("jump", "Lompatan")
        row("state", "Status")
        sec("LOKASI")
        row("dist", "Jarak")
        row("pos", "Posisi")
        sec("GAMEPASS DI GAME INI")
        row("passes", "Dimiliki")

        local btnRow = Instance.new("Frame")
        btnRow.Size = UDim2.new(1, -4, 0, 30)
        btnRow.BackgroundTransparency = 1
        btnRow.LayoutOrder = ord()
        btnRow.Parent = body
        local function collect()
            local out = {p.DisplayName .. " (@" .. p.Name .. ")", "ID: " .. uid}
            for _, e in ipairs(me.rows) do out[#out + 1] = e[1] .. ": " .. e[2].Text end
            local st = passState[uid]
            if st and st.list then
                local names = {}
                for i, g in ipairs(st.list) do
                    if st.res[i] == true then names[#names + 1] = g.name end
                end
                if #names > 0 then out[#out + 1] = "Gamepass: " .. table.concat(names, ", ") end
            end
            return table.concat(out, "\n")
        end
        mkBtn(btnRow, "Salin Semua", UDim2.new(0.5, -3, 1, 0), UDim2.fromOffset(0, 0),
            Color3.fromRGB(65, 39, 105), function() copy(collect()) end)
        mkBtn(btnRow, "Salin ID", UDim2.new(0.5, -3, 1, 0), UDim2.new(0.5, 3, 0, 0),
            Color3.fromRGB(65, 39, 105), function() copy(uid) end)
        mkLabel(body, "Ketuk nilai mana pun untuk menyalin.", 11, GREY, ord()).Font = Enum.Font.Gotham

        -- nilai awal
        R.age.Text = ageText(p.AccountAge)
        R.member.Text = (p.MembershipType == Enum.MembershipType.Premium) and "💎 Premium" or "Biasa"
        R.team.Text = p.Team and p.Team.Name or "Tanpa tim"
        for _, id in ipairs({"created", "status", "verif", "friends", "followers", "inv", "outfits"}) do
            R[id].Text = "memuat..."
        end

        -- data akun (async)
        task.spawn(function()
            local d, err = httpGetJson("https://users.roblox.com/v1/users/" .. uid)
            if not alive() then return end
            if d and d.id then
                R.status.Text = d.isBanned and "🚫 Dibanned" or "✅ Aktif"
                R.status.TextColor3 = d.isBanned and RED or GREEN
                R.created.Text = tostring(d.created or "?"):sub(1, 10)
                R.verif.Text = d.hasVerifiedBadge and "✔ Ya" or "Tidak"
            else
                R.status.Text = "gagal (" .. tostring(err) .. ")"
                R.created.Text, R.verif.Text = "-", "-"
            end
        end)
        task.spawn(function()
            local d = httpGetJson(("https://friends.roblox.com/v1/users/%d/friends/count"):format(uid))
            if alive() then R.friends.Text = (d and d.count ~= nil) and tostring(d.count) or "-" end
        end)
        task.spawn(function()
            local d = httpGetJson(("https://friends.roblox.com/v1/users/%d/followers/count"):format(uid))
            if alive() then R.followers.Text = (d and d.count ~= nil) and tostring(d.count) or "-" end
        end)
        task.spawn(function()
            local d, err = httpGetJson(("https://inventory.roblox.com/v1/users/%d/can-view-inventory"):format(uid))
            if not alive() then return end
            if d and d.canView ~= nil then
                R.inv.Text = d.canView and "Publik ✅" or "Privat 🔒"
            else
                R.inv.Text = "gagal (" .. tostring(err) .. ")"
            end
        end)
        task.spawn(function()
            local list, err = getOutfits(uid)
            if not alive() then return end
            R.outfits.Text = list and tostring(#list) or ("gagal (" .. tostring(err) .. ")")
        end)
        R.passes.Text = "memuat..."
        loadPasses(uid, function(st)
            if not alive() then return end
            if st.failed then
                R.passes.Text = "gagal (" .. tostring(st.err) .. ")"
            elseif st.list then
                if st.done then
                    local owned, total, spent = passSummary(st)
                    R.passes.Text = ("%d dari %d  (≈R$ %d)"):format(owned, total, spent)
                else
                    R.passes.Text = ("mengecek %d/%d..."):format(st.checked, #st.list)
                end
            end
        end)

        -- update langsung (karakter & lokasi)
        task.spawn(function()
            while alive() do
                local char = p.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hum then
                    R.rig.Text = (hum.RigType == Enum.HumanoidRigType.R15) and "R15" or "R6"
                    R.hp.Text = ("%d / %d"):format(math.floor(hum.Health), math.floor(hum.MaxHealth))
                    R.hp.TextColor3 = hum.Health <= 0 and RED or GREEN
                    R.speed.Text = ("%.1f"):format(hum.WalkSpeed)
                    R.jump.Text = hum.UseJumpPower and ("%.1f"):format(hum.JumpPower) or ("%.1f tinggi"):format(hum.JumpHeight)
                    R.state.Text = hum:GetState().Name
                else
                    R.rig.Text, R.hp.Text, R.speed.Text, R.jump.Text, R.state.Text = "-", "-", "-", "-", "tidak ada karakter"
                end
                if hrp then
                    local pos = hrp.Position
                    R.pos.Text = ("%d, %d, %d"):format(math.floor(pos.X + 0.5), math.floor(pos.Y + 0.5), math.floor(pos.Z + 0.5))
                    local my = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
                    R.dist.Text = my and ("%.1f m"):format((pos - my.Position).Magnitude) or "-"
                else
                    R.pos.Text, R.dist.Text = "-", "-"
                end
                task.wait(0.25)
            end
        end)
    end

    ------------------------------------------------
    -- PANEL OUTFIT TERSIMPAN (thumbnail langsung tampil)
    ------------------------------------------------
    local function openOutfit(p)
        closeView("outfit")
        local uid = p.UserId
        local pn = makePanel("Outfit — " .. p.DisplayName, 340, 340, 310, 70, function() closeView("outfit") end, true)
        local me = {}
        me.close = function() pn.frame:Destroy() end
        V.outfit = me
        local function alive() return V.outfit == me and pn.frame.Parent ~= nil end

        local grid = Instance.new("UIGridLayout")
        grid.CellSize = UDim2.fromOffset(96, 122)
        grid.CellPadding = UDim2.fromOffset(6, 6)
        grid.SortOrder = Enum.SortOrder.LayoutOrder
        grid.Parent = pn.body
        pn.sub.Text = "Memuat outfit..."

        task.spawn(function()
            local list, err = getOutfits(uid)
            if not alive() then return end
            if not list then
                pn.sub.Text = "Gagal memuat outfit (" .. tostring(err) .. ")"
                pn.sub.TextColor3 = RED
                return
            end
            if #list == 0 then
                pn.sub.Text = "Tidak ada outfit tersimpan"
                return
            end
            pn.sub.Text = ("👗 Ditemukan %d outfit"):format(#list)
            for i, o in ipairs(list) do
                local cell = Instance.new("Frame")
                cell.BackgroundColor3 = PANEL
                cell.BorderSizePixel = 0
                cell.LayoutOrder = i
                cell.Parent = pn.body
                corner(cell, 8)
                local img = Instance.new("ImageLabel")
                img.Size = UDim2.new(1, -6, 0, 90)
                img.Position = UDim2.fromOffset(3, 3)
                img.BackgroundColor3 = DARK
                img.Image = ("rbxthumb://type=Outfit&id=%d&w=150&h=150"):format(o.id)
                img.ScaleType = Enum.ScaleType.Fit
                img.Parent = cell
                corner(img, 6)
                local nl = Instance.new("TextLabel")
                nl.BackgroundTransparency = 1
                nl.Size = UDim2.new(1, -4, 0, 22)
                nl.Position = UDim2.fromOffset(2, 96)
                nl.Text = o.name
                nl.TextColor3 = WHITE
                nl.Font = Enum.Font.GothamSemibold
                nl.TextSize = 11
                nl.TextTruncate = Enum.TextTruncate.AtEnd
                nl.Parent = cell
            end
        end)
    end

    ------------------------------------------------
    -- PANEL ITEM / GAMEPASS
    ------------------------------------------------
    local function openItems(p)
        closeView("items")
        local uid = p.UserId
        local pn = makePanel("Item — " .. p.DisplayName, 330, 360, 330, 130, function() closeView("items") end, true)
        local me = {}
        me.close = function() pn.frame:Destroy() end
        V.items = me
        local function alive() return V.items == me and pn.frame.Parent ~= nil end

        local ord = newList(pn.body)
        pn.sub.Text = "Memuat gamepass..."
        local rendered = false

        local function passRow(g, r)
            local f = Instance.new("Frame")
            f.Size = UDim2.new(1, -4, 0, 40)
            f.BackgroundColor3 = PANEL
            f.BorderSizePixel = 0
            f.LayoutOrder = ord()
            f.Parent = pn.body
            corner(f, 8)
            local ic = Instance.new("ImageLabel")
            ic.Size = UDim2.fromOffset(32, 32)
            ic.Position = UDim2.fromOffset(4, 4)
            ic.BackgroundColor3 = DARK
            ic.Image = ("rbxthumb://type=GamePass&id=%d&w=150&h=150"):format(g.id)
            ic.ImageTransparency = (r == true) and 0 or 0.5
            ic.Parent = f
            corner(ic, 6)
            local n = Instance.new("TextLabel")
            n.BackgroundTransparency = 1
            n.Size = UDim2.new(1, -112, 0, 20)
            n.Position = UDim2.fromOffset(42, 3)
            n.Text = g.name
            n.TextColor3 = (r == true) and WHITE or GREY
            n.Font = Enum.Font.GothamBold
            n.TextSize = 12
            n.TextXAlignment = Enum.TextXAlignment.Left
            n.TextTruncate = Enum.TextTruncate.AtEnd
            n.Parent = f
            local pr = Instance.new("TextLabel")
            pr.BackgroundTransparency = 1
            pr.Size = UDim2.new(1, -112, 0, 16)
            pr.Position = UDim2.fromOffset(42, 21)
            pr.Text = g.price and ("R$ " .. tostring(g.price)) or "Tidak dijual"
            pr.TextColor3 = GREY
            pr.Font = Enum.Font.Gotham
            pr.TextSize = 11
            pr.TextXAlignment = Enum.TextXAlignment.Left
            pr.Parent = f
            local mk = Instance.new("TextLabel")
            mk.BackgroundTransparency = 1
            mk.Size = UDim2.fromOffset(62, 40)
            mk.Position = UDim2.new(1, -66, 0, 0)
            mk.Text = (r == true) and "✅ Punya" or (r == false and "✗ Belum" or "❔")
            mk.TextColor3 = (r == true) and GREEN or GREY
            mk.Font = Enum.Font.GothamBold
            mk.TextSize = 12
            mk.Parent = f
        end

        local function render(st)
            rendered = true
            local owned, total, spent, unknown = passSummary(st)
            pn.sub.Text = ("🎟 Dimiliki %d dari %d  •  ≈ R$ %d"):format(owned, total, spent)
            mkLabel(pn.body, "DIMILIKI", 12, GREEN, ord())
            local any = false
            for i, g in ipairs(st.list) do
                if st.res[i] == true then passRow(g, true) any = true end
            end
            if not any then mkLabel(pn.body, "Tidak ada gamepass yang dimiliki.", 12, GREY, ord()).Font = Enum.Font.Gotham end
            mkLabel(pn.body, "BELUM DIMILIKI", 12, CYAN, ord())
            for i, g in ipairs(st.list) do
                if st.res[i] ~= true then passRow(g, st.res[i]) end
            end
            local note = "Hanya gamepass yang bisa dicek. Pembelian developer product / item di dalam game tidak tersedia di Roblox."
            if unknown > 0 then note = ("%d gamepass gagal dicek (❔). "):format(unknown) .. note end
            mkLabel(pn.body, note, 11, GREY, ord()).Font = Enum.Font.Gotham
        end

        loadPasses(uid, function(st)
            if not alive() or rendered then return end
            if st.failed then
                rendered = true
                pn.sub.Text = "Gagal memuat gamepass (" .. tostring(st.err) .. ")"
                pn.sub.TextColor3 = RED
            elseif st.done then
                render(st)
            elseif st.list then
                pn.sub.Text = ("Mengecek gamepass %d/%d..."):format(st.checked, #st.list)
            end
        end)
    end

    ------------------------------------------------
    -- ESP TARGET
    ------------------------------------------------
    local function openESP(p)
        closeView("esp")
        local hl = Instance.new("Highlight")
        hl.Name = "DiiUiTargetESP"
        hl.FillColor = Color3.fromRGB(255, 80, 120)
        hl.OutlineColor = Color3.new(1, 1, 1)
        hl.FillTransparency = 0.6
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = Gui
        local bb = Instance.new("BillboardGui")
        bb.Name = "DiiUiTargetTag"
        bb.Size = UDim2.fromOffset(200, 40)
        bb.StudsOffset = Vector3.new(0, 3.4, 0)
        bb.AlwaysOnTop = true
        bb.Parent = Gui
        local tl = Instance.new("TextLabel")
        tl.Size = UDim2.fromScale(1, 1)
        tl.BackgroundTransparency = 1
        tl.TextColor3 = Color3.fromRGB(255, 130, 160)
        tl.TextStrokeTransparency = 0.3
        tl.Font = Enum.Font.GothamBold
        tl.TextSize = 12
        tl.TextWrapped = true
        tl.Parent = bb

        local me = {}
        me.close = function()
            pcall(function() hl:Destroy() end)
            pcall(function() bb:Destroy() end)
        end
        V.esp = me
        task.spawn(function()
            while V.esp == me and hl.Parent do
                local char = p.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if char and hrp then
                    hl.Adornee = char
                    bb.Adornee = char:FindFirstChild("Head") or hrp
                    local my = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
                    local dist = my and math.floor((hrp.Position - my.Position).Magnitude) or 0
                    tl.Text = p.DisplayName .. " (@" .. p.Name .. ")\n" .. dist .. " stud"
                    bb.Enabled = true
                else
                    hl.Adornee = nil
                    bb.Enabled = false
                end
                task.wait(0.1)
            end
        end)
    end

    ------------------------------------------------
    -- API
    ------------------------------------------------
    local openers = {info = openInfo, outfit = openOutfit, items = openItems, esp = openESP}

    function TI.open(kind, p)
        if not p or p.Parent ~= Players then
            toast("Pilih target dulu")
            return
        end
        local f = openers[kind]
        if f then f(p) end
    end

    -- dipanggil saat target berganti / keluar: tampilan yang terbuka ikut pindah ke target baru
    function TI.setPlayer(np)
        cur = np
        local keys = {}
        for k in pairs(V) do keys[#keys + 1] = k end
        for _, k in ipairs(keys) do
            if np then TI.open(k, np) else closeView(k) end
        end
    end

    function TI.closeAll()
        local keys = {}
        for k in pairs(V) do keys[#keys + 1] = k end
        for _, k in ipairs(keys) do closeView(k) end
    end

    -- bagian menu di tab Target
    function TI.section(p)
        cur = p
        local function toggleBtn(text, kind)
            local b
            local function paint()
                local on = V[kind] ~= nil
                b.Text = text .. (on and "  :  ON ✅" or "  :  OFF")
                b.BackgroundColor3 = on and Color3.fromRGB(40, 150, 90) or Color3.fromRGB(65, 39, 105)
            end
            b = button(text, function()
                if V[kind] then closeView(kind) else TI.open(kind, cur) end
                paint()
            end, {id = "Target " .. kind})
            paint()
        end
        toggleBtn("👁  ESP target", "esp")
        toggleBtn("👗  Tampilkan Outfit Tersimpan", "outfit")
        toggleBtn("📋  Panel info target", "info")
        toggleBtn("🎟  Item / Gamepass target", "items")
        button("⚡  Cek semua sekarang (info + outfit + item)", function()
            TI.open("info", cur)
            TI.open("outfit", cur)
            TI.open("items", cur)
            Inv.targetTab()
        end)
        button("🔎  Cek akun saya sendiri", function()
            TI.open("info", LP)
            TI.open("outfit", LP)
            TI.open("items", LP)
            Inv.targetTab()
        end)
        button("✖  Tutup semua panel target", function()
            TI.closeAll()
            Inv.targetTab()
        end)
        local note = label("Panel bisa digeser & di-minimize. Info akun: umur, tanggal dibuat, status (aktif/dibanned), Premium, verified, teman, pengikut, visibilitas inventory.")
        note.Font = Enum.Font.Gotham
        note.TextSize = 12
        note.TextColor3 = GREY
    end
end)()


Inv.ToggleButton = toggleButton


--====================================
-- TAB AUTO SAVE
--====================================
Inv.saveTab = function()
    local PS = shared.DiiUiPersist
    clearContent()
    label("💾 AUTO SAVE")
    if not PS.CanSave then
        label("⚠ Executor kamu tidak mendukung writefile/readfile, jadi pengaturan tidak bisa disimpan.")
        return
    end
    label("Toggle, slider, grafis, dan animasi pilihanmu disimpan otomatis ke file DiiUi_Settings.json "
        .. "dan dipasang lagi saat execute berikutnya. Tidak perlu aktifkan satu-satu.")
    toggleButton("💾  Auto Save", function() return PS.Data.enabled end, function()
        PS.Data.enabled = not PS.Data.enabled
        PS.Save(true)
    end)
    toggleButton("⚠  Pulihkan juga aksi (Fly / Tornado / Gravity 0)", function() return PS.Data.restoreActions end, function()
        PS.Data.restoreActions = not PS.Data.restoreActions
        PS.Save(true)
    end)
    local nT, nS = 0, 0
    for _ in pairs(PS.Data.toggles) do nT = nT + 1 end
    for _ in pairs(PS.Data.sliders) do nS = nS + 1 end
    local info = label(("Tersimpan: %d toggle  •  %d slider  •  grafis: %s  •  paket animasi: %s"):format(
        nT, nS, PS.Data.preset or "-", PS.Data.pack or "-"))
    info.Font = Enum.Font.Gotham
    info.TextSize = 12
    info.TextColor3 = GREY
    button("📤  Simpan sekarang", function()
        PS.Save(true)
        toast("Pengaturan disimpan")
    end)
    button("🗑  Hapus semua data tersimpan", function()
        PS.ClearAll()
        toast("Data tersimpan dihapus")
        Inv.saveTab()
    end)
    label("Yang tidak ikut dipulihkan demi keamanan: Free Cam, Spectator, Fling, Invisible, dan target Tempel.")
end

--====================================
-- DiiEmote: roda emote Marketplace (62.000+ emote, favorit, pencarian, kecepatan 0.05x - 10x)
--====================================
Inv.diiEmoteRun = function()
    local Players              = game:GetService("Players")
    local UserInputService     = game:GetService("UserInputService")
    local TweenService         = game:GetService("TweenService")
    local StarterGui           = game:GetService("StarterGui")
    local HttpService          = game:GetService("HttpService")
    local MarketplaceService   = game:GetService("MarketplaceService")
    local AvatarEditorService  = game:GetService("AvatarEditorService")
    local CoreGui              = game:GetService("CoreGui")

    local lingkungan = (type(getgenv) == "function" and getgenv()) or _G
    if type(lingkungan.DiiEmoteCleanup) == "function" then
        pcall(lingkungan.DiiEmoteCleanup)
    end

    local VERSI              = "1.1.0"
    local NAMA_FOLDER        = "DiiEmote"
    local FILE_FAVORIT       = NAMA_FOLDER .. "/favorites.json"
    local FILE_CACHE         = NAMA_FOLDER .. "/emotes_catalog_v2.json"
    local FILE_META_CACHE    = NAMA_FOLDER .. "/emotes_catalog_v2_meta.json"
    local UMUR_MAKS_CACHE    = 60 * 60 * 24
    local MIN_CACHE_VALID    = 50
    local SLOT_PER_HALAMAN   = 8
    local KECEPATAN_MIN      = 0.05
    local KECEPATAN_MAKS     = 10
    local KECEPATAN_DEFAULT  = 1

    local URL_JSON_EMOTE_REMOTE = {
        "https://raw.githubusercontent.com/7yd7/sniper-Emote/refs/heads/test/EmoteSniper.json",
        "https://raw.githubusercontent.com/7yd7/sniper-Emote/test/EmoteSniper.json",
    }

    local WARNA = {
        LatarWheel     = Color3.fromRGB(36, 37, 42),
        GarisWheel     = Color3.fromRGB(70, 72, 82),
        LatarTengah    = Color3.fromRGB(16, 17, 21),
        GarisTengah    = Color3.fromRGB(58, 60, 70),
        GarisPembagi   = Color3.fromRGB(220, 224, 235),
        SlotNormal     = Color3.fromRGB(48, 50, 58),
        SlotHover      = Color3.fromRGB(78, 84, 102),
        SlotModeFav    = Color3.fromRGB(95, 80, 32),
        SlotModeUnfav  = Color3.fromRGB(110, 42, 46),
        LatarPanel     = Color3.fromRGB(20, 21, 26),
        GarisPanel     = Color3.fromRGB(62, 65, 78),
        TombolNav      = Color3.fromRGB(24, 26, 33),
        TombolNavHover = Color3.fromRGB(44, 48, 60),
        Aksen          = Color3.fromRGB(0, 207, 255),
        Emas           = Color3.fromRGB(255, 204, 51),
        Bahaya         = Color3.fromRGB(245, 78, 86),
        Sukses         = Color3.fromRGB(64, 214, 128),
        TeksUtama      = Color3.fromRGB(245, 247, 252),
        TeksSekunder   = Color3.fromRGB(168, 174, 190),
        TeksRedup      = Color3.fromRGB(115, 120, 136),
    }

    local EMOTE_CADANGAN = {
        { id = 3360686498, name = "Stadium" },
        { id = 3360692915, name = "Tilt" },
        { id = 3576968026, name = "Shrug" },
        { id = 3576686446, name = "Hello" },
        { id = 3360689775, name = "Salute" },
        { id = 3576823880, name = "Agree" },
        { id = 3576717965, name = "Disagree" },
        { id = 3360694441, name = "Applaud" },
        { id = 3576721660, name = "Shy" },
        { id = 3576719440, name = "Sleep" },
        { id = 3576745472, name = "Hero Landing" },
        { id = 3696761354, name = "Line Dance" },
        { id = 3696763549, name = "Heisman Pose" },
        { id = 3994130516, name = "Hype Dance" },
        { id = 4049646104, name = "Curtsy" },
        { id = 4212496830, name = "Cower" },
    }

    local PemainLokal = Players.LocalPlayer

    local function ambilKamera()
        return workspace.CurrentCamera
    end

    local function apakahPerangkatMobile()
        return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    end

    local function buatUrlThumbnail(assetId)
        return "rbxthumb://type=Asset&id=" .. tostring(assetId) .. "&w=150&h=150"
    end

    local function batasiKecepatan(nilai)
        local angka = tonumber(nilai)
        if not angka or angka ~= angka then
            return KECEPATAN_DEFAULT
        end
        return math.clamp(angka, KECEPATAN_MIN, KECEPATAN_MAKS)
    end

    local function formatKecepatan(nilai)
        local dibulatkan = math.floor(nilai * 100 + 0.5) / 100
        return tostring(dibulatkan)
    end

    local function formatAngka(n)
        local teks = tostring(math.floor(tonumber(n) or 0))
        local hasil = teks:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
        return hasil
    end

    local function ambilIndukGui()
        if type(gethui) == "function" then
            local ok, hasil = pcall(gethui)
            if ok and hasil then
                return hasil
            end
        end
        local ok, _ = pcall(function()
            return CoreGui.Name
        end)
        if ok then
            return CoreGui
        end
        return PemainLokal:WaitForChild("PlayerGui")
    end

    local punyaAksesFile = (type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function")

    local function pastikanFolderAda()
        if not punyaAksesFile then return end
        if type(isfolder) == "function" and type(makefolder) == "function" then
            pcall(function()
                if not isfolder(NAMA_FOLDER) then
                    makefolder(NAMA_FOLDER)
                end
            end)
        end
    end

    local function tulisFileMentah(jalur, isi)
        if not punyaAksesFile or type(isi) ~= "string" then return false end
        pastikanFolderAda()
        local ok = pcall(writefile, jalur, isi)
        return ok
    end

    local function bacaFileMentah(jalur)
        if not punyaAksesFile then return nil end
        local okCek, ada = pcall(isfile, jalur)
        if not okCek or not ada then return nil end
        local okBaca, isi = pcall(readfile, jalur)
        if not okBaca or type(isi) ~= "string" or isi == "" then return nil end
        return isi
    end

    local function tulisFileJson(jalur, data)
        if not punyaAksesFile then return false end
        pastikanFolderAda()
        local ok, jsonTeks = pcall(HttpService.JSONEncode, HttpService, data)
        if not ok then return false end
        return tulisFileMentah(jalur, jsonTeks)
    end

    local function bacaFileJson(jalur)
        local mentah = bacaFileMentah(jalur)
        if not mentah then return nil end
        local ok, hasil = pcall(HttpService.JSONDecode, HttpService, mentah)
        if not ok then return nil end
        return hasil
    end

    local function ambilFungsiRequest()
        if type(request) == "function" then return request end
        if type(http_request) == "function" then return http_request end
        if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
        if type(http) == "table" and type(http.request) == "function" then return http.request end
        if type(fluxus) == "table" and type(fluxus.request) == "function" then return fluxus.request end
        return nil
    end

    local function ambilTeksHttp(url)
        local ok, res = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(res) == "string" and #res > 20 then
            return res, 200
        end

        local fnReq = ambilFungsiRequest()
        if fnReq then
            local reqOk, resp = pcall(fnReq, {
                Url = url,
                Method = "GET",
                Headers = {
                    ["Accept"] = "application/json, text/plain, */*",
                    ["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
                },
            })
            if reqOk and type(resp) == "table" and type(resp.Body) == "string" and #resp.Body > 20 then
                return resp.Body, tonumber(resp.StatusCode) or 200
            end
        end

        return nil, nil
    end

    local function uraiJsonKatalog(mentah)
        if type(mentah) ~= "string" or #mentah < 2 then return nil, nil end
        local ok, data = pcall(HttpService.JSONDecode, HttpService, mentah)
        if ok and type(data) == "table" then
            if type(data.data) == "table" then
                return data.data, data.nextPageCursor
            elseif #data > 0 and type(data[1]) == "table" then
                return data, nil
            end
        end
        return nil, nil
    end

    local function ambilDataKatalogHttp(url)
        local fnReq = ambilFungsiRequest()
        local kodeStatus = nil

        if fnReq then
            local reqOk, resp = pcall(fnReq, {
                Url = url,
                Method = "GET",
                Headers = {
                    ["Accept"] = "application/json",
                    ["User-Agent"] = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
                },
            })
            if reqOk and type(resp) == "table" then
                kodeStatus = tonumber(resp.StatusCode)
                local daftar, cursor = uraiJsonKatalog(resp.Body)
                if daftar then
                    return daftar, cursor, kodeStatus
                end
            end
        end

        local ok, res = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(res) == "string" then
            local daftar, cursor = uraiJsonKatalog(res)
            if daftar then
                return daftar, cursor, 200
            end
        end

        return nil, nil, kodeStatus
    end

    local Status = {
        Terbuka             = false,
        SudahDihancurkan    = false,
        ModeTampilan        = "Semua",
        ModeBintang         = false,
        Kecepatan           = KECEPATAN_DEFAULT,
        KataKunciCari       = "",
        HalamanSekarang     = 1,
        TotalHalaman        = 1,

        SemuaEmote          = {},
        SetSemuaEmote       = {},
        DaftarFavorit       = {},
        SetFavorit          = {},
        DaftarTampil        = {},
        HasilCariLive       = {},
        KataKunciLive       = "",
        CacheNamaId         = {},
        CacheAnimId         = {},

        SedangMuatKatalog   = false,
        MasihPakaiCadangan  = true,
        IdDebounceCari      = 0,
        IdPermintaanCari    = 0,

        PosisiIkonKustom    = false,

        TrackAktif          = nil,
        IdEmoteAktif        = nil,
        DaftarKoneksi       = {},
        KoneksiKarakter     = {},
    }

    local function catatKoneksi(koneksi)
        if koneksi then
            table.insert(Status.DaftarKoneksi, koneksi)
        end
        return koneksi
    end

    local function bersihkanKoneksiKarakter()
        for _, koneksi in ipairs(Status.KoneksiKarakter) do
            pcall(function() koneksi:Disconnect() end)
        end
        table.clear(Status.KoneksiKarakter)
    end

    local function muatFavorit()
        local data = bacaFileJson(FILE_FAVORIT)
        Status.DaftarFavorit = {}
        Status.SetFavorit = {}
        if type(data) == "table" then
            for _, item in ipairs(data) do
                local id = tonumber(item.id)
                local nama = tostring(item.name or ("Emote #" .. tostring(id)))
                if id and not Status.SetFavorit[id] then
                    Status.SetFavorit[id] = true
                    table.insert(Status.DaftarFavorit, {
                        id   = id,
                        name = nama,
                        l    = string.lower(nama),
                    })
                end
            end
        end
    end

    local function simpanFavorit()
        local ringkas = {}
        for _, item in ipairs(Status.DaftarFavorit) do
            table.insert(ringkas, { id = item.id, name = item.name })
        end
        tulisFileJson(FILE_FAVORIT, ringkas)
    end

    local function tambahEmoteKeDaftar(id, nama)
        id = tonumber(id)
        if not id or Status.SetSemuaEmote[id] then return false end
        local namaBersih = tostring(nama or ("Emote #" .. tostring(id)))
        Status.SetSemuaEmote[id] = true
        table.insert(Status.SemuaEmote, {
            id   = id,
            name = namaBersih,
            l    = string.lower(namaBersih),
        })
        return true
    end

    local function masukkanArrayEmote(daftarItem, gantiCadangan)
        if type(daftarItem) ~= "table" or #daftarItem == 0 then return 0 end

        if gantiCadangan and Status.MasihPakaiCadangan then
            Status.SemuaEmote = {}
            Status.SetSemuaEmote = {}
            Status.MasihPakaiCadangan = false
        end

        local jumlahBaru = 0
        for idx = 1, #daftarItem do
            if Status.SudahDihancurkan then break end
            local item = daftarItem[idx]
            if type(item) == "table" then
                local id = tonumber(item.id or item.Id)
                local nama = item.name or item.Name
                if id and not Status.SetSemuaEmote[id] then
                    local namaBersih = tostring(nama or ("Emote #" .. tostring(id)))
                    Status.SetSemuaEmote[id] = true
                    Status.SemuaEmote[#Status.SemuaEmote + 1] = {
                        id   = id,
                        name = namaBersih,
                        l    = string.lower(namaBersih),
                    }
                    jumlahBaru = jumlahBaru + 1
                end
            end
            if idx % 6000 == 0 then
                task.wait()
            end
        end
        return jumlahBaru
    end

    local function muatCacheEmote()
        local mentah = bacaFileMentah(FILE_CACHE)
        if not mentah then return false, false end

        local daftar = uraiJsonKatalog(mentah)
        if not daftar or #daftar < MIN_CACHE_VALID then
            return false, false
        end

        masukkanArrayEmote(daftar, true)

        local meta = bacaFileJson(FILE_META_CACHE)
        local waktuUpdate = (type(meta) == "table" and tonumber(meta.updatedAt)) or 0
        local masihSegar = (os.time() - waktuUpdate) < UMUR_MAKS_CACHE
        return (#Status.SemuaEmote >= MIN_CACHE_VALID), masihSegar
    end

    local function simpanCacheMentah(jsonMentah)
        if type(jsonMentah) ~= "string" or #jsonMentah < 500 then return end
        tulisFileMentah(FILE_CACHE, jsonMentah)
        tulisFileJson(FILE_META_CACHE, {
            version   = VERSI,
            updatedAt = os.time(),
            count     = #Status.SemuaEmote,
        })
    end

    local function simpanCacheTabel()
        if #Status.SemuaEmote < MIN_CACHE_VALID then return end
        local ringkas = {}
        for idx = 1, #Status.SemuaEmote do
            local item = Status.SemuaEmote[idx]
            ringkas[idx] = { id = item.id, name = item.name }
        end
        tulisFileJson(FILE_CACHE, { data = ringkas })
        tulisFileJson(FILE_META_CACHE, {
            version   = VERSI,
            updatedAt = os.time(),
            count     = #Status.SemuaEmote,
        })
    end

    local function matikanEmoteBawaan()
        pcall(function()
            StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
        end)
    end

    matikanEmoteBawaan()

    local tampilkanNotif

    local function hentikanEmoteAktif(waktuFade)
        if Status.TrackAktif then
            pcall(function()
                Status.TrackAktif:Stop(waktuFade or 0.15)
            end)
            Status.TrackAktif = nil
            Status.IdEmoteAktif = nil
        end
    end

    local function pasangDeteksiGerakKarakter(karakter)
        bersihkanKoneksiKarakter()
        if not karakter then return end

        local humanoid = karakter:FindFirstChildOfClass("Humanoid") or karakter:WaitForChild("Humanoid", 5)
        if not humanoid then return end

        table.insert(Status.KoneksiKarakter, humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(function()
            if Status.TrackAktif and humanoid.MoveDirection.Magnitude > 0.05 then
                hentikanEmoteAktif(0.15)
            end
        end))

        table.insert(Status.KoneksiKarakter, humanoid.Jumping:Connect(function(aktif)
            if aktif and Status.TrackAktif then
                hentikanEmoteAktif(0.1)
            end
        end))

        table.insert(Status.KoneksiKarakter, humanoid.StateChanged:Connect(function(_, statusBaru)
            if not Status.TrackAktif then return end
            if statusBaru == Enum.HumanoidStateType.Climbing
                or statusBaru == Enum.HumanoidStateType.Swimming
                or statusBaru == Enum.HumanoidStateType.Seated
                or statusBaru == Enum.HumanoidStateType.FallingDown
                or statusBaru == Enum.HumanoidStateType.Ragdoll
                or statusBaru == Enum.HumanoidStateType.Dead
                or statusBaru == Enum.HumanoidStateType.Freefall
            then
                hentikanEmoteAktif(0.15)
            end
        end))

        table.insert(Status.KoneksiKarakter, humanoid.Died:Connect(function()
            hentikanEmoteAktif(0)
        end))
    end

    if PemainLokal.Character then
        pasangDeteksiGerakKarakter(PemainLokal.Character)
    end
    catatKoneksi(PemainLokal.CharacterAdded:Connect(function(karakterBaru)
        hentikanEmoteAktif(0)
        pasangDeteksiGerakKarakter(karakterBaru)
    end))

    local function ambilAnimationId(assetId)
        assetId = tonumber(assetId)
        if not assetId then return nil end

        if Status.CacheAnimId[assetId] then
            return Status.CacheAnimId[assetId]
        end

        local ok, daftarObjek = pcall(function()
            return game:GetObjects("rbxassetid://" .. tostring(assetId))
        end)

        if ok and type(daftarObjek) == "table" and #daftarObjek > 0 then
            local animIdKetemu = nil
            for _, obj in ipairs(daftarObjek) do
                if obj:IsA("Animation") and obj.AnimationId ~= "" then
                    animIdKetemu = obj.AnimationId
                else
                    local anim = obj:FindFirstChildWhichIsA("Animation", true)
                    if anim and anim.AnimationId ~= "" then
                        animIdKetemu = anim.AnimationId
                    end
                end
                pcall(function() obj:Destroy() end)
                if animIdKetemu then break end
            end
            if animIdKetemu then
                Status.CacheAnimId[assetId] = animIdKetemu
                return animIdKetemu
            end
        end

        return nil
    end

    local function ikatSiklusTrack(track, idEmote)
        Status.TrackAktif = track
        Status.IdEmoteAktif = idEmote
        pcall(function()
            track:AdjustSpeed(Status.Kecepatan)
        end)
        track.Stopped:Connect(function()
            if Status.TrackAktif == track then
                Status.TrackAktif = nil
                Status.IdEmoteAktif = nil
            end
        end)
    end

    local function putarEmote(itemEmote)
        if not itemEmote or not itemEmote.id then return end

        local karakter = PemainLokal.Character
        if not karakter then
            tampilkanNotif("Karakter belum siap!", WARNA.Bahaya)
            return
        end

        local humanoid = karakter:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            tampilkanNotif("Tidak bisa melakukan emote saat ini.", WARNA.Bahaya)
            return
        end

        if humanoid.RigType == Enum.HumanoidRigType.R6 then
            tampilkanNotif("Avatar R6 terdeteksi — Emote Marketplace membutuhkan R15.", WARNA.Emas)
        end

        local animator = humanoid:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = humanoid
        end

        hentikanEmoteAktif(0.1)

        task.spawn(function()
            local karSaatIni = PemainLokal.Character
            local humSaatIni = karSaatIni and karSaatIni:FindFirstChildOfClass("Humanoid")
            local animSaatIni = humSaatIni and humSaatIni:FindFirstChildOfClass("Animator")
            if not humSaatIni or humSaatIni.Health <= 0 or not animSaatIni or Status.SudahDihancurkan then return end

            local animId = ambilAnimationId(itemEmote.id)
            if animId then
                local animObj = Instance.new("Animation")
                animObj.AnimationId = animId
                local okMuat, track = pcall(function()
                    return animSaatIni:LoadAnimation(animObj)
                end)
                animObj:Destroy()

                if okMuat and track then
                    track.Priority = Enum.AnimationPriority.Action
                    track:Play(0.1)
                    ikatSiklusTrack(track, itemEmote.id)
                    return
                end
            end

            local okNative, hasil1, hasil2 = pcall(function()
                local deskripsi = humSaatIni:FindFirstChildOfClass("HumanoidDescription")
                if deskripsi then
                    deskripsi:AddEmote(tostring(itemEmote.name or itemEmote.id), itemEmote.id)
                end
                return humSaatIni:PlayEmoteAndGetAnimTrackById(itemEmote.id)
            end)

            local trackNative = nil
            if okNative then
                if typeof(hasil1) == "Instance" and hasil1:IsA("AnimationTrack") then
                    trackNative = hasil1
                elseif typeof(hasil2) == "Instance" and hasil2:IsA("AnimationTrack") then
                    trackNative = hasil2
                end
            end

            if trackNative then
                ikatSiklusTrack(trackNative, itemEmote.id)
                return
            end

            local animMentah = Instance.new("Animation")
            animMentah.AnimationId = "rbxassetid://" .. tostring(itemEmote.id)
            local okMentah, trackMentah = pcall(function()
                return animSaatIni:LoadAnimation(animMentah)
            end)
            animMentah:Destroy()

            if okMentah and trackMentah then
                trackMentah.Priority = Enum.AnimationPriority.Action
                trackMentah:Play(0.1)
                ikatSiklusTrack(trackMentah, itemEmote.id)
            else
                tampilkanNotif("Gagal memutar emote: " .. tostring(itemEmote.name), WARNA.Bahaya)
            end
        end)
    end

    local IndukGui = ambilIndukGui()
    local LayarGui = Instance.new("ScreenGui")
    LayarGui.Name = "DiiEmote_UI"
    LayarGui.ResetOnSpawn = false
    LayarGui.IgnoreGuiInset = true
    LayarGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    LayarGui.DisplayOrder = 100
    LayarGui.Parent = IndukGui

    local WadahNotif = Instance.new("Frame")
    WadahNotif.Name = "WadahNotif"
    WadahNotif.AnchorPoint = Vector2.new(0.5, 0)
    WadahNotif.Position = UDim2.new(0.5, 0, 0, 68)
    WadahNotif.Size = UDim2.new(0, 380, 0, 200)
    WadahNotif.BackgroundTransparency = 1
    WadahNotif.ZIndex = 50
    WadahNotif.Parent = LayarGui

    local LayoutNotif = Instance.new("UIListLayout")
    LayoutNotif.SortOrder = Enum.SortOrder.LayoutOrder
    LayoutNotif.HorizontalAlignment = Enum.HorizontalAlignment.Center
    LayoutNotif.Padding = UDim.new(0, 6)
    LayoutNotif.Parent = WadahNotif

    tampilkanNotif = function(pesan, warnaAksen)
        if Status.SudahDihancurkan or not WadahNotif.Parent then return end
        warnaAksen = warnaAksen or WARNA.Aksen

        local kartu = Instance.new("Frame")
        kartu.Size = UDim2.new(0, 0, 0, 34)
        kartu.AutomaticSize = Enum.AutomaticSize.X
        kartu.BackgroundColor3 = Color3.fromRGB(18, 19, 24)
        kartu.BackgroundTransparency = 0.08
        kartu.BorderSizePixel = 0
        kartu.ZIndex = 51
        kartu.Parent = WadahNotif

        local sudut = Instance.new("UICorner")
        sudut.CornerRadius = UDim.new(0, 10)
        sudut.Parent = kartu

        local garis = Instance.new("UIStroke")
        garis.Color = warnaAksen
        garis.Thickness = 1.4
        garis.Transparency = 0.25
        garis.Parent = kartu

        local jarak = Instance.new("UIPadding")
        jarak.PaddingLeft = UDim.new(0, 14)
        jarak.PaddingRight = UDim.new(0, 14)
        jarak.Parent = kartu

        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Size = UDim2.new(0, 0, 1, 0)
        label.AutomaticSize = Enum.AutomaticSize.X
        label.Font = Enum.Font.GothamMedium
        label.TextSize = 13
        label.TextColor3 = WARNA.TeksUtama
        label.Text = tostring(pesan)
        label.ZIndex = 52
        label.Parent = kartu

        kartu.BackgroundTransparency = 1
        label.TextTransparency = 1
        garis.Transparency = 1

        TweenService:Create(kartu, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.08,
        }):Play()
        TweenService:Create(label, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
        TweenService:Create(garis, TweenInfo.new(0.18), { Transparency = 0.25 }):Play()

        task.delay(2.4, function()
            if not kartu or not kartu.Parent then return end
            local animKeluar = TweenService:Create(kartu, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                BackgroundTransparency = 1,
            })
            TweenService:Create(label, TweenInfo.new(0.22), { TextTransparency = 1 }):Play()
            TweenService:Create(garis, TweenInfo.new(0.22), { Transparency = 1 }):Play()
            animKeluar:Play()
            animKeluar.Completed:Wait()
            if kartu and kartu.Parent then
                kartu:Destroy()
            end
        end)
    end

    local TombolIkonEmote = Instance.new("TextButton")
    TombolIkonEmote.Name = "TombolIkonEmote"
    TombolIkonEmote.Text = ""
    TombolIkonEmote.AutoButtonColor = false
    TombolIkonEmote.BackgroundColor3 = Color3.fromRGB(18, 19, 23)
    TombolIkonEmote.BackgroundTransparency = 0.18
    TombolIkonEmote.BorderSizePixel = 0
    TombolIkonEmote.ZIndex = 40
    TombolIkonEmote.Parent = LayarGui

    local SudutIkonEmote = Instance.new("UICorner")
    SudutIkonEmote.CornerRadius = UDim.new(1, 0)
    SudutIkonEmote.Parent = TombolIkonEmote

    local GarisIkonEmote = Instance.new("UIStroke")
    GarisIkonEmote.Color = Color3.fromRGB(95, 100, 118)
    GarisIkonEmote.Thickness = 1.4
    GarisIkonEmote.Transparency = 0.35
    GarisIkonEmote.Parent = TombolIkonEmote

    local LabelSenyum = Instance.new("TextLabel")
    LabelSenyum.Name = "IkonSenyum"
    LabelSenyum.BackgroundTransparency = 1
    LabelSenyum.Size = UDim2.new(1, 0, 1, 0)
    LabelSenyum.Position = UDim2.new(0, 0, 0, -1)
    LabelSenyum.Font = Enum.Font.GothamBold
    LabelSenyum.Text = "☺"
    LabelSenyum.TextColor3 = WARNA.TeksUtama
    LabelSenyum.TextScaled = false
    LabelSenyum.TextSize = 24
    LabelSenyum.ZIndex = 41
    LabelSenyum.Parent = TombolIkonEmote

    local WadahWheel = Instance.new("Frame")
    WadahWheel.Name = "WadahWheel"
    WadahWheel.AnchorPoint = Vector2.new(0.5, 0.5)
    WadahWheel.Position = UDim2.new(0.5, 0, 0.5, 8)
    WadahWheel.Size = UDim2.new(0, 560, 0, 502)
    WadahWheel.BackgroundTransparency = 1
    WadahWheel.Visible = false
    WadahWheel.ZIndex = 10
    WadahWheel.Parent = LayarGui

    local SkalaWheel = Instance.new("UIScale")
    SkalaWheel.Scale = 1
    SkalaWheel.Parent = WadahWheel

    local LabelWatermark = Instance.new("TextLabel")
    LabelWatermark.Name = "Watermark"
    LabelWatermark.AnchorPoint = Vector2.new(0.5, 0)
    LabelWatermark.Position = UDim2.new(0.5, 0, 0, 0)
    LabelWatermark.Size = UDim2.new(0, 320, 0, 22)
    LabelWatermark.BackgroundTransparency = 1
    LabelWatermark.Font = Enum.Font.GothamBold
    LabelWatermark.TextSize = 15
    LabelWatermark.TextColor3 = WARNA.TeksUtama
    LabelWatermark.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    LabelWatermark.TextStrokeTransparency = 0.55
    LabelWatermark.RichText = true
    LabelWatermark.Text = '<font color="#00CFFF">Dii</font>Emote  <font size="11" color="#A8AEBE">v' .. VERSI .. "</font>"
    LabelWatermark.ZIndex = 15
    LabelWatermark.Parent = WadahWheel

    local BingkaiCari = Instance.new("Frame")
    BingkaiCari.Name = "BingkaiCari"
    BingkaiCari.AnchorPoint = Vector2.new(0.5, 0)
    BingkaiCari.Position = UDim2.new(0.5, 0, 0, 26)
    BingkaiCari.Size = UDim2.new(0, 310, 0, 36)
    BingkaiCari.BackgroundColor3 = WARNA.LatarPanel
    BingkaiCari.BackgroundTransparency = 0.1
    BingkaiCari.BorderSizePixel = 0
    BingkaiCari.ZIndex = 15
    BingkaiCari.Parent = WadahWheel

    local SudutCari = Instance.new("UICorner")
    SudutCari.CornerRadius = UDim.new(0, 18)
    SudutCari.Parent = BingkaiCari

    local GarisCari = Instance.new("UIStroke")
    GarisCari.Color = WARNA.GarisPanel
    GarisCari.Thickness = 1.3
    GarisCari.Parent = BingkaiCari

    local IkonCari = Instance.new("TextLabel")
    IkonCari.BackgroundTransparency = 1
    IkonCari.Position = UDim2.new(0, 12, 0, 0)
    IkonCari.Size = UDim2.new(0, 20, 1, 0)
    IkonCari.Font = Enum.Font.GothamBold
    IkonCari.TextSize = 14
    IkonCari.TextColor3 = WARNA.TeksSekunder
    IkonCari.Text = "🔍"
    IkonCari.ZIndex = 16
    IkonCari.Parent = BingkaiCari

    local KotakCari = Instance.new("TextBox")
    KotakCari.Name = "KotakCari"
    KotakCari.BackgroundTransparency = 1
    KotakCari.Position = UDim2.new(0, 36, 0, 0)
    KotakCari.Size = UDim2.new(1, -68, 1, 0)
    KotakCari.Font = Enum.Font.Gotham
    KotakCari.TextSize = 13
    KotakCari.TextColor3 = WARNA.TeksUtama
    KotakCari.PlaceholderColor3 = WARNA.TeksRedup
    KotakCari.PlaceholderText = "Cari nama emote / masukkan ID..."
    KotakCari.Text = ""
    KotakCari.ClearTextOnFocus = false
    KotakCari.TextXAlignment = Enum.TextXAlignment.Left
    KotakCari.ZIndex = 16
    KotakCari.Parent = BingkaiCari

    local TombolHapusCari = Instance.new("TextButton")
    TombolHapusCari.Name = "TombolHapusCari"
    TombolHapusCari.AnchorPoint = Vector2.new(1, 0.5)
    TombolHapusCari.Position = UDim2.new(1, -8, 0.5, 0)
    TombolHapusCari.Size = UDim2.new(0, 22, 0, 22)
    TombolHapusCari.BackgroundColor3 = Color3.fromRGB(45, 47, 56)
    TombolHapusCari.BackgroundTransparency = 0.3
    TombolHapusCari.Font = Enum.Font.GothamBold
    TombolHapusCari.TextSize = 12
    TombolHapusCari.TextColor3 = WARNA.TeksSekunder
    TombolHapusCari.Text = "×"
    TombolHapusCari.Visible = false
    TombolHapusCari.ZIndex = 17
    TombolHapusCari.Parent = BingkaiCari

    local SudutHapusCari = Instance.new("UICorner")
    SudutHapusCari.CornerRadius = UDim.new(1, 0)
    SudutHapusCari.Parent = TombolHapusCari

    local PanelKecepatan = Instance.new("Frame")
    PanelKecepatan.Name = "PanelKecepatan"
    PanelKecepatan.AnchorPoint = Vector2.new(1, 0.5)
    PanelKecepatan.Position = UDim2.new(0.5, -186, 0, 250)
    PanelKecepatan.Size = UDim2.new(0, 86, 0, 76)
    PanelKecepatan.BackgroundColor3 = WARNA.LatarPanel
    PanelKecepatan.BackgroundTransparency = 0.12
    PanelKecepatan.BorderSizePixel = 0
    PanelKecepatan.ZIndex = 15
    PanelKecepatan.Parent = WadahWheel

    local SudutPanelKecepatan = Instance.new("UICorner")
    SudutPanelKecepatan.CornerRadius = UDim.new(0, 14)
    SudutPanelKecepatan.Parent = PanelKecepatan

    local GarisPanelKecepatan = Instance.new("UIStroke")
    GarisPanelKecepatan.Color = WARNA.GarisPanel
    GarisPanelKecepatan.Thickness = 1.3
    GarisPanelKecepatan.Parent = PanelKecepatan

    local JudulKecepatan = Instance.new("TextLabel")
    JudulKecepatan.BackgroundTransparency = 1
    JudulKecepatan.Position = UDim2.new(0, 0, 0, 6)
    JudulKecepatan.Size = UDim2.new(1, 0, 0, 16)
    JudulKecepatan.Font = Enum.Font.GothamBold
    JudulKecepatan.TextSize = 10
    JudulKecepatan.TextColor3 = WARNA.TeksSekunder
    JudulKecepatan.Text = "KECEPATAN"
    JudulKecepatan.ZIndex = 16
    JudulKecepatan.Parent = PanelKecepatan

    local KotakKecepatan = Instance.new("TextBox")
    KotakKecepatan.Name = "KotakKecepatan"
    KotakKecepatan.AnchorPoint = Vector2.new(0.5, 0)
    KotakKecepatan.Position = UDim2.new(0.5, 0, 0, 24)
    KotakKecepatan.Size = UDim2.new(1, -18, 0, 28)
    KotakKecepatan.BackgroundColor3 = Color3.fromRGB(32, 34, 42)
    KotakKecepatan.BorderSizePixel = 0
    KotakKecepatan.Font = Enum.Font.GothamBold
    KotakKecepatan.TextSize = 14
    KotakKecepatan.TextColor3 = WARNA.Aksen
    KotakKecepatan.PlaceholderColor3 = WARNA.TeksRedup
    KotakKecepatan.PlaceholderText = "1"
    KotakKecepatan.Text = tostring(KECEPATAN_DEFAULT)
    KotakKecepatan.ClearTextOnFocus = false
    KotakKecepatan.ZIndex = 16
    KotakKecepatan.Parent = PanelKecepatan

    local SudutKotakKecepatan = Instance.new("UICorner")
    SudutKotakKecepatan.CornerRadius = UDim.new(0, 8)
    SudutKotakKecepatan.Parent = KotakKecepatan

    local PetunjukKecepatan = Instance.new("TextLabel")
    PetunjukKecepatan.BackgroundTransparency = 1
    PetunjukKecepatan.Position = UDim2.new(0, 0, 1, -18)
    PetunjukKecepatan.Size = UDim2.new(1, 0, 0, 14)
    PetunjukKecepatan.Font = Enum.Font.Gotham
    PetunjukKecepatan.TextSize = 9
    PetunjukKecepatan.TextColor3 = WARNA.TeksRedup
    PetunjukKecepatan.Text = "0.05 - 10x"
    PetunjukKecepatan.ZIndex = 16
    PetunjukKecepatan.Parent = PanelKecepatan

    local PanelBintang = Instance.new("Frame")
    PanelBintang.Name = "PanelBintang"
    PanelBintang.AnchorPoint = Vector2.new(0, 0.5)
    PanelBintang.Position = UDim2.new(0.5, 186, 0, 250)
    PanelBintang.Size = UDim2.new(0, 74, 0, 76)
    PanelBintang.BackgroundTransparency = 1
    PanelBintang.ZIndex = 15
    PanelBintang.Parent = WadahWheel

    local TombolBintang = Instance.new("TextButton")
    TombolBintang.Name = "TombolBintang"
    TombolBintang.AnchorPoint = Vector2.new(0.5, 0)
    TombolBintang.Position = UDim2.new(0.5, 0, 0, 4)
    TombolBintang.Size = UDim2.new(0, 52, 0, 52)
    TombolBintang.BackgroundColor3 = WARNA.LatarPanel
    TombolBintang.BackgroundTransparency = 0.1
    TombolBintang.AutoButtonColor = false
    TombolBintang.Font = Enum.Font.GothamBold
    TombolBintang.TextSize = 26
    TombolBintang.TextColor3 = WARNA.TeksSekunder
    TombolBintang.Text = "★"
    TombolBintang.ZIndex = 16
    TombolBintang.Parent = PanelBintang

    local SudutTombolBintang = Instance.new("UICorner")
    SudutTombolBintang.CornerRadius = UDim.new(1, 0)
    SudutTombolBintang.Parent = TombolBintang

    local GarisTombolBintang = Instance.new("UIStroke")
    GarisTombolBintang.Color = WARNA.GarisPanel
    GarisTombolBintang.Thickness = 1.5
    GarisTombolBintang.Parent = TombolBintang

    local LabelBintang = Instance.new("TextLabel")
    LabelBintang.Name = "LabelBintang"
    LabelBintang.BackgroundTransparency = 1
    LabelBintang.Position = UDim2.new(0, 0, 1, -16)
    LabelBintang.Size = UDim2.new(1, 0, 0, 16)
    LabelBintang.Font = Enum.Font.GothamBold
    LabelBintang.TextSize = 10
    LabelBintang.TextColor3 = WARNA.TeksSekunder
    LabelBintang.Text = "FAVORIT"
    LabelBintang.ZIndex = 16
    LabelBintang.Parent = PanelBintang

    local UKURAN_WHEEL = 344
    local UKURAN_TENGAH = 148
    local JARAK_SLOT = 120

    local LingkaranWheel = Instance.new("Frame")
    LingkaranWheel.Name = "LingkaranWheel"
    LingkaranWheel.AnchorPoint = Vector2.new(0.5, 0.5)
    LingkaranWheel.Position = UDim2.new(0.5, 0, 0, 250)
    LingkaranWheel.Size = UDim2.new(0, UKURAN_WHEEL, 0, UKURAN_WHEEL)
    LingkaranWheel.BackgroundColor3 = WARNA.LatarWheel
    LingkaranWheel.BackgroundTransparency = 0.14
    LingkaranWheel.BorderSizePixel = 0
    LingkaranWheel.ZIndex = 11
    LingkaranWheel.Parent = WadahWheel

    local SudutWheel = Instance.new("UICorner")
    SudutWheel.CornerRadius = UDim.new(1, 0)
    SudutWheel.Parent = LingkaranWheel

    local GarisWheel = Instance.new("UIStroke")
    GarisWheel.Color = WARNA.GarisWheel
    GarisWheel.Thickness = 2
    GarisWheel.Parent = LingkaranWheel

    local panjangGaris = (UKURAN_WHEEL - UKURAN_TENGAH) / 2 - 4
    local jarakTengahGaris = (UKURAN_TENGAH / 2) + (panjangGaris / 2)

    for i = 0, 7 do
        local sudutDerajat = 22.5 + (i * 45)
        local radian = math.rad(sudutDerajat - 90)
        local posX = (UKURAN_WHEEL / 2) + math.cos(radian) * jarakTengahGaris
        local posY = (UKURAN_WHEEL / 2) + math.sin(radian) * jarakTengahGaris

        local garis = Instance.new("Frame")
        garis.Name = "Pembagi_" .. tostring(i + 1)
        garis.AnchorPoint = Vector2.new(0.5, 0.5)
        garis.Position = UDim2.new(0, posX, 0, posY)
        garis.Size = UDim2.new(0, 1.5, 0, panjangGaris)
        garis.Rotation = sudutDerajat
        garis.BackgroundColor3 = WARNA.GarisPembagi
        garis.BackgroundTransparency = 0.25
        garis.BorderSizePixel = 0
        garis.ZIndex = 12
        garis.Parent = LingkaranWheel

        local gradasi = Instance.new("UIGradient")
        gradasi.Rotation = 90
        gradasi.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.75),
            NumberSequenceKeypoint.new(0.45, 0.15),
            NumberSequenceKeypoint.new(1, 0.05),
        })
        gradasi.Parent = garis
    end

    local DaftarTombolSlot = {}
    local IndeksSlotHover = nil

    for i = 1, SLOT_PER_HALAMAN do
        local sudutDerajat = (i - 1) * 45
        local radian = math.rad(sudutDerajat - 90)
        local sx = (UKURAN_WHEEL / 2) + math.cos(radian) * JARAK_SLOT
        local sy = (UKURAN_WHEEL / 2) + math.sin(radian) * JARAK_SLOT

        local tombolSlot = Instance.new("TextButton")
        tombolSlot.Name = "Slot_" .. tostring(i)
        tombolSlot.AnchorPoint = Vector2.new(0.5, 0.5)
        tombolSlot.Position = UDim2.new(0, sx, 0, sy)
        tombolSlot.Size = UDim2.new(0, 74, 0, 74)
        tombolSlot.BackgroundColor3 = WARNA.SlotNormal
        tombolSlot.BackgroundTransparency = 0.55
        tombolSlot.BorderSizePixel = 0
        tombolSlot.AutoButtonColor = false
        tombolSlot.Text = ""
        tombolSlot.ZIndex = 14
        tombolSlot.Parent = LingkaranWheel

        local sudutSlot = Instance.new("UICorner")
        sudutSlot.CornerRadius = UDim.new(1, 0)
        sudutSlot.Parent = tombolSlot

        local garisSlot = Instance.new("UIStroke")
        garisSlot.Color = WARNA.Aksen
        garisSlot.Thickness = 2
        garisSlot.Transparency = 1
        garisSlot.Parent = tombolSlot

        local gambarThumb = Instance.new("ImageLabel")
        gambarThumb.Name = "Thumbnail"
        gambarThumb.AnchorPoint = Vector2.new(0.5, 0.5)
        gambarThumb.Position = UDim2.new(0.5, 0, 0.44, 0)
        gambarThumb.Size = UDim2.new(0, 50, 0, 50)
        gambarThumb.BackgroundTransparency = 1
        gambarThumb.ScaleType = Enum.ScaleType.Fit
        gambarThumb.Image = ""
        gambarThumb.ZIndex = 15
        gambarThumb.Parent = tombolSlot

        local namaSlot = Instance.new("TextLabel")
        namaSlot.Name = "NamaSlot"
        namaSlot.AnchorPoint = Vector2.new(0.5, 1)
        namaSlot.Position = UDim2.new(0.5, 0, 1, -4)
        namaSlot.Size = UDim2.new(1, -8, 0, 14)
        namaSlot.BackgroundTransparency = 1
        namaSlot.Font = Enum.Font.GothamMedium
        namaSlot.TextSize = 9
        namaSlot.TextColor3 = WARNA.TeksUtama
        namaSlot.TextTruncate = Enum.TextTruncate.AtEnd
        namaSlot.Text = ""
        namaSlot.ZIndex = 16
        namaSlot.Parent = tombolSlot

        local lencanaFav = Instance.new("TextLabel")
        lencanaFav.Name = "LencanaFav"
        lencanaFav.AnchorPoint = Vector2.new(1, 0)
        lencanaFav.Position = UDim2.new(1, -2, 0, 2)
        lencanaFav.Size = UDim2.new(0, 18, 0, 18)
        lencanaFav.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
        lencanaFav.BackgroundTransparency = 0.2
        lencanaFav.Font = Enum.Font.GothamBold
        lencanaFav.TextSize = 11
        lencanaFav.TextColor3 = WARNA.Emas
        lencanaFav.Text = "★"
        lencanaFav.Visible = false
        lencanaFav.ZIndex = 17
        lencanaFav.Parent = tombolSlot

        local sudutLencana = Instance.new("UICorner")
        sudutLencana.CornerRadius = UDim.new(1, 0)
        sudutLencana.Parent = lencanaFav

        DaftarTombolSlot[i] = {
            Tombol     = tombolSlot,
            Garis      = garisSlot,
            Thumbnail  = gambarThumb,
            LabelNama  = namaSlot,
            LencanaFav = lencanaFav,
            DataEmote  = nil,
        }
    end

    local LingkaranTengah = Instance.new("Frame")
    LingkaranTengah.Name = "LingkaranTengah"
    LingkaranTengah.AnchorPoint = Vector2.new(0.5, 0.5)
    LingkaranTengah.Position = UDim2.new(0.5, 0, 0.5, 0)
    LingkaranTengah.Size = UDim2.new(0, UKURAN_TENGAH, 0, UKURAN_TENGAH)
    LingkaranTengah.BackgroundColor3 = WARNA.LatarTengah
    LingkaranTengah.BackgroundTransparency = 0.04
    LingkaranTengah.BorderSizePixel = 0
    LingkaranTengah.ZIndex = 18
    LingkaranTengah.Parent = LingkaranWheel

    local SudutTengah = Instance.new("UICorner")
    SudutTengah.CornerRadius = UDim.new(1, 0)
    SudutTengah.Parent = LingkaranTengah

    local GarisTengah = Instance.new("UIStroke")
    GarisTengah.Color = WARNA.GarisTengah
    GarisTengah.Thickness = 1.6
    GarisTengah.Parent = LingkaranTengah

    local LabelModeTengah = Instance.new("TextLabel")
    LabelModeTengah.Name = "LabelMode"
    LabelModeTengah.AnchorPoint = Vector2.new(0.5, 0)
    LabelModeTengah.Position = UDim2.new(0.5, 0, 0, 20)
    LabelModeTengah.Size = UDim2.new(1, -24, 0, 14)
    LabelModeTengah.BackgroundTransparency = 1
    LabelModeTengah.Font = Enum.Font.GothamBold
    LabelModeTengah.TextSize = 10
    LabelModeTengah.TextColor3 = WARNA.Aksen
    LabelModeTengah.Text = "SEMUA EMOTE"
    LabelModeTengah.ZIndex = 19
    LabelModeTengah.Parent = LingkaranTengah

    local LabelNamaTengah = Instance.new("TextLabel")
    LabelNamaTengah.Name = "LabelNamaEmote"
    LabelNamaTengah.AnchorPoint = Vector2.new(0.5, 0.5)
    LabelNamaTengah.Position = UDim2.new(0.5, 0, 0.5, 0)
    LabelNamaTengah.Size = UDim2.new(1, -22, 0, 52)
    LabelNamaTengah.BackgroundTransparency = 1
    LabelNamaTengah.Font = Enum.Font.GothamBold
    LabelNamaTengah.TextSize = 13
    LabelNamaTengah.TextWrapped = true
    LabelNamaTengah.TextColor3 = WARNA.TeksUtama
    LabelNamaTengah.Text = "Pilih Emote"
    LabelNamaTengah.ZIndex = 19
    LabelNamaTengah.Parent = LingkaranTengah

    local LabelHalaman = Instance.new("TextLabel")
    LabelHalaman.Name = "LabelHalaman"
    LabelHalaman.AnchorPoint = Vector2.new(0.5, 1)
    LabelHalaman.Position = UDim2.new(0.5, 0, 1, -18)
    LabelHalaman.Size = UDim2.new(1, -26, 0, 18)
    LabelHalaman.BackgroundTransparency = 1
    LabelHalaman.Font = Enum.Font.GothamMedium
    LabelHalaman.TextSize = 11
    LabelHalaman.TextColor3 = WARNA.TeksSekunder
    LabelHalaman.Text = "1 / 1"
    LabelHalaman.ZIndex = 19
    LabelHalaman.Parent = LingkaranTengah

    local BarBawah = Instance.new("Frame")
    BarBawah.Name = "BarBawah"
    BarBawah.AnchorPoint = Vector2.new(0.5, 0)
    BarBawah.Position = UDim2.new(0.5, 0, 0, 434)
    BarBawah.Size = UDim2.new(0, 326, 0, 44)
    BarBawah.BackgroundTransparency = 1
    BarBawah.ZIndex = 15
    BarBawah.Parent = WadahWheel

    local TombolSebelumnya = Instance.new("TextButton")
    TombolSebelumnya.Name = "TombolSebelumnya"
    TombolSebelumnya.AnchorPoint = Vector2.new(0, 0.5)
    TombolSebelumnya.Position = UDim2.new(0, 0, 0.5, 0)
    TombolSebelumnya.Size = UDim2.new(0, 44, 0, 44)
    TombolSebelumnya.BackgroundColor3 = WARNA.TombolNav
    TombolSebelumnya.BackgroundTransparency = 0.08
    TombolSebelumnya.AutoButtonColor = false
    TombolSebelumnya.Font = Enum.Font.GothamBold
    TombolSebelumnya.TextSize = 20
    TombolSebelumnya.TextColor3 = WARNA.TeksUtama
    TombolSebelumnya.Text = "<"
    TombolSebelumnya.ZIndex = 16
    TombolSebelumnya.Parent = BarBawah

    local SudutSebelumnya = Instance.new("UICorner")
    SudutSebelumnya.CornerRadius = UDim.new(1, 0)
    SudutSebelumnya.Parent = TombolSebelumnya

    local GarisSebelumnya = Instance.new("UIStroke")
    GarisSebelumnya.Color = WARNA.GarisPanel
    GarisSebelumnya.Thickness = 1.4
    GarisSebelumnya.Parent = TombolSebelumnya

    local TombolDaftarFav = Instance.new("TextButton")
    TombolDaftarFav.Name = "TombolDaftarFav"
    TombolDaftarFav.AnchorPoint = Vector2.new(0.5, 0.5)
    TombolDaftarFav.Position = UDim2.new(0.5, 0, 0.5, 0)
    TombolDaftarFav.Size = UDim2.new(0, 214, 0, 40)
    TombolDaftarFav.BackgroundColor3 = WARNA.LatarPanel
    TombolDaftarFav.BackgroundTransparency = 0.08
    TombolDaftarFav.AutoButtonColor = false
    TombolDaftarFav.Font = Enum.Font.GothamBold
    TombolDaftarFav.TextSize = 13
    TombolDaftarFav.TextColor3 = WARNA.Emas
    TombolDaftarFav.Text = "★  Favorit (0)"
    TombolDaftarFav.ZIndex = 16
    TombolDaftarFav.Parent = BarBawah

    local SudutDaftarFav = Instance.new("UICorner")
    SudutDaftarFav.CornerRadius = UDim.new(0, 20)
    SudutDaftarFav.Parent = TombolDaftarFav

    local GarisDaftarFav = Instance.new("UIStroke")
    GarisDaftarFav.Color = WARNA.Emas
    GarisDaftarFav.Thickness = 1.4
    GarisDaftarFav.Transparency = 0.35
    GarisDaftarFav.Parent = TombolDaftarFav

    local TombolBerikutnya = Instance.new("TextButton")
    TombolBerikutnya.Name = "TombolBerikutnya"
    TombolBerikutnya.AnchorPoint = Vector2.new(1, 0.5)
    TombolBerikutnya.Position = UDim2.new(1, 0, 0.5, 0)
    TombolBerikutnya.Size = UDim2.new(0, 44, 0, 44)
    TombolBerikutnya.BackgroundColor3 = WARNA.TombolNav
    TombolBerikutnya.BackgroundTransparency = 0.08
    TombolBerikutnya.AutoButtonColor = false
    TombolBerikutnya.Font = Enum.Font.GothamBold
    TombolBerikutnya.TextSize = 20
    TombolBerikutnya.TextColor3 = WARNA.TeksUtama
    TombolBerikutnya.Text = ">"
    TombolBerikutnya.ZIndex = 16
    TombolBerikutnya.Parent = BarBawah

    local SudutBerikutnya = Instance.new("UICorner")
    SudutBerikutnya.CornerRadius = UDim.new(1, 0)
    SudutBerikutnya.Parent = TombolBerikutnya

    local GarisBerikutnya = Instance.new("UIStroke")
    GarisBerikutnya.Color = WARNA.GarisPanel
    GarisBerikutnya.Thickness = 1.4
    GarisBerikutnya.Parent = TombolBerikutnya

    local LabelStatus = Instance.new("TextLabel")
    LabelStatus.Name = "LabelStatus"
    LabelStatus.AnchorPoint = Vector2.new(0.5, 0)
    LabelStatus.Position = UDim2.new(0.5, 0, 0, 482)
    LabelStatus.Size = UDim2.new(0, 360, 0, 16)
    LabelStatus.BackgroundTransparency = 1
    LabelStatus.Font = Enum.Font.Gotham
    LabelStatus.TextSize = 10
    LabelStatus.TextColor3 = WARNA.TeksRedup
    LabelStatus.Text = ""
    LabelStatus.ZIndex = 15
    LabelStatus.Parent = WadahWheel

    local function jagaPosisiIkonDalamLayar()
        local kamera = ambilKamera()
        local ukuranLayar = kamera and kamera.ViewportSize or Vector2.new(1280, 720)
        local lebarTombol = TombolIkonEmote.Size.X.Offset
        local tinggiTombol = TombolIkonEmote.Size.Y.Offset
        local posX = math.clamp(TombolIkonEmote.Position.X.Offset, 6, math.max(6, ukuranLayar.X - lebarTombol - 6))
        local posY = math.clamp(TombolIkonEmote.Position.Y.Offset, 6, math.max(6, ukuranLayar.Y - tinggiTombol - 6))
        TombolIkonEmote.Position = UDim2.new(0, posX, 0, posY)
    end

    local function perbaruiTataLetakResponsif()
        local kamera = ambilKamera()
        local ukuranLayar = kamera and kamera.ViewportSize or Vector2.new(1280, 720)
        local modeMobile = apakahPerangkatMobile() or (ukuranLayar.X < 900)

        local skalaX = (ukuranLayar.X * 0.94) / 560
        local skalaY = (ukuranLayar.Y * 0.86) / 502
        SkalaWheel.Scale = math.clamp(math.min(skalaX, skalaY), 0.48, 1.05)

        if modeMobile then
            local ukuranTombol = math.clamp(math.floor(ukuranLayar.Y * 0.085), 36, 44)
            TombolIkonEmote.Size = UDim2.new(0, ukuranTombol, 0, ukuranTombol)
            LabelSenyum.TextSize = math.floor(ukuranTombol * 0.62)
            if not Status.PosisiIkonKustom then
                TombolIkonEmote.Position = UDim2.new(0, 184, 0, 10)
            end
        else
            TombolIkonEmote.Size = UDim2.new(0, 44, 0, 44)
            LabelSenyum.TextSize = 26
            if not Status.PosisiIkonKustom then
                TombolIkonEmote.Position = UDim2.new(0, 224, 0, 12)
            end
        end

        if Status.PosisiIkonKustom then
            jagaPosisiIkonDalamLayar()
        end
    end

    perbaruiTataLetakResponsif()

    local function pasangPantauUkuranLayar()
        local kamera = ambilKamera()
        if kamera then
            catatKoneksi(kamera:GetPropertyChangedSignal("ViewportSize"):Connect(perbaruiTataLetakResponsif))
        end
    end
    pasangPantauUkuranLayar()
    catatKoneksi(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        perbaruiTataLetakResponsif()
        pasangPantauUkuranLayar()
    end))

    local sedangTahanIkon = false
    local ikonBaruDigeser = false
    local posisiInputAwal = Vector3.new()
    local posisiTombolAwal = UDim2.new()

    catatKoneksi(TombolIkonEmote.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sedangTahanIkon = true
            ikonBaruDigeser = false
            posisiInputAwal = input.Position
            posisiTombolAwal = TombolIkonEmote.Position

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    sedangTahanIkon = false
                end
            end)
        end
    end))

    catatKoneksi(UserInputService.InputChanged:Connect(function(input)
        if not sedangTahanIkon then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            local selisih = input.Position - posisiInputAwal
            if selisih.Magnitude > 6 then
                ikonBaruDigeser = true
                Status.PosisiIkonKustom = true
            end

            if ikonBaruDigeser then
                local kamera = ambilKamera()
                local ukuranLayar = kamera and kamera.ViewportSize or Vector2.new(1280, 720)
                local lebarTombol = TombolIkonEmote.Size.X.Offset
                local tinggiTombol = TombolIkonEmote.Size.Y.Offset

                local baruX = math.clamp(posisiTombolAwal.X.Offset + selisih.X, 6, math.max(6, ukuranLayar.X - lebarTombol - 6))
                local baruY = math.clamp(posisiTombolAwal.Y.Offset + selisih.Y, 6, math.max(6, ukuranLayar.Y - tinggiTombol - 6))
                TombolIkonEmote.Position = UDim2.new(0, baruX, 0, baruY)
            end
        end
    end))

    local function perbaruiTampilanBintang()
        if Status.ModeTampilan == "Favorit" then
            LabelBintang.Text = "UNFAV"
            if Status.ModeBintang then
                TombolBintang.BackgroundColor3 = WARNA.Bahaya
                TombolBintang.TextColor3 = WARNA.TeksUtama
                GarisTombolBintang.Color = WARNA.Bahaya
                GarisWheel.Color = WARNA.Bahaya
                LabelModeTengah.Text = "★ KLIK UTK UNFAV"
                LabelModeTengah.TextColor3 = WARNA.Bahaya
            else
                TombolBintang.BackgroundColor3 = WARNA.LatarPanel
                TombolBintang.TextColor3 = WARNA.TeksSekunder
                GarisTombolBintang.Color = WARNA.GarisPanel
                GarisWheel.Color = WARNA.Emas
                LabelModeTengah.Text = "★ FAVORIT"
                LabelModeTengah.TextColor3 = WARNA.Emas
            end
        else
            LabelBintang.Text = "FAVORIT"
            if Status.ModeBintang then
                TombolBintang.BackgroundColor3 = WARNA.Emas
                TombolBintang.TextColor3 = Color3.fromRGB(20, 20, 24)
                GarisTombolBintang.Color = WARNA.Emas
                GarisWheel.Color = WARNA.Emas
                LabelModeTengah.Text = "★ KLIK UTK FAV"
                LabelModeTengah.TextColor3 = WARNA.Emas
            else
                TombolBintang.BackgroundColor3 = WARNA.LatarPanel
                TombolBintang.TextColor3 = WARNA.TeksSekunder
                GarisTombolBintang.Color = WARNA.GarisPanel
                GarisWheel.Color = WARNA.GarisWheel
                LabelModeTengah.Text = "SEMUA EMOTE"
                LabelModeTengah.TextColor3 = WARNA.Aksen
            end
        end
    end

    local function perbaruiTombolDaftarFav()
        if Status.ModeTampilan == "Favorit" then
            TombolDaftarFav.Text = "←  Semua Emote (" .. formatAngka(#Status.SemuaEmote) .. ")"
            TombolDaftarFav.TextColor3 = WARNA.Aksen
            GarisDaftarFav.Color = WARNA.Aksen
        else
            TombolDaftarFav.Text = "★  Favorit (" .. formatAngka(#Status.DaftarFavorit) .. ")"
            TombolDaftarFav.TextColor3 = WARNA.Emas
            GarisDaftarFav.Color = WARNA.Emas
        end
    end

    local function perbaruiTampilanTengah(itemEmote)
        if itemEmote then
            LabelNamaTengah.Text = itemEmote.name
            LabelNamaTengah.TextColor3 = WARNA.TeksUtama
        else
            if Status.ModeTampilan == "Favorit" and #Status.DaftarFavorit == 0 then
                LabelNamaTengah.Text = "Belum ada Favorit"
                LabelNamaTengah.TextColor3 = WARNA.TeksRedup
            elseif #Status.DaftarTampil == 0 then
                LabelNamaTengah.Text = "Tidak ditemukan"
                LabelNamaTengah.TextColor3 = WARNA.TeksRedup
            else
                LabelNamaTengah.Text = "Pilih Emote"
                LabelNamaTengah.TextColor3 = WARNA.TeksSekunder
            end
        end
    end

    local function gambarHalamanWheel()
        local totalItem = #Status.DaftarTampil
        Status.TotalHalaman = math.max(1, math.ceil(totalItem / SLOT_PER_HALAMAN))
        Status.HalamanSekarang = math.clamp(Status.HalamanSekarang, 1, Status.TotalHalaman)

        LabelHalaman.Text = formatAngka(Status.HalamanSekarang) .. " / " .. formatAngka(Status.TotalHalaman)

        local bisaSebelumnya = Status.HalamanSekarang > 1
        local bisaBerikutnya = Status.HalamanSekarang < Status.TotalHalaman
        TombolSebelumnya.TextTransparency = bisaSebelumnya and 0 or 0.65
        GarisSebelumnya.Transparency = bisaSebelumnya and 0.15 or 0.65
        TombolBerikutnya.TextTransparency = bisaBerikutnya and 0 or 0.65
        GarisBerikutnya.Transparency = bisaBerikutnya and 0.15 or 0.65

        local indeksAwal = (Status.HalamanSekarang - 1) * SLOT_PER_HALAMAN

        for i = 1, SLOT_PER_HALAMAN do
            local slot = DaftarTombolSlot[i]
            local item = Status.DaftarTampil[indeksAwal + i]
            slot.DataEmote = item

            if item then
                slot.Tombol.Visible = true
                slot.Thumbnail.Image = buatUrlThumbnail(item.id)
                slot.LabelNama.Text = item.name
                slot.LencanaFav.Visible = (Status.SetFavorit[item.id] == true)
                slot.Tombol.BackgroundColor3 = WARNA.SlotNormal
                slot.Garis.Transparency = 1
            else
                slot.Tombol.Visible = false
                slot.Thumbnail.Image = ""
                slot.LabelNama.Text = ""
                slot.LencanaFav.Visible = false
            end
        end

        IndeksSlotHover = nil
        perbaruiTampilanBintang()
        perbaruiTombolDaftarFav()
        perbaruiTampilanTengah(nil)
    end

    local function bangunUlangDaftarTampil(resetHalaman)
        local sumber = (Status.ModeTampilan == "Favorit") and Status.DaftarFavorit or Status.SemuaEmote
        local kataKunci = string.lower(string.gsub(Status.KataKunciCari or "", "^%s*(.-)%s*$", "%1"))

        if kataKunci == "" then
            Status.DaftarTampil = sumber
            if resetHalaman then
                Status.HalamanSekarang = 1
            end
            gambarHalamanWheel()
            return
        end

        local hasil = {}
        local sudahAda = {}

        local idAngka = tonumber(kataKunci)
        if idAngka and math.floor(idAngka) == idAngka and idAngka > 0 and Status.ModeTampilan == "Semua" then
            local namaKetemu = Status.CacheNamaId[idAngka]
            if not namaKetemu then
                for idx = 1, #sumber do
                    if sumber[idx].id == idAngka then
                        namaKetemu = sumber[idx].name
                        break
                    end
                end
            end

            sudahAda[idAngka] = true
            hasil[#hasil + 1] = {
                id   = idAngka,
                name = namaKetemu or ("Emote #" .. tostring(idAngka)),
                l    = string.lower(namaKetemu or tostring(idAngka)),
            }

            if not namaKetemu then
                task.spawn(function()
                    local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, idAngka)
                    if ok and type(info) == "table" and info.Name then
                        Status.CacheNamaId[idAngka] = info.Name
                        if not Status.SudahDihancurkan and tonumber(Status.KataKunciCari) == idAngka then
                            bangunUlangDaftarTampil(false)
                        end
                    end
                end)
            end
        end

        if Status.ModeTampilan == "Semua" and Status.KataKunciLive == kataKunci and #Status.HasilCariLive > 0 then
            for idx = 1, #Status.HasilCariLive do
                local item = Status.HasilCariLive[idx]
                if not sudahAda[item.id] then
                    sudahAda[item.id] = true
                    hasil[#hasil + 1] = item
                end
            end
        end

        local batasHasil = 400
        for idx = 1, #sumber do
            local item = sumber[idx]
            if not sudahAda[item.id] then
                if string.find(item.l, kataKunci, 1, true)
                    or (idAngka and string.find(tostring(item.id), kataKunci, 1, true))
                then
                    sudahAda[item.id] = true
                    hasil[#hasil + 1] = item
                    if #hasil >= batasHasil then break end
                end
            end
        end

        if #hasil < 16 and not idAngka then
            local daftarKata = {}
            for kata in string.gmatch(kataKunci, "%w+") do
                if #kata >= 2 then
                    daftarKata[#daftarKata + 1] = kata
                end
            end
            if #daftarKata >= 2 then
                local minimalCocok = math.max(2, #daftarKata - 1)
                for idx = 1, #sumber do
                    local item = sumber[idx]
                    if not sudahAda[item.id] then
                        local cocok = 0
                        for wi = 1, #daftarKata do
                            if string.find(item.l, daftarKata[wi], 1, true) then
                                cocok = cocok + 1
                            end
                        end
                        if cocok >= minimalCocok then
                            sudahAda[item.id] = true
                            hasil[#hasil + 1] = item
                            if #hasil >= 120 then break end
                        end
                    end
                end
            end
        end

        Status.DaftarTampil = hasil
        if resetHalaman then
            Status.HalamanSekarang = 1
        end
        gambarHalamanWheel()
    end

    local function aturBukaWheel(buka)
        if Status.SudahDihancurkan then return end
        Status.Terbuka = buka
        WadahWheel.Visible = buka

        if buka then
            matikanEmoteBawaan()
            GarisIkonEmote.Color = WARNA.Aksen
            GarisIkonEmote.Transparency = 0.05
            LabelSenyum.TextColor3 = WARNA.Aksen
            bangunUlangDaftarTampil(false)
        else
            GarisIkonEmote.Color = Color3.fromRGB(95, 100, 118)
            GarisIkonEmote.Transparency = 0.35
            LabelSenyum.TextColor3 = WARNA.TeksUtama
            if Status.ModeBintang then
                Status.ModeBintang = false
                perbaruiTampilanBintang()
            end
        end
    end

    catatKoneksi(TombolIkonEmote.MouseButton1Click:Connect(function()
        if ikonBaruDigeser then
            ikonBaruDigeser = false
            return
        end
        aturBukaWheel(not Status.Terbuka)
    end))

    catatKoneksi(UserInputService.InputBegan:Connect(function(input, sedangKetik)
        if sedangKetik then return end
        if input.KeyCode == Enum.KeyCode.Period then
            aturBukaWheel(not Status.Terbuka)
        elseif input.KeyCode == Enum.KeyCode.Escape and Status.Terbuka then
            aturBukaWheel(false)
        end
    end))

    catatKoneksi(LingkaranWheel.InputChanged:Connect(function(input)
        if not Status.Terbuka then return end
        if input.UserInputType == Enum.UserInputType.MouseWheel then
            if input.Position.Z > 0 and Status.HalamanSekarang > 1 then
                Status.HalamanSekarang = Status.HalamanSekarang - 1
                gambarHalamanWheel()
            elseif input.Position.Z < 0 and Status.HalamanSekarang < Status.TotalHalaman then
                Status.HalamanSekarang = Status.HalamanSekarang + 1
                gambarHalamanWheel()
            end
        end
    end))

    catatKoneksi(TombolSebelumnya.MouseEnter:Connect(function()
        if Status.HalamanSekarang > 1 then
            TombolSebelumnya.BackgroundColor3 = WARNA.TombolNavHover
            GarisSebelumnya.Color = WARNA.Aksen
        end
    end))
    catatKoneksi(TombolSebelumnya.MouseLeave:Connect(function()
        TombolSebelumnya.BackgroundColor3 = WARNA.TombolNav
        GarisSebelumnya.Color = WARNA.GarisPanel
    end))
    catatKoneksi(TombolSebelumnya.MouseButton1Click:Connect(function()
        if Status.HalamanSekarang > 1 then
            Status.HalamanSekarang = Status.HalamanSekarang - 1
            gambarHalamanWheel()
        end
    end))

    catatKoneksi(TombolBerikutnya.MouseEnter:Connect(function()
        if Status.HalamanSekarang < Status.TotalHalaman then
            TombolBerikutnya.BackgroundColor3 = WARNA.TombolNavHover
            GarisBerikutnya.Color = WARNA.Aksen
        end
    end))
    catatKoneksi(TombolBerikutnya.MouseLeave:Connect(function()
        TombolBerikutnya.BackgroundColor3 = WARNA.TombolNav
        GarisBerikutnya.Color = WARNA.GarisPanel
    end))
    catatKoneksi(TombolBerikutnya.MouseButton1Click:Connect(function()
        if Status.HalamanSekarang < Status.TotalHalaman then
            Status.HalamanSekarang = Status.HalamanSekarang + 1
            gambarHalamanWheel()
        end
    end))

    local function terapkanKecepatanDariInput()
        local hasil = batasiKecepatan(KotakKecepatan.Text)
        Status.Kecepatan = hasil
        KotakKecepatan.Text = formatKecepatan(hasil)
        if Status.TrackAktif then
            pcall(function()
                Status.TrackAktif:AdjustSpeed(Status.Kecepatan)
            end)
        end
    end

    catatKoneksi(KotakKecepatan.FocusLost:Connect(function()
        terapkanKecepatanDariInput()
    end))

    catatKoneksi(TombolBintang.MouseButton1Click:Connect(function()
        Status.ModeBintang = not Status.ModeBintang
        perbaruiTampilanBintang()
        if Status.ModeBintang then
            if Status.ModeTampilan == "Favorit" then
                tampilkanNotif("Mode Unfav aktif — klik emote untuk menghapus dari Favorit.", WARNA.Bahaya)
            else
                tampilkanNotif("Mode Favorit aktif — klik emote yang ingin difavoritkan.", WARNA.Emas)
            end
        end
    end))

    catatKoneksi(TombolDaftarFav.MouseButton1Click:Connect(function()
        Status.ModeBintang = false
        if Status.ModeTampilan == "Semua" then
            Status.ModeTampilan = "Favorit"
        else
            Status.ModeTampilan = "Semua"
        end
        bangunUlangDaftarTampil(true)
    end))

    local function cariLiveMarketplace(kataKunci, idPermintaan)
        local kataNormal = string.lower(string.gsub(kataKunci or "", "^%s*(.-)%s*$", "%1"))
        if #kataNormal < 2 then return end

        local daftarKetemu = {}
        local setKetemu = {}

        pcall(function()
            local param = CatalogSearchParams.new()
            param.AssetTypes = { Enum.AvatarAssetType.EmoteAnimation }
            param.SalesTypeFilter = Enum.SalesTypeFilter.All
            param.IncludeOffSale = true
            param.SearchKeyword = kataKunci
            param.Limit = 30

            local halaman = AvatarEditorService:SearchCatalog(param)
            if halaman then
                local isiHalaman = halaman:GetCurrentPage()
                if type(isiHalaman) == "table" then
                    for _, item in ipairs(isiHalaman) do
                        local id = tonumber(item.Id)
                        local nama = tostring(item.Name or ("Emote #" .. tostring(id)))
                        if id and not setKetemu[id] then
                            setKetemu[id] = true
                            daftarKetemu[#daftarKetemu + 1] = {
                                id   = id,
                                name = nama,
                                l    = string.lower(nama),
                            }
                            tambahEmoteKeDaftar(id, nama)
                        end
                    end
                end
            end
        end)

        if #daftarKetemu == 0 then
            local terencode = HttpService:UrlEncode(kataKunci)
            local daftarUrl = {
                "https://catalog.roproxy.com/v1/search/items/details?Category=12&Subcategory=39&Limit=30&Keyword=" .. terencode,
                "https://catalog.roblox.com/v1/search/items/details?Category=12&Subcategory=39&Limit=30&Keyword=" .. terencode,
            }
            for _, url in ipairs(daftarUrl) do
                local daftar = ambilDataKatalogHttp(url)
                if daftar and #daftar > 0 then
                    for _, item in ipairs(daftar) do
                        local id = tonumber(item.id)
                        local nama = tostring(item.name or ("Emote #" .. tostring(id)))
                        if id and not setKetemu[id] then
                            setKetemu[id] = true
                            daftarKetemu[#daftarKetemu + 1] = {
                                id   = id,
                                name = nama,
                                l    = string.lower(nama),
                            }
                            tambahEmoteKeDaftar(id, nama)
                        end
                    end
                    break
                end
            end
        end

        if not Status.SudahDihancurkan and Status.IdPermintaanCari == idPermintaan and #daftarKetemu > 0 then
            Status.KataKunciLive = kataNormal
            Status.HasilCariLive = daftarKetemu
            LabelStatus.Text = formatAngka(#Status.SemuaEmote) .. " Emote tersedia"
            bangunUlangDaftarTampil(true)
        end
    end

    catatKoneksi(KotakCari:GetPropertyChangedSignal("Text"):Connect(function()
        local teks = KotakCari.Text
        Status.KataKunciCari = teks
        TombolHapusCari.Visible = (#teks > 0)

        if teks == "" then
            Status.KataKunciLive = ""
            Status.HasilCariLive = {}
            bangunUlangDaftarTampil(true)
            return
        end

        Status.IdDebounceCari = Status.IdDebounceCari + 1
        local idDebounceIni = Status.IdDebounceCari
        task.delay(0.08, function()
            if not Status.SudahDihancurkan and Status.IdDebounceCari == idDebounceIni then
                bangunUlangDaftarTampil(true)
            end
        end)

        local teksRapih = string.gsub(teks, "^%s*(.-)%s*$", "%1")
        if Status.ModeTampilan == "Semua" and #teksRapih >= 2 and not tonumber(teksRapih) then
            Status.IdPermintaanCari = Status.IdPermintaanCari + 1
            local idPermintaanIni = Status.IdPermintaanCari
            task.delay(0.45, function()
                if not Status.SudahDihancurkan and Status.IdPermintaanCari == idPermintaanIni then
                    cariLiveMarketplace(teksRapih, idPermintaanIni)
                end
            end)
        end
    end))

    catatKoneksi(TombolHapusCari.MouseButton1Click:Connect(function()
        KotakCari.Text = ""
    end))

    for i = 1, SLOT_PER_HALAMAN do
        local slot = DaftarTombolSlot[i]

        catatKoneksi(slot.Tombol.MouseEnter:Connect(function()
            if not slot.DataEmote then return end
            IndeksSlotHover = i
            if Status.ModeBintang then
                if Status.ModeTampilan == "Favorit" then
                    slot.Tombol.BackgroundColor3 = WARNA.SlotModeUnfav
                    slot.Garis.Color = WARNA.Bahaya
                else
                    slot.Tombol.BackgroundColor3 = WARNA.SlotModeFav
                    slot.Garis.Color = WARNA.Emas
                end
            else
                slot.Tombol.BackgroundColor3 = WARNA.SlotHover
                slot.Garis.Color = WARNA.Aksen
            end
            slot.Garis.Transparency = 0.1
            perbaruiTampilanTengah(slot.DataEmote)
        end))

        catatKoneksi(slot.Tombol.MouseLeave:Connect(function()
            slot.Tombol.BackgroundColor3 = WARNA.SlotNormal
            slot.Garis.Transparency = 1
            if IndeksSlotHover == i then
                IndeksSlotHover = nil
                perbaruiTampilanTengah(nil)
            end
        end))

        catatKoneksi(slot.Tombol.MouseButton1Click:Connect(function()
            local item = slot.DataEmote
            if not item then return end

            perbaruiTampilanTengah(item)

            if Status.ModeBintang then
                if Status.ModeTampilan == "Favorit" then
                    if Status.SetFavorit[item.id] then
                        Status.SetFavorit[item.id] = nil
                        for idx, fav in ipairs(Status.DaftarFavorit) do
                            if fav.id == item.id then
                                table.remove(Status.DaftarFavorit, idx)
                                break
                            end
                        end
                        simpanFavorit()
                        tampilkanNotif('Emote "' .. item.name .. '" dihapus dari Favorit.', WARNA.Bahaya)
                        bangunUlangDaftarTampil(false)
                    end
                else
                    if Status.SetFavorit[item.id] then
                        tampilkanNotif('Emote "' .. item.name .. '" sudah ada di Favorit!', WARNA.Emas)
                    else
                        Status.SetFavorit[item.id] = true
                        table.insert(Status.DaftarFavorit, {
                            id   = item.id,
                            name = item.name,
                            l    = string.lower(item.name),
                        })
                        simpanFavorit()
                        slot.LencanaFav.Visible = true
                        perbaruiTombolDaftarFav()
                        tampilkanNotif('Emote "' .. item.name .. '" berhasil difavoritkan! ★', WARNA.Sukses)
                    end
                end
            else
                terapkanKecepatanDariInput()
                putarEmote(item)
                aturBukaWheel(false)
            end
        end))
    end

    local function muatLewatJsonRemote()
        for _, url in ipairs(URL_JSON_EMOTE_REMOTE) do
            if Status.SudahDihancurkan then return false end
            local mentah = ambilTeksHttp(url)
            if mentah and #mentah > 1000 then
                local daftar = uraiJsonKatalog(mentah)
                if daftar and #daftar >= MIN_CACHE_VALID then
                    LabelStatus.Text = "Memproses " .. formatAngka(#daftar) .. " emote Marketplace..."
                    masukkanArrayEmote(daftar, true)
                    simpanCacheMentah(mentah)
                    return true
                end
            end
        end
        return false
    end

    local function muatLewatAvatarEditorService()
        local daftarUrutan = {
            Enum.CatalogSortType.Relevance,
            Enum.CatalogSortType.BestSelling,
            Enum.CatalogSortType.MostFavorited,
            Enum.CatalogSortType.RecentlyCreated,
        }

        local berhasilDapat = false
        for _, urutan in ipairs(daftarUrutan) do
            if Status.SudahDihancurkan then break end
            pcall(function()
                local param = CatalogSearchParams.new()
                param.AssetTypes = { Enum.AvatarAssetType.EmoteAnimation }
                param.SalesTypeFilter = Enum.SalesTypeFilter.All
                param.IncludeOffSale = true
                param.SortType = urutan
                param.Limit = 30

                local halaman = AvatarEditorService:SearchCatalog(param)
                local noHal = 0
                while halaman and noHal < 34 and not Status.SudahDihancurkan do
                    local isi = halaman:GetCurrentPage()
                    if type(isi) == "table" and #isi > 0 then
                        masukkanArrayEmote(isi, true)
                        berhasilDapat = true
                    else
                        break
                    end

                    noHal = noHal + 1
                    if noHal == 1 or noHal % 3 == 0 then
                        if not Status.SudahDihancurkan then
                            LabelStatus.Text = "Memuat katalog Roblox: " .. formatAngka(#Status.SemuaEmote) .. "..."
                            if Status.Terbuka and Status.ModeTampilan == "Semua" and Status.KataKunciCari == "" then
                                bangunUlangDaftarTampil(false)
                            end
                        end
                    end

                    if halaman.IsFinished then break end
                    local okLanjut = pcall(function()
                        halaman:AdvanceToNextPageAsync()
                    end)
                    if not okLanjut then break end
                    task.wait(0.18)
                end
            end)
        end

        if berhasilDapat then
            simpanCacheTabel()
        end
        return berhasilDapat
    end

    local function muatLewatCatalogApi()
        local daftarHost = {
            "https://catalog.roproxy.com/v1/search/items/details?Category=12&Subcategory=39&Limit=30",
            "https://catalog.roblox.com/v1/search/items/details?Category=12&Subcategory=39&Limit=30",
        }
        local daftarSort = { 0, 2, 1, 3 }
        local hostAktif = nil

        for _, host in ipairs(daftarHost) do
            local daftar = ambilDataKatalogHttp(host .. "&SortType=0")
            if daftar and #daftar > 0 then
                hostAktif = host
                break
            end
        end

        if not hostAktif then return false end

        local berhasilDapat = false
        for _, tipeSort in ipairs(daftarSort) do
            if Status.SudahDihancurkan then break end
            local cursor = ""
            local hal = 0
            local urlDasar = hostAktif .. "&SortType=" .. tostring(tipeSort)

            while hal < 34 and not Status.SudahDihancurkan do
                local url = (cursor ~= "") and (urlDasar .. "&Cursor=" .. HttpService:UrlEncode(cursor)) or urlDasar
                local daftar, nextCursor, kode = ambilDataKatalogHttp(url)
                if not daftar and kode == 429 then
                    task.wait(1.5)
                    daftar, nextCursor = ambilDataKatalogHttp(url)
                end
                if not daftar or #daftar == 0 then break end

                masukkanArrayEmote(daftar, true)
                berhasilDapat = true
                hal = hal + 1
                cursor = nextCursor or ""

                if hal == 1 or hal % 3 == 0 then
                    if not Status.SudahDihancurkan then
                        LabelStatus.Text = "Memuat Catalog API: " .. formatAngka(#Status.SemuaEmote) .. "..."
                        if Status.Terbuka and Status.ModeTampilan == "Semua" and Status.KataKunciCari == "" then
                            bangunUlangDaftarTampil(false)
                        end
                    end
                end

                if cursor == "" then break end
                task.wait(0.2)
            end
        end

        if berhasilDapat then
            simpanCacheTabel()
        end
        return berhasilDapat
    end

    local function muatKatalogMarketplaceAsync()
        if Status.SedangMuatKatalog then return end
        Status.SedangMuatKatalog = true

        task.spawn(function()
            if not Status.SudahDihancurkan then
                LabelStatus.Text = "Mengunduh database emote Marketplace..."
            end

            local berhasil = muatLewatJsonRemote()

            if not berhasil and not Status.SudahDihancurkan then
                LabelStatus.Text = "Memuat via Roblox AvatarEditorService..."
                berhasil = muatLewatAvatarEditorService()
            end

            if not berhasil and not Status.SudahDihancurkan then
                LabelStatus.Text = "Memuat via Catalog API..."
                berhasil = muatLewatCatalogApi()
            end

            Status.SedangMuatKatalog = false
            if not Status.SudahDihancurkan then
                LabelStatus.Text = formatAngka(#Status.SemuaEmote) .. " Emote tersedia"
                bangunUlangDaftarTampil(false)
                if berhasil and #Status.SemuaEmote >= MIN_CACHE_VALID then
                    tampilkanNotif("Berhasil memuat " .. formatAngka(#Status.SemuaEmote) .. " Emote Marketplace!", WARNA.Sukses)
                end
            end
        end)
    end

    muatFavorit()

    for _, item in ipairs(EMOTE_CADANGAN) do
        tambahEmoteKeDaftar(item.id, item.name)
    end
    bangunUlangDaftarTampil(true)

    task.spawn(function()
        local adaCache, masihSegar = muatCacheEmote()
        if adaCache and not Status.SudahDihancurkan then
            LabelStatus.Text = formatAngka(#Status.SemuaEmote) .. " Emote tersedia (cache)"
            bangunUlangDaftarTampil(true)
            if not masihSegar then
                muatKatalogMarketplaceAsync()
            end
        else
            muatKatalogMarketplaceAsync()
        end
    end)

    tampilkanNotif("DiiEmote v" .. VERSI .. " aktif! Tekan ( . ) atau geser/klik ikon ☺.", WARNA.Aksen)

    lingkungan.DiiEmoteCleanup = function()
        Status.SudahDihancurkan = true
        hentikanEmoteAktif(0)
        bersihkanKoneksiKarakter()
        for _, koneksi in ipairs(Status.DaftarKoneksi) do
            pcall(function() koneksi:Disconnect() end)
        end
        table.clear(Status.DaftarKoneksi)
        if LayarGui and LayarGui.Parent then
            LayarGui:Destroy()
        end
    end
end

Inv.diiEmoteLauncher = function()
    clearContent()
    label("🕺  DiiEmote")
    local info = label("Roda emote dengan 62.000+ emote Marketplace, favorit, pencarian, "
        .. "dan kecepatan animasi 0.05x - 10x.")
    info.Font = Enum.Font.Gotham
    info.TextSize = 12
    info.TextColor3 = GREY

    local status = label("")
    status.Font = Enum.Font.GothamSemibold
    status.TextSize = 12
    local function paint()
        if shared.DiiEmoteOn then
            status.Text = "Status: AKTIF ✅  (klik ikon ☺ di layar atau tekan tombol titik  .  )"
            status.TextColor3 = Color3.fromRGB(90, 220, 140)
        else
            status.Text = "Status: belum aktif"
            status.TextColor3 = GREY
        end
    end
    paint()

    button("▶  Jalankan DiiEmote", function()
        if shared.DiiEmoteOn then
            toast("DiiEmote sudah aktif")
            return
        end
        shared.DiiEmoteOn = true
        task.spawn(function()
            local ok, err = pcall(Inv.diiEmoteRun)
            if not ok then
                shared.DiiEmoteOn = false
                warn("[DiiUi HUB] DiiEmote error: " .. tostring(err))
                toast("DiiEmote error, lihat console (F9)")
            else
                toast("DiiEmote aktif!")
            end
            if status and status.Parent then paint() end
        end)
        paint()
    end)

    button("■  Matikan DiiEmote", function()
        local env = (type(getgenv) == "function" and getgenv()) or _G
        if type(env.DiiEmoteCleanup) == "function" then
            pcall(env.DiiEmoteCleanup)
        end
        pcall(function()
            game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, true)
        end)
        shared.DiiEmoteOn = false
        paint()
        toast("DiiEmote dimatikan")
    end)

    label("Tips: klik ★ lalu pilih emote untuk memfavoritkan. Emote berhenti otomatis saat karakter bergerak. "
        .. "Emote Marketplace butuh avatar R15.").TextSize = 12
end

--====================================
-- MENU GABUNGAN: 1 menu di sidebar, di dalamnya ada pilihan sub-menu
--====================================
local function makeMergedTab(sections)
    local sel = 1
    local self
    local function header()
        for i, sec in ipairs(sections) do
            local b = button((i == sel and "▶  " or "◻  ") .. sec.name, function()
                if sel ~= i then
                    sel = i
                    self()
                end
            end, {noKey = true})
            b.BackgroundColor3 = (i == sel) and Color3.fromRGB(40, 150, 90) or Color3.fromRGB(65, 39, 105)
        end
    end
    self = function()
        shared.DiiMergeHeader = header
        shared.DiiMergeOwner = self
        shared.DiiMergeCur = sections[sel].fn
        sections[sel].fn()
    end
    return self
end

-- true kalau `fn` sedang tampil, baik sebagai tab sendiri maupun sebagai sub-menu di menu gabungan
Inv.isActive = function(fn)
    if fn == nil or ActiveTab == nil then return false end
    if ActiveTab == fn then return true end
    return shared.DiiMergeOwner == ActiveTab and shared.DiiMergeCur == fn
end

Inv.tpSpecTab = makeMergedTab({
    {name = "📍  Teleport Pemain", fn = teleportTab},
    {name = "◉  Spectator", fn = spectatorTab},
})
Inv.antiMenuTab = makeMergedTab({
    {name = "🛡  Anti Lag / Crash", fn = antiLagTab},
    {name = "🛡  Anti AFK / Mic", fn = Inv.antiTab},
})
Inv.alatTab = makeMergedTab({
    {name = "🌊  Jalan di Air", fn = Inv.waterTab},
    {name = "🔒  Shift Lock", fn = Inv.shiftLockTab},
})

Inv.newEmoteTab = makeMergedTab({
    {name = "🕺  Roda Emote (DiiEmote)", fn = Inv.diiEmoteLauncher},
    {name = "🏃  Animasi (Idle / Walk / Run / dll)", fn = Inv.animTab},
})

-- PENGGUNA SC: daftar semua pengguna script (display name + foto profil + status main)
-- Owner: Bapex1708. Sisanya otomatis masuk ke daftar Player / Pengguna.
-- Status: 🟢 di server ini / 🟢 main di game lain (tap = susul server) / 🔵 online / ⚫ offline.
;(function()
    local HttpService = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    local OWNER_NAME = "Bapex1708"
    local P = {Cache = {}, Pres = {}, Subs = {}, Fetching = false, Loop = false,
        Last = nil, ApiOk = false, FriendOk = false, TapCopy = false}

    local function requestFn()
        return (syn and syn.request) or (http and http.request) or http_request or request
    end

    local function httpGet(url)
        local req = requestFn()
        if req then
            local ok, res = pcall(req, {Url = url, Method = "GET"})
            if ok and type(res) == "table" and res.Body then return res.Body end
        end
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok then return body end
    end

    -- ID pendek ala daftar server Roblox: 4 awal + "-" + 4 akhir Job ID
    local function shortId(id)
        id = tostring(id or ""):lower()
        return id:sub(1, 4) .. "-" .. id:sub(-4)
    end

    local function inServer(name)
        local w = string.lower(name)
        for _, pl in ipairs(Players:GetPlayers()) do
            if string.lower(pl.Name) == w then return pl end
        end
    end

    local function resolve(name)
        local key = string.lower(name)
        local c = P.Cache[key]
        if c and c.Done then return c end
        c = c or {Name = name, DisplayName = name, UserId = 0}
        local pl = inServer(name)
        if pl then
            c.Name, c.DisplayName, c.UserId = pl.Name, pl.DisplayName, pl.UserId
        else
            local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(name) end)
            if ok and type(id) == "number" then c.UserId = id end
            if c.UserId ~= 0 then
                local body = httpGet("https://users.roblox.com/v1/users/" .. c.UserId)
                local ok2, data = pcall(function() return HttpService:JSONDecode(body or "") end)
                if ok2 and type(data) == "table" then
                    if data.displayName and data.displayName ~= "" then c.DisplayName = data.displayName end
                    if data.name and data.name ~= "" then c.Name = data.name end
                end
            end
        end
        c.Done = c.UserId ~= 0
        P.Cache[key] = c
        return c
    end

    local function userList()
        local owner, others, seen = nil, {}, {}
        for _, n in ipairs(AllowedUsernames) do
            local name = string.gsub(tostring(n), "%s+", "")
            local key = string.lower(name)
            if name ~= "" and not seen[key] then
                seen[key] = true
                if key == string.lower(OWNER_NAME) then owner = name else others[#others + 1] = name end
            end
        end
        return owner or OWNER_NAME, others
    end

    -- BACA STATUS: (1) satu server denganmu, (2) teman akunmu yang online (lengkap dgn server),
    -- (3) presence API Roblox untuk sisanya (butuh executor yang bisa request ber-login)
    local function fetchPresence(owner, others)
        local names = {owner}
        for _, n in ipairs(others) do names[#names + 1] = n end

        local friends = {}
        P.FriendOk = false
        pcall(function()
            local res = LP:GetFriendsOnline(200)
            if type(res) == "table" then
                P.FriendOk = true
                for _, f in ipairs(res) do
                    friends[string.lower(tostring(f.UserName or f.Username or ""))] = f
                end
            end
        end)

        local need = {}
        for _, n in ipairs(names) do
            local k = string.lower(n)
            local c = P.Cache[k]
            if not inServer(n) and not friends[k] and c and c.UserId ~= 0 then
                need[#need + 1] = c.UserId
            end
        end

        local api = {}
        local req = requestFn()
        P.ApiOk = false
        if req and #need > 0 then
            for i = 1, #need, 50 do
                local chunk = {}
                for j = i, math.min(i + 49, #need) do chunk[#chunk + 1] = need[j] end
                local ok, r = pcall(req, {
                    Url = "https://presence.roblox.com/v1/presence/users",
                    Method = "POST",
                    Headers = {["Content-Type"] = "application/json"},
                    Body = HttpService:JSONEncode({userIds = chunk}),
                })
                if ok and type(r) == "table" and r.Body then
                    local ok2, data = pcall(function() return HttpService:JSONDecode(r.Body) end)
                    if ok2 and type(data) == "table" and type(data.userPresences) == "table" then
                        P.ApiOk = true
                        for _, u in ipairs(data.userPresences) do api[u.userId] = u end
                    end
                end
            end
        end

        local out = {}
        for _, n in ipairs(names) do
            local k = string.lower(n)
            local e
            if inServer(n) then
                e = {st = "same"}
            elseif friends[k] then
                local f = friends[k]
                local inGame = f.GameId and f.GameId ~= "" and f.PlaceId and f.PlaceId ~= 0
                if inGame then
                    e = {st = (f.GameId == game.JobId) and "same" or "game",
                        loc = f.LastLocation, placeId = f.PlaceId, gameId = f.GameId}
                else
                    e = {st = "online", loc = f.LastLocation}
                end
            else
                local c = P.Cache[k]
                local u = c and api[c.UserId]
                if u then
                    local t = u.userPresenceType
                    local pid = u.placeId or u.rootPlaceId
                    if t == 2 then
                        if u.gameId and pid then
                            e = {st = (u.gameId == game.JobId) and "same" or "game",
                                loc = u.lastLocation, placeId = pid, gameId = u.gameId}
                        else
                            e = {st = "nogame", loc = u.lastLocation}
                        end
                    elseif t == 1 or t == 3 then
                        e = {st = "online", loc = u.lastLocation}
                    else
                        e = {st = "offline"}
                    end
                end
            end
            out[k] = e or {st = "unknown"}
        end
        P.Pres = out
    end

    local function subText(e)
        e = e or {st = "unknown"}
        local tap = P.TapCopy and "📋 tap = salin profil" or "🚪 tap = susul ke server"
        if e.st == "same" then
            return "🟢 Di server ini  •  " .. (P.TapCopy and "📋 tap = salin profil" or "satu server denganmu")
        elseif e.st == "game" then
            local where = (e.loc and e.loc ~= "") and e.loc or "sebuah game"
            local other = (e.placeId ~= game.PlaceId) and "  (game lain)" or ""
            return "🟢 Main: " .. where .. other .. "\n" .. tap .. "  •  " .. shortId(e.gameId)
        elseif e.st == "nogame" then
            return "🟡 Sedang main" .. ((e.loc and e.loc ~= "") and (": " .. e.loc) or "")
                .. "\nserver tidak terbaca (privasi join dia)"
        elseif e.st == "online" then
            return "🔵 Online" .. ((e.loc and e.loc ~= "") and ("  •  " .. e.loc) or "")
                .. "\n(tidak sedang di dalam game)"
        elseif e.st == "offline" then
            return "⚫ Offline"
        end
        return "⚪ Status tidak terbaca"
    end

    local ORDER = {same = 1, game = 2, nogame = 3, online = 4, offline = 5, unknown = 6}

    local function tapUser(name)
        local k = string.lower(name)
        local e = P.Pres[k]
        if not P.TapCopy and e then
            if e.st == "same" then
                toast("Kamu sudah satu server dengan " .. name)
                return
            elseif e.st == "game" and e.gameId and e.placeId then
                if e.gameId == game.JobId then toast("Kamu sudah satu server dengan " .. name) return end
                toast("Menyusul " .. name .. "...")
                local ok, err = pcall(function()
                    TeleportService:TeleportToPlaceInstance(e.placeId, e.gameId, LP)
                end)
                if not ok then toast("Gagal: " .. tostring(err):sub(1, 60)) end
                return
            end
        end
        local cur = P.Cache[k]
        if not (cur and cur.UserId ~= 0) then toast("Profil belum termuat, tekan Muat ulang") return end
        local link = "https://www.roblox.com/users/" .. cur.UserId .. "/profile"
        if setclipboard then
            setclipboard(link)
            toast("Link profil disalin: " .. cur.Name)
        else
            toast(cur.DisplayName .. " (@" .. cur.Name .. ")")
        end
    end

    local function refreshSubs()
        for k, lbl in pairs(P.Subs) do
            if lbl.Parent then lbl.Text = subText(P.Pres[k]) end
        end
    end

    local function doFetch()
        if P.Fetching then return end
        P.Fetching = true
        local owner, others = userList()
        local newly = false
        local function res(n)
            local c = P.Cache[string.lower(n)]
            if not (c and (c.Done or c.Tried)) then
                newly = true
                resolve(n)
                local c2 = P.Cache[string.lower(n)]
                if c2 then c2.Tried = true end
            end
        end
        res(owner)
        for _, n in ipairs(others) do res(n) end
        pcall(fetchPresence, owner, others)
        P.Fetching = false
        P.Last = os.clock()
        if Gui.Parent and Inv.isActive(Inv.penggunaTab) then
            if newly then Inv.penggunaTab() else refreshSubs() end
        end
    end

    -- segarkan status tiap 20 detik selama tab Pengguna SC terbuka
    local function startLoop()
        if P.Loop then return end
        P.Loop = true
        task.spawn(function()
            while Gui.Parent do
                task.wait(20)
                if Inv.isActive(Inv.penggunaTab) and not P.Fetching then doFetch() end
            end
            P.Loop = false
        end)
    end

    Inv.penggunaTab = function()
        clearContent()
        P.Subs = {}
        local owner, others = userList()

        -- urutkan: yang bisa disusul / online dulu
        table.sort(others, function(a, b)
            local ea, eb = P.Pres[string.lower(a)], P.Pres[string.lower(b)]
            local oa, ob = ORDER[(ea and ea.st) or "unknown"], ORDER[(eb and eb.st) or "unknown"]
            if oa ~= ob then return oa < ob end
            return string.lower(a) < string.lower(b)
        end)

        local function addCard(name)
            local k = string.lower(name)
            local c = P.Cache[k] or {Name = name, DisplayName = name, UserId = 0}
            local card, sub = Inv.PlayerCard(c, subText(P.Pres[k]), function() tapUser(name) end)
            card.Size = UDim2.new(1, -5, 0, 68)
            sub.Size = UDim2.new(1, -66, 0, 34)
            sub.TextWrapped = true
            sub.TextTruncate = Enum.TextTruncate.None
            sub.TextYAlignment = Enum.TextYAlignment.Top
            P.Subs[k] = sub
        end

        local live, joinable = 0, 0
        for _, e in pairs(P.Pres) do
            if e.st == "same" or e.st == "game" or e.st == "nogame" or e.st == "online" then live = live + 1 end
            if e.st == "game" then joinable = joinable + 1 end
        end

        label("👑 OWNER")
        addCard(owner)

        label("👥 PLAYER / PENGGUNA  (" .. #others .. ")")
        local sum = label(P.Last and ("🟢 " .. live .. " online  •  🚪 " .. joinable .. " bisa disusul ke server")
            or "⏳ Membaca status online...")
        sum.Font = Enum.Font.Gotham
        sum.TextSize = 12
        sum.TextColor3 = GREY
        for _, n in ipairs(others) do addCard(n) end

        button(P.TapCopy and "👆  Tap kartu: SALIN PROFIL  (ketuk → ganti ke Susul server)"
            or "👆  Tap kartu: SUSUL SERVER  (ketuk → ganti ke Salin profil)", function()
            P.TapCopy = not P.TapCopy
            Inv.penggunaTab()
        end)
        button("🔄  Muat ulang profil & status", function()
            for k, c in pairs(P.Cache) do if not c.Done then P.Cache[k] = nil end end
            P.Last = nil
            task.spawn(doFetch)
            toast("Memuat ulang status...")
        end)

        local note = label("")
        note.Font = Enum.Font.Gotham
        note.TextSize = 11
        note.TextColor3 = GREY
        if P.ApiOk then
            note.Text = "Status teman dibaca dari daftar teman akunmu; non-teman lewat presence API. "
                .. "Susul server hanya bisa kalau dia mengizinkan orang bergabung (privasi join)."
        else
            note.Text = "Server tujuan paling akurat untuk TEMAN akunmu. Pengguna non-teman tampil ⚪ jika "
                .. "executor-mu tidak bisa request ber-login ke presence API Roblox. "
                .. "Susul server hanya bisa kalau dia mengizinkan orang bergabung."
        end

        if not P.Last or os.clock() - P.Last > 20 then task.spawn(doFetch) end
        startLoop()
    end
end)()

--====================================
-- VD (Violence District): ESP Survivor, Auto Aim, Auto Parry  +  menu KEYBIND
-- Catatan: deteksi tim membaca Team / atribut pemain. Kalau game tidak memakai Team,
-- ganti "Mode deteksi" ke "Semua pemain".
--====================================
;(function() -- blok dipisah agar tidak melebihi batas 200 variabel lokal
    local RS = game:GetService("RunService")
    local GuiService = game:GetService("GuiService")
    local VIM
    pcall(function() VIM = game:GetService("VirtualInputManager") end)
    local KB = shared.DiiKB

    local V = {
        Mode = "Auto",
        ESP = false, ESPNames = true, ESPDist = true,
        Aim = false, AimTarget = "Survivor", AimPart = "Head", AimFov = 200, AimSmooth = 0.35,
        AimMaxDist = 250, AimWall = true, AimRMB = false, AimRing = true,
        Parry = false, ParryRange = 14, ParryDelay = 0.05, ParryCooldown = 0.8, ParryTool = true,
        ParryCount = 0, ParryLast = nil,
        Marks = {},
    }
    local PARRY_KEY_ID = "__vd_parrykey"
    local function parryKey()
        return (KB and KB.Binds[PARRY_KEY_ID]) or "Q"
    end

    ------------------------------------------------
    -- deteksi peran (Survivor / Killer)
    ------------------------------------------------
    local function classify(s)
        s = string.lower(tostring(s or ""))
        if s == "" then return nil end
        if s:find("killer", 1, true) or s:find("murder", 1, true) or s:find("hunter", 1, true) then return "killer" end
        if s:find("survivor", 1, true) then return "survivor" end
        if s:find("spectat", 1, true) or s:find("lobby", 1, true) or s:find("dead", 1, true) then return "other" end
        return nil
    end
    local function roleOf(pl)
        local r = pl.Team and classify(pl.Team.Name)
        if r then return r end
        for _, key in ipairs({"Role", "Team", "Class"}) do
            local a = pl:GetAttribute(key)
            if type(a) == "string" then
                r = classify(a)
                if r then return r end
            end
        end
        return "unknown"
    end
    local function isSurvivor(pl)
        if V.Mode == "Semua" then return true end
        local r = roleOf(pl)
        return r == "survivor" or r == "unknown"
    end
    local function isKiller(pl)
        if V.Mode == "Semua" then return true end
        return roleOf(pl) == "killer"
    end
    local function alive(pl)
        local ch = pl.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if ch and hum and hrp and hum.Health > 0 then return ch, hum, hrp end
        return nil
    end

    ------------------------------------------------
    -- ESP
    ------------------------------------------------
    local function clearMark(pl)
        local m = V.Marks[pl]
        if m then
            pcall(function() m.hl:Destroy() end)
            pcall(function() m.bb:Destroy() end)
            V.Marks[pl] = nil
        end
    end
    local function clearAll()
        for pl in pairs(table.clone(V.Marks)) do clearMark(pl) end
    end

    local function mark(pl, ch, hum, hrp, myRoot)
        local m = V.Marks[pl]
        if m and (m.ch ~= ch or not m.hl.Parent) then
            clearMark(pl)
            m = nil
        end
        if not m then
            local hl = Instance.new("Highlight")
            hl.Name = "DiiUiVDESP"
            hl.FillColor = Color3.fromRGB(60, 220, 120)
            hl.OutlineColor = Color3.new(1, 1, 1)
            hl.FillTransparency = 0.6
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = ch
            hl.Parent = Gui
            local bb = Instance.new("BillboardGui")
            bb.Name = "DiiUiVDTag"
            bb.Size = UDim2.fromOffset(190, 36)
            bb.StudsOffset = Vector3.new(0, 3.2, 0)
            bb.AlwaysOnTop = true
            bb.Adornee = ch:FindFirstChild("Head") or hrp
            bb.Parent = Gui
            local tl = Instance.new("TextLabel")
            tl.Size = UDim2.fromScale(1, 1)
            tl.BackgroundTransparency = 1
            tl.TextColor3 = Color3.fromRGB(120, 255, 170)
            tl.TextStrokeTransparency = 0.3
            tl.Font = Enum.Font.GothamBold
            tl.TextSize = 12
            tl.TextWrapped = true
            tl.Parent = bb
            m = {ch = ch, hl = hl, bb = bb, tl = tl}
            V.Marks[pl] = m
        end
        local parts = {}
        if V.ESPNames then parts[#parts + 1] = pl.DisplayName .. " (@" .. pl.Name .. ")" end
        if V.ESPDist and myRoot then
            parts[#parts + 1] = string.format("%d stud • ❤ %d", math.floor((hrp.Position - myRoot.Position).Magnitude), math.floor(hum.Health))
        end
        m.tl.Text = table.concat(parts, "\n")
        m.bb.Enabled = #parts > 0
    end

    local acc = 0
    local espConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.2 then return end
        acc = 0
        if not V.ESP then
            if next(V.Marks) then clearAll() end
            return
        end
        local seen = {}
        local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and isSurvivor(pl) then
                local ch, hum, hrp = alive(pl)
                if ch then
                    seen[pl] = true
                    mark(pl, ch, hum, hrp, myRoot)
                end
            end
        end
        for pl in pairs(table.clone(V.Marks)) do
            if not seen[pl] then clearMark(pl) end
        end
    end)

    ------------------------------------------------
    -- AUTO AIM
    ------------------------------------------------
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local function visible(cam, pos, ch)
        rp.FilterDescendantsInstances = {LP.Character}
        local origin = cam.CFrame.Position
        local r = workspace:Raycast(origin, pos - origin, rp)
        return r == nil or r.Instance:IsDescendantOf(ch)
    end
    local function wantAim(pl)
        if V.AimTarget == "Killer" then return isKiller(pl) end
        if V.AimTarget == "Semua" then return true end
        return isSurvivor(pl)
    end
    local function pickAim()
        local cam = workspace.CurrentCamera
        if not cam then return nil end
        local vp = cam.ViewportSize
        local center = Vector2.new(vp.X / 2, vp.Y / 2)
        local bestD, bestPos
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and wantAim(pl) then
                local ch, hum, hrp = alive(pl)
                if ch then
                    local part = ch:FindFirstChild(V.AimPart) or hrp
                    local pos = part.Position
                    local sp, onScreen = cam:WorldToViewportPoint(pos)
                    if onScreen then
                        local d2 = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        local d3 = (pos - cam.CFrame.Position).Magnitude
                        if d2 <= V.AimFov and d3 <= V.AimMaxDist and (not bestD or d2 < bestD) then
                            if not V.AimWall or visible(cam, pos, ch) then
                                bestD, bestPos = d2, pos
                            end
                        end
                    end
                end
            end
        end
        return bestPos
    end

    local function ensureRing()
        if V.Ring and V.Ring.Parent then return V.Ring end
        local ring = Instance.new("Frame")
        ring.Name = "DiiUiVDRing"
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.BackgroundTransparency = 1
        ring.Visible = false
        ring.Parent = Gui
        Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
        local st = Instance.new("UIStroke")
        st.Color = Color3.fromRGB(255, 80, 120)
        st.Thickness = 1.5
        st.Parent = ring
        V.Ring = ring
        return ring
    end

    pcall(function() RS:UnbindFromRenderStep("DiiUiVDAim") end)
    RS:BindToRenderStep("DiiUiVDAim", Enum.RenderPriority.Camera.Value + 1, function()
        local showRing = V.Aim and V.AimRing
        if showRing or V.Ring then
            local ring = ensureRing()
            local cam = workspace.CurrentCamera
            if cam then
                local vp = cam.ViewportSize
                local inset = GuiService:GetGuiInset()
                ring.Size = UDim2.fromOffset(V.AimFov * 2, V.AimFov * 2)
                ring.Position = UDim2.fromOffset(vp.X / 2, vp.Y / 2 - inset.Y)
            end
            ring.Visible = showRing and true or false
        end
        if not V.Aim then return end
        if V.AimRMB and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
        local cam = workspace.CurrentCamera
        local pos = cam and pickAim()
        if pos then
            local want = CFrame.lookAt(cam.CFrame.Position, pos)
            cam.CFrame = cam.CFrame:Lerp(want, math.clamp(V.AimSmooth, 0.05, 1))
        end
    end)

    ------------------------------------------------
    -- AUTO PARRY (heuristik: animasi serangan killer yang baru mulai dalam jarak dekat)
    ------------------------------------------------
    local IGNORE = {"walk", "run", "idle", "jump", "fall", "climb", "swim", "sit", "emote", "dance", "look", "move", "sprint", "stun"}
    local function ignoredName(n)
        n = string.lower(tostring(n or ""))
        for _, w in ipairs(IGNORE) do
            if n:find(w, 1, true) then return true end
        end
        return false
    end

    local function pressKey(keyName)
        if not VIM then return false end
        local ok, kc = pcall(function() return Enum.KeyCode[keyName] end)
        if not ok or not kc then return false end
        pcall(function() VIM:SendKeyEvent(true, kc, false, game) end)
        task.delay(0.05, function()
            pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
        end)
        return true
    end

    local function findParryTool()
        local char = LP.Character
        local bp = LP:FindFirstChildOfClass("Backpack")
        for _, holder in ipairs({char, bp}) do
            if holder then
                for _, t in ipairs(holder:GetChildren()) do
                    if t:IsA("Tool") then
                        local n = string.lower(t.Name)
                        if n:find("parry", 1, true) or n:find("dagger", 1, true) or n:find("block", 1, true) then
                            return t
                        end
                    end
                end
            end
        end
        return nil
    end

    local function doParry()
        local done = false
        if V.ParryTool then
            local tool = findParryTool()
            if tool then
                local char = LP.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum and tool.Parent ~= char then pcall(function() hum:EquipTool(tool) end) end
                pcall(function() tool:Activate() end)
                done = true
            end
        end
        if not done then pressKey(parryKey()) end
    end

    local lastParry = 0
    local function triggerParry(who)
        local now = os.clock()
        if now - lastParry < V.ParryCooldown then return end
        lastParry = now
        V.ParryCount = V.ParryCount + 1
        V.ParryLast = who
        task.delay(V.ParryDelay, doParry)
    end

    local seenTracks = setmetatable({}, {__mode = "k"})
    local pacc = 0
    local parryConn = RS.Heartbeat:Connect(function(dt)
        if not V.Parry then return end
        pacc = pacc + dt
        if pacc < 0.04 then return end
        pacc = 0
        local myChar = LP.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then return end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and isKiller(pl) then
                local ch, hum, hrp = alive(pl)
                if ch then
                    local dist = (hrp.Position - myRoot.Position).Magnitude
                    if dist <= V.ParryRange then
                        local animator = hum:FindFirstChildOfClass("Animator")
                        if animator then
                            for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
                                if not seenTracks[tr] then
                                    seenTracks[tr] = true
                                    if not tr.Looped and tr.Priority.Value >= Enum.AnimationPriority.Action.Value
                                        and tr.TimePosition < 0.25 and not ignoredName(tr.Name) then
                                        local toMe = myRoot.Position - hrp.Position
                                        if toMe.Magnitude < 0.1 or hrp.CFrame.LookVector:Dot(toMe.Unit) > 0.2 then
                                            triggerParry(pl.DisplayName)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    Gui.Destroying:Connect(function()
        espConn:Disconnect()
        parryConn:Disconnect()
        pcall(function() RS:UnbindFromRenderStep("DiiUiVDAim") end)
        clearAll()
    end)

    ------------------------------------------------
    -- MENU VD
    ------------------------------------------------
    local function small(txt)
        local l = label(txt)
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
        l.TextColor3 = GREY
        return l
    end

    local function cycle(list, cur)
        for i, v in ipairs(list) do
            if v == cur then return list[(i % #list) + 1] end
        end
        return list[1]
    end

    Inv.vdTab = function()
        clearContent()
        label("🔪 VD  (Violence District)")
        small("Peran pemain dibaca dari Team / atribut. Kalau survivor tidak terdeteksi, ganti mode ke 'Semua pemain'.")
        button("Mode deteksi: " .. (V.Mode == "Auto" and "Otomatis (baca Team)" or "Semua pemain"), function()
            V.Mode = (V.Mode == "Auto") and "Semua" or "Auto"
            Inv.vdTab()
        end, {id = "VD Mode deteksi"})

        label("👁 ESP SURVIVOR")
        toggleButton("ESP Survivor", function() return V.ESP end, function()
            V.ESP = not V.ESP
            if not V.ESP then clearAll() end
        end)
        toggleButton("ESP: tampilkan nama", function() return V.ESPNames end, function() V.ESPNames = not V.ESPNames end)
        toggleButton("ESP: tampilkan jarak & HP", function() return V.ESPDist end, function() V.ESPDist = not V.ESPDist end)

        local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        local surv, kill = {}, {}
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP then
                local r = roleOf(pl)
                if r == "killer" then kill[#kill + 1] = pl
                elseif r == "survivor" or r == "unknown" or V.Mode == "Semua" then surv[#surv + 1] = pl end
            end
        end
        local function subFor(pl, tail)
            local ch, hum, hrp = alive(pl)
            if not ch then return "tidak hidup / belum spawn" end
            local d = myRoot and math.floor((hrp.Position - myRoot.Position).Magnitude) or 0
            return string.format("❤ %d  •  %d stud  •  %s", math.floor(hum.Health), d, tail)
        end
        label("👥 SURVIVOR DI SERVER (" .. #surv .. ")")
        for _, pl in ipairs(surv) do
            Inv.PlayerCard(pl, subFor(pl, "tap = spectate"), function() spectatePlayer(pl.Name) end)
        end
        if #surv == 0 then small("Tidak ada survivor terdeteksi.") end
        if #kill > 0 then
            label("🔪 KILLER (" .. #kill .. ")")
            for _, pl in ipairs(kill) do
                Inv.PlayerCard(pl, subFor(pl, "tap = spectate"), function() spectatePlayer(pl.Name) end)
            end
        end
        button("⏹  Stop spectate", stopSpectate)
        button("🔄  Refresh daftar", function() Inv.vdTab() end)

        label("🎯 AUTO AIM")
        toggleButton("Auto Aim", function() return V.Aim end, function() V.Aim = not V.Aim end)
        button("Target aim: " .. V.AimTarget, function()
            V.AimTarget = cycle({"Survivor", "Killer", "Semua"}, V.AimTarget)
            Inv.vdTab()
        end, {id = "VD Target aim"})
        button("Bagian badan: " .. (V.AimPart == "Head" and "Kepala" or "Badan"), function()
            V.AimPart = (V.AimPart == "Head") and "HumanoidRootPart" or "Head"
            Inv.vdTab()
        end, {id = "VD Bagian aim"})
        toggleButton("Aim: cek tembok", function() return V.AimWall end, function() V.AimWall = not V.AimWall end)
        toggleButton("Aim: hanya saat tahan klik kanan", function() return V.AimRMB end, function() V.AimRMB = not V.AimRMB end)
        toggleButton("Aim: tampilkan lingkaran FOV", function() return V.AimRing end, function() V.AimRing = not V.AimRing end)
        slider("Aim FOV (px)", 40, 600, V.AimFov, 5, function(v) V.AimFov = v end)
        slider("Aim kehalusan", 0.05, 1, V.AimSmooth, 0.05, function(v) V.AimSmooth = v end, "%.2f")
        slider("Aim jarak maks (stud)", 30, 600, V.AimMaxDist, 10, function(v) V.AimMaxDist = v end)

        label("🛡 AUTO PARRY")
        toggleButton("Auto Parry", function() return V.Parry end, function() V.Parry = not V.Parry end)
        small("Mendeteksi animasi serangan killer yang baru mulai dalam jarak dekat, lalu mengaktifkan parry. "
            .. "Kalau tidak menembak, atur tombol parry in-game di bawah.")
        toggleButton("Parry: pakai Tool (parry/dagger/block)", function() return V.ParryTool end, function() V.ParryTool = not V.ParryTool end)
        local keyBtn
        keyBtn = button("Tombol parry in-game: " .. KB.Short(parryKey()) .. "   (ketuk, lalu tekan tombol)", function()
            if keyBtn then keyBtn.Text = "Tekan tombol parry in-game…" end
            KB.Listen(PARRY_KEY_ID, function() Inv.vdTab() end)
        end, {noKey = true})
        slider("Parry jarak (stud)", 5, 40, V.ParryRange, 1, function(v) V.ParryRange = v end)
        slider("Parry delay (detik)", 0, 0.4, V.ParryDelay, 0.01, function(v) V.ParryDelay = v end, "%.2f")
        slider("Parry cooldown (detik)", 0.2, 3, V.ParryCooldown, 0.05, function(v) V.ParryCooldown = v end, "%.2f")
        button("🧪  Tes parry sekarang", function() doParry() end)
        small("Parry terpicu: " .. V.ParryCount .. "x" .. (V.ParryLast and ("  •  terakhir oleh " .. V.ParryLast) or ""))
    end

    ------------------------------------------------
    -- MENU KEYBIND (ringkasan semua keybind)
    ------------------------------------------------
    Inv.keybindTab = function()
        clearContent()
        label("⌨ KEYBIND")
        small("Di setiap menu, tiap tombol & toggle fitur punya chip ⌨ di sisi kanan. Ketuk chip, lalu tekan tombol "
            .. "keyboard. Esc = batal, Backspace/Delete = hapus keybind.")
        small("Keybind aktif setelah menu fiturnya pernah dibuka (menu VD, Musik, Fly/NoClip, Anti, Tempel dimuat otomatis). "
            .. "Hindari M / F / G / N karena sudah dipakai script.")
        local ids = {}
        for id in pairs(KB.Binds) do
            if string.sub(id, 1, 2) ~= "__" then ids[#ids + 1] = id end
        end
        table.sort(ids)
        label("📋 DAFTAR KEYBIND (" .. #ids .. ")")
        for _, id in ipairs(ids) do
            button("[" .. KB.Short(KB.Binds[id]) .. "]  " .. id .. "    (tap = hapus)", function()
                KB.Set(id, nil)
                Inv.keybindTab()
            end, {noKey = true})
        end
        if #ids == 0 then small("Belum ada keybind.") end
        button("🗑  Hapus semua keybind", function()
            for _, id in ipairs(ids) do KB.Binds[id] = nil end
            KB.Save()
            Inv.keybindTab()
        end, {noKey = true})
    end
end)()

--====================================
-- PENGATURAN GRAFIK (bagian bawah tab Graphics): blur, bloom, warna, kabut, FOV, chat, dll.
-- Efek buatan menu ini bernama "DiiUiSet_*" jadi tetap aktif walau preset diganti.
--====================================
Inv.gfxSettings = (function()
    local StarterGui = game:GetService("StarterGui")
    local S = {blur = 0, dof = 0, bloom = 0, rays = 0, sat = 0, con = 0, bri = 0,
        hideChat = false, hidePlayers = false, hideHotbar = false, hideHealth = false,
        photo = false, noGameBlur = false, noShadow = false}
    local orig = {}
    pcall(function()
        orig.Brightness = Lighting.Brightness
        orig.Exposure = Lighting.ExposureCompensation
        orig.Clock = Lighting.ClockTime
        orig.FogEnd = Lighting.FogEnd
        orig.Shadows = Lighting.GlobalShadows
        local c = workspace.CurrentCamera
        orig.FOV = c and c.FieldOfView or 70
    end)

    local function fx(class, name)
        local n = "DiiUiSet_" .. name
        local e = Lighting:FindFirstChild(n)
        if e and e.ClassName ~= class then e:Destroy() e = nil end
        if not e then
            e = Instance.new(class)
            e.Name = n
            e.Parent = Lighting
        end
        return e
    end
    local function dropFx(name)
        local e = Lighting:FindFirstChild("DiiUiSet_" .. name)
        if e then e:Destroy() end
    end
    local function ccUpdate()
        if S.sat == 0 and S.con == 0 and S.bri == 0 then dropFx("CC") return end
        local e = fx("ColorCorrectionEffect", "CC")
        e.Saturation, e.Contrast, e.Brightness = S.sat, S.con, S.bri
    end
    local function coreGui(kind, visible)
        pcall(function() StarterGui:SetCoreGuiEnabled(kind, visible) end)
    end
    local function applyChat()
        local show = not S.hideChat and not S.photo
        coreGui(Enum.CoreGuiType.Chat, show)
        pcall(function()
            local T = game:GetService("TextChatService")
            local w = T:FindFirstChildOfClass("ChatWindowConfiguration")
            if w then w.Enabled = show end
            local i = T:FindFirstChildOfClass("ChatInputBarConfiguration")
            if i then i.Enabled = show end
        end)
    end
    local function applyUi()
        applyChat()
        coreGui(Enum.CoreGuiType.PlayerList, not S.hidePlayers and not S.photo)
        coreGui(Enum.CoreGuiType.Backpack, not S.hideHotbar and not S.photo)
        coreGui(Enum.CoreGuiType.Health, not S.hideHealth and not S.photo)
        coreGui(Enum.CoreGuiType.EmotesMenu, not S.photo)
    end

    local function resetAll()
        for _, n in ipairs({"Blur", "DOF", "Bloom", "Rays", "CC"}) do dropFx(n) end
        S.blur, S.dof, S.bloom, S.rays, S.sat, S.con, S.bri = 0, 0, 0, 0, 0, 0, 0
        S.hideChat, S.hidePlayers, S.hideHotbar, S.hideHealth, S.photo = false, false, false, false, false
        if S.noGameBlur then
            local G = shared.DiiGfxInt
            if G and G.restoreGameBlur then pcall(G.restoreGameBlur) end
        end
        S.noGameBlur = false
        if S.noShadow then pcall(function() Lighting.GlobalShadows = orig.Shadows end) end
        S.noShadow = false
        pcall(function()
            if orig.Brightness then Lighting.Brightness = orig.Brightness end
            if orig.Exposure then Lighting.ExposureCompensation = orig.Exposure end
            if orig.Clock then Lighting.ClockTime = orig.Clock end
            if orig.FogEnd then Lighting.FogEnd = orig.FogEnd end
            local c = workspace.CurrentCamera
            if c and orig.FOV then c.FieldOfView = orig.FOV end
        end)
        applyUi()
    end

    return function()
        label("⚙ PENGATURAN GRAFIK")
        label("Geser untuk mengatur. Pengaturan ini tetap aktif walau preset grafik diganti.")

        label("🌫 BLUR & FOKUS")
        slider("Blur layar", 0, 40, S.blur, 1, function(v)
            S.blur = v
            if v <= 0 then dropFx("Blur") else fx("BlurEffect", "Blur").Size = v end
        end, "%d")
        slider("Depth of Field (fokus sinematik)", 0, 1, S.dof, 0.05, function(v)
            S.dof = v
            if v <= 0 then dropFx("DOF") return end
            local e = fx("DepthOfFieldEffect", "DOF")
            e.FarIntensity, e.NearIntensity, e.FocusDistance, e.InFocusRadius = v, 0, 40, 35
        end, "%.2f")
        toggleButton("🚫 Matikan blur bawaan game", function() return S.noGameBlur end, function()
            S.noGameBlur = not S.noGameBlur
            local G = shared.DiiGfxInt
            if G then
                if S.noGameBlur then pcall(G.disableGameBlur) else pcall(G.restoreGameBlur) end
            end
        end)

        label("✨ CAHAYA & WARNA")
        slider("Bloom (cahaya bersinar)", 0, 2, S.bloom, 0.05, function(v)
            S.bloom = v
            if v <= 0 then dropFx("Bloom") return end
            local e = fx("BloomEffect", "Bloom")
            e.Intensity, e.Size, e.Threshold = v, 30, 0.9
        end, "%.2f")
        slider("Sun Rays (sinar matahari)", 0, 1, S.rays, 0.05, function(v)
            S.rays = v
            if v <= 0 then dropFx("Rays") return end
            local e = fx("SunRaysEffect", "Rays")
            e.Intensity, e.Spread = v, 0.8
        end, "%.2f")
        slider("Saturasi warna", -1, 1, S.sat, 0.05, function(v) S.sat = v ccUpdate() end, "%.2f")
        slider("Kontras", -1, 1, S.con, 0.05, function(v) S.con = v ccUpdate() end, "%.2f")
        slider("Kecerahan layar", -0.5, 0.5, S.bri, 0.05, function(v) S.bri = v ccUpdate() end, "%.2f")
        slider("Cahaya dunia (Brightness)", 0, 6, math.floor((Lighting.Brightness or 2) * 10 + 0.5) / 10, 0.1,
            function(v) Lighting.Brightness = v end, "%.1f")
        slider("Exposure", -2, 2, math.floor((Lighting.ExposureCompensation or 0) * 10 + 0.5) / 10, 0.1,
            function(v) Lighting.ExposureCompensation = v end, "%.1f")
        slider("Jam dunia (0 - 24)", 0, 24, math.floor((Lighting.ClockTime or 14) * 4 + 0.5) / 4, 0.25,
            function(v) Lighting.ClockTime = v end, "%.2f")
        toggleButton("🌑 Matikan bayangan", function() return S.noShadow end, function()
            S.noShadow = not S.noShadow
            pcall(function() Lighting.GlobalShadows = not S.noShadow end)
        end)

        label("🌁 KABUT, KAMERA & KUALITAS")
        slider("Jarak kabut (makin kecil makin tebal)", 50, 10000, math.clamp(math.floor((Lighting.FogEnd or 10000) / 50 + 0.5) * 50, 50, 10000), 50,
            function(v) Lighting.FogEnd = v end, "%d")
        button("🌤  Tanpa kabut (jarak pandang jauh)", function()
            Lighting.FogEnd = 100000
            pcall(function()
                local a = Lighting:FindFirstChildOfClass("Atmosphere")
                if a then a.Density = 0 end
            end)
        end, {noKey = true})
        slider("Field of View (FOV)", 30, 120, math.floor(((workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView) or 70) + 0.5), 1,
            function(v) local c = workspace.CurrentCamera if c then c.FieldOfView = v end end, "%d")
        slider("Kualitas render (1 - 21)", 1, 21, 10, 1, function(v)
            pcall(function() settings().Rendering.QualityLevel = v end)
        end, "%d")

        label("💬 TAMPILAN UI ROBLOX")
        toggleButton("🙈 Sembunyikan chat", function() return S.hideChat end, function()
            S.hideChat = not S.hideChat
            applyChat()
        end)
        toggleButton("🙈 Sembunyikan daftar pemain", function() return S.hidePlayers end, function()
            S.hidePlayers = not S.hidePlayers
            applyUi()
        end)
        toggleButton("🙈 Sembunyikan hotbar / backpack", function() return S.hideHotbar end, function()
            S.hideHotbar = not S.hideHotbar
            applyUi()
        end)
        toggleButton("🙈 Sembunyikan health bar", function() return S.hideHealth end, function()
            S.hideHealth = not S.hideHealth
            applyUi()
        end)
        toggleButton("📸 Mode Foto (sembunyikan semua UI Roblox)", function() return S.photo end, function()
            S.photo = not S.photo
            applyUi()
        end)
        button("🔁  Reset pengaturan grafik", function()
            resetAll()
            if ActiveTab then pcall(ActiveTab) end
        end, {noKey = true})
    end
end)()

--====================================
-- SYNC PLAYER: samakan gerakan + emote dengan pemain lain.
-- Animasi pemain target dibaca, lalu dimainkan juga di karakter kamu (pemain lain ikut melihatnya).
--====================================
Inv.syncTab = (function()
    local S = {Target = nil, Token = 0, Conn = nil, Tracks = {}, Animator = nil,
        All = false, Follow = false, Dist = 3, Status = "Belum sinkron dengan siapa pun."}
    local EMOTE_PRI = {Action = true, Action2 = true, Action3 = true, Action4 = true}

    local function myAnimator()
        local ch = LP.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not hum then return nil end
        local an = hum:FindFirstChildOfClass("Animator")
        if not an then
            an = Instance.new("Animator")
            an.Parent = hum
        end
        return an
    end
    local function clearTracks()
        for k, tr in pairs(S.Tracks) do
            pcall(function() tr:Stop(0.15) tr:Destroy() end)
            S.Tracks[k] = nil
        end
    end
    local function stopSync(msg)
        S.Token = S.Token + 1
        if S.Conn then S.Conn:Disconnect() S.Conn = nil end
        clearTracks()
        S.Target = nil
        S.Animator = nil
        S.Status = msg or "Sinkronisasi dihentikan."
    end
    local function step(plr)
        if not (plr and plr.Parent) then stopSync("Pemain keluar dari server.") return end
        local tch = plr.Character
        local thum = tch and tch:FindFirstChildOfClass("Humanoid")
        local tan = thum and thum:FindFirstChildOfClass("Animator")
        if not tan then S.Status = "⏳ Menunggu karakter " .. plr.Name .. "..." return end
        local my = myAnimator()
        if not my then S.Status = "⏳ Menunggu karakter kamu..." return end
        if S.Animator ~= my then   -- karakter kamu respawn: bersihkan track lama
            clearTracks()
            S.Animator = my
        end
        local seen, n = {}, 0
        local ok, playing = pcall(function() return tan:GetPlayingAnimationTracks() end)
        if ok and playing then
            for _, tt in ipairs(playing) do
                local anim = tt.Animation
                local id = anim and anim.AnimationId or ""
                if id ~= "" and (S.All or EMOTE_PRI[tt.Priority.Name]) then
                    seen[id] = true
                    n = n + 1
                    local mine = S.Tracks[id]
                    if not mine then
                        local a = Instance.new("Animation")
                        a.AnimationId = id
                        local ok2, track = pcall(function() return my:LoadAnimation(a) end)
                        if ok2 and track then
                            track.Priority = Enum.AnimationPriority.Action4
                            track.Looped = tt.Looped
                            track:Play(0.1, 1, tt.Speed)
                            pcall(function() track.TimePosition = tt.TimePosition end)
                            S.Tracks[id] = track
                        end
                    else
                        if not mine.IsPlaying then mine:Play(0.1, 1, tt.Speed) end
                        pcall(function()
                            if math.abs(mine.TimePosition - tt.TimePosition) > 0.3 and tt.Length > 0 then
                                mine.TimePosition = tt.TimePosition
                            end
                            mine:AdjustSpeed(tt.Speed)
                        end)
                    end
                end
            end
        end
        for id, tr in pairs(S.Tracks) do
            if not seen[id] then
                pcall(function() tr:Stop(0.2) tr:Destroy() end)
                S.Tracks[id] = nil
            end
        end
        if S.Follow then
            local trp = tch and tch:FindFirstChild("HumanoidRootPart")
            local mrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            if trp and mrp then mrp.CFrame = trp.CFrame * CFrame.new(S.Dist, 0, 0) end
        end
        S.Status = "✅ Sinkron dengan " .. plr.DisplayName .. " (@" .. plr.Name .. ") · " .. n .. " animasi"
    end
    local function startSync(plr)
        if not plr or plr == LP then S.Status = "⚠ Pilih pemain lain, bukan dirimu sendiri." return end
        stopSync()
        S.Target = plr
        local token = S.Token
        local acc = 0
        S.Conn = RunService.Heartbeat:Connect(function(dt)
            acc = acc + dt
            if acc < 0.08 then return end
            acc = 0
            if S.Token ~= token then return end
            local ok, err = pcall(step, plr)
            if not ok then S.Status = "⚠ Error sync: " .. tostring(err) end
        end)
        S.Status = "⏳ Menyambungkan ke " .. plr.Name .. "..."
    end
    local function findPlayer(text)
        text = (text or ""):lower()
        if text == "" then return nil end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and (p.Name:lower() == text or p.DisplayName:lower() == text) then return p end
        end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and (p.Name:lower():find(text, 1, true) or p.DisplayName:lower():find(text, 1, true)) then return p end
        end
        return nil
    end
    local function nearest()
        local mrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if not mrp then return nil end
        local best, bd
        for _, p in ipairs(Players:GetPlayers()) do
            local r = p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - mrp.Position).Magnitude
                if not bd or d < bd then best, bd = p, d end
            end
        end
        return best
    end
    Players.PlayerRemoving:Connect(function(p)
        if p == S.Target then stopSync("Pemain keluar dari server.") end
    end)
    Gui.Destroying:Connect(function() stopSync() end)

    local function refresh()
        if Inv.isActive(Inv.syncTab) then task.defer(Inv.syncTab) end
    end
    Players.PlayerAdded:Connect(function() task.delay(0.5, refresh) end)
    Players.PlayerRemoving:Connect(function() task.delay(0.5, refresh) end)

    return function()
        clearContent()
        label("🔄 SYNC PLAYER")
        local st = label(S.Status)
        st.Font = Enum.Font.GothamSemibold
        st.TextSize = 12
        task.spawn(function()
            while st.Parent do
                st.Text = S.Status
                task.wait(0.4)
            end
        end)
        label("👥 PILIH PEMAIN  (tap nama = sync gerakan & emote)")
        local any = false
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                any = true
                Inv.PlayerCard(p, S.Target == p and "● sedang sinkron (tap lagi untuk sync ulang)" or "tap untuk sync gerakan & emote", function()
                    startSync(p)
                    task.defer(Inv.syncTab)
                end)
            end
        end
        if not any then label("Belum ada pemain lain di server. Daftar otomatis muncul saat ada yang masuk.") end
        button("⏹  Stop Sync", function() stopSync() end, {noKey = true})
        button("🎯  Sync ke pemain terdekat", function()
            local p = nearest()
            if p then startSync(p) task.defer(Inv.syncTab) else S.Status = "⚠ Tidak ada pemain lain di dekatmu." end
        end, {noKey = true})
        label("⚙ PENGATURAN SYNC")
        toggleButton("🕺 Ikut SEMUA gerakan (jalan/idle juga)", function() return S.All end, function()
            S.All = not S.All
            clearTracks()
        end)
        toggleButton("🧲 Tempel di samping pemain (jalan bareng)", function() return S.Follow end, function()
            S.Follow = not S.Follow
        end)
        slider("Jarak samping (stud)", 0, 10, S.Dist, 0.5, function(v) S.Dist = v end, "%.1f")
        label("🔎 Cari manual (username / nama tampilan)")
        local box = textbox("Ketik nama pemain lalu tekan tombol di bawah")
        button("🔄  Sync ke nama di atas", function()
            local p = findPlayer(box.Text)
            if p then startSync(p) task.defer(Inv.syncTab) else S.Status = "⚠ Pemain tidak ditemukan di server." end
        end, {noKey = true})
    end
end)()

-- Modul Anti Duduk + Owner dimuat terpisah (loadstring): kalau executor menolaknya,
-- menu utama tetap jalan dan pesan error lengkap muncul di console (F9) + notifikasi.
;(function()
    local src = [==[
local X = ...
local LP, Players, Gui, Inv, label, button, textbox, toggleButton, clearContent, toast, myHumanoid, GREY, hasAccess = X.LP, X.Players, X.Gui, X.Inv, X.label, X.button, X.textbox, X.toggleButton, X.clearContent, X.toast, X.myHumanoid, X.GREY, X.hasAccess
-- 🪑 ANTI DUDUK: karakter tidak bisa duduk di kursi / seat
;(function()
    local RS = game:GetService("RunService")
    local AS = {On = false, Conn = nil, CharConn = nil, Blocked = 0}
    Inv.AntiSit = AS

    local function applyState(hum, enable)
        if hum then pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, enable) end) end
    end
    local function unseat()
        local hum = myHumanoid()
        if not hum then return end
        if hum.Sit or hum.SeatPart then
            AS.Blocked = AS.Blocked + 1
            local seat = hum.SeatPart
            if seat then
                local w = seat:FindFirstChild("SeatWeld")
                if w then pcall(function() w:Destroy() end) end
            end
            hum.Sit = false
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
        end
    end
    local function stop()
        if not AS.On then return end
        AS.On = false
        if AS.Conn then AS.Conn:Disconnect() AS.Conn = nil end
        if AS.CharConn then AS.CharConn:Disconnect() AS.CharConn = nil end
        applyState(myHumanoid(), true)
    end
    local function start()
        if AS.On then return end
        AS.On = true
        applyState(myHumanoid(), false)
        AS.Conn = RS.Heartbeat:Connect(unseat)
        AS.CharConn = LP.CharacterAdded:Connect(function(ch)
            local hum = ch:WaitForChild("Humanoid", 10)
            if AS.On then applyState(hum, false) end
        end)
    end
    Gui.Destroying:Connect(stop)

    Inv.antiSitSection = function()
        label("🪑 ANTI DUDUK")
        toggleButton("🪑  Anti Duduk", function() return AS.On end, function()
            if AS.On then stop() else start() end
        end)
        label("Aktif: karakter otomatis berdiri lagi kalau terkena kursi / seat / VehicleSeat. Matikan untuk bisa duduk lagi.").TextSize = 12
    end
end)()

-- 👑 OWNER: perintah ke sesama pengguna script lewat chat bertanda [DUIO].
-- Pengirim DIVERIFIKASI lewat akun pengirim chat (dari server Roblox), jadi pemain lain tidak bisa memalsukannya.
-- Pengguna script hanya menjalankan perintah kalau pengirimnya akun owner.
;(function()
    local TextChatService = game:GetService("TextChatService")
    local OWNERS = X.OwnerNames
    local ADMINS = X.AdminNames or {}
    local function isOwnerName(n)
        n = string.lower(tostring(n or ""))
        for _, o in ipairs(OWNERS) do
            if string.lower(o) == n then return true end
        end
        return false
    end
    local function isAdminName(n)
        n = string.lower(tostring(n or ""))
        for _, o in ipairs(ADMINS) do
            if string.lower(o) == n then return true end
        end
        return false
    end
    local function isStaffName(n) return isOwnerName(n) or isAdminName(n) end
    local KICK_TEXT = "Anda telah dikeluarkan oleh moderator dari pengalaman virtual ini"
    local TAG = "[DUIO] "
    local O = {Seen = {}, Status = "Siap.", Armed = 0, HL = false, PUBLIC_CHAT = false} -- true = pakai chat publik (ada teks di kepala)
    Inv.IsOwner = isOwnerName(LP.Name)
    Inv.IsAdmin = isAdminName(LP.Name)
    Inv.IsStaff = Inv.IsOwner or Inv.IsAdmin

    local function sendText(text)
        local ch = TextChatService:FindFirstChild("TextChannels")
        local general = ch and (ch:FindFirstChild("RBXGeneral") or ch:FindFirstChildWhichIsA("TextChannel"))
        if general then
            local ok, err = pcall(function() return general:SendAsync(text) end)
            if not ok then warn("[DUIO] SendAsync gagal:", err) end
            return ok, tostring(err)
        end
        local ok, err = pcall(function()
            game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(text, "All")
        end)
        if not ok then warn("[DUIO] chat legacy gagal:", err) end
        return ok, tostring(err)
    end

    ---------------- KIRIM (hanya owner) ----------------
    local function send(cmd, target, arg)
        if not Inv.IsStaff then return false, "bukan staff" end
        arg = string.gsub(tostring(arg or ""), "|", "/")
        local chars, nt = "abcdefghjkmnpqrstuvwxyz", {}
        for i = 1, 6 do
            local r = math.random(1, #chars)
            nt[i] = chars:sub(r, r)
        end
        local nonce = table.concat(nt)
        local function payload(t) return TAG .. cmd .. "|" .. string.lower(t) .. "|" .. arg .. "|" .. nonce end
        if not O.PUBLIC_CHAT then
            -- Bisikan privat (/w): tidak ada teks di atas kepala & tidak terlihat pemain lain
            if target == "*" then
                local names = {}
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and hasAccess(p) then names[#names + 1] = p.Name end
                end
                if #names == 0 then return false, "tidak ada pengguna SC lain" end
                task.spawn(function()
                    for _, n in ipairs(names) do
                        sendText("/w " .. n .. " " .. payload(n))
                        task.wait(0.8)
                    end
                end)
                return true
            end
            return sendText("/w " .. target .. " " .. payload(target))
        end
        return sendText(payload(target)) -- chat publik (ada gelembung di kepala)
    end

    ---------------- TERIMA (semua pengguna script) ----------------
    local function notifyUser(title, text)
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification", {Title = title, Text = text, Duration = 8})
        end)
        pcall(toast, text)
    end

    local function onText(text, plr)
        if type(text) ~= "string" then return end
        if string.find(text, "DUIO", 1, true) then
            print("[DUIO] pesan diterima dari", plr and plr.Name, "=>", text)
        end
        if text:sub(1, #TAG) ~= TAG then return end
        if not plr or plr == LP then return end
        if not isStaffName(plr.Name) then
            print("[DUIO] diabaikan: pengirim bukan owner/admin:", plr.Name)
            return
        end
        local cmd, target, arg, nonce = text:sub(#TAG + 1):match("^(%a)|([^|]*)|([^|]*)|(%w+)$")
        if not cmd then
            print("[DUIO] format rusak / kena filter chat Roblox:", text)
            return
        end
        if O.Seen[nonce] then return end
        O.Seen[nonce] = true
        if target ~= "*" and target ~= string.lower(LP.Name) then return end
        if cmd == "K" then
            -- owner/admin hanya bisa di-kick oleh owner
            if isStaffName(LP.Name) and not isOwnerName(plr.Name) then return end
            notifyUser("Moderator", KICK_TEXT)
            task.delay(2, function()
                pcall(function() LP:Kick(KICK_TEXT) end)
            end)
        elseif cmd == "B" then
            notifyUser("📢 Pesan dari Owner", arg)
        end
    end

    -- sembunyikan baris [DUIO] dari chat milik pengguna script (pemain tanpa script tetap melihatnya)
    pcall(function()
        local old = TextChatService.OnIncomingMessage
        TextChatService.OnIncomingMessage = function(m)
            local props = old and old(m) or nil
            if type(m.Text) == "string" and m.Text:sub(1, #TAG) == TAG then
                props = props or Instance.new("TextChatMessageProperties")
                props.Text = ""
                props.PrefixText = ""
            end
            return props
        end
    end)
    pcall(function()
        TextChatService.MessageReceived:Connect(function(m)
            local src = m.TextSource
            if src then onText(m.Text, Players:GetPlayerByUserId(src.UserId)) end
        end)
    end)
    task.spawn(function()
        pcall(function()
            local chs = TextChatService:WaitForChild("TextChannels", 10)
            local function hook(c)
                if c:IsA("TextChannel") then
                    c.MessageReceived:Connect(function(m)
                        local src = m.TextSource
                        if src then onText(m.Text, Players:GetPlayerByUserId(src.UserId)) end
                    end)
                end
            end
            for _, c in ipairs(chs:GetChildren()) do hook(c) end
            chs.ChildAdded:Connect(hook)
        end)
    end)
    local function watch(plr)
        if plr == LP then return end
        plr.Chatted:Connect(function(msg) onText(msg, plr) end)
    end
    for _, p in ipairs(Players:GetPlayers()) do watch(p) end
    Players.PlayerAdded:Connect(watch)

    ---------------- SOROT PENGGUNA SC (visual, hanya owner) ----------------
    local function clearHL()
        for _, p in ipairs(Players:GetPlayers()) do
            local h = p.Character and p.Character:FindFirstChild("DiiSCHL")
            if h then h:Destroy() end
        end
    end
    local function updateHL()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local h = p.Character:FindFirstChild("DiiSCHL")
                if hasAccess(p) then
                    if not h then
                        h = Instance.new("Highlight")
                        h.Name = "DiiSCHL"
                        h.FillColor = Color3.fromRGB(255, 215, 60)
                        h.FillTransparency = 0.6
                        h.OutlineColor = Color3.fromRGB(255, 255, 255)
                        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        h.Parent = p.Character
                    end
                elseif h then
                    h:Destroy()
                end
            end
        end
    end
    local function setHL(on)
        O.HL = on
        if on then
            task.spawn(function()
                while O.HL and Gui.Parent do
                    updateHL()
                    task.wait(2)
                end
                clearHL()
            end)
        end
    end
    Gui.Destroying:Connect(function() O.HL = false clearHL() end)

    ---------------- PANEL OWNER ----------------
    local function scInServer()
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and hasAccess(p) then list[#list + 1] = p end
        end
        return list
    end

    Inv.ownerTab = function()
        clearContent()
        if not Inv.IsStaff then return end -- menu tidak terlihat untuk selain owner/admin
        label(Inv.IsOwner and "👑 OWNER PANEL" or "🛠 ADMIN PANEL")
        local st = label(O.Status)
        st.Font = Enum.Font.Gotham
        st.TextSize = 12
        st.TextColor3 = GREY

        label("🚪 KICK PENGGUNA SC  (dia keluar & harus masuk ulang)")
        local list = scInServer()
        for _, p in ipairs(list) do
            button("🚪  " .. p.DisplayName .. "  (@" .. p.Name .. ")", function()
                local ok, e = send("K", p.Name, "")
                O.Status = ok and ("✅ Perintah keluar dikirim ke @" .. p.Name) or ("❌ Gagal kirim chat: " .. tostring(e))
                st.Text = O.Status
            end, {noKey = true})
        end
        if #list == 0 then label("Belum ada pengguna SC lain di server ini.").TextSize = 12 end

        local armed = os.clock() - O.Armed < 4
        local allBtn
        allBtn = button(armed and "⚠  TEKAN LAGI untuk kick SEMUA pengguna SC" or "🚪  Kick SEMUA pengguna SC di server ini", function()
            if os.clock() - O.Armed < 4 then
                O.Armed = 0
                local ok, e = send("K", "*", "")
                O.Status = ok and "✅ Perintah keluar dikirim ke semua pengguna SC." or ("❌ Gagal kirim chat: " .. tostring(e))
                st.Text = O.Status
                allBtn.Text = "🚪  Kick SEMUA pengguna SC di server ini"
            else
                O.Armed = os.clock()
                allBtn.Text = "⚠  TEKAN LAGI untuk kick SEMUA pengguna SC"
                task.delay(4, function()
                    if allBtn.Parent and os.clock() - O.Armed >= 4 then
                        allBtn.Text = "🚪  Kick SEMUA pengguna SC di server ini"
                    end
                end)
            end
        end, {noKey = true})

        label("📢 SIARAN PESAN KE PENGGUNA SC")
        local box = textbox("Ketik pesan (maks 120 huruf)")
        button("📢  Kirim ke semua pengguna SC", function()
            local msg = string.sub(box.Text or "", 1, 120)
            if msg == "" then
                O.Status = "⚠ Pesan masih kosong."
            else
                send("B", "*", msg)
                O.Status = "✅ Pesan dikirim."
                box.Text = ""
            end
            st.Text = O.Status
        end, {noKey = true})

        label("🔍 PANTAU")
        toggleButton("🔍  Sorot pengguna SC (highlight emas)", function() return O.HL end, function()
            setHL(not O.HL)
        end)
        button("🔄  Refresh daftar", function() Inv.ownerTab() end, {noKey = true})
        label("Perintah dikirim lewat chat bertanda [DUIO]; pengguna script tidak melihatnya, pemain lain bisa melihat barisnya.").TextSize = 11
    end

    local function refresh()
        if Inv.isActive(Inv.ownerTab) then task.defer(Inv.ownerTab) end
    end
    Players.PlayerAdded:Connect(function() task.delay(0.5, refresh) end)
    Players.PlayerRemoving:Connect(function() task.delay(0.5, refresh) end)
end)()

]==]
    local compile = loadstring or load
    local fnc, err = nil, "loadstring tidak tersedia di executor ini"
    if compile then fnc, err = compile(src, "=DiiUiModules") end
    if fnc then
        local ok, e = pcall(fnc, {LP = LP, Players = Players, Gui = Gui, Inv = Inv, label = label,
            button = button, textbox = textbox, toggleButton = toggleButton, clearContent = clearContent,
            toast = toast, myHumanoid = myHumanoid, GREY = GREY, hasAccess = hasAccess,
            OwnerNames = {"Bapex1708"},
            AdminNames = {}}) -- isi nanti: AdminNames = {"UsernameAdmin1", "UsernameAdmin2"}
        if ok then err = nil else err = e end
    end
    if err then
        warn("[DiiUi HUB] modul Anti Duduk/Owner gagal: " .. tostring(err))
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification",
                {Title = "DiiUi HUB", Text = "Anti Duduk/Owner gagal dimuat: " .. string.sub(tostring(err), 1, 180), Duration = 15})
        end)
        local msg = "⚠ Modul gagal dimuat: " .. tostring(err)
        Inv.antiSitSection = Inv.antiSitSection or function() label(msg) end
        Inv.ownerTab = Inv.ownerTab or function() clearContent() end
    end
end)()

--====================================
-- FITUR BARU (hangout / hutan voice chat)
--  Movement : 📌 Simpan Lokasi, 🧰 Alat Jalan-Jalan (Klik Teleport, Anti Void, Lompat Terus, Duduk)
--  Players  : 🏷 ESP Pemain, 🚶 Ikuti Pemain, 🔭 Zoom Kamera
-- Dibungkus fungsi sendiri supaya tidak menambah local di level atas.
--====================================
;(function()
    local function myRoot()
        local c = LP.Character
        return c and c:FindFirstChild("HumanoidRootPart")
    end

    -- tombol ✖ kecil di sisi kanan sebuah baris tombol
    local function addDel(row, onDel)
        local pad = row:FindFirstChildOfClass("UIPadding")
        if pad then pad.PaddingRight = UDim.new(0, 44) end
        row.TextXAlignment = Enum.TextXAlignment.Left
        local del = Instance.new("TextButton")
        del.Size = UDim2.fromOffset(34, 28)
        del.AnchorPoint = Vector2.new(1, 0.5)
        del.Position = UDim2.new(1, 36, 0.5, 0)
        del.BackgroundColor3 = Color3.fromRGB(150, 45, 60)
        del.Text = "✖"
        del.TextColor3 = Color3.new(1, 1, 1)
        del.Font = Enum.Font.GothamBold
        del.TextSize = 13
        del.Parent = row
        Instance.new("UICorner", del).CornerRadius = UDim.new(0, 6)
        guardedClick(del, Content, onDel)
    end

    local function small(txt)
        local l = label(txt)
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
        l.TextColor3 = GREY
        return l
    end

    --------------------------------------------------------------
    -- 📌 SIMPAN LOKASI (banyak, tersimpan per map di file auto save)
    --------------------------------------------------------------
    local memWP = {}
    local function wpList()
        local PS = shared.DiiUiPersist
        local key = tostring(game.PlaceId)
        local store = memWP
        if PS then
            if type(PS.Data.waypoints) ~= "table" then PS.Data.waypoints = {} end
            store = PS.Data.waypoints
        end
        if type(store[key]) ~= "table" then store[key] = {} end
        return store[key]
    end
    local function wpSave()
        local PS = shared.DiiUiPersist
        if PS and PS.Data.enabled then PS.Save() end
    end

    Inv.waypointTab = function()
        clearContent()
        label("📌 SIMPAN LOKASI")
        small("Simpan posisi favoritmu di map ini (tempat nongkrong, spot voice chat, pos hutan), lalu teleport kembali kapan saja. Daftar tersimpan otomatis per map.")
        local box = textbox("Nama lokasi (boleh kosong)")
        button("📍  Simpan posisi sekarang", function()
            local r = myRoot()
            if not r then toast("Karakter belum siap") return end
            local list = wpList()
            local name = string.sub(box.Text or "", 1, 30)
            if name == "" then name = "Lokasi " .. (#list + 1) end
            local p = r.Position
            list[#list + 1] = {name = name, x = p.X, y = p.Y, z = p.Z}
            wpSave()
            toast("Tersimpan: " .. name)
            Inv.waypointTab()
        end, {noKey = true})

        local list = wpList()
        label("🗺 LOKASI TERSIMPAN  (" .. #list .. ")")
        if #list == 0 then small("Belum ada lokasi. Berdiri di tempat yang diinginkan lalu tekan tombol simpan.") end
        for i, w in ipairs(list) do
            local row
            row = button("🚀  " .. tostring(w.name), function()
                local r = myRoot()
                if not r then return end
                r.AssemblyLinearVelocity = Vector3.zero
                r.CFrame = CFrame.new(w.x, w.y + 3, w.z)
                toast("Teleport ke " .. tostring(w.name))
            end, {noKey = true})
            addDel(row, function()
                for j, x in ipairs(list) do
                    if x == w then table.remove(list, j) break end
                end
                wpSave()
                Inv.waypointTab()
            end)
        end
    end

    --------------------------------------------------------------
    -- 🧰 ALAT JALAN-JALAN: Klik Teleport, Anti Void, Lompat Terus, Duduk
    --------------------------------------------------------------
    local CT = {On = false}
    local AV = {On = false, Safe = nil, Acc = 0, Conn = nil}
    local IJ = {On = false}

    -- Klik Teleport: PC = Ctrl + klik, HP = ketuk dunia (bukan geser kamera)
    local function clickTeleport(pos)
        local cam = workspace.CurrentCamera
        local r = myRoot()
        if not (cam and r) then return end
        local ray = cam:ScreenPointToRay(pos.X, pos.Y)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {LP.Character}
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
        if hit then
            r.AssemblyLinearVelocity = Vector3.zero
            r.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3.5, 0))
        end
    end
    local touchStart = {}
    UIS.InputBegan:Connect(function(input, gp)
        if not CT.On or gp then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl) then
                pcall(clickTeleport, input.Position)
            end
        elseif input.UserInputType == Enum.UserInputType.Touch then
            touchStart[input] = {pos = input.Position, t = os.clock()}
        end
    end)
    UIS.InputEnded:Connect(function(input, gp)
        local s = touchStart[input]
        touchStart[input] = nil
        if not s or not CT.On or gp then return end
        if (input.Position - s.pos).Magnitude < 10 and os.clock() - s.t < 0.3 then
            pcall(clickTeleport, input.Position)
        end
    end)

    -- Anti Void: kalau jatuh keluar map, balik ke posisi aman terakhir
    local function stopAV()
        AV.On = false
        if AV.Conn then AV.Conn:Disconnect() AV.Conn = nil end
    end
    local function startAV()
        AV.On = true
        if AV.Conn then AV.Conn:Disconnect() end
        AV.Conn = RunService.Heartbeat:Connect(function(dt)
            local r, hum = myRoot(), myHumanoid()
            if not (r and hum) or hum.Health <= 0 then return end
            AV.Acc = AV.Acc + dt
            if hum.FloorMaterial ~= Enum.Material.Air and AV.Acc > 0.5 then
                AV.Acc = 0
                AV.Safe = r.Position
            end
            if AV.Safe and r.Position.Y < workspace.FallenPartsDestroyHeight + 80 then
                r.AssemblyLinearVelocity = Vector3.zero
                r.CFrame = CFrame.new(AV.Safe + Vector3.new(0, 5, 0))
                toast("Anti Void: kamu dikembalikan ke tempat aman")
            end
        end)
    end

    -- Lompat Terus
    UIS.JumpRequest:Connect(function()
        if not IJ.On then return end
        local hum = myHumanoid()
        if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
    end)

    Gui.Destroying:Connect(function() stopAV() CT.On = false IJ.On = false end)

    Inv.walkToolsTab = function()
        clearContent()
        label("🧰 ALAT JALAN-JALAN")
        label("🖱 KLIK TELEPORT")
        toggleButton("🖱  Klik Teleport", function() return CT.On end, function() CT.On = not CT.On end)
        small("PC: tahan Ctrl lalu klik tempat tujuan. HP: ketuk tempat tujuan di layar (bukan geser). Cocok buat menyeberang jurang atau naik ke tempat tinggi di hutan.")
        label("🕳 ANTI VOID")
        toggleButton("🕳  Anti Void (anti jatuh keluar map)", function() return AV.On end, function()
            if AV.On then stopAV() else startAV() end
        end)
        small("Posisi aman terakhir disimpan otomatis; kalau kamu jatuh ke bawah map, kamu langsung dikembalikan.")
        label("🦘 LOMPAT TERUS")
        toggleButton("🦘  Lompat Terus (infinite jump)", function() return IJ.On end, function() IJ.On = not IJ.On end)
        small("Tekan lompat berkali-kali di udara untuk naik terus.")
        label("🪑 DUDUK")
        button("🪑  Duduk di tempat ini", function()
            local hum = myHumanoid()
            if hum then hum.Sit = true toast("Duduk (lompat untuk berdiri)") end
        end, {noKey = false, id = "Duduk di tempat"})
        small("Terlihat oleh semua pemain. Kalau Anti Duduk menyala, karakter akan langsung berdiri lagi.")
    end

    --------------------------------------------------------------
    -- 🏷 ESP PEMAIN (nama + jarak, tembus tembok)
    --------------------------------------------------------------
    local ESP = {On = false, HL = false, Tags = {}, Loop = 0}
    local function dropTag(p)
        local rec = ESP.Tags[p]
        if rec then
            pcall(function() rec.gui:Destroy() end)
            if rec.hl then pcall(function() rec.hl:Destroy() end) end
            ESP.Tags[p] = nil
        end
    end
    local function clearESP()
        for p in pairs(ESP.Tags) do dropTag(p) end
    end
    local function espStep()
        local me = myRoot()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                local ch = p.Character
                local head = ch and ch:FindFirstChild("Head")
                local rec = ESP.Tags[p]
                if head then
                    if not rec or not rec.gui.Parent or rec.gui.Adornee ~= head then
                        dropTag(p)
                        local g = Instance.new("BillboardGui")
                        g.Name = "DiiEspTag"
                        g.Adornee = head
                        g.AlwaysOnTop = true
                        g.Size = UDim2.fromOffset(160, 34)
                        g.StudioOffset = Vector3.new(0, 2.3, 0)
                        local t = Instance.new("TextLabel")
                        t.Size = UDim2.fromScale(1, 1)
                        t.BackgroundTransparency = 1
                        t.Font = Enum.Font.GothamBold
                        t.TextSize = 13
                        t.TextStrokeTransparency = 0.3
                        t.TextWrapped = true
                        t.Parent = g
                        g.Parent = head
                        rec = {gui = g, txt = t}
                        ESP.Tags[p] = rec
                    end
                    local d = me and math.floor((head.Position - me.Position).Magnitude + 0.5) or 0
                    local sc = hasAccess(p)
                    rec.txt.Text = p.DisplayName .. "\n" .. d .. "m"
                    rec.txt.TextColor3 = sc and Color3.fromRGB(255, 215, 60) or Color3.new(1, 1, 1)
                    if ESP.HL then
                        if not rec.hl or not rec.hl.Parent then
                            local h = Instance.new("Highlight")
                            h.Name = "DiiEspHL"
                            h.FillTransparency = 0.7
                            h.OutlineColor = Color3.new(1, 1, 1)
                            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            h.Parent = ch
                            rec.hl = h
                        end
                        rec.hl.FillColor = sc and Color3.fromRGB(255, 215, 60) or Color3.fromRGB(255, 60, 140)
                    elseif rec.hl then
                        pcall(function() rec.hl:Destroy() end)
                        rec.hl = nil
                    end
                elseif rec then
                    dropTag(p)
                end
            end
        end
        for p in pairs(ESP.Tags) do
            if p.Parent ~= Players then dropTag(p) end
        end
    end
    local function setESP(on)
        ESP.On = on
        ESP.Loop = ESP.Loop + 1
        local my = ESP.Loop
        if on then
            task.spawn(function()
                while ESP.On and ESP.Loop == my and Gui.Parent do
                    pcall(espStep)
                    task.wait(0.2)
                end
                if ESP.Loop == my then clearESP() end
            end)
        else
            clearESP()
        end
    end
    Gui.Destroying:Connect(function() ESP.On = false clearESP() end)

    Inv.espTab = function()
        clearContent()
        label("🏷 ESP PEMAIN")
        small("Menampilkan nama + jarak semua pemain di atas kepalanya, tembus tembok. Berguna untuk mencari teman di hutan yang luas. Pengguna SC berwarna emas.")
        toggleButton("🏷  ESP Nama & Jarak", function() return ESP.On end, function() setESP(not ESP.On) end)
        toggleButton("🌈  Siluet berwarna (highlight)", function() return ESP.HL end, function() ESP.HL = not ESP.HL end)
    end

    --------------------------------------------------------------
    -- 🚶 IKUTI PEMAIN (jalan sendiri mengikuti teman, tanpa menempel)
    --------------------------------------------------------------
    local F = {Target = nil, Gap = 6, Conn = nil, Stuck = 0, Acc = 0}
    local function stopFollow(msg)
        F.Target = nil
        if F.Conn then F.Conn:Disconnect() F.Conn = nil end
        local hum, r = myHumanoid(), myRoot()
        if hum and r then pcall(function() hum:MoveTo(r.Position) end) end
        if msg then toast(msg) end
        if Inv.followTab and Inv.isActive(Inv.followTab) then task.defer(Inv.followTab) end
    end
    local function startFollow(p)
        F.Target = p
        F.Stuck, F.Acc = 0, 0
        if F.Conn then F.Conn:Disconnect() end
        F.Conn = RunService.Heartbeat:Connect(function(dt)
            local tp = F.Target
            if not tp or tp.Parent ~= Players then stopFollow("Target keluar dari server") return end
            F.Acc = F.Acc + dt
            if F.Acc < 0.15 then return end
            local step = F.Acc
            F.Acc = 0
            local tr = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart")
            local hum, r = myHumanoid(), myRoot()
            if not (tr and hum and r) or hum.Health <= 0 then return end
            local flat = Vector3.new(tr.Position.X - r.Position.X, 0, tr.Position.Z - r.Position.Z)
            if flat.Magnitude > F.Gap then
                hum:MoveTo(tr.Position - flat.Unit * (F.Gap * 0.6))
                local v = r.AssemblyLinearVelocity
                local sp = Vector3.new(v.X, 0, v.Z).Magnitude
                if sp < 1.5 then F.Stuck = F.Stuck + step else F.Stuck = 0 end
                if F.Stuck > 0.6 then hum.Jump = true F.Stuck = 0 end
            else
                hum:MoveTo(r.Position)
                F.Stuck = 0
            end
        end)
        toast("Mengikuti " .. p.DisplayName)
        if Inv.followTab and Inv.isActive(Inv.followTab) then task.defer(Inv.followTab) end
    end
    -- lompat manual = berhenti mengikuti
    UIS.JumpRequest:Connect(function()
        if F.Target then stopFollow("Berhenti mengikuti (kamu lompat)") end
    end)
    Gui.Destroying:Connect(function() stopFollow() end)

    Inv.followTab = function()
        clearContent()
        label("🚶 IKUTI PEMAIN")
        small("Karaktermu berjalan sendiri mengikuti pemain pilihan (bukan menempel): berhenti di jarak aman dan lompat kalau tersangkut. Lompat manual = berhenti.")
        local st = label(F.Target and ("✅ Mengikuti: " .. dn(F.Target)) or "Belum mengikuti siapa pun")
        st.Font = Enum.Font.GothamSemibold
        st.TextSize = 13
        slider("Jarak berhenti (stud)", 3, 25, F.Gap, 1, function(v) F.Gap = v end)
        if F.Target then
            button("⏹  Berhenti mengikuti", function() stopFollow("Berhenti mengikuti") end, {noKey = true})
        end
        label("👥 PILIH PEMAIN")
        local n = 0
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                n = n + 1
                button((F.Target == p and "✅  " or "🚶  ") .. dn(p), function() startFollow(p) end, {noKey = true})
            end
        end
        if n == 0 then small("Belum ada pemain lain di server ini.") end
    end
    local function refreshFollow()
        task.delay(0.4, function()
            if Gui.Parent and Inv.followTab and Inv.isActive(Inv.followTab) then Inv.followTab() end
        end)
    end
    Players.PlayerAdded:Connect(refreshFollow)
    Players.PlayerRemoving:Connect(refreshFollow)

    --------------------------------------------------------------
    -- 🔭 ZOOM KAMERA (zoom jauh tanpa batas / first person)
    --------------------------------------------------------------
    local Z = {On = false, Max = nil, OrigMax = nil, OrigMin = nil}
    local function rememberZoom()
        if not Z.OrigMax then Z.OrigMax, Z.OrigMin = LP.CameraMaxZoomDistance, LP.CameraMinZoomDistance end
    end
    local function applyZoom()
        rememberZoom()
        LP.CameraMaxZoomDistance = Z.Max or 1000
        LP.CameraMinZoomDistance = 0.5
    end
    local function resetZoom()
        if Z.OrigMax then
            LP.CameraMaxZoomDistance = Z.OrigMax
            LP.CameraMinZoomDistance = Z.OrigMin
        end
        Z.OrigMax, Z.OrigMin = nil, nil
    end
    LP.CharacterAdded:Connect(function()
        if Z.On then task.delay(1, applyZoom) end
    end)

    Inv.zoomTab = function()
        clearContent()
        label("🔭 ZOOM KAMERA")
        small("Buka batas zoom kamera: bisa menjauh sampai melihat seluruh area nongkrong / hutan, atau mendekat sampai first person. Scroll mouse / cubit layar untuk zoom.")
        toggleButton("🔭  Buka batas zoom", function() return Z.On end, function()
            Z.On = not Z.On
            if Z.On then applyZoom() else resetZoom() end
        end)
        slider("Zoom maksimum (stud)", 50, 2000, Z.Max or 1000, 50, function(v)
            Z.Max = v
            if Z.On then applyZoom() end
        end)
        button("↩  Kembalikan zoom bawaan", function()
            Z.On = false
            resetZoom()
            Inv.zoomTab()
        end, {noKey = true})
    end

    --------------------------------------------------------------
    -- 📡 RADAR PEMAIN  |  🙈 SEMBUNYIKAN PEMAIN  |  🔁 RESPAWN DI TEMPAT
    -- Semua hanya memengaruhi tampilan / karakter milikmu sendiri.
    --------------------------------------------------------------
    local function pName(p)
        if p.DisplayName ~= p.Name then return p.DisplayName .. " (@" .. p.Name .. ")" end
        return p.Name
    end
    local function distTo(p)
        local r = myRoot()
        local t = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if r and t then return (r.Position - t.Position).Magnitude end
        return nil
    end

    ---------------- 📡 RADAR PEMAIN ----------------
    local R = {Alert = false, AlertDist = 30, Near = {}, Live = nil}
    local function radarRowText(p)
        local d = distTo(p)
        local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
        local hp = hum and (" | ❤ " .. math.floor(hum.Health)) or ""
        return "📡  " .. pName(p) .. "  •  " .. (d and (math.floor(d) .. " stud") or "tidak terlihat") .. hp
    end
    local function tpToPlayer(p)
        local r = myRoot()
        local t = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if r and t then
            r.CFrame = t.CFrame * CFrame.new(0, 0, 3)
            toast("Teleport ke " .. p.DisplayName)
        else
            toast("Pemain itu belum punya karakter")
        end
    end
    Inv.radarTab = function()
        clearContent()
        label("📡 RADAR PEMAIN")
        small("Daftar pemain diurutkan dari yang paling dekat, jarak & darah diperbarui otomatis. Ketuk nama = teleport ke sebelah pemain itu.")
        toggleButton("🔔  Peringatan pemain mendekat", function() return R.Alert end, function()
            R.Alert = not R.Alert
            R.Near = {}
        end)
        slider("Jarak peringatan (stud)", 10, 200, R.AlertDist, 5, function(v) R.AlertDist = v end)
        label("👥 PEMAIN DI SERVER")
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then list[#list + 1] = p end
        end
        table.sort(list, function(a, b) return (distTo(a) or 1e9) < (distTo(b) or 1e9) end)
        local rows = {}
        for _, p in ipairs(list) do
            rows[p] = button(radarRowText(p), function() tpToPlayer(p) end, {noKey = true})
        end
        if #list == 0 then small("Belum ada pemain lain di server ini.") end
        local id = {}
        R.Live = id
        task.spawn(function()
            while Gui.Parent and R.Live == id and Inv.isActive(Inv.radarTab) do
                for p, b in pairs(rows) do
                    if b.Parent and p.Parent then b.Text = radarRowText(p) end
                end
                task.wait(0.5)
            end
        end)
    end
    task.spawn(function()
        while Gui.Parent do
            task.wait(0.5)
            if R.Alert then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP then
                        local d = distTo(p)
                        if d and d <= R.AlertDist and not R.Near[p] then
                            R.Near[p] = true
                            toast("⚠ " .. p.DisplayName .. " mendekat (" .. math.floor(d) .. " stud)")
                        elseif (not d or d > R.AlertDist + 10) and R.Near[p] then
                            R.Near[p] = nil
                        end
                    end
                end
            end
        end
    end)
    Players.PlayerRemoving:Connect(function(p) R.Near[p] = nil end)

    ---------------- 🙈 SEMBUNYIKAN PEMAIN ----------------
    local H = {On = false, Max = 0, Hidden = {}}
    local function setHidden(p, hide)
        local ch = p.Character
        if not ch then return end
        for _, d in ipairs(ch:GetDescendants()) do
            if d:IsA("BasePart") then d.LocalTransparencyModifier = hide and 1 or 0 end
        end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.DisplayDistanceType = hide and Enum.HumanoidDisplayDistanceType.None
                or Enum.HumanoidDisplayDistanceType.Viewer
        end
    end
    local function showAllPlayers()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and H.Hidden[p] then pcall(setHidden, p, false) end
        end
        H.Hidden = {}
    end
    task.spawn(function()
        while Gui.Parent do
            task.wait(0.3)
            if H.On then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP then
                        local hide = true
                        if H.Max > 0 then
                            local d = distTo(p)
                            hide = d ~= nil and d <= H.Max
                        end
                        if hide then
                            pcall(setHidden, p, true)
                            H.Hidden[p] = true
                        elseif H.Hidden[p] then
                            pcall(setHidden, p, false)
                            H.Hidden[p] = nil
                        end
                    end
                end
            end
        end
    end)
    Players.PlayerRemoving:Connect(function(p) H.Hidden[p] = nil end)
    Inv.hideTab = function()
        clearContent()
        label("🙈 SEMBUNYIKAN PEMAIN")
        small("Menyembunyikan karakter & nama pemain lain di layarmu saja (mereka tetap ada di server). Berguna untuk layar bersih saat foto/rekam, atau mengurangi lag di tempat ramai.")
        toggleButton("🙈  Sembunyikan pemain lain", function() return H.On end, function()
            H.On = not H.On
            if not H.On then showAllPlayers() end
        end)
        slider("Hanya yang lebih dekat dari (stud, 0 = semua)", 0, 300, H.Max, 10, function(v)
            H.Max = v
        end)
        button("👁  Tampilkan semua lagi", function()
            H.On = false
            showAllPlayers()
            Inv.hideTab()
        end, {noKey = true})
    end

    ---------------- 🔁 RESPAWN DI TEMPAT ----------------
    local RS = {Auto = false, Last = nil, Pending = nil}
    task.spawn(function()
        while Gui.Parent do
            task.wait(0.2)
            local ch = LP.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            local r = myRoot()
            if hum and r and hum.Health > 0 and r.Position.Y > workspace.FallenPartsDestroyHeight + 30 then
                RS.Last = r.CFrame
            end
        end
    end)
    local function hookChar(ch)
        local hum = ch:WaitForChild("Humanoid", 10)
        if not hum then return end
        hum.Died:Connect(function()
            if RS.Auto and RS.Last and not RS.Pending then RS.Pending = RS.Last end
        end)
    end
    LP.CharacterAdded:Connect(function(ch)
        task.spawn(hookChar, ch)
        local cf = RS.Pending
        if not cf then return end
        RS.Pending = nil
        local r = ch:WaitForChild("HumanoidRootPart", 10)
        if not r then return end
        for _ = 1, 6 do
            task.wait(0.15)
            if r.Parent then r.CFrame = cf end
        end
    end)
    if LP.Character then task.spawn(hookChar, LP.Character) end
    Inv.respawnTab = function()
        clearContent()
        label("🔁 RESPAWN DI TEMPAT")
        small("Respawn untuk memperbaiki karakter yang nyangkut/glitch tanpa kembali ke spawn. Aktifkan mode otomatis supaya setelah mati kamu muncul lagi di posisi terakhir yang aman (cocok untuk obby).")
        toggleButton("♻  Otomatis respawn di tempat mati", function() return RS.Auto end, function()
            RS.Auto = not RS.Auto
        end)
        button("🔁  Respawn sekarang di posisi ini", function()
            local r = myRoot()
            local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
            if not (r and hum) then toast("Karakter belum siap") return end
            RS.Pending = r.CFrame
            hum.Health = 0
            toast("Respawn di posisi yang sama...")
        end, {noKey = true})
        button("📍  Kembali ke posisi aman terakhir", function()
            local r = myRoot()
            if r and RS.Last then
                r.CFrame = RS.Last
                toast("Kembali ke posisi terakhir yang aman")
            else
                toast("Belum ada posisi tersimpan")
            end
        end, {noKey = true})
    end
end)()

-- 💨 DASH & 🐰 BUNNY HOP (hanya memengaruhi karakter sendiri)
xpcall(function()
local Dash = {Power = 70}
Inv.dashTab = function()
    clearContent()
    label("💨 DASH")
    label("Lesatan cepat ke arah jalan (atau arah menghadap kalau diam). Atur kekuatan lalu tekan tombol; tombol bisa dipasang keybind.")
    slider("Kekuatan Dash", 20, 250, Dash.Power, 5, function(v) Dash.Power = v end)
    button("💨  DASH SEKARANG", function()
        local c = LP.Character
        local root = c and c:FindFirstChild("HumanoidRootPart")
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        local dir = hum.MoveDirection
        if dir.Magnitude < 0.1 then dir = root.CFrame.LookVector end
        dir = Vector3.new(dir.X, 0, dir.Z)
        if dir.Magnitude < 0.01 then return end
        dir = dir.Unit
        local power = Dash.Power
        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < 0.25 and root.Parent do
                root.AssemblyLinearVelocity = Vector3.new(dir.X * power, root.AssemblyLinearVelocity.Y, dir.Z * power)
                RunService.Heartbeat:Wait()
            end
        end)
    end, {id = "dash_now"})
end

local BH = {On = false}
local bhConn = RunService.Heartbeat:Connect(function()
    if not BH.On then return end
    local hum = myHumanoid()
    if hum and hum.Health > 0 and hum.MoveDirection.Magnitude > 0.1 and hum.FloorMaterial ~= Enum.Material.Air then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)
Gui.Destroying:Connect(function() bhConn:Disconnect() end)
Inv.bhopTab = function()
    clearContent()
    label("🐰 BUNNY HOP")
    label("Lompat otomatis terus-menerus selama kamu berjalan, tanpa perlu menekan tombol lompat. Kecepatan lompat ikut pengaturan Speed & Jump.")
    toggleButton("🐰  Bunny Hop (lompat otomatis)", function() return BH.On end, function() BH.On = not BH.On end)
end
end, function(e) warn("[DiiUi] Dash/Bunny Hop gagal dimuat: " .. tostring(e)) end)
Inv.dashTab = Inv.dashTab or function() clearContent() label("💨 Dash gagal dimuat (cek console F9).") end
Inv.bhopTab = Inv.bhopTab or function() clearContent() label("🐰 Bunny Hop gagal dimuat (cek console F9).") end


-- 📱 HP & TABLET: item di inventory (Tool lokal) + tombol 📱 di layar -> layar HP/Tablet
-- Isi: 📞 Telepon (suara asli), 📷 Kamera, 🎮 Game (25 game), 🕒 Jam (wallpaper = foto grup)
-- Semua hanya tampil di layar sendiri. Dibungkus xpcall + fungsi sendiri supaya kalau ada error
-- tidak merusak script utama dan tidak kena batas jumlah variabel lokal.
xpcall(function()
local Ph = {Have = {HP = false, TAB = false}, Tools = {}, Launch = {}, Token = 0, Conns = {}}
local C_BG, C_ACC, C_CELL = Color3.fromRGB(18, 16, 30), Color3.fromRGB(120, 80, 220), Color3.fromRGB(32, 29, 50)
local WHITE3 = Color3.new(1, 1, 1)
local GREEN, DIM, YEL, RED = Color3.fromRGB(60, 180, 100), Color3.fromRGB(22, 20, 36), Color3.fromRGB(240, 200, 60), Color3.fromRGB(190, 50, 70)

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        pcall(function() o[k] = v end)
    end
    if parent then o.Parent = parent end
    return o
end
local function round(o, r) mk("UICorner", {CornerRadius = UDim.new(0, r or 8)}, o) end
local function pbtn(text, parent, size, pos, cb, color)
    local b = mk("TextButton", {Text = text, Size = size, Position = pos or UDim2.new(), BackgroundColor3 = color or C_CELL,
        TextColor3 = WHITE3, Font = Enum.Font.GothamSemibold, TextSize = 14, TextWrapped = true, BorderSizePixel = 0}, parent)
    round(b, 8)
    if cb then b.MouseButton1Click:Connect(cb) end
    return b
end
local function plabel(text, parent, size, pos, ts)
    return mk("TextLabel", {Text = text, Size = size, Position = pos or UDim2.new(), BackgroundTransparency = 1,
        TextColor3 = WHITE3, Font = Enum.Font.GothamSemibold, TextSize = ts or 14, TextWrapped = true}, parent)
end
local function shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(1, i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

local PhGui = mk("ScreenGui", {Name = "DiiPhone", ResetOnSpawn = false, DisplayOrder = 40,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
pcall(function() PhGui.Parent = Gui.Parent end)
if not PhGui.Parent then PhGui.Parent = LP:FindFirstChildOfClass("PlayerGui") end

local function newToken()
    Ph.Token = Ph.Token + 1
    for _, c in ipairs(Ph.Conns) do pcall(function() c:Disconnect() end) end
    Ph.Conns = {}
    return Ph.Token
end
local function page()
    local tok = newToken()
    if Ph.Wall and Ph.Wall.Parent then Ph.Wall.Visible = false end
    if Ph.Content then
        for _, c in ipairs(Ph.Content:GetChildren()) do c:Destroy() end
    end
    return tok
end
local function head(text) return plabel(text, Ph.Content, UDim2.new(1, -8, 0, 20), UDim2.fromOffset(4, 0), 12) end
local function foot(text, cb) return pbtn(text, Ph.Content, UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -34), cb) end

-- papan tombol rows x cols; mengembalikan daftar sel
local function gridBoard(rows, cols, y0, reserve, onClick, textSize)
    local gap = 4
    local S = math.floor(math.min((Ph.CW - 16 - (cols - 1) * gap) / cols, (Ph.CH - y0 - (reserve or 0) - 6 - (rows - 1) * gap) / rows))
    if S < 20 then S = 20 end
    local W, H = cols * S + (cols - 1) * gap, rows * S + (rows - 1) * gap
    local box = mk("Frame", {Size = UDim2.fromOffset(W, H), Position = UDim2.new(0.5, -math.floor(W / 2), 0, y0), BackgroundTransparency = 1}, Ph.Content)
    local cells = {}
    for r = 0, rows - 1 do
        for c = 0, cols - 1 do
            local i = r * cols + c + 1
            local b = pbtn("", box, UDim2.fromOffset(S, S), UDim2.fromOffset(c * (S + gap), r * (S + gap)), function()
                if onClick then onClick(i, r, c) end
            end)
            b.TextSize = textSize or math.max(14, math.floor(S * 0.5))
            b.Font = Enum.Font.GothamBold
            cells[i] = b
        end
    end
    return cells, box, S
end
local function countdown(tok, secs, onTick, onEnd)
    task.spawn(function()
        local t0 = os.clock()
        while tok == Ph.Token do
            local left = secs - (os.clock() - t0)
            if left <= 0 then break end
            onTick(left)
            task.wait(0.1)
        end
        if tok == Ph.Token then onEnd() end
    end)
end

local G = {}
local showHome, showPhone, showCall, showGames, showSnake, showTap, showClock
local openDevice, closeDevice

-- klon karakter untuk tampilan video call
local function charClone(plr)
    local c = plr.Character
    if not c then return nil end
    local old = c.Archivable
    c.Archivable = true
    local ok, cl = pcall(function() return c:Clone() end)
    c.Archivable = old
    if not ok or not cl then return nil end
    for _, d in ipairs(cl:GetDescendants()) do
        if d:IsA("BaseScript") or d:IsA("Sound") then
            d:Destroy()
        elseif d:IsA("BasePart") then
            d.Anchored = true
        end
    end
    local hum = cl:FindFirstChildOfClass("Humanoid")
    if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
    return cl
end

---------------- SUARA TELEPON ASLI (Audio API voice chat Roblox) ----------------
-- Saat tersambung, suara lawan bicara dimasukkan ke speaker-mu LANGSUNG (tanpa hitungan jarak),
-- jadi tetap terdengar walau kalian berjauhan di map. Syarat: game mengaktifkan voice chat dan
-- pemain itu punya VC. Sinyal telepon (dering / terima / tolak / tutup) dikirim lewat 1 baris chat
-- kecil "[DUIC] ..." yang otomatis disembunyikan di chat pengguna script ini.
Ph.Vc = {Seen = {}, Volume = 1, Muted = false, Last = {}, PingAt = 0, Cons = {}}
local Vc = Ph.Vc
do
    local TextChatService = game:GetService("TextChatService")
    local SoundService = game:GetService("SoundService")
    local TAG = "[DUIC] "
    local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
    local function toB36(n)
        n = math.floor(n)
        if n <= 0 then return "0" end
        local s = ""
        while n > 0 do
            local r = n % 36
            s = B36:sub(r + 1, r + 1) .. s
            n = (n - r) / 36
        end
        return s
    end
    local function fromB36(s)
        local n = 0
        for c in s:gmatch(".") do
            local i = B36:find(c, 1, true)
            if not i then return nil end
            n = n * 36 + (i - 1)
        end
        return n
    end
    local function sendText(text)
        pcall(function()
            local ch = TextChatService:FindFirstChild("TextChannels")
            local general = ch and ch:FindFirstChild("RBXGeneral")
            if general then
                general:SendAsync(text)
            else
                game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents.SayMessageRequest:FireServer(text, "All")
            end
        end)
    end

    ---------------- AUDIO ----------------
    local function findInput(plr)
        local function try(root)
            if not root then return nil end
            local ok, r = pcall(function() return root:FindFirstChildWhichIsA("AudioDeviceInput", true) end)
            if ok then return r end
            return nil
        end
        return try(plr) or try(plr.Character)
    end

    function Vc.StopListen()
        if Vc.Folder then pcall(function() Vc.Folder:Destroy() end) end
        Vc.Folder, Vc.Fader, Vc.Analyzer, Vc.Input = nil, nil, nil, nil
    end

    function Vc.Apply()
        if Vc.Fader then
            pcall(function() Vc.Fader.Volume = Vc.Muted and 0 or Vc.Volume end)
        end
    end

    -- sambungkan suara pemain `plr` ke speaker lokal (non-spasial)
    function Vc.Listen(plr)
        Vc.StopListen()
        local inp = findInput(plr)
        if not inp then return false, "noinput" end
        local ok, err = pcall(function()
            local folder = Instance.new("Folder")
            folder.Name = "DiiCallAudio"
            folder.Parent = SoundService
            Vc.Folder = folder
            local fader = Instance.new("AudioFader")
            fader.Volume = Vc.Muted and 0 or Vc.Volume
            fader.Parent = folder
            local out = Instance.new("AudioDeviceOutput")
            pcall(function() out.Player = LP end) -- speaker milik kita sendiri (bukan spasial)
            out.Parent = folder
            local an = Instance.new("AudioAnalyzer")
            an.Parent = folder
            local function wire(a, b)
                local w = Instance.new("Wire")
                w.SourceInstance = a
                w.TargetInstance = b
                w.Parent = folder
            end
            wire(inp, fader)
            wire(fader, out)
            wire(fader, an)
            Vc.Fader, Vc.Analyzer, Vc.Input = fader, an, inp
        end)
        if not ok then
            Vc.StopListen()
            return false, tostring(err)
        end
        return true
    end

    ---------------- SINYAL ----------------
    function Vc.Send(kind, plr)
        sendText(TAG .. kind .. (plr and toB36(plr.UserId) or ""))
    end

    function Vc.Ping()
        if os.clock() - Vc.PingAt < 20 then
            toast("⏳ Tunggu sebentar sebelum cari lagi")
            return
        end
        Vc.PingAt = os.clock()
        sendText(TAG .. "P")
        toast("📡 Mencari pengguna script... (lihat tanda 🟣 di daftar)")
    end

    ---------------- BAR PANGGILAN (tetap muncul walau layar HP ditutup) ----------------
    function Vc.EnsureBar()
        if Vc.Bar and Vc.Bar.Parent then return end
        local f = mk("Frame", {Name = "CallBar", Size = UDim2.fromOffset(270, 40), Position = UDim2.new(0.5, -135, 0, 6),
            BackgroundColor3 = Color3.fromRGB(20, 60, 40), BorderSizePixel = 0, Active = true, Draggable = true,
            ZIndex = 50, Visible = false}, PhGui)
        round(f, 20)
        local t = plabel("", f, UDim2.new(1, -92, 1, 0), UDim2.fromOffset(14, 0), 12)
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.ZIndex = 51
        local open = pbtn("📞", f, UDim2.fromOffset(34, 30), UDim2.new(1, -82, 0, 5), function()
            local A = Vc.Active
            if not A then return end
            if not Ph.Frame then openDevice(Ph.ActiveKind or "HP") end
            showCall(A.plr)
        end)
        open.ZIndex = 51
        local stop = pbtn("🔴", f, UDim2.fromOffset(34, 30), UDim2.new(1, -42, 0, 5), function() Vc.End(true) end, RED)
        stop.ZIndex = 51
        Vc.Bar, Vc.BarText = f, t
    end

    function Vc.StatusText(A, short)
        if A.state == "ring" then
            return "Memanggil" .. string.rep(".", (math.floor((os.clock() - A.t0) * 3) % 3) + 1)
        elseif A.state == "declined" then
            return "❌ Panggilan ditolak"
        elseif A.state == "self" then
            return "🪞 Tes kamera depan (tidak ada suara)"
        end
        local s = math.floor(os.clock() - (A.tc or os.clock()))
        local line = string.format("🟢 %02d:%02d", s // 60, s % 60)
        if A.speaking then
            line = line .. "  🗣 berbicara"
        elseif A.theirMuted then
            line = line .. "  🔇 mic dia mati"
        end
        if short then return line end
        if A.err == "noinput" then
            line = line .. "\n⚠ Suara dia tidak terdeteksi (game belum aktifkan voice chat / dia tanpa VC)"
        elseif A.err then
            line = line .. "\n⚠ Audio gagal: " .. tostring(A.err):sub(1, 60)
        elseif A.oneway then
            line = line .. "\n🟡 Satu arah: dia belum jawab / belum pakai script"
        end
        if A.noSignal and not A.err then
            local api = "?"
            pcall(function() api = tostring(game:GetService("VoiceChatService").UseAudioApi):gsub("Enum.AudioApiRollout.", "") end)
            line = line .. "\n⚠ Sambungan suara sudah dipasang tapi belum ada suara masuk (mic dia aktif: " .. tostring(A.inActive)
                .. ", Audio API: " .. api .. "). Minta dia bicara; kalau tetap sunyi saat jauh, server game tidak mengirim suara pemain yang jauh - dekati dia sekali dulu."
        end
        return line
    end

    function Vc.Refresh()
        local bar = Vc.Bar
        if not bar or not bar.Parent then return end
        local A = Vc.Active
        if not A then
            bar.Visible = false
            return
        end
        bar.Visible = true
        Vc.BarText.Text = "📞 " .. A.plr.DisplayName .. "   " .. Vc.StatusText(A, true)
        bar.BackgroundColor3 = A.speaking and Color3.fromRGB(30, 110, 60) or Color3.fromRGB(20, 60, 40)
    end

    ---------------- ALUR PANGGILAN ----------------
    function Vc.End(notify)
        local A = Vc.Active
        if not A then return end
        Vc.Active = nil
        if notify and A.plr ~= LP and A.state ~= "declined" then Vc.Send("E", A.plr) end
        Vc.StopListen()
        Vc.Refresh()
    end

    function Vc.Connect(A)
        A.state = "connected"
        A.tc = os.clock()
        if A.plr ~= LP then
            local ok, why = Vc.Listen(A.plr)
            A.err = (not ok) and why or nil
        end
        Vc.Loop()
    end

    function Vc.Start(plr)
        if Vc.Active and Vc.Active.plr == plr then return end
        Vc.End(true)
        local A = {plr = plr, state = (plr == LP) and "self" or "ring", t0 = os.clock()}
        Vc.Active = A
        Vc.EnsureBar()
        if plr ~= LP then Vc.Send("R", plr) end
        Vc.Loop()
    end

    function Vc.Answer(plr)
        Vc.End(true)
        local A = {plr = plr, state = "connected", t0 = os.clock()}
        Vc.Active = A
        Vc.EnsureBar()
        Vc.Send("Y", plr)
        Vc.Connect(A)
    end

    function Vc.Loop()
        if Vc.Running then return end
        Vc.Running = true
        task.spawn(function()
            local lastTry = 0
            while Vc.Active do
                local A = Vc.Active
                local now = os.clock()
                if A.plr ~= LP and A.plr.Parent ~= Players then
                    Vc.End(false)
                    toast("📞 Panggilan terputus (pemain keluar)")
                    break
                end
                if A.state == "ring" and now - A.t0 > 15 then
                    A.oneway = true
                    Vc.Connect(A)
                end
                if A.state == "connected" and A.plr ~= LP then
                    if (not Vc.Folder or not Vc.Input or not Vc.Input.Parent) and now - lastTry > 2 then
                        lastTry = now
                        local ok, why = Vc.Listen(A.plr)
                        A.err = (not ok) and why or nil
                    end
                    local lvl = 0
                    if Vc.Analyzer then pcall(function() lvl = Vc.Analyzer.PeakLevel end) end
                    A.lvl = lvl
                    A.speaking = (not Vc.Muted) and lvl > 0.02
                    if lvl > 0.005 then A.everHeard = true end
                    local m = false
                    if Vc.Input then pcall(function() m = Vc.Input.Muted end) end
                    A.theirMuted = m
                    pcall(function() A.inActive = Vc.Input and Vc.Input.Active end)
                    -- belum pernah ada suara masuk: tandai, lalu pasang ulang sambungan tiap 5 detik
                    if not A.everHeard and A.tc and now - A.tc > 6 and not m then
                        A.noSignal = true
                        if now - (A.lastRewire or 0) > 5 then
                            A.lastRewire = now
                            local ok2, why2 = Vc.Listen(A.plr)
                            A.err = (not ok2) and why2 or nil
                        end
                    else
                        A.noSignal = false
                    end
                end
                Vc.Refresh()
                task.wait(0.2)
            end
            Vc.Running = false
            Vc.Refresh()
        end)
    end

    ---------------- TELEPON MASUK ----------------
    function Vc.ShowIncoming(plr)
        if Vc.Pop then pcall(function() Vc.Pop:Destroy() end) end
        local f = mk("Frame", {Name = "Incoming", Size = UDim2.fromOffset(290, 90), Position = UDim2.new(0.5, -145, 0, 52),
            BackgroundColor3 = Color3.fromRGB(26, 22, 48), BorderSizePixel = 0, ZIndex = 60, Active = true, Draggable = true}, PhGui)
        round(f, 14)
        mk("UIStroke", {Color = Color3.fromRGB(120, 80, 220), Thickness = 2}, f)
        local t = plabel("📞 " .. plr.DisplayName .. " menelepon...", f, UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 4), 14)
        t.ZIndex = 61
        local yes = pbtn("✅ Terima", f, UDim2.new(0.5, -9, 0, 38), UDim2.fromOffset(6, 44), function()
            f:Destroy()
            Vc.Pop = nil
            Vc.Answer(plr)
            if not Ph.Frame then openDevice(Ph.ActiveKind or "HP") end
            showCall(plr)
        end, GREEN)
        yes.ZIndex = 61
        local no = pbtn("❌ Tolak", f, UDim2.new(0.5, -9, 0, 38), UDim2.new(0.5, 3, 0, 44), function()
            f:Destroy()
            Vc.Pop = nil
            Vc.Send("N", plr)
        end, RED)
        no.ZIndex = 61
        Vc.Pop = f
        task.delay(25, function()
            if f.Parent then
                f:Destroy()
                if Vc.Pop == f then Vc.Pop = nil end
            end
        end)
    end

    local function onText(text, plr)
        if type(text) ~= "string" or text:sub(1, #TAG) ~= TAG or not plr or plr == LP then return end
        local key = plr.UserId .. text
        local now = os.clock()
        if Vc.Last[key] and now - Vc.Last[key] < 1.5 then return end
        Vc.Last[key] = now
        Vc.Seen[plr.UserId] = true
        local kind = text:sub(#TAG + 1, #TAG + 1)
        local rest = text:sub(#TAG + 2)
        local id = (rest ~= "") and fromB36(rest) or nil
        if kind == "P" then
            task.delay(0.4 + math.random() * 2.5, function() sendText(TAG .. "Q") end)
            return
        end
        if id ~= LP.UserId then return end
        local A = Vc.Active
        if kind == "R" then
            if A and A.plr == plr and A.state == "ring" then
                Vc.Send("Y", plr)
                Vc.Connect(A)
            elseif A then
                Vc.Send("N", plr)
            else
                Vc.ShowIncoming(plr)
            end
        elseif kind == "Y" then
            if A and A.plr == plr and A.state == "ring" then Vc.Connect(A) end
        elseif kind == "N" then
            if A and A.plr == plr and A.state == "ring" then
                A.state = "declined"
                task.delay(2, function() if Vc.Active == A then Vc.End(false) end end)
            end
        elseif kind == "E" then
            if A and A.plr == plr then
                Vc.End(false)
                toast("📞 " .. plr.DisplayName .. " menutup panggilan")
            end
            if Vc.Pop then
                pcall(function() Vc.Pop:Destroy() end)
                Vc.Pop = nil
            end
        end
    end

    -- sembunyikan baris "[DUIC] ..." dari chat milik pengguna script
    pcall(function()
        local old = TextChatService.OnIncomingMessage
        TextChatService.OnIncomingMessage = function(m)
            local props = old and old(m) or nil
            if type(m.Text) == "string" and m.Text:sub(1, #TAG) == TAG then
                props = props or Instance.new("TextChatMessageProperties")
                props.Text = ""
                props.PrefixText = ""
            end
            return props
        end
    end)
    pcall(function()
        table.insert(Vc.Cons, TextChatService.MessageReceived:Connect(function(m)
            local src = m.TextSource
            if src then onText(m.Text, Players:GetPlayerByUserId(src.UserId)) end
        end))
    end)
    local function watch(plr)
        if plr == LP then return end
        table.insert(Vc.Cons, plr.Chatted:Connect(function(msg) onText(msg, plr) end))
    end
    for _, p in ipairs(Players:GetPlayers()) do watch(p) end
    table.insert(Vc.Cons, Players.PlayerAdded:Connect(watch))
end

---------------- HALAMAN UTAMA, TELEPON, JAM ----------------
showHome = function()
    page()
    if Ph.Wall and Ph.Wall.Parent and Ph.Wall.Image ~= "" then Ph.Wall.Visible = true end
    local grid = mk("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1}, Ph.Content)
    mk("UIPadding", {PaddingTop = UDim.new(0, 12), PaddingLeft = UDim.new(0, 10)}, grid)
    mk("UIGridLayout", {CellSize = UDim2.fromOffset(70, 88), CellPadding = UDim2.fromOffset(8, 8)}, grid)
    local apps = {
        {"📞", "Telepon", function() showPhone() end},
        {"📷", "Kamera", function() G.camera() end},
        {"🎮", "Game", function() showGames() end},
        {"🕒", "Jam", function() showClock() end},
    }
    for _, a in ipairs(apps) do
        local holder = mk("Frame", {BackgroundTransparency = 1}, grid)
        local ic = pbtn(a[1], holder, UDim2.fromOffset(60, 60), UDim2.fromOffset(5, 0), function()
            local ok, err = pcall(a[3])
            if not ok then
                warn("[DiiUi HP] app gagal: " .. tostring(err))
                toast("❌ App gagal: " .. tostring(err):sub(1, 60))
                showHome()
            end
        end, C_ACC)
        ic.TextSize = 30
        plabel(a[2], holder, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 64), 12)
    end
end

showPhone = function()
    page()
    plabel("📞 Telepon", Ph.Content, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 2), 16)
    local list = mk("ScrollingFrame", {Size = UDim2.new(1, -8, 1, -30), Position = UDim2.fromOffset(4, 28),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, Ph.Content)
    mk("UIListLayout", {Padding = UDim.new(0, 5)}, list)
    local function row(plr, title, sub)
        local b = pbtn("", list, UDim2.new(1, -4, 0, 50), nil, function()
            Vc.Start(plr)
            showCall(plr)
        end)
        local img = mk("ImageLabel", {Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(6, 7),
            BackgroundColor3 = C_BG, BorderSizePixel = 0}, b)
        round(img, 18)
        task.spawn(function()
            local ok, url = pcall(function()
                return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
            end)
            if ok and img.Parent then img.Image = url end
        end)
        local t = plabel(title .. "\n" .. sub, b, UDim2.new(1, -92, 1, 0), UDim2.fromOffset(48, 0), 12)
        t.TextXAlignment = Enum.TextXAlignment.Left
        plabel("📞", b, UDim2.fromOffset(30, 50), UDim2.new(1, -34, 0, 0), 18)
    end
    local pingB = pbtn("📡  Cari pengguna script lain", list, UDim2.new(1, -4, 0, 32), nil, function() Vc.Ping() end, C_ACC)
    pingB.TextSize = 12
    row(LP, "🪞 Kamera Depan (avatar saya)", "tes tampilan, tanpa suara")
    local myRoot = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local dist = ""
            local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r and myRoot then dist = "  📏 " .. math.floor((r.Position - myRoot.Position).Magnitude) .. " stud" end
            local tag = Vc.Seen[p.UserId] and "🟣 pakai script" or "tanpa script / belum terdeteksi"
            row(p, p.DisplayName .. " (@" .. p.Name .. ")", tag .. dist)
        end
    end
    local note = plabel("🔊 Suara asli lewat voice chat Roblox: terdengar walau jauh. Kalau lawan juga pakai script, kalian saling dengar jarak jauh. Perlu voice chat aktif di game.",
        list, UDim2.new(1, -8, 0, 60), nil, 11)
    note.TextColor3 = Color3.fromRGB(170, 165, 200)
end

showCall = function(plr)
    local tok = page()
    local c = Ph.Content
    local vpf = mk("ViewportFrame", {Size = UDim2.new(1, -8, 1, -112), Position = UDim2.fromOffset(4, 4),
        BackgroundColor3 = Color3.fromRGB(10, 10, 20), Ambient = Color3.fromRGB(190, 190, 190),
        LightColor = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0}, c)
    round(vpf, 12)
    local ring = mk("UIStroke", {Color = Color3.fromRGB(80, 230, 130), Thickness = 3, Transparency = 1}, vpf)
    local wm = mk("WorldModel", {}, vpf)
    local cl = charClone(plr)
    if cl then
        cl.Parent = wm
        local focus, look = Vector3.zero, Vector3.new(0, 0, -1)
        local head_, root = cl:FindFirstChild("Head"), cl:FindFirstChild("HumanoidRootPart")
        if head_ then focus = head_.Position - Vector3.new(0, 0.9, 0) elseif root then focus = root.Position end
        if root then look = root.CFrame.LookVector end
        local cam = mk("Camera", {FieldOfView = 45}, vpf)
        vpf.CurrentCamera = cam
        local t0 = os.clock()
        table.insert(Ph.Conns, RunService.RenderStepped:Connect(function()
            local ang = math.sin((os.clock() - t0) * 0.7) * 0.4
            local base = CFrame.lookAt(focus, focus + look)
            local pos = (base * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.4, -6.5)).Position
            cam.CFrame = CFrame.lookAt(pos, focus)
        end))
    else
        plabel("(avatar belum dimuat)", vpf, UDim2.new(1, 0, 1, 0))
    end
    local name = plabel(plr.DisplayName, c, UDim2.new(1, -8, 0, 22), UDim2.fromOffset(4, 8), 15)
    name.ZIndex = 5
    name.TextStrokeTransparency = 0.5
    local status = plabel("", c, UDim2.new(1, -8, 0, 40), UDim2.new(0, 4, 1, -106), 12)
    local bw = UDim2.new(1 / 3, -6, 0, 40)
    local mute
    mute = pbtn(Vc.Muted and "🔇 Mute" or "🔊 Suara", c, bw, UDim2.new(0, 4, 1, -62), function()
        Vc.Muted = not Vc.Muted
        mute.Text = Vc.Muted and "🔇 Mute" or "🔊 Suara"
        Vc.Apply()
    end)
    local volB
    volB = pbtn("🔉 " .. math.floor(Vc.Volume * 100) .. "%", c, bw, UDim2.new(1 / 3, 1, 1, -62), function()
        local levels = {0.5, 1, 2, 3}
        local idx = 1
        for i, v in ipairs(levels) do
            if v == Vc.Volume then idx = i end
        end
        Vc.Volume = levels[idx % #levels + 1]
        volB.Text = "🔉 " .. math.floor(Vc.Volume * 100) .. "%"
        Vc.Apply()
    end)
    pbtn("🔴 Akhiri", c, bw, UDim2.new(2 / 3, -2, 1, -62), function()
        Vc.End(true)
        showPhone()
    end, RED)
    task.spawn(function()
        while tok == Ph.Token do
            local A = Vc.Active
            if A and A.plr == plr then
                status.Text = Vc.StatusText(A)
                ring.Transparency = A.speaking and 0 or 1
            else
                status.Text = "📴 Panggilan berakhir"
                ring.Transparency = 1
            end
            task.wait(0.25)
        end
    end)
end

showClock = function()
    local tok = page()
    local t = plabel("", Ph.Content, UDim2.new(1, 0, 0, 70), UDim2.fromOffset(0, 40), 40)
    t.Font = Enum.Font.GothamBold
    local d = plabel("", Ph.Content, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 115), 15)
    task.spawn(function()
        while tok == Ph.Token do
            t.Text = os.date("%H:%M:%S")
            d.Text = os.date("%A, %d %B %Y")
            task.wait(0.5)
        end
    end)
end

---------------- GAME 1: SNAKE ----------------
showSnake = function()
    local tok = page()
    local N = 12
    local B = math.max(120, math.floor(math.min(Ph.CW - 16, Ph.CH - 70)))
    local scoreL = plabel("Skor: 0", Ph.Content, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 0), 14)
    local bx = UDim2.new(0.5, -math.floor(B / 2), 0, 22)
    local board = mk("Frame", {Size = UDim2.fromOffset(B, B), Position = bx, BackgroundColor3 = Color3.fromRGB(12, 11, 22), BorderSizePixel = 0}, Ph.Content)
    mk("UIGridLayout", {CellSize = UDim2.new(1 / N, -1, 1 / N, -1), CellPadding = UDim2.fromOffset(1, 1), SortOrder = Enum.SortOrder.LayoutOrder}, board)
    local cells = {}
    for i = 1, N * N do
        cells[i] = mk("Frame", {BackgroundColor3 = C_CELL, BorderSizePixel = 0, LayoutOrder = i}, board)
    end
    local snake, dir, nextDir, food, score, alive
    local function placeFood()
        repeat
            food = {math.random(0, N - 1), math.random(0, N - 1)}
            local clash = false
            for _, s in ipairs(snake) do
                if s[1] == food[1] and s[2] == food[2] then clash = true end
            end
        until not clash
    end
    local function reset()
        snake = {{6, 6}, {5, 6}, {4, 6}}
        dir, nextDir = {1, 0}, {1, 0}
        score, alive = 0, true
        placeFood()
        scoreL.Text = "Skor: 0"
    end
    local function draw()
        for i = 1, N * N do cells[i].BackgroundColor3 = C_CELL end
        cells[food[2] * N + food[1] + 1].BackgroundColor3 = Color3.fromRGB(255, 90, 120)
        for i, s in ipairs(snake) do
            cells[s[2] * N + s[1] + 1].BackgroundColor3 = (i == 1) and Color3.fromRGB(130, 255, 170) or Color3.fromRGB(60, 200, 110)
        end
    end
    local function setDir(dx, dy)
        if dx == -dir[1] and dy == -dir[2] then return end
        nextDir = {dx, dy}
    end
    local function step()
        dir = nextDir
        local h = snake[1]
        local nx, ny = h[1] + dir[1], h[2] + dir[2]
        if nx < 0 or ny < 0 or nx >= N or ny >= N then alive = false return end
        for _, s in ipairs(snake) do
            if s[1] == nx and s[2] == ny then alive = false return end
        end
        table.insert(snake, 1, {nx, ny})
        if nx == food[1] and ny == food[2] then
            score = score + 1
            scoreL.Text = "Skor: " .. score
            placeFood()
        else
            table.remove(snake)
        end
    end
    local pads = {{"◀", -1, 0}, {"▲", 0, -1}, {"▼", 0, 1}, {"▶", 1, 0}}
    for i, p in ipairs(pads) do
        pbtn(p[1], Ph.Content, UDim2.new(0.25, -6, 0, 34), UDim2.new((i - 1) * 0.25, 3, 0, 22 + B + 6), function() setDir(p[2], p[3]) end)
    end
    local overlay = mk("TextButton", {Size = UDim2.fromOffset(B, B), Position = bx, BackgroundTransparency = 1, Text = "", ZIndex = 5}, Ph.Content)
    overlay.MouseButton1Click:Connect(function()
        if not alive then reset() draw() end
    end)
    table.insert(Ph.Conns, UIS.InputBegan:Connect(function(i, gp)
        if gp then return end
        local k = i.KeyCode
        if k == Enum.KeyCode.Up then setDir(0, -1)
        elseif k == Enum.KeyCode.Down then setDir(0, 1)
        elseif k == Enum.KeyCode.Left then setDir(-1, 0)
        elseif k == Enum.KeyCode.Right then setDir(1, 0) end
    end))
    reset()
    draw()
    task.spawn(function()
        while tok == Ph.Token do
            task.wait(math.max(0.07, 0.18 - score * 0.004))
            if tok ~= Ph.Token then break end
            if alive then
                step()
                draw()
                if not alive then
                    scoreL.Text = "💥 Game over: " .. score .. "  (ketuk papan untuk main lagi)"
                end
            end
        end
    end)
end

---------------- GAME 2: TAP CEPAT ----------------
showTap = function()
    local tok = page()
    local info = plabel("Ketuk sebanyak-banyaknya dalam 10 detik!  Rekor: " .. (Ph.BestTap or 0), Ph.Content, UDim2.new(1, -8, 0, 40), UDim2.fromOffset(4, 4), 13)
    local timeL = plabel("", Ph.Content, UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 1, -22), 13)
    local big = pbtn("👆 MULAI", Ph.Content, UDim2.new(1, -24, 1, -74), UDim2.fromOffset(12, 48), nil, C_ACC)
    big.TextSize = 26
    local state, count = "idle", 0
    big.MouseButton1Click:Connect(function()
        if state == "idle" or state == "done" then
            state, count = "run", 0
            big.Text = "0"
            countdown(tok, 10, function(left)
                timeL.Text = string.format("⏱ %.1f detik", left)
            end, function()
                state = "done"
                timeL.Text = "⏱ Selesai!"
                if count > (Ph.BestTap or 0) then Ph.BestTap = count end
                big.Text = "Skor: " .. count .. "\n(ketuk untuk ulang)"
                info.Text = "Ketuk sebanyak-banyaknya dalam 10 detik!  Rekor: " .. (Ph.BestTap or 0)
            end)
        elseif state == "run" then
            count = count + 1
            big.Text = tostring(count)
        end
    end)
end

---------------- GAME 3: TEBAK ANGKA ----------------
G.guess = function()
    page()
    local info = head("Tebak angka 1–20!")
    local target, tries, done, cells
    local function reset()
        target, tries, done = math.random(1, 20), 0, false
        info.Text = "Tebak angka 1–20!"
        for i, b in ipairs(cells) do
            b.Text = tostring(i)
            b.BackgroundColor3 = C_CELL
        end
    end
    cells = gridBoard(4, 5, 24, 36, function(i)
        if done then return end
        tries = tries + 1
        if i == target then
            done = true
            info.Text = "🎉 Benar! " .. tries .. " tebakan"
            cells[i].BackgroundColor3 = GREEN
        elseif i < target then
            info.Text = "⬆ Terlalu kecil"
            for j = 1, i do cells[j].BackgroundColor3 = DIM end
        else
            info.Text = "⬇ Terlalu besar"
            for j = i, 20 do cells[j].BackgroundColor3 = DIM end
        end
    end)
    foot("🔄 Ulang", reset)
    reset()
end

---------------- GAME 4: MEMORY ----------------
G.memory = function()
    local tok = page()
    local info = head("Cari pasangan yang sama!")
    local EMO = {"🍎", "🐶", "🚗", "⭐", "🎵", "🌈", "🔥", "🐱"}
    local deck, shown, matched, first, lock, moves, found, cells
    local function reset()
        deck = {}
        for _, e in ipairs(EMO) do
            deck[#deck + 1] = e
            deck[#deck + 1] = e
        end
        shuffle(deck)
        shown, matched, first, lock, moves, found = {}, {}, nil, false, 0, 0
        info.Text = "Cari pasangan yang sama!"
        for _, b in ipairs(cells) do
            b.Text = "❓"
            b.BackgroundColor3 = C_CELL
        end
    end
    cells = gridBoard(4, 4, 24, 36, function(i)
        if lock or matched[i] or shown[i] then return end
        shown[i] = true
        cells[i].Text = deck[i]
        cells[i].BackgroundColor3 = C_ACC
        if not first then
            first = i
            return
        end
        moves = moves + 1
        local a, b = first, i
        first = nil
        if deck[a] == deck[b] then
            matched[a], matched[b] = true, true
            cells[a].BackgroundColor3, cells[b].BackgroundColor3 = GREEN, GREEN
            found = found + 1
            if found == 8 then info.Text = "🎉 Menang! " .. moves .. " langkah" end
        else
            lock = true
            task.delay(0.7, function()
                if tok ~= Ph.Token then return end
                shown[a], shown[b] = nil, nil
                cells[a].Text, cells[b].Text = "❓", "❓"
                cells[a].BackgroundColor3, cells[b].BackgroundColor3 = C_CELL, C_CELL
                lock = false
            end)
        end
    end)
    foot("🔄 Ulang", reset)
    reset()
end

---------------- GAME 5: TIC TAC TOE ----------------
local LINES = {{1, 2, 3}, {4, 5, 6}, {7, 8, 9}, {1, 4, 7}, {2, 5, 8}, {3, 6, 9}, {1, 5, 9}, {3, 5, 7}}
local function tttWinner(b)
    for _, l in ipairs(LINES) do
        if b[l[1]] ~= "" and b[l[1]] == b[l[2]] and b[l[2]] == b[l[3]] then return b[l[1]] end
    end
    for i = 1, 9 do
        if b[i] == "" then return nil end
    end
    return "draw"
end
G.ttt = function()
    page()
    local info = head("Kamu ❌ lawan bot ⭕")
    local b, over, cells
    local function render()
        for i = 1, 9 do
            cells[i].Text = (b[i] == "X") and "❌" or ((b[i] == "O") and "⭕" or "")
        end
    end
    local function findLine(mark)
        for _, l in ipairs(LINES) do
            local cnt, empty = 0, nil
            for _, i in ipairs(l) do
                if b[i] == mark then cnt = cnt + 1 elseif b[i] == "" then empty = i end
            end
            if cnt == 2 and empty then return empty end
        end
        return nil
    end
    local function botMove()
        local m = findLine("O") or findLine("X")
        if not m then
            if b[5] == "" then
                m = 5
            else
                local opts = {}
                for _, i in ipairs({1, 3, 7, 9, 2, 4, 6, 8}) do
                    if b[i] == "" then opts[#opts + 1] = i end
                end
                m = opts[math.random(1, #opts)]
            end
        end
        b[m] = "O"
    end
    local function reset()
        b = {"", "", "", "", "", "", "", "", ""}
        over = false
        info.Text = "Kamu ❌ lawan bot ⭕"
        render()
    end
    cells = gridBoard(3, 3, 24, 36, function(i)
        if over or b[i] ~= "" then return end
        b[i] = "X"
        local w = tttWinner(b)
        if not w then
            botMove()
            w = tttWinner(b)
        end
        render()
        if w then
            over = true
            info.Text = (w == "X") and "🎉 Kamu menang!" or ((w == "O") and "🤖 Bot menang" or "🤝 Seri")
        end
    end)
    foot("🔄 Ulang", reset)
    reset()
end

---------------- GAME 6: PUKUL TIKUS ----------------
G.whack = function()
    local tok = page()
    local info = head("Pukul tikusnya! 20 detik")
    local score, mole, running, cells = 0, nil, false, nil
    local function clearMole()
        if mole then
            cells[mole].Text = ""
            cells[mole].BackgroundColor3 = C_CELL
            mole = nil
        end
    end
    cells = gridBoard(3, 3, 24, 36, function(i)
        if running and mole == i then
            score = score + 1
            clearMole()
            info.Text = "Skor: " .. score
        end
    end)
    foot("▶ Mulai", function()
        if running then return end
        running, score = true, 0
        info.Text = "Skor: 0"
        task.spawn(function()
            local t0 = os.clock()
            while tok == Ph.Token and os.clock() - t0 < 20 do
                clearMole()
                mole = math.random(1, 9)
                cells[mole].Text = "🐹"
                cells[mole].BackgroundColor3 = C_ACC
                task.wait(math.max(0.35, 0.8 - (os.clock() - t0) * 0.02))
            end
            clearMole()
            if tok == Ph.Token then
                running = false
                info.Text = "⏱ Selesai! Skor: " .. score
            end
        end)
    end)
end

---------------- GAME 7: TES REFLEKS ----------------
G.reaction = function()
    local tok = page()
    local info = head(Ph.BestReact and ("Terbaik: " .. Ph.BestReact .. " ms") or "Tunggu hijau lalu ketuk secepatnya!")
    local state, t0, armId = "idle", 0, 0
    local big = pbtn("MULAI", Ph.Content, UDim2.new(1, -24, 1, -60), UDim2.fromOffset(12, 28), nil, C_ACC)
    big.TextSize = 24
    big.MouseButton1Click:Connect(function()
        if state == "idle" then
            state = "wait"
            armId = armId + 1
            local my = armId
            big.Text = "Tunggu hijau..."
            big.BackgroundColor3 = RED
            task.delay(math.random(15, 40) / 10, function()
                if tok ~= Ph.Token or my ~= armId or state ~= "wait" then return end
                state = "go"
                t0 = os.clock()
                big.Text = "TAP!!"
                big.BackgroundColor3 = GREEN
            end)
        elseif state == "wait" then
            armId = armId + 1
            state = "idle"
            big.Text = "Terlalu cepat!\n(ketuk untuk ulang)"
            big.BackgroundColor3 = C_ACC
        elseif state == "go" then
            local ms = math.floor((os.clock() - t0) * 1000)
            state = "idle"
            if not Ph.BestReact or ms < Ph.BestReact then Ph.BestReact = ms end
            big.Text = ms .. " ms\n(ketuk untuk ulang)"
            big.BackgroundColor3 = C_ACC
            info.Text = "Terbaik: " .. Ph.BestReact .. " ms"
        end
    end)
end

---------------- GAME 8: 2048 ----------------
G.g2048 = function()
    page()
    local info = head("2048  Skor: 0")
    local b, score, cells = {}, 0, nil
    local function tileColor(v)
        if v == 0 then return C_CELL end
        local k = math.log(v, 2)
        return Color3.fromHSV((0.72 + k * 0.06) % 1, 0.6, 0.85)
    end
    local function render()
        for i = 1, 16 do
            cells[i].Text = (b[i] == 0) and "" or tostring(b[i])
            cells[i].BackgroundColor3 = tileColor(b[i])
            cells[i].TextSize = (b[i] >= 1024) and 12 or ((b[i] >= 128) and 15 or 20)
        end
        info.Text = "2048  Skor: " .. score
    end
    local function addTile()
        local e = {}
        for i = 1, 16 do
            if b[i] == 0 then e[#e + 1] = i end
        end
        if #e > 0 then b[e[math.random(1, #e)]] = (math.random() < 0.9) and 2 or 4 end
    end
    local function lineIdx(dir, n)
        local t = {}
        for k = 0, 3 do
            if dir == "L" then t[#t + 1] = n * 4 + k + 1
            elseif dir == "R" then t[#t + 1] = n * 4 + (3 - k) + 1
            elseif dir == "U" then t[#t + 1] = k * 4 + n + 1
            else t[#t + 1] = (3 - k) * 4 + n + 1 end
        end
        return t
    end
    local function canMove()
        for i = 1, 16 do
            if b[i] == 0 then return true end
        end
        for r = 0, 3 do
            for c = 0, 3 do
                local v = b[r * 4 + c + 1]
                if c < 3 and b[r * 4 + c + 2] == v then return true end
                if r < 3 and b[(r + 1) * 4 + c + 1] == v then return true end
            end
        end
        return false
    end
    local function move(dir)
        local changed = false
        for n = 0, 3 do
            local idx = lineIdx(dir, n)
            local vals = {}
            for _, i in ipairs(idx) do
                if b[i] ~= 0 then vals[#vals + 1] = b[i] end
            end
            local out, k = {}, 1
            while k <= #vals do
                if vals[k + 1] and vals[k] == vals[k + 1] then
                    out[#out + 1] = vals[k] * 2
                    score = score + vals[k] * 2
                    k = k + 2
                else
                    out[#out + 1] = vals[k]
                    k = k + 1
                end
            end
            for j, i in ipairs(idx) do
                local nv = out[j] or 0
                if b[i] ~= nv then changed = true end
                b[i] = nv
            end
        end
        if changed then addTile() end
        render()
        if not canMove() then info.Text = "💥 Habis! Skor: " .. score end
    end
    local function reset()
        for i = 1, 16 do b[i] = 0 end
        score = 0
        addTile()
        addTile()
        render()
    end
    cells = gridBoard(4, 4, 24, 42, nil)
    local pads = {{"◀", "L"}, {"▲", "U"}, {"▼", "D"}, {"▶", "R"}, {"🔄", "X"}}
    for i, p in ipairs(pads) do
        pbtn(p[1], Ph.Content, UDim2.new(0.2, -4, 0, 34), UDim2.new((i - 1) * 0.2, 2, 1, -38), function()
            if p[2] == "X" then reset() else move(p[2]) end
        end)
    end
    table.insert(Ph.Conns, UIS.InputBegan:Connect(function(i, gp)
        if gp then return end
        local k = i.KeyCode
        if k == Enum.KeyCode.Left then move("L")
        elseif k == Enum.KeyCode.Right then move("R")
        elseif k == Enum.KeyCode.Up then move("U")
        elseif k == Enum.KeyCode.Down then move("D") end
    end))
    reset()
end

---------------- GAME 9: FLAPPY ----------------
G.flappy = function()
    page()
    local info = head("Flappy: ketuk untuk mulai")
    local W, H = Ph.CW - 16, Ph.CH - 28
    local field = mk("Frame", {Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(8, 22),
        BackgroundColor3 = Color3.fromRGB(30, 50, 90), ClipsDescendants = true, BorderSizePixel = 0}, Ph.Content)
    local bird = mk("Frame", {Size = UDim2.fromOffset(18, 18), BackgroundColor3 = YEL, BorderSizePixel = 0}, field)
    round(bird, 9)
    local BX = math.floor(W * 0.25)
    local GAP, PW = 78, 36
    local y, vy, score, state, pipes, spawnT = H / 2, 0, 0, "ready", {}, 0
    local function clearPipes()
        for _, p in ipairs(pipes) do
            p.t:Destroy()
            p.b:Destroy()
        end
        pipes = {}
    end
    local function reset()
        clearPipes()
        y, vy, score, spawnT, state = H / 2, 0, 0, 0, "ready"
        info.Text = "Flappy: ketuk untuk mulai"
        bird.Position = UDim2.fromOffset(BX, y)
    end
    local function spawnPipe()
        local gy = math.random(30, math.max(31, H - GAP - 30))
        local t = mk("Frame", {BackgroundColor3 = GREEN, BorderSizePixel = 0, Size = UDim2.fromOffset(PW, gy), Position = UDim2.fromOffset(W, 0)}, field)
        local bt = mk("Frame", {BackgroundColor3 = GREEN, BorderSizePixel = 0, Size = UDim2.fromOffset(PW, H - gy - GAP), Position = UDim2.fromOffset(W, gy + GAP)}, field)
        pipes[#pipes + 1] = {x = W, gy = gy, t = t, b = bt, passed = false}
    end
    local tapBtn = mk("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 5}, field)
    tapBtn.MouseButton1Click:Connect(function()
        if state == "ready" then
            state = "run"
            vy = -230
        elseif state == "run" then
            vy = -230
        else
            reset()
        end
    end)
    table.insert(Ph.Conns, RunService.Heartbeat:Connect(function(dt)
        if state ~= "run" then return end
        dt = math.min(dt, 0.05)
        vy = vy + 650 * dt
        y = y + vy * dt
        spawnT = spawnT + dt
        if spawnT > 1.5 then
            spawnT = 0
            spawnPipe()
        end
        local dead = (y < 0 or y > H - 18)
        local i = 1
        while i <= #pipes do
            local p = pipes[i]
            p.x = p.x - 90 * dt
            p.t.Position = UDim2.fromOffset(p.x, 0)
            p.b.Position = UDim2.fromOffset(p.x, p.gy + GAP)
            if not p.passed and p.x + PW < BX then
                p.passed = true
                score = score + 1
                info.Text = "Flappy  Skor: " .. score
            end
            if BX + 18 > p.x and BX < p.x + PW and (y < p.gy or y + 18 > p.gy + GAP) then dead = true end
            if p.x < -PW then
                p.t:Destroy()
                p.b:Destroy()
                table.remove(pipes, i)
            else
                i = i + 1
            end
        end
        bird.Position = UDim2.fromOffset(BX, y)
        if dead then
            state = "dead"
            info.Text = "💥 Skor: " .. score .. " (ketuk untuk ulang)"
        end
    end))
    reset()
end

---------------- GAME 10: BATU GUNTING KERTAS ----------------
G.suit = function()
    page()
    head("Batu ✊   Gunting ✌   Kertas ✋")
    local res = plabel("Pilih!", Ph.Content, UDim2.new(1, -16, 0, 70), UDim2.fromOffset(8, 28), 22)
    local sc = plabel("Menang 0 | Kalah 0 | Seri 0", Ph.Content, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 182), 13)
    local w, l, d = 0, 0, 0
    local ch = {"✊", "✌", "✋"}
    for i, e in ipairs(ch) do
        local b = pbtn(e, Ph.Content, UDim2.new(1 / 3, -8, 0, 60), UDim2.new((i - 1) / 3, 5, 0, 108), function()
            local bot = math.random(1, 3)
            local r
            if bot == i then
                d = d + 1
                r = "🤝 Seri"
            elseif bot == (i % 3) + 1 then
                w = w + 1
                r = "🎉 Menang"
            else
                l = l + 1
                r = "😢 Kalah"
            end
            res.Text = e .. "  vs  " .. ch[bot] .. "\n" .. r
            sc.Text = "Menang " .. w .. " | Kalah " .. l .. " | Seri " .. d
        end)
        b.TextSize = 30
    end
end

---------------- GAME 11: HITUNG CEPAT ----------------
G.math = function()
    local tok = page()
    local info = head("Hitung cepat! 30 detik")
    local q = plabel("", Ph.Content, UDim2.new(1, -16, 0, 36), UDim2.fromOffset(8, 24), 24)
    local score, running, ans, cells = 0, false, 0, nil
    local function newQ()
        local a, b = math.random(2, 12), math.random(2, 12)
        local op = math.random(1, 3)
        local text
        if op == 1 then
            ans = a + b
            text = a .. " + " .. b
        elseif op == 2 then
            ans = a * b
            text = a .. " × " .. b
        else
            if a < b then a, b = b, a end
            ans = a - b
            text = a .. " − " .. b
        end
        q.Text = text .. " = ?"
        local opts = {ans}
        while #opts < 4 do
            local v = ans + math.random(-8, 8)
            if v ~= ans and v >= 0 and not table.find(opts, v) then opts[#opts + 1] = v end
        end
        shuffle(opts)
        for i, c in ipairs(cells) do c.Text = tostring(opts[i]) end
    end
    cells = gridBoard(2, 2, 66, 36, function(i)
        if not running then return end
        if tonumber(cells[i].Text) == ans then score = score + 1 else score = math.max(0, score - 1) end
        newQ()
    end, 20)
    foot("▶ Mulai", function()
        if running then return end
        running, score = true, 0
        newQ()
        countdown(tok, 30, function(left)
            info.Text = string.format("⏱ %ds   Skor: %d", math.ceil(left), score)
        end, function()
            running = false
            info.Text = "⏱ Selesai! Skor: " .. score
            q.Text = "Skor akhir: " .. score
        end)
    end)
end

---------------- GAME 12: SIMON ----------------
G.simon = function()
    local tok = page()
    local info = head("Simon: ingat urutannya!")
    local COL = {Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 180, 90), Color3.fromRGB(60, 110, 220), Color3.fromRGB(230, 200, 60)}
    local seq, pos, accept, cells = {}, 1, false, nil
    local function flash(i, dur)
        cells[i].BackgroundColor3 = WHITE3
        task.wait(dur)
        if tok == Ph.Token then cells[i].BackgroundColor3 = COL[i] end
    end
    local function playSeq()
        accept = false
        info.Text = "Perhatikan…"
        task.wait(0.5)
        for _, i in ipairs(seq) do
            if tok ~= Ph.Token then return end
            flash(i, 0.35)
            task.wait(0.15)
        end
        pos, accept = 1, true
        info.Text = "Giliranmu!  Level " .. #seq
    end
    cells = gridBoard(2, 2, 24, 36, function(i)
        if not accept then return end
        task.spawn(function() flash(i, 0.15) end)
        if seq[pos] ~= i then
            accept = false
            info.Text = "💥 Salah! Level " .. (#seq - 1) .. "  (tekan Mulai)"
            return
        end
        pos = pos + 1
        if pos > #seq then
            accept = false
            task.spawn(function()
                task.wait(0.7)
                if tok ~= Ph.Token then return end
                seq[#seq + 1] = math.random(1, 4)
                playSeq()
            end)
        end
    end)
    for i, c in ipairs(cells) do c.BackgroundColor3 = COL[i] end
    foot("▶ Mulai", function()
        seq = {math.random(1, 4)}
        task.spawn(playSeq)
    end)
end

---------------- GAME 13: LIGHTS OUT ----------------
G.lights = function()
    page()
    local info = head("Lights Out: matikan semua lampu")
    local on, moves, cells = {}, 0, nil
    local function render()
        local cnt = 0
        for i = 1, 25 do
            cells[i].BackgroundColor3 = on[i] and YEL or C_CELL
            if on[i] then cnt = cnt + 1 end
        end
        return cnt
    end
    local function press(i)
        local r, c = (i - 1) // 5, (i - 1) % 5
        local function t(rr, cc)
            if rr >= 0 and rr < 5 and cc >= 0 and cc < 5 then
                local k = rr * 5 + cc + 1
                on[k] = not on[k]
            end
        end
        t(r, c)
        t(r - 1, c)
        t(r + 1, c)
        t(r, c - 1)
        t(r, c + 1)
    end
    local function reset()
        for i = 1, 25 do on[i] = false end
        for _ = 1, 12 do press(math.random(1, 25)) end
        moves = 0
        if render() == 0 then
            press(13)
            render()
        end
        info.Text = "Lights Out: matikan semua lampu"
    end
    cells = gridBoard(5, 5, 24, 36, function(i)
        press(i)
        moves = moves + 1
        local n = render()
        info.Text = (n == 0) and ("🎉 Selesai! " .. moves .. " langkah") or ("Langkah: " .. moves)
    end)
    foot("🔄 Acak ulang", reset)
    reset()
end

---------------- GAME 14: GESER ANGKA ----------------
G.slide = function()
    page()
    local info = head("Susun angka 1–8 berurutan")
    local b, moves, cells = {}, 0, nil
    local function render()
        for i = 1, 9 do
            cells[i].Text = (b[i] == 0) and "" or tostring(b[i])
            cells[i].BackgroundColor3 = (b[i] == 0) and DIM or C_ACC
        end
    end
    local function solved()
        for i = 1, 8 do
            if b[i] ~= i then return false end
        end
        return true
    end
    local function neighbors(e)
        local r, c = (e - 1) // 3, (e - 1) % 3
        local t = {}
        if r > 0 then t[#t + 1] = e - 3 end
        if r < 2 then t[#t + 1] = e + 3 end
        if c > 0 then t[#t + 1] = e - 1 end
        if c < 2 then t[#t + 1] = e + 1 end
        return t
    end
    local function reset()
        repeat
            b = {1, 2, 3, 4, 5, 6, 7, 8, 0}
            local e = 9
            for _ = 1, 80 do
                local nb = neighbors(e)
                local n = nb[math.random(1, #nb)]
                b[e], b[n] = b[n], 0
                e = n
            end
        until not solved()
        moves = 0
        render()
        info.Text = "Susun angka 1–8 berurutan"
    end
    cells = gridBoard(3, 3, 24, 36, function(i)
        local e
        for k = 1, 9 do
            if b[k] == 0 then e = k end
        end
        for _, n in ipairs(neighbors(e)) do
            if n == i then
                b[e], b[i] = b[i], 0
                moves = moves + 1
                render()
                info.Text = solved() and ("🎉 Selesai! " .. moves .. " langkah") or ("Langkah: " .. moves)
                return
            end
        end
    end)
    foot("🔄 Acak ulang", reset)
    reset()
end

---------------- GAME 15: COCOK WARNA ----------------
G.stroop = function()
    local tok = page()
    local info = head("Warna tulisan = artinya? 20 detik")
    local NAMES = {{"MERAH", Color3.fromRGB(230, 70, 70)}, {"HIJAU", Color3.fromRGB(70, 200, 100)},
        {"BIRU", Color3.fromRGB(80, 130, 240)}, {"KUNING", Color3.fromRGB(240, 210, 70)}}
    local word = plabel("", Ph.Content, UDim2.new(1, -16, 0, 70), UDim2.fromOffset(8, 40), 34)
    word.Font = Enum.Font.GothamBold
    local score, running, match = 0, false, true
    local function nextW()
        local a = math.random(1, 4)
        local c = a
        match = math.random() < 0.5
        if not match then
            repeat c = math.random(1, 4) until c ~= a
        end
        word.Text = NAMES[a][1]
        word.TextColor3 = NAMES[c][2]
    end
    local function answer(v)
        if not running then return end
        if v == match then score = score + 1 else score = math.max(0, score - 1) end
        nextW()
    end
    pbtn("✅ Cocok", Ph.Content, UDim2.new(0.5, -8, 0, 50), UDim2.fromOffset(6, 124), function() answer(true) end, GREEN)
    pbtn("❌ Beda", Ph.Content, UDim2.new(0.5, -8, 0, 50), UDim2.new(0.5, 2, 0, 124), function() answer(false) end, RED)
    foot("▶ Mulai", function()
        if running then return end
        running, score = true, 0
        nextW()
        countdown(tok, 20, function(left)
            info.Text = string.format("⏱ %ds   Skor: %d", math.ceil(left), score)
        end, function()
            running = false
            info.Text = "⏱ Selesai! Skor: " .. score
            word.Text = "Skor: " .. score
            word.TextColor3 = WHITE3
        end)
    end)
end

---------------- GAME 16: MINESWEEPER ----------------
G.mines = function()
    page()
    local R, CC, M = 7, 7, 8
    local N = R * CC
    local info = head("")
    local mine, rev, flag, adj = {}, {}, {}, {}
    local started, over, flagMode, nrev = false, false, false, 0
    local cells
    local NUMC = {Color3.fromRGB(90, 160, 255), Color3.fromRGB(90, 210, 120), Color3.fromRGB(255, 110, 110),
        Color3.fromRGB(180, 120, 255), Color3.fromRGB(255, 170, 80), Color3.fromRGB(80, 220, 220), WHITE3, WHITE3}
    local function nbs(i)
        local r, c = (i - 1) // CC, (i - 1) % CC
        local t = {}
        for dr = -1, 1 do
            for dc = -1, 1 do
                if not (dr == 0 and dc == 0) then
                    local rr, cc = r + dr, c + dc
                    if rr >= 0 and rr < R and cc >= 0 and cc < CC then t[#t + 1] = rr * CC + cc + 1 end
                end
            end
        end
        return t
    end
    local function draw()
        local fl = 0
        for i = 1, N do
            local b = cells[i]
            b.TextColor3 = WHITE3
            if rev[i] then
                b.BackgroundColor3 = Color3.fromRGB(52, 48, 78)
                if mine[i] then
                    b.Text = "💣"
                    b.BackgroundColor3 = RED
                elseif adj[i] > 0 then
                    b.Text = tostring(adj[i])
                    b.TextColor3 = NUMC[adj[i]]
                else
                    b.Text = ""
                end
            else
                b.BackgroundColor3 = C_CELL
                if flag[i] then
                    b.Text = "🚩"
                    fl = fl + 1
                else
                    b.Text = ""
                end
            end
        end
        if not over then info.Text = "Minesweeper  💣 " .. (M - fl) end
    end
    local function place(safe)
        local ban = {[safe] = true}
        for _, k in ipairs(nbs(safe)) do ban[k] = true end
        local pool = {}
        for i = 1, N do
            if not ban[i] then pool[#pool + 1] = i end
        end
        shuffle(pool)
        for k = 1, M do mine[pool[k]] = true end
        for i = 1, N do
            local n = 0
            for _, k in ipairs(nbs(i)) do
                if mine[k] then n = n + 1 end
            end
            adj[i] = n
        end
    end
    local function reveal(i)
        local stack = {i}
        while #stack > 0 do
            local k = table.remove(stack)
            if not rev[k] and not flag[k] then
                rev[k] = true
                nrev = nrev + 1
                if adj[k] == 0 and not mine[k] then
                    for _, q in ipairs(nbs(k)) do
                        if not rev[q] then stack[#stack + 1] = q end
                    end
                end
            end
        end
    end
    local function reset()
        mine, rev, flag, adj = {}, {}, {}, {}
        started, over, nrev = false, false, 0
        for i = 1, N do adj[i] = 0 end
        draw()
    end
    cells = gridBoard(R, CC, 24, 40, function(i)
        if over then return end
        if flagMode then
            if not rev[i] then
                if flag[i] then flag[i] = nil else flag[i] = true end
            end
        elseif not flag[i] and not rev[i] then
            if not started then
                started = true
                place(i)
            end
            if mine[i] then
                over = true
                for k = 1, N do
                    if mine[k] then rev[k] = true end
                end
                info.Text = "💥 Kena bom!"
            else
                reveal(i)
                if nrev == N - M then
                    over = true
                    info.Text = "🎉 Menang!"
                end
            end
        end
        draw()
    end, 14)
    local modeBtn
    modeBtn = pbtn("⛏ Mode: Gali", Ph.Content, UDim2.new(0.5, -12, 0, 30), UDim2.new(0, 8, 1, -34), function()
        flagMode = not flagMode
        modeBtn.Text = flagMode and "🚩 Mode: Bendera" or "⛏ Mode: Gali"
    end)
    pbtn("🔄 Baru", Ph.Content, UDim2.new(0.5, -12, 0, 30), UDim2.new(0.5, 4, 1, -34), reset)
    reset()
end

---------------- GAME 17: CONNECT 4 ----------------
G.c4 = function()
    page()
    local info = head("")
    local R, CC = 6, 7
    local b, over = {}, false
    local cells
    local function clear()
        for r = 1, R do
            b[r] = {}
            for c = 1, CC do b[r][c] = 0 end
        end
    end
    local function drop(c, p)
        for r = R, 1, -1 do
            if b[r][c] == 0 then
                b[r][c] = p
                return r
            end
        end
        return nil
    end
    local function win(p)
        local dirs = {{0, 1}, {1, 0}, {1, 1}, {1, -1}}
        for r = 1, R do
            for c = 1, CC do
                if b[r][c] == p then
                    for _, d in ipairs(dirs) do
                        local k = 1
                        while k < 4 do
                            local rr, cc = r + d[1] * k, c + d[2] * k
                            if rr < 1 or rr > R or cc < 1 or cc > CC or b[rr][cc] ~= p then break end
                            k = k + 1
                        end
                        if k == 4 then return true end
                    end
                end
            end
        end
        return false
    end
    local function full()
        for c = 1, CC do
            if b[1][c] == 0 then return false end
        end
        return true
    end
    local function render()
        for r = 1, R do
            for c = 1, CC do
                local v = b[r][c]
                cells[(r - 1) * CC + c].BackgroundColor3 = (v == 1) and YEL or (v == 2) and RED or C_CELL
            end
        end
    end
    local function canWin(p)
        for c = 1, CC do
            local r = drop(c, p)
            if r then
                local w = win(p)
                b[r][c] = 0
                if w then return c end
            end
        end
        return nil
    end
    local function bot()
        local c = canWin(2) or canWin(1)
        if not c then
            local safe = {}
            for _, k in ipairs({4, 3, 5, 2, 6, 1, 7}) do
                local r = drop(k, 2)
                if r then
                    local bad = canWin(1)
                    b[r][k] = 0
                    if not bad then safe[#safe + 1] = k end
                end
            end
            if #safe > 0 then
                c = safe[math.random(1, math.min(2, #safe))]
            else
                for _, k in ipairs({4, 3, 5, 2, 6, 1, 7}) do
                    if b[1][k] == 0 then
                        c = k
                        break
                    end
                end
            end
        end
        if c then drop(c, 2) end
    end
    local function reset()
        clear()
        over = false
        info.Text = "Connect 4: kamu 🟡 vs bot 🔴"
        render()
    end
    cells = gridBoard(R, CC, 24, 40, function(_, _, c)
        if over then return end
        if not drop(c + 1, 1) then return end
        render()
        if win(1) then
            over = true
            info.Text = "🎉 Kamu menang!"
            return
        end
        if full() then
            over = true
            info.Text = "🤝 Seri"
            return
        end
        bot()
        render()
        if win(2) then
            over = true
            info.Text = "🤖 Bot menang"
        elseif full() then
            over = true
            info.Text = "🤝 Seri"
        end
    end)
    foot("🔄 Main lagi", reset)
    reset()
end

---------------- GAME 18: TEBAK KATA (HANGMAN) ----------------
G.hang = function()
    page()
    local info = head("")
    local WORDS = {"ROBLOX", "KUCING", "SEKOLAH", "PELANGI", "KOMPUTER", "SEMANGKA", "JEMBATAN", "PETUALANG",
        "GUNUNG", "LAUTAN", "BINTANG", "SAHABAT", "TELEPON", "MAKANAN", "PERMAINAN", "KENDARAAN"}
    local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    local word, got, lives, over = "", {}, 6, false
    local wl = plabel("", Ph.Content, UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 28), 24)
    wl.Font = Enum.Font.GothamBold
    local cells
    local function show()
        local t = {}
        for i = 1, #word do
            local ch = word:sub(i, i)
            t[#t + 1] = got[ch] and ch or "_"
        end
        wl.Text = table.concat(t, " ")
        info.Text = "Tebak kata  ❤ " .. lives
    end
    local function reset()
        word = WORDS[math.random(#WORDS)]
        got, lives, over = {}, 6, false
        for i = 1, 26 do
            cells[i].BackgroundColor3 = C_CELL
        end
        show()
    end
    cells = gridBoard(4, 7, 72, 40, function(i)
        if over or i > 26 then return end
        local ch = ABC:sub(i, i)
        if got[ch] then return end
        got[ch] = true
        if word:find(ch, 1, true) then
            cells[i].BackgroundColor3 = GREEN
            local all = true
            for k = 1, #word do
                if not got[word:sub(k, k)] then
                    all = false
                    break
                end
            end
            show()
            if all then
                over = true
                info.Text = "🎉 Benar!"
            end
        else
            cells[i].BackgroundColor3 = RED
            lives = lives - 1
            show()
            if lives <= 0 then
                over = true
                wl.Text = (word:gsub(".", "%0 "))
                info.Text = "💀 Kamu kalah"
            end
        end
    end, 13)
    for i = 1, 28 do
        if i <= 26 then
            cells[i].Text = ABC:sub(i, i)
        else
            cells[i].Visible = false
        end
    end
    foot("🔄 Kata baru", reset)
    reset()
end

---------------- GAME 19: MENARA HANOI ----------------
G.hanoi = function()
    page()
    local info = head("")
    local N = 4
    local pegs, sel, moves = {}, nil, 0
    local W, H = Ph.CW - 16, Ph.CH - 24 - 42
    local pw = math.floor(W / 3)
    local boxes = {}
    local function draw()
        for p = 1, 3 do
            local bx = boxes[p]
            for _, ch in ipairs(bx:GetChildren()) do
                if ch.Name == "D" then ch:Destroy() end
            end
            for k, d in ipairs(pegs[p]) do
                local w = 20 + math.floor((d / N) * (pw - 30))
                mk("Frame", {Name = "D", Size = UDim2.fromOffset(w, 20),
                    Position = UDim2.fromOffset(math.floor((pw - 4 - w) / 2), H - k * 22 - 4),
                    BackgroundColor3 = Color3.fromHSV(d / (N + 1), 0.6, 0.95), BorderSizePixel = 0, ZIndex = 3}, bx)
            end
            bx.BackgroundColor3 = (sel == p) and Color3.fromRGB(70, 60, 120) or C_CELL
        end
        if #pegs[3] == N then
            info.Text = "🎉 Selesai! " .. moves .. " langkah (min 15)"
        else
            info.Text = "Pindahkan semua ke tiang kanan  langkah: " .. moves
        end
    end
    local function reset()
        pegs = {{}, {}, {}}
        for d = N, 1, -1 do pegs[1][#pegs[1] + 1] = d end
        sel, moves = nil, 0
        draw()
    end
    local function click(p)
        if #pegs[3] == N then return end
        if not sel then
            if #pegs[p] > 0 then sel = p end
        else
            if p ~= sel then
                local top = pegs[sel][#pegs[sel]]
                local dst = pegs[p][#pegs[p]]
                if top and (not dst or dst > top) then
                    table.remove(pegs[sel])
                    pegs[p][#pegs[p] + 1] = top
                    moves = moves + 1
                end
            end
            sel = nil
        end
        draw()
    end
    for p = 1, 3 do
        local bx = pbtn("", Ph.Content, UDim2.fromOffset(pw - 4, H), UDim2.fromOffset(8 + (p - 1) * pw, 24), function() click(p) end)
        mk("Frame", {Name = "Rod", Size = UDim2.fromOffset(6, H - 10), Position = UDim2.fromOffset(math.floor((pw - 4 - 6) / 2), 8),
            BackgroundColor3 = Color3.fromRGB(110, 100, 150), BorderSizePixel = 0, ZIndex = 2}, bx)
        boxes[p] = bx
    end
    foot("🔄 Ulang", reset)
    reset()
end

---------------- GAME 20: ACAK HURUF ----------------
G.anagram = function()
    local tok = page()
    local info = head("Susun huruf jadi kata (60 detik)")
    local WORDS = {"KUCING", "SEKOLAH", "PELANGI", "KOMPUTER", "SEMANGKA", "JEMBATAN", "GUNUNG", "MOTOR", "BERMAIN",
        "SAHABAT", "PETUALANG", "HUJAN", "LAUTAN", "BINTANG", "TELEPON", "MAKANAN", "ROBLOX", "MATAHARI"}
    local score, running, word, letters, used, ans, btns = 0, false, "", {}, {}, {}, {}
    local ansL = plabel("", Ph.Content, UDim2.new(1, -16, 0, 40), UDim2.fromOffset(8, 28), 26)
    ansL.Font = Enum.Font.GothamBold
    local area = mk("Frame", {Size = UDim2.new(1, -16, 0, 150), Position = UDim2.fromOffset(8, 76), BackgroundTransparency = 1}, Ph.Content)
    mk("UIGridLayout", {CellSize = UDim2.fromOffset(36, 36), CellPadding = UDim2.fromOffset(4, 4),
        HorizontalAlignment = Enum.HorizontalAlignment.Center}, area)
    local function refreshAns()
        local t = {}
        for _, idx in ipairs(ans) do t[#t + 1] = letters[idx] end
        ansL.Text = (#t > 0) and table.concat(t, " ") or "?"
    end
    local function clearAns()
        ans, used = {}, {}
        for _, b in ipairs(btns) do b.BackgroundColor3 = C_CELL end
        refreshAns()
    end
    local nextWord
    nextWord = function()
        for _, b in ipairs(btns) do b:Destroy() end
        btns, ans, used = {}, {}, {}
        local w = WORDS[math.random(#WORDS)]
        local arr
        repeat
            arr = {}
            for ch in w:gmatch(".") do arr[#arr + 1] = ch end
            shuffle(arr)
        until table.concat(arr) ~= w
        word, letters = w, arr
        for i, ch in ipairs(arr) do
            btns[i] = pbtn(ch, area, UDim2.fromOffset(36, 36), nil, function()
                if not running or used[i] then return end
                used[i] = true
                ans[#ans + 1] = i
                btns[i].BackgroundColor3 = DIM
                refreshAns()
                if #ans == #word then
                    local t = {}
                    for _, idx in ipairs(ans) do t[#t + 1] = letters[idx] end
                    if table.concat(t) == word then
                        score = score + 1
                        nextWord()
                    else
                        clearAns()
                    end
                end
            end)
            btns[i].TextSize = 18
        end
        refreshAns()
    end
    pbtn("⌫ Hapus", Ph.Content, UDim2.new(0.5, -12, 0, 30), UDim2.new(0, 8, 1, -34), function()
        if running and #ans > 0 then
            local idx = table.remove(ans)
            used[idx] = nil
            btns[idx].BackgroundColor3 = C_CELL
            refreshAns()
        end
    end)
    local skip
    local function start()
        score, running = 0, true
        skip.Text = "⏭ Lewati"
        nextWord()
        countdown(tok, 60, function(left)
            info.Text = string.format("⏱ %ds   Skor: %d", math.ceil(left), score)
        end, function()
            running = false
            info.Text = "⏱ Selesai! Skor: " .. score
            skip.Text = "🔄 Main lagi"
        end)
    end
    skip = pbtn("▶ Mulai", Ph.Content, UDim2.new(0.5, -12, 0, 30), UDim2.new(0.5, 4, 1, -34), function()
        if not running then start() else nextWord() end
    end)
end

---------------- GAME 21: LOMPAT RINTANGAN ----------------
G.runner = function()
    page()
    local info = head("Lompat Rintangan: ketuk / Spasi")
    local W, H = Ph.CW - 16, math.min(Ph.CH - 28, 220)
    local field = mk("Frame", {Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(8, 24),
        BackgroundColor3 = Color3.fromRGB(30, 40, 70), ClipsDescendants = true, BorderSizePixel = 0}, Ph.Content)
    local GY = H - 26
    mk("Frame", {Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, GY),
        BackgroundColor3 = Color3.fromRGB(60, 50, 40), BorderSizePixel = 0}, field)
    local P = mk("Frame", {Size = UDim2.fromOffset(22, 22), BackgroundColor3 = YEL, BorderSizePixel = 0}, field)
    round(P, 4)
    local PX = 40
    local y, vy, onG = GY - 22, 0, true
    local state, score, obs, spawnT, speed = "ready", 0, {}, 0, 160
    local function reset()
        for _, o in ipairs(obs) do o.f:Destroy() end
        obs = {}
        y, vy, onG = GY - 22, 0, true
        state, score, spawnT, speed = "ready", 0, 0.5, 160
        P.Position = UDim2.fromOffset(PX, y)
        info.Text = "Lompat Rintangan: ketuk untuk mulai  Rekor: " .. math.floor(Ph.BestRun or 0)
    end
    local function jump()
        if state == "ready" then
            state = "run"
        elseif state == "dead" then
            reset()
        elseif onG then
            vy = -360
            onG = false
        end
    end
    local tapBtn = mk("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 5}, field)
    tapBtn.MouseButton1Click:Connect(jump)
    table.insert(Ph.Conns, UIS.InputBegan:Connect(function(i, gp)
        if gp then return end
        if i.KeyCode == Enum.KeyCode.Space or i.KeyCode == Enum.KeyCode.Up then jump() end
    end))
    table.insert(Ph.Conns, RunService.Heartbeat:Connect(function(dt)
        if state ~= "run" then return end
        dt = math.min(dt, 0.05)
        vy = vy + 1000 * dt
        y = y + vy * dt
        if y >= GY - 22 then
            y, vy, onG = GY - 22, 0, true
        end
        P.Position = UDim2.fromOffset(PX, y)
        score = score + dt * 10
        speed = math.min(260, 160 + score * 0.8)
        spawnT = spawnT - dt
        if spawnT <= 0 then
            local w, h = math.random(14, 26), math.random(18, 36)
            local f = mk("Frame", {Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(W, GY - h),
                BackgroundColor3 = GREEN, BorderSizePixel = 0}, field)
            obs[#obs + 1] = {f = f, x = W, w = w, h = h}
            spawnT = (200 + math.random() * 200) / speed
        end
        local dead = false
        local i = 1
        while i <= #obs do
            local o = obs[i]
            o.x = o.x - speed * dt
            o.f.Position = UDim2.fromOffset(o.x, GY - o.h)
            if PX + 22 > o.x + 3 and PX < o.x + o.w - 3 and y + 22 > GY - o.h + 2 then dead = true end
            if o.x < -o.w then
                o.f:Destroy()
                table.remove(obs, i)
            else
                i = i + 1
            end
        end
        info.Text = "Skor: " .. math.floor(score)
        if dead then
            state = "dead"
            if score > (Ph.BestRun or 0) then Ph.BestRun = score end
            info.Text = "💥 Skor: " .. math.floor(score) .. " (ketuk untuk ulang)"
        end
    end))
    reset()
end

---------------- GAME 22: TANGKAP BUAH ----------------
G.catch = function()
    page()
    local info = head("")
    local W = Ph.CW - 16
    local H = Ph.CH - 24 - 44
    local field = mk("Frame", {Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(8, 22),
        BackgroundColor3 = Color3.fromRGB(28, 36, 64), ClipsDescendants = true, BorderSizePixel = 0}, Ph.Content)
    local BW = 54
    local basket = mk("TextLabel", {Text = "🧺", Size = UDim2.fromOffset(BW, 30), BackgroundTransparency = 1, TextSize = 28,
        Font = Enum.Font.GothamBold, TextColor3 = WHITE3}, field)
    local bx, move = (W - BW) / 2, 0
    local items, score, lives, state, spawnT = {}, 0, 3, "ready", 0
    local FRUIT = {"🍎", "🍌", "🍇", "🍊", "🍓"}
    local function upd()
        info.Text = "Tangkap Buah  Skor: " .. score .. "  ❤ " .. lives
    end
    local function reset()
        for _, it in ipairs(items) do it.f:Destroy() end
        items = {}
        score, lives, state, spawnT = 0, 3, "ready", 0
        bx = (W - BW) / 2
        basket.Position = UDim2.fromOffset(bx, H - 34)
        info.Text = "Tangkap Buah: ketuk layar untuk mulai"
    end
    local overlay = mk("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 5}, field)
    overlay.MouseButton1Click:Connect(function()
        if state == "ready" then
            state = "run"
            upd()
        elseif state == "dead" then
            reset()
        end
    end)
    local function hold(btn, dirv)
        btn.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then move = dirv end
        end)
        btn.InputEnded:Connect(function(i)
            if (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) and move == dirv then move = 0 end
        end)
    end
    local lb = pbtn("◀", Ph.Content, UDim2.new(0.5, -12, 0, 34), UDim2.new(0, 8, 1, -38))
    local rb = pbtn("▶", Ph.Content, UDim2.new(0.5, -12, 0, 34), UDim2.new(0.5, 4, 1, -38))
    hold(lb, -1)
    hold(rb, 1)
    table.insert(Ph.Conns, UIS.InputBegan:Connect(function(i)
        if i.KeyCode == Enum.KeyCode.Left then move = -1 elseif i.KeyCode == Enum.KeyCode.Right then move = 1 end
    end))
    table.insert(Ph.Conns, UIS.InputEnded:Connect(function(i)
        if i.KeyCode == Enum.KeyCode.Left and move == -1 then move = 0 end
        if i.KeyCode == Enum.KeyCode.Right and move == 1 then move = 0 end
    end))
    table.insert(Ph.Conns, RunService.Heartbeat:Connect(function(dt)
        if state ~= "run" then return end
        dt = math.min(dt, 0.05)
        bx = math.clamp(bx + move * 240 * dt, 0, W - BW)
        basket.Position = UDim2.fromOffset(bx, H - 34)
        spawnT = spawnT - dt
        if spawnT <= 0 then
            local bomb = math.random() < 0.2
            local f = mk("TextLabel", {Text = bomb and "💣" or FRUIT[math.random(#FRUIT)], Size = UDim2.fromOffset(28, 28),
                BackgroundTransparency = 1, TextSize = 22, Font = Enum.Font.GothamBold, TextColor3 = WHITE3}, field)
            items[#items + 1] = {f = f, x = math.random(0, W - 28), y = -28, bomb = bomb}
            spawnT = math.max(0.35, 0.9 - score * 0.01)
        end
        local fall = 110 + score * 3
        local i = 1
        while i <= #items do
            local it = items[i]
            it.y = it.y + fall * dt
            it.f.Position = UDim2.fromOffset(it.x, it.y)
            local gone = false
            if it.y + 24 >= H - 34 and it.y <= H - 4 and it.x + 28 > bx and it.x < bx + BW then
                gone = true
                if it.bomb then lives = lives - 1 else score = score + 1 end
                upd()
            elseif it.y > H then
                gone = true
                if not it.bomb then
                    lives = lives - 1
                    upd()
                end
            end
            if gone then
                it.f:Destroy()
                table.remove(items, i)
            else
                i = i + 1
            end
        end
        if lives <= 0 then
            state = "dead"
            info.Text = "💥 Skor: " .. score .. " (ketuk layar untuk ulang)"
        end
    end))
    reset()
end

---------------- GAME 23: TEBAK KODE WARNA ----------------
G.code = function()
    page()
    local info = head("Tebak kode 4 warna (8 percobaan)")
    local COLS = {Color3.fromRGB(230, 70, 70), Color3.fromRGB(70, 200, 100), Color3.fromRGB(80, 130, 240),
        Color3.fromRGB(240, 210, 70), Color3.fromRGB(190, 100, 230), Color3.fromRGB(80, 220, 220)}
    local EMO = {"🔴", "🟢", "🔵", "🟡", "🟣", "🔷"}
    local TRIES = 8
    local rowH = math.max(20, math.min(30, math.floor((Ph.CH - 22 - 50) / TRIES)))
    local rows = {}
    local area = mk("Frame", {Size = UDim2.new(1, -16, 0, rowH * TRIES), Position = UDim2.fromOffset(8, 22), BackgroundTransparency = 1}, Ph.Content)
    for r = 1, TRIES do
        local row = {dots = {}}
        for k = 1, 4 do
            local d = mk("Frame", {Size = UDim2.fromOffset(rowH - 6, rowH - 6),
                Position = UDim2.fromOffset((k - 1) * (rowH + 2), (r - 1) * rowH + 3), BackgroundColor3 = C_CELL, BorderSizePixel = 0}, area)
            round(d, 99)
            row.dots[k] = d
        end
        row.fb = plabel("", area, UDim2.new(1, -(4 * (rowH + 2) + 4), 0, rowH), UDim2.fromOffset(4 * (rowH + 2) + 4, (r - 1) * rowH), 13)
        row.fb.TextXAlignment = Enum.TextXAlignment.Left
        rows[r] = row
    end
    local secret, cur, tryN, over = {}, {}, 1, false
    local function paint()
        local row = rows[tryN]
        if not row then return end
        for k = 1, 4 do
            row.dots[k].BackgroundColor3 = cur[k] and COLS[cur[k]] or C_CELL
        end
    end
    local function scoreGuess(g)
        local black, wh = 0, 0
        local sc, gc = {}, {}
        for k = 1, 4 do
            if g[k] == secret[k] then
                black = black + 1
            else
                sc[secret[k]] = (sc[secret[k]] or 0) + 1
                gc[g[k]] = (gc[g[k]] or 0) + 1
            end
        end
        for c, n in pairs(gc) do wh = wh + math.min(n, sc[c] or 0) end
        return black, wh
    end
    local function reveal()
        local t = {}
        for k = 1, 4 do t[k] = EMO[secret[k]] end
        return table.concat(t)
    end
    local function reset()
        secret = {}
        for k = 1, 4 do secret[k] = math.random(1, 6) end
        cur, tryN, over = {}, 1, false
        for r = 1, TRIES do
            for k = 1, 4 do rows[r].dots[k].BackgroundColor3 = C_CELL end
            rows[r].fb.Text = ""
        end
        info.Text = "Tebak kode 4 warna (8 percobaan)  ●=pas  ○=salah tempat"
    end
    local function add(ci)
        if over or #cur >= 4 then return end
        cur[#cur + 1] = ci
        paint()
        if #cur == 4 then
            local bl, wh = scoreGuess(cur)
            rows[tryN].fb.Text = string.rep("●", bl) .. string.rep("○", wh)
            if bl == 4 then
                over = true
                info.Text = "🎉 Benar! " .. tryN .. " percobaan"
            elseif tryN >= TRIES then
                over = true
                info.Text = "💀 Kode: " .. reveal()
            else
                tryN = tryN + 1
                cur = {}
            end
        end
    end
    local bw = math.floor((Ph.CW - 16 - 7 * 3) / 8)
    for i = 1, 6 do
        local b = pbtn("", Ph.Content, UDim2.fromOffset(bw, 34), UDim2.fromOffset(8 + (i - 1) * (bw + 3), Ph.CH - 38), function() add(i) end, COLS[i])
    end
    local del = pbtn("⌫", Ph.Content, UDim2.fromOffset(bw, 34), UDim2.fromOffset(8 + 6 * (bw + 3), Ph.CH - 38), function()
        if over or #cur == 0 then return end
        table.remove(cur)
        paint()
        if rows[tryN] then
            for k = #cur + 1, 4 do rows[tryN].dots[k].BackgroundColor3 = C_CELL end
        end
    end)
    del.TextSize = 12
    local rs = pbtn("🔄", Ph.Content, UDim2.fromOffset(bw, 34), UDim2.fromOffset(8 + 7 * (bw + 3), Ph.CH - 38), reset)
    rs.TextSize = 12
    reset()
end

---------------- GAME 24: URUTAN ANGKA (1 -> 25) ----------------
G.schulte = function()
    local tok = page()
    local info = head("")
    local nums, nxt, t0, over = {}, 1, nil, false
    local cells
    local function reset()
        nums = {}
        for i = 1, 25 do nums[i] = i end
        shuffle(nums)
        nxt, t0, over = 1, nil, false
        for i = 1, 25 do
            cells[i].Text = tostring(nums[i])
            cells[i].BackgroundColor3 = C_CELL
        end
        info.Text = "Ketuk 1 → 25 secepatnya  Rekor: " .. (Ph.BestSchulte and string.format("%.1fs", Ph.BestSchulte) or "-")
    end
    cells = gridBoard(5, 5, 24, 40, function(i)
        if over then return end
        if nums[i] == nxt then
            if nxt == 1 then t0 = os.clock() end
            cells[i].BackgroundColor3 = GREEN
            nxt = nxt + 1
            if nxt > 25 then
                over = true
                local t = os.clock() - t0
                if not Ph.BestSchulte or t < Ph.BestSchulte then Ph.BestSchulte = t end
                info.Text = string.format("🎉 %.1f detik!", t)
            end
        end
    end, 15)
    task.spawn(function()
        while tok == Ph.Token do
            if t0 and not over then info.Text = string.format("⏱ %.1f  → cari %d", os.clock() - t0, nxt) end
            task.wait(0.1)
        end
    end)
    foot("🔄 Acak ulang", reset)
    reset()
end

---------------- GAME 25: LEBIH TINGGI / LEBIH RENDAH ----------------
G.hilo = function()
    page()
    local info = head("")
    local RANKS = {"A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"}
    local SUITS = {"♠", "♥", "♦", "♣"}
    local cur, curS, streak, lives, over = 1, 1, 0, 3, false
    local card
    local msg = plabel("", Ph.Content, UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 188), 14)
    local function upd()
        info.Text = "Lebih Tinggi/Rendah  🔥 " .. streak .. "  ❤ " .. lives .. "  Rekor: " .. (Ph.BestHilo or 0)
    end
    local function show()
        card.Text = RANKS[cur] .. SUITS[curS]
        card.TextColor3 = (curS == 2 or curS == 3) and Color3.fromRGB(210, 40, 50) or Color3.fromRGB(20, 20, 30)
    end
    local function reset()
        cur, curS = math.random(1, 13), math.random(1, 4)
        streak, lives, over = 0, 3, false
        msg.Text = "Tebak kartu berikutnya!"
        show()
        upd()
    end
    card = pbtn("", Ph.Content, UDim2.fromOffset(110, 150), UDim2.new(0.5, -55, 0, 32), function()
        if over then reset() end
    end, Color3.fromRGB(240, 240, 245))
    card.TextSize = 44
    card.Font = Enum.Font.GothamBold
    local function guess(higher)
        if over then return end
        local nv, ns = math.random(1, 13), math.random(1, 4)
        if nv == cur then
            msg.Text = "🤝 Sama! Lanjut"
        elseif (nv > cur) == higher then
            streak = streak + 1
            if streak > (Ph.BestHilo or 0) then Ph.BestHilo = streak end
            msg.Text = "✅ Benar!"
        else
            lives = lives - 1
            msg.Text = "❌ Salah!"
        end
        cur, curS = nv, ns
        show()
        if lives <= 0 then
            over = true
            msg.Text = "💀 Habis nyawa. Ketuk kartu untuk main lagi"
        end
        upd()
    end
    pbtn("⬆ Lebih Tinggi", Ph.Content, UDim2.new(0.5, -12, 0, 46), UDim2.new(0, 8, 1, -54), function() guess(true) end, GREEN)
    pbtn("⬇ Lebih Rendah", Ph.Content, UDim2.new(0.5, -12, 0, 46), UDim2.new(0.5, 4, 1, -54), function() guess(false) end, RED)
    reset()
end

---------------- APP: KAMERA (foto -> galeri Roblox) ----------------
-- Memakai CaptureService milik Roblox: foto diambil dari layar game (UI bisa disembunyikan dulu),
-- lalu muncul kotak "Simpan" bawaan Roblox supaya fotonya masuk ke galeri Capture / Potret Roblox.
Ph.Cam = {Shots = {}, Front = true, Timer = 0, HideUI = true, AutoSave = true, Busy = false}
do
    local Cam = Ph.Cam

    function Cam.Save(content)
        local CS
        pcall(function() CS = game:GetService("CaptureService") end)
        if not CS then
            toast("❌ CaptureService tidak tersedia")
            return
        end
        local ok, err = pcall(function()
            CS:PromptSaveCapturesToGallery({content}, function(results)
                local saved = false
                if type(results) == "table" then
                    for _, v in pairs(results) do
                        if v == true then saved = true end
                    end
                end
                toast(saved and "✅ Foto masuk ke galeri Roblox" or "ℹ️ Foto tidak disimpan ke galeri")
            end)
        end)
        if not ok then toast("❌ Gagal membuka kotak simpan: " .. tostring(err):sub(1, 60)) end
    end

    -- ambil foto; onStatus(text) dipanggil untuk menampilkan progres
    function Cam.Shoot(onStatus)
        if Cam.Busy then return end
        local CS
        pcall(function() CS = game:GetService("CaptureService") end)
        if not CS then
            onStatus("❌ CaptureService tidak tersedia di executor/game ini. Pakai tombol kamera bawaan Roblox (menu ESC → Capture).")
            return
        end
        Cam.Busy = true
        task.spawn(function()
            for s = Cam.Timer, 1, -1 do
                onStatus("📸 Foto dalam " .. s .. "...")
                task.wait(1)
            end
            onStatus("📸 Mengambil foto...")
            local camera = workspace.CurrentCamera
            local saved = camera and {Type = camera.CameraType, CF = camera.CFrame} or nil
            local selfieConn
            if Cam.Front and camera then
                local char = LP.Character
                local head_ = char and char:FindFirstChild("Head")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if head_ and root then
                    camera.CameraType = Enum.CameraType.Scriptable
                    selfieConn = RunService.RenderStepped:Connect(function()
                        local look = root.CFrame.LookVector
                        local focus = head_.Position
                        camera.CFrame = CFrame.lookAt(focus + look * 5.5 + Vector3.new(0, 0.8, 0), focus)
                    end)
                end
            end
            local hidden = {}
            local guiWas = nil
            if Cam.HideUI then
                local pg = LP:FindFirstChildOfClass("PlayerGui")
                if pg then
                    for _, g in ipairs(pg:GetChildren()) do
                        if g:IsA("ScreenGui") and g.Enabled then
                            hidden[#hidden + 1] = g
                            g.Enabled = false
                        end
                    end
                end
                pcall(function()
                    guiWas = Gui.Enabled
                    Gui.Enabled = false
                end)
                pcall(function() PhGui.Enabled = false end)
            end
            for _ = 1, 4 do RunService.RenderStepped:Wait() end
            local content, done = nil, false
            local ok, err = pcall(function()
                CS:CaptureScreenshot(function(id)
                    content = id
                    done = true
                end)
            end)
            if ok then
                local t0 = os.clock()
                while not done and os.clock() - t0 < 4 do task.wait(0.05) end
            end
            for _, g in ipairs(hidden) do pcall(function() g.Enabled = true end) end
            pcall(function() if guiWas ~= nil then Gui.Enabled = guiWas end end)
            pcall(function() PhGui.Enabled = true end)
            if selfieConn then selfieConn:Disconnect() end
            if saved and camera then
                pcall(function()
                    camera.CameraType = saved.Type
                    camera.CFrame = saved.CF
                end)
            end
            Cam.Busy = false
            if content then
                table.insert(Cam.Shots, 1, content)
                while #Cam.Shots > 12 do table.remove(Cam.Shots) end
                onStatus("✅ Foto diambil!" .. (Cam.AutoSave and " Setujui kotak 'Simpan' dari Roblox." or " Ketuk foto untuk simpan ke galeri."), true)
                if Cam.AutoSave then Cam.Save(content) end
            else
                onStatus("❌ Gagal mengambil foto" .. (ok and "" or (": " .. tostring(err):sub(1, 60))))
            end
        end)
    end
end

G.camera = function()
    page()
    local Cam = Ph.Cam
    local CW, CH = Ph.CW, Ph.CH
    local BAR, CHIPS = 84, 30
    local vfH = math.max(90, CH - BAR - CHIPS - 8)

    -- LAYAR BIDIK (ViewportFrame): menampilkan karakter-mu secara langsung
    local vf = mk("ViewportFrame", {Size = UDim2.fromOffset(CW - 8, vfH), Position = UDim2.fromOffset(4, 2),
        BackgroundColor3 = Color3.fromRGB(26, 22, 46), BorderSizePixel = 0, Ambient = Color3.fromRGB(175, 175, 175),
        LightColor = Color3.fromRGB(255, 255, 255), LightDirection = Vector3.new(-1, -1.5, -1)}, Ph.Content)
    round(vf, 12)
    mk("UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 45, 110), Color3.fromRGB(14, 12, 26))}, vf)
    local vcam = mk("Camera", {FieldOfView = 45}, vf)
    vf.CurrentCamera = vcam

    -- garis bantu 1/3 + sudut bidik
    local overlay = mk("Frame", {Size = UDim2.fromOffset(CW - 8, vfH), Position = UDim2.fromOffset(4, 2), BackgroundTransparency = 1, ZIndex = 5}, Ph.Content)
    for i = 1, 2 do
        mk("Frame", {Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(i / 3, 0, 0, 0), BackgroundColor3 = WHITE3, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 5}, overlay)
        mk("Frame", {Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, i / 3, 0), BackgroundColor3 = WHITE3, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 5}, overlay)
    end
    local modeTag = plabel("", overlay, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 4), 11)
    modeTag.TextXAlignment = Enum.TextXAlignment.Left
    modeTag.ZIndex = 6
    local status = plabel("", overlay, UDim2.new(1, -12, 0, 30), UDim2.new(0, 6, 1, -34), 11)
    status.TextYAlignment = Enum.TextYAlignment.Bottom
    status.ZIndex = 6
    local flash = mk("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = WHITE3, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 8}, overlay)
    round(flash, 12)

    local function refreshTag()
        modeTag.Text = Cam.Front and "🤳 Kamera depan (selfie)" or "📷 Kamera belakang"
    end
    refreshTag()

    -- salinan karakter yang bergerak mengikuti karakter asli
    local model, pairsList, srcChar
    local function rebuild()
        if model then model:Destroy() model = nil end
        pairsList, srcChar = {}, LP.Character
        local ch = srcChar
        if not ch then return end
        local was = ch.Archivable
        ch.Archivable = true
        local ok, cl = pcall(function() return ch:Clone() end)
        ch.Archivable = was
        if not (ok and cl) then return end
        local a, b2 = ch:GetDescendants(), cl:GetDescendants()
        for i = 1, math.min(#a, #b2) do
            if a[i]:IsA("BasePart") and b2[i]:IsA("BasePart") and a[i].Name == b2[i].Name then
                b2[i].Anchored = true
                pairsList[#pairsList + 1] = {a[i], b2[i]}
            end
        end
        for _, d in ipairs(b2) do
            if d:IsA("LuaSourceContainer") then d:Destroy() end
        end
        local hum = cl:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
            hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
        end
        cl.Parent = vf
        model = cl
    end
    rebuild()
    table.insert(Ph.Conns, RunService.RenderStepped:Connect(function()
        if not vf.Parent then return end
        if LP.Character ~= srcChar then rebuild() end
        for _, pr in ipairs(pairsList) do
            if pr[1].Parent then pr[2].CFrame = pr[1].CFrame end
        end
        local root = srcChar and srcChar:FindFirstChild("HumanoidRootPart")
        local head_ = srcChar and srcChar:FindFirstChild("Head")
        if not (root and head_) then return end
        local look = root.CFrame.LookVector
        if Cam.Front then
            local focus = head_.Position
            vcam.CFrame = CFrame.lookAt(focus + look * 5.5 + Vector3.new(0, 0.8, 0), focus)
        else
            local focus = root.Position + Vector3.new(0, 0.6, 0)
            vcam.CFrame = CFrame.lookAt(focus - look * 11 + Vector3.new(0, 2.5, 0), focus)
        end
    end))

    -- BARIS CHIP: timer / sembunyikan UI / simpan otomatis
    local chipRow = mk("Frame", {Size = UDim2.fromOffset(CW - 8, CHIPS), Position = UDim2.fromOffset(4, vfH + 6), BackgroundTransparency = 1}, Ph.Content)
    mk("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, chipRow)
    local function chip(txt, order, cb)
        local b = pbtn(txt, chipRow, UDim2.new(1 / 3, -3, 1, 0), nil, cb)
        b.TextSize = 11
        b.LayoutOrder = order
        return b
    end
    local timerB, hideB, saveB
    timerB = chip("⏱ " .. (Cam.Timer == 0 and "Timer mati" or (Cam.Timer .. " dtk")), 1, function()
        local opts = {0, 3, 5, 10}
        local idx = 1
        for i, v in ipairs(opts) do
            if v == Cam.Timer then idx = i end
        end
        Cam.Timer = opts[idx % #opts + 1]
        timerB.Text = "⏱ " .. (Cam.Timer == 0 and "Timer mati" or (Cam.Timer .. " dtk"))
    end)
    hideB = chip("🙈 UI " .. (Cam.HideUI and "ON" or "OFF"), 2, function()
        Cam.HideUI = not Cam.HideUI
        hideB.Text = "🙈 UI " .. (Cam.HideUI and "ON" or "OFF")
    end)
    saveB = chip("💾 Simpan " .. (Cam.AutoSave and "ON" or "OFF"), 3, function()
        Cam.AutoSave = not Cam.AutoSave
        saveB.Text = "💾 Simpan " .. (Cam.AutoSave and "ON" or "OFF")
    end)

    -- BAR BAWAH: thumbnail galeri | shutter | balik kamera
    local bar = mk("Frame", {Size = UDim2.fromOffset(CW - 8, BAR), Position = UDim2.fromOffset(4, vfH + CHIPS + 8), BackgroundTransparency = 1}, Ph.Content)
    local thumb = mk("ImageButton", {Size = UDim2.fromOffset(54, 54), Position = UDim2.new(0, 14, 0.5, -27), BackgroundColor3 = C_CELL,
        BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop, AutoButtonColor = true}, bar)
    round(thumb, 10)
    mk("UIStroke", {Color = WHITE3, Thickness = 2, Transparency = 0.5}, thumb)
    local function renderThumb()
        if not thumb.Parent then return end
        local last = Cam.Shots[1]
        if last then
            pcall(function() thumb.Image = last end)
        else
            thumb.Image = ""
        end
    end
    renderThumb()
    thumb.MouseButton1Click:Connect(function() Ph.showGallery() end)

    local shutter = mk("TextButton", {Size = UDim2.fromOffset(66, 66), Position = UDim2.new(0.5, -33, 0.5, -33), BackgroundColor3 = WHITE3,
        Text = "", BorderSizePixel = 0, AutoButtonColor = true}, bar)
    round(shutter, 33)
    mk("UIStroke", {Color = Color3.fromRGB(190, 190, 210), Thickness = 4}, shutter)
    shutter.MouseButton1Click:Connect(function()
        Cam.Shoot(function(text, ok)
            if status.Parent then status.Text = text end
            if ok then
                renderThumb()
                if flash.Parent then
                    flash.BackgroundTransparency = 0.1
                    game:GetService("TweenService"):Create(flash, TweenInfo.new(0.5), {BackgroundTransparency = 1}):Play()
                end
            end
        end)
    end)
    local flip = pbtn("🔄", bar, UDim2.fromOffset(54, 54), UDim2.new(1, -68, 0.5, -27), function()
        Cam.Front = not Cam.Front
        refreshTag()
    end)
    flip.TextSize = 26
    round(flip, 27)
    status.Text = "Siap. Ketuk tombol putih untuk foto."
end

-- GALERI: foto-foto yang baru diambil (ketuk = lihat besar)
Ph.showGallery = function()
    page()
    plabel("🖼 Galeri", Ph.Content, UDim2.new(1, -90, 0, 24), UDim2.fromOffset(6, 2), 16).TextXAlignment = Enum.TextXAlignment.Left
    pbtn("📷 Kamera", Ph.Content, UDim2.fromOffset(78, 24), UDim2.new(1, -84, 0, 2), function() G.camera() end).TextSize = 11
    local list = mk("ScrollingFrame", {Size = UDim2.new(1, -8, 1, -32), Position = UDim2.fromOffset(4, 30),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, Ph.Content)
    if #Ph.Cam.Shots == 0 then
        plabel("Belum ada foto. Ambil foto dulu lewat Kamera.", list, UDim2.new(1, 0, 0, 40), nil, 12)
        return
    end
    local cell = math.floor((Ph.CW - 8 - 12) / 2)
    mk("UIGridLayout", {CellSize = UDim2.fromOffset(cell, math.floor(cell * 0.7)), CellPadding = UDim2.fromOffset(4, 4)}, list)
    for _, id in ipairs(Ph.Cam.Shots) do
        local ib = mk("ImageButton", {BackgroundColor3 = C_CELL, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop}, list)
        round(ib, 8)
        pcall(function() ib.Image = id end)
        ib.MouseButton1Click:Connect(function()
            page()
            local img = mk("ImageLabel", {Size = UDim2.new(1, -8, 1, -76), Position = UDim2.fromOffset(4, 2), BackgroundColor3 = Color3.new(0, 0, 0),
                ScaleType = Enum.ScaleType.Fit, BorderSizePixel = 0}, Ph.Content)
            round(img, 10)
            pcall(function() img.Image = id end)
            pbtn("💾 Simpan ke galeri Roblox", Ph.Content, UDim2.new(1, -8, 0, 32), UDim2.new(0, 4, 1, -70), function() Ph.Cam.Save(id) end, GREEN).TextSize = 13
            pbtn("◀ Kembali ke galeri", Ph.Content, UDim2.new(1, -8, 0, 32), UDim2.new(0, 4, 1, -35), function() Ph.showGallery() end).TextSize = 13
        end)
    end
end

---------------- DAFTAR GAME ----------------
showGames = function()
    page()
    plabel("🎮 Game (25)", Ph.Content, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 2), 16)
    local list = mk("ScrollingFrame", {Size = UDim2.new(1, -8, 1, -30), Position = UDim2.fromOffset(4, 28),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, Ph.Content)
    mk("UIListLayout", {Padding = UDim.new(0, 5)}, list)
    local items = {
        {"🐍  Snake", function() showSnake() end},
        {"👆  Tap Cepat", function() showTap() end},
        {"🔢  Tebak Angka", function() G.guess() end},
        {"🃏  Memory Kartu", function() G.memory() end},
        {"❌  Tic Tac Toe vs Bot", function() G.ttt() end},
        {"🐹  Pukul Tikus", function() G.whack() end},
        {"⚡  Tes Refleks", function() G.reaction() end},
        {"🔲  2048", function() G.g2048() end},
        {"🐤  Flappy", function() G.flappy() end},
        {"✊  Batu Gunting Kertas", function() G.suit() end},
        {"➕  Hitung Cepat", function() G.math() end},
        {"🎹  Simon Says", function() G.simon() end},
        {"💡  Lights Out", function() G.lights() end},
        {"🧩  Geser Angka", function() G.slide() end},
        {"🎨  Cocok Warna", function() G.stroop() end},
        {"💣  Minesweeper", function() G.mines() end},
        {"🔴  Connect 4 vs Bot", function() G.c4() end},
        {"🔤  Tebak Kata (Hangman)", function() G.hang() end},
        {"🗼  Menara Hanoi", function() G.hanoi() end},
        {"🔀  Acak Huruf", function() G.anagram() end},
        {"🏃  Lompat Rintangan", function() G.runner() end},
        {"🧺  Tangkap Buah", function() G.catch() end},
        {"🎯  Tebak Kode Warna", function() G.code() end},
        {"🔢  Urutan Angka 1-25", function() G.schulte() end},
        {"🃏  Lebih Tinggi / Rendah", function() G.hilo() end},
    }
    for _, it in ipairs(items) do
        pbtn(it[1], list, UDim2.new(1, -4, 0, 38), nil, function()
            local ok, err = pcall(it[2])
            if not ok then
                warn("[DiiUi HP] game gagal: " .. tostring(err))
                showGames()
            end
        end)
    end
end

---------------- WALLPAPER HP / TABLET ----------------
-- Foto wallpaper ditanam di script (JPEG kecil), ditulis ke file lalu dimuat lewat getcustomasset.
-- Kalau executor tidak punya writefile/getcustomasset, wallpaper dilewati (layar tetap polos).
Ph.WallAsset = nil
Ph.ResolveWall = function()
    if Ph.WallAsset ~= nil then return Ph.WallAsset or nil end
    local ok, res = pcall(function()
        local wf = writefile
        local gca = getcustomasset or getsynasset
        if not (wf and gca) then return nil end
        local name = "DiiUi_wallpaper_v1.jpg"
        if not (isfile and isfile(name)) then
            wf(name, b64decode(table.concat({
        "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAoHBwgHBgoICAgLCgoLDhgQDg0NDh0VFhEYIx8lJCIfIiEmKzcvJik0KSEiMEExNDk7Pj4+JS5ESU",
        "M8SDc9Pjv/2wBDAQoLCw4NDhwQEBw7KCIoOzs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozs7Ozv/wAARCAF9",
        "AtADASIAAhEBAxEB/8QAGwAAAQUBAQAAAAAAAAAAAAAAAgABAwQFBgf/xABBEAABAwMDAgUCAwYFAwQCAwEBAgMRAAQhBRIxQVEGEyJhcYGRFD",
        "KhI0KSscHRFTNSYuFTcvAHJEPxFoIlc6KD/8QAGgEAAwEBAQEAAAAAAAAAAAAAAAECAwQFBv/EAC8RAAICAgICAgEBBwUBAQAAAAABAhEDIRIx",
        "BEETUSJhBRRxgaHB0SMykbHw4RX/2gAMAwEAAhEDEQA/APN/xD0yHXP4zQG+WlWHXT8LNA4tIbIBya9H/wDTnw1Zah4Turu40W31h5+9Q2GVuh",
        "CmmhAUsHkckx1irehHnovVlM+c58bjTG/cn/Md/jNaPjex03TPF9/YaQ2pu1tlhsJKyr1ADdk+/wDKsJv1OJBEyoCOZzT9WFFv/EnZ/O5/Gaf/",
        "ABJ3bG9z+M1suaUylCz/AIaBAOfwtxj/AP3XOW4QblkOx5ZcTvniJE/pU2Mt/wCJux+d3+M1XXd3Cl7vOc/jNdKLRvzEzplrH4iFK8hsMhnfE+",
        "ZMTHSZrlnQkPL2fl3Hb8TimpNdAGLx8GC+s+281rafqrigGnHl44JUa0Le8aT/AOnz2nFqyKnHC75hbHmg7gR6ucAR+lcqlRSdwp8nLTIw51Jv",
        "j6dHS3OoptQPMecJPCUqJNRM6y08rZvdbJ43KMH9aztMS1d3yzdNOXAQ0pwNIVtLhSJ2zB6A1d1J221DT3Lz/DDYusrS2kpVCXAoqMRtGQBz8V",
        "J0fK7L4fdT/wDIv+I0lXTgTJcX/Eao293/AO3b3SVbRJqFT6lKKZxNBo8iS0W3NSeSSlLix77jVdWoXClEea5/EarEySZzNJP5s0HO5yYZun5I",
        "85z+I0i+8IIdcz/vNAqJJpCDANBAZuHtw/bOfxmkX3gqPOc/jNBEyKcjGaAHNw8TPmuY/wB5py+6TPnOfxmgwFYpCATQBILh6D+2c/jNP+IfjL",
        "rnH+o1CowaKcj4oAJT70D9s5/Gafz3iQPOc/jNRpIOCKUgfegCT8S8RHmuT/3mh/EPSf2zn8RpGDBFNAgkZoAQuHsftnP4zRee8U/5rn8ZqOAT",
        "yKc4BoAkTcOpVBecyP8AWaYvv5/bL/jNRthJVKjGOaZX72aYBi4eIjzl/wAZplXLwz5rn8ZqPAzTHIieKAD/ABT0R5zn8ZplXT0/5zn8ZqPrmh",
        "OVUwJfxL3/AFnP4zTquXimfOc/jNQke1Nu6Uxkv4l6P85z+M0X4x8D/Oc/jNV5gUicigCwLp4gkPOfxmhN29iHnP4zUU5xiaY8A0ATC7eg/tnP",
        "4zTfjHufOc/jNQk9KacUwLAvHiMvOfxmm/GPHl5z+M1BS+KALCbx7jznJ/7zS/GPBQPnOZ/3mq85pjQBZF69J/bOZ/3mnF68D/nOfxmqp9qcjr",
        "QBZ/HPZ/bOfxmm/HPf9Zz+M1W60ooAsi+ej/Oc/jNP+NeB/wA5z+M1V60poAup1B0SPOc/jNEjV30cOLJB6rNUBzTgdaALtzrl6pqA+sfCjWcu",
        "/u1TNw7/ABmmePFQHgmrQ7ZN+MfIy+5P/eab8S8YHnuT/wB5qGKdIzxSaQibznv+u5/GaL8Q9/1nP4zUVKKgZL+If/6zn8ZpfiHv+s5/GaAJJ4",
        "E0iIOaQEguHv8ArOfxmrNou6U6CHHf4jVNKynirNvePIcACjVKgZ01uHDtUpbgV/3HNBctvbFBLiwTyd5oWLkJSkKV6j0nihu7puShSgCTg1qZ",
        "GLcNPtKM3Cx//wBD/eq5edH/AM7h+FmnutweO6ocGsmaIlFy+P8A5nP4zUou3jH7Vz+M1XTEc0fUUICY3TwP+c5/GaRuHhnznP4zUUg0irFAEv",
        "4l7/qufxmrDGpPsrnzFq//AGNUwacDBPagOjoGNYQ7EuLSo91GpHIfyVKM9UrNc3NT2929bflVjsaDRT+zUcsXIPl3LoniVGr1i3dItxvWsxiQ",
        "o1kp1hRELaB9xitLTNZQsqbUgx80FR42VtUS8pPmodcEcwo1lfiXpy65/Ga6Z4NuqUBlKhmuaumiw+pHY0iJqtji4eHLzn8Zpee91ecj/vNREy",
        "J708yIoMyUPvAT5rmP95p03Dsf5rn8ZqGc+xp5iRFICU3Dox5zn8Rpee8Z/bOR/wB5qIGR705PpoAk854gEPOY/wB5ovOej/NcH/7mo5IFLcAO",
        "KAKgTtBHIpNOv2r4ctnnGXAcLbWUkfUVIU+oimLcLj2qeV9jInlOvPOOvLU46slSlqMlRPJJ71EATA7irflznqKFLY5PSjlqhEAQSCcCO9MlJV",
        "PSKslE8jFLy+/FK0OyCVlHk7jsndsn0z3jifemKSASelWQ0CoxzSDIX1IAp2gIUPPBryUuEIndt6T3pGXVqccMqUSSfepEsAEqEn2o/KET0NFp",
        "PQLWkQNpW2sKQtSFpMpUkwR9anU5cXCk/irh15KeAtwqj70RbRMSaZKQZE5pNgSKdG704FMHB96Ao9M9aSETikAW/NLfI96ApgkERFEgZo2Khw",
        "qTSCuvanSEpP8AKrDCGV4XAINFlKNlbcZpbzFaYYtRPpSYovwlueECmafC/sySqlurV/Bsf9IfemNlb/6P1pB8EjL3ZpFRrSNg10SfvUKrA/uk",
        "H5oJeKSKe6KRVUzrHlqgjBqLaNp7ighqht5pbzmnABn4po5x0oENuinLhpABQA60JFFgGHJwacjAHNAmN1SoKS52HX3poCAmDihkzUzjY3GIqE",
        "4V8UwG3GaYq60RAmR1ponFOxi35oSrNKJ+aeMA07AEmmKjT9KRjBosBbqILCY6igjg0460wGUZzTbpxRJHoMihI60AJKs0t0GkeRFIDNADEwae",
        "ZzTxS70ANJmKIKmmGc03BxTAROaROKWCKR4oAU4pTS5ilMigBTin3RFIUyvigCJ4yoVHRrkqpR7Vd0hgnFMk5o9vcU0hNKwHz1pE0273oqkDT8",
        "P6wnRdQF2q1bufSU7HBIzWc+/51wtzaEb1E7UjA9qDilAmnYV7HBmpGlBs7+T0FRiO1POKQyZL7nmhZUZmpLx0uPbpxVaaIrByaBNBF3cnavIH",
        "B7VHkzFEUyncKEEpUDwaAHFSupKCmeqQa0LXTU3aUupweqat3mk+YU/uhKRJp8XRLlswQCacHoalugEO7EghKePeo+RPWl0PsMNqUJTkVYt2FL",
        "QtJEGMVHahQcG3jrW02hMAhMGqSJbMlFqQCV8Jqupe5ZNblw0koiQBWQ6lltZSCVGhoEyOcTUlu6WXgoVEYPApE5qCjpkLkJUDg1mawAXUr4Jw",
        "atWDqV2ok5TiKDVmtzQUOlBq9xMkQBSmftTCaciE0jIJJxQ5mkniKQoEEPbmiGASeKDMkinBxFIAgZI7U5GaAmT2Bot+1UUANGQpP2pykqWTHS",
        "hJgHOaQcIIk81kMeNsx80Kk5kZBExRbtpiZFCFbVEEYNAByPKwabmJ/wDuhmAQOKSDgg0wCMJX7RTAkEicGnJA9xTAghVADpkJEHNOD3HWg35A",
        "IpE7hjpQA6lZnvikByAc9KAZyeKWSJ6igCVRJRnFEkpSoT0zUK1ykU5UdiT1pp07GnTstXDjSwktpHvVcHCo6GgQuDtPFOgyVe9VOfN2OUuTsW",
        "YB6RUiJDnPIqIH0kdaLcce1QSSecUlWZq63dpKYKMxWaQVHOJ4qwzuOCM1pCDk9GuPlei+2+k8gipQpBEg1Wt2kqn1xFThSZAxnANOUHHs6kml",
        "+RJNRrBIxzRbc0oJ4VWYyi+lz94SKrqB4xmtYpJ5zUbjTZTkAHvQYSxXtMykAyTiDTHKiKtrs0pO4OCDVJXpWesUjncXHsSTtmm3TTKwogCm68",
        "UEhcKokwVEiopMxTgkcUWBYUr0/GKhUkDJINSBRWoAJmRxTPIIHEVfasXWiEnt0oTgzREGmUCYNTYxjzIppp9p5jFNBp2MbrTTRRTbTTsAZgCn",
        "CsilFIAzRYBrBJ54oOgzRgDaOcnNJbJAkU7ERTikDSKTxTQaLGEV0wVTbaUGaLAUwafdTRTQadgPNGUrSkKKSAesVHB7Vbdv3XbJu0UlOxBkED",
        "NaQ4NPkzSCg0+Tr6KxVTbqaDNKKzszH3QcU5VQxmpGmi7uQOQJFOwIyZNMcc1MzauOObSkgDJNRuCVkx1oAjJNNtzmj2EUikii6ACBMgZp8xRR",
        "1o22FuzsSTHNNJydIaTbpESQTTxVuxSym4AuJ2DnGRTXqWjcK8gHZOJNavH/AKfOzX4/9PnZVpU+00tprGzIYc05BSYIIpRWjpSUvvi3eRvQrj",
        "un4oQm6ImbdTlgt0JJ2KFK3S0QXHGlbEcma7yw8PNCzcQ2ApChj596ytX0BRYSxbo2ISZJiJPeroz5EOlvMLQC2iB88VeuVtlH5ZxMTXNuOuWQ",
        "DSFoCUnOcmle6k5tbLZztBmq5IKYF/ctB0pDIn5qgXRGEgVI8sXEuRCx+Yd6g21m2WkTt3biCIx8VrNXQS2Co5IrEQBz2o1LUoySaalQmjYeu0",
        "pEKyDWRcuSrc3Ed6J0laEGelQAlSiEJ3RzQ5FRQUGAQ8j4OKULHLrXfmg2lSynyvV2p9ij/wDCak1/kXtKuyHChRGa1rqX7NR3pCgOvWua3KZe",
        "SrbsKcxW5bXzTtuUFAngVXouL9NGOVLSqPMb+9Ap9SVbZCh3FS3CPLcUSzgHmokuNyPRHvUmbX6Fhs7kzxTiM5pJAwUmZpgmakzC3SZHakDOBS",
        "SnFOkc96BDbsACiPE9aHbAnqDRJlRIpARyYzTlJKQI6TSJIGw8g4oySAM+9ZjAztM00EKgjmnBKlR0NEoALAmIOKAAVgxREAAGelGtKVL5mhIJ",
        "O0wIFADDKSKFGVwaIACJ/wDo0xH7QKTwaAEUmfmn2qjHIp0kKSR2pkqwRNACQglJM0tkJMHNSBO0R7UKB6ecmgAAjie9OASCmMpp5CumKcSXJA",
        "xQAyUykk0w7gdaKTu2HE0RACMUABB3SkSOtCUwRmjR6QSeKdIGZmRwKACQwVQTWlZ229SdxH0rLSpQXAJ5q8xcFMhJzXoeK47Ozx3HZaubZLK4",
        "CoHaKz1jYcLME96t3FzvPqzJ+1Zqk/tDmUmTVeS1x+2XnkqNBu4CSASTNTJdQqRugzWTvIKc/WkHClxJnBrzrOdZmbEk8LFJSN4hVUW7qcVZbu",
        "UHBMfNOzZTixlWYPCoqv8AgSDyCavykj81NjvNAPHFmebRRJ9IpjauEQAJFaI29qchJEign4YmZ+CdyduaY26kSSmtVAJMAGjVb7k8pKu1JtIT",
        "wL0ZCYkHmOKkct1utlZJMHr1q0uz9UbYJra0+wVcABxs7G0k7W8qPwDScuKt9HNPHJM5FTJQKEpMV0Gq6W8y7CmSgxNZa2FJBBT8UWvRFlMZBo",
        "CmBVnyiM9aiAkK+9MdkZT6ZNIgbgelSR6FAig/eHtzQMbywabaBgUauCR0pEAjGCaYDNFIWCoSO1SlO8EpEVFs6TkVoWaQtoj0ycGeaqPeyWZx",
        "R65oI6xV1y3Sn1SftVYp5Edam7GQlEqI4pwmQYowmTJwadIg0WMg2yafZGak9opRmDRYEYEyOtLbCZniiKSk0cSnFOwIYORSCRJPSjGBn6U4AV",
        "xQAyEtKI3AgdxWzpeloUsONuBcdKx2m5PQDqTW7ptzb26ghCt6j9quJMjSf0xKGlFCY3/p3rmry1ZtiQVFa+3SutevUlJQIJSng1zWoP2zyiCk",
        "pUOSMiql0Jd6MlWe2O1NHfvRqQMkGafbge1Z2WRqTjtmr1jqDlh5gQAd6Np3AHmqhyQKb+YNXjySxu4mkMkoO4icMmYGTJihk7+KnQjzBx70xa",
        "KUEqGeBVOMpfkNxk9kREmklMqNOQe0UTSR5mw8HrWZmJKWwr1gn2FaelaixbPJAtUyTEnJrNcaW26UKGeKsJbFq6hbo9SRujuegoTJdM9LsdRQ",
        "G0JUUpKxgARArE1u8RcoW0l3a7GEk8/Fcm1qtyLwPrcMgzE4oNQfL14te45OKrkiOL6ZUeQtLikqkKHM0nASlB6EQKmUXXkg7d8dRyK0tN0xV7",
        "brbKSFD1JMUlstujHbQVKgfU0B4+K37vSF2GnkpSVLcOccCsY2zgkqSR7mh6BOyNsYpHBpx6TFJXNKxjD8vxSDaVLPIPtTxj6UpzIosadMXkJm",
        "ZM/NLy44Ur71JNKnZ0ON9FVSZfCSSfk5qy2hKBAmoBm5qemyVGxloC+VKP1oUsIBkyfmjpqmxZGlokiJGBTJVGIoSqnkRSswDBOKQMKFBIJpTm",
        "iwJFKEH3pJ5PtQKVTSQcUrAJRBMxkHNMcyIpuhIOR+tMlW0zWYySMDafy0lZnuBUYVmkTCiKAJEklU0nBncORQpc9VPvEnFACjf9f50W3akQcm",
        "owoAGKEK6E0AOFEKNKAFDPNHbFvzh5s7J9UdqO9/Di4ULYqLU+ndz9a0UPw52afH+HOxLUdszkYoSoBI96i3GPmlOIrOzMlx5WDS3RtV0qKfSa",
        "crkRRYEpgrVB6UyHO9RBRHWluosCVSxtIptyQAcz1qKaW6DEE0+xpNknmEGRTpWQoKHSofNSOR+tOXkgwRBqtmqxv7LLroKgQaDzNvHB5qLzJ/",
        "dNLf/sNNtt2N423dhhUge1JJyJ6Go/Mj9w0g5P7hqaJ+J/ZIVEGAadKyAZJqPzB/pNaGlWqLx5fmIWpDaZKU4KjMAVE5KEXJjWFt0mRNvu5UEl",
        "QHtRpvVBKY6GunSxbWg8lVz+HJyG0QB9Z5+tZmr6awy24tCAlxsBStuEqBMcdDXHj8yMpV9m7wTitMoMXgJVvxORRu3SQ3uSrBxWZvTMDn5oST",
        "BFdxm5Sitm1Y3qSghXO4D6VaRfOquEsJZ3AqgEDmudadLZ7g8iuntnWmLPzFTtSgKMD1KPOTXHnm4bq7HjyNic3puEpdQUEKIE9q6Dw0lD+ppS",
        "tRBP5T0BrBYuWLttTrTZSlKgClXBmtvQP2GoDqELjPalDLKUXH2c3kZFr6Os1fw8py2WpagspHpMZrgdR0sNkiINexNbbq1G4cpzNcp4h0QNkq",
        "SJB610wi1FI5s7eP810eVOskHOIFVS3sUQcg9a6PUbAtqVisJ9CkH4rTozxZlJFZYKVbYoCgzIBz1pKJCgeopi6ryw32Mg0WdaaYSQcdiJpy36",
        "oIqDzVBG2cUXnqhJEgp4osrQZACuM8VIwCleCRFRF8re3nr2qZtZU4TAzSsTo3bW1budNfcWypZTHqEkpP8hWU/Z+U8QDMdRXZ+EmbO5sXbVyf",
        "OdUMHgitTW/CyvJQ6GRuCYUpIxUqTekjBvi+7/seXrZjpUSm4ANdJe6YtobSnj2rGuGCknFUmNTRQIxTGpSIORNRqOPenZomCc0wxRSNsEZ70O",
        "72osoeR2xUzLB3CMzxQtra3DckxNamn+TuBUDEiJPJrr8eCe36OnDBPbMxTO2SeKVu5sfC+ic1o36rcCUpPWM4rLK24MAjFGeKjVCzY1Hol/HP",
        "fiPM3Hnio3RvdUUnnIoCUwIHIpyfUAMiuXkc1DbFbZ2mJiYxUjjSktpVGDia17O8R+GaacY3FsKAO7Hq6xEbhPPatJWoWp226tPYLKQOMkkJj9",
        "cT8CmlYdnJpacJwg/al+VUR966dzxI80pITaNKViSZzER9RFY1463dXi3w0UKVEp3SJAj+lCtFxT7JNPt0OuJ9JHXiR9as6hp7dunBKhGAP61W",
        "tC6oSEmEGSB1o33nnEAuJJ2HnjBr1Y5YcVTPVi1wT9GY7+aOB7VYstPcu3UhhxCjP5SYNHqb1ncXv/sLdbTW0AJWrcZjJmpdNZYYukvXL4bCc7",
        "Rk15mSVybTPJyu22jrLbw23ctNOutDe2IVIrE1zQVtXC7p50Ntk4B7V2+l6pbfhEFJ9KsAkzNc/wCJ1W9+pVuoqDsyNpn9KRyp1VM4m5ZDRBQC",
        "UKylR60XkqNop9Q5ISK6rSNC/FW34e4QFZlBq7qPhfzLNthobAiVE9qpRbOhbOEtw6XR5O7fOIr0DQWjsbNxsDntzXG3gRpzhYZc3ODlQwBVnT",
        "NXcsmHHXFlRPpSPeknRMk+zuNTbZDR8tKVKjG7+lebagq4VdLD4IUDgdq2L3XXL3TZbUUrQYPxWGu7ddEOK3/91KUhRW7Ia2dI8PO6tauvNrT+",
        "ynE84rFmrtrql3aIUhl0pSqJHSKUWr2U79FZxstOqbMnaYOIoIjNbWmae3dpWp5YJOPzTWdfNJYuXG0qkJMRHFDVKwTK/AmlOKkU0r8MFx1io0",
        "NqVhIk0rLTIG/88mpwaDYELIGfenmqlKx8lQVIYNDNPUWQPSoTinmiwCpcc0M5NNM0WAZOc0sUMzFPB4p2AMwaVMecU0xWYwqYk80ppUAPSCua",
        "b3pvegAgaVDNKaACBpTQzTziiwHmnnBoOKeelFgODTTTfFPHTrQAqU0iI6VJ5RJBHBq4wlLopQb6I6laSlbgClADvNA4NqtvagJg8cU1UJbKjx",
        "jL8kWdQsWmXE+U4lY5MGqjrO9QIUBRFe8czS6VplyRlK0qN8uSDlaQ6UQkDdx708Hv+tBS6VlyMvkQcGcqP3p4H+vPzQEkU2Oe1HIXMkg/6v1r",
        "X0F4MvOp3gLcSAjcYBIMxNYm4VZtlJ3pJEiciscyU4OLKjkSdno1tolvqtyl9wrCkgApmIofGWkotC/sSQhaUoTJ7Gan8N+JNIsmiry3Wktpx5",
        "jgVntxVnxdqLV9bKW8nyUW7ZWte70q7Ad5r5lOcc0VK/0O7ncW0eTPNlt4kYzTyZ5qw863dXzaEBu1S/wXVkpRjEmKtap4fv8ATLRN6pTNxb7U",
        "lZbVBbJ+eRPUV9KsqVRbps4nykrRnJSSODXTM7bcJbdhaltoAQoQkymefig0XS7S5cZSq4UCqN6FtED4JmtLxGbBl9FtYI864CAVobBJQkDCie",
        "mOnJrLJxy/ijbBj4zTktCb/D+QqG0MoBSCkfmUonEdIrS0RRTeBah+/JrFYYadASwo3JX+U7dv1jpXT6fpb9q2yp0SpY3fSlghxX5dkftXDBy5",
        "eP0j0Gxc32yVYg0N9bC6ZKTz0qrpSyLdKTPxWn0r0Yx4o89S+aFSPPdY0vaVeniuL1GzKFHFevaxaIcbJCcx0rg9WsPzGK1lC1aPBbeDLxZwTz",
        "cE1WVg1s3tttWZGOtZ15b/AIZ9bZIUB+VQ6joa5nF1Z7OKfJWU1HNMDiiIwaAGoOkkTV21ErFUUnNaFnEjvNMzm9HceEWwLtslQTkZNep7Ev2+",
        "xQEKFeU+H1BLifmvUtPdDlqgjtmrUNWR4uVOTizkvEGhpQpSkpweMVwWpWBQVYr2q+tU3TRSqvP9b0za4sbeDVRx2c/lN4p36Z5s+ztJxVRSa6",
        "HULMoUcVivNxUyjRpiyqSKihFCaNSYqOoOpMJJG4TxUzdwQ4npFV6U5HtVwyOD0awm4vROq4JJByDUZR6dw4mKdplT6treV9E9/itrT9DuLqwe",
        "SUFKxkBQpynLJ2Kc3LswwT81K28BygYq7e6arSrcedl538o7DvWchOZOB3rPaINRghSJCRFbmiXNraurXdWouEqRCU9j3rkXdSFunYhMnt/eom",
        "9Uu1PJ2u7R1wABW+JJyVjglySZ2iNN/GuF1tnhUkZ471JaeGzcXLaVNH1LAVB4k1BofiZDAgnfAlSp/kK9B8N6rpDz3mtJKN/BUsKz24r0PL4w",
        "xukv4nvZI41DSRwepaGrT7hxnYSyFqHqHMHFUvJQllQ8sqdKgVuH/RHH3ivSfE17pbjwStsvKMpISvbnqDiuRWLUtqbQ2SJJB7n4rzfGwOc1K3",
        "R2eEvkwfGoW/v6OFcaUlwngd6gVzFdJqmkKafJXyn8yf1rGas3HroNbYUowPnpWufx3j9dnjeX4ksL6JF6m+2hpllwpS0OnU9aO6ef1F9p9JPm",
        "kBKo796m/wAAuxYOXKmVBaVbCg/zqdWk3qPLQ2koStAO737E1ios8vSZ1/htxTLaEPveY5/oGa2759pdq4o5QkGYMRXEaLp97Zvm4O6EIn1GJN",
        "ddp6F3Nu4H4SFiFD+tdKWrNYvVI851ZmydfW9bPkZzvGPvWM6pQIQYgdq6XxVYFm52tKaS0nhO4feuZUCFZg/BrDLVhJpibcU2ojoRBFMVSZAi",
        "hKs0uQINY2SH6dhOdwOPiiSAsJSD6j0rQudDftNLav1KSW3cgDJrKBg02muxXZet7hbCthUUImKvpsxeOIS5O4pG1f8Aq+an0i3t79pKbhs7hw",
        "v+9dhZabbIbQC2fQK0jGyHL6Rz7ehhuwUlaZMiAay76zRZsFLYAUT6vYV3lyziQjgcdq5TXFi1bKiwj2zzVNAmcyplJa37spiR3FRqaATO7oCI",
        "96S7tSyYSlI7AVCpalnJ9qws1tfRbNojywoOTPGKBTSC1vQqSJn6UIudqG9v5k89jmoi7C3CnhQP0miynxJ22UrQhRXAJg+1IMI81Te/gwPeq4",
        "cIRt6TJFIOFK9wnBmixXH6NH/DkJTPm9Y4oEWrJU4CvCTHFC7eFbQIOVRIqHzzucE/nUJp2aPh6RdNk0kp9ZyYBikmzRClhZOY4obu6/ZpKTCk",
        "qBAoW3pYWkGYST+lOyqhdUZxwaXvSnFDM1mc4ZMU00IOM0uaACnkUpxFNxSJoAcgQDNL60wNJXOKAHmRSE0JpxQA/SmzSVINWi/a/wCHhvyf2+",
        "6S5PTtFaQipXbqjSEFK7dFYGBTqMmRQjJjvSSqazMyxbytW0p3Ct5rTEG33hWRMJPImudaeUHAmcVpov5AYCoASR9e9er40k40ns9PxpRcavZT",
        "ukpbJ9JJBjIiqxJWCSIFdX/gNvdsJ8vUG1OLSFELPHpGMdZJ+gqreeFfw3oXqDCIJHqEGcdJ4zz7Vj5EVJ3H/gxzpN2jm0piY+aetxzQbVx1Yt",
        "9TYShCtm5xcyQM9v8AzrWF1g1wuzjHo05WAcT1qM/mGaNCkpUCRNOH+7Y497LrWnuuIV6SZyCOuf8Amq90yq3luMjn5rqNF1ZiytVIcbSSqYH0",
        "5rn9XuEurUu3V6ZmIAI+1exmwY44nSPVy4MccbpDh3QlgF9TrYDSAhLSCFbsb9xPPWI6UN69phatzpyXEkbvN3kkyYj+orJbaW44CQVJUczXRW",
        "Hh5x+2UttJKOST+7Xn4sHy3TOTF4s8m10UmrhaEEiDjg8GrL/iK5e/ZM2yUoUorebeG5K5gR8YqrdsLac27SAnGcVUc3+WQn8x965c/iRhOpLo",
        "mfPDJxRY06xXqN8m0CdiHFFbiQZDaJ4H8q7J5TWpas3pybZ5y109HmLYYb3b3IhCccAdzXP+GUNLuEs2anUvuEBxSxJQAOfj+9ep2ugNWti0hh",
        "BQ2oS4f3lHuT1NeV5Lc8nXS1/P3/g7MeOEYxi5bl7/ALHmeoW+r6Wyy8E3CHroqDiHWvQ2em0/FVtOfWkqtkE+e4qHdyp3EdSeteqXNs35RRO9",
        "ZwtK8pKI4/lXEataNWNgtFpYJDK3dxcUj1MqnInkz0rbxZPN+PHf6HZHngk3Db/6/h/k7Lwp4cH4ZL6kg7+VSM11r2mt+WkJyUp2ia5Lw5c6hp",
        "1syhZD425R+8g/1rpmtUVctKO2AE5JHB7V25IvhyRz5ufvoktUlle04itBJkcVntOBa0RyUg1NdWzz+zyndm0Zrqg7gmzwI0skkidxlLgzXNa3",
        "pqUIKkjmtg2N6CkJuRCSSJPWi1RnzGDAkxWsJbpnJ53jxljckto8j1i22KViuaulAAhYCiUwCT+Wu28QteWtSTzXA6oopeEfaujx3HlKMumjDw",
        "ZuqYDbS3322UQVOKCEz3JgVauNE1C2eU2pgr2/vIMg8Z+MiqSXFoWHAShaFAgg8EcGrA1W+3rWbhSlKQUbjyASCQO3ArzJJJtHqonTompzH4J2",
        "ZjpzQ2pKVj2NCdWv3Fla7x5SlGSSrmkwr1yTJmaEZ5OjstCchSc16dor4VbIE5jNeU6KolSYr0vQztbwZANdijcLPKxTcM5vk4rE1bTC+FOASO",
        "tX729XahBQ2F7pNV1ak4psy0kEjjNRGXFnq58KzQpnn2r6dtKjFchfW5bUcV6rqdt+IZU7sEzmK4XV7IbTtSfMCuO4rScOa/E8XA548jhI5FKE",
        "l9CFnahSwFHsCcmtS40GxLgVaaq0pB3HafUUhIkknHSY+1Z1wmFEVTUFJ9QkTie9cT0e3B2jcGgWCU+S7qzTdyFQQrCQCUx7zBMj+xqFGiWi1I",
        "T/AIzbhRVB3JgD6zWPMyVSonqTTDrNLRqb9voNtCV/4tb7oKhBg46RNekeH7Nl6z3F1Lm1EFUQT/evG0DcpIHeuksPFblkpq3bnyUQCZ5960hJ",
        "Lsaq9nQeMBaW9uXlW/nEmAScV586/wCbICEoHQJFdPqGv6e4u4ac89alLO0EegCMSJzn4rndSVYrfSrTkOIa8sbg5zu6n4qZu+iUihZ2Rv33JX",
        "tCTwBKjzwPpknArpNL0bRBbj8ch5K1N+YlT6tiHE90Ecj9ai0XRPxWkvP24T5ylraIKo3IKRInoZzVn/C3k2wb1q5JShpTVo2Bv8ucyIwOOJrS",
        "LVHZjxvTSsqXFtpjmnuu6ZaXFvJ9Dyz6FwYjJxnE94mg8P6w7aFLgyEOBW0ntmtCz0fVi3/h9y4kWcqGFAhIVG6BzJAjoOvNZjdj5LjzTafSlx",
        "X2mjI7SRGScopN6Np3VV3t+u4UqN6yrb2k10GmssXLe/d1gyIg/Nc1aaast+aQQAea0rdFyCAkKATMCuvwskIrjdNns/s7y/jjV02X9Zbtglad",
        "xUREkzB7fSq/hxpty6Au0tKbBlG/80+3WqKjcuK2bFqj0jrXS6L4OdcWi/BKFFBPlnor+1dfk5I8Uo7MvP8AJjOPGOzoH7e28lKkhtABzuPNU1",
        "2bTqglQSpExtBn4qhc6ffNoUy84t3atKgThM9qgQ6/ptwtck7yRCzhMdq81Sj9nkTwTSto7VzS7RFgZSmdnJFef6tqi7K5dQh9valJISFZmtW/",
        "8TLatG0bt24ZivO9ZvkO3a1tJHq5JpynxXZg3b0qItX1E6qQtY2uo+yqyJMzRqcKgQo81HMEiuWUrdlBESJ+9CKRJiJpDiegqQJ13j7jIZW4pT",
        "aeEk0LbyW4UWkq+aiESRS5p2FHWeH78ukBKEIA5hIxXVt6myyzvJJEwI5+a81bvTaW/lMmFHKj/SrKNVdXpz7alncIzWimZ0/R1Oo6stTTi23C",
        "pO05Brk3tWVcJW2+NyD+lVbe9daKhulK0kEGq6yCTHXpSlNsajQlDarBlPQ06MnJjFDwKb4rMseYNEY/Sg4pAyBQA/8AKlImlAiZodp6UAGTSJ",
        "hQNCcGKImQmgB1KKuadtwoUTPKSKjNOAaYABWKJBBE0OATTDB+akApAMnimBp+lMeYoASiZFMo9Kec0tpJmMUAFMJ4pir2pboPzTGgCRsBZndF",
        "MfzUwO0yKckqUaYxlKxHammRTq/NQjtFIQQJEGmAyaU5nml3oAdJgzRoUlKgpR47VEOKdJkRVRlxdlRlTNyyu0NpKwPjPJqC9d896VFW4nJJma",
        "zFvlACU9K09MWq5UkPtgpnkmP1r18M1mdez1MMlllXsq/gVpdUFD0jr7VWWol0qgD2ru7rSrZOnBbK/MUoAkCJgVxt4pKHykNgZ5NZeT48IQuL",
        "pWLyfGhCFxdKyp1yKeYMmllSjTDOOa8z2eWX7W2det3bsOpSGuUk5PxVLyXVNPPtFCksxvlXft3ok7tpSnJPTp9aziYUQDienWulZYTpSXX6+/",
        "s63kjwTr79+ywze3KFgIXGeABXRWXiZ23ZU0hwTtO49/8AiuftLRbywUZBxjpU3+E3rDSrhdq6Wwgq3AYA7n2rswxlhhy46ZeLP5EY9toneum7",
        "5ZdbG1QOU/2qCQEKUelVbSTcJCTkmI710Gl6Sm+uSw8VpSUkqKORFczxzzZLrsXGXkflW/ZreBHfLvrpp9IQpxpBbSvkxMx969Nb1Qfgks5JKA",
        "I6V5H/AIfqFs80hLrK3kqltYJkEH8xHaOal17UvENoyHkX7KGFAEG2kE+5nNeZPws8crk1V9/yNPJx48VKLf3vs9LISGVEmCTnM1zWrv8A4ZpS",
        "FPDY9cpUhBPUEEn7A15srX9XXO7Urog8gumDVk63darcMN6goPAFKNxxCZE47nH2oXjShSxul7Fh8txb5Ps7jTNTRe6w1dpu212reNwXBT7Ee5",
        "61so8UtuXdyGx5jZUB+bEjn6V5+jQt7jgS8gADaIWEFSehIir9rZI0+2uZeCilAwle71e+BXqRglBQf1RGfypSjpU9nqejagi6IUVermulQqQK",
        "8n0XWTauQtKiAOU9K7Oz8Rh5sEEDFTVKj53FncZPl2dRwKo6g8GmlA9qqJ1tO2SQa57xF4hSlO3dhQjBqU/Rv5GdfHaOc8SXAW6ogiTXAXiRcP",
        "gbiklcSc10ms3IdtVL3hJmQOprm1KQqFKSSmPTnPzQ3wZh4uOUdsNNoErCVvb5PG2CRTIsXlqMDaCcdiKdd22CkNIWFiSFEyRRWmppZVtelJ/1",
        "Dg/Irmlb2j3MOODVyJP8JugmUo39wOaBsKbc2LBBHINaY15rZCR6vbINZj94bm53EZFEb9k+Rhgo3FnQ6RchpaYUc4r0rw67uZBPTivH7Z8oWl",
        "UQAea9Q8JXiHmUAmCf1r0lNfEkfNzi1nR3KIKR1iiKQeg+1QB5ttIBWPapE3DSh+aK539nvQkum9kF6wly2WNokjtXmXidk25WCK9QuLhlLKpU",
        "OK8q8bXqPNUhCpnJrXFNxkmed5mJKSmjntL0walfb3Un8O3lZ6KP+mr+uOWjVslp5tKmidqEJER8dvmr2ltO2+npQ4ttQ2pKdgjkTnuZNctrj1",
        "y9q7gZQ4tFulIO1JIE5z8/0rkyVKbaPb8eCx40n7KzOmFa/UCBOBM4q+nQ2Ftyrcg9CDVOy1NpCsjylD9390/2rqtJuLW4BdcClIIjaBImtvGw",
        "PI3y6PQw4MUl0Zmk6PYKQtK2w+oelal4j4rH1rS/8MvNiCVNODcgnke1ddZ2+1LjjTZCFumBBn61qM+H2rsIe1BhDgT+RChVZvH4zpGPkYYJVE",
        "8scJWrceetSMWxeOXENJ/1LMCvTE+ENDS4FCzhQMgFZI+xrl/F/g55tC9QsFqdbTlbMZSO4jmljwxTue/4HnTxzr8TGt9duNEeVbs+XdMEBUjG",
        "SOhq0vxml0AOWBVBmCsGD9qxbVp63s1XCmdyHTtSox0+aa4IuVtpDCWlk5IxIqpYpJ6jSKx55RhSkdFbeIrvUnttqPw+wSZhRUe3xXS+G9BQ5d",
        "pW44l4qTK24g5PHvXC6cyba8HlqBKTyODXp/hJLnmA7cq/Mepojik22+jk8rzcTjGEk+d9+q/ga9/ods0yyyi3WlPOADRWml2jjH7RJaUkdUnN",
        "dS2wFISSTNOq1Scg5iMiseEbTOiDlGXKKOH1LRrNlHmtuAEZJOI960dN1+0t2ENuPTtAEkyTWhqemrgqG1U8g9a5e38PP3F8pKEhIKiZGQK67U",
        "o0ysmeT1R3C1W77BV6VIUJkivMvElw0L5QTcJcJVOJrodQs9U0u1SlLy1Er3EjOO1Yw8MnVLpN8CUyqVt9Af7VMYpbMsmaTXFnLajf/hbv8K8N",
        "yMbe4xVVOhr1JLdwy6EoccLapiUmU/fmus8SeCjdPm5K9iEpG7HauI1u3b3eVbFSEoxunKvmsMqXK/sIO4b7RX1LS39OQ2XiJWSIBBEj/wC6oq",
        "SpIStSSArgkYPeqofWVIS64ooSrOZxXVeHtU/FtJ0x2zbWy2k+SsoyCTkk1n8bfQN0ZzOlv3loh23aUtZn0gTuA6inudLuLaybJYcUVepRSkkJ",
        "HAn9a9Rs9PKkpWplLKYylIwJ5g1DrBTbtnyktOLAwF4BGenXk/eq+Ijl7PKfwdylQCrdwKOAnYZJ4qJKHSsgNrO3CgEnFdBeeJtRBW3dWzJk+r",
        "BE87iCOJn9Kos6wLdN0ba3CfxuH0KPpiSYTGQJPzisWkjRFBVtcJ3Sw5jmUHGJ/lmnSxdeWsptnSCkyfLPTn7VsDxZdISfLt2EkncSQSoqIgqJ",
        "6yMGhT4suG1OOC0Y3rSUlQJ4mQPj+dGgMhNtcbJ/Du4TuPoPHf4qJUhRSoEEYINbI8U3PRhqdxcHqVhZBBPPEE+ngVlXVwLm8dfDfl+YoqKQom",
        "CcnJpMACYpgR0oZJEGnGUxGaAED3p5oRTk4FIAzBpzCV4OKFJjpIoSelABLEKE0p96YklAB4BwaBVMAycwKIGW/cGKBJg+xpcGkA3IFF+5FCoQ",
        "YFKSDtNABSMUUDBPX9KAH1ZHBqXaFCAcHIoGRfvU8mY6Him60gc5ExgUCG5NEkjg0ygEqPaiCZ6imk2xpMJTaknvTlJ3fNWmEhawlZEERzRXDQ",
        "QTkCur4o1R0fGqKSkgiJyM1GKnISoH1QRUEYrmkqZhJUx0D1waIhO0Z5oDIUBPFLk1IhdgaRxnoKRyPegdJCCe9CVsAfMJVIgdqtWlwUPStwlK",
        "RJqPT9QRZKUV2zb4JB9fIiqjjinFLVASFGSEiAK7Mc3Bpo6IZeFNG/8A42q4ZdAUSRkD4rP/ABKriS5lVUGypv8AaAYmDVq1TvdxwRW2TLkzJJ",
        "ms/IyZkothkEKlOCKZAIXNbzHhbVX0hQtFQQDJIGPvUx8H6skz+FEd96f71x/FP6Of4pfRgJQTgYJFQo0y6dUUtMFxSJJgdB1rrbbwdqq1ftLZ",
        "KQADuLgrqdF8J3LLTi9raiUwNpk/Bro8fC9tvR3YPGhkg+bo4rw803avNqfZbUVK2hIB+/xWneXS3rUMFhTKVo2EJQpcgjsPb3robvTX7ZtTX7",
        "QJghKSBkfPMVDZW1w6oqcBQYCUhsRgd+a9Sc/xUP5f+R6HxcIcU/0OCOhG1vkkq9O0OAbSCJ4BrsPDNtbh9SnVzKCn8sc9Peuq/wDw9m6tA+8s",
        "hfPcn5Nc7qGkXGnPo/Bs3Fy6kkjYn0p/vTwwhTSdMMWLHCLjFlHXrGzubxLW5SVOIUQuQkff4rE8WWSU2rbyG2kuEAKS2eEpHJ7mSf0qrqrGrL",
        "fLFzZXJJMBJbIj4orHwTqL8LuVhhJ4STKvr2rn8uaWked5UnklUUcxV610u/cZVet26vJZ9RWrAx/Ou4ufB9mVI/CsNICW9oCiTKuhPejdsmrb",
        "w3dtt+QXC0S6WBCSoDt9K8vpWcnwtdmPpSmrxbrgddTdrbAOxhSwIOMD2nrTaq8zbPXLNt5wW9BcDrZTIiOoxUGh6i1pwC/OaQtSHCVKOZH5QR",
        "9TUmr6hbXvnrD7Li0rQpsidygeQMVvy/Eye4kbVw8GGdqiAArckHJz1+ldxZ6Ne/h23EXKApSQYIIj61xdmDeOJEJTPoSkcJr1nR9EbFuGVoCi",
        "OqpM9vpXM58mRj8aErbRiqsdSCfVcNj3E1lapoV5c2pU3cBx7cISfSI+a9DvdDSq3akJUG0wUnIHxXPXDf4dflxtEwJwCaSZt+7Y3pnmmq6PqG",
        "nJJfT5jZ5eQZE9j2rEICRAECvWXkpcQpC0pUlQhQIkEVw/iHw2u0KrqySpdvypAyW/7j+VEreyZePw3Eo+F7hFtrocVbuvq8hQSlpIJnEnJHSa",
        "6271rTbR1DepWrlmtxO5PnsAyO8ia5jwoz5uoOLQpIfbRKN0woHCgY9iK2v8AtNUv1XdyhO8OlTgDynN8dBIHpP16iqhTjs2x8lBUW0a5p6nEt",
        "2to66pSCtOxkJ3JHUbiJHxWQzYsa14mvnvKU2lpLaVMup2krOM59qsI0VjS9RacaS28+JS2px5Q2pggSIPTHMHtUS2EW3iFs75uHWVOOlJgKVO",
        "MdgP5VUqS0U1KVcvsm1Xw+tLLT1swhG1M7UHKweDHtFaGiWOrWb7s/sSgDad3pX8Vbs2y2nzHDKjxJ4qe4v0Wtst55WxCBJVRGTRz5fCxzlyY7",
        "PiN5Kz54VM5nFajHiJChhwH2Jrl7fW7q4sRdM6aVtqTuBceSBHUxUdv4xYulMsWlsDcuGFIWoJCT89ZraDUnVGOLxIQnuXZ195qRVbb95AJwYm",
        "uMWm21DWihZUpA9cFP5iOh9qsa/q16jTFNvWwQHCmFJdCtse0VjaFqSF6pscHrdTtSo9+YrebjDH+rO+eHFaTOjTbNWtqGWEJSkSYAjJqjpICN",
        "T1GMElqf4a1VwEmYmsp2xCFuruGwWnySETkq2RJHsYNefTe2b1VUaLTDby1ocSgqSfzKbjnjpmtbw5pxQwVOOBwOGY6D4wK4Xwxc3NiLyzvHlu",
        "FhIUlKUKcCcZyB8Yro/Blw/b+Zc3rpfdeA2EEkJM8+3xXTgxSe0XGU5qorv+h3FnobCSo7BG4qiodQs1NuTHp9q0Bfi3KfNBAVEGsfU78rutud",
        "p98V0wjNy2Ecc32V1pn56UTduXTAwae2KHH9ihE1sot2mSn05NEo0iJYXxs43UfCLAWWfL2WzwnaOipnFcpc6K5bPvs/h0rQYO4ciCP6TXqGv6",
        "g1bWK3OiOY6VxP8Ai7F3qTdy8Qpn0jnMif712+JJ5E4yWqPPx+EpZbTMV3SmWLtC7RKygAFS1cZOP0r03wvbtNsB0ACa4zxTcaalTLlsf2Q9JS",
        "lWJq9o/iJLTCW0oV5aCEqKRxNZ58cYx1qx5vFxRyW++z0oXCAYFGh5KuKy7VxtVuHN5Mp681XN+POKRwOoNeZxRhKc4GveKSWDwazrBTbL6lGQ",
        "SMnpRAquNu0yJzSbtlLeUmZijpUbRk32SXrjV4PI2FQOSelFYWbdukJ8sJPtVxq2SgZg1NAiocvSLULdsy9XRbi0Up5MoHNeNeJXtIUXW2G3wo",
        "qkKEQK9U1a/Si4Wh0S1GQePrXlvjVLDa2kot0trUSrzEAbVCuzxIYpZ44skbbMMqk4uSdJHD3DADh8kHYOJ5rS8NXjen3v4p5aiE4DYJyfeqau",
        "auafo97qaHl2TIc8kblgKAP268V3ef4KwQ+XF/wZRbl+LO/V4xQ4pLW4JIRuEccTFcvf+KF6rbOsKOxySUH+lc8t1RUs5kiKs6dpj2qXKm0KCF",
        "pRv3KBg9q8F5m1RccXJ/qZy3XZ3b1E/PNGl0bCrg0eoW1xYXBZuWVNqORPB9x3qpvB6RUU2W1RZBCo96ShJ4qFskfFSqd2eociprYhYFMZiaST",
        "5iSsxz0pgZOODRQBg5H60SynG0RUcnIFOoykUgHjmhp08UwE0AEDFNOZHWnKY60oBx0NACMERQxSHOaJPHzQAkn0xTFW3NJPFMo0ASr2mJwR2q",
        "EGTzUyhKZOO1QHCp6U0AYxB71ID1HPaopiEnINEgwqKTAaZMmnkk/FM56ZoQrgg0wCP5STQpVI+aZw/mjqKBCtoFNIC42/5Yj97v2qR+4kAng1",
        "SCh9Zonl4Sela/K6o2+V0Gs5kHBFImYigKtoE8Up9dYvezJsdRhQJHFIciM5plGVQaGSFAUUIlWYIPcVA8rp061I4oBJI/dqqpRJzzVQXspHQH",
        "XrE3Jd/DuwX1OxtRwW9hH3zQ/g3tYXbrs7N5bLTIZUpQBKiOcj5x2ECsW1Y/E3bTEx5iwme0mvStJs2NPsm7VpZKEkncrMk12eOo8059HR4+OM",
        "5/n0c0fD5YtkB1JSlck96K00kNKOxBCcQe8muruLVtbaSFrgYgmRUpQxYWBcUpCwVBO4CNpP9PevdaxKKcVs95YMMYpxVnWaZZtPJHm+k7RNJ+",
        "3QzcFKBIFVGruGmyj0ykQJnNa2kNpffTvM/NebmkoJ/wDRx5uMbS/4MtZg4G2Dx9Jq/Z6qGUbVNn6YrYvLK2VarKWggp9uaym9LDzKnStKEjqr",
        "iuFZ/wAfy6OWMpcaMvUbh526BbRuSs+lX+k+/eszTm79p5xLtx5iCsjapMHnkGtjUWTp5UlQClIG+R271k6XrH+I3ZSTBCQowPpXr4uOTHaPUh",
        "GE4WbwvlNtBoHEQKpLU9KnmxkHBirVxbMtWgfDkqPvWhYqYRYAKSCpQkms+SguS2Zqorl2cdcouNVfLy1RsIj29qytattUJQ5p90bd1OFIP5Vj",
        "64muydQ0FrKEgAnMCsm81PTGHvw9w+kL4KdpMfMcVzeTJZHfSRx5puU6Rxjlv4gvmU211eeWkr9biDtJT2gV0mnacBam3KNrJChx0iB+kVdcd0",
        "6zQ2+VbkuZQUAr3fEfNXGnEONJcSFAHooQftXP8Sa2c3JejznU/CN3bakLXT/MugWfMkpAzMRPArPVoeqs3abddi+lxXA2yD9eK9TkF0jHTmmf",
        "3BhcFMxgn933rOWBXowcEcfo/hzUG71tt4BtJTuKwdwSeYx1r1bS9QcaZbaeUFBIAJAiuRsbsu3BHkhI6LmSrFTP+I2rS58lDK3ikwtSTAQfep",
        "eKMI29GsF6R3dzfJbZChyoSK4rxI09qqQS8W/LO4bU5JHFSXniFLbLClD0r9I3rCdp7GjfUFN7pwRM/SnGCktsp6Rjt7xboKg7ujPm7dx+1MQX",
        "PSOTV1SEKCVCTGePf+1c8rX7HStQdsrl90w5KiUSUgicGM9Me/YUcFBK3oXy0tmzZ6VaMJdUywhsur3KKR19u1RXemuLAAhQHG4CRVNOuPXHhd",
        "V/bt+WpbpbTBylIP5vmKx9N1o2d4tLr1w42rkqVIPfrg8EVcpQtJCU1Fbdf3NW/fs9EtPNvXdiVHCG05Wa5O+8ZNOPJXbac1vaVLbyxCu2YORB",
        "4msHVdRe1G8W4644pAUfLStZVtHbNU6ltejKWSTZ07Xjq/DqS9bsrR1SmUn71bubq68Tsb7CPKZjfblUL3d+xHauNq9ouoq0vVWLkTsSqHEg8p",
        "PNSknpi+STVNno1taOoa2MvhptQktOMhW0nkcjHOKdGi2rCGCwEtusqKkueWk5PMj+Xaq3hLzr7Tbu5vHlKbFwrynFqiE9c9praTZsja4u7SWl",
        "/k9YG769ar45ejrjODVszb2zeetnk+Yq6fU0pDaSkJSmeTj+ZrN03ws7p10zdXT6VLTlLaBIn3NXfEzb9lqWiuMrUi2NyEOhKolUiJ74mti6ur",
        "VottvPtocUr0JKsk/HNU8aa36Icoykm10StKcjctDeBgKE9IrJ1tvUnmPLZQ24mBJEhQiOPtj61qyuYiorh38Myt5xJ2tpKjAkmK6YJRaddE5I",
        "ucePRyKblaX3XWn3LZ51AS4CVQqMcgj9a6HRf2AYSyl427MAr2gT/YVG34gsbthK/KCfMBB3NyUdlE/0rpmHmHbZJQpK2VCApPBFdGHLgUvwX9",
        "borxMk1Om0/wDv/s33H03Vr6AJSIkfFY71vKhJBSs7ZiYOKqruX7Bn9m8Cgq9E9us1paUgQhVwvctw7kp9qqeNQh+h6uWMI4v0LLOiFzaoOgDM",
        "x0q2uxdYt1FKyuJz2rTbSAgRwKqXt7+HZUgHJECvPjKV6OCLaejhtVRcah59n5S2wtGFq+Z4+lcxbeHLkXDKVrA8wE5TEfNd0lSU3aXrsuLKDK",
        "czNV9bSwu6CGC4grIVvHCTXs4JOJ6WDDjX5Vvs5DV9AVaNoV5nmtuZ2gGU9eelaGgt3dlpbj7TSIU4VblKxH/gpXa1uoW+lLyj/kQeAB1rTsb0",
        "jQjZqRKFzMjNLKlONz3/AILeCEvya2SMeMCWm2WLV19f5nBAED68/SiTq1mu5U1vQhRzsKYUJ9uayF2rQvG7ptsFxtvYJJECpUIO55xRCXHE7Q",
        "RnaIx/Oa8WbiptR6PJy+OraR2/hvVLe9YIQ5uUMSRE1ptPNJvFgKGa4Dw40LFpwJcUopVtCjjoP61fv758KIbbUVLjYoHr2itFFSf8Tz3GUI17",
        "R2zt6y2ASsZqtd6zbMMbysGRgTmvMbnxQ6lMKWQUqIIPSisvErLqzbvMh4ufkPX4rX9147ZlHyHJ0T694gWh1am1AyIIUJBrgNZ1R7UHgp1QhI",
        "hKUiABXXarpKL1aXGSWUrXuUD0THA965288LXQVNu8h1PZXpIrt8TyPB58rSkvb/yU8HkVXaOenNdj4At7hFxdXRbULctbQsjCjM470OlaA1Yo",
        "866CXXz05Sn+5rcXqrem6M644AEIQQI6k8AVfk/tKOW8ONX+v+DeHiygucjzVbqQ7ucmCqSB85r0azftbi3TcW20oWkAEDMDp9K8xy4uTx0rS0",
        "dV7+LSi1dUhorSFSTsk8TXlz8NLFyv/wC/+9D8fNwlVdnUa5o6tcLSG30teUTkpmZj+1ZX/wCAXhTKb1gnsQqry3L+w1i1bShbzlweErUltX+3",
        "Mgd8cVd0e91HUnnn0BYDbm3ynF7UEZwIT0+a4lrR0zjGcraOBvLN7Tr9yzfgONKgwZHzUQz+Y4rsPFbSL/TmtUVbm2W28WpMFS095HSQYrj1BP",
        "8Arn6UM4skeMqFMSkHmpgfTioiEgJKTJFP5hCzBialqyCdBBSqRkimSBMKqNDm0p+etGpZSuePjIqaGOCO9ApaUnmhM9CDQFOJppCJUO7uaKYI",
        "qBIhcd6mOYoa2AZTMqBoQfVTnCeYxUQXxNJKwJiQBFRKXCyDxScV6PrUZVuM/emkBf3BTATEmOar+Wrce1WUNLaSAsjaT34pnElpySJFLopoCF",
        "bUgjj2qMJO4ntVguAlB96iDgQ+ZGCeKBCV6257c1X3AKKehqYghzbGCcigNq4pciIHvTQAlKyiVCIxRItt3J6dKstJ3N5EEYz1okjauRERxRYJ",
        "FVTOxQjinWwtadoHBq8hDbywk+knExV9dh5TBXIJiJH867MeBNJtnXDAmrbMBeFFBHxSSIIqy80EuKcSJE9arKM81zZI8ZUc+SPGVBOI2kdfeh",
        "SDJ3ZzUhIWmPtQbTWZBG8RwKt2Fi0pIfujCD+VJPNVS3udSjuQK0tQtrg7EsJJEBPp6VtHq0awSe2aCGbXZ6Gkx0gVf0t+3srtC3ELLM+tCVxN",
        "Zdkwti2S2tW5fJqc8VtVo1Tp2jduPEekm9NtaOOqaOEqcSBn/wA60tafLejvkECAOeh/vXMW2kNO6sytThDanJUnrPatbw+8dS0280+5VJyQTz",
        "CuPsavHkypNWdMc86dezrbK4//AIq1d3TDaVc+1bGn3DgUFpVtAPPeuXsFr/DM2ixC0hKD87QK6VsBtCUjAAq5fklZmpN7Zsu6m46japU1ELw7",
        "PLOUTO08VnBzPt3NElRIkKTHcVmscXplJk2pFy+DqjtEt7QAOlY+kaQuyu/UhIlk8cnM1t2biHHfKK0lUSUnmKsJs227pCklUrwMyBXpYJRx43",
        "Cj08HFY3Frsw7xtwJiSc8VdF0lDYSSUwK0rqwakytM81jXiQgkCoyy5RTRnlSlFNMD8TvQ+W1SpKSR7GK8/unFtlTZKfxCVT5pSSR7z06H3muv",
        "0q4KtSuGDxsCh94qlqHhL8Rdqft7lCQfyodQVBHxByPniuGUXNq+vZ5eRUpV3WjFXqVxdaem3dW2y0p2HAFRKiCIA68ExxWxoeplkKsLt0kpV+",
        "zcKVAAEflkjn9Mx2qto+n+SpSFMF55pai8CQFLHt/YR781bvUNoa/FrS5bBQ2ot1gTtHJj936e1JQhj/L6X9BQeRpY27/l7Kj1z4lsbz9p+FeQ",
        "SSmSEgifuKn/APyC5US0u3ZDm2drb4JP3rD1DUn9Qe3OKOwfkR0ArJcV+0UfeuzwMn/6OZw4pJK7r/DN/P8ADfgYI5JSuTfX/wBOrttdumtRab",
        "c098latoSOT8fzqhrQVb6o8wRCVneqcD5metN4e1UovGmH4WAT5SlZKCRGPkYrtYYu2x5rSHB2UkGKx8yMcfkrBOPFrapupL+fX6r/ALOHE/lx",
        "Sld3r+ByOnWtzqDTR8pxxG0jcpZmJEED6cz2gGug0i7cNkq1cKFqZQQlSSeBiDOfvVe0S8ylzT/LebQlZKXEubCQOgPUR9qi1TxBbaRpn4wpSp",
        "y4HltNp4SB37x+tZqMY7SNbqNXpFyxu1XVg07vMLQFfpXEeLkBvXEODhxpJJ+4rOt/FN1b2rVqpAeZR+ZDhwoDgYH9aoXmpKu3N/lhvMhKT6R8",
        "CK5pXKNEzmpRpHo/hy1RqHgxFukBo7lgK5zPJ+ZrId8P3VjcsIdUAlRO1bRKiVAY6YzWn4Bv2n9DNsFw824pRSR0MZHetrUrL8cylHmlpSVbkr",
        "SMjpXRjSST90P/AHRSfrZ4ssFK1BUyCQZqW4tzbrQk/vNpXnpImrWuWarHVn2iFBJUVJkHIPzWhqDzl29avI0VLTZCAA4oy+EwB26Yx3rCt0Y0",
        "YChtODI6GmrW1hNsIjTHrF8mdpXKCPtVMWLhMbSkpMKB5Bq4Y5SdIODbpHYaWtSfAluJ/Zi4X5if9Q7fejtL64ctWrZry0Kac3oISSSYxiD8Hv",
        "jmtrw1pDTnhRu1umypDilLjgjOD+lEzZtabevW7ChuV60hxBXIIEzHbpW0vHpty/8AfZ1vHPHT6+/1+v7lDxrc/jvCbVy2CkofQpYIgoMH7ZIo",
        "vCmiJt7VGo3I33T43IKslCTx9TWwvTLS70ty1ebUbd1QUEk5gERP24qyPLSAkQEpEADpRxXPkyIxTlZatrJ67koH5agdbLa1IdSZ4yKs2mrqsk",
        "FASSk/pUL102/+1lXmKPqEYA+a7Wk0/o9KWK4PRzGrNnTJcZAKFiGkDEKjj61Y0QXd0XiFBtIbR5jc43ESRV+/YReWq2y6W8SHE8p96g0x+wsb",
        "Lybe78154qO5wGVrjr2HEVxRxNzuK0c37zL8I1tf4a/ubhumfJYYfQklaoCQZMCtZt1lpQOSYgTxXkWh6tqN14iYdC1OuOOQpJ429fiBXo67xD",
        "SfUea2nmi41E6MuVOPFG1ceIrTT0pbed8tSklSQRgxWSrWU34S6glTaxKVkAD4+a5zxSi8ds2tQS4wba3kltSfUQT396wdHv2bbWAHEKabcENB",
        "apSEkYPHPFPDwbpkYYxdJs9FbdZWsJc/MTgzxVi9YZUtCGFbt1c5bFxDLa1zJnJM9a6fTUNC1/EOLBUOldbXBHoqPCBO1Y2LNmsvJSQEkmetc8",
        "9bOvMF3dJMlsAAY6Cj8S6qEWPlW6pLqwmB25NYbevXf45tIeaLRThmMwPpgx81yZMijB8mck5tQpvb+/8A3sRcuivYG9yuIFT/AIW4lKVutJWr",
        "hO7J+KvjUUK1RVklkEgBRWlaTjuRzWWPLvPGTylJCvwTKQmeEqP/ANmuLgl+pyfI5X6o1LNK2UFC8Kniao379um9UpblylxIAHl5SMVrhtMSTm",
        "hQdwOCM9RW60cstnn/AIjti1tvWEqFtcKIIVylY5+/P3rO0dh51NzdLWA3ZI8ySSJV0H6V6TqFkzf2bls+mW3BB7j3HvXE6vYjQNAfs0veaq5f",
        "EriDtAmD9v1rXLnk8cYR/wBzaX8n3/SzmeFKTl67JdM8U27yk2tw4tanJgqRHP7p9/etk3TXevNCjIUkkEcEVac1bUnGvKVdq2gRgAE/XmsZ/s",
        "xwf+n7OrH5qS/JHWajr1nbBSS8C4B+UZP/ABXL6hqtxeWgYdWlSHHPMTBnbyIqfRNKtX7S71DUSv8ADW4gJQYK1H/z9azXloeeW622GkT6UDO0",
        "dvetfEjFTniStqrf17pf3Ms+aU0m9IhjoK7Lwqi1uNLctloQpQcPmJUPzA8GsHQdNGo3p81JUy2JUJiT0FdhpmktWbS0MAhKllWeRXD+1v2jjx",
        "T+L67K8XFJvn6NG1061tVeYxboC4/NJn6E0y9MtlqUspcZKiSoNPKSFfIBih8p5GPMIHvSS2+r8ylRXn/v2FY1O+/+Tu4u6MPxrcM2+l29m2AC",
        "VhQQnokAj+tcO4ppQBSgg9a73V/Dh1a+bWl1LICIWqJKj0rkNa0p/SLwW7+1YI3IWnhQp4fLxZnUXv6OLPCSk5NaM4U0SaMJCyM0MEEjoK6zmH",
        "zu4kClu6pkfrQkxwSPmkSZzRQBbyTmP5U+7HNDuwcT80irptFFDJCuf9P3p9xmdw+lRBRxgfaiBWPilQWSlQIqHringxzyaaYyKEqEOPUkg80k",
        "Nk5JgUOZMUSVKUIwaANZV0Fnb5SYIqNTiQ2WlITxgzVQk7qfgn5opHdS+jRs7ELbD24qPQRxTCxIcWtaQSVY9qs6Y8nyC1JkEmParK57VLQnjj",
        "WjJNud5VODQ+V6tsZ9qtoWCtxsmNqpEjvTm2LglOO1KjL476KCj5TsLSINGofvoP0FWBb7yUmd46dxUSbdLTLhC5InHaiieDRE3cKSvckbSD9q",
        "0Xb7zEJRu/diR371jocBUT1/rUq3UloEYVNdMPIcVTNIZ3FbCcekOBQn3qoqFcVKpZKP9pyaiSOe1Yzm5O2Yzm5PYfp8snhQpkncQSPmhUTtIq",
        "azG50IUmQaMcOcuIY4c5cQmW1LuEbUlRmQAOa3QDt3gYFW9PtW7NtVyhCVqSn0gKyCf1obVYumbppWxt5RSpLc++Y+hNev+48I97PVl4agkr2F",
        "bWDlyUqbUBEqkgngjH61Na6aV3T7arlgLbIlIhZXgzGav69YON6O2iwK/Qs+aEGCpJGcdRIFcfbaO8p6Wgor3SOkT3NcvCbb4xMY4JT3FHQXdm",
        "bbV2VJQUpcUXBPTNS2NrbWITcJdTJltQGYzis3X/EzAvbZDX/ulW6NriwqAVYmO/H61zy9XecU6qNu5W5IBwPauzDnx44uMuy8fkYsWmtnpun2",
        "6jel7ASYVzzitd1ewBQIKu3asfwfr9nf6G5bJbSm8ATKCR+UDlP1rUeDKFBDat8IAUQZ9XX+defLOsifH0ZtqT10RuXClkIwAR9TVa91VjSmkO",
        "XKlQtW1ISJJPNY954Y/EeJBqf4lbbR2rCGyZ3DnPQVtPKYdcS0+0haTlO4AgGqx1dyKgvs1fDyU3jTN2XlOJUDsKwJBngxWxqCzZsn1CQMVh2V",
        "yizZShvahIyABEVV1fUnbm3KkEmOB3r0FOMpJ3o7/li6d9Flm+cXdLKlkgDH1qO6d3A1m6a5uY82T6uh6U+oXZYt1LSNxHSawz5uUuKMcudz7K",
        "Hh/Ufxfii+bS4C0lkBA+CJP6muoWrahRngE15FpWqO6VrKH0vBkFRQ4st79o6mJzWsjxX4ovrO5uLdphdszIccDQG0R2J7Vywya2eV8lnX3GnN",
        "uf8A8iFOL3JS4WUkwowMiDzVLVLRa0XAQlxpsgH1gyYE8kn7VyNv4u1/8IQxdIItxCgWU+lAgAk/pXR+EdV1PWmbh7UFhbaVBLZCABMeoY+RUZ",
        "f9XG4J02a4MqhkUl6MKqSvzHPWvT0WdsvlhqB/sFRG1tkrj8O0D/8A1iur9lZP3CUpNXf8jr/avkLz4xilVHmzSy26lxPKSCK7FzxEm3CRbFDh",
        "UJVPArcLTITtDSIjgJFc54gYNve2r1uy0srQtHkFIHmKxB+lV+080fMyY8qVOF/1PHWHLixyjCXdegNS8XIa0/zFMn8Qj8hC4BJEHA+9cLqesX",
        "mrraVdrCvJRsQAIEd/mobpNx5y/NSoKSSlSSZ2kGCPvVeuLm2tihzUam7Y527BAO6TJnEVJ+Hc8jzoBSexz24+aijE1cYdNuS09vmAWxPpBPX2",
        "walFA2GpXmlXHn2bymXACJAB/Q1t2XifxPqNym2trouOKGEhpH9qwLtryrhSd+8nJMRmrvhu4/Da/ZrPBcCT9apNp1ZSbujoL7QNavXLO51i5Y",
        "lagyoBIKmwriYgcmgu7LXbFDVsbVdy2wvc28wN0kdT1Fdk4hLg8so3hRAj+tG/c21rCnnkNJOCpSoHxXRxS9nV8Ka7OJb8P6tr14l7UGF2rAIk",
        "EQpXwOnzWsjw07ca+6hhIQICgDkHAxmr58a6DbueUX3XTMFTbZIH1rSs/EehvvJ8u/ZS64dqUkwT2rXDNQdmmFxg3ZsruLDSNIaauFC3KUAKn+",
        "9YFz4i0Ja0j/FLdCkqHq5MduK3bhLd6wWbhtLjcQUqEiuI8R+C7Vm2Xd2CVAJVuW2VSAnqR9hire1S7NMkrXGO2aZ8ReH2rTyUaoydqTG2ZJ57",
        "VLZXSL20aea/K4kEVw+o2jbDgToPmBX4RX4mVDKY9fPStfwRf7rN22cVPlQtPsDz+v8AOuLyFKElFmUHLHkcGdQryN5l5O5IKSN4x8imTsSja2",
        "sK2jPqmsnUrO0cS/fIfg7SVDkDuR14mp7Ni2sUrQ075i3IJJjIHGB81neqs0Up3TRc3ICVLn2M8Vkvakp25FhY21upxXpLiRAbVzz7c1duWyvT",
        "1KLqgD06c1mpUpDqWmkJS6y4hXH5gTH3In61pDL8SftsyywlKXdUa3h7w7baOyl0tzeFJStwqnr07dK1HUpKgCAfmpiQTA6VRfeSm6Cd0QmeaI",
        "6Ljtlhxtq5tVW1whLjRgbTwa5bxB4Yvb3VzdWpbLTu0KBVBRAg/SBWzcPoSkOE5jgmI+lXba5Fwwlf/hq5V6Ll+O4gFDjKWLdPrbZG0FXIEde9",
        "QPaktham5IT0q5cLSuBFVtZtlOaa4thCVPNp3I3YGM1u8s9tM0j5UlTZlhb2pXTqG0larVkubf8AUo9PmKwUIdXcoaWFKdSqVDq2OpMxETxXUe",
        "GG/IsS+6hxLtyQpZWM4ED+/wBal1Msq1douB0hbW2Wkkk5z0PHNZLf5Ps5vJl8v4voxLQOWd/b3bjb6QHD5klK4Bnkj56AzntV3R3dt9qd64Ff",
        "t7iEY5SOD8VaukG7a3uPoedZCoUymEoT13T1I6Vn6TdlzSGXXcEI/QVhOsdcUaY7yJ8nZ0KdQYIJU5tgT6sVxZ/9SnEOKT/hqFpCiAQ6RI+1ae",
        "q3TVvpT7jqtstkATBJI4FeZnie9L5ZMwzpY6o74f8AqWyoQvTFj4dB/pWb4i1VOr21vcoQptDhKghRkiBFclWkxcl61aZIgNAj5mtvHUsnkQ/R",
        "3/RnLLJ/pyv/ANtG94fsrBvSLrU7xgP+USAlWYAA/UzUWvWVj/htpqtk0WEPnapvp1/tReHb1pC3dMu0zb3mM4hXH6/2rK1aye028csnFqUhPq",
        "RJwR0MUQx5F+0ZcptO7S9ONVVfoynKLwKlrr9Uy9qDn4bwpY2qDBuFlxfv/wCYrP0uwGoOrQp0tpQASQJ61Nq69zVg3P5Gf7Ueiehl9UxuhIP0",
        "qPkli8OWWDqUpP8Aq/8ABfxqWZQfSX9jrtE0xuxsUJQghSwFKJ6kitdhkoTmsrQtes7+zaQt5DdylIStCjBJHUd61/OQUyn1CJkV4+Tw8MpPJl",
        "k3f2zthL8VxJIApimaqru9zW9lJXAkGDHt8/Sakbu21q2BaVKABO2Y/WuhLx3FwVUFux0NlLhUczXHePgPNsldwsfqK7aQRXD+PLhl59i2bILj",
        "IJXHSYgfpXLj8COLOssHr6M88rxtM5LbAn3pzt8xWQQRTGcJ7YpnJnP8q9E84YyDBpRBovzo9xSJIiOgimOhgZ6UJJmjBIB+KE5VQhDZokwVZz",
        "TJEyPakUndFMCRcFIgj6UMCJ5okt+kicmkQQgCM9akBhO2QOetElKts4oFQnak9BRIBgg5EjFDAnP5qR5P3pKyoUl8JPcUzvNDTCTcR/tNa5KQ",
        "I/pWNpqwl+TxsNaJek4iRUstFW5X5V+hQAIcTtUDiastXLZIacOf3TGT7H3qjqSitDayIgkTUTsXLAeCv2iR6veKn2YOTjJ0aF0sKSFtrCXG+I",
        "GCKoC5QbhYWDtWMietRIuPMR5ZV6uiiaqvKI9VHbMpzvZO8lsHa2mBUCxsMEyCOaNDgU3M5JzQPQUg/ShdmTCSqB6uDQLO1ftSbG5EdaS/V6af",
        "sQ+8bgrEVYatr64WHLe3LiYP5RPHNVCjbG2SK6HRXixpKrjYoBp5W5Q42lIB+uQa2xScZWmaQburJ9ObvmFpSbRzeVbYDeR3p7zTNZvAS3aOhQ",
        "PBAGfaul0vUEuXDCVbwXeEAJ9GJG7M/WugCBvHxXrvyE0empxcTz20sPGDABWy6tDZ3hK3U5jEcz9KuNao7eMq0t1lIulq27QmNvz1Nd0603+F",
        "Cw6N5MFMcCvKrC8UfHaVKUYXeFOe0kAVnHJ8OpbsXN+PSbuzYV/6fF9QX+ITn8wB25+xqW28DWdtesJvGy426SkQ+eQCRI2jmK7UAVT1BULteJ",
        "FwgjHeQf51yzqUuRzSjFu0jzXVXDa644q2/YFO3aEenaYgxHuDW/Y69eOt2qbdKrl0uhLqYk7Y5xxHeuf8Uo/D+KbpJ/KVBQHsRP8AMmuu8Css",
        "J0p54bfMW8Qo9YAED9TXLFPnRljtzo1C+/s/yVe4I4rPXc2yNXSHFOEN24UU/wC5Sv7JroV7SIED4rIFm21d3b75ClXSxgDCEpEAfzP1rp4qPR",
        "1bJUvJuty2wQiO1QXBdYsvxBBLaPz+yep+nNarDbbTYSyPT7U9wW/JUlYG0ggg9RVyVopnK2+vIYukWxRKXtykKB4jNZzF4biwffbfWtCnVSpf",
        "JBOBHTFZmuldmtDElLtqshCuqkEek/bH0obYr0W+bJSFsPMpcUifzYyR7jmsoyXKzjlkd0zPukMo1JSHVqDQeO5SRJAqK3WQ45bi5Uyy6PXkwq",
        "BIBHz/ADrqtGcQvxPdlvapp5kODEg8ER+tU33kWF3q9muAHEFTUgYnMD6H9KwemyeGrswrdttaVy8tondvIEgpwQPmZ+1dl4Tc03SbJhz8fve1",
        "BSU+SDO1QMcdOetCwgL8LoV5qkfsOkRIBAn2mPrFa2iJtnrRi5RbsocVG8pbAO4GD+tOMqNIY6fYfiC41izdtnNOu2W21qKFtvBIQTEySfYGhu",
        "/GmkqsFJYv2kXhRtSfKUpCFxzMce9a13ZovmlsPtJdaPKFpkVUToVk3b+QnT7fy5naWwc966EmNrejO8Ki+cdvH7vVBfokJSUKKkTzI+9ad/Z2",
        "9+8yl9JJZJWhSVFJSe4IpWTQbBYSlLQaOENpABHxUequu2jT9y2mShpUH3pNaGqo8x1HyBcuoZBCA4sJBVJAnEnrUdlYO36nUspKlNtlcAZMdK",
        "jeO5U5kmtPQlPaXrjP4hDrQVKFgDPHb7e9c8Tmik5bNjQfD1pq+mIeWtbZQvatHlxMZwSczOT7RVDVmXL7VnLBNopoWwKW1BGYGZUe0f0ruW3n",
        "VtJ2DcOhiZqjrF2bexfdXulLZ2oAmTEfQVrWjteKPGrPOmWGnLZ9xdwlDjYBSggyvMGgtnfIuWnhy2sL+xmpGbG6uGlrZZWtKE71bRPpHWoBgV",
        "mcJ6dpGqo1HTRcttqQsqMoEmIJ61g+MNVuPPYbaI8tTCkqBE8nJ+areFr0hH4LeoNKlTqd8Ap9vfpj+lbF7Y/4nb2jpi4U1cJ3gJCYRMKHc981",
        "unyidym5Yr9/Zx6NPdVYOXoSC03CVq/0qMQD9/0q3orGo6klWm2LaYWretZxtHuegrtLS1tbXSbnT1MBxSFbHdyf8wp/Ko/SDWjpOj2+mF+4aT",
        "BebbSP9qUp4+9NRvsx4uFNMt2V7b2rdvYXF21+JCEp2leVGOc5PFWrx9DFupxRkDJHt1ryC7vV3t/d3pcV5iHS42sHKROPtAr0mxuhquiNPqIU",
        "p9n1x3Ig03P6Lj+RzL/hppV/dJuHnnFqVKSFBMpIqexsGdLunWW2wiUEEyTIieTWjbX/AJtnbFaR5sFtajyFJwR9Ymsp/VBe62uzYQJaRClz9/",
        "tNZ5ZwaWqpHpeNPByVxq1V/qVbloqS6ieUqEnE4NTaLuFqi8UCQU7ftz/Ktd3R3BLls6gyIIV1PWuf0RZVpt6yXdv4dRVHcHH8xXI88JJOL/id",
        "WbyYSzKN6ao6rUgVaQ+lvKvLJSJjMTQ6bpC1vp1J1ag4psDyug6595qTRT+Ltgq4SELaw42oiQfcdu3etJ10WV20VGGbhWw/7V9Pvx8xXXCKcb",
        "Z4uSfpDtvbXNh7ZrN1drc+lSllLIHqKZmZxwK1nEp8wqH5q57xK6LQ275eU0SYlIkmMx9qbVMcHY9wwgtvKWvalmATzB5/qKuaYoptEJcgSndI",
        "OKxk3FyhlTrTrTf4xQVu5URkj6xAqXQn/OunLUlI/DqI3JVO4HI+00VtIuSpWzocLdSlPUir60gtke1VUhq2R5q1AkED4BIFWFuJ2GSAAK0jZj",
        "JrpGai9t2HlIffQ2d0DzDtBPOCeauOBu6YHkFpxQUkj1Y5HUV5Zrj1w7qbmqEG605N4Uo3keWpQAkQD1A561QuH0HUxdN2i7W1WsKS02SPQDmD",
        "396h5NmPM9fTZueTchxStz5VgqkCRAjFcPqepXtjaN2jrDVs4ElIbJ3KUJ/NHQdu9Yz+u3dvdXbujO3iLFSfKBeWVlIPWf3T2qo5cIfcDxecff",
        "WErdecJJ3QZT7jjNZZJJor5mlSOiudKVrOlt6jd3bqXfKKg2kDYnngVzNpYtPvBt90tJDgQpQExM5+4rr7xSmPBiHQoDfbgJznJri23FJXvTyk",
        "hVRLVE5WrTOhd8DqDRU1fJWo/lCkQPvNY79g5pt05buuBSkEZTwcTj711FjrbFxdJ0+3WFhaJQRMoJiU+8CY+1X7vw/p98+p+4aX5hABIWRwK6",
        "cOWGKXNouWBZVUDnbVCNU0dlk3zLNzbOQlCjt9M9+vNB4puQ7fso8xDpbagrSZBzV1/wAMWHkuhK3kuNrKZ3AjuMR2IretbBj/AA1i3dbQ6lts",
        "J9aQZrmjKOPOsqbaTbS+r72arDOUHF663/A8/tm7jUHy2k7vKaUrPRIE0m71TVophKclRz7GvQLfSbC1W44xbJQXU7FxMEdq87fbSh5aeAlRH6",
        "1plzxyQ4JauzHJjnhqV7ZEhRMzXqOiQjRbJMH/ACU9PauW8N+EV3RTd6ilTdvyho4U589h/OuzedZsLVTqxsZaTnamQkfA6V4f7TxznCKgm/4G",
        "vjRcbkzlinUtGfcs2DubcdUplJeUkrTBwkfJHHUdjWzolg7Y6eTdLK7l5XmOqUZMxgT7CnT4n0RyD+OZnpukfzFXmLy1vWyu1eQ8kGCUGQDXm5",
        "suacFGUK+3XZ1R43pnDeJda1G31i4tre7daaSQAlJjoKwUqUrcpRJUTJJM5rq/F3h1wlzVLYKWFZeR1T/uHt3rkEKya+ixJrFFP6R5mblzdjDM",
        "dDNMsyPg05QSuU96JaQDP7qv51qZEbZzSUeaYkJEDmalTC0ycRTf2MjGJBn6U4H7w6inSlKsBXyadAPlqScUMGAiZxUiUk/NC2mQc5qVMgEiJo",
        "9lKPsv22g6vdMIfY064daWJStKJBpXWharZsquLjT7hppMblrRAFdXYLNvpVsEf4WhDjRUz+KKQ4sbDBM93MfAp9cQ5/h18083pwSx/mi3CfMb",
        "lKdpjkeuQfY0Co4BwTSCiEYwan2yIMVA62sEKHB7dKT+huLqydRhU+9OsgoHsagKzSClERFB18kaWmgLuUg8Qf5VrLbaAisXT1Fu4SVjGetav4",
        "hs5IiKTZSaXZBqTYNkpSf3IIrIYfKVEdFYNaryw6COQapvJSEEARU2jmytOVoC6aRG5ED271C7GxI9oqXbDe1RKh/KolJUU9hQZPZA0ShZnipA",
        "oKO0iogCQQelOmSR06VTRJKE7SSB6aaP3jTLJDfv1pA4SCOaQEoCtp7e1aGmam3atP2twn9lcCCoJ3FODmPrVBJgH3qMlW/08iiLaZSdHa+GtQ",
        "8y02quDLBhYBSCpPQjqR/WK7dJwCK8U855ELYcW2rugxVqz1jVWX96dWeZIHLi1KB9ozXRDJqmaxy0qO88TeJP8P0tRtFBTrwhlwZHMKPyI496",
        "83ZvXWdRTfCC4l0O/WZqS6u3rx1Sn7svFaio4IEnkxwKqpTBIPSlKbb2RObkzrvCXim7avls376nbVwyVrUP2RJ5k9PatrX/ABXpjdpLD7dy62",
        "8hTaW1TxBJnp2rzQGFAkTB4qZ51dwveojsAOg6Cjm0hrI0qLGr6i5q+oPXq0BBcIhIMwAIFLTL123vrdSLhxlIWAsoVGJzVZCdySDirej2LV7r",
        "dpaPL/ZuOAKPGKhbZCbbPR3X7m28POX106nelJUCjqJ9P9Kq6Qu/d0lq6vwpS3JkFMKjgYrfvLds2qGlpHltuIJSRiAcD+VK5RtdSZ9M11pb2z",
        "s3d2Rsh1DQGzaD+Way3rl78b5T0IUkSUTPwfit1t5HmeSuA5Egf6h3FYPjK0UmwTqls4EXFmevC0EgFJ+sGlNNx0Dmzl/GBtHFthLifxLZ2qSO",
        "YOc/+dazL+8S5a2qsF1oBWcz0Ij6Crer39tqekpfCEpuGiAoH8wmce/esLcCgEjHWubm0c03vRp6FqDVrrjb0FtpZKIJnYFf0mrnipsDUm3gMO",
        "NwfkH/AOqxEshx9pIOxKjBUeBWrq10L3RrZ0lPmMq2qE54jj6Couxp3BovNKTdeDHEtPbXLZPqz78fURW54KZfNo5cOSbde1bRUZO8iFfYiuAs",
        "37hDymmFT+IHlqTyFA/8161ZMN6fYtWjQhDCAPk9T95rXHG3ZcJcmiTUr1dhpjr7SZcKglJids9awdO19bN063eXjzqSCZKcRH7vYjHzNQ67qD",
        "q9OfUhR/8AbPAqTOFJUCk/YkGsW0Q8l9jcFtSC7vUiAYE4nk+/FaVKU6uktjlKS/27bdG/Z6jcF1y4Sl1biRvUFEq81rrGPzAZxyBW6tTF1bhQ",
        "KXWXkyCMgg1zjrSLJLNwh5ThaRvLwdKi2O6swZ7xJiKdOrW+mX6m0OA2L7hEdGHCAT/+pmfaq3Crdjcld1SMdjREaT4nbNy2HLQXAQ0VHqUyn5",
        "iulv7LTL+6aTdp2uXC4SpKtqtwBII98VR8Ty7oq30YXbLS4Pof+azb9F5fa1bXdqkK8plt9lIVykn1fEyftQ6haJWtUdjaNko8rzAVtQlcjJ9/",
        "rzWX4wtWFaE8pbi/QQUpTACjIif1obvUDb3LLzSQtZBJSMbm/wDwgj61leKtRL1klCPyOLSQQcEcilKlFmkp/i0bngv8C5oaPJSgvAbH+89Afa",
        "K43xfoH+C6jvZQfwlwSps/6T1T/wCdKs+CNSXZ6wq3VPk3J2z0CgMf1Fdp4psk6j4euW4BWhPmIPZQz/cfWkvzgZ1ygeTNqDadwUUuIIIHQ1et",
        "bp0PFTandx9X7MnH2rNPY1cYV5ShsUciCQea5ZFYJu0vRuJ8S6g0rG5KjG7zMmO2aV34m1YpK27lzYRlAOPpHFU0vC5b/D3J3JP5VHKkH2Pb2q",
        "oQplaVIVuQTg1MZSfTO3JFJU+ygl5SVLIj1gg16B4aaubDTbFFwdouFKUlHZO0kT/OuKaaZOrMIXCW1OJ35xE5rsXtYRfazZNMgBpt1xIXuwr0",
        "xj26V0RdI4cdxbtlK/v02OsXrBcAaW4HEf7FkZP/AJ7VkaY4Wrl1wn8yglKzjdn+tK7v2F+JFXDjaXGfOIIWJBTx/wA1ssJAu7zSnliHWUi2K+",
        "SkSQJ7gH9Kht7SNMGVwycl6sd3WXlIVaKIDcyjvHafbisS1Q83duLVKEKnE/mE4rUvWUvFxpK/WzBQtXPHX7VoeG22bm1Lm1BJX6twnb2H/neq",
        "UFCKjFHozSi4811tV/70aejag0rw7drKki5QkqdbJ9YgxJ9u1dFdt+cydm3ekhaNwxuHE+1cNeag1Z3mu2XpBetgpBA4UAJH9fpXXN3Yetm1pP",
        "5kA/pW+J2qPKk7kys1qiLwuKa9JbWEqSeUmAYPuMj6VneKVIc0obwFLUsNonoVYn7TWfcag1Y+LXUPEtM3KUKKgYAXtiT8/wBqtXOy+1ixtyZb",
        "aaNyv5OE/wBamU7Kj0J+8YTaMNpaSs7ghCY45+3FVNO26V4hUylZLV61uBJ/fSc/1qnpTqLvxEC25vR5z3lt9AkJwfrNaF7p5e1qxSi5SylIU5",
        "aqUJ3GRuQfj/jpUqe7Kb5o19TvSvS7jYoR5SoUDiQJH6iuf8Q6+9e6PZ3Fq5saW5LhSqFJWBO0/wA6r37a9O1e5tChSGXgSgE+k4JBrmFKUE+W",
        "lZ2kbiOk1WSetezLN+Lo6hfhi0ct0bH7gFz1BJWCkKI54qvply8z5jKdQTbKbact0puWwoBKjJIPef6VpW10SyyVEHaUJwfbP865fU7hYvnwFQ",
        "POWZHvg1zKTvRrlUIJSSNdrw3epsXLVnVUfhXyla0BJhZHB/WsvUUqt757zChzIkto2pBgRjpxW/oupoc09pO/LSQlc9IrGuALrSby8cVCnLpO",
        "2eTz/ehtvTJyQhxTiZ795dXIQ288tTbSdraCcJHxRrtLZFsl9u/bccgEtbSD8VXUdpAmYpgjaokiR0pqX2cg6Hl29wl1swtJkHsa9Qt1rXbNKW",
        "vetSElSu5jNeVuc16ToxQ5otmUq3fskifepl0ju8L/AHNEWoHyr8D924b/AP8ASf8Ag/pWk0R+HR8Vma8kotE3CclhYc+nB/QmtJkj8OiOIFQd",
        "sf8Ac0ET6Kw9D8NttP8A4zUAl14kqQ1ylGeT3NbLphlUUDb3kMLdVwgAn461UTPNFNps1QcSaytc1+00dghz9o8oehkcn57Cs3xH4pRpyTbWhD",
        "lweTylHz3PtXCXDzty8p99xS3F5UpRkk1ZyZMyjpdjOrD1ytwNoQFqJ2Jwkew9q9O8OahZXuloFm0lgNDatkfuH+s968wbyoVbsdQu9KeTc2yy",
        "CDCgeFDsaL2c+PJxez1ogEQRIrgvFfhs2S139m3/AO3VlaE//Ge/x/Kus0XV2NYsk3DRhQwtBOUmtBaEuIKFgFJEEHrTOyUVkiePtEFJ4nvTJG",
        "SIlJz9a3vEnh46Q+bm3E2jpjb1Qe3xXPpc24PHeoaOCUXF0wFIlyJipG5GBx1pOCcjmkE7GyvM9qfaEAqW1460aVElJmRx8VGtW9INOyrO09ab",
        "6CwlEJdgcRUiDA4oXEyoGJpkuFDnAO0yJpJ6KTOg/wAV012ysm77Sbl1do2GkuIuNgV6ieNvvUN5rwubjWHRb7f8T243T5cKB+vFBbXqL1txT5",
        "S15QlKBnce9ZanUucJAPYVEZttpro1yQUYqSfYjzNOmZ6R1qIuU+/aT7j71bIjKuyQbp/y4ogHJ/IKlkf6vsKW7sVUHVQzfmBYkgDvUwdJwogH",
        "9DUJJ9/vTJXngVMjHK6ZOST+8D8VCtYKfcGmUuVeg9O1QpUSpQJmpowZYbdScUJWFJIzzxVVRKcxUjahhUfSnQrGUYMHPxTbSlAB5og2qd+6KS",
        "lSZ5pgDPqM1KShaJI9QGKjUARIGKjCyFEUVYE24ASZ9qSQfNJjEUCU7xM8VOk8gUnoCDdtcIPXpUbs7yDVlbI/NHOeaAgFWaaYFWCMirH529w5",
        "61MpolOOelRpaU0DuMg03JMCDyys4qTySEQSJ5okkbwmYFSD88ng0OTAgCoVB5re8Hoa/wDyFtbyUqT5S8KyCYishSUk/lEmjsrl6zu0XDCgFI",
        "znINOMkpJjjqSbO91PVnLFAtfM3sr/ACKmVoggwr296u3+psi2K3QXG94GBMHdAP3ivNri5un7p25W5CnRCtuARxH6VPaavd2LiSYdZCiotK4P",
        "9q6FmjbOj5VvR32svptbppTjikNhAKlp5a9W3ePgkT7E0zmoJu7O807UQj8SGVEgfkeTGFp/t0rknfEybjYLhha0BDrShuElC4gT3BFZzurPPa",
        "YzaLSCthRLb8neBHFDyrZLyKzOWAtII+9PtBaiiTtKYIilgJIEkVy2c5KhA8qAZMYmonwdsEZ60mHQkwaNxUq+c0bTH6L3hO1cuNeZWlsLDEuk",
        "HrHH6mvUWbYXDQWhz0q5kZnqDXGeH2LbTNLZvZm9vioNdRj9ztmP1rtGr5leli+ZI2LbDgP9/euyCqJvDSKFz4YbcYvEi4X/AO5QUkbEkDtwJq",
        "Gy8MLNhbIur3zFsJ/ZqbSIHYyecRXRhQnms9bjlheEoSXLN0nftz+HX3j/AEnr2PzV9Oy292yg74WtLhlbLy3FocXvWBCJP0rK1nRWE6fqVuyV",
        "qVbht9KVrKpEZH6EV2DisYOIrmNRuAx4kQlZ9FzaFJHcpV/YmiUbQn9GboGrN2rjWmahtdtn0A2zyhMg8JP1x7GrdhdJd8UaoppIShltDKAkQB",
        "B/uDXNoYS4m80Z1YS5bLU7auHpGSPgiDVvwheIRfPIcXLrwChu/eiZ+uaxi3aTJjJ2kze0e2WvxPcougYZZCrZKhylSpJHsDird34fs7i5NpdW",
        "6l2qpdZKVFPlq/eTjpmR9az/ABJeq09/T9TaP7RlwoIGNyCJI/SuiauU3dul5lYUlxIKFdINaJW2jVVtHOajZWXh/R7k2Q9TZC/WZO792rzmrt",
        "3aNNZbMm8cSoj/AGp9Sv1AFcXr2rvXLNyw/tD67n1pTwAhIH6maraZrb1i9bvKbLybdCkNomI3dajmlpdGbyLora3Z/gNXuGAPSlZKf+05H6Go",
        "iNoBHzVvW9Tb1Z5q5SyW3EthtYOQY4M1SQrc57EVhPvRnaSdFgLnio1LLVy6kCACSB0E1GFbFwDj+VMVeY44o5KqiKo3y5+cU/YxQTk5JOanXc",
        "uKtmW4CTbghKk8mTNQIKkp96MAflptnJY9oGF3babk/slGFGYj3mti+Qm51Vhlq4CoYCWXQuciSJI+1YDuFR2qRsbU4POab6KUqVGo3dO3F0W3",
        "ElKnAEu+0EzWki6Vpl7+MTP4Z0hFwlI47GubZcdQswtQV/qqdV/ellTJd/ZrwoBIz81fNVs7l5cXialfL0zT1ZlrUF398y6NzLuc4WgpER+tbd",
        "jr7H+HWRQ5+0C0suNnvEf2rhVTuyeKmt5SvdugAbkj3FEZuPRxKe7NbXrtN1rjrrnqbKdn0Aj+dWNGu3rqy1FZcBuRbpSiOQlAxH2rIvl+YtDp",
        "EF1JWfqo0rR5Vky3esEb0qU04kn8wI/5/lSXdlKX5Nmn4SBT4haSkhQS2sz9BWze6mGPFNo3gtpKpB4SVjP8gfrXN6Bdu2mtMLZb8xTkt7ZiZ9",
        "6j1a4L2t3awfyuQM/6cUJ/iOM6x/zO51laLvTLhKkIKw0dqiMgjNebqV6h812Tept3VgXSQElB3yfy4yDXHLgKNVkq0VnadM2tLvfMQlsmVB1G",
        "Dye5rKuXPMW6QMKcKv51AwqFyCQoZBB4o0HMVk9GcsjlFL6Gtrh1hZLao3JKT7g1ecf26ZbsKbKQVqcSuZCuhEdOKzirYSjpM8VK0FqJSR6T3p",
        "v7JUmtDKb3KJo9soA605CUK2jNEyd6IjM1FklMn1ZzXX+FLxQsVsST5SsewP8AzNc4q09W8GrenXj+nOrUhIUhcbkkxkU5O0bYZ/HO2djduJet",
        "1IXlKgQfg1Dolyt3TUIUZWwS0r5T/wARWC/rqlplNupKz/vwfnFBpOs/hrq4U8NiHoVgEgKH/FT6O354c1TN1y+VaXb9tcu+W0pHmtOETtHBHv",
        "BzWJqGvL/DqsrK4U6lRO+4c/MoHpxS1zVGLxpssqUXUEwQnoRBFYJQ5KdqaqPRzZ8rukwlZbIOaFsJWnar79qJOcHBoQ0UKJBwKZykgt9hKgqQ",
        "KSySwoDpRocOwjrFQJUQeKS2BNpWqXGkXabi3PstB4WOxr0m08QWV1p6L1JX5c7XCEk+Uf8AdHA968xLe9MpHHIq5pWr6hpBcFotIQ5+ZC0BSV",
        "Vdo1x5HHT6O48Uv2r2k3Fr5oU8G/MSlOYjIJI4kd682bhRINbiNf1A2Dli2xbMsuyF7EHcqeckn4rLFuQ7ER7Um0GWSk7RCpKm8kyDU7Sg8koj",
        "IHWpwxPKQYpg02CCBHxUcrMys5b/AOnEVB+Ux1rU2gpIBP8AeoHLduQQOvNNS+waK4UcbuaZSCVbgJ71I60ZgTihZKiT7U/1Qhkqca3BI/MINR",
        "ZCxU7pj60aW0lqSmfeix22VnBCvmiIOxKhTuQVFPFED+z2g070ItQPanpJGR8xTR6SOoUaR6AlH01EREFJo17Y9JpbdyfTPNJnPm7IlqyJ+vSh",
        "bBlRNO4hSyCkT3p0CERR6OcFSU7eM0zQGc0+5UEdKFHoQVHrT9AwpKVZOKAq5IqQiUz1oQkR70kINOU0DjW7KRmjQTwREUaFDfBMRStpjAQ0pt",
        "BJyO9Ld6qkWCtJ2mai2bDJ5o7BkyDAxk1CsQZqUqVuiIj6xQLGwxMxSXYMMrlIPHvTFO8HJJigCjG37UWFDByP0oGRKQr0qESO9SdPpSIO0QDg",
        "UyZAIUIpkhk+mBHegnasH3psnAxSXOyZmgYa1Eg4GaiWqSBSKoSDzNFHpEj601oAE5SRQhRChTNK9RHemn9pVUIl3gCRzT7p9qAc0lcSOlKhjh",
        "AJBKpmkrdvOCR3oG1mYNWJlGTzQ9ACm5uUobb81YQ2vehM4SrvXS6LrpGj6lpyyP8AJW6x/Mp/r965kpJyKGSlwQftVRm0NSo9isL9u8smbhCp",
        "S6gKH2rCavfwPjm9ZdcCWLpgLUFH0yEzP2BrhWdW1KzSlq2vHW0DhIOBQ3N7dag55124XHNgTuiJArWWVNJluZ6ypdvZWjaEkIZTCUycCeMmuR",
        "8V3Ab1HT3gYLThCsxhX/0ao3Hi51/SU2YtgpZbDbi3DIPSYrnnHHHXSp11bioHqWZNVPKqpDlLWjT18JVftXTKwfNRtUUqnIx/KspJdD4W1uCm",
        "xuCk8iOtCggGYApwVhctkg9wYrByuVmbduzfe1RGs2do08Ql7zwhwDgykgKH1rS8IaopLTumPq9TUqRnoD6h9DXHJJSQUkhSTIPY07bzqFlxK1",
        "JXn1Awc81ayO7KU3dse+e/GX1xcHPmOqUPiajRlJjFEmOB1p+BArJuyGOGkrSJP1pFkJO4dKmSElIg/SiMFP8AeotjKeFL5inS0UqJJ+lT+WOd",
        "sfSo59UVVioCQDig3yr60l4WRSDYImYPaqAJSErEkxQn9mAJoiPSYpYUATmkIIGYV2owqDwD80CeOIFPCjjJipGShO6YSD196jVtKRHemSogcm",
        "mHBPGaKAjccVgEyBgDtUts8tLDzOxCkOc7hMHuKjgGQakaSlKDxirukCY6FqZWlaDC2yFJPYioQtTrq1rPqXJJ9zRmSs4xFAfSJiDxSQE3nLSo",
        "lON0bh0VHcdaie/MDTxuAzSe4FF7AWz0gjtiKBC4UJqVg7kbYyKZbIAKqL9MCJf+b9avoSlQAjPtVRlKXVAEST0q6hACPjFKTGgFNJVBEp25xU",
        "g8sHk/PFEowJmhcBiRE9IqLGLfBJ6EdqRIBOOkg1EojbIJ7x2qRKwsRAjrIoCwkmZBFJaD+bmR8U52YIPSSCKYH9oROMxCqQDAA9RHJgcfNRLk",
        "kk8dCOKtA7QQCoT1npTKaSlsFJ+tMKZn58yTRBUq5+vaplt4/wBysVXcbUk1YnFolBgRzUZp2VknseDNO6ggSBml7EE1tJzz0NEtkKygT8VEyJ",
        "iTEn7VaaKkpKxgAxikNIjSYEiUxSCVkb8mf5U76tysJjdyR1qeQYDYmBSKBUNowM9JpNKCjCoHcGjWfSCT7VXVIG7qKH+gOl0WHlKSCgwCDECq",
        "rqiT2HWjU8VN7dsCcGgABJG0kRIBNMluwSsECZJHNSREFIxzzUKWHCrcOO1WbMqWSntiKGCVsgLPnExxUrLYADZkH361I43/AO6KUwg7QRFTMA",
        "qPlrR6wJE8Gj9C1DZC5YFYmBJ4xFV/8NuAcRFa+dkKIAB60TTqQdsggHqKabNviTMQLVPNCSSASeaccilHA7TVmgQ4wYxUklfrTg8Ed6iRkZMU",
        "6FFpecgjNTIxy+hHCv50JUJOIqZza6ApMCeI61GGAonceOoqdGDIQhW4GJSaJRHEVKuEJgcVFg07EEBGKW0nPbikBIx071IlGM89qQeyMiMwRP",
        "frQOHaQoVMs54xxNQrMiKaBhtKJzNMpW4n2696BMpJOIov3TToBwZE9elIkkDsKBCtlFMd/eihjJODUjW1Scg0AGSQOOaJC8wRjvSYkSpIzIwO",
        "O1MpuUkk5jFCkgn64o1ylJzgZqRkIBGPpTkemD2o0dJIoXFDFUD6AIATt98Up9JpgZPeOadascfamIgSIcFGEw6D0phhfwKdR4qmAUev3oPyr9",
        "jRLMKBpnJxFJAJQiCBREqCtvQ0kg7B3FSgJUIjMUmwSsH933qEn9qKlkAwcd6iMB0HpTQBDO72o54xHtUcw6exosqiO9DAsNlIRJTP9KrqUA/U",
        "xSUtpINVynO6khu+hjhcCpEyBPUU0eme9EKGSMtRVniKZJzR7SUkxgVDHqoWxsKNqiKM8gjrQLMpChyKJJkdKAJWzChuJx2qRKis8YH61DAQRJ",
        "qy1MYE9oqWMS1J2iaqqwd3vVlwDjj4qo8k8jNCGwXRkK6Uh+UURTLYkUAGdoq10QOCZjpTNH8w7USsGINC2QXD3o9ASbd4mKcy2eeOtJJjHYUS",
        "4UgGKkoAwZI4oTgHvRpSCCeoqJ0xFNdiBSYg/SrTSUkZ61UTlMdanScQeKcgRIuOAZiqyxMzNTTjnM8VEv8ANilHsGEAUoFJaVLCQnmnSZbx0p",
        "2gpRCgJAMZoAsMMlKYVA9x1qTy0KJBMgdxTNmJ9Wfehn9qqJJGQO9Rdsq16C8hpOURzgikoyYBGOIpEbVYyB9hQiRCTkT05oAKCJkGPc0E+oIU",
        "fcZqUKIUDOOAKjeQFgkIIjiDxSQfwIxKCQR6FcUIKkLKYMVI1JgKyrke4pj+zWkxM1QidDiVIAKQRwfakpLaQNh68ioCIXuiDPFTgJUMnaffii",
        "yrvQ4WFJiSQTTpUSnsJ4NQJWRECZ7VYQtMCQZpUIBfqWndGDnFC41uOORRqIUUkiQMTNIHISTFCKqyryDPIqVAKm8Jk0Srfe76VCD2p0sONE+o",
        "R7Z/SmJRdkLwCQk7IzVlKFJjbGc4yaYzcNlC2/ViFJ6VPaMrCglSRCE8g80FqFsjLaUomASTMkcfWkoKRmUn46VZcWlBAKhk8e1Qr9aioJAxAm",
        "jorjXREpS+SRk9aiIEKg5/masKTAHM06WhMkGelIhxbZTKdsTkHmO9O4kt7VzInmr4t0lHEKHEc1Mi2SpG1yFTyIplLEyuhuQMYHBqVDCQrdA3",
        "HExUyWQ2mEggDiaNKRyc/FBsoEBtQX0vcKTg4wRVpLaeiB8mhU2QqZhJ6e9HsUAIIigtRSCgcGP7VXeaG7dUu+CETPxQ7sGQRnr0plnOn+lPwf",
        "rSxTKyfoKszHSJkUxkwd095p0mCaZY43ZHSkzDN0gkrCYxPbFSAhZ7VVJKDB4qZt0A+rtipo519DOg8AUAx81MtxK9oSPrVZQVu3dDQkDVEySO",
        "CTNSpCuYkHpNVsETUiZ2mMx/Kk0BIpCozOelQKRtXNSJc3HkzQK4JpoGRhUyO1ECSgzSAEkjrQokpIPSmIHiPmpTAUCRjrQbCIo1/lBobH7CCs",
        "RigAM9iDR7U7Rt7UwHqpAw2wndkxUi0hSQAYSM5NQEKmQKlQSeEnce/FJjC2nb2iqyvzbSDV3dB8vGecVApK0iUnnqDQmDIfyKhJ5703INJXpJ",
        "BGaZsyoiqJBgZjk0jhImibaO45pLQTiqsYlEekkTTkZBoVcAdqkXhE0hEaFw7HTijMpVUAkmRVggLQDQ9DBWaYkESOaRggJBGKYY9MgmaABX0P",
        "Wnbc9VJwes9jQCB0BqvQiwXtqQk5qOJI7GmcOBxTk7SD3qUhjrIBSmpWxvOee9RABRyM96mQIMTB9qT6AkJ9UA8CgWnAnPaBTgHcB1IzSUcwrp",
        "3qBldQVJABM0SUFKRI5owYn3pzBR7irsVAdI6dKkZUpEgj0n9KFPaKJCiAREg+3FSxkqwSkR9KjUSoRBkc1MCIEZEcGonAZ3CIGMUDa0RzIJoD",
        "A5E/FGs5kZHxQGDBpokaSo/ShQkBz3p04JFMCAqqAMwFZ4NEFDZAoFZIxNOoEgxzSAOPSMc1GUgkBVOCNs9aaCrM0AwSgok806VSmR0qQCAZiR",
        "gCg6k8UXYAKWSZ70iRvgzgdKdOVR2ooHMfFUIduCjFT2oPqT0GahGDUrBUFekwT9qhjj2TEJAKhPzFRpPlug8/Sp3khBSeZHNQvpS2sBJSRAMj",
        "ip9jemTlaUkEGR1gc1HG0nYPyg06I2lGTtEz7USRKY2Ef7qHRbpgFKpk8fHNOl0JmcexFMFKUACtRSCcT/ACplcqkSU4I60dE9MdaSSlSQAQYP",
        "YilcpUUEgZHajCSIg+1TNDdjr2IostKyogB5CQcbhjHWgCyoFBJCk8jmfer6EBIxHMmq9y2lKVLgYHIxTBwpWDbpkDOO0TR7cSQKG3SC0CoYIx",
        "HJNSpkQY56GlfoS+iMBKVFRABJ4HFGtflqSQjJBGakGFgmI6/NBcx5e/B2kERTRaVINuXGpOyes4NEWyo4G3vmiLPnBHlKSgxORyKspBHCZzn4",
        "p0bqBGlLjCAswpChkDpQy8ExtEGSlcjAqwFqUdoHpH5ZHFEGQtrbtSUzgRTK4lEJhajgY65pIZUoFSjz9qstW5QtaBhKvy5zU6WdgIGT80qJcC",
        "j5cJABknkRxUqWsQP1qy9bSZjb3zTeUCcGTRRSiQFJTkGR70W2CDB46mpdoBkCZ5pQmDEn2FBdApSo5n+tEkwdpGRxHWmiRGQKdI2xMADvQBZb",
        "aKwSRPtUC1FEpViKvWYAI6pVT3unleU8zgU6GZ3JkGaFRKcd+ppyFJlJwZpjx1J7UhHNAk/Aojg4oUmMUp71oYphD8x+KON21IEmIAHJoWyCsf",
        "FWNqlNghKT81MujPIrRWKY/MMU5A6EHqKnUkFO1JO05I6VAtstZGUmpOdoA5I7/wAqc9ARIoZUSCE4NGTCZimIBGCQRijAKUnPShyRPaiB3CKG",
        "AYwnGBQK4GKlWnagCRBqJUEweKlACkSfiiyTFGElAI70knaqYmiwFtIxB+lATIAqySlSYA6VEWwmIGaEwE22IAVimUkJUQKmQEFrcY546mo3E7",
        "VfIpAO0fUB7/WnUYbOJ7qPSnQuEpMJG2cxz80S0gjzIUoCMdKBgCHBBKjkAwcUzYkxkDn8tTBlKxubP7TJA7471CgqUNigYxJoAiuR6Btn3xio",
        "Eg7xFXIK0bsDMBNRLbIjBAHEVSfoVDgwYk5oigLAUOnNBJJG0ZqZBJTIAkYP96QyJ5ifVG2aZQBRmpnBAGDHUmojxRYmQBAI5j3qRBhMGpC3tE",
        "gYPSmLYCQZH3p3YEKjCpEUk5VuOT1mkRB6waSZg4iq9AMSFzURFOgwoiiWnEiq6EOcsg06xLaT2pJEsn2pxJapACkyM1IlUHiKh64o1SMzihoC",
        "XeSvcf50jyOoqNCusxUh9RgAnaMntU0MbnrRkiMZxUYwcUcgkBRMT0pUASBuVtmJ4oinY7BxQoO1QPapVguQSr2nvUsfokUADAIIHUHBpjlCzB",
        "IgUJSFJ9MxOc0aW4kIVtI5BpIpbK+wgEBRjk1B+9NW3U+npu71WIVulXPFWiGAoQqRUcmfrzUpyZoUIWHPSMVSEODmJzTzFEhKlKJwMRxQqQYJ",
        "IyKQyNXMiakmG596hGcVMoQ2MxVMQ4M8mhWNojr1p0pKveiCAoyTxU9DAaGFE06VAqgCiIhBFJtJ5SBjOaLAkS2CkyYIpo2kEGT2qQlPIBg8nm",
        "nJ3KBWIHQ1NjYkuhaAAcigVKoSnMDGMihKQHJSTHPan37HZn60UHYSoCEKH5gfVmpJIQClRHtPNA4lE4xNQpWIjr0oob0yyCD6VEDGKSoUvIgE",
        "ZWBNMoKSjI3TH/kUkpWCAobiR6UzyOlIVhAk7TuKR2mp0KHXPv2qEQocpE/uz+WpUelAKfX7daDSKJgIVOEkHoZFOttt5JQoHjNCmFKggpJqQI",
        "UCIyPamapEItdjUJMwMH+9O0hUQYH9KmPBOQkzPtThPp6f8UBx+iIlO7aqDPHvSdZ8xCkhUbhHFDdI2okSU8pV1Sf7UbZUpnepPqicUB7oVsxt",
        "SgOzuT1TVwn1GFAjkGCKhU4UNB3MA5+KlG5QB5Apm0NaHSEuJ2gR1qw2AmAEiOfioBCMTAI6U/m7QUkER1HWmWSKG0iACZ57UlOAkEHcRxAzUY",
        "WS3PenCQPeM4MGgCQPDKsZ75qMpWVSrANEtUkK4B+lAHARJoASjtTG6c0PAImg839pgQnqKcqkRAHx0pACVqUrn/imOIlUntRobCiR/ShDbk5W",
        "R2IFMRf024G4tTnkHtWySEoBPJwa5ptflOpMKmeTXQsOh1KTM9xVIpFW8tQ6CpIyM1kqBEium2wsKnjp3rNv7QFwutjnMCk0BwRXmluow0O1SJ",
        "BHApnKov2RoQ4TIFXm0wgBX61X3K/1frVhkAtBzdJmIqZbQpqojrBMgbSE++DTKb39jIkijiV545zRJEuJJE9AIqKdmHbKKkBviSDkUx4q4UAq",
        "M9CYqIW560xNECAqOMTRrQEkEdaseXEDBnFRragAzQIiOUiolAk4qfbiKNLSS2f9XShMOyMR5eVSY+1Mn8wow3CTuFOAAoGKAHiPSJgmi8v8pA",
        "McxNSAYk9+aRjkGY60UURZQoxgET8VJEgk8zT+lw4H1FEUhKQZI9qQgSIUoEAgjiIihiUHcATtjnmiUQocc0JQN0GATVJCEmAjbCYJnnihI2g7",
        "UlIjpRFA4G0fJodkmANx+cU6ARiYyIj60lSAQMjp70IK1Z/KZjFSAGck80mkBGRsVER3pbgslIKiPijIM/1piPSrigdjhKiiIGetMGkzhMAc04",
        "HoVBg4p9pUnAJ6mppjQxRtA9vbFRrwSOR16TUitxIzKfmh8ogeqODBJ9vahJiKryZJO0j370CTEVOttUFZOAJqqST8mrRLE4mF+xpAkDNSrQSg",
        "SPUKYtqCfUCKq9AJAGwgcGhROwinbBTM8USRzSAiSIBJ6USf2jRHUUzhgQKTBhcd6fqwGRIMHrUyRiYOe1A4CFexqRowoc57Um/Y0DProxCeRI",
        "7UZbzuxJ6RxSEpPuKiwGPxFTN7C3ClQegigWhRhQSfUOe9ElpUDoe3akwoJJSkmPcQaErEgJmeRSUNsblDPahVBUdsmM8xQirYfmJCpB571G4m",
        "RMRial27kg7Arbz3oipKQsqRBMbc4FCYFPbiKGD9asFOd0RHWmW2dgnKp7U7JojSOISSO5o17imJkHJFEzMERn44qTYIiZ7xRexpFIpO4dAaJ3",
        "8lE4QFD24oFKCoFUJqhNEKqcsFSpQZJE4pISSjCakBG3IyfapbArgTAqVLSjzyKINgEHv3qVslC/UE5ESvETwaQ0iApMjaoZ+1CfSSPqPepoBj",
        "0EyOR0oHGyoQEgH270A0QmdwPWgWVboPNGlKt20iTximUCDB+lUhEggkeon6VEU7XTiU9aNCCZUD6eCJ4pKwT/TrQOn2OHNy9u1JM496SiWSlR",
        "A3dADxRIS4r1bgBPPbFA8H0OIWpQOBkDmhBWidtS1wtRTCjMAf1qwhJS7E4/Q1TA2qTsJKD0mrQ3RMhMH0maRrBF4MBxG4CD/Kpm/2QCVgfIqq",
        "06pDayoYAyQZ+tTMuFcblbkEcimdaomcQg5EZ6iodhJEDPtTmGVBJkpJ9JjmpfQRMRPUUDpMjLaiJUgH4quGUsE7UnYrsTj5FXjAEjvyKGEyUz",
        "kd6dEuJGEgtlJEgiKisy4EbFqUlbXpI6KHQ1OE7D6QY65qbaFJCoEcGgfHdkMADasAdiOtRK3JxPHepVgpUUKAIVxQyFgIWCOyqKKHYX6ylREe",
        "9WBtUCRA7VWbZSXIKRHeal9SR6Me3amJE3CpVkCq7uFkiJJxRBxRA3gCnUEbRGKBlcI3KkkYOQKZr8ykqERx71IT6iQIHWnSpJ9BAEnE80hCKt",
        "qZHPApBUxuME9AeKIicbfmn2w5MTOJpDEpqQQTI61fsHoGwnjiqiZUSmYg0gra5JV6Y6U0BvoVvOMECn2hxORPtVOxukrBSZJGQfaroXiO/tVj",
        "PNCtRP5TS9fYD5NSQKWBUmVAAK6qH2q1byUbZmD1qDcOkVI0oiYAigzyL8SyVBAzj3ih81RylIEdajUtRkE89qJuUwrNI5bG3KUT6vmkAeP605",
        "ABKgcnt3piCSYJn5pjDxtJNB+aT+7TgKSCFK54NMCkqGcdakkU7jtPH9aRkCAftSTx3mn3xIkUMZEokieaNvbHGfeluE/lJzjNPOd20n46UqEF",
        "vCjs7dKYwEhGFf0oSErJwfT1OKYAckJ+tOgJW9qPUFFUfQUXnLAKSuQem2arqVtEAiakaKSP2m6PmiqGgircIPP/AG0pgDB+KlCQlG5Kkn2BNR",
        "qUVA4wOpp0XxQKgrJSkfUVHCwZAQPejBjPbpNNvKsRH/dTJqIy23CDMY5inBOyCn4oiopRlwEE5AP/ABQFyYAFIkJQIxH65ptp7YHen+eegFI/",
        "An3pDQxSOeJphumEk0QATKirPancI2p2JIV+8elAAQSRMGkZIiY9qcn2J96HbJkz3ijsPQkpkZ696FTSFKUMGRGKOZVIyTTSJjBooSRF5JSIJk",
        "1IIIAVTgSJIgT0pQmJmgBtkp6VGpocj+VSlQAgRTAp7H70AV1MkGeQcEe1F5KYBySkRNSmCYGacII6TRbArkYBImOlSbEzIHNS+XjihiDngUgH",
        "AmARk80lteqYinCs96IyREUDSGSiBinkzJHtRJSon8uKciOs0UFDGIkiDTbQT6o7UW4BG2BIjJOKSZAg4NMKEgbT0mPvTqKVA5kUBBSZP2pjHU",
        "fOaVDEsYkJMxABz+tDthSTkQOlIkyYFOckT0p0AvyAQP8A6pCZICc0/B/vSSmSNqgnceJqaFZG60VLO4AZx2FC20lJJjHEDrVoJJcyskAQcVH5",
        "RDkd+1NFJK9gpbOySnp96NPGcz0okFQABiQe9IbUrII+alhKvQzbQUfUYBqVTLYBJO72nioCs8EGJkRTrMJCgEgDCuu73oGqF/lkqP5SenFLzC",
        "splAR0JSMn3PvTFwAgEmOcUkJ/NOEjIk0kSRLaKnQpJOf0pnUGJIgj9asDbsBSFBXaMRT+WFgpMDHeqTKStFe3bSqSeh4qS4aU4AUhKc8cACog",
        "HWFmUn3kYNXmnUuNgqBT7xI+9McUmqZC1bhLZKz6h2pISQogAnEe1XAzsEyTjtRBhZ2lMAH96KDVQKItylfmoQBnCZNGFynIKSOQeKvllITghR",
        "I781CGfLkkenrPSmVwojt1bllAgEniibbLS1IiQVHiYpnG1BYKTtWPyHp9alYWl1ai6hTbg/MIMfNMuL3TJYGwoVO4/lJPFG02UtnetMz8zSWC",
        "kEgpVEY4NCXSFZB447UGglFSFkA4HImjQnhe4/XpSKUrUFbY6GKfYdu6OeaAHKgIB5FClUAgHBJxTKwAAqSD1FMASM4p0KyQgFPAI7VEQYB+9E",
        "TEAcU0mMmJ9qYh0SniIog7mP5UAG49ftRoJSICZI6zQMPBHAp1QBxP0oN64EoOKdSlKHUUANCjO0UChKgVEzRHdEEn4oevGaBCjMTRJO2T3piS",
        "OgpgR2+wpUOyVJAyBzTrIKYGZNRSAMClyqJooLJrdXlOIXuKSk5rdQsvJSsDkYANc+EEjPFaWn3ATDRMTwJpodnFGBQY7Gg2unrFLySeV/rSMb",
        "b9EoUkDpRtKSTIIioAygckmpLaEOKG0kRMUEzvi7LgMYEA03miTujFAlQWsDCZ6zimTAVkgHr1pUcmiQrbKcYqHcEkZNLbn0gAdxTgBuTEz1po",
        "ex90808BSY3EmhTJ4BowMdhRQ6BDbhPpj7iKIJUlIKkiZ/MTSAJHp5oVlQWEgzPU8UEBKQcxQkFMQAZpDbsySqOgwKNS5OIOOgoooilQPEdqkg",
        "q42pPahJIEk89BSCZOSQPiadAMpAOdk94zSLgEACIxRthIWdpAPv1p1gSTtg9+poodEaV7YHapQ426PyKkDMK5/SklobQYievNDwDtBA4kjNSx",
        "bEtULPaJ9qCSYJSRPOaNJCjKiSO560RRvIMoTHc00goiGyZn7mnK9siOOxoy0hAz6u5HSgDaN07jnJooKBDnp2jPeRRj1YIogAM7Cfc0trkHG0",
        "dSaKHQCxABgkU8KgQIkUQQZycfajAKpSk+8UnSQaGQCMkAih3yTCgOwp5zBgj44plpmYCgPYUgtglY3ApASesdaXTcnAmIoII7H5pEFAhRknoK",
        "aQb9hhCiSUkmOaINkyCkn4FMz5hMjAqyDBAK4/rQGiHyQkCQJ6iJpi2nBbIB6g1M4sBAE9ZzQpyrbHzPenpdhogDZMjAIzzzTBSicDA6UTy4BJ",
        "GJ/wDJqMuTjP8ASpbJbJElE+oTmk4QInIJjihzPpHSpEt70nI95MZosadoFLYmQY+lSYT0oAooxg9Jo5bg5z2NLYAqMkRj5pBJVgD7UwIBMgD6",
        "0YWJIEwKNgApISqf06iikbCSCFd1UOIkgR9qZyVAbeJzJmjfsLG3qJicRNI7gmTEdzTQZ2mcjkCBTbQAeMU0AgT/AKonmkVACAoU3PajESP7Uw",
        "GSNwBIii2jpB94piZxBPbMUgDuyYHtmkAe7aIjNILUk7x6T80KEpIGTn3p4T+8cfE0DF0/sKcpJz36d6aUnGCTx3pFJAkzHtQOwSPQEgcd6jIU",
        "JUBieAcVLx0z2pekgzzyaKEAkS7ISoAjHb4pFRSSQkEd+KSVgHE0wOZzHGeaXERLJgqkATyMipW/UZ3gdsc1CkEJg/lqyyQhMJH34oSNIBhtW4",
        "biojqKnQ0222UgKSkkRI606HEkQSSe9TlQIHWO+aqjqikAhEJKhz0V3FSfmEFUx04mmH5o49qFRgwCSesCgsWzavKZB6mnUEk5bBHtUbhcUADu",
        "gcZomyUGVpz3PWnQiNxCWwcS11ETH/FEyB5QAMpjvMiplEHpQJQhAKQgCTOOlFCWmAUKCQpJMDpUTyVbYBIn2qyTtTkkigJU4TtT+tFFMJjahs",
        "JiSMYolmFEBOFfpQbY/Mc+3ekpRO3dxHzVCDUmQZxmRQbVciIpFwfu9O9AV9zFABKAkzmO1Bx3in3SMHFCY6/ypCHDkGAf1py8ucKmgSdv+kii",
        "3DpB+KAsNLyyrIP0o1SM1GlcmKLceRxQMcSRwfnmhhQPNDuBH5sfFPJGQaAGUZOVD70uODzTHpUmP3eKBDJUpPpCukzUgUUiTFAIOOKRRPB+9B",
        "RYCpTPE0kkoMpORUKEjbCpHwal2Ywon60ActHsTTgTwIp5Hen3D3qSRbSBTIT+09R5605OOIpkqBWmCDnpTXZMlpkyW1eZBAA/MMUpztgnbgni",
        "BRhCuhH1NMWsjeufYVVbOOhgSpvIgHj4pbfT6TGYgnpRlPHqgfrSKQfy8+5ooKYKd0ESIFLeAqFzPakVqSmPLQfeSaA7nPzwAOBFOmGxype4kE",
        "AdIptpUdxyafy1K4zHvTpQtGZAp8R8Rw2etIpb6mnJgfGaE+sbgKYx0htJkUcjdwRTBSSmPpS9H19qQDEeoGJFGVpTAKfpzUYIkbiI7g05WhM7",
        "AJP1osNDAKcUdiJPtUiULZCkqI3kRzMUO5agBvA9ooCoIncoyOnekkSNtQmZHP0p96BIEj4FCg71boiiCIMqBgU2gCCQDg4ImKb0jhWSaIcEcA",
        "iINLYnjbinRQmwtOCTB6UUuH0ng9Dmn9XUY5+KOUhMzPvFDiFA5EA8e9MlrzDKASAMmKR9RJBx0oV7mkmZiocRUGEhEEyT1HaktAUnB4yZPFRp",
        "cxIAM9KdbqimNsA5IAoSAH0JxvBpyUCYCZ+aibSTlPTvRAhCoX6T0xSdCCDyICVAgfoanOxSJg7ge/PaqxDchQUSB7UQ3H8hVPaJpJgTEk54Hc",
        "xUaikj8yKfaQjc4iDxnrTeXJ2qSmQMRmgLIjJ6yfY0KpPSY+g+9WQ0kDJzP2qNTKFGN0fMUh1oBBMYz2ot3RUmDToAQYKhHeYoVpEwlXpHagVD",
        "LwslKcfFMABxIPUGiKDEyQE4M1HyOYNXS7KpVZIoANzu+lBuUehiklICcZPei8ogAxHzSokJJVEKJAPvQxn0xA4zUiQQjJihVAMAk1VBRGcqG5",
        "UgfpREwODHzM0S922ACT1MxUQS6B0jsTSoAlJ3AYim2kdZo0pUcCPrS3gpgJgnHtRQ6Bgk8U+w7RNFvKVgLj2MUaiDBgGMYpUFIiUpIbAkbpnH",
        "NEkgJJMg9MfpUxt0Opxj4OaBTZAIGSOpqXpA1SBGwJ/LkfaKYOqJ2mAemKSdxkmB805Qo/mECjtE7oQSEwtw9eKjd3KUYTsHuadQV+6oGPekpS",
        "t5IgDp3NIRHtVPUdwanDTcBR3T81CVrAIUAJ5xUiXir/SR2Jp7GidCVA+kSnrJqdBbT+YERVdt0Jymc81Mh5BOZTQdEGi1+ygQQBRBY/KlWOsV",
        "XSUrJhUmpAgTx+lM2TJgJIPB6EmpABzI96q4HUj/APWjSqDIcOekUx2SqITkbSOtMVpIiKAOBR2kSZ5ij3sAGTk96YDAk8H9KYLA9x3oUrTJBI",
        "+k06VIUqADNAwgsT+aBQ7gQVRNCsbVkCD1qPzD0T1iJoJbCW7EYKR7mhLqlJwI+JpckmAD80alq2/2p0KyMFxQ/KZ7xUgaj820UkPAqKThQpEe",
        "YSkqg85oAW3vkexoVSOcimDK2zO+R/tNOPUJCjHzQApxhA+1NEGSBPxFLeEmNx+1CpwnpKaKFY5USQT07UK3gn/V9qrLKgZEiOKmbc3jiCadC5",
        "WG28FD8qh9KkDkCYoQmepFEFJRnqKTRSZJuTGRNMCn3oQrenCZikGyeZFKgsLckSZGOppeYoqO1WP0qsoLQ6dxGeJ4NEgw5uSREZmkNMtpcPYn",
        "uAaPeT3FVt5BwCBRB9Y4SPrQVZzHmPHgfpSh5XU/erHwKYqNKzLh9shDK+pqVpBSRmc0pJ6xRDgkmaaY+KRaggSQDFJK/wDaR9KBsqUJn9KPoO",
        "/etDlEd8bgRUYVnqakKjAH61GRtUYJFMBb9uY+KdKSsyZ+KBRIgzNSyVt8xHamMIY9KZJoSSDiVH44pJUUiR8U5cKlhBkDjBilViEELWePvTgE",
        "yMADoOtGhtPmqbyQnqTQqIyEjbHXrVVQA+UoqncJFJaNo9X0g0tiYkACnAByABFFDGUkwnMiMChSoAwQJogskQc0YcCkkFAxU0BEte0bgkT0mh",
        "W2udy8z9hRrEFI6HpUhhIlIiMfNNICNBEQBkY+tFGCVHA7Uw9Pb1EdKYjOcgTiihCCgTJHHB6VIlYPI+1ADMT9PaiCQYo6GHvA4M/NOkoKdyju",
        "9poQRwBFLaNs0rHY3mFajAiOgqJx1a8GEjtU6Ts4Ge9CoCZOTSQrIAIESaklaQFQI91U8wmYk+9Cokf8YpMQkmXN0AewM0cOKM7gB7iowRPH2o",
        "pOwgmQKlxbCyUKOwjcTPIFWG2AWSQkbxkJHJ96pFO38pijZuFoWFpJChwamKDl9hLQtSguQZA605BkmY9jUZcXIyBPSOKNTkHbAzintk2MVgkA",
        "jI96ZWxQO5cfAowlKuRSKkpEbJgYzU0O0VClI4zPfpRhQ2/n46RUi9qzlPTvUYMDgGO9MXQSlBSRHShCdvIn5HFA0wkkLUZKvtUyjgp7U79FN2",
        "DyYgAd4ohgQM+880IEk547UQ47/NWgBUsqSIiRiKQlJgI+9GgAneRwYApk+palqyRxVARLBmVBUnrSTsKYCj7yKkVLitpODUe0GYAAHSjQDlCU",
        "iRNNKiRECKZY9IFElISNw5psVhp2lIKx96kCko5EDoZpKKVIIKajgJGJg9KzZRIXUpzP0FCXNwwTimbgmIGetTYGQMip2CbIQkr/AHYFGG9qvz",
        "Ez2olKMgmTSUSpAyRJjHSmlSHVAOkLISkZ9qAtL2ncPoadDZDh2qIIFGlxSSY/+qXFk3ZErcvKwVK7EUyIB/ygfYVN5q4UCommCoACcUUOiRDJ",
        "Kd0AfJzThoqAAwfepG8qQjqeVdaT64O0CAMUUWqIfLWFgkCAe9WmVDIIqNLhQjHXmrKIUDgAgc00aRS9EanVAEeX6e5NAiVL3Een5wKb8Q4JAI",
        "A9hQjj5quh9jJedLpS2tKT8URCUKT5qlb1cntUmmMIXuWoAme1XHLVtxRUqSfmixpNqyoAQkgDB56k0kq2yRg/OaO4SEFITx2qBcBIxk9aKG3R",
        "MpyT2PaaBTgmCM/egUAgBI5PWhWSF8mB0p0kS5EpUHB70HHaoytQTuk9opGSNxNFE2H5kqgCpG3kiSRJ79qrREKHPT2oUrKlEd6dC5Flb05S5F",
        "OiJJKyahCA3jme9PG2CDS7KsJS0FSQc9Jp4BJBAx04oRzPWJp1ExPtNAArRGQogH3xUaJKj/M0QlSpGJ7URgCIoESBsxO40SQsnqRVfzFJMSTN",
        "OXFAczSHZYDawSelGJByIHzVVNytJHB+RRfiiF5QCe80bHaLOPem3pngds1Eh3fkpP3oiApRBHHakVYcJJpyocbv0ofKT3P3peUj3+9FBZ//2Q",
        "=="
            })))
        end
        return gca(name)
    end)
    Ph.WallAsset = (ok and res and res ~= "") and res or false
    return Ph.WallAsset or nil
end

---------------- BINGKAI HP / TABLET ----------------
local function buildFrame(kind)
    if Ph.Frame then Ph.Frame:Destroy() end
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
    local w, h
    if kind == "HP" then
        h = math.floor(math.min(470, vp.Y - 24))
        w = math.min(vp.X - 20, math.max(200, math.floor(h * 0.54)))
    else
        w = math.floor(math.min(520, vp.X - 24))
        h = math.floor(w * 0.68)
        if h > vp.Y - 24 then
            h = math.floor(vp.Y - 24)
            w = math.min(vp.X - 24, math.floor(h / 0.68))
        end
    end
    local f = mk("Frame", {Name = "Dev", Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(8, 8, 12),
        Active = true, Draggable = true, BorderSizePixel = 0}, PhGui)
    if kind == "HP" then
        f.Position = UDim2.new(1, -w - 12, 1, -h - 12)
    else
        f.Position = UDim2.new(0.5, -math.floor(w / 2), 0.5, -math.floor(h / 2))
    end
    round(f, kind == "HP" and 26 or 18)
    mk("UIStroke", {Color = Color3.fromRGB(70, 70, 90), Thickness = 2}, f)
    local scr = mk("Frame", {Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = C_BG,
        ClipsDescendants = true, BorderSizePixel = 0}, f)
    round(scr, kind == "HP" and 20 or 12)
    Ph.Wall = mk("ImageLabel", {Name = "Wallpaper", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Crop, ZIndex = 0, Visible = false, BorderSizePixel = 0}, scr)
    round(Ph.Wall, kind == "HP" and 20 or 12)
    mk("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.42,
        BorderSizePixel = 0}, Ph.Wall) -- peredam supaya ikon & teks tetap terbaca
    do
        local wa = Ph.ResolveWall()
        if wa then pcall(function() Ph.Wall.Image = wa end) end
    end
    local clock = plabel("", scr, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 0), 12)
    clock.TextXAlignment = Enum.TextXAlignment.Left
    task.spawn(function()
        while f.Parent do
            clock.Text = os.date("%H:%M") .. "   " .. (kind == "HP" and "📶 🔋" or "📶 🔋 DiiPad")
            task.wait(1)
        end
    end)
    Ph.Content = mk("Frame", {Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 22), BackgroundTransparency = 1}, scr)
    local nav = mk("Frame", {Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 1, -34), BackgroundColor3 = Color3.fromRGB(12, 11, 22), BorderSizePixel = 0}, scr)
    pbtn("⬤ Home", nav, UDim2.new(0.5, -6, 1, -6), UDim2.fromOffset(4, 3), function() showHome() end)
    pbtn("✕ Tutup", nav, UDim2.new(0.5, -6, 1, -6), UDim2.new(0.5, 2, 0, 3), function()
        local hum = myHumanoid()
        if hum then pcall(function() hum:UnequipTools() end) end
        closeDevice()
    end)
    Ph.Frame = f
    Ph.CW, Ph.CH = w - 12, h - 12 - 56
end

closeDevice = function()
    newToken()
    Ph.ActiveKind = nil
    if Ph.Frame then
        Ph.Frame:Destroy()
        Ph.Frame = nil
    end
    Ph.Content = nil
end
openDevice = function(kind)
    local ok, err = pcall(function()
        Ph.ActiveKind = kind
        buildFrame(kind)
        showHome()
    end)
    if not ok then
        warn("[DiiUi HP] gagal membuka layar: " .. tostring(err))
        toast("❌ HP gagal dibuka: " .. tostring(err))
        closeDevice()
    end
end

---------------- TOMBOL 📱 DI LAYAR (cadangan kalau hotbar game dimatikan) ----------------
local function removeLauncher(kind)
    if Ph.Launch[kind] then
        Ph.Launch[kind]:Destroy()
        Ph.Launch[kind] = nil
    end
end
local function addLauncher(kind)
    removeLauncher(kind)
    local idx = (kind == "HP") and 0 or 1
    local b = pbtn(kind == "HP" and "📱" or "📟", PhGui, UDim2.fromOffset(46, 46), UDim2.new(1, -60, 0.5, -52 + idx * 54), function()
        if Ph.ActiveKind == kind then closeDevice() else openDevice(kind) end
    end, C_ACC)
    b.TextSize = 24
    local uc = b:FindFirstChildOfClass("UICorner")
    if uc then uc.CornerRadius = UDim.new(0, 23) end
    pcall(function() b.Active = true b.Draggable = true end)
    Ph.Launch[kind] = b
end

---------------- ITEM (TOOL) DI INVENTORY ----------------
local function makeTool(kind)
    local isHP = (kind == "HP")
    local tool = mk("Tool", {Name = isHP and "📱 HP" or "📟 Tablet", RequiresHandle = true, CanBeDropped = false,
        ToolTip = isHP and "Buka HP" or "Buka Tablet"})
    local handle = mk("Part", {Name = "Handle", Size = isHP and Vector3.new(0.65, 1.15, 0.09) or Vector3.new(1.4, 1.0, 0.09),
        Color = Color3.fromRGB(22, 22, 30), Material = Enum.Material.SmoothPlastic, CanCollide = false, Massless = true}, tool)
    for _, face in ipairs({Enum.NormalId.Front, Enum.NormalId.Back}) do
        local sg = mk("SurfaceGui", {Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 100, LightInfluence = 0}, handle)
        local fr = mk("Frame", {Size = UDim2.new(0.9, 0, 0.92, 0), Position = UDim2.new(0.05, 0, 0.04, 0), BackgroundColor3 = Color3.fromRGB(70, 50, 160), BorderSizePixel = 0}, sg)
        mk("UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(120, 80, 230), Color3.fromRGB(30, 20, 80))}, fr)
        mk("TextLabel", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "DiiUi", TextColor3 = WHITE3,
            Font = Enum.Font.GothamBold, TextScaled = true}, fr)
    end
    tool.Equipped:Connect(function() openDevice(kind) end)
    tool.Unequipped:Connect(function()
        if Ph.ActiveKind == kind then closeDevice() end
    end)
    return tool
end

local function removeDevice(kind)
    local t = Ph.Tools[kind]
    Ph.Tools[kind] = nil
    removeLauncher(kind)
    if Ph.ActiveKind == kind then closeDevice() end
    if t then pcall(function() t:Destroy() end) end
end
local function giveDevice(kind)
    local old = Ph.Tools[kind]
    Ph.Tools[kind] = nil
    if old then pcall(function() old:Destroy() end) end
    addLauncher(kind)
    local bp = LP:FindFirstChildOfClass("Backpack") or LP:WaitForChild("Backpack", 5)
    if not bp then return false end
    local ok, tool = pcall(makeTool, kind)
    if not ok then
        warn("[DiiUi HP] gagal membuat item: " .. tostring(tool))
        return false
    end
    tool.Parent = bp
    Ph.Tools[kind] = tool
    return true
end
local function setHave(kind, on)
    Ph.Have[kind] = on
    if on then
        giveDevice(kind)
        toast((kind == "HP" and "📱 HP" or "📟 Tablet") .. " masuk inventory (atau ketuk tombol di sisi kanan layar)")
    else
        removeDevice(kind)
    end
end

LP.CharacterAdded:Connect(function()
    closeDevice()
    task.delay(1.2, function()
        for kind, on in pairs(Ph.Have) do
            if on then giveDevice(kind) end
        end
    end)
end)
Gui.Destroying:Connect(function()
    pcall(function()
        removeDevice("HP")
        removeDevice("TAB")
        closeDevice()
        PhGui:Destroy()
    end)
end)

Inv.phoneTab = function()
    clearContent()
    label("📱 HP & TABLET")
    label("Nyalakan, lalu item langsung masuk inventory (hotbar). Equip item untuk membuka layarnya. Kalau game menyembunyikan hotbar, pakai tombol 📱 / 📟 yang muncul di sisi kanan layar. Layar bisa digeser; ✕ Tutup untuk menutup.")
    toggleButton("📱  HP (portrait)", function() return Ph.Have.HP end, function() setHave("HP", not Ph.Have.HP) end)
    toggleButton("📟  Tablet (layar lebar)", function() return Ph.Have.TAB end, function() setHave("TAB", not Ph.Have.TAB) end)
    label("📞 Telepon: panggilan dengan SUARA ASLI lewat voice chat Roblox. Terdengar walau berjauhan. Pemain lain yang pakai script ini akan dapat dering (terima/tolak). Butuh voice chat aktif di game. Ada bar panggilan yang tetap muncul walau HP ditutup.")
    label("📷 Kamera: foto dari layar game (depan/belakang, timer, sembunyikan UI) lalu masuk ke galeri Roblox (Capture).")
    label("🎮 25 game (10 baru: Minesweeper, Connect 4, Tebak Kata, Menara Hanoi, Acak Huruf, Lompat Rintangan, Tangkap Buah, Tebak Kode Warna, Urutan Angka, Lebih Tinggi/Rendah) + 15 lama: Snake, Tap Cepat, Tebak Angka, Memory, Tic Tac Toe, Pukul Tikus, Tes Refleks, 2048, Flappy, Batu Gunting Kertas, Hitung Cepat, Simon, Lights Out, Geser Angka, Cocok Warna. 🕒 Jam.")
    label("Item dan layarnya hanya terlihat olehmu, bukan pemain lain.")
end
end, function(e) warn("[DiiUi] HP & Tablet gagal dimuat: " .. tostring(e)) end)
Inv.phoneTab = Inv.phoneTab or function()
    clearContent()
    label("📱 HP & Tablet gagal dimuat. Buka console (F9) untuk melihat pesan errornya.")
end

-- MENU GABUNGAN BARU
-- Wrapper section lama (tidak punya clearContent sendiri) supaya bisa jadi sub-menu
Inv.MoveFly     = function() clearContent() flySection() end
Inv.MoveSpeed   = function() clearContent() moveSection() end
Inv.MoveGravity = function() clearContent() Inv.gravitySection() end
Inv.MoveTornado = function() clearContent() Inv.tornadoSection() end
Inv.MoveAntiSit = function() clearContent() Inv.antiSitSection() end

-- 🕊 MOVEMENT: tiap fitur punya sub-menu sendiri, isinya baru muncul setelah sub-menu ditekan
--==================================================
-- DiiUi HUB V4 | GAME ARCADE (8 game seru, main langsung di dalam menu)
-- Snake, Flappy, 2048, Tetris, Memory, Whack-a-Mole, Breakout, Dino Runner
-- PC: WASD / Panah / Spasi / R (restart)   HP: tombol di bawah game, ketuk, geser
--==================================================
;(function()
local CAS = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local HS_FILE = "DiiUi_GameScores.json"
local HS = {}
pcall(function()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(HS_FILE) then
        local t = HttpService:JSONDecode(readfile(HS_FILE))
        if type(t) == "table" then HS = t end
    end
end)
local function saveHS()
    pcall(function()
        if type(writefile) == "function" then writefile(HS_FILE, HttpService:JSONEncode(HS)) end
    end)
end
local function submit(id, score, lowerBetter)
    local old = HS[id]
    if old == nil or (lowerBetter and score < old) or ((not lowerBetter) and score > old) then
        HS[id] = score
        saveHS()
        return true
    end
    return false
end

local KEYMAP = {
    [Enum.KeyCode.A] = "Left", [Enum.KeyCode.Left] = "Left",
    [Enum.KeyCode.D] = "Right", [Enum.KeyCode.Right] = "Right",
    [Enum.KeyCode.W] = "Up", [Enum.KeyCode.Up] = "Up",
    [Enum.KeyCode.S] = "Down", [Enum.KeyCode.Down] = "Down",
    [Enum.KeyCode.Space] = "Action", [Enum.KeyCode.E] = "Action",
    [Enum.KeyCode.R] = "Restart",
}
local KEYLIST = {}
for k in pairs(KEYMAP) do KEYLIST[#KEYLIST + 1] = k end

local cur = nil
local function closeWin()
    local w = cur
    if not w then return end
    cur = nil
    w.dead = true
    for _, c in ipairs(w.conns) do pcall(function() c:Disconnect() end) end
    pcall(function() CAS:UnbindAction("DiiGameKeys") end)
    pcall(function() w.frame:Destroy() end)
end
shared.DiiCloseGame = closeWin

local function isPointer(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

-- membuat jendela game. Semua koordinat game dalam satuan logis (bw x bh), otomatis diskalakan.
local function openWin(id, title, bw, bh, pad)
    closeWin()
    local vp = Camera.ViewportSize
    local padH = (pad == "none") and 0 or 56
    local headH = 34
    local statusH = 22
    local s = math.min((vp.X - 24) / bw, (vp.Y - headH - statusH - padH - 36) / bh, 1.6)
    s = math.max(s, 0.3)
    local pw, ph = math.floor(bw * s), math.floor(bh * s)
    local winW = math.max(pw + 16, 250)
    local winH = headH + statusH + ph + padH + 14
    local w = {id = id, W = bw, H = bh, conns = {}, held = {}, dead = false, running = false, finished = false}

    local frame = Instance.new("Frame")
    frame.Name = "DiiGameWin"
    frame.Size = UDim2.fromOffset(winW, winH)
    frame.Position = UDim2.new(0.5, -winW / 2, 0.5, -winH / 2)
    frame.BackgroundColor3 = DARK
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.ZIndex = 40
    frame.Parent = Gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
    local st = Instance.new("UIStroke")
    st.Color = PINK
    st.Thickness = 1.5
    st.Parent = frame
    w.frame = frame

    local head = Instance.new("Frame")
    head.Size = UDim2.new(1, 0, 0, headH)
    head.BackgroundColor3 = PANEL
    head.BorderSizePixel = 0
    head.Active = true
    head.Parent = frame
    Instance.new("UICorner", head).CornerRadius = UDim.new(0, 12)

    local function hl(text, pos, size, align)
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Position = pos
        l.Size = size
        l.Text = text
        l.TextColor3 = WHITE
        l.Font = Enum.Font.GothamBold
        l.TextSize = 13
        l.TextXAlignment = align
        l.TextTruncate = Enum.TextTruncate.AtEnd
        l.Parent = head
        return l
    end
    hl(title, UDim2.fromOffset(10, 0), UDim2.new(1, -86, 1, 0), Enum.TextXAlignment.Left)
    local scoreLbl = Instance.new("TextLabel")
    scoreLbl.BackgroundTransparency = 1
    scoreLbl.Position = UDim2.fromOffset(8, headH)
    scoreLbl.Size = UDim2.new(1, -16, 0, statusH)
    scoreLbl.Text = ""
    scoreLbl.TextColor3 = Color3.fromRGB(255, 220, 120)
    scoreLbl.Font = Enum.Font.GothamBold
    scoreLbl.TextSize = 12
    scoreLbl.TextXAlignment = Enum.TextXAlignment.Center
    scoreLbl.TextTruncate = Enum.TextTruncate.AtEnd
    scoreLbl.Parent = frame
    w.setScore = function(t) if not w.dead then scoreLbl.Text = tostring(t) end end

    local function hbtn(txt, x, cb)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(30, 26)
        b.Position = UDim2.new(1, x, 0, 4)
        b.BackgroundColor3 = PURPLE
        b.Text = txt
        b.TextColor3 = WHITE
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.Parent = head
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        b.Activated:Connect(cb)
        return b
    end
    hbtn("↻", -70, function() if w.restart then w.restart() end end)
    hbtn("✖", -36, closeWin)
    makeDraggable(head, frame)

    local board = Instance.new("Frame")
    board.Size = UDim2.fromOffset(pw, ph)
    board.Position = UDim2.fromOffset(math.floor((winW - pw) / 2), headH + statusH + 2)
    board.BackgroundColor3 = Color3.fromRGB(14, 10, 28)
    board.BorderSizePixel = 0
    board.ClipsDescendants = true
    board.Active = true
    board.Parent = frame
    Instance.new("UICorner", board).CornerRadius = UDim.new(0, 8)
    w.board = board

    -- helper gambar (koordinat logis)
    function w.P(f, x, y, ww, hh)
        f.Position = UDim2.fromScale(x / bw, y / bh)
        f.Size = UDim2.fromScale(ww / bw, hh / bh)
    end
    function w.R(par, x, y, ww, hh, col, round)
        local f = Instance.new("Frame")
        f.BorderSizePixel = 0
        f.BackgroundColor3 = col or WHITE
        w.P(f, x, y, ww, hh)
        f.Parent = par or board
        if round then Instance.new("UICorner", f).CornerRadius = UDim.new(round, 0) end
        return f
    end
    function w.T(par, text, x, y, ww, hh, col)
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Text = text
        l.TextColor3 = col or WHITE
        l.Font = Enum.Font.GothamBold
        l.TextScaled = true
        w.P(l, x, y, ww, hh)
        l.Parent = par or board
        return l
    end
    function w.clearOverlay()
        local o = board:FindFirstChild("Overlay")
        if o then o:Destroy() end
        w.finished = false
    end
    function w.over(msg, newBest)
        w.finished = true
        local o = Instance.new("Frame")
        o.Name = "Overlay"
        o.Size = UDim2.fromScale(1, 1)
        o.BackgroundColor3 = Color3.new(0, 0, 0)
        o.BackgroundTransparency = 0.35
        o.BorderSizePixel = 0
        o.ZIndex = 50
        o.Active = true
        o.Parent = board
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Size = UDim2.fromScale(0.9, 0.4)
        l.Position = UDim2.fromScale(0.05, 0.12)
        l.Text = msg .. (newBest and "\n🏆 REKOR BARU!" or "")
        l.TextColor3 = WHITE
        l.Font = Enum.Font.GothamBold
        l.TextScaled = true
        l.ZIndex = 51
        l.Parent = o
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromScale(0.6, 0.16)
        b.Position = UDim2.fromScale(0.2, 0.62)
        b.BackgroundColor3 = Color3.fromRGB(40, 150, 90)
        b.Text = "↻  Main lagi"
        b.TextColor3 = WHITE
        b.Font = Enum.Font.GothamBold
        b.TextScaled = true
        b.ZIndex = 52
        b.Parent = o
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
        b.Activated:Connect(function() if w.restart then w.restart() end end)
    end
    function w.loop(fn)
        local c = RunService.Heartbeat:Connect(function(dt)
            if w.dead then return end
            local ok, err = pcall(fn, math.min(dt, 0.05))
            if not ok then warn("[DiiUi HUB] game: " .. tostring(err)) end
        end)
        w.conns[#w.conns + 1] = c
    end

    local function press(key, down)
        if w.dead then return end
        if key == "Restart" then
            if down and w.restart then w.restart() end
            return
        end
        w.held[key] = down or nil
        if w.onKey then
            local ok, err = pcall(w.onKey, key, down)
            if not ok then warn("[DiiUi HUB] game key: " .. tostring(err)) end
        end
    end
    w.press = press

    -- tombol layar (HP)
    if pad ~= "none" then
        local py = headH + statusH + ph + 8
        local defs
        if pad == "dpad" then
            defs = {{"◀", "Left"}, {"▲", "Up"}, {"▼", "Down"}, {"▶", "Right"}}
        elseif pad == "lr" then
            defs = {{"◀", "Left"}, {"●", "Action"}, {"▶", "Right"}}
        elseif pad == "ud" then
            defs = {{"⬆  LOMPAT", "Action"}, {"⬇  TUNDUK", "Down"}}
        else
            defs = {{"👆  TAP / AKSI", "Action"}}
        end
        local n = #defs
        local gap = 6
        local bwid = (winW - 16 - gap * (n - 1)) / n
        for i, d in ipairs(defs) do
            local b = Instance.new("TextButton")
            b.Size = UDim2.fromOffset(bwid, 40)
            b.Position = UDim2.fromOffset(8 + (i - 1) * (bwid + gap), py)
            b.BackgroundColor3 = Color3.fromRGB(65, 39, 105)
            b.Text = d[1]
            b.TextColor3 = WHITE
            b.Font = Enum.Font.GothamBold
            b.TextSize = 16
            b.Parent = frame
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
            b.InputBegan:Connect(function(inp) if isPointer(inp) then press(d[2], true) end end)
            b.InputEnded:Connect(function(inp) if isPointer(inp) then press(d[2], false) end end)
        end
    end

    -- keyboard (menahan tombol WASD agar karakter tidak ikut jalan saat bermain)
    pcall(function()
        CAS:BindActionAtPriority("DiiGameKeys", function(_, state, input)
            local k = KEYMAP[input.KeyCode]
            if not k then return Enum.ContextActionResult.Pass end
            if state == Enum.UserInputState.Begin then press(k, true)
            elseif state == Enum.UserInputState.End then press(k, false) end
            return Enum.ContextActionResult.Sink
        end, false, Enum.ContextActionPriority.High.Value + 50, unpack(KEYLIST))
    end)

    -- ketuk papan = aksi, geser papan = arah (swipe) bila diaktifkan
    local downPos
    board.InputBegan:Connect(function(inp)
        if not isPointer(inp) then return end
        downPos = inp.Position
        if w.onTap then pcall(w.onTap, inp.Position, true) end
    end)
    board.InputEnded:Connect(function(inp)
        if not isPointer(inp) or not downPos then return end
        local d = inp.Position - downPos
        downPos = nil
        if w.swipe and d.Magnitude > 24 then
            local key
            if math.abs(d.X) > math.abs(d.Y) then key = d.X > 0 and "Right" or "Left"
            else key = d.Y > 0 and "Down" or "Up" end
            press(key, true)
            press(key, false)
        elseif w.onTap then
            pcall(w.onTap, inp.Position, false)
        end
    end)

    cur = w
    return w
end

local function pct(w, v) return v * (w.board.AbsoluteSize.X / w.W) end

--==================================================
-- 1) NEON SNAKE
--==================================================
local function gameSnake()
    local w = openWin("snake", "🐍 Neon Snake", 320, 320, "dpad")
    local N, cs = 16, 20
    local cells = {}
    for y = 0, N - 1 do
        for x = 0, N - 1 do
            cells[y * N + x + 1] = w.R(w.board, x * cs, y * cs, cs - 1, cs - 1, Color3.fromRGB(24, 18, 44), 0.2)
        end
    end
    local BASE = Color3.fromRGB(24, 18, 44)
    local snake, dir, ndir, food, gold, score, interval, acc, alive
    local function free(x, y)
        for _, s in ipairs(snake) do if s.x == x and s.y == y then return false end end
        return true
    end
    local function spawn()
        for _ = 1, 200 do
            local x, y = math.random(0, N - 1), math.random(0, N - 1)
            if free(x, y) and not (gold and gold.x == x and gold.y == y) then return {x = x, y = y} end
        end
        return {x = 0, y = 0}
    end
    local function draw()
        for i = 1, #cells do cells[i].BackgroundColor3 = BASE end
        if food then cells[food.y * N + food.x + 1].BackgroundColor3 = Color3.fromRGB(255, 70, 110) end
        if gold then cells[gold.y * N + gold.x + 1].BackgroundColor3 = Color3.fromRGB(255, 210, 40) end
        local t = os.clock()
        for i, s in ipairs(snake) do
            local c = cells[s.y * N + s.x + 1]
            if i == 1 then c.BackgroundColor3 = Color3.new(1, 1, 1)
            else c.BackgroundColor3 = Color3.fromHSV((t * 0.2 + i * 0.03) % 1, 0.75, 1) end
        end
    end
    local function init()
        w.clearOverlay()
        snake = {{x = 8, y = 8}, {x = 7, y = 8}, {x = 6, y = 8}}
        dir, ndir = {x = 1, y = 0}, {x = 1, y = 0}
        gold = nil
        food = spawn()
        score, interval, acc, alive = 0, 0.15, 0, true
        w.setScore("Skor 0   🏆 " .. tostring(HS.snake or 0))
        draw()
    end
    w.restart = init
    w.onKey = function(key, down)
        if not down then return end
        if key == "Left" and dir.x == 0 then ndir = {x = -1, y = 0}
        elseif key == "Right" and dir.x == 0 then ndir = {x = 1, y = 0}
        elseif key == "Up" and dir.y == 0 then ndir = {x = 0, y = -1}
        elseif key == "Down" and dir.y == 0 then ndir = {x = 0, y = 1} end
    end
    w.swipe = true
    w.loop(function(dt)
        if not alive then return end
        acc = acc + dt
        if gold and os.clock() > gold.exp then gold = nil end
        while acc >= interval and alive do
            acc = acc - interval
            dir = ndir
            local h = snake[1]
            local nx, ny = (h.x + dir.x) % N, (h.y + dir.y) % N
            local grow, bonus = false, 0
            if food and nx == food.x and ny == food.y then
                grow, bonus = true, 1
                food = nil
            elseif gold and nx == gold.x and ny == gold.y then
                grow, bonus = true, 5
                gold = nil
            end
            local lim = grow and #snake or #snake - 1
            for i = 1, lim do
                if snake[i].x == nx and snake[i].y == ny then alive = false end
            end
            if not alive then
                local nb = submit("snake", score)
                w.over("💀 Game Over\nSkor " .. score, nb and score > 0)
                break
            end
            table.insert(snake, 1, {x = nx, y = ny})
            if not grow then table.remove(snake) end
            if grow then
                score = score + bonus
                interval = math.max(0.06, interval - 0.004)
                if not food then food = spawn() end
                if not gold and math.random() < 0.18 then
                    gold = spawn()
                    gold.exp = os.clock() + 6
                end
                w.setScore("Skor " .. score .. "   🏆 " .. tostring(math.max(HS.snake or 0, score)))
            end
        end
        draw()
    end)
    init()
end

--==================================================
-- 2) FLAPPY DII
--==================================================
local function gameFlappy()
    local w = openWin("flappy", "🐤 Flappy Dii", 300, 420, "tap")
    w.board.BackgroundColor3 = Color3.fromRGB(70, 160, 230)
    local PW, GAP, SP = 46, 124, 170
    local pipes = {}
    for i = 1, 3 do
        pipes[i] = {
            top = w.R(w.board, 0, 0, PW, 10, Color3.fromRGB(70, 190, 90)),
            bot = w.R(w.board, 0, 0, PW, 10, Color3.fromRGB(70, 190, 90)),
            x = 0, gy = 200, scored = false,
        }
    end
    local ground = w.R(w.board, 0, 392, 300, 28, Color3.fromRGB(120, 205, 90))
    ground.ZIndex = 5
    local bird = w.T(w.board, "🐤", 70, 200, 28, 28)
    bird.ZIndex = 6
    local by, vy, started, alive, score
    local function layout()
        for _, p in ipairs(pipes) do
            w.P(p.top, p.x, 0, PW, p.gy - GAP / 2)
            w.P(p.bot, p.x, p.gy + GAP / 2, PW, 392 - (p.gy + GAP / 2))
        end
        w.P(bird, 70, by, 28, 28)
        bird.Rotation = math.clamp(vy * 0.12, -25, 70)
    end
    local function init()
        w.clearOverlay()
        by, vy, started, alive, score = 200, 0, false, true, 0
        for i, p in ipairs(pipes) do
            p.x = 340 + (i - 1) * SP
            p.gy = math.random(110, 280)
            p.scored = false
        end
        w.setScore("Skor 0   🏆 " .. tostring(HS.flappy or 0))
        layout()
    end
    w.restart = init
    local function flap()
        if w.finished then return end
        started = true
        vy = -310
    end
    w.onKey = function(key, down)
        if down and (key == "Action" or key == "Up") then flap() end
    end
    w.onTap = function(_, isDown) if isDown then flap() end end
    w.loop(function(dt)
        if not alive then return end
        if not started then
            by = 200 + math.sin(os.clock() * 5) * 8
            layout()
            return
        end
        vy = vy + 900 * dt
        by = by + vy * dt
        local sp = 100 + score * 2
        for _, p in ipairs(pipes) do
            p.x = p.x - sp * dt
            if p.x < -PW then
                p.x = p.x + 3 * SP
                p.gy = math.random(110, 280)
                p.scored = false
            end
            if not p.scored and p.x + PW < 70 then
                p.scored = true
                score = score + 1
                w.setScore("Skor " .. score .. "   🏆 " .. tostring(math.max(HS.flappy or 0, score)))
            end
            if 70 + 24 > p.x and 70 + 4 < p.x + PW then
                if by + 4 < p.gy - GAP / 2 or by + 24 > p.gy + GAP / 2 then alive = false end
            end
        end
        if by + 26 >= 392 then by = 366 alive = false end
        if by < -20 then by = -20 vy = 0 end
        layout()
        if not alive then
            local nb = submit("flappy", score)
            w.over("💥 Game Over\nSkor " .. score, nb and score > 0)
        end
    end)
    init()
end

--==================================================
-- 3) 2048
--==================================================
local function game2048()
    local w = openWin("g2048", "🔢 2048", 300, 300, "dpad")
    w.board.BackgroundColor3 = Color3.fromRGB(40, 30, 64)
    local COL = {
        [0] = Color3.fromRGB(58, 46, 90), [2] = Color3.fromRGB(238, 228, 218), [4] = Color3.fromRGB(237, 224, 200),
        [8] = Color3.fromRGB(242, 177, 121), [16] = Color3.fromRGB(245, 149, 99), [32] = Color3.fromRGB(246, 124, 95),
        [64] = Color3.fromRGB(246, 94, 59), [128] = Color3.fromRGB(237, 207, 114), [256] = Color3.fromRGB(237, 204, 97),
        [512] = Color3.fromRGB(237, 200, 80), [1024] = Color3.fromRGB(237, 197, 63), [2048] = Color3.fromRGB(237, 194, 46),
    }
    local tiles = {}
    for r = 1, 4 do
        tiles[r] = {}
        for c = 1, 4 do
            local f = w.R(w.board, 8 + (c - 1) * 73, 8 + (r - 1) * 73, 67, 67, COL[0], 0.12)
            local t = w.T(f, "", 0.05, 0.15, 0.9, 0.7)
            t.Position = UDim2.fromScale(0.05, 0.15)
            t.Size = UDim2.fromScale(0.9, 0.7)
            tiles[r][c] = {f = f, t = t}
        end
    end
    local g, score, won, over
    local function draw()
        for r = 1, 4 do
            for c = 1, 4 do
                local v = g[r][c]
                local cell = tiles[r][c]
                cell.f.BackgroundColor3 = COL[v] or Color3.fromRGB(60, 58, 50)
                cell.t.Text = v > 0 and tostring(v) or ""
                cell.t.TextColor3 = (v <= 4) and Color3.fromRGB(110, 100, 90) or Color3.new(1, 1, 1)
            end
        end
        w.setScore("Skor " .. score .. "   🏆 " .. tostring(math.max(HS.g2048 or 0, score)))
    end
    local function spawn()
        local e = {}
        for r = 1, 4 do for c = 1, 4 do if g[r][c] == 0 then e[#e + 1] = {r, c} end end end
        if #e == 0 then return end
        local p = e[math.random(#e)]
        g[p[1]][p[2]] = (math.random() < 0.9) and 2 or 4
    end
    local function slideLine(l)
        local t = {}
        for i = 1, 4 do if l[i] ~= 0 then t[#t + 1] = l[i] end end
        local out, gain, i = {}, 0, 1
        while i <= #t do
            if t[i + 1] and t[i + 1] == t[i] then
                out[#out + 1] = t[i] * 2
                gain = gain + t[i] * 2
                i = i + 2
            else
                out[#out + 1] = t[i]
                i = i + 1
            end
        end
        for k = #out + 1, 4 do out[k] = 0 end
        return out, gain
    end
    local function rc(dir, k, j)
        if dir == 1 then return k, j
        elseif dir == 2 then return k, 5 - j
        elseif dir == 3 then return j, k
        else return 5 - j, k end
    end
    local function move(dir)
        local moved, total = false, 0
        for k = 1, 4 do
            local line = {}
            for j = 1, 4 do
                local r, c = rc(dir, k, j)
                line[j] = g[r][c]
            end
            local out, gain = slideLine(line)
            total = total + gain
            for j = 1, 4 do
                local r, c = rc(dir, k, j)
                if g[r][c] ~= out[j] then moved = true end
                g[r][c] = out[j]
            end
        end
        return moved, total
    end
    local function canMove()
        for r = 1, 4 do
            for c = 1, 4 do
                if g[r][c] == 0 then return true end
                if c < 4 and g[r][c] == g[r][c + 1] then return true end
                if r < 4 and g[r][c] == g[r + 1][c] then return true end
            end
        end
        return false
    end
    local function init()
        w.clearOverlay()
        g = {}
        for r = 1, 4 do g[r] = {0, 0, 0, 0} end
        score, won, over = 0, false, false
        spawn() spawn()
        draw()
    end
    w.restart = init
    w.swipe = true
    w.onKey = function(key, down)
        if not down or w.finished then return end
        local dir = ({Left = 1, Right = 2, Up = 3, Down = 4})[key]
        if not dir then return end
        local moved, gain = move(dir)
        if moved then
            score = score + gain
            spawn()
            draw()
            local mx = 0
            for r = 1, 4 do for c = 1, 4 do mx = math.max(mx, g[r][c]) end end
            if mx >= 2048 and not won then won = true toast("🎉 2048 tercapai! Lanjut terus!") end
            if not canMove() then
                local nb = submit("g2048", score)
                w.over("Game Over\nSkor " .. score, nb and score > 0)
            end
        end
    end
    init()
end

--==================================================
-- 4) TETRIS
--==================================================
local function gameTetris()
    local w = openWin("tetris", "🧱 Tetris", 200, 400, "dpad")
    local CW, CH = 10, 20
    local cs = 20
    local cells = {}
    for y = 1, CH do
        for x = 1, CW do
            cells[(y - 1) * CW + x] = w.R(w.board, (x - 1) * cs, (y - 1) * cs, cs - 1, cs - 1, Color3.fromRGB(22, 17, 40))
        end
    end
    local EMPTY = Color3.fromRGB(22, 17, 40)
    local SHAPES = {
        I = {{-1, 0}, {0, 0}, {1, 0}, {2, 0}}, O = {{0, 0}, {1, 0}, {0, 1}, {1, 1}},
        T = {{-1, 0}, {0, 0}, {1, 0}, {0, 1}}, S = {{0, 0}, {1, 0}, {-1, 1}, {0, 1}},
        Z = {{-1, 0}, {0, 0}, {0, 1}, {1, 1}}, J = {{-1, 0}, {0, 0}, {1, 0}, {-1, 1}},
        L = {{-1, 0}, {0, 0}, {1, 0}, {1, 1}},
    }
    local COLORS = {
        I = Color3.fromRGB(80, 220, 255), O = Color3.fromRGB(255, 220, 60), T = Color3.fromRGB(190, 90, 255),
        S = Color3.fromRGB(90, 230, 110), Z = Color3.fromRGB(255, 80, 90), J = Color3.fromRGB(80, 120, 255),
        L = Color3.fromRGB(255, 160, 60),
    }
    local KINDS = {"I", "O", "T", "S", "Z", "J", "L"}
    local b, piece, nextKind, score, lines, level, acc, alive, rep
    local function newPiece(kind)
        local o = {}
        for i, p in ipairs(SHAPES[kind]) do o[i] = {p[1], p[2]} end
        return {kind = kind, o = o, x = 5, y = 1}
    end
    local function valid(o, px, py)
        for _, p in ipairs(o) do
            local x, y = px + p[1], py + p[2]
            if x < 1 or x > CW or y > CH then return false end
            if y >= 1 and b[y][x] ~= 0 then return false end
        end
        return true
    end
    local function rotated(o)
        local r = {}
        for i, p in ipairs(o) do r[i] = {-p[2], p[1]} end
        return r
    end
    local function bag() return KINDS[math.random(#KINDS)] end
    local function draw()
        for y = 1, CH do
            for x = 1, CW do
                local v = b[y][x]
                cells[(y - 1) * CW + x].BackgroundColor3 = (v == 0) and EMPTY or COLORS[v]
            end
        end
        if piece then
            local gy = piece.y
            while valid(piece.o, piece.x, gy + 1) do gy = gy + 1 end
            for _, p in ipairs(piece.o) do
                local x, y = piece.x + p[1], gy + p[2]
                if y >= 1 and y <= CH then
                    cells[(y - 1) * CW + x].BackgroundColor3 = COLORS[piece.kind]:Lerp(EMPTY, 0.7)
                end
            end
            for _, p in ipairs(piece.o) do
                local x, y = piece.x + p[1], piece.y + p[2]
                if y >= 1 and y <= CH and x >= 1 and x <= CW then
                    cells[(y - 1) * CW + x].BackgroundColor3 = COLORS[piece.kind]
                end
            end
        end
        w.setScore("Skor " .. score .. " | Baris " .. lines .. " | Next " .. tostring(nextKind) .. " | 🏆 " .. tostring(math.max(HS.tetris or 0, score)))
    end
    local function spawn()
        piece = newPiece(nextKind)
        nextKind = bag()
        if not valid(piece.o, piece.x, piece.y) then
            alive = false
            local nb = submit("tetris", score)
            w.over("Game Over\nSkor " .. score, nb and score > 0)
        end
    end
    local function lock()
        for _, p in ipairs(piece.o) do
            local x, y = piece.x + p[1], piece.y + p[2]
            if y >= 1 then b[y][x] = piece.kind end
        end
        local cleared = 0
        local y = CH
        while y >= 1 do
            local full = true
            for x = 1, CW do if b[y][x] == 0 then full = false break end end
            if full then
                table.remove(b, y)
                table.insert(b, 1, {0, 0, 0, 0, 0, 0, 0, 0, 0, 0})
                cleared = cleared + 1
            else
                y = y - 1
            end
        end
        if cleared > 0 then
            lines = lines + cleared
            score = score + ({100, 300, 500, 800})[cleared] * level
            level = math.floor(lines / 10) + 1
        end
        spawn()
    end
    local function tryMove(dx, dy)
        if valid(piece.o, piece.x + dx, piece.y + dy) then
            piece.x = piece.x + dx
            piece.y = piece.y + dy
            return true
        end
        return false
    end
    local function init()
        w.clearOverlay()
        b = {}
        for y = 1, CH do b[y] = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0} end
        score, lines, level, acc, alive, rep = 0, 0, 1, 0, true, 0
        nextKind = bag()
        spawn()
        draw()
    end
    w.restart = init
    w.onKey = function(key, down)
        if not down or not alive or not piece then return end
        if key == "Left" then tryMove(-1, 0) rep = 0.18
        elseif key == "Right" then tryMove(1, 0) rep = 0.18
        elseif key == "Up" and piece.kind ~= "O" then
            local r = rotated(piece.o)
            for _, k in ipairs({0, -1, 1, -2, 2}) do
                if valid(r, piece.x + k, piece.y) then
                    piece.o = r
                    piece.x = piece.x + k
                    break
                end
            end
        elseif key == "Action" then
            local n = 0
            while tryMove(0, 1) do n = n + 1 end
            score = score + n * 2
            lock()
        end
        draw()
    end
    w.loop(function(dt)
        if not alive then return end
        local changed = false
        if w.held.Left or w.held.Right then
            rep = rep - dt
            if rep <= 0 then
                rep = 0.055
                if tryMove(w.held.Left and -1 or 1, 0) then changed = true end
            end
        end
        local iv = math.max(0.07, 0.8 - (level - 1) * 0.07)
        if w.held.Down then iv = math.min(iv, 0.05) end
        acc = acc + dt
        if acc >= iv then
            acc = 0
            if not tryMove(0, 1) then lock() elseif w.held.Down then score = score + 1 end
            changed = true
        end
        if changed then draw() end
    end)
    init()
end

--==================================================
-- 5) MEMORY MATCH
--==================================================
local function gameMemory()
    local w = openWin("memory", "🃏 Memory Match", 300, 300, "none")
    w.board.BackgroundColor3 = Color3.fromRGB(30, 22, 52)
    local EMO = {"🐶", "🐱", "🦊", "🐼", "🐸", "🦄", "🐙", "🍕", "🍩", "⚽", "🚀", "🎸", "💎", "🔥", "🌈", "👑"}
    local cards, first, lock, moves, matched, t0, done = {}, nil, false, 0, 0, nil, false
    for i = 1, 16 do
        local r, c = math.floor((i - 1) / 4), (i - 1) % 4
        local b = Instance.new("TextButton")
        b.Text = "❓"
        b.TextScaled = true
        b.Font = Enum.Font.GothamBold
        b.TextColor3 = WHITE
        b.BackgroundColor3 = PURPLE
        b.AutoButtonColor = true
        w.P(b, 8 + c * 73, 8 + r * 73, 67, 67)
        b.Parent = w.board
        Instance.new("UICorner", b).CornerRadius = UDim.new(0.14, 0)
        cards[i] = {b = b, v = "", up = false, ok = false}
    end
    local function show(i, up)
        local cd = cards[i]
        cd.up = up
        cd.b.Text = up and cd.v or "❓"
        cd.b.BackgroundColor3 = cd.ok and Color3.fromRGB(40, 150, 90) or (up and Color3.fromRGB(70, 60, 120) or PURPLE)
    end
    local function status()
        local t = t0 and math.floor(os.clock() - t0) or 0
        w.setScore("Langkah " .. moves .. " | ⏱ " .. t .. "s | 🏆 " .. tostring(HS.memory or "-"))
    end
    local function init()
        w.clearOverlay()
        local pool = {}
        local idx = {}
        for i = 1, #EMO do idx[i] = i end
        for i = #idx, 2, -1 do local j = math.random(i) idx[i], idx[j] = idx[j], idx[i] end
        for i = 1, 8 do pool[#pool + 1] = EMO[idx[i]] pool[#pool + 1] = EMO[idx[i]] end
        for i = #pool, 2, -1 do local j = math.random(i) pool[i], pool[j] = pool[j], pool[i] end
        for i = 1, 16 do
            cards[i].v, cards[i].ok, cards[i].up = pool[i], false, false
            show(i, false)
        end
        first, lock, moves, matched, t0, done = nil, false, 0, 0, nil, false
        status()
    end
    w.restart = init
    for i = 1, 16 do
        cards[i].b.Activated:Connect(function()
            if lock or done or cards[i].up or cards[i].ok then return end
            t0 = t0 or os.clock()
            show(i, true)
            if not first then first = i return end
            local a, bb = first, i
            first = nil
            moves = moves + 1
            if cards[a].v == cards[bb].v then
                cards[a].ok, cards[bb].ok = true, true
                show(a, true) show(bb, true)
                matched = matched + 1
                if matched == 8 then
                    done = true
                    local nb = submit("memory", moves, true)
                    w.over("🎉 Selesai!\n" .. moves .. " langkah, " .. math.floor(os.clock() - t0) .. " detik", nb)
                end
            else
                lock = true
                task.delay(0.7, function()
                    if w.dead then return end
                    show(a, false) show(bb, false)
                    lock = false
                end)
            end
            status()
        end)
    end
    w.loop(function() if t0 and not done then status() end end)
    init()
end

--==================================================
-- 6) WHACK-A-MOLE
--==================================================
local function gameWhack()
    local w = openWin("whack", "🔨 Whack-a-Mole", 300, 300, "none")
    w.board.BackgroundColor3 = Color3.fromRGB(60, 120, 60)
    local holes = {}
    local score, combo, tleft, spawnT, running, elapsed
    for i = 1, 9 do
        local r, c = math.floor((i - 1) / 3), (i - 1) % 3
        local b = Instance.new("TextButton")
        b.Text = "🕳"
        b.TextScaled = true
        b.Font = Enum.Font.GothamBold
        b.TextColor3 = WHITE
        b.BackgroundColor3 = Color3.fromRGB(95, 60, 35)
        b.AutoButtonColor = false
        w.P(b, 12 + c * 96, 12 + r * 96, 88, 88)
        b.Parent = w.board
        Instance.new("UICorner", b).CornerRadius = UDim.new(0.5, 0)
        holes[i] = {b = b, kind = nil, t = 0}
    end
    local ICON = {mole = "🐹", gold = "💎", bomb = "💣"}
    local function paint(i, col)
        local h = holes[i]
        h.b.Text = h.kind and ICON[h.kind] or "🕳"
        h.b.BackgroundColor3 = col or (h.kind and Color3.fromRGB(150, 100, 55) or Color3.fromRGB(95, 60, 35))
    end
    local function status()
        w.setScore("Skor " .. score .. " | Combo x" .. combo .. " | ⏱ " .. math.ceil(math.max(tleft, 0)) .. " | 🏆 " .. tostring(HS.whack or 0))
    end
    local function init()
        w.clearOverlay()
        score, combo, tleft, spawnT, running, elapsed = 0, 0, 30, 0.4, true, 0
        for i = 1, 9 do holes[i].kind = nil paint(i) end
        status()
    end
    w.restart = init
    for i = 1, 9 do
        holes[i].b.Activated:Connect(function()
            if not running then return end
            local h = holes[i]
            if not h.kind then
                combo = 0
                paint(i, Color3.fromRGB(150, 60, 60))
                task.delay(0.15, function() if not w.dead then paint(i) end end)
            else
                local k = h.kind
                h.kind = nil
                if k == "bomb" then
                    score = math.max(0, score - 5)
                    combo = 0
                    paint(i, Color3.fromRGB(200, 40, 40))
                else
                    combo = combo + 1
                    score = score + ((k == "gold") and 5 or 1) + math.floor(combo / 5)
                    paint(i, Color3.fromRGB(70, 200, 100))
                end
                task.delay(0.15, function() if not w.dead then paint(i) end end)
            end
            status()
        end)
    end
    w.loop(function(dt)
        if not running then return end
        tleft = tleft - dt
        elapsed = elapsed + dt
        spawnT = spawnT - dt
        for i, h in ipairs(holes) do
            if h.kind then
                h.t = h.t - dt
                if h.t <= 0 then
                    if h.kind == "mole" or h.kind == "gold" then combo = 0 end
                    h.kind = nil
                    paint(i)
                end
            end
        end
        if spawnT <= 0 then
            spawnT = math.max(0.3, 0.8 - elapsed * 0.012)
            local e = {}
            for i, h in ipairs(holes) do if not h.kind then e[#e + 1] = i end end
            if #e > 0 then
                local i = e[math.random(#e)]
                local r = math.random()
                holes[i].kind = (r < 0.68) and "mole" or ((r < 0.82) and "gold" or "bomb")
                holes[i].t = math.max(0.45, 1.1 - elapsed * 0.014)
                paint(i)
            end
        end
        status()
        if tleft <= 0 then
            running = false
            for i, h in ipairs(holes) do h.kind = nil paint(i) end
            local nb = submit("whack", score)
            w.over("⏱ Waktu habis!\nSkor " .. score, nb and score > 0)
        end
    end)
    init()
end

--==================================================
-- 7) BREAKOUT
--==================================================
local function gameBreakout()
    local w = openWin("breakout", "🧨 Breakout", 320, 400, "lr")
    local PWID, PH, PY = 66, 10, 372
    local paddle = w.R(w.board, 127, PY, PWID, PH, Color3.fromRGB(120, 200, 255), 0.5)
    local ballF = w.R(w.board, 0, 0, 10, 10, Color3.new(1, 1, 1), 0.5)
    local bricks = {}
    local px, bx, by, vx, vy, speed, stuck, lives, score, level, alive
    local function buildBricks()
        for _, br in ipairs(bricks) do br.f:Destroy() end
        bricks = {}
        for r = 0, 4 do
            for c = 0, 7 do
                local f = w.R(w.board, 8 + c * 38, 44 + r * 18, 34, 14, Color3.fromHSV((r * 0.12 + level * 0.07) % 1, 0.7, 1), 0.2)
                bricks[#bricks + 1] = {f = f, x = 8 + c * 38, y = 44 + r * 18, w = 34, h = 14, alive = true}
            end
        end
    end
    local function status()
        w.setScore("Skor " .. score .. " | ❤ " .. lives .. " | Lv " .. level .. " | 🏆 " .. tostring(math.max(HS.breakout or 0, score)))
    end
    local function stick()
        stuck = true
        vx, vy = 0, 0
    end
    local function launch()
        if not stuck then return end
        stuck = false
        local a = math.rad(math.random(-25, 25))
        vx, vy = math.sin(a) * speed, -math.cos(a) * speed
    end
    local function init()
        w.clearOverlay()
        px, lives, score, level, speed, alive = 127, 3, 0, 1, 230, true
        buildBricks()
        stick()
        status()
    end
    w.restart = init
    w.onKey = function(key, down)
        if down and key == "Action" then launch() end
    end
    w.onTap = function(pos, isDown)
        if isDown then launch() end
    end
    -- geser jari / mouse di papan = gerakkan paddle
    local function follow(inp)
        local sc = w.board.AbsoluteSize.X / w.W
        local rel = (inp.Position.X - w.board.AbsolutePosition.X) / sc
        px = math.clamp(rel - PWID / 2, 0, w.W - PWID)
    end
    w.conns[#w.conns + 1] = w.board.InputChanged:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
            follow(inp)
        end
    end)
    w.loop(function(dt)
        if not alive then return end
        if w.held.Left then px = px - 300 * dt end
        if w.held.Right then px = px + 300 * dt end
        px = math.clamp(px, 0, w.W - PWID)
        w.P(paddle, px, PY, PWID, PH)
        if stuck then
            bx, by = px + PWID / 2 - 5, PY - 12
        else
            bx, by = bx + vx * dt, by + vy * dt
            if bx < 0 then bx = 0 vx = math.abs(vx) end
            if bx > w.W - 10 then bx = w.W - 10 vx = -math.abs(vx) end
            if by < 0 then by = 0 vy = math.abs(vy) end
            if vy > 0 and by + 10 >= PY and by + 10 <= PY + PH + 8 and bx + 10 >= px and bx <= px + PWID then
                local rel = math.clamp((bx + 5 - (px + PWID / 2)) / (PWID / 2), -1, 1)
                local a = rel * math.rad(62)
                vx, vy = math.sin(a) * speed, -math.cos(a) * speed
                by = PY - 10
            end
            for _, br in ipairs(bricks) do
                if br.alive and bx + 10 > br.x and bx < br.x + br.w and by + 10 > br.y and by < br.y + br.h then
                    br.alive = false
                    br.f:Destroy()
                    local ox = math.min(bx + 10 - br.x, br.x + br.w - bx)
                    local oy = math.min(by + 10 - br.y, br.y + br.h - by)
                    if ox < oy then vx = -vx else vy = -vy end
                    score = score + 10
                    speed = math.min(520, speed * 1.012)
                    local m = math.sqrt(vx * vx + vy * vy)
                    if m > 0 then vx, vy = vx / m * speed, vy / m * speed end
                    status()
                    break
                end
            end
            local left = 0
            for _, br in ipairs(bricks) do if br.alive then left = left + 1 end end
            if left == 0 then
                level = level + 1
                speed = math.min(520, speed + 25)
                buildBricks()
                stick()
                toast("🎉 Level " .. level .. "!")
                status()
            end
            if by > w.H then
                lives = lives - 1
                if lives <= 0 then
                    alive = false
                    local nb = submit("breakout", score)
                    w.over("Game Over\nSkor " .. score, nb and score > 0)
                else
                    stick()
                end
                status()
            end
        end
        w.P(ballF, bx or 0, by or 0, 10, 10)
    end)
    init()
end

--==================================================
-- 8) DINO RUNNER
--==================================================
local function gameRunner()
    local w = openWin("runner", "🦖 Dii Runner", 400, 200, "ud")
    w.board.BackgroundColor3 = Color3.fromRGB(30, 24, 52)
    local GY = 164
    w.R(w.board, 0, GY, 400, 2, Color3.fromRGB(200, 180, 255))
    local clouds = {}
    for i = 1, 3 do
        clouds[i] = {l = w.T(w.board, "☁", 0, 0, 36, 24), x = i * 150, y = 20 + i * 18}
        clouds[i].l.TextTransparency = 0.5
    end
    local me = w.T(w.board, "🦖", 40, GY - 36, 36, 36)
    me.ZIndex = 3
    local y, vy, duck, dist, speed, alive, started, nextGap
    local obs = {}
    local function clearObs()
        for _, o in ipairs(obs) do o.l:Destroy() end
        obs = {}
    end
    local function status()
        w.setScore("Skor " .. math.floor(dist / 10) .. " | 🏆 " .. tostring(math.max(HS.runner or 0, math.floor(dist / 10))))
    end
    local function init()
        w.clearOverlay()
        clearObs()
        y, vy, duck, dist, speed, alive, started, nextGap = 0, 0, false, 0, 230, true, false, 300
        status()
    end
    w.restart = init
    local function jump()
        if w.finished then return end
        started = true
        if y <= 0.01 then vy = 560 end
    end
    w.onKey = function(key, down)
        if down and (key == "Action" or key == "Up") then jump() end
    end
    w.onTap = function(_, isDown) if isDown then jump() end end
    local function spawnObs()
        local r = math.random()
        local kind, txt, ow, oh, oy = "cactus", "🌵", 24, 34, 0
        if r > 0.7 and dist > 2500 then
            kind, txt, ow, oh = "bird", "🦅", 32, 22, 22 -- bird terbang rendah: tunduk atau lompat
            oy = (math.random() < 0.5) and 20 or 44
        elseif r > 0.4 then
            txt, ow = "🌵🌵", 44
        end
        local l = w.T(w.board, txt, 400, GY - oy - oh, ow, oh)
        obs[#obs + 1] = {l = l, x = 400, w = ow, h = oh, oy = oy, kind = kind}
    end
    w.loop(function(dt)
        if not alive then return end
        for _, c in ipairs(clouds) do
            c.x = c.x - 20 * dt
            if c.x < -40 then c.x = 420 end
            w.P(c.l, c.x, c.y, 36, 24)
        end
        if not started then
            w.P(me, 40, GY - 36, 36, 36)
            return
        end
        duck = w.held.Down and y <= 0.01
        vy = vy - 1500 * dt
        y = y + vy * dt
        if y < 0 then y = 0 vy = 0 end
        speed = math.min(560, 230 + dist * 0.025)
        dist = dist + speed * dt
        nextGap = nextGap - speed * dt
        if nextGap <= 0 then
            spawnObs()
            nextGap = math.random(240, 420) + speed * 0.25
        end
        local mh = duck and 20 or 36
        w.P(me, 40, GY - y - mh, 36, mh)
        local hx, hy, hw, hh = 46, GY - y - mh + 4, 24, mh - 8
        for i = #obs, 1, -1 do
            local o = obs[i]
            o.x = o.x - speed * dt
            w.P(o.l, o.x, GY - o.oy - o.h, o.w, o.h)
            if o.x < -60 then
                o.l:Destroy()
                table.remove(obs, i)
            else
                local ox, oyy = o.x + 4, GY - o.oy - o.h + 4
                if hx < ox + o.w - 8 and hx + hw > ox and hy < oyy + o.h - 8 and hy + hh > oyy then
                    alive = false
                end
            end
        end
        status()
        if not alive then
            local sc = math.floor(dist / 10)
            local nb = submit("runner", sc)
            w.over("💥 Tabrakan!\nSkor " .. sc, nb and sc > 0)
        end
    end)
    init()
end

--==================================================
-- MENU TAB
--==================================================
local LIST = {
    {id = "snake", icon = "🐍", name = "Neon Snake", desc = "Makan apel, kejar ⭐ emas, makin cepat!", fn = gameSnake},
    {id = "flappy", icon = "🐤", name = "Flappy Dii", desc = "Ketuk untuk terbang, lewati pipa.", fn = gameFlappy},
    {id = "g2048", icon = "🔢", name = "2048", desc = "Geser & gabung angka sampai 2048.", fn = game2048},
    {id = "tetris", icon = "🧱", name = "Tetris", desc = "Susun balok, hapus baris, ada ghost piece.", fn = gameTetris},
    {id = "memory", icon = "🃏", name = "Memory Match", desc = "Cocokkan 8 pasang kartu, langkah sesedikit mungkin.", fn = gameMemory, low = true},
    {id = "whack", icon = "🔨", name = "Whack-a-Mole", desc = "30 detik! Hindari 💣, kejar 💎 dan combo.", fn = gameWhack},
    {id = "breakout", icon = "🧨", name = "Breakout", desc = "Pantulkan bola, pecahkan semua bata, naik level.", fn = gameBreakout},
    {id = "runner", icon = "🦖", name = "Dii Runner", desc = "Lompat kaktus, tunduk dari burung.", fn = gameRunner},
}
Inv.gameList = LIST

Inv.gamesTab = function()
    clearContent()
    label("🎮 GAME ARCADE — 8 game seru")
    label("PC: WASD/Panah, Spasi, R = ulang. HP: tombol di bawah game, ketuk / geser papan. Jendela game bisa digeser.")
    for _, g in ipairs(LIST) do
        local best = HS[g.id]
        local bt = best and ((g.low and (tostring(best) .. " langkah")) or tostring(best)) or "-"
        button(g.icon .. "  " .. g.name .. "\n" .. g.desc .. "   🏆 " .. bt, function()
            local ok, err = pcall(g.fn)
            if not ok then
                warn("[DiiUi HUB] game: " .. tostring(err))
                toast("Game gagal dibuka: " .. tostring(err))
            end
        end, {noKey = true})
    end
    button("⏹  Tutup game yang sedang jalan", closeWin, {noKey = true})
    button("🗑  Reset semua rekor", function()
        HS = {}
        saveHS()
        toast("Rekor direset")
        Inv.gamesTab()
    end, {noKey = true})
end
end)()

--==================================================
-- DiiUi HUB V4 | GRAFIK V4 (8 grafik sinematik baru: efek Lighting + overlay layar)
-- Synthwave, Noir, Dreamcore, Matrix, Ghibli, Ash, Night Vision, Hyperspace
-- Hanya terlihat di layarmu. Tombol "Reset Graphics" di tab Graphics juga mematikan ini.
--==================================================
;(function()
local FX_PARENT = Gui.Parent
pcall(function()
    local old = FX_PARENT and FX_PARENT:FindFirstChild("DiiUiFX")
    if old then old:Destroy() end
end)
local FX = Instance.new("ScreenGui")
FX.Name = "DiiUiFX"
FX.ResetOnSpawn = false
FX.IgnoreGuiInset = true
FX.DisplayOrder = -10
FX.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
FX.Parent = FX_PARENT or LP:FindFirstChildOfClass("PlayerGui")
local Root = Instance.new("CanvasGroup")
Root.Name = "Root"
Root.BackgroundTransparency = 1
Root.Size = UDim2.fromScale(1, 1)
Root.Parent = FX

local G = {Name = nil, objs = {}, conns = {}, restore = nil, robj = nil, fov = nil}
local P = {}
local ORDER = {}

local function track(o) G.objs[#G.objs + 1] = o return o end
local function conn(c) G.conns[#G.conns + 1] = c return c end
local function setL(k, v)
    if G.restore[k] == nil then G.restore[k] = Lighting[k] end
    Lighting[k] = v
end
local function setO(o, k, v)
    G.robj[#G.robj + 1] = {o, k, o[k]}
    o[k] = v
end
local function fx(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent or Lighting
    return track(o)
end
local function atmosphere(props)
    -- matikan Atmosphere bawaan game sementara (hanya satu yang aktif)
    for _, c in ipairs(Lighting:GetChildren()) do
        if c:IsA("Atmosphere") then
            pcall(setO, c, "Density", 0)
        end
    end
    return fx("Atmosphere", props)
end
local function frame(props, parent)
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    f.BackgroundTransparency = 1
    f.Active = false
    for k, v in pairs(props) do f[k] = v end
    f.Parent = parent or Root
    return f
end
local function grad(f, rot, a, b)
    local g = Instance.new("UIGradient")
    g.Rotation = rot
    g.Transparency = NumberSequence.new(a, b)
    g.Parent = f
    return g
end
local function vignette(col, str, size)
    size = size or 0.3
    local function edge(pos, sz, rot)
        local f = frame({Position = pos, Size = sz, BackgroundColor3 = col, BackgroundTransparency = 0})
        local g = Instance.new("UIGradient")
        g.Rotation = rot
        g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1 - str), NumberSequenceKeypoint.new(1, 1)})
        g.Parent = f
    end
    edge(UDim2.fromScale(0, 0), UDim2.fromScale(size, 1), 0)
    edge(UDim2.fromScale(1 - size, 0), UDim2.fromScale(size, 1), 180)
    edge(UDim2.fromScale(0, 0), UDim2.fromScale(1, size), 90)
    edge(UDim2.fromScale(0, 1 - size), UDim2.fromScale(1, size), 270)
end
local function scanlines(alpha, step)
    local h = workspace.CurrentCamera.ViewportSize.Y
    local n = math.min(150, math.floor(h / (step or 4)))
    for i = 0, n - 1 do
        frame({Position = UDim2.fromScale(0, i / n), Size = UDim2.new(1, 0, 0, 1),
            BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = alpha})
    end
end
local function grain(count, alpha)
    local dots = {}
    for i = 1, count do
        dots[i] = frame({Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7})
    end
    local acc = 0
    conn(RunService.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.07 then return end
        acc = 0
        for _, d in ipairs(dots) do
            d.Position = UDim2.fromScale(math.random(), math.random())
            d.BackgroundTransparency = alpha + math.random() * (1 - alpha) * 0.8
        end
    end))
end

local function clear()
    for _, c in ipairs(G.conns) do pcall(function() c:Disconnect() end) end
    for _, o in ipairs(G.objs) do pcall(function() o:Destroy() end) end
    G.conns, G.objs = {}, {}
    if G.restore then
        for k, v in pairs(G.restore) do pcall(function() Lighting[k] = v end) end
    end
    if G.robj then
        for _, r in ipairs(G.robj) do pcall(function() r[1][r[2]] = r[3] end) end
    end
    G.restore, G.robj = nil, nil
    if G.fov then
        pcall(function() workspace.CurrentCamera.FieldOfView = G.fov end)
        G.fov = nil
    end
    for _, ch in ipairs(Root:GetChildren()) do pcall(function() ch:Destroy() end) end
    G.Name = nil
end

local function def(key, title, fn)
    P[key] = {title = title, fn = fn}
    ORDER[#ORDER + 1] = key
end

--------------------------------------------------
def("synth", "🌆  Synthwave Sunset (neon ungu-pink + scanline)", function()
    setL("Brightness", 2) setL("ClockTime", 19.2)
    setL("Ambient", Color3.fromRGB(110, 40, 150)) setL("OutdoorAmbient", Color3.fromRGB(160, 60, 200))
    setL("FogColor", Color3.fromRGB(90, 20, 130)) setL("FogStart", 60) setL("FogEnd", 1200)
    setL("ColorShift_Top", Color3.fromRGB(255, 80, 200))
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(255, 175, 255), Saturation = 0.5, Contrast = 0.22, Brightness = 0.02})
    fx("BloomEffect", {Intensity = 1.1, Size = 40, Threshold = 0.85})
    fx("SunRaysEffect", {Intensity = 0.18, Spread = 0.9})
    local top = frame({Size = UDim2.fromScale(1, 0.38), BackgroundColor3 = Color3.fromRGB(255, 40, 170), BackgroundTransparency = 0})
    grad(top, 90, 0.8, 1)
    local bot = frame({Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), BackgroundColor3 = Color3.fromRGB(0, 230, 255), BackgroundTransparency = 0})
    grad(bot, 270, 0.78, 1)
    scanlines(0.9, 4)
    vignette(Color3.fromRGB(70, 0, 110), 0.55, 0.28)
end)

--------------------------------------------------
def("noir", "🎞  Noir Detective (hitam-putih film + grain + letterbox)", function()
    setL("Brightness", 1.6) setL("ExposureCompensation", -0.1)
    setL("Ambient", Color3.fromRGB(70, 70, 70)) setL("OutdoorAmbient", Color3.fromRGB(90, 90, 90))
    fx("ColorCorrectionEffect", {Saturation = -1, Contrast = 0.4, Brightness = -0.02, TintColor = Color3.fromRGB(235, 235, 240)})
    fx("BloomEffect", {Intensity = 0.25, Size = 20, Threshold = 1.1})
    frame({Size = UDim2.fromScale(1, 0.085), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0})
    frame({Position = UDim2.fromScale(0, 0.915), Size = UDim2.fromScale(1, 0.085), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0})
    vignette(Color3.new(0, 0, 0), 0.8, 0.35)
    grain(70, 0.55)
end)

--------------------------------------------------
def("dream", "🌸  Dreamcore Pastel (haze pink + gelembung melayang)", function()
    setL("Brightness", 2.4) setL("ClockTime", 16.5)
    setL("Ambient", Color3.fromRGB(190, 160, 200)) setL("OutdoorAmbient", Color3.fromRGB(210, 180, 220))
    setL("ColorShift_Top", Color3.fromRGB(255, 190, 230))
    atmosphere({Density = 0.38, Offset = 0.1, Color = Color3.fromRGB(255, 205, 235), Decay = Color3.fromRGB(255, 170, 220), Glare = 0.3, Haze = 1.6})
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(255, 225, 245), Saturation = 0.25, Brightness = 0.06, Contrast = -0.05})
    fx("BloomEffect", {Intensity = 1.5, Size = 56, Threshold = 0.6})
    fx("BlurEffect", {Size = 2})
    local orbs = {}
    for i = 1, 16 do
        local sz = math.random(20, 70)
        local f = frame({Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = Color3.fromHSV(math.random(), 0.35, 1), BackgroundTransparency = 0.72})
        Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
        orbs[i] = {f = f, x = math.random(), y = math.random(), sp = math.random(15, 50) / 1000, ph = math.random() * 6}
    end
    conn(RunService.Heartbeat:Connect(function(dt)
        local t = os.clock()
        for _, o in ipairs(orbs) do
            o.y = o.y - o.sp * dt
            if o.y < -0.1 then o.y = 1.1 o.x = math.random() end
            o.f.Position = UDim2.fromScale(o.x + math.sin(t + o.ph) * 0.02, o.y)
        end
    end))
    vignette(Color3.fromRGB(255, 190, 235), 0.35, 0.25)
end)

--------------------------------------------------
def("matrix", "💚  Matrix Digital Rain (hujan kode hijau)", function()
    setL("Brightness", 1.2) setL("Ambient", Color3.fromRGB(20, 70, 30)) setL("OutdoorAmbient", Color3.fromRGB(30, 90, 40))
    setL("FogColor", Color3.fromRGB(5, 30, 10)) setL("FogStart", 30) setL("FogEnd", 700)
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(110, 255, 140), Saturation = -0.3, Contrast = 0.3, Brightness = -0.06})
    fx("BloomEffect", {Intensity = 0.7, Size = 30, Threshold = 0.9})
    local vp = workspace.CurrentCamera.ViewportSize
    local CH = "0123456789ABCDEFGHJKLMNPRSTUVXYZ<>/\\|+=*#"
    local function rnd(n)
        local t = {}
        for i = 1, n do
            local k = math.random(#CH)
            t[i] = string.sub(CH, k, k)
        end
        return table.concat(t, "\n")
    end
    local cols = {}
    local n = math.min(46, math.floor(vp.X / 16))
    for i = 1, n do
        local l = Instance.new("TextLabel")
        l.BackgroundTransparency = 1
        l.Size = UDim2.fromOffset(16, 330)
        l.Position = UDim2.fromOffset((i - 1) * (vp.X / n), -math.random(0, 600))
        l.Font = Enum.Font.Code
        l.TextSize = 14
        l.TextColor3 = Color3.fromRGB(90, 255, 130)
        l.TextYAlignment = Enum.TextYAlignment.Top
        l.Text = rnd(22)
        l.Parent = Root
        local g = Instance.new("UIGradient")
        g.Rotation = 90
        g.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.85, 0.25), NumberSequenceKeypoint.new(1, 0)})
        g.Parent = l
        cols[i] = {l = l, x = (i - 1) * (vp.X / n), y = -math.random(0, 600), sp = math.random(120, 330)}
    end
    conn(RunService.Heartbeat:Connect(function(dt)
        for _, c in ipairs(cols) do
            c.y = c.y + c.sp * dt
            if c.y > vp.Y then c.y = -330 - math.random(0, 250) end
            c.l.Position = UDim2.fromOffset(c.x, c.y)
        end
        local r = cols[math.random(#cols)]
        if r then r.l.Text = rnd(22) end
    end))
    vignette(Color3.fromRGB(0, 25, 5), 0.6, 0.25)
end)

--------------------------------------------------
def("ghibli", "☁  Ghibli Anime (langit cerah, awan, warna hidup)", function()
    setL("Brightness", 2.4) setL("ClockTime", 14.5)
    setL("Ambient", Color3.fromRGB(150, 160, 170)) setL("OutdoorAmbient", Color3.fromRGB(160, 175, 185))
    atmosphere({Density = 0.22, Offset = 0.25, Color = Color3.fromRGB(200, 225, 255), Decay = Color3.fromRGB(150, 190, 255), Glare = 0.3, Haze = 1.2})
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(255, 248, 235), Saturation = 0.35, Contrast = 0.12, Brightness = 0.03})
    fx("BloomEffect", {Intensity = 0.5, Size = 24, Threshold = 0.95})
    fx("SunRaysEffect", {Intensity = 0.12, Spread = 0.8})
    local clouds = {}
    for i = 1, 6 do
        local w = math.random(160, 280)
        local f = frame({Size = UDim2.fromOffset(w, math.random(34, 56)), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.82})
        Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
        clouds[i] = {f = f, x = math.random(), y = math.random() * 0.3, sp = math.random(8, 22) / 1000}
    end
    conn(RunService.Heartbeat:Connect(function(dt)
        for _, c in ipairs(clouds) do
            c.x = c.x + c.sp * dt
            if c.x > 1.2 then c.x = -0.3 c.y = math.random() * 0.3 end
            c.f.Position = UDim2.fromScale(c.x, c.y)
        end
    end))
    vignette(Color3.fromRGB(255, 240, 200), 0.18, 0.2)
end)

--------------------------------------------------
def("ash", "☢  Ash Apocalypse (kabut oranye + abu berjatuhan)", function()
    setL("Brightness", 1.2) setL("ClockTime", 17.2)
    setL("Ambient", Color3.fromRGB(95, 65, 50)) setL("OutdoorAmbient", Color3.fromRGB(120, 80, 60))
    setL("FogColor", Color3.fromRGB(110, 70, 50)) setL("FogStart", 20) setL("FogEnd", 600)
    atmosphere({Density = 0.55, Offset = 0, Color = Color3.fromRGB(160, 100, 70), Decay = Color3.fromRGB(120, 70, 50), Glare = 0, Haze = 2.5})
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(255, 190, 140), Saturation = -0.35, Contrast = 0.15, Brightness = -0.05})
    fx("BloomEffect", {Intensity = 0.4, Size = 24, Threshold = 0.9})
    local part = Instance.new("Part")
    part.Name = "DiiAshEmitter"
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Transparency = 1
    part.Size = Vector3.new(90, 1, 90)
    local pe = Instance.new("ParticleEmitter")
    pe.Rate = 90
    pe.Lifetime = NumberRange.new(7, 9)
    pe.Speed = NumberRange.new(1, 3)
    pe.Size = NumberSequence.new(0.25)
    pe.Color = ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.fromRGB(255, 140, 60))
    pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.3), NumberSequenceKeypoint.new(0.9, 0.5), NumberSequenceKeypoint.new(1, 1)})
    pe.Acceleration = Vector3.new(4, -3.5, 1)
    pe.LightEmission = 0.3
    pe.EmissionDirection = Enum.NormalId.Bottom
    pe.SpreadAngle = Vector2.new(25, 25)
    pe.RotSpeed = NumberRange.new(-60, 60)
    pe.Parent = part
    part.Parent = workspace
    track(part)
    conn(RunService.RenderStepped:Connect(function()
        local cam = workspace.CurrentCamera
        if cam then part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 28, 0)) end
    end))
    vignette(Color3.fromRGB(120, 30, 0), 0.5, 0.28)
end)

--------------------------------------------------
def("nvg", "🪖  Night Vision (kamera malam hijau + REC)", function()
    setL("Brightness", 2.6) setL("ExposureCompensation", 0.6)
    setL("Ambient", Color3.fromRGB(90, 170, 90)) setL("OutdoorAmbient", Color3.fromRGB(90, 170, 90))
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(80, 255, 100), Saturation = -0.7, Brightness = 0.18, Contrast = 0.35})
    fx("BloomEffect", {Intensity = 0.6, Size = 24, Threshold = 0.9})
    scanlines(0.88, 4)
    grain(80, 0.5)
    vignette(Color3.new(0, 0, 0), 0.95, 0.4)
    local rec = Instance.new("TextLabel")
    rec.BackgroundTransparency = 1
    rec.Position = UDim2.fromOffset(24, 20)
    rec.Size = UDim2.fromOffset(220, 24)
    rec.Font = Enum.Font.Code
    rec.TextSize = 16
    rec.TextXAlignment = Enum.TextXAlignment.Left
    rec.TextColor3 = Color3.fromRGB(110, 255, 130)
    rec.Parent = Root
    local function bar(x, y, w, h)
        frame({AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(110, 255, 130), BackgroundTransparency = 0.3})
    end
    bar(0.5, 0.5, 26, 2) bar(0.5, 0.5, 2, 26)
    bar(0.5, 0.5 - 0.06, 2, 12) bar(0.5, 0.5 + 0.06, 2, 12)
    bar(0.5 - 0.035, 0.5, 12, 2) bar(0.5 + 0.035, 0.5, 12, 2)
    conn(RunService.Heartbeat:Connect(function()
        local on = (math.floor(os.clock() * 1.5) % 2 == 0)
        rec.Text = (on and "● REC" or "○ REC") .. "  NVG  " .. os.date("%H:%M:%S")
    end))
end)

--------------------------------------------------
def("warp", "🚀  Hyperspace Warp (garis kecepatan + FOV pulse)", function()
    setL("Brightness", 2.2)
    fx("ColorCorrectionEffect", {TintColor = Color3.fromRGB(170, 205, 255), Saturation = 0.3, Contrast = 0.3, Brightness = 0.02})
    fx("BloomEffect", {Intensity = 1.6, Size = 50, Threshold = 0.7})
    fx("BlurEffect", {Size = 3})
    local vp = workspace.CurrentCamera.ViewportSize
    local maxD = vp.X * 0.62
    local lines = {}
    for i = 1, 70 do
        local f = frame({AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(40, 2), BackgroundColor3 = Color3.fromRGB(200, 225, 255), BackgroundTransparency = 0.5})
        lines[i] = {f = f, a = math.rad(math.random(0, 359)), d = math.random(20, 400), sp = math.random(500, 1400)}
    end
    G.fov = workspace.CurrentCamera.FieldOfView
    conn(RunService.Heartbeat:Connect(function(dt)
        for _, l in ipairs(lines) do
            l.d = l.d + l.sp * dt * (0.4 + l.d / maxD)
            if l.d > maxD then l.d = math.random(10, 60) end
            l.f.Size = UDim2.fromOffset(20 + l.d * 0.28, 2)
            l.f.Position = UDim2.new(0.5, math.cos(l.a) * l.d, 0.5, math.sin(l.a) * l.d)
            l.f.Rotation = math.deg(l.a)
            l.f.BackgroundTransparency = 1 - math.min(1, l.d / 350) * 0.8
        end
        pcall(function() workspace.CurrentCamera.FieldOfView = 84 + math.sin(os.clock() * 4) * 3 end)
    end))
    vignette(Color3.fromRGB(10, 20, 80), 0.5, 0.3)
end)

--------------------------------------------------
local OldPreset = preset
local function PSdata() return shared.DiiUiPersist end

function G.Apply(key)
    local p = P[key]
    if not p then return false end
    clear()
    pcall(function() if OldPreset then OldPreset("Reset") end end)
    G.restore, G.robj = {}, {}
    local ok, err = pcall(p.fn)
    if not ok then
        warn("[DiiUi HUB] grafik V4: " .. tostring(err))
        clear()
        toast("Grafik gagal: " .. tostring(err))
        return false
    end
    G.Name = key
    local ps = PSdata()
    if ps then ps.Data.gfx4 = key ps.Save() end
    return true
end
function G.Off()
    clear()
    local ps = PSdata()
    if ps then ps.Data.gfx4 = nil ps.Save() end
end

-- preset lama / tombol Reset Graphics ikut mematikan grafik V4
preset = function(name)
    if G.Name then G.Off() end
    return OldPreset(name)
end
shared.DiiGfx4 = G

Inv.gfx4Tab = function()
    clearContent()
    label("🎨 GRAFIK V4 — 8 efek sinematik baru")
    label("Efek Lighting + overlay layar. Hanya terlihat di layarmu. Pilih salah satu, mau ganti tinggal pilih lagi.")
    local status = label(G.Name and ("✅ Aktif: " .. P[G.Name].title) or "Belum ada grafik V4 yang aktif.")
    status.TextColor3 = Color3.fromRGB(150, 255, 190)
    for _, key in ipairs(ORDER) do
        button(P[key].title, function()
            if G.Apply(key) then
                status.Text = "✅ Aktif: " .. P[key].title
                toast(P[key].title)
            end
        end)
    end
    slider("Kekuatan overlay (%)", 10, 100, math.floor((1 - Root.GroupTransparency) * 100), 5, function(v)
        Root.GroupTransparency = 1 - v / 100
    end)
    button("🔁  Matikan Grafik V4", function()
        G.Off()
        status.Text = "Belum ada grafik V4 yang aktif."
        toast("Grafik V4 dimatikan")
    end)
end

-- pulihkan grafik V4 terakhir (kalau auto save aktif dan tidak ada preset lama yang dipakai)
task.delay(6, function()
    local ps = PSdata()
    if ps and ps.Data.enabled and ps.Data.gfx4 and not ps.Data.preset and P[ps.Data.gfx4] and not G.Name then
        G.Apply(ps.Data.gfx4)
    end
end)
end)()

--==================================================
-- DiiUi HUB V4 | TOOLS BERGUNA (HUD info, Fullbright, Waktu, FPS cap, Mode Foto,
-- Auto Rejoin, Stopwatch, Salin koordinat/JobId)
--==================================================
;(function()
local Stats = game:GetService("Stats")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")

local function copy(text, okMsg)
    local ok = false
    if type(setclipboard) == "function" then ok = pcall(setclipboard, text) end
    toast(ok and (okMsg or "Tersalin ✅") or ("Executor tidak punya clipboard: " .. text))
end

-- INFO HUD ------------------------------------------------------------------
local HUD = {On = false, lbl = nil, conn = nil, fps = 60}
local function hudStop()
    HUD.On = false
    if HUD.conn then HUD.conn:Disconnect() HUD.conn = nil end
    if HUD.lbl then HUD.lbl:Destroy() HUD.lbl = nil end
end
local function hudStart()
    hudStop()
    HUD.On = true
    local l = Instance.new("TextLabel")
    l.Name = "DiiHUDInfo"
    l.Size = UDim2.fromOffset(compact and 250 or 330, 26)
    l.Position = UDim2.fromOffset(10, 58)
    l.BackgroundColor3 = PANEL
    l.BackgroundTransparency = 0.25
    l.TextColor3 = WHITE
    l.Font = Enum.Font.GothamSemibold
    l.TextSize = compact and 11 or 13
    l.Text = "..."
    l.ZIndex = 15
    l.Active = true
    l.Parent = Gui
    Instance.new("UICorner", l).CornerRadius = UDim.new(0, 8)
    local st = Instance.new("UIStroke")
    st.Color = PURPLE
    st.Thickness = 1
    st.Parent = l
    makeDraggable(l, l)
    HUD.lbl = l
    local acc, frames = 0, 0
    HUD.conn = RunService.Heartbeat:Connect(function(dt)
        acc = acc + dt
        frames = frames + 1
        if acc < 0.5 then return end
        HUD.fps = math.floor(frames / acc + 0.5)
        acc, frames = 0, 0
        local ping = 0
        pcall(function() ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
        local mem = 0
        pcall(function() mem = math.floor(Stats:GetTotalMemoryUsageMb()) end)
        l.Text = string.format("FPS %d | Ping %dms | 👥 %d/%d | RAM %dMB | %s", HUD.fps, ping, #Players:GetPlayers(), Players.MaxPlayers, mem, os.date("%H:%M"))
    end)
end

-- FULLBRIGHT ----------------------------------------------------------------
local FB = {On = false, conn = nil, saved = {}}
local FB_PROPS = {"Brightness", "Ambient", "OutdoorAmbient", "FogEnd", "GlobalShadows", "ExposureCompensation"}
local function fbApply()
    Lighting.Brightness = 2.2
    Lighting.Ambient = Color3.fromRGB(190, 190, 190)
    Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
    Lighting.FogEnd = 1e6
    Lighting.GlobalShadows = false
end
local function fbSet(on)
    if on == FB.On then return end
    FB.On = on
    if on then
        for _, k in ipairs(FB_PROPS) do FB.saved[k] = Lighting[k] end
        fbApply()
        local acc = 0
        FB.conn = RunService.Heartbeat:Connect(function(dt)
            acc = acc + dt
            if acc > 0.4 then acc = 0 fbApply() end
        end)
    else
        if FB.conn then FB.conn:Disconnect() FB.conn = nil end
        for k, v in pairs(FB.saved) do pcall(function() Lighting[k] = v end) end
    end
end

-- WAKTU ---------------------------------------------------------------------
local TM = {Lock = false, Cycle = false, Val = 14, Speed = 0.5, conn = nil}
local function tmUpdate()
    if (TM.Lock or TM.Cycle) and not TM.conn then
        TM.conn = RunService.Heartbeat:Connect(function(dt)
            if TM.Cycle then
                TM.Val = (TM.Val + dt * TM.Speed) % 24
            end
            Lighting.ClockTime = TM.Val
        end)
    elseif not (TM.Lock or TM.Cycle) and TM.conn then
        TM.conn:Disconnect()
        TM.conn = nil
    end
end

-- AUTO REJOIN ---------------------------------------------------------------
local AR = {On = false, busy = false}
GuiService.ErrorMessageChanged:Connect(function()
    if not AR.On or AR.busy then return end
    local msg = ""
    pcall(function() msg = GuiService:GetErrorMessage() end)
    if msg == "" then return end
    AR.busy = true
    task.delay(3, function()
        local ok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
        if not ok then pcall(function() TeleportService:Teleport(game.PlaceId, LP) end) end
        task.delay(10, function() AR.busy = false end)
    end)
end)

-- STOPWATCH -----------------------------------------------------------------
local SW = {running = false, t0 = 0, acc = 0, laps = {}}
local function swTime()
    local t = SW.acc + (SW.running and (os.clock() - SW.t0) or 0)
    return string.format("%02d:%02d.%02d", math.floor(t / 60), math.floor(t % 60), math.floor((t * 100) % 100))
end

-- MODE FOTO -----------------------------------------------------------------
local photoBusy = false
local photoDur = 8
local function photoMode()
    if photoBusy then return end
    photoBusy = true
    local hidden = {}
    pcall(function()
        for _, g in ipairs(PG:GetChildren()) do
            if g:IsA("ScreenGui") and g.Enabled then
                hidden[#hidden + 1] = g
                g.Enabled = false
            end
        end
    end)
    pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
    local hubWas = Gui.Enabled
    Gui.Enabled = false
    task.delay(photoDur, function()
        for _, g in ipairs(hidden) do pcall(function() g.Enabled = true end) end
        pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
        Gui.Enabled = hubWas
        photoBusy = false
    end)
end

Inv.toolsTab = function()
    clearContent()
    label("🧰 TOOLS V4 — fitur berguna")
    label("📊 INFO")
    toggleButton("📊  HUD Info (FPS, Ping, Pemain, RAM, Jam)", function() return HUD.On end, function()
        if HUD.On then hudStop() else hudStart() end
    end)
    label("HUD bisa digeser. Bagus untuk cek lag saat main.")
    label("💡 CAHAYA & WAKTU")
    toggleButton("💡  Fullbright (terang, tanpa gelap & kabut)", function() return FB.On end, function() fbSet(not FB.On) end)
    slider("Jam dunia", 0, 24, math.floor(Lighting.ClockTime), 0.5, function(v)
        TM.Val = v
        Lighting.ClockTime = v
    end)
    toggleButton("🔒  Kunci jam (tidak berubah sendiri)", function() return TM.Lock end, function()
        TM.Lock = not TM.Lock
        tmUpdate()
    end)
    toggleButton("🌗  Siklus siang-malam otomatis", function() return TM.Cycle end, function()
        TM.Cycle = not TM.Cycle
        tmUpdate()
    end)
    slider("Kecepatan siklus (jam/detik)", 0.1, 4, 0.5, 0.1, function(v) TM.Speed = v end)
    label("⚙ PERFORMA")
    if type(setfpscap) == "function" then
        for _, f in ipairs({30, 60, 90, 120, 144, 240, 0}) do
            button(f == 0 and "🚀  FPS tanpa batas" or ("⚙  FPS maks " .. f), function()
                pcall(setfpscap, f)
                toast(f == 0 and "FPS tanpa batas" or ("FPS maks " .. f))
            end)
        end
    else
        label("⚠ Executor kamu tidak mendukung setfpscap, jadi pengatur FPS tidak tersedia.")
    end
    label("📸 FOTO")
    slider("Durasi Mode Foto (detik)", 3, 20, photoDur, 1, function(v) photoDur = v end)
    button("📸  Mode Foto (sembunyikan semua UI)", function()
        toast("UI disembunyikan " .. photoDur .. " detik...")
        task.delay(0.4, photoMode)
    end)
    label("🔁 KONEKSI")
    toggleButton("🔁  Auto Rejoin saat disconnect / kena error", function() return AR.On end, function() AR.On = not AR.On end)
    label("⏱ STOPWATCH")
    local swl = label(swTime())
    swl.TextSize = 24
    swl.Font = Enum.Font.Code
    swl.TextXAlignment = Enum.TextXAlignment.Center
    local c
    c = RunService.Heartbeat:Connect(function()
        if not swl.Parent then c:Disconnect() return end
        swl.Text = swTime()
    end)
    button("▶/⏸  Mulai / Jeda", function()
        if SW.running then SW.acc = SW.acc + (os.clock() - SW.t0) SW.running = false
        else SW.t0 = os.clock() SW.running = true end
    end, {noKey = true})
    button("🚩  Lap (tampil di notifikasi)", function()
        SW.laps[#SW.laps + 1] = swTime()
        toast("Lap " .. #SW.laps .. ": " .. swTime())
    end, {noKey = true})
    button("⟲  Reset", function() SW.running, SW.acc, SW.laps = false, 0, {} end, {noKey = true})
    label("📋 SALIN")
    button("📋  Salin koordinat posisimu", function()
        local ch = LP.Character
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if not hrp then toast("Karakter belum siap") return end
        local p = hrp.Position
        copy(string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z), "Koordinat tersalin ✅")
    end, {noKey = true})
    button("📋  Salin JobId server", function() copy(game.JobId, "JobId tersalin ✅") end, {noKey = true})
    button("📋  Salin PlaceId game", function() copy(tostring(game.PlaceId), "PlaceId tersalin ✅") end, {noKey = true})
end
end)()

--==================================================
-- DiiUi HUB V4 | MOVEMENT BARU: Double Jump, Glide (parasut), Wall Climb (panjat dinding)
--==================================================
;(function()
local Debris = game:GetService("Debris")
local function parts()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    return ch, hum, hrp
end

-- DOUBLE JUMP
local DJ = {On = false, Max = 2, Inf = false, Used = 0, Last = 0}
local function ring(hrp)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.Shape = Enum.PartType.Cylinder
    p.Material = Enum.Material.Neon
    p.Color = Color3.fromRGB(170, 120, 255)
    p.Size = Vector3.new(0.2, 3, 3)
    p.CFrame = hrp.CFrame * CFrame.new(0, -2.9, 0) * CFrame.Angles(0, 0, math.pi / 2)
    p.Parent = workspace
    TweenService:Create(p, TweenInfo.new(0.4), {Size = Vector3.new(0.2, 10, 10), Transparency = 1}):Play()
    Debris:AddItem(p, 0.5)
end
UIS.JumpRequest:Connect(function()
    if not DJ.On then return end
    local _, hum, hrp = parts()
    if not (hum and hrp) or hum.Health <= 0 then return end
    local st = hum:GetState()
    local air = st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping
    if not air then DJ.Used = 0 return end
    if os.clock() - DJ.Last < 0.2 then return end
    if DJ.Inf or DJ.Used < DJ.Max then
        DJ.Used = DJ.Used + 1
        DJ.Last = os.clock()
        local v = hrp.AssemblyLinearVelocity
        local power = hum.UseJumpPower and hum.JumpPower or math.sqrt(2 * workspace.Gravity * hum.JumpHeight)
        hrp.AssemblyLinearVelocity = Vector3.new(v.X, math.max(power, 50), v.Z)
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
        pcall(ring, hrp)
    end
end)

-- GLIDE
local GL = {On = false, Fall = 10, Fwd = 38, disc = nil}
local function glideDisc(show, hrp)
    if show and hrp then
        if not GL.disc or not GL.disc.Parent then
            local d = Instance.new("Part")
            d.Name = "DiiGlider"
            d.Anchored = true
            d.CanCollide = false
            d.CanQuery = false
            d.CanTouch = false
            d.Shape = Enum.PartType.Cylinder
            d.Material = Enum.Material.Neon
            d.Color = Color3.fromRGB(255, 120, 200)
            d.Transparency = 0.35
            d.Size = Vector3.new(0.25, 9, 9)
            d.Parent = workspace
            GL.disc = d
        end
        GL.disc.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 4.6, 0)) * CFrame.Angles(0, os.clock() * 0.5, math.pi / 2)
    elseif GL.disc then
        GL.disc:Destroy()
        GL.disc = nil
    end
end

-- WALL CLIMB
local WC = {On = false, Speed = 28, was = false}
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

RunService.Heartbeat:Connect(function()
    local ch, hum, hrp = parts()
    if not (hum and hrp) then glideDisc(false) return end
    if DJ.On and hum.FloorMaterial ~= Enum.Material.Air then DJ.Used = 0 end

    local airborne = hum.FloorMaterial == Enum.Material.Air
    local glided = false
    if GL.On and airborne and (hum.Jump or UIS:IsKeyDown(Enum.KeyCode.Space)) then
        local v = hrp.AssemblyLinearVelocity
        if v.Y < -GL.Fall then
            local md = hum.MoveDirection
            local dir = (md.Magnitude > 0.1) and md or (hrp.CFrame.LookVector * 0.6)
            hrp.AssemblyLinearVelocity = Vector3.new(dir.X * GL.Fwd, -GL.Fall, dir.Z * GL.Fwd)
            glided = true
        end
    end
    glideDisc(glided, hrp)

    if WC.On and not glided then
        local md = hum.MoveDirection
        if md.Magnitude > 0.1 then
            rp.FilterDescendantsInstances = {ch}
            local hit = workspace:Raycast(hrp.Position, md.Unit * 2.8, rp)
            if hit and math.abs(hit.Normal.Y) < 0.5 then
                local n = hit.Normal
                hrp.AssemblyLinearVelocity = Vector3.new(-n.X * 3, WC.Speed, -n.Z * 3)
                WC.was = true
                return
            end
        end
        if WC.was then
            WC.was = false
            local md2 = hum.MoveDirection
            hrp.AssemblyLinearVelocity = Vector3.new(md2.X * 18, 22, md2.Z * 18)
        end
    end
end)

Inv.v4Jump = function()
    clearContent()
    label("🦘 DOUBLE JUMP")
    label("Tekan lompat lagi saat di udara untuk lompat tambahan, ada cincin neon di kaki.")
    toggleButton("🦘  Double Jump", function() return DJ.On end, function() DJ.On = not DJ.On DJ.Used = 0 end)
    slider("Lompatan tambahan di udara", 1, 10, DJ.Max, 1, function(v) DJ.Max = v end)
    toggleButton("♾  Lompat tak terbatas (terbang dengan lompat)", function() return DJ.Inf end, function() DJ.Inf = not DJ.Inf end)
end
Inv.v4Glide = function()
    clearContent()
    label("🪂 GLIDE (PARASUT)")
    label("Saat jatuh, TAHAN tombol lompat (HP: tahan tombol lompat) untuk melayang pelan dan maju. Ada parasut neon di atas kepala.")
    toggleButton("🪂  Glide", function() return GL.On end, function() GL.On = not GL.On if not GL.On then glideDisc(false) end end)
    slider("Kecepatan jatuh (makin kecil makin melayang)", 3, 40, GL.Fall, 1, function(v) GL.Fall = v end)
    slider("Kecepatan maju saat glide", 10, 120, GL.Fwd, 2, function(v) GL.Fwd = v end)
end
Inv.v4Climb = function()
    clearContent()
    label("🧗 WALL CLIMB (PANJAT DINDING)")
    label("Jalan menghadap dinding / tebing, karakter otomatis memanjat naik. Sampai atas dapat dorongan melompat naik.")
    toggleButton("🧗  Wall Climb", function() return WC.On end, function() WC.On = not WC.On WC.was = false end)
    slider("Kecepatan panjat", 8, 80, WC.Speed, 2, function(v) WC.Speed = v end)
end
end)()

--==================================================
-- DiiUi HUB V4 | PLAYERS BARU: Notifikasi Masuk/Keluar, Alarm Pemain Dekat, Chat Logger
--==================================================
;(function()
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local function beep(vol)
    pcall(function()
        local s = Instance.new("Sound")
        s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
        s.Volume = vol or 0.5
        s.Parent = SoundService
        s:Play()
        Debris:AddItem(s, 2)
    end)
end

-- JOIN / LEAVE NOTIFIER
local NF = {On = false, Sound = true, Log = {}}
local function nfLog(icon, p)
    task.spawn(function()
        local friend = false
        pcall(function() friend = LP:IsFriendsWith(p.UserId) end)
        local text = icon .. " " .. p.DisplayName .. " (@" .. p.Name .. ")" .. (friend and "  👑 Teman" or "")
        table.insert(NF.Log, 1, os.date("%H:%M:%S") .. "  " .. text)
        while #NF.Log > 30 do table.remove(NF.Log) end
        if NF.On then
            toast(text)
            if NF.Sound then beep(0.4) end
        end
    end)
end
Players.PlayerAdded:Connect(function(p) nfLog("➕ Masuk:", p) end)
Players.PlayerRemoving:Connect(function(p) if p ~= LP then nfLog("➖ Keluar:", p) end end)

-- PROXIMITY ALERT
local PX = {On = false, R = 60, Sound = true, banner = nil, last = 0, beepAt = 0}
local function banner()
    if PX.banner and PX.banner.Parent then return PX.banner end
    local l = Instance.new("TextLabel")
    l.Size = UDim2.fromOffset(280, 30)
    l.AnchorPoint = Vector2.new(0.5, 0)
    l.Position = UDim2.new(0.5, 0, 0, 54)
    l.BackgroundColor3 = Color3.fromRGB(150, 30, 50)
    l.TextColor3 = WHITE
    l.Font = Enum.Font.GothamBold
    l.TextSize = 14
    l.ZIndex = 22
    l.Visible = false
    l.Parent = Gui
    Instance.new("UICorner", l).CornerRadius = UDim.new(0, 9)
    PX.banner = l
    return l
end
RunService.Heartbeat:Connect(function(dt)
    if not PX.On then return end
    PX.last = PX.last + dt
    if PX.last < 0.25 then return end
    PX.last = 0
    local ch = LP.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local b = banner()
    if not hrp then b.Visible = false return end
    local best, bd
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - hrp.Position).Magnitude
                if d <= PX.R and (not bd or d < bd) then best, bd = p, d end
            end
        end
    end
    if best then
        b.Text = "⚠ " .. best.DisplayName .. " — " .. math.floor(bd) .. " stud"
        b.BackgroundColor3 = (math.floor(os.clock() * 3) % 2 == 0) and Color3.fromRGB(170, 30, 50) or Color3.fromRGB(110, 20, 40)
        b.Visible = true
        if PX.Sound and os.clock() - PX.beepAt > 2 then
            PX.beepAt = os.clock()
            beep(0.35)
        end
    else
        b.Visible = false
    end
end)

-- CHAT LOGGER
local CL = {Lines = {}, Hooked = {}}
local function hook(p)
    if CL.Hooked[p] then return end
    CL.Hooked[p] = true
    p.Chatted:Connect(function(msg)
        table.insert(CL.Lines, os.date("%H:%M") .. "  " .. p.DisplayName .. ": " .. tostring(msg))
        while #CL.Lines > 80 do table.remove(CL.Lines, 1) end
    end)
end
for _, p in ipairs(Players:GetPlayers()) do hook(p) end
Players.PlayerAdded:Connect(hook)

Inv.v4Notify = function()
    clearContent()
    label("🔔 NOTIFIKASI MASUK / KELUAR")
    label("Tahu kapan pemain masuk atau keluar server, teman ditandai 👑. Riwayat dicatat sejak script dijalankan.")
    toggleButton("🔔  Notifikasi pemain masuk/keluar", function() return NF.On end, function() NF.On = not NF.On end)
    toggleButton("🔊  Bunyi notifikasi", function() return NF.Sound end, function() NF.Sound = not NF.Sound end)
    label("🕘 RIWAYAT (terbaru di atas)")
    if #NF.Log == 0 then label("Belum ada yang masuk / keluar.") end
    for i = 1, math.min(#NF.Log, 15) do
        local l = label(NF.Log[i])
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
    end
    button("🗑  Hapus riwayat", function() NF.Log = {} Inv.v4Notify() end, {noKey = true})
end
Inv.v4Proximity = function()
    clearContent()
    label("⚠ ALARM PEMAIN DEKAT")
    label("Muncul peringatan merah di layar saat ada pemain masuk radius yang kamu atur.")
    toggleButton("⚠  Alarm pemain dekat", function() return PX.On end, function()
        PX.On = not PX.On
        if not PX.On and PX.banner then PX.banner.Visible = false end
    end)
    toggleButton("🔊  Bunyi alarm", function() return PX.Sound end, function() PX.Sound = not PX.Sound end)
    slider("Radius alarm (stud)", 10, 250, PX.R, 5, function(v) PX.R = v end)
    label("📍 PEMAIN TERDEKAT SEKARANG")
    local ch = LP.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local list = {}
    if hrp then
        for _, p in ipairs(Players:GetPlayers()) do
            local r = p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r then list[#list + 1] = {p = p, d = (r.Position - hrp.Position).Magnitude} end
        end
        table.sort(list, function(a, b) return a.d < b.d end)
    end
    if #list == 0 then label("Tidak ada pemain lain terdeteksi.") end
    for i = 1, math.min(#list, 8) do
        local l = label(string.format("%d. %s (@%s) — %d stud", i, list[i].p.DisplayName, list[i].p.Name, list[i].d))
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
    end
    button("🔄  Segarkan daftar", function() Inv.v4Proximity() end, {noKey = true})
end
Inv.v4ChatLog = function()
    clearContent()
    label("💬 CHAT LOGGER")
    label("Mencatat chat semua pemain (80 pesan terakhir). Berguna kalau chat game cepat lewat.")
    button("🔄  Segarkan", function() Inv.v4ChatLog() end, {noKey = true})
    button("📋  Salin semua chat", function()
        local text = table.concat(CL.Lines, "\n")
        local ok = false
        if type(setclipboard) == "function" then ok = pcall(setclipboard, text) end
        toast(ok and "Chat tersalin ✅" or "Executor tidak punya clipboard")
    end, {noKey = true})
    button("🗑  Hapus log", function() CL.Lines = {} Inv.v4ChatLog() end, {noKey = true})
    if #CL.Lines == 0 then label("Belum ada chat tercatat.") end
    for i = #CL.Lines, math.max(1, #CL.Lines - 24), -1 do
        local l = label(CL.Lines[i])
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
    end
end
end)()

--==================================================
-- DiiUi HUB V4 | HOME PREMIUM (etalase fitur: bikin orang tertarik beli)
-- EDIT bagian STORE di bawah ini untuk harga & kontak penjualan kamu.
--==================================================
;(function()
local STORE = {
    Name = "DiiUi HUB",
    Version = "V4",
    Owner = "Bapex1708",
    Price = "Hubungi owner untuk harga",     -- contoh: "Rp 25.000 / bulan"
    Contact = "Chat owner: Bapex1708",        -- contoh: "WA 08xxxxxxxxxx | Discord: nama#0000"
    Promo = "",                               -- contoh: "🔥 Diskon 20% minggu ini!" (kosongkan kalau tidak ada)
}

local function copy(text)
    local ok = false
    if type(setclipboard) == "function" then ok = pcall(setclipboard, text) end
    toast(ok and "Tersalin ✅" or ("Executor tidak punya clipboard: " .. text))
end

local function go(fn)
    if type(fn) ~= "function" then return end
    shared.DiiMergeHeader = nil
    shared.DiiMergeOwner = nil
    shared.DiiMergeCur = nil
    ActiveTab = fn
    local ok, err = pcall(fn)
    if not ok then warn("[DiiUi HUB] home: " .. tostring(err)) end
end

local function card(h)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, -5, 0, h)
    f.BackgroundColor3 = DARK
    f.BorderSizePixel = 0
    f.Parent = Content
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 10)
    return f
end
local function txt(par, text, pos, size, ts, col, font, align)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Position = pos
    l.Size = size
    l.Text = text
    l.TextSize = ts
    l.TextColor3 = col or WHITE
    l.Font = font or Enum.Font.GothamBold
    l.TextXAlignment = align or Enum.TextXAlignment.Left
    l.TextWrapped = true
    l.Parent = par
    return l
end

local function homePro()
    clearContent()

    -- BANNER -----------------------------------------------------------------
    local bn = card(compact and 118 or 128)
    bn.BackgroundColor3 = Color3.new(1, 1, 1)
    bn.ClipsDescendants = true
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 50, 230)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(235, 70, 170)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 130, 255)),
    })
    g.Parent = bn
    local st = Instance.new("UIStroke")
    st.Color = Color3.fromRGB(255, 255, 255)
    st.Transparency = 0.6
    st.Thickness = 1.5
    st.Parent = bn
    local shine = Instance.new("Frame")
    shine.BackgroundColor3 = Color3.new(1, 1, 1)
    shine.BackgroundTransparency = 0.85
    shine.BorderSizePixel = 0
    shine.Size = UDim2.new(0, 46, 1.6, 0)
    shine.Rotation = 18
    shine.Position = UDim2.new(-0.2, 0, -0.3, 0)
    shine.Parent = bn
    local badge = txt(bn, "💎 PREMIUM", UDim2.new(1, -108, 0, 8), UDim2.fromOffset(100, 20), 11, Color3.new(1, 1, 1), Enum.Font.GothamBold, Enum.TextXAlignment.Center)
    badge.BackgroundTransparency = 0.55
    badge.BackgroundColor3 = Color3.new(0, 0, 0)
    Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
    txt(bn, "✨ " .. STORE.Name .. " " .. STORE.Version, UDim2.fromOffset(14, 12), UDim2.new(1, -130, 0, 34), compact and 22 or 28, Color3.new(1, 1, 1))
    txt(bn, "Hub serba ada: Game • Grafik Sinematik • Movement • Emote • Musik", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 30), compact and 11 or 13, Color3.fromRGB(255, 240, 255), Enum.Font.GothamSemibold)
    local live = txt(bn, "🟢 Akses aktif — " .. LP.DisplayName, UDim2.new(0, 14, 1, -28), UDim2.new(1, -28, 0, 20), 12, Color3.fromRGB(220, 255, 230), Enum.Font.GothamSemibold)
    local c
    local acc, frames, fps = 0, 0, 60
    c = RunService.Heartbeat:Connect(function(dt)
        if not bn.Parent then c:Disconnect() return end
        local t = os.clock()
        g.Rotation = (t * 25) % 360
        shine.Position = UDim2.new(((t * 0.35) % 1.6) - 0.3, 0, -0.3, 0)
        acc = acc + dt
        frames = frames + 1
        if acc >= 1 then
            fps = math.floor(frames / acc + 0.5)
            acc, frames = 0, 0
            live.Text = "🟢 Akses aktif — " .. LP.DisplayName .. "   |   FPS " .. fps .. "   |   👥 " .. #Players:GetPlayers() .. " di server"
        end
    end)

    -- STATISTIK ---------------------------------------------------------------
    local gamesN = (Inv.gameList and #Inv.gameList) or 8
    local members = 0
    pcall(function() members = #AllowedUsernames end)
    local stats = {
        {"🎮", tostring(gamesN), "Game"},
        {"🎨", "49", "Grafik"},
        {"🕺", "62.000+", "Emote"},
        {"👥", tostring(members), "Member"},
    }
    local sh = Instance.new("Frame")
    sh.Size = UDim2.new(1, -5, 0, 0)
    sh.AutomaticSize = Enum.AutomaticSize.Y
    sh.BackgroundTransparency = 1
    sh.Parent = Content
    local sg = Instance.new("UIGridLayout")
    sg.CellSize = UDim2.new(0.25, -5, 0, 62)
    sg.CellPadding = UDim2.fromOffset(6, 6)
    sg.SortOrder = Enum.SortOrder.LayoutOrder
    sg.Parent = sh
    for i, s in ipairs(stats) do
        local f = Instance.new("Frame")
        f.LayoutOrder = i
        f.BackgroundColor3 = Color3.fromRGB(48, 35, 70)
        f.BorderSizePixel = 0
        f.Parent = sh
        Instance.new("UICorner", f).CornerRadius = UDim.new(0, 9)
        txt(f, s[2], UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 28), compact and 15 or 18, Color3.fromRGB(255, 220, 120), Enum.Font.GothamBold, Enum.TextXAlignment.Center)
        txt(f, s[1] .. " " .. s[3], UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 20), 11, GREY, Enum.Font.GothamSemibold, Enum.TextXAlignment.Center)
    end

    -- QUICK LAUNCH --------------------------------------------------------------
    label("🚀 PILIH FITUR — ketuk untuk langsung buka")
    local tiles = {
        {"🎮", "Game Arcade", "8 game seru: Snake, Tetris, 2048, Flappy, dll", function() return Inv.gamesTab end},
        {"🎨", "Grafik V4", "8 efek sinematik: Synthwave, Matrix, Noir...", function() return Inv.gfx4Tab end},
        {"☀", "Graphics", "41 preset: fantasi, cuaca, DLSS, cinematic", function() return graphicsTab end},
        {"🕊", "Movement", "Fly, Dash, Double Jump, Glide, Wall Climb", function() return Inv.movementTab end},
        {"👥", "Players", "ESP, Radar, Free Cam, Notifikasi, Chat Log", function() return Inv.playersTab end},
        {"🕺", "Emote & Animasi", "62.000+ emote dengan roda emote", function() return Inv.newEmoteTab end},
        {"🎵", "Musik", "Playlist + share ID lagu", function() return Inv.musicTab end},
        {"🧰", "Tools V4", "HUD FPS, Fullbright, Mode Foto, Auto Rejoin", function() return Inv.toolsTab end},
    }
    local th = Instance.new("Frame")
    th.Size = UDim2.new(1, -5, 0, 0)
    th.AutomaticSize = Enum.AutomaticSize.Y
    th.BackgroundTransparency = 1
    th.Parent = Content
    local tg = Instance.new("UIGridLayout")
    tg.CellSize = UDim2.new(0.5, -4, 0, compact and 74 or 70)
    tg.CellPadding = UDim2.fromOffset(6, 6)
    tg.SortOrder = Enum.SortOrder.LayoutOrder
    tg.Parent = th
    for i, t in ipairs(tiles) do
        local b = Instance.new("TextButton")
        b.LayoutOrder = i
        b.BackgroundColor3 = Color3.fromRGB(65, 39, 105)
        b.Text = ""
        b.AutoButtonColor = true
        b.Parent = th
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
        local bs = Instance.new("UIStroke")
        bs.Color = PURPLE
        bs.Transparency = 0.5
        bs.Thickness = 1
        bs.Parent = b
        txt(b, t[1], UDim2.fromOffset(8, 6), UDim2.fromOffset(34, 34), 24, WHITE, Enum.Font.GothamBold, Enum.TextXAlignment.Center)
        txt(b, t[2], UDim2.fromOffset(44, 6), UDim2.new(1, -50, 0, 20), compact and 12 or 14, WHITE)
        txt(b, t[3], UDim2.fromOffset(10, 38), UDim2.new(1, -16, 0, 30), 10, GREY, Enum.Font.Gotham)
        b.Activated:Connect(function() go(t[4]()) end)
    end

    -- WHAT'S NEW -----------------------------------------------------------------
    label("🆕 BARU DI " .. STORE.Version)
    local news = {
        "🎮 Game Arcade: Snake, Flappy, 2048, Tetris, Memory, Whack-a-Mole, Breakout, Dino Runner (rekor tersimpan).",
        "🎨 8 grafik sinematik + overlay: Synthwave, Noir, Dreamcore, Matrix, Ghibli, Ash, Night Vision, Hyperspace.",
        "🏃 Movement: Double Jump, Glide parasut, Wall Climb panjat dinding.",
        "👥 Players: notifikasi masuk/keluar, alarm pemain dekat, chat logger.",
        "🧰 Tools: HUD FPS/Ping, Fullbright, pengatur jam, FPS cap, Mode Foto, Auto Rejoin, Stopwatch.",
    }
    for _, n in ipairs(news) do
        local l = label(n)
        l.Font = Enum.Font.Gotham
        l.TextSize = compact and 11 or 12
        l.TextColor3 = Color3.fromRGB(225, 215, 245)
    end

    -- KENAPA ---------------------------------------------------------------------
    label("💜 KENAPA " .. string.upper(STORE.Name) .. "?")
    local why = {
        "✅ Satu menu untuk semuanya, rapi dan mudah dicari.",
        "✅ Ramah HP dan PC (tombol sentuh, bisa digeser).",
        "✅ Keybind di semua tombol + Auto Save pengaturan.",
        "✅ Ada Anti Lag, Anti AFK, dan Anti Fling.",
        "✅ Update fitur baru berkala.",
    }
    for _, n in ipairs(why) do
        local l = label(n)
        l.Font = Enum.Font.Gotham
        l.TextSize = compact and 11 or 12
    end

    -- KARTU PEMBELIAN ------------------------------------------------------------
    local hasPromo = STORE.Promo ~= nil and STORE.Promo ~= ""
    local buy = card(hasPromo and 150 or 128)
    buy.BackgroundColor3 = Color3.fromRGB(38, 26, 62)
    local bst = Instance.new("UIStroke")
    bst.Color = Color3.fromRGB(255, 200, 80)
    bst.Thickness = 1.6
    bst.Parent = buy
    txt(buy, "🛒 MAU PUNYA " .. string.upper(STORE.Name) .. "?", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 22), 14, Color3.fromRGB(255, 220, 120))
    txt(buy, "💰 " .. STORE.Price, UDim2.fromOffset(12, 32), UDim2.new(1, -24, 0, 20), 13, WHITE, Enum.Font.GothamSemibold)
    txt(buy, "📞 " .. STORE.Contact, UDim2.fromOffset(12, 54), UDim2.new(1, -24, 0, 34), 12, Color3.fromRGB(225, 215, 245), Enum.Font.GothamSemibold)
    local y = 88
    if hasPromo then
        txt(buy, STORE.Promo, UDim2.fromOffset(12, 88), UDim2.new(1, -24, 0, 20), 12, Color3.fromRGB(255, 150, 120))
        y = 110
    end
    local cb = Instance.new("TextButton")
    cb.Size = UDim2.new(1, -24, 0, 30)
    cb.Position = UDim2.fromOffset(12, y)
    cb.BackgroundColor3 = Color3.fromRGB(40, 150, 90)
    cb.Text = "📋  Salin kontak owner"
    cb.TextColor3 = WHITE
    cb.Font = Enum.Font.GothamBold
    cb.TextSize = 13
    cb.Parent = buy
    Instance.new("UICorner", cb).CornerRadius = UDim.new(0, 8)
    cb.Activated:Connect(function() copy(STORE.Contact) end)

    -- TIPS -----------------------------------------------------------------------
    label("💡 TIPS")
    local tips = {
        "M = tampil / sembunyikan menu.",
        "Tiap tombol punya chip ⌨ di kanan: ketuk lalu tekan tombol keyboard untuk bikin keybind.",
        "Pilih menu di sebelah kiri.",
    }
    for _, n in ipairs(tips) do
        local l = label(n)
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
        l.TextColor3 = GREY
    end
    button("Refresh Character", function()
        getCharacter()
        notify("Character refreshed")
    end)
end

Inv.homePro = homePro
homeTab = homePro
end)()

Inv.movementTab = makeMergedTab({
    {name = "📍  Teleport Pemain", fn = teleportTab},
    {name = "◉  Spectator", fn = spectatorTab},
    {name = "🏠  Teleport Tempat", fn = Inv.teleportTab},
    {name = "🕊  Fly & NoClip", fn = Inv.MoveFly},
    {name = "⚡  Speed & Jump", fn = Inv.MoveSpeed},
    {name = "💨  Dash", fn = Inv.dashTab},
    {name = "🐰  Bunny Hop", fn = Inv.bhopTab},
    {name = "🪐  Gravity", fn = Inv.MoveGravity},
    {name = "🌪  Tornado", fn = Inv.MoveTornado},
    {name = "🌊  Jalan di Air", fn = Inv.waterTab},
    {name = "🔒  Shift Lock", fn = Inv.shiftLockTab},
    {name = "🪑  Anti Duduk", fn = Inv.MoveAntiSit},
    {name = "💥  Fling", fn = Inv.flingTab},
    {name = "🎯  Target", fn = Inv.targetTab},
    {name = "👻  Invisible", fn = Inv.tab},
    {name = "🎯  Tempel", fn = tempelTab},
    {name = "📌  Simpan Lokasi", fn = Inv.waypointTab},
    {name = "🧰  Alat Jalan-Jalan", fn = Inv.walkToolsTab},
    {name = "🦘  Double Jump", fn = Inv.v4Jump},
    {name = "🪂  Glide (Parasut)", fn = Inv.v4Glide},
    {name = "🧗  Wall Climb", fn = Inv.v4Climb},
})

-- 👥 PLAYERS: Sync, Limited Items, Free Cam, Cinematic Cam (dipisah, tekan satu-satu)
Inv.playersTab = makeMergedTab({
    {name = "🔄  Sync Player", fn = Inv.syncTab},
    {name = "💎  Limited Items", fn = limitedItemTab},
    {name = "◎  Free Cam", fn = freeCamTab},
    {name = "🎬  Cinematic Cam", fn = Inv.cinemaTab},
    {name = "🏷  ESP Pemain", fn = Inv.espTab},
    {name = "🚶  Ikuti Pemain", fn = Inv.followTab},
    {name = "🔭  Zoom Kamera", fn = Inv.zoomTab},
    {name = "📡  Radar Pemain", fn = Inv.radarTab},
    {name = "🙈  Sembunyikan Pemain", fn = Inv.hideTab},
    {name = "🔁  Respawn di Tempat", fn = Inv.respawnTab},
    {name = "📱  HP & Tablet", fn = Inv.phoneTab},
    {name = "🔔  Notifikasi Masuk/Keluar", fn = Inv.v4Notify},
    {name = "⚠  Alarm Pemain Dekat", fn = Inv.v4Proximity},
    {name = "💬  Chat Logger", fn = Inv.v4ChatLog},
})

-- 🌐 SERVER & PENGGUNA
Inv.spSections = {
    {name = "🌐  Server", fn = Inv.serverTab},
    {name = "👑  Pengguna SC", fn = Inv.penggunaTab},
}
if Inv.IsStaff then -- menu hanya muncul untuk owner & admin
    table.insert(Inv.spSections, {name = "🛠  Owner Panel", fn = Inv.ownerTab})
end
Inv.serverPenggunaTab = makeMergedTab(Inv.spSections)

-- CREATE TABS
shared.DiiMergeHeader = nil -- buang sisa header dari eksekusi sebelumnya
shared.DiiMergeOwner = nil
shared.DiiMergeCur = nil
makeTab("⌂  Home", homeTab)
makeTab("☀  Graphics", graphicsTab)
makeTab("🎨  Grafik V4", Inv.gfx4Tab)
makeTab("🎮  Game Arcade", Inv.gamesTab)
makeTab("🕊  Movement", Inv.movementTab)
makeTab("👥  Players", Inv.playersTab)
makeTab("🛡  Menu Anti", Inv.antiMenuTab)
makeTab("🧰  Tools V4", Inv.toolsTab)
makeTab("🛒  Grobak", cartTab)
makeTab("👤  Salin Avatar", avatarTab)
makeTab("🪙  Coin Hutan", coinHutanTab)
makeTab("🕺  New Animation and Emote", Inv.newEmoteTab)
makeTab("🔪  VD", Inv.vdTab)
makeTab("🎵  Musik", Inv.musicTab)
makeTab("🌐  Server & Pengguna", Inv.serverPenggunaTab)
makeTab("⌨  Keybind", Inv.keybindTab)
makeTab("💾  Auto Save", Inv.saveTab)

-- AUTO SAVE: pulihkan pengaturan terakhir setelah karakter siap
task.spawn(function()
    local PS = shared.DiiUiPersist
    if not (PS and PS.Data.enabled and PS.CanSave) then return end
    local t = 0
    while not (LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")) and t < 15 do
        task.wait(0.3)
        t = t + 0.3
    end
    task.wait(0.8)
    local prev = ActiveTab
    -- render tab-tab pengaturan sekali supaya semua toggle/slider terdaftar, lalu terapkan nilai tersimpan
    for _, fn in ipairs({Inv.shiftLockTab, Inv.MoveFly, Inv.MoveSpeed, Inv.MoveGravity, Inv.MoveTornado, Inv.MoveAntiSit, Inv.dashTab, Inv.bhopTab, Inv.phoneTab, antiLagTab, Inv.antiTab, tempelTab, Inv.walkToolsTab, Inv.espTab, Inv.zoomTab, Inv.radarTab, Inv.hideTab, Inv.respawnTab, Inv.waterTab, Inv.vdTab, Inv.musicTab}) do
        if fn then
            ActiveTab = fn
            pcall(fn)
        end
    end
    pcall(PS.Replay)
    ActiveTab = prev or homeTab
    pcall(ActiveTab)
    if PS.Data.preset then
        pcall(preset, PS.Data.preset)
    end
    pcall(Inv.RestoreAnim)
end)

homeTab()

print("DiiUi HUB V4.0 loaded successfully!")
pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification",
        {Title = "DiiUi HUB", Text = "V4.0 berhasil dimuat ✨", Duration = 5})
end)

end, function(e)
    return debug.traceback(tostring(e), 2)
end)

if not __DiiUiOk then
    warn("[DiiUi HUB] ERROR SAAT LOAD:\n" .. tostring(__DiiUiErr))
    pcall(function()
        local exec = "unknown"
        pcall(function() exec = (identifyexecutor and select(1, identifyexecutor())) or "unknown" end)
        local sg = Instance.new("ScreenGui")
        sg.Name = "DiiUiHUBError"
        sg.ResetOnSpawn = false
        local parent
        pcall(function() parent = (gethui and gethui()) or game:GetService("CoreGui") end)
        if not parent then parent = game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui") end
        sg.Parent = parent
        local box = Instance.new("TextLabel")
        box.Size = UDim2.new(0.9, 0, 0, 150)
        box.Position = UDim2.new(0.05, 0, 0.05, 0)
        box.BackgroundColor3 = Color3.fromRGB(40, 10, 20)
        box.TextColor3 = Color3.fromRGB(255, 220, 230)
        box.TextWrapped = true
        box.TextXAlignment = Enum.TextXAlignment.Left
        box.TextYAlignment = Enum.TextYAlignment.Top
        box.Font = Enum.Font.Code
        box.TextSize = 13
        box.Text = "DiiUi HUB gagal load (executor: " .. tostring(exec) .. ")\n" .. string.sub(tostring(__DiiUiErr), 1, 600)
        box.Parent = sg
        Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)
        task.delay(30, function() sg:Destroy() end)
    end)
end
