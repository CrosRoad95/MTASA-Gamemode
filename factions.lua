local dutyVehicles = {}
local restrainedPlayers = {}
local factionServiceCache = {}
local factionDutyClocks = {}
local dirtyFactionServiceSeconds = {}
local factionServiceFlushRunning = false

local function getServiceWeek(timestamp)
	timestamp = tonumber(timestamp) or getRealTime().timestamp
	local realTime = getRealTime(timestamp)
	local daysSinceMonday = (realTime.weekday + 6) % 7
	local secondsToday = realTime.hour * 3600 + realTime.minute * 60 + realTime.second
	local startTimestamp = timestamp - daysSinceMonday * 86400 - secondsToday
	local start = getRealTime(startTimestamp)
	return ("%04d-%02d-%02d"):format(start.year + 1900, start.month + 1, start.monthday), startTimestamp, startTimestamp + 7 * 86400
end

local function getServiceMultiplier(seconds)
	local minutes = math.floor((tonumber(seconds) or 0) / 60)
	local multiplier = 1
	for _, tier in ipairs(RPG_CONFIG.factions.serviceBonusTiers or {}) do
		if minutes >= (tonumber(tier.minutes) or math.huge) then
			multiplier = math.max(multiplier, tonumber(tier.multiplier) or 1)
		end
	end
	return multiplier
end

local function persistFactionServiceSeconds(accountId, faction, weekKey, seconds)
	accountId = tonumber(accountId)
	seconds = math.max(0, math.floor(tonumber(seconds) or 0))
	if not accountId or not faction or not weekKey or seconds < 1 then return end
	local key = tostring(accountId) .. ":" .. tostring(faction) .. ":" .. tostring(weekKey)
	local row = dirtyFactionServiceSeconds[key]
	if row then
		row.seconds = row.seconds + seconds
	else
		dirtyFactionServiceSeconds[key] = {
			accountId = accountId, faction = tostring(faction), weekKey = tostring(weekKey), seconds = seconds,
		}
	end
end

local function takeFactionServiceBatch()
	local batch = {}
	for key, row in pairs(dirtyFactionServiceSeconds) do
		dirtyFactionServiceSeconds[key] = nil
		batch[#batch + 1] = row
		if #batch >= 100 then break end
	end
	return batch
end

local function restoreFactionServiceBatch(batch)
	for _, row in ipairs(batch) do
		local key = tostring(row.accountId) .. ":" .. row.faction .. ":" .. row.weekKey
		local current = dirtyFactionServiceSeconds[key]
		if current then current.seconds = current.seconds + row.seconds
		else dirtyFactionServiceSeconds[key] = row end
	end
end

local function buildFactionServiceUpsert(batch)
	local slots, params = {}, {}
	for _, row in ipairs(batch) do
		slots[#slots + 1] = "(?,?,?,?)"
		params[#params + 1] = row.accountId
		params[#params + 1] = row.faction
		params[#params + 1] = row.weekKey
		params[#params + 1] = row.seconds
	end
	return [[INSERT INTO faction_service_time (account_id,faction,week_start,seconds) VALUES ]] .. table.concat(slots, ",") ..
		" ON DUPLICATE KEY UPDATE seconds=seconds+VALUES(seconds)", params
end

local function flushFactionServiceTimeBatch(immediate)
	if factionServiceFlushRunning and not immediate then return end
	if not immediate then
		local runtime = getDatabaseRuntimeMetrics()
		if not runtime or not runtime.databaseReady then return end
	end
	local batch = takeFactionServiceBatch()
	if #batch == 0 then return end
	local sql, params = buildFactionServiceUpsert(batch)
	if immediate then
		if not executeQueryImmediately(sql, unpack(params)) then restoreFactionServiceBatch(batch) end
		while next(dirtyFactionServiceSeconds) do
			local nextBatch = takeFactionServiceBatch()
			local nextSql, nextParams = buildFactionServiceUpsert(nextBatch)
			if not executeQueryImmediately(nextSql, unpack(nextParams)) then
				restoreFactionServiceBatch(nextBatch)
				break
			end
		end
		return
	end
	factionServiceFlushRunning = true
	async(function()
		local result = awaitQuery(sql, unpack(params))
		if result == false then restoreFactionServiceBatch(batch) end
		factionServiceFlushRunning = false
		if result == false then
			setTimer(function() flushFactionServiceTimeBatch(false) end, 5000, 1)
		elseif next(dirtyFactionServiceSeconds) then
			setTimer(function() flushFactionServiceTimeBatch(false) end, 50, 1)
		end
	end)
end

function getFactionServiceMultiplier(player)
	local key = getServiceWeek(getRealTime().timestamp)
	local cache = factionServiceCache[player]
	local faction = getFactionForPlayer(player)
	local seconds = cache and cache.weekStart == key and cache.faction == faction and cache.seconds or 0
	local clock = factionDutyClocks[player]
	if clock and clock.weekStart == key and clock.faction == faction then
		seconds = seconds + math.floor(math.max(0, getTickCount() - clock.lastTick) / 1000)
	end
	return getServiceMultiplier(seconds)
end

local function sendFactionServiceData(player)
	local account = getAccountForPlayer(player)
	if not account then return end
	if not account.faction then
		triggerClientEvent(player, "rpg:factionServiceData", resourceRoot, false)
		return
	end
	local weekKey = getServiceWeek(getRealTime().timestamp)
	local cache = factionServiceCache[player]
	if not cache or cache.weekStart ~= weekKey or cache.faction ~= account.faction then
		cache = { weekStart = weekKey, faction = account.faction, seconds = 0, loaded = false, loading = false }
		factionServiceCache[player] = cache
	end
	local function sendData()
		local seconds = cache.seconds
		local clock = factionDutyClocks[player]
		if clock and clock.weekStart == weekKey then
			seconds = seconds + math.floor(math.max(0, getTickCount() - clock.lastTick) / 1000)
		end
		local nextTier
		local minutes = math.floor(seconds / 60)
		for _, tier in ipairs(RPG_CONFIG.factions.serviceBonusTiers or {}) do
			if minutes < (tonumber(tier.minutes) or 0) then
				nextTier = { minutes = tonumber(tier.minutes), multiplier = tonumber(tier.multiplier) }
				break
			end
		end
		triggerClientEvent(player, "rpg:factionServiceData", resourceRoot, {
			weekStart = weekKey,
			seconds = seconds,
			minutes = minutes,
			multiplier = getServiceMultiplier(seconds),
			nextTier = nextTier,
			onDuty = isPlayerOnFactionDuty(player, account.faction),
		})
	end
	if cache.loaded then
		sendData()
		return
	end
	if cache.loading then return end
	cache.loading = true
	async(function()
		local rows = awaitQuery("SELECT seconds FROM faction_service_time WHERE account_id=? AND faction=? AND week_start=?",
			account.id, account.faction, weekKey)
		if not isElement(player) or factionServiceCache[player] ~= cache then
			for _, pending in ipairs(cache.pending or {}) do
				persistFactionServiceSeconds(account.id, cache.faction, pending.weekStart, pending.seconds)
			end
			return
		end
		cache.seconds = rows and rows[1] and tonumber(rows[1].seconds) or 0
		local pendingKey = tostring(account.id) .. ":" .. tostring(account.faction) .. ":" .. tostring(weekKey)
		local pendingWrite = dirtyFactionServiceSeconds[pendingKey]
		if pendingWrite then cache.seconds = cache.seconds + pendingWrite.seconds end
		cache.loaded = true
		cache.loading = false
		for _, pending in ipairs(cache.pending or {}) do
			cache.seconds = cache.seconds + pending.seconds
			persistFactionServiceSeconds(account.id, cache.faction, pending.weekStart, pending.seconds)
		end
		cache.pending = {}
		sendData()
	end)
end

local function settleFactionDutyTime(player, nowTick, nowTimestamp)
	local clock = factionDutyClocks[player]
	local account = getAccountForPlayer(player)
	if not clock or not account then return end
	nowTick = tonumber(nowTick) or getTickCount()
	local seconds = math.floor(math.max(0, nowTick - clock.lastTick) / 1000)
	if seconds < 1 then return end
	clock.lastTick = clock.lastTick + seconds * 1000
	nowTimestamp = tonumber(nowTimestamp) or getRealTime().timestamp
	local cursor = nowTimestamp - seconds
	local remaining = seconds
	local increments = {}
	while remaining > 0 do
		local weekKey, _, nextWeek = getServiceWeek(cursor)
		local amount = math.min(remaining, math.max(1, nextWeek - cursor))
		increments[weekKey] = (increments[weekKey] or 0) + amount
		cursor = cursor + amount
		remaining = remaining - amount
	end
	clock.weekStart = getServiceWeek(getRealTime().timestamp)
	for weekKey, amount in pairs(increments) do
		local cache = factionServiceCache[player]
		if cache and cache.weekStart == weekKey and cache.faction == clock.faction then
			cache.seconds = cache.seconds + amount
			if cache.loading then
				cache.pending = cache.pending or {}
				cache.pending[#cache.pending + 1] = { weekStart = weekKey, seconds = amount }
			elseif cache.loaded then
				persistFactionServiceSeconds(account.id, clock.faction, weekKey, amount)
			end
		else
			persistFactionServiceSeconds(account.id, clock.faction, weekKey, amount)
		end
	end
end

local function startFactionDutyClock(player)
	local timestamp = getRealTime().timestamp
	factionDutyClocks[player] = {
		lastTick = getTickCount(),
		weekStart = getServiceWeek(timestamp),
		faction = getFactionForPlayer(player),
	}
	sendFactionServiceData(player)
end

function isPlayerRestrained(player)
	return restrainedPlayers[player] ~= nil
end

function removePlayerRestraint(player)
	if not restrainedPlayers[player] then
		return false
	end
	restrainedPlayers[player] = nil
	if isElement(player) then
		setElementFrozen(player, false)
	end
	return true
end

function isPlayerOnFactionDuty(player, factionKey)
	local vehicle = dutyVehicles[player]
	return getFactionForPlayer(player) == factionKey and vehicle and isElement(vehicle) or false
end

function getFactionDutyPlayers(factionKey)
	local players = {}
	for player in pairs(dutyVehicles) do
		local isOnDuty = factionKey and isPlayerOnFactionDuty(player, factionKey)
			or not factionKey and dutyVehicles[player] and isElement(dutyVehicles[player])
		if isElement(player) and isOnDuty then
			players[#players + 1] = player
		end
	end
	return players
end

local function toggleFactionDuty(player)
	if not isPlayerLoggedIn(player) then
		return false
	end
	local faction = getFactionForPlayer(player)
	if not faction then
		notifyPlayer(player, "Nie należysz do frakcji.", "error")
		return false
	end
	local vehicle = dutyVehicles[player]
	if vehicle and isElement(vehicle) then
		settleFactionDutyTime(player)
		factionDutyClocks[player] = nil
		destroyElement(vehicle)
		dutyVehicles[player] = nil
		if syncFireIncidentsForPlayer then syncFireIncidentsForPlayer(player) end
		sendFactionServiceData(player)
		notifyPlayer(player, "Zakończono służbę.", "success")
		sendPlayerProfile(player)
		return true
	end
	local spawn = RPG_CONFIG.factions[faction].spawn
	local offset = RPG_CONFIG.factions.serviceSpawnOffset
	vehicle = createVehicle(
		RPG_CONFIG.factions[faction].serviceModel,
		spawn.x + offset[1], spawn.y + offset[2], spawn.z + offset[3],
		0, 0, spawn.rotation
	)
	if not vehicle then
		notifyPlayer(player, "Nie udało się utworzyć pojazdu służbowego.", "error")
		return false
	end
	dutyVehicles[player] = vehicle
	startFactionDutyClock(player)
	warpPedIntoVehicle(player, vehicle)
	if syncFireIncidentsForPlayer then syncFireIncidentsForPlayer(player) end
	notifyPlayer(player, "Rozpoczęto służbę: " .. RPG_CONFIG.factions[faction].label .. ".", "success")
	sendPlayerProfile(player)
	return true
end

local function sendFactionRadio(player, message)
	local faction = getFactionForPlayer(player)
	message = tostring(message or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if not faction or not dutyVehicles[player] or message == "" then
		notifyPlayer(player, "Radio frakcyjne działa podczas służby.", "error")
		return false
	end
	if not checkRateLimit(player, "factionRadio", RPG_CONFIG.factions.radioCooldownMs) then
		return false
	end
	message = message:sub(1, RPG_CONFIG.factions.radioMessageMaxLength)
	for _, target in ipairs(getFactionDutyPlayers(faction)) do
		outputChatBox(
			"[SŁUŻBA] " .. getPlayerName(player) .. ": " .. message,
			target,
			RPG_CONFIG.factions.factionsChatColor[1],
			RPG_CONFIG.factions.factionsChatColor[2],
			RPG_CONFIG.factions.factionsChatColor[3]
		)
	end
	return true
end

local function findOnlineAccount(accountId)
	return getOnlinePlayerByAccountId(accountId)
end

local function isNearInSameWorld(first, second, distance)
	if not isElement(first) or not isElement(second)
		or getElementDimension(first) ~= getElementDimension(second)
		or getElementInterior(first) ~= getElementInterior(second) then
		return false
	end
	local x, y, z = getElementPosition(first)
	local tx, ty, tz = getElementPosition(second)
	return getDistanceBetweenPoints3D(x, y, z, tx, ty, tz) <= distance
end

local function sendFactionTargets(player)
	local faction = getFactionForPlayer(player)
	if not faction or not dutyVehicles[player] then return end
	if not checkRateLimit(player, "factionTargetRefresh", 800) then return end
	local px, py, pz = getElementPosition(player)
	local rows = {}
	local nearbyPlayers = getElementsWithinRange(px, py, pz, 25, "player",
		getElementInterior(player), getElementDimension(player))
	for _, target in ipairs(nearbyPlayers or {}) do
		if target ~= player and isPlayerLoggedIn(target)
			and getElementDimension(target) == getElementDimension(player)
			and getElementInterior(target) == getElementInterior(player) then
			local x, y, z = getElementPosition(target)
			local distance = getDistanceBetweenPoints3D(px, py, pz, x, y, z)
			if distance <= 25 then
				local account = getAccountForPlayer(target)
				local vehicle = getPedOccupiedVehicle(target)
				local isDriver = vehicle and getPedOccupiedVehicleSeat(target) == 0
				rows[#rows + 1] = {
					id = account.id,
					name = getPlayerName(target),
					distance = math.floor(distance + 0.5),
					wanted = getWantedLevel(target),
					restrained = isPlayerRestrained(target),
					health = math.floor(getElementHealth(target) + 0.5),
					vehicleName = vehicle and getVehicleName(vehicle) or false,
					towEligible = isDriver and isPrivateVehicleEligibleForImpound(vehicle, target) or false,
				}
			end
		end
	end
	table.sort(rows, function(a, b) return a.distance < b.distance end)
	triggerClientEvent(player, "rpg:factionTargets", resourceRoot, rows)
end

local function treatPlayer(player, targetId)
	if getFactionForPlayer(player) ~= "ems" or not dutyVehicles[player] then
		notifyPlayer(player, "Ratownik musi byÄ‡ na sĹ‚uĹĽbie.", "error")
		return
	end
	if not checkRateLimit(player, "factionTreatment", RPG_CONFIG.factions.treatmentCooldownMs) then return end
	local target = findOnlineAccount(targetId)
	if not target or target == player or not isNearInSameWorld(player, target, RPG_CONFIG.factions.treatmentDistance) then
		notifyPlayer(player, "Pacjent musi byÄ‡ w pobliĹĽu.", "error")
		return
	end
	local previousHealth = getElementHealth(target)
	local treatmentSkill = getPlayerSkillLevel(player, "ems_treatment")
	local treatmentBonus = math.floor(math.max(0, treatmentSkill - 1) / 5) * 2
	local newHealth = math.min(RPG_CONFIG.gameplay.health.maximum,
		previousHealth + RPG_CONFIG.gameplay.health.factionTreatmentRestore + treatmentBonus)
	if newHealth <= previousHealth then
		notifyPlayer(player, "Pacjent nie potrzebuje teraz pomocy.", "info")
		return
	end
	setElementHealth(target, newHealth)
	local reward = math.floor(RPG_CONFIG.factions.emsTreatmentRewardCents * getFactionServiceMultiplier(player)
		* getPlayerSkillRewardMultiplier(player, "ems_treatment"))
	giveMoneyToPlayer(player, reward, "pomoc medyczna")
	notifyPlayer(target, "Ratownik udzieliĹ‚ Ci pomocy.", "success")
	notifyPlayer(player, ("Udzielono pomocy. Premia: %s zĹ‚."):format(moneyToDatabase(reward)), "success")
	trackAchievementProgress(player, "paramedic_heal", 1)
	if recordWorkJobProgress then recordWorkJobProgress(player, "paramedic", 1) end
	grantPlayerSkillExperience(player, "ems_treatment", 25)
	trackCityProjectProgress(player, "city_safety", 1)
end

local function toggleRestraint(player, targetId)
	if getFactionForPlayer(player) ~= "police" or not dutyVehicles[player] then
		notifyPlayer(player, "Policjant musi byÄ‡ na sĹ‚uĹĽbie.", "error")
		return
	end
	local target = findOnlineAccount(targetId)
	if not target or target == player or getWantedLevel(target) < 1
		or not isNearInSameWorld(player, target, RPG_CONFIG.factions.handcuffDistance) then
		notifyPlayer(player, "PodejdĹş do poszukiwanej osoby.", "error")
		return
	end
	if restrainedPlayers[target] then
		removePlayerRestraint(target)
		notifyPlayer(target, "Policjant zdjÄ…Ĺ‚ kajdanki.", "success")
		notifyPlayer(player, "ZdjÄ™to kajdanki.", "success")
		return
	end
	restrainedPlayers[target] = getAccountForPlayer(player).id
	setElementFrozen(target, true)
	notifyPlayer(target, "ZostaĹ‚eĹ› zatrzymany. Policjant zaĹ‚oĹĽyĹ‚ Ci kajdanki.", "error")
	notifyPlayer(player, "Zatrzymano gracza.", "success")
end

local function towPlayerVehicle(player, targetId)
	if getFactionForPlayer(player) ~= "police" or not dutyVehicles[player] then
		notifyPlayer(player, "Policjant musi byÄ‡ na sĹ‚uĹĽbie.", "error")
		return
	end
	if not checkRateLimit(player, "factionTow", RPG_CONFIG.factions.towCooldownMs) then return end
	local target = findOnlineAccount(targetId)
	local vehicle = target and getPedOccupiedVehicle(target)
	if not target or not vehicle or getPedOccupiedVehicleSeat(target) ~= 0
		or not isNearInSameWorld(player, target, RPG_CONFIG.factions.towDistance)
		or not isPrivateVehicleEligibleForImpound(vehicle, target) then
		notifyPlayer(player, "W pobliĹĽu musi byÄ‡ kierowca w swoim prywatnym pojeĹşdzie.", "error")
		return
	end
	for _, occupant in pairs(getVehicleOccupants(vehicle) or {}) do
		if occupant ~= target then
			notifyPlayer(player, "Pojazd musi byÄ‡ pusty poza kierowcÄ….", "error")
			return
		end
	end
	if not impoundPrivateVehicle(vehicle, target) then
		notifyPlayer(player, "Nie udaĹ‚o siÄ™ odholowaÄ‡ tego pojazdu.", "error")
		return
	end
	notifyPlayer(target, "Policja odholowaĹ‚a TwĂłj pojazd do garaĹĽu.", "error")
	notifyPlayer(player, "Pojazd odholowano do garaĹĽu.", "success")
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, factionKey)
	if action == "toggleFactionDuty" then
		toggleFactionDuty(player)
		return
	elseif action == "factionRadio" then
		sendFactionRadio(player, factionKey)
		return
	elseif action == "refreshFactionTargets" then
		sendFactionTargets(player)
		return
	elseif action == "refreshFactionService" then
		if checkRateLimit(player, "factionServiceRefresh", 1000) then
			sendFactionServiceData(player)
		end
		return
	elseif action == "treatFactionTarget" then
		treatPlayer(player, factionKey)
		return
	elseif action == "toggleTargetRestraint" then
		toggleRestraint(player, factionKey)
		return
	elseif action == "towFactionTarget" then
		towPlayerVehicle(player, factionKey)
		return
	elseif action ~= "joinFaction" then
		return
	end

	local faction = tostring(factionKey or "")
	local definition = RPG_CONFIG.factions[faction]
	local account = getAccountForPlayer(player)
	if not definition then
		return
	end
	if account.faction then
		notifyPlayer(player, "Najpierw opuść obecną frakcję przez administrację.", "error")
		return
	end

	async(function()
		awaitQuery(
			"INSERT INTO faction_applications (account_id, faction, status) VALUES (?, ?, 'pending') ON DUPLICATE KEY UPDATE status='pending', reviewed_by=NULL, created_at=CURRENT_TIMESTAMP",
			account.id,
			faction
		)
		notifyPlayer(player, "Podanie do frakcji " .. definition.label .. " zapisane.", "success")
	end)
end)

addCommandHandler("duty", toggleFactionDuty)

addCommandHandler("fcall", function(player, _, ...)
	sendFactionRadio(player, table.concat({ ... }, " "))
end)

addCommandHandler("heal", function(player, _, targetName)
	local target = targetName and getPlayerFromName(targetName)
	local account = target and getAccountForPlayer(target)
	if not account then
		notifyPlayer(player, "Wybierz pacjenta z panelu frakcji F6.", "error")
		return
	end
	treatPlayer(player, account.id)
end)

addCommandHandler("odholuj", function(player, _, targetName)
	local target = targetName and getPlayerFromName(targetName)
	local account = target and getAccountForPlayer(target)
	if not account then
		notifyPlayer(player, "Uzyj panelu F6 -> Frakcje, aby wybrac kierowce.", "error")
		return
	end
	towPlayerVehicle(player, account.id)
end)

addCommandHandler("kajdanki", function(player, _, targetName)
	local target = targetName and getPlayerFromName(targetName)
	local account = target and getAccountForPlayer(target)
	if not account then
		notifyPlayer(player, "Wybierz osobe z panelu interwencji F6.", "error")
		return
	end
	toggleRestraint(player, account.id)
end)

addEventHandler("onPlayerWasted", root, function()
	if restrainedPlayers[source] then
		restrainedPlayers[source] = nil
		setElementFrozen(source, false)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	settleFactionDutyTime(source)
	flushFactionServiceTimeBatch(false)
	factionDutyClocks[source] = nil
	factionServiceCache[source] = nil
	restrainedPlayers[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, player in ipairs(getElementsByType("player")) do
		settleFactionDutyTime(player)
	end
	flushFactionServiceTimeBatch(true)
	for target in pairs(restrainedPlayers) do
		if isElement(target) then
			setElementFrozen(target, false)
		end
	end
end)

function stopPlayerFactionDuty(player)
	settleFactionDutyTime(player)
	factionDutyClocks[player] = nil
	local vehicle = dutyVehicles[player]
	if vehicle and isElement(vehicle) then
		destroyElement(vehicle)
	end
	dutyVehicles[player] = nil
	if syncFireIncidentsForPlayer then syncFireIncidentsForPlayer(player) end
end

setTimer(function()
	for _, player in ipairs(getFactionDutyPlayers()) do
		if isPlayerLoggedIn(player) then
			settleFactionDutyTime(player)
		end
	end
	flushFactionServiceTimeBatch(false)
end, RPG_CONFIG.factions.serviceTimeSaveIntervalMs, 0)
