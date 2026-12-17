--!strict
-- Pure transforms used inside DataStore UpdateAsync calls. A stored record is
--   { Data = <player data or nil>, Meta = { Session = {JobId, PlaceId}?, LockedAt, SavedAt, Writes } }
-- Only the server holding the session may write. Returning nil cancels the write.

export type Session = { JobId: string, PlaceId: number }
export type Meta = { Session: Session?, LockedAt: number, SavedAt: number, Writes: number }
export type Stored = { Data: any, Meta: Meta }

export type AcquireStatus = "new" | "acquired" | "reclaimed" | "locked"
export type CommitStatus = "saved" | "lost"

local SessionLock = {}

function SessionLock.same(a: Session?, b: Session?): boolean
	return a ~= nil and b ~= nil and a.JobId == b.JobId and a.PlaceId == b.PlaceId
end

local function normalize(old: any): Stored?
	if old == nil then
		return nil
	end
	if type(old) == "table" and type(old.Meta) == "table" then
		return old :: Stored
	end
	-- Value written without the lock wrapper: treat it as unlocked data.
	return { Data = old, Meta = { Session = nil, LockedAt = 0, SavedAt = 0, Writes = 0 } }
end

-- Claims the record for `session` unless another session holds a lock younger than `timeout` seconds.
function SessionLock.acquire(old: any, session: Session, now: number, timeout: number): (Stored?, AcquireStatus)
	local stored = normalize(old)
	if stored == nil then
		return { Data = nil, Meta = { Session = session, LockedAt = now, SavedAt = 0, Writes = 0 } }, "new"
	end
	local meta = stored.Meta
	local owner = meta.Session
	local foreign = owner ~= nil and not SessionLock.same(owner, session)
	if foreign and now - (meta.LockedAt or 0) < timeout then
		return nil, "locked"
	end
	local result: Stored = {
		Data = stored.Data,
		Meta = { Session = session, LockedAt = now, SavedAt = meta.SavedAt or 0, Writes = meta.Writes or 0 },
	}
	return result, if foreign then "reclaimed" else "acquired"
end

-- Writes `data` if `session` still owns the record. `release` clears the lock.
function SessionLock.commit(
	old: any,
	session: Session,
	data: any,
	now: number,
	release: boolean
): (Stored?, CommitStatus)
	local stored = normalize(old)
	if stored == nil or not SessionLock.same(stored.Meta.Session, session) then
		return nil, "lost"
	end
	local result: Stored = {
		Data = data,
		Meta = {
			Session = if release then nil else session,
			LockedAt = now,
			SavedAt = now,
			Writes = (stored.Meta.Writes or 0) + 1,
		},
	}
	return result, "saved"
end

return SessionLock
