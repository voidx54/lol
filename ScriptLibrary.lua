--[[
    ========================================================
    مكتبة Apple UI  —  الإصدار 2.0
    واجهة بنفس أسلوب Rayfield لكن بشكل Apple / iPadOS

    الاستخدام:
        local Rayfield = loadstring(game:HttpGet("RAW_URL_OF_THIS_FILE"))()
        local Window = Rayfield:CreateWindow({ Name = "My Hub", Theme = "Ocean" })
        local Tab = Window:CreateTab("الرئيسية", "🏠")   -- الأيقونة اختيارية
        Tab:CreateButton({ Name = "Hello", Callback = function() print("hi") end })
        Rayfield:Notify({ Title = "تم", Content = "شغال", Type = "Success" })
    ========================================================
]]

local req = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or (krnl and krnl.request) or request

--==================================================================--
-- [1] الخدمات والمتغيرات الأساسية
--==================================================================--
local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait()
    LocalPlayer = Players.LocalPlayer
end

-- إذا في نسخة قديمة من المكتبة شغالة، نحذفها قبل ما نسوي الجديدة
local genv = (type(getgenv) == "function" and getgenv()) or _G
if type(genv.__AppleUILib) == "table" and type(genv.__AppleUILib.Destroy) == "function" then
    pcall(function() genv.__AppleUILib:Destroy() end)
end

local Library = { Flags = {}, Version = "2.0.0", Request = req }
local windows = {}

--==================================================================--
-- [2] الثوابت
--==================================================================--
local GREEN  = Color3.fromRGB(48, 209, 88)
local RED    = Color3.fromRGB(255, 69, 58)
local YELLOW = Color3.fromRGB(255, 189, 46)
local WHITE  = Color3.new(1, 1, 1)
local BADGES = {
    Color3.fromRGB(255, 59, 48), Color3.fromRGB(255, 149, 0), Color3.fromRGB(52, 199, 89),
    Color3.fromRGB(10, 132, 255), Color3.fromRGB(175, 82, 222), Color3.fromRGB(255, 45, 85),
    Color3.fromRGB(90, 200, 250), Color3.fromRGB(88, 86, 214),
}
-- أيقونات افتراضية للتبويبات اللي أسماءها عربية وما انحدد لها أيقونة
local DEFAULT_ICONS = { "🏠", "🔧", "🎮", "⭐", "📦", "🎨", "🔥", "🛡", "🎯", "💎" }
local TOPH = 40

--==================================================================--
-- [3] الثيمات
--==================================================================--
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

local THEMES = {
    Default = { bg = C(28, 28, 30), side = C(20, 20, 22), card = C(44, 44, 46), field = C(58, 58, 60), text = C(255, 255, 255), sub = C(152, 152, 157), line = C(72, 72, 74), accent = C(10, 132, 255) },
    Light = { bg = C(242, 242, 247), side = C(226, 226, 232), card = C(255, 255, 255), field = C(229, 229, 234), text = C(0, 0, 0), sub = C(110, 110, 118), line = C(209, 209, 214), accent = C(10, 132, 255) },
    Ocean = { bg = C(13, 27, 42), side = C(8, 18, 30), card = C(21, 41, 63), field = C(30, 58, 88), text = C(230, 244, 255), sub = C(136, 170, 200), line = C(36, 66, 98), accent = C(60, 170, 255) },
    Amethyst = { bg = C(26, 18, 38), side = C(18, 12, 28), card = C(42, 29, 62), field = C(58, 41, 84), text = C(245, 236, 255), sub = C(170, 150, 200), line = C(72, 52, 104), accent = C(191, 90, 242) },
    Green = { bg = C(14, 30, 22), side = C(9, 21, 15), card = C(22, 46, 34), field = C(32, 64, 48), text = C(232, 255, 240), sub = C(140, 180, 155), line = C(40, 78, 58), accent = C(48, 209, 88) },
    DarkBlue = { bg = C(16, 20, 36), side = C(10, 13, 25), card = C(26, 32, 56), field = C(38, 46, 78), text = C(255, 255, 255), sub = C(150, 160, 190), line = C(50, 60, 98), accent = C(88, 101, 242) },
    AmberGlow = { bg = C(34, 24, 14), side = C(25, 17, 9), card = C(54, 38, 22), field = C(74, 54, 32), text = C(255, 244, 230), sub = C(190, 165, 135), line = C(92, 68, 40), accent = C(255, 159, 10) },
    Bloom = { bg = C(36, 18, 28), side = C(27, 12, 20), card = C(58, 28, 44), field = C(80, 40, 62), text = C(255, 236, 244), sub = C(200, 150, 175), line = C(100, 50, 76), accent = C(255, 55, 95) },
    Serenity = { bg = C(234, 246, 246), side = C(214, 232, 232), card = C(255, 255, 255), field = C(214, 236, 236), text = C(20, 50, 52), sub = C(90, 130, 132), line = C(190, 220, 220), accent = C(0, 150, 150) },
}
THEMES.Dark = THEMES.Default

local Theme = {}
for k, v in pairs(THEMES.Default) do Theme[k] = v end

local bindings, hooks = {}, {}

-- ربط خاصية (لون) بدور من الثيم، تتحدث تلقائياً عند تغيير الثيم
local function bind(inst, prop, role)
    bindings[#bindings + 1] = { inst = inst, prop = prop, role = role }
    inst[prop] = Theme[role]
end

-- تسجيل دالة تُنفذ كل ما تغير الثيم
local function onTheme(inst, fn)
    hooks[#hooks + 1] = { inst = inst, fn = fn }
end

local function applyTheme()
    for i = #bindings, 1, -1 do
        local b = bindings[i]
        if b.inst.Parent == nil then
            table.remove(bindings, i)
        else
            pcall(function() b.inst[b.prop] = Theme[b.role] end)
        end
    end
    for i = #hooks, 1, -1 do
        local h = hooks[i]
        if h.inst.Parent == nil then
            table.remove(hooks, i)
        else
            pcall(h.fn)
        end
    end
end

-- تنظيف كل الربطات التابعة لواجهة معينة (عند حذف النافذة)
local function unbindTree(root)
    for i = #bindings, 1, -1 do
        local inst = bindings[i].inst
        if inst == root or inst:IsDescendantOf(root) then table.remove(bindings, i) end
    end
    for i = #hooks, 1, -1 do
        local inst = hooks[i].inst
        if inst == root or inst:IsDescendantOf(root) then table.remove(hooks, i) end
    end
end

local function setTheme(t)
    local src
    if type(t) == "string" then
        src = THEMES[t]
    elseif type(t) == "table" then
        src = t
    end
    if not src then return end
    for k, v in pairs(src) do
        if Theme[k] ~= nil and typeof(v) == "Color3" then
            Theme[k] = v
        end
    end
    applyTheme()
end

--==================================================================--
-- [4] دوال مساعدة
--==================================================================--
local function tween(o, time_, props, style, dir)
    pcall(function()
        TweenService:Create(o, TweenInfo.new(time_, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props):Play()
    end)
end

local function isAscii(s)
    return not tostring(s):find("[\128-\255]")
end

local function firstChar(s)
    s = tostring(s or ""):gsub("^%s+", "")
    local ok, ch = pcall(function()
        for _, cp in utf8.codes(s) do
            return utf8.char(cp)
        end
    end)
    if ok and ch then return ch end
    return "•"
end

local function fmtNum(v)
    if v == math.floor(v) then return tostring(math.floor(v)) end
    return tostring(v)
end

-- الخط ما يدعم العربي بشكل ممتاز، فنكبّر الحجم نقطتين تلقائياً لما النص عربي
local function fitArabic(lbl)
    local base = lbl.TextSize
    local function needsBig()
        if not isAscii(lbl.Text) then return true end
        if lbl:IsA("TextBox") and not isAscii(lbl.PlaceholderText) then return true end
        return false
    end
    local function upd()
        local want = needsBig() and (base + 2) or base
        if lbl.TextSize ~= want then lbl.TextSize = want end
    end
    upd()
    lbl:GetPropertyChangedSignal("Text"):Connect(upd)
end

-- إنشاء عنصر: NoFit = true يمنع تكبير الخط التلقائي
local function mk(class, props, parent)
    local o = Instance.new(class)
    local nofit = props.NoFit
    props.NoFit = nil
    for k, v in pairs(props) do
        o[k] = v
    end
    o.Parent = parent
    if not nofit and (class == "TextLabel" or class == "TextButton" or class == "TextBox") then
        fitArabic(o)
    end
    return o
end

-- إنشاء عنصر مع ربط ألوانه بالثيم
local function new(class, props, parent, binds)
    local o = mk(class, props, parent)
    if binds then
        for p, r in pairs(binds) do bind(o, p, r) end
    end
    return o
end

local function corner(o, r)
    return mk("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end

local function stroke(o, th, tr)
    local s = mk("UIStroke", { Thickness = th or 1, Transparency = tr or 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
    bind(s, "Color", "line")
    return s
end

local function pad(o, l, t, r, b)
    return mk("UIPadding", {
        PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t or l),
        PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or t or l),
    }, o)
end

local function viewport()
    local cam = workspace.CurrentCamera
    if cam then return cam.ViewportSize end
    return Vector2.new(800, 400)
end

local function mountGui(gui)
    if syn and type(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, gui)
    end
    local ok = false
    if type(gethui) == "function" then
        ok = pcall(function() gui.Parent = gethui() end)
    end
    if not ok or not gui.Parent then
        ok = pcall(function() gui.Parent = CoreGui end)
    end
    if not ok or not gui.Parent then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

-- يمنع العنصر من الخروج بالكامل برا الشاشة
local function clampToScreen(target)
    local vp = viewport()
    local pos, size = target.AbsolutePosition, target.AbsoluteSize
    local minVisible = 60
    local dx, dy = 0, 0
    if pos.X + size.X < minVisible then dx = minVisible - (pos.X + size.X) end
    if pos.X > vp.X - minVisible then dx = (vp.X - minVisible) - pos.X end
    if pos.Y < 0 then dy = -pos.Y end
    if pos.Y > vp.Y - 40 then dy = (vp.Y - 40) - pos.Y end
    if dx ~= 0 or dy ~= 0 then
        target.Position = target.Position + UDim2.fromOffset(dx, dy)
    end
end

local function safeCall(name, fn, ...)
    if type(fn) ~= "function" then return end
    local args = table.pack(...)
    task.spawn(function()
        local ok, err = pcall(fn, table.unpack(args, 1, args.n))
        if not ok then
            warn("[AppleUI] " .. tostring(name) .. " callback error: " .. tostring(err))
            Library:Notify({ Title = "Callback Error", Content = tostring(err):sub(1, 180), Duration = 5, Type = "Error" })
        end
    end)
end

-- سحب العناصر (يدعم الماوس واللمس) + حدود الشاشة
local function makeDraggable(handle, target, conns, onClick, onEnd)
    local dragging, moved = false, false
    local startPos, startMouse
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            startMouse = input.Position
            startPos = target.Position
            local conn
            conn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    conn:Disconnect()
                    if dragging then
                        dragging = false
                        if moved then
                            clampToScreen(target)
                            if onEnd then onEnd() end
                        elseif onClick then
                            onClick()
                        end
                    end
                end
            end)
        end
    end)
    conns[#conns + 1] = UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startMouse
            if d.Magnitude > 5 then moved = true end
            if moved then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
                clampToScreen(target)
            end
        end
    end)
end

-- شريط سحب أفقي: يستدعي onFrac(0..1) أثناء السحب، و onState(true/false) عند البداية والنهاية
local function dragBar(hit, page, onFrac, onState)
    local dragging = false
    local function update(x)
        local size = hit.AbsoluteSize.X
        if size <= 0 then return end
        onFrac(math.clamp((x - hit.AbsolutePosition.X) / size, 0, 1))
    end
    local function stop()
        if not dragging then return end
        dragging = false
        if page then pcall(function() page.ScrollingEnabled = true end) end
        if onState then onState(false) end
    end
    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            if page then pcall(function() page.ScrollingEnabled = false end) end
            if onState then onState(true) end
            update(input.Position.X)
            local conn
            conn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    conn:Disconnect()
                    stop()
                end
            end)
        end
    end)
    local moveConn = UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            update(input.Position.X)
        end
    end)
    hit.Destroying:Connect(function()
        pcall(function() moveConn:Disconnect() end)
        stop()
    end)
end

-- سهم صغير (⌄) مرسوم بأشكال، لأن الخط ما يدعم رموز مثل ▾
local function makeChevron(parent, position)
    local c = mk("Frame", {
        Size = UDim2.fromOffset(14, 10), Position = position, BackgroundTransparency = 1,
    }, parent)
    local l = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 2), Position = UDim2.fromScale(0.3, 0.4),
        Rotation = 45, BorderSizePixel = 0,
    }, c, { BackgroundColor3 = "sub" })
    corner(l, 1)
    local r = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8, 2), Position = UDim2.fromScale(0.7, 0.4),
        Rotation = -45, BorderSizePixel = 0,
    }, c, { BackgroundColor3 = "sub" })
    corner(r, 1)
    return c
end

-- علامة صح (✓) مرسومة بأشكال
local function makeCheck(parent, position)
    local c = mk("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(15, 11), Position = position, BackgroundTransparency = 1,
    }, parent)
    local a = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 2), Position = UDim2.fromScale(3 / 15, 8 / 11),
        Rotation = 45, BorderSizePixel = 0,
    }, c, { BackgroundColor3 = "accent" })
    corner(a, 1)
    local b = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(13, 2), Position = UDim2.fromScale(9.5 / 15, 5.5 / 11),
        Rotation = -45, BorderSizePixel = 0,
    }, c, { BackgroundColor3 = "accent" })
    corner(b, 1)
    return c
end

--==================================================================--
-- [5] حفظ الإعدادات
--==================================================================--
local Config = { enabled = false, path = nil, pending = false, loading = false }

local function serialize(obj)
    local ty = obj.Type
    if ty == "Toggle" or ty == "Slider" or ty == "Input" then
        return obj.CurrentValue
    elseif ty == "Dropdown" then
        return obj.CurrentOption
    elseif ty == "Keybind" then
        return obj.CurrentKeybind
    elseif ty == "ColorPicker" then
        local c = obj.CurrentValue
        return { c.R * 255, c.G * 255, c.B * 255 }
    end
    return nil
end

-- حفظ مؤجل (يجمع التغييرات المتقاربة بحفظة وحدة)
local function cfgSave()
    if not Config.enabled or not Config.path or type(writefile) ~= "function" then return end
    if Config.pending or Config.loading then return end
    Config.pending = true
    task.delay(0.6, function()
        Config.pending = false
        local data = {}
        for flag, obj in pairs(Library.Flags) do
            local v = serialize(obj)
            if v ~= nil then data[flag] = v end
        end
        pcall(function() writefile(Config.path, HttpService:JSONEncode(data)) end)
    end)
end

function Library:SaveConfiguration()
    Config.pending = false
    if not Config.enabled or not Config.path or type(writefile) ~= "function" then return end
    local data = {}
    for flag, obj in pairs(Library.Flags) do
        local v = serialize(obj)
        if v ~= nil then data[flag] = v end
    end
    pcall(function() writefile(Config.path, HttpService:JSONEncode(data)) end)
end

function Library:LoadConfiguration()
    if not Config.enabled or not Config.path or type(readfile) ~= "function" then return end
    local ok, raw = pcall(readfile, Config.path)
    if not ok or type(raw) ~= "string" then return end
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok2 or type(data) ~= "table" then return end
    Config.loading = true
    for flag, val in pairs(data) do
        local obj = Library.Flags[flag]
        if obj then
            pcall(function()
                if obj.Type == "ColorPicker" then
                    obj:Set(Color3.fromRGB(val[1], val[2], val[3]))
                else
                    obj:Set(val)
                end
            end)
        end
    end
    Config.loading = false
end

-- حذف ملف الإعدادات المحفوظ (يرجع كل شي للقيم الافتراضية بالتشغيل الجاي)
function Library:ResetConfiguration()
    if not Config.path then return false end
    if type(isfile) == "function" and type(delfile) == "function" then
        local ok = pcall(function()
            if isfile(Config.path) then delfile(Config.path) end
        end)
        return ok
    end
    return false
end

--==================================================================--
-- [6] الإشعارات
--==================================================================--
local notifGui, notifHolder
local notifCounter = 0

local function ensureNotif()
    if notifGui and notifGui.Parent then return end
    notifGui = mk("ScreenGui", {
        Name = "AppleUINotifications", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 1001, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, nil)
    mountGui(notifGui)
    local width = math.min(340, viewport().X - 24)
    notifHolder = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10),
        Size = UDim2.new(0, width, 1, -20), BackgroundTransparency = 1,
    }, notifGui)
    mk("UIListLayout", {
        Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Top,
    }, notifHolder)
end

-- Type: "Success" | "Error" | "Warning" | "Info" (اختياري، يضيف نقطة ملونة)
function Library:Notify(data)
    if type(data) ~= "table" then data = { Title = tostring(data), Content = "" } end
    ensureNotif()
    notifCounter = notifCounter + 1

    local kind = data.Type
    local dotColor = (kind == "Success" and GREEN) or (kind == "Error" and RED)
        or (kind == "Warning" and YELLOW) or (kind == "Info" and Theme.accent) or nil

    local card = new("CanvasGroup", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
        GroupTransparency = 1, LayoutOrder = notifCounter,
    }, notifHolder, { BackgroundColor3 = "card" })
    corner(card, 16)
    stroke(card, 1, 0.3)

    local content = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
    }, card)
    pad(content, dotColor and 32 or 14, 10, 14, 10)
    mk("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, content)

    if dotColor then
        local dot = mk("Frame", {
            Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(14, 17),
            BackgroundColor3 = dotColor, BorderSizePixel = 0,
        }, card)
        corner(dot, 4)
    end

    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        Text = tostring(data.Title or ""), Font = Enum.Font.GothamBold, TextSize = 14, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1,
    }, content, { TextColor3 = "text" })
    if data.Content and tostring(data.Content) ~= "" then
        new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
            Text = tostring(data.Content), Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2,
        }, content, { TextColor3 = "sub" })
    end

    local closed = false
    local function close()
        if closed then return end
        closed = true
        tween(card, 0.25, { GroupTransparency = 1 })
        task.delay(0.3, function() pcall(function() card:Destroy() end) end)
    end
    card.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            close()
        end
    end)
    tween(card, 0.3, { GroupTransparency = 0 })
    task.delay(tonumber(data.Duration) or 5, close)
end

--==================================================================--
-- [7] شاشة التحميل
--==================================================================--
local function showSplash(cfg)
    local g = mk("ScreenGui", {
        Name = "AppleUISplash", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 1002, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, nil)
    mountGui(g)
    local card = mk("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(280, 124), BackgroundColor3 = Theme.card, BorderSizePixel = 0, GroupTransparency = 1,
    }, g)
    corner(card, 20)
    mk("UIStroke", { Color = Theme.line, Thickness = 1, Transparency = 0.3 }, card)
    mk("TextLabel", {
        Position = UDim2.fromOffset(16, 18), Size = UDim2.new(1, -32, 0, 28), BackgroundTransparency = 1,
        Text = tostring(cfg.LoadingTitle or cfg.Name or ""), Font = Enum.Font.GothamBold, TextSize = 20,
        TextColor3 = Theme.text, TextTruncate = Enum.TextTruncate.AtEnd,
    }, card)
    mk("TextLabel", {
        Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 20), BackgroundTransparency = 1,
        Text = tostring(cfg.LoadingSubtitle or ""), Font = Enum.Font.Gotham, TextSize = 13,
        TextColor3 = Theme.sub, TextTruncate = Enum.TextTruncate.AtEnd,
    }, card)
    local track = mk("Frame", {
        Position = UDim2.new(0, 16, 1, -26), Size = UDim2.new(1, -32, 0, 5),
        BackgroundColor3 = Theme.field, BorderSizePixel = 0,
    }, card)
    corner(track, 3)
    local fill = mk("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.accent, BorderSizePixel = 0 }, track)
    corner(fill, 3)
    tween(card, 0.3, { GroupTransparency = 0 })
    tween(fill, 1.1, { Size = UDim2.new(1, 0, 1, 0) }, Enum.EasingStyle.Linear)
    task.wait(1.45)
    tween(card, 0.3, { GroupTransparency = 1 })
    task.wait(0.35)
    pcall(function() g:Destroy() end)
end

--==================================================================--
-- [8] النافذة الرئيسية
--==================================================================--
function Library:CreateWindow(cfg)
    cfg = type(cfg) == "table" and cfg or {}

    if cfg.Theme ~= nil then setTheme(cfg.Theme) end

    -- إعدادات الحفظ
    local cs = cfg.ConfigurationSaving
    if type(cs) == "table" and cs.Enabled then
        Config.enabled = true
        local folder = cs.FolderName or "AppleUI"
        pcall(function()
            if type(makefolder) == "function" and (type(isfolder) ~= "function" or not isfolder(folder)) then
                makefolder(folder)
            end
        end)
        Config.path = folder .. "/" .. tostring(cs.FileName or "Config") .. ".json"
    end

    if cfg.LoadingTitle or cfg.LoadingSubtitle then
        pcall(showSplash, cfg)
    end

    local vp = viewport()
    local W = math.clamp(math.floor(vp.X * 0.92), 300, 640)
    local H = math.clamp(math.floor(vp.Y * 0.84), 240, 440)
    local compact = W < 460
    local SB = compact and 58 or 150

    local Window = { Tabs = {}, Selected = nil }
    local conns = {}
    local visible = true
    local collapsed = false
    local maxed = false
    local curW, curH = W, H

    local gui = mk("ScreenGui", {
        Name = "AppleUI", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, nil)
    mountGui(gui)
    Window.Gui = gui

    -- الإطار الرئيسي (نقطة الارتكاز أعلى الوسط، حتى الطي والتكبير يبقون مرتبين)
    local frame = new("Frame", {
        Name = "Window", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(W, H),
        Position = UDim2.new(0.5, 0, 0.5, -math.floor(H / 2)),
        BackgroundTransparency = 0.03, BorderSizePixel = 0, Active = true,
    }, gui, { BackgroundColor3 = "side" })
    corner(frame, 16)
    stroke(frame, 1, 0.2)
    -- تدرج خفيف يعطي عمق للنافذة
    mk("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(232, 232, 232)), Rotation = 90,
    }, frame)
    local uiScale = mk("UIScale", { Scale = 1 }, frame)

    -- الشريط العلوي ------------------------------------------------
    local top = mk("Frame", { Name = "Top", Size = UDim2.new(1, 0, 0, TOPH), BackgroundTransparency = 1, Active = true }, frame)
    new("TextLabel", {
        Position = UDim2.new(0, 96, 0, 0), Size = UDim2.new(1, -192, 1, 0), BackgroundTransparency = 1,
        Text = tostring(cfg.Name or "Menu"), Font = Enum.Font.GothamBold, TextSize = 14,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, top, { TextColor3 = "text" })

    local function setVisible(v)
        visible = v
        frame.Visible = v
        if Window.Launcher then Window.Launcher.Visible = not v end
        if v then
            uiScale.Scale = 0.94
            tween(uiScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
        end
    end
    Window.SetVisibility = function(_, v) setVisible(v and true or false) end

    -- أزرار الإشارة الثلاثة (إغلاق / طي / تكبير)
    local function light(x, color, cb)
        local hit = mk("TextButton", {
            Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 24),
            Position = UDim2.new(0, x, 0.5, -12), AutoButtonColor = false,
        }, top)
        local dot = mk("Frame", {
            Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(6, 6),
            BackgroundColor3 = color, BorderSizePixel = 0, Active = false,
        }, hit)
        corner(dot, 6)
        hit.Activated:Connect(cb)
    end

    -- الجسم -------------------------------------------------------
    local body = mk("Frame", {
        Name = "Body", Position = UDim2.fromOffset(0, TOPH), Size = UDim2.new(1, 0, 1, -TOPH), BackgroundTransparency = 1,
    }, frame)

    local function applySize()
        frame.Size = collapsed and UDim2.fromOffset(curW, TOPH) or UDim2.fromOffset(curW, curH)
        body.Visible = not collapsed
    end

    light(8, RED, function() setVisible(false) end)
    light(34, YELLOW, function()
        collapsed = not collapsed
        applySize()
    end)
    light(60, GREEN, function()
        maxed = not maxed
        if maxed then
            local v = viewport()
            curW, curH = math.max(300, math.floor(v.X * 0.98)), math.max(240, math.floor(v.Y * 0.95))
        else
            curW, curH = W, H
        end
        collapsed = false
        frame.Position = UDim2.new(0.5, 0, 0.5, -math.floor(curH / 2))
        applySize()
    end)
    makeDraggable(top, frame, conns)

    -- القائمة الجانبية ----------------------------------------------
    local sidebar = new("ScrollingFrame", {
        Name = "Sidebar", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, SB, 1, -8),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
    }, body)
    mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
    pad(sidebar, 8, 4, 8, 4)

    local panel = new("Frame", {
        Name = "Panel", Position = UDim2.fromOffset(SB, 0), Size = UDim2.new(1, -(SB + 8), 1, -8),
        BorderSizePixel = 0, ClipsDescendants = true,
    }, body, { BackgroundColor3 = "bg" })
    corner(panel, 12)

    -- النوافذ المنبثقة داخل النافذة الرئيسية --------------------------
    local function openSheet(title)
        local ov = mk("TextButton", {
            Name = "Overlay", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 50,
        }, frame)
        corner(ov, 16)
        tween(ov, 0.2, { BackgroundTransparency = 0.5 })
        ov.Activated:Connect(function() ov:Destroy() end)
        local cw = math.min(340, frame.AbsoluteSize.X - 30)
        local card = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(cw, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
            Active = true, ZIndex = 51,
        }, ov, { BackgroundColor3 = "card" })
        corner(card, 14)
        stroke(card, 1, 0.3)
        pad(card, 12, 12, 12, 12)
        mk("UIListLayout", {
            Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
        }, card)
        local sc = mk("UIScale", { Scale = 0.9 }, card)
        tween(sc, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
        new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Text = tostring(title or ""),
            Font = Enum.Font.GothamBold, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 1,
        }, card, { TextColor3 = "text" })
        return ov, card
    end

    -- التبويبات ----------------------------------------------------
    local function refreshTabs()
        for _, tb in ipairs(Window.Tabs) do
            local on = (tb == Window.Selected)
            tb._page.Visible = on
            tb._btn.BackgroundColor3 = Theme.accent
            tb._btn.BackgroundTransparency = on and 0.82 or 1
            if tb._nameLbl then
                tb._nameLbl.TextColor3 = on and Theme.accent or Theme.text
            end
        end
    end
    onTheme(frame, refreshTabs)

    local function selectTab(tb)
        local changed = (Window.Selected ~= tb)
        Window.Selected = tb
        refreshTabs()
        if changed and tb._page then
            -- حركة انزلاق خفيفة عند تبديل التبويب
            tb._page.Position = UDim2.fromOffset(0, 12)
            tween(tb._page, 0.22, { Position = UDim2.fromOffset(0, 0) })
        end
    end

    function Window:CreateTab(name, icon)
        name = tostring(name or "Tab")
        local Tab = { Name = name, _order = 0, _group = nil, _count = 0 }
        local idx = #self.Tabs + 1

        local btn = mk("TextButton", {
            Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 40),
            BackgroundColor3 = Theme.accent, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = idx,
        }, sidebar)
        corner(btn, 10)

        local badge = mk("Frame", {
            Size = UDim2.fromOffset(26, 26),
            Position = compact and UDim2.new(0.5, -13, 0, 7) or UDim2.fromOffset(8, 7),
            BackgroundColor3 = BADGES[((idx - 1) % #BADGES) + 1], BorderSizePixel = 0, Active = false,
        }, btn)
        corner(badge, 7)
        mk("UIGradient", {
            Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 190, 190)), Rotation = 90,
        }, badge)

        -- اختيار الأيقونة: أيقونة المستخدم > أول حرف إنجليزي > أيقونة افتراضية
        local glyph
        if type(icon) == "string" and icon ~= "" and not isAscii(icon) then
            glyph = ((utf8.len(icon) or 0) <= 2) and icon or firstChar(icon)
        elseif isAscii(name) then
            glyph = string.upper(firstChar(name))
        else
            glyph = DEFAULT_ICONS[((idx - 1) % #DEFAULT_ICONS) + 1]
        end
        mk("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = glyph, Font = Enum.Font.GothamBold,
            TextSize = 15, TextColor3 = WHITE, NoFit = true,
        }, badge)

        if not compact then
            Tab._nameLbl = mk("TextLabel", {
                Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -48, 1, 0), BackgroundTransparency = 1,
                Text = name, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Theme.text,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            }, btn)
        end
        Tab._btn = btn

        -- تأثير عند مرور الماوس
        btn.MouseEnter:Connect(function()
            if Window.Selected ~= Tab then
                btn.BackgroundColor3 = Theme.accent
                tween(btn, 0.12, { BackgroundTransparency = 0.92 })
            end
        end)
        btn.MouseLeave:Connect(function()
            if Window.Selected ~= Tab then
                tween(btn, 0.12, { BackgroundTransparency = 1 })
            end
        end)

        local page = new("ScrollingFrame", {
            Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false,
        }, panel, { ScrollBarImageColor3 = "sub" })
        mk("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)
        mk("UIPadding", {
            PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14),
            PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 14),
        }, page)
        new("TextLabel", {
            Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Text = name, Font = Enum.Font.GothamBold,
            TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            LayoutOrder = 0,
        }, page, { TextColor3 = "text" })
        Tab._page = page

        btn.Activated:Connect(function() selectTab(Tab) end)
        self.Tabs[idx] = Tab
        if not self.Selected then selectTab(Tab) else refreshTabs() end

        function Tab:Select() selectTab(Tab) end

        ----------------------------------------------------------------
        -- دوال مساعدة للتخطيط
        ----------------------------------------------------------------
        local function nextOrder()
            Tab._order = Tab._order + 1
            return Tab._order
        end

        local function getGroup()
            if Tab._group and Tab._group.Parent then return Tab._group end
            local g = new("Frame", {
                Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BorderSizePixel = 0,
                LayoutOrder = nextOrder(),
            }, page, { BackgroundColor3 = "card" })
            corner(g, 12)
            mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, g)
            Tab._group = g
            Tab._count = 0
            return g
        end

        local function newRow(height, auto)
            local g = getGroup()
            Tab._count = Tab._count + 1
            local r = mk("Frame", {
                Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = Tab._count,
            }, g)
            if auto then r.AutomaticSize = Enum.AutomaticSize.Y end
            if Tab._count > 1 then
                new("Frame", {
                    Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -14, 0, 1),
                    BorderSizePixel = 0, BackgroundTransparency = 0.5,
                }, r, { BackgroundColor3 = "line" })
            end
            return r
        end

        local function rowLabel(row, text, widthScale)
            return new("TextLabel", {
                Position = UDim2.fromOffset(14, 0), Size = UDim2.new(widthScale or 0.55, -14, 1, 0),
                BackgroundTransparency = 1, Text = tostring(text or ""), Font = Enum.Font.GothamMedium, TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            }, row, { TextColor3 = "text" })
        end

        local function register(obj, s)
            if s and s.Flag then
                obj.Flag = s.Flag
                Library.Flags[s.Flag] = obj
            end
        end

        ----------------------------------------------------------------
        -- عنوان قسم / فاصل
        ----------------------------------------------------------------
        function Tab:CreateSection(sectionName)
            Tab._group = nil
            local lbl = new("TextLabel", {
                Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = tostring(sectionName or ""),
                Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = nextOrder(),
            }, page, { TextColor3 = "sub" })
            pad(lbl, 6, 0, 0, 0)
            local obj = { Type = "Section" }
            function obj:Set(t) lbl.Text = tostring(t) end
            function obj:Destroy() lbl:Destroy() end
            return obj
        end

        function Tab:CreateDivider()
            Tab._group = nil
            local d = mk("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, page)
            local obj = { Type = "Divider" }
            function obj:Destroy() d:Destroy() end
            return obj
        end

        ----------------------------------------------------------------
        -- نص / فقرة
        ----------------------------------------------------------------
        function Tab:CreateLabel(text, _, color)
            if type(text) == "table" then
                color = text.Color or color
                text = text.Text
            end
            local row = newRow(40, true)
            local l = new("TextLabel", {
                Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1, Text = tostring(text or ""), Font = Enum.Font.GothamMedium, TextSize = 13,
                TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
            }, row, { TextColor3 = "text" })
            pad(l, 0, 11, 0, 11)
            if typeof(color) == "Color3" then
                for i = #bindings, 1, -1 do
                    if bindings[i].inst == l then table.remove(bindings, i) end
                end
                l.TextColor3 = color
            end
            local obj = { Type = "Label" }
            function obj:Set(t) l.Text = tostring(t) end
            function obj:Destroy() row:Destroy() end
            return obj
        end

        function Tab:CreateParagraph(s)
            s = type(s) == "table" and s or {}
            local row = newRow(50, true)
            local box = mk("Frame", {
                Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
            }, row)
            pad(box, 0, 11, 0, 11)
            mk("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, box)
            local t1 = new("TextLabel", {
                Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
                Text = tostring(s.Title or ""), Font = Enum.Font.GothamBold, TextSize = 13, TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 1,
            }, box, { TextColor3 = "text" })
            local t2 = new("TextLabel", {
                Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
                Text = tostring(s.Content or ""), Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 2,
            }, box, { TextColor3 = "sub" })
            local obj = { Type = "Paragraph" }
            function obj:Set(v)
                v = type(v) == "table" and v or {}
                if v.Title ~= nil then t1.Text = tostring(v.Title) end
                if v.Content ~= nil then t2.Text = tostring(v.Content) end
            end
            function obj:Destroy() row:Destroy() end
            return obj
        end

        ----------------------------------------------------------------
        -- زر
        ----------------------------------------------------------------
        function Tab:CreateButton(s)
            if type(s) ~= "table" then s = { Name = tostring(s) } end
            local row = newRow(46)
            local b = new("TextButton", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = tostring(s.Name or "Button"),
                Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
                AutoButtonColor = false, BorderSizePixel = 0, TextTruncate = Enum.TextTruncate.AtEnd,
            }, row, { TextColor3 = "accent" })
            pad(b, 14, 0, 14, 0)
            b.InputBegan:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
                    tween(b, 0.08, { TextTransparency = 0.55 })
                end
            end)
            b.InputEnded:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
                    tween(b, 0.15, { TextTransparency = 0 })
                end
            end)
            b.Activated:Connect(function() safeCall("Button", s.Callback) end)
            local obj = { Type = "Button" }
            function obj:Set(n) b.Text = tostring(n) end
            function obj:Destroy() row:Destroy() end
            return obj
        end

        ----------------------------------------------------------------
        -- مفتاح تبديل (الصف كله قابل للضغط)
        ----------------------------------------------------------------
        function Tab:CreateToggle(s)
            s = type(s) == "table" and s or {}
            local row = newRow(46)
            rowLabel(row, s.Name or "Toggle", 0.7)
            local obj = { Type = "Toggle", CurrentValue = (s.CurrentValue == true) }
            local sw = mk("Frame", {
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
                Size = UDim2.fromOffset(50, 30), BorderSizePixel = 0,
            }, row)
            corner(sw, 15)
            local knob = mk("Frame", {
                Size = UDim2.fromOffset(26, 26), BackgroundColor3 = WHITE, BorderSizePixel = 0,
            }, sw)
            corner(knob, 13)
            mk("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.88, Thickness = 1 }, knob)
            local function render(animate)
                local on = obj.CurrentValue
                local col = on and GREEN or Theme.field
                local pos = on and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)
                if animate then
                    tween(sw, 0.18, { BackgroundColor3 = col })
                    tween(knob, 0.18, { Position = pos }, Enum.EasingStyle.Back)
                else
                    sw.BackgroundColor3 = col
                    knob.Position = pos
                end
            end
            render(false)
            onTheme(row, function() render(false) end)
            local function apply(v)
                obj.CurrentValue = (v == true)
                render(true)
                safeCall("Toggle", s.Callback, obj.CurrentValue)
                cfgSave()
            end
            local hit = mk("TextButton", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 2,
            }, row)
            hit.Activated:Connect(function() apply(not obj.CurrentValue) end)
            function obj:Set(v) apply(v) end
            function obj:Destroy() row:Destroy() end
            register(obj, s)
            return obj
        end

        ----------------------------------------------------------------
        -- سلايدر
        ----------------------------------------------------------------
        function Tab:CreateSlider(s)
            s = type(s) == "table" and s or {}
            local range = type(s.Range) == "table" and s.Range or { 0, 100 }
            local min, max = tonumber(range[1]) or 0, tonumber(range[2]) or 100
            if max <= min then max = min + 1 end
            local inc = tonumber(s.Increment) or 1
            if inc <= 0 then inc = 1 end
            local suffix = s.Suffix and (" " .. tostring(s.Suffix)) or ""

            local row = newRow(60)
            new("TextLabel", {
                Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.6, -14, 0, 20), BackgroundTransparency = 1,
                Text = tostring(s.Name or "Slider"), Font = Enum.Font.GothamMedium, TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
            }, row, { TextColor3 = "text" })
            local valLbl = new("TextLabel", {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.new(0.4, -14, 0, 20),
                BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamMedium, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Right,
            }, row, { TextColor3 = "sub" })
            local hit = mk("Frame", {
                Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 24), BackgroundTransparency = 1,
            }, row)
            local trackF = new("Frame", {
                Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.new(1, 0, 0, 6), BorderSizePixel = 0,
            }, hit, { BackgroundColor3 = "field" })
            corner(trackF, 3)
            local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0 }, trackF, { BackgroundColor3 = "accent" })
            corner(fill, 3)
            local knob = mk("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(22, 22),
                Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0,
            }, hit)
            corner(knob, 13)
            mk("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.8, Thickness = 1 }, knob)

            local obj = { Type = "Slider", CurrentValue = min }
            local function snap(raw)
                local v = math.floor((raw - min) / inc + 0.5) * inc + min
                v = math.clamp(v, min, max)
                return tonumber(string.format("%.4f", v))
            end
            local function render()
                local frac = (obj.CurrentValue - min) / (max - min)
                frac = math.clamp(frac, 0, 1)
                fill.Size = UDim2.new(frac, 0, 1, 0)
                knob.Position = UDim2.new(frac, 0, 0.5, 0)
                valLbl.Text = fmtNum(obj.CurrentValue) .. suffix
            end
            local function apply(v, fire)
                v = snap(v)
                local changed = (v ~= obj.CurrentValue)
                obj.CurrentValue = v
                render()
                if fire and changed then
                    safeCall("Slider", s.Callback, v)
                    cfgSave()
                end
            end
            obj.CurrentValue = snap(tonumber(s.CurrentValue) or min)
            render()
            dragBar(hit, page, function(frac) apply(min + (max - min) * frac, true) end, function(active)
                -- الزر يكبر أثناء السحب
                tween(knob, 0.12, { Size = active and UDim2.fromOffset(27, 27) or UDim2.fromOffset(22, 22) })
            end)
            function obj:Set(v)
                v = snap(tonumber(v) or min)
                obj.CurrentValue = v
                render()
                safeCall("Slider", s.Callback, v)
                cfgSave()
            end
            function obj:Destroy() row:Destroy() end
            register(obj, s)
            return obj
        end

        ----------------------------------------------------------------
        -- مربع كتابة
        ----------------------------------------------------------------
        function Tab:CreateInput(s)
            s = type(s) == "table" and s or {}
            local row = newRow(46)
            rowLabel(row, s.Name or "Input", 0.5)
            local box = new("Frame", {
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.new(0.45, -6, 0, 32), BorderSizePixel = 0,
            }, row, { BackgroundColor3 = "field" })
            corner(box, 8)
            -- إطار يظهر عند التركيز على الحقل
            local focusStroke = mk("UIStroke", {
                Thickness = 1.5, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
            }, box)
            bind(focusStroke, "Color", "accent")
            local tb = new("TextBox", {
                Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), BackgroundTransparency = 1,
                Text = tostring(s.CurrentValue or ""), PlaceholderText = tostring(s.PlaceholderText or ""),
                Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                ClearTextOnFocus = false, ClipsDescendants = true,
            }, box, { TextColor3 = "text", PlaceholderColor3 = "sub" })
            local obj = { Type = "Input", CurrentValue = tb.Text }
            tb.Focused:Connect(function() tween(focusStroke, 0.15, { Transparency = 0 }) end)
            tb.FocusLost:Connect(function()
                tween(focusStroke, 0.15, { Transparency = 1 })
                obj.CurrentValue = tb.Text
                safeCall("Input", s.Callback, tb.Text)
                if s.RemoveTextAfterFocusLost then tb.Text = "" end
                cfgSave()
            end)
            function obj:Set(v)
                tb.Text = tostring(v or "")
                obj.CurrentValue = tb.Text
                safeCall("Input", s.Callback, tb.Text)
                cfgSave()
            end
            function obj:Destroy() row:Destroy() end
            register(obj, s)
            return obj
        end

        ----------------------------------------------------------------
        -- قائمة منسدلة
        ----------------------------------------------------------------
        function Tab:CreateDropdown(s)
            s = type(s) == "table" and s or {}
            local row = newRow(46)
            rowLabel(row, s.Name or "Dropdown", 0.5)
            local multi = s.MultipleOptions == true
            local obj = { Type = "Dropdown", Name = tostring(s.Name or "Dropdown"), Options = {}, CurrentOption = {} }

            for _, o in ipairs(type(s.Options) == "table" and s.Options or {}) do
                obj.Options[#obj.Options + 1] = tostring(o)
            end
            local init = s.CurrentOption
            if type(init) == "string" then init = { init } end
            if type(init) == "table" then
                for _, o in ipairs(init) do
                    if tostring(o) ~= "" then obj.CurrentOption[#obj.CurrentOption + 1] = tostring(o) end
                end
            end
            if not multi and #obj.CurrentOption > 1 then obj.CurrentOption = { obj.CurrentOption[1] } end

            -- السهم مرسوم بأشكال (بدل الرمز ▾ اللي كان يطلع مربع)
            makeChevron(row, UDim2.new(1, -28, 0.5, -5))
            local valLbl = new("TextLabel", {
                AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 0), Size = UDim2.new(0.45, -4, 1, 0),
                BackgroundTransparency = 1, Text = "", Font = Enum.Font.Gotham, TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
            }, row, { TextColor3 = "sub" })
            local function updateText()
                if #obj.CurrentOption == 0 then
                    valLbl.Text = "None"
                else
                    valLbl.Text = table.concat(obj.CurrentOption, ", ")
                end
            end
            updateText()

            local function commit()
                updateText()
                safeCall("Dropdown", s.Callback, obj.CurrentOption)
                cfgSave()
            end

            local function isSelected(o)
                for _, c in ipairs(obj.CurrentOption) do
                    if c == o then return true end
                end
                return false
            end

            local function openPicker()
                local ov, card = openSheet(obj.Name)
                local maxH = math.max(70, math.min(230, frame.AbsoluteSize.Y - 150))
                local count = math.max(#obj.Options, 1)
                local sf = mk("ScrollingFrame", {
                    Size = UDim2.new(1, 0, 0, math.min(count * 42, maxH)), BackgroundTransparency = 1, BorderSizePixel = 0,
                    ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, LayoutOrder = 2,
                }, card)
                mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
                if #obj.Options == 0 then
                    new("TextLabel", {
                        Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Text = "—", Font = Enum.Font.Gotham, TextSize = 13,
                    }, sf, { TextColor3 = "sub" })
                end
                for i, o in ipairs(obj.Options) do
                    local b = new("TextButton", {
                        Size = UDim2.new(1, 0, 0, 36), Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
                    }, sf, { BackgroundColor3 = "field" })
                    corner(b, 9)
                    new("TextLabel", {
                        Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -44, 1, 0), BackgroundTransparency = 1,
                        Text = o, Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd,
                    }, b, { TextColor3 = "text" })
                    local ck = makeCheck(b, UDim2.new(1, -12, 0.5, 0))
                    ck.Visible = isSelected(o)
                    b.Activated:Connect(function()
                        if multi then
                            local found = false
                            for k, c in ipairs(obj.CurrentOption) do
                                if c == o then
                                    table.remove(obj.CurrentOption, k)
                                    found = true
                                    break
                                end
                            end
                            if not found then obj.CurrentOption[#obj.CurrentOption + 1] = o end
                            ck.Visible = not found
                            commit()
                        else
                            obj.CurrentOption = { o }
                            ov:Destroy()
                            commit()
                        end
                    end)
                end
                if multi then
                    local done = new("TextButton", {
                        Size = UDim2.new(1, 0, 0, 36), Text = "OK", Font = Enum.Font.GothamBold, TextSize = 13,
                        TextColor3 = WHITE, AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = 3,
                    }, card, { BackgroundColor3 = "accent" })
                    corner(done, 10)
                    done.Activated:Connect(function() ov:Destroy() end)
                end
            end

            local hitBtn = mk("TextButton", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 2,
            }, row)
            hitBtn.Activated:Connect(openPicker)

            function obj:Set(v)
                local list = {}
                if type(v) == "table" then
                    for _, o in ipairs(v) do list[#list + 1] = tostring(o) end
                elseif v ~= nil and tostring(v) ~= "" then
                    list[1] = tostring(v)
                end
                if not multi and #list > 1 then list = { list[1] } end
                obj.CurrentOption = list
                commit()
            end
            function obj:Refresh(newOptions)
                local opts = {}
                for _, o in ipairs(type(newOptions) == "table" and newOptions or {}) do
                    opts[#opts + 1] = tostring(o)
                end
                obj.Options = opts
                local present = {}
                for _, o in ipairs(opts) do present[o] = true end
                local kept = {}
                for _, c in ipairs(obj.CurrentOption) do
                    if present[c] then kept[#kept + 1] = c end
                end
                obj.CurrentOption = kept
                updateText()
            end
            function obj:Destroy() row:Destroy() end
            register(obj, s)
            return obj
        end

        ----------------------------------------------------------------
        -- زر كيبورد مخصص
        ----------------------------------------------------------------
        function Tab:CreateKeybind(s)
            s = type(s) == "table" and s or {}
            local row = newRow(46)
            rowLabel(row, s.Name or "Keybind", 0.6)
            local key = s.CurrentKeybind
            if typeof(key) == "EnumItem" then key = key.Name end
            local obj = { Type = "Keybind", CurrentKeybind = tostring(key or "None") }
            local btn = new("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(78, 30),
                Text = obj.CurrentKeybind, Font = Enum.Font.GothamMedium, TextSize = 12, AutoButtonColor = false, BorderSizePixel = 0,
            }, row, { BackgroundColor3 = "field", TextColor3 = "text" })
            corner(btn, 8)
            local listening, holding = false, false
            btn.Activated:Connect(function()
                listening = true
                btn.Text = "..."
            end)
            conns[#conns + 1] = UserInputService.InputBegan:Connect(function(input, gpe)
                if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
                if listening then
                    listening = false
                    local nm = input.KeyCode.Name
                    if nm == "Escape" then nm = obj.CurrentKeybind end
                    obj.CurrentKeybind = nm
                    btn.Text = nm
                    if s.CallOnChange then safeCall("Keybind", s.Callback, nm) end
                    cfgSave()
                    return
                end
                if gpe then return end
                if input.KeyCode.Name == obj.CurrentKeybind then
                    if s.HoldToInteract then
                        holding = true
                        safeCall("Keybind", s.Callback, true)
                    else
                        safeCall("Keybind", s.Callback)
                    end
                end
            end)
            conns[#conns + 1] = UserInputService.InputEnded:Connect(function(input)
                if s.HoldToInteract and holding and input.KeyCode.Name == obj.CurrentKeybind then
                    holding = false
                    safeCall("Keybind", s.Callback, false)
                end
            end)
            function obj:Set(v)
                if typeof(v) == "EnumItem" then v = v.Name end
                obj.CurrentKeybind = tostring(v)
                btn.Text = obj.CurrentKeybind
                cfgSave()
            end
            function obj:Destroy() row:Destroy() end
            register(obj, s)
            return obj
        end

        ----------------------------------------------------------------
        -- منتقي الألوان
        ----------------------------------------------------------------
        function Tab:CreateColorPicker(s)
            s = type(s) == "table" and s or {}
            local row = newRow(46)
            rowLabel(row, s.Name or "Color", 0.6)
            local obj = { Type = "ColorPicker", CurrentValue = (typeof(s.Color) == "Color3" and s.Color) or Color3.fromRGB(255, 255, 255) }
            local sw = mk("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(40, 24),
                Text = "", AutoButtonColor = false, BackgroundColor3 = obj.CurrentValue, BorderSizePixel = 0,
            }, row)
            corner(sw, 7)
            mk("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.7, Thickness = 1 }, sw)

            local function apply(c, fire)
                obj.CurrentValue = c
                sw.BackgroundColor3 = c
                if fire then
                    safeCall("ColorPicker", s.Callback, c)
                    cfgSave()
                end
            end

            sw.Activated:Connect(function()
                local ov, card = openSheet(tostring(s.Name or "Color"))
                local h, sat, val = obj.CurrentValue:ToHSV()
                local preview = mk("Frame", {
                    Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = obj.CurrentValue, BorderSizePixel = 0, LayoutOrder = 2,
                }, card)
                corner(preview, 10)
                -- كود اللون (Hex) داخل المعاينة
                local hexLbl = mk("TextLabel", {
                    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamBold,
                    TextSize = 13, TextColor3 = WHITE, NoFit = true,
                }, preview)

                local function makeBar(order)
                    local hitF = mk("Frame", {
                        Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0, LayoutOrder = order,
                    }, card)
                    corner(hitF, 11)
                    local grad = mk("UIGradient", {}, hitF)
                    local knob = mk("Frame", {
                        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18),
                        Position = UDim2.new(0, 0, 0.5, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0,
                    }, hitF)
                    corner(knob, 9)
                    mk("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1 }, knob)
                    return hitF, grad, knob
                end
                local hitH, gH, kH = makeBar(3)
                local hitS, gS, kS = makeBar(4)
                local hitV, gV, kV = makeBar(5)
                gH.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
                    ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17, 1, 1)),
                    ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 1, 1)),
                    ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 1, 1)),
                    ColorSequenceKeypoint.new(0.67, Color3.fromHSV(0.67, 1, 1)),
                    ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83, 1, 1)),
                    ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1)),
                })
                local function refresh(fire)
                    local c = Color3.fromHSV(h, sat, val)
                    preview.BackgroundColor3 = c
                    hexLbl.Text = string.format("#%02X%02X%02X",
                        math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
                    local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
                    hexLbl.TextColor3 = lum > 0.6 and Color3.new(0, 0, 0) or WHITE
                    gS.Color = ColorSequence.new(Color3.fromHSV(h, 0, 1), Color3.fromHSV(h, 1, 1))
                    gV.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, sat, 1))
                    kH.Position = UDim2.new(h, 0, 0.5, 0)
                    kS.Position = UDim2.new(sat, 0, 0.5, 0)
                    kV.Position = UDim2.new(val, 0, 0.5, 0)
                    if fire then apply(c, true) end
                end
                refresh(false)
                dragBar(hitH, nil, function(f) h = f; refresh(true) end)
                dragBar(hitS, nil, function(f) sat = f; refresh(true) end)
                dragBar(hitV, nil, function(f) val = f; refresh(true) end)

                local done = new("TextButton", {
                    Size = UDim2.new(1, 0, 0, 36), Text = "OK", Font = Enum.Font.GothamBold, TextSize = 13,
                    TextColor3 = WHITE, AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = 6,
                }, card, { BackgroundColor3 = "accent" })
                corner(done, 10)
                done.Activated:Connect(function() ov:Destroy() end)
            end)

            function obj:Set(c)
                if typeof(c) == "Color3" then apply(c, true) end
            end
            function obj:Destroy() row:Destroy() end
            register(obj, s)
            return obj
        end

        return Tab
    end

    -- الزر العائم (يظهر فقط لما تكون النافذة مخفية) -------------------
    local launcher = new("TextButton", {
        Name = "Launcher", Text = tostring(cfg.ShowText or "Menu"), Font = Enum.Font.GothamBold, TextSize = 13,
        TextColor3 = WHITE, AutoButtonColor = false, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.fromOffset(0, 36), Position = UDim2.new(0, 10, 0.5, -18), Visible = false,
    }, gui, { BackgroundColor3 = "accent" })
    corner(launcher, 18)
    pad(launcher, 18, 0, 18, 0)
    stroke(launcher, 1, 0.6)
    mk("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 200)), Rotation = 90,
    }, launcher)
    makeDraggable(launcher, launcher, conns, function() setVisible(true) end)
    Window.Launcher = launcher

    -- زر كيبورد لإخفاء/إظهار النافذة -----------------------------------
    local tk = cfg.ToggleUIKeybind
    if tk ~= nil then
        local code
        if typeof(tk) == "EnumItem" then
            code = tk
        else
            local ok, kc = pcall(function() return Enum.KeyCode[tostring(tk)] end)
            if ok then code = kc end
        end
        if code then
            conns[#conns + 1] = UserInputService.InputBegan:Connect(function(input, gpe)
                if not gpe and input.KeyCode == code then
                    setVisible(not visible)
                end
            end)
        end
    end

    function Window:ModifyTheme(t) setTheme(t) end
    function Window:Destroy()
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        unbindTree(gui)
        pcall(function() gui:Destroy() end)
        for i, w in ipairs(windows) do
            if w == Window then
                table.remove(windows, i)
                break
            end
        end
    end

    windows[#windows + 1] = Window
    setVisible(true) -- حركة الظهور الأولى
    return Window
end

--==================================================================--
-- [9] دوال المكتبة العامة
--==================================================================--
function Library:SetVisibility(v)
    for _, w in ipairs(windows) do w:SetVisibility(v) end
end

function Library:IsVisible()
    for _, w in ipairs(windows) do
        if w.Gui and w.Gui:FindFirstChild("Window") then
            return w.Gui.Window.Visible
        end
    end
    return false
end

function Library:ModifyTheme(t) setTheme(t) end

function Library:Destroy()
    for i = #windows, 1, -1 do
        pcall(function() windows[i]:Destroy() end)
    end
    windows = {}
    if notifGui then pcall(function() notifGui:Destroy() end) end
    notifGui, notifHolder = nil, nil
    genv.__AppleUILib = nil
end

genv.__AppleUILib = Library

return Library
