local function clampNeed(value)
	return math.max(0, math.min(RPG_CONFIG.survival.maximum, math.floor(tonumber(value) or 0)))
end

local dirtyNeeds = {}
local needsFlushBusy = false

function getPlayerNeeds(player)
	local account = getAccountForPlayer(player)
	return account and account.needs or false
end

local function persistNeeds(account)
	if not account or not account.needs then
		return
	end
	local accountId = tonumber(account.id)
	if not accountId then return end
	dirtyNeeds[accountId] = {
		accountId = accountId,
		hunger = clampNeed(account.needs.hunger),
		thirst = clampNeed(account.needs.thirst),
	}
end

local function flushNeedsBatch(immediate)
	if needsFlushBusy and not immediate then return end
	local ids, rows, params = {}, {}, {}
	for accountId, needs in pairs(dirtyNeeds) do
		ids[#ids + 1] = accountId
		rows[#rows + 1] = "(?,?,?)"
		params[#params + 1] = needs.accountId
		params[#params + 1] = needs.hunger
		params[#params + 1] = needs.thirst
		if #ids >= 100 then break end
	end
	if #ids == 0 then return end
	local sql = "INSERT INTO account_needs (account_id,hunger,thirst) VALUES " .. table.concat(rows, ",") ..
		" ON DUPLICATE KEY UPDATE hunger=VALUES(hunger),thirst=VALUES(thirst)"
	if immediate then
		if executeQueryImmediately(sql, unpack(params)) then
			for _, accountId in ipairs(ids) do dirtyNeeds[accountId] = nil end
		end
		return
	end
	local snapshot = {}
	for _, accountId in ipairs(ids) do snapshot[accountId] = dirtyNeeds[accountId] end
	needsFlushBusy = true
	async(function()
		local result = awaitQuery(sql, unpack(params))
		if result ~= false then
			for _, accountId in ipairs(ids) do
				if dirtyNeeds[accountId] == snapshot[accountId] then dirtyNeeds[accountId] = nil end
			end
		end
		needsFlushBusy = false
		if next(dirtyNeeds) then
			setTimer(function() flushNeedsBatch(false) end, result == false and 5000 or 50, 1)
		end
	end)
end

setTimer(function() flushNeedsBatch(false) end, 5000, 0)

local function sendNeeds(player)
	local needs = getPlayerNeeds(player)
	if not needs or not isElement(player) then
		return
	end
	triggerClientEvent(player, "rpg:needsData", resourceRoot, needs.hunger, needs.thirst)
end

function adjustPlayerNeed(player, name, amount)
	local account = getAccountForPlayer(player)
	local needs = account and account.needs
	local config = RPG_CONFIG.survival
	if not needs or not config or not config.enabled then
		return false
	end
	if name ~= "hunger" and name ~= "thirst" then
		return false
	end
	local before = clampNeed(needs[name])
	local after = clampNeed(before + (tonumber(amount) or 0))
	if after == before then
		return false
	end
	needs[name] = after
	persistNeeds(account)
	sendNeeds(player)
	return true
end

local survivalTickMs = math.max(250, tonumber(RPG_CONFIG.survival.tickMs) or 60000)
local survivalSweepSegments = math.max(1, math.min(12, math.floor(survivalTickMs / 250)))
local survivalBatchIntervalMs = math.max(250, math.floor(survivalTickMs / survivalSweepSegments))
local survivalPlayers = {}
local survivalPlayerCursor = 1
local lastNeedsProcessedAt = {}

function initializePlayerNeedsDecayClock(player)
	if isElement(player) then lastNeedsProcessedAt[player] = getTickCount() end
end

setTimer(function()
	local config = RPG_CONFIG.survival
	if not config or not config.enabled then
		return
	end
	if survivalPlayerCursor > #survivalPlayers then
		survivalPlayers = getElementsByType("player")
		survivalPlayerCursor = 1
	end
	local playerCount = #survivalPlayers
	if playerCount == 0 then return end
	local batchSize = math.max(1, math.ceil(playerCount / survivalSweepSegments))
	local lastIndex = math.min(playerCount, survivalPlayerCursor + batchSize - 1)
	local now = getTickCount()
	for index = survivalPlayerCursor, lastIndex do
		local player = survivalPlayers[index]
		local account = isElement(player) and getAccountForPlayer(player)
		local lastProcessed = lastNeedsProcessedAt[player] or now
		local timerWrapped = now < lastProcessed
		local elapsedTicks = timerWrapped and 1 or math.floor((now - lastProcessed) / survivalTickMs)
		if account and account.needs and elapsedTicks > 0 then
			lastNeedsProcessedAt[player] = timerWrapped and now or (lastProcessed + elapsedTicks * survivalTickMs)
			local needs = account.needs
			local wasCritical = needs.hunger <= 0 or needs.thirst <= 0
			local hunger = clampNeed(needs.hunger - config.decay.hungerPerTick * elapsedTicks)
			local thirst = clampNeed(needs.thirst - config.decay.thirstPerTick * elapsedTicks)
			local changed = hunger ~= needs.hunger or thirst ~= needs.thirst
			needs.hunger = hunger
			needs.thirst = thirst
			if changed then
				persistNeeds(account)
				sendNeeds(player)
			end
			if hunger <= 0 or thirst <= 0 then
				local damage = math.max(0, tonumber(config.healthLossAtZero) or 0) * elapsedTicks
				if damage > 0 and not isPedDead(player) then
					setElementHealth(player, math.max(0, getElementHealth(player) - damage))
				end
				if not wasCritical then
					notifyPlayer(player, "Twoja postać jest osłabiona. Zjedz lub napij się.", "error")
				end
			end
		end
	end
	survivalPlayerCursor = lastIndex + 1
end, survivalBatchIntervalMs, 0)

addEventHandler("onPlayerQuit", root, function()
	local account = getAccountForPlayer(source)
	if account then flushNeedsBatch(false) end
	lastNeedsProcessedAt[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	while next(dirtyNeeds) do
		local before = 0
		for _ in pairs(dirtyNeeds) do before = before + 1 end
		flushNeedsBatch(true)
		local after = 0
		for _ in pairs(dirtyNeeds) do after = after + 1 end
		if after >= before then break end
	end
end)
