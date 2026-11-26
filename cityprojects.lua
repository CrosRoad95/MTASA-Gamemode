local function configuredCityProjects()
	return type(RPG_CONFIG.cityProjects) == "table" and RPG_CONFIG.cityProjects.projects or {}
end

local function currentCityProjectPeriod()
	local now = getRealTime()
	local week = math.floor((tonumber(now.yearday) or 0) / 7) + 1
	return ("%04d-W%02d"):format((tonumber(now.year) or 0) + 1900, week)
end

function sendCityProjectsData(player)
	local account = getAccountForPlayer(player)
	if not account or RPG_CONFIG.cityProjects.enabled == false then return end

	async(function()
		local period = currentCityProjectPeriod()
		for key in pairs(configuredCityProjects()) do
			awaitQuery("INSERT IGNORE INTO city_project_periods (project_key,period_key) VALUES (?,?)", key, period)
		end
		local globalRows = awaitReadQuery(
			"SELECT project_key,progress,completed_at FROM city_project_periods WHERE period_key=?",
			period
		)
		local personalRows = awaitReadQuery(
			"SELECT project_key,progress,claimed_at FROM city_project_contributions WHERE period_key=? AND account_id=?",
			period, account.id
		)
		if not isElement(player) then return end
		local globalByKey, personalByKey = {}, {}
		for _, row in ipairs(globalRows or {}) do globalByKey[row.project_key] = row end
		for _, row in ipairs(personalRows or {}) do personalByKey[row.project_key] = row end
		local result = {}
		for key, definition in pairs(configuredCityProjects()) do
			local global = globalByKey[key] or {}
			local personal = personalByKey[key] or {}
			local goal = math.max(1, tonumber(definition.goal) or 1)
			local progress = math.min(goal, tonumber(global.progress) or 0)
			result[#result + 1] = {
				key = key,
				label = tostring(definition.label or key),
				description = tostring(definition.description or ""),
				goal = goal,
				progress = progress,
				completed = progress >= goal,
				personalGoal = math.max(1, tonumber(definition.personalGoal) or 1),
				personalProgress = math.min(math.max(1, tonumber(definition.personalGoal) or 1), tonumber(personal.progress) or 0),
				claimed = personal.claimed_at ~= nil and personal.claimed_at ~= false,
				rewardCents = math.max(0, math.floor(tonumber(definition.rewardCents) or 0)),
			}
		end
		table.sort(result, function(first, second) return first.key < second.key end)
		triggerClientEvent(player, "rpg:cityProjectsData", resourceRoot, period, result)
	end)
end

local function queueCityProjectProgress(accountId, progressType, amount)
	if not tonumber(accountId) or tonumber(accountId) < 1 or RPG_CONFIG.cityProjects.enabled == false then return false end
	amount = math.max(1, math.min(1000, math.floor(tonumber(amount) or 1)))
	local matches = {}
	for key, definition in pairs(configuredCityProjects()) do
		if definition and definition.track == tostring(progressType) then
			matches[#matches + 1] = { key = key, definition = definition }
		end
	end
	if #matches == 0 then return false end

	local period = currentCityProjectPeriod()
	async(function()
		for _, project in ipairs(matches) do
			local goal = math.max(1, tonumber(project.definition.goal) or 1)
			local personalGoal = math.max(1, tonumber(project.definition.personalGoal) or 1)
			local globalResult = awaitQuery([[INSERT INTO city_project_periods (project_key,period_key,progress,completed_at)
				VALUES (?,?,LEAST(?,?),IF(? >= ?,CURRENT_TIMESTAMP,NULL))
				ON DUPLICATE KEY UPDATE
				completed_at=IF(progress+VALUES(progress)>=? AND completed_at IS NULL,CURRENT_TIMESTAMP,completed_at),
				progress=LEAST(progress+VALUES(progress),?)]],
				project.key, period, amount, goal, amount, goal, goal, goal)
			if globalResult ~= false then
				awaitQuery([[INSERT INTO city_project_contributions (project_key,period_key,account_id,progress)
					VALUES (?,?,?,LEAST(?,?))
					ON DUPLICATE KEY UPDATE progress=LEAST(progress+VALUES(progress),?)]],
					project.key, period, accountId, amount, personalGoal, personalGoal)
			end
		end
	end)
	return true
end

function trackCityProjectProgress(player, progressType, amount)
	local account = getAccountForPlayer(player)
	return account and queueCityProjectProgress(account.id, progressType, amount) or false
end

function trackCityProjectProgressForAccount(accountId, progressType, amount)
	return queueCityProjectProgress(accountId, progressType, amount)
end

local function claimCityProject(player, account, key)
	local definition = configuredCityProjects()[tostring(key or "")]
	if not definition then return end
	local period = currentCityProjectPeriod()
	async(function()
		local _, affected = awaitQuery([[UPDATE city_project_contributions c
			JOIN city_project_periods p ON p.project_key=c.project_key AND p.period_key=c.period_key
			SET c.claimed_at=CURRENT_TIMESTAMP
			WHERE c.project_key=? AND c.period_key=? AND c.account_id=?
				AND c.progress>=? AND c.claimed_at IS NULL AND p.progress>=?]],
			tostring(key), period, account.id,
			math.max(1, tonumber(definition.personalGoal) or 1),
			math.max(1, tonumber(definition.goal) or 1))
		if tonumber(affected or 0) == 1 then
			if not isElement(player) or not isPlayerLoggedIn(player) then
				awaitQuery("UPDATE city_project_contributions SET claimed_at=NULL WHERE project_key=? AND period_key=? AND account_id=? AND claimed_at IS NOT NULL",
					tostring(key), period, account.id)
				return
			end
			local baseReward = math.max(0, math.floor(tonumber(definition.rewardCents) or 0))
			local rewardMultiplier = type(getPlayerSkillRewardMultiplier) == "function"
				and getPlayerSkillRewardMultiplier(player, "city_projects") or 1
			local reward = math.floor(baseReward * rewardMultiplier)
			giveMoneyToPlayer(player, reward, "wspólny projekt miasta: " .. tostring(definition.label or key))
			if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(player, "city_projects", 30) end
			notifyPlayer(player, ("Wkład miasta zaliczony. Otrzymujesz %d,%02d zł."):format(
				math.floor(reward / 100), reward % 100), "success")
		elseif isElement(player) then
			notifyPlayer(player, "Miasto nie osiągnęło jeszcze celu albo Twój wkład jest za mały.", "info")
		end
		if isElement(player) then sendCityProjectsData(player) end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshCityProjects" then
		if checkRateLimit(player, "cityProjects", 1500) then sendCityProjectsData(player) end
		return
	end
	if action == "claimCityProject" then
		local account = getAccountForPlayer(player)
		if not account or not checkRateLimit(player, "claimCityProject", 1000) then return end
		claimCityProject(player, account, tostring(value or ""))
	end
end)
