local pendingCalls = {}
local lastDispatchRecipients = {}

local function findOnlineAccount(accountId)
	return getOnlinePlayerByAccountId(accountId)
end

local function dispatchRows()
	local config = RPG_CONFIG.emergencyCalls
	return awaitReadQuery(
		([[SELECT c.id, c.caller_account_id, c.responder_account_id, c.service,
			c.description, c.pos_x, c.pos_y, c.pos_z, c.interior_id, c.dimension_id,
			c.status, c.created_at, caller.username AS caller_name,
			responder.username AS responder_name
			FROM service_calls c
			JOIN accounts caller ON caller.id=c.caller_account_id
			LEFT JOIN accounts responder ON responder.id=c.responder_account_id
			WHERE c.status IN ('open','accepted')
			AND c.created_at >= CURRENT_TIMESTAMP - INTERVAL %d MINUTE
			ORDER BY c.created_at DESC LIMIT %d]]):format(config.listWindowMinutes, config.maximumListRows)
	)
end

function sendDispatchData(player)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	async(function()
		local rows = dispatchRows()
		if not isElement(player) then
			return
		end
		local calls = {}
		for _, row in ipairs(rows or {}) do
			local service = row.service
			calls[#calls + 1] = {
				id = tonumber(row.id),
				callerAccountId = tonumber(row.caller_account_id),
				responderAccountId = tonumber(row.responder_account_id),
				callerName = row.caller_name,
				responderName = row.responder_name,
				service = service,
				serviceLabel = RPG_CONFIG.emergencyCalls.services[service] or service,
				description = row.description,
				x = tonumber(row.pos_x),
				y = tonumber(row.pos_y),
				z = tonumber(row.pos_z),
				interior = tonumber(row.interior_id) or 0,
				dimension = tonumber(row.dimension_id) or 0,
				status = row.status,
				createdAt = row.created_at,
				canRespond = isPlayerOnFactionDuty(player, service) == true,
				isCaller = tonumber(row.caller_account_id) == account.id,
				isAssigned = tonumber(row.responder_account_id) == account.id,
			}
		end
		triggerClientEvent(player, "rpg:dispatchData", resourceRoot, calls)
	end)
end

local function broadcastDispatchData()
	async(function()
		local rows = dispatchRows()
		if rows == false then return end
		local dutyPlayersByService, recipients = {}, {}
		for player in pairs(lastDispatchRecipients) do
			if isElement(player) and getAccountForPlayer(player) then recipients[player] = true end
		end
		for _, row in ipairs(rows or {}) do
			local service = row.service
			local caller = findOnlineAccount(row.caller_account_id)
			local responder = findOnlineAccount(row.responder_account_id)
			if caller then recipients[caller] = true end
			if responder then recipients[responder] = true end
			if not dutyPlayersByService[service] then
				dutyPlayersByService[service] = getFactionDutyPlayers(service)
			end
			for _, player in ipairs(dutyPlayersByService[service]) do
				recipients[player] = true
			end
		end
		local currentRecipients = {}
		for player in pairs(recipients) do
			local account = getAccountForPlayer(player)
			if account then
				local calls = {}
				for _, row in ipairs(rows or {}) do
					local service = row.service
					local callerId = tonumber(row.caller_account_id)
					local responderId = tonumber(row.responder_account_id)
					if
						callerId == account.id
						or responderId == account.id
						or isPlayerOnFactionDuty(player, service)
					then
						calls[#calls + 1] = {
							id = tonumber(row.id),
							callerAccountId = callerId,
							responderAccountId = responderId,
							callerName = row.caller_name,
							responderName = row.responder_name,
							service = service,
							serviceLabel = RPG_CONFIG.emergencyCalls.services[service] or service,
							description = row.description,
							x = tonumber(row.pos_x),
							y = tonumber(row.pos_y),
							z = tonumber(row.pos_z),
							interior = tonumber(row.interior_id) or 0,
							dimension = tonumber(row.dimension_id) or 0,
							status = row.status,
							createdAt = row.created_at,
							canRespond = isPlayerOnFactionDuty(player, service) == true,
							isCaller = callerId == account.id,
							isAssigned = responderId == account.id,
						}
					end
				end
				triggerClientEvent(player, "rpg:dispatchData", resourceRoot, calls)
				currentRecipients[player] = true
			end
		end
		lastDispatchRecipients = currentRecipients
	end)
end

local function createServiceCall(player, account, value)
	if pendingCalls[player] then
		return
	end
	local service, description = tostring(value or ""):match("^([%a]+)|(.+)$")
	description = description and description:gsub("[%c]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	local maximum = RPG_CONFIG.emergencyCalls.maxDescriptionLength
	local descriptionLength = description and utf8 and utf8.len and utf8.len(description)
		or description and #description
		or 0
	if
		not service
		or not RPG_CONFIG.emergencyCalls.services[service]
		or descriptionLength < RPG_CONFIG.emergencyCalls.minDescriptionLength
		or descriptionLength > maximum
	then
		notifyPlayer(
			player,
			("Wybierz służbę i opisz sytuację (%d–%d znaków)."):
				format(RPG_CONFIG.emergencyCalls.minDescriptionLength, maximum),
			"error"
		)
		return
	end

	pendingCalls[player] = true
	async(function()
		local active = awaitReadQuery(
			"SELECT id FROM service_calls WHERE caller_account_id=? AND status IN ('open','accepted') LIMIT 1",
			account.id
		)
		if active and active[1] then
			pendingCalls[player] = nil
			notifyPlayer(player, "Masz już aktywne zgłoszenie.", "error")
			return
		end
		if not isElement(player) then
			pendingCalls[player] = nil
			return
		end
		local x, y, z = getElementPosition(player)
		local result = awaitQuery(
			[[INSERT INTO service_calls
				(caller_account_id, service, description, pos_x, pos_y, pos_z, interior_id, dimension_id)
				VALUES (?, ?, ?, ?, ?, ?, ?, ?)]],
			account.id,
			service,
			description,
			x,
			y,
			z,
			getElementInterior(player),
			getElementDimension(player)
		)
		pendingCalls[player] = nil
		if result == false then
			notifyPlayer(player, "Nie udało się wysłać zgłoszenia.", "error")
			return
		end
		notifyPlayer(player, "Zgłoszenie zostało przekazane odpowiedniej służbie.", "success")
		trackAchievementProgress(player, "dispatch", 1)
		broadcastDispatchData()
	end)
end

local function acceptServiceCall(player, account, callId)
	local faction = getFactionForPlayer(player)
	if not faction or not isPlayerOnFactionDuty(player, faction) then
		notifyPlayer(player, "Musisz być członkiem odpowiedniej frakcji na służbie.", "error")
		return
	end
	async(function()
		local active = awaitReadQuery(
			"SELECT id FROM service_calls WHERE responder_account_id=? AND status='accepted' LIMIT 1",
			account.id
		)
		if active and active[1] then
			notifyPlayer(player, "Najpierw zakończ już przyjęte zgłoszenie.", "error")
			return
		end
		local rows = awaitReadQuery(
			"SELECT service, pos_x, pos_y, pos_z, interior_id, dimension_id FROM service_calls WHERE id=? AND status='open' LIMIT 1",
			callId
		)
		local call = rows and rows[1]
		if not call or call.service ~= faction then
			notifyPlayer(player, "To zgłoszenie nie jest dostępne dla Twojej frakcji.", "error")
			return
		end
		if
			getElementInterior(player) ~= tonumber(call.interior_id)
			or getElementDimension(player) ~= tonumber(call.dimension_id)
		then
			notifyPlayer(player, "Zgłoszenie znajduje się w innym wnętrzu lub wymiarze.", "error")
			return
		end
		local _, affected = awaitQuery(
			[[UPDATE service_calls SET status='accepted', responder_account_id=?, accepted_at=CURRENT_TIMESTAMP
				WHERE id=? AND service=? AND status='open']],
			account.id,
			callId,
			faction
		)
		if (tonumber(affected) or 0) < 1 then
			notifyPlayer(player, "Inny funkcjonariusz przyjął to zgłoszenie.", "error")
			return
		end
		triggerClientEvent(
			player,
			"rpg:dispatchWaypoint",
			resourceRoot,
			tonumber(call.pos_x),
			tonumber(call.pos_y),
			tonumber(call.pos_z)
		)
		notifyPlayer(player, "Przyjęto zgłoszenie. Lokalizacja została oznaczona na radarze.", "success")
		broadcastDispatchData()
	end)
end

local function completeServiceCall(player, account, callId)
	async(function()
		local rows = awaitReadQuery(
			[[SELECT caller_account_id, service, pos_x, pos_y, pos_z, interior_id, dimension_id
				FROM service_calls WHERE id=? AND responder_account_id=? AND status='accepted' LIMIT 1]],
			callId,
			account.id
		)
		local call = rows and rows[1]
		if not call then
			notifyPlayer(player, "Nie masz tego zgłoszenia.", "error")
			return
		end
		if
			getElementInterior(player) ~= tonumber(call.interior_id)
			or getElementDimension(player) ~= tonumber(call.dimension_id)
		then
			notifyPlayer(player, "Wróć do wnętrza zgłoszenia, aby je zamknąć.", "error")
			return
		end
		local distance = distanceFromPoint(player, { tonumber(call.pos_x), tonumber(call.pos_y), tonumber(call.pos_z) })
		if distance > RPG_CONFIG.emergencyCalls.nearbyArrivalDistance then
			notifyPlayer(player, "Podejdź bliżej miejsca zdarzenia.", "error")
			return
		end
		local _, affected = awaitQuery(
			[[UPDATE service_calls SET status='closed', closed_at=CURRENT_TIMESTAMP
				WHERE id=? AND responder_account_id=? AND status='accepted']],
			callId,
			account.id
		)
		if (tonumber(affected) or 0) < 1 then
			return
		end
		triggerClientEvent(player, "rpg:clearDispatchWaypoint", resourceRoot)
		if call.service == "ems" then
			local caller = findOnlineAccount(call.caller_account_id)
			if
				caller
				and getElementDimension(caller) == tonumber(call.dimension_id)
				and getElementInterior(caller) == tonumber(call.interior_id)
				and distanceFromPoint(caller, { tonumber(call.pos_x), tonumber(call.pos_y), tonumber(call.pos_z) }) <= RPG_CONFIG.emergencyCalls.treatmentDistance
			then
				setElementHealth(
					caller,
					math.min(
						RPG_CONFIG.gameplay.health.maximum,
						getElementHealth(caller) + RPG_CONFIG.emergencyCalls.treatmentRestore
					)
				)
				notifyPlayer(caller, "Ratownik udzielił Ci pomocy.", "success")
				grantPlayerSkillExperience(player, "ems_treatment", 15)
				trackCityProjectProgress(player, "city_safety", 1)
			end
		end
		local skillByService = { police = "police_dispatch", fire = "fire_dispatch", ems = "ems_dispatch" }
		local serviceSkill = skillByService[call.service]
		local reward = RPG_CONFIG.emergencyCalls.completionReward
		if serviceSkill then
			reward = math.floor(reward * getPlayerSkillRewardMultiplier(player, serviceSkill))
			grantPlayerSkillExperience(player, serviceSkill, 20)
		end
		giveMoneyToPlayer(player, reward, "obsługa zgłoszenia")
		if call.service == "ems" and recordWorkJobProgress then recordWorkJobProgress(player, "paramedic", 1) end
		trackAchievementProgress(player, "dispatch_response", 1)
		trackCityProjectProgress(player, "city_safety", 1)
		notifyPlayer(player, "Zgłoszenie zamknięte. Otrzymujesz wynagrodzenie.", "success")
		broadcastDispatchData()
	end)
end

local function cancelServiceCall(player, account, callId)
	async(function()
		local _, affected = awaitQuery(
			[[UPDATE service_calls SET status='cancelled', closed_at=CURRENT_TIMESTAMP
				WHERE id=? AND caller_account_id=? AND status='open']],
			callId,
			account.id
		)
		if (tonumber(affected) or 0) > 0 then
			notifyPlayer(player, "Zgłoszenie anulowane.", "success")
			broadcastDispatchData()
		else
			notifyPlayer(player, "Nie można anulować tego zgłoszenia.", "error")
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end
	if action == "refreshDispatch" then
		if checkRateLimit(player, "refreshDispatch", RPG_CONFIG.emergencyCalls.refreshCooldownMs) then
			sendDispatchData(player)
		end
		return
	end
	if action == "createServiceCall" then
		if checkRateLimit(player, "createServiceCall", RPG_CONFIG.emergencyCalls.createCooldownMs) then
			createServiceCall(player, account, value)
		end
		return
	end
	local callId = math.floor(tonumber(value) or 0)
	if callId < 1 or not checkRateLimit(player, "dispatchCall", RPG_CONFIG.emergencyCalls.actionCooldownMs) then
		return
	end
	if action == "acceptServiceCall" then
		acceptServiceCall(player, account, callId)
	elseif action == "completeServiceCall" then
		completeServiceCall(player, account, callId)
	elseif action == "cancelServiceCall" then
		cancelServiceCall(player, account, callId)
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	whenDatabaseReady(function()
		awaitQuery(
			([[UPDATE service_calls SET status='expired', closed_at=CURRENT_TIMESTAMP
				WHERE status IN ('open','accepted')
				AND created_at < CURRENT_TIMESTAMP - INTERVAL %d MINUTE]]):format(RPG_CONFIG.emergencyCalls.expireAfterMinutes)
		)
		awaitQuery(
			("DELETE FROM service_calls WHERE created_at < CURRENT_TIMESTAMP - INTERVAL %d DAY"):
				format(RPG_CONFIG.emergencyCalls.deleteAfterDays)
		)
	end)
end)

addEventHandler("onPlayerQuit", root, function()
	local account = getAccountForPlayer(source)
	pendingCalls[source] = nil
	lastDispatchRecipients[source] = nil
	if account then
		async(function()
			awaitQuery(
				[[UPDATE service_calls SET status='open', responder_account_id=NULL, accepted_at=NULL
					WHERE responder_account_id=? AND status='accepted']],
				account.id
			)
		end)
	end
end)
