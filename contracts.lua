local function contractDate()
	local now = getRealTime()
	return ("%04d-%02d-%02d"):format(now.year + 1900, now.month + 1, now.monthday), now.yearday
end

local function activeContractKeys(dayIndex)
	local pool = {}
	for key in pairs(RPG_CONFIG.dailyContracts.contracts) do
		pool[#pool + 1] = key
	end
	table.sort(pool)
	if #pool == 0 then
		return pool
	end

	local count = math.min(#pool, math.max(1, math.floor(RPG_CONFIG.dailyContracts.activeCount)))
	local first = (tonumber(dayIndex) or 0) % #pool
	local selected = {}
	for offset = 1, count do
		selected[#selected + 1] = pool[((first + offset - 1) % #pool) + 1]
	end
	return selected
end

function sendDailyContractsData(player)
	local account = getAccountForPlayer(player)
	if not account or not RPG_CONFIG.dailyContracts.enabled then
		return
	end

	async(function()
		local date, dayIndex = contractDate()
		local keys = activeContractKeys(dayIndex)
		for _, key in ipairs(keys) do
			awaitQuery(
				"INSERT IGNORE INTO account_daily_contracts (account_id, contract_date, contract_key) VALUES (?, ?, ?)",
				account.id,
				date,
				key
			)
		end

		local rows = awaitQuery(
			"SELECT contract_key, progress, completed_at, claimed_at FROM account_daily_contracts WHERE account_id=? AND contract_date=?",
			account.id,
			date
		)
		if not isElement(player) then
			return
		end

		local byKey = {}
		for _, row in ipairs(rows or {}) do
			byKey[row.contract_key] = row
		end
		local result = {}
		for _, key in ipairs(keys) do
			local definition = RPG_CONFIG.dailyContracts.contracts[key]
			local row = byKey[key] or {}
			result[#result + 1] = {
				key = key,
				label = definition.label,
				description = definition.description,
				goal = definition.goal,
				progress = math.min(tonumber(row.progress) or 0, definition.goal),
				reward = definition.reward,
				completed = row.completed_at ~= nil and row.completed_at ~= false,
				claimed = row.claimed_at ~= nil and row.claimed_at ~= false,
			}
		end
		triggerClientEvent(player, "rpg:dailyContractsData", resourceRoot, date, result)
	end)
end

function trackDailyContractProgressForAccount(accountId, progressType, amount, player)
	accountId = math.floor(tonumber(accountId) or 0)
	if accountId < 1 or not RPG_CONFIG.dailyContracts.enabled then return false end
	amount = math.max(1, math.floor(tonumber(amount) or 1))
	local date, dayIndex = contractDate()
	local matchingContracts = {}
	for _, key in ipairs(activeContractKeys(dayIndex)) do
		local definition = RPG_CONFIG.dailyContracts.contracts[key]
		if definition and definition.track == progressType then
			matchingContracts[#matchingContracts + 1] = { key = key, definition = definition }
		end
	end
	if #matchingContracts == 0 then return false end

	async(function()
		for _, contract in ipairs(matchingContracts) do
			local definition = contract.definition
			local result, affected = awaitQuery([[
				INSERT INTO account_daily_contracts (account_id,contract_date,contract_key,progress,completed_at)
				VALUES (?,?,?,LEAST(?,?),IF(?=1,CURRENT_TIMESTAMP,NULL))
				ON DUPLICATE KEY UPDATE
				completed_at=IF(progress+VALUES(progress)>=? AND completed_at IS NULL,CURRENT_TIMESTAMP,completed_at),
				progress=LEAST(progress+VALUES(progress),?)]],
				accountId, date, contract.key, amount, definition.goal, amount >= definition.goal and 1 or 0,
				definition.goal, definition.goal)
			local liveAccount = isElement(player) and getAccountForPlayer(player) or nil
			if result ~= false and tonumber(affected or 0) > 0 and liveAccount and tonumber(liveAccount.id) == accountId then
				triggerClientEvent(player, "rpg:dailyContractProgress", resourceRoot,
					date, contract.key, amount, definition.goal)
			end
		end
	end)
	return true
end

function trackDailyContractProgress(player, progressType, amount)
	local account = isElement(player) and getAccountForPlayer(player)
	if not account then return false end
	return trackDailyContractProgressForAccount(account.id, progressType, amount, player)
end

local function claimDailyContract(player, account, key)
	local definition = RPG_CONFIG.dailyContracts.contracts[key]
	if not definition then
		return
	end

	async(function()
		local date, dayIndex = contractDate()
		local active = false
		for _, activeKey in ipairs(activeContractKeys(dayIndex)) do
			if activeKey == key then
				active = true
				break
			end
		end
		if not active then
			return
		end

		awaitQuery(
			"INSERT IGNORE INTO account_daily_contracts (account_id, contract_date, contract_key) VALUES (?, ?, ?)",
			account.id,
			date,
			key
		)
		local _, affected = awaitQuery(
			"UPDATE account_daily_contracts SET claimed_at=CURRENT_TIMESTAMP WHERE account_id=? AND contract_date=? AND contract_key=? AND completed_at IS NOT NULL AND claimed_at IS NULL",
			account.id,
			date,
			key
		)
		if (tonumber(affected) or 0) > 0 then
			local reward = math.floor(definition.reward * getPlayerSkillRewardMultiplier(player, "contracts"))
			grantPlayerSkillExperience(player, "contracts", 20)
			giveMoneyToPlayer(player, reward, "zlecenie dnia: " .. definition.label)
			trackAchievementProgress(player, "daily_contract", 1)
			notifyPlayer(player, ("Zlecenie ukończone. Otrzymujesz %d,%02d zł."):format(
				math.floor(reward / 100),
				reward % 100
			), "success")
		end
		if isElement(player) then
			sendDailyContractsData(player)
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshDailyContracts" then
		if checkRateLimit(player, "refreshDailyContracts", RPG_CONFIG.dailyContracts.refreshCooldownMs) then
			sendDailyContractsData(player)
		end
		return
	end
	if action == "claimDailyContract" then
		local account = getAccountForPlayer(player)
		if account then
			claimDailyContract(player, account, tostring(value or ""))
		end
	end
end)
