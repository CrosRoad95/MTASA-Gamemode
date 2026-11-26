local cooperativeQueues = {}
local jobSpecialtySkills = {
	farmhand = "farming",
	angler = "fishing",
	craftsman = "crafting",
	paramedic = "ems_treatment",
	firefighter = "fire_extinguish",
	airport_ground = "airport_operations",
	cargo_sorter = "warehouse_operations",
	mechanic = "vehicle_maintenance",
	shop_clerk = "business_services",
	fuel_attendant = "business_services",
	service_advisor = "business_services",
	farm_processor = "food_processing",
	farm_chef = "food_cooking",
	trucker = "business_delivery",
	courier = "business_delivery",
}
local airportGroundMarker
local warehouseSortingMarker
local airportGroundNearStation = {}
local airportGroundChallenges = {}
local airportGroundLastTaskAt = {}
local warehouseSortingChallenges = {}
local warehouseSortingLastTaskAt = {}
local warehouseSortingNearStation = {}
local sendJobRecords
local cachedJobCompetitionPeriod
local cachedJobCompetitionPeriodEndsAt = 0
local jobUnpack = unpack or table.unpack
local jobLeaderboardCachePeriod
local jobLeaderboardCacheRows
local jobLeaderboardCacheAt = 0
local jobLeaderboardLoadPeriod
local jobLeaderboardLoadWaiters = {}

local function removeCooperativeWaiter(key, player)
	local queue = cooperativeQueues[key]
	if not queue then return end
	for index = #queue, 1, -1 do
		if queue[index] == player then
			table.remove(queue, index)
		end
	end
	if #queue == 0 then cooperativeQueues[key] = nil end
end

local function ensureJobCompetitionPeriod(forceRefresh)
	local now = getRealTime().timestamp
	if not forceRefresh and cachedJobCompetitionPeriod and cachedJobCompetitionPeriodEndsAt > now then
		return cachedJobCompetitionPeriod
	end
	awaitQuery([[INSERT IGNORE INTO job_competition_periods (period_key,starts_at,ends_at,status)
		SELECT CONCAT(DATE_FORMAT(CURDATE(),'%Y%m'),IF(DAY(CURDATE())<=14,'-A','-B')),
			IF(DAY(CURDATE())<=14,STR_TO_DATE(DATE_FORMAT(CURDATE(),'%Y-%m-01'),'%Y-%m-%d'),STR_TO_DATE(DATE_FORMAT(CURDATE(),'%Y-%m-15'),'%Y-%m-%d')),
			IF(DAY(CURDATE())<=14,DATE_ADD(STR_TO_DATE(DATE_FORMAT(CURDATE(),'%Y-%m-01'),'%Y-%m-%d'),INTERVAL 14 DAY),DATE_ADD(LAST_DAY(CURDATE()),INTERVAL 1 DAY)),
			'active']])
	local rows = awaitReadQuery([[SELECT period_key,ends_at,UNIX_TIMESTAMP(ends_at) AS ends_at_timestamp
		FROM job_competition_periods WHERE starts_at<=NOW() AND ends_at>NOW() ORDER BY starts_at DESC LIMIT 1]])
	cachedJobCompetitionPeriod = rows and rows[1] or nil
	cachedJobCompetitionPeriodEndsAt = tonumber(cachedJobCompetitionPeriod and cachedJobCompetitionPeriod.ends_at_timestamp) or 0
	return cachedJobCompetitionPeriod
end

local function closeExpiredJobPeriods()
	local active = ensureJobCompetitionPeriod(true)
	if not active then return end
	local expired = awaitReadQuery("SELECT period_key FROM job_competition_periods WHERE status='active' AND ends_at<=NOW() ORDER BY ends_at ASC LIMIT 24")
	if expired == false then
		outputDebugString("[San Andreas RPG] Nie udalo sie pobrac zakonczonych okresow rankingu prac; ponowienie nastapi przy kolejnym przebiegu.", 2)
		return
	end
	local bonusByRank = { 15, 12, 10, 8, 7, 6, 5, 4, 3, 2 }
	for _, period in ipairs(expired) do
		local rows = awaitReadQuery([[SELECT account_id,job_key,score_cents FROM account_job_period_stats
			WHERE period_key=? AND completed_runs>0 ORDER BY job_key ASC,score_cents DESC,completed_runs DESC,account_id ASC]], period.period_key)
		if rows == false then
			outputDebugString("[San Andreas RPG] Nie udalo sie odczytac rankingu prac; okres pozostaje otwarty do ponowienia.", 2)
			return
		end
		local previousJob, previousScore, rank, position, awarded = nil, nil, 0, 0, 0
		local rewards = {}
		for _, row in ipairs(rows) do
			if row.job_key ~= previousJob then previousJob, previousScore, rank, position, awarded = row.job_key, nil, 0, 0, 0 end
			position = position + 1
			local score = tonumber(row.score_cents) or 0
			if previousScore == nil or score ~= previousScore then rank = position end
			previousScore = score
			local bonus = bonusByRank[rank]
			if bonus and awarded < 15 then
				rewards[#rewards + 1] = {
					period.period_key, active.period_key, tonumber(row.account_id), row.job_key, rank, bonus,
				}
				awarded = awarded + 1
			end
		end
		local rewardsSaved = true
		for first = 1, #rewards, 100 do
			local values, params = {}, {}
			for index = first, math.min(#rewards, first + 99) do
				local reward = rewards[index]
				values[#values + 1] = "(?,?,?,?,?,?)"
				for _, value in ipairs(reward) do params[#params + 1] = value end
			end
			local result = awaitQuery([[INSERT IGNORE INTO job_competition_rewards
				(source_period_key,active_period_key,account_id,job_key,rank_position,bonus_percent) VALUES ]] .. table.concat(values, ","),
				jobUnpack(params, 1, #params))
			if result == false then
				rewardsSaved = false
				break
			end
		end
		if not rewardsSaved then
			outputDebugString("[San Andreas RPG] Nagrody rankingu prac nie zostaly zapisane; ponowienie nastapi przy kolejnym przebiegu.", 2)
			return
		end
		local closed = awaitQuery("UPDATE job_competition_periods SET status='closed' WHERE period_key=? AND status='active'", period.period_key)
		if closed == false then
			outputDebugString("[San Andreas RPG] Nie udalo sie zamknac okresu rankingu prac; zapisane nagrody sa idempotentne i operacja zostanie ponowiona.", 2)
			return
		end
	end
end

function loadJobSkillProgressForAccount(account, rows)
	account.jobSkills = {}
	rows = rows or awaitReadQuery(
		"SELECT job_key,job_level,job_experience,completed_runs,total_earned FROM account_job_skills WHERE account_id=?",
		account.id
	)
	for _, row in ipairs(rows or {}) do
		local xp = math.max(0, tonumber(row.job_experience) or 0)
		local perLevel = math.max(1, tonumber(RPG_CONFIG.skills.jobExperiencePerLevel) or 500)
		account.jobSkills[row.job_key] = {
			level = math.min(tonumber(RPG_CONFIG.skills.maximumLevel) or 50, math.floor(xp / perLevel) + 1),
			experience = xp,
			completedRuns = tonumber(row.completed_runs) or 0,
			totalEarned = tonumber(row.total_earned) or 0,
		}
	end
	return account.jobSkills
end

local function resumeJobLeaderboardWaiters(waiters, result, first)
	local last = math.min(#waiters, first + 49)
	for index = first, last do
		local waiter = waiters[index]
		if waiter and coroutine.status(waiter) == "suspended" then
			local ok, err = coroutine.resume(waiter, result)
			if not ok then outputDebugString("[San Andreas RPG] Blad kolejki rankingu prac: " .. tostring(err), 1) end
		end
	end
	if last < #waiters then
		setTimer(function() resumeJobLeaderboardWaiters(waiters, result, last + 1) end, 50, 1)
	end
end

local function awaitJobCompetitionLeaderboard(periodKey)
	local now = getTickCount()
	if jobLeaderboardCachePeriod == periodKey then
		local age = now - jobLeaderboardCacheAt
		if age >= 0 and age < 15000 then return jobLeaderboardCacheRows end
	end
	if jobLeaderboardLoadPeriod then
		local thread = coroutine.running()
		if not thread then return false end
		jobLeaderboardLoadWaiters[#jobLeaderboardLoadWaiters + 1] = thread
		local result = coroutine.yield()
		if result.periodKey == periodKey then return result.rows end
		return awaitJobCompetitionLeaderboard(periodKey)
	end

	jobLeaderboardLoadPeriod = periodKey
	local rows = awaitReadQuery([[SELECT s.job_key,a.username,s.score_cents,s.completed_runs,s.checkpoints_completed
		FROM account_job_period_stats s JOIN accounts a ON a.id=s.account_id
		WHERE s.period_key=? AND s.completed_runs>0 ORDER BY s.job_key ASC,s.score_cents DESC,s.completed_runs DESC,s.account_id ASC LIMIT 1000]],
		periodKey)
	local result = { periodKey = periodKey, rows = rows }
	if rows ~= false then
		jobLeaderboardCachePeriod = periodKey
		jobLeaderboardCacheRows = rows or {}
		jobLeaderboardCacheAt = now
		result.rows = jobLeaderboardCacheRows
	end
	jobLeaderboardLoadPeriod = nil
	local waiters = jobLeaderboardLoadWaiters
	jobLeaderboardLoadWaiters = {}
	if #waiters > 0 then setTimer(function() resumeJobLeaderboardWaiters(waiters, result, 1) end, 0, 1) end
	return result.rows
end

local function recordJobRun(player, jobKey, status, checkpoints, reward, startedAt)
	local account = getAccountForPlayer(player)
	if not account then return end
	local finishedAt = os.time()
	local beganAt = math.max(0, tonumber(startedAt) or finishedAt)
	local skillXp = math.max(1, tonumber(RPG_CONFIG.gameplay.progression.jobExperience) or 1)
	local perLevel = math.max(1, tonumber(RPG_CONFIG.skills.jobExperiencePerLevel) or 500)
	if status == "completed" then
		account.jobSkills = account.jobSkills or {}
		local skill = account.jobSkills[jobKey] or { experience = 0, level = 1, completedRuns = 0, totalEarned = 0 }
		local maxLevel = math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50)
		skill.experience = math.min(maxLevel * perLevel, (tonumber(skill.experience) or 0) + skillXp)
		skill.level = math.min(maxLevel, math.floor(skill.experience / perLevel) + 1)
		skill.completedRuns = (tonumber(skill.completedRuns) or 0) + 1
		skill.totalEarned = (tonumber(skill.totalEarned) or 0) + (tonumber(reward) or 0)
		account.jobSkills[jobKey] = skill
	end
	async(function()
		awaitQuery(
			"INSERT INTO account_job_runs (account_id,job_key,status,checkpoints_completed,reward,duration_seconds,started_at) VALUES (?,?,?,?,?,?,FROM_UNIXTIME(?))",
			account.id, tostring(jobKey), status, math.max(0, tonumber(checkpoints) or 0),
			math.max(0, tonumber(reward) or 0), math.max(0, finishedAt - beganAt), beganAt
		)
		if status == "completed" then
			awaitQuery(
				[[INSERT INTO account_job_skills (account_id,job_key,job_level,job_experience,completed_runs,total_earned,last_completed_at)
				VALUES (?,?,LEAST(FLOOR(?/?)+1,?),?,1,?,CURRENT_TIMESTAMP)
					ON DUPLICATE KEY UPDATE job_level=LEAST(FLOOR(LEAST(job_experience+VALUES(job_experience),?)/?)+1,?),
					job_experience=LEAST(job_experience+VALUES(job_experience),?),
					completed_runs=completed_runs+1,total_earned=total_earned+VALUES(total_earned),last_completed_at=CURRENT_TIMESTAMP]],
				account.id, tostring(jobKey), skillXp,
				perLevel, math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50),
				skillXp, math.max(0, tonumber(reward) or 0),
				math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50) * perLevel,
				perLevel,
				math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50) * perLevel,
				math.max(1, tonumber(RPG_CONFIG.skills.maximumLevel) or 50)
			)
			local period = ensureJobCompetitionPeriod()
			if period and period.period_key then
				awaitQuery([[INSERT INTO account_job_period_stats
					(period_key,account_id,job_key,completed_runs,score_cents,checkpoints_completed,duration_seconds)
					VALUES (?,?,?,1,?,?,?) ON DUPLICATE KEY UPDATE completed_runs=completed_runs+1,
					score_cents=score_cents+VALUES(score_cents),checkpoints_completed=checkpoints_completed+VALUES(checkpoints_completed),
					duration_seconds=duration_seconds+VALUES(duration_seconds)]],
					period.period_key, account.id, tostring(jobKey),
					math.floor(math.max(0, tonumber(reward) or 0) * 100), math.max(0, tonumber(checkpoints) or 0), math.max(0, finishedAt - beganAt))
			end
		end
	end)
end

sendJobRecords = function(player)
	local account = getAccountForPlayer(player)
	if not account then return end
	local skills = {}
	for key, skill in pairs(account.jobSkills or {}) do
		skills[#skills + 1] = {
			job_key = key,
			job_level = tonumber(skill.level) or 1,
			job_experience = tonumber(skill.experience) or 0,
			completed_runs = tonumber(skill.completedRuns) or 0,
			total_earned = tonumber(skill.totalEarned) or 0,
		}
	end
	async(function()
		local runs = awaitReadQuery(
			"SELECT job_key,status,checkpoints_completed,reward,duration_seconds,finished_at FROM account_job_runs WHERE account_id=? ORDER BY id DESC LIMIT 20",
			account.id
		)
		local period = ensureJobCompetitionPeriod()
		local leaderboard = awaitJobCompetitionLeaderboard(period and period.period_key or "") or {}
		local ownRewards = awaitReadQuery([[SELECT job_key,rank_position,bonus_percent FROM job_competition_rewards
			WHERE account_id=? AND active_period_key=?]], account.id, period and period.period_key or "") or {}
		if isElement(player) then
			triggerClientEvent(player, "rpg:jobRecordsData", resourceRoot, skills, runs or {}, leaderboard, ownRewards, period and tostring(period.ends_at) or "")
		end
	end)
end

local function awardJobCompletion(player, job, experience)
	local account = getAccountForPlayer(player)
	if not account then
		return
	end

	local run = activeJobs[player]
	local skill = account.jobSkills and run and account.jobSkills[run.key]
	local skillLevel = skill and tonumber(skill.level) or 1
	local rewardRate = math.max(0, tonumber(RPG_CONFIG.skills.rewardBonusPercentPerLevel) or 0)
	local jobSpecialtySkill = run and jobSpecialtySkills[run.key]
	local activityMultiplier = jobSpecialtySkill and type(getPlayerSkillRewardMultiplier) == "function"
		and getPlayerSkillRewardMultiplier(player, jobSpecialtySkill) or 1
	local basePayout = math.floor(job.pay * (1 + math.max(0, skillLevel - 1) * rewardRate / 100) * activityMultiplier)
	trackAchievementProgress(player, "jobs", 1)
	trackCityProjectProgress(player, "city_work", 1)
	if job.cooperative then
		trackAchievementProgress(player, "coop", 1)
	end
	local checkpoints = run and (run.group and math.max(0, run.group.stage - 1)
		or (job.workMode and math.max(0, tonumber(run.taskCount) or 0) or #job.route)) or #job.route
	local runStartedAt = run and (run.startedAt or (run.group and run.group.startedAt)) or os.time()
	async(function()
		local period = ensureJobCompetitionPeriod()
		local rewards = period and run and awaitReadQuery("SELECT bonus_percent FROM job_competition_rewards WHERE account_id=? AND job_key=? AND active_period_key=? LIMIT 1", account.id, run.key, period.period_key) or nil
		local bonusPercent = rewards and rewards[1] and math.max(0, tonumber(rewards[1].bonus_percent) or 0) or 0
		local payout = math.floor(basePayout * (1 + bonusPercent / 100))
		if isElement(player) then giveMoneyToPlayer(player, payout * 100, "ukończenie pracy") end
		if run then recordJobRun(player, run.key, "completed", checkpoints, payout, runStartedAt) end
	end)
	account.experience = account.experience + experience
	local requiredExperience = account.level * RPG_CONFIG.gameplay.progression.experiencePerLevel
	if account.experience >= requiredExperience then
		account.experience = account.experience - requiredExperience
		account.level = account.level + 1
		trackAchievementProgress(player, "level", 1)
		notifyPlayer(player, "Awans na poziom " .. account.level .. "!", "success")
	end
	sendPlayerProfile(player)
end

function recordWorkJobProgress(player, jobKey, amount)
	if not isElement(player) or not isPlayerLoggedIn(player) then return false end
	local run = activeJobs[player]
	local job = run and RPG_CONFIG.jobs[run.key]
	if not job or not job.workMode or run.key ~= tostring(jobKey) then return false end
	run.taskCount = math.min(job.tasksPerShift, (tonumber(run.taskCount) or 0) + math.max(1, math.floor(tonumber(amount) or 1)))
	if run.taskCount < job.tasksPerShift then
		sendPlayerProfile(player)
		return true
	end
	awardJobCompletion(player, job, RPG_CONFIG.gameplay.progression.jobExperience)
	run.taskCount = 0
	run.startedAt = os.time()
	notifyPlayer(player, "Zmiana rozliczona. Wykonuj dalej obowiazki, aby rozwijac specjalizacje.", "success")
	sendPlayerProfile(player)
	return true
end

local airportGroundQuestionSets = {
	{
		prompt = "Manifest: lot do San Fierro. Na ktory stojak kierujesz oznaczony bagaz?",
		options = { "San Fierro (SFO)", "Las Venturas (LVA)", "Los Santos (LSX)" }, answer = 1,
	},
	{
		prompt = "Przed podpieciem paliwa do samolotu: jaka jest pierwsza czynnoscia bezpieczenstwa?",
		options = { "Zabezpieczyc kola klinami", "Uruchomic silniki", "Otworzyc ladownie" }, answer = 1,
	},
	{
		prompt = "Etykieta ladunku oznacza material kruchy. Jak go ukladasz?",
		options = { "Na spodzie pod ciezkimi skrzyniami", "Oddzielnie i na gorze ladunku", "Razem z bagazem luznym" }, answer = 2,
	},
	{
		prompt = "Kontrola przed wypchnieciem samolotu: co musi byc wolne?",
		options = { "Strefa wokol kol i dysz", "Terminal pasazerski", "Punkt odprawy bagazowej" }, answer = 1,
	},
}

local warehouseSortingQuestionSets = {
	{ prompt = "Etykieta: SZKLO / GORA. Jak ulozysz paczke na palecie?", options = { "Pod ciezkimi skrzyniami", "Na gorze, osobno i stabilnie", "Dowolnie, etykieta jest tylko opisowa" }, answer = 2 },
	{ prompt = "Manifest wskazuje dostawe do Las Venturas. Ktory sektor wybierasz?", options = { "LV / wschodnie trasy", "SF / polnocny zachod", "LS / poludniowe trasy" }, answer = 1 },
	{ prompt = "Skaner wykryl podwojny kod tej samej paczki. Co robisz?", options = { "Wysylasz oba wpisy", "Oznaczasz blad i weryfikujesz etykiete", "Usuwasz cala dostawe z manifestu" }, answer = 2 },
	{ prompt = "Paleta ma niestabilny ladunek i wystajace elementy. Co robisz przed transportem?", options = { "Zabezpieczasz ladunek i zglaszasz uszkodzenie", "Zwiekszasz predkosc wozka", "Dokladasz kolejny ladunek na gore" }, answer = 1 },
	{ prompt = "Towar ma priorytet ekspresowy i termin za 10 minut. Jaki jest nastepny krok?", options = { "Odkladasz go do zwyklej zmiany", "Kierujesz go do strefy wysylek priorytetowych", "Czekasz na zamkniecie magazynu" }, answer = 2 },
}

local function issueAirportGroundChallenge(player)
	local question = airportGroundQuestionSets[math.random(1, #airportGroundQuestionSets)]
	local challenge = {
		prompt = question.prompt,
		options = question.options,
		answer = question.answer,
		challengeId = math.random(100000, 999999),
	}
	airportGroundChallenges[player] = challenge
	return challenge
end

function getAirportGroundTaskForPlayer(player)
	local run = activeJobs[player]
	local challenge = airportGroundChallenges[player]
	if not run or run.key ~= "airport_ground" or not airportGroundNearStation[player] or not challenge then return false end
	return { prompt = challenge.prompt, options = challenge.options, challengeId = challenge.challengeId }
end

local function issueWarehouseSortingChallenge(player)
	local question = warehouseSortingQuestionSets[math.random(1, #warehouseSortingQuestionSets)]
	local challenge = { prompt = question.prompt, options = question.options, answer = question.answer, challengeId = math.random(100000, 999999) }
	warehouseSortingChallenges[player] = challenge
	return challenge
end

function getWarehouseSortingTaskForPlayer(player)
	local run = activeJobs[player]
	local job = run and RPG_CONFIG.jobs[run.key]
	local challenge = warehouseSortingChallenges[player]
	if not run or run.key ~= "cargo_sorter" or not job or not challenge
		or getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0 or distanceFromPoint(player, job.start) > 4 then return false end
	return { prompt = challenge.prompt, options = challenge.options, challengeId = challenge.challengeId }
end

local function createJobCheckpoint(player, job)
	local run = activeJobs[player]
	if not run then
		return
	end

	local point = job.route[run.stage]
	if not point then
			awardJobCompletion(player, job, RPG_CONFIG.gameplay.progression.jobExperience)
		if isElement(run.vehicle) then
			destroyElement(run.vehicle)
		end
		activeJobs[player] = nil
		savePlayerAccount(player)
		sendPlayerProfile(player)
		notifyPlayer(player, "Praca ukończona. Wypłata: " .. job.pay .. ",00 zł.", "success")
		return
	end

	local config = RPG_CONFIG.presentation.markers.jobCheckpoint
	local marker =
		createMarker(
			point[1], point[2], point[3] - 1,
			"checkpoint", config.radius,
			config.color[1], config.color[2], config.color[3], config.alpha
		)
	run.marker = marker
	setElementDimension(marker, getElementDimension(player))
	addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
		if hit ~= player or not matchingDimension or not activeJobs[player] then
			return
		end
		if run.vehicle and getPedOccupiedVehicle(player) ~= run.vehicle then
			notifyPlayer(player, "Dojedź do punktu pojazdem służbowym.", "error")
			return
		end

		if job.itemReward then
			giveItemToPlayer(player, job.itemReward.name, job.itemReward.amount)
		end
		destroyElement(marker)
		run.stage = run.stage + 1
		createJobCheckpoint(player, job)
	end)
end

local function createCoopCheckpoint(group)
	local job = RPG_CONFIG.jobs[group.key]
	if not job then return end
	local point = job.route[group.stage]
	if not point then
		for member in pairs(group.players) do
			if isElement(member) then
				awardJobCompletion(member, job, RPG_CONFIG.gameplay.progression.coopExperience)
				activeJobs[member] = nil
				savePlayerAccount(member)
				sendPlayerProfile(member)
				notifyPlayer(member, "Wspolna praca ukonczona.", "success")
			end
		end
		if isElement(group.vehicle) then
			destroyElement(group.vehicle)
		end
		return
	end

	local markerConfig = RPG_CONFIG.presentation.markers.coopCheckpoint
	local marker = createMarker(
			point[1], point[2], point[3] - 1,
			"checkpoint", markerConfig.radius,
			markerConfig.color[1], markerConfig.color[2], markerConfig.color[3], markerConfig.alpha
		)
	group.marker = marker
	setElementDimension(marker, getElementDimension(group.driver))
	addEventHandler("onMarkerHit", marker, function(hit, matchingDimension)
		if
			not matchingDimension
			or not group.players[hit]
			or getPedOccupiedVehicle(hit) ~= group.vehicle
		then
			return
		end

		local x, y, z = getElementPosition(group.vehicle)
		for member in pairs(group.players) do
			if not isElement(member) then
				return
			end
			local mx, my, mz = getElementPosition(member)
			if getDistanceBetweenPoints3D(x, y, z, mx, my, mz) > RPG_CONFIG.gameplay.distances.jobCheckpoint then
				notifyPlayer(hit, "Obaj gracze muszą być przy pojeździe.")
				return
			end
		end

		destroyElement(marker)
		group.stage = group.stage + 1
		createCoopCheckpoint(group)
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "setJobWaypoint" then
		if not checkRateLimit(player, "jobWaypoint", 1000) then return end
		local job = RPG_CONFIG.jobs[tostring(value or "")]
		if not job or type(job.start) ~= "table" then return end
		triggerClientEvent(player, "rpg:jobWaypoint", resourceRoot, job.start[1], job.start[2], job.start[3], job.label)
		return
	end
	if action == "refreshJobRecords" then
		if checkRateLimit(player, "jobRecords", 1000) then sendJobRecords(player) end
		return
	end
	if action == "startJob" then
		if not checkRateLimit(player, "job", RPG_CONFIG.gameplay.cooldownsMs.job) then
			return
		end

		local key = tostring(value or "")
		local job = RPG_CONFIG.jobs[key]
		local account = getAccountForPlayer(player)
		if not job or account.level < job.level then
			notifyPlayer(player, "Nie spełniasz wymagań tej pracy.", "error")
			return
		end
		if job and job.requiredFaction and (getFactionForPlayer(player) ~= job.requiredFaction or not isPlayerOnFactionDuty(player, job.requiredFaction)) then
			notifyPlayer(player, "Ta zmiana wymaga sluzby we wlasciwej frakcji.", "error")
			return
		end
		if job.businessShiftType then
			local shiftRows
			if job.businessShiftType == "service" then
				shiftRows = awaitReadQuery([[SELECT shift.id FROM player_business_shifts shift
					JOIN player_business_locations location ON location.id=shift.station_id AND location.status='open'
					WHERE shift.account_id=? AND shift.active_account_id=shift.account_id AND shift.status='open'
					AND location.station_type IN ('office','workshop') LIMIT 1]], account.id)
			elseif job.businessShiftType == "any" then
				shiftRows = awaitReadQuery([[SELECT id FROM player_business_shifts
					WHERE account_id=? AND active_account_id=account_id AND status='open' LIMIT 1]], account.id)
			else
				shiftRows = awaitReadQuery([[SELECT shift.id FROM player_business_shifts shift
					JOIN player_business_locations location ON location.id=shift.station_id AND location.status='open'
					WHERE shift.account_id=? AND shift.active_account_id=shift.account_id AND shift.status='open'
					AND location.station_type=? LIMIT 1]], account.id, job.businessShiftType)
			end
			if not shiftRows or not shiftRows[1] then
				notifyPlayer(player, "Najpierw rozpocznij aktywna zmiane w wymaganym oddziale firmy.", "error")
				return
			end
		end
		if activeJobs[player] then
			notifyPlayer(player, "Najpierw zakończ obecną pracę.", "error")
			return
		end
		if distanceFromPoint(player, job.start) > RPG_CONFIG.gameplay.distances.jobStart then
			notifyPlayer(player, "Podejdź do punktu rozpoczęcia pracy.", "error")
			return
		end
		if job.workMode then
			activeJobs[player] = { key = key, workMode = true, taskCount = 0, startedAt = os.time() }
			if key == "airport_ground" and distanceFromPoint(player, job.start) <= 4 then
				airportGroundNearStation[player] = true
				issueAirportGroundChallenge(player)
			end
			if key == "cargo_sorter" and distanceFromPoint(player, job.start) <= 4 then
				warehouseSortingNearStation[player] = true
				issueWarehouseSortingChallenge(player)
			end
			sendPlayerProfile(player)
			notifyPlayer(player, "Rozpoczeto zmiane: " .. job.label .. ". Wykonaj " .. job.tasksPerShift .. " obowiazkow tej profesji, aby rozliczyc zmiane.", "success")
			return
		end

		if job.cooperative then
			local queue = cooperativeQueues[key] or {}
			cooperativeQueues[key] = queue
			local partner
			while #queue > 0 and not partner do
				local candidate = table.remove(queue, 1)
				local candidateRun = isElement(candidate) and activeJobs[candidate] or nil
				if candidateRun and candidateRun.key == key and candidateRun.waiting then
					partner = candidate
				end
			end
			if #queue == 0 then cooperativeQueues[key] = nil end
			if
				partner
				and partner ~= player
			then
				local group = {
					players = { [partner] = true, [player] = true },
					key = key,
					driver = partner,
					stage = 1,
					startedAt = os.time(),
				}
				activeJobs[partner] = { key = key, group = group }
				activeJobs[player] = { key = key, group = group }
				local spawnOffset = job.vehicleSpawnOffset or RPG_CONFIG.gameplay.vehicle.defaultSpawnOffset
				group.vehicle = createVehicle(
					job.vehicleModel,
					job.start[1] + spawnOffset[1],
					job.start[2] + spawnOffset[2],
					job.start[3] + spawnOffset[3],
					0, 0, job.vehicleRotation or RPG_CONFIG.gameplay.vehicle.defaultSpawnRotation
				)
				if not group.vehicle then
					activeJobs[partner] = nil
					activeJobs[player] = nil
					for member in pairs(group.players) do
						notifyPlayer(member, "Nie udalo sie przygotowac pojazdu sluzbowego. Sprobuj ponownie.", "error")
						sendPlayerProfile(member)
					end
					return
				end
				warpPedIntoVehicle(partner, group.vehicle)
				warpPedIntoVehicle(player, group.vehicle)
				createCoopCheckpoint(group)
				for member in pairs(group.players) do
					notifyPlayer(member, "Ekipa gotowa. Wspolna trasa: " .. job.label .. ".")
					sendPlayerProfile(member)
				end
			else
				cooperativeQueues[key] = cooperativeQueues[key] or {}
				cooperativeQueues[key][#cooperativeQueues[key] + 1] = player
				activeJobs[player] = { key = key, waiting = true }
				notifyPlayer(player, "Oczekiwanie w kolejce pracy: " .. job.label .. ". Drugi gracz dolaczy z panelu prac.")
				sendPlayerProfile(player)
			end
			return
		end

		local run = { key = key, stage = 1, startedAt = os.time() }
		activeJobs[player] = run
		local model = job.vehicleModel
		if model then
			local spawnOffset = job.vehicleSpawnOffset or RPG_CONFIG.gameplay.vehicle.defaultSpawnOffset
			run.vehicle = createVehicle(
					model,
					job.start[1] + spawnOffset[1],
					job.start[2] + spawnOffset[2],
					job.start[3] + spawnOffset[3],
					0, 0, job.vehicleRotation or RPG_CONFIG.gameplay.vehicle.defaultSpawnRotation
				)
			if run.vehicle then
				warpPedIntoVehicle(player, run.vehicle)
			end
		end
		createJobCheckpoint(player, job)
		sendPlayerProfile(player)
		notifyPlayer(player, "Rozpoczęto pracę: " .. job.label .. ".")
		return
	end

	if action == "performAirportGroundTask" then
		local run = activeJobs[player]
		local job = run and RPG_CONFIG.jobs[run.key]
		local challengeId, answer = tostring(value or ""):match("^(%d+):(%d+)$")
		challengeId, answer = tonumber(challengeId), tonumber(answer)
		if not run or run.key ~= "airport_ground" or not job or not airportGroundNearStation[player]
			or getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0
			or distanceFromPoint(player, job.start) > 4 then
			notifyPlayer(player, "Podejdz do stanowiska operacyjnego lotniska i rozpocznij te zmiane.", "error")
			return
		end
		if not checkRateLimit(player, "airportGroundTask", 2000) then return end
		local challenge = airportGroundChallenges[player]
		if not challenge then issueAirportGroundChallenge(player); sendPlayerProfile(player); return end
		if challengeId ~= challenge.challengeId then
			notifyPlayer(player, "Lista kontrolna zostala odswiezona. Uzyj aktualnej karty w panelu prac.", "info")
			return
		end
		if answer ~= challenge.answer then
			notifyPlayer(player, "Odpowiedz nie zgadza sie z lista kontrolna. Sprawdz opis i sprobuj ponownie.", "error")
			return
		end
		local now = os.time()
		if airportGroundLastTaskAt[player] and now - airportGroundLastTaskAt[player] < 8 then
			notifyPlayer(player, "Wykonaj pelna obsluge przed kolejnym zleceniem.", "info")
			return
		end
		airportGroundLastTaskAt[player] = now
		airportGroundChallenges[player] = nil
		grantPlayerSkillExperience(player, "airport_operations", 18)
		trackCityProjectProgress(player, "city_services", 1)
		if recordWorkJobProgress then recordWorkJobProgress(player, "airport_ground", 1) end
		if activeJobs[player] and activeJobs[player].key == "airport_ground" then issueAirportGroundChallenge(player) end
		notifyPlayer(player, "Lista kontrolna zaliczona. Raport trafia do zmiany naziemnej.", "success")
		sendPlayerProfile(player)
		return
	end
	if action == "performWarehouseSortingTask" then
		local run = activeJobs[player]
		local job = run and RPG_CONFIG.jobs[run.key]
		local challengeId, answer = tostring(value or ""):match("^(%d+):(%d+)$")
		challengeId, answer = tonumber(challengeId), tonumber(answer)
		if not run or run.key ~= "cargo_sorter" or not job or not warehouseSortingNearStation[player]
			or getElementInterior(player) ~= 0 or getElementDimension(player) ~= 0
			or distanceFromPoint(player, job.start) > 4 then
			notifyPlayer(player, "Podejdz do stanowiska sortowania i rozpocznij zmiane magazynowa.", "error")
			return
		end
		if not checkRateLimit(player, "warehouseSortingTask", 2000) then return end
		local challenge = warehouseSortingChallenges[player]
		if not challenge then issueWarehouseSortingChallenge(player); sendPlayerProfile(player); return end
		if challengeId ~= challenge.challengeId then
			notifyPlayer(player, "Manifest zostal odswiezony. Rozwiaz aktualne zadanie z panelu prac.", "info")
			return
		end
		if answer ~= challenge.answer then
			notifyPlayer(player, "Ta decyzja narusza zasady obslugi ladunku. Sprawdz etykiete i sprobuj ponownie.", "error")
			return
		end
		local now = os.time()
		if warehouseSortingLastTaskAt[player] and now - warehouseSortingLastTaskAt[player] < 8 then
			notifyPlayer(player, "Przygotuj ladunek przed kolejnym skanem manifestu.", "info")
			return
		end
		warehouseSortingLastTaskAt[player] = now
		warehouseSortingChallenges[player] = nil
		grantPlayerSkillExperience(player, "warehouse_operations", 18)
		trackCityProjectProgress(player, "city_trade", 1)
		if type(trackDailyContractProgress) == "function" then trackDailyContractProgress(player, "warehouse_sorting", 1) end
		if recordWorkJobProgress then recordWorkJobProgress(player, "cargo_sorter", 1) end
		if activeJobs[player] and activeJobs[player].key == "cargo_sorter" then issueWarehouseSortingChallenge(player) end
		notifyPlayer(player, "Ladunek poprawnie zeskanowany i skierowany do wlasciwej strefy.", "success")
		sendPlayerProfile(player)
		return
	end
	if action == "stopJob" then
		local run = activeJobs[player]
		if not run then
			return
		end

		if run.group then
			local group = run.group
			for member in pairs(group.players) do
				recordJobRun(member, run.key, "cancelled", math.max(0, group.stage - 1), 0, group.startedAt)
			end
			if group.marker and isElement(group.marker) then
				destroyElement(group.marker)
			end
			if isElement(group.vehicle) then
				destroyElement(group.vehicle)
			end
			for member in pairs(group.players) do
				if isElement(member) then
					activeJobs[member] = nil
					notifyPlayer(member, "Praca zespołowa przerwana.")
					sendPlayerProfile(member)
				end
			end
		else
			recordJobRun(player, run.key, "cancelled", run.workMode and (tonumber(run.taskCount) or 0) or math.max(0, run.stage - 1), 0, run.startedAt)
			if run.waiting then removeCooperativeWaiter(run.key, player) end
			if isElement(run.marker) then
				destroyElement(run.marker)
			end
			if isElement(run.vehicle) then
				destroyElement(run.vehicle)
			end
			activeJobs[player] = nil
			airportGroundNearStation[player], airportGroundChallenges[player], airportGroundLastTaskAt[player] = nil, nil, nil
			warehouseSortingNearStation[player], warehouseSortingChallenges[player], warehouseSortingLastTaskAt[player] = nil, nil, nil
			sendPlayerProfile(player)
			notifyPlayer(player, "Zakończono pracę.")
		end
	end
end)

function cleanPlayerJob(player)
	local run = activeJobs[player]
	if not run then
		return
	end

	if run.group then
		local group = run.group
		for member in pairs(group.players) do
			if member ~= player then
				recordJobRun(member, run.key, "abandoned", math.max(0, group.stage - 1), 0, group.startedAt)
			end
		end
		if group.marker and isElement(group.marker) then
			destroyElement(group.marker)
		end
		if isElement(group.vehicle) then
			destroyElement(group.vehicle)
		end
		for member in pairs(group.players) do
			if member ~= player and isElement(member) then
				activeJobs[member] = nil
				notifyPlayer(member, "Partner opuścił ekipę.")
			end
		end
	else
		recordJobRun(player, run.key, "abandoned", run.workMode and (tonumber(run.taskCount) or 0) or math.max(0, run.stage - 1), 0, run.startedAt)
		if isElement(run.marker) then
			destroyElement(run.marker)
		end
		if isElement(run.vehicle) then
			destroyElement(run.vehicle)
		end
	end

	if run.waiting then removeCooperativeWaiter(run.key, player) end
	activeJobs[player] = nil
	airportGroundNearStation[player], airportGroundChallenges[player], airportGroundLastTaskAt[player] = nil, nil, nil
	warehouseSortingNearStation[player], warehouseSortingChallenges[player], warehouseSortingLastTaskAt[player] = nil, nil, nil
end

addEventHandler("onPlayerQuit", root, function()
	airportGroundNearStation[source], airportGroundChallenges[source], airportGroundLastTaskAt[source] = nil, nil, nil
	warehouseSortingNearStation[source], warehouseSortingChallenges[source], warehouseSortingLastTaskAt[source] = nil, nil, nil
end)

addEventHandler("onResourceStart", resourceRoot, function()
	local airportJob = RPG_CONFIG.jobs.airport_ground
	if airportJob and type(airportJob.start) == "table" then
		airportGroundMarker = createMarker(airportJob.start[1], airportJob.start[2], airportJob.start[3] - 1,
			"cylinder", 2.2, 72, 156, 230, 95)
		if airportGroundMarker then
			setElementInterior(airportGroundMarker, 0)
			setElementDimension(airportGroundMarker, 0)
			addEventHandler("onMarkerHit", airportGroundMarker, function(hit, matchingDimension)
				if not isElement(hit) or getElementType(hit) ~= "player" or not matchingDimension or not isPlayerLoggedIn(hit) then return end
				airportGroundNearStation[hit] = true
				local run = activeJobs[hit]
				if run and run.key == "airport_ground" and not airportGroundChallenges[hit] then issueAirportGroundChallenge(hit) end
				sendPlayerProfile(hit)
			end)
			addEventHandler("onMarkerLeave", airportGroundMarker, function(hit, matchingDimension)
				if not isElement(hit) or getElementType(hit) ~= "player" or not matchingDimension then return end
				airportGroundNearStation[hit], airportGroundChallenges[hit] = nil, nil
				if isPlayerLoggedIn(hit) then sendPlayerProfile(hit) end
			end)
		end
	end
	local warehouseJob = RPG_CONFIG.jobs.cargo_sorter
	if warehouseJob and type(warehouseJob.start) == "table" then
		warehouseSortingMarker = createMarker(warehouseJob.start[1], warehouseJob.start[2], warehouseJob.start[3] - 1,
			"cylinder", 2.2, 219, 159, 78, 100)
		if warehouseSortingMarker then
			setElementInterior(warehouseSortingMarker, 0)
			setElementDimension(warehouseSortingMarker, 0)
			addEventHandler("onMarkerHit", warehouseSortingMarker, function(hit, matchingDimension)
				if not isElement(hit) or getElementType(hit) ~= "player" or not matchingDimension or not isPlayerLoggedIn(hit) then return end
				warehouseSortingNearStation[hit] = true
				local run = activeJobs[hit]
				if run and run.key == "cargo_sorter" and not warehouseSortingChallenges[hit] then issueWarehouseSortingChallenge(hit) end
				sendPlayerProfile(hit)
			end)
			addEventHandler("onMarkerLeave", warehouseSortingMarker, function(hit, matchingDimension)
				if not isElement(hit) or getElementType(hit) ~= "player" or not matchingDimension then return end
				warehouseSortingNearStation[hit], warehouseSortingChallenges[hit] = nil, nil
				if isPlayerLoggedIn(hit) then sendPlayerProfile(hit) end
			end)
		end
	end
	whenDatabaseReady(function()
		async(function()
			closeExpiredJobPeriods()
			setTimer(function() async(closeExpiredJobPeriods) end, 5 * 60 * 1000, 0)
		end)
	end)
end)
