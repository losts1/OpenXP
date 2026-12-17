-- More GitHub issues for 2.1.2: a pause (#224); a setting so the guide
-- never passes a quest on a guess (#225); Good Steel passed once it's grey
-- (#226).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues212b")

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

local function load(OXP, name)
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == name then OXP.Engine.Load(g.key) return g end
    end
end

local function stepWith(OXP, kind, quest)
    for p, st in ipairs(OXP.Engine.GetSteps()) do
        for _, x in ipairs(st.goals) do
            if x[1] == kind and x.quest == quest then return p, x end
        end
    end
end

print("-- #224: /oxp pause hides everything and stops automation; resume brings it back")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "WARRIOR", level = 12, map = 1436, x = 56, y = 47 })
    load(OXP, "11-17 Westfall")
    game:Advance(1)
    OXP.settings.cardShown = true
    t.ok(not OXP.Paused(), "not paused at first")
    OXP.RunCommand("pause")
    game:Advance(1)
    t.ok(OXP.Paused(), "/oxp pause: paused")
    t.ok(not OXP.Arrow.shown, "the arrow is hidden")
    t.eq(OXP.ActionButtons.count or 0, 0, "no targets list rows")
    t.ok(not OXP.Tooltips.NameplatesEnabled(), "no nameplate markers")
    t.ok(OXP.MinimapButton.button.icon:GetAlpha() < 1, "the minimap button is greyed")
    local before = OXP.Engine.GetPosition()
    t.ok(before ~= nil, "the guide is still loaded and followed")
    OXP.RunCommand("pause")
    game:Advance(1)
    t.ok(not OXP.Paused(), "/oxp pause again: resumed")
    t.ok(OXP.Arrow.shown, "the arrow is back")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

print("-- #225: with auto-skip off, a quest its giver didn't offer still waits")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "WARLOCK", level = 4 })
    load(OXP, "1-11 Elwynn Forest")
    local pos, skirmish = stepWith(OXP, "accept", 21)
    OXP.char.notOffered[21] = true
    t.eq(OXP.Engine.GoalState(pos, skirmish), "skip", "on (the default): passed")
    OXP.settings.autoSkip = false
    t.eq(OXP.Engine.GoalState(pos, skirmish), "todo", "off: the line waits")
    t.eq(OXP.char.notOffered[21], true, "and the note is kept for when it's switched on again")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

print("-- #226: Good Steel (level 7) isn't picked up at 13 and over, unless you have it")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Dwarf", class = "WARRIOR", level = 14, map = 1429, x = 42, y = 65 })
    load(OXP, "11-17 Westfall")
    local pos, steel = stepWith(OXP, "accept", 91732)
    t.ok(pos ~= nil, "the logging camp step")
    t.eq(OXP.Engine.GoalState(pos, steel), "skip", "level 14: passed")
    local cpos, mining = stepWith(OXP, "complete", 91732)
    t.eq(OXP.Engine.GoalState(cpos, mining), "skip", "its Mining Tools line too")
    game:Accept(91732, 1)
    t.eq(OXP.Engine.GoalState(cpos, mining), "todo", "taken anyway: the tools are still asked for")
    local game2, OXP2 = newGame({ faction = "Alliance", race = "Gnome", class = "MAGE", level = 11, map = 1429, x = 42, y = 65 })
    load(OXP2, "11-17 Westfall")
    local p2, s2 = stepWith(OXP2, "accept", 91732)
    t.eq(OXP2.Engine.GoalState(p2, s2), "todo", "level 11: still picked up")
    t.eq(#game.errors + #game2.errors, 0, "no Lua errors")
end

print("-- #219: The Decrepit Ferry and Return to Quinn stay on the card when you talk to their givers before handing in the quest before")
do
    local game, OXP = newGame({ faction = "Horde", race = "Scourge", class = "WARRIOR", level = 11, map = 1420, x = 43, y = 41 })
    local guide
    for _, g in ipairs(OXP.Registry.All()) do
        if g.name == "12-15 Silverpine Forest" and g.only ~= "Alliance" then guide = g break end
    end
    t.ok(guide ~= nil, "the Horde 12-15 Silverpine guide: " .. tostring(guide and guide.name))
    if guide then
        OXP.Engine.Load(guide.key)
        for _, pair in ipairs({ { 438, 437, 1952, "The Decrepit Ferry" }, { 430, 429, 1937, "Return to Quinn" } }) do
            local q, before, npc, name = pair[1], pair[2], pair[3], pair[4]
            local pos, line = stepWith(OXP, "accept", q)
            t.ok(pos ~= nil, name .. " is picked up in the guide")
            if pos then
                game:Accept(before, 1)
                game:FinishObjective(before, 1)
                OXP.Engine.GoTo(pos)
                OXP.Automation.NoteNotOffered(npc, {}, {})
                t.ok(OXP.char.notOffered[q] ~= true, name .. ": not noted while the quest before is still in your log")
                game:TurnIn(before)
                t.eq(OXP.Engine.GoalState(pos, line), "todo", name .. ": its line shows once that's handed in")
            end
        end
    end
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

print("-- #220: the item button finds the quest's item in your bags even without the quest log's item lookup")
do
    local game, OXP = newGame({ level = 20 })
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
        GetContainerItemID = function(bag, slot) return bag == 0 and slot == 1 and 6001 or nil end,
        GetContainerItemQuestInfo = function() return { isQuestItem = true, questID = 701, isActive = false } end,
    }
    GetItemSpell = function(id) return id == 6001 and "Use" or nil end
    local saved = GetQuestLogSpecialItemInfo
    GetQuestLogSpecialItemInfo = nil
    game:AddItem(6001, 1)
    game:Accept(701, 1)
    local g = { name = "20-21 Item test", group = "Test", steps = { { { "complete", quest = 701, obj = 1, text = "Kill the spirits" } } } }
    OXP.AddGuides({ file = "test", g })
    OXP.Engine.Load(g.key)
    game:Flush()
    t.eq(OXP.ActionButtons.WantedItem(), 6001, "the quest's usable item is found")
    GetQuestLogSpecialItemInfo, C_Container, GetItemSpell = saved, nil, nil
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails
