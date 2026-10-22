--!strict
-- Result construction must finish before presentation advances, without yielding. Retry a
-- transient construction failure, and explicitly report a terminal failure while releasing the
-- rotation gate. Never manufacture a result or settle a partial roster after a failure.
local SettlementGuard = {}

SettlementGuard.BUILD_ATTEMPTS = 3

function SettlementGuard.build(
	state: { started: boolean, done: boolean },
	build: () -> any,
	onFailure: (string) -> ()
): any?
	if state.started then
		return nil
	end
	state.started = true
	local problem = "result construction failed"
	for _ = 1, SettlementGuard.BUILD_ATTEMPTS do
		local ok, result = pcall(build)
		if ok then
			return result
		end
		problem = tostring(result)
	end
	state.done = true
	onFailure(problem)
	return nil
end

return table.freeze(SettlementGuard)
