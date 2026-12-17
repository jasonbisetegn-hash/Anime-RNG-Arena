--!strict
-- Opens the real DataStore, or an in-memory stand-in when DataStores are unreachable from Studio
-- (unpublished place, or "Enable Studio Access to API Services" off). Live servers never use the mock.

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

export type Transform = (any, any) -> ...any
export type Store = {
	IsPersistent: boolean,
	Update: (self: Store, key: string, transform: Transform) -> (),
	-- Fresh read that bypasses the engine's short GetAsync cache. Errors propagate to the caller.
	Get: (self: Store, key: string) -> any,
}

local StoreAdapter = {}

-- Once one store falls back to memory, every store does, so a Studio session never mixes real and
-- in-memory records (e.g. a real territory claim pointing at an in-memory civilization).
local mockMode: boolean? = nil

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function memoryStore(): Store
	local values: { [string]: any } = {}
	return {
		IsPersistent = false,
		Update = function(_self: Store, key: string, transform: Transform)
			local newValue = transform(deepCopy(values[key]), nil)
			if newValue ~= nil then
				values[key] = deepCopy(newValue)
			end
		end,
		Get = function(_self: Store, key: string): any
			return deepCopy(values[key])
		end,
	}
end

local function dataStore(store: DataStore): Store
	return {
		IsPersistent = true,
		Update = function(_self: Store, key: string, transform: Transform)
			store:UpdateAsync(key, transform) -- errors propagate to the caller's retry loop
		end,
		Get = function(_self: Store, key: string): any
			local options = Instance.new("DataStoreGetOptions")
			options.UseCache = false
			return (store :: any):GetAsync(key, options)
		end,
	}
end

function StoreAdapter.open(name: string, forceMockInStudio: boolean): Store
	local isStudio = RunService:IsStudio()
	if mockMode == true then
		return memoryStore()
	end
	if isStudio and forceMockInStudio then
		warn("[Data] Using in-memory data (ForceMockInStudio). Nothing will persist.")
		mockMode = true
		return memoryStore()
	end

	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(name)
	end)
	if ok and isStudio and mockMode == nil then
		local probeOk, probeErr = pcall(function()
			(result :: DataStore):GetAsync("__probe")
		end)
		if not probeOk then
			warn(`[Data] DataStores unavailable in Studio ({probeErr}). Using in-memory data; nothing will persist.`)
			warn(
				"[Data] To test saving: publish the place and enable Game Settings > Security > Studio Access to API Services."
			)
			mockMode = true
			return memoryStore()
		end
	end
	if not ok then
		if isStudio then
			warn(`[Data] DataStores unavailable in Studio ({result}). Using in-memory data.`)
			mockMode = true
			return memoryStore()
		end
		error(`[Data] Could not open DataStore {name}: {result}`)
	end
	mockMode = false
	return dataStore(result :: DataStore)
end

return StoreAdapter
