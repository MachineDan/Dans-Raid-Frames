-- Offline tests for NeedMana.lua (ask for mana by double-clicking your own frame).
-- Run from the repo root: luajit tests/test_need_mana.lua
local checks, failures = 0, 0
local function Eq(a, b, msg)
    checks = checks + 1
    if a ~= b then failures = failures + 1 io.write("FAIL " .. msg .. ": expected [" .. tostring(b) .. "] got [" .. tostring(a) .. "]\n") end
end

strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
date = os.date
SlashCmdList = {}
local printed = {}
print = function(s) printed[#printed + 1] = s end
local now = 100
GetTime = function() return now end
local SECRET = setmetatable({}, { __lt = function() error("secret compare") end })
issecretvalue = function(v) return v == SECRET end
Enum = { PowerType = { Mana = 0 } }
LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE = 1, 2
local group = nil -- nil | "party" | "raid" | "instance"
IsInRaid = function() return group == "raid" end
IsInGroup = function(cat)
    if cat == LE_PARTY_CATEGORY_INSTANCE then return group == "instance" end
    return group ~= nil
end
local mana, maxMana, powerSecret = 1000, 10000, false
UnitPower = function() return powerSecret and SECRET or mana end
UnitPowerMax = function() return maxMana end
local predicate = false
C_Secrets = { ShouldUnitPowerBeSecret = function() return predicate or powerSecret end }
UnitPowerType = function() return 0, "MANA" end
IsInInstance = function() return false, "none" end
UnitIsUnit = function(a, b) return a == b end
local combat = false
InCombatLockdown = function() return combat end
local sent = {}
C_ChatInfo = { SendChatMessage = function(msg, ch) sent[#sent + 1] = { msg = msg, ch = ch } end }

local Frame = {}
Frame.__index = Frame
local function New(name, unit)
    local f = setmetatable({ scripts = {}, hooks = {}, attrs = { unit = unit }, name = name }, Frame)
    if name then _G[name] = f end
    return f
end
function Frame:RegisterEvent() end
function Frame:SetScript(n, fn) self.scripts[n] = fn end
function Frame:HookScript(n, fn) self.hooks[n] = self.hooks[n] or {} table.insert(self.hooks[n], fn) end
function Frame:GetAttribute(k) return self.attrs[k] end
function Frame:GetName() return self.name end
function Frame:IsForbidden() return self.forbidden end
function Frame:Click(button)
    for _, fn in ipairs(self.hooks.OnClick or {}) do fn(self, button or "LeftButton", false) end
end
CreateFrame = function() return New() end
local secureHooks = {}
hooksecurefunc = function(name, fn) secureHooks[name] = fn end
function CompactUnitFrame_SetUnit(frame, unit)
    frame.attrs.unit = unit
    if secureHooks.CompactUnitFrame_SetUnit then secureHooks.CompactUnitFrame_SetUnit(frame, unit) end
end

New("PlayerFrame", "player")
local events
local ns = { Print = function(m) print(m) end, RefreshOptions = function() end }
DansRaidFramesDB = {}
ns.db = DansRaidFramesDB
local function Load()
    local real = CreateFrame
    CreateFrame = function() events = real() return events end
    assert(loadfile("NeedMana.lua"))("DansRaidFrames", ns)
    CreateFrame = real
end
Load()
Eq(ns.NeedMana.GetConfig().enabled, false, "off by default")
Eq(ns.NeedMana.GetConfig().threshold, 20, "default threshold 20")
events.scripts.OnEvent(events, "PLAYER_LOGIN")
Eq(PlayerFrame.hooks.OnClick, nil, "nothing hooked while off")
local function Slash(m) ns.NeedManaSlash(m) end
Slash("on")
Eq(ns.db.needMana.enabled, true, "/drf mana on saves in DansRaidFramesDB")
Eq(#PlayerFrame.hooks.OnClick, 1, "turning on hooks the player frame")

local function DoubleClick(f) f:Click() now = now + 0.2 f:Click() now = now + 10 end

-- solo: nothing sent
DoubleClick(PlayerFrame)
Eq(#sent, 0, "solo sends nothing")

-- party, 10% mana
group = "party"
DoubleClick(PlayerFrame)
Eq(#sent, 1, "party double-click sends")
Eq(sent[1] and sent[1].ch, "PARTY", "party channel")
Eq(sent[1] and sent[1].msg, "I need mana! 10% left (1000 / 10000)", "message text")

-- single click / slow clicks: nothing
PlayerFrame:Click() now = now + 1 PlayerFrame:Click() now = now + 10
Eq(#sent, 1, "two slow clicks are not a double-click")
-- right button: nothing
PlayerFrame:Click("RightButton") now = now + 0.1 PlayerFrame:Click("RightButton") now = now + 10
Eq(#sent, 1, "right double-click ignored")

-- above threshold
mana = 2500
DoubleClick(PlayerFrame)
Eq(#sent, 1, "25% doesn't send")
mana = 1999
DoubleClick(PlayerFrame)
Eq(#sent, 2, "19.99% sends")

-- cooldown
mana = 500
PlayerFrame:Click() now = now + 0.2 PlayerFrame:Click() now = now + 1
PlayerFrame:Click() now = now + 0.2 PlayerFrame:Click() now = now + 10
Eq(#sent, 3, "second announce within cooldown dropped")

-- raid and instance channels
group = "raid" DoubleClick(PlayerFrame)
Eq(sent[#sent].ch, "RAID", "raid channel")
group = "instance" DoubleClick(PlayerFrame)
Eq(sent[#sent].ch, "INSTANCE_CHAT", "instance channel")
group = "party"

-- raid frames created later: own frame works, someone else's doesn't
local mine = New("CompactRaidFrame3")
CompactUnitFrame_SetUnit(mine, "player")
local other = New("CompactPartyFrameMember2")
CompactUnitFrame_SetUnit(other, "party1")
local plate = New("NamePlate1UnitFrame") CompactUnitFrame_SetUnit(plate, "player")
local n = #sent
DoubleClick(mine)
Eq(#sent, n + 1, "own raid frame double-click sends")
DoubleClick(other)
Eq(#sent, n + 1, "other member's frame ignored")
Eq(plate.hooks.OnClick, nil, "nameplates not hooked")
CompactUnitFrame_SetUnit(mine, "player")
Eq(#mine.hooks.OnClick, 1, "hooked once only")

-- frame created in combat is hooked after combat
combat = true
local late = New("CompactPartyFrameMember1")
CompactUnitFrame_SetUnit(late, "player")
Eq(late.hooks.OnClick, nil, "not hooked in combat")
combat = false
events.scripts.OnEvent(events, "PLAYER_REGEN_ENABLED")
Eq(#late.hooks.OnClick, 1, "hooked after combat")

-- secret mana (dungeon): plain request, no error
powerSecret = true
n = #sent
DoubleClick(PlayerFrame)
Eq(#sent, n + 1, "secret mana sends the plain request")
Eq(sent[#sent].msg, "I need mana!", "plain request text")
powerSecret = false
n = #sent
-- predicate says secret but values are readable: still sends
predicate = true
DoubleClick(PlayerFrame)
Eq(#sent, n + 1, "predicate alone doesn't block")
predicate = false
n = #sent
Eq(DansRaidFramesDB.needMana.log[#DansRaidFramesDB.needMana.log].result, "sent", "send logged")

-- no mana (warrior)
maxMana = 0
DoubleClick(PlayerFrame)
Eq(#sent, n, "no-mana class sends nothing")
maxMana = 10000

-- off
Slash("off")
DoubleClick(PlayerFrame)
Eq(#sent, n, "off sends nothing")
Slash("on")
Slash("50")
mana = 4000
DoubleClick(PlayerFrame)
Eq(#sent, n + 1, "threshold 50 sends at 40%")
Slash("test")
Eq(printed[#printed]:find("would send to PARTY", 1, true) ~= nil, true, "test prints channel")

-- blocked send is detected
C_ChatInfo.SendChatMessage = function() events.scripts.OnEvent(events, "ADDON_ACTION_BLOCKED", "DansRaidFrames") end
DoubleClick(PlayerFrame)
Eq(DansRaidFramesDB.needMana.log[#DansRaidFramesDB.needMana.log].result, "blocked", "blocked send logged")
Eq(((DansRaidFramesDB.needMana.log[#DansRaidFramesDB.needMana.log].state or ""):find("combat=", 1, true)) ~= nil, true, "blocked send logs the game state")
Eq((printed[#printed]:find("Type it in chat yourself", 1, true)) ~= nil, true, "blocked: player-facing advice")

-- other clients: no issecretvalue / C_ChatInfo / C_Secrets, plain SendChatMessage
issecretvalue, C_ChatInfo, C_Secrets = nil, nil, nil
local old = {}
SendChatMessage = function(msg, ch) old[#old + 1] = { msg = msg, ch = ch } end
now = now + 10
mana = 500
group = "party"
Slash("20")
Eq(DansRaidFramesDB.needMana.threshold, 20, "threshold command")
Slash("off") Slash("on")
DoubleClick(PlayerFrame)
Eq(#old, 1, "falls back to SendChatMessage without C_ChatInfo")
Eq(old[1] and old[1].msg, "I need mana! 5% left (500 / 10000)", "classic message")
Slash("0") Slash("150")
Eq(DansRaidFramesDB.needMana.threshold, 20, "out-of-range threshold ignored")

-- old Dan's Need Mana still enabled: don't hook twice
for _, f in pairs({ PlayerFrame }) do f.hooks = {} end
DansRaidFramesDB = { needMana = { enabled = true } } ns.db = DansRaidFramesDB
DansNeedManaDB = {}
CompactUnitFrame_SetUnit = function() end
Load()
events.scripts.OnEvent(events, "PLAYER_LOGIN")
Eq(PlayerFrame.hooks.OnClick, nil, "old addon loaded: not hooked")
Eq(printed[#printed]:find("built into", 1, true) ~= nil, true, "old addon note printed")

print = io.write
io.write(string.format("%d checks, %d failures\n", checks, failures))
os.exit(failures == 0 and 0 or 1)
