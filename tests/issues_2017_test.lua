-- GitHub issues fixed for 2.0.17: no Hearthstone to a spot just over the
-- zone border (#221: Snapjaws in Alterac, their spot in Hillsbrad); a
-- setting for the route line to the next stop only (#211).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues2017")

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

print("-- #221: among the Snapjaws in Alterac, the Hillsbrad spot is walked to, not hearthed to")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "MAGE", level = 30, map = 1416, x = 80, y = 55 })
    game.items[6948] = 1 -- a Hearthstone, ready
    local wx, wy, inst = OXP.Places.ToWorld(1424, 56.39, 50.59)
    local target = { wx = wx, wy = wy, instance = inst, map = 1424, title = "Snapjaws" }
    -- standing 300 yards from the spot, but on the Alterac map
    game:MoveToWorld(wx + 300, wy, inst)
    OXP.Travel.Reset()
    t.ok(OXP.Travel.PlanFor(target) == nil, "no travel plan: the arrow walks you there")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

print("-- #211: the route line can stop at the next stop")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "WARRIOR", level = 12, map = 1436, x = 56, y = 47 })
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == "11-17 Westfall" then OXP.Engine.Load(g.key) break end
    end
    game:Advance(1)
    OXP.settings.routeNextOnly = false
    local all = #OXP.MapDraw.WorkOutUpcoming()
    t.ok(all > 1, "off (the default): the line runs on through several stops (" .. all .. ")")
    OXP.settings.routeNextOnly = true
    local stops = OXP.MapDraw.WorkOutUpcoming()
    t.eq(#stops, 1, "on: only the next stop")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails
