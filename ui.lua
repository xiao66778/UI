--[[
    AURORA UI  v7  ·  PART 1/4  ·  CORE
    spring engine · theme engine · config manager · adaptive geometry
]]

local Players            = game:GetService("Players")
local TweenService       = game:GetService("TweenService")
local RunService         = game:GetService("RunService")
local UserInputService   = game:GetService("UserInputService")
local GuiService         = game:GetService("GuiService")
local CoreGui            = game:GetService("CoreGui")
local HttpService        = game:GetService("HttpService")
local StatsService       = game:GetService("Stats")
local MarketplaceService = game:GetService("MarketplaceService")
local TextService        = game:GetService("TextService")
local LocalPlayer        = Players.LocalPlayer

local ENV = (getgenv and getgenv()) or _G
if ENV.__AuroraUI then pcall(function() ENV.__AuroraUI:Destroy() end) end

local Library = {
    Version = "7.0",
    Flags = {},
    Setters = {},          -- flag -> function(value) used when importing configs
    Windows = {},
    ConfigFolder = "AuroraUI",
    AutoSaveName = nil,
    MetaGet = nil,         -- set by the window: returns table of window state
    MetaSet = nil,         -- set by the window: applies saved window state
    _conns = {},
    _owners = {},
}
ENV.__AuroraUI = Library

-- ====================================================================
-- 1. SMALL MATH / INSTANCE HELPERS
-- ====================================================================
local floor, ceil, abs, sqrt, exp, sin, cos = math.floor, math.ceil, math.abs, math.sqrt, math.exp, math.sin, math.cos

local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function lerp(a, b, t) return a + (b - a) * t end
local function smooth(t) t = clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local function even(n) return floor(n / 2 + 0.5) * 2 end

local function firstChar(value)
    local text = tostring(value or "")
    if text == "" then return "" end
    if utf8 and utf8.offset then
        local ok, second = pcall(utf8.offset, text, 2)
        if ok and second then return text:sub(1, second - 1) end
        if ok then return text end
    end
    -- Keep the logo valid even on executors without a utf8 library.
    local b = text:byte(1)
    local n = (b and b >= 240) and 4 or (b and b >= 224) and 3 or (b and b >= 192) and 2 or 1
    return text:sub(1, math.min(n, #text))
end

function Library:Connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(self._conns, c)
    return c
end

-- compact instance builder: New("Frame", {Size=..., Parent=...}, {children})
local function New(class, props, children)
    local inst = Instance.new(class)
    local destination = props and props.Parent
    if destination and destination:IsA("Folder") and destination:GetAttribute("AuroraColumns") then
        local route = Library._routeColumn
        if route then destination = route(destination, props) end
    end
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" then inst[k] = v end
        end
    end
    if children then
        for _, c in ipairs(children) do c.Parent = inst end
    end
    if destination then inst.Parent = destination end
    return inst
end

local function Corner(r) return New("UICorner", { CornerRadius = typeof(r) == "UDim" and r or UDim.new(0, r) }) end
local function Stroke(th, tr, color)
    return New("UIStroke", {
        Thickness = th or 1, Transparency = tr or 0,
        Color = color or Color3.new(1, 1, 1),
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

Library.New, Library.Corner, Library.Stroke = New, Corner, Stroke
Library.Util = { clamp = clamp, lerp = lerp, smooth = smooth, even = even }

-- ====================================================================
-- 2. THEMES
--    Every theme is derived from (base, accent, accent2) so that all
--    surfaces keep consistent contrast relative to each other.
-- ====================================================================
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local function MakeTheme(base, accent, accent2, textTint)
    local T = {}
    T.Island      = base:Lerp(BLACK, 0.25)
    T.Shell       = base
    T.Panel       = base:Lerp(WHITE, 0.045)
    T.Card        = base:Lerp(WHITE, 0.085)
    T.CardHover   = base:Lerp(WHITE, 0.125)
    T.CardActive  = base:Lerp(accent, 0.20):Lerp(WHITE, 0.04)
    T.Input       = base:Lerp(BLACK, 0.22)
    T.Border      = base:Lerp(WHITE, 0.13)
    T.BorderHi    = base:Lerp(WHITE, 0.26)
    T.Text        = (textTint or Color3.fromRGB(240, 243, 248))
    T.SubText     = base:Lerp(WHITE, 0.62)
    T.Muted       = base:Lerp(WHITE, 0.34)
    T.Off         = base:Lerp(WHITE, 0.22)
    T.Accent      = accent
    T.Accent2     = accent2
    T.AccentGlow  = accent:Lerp(BLACK, 0.35)
    T.OnAccent    = accent:Lerp(BLACK, 0.80)
    T.Good        = Color3.fromRGB(115, 216, 175)
    T.Warn        = Color3.fromRGB(235, 196, 122)
    T.Bad         = Color3.fromRGB(242, 135, 145)
    return T
end

Library.ThemeOrder = { "Graphite", "Obsidian", "Violet", "Frost", "Emerald", "Sakura", "Amber", "Crimson" }
Library.Themes = {
    Graphite = MakeTheme(Color3.fromRGB(7, 9, 18), Color3.fromRGB(118, 140, 255), Color3.fromRGB(176, 106, 255)),
    Obsidian = MakeTheme(Color3.fromRGB(8, 8, 10),    Color3.fromRGB(70, 190, 255),  Color3.fromRGB(150, 222, 255), Color3.fromRGB(250, 250, 252)),
    Violet   = MakeTheme(Color3.fromRGB(24, 19, 36),  Color3.fromRGB(176, 140, 255), Color3.fromRGB(212, 192, 255)),
    Frost    = MakeTheme(Color3.fromRGB(19, 29, 46),  Color3.fromRGB(94, 202, 250),  Color3.fromRGB(165, 224, 252)),
    Emerald  = MakeTheme(Color3.fromRGB(15, 26, 22),  Color3.fromRGB(86, 214, 160),  Color3.fromRGB(150, 232, 196)),
    Sakura   = MakeTheme(Color3.fromRGB(32, 21, 27),  Color3.fromRGB(246, 140, 190), Color3.fromRGB(250, 187, 214)),
    Amber    = MakeTheme(Color3.fromRGB(28, 23, 16),  Color3.fromRGB(246, 187, 92),  Color3.fromRGB(250, 214, 150)),
    Crimson  = MakeTheme(Color3.fromRGB(28, 17, 19),  Color3.fromRGB(244, 108, 120), Color3.fromRGB(250, 160, 168)),
}

-- 让每个主题带上主色调，不再灰蒙蒙
do
    local TINT = {
        Shell = 0.10, Panel = 0.12, Card = 0.16, CardHover = 0.22,
        Input = 0.14, Border = 0.28, BorderHi = 0.45,
        SubText = 0.18, Muted = 0.15,
    }
    for _, th in pairs(Library.Themes) do
        local acc = th.Accent
        if typeof(acc) == "Color3" then
            for token, amt in pairs(TINT) do
                if typeof(th[token]) == "Color3" then
                    th[token] = th[token]:Lerp(acc, amt)
                end
            end
        end
    end
end


Library.ThemeName = "Graphite"
Library.AccentOverride = nil          -- Color3 or nil
Library.Live = {}                     -- currently displayed (blended) tokens
Library._bindings = {}                -- { inst, prop, token }
local blend = { active = false, t = 0, from = {}, to = {}, dur = 0.5, conn = nil }

local function ResolveTheme(name)
    local src = Library.Themes[name] or Library.Themes.Graphite
    local out = {}
    for k, v in pairs(src) do out[k] = v end
    local ov = Library.AccentOverride
    if ov then
        out.Accent     = ov
        out.Accent2    = ov:Lerp(WHITE, 0.35)
        out.AccentGlow = ov:Lerp(BLACK, 0.35)
        out.OnAccent   = ov:Lerp(BLACK, 0.80)
        out.CardActive = src.Shell:Lerp(ov, 0.20):Lerp(WHITE, 0.04)
    end
    return out
end

for k, v in pairs(ResolveTheme("Graphite")) do Library.Live[k] = v end

function Library:Token(token)
    return self.Live[token] or WHITE
end

-- Bind an instance property to a theme token. Returns the binding so a
-- caller can unbind (rarely needed; dead instances are pruned automatically).
function Library:Bind(inst, prop, token)
    inst[prop] = self.Live[token] or WHITE
    local b = { inst = inst, prop = prop, token = token }
    table.insert(self._bindings, b)
    return b
end

local function ApplyLive()
    local list = Library._bindings
    for i = #list, 1, -1 do
        local b = list[i]
        if b.inst.Parent == nil and not b.inst:IsDescendantOf(game) then
            -- parentless AND detached: keep only if it has never been parented yet
            if b.seen then table.remove(list, i) end
        else
            b.seen = true
            b.inst[b.prop] = Library.Live[b.token] or WHITE
        end
    end
end

function Library:_applyTheme(name, instant)
    local to = ResolveTheme(name)
    if instant then
        for k, v in pairs(to) do self.Live[k] = v end
        ApplyLive()
        return
    end
    blend.from = {}
    for k, v in pairs(self.Live) do blend.from[k] = v end
    blend.to, blend.t, blend.active = to, 0, true
    if not blend.conn then
        blend.conn = RunService.RenderStepped:Connect(function(dt)
            if not blend.active then return end
            blend.t = blend.t + dt / blend.dur
            local e = smooth(blend.t)
            for k, v in pairs(blend.to) do
                Library.Live[k] = (blend.from[k] or v):Lerp(v, e)
            end
            ApplyLive()
            if blend.t >= 1 then blend.active = false end
        end)
    end
end

function Library:SetTheme(name, instant)
    if not self.Themes[name] then return false end
    self.ThemeName = name
    self:_applyTheme(name, instant)
    self:_dirty()
    return true
end

function Library:SetAccent(color)          -- pass nil to clear the override
    self.AccentOverride = color
    self:_applyTheme(self.ThemeName)
    self:_dirty()
end

function Library:RegisterTheme(name, base, accent, accent2)
    self.Themes[name] = MakeTheme(base, accent, accent2)
    table.insert(self.ThemeOrder, name)
end

-- ====================================================================
-- 3. SPRING ENGINE (closed-form damped oscillator, frame-rate independent)
-- ====================================================================
local Spring = {}
Spring.__index = Spring
local active = {}
local activeSet = {}
local springConn

local function StepSpring(s, dt)
    local f, d, goal = s.f, s.d, s.goal
    local off, v = s.x - goal, s.v
    if d == 1 then
        local e = exp(-f * dt)
        s.x = goal + (off * (1 + f * dt) + v * dt) * e
        s.v = (v * (1 - f * dt) - off * f * f * dt) * e
    elseif d < 1 then
        local c = sqrt(1 - d * d)
        local i, j = cos(f * c * dt), sin(f * c * dt)
        local e = exp(-d * f * dt)
        s.x = goal + (off * (i + d * j / c) + v * j / (f * c)) * e
        s.v = (v * (i - d * j / c) - off * j * f / c) * e
    else
        local c = sqrt(d * d - 1)
        local r1, r2 = -f * (d + c), -f * (d - c)
        local co2 = (v - off * r1) / (2 * f * c)
        local co1 = off - co2
        local e1, e2 = exp(r1 * dt), exp(r2 * dt)
        s.x = goal + co1 * e1 + co2 * e2
        s.v = co1 * r1 * e1 + co2 * r2 * e2
    end
end

local function EnsureLoop()
    if springConn then return end
    springConn = RunService.RenderStepped:Connect(function(dt)
        dt = math.min(dt, 1 / 20)
        local i = 1
        while i <= #active do
            local s = active[i]
            if s.dead then
                table.remove(active, i); activeSet[s] = nil
            else
                StepSpring(s, dt)
                local rest = abs(s.x - s.goal) < s.eps and abs(s.v) < s.eps * 4
                if rest then s.x, s.v = s.goal, 0 end
                if s.fn then
                    local ok, err = pcall(s.fn, s.x, s.v)
                    if not ok then warn("[Aurora] spring callback: " .. tostring(err)) end
                end
                if rest then
                    table.remove(active, i); activeSet[s] = nil
                    if s.onRest then pcall(s.onRest) end
                else
                    i = i + 1
                end
            end
        end
    end)
end

-- Library.Spring(initial, speed, damping, callback, owner)
--   speed   = natural frequency (higher = faster)
--   damping = 1 critical, <1 bouncy, >1 sluggish
function Library.Spring(initial, speed, damping, fn, owner)
    local s = setmetatable({
        x = initial or 0, v = 0, goal = initial or 0,
        f = speed or 14, d = damping or 1, fn = fn, eps = 0.0008, owner = owner,
    }, Spring)
    if owner then
        Library._owners[owner] = Library._owners[owner] or {}
        table.insert(Library._owners[owner], s)
    end
    return s
end

function Spring:Wake()
    if not activeSet[self] and not self.dead then
        activeSet[self] = true
        table.insert(active, self)
        EnsureLoop()
    end
end

function Spring:To(goal)          self.goal = goal; self:Wake() end
function Spring:Snap(value)       self.x, self.goal, self.v = value, value, 0; if self.fn then self.fn(value, 0) end end
function Spring:Kick(velocity)    self.v = self.v + velocity; self:Wake() end
function Spring:Tune(speed, damp) self.f, self.d = speed or self.f, damp or self.d end
function Spring:Kill()            self.dead = true end

function Library:KillOwner(owner)
    local list = self._owners[owner]
    if list then for _, s in ipairs(list) do s.dead = true end end
    self._owners[owner] = nil
end

-- Global animation-speed knob (settings page can change it live, 0.5 .. 1.6)
Library.AnimSpeed = 1
function Library.SpeedOf(base) return base * Library.AnimSpeed end

-- ====================================================================
-- 4. SAFE MOUNTING
-- ====================================================================
function Library.Mount(gui)
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Name = HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 14)
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
    local parent
    pcall(function() if gethui then parent = gethui() end end)
    if not parent then pcall(function() parent = CoreGui; local _ = CoreGui.Name end) end
    if not parent then parent = LocalPlayer:WaitForChild("PlayerGui") end
    gui.Parent = parent
    return gui
end

-- ====================================================================
-- 5. ADAPTIVE GEOMETRY  (fixes the "long and thin" window)
--    Wide-but-short phone viewports used to produce 2.5:1 ribbons.
--    The window is now height-driven and its width is capped by an
--    aspect ceiling, then centered.
-- ====================================================================
Library.IsTouch = UserInputService.TouchEnabled

function Library.TopSafe()
    local inset = GuiService:GetGuiInset().Y
    -- Delta on a phone can report TouchEnabled together with KeyboardEnabled.
    -- Touch is the reliable signal for the 58px Roblox icon bar.
    return math.max(inset, UserInputService.TouchEnabled and 58 or 40)
end

function Library.Viewport()
    local cam = workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

-- returns W, H, topSafe, viewport
function Library.Solve(reqW, reqH, opts)
    opts = opts or {}
    local vp = Library.Viewport()
    local top = Library.TopSafe()
    local availW = math.max(1, vp.X - 24)
    local availH = math.max(1, vp.Y - top - 14)
    reqW = math.max(1, tonumber(reqW) or 720)
    reqH = math.max(1, tonumber(reqH) or 460)
    -- Preserve the public Solve options while scaling the rectangle as a whole.
    local minAspect = opts.MinAspect or 1.30
    local maxAspect = opts.MaxAspect or 1.85
    local requestedAspect = reqW / reqH
    if requestedAspect > maxAspect then
        reqW = reqH * maxAspect
    elseif requestedAspect < minAspect then
        reqH = reqW / minAspect
    end

    -- Fit the requested rectangle as a whole.  Scaling width and height
    -- independently produced the old wide, short ribbon on 20:9 screens.
    local scale = math.min(1, availW / reqW, availH / reqH)
    local W = math.floor(reqW * scale + 0.5)
    local H = math.floor(reqH * scale + 0.5)
    W = clamp(W, 1, availW)
    H = clamp(H, 1, availH)
    return W, H, top, vp
end

-- sidebar width as a function of the window width
function Library.SideWidth(W)
    if W < 360 then return math.max(56, math.floor(W * 0.30 + 0.5)) end
    if W >= 680 then return 160 end
    if W >= 560 then return 150 end
    return math.max(112, math.min(148, math.floor(W * 0.27 + 0.5)))
end

-- ====================================================================
-- 6. FLAGS + CONFIG MANAGER
-- ====================================================================
local saveToken = 0
function Library:_dirty()
    if not self.AutoSaveName or not writefile then return end
    saveToken = saveToken + 1
    local mine = saveToken
    task.delay(1.2, function()
        if mine == saveToken and self.AutoSaveName then self:SaveConfig(self.AutoSaveName, true) end
    end)
end

-- Components call this instead of writing Flags directly
function Library:SetFlag(flag, value)
    self.Flags[flag] = value
    self:_dirty()
end

local function Encode(v)
    local t = typeof(v)
    if t == "Color3" then
        return { __t = "C3", r = v.R, g = v.G, b = v.B }
    elseif t == "EnumItem" then
        return { __t = "En", e = tostring(v.EnumType), n = v.Name }
    elseif t == "table" then
        local o = {}
        for k, x in pairs(v) do o[k] = Encode(x) end
        return o
    elseif t == "number" or t == "string" or t == "boolean" then
        return v
    end
    return nil
end

local function Decode(v)
    if type(v) ~= "table" then return v end
    if v.__t == "C3" then return Color3.new(v.r, v.g, v.b) end
    if v.__t == "En" then
        local ok, item = pcall(function() return Enum[v.e][v.n] end)
        return ok and item or nil
    end
    local o = {}
    for k, x in pairs(v) do o[k] = Decode(x) end
    return o
end

function Library:Serialize()
    local data = { __v = 7, flags = {}, theme = self.ThemeName }
    for flag, value in pairs(self.Flags) do data.flags[flag] = Encode(value) end
    if self.AccentOverride then data.accent = Encode(self.AccentOverride) end
    data.anim = self.AnimSpeed
    if self.MetaGet then
        local ok, meta = pcall(self.MetaGet)
        if ok then data.window = meta end
    end
    return data
end

function Library:Apply(data)
    if type(data) ~= "table" then return false, "invalid data" end
    if data.accent then self.AccentOverride = Decode(data.accent) else self.AccentOverride = nil end
    if data.theme and self.Themes[data.theme] then self.ThemeName = data.theme end
    self:_applyTheme(self.ThemeName)
    if type(data.anim) == "number" then self.AnimSpeed = clamp(data.anim, 0.4, 2) end
    local applied = 0
    for flag, raw in pairs(data.flags or {}) do
        local value = Decode(raw)
        local setter = self.Setters[flag]
        if setter and value ~= nil then
            local ok = pcall(setter, value)
            if ok then applied = applied + 1 end
        elseif value ~= nil then
            self.Flags[flag] = value
        end
    end
    if data.window and self.MetaSet then pcall(self.MetaSet, data.window) end
    return true, applied
end

function Library:ExportString()
    return HttpService:JSONEncode(self:Serialize())
end

function Library:ImportString(str)
    local ok, parsed = pcall(function() return HttpService:JSONDecode(str) end)
    if not ok then return false, "JSON 解析失败" end
    return self:Apply(parsed)
end

local function EnsureFolders()
    if not (makefolder and isfolder) then return end
    pcall(function()
        if not isfolder(Library.ConfigFolder) then makefolder(Library.ConfigFolder) end
        local sub = Library.ConfigFolder .. "/configs"
        if not isfolder(sub) then makefolder(sub) end
    end)
end

local function CfgPath(name)
    name = tostring(name):gsub("[^%w%-%_%u4e00-%u9fa5 ]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then name = "default" end
    return Library.ConfigFolder .. "/configs/" .. name .. ".json", name
end

function Library:SaveConfig(name, silent)
    if not writefile then return false, "当前执行器不支持 writefile" end
    EnsureFolders()
    local path = CfgPath(name)
    local ok, err = pcall(function() writefile(path, self:ExportString()) end)
    return ok, err
end

function Library:LoadConfig(name)
    if not (readfile and isfile) then return false, "当前执行器不支持 readfile" end
    local path = CfgPath(name)
    local okExists, exists = pcall(isfile, path)
    if not (okExists and exists) then return false, "未找到配置文件" end
    local ok, content = pcall(readfile, path)
    if not ok then return false, "读取失败" end
    return self:ImportString(content)
end

function Library:DeleteConfig(name)
    if not delfile then return false, "当前执行器不支持 delfile" end
    local path = CfgPath(name)
    return pcall(delfile, path)
end

function Library:ListConfigs()
    local out = {}
    if not (listfiles and isfolder) then return out end
    EnsureFolders()
    pcall(function()
        for _, p in ipairs(listfiles(self.ConfigFolder .. "/configs")) do
            local n = tostring(p):match("([^/\\]+)%.json$")
            if n then table.insert(out, n) end
        end
    end)
    table.sort(out)
    return out
end

function Library:SetAutoSave(name)         -- pass nil/false to disable
    self.AutoSaveName = name or nil
    if name then self:SaveConfig(name, true) end
end

-- ====================================================================
-- 7. LIFECYCLE
-- ====================================================================
function Library:Destroy()
    for i = #self.Windows, 1, -1 do
        local w = self.Windows[i]
        if w and w._Dispose then pcall(w._Dispose, w) end
    end
    self.Windows = {}
    for _, c in ipairs(self._conns) do pcall(function() c:Disconnect() end) end
    self._conns = {}
    if blend.conn then blend.conn:Disconnect(); blend.conn = nil end
    for _, list in pairs(self._owners) do for _, s in ipairs(list) do s.dead = true end end
    self._owners = {}
    self._bindings = {}
    if ENV.__AuroraUI == self then ENV.__AuroraUI = nil end
end

-- ===================== END OF PART 1 (continues in Part 2) =====================
--[[
    AURORA UI  v7  ·  PART 2/4  ·  SHELL · ISLAND · LOADER · MOTION
    * One morphing shell drives island <-> window
    * Rounded corners never leak: sidebar is transparent, main panel is inset 8px / radius 16
    * Island and window are both draggable; a tap on the island expands it
    * Viewport changes re-fit the window through Library.Solve
    * Lock with rejection shake, resize grip with aspect limits, 5-stage close
]]

-- ====================================================================
-- 8. SHARED CONSTANTS & POINTER HELPERS
-- ====================================================================
--[[
    AURORA UI  v7  ·  PART 2/4  ·  SHELL · ISLAND · LOADER · MOTION   (v5 look)
    * One morphing shell: island <-> window (spring driven)
    * Content has a fixed size inside the shell and is clipped by rounded Frame hosts,
      so corners always wrap the content while it grows or shrinks
    * v5 look: gradient shell, rim light sweep, inset rounded panel, soft fades at page edges
    * v5 loader (pure frames, no image assets), v5 notification cards, v5 pulse dot
    * Interface is identical to the previous Part 2, so Part 3 / 4 need no change
]]

-- ====================================================================
-- 8. SHARED CONSTANTS & HELPERS
-- ====================================================================
local ISLAND_W, ISLAND_H, ISLAND_R = 224, 42, 21
local WIN_R, PANEL_R, PANEL_INSET  = 24, 16, 8
local ROOT_TOP  = 6
local TAP_SLOP  = 6
local ASPECT    = { MinAspect = 1.1, MaxAspect = 2.0 }
local SHOW_CLOSED_TEXT = true          -- false = no "已关闭" word during close

local function IsPointer(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
end

local function IsMove(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch
end

-- Pointer drag helper.
--   onStart(input) -> return false to refuse the drag
--   onMove(delta, travel) / onEnd(travel)
local function BindDrag(handle, onStart, onMove, onEnd)
    handle.InputBegan:Connect(function(input)
        if not IsPointer(input) then return end
        if onStart and onStart(input) == false then return end
        local origin = Vector2.new(input.Position.X, input.Position.Y)
        local travel, done = 0, false
        local moveConn, endConn, focusConn
        local function finish()
            if done then return end
            done = true
            if moveConn then moveConn:Disconnect() end
            if endConn then endConn:Disconnect() end
            if focusConn then focusConn:Disconnect() end
            if onEnd then onEnd(travel) end
        end
        moveConn = UserInputService.InputChanged:Connect(function(m)
            if not IsMove(m) then return end
            local d = Vector2.new(m.Position.X, m.Position.Y) - origin
            if d.Magnitude > travel then travel = d.Magnitude end
            if onMove then onMove(d, travel) end
        end)
        endConn = UserInputService.InputEnded:Connect(function(e)
            if IsPointer(e) then finish() end
        end)
        focusConn = UserInputService.WindowFocusReleased:Connect(finish)
    end)
end

local function EmitRipple(parent, screenPos, color)
    if not parent or not parent.Parent then return end
    local ap, as = parent.AbsolutePosition, parent.AbsoluteSize
    local rip = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, screenPos.X - ap.X, 0, screenPos.Y - ap.Y),
        Size = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = color or WHITE,
        BackgroundTransparency = 0.8,
        BorderSizePixel = 0,
        ZIndex = parent.ZIndex + 5,
        Parent = parent,
    }, { Corner(999) })
    local d = math.max(as.X, as.Y) * 2.4
    local tw = TweenService:Create(rip, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, d, 0, d),
        BackgroundTransparency = 1,
    })
    tw:Play()
    tw.Completed:Connect(function() rip:Destroy() end)
end

local function Reveal(inst, delay, dur)
    local goal = {}
    if inst:IsA("TextLabel") or inst:IsA("TextButton") then
        goal.TextTransparency = inst.TextTransparency
        inst.TextTransparency = 1
    end
    if inst:IsA("ImageLabel") then
        goal.ImageTransparency = inst.ImageTransparency
        inst.ImageTransparency = 1
    end
    goal.BackgroundTransparency = inst.BackgroundTransparency
    inst.BackgroundTransparency = 1
    task.delay(delay, function()
        if inst.Parent then
            TweenService:Create(inst, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), goal):Play()
        end
    end)
end

-- Short constructors used by this part
local function Frm(props, children)
    props.BorderSizePixel = 0
    return New("Frame", props, children)
end

local function Txt(props, children)
    props.BackgroundTransparency = 1
    props.BorderSizePixel = 0
    props.Font = props.Font or Enum.Font.GothamBold
    return New("TextLabel", props, children)
end

local function TextW(text, size, font)
    return TextService:GetTextSize(text, size, font, Vector2.new(2000, 100)).X
end

local function EaseOut(t) return 1 - (1 - t) ^ 3 end
local function NSK(t, v) return NumberSequenceKeypoint.new(t, v) end

-- ====================================================================
-- 9. FULLSCREEN LOADER  (v5: concentric glow, orbiting arcs, progress meter)
-- ====================================================================
-- alive():    return false to abort (window was destroyed)
-- onReveal(): called when the loader starts to fade; the window unfolds behind it
local function RunLoader(cfg, alive, onReveal)
    local gui = Library.Mount(Instance.new("ScreenGui"))
    gui.Name = "Aurora_Loader"
    gui.DisplayOrder = 9999
    gui.IgnoreGuiInset = true

    local title    = tostring(cfg.Title or "Aurora")
    local subtitle = tostring(cfg.Subtitle or "")
    local vp = Library.Viewport()
    local k = clamp(vp.Y / 560, 0.6, 1)
    local function S(n) return math.max(1, floor(n * k + 0.5)) end

    local accent, accent2 = Library:Token("Accent"), Library:Token("Accent2")
    local textC, subC     = Library:Token("Text"), Library:Token("SubText")
    local good            = Library:Token("Good")

    local screen = Frm({
        Name = "Screen", Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Color3.fromRGB(8, 10, 14), Active = true, Parent = gui,
    })
    New("TextButton", {   -- swallow taps while loading
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "",
        AutoButtonColor = false, BorderSizePixel = 0, Parent = screen,
    })

    local tint = Frm({ BackgroundColor3 = WHITE, Size = UDim2.new(1, 0, 1, 0), Parent = screen }, {
        New("UIGradient", {
            Color = ColorSequence.new(Color3.fromRGB(34, 50, 92), Color3.fromRGB(8, 10, 14)),
            Rotation = 35,
            Transparency = NumberSequence.new({ NSK(0, 0.72), NSK(0.6, 0.95), NSK(1, 1) }),
        }),
    })

    local particles = {}
    for i = 1, 22 do
        local sz = math.random(2, 4)
        local f = Frm({
            BackgroundColor3 = (i % 3 == 0) and accent2 or WHITE, BackgroundTransparency = 1,
            Size = UDim2.new(0, sz, 0, sz), Parent = screen,
        }, { Corner(4) })
        particles[i] = { f = f, x = math.random(), y = math.random(), v = 0.012 + math.random() * 0.03,
            ph = math.random() * 6.28, base = 0.5 + math.random() * 0.35 }
    end

    local function at(y, size, props, children)
        props.AnchorPoint = Vector2.new(0.5, 0.5)
        props.Position = UDim2.new(0.5, 0, 0.5, y)
        props.Size = size
        props.Parent = screen
        return Frm(props, children)
    end

    local OY = -S(62)

    -- soft glow = stacked translucent discs
    local glows = {}
    for _, gs in ipairs({ 520, 440, 360, 290, 220 }) do
        local d = S(gs)
        glows[#glows + 1] = at(OY, UDim2.new(0, d, 0, d),
            { BackgroundColor3 = accent, BackgroundTransparency = 0.978 }, { Corner(d) })
    end

    local orbitSize = S(112)
    local orbit = at(OY, UDim2.new(0, orbitSize, 0, orbitSize), { BackgroundTransparency = 1 })
    local arcSeq = NumberSequence.new({ NSK(0, 1), NSK(0.3, 0.85), NSK(0.64, 0), NSK(1, 1) })
    local function arc(size, thick, color, tr)
        local f = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, size, 0, size), BackgroundTransparency = 1, BorderSizePixel = 0,
            Parent = orbit,
        }, { Corner(size) })
        local base = Stroke(thick, 0.93, WHITE); base.Parent = f
        local line = Stroke(thick, tr, color); line.Parent = f
        local g = New("UIGradient", { Transparency = arcSeq, Parent = line })
        return g, line
    end
    local outerG, outerS = arc(S(108), 2, accent, 0.05)
    local innerG, innerS = arc(S(84), 1.5, accent2, 0.2)

    local coreSize = S(52)
    local core = Frm({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, coreSize, 0, coreSize),
        BackgroundColor3 = Color3.fromRGB(28, 36, 52), Parent = orbit,
    }, { New("UICorner", { CornerRadius = UDim.new(0.32, 0) }), Stroke(1, 0.6, accent) })
    local glyph = Txt({
        Size = UDim2.new(1, 0, 1, 0), Text = string.upper(firstChar(title)),
        Font = Enum.Font.FredokaOne, TextSize = math.max(14, S(25)), TextColor3 = textC, Parent = core,
    })

    local titleLd = Txt({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, S(40)),
        Size = UDim2.new(1, -40, 0, S(44)), Text = title,
        Font = Enum.Font.FredokaOne, TextSize = math.max(18, S(34)), TextColor3 = textC, Parent = screen,
    })
    local subLd = Txt({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, S(82)),
        Size = UDim2.new(1, -40, 0, S(20)), Text = subtitle,
        TextSize = math.max(11, S(13)), TextColor3 = subC, Parent = screen,
    })

    local mw = math.min(360, math.max(120, vp.X - 80))
    local meter = at(S(126), UDim2.new(0, mw, 0, 3),
        { BackgroundColor3 = Color3.fromRGB(42, 48, 62) }, { Corner(2) })
    local fill = Frm({
        BackgroundColor3 = WHITE, Size = UDim2.new(0, 0, 1, 0), Parent = meter,
    }, { Corner(2), New("UIGradient", { Color = ColorSequence.new(accent, accent2) }) })
    local head = Frm({
        BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 8, 0, 8), ZIndex = 2, Visible = false, Parent = meter,
    }, { Corner(4), Stroke(3, 0.55, accent) })

    local statusL = Txt({
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, -mw / 2, 0.5, S(146)),
        Size = UDim2.new(0, mw - 56, 0, 20), Text = "", TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = subC, Parent = screen,
    })
    local pctL = Txt({
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, mw / 2, 0.5, S(146)),
        Size = UDim2.new(0, 52, 0, 20), Text = "0%", TextSize = 12, Font = Enum.Font.FredokaOne,
        TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = textC, Parent = screen,
    })
    local footer = Txt({
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22),
        Size = UDim2.new(1, -40, 0, 16), Text = "A U R O R A   ·   I N T E R F A C E",
        TextSize = 10, TextColor3 = Color3.fromRGB(100, 112, 134), Parent = screen,
    })

    -- fade registry (no fullscreen CanvasGroup: no big offscreen texture, text stays crisp)
    local recs = {}
    local function regOne(o, g)
        local p = {}
        if o:IsA("GuiObject") then p.BackgroundTransparency = o.BackgroundTransparency end
        if o:IsA("TextLabel") then p.TextTransparency = o.TextTransparency end
        if o:IsA("UIStroke") then p.Transparency = o.Transparency end
        if next(p) then recs[#recs + 1] = { o = o, p = p, g = g } end
    end
    local function regTree(o, g)
        regOne(o, g)
        for _, d in ipairs(o:GetDescendants()) do regOne(d, g) end
    end
    regOne(screen, nil); regOne(tint, nil)
    for _, g in ipairs(glows) do regOne(g, 1) end
    regTree(orbit, 1)
    regTree(titleLd, 2)
    regTree(subLd, 3)
    regTree(meter, 4); regTree(statusL, 4); regTree(pctL, 4)
    regTree(footer, 5)

    local DELAY = { 0.1, 0.3, 0.45, 0.6, 0.8 }
    local exitT = nil
    local startT = os.clock()
    local duration = math.max(tonumber(cfg.LoadTime) or 3.4, 1.2)
    local steps = cfg.LoadingSteps
    if type(steps) ~= "table" or #steps == 0 then steps = { "准备界面", "整理组件", "应用布局", "即将进入" } end
    local lastStep, ready, conn = 0, false, nil

    local function exitAmount(now)
        if not exitT then return 0 end
        return EaseOut(clamp((now - exitT) / 0.9, 0, 1))
    end

    local function applyFade(elapsed, now)
        local ex = exitAmount(now)
        for _, r in ipairs(recs) do
            local ap = r.g and EaseOut(clamp((elapsed - DELAY[r.g]) / 0.9, 0, 1)) or 1
            local hidden = 1 - ap * (1 - ex)
            for prop, orig in pairs(r.p) do
                r.o[prop] = orig + (1 - orig) * hidden
            end
        end
    end
    applyFade(0, os.clock())

    local function cleanup()
        if conn then conn:Disconnect(); conn = nil end
        if gui.Parent then gui:Destroy() end
    end

    local function ripple(cx, cy, size, color, dur, startSize)
        local r = Frm({
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, cy), Size = UDim2.new(0, startSize, 0, startSize),
            ZIndex = 3, Parent = screen,
        }, { Corner(400) })
        local st = Stroke(2, 0.15, color); st.Parent = r
        TweenService:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
            { Size = UDim2.new(0, size, 0, size) }):Play()
        TweenService:Create(st, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
            { Transparency = 1 }):Play()
        task.delay(dur + 0.1, function() r:Destroy() end)
    end

    conn = RunService.RenderStepped:Connect(function(dt)
        if not alive() then cleanup(); return end
        local now = os.clock()
        local elapsed = now - startT
        outerG.Rotation = (elapsed * 110) % 360
        innerG.Rotation = (-elapsed * 75 + 110) % 360
        if elapsed < 2.2 or exitT then applyFade(elapsed, now) end

        local ex = exitAmount(now)
        local ap = EaseOut(clamp(elapsed / 1.2, 0, 1))
        for _, p in ipairs(particles) do
            p.y = (p.y - p.v * dt) % 1
            p.f.Position = UDim2.new(p.x + math.sin(now * 0.3 + p.ph) * 0.01, 0, p.y, 0)
            local tw = 0.5 + 0.5 * math.sin(now * 1.3 + p.ph)
            local vis = (0.15 + 0.35 * tw) * p.base * math.sin(math.pi * p.y) * ap * (1 - ex)
            p.f.BackgroundTransparency = 1 - vis
        end

        if ready then return end
        local t = clamp((elapsed - 0.6) / duration, 0, 1)
        local prog = t * t * (3 - 2 * t)
        fill.Size = UDim2.new(prog, 0, 1, 0)
        head.Position = UDim2.new(prog, 0, 0.5, 0)
        head.Visible = prog > 0.02 and prog < 0.999
        pctL.Text = floor(prog * 100 + 0.5) .. "%"
        local idx = clamp(floor(t * #steps) + 1, 1, #steps)
        if idx ~= lastStep then
            lastStep = idx
            statusL.Text = tostring(steps[idx])
            statusL.Position = UDim2.new(0.5, -mw / 2, 0.5, S(146) + 6)
            TweenService:Create(statusL, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                { Position = UDim2.new(0.5, -mw / 2, 0.5, S(146)) }):Play()
        end
        if t >= 1 then
            ready = true
            pctL.Text = "100%"
            statusL.Text = "准备就绪"
            glyph.Text = "✓"
            local ti = TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
            TweenService:Create(core, ti, { BackgroundColor3 = Color3.fromRGB(24, 58, 46) }):Play()
            TweenService:Create(outerS, ti, { Color = good }):Play()
            TweenService:Create(innerS, ti, { Color = good }):Play()
            TweenService:Create(statusL, ti, { TextColor3 = good }):Play()
            TweenService:Create(pctL, ti, { TextColor3 = good }):Play()
            TweenService:Create(core, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                { Size = UDim2.new(0, S(62), 0, S(62)) }):Play()
            task.delay(0.3, function()
                if core.Parent then
                    TweenService:Create(core, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                        { Size = UDim2.new(0, S(54), 0, S(54)) }):Play()
                end
            end)
            ripple(0, OY, S(440), good, 0.95, S(60))
            task.delay(0.6, function()
                if not alive() then cleanup(); return end
                exitT = os.clock()
                if onReveal then onReveal() end
                task.delay(1.1, cleanup)
            end)
        end
    end)
end

-- ====================================================================
-- 10. WINDOW: UNIFIED SUPER SHELL
-- ====================================================================
function Library:CreateWindow(cfg)
    cfg = cfg or {}
    local Title    = tostring(cfg.Title or "xiaokonghub")
    local Subtitle = tostring(cfg.Subtitle or "汉化脚本")
    local safeName = Title:gsub("%W", "")

    local W0, H0 = Library.Solve(cfg.Width or 720, cfg.Height or 460, ASPECT)

    local gui = Library.Mount(Instance.new("ScreenGui"))
    gui.IgnoreGuiInset = true
    gui.Name = "Aurora_" .. safeName

    local Root = New("Frame", {
        Name = "Root",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = gui,
    })

    local MorphSpring, ShakeSpring, ToastSpring, TabIndicatorSpring
    local islandBase = ISLAND_W
    local heartbeat

    local Window = {
        Name = Title,
        ScreenGui = gui,
        Root = Root,
        Width = W0, Height = H0,
        PrefW = W0, PrefH = H0,
        CX = 0, CY = 0,
        IX = 0, IY = 0,
        _shakeX = 0,
        _islandW = ISLAND_W,
        Minimized = false, Locked = false, Closing = false, IsDragging = false, Loading = false,
        Tabs = {}, ActiveTab = nil,
        _notifQueue = {}, _notifBusy = false,
    }
    table.insert(Library.Windows, Window)

    local function RootSize()
        local s = Root.AbsoluteSize
        if s.X < 2 or s.Y < 2 then
            s = Library.Viewport()
        end
        return s
    end

    local function ClampCenter(cx, cy, w, h)
        local rs = RootSize()
        local top = Library.TopSafe()
        local minX, maxX = w * 0.5 + 8, rs.X - w * 0.5 - 8
        local minY, maxY = top + h * 0.5 + 8, rs.Y - h * 0.5 - 8
        if minX > maxX then cx = rs.X * 0.5 else cx = clamp(cx, minX, maxX) end
        if minY > maxY then cy = (top + rs.Y) * 0.5 else cy = clamp(cy, minY, maxY) end
        return cx, cy
    end

    do
        local rs = RootSize()
        local top = Library.TopSafe()
        Window.CX, Window.CY = ClampCenter(rs.X * 0.5, top + (rs.Y - top) * 0.5, W0, H0)
        Window.IX = rs.X * 0.5
        Window.IY = top + ISLAND_H * 0.5 + 4
    end

    -- =================================================================
    -- SHELL  (gradient body + rim light; one object is island AND window)
    -- =================================================================
    local REST_SEQ  = NumberSequence.new(0.3)
    local SHEEN_SEQ = NumberSequence.new({ NSK(0, 0.3), NSK(0.38, 0.3), NSK(0.5, 0), NSK(0.62, 0.3), NSK(1, 0.3) })

    local shellStroke = Stroke(1, 0, WHITE)
    local Shell = New("TextButton", {
        Name = "SuperShell",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, Window.IX, 0, Window.IY),
        Size = UDim2.new(0, ISLAND_W, 0, ISLAND_H),
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ClipsDescendants = true,
        ZIndex = 50,
        Visible = false,
        Parent = Root,
    }, {
        Corner(ISLAND_R),
        shellStroke,
        New("UIGradient", { Color = ColorSequence.new(WHITE, Color3.fromRGB(196, 198, 206)), Rotation = 90 }),
    })
    Library:Bind(Shell, "BackgroundColor3", "Shell")
    Library:Bind(shellStroke, "Color", "Border")
    local ShellCorner = Shell:FindFirstChildOfClass("UICorner")
    local rimGrad = New("UIGradient", { Transparency = REST_SEQ, Rotation = 25, Parent = shellStroke })
    Window.Shell = Shell

    local sheenTok = 0
    local function PlaySheen()
        sheenTok = sheenTok + 1
        local my = sheenTok
        rimGrad.Transparency = SHEEN_SEQ
        rimGrad.Offset = Vector2.new(-1, 0)
        TweenService:Create(rimGrad, TweenInfo.new(1.1, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
            { Offset = Vector2.new(1, 0) }):Play()
        task.delay(1.2, function()
            if sheenTok == my then
                rimGrad.Transparency = REST_SEQ
                rimGrad.Offset = Vector2.new(0, 0)
            end
        end)
    end

    -- =================================================================
    -- ISLAND LAYER
    -- =================================================================
    local IslandLayer = New("Frame", {
        Name = "Island", Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1, ZIndex = 60, Parent = Shell,
    })
    local IslandIdle = New("Frame", {
        Name = "Idle", Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1, Parent = IslandLayer,
    })

    local IslandLogo = Frm({
        Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(30, 30),
        BorderSizePixel = 0, Parent = IslandIdle,
    }, { Corner(15) })
    Library:Bind(IslandLogo, "BackgroundColor3", "Input")
    local IslandLogoText = Txt({
        Size = UDim2.fromScale(1, 1), Font = Enum.Font.FredokaOne,
        Text = string.upper(firstChar(Title)), TextSize = 12, Parent = IslandLogo,
    })
    local IslandRing = Frm({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Parent = IslandLogo,
    }, { Corner(999) })
    local islandStroke = Stroke(3, 0, WHITE)
    islandStroke.Parent = IslandRing
    Library:Bind(islandStroke, "Color", "Accent")
    local islandSpin = New("UIGradient", {
        Transparency = NumberSequence.new(0, 0.9), Parent = islandStroke,
    })
    local IslandDot = Frm({
        Position = UDim2.fromOffset(27, 27), Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = Library:Token("Good"), ZIndex = 3, Parent = IslandIdle,
    }, { Corner(999) })

    local IslandBars = {}
    for i = 1, 4 do
        local bar = Frm({
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(1, -74 + (i - 1) * 7, 0.5, 0),
            Size = UDim2.fromOffset(4, 4), BackgroundColor3 = WHITE, Parent = IslandIdle,
        }, {
            Corner(999),
            New("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new(Color3.fromRGB(140, 190, 255), Color3.fromRGB(176, 106, 255)),
            }),
        })
        IslandBars[i] = bar
    end

    local IslandGame = Txt({
        Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -124, 1, 0),
        Font = Enum.Font.GothamBold, Text = tostring(cfg.GameName or "Roblox"), TextSize = 13,
        TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Parent = IslandIdle,
    })
    Library:Bind(IslandGame, "TextColor3", "Text")

    local IslandStats = Txt({
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -44, 0.5, 0),
        Size = UDim2.fromOffset(32, 18), Text = "--", TextSize = 13, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right, Parent = IslandIdle,
    })
    Library:Bind(IslandStats, "TextColor3", "Text")

    local IslandToast = New("Frame", {
        Name = "Toast", Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1, Visible = false, Parent = IslandLayer,
    })
    local ToastIcon = Txt({
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0),
        Size = UDim2.new(0, 18, 0, 18), Font = Enum.Font.FredokaOne, Text = "✦", TextSize = 14,
        TextColor3 = Library:Token("Accent"), Parent = IslandToast,
    })
    local ToastText = Txt({
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 38, 0.5, 0),
        Size = UDim2.new(1, -50, 0, 20), Text = "", TextSize = 11,
        TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = Library:Token("Text"), Parent = IslandToast,
    })

    local IslandHit = New("TextButton", {
        Name = "IslandHit", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, ZIndex = 90, Visible = false, Parent = Shell,
    })

    local islandTexts = { IslandGame, IslandStats, IslandLogoText, ToastIcon, ToastText }
    local function SetIslandAlpha(a)
        for _, t in ipairs(islandTexts) do t.TextTransparency = 1 - a end
        IslandDot.BackgroundTransparency = 1 - a
        IslandLogo.BackgroundTransparency = 1 - a
        IslandRing.Visible = a > 0.01
        for _, bar in ipairs(IslandBars) do bar.BackgroundTransparency = 1 - a end
    end

    -- =================================================================
    -- BODY: plain Frames with rounded clipping; no nested CanvasGroup or UIScale.
    -- Content keeps a FIXED size and is centred, so nothing re-flows while the shell morphs.
    -- =================================================================
    local AnimHost = New("Frame", {
        Name = "AnimHost", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, ClipsDescendants = true, Visible = false, ZIndex = 55, Parent = Shell,
    }, { Corner(WIN_R) })
    local AnimCorner = AnimHost:FindFirstChildOfClass("UICorner")

    local StaticHost = New("Frame", {
        Name = "StaticHost", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
        BorderSizePixel = 0, ClipsDescendants = true, Visible = false, ZIndex = 55, Parent = Shell,
    }, { Corner(WIN_R) })

    local CENTER = UDim2.new(0.5, 0, 0.5, 0)
    local Content = New("Frame", {
        Name = "Content",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = CENTER,
        Size = UDim2.new(0, W0, 0, H0),
        BackgroundTransparency = 1, BorderSizePixel = 0, Parent = AnimHost,
    })

    local function ToCanvas()
        Content.Parent = AnimHost
        AnimHost.Visible = true
        StaticHost.Visible = false
    end
    local function ToStatic()
        Content.Position = CENTER
        Content.Parent = StaticHost
        StaticHost.Visible = true
        AnimHost.Visible = false
    end
    local function ToHidden()
        Content.Parent = AnimHost
        AnimHost.Visible = false
        StaticHost.Visible = false
    end

    -- =================================================================
    -- SIDEBAR (transparent: sits directly on the shell gradient)
    -- =================================================================
    local Sidebar = New("Frame", {
        Name = "Sidebar", Size = UDim2.new(0, 190, 1, 0), BackgroundTransparency = 1, Parent = Content,
    })

    local badge = Frm({
        Position = UDim2.new(0, 14, 0, 16), Size = UDim2.new(0, 32, 0, 32), Parent = Sidebar,
    }, { Corner(10), New("UIGradient", { Color = ColorSequence.new(WHITE, Color3.fromRGB(200, 205, 228)), Rotation = 45 }) })
    Library:Bind(badge, "BackgroundColor3", "Accent")
    Txt({
        Size = UDim2.new(1, 0, 1, 0), Font = Enum.Font.FredokaOne,
        Text = string.upper(firstChar(Title)), TextColor3 = Color3.fromRGB(18, 22, 32),
        TextSize = 16, Parent = badge,
    })

    local brandTitle = Txt({
        Position = UDim2.new(0, 54, 0, 15), Size = UDim2.new(1, -60, 0, 17), Font = Enum.Font.FredokaOne,
        Text = Title, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = Sidebar,
    })
    Library:Bind(brandTitle, "TextColor3", "Text")
    local brandSub = Txt({
        Position = UDim2.new(0, 54, 0, 33), Size = UDim2.new(1, -58, 0, 14), Font = Enum.Font.GothamBold,
        Text = (Subtitle ~= "" and (Subtitle .. "  ·  ") or "") .. "v" .. tostring(cfg.Version or Library.Version),
        TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = Sidebar,
    })
    Library:Bind(brandSub, "TextColor3", "SubText")

    local TabHost = New("Frame", {
        Name = "TabHost", Position = UDim2.new(0, 8, 0, 66), Size = UDim2.new(1, -16, 1, -170),
        BackgroundTransparency = 1, Parent = Sidebar,
    })
    local TabIndicator = Frm({
        Name = "ActiveIndicator", Size = UDim2.new(1, 0, 0, 34), ZIndex = 1, Visible = false, Parent = TabHost,
    }, { Corner(9) })
    Library:Bind(TabIndicator, "BackgroundColor3", "CardActive")
    local indicatorPip = Frm({
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
        Size = UDim2.new(0, 3, 0, 16), Parent = TabIndicator,
    }, { Corner(999) })
    Library:Bind(indicatorPip, "BackgroundColor3", "Accent")

    local TabList = New("ScrollingFrame", {
        Name = "TabList", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 2, ScrollBarImageTransparency = 0.45, CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 2, Parent = TabHost,
    })
    local TabLayout = New("UIListLayout", {
        Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = TabList,
    })
    Window.TabList = TabList
    Library:Bind(TabList, "ScrollBarImageColor3", "Accent")

    -- Profile card
    local profile = New("Frame", {
        Name = "Profile", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -10),
        Size = UDim2.new(1, -16, 0, 52), BorderSizePixel = 0, Parent = Sidebar,
    }, { Corner(14), Stroke(1, 0.5, WHITE) })
    Library:Bind(profile, "BackgroundColor3", "Card")
    Library:Bind(profile:FindFirstChildOfClass("UIStroke"), "Color", "Border")

    local avatar = New("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
        Size = UDim2.new(0, 36, 0, 36), BorderSizePixel = 0, Parent = profile,
    }, { Corner(999) })
    Library:Bind(avatar, "BackgroundColor3", "Input")
    local avStroke = Stroke(1.5, 0, WHITE); avStroke.Parent = avatar
    Library:Bind(avStroke, "Color", "Accent")

    Frm({
        AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 2, 1, 2), Size = UDim2.new(0, 10, 0, 10),
        BackgroundColor3 = Library:Token("Good"), ZIndex = 3, Parent = avatar,
    }, { Corner(999), Stroke(2, 0, Library:Token("Card")) })
    avatar.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", LocalPlayer.UserId)
    local dName = Txt({
        Position = UDim2.new(0, 52, 0, 9), Size = UDim2.new(1, -58, 0, 17), Font = Enum.Font.FredokaOne,
        Text = LocalPlayer.DisplayName, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = profile,
    })
    Library:Bind(dName, "TextColor3", "Text")
    local uName = Txt({
        Position = UDim2.new(0, 52, 0, 26), Size = UDim2.new(1, -58, 0, 14), Font = Enum.Font.GothamBold,
        Text = "@" .. LocalPlayer.Name, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = profile,
    })
    Library:Bind(uName, "TextColor3", "SubText")

    -- =================================================================
    -- MAIN PANEL (inset, rounded; never touches the shell corners)
    -- =================================================================
    local Panel = New("Frame", {
        Name = "MainPanel", Position = UDim2.new(0, 190, 0, PANEL_INSET),
        Size = UDim2.new(1, -(190 + PANEL_INSET), 1, -PANEL_INSET * 2),
        BorderSizePixel = 0, Parent = Content,
    }, {
        Corner(PANEL_R), Stroke(1, 0.5, WHITE),
        New("UIGradient", { Color = ColorSequence.new(WHITE, Color3.fromRGB(216, 218, 224)), Rotation = 90 }),
    })
    Library:Bind(Panel, "BackgroundColor3", "Panel")
    Library:Bind(Panel:FindFirstChildOfClass("UIStroke"), "Color", "Border")

    local DragBar = New("TextButton", {
        Name = "DragBar", Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, Parent = Panel,
    })

    local HeaderIcon = Frm({
        Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(28, 28),
        BorderSizePixel = 0, ZIndex = 10, Parent = Panel,
    }, { Corner(9) })
    Library:Bind(HeaderIcon, "BackgroundColor3", "Accent")
    local HeaderIconText = Txt({
        Size = UDim2.fromScale(1, 1), Font = Enum.Font.FredokaOne,
        Text = string.upper(firstChar(Title)), TextSize = 14,
        TextColor3 = Library:Token("OnAccent"), Parent = HeaderIcon,
    })
    local Header = Txt({
        Name = "Header", Position = UDim2.new(0, 50, 0, 8), Size = UDim2.new(0, 200, 0, 22),
        Font = Enum.Font.FredokaOne, Text = "", TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10, Parent = Panel,
    })
    Library:Bind(Header, "TextColor3", "Text")
    local SubHeader = Txt({
        Name = "SubHeader", Position = UDim2.new(0, 50, 0, 32), Size = UDim2.new(0, 200, 0, 14),
        Font = Enum.Font.GothamBold, Text = "", TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10, Parent = Panel,
    })
    Library:Bind(SubHeader, "TextColor3", "SubText")

    local HeaderSearch = New("TextBox", {
        Name = "HeaderSearch", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -260, 0, 12),
        Size = UDim2.fromOffset(116, 28), BorderSizePixel = 0, Text = "", PlaceholderText = "搜索本页",
        TextSize = 12, Font = Enum.Font.GothamBold, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10, Parent = Panel,
    }, { Corner(9), Stroke(1, 0.35, WHITE) })
    Library:Bind(HeaderSearch, "BackgroundColor3", "Input")
    Library:Bind(HeaderSearch, "TextColor3", "Text")
    Library:Bind(HeaderSearch, "PlaceholderColor3", "Muted")
    Library:Bind(HeaderSearch:FindFirstChildOfClass("UIStroke"), "Color", "Border")
    New("UIPadding", {
        PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = HeaderSearch,
    })
    Library:Connect(HeaderSearch:GetPropertyChangedSignal("Text"), function()
        local tab = Window.ActiveTab
        if tab and Library._SearchPage then Library._SearchPage(tab, HeaderSearch.Text) end
    end)
    Window.HeaderSearch = HeaderSearch
    Window.HeaderIcon = HeaderIcon

    local Divider = Frm({
        Position = UDim2.new(0, 14, 0, 56), Size = UDim2.new(1, -28, 0, 1),
        BackgroundTransparency = 0.55, Parent = Panel,
    })
    Library:Bind(Divider, "BackgroundColor3", "Border")

    local PillFrame = Frm({
        Name = "StatPill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -72),
        Size = UDim2.new(1, -24, 0, 24), ZIndex = 3, Parent = Sidebar,
    }, { Corner(999) })
    Library:Bind(PillFrame, "BackgroundColor3", "Input")
    local PillStats = Txt({
        Size = UDim2.new(1, 0, 1, 0), Font = Enum.Font.FredokaOne, Text = "-- FPS · -- ms",
        TextSize = 10, Parent = PillFrame,
    })
    Library:Bind(PillStats, "TextColor3", "Accent2")

    local ActionGroup = New("Frame", {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 13),
        Size = UDim2.new(0, 92, 0, 30), BackgroundTransparency = 1, ZIndex = 10, Parent = Panel,
    }, {
        New("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local function ActionButton(name, order)
        local btn = New("TextButton", {
            Name = name, Size = UDim2.new(0, 28, 0, 28), BorderSizePixel = 0, Text = "", ZIndex = 10,
            AutoButtonColor = false, LayoutOrder = order, Parent = ActionGroup,
        }, { Corner(9), Stroke(1, 0.5, WHITE) })
        Library:Bind(btn, "BackgroundColor3", "Card")
        Library:Bind(btn:FindFirstChildOfClass("UIStroke"), "Color", "Border")
        return btn
    end

    -- Hover/press feedback without UIScale, so text never gets resampled.
    local function WireButton(btn, parts, hoverBg, hoverFg)
        local ti = TweenInfo.new(0.16, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
        btn.MouseEnter:Connect(function()
            TweenService:Create(btn, ti, { BackgroundColor3 = hoverBg() }):Play()
            for _, p in ipairs(parts or {}) do
                if hoverFg then TweenService:Create(p, ti, { BackgroundColor3 = hoverFg() }):Play() end
            end
        end)
        btn.MouseLeave:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.24), { BackgroundColor3 = Library:Token("Card") }):Play()
            for _, p in ipairs(parts or {}) do
                TweenService:Create(p, TweenInfo.new(0.24), { BackgroundColor3 = Library:Token("SubText") }):Play()
            end
        end)
        btn.MouseButton1Down:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.1), { BackgroundColor3 = Library:Token("CardActive") }):Play()
        end)
        local function up()
            TweenService:Create(btn, TweenInfo.new(0.24), { BackgroundColor3 = Library:Token("Card") }):Play()
            for _, p in ipairs(parts or {}) do
                TweenService:Create(p, TweenInfo.new(0.24), { BackgroundColor3 = Library:Token("SubText") }):Play()
            end
        end
        btn.MouseButton1Up:Connect(up)
        btn.MouseLeave:Connect(up)
    end

    local LockBtn  = ActionButton("LockBtn", 1)
    local MinBtn   = ActionButton("MinBtn", 2)
    local CloseBtn = ActionButton("CloseBtn", 3)

    -- Lock icon drawn from frames (no image asset needed)
    -- Lock icon drawn from frames (no image asset needed)
    -- 锁梁底边藏在锁身后面，只露出 U 形
    local lockStroke = Stroke(2, 0, Library:Token("SubText"))
    local lockShackle = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, 4),
        Size = UDim2.new(0, 6, 0, 12), BackgroundTransparency = 1, BorderSizePixel = 0,
        ZIndex = 1, Parent = LockBtn,
    }, { Corner(3), lockStroke })
    local lockBody = Frm({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 4),
        Size = UDim2.new(0, 14, 0, 10), BackgroundColor3 = Library:Token("SubText"),
        ZIndex = 2, Parent = LockBtn,
    }, { Corner(3) })
    local keyhole = Frm({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 2, 0, 4), ZIndex = 3, Parent = lockBody,
    }, { Corner(1) })
    Library:Bind(keyhole, "BackgroundColor3", "Shell")
    local function PaintLock(animate)
        local locked = Window.Locked
        local col = Library:Token(locked and "Accent" or "SubText")
        lockBody.BackgroundColor3 = col
        lockStroke.Color = col
        -- 上锁：锁梁落下扣住；开锁：锁梁抬高 3px
        local pos = UDim2.new(0.5, 0, 0.5, locked and 4 or 1)
        if animate then
            TweenService:Create(lockShackle, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
                { Position = pos }):Play()
        else
            lockShackle.Position = pos
        end
    end
    
    -- Minimise icon: a pill; Close icon: two bars
    local minBar = Frm({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.new(0, 12, 0, 3), BackgroundColor3 = Library:Token("SubText"), Parent = MinBtn,
    }, { Corner(2) })
    local closeBars = {}
    for _, rot in ipairs({ 45, -45 }) do
        closeBars[#closeBars + 1] = Frm({
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 13, 0, 2), Rotation = rot,
            BackgroundColor3 = Library:Token("SubText"), Parent = CloseBtn,
        }, { Corner(1) })
    end

    WireButton(LockBtn, nil, function() return Library:Token("CardHover") end)
    WireButton(MinBtn, { minBar }, function() return Library:Token("CardHover") end, function() return Library:Token("Text") end)
    WireButton(CloseBtn, closeBars,
        function() return Library:Token("Card"):Lerp(Library:Token("Bad"), 0.35) end,
        function() return Library:Token("Bad") end)

    local CollapseBtn = New("TextButton", {
        Name = "CollapseBtn", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -110, 0, 12),
        Size = UDim2.fromOffset(28, 28), BorderSizePixel = 0, Text = "⌄",
        Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Library:Token("SubText"),
        AutoButtonColor = false, ZIndex = 10, Parent = Panel,
    }, { Corner(8), Stroke(1, 0.5, WHITE) })
    Library:Bind(CollapseBtn, "BackgroundColor3", "Card")
    Library:Bind(CollapseBtn, "TextColor3", "SubText")
    Library:Bind(CollapseBtn:FindFirstChildOfClass("UIStroke"), "Color", "Border")
    WireButton(CollapseBtn, nil, function() return Library:Token("CardHover") end)
    Library:Connect(CollapseBtn.Activated, function() Window:Minimize() end)
    Window.CollapseBtn = CollapseBtn

    -- Page area: clipped, soft fades top/bottom (no hard rectangular edge), page-switch veil
    local PageHost = New("Frame", {
        Name = "PageHost", Position = UDim2.new(0, 12, 0, 60), Size = UDim2.new(1, -24, 1, -72),
        BackgroundTransparency = 1, ClipsDescendants = false, Parent = Panel,
    })
    Window.PageHost = PageHost
    Window.HeaderLbl = Header
    Window.SubLbl = SubHeader

    local topMask = Frm({ Size = UDim2.new(1, 0, 0, 12), ZIndex = 5, Parent = PageHost }, {
        New("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1) }),
    })
    Library:Bind(topMask, "BackgroundColor3", "Panel")
    topMask.Visible = false
    local botMask = Frm({
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 0, 18), ZIndex = 5, Parent = PageHost,
    }, { New("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }) })
    Library:Bind(botMask, "BackgroundColor3", "Panel")
    botMask.Visible = false
    local pageVeil = Frm({
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 8, Parent = PageHost,
    })
    Library:Bind(pageVeil, "BackgroundColor3", "Panel")

    -- Resize grip
    local Grip = New("TextButton", {
        Name = "ResizeGrip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -4),
        Size = UDim2.new(0, 22, 0, 22), BackgroundTransparency = 1, Text = "",
        AutoButtonColor = false, ZIndex = 70, Parent = Shell,
    })
    for _, g in ipairs({ { 14, 4 }, { 8, 7 } }) do
        Frm({
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, g[2], 0.5, g[2]),
            Size = UDim2.new(0, g[1], 0, 2), Rotation = -45,
            BackgroundColor3 = Library:Token("Muted"), BackgroundTransparency = 0.3, Parent = Grip,
        }, { Corner(999) })
    end

    -- =================================================================
    -- LAYOUT
    -- =================================================================
    local function LayoutInner()
        local SW = Library.SideWidth(Window.Width)
        Sidebar.Size = UDim2.new(0, SW, 1, 0)
        Panel.Position = UDim2.new(0, SW, 0, PANEL_INSET)
        Panel.Size = UDim2.new(1, -(SW + PANEL_INSET), 1, -PANEL_INSET * 2)
        local PW = Window.Width - SW - PANEL_INSET
        local showActions = PW >= 330
        local showSearch = PW >= 280
        local actionW = showActions and 92 or 0
        local actionGap = showActions and 6 or 0
        local collapseOffset = 12 + actionW + actionGap
        local searchW = showSearch and clamp(floor(PW * 0.22 + 0.5), 76, 116) or 0
        local searchOffset = collapseOffset + 28 + (showSearch and 6 or 0)
        ActionGroup.Visible = showActions
        ActionGroup.Position = UDim2.new(1, -12, 0, 13)
        CollapseBtn.Position = UDim2.new(1, -collapseOffset, 0, 12)
        HeaderSearch.Visible = showSearch
        HeaderSearch.Size = UDim2.fromOffset(searchW, 28)
        HeaderSearch.Position = UDim2.new(1, -searchOffset, 0, 12)
        local titleW = math.max(40, PW - 60 - searchOffset - searchW)
        Header.Size = UDim2.new(0, titleW, 0, 22)
        SubHeader.Size = UDim2.new(0, titleW, 0, 14)
        PillFrame.Size = UDim2.new(1, -24, 0, 24)
        PillFrame.Visible = Window.Height >= 280
    end

    -- p in [0, 1]: 0 = island, 1 = window
    local function ApplyGeometry(p)
        p = clamp(p, 0, 1)
        local islandW = Window._islandW or ISLAND_W
        local cx = lerp(Window.IX, Window.CX, p) + (Window._shakeX or 0) * p
        local cy = lerp(Window.IY, Window.CY, p)
        local w  = lerp(islandW, Window.Width, p)
        local h  = lerp(ISLAND_H, Window.Height, p)
        local r  = floor(lerp(ISLAND_R, WIN_R, p) + 0.5)

        local iw, ih = floor(w + 0.5), floor(h + 0.5)
        Shell.Position = UDim2.new(0, floor(cx + 0.5), 0, floor(cy + 0.5))
        Shell.Size = UDim2.new(0, iw, 0, ih)
        ShellCorner.CornerRadius = UDim.new(0, r)
        AnimCorner.CornerRadius = UDim.new(0, r)
        Content.Size = UDim2.new(0, Window.Width, 0, Window.Height)

        local islandA = 1 - smooth(clamp((p - 0.10) / 0.30, 0, 1))
        IslandLayer.Visible = islandA > 0.01
        SetIslandAlpha(islandA)

        local bodyA = smooth(clamp((p - 0.50) / 0.50, 0, 1))
        AnimHost.Visible = bodyA > 0.01 and Content.Parent == AnimHost

        LayoutInner()
    end

    -- =================================================================
    -- SPRINGS
    -- =================================================================
    MorphSpring = Library.Spring(0, 12, 1, function(x) ApplyGeometry(x) end, Window)
    MorphSpring.onRest = function()
        if MorphSpring.goal >= 1 then
            ToStatic()
            ApplyGeometry(1)
            PlaySheen()
            Window:_PlaceIndicator(Window.ActiveTab, false)
        else
            ToHidden()
            IslandHit.Visible = true
            ApplyGeometry(0)
        end
    end

    ShakeSpring = Library.Spring(0, 34, 0.5, function(v)
        Window._shakeX = v
        ApplyGeometry(MorphSpring.x)
    end, Window)
    ShakeSpring.onRest = function()
        Window._shakeX = 0
        ApplyGeometry(MorphSpring.x)
    end

    ToastSpring = Library.Spring(ISLAND_W, 15, 0.9, function(v)
        Window._islandW = v
        ApplyGeometry(MorphSpring.x)
    end, Window)

    TabIndicatorSpring = Library.Spring(0, 24, 1, function(v)
        TabIndicator.Position = UDim2.new(0, 0, 0, v)
    end, Window)

    -- Island width follows the game name only while a toast is visible.
    local function RecalcIsland()
        islandBase = ISLAND_W
        IslandGame.Size = UDim2.new(1, -124, 1, 0)
        IslandStats.Size = UDim2.fromOffset(32, 18)
        if not IslandToast.Visible then ToastSpring:To(islandBase) end
    end
    RecalcIsland()
    ToastSpring:Snap(islandBase)

    -- =================================================================
    -- WINDOW STATE METHODS
    -- =================================================================
    function Window:Minimize()
        if self.Minimized or self.Closing or self.Loading then return end
        self.Minimized = true
        self.IsDragging = false
        Grip.Visible = false
        ToCanvas()
        TweenService:Create(Content, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
            { Position = UDim2.new(0.5, 0, 0.5, 6) }):Play()
        MorphSpring:Tune(15, 1)
        MorphSpring:To(0)
    end

    function Window:Expand()
        if not self.Minimized or self.Closing then return end
        self.Minimized = false
        IslandHit.Visible = false
        IslandToast.Visible = false
        IslandIdle.Visible = true
        ToastSpring:Snap(islandBase)
        Shell.Visible = true
        Grip.Visible = not self.Locked
        ToCanvas()
        Content.Position = UDim2.new(0.5, 0, 0.5, 12)
        MorphSpring:Tune(12, 1)
        MorphSpring:To(1)
        task.delay(0.16, function()
            if self.Minimized or self.Closing then return end
            TweenService:Create(Content, TweenInfo.new(0.65, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                { Position = CENTER }):Play()
        end)
        self:_PumpNotify()   -- queued island notices become cards
    end

    function Window:Toggle()
        if self.Loading or self.Closing then return end
        if self.Minimized then self:Expand() else self:Minimize() end
    end

    function Window:SetLocked(v, silent)
        self.Locked = v and true or false
        PaintLock(not silent)
        Grip.Visible = (not self.Locked) and (not self.Minimized)
        if not silent then
            Library:Notify({
                Title = self.Locked and "窗口已锁定" or "锁定已解除",
                Content = self.Locked and "拖动与拉伸已禁用，防止误触" or "现在可以自由拖动和调整窗口",
                Type = self.Locked and "Warning" or "Success",
                Duration = 2,
            })
        end
    end

    function Window:_Reject()
        ShakeSpring:Kick(20)
        TweenService:Create(LockBtn, TweenInfo.new(0.12), { BackgroundColor3 = Library:Token("Bad") }):Play()
        task.delay(0.32, function()
            if LockBtn.Parent then
                TweenService:Create(LockBtn, TweenInfo.new(0.3), { BackgroundColor3 = Library:Token("Card") }):Play()
            end
        end)
    end

    function Window:Refit()
        if self.Closing or not MorphSpring then return end
        local w, h = Library.Solve(self.PrefW, self.PrefH, ASPECT)
        self.Width, self.Height = w, h
        local rs = RootSize()
        self.CX, self.CY = ClampCenter(self.CX, self.CY, w, h)
        local hw = self._islandW * 0.5
        self.IX = clamp(self.IX, hw + 8, rs.X - hw - 8)
        local minIY = Library.TopSafe() + ISLAND_H * 0.5 + 4
        self.IY = clamp(self.IY, minIY, math.max(minIY, rs.Y * 0.5))
        ApplyGeometry(MorphSpring.x)
    end

    function Window:_PlaceIndicator(tab, animate)
        if not tab or not tab.Button then
            TabIndicator.Visible = false
            return
        end
        TabIndicator.Visible = true
        local y = tab.Button.AbsolutePosition.Y - TabList.AbsolutePosition.Y
        if animate then TabIndicatorSpring:To(y) else TabIndicatorSpring:Snap(y) end
    end

    -- Tab contract (Part 3's AddTab):
    --   tab = { Name, Description, Button (TextButton, 34px tall, in TabList),
    --           Page (frame in PageHost), BtnText, BtnDot }
    local pageTok = 0
    function Window:_SelectTab(tab)
        if not tab then return end
        local prev = self.ActiveTab
        for _, t in ipairs(self.Tabs) do
            local on = (t == tab)
            if t.BtnText then
                t.BtnText.Font = on and Enum.Font.FredokaOne or Enum.Font.GothamBold
                t.BtnText.TextColor3 = Library:Token(on and "Text" or "SubText")
            end
            if t.BtnDot then
                t.BtnDot.BackgroundColor3 = Library:Token(on and "Accent" or "Muted")
            end
        end
        self.ActiveTab = tab
        self:_PlaceIndicator(tab, true)

        pageTok = pageTok + 1
        local my = pageTok
        local function swap()
            for _, t in ipairs(self.Tabs) do
                if t.Page then t.Page.Visible = (t == tab) end
            end
            Header.Text = tab.Name or ""
            SubHeader.Text = tab.Description or ""
            HeaderIconText.Text = string.upper(firstChar(tab.Icon or tab.Name or "A"))
            if HeaderSearch.Text ~= "" then HeaderSearch.Text = "" end
        end

        local instant = (prev == nil) or prev == tab or self.Minimized or self.Loading or MorphSpring.x < 0.99
        if instant then
            swap()
            pageVeil.BackgroundTransparency = 1
            return
        end
        TweenService:Create(pageVeil, TweenInfo.new(0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
            { BackgroundTransparency = 0 }):Play()
        task.delay(0.13, function()
            if pageTok ~= my or self.Closing then return end
            swap()
            Header.TextTransparency = 1
            Header.Position = UDim2.new(0, 50, 0, 14)
            TweenService:Create(Header, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                { TextTransparency = 0, Position = UDim2.new(0, 50, 0, 8) }):Play()
            TweenService:Create(pageVeil, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
                { BackgroundTransparency = 1 }):Play()
        end)
    end

    -- =================================================================
    -- NOTIFICATIONS: island pill when minimised, v5 cards when open
    -- =================================================================
    local toasts = {}
    local function RelayoutToasts()
        local y = Library.TopSafe() + 10
        for _, t in ipairs(toasts) do
            TweenService:Create(t.frame, TweenInfo.new(0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                { Position = UDim2.new(1, -12, 0, y) }):Play()
            y = y + t.h + 8
        end
    end

    local GLYPH = { Info = "i", Success = "✓", Warning = "!", Danger = "!" }

    function Window:_Toast(item)
        if self.Closing then return end
        local title = tostring(item.Title or "通知")
        local body = tostring(item.Content or item.Text or "")
        local kind = item.Type or "Info"
        local dur = tonumber(item.Duration) or 3
        local tok = (kind == "Success" and "Good") or (kind == "Warning" and "Warn")
            or (kind == "Danger" and "Bad") or "Accent"
        local col = Library:Token(tok)

        local TW = math.min(290, RootSize().X - 24)
        local bh = body ~= "" and TextService:GetTextSize(body, 11, Enum.Font.GothamBold, Vector2.new(TW - 72, 1000)).Y or 0
        local th = math.max(14 + 16 + (bh > 0 and (3 + bh) or 0) + 22, 60)

        local y = Library.TopSafe() + 10
        for _, t in ipairs(toasts) do y = y + t.h + 8 end

        local card = New("Frame", {
            Name = "Toast", AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, TW + 40, 0, y), Size = UDim2.new(0, TW, 0, th),
            BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 120, Parent = Root,
        }, { Corner(16), Stroke(1, 0.5, WHITE) })
        Library:Bind(card, "BackgroundColor3", "Panel")
        Library:Bind(card:FindFirstChildOfClass("UIStroke"), "Color", "Border")

        local ic = Frm({
            Position = UDim2.new(0, 14, 0, 14), Size = UDim2.new(0, 30, 0, 30),
            BackgroundColor3 = col, Parent = card,
        }, { Corner(10) })
        Txt({
            Size = UDim2.new(1, 0, 1, 0), Font = Enum.Font.FredokaOne, Text = GLYPH[kind] or "i",
            TextSize = 15, TextColor3 = Color3.fromRGB(16, 20, 28), Parent = ic,
        })
        local tt = Txt({
            Position = UDim2.new(0, 56, 0, 13), Size = UDim2.new(1, -70, 0, 16), Font = Enum.Font.FredokaOne,
            Text = title, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left, Parent = card,
        })
        Library:Bind(tt, "TextColor3", "Text")
        if bh > 0 then
            local tc = Txt({
                Position = UDim2.new(0, 56, 0, 32), Size = UDim2.new(1, -70, 0, bh), Font = Enum.Font.GothamBold,
                Text = body, TextSize = 11, TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = card,
            })
            Library:Bind(tc, "TextColor3", "SubText")
        end
        local bar = Frm({
            Position = UDim2.new(0, 16, 1, -9), Size = UDim2.new(1, -32, 0, 3),
            BackgroundColor3 = col, BackgroundTransparency = 0.25, Parent = card,
        }, { Corner(2) })
        TweenService:Create(bar, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 3) }):Play()

        local rec = { frame = card, h = th }
        toasts[#toasts + 1] = rec
        TweenService:Create(card, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            { Position = UDim2.new(1, -12, 0, y) }):Play()

        local gone = false
        local function dismiss()
            if gone then return end
            gone = true
            local i = table.find(toasts, rec)
            if i then table.remove(toasts, i) end
            RelayoutToasts()
            local out = TweenService:Create(card, TweenInfo.new(0.36, Enum.EasingStyle.Quart, Enum.EasingDirection.In),
                { Position = UDim2.new(1, TW + 40, 0, card.Position.Y.Offset) })
            out:Play()
            out.Completed:Connect(function() card:Destroy() end)
        end
        local click = New("TextButton", {
            Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "",
            AutoButtonColor = false, ZIndex = 130, Parent = card,
        })
        click.Activated:Connect(dismiss)
        task.delay(dur, dismiss)
    end

    function Window:_PumpNotify()
        if self.Closing then return end
        if not self.Minimized then
            while #self._notifQueue > 0 do
                self:_Toast(table.remove(self._notifQueue, 1))
            end
            return
        end
        if self._notifBusy or #self._notifQueue == 0 then return end
        self._notifBusy = true
        local item = table.remove(self._notifQueue, 1)
        local title = tostring(item.Title or "通知")
        local body = tostring(item.Content or item.Text or "")
        local kind = item.Type or "Info"
        local dur = tonumber(item.Duration) or 3
        local tok = (kind == "Success" and "Good") or (kind == "Warning" and "Warn")
            or (kind == "Danger" and "Bad") or "Accent"

        IslandIdle.Visible = false
        IslandToast.Visible = true
        ToastIcon.TextColor3 = Library:Token(tok)
        ToastText.Text = title .. "  " .. body
        local tw = TextW(ToastText.Text, 11, Enum.Font.GothamBold)
        ToastSpring:To(clamp(tw + 64, islandBase, 400))
        task.delay(dur, function()
            if self.Closing then return end
            ToastSpring:To(islandBase)
            task.wait(0.35)
            if self.Closing then return end
            IslandToast.Visible = false
            IslandIdle.Visible = self.Minimized
            self._notifBusy = false
            self:_PumpNotify()
        end)
    end

    -- =================================================================
    -- CLOSE: content sinks -> capsule -> (word) -> point + shockwave -> gone
    -- =================================================================
    function Window:_Dispose()
        if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
        Library:KillOwner(self)
        if gui.Parent then gui:Destroy() end
        local i = table.find(Library.Windows, self)
        if i then table.remove(Library.Windows, i) end
    end

    function Window:Destroy()
        if self.Closing then return end
        self.Closing = true
        self.Locked = true
        MorphSpring:Kill()
        ShakeSpring:Kill()
        ToastSpring:Kill()
        IslandHit.Visible = false
        Grip.Visible = false

        if self.Loading then self:_Dispose(); return end

        task.spawn(function()
            if self.Minimized then
                TweenService:Create(Shell, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.In),
                    { Size = UDim2.new(0, 14, 0, 14) }):Play()
                task.wait(0.34)
                self:_Dispose()
                return
            end

            -- I: content sinks and dissolves
            ToCanvas()
            Content.Position = CENTER
            TweenService:Create(Content, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Position = UDim2.new(0.5, 0, 0.5, 12),
            }):Play()

            -- II: shell collapses to a capsule around the window centre
            task.wait(0.2)
            TweenService:Create(Shell, TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
                { Size = UDim2.new(0, 200, 0, 40) }):Play()
            TweenService:Create(ShellCorner, TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
                { CornerRadius = UDim.new(0, 999) }):Play()
            TweenService:Create(AnimCorner, TweenInfo.new(0.42, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
                { CornerRadius = UDim.new(0, 999) }):Play()

            -- III: optional status word
            task.wait(0.36)
            local status
            if SHOW_CLOSED_TEXT then
                status = Txt({
                    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
                    Size = UDim2.new(1, 0, 1, 0), Font = Enum.Font.FredokaOne, Text = "已关闭",
                    TextSize = 13, TextTransparency = 1, ZIndex = 80, Parent = Shell,
                })
                Library:Bind(status, "TextColor3", "Bad")
                TweenService:Create(status, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                    { TextTransparency = 0 }):Play()
                task.wait(0.68)
                TweenService:Create(status, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
                    { TextTransparency = 1 }):Play()
            else
                task.wait(0.08)
            end

            -- IV: condense to a point, ring shockwave
            TweenService:Create(Shell, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.In),
                { Size = UDim2.new(0, 14, 0, 14), BackgroundTransparency = 1 }):Play()
            TweenService:Create(shellStroke, TweenInfo.new(0.3, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()

            local wStroke = Stroke(2, 0.15, Library:Token("Bad"))
            local wave = New("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = Shell.Position,
                Size = UDim2.new(0, 18, 0, 18), BackgroundTransparency = 1, BorderSizePixel = 0,
                ZIndex = 60, Parent = Root,
            }, { Corner(999), wStroke })
            TweenService:Create(wave, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
                { Size = UDim2.new(0, 170, 0, 170) }):Play()
            TweenService:Create(wStroke, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
                { Transparency = 1 }):Play()

            -- V: teardown
            task.wait(0.5)
            self:_Dispose()
        end)
    end

    -- =================================================================
    -- INPUT WIRING
    -- =================================================================
    local dragStartC = { 0, 0 }
    BindDrag(DragBar,
        function()
            if Window.Closing or Window.Minimized or MorphSpring.goal < 1 then return false end
            if Window.Locked then
                Window:_Reject()
                return false
            end
            dragStartC = { Window.CX, Window.CY }
            Window.IsDragging = true
        end,
        function(d)
            local cx, cy = ClampCenter(dragStartC[1] + d.X, dragStartC[2] + d.Y, Window.Width, Window.Height)
            Window.CX, Window.CY = cx, cy
            ApplyGeometry(1)
        end,
        function()
            Window.IsDragging = false
            Library:_dirty()
        end
    )

    local islandStartC = { 0, 0 }
    BindDrag(IslandHit,
        function()
            if not Window.Minimized or Window.Closing then return false end
            islandStartC = { Window.IX, Window.IY }
        end,
        function(d)
            local rs = RootSize()
            local hw = (Window._islandW or ISLAND_W) * 0.5
            Window.IX = clamp(islandStartC[1] + d.X, hw + 8, rs.X - hw - 8)
            Window.IY = clamp(islandStartC[2] + d.Y, Library.TopSafe() + ISLAND_H * 0.5 + 4, math.max(Library.TopSafe() + ISLAND_H * 0.5 + 4, rs.Y * 0.5))
            ApplyGeometry(0)
        end,
        function(travel)
            if travel < TAP_SLOP and Window.Minimized then
                Window:Expand()
            else
                Library:_dirty()
            end
        end
    )

    local gripStart = { 0, 0 }
    BindDrag(Grip,
        function()
            if Window.Locked or Window.Minimized or Window.Closing then return false end
            gripStart = { Window.PrefW, Window.PrefH }
        end,
        function(d)
            local rs = RootSize()
            local top = Library.TopSafe()
            local maxW = math.max(1, rs.X - 16)
            local maxH = math.max(1, rs.Y - top - 14)
            local minW = math.min(240, maxW)
            local minH = math.min(180, maxH)
            local w = clamp(gripStart[1] + d.X, minW, maxW)
            local h = clamp(gripStart[2] + d.Y, minH, maxH)
            local ratio = w / math.max(h, 1)
            if ratio > ASPECT.MaxAspect then w = h * ASPECT.MaxAspect end
            if ratio < ASPECT.MinAspect then h = w / ASPECT.MinAspect end
            w = clamp(even(w), 1, maxW)
            h = clamp(even(h), 1, maxH)
            Window.PrefW, Window.PrefH = w, h
            Window.Width, Window.Height = w, h
            Window.CX, Window.CY = ClampCenter(Window.CX, Window.CY, w, h)
            ApplyGeometry(1)
        end,
        function() Library:_dirty() end
    )

    LockBtn.Activated:Connect(function()
        Window:SetLocked(not Window.Locked)
        Library:_dirty()
    end)
    MinBtn.Activated:Connect(function() Window:Minimize() end)
    CloseBtn.Activated:Connect(function() Window:Destroy() end)

    local toggleKey = cfg.Keybind or Enum.KeyCode.RightShift
    Library:Connect(UserInputService.InputBegan, function(input, gpe)
        if gpe or Window.Closing then return end
        if input.KeyCode == toggleKey then Window:Toggle() end
    end)

    Library:Connect(Root:GetPropertyChangedSignal("AbsoluteSize"), function()
        Window:Refit()
    end)
    -- NOTE: AbsoluteContentSize belongs to UIListLayout, not to the ScrollingFrame
    Library:Connect(TabLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
        Window:_PlaceIndicator(Window.ActiveTab, false)
    end)
    Library:Connect(TabList:GetPropertyChangedSignal("CanvasPosition"), function()
        Window:_PlaceIndicator(Window.ActiveTab, false)
    end)

    -- Auto-save hooks (Part 1 reads these)
    Library.MetaGet = function()
        return {
            PrefW = Window.PrefW, PrefH = Window.PrefH,
            CX = Window.CX, CY = Window.CY,
            IX = Window.IX, IY = Window.IY,
            Locked = Window.Locked,
        }
    end
    Library.MetaSet = function(m)
        if type(m) ~= "table" then return end
        Window.PrefW = tonumber(m.PrefW) or Window.PrefW
        Window.PrefH = tonumber(m.PrefH) or Window.PrefH
        Window.CX    = tonumber(m.CX) or Window.CX
        Window.CY    = tonumber(m.CY) or Window.CY
        Window.IX    = tonumber(m.IX) or Window.IX
        Window.IY    = tonumber(m.IY) or Window.IY
        Window:Refit()
        if m.Locked ~= nil then Window:SetLocked(m.Locked == true, true) end
    end

    function Library:Notify(notifCfg)
        local w = self.Windows[#self.Windows]
        if not w or w.Closing then return end
        table.insert(w._notifQueue, notifCfg or {})
        w:_PumpNotify()
    end

    -- =================================================================
    -- HEARTBEAT: slow gentle pulse on the island dot + FPS / ping telemetry
    -- =================================================================
    local frames, acc = 0, 0
    heartbeat = RunService.RenderStepped:Connect(function(dt)
        if not gui.Parent or Window.Closing then return end
        local now = os.clock()
        if Window.Minimized and IslandIdle.Visible then
            islandSpin.Rotation = (now * 120) % 360
            for i, bar in ipairs(IslandBars) do
                local n = math.clamp(math.noise(now * 3.2, i * 7.3) + 0.5, 0, 1)
                local target = 4 + n * 16
                local h = bar.Size.Y.Offset
                bar.Size = UDim2.fromOffset(4, h + (target - h) * math.min(1, dt * 14))
            end
        end

        frames = frames + 1
        acc = acc + dt
        if acc < 0.6 then return end
        local fps = floor(frames / acc + 0.5)
        frames, acc = 0, 0
        local ping = 0
        pcall(function()
            ping = floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
        end)
        IslandStats.Text = tostring(fps)
        PillStats.Text = string.format("%d FPS · %d ms", fps, ping)
        local c
        if fps >= 50 then c = Library:Token("Good")
        elseif fps >= 30 then c = Library:Token("Warn")
        else c = Library:Token("Bad") end
        IslandDot.BackgroundColor3 = c
    end)

    if not cfg.GameName and game.PlaceId > 0 then
        task.spawn(function()
            local ok, info = pcall(function()
                return MarketplaceService:GetProductInfo(game.PlaceId)
            end)
            if ok and info and info.Name and gui.Parent then
                IslandGame.Text = info.Name
                RecalcIsland()
            end
        end)
    end

    -- =================================================================
    -- STARTUP
    -- =================================================================
    Window:SetLocked(cfg.Locked == true, true)
    PaintLock(false)
    LayoutInner()

    if cfg.Loading then
        Window.Loading = true
        Shell.Visible = false
        MorphSpring:Snap(0)
        ToHidden()
        RunLoader(cfg,
            function() return gui.Parent ~= nil and not Window.Closing end,
            function()
                Window.Loading = false
                Window.Minimized = true
                Shell.Visible = true
                IslandIdle.Visible = true
                ApplyGeometry(0)
                IslandHit.Visible = true
                if not cfg.StartMinimized then Window:Expand() end   -- unfolds behind the fading loader
            end)
    else
        Shell.Visible = true
        if cfg.StartMinimized then
            Window.Minimized = true
            MorphSpring:Snap(0)
            ToHidden()
            IslandHit.Visible = true
        else
            MorphSpring:Snap(1)
            ToStatic()
        end
    end

    return Window
end

-- ===================== END OF PART 2 =====================
--==================================================================
--  AURORA UI v7 · PART 3 / 4 · Tabs & Components
--  (paste right after Part 2, before Part 4. No `return` here.)
--==================================================================
do

local Methods = {}
Library.ComponentMethods = Methods

local FONT   = Enum.Font.GothamBold
local FONT_B = Enum.Font.FredokaOne
local FONT_R = Enum.Font.GothamBold
local U = {}

------------------------------------------------------------------
-- helpers
------------------------------------------------------------------
function U.Tok(n) return Library:Token(n) end

function U.Tween(inst, dur, props, style, dir)
	local d = math.max(dur / math.max(Library.AnimSpeed or 1, 0.1), 0.01)
	local t = TweenService:Create(inst, TweenInfo.new(d, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function U.Sp(init, speed, damp, fn, owner)
	return Library.Spring(init, Library.SpeedOf(speed), damp, fn, owner)
end

function U.Round(p, r)
	return New("UICorner", {CornerRadius = r >= 99 and UDim.new(1, 0) or UDim.new(0, r), Parent = p})
end

function U.Line(p, token, tr, th)
	local s = New("UIStroke", {
		Thickness = th or 1, Transparency = tr or 0.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p,
	})
	Library:Bind(s, "Color", token or "Border")
	return s
end

function U.Pad(p, l, t, r, b)
	return New("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b), Parent = p,
	})
end

function U.Txt(parent, text, size, token, font, props)
	local l = New("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size,
		Font = font or FONT, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center, BorderSizePixel = 0, Parent = parent,
	})
	if props then for k, v in pairs(props) do l[k] = v end end
	Library:Bind(l, "TextColor3", token or "Text")
	return l
end

function U.Fire(cb, ...)
	if type(cb) == "function" then
		local ok, e = pcall(cb, ...)
		if not ok then warn("[Aurora] callback error: " .. tostring(e)) end
	end
end

-- run `fn` whenever the theme blends/changes (Color3Value rides on Library:Bind)
function U.Theme(host, fn)
	local cv = New("Color3Value", {Name = "_theme", Parent = host})
	Library:Bind(cv, "Value", "Panel")
	cv.Changed:Connect(function() fn() end)
end

function U.Flash(card, r)
	local f = New("Frame", {
		Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.86, BorderSizePixel = 0, ZIndex = 5, Parent = card,
	})
	U.Round(f, r or 12)
	U.Tween(f, 0.45, {BackgroundTransparency = 1}).Completed:Connect(function() f:Destroy() end)
end

function U.Hover(card, hit)
	hit = hit or card
	Library:Connect(hit.MouseEnter, function()
		if not Library.IsTouch then U.Tween(card, 0.16, {BackgroundColor3 = U.Tok("CardHover")}) end
	end)
	Library:Connect(hit.MouseLeave, function()
		U.Tween(card, 0.22, {BackgroundColor3 = U.Tok("Card")})
	end)
end

function U.HeightOf(cfg)
	return (cfg.Description and cfg.Description ~= "") and 56 or 46
end

-- title (+ optional description) on the left of a card
function U.Head(card, cfg, reserve, h)
	local hasDesc = cfg.Description and cfg.Description ~= ""
	local title = U.Txt(card, cfg.Name or cfg.Text or "", 14, "Text", FONT, {
		Name = "Title",
		Position = UDim2.fromOffset(14, hasDesc and 9 or 0),
		Size = UDim2.new(1, -(14 + reserve), 0, hasDesc and 18 or h),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local desc
	if hasDesc then
		desc = U.Txt(card, cfg.Description, 12, "Muted", FONT_R, {
			Name = "Desc", Position = UDim2.fromOffset(14, 29),
			Size = UDim2.new(1, -(14 + reserve), 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	return title, desc
end

function U.Card(self, h, name)
	self._order = (self._order or 0) + 1
	local f = New("Frame", {
		Name = name or "Card", Size = UDim2.new(1, 0, 0, h),
		BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(f, "BackgroundColor3", "Card")
	U.Round(f, 12)
	U.Line(f, "Border", 0.5)
	return f
end

function U.Base(card)
	local c = {Frame = card, Disabled = false}
	function c:SetVisible(v) card.Visible = v and true or false end
	function c:SetDisabled(b)
		self.Disabled = b and true or false
		for _, d in ipairs(card:GetDescendants()) do
			if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
				d.TextTransparency = self.Disabled and 0.55 or 0
			end
		end
	end
	function c:Destroy() card:Destroy() end
	return c
end

function U.Reg(flag, default, setter)
	if not flag then return end
	Library.Flags[flag] = default
	Library.Setters[flag] = setter
end

function U.Dec(inc)
	local s = string.format("%.6f", inc)
	s = s:gsub("0+$", "")
	local frac = s:match("%.(%d*)")
	return frac and #frac or 0
end

function U.Snap(v, min, max, inc, dec)
	if inc and inc > 0 then v = min + floor((v - min) / inc + 0.5) * inc end
	v = clamp(v, min, max)
	local m = 10 ^ dec
	return floor(v * m + 0.5) / m
end

function U.Hex(c)
	return string.format("%02X%02X%02X", floor(c.R * 255 + 0.5), floor(c.G * 255 + 0.5), floor(c.B * 255 + 0.5))
end

function U.NormSel(options, v, multi)
	local want = {}
	if type(v) == "table" then
		for _, n in ipairs(v) do want[tostring(n)] = true end
	elseif v ~= nil then
		want[tostring(v)] = true
	end
	local out = {}
	for _, o in ipairs(options) do
		if want[o] then
			out[o] = true
			if not multi then break end
		end
	end
	return out
end

function U.ListSel(options, set)
	local r = {}
	for _, o in ipairs(options) do if set[o] then r[#r + 1] = o end end
	return r
end

function U.PtrDown(i)
	local t = i.UserInputType
	return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
end

-- InputObject.Position ignores the top-bar inset; AbsolutePosition does not when IgnoreGuiInset=true
function U.ToScreen(gui, p)
	local sg = gui:FindFirstAncestorWhichIsA("ScreenGui")
	local v = Vector2.new(p.X, p.Y)
	if sg and sg.IgnoreGuiInset then v = v + GuiService:GetGuiInset() end
	return v
end

function U.Drag(handle, onBegin, onUpdate, onEnd)
	local active, tracked, moveConn, endConn = false, nil, nil, nil
	local function stop()
		if not active then return end
		active, tracked = false, nil
		if moveConn then moveConn:Disconnect() moveConn = nil end
		if endConn then endConn:Disconnect() endConn = nil end
		if onEnd then pcall(onEnd) end
	end
	handle.Destroying:Connect(stop)
	Library:Connect(handle.InputBegan, function(i)
		if active or not U.PtrDown(i) then return end
		if onBegin and onBegin(i) == false then return end
		active, tracked = true, i
		pcall(onUpdate, i.Position)
		moveConn = UserInputService.InputChanged:Connect(function(m)
			if not active then return end
			local isMouse = tracked.UserInputType == Enum.UserInputType.MouseButton1
			if m == tracked or (isMouse and m.UserInputType == Enum.UserInputType.MouseMovement) then
				pcall(onUpdate, m.Position)
			end
		end)
		endConn = i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End then stop() end
		end)
	end)
end

function Methods:_Scroll(on)
	if self._page then self._page.ScrollingEnabled = on end
end

local KEYSHORT = {
	LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
	LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backspace = "Bksp", Escape = "Esc",
	Space = "Space", Tab = "Tab", CapsLock = "Caps", Delete = "Del", Insert = "Ins",
	PageUp = "PgUp", PageDown = "PgDn", Backquote = "`",
}

function U.AsKey(v)
	if typeof(v) == "EnumItem" then return v end
	if type(v) == "string" and v ~= "" and v ~= "None" then
		local ok, k = pcall(function() return Enum.KeyCode[v] end)
		if ok then return k end
	end
	return nil
end

function U.KeyText(k)
	if not k then return "无" end
	return KEYSHORT[k.Name] or k.Name
end

local STATUS = {
	Good = "Good", Success = "Good", Warn = "Warn", Warning = "Warn",
	Bad = "Bad", Danger = "Bad", Error = "Bad", Info = "Accent",
}

------------------------------------------------------------------
-- Section / Label / Paragraph / Divider / Spacer
------------------------------------------------------------------
function Methods:AddSection(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	self._order = (self._order or 0) + 1
	local row = New("Frame", {
		Name = "Section", Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1,
		LayoutOrder = self._order, Parent = self._parent,
	})
	local pill = New("Frame", {
		Size = UDim2.fromOffset(3, 12), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0), BorderSizePixel = 0, Parent = row,
	})
	U.Round(pill, 99)
	Library:Bind(pill, "BackgroundColor3", "Accent")
	local lbl = U.Txt(row, "", 12, "Accent", FONT_B, {Position = UDim2.fromOffset(12, 0)})
	local line = New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), BorderSizePixel = 0, BackgroundTransparency = 0.35, Parent = row,
	})
	Library:Bind(line, "BackgroundColor3", "Border")
	local c = U.Base(row)
	function c:Set(t)
		t = tostring(t)
		lbl.Text = t
		local w = ceil(TextService:GetTextSize(t, 12, FONT_B, Vector2.new(1e4, 100)).X)
		lbl.Size = UDim2.new(0, w + 2, 1, 0)
		line.Position = UDim2.new(0, 12 + w + 12, 0.5, 0)
		line.Size = UDim2.new(1, -(12 + w + 12), 0, 1)
	end
	function c:Get() return lbl.Text end
	c:Set(cfg.Name or cfg.Text or "Section")
	return c
end

function Methods:AddLabel(cfg)
	cfg = type(cfg) == "string" and {Text = cfg} or cfg or {}
	local card = U.Card(self, 36, "Label")
	local lbl = U.Txt(card, cfg.Text or cfg.Name or "", 13, cfg.Color or "SubText", FONT, {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local c = U.Base(card)
	function c:Set(t) lbl.Text = tostring(t) end
	function c:Get() return lbl.Text end
	return c
end

function Methods:AddParagraph(cfg)
	cfg = cfg or {}
	self._order = (self._order or 0) + 1
	local card = New("Frame", {
		Name = "Paragraph", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(card, "BackgroundColor3", "Card")
	U.Round(card, 12)
	U.Line(card, "Border", 0.5)
	U.Pad(card, 14, 12, 14, 12)
	New("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = card})
	local ttl = cfg.Title or cfg.Name or ""
	local title = U.Txt(card, ttl, 14, "Text", FONT_B, {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, LayoutOrder = 1, Visible = ttl ~= "",
	})
	local body = U.Txt(card, cfg.Content or cfg.Text or "", 13, "SubText", FONT_R, {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2, RichText = cfg.RichText == true,
	})
	local c = U.Base(card)
	function c:Set(t) body.Text = tostring(t) end
	function c:SetTitle(t) title.Text = tostring(t) title.Visible = tostring(t) ~= "" end
	function c:Get() return body.Text end
	return c
end

function Methods:AddDivider()
	self._order = (self._order or 0) + 1
	local row = New("Frame", {
		Name = "Divider", Size = UDim2.new(1, 0, 0, 9), BackgroundTransparency = 1,
		LayoutOrder = self._order, Parent = self._parent,
	})
	local l = New("Frame", {
		Size = UDim2.new(1, -8, 0, 1), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0), BorderSizePixel = 0, BackgroundTransparency = 0.4, Parent = row,
	})
	Library:Bind(l, "BackgroundColor3", "Border")
	return U.Base(row)
end

function Methods:AddSpacer(h)
	self._order = (self._order or 0) + 1
	local f = New("Frame", {
		Name = "Spacer", Size = UDim2.new(1, 0, 0, h or 8), BackgroundTransparency = 1,
		LayoutOrder = self._order, Parent = self._parent,
	})
	return U.Base(f)
end

------------------------------------------------------------------
-- Button
------------------------------------------------------------------
function Methods:AddButton(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local h = U.HeightOf(cfg)
	local card = U.Card(self, h, "Button")
	local label = cfg.ButtonText or "执行"
	local pw = even(clamp(ceil(TextService:GetTextSize(label, 13, FONT_B, Vector2.new(1000, 100)).X) + 28, 60, 160))
	local title, desc = U.Head(card, cfg, pw + 24, h)
	local holder = New("Frame", {
		Size = UDim2.fromOffset(pw, 30), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), BackgroundTransparency = 1, Parent = card,
	})
	local bgTok, fgTok = "Accent", "OnAccent"
	if cfg.Style == "Soft" then bgTok, fgTok = "Input", "Accent"
	elseif cfg.Style == "Danger" then bgTok, fgTok = "Bad", "OnAccent" end
	local pill = New("TextLabel", {
		Size = UDim2.fromOffset(pw, 30), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0, Text = label,
		TextSize = 13, Font = FONT_B, Parent = holder,
	})
	U.Round(pill, 10)
	Library:Bind(pill, "BackgroundColor3", bgTok)
	Library:Bind(pill, "TextColor3", fgTok)
	local hit = New("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = 4, Parent = card,
	})
	local sp = U.Sp(0, 26, 0.5, function(x)
		pill.Size = UDim2.fromOffset(pw - floor(x * 8 + 0.5), 30 - floor(x * 4 + 0.5))
	end, self._window)
	local c = U.Base(card)
	Library:Connect(hit.MouseButton1Down, function() if not c.Disabled then sp:To(0.8) end end)
	Library:Connect(hit.MouseButton1Up, function() sp:To(0) end)
	Library:Connect(hit.MouseLeave, function() sp:To(0) end)
	Library:Connect(hit.Activated, function()
		if c.Disabled then return end
		sp:Snap(1) sp:To(0)
		U.Flash(card, 12)
		U.Fire(cfg.Callback)
	end)
	U.Hover(card, hit)
	function c:Fire() U.Fire(cfg.Callback) end
	function c:SetText(t) title.Text = tostring(t) end
	function c:SetButtonText(t) pill.Text = tostring(t) end
	function c:SetDescription(t) if desc then desc.Text = tostring(t) end end
	return c
end

------------------------------------------------------------------
-- Toggle
------------------------------------------------------------------
function Methods:AddToggle(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local h = U.HeightOf(cfg)
	local card = U.Card(self, h, "Toggle")
	U.Head(card, cfg, 76, h)

	-- The transparent track is the touch target; only the rail is painted.
	local track = New("Frame", {
		Size = UDim2.fromOffset(42, 22), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = card,
	})
	local rail = New("Frame", {
		Position = UDim2.fromOffset(0, 8), Size = UDim2.fromOffset(42, 6), BorderSizePixel = 0, Parent = track,
	})
	U.Round(rail, 99)
	U.Line(rail, "Border", 0.6)
	local knob = New("Frame", {
		Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = track,
	})
	U.Round(knob, 99)
	local hit = New("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = 4, Parent = track,
	})
	local state = cfg.Default and true or false
	local sx, sp
	local function layout()
		if not (sx and sp) then return end
		local x = clamp(sx.x, 0, 1)
		local press = clamp(sp.x, 0, 1)
		local kw = 16 + floor(2 * press + 0.5)
		knob.Size = UDim2.fromOffset(kw, kw)
		knob.Position = UDim2.fromOffset(3 + (36 - kw) * x, 3)
		rail.BackgroundColor3 = U.Tok("Off"):Lerp(U.Tok("Accent"), x)
	end
	sx = U.Sp(state and 1 or 0, 22, 0.78, layout, self._window)
	sp = U.Sp(0, 30, 1, layout, self._window)
	layout()
	U.Theme(card, layout)
	local c = U.Base(card)
	function c:Set(v, silent, force)
		v = v and true or false
		local changed = v ~= state
		state = v
		sx:To(v and 1 or 0)
		if cfg.Flag then Library:SetFlag(cfg.Flag, v) end
		if not silent and (changed or force) then U.Fire(cfg.Callback, v) end
	end
	function c:Get() return state end
	function c:Toggle() self:Set(not state) end
	U.Reg(cfg.Flag, state, function(v) c:Set(v, false, true) end)
	Library:Connect(hit.MouseButton1Down, function() if not c.Disabled then sp:To(1) end end)
	Library:Connect(hit.MouseButton1Up, function() sp:To(0) end)
	Library:Connect(hit.MouseLeave, function() sp:To(0) end)
	Library:Connect(hit.Activated, function()
		if c.Disabled then return end
		c:Set(not state)
	end)
	U.Hover(card, hit)
	if state and cfg.FireOnInit then task.defer(U.Fire, cfg.Callback, true) end
	return c
end

------------------------------------------------------------------
-- Slider
------------------------------------------------------------------
function Methods:AddSlider(cfg)
	cfg = cfg or {}
	local min, max = cfg.Min or 0, cfg.Max or 100
	local inc = cfg.Increment or 1
	local dec = U.Dec(inc)
	local suffix = cfg.Suffix or ""
	local value = U.Snap(cfg.Default or min, min, max, inc, dec)
	local function fmt(v) return string.format("%." .. dec .. "f", v) .. suffix end
	local card = U.Card(self, 60, "Slider")
	local boxW = clamp(8 * #fmt(max) + 24, 56, 104)
	U.Txt(card, cfg.Name or "", 14, "Text", FONT, {
		Position = UDim2.fromOffset(14, 9), Size = UDim2.new(1, -(boxW + 34), 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local box = New("TextBox", {
		Name = "ValueBox", Size = UDim2.fromOffset(boxW, 22), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8), BorderSizePixel = 0, Text = fmt(value),
		TextSize = 12, Font = FONT_B, TextXAlignment = Enum.TextXAlignment.Center, ClearTextOnFocus = false, Parent = card,
	})
	U.Round(box, 8)
	Library:Bind(box, "BackgroundColor3", "Input")
	Library:Bind(box, "TextColor3", "Accent")
	local track = New("Frame", {
		Position = UDim2.new(0, 14, 0, 41), Size = UDim2.new(1, -28, 0, 6),
		BorderSizePixel = 0, Parent = card,
	})
	U.Round(track, 99)
	Library:Bind(track, "BackgroundColor3", "Input")
	local fill = New("Frame", {Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = track})
	U.Round(fill, 99)
	Library:Bind(fill, "BackgroundColor3", "Accent")
	local knob = New("Frame", {
		Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = WHITE, BorderSizePixel = 0,
		ZIndex = 3, Parent = track,
	})
	U.Round(knob, 99)
	U.Line(knob, "Accent", 0, 2)
	local rs, ks
	rs = U.Sp((value - min) / math.max(max - min, 1e-9), 26, 1, function(r)
		r = clamp(r, 0, 1)
		fill.Size = UDim2.new(r, 0, 1, 0)
		knob.Position = UDim2.new(r, 0, 0.5, 0)
	end, self._window)
	ks = U.Sp(0, 28, 0.8, function(k)
		local s = 16 + floor(6 * k + 0.5)
		knob.Size = UDim2.fromOffset(s, s)
	end, self._window)
	rs:Snap((value - min) / math.max(max - min, 1e-9))
	local c = U.Base(card)
	function c:Set(v, silent, force)
		v = U.Snap(tonumber(v) or value, min, max, inc, dec)
		local changed = v ~= value
		value = v
		rs:To((v - min) / math.max(max - min, 1e-9))
		if not box:IsFocused() then box.Text = fmt(v) end
		if cfg.Flag then Library:SetFlag(cfg.Flag, v) end
		if not silent and (changed or force) then U.Fire(cfg.Callback, v) end
	end
	function c:Get() return value end
	U.Reg(cfg.Flag, value, function(v) c:Set(v, false, true) end)
	local hit = New("TextButton", {
		Position = UDim2.new(0, 6, 0, 30), Size = UDim2.new(1, -12, 0, 28),
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 4, Parent = card,
	})
	U.Drag(hit, function()
		if c.Disabled then return false end
		self:_Scroll(false)
		ks:To(1)
	end, function(pos)
		local p = U.ToScreen(track, pos)
		local r = clamp((p.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		c:Set(min + (max - min) * r)
	end, function()
		self:_Scroll(true)
		ks:To(0)
	end)
	Library:Connect(box.Focused, function() box.Text = string.format("%." .. dec .. "f", value) end)
	Library:Connect(box.FocusLost, function()
		local n = tonumber(box.Text:match("-?%d+%.?%d*"))
		if n then c:Set(n) end
		box.Text = fmt(value)
	end)
	U.Hover(card, hit)
	return c
end

------------------------------------------------------------------
-- Stepper (hold to repeat, accelerates)
------------------------------------------------------------------
function Methods:AddStepper(cfg)
	cfg = cfg or {}
	local min, max, step = cfg.Min or 0, cfg.Max or 100, cfg.Step or cfg.Increment or 1
	local dec = U.Dec(step)
	local value = U.Snap(cfg.Default or min, min, max, step, dec)
	local h = U.HeightOf(cfg)
	local card = U.Card(self, h, "Stepper")
	U.Head(card, cfg, 150, h)
	local group = New("Frame", {
		Size = UDim2.fromOffset(112, 30), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), BackgroundTransparency = 1, Parent = card,
	})
	local function mk(txt, x)
		local b = New("TextButton", {
			Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(x, 0), BorderSizePixel = 0,
			Text = txt, TextSize = 18, Font = FONT_B, AutoButtonColor = false, Parent = group,
		})
		U.Round(b, 9)
		Library:Bind(b, "BackgroundColor3", "Input")
		Library:Bind(b, "TextColor3", "Text")
		return b
	end
	local minus, plus = mk("-", 0), mk("+", 82)
	local lbl = U.Txt(group, "", 14, "Accent", FONT_B, {
		Position = UDim2.fromOffset(30, 0), Size = UDim2.fromOffset(52, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local c = U.Base(card)
	function c:Set(v, silent, force)
		v = U.Snap(tonumber(v) or value, min, max, step, dec)
		local changed = v ~= value
		value = v
		lbl.Text = string.format("%." .. dec .. "f", v) .. (cfg.Suffix or "")
		if cfg.Flag then Library:SetFlag(cfg.Flag, v) end
		if not silent and (changed or force) then U.Fire(cfg.Callback, v) end
	end
	function c:Get() return value end
	local function hold(btn, dir)
		local token = 0
		local inputConn
		local function stop()
			token = token + 1
			if inputConn then inputConn:Disconnect() inputConn = nil end
			U.Tween(btn, 0.2, {BackgroundColor3 = U.Tok("Input")})
		end
		-- InputBegan covers both mouse and touch.  MouseButton1Down alone
		-- does not activate stepper buttons on Delta phone builds.
		Library:Connect(btn.InputBegan, function(input)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
			if c.Disabled then return end
			if inputConn then inputConn:Disconnect() end
			token = token + 1
			local my = token
			inputConn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then stop() end
			end)
			U.Tween(btn, 0.12, {BackgroundColor3 = U.Tok("CardActive")})
			c:Set(value + dir * step)
			task.spawn(function()
				task.wait(0.42)
				local n = 0
				while token == my and btn.Parent do
					n = n + 1
					c:Set(value + dir * step * (n > 14 and 5 or (n > 7 and 2 or 1)))
					task.wait(0.07)
				end
			end)
		end)
		Library:Connect(btn.MouseLeave, stop)
	end
	hold(minus, -1)
	hold(plus, 1)
	c:Set(value, true)
	U.Reg(cfg.Flag, value, function(v) c:Set(v, false, true) end)
	return c
end

------------------------------------------------------------------
-- Dropdown (inline expand, optional search, multi select)
------------------------------------------------------------------
function Methods:AddDropdown(cfg)
	cfg = cfg or {}
	local multi = cfg.Multi and true or false
	local options = {}
	for _, o in ipairs(cfg.Options or {}) do options[#options + 1] = tostring(o) end
	local ROW, GAP, MAXV = 32, 2, 6
	local headH = U.HeightOf(cfg)
	local card = U.Card(self, headH, "Dropdown")
	card.ClipsDescendants = false
	U.Head(card, cfg, 170, headH)
	local searchable = cfg.Searchable == true or (cfg.Searchable == nil and #options > 8)
	local SEARCH_H = searchable and 34 or 0

	local valueLbl = U.Txt(card, "", 13, "Accent", FONT, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 0),
		Size = UDim2.new(0.5, -40, 0, headH), TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chev = U.Txt(card, "›", 22, "SubText", FONT_B, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -20, 0, floor(headH / 2)),
		Size = UDim2.fromOffset(20, 20), TextXAlignment = Enum.TextXAlignment.Center,
	})
	local hit = New("TextButton", {
		Size = UDim2.new(1, 0, 0, headH), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = 4, Parent = card,
	})
	local body = New("Frame", {
		Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, headH + 4),
		Size = UDim2.new(1, -16, 1, -(headH + 4)), Visible = false, Parent = card,
	})
	local searchBox
	if searchable then
		searchBox = New("TextBox", {
			Size = UDim2.new(1, 0, 0, 30), BorderSizePixel = 0, Text = "",
			PlaceholderText = "搜索…", TextSize = 13, Font = FONT, ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left, Parent = body,
		})
		U.Round(searchBox, 8)
		U.Pad(searchBox, 10, 0, 10, 0)
		Library:Bind(searchBox, "BackgroundColor3", "Input")
		Library:Bind(searchBox, "TextColor3", "Text")
		Library:Bind(searchBox, "PlaceholderColor3", "Muted")
	end
	local list = New("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, SEARCH_H), Size = UDim2.new(1, 0, 0, 0),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = body,
	})
	Library:Bind(list, "ScrollBarImageColor3", "Accent")
	New("UIListLayout", {Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list})

	local rows, selected, open, listH, hs = {}, U.NormSel(options, cfg.Default, multi), false, 0, nil
	local c = U.Base(card)

	local function measure()
		local n = 0
		for _, r in ipairs(rows) do if r.btn.Visible then n = n + 1 end end
		n = math.min(n, MAXV)
		listH = n * ROW + math.max(n - 1, 0) * GAP
		list.Size = UDim2.new(1, 0, 0, listH)
	end
	local function relayout()
		if not hs then return end
		local p = clamp(hs.x, 0, 1)
		local target = headH + 4 + SEARCH_H + listH + 8
		card.Size = UDim2.new(1, 0, 0, headH + floor((target - headH) * p + 0.5))
		chev.Rotation = 90 * p
		body.Visible = p > 0.02
		card.ClipsDescendants = p > 0.001 and p < 0.999
	end
	local function paintRow(r, animate)
		local on = selected[r.name] and true or false
		r.btn.BackgroundColor3 = U.Tok("Accent")
		r.lbl.TextColor3 = on and U.Tok("Accent") or U.Tok("Text")
		r.chk.TextColor3 = U.Tok("Accent")
		r.chk.Visible = on
		if animate then U.Tween(r.btn, 0.2, {BackgroundTransparency = on and 0.86 or 1})
		else r.btn.BackgroundTransparency = on and 0.86 or 1 end
	end
	local function paintAll(animate) for _, r in ipairs(rows) do paintRow(r, animate) end end
	local function display()
		local vals = U.ListSel(options, selected)
		if #vals == 0 then
			valueLbl.Text = cfg.Placeholder or (multi and "未选择" or "请选择")
			valueLbl.TextColor3 = U.Tok("Muted")
		else
			valueLbl.TextColor3 = U.Tok("Accent")
			if multi then valueLbl.Text = #vals <= 2 and table.concat(vals, ", ") or ("已选 " .. #vals .. " 项")
			else valueLbl.Text = vals[1] end
		end
	end
	local function current()
		local vals = U.ListSel(options, selected)
		if multi then return vals end
		return vals[1]
	end
	local function commit(silent)
		display()
		if cfg.Flag then Library:SetFlag(cfg.Flag, current()) end
		if not silent then U.Fire(cfg.Callback, current()) end
	end
	local function rebuild()
		for _, r in ipairs(rows) do r.btn:Destroy() end
		rows = {}
		for i, name in ipairs(options) do
			local b = New("TextButton", {
				Name = "Opt", Size = UDim2.new(1, -6, 0, ROW), BackgroundTransparency = 1,
				Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i, Parent = list,
			})
			U.Round(b, 8)
			local l = U.Txt(b, name, 13, "Text", FONT, {
				Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -40, 1, 0),
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local k = U.Txt(b, "✓", 14, "Accent", FONT_B, {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(18, 18), TextXAlignment = Enum.TextXAlignment.Center,
			})
			local r = {btn = b, lbl = l, chk = k, name = name}
			rows[#rows + 1] = r
			Library:Connect(b.Activated, function()
				if c.Disabled then return end
				if multi then
					selected[name] = (not selected[name]) or nil
				else
					selected = {[name] = true}
				end
				paintAll(true)
				commit(false)
				if not multi then c:Close() end
			end)
			paintRow(r, false)
		end
		measure()
		relayout()
	end
	hs = U.Sp(0, 18, 1, relayout, self._window)

	function c:Open()
		if open then return end
		open = true
		measure()
		hs:To(1)
	end
	function c:Close()
		if not open then return end
		open = false
		hs:To(0)
		if searchBox then searchBox.Text = "" end
	end
	function c:Toggle() if open then self:Close() else self:Open() end end
	function c:Get() return current() end
	function c:Set(v, silent)
		selected = U.NormSel(options, v, multi)
		paintAll(true)
		commit(silent)
	end
	function c:Refresh(opts, keep)
		options = {}
		for _, o in ipairs(opts or {}) do options[#options + 1] = tostring(o) end
		selected = keep and U.NormSel(options, U.ListSel(options, selected), multi) or {}
		rebuild()
		commit(true)
	end
	if searchBox then
		Library:Connect(searchBox:GetPropertyChangedSignal("Text"), function()
			local q = searchBox.Text:lower()
			for _, r in ipairs(rows) do
				r.btn.Visible = q == "" or r.name:lower():find(q, 1, true) ~= nil
			end
			measure()
			relayout()
		end)
	end
	Library:Connect(hit.Activated, function()
		if c.Disabled then return end
		c:Toggle()
	end)
	U.Hover(card, hit)
	U.Theme(card, function() display() paintAll(false) end)
	rebuild()
	display()
	U.Reg(cfg.Flag, current(), function(v) c:Set(v) end)
	return c
end

------------------------------------------------------------------
-- Chips (single / multi choice, wraps to multiple lines)
------------------------------------------------------------------
function Methods:AddChips(cfg)
	cfg = cfg or {}
	local multi = cfg.Multi and true or false
	local options = {}
	for _, o in ipairs(cfg.Options or {}) do options[#options + 1] = tostring(o) end
	self._order = (self._order or 0) + 1
	local card = New("Frame", {
		Name = "Chips", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(card, "BackgroundColor3", "Card")
	U.Round(card, 12)
	U.Line(card, "Border", 0.5)
	U.Pad(card, 14, 12, 14, 14)
	New("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = card})
	U.Txt(card, cfg.Name or "", 14, "Text", FONT, {Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1})
	local wrap = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2, Parent = card,
	})
	New("UIListLayout", {
		Padding = UDim.new(0, 6), FillDirection = Enum.FillDirection.Horizontal,
		Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder, Parent = wrap,
	})
	local selected = U.NormSel(options, cfg.Default, multi)
	local chips = {}
	local c = U.Base(card)
	local function paint(ch, animate)
		local on = selected[ch.name] and true or false
		local bg = on and U.Tok("Accent") or U.Tok("Input")
		local fg = on and U.Tok("OnAccent") or U.Tok("SubText")
		if animate then
			U.Tween(ch.btn, 0.2, {BackgroundColor3 = bg, TextColor3 = fg})
		else
			ch.btn.BackgroundColor3 = bg
			ch.btn.TextColor3 = fg
		end
	end
	local function current()
		local vals = U.ListSel(options, selected)
		if multi then return vals end
		return vals[1]
	end
	local function commit(silent)
		if cfg.Flag then Library:SetFlag(cfg.Flag, current()) end
		if not silent then U.Fire(cfg.Callback, current()) end
	end
	for i, name in ipairs(options) do
		local b = New("TextButton", {
			Size = UDim2.new(0, 0, 0, 28), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0,
			Text = name, TextSize = 13, Font = FONT, AutoButtonColor = false, LayoutOrder = i, Parent = wrap,
		})
		U.Round(b, 99)
		U.Pad(b, 13, 0, 13, 0)
		local ch = {btn = b, name = name}
		chips[#chips + 1] = ch
		paint(ch, false)
		Library:Connect(b.Activated, function()
			if c.Disabled then return end
			if multi then selected[name] = (not selected[name]) or nil
			else selected = {[name] = true} end
			for _, o in ipairs(chips) do paint(o, true) end
			commit(false)
		end)
	end
	function c:Get() return current() end
	function c:Set(v, silent)
		selected = U.NormSel(options, v, multi)
		for _, o in ipairs(chips) do paint(o, true) end
		commit(silent)
	end
	U.Theme(card, function() for _, o in ipairs(chips) do paint(o, false) end end)
	U.Reg(cfg.Flag, current(), function(v) c:Set(v) end)
	return c
end

------------------------------------------------------------------
-- Textbox
------------------------------------------------------------------
function Methods:AddTextbox(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local h = U.HeightOf(cfg)
	local card = U.Card(self, h, "Textbox")
	local bw = cfg.Width or 150
	U.Head(card, cfg, bw + 24, h)
	local box = New("TextBox", {
		Size = UDim2.fromOffset(bw, 30), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), BorderSizePixel = 0, Text = tostring(cfg.Default or ""),
		PlaceholderText = cfg.Placeholder or "输入…", TextSize = 13, Font = FONT,
		ClearTextOnFocus = cfg.ClearOnFocus == true, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
	})
	if cfg.MaxLength then
		local lim = cfg.MaxLength
		Library:Connect(box:GetPropertyChangedSignal("Text"), function()
			local n = utf8.len(box.Text)
			if n and n > lim then
				box.Text = box.Text:sub(1, utf8.offset(box.Text, lim + 1) - 1)
			end
		end)
	end
	U.Round(box, 9)
	U.Pad(box, 10, 0, 10, 0)
	Library:Bind(box, "BackgroundColor3", "Input")
	Library:Bind(box, "TextColor3", "Text")
	Library:Bind(box, "PlaceholderColor3", "Muted")
	local stroke = U.Line(box, "Border", 0.5)
	local c = U.Base(card)
	function c:Get() return box.Text end
	function c:Set(v, silent)
		box.Text = tostring(v or "")
		if cfg.Flag then Library:SetFlag(cfg.Flag, box.Text) end
		if not silent then U.Fire(cfg.Callback, box.Text) end
	end
	Library:Connect(box.Focused, function()
		if c.Disabled then box:ReleaseFocus() return end
		U.Tween(stroke, 0.2, {Color = U.Tok("Accent"), Transparency = 0.1})
	end)
	Library:Connect(box.FocusLost, function()
		U.Tween(stroke, 0.25, {Color = U.Tok("Border"), Transparency = 0.5})
		c:Set(box.Text)
		if cfg.ClearAfter then box.Text = "" end
	end)
	if cfg.Numeric then
		Library:Connect(box:GetPropertyChangedSignal("Text"), function()
			local t = box.Text:gsub("[^%d%.%-]", "")
			if t ~= box.Text then box.Text = t end
		end)
	end
	U.Reg(cfg.Flag, box.Text, function(v) c:Set(v) end)
	return c
end

------------------------------------------------------------------
-- Keybind (Press / Toggle / Hold)
------------------------------------------------------------------
function Methods:AddKeybind(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local h = U.HeightOf(cfg)
	local card = U.Card(self, h, "Keybind")
	U.Head(card, cfg, 120, h)
	local key = U.AsKey(cfg.Default)
	local mode = cfg.Mode or "Press"
	local listening, token, on = false, 0, false
	local pill = New("TextButton", {
		Size = UDim2.fromOffset(60, 28), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), BorderSizePixel = 0, TextSize = 12,
		Font = FONT_B, AutoButtonColor = false, Parent = card,
	})
	U.Round(pill, 9)
	local stroke = U.Line(pill, "Border", 0.5)
	local c = U.Base(card)
	local function update(animate)
		local txt = listening and "按下按键…" or U.KeyText(key)
		pill.Text = txt
		local w = even(clamp(ceil(TextService:GetTextSize(txt, 12, FONT_B, Vector2.new(1e3, 100)).X) + 26, 52, 140))
		local bg = listening and U.Tok("Accent") or U.Tok("Input")
		local fg = listening and U.Tok("OnAccent") or (key and U.Tok("Accent") or U.Tok("Muted"))
		if animate then
			U.Tween(pill, 0.22, {Size = UDim2.fromOffset(w, 28), BackgroundColor3 = bg, TextColor3 = fg})
		else
			pill.Size = UDim2.fromOffset(w, 28)
			pill.BackgroundColor3 = bg
			pill.TextColor3 = fg
		end
		stroke.Transparency = listening and 1 or 0.5
	end
	local function trigger(down)
		if mode == "Toggle" then
			if down then on = not on U.Fire(cfg.Callback, on) end
		elseif mode == "Hold" then
			U.Fire(cfg.Callback, down)
		else
			if down then U.Fire(cfg.Callback, key) end
		end
	end
	function c:Get() return key end
	function c:Set(v, silent)
		key = U.AsKey(v)
		if cfg.Flag then Library:SetFlag(cfg.Flag, key or "None") end
		update(true)
		if not silent then U.Fire(cfg.Changed, key) end
	end
	function c:Trigger() trigger(true) if mode == "Hold" then trigger(false) end end
	Library:Connect(pill.Activated, function()
		if c.Disabled then return end
		listening = not listening
		token = token + 1
		local my = token
		update(true)
		if listening then
			task.delay(6, function()
				if listening and token == my then listening = false update(true) end
			end)
		end
	end)
	Library:Connect(UserInputService.InputBegan, function(i, gp)
		if listening then
			if i.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				token = token + 1
				c:Set(i.KeyCode ~= Enum.KeyCode.Escape and i.KeyCode or nil)
			end
			return
		end
		if gp or c.Disabled or not key then return end
		if i.UserInputType == Enum.UserInputType.Keyboard and i.KeyCode == key then trigger(true) end
	end)
	Library:Connect(UserInputService.InputEnded, function(i)
		if mode == "Hold" and key and not listening and i.KeyCode == key then trigger(false) end
	end)
	U.Theme(card, function() update(false) end)
	update(false)
	U.Reg(cfg.Flag, key or "None", function(v) c:Set(v) end)
	return c
end

------------------------------------------------------------------
-- Color picker (HSV square + hue bar + hex)
------------------------------------------------------------------
function Methods:AddColorPicker(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local def = typeof(cfg.Default) == "Color3" and cfg.Default or Color3.fromRGB(145, 177, 255)
	local headH = U.HeightOf(cfg)
	local EXTRA = 206
	local card = U.Card(self, headH, "ColorPicker")
	card.ClipsDescendants = false
	U.Head(card, cfg, 150, headH)
	local hue, sat, val = def:ToHSV()
	local color = def
	local open, hs = false, nil

	local swatch = New("Frame", {
		Size = UDim2.fromOffset(34, 22), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, floor((headH - 22) / 2)), BorderSizePixel = 0, Parent = card,
	})
	U.Round(swatch, 7)
	U.Line(swatch, "Border", 0.3)
	local hexLbl = U.Txt(card, "", 12, "Muted", FONT, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -58, 0, 0),
		Size = UDim2.fromOffset(70, headH), TextXAlignment = Enum.TextXAlignment.Right,
	})
	local hit = New("TextButton", {
		Size = UDim2.new(1, 0, 0, headH), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = 4, Parent = card,
	})
	local body = New("Frame", {
		Name = "Body", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, headH + 8),
		Size = UDim2.new(1, -28, 0, 186), Visible = false, Parent = card,
	})

	-- saturation / value square
	local sv = New("Frame", {
		Size = UDim2.new(1, 0, 0, 120), BorderSizePixel = 0, ClipsDescendants = true, Parent = body,
	})
	U.Round(sv, 8)
	local white = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = sv})
	U.Round(white, 8)
	New("UIGradient", {Transparency = NumberSequence.new(0, 1), Parent = white})
	local black = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLACK, BorderSizePixel = 0, Parent = sv})
	U.Round(black, 8)
	New("UIGradient", {Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black})
	local svCur = New("Frame", {
		Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0,
		ZIndex = 3, Parent = sv,
	})
	U.Round(svCur, 99)
	New("UIStroke", {Color = WHITE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = svCur})
	local svHit = New("TextButton", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		ZIndex = 5, Parent = sv,
	})
	U.Line(sv, "Border", 0.4)

	-- hue bar
	local hueBar = New("Frame", {
		Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 14), BorderSizePixel = 0,
		BackgroundColor3 = WHITE, Parent = body,
	})
	U.Round(hueBar, 7)
	New("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
		}),
		Parent = hueBar,
	})
	local hueCur = New("Frame", {
		Size = UDim2.fromOffset(8, 22), AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0,
		ZIndex = 3, Parent = hueBar,
	})
	U.Round(hueCur, 4)
	New("UIStroke", {Color = WHITE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = hueCur})
	local hueHit = New("TextButton", {
		Position = UDim2.fromOffset(-4, -4), Size = UDim2.new(1, 8, 1, 8), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, ZIndex = 5, Parent = hueBar,
	})

	-- hex row
	local row = New("Frame", {
		Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = body,
	})
	local hexBox = New("TextBox", {
		Size = UDim2.fromOffset(104, 30), BorderSizePixel = 0, TextSize = 13, Font = FONT_B,
		ClearTextOnFocus = false, PlaceholderText = "RRGGBB",
		TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
	})
	U.Round(hexBox, 9)
	U.Pad(hexBox, 10, 0, 10, 0)
	Library:Bind(hexBox, "BackgroundColor3", "Input")
	Library:Bind(hexBox, "TextColor3", "Text")
	Library:Bind(hexBox, "PlaceholderColor3", "Muted")
	local function mkBtn(text, w, anchorX, offX)
		local b = New("TextButton", {
			Size = UDim2.fromOffset(w, 30), AnchorPoint = Vector2.new(anchorX, 0),
			Position = UDim2.new(anchorX, offX, 0, 0), BorderSizePixel = 0, Text = text,
			TextSize = 12, Font = FONT_B, AutoButtonColor = false, Parent = row,
		})
		U.Round(b, 9)
		Library:Bind(b, "BackgroundColor3", "Input")
		Library:Bind(b, "TextColor3", "SubText")
		return b
	end
	local resetBtn = mkBtn("重置", 56, 1, -62)
	local clip = setclipboard or toclipboard or (syn and syn.write_clipboard)
	local copyBtn = clip and mkBtn("复制", 56, 1, 0) or nil
	if not copyBtn then resetBtn.Position = UDim2.new(1, 0, 0, 0) end

	local c = U.Base(card)
	local function paint()
		color = Color3.fromHSV(hue, sat, val)
		sv.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svCur.BackgroundColor3 = color
		svCur.Position = UDim2.new(sat, 8 * (1 - 2 * sat), 1 - val, 8 * (1 - 2 * (1 - val)))
		hueCur.Position = UDim2.new(hue, 0, 0.5, 0)
		hueCur.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		swatch.BackgroundColor3 = color
		hexLbl.Text = "#" .. U.Hex(color)
		if not hexBox:IsFocused() then hexBox.Text = U.Hex(color) end
	end
	local function commit(silent, force)
		if cfg.Flag then Library:SetFlag(cfg.Flag, color) end
		if not silent then U.Fire(cfg.Callback, color) end
	end
	local function relayout()
		if not hs then return end
		local p = clamp(hs.x, 0, 1)
		card.Size = UDim2.new(1, 0, 0, headH + floor(EXTRA * p + 0.5))
		body.Visible = p > 0.02
	
card.ClipsDescendants = p > 0.001 and p < 0.999
	end
	hs = U.Sp(0, 18, 1, relayout, self._window)

	function c:Get() return color end
	function c:Set(col, silent)
		if typeof(col) ~= "Color3" then return end
		local h2, s2, v2 = col:ToHSV()
		if s2 > 0.001 and v2 > 0.001 then hue = h2 end
		sat, val = s2, v2
		paint()
		commit(silent)
	end
	function c:Open() open = true hs:To(1) end
	function c:Close() open = false hs:To(0) end
	function c:Toggle() if open then self:Close() else self:Open() end end

	U.Drag(svHit, function()
		if c.Disabled then return false end
		self:_Scroll(false)
	end, function(pos)
		local p = U.ToScreen(sv, pos)
		local w = math.max(sv.AbsoluteSize.X - 16, 1)
		local hh = math.max(sv.AbsoluteSize.Y - 16, 1)
		sat = clamp((p.X - sv.AbsolutePosition.X - 8) / w, 0, 1)
		val = 1 - clamp((p.Y - sv.AbsolutePosition.Y - 8) / hh, 0, 1)
		paint()
		commit()
	end, function() self:_Scroll(true) end)

	U.Drag(hueHit, function()
		if c.Disabled then return false end
		self:_Scroll(false)
	end, function(pos)
		local p = U.ToScreen(hueBar, pos)
		hue = clamp((p.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
		paint()
		commit()
	end, function() self:_Scroll(true) end)

	Library:Connect(hexBox.FocusLost, function()
		local t = hexBox.Text:gsub("#", ""):gsub("%s", "")
		if #t == 3 then t = t:sub(1, 1):rep(2) .. t:sub(2, 2):rep(2) .. t:sub(3, 3):rep(2) end
		if #t == 6 and t:match("^%x+$") then
			c:Set(Color3.fromRGB(tonumber(t:sub(1, 2), 16), tonumber(t:sub(3, 4), 16), tonumber(t:sub(5, 6), 16)))
		else
			hexBox.Text = U.Hex(color)
		end
	end)
	Library:Connect(resetBtn.Activated, function() c:Set(def) end)
	if copyBtn then
		Library:Connect(copyBtn.Activated, function()
			pcall(clip, "#" .. U.Hex(color))
			copyBtn.Text = "已复制"
			task.delay(1.2, function() if copyBtn.Parent then copyBtn.Text = "复制" end end)
		end)
	end
	Library:Connect(hit.Activated, function()
		if c.Disabled then return end
		c:Toggle()
	end)
	U.Hover(card, hit)
	paint()
	U.Reg(cfg.Flag, color, function(v) c:Set(v) end)
	return c
end

------------------------------------------------------------------
-- Progress / Status
------------------------------------------------------------------
function Methods:AddProgress(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local min, max = cfg.Min or 0, cfg.Max or 100
	local card = U.Card(self, 54, "Progress")
	U.Txt(card, cfg.Name or "", 14, "Text", FONT, {
		Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -90, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local pct = U.Txt(card, "", 12, "Accent", FONT_B, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8),
		Size = UDim2.fromOffset(70, 20), TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = New("Frame", {
		Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -28, 0, 6), BorderSizePixel = 0, Parent = card,
	})
	U.Round(track, 99)
	Library:Bind(track, "BackgroundColor3", "Input")
	local fill = New("Frame", {Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = track})
	U.Round(fill, 99)
	Library:Bind(fill, "BackgroundColor3", "Accent")
	local value = cfg.Default or min
	local sp = U.Sp(0, 14, 1, function(r)
		fill.Size = UDim2.new(clamp(r, 0, 1), 0, 1, 0)
	end, self._window)
	local c = U.Base(card)
	function c:Set(v)
		value = clamp(tonumber(v) or value, min, max)
		local r = (value - min) / math.max(max - min, 1e-9)
		sp:To(r)
		pct.Text = cfg.Format and cfg.Format(value) or (floor(r * 100 + 0.5) .. "%")
	end
	function c:Get() return value end
	c:Set(value)
	sp:Snap((value - min) / math.max(max - min, 1e-9))
	return c
end

function Methods:AddStatus(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local card = U.Card(self, 44, "Status")
	U.Head(card, cfg, 150, 44)
	local pill = New("Frame", {
		Size = UDim2.fromOffset(80, 24), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0), BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = card,
	})
	U.Round(pill, 99)
	local dot = New("Frame", {
		Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0), BorderSizePixel = 0, Parent = pill,
	})
	U.Round(dot, 99)
	local txt = U.Txt(pill, "", 12, "Text", FONT_B, {Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -30, 1, 0)})
	local tok = "Accent"
	local function paint()
		local col = U.Tok(tok)
		pill.BackgroundColor3 = col
		dot.BackgroundColor3 = col
		txt.TextColor3 = col
	end
	local c = U.Base(card)
	function c:Set(text, status)
		text = tostring(text or "")
		tok = STATUS[status or ""] or tok
		txt.Text = text
		local w = ceil(TextService:GetTextSize(text, 12, FONT_B, Vector2.new(1e3, 100)).X)
		pill.Size = UDim2.fromOffset(even(w + 38), 24)
		paint()
	end
	function c:Get() return txt.Text end
	U.Theme(card, paint)
	tok = STATUS[cfg.Status or ""] or "Accent"
	c:Set(cfg.Text or "", cfg.Status)
	return c
end

------------------------------------------------------------------
-- Group (collapsible container; returns an object with all Add* methods)
------------------------------------------------------------------
function Methods:AddGroup(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	self._order = (self._order or 0) + 1
	local HEAD = 40
	local open = cfg.Open ~= false
	local wrap = New("Frame", {
		Name = "Group", Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 0.08,
		LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(wrap, "BackgroundColor3", "Card")
	U.Round(wrap, 12)
	U.Line(wrap, "Border", 0.5)
	local head = New("TextButton", {
		Name = "Head", Size = UDim2.new(1, 0, 0, HEAD), Text = "", AutoButtonColor = false,
		BorderSizePixel = 0, Parent = wrap,
	})
	Library:Bind(head, "BackgroundColor3", "Card")
	U.Round(head, 12)
	U.Line(head, "Border", 0.5)
	U.Txt(head, cfg.Name or "Group", 13, "Text", FONT_B, {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -50, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local chev = U.Txt(head, "›", 22, "SubText", FONT_B, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.fromOffset(20, 20), TextXAlignment = Enum.TextXAlignment.Center,
	})
	local rail = New("Frame", {
		Size = UDim2.fromOffset(2, 0), Position = UDim2.fromOffset(5, HEAD + 8),
		BorderSizePixel = 0, BackgroundTransparency = 0.5, Parent = wrap,
	})
	U.Round(rail, 99)
	Library:Bind(rail, "BackgroundColor3", "Accent")
	local body = New("Frame", {
		Name = "Body", Position = UDim2.fromOffset(0, HEAD + 8), Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1, Parent = wrap,
	})
	local bodyLayout = New("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body})
	U.Pad(body, 16, 0, 0, 0)

	local g = setmetatable({_parent = body, _page = self._page, _window = self._window, _order = 0, Frame = wrap},
		{__index = Methods})
	local hs
	local function relayout()
		if not hs then return end
		local p = clamp(hs.x, 0, 1)
		local bh = bodyLayout.AbsoluteContentSize.Y
		body.Size = UDim2.new(1, 0, 0, bh)
		wrap.Size = UDim2.new(1, 0, 0, HEAD + floor((bh + 8) * p + 0.5))
		rail.Size = UDim2.fromOffset(2, math.max(floor(bh * p + 0.5), 0))
		body.Visible = p > 0.01
		rail.Visible = p > 0.01
		wrap.ClipsDescendants = p > 0.001 and p < 0.999
		chev.Rotation = 90 * p
	end
	hs = U.Sp(open and 1 or 0, 18, 1, relayout, self._window)
	Library:Connect(bodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"), relayout)
	function g:SetOpen(b) open = b and true or false hs:To(open and 1 or 0) end
	function g:Toggle() self:SetOpen(not open) end
	function g:SetVisible(v) wrap.Visible = v and true or false end
	function g:Destroy() wrap:Destroy() end
	Library:Connect(head.Activated, function() g:Toggle() end)
	U.Hover(head, head)
	Library._collapseRegistry[wrap] = g
	relayout()
	return g
end

------------------------------------------------------------------
-- Tab methods
------------------------------------------------------------------
function Methods:Select()
	if self._window and self.Button then self._window:_SelectTab(self) end
end

function Methods:SetBadge(n)
	local b = self._badge
	if n == nil or n == "" or n == 0 then
		if b then b.Visible = false end
		return
	end
	if not b then
		b = New("TextLabel", {
			Name = "BtnBadge", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(18, 16), BorderSizePixel = 0, TextSize = 11, Font = FONT_B, Parent = self.Button,
		})
		U.Round(b, 99)
		Library:Bind(b, "BackgroundColor3", "Accent")
		Library:Bind(b, "TextColor3", "OnAccent")
		self._badge = b
	end
	local t = tostring(n)
	b.Text = t
	b.Size = UDim2.fromOffset(math.max(18, even(ceil(TextService:GetTextSize(t, 11, FONT_B, Vector2.new(200, 50)).X) + 10)), 16)
	b.Visible = true
end

function Methods:Clear()
    local function clear(container)
        if not container then return end
        for _, ch in ipairs(container:GetChildren()) do
            if ch:IsA("GuiObject") and ch.Name ~= "AuroraSearch" then ch:Destroy() end
        end
    end
    if self._columns then
        clear(self._columns:FindFirstChild("LeftColumn"))
        clear(self._columns:FindFirstChild("RightColumn"))
    else
        clear(self._parent)
    end
    local state = self._router and Library._columnStates[self._router]
    if state then state.pendingLeft, state.pendingRight = 0, 0 end
    self._order = 0
end

------------------------------------------------------------------
-- Window:AddTab
------------------------------------------------------------------
Library._columnStates = setmetatable({}, { __mode = "k" })
Library._collapseRegistry = Library._collapseRegistry or setmetatable({}, { __mode = "k" })
Library._currentComponent = nil

local function columnEstimate(props)
    local cfg = Library._currentComponent
    local h = 0
    if typeof(props.Size) == "UDim2" then h = props.Size.Y.Offset end
    if h <= 0 and type(cfg) == "table" then h = tonumber(cfg.Height) or 0 end
    if h <= 0 then h = 56 end
    if props.Name == "Group" or props.Name == "Collapse" then
        if type(cfg) == "table" and cfg.Open == false then h = 42 else h = math.max(h, 110) end
    end
    return h + 8
end

Library._routeColumn = function(router, props)
    local state = Library._columnStates[router]
    if not state then return router end
    if state.full then return state.left end
    local cfg = Library._currentComponent
    local side = type(cfg) == "table" and cfg.Side
    if side ~= "Left" and side ~= "Right" then
        local lh = state.leftLayout.AbsoluteContentSize.Y + (state.pendingLeft or 0)
        local rh = state.rightLayout.AbsoluteContentSize.Y + (state.pendingRight or 0)
        side = lh <= rh and "Left" or "Right"
    end
    local estimate = columnEstimate(props)
    if side == "Right" then
        state.pendingRight = (state.pendingRight or 0) + estimate
    else
        state.pendingLeft = (state.pendingLeft or 0) + estimate
    end
    return side == "Right" and state.right or state.left
end

local function AddTab(Window, cfg)
    if type(cfg) == "string" then cfg = {Name = cfg} end
    cfg = cfg or {}
    local waited = 0
    while not (Window.TabList and Window.PageHost) and waited < 10 do
        waited = waited + task.wait()
    end
    local idx = #Window.Tabs + 1
    local name = tostring(cfg.Name or ("Tab " .. idx))

    local btn = New("TextButton", {
        Name = "Tab_" .. name, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = idx, Parent = Window.TabList,
    })
    local dot = New("Frame", {
        Name = "BtnDot", Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 12, 0.5, 0), BorderSizePixel = 0, Parent = btn,
    })
    U.Round(dot, 99)
    Library:Bind(dot, "BackgroundColor3", "Muted")
    local txt = U.Txt(btn, name, 12, "SubText", FONT, {
        Name = "BtnText", Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -36, 1, 0),
        TextTruncate = Enum.TextTruncate.AtEnd,
    })

    local page = New("ScrollingFrame", {
        Name = "Page_" .. name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageTransparency = 0.35,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Always,
        Visible = false, ClipsDescendants = false, Parent = Window.PageHost,
    })
    Library:Bind(page, "ScrollBarImageColor3", "Accent")
    New("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical, Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder, Parent = page,
    })
    -- More breathing room, matching the reference's card-based layout.
    U.Pad(page, 12, 8, 12, 16)

    -- Optional inner search host.  The header search is always available;
    -- explicit Search=true still shows the old per-page search bar.
    local searchHost = New("Frame", {
        Name = "PageSearchHost", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = 0, Parent = page,
    })
    New("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = searchHost})

    local columns = New("Frame", {
        Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = 1, Parent = page,
    })
    local columnsLayout = New("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12),
        HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Top,
        SortOrder = Enum.SortOrder.LayoutOrder, Parent = columns,
    })
    local left = New("Frame", {
        Name = "LeftColumn", Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = 1, Parent = columns,
    })
    local leftLayout = New("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left})
    local right = New("Frame", {
        Name = "RightColumn", Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = 2, Parent = columns,
    })
    local rightLayout = New("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = right})
    local router = New("Folder", {Name = "ComponentRouter", Parent = columns})
    router:SetAttribute("AuroraColumns", true)

    local full = cfg.FullWidth == true or cfg.Chat == true
    local function layoutColumns()
        local w = page.AbsoluteSize.X
        local stacked = not full and w > 0 and w < 440
        columnsLayout.FillDirection = stacked and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
        columnsLayout.Padding = UDim.new(0, stacked and 10 or 12)
        left.Size = (full or stacked) and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -6, 0, 0)
        right.Size = UDim2.new(0.5, -6, 0, 0)
        if stacked then right.Size = UDim2.new(1, 0, 0, 0) end
        right.Visible = not full
    end
    if full then
        left.Size = UDim2.new(1, 0, 0, 0)
        right.Visible = false
    end
    Library:Connect(page:GetPropertyChangedSignal("AbsoluteSize"), layoutColumns)
    layoutColumns()
    Library._columnStates[router] = {
        page = page, columns = columns, left = left, right = right,
        leftLayout = leftLayout, rightLayout = rightLayout,
        pendingLeft = 0, pendingRight = 0, full = full,
    }

    local tab = setmetatable({
        Name = name, Description = cfg.Description or "", Icon = cfg.Icon or firstChar(name),
        Button = btn, Page = page, BtnText = txt, BtnDot = dot,
        _window = Window, _parent = router, _page = page, _order = 0,
        _columns = columns, _searchHost = searchHost, _router = router, _fullWidth = full,
    }, {__index = Methods})
    Window.Tabs[#Window.Tabs + 1] = tab

    Library:Connect(btn.Activated, function() Window:_SelectTab(tab) end)
    U.Theme(btn, function()
        local active = Window.ActiveTab == tab
        txt.TextColor3 = active and U.Tok("Text") or U.Tok("SubText")
        dot.BackgroundColor3 = active and U.Tok("Accent") or U.Tok("Muted")
    end)
    if #Window.Tabs == 1 then Window:_SelectTab(tab) end
    return tab
end

local origCreate = Library.CreateWindow
Library.CreateWindow = function(self, cfg)
	local w = origCreate(self, cfg)
	if w then
		w.AddTab = AddTab
		function w:GetTab(key)
			for i, t in ipairs(self.Tabs) do
				if t == key or i == key or t.Name == key then return t end
			end
		end
		function w:SelectTab(key)
			local t = self:GetTab(key)
			if t then self:_SelectTab(t) end
			return t
		end
	end
	return w
end--Part 3

end
--==================================================================
--  AURORA UI v7 · PART 5 · 搜索 / 折叠容器 / 扩展组件
--  粘贴位置：Part 3 结束之后、Part 4 开始之前（自成一个 do...end）
--==================================================================
do
local Methods = Library.ComponentMethods
local PlayersSvc = game:GetService("Players")
local floor, ceil = math.floor, math.ceil
local function clampN(x, a, b) return math.max(a, math.min(b, x)) end
local FONT, FONT_B, FONT_R = Enum.Font.GothamBold, Enum.Font.FredokaOne, Enum.Font.GothamBold
local FONTS = { Round = FONT_B, Bold = FONT, Regular = FONT_R, Code = Enum.Font.Code }
local ALIGN = {
	Left = Enum.TextXAlignment.Left, Center = Enum.TextXAlignment.Center, Right = Enum.TextXAlignment.Right,
}
local REG = Library._collapseRegistry or setmetatable({}, { __mode = "k" })   -- 折叠框 Frame -> 对象
Library._collapseRegistry = REG
local TOKENS = {}
for _, n in ipairs({ "Shell", "Panel", "Card", "CardHover", "CardActive", "Input", "Border", "BorderHi",
	"Text", "SubText", "Muted", "Accent", "Accent2", "AccentGlow", "Good", "Warn", "Bad", "OnAccent" }) do
	TOKENS[n] = true
end
local ALIAS = { Info = "Accent", Success = "Good", Warning = "Warn", Danger = "Bad", Error = "Bad" }
local GLYPH = { Accent = "i", Good = "✓", Warn = "!", Bad = "!" }

------------------------------------------------------------------
-- helpers
------------------------------------------------------------------
local function tok(n) return Library:Token(n) end
local function round(p, r)
	return New("UICorner", { CornerRadius = r >= 99 and UDim.new(1, 0) or UDim.new(0, r), Parent = p })
end
local function line(p, token, tr, th)
	local s = New("UIStroke", {
		Thickness = th or 1, Transparency = tr or 0.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p,
	})
	Library:Bind(s, "Color", token or "Border")
	return s
end
local function pad(p, l, t, r, b)
	return New("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b), Parent = p,
	})
end
local function txt(parent, text, size, token, font, props)
	local l = New("TextLabel", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Text = text, TextSize = size,
		Font = font or FONT, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center, Parent = parent,
	})
	if props then for k, v in pairs(props) do l[k] = v end end
	Library:Bind(l, "TextColor3", token or "Text")
	return l
end
local function hexColor(h)
	h = tostring(h):gsub("#", "")
	if #h == 6 and h:match("^%x+$") then
		return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16))
	end
end
-- 颜色规格：Color3 | "#RRGGBB" | 主题名(Accent/Good/Warn/Bad/...) | 别名(Info/Success/Warning/Danger)
local function resolve(spec, default)
	if typeof(spec) == "Color3" then return spec end
	if type(spec) == "string" then
		if spec:sub(1, 1) == "#" then
			local c = hexColor(spec)
			if c then return c end
		end
		spec = ALIAS[spec] or spec
		if TOKENS[spec] then return spec end
	end
	return default
end
local function paint(inst, prop, spec, default)
	local r = resolve(spec, default)
	if typeof(r) == "Color3" then inst[prop] = r else Library:Bind(inst, prop, r) end
end
local function onTheme(host, fn)
	local cv = New("Color3Value", { Name = "_theme", Parent = host })
	Library:Bind(cv, "Value", "Accent")
	cv.Changed:Connect(function() fn() end)
end
local function card(self, h, name)
	self._order = (self._order or 0) + 1
	local f = New("Frame", {
		Name = name or "Card", Size = UDim2.new(1, 0, 0, h or 0),
		AutomaticSize = h and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
		BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(f, "BackgroundColor3", "Card")
	round(f, 12)
	line(f, "Border", 0.5)
	return f
end
local function plain(self, name, h)
	self._order = (self._order or 0) + 1
	return New("Frame", {
		Name = name, Size = UDim2.new(1, 0, 0, h or 0),
		AutomaticSize = h and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
end
local function base(frame)
	local c = { Frame = frame, Disabled = false }
	function c:SetVisible(v) frame.Visible = v and true or false end
	function c:SetDisabled(b) self.Disabled = b and true or false end
	function c:Destroy() frame:Destroy() end
	return c
end
local function vlist(p, gap)
	return New("UIListLayout", { Padding = UDim.new(0, gap or 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = p })
end
local function shell(self, boxed, name)
	local f
	if boxed then
		f = card(self, nil, name)
		pad(f, 14, 11, 14, 11)
	else
		f = plain(self, name)
		pad(f, 4, 2, 4, 2)
	end
	vlist(f, 4)
	return f
end
local function bodyLabel(parent, text, size, font, spec, defTok, align, rich)
	local l = New("TextLabel", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Text = text, TextSize = size, Font = font,
		RichText = rich or false, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = ALIGN[align or "Left"] or ALIGN.Left,
		TextYAlignment = Enum.TextYAlignment.Top, Parent = parent,
	})
	paint(l, "TextColor3", spec, defTok)
	return l
end
local function assetOf(v)
	if type(v) == "number" then return "rbxassetid://" .. v end
	v = tostring(v or "")
	if v:match("^%d+$") then return "rbxassetid://" .. v end
	return v
end
local clip = setclipboard or toclipboard or (syn and syn.write_clipboard)

------------------------------------------------------------------
-- 富文本：[b][i][u][s] [c=Accent|#ff8800]..[/c] [size=18]..[/size] [br]
------------------------------------------------------------------
local Rich = {}
Library.Rich = Rich
local function esc(s)
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function colHex(spec)
	local c
	if spec:sub(1, 1) == "#" then c = hexColor(spec)
	else
		spec = ALIAS[spec] or spec
		if TOKENS[spec] then c = tok(spec) end
	end
	if not c then return nil end
	return string.format("#%02X%02X%02X", floor(c.R * 255 + 0.5), floor(c.G * 255 + 0.5), floor(c.B * 255 + 0.5))
end
function Rich.Parse(s)
	s = esc(tostring(s))
	for _, t in ipairs({ "b", "i", "u", "s" }) do
		s = s:gsub("%[" .. t .. "%]", "<" .. t .. ">")
		s = s:gsub("%[/" .. t .. "%]", "</" .. t .. ">")
	end
	s = s:gsub("%[br%]", "\n")
	s = s:gsub("%[c=([#%w]+)%]", function(v)
		local h = colHex(v)
		if h then return '<font color="' .. h .. '">' end
	end)
	s = s:gsub("%[/c%]", "</font>")
	s = s:gsub("%[size=(%d+)%]", '<font size="%1">')
	s = s:gsub("%[/size%]", "</font>")
	return s
end

------------------------------------------------------------------
-- Text（可选渐变字 / 卡片底）
------------------------------------------------------------------
function Methods:AddText(cfg)
	cfg = type(cfg) == "string" and { Text = cfg } or cfg or {}
	local f = shell(self, cfg.Card == true, "Text")
	local l = bodyLabel(f, tostring(cfg.Text or cfg.Name or ""), cfg.Size or 14,
		FONTS[cfg.Font or "Bold"] or FONT, cfg.Gradient and WHITE or cfg.Color, "Text", cfg.Align, false)
	if cfg.Gradient then
		local g = New("UIGradient", { Parent = l })
		local function paintG() g.Color = ColorSequence.new(tok("Accent"), tok("Accent2")) end
		paintG()
		onTheme(l, paintG)
	end
	local c = base(f)
	function c:Set(t) l.Text = tostring(t) end
	function c:Get() return l.Text end
	return c
end

------------------------------------------------------------------
-- Highlight（高亮提示条）
------------------------------------------------------------------
function Methods:AddHighlight(cfg)
	cfg = type(cfg) == "string" and { Text = cfg } or cfg or {}
	local spec = cfg.Color or cfg.Type or "Info"
	local r = resolve(spec, "Accent")
	local glyph = cfg.Icon or (type(r) == "string" and GLYPH[r]) or "i"
	self._order = (self._order or 0) + 1
	local f = New("Frame", {
		Name = "Highlight", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.86, BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	paint(f, "BackgroundColor3", spec, "Accent")
	round(f, 12)
	local st = New("UIStroke", { Thickness = 1, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
	paint(st, "Color", spec, "Accent")
	local icon = New("Frame", {
		Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(24, 24), BorderSizePixel = 0, Parent = f,
	})
	round(icon, 99)
	paint(icon, "BackgroundColor3", spec, "Accent")
	txt(icon, tostring(glyph), 14, "OnAccent", FONT_B, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center })
	local col = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = f,
	})
	pad(col, 46, 11, 14, 11)
	vlist(col, 3)
	local ttl = tostring(cfg.Title or cfg.Name or "")
	local title = bodyLabel(col, ttl, 14, FONT_B, nil, "Text")
	title.LayoutOrder = 1
	title.Visible = ttl ~= ""
	local bodyL = bodyLabel(col, tostring(cfg.Text or cfg.Content or ""), 13, FONT_R, nil, "SubText")
	bodyL.LayoutOrder = 2
	local c = base(f)
	function c:Set(t) bodyL.Text = tostring(t) end
	function c:SetTitle(t) title.Text = tostring(t) title.Visible = tostring(t) ~= "" end
	return c
end

------------------------------------------------------------------
-- RichText
------------------------------------------------------------------
function Methods:AddRichText(cfg)
	cfg = type(cfg) == "string" and { Text = cfg } or cfg or {}
	local f = shell(self, cfg.Card ~= false, "RichText")
	local function conv(t) if cfg.Raw then return tostring(t) end return Rich.Parse(t) end
	local l = bodyLabel(f, conv(cfg.Text or ""), cfg.Size or 13, FONTS[cfg.Font or "Regular"] or FONT_R,
		cfg.Color, "Text", cfg.Align, true)
	l.LineHeight = cfg.LineHeight or 1.15
	local c = base(f)
	function c:Set(t) l.Text = conv(t) end
	function c:Get() return l.Text end
	return c
end

------------------------------------------------------------------
-- Image
------------------------------------------------------------------
function Methods:AddImage(cfg)
	cfg = type(cfg) == "string" and { Image = cfg } or cfg or {}
	local f = plain(self, "Image")
	vlist(f, 6)
	local SCALE = { Fit = Enum.ScaleType.Fit, Crop = Enum.ScaleType.Crop, Stretch = Enum.ScaleType.Stretch }
	local img = New("ImageLabel", {
		Size = UDim2.new(1, 0, 0, cfg.Height or 140), BorderSizePixel = 0, Image = assetOf(cfg.Image),
		ScaleType = SCALE[cfg.Fit or "Crop"] or Enum.ScaleType.Crop, LayoutOrder = 1, Parent = f,
	})
	Library:Bind(img, "BackgroundColor3", "Input")
	round(img, cfg.Radius or 12)
	line(img, "Border", 0.5)
	local cap = txt(f, tostring(cfg.Caption or ""), 12, "Muted", FONT_R, {
		Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 2, Visible = cfg.Caption ~= nil and cfg.Caption ~= "",
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local c = base(f)
	function c:Set(v) img.Image = assetOf(v) end
	function c:SetCaption(t) cap.Text = tostring(t) cap.Visible = tostring(t) ~= "" end
	return c
end

------------------------------------------------------------------
-- Avatar（头像卡：Username / UserId，Mode = Head | Bust | Full）
------------------------------------------------------------------
function Methods:AddAvatar(cfg)
	cfg = type(cfg) == "string" and { Username = cfg } or cfg or {}
	local mode = cfg.Mode or "Head"
	local sz = cfg.Size or (mode == "Full" and 112 or 56)
	local f = card(self, sz + 20, "Avatar")
	local img = New("ImageLabel", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(sz, sz), BorderSizePixel = 0, Parent = f,
	})
	Library:Bind(img, "BackgroundColor3", "Input")
	round(img, mode == "Head" and 99 or 14)
	local ring = New("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = img })
	Library:Bind(ring, "Color", "Accent")
	local col = New("Frame", {
		Position = UDim2.fromOffset(sz + 26, 0), Size = UDim2.new(1, -(sz + 38), 1, 0),
		BackgroundTransparency = 1, Parent = f,
	})
	New("UIListLayout", {
		Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, Parent = col,
	})
	local dn = txt(col, "…", 15, "Text", FONT_B, { Size = UDim2.new(1, 0, 0, 20), LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd })
	local un = txt(col, "", 12, "SubText", FONT_R, { Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 2, TextTruncate = Enum.TextTruncate.AtEnd })
	if cfg.Description and cfg.Description ~= "" then
		txt(col, cfg.Description, 11, "Muted", FONT_R, { Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 3, TextTruncate = Enum.TextTruncate.AtEnd })
	end
	local lp = PlayersSvc.LocalPlayer
	local function load(v)
		task.spawn(function()
			local id = tonumber(v)
			if not id and type(v) == "string" and v ~= "" then
				local ok, r = pcall(function() return PlayersSvc:GetUserIdFromNameAsync(v) end)
				if ok then id = r end
			end
			id = id or lp.UserId
			local T = (mode == "Full" and "Avatar") or (mode == "Bust" and "AvatarBust") or "AvatarHeadShot"
			local px = mode == "Full" and 420 or 150
			if img.Parent then
				img.Image = string.format("rbxthumb://type=%s&id=%d&w=%d&h=%d", T, id, px, px)
			end
			local disp, user
			if id == lp.UserId then
				disp, user = lp.DisplayName, lp.Name
			else
				local ok, n = pcall(function() return PlayersSvc:GetNameFromUserIdAsync(id) end)
				user = ok and n or tostring(id)
				disp = user
			end
			if dn.Parent then
				dn.Text = cfg.Name or disp
				un.Text = "@" .. user
			end
		end)
	end
	load(cfg.UserId or cfg.Username)
	local c = base(f)
	function c:SetUser(v) load(v) end
	return c
end

------------------------------------------------------------------
-- Badge（一排小徽章）Items = { "文字", { Text = "新", Color = "Good" } }
------------------------------------------------------------------
function Methods:AddBadge(cfg)
	cfg = type(cfg) == "string" and { Text = cfg } or cfg or {}
	local items = cfg.Items or { cfg.Text or "Badge" }
	local f = plain(self, "Badge")
	pad(f, 2, 2, 2, 2)
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = f,
	})
	local list = {}
	local function add(it)
		if type(it) ~= "table" then it = { Text = tostring(it) } end
		local b = New("TextLabel", {
			Size = UDim2.new(0, 0, 0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.84,
			BorderSizePixel = 0, Text = tostring(it.Text or ""), TextSize = 12, Font = FONT_B,
			LayoutOrder = #list + 1, Parent = f,
		})
		round(b, 99)
		pad(b, 11, 0, 11, 0)
		paint(b, "BackgroundColor3", it.Color, "Accent")
		paint(b, "TextColor3", it.Color, "Accent")
		local s = New("UIStroke", { Thickness = 1, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
		paint(s, "Color", it.Color, "Accent")
		list[#list + 1] = b
	end
	for _, it in ipairs(items) do add(it) end
	local c = base(f)
	function c:Add(it) add(it) end
	function c:Set(newItems)
		for _, b in ipairs(list) do b:Destroy() end
		list = {}
		for _, it in ipairs(newItems or {}) do add(it) end
	end
	return c
end

------------------------------------------------------------------
-- Stat（数据磁贴）Items = { { Label = "FPS", Value = "60", Color = "Good" } }
------------------------------------------------------------------
function Methods:AddStat(cfg)
	cfg = cfg or {}
	local items = cfg.Items or {}
	local cols = clampN(cfg.Columns or math.min(math.max(#items, 1), 3), 1, 6)
	local f = plain(self, "Stat")
	New("UIGridLayout", {
		CellSize = UDim2.new(1 / cols, -8 * (cols - 1) / cols, 0, 60), CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = f,
	})
	local tiles = {}
	for i, it in ipairs(items) do
		local t = New("Frame", { BorderSizePixel = 0, LayoutOrder = i, Parent = f })
		Library:Bind(t, "BackgroundColor3", "Card")
		round(t, 12)
		line(t, "Border", 0.5)
		local v = New("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 9), Size = UDim2.new(1, 0, 0, 26),
			Text = tostring(it.Value or "-"), TextSize = 20, Font = FONT_B, Parent = t,
		})
		paint(v, "TextColor3", it.Color, "Accent")
		txt(t, tostring(it.Label or ""), 11, "Muted", FONT, {
			Position = UDim2.fromOffset(0, 37), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center,
		})
		tiles[i] = { v = v, label = it.Label }
	end
	local c = base(f)
	function c:SetValue(key, value, color)
		for i, t in ipairs(tiles) do
			if i == key or t.label == key then
				t.v.Text = tostring(value)
				if color then paint(t.v, "TextColor3", color, "Accent") end
			end
		end
	end
	return c
end

------------------------------------------------------------------
-- Code（Lua 语法高亮 + 复制）
------------------------------------------------------------------
local KW = {}
for w in ("and break do else elseif end false for function if in local nil not or repeat return then true until while continue"):gmatch("%a+") do KW[w] = true end
local C_CMT, C_STR, C_NUM, C_KW, C_FN = "#6A7382", "#A5E075", "#E5A66B", "#C792EA", "#82AAFF"
local function luaHighlight(src)
	local out, i, n = {}, 1, #src
	local function put(t, color)
		if color then out[#out + 1] = '<font color="' .. color .. '">' .. esc(t) .. "</font>"
		else out[#out + 1] = esc(t) end
	end
	while i <= n do
		local ch = src:sub(i, i)
		if src:sub(i, i + 1) == "--" then
			local e = src:find("\n", i, true) or (n + 1)
			put(src:sub(i, e - 1), C_CMT)
			i = e
		elseif ch == '"' or ch == "'" then
			local j = i + 1
			while j <= n do
				local d = src:sub(j, j)
				if d == "\\" then j = j + 2
				elseif d == ch or d == "\n" then break
				else j = j + 1 end
			end
			put(src:sub(i, j), C_STR)
			i = j + 1
		elseif ch:match("%d") and not src:sub(i - 1, i - 1):match("[%w_]") then
			local s, e = src:find("^0[xX]%x+", i)
			if not s then s, e = src:find("^%d+%.?%d*", i) end
			put(src:sub(i, e), C_NUM)
			i = e + 1
		elseif ch:match("[%a_]") then
			local s, e = src:find("^[%w_]+", i)
			local w = src:sub(s, e)
			if KW[w] then put(w, C_KW)
			elseif src:sub(e + 1, e + 1) == "(" then put(w, C_FN)
			else put(w) end
			i = e + 1
		else
			put(ch)
			i = i + 1
		end
	end
	return table.concat(out)
end
function Methods:AddCode(cfg)
	cfg = type(cfg) == "string" and { Code = cfg } or cfg or {}
	local maxH = cfg.MaxHeight or 220
	local lang = cfg.Language or "lua"
	local raw = tostring(cfg.Code or cfg.Text or "")
	local f = card(self, 80, "Code")
	txt(f, tostring(cfg.Name or (lang == "lua" and "Lua" or "文本")), 12, "Muted", FONT_B, {
		Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -90, 0, 32),
	})
	local sc = New("ScrollingFrame", {
		Position = UDim2.fromOffset(10, 34), Size = UDim2.new(1, -20, 0, 40), BorderSizePixel = 0,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.XY,
		ScrollingDirection = Enum.ScrollingDirection.XY, ScrollBarThickness = 3, Parent = f,
	})
	Library:Bind(sc, "BackgroundColor3", "Input")
	Library:Bind(sc, "ScrollBarImageColor3", "Accent")
	round(sc, 8)
	local label = New("TextLabel", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(0, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.XY, Font = Enum.Font.Code, TextSize = 12, RichText = true,
		TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Text = "", Parent = sc,
	})
	pad(label, 8, 8, 8, 8)
	Library:Bind(label, "TextColor3", "Text")
	local function set(code)
		raw = tostring(code or "")
		local shown = raw:gsub("\r", ""):gsub("\t", "  ")
		label.Text = lang == "lua" and luaHighlight(shown) or esc(shown)
		local lines = 1
		for _ in shown:gmatch("\n") do lines = lines + 1 end
		local bh = clampN(lines * 15 + 16, 40, maxH)
		sc.Size = UDim2.new(1, -20, 0, bh)
		f.Size = UDim2.new(1, 0, 0, 34 + bh + 10)
	end
	set(raw)
	if cfg.Copy ~= false and clip then
		local b = New("TextButton", {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(56, 24),
			BorderSizePixel = 0, Text = "复制", TextSize = 12, Font = FONT_B, AutoButtonColor = false, Parent = f,
		})
		round(b, 99)
		Library:Bind(b, "BackgroundColor3", "Input")
		Library:Bind(b, "TextColor3", "Accent")
		b.Activated:Connect(function()
			pcall(clip, raw)
			b.Text = "已复制"
			task.delay(1.2, function() if b.Parent then b.Text = "复制" end end)
		end)
	end
	local c = base(f)
	function c:Set(code) set(code) end
	function c:Get() return raw end
	return c
end

------------------------------------------------------------------
-- Custom：给你一个空 Frame，想放什么放什么
--   Tab:AddCustom({ Height = 100, Build = function(frame, tab) ... end })
------------------------------------------------------------------
function Methods:AddCustom(cfg)
	cfg = type(cfg) == "function" and { Build = cfg } or cfg or {}
	local h = cfg.Height or 80
	local f
	if cfg.Card == false then f = plain(self, "Custom", h) else f = card(self, h, "Custom") end
	if cfg.Build then
		local ok, e = pcall(cfg.Build, f, self)
		if not ok then warn("[Aurora] AddCustom Build 出错: " .. tostring(e)) end
	end
	local c = base(f)
	function c:SetHeight(v) f.Size = UDim2.new(1, 0, 0, v) end
	return c
end

------------------------------------------------------------------
-- Collapse（可装饰的折叠容器，里面可放任何组件，可嵌套）
--   Name, Description, Icon, Color, Right, Badge, Open, Rail
------------------------------------------------------------------
function Methods:AddCollapse(cfg)
	cfg = type(cfg) == "string" and { Name = cfg } or cfg or {}
	self._order = (self._order or 0) + 1
	local hasDesc = cfg.Description and cfg.Description ~= ""
	local HEAD = hasDesc and 54 or 42
	local open = cfg.Open ~= false
	local wrap = New("Frame", {
		Name = "Collapse", Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 0.08,
		BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(wrap, "BackgroundColor3", "Card")
	round(wrap, 12)
	line(wrap, "Border", 0.5)
	local head = New("TextButton", {
		Name = "Head", Size = UDim2.new(1, 0, 0, HEAD), Text = "", AutoButtonColor = false,
		BorderSizePixel = 0, Parent = wrap,
	})
	Library:Bind(head, "BackgroundColor3", "Card")
	round(head, 12)
	line(head, "Border", 0.5)
	local x = 14
	if cfg.Icon then
		x = 48
		local ib = New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 0.82, BorderSizePixel = 0, Parent = head,
		})
		round(ib, 9)
		paint(ib, "BackgroundColor3", cfg.Color, "Accent")
		local il = New("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = tostring(cfg.Icon),
			TextSize = 15, Font = FONT_B, Parent = ib,
		})
		paint(il, "TextColor3", cfg.Color, "Accent")
	end
	local reserve = (cfg.Right or cfg.Badge) and 120 or 0
	local title = txt(head, tostring(cfg.Name or "折叠框"), 14, "Text", FONT_B, {
		Position = UDim2.fromOffset(x, hasDesc and 8 or 0), Size = UDim2.new(1, -(x + 40 + reserve), 0, hasDesc and 20 or HEAD),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local desc
	if hasDesc then
		desc = txt(head, tostring(cfg.Description), 12, "Muted", FONT_R, {
			Position = UDim2.fromOffset(x, 29), Size = UDim2.new(1, -(x + 40 + reserve), 0, 16),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local rightL = txt(head, "", 12, "Muted", FONT, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 0), Size = UDim2.fromOffset(100, HEAD),
		TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local badge = New("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -38, 0.5, 0), Size = UDim2.fromOffset(24, 20),
		BackgroundTransparency = 0.8, BorderSizePixel = 0, TextSize = 11, Font = FONT_B, Visible = false, Parent = head,
	})
	round(badge, 99)
	paint(badge, "BackgroundColor3", cfg.Color, "Accent")
	paint(badge, "TextColor3", cfg.Color, "Accent")
	local function layoutRight()
		local bw = 0
		if badge.Visible then
			bw = math.max(24, even(ceil(TextService:GetTextSize(badge.Text, 11, FONT_B, Vector2.new(300, 40)).X) + 16))
			badge.Size = UDim2.fromOffset(bw, 20)
			bw = bw + 6
		end
		rightL.Position = UDim2.new(1, -(38 + bw), 0, 0)
	end
	local function setBadge(t)
		if t == nil or t == "" then badge.Visible = false else badge.Text = tostring(t) badge.Visible = true end
		layoutRight()
	end
	rightL.Text = tostring(cfg.Right or "")
	setBadge(cfg.Badge)
	local chev = txt(head, "›", 22, "SubText", FONT_B, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -20, 0.5, 0),
		Size = UDim2.fromOffset(20, 20), TextXAlignment = Enum.TextXAlignment.Center,
	})
	local rail = New("Frame", {
		Size = UDim2.fromOffset(2, 0), Position = UDim2.fromOffset(6, HEAD + 8), BorderSizePixel = 0,
		BackgroundTransparency = 0.55, Visible = false, Parent = wrap,
	})
	round(rail, 99)
	paint(rail, "BackgroundColor3", cfg.Color, "Accent")
	local hasRail = cfg.Rail ~= false
	local body = New("Frame", {
		Name = "Body", Position = UDim2.fromOffset(0, HEAD + 8), Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1, Visible = false, Parent = wrap,
	})
	local layout = New("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
	pad(body, 16, 0, 0, 0)
	local g = setmetatable({
		_parent = body, _page = self._page, _window = self._window, _order = 0, Frame = wrap, Body = body,
	}, { __index = Methods })
	local hs
	local function relayout()
		if not hs then return end
		local p = clampN(hs.x, 0, 1)
		local bh = layout.AbsoluteContentSize.Y
		body.Size = UDim2.new(1, 0, 0, bh)
		wrap.Size = UDim2.new(1, 0, 0, HEAD + floor((bh + 8) * p + 0.5))
		rail.Size = UDim2.fromOffset(2, math.max(floor(bh * p + 0.5), 0))
		body.Visible = p > 0.01
		rail.Visible = hasRail and p > 0.01
		wrap.ClipsDescendants = p > 0.001 and p < 0.999
		chev.Rotation = 90 * p
	end
	local speed = Library.SpeedOf and Library.SpeedOf(18) or 18
	hs = Library.Spring(open and 1 or 0, speed, 1, relayout, self._window)
	Library:Connect(layout:GetPropertyChangedSignal("AbsoluteContentSize"), relayout)
	function g:SetOpen(b) open = b and true or false hs:To(open and 1 or 0) end
	function g:Toggle() self:SetOpen(not open) end
	function g:IsOpen() return open end
	function g:SetTitle(t) title.Text = tostring(t) end
	function g:SetDescription(t) if desc then desc.Text = tostring(t) end end
	function g:SetRight(t) rightL.Text = tostring(t or "") end
	function g:SetBadge(t) setBadge(t) end
	function g:SetVisible(v) wrap.Visible = v and true or false end
	function g:Destroy() wrap:Destroy() end
	Library:Connect(head.Activated, function() g:Toggle() end)
	Library:Connect(head.MouseEnter, function()
		TweenService:Create(head, TweenInfo.new(0.16), { BackgroundColor3 = tok("CardHover") }):Play()
	end)
	Library:Connect(head.MouseLeave, function()
		TweenService:Create(head, TweenInfo.new(0.22), { BackgroundColor3 = tok("Card") }):Play()
	end)
	REG[wrap] = g
	relayout()
	return g
end
-- 旧的 AddGroup 也登记一下，搜索时才能自动展开
do
	local origGroup = Methods.AddGroup
	if origGroup then
		Methods.AddGroup = function(self, cfg)
			local g = origGroup(self, cfg)
			if g and g.Frame then REG[g.Frame] = g end
			return g
		end
	end
end

------------------------------------------------------------------
-- ModelViewer：ViewportFrame 3D 角色，拖动 360° 旋转（实验性）
--   UserId = 玩家ID（不填=自己） / Model = 你自己的 Instance
--   Height, AutoRotate, Name
------------------------------------------------------------------
local function cloneChar(ch)
	if not ch then return nil end
	local was = ch.Archivable
	ch.Archivable = true
	local ok, cl = pcall(function() return ch:Clone() end)
	ch.Archivable = was
	if not ok or not cl then return nil end
	for _, d in ipairs(cl:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("Highlight") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	return cl
end
function Methods:AddModelViewer(cfg)
	cfg = cfg or {}
	local H = cfg.Height or 230
	local f = card(self, H, "ModelViewer")
	local vp = New("ViewportFrame", {
		Name = "VP", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BorderSizePixel = 0,
		Ambient = Color3.fromRGB(150, 150, 170), LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.5, -0.7, -0.6), Parent = f,
	})
	Library:Bind(vp, "BackgroundColor3", "Input")
	round(vp, 10)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 34
	cam.Parent = vp
	vp.CurrentCamera = cam
	local status = txt(f, "加载模型中…", 12, "Muted", FONT, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(260, 20),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
	})
	txt(f, tostring(cfg.Name or "拖动旋转 · 360°"), 11, "Muted", FONT, {
		Position = UDim2.new(0, 18, 1, -28), Size = UDim2.new(0.5, 0, 0, 16), ZIndex = 3,
	})
	local hit = New("TextButton", {
		Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, ZIndex = 2, Parent = f,
	})
	local bar = New("Frame", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.new(0, 0, 0, 24),
		AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 4, Parent = f,
	})
	New("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar,
	})
	local function mkBtn(text, order)
		local b = New("TextButton", {
			Size = UDim2.new(0, 0, 0, 24), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0,
			BackgroundTransparency = 0.1, Text = text, TextSize = 12, Font = FONT_B, AutoButtonColor = false,
			LayoutOrder = order, ZIndex = 5, Parent = bar,
		})
		round(b, 99)
		pad(b, 10, 0, 10, 0)
		Library:Bind(b, "BackgroundColor3", "Card")
		Library:Bind(b, "TextColor3", "SubText")
		return b
	end
	local bMinus, bPlus, bAuto, bReset = mkBtn("−", 1), mkBtn("+", 2), mkBtn("自转", 3), mkBtn("复位", 4)

	local model, center, dist = nil, Vector3.new(), 10
	local yaw0, yaw, pitch, zoom, vel = math.pi, 0, 0.1, 1, 0
	local auto = cfg.AutoRotate ~= false
	local idle, dragging = 0, false
	local function update()
		if not model then return end
		local d = dist * zoom
		local a = yaw0 + yaw
		local dir = Vector3.new(math.sin(a) * math.cos(pitch), math.sin(pitch), math.cos(a) * math.cos(pitch))
		cam.CFrame = CFrame.new(center + dir * d, center)
	end
	local function paintAuto()
		bAuto.TextColor3 = auto and tok("Accent") or tok("SubText")
	end
	paintAuto()
	local function mount(m)
		if not m:IsA("Model") then
			local w = Instance.new("Model")
			m.Parent = w
			m = w
		end
		if model then model:Destroy() end
		model = m
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then d.Anchored = true end
		end
		m.Parent = vp
		local cf, size = m:GetBoundingBox()
		center = cf.Position
		local h = math.max(size.Y, size.X * 0.8)
		dist = (h * 0.5) / math.tan(math.rad(cam.FieldOfView * 0.5)) * 1.35 + size.Z * 0.5 + 0.5
		local root = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
		if root then
			local lv = root.CFrame.LookVector
			yaw0 = math.atan2(lv.X, lv.Z)
		else
			yaw0 = math.pi
		end
		status.Visible = false
		update()
	end
	local lp = PlayersSvc.LocalPlayer
	local function loadFor(userId)
		task.spawn(function()
			local m
			if cfg.Model then
				local ok, cl = pcall(function() return cfg.Model:Clone() end)
				if ok then m = cl end
			end
			if not m and not userId then m = cloneChar(lp.Character) end
			if not m then
				local id = userId or lp.UserId
				local ok, r = pcall(function() return PlayersSvc:CreateHumanoidModelFromUserId(id) end)
				if ok and r then m = r end
				if not m then
					ok, r = pcall(function()
						local desc = PlayersSvc:GetHumanoidDescriptionFromUserId(id)
						return PlayersSvc:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
					end)
					if ok and r then m = r end
				end
			end
			if not m then m = cloneChar(lp.Character) end
			if m and f.Parent then mount(m) else status.Text = "模型加载失败（可传 Model = 你自己的 Instance）" end
		end)
	end
	loadFor(cfg.UserId)
	-- 拖动旋转
	local selfRef = self
	hit.InputBegan:Connect(function(i)
		local t = i.UserInputType
		if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then return end
		if dragging then return end
		dragging, vel = true, 0
		if selfRef._Scroll then selfRef:_Scroll(false) end
		local last = Vector2.new(i.Position.X, i.Position.Y)
		local lastT = os.clock()
		local mc, ec
		local function stop()
			if not dragging then return end
			dragging = false
			if mc then mc:Disconnect() end
			if ec then ec:Disconnect() end
			if selfRef._Scroll then selfRef:_Scroll(true) end
		end
		mc = UserInputService.InputChanged:Connect(function(m)
			if not dragging then return end
			if m == i or m.UserInputType == Enum.UserInputType.MouseMovement then
				local p = Vector2.new(m.Position.X, m.Position.Y)
				local d = p - last
				last = p
				local now = os.clock()
				local dts = math.max(now - lastT, 1 / 90)
				lastT = now
				local dyaw = -d.X * 0.012
				yaw = yaw + dyaw
				vel = clampN(vel * 0.4 + (dyaw / dts) * 0.6, -8, 8)
				pitch = clampN(pitch + d.Y * 0.006, -0.6, 0.9)
				update()
			end
		end)
		ec = i.Changed:Connect(function()
			if i.UserInputState == Enum.UserInputState.End then stop() end
		end)
	end)
	local hover = false
	hit.MouseEnter:Connect(function() hover = true end)
	hit.MouseLeave:Connect(function() hover = false end)
	local wheel = UserInputService.InputChanged:Connect(function(i)
		if hover and i.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = clampN(zoom - i.Position.Z * 0.1, 0.45, 2)
			update()
		end
	end)
	bMinus.Activated:Connect(function() zoom = clampN(zoom + 0.15, 0.45, 2) update() end)
	bPlus.Activated:Connect(function() zoom = clampN(zoom - 0.15, 0.45, 2) update() end)
	bAuto.Activated:Connect(function() auto = not auto idle = 0 paintAuto() end)
	bReset.Activated:Connect(function() yaw, pitch, zoom, vel = 0, 0.1, 1, 0 update() end)
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not vp.Parent then
			conn:Disconnect()
			wheel:Disconnect()
			return
		end
		if not model or not vp.Visible then return end
		if selfRef._page and not selfRef._page.Visible then return end
		if dragging then
			idle = 0
		else
			idle = idle + dt
			if math.abs(vel) > 0.01 then
				yaw = yaw + vel * dt
				vel = vel * math.exp(-3.2 * dt)
			elseif auto and idle > 1.5 then
				yaw = yaw + 0.55 * dt
			end
		end
		update()
	end)
	local c = base(f)
	function c:SetModel(m) if m then mount(m) end end
	function c:SetUser(id) status.Visible = true status.Text = "加载模型中…" cfg.Model = nil loadFor(tonumber(id)) end
	function c:SetAutoRotate(b) auto = b and true or false paintAuto() end
	function c:Reset() yaw, pitch, zoom, vel = 0, 0.1, 1, 0 update() end
	function c:Get() return model end
	return c
end

------------------------------------------------------------------
-- 搜索
------------------------------------------------------------------
local function norm(s)
	s = s:lower()
	s = s:gsub("^%s+", "")
	s = s:gsub("%s+$", "")
	return s
end
local function textOf(inst)
	local parts = {}
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then parts[1] = inst.Text end
	for _, d in ipairs(inst:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.Name ~= "BtnBadge" then
			parts[#parts + 1] = d.Text
		end
	end
	return (table.concat(parts, " "):gsub("<[^>]+>", "")):lower()
end
local function titleOf(inst)
	local t = inst:FindFirstChild("Title", true)
	if t and t.Text ~= "" then return (t.Text:gsub("<[^>]+>", "")) end
	for _, d in ipairs(inst:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
			return (d.Text:gsub("<[^>]+>", ""))
		end
	end
	return inst.Name
end
local function setVis(f, show)
	local orig = f:GetAttribute("_sv")
	if show then
		if orig ~= nil then
			f.Visible = orig
			f:SetAttribute("_sv", nil)
		end
	else
		if orig == nil then f:SetAttribute("_sv", f.Visible) end
		f.Visible = false
	end
end
local function isGroup(ch) return ch.Name == "Group" or ch.Name == "Collapse" end
local function filter(container, q)
    local any = false
    for _, ch in ipairs(container:GetChildren()) do
        if ch:IsA("GuiObject") and ch.Name ~= "AuroraSearch" and ch.Name ~= "PageSearchHost" then
            if ch.Name == "Columns" or ch.Name == "LeftColumn" or ch.Name == "RightColumn" then
                if filter(ch, q) then any = true end
            else
                local show
                if isGroup(ch) then
                    local head, body = ch:FindFirstChild("Head"), ch:FindFirstChild("Body")
                    if q == "" then
                        if body then filter(body, "") end
                        show = true
                    elseif head and textOf(head):find(q, 1, true) then
                        if body then filter(body, "") end
                        show = true
                    else
                        show = body and filter(body, q) or false
                    end
                    if show and q ~= "" and REG[ch] then REG[ch]:SetOpen(true) end
                else
                    show = q == "" or textOf(ch):find(q, 1, true) ~= nil
                end
                setVis(ch, show)
                if show then any = true end
            end
        end
    end
    return any
end

local function searchBar(parent, placeholder, order, onChange)
	local bar = New("Frame", {
		Name = "AuroraSearch", Size = UDim2.new(1, 0, 0, 38), BorderSizePixel = 0, LayoutOrder = order, Parent = parent,
	})
	Library:Bind(bar, "BackgroundColor3", "Input")
	round(bar, 19)
	local st = line(bar, "Border", 0.5)
	local ring = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(22, 18), Size = UDim2.fromOffset(11, 11),
		BackgroundTransparency = 1, BorderSizePixel = 0, Parent = bar,
	})
	round(ring, 99)
	local rs = New("UIStroke", { Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = ring })
	Library:Bind(rs, "Color", "Muted")
	local handle = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(29, 25), Size = UDim2.fromOffset(7, 2),
		Rotation = 45, BorderSizePixel = 0, Parent = bar,
	})
	round(handle, 1)
	Library:Bind(handle, "BackgroundColor3", "Muted")
	local box = New("TextBox", {
		Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -112, 1, 0), BackgroundTransparency = 1,
		BorderSizePixel = 0, Text = "", PlaceholderText = placeholder, TextSize = 13, Font = FONT,
		ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Parent = bar,
	})
	Library:Bind(box, "TextColor3", "Text")
	Library:Bind(box, "PlaceholderColor3", "Muted")
	local count = txt(bar, "", 11, "Bad", FONT, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 0), Size = UDim2.fromOffset(52, 38),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local clear = New("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(24, 24),
		BorderSizePixel = 0, Text = "×", TextSize = 18, Font = FONT_B, AutoButtonColor = false, Visible = false, Parent = bar,
	})
	round(clear, 99)
	Library:Bind(clear, "BackgroundColor3", "Card")
	Library:Bind(clear, "TextColor3", "SubText")
	box.Focused:Connect(function()
		TweenService:Create(st, TweenInfo.new(0.2), { Color = tok("Accent"), Transparency = 0.1 }):Play()
	end)
	box.FocusLost:Connect(function()
		TweenService:Create(st, TweenInfo.new(0.25), { Color = tok("Border"), Transparency = 0.5 }):Play()
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		clear.Visible = box.Text ~= ""
		onChange(norm(box.Text))
	end)
	clear.Activated:Connect(function() box.Text = "" end)
	return bar, box, count
end
local function attachSearch(tab)
	local count
	local _, _, cnt = searchBar(tab._searchHost or tab.Page, "搜索本页…", 0, function(q)
		if q == "" then
			filter(tab.Page, "")
			count.Text = ""
			return
		end
		count.Text = filter(tab.Page, q) and "" or "无结果"
	end)
	count = cnt
end
-- Clear 不要把搜索条删掉
function Methods:Clear()
    local function clear(container)
        if not container then return end
        for _, ch in ipairs(container:GetChildren()) do
            if ch:IsA("GuiObject") and ch.Name ~= "AuroraSearch" then ch:Destroy() end
        end
    end
    if self._columns then
        clear(self._columns:FindFirstChild("LeftColumn"))
        clear(self._columns:FindFirstChild("RightColumn"))
    else
        clear(self._parent)
    end
    local state = self._router and Library._columnStates[self._router]
    if state then state.pendingLeft, state.pendingRight = 0, 0 end
    self._order = 0
end

-- 全局搜索页
local function collect(container, path, tab, out)
    for _, ch in ipairs(container:GetChildren()) do
        if ch:IsA("GuiObject") and ch.Name ~= "AuroraSearch" and ch.Name ~= "PageSearchHost" then
            if ch.Name == "Columns" or ch.Name == "LeftColumn" or ch.Name == "RightColumn" then
                collect(ch, path, tab, out)
            elseif isGroup(ch) then
                local head = ch:FindFirstChild("Head")
                local t = head and titleOf(head) or "分组"
                out[#out + 1] = { frame = ch, title = t, path = path, text = head and textOf(head) or "", tab = tab }
                local body = ch:FindFirstChild("Body")
                if body then collect(body, path .. " › " .. t, tab, out) end
            else
                local tx = textOf(ch)
                if tx ~= "" then out[#out + 1] = { frame = ch, title = titleOf(ch), path = path, text = tx, tab = tab } end
            end
        end
    end
end

local function flashAt(win, f)
	if not f.Parent or not win.PageHost.Parent then return end
	local o = New("Frame", {
		Position = UDim2.fromOffset(f.AbsolutePosition.X - win.PageHost.AbsolutePosition.X,
			f.AbsolutePosition.Y - win.PageHost.AbsolutePosition.Y),
		Size = UDim2.fromOffset(f.AbsoluteSize.X, f.AbsoluteSize.Y), BackgroundTransparency = 0.55,
		BorderSizePixel = 0, ZIndex = 9, Parent = win.PageHost,
	})
	round(o, 12)
	Library:Bind(o, "BackgroundColor3", "Accent")
	local tw = TweenService:Create(o, TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	tw:Play()
	tw.Completed:Connect(function() o:Destroy() end)
end
local function jump(win, e)
	local tab = e.tab
	win:_SelectTab(tab)
	local p = e.frame.Parent
	while p and p ~= tab.Page do
		local grp = p.Parent and REG[p.Parent]
		if p.Name == "Body" and grp then grp:SetOpen(true) end
		p = p.Parent
	end
	if REG[e.frame] then REG[e.frame]:SetOpen(true) end
	task.delay(0.6, function()
		local page, f = tab.Page, e.frame
		if not (page.Parent and f.Parent) then return end
		local y = f.AbsolutePosition.Y - page.AbsolutePosition.Y + page.CanvasPosition.Y - 14
		y = clampN(y, 0, math.max(0, page.AbsoluteCanvasSize.Y - page.AbsoluteSize.Y))
		TweenService:Create(page, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ CanvasPosition = Vector2.new(0, y) }):Play()
		task.delay(0.3, function() flashAt(win, f) end)
	end)
end
local function buildSearchTab(win, baseAdd)
	local tab = baseAdd(win, { Name = "搜索", Description = "在所有页面里查找功能" })
	tab._isSearch = true
	tab.Button.LayoutOrder = 9999
	local page = tab.Page
	local host = tab._searchHost or page
	if tab._searchHost then tab._searchHost.Visible = true end
	local results = New("Frame", {
		Name = "Results", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2, Parent = host,
	})
	vlist(results, 6)
	local hint = txt(results, "输入关键字，搜索所有页面里的功能", 12, "Muted", FONT_R, {
		Size = UDim2.new(1, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 0,
	})
	local token = 0
	local function run(q)
		token = token + 1
		local my = token
		task.delay(0.12, function()
			if my ~= token then return end
			for _, ch in ipairs(results:GetChildren()) do
				if ch:IsA("TextButton") then ch:Destroy() end
			end
			if q == "" then
				hint.Text = "输入关键字，搜索所有页面里的功能"
				hint.Visible = true
				return
			end
			local all = {}
			for _, t in ipairs(win.Tabs) do
				if not t._isSearch then collect(t.Page, t.Name, t, all) end
			end
			local n = 0
			for _, e in ipairs(all) do
				if n >= 40 then break end
				if e.text:find(q, 1, true) then
					n = n + 1
					local b = New("TextButton", {
						Size = UDim2.new(1, 0, 0, 48), BorderSizePixel = 0, Text = "", AutoButtonColor = false,
						LayoutOrder = n, Parent = results,
					})
					Library:Bind(b, "BackgroundColor3", "Card")
					round(b, 12)
					line(b, "Border", 0.5)
					local dot = New("Frame", {
						Position = UDim2.fromOffset(14, 21), Size = UDim2.fromOffset(6, 6), BorderSizePixel = 0, Parent = b,
					})
					round(dot, 99)
					Library:Bind(dot, "BackgroundColor3", "Accent")
					txt(b, e.title, 13, "Text", FONT, {
						Position = UDim2.fromOffset(30, 7), Size = UDim2.new(1, -44, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd,
					})
					txt(b, e.path, 11, "Muted", FONT_R, {
						Position = UDim2.fromOffset(30, 25), Size = UDim2.new(1, -44, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd,
					})
					b.Activated:Connect(function() jump(win, e) end)
				end
			end
			hint.Text = n == 0 and "没有找到匹配的功能" or ""
			hint.Visible = n == 0
		end)
	end
	searchBar(host, "搜索全部功能…", 1, run)
	return tab
end

------------------------------------------------------------------
-- 接入 CreateWindow / AddTab
--   窗口配置 GlobalSearch = false 可关闭搜索页；AddTab({ Search = false }) 可关闭该页搜索条
------------------------------------------------------------------
local prevCreate = Library.CreateWindow
Library.CreateWindow = function(self, cfg)
	local w = prevCreate(self, cfg)
	if not w then return w end
	local baseAdd = w.AddTab
	local wantGlobal = not (cfg and cfg.GlobalSearch == false)
	local searchTab
	w.AddTab = function(win, tcfg)
		if type(tcfg) == "string" then tcfg = { Name = tcfg } end
		tcfg = tcfg or {}
		local tab = baseAdd(win, tcfg)
		if tcfg.Search ~= false and Library.TabSearch ~= false then attachSearch(tab) end
		if tab._searchHost and not tab._isSearch and tcfg.Search ~= true then tab._searchHost.Visible = false end
		if wantGlobal and not searchTab then searchTab = buildSearchTab(win, baseAdd) end
		return tab
	end
	function w:GetTab(key)
		local n = 0
		for _, t in ipairs(self.Tabs) do
			if not t._isSearch then
				n = n + 1
				if t == key or n == key or t.Name == key then return t end
			end
		end
		if searchTab and (key == searchTab or key == searchTab.Name) then return searchTab end
	end
	return w
end

Library._SearchPage = function(tab, query)
    if not tab or not tab.Page then return false end
    local q = norm(tostring(query or ""))
    if q == "" then
        filter(tab.Page, "")
        return true
    end
    return filter(tab.Page, q)
end
end
-- ===================== END OF PART 5 =====================

assert(Library and Library.ComponentMethods, "Aurora: 请先粘贴 Part 3")

do

local Methods = Library.ComponentMethods
local FONT, FONT_B, FONT_R = Enum.Font.GothamBold, Enum.Font.FredokaOne, Enum.Font.GothamBold

------------------------------------------------------------------
-- small local helpers (Part 3's helpers are private to its block)
------------------------------------------------------------------
local function tok(n) return Library:Token(n) end

local function tween(inst, dur, props)
	local d = math.max(dur / math.max(Library.AnimSpeed or 1, 0.1), 0.01)
	local t = TweenService:Create(inst, TweenInfo.new(d, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function round(p, r)
	return New("UICorner", {CornerRadius = r >= 99 and UDim.new(1, 0) or UDim.new(0, r), Parent = p})
end

local function line(p, token, tr, th)
	local s = New("UIStroke", {
		Thickness = th or 1, Transparency = tr or 0.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = p,
	})
	Library:Bind(s, "Color", token or "Border")
	return s
end

local function pad(p, l, t, r, b)
	return New("UIPadding", {
		PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b), Parent = p,
	})
end

local function label(parent, str, size, token, font, props)
	local l = New("TextLabel", {
		BackgroundTransparency = 1, Text = str, TextSize = size, Font = font or FONT,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		BorderSizePixel = 0, Parent = parent,
	})
	if props then for k, v in pairs(props) do l[k] = v end end
	Library:Bind(l, "TextColor3", token or "Text")
	return l
end

local function fire(cb, ...)
	if type(cb) == "function" then
		local ok, e = pcall(cb, ...)
		if not ok then warn("[Aurora] callback error: " .. tostring(e)) end
	end
end

-- auto-height card with a vertical list inside
local function newCard(self)
	self._order = (self._order or 0) + 1
	local card = New("Frame", {
		Name = "Card", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BorderSizePixel = 0, LayoutOrder = self._order, Parent = self._parent,
	})
	Library:Bind(card, "BackgroundColor3", "Card")
	round(card, 12)
	line(card, "Border", 0.5)
	pad(card, 14, 12, 14, 14)
	New("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = card})
	return card
end

local function pick(tk, key, default)
	local v = type(tk) == "table" and tk[key]
	return typeof(v) == "Color3" and v or default
end

local function toast(title, content, kind)
	pcall(function()
		Library:Notify({
			Title = title, Content = content, Text = content, Description = content,
			Type = kind or "Info", Duration = 3,
		})
	end)
end

-- (ok, err) from pcall results; `false` return value counts as failure
local function okOf(ok, a, b)
	if not ok then return false, tostring(a) end
	if a == false then return false, tostring(b or "失败") end
	return true
end

local function cleanName(s)
	s = tostring(s or ""):gsub('[%c\\/:%*%?"<>|]', ""):gsub("^%s+", ""):gsub("%s+$", "")
	return s
end

------------------------------------------------------------------
-- Component: ThemeGrid (live preview tiles for every theme)
------------------------------------------------------------------
function Methods:AddThemeGrid(cfg)
	cfg = type(cfg) == "string" and {Name = cfg} or cfg or {}
	local card = newCard(self)
	card.Name = "ThemeGrid"
	label(card, cfg.Name or "主题", 14, "Text", FONT, {Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 1})
	local wrap = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2, Parent = card,
	})
	New("UIListLayout", {
		Padding = UDim.new(0, 8), FillDirection = Enum.FillDirection.Horizontal,
		Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder, Parent = wrap,
	})

	local tiles, current = {}, Library.ThemeName
	local c = {Frame = card}

	local function paint(t, animate)
		local on = t.name == current
		local sGoal = {
			Color = on and t.accent or t.border,
			Thickness = on and 2 or 1,
			Transparency = on and 0 or 0.35,
		}
		local bGoal = {BackgroundTransparency = on and 0 or 1}
		local kGoal = {TextTransparency = on and 0 or 1}
		if animate then
			tween(t.stroke, 0.25, sGoal)
			tween(t.badge, 0.25, bGoal)
			tween(t.tick, 0.25, kGoal)
		else
			for k, v in pairs(sGoal) do t.stroke[k] = v end
			t.badge.BackgroundTransparency = bGoal.BackgroundTransparency
			t.tick.TextTransparency = kGoal.TextTransparency
		end
	end

	local function build()
		for _, t in ipairs(tiles) do t.btn:Destroy() end
		tiles = {}
		for i, name in ipairs(Library.ThemeOrder or {}) do
			local tk = Library.Themes[name]
			local panel   = pick(tk, "Panel", Color3.fromRGB(30, 32, 38))
			local border  = pick(tk, "Border", Color3.fromRGB(70, 74, 86))
			local accent  = pick(tk, "Accent", Color3.fromRGB(145, 177, 255))
			local accent2 = pick(tk, "Accent2", accent)
			local off     = pick(tk, "Off", Color3.fromRGB(70, 74, 86))
			local text    = pick(tk, "Text", WHITE)
			local onAcc   = pick(tk, "OnAccent", Color3.fromRGB(20, 22, 28))

			local btn = New("TextButton", {
				Name = name, Size = UDim2.fromOffset(100, 68), BorderSizePixel = 0, Text = "",
				AutoButtonColor = false, BackgroundColor3 = panel, LayoutOrder = i, Parent = wrap,
			})
			round(btn, 12)
			local stroke = New("UIStroke", {
				Thickness = 1, Transparency = 0.35, Color = border,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = btn,
			})
			local bar = New("Frame", {
				Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(34, 8),
				BackgroundColor3 = accent, BorderSizePixel = 0, Parent = btn,
			})
			round(bar, 99)
			local bar2 = New("Frame", {
				Position = UDim2.fromOffset(10, 24), Size = UDim2.fromOffset(58, 5),
				BackgroundColor3 = off, BorderSizePixel = 0, Parent = btn,
			})
			round(bar2, 99)
			local dot = New("Frame", {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 9),
				Size = UDim2.fromOffset(12, 12), BackgroundColor3 = accent2, BorderSizePixel = 0, Parent = btn,
			})
			round(dot, 99)
			New("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 40),
				Size = UDim2.new(1, -38, 0, 20), Text = name, TextSize = 12, Font = FONT_B,
				TextColor3 = text, TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0, Parent = btn,
			})
			local badge = New("Frame", {
				AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -8),
				Size = UDim2.fromOffset(16, 16), BackgroundColor3 = accent,
				BackgroundTransparency = 1, BorderSizePixel = 0, Parent = btn,
			})
			round(badge, 99)
			local tick = New("TextLabel", {
				BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "✓",
				TextSize = 11, Font = FONT_B, TextColor3 = onAcc, TextTransparency = 1,
				BorderSizePixel = 0, Parent = badge,
			})
			local t = {
				btn = btn, stroke = stroke, badge = badge, tick = tick,
				name = name, accent = accent, border = border,
			}
			tiles[#tiles + 1] = t
			paint(t, false)
			Library:Connect(btn.Activated, function() c:Set(name) end)
		end
	end

	function c:Get() return current end
	function c:Set(name, silent)
		if not Library.Themes[name] then return end
		current = name
		for _, t in ipairs(tiles) do paint(t, true) end
		if not silent then
			Library:SetTheme(name)
			fire(cfg.Callback, name)
		end
	end
	function c:Refresh()
		current = Library.ThemeName or current
		build()
	end
	function c:SetVisible(v) card.Visible = v and true or false end
	function c:Destroy() card:Destroy() end
	build()
	return c
end

------------------------------------------------------------------
-- Component: Actions (several pill buttons in one wrapping card)
------------------------------------------------------------------
function Methods:AddActions(cfg)
	cfg = cfg or {}
	local card = newCard(self)
	card.Name = "Actions"
	local n = 0
	if cfg.Name and cfg.Name ~= "" then
		n = n + 1
		label(card, cfg.Name, 14, "Text", FONT, {
			Size = UDim2.new(1, 0, 0, 18), LayoutOrder = n, TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	if cfg.Description and cfg.Description ~= "" then
		n = n + 1
		label(card, cfg.Description, 12, "Muted", FONT_R, {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = n,
		})
	end
	n = n + 1
	local wrap = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = n, Parent = card,
	})
	New("UIListLayout", {
		Padding = UDim.new(0, 8), FillDirection = Enum.FillDirection.Horizontal,
		Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder, Parent = wrap,
	})
	local buttons = {}
	for i, b in ipairs(cfg.Buttons or {}) do
		local bg, fg = "Accent", "OnAccent"
		if b.Style == "Soft" then bg, fg = "Input", "Accent"
		elseif b.Style == "Danger" then bg, fg = "Bad", "OnAccent" end
		local btn = New("TextButton", {
			Size = UDim2.new(0, 0, 0, 32), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0,
			Text = b.Text or "按钮", TextSize = 13, Font = FONT_B, AutoButtonColor = false,
			LayoutOrder = i, Parent = wrap,
		})
		round(btn, 10)
		pad(btn, 16, 0, 16, 0)
		Library:Bind(btn, "BackgroundColor3", bg)
		Library:Bind(btn, "TextColor3", fg)
		Library:Connect(btn.MouseButton1Down, function() tween(btn, 0.1, {BackgroundTransparency = 0.3}) end)
		Library:Connect(btn.MouseButton1Up, function() tween(btn, 0.25, {BackgroundTransparency = 0}) end)
		Library:Connect(btn.MouseLeave, function() tween(btn, 0.25, {BackgroundTransparency = 0}) end)
		Library:Connect(btn.Activated, function() fire(b.Callback) end)
		buttons[b.Id or i] = btn
	end
	local c = {Frame = card}
	function c:SetText(id, t) if buttons[id] then buttons[id].Text = tostring(t) end end
	function c:SetVisible(v) card.Visible = v and true or false end
	function c:Destroy() card:Destroy() end
	return c
end

------------------------------------------------------------------
-- Built-in settings tab
------------------------------------------------------------------
function Library:BuildSettings(Window, opts)
	opts = opts or {}
	local tab = Window:AddTab({
		Name = opts.Name or "设置",
		Description = opts.Description or "外观、界面与配置",
	})
	local baseW, baseH = Window.PrefW or 720, Window.PrefH or 460

	local grid, picker, lockToggle, sizeSlider, speedSlider, autoToggle
	local nameBox, codeBox, dd, sizeStatus, screenLbl

	local function sizePct()
		local p = (Window.PrefW or baseW) / baseW * 100
		return clamp(floor(p / 5 + 0.5) * 5, 70, 130)
	end

	local function syncAll()
		if grid then grid:Set(Library.ThemeName, true) end
		if speedSlider then speedSlider:Set(Library.AnimSpeed or 1, true) end
		if lockToggle then lockToggle:Set(Window.Locked and true or false, true) end
		if sizeSlider then sizeSlider:Set(sizePct(), true) end
		if picker and typeof(Library.AccentOverride) == "Color3" then
			picker:Set(Library.AccentOverride, true)
		end
	end

	local function applySize(pct)
		Window.PrefW = floor(baseW * pct / 100 + 0.5)
		Window.PrefH = floor(baseH * pct / 100 + 0.5)
		pcall(Window.Refit, Window, true)
		Library:_dirty()
	end

	------------------------------------------------ 外观
	tab:AddSection("外观")
	grid = tab:AddThemeGrid({Name = "主题"})
	picker = tab:AddColorPicker({
		Name = "强调色", Description = "覆盖当前主题的强调色",
		Default = typeof(Library.AccentOverride) == "Color3" and Library.AccentOverride or tok("Accent"),
		Callback = function(col) Library:SetAccent(col) end,
	})
	tab:AddButton({
		Name = "恢复主题强调色", ButtonText = "恢复", Style = "Soft",
		Callback = function()
			Library:SetAccent(nil)
			task.delay(0.6, function() if picker.Frame.Parent then picker:Set(tok("Accent"), true) end end)
		end,
	})

	------------------------------------------------ 界面
	tab:AddSection("界面")
	lockToggle = tab:AddToggle({
		Name = "锁定窗口", Description = "锁定后不能拖动与缩放",
		Default = Window.Locked and true or false,
		Callback = function(v) Window:SetLocked(v) end,
	})
	local sizeToken = 0
	sizeSlider = tab:AddSlider({
		Name = "界面大小", Min = 70, Max = 130, Increment = 5, Suffix = "%", Default = sizePct(),
		Callback = function(v)
			sizeToken = sizeToken + 1
			local my = sizeToken
			task.delay(0.12, function()
				if my == sizeToken then applySize(v) end
			end)
		end,
	})
	tab:AddButton({
		Name = "自动适配屏幕", Description = "回到默认比例,并按当前屏幕重新计算",
		ButtonText = "适配", Style = "Soft",
		Callback = function()
			sizeSlider:Set(100, true)
			applySize(100)
			toast("已适配", "窗口尺寸已按当前屏幕重新计算", "Success")
		end,
	})
	sizeStatus = tab:AddStatus({Name = "窗口尺寸", Text = "…", Status = "Info"})
	screenLbl = tab:AddLabel({Text = "屏幕 …"})
	speedSlider = tab:AddSlider({
		Name = "动画速度", Min = 0.4, Max = 2, Increment = 0.05, Suffix = "x",
		Default = Library.AnimSpeed or 1,
		Callback = function(v)
			Library.AnimSpeed = v
			Library:_dirty()
		end,
	})

	------------------------------------------------ 配置
	tab:AddSection("配置")
	nameBox = tab:AddTextbox({
		Name = "配置名称", Description = "保存或载入时使用", Default = "default",
		Placeholder = "名称", Width = 130, MaxLength = 24,
	})
	dd = tab:AddDropdown({
		Name = "已保存配置", Options = {}, Placeholder = "暂无",
		Callback = function(v) if v then nameBox:Set(v, true) end end,
	})

	local function refreshList(sel)
		local ok, names = pcall(Library.ListConfigs, Library)
		if not ok or type(names) ~= "table" then names = {} end
		dd:Refresh(names, false)
		if sel then dd:Set(sel, true) end
	end

	local function doSave()
		local n = cleanName(nameBox:Get())
		if n == "" then return toast("保存失败", "请先输入配置名称", "Danger") end
		local ok, err = okOf(pcall(Library.SaveConfig, Library, n))
		if ok then
			toast("已保存", "配置「" .. n .. "」", "Success")
			refreshList(n)
		else
			toast("保存失败", err or "", "Danger")
		end
	end
	local function doLoad()
		local n = cleanName(nameBox:Get())
		if n == "" then return toast("载入失败", "请先选择或输入配置名称", "Danger") end
		local ok, err = okOf(pcall(Library.LoadConfig, Library, n))
		if ok then
			syncAll()
			toast("已载入", "配置「" .. n .. "」", "Success")
		else
			toast("载入失败", err or "找不到该配置", "Danger")
		end
	end
	local function doDelete()
		local n = cleanName(nameBox:Get())
		if n == "" then return end
		local ok, err = okOf(pcall(Library.DeleteConfig, Library, n))
		if ok then
			toast("已删除", "配置「" .. n .. "」", "Warning")
			refreshList()
		else
			toast("删除失败", err or "", "Danger")
		end
	end
	tab:AddActions({
		Name = "配置管理",
		Buttons = {
			{Text = "保存", Callback = doSave},
			{Text = "载入", Style = "Soft", Callback = doLoad},
			{Text = "刷新列表", Style = "Soft", Callback = function() refreshList() toast("已刷新", "", "Info") end},
			{Text = "删除", Style = "Danger", Callback = doDelete},
		},
	})

	local clipSet = setclipboard or toclipboard or (syn and syn.write_clipboard)
	local clipGet = getclipboard or fromclipboard
	codeBox = tab:AddTextbox({
		Name = "配置代码", Description = "导出会写到这里,导入从这里读取",
		Placeholder = "粘贴配置代码", Width = 150,
	})
	local function importFrom(str)
		str = tostring(str or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if str == "" then return toast("导入失败", "配置代码是空的", "Danger") end
		local ok, err = okOf(pcall(Library.ImportString, Library, str))
		if ok then
			syncAll()
			toast("已导入", "配置已应用", "Success")
		else
			toast("导入失败", err or "格式不正确", "Danger")
		end
	end
	local ioButtons = {
		{Text = "导出", Callback = function()
			local ok, str = pcall(Library.ExportString, Library)
			if not ok or type(str) ~= "string" then
				return toast("导出失败", tostring(str), "Danger")
			end
			codeBox:Set(str, true)
			if clipSet and pcall(clipSet, str) then
				toast("已复制", "配置代码已放进剪贴板(" .. #str .. " 字符)", "Success")
			else
				toast("已生成", "没有剪贴板接口,请从「配置代码」框里长按复制", "Info")
			end
		end},
		{Text = "从代码导入", Style = "Soft", Callback = function() importFrom(codeBox:Get()) end},
	}
	if clipGet then
		ioButtons[#ioButtons + 1] = {Text = "从剪贴板导入", Style = "Soft", Callback = function()
			local ok, str = pcall(clipGet)
			if ok and type(str) == "string" then importFrom(str)
			else toast("导入失败", "读取剪贴板失败", "Danger") end
		end}
	end
	tab:AddActions({Name = "导入 / 导出", Buttons = ioButtons})

	autoToggle = tab:AddToggle({
		Name = "自动保存", Description = "改动后自动写入名为 autosave 的配置",
		Default = Library.AutoSaveName ~= nil,
		Callback = function(v) Library:SetAutoSave(v and "autosave" or nil) end,
	})

	------------------------------------------------ 高级
	tab:AddSection("高级")
	tab:AddButton({
		Name = "恢复默认外观", Description = "主题、强调色、动画速度、界面大小",
		ButtonText = "恢复", Style = "Soft",
		Callback = function()
			Library:SetTheme("Graphite")
			Library:SetAccent(nil)
			Library.AnimSpeed = 1
			sizeSlider:Set(100, true)
			applySize(100)
			syncAll()
			task.delay(0.6, function() if picker.Frame.Parent then picker:Set(tok("Accent"), true) end end)
			toast("已恢复", "外观已回到默认", "Success")
		end,
	})
	local armed = false
	tab:AddButton({
		Name = "关闭界面", Description = "需要在 3 秒内点两次确认",
		ButtonText = "关闭", Style = "Danger",
		Callback = function()
			if not armed then
				armed = true
				toast("再点一次确认", "3 秒内再次点击才会关闭", "Warning")
				task.delay(3, function() armed = false end)
			else
				Window:Destroy()
			end
		end,
	})
	tab:AddParagraph({
		Title = "Aurora UI v" .. tostring(Library.Version),
		Content = "配置文件保存在 AuroraUI/configs 目录。主题、强调色、动画速度和窗口位置、大小都会随配置一起保存。",
	})

	------------------------------------------------ 状态轮询(0.5s)
	local acc, lastSize, lastScreen = 0, "", ""
	Library:Connect(RunService.Heartbeat, function(dt)
		acc = acc + dt
		if acc < 0.5 then return end
		acc = 0
		if not (Window.Shell and Window.Shell.Parent) then return end
		local locked = Window.Locked and true or false
		if lockToggle:Get() ~= locked then lockToggle:Set(locked, true) end
		local s = string.format("%d×%d", floor(Window.Width or 0), floor(Window.Height or 0))
		if s ~= lastSize then lastSize = s; sizeStatus:Set(s, "Info") end
		local ok, a, b = pcall(Library.Viewport)
		if ok then
			local vx, vy = a, b
			if typeof(a) == "Vector2" then vx, vy = a.X, a.Y end
			if type(vx) == "number" and type(vy) == "number" then
				local t = string.format("屏幕 %d×%d · 触控 %s", floor(vx), floor(vy), Library.IsTouch and "是" or "否")
				if t ~= lastScreen then lastScreen = t; screenLbl:Set(t) end
			end
		end
	end)

	refreshList()
	syncAll()
	return {
		Tab = tab, Theme = grid, Lock = lockToggle, Scale = sizeSlider,
		Speed = speedSlider, AutoSave = autoToggle, Sync = syncAll,
	}
end

end -- Part 4 helpers

local function okOf(ok, a, b)
	if not ok then return false, tostring(a) end
	if a == false then return false, tostring(b or "失败") end
	return true
end

do
	local prev = Library.CreateWindow
	Library.CreateWindow = function(self, cfg)
		local w = prev(self, cfg)
		if w then
			task.spawn(function()
				local t = 0
				while t < 10 and not (w.Shell and w.Shell.Parent) do t = t + task.wait() end
				local gui = w.Shell and w.Shell:FindFirstAncestorWhichIsA("ScreenGui")
				if not gui then return end
				local function mute(l)
					if not l:IsA("TextLabel") then return end
					local function chk()
						if l.Text:find("已关闭", 1, true) then
							l.TextTransparency = 1
							l.TextStrokeTransparency = 1
						end
					end
					chk()
					l:GetPropertyChangedSignal("Text"):Connect(chk)
					l:GetPropertyChangedSignal("TextTransparency"):Connect(chk)
				end
				for _, d in ipairs(gui:GetDescendants()) do mute(d) end
				gui.DescendantAdded:Connect(mute)
			end)
		end
		return w
	end
end

-- ============ PART 6 : CHAT v2（含管理员） ============
do
	local Players = game:GetService("Players")
	local HttpService = game:GetService("HttpService")
	local TeleportService = game:GetService("TeleportService")
	local MarketplaceService = game:GetService("MarketplaceService")
	local LP = Players.LocalPlayer
	local REQ = (syn and syn.request) or (http and http.request) or http_request or request

	local C = {
		bg = Color3.fromRGB(15, 15, 23), side = Color3.fromRGB(19, 19, 29), card = Color3.fromRGB(26, 26, 38),
		line = Color3.fromRGB(38, 38, 56), text = Color3.fromRGB(240, 240, 248), sub = Color3.fromRGB(150, 152, 172),
		mut = Color3.fromRGB(100, 102, 124), acc = Color3.fromRGB(118, 112, 255), acc2 = Color3.fromRGB(176, 106, 255),
		good = Color3.fromRGB(92, 214, 160), warn = Color3.fromRGB(245, 185, 90), bad = Color3.fromRGB(245, 100, 115),
		btn = Color3.fromRGB(40, 40, 62),
	}
	local F, FB = Enum.Font.GothamBold, Enum.Font.GothamBold
	local ERR = {
		muted = "你已被禁言", banned = "你已被封禁", allmuted = "全体禁言中", dmuted = "你已被禁止私聊",
		rate = "操作太快了", notfriend = "对方还不是你的好友", nouser2 = "对方还没使用过聊天",
		claimed = "聊天身份被占用", perm = "没有权限", full = "数量已满", norq = "请求已失效",
		hub = "Hub 连接失败", nouser = "未注册，请重试", bad = "参数错误",
	}
	local function errText(e) return ERR[e] or ("失败：" .. tostring(e)) end
	local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
	local function short(t, n)
		n = n or 18
		local l = utf8.len(t)
		if l and l > n then return t:sub(1, utf8.offset(t, n + 1) - 1) .. "…" end
		return t
	end

	local function new(cls, props, parent)
		local o = Instance.new(cls)
		for k, v in pairs(props) do o[k] = v end
		o.Parent = parent
		return o
	end
	local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
	local function lbl(parent, text, size, color, font, props)
		local p = { BackgroundTransparency = 1, Text = text, TextSize = size, TextColor3 = color, Font = font or F,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, size + 4) }
		if props then for k, v in pairs(props) do p[k] = v end end
		return new("TextLabel", p, parent)
	end
	local function btn(parent, text, color, props)
		local p = { Text = text, Font = FB, TextSize = 12, TextColor3 = C.text, BackgroundColor3 = color, BorderSizePixel = 0 }
		if props then for k, v in pairs(props) do p[k] = v end end
		local b = new("TextButton", p, parent)
		corner(b, 7)
		return b
	end
	local function tagPill(parent, role, order, big)
		local p = new("Frame", { BackgroundColor3 = role == "o" and C.warn or C.acc2, BorderSizePixel = 0,
			Size = UDim2.new(0, 0, 0, big and 16 or 13), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order or 0 }, parent)
		corner(p, 4)
		new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, p)
		new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
			Text = "管理员", TextSize = big and 11 or 10, Font = FB, TextColor3 = Color3.fromRGB(22, 16, 32) }, p)
		return p
	end

	local function rf(p)
		local ok, r = pcall(function() if isfile and isfile(p) then return readfile(p) end end)
		return ok and r or nil
	end
	local function wf(p, s) pcall(function() if writefile then writefile(p, s) end end) end
	local function post(base, path, body)
		if not REQ then return nil end
		local ok, r = pcall(REQ, { Url = base .. path, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = HttpService:JSONEncode(body) })
		if not ok or type(r) ~= "table" or not r.Body then return nil end
		local ok2, d = pcall(HttpService.JSONDecode, HttpService, r.Body)
		if ok2 and type(d) == "table" then return d end
		return nil
	end
	local function toSet(arr) local s = {} for _, v in ipairs(arr or {}) do s[tostring(v)] = true end return s end

	function Library.AddChatTab(a, b, c)
		local Window, cfg = a, b
		if a == Library then Window, cfg = b, c end
		cfg = cfg or {}
		local function cu(s) return (tostring(s or ""):gsub("/+$", "")) end
		local U = { w = cu(cfg.World or cfg.Url), h = cu(cfg.Hub or cfg.Url), d = cu(cfg.DM or cfg.Url) }
		assert(U.w ~= "" and U.h ~= "" and U.d ~= "", "AddChatTab: 需要 World / Hub / DM 地址")
		local H = cfg.Height or 330

		local S = {
			uid = tostring(LP.UserId), role = "", me = { pm = false, dm = false, ban = false }, all = false, ow = "",
			adSet = {}, pmSet = {}, dmSet = {}, banSet = {}, fr = {}, frMap = {}, rq = {}, rqSet = {}, sent = {},
			cur = "world", read = {}, badge = -1, sideOpen = cfg.SideOpen == true,
			w = { msgs = {}, since = 0 }, d = { msgs = {}, since = {} },
		}
		local TOKF = "aurora_chat_" .. S.uid .. ".tok"
		local READF = "aurora_chat_" .. S.uid .. ".read"
		local tok = rf(TOKF)
		if tok then tok = tok:gsub("%s+", "") end
		if not tok or #tok ~= 32 or not tok:match("^[0-9a-f]+$") then
			tok = HttpService:GenerateGUID(false):gsub("%-", ""):lower()
			wf(TOKF, tok)
		end
		S.tok = tok
		S.key = cfg.OwnerKey or rf("aurora_chat_owner.key")
		if S.key then S.key = S.key:gsub("%s+", "") end
		if S.key == "" then S.key = nil end
		local raw = rf(READF)
		if raw then
			local ok, t = pcall(HttpService.JSONDecode, HttpService, raw)
			if ok and type(t) == "table" then S.read = t end
		end

		local UI = { rows = {} }
		local go, renderChannel, renderSide, renderReq, updateHeader, updateInput, updateBadge, refreshAll
		local markRead, openCard, closeCard, openProfile, openMsgMenu
		local layoutChat, layoutChatHeader, setSideOpen

		local function toast(msg)
			pcall(function() Library:Notify({ Title = "聊天", Content = msg, Text = msg, Description = msg, Duration = 3 }) end)
		end
		local function shown()
			local o = UI.root
			if not o or not o.Parent then return false end
			while o do
				if o:IsA("GuiObject") and not o.Visible then return false end
				if o:IsA("ScreenGui") then return o.Enabled end
				o = o.Parent
			end
			return true
		end
		local function roleOfUid(u)
			if u ~= "" and u == S.ow then return "o" end
			if S.adSet[u] then return "a" end
			return ""
		end

		-- ============ 网络 ============
		local function register()
			if S.regBusy then return false end
			S.regBusy = true
			local d = post(U.h, "/hub/register", { uid = S.uid, tok = S.tok, name = LP.Name, dn = LP.DisplayName, key = S.key })
			S.regBusy = false
			if d and d.ok then
				S.claimed = false
				if d.role then S.role = d.role end
				if d.keyBad and not S.keyWarned then S.keyWarned = true; toast("管理员密钥无效（和 Render 的 ADMIN_KEY 不一致）") end
				return true
			end
			if d and d.err == "claimed" then S.claimed = true end
			return false
		end
		local function call(base, path, body)
			body = body or {}
			body.uid = S.uid; body.tok = S.tok
			local d = post(base, path, body)
			if d and d.ok == false and d.err == "nouser" and register() then
				d = post(base, path, body)
			end
			return d
		end

		-- ============ 消息存取 ============
		local function chanMsgs(key)
			if key == "world" then return S.w.msgs end
			S.d.msgs[key] = S.d.msgs[key] or {}
			return S.d.msgs[key]
		end
		local function readKey(key) return key == "world" and "w" or ("d" .. key) end
		local function lastId(key) local t = chanMsgs(key); local m = t[#t]; return m and m.id or 0 end
		local function unread(key)
			local n, r = 0, S.read[readKey(key)] or 0
			for _, m in ipairs(chanMsgs(key)) do if m.id > r and m.u ~= S.uid then n += 1 end end
			return n
		end
		function markRead()
			local key = S.cur
			if key == "req" or not shown() then return end
			local k, id = readKey(key), lastId(key)
			if (S.read[k] or 0) < id then S.read[k] = id; S.dirty = true end
		end
		local function blockedReason(key)
			if S.me.ban then return "你已被封禁，无法发言" end
			if key == "world" then
				if S.me.pm then return "你已被禁言" end
				if S.all and S.role == "" then return "全体禁言中" end
			elseif S.me.dm then
				return "你已被禁止私聊"
			end
		end

		-- 长按（仅最大管理员的菜单用）
		local function attachLP(obj, fn)
			local cur
			obj.InputBegan:Connect(function(i)
				if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
				local mark, p0 = {}, Vector2.new(i.Position.X, i.Position.Y)
				cur = mark
				task.delay(0.5, function()
					if cur == mark then
						cur = nil
						if os.clock() - (S.lpAt or 0) > 0.8 then S.lpAt = os.clock(); fn() end
					end
				end)
				i.Changed:Connect(function()
					if cur ~= mark then return end
					if i.UserInputState == Enum.UserInputState.End
						or (Vector2.new(i.Position.X, i.Position.Y) - p0).Magnitude > 12 then cur = nil end
				end)
			end)
		end

		local function mkRow(m)
			local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = m.id })
			local av = new("ImageButton", { BackgroundColor3 = C.card, Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(0, 1), AutoButtonColor = false,
				Image = "rbxthumb://type=AvatarHeadShot&id=" .. m.u .. "&w=150&h=150" }, row)
			corner(av, 17)
			av.Activated:Connect(function() openProfile({ u = tostring(m.u), n = m.n, d = m.d }) end)
local mine = tostring(m.u) == S.uid
if mine then av.AnchorPoint = Vector2.new(1, 0); av.Position = UDim2.new(1, 0, 0, 1) end
			local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(mine and 0 or 40, 0), Size = UDim2.new(1, -40, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, row)
			new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }, body)
			local role = (m.r and m.r ~= "") and m.r or roleOfUid(tostring(m.u))
			local nl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1 }, body)
			new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = mine and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left }, nl)
			if role ~= "" then tagPill(nl, role, mine and 3 or 1) end
			local nc = (m.u == S.uid and C.acc) or (role == "o" and C.warn) or (role == "a" and C.acc2) or C.text
			new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = m.d or m.n, TextSize = 13, Font = FB, TextColor3 = nc, LayoutOrder = 2 }, nl)
			new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = os.date("%H:%M", m.ts or 0), TextSize = 10, Font = F, TextColor3 = C.mut, LayoutOrder = mine and 1 or 3 }, nl)
			local content
			if m.k == "i" then
				content = new("Frame", { BackgroundColor3 = C.card, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2 }, body)
				corner(content, 8)
				new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, content)
				new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, content)
				lbl(content, "服务器邀请", 11, C.acc2, FB, { LayoutOrder = 1 })
				lbl(content, m.t, 13, C.text, F, { LayoutOrder = 2, TextWrapped = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
				local j = btn(content, "加入", C.acc, { Size = UDim2.new(0, 70, 0, 24), LayoutOrder = 3 })
				j.Activated:Connect(function()
					local pid = tonumber(m.p)
					if not pid then return end
					if tostring(game.JobId) == tostring(m.j) then toast("你已经在这个服务器里了") return end
					toast("正在传送…")
					pcall(function() TeleportService:TeleportToPlaceInstance(pid, tostring(m.j), LP) end)
				end)
			else
				content = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
					Text = m.t, TextSize = 13, Font = F, TextColor3 = C.text, TextXAlignment = mine and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2 }, body)
			end
			local key = S.cur
			local function menu() if S.role == "o" then openMsgMenu(m, key) end end
			attachLP(row, menu); attachLP(content, menu)
			return row
		end
		local function appendRow(m)
			if UI.rows[m.id] or not UI.list then return end
			local r = mkRow(m)
			r.Parent = UI.list
			UI.rows[m.id] = r
		end
		local function ingest(key, m)
			local t = chanMsgs(key)
			local last = t[#t]
			if last and m.id <= last.id then return false end
			t[#t + 1] = m
			if #t > 50 then
				local o = table.remove(t, 1)
				if S.cur == key and UI.rows[o.id] then UI.rows[o.id]:Destroy(); UI.rows[o.id] = nil end
			end
			if S.cur == key then appendRow(m) end
			return true
		end
		local function dropMsg(key, id)
			local t = chanMsgs(key)
			for i = #t, 1, -1 do
				if t[i].id == id then table.remove(t, i) break end
			end
			if S.cur == key and UI.rows[id] then UI.rows[id]:Destroy(); UI.rows[id] = nil end
		end
		function renderChannel()
			for _, r in pairs(UI.rows) do r:Destroy() end
			UI.rows = {}
			if S.cur == "req" then renderReq() return end
			UI.stick = true
			for _, m in ipairs(chanMsgs(S.cur)) do appendRow(m) end
		end

		-- ============ 轮询 ============
		local function afterPoll() markRead(); updateBadge(); renderSide() end

		local function pollHub()
			local d = call(U.h, "/hub/poll")
			if not d then S.off = true; updateHeader() return end
			S.off = false
			if not d.ok then
				S.claimed = d.err == "claimed"
				updateHeader()
				return
			end
			S.claimed = false
			S.me = d.me or S.me
			S.role = S.me.role or ""
			S.all = d.all and true or false
			S.ow = tostring(d.ow or "")
			S.adSet = toSet(d.ad)
			local L = d.lists or {}
			S.pmSet, S.dmSet, S.banSet = toSet(L.pm), toSet(L.dm), toSet(L.ban)
			local oldRq = #S.rq
			S.fr = d.fr or {}; S.frMap = {}
			for _, f in ipairs(S.fr) do S.frMap[f.u] = f; S.sent[f.u] = nil end
			S.rq = d.rq or {}; S.rqSet = {}
			for _, q in ipairs(S.rq) do S.rqSet[q.u] = q end
			if S.hubLoaded and #S.rq > oldRq then toast("收到新的好友请求") end
			S.hubLoaded = true
			if S.cur ~= "world" and S.cur ~= "req" and not S.frMap[S.cur] then go("world") end
			refreshAll()
		end

		local function pollWorld()
			if S.busyW then return end
			S.busyW = true
			local d = call(U.w, "/pub/poll", { since = S.w.since })
			S.busyW = false
			if not d or not d.ok then return end
			if S.w.boot and S.w.boot ~= d.boot then
				S.w.boot = d.boot; S.w.msgs = {}; S.w.since = 0; S.read.w = 0
				if S.cur == "world" then renderChannel() end
				return
			end
			S.w.boot = d.boot
			if S.read._bw ~= d.boot then S.read._bw = d.boot; S.read.w = 0; S.dirty = true end
			for _, m in ipairs(d.m or {}) do
				ingest("world", m)
				if m.id > S.w.since then S.w.since = m.id end
			end
			for _, id in ipairs(d.rc or {}) do dropMsg("world", id) end
		end

		local function pollDM()
			if S.busyD or #S.fr == 0 then return end
			S.busyD = true
			local d = call(U.d, "/dm/poll", { since = S.d.since })
			S.busyD = false
			if not d or not d.ok then return end
			if S.d.boot and S.d.boot ~= d.boot then
				S.d.boot = d.boot; S.d.msgs = {}; S.d.since = {}; S.d.loaded = false
				for k in pairs(S.read) do if k:sub(1, 1) == "d" then S.read[k] = nil end end
				if S.cur ~= "world" and S.cur ~= "req" then renderChannel() end
				return
			end
			S.d.boot = d.boot
			if S.read._bd ~= d.boot then
				S.read._bd = d.boot
				for k in pairs(S.read) do if k:sub(1, 1) == "d" then S.read[k] = nil end end
				S.dirty = true
			end
			for peer, arr in pairs(d.m or {}) do
				for _, m in ipairs(arr) do
					if ingest(peer, m) and m.u ~= S.uid and S.d.loaded and not (S.cur == peer and shown()) then
						local f = S.frMap[peer]
						toast((f and f.d or "好友") .. "：" .. (m.k == "i" and "[服务器邀请]" or short(m.t, 16)))
					end
					if m.id > (S.d.since[peer] or 0) then S.d.since[peer] = m.id end
				end
			end
			for peer, ids in pairs(d.rc or {}) do
				for _, id in ipairs(ids) do dropMsg(peer, id) end
			end
			S.d.loaded = true
		end

		-- ============ 动作 ============
		local function sendText(text, extra)
			local key = S.cur
			if key == "req" then return end
			text = text:gsub("^%s+", ""):gsub("%s+$", "")
			if text == "" and not extra then return end
			local why = blockedReason(key)
			if why then toast(why) return end
			local n = utf8.len(text) or #text
			if n > 200 then text = text:sub(1, (utf8.offset(text, 201) or 201) - 1) end
			task.spawn(function()
				local d
				if key == "world" then
					d = call(U.w, "/pub/send", { t = text })
				else
					local body = { to = key, t = text }
					if extra then for k, v in pairs(extra) do body[k] = v end end
					d = call(U.d, "/dm/send", body)
				end
				if not d then toast("发送失败：连不上服务器") return end
				if not d.ok then if d.err ~= "empty" then toast(errText(d.err)) end return end
				if key == "world" then pollWorld() else pollDM() end
				afterPoll()
			end)
		end
		local function sendInvite()
			task.spawn(function()
				local name = "游戏"
				pcall(function() name = MarketplaceService:GetProductInfo(game.PlaceId).Name end)
				sendText(name, { k = "i", p = tostring(game.PlaceId), j = tostring(game.JobId) })
			end)
		end
		local ACT = { pm = { "pmSet", true }, upm = { "pmSet", false }, dm = { "dmSet", true }, udm = { "dmSet", false }, ban = { "banSet", true }, uban = { "banSet", false } }
		local function modAct(act, to)
			closeCard()
			task.spawn(function()
				local d = call(U.h, "/hub/mod", { act = act, to = to })
				if not d then toast("操作失败：连不上服务器") return end
				if not d.ok then toast(errText(d.err)) return end
				local m = ACT[act]
				if m then S[m[1]][to] = m[2] or nil end
				if act == "adm" then S.adSet[to] = true elseif act == "uadm" then S.adSet[to] = nil
				elseif act == "all" then S.all = true elseif act == "uall" then S.all = false end
				toast("已执行")
				refreshAll()
				pollHub()
			end)
		end
		local function recallMsg(key, id)
			closeCard()
			task.spawn(function()
				local d
				if key == "world" then d = call(U.w, "/pub/recall", { id = id }) else d = call(U.d, "/dm/recall", { to = key, id = id }) end
				if d and d.ok then dropMsg(key, id); toast("已撤回") else toast(d and errText(d.err) or "撤回失败") end
			end)
		end
		local function fAct(path, to, msg)
			closeCard()
			task.spawn(function()
				local d = call(U.h, path, { to = to })
				if not d then toast("操作失败：连不上服务器") return end
				if not d.ok then toast(errText(d.err)) return end
				if path == "/hub/add" then
					if d.st == "friend" then toast("已成为好友") else S.sent[to] = true; toast("好友请求已发送") end
				else
					toast(msg)
				end
				pollHub()
			end)
		end

		-- ============ 管理按钮 ============
		local function canPM(tu)
			if tu == S.uid then return false end
			local tr = roleOfUid(tu)
			if tr == "o" then return false end
			if S.role == "o" then return true end
			if S.role == "a" then return tr == "" end
			return false
		end
		local function modBtns(tu, list)
			if canPM(tu) then
				local on = S.pmSet[tu]
				list[#list + 1] = { on and "解除公共禁言" or "公共禁言", on and C.good or C.bad, function() modAct(on and "upm" or "pm", tu) end }
			end
			if S.role == "o" and tu ~= S.uid and roleOfUid(tu) ~= "o" then
				local dmOn, bOn, aOn = S.dmSet[tu], S.banSet[tu], S.adSet[tu]
				list[#list + 1] = { dmOn and "解除私聊禁言" or "私聊禁言", dmOn and C.good or C.bad, function() modAct(dmOn and "udm" or "dm", tu) end }
				list[#list + 1] = { bOn and "解除封禁" or "封禁(全部发言)", bOn and C.good or C.bad, function() modAct(bOn and "uban" or "ban", tu) end }
				list[#list + 1] = { aOn and "取消管理员" or "设为管理员", aOn and C.mut or C.acc2, function() modAct(aOn and "uadm" or "adm", tu) end }
			end
		end

		-- ============ 卡片（头像资料 / 长按菜单共用） ============
		function closeCard() if UI.ov then UI.ov:Destroy(); UI.ov = nil end end
		function openCard(spec)
			closeCard()
			local btns = spec.btns or {}
			local rows = math.ceil(#btns / 2)
			local ov = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, UI.main)
			corner(ov, 10)
			ov.Activated:Connect(closeCard)
			UI.ov = ov
			local full = 134 + rows * 30 + 8
			local card = new("ScrollingFrame", { BackgroundColor3 = C.card, BorderSizePixel = 0, Active = true, ScrollBarThickness = 2,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(236, math.min(full, H - 12)),
				CanvasSize = UDim2.fromOffset(0, full) }, ov)
			corner(card, 12)
			new("UIStroke", { Color = C.line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
			local av = new("ImageLabel", { BackgroundColor3 = C.bg, Size = UDim2.fromOffset(52, 52), Position = UDim2.new(0.5, -26, 0, 8),
				Image = "rbxthumb://type=AvatarHeadShot&id=" .. spec.u .. "&w=150&h=150" }, card)
			corner(av, 26)
			lbl(card, spec.d or spec.n or "?", 14, C.text, FB, { Position = UDim2.fromOffset(8, 64), Size = UDim2.new(1, -16, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
			lbl(card, "@" .. (spec.n or "?"), 11, C.sub, F, { Position = UDim2.fromOffset(8, 80), Size = UDim2.new(1, -16, 0, 14), TextXAlignment = Enum.TextXAlignment.Center })
			if spec.role and spec.role ~= "" then
				local hold = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 96), Size = UDim2.new(1, -16, 0, 16) }, card)
				new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center }, hold)
				tagPill(hold, spec.role, 1, true)
			end
			if spec.status and spec.status ~= "" then
				lbl(card, spec.status, 11, C.warn, F, { Position = UDim2.fromOffset(8, 114), Size = UDim2.new(1, -16, 0, 14), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd })
			end
			if rows > 0 then
				local grid = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 134), Size = UDim2.new(1, -16, 0, rows * 30) }, card)
				new("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0, 26), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
				for i, bd in ipairs(btns) do
					local b = btn(grid, bd[1], bd[2], { LayoutOrder = i, TextScaled = false })
					b.Activated:Connect(function() bd[3]() end)
				end
			end
			for _, o in ipairs(ov:GetDescendants()) do if o:IsA("GuiObject") then o.ZIndex = 21 end end
			card.ZIndex = 21
		end
		function openProfile(p)
			local u = tostring(p.u)
			local btns = {}
			if u ~= S.uid then
				if S.frMap[u] then
					btns[#btns + 1] = { "私聊", C.acc, function() go(u) end }
					btns[#btns + 1] = { "删除好友", C.bad, function() fAct("/hub/remove", u, "已删除好友") end }
				elseif S.rqSet[u] then
					btns[#btns + 1] = { "同意", C.good, function() fAct("/hub/accept", u, "已同意") end }
					btns[#btns + 1] = { "拒绝", C.bad, function() fAct("/hub/decline", u, "已拒绝") end }
				elseif S.sent[u] then
					btns[#btns + 1] = { "请求已发送", C.mut, function() end }
				else
					btns[#btns + 1] = { "加好友", C.acc, function() fAct("/hub/add", u) end }
				end
				modBtns(u, btns)
			end
			local st = {}
			if S.pmSet[u] then st[#st + 1] = "公共禁言中" end
			if S.dmSet[u] then st[#st + 1] = "私聊禁言中" end
			if S.banSet[u] then st[#st + 1] = "已封禁" end
			openCard({ u = u, n = p.n, d = p.d, role = roleOfUid(u), status = table.concat(st, " · "), btns = btns })
		end
		function openMsgMenu(m, key)
			local u = tostring(m.u)
			local btns = {
				{ "撤回消息", C.bad, function() recallMsg(key, m.id) end },
				{ "复制", C.btn, function()
					if setclipboard then pcall(setclipboard, m.t); toast("已复制") else toast("当前执行器不支持复制") end
				end },
			}
			modBtns(u, btns)
			openCard({ u = u, n = m.n, d = m.d, role = roleOfUid(u), status = "「" .. short(m.t, 18) .. "」", btns = btns })
		end

		-- ============ 侧栏 / 标题 / 输入框 ============
		layoutChatHeader = function()
			if not UI.hdr or not UI.title then return end
			local actionW = 0
			if UI.allBtn and UI.allBtn.Visible then actionW = 78 end
			if UI.invBtn and UI.invBtn.Visible then actionW = math.max(actionW, 56) end
			local reserved = (UI.sideToggle and 60 or 0) + (actionW > 0 and actionW + 8 or 0)
			UI.title.Size = UDim2.new(1, -(16 + reserved), 1, 0)
			if UI.allBtn then UI.allBtn.Position = UDim2.new(1, -60, 0.5, 0) end
			if UI.invBtn then UI.invBtn.Position = UDim2.new(1, -60, 0.5, 0) end
		end
		layoutChat = function()
			if not UI.root or not UI.main or not UI.side then return end
			local width = UI.root.AbsoluteSize.X
			if width <= 0 then width = 720 end
			local overlay = width < 560
			local sideW
			if overlay then
				sideW = math.min(220, math.max(140, width - 24))
			else
				sideW = math.min(220, math.max(176, math.floor(width * 0.28 + 0.5)))
			end
			local open = S.sideOpen == true
			UI.main.Position = UDim2.fromOffset(8, 8)
			if open and not overlay then
				UI.main.Size = UDim2.new(1, -(sideW + 24), 1, -16)
			else
				UI.main.Size = UDim2.new(1, -16, 1, -16)
			end
			UI.side.Visible = open
			UI.side.Position = UDim2.new(1, -sideW - 8, 0, 8)
			UI.side.Size = UDim2.new(0, sideW, 1, -16)
			if UI.sideMask then UI.sideMask.Visible = open and overlay end
			if UI.sideToggle then
				UI.sideToggle.Text = open and "收起频道" or "频道"
				UI.sideToggle.BackgroundColor3 = open and C.acc or C.btn
				UI.sideToggle.TextColor3 = open and Color3.new(1, 1, 1) or C.text
			end
			layoutChatHeader()
		end
		setSideOpen = function(open)
			S.sideOpen = open == true
			layoutChat()
			if S.sideOpen then renderSide() end
		end
		function updateBadge()
			local n = #S.rq
			for _, f in ipairs(S.fr) do n = n + unread(f.u) end
			if n == S.badge then return end
			S.badge = n
			local v = n > 0 and (n > 99 and "99+" or n) or nil
			local tb = UI.tab
			if tb and not pcall(tb.SetBadge, tb, v) then pcall(tb.SetBadge, tb, v and tostring(v) or "") end
		end
		function updateHeader()
			if not UI.title then return end
			local t
			if S.cur == "world" then t = "世界频道"
			elseif S.cur == "req" then t = "好友请求"
			else local f = S.frMap[S.cur]; t = f and f.d or "私聊" end
			local extra = ""
			if S.cur == "world" and S.all then extra = extra .. '  <font color="#f5b95a">全体禁言中</font>' end
			if S.claimed then extra = extra .. '  <font color="#f56473">身份被占用</font>'
			elseif S.off then extra = extra .. '  <font color="#f56473">连接中…</font>' end
			UI.title.Text = esc(t) .. extra
			UI.allBtn.Visible = S.cur == "world" and S.role ~= ""
			UI.allBtn.Text = S.all and "解除全禁" or "全体禁言"
			UI.allBtn.BackgroundColor3 = S.all and C.good or C.bad
			UI.invBtn.Visible = S.cur ~= "world" and S.cur ~= "req"
			layoutChatHeader()
		end
		function updateInput()
			if not UI.bar then return end
			local isReq = S.cur == "req"
			UI.bar.Visible = not isReq
			UI.sc.Visible = not isReq
			UI.reqSc.Visible = isReq
			local why = (not isReq) and blockedReason(S.cur) or nil
			UI.box.TextEditable = not why
			UI.box.PlaceholderText = why or "说点什么…（回车发送）"
			UI.send.BackgroundColor3 = why and C.btn or C.acc
		end
		function renderSide()
			if not UI.sideSc then return end
			local parts = { S.cur, #S.rq, unread("world") }
			for _, f in ipairs(S.fr) do parts[#parts + 1] = f.u .. (f.on and 1 or 0) .. unread(f.u) .. roleOfUid(f.u) .. f.d end
			local sg = table.concat(parts, "|")
			if sg == UI.sideSig then return end
			UI.sideSig = sg
			for _, ch in ipairs(UI.sideSc:GetChildren()) do
				if not ch:IsA("UIListLayout") then ch:Destroy() end
			end
			local order = 0
			local function item(key, text, dot, badge, redDot)
				order += 1
				local on = S.cur == key
				local b = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.btn, BackgroundTransparency = on and 0 or 1,
					BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = order }, UI.sideSc)
				corner(b, 9)
				local d = new("Frame", { BackgroundColor3 = dot, Size = UDim2.fromOffset(7, 7), Position = UDim2.new(0, 8, 0.5, -3), BorderSizePixel = 0 }, b)
				corner(d, 4)
				local has = badge and badge > 0
				new("TextLabel", { BackgroundTransparency = 1, RichText = true, Text = text, TextSize = 12, Font = FB, TextColor3 = on and C.text or C.sub,
					TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
					Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -(26 + (has and 26 or 0)), 1, 0) }, b)
				if has then
					local t = badge > 99 and "99+" or tostring(badge)
					local p = new("Frame", { BackgroundColor3 = C.bad, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(#t * 6 + 10, 16), BorderSizePixel = 0 }, b)
					corner(p, 8)
					new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = t, TextSize = 10, Font = FB, TextColor3 = Color3.new(1, 1, 1) }, p)
				elseif redDot then
					local p = new("Frame", { BackgroundColor3 = C.bad, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(8, 8), BorderSizePixel = 0 }, b)
					corner(p, 4)
				end
				b.Activated:Connect(function()
					go(key)
					if S.sideOpen and UI.root and UI.root.AbsoluteSize.X > 0 and UI.root.AbsoluteSize.X < 560 then
						setSideOpen(false)
					end
				end)
			end
			item("world", "世界频道", C.acc, 0, unread("world") > 0)
			item("req", "好友请求", C.warn, #S.rq)
			order += 1
			lbl(UI.sideSc, "好友 (" .. #S.fr .. ")", 10, C.mut, FB, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 18) })
			for _, f in ipairs(S.fr) do
				local r = roleOfUid(f.u)
				local nm = esc(f.d)
				if r ~= "" then nm = nm .. (r == "o" and ' <font color="#f5b95a">[管]</font>' or ' <font color="#b06aff">[管]</font>') end
				item(f.u, nm, f.on and C.good or C.mut, unread(f.u))
			end
			if #S.fr == 0 then
				order += 1
				lbl(UI.sideSc, "点聊天里的头像\n就能加好友", 10, C.mut, F, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 30), TextWrapped = true })
			end
		end
		function renderReq()
			if not UI.reqSc then return end
			local sg = {}
			for _, q in ipairs(S.rq) do sg[#sg + 1] = q.u end
			sg = table.concat(sg, ",")
			if sg == UI.reqSig then return end
			UI.reqSig = sg
			for _, ch in ipairs(UI.reqSc:GetChildren()) do
				if not ch:IsA("UIListLayout") then ch:Destroy() end
			end
			if #S.rq == 0 then lbl(UI.reqSc, "暂无好友请求", 12, C.mut, F, { Size = UDim2.new(1, 0, 0, 24) }) end
			for i, q in ipairs(S.rq) do
				local row = new("Frame", { BackgroundColor3 = C.card, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = i }, UI.reqSc)
				corner(row, 8)
				local av = new("ImageButton", { BackgroundColor3 = C.bg, AutoButtonColor = false, Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(30, 30),
					Image = "rbxthumb://type=AvatarHeadShot&id=" .. q.u .. "&w=150&h=150" }, row)
				corner(av, 15)
				av.Activated:Connect(function() openProfile(q) end)
				lbl(row, q.d, 13, C.text, FB, { Position = UDim2.fromOffset(44, 6), Size = UDim2.new(1, -150, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
				lbl(row, "@" .. q.n, 10, C.sub, F, { Position = UDim2.fromOffset(44, 24), Size = UDim2.new(1, -150, 0, 14), TextTruncate = Enum.TextTruncate.AtEnd })
				local ok = btn(row, "同意", C.good, { Position = UDim2.new(1, -108, 0.5, -12), Size = UDim2.fromOffset(48, 24), TextColor3 = Color3.fromRGB(16, 30, 24) })
				local no = btn(row, "拒绝", C.btn, { Position = UDim2.new(1, -56, 0.5, -12), Size = UDim2.fromOffset(48, 24) })
				ok.Activated:Connect(function() fAct("/hub/accept", q.u, "已同意") end)
				no.Activated:Connect(function() fAct("/hub/decline", q.u, "已拒绝") end)
			end
		end
		function refreshAll()
			updateHeader(); updateInput(); renderSide(); updateBadge()
			if S.cur == "req" then renderReq() end
		end
		function go(key)
			closeCard()
			S.cur = key
			UI.sideSig = nil; UI.reqSig = nil
			renderChannel()
			updateHeader(); updateInput(); markRead(); renderSide(); updateBadge()
		end

		-- ============ 构建界面 ============
		local tab = Window:AddTab({ Name = cfg.Name or "聊天", Description = "世界频道 · 好友私聊", Search = false, FullWidth = true })
		UI.tab = tab
		local function build(frame)
			local root = new("Frame", { BackgroundColor3 = C.bg, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ClipsDescendants = true }, frame)
			corner(root, 12)
			new("UIStroke", { Color = C.line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, root)
			UI.root = root
			if not REQ then
				lbl(root, "当前执行器不支持 request / http_request，聊天无法使用", 12, C.bad, FB, { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 0, 20) })
				return
			end
			local main = new("Frame", { Name = "ChatMain", BackgroundTransparency = 1, Size = UDim2.new(1, -16, 1, -16) }, root)
			UI.main = main
			local sideMask = new("TextButton", { Name = "ChatSideMask", Text = "", AutoButtonColor = false,
				BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1), ZIndex = 8, Visible = false }, root)
			corner(sideMask, 12)
			UI.sideMask = sideMask
			sideMask.Activated:Connect(function() setSideOpen(false) end)
			local side = new("Frame", { Name = "ChatSide", BackgroundColor3 = C.side, BorderSizePixel = 0,
				Position = UDim2.new(1, -208, 0, 8), Size = UDim2.new(0, 200, 1, -16), ZIndex = 10, Visible = false }, root)
			UI.side = side
			corner(side, 12)
			new("UIStroke", { Color = C.line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, side)
			local sideHdr = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 28) }, side)
			UI.sideTitle = lbl(sideHdr, "频道与好友", 12, C.text, FB, { Size = UDim2.new(1, -64, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
			UI.sideClose = btn(sideHdr, "收起", C.btn, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(52, 24), TextSize = 11 })
			UI.sideClose.Activated:Connect(function() setSideOpen(false) end)
			local ss = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(4, 36), Size = UDim2.new(1, -8, 1, -40),
				ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, side)
			new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, ss)
			UI.sideSc = ss

			local hdr = new("Frame", { Name = "ChatHeader", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 28) }, main)
			UI.hdr = hdr
			UI.title = lbl(hdr, "世界频道", 14, C.text, FB, { Size = UDim2.new(1, -76, 1, 0), RichText = true, TextTruncate = Enum.TextTruncate.AtEnd })
			UI.sideToggle = btn(hdr, "频道", C.btn, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
				Size = UDim2.fromOffset(52, 24), TextSize = 11 })
			UI.allBtn = btn(hdr, "全体禁言", C.bad, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -60, 0.5, 0), Size = UDim2.fromOffset(78, 24), Visible = false })
			UI.invBtn = btn(hdr, "邀请", C.acc, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -60, 0.5, 0), Size = UDim2.fromOffset(56, 24), Visible = false })
			UI.sideToggle.Activated:Connect(function() setSideOpen(not S.sideOpen) end)
			UI.allBtn.Activated:Connect(function() modAct(S.all and "uall" or "all", "") end)
			UI.invBtn.Activated:Connect(sendInvite)

			local sc = new("ScrollingFrame", { Name = "ChatMessages", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 38), Size = UDim2.new(1, -16, 1, -92),
				ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y }, main)
			local list = new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, sc)
			new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, sc)
			UI.sc, UI.list, UI.stick = sc, sc, true
			list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
				if UI.stick then sc.CanvasPosition = Vector2.new(0, math.max(0, list.AbsoluteContentSize.Y - sc.AbsoluteSize.Y)) end
			end)
			sc:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				UI.stick = (list.AbsoluteContentSize.Y - sc.AbsoluteSize.Y - sc.CanvasPosition.Y) < 30
			end)

			local reqSc = new("ScrollingFrame", { Name = "ChatRequests", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 38), Size = UDim2.new(1, -16, 1, -46),
				ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, main)
			new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 7) }, reqSc)
			new("UIPadding", { PaddingRight = UDim.new(0, 6) }, reqSc)
			UI.reqSc = reqSc

			local bar = new("Frame", { Name = "ChatInputBar", BackgroundTransparency = 1, Position = UDim2.new(0, 8, 1, -46), Size = UDim2.new(1, -16, 0, 38) }, main)
			UI.bar = bar
			local box = new("TextBox", { BackgroundColor3 = C.card, BorderSizePixel = 0, Size = UDim2.new(1, -68, 1, 0), Font = F, TextSize = 13, TextColor3 = C.text,
				PlaceholderColor3 = C.mut, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Text = "", PlaceholderText = "说点什么…（回车发送）" }, bar)
			corner(box, 10)
			new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, box)
			local sendB = btn(bar, "发送", C.acc, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextSize = 13 })
			UI.box, UI.send = box, sendB
			local function doSend() local t = box.Text; box.Text = ""; sendText(t) end
			box.FocusLost:Connect(function(enter) if enter then doSend() end end)
			sendB.Activated:Connect(doSend)

			Library:Connect(root:GetPropertyChangedSignal("AbsoluteSize"), layoutChat)
			layoutChat()
			go("world")

			task.spawn(function()
				while root.Parent do
					if not S.reg then S.reg = register() end
					pcall(pollHub)
					if S.dirty then S.dirty = false; wf(READF, HttpService:JSONEncode(S.read)) end
					task.wait(shown() and 2 or 5)
				end
			end)
			task.spawn(function()
				while root.Parent do
					pcall(pollWorld); pcall(afterPoll)
					task.wait(shown() and 1 or 4)
				end
			end)
			task.spawn(function()
				while root.Parent do
					pcall(pollDM); pcall(afterPoll)
					task.wait(shown() and 1.2 or 4)
				end
			end)
		end
		tab:AddCustom({ Height = H, Card = false, Build = function(frame) build(frame) end })
		return tab
	end
end

local RUN_DEMO = false

if RUN_DEMO then
	local Window = Library:CreateWindow({
		Title = "Aurora", Subtitle = "Personal workspace",
		Width = 720, Height = 460, Keybind = Enum.KeyCode.RightShift,
		Loading = true, LoadTime = 3.4,
		LoadingSteps = {"准备界面", "整理组件", "应用布局", "即将进入"},
	})

	-- 主页
	local home = Window:AddTab({Name = "主页", Description = "常用功能与通知"})
	home:AddSection("欢迎")
	home:AddParagraph({
		Title = "Aurora UI v" .. tostring(Library.Version),
		Content = "这是演示页。右上角 – 收成灵动岛,× 关闭,锁图标锁定窗口。拖动顶栏移动,右下角拖动缩放。",
	})
	home:AddButton({
		Name = "发送通知", Description = "展开时是右上角卡片,收起时是岛上 toast",
		ButtonText = "发送",
		Callback = function()
			Library:Notify({Title = "Aurora", Content = "通知系统工作正常", Type = "Success", Duration = 3})
		end,
	})
	home:AddButton({
		Name = "收起为灵动岛", ButtonText = "收起", Style = "Soft",
		Callback = function() Window:Minimize() end,
	})
	home:AddSection("示例")
	home:AddToggle({
		Name = "自动执行", Description = "演示开关与 Flag", Flag = "AutoRun", Default = false,
		Callback = function(v) print("[demo] AutoRun", v) end,
	})
	home:AddSlider({
		Name = "速度", Min = 16, Max = 100, Increment = 1, Default = 16, Flag = "Speed",
		Callback = function(v) print("[demo] Speed", v) end,
	})
	home:AddDropdown({
		Name = "目标", Options = {"最近", "最低血量", "准星最近", "随机"}, Default = "最近", Flag = "Target",
		Callback = function(v) print("[demo] Target", v) end,
	})
	home:AddParagraph({Title = "小提示", Content = "每个带 Flag 的控件都会进入配置,可以在「设置」页导入导出。"})

	-- 视觉
	local vis = Window:AddTab({Name = "视觉", Description = "颜色与显示"})
	vis:AddSection("高亮")
	vis:AddToggle({Name = "启用高亮", Flag = "EspOn", Default = true, Callback = function(v) print("[demo] ESP", v) end})
	vis:AddColorPicker({
		Name = "高亮颜色", Description = "HSV 方块、色相条与十六进制",
		Default = Color3.fromRGB(255, 120, 140), Flag = "EspColor",
		Callback = function(c) print("[demo] color", c) end,
	})
	vis:AddChips({
		Name = "显示内容", Options = {"名称", "距离", "血量", "方框", "射线"},
		Multi = true, Default = {"名称", "距离"}, Flag = "EspParts",
	})
	vis:AddSlider({Name = "透明度", Min = 0, Max = 1, Increment = 0.05, Default = 0.6, Flag = "EspAlpha"})
	vis:AddStepper({Name = "文字大小", Min = 8, Max = 28, Step = 1, Default = 14, Flag = "EspTextSize", Suffix = "px"})
	local adv = vis:AddGroup({Name = "高级选项", Open = false})
	adv:AddToggle({Name = "穿墙显示", Flag = "EspThrough", Default = false})
	adv:AddToggle({Name = "只显示敌人", Flag = "EspEnemy", Default = true})
	adv:AddDropdown({
		Name = "队伍过滤", Options = {"红队", "蓝队", "绿队", "黄队", "紫队", "橙队", "青队", "粉队", "灰队", "白队"},
		Multi = true, Flag = "EspTeams",
	})

	-- 其他
	local misc = Window:AddTab({Name = "其他", Description = "按键、输入与状态"})
	misc:AddSection("输入")
	misc:AddKeybind({Name = "快捷键(按下)", Default = "E", Flag = "KeyPress", Callback = function() print("[demo] key pressed") end})
	misc:AddKeybind({Name = "快捷键(切换)", Default = "F", Mode = "Toggle", Flag = "KeyToggle", Callback = function(v) print("[demo] toggle", v) end})
	misc:AddTextbox({Name = "备注", Placeholder = "输入文字", Flag = "Note"})
	misc:AddTextbox({Name = "数字", Numeric = true, Default = "100", Width = 100, Flag = "Number"})
	misc:AddSection("状态")
	local prog = misc:AddProgress({Name = "加载进度", Default = 0})
	local status = misc:AddStatus({Name = "服务状态", Text = "待机", Status = "Info"})
	local running = false
	misc:AddButton({
		Name = "运行进度演示", ButtonText = "开始",
		Callback = function()
			if running then return end
			running = true
			status:Set("运行中", "Warning")
			task.spawn(function()
				for i = 0, 100, 4 do
					prog:Set(i)
					task.wait(0.05)
				end
				status:Set("完成", "Good")
				Library:Notify({Title = "进度", Content = "演示已完成", Type = "Success", Duration = 2.5})
				task.wait(1.5)
				prog:Set(0)
				status:Set("待机", "Info")
				running = false
			end)
		end,
	})

	-- 设置页(主题、锁定、尺寸、动画速度、配置管理)
	local settings = Library:BuildSettings(Window)

	-- 如果以前开启过自动保存,就恢复 autosave 配置
	task.delay(0.8, function()
		local ok = okOf(pcall(Library.LoadConfig, Library, "autosave"))
		if ok then
			Library:SetAutoSave("autosave")
			settings.AutoSave:Set(true, true)
			settings.Sync()
		end
	end)
end
-- v7 mobile two-column compatibility layer.  No public component signature changes.
do
    local Methods = Library.ComponentMethods
    local function pack(...)
        return { n = select("#", ...), ... }
    end
    local unpackValues = table.unpack or unpack
    local function wrapAdd(fn)
        return function(self, cfg, ...)
            local previous = Library._currentComponent
            local routeCfg = cfg
            if type(cfg) == "string" then routeCfg = { Name = cfg, Text = cfg } end
            Library._currentComponent = routeCfg
            local result = pack(pcall(fn, self, cfg, ...))
            Library._currentComponent = previous
            if not result[1] then error(result[2], 0) end
            task.defer(function()
                for router, state in pairs(Library._columnStates or {}) do
                    if not router.Parent then
                        Library._columnStates[router] = nil
                    else
                        state.pendingLeft = 0
                        state.pendingRight = 0
                    end
                end
            end)
            return unpackValues(result, 2, result.n)
        end
    end
    for name, fn in pairs(Methods) do
        if type(fn) == "function" and string.sub(name, 1, 3) == "Add" then
            Methods[name] = wrapAdd(fn)
        end
    end
end

return Library
