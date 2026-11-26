local quizRuns = {}
local accountQuizRuns = {}
local quizStartBusy = {}

local function playerQuizConfig()
	return type(RPG_CONFIG.playerEvents) == "table" and RPG_CONFIG.playerEvents or {}
end

local function quizRoundCount()
	local config = playerQuizConfig()
	local questions = type(config.quizQuestions) == "table" and config.quizQuestions or {}
	return math.min(#questions, math.max(1, math.floor(tonumber(config.quizRounds) or 5)))
end

local function buildQuizDeck(rounds)
	local config = playerQuizConfig()
	local source = type(config.quizQuestions) == "table" and config.quizQuestions or {}
	local indices = {}
	for index = 1, #source do indices[index] = index end
	for index = #indices, 2, -1 do
		local swapIndex = math.random(index)
		indices[index], indices[swapIndex] = indices[swapIndex], indices[index]
	end
	local deck = {}
	for index = 1, math.min(rounds, #indices) do deck[index] = source[indices[index]] end
	return deck
end

local function notifyQuizParticipants(state, message, kind)
	for _, runner in pairs(state.participants) do
		if isElement(runner.player) and isPlayerLoggedIn(runner.player) then
			notifyPlayer(runner.player, message, kind)
		end
	end
end

local function sendQuizQuestion(state)
	local question = state.questions[state.round]
	if not question then return false end
	state.question = question
	state.questionStartedAt = getTickCount()
	state.deadlineTick = state.questionStartedAt + state.durationMs
	state.answered = {}
	state.remainingAnswers = 0
	for accountId, runner in pairs(state.participants) do
		if isElement(runner.player) and isPlayerLoggedIn(runner.player) then
			state.remainingAnswers = state.remainingAnswers + 1
			triggerClientEvent(runner.player, "rpg:playerQuizQuestion", resourceRoot, {
				eventId = state.eventId,
				title = state.title,
				round = state.round,
				rounds = state.rounds,
				prompt = tostring(question.prompt or "Prawda czy fałsz?"),
				options = { "Prawda", "Fałsz" },
				durationSeconds = math.ceil(state.durationMs / 1000),
			})
		end
	end
	if state.timer and isTimer(state.timer) then killTimer(state.timer) end
	state.timer = setTimer(function()
		if quizRuns[state.eventId] == state then advancePlayerQuiz(state) end
	end, state.durationMs, 1)
	return true
end

local function finishPlayerQuiz(state)
	if quizRuns[state.eventId] ~= state or state.status ~= "running" then return end
	state.status = "completed"
	if state.timer and isTimer(state.timer) then killTimer(state.timer) end
	state.timer = nil
	quizRuns[state.eventId] = nil
	for accountId in pairs(state.participants) do
		if accountQuizRuns[accountId] == state then accountQuizRuns[accountId] = nil end
	end

	local ranking = {}
	for _, runner in pairs(state.participants) do
		if runner.answersCount > 0 then ranking[#ranking + 1] = runner end
	end
	table.sort(ranking, function(first, second)
		if first.score ~= second.score then return first.score > second.score end
		if first.responseTimeMs ~= second.responseTimeMs then return first.responseTimeMs < second.responseTimeMs end
		return first.accountId < second.accountId
	end)

	local rewards = playerQuizConfig().quizRewardsCents or {}
	async(function()
		awaitQuery("UPDATE player_event_quizzes SET status='completed',finished_at=CURRENT_TIMESTAMP WHERE event_id=? AND status='running'", state.eventId)
		for position, runner in ipairs(ranking) do
			local reward = math.max(0, math.floor(tonumber(rewards[position]) or 0))
			awaitQuery([[UPDATE player_event_quiz_scores SET final_position=?,reward_cents=?,reward_status=?
				WHERE event_id=? AND account_id=?]], position, reward, reward > 0 and "pending" or "none", state.eventId, runner.accountId)
			awaitQuery([[INSERT INTO player_event_attendance (event_id,account_id,marked_by,attended)
				SELECT ?,a.account_id,?,1 FROM player_event_attendees a
				WHERE a.event_id=? AND a.account_id=?
				ON DUPLICATE KEY UPDATE marked_by=VALUES(marked_by),attended=1,marked_at=CURRENT_TIMESTAMP]],
				state.eventId, state.hostAccountId, state.eventId, runner.accountId)
			awaitQuery([[INSERT IGNORE INTO player_event_skill_rewards (event_id,account_id,skill_experience,status)
				VALUES (?,?,30,'pending')]], state.eventId, runner.accountId)
			trackCityProjectProgressForAccount(runner.accountId, "city_events", 1)
			if type(trackDailyContractProgressForAccount) == "function" then
				trackDailyContractProgressForAccount(runner.accountId, "community_event", 1, getOnlinePlayerByAccountId(runner.accountId))
			end
			local participant = getOnlinePlayerByAccountId(runner.accountId)
			if participant then
				if type(deliverPendingEventRewards) == "function" then deliverPendingEventRewards(participant) end
				deliverPendingPlayerQuizReward(participant)
				triggerClientEvent(participant, "rpg:playerQuizComplete", resourceRoot,
					state.eventId, runner.score, position, reward)
				if type(sendPlayerEvents) == "function" then sendPlayerEvents(participant) end
			end
		end
		if #ranking > 0 and type(grantPlayerEventHostSkillReward) == "function" then
			grantPlayerEventHostSkillReward(state.eventId, state.hostAccountId)
		end
		if type(sendPlayerEvents) == "function" then
			local host = getOnlinePlayerByAccountId(state.hostAccountId)
			if host then sendPlayerEvents(host) end
		end
	end)
end

function advancePlayerQuiz(state)
	if quizRuns[state.eventId] ~= state or state.status ~= "running" then return end
	state.round = state.round + 1
	if state.round > state.rounds then
		finishPlayerQuiz(state)
		return
	end
	if not sendQuizQuestion(state) then finishPlayerQuiz(state) end
end

local function startPlayerQuiz(player, account, eventId)
	if quizStartBusy[player] or not checkRateLimit(player, "startPlayerEventQuiz", 4000) then return end
	quizStartBusy[player] = true
	async(function()
		local rows = awaitQuery([[SELECT e.host_account_id,e.event_type,e.starts_at,e.status,e.title,q.status AS quiz_status
			FROM player_events e JOIN player_event_quizzes q ON q.event_id=e.id WHERE e.id=? LIMIT 1]], eventId)
		local event = rows and rows[1]
		if not isElement(player) then quizStartBusy[player] = nil return end
		if not event or event.event_type ~= "quiz" or event.status ~= "open"
			or tonumber(event.host_account_id) ~= tonumber(account.id) or event.quiz_status ~= "registration" then
			quizStartBusy[player] = nil
			notifyPlayer(player, "To wydarzenie nie jest gotowe do rozpoczęcia OX.", "error")
			return
		end
		if tonumber(event.starts_at) > getRealTime().timestamp then
			quizStartBusy[player] = nil
			notifyPlayer(player, "Quiz można rozpocząć o zaplanowanej godzinie wydarzenia.", "error")
			return
		end
		local rowsParticipants = awaitQuery([[SELECT account_id FROM player_event_attendees
			WHERE event_id=? ORDER BY joined_at LIMIT 500]], eventId)
		local participants = {}
		for _, row in ipairs(rowsParticipants or {}) do
			local accountId = tonumber(row.account_id)
			local attendee = accountId and getOnlinePlayerByAccountId(accountId)
			if attendee and not accountQuizRuns[accountId] then
				participants[#participants + 1] = { accountId = accountId, player = attendee }
			end
		end
		if #participants < 2 then
			quizStartBusy[player] = nil
			notifyPlayer(player, "Do OX potrzebujesz co najmniej dwóch zapisanych graczy online.", "error")
			return
		end
		local rounds = quizRoundCount()
		if rounds < 1 then
			quizStartBusy[player] = nil
			notifyPlayer(player, "Brakuje pytań w konfiguracji quizu.", "error")
			return
		end
		local questions = buildQuizDeck(rounds)
		local _, affected = awaitQuery([[UPDATE player_event_quizzes SET status='running',current_round=1,
			started_at=CURRENT_TIMESTAMP,finished_at=NULL WHERE event_id=? AND status='registration']], eventId)
		if tonumber(affected or 0) ~= 1 then
			quizStartBusy[player] = nil
			notifyPlayer(player, "Ktoś właśnie rozpoczął to wydarzenie.", "error")
			return
		end
		awaitQuery("DELETE FROM player_event_quiz_answers WHERE event_id=?", eventId)
		awaitQuery("DELETE FROM player_event_quiz_scores WHERE event_id=?", eventId)
		local valueSlots, params = {}, {}
		for _, participant in ipairs(participants) do
			valueSlots[#valueSlots + 1] = "(?,?,0,0,0)"
			params[#params + 1] = eventId
			params[#params + 1] = participant.accountId
		end
		local scoreResult = awaitQuery([[INSERT INTO player_event_quiz_scores
			(event_id,account_id,score,answers_count,response_time_ms) VALUES ]] .. table.concat(valueSlots, ","), unpack(params))
		if scoreResult == false then
			awaitQuery("UPDATE player_event_quizzes SET status='registration',current_round=0,started_at=NULL WHERE event_id=?", eventId)
			quizStartBusy[player] = nil
			notifyPlayer(player, "Nie udało się przygotować wyników quizu.", "error")
			return
		end
		local state = {
			eventId = eventId,
			title = tostring(event.title),
			hostAccountId = tonumber(account.id),
			status = "running",
			round = 1,
			rounds = rounds,
			questions = questions,
			durationMs = math.max(5000, math.floor((tonumber(playerQuizConfig().quizDurationSeconds) or 20) * 1000)),
			participants = {},
		}
		for _, participant in ipairs(participants) do
			state.participants[participant.accountId] = {
				accountId = participant.accountId,
				player = participant.player,
				score = 0,
				answersCount = 0,
				responseTimeMs = 0,
			}
			accountQuizRuns[participant.accountId] = state
		end
		quizRuns[eventId] = state
		quizStartBusy[player] = nil
		notifyPlayer(player, "Rozpoczęto OX. Uczestnicy odpowiadają w panelu wydarzeń.", "success")
		for _, participant in ipairs(participants) do
			if isElement(participant.player) and type(sendPlayerEvents) == "function" then sendPlayerEvents(participant.player) end
		end
		sendQuizQuestion(state)
	end)
end

local function submitPlayerQuizAnswer(player, account, value)
	if not checkRateLimit(player, "answerPlayerEventQuiz", 150) then return end
	local data = type(value) == "string" and fromJSON(value) or value
	if type(data) ~= "table" then return end
	local eventId = math.floor(tonumber(data.eventId) or 0)
	local round = math.floor(tonumber(data.round) or 0)
	local answerIndex = math.floor(tonumber(data.answerIndex) or 0)
	local state = quizRuns[eventId]
	local runner = state and state.participants[tonumber(account.id)]
	if not state or state.status ~= "running" or not runner or runner.player ~= player
		or state.round ~= round or state.answered[tonumber(account.id)] or getTickCount() > state.deadlineTick
		or answerIndex < 1 or answerIndex > 2 then
		return
	end
	local correct = answerIndex == tonumber(state.question.answerIndex)
	local responseTime = math.max(0, getTickCount() - state.questionStartedAt)
	state.answered[tonumber(account.id)] = true
	state.remainingAnswers = math.max(0, state.remainingAnswers - 1)
	runner.answersCount = runner.answersCount + 1
	runner.responseTimeMs = runner.responseTimeMs + responseTime
	if correct then runner.score = runner.score + 1 end
	async(function()
		local _, inserted = awaitQuery([[INSERT IGNORE INTO player_event_quiz_answers
			(event_id,round_number,account_id,answer_index,is_correct,response_time_ms) VALUES (?,?,?,?,?,?)]],
			eventId, round, account.id, answerIndex, correct and 1 or 0, responseTime)
		if tonumber(inserted or 0) == 1 then
			awaitQuery([[UPDATE player_event_quiz_scores SET score=score+?,answers_count=answers_count+1,
				response_time_ms=response_time_ms+? WHERE event_id=? AND account_id=?]],
				correct and 1 or 0, responseTime, eventId, account.id)
		end
	end)
	triggerClientEvent(player, "rpg:playerQuizAnswerResult", resourceRoot, correct, runner.score, round)
	if state.remainingAnswers == 0 then
		if state.timer and isTimer(state.timer) then killTimer(state.timer) end
		state.timer = setTimer(function()
			if quizRuns[state.eventId] == state then advancePlayerQuiz(state) end
		end, 2500, 1)
	end
end

function deliverPendingPlayerQuizReward(player)
	local account = isElement(player) and getAccountForPlayer(player)
	if not account then return end
	async(function()
		local rows = awaitQuery([[SELECT event_id,reward_cents FROM player_event_quiz_scores
			WHERE account_id=? AND reward_status='pending' AND reward_cents>0 ORDER BY event_id LIMIT 20]], account.id)
		for _, row in ipairs(rows or {}) do
			local _, affected = awaitQuery([[UPDATE player_event_quiz_scores SET reward_status='applied',reward_applied_at=CURRENT_TIMESTAMP
				WHERE event_id=? AND account_id=? AND reward_status='pending']], row.event_id, account.id)
			if tonumber(affected or 0) == 1 then
				if isElement(player) and isPlayerLoggedIn(player) then
					local reward = math.max(0, math.floor(tonumber(row.reward_cents) or 0))
					giveMoneyToPlayer(player, reward, "nagroda za quiz OX")
					grantPlayerSkillExperience(player, "community_events", 15)
					notifyPlayer(player, ("Nagroda za quiz OX: %d,%02d zl."):format(math.floor(reward / 100), reward % 100), "success")
				else
					awaitQuery([[UPDATE player_event_quiz_scores SET reward_status='pending',reward_applied_at=NULL
						WHERE event_id=? AND account_id=? AND reward_status='applied']], row.event_id, account.id)
				end
			end
		end
	end)
end

function cancelPlayerEventQuiz(eventId)
	eventId = math.floor(tonumber(eventId) or 0)
	local state = quizRuns[eventId]
	if state then
		state.status = "cancelled"
		if state.timer and isTimer(state.timer) then killTimer(state.timer) end
		quizRuns[eventId] = nil
		for accountId, runner in pairs(state.participants) do
			if accountQuizRuns[accountId] == state then accountQuizRuns[accountId] = nil end
			if isElement(runner.player) then triggerClientEvent(runner.player, "rpg:playerQuizComplete", resourceRoot, eventId, runner.score, 0, 0) end
		end
	end
	async(function()
		awaitQuery("UPDATE player_event_quizzes SET status='cancelled',finished_at=CURRENT_TIMESTAMP WHERE event_id=? AND status IN ('registration','running')", eventId)
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "startPlayerEventQuiz" then
		local account = getAccountForPlayer(player)
		local eventId = math.floor(tonumber(value) or 0)
		if account and eventId > 0 then startPlayerQuiz(player, account, eventId) end
	elseif action == "answerPlayerEventQuiz" then
		local account = getAccountForPlayer(player)
		if account then submitPlayerQuizAnswer(player, account, value) end
	end
end)

addEventHandler("onPlayerQuit", root, function()
	local account = getAccountForPlayer(source)
	local accountId = account and tonumber(account.id)
	local state = accountId and accountQuizRuns[accountId]
	if not state then return end
	local runner = state.participants[accountId]
	if runner and runner.player == source then runner.player = false end
	accountQuizRuns[accountId] = nil
	if runner and not state.answered[accountId] then
		state.remainingAnswers = math.max(0, state.remainingAnswers - 1)
		if state.remainingAnswers == 0 then advancePlayerQuiz(state) end
	end
end)

addEventHandler("onResourceStart", resourceRoot, function()
	whenDatabaseReady(function()
		async(function()
			local rows = awaitQuery("SELECT event_id FROM player_event_quizzes WHERE status='running'")
			for _, row in ipairs(rows or {}) do
				local eventId = tonumber(row.event_id)
				awaitQuery("DELETE FROM player_event_quiz_answers WHERE event_id=?", eventId)
				awaitQuery("DELETE FROM player_event_quiz_scores WHERE event_id=?", eventId)
				awaitQuery([[UPDATE player_event_quizzes SET status='registration',current_round=0,started_at=NULL
					WHERE event_id=? AND status='running']], eventId)
			end
		end)
	end)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for _, state in pairs(quizRuns) do
		if state.timer and isTimer(state.timer) then killTimer(state.timer) end
	end
end)
