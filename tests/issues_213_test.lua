-- GitHub issues fixed for 2.1.3: no Hearthstone at Light's Hope Chapel
-- (#228: no innkeeper there on Forever); flight times shared with your
-- group and guild (#208).
local ROOT = ...
local FakeWoW = dofile(ROOT .. "/tests/lib/fakewow.lua")
local t = FakeWoW.Checker("issues213")

local function newGame(opts)
    local game = FakeWoW.New(ROOT, opts)
    local OXP = game:LoadAddon()
    game:Login()
    return game, OXP
end

print("-- #228: no guide sets the Hearthstone at Light's Hope Chapel")
do
    local game, OXP = newGame({ faction = "Alliance", race = "NightElf", class = "DRUID", level = 56 })
    local found = 0
    for _, g in ipairs(OXP.Registry.All()) do
        for _, step in ipairs(g.steps or {}) do
            for _, goal in ipairs(step.goals or step) do
                if (goal[1] == "home" and goal.name == "Light's Hope Chapel") or (goal[1] == "target" and goal.name == "Jessica Chambers") then
                    found = found + 1
                end
            end
        end
    end
    t.eq(found, 0, "no Light's Hope Hearthstone line or Jessica Chambers target")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

print("-- #208: flight times from your group and guild fill in flights you haven't taken")
do
    local game, OXP = newGame({ faction = "Alliance", race = "Human", class = "WARRIOR", level = 30 })
    local T = OXP.Timers
    local msg = T.FlightMessage("Stormwind, Elwynn", "Lakeshire, Redridge", 123)
    t.eq(msg, "1|Stormwind, Elwynn|Lakeshire, Redridge|123", "the message")
    t.eq(T.FlightMessage("A|B", "C", 50), nil, "a name with | isn't sent")
    t.ok(T.ReceiveFlight(msg), "a guildmate's time is kept")
    t.eq(T.FlightEstimate("Stormwind, Elwynn", "Lakeshire, Redridge"), 123, "and used for the timer")
    OXP.db.flightTimes = OXP.db.flightTimes or {}
    OXP.db.flightTimes["Stormwind, Elwynn>Lakeshire, Redridge"] = 100
    t.eq(T.FlightEstimate("Stormwind, Elwynn", "Lakeshire, Redridge"), 100, "your own time comes first")
    t.ok(not T.ReceiveFlight("1|Stormwind, Elwynn|Lakeshire, Redridge|90"), "a flight you took isn't overwritten")
    t.ok(not T.ReceiveFlight("1|A|B|5"), "a silly time is ignored")
    t.ok(not T.ReceiveFlight("garbage"), "so is a broken message")
    OXP.settings.shareFlightTimes = false
    t.ok(not T.ReceiveFlight("1|X|Y|60"), "sharing off: nothing taken")
    game:Fire("CHAT_MSG_ADDON", "OXPFT", "1|P|Q|77", "GUILD", "Someone-Realm")
    OXP.settings.shareFlightTimes = true
    game:Fire("CHAT_MSG_ADDON", "OXPFT", "1|P|Q|77", "GUILD", "Someone-Realm")
    t.eq(OXP.db.sharedFlightTimes["P>Q"], 77, "the addon message arrives through the event")
    t.eq(#game.errors, 0, "no Lua errors: " .. table.concat(game.errors, " | "))
end

return t.fails
