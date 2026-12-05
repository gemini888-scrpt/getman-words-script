-- getman words v2.6 (fast legit typing + static 3 hints + nouns & infinitives v11 + Lua 5.1)
if type(getgenv) == "function" and type(getgenv().__GWCleanup) == "function" then
	pcall(getgenv().__GWCleanup)
end
getgenv().__GWGen = (getgenv().__GWGen or 0) + 1
local GEN = getgenv().__GWGen
local function alive() return getgenv().__GWGen == GEN end

local P = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local Http = game:GetService("HttpService")
local LP = P.LocalPlayer

local WG = RS:WaitForChild("WordGame", 30)
local Action = WG and WG:WaitForChild("Action", 15)
local State = WG and WG:WaitForChild("State", 15)
if not (Action and State) then return end

local conns = {}
local function bind(sig, fn)
	local c = sig:Connect(fn)
	table.insert(conns, c)
	return c
end

local CFG_FILE = "getman_cfg_v2.json"
local CACHE = "getman_words_v11.txt"
local LEARN_FILE = "getman_learned.txt"
local BAD_FILE = "getman_bad.txt"
local notify
local pendingToast = nil

local function showToast(msg)
	if notify then
		notify(msg)
	else
		pendingToast = msg
	end
end

-- Зеркала для существительных (И.п., ед.ч.), глаголов (инфинитив) и частотного списка
local NOUN_MIRRORS = {
	"https://raw.githubusercontent.com/Harrix/Russian-Nouns/main/dist/russian_nouns.txt",
	"https://cdn.jsdelivr.net/gh/Harrix/Russian-Nouns@main/dist/russian_nouns.txt",
}
local VERB_MIRRORS = {
	"https://raw.githubusercontent.com/wooorm/dictionaries/main/dictionaries/ru/index.dic",
	"https://cdn.jsdelivr.net/gh/wooorm/dictionaries@main/dictionaries/ru/index.dic",
}
local FREQ_MIRRORS = {
	"https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/ru/ru_50k.txt",
	"https://cdn.jsdelivr.net/gh/hermitdave/FrequencyWords@master/content/2018/ru/ru_50k.txt",
}

local INF_2 = { ["ть"] = true, ["ти"] = true, ["чь"] = true }
local INF_4 = { ["ться"] = true, ["тись"] = true, ["чься"] = true }
local EXCLUDE_INF = {
	["пять"]=true, ["шесть"]=true, ["семь"]=true, ["восемь"]=true, ["девять"]=true, ["десять"]=true,
	["одиннадцать"]=true, ["двенадцать"]=true, ["тринадцать"]=true, ["четырнадцать"]=true,
	["пятнадцать"]=true, ["шестнадцать"]=true, ["семнадцать"]=true, ["восемнадцать"]=true,
	["девятнадцать"]=true, ["двадцать"]=true, ["тридцать"]=true, ["пятьдесят"]=true,
	["шестьдесят"]=true, ["семьдесят"]=true, ["восемьдесят"]=true,
	["чуть"]=true, ["опять"]=true, ["почти"]=true, ["вспять"]=true,
}

local function getInfinitiveType(w)
	if EXCLUDE_INF[w] then return 0 end
	if #w >= 8 and INF_2[string.sub(w, -4)] then return 1 end
	if #w >= 10 and INF_4[string.sub(w, -8)] then return 2 end
	return 0
end

local Cfg = {
	solve = true,
	strategy = "random", -- short | random | long
	choose = true,
	safe = true,
	show = true,
	tries = 100,
	prio = "",
}

local OBSIDIAN = {
	g1 = Color3.fromRGB(235, 237, 248),
	g2 = Color3.fromRGB(130, 134, 156),
	bg1 = Color3.fromRGB(24, 24, 30),
	bg2 = Color3.fromRGB(11, 11, 14),
	dark = Color3.fromRGB(48, 48, 60),
	text = Color3.fromRGB(15, 15, 20),
}

-- Ускоренные легитные тайминги
local TYPING = {
	T = {0.50, 1.05},
	C = {0.09, 0.19},
	TYPO = 0.18,
	PAUSE = 0.20,
	END = {0.14, 0.28},
}

local BAD_END = { ["й"]=true, ["ь"]=true, ["ъ"]=true, ["ы"]=true }
local HARD_END = { ["ц"]=true, ["щ"]=true, ["ш"]=true, ["э"]=true, ["ю"]=true, ["я"]=true, ["ф"]=true, ["х"]=true }
local PRIO_LIST = { "", "а","б","в","г","д","е","ж","з","и","й","к","л","м","н","о","п","р","с","т","у","ф","х","ц","ч","ш","щ","э","ю","я" }

local function safeRead(path)
	if type(readfile) ~= "function" then return nil end
	local ok, data = pcall(readfile, path)
	return (ok and type(data) == "string") and data or nil
end

local function saveConfig()
	if type(writefile) ~= "function" then return end
	pcall(function() writefile(CFG_FILE, Http:JSONEncode(Cfg)) end)
end

local function loadConfig()
	local raw = safeRead(CFG_FILE)
	if not raw then return end
	local ok, data = pcall(function() return Http:JSONDecode(raw) end)
	if ok and type(data) == "table" then
		for k, v in pairs(data) do
			if Cfg[k] ~= nil and type(v) == type(Cfg[k]) then
				Cfg[k] = v
			end
		end
		if Cfg.strategy ~= "short" and Cfg.strategy ~= "random" and Cfg.strategy ~= "long" then
			Cfg.strategy = "random"
		end
	end
end
loadConfig()

local function rnd(a, b) return a + (b - a) * math.random() end
local function uLen(s) local ok, c = pcall(utf8.len, s) return ok and c or 0 end

local function ruLow(raw)
	if type(raw) ~= "string" then return "" end
	local s = string.lower((string.gsub(raw, "%s+", "")))
	local ok, r = pcall(function()
		local t = {}
		for _, c in utf8.codes(s) do
			if c ~= 0x0301 then
				if c >= 0x0410 and c <= 0x042F then
					c = c + 32
				elseif c == 0x0401 then
					c = 0x0451
				end
				t[#t + 1] = utf8.char(c)
			end
		end
		return table.concat(t)
	end)
	return ok and r or s
end

local function ruUp(raw)
	if type(raw) ~= "string" then return "" end
	local ok, r = pcall(function()
		local t = {}
		for _, c in utf8.codes(string.upper(raw)) do
			if c ~= 0x0301 then
				if c >= 0x0430 and c <= 0x044F then
					c = c - 32
				elseif c == 0x0451 then
					c = 0x0401
				end
				t[#t + 1] = utf8.char(c)
			end
		end
		return table.concat(t)
	end)
	return ok and r or raw
end

local function clean(raw)
	local w = ruLow(raw)
	if w == "" then return nil end
	local n = 0
	for _, c in utf8.codes(w) do
		if not ((c >= 0x0430 and c <= 0x044F) or c == 0x0451) then
			return nil
		end
		n = n + 1
		if n > 28 then return nil end
	end
	return n >= 3 and w or nil
end

local function rest(w, p)
	p = ruLow(p or "")
	return string.sub(w, (#p > 0 and #p or 2) + 1)
end

local KB = "йцукенгшщзхъфывапролджэячсмитьбю"
local KB_LIST = {}
for _, c in utf8.codes(KB) do KB_LIST[#KB_LIST + 1] = utf8.char(c) end
local function typoChar(ch)
	for i, v in ipairs(KB_LIST) do
		if v == ch then
			local d = (math.random() < 0.5) and -1 or 1
			return KB_LIST[math.clamp(i + d, 1, #KB_LIST)]
		end
	end
	return KB_LIST[math.random(1, #KB_LIST)]
end

-- === СЛОВАРЬ v11 (СУЩ. В И.П. + ГЛАГОЛЫ В ИНФИНИТИВЕ + Ё + ПРИОРИТЕТ ВЫУЧЕННЫХ) ===
local Dict = getgenv().__GWDictV11 or { b = {}, seen = {}, bad = {}, badList = {}, learned = {}, total = 0, ok = false, info = "Загрузка баз..." }
Dict.seen = Dict.seen or {}
Dict.bad = Dict.bad or {}
Dict.badList = Dict.badList or {}
Dict.learned = Dict.learned or {}

local S = {
	used = {}, bad = {}, req = 0, tr = 0,
	tKey = nil, cKey = nil, pend = nil, plan = nil,
	last = "-", won = 0, typing = false, typingWord = "",
	ver = 0, hints = {}, hintKey = ""
}
local function bumpVer() S.ver = S.ver + 1 end

local function appendLine(path, line, listTbl)
	if type(appendfile) == "function" then
		if pcall(appendfile, path, line .. "\n") then return end
	end
	if type(writefile) == "function" and listTbl then
		pcall(writefile, path, table.concat(listTbl, "\n") .. "\n")
	end
end

local function insertSingleWord(w, toFront)
	if not w or Dict.bad[w] then return false end
	local k = string.sub(w, 1, 2)
	Dict.b[k] = Dict.b[k] or {}

	if Dict.seen[w] then
		if toFront then
			for i, existing in ipairs(Dict.b[k]) do
				if existing == w then
					if i > 1 then
						table.remove(Dict.b[k], i)
						table.insert(Dict.b[k], 1, w)
					end
					break
				end
			end
		end
		return false
	end

	Dict.seen[w] = true
	if toFront then
		table.insert(Dict.b[k], 1, w)
	else
		table.insert(Dict.b[k], w)
	end
	Dict.total = Dict.total + 1
	return true
end

local function addWordToMemory(raw, toFront)
	local w = clean(raw)
	if not w then return false end
	local added = insertSingleWord(w, toFront)
	if string.find(w, "ё", 1, true) then
		local alt = string.gsub(w, "ё", "е")
		if insertSingleWord(alt, toFront) then
			added = true
		end
	end
	return added
end

local function learnWord(raw)
	local w = clean(raw)
	if w and Dict.ok then
		if addWordToMemory(w, true) then
			table.insert(Dict.learned, w)
			appendLine(LEARN_FILE, w, Dict.learned)
		end
		bumpVer()
	end
end

local function banWord(raw)
	local w = clean(raw)
	if not w then return false, "Некорректное слово" end
	if not Dict.bad[w] then
		Dict.bad[w] = true
		S.bad[w] = true
		table.insert(Dict.badList, w)
		appendLine(BAD_FILE, w, Dict.badList)
		bumpVer()
		return true, w
	end
	return false, "Уже в чёрном списке"
end

local function clearBadWords()
	Dict.bad = {}
	Dict.badList = {}
	S.bad = {}
	if type(writefile) == "function" then
		pcall(writefile, BAD_FILE, "")
	end
	bumpVer()
end

local function loadDict()
	if Dict.ok and Dict.total >= 65000 then
		bumpVer()
		showToast("База готова: " .. tostring(Dict.total) .. " слов")
		return
	end

	local badRaw = safeRead(BAD_FILE)
	Dict.badList = {}
	if badRaw then
		for line in string.gmatch(badRaw, "[^\r\n]+") do
			local w = clean(line)
			if w and not Dict.bad[w] then
				Dict.bad[w] = true
				table.insert(Dict.badList, w)
			end
		end
	end

	local learnedRaw = safeRead(LEARN_FILE)
	local learnedSeen = {}
	if learnedRaw then
		for line in string.gmatch(learnedRaw, "[^\r\n]+") do
			local w = clean(line)
			if w then
				addWordToMemory(w, true)
				if not learnedSeen[w] then
					learnedSeen[w] = true
					table.insert(Dict.learned, w)
				end
			end
		end
	end

	local saved = safeRead(CACHE)
	if saved and #saved > 700000 then
		for line in string.gmatch(saved, "[^\r\n]+") do
			addWordToMemory(line, false)
		end
		if Dict.total >= 65000 then
			Dict.ok = true
			Dict.info = string.format("Кэш загружен (%d слов: сущ. И.п. + глаг. инф.). Выученные слова стоят первыми.", Dict.total)
			getgenv().__GWDictV11 = Dict
			bumpVer()
			showToast("База: " .. tostring(Dict.total) .. " слов")
			return
		end
	end

	local function getAny(urls)
		for _, u in ipairs(urls) do
			local ok, res = pcall(function() return game:HttpGet(u) end)
			if ok and type(res) == "string" and #res > 50000 then
				return res
			end
		end
		return nil
	end

	local wordType = {}
	local allWords = {}
	local nounCount, verbCount = 0, 0

	Dict.info = "Скачивание существительных (И.п.)..."
	local nounsRaw = getAny(NOUN_MIRRORS)
	if nounsRaw then
		for line in string.gmatch(nounsRaw, "[^\r\n]+") do
			local w = clean(line)
			if w and not wordType[w] then
				wordType[w] = 1
				allWords[#allWords + 1] = w
				nounCount = nounCount + 1
			end
		end
	end

	Dict.info = "Скачивание глаголов (инфинитив)..."
	local verbsRaw = getAny(VERB_MIRRORS)
	if verbsRaw then
		for line in string.gmatch(verbsRaw, "[^\r\n]+") do
			local token = string.match(line, "^([^/%s]+)")
			if token and not string.match(token, "^[А-ЯЁ]") then
				local w = clean(token)
				if w and not wordType[w] then
					local infType = getInfinitiveType(w)
					if infType > 0 then
						wordType[w] = (infType == 1) and 2 or 3
						allWords[#allWords + 1] = w
						verbCount = verbCount + 1
					end
				end
			end
		end
	end

	if #allWords == 0 then
		Dict.info = "Ошибка загрузки баз. Перезапусти скрипт."
		showToast("Ошибка сети при загрузке баз")
		return
	end

	Dict.info = "Сортировка по частотности..."
	local freqRaw = getAny(FREQ_MIRRORS)
	local ordered = {}
	if freqRaw then
		for line in string.gmatch(freqRaw, "[^\r\n]+") do
			local w = clean(string.match(line, "^(%S+)") or line)
			if w and wordType[w] and addWordToMemory(w, false) then
				ordered[#ordered + 1] = w
			end
		end
	end

	table.sort(allWords, function(a, b)
		local ta, tb = wordType[a] or 3, wordType[b] or 3
		if ta ~= tb then return ta < tb end
		local lastA, lastB = string.sub(a, -2), string.sub(b, -2)
		local scoreA = (HARD_END[lastA] and 0 or 40) + (#a >= 5 and #a <= 11 and 0 or 25)
		local scoreB = (HARD_END[lastB] and 0 or 40) + (#b >= 5 and #b <= 11 and 0 or 25)
		if scoreA ~= scoreB then return scoreA < scoreB end
		return #a < #b
	end)

	for _, w in ipairs(allWords) do
		if addWordToMemory(w, false) then
			ordered[#ordered + 1] = w
		end
	end

	if type(writefile) == "function" and Dict.total >= 65000 then
		pcall(writefile, CACHE, table.concat(ordered, "\n"))
	end

	Dict.ok = true
	Dict.info = string.format("Сущ. (И.п.): %d | Глаг. (инф.): %d\nВыученные слова из getman_learned.txt стоят первыми.", nounCount, verbCount)
	getgenv().__GWDictV11 = Dict
	bumpVer()
	showToast(string.format("База: %d (+%d глаг.)", Dict.total, verbCount))
end
task.spawn(loadDict)

-- === ЛОГИКА ИГРЫ ===
local G = { phase = "lobby", let = "", you = nil, turn = nil, tid = nil, rnd = 0, gen = 0, at = 0, ch = nil, chr = nil, tSeq = 0 }

local function mark(w)
	local c = clean(w)
	if c then
		if not S.used[c] then
			S.used[c] = true
			bumpVer()
		end
		learnWord(c)
	end
end

bind(State.OnClientEvent, function(p)
	if not alive() or type(p) ~= "table" then return end
	if p.kind == "match" then
		local wasMyTurn = (G.phase == "playing" and G.turn ~= nil and G.turn == G.you)
		local oldLet = G.let
		G.at, G.phase = os.clock(), tostring(p.phase or "lobby")
		G.let = ruLow(tostring(p.letter or p.prefix or p.letters or ""))
		G.you, G.turn, G.tid = p.you, p.turn, p.tableId
		G.rnd, G.gen = tonumber(p.round) or 0, tonumber(p.generation) or 0
		G.ch, G.chr = p.choices, p.chooser
		local isMyTurn = (G.phase == "playing" and G.turn ~= nil and G.turn == G.you)
		if isMyTurn and not wasMyTurn then
			G.tSeq = G.tSeq + 1
		end
		local mk = tostring(G.tid) .. ":" .. tostring(G.gen)
		if G.mk ~= mk then
			G.mk, S.used, S.tKey, S.cKey, S.pend, S.plan, S.typing, G.tSeq = mk, {}, nil, nil, nil, nil, false, 0
			S.hints, S.hintKey = {}, ""
			bumpVer()
		elseif oldLet ~= G.let then
			bumpVer()
		end
		for _, w in ipairs(p.history or {}) do mark(w) end
		if p.lastWord then mark(p.lastWord) end
	elseif p.kind == "accepted" then
		local w = clean(tostring(p.word or ""))
		if w then
			mark(w)
			if S.pend and S.pend.w == w then
				S.won = S.won + 1
				S.pend = nil
			end
		end
	elseif p.kind == "invalid" or p.kind == "wordRejected" then
		local rejW = (S.pend and S.pend.w) or clean(tostring(p.word or ""))
		if rejW then
			if p.reason == "used" then
				mark(rejW)
			else
				S.bad[rejW] = true
				banWord(rejW)
			end
		end
		S.pend = nil
	elseif p.kind == "result" then
		G.phase, G.turn, S.pend, S.plan, S.typing = "finished", nil, nil, nil, false
		S.hints, S.hintKey = {}, ""
		bumpVer()
	end
end)

local function typeText(txt)
	if Cfg.show then
		local ui = LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("WordGameUI")
		local box = ui and ui:FindFirstChildWhichIsA("TextBox", true)
		if box then pcall(function() box.Text = txt end) end
	end
	pcall(function() Action:FireServer("typing", txt, { tableId = G.tid, round = G.rnd, generation = G.gen }) end)
end

local function pickCandidates(pref, count)
	local p = ruLow(pref)
	local b = Dict.b[string.sub(p, 1, 2)]
	if p == "" or not b then return {} end

	local L, pr, strat = #p, Cfg.prio, Cfg.strategy
	local tiers = { {}, {}, {}, {} }

	for _, w in ipairs(b) do
		if #w > L and string.sub(w, 1, L) == p and not S.used[w] and not S.bad[w] and not Dict.bad[w] then
			local lastCh = string.sub(w, -2)
			local badEnd = Cfg.safe and BAD_END[lastCh] and (pr ~= lastCh)
			local okPrio = (pr == "" or lastCh == pr)

			local tIdx
			if okPrio and not badEnd then
				tIdx = 1
			elseif pr ~= "" and lastCh == pr then
				tIdx = 2
			elseif not badEnd then
				tIdx = 3
			else
				tIdx = 4
			end

			local bucket = tiers[tIdx]
			if #bucket < 250 then
				bucket[#bucket + 1] = w
			end
		end
	end

	local out = {}
	for tIdx = 1, 4 do
		local bucket = tiers[tIdx]
		if #bucket > 0 then
			if strat == "short" then
				table.sort(bucket, function(a, b2)
					local la, lb = uLen(a), uLen(b2)
					if la ~= lb then return la < lb end
					return a < b2
				end)
			elseif strat == "long" then
				table.sort(bucket, function(a, b2)
					local la, lb = uLen(a), uLen(b2)
					if la ~= lb then return la > lb end
					return a < b2
				end)
			else
				for i = #bucket, 2, -1 do
					local j = math.random(1, i)
					bucket[i], bucket[j] = bucket[j], bucket[i]
				end
			end

			for _, w in ipairs(bucket) do
				out[#out + 1] = w
				if #out >= count then return out end
			end
		end
	end
	return out
end

local function pick(pref)
	local p = ruLow(pref)
	if p == ruLow(G.let) and #S.hints > 0 then
		for i = 1, 3 do
			local hw = S.hints[i]
			if hw and #hw > #p and string.sub(hw, 1, #p) == p and not S.used[hw] and not S.bad[hw] and not Dict.bad[hw] then
				return hw
			end
		end
	end
	local list = pickCandidates(pref, 1)
	return list[1]
end

local function submit(w)
	if not w then return end
	S.plan = nil
	S.typing = false
	S.typingWord = ""
	S.used[w] = true
	bumpVer()
	local l = ruLow(G.let)
	local r = rest(w, l)
	S.req = S.req + 1
	S.pend = { w = w, at = os.clock() }
	typeText(r)
	Action:FireServer("word", l .. r, { requestId = S.req, tableId = G.tid, round = G.rnd, generation = G.gen })
	S.last = w
	S.tr = S.tr + 1
end

local function doTurn(key)
	local function stop() return not alive() or S.plan ~= key or G.phase ~= "playing" or G.turn ~= G.you end
	local l = G.let
	local w = pick(l)
	if not w then S.tr = Cfg.tries S.plan = nil S.typing = false return end

	local retry = S.tr > 0
	if retry then
		task.wait(rnd(0.40, 0.75))
	else
		task.wait(rnd(TYPING.T[1], TYPING.T[2]))
	end
	if stop() then S.plan = nil S.typing = false return end

	if S.used[w] or S.bad[w] or Dict.bad[w] then
		w = pick(l)
		if not w then S.plan = nil S.typing = false return end
	end

	S.typing = true
	S.typingWord = w
	local suf = rest(w, l)
	local n = uLen(suf)
	local typoIdx = (not retry and n >= 3 and math.random() < TYPING.TYPO) and math.random(2, n) or nil
	local pauseIdx = (not retry and n >= 4 and math.random() < TYPING.PAUSE) and math.random(2, n - 1) or nil

	for i = 1, n do
		if stop() then S.plan = nil S.typing = false return end
		local o1 = utf8.offset(suf, i)
		local o2 = utf8.offset(suf, i + 1)
		local pref = string.sub(suf, 1, (o1 and o1 - 1) or 0)
		local curCh = string.sub(suf, o1, (o2 and o2 - 1) or #suf)

		if typoIdx == i then
			typeText(pref .. typoChar(curCh))
			task.wait(rnd(0.12, 0.24))
			if stop() then S.plan = nil S.typing = false return end
			typeText(pref)
			task.wait(rnd(0.08, 0.16))
			if stop() then S.plan = nil S.typing = false return end
		end

		typeText(string.sub(suf, 1, (o2 and o2 - 1) or #suf))

		if pauseIdx == i then
			task.wait(rnd(0.16, 0.32))
		end

		task.wait(rnd(TYPING.C[1], TYPING.C[2]))
	end

	task.wait(rnd(TYPING.END[1], TYPING.END[2]))

	if not stop() then
		submit(w)
	else
		S.typing = false
		S.typingWord = ""
	end
end

-- === OBSIDIAN ИНТЕРФЕЙС ===
local function tw(obj, t, props, style)
	TS:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props):Play()
end

local animGrads = {}
local function makeObsidianGrad(parent, kind, rot, animated)
	local g = Instance.new("UIGradient", parent)
	g.Rotation = rot or 0
	if kind == "bg" then
		g.Color = ColorSequence.new(OBSIDIAN.bg1, OBSIDIAN.bg2)
	elseif kind == "bar" then
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, OBSIDIAN.g1),
			ColorSequenceKeypoint.new(0.5, OBSIDIAN.g2),
			ColorSequenceKeypoint.new(1, OBSIDIAN.g1),
		})
	else
		g.Color = ColorSequence.new(OBSIDIAN.g1, OBSIDIAN.g2)
	end
	if animated then
		table.insert(animGrads, { grad = g, base = rot or 0 })
	end
	return g
end

local pGui = (type(gethui) == "function" and gethui()) or LP:WaitForChild("PlayerGui")
for _, n in ipairs({"MyWordBotUI", "GetmanWordsUI"}) do
	if pGui:FindFirstChild(n) then pGui[n]:Destroy() end
end

local gui = Instance.new("ScreenGui", pGui)
gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior = "GetmanWordsUI", false, Enum.ZIndexBehavior.Sibling

local function cleanup()
	S.plan = nil
	S.typing = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
	if gui and gui.Parent then gui:Destroy() end
end
if type(getgenv) == "function" then getgenv().__GWCleanup = cleanup end

local FULL_H, MINI_H = 492, 42
local f = Instance.new("Frame", gui)
f.AnchorPoint = Vector2.new(0, 0)
f.Size, f.Position = UDim2.fromOffset(316, FULL_H), UDim2.new(0.02, 0, 0.18, 0)
f.BackgroundColor3, f.BorderSizePixel, f.ClipsDescendants = Color3.fromRGB(255, 255, 255), 0, true
Instance.new("UICorner", f).CornerRadius = UDim.new(0, 14)

makeObsidianGrad(f, "bg", 135, false)

local fs = Instance.new("UIStroke", f)
fs.Color, fs.Thickness, fs.Transparency = Color3.fromRGB(255, 255, 255), 1.3, 0.35
makeObsidianGrad(fs, "accent", 45, true)

local topLine = Instance.new("Frame", f)
topLine.Size, topLine.Position, topLine.BorderSizePixel = UDim2.new(1, 0, 0, 2), UDim2.fromOffset(0, 0), 0
topLine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
makeObsidianGrad(topLine, "bar", 0, true)

local uScale = Instance.new("UIScale", f)
uScale.Scale = 0.88
tw(uScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)

local toast = Instance.new("TextLabel", f)
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, 36)
toast.Size = UDim2.new(0.84, 0, 0, 28)
toast.BackgroundColor3, toast.BorderSizePixel = Color3.fromRGB(22, 22, 28), 0
toast.Font, toast.TextSize, toast.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(248, 248, 255)
toast.Text, toast.ZIndex = "", 60
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)
local toastSt = Instance.new("UIStroke", toast)
toastSt.Color, toastSt.Thickness = Color3.fromRGB(255, 255, 255), 1.1
makeObsidianGrad(toastSt, "accent", 0, false)

local toastSeq = 0
function notify(msg)
	toastSeq = toastSeq + 1
	local mySeq = toastSeq
	toast.Text = msg
	tw(toast, 0.24, { Position = UDim2.new(0.5, 0, 1, -10) }, Enum.EasingStyle.Back)
	task.delay(2.4, function()
		if toastSeq == mySeq and toast and toast.Parent then
			tw(toast, 0.22, { Position = UDim2.new(0.5, 0, 1, 36) }, Enum.EasingStyle.Quad)
		end
	end)
end

if pendingToast then
	local m = pendingToast
	pendingToast = nil
	notify(m)
end

-- === ШАПКА ===
local hdr = Instance.new("Frame", f)
hdr.Size, hdr.Position, hdr.BackgroundTransparency = UDim2.new(1, 0, 0, 42), UDim2.fromOffset(0, 0), 1

local dotGlow = Instance.new("Frame", hdr)
dotGlow.AnchorPoint = Vector2.new(0.5, 0.5)
dotGlow.Size, dotGlow.Position = UDim2.fromOffset(16, 16), UDim2.fromOffset(19, 21)
dotGlow.BackgroundColor3, dotGlow.BackgroundTransparency, dotGlow.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0.72, 0
Instance.new("UICorner", dotGlow).CornerRadius = UDim.new(1, 0)
makeObsidianGrad(dotGlow, "accent", 45, false)

local dot = Instance.new("Frame", hdr)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Size, dot.Position = UDim2.fromOffset(7, 7), UDim2.fromOffset(19, 21)
dot.BackgroundColor3, dot.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
makeObsidianGrad(dot, "accent", 45, false)

local ttl = Instance.new("TextLabel", hdr)
ttl.Size, ttl.Position, ttl.BackgroundTransparency = UDim2.fromOffset(115, 42), UDim2.fromOffset(33, 0), 1
ttl.Font, ttl.TextSize, ttl.TextColor3 = Enum.Font.GothamBold, 14, Color3.fromRGB(248, 248, 255)
ttl.TextXAlignment, ttl.Text = Enum.TextXAlignment.Left, "getman words"

local vBadge = Instance.new("TextLabel", hdr)
vBadge.Size, vBadge.Position = UDim2.fromOffset(32, 17), UDim2.fromOffset(136, 13)
vBadge.BackgroundColor3, vBadge.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
vBadge.Font, vBadge.TextSize, vBadge.TextColor3 = Enum.Font.GothamBold, 10, OBSIDIAN.text
vBadge.Text = "v2.6"
Instance.new("UICorner", vBadge).CornerRadius = UDim.new(0, 5)
makeObsidianGrad(vBadge, "accent", 0, false)

local function makeHdrBtn(rightOff, txt, w)
	local b = Instance.new("TextButton", hdr)
	b.Size, b.Position = UDim2.fromOffset(w or 24, 22), UDim2.new(1, rightOff, 0, 10)
	b.BackgroundColor3, b.BorderSizePixel, b.AutoButtonColor = Color3.fromRGB(24, 24, 30), 0, false
	b.Font, b.TextSize, b.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(180, 180, 196)
	b.Text = txt
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", b).Color = Color3.fromRGB(48, 48, 58)
	b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundColor3 = OBSIDIAN.dark, TextColor3 = Color3.fromRGB(255, 255, 255) }) end)
	b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundColor3 = Color3.fromRGB(24, 24, 30), TextColor3 = Color3.fromRGB(180, 180, 196) }) end)
	return b
end

local kBadge = makeHdrBtn(-96, "K", 24)
local minBtn = makeHdrBtn(-66, "–", 24)
local clsBtn = makeHdrBtn(-36, "×", 24)

local sep = Instance.new("Frame", f)
sep.Size, sep.Position = UDim2.new(1, -24, 0, 1), UDim2.fromOffset(12, 42)
sep.BackgroundColor3, sep.BackgroundTransparency, sep.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0.78, 0
makeObsidianGrad(sep, "bar", 0, false)

-- Плавное перетаскивание
local drag, dIn, dStart, sPos
hdr.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		drag, dStart, sPos = true, i.Position, f.Position
		i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then drag = false end end)
	end
end)
hdr.InputChanged:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then dIn = i end
end)
bind(UIS.InputChanged, function(i)
	if i == dIn and drag then
		local d = i.Position - dStart
		tw(f, 0.08, { Position = UDim2.new(sPos.X.Scale, sPos.X.Offset + d.X, sPos.Y.Scale, sPos.Y.Offset + d.Y) })
	end
end)

local body = Instance.new("Frame", f)
body.Size, body.Position, body.BackgroundTransparency = UDim2.new(1, 0, 1, -44), UDim2.fromOffset(0, 44), 1

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	minBtn.Text = minimized and "+" or "–"
	tw(f, 0.25, { Size = UDim2.fromOffset(316, minimized and MINI_H or FULL_H) })
	body.Visible = not minimized
end)
clsBtn.MouseButton1Click:Connect(function()
	getgenv().__GWGen = (getgenv().__GWGen or 0) + 1
	cleanup()
end)

-- === БЛОК С АВАТАРОМ, ЦИТАТОЙ И ДИСКОРДОМ ===
local qBox = Instance.new("Frame", body)
qBox.Size, qBox.Position = UDim2.new(1, -24, 0, 76), UDim2.fromOffset(12, 4)
qBox.BackgroundColor3, qBox.BackgroundTransparency, qBox.BorderSizePixel = Color3.fromRGB(20, 20, 26), 0.15, 0
Instance.new("UICorner", qBox).CornerRadius = UDim.new(0, 10)
local qSt = Instance.new("UIStroke", qBox)
qSt.Color, qSt.Thickness, qSt.Transparency = Color3.fromRGB(255, 255, 255), 1, 0.75
makeObsidianGrad(qSt, "accent", 20, false)

local qBar = Instance.new("Frame", qBox)
qBar.Size, qBar.Position, qBar.BorderSizePixel = UDim2.fromOffset(3, 52), UDim2.fromOffset(0, 12), 0
qBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Instance.new("UICorner", qBar).CornerRadius = UDim.new(1, 0)
makeObsidianGrad(qBar, "accent", 90, false)

local avatar = Instance.new("ImageLabel", qBox)
avatar.Size, avatar.Position = UDim2.fromOffset(48, 48), UDim2.fromOffset(12, 14)
avatar.BackgroundColor3, avatar.BorderSizePixel = Color3.fromRGB(26, 26, 34), 0
avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150"
Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
local avStroke = Instance.new("UIStroke", avatar)
avStroke.Color, avStroke.Thickness = Color3.fromRGB(255, 255, 255), 1.6
makeObsidianGrad(avStroke, "accent", 45, true)

local qText = Instance.new("TextLabel", qBox)
qText.Size, qText.Position, qText.BackgroundTransparency = UDim2.new(1, -78, 0, 44), UDim2.fromOffset(68, 7), 1
qText.Font, qText.TextSize, qText.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(245, 245, 252)
qText.LineHeight = 1.16
qText.TextWrapped, qText.TextXAlignment, qText.TextYAlignment = true, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
qText.Text = "«мораль заканчивается там, где есть гарантия полной безнаказанности»"

local qDiscord = Instance.new("TextButton", qBox)
qDiscord.Size, qDiscord.Position, qDiscord.BackgroundTransparency = UDim2.fromOffset(118, 17), UDim2.fromOffset(68, 54), 1
qDiscord.Font, qDiscord.TextSize, qDiscord.TextColor3 = Enum.Font.GothamBold, 11, OBSIDIAN.g1
qDiscord.TextXAlignment = Enum.TextXAlignment.Left
qDiscord.Text = "ds: vovausko88"
qDiscord.MouseButton1Click:Connect(function()
	if type(setclipboard) == "function" then
		pcall(setclipboard, "vovausko88")
		qDiscord.Text = "скопировано!"
		notify("Discord скопирован: vovausko88")
		task.delay(1.3, function() if qDiscord and qDiscord.Parent then qDiscord.Text = "ds: vovausko88" end end)
	end
end)

local qAuthor = Instance.new("TextLabel", qBox)
qAuthor.Size, qAuthor.Position, qAuthor.BackgroundTransparency = UDim2.new(1, -78, 0, 17), UDim2.fromOffset(68, 54), 1
qAuthor.Font, qAuthor.TextSize, qAuthor.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(185, 185, 200)
qAuthor.TextXAlignment = Enum.TextXAlignment.Right
qAuthor.Text = "— вова88"

-- === ВКЛАДКИ (ГЛАВНАЯ / СЛОВАРЬ) ===
local tabBar = Instance.new("Frame", body)
tabBar.Size, tabBar.Position = UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 88)
tabBar.BackgroundColor3, tabBar.BackgroundTransparency, tabBar.BorderSizePixel = Color3.fromRGB(18, 18, 24), 0.15, 0
Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", tabBar).Color = Color3.fromRGB(40, 40, 50)

local tabSlider = Instance.new("Frame", tabBar)
tabSlider.Size, tabSlider.Position = UDim2.new(0.5, -4, 1, -6), UDim2.new(0, 3, 0, 3)
tabSlider.BackgroundColor3, tabSlider.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
Instance.new("UICorner", tabSlider).CornerRadius = UDim.new(0, 7)
makeObsidianGrad(tabSlider, "accent", 0, false)

local pages = {}
local tabBtns = {}
local TAB_LIST = { { id = "main", txt = "Главная" }, { id = "dict", txt = "Словарь" } }

local function switchTab(id)
	for idx, info in ipairs(TAB_LIST) do
		local act = (info.id == id)
		pages[info.id].Visible = act
		tw(tabBtns[info.id], 0.2, { TextColor3 = act and OBSIDIAN.text or Color3.fromRGB(160, 160, 176) })
		if act then
			tw(tabSlider, 0.24, { Position = UDim2.new((idx - 1) * 0.5, idx == 1 and 3 or 1, 0, 3) }, Enum.EasingStyle.Quart)
		end
	end
end

for idx, info in ipairs(TAB_LIST) do
	local b = Instance.new("TextButton", tabBar)
	b.Size = UDim2.new(0.5, -4, 1, -6)
	b.Position = UDim2.new((idx - 1) * 0.5, idx == 1 and 3 or 1, 0, 3)
	b.BackgroundTransparency, b.AutoButtonColor = 1, false
	b.Font, b.TextSize, b.Text, b.ZIndex = Enum.Font.GothamBold, 11, info.txt, 3
	tabBtns[info.id] = b

	local pg = Instance.new("Frame", body)
	pg.Size, pg.Position, pg.BackgroundTransparency = UDim2.new(1, -24, 0, 310), UDim2.fromOffset(12, 128), 1
	pg.Visible = (info.id == "main")
	pages[info.id] = pg

	b.MouseButton1Click:Connect(function() switchTab(info.id) end)
end

-- === СВИТЧ-ПЕРЕКЛЮЧАТЕЛЬ ===
local function makeToggle(parent, x, y, w, h, text, def, cb)
	local row = Instance.new("TextButton", parent)
	row.Size = w and UDim2.fromOffset(w, h or 32) or UDim2.new(1, 0, 0, h or 32)
	row.Position, row.AutoButtonColor = UDim2.fromOffset(x or 0, y), false
	row.BackgroundColor3, row.BackgroundTransparency, row.BorderSizePixel, row.Text = Color3.fromRGB(20, 20, 26), 0.15, 0, ""
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)
	Instance.new("UIStroke", row).Color = Color3.fromRGB(40, 40, 50)

	local lbl = Instance.new("TextLabel", row)
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.new(1, -50, 1, 0), UDim2.fromOffset(10, 0), 1
	lbl.Font, lbl.TextSize, lbl.TextXAlignment = Enum.Font.GothamMedium, w and 11 or 12, Enum.TextXAlignment.Left
	lbl.Text = text

	local pill = Instance.new("Frame", row)
	pill.Size, pill.Position = UDim2.fromOffset(34, 18), UDim2.new(1, -42, 0.5, -9)
	pill.BackgroundColor3, pill.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
	Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

	local pillGrad = makeObsidianGrad(pill, "accent", 0, false)

	local knob = Instance.new("Frame", pill)
	knob.Size, knob.BorderSizePixel = UDim2.fromOffset(14, 14), 0
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local state = def
	local function render(fast)
		local d = fast and 0.01 or 0.22
		pillGrad.Enabled = state
		tw(lbl, d, { TextColor3 = state and Color3.fromRGB(246, 246, 254) or Color3.fromRGB(145, 145, 162) })
		tw(pill, d, { BackgroundColor3 = state and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(36, 36, 44) })
		tw(knob, d, {
			Position = state and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2),
			BackgroundColor3 = state and OBSIDIAN.text or Color3.fromRGB(130, 130, 142)
		})
	end
	render(true)

	row.MouseEnter:Connect(function() tw(row, 0.14, { BackgroundColor3 = Color3.fromRGB(28, 28, 36) }) end)
	row.MouseLeave:Connect(function() tw(row, 0.14, { BackgroundColor3 = Color3.fromRGB(20, 20, 26) }) end)
	row.MouseButton1Click:Connect(function()
		state = not state
		render(false)
		cb(state)
		saveConfig()
	end)
end

-- === ВКЛАДКА 1: ГЛАВНАЯ ===
local pMain = pages.main

local sBox = Instance.new("Frame", pMain)
sBox.Size, sBox.Position = UDim2.new(1, 0, 0, 56), UDim2.fromOffset(0, 0)
sBox.BackgroundColor3, sBox.BackgroundTransparency, sBox.BorderSizePixel = Color3.fromRGB(20, 20, 26), 0.15, 0
Instance.new("UICorner", sBox).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", sBox).Color = Color3.fromRGB(40, 40, 50)

local letBox = Instance.new("TextLabel", sBox)
letBox.Size, letBox.Position = UDim2.fromOffset(44, 40), UDim2.fromOffset(8, 8)
letBox.BackgroundColor3, letBox.BorderSizePixel = Color3.fromRGB(28, 28, 36), 0
letBox.Font, letBox.TextSize, letBox.TextColor3 = Enum.Font.GothamBold, 17, OBSIDIAN.g1
letBox.Text = "-"
Instance.new("UICorner", letBox).CornerRadius = UDim.new(0, 8)
local letSt = Instance.new("UIStroke", letBox)
letSt.Color, letSt.Thickness = Color3.fromRGB(255, 255, 255), 1.3
makeObsidianGrad(letSt, "accent", 45, false)

local statusBadge = Instance.new("TextLabel", sBox)
statusBadge.Size, statusBadge.Position, statusBadge.BackgroundTransparency = UDim2.new(1, -68, 0, 17), UDim2.fromOffset(60, 6), 1
statusBadge.Font, statusBadge.TextSize, statusBadge.TextColor3 = Enum.Font.GothamBold, 11, OBSIDIAN.g1
statusBadge.TextXAlignment = Enum.TextXAlignment.Left
statusBadge.Text = "● Загрузка словаря..."

local sLbl = Instance.new("TextLabel", sBox)
sLbl.Size, sLbl.Position, sLbl.BackgroundTransparency = UDim2.new(1, -68, 0, 28), UDim2.fromOffset(60, 23), 1
sLbl.Font, sLbl.TextSize, sLbl.TextColor3 = Enum.Font.GothamMedium, 11, Color3.fromRGB(208, 208, 222)
sLbl.LineHeight = 1.18
sLbl.TextXAlignment, sLbl.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
sLbl.Text = "База: 0  |  Решено: 0\nСлово: -"

-- === 3 СТАТИЧНЫЕ ПОДСКАЗКИ (ТОЛЬКО ПРОСМОТР ДЛЯ РУЧНОГО ВВОДА, БЕЗ КЛИКА) ===
local candBox = Instance.new("Frame", pMain)
candBox.Size, candBox.Position = UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 62)
candBox.BackgroundColor3, candBox.BackgroundTransparency, candBox.BorderSizePixel = Color3.fromRGB(20, 20, 26), 0.15, 0
Instance.new("UICorner", candBox).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", candBox).Color = Color3.fromRGB(40, 40, 50)

local candTitle = Instance.new("TextLabel", candBox)
candTitle.Size, candTitle.Position, candTitle.BackgroundTransparency = UDim2.new(1, -16, 0, 14), UDim2.fromOffset(10, 4), 1
candTitle.Font, candTitle.TextSize, candTitle.TextColor3 = Enum.Font.GothamBold, 9, Color3.fromRGB(145, 145, 165)
candTitle.TextXAlignment, candTitle.Text = Enum.TextXAlignment.Left, "ПОДСКАЗКИ (3 СЛОВА БЕЗ ПОВТОРЕНИЙ)"

local candLabels = {}
for i = 1, 3 do
	local cl = Instance.new("TextLabel", candBox)
	cl.Size = UDim2.new(1 / 3, -8, 0, 24)
	cl.Position = UDim2.new((i - 1) / 3, i == 1 and 8 or 4, 0, 20)
	cl.BackgroundColor3, cl.BorderSizePixel = Color3.fromRGB(28, 28, 36), 0
	cl.Font, cl.TextSize, cl.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(235, 237, 248)
	cl.TextTruncate = Enum.TextTruncate.AtEnd
	cl.Text = "—"
	Instance.new("UICorner", cl).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", cl).Color = Color3.fromRGB(46, 46, 56)
	candLabels[i] = cl
end

local function refreshHints(forceReset)
	local p = ruLow(G.let)
	if not Dict.ok or p == "" then
		S.hints = {}
		S.hintKey = ""
		for i = 1, 3 do
			candLabels[i].Text = "—"
		end
		return
	end

	local key = table.concat({
		tostring(G.tid),
		tostring(G.gen),
		p,
		tostring(Cfg.strategy),
		tostring(Cfg.safe),
		tostring(Cfg.prio),
	}, ":")

	if forceReset or S.hintKey ~= key then
		S.hintKey = key
		S.hints = pickCandidates(p, 3)
	else
		local needFill = false
		for i = 1, 3 do
			local w = S.hints[i]
			if not w or #w <= #p or string.sub(w, 1, #p) ~= p or S.used[w] or S.bad[w] or Dict.bad[w] then
				S.hints[i] = nil
				needFill = true
			end
		end
		if needFill then
			local taken = {}
			for i = 1, 3 do
				if S.hints[i] then
					taken[S.hints[i]] = true
				end
			end
			local pool = pickCandidates(p, 12)
			for i = 1, 3 do
				if not S.hints[i] then
					for _, cand in ipairs(pool) do
						if not taken[cand] then
							S.hints[i] = cand
							taken[cand] = true
							break
						end
					end
				end
			end
		end
	end

	for i = 1, 3 do
		candLabels[i].Text = S.hints[i] or "—"
	end
end

makeToggle(pMain, 0, 118, nil, 32, "Авто-ответ", Cfg.solve, function(on)
	Cfg.solve = on
	if not on then S.plan = nil S.typing = false end
end)

makeToggle(pMain, 0, 156, 143, 32, "Без плохих", Cfg.safe, function(on)
	Cfg.safe = on
	bumpVer()
end)

makeToggle(pMain, 149, 156, 143, 32, "Авто-буква", Cfg.choose, function(on)
	Cfg.choose = on
end)

-- === ВЫБОР ПРИОРИТЕТА БУКВЫ КЛИКОМ (БЕЗ СТРЕЛОЧЕК) ===
local pRow = Instance.new("TextButton", pMain)
pRow.Size, pRow.Position, pRow.AutoButtonColor = UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 194), false
pRow.BackgroundColor3, pRow.BackgroundTransparency, pRow.BorderSizePixel, pRow.Text = Color3.fromRGB(20, 20, 26), 0.15, 0, ""
Instance.new("UICorner", pRow).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", pRow).Color = Color3.fromRGB(40, 40, 50)

local pLbl = Instance.new("TextLabel", pRow)
pLbl.Size, pLbl.Position, pLbl.BackgroundTransparency = UDim2.new(1, -80, 1, 0), UDim2.fromOffset(10, 0), 1
pLbl.Font, pLbl.TextSize, pLbl.TextColor3 = Enum.Font.GothamMedium, 12, Color3.fromRGB(240, 240, 248)
pLbl.TextXAlignment = Enum.TextXAlignment.Left
pLbl.Text = "Приоритет буквы"

local pValBadge = Instance.new("TextLabel", pRow)
pValBadge.Size, pValBadge.Position = UDim2.fromOffset(54, 20), UDim2.new(1, -62, 0.5, -10)
pValBadge.BackgroundColor3, pValBadge.BorderSizePixel = Color3.fromRGB(30, 30, 38), 0
pValBadge.Font, pValBadge.TextSize, pValBadge.TextColor3 = Enum.Font.GothamBold, 11, OBSIDIAN.g1
pValBadge.Text = "ВЫКЛ"
Instance.new("UICorner", pValBadge).CornerRadius = UDim.new(0, 6)
Instance.new("UIStroke", pValBadge).Color = Color3.fromRGB(52, 52, 64)

local pOverlay = Instance.new("Frame", f)
pOverlay.Size, pOverlay.Position = UDim2.new(1, -16, 0, 310), UDim2.fromOffset(8, 172)
pOverlay.BackgroundColor3, pOverlay.BorderSizePixel = Color3.fromRGB(16, 16, 20), 0
pOverlay.Visible, pOverlay.ZIndex = false, 30
Instance.new("UICorner", pOverlay).CornerRadius = UDim.new(0, 12)
local poSt = Instance.new("UIStroke", pOverlay)
poSt.Color, poSt.Thickness = Color3.fromRGB(255, 255, 255), 1.2
makeObsidianGrad(poSt, "accent", 45, false)

local poTitle = Instance.new("TextLabel", pOverlay)
poTitle.Size, poTitle.Position, poTitle.BackgroundTransparency = UDim2.new(1, -44, 0, 26), UDim2.fromOffset(12, 4), 1
poTitle.Font, poTitle.TextSize, poTitle.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(244, 244, 252)
poTitle.TextXAlignment, poTitle.Text, poTitle.ZIndex = Enum.TextXAlignment.Left, "Приоритетная последняя буква", 31

local poClose = Instance.new("TextButton", pOverlay)
poClose.Size, poClose.Position = UDim2.fromOffset(22, 22), UDim2.new(1, -28, 0, 6)
poClose.BackgroundColor3, poClose.BorderSizePixel, poClose.AutoButtonColor = Color3.fromRGB(28, 28, 36), 0, false
poClose.Font, poClose.TextSize, poClose.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(205, 205, 220)
poClose.Text, poClose.ZIndex = "×", 31
Instance.new("UICorner", poClose).CornerRadius = UDim.new(0, 6)
poClose.MouseButton1Click:Connect(function() pOverlay.Visible = false end)

local offBtn = Instance.new("TextButton", pOverlay)
offBtn.Size, offBtn.Position, offBtn.AutoButtonColor = UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 34), false
offBtn.BorderSizePixel, offBtn.ZIndex = 0, 31
offBtn.Font, offBtn.TextSize = Enum.Font.GothamBold, 11
offBtn.Text = "ВЫКЛ (Без приоритета)"
Instance.new("UICorner", offBtn).CornerRadius = UDim.new(0, 7)

local pBtns = { [""] = offBtn }

local function syncPrioUI()
	local isOff = (Cfg.prio == "")
	pValBadge.Text = isOff and "ВЫКЛ" or ruUp(Cfg.prio)
	pValBadge.BackgroundColor3 = isOff and Color3.fromRGB(30, 30, 38) or OBSIDIAN.dark
	for ch, b in pairs(pBtns) do
		local act = (ch == Cfg.prio)
		b.BackgroundColor3 = act and OBSIDIAN.g1 or Color3.fromRGB(26, 26, 34)
		b.TextColor3 = act and OBSIDIAN.text or Color3.fromRGB(185, 185, 202)
	end
end

offBtn.MouseButton1Click:Connect(function()
	Cfg.prio = ""
	syncPrioUI() bumpVer() saveConfig()
	pOverlay.Visible = false
end)

for i = 2, #PRIO_LIST do
	local ch = PRIO_LIST[i]
	local idx0 = i - 2
	local col, row = idx0 % 6, math.floor(idx0 / 6)
	local b = Instance.new("TextButton", pOverlay)
	b.Size = UDim2.fromOffset(42, 42)
	b.Position = UDim2.fromOffset(11 + col * 47, 66 + row * 47)
	b.AutoButtonColor, b.BorderSizePixel, b.ZIndex = false, 0, 31
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 13, ruUp(ch)
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	pBtns[ch] = b
	b.MouseButton1Click:Connect(function()
		Cfg.prio = ch
		syncPrioUI() bumpVer() saveConfig()
		pOverlay.Visible = false
	end)
end

pRow.MouseEnter:Connect(function() tw(pRow, 0.14, { BackgroundColor3 = Color3.fromRGB(28, 28, 36) }) end)
pRow.MouseLeave:Connect(function() tw(pRow, 0.14, { BackgroundColor3 = Color3.fromRGB(20, 20, 26) }) end)
pRow.MouseButton1Click:Connect(function() pOverlay.Visible = not pOverlay.Visible end)

-- === ВЫБОР ТИПА СЛОВА (КОРОТКОЕ / РАНДОМ / ДЛИННОЕ) ===
local mFrame = Instance.new("Frame", pMain)
mFrame.Size, mFrame.Position = UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, 232)
mFrame.BackgroundColor3, mFrame.BackgroundTransparency, mFrame.BorderSizePixel = Color3.fromRGB(18, 18, 24), 0.15, 0
Instance.new("UICorner", mFrame).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", mFrame).Color = Color3.fromRGB(40, 40, 50)

local sList = {
	{ id = "short",  txt = "Короткое" },
	{ id = "random", txt = "Рандом"   },
	{ id = "long",   txt = "Длинное"  },
}
local sBtns = {}
local function syncStratUI(fast)
	local d = fast and 0.01 or 0.2
	for _, info in ipairs(sList) do
		local act = (info.id == Cfg.strategy)
		tw(sBtns[info.id], d, {
			BackgroundColor3 = act and OBSIDIAN.dark or Color3.fromRGB(20, 20, 26),
			TextColor3 = act and OBSIDIAN.g1 or Color3.fromRGB(140, 140, 156)
		})
	end
end

for idx, info in ipairs(sList) do
	local b = Instance.new("TextButton", mFrame)
	b.Size = UDim2.new(1 / 3, -4, 1, -6)
	b.Position = UDim2.new((idx - 1) / 3, idx == 1 and 3 or 2, 0, 3)
	b.AutoButtonColor, b.BorderSizePixel = false, 0
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 11, info.txt
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	sBtns[info.id] = b
	b.MouseButton1Click:Connect(function()
		Cfg.strategy = info.id
		syncStratUI(false)
		bumpVer()
		saveConfig()
	end)
end

-- === КНОПКА МГНОВЕННОГО ОТВЕТА ===
local actBtn = Instance.new("TextButton", pMain)
actBtn.Size, actBtn.Position, actBtn.AutoButtonColor = UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 274), false
actBtn.BackgroundColor3, actBtn.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
actBtn.Font, actBtn.TextSize, actBtn.TextColor3 = Enum.Font.GothamBold, 13, OBSIDIAN.text
actBtn.Text = "⚡ Ответить мгновенно"
Instance.new("UICorner", actBtn).CornerRadius = UDim.new(0, 10)
makeObsidianGrad(actBtn, "accent", 0, true)

actBtn.MouseEnter:Connect(function() tw(actBtn, 0.14, { BackgroundTransparency = 0.12 }) end)
actBtn.MouseLeave:Connect(function() tw(actBtn, 0.14, { BackgroundTransparency = 0 }) end)
actBtn.MouseButton1Click:Connect(function()
	tw(actBtn, 0.07, { BackgroundTransparency = 0.3 })
	task.delay(0.12, function() tw(actBtn, 0.18, { BackgroundTransparency = 0 }) end)
	if G.phase == "playing" and G.turn == G.you and Dict.ok then
		local w = pick(G.let)
		if w then
			submit(w)
			notify("Ответ: " .. w)
		else
			notify("Слова не найдены")
		end
	else
		notify("Сейчас не твой ход")
	end
end)

-- === ВКЛАДКА 2: СЛОВАРЬ ===
local pDict = pages.dict

local statValLbls = {}
local STAT_DEFS = { { id = "total", title = "В БАЗЕ" }, { id = "learned", title = "ВЫУЧЕНО" }, { id = "bad", title = "В БАНЕ" } }
for idx, info in ipairs(STAT_DEFS) do
	local card = Instance.new("Frame", pDict)
	card.Size = UDim2.new(1 / 3, -6, 0, 56)
	card.Position = UDim2.new((idx - 1) / 3, idx == 1 and 0 or 4, 0, 0)
	card.BackgroundColor3, card.BackgroundTransparency, card.BorderSizePixel = Color3.fromRGB(20, 20, 26), 0.15, 0
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
	Instance.new("UIStroke", card).Color = Color3.fromRGB(40, 40, 50)

	local vl = Instance.new("TextLabel", card)
	vl.Size, vl.Position, vl.BackgroundTransparency = UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 7), 1
	vl.Font, vl.TextSize, vl.TextColor3, vl.Text = Enum.Font.GothamBold, 16, OBSIDIAN.g1, "0"
	statValLbls[info.id] = vl

	local tl = Instance.new("TextLabel", card)
	tl.Size, tl.Position, tl.BackgroundTransparency = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 34), 1
	tl.Font, tl.TextSize, tl.TextColor3 = Enum.Font.GothamBold, 9, Color3.fromRGB(145, 145, 162)
	tl.Text = info.title
end

local wordInput = Instance.new("TextBox", pDict)
wordInput.Size, wordInput.Position = UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 64)
wordInput.BackgroundColor3, wordInput.BackgroundTransparency, wordInput.BorderSizePixel = Color3.fromRGB(20, 20, 26), 0.12, 0
wordInput.Font, wordInput.TextSize = Enum.Font.GothamMedium, 12
wordInput.TextColor3, wordInput.PlaceholderColor3 = Color3.fromRGB(246, 246, 254), Color3.fromRGB(120, 120, 136)
wordInput.PlaceholderText = "Введи слово для чёрного списка..."
wordInput.Text, wordInput.ClearTextOnFocus = "", false
Instance.new("UICorner", wordInput).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", wordInput).Color = Color3.fromRGB(46, 46, 56)

local function makeDictBtn(y, txt, isAccent)
	local b = Instance.new("TextButton", pDict)
	b.Size, b.Position, b.AutoButtonColor = UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, y), false
	b.BorderSizePixel = 0
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 12, txt
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
	if isAccent then
		b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		b.TextColor3 = OBSIDIAN.text
		makeObsidianGrad(b, "accent", 0, false)
		b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundTransparency = 0.14 }) end)
		b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundTransparency = 0 }) end)
	else
		b.BackgroundColor3, b.BackgroundTransparency = Color3.fromRGB(24, 24, 32), 0.12
		b.TextColor3 = Color3.fromRGB(224, 224, 238)
		Instance.new("UIStroke", b).Color = Color3.fromRGB(44, 44, 54)
		b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundColor3 = OBSIDIAN.dark, TextColor3 = Color3.fromRGB(255, 255, 255) }) end)
		b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundColor3 = Color3.fromRGB(24, 24, 32), TextColor3 = Color3.fromRGB(224, 224, 238) }) end)
	end
	return b
end

local banBtn = makeDictBtn(108, "× Добавить в чёрный список", true)
local banLastBtn = makeDictBtn(148, "Забанить последнее слово", false)
local clrBadBtn = makeDictBtn(188, "Очистить чёрный список", false)

banBtn.MouseButton1Click:Connect(function()
	local ok, res = banWord(wordInput.Text)
	if ok then
		wordInput.Text = ""
		notify("В чёрном списке: " .. res)
	else
		notify(res)
	end
end)
banLastBtn.MouseButton1Click:Connect(function()
	if S.last and S.last ~= "-" then
		local ok, res = banWord(S.last)
		notify(ok and ("В бане: " .. res) or res)
	else
		notify("Ещё не было слов")
	end
end)
clrBadBtn.MouseButton1Click:Connect(function()
	clearBadWords()
	notify("Чёрный список очищен")
end)

local infoCard = Instance.new("Frame", pDict)
infoCard.Size, infoCard.Position = UDim2.new(1, 0, 0, 74), UDim2.fromOffset(0, 228)
infoCard.BackgroundColor3, infoCard.BackgroundTransparency, infoCard.BorderSizePixel = Color3.fromRGB(20, 20, 26), 0.25, 0
Instance.new("UICorner", infoCard).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", infoCard).Color = Color3.fromRGB(38, 38, 48)

local hintLbl = Instance.new("TextLabel", infoCard)
hintLbl.Size, hintLbl.Position, hintLbl.BackgroundTransparency = UDim2.new(1, -20, 1, -14), UDim2.fromOffset(10, 7), 1
hintLbl.Font, hintLbl.TextSize, hintLbl.TextColor3 = Enum.Font.GothamMedium, 10, Color3.fromRGB(150, 150, 168)
hintLbl.LineHeight = 1.22
hintLbl.TextWrapped, hintLbl.TextXAlignment, hintLbl.TextYAlignment = true, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
hintLbl.Text = Dict.info

syncPrioUI()
syncStratUI(true)
switchTab("main")

local shown = true
local function toggleVisible()
	shown = not shown
	if shown then
		f.Visible = true
		tw(uScale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
	else
		pOverlay.Visible = false
		tw(uScale, 0.18, { Scale = 0.86 }, Enum.EasingStyle.Quad)
		task.delay(0.18, function() if not shown and f and f.Parent then f.Visible = false end end)
	end
end
kBadge.MouseButton1Click:Connect(toggleVisible)

bind(UIS.InputBegan, function(i, g)
	if alive() and not g and i.KeyCode == Enum.KeyCode.K then
		toggleVisible()
	end
end)

local gradAngle = 0
bind(Run.Heartbeat, function(dt)
	if not alive() then return end

	if shown and not minimized then
		gradAngle = (gradAngle + dt * 45) % 360
		for _, item in ipairs(animGrads) do
			if item.grad and item.grad.Parent then
				item.grad.Rotation = (item.base + gradAngle) % 360
			end
		end
	end

	if not (Cfg.solve and Dict.ok) or (os.clock() - G.at) > 25 then return end
	if G.phase == "choosing" and G.chr == G.you and G.ch and Cfg.choose then
		local k = tostring(G.tid) .. ":" .. tostring(G.rnd)
		if S.cKey ~= k then
			S.cKey = k
			local c = ruLow(tostring(G.ch[1] or ""))
			if Cfg.prio ~= "" then
				for _, chLet in ipairs(G.ch) do
					if ruLow(tostring(chLet)) == Cfg.prio then c = Cfg.prio break end
				end
			end
			task.delay(rnd(0.5, 1.0), function()
				if alive() and G.phase == "choosing" then Action:FireServer("choose", c) end
			end)
		end
		return
	end
	if G.phase ~= "playing" or G.turn ~= G.you then return end
	if S.pend then if os.clock() - S.pend.at > 1.6 then S.pend = nil end return end
	local k = table.concat({tostring(G.tid), tostring(G.rnd), tostring(G.gen), tostring(G.tSeq)}, ":")
	if S.tKey ~= k then S.tKey, S.tr = k, 0 end
	if not S.plan and S.tr < Cfg.tries then S.plan = k task.spawn(doTurn, k) end
end)

task.spawn(function()
	Action:FireServer("sync")
	local lastVer = -1
	local pulse = false
	while alive() do
		letBox.Text = G.let ~= "" and ruUp(G.let) or "-"
		sLbl.Text = string.format("База: %d  |  Решено: %d\nСлово: %s", Dict.total, S.won, S.last)

		local stTxt
		if not Dict.ok then
			stTxt = "● Загрузка базы..."
		elseif not Cfg.solve then
			stTxt = "○ Авто-ответ выключен"
		elseif S.typing then
			stTxt = "● Печатаю: " .. S.typingWord
		elseif G.phase == "choosing" and G.chr == G.you then
			stTxt = "● Выбор буквы..."
		elseif G.phase == "playing" and G.turn == G.you then
			stTxt = "● Твой ход — подбираю..."
		elseif G.phase == "playing" then
			stTxt = "○ Ожидание соперника"
		else
			stTxt = "○ В лобби"
		end
		statusBadge.Text = stTxt

		pulse = not pulse
		if Cfg.solve and Dict.ok then
			tw(dotGlow, 0.4, { Size = pulse and UDim2.fromOffset(16, 16) or UDim2.fromOffset(10, 10), BackgroundTransparency = pulse and 0.68 or 0.88 })
		else
			tw(dotGlow, 0.25, { BackgroundTransparency = 1 })
		end

		statValLbls.total.Text = tostring(Dict.total)
		statValLbls.learned.Text = tostring(#Dict.learned)
		statValLbls.bad.Text = tostring(#Dict.badList)
		hintLbl.Text = Dict.info

		if Dict.ok and lastVer ~= S.ver then
			lastVer = S.ver
			refreshHints(false)
		end

		task.wait(0.25)
	end
end)
