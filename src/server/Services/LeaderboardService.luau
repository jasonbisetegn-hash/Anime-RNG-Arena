--!strict
-- Global top-10 boards (kills and rolls) on the lobby wall, from OrderedDataStores. Scores are
-- written when players save; the board refreshes every few minutes. When ordered stores are not
-- available (an unpublished Studio place) the board shows this server's players instead.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local LeaderboardService = {}

local REFRESH = 150
local BOARDS = {
	{ Key = "Kills", Store = "ARA_TopKills_v1", Title = "TOP FIGHTERS", Stat = "Kills" },
	{ Key = "Rolls", Store = "ARA_TopRolls_v1", Title = "TOP ROLLERS", Stat = "TotalRolls" },
}

local services: any
local stores: { [string]: OrderedDataStore } = {}
local available = true
local columns: { [string]: Frame } = {}

local function openStores()
	for _, board in BOARDS do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(board.Store)
		end)
		if not ok then
			available = false
			return
		end
		stores[board.Key] = store
	end
end

local function write(player: Player, data: any)
	if not available then
		return
	end
	for _, board in BOARDS do
		local value = data.Stats[board.Stat] or 0
		if value > 0 then
			local ok, err = pcall(function()
				stores[board.Key]:SetAsync(tostring(player.UserId), math.floor(value))
			end)
			if not ok then
				warn(`[Leaderboard] write failed: {err}`)
				available = false
				return
			end
		end
	end
end

local function build(surface: SurfaceGui)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(18, 16, 28)
	frame.Parent = surface
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 20)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 16)
	padding.Parent = frame
	for _, board in BOARDS do
		local column = Instance.new("Frame")
		column.Name = board.Key
		column.BackgroundTransparency = 1
		column.Size = UDim2.new(0.46, 0, 1, -20)
		column.Parent = frame
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, 0, 0, 50)
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.Text = board.Title
		title.TextColor3 = Color3.fromRGB(255, 196, 70)
		title.Parent = column
		columns[board.Key] = column
	end
end

local function nameFor(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	return if ok then name else "Player"
end

local function render(key: string, rows: { { Name: string, Value: number } }, note: string?)
	local column = columns[key]
	if column == nil then
		return
	end
	for _, child in column:GetChildren() do
		if child.Name == "Row" then
			child:Destroy()
		end
	end
	for i, row in rows do
		local label = Instance.new("TextLabel")
		label.Name = "Row"
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(0, 56 + (i - 1) * 36)
		label.Size = UDim2.new(1, 0, 0, 32)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = if i == 1 then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(230, 230, 240)
		label.Text = `{i}. {row.Name}  —  {row.Value}`
		label.Parent = column
	end
	if note then
		local label = Instance.new("TextLabel")
		label.Name = "Row"
		label.BackgroundTransparency = 1
		label.Position = UDim2.new(0, 0, 1, -30)
		label.Size = UDim2.new(1, 0, 0, 24)
		label.Font = Enum.Font.Gotham
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(150, 150, 170)
		label.Text = note
		label.Parent = column
	end
end

local function refresh()
	for _, board in BOARDS do
		local rows = {}
		local note: string? = nil
		local ok = false
		if available then
			ok = pcall(function()
				local page = stores[board.Key]:GetSortedAsync(false, 10):GetCurrentPage()
				for _, entry in page do
					table.insert(rows, { Name = nameFor(tonumber(entry.key) or 0), Value = entry.value })
				end
			end)
		end
		if not ok then
			rows = {}
			for _, player in Players:GetPlayers() do
				local data = services.PlayerDataService.Get(player)
				if data then
					table.insert(rows, { Name = player.DisplayName, Value = data.Stats[board.Stat] or 0 })
				end
			end
			table.sort(rows, function(a, b)
				return a.Value > b.Value
			end)
			while #rows > 10 do
				table.remove(rows)
			end
			note = "This server (global board offline)"
		end
		render(board.Key, rows, note)
	end
end

function LeaderboardService.Init(all: any)
	services = all
end

function LeaderboardService.Start()
	openStores()
	local surface = services.ArenaService.Leaderboard()
	if surface then
		build(surface)
	end
	services.PlayerDataService.OnBeforeSave(function(player: Player, data: any)
		task.spawn(write, player, data)
	end)
	task.spawn(function()
		task.wait(5)
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn(`[Leaderboard] refresh failed: {err}`)
			end
			task.wait(if available then REFRESH else 20)
		end
	end)
end

return LeaderboardService
