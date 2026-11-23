local pendingCalls = {}

local function findOnlineAccount(accountId)
	for _, player in ipairs(getElementsByType("player")) do
		local account = getAccountForPlayer(player)
		if account and tonumber(account.id) == tonumber(accountId) then
			return player
		end
	end
	return false
end

local function dispatchRows()
	return awaitQuery(
		[[SELECT c.id, c.caller_account_id, c.responder_account_id, c.service,
			c.description, c.pos_x, c.pos_y, c.pos_z, c.interior_id, c.dimension_id,
			c.status, c.created_at, caller.username AS caller_name,
			responder.username AS responder_name
			FROM service_calls c
			JOIN accounts caller ON caller.id=c.caller_account_id
			LEFT JOIN accounts responder ON responder.id=c.responder_account_id
			WHERE c.status IN ('open','accepted')
			AND c.created_at >= CURRENT_TIMESTAMP - INTERVAL 30 MINUTE
			ORDER BY c.created_at DESC LIMIT 50]]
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
		for _, player in ipairs(getElementsByType("player")) do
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
			end
		end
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
		or descriptionLength < 8
		or descriptionLength > maximum
	then
		notifyPlayer(player, "Wybierz służbę i opisz sytuację (8–180 znaków).", "error")
		return
	end

	pendingCalls[player] = true
	async(function()
		local active = awaitQuery(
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
		local active = awaitQuery(
			"SELECT id FROM service_calls WHERE responder_account_id=? AND status='accepted' LIMIT 1",
			account.id
		)
		if active and active[1] then
			notifyPlayer(player, "Najpierw zakończ już przyjęte zgłoszenie.", "error")
			return
		end
		local rows = awaitQuery(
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
		local rows = awaitQuery(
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
		if distance > 10 then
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
				and distanceFromPoint(caller, { tonumber(call.pos_x), tonumber(call.pos_y), tonumber(call.pos_z) }) <= 12
			then
				setElementHealth(caller, math.min(100, getElementHealth(caller) + 50))
				notifyPlayer(caller, "Ratownik udzielił Ci pomocy.", "success")
			end
		end
		giveMoneyToPlayer(player, RPG_CONFIG.emergencyCalls.completionReward, "obsługa zgłoszenia")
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
		if checkRateLimit(player, "refreshDispatch", 2000) then
			sendDispatchData(player)
		end
		return
	end
	if action == "createServiceCall" then
		if checkRateLimit(player, "createServiceCall", 5000) then
			createServiceCall(player, account, value)
		end
		return
	end
	local callId = math.floor(tonumber(value) or 0)
	if callId < 1 or not checkRateLimit(player, "dispatchCall", 1200) then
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
			[[UPDATE service_calls SET status='expired', closed_at=CURRENT_TIMESTAMP
				WHERE status IN ('open','accepted')
				AND created_at < CURRENT_TIMESTAMP - INTERVAL 30 MINUTE]]
		)
		awaitQuery(
			"DELETE FROM service_calls WHERE created_at < CURRENT_TIMESTAMP - INTERVAL 90 DAY"
		)
	end)
end)

addEventHandler("onPlayerQuit", root, function()
	local account = getAccountForPlayer(source)
	pendingCalls[source] = nil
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
