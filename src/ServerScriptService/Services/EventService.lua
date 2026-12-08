-- v31 server events (EconomyConfig.Events): x3 Parts, x2 Luck, Slow Traffic. One at a time; Workspace attributes
-- EventId / EventEnds (server time) are the banner for every client (late joiners included).
-- Mult(kind) is what the game reads: "parts" (PartSpawnService), "luck" (CaptureService); 1 when not running.
-- Slow Traffic sets a TrafficMath clock window [start, end) at `factor`, so cars slow down and speed up again
-- without jumping. Expiry (or a forced switch) resets everything: nothing stacks, old loot is never recounted.
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared:WaitForChild("EconomyConfig"))
local TrafficMath = require(Shared:WaitForChild("TrafficMath"))

local Events = {}
local S
local cfg = EconomyConfig.Events
local rng = Random.new()
Events.current = nil -- { id, def, ends }
Events.nextAt = nil
Events.last = nil

function Events.Init(hub)
	S = hub
end

local function now()
	return Workspace:GetServerTimeNow()
end

function Events.Mult(kind)
	local c = Events.current
	if c and c.def.kind == kind and now() < c.ends then
		return c.def.mult or 1
	end
	return 1
end

-- the x2 Luck event changes the odds preview in every player's payload
local function pushAll()
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
		S.Data.Push(p)
	end
end

local LEAD = 0.5 -- s: traffic clock changes are scheduled this far ahead (> typical ping)

function Events.Stop()
	local c = Events.current
	if not c then
		return
	end
	Events.current = nil
	if c.def.kind == "traffic" then
		-- close the window LEAD s ahead: clients get the attribute before the clock bends, so server hit tests and
		-- client cars stay in step (the cars carry on from where they are, no jump)
		TrafficMath.EndSlowAt(now() + LEAD)
	end
	Workspace:SetAttribute("EventId", nil)
	Workspace:SetAttribute("EventEnds", nil)
	if c.def.kind == "luck" then
		pushAll()
	end
end

function Events.Begin(id, dur)
	local def = cfg.list[id]
	if not def then
		return false
	end
	Events.Stop()
	local t = now()
	dur = dur or cfg.duration
	Events.current = { id = id, def = def, ends = t + dur }
	Events.last = id
	if def.kind == "traffic" then
		TrafficMath.SetSlow(t + LEAD, t + LEAD + dur, def.factor) -- starts LEAD s ahead, see Events.Stop
	end
	Workspace:SetAttribute("EventId", id)
	Workspace:SetAttribute("EventEnds", t + dur)
	if def.kind == "luck" then
		pushAll()
	end
	Events.nextAt = t + cfg.every
	return true
end

-- a random event, never the same one twice in a row
local function pick()
	local options = {}
	for _, id in ipairs(cfg.order) do
		if id ~= Events.last then
			table.insert(options, id)
		end
	end
	return options[rng:NextInteger(1, #options)]
end

function Events.Step()
	local t = now()
	Events.nextAt = Events.nextAt or (t + cfg.firstDelay)
	local c = Events.current
	if c and t >= c.ends then
		Events.Stop()
	end
	if not Events.current and t >= Events.nextAt then
		Events.Begin(pick())
	end
end

-- Studio test trigger: the next event in order right now (stops the running one)
function Events.ForceNext()
	local i = table.find(cfg.order, Events.current and Events.current.id or Events.last or "") or 0
	Events.Begin(cfg.order[i % #cfg.order + 1])
end

function Events.Start()
	RunService.Heartbeat:Connect(Events.Step)
end

return Events
