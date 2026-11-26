local validTypes = { race = true, derby = true, meetup = true, tournament = true, convoy = true, quiz = true, other = true }
local eventBusy, eventRewardBusy = {}, {}
local function playerEventOpenLimit(player)
	local level = type(getPlayerSkillLevel) == "function" and getPlayerSkillLevel(player, "community_events") or 1
	return 3 + math.min(3, math.floor(math.max(0, (tonumber(level) or 1) - 1) / 10))
end
local eventTypeNames = { race = "Wyścig", derby = "Derby", meetup = "Spotkanie", tournament = "Turniej", convoy = "Konwój", quiz = "OX / Prawda czy fałsz", other = "Inne" }
local raceCourseNames = { taxi = "Pętla miejska", bus = "Linia autobusowa", courier = "Trasa kuriera", trucker = "Trasa ciężarowa", warehouse = "Magazyny LS", cleaner = "Służby miejskie" }

function grantPlayerEventHostSkillReward(eventId, hostAccountId)
	eventId, hostAccountId = math.floor(tonumber(eventId) or 0), math.floor(tonumber(hostAccountId) or 0)
	if eventId < 1 or hostAccountId < 1 then return false end
	local result, affected = awaitQuery([[INSERT IGNORE INTO player_event_skill_rewards
		(event_id,account_id,skill_experience,status)
		SELECT e.id,e.host_account_id,20,'pending' FROM player_events e
		WHERE e.id=? AND e.host_account_id=? AND e.status='open']], eventId, hostAccountId)
	if result == false or tonumber(affected or 0) ~= 1 then return false end
	if type(trackCityProjectProgressForAccount) == "function" then
		trackCityProjectProgressForAccount(hostAccountId, "city_events", 1)
	end
	local host = getOnlinePlayerByAccountId(hostAccountId)
	if type(trackDailyContractProgressForAccount) == "function" then
		trackDailyContractProgressForAccount(hostAccountId, "community_event", 1, host)
	end
	if host and type(deliverPendingEventRewards) == "function" then deliverPendingEventRewards(host) end
	return true
end

function deliverPendingEventRewards(player)
	local account = isElement(player) and getAccountForPlayer(player)
	if not account or eventRewardBusy[account.id] then return end
	eventRewardBusy[account.id] = true
	local rows = awaitQuery([[SELECT event_id,skill_experience FROM player_event_skill_rewards
		WHERE account_id=? AND status='pending' ORDER BY event_id LIMIT 100]], account.id)
	for _, reward in ipairs(rows or {}) do
		local _, affected = awaitQuery([[UPDATE player_event_skill_rewards SET status='applied',applied_at=NOW()
			WHERE event_id=? AND account_id=? AND status='pending']], reward.event_id, account.id)
		if tonumber(affected or 0) == 1 then
			if isElement(player) and getAccountForPlayer(player) then
				grantPlayerSkillExperience(player, "community_events", tonumber(reward.skill_experience) or 30)
				notifyPlayer(player, "Wydarzenie rozliczone. Otrzymujesz postep specjalizacji wydarzen graczy.", "success")
			else
				awaitQuery([[UPDATE player_event_skill_rewards SET status='pending',applied_at=NULL
					WHERE event_id=? AND account_id=? AND status='applied']], reward.event_id, account.id)
			end
		end
	end
	eventRewardBusy[account.id] = nil
end

function sendPlayerEvents(player)
	if not isElement(player) then return end
	local account = getAccountForPlayer(player)
	if not account then return end
	async(function()
		deliverPendingEventRewards(player)
		if type(deliverPendingPlayerEventRaceReward) == "function" then deliverPendingPlayerEventRaceReward(player) end
		if type(deliverPendingPlayerEventDerbyReward) == "function" then deliverPendingPlayerEventDerbyReward(player) end
		local rows = awaitReadQuery([[SELECT e.id, e.host_account_id, host.username AS host_name, e.title, e.event_type,
			e.description, e.location, e.starts_at, e.capacity, e.registered_count, e.status,
			loc.x AS location_x,loc.y AS location_y,loc.z AS location_z,loc.interior AS location_interior,loc.dimension AS location_dimension,
			EXISTS(SELECT 1 FROM player_event_attendees mine WHERE mine.event_id=e.id AND mine.account_id=?) AS is_joined,
			quiz.status AS quiz_status,quiz.current_round AS quiz_round,
			(SELECT s.score FROM player_event_quiz_scores s WHERE s.event_id=e.id AND s.account_id=?) AS my_quiz_score,
			(SELECT s.final_position FROM player_event_quiz_scores s WHERE s.event_id=e.id AND s.account_id=?) AS my_quiz_position,
			race.status AS race_status,race.course_job_key AS race_course_job_key,
			(SELECT r.final_position FROM player_event_race_results r WHERE r.event_id=e.id AND r.account_id=?) AS my_race_position,
			(SELECT r.elapsed_ms FROM player_event_race_results r WHERE r.event_id=e.id AND r.account_id=?) AS my_race_time,
			derby.status AS derby_status,derby.arena_radius AS derby_arena_radius,
			(SELECT d.final_position FROM player_event_derby_results d WHERE d.event_id=e.id AND d.account_id=?) AS my_derby_position
			FROM player_events e JOIN accounts host ON host.id=e.host_account_id
			LEFT JOIN player_event_locations loc ON loc.event_id=e.id
			LEFT JOIN player_event_quizzes quiz ON quiz.event_id=e.id
			LEFT JOIN player_event_races race ON race.event_id=e.id
			LEFT JOIN player_event_derbies derby ON derby.event_id=e.id
			WHERE e.status='open' AND (e.starts_at>=? OR e.host_account_id=?) ORDER BY e.starts_at ASC, e.id DESC LIMIT 50]],
			account.id, account.id, account.id, account.id, account.id, account.id, getRealTime().timestamp - 86400, account.id)
		if not isElement(player) then return end
		local events = {}
		for _, row in ipairs(rows or {}) do
			events[#events + 1] = {
				id = tonumber(row.id), hostId = tonumber(row.host_account_id), host = row.host_name,
				title = row.title, type = row.event_type, typeName = eventTypeNames[row.event_type] or "Inne",
				description = row.description, location = row.location, startsAt = tonumber(row.starts_at),
				capacity = tonumber(row.capacity) or 0, attendees = tonumber(row.registered_count) or 0,
				joined = tonumber(row.is_joined) == 1, isHost = tonumber(row.host_account_id) == tonumber(account.id),
				quizStatus = row.quiz_status or false, quizRound = tonumber(row.quiz_round) or 0,
				quizRounds = type(RPG_CONFIG.playerEvents) == "table" and tonumber(RPG_CONFIG.playerEvents.quizRounds) or 0,
				quizScore = tonumber(row.my_quiz_score), quizPosition = tonumber(row.my_quiz_position),
				raceStatus = row.race_status or false, raceCourseKey = row.race_course_job_key or false,
				raceCourseLabel = raceCourseNames[row.race_course_job_key] or "Trasa miejska",
				racePosition = tonumber(row.my_race_position), raceTimeMs = tonumber(row.my_race_time),
				derbyStatus = row.derby_status or false, derbyRadius = tonumber(row.derby_arena_radius) or 120,
				derbyPosition = tonumber(row.my_derby_position),
				waypoint = row.location_x and { x = tonumber(row.location_x), y = tonumber(row.location_y), z = tonumber(row.location_z),
					interior = tonumber(row.location_interior) or 0, dimension = tonumber(row.location_dimension) or 0 } or false,
			}
		end
		local attendeeRows = awaitReadQuery([[SELECT a.event_id, a.account_id, acc.username, a.joined_at,
			COALESCE(mark.attended, -1) AS attended FROM player_event_attendees a
			JOIN player_events e ON e.id=a.event_id JOIN accounts acc ON acc.id=a.account_id
			LEFT JOIN player_event_attendance mark ON mark.event_id=a.event_id AND mark.account_id=a.account_id
			WHERE e.host_account_id=? AND e.status='open' ORDER BY a.event_id, a.joined_at LIMIT 1500]], account.id)
		local attendees = {}
		for _, row in ipairs(attendeeRows or {}) do
			local eventId = tonumber(row.event_id)
			attendees[eventId] = attendees[eventId] or {}
			local attended
			if tonumber(row.attended) ~= -1 then attended = tonumber(row.attended) == 1 end
			attendees[eventId][#attendees[eventId] + 1] = {
				id = tonumber(row.account_id), name = row.username,
				attended = attended,
			}
		end
		for _, event in ipairs(events) do
			if event.isHost then event.attendeeList = attendees[event.id] or {} end
		end
		triggerClientEvent(player, "rpg:playerEventsData", resourceRoot, events)
	end)
end

local function eventAction(player, action, value)
	local account = getAccountForPlayer(player)
	if not account or eventBusy[player] then return end
	if action == "refreshPlayerEvents" then
		if checkRateLimit(player, "playerEventsRefresh", 1500) then sendPlayerEvents(player) end
		return
	end
	if action == "createPlayerEvent" then
		if not checkRateLimit(player, "createPlayerEvent", 10000) then return end
		local data = type(value) == "string" and fromJSON(value) or value
		if type(data) ~= "table" then notifyPlayer(player, "Nie udało się odczytać formularza wydarzenia.", "error") return end
		local title = tostring(data.title or ""):gsub("^%s+", ""):gsub("%s+$", "")
		local description = tostring(data.description or ""):gsub("^%s+", ""):gsub("%s+$", "")
		local location = tostring(data.location or ""):gsub("^%s+", ""):gsub("%s+$", "")
		local eventType = tostring(data.type or "other")
		local raceCourseKey = tostring(data.raceCourseKey or (type(RPG_CONFIG.playerEvents) == "table" and RPG_CONFIG.playerEvents.raceRouteJobKey) or "taxi")
		local startsAt = math.floor(tonumber(data.startsAt) or 0)
		local capacity = math.floor(tonumber(data.capacity) or 0)
		local now = getRealTime().timestamp
		if eventType == "race" then
			local jobs = type(RPG_CONFIG.jobs) == "table" and RPG_CONFIG.jobs or {}
			local route = jobs[raceCourseKey] and jobs[raceCourseKey].route
			if type(route) ~= "table" or #route < 2 then
				notifyPlayer(player, "Wybrana trasa wyĹ›cigu nie ma wystarczajÄ…cej liczby checkpointĂłw.", "error") return
			end
		end
		if eventType == "race" and (getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0) then
			notifyPlayer(player, "Punkt startu wyĹ›cigu musi byÄ‡ na zewnÄ…trz, w wymiarze 0.", "error") return
		end
		if #title < 4 or #title > 64 or #description < 10 or #description > 500 or #location < 3 or #location > 64
			or not validTypes[eventType] or startsAt < now + 600 or startsAt > now + 30 * 86400 or capacity < 0 or capacity > 500 then
			notifyPlayer(player, "Sprawdź nazwę, opis, miejsce, termin i limit uczestników.", "error") return
		end
		if eventType == "derby" then
			local derbyLimit = math.max(2, math.min(64, tonumber(RPG_CONFIG.playerEvents.derbyMaximumParticipants) or 32))
			capacity = capacity == 0 and derbyLimit or math.max(2, math.min(capacity, derbyLimit))
		end
		eventBusy[player] = true
		async(function()
			local existing = awaitQuery("SELECT COUNT(*) AS total FROM player_events WHERE host_account_id=? AND status='open'", account.id)
			if not isElement(player) then eventBusy[player] = nil return end
			if tonumber(existing and existing[1] and existing[1].total or 0) >= playerEventOpenLimit(player) then
				eventBusy[player] = nil notifyPlayer(player, "Możesz mieć maksymalnie 3 otwarte wydarzenia.", "error") return
			end
			local result, _, eventId = awaitQuery("INSERT INTO player_events (host_account_id,title,event_type,description,location,starts_at,capacity) VALUES (?,?,?,?,?,?,?)",
				account.id, title, eventType, description, location, startsAt, capacity)
			if result ~= false and (tonumber(eventId) or 0) > 0 then
				local x, y, z = getElementPosition(player)
				local locationResult = awaitQuery([[INSERT INTO player_event_locations (event_id,x,y,z,interior,dimension)
					VALUES (?,?,?,?,?,?)]], eventId, x, y, z, getElementInterior(player), getElementDimension(player))
				if locationResult ~= false and eventType == "quiz" then
					local quizResult = awaitQuery("INSERT INTO player_event_quizzes (event_id,status) VALUES (?,'registration')", eventId)
					if quizResult == false then locationResult = false end
				elseif locationResult ~= false and eventType == "race" then
					local raceResult = awaitQuery("INSERT INTO player_event_races (event_id,status,course_job_key) VALUES (?,'registration',?)", eventId,
						raceCourseKey)
					if raceResult == false then locationResult = false end
				elseif locationResult ~= false and eventType == "derby" then
					local derbyResult = awaitQuery("INSERT INTO player_event_derbies (event_id,status,arena_radius,maximum_participants) VALUES (?,'registration',?,?)",
						eventId, math.max(50, tonumber(RPG_CONFIG.playerEvents.derbyArenaRadius) or 120),
						math.max(2, tonumber(RPG_CONFIG.playerEvents.derbyMaximumParticipants) or 32))
					if derbyResult == false then locationResult = false end
				end
				if locationResult == false then
					awaitQuery("DELETE FROM player_events WHERE id=? AND host_account_id=?", eventId, account.id)
					result = false
				end
			else
				result = false
			end
			eventBusy[player] = nil
			if result == false then notifyPlayer(player, "Nie udało się opublikować wydarzenia.", "error") return end
			notifyPlayer(player, "Wydarzenie opublikowane. Gracze mogą zapisywać się przez tablicę wydarzeń.", "success")
			sendPlayerEvents(player)
		end)
		return
	end
	local actionData = type(value) == "string" and fromJSON(value) or value
	local eventId = math.floor(tonumber(type(actionData) == "table" and actionData.id or actionData) or 0)
	if eventId <= 0 then return end
	if not checkRateLimit(player, "playerEventAction", 1200) then return end
	eventBusy[player] = true
	async(function()
		local rows = awaitQuery([[SELECT e.id,e.host_account_id,e.starts_at,e.capacity,e.status,e.event_type,
			quiz.status AS quiz_status,race.status AS race_status,derby.status AS derby_status
			FROM player_events e LEFT JOIN player_event_quizzes quiz ON quiz.event_id=e.id
			LEFT JOIN player_event_races race ON race.event_id=e.id
			LEFT JOIN player_event_derbies derby ON derby.event_id=e.id WHERE e.id=? LIMIT 1]], eventId)
		local event = rows and rows[1]
		if not isElement(player) then eventBusy[player] = nil return end
		if not event or event.status ~= "open" then eventBusy[player] = nil notifyPlayer(player, "To wydarzenie nie jest już dostępne.", "error") return end
		local isHost = tonumber(event.host_account_id) == tonumber(account.id)
		if action == "setPlayerEventWaypoint" then
			local attendee = isHost or awaitQuery("SELECT 1 FROM player_event_attendees WHERE event_id=? AND account_id=? LIMIT 1", eventId, account.id)
			if not attendee or (type(attendee) == "table" and not attendee[1]) then
				eventBusy[player] = nil
				notifyPlayer(player, "Zapisz sie na wydarzenie, aby zobaczyc trase zbiorki.", "error") return
			end
			local locations = awaitReadQuery([[SELECT loc.x,loc.y,loc.z,loc.interior,loc.dimension,e.title
				FROM player_event_locations loc JOIN player_events e ON e.id=loc.event_id
				WHERE loc.event_id=? AND e.status='open' LIMIT 1]], eventId)
			local location = locations and locations[1]
			if not location then
				eventBusy[player] = nil
				notifyPlayer(player, "To wydarzenie nie ma zapisanego punktu zbiorki.", "error") return
			end
			triggerClientEvent(player, "rpg:playerEventWaypoint", resourceRoot, tonumber(location.x), tonumber(location.y), tonumber(location.z),
				tonumber(location.interior) or 0, tonumber(location.dimension) or 0, location.title)
			eventBusy[player] = nil
			return
		end
		if action == "joinPlayerEvent" or action == "leavePlayerEvent" then
			if event.event_type == "quiz" and event.quiz_status ~= "registration" or event.event_type == "race" and event.race_status ~= "registration"
				or event.event_type == "derby" and event.derby_status ~= "registration" then
				eventBusy[player] = nil notifyPlayer(player, "Zapisy do tego wydarzenia sÄ… juĹĽ zamkniÄ™te.", "error") return
			end
			if isHost then eventBusy[player] = nil notifyPlayer(player, "Organizator nie zapisuje się na własne wydarzenie.", "error") return end
			if action == "joinPlayerEvent" then
				if tonumber(event.starts_at) <= getRealTime().timestamp then
					eventBusy[player] = nil notifyPlayer(player, "Zapisy na to wydarzenie są już zamknięte.", "error") return
				end
				local _, reserved = awaitQuery([[UPDATE player_events SET registered_count=registered_count+1
					WHERE id=? AND status='open' AND starts_at>? AND registered_count<65535
					AND (capacity=0 OR registered_count<capacity)]], eventId, getRealTime().timestamp)
				if tonumber(reserved or 0) ~= 1 then
					eventBusy[player] = nil notifyPlayer(player, "Brak wolnych miejsc albo zapisy są już zamknięte.", "error") return
				end
				local inserted, insertCount = awaitQuery([[INSERT IGNORE INTO player_event_attendees (event_id,account_id)
					SELECT ?,? FROM player_events WHERE id=? AND status='open' AND starts_at>?]],
					eventId, account.id, eventId, getRealTime().timestamp)
				if inserted == false or tonumber(insertCount or 0) ~= 1 then
					awaitQuery("UPDATE player_events SET registered_count=IF(registered_count>0,registered_count-1,0) WHERE id=?", eventId)
					if inserted ~= false then notifyPlayer(player, "Masz już zapis na to wydarzenie.", "error") end
				else
					notifyPlayer(player, "Zapisano na wydarzenie.", "success")
				end
			else
				local _, deleted = awaitQuery("DELETE FROM player_event_attendees WHERE event_id=? AND account_id=?", eventId, account.id)
				if tonumber(deleted or 0) == 1 then
					awaitQuery("UPDATE player_events SET registered_count=IF(registered_count>0,registered_count-1,0) WHERE id=?", eventId)
					notifyPlayer(player, "Zrezygnowano z udziału w wydarzeniu.", "success")
				end
			end
		elseif action == "markPlayerEventAttendance" then
			local targetId = math.floor(tonumber(type(actionData) == "table" and actionData.accountId) or 0)
			local attended = type(actionData) == "table" and actionData.attended == true
			if not isHost or tonumber(event.starts_at) > getRealTime().timestamp
				or event.event_type == "quiz" or event.event_type == "race" or event.event_type == "derby" then
				eventBusy[player] = nil notifyPlayer(player, "Obecność w OX, wyścigu i derby potwierdza się automatycznie.", "error") return
			end
			local attendanceResult = awaitQuery([[INSERT INTO player_event_attendance (event_id,account_id,marked_by,attended)
				SELECT ?, account_id, ?, ? FROM player_event_attendees WHERE event_id=? AND account_id=?
				ON DUPLICATE KEY UPDATE marked_by=VALUES(marked_by), attended=VALUES(attended), marked_at=CURRENT_TIMESTAMP]],
				eventId, account.id, attended and 1 or 0, eventId, targetId)
			if attended and attendanceResult ~= false then
				local rewardResult, rewardCount = awaitQuery([[INSERT IGNORE INTO player_event_skill_rewards (event_id,account_id,skill_experience,status)
					SELECT a.event_id,a.account_id,30,'pending' FROM player_event_attendees a
					JOIN player_event_attendance mark ON mark.event_id=a.event_id AND mark.account_id=a.account_id AND mark.attended=1
					WHERE a.event_id=? AND a.account_id=?]], eventId, targetId)
				local attendee = getOnlinePlayerByAccountId(targetId)
				if rewardResult ~= false and tonumber(rewardCount or 0) == 1 then
					trackCityProjectProgressForAccount(targetId, "city_events", 1)
					if type(trackDailyContractProgressForAccount) == "function" then
						trackDailyContractProgressForAccount(targetId, "community_event", 1, attendee)
						trackDailyContractProgressForAccount(account.id, "community_event", 1, player)
					end
					if type(grantPlayerSkillExperience) == "function" then grantPlayerSkillExperience(player, "community_events", 20) end
					if type(trackCityProjectProgress) == "function" then trackCityProjectProgress(player, "city_events", 1) end
				end
				if attendee then deliverPendingEventRewards(attendee) end
			end
		elseif action == "completePlayerEvent" or action == "cancelPlayerEvent" then
			if not isHost then eventBusy[player] = nil notifyPlayer(player, "Tylko organizator może zmienić stan wydarzenia.", "error") return end
			if action == "completePlayerEvent" and tonumber(event.starts_at) > getRealTime().timestamp then
				eventBusy[player] = nil notifyPlayer(player, "Wydarzenie można zamknąć po zaplanowanym rozpoczęciu.", "error") return
			end
			if (event.event_type == "quiz" and event.quiz_status == "running" or event.event_type == "race" and event.race_status == "running")
				and action == "completePlayerEvent" then
				eventBusy[player] = nil notifyPlayer(player, "Poczekaj na zakoĹ„czenie rund quizu.", "error") return
			end
			if action == "cancelPlayerEvent" and event.event_type == "quiz" then cancelPlayerEventQuiz(eventId) end
			if action == "cancelPlayerEvent" and event.event_type == "race" then cancelPlayerEventRace(eventId) end
			if action == "cancelPlayerEvent" and event.event_type == "derby" then cancelPlayerEventDerby(eventId) end
			if action == "completePlayerEvent" and event.event_type == "derby" and event.derby_status == "running" then
				eventBusy[player] = nil notifyPlayer(player, "Poczekaj na zakończenie rundy derby.", "error") return
			end
			awaitQuery("UPDATE player_events SET status=? WHERE id=? AND host_account_id=? AND status='open'", action == "completePlayerEvent" and "completed" or "cancelled", eventId, account.id)
		else
			eventBusy[player] = nil return
		end
		eventBusy[player] = nil
		if isElement(player) then sendPlayerEvents(player) end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshPlayerEvents" or action == "createPlayerEvent" or action == "joinPlayerEvent" or action == "setPlayerEventWaypoint"
		or action == "leavePlayerEvent" or action == "markPlayerEventAttendance"
		or action == "completePlayerEvent" or action == "cancelPlayerEvent" then
		eventAction(player, action, value)
	end
end)

addEventHandler("onPlayerQuit", root, function() eventBusy[source] = nil end)
