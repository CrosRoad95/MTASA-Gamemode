local suggestionBusy = {}
local categories = {
	jobs = "Prace", businesses = "Firmy", factions = "Frakcje", vehicles = "Pojazdy",
	activities = "Aktywności", quality_of_life = "Udogodnienia", other = "Inne",
}
local statuses = {
	open = "Nowa", reviewing = "Analizowana", planned = "Zaplanowana",
	in_progress = "W realizacji", implemented = "Wdrożona", declined = "Odrzucona",
}
local suggestionFeedCache, suggestionFeedCacheUntil = false, 0
local suggestionFeedLoading, suggestionFeedWaiters, suggestionFeedDirty = false, {}, false

local function sendPersonalizedSuggestions(player, account, feed)
	if not isElement(player) then return end
	async(function()
		local votesBySuggestion = {}
		if #feed.suggestions > 0 then
			local placeholders, params = {}, { account.id }
			for _, suggestion in ipairs(feed.suggestions) do
				placeholders[#placeholders + 1] = "?"
				params[#params + 1] = suggestion.id
			end
			local rows = awaitReadQuery("SELECT suggestion_id,vote FROM community_suggestion_votes WHERE account_id=? AND suggestion_id IN (" .. table.concat(placeholders, ",") .. ")", unpack(params))
			for _, row in ipairs(rows or {}) do votesBySuggestion[tonumber(row.suggestion_id)] = row.vote end
		end
		if not isElement(player) then return end
		local personalized = {}
		for _, original in ipairs(feed.suggestions) do
			local item = {}
			for key, value in pairs(original) do item[key] = value end
			item.myVote = votesBySuggestion[item.id]
			item.canModerate = (tonumber(account.adminRank) or 0) >= 2
			personalized[#personalized + 1] = item
		end
		triggerClientEvent(player, "rpg:communitySuggestionsData", resourceRoot, {
			suggestions = personalized, categories = categories, statuses = statuses,
			canModerate = (tonumber(account.adminRank) or 0) >= 2,
		})
	end)
end

local function sendCommunitySuggestions(player)
	local account = getAccountForPlayer(player)
	if not account then return end
	if suggestionFeedCache and getTickCount() < suggestionFeedCacheUntil then
		sendPersonalizedSuggestions(player, account, suggestionFeedCache)
		return
	end
	if suggestionFeedLoading then suggestionFeedWaiters[player] = true return end
	suggestionFeedLoading = true
	suggestionFeedDirty = false
	suggestionFeedWaiters[player] = true
	async(function()
		local results = awaitReadQueries({
			{ sql = [[SELECT s.id,s.author_name,s.author_account_id,s.title,s.details,s.category,s.status,s.created_at,s.updated_at,
				(SELECT COUNT(*) FROM community_suggestion_votes v WHERE v.suggestion_id=s.id AND v.vote='support') AS support_count,
				(SELECT COUNT(*) FROM community_suggestion_votes v WHERE v.suggestion_id=s.id AND v.vote='oppose') AS oppose_count,
				(SELECT COUNT(*) FROM community_suggestion_comments c WHERE c.suggestion_id=s.id) AS comment_count
				FROM community_suggestions s ORDER BY FIELD(s.status,'open','reviewing','planned','in_progress','implemented','declined'),s.created_at DESC,s.id DESC LIMIT 50]] },
			{ sql = [[SELECT suggestion_id,author_name,body,created_at FROM (
				SELECT c.suggestion_id,c.author_name,c.body,c.created_at,
				ROW_NUMBER() OVER (PARTITION BY c.suggestion_id ORDER BY c.id DESC) AS item_rank
				FROM community_suggestion_comments c JOIN (
					SELECT id FROM community_suggestions ORDER BY FIELD(status,'open','reviewing','planned','in_progress','implemented','declined'),created_at DESC,id DESC LIMIT 50
				) feed ON feed.id=c.suggestion_id
				) ranked WHERE item_rank<=5 ORDER BY suggestion_id,created_at DESC]] },
			{ sql = [[SELECT suggestion_id,previous_status,new_status,note,created_at,actor_name FROM (
				SELECT h.id AS history_id,h.suggestion_id,h.previous_status,h.new_status,h.note,h.created_at,
				COALESCE(a.username,'Administrator') AS actor_name,
				ROW_NUMBER() OVER (PARTITION BY h.suggestion_id ORDER BY h.id DESC) AS item_rank
				FROM community_suggestion_status_history h LEFT JOIN accounts a ON a.id=h.changed_by
				JOIN (
					SELECT id FROM community_suggestions ORDER BY FIELD(status,'open','reviewing','planned','in_progress','implemented','declined'),created_at DESC,id DESC LIMIT 50
				) feed ON feed.id=h.suggestion_id
				) ranked WHERE item_rank<=5 ORDER BY suggestion_id,history_id DESC]] },
		}) or {}
		if results == false then
			suggestionFeedLoading = false
			local waiters = suggestionFeedWaiters
			suggestionFeedWaiters = {}
			for waitingPlayer in pairs(waiters) do
				if isElement(waitingPlayer) then notifyPlayer(waitingPlayer, "Nie udało się pobrać tablicy propozycji. Spróbuj ponownie.", "error") end
			end
			return
		end
		if suggestionFeedDirty then
			suggestionFeedDirty = false
			suggestionFeedLoading = false
			suggestionFeedCache = false
			local waiters = suggestionFeedWaiters
			suggestionFeedWaiters = {}
			for waitingPlayer in pairs(waiters) do if isElement(waitingPlayer) then sendCommunitySuggestions(waitingPlayer) end end
			return
		end
		local suggestions, commentMap, suggestionById = {}, {}, {}
		for _, row in ipairs(results[1] and results[1].rows or {}) do
			local id = tonumber(row.id)
			suggestions[#suggestions + 1] = {
				id = id, author = row.author_name, authorId = tonumber(row.author_account_id),
				title = row.title, details = row.details, category = row.category,
				categoryName = categories[row.category] or categories.other,
				status = row.status, statusName = statuses[row.status] or statuses.open,
				createdAt = row.created_at, updatedAt = row.updated_at,
				support = tonumber(row.support_count) or 0, oppose = tonumber(row.oppose_count) or 0,
				commentCount = tonumber(row.comment_count) or 0,
				canModerate = (tonumber(account.adminRank) or 0) >= 2,
			}
			commentMap[id] = {}
			suggestions[#suggestions].statusHistory = {}
			suggestionById[id] = suggestions[#suggestions]
		end
		for _, row in ipairs(results[2] and results[2].rows or {}) do
			local id = tonumber(row.suggestion_id)
			local list = commentMap[id]
			if list and #list < 5 then list[#list + 1] = { author = row.author_name, body = row.body, createdAt = row.created_at } end
		end
		for _, row in ipairs(results[3] and results[3].rows or {}) do
			local id = tonumber(row.suggestion_id)
			local suggestion = suggestionById[id]
			if suggestion and #suggestion.statusHistory < 5 then
				suggestion.statusHistory[#suggestion.statusHistory + 1] = {
					from = row.previous_status and statuses[row.previous_status] or "Zgłoszona",
					to = statuses[row.new_status] or "Nowa",
					note = row.note, actor = row.actor_name, createdAt = row.created_at,
				}
			end
		end
		for _, suggestion in ipairs(suggestions) do suggestion.comments = commentMap[suggestion.id] or {} end
		suggestionFeedCache = { suggestions = suggestions }
		suggestionFeedCacheUntil = getTickCount() + 8000
		suggestionFeedLoading = false
		local waiters = suggestionFeedWaiters
		suggestionFeedWaiters = {}
		for waitingPlayer in pairs(waiters) do
			if isElement(waitingPlayer) then
				local waitingAccount = getAccountForPlayer(waitingPlayer)
				if waitingAccount then sendPersonalizedSuggestions(waitingPlayer, waitingAccount, suggestionFeedCache) end
			end
		end
	end)
end

local function suggestionAction(player, action, value)
	local account = getAccountForPlayer(player)
	if not account or suggestionBusy[player] then return end
	if action == "refreshCommunitySuggestions" then
		if checkRateLimit(player, "communitySuggestionsRefresh", 1500) then sendCommunitySuggestions(player) end
		return
	end
	if not checkRateLimit(player, "communitySuggestionAction", 1200) then return end
	local data = type(value) == "string" and fromJSON(value) or value
	if type(data) ~= "table" then return end
	suggestionBusy[player] = true
	async(function()
		local changed = false
		local function finish(message, kind)
			suggestionBusy[player] = nil
			if isElement(player) and message then notifyPlayer(player, message, kind or "info") end
			if changed then
				suggestionFeedCache = false
				suggestionFeedCacheUntil = 0
				if suggestionFeedLoading then suggestionFeedDirty = true end
			end
			if isElement(player) then sendCommunitySuggestions(player) end
		end
		if action == "submitCommunitySuggestion" then
			local title = tostring(data.title or ""):gsub("^%s+", ""):gsub("%s+$", "")
			local details = tostring(data.details or ""):gsub("^%s+", ""):gsub("%s+$", "")
			local category = tostring(data.category or "other")
			if #title < 5 or #title > 80 or #details < 20 or #details > 1000 or not categories[category]
				or title:find("[%c<>]") then
				finish("Tytuł powinien mieć 5–80 znaków, a opis 20–1000.", "error") return
			end
			local recent = awaitQuery("SELECT COUNT(*) AS total FROM community_suggestions WHERE author_account_id=? AND created_at>=NOW()-INTERVAL 1 DAY", account.id)
			if tonumber(recent and recent[1] and recent[1].total or 0) >= 3 then
				finish("Możesz dodać maksymalnie 3 propozycje dziennie.", "error") return
			end
			local inserted, _, suggestionId = awaitQuery([[INSERT INTO community_suggestions (author_account_id,author_name,title,details,category)
				VALUES (?,?,?,?,?)]], account.id, account.username, title, details, category)
			if inserted == false or not tonumber(suggestionId) then finish("Nie udało się opublikować propozycji.", "error") return end
			local historyResult = awaitQuery("INSERT INTO community_suggestion_status_history (suggestion_id,previous_status,new_status,changed_by,note) VALUES (?,NULL,'open',?,'Zgłoszenie utworzone')", suggestionId, account.id)
			if historyResult == false then
				awaitQuery("DELETE FROM community_suggestions WHERE id=? AND author_account_id=?", suggestionId, account.id)
				finish("Nie udało się zapisać historii zgłoszenia.", "error") return
			end
			changed = true
			finish("Propozycja opublikowana. Gracze mogą na nią głosować i komentować.", "success")
		elseif action == "voteCommunitySuggestion" then
			local id, vote = math.floor(tonumber(data.id) or 0), tostring(data.vote or "")
			if id < 1 or (vote ~= "support" and vote ~= "oppose") then finish(nil) return end
			local suggestion = awaitQuery("SELECT id,status FROM community_suggestions WHERE id=? LIMIT 1", id)
			if not suggestion or not suggestion[1] then finish("Nie znaleziono propozycji.", "error") return end
			if suggestion[1].status == "implemented" or suggestion[1].status == "declined" then
				finish("Głosowanie nad tą propozycją jest zamknięte.", "info") return
			end
			local existing = awaitQuery("SELECT vote FROM community_suggestion_votes WHERE suggestion_id=? AND account_id=? LIMIT 1", id, account.id)
			if existing and existing[1] and existing[1].vote == vote then
				local _, affected = awaitQuery("DELETE FROM community_suggestion_votes WHERE suggestion_id=? AND account_id=?", id, account.id)
				changed = tonumber(affected or 0) > 0
			else
				local result = awaitQuery([[INSERT INTO community_suggestion_votes (suggestion_id,account_id,vote) VALUES (?,?,?)
					ON DUPLICATE KEY UPDATE vote=VALUES(vote)]], id, account.id, vote)
				if result == false then finish("Nie udało się zapisać głosu.", "error") return end
				changed = true
			end
			finish(nil)
		elseif action == "commentCommunitySuggestion" then
			if not checkRateLimit(player, "communitySuggestionComment", 15000) then finish("Kolejny komentarz dodasz za chwilę.", "info") return end
			local id = math.floor(tonumber(data.id) or 0)
			local body = tostring(data.body or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if id < 1 or #body < 3 or #body > 500 then finish("Komentarz powinien mieć 3–500 znaków.", "error") return end
			local result, affected = awaitQuery([[INSERT INTO community_suggestion_comments (suggestion_id,author_account_id,author_name,body)
				SELECT id,?,?,? FROM community_suggestions WHERE id=? LIMIT 1]], account.id, account.username, body, id)
			if result == false or tonumber(affected or 0) < 1 then finish("Nie znaleziono propozycji lub komentarz nie został zapisany.", "error") else changed = true finish("Komentarz dodany.", "success") end
		elseif action == "moderateCommunitySuggestion" then
			if (tonumber(account.adminRank) or 0) < 2 then finish("Ta funkcja wymaga rangi administratora 2.", "error") return end
			local id, status = math.floor(tonumber(data.id) or 0), tostring(data.status or "")
			local note = tostring(data.note or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if id < 1 or not statuses[status] or #note > 300 then finish("Nieprawidłowy status lub notatka.", "error") return end
			local rows = awaitQuery("SELECT status FROM community_suggestions WHERE id=? LIMIT 1", id)
			local previous = rows and rows[1] and rows[1].status
			if not previous then finish("Nie znaleziono propozycji.", "error") return end
			if previous ~= status then
				local _, affected = awaitQuery("UPDATE community_suggestions SET status=? WHERE id=? AND status=?", status, id, previous)
				if tonumber(affected or 0) ~= 1 then finish("Status zmienił się równolegle. Odśwież listę.", "error") return end
				local historyResult = awaitQuery([[INSERT INTO community_suggestion_status_history (suggestion_id,previous_status,new_status,changed_by,note)
					VALUES (?,?,?,?,?)]], id, previous, status, account.id, note)
				if historyResult == false then
					awaitQuery("UPDATE community_suggestions SET status=? WHERE id=? AND status=?", previous, id, status)
					finish("Nie zapisano historii decyzji; zmiana statusu została wycofana.", "error") return
				end
				changed = true
			elseif #note > 0 then
				local historyResult = awaitQuery([[INSERT INTO community_suggestion_status_history (suggestion_id,previous_status,new_status,changed_by,note)
					VALUES (?,?,?,?,?)]], id, previous, status, account.id, note)
				changed = historyResult ~= false
			end
			finish("Zapisano decyzję i jej historię.", "success")
		else
			finish(nil)
		end
	end)
end

addEventHandler("rpg:internalAction", resourceRoot, function(player, action, value)
	if action == "refreshCommunitySuggestions" or action == "submitCommunitySuggestion"
		or action == "voteCommunitySuggestion" or action == "commentCommunitySuggestion"
		or action == "moderateCommunitySuggestion" then
		suggestionAction(player, action, value)
	end
end)

addEventHandler("onPlayerQuit", root, function() suggestionBusy[source] = nil end)
