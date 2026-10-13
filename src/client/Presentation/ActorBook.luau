--!strict
-- Who presents each actor: exactly one owner entry per actor (controller key + skin template).
-- Pure bookkeeping, headless-tested; MonsterPresentation turns its answers into engine work.
--
-- `reconcile` compares what each actor should have now (from replicated, authoritative state:
-- its monster and skin) with what it has. An actor that left, changed monster or changed skin is
-- RELEASED first (tracks, effects, skin, connections), then (re)ASSIGNED, so a controller is never
-- replaced in place and an actor can never be owned twice.

export type Desired = { key: string, template: string? }

export type Entry = { key: string, template: string?, generation: number }

export type Change = { actor: any, entry: Entry }

export type Changes = { released: { Change }, assigned: { Change } }

export type Book = { owners: { [any]: Entry }, generation: number }

local ActorBook = {}

function ActorBook.new(): Book
	return { owners = {}, generation = 0 }
end

function ActorBook.reconcile(book: Book, desired: { [any]: Desired }): Changes
	local changes: Changes = { released = {}, assigned = {} }
	for actor, entry in book.owners do
		local want = desired[actor]
		if not want or want.key ~= entry.key or want.template ~= entry.template then
			table.insert(changes.released, { actor = actor, entry = entry })
		end
	end
	for _, change in changes.released do
		book.owners[change.actor] = nil
	end
	for actor, want in desired do
		if not book.owners[actor] then
			book.generation += 1
			local entry = { key = want.key, template = want.template, generation = book.generation }
			book.owners[actor] = entry
			table.insert(changes.assigned, { actor = actor, entry = entry })
		end
	end
	return changes
end

function ActorBook.owner(book: Book, actor: any): Entry?
	return book.owners[actor]
end

-- How many actors a key presents (all keys when nil).
function ActorBook.count(book: Book, key: string?): number
	local n = 0
	for _, entry in book.owners do
		if key == nil or entry.key == key then
			n += 1
		end
	end
	return n
end

-- Releases everything (match close, controller shutdown).
function ActorBook.releaseAll(book: Book): { Change }
	local released = {}
	for actor, entry in book.owners do
		table.insert(released, { actor = actor, entry = entry })
	end
	table.clear(book.owners)
	return released
end

return table.freeze(ActorBook)
