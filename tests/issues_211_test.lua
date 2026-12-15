-- GitHub issues fixed for 2.1.1: the Nesingwary breadcrumbs no longer hold
-- the Stranglethorn camp up when you never took them (#222); the Highvale
-- burning in the Hinterlands is passed without Lines of Communication (#223).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues211")

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

local function load(OXP, name, only)
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == name and (not only or g.only == only) then OXP.Engine.Load(g.key) return g end
    end
end

local function stepWith(OXP, kind, quest)
    for p, st in ipairs(OXP.Engine.GetSteps()) do
        for _, x in ipairs(st.goals) do
            if x[1] == kind and x.quest == quest then return p, x, st end
        end
    end
end

print("-- #222: Nesingwary's camp without the Hemet Nesingwary and Hunting in Stranglethorn letters")
do
    local game, OXP = newGame({ faction = "Horde", race = "Troll", class = "HUNTER", level = 36 })
    load(OXP, "34-36 Stranglethorn Vale", "Horde")
    local pos, hemet, st = stepWith(OXP, "turnin", 5762)
    local _, hunting = stepWith(OXP, "turnin", 5763)
    t.ok(pos ~= nil, "the camp step")
    t.eq(OXP.Engine.GoalState(pos, hemet), "skip", "Hemet Nesingwary never taken: passed")
    t.eq(OXP.Engine.GoalState(pos, hunting), "skip", "Hunting in Stranglethorn never taken: passed")
    local miss = OXP.QuestDB.MissingQuest(st)
    t.ok(miss ~= 5762 and miss ~= 5763, "no \"you don't have it\" box for them (" .. tostring(miss) .. ")")
    game:Accept(5762, 1)
    t.eq(OXP.Engine.GoalState(pos, hemet), "todo", "carrying the letter: hand it in")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

print("-- #223: the Highvale report, notes and records only with Lines of Communication")
do
    local game, OXP = newGame({ faction = "Horde", race = "Scourge", class = "WARRIOR", level = 48 })
    load(OXP, "48-50 The Hinterlands & Blasted Lands", "Horde")
    local pos, report = stepWith(OXP, "complete", 2995)
    t.ok(pos ~= nil, "the Highvale step")
    t.eq(OXP.Engine.GoalState(pos, report), "skip", "without the quest: passed, no climb for nothing")
    game:Accept(2995, 3)
    t.eq(OXP.Engine.GoalState(pos, report), "todo", "with it: burn them")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails
