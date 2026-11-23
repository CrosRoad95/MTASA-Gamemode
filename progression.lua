local function claimAchievementReward(player, account, achievementKey, definition)
	local _, affected = awaitQuery(
		[[UPDATE account_achievements SET reward_claimed=1
			WHERE account_id=? AND achievement_key=? AND completed_at IS NOT NULL AND reward_claimed=0]],
		account.id,
		achievementKey
	)
	if (tonumber(affected) or 0) < 1 or not isElement(player) then
		return false
	end
	giveMoneyToPlayer(player, definition.reward, "osiągnięcie: " .. definition.title)
	notifyPlayer(
		player,
		("Osiągnięcie „%s” ukończone. Nagroda: %d,%02d zł."):format(
			definition.title,
			math.floor(definition.reward / 100),
			definition.reward % 100
		),
		"success"
	)
	return true
end

function sendAchievementsData(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	async(function()
		local pending = awaitQuery(
			[[SELECT achievement_key FROM account_achievements
				WHERE account_id=? AND completed_at IS NOT NULL AND reward_claimed=0]],
			account.id
		)
		for _, row in ipairs(pending or {}) do
			local definition = RPG_CONFIG.achievements[row.achievement_key]
			if definition then
				claimAchievementReward(player, account, row.achievement_key, definition)
			end
		end

		local rows = awaitQuery(
			"SELECT achievement_key, progress, completed_at FROM account_achievements WHERE account_id=?",
			account.id
		)
		if not isElement(player) then
			return
		end
		local saved = {}
		for _, row in ipairs(rows or {}) do
			saved[row.achievement_key] = row
		end
		local result = {}
		for key, definition in pairs(RPG_CONFIG.achievements) do
			local row = saved[key]
			result[#result + 1] = {
				key = key,
				title = definition.title,
				description = definition.description,
				goal = definition.goal,
				progress = math.min(tonumber(row and row.progress) or 0, definition.goal),
				reward = definition.reward,
				completed = row and row.completed_at ~= nil or false,
			}
		end
		table.sort(result, function(first, second)
			return first.title < second.title
		end)
		triggerClientEvent(player, "rpg:achievementsData", resourceRoot, result)
	end)
end

function trackAchievementProgress(player, progressType, amount)
	local account = getAccountForPlayer(player)
	amount = math.max(1, math.floor(tonumber(amount) or 1))
	if not account or type(progressType) ~= "string" then
		return false
	end

	async(function()
		for achievementKey, definition in pairs(RPG_CONFIG.achievements) do
			if definition.track == progressType then
				awaitQuery(
					"INSERT IGNORE INTO account_achievements (account_id, achievement_key) VALUES (?, ?)",
					account.id,
					achievementKey
				)
				awaitQuery(
					[[UPDATE account_achievements
						SET completed_at=IF(progress+?>=? AND completed_at IS NULL, CURRENT_TIMESTAMP, completed_at),
							progress=LEAST(progress+?, ?)
						WHERE account_id=? AND achievement_key=? AND completed_at IS NULL]],
					amount,
					definition.goal,
					amount,
					definition.goal,
					account.id,
					achievementKey
				)
				claimAchievementReward(player, account, achievementKey, definition)
			end
		end
		if isElement(player) then
			sendAchievementsData(player)
		end
	end)
	return true
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action)
	if action == "refreshAchievements" and checkRateLimit(player, "refreshAchievements", 1000) then
		sendAchievementsData(player)
	end
end)
