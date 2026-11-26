local jailTimers = {}
local lastAssaultAt = {}

local function jailNow()
	return getRealTime().timestamp
end

function loadLawRecord(account, rows)
	if not rows then
		local reads = awaitQueries({
			{ sql = "INSERT IGNORE INTO law_records (account_id) VALUES (?)", params = { account.id } },
			{
				sql = "SELECT wanted_level, jail_until, last_crime FROM law_records WHERE account_id=? LIMIT 1",
				params = { account.id },
			},
		})
		rows = reads and reads[2] and reads[2].rows
	end
	local row = rows and rows[1]
	account.wantedLevel = row and tonumber(row.wanted_level) or 0
	account.jailUntil = row and tonumber(row.jail_until) or false
	account.lastCrime = row and row.last_crime or false
	return account
end

function getWantedLevel(player)
	local account = getAccountForPlayer(player)
	return account and tonumber(account.wantedLevel) or 0
end

local function persistLawRecord(account)
	async(function()
		awaitQuery(
			[[INSERT INTO law_records (account_id, wanted_level, jail_until, last_crime)
				VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE
				wanted_level=VALUES(wanted_level), jail_until=VALUES(jail_until), last_crime=VALUES(last_crime)]],
			account.id,
			account.wantedLevel or 0,
			account.jailUntil or nil,
			account.lastCrime or nil
		)
	end)
end

function addWantedLevel(player, levels, reason)
	local account = getAccountForPlayer(player)
	if not account or isPlayerOnFactionDuty(player, "police") then
		return false
	end
	local oldLevel = tonumber(account.wantedLevel) or 0
	account.wantedLevel = math.min(
		RPG_CONFIG.law.maxWantedLevel,
		oldLevel + math.max(1, math.floor(tonumber(levels) or 1))
	)
	account.lastCrime = tostring(reason or "Naruszenie prawa"):sub(1, RPG_CONFIG.law.crimeDescriptionMaxLength)
	if account.wantedLevel == oldLevel then
		return false
	end
	persistLawRecord(account)
	notifyPlayer(
		player,
		"Poszukiwany: " .. account.wantedLevel .. "/" .. RPG_CONFIG.law.maxWantedLevel .. " ★. Powód: " .. account.lastCrime,
		"error"
	)
	return true
end

local function stopJailTimer(player)
	local timer = jailTimers[player]
	if timer and isTimer(timer) then
		killTimer(timer)
	end
	jailTimers[player] = nil
end

local function releaseFromJail(player)
	stopJailTimer(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	account.jailUntil = false
	setElementFrozen(player, false)
	toggleAllControls(player, true)
	setElementInterior(player, 0)
	setElementDimension(player, 0)
	local position = RPG_CONFIG.law.jail.releasePosition
	setElementPosition(player, position[1], position[2], position[3])
	notifyPlayer(player, "Koniec kary. Możesz wrócić do miasta.", "success")
	persistLawRecord(account)
end

function applyJailIfNeeded(player, account)
	if not isElement(player) or not account then
		return false
	end
	local expiresAt = tonumber(account.jailUntil) or 0
	local remaining = expiresAt - jailNow()
	if remaining <= 0 then
		if expiresAt > 0 then
			account.jailUntil = false
			persistLawRecord(account)
		end
		return false
	end

	stopJailTimer(player)
	local jail = RPG_CONFIG.law.jail
	setElementInterior(player, jail.interior)
	setElementDimension(player, jail.dimension)
	setElementPosition(player, jail.position[1], jail.position[2], jail.position[3])
	setElementFrozen(player, true)
	toggleAllControls(player, false, true, false)
	notifyPlayer(player, "Odsiadujesz karę. Pozostało " .. math.ceil(remaining / 60) .. " min.", "error")
	jailTimers[player] = setTimer(function(target)
		if not isElement(target) then
			return
		end
		local current = getAccountForPlayer(target)
		if not current then
			return
		end
		if (tonumber(current.jailUntil) or 0) <= jailNow() then
			releaseFromJail(target)
		end
	end, RPG_CONFIG.law.jailUpdateIntervalMs, 0, player)
	return true
end

local function sendWantedList(player)
	if getFactionForPlayer(player) ~= "police" or not isPlayerOnFactionDuty(player, "police") then
		notifyPlayer(player, "Lista poszukiwanych jest dostępna policji na służbie.", "error")
		return
	end
	async(function()
		local rows = awaitQuery(
			([[SELECT l.account_id, a.username, l.wanted_level, l.last_crime
				FROM law_records l JOIN accounts a ON a.id=l.account_id
				WHERE l.wanted_level > 0 ORDER BY l.wanted_level DESC, a.username LIMIT %d]]):
				format(RPG_CONFIG.law.wantedListMaximumRows)
		)
		if not isElement(player) then
			return
		end
		for _, suspect in ipairs(rows or {}) do
			suspect.online = getOnlinePlayerByAccountId(suspect.account_id) ~= false
		end
		triggerClientEvent(player, "rpg:lawData", resourceRoot, rows or {})
	end)
end

local function findPlayerByName(name)
	if not name or name == "" then
		return false
	end
	return getPlayerFromName(name)
end

local function isNearSameWorld(first, second, distance)
	if not isElement(first) or not isElement(second)
		or getElementDimension(first) ~= getElementDimension(second)
		or getElementInterior(first) ~= getElementInterior(second)
	then
		return false
	end
	local x, y, z = getElementPosition(first)
	local tx, ty, tz = getElementPosition(second)
	return getDistanceBetweenPoints3D(x, y, z, tx, ty, tz) <= distance
end

local function findOnlineAccount(accountId)
	return getOnlinePlayerByAccountId(accountId)
end

local function issueFine(player, payload)
	local officer = getAccountForPlayer(player)
	if not officer or officer.faction ~= "police" or not isPlayerOnFactionDuty(player, "police") then
		notifyPlayer(player, "Mandaty moĹĽe wystawiaÄ‡ policjant na sĹ‚uĹĽbie.", "error")
		return
	end
	if not checkRateLimit(player, "policeFine", RPG_CONFIG.law.fineCooldownMs or 3000) then return end
	local targetId, amountCents, fineReason = tostring(payload or ""):match("^(%d+)|(%d+)|(.+)$")
	local target = findOnlineAccount(targetId)
	local reason = tostring(fineReason or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local cents = math.floor(tonumber(amountCents) or 0)
	if not target or target == player or not isNearSameWorld(player, target, RPG_CONFIG.law.fineDistance)
		or cents < RPG_CONFIG.law.fineMinimum or cents > RPG_CONFIG.law.fineMaximum
		or reason == "" or #reason > RPG_CONFIG.law.fineReasonMaxLength then
		notifyPlayer(player, "Wybierz osobę w pobliżu, podaj prawidłową kwotę i powód mandatu.", "error")
		return
	end
	local targetAccount = getAccountForPlayer(target)
	async(function()
		local _, affected = awaitQuery("UPDATE accounts SET money=money-? WHERE id=? AND money>=?",
			moneyToDatabase(cents), targetAccount.id, moneyToDatabase(cents))
		if not affected or affected < 1 then
			notifyPlayer(player, "Gracz nie ma wystarczającej gotówki.", "error")
			return
		end
		local _, inserted = awaitQuery(
			"INSERT INTO police_tickets (officer_account_id, target_account_id, amount, reason) VALUES (?, ?, ?, ?)",
			officer.id, targetAccount.id, moneyToDatabase(cents), reason)
		if not inserted or inserted < 1 then
			awaitQuery("UPDATE accounts SET money=money+? WHERE id=?", moneyToDatabase(cents), targetAccount.id)
			notifyPlayer(player, "Nie udało się zapisać mandatu.", "error")
			return
		end
		targetAccount.moneyCents = targetAccount.moneyCents - cents
		setPlayerMoney(target, math.floor(targetAccount.moneyCents / 100))
		triggerClientEvent(target, "rpg:moneyUpdated", resourceRoot, targetAccount.moneyCents, -cents, "mandat")
		grantPlayerSkillExperience(player, "police_fines", 10)
		local fineSkillLevel = type(getPlayerSkillLevel) == "function" and getPlayerSkillLevel(player, "police_fines") or 1
		local safetyContribution = 1 + math.floor(math.max(0, (tonumber(fineSkillLevel) or 1) - 1) / 10)
		trackCityProjectProgress(player, "city_safety", safetyContribution)
		notifyPlayer(target, "Mandat: " .. moneyToDatabase(cents) .. " zł. Powód: " .. reason, "error")
		notifyPlayer(player, "Mandat zapisano i pobrano należność.", "success")
	end)
end

local function arrestPlayer(player, targetId)
	if getFactionForPlayer(player) ~= "police" or not isPlayerOnFactionDuty(player, "police") then
		notifyPlayer(player, "Aresztować może policjant na służbie.", "error")
		return
	end
	local target = findOnlineAccount(targetId)
	if not target or target == player or not isNearSameWorld(player, target, RPG_CONFIG.law.arrestDistance)
		or not isPlayerRestrained(target) or getWantedLevel(target) < 1 then
		notifyPlayer(player, "Podejdź do zakutego, poszukiwanego gracza.", "error")
		return
	end
	local account = getAccountForPlayer(target)
	local wanted = getWantedLevel(target)
	local duration = wanted * RPG_CONFIG.law.secondsPerWantedLevel
	account.wantedLevel = 0
	account.jailUntil = jailNow() + duration
	account.lastCrime = false
	async(function()
		awaitQuery("UPDATE law_records SET wanted_level=0, jail_until=?, last_crime=NULL WHERE account_id=?",
			account.jailUntil, account.id)
	end)
	setElementFrozen(target, false)
	removePlayerRestraint(target)
	applyJailIfNeeded(target, account)
	local reward = math.floor(RPG_CONFIG.law.arrestRewardCents * getFactionServiceMultiplier(player)
		* getPlayerSkillRewardMultiplier(player, "police_arrest"))
	giveMoneyToPlayer(player, reward, "aresztowanie poszukiwanego")
	notifyPlayer(player, ("Aresztowano gracza na %d min. Premia: %s zĹ‚."):format(
		math.ceil(duration / 60), moneyToDatabase(reward)), "success")
	trackAchievementProgress(player, "law_enforcement", 1)
	grantPlayerSkillExperience(player, "police_arrest", 25)
	trackCityProjectProgress(player, "city_safety", 1)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshWanted" then
		sendWantedList(player)
		return
	end
	if action == "issuePoliceFine" then
		issueFine(player, value)
		return
	end
	if action == "arrestWantedPlayer" then
		arrestPlayer(player, value)
		return
	end
	if action == "setWaypointToPlayer" then
		if getFactionForPlayer(player) ~= "police" or not isPlayerOnFactionDuty(player, "police") then
			return
		end
		local target = findPlayerByName(tostring(value or ""))
		if not target or getWantedLevel(target) < 1 then
			return
		end
		local x, y, z = getElementPosition(target)
		triggerClientEvent(player, "rpg:lawWaypoint", resourceRoot, x, y, z)
	end
end)

addCommandHandler("wanted", function(player)
	if isPlayerLoggedIn(player) then
		sendWantedList(player)
	end
end)

addCommandHandler("mandat", function(player, _, targetName, amountText, ...)
	local target = findPlayerByName(targetName)
	local account = target and getAccountForPlayer(target)
	local amount = tonumber((amountText or ""):gsub(",", "."))
	local cents = amount and math.floor(amount * 100 + 0.5) or 0
	local reason = table.concat({ ... }, " ")
	issueFine(player, tostring(account and account.id or "") .. "|" .. tostring(cents) .. "|" .. reason)
end)

addCommandHandler("aresztuj", function(player, _, targetName)
	local target = findPlayerByName(targetName)
	local account = target and getAccountForPlayer(target)
	if not account then
		notifyPlayer(player, "Wybierz poszukiwana osobe z panelu frakcji F6.", "error")
		return
	end
	arrestPlayer(player, account.id)
end)

addEventHandler("onPlayerDamage", root, function(attacker)
	if not isElement(attacker) or getElementType(attacker) ~= "player" or attacker == source
		or not isPlayerLoggedIn(attacker) or isPlayerOnFactionDuty(attacker, "police")
	then
		return
	end
	local now = getTickCount()
	if (lastAssaultAt[attacker] or 0) + RPG_CONFIG.law.assaultCooldownMs > now then
		return
	end
	lastAssaultAt[attacker] = now
	addWantedLevel(attacker, RPG_CONFIG.law.assaultWanted, "Atak na gracza")
end)

addEventHandler("onPlayerWasted", root, function(killer)
	if isElement(killer) and getElementType(killer) == "player" and killer ~= source
		and isPlayerLoggedIn(killer) and not isPlayerOnFactionDuty(killer, "police")
	then
		addWantedLevel(killer, RPG_CONFIG.law.murderWanted, "Zabójstwo gracza")
	end
end)

addEventHandler("onPlayerSpawn", root, function()
	local account = getAccountForPlayer(source)
	if account and (tonumber(account.jailUntil) or 0) > jailNow() then
		applyJailIfNeeded(source, account)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	stopJailTimer(source)
	lastAssaultAt[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(jailTimers) do
		stopJailTimer(player)
		if isElement(player) then
			setElementFrozen(player, false)
			toggleAllControls(player, true)
		end
	end
end)
