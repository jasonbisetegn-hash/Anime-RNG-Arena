--!nonstrict
-- Latest profile snapshot from the server, remote helpers and a change signal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local State = {}
State.Snapshot = nil

local changed = Instance.new("BindableEvent")
State.Changed = changed.Event

local remotes = ReplicatedStorage:WaitForChild(Net.FolderName)

local function set(snapshot)
	if snapshot then
		State.Snapshot = snapshot
		changed:Fire(snapshot)
	end
end

-- Calls a server function; never errors. Applies any snapshot in the response.
function State.Invoke(name: string, ...)
	local remote = remotes:WaitForChild(name, 10)
	if remote == nil then
		return { Ok = false, Error = "The server is not ready yet." }
	end
	local ok, response = pcall(remote.InvokeServer, remote, ...)
	if not ok or type(response) ~= "table" then
		return { Ok = false, Error = "Couldn't reach the server. Please try again." }
	end
	set(response.Snapshot)
	return response
end

function State.Fire(name: string, ...)
	local remote = remotes:FindFirstChild(name)
	if remote then
		remote:FireServer(...)
	end
end

function State.Event(name: string)
	return remotes:WaitForChild(name).OnClientEvent
end

function State.Start()
	State.Event(Net.Events.ProfileUpdated):Connect(set)
	task.spawn(function()
		for _ = 1, 60 do
			local response = State.Invoke(Net.Functions.GetProfile)
			if response.Ok then
				return
			end
			task.wait(1)
		end
	end)
end

return State
