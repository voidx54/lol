--[[
    Apple Script Library
    Runs scripts only: Delta workspace files (any type), URLs, pasted code.
]]

local req = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or (krnl and krnl.request) or request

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

local genv = (type(getgenv) == "function" and getgenv()) or _G
if type(genv.__AppleScriptLibrary) == "table" and type(genv.__AppleScriptLibrary.Destroy) == "function" then
    pcall(genv.__AppleScriptLibrary.Destroy)
end

--==================================================================--
-- Constants
--==================================================================--
local ROOT        = "ScriptLibrary"
local SCRIPTS_DIR = ROOT .. "/Scripts"
local LIB_FILE    = ROOT .. "/library.json"
local SET_FILE    = ROOT .. "/settings.json"

local ACCENTS = {
    Color3.fromRGB(10, 132, 255),
    Color3.fromRGB(48, 209, 88),
    Color3.fromRGB(255, 159, 10),
    Color3.fromRGB(255, 55, 95),
    Color3.fromRGB(191, 90, 242),
}
local GREEN  = Color3.fromRGB(48, 209, 88)
local RED    = Color3.fromRGB(255, 69, 58)
local ORANGE = Color3.fromRGB(255, 159, 10)
local YELLOW = Color3.fromRGB(255, 189, 46)
local BLUE   = Color3.fromRGB(10, 132, 255)
local WHITE  = Color3.new(1, 1, 1)

local TOP = 44
local TAB = 54

--==================================================================--
-- Text helpers
--==================================================================--
local function trim(s)
    return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function norm(p)
    p = tostring(p or ""):gsub("\\", "/")
    p = p:gsub("^%./", "")
    return p
end

local function baseName(p)
    return tostring(p):match("([^/]+)$") or tostring(p)
end

local function stripExt(n)
    return (tostring(n):gsub("%.[%w_]+$", ""))
end

local function isUrl(s)
    return tostring(s):match("^https?://%S+$") ~= nil
end

local function nameFromRef(ref)
    local r = tostring(ref):gsub("[?#].*$", "")
    local n = stripExt(baseName(r))
    if n == "" then n = "Script" end
    return n
end

local function sanitize(name)
    local s = tostring(name):gsub("[^%w_%-]", "_")
    return s:sub(1, 24)
end

local function clean(src)
    src = tostring(src or "")
    if src:sub(1, 3) == "\239\187\191" then
        src = src:sub(4)
    end
    return src
end

local function normalizeUrl(u)
    u = trim(u)
    local user, repo, branch, path = u:match("^https?://github%.com/([^/]+)/([^/]+)/blob/([^/]+)/(.+)$")
    if user then
        return ("https://raw.githubusercontent.com/%s/%s/%s/%s"):format(user, repo, branch, path)
    end
    local id = u:match("^https?://pastebin%.com/(%w+)$")
    if id then
        return "https://pastebin.com/raw/" .. id
    end
    return u
end

--==================================================================--
-- File system wrapper
--==================================================================--
local FS = {}
FS.canRead  = type(readfile) == "function"
FS.canWrite = type(writefile) == "function"
FS.canList  = type(listfiles) == "function"

function FS.read(p)
    if not FS.canRead then return nil end
    local ok, r = pcall(readfile, p)
    if ok and type(r) == "string" then return r end
    return nil
end

function FS.write(p, c)
    if not FS.canWrite then return false end
    local ok = pcall(writefile, p, c)
    return ok
end

function FS.isFile(p)
    if type(isfile) == "function" then
        local ok, r = pcall(isfile, p)
        if ok then return r == true end
    end
    return FS.read(p) ~= nil
end

function FS.isFolder(p)
    if type(isfolder) == "function" then
        local ok, r = pcall(isfolder, p)
        if ok then return r == true end
    end
    if FS.canList then
        local ok = pcall(listfiles, p)
        return ok
    end
    return false
end

function FS.mkdir(p)
    if type(makefolder) ~= "function" then return end
    if FS.isFolder(p) then return end
    pcall(makefolder, p)
end

function FS.del(p)
    if type(delfile) == "function" then
        return (pcall(delfile, p))
    end
    return false
end

function FS.list(p)
    if not FS.canList then return {} end
    p = p or ""
    local tries = (p == "") and { "", "." } or { p }
    for _, q in ipairs(tries) do
        local ok, r = pcall(listfiles, q)
        if ok and type(r) == "table" then
            local out = {}
            for _, x in ipairs(r) do
                local n = norm(x)
                if p ~= "" and n:sub(1, #p + 1) ~= p .. "/" then
                    n = p .. "/" .. n
                end
                out[#out + 1] = n
            end
            if #out > 0 then
                table.sort(out, function(a, b) return a:lower() < b:lower() end)
                return out
            end
        end
    end
    return {}
end

FS.mkdir(ROOT)
FS.mkdir(SCRIPTS_DIR)

--==================================================================--
-- JSON / settings / library
--==================================================================--
local function jsonEncode(v)
    local ok, r = pcall(HttpService.JSONEncode, HttpService, v)
    if ok then return r end
    return "[]"
end

local function jsonDecode(s)
    local ok, r = pcall(HttpService.JSONDecode, HttpService, s)
    if ok then return r end
    return nil
end

local settings = { lang = "ar", theme = "dark", accent = 1, confirmDelete = true, glass = true }

local function saveSettings()
    FS.mkdir(ROOT)
    FS.write(SET_FILE, jsonEncode(settings))
end

do
    local raw = FS.read(SET_FILE)
    if raw then
        local data = jsonDecode(raw)
        if type(data) == "table" then
            for k, v in pairs(data) do
                if settings[k] ~= nil and type(v) == type(settings[k]) then
                    settings[k] = v
                end
            end
        end
    end
end

local library = {}

local function saveLibrary()
    FS.mkdir(ROOT)
    FS.mkdir(SCRIPTS_DIR)
    FS.write(LIB_FILE, jsonEncode(library))
end

do
    local raw = FS.read(LIB_FILE)
    if raw then
        local data = jsonDecode(raw)
        if type(data) == "table" then
            for _, e in ipairs(data) do
                if type(e) == "table" and type(e.name) == "string" and type(e.kind) == "string" and type(e.ref) == "string" then
                    if type(e.id) ~= "string" then
                        e.id = tostring(os.time()) .. tostring(math.random(100, 999))
                    end
                    library[#library + 1] = e
                end
            end
        end
    end
end

--==================================================================--
-- Strings
--==================================================================--
local STR = {
    ar = {
        title = "مكتبة السكربتات",
        tab_lib = "المكتبة", tab_files = "الملفات", tab_run = "تشغيل", tab_log = "السجل", tab_set = "الإعدادات",
        search_ph = "ابحث أو اكتب اسم ملف / رابط",
        run = "تشغيل", open = "فتح", save = "حفظ", clear = "مسح", paste = "لصق",
        cancel = "إلغاء", yes = "نعم، احذف",
        empty_lib = "المكتبة فارغة\nاكتب اسم سكربت من ملفات Delta أو رابط ثم اضغط +",
        empty_folder = "لا توجد ملفات هنا",
        title_ph = "اسم السكربت / اسم ملف / رابط",
        editor_ph = "-- الصق السكربت هنا",
        not_found = "ما لقيت الملف: ",
        pick_title = "اختر الملف",
        pick_msg = "تم العثور على أكثر من نتيجة",
        added = "تمت الإضافة: ",
        exists = "موجود مسبقاً: ",
        deleted = "تم الحذف",
        del_title = "حذف السكربت",
        del_msg = "هل تريد حذف هذا السكربت من المكتبة؟",
        running = "تشغيل",
        empty = "السكربت فارغ",
        syntax_err = "خطأ في السكربت (شوف السجل)",
        run_err = "خطأ أثناء التشغيل (شوف السجل)",
        saved = "تم الحفظ: ",
        opened = "تم الفتح: ",
        fetching = "جاري الجلب...",
        fetch_fail = "فشل جلب الرابط",
        read_fail = "تعذر قراءة الملف",
        no_fs = "عرض الملفات غير مدعوم في هذا المشغل",
        no_load = "المشغل لا يدعم تشغيل الأكواد",
        kind_file = "ملف", kind_url = "رابط", kind_code = "كود محفوظ",
        set_lang = "اللغة", set_theme = "المظهر", set_accent = "اللون",
        set_glass = "شفافية النافذة", set_confirm = "تأكيد قبل الحذف",
        theme_dark = "داكن", theme_light = "فاتح",
        sec_look = "المظهر", sec_behave = "السلوك", sec_info = "معلومات", sec_actions = "إجراءات",
        executor = "المشغّل", fs_support = "دعم الملفات", ls_support = "تشغيل الأكواد",
        req_support = "طلبات الشبكة", lib_count = "عدد السكربتات", folder = "المجلد",
        clear_lib = "مسح المكتبة", clear_lib_msg = "سيتم حذف كل السكربتات من المكتبة",
        reload_ui = "إعادة تحميل الواجهة", unload = "إغلاق السكربت",
        log_empty = "لا يوجد سجل بعد", clear_log = "مسح السجل",
        pasted = "تم اللصق", clipboard_empty = "الحافظة فارغة",
        yes_s = "نعم", no_s = "لا",
        files_title = "ملفات workspace",
    },
    en = {
        title = "Script Library",
        tab_lib = "Library", tab_files = "Files", tab_run = "Run", tab_log = "Log", tab_set = "Settings",
        search_ph = "Search or type a file name / URL",
        run = "Run", open = "Open", save = "Save", clear = "Clear", paste = "Paste",
        cancel = "Cancel", yes = "Yes, delete",
        empty_lib = "Library is empty\nType a Delta file name or a URL, then tap +",
        empty_folder = "No files here",
        title_ph = "Script name / file name / URL",
        editor_ph = "-- paste your script here",
        not_found = "File not found: ",
        pick_title = "Choose a file",
        pick_msg = "More than one match found",
        added = "Added: ",
        exists = "Already added: ",
        deleted = "Deleted",
        del_title = "Delete script",
        del_msg = "Remove this script from the library?",
        running = "Running",
        empty = "Script is empty",
        syntax_err = "Script error (see Log)",
        run_err = "Runtime error (see Log)",
        saved = "Saved: ",
        opened = "Opened: ",
        fetching = "Fetching...",
        fetch_fail = "Failed to fetch URL",
        read_fail = "Could not read file",
        no_fs = "File listing is not supported by this executor",
        no_load = "This executor can't run code",
        kind_file = "File", kind_url = "URL", kind_code = "Saved code",
        set_lang = "Language", set_theme = "Appearance", set_accent = "Accent",
        set_glass = "Window transparency", set_confirm = "Confirm before delete",
        theme_dark = "Dark", theme_light = "Light",
        sec_look = "APPEARANCE", sec_behave = "BEHAVIOR", sec_info = "INFO", sec_actions = "ACTIONS",
        executor = "Executor", fs_support = "File support", ls_support = "Code execution",
        req_support = "Network requests", lib_count = "Scripts", folder = "Folder",
        clear_lib = "Clear library", clear_lib_msg = "All scripts will be removed from the library",
        reload_ui = "Reload interface", unload = "Unload script",
        log_empty = "No log yet", clear_log = "Clear log",
        pasted = "Pasted", clipboard_empty = "Clipboard is empty",
        yes_s = "Yes", no_s = "No",
        files_title = "Workspace files",
    },
}

local function t(k)
    local l = STR[settings.lang] or STR.ar
    return l[k] or STR.en[k] or k
end

--==================================================================--
-- Forward declarations / state
--==================================================================--
local ui = { conns = {} }
local state = {
    tab = "lib",
    search = "",
    filesPath = "",
    filesQuery = "",
    winPos = nil,
    launcherPos = nil,
    visible = true,
    collapsed = false,
    maximized = false,
    editorText = "",
    editorTitle = "",
    editingId = nil,
}
local logs = {}

local setTab, renderLibrary, renderFiles, renderLog, toast, rebuild, build

--==================================================================--
-- Logging
--==================================================================--
local function addLog(kind, msg)
    logs[#logs + 1] = { kind = kind, msg = tostring(msg), time = os.date("%H:%M:%S") }
    while #logs > 100 do table.remove(logs, 1) end
    pcall(function() print("[ScriptLibrary] " .. tostring(msg)) end)
    if state.tab == "log" and renderLog then
        pcall(renderLog)
    end
end

--==================================================================--
-- Networking
--==================================================================--
local function httpGet(url)
    url = normalizeUrl(url)
    local lastErr = "request failed"
    if type(req) == "function" then
        local ok, res = pcall(req, { Url = url, Method = "GET" })
        if ok and type(res) == "table" then
            local body = res.Body or res.body
            local code = tonumber(res.StatusCode or res.status_code or res.Status)
            if type(body) == "string" and body ~= "" and (not code or (code >= 200 and code < 300)) then
                return body
            end
            lastErr = "HTTP " .. tostring(code or "?")
        elseif not ok then
            lastErr = tostring(res)
        end
    end
    local ok, r = pcall(function() return game:HttpGet(url, true) end)
    if ok and type(r) == "string" and r ~= "" then return r end
    ok, r = pcall(function() return game:HttpGetAsync(url) end)
    if ok and type(r) == "string" and r ~= "" then return r end
    ok, r = pcall(function() return HttpService:GetAsync(url) end)
    if ok and type(r) == "string" and r ~= "" then return r end
    return nil, lastErr
end

--==================================================================--
-- Script execution (supports any script)
--==================================================================--
local function compile(src, name)
    local firstErr
    if type(loadstring) == "function" then
        local ok, a, b = pcall(loadstring, src, "=" .. tostring(name))
        if ok and type(a) == "function" then return a end
        firstErr = ok and b or a
        ok, a, b = pcall(loadstring, src)
        if ok and type(a) == "function" then return a end
        firstErr = firstErr or (ok and b or a)
    end
    if type(load) == "function" then
        local ok, a, b = pcall(load, src, "=" .. tostring(name))
        if ok and type(a) == "function" then return a end
        firstErr = firstErr or (ok and b or a)
        ok, a, b = pcall(load, src)
        if ok and type(a) == "function" then return a end
    end
    return nil, firstErr or t("no_load")
end

-- Must be called from a thread (task.spawn): may yield when the source is only a URL.
local function runSource(name, src)
    name = tostring(name or "Script")
    src = clean(src)
    local tr = trim(src)
    if tr == "" then
        addLog("err", name .. " ✖ " .. t("empty"))
        toast(t("empty"), "err")
        return false
    end

    -- a text file that only contains a link: fetch the real script
    if isUrl(tr) and not tr:find("%s") then
        toast(t("fetching"), "info")
        local body, err = httpGet(tr)
        if not body then
            addLog("err", name .. " ✖ " .. t("fetch_fail") .. " (" .. tostring(err) .. ")")
            toast(t("fetch_fail"), "err")
            return false
        end
        src = clean(body)
    end

    local fn, err = compile(src, name)
    if not fn then
        addLog("err", name .. " ✖ " .. tostring(err))
        toast(t("syntax_err"), "err")
        return false
    end

    addLog("info", name .. " ▶")
    toast(t("running") .. ": " .. name, "ok")
    task.spawn(function()
        local ok, e = xpcall(fn, function(m)
            local tb = ""
            if debug and debug.traceback then
                local good, res = pcall(debug.traceback, "", 2)
                if good then tb = "\n" .. tostring(res) end
            end
            return tostring(m) .. tb
        end)
        if ok then
            addLog("ok", name .. " ✔")
        else
            addLog("err", name .. " ✖ " .. tostring(e):sub(1, 400))
            toast(t("run_err"), "err")
        end
    end)
    return true
end

local function runFile(path, name)
    task.spawn(function()
        local s = FS.read(path)
        if not s then
            addLog("err", tostring(name) .. " ✖ " .. t("read_fail"))
            toast(t("read_fail"), "err")
            return
        end
        runSource(name or nameFromRef(path), s)
    end)
end

local function runUrl(url, name)
    task.spawn(function()
        toast(t("fetching"), "info")
        local body, err = httpGet(url)
        if not body then
            addLog("err", tostring(name) .. " ✖ " .. t("fetch_fail") .. " (" .. tostring(err) .. ")")
            toast(t("fetch_fail"), "err")
            return
        end
        runSource(name or nameFromRef(url), body)
    end)
end

local function runEntry(e)
    if e.kind == "url" then
        runUrl(e.ref, e.name)
    elseif e.kind == "file" then
        runFile(e.ref, e.name)
    else
        task.spawn(function()
            local s = FS.read(e.ref) or e.code
            if not s then
                addLog("err", e.name .. " ✖ " .. t("read_fail"))
                toast(t("read_fail"), "err")
                return
            end
            runSource(e.name, s)
        end)
    end
end

--==================================================================--
-- Finding files by name (any extension)
--==================================================================--
local EXTS = { "", ".lua", ".txt", ".luau", ".lua.txt", ".script", ".rbxs" }

local function scanFiles(dir, depth, out, limit)
    if depth < 0 or #out >= limit then return end
    for _, p in ipairs(FS.list(dir)) do
        if #out >= limit then return end
        if FS.isFolder(p) then
            if p ~= ROOT then
                scanFiles(p, depth - 1, out, limit)
            end
        else
            out[#out + 1] = p
        end
    end
end

local function findByName(q)
    q = norm(trim(q))
    q = q:gsub("^[\"']", ""):gsub("[\"']$", "")
    if q == "" then return {} end
    local found, seen = {}, {}
    local function add(p)
        if not seen[p] then
            seen[p] = true
            found[#found + 1] = p
        end
    end
    for _, e in ipairs(EXTS) do
        local p = q .. e
        if FS.isFile(p) then add(p) end
    end
    if #found > 0 then return found end

    local all = {}
    scanFiles("", 4, all, 4000)
    local qb = baseName(q):lower()
    local qn = stripExt(baseName(q)):lower()
    local exact, partial = {}, {}
    for _, p in ipairs(all) do
        local b = baseName(p):lower()
        local bn = stripExt(b)
        if b == qb or bn == qn or b == qn then
            exact[#exact + 1] = p
        elseif qn ~= "" and b:find(qn, 1, true) then
            partial[#partial + 1] = p
        end
    end
    local res = (#exact > 0) and exact or partial
    while #res > 40 do table.remove(res) end
    return res
end

local function resolveInput(text)
    text = trim(text)
    if text == "" then return nil, {} end
    if isUrl(text) then
        return "url", { normalizeUrl(text) }
    end
    return "file", findByName(text)
end

--==================================================================--
-- Library operations
--==================================================================--
local function addToLibrary(kind, ref, name)
    for _, e in ipairs(library) do
        if e.kind == kind and e.ref == ref then
            toast(t("exists") .. e.name, "info")
            return false
        end
    end
    local entry = {
        id = tostring(os.time()) .. tostring(math.random(100, 999)),
        name = name or nameFromRef(ref),
        kind = kind,
        ref = ref,
    }
    library[#library + 1] = entry
    saveLibrary()
    if renderLibrary then renderLibrary() end
    toast(t("added") .. entry.name, "ok")
    return true
end

local function removeEntry(e)
    for i, x in ipairs(library) do
        if x == e then
            table.remove(library, i)
            break
        end
    end
    if e.kind == "code" and e.ref and e.ref:sub(1, 7) ~= "memory:" then
        FS.del(e.ref)
    end
    if state.editingId == e.id then state.editingId = nil end
    saveLibrary()
    if renderLibrary then renderLibrary() end
    toast(t("deleted"), "ok")
end

--==================================================================--
-- UI helpers
--==================================================================--
local P = {}
local A = ACCENTS[1]

local function palette()
    if settings.theme == "light" then
        return {
            bg = Color3.fromRGB(242, 242, 247), card = Color3.fromRGB(255, 255, 255),
            field = Color3.fromRGB(229, 229, 234), text = Color3.fromRGB(0, 0, 0),
            sub = Color3.fromRGB(110, 110, 118), line = Color3.fromRGB(209, 209, 214),
        }
    end
    return {
        bg = Color3.fromRGB(28, 28, 30), card = Color3.fromRGB(44, 44, 46),
        field = Color3.fromRGB(58, 58, 60), text = Color3.fromRGB(255, 255, 255),
        sub = Color3.fromRGB(152, 152, 157), line = Color3.fromRGB(72, 72, 74),
    }
end

local function tween(o, time_, props, style)
    pcall(function()
        local tw = TweenService:Create(o, TweenInfo.new(time_, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
        tw:Play()
    end)
end

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        o[k] = v
    end
    o.Parent = parent
    return o
end

local function corner(o, r)
    return mk("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end

local function stroke(o, color, th, tr)
    return mk("UIStroke", {
        Color = color, Thickness = th or 1, Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, o)
end

local function pad(o, l, tp, r, b)
    return mk("UIPadding", {
        PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, tp or l),
        PaddingRight = UDim.new(0, r or l), PaddingBottom = UDim.new(0, b or tp or l),
    }, o)
end

local function label(parent, props)
    local base = {
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14,
        TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "", BorderSizePixel = 0,
    }
    for k, v in pairs(props) do base[k] = v end
    return mk("TextLabel", base, parent)
end

local function track(c)
    ui.conns[#ui.conns + 1] = c
    return c
end

local function button(parent, props, cb, radius)
    local base = {
        AutoButtonColor = false, BackgroundColor3 = P.card, Font = Enum.Font.GothamBold,
        TextSize = 13, TextColor3 = P.text, Text = "", BorderSizePixel = 0,
    }
    for k, v in pairs(props) do base[k] = v end
    local b = mk("TextButton", base, parent)
    corner(b, radius or 10)
    local baseTr = base.BackgroundTransparency or 0
    b.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            tween(b, 0.08, { BackgroundTransparency = math.min(1, baseTr + 0.3) })
        end
    end)
    b.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            tween(b, 0.12, { BackgroundTransparency = baseTr })
        end
    end)
    if cb then b.Activated:Connect(cb) end
    return b
end

local function styled(parent, text, style, cb, extra)
    local props = { Text = text }
    if style == "accent" then
        props.BackgroundColor3 = A; props.TextColor3 = WHITE
    elseif style == "green" then
        props.BackgroundColor3 = GREEN; props.TextColor3 = WHITE
    elseif style == "red" then
        props.BackgroundColor3 = P.field; props.TextColor3 = RED
    elseif style == "tint" then
        props.BackgroundColor3 = P.field; props.TextColor3 = A
    else
        props.BackgroundColor3 = P.field; props.TextColor3 = P.text
    end
    if extra then
        for k, v in pairs(extra) do props[k] = v end
    end
    return button(parent, props, cb)
end

local function btnRow(parent, specs)
    mk("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center,
    }, parent)
    local n = #specs
    for i, s in ipairs(specs) do
        local b = styled(parent, s.text, s.style, s.cb, { LayoutOrder = i })
        b.Size = UDim2.new(1 / n, -(6 * (n - 1)) / n, 1, 0)
    end
end

local function listFrame(parent, y)
    local sf = mk("ScrollingFrame", {
        Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 1, -y),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        ScrollBarImageColor3 = P.sub, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
    }, parent)
    mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
    pad(sf, 0, 0, 5, 0)
    return sf
end

local function clearList(list)
    for _, c in ipairs(list:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
end

local function emptyLabel(list, text)
    label(list, {
        Size = UDim2.new(1, 0, 0, 90), Text = text, TextColor3 = P.sub, TextSize = 13,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1,
    })
end

local function makeDraggable(handle, target, onClick, onEnd)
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
                            if onEnd then onEnd() end
                        elseif onClick then
                            onClick()
                        end
                    end
                end
            end)
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startMouse
            if d.Magnitude > 5 then moved = true end
            if moved then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end
    end))
end

--==================================================================--
-- Toast
--==================================================================--
toast = function(msg, kind)
    if not ui.toast then return end
    pcall(function()
        ui.toastToken = (ui.toastToken or 0) + 1
        local token = ui.toastToken
        local icon, col = "ℹ", A
        if kind == "ok" then icon, col = "✔", GREEN
        elseif kind == "err" then icon, col = "✖", RED end
        ui.toastIcon.Text = icon
        ui.toastIcon.TextColor3 = col
        ui.toastText.Text = tostring(msg)
        ui.toast.Visible = true
        ui.toast.Position = UDim2.new(0.5, 0, 0, -80)
        tween(ui.toast, 0.28, { Position = UDim2.new(0.5, 0, 0, 14) }, Enum.EasingStyle.Back)
        task.delay(2.6, function()
            if ui.toastToken == token and ui.toast then
                tween(ui.toast, 0.25, { Position = UDim2.new(0.5, 0, 0, -80) })
            end
        end)
    end)
end

--==================================================================--
-- Sheet / dialog
--==================================================================--
local function sheet(title, message, items, cancelText)
    if not ui.window then return end
    local ov = mk("TextButton", {
        Name = "Overlay", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 50,
    }, ui.window)
    corner(ov, 16)
    ov.Activated:Connect(function() ov:Destroy() end)

    local cw = math.min(330, ui.W - 30)
    local card = mk("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(cw, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = P.card, BorderSizePixel = 0, Active = true, ZIndex = 51,
    }, ov)
    corner(card, 14)
    stroke(card, P.line, 1, 0.3)
    pad(card, 12, 12, 12, 12)
    mk("UIListLayout", {
        Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
    }, card)

    label(card, {
        Size = UDim2.new(1, 0, 0, 20), Text = title, Font = Enum.Font.GothamBold, TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1,
    })
    if message and message ~= "" then
        label(card, {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = message,
            TextColor3 = P.sub, TextSize = 12, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2,
        })
    end

    local maxH = math.max(60, math.min(190, ui.H - 190))
    local listH = math.min(#items * 44, maxH)
    local sf = mk("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, listH), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        LayoutOrder = 3,
    }, card)
    mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
    for i, it in ipairs(items) do
        local b = styled(sf, it.text, it.style or "gray", function()
            ov:Destroy()
            if it.cb then it.cb() end
        end, { LayoutOrder = i, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd })
        b.Size = UDim2.new(1, 0, 0, 38)
    end

    local cb = styled(card, cancelText or t("cancel"), "gray", function() ov:Destroy() end, { LayoutOrder = 4 })
    cb.Size = UDim2.new(1, 0, 0, 36)
end

local function chooseFile(list, cb)
    if #list == 1 then
        cb(list[1])
        return
    end
    local items = {}
    for _, p in ipairs(list) do
        items[#items + 1] = { text = p, cb = function() cb(p) end }
    end
    sheet(t("pick_title"), t("pick_msg"), items)
end

--==================================================================--
-- Editor / library actions that touch the UI
--==================================================================--
local function setEditor(title, text, editingId)
    state.editorTitle = title or ""
    state.editorText = text or ""
    state.editingId = editingId
    if ui.editorBox then ui.editorBox.Text = state.editorText end
    if ui.editorTitle then ui.editorTitle.Text = state.editorTitle end
end

local function openInEditor(entry)
    task.spawn(function()
        local src, err
        if entry.kind == "url" then
            toast(t("fetching"), "info")
            src, err = httpGet(entry.ref)
        else
            src = FS.read(entry.ref) or entry.code
        end
        if not src then
            toast(t("read_fail"), "err")
            return
        end
        setEditor(entry.name, clean(src), (entry.kind == "code") and entry.id or nil)
        if setTab then setTab("run") end
    end)
end

local function openByText(text)
    task.spawn(function()
        local kind, list = resolveInput(text)
        if not kind then return end
        local function load(k, ref)
            local src
            if k == "url" then
                toast(t("fetching"), "info")
                src = httpGet(ref)
            else
                src = FS.read(ref)
            end
            if not src then
                toast(t("read_fail"), "err")
                return
            end
            setEditor(nameFromRef(ref), clean(src), nil)
            toast(t("opened") .. nameFromRef(ref), "ok")
        end
        if kind == "url" then
            load("url", list[1])
        elseif #list == 0 then
            toast(t("not_found") .. trim(text), "err")
        else
            chooseFile(list, function(p) task.spawn(load, "file", p) end)
        end
    end)
end

local function saveEditor()
    if not ui.editorBox then return end
    local code = ui.editorBox.Text
    if trim(code) == "" then
        toast(t("empty"), "err")
        return
    end
    local name = trim(ui.editorTitle.Text)
    if isUrl(name) then name = nameFromRef(name) end
    if name == "" then name = "Script " .. (#library + 1) end

    local entry
    if state.editingId then
        for _, e in ipairs(library) do
            if e.id == state.editingId then entry = e end
        end
    end
    if entry then
        entry.name = name
        if entry.kind == "code" and FS.canWrite and entry.ref:sub(1, 7) ~= "memory:" then
            FS.write(entry.ref, code)
            entry.code = nil
        else
            entry.code = code
        end
    else
        local id = tostring(os.time()) .. tostring(math.random(100, 999))
        entry = { id = id, name = name, kind = "code" }
        local ok = false
        if FS.canWrite then
            entry.ref = SCRIPTS_DIR .. "/" .. sanitize(name) .. "_" .. id .. ".lua"
            ok = FS.write(entry.ref, code)
        end
        if not ok then
            entry.ref = "memory:" .. id
            entry.code = code
        end
        library[#library + 1] = entry
    end
    state.editingId = entry.id
    saveLibrary()
    if renderLibrary then renderLibrary() end
    toast(t("saved") .. name, "ok")
end

local function runEditor()
    if not ui.editorBox then return end
    local code = ui.editorBox.Text
    local name = trim(ui.editorTitle.Text)
    if name == "" then name = "Editor" end
    task.spawn(function()
        runSource(name, code)
    end)
end

local function runTyped(text)
    task.spawn(function()
        local kind, list = resolveInput(text)
        if not kind then return end
        if kind == "url" then
            runUrl(list[1], nameFromRef(list[1]))
        elseif #list == 0 then
            toast(t("not_found") .. trim(text), "err")
        else
            chooseFile(list, function(p) runFile(p, nameFromRef(p)) end)
        end
    end)
end

local function addTyped(text)
    task.spawn(function()
        local kind, list = resolveInput(text)
        if not kind then return end
        if kind == "url" then
            addToLibrary("url", list[1], nameFromRef(list[1]))
        elseif #list == 0 then
            toast(t("not_found") .. trim(text), "err")
        else
            chooseFile(list, function(p) addToLibrary("file", p, nameFromRef(p)) end)
        end
    end)
end

local function confirmDelete(e)
    if settings.confirmDelete then
        sheet(t("del_title"), t("del_msg") .. "\n" .. e.name, {
            { text = t("yes"), style = "red", cb = function() removeEntry(e) end },
        })
    else
        removeEntry(e)
    end
end

--==================================================================--
-- Renderers
--==================================================================--
local KIND_COLOR = { file = BLUE, url = GREEN, code = ORANGE }
local KIND_GLYPH = { file = "📄", url = "🌐", code = "{ }" }

renderLibrary = function()
    local list = ui.libList
    if not list then return end
    clearList(list)
    local q = (state.search or ""):lower()
    local n = 0
    for i, e in ipairs(library) do
        local hay = (e.name .. " " .. tostring(e.ref)):lower()
        if q == "" or hay:find(q, 1, true) then
            n = n + 1
            local card = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = P.card, BorderSizePixel = 0, LayoutOrder = i,
            }, list)
            corner(card, 12)

            local icon = mk("Frame", {
                Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(9, 9),
                BackgroundColor3 = KIND_COLOR[e.kind] or BLUE, BorderSizePixel = 0,
            }, card)
            corner(icon, 9)
            label(icon, {
                Size = UDim2.fromScale(1, 1), Text = KIND_GLYPH[e.kind] or "📄", TextSize = 15,
                Font = Enum.Font.GothamBold, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Center,
            })

            local right = ui.compact and 112 or 176
            label(card, {
                Position = UDim2.fromOffset(52, 7), Size = UDim2.new(1, -(52 + right), 0, 20),
                Text = e.name, Font = Enum.Font.GothamBold, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd,
            })
            local kindText = (e.kind == "url" and t("kind_url")) or (e.kind == "file" and t("kind_file")) or t("kind_code")
            local subText = kindText
            if e.kind ~= "code" then subText = kindText .. " • " .. tostring(e.ref) end
            label(card, {
                Position = UDim2.fromOffset(52, 28), Size = UDim2.new(1, -(52 + right), 0, 16),
                Text = subText, TextColor3 = P.sub, TextSize = 11, Font = Enum.Font.Gotham,
                TextTruncate = Enum.TextTruncate.AtEnd,
            })

            local del = styled(card, "🗑", "red", function() confirmDelete(e) end, { TextSize = 14 })
            del.AnchorPoint = Vector2.new(1, 0.5)
            del.Position = UDim2.new(1, -8, 0.5, 0)
            del.Size = UDim2.fromOffset(30, 30)

            local edit = styled(card, "✎", "tint", function() openInEditor(e) end, { TextSize = 15 })
            edit.AnchorPoint = Vector2.new(1, 0.5)
            edit.Position = UDim2.new(1, -42, 0.5, 0)
            edit.Size = UDim2.fromOffset(30, 30)

            local run = styled(card, ui.compact and "▶" or ("▶ " .. t("run")), "accent", function() runEntry(e) end, { TextSize = 12 })
            run.AnchorPoint = Vector2.new(1, 0.5)
            run.Position = UDim2.new(1, -76, 0.5, 0)
            run.Size = ui.compact and UDim2.fromOffset(30, 30) or UDim2.fromOffset(66, 30)
        end
    end
    if n == 0 then
        emptyLabel(list, t("empty_lib"))
    end
end

renderFiles = function()
    local list = ui.filesList
    if not list then return end
    clearList(list)
    if ui.filesFilter then
        ui.filesFilter.PlaceholderText = "📂 /" .. state.filesPath
    end
    if not FS.canList then
        emptyLabel(list, t("no_fs"))
        return
    end
    local q = (state.filesQuery or ""):lower()
    local folders, files = {}, {}
    for _, p in ipairs(FS.list(state.filesPath)) do
        local b = baseName(p)
        if q == "" or b:lower():find(q, 1, true) then
            if FS.isFolder(p) then
                folders[#folders + 1] = p
            else
                files[#files + 1] = p
            end
        end
    end

    local order, shown = 0, 0
    local function row(p, isFolder)
        if shown >= 250 then return end
        shown = shown + 1
        order = order + 1
        local name = baseName(p)
        local card
        if isFolder then
            card = button(list, {
                Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = P.card, LayoutOrder = order, Text = "",
            }, function()
                state.filesPath = p
                state.filesQuery = ""
                if ui.filesFilter then ui.filesFilter.Text = "" end
                renderFiles()
            end, 12)
        else
            card = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = P.card, BorderSizePixel = 0, LayoutOrder = order,
            }, list)
            corner(card, 12)
        end
        local icon = mk("Frame", {
            Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(8, 7),
            BackgroundColor3 = isFolder and A or P.field, BorderSizePixel = 0, Active = false,
        }, card)
        corner(icon, 8)
        label(icon, {
            Size = UDim2.fromScale(1, 1), Text = isFolder and "📁" or "📄", TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Center,
        })
        local right = isFolder and 30 or (ui.compact and 76 or 124)
        label(card, {
            Position = UDim2.fromOffset(46, 5), Size = UDim2.new(1, -(46 + right), 0, 18),
            Text = name, Font = Enum.Font.GothamBold, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local ext = name:match("%.([%w_]+)$")
        label(card, {
            Position = UDim2.fromOffset(46, 24), Size = UDim2.new(1, -(46 + right), 0, 14),
            Text = isFolder and "—" or (ext and ext:upper() or "FILE"),
            TextColor3 = P.sub, TextSize = 10, Font = Enum.Font.Gotham,
        })
        if isFolder then
            label(card, {
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.fromOffset(16, 20), Text = "›", TextSize = 20, TextColor3 = P.sub,
                TextXAlignment = Enum.TextXAlignment.Center,
            })
        else
            local add = styled(card, "＋", "tint", function()
                addToLibrary("file", p, nameFromRef(p))
            end, { TextSize = 16 })
            add.AnchorPoint = Vector2.new(1, 0.5)
            add.Position = UDim2.new(1, -8, 0.5, 0)
            add.Size = UDim2.fromOffset(30, 30)

            local run = styled(card, ui.compact and "▶" or ("▶ " .. t("run")), "accent", function()
                runFile(p, nameFromRef(p))
            end, { TextSize = 12 })
            run.AnchorPoint = Vector2.new(1, 0.5)
            run.Position = UDim2.new(1, -42, 0.5, 0)
            run.Size = ui.compact and UDim2.fromOffset(30, 30) or UDim2.fromOffset(66, 30)
        end
    end
    for _, p in ipairs(folders) do row(p, true) end
    for _, p in ipairs(files) do row(p, false) end
    if shown == 0 then
        emptyLabel(list, t("empty_folder"))
    end
end

renderLog = function()
    local list = ui.logList
    if not list then return end
    clearList(list)
    if #logs == 0 then
        emptyLabel(list, t("log_empty"))
        return
    end
    for i = #logs, 1, -1 do
        local l = logs[i]
        local col = P.text
        if l.kind == "ok" then col = GREEN elseif l.kind == "err" then col = RED end
        local lbl = label(list, {
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0,
            BackgroundColor3 = P.card, Text = l.time .. "  " .. l.msg, TextColor3 = col,
            Font = Enum.Font.Code, TextSize = 12, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
            LayoutOrder = #logs - i,
        })
        corner(lbl, 8)
        pad(lbl, 8, 6, 8, 6)
    end
end

--==================================================================--
-- Window layout helpers
--==================================================================--
local function viewport()
    local cam = workspace.CurrentCamera
    if cam then return cam.ViewportSize end
    return Vector2.new(800, 400)
end

local function dims()
    local vp = viewport()
    if state.maximized then
        return math.max(300, math.floor(vp.X * 0.98)), math.max(250, math.floor(vp.Y * 0.95))
    end
    local w = math.clamp(math.floor(vp.X * 0.92), 300, 640)
    local h = math.clamp(math.floor(vp.Y * 0.84), 250, 440)
    return w, h
end

local function applyCollapsed()
    if not ui.window then return end
    ui.window.Size = state.collapsed and UDim2.fromOffset(ui.W, TOP) or UDim2.fromOffset(ui.W, ui.H)
    ui.content.Visible = not state.collapsed
    ui.tabbar.Visible = not state.collapsed
end

local function toggleWindow()
    state.visible = not state.visible
    if ui.window then ui.window.Visible = state.visible end
end

--==================================================================--
-- Settings widgets
--==================================================================--
local function switch(parent, value, onChange)
    local sw = mk("TextButton", {
        Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(46, 26),
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
        BackgroundColor3 = value and GREEN or P.field, BorderSizePixel = 0,
    }, parent)
    corner(sw, 13)
    local knob = mk("Frame", {
        Size = UDim2.fromOffset(22, 22), Position = value and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2),
        BackgroundColor3 = WHITE, BorderSizePixel = 0,
    }, sw)
    corner(knob, 11)
    sw.Activated:Connect(function()
        value = not value
        tween(sw, 0.15, { BackgroundColor3 = value and GREEN or P.field })
        tween(knob, 0.15, { Position = value and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2) })
        onChange(value)
    end)
end

local function segmented(parent, options, index, onPick)
    local n = #options
    local seg = mk("Frame", {
        Size = UDim2.fromOffset(72 * n, 28), AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0), BackgroundColor3 = P.field, BorderSizePixel = 0,
    }, parent)
    corner(seg, 8)
    for i, txt in ipairs(options) do
        local on = (i == index)
        local b = mk("TextButton", {
            Text = txt, AutoButtonColor = false, Size = UDim2.new(1 / n, -4, 1, -4),
            Position = UDim2.new((i - 1) / n, 2, 0, 2), BackgroundColor3 = A,
            BackgroundTransparency = on and 0 or 1, TextColor3 = on and WHITE or P.text,
            Font = Enum.Font.GothamMedium, TextSize = 12, BorderSizePixel = 0,
        }, seg)
        corner(b, 6)
        b.Activated:Connect(function() onPick(i) end)
    end
end

local function group(parent, order)
    local g = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = P.card, BorderSizePixel = 0, LayoutOrder = order,
    }, parent)
    corner(g, 12)
    mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, g)
    return g
end

local function sectionTitle(parent, text, order)
    label(parent, {
        Size = UDim2.new(1, 0, 0, 18), Text = text, TextColor3 = P.sub, TextSize = 11, LayoutOrder = order,
    })
end

local function row(grp, order, title, last)
    local r = mk("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = order }, grp)
    if title then
        label(r, {
            Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0.5, -12, 1, 0), Text = title, TextSize = 13,
        })
    end
    if not last then
        mk("Frame", {
            Position = UDim2.new(0, 12, 1, -1), Size = UDim2.new(1, -12, 0, 1),
            BackgroundColor3 = P.line, BackgroundTransparency = 0.4, BorderSizePixel = 0,
        }, r)
    end
    return r
end

local function infoValue(r, text, color)
    label(r, {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.5, -12, 1, 0),
        Text = text, TextColor3 = color or P.sub, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
end

--==================================================================--
-- Build UI
--==================================================================--
local function teardown()
    for _, c in ipairs(ui.conns) do
        pcall(function() c:Disconnect() end)
    end
    if ui.gui then
        pcall(function() ui.gui:Destroy() end)
    end
    ui = { conns = {} }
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

build = function()
    P = palette()
    A = ACCENTS[settings.accent] or ACCENTS[1]
    local W, H = dims()
    ui.W, ui.H = W, H
    ui.compact = W < 430

    local gui = mk("ScreenGui", {
        Name = "AppleScriptLibrary", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, nil)
    mountGui(gui)
    ui.gui = gui

    -- window ------------------------------------------------------
    local pos = state.winPos or UDim2.new(0.5, -math.floor(W / 2), 0.5, -math.floor(H / 2))
    local window = mk("Frame", {
        Name = "Window", Size = UDim2.fromOffset(W, H), Position = pos, BackgroundColor3 = P.bg,
        BackgroundTransparency = settings.glass and 0.06 or 0, BorderSizePixel = 0, Active = true,
        Visible = state.visible,
    }, gui)
    corner(window, 16)
    stroke(window, P.line, 1, 0.2)
    ui.window = window

    -- top bar -----------------------------------------------------
    local top = mk("Frame", {
        Name = "Top", Size = UDim2.new(1, 0, 0, TOP), BackgroundTransparency = 1, Active = true,
    }, window)
    label(top, {
        Position = UDim2.new(0, 92, 0, 0), Size = UDim2.new(1, -184, 1, 0), Text = t("title"),
        Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center,
    })
    mk("Frame", {
        Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = P.line, BackgroundTransparency = 0.4, BorderSizePixel = 0,
    }, top)
    makeDraggable(top, window, nil, function() state.winPos = window.Position end)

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
    light(8, RED, function()
        state.visible = false
        window.Visible = false
    end)
    light(34, YELLOW, function()
        state.collapsed = not state.collapsed
        applyCollapsed()
    end)
    light(60, GREEN, function()
        state.maximized = not state.maximized
        state.winPos = nil
        task.defer(rebuild)
    end)

    -- content / tabs ----------------------------------------------
    local content = mk("Frame", {
        Name = "Content", Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(1, 0, 1, -(TOP + TAB)),
        BackgroundTransparency = 1, ClipsDescendants = true,
    }, window)
    ui.content = content

    local tabbar = mk("Frame", {
        Name = "Tabs", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, TAB), BackgroundTransparency = 1,
    }, window)
    ui.tabbar = tabbar
    mk("Frame", {
        Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = P.line, BackgroundTransparency = 0.4, BorderSizePixel = 0,
    }, tabbar)

    local tabDefs = {
        { key = "lib", icon = "📚", name = t("tab_lib") },
        { key = "files", icon = "📁", name = t("tab_files") },
        { key = "run", icon = "▶️", name = t("tab_run") },
        { key = "log", icon = "🧾", name = t("tab_log") },
        { key = "set", icon = "⚙️", name = t("tab_set") },
    }
    ui.tabs = {}
    ui.pages = {}
    local n = #tabDefs
    for i, d in ipairs(tabDefs) do
        local b = mk("TextButton", {
            Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
            Size = UDim2.new(1 / n, 0, 1, 0), Position = UDim2.new((i - 1) / n, 0, 0, 0),
        }, tabbar)
        local hl = mk("Frame", {
            Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5),
            BackgroundColor3 = A, BackgroundTransparency = 0.82, BorderSizePixel = 0, Visible = false,
        }, b)
        corner(hl, 12)
        label(b, {
            Position = UDim2.fromOffset(0, 7), Size = UDim2.new(1, 0, 0, 22), Text = d.icon, TextSize = 18,
            TextXAlignment = Enum.TextXAlignment.Center,
        })
        local nm = label(b, {
            Position = UDim2.fromOffset(0, 31), Size = UDim2.new(1, 0, 0, 16), Text = d.name, TextSize = 10,
            TextColor3 = P.sub, TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamMedium,
        })
        ui.tabs[d.key] = { hl = hl, name = nm }
        b.Activated:Connect(function() setTab(d.key) end)

        local page = mk("Frame", {
            Name = d.key, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false,
        }, content)
        pad(page, 10, 8, 10, 8)
        ui.pages[d.key] = page
    end
    local pageH = H - TOP - TAB - 16

    -- Library page ------------------------------------------------
    do
        local pg = ui.pages.lib
        local box = mk("Frame", {
            Size = UDim2.new(1, -84, 0, 36), BackgroundColor3 = P.field, BorderSizePixel = 0,
        }, pg)
        corner(box, 10)
        local tb = mk("TextBox", {
            Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
            Text = state.search, PlaceholderText = t("search_ph"), PlaceholderColor3 = P.sub,
            TextColor3 = P.text, Font = Enum.Font.Gotham, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true,
        }, box)
        tb:GetPropertyChangedSignal("Text"):Connect(function()
            state.search = tb.Text
            renderLibrary()
        end)
        local plus = styled(pg, "+", "accent", function() addTyped(tb.Text) end, { TextSize = 22 })
        plus.Position = UDim2.new(1, -78, 0, 0)
        plus.Size = UDim2.fromOffset(36, 36)
        local play = styled(pg, "▶", "green", function() runTyped(tb.Text) end, { TextSize = 16 })
        play.Position = UDim2.new(1, -36, 0, 0)
        play.Size = UDim2.fromOffset(36, 36)
        ui.libList = listFrame(pg, 44)
    end

    -- Files page --------------------------------------------------
    do
        local pg = ui.pages.files
        local back = styled(pg, "‹", "tint", function()
            local parent = state.filesPath:match("^(.*)/[^/]+$") or ""
            state.filesPath = parent
            state.filesQuery = ""
            if ui.filesFilter then ui.filesFilter.Text = "" end
            renderFiles()
        end, { TextSize = 22 })
        back.Size = UDim2.fromOffset(36, 34)
        local box = mk("Frame", {
            Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -84, 0, 34),
            BackgroundColor3 = P.field, BorderSizePixel = 0,
        }, pg)
        corner(box, 10)
        local tb = mk("TextBox", {
            Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
            Text = state.filesQuery, PlaceholderText = "📂 /" .. state.filesPath, PlaceholderColor3 = P.sub,
            TextColor3 = P.text, Font = Enum.Font.Gotham, TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true,
        }, box)
        tb:GetPropertyChangedSignal("Text"):Connect(function()
            state.filesQuery = tb.Text
            renderFiles()
        end)
        ui.filesFilter = tb
        local refresh = styled(pg, "↻", "tint", function() renderFiles() end, { TextSize = 18 })
        refresh.Position = UDim2.new(1, -36, 0, 0)
        refresh.Size = UDim2.fromOffset(36, 34)
        ui.filesList = listFrame(pg, 42)
    end

    -- Editor page -------------------------------------------------
    do
        local pg = ui.pages.run
        local box = mk("Frame", {
            Size = UDim2.new(1, -72, 0, 34), BackgroundColor3 = P.field, BorderSizePixel = 0,
        }, pg)
        corner(box, 10)
        local title = mk("TextBox", {
            Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
            Text = state.editorTitle, PlaceholderText = t("title_ph"), PlaceholderColor3 = P.sub,
            TextColor3 = P.text, Font = Enum.Font.Gotham, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true,
        }, box)
        title:GetPropertyChangedSignal("Text"):Connect(function() state.editorTitle = title.Text end)
        ui.editorTitle = title
        local openBtn = styled(pg, t("open"), "tint", function() openByText(title.Text) end, { TextSize = 12 })
        openBtn.Position = UDim2.new(1, -66, 0, 0)
        openBtn.Size = UDim2.fromOffset(66, 34)

        local scroll = mk("ScrollingFrame", {
            Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, math.max(60, pageH - 80)),
            BackgroundColor3 = P.field, BorderSizePixel = 0, ScrollBarThickness = 3,
            ScrollBarImageColor3 = P.sub, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
        }, pg)
        corner(scroll, 10)
        local code = mk("TextBox", {
            Size = UDim2.new(1, 0, 0, math.max(60, pageH - 80)), AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1, Text = state.editorText, PlaceholderText = t("editor_ph"),
            PlaceholderColor3 = P.sub, TextColor3 = P.text, Font = Enum.Font.Code, TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true, MultiLine = true, ClearTextOnFocus = false,
        }, scroll)
        pad(code, 8, 8, 8, 8)
        code:GetPropertyChangedSignal("Text"):Connect(function() state.editorText = code.Text end)
        ui.editorBox = code

        local bottom = mk("Frame", {
            AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
            Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
        }, pg)
        local specs = {
            { text = "▶ " .. t("run"), style = "green", cb = runEditor },
            { text = "💾 " .. t("save"), style = "accent", cb = saveEditor },
        }
        local clipFn = (type(getclipboard) == "function" and getclipboard) or (type(fromclipboard) == "function" and fromclipboard) or nil
        if clipFn then
            specs[#specs + 1] = {
                text = "📋 " .. t("paste"), style = "tint",
                cb = function()
                    local ok, txt = pcall(clipFn)
                    if ok and type(txt) == "string" and txt ~= "" then
                        setEditor(state.editorTitle, txt, nil)
                        toast(t("pasted"), "ok")
                    else
                        toast(t("clipboard_empty"), "err")
                    end
                end,
            }
        end
        specs[#specs + 1] = {
            text = "🗑 " .. t("clear"), style = "red",
            cb = function() setEditor("", "", nil) end,
        }
        btnRow(bottom, specs)
    end

    -- Log page ----------------------------------------------------
    do
        local pg = ui.pages.log
        label(pg, {
            Size = UDim2.new(1, -90, 0, 30), Text = t("tab_log"), Font = Enum.Font.GothamBold, TextSize = 15,
        })
        local clr = styled(pg, t("clear_log"), "red", function()
            logs = {}
            renderLog()
        end, { TextSize = 12 })
        clr.Position = UDim2.new(1, -84, 0, 0)
        clr.Size = UDim2.fromOffset(84, 28)
        ui.logList = listFrame(pg, 36)
    end

    -- Settings page -----------------------------------------------
    do
        local pg = ui.pages.set
        local sf = mk("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 3, ScrollBarImageColor3 = P.sub, CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
        }, pg)
        mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sf)
        pad(sf, 0, 0, 5, 8)

        -- appearance
        sectionTitle(sf, t("sec_look"), 1)
        local g1 = group(sf, 2)
        local r1 = row(g1, 1, t("set_lang"))
        segmented(r1, { "عربي", "English" }, settings.lang == "ar" and 1 or 2, function(i)
            settings.lang = (i == 1) and "ar" or "en"
            saveSettings()
            task.defer(rebuild)
        end)
        local r2 = row(g1, 2, t("set_theme"))
        segmented(r2, { t("theme_dark"), t("theme_light") }, settings.theme == "dark" and 1 or 2, function(i)
            settings.theme = (i == 1) and "dark" or "light"
            saveSettings()
            task.defer(rebuild)
        end)
        local r3 = row(g1, 3, t("set_accent"))
        local dots = mk("Frame", {
            Size = UDim2.fromOffset(#ACCENTS * 22 + (#ACCENTS - 1) * 8, 22), AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0), BackgroundTransparency = 1,
        }, r3)
        for i, col in ipairs(ACCENTS) do
            local d = mk("TextButton", {
                Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(22, 22),
                Position = UDim2.fromOffset((i - 1) * 30, 0), BackgroundColor3 = col, BorderSizePixel = 0,
            }, dots)
            corner(d, 11)
            if i == settings.accent then
                stroke(d, P.text, 2, 0)
            end
            d.Activated:Connect(function()
                settings.accent = i
                saveSettings()
                task.defer(rebuild)
            end)
        end
        local r4 = row(g1, 4, t("set_glass"), true)
        switch(r4, settings.glass, function(v)
            settings.glass = v
            window.BackgroundTransparency = v and 0.06 or 0
            saveSettings()
        end)

        -- behavior
        sectionTitle(sf, t("sec_behave"), 3)
        local g2 = group(sf, 4)
        local rb = row(g2, 1, t("set_confirm"), true)
        switch(rb, settings.confirmDelete, function(v)
            settings.confirmDelete = v
            saveSettings()
        end)

        -- info
        sectionTitle(sf, t("sec_info"), 5)
        local g3 = group(sf, 6)
        local execName = "Unknown"
        if type(identifyexecutor) == "function" then
            local ok, nm, ver = pcall(identifyexecutor)
            if ok and nm then
                execName = tostring(nm) .. (ver and (" " .. tostring(ver)) or "")
            end
        end
        local function yn(v) return v and ("✔ " .. t("yes_s")) or ("✖ " .. t("no_s")) end
        infoValue(row(g3, 1, t("executor")), execName)
        infoValue(row(g3, 2, t("fs_support")), yn(FS.canRead and FS.canWrite), (FS.canRead and FS.canWrite) and GREEN or RED)
        infoValue(row(g3, 3, t("ls_support")), yn(type(loadstring) == "function" or type(load) == "function"),
            (type(loadstring) == "function" or type(load) == "function") and GREEN or RED)
        infoValue(row(g3, 4, t("req_support")), yn(type(req) == "function"), type(req) == "function" and GREEN or RED)
        infoValue(row(g3, 5, t("lib_count")), tostring(#library))
        infoValue(row(g3, 6, t("folder"), true), ROOT .. "/")

        -- actions
        sectionTitle(sf, t("sec_actions"), 7)
        local g4 = group(sf, 8)
        local function actionRow(order, text, color, cb, last)
            local r = row(g4, order, nil, last)
            local b = mk("TextButton", {
                Text = text, AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
                Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = color,
            }, r)
            b.Activated:Connect(cb)
        end
        actionRow(1, t("clear_lib"), RED, function()
            sheet(t("clear_lib"), t("clear_lib_msg"), {
                {
                    text = t("yes"), style = "red",
                    cb = function()
                        for _, e in ipairs(library) do
                            if e.kind == "code" and e.ref and e.ref:sub(1, 7) ~= "memory:" then FS.del(e.ref) end
                        end
                        library = {}
                        state.editingId = nil
                        saveLibrary()
                        renderLibrary()
                        toast(t("deleted"), "ok")
                    end,
                },
            })
        end)
        actionRow(2, t("reload_ui"), A, function() task.defer(rebuild) end)
        actionRow(3, t("unload"), RED, function()
            if genv.__AppleScriptLibrary then
                genv.__AppleScriptLibrary.Destroy()
            else
                teardown()
            end
        end, true)
    end

    -- toast -------------------------------------------------------
    local toastF = mk("Frame", {
        Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -80),
        Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = P.card,
        BorderSizePixel = 0, Visible = false, ZIndex = 100,
    }, gui)
    corner(toastF, 16)
    stroke(toastF, P.line, 1, 0.2)
    pad(toastF, 14, 9, 14, 9)
    mk("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
        VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
    }, toastF)
    ui.toast = toastF
    ui.toastIcon = label(toastF, {
        Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, TextSize = 15,
        Font = Enum.Font.GothamBold, LayoutOrder = 1,
    })
    ui.toastText = label(toastF, {
        Size = UDim2.fromOffset(0, 0), AutomaticSize = Enum.AutomaticSize.XY, TextSize = 13,
        TextWrapped = true, LayoutOrder = 2,
    })
    mk("UISizeConstraint", { MaxSize = Vector2.new(math.min(300, W - 70), 200) }, ui.toastText)

    -- launcher ----------------------------------------------------
    local launcher = mk("TextButton", {
        Name = "Launcher", Text = "📚", TextSize = 22, AutoButtonColor = false, Size = UDim2.fromOffset(44, 44),
        Position = state.launcherPos or UDim2.new(0, 10, 0.5, -22), BackgroundColor3 = A,
        BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextColor3 = WHITE,
    }, gui)
    corner(launcher, 22)
    stroke(launcher, WHITE, 1, 0.7)
    makeDraggable(launcher, launcher, toggleWindow, function() state.launcherPos = launcher.Position end)

    -- finish ------------------------------------------------------
    applyCollapsed()
    setTab(state.tab)
end

setTab = function(key)
    state.tab = key
    if not ui.pages then return end
    for k, p in pairs(ui.pages) do
        p.Visible = (k == key)
    end
    for k, tb in pairs(ui.tabs) do
        local on = (k == key)
        tb.hl.Visible = on
        tb.name.TextColor3 = on and A or P.sub
    end
    if key == "lib" then
        renderLibrary()
    elseif key == "files" then
        renderFiles()
    elseif key == "log" then
        renderLog()
    end
end

rebuild = function()
    teardown()
    build()
end

--==================================================================--
-- Start
--==================================================================--
genv.__AppleScriptLibrary = {
    Destroy = function()
        teardown()
        genv.__AppleScriptLibrary = nil
    end,
}

build()
