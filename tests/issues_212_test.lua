-- GitHub issues fixed for 2.1.2: a quest whose giver didn't offer it while
-- you still carried the quest before it shows again once that's handed in
-- (#227: Skirmish at Echo Ridge).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues212")

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

local function stepWith(OXP, kind, quest)
    for p, st in ipairs(OXP.Engine.GetSteps()) do
        for _, x in ipairs(st.goals) do
            if x[1] == kind and x.quest == quest then return p, x end
        end
    end
end

print("-- #227: Skirmish at Echo Ridge, talking to Marshal McBride with Investigate Echo Ridge still in the log")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "WARLOCK", level = 4 })
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == "1-11 Elwynn Forest" then OXP.Engine.Load(g.key) break end
    end
    local pos, skirmish = stepWith(OXP, "accept", 21)
    t.ok(pos ~= nil, "the Abbey step")
    game:Accept(15, 1)
    game:FinishObjective(15, 1)
    OXP.Engine.GoTo(pos)
    local noted = OXP.Automation.NoteNotOffered(197, {}, {})
    t.eq(noted, 0, "carrying Investigate Echo Ridge: Skirmish isn't noted as not offered")
    t.eq(OXP.Engine.GoalState(pos, skirmish), "todo", "and its line shows")
    -- an older save that noted it anyway: it comes back once the earlier quest is in
    OXP.char.notOffered[21] = true
    t.eq(OXP.Engine.GoalState(pos, skirmish), "skip", "noted while still blocked: passed")
    game:TurnIn(15)
    t.eq(OXP.Engine.GoalState(pos, skirmish), "todo", "Investigate Echo Ridge handed in: pick Skirmish up")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails
