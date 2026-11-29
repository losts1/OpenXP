-- The arrow: where to point, how far, and whether you're there. How it
-- looks (styles, ring, text) is Nav/ArrowView.lua's job.
--
-- It is drawn in one of two places: on its own on screen (the default, you
-- drag it where you like), or docked at the top of the guide card
-- (Settings > Arrow > "Arrow inside the guide card", setting arrowDocked;
-- the card makes the row and hands it over with Arrow.AttachDock).
local ADDON, OXP = ...

local Arrow = {}
OXP.Arrow = Arrow

local Places = OXP.Places
local HBD = Places.HBD
local L = OXP.L

local ARRIVED = 8      -- yards: "Here"
local TICK = 0.05      -- seconds between redraws while shown

local f = CreateFrame("Button", "OpenXPArrow", UIParent)
Arrow.frame = f
f:SetSize(80, 80)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
f:SetMovable(true)
f:SetClampedToScreen(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:Hide()

-- the look lives in Nav/ArrowView.lua; this file only works out where to point
local view = OXP.ArrowView.New(f)
Arrow.view = view
Arrow.ApplySizes = function() view.key = nil; view:Restyle() end

-- A companion addon (Core/API.lua) may draw its own arrow while it plans the
-- guide's step; this keeps ours down until it gives it back, whatever the
-- settings or a later guide message ask Refresh to show.
Arrow.held = false

f:SetScript("OnDragStart", function(self)
    if OXP.settings.lockFrames then return end
    self:StartMoving()
end)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    OXP.settings.arrowPos = { point, rel, x, y }
end)
local function ShowTip(self, hint)
    local t = OXP.Target.Current()
    if not t then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(t.title or L("Next stop"), 1, 1, 1, 1, true)
    if t.real and t.real ~= t and t.real.title then
        GameTooltip:AddLine(L("On the way to: ") .. t.real.title, 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine(hint, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end
f:SetScript("OnEnter", function(self) ShowTip(self, L("Drag to move. /oxp arrow hides or shows it.")) end)
f:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- The docked arrow (in the guide card): its view, made once the card hands
-- over its row (UI/Card.lua).
local dockView

--- The card gives the arrow a frame to draw on (`dial`, placed by the card)
--- and the right edge its text may run to.
function Arrow.AttachDock(dial, right)
    dockView = OXP.ArrowView.New(dial, { inline = true, right = right })
    Arrow.dockView = dockView
    dial:EnableMouse(true)
    dial:SetScript("OnEnter", function(self)
        ShowTip(self, L("Settings > Arrow and travel puts it back on its own on screen. /oxp arrow hides or shows it."))
    end)
    dial:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dockView:Set(nil)
end

--- True when the arrow lives in the guide card (it's switched on there and
--- the card can hold it).
function Arrow.Docked()
    local s = OXP.settings
    return dockView ~= nil and s ~= nil and s.arrowDocked == true
end

--- The docked arrow's row should be on the card: docked, switched on, and
--- with somewhere to point.
function Arrow.DockShown()
    return Arrow.Docked() and Arrow.shown == true and not Arrow.dockEmpty
end

--- Angle (radians, like GetPlayerFacing) and yards from the player to t.
function Arrow.Vector(t)
    local px, py, inst = Places.Player()
    if not px or inst ~= t.instance then return nil end
    local angle, dist = HBD:GetWorldVector(inst, px, py, t.wx, t.wy)
    return angle, dist
end

local elapsed = 0
local LEAVE = ARRIVED + 5 -- yards: "Here" stays until you're this far off again
local TURN = 12           -- how fast the pointer swings to a new heading (per second)
local shownAngle, wasHere, lastReal
local pi2 = math.pi * 2

-- Swing the pointer toward `want` instead of snapping (the look-ahead point
-- on a walk moves on as you go, and a snap reads as a flicker).
local function Turn(want, dt)
    if not shownAngle then shownAngle = want return want end
    local diff = (want - shownAngle + math.pi) % pi2 - math.pi
    local k = math.min(1, (dt or TICK) * TURN)
    shownAngle = (shownAngle + diff * k) % pi2
    return shownAngle
end

-- docked: the card makes room for the arrow's row only while there's
-- somewhere to point, so it's told when that changes
local function SetDockEmpty(empty)
    if Arrow.dockEmpty == empty then return end
    Arrow.dockEmpty = empty
    if OXP.Card and OXP.Card.Refresh and OXP.Card.enabled then OXP.Card.Refresh(true) end
end

local function Draw(dt)
    local active = Arrow.Docked() and dockView or view
    local t = OXP.Target.Update()
    if not t then
        active:Set(nil)
        if active == dockView then SetDockEmpty(true) end
        shownAngle, wasHere, lastReal = nil, false, nil
        return
    end
    local angle, dist = Arrow.Vector(t)
    -- "Here" is about the real spot only, never a corner of the walk on the
    -- way, so the arrow doesn't flash "Here" and turn away again
    local real = t.focus or t.real or t
    if real ~= lastReal then wasHere, lastReal = false, real end
    local realDist = dist
    if real ~= t then
        local _, d = Arrow.Vector(real)
        realDist = d
    end
    local here = realDist and realDist <= (wasHere and LEAVE or ARRIVED) or false
    wasHere = here
    local label = t.title and OXP.Text.Strip(t.title) or ""
    local state
    if t.inside then
        state = { mode = "area", distance = L("In the area"), label = label }
        shownAngle = nil
    elseif here then
        state = { mode = "here", distance = L("Here"), label = label }
        shownAngle = nil
    elseif angle then
        local facing = GetPlayerFacing and GetPlayerFacing()
        -- along a walk: what's left of it, not the straight line to its next bend
        local yards = t.left or realDist or dist
        state = { mode = "point", angle = facing and Turn(angle - facing, dt) or nil,
                  distance = Arrow.Distance(yards), yards = yards, label = label }
    else
        -- another continent and no plan to get there
        state = { mode = "lost", distance = "...", label = label }
    end
    active:Set(state)
    if active == dockView then SetDockEmpty(false) end
    Arrow.lastDistance, Arrow.lastHere = realDist or dist, here or t.inside or false
    Arrow.lastState = state
end
Arrow.Draw = OXP.Perf.Wrap("arrow", Draw)

-- the redraw tick runs on its own frame, so it keeps going while the arrow
-- is docked and its floating frame is hidden
local ticker = CreateFrame("Frame")
Arrow.ticker = ticker
ticker:Hide()
ticker:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < TICK then return end
    local spent = elapsed
    elapsed = 0
    Arrow.Draw(spent)
end)

--- "123 yd", or "112 m" with Settings > Arrow > Distance in metres (GitHub #85).
function Arrow.Distance(yards)
    if OXP.settings and OXP.settings.distanceUnit == "meters" then
        return (L("%d m")):format(math.floor(yards * 0.9144 + 0.5))
    end
    return (L("%d yd")):format(yards)
end

--- Keep the arrow down while a companion addon draws one (Core/API.lua).
function Arrow.SetHeld(held)
    held = held == true
    if Arrow.held == held then return end
    Arrow.held = held
    Arrow.Refresh()
end

function Arrow.Refresh()
    local s = OXP.settings
    -- hiding the guide card (minimap button, /oxp card) hides the arrow too
    -- a companion addon holding it down (Core/API.lua) wins over everything
    local show = not Arrow.held
        and ((s.arrowShown and s.cardShown ~= false and not OXP.Paused() and OXP.Engine.GetGuide() ~= nil) or OXP.PathHints.go ~= nil)
    local docked = Arrow.Docked()
    local was = Arrow.shown
    Arrow.shown = show and true or false
    -- switching between docked and floating: the one left behind goes blank
    if docked ~= Arrow.wasDocked then
        Arrow.wasDocked = docked
        if docked then view:Set(nil) elseif dockView then dockView:Set(nil) end
        Arrow.dockEmpty = nil
    end
    f:SetShown(show and not docked)
    ticker:SetShown(show)
    if show then
        Arrow.Draw()
    elseif docked then
        dockView:Set(nil)
    end
    if docked and was ~= Arrow.shown and OXP.Card and OXP.Card.enabled then OXP.Card.Refresh(true) end
end

function Arrow.Toggle()
    OXP.settings.arrowShown = not OXP.settings.arrowShown
    Arrow.Refresh()
end

function Arrow.ResetPosition()
    OXP.settings.arrowPos = nil
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
end

OXP.OnReady(function()
    local pos = OXP.settings.arrowPos
    if pos then
        f:ClearAllPoints()
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end
    Arrow.Refresh()
end)
for _, m in ipairs({ "GUIDE_LOADED", "ARROW_CHANGED", "SETTINGS_CHANGED" }) do
    OXP.Listen(m, function() Arrow.Refresh() end)
end

OXP.AddCommand("arrow", "hide or show the arrow", function() Arrow.Toggle() end)
