-- Offline check: the raid-style party frame is sized to the members it shows (like Blizzard's own
-- layout), so its "Party" title sits over them, and it can show while solo.
-- Run from the repo root: luajit tests/test_party_layout.lua
local pass, fail = 0, 0
local function Expect(cond, msg)
    if cond then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. msg) end
end

local Frame = {}
Frame.__index = function(t, k)
    if Frame[k] then return Frame[k] end
    -- Only method-looking names (SetAlpha, EnableMouse) are no-ops; fields like Background stay nil.
    if type(k) == "string" then
        for _, prefix in ipairs({ "Set", "Get", "Enable", "Disable", "Register", "Unregister", "Hook", "Create" }) do
            if k:sub(1, #prefix) == prefix then return function() end end
        end
    end
end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:GetWidth() return self.w or 0 end
function Frame:GetHeight() return self.h or 0 end
function Frame:SetShown(v) self.shown = v and true or false end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:ClearAllPoints() self.points = {} end
function Frame:SetPoint(...) self.points = self.points or {}; table.insert(self.points, { ... }) end
function Frame:GetAttribute(k) return self.attrs and self.attrs[k] end
function Frame:GetEffectiveScale() return 1 end
function Frame:SetScript(k, fn) self.scripts = self.scripts or {}; self.scripts[k] = fn end
function Frame:GetScript(k) return self.scripts and self.scripts[k] end
local function NewFrame(t) return setmetatable(t or {}, Frame) end

local frames = {}
CreateFrame = function() local f = NewFrame(); frames[#frames + 1] = f; return f end
UIParent = NewFrame({ GetTop = function() return 768 end })
GetPhysicalScreenSize = function() return 1920, 768 end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
InCombatLockdown = function() return false end
hooksecurefunc = function() end
C_Timer = { After = function() end }
strlower, strtrim = string.lower, function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
Enum = {}

local groupSize, inGroup = 2, true
IsInRaid = function() return false end
IsInGroup = function() return inGroup end
UnitExists = function(u) return u == "player" or (inGroup and u:match("^party(%d)$") and tonumber(u:match("%d")) < groupSize) end
UnitGroupRolesAssigned = function() return "DAMAGER" end
UnitName = function(u) return u end

PartyFrame = NewFrame()
CompactPartyFrame = NewFrame({ shown = true, title = NewFrame({ h = 14, shown = true }), borderFrame = NewFrame(), petUnitFrames = {} })
local units = { "player", "party1", "party2", "party3", "party4" }
for i = 1, 5 do
    _G["CompactPartyFrameMember" .. i] = NewFrame({ attrs = { unit = units[i] } })
    CompactPartyFrame.petUnitFrames[i] = NewFrame({ shown = false })
end
local function SetMembersShown()
    for i = 1, 5 do
        _G["CompactPartyFrameMember" .. i].shown = UnitExists(units[i]) and true or false
    end
end

local ns = {}
local chunk = assert(loadfile("Core.lua"))
chunk("DansRaidFrames", ns)
ns.CreateOptions = function() end
ns.UsesEditModePositions = function() return true end
DansRaidFramesDB = { party = { frameWidth = 128, frameHeight = 64, useHorizontalGroups = true, alignment = 1 } }
local ev = frames[1]:GetScript("OnEvent")
ev(frames[1], "ADDON_LOADED", "DansRaidFrames")

local cpf = CompactPartyFrame
local function Run() SetMembersShown(); ns.ApplyLiveVisuals() end

-- 2 players, horizontal
Run()
Expect(cpf.w == 256 and cpf.h == 64 + 14, ("horizontal 2-player frame is 2 wide: %sx%s"):format(cpf.w, cpf.h))
local p1 = CompactPartyFrameMember1.points[1]
Expect(p1[1] == "TOPLEFT" and p1[3] == "TOPLEFT" and p1[4] == 0 and p1[5] == -14, "first member starts at the left, under the title")
Expect(DansRaidFramesDB.party.alignment == nil, "old alignment setting dropped")
local w, h, cx, cy = ns.GetGroupSize("party")
Expect(w == 256 and cx == 2 and cy == 1, ("unlock outline covers 2 frames: %s %s %s"):format(w, cx, cy))

-- 2 players, vertical
DansRaidFramesDB.party.useHorizontalGroups = false
Run()
Expect(cpf.w == 128 and cpf.h == 128 + 14, ("vertical 2-player frame is 2 tall: %sx%s"):format(cpf.w, cpf.h))
p1 = CompactPartyFrameMember1.points[1]
Expect(p1[1] == "TOP" and p1[5] == -14, "first member centered at the top, like Blizzard")

-- 5 players, vertical, with border
groupSize = 5
DansRaidFramesDB.party.displayBorder = true
Run()
Expect(cpf.w == 136 and cpf.h == 64 * 5 + 14 + 2, ("full group with border: %sx%s"):format(cpf.w, cpf.h))
Expect(cpf.borderFrame.shown == true, "border shown")

-- solo
inGroup, groupSize = false, 1
DansRaidFramesDB.party.displayBorder = false
Run()
Expect(cpf.shown == false, "solo: hidden by default (stock)")
DansRaidFramesDB.showSolo = true
Run()
Expect(cpf.shown == true, "solo: shown with Show When Solo")
Expect(cpf.w == 128 and cpf.h == 64 + 14, ("solo frame is 1 big: %sx%s"):format(cpf.w, cpf.h))

print(("%d/%d party layout checks pass"):format(pass, pass + fail))
os.exit(fail == 0 and 0 or 1)
