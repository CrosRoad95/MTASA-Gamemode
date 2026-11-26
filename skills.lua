local function configuredSkill(skillKey)
	local catalog = RPG_CONFIG.skills and RPG_CONFIG.skills.catalog or {}
	local definition = catalog[tostring(skillKey or "")]
	if type(definition) ~= "table" then return false end
	if definition.domain ~= "faction" and definition.domain ~= "activity" then return false end
	return definition
end

local dirtySkillRows = {}
local inFlightSkillRows = {}
local skillUnpack = unpack or table.unpack

local function buildSkillUpsert(rows)
	local valueSlots, params = {}, {}
	for _, entry in ipairs(rows) do
		valueSlots[#valueSlots + 1] = "(?,?,?,?,?,?)"
		params[#params + 1] = entry.accountId
		params[#params + 1] = entry.skillKey
		params[#params + 1] = entry.domain
		params[#params + 1] = entry.progress.experience
		params[#params + 1] = entry.progress.level
		params[#params + 1] = entry.progress.actions
	end
	local sql = [[INSERT INTO account_skill_progress
		(account_id,skill_key,skill_domain,experience,level,actions_completed) VALUES ]] .. table.concat(valueSlots, ",") ..
		[[ ON DUPLICATE KEY UPDATE experience=VALUES(experience),level=VALUES(level),
		actions_completed=VALUES(actions_completed)]]
	return sql, params
end

local function flushDirtySkillRows()
	if not getDatabaseRuntimeMetrics().databaseReady then return end
	local batches = 0
	while batches < 5 do
		local rows, keys = {}, {}
		for key, entry in pairs(dirtySkillRows) do
			if not inFlightSkillRows[key] then
				rows[#rows + 1] = entry
				keys[#keys + 1] = key
				if #rows >= 100 then break end
			end
		end
		if #rows == 0 then return end
		for _, key in ipairs(keys) do inFlightSkillRows[key] = true end
		local sql, params = buildSkillUpsert(rows)
		async(function()
			local result = awaitQuery(sql, skillUnpack(params, 1, #params))
			for index, key in ipairs(keys) do
				inFlightSkillRows[key] = nil
				if result ~= false and dirtySkillRows[key] == rows[index] then
					dirtySkillRows[key] = nil
				end
			end
		end)
		batches = batches + 1
	end
end

function loadSkillProgressForAccount(account, rows)
	account.skillProgress = {}
	rows = rows or awaitQuery(
		"SELECT skill_key,experience,level,actions_completed FROM account_skill_progress WHERE account_id=?",
		account.id
	)
	for _, row in ipairs(rows or {}) do
		local key = tostring(row.skill_key)
		if configuredSkill(key) then
			local experience = math.max(0, tonumber(row.experience) or 0)
			local perLevel = math.max(1, tonumber(RPG_CONFIG.skills.experiencePerLevel) or 250)
			local maximum = math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50)
			account.skillProgress[key] = {
				experience = experience,
				level = math.min(maximum, math.floor(experience / perLevel) + 1),
				actions = math.max(0, tonumber(row.actions_completed) or 0),
			}
		end
	end
	return account.skillProgress
end

function getPlayerSkillLevel(player, skillKey)
	local account = getAccountForPlayer(player)
	local progress = account and account.skillProgress and account.skillProgress[tostring(skillKey)]
	return progress and tonumber(progress.level) or 1
end

function getPlayerSkillRewardMultiplier(player, skillKey)
	local level = getPlayerSkillLevel(player, skillKey)
	local rate = math.max(0, tonumber(RPG_CONFIG.skills.rewardBonusPercentPerLevel) or 0)
	return 1 + math.max(0, level - 1) * rate / 100
end

function grantPlayerSkillExperience(player, skillKey, amount)
	local account = getAccountForPlayer(player)
	local definition = configuredSkill(skillKey)
	amount = math.floor(tonumber(amount) or 0)
	if not account or not definition or amount < 1 then return false end

	account.skillProgress = account.skillProgress or {}
	local progress = account.skillProgress[skillKey] or { experience = 0, level = 1, actions = 0 }
	local oldLevel = tonumber(progress.level) or 1
	local perLevel = math.max(1, tonumber(RPG_CONFIG.skills.experiencePerLevel) or 250)
	local maximum = math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50)
	progress.experience = math.min(maximum * perLevel, (tonumber(progress.experience) or 0) + amount)
	progress.level = math.min(maximum, math.floor(progress.experience / perLevel) + 1)
	progress.actions = (tonumber(progress.actions) or 0) + 1
	account.skillProgress[skillKey] = progress

	local dirtyKey = tostring(account.id) .. ":" .. tostring(skillKey)
	dirtySkillRows[dirtyKey] = {
		accountId = account.id,
		skillKey = tostring(skillKey),
		domain = definition.domain,
		progress = { experience = progress.experience, level = progress.level, actions = progress.actions },
	}

	if isElement(player) then
		triggerClientEvent(player, "rpg:skillProgress", resourceRoot, tostring(skillKey), progress)
		if progress.level > oldLevel then
			notifyPlayer(player, ("Rozwinięto umiejętność %s do poziomu %d."):format(definition.label, progress.level), "success")
		end
	end
	return progress
end

function grantSkillExperienceToAccount(accountId, skillKey, amount)
	accountId = math.floor(tonumber(accountId) or 0)
	skillKey = tostring(skillKey or "")
	amount = math.floor(tonumber(amount) or 0)
	local definition = configuredSkill(skillKey)
	if accountId < 1 or not definition or amount < 1 then return false end
	local player = type(getOnlinePlayerByAccountId) == "function" and getOnlinePlayerByAccountId(accountId) or false
	if player then return grantPlayerSkillExperience(player, skillKey, amount) end

	local perLevel = math.max(1, tonumber(RPG_CONFIG.skills.experiencePerLevel) or 250)
	local maximum = math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50)
	local maximumExperience = maximum * perLevel
	local dirtyKey = tostring(accountId) .. ":" .. skillKey
	local pending = dirtySkillRows[dirtyKey]
	if pending and pending.progress then
		local experience = math.min(maximumExperience, (tonumber(pending.progress.experience) or 0) + amount)
		dirtySkillRows[dirtyKey] = {
			accountId = accountId, skillKey = skillKey, domain = definition.domain,
			progress = {
				experience = experience,
				level = math.min(maximum, math.floor(experience / perLevel) + 1),
				actions = (tonumber(pending.progress.actions) or 0) + 1,
			},
		}
		return true
	end
	async(function()
		awaitQuery([[INSERT INTO account_skill_progress
			(account_id,skill_key,skill_domain,experience,level,actions_completed)
			VALUES (?,?,?,LEAST(?,?),LEAST(FLOOR(LEAST(?,?)/?)+1,?),1)
			ON DUPLICATE KEY UPDATE
				level=LEAST(?,FLOOR(LEAST(?,experience+VALUES(experience))/?)+1),
				experience=LEAST(?,experience+VALUES(experience)),
				actions_completed=actions_completed+1]],
			accountId, skillKey, definition.domain, amount, maximumExperience,
			amount, maximumExperience, perLevel, maximum,
			maximum, maximumExperience, perLevel, maximumExperience)
	end)
	return true
end

setTimer(flushDirtySkillRows, 1000, 0)

addEventHandler("onResourceStop", resourceRoot, function()
	local rows = {}
	for _, entry in pairs(dirtySkillRows) do
		rows[#rows + 1] = entry
	end
	for first = 1, #rows, 100 do
		local batch = {}
		for index = first, math.min(#rows, first + 99) do batch[#batch + 1] = rows[index] end
		local sql, params = buildSkillUpsert(batch)
		executeQueryImmediately(sql, skillUnpack(params, 1, #params))
	end
end)
