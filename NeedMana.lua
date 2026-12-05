-- Dan's Raid Frames: ask your group for mana.
--
-- Double-click your own frame (the player frame, or your own party/raid frame) while you're in a
-- group and low on mana, and it tells the group how much mana you have left. Off by default
-- (Options page, or /drf mana on). Nothing is hooked until it's switched on.
--
-- Rules (see Core.lua): we never call Blizzard Lua methods on the unit frames. The double-click is
-- detected with a HookScript("OnClick") post-hook, so the secure click (targeting) still runs and the
-- hardware event is still there for the chat send.
--
-- Clients: written for the modern engine (Forever 16001 / retail 12.x, where UnitPower can be
-- secret), but every API is guarded so Classic Era and Cata/MoP Classic just see plain numbers.

local ADDON_NAME, ns = ...

local DEFAULTS = {
    enabled = false,
    threshold = 20, -- percent: only announce below this
}
local COOLDOWN = 5      -- seconds between two announcements
local DOUBLE_CLICK = 0.4 -- seconds between the two clicks
local FALLBACK = "I need mana!" -- when the game hides the amount (dungeons)
local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
local LOG_MAX = 40

local NM = {}
ns.NeedMana = NM
NM.DEFAULTS, NM.FALLBACK = DEFAULTS, FALLBACK

local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v)
end

local function Say(msg)
    ns.Print("Mana request: " .. msg)
end

-- The saved settings (DansRaidFramesDB.needMana), filled in with defaults.
function NM.GetConfig()
    local db = ns.db or DansRaidFramesDB
    if type(db) ~= "table" then
        return DEFAULTS
    end
    if type(db.needMana) ~= "table" then
        db.needMana = {}
    end
    local cfg = db.needMana
    for k, v in pairs(DEFAULTS) do
        if type(cfg[k]) ~= type(v) then
            cfg[k] = v
        end
    end
    return cfg
end

local function Log(entry)
    local cfg = NM.GetConfig()
    if cfg == DEFAULTS then return end
    if type(cfg.log) ~= "table" then cfg.log = {} end
    entry.t = date("%Y-%m-%d %H:%M:%S")
    cfg.log[#cfg.log + 1] = entry
    while #cfg.log > LOG_MAX do table.remove(cfg.log, 1) end
end

-- Game state at a refused send, kept in the log so a "blocked" can be explained later.
local function RestrictionActive(name)
    local RA, types = _G.C_RestrictedActions, Enum and Enum.AddOnRestrictionType
    if not (RA and RA.IsAddOnRestrictionActive and types and types[name] ~= nil) then return nil end
    local ok, active = pcall(RA.IsAddOnRestrictionActive, types[name])
    return ok and active == true
end
function NM.StateSnapshot()
    local parts = { "combat=" .. tostring(InCombatLockdown and InCombatLockdown()) }
    for _, name in ipairs({ "Combat", "Encounter", "ChallengeMode", "Chat" }) do
        local v = RestrictionActive(name)
        if v ~= nil then parts[#parts + 1] = name .. "=" .. tostring(v) end
    end
    local CI = _G.C_ChatInfo
    if CI and CI.InChatMessagingLockdown then
        local ok, v = pcall(CI.InChatMessagingLockdown)
        parts[#parts + 1] = "chatLockdown=" .. tostring(ok and v)
    end
    return table.concat(parts, " ")
end

-- Chat channel for the group we're in, or nil when solo.
function NM.GroupChannel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

-- Returns cur, max mana, or nil plus a reason. Only an actually secret value counts as hidden:
-- the C_Secrets predicate alone can say true while the values are readable.
function NM.ReadMana()
    local ok1, cur = pcall(UnitPower, "player", MANA)
    local ok2, max = pcall(UnitPowerMax, "player", MANA)
    if not ok1 or not ok2 or IsSecret(cur) or IsSecret(max) then return nil, "secret" end
    if type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil, "nomana" end
    return cur, max
end

function NM.Message(cur, max)
    local pct = cur / max * 100 -- exact, for the threshold
    return string.format("I need mana! %d%% left (%d / %d)", math.floor(pct), cur, max), pct
end

-- ADDON_ACTION_BLOCKED fires during the send call, so flag the send.
local sending, blocked = false, false
local lastSent = -math.huge

function NM.Announce()
    local cfg = NM.GetConfig()
    if not cfg.enabled then return "off" end
    local channel = NM.GroupChannel()
    if not channel then
        Say("you're not in a group.")
        return "solo"
    end
    local cur, max = NM.ReadMana()
    local msg
    if cur then
        local pct
        msg, pct = NM.Message(cur, max)
        if pct >= cfg.threshold then
            Say(string.format("mana %d%%, not below %d%%: nothing sent.", math.floor(pct), cfg.threshold))
            return "high"
        end
    elseif max == "secret" then
        -- In dungeons the game hides your current mana from addons (even out of combat), and
        -- chat can't carry a hidden value: send the request without the amount.
        msg = FALLBACK
    else
        Say("this character has no mana.")
        return max
    end
    local now = GetTime()
    if now - lastSent < COOLDOWN then return "cooldown" end
    lastSent = now
    sending, blocked = true, false
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local ok, err = pcall(send, msg, channel)
    sending = false
    local result = (not ok and "error") or (blocked and "blocked") or "sent"
    Log({ result = result, channel = channel, msg = msg, err = (not ok) and tostring(err) or nil,
        state = (result ~= "sent") and NM.StateSnapshot() or nil })
    if result == "blocked" then
        Say("the game didn't let an addon post that just now (it blocks addon chat in some fights). Type it in chat yourself this time.")
    elseif result ~= "sent" then
        Say("couldn't post the message. Type it in chat yourself this time.")
    end
    return result
end

-- Double-click detection on top of the secure frames' own OnClick (targeting still works).
local lastClick = {}
local function OnClick(frame, button)
    if button ~= "LeftButton" then return end
    local unit = frame:GetAttribute("unit")
    if unit == nil or IsSecret(unit) or not UnitIsUnit(unit, "player") then
        lastClick[frame] = nil
        return
    end
    local now = GetTime()
    if lastClick[frame] and now - lastClick[frame] <= DOUBLE_CLICK then
        lastClick[frame] = nil
        NM.Announce()
    else
        lastClick[frame] = now
    end
end

local hooked, pending = {}, {}
function NM.Hook(frame)
    if not frame or hooked[frame] then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    if type(frame.HookScript) ~= "function" then return end
    if InCombatLockdown() then pending[frame] = true return end
    hooked[frame] = true
    frame:HookScript("OnClick", OnClick)
end

local function IsGroupFrame(frame)
    if frame.IsForbidden and frame:IsForbidden() then return false end
    local name = frame.GetName and frame:GetName()
    return type(name) == "string" and (name:find("^CompactParty") or name:find("^CompactRaid")) ~= nil
end

-- Hooks the frames. Only runs once the option is on (and the old Dan's Need Mana isn't doing it).
local setupDone = false
function NM.Setup()
    if setupDone or NM.oldAddon then return end
    setupDone = true
    NM.Hook(PlayerFrame)
    -- party/raid frames are created on demand
    if type(CompactUnitFrame_SetUnit) == "function" then
        hooksecurefunc("CompactUnitFrame_SetUnit", function(frame)
            if frame and IsGroupFrame(frame) then NM.Hook(frame) end
        end)
    end
    for i = 1, 5 do NM.Hook(_G["CompactPartyFrameMember" .. i]) end
    for i = 1, 40 do NM.Hook(_G["CompactRaidFrame" .. i]) end
    for g = 1, 8 do
        for m = 1, 5 do NM.Hook(_G["CompactRaidGroup" .. g .. "Member" .. m]) end
    end
end

function NM.SetEnabled(value)
    NM.GetConfig().enabled = value and true or false
    if value then NM.Setup() end
end

function NM.SetThreshold(n)
    n = math.floor(tonumber(n) or DEFAULTS.threshold)
    NM.GetConfig().threshold = math.max(1, math.min(100, n))
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "ADDON_ACTION_BLOCKED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
        if _G.DansNeedManaDB ~= nil or (loaded and loaded("DansNeedMana")) then
            NM.oldAddon = true
            Say("now built into Dan's Raid Frames (/drf mana). Disable the separate Dan's Need Mana addon.")
            return
        end
        if NM.GetConfig().enabled then NM.Setup() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        for frame in pairs(pending) do pending[frame] = nil NM.Hook(frame) end
    elseif event == "ADDON_ACTION_BLOCKED" and arg1 == ADDON_NAME and sending then
        blocked = true
    end
end)

-- /drf mana            status
-- /drf mana on|off     turn it on or off
-- /drf mana <percent>  threshold in percent (default 20)
-- /drf mana test       show the message it would send, without sending
function ns.NeedManaSlash(arg)
    arg = strtrim(arg or "")
    local cfg = NM.GetConfig()
    local n = tonumber(arg)
    if arg == "on" or arg == "off" then
        NM.SetEnabled(arg == "on")
        Say(cfg.enabled and "on." or "off.")
        if NM.oldAddon and cfg.enabled then Say("(the old Dan's Need Mana addon is still enabled and handles clicks.)") end
    elseif n and n >= 1 and n <= 100 then
        NM.SetThreshold(n)
        Say(string.format("asks when your mana is below %d%%.", cfg.threshold))
    elseif arg == "test" then
        local cur, max = NM.ReadMana()
        local where = NM.GroupChannel() or "(no group)"
        if cur then
            local text, pct = NM.Message(cur, max)
            Say(string.format("would send to %s: \"%s\"%s", where, text,
                pct >= cfg.threshold and string.format(" (but %d%% is not below %d%%)", math.floor(pct), cfg.threshold) or ""))
        elseif max == "secret" then
            Say(string.format("the game hides your mana here; would send to %s: \"%s\"", where, FALLBACK))
        else
            Say("this character has no mana.")
        end
    else
        Say(string.format("%s, below %d%%. Double-click your own frame in a group to ask for mana. /drf mana on|off, /drf mana <percent>, /drf mana test",
            cfg.enabled and "on" or "off", cfg.threshold))
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
end
