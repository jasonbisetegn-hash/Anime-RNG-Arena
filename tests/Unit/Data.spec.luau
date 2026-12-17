--!strict
local Assert = require("./Assert")
local SessionLock = require("../../src/server/Data/SessionLock")
local Template = require("../../src/server/Data/Template")

local A = { JobId = "a", PlaceId = 1 }
local B = { JobId = "b", PlaceId = 1 }

return {
	["new data has the starting coins and empty collection"] = function()
		local data = Template.new(7, 100)
		Assert.eq(data.Coins, 500)
		Assert.eq(next(data.Powers), nil)
		Assert.eq(data.SchemaVersion, Template.Latest)
	end,
	["reconcile fills missing fields and repairs bad values"] = function()
		local old: any = {
			SchemaVersion = 1,
			Coins = -50,
			Powers = { WindStrike = 2, Bad = 0 },
			Equipped = { "WindStrike", "SparkShot" },
		}
		local data = Template.reconcile(old, 7, 100)
		Assert.eq(data.Coins, 0)
		Assert.eq(data.Powers.Bad, nil)
		Assert.eq(data.Powers.WindStrike, 2)
		Assert.eq(#data.Equipped, 1, "unowned equipped dropped")
		Assert.eq(data.Stats.TotalRolls, 0)
		Assert.eq(data.Daily.LastDay, -1)
	end,
	["reconcile keeps counts for powers that may return"] = function()
		local data = Template.reconcile({ Powers = { RetiredPower = 3 } }, 7, 100)
		Assert.eq(data.Powers.RetiredPower, 3)
	end,
	["migration refuses newer and broken data"] = function()
		Assert.eq((Template.migrate({ SchemaVersion = Template.Latest + 1 })), nil)
		Assert.eq((Template.migrate("text")), nil)
		local data = Template.migrate({})
		Assert.eq(data.SchemaVersion, Template.Latest)
	end,
	["receipts are remembered within the window"] = function()
		local data = Template.new(7, 100)
		for i = 1, 5 do
			Template.addReceipt(data, `p{i}`, 3)
		end
		Assert.eq(Template.hasReceipt(data, "p5"), true)
		Assert.eq(Template.hasReceipt(data, "p2"), false)
		Assert.eq(#data.Receipts, 3)
	end,
	["a session lock blocks a second server until it times out"] = function()
		local stored = SessionLock.acquire(nil, A, 0, 900)
		local blocked, status = SessionLock.acquire(stored, B, 100, 900)
		Assert.eq(blocked, nil)
		Assert.eq(status, "locked")
		local _, reclaim = SessionLock.acquire(stored, B, 1000, 900)
		Assert.eq(reclaim, "reclaimed")
	end,
	["only the lock owner can save"] = function()
		local stored = SessionLock.acquire(nil, A, 0, 900)
		local lost, status = SessionLock.commit(stored, B, { Coins = 1 }, 10, false)
		Assert.eq(lost, nil)
		Assert.eq(status, "lost")
		local saved, ok = SessionLock.commit(stored, A, { Coins = 1 }, 10, true)
		Assert.eq(ok, "saved")
		Assert.eq((saved :: any).Meta.Session, nil, "released")
	end,
}
