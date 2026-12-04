-- getman words v2.1 (gradient obsidian UI + visuals-only settings + clean dict)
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

local CFG_FILE = "getman_cfg.json"
local CACHE = "getman_words_v4.txt"
local LEARN_FILE = "getman_learned.txt"
local BAD_FILE = "getman_bad.txt"

local Cfg = {
	solve = true,
	mode = "legit",
	choose = true,
	safe = true,
	show = true,
	tries = 100,
	minL = 3,
	maxL = 12,
	prio = "",
	theme = "cyber",
	bgAlpha = 0,     -- 0..40 (%)
	uiScale = 100,   -- 85..115 (%)
	animGrad = true,
	glow = true,
}

local THEMES = {
	obsidian = {
		name = "Обсидиан",
		g1 = Color3.fromRGB(235, 237, 248), g2 = Color3.fromRGB(130, 134, 156),
		bg1 = Color3.fromRGB(24, 24, 30),   bg2 = Color3.fromRGB(11, 11, 14),
		dark = Color3.fromRGB(48, 48, 60),  text = Color3.fromRGB(15, 15, 20),
	},
	sunset = {
		name = "Закат",
		g1 = Color3.fromRGB(255, 88, 138),  g2 = Color3.fromRGB(255, 168, 76),
		bg1 = Color3.fromRGB(30, 18, 25),   bg2 = Color3.fromRGB(13, 10, 15),
		dark = Color3.fromRGB(72, 34, 48),  text = Color3.fromRGB(22, 10, 16),
	},
	aurora = {
		name = "Сияние",
		g1 = Color3.fromRGB(46, 238, 168),  g2 = Color3.fromRGB(64, 142, 255),
		bg1 = Color3.fromRGB(15, 28, 30),   bg2 = Color3.fromRGB(10, 13, 20),
		dark = Color3.fromRGB(24, 62, 64),  text = Color3.fromRGB(10, 20, 22),
	},
	cyber = {
		name = "Киберфиолет",
		g1 = Color3.fromRGB(168, 88, 255),  g2 = Color3.fromRGB(244, 78, 164),
		bg1 = Color3.fromRGB(26, 17, 36),   bg2 = Color3.fromRGB(12, 10, 18),
		dark = Color3.fromRGB(62, 32, 82),  text = Color3.fromRGB(252, 246, 255),
	},
	ocean = {
		name = "Океан",
		g1 = Color3.fromRGB(56, 204, 255),  g2 = Color3.fromRGB(98, 106, 255),
		bg1 = Color3.fromRGB(15, 24, 38),   bg2 = Color3.fromRGB(10, 13, 22),
		dark = Color3.fromRGB(28, 48, 82),  text = Color3.fromRGB(10, 18, 30),
	},
	crimson = {
		name = "Алая луна",
		g1 = Color3.fromRGB(248, 64, 98),   g2 = Color3.fromRGB(255, 132, 68),
		bg1 = Color3.fromRGB(32, 16, 20),   bg2 = Color3.fromRGB(14, 9, 12),
		dark = Color3.fromRGB(78, 28, 38),  text = Color3.fromRGB(255, 246, 248),
	},
	gold = {
		name = "Золото",
		g1 = Color3.fromRGB(255, 224, 92),  g2 = Color3.fromRGB(245, 148, 32),
		bg1 = Color3.fromRGB(30, 24, 15),   bg2 = Color3.fromRGB(14, 12, 9),
		dark = Color3.fromRGB(74, 54, 22),  text = Color3.fromRGB(24, 16, 8),
	},
	emerald = {
		name = "Изумруд",
		g1 = Color3.fromRGB(48, 226, 152),  g2 = Color3.fromRGB(168, 240, 72),
		bg1 = Color3.fromRGB(16, 28, 22),   bg2 = Color3.fromRGB(9, 14, 11),
		dark = Color3.fromRGB(28, 66, 46),  text = Color3.fromRGB(10, 22, 14),
	},
}
local THEME_ORDER = { "obsidian", "cyber", "sunset", "aurora", "ocean", "crimson", "gold", "emerald" }

local MODES = {
	legit      = { T = {0.85, 1.70}, C = {0.15, 0.30}, TYPO = 0.20, PAUSE = 0.25, END = {0.25, 0.50}, FAST = false },
	superlegit = { T = {1.35, 2.60}, C = {0.22, 0.42}, TYPO = 0.28, PAUSE = 0.40, END = {0.35, 0.70}, FAST = false },
	rage       = { T = {0.03, 0.07}, C = {0.01, 0.02}, TYPO = 0,    PAUSE = 0,    END = {0, 0},       FAST = true  },
}
local BAD_END = { ["й"]=true, ["ь"]=true, ["ъ"]=true, ["ы"]=true }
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
		if not MODES[Cfg.mode] then Cfg.mode = "legit" end
		if not THEMES[Cfg.theme] then Cfg.theme = "cyber" end
		Cfg.minL = math.clamp(Cfg.minL, 3, 28)
		Cfg.maxL = math.clamp(Cfg.maxL, Cfg.minL, 28)
		Cfg.bgAlpha = math.clamp(Cfg.bgAlpha, 0, 40)
		Cfg.uiScale = math.clamp(Cfg.uiScale, 85, 115)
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
			if c >= 0x0410 and c <= 0x042F then c += 32
			elseif c == 0x0401 or c == 0x0451 then c = 0x0435 end
			t[#t+1] = utf8.char(c)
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
			if c >= 0x0430 and c <= 0x044F then c -= 32
			elseif c == 0x0451 or c == 0x0401 then c = 0x0415 end
			t[#t+1] = utf8.char(c)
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
		if not (c >= 0x0430 and c <= 0x044F) then return nil end
		n += 1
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
for _, c in utf8.codes(KB) do KB_LIST[#KB_LIST+1] = utf8.char(c) end
local function typoChar(ch)
	for i, v in ipairs(KB_LIST) do
		if v == ch then
			local d = (math.random() < 0.5) and -1 or 1
			return KB_LIST[math.clamp(i + d, 1, #KB_LIST)]
		end
	end
	return KB_LIST[math.random(1, #KB_LIST)]
end

-- === СЛОВАРЬ + АВТО-ОБУЧЕНИЕ (БЕЗ РУЧНОГО ДОБАВЛЕНИЯ) ===
local Dict = getgenv().__GWDictV4 or { b = {}, seen = {}, bad = {}, badList = {}, learned = {}, total = 0, ok = false }
Dict.seen = Dict.seen or {}
Dict.bad = Dict.bad or {}
Dict.badList = Dict.badList or {}
Dict.learned = Dict.learned or {}

local S = {
	used = {}, bad = {}, req = 0, tr = 0,
	tKey = nil, cKey = nil, pend = nil, plan = nil,
	last = "-", won = 0, typing = false, typingWord = "",
	ver = 0
}
local function bumpVer() S.ver += 1 end

local function appendLine(path, line, listTbl)
	if type(appendfile) == "function" then
		if pcall(appendfile, path, line .. "\n") then return end
	end
	if type(writefile) == "function" and listTbl then
		pcall(writefile, path, table.concat(listTbl, "\n") .. "\n")
	end
end

local function addWordToMemory(w)
	if w and not Dict.seen[w] and not Dict.bad[w] then
		Dict.seen[w] = true
		local k = string.sub(w, 1, 2)
		Dict.b[k] = Dict.b[k] or {}
		table.insert(Dict.b[k], w)
		Dict.total += 1
		return true
	end
	return false
end

local function learnWord(raw)
	local w = clean(raw)
	if w and Dict.ok and addWordToMemory(w) then
		table.insert(Dict.learned, w)
		appendLine(LEARN_FILE, w, Dict.learned)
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
	if Dict.ok then bumpVer() return end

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
	if learnedRaw then
		for line in string.gmatch(learnedRaw, "[^\r\n]+") do
			local w = clean(line)
			if addWordToMemory(w) then
				table.insert(Dict.learned, w)
			end
		end
	end

	local saved = safeRead(CACHE)
	if saved and #saved > 50000 then
		for line in string.gmatch(saved, "[^\r\n]+") do addWordToMemory(clean(line)) end
		Dict.ok = true
		getgenv().__GWDictV4 = Dict
		bumpVer()
		return
	end

	local function get(u)
		local ok, res = pcall(function() return game:HttpGet(u) end)
		return (ok and type(res) == "string" and #res > 1000) and res or nil
	end
	local nounsRaw = get("https://raw.githubusercontent.com/Harrix/Russian-Nouns/main/dist/russian_nouns.txt")
		or get("https://cdn.jsdelivr.net/gh/Harrix/Russian-Nouns@main/dist/russian_nouns.txt")
	local freqRaw = get("https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/ru/ru_50k.txt")

	local nounSet, allNouns = {}, {}
	if nounsRaw then
		for line in string.gmatch(nounsRaw, "[^\r\n]+") do
			local w = clean(line)
			if w and not nounSet[w] then
				nounSet[w] = true
				allNouns[#allNouns+1] = w
			end
		end
	end
	local ordered = {}
	if freqRaw and #allNouns > 0 then
		for line in string.gmatch(freqRaw, "[^\r\n]+") do
			local w = clean(line:match("^(%S+)") or line)
			if w and nounSet[w] and addWordToMemory(w) then
				ordered[#ordered+1] = w
			end
		end
	end
	table.sort(allNouns, function(a, b)
		local wa = (#a >= 8 and #a <= 14) and #a or (#a + 100)
		local wb = (#b >= 8 and #b <= 14) and #b or (#b + 100)
		return wa < wb
	end)
	for _, w in ipairs(allNouns) do
		if addWordToMemory(w) then ordered[#ordered+1] = w end
	end
	if type(writefile) == "function" and #ordered > 1000 then
		pcall(writefile, CACHE, table.concat(ordered, "\n"))
	end
	Dict.ok = true
	getgenv().__GWDictV4 = Dict
	bumpVer()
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
		if isMyTurn and not wasMyTurn then G.tSeq += 1 end
		local mk = tostring(G.tid)..":"..tostring(G.gen)
		if G.mk ~= mk then
			G.mk, S.used, S.tKey, S.cKey, S.pend, S.plan, S.typing, G.tSeq = mk, {}, nil, nil, nil, nil, false, 0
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
			if S.pend and S.pend.w == w then S.won += 1 S.pend = nil end
		end
	elseif p.kind == "invalid" or p.kind == "wordRejected" then
		if S.pend then
			if p.reason == "used" then
				mark(S.pend.w)
			elseif S.pend.w then
				S.bad[S.pend.w] = true
				banWord(S.pend.w)
			end
			S.pend = nil
		end
	elseif p.kind == "result" then
		G.phase, G.turn, S.pend, S.plan, S.typing = "finished", nil, nil, nil, false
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

	local L, pr = #p, Cfg.prio
	local tiers = { {}, {}, {}, {}, {}, {} }

	for _, w in ipairs(b) do
		if #w > L and string.sub(w, 1, L) == p and not S.used[w] and not S.bad[w] and not Dict.bad[w] then
			local len = uLen(w)
			local okLen = (len >= Cfg.minL and len <= Cfg.maxL)
			local lastCh = string.sub(w, -2)
			local badEnd = Cfg.safe and BAD_END[lastCh] and (pr ~= lastCh)
			local okPrio = (pr == "" or lastCh == pr)

			local tIdx
			if okPrio and okLen and not badEnd then tIdx = 1
			elseif pr ~= "" and lastCh == pr and not badEnd then tIdx = 2
			elseif okLen and not badEnd then tIdx = 3
			elseif okLen then tIdx = 4
			elseif not badEnd then tIdx = 5
			else tIdx = 6 end

			local bucket = tiers[tIdx]
			if #bucket < count then
				bucket[#bucket + 1] = w
				if tIdx == 1 and #bucket >= count then break end
			end
		end
	end

	local out = {}
	for tIdx = 1, 6 do
		for _, w in ipairs(tiers[tIdx]) do
			out[#out + 1] = w
			if #out >= count then return out end
		end
	end
	return out
end

local function pick(pref)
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
	S.req += 1
	S.pend = { w = w, at = os.clock() }
	typeText(r)
	Action:FireServer("word", l .. r, { requestId = S.req, tableId = G.tid, round = G.rnd, generation = G.gen })
	S.last, S.tr = w, S.tr + 1
end

local function doTurn(key)
	local function stop() return not alive() or S.plan ~= key or G.phase ~= "playing" or G.turn ~= G.you end
	local l = G.let
	local w = pick(l)
	if not w then S.tr = Cfg.tries S.plan = nil S.typing = false return end

	local M = MODES[Cfg.mode] or MODES.legit
	local retry = S.tr > 0
	if retry then
		task.wait(M.FAST and rnd(0.05, 0.10) or rnd(0.65, 1.15))
	else
		task.wait(rnd(M.T[1], M.T[2]))
	end
	if stop() then S.plan = nil S.typing = false return end

	if S.used[w] or S.bad[w] or Dict.bad[w] then
		w = pick(l)
		if not w then S.plan = nil S.typing = false return end
	end

	S.typing = true
	S.typingWord = w
	local suf = rest(w, l)
	if not M.FAST then
		local n = uLen(suf)
		local typoIdx = (not retry and n >= 3 and math.random() < M.TYPO) and math.random(2, n) or nil
		local pauseIdx = (not retry and n >= 4 and math.random() < M.PAUSE) and math.random(2, n - 1) or nil

		for i = 1, n do
			if stop() then S.plan = nil S.typing = false return end
			local o1 = utf8.offset(suf, i)
			local o2 = utf8.offset(suf, i + 1)
			local pref = string.sub(suf, 1, (o1 and o1 - 1) or 0)
			local curCh = string.sub(suf, o1, (o2 and o2 - 1) or #suf)

			if typoIdx == i then
				typeText(pref .. typoChar(curCh))
				task.wait(rnd(0.18, 0.36))
				if stop() then S.plan = nil S.typing = false return end
				typeText(pref)
				task.wait(rnd(0.12, 0.25))
				if stop() then S.plan = nil S.typing = false return end
			end

			typeText(string.sub(suf, 1, (o2 and o2 - 1) or #suf))

			if pauseIdx == i then
				task.wait(rnd(0.25, 0.50))
			end

			task.wait(rnd(M.C[1], M.C[2]))
		end

		if M.END[2] > 0 then
			task.wait(rnd(M.END[1], M.END[2]))
		end
	end

	if not stop() then
		submit(w)
	else
		S.typing = false
		S.typingWord = ""
	end
end

-- === ГРАДИЕНТНЫЙ OBSIDIAN ИНТЕРФЕЙС ===
local function tw(obj, t, props, style)
	TS:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props):Play()
end

local function curTheme()
	return THEMES[Cfg.theme] or THEMES.cyber
end

local gradRefs = {}     -- { grad = UIGradient, kind = "accent" | "bg" | "bar" }
local animGrads = {}    -- UIGradient objects that smoothly rotate when Cfg.animGrad is on
local colorRefs = {}    -- { obj, prop, role }
local themeCallbacks = {}

local function addGrad(parent, kind, rot, animated)
	local g = Instance.new("UIGradient", parent)
	g.Rotation = rot or 0
	table.insert(gradRefs, { grad = g, kind = kind or "accent" })
	if animated then table.insert(animGrads, { grad = g, base = rot or 0 }) end
	return g
end

local function regColor(obj, prop, role)
	table.insert(colorRefs, { obj = obj, prop = prop, role = role })
end

local function applyTheme(fast)
	local th = curTheme()
	local d = fast and 0.01 or 0.24
	local seqAccent = ColorSequence.new(th.g1, th.g2)
	local seqBar = ColorSequence.new({
		ColorSequenceKeypoint.new(0, th.g1),
		ColorSequenceKeypoint.new(0.5, th.g2),
		ColorSequenceKeypoint.new(1, th.g1),
	})
	local seqBg = ColorSequence.new(th.bg1, th.bg2)

	for _, r in ipairs(gradRefs) do
		if r.grad and r.grad.Parent then
			if r.kind == "bg" then r.grad.Color = seqBg
			elseif r.kind == "bar" then r.grad.Color = seqBar
			else r.grad.Color = seqAccent end
		end
	end
	for _, r in ipairs(colorRefs) do
		if r.obj and r.obj.Parent then
			tw(r.obj, d, { [r.prop] = th[r.role] or th.g1 })
		end
	end
	for _, cb in ipairs(themeCallbacks) do pcall(cb, th, d) end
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

local FULL_H, MINI_H = 524, 42
local f = Instance.new("Frame", gui)
f.AnchorPoint = Vector2.new(0, 0)
f.Size, f.Position = UDim2.fromOffset(316, FULL_H), UDim2.new(0.02, 0, 0.18, 0)
f.BackgroundColor3, f.BorderSizePixel, f.ClipsDescendants = Color3.fromRGB(255, 255, 255), 0, true
f.BackgroundTransparency = Cfg.bgAlpha / 100
Instance.new("UICorner", f).CornerRadius = UDim.new(0, 14)

addGrad(f, "bg", 135, false)

local fs = Instance.new("UIStroke", f)
fs.Color, fs.Thickness, fs.Transparency = Color3.fromRGB(255, 255, 255), 1.4, 0.25
addGrad(fs, "accent", 45, true)

-- Верхняя градиентная полоса
local topLine = Instance.new("Frame", f)
topLine.Size, topLine.Position, topLine.BorderSizePixel = UDim2.new(1, 0, 0, 2), UDim2.fromOffset(0, 0), 0
topLine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
addGrad(topLine, "bar", 0, true)

local uScale = Instance.new("UIScale", f)
uScale.Scale = (Cfg.uiScale / 100) * 0.88
tw(uScale, 0.35, { Scale = Cfg.uiScale / 100 }, Enum.EasingStyle.Back)

-- Тост-уведомления
local toast = Instance.new("TextLabel", f)
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, 36)
toast.Size = UDim2.new(0.84, 0, 0, 28)
toast.BackgroundColor3, toast.BorderSizePixel = Color3.fromRGB(22, 22, 30), 0
toast.Font, toast.TextSize, toast.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(248, 248, 255)
toast.Text, toast.ZIndex = "", 60
Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)
local toastSt = Instance.new("UIStroke", toast)
toastSt.Color, toastSt.Thickness = Color3.fromRGB(255, 255, 255), 1.2
addGrad(toastSt, "accent", 0, false)

local toastSeq = 0
local function notify(msg)
	toastSeq += 1
	local mySeq = toastSeq
	toast.Text = msg
	tw(toast, 0.24, { Position = UDim2.new(0.5, 0, 1, -10) }, Enum.EasingStyle.Back)
	task.delay(1.8, function()
		if toastSeq == mySeq and toast and toast.Parent then
			tw(toast, 0.22, { Position = UDim2.new(0.5, 0, 1, 36) }, Enum.EasingStyle.Quad)
		end
	end)
end

-- === ШАПКА ===
local hdr = Instance.new("Frame", f)
hdr.Size, hdr.Position, hdr.BackgroundTransparency = UDim2.new(1, 0, 0, 42), UDim2.fromOffset(0, 0), 1

local dotGlow = Instance.new("Frame", hdr)
dotGlow.AnchorPoint = Vector2.new(0.5, 0.5)
dotGlow.Size, dotGlow.Position = UDim2.fromOffset(16, 16), UDim2.fromOffset(19, 21)
dotGlow.BackgroundColor3, dotGlow.BackgroundTransparency, dotGlow.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0.72, 0
Instance.new("UICorner", dotGlow).CornerRadius = UDim.new(1, 0)
addGrad(dotGlow, "accent", 45, false)

local dot = Instance.new("Frame", hdr)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Size, dot.Position = UDim2.fromOffset(7, 7), UDim2.fromOffset(19, 21)
dot.BackgroundColor3, dot.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
addGrad(dot, "accent", 45, false)

local ttl = Instance.new("TextLabel", hdr)
ttl.Size, ttl.Position, ttl.BackgroundTransparency = UDim2.fromOffset(115, 42), UDim2.fromOffset(33, 0), 1
ttl.Font, ttl.TextSize, ttl.TextColor3 = Enum.Font.GothamBold, 14, Color3.fromRGB(248, 248, 255)
ttl.TextXAlignment, ttl.Text = Enum.TextXAlignment.Left, "getman words"

local vBadge = Instance.new("TextLabel", hdr)
vBadge.Size, vBadge.Position = UDim2.fromOffset(32, 17), UDim2.fromOffset(136, 13)
vBadge.BackgroundColor3, vBadge.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
vBadge.Font, vBadge.TextSize = Enum.Font.GothamBold, 10
vBadge.Text = "v2.1"
Instance.new("UICorner", vBadge).CornerRadius = UDim.new(0, 5)
addGrad(vBadge, "accent", 0, false)
regColor(vBadge, "TextColor3", "text")

local function makeHdrBtn(rightOff, txt, w)
	local b = Instance.new("TextButton", hdr)
	b.Size, b.Position = UDim2.fromOffset(w or 24, 22), UDim2.new(1, rightOff, 0, 10)
	b.BackgroundColor3, b.BorderSizePixel, b.AutoButtonColor = Color3.fromRGB(24, 24, 32), 0, false
	b.Font, b.TextSize, b.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(180, 180, 198)
	b.Text = txt
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", b).Color = Color3.fromRGB(48, 48, 60)
	b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundColor3 = curTheme().dark, TextColor3 = Color3.fromRGB(255, 255, 255) }) end)
	b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundColor3 = Color3.fromRGB(24, 24, 32), TextColor3 = Color3.fromRGB(180, 180, 198) }) end)
	return b
end

local kBadge = makeHdrBtn(-92, "K", 24)
local minBtn = makeHdrBtn(-63, "–", 24)
local clsBtn = makeHdrBtn(-34, "×", 24)

local sep = Instance.new("Frame", f)
sep.Size, sep.Position = UDim2.new(1, -24, 0, 1), UDim2.fromOffset(12, 42)
sep.BackgroundColor3, sep.BackgroundTransparency, sep.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0.78, 0
addGrad(sep, "bar", 0, false)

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
qBox.BackgroundColor3, qBox.BackgroundTransparency, qBox.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.18, 0
Instance.new("UICorner", qBox).CornerRadius = UDim.new(0, 10)
local qSt = Instance.new("UIStroke", qBox)
qSt.Color, qSt.Thickness, qSt.Transparency = Color3.fromRGB(255, 255, 255), 1, 0.72
addGrad(qSt, "accent", 20, false)

local qBar = Instance.new("Frame", qBox)
qBar.Size, qBar.Position, qBar.BorderSizePixel = UDim2.fromOffset(3, 52), UDim2.fromOffset(0, 12), 0
qBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
Instance.new("UICorner", qBar).CornerRadius = UDim.new(1, 0)
addGrad(qBar, "accent", 90, false)

local avatar = Instance.new("ImageLabel", qBox)
avatar.Size, avatar.Position = UDim2.fromOffset(48, 48), UDim2.fromOffset(12, 14)
avatar.BackgroundColor3, avatar.BorderSizePixel = Color3.fromRGB(26, 26, 36), 0
avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150"
Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
local avStroke = Instance.new("UIStroke", avatar)
avStroke.Color, avStroke.Thickness = Color3.fromRGB(255, 255, 255), 1.8
addGrad(avStroke, "accent", 45, true)

local qText = Instance.new("TextLabel", qBox)
qText.Size, qText.Position, qText.BackgroundTransparency = UDim2.new(1, -78, 0, 44), UDim2.fromOffset(68, 7), 1
qText.Font, qText.TextSize, qText.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(245, 245, 252)
qText.LineHeight = 1.16
qText.TextWrapped, qText.TextXAlignment, qText.TextYAlignment = true, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
qText.Text = "«мораль заканчивается там, где есть гарантия полной безнаказанности»"

local qDiscord = Instance.new("TextButton", qBox)
qDiscord.Size, qDiscord.Position, qDiscord.BackgroundTransparency = UDim2.fromOffset(118, 17), UDim2.fromOffset(68, 54), 1
qDiscord.Font, qDiscord.TextSize = Enum.Font.GothamBold, 11
qDiscord.TextXAlignment = Enum.TextXAlignment.Left
qDiscord.Text = "ds: vovausko88"
regColor(qDiscord, "TextColor3", "g1")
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
qAuthor.Font, qAuthor.TextSize, qAuthor.TextColor3 = Enum.Font.GothamBold, 11, Color3.fromRGB(185, 185, 204)
qAuthor.TextXAlignment = Enum.TextXAlignment.Right
qAuthor.Text = "— вова88"

-- === ВКЛАДКИ ===
local tabBar = Instance.new("Frame", body)
tabBar.Size, tabBar.Position = UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 88)
tabBar.BackgroundColor3, tabBar.BackgroundTransparency, tabBar.BorderSizePixel = Color3.fromRGB(18, 18, 25), 0.15, 0
Instance.new("UICorner", tabBar).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", tabBar).Color = Color3.fromRGB(40, 40, 52)

local tabSlider = Instance.new("Frame", tabBar)
tabSlider.Size, tabSlider.Position = UDim2.new(1/3, -4, 1, -6), UDim2.new(0, 3, 0, 3)
tabSlider.BackgroundColor3, tabSlider.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
Instance.new("UICorner", tabSlider).CornerRadius = UDim.new(0, 7)
addGrad(tabSlider, "accent", 0, false)

local pages = {}
local tabBtns = {}
local activeTab = "main"
local TAB_LIST = { { id = "main", txt = "Главная" }, { id = "cfg", txt = "Визуал" }, { id = "dict", txt = "Словарь" } }

local function switchTab(id)
	activeTab = id
	local th = curTheme()
	for idx, info in ipairs(TAB_LIST) do
		local act = (info.id == id)
		pages[info.id].Visible = act
		tw(tabBtns[info.id], 0.2, { TextColor3 = act and th.text or Color3.fromRGB(155, 155, 175) })
		if act then
			tw(tabSlider, 0.24, { Position = UDim2.new((idx - 1) / 3, idx == 1 and 3 or 2, 0, 3) }, Enum.EasingStyle.Quart)
		end
	end
end

table.insert(themeCallbacks, function(th, d)
	for _, info in ipairs(TAB_LIST) do
		local act = (info.id == activeTab)
		tw(tabBtns[info.id], d, { TextColor3 = act and th.text or Color3.fromRGB(155, 155, 175) })
	end
end)

for idx, info in ipairs(TAB_LIST) do
	local b = Instance.new("TextButton", tabBar)
	b.Size = UDim2.new(1/3, -4, 1, -6)
	b.Position = UDim2.new((idx - 1) / 3, idx == 1 and 3 or 2, 0, 3)
	b.BackgroundTransparency, b.AutoButtonColor = 1, false
	b.Font, b.TextSize, b.Text, b.ZIndex = Enum.Font.GothamBold, 11, info.txt, 3
	tabBtns[info.id] = b

	local pg = Instance.new("Frame", body)
	pg.Size, pg.Position, pg.BackgroundTransparency = UDim2.new(1, -24, 0, 344), UDim2.fromOffset(12, 128), 1
	pg.Visible = (info.id == "main")
	pages[info.id] = pg

	b.MouseButton1Click:Connect(function() switchTab(info.id) end)
end

-- === ВСПОМОГАТЕЛЬНЫЕ UI-КОМПОНЕНТЫ ===
local function makeToggle(parent, x, y, w, h, text, def, cb)
	local row = Instance.new("TextButton", parent)
	row.Size = w and UDim2.fromOffset(w, h or 32) or UDim2.new(1, 0, 0, h or 32)
	row.Position, row.AutoButtonColor = UDim2.fromOffset(x or 0, y), false
	row.BackgroundColor3, row.BackgroundTransparency, row.BorderSizePixel, row.Text = Color3.fromRGB(20, 20, 28), 0.15, 0, ""
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)
	Instance.new("UIStroke", row).Color = Color3.fromRGB(40, 40, 52)

	local lbl = Instance.new("TextLabel", row)
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.new(1, -50, 1, 0), UDim2.fromOffset(10, 0), 1
	lbl.Font, lbl.TextSize, lbl.TextXAlignment = Enum.Font.GothamMedium, w and 11 or 12, Enum.TextXAlignment.Left
	lbl.Text = text

	local pill = Instance.new("Frame", row)
	pill.Size, pill.Position = UDim2.fromOffset(34, 18), UDim2.new(1, -42, 0.5, -9)
	pill.BackgroundColor3, pill.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
	Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

	local pillGrad = addGrad(pill, "accent", 0, false)

	local knob = Instance.new("Frame", pill)
	knob.Size, knob.BorderSizePixel = UDim2.fromOffset(14, 14), 0
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local state = def
	local function render(fast)
		local th = curTheme()
		local d = fast and 0.01 or 0.22
		pillGrad.Enabled = state
		tw(lbl, d, { TextColor3 = state and Color3.fromRGB(246, 246, 254) or Color3.fromRGB(145, 145, 165) })
		tw(pill, d, { BackgroundColor3 = state and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(36, 36, 46) })
		tw(knob, d, {
			Position = state and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2),
			BackgroundColor3 = state and th.text or Color3.fromRGB(130, 130, 145)
		})
	end
	table.insert(themeCallbacks, function(_, d) render(d <= 0.02) end)
	render(true)

	row.MouseEnter:Connect(function() tw(row, 0.14, { BackgroundColor3 = Color3.fromRGB(28, 28, 38) }) end)
	row.MouseLeave:Connect(function() tw(row, 0.14, { BackgroundColor3 = Color3.fromRGB(20, 20, 28) }) end)
	row.MouseButton1Click:Connect(function()
		state = not state
		render(false)
		cb(state)
		saveConfig()
	end)
end

local function makeStepper(parent, x, y, w, h, prefix, suffix, getVal, onStep)
	local box = Instance.new("Frame", parent)
	box.Size, box.Position = UDim2.fromOffset(w, h or 32), UDim2.fromOffset(x, y)
	box.BackgroundColor3, box.BackgroundTransparency, box.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.15, 0
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 9)
	Instance.new("UIStroke", box).Color = Color3.fromRGB(40, 40, 52)

	local lbl = Instance.new("TextLabel", box)
	lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.fromOffset(w - 64, h or 32), UDim2.fromOffset(9, 0), 1
	lbl.Font, lbl.TextSize, lbl.TextColor3 = Enum.Font.GothamMedium, 11, Color3.fromRGB(240, 240, 248)
	lbl.TextXAlignment = Enum.TextXAlignment.Left

	local function refresh()
		lbl.Text = prefix .. ": " .. tostring(getVal()) .. (suffix or "")
	end
	refresh()

	local function mkBtn(bx, txt, d)
		local b = Instance.new("TextButton", box)
		b.Size, b.Position, b.AutoButtonColor = UDim2.fromOffset(23, (h or 32) - 10), UDim2.fromOffset(bx, 5), false
		b.BackgroundColor3, b.BorderSizePixel = Color3.fromRGB(32, 32, 42), 0
		b.Font, b.TextSize, b.TextColor3 = Enum.Font.GothamBold, 13, Color3.fromRGB(228, 228, 240)
		b.Text = txt
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseEnter:Connect(function() tw(b, 0.12, { BackgroundColor3 = curTheme().dark, TextColor3 = curTheme().g1 }) end)
		b.MouseLeave:Connect(function() tw(b, 0.12, { BackgroundColor3 = Color3.fromRGB(32, 32, 42), TextColor3 = Color3.fromRGB(228, 228, 240) }) end)
		b.MouseButton1Click:Connect(function() onStep(d) refresh() end)
	end
	mkBtn(w - 54, "−", -1)
	mkBtn(w - 28, "+", 1)
	return refresh
end

-- === ВКЛАДКА 1: ГЛАВНАЯ (ВСЕ ИГРОВЫЕ ФУНКЦИИ) ===
local pMain = pages.main

local sBox = Instance.new("Frame", pMain)
sBox.Size, sBox.Position = UDim2.new(1, 0, 0, 56), UDim2.fromOffset(0, 0)
sBox.BackgroundColor3, sBox.BackgroundTransparency, sBox.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.15, 0
Instance.new("UICorner", sBox).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", sBox).Color = Color3.fromRGB(40, 40, 52)

local letBox = Instance.new("TextLabel", sBox)
letBox.Size, letBox.Position = UDim2.fromOffset(44, 40), UDim2.fromOffset(8, 8)
letBox.BackgroundColor3, letBox.BorderSizePixel = Color3.fromRGB(28, 28, 38), 0
letBox.Font, letBox.TextSize = Enum.Font.GothamBold, 17
letBox.Text = "-"
Instance.new("UICorner", letBox).CornerRadius = UDim.new(0, 8)
local letSt = Instance.new("UIStroke", letBox)
letSt.Color, letSt.Thickness = Color3.fromRGB(255, 255, 255), 1.3
addGrad(letSt, "accent", 45, false)
regColor(letBox, "TextColor3", "g1")

local statusBadge = Instance.new("TextLabel", sBox)
statusBadge.Size, statusBadge.Position, statusBadge.BackgroundTransparency = UDim2.new(1, -68, 0, 17), UDim2.fromOffset(60, 6), 1
statusBadge.Font, statusBadge.TextSize, statusBadge.TextXAlignment = Enum.Font.GothamBold, 11, Enum.TextXAlignment.Left
statusBadge.Text = "● Загрузка словаря..."
regColor(statusBadge, "TextColor3", "g1")

local sLbl = Instance.new("TextLabel", sBox)
sLbl.Size, sLbl.Position, sLbl.BackgroundTransparency = UDim2.new(1, -68, 0, 28), UDim2.fromOffset(60, 23), 1
sLbl.Font, sLbl.TextSize, sLbl.TextColor3 = Enum.Font.GothamMedium, 11, Color3.fromRGB(208, 208, 224)
sLbl.LineHeight = 1.18
sLbl.TextXAlignment, sLbl.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
sLbl.Text = "База: 0  |  Решено: 0\nСлово: -"

-- Карточка подсказок (3 кликабельных слова)
local candBox = Instance.new("Frame", pMain)
candBox.Size, candBox.Position = UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 62)
candBox.BackgroundColor3, candBox.BackgroundTransparency, candBox.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.15, 0
Instance.new("UICorner", candBox).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", candBox).Color = Color3.fromRGB(40, 40, 52)

local candTitle = Instance.new("TextLabel", candBox)
candTitle.Size, candTitle.Position, candTitle.BackgroundTransparency = UDim2.new(1, -16, 0, 14), UDim2.fromOffset(10, 4), 1
candTitle.Font, candTitle.TextSize, candTitle.TextColor3 = Enum.Font.GothamBold, 9, Color3.fromRGB(145, 145, 168)
candTitle.TextXAlignment, candTitle.Text = Enum.TextXAlignment.Left, "ПОДСКАЗКИ (КЛИК — ОТПРАВИТЬ)"

local candBtns = {}
local candWords = {}
for i = 1, 3 do
	local cb = Instance.new("TextButton", candBox)
	cb.Size = UDim2.new(1/3, -8, 0, 24)
	cb.Position = UDim2.new((i - 1) / 3, i == 1 and 8 or 4, 0, 20)
	cb.BackgroundColor3, cb.BorderSizePixel, cb.AutoButtonColor = Color3.fromRGB(28, 28, 38), 0, false
	cb.Font, cb.TextSize, cb.TextColor3 = Enum.Font.GothamMedium, 11, Color3.fromRGB(225, 225, 238)
	cb.TextTruncate = Enum.TextTruncate.AtEnd
	cb.Text = "—"
	Instance.new("UICorner", cb).CornerRadius = UDim.new(0, 6)
	Instance.new("UIStroke", cb).Color = Color3.fromRGB(46, 46, 58)
	cb.MouseEnter:Connect(function()
		if candWords[i] then tw(cb, 0.12, { BackgroundColor3 = curTheme().dark, TextColor3 = curTheme().g1 }) end
	end)
	cb.MouseLeave:Connect(function()
		tw(cb, 0.12, { BackgroundColor3 = Color3.fromRGB(28, 28, 38), TextColor3 = Color3.fromRGB(225, 225, 238) })
	end)
	cb.MouseButton1Click:Connect(function()
		local w = candWords[i]
		if w and G.phase == "playing" and G.turn == G.you and Dict.ok then
			submit(w)
			notify("Отправлено: " .. w)
		elseif w and type(setclipboard) == "function" then
			pcall(setclipboard, w)
			notify("Скопировано: " .. w)
		end
	end)
	candBtns[i] = cb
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

local refMin, refMax
refMin = makeStepper(pMain, 0, 194, 143, 32, "Мин", "", function() return Cfg.minL end, function(d)
	Cfg.minL = math.clamp(Cfg.minL + d, 3, 28)
	if Cfg.minL > Cfg.maxL then Cfg.maxL = Cfg.minL if refMax then refMax() end end
	bumpVer() saveConfig()
end)
refMax = makeStepper(pMain, 149, 194, 143, 32, "Макс", "", function() return Cfg.maxL end, function(d)
	Cfg.maxL = math.clamp(Cfg.maxL + d, 3, 28)
	if Cfg.maxL < Cfg.minL then Cfg.minL = Cfg.maxL if refMin then refMin() end end
	bumpVer() saveConfig()
end)

-- Приоритетная буква + оверлей
local pRow = Instance.new("TextButton", pMain)
pRow.Size, pRow.Position, pRow.AutoButtonColor = UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 232), false
pRow.BackgroundColor3, pRow.BackgroundTransparency, pRow.BorderSizePixel, pRow.Text = Color3.fromRGB(20, 20, 28), 0.15, 0, ""
Instance.new("UICorner", pRow).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", pRow).Color = Color3.fromRGB(40, 40, 52)

local pLbl = Instance.new("TextLabel", pRow)
pLbl.Size, pLbl.Position, pLbl.BackgroundTransparency = UDim2.new(1, -76, 1, 0), UDim2.fromOffset(10, 0), 1
pLbl.Font, pLbl.TextSize, pLbl.TextColor3 = Enum.Font.GothamMedium, 12, Color3.fromRGB(240, 240, 248)
pLbl.TextXAlignment = Enum.TextXAlignment.Left

local pOverlay = Instance.new("Frame", f)
pOverlay.Size, pOverlay.Position = UDim2.new(1, -16, 0, 344), UDim2.fromOffset(8, 170)
pOverlay.BackgroundColor3, pOverlay.BorderSizePixel = Color3.fromRGB(16, 16, 22), 0
pOverlay.Visible, pOverlay.ZIndex = false, 30
Instance.new("UICorner", pOverlay).CornerRadius = UDim.new(0, 12)
local poSt = Instance.new("UIStroke", pOverlay)
poSt.Color, poSt.Thickness = Color3.fromRGB(255, 255, 255), 1.3
addGrad(poSt, "accent", 45, false)

local poTitle = Instance.new("TextLabel", pOverlay)
poTitle.Size, poTitle.Position, poTitle.BackgroundTransparency = UDim2.new(1, -44, 0, 28), UDim2.fromOffset(12, 4), 1
poTitle.Font, poTitle.TextSize, poTitle.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(244, 244, 252)
poTitle.TextXAlignment, poTitle.Text, poTitle.ZIndex = Enum.TextXAlignment.Left, "Приоритетная последняя буква", 31

local poClose = Instance.new("TextButton", pOverlay)
poClose.Size, poClose.Position = UDim2.fromOffset(24, 24), UDim2.new(1, -30, 0, 6)
poClose.BackgroundColor3, poClose.BorderSizePixel, poClose.AutoButtonColor = Color3.fromRGB(28, 28, 38), 0, false
poClose.Font, poClose.TextSize, poClose.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(205, 205, 220)
poClose.Text, poClose.ZIndex = "×", 31
Instance.new("UICorner", poClose).CornerRadius = UDim.new(0, 6)
poClose.MouseButton1Click:Connect(function() pOverlay.Visible = false end)

local offBtn = Instance.new("TextButton", pOverlay)
offBtn.Size, offBtn.Position, offBtn.AutoButtonColor = UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 36), false
offBtn.BorderSizePixel, offBtn.ZIndex = 0, 31
offBtn.Font, offBtn.TextSize = Enum.Font.GothamBold, 11
offBtn.Text = "ВЫКЛ (Без приоритета)"
Instance.new("UICorner", offBtn).CornerRadius = UDim.new(0, 7)

local pBtns = { [""] = offBtn }
local pIdx = 1
for i, ch in ipairs(PRIO_LIST) do if ch == Cfg.prio then pIdx = i break end end

local function syncPrioUI()
	local th = curTheme()
	pLbl.Text = "Приоритет буквы: " .. (Cfg.prio == "" and "ВЫКЛ" or ruUp(Cfg.prio))
	for ch, b in pairs(pBtns) do
		local act = (ch == Cfg.prio)
		b.BackgroundColor3 = act and th.g1 or Color3.fromRGB(26, 26, 36)
		b.TextColor3 = act and th.text or Color3.fromRGB(185, 185, 205)
	end
end
table.insert(themeCallbacks, function() syncPrioUI() end)

offBtn.MouseButton1Click:Connect(function()
	Cfg.prio, pIdx = "", 1
	syncPrioUI() bumpVer() saveConfig()
	pOverlay.Visible = false
end)

for i = 2, #PRIO_LIST do
	local ch = PRIO_LIST[i]
	local idx0 = i - 2
	local col, row = idx0 % 6, math.floor(idx0 / 6)
	local b = Instance.new("TextButton", pOverlay)
	b.Size = UDim2.fromOffset(42, 44)
	b.Position = UDim2.fromOffset(10 + col * 47, 72 + row * 52)
	b.AutoButtonColor, b.BorderSizePixel, b.ZIndex = false, 0, 31
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 13, ruUp(ch)
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	pBtns[ch] = b
	b.MouseButton1Click:Connect(function()
		Cfg.prio, pIdx = ch, i
		syncPrioUI() bumpVer() saveConfig()
		pOverlay.Visible = false
	end)
end

local function stepPrio(d)
	pIdx = ((pIdx - 1 + d) % #PRIO_LIST) + 1
	Cfg.prio = PRIO_LIST[pIdx]
	syncPrioUI() bumpVer() saveConfig()
end
for _, info in ipairs({ {x = 238, t = "<", d = -1}, {x = 264, t = ">", d = 1} }) do
	local b = Instance.new("TextButton", pRow)
	b.Size, b.Position, b.AutoButtonColor = UDim2.fromOffset(23, 22), UDim2.fromOffset(info.x, 5), false
	b.BackgroundColor3, b.BorderSizePixel = Color3.fromRGB(32, 32, 42), 0
	b.Font, b.TextSize, b.TextColor3 = Enum.Font.GothamBold, 12, Color3.fromRGB(224, 224, 238)
	b.Text = info.t
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	b.MouseButton1Click:Connect(function() stepPrio(info.d) end)
end
pRow.MouseEnter:Connect(function() tw(pRow, 0.14, { BackgroundColor3 = Color3.fromRGB(28, 28, 38) }) end)
pRow.MouseLeave:Connect(function() tw(pRow, 0.14, { BackgroundColor3 = Color3.fromRGB(20, 20, 28) }) end)
pRow.MouseButton1Click:Connect(function() pOverlay.Visible = not pOverlay.Visible end)

-- Селектор режима (LEGIT / SUPER / RAGE)
local mFrame = Instance.new("Frame", pMain)
mFrame.Size, mFrame.Position = UDim2.new(1, 0, 0, 32), UDim2.fromOffset(0, 270)
mFrame.BackgroundColor3, mFrame.BackgroundTransparency, mFrame.BorderSizePixel = Color3.fromRGB(18, 18, 25), 0.15, 0
Instance.new("UICorner", mFrame).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", mFrame).Color = Color3.fromRGB(40, 40, 52)

local mList = { {id="legit", txt="LEGIT"}, {id="superlegit", txt="SUPER"}, {id="rage", txt="RAGE"} }
local mBtns = {}
local function syncModeUI(fast)
	local th = curTheme()
	local d = fast and 0.01 or 0.2
	for _, info in ipairs(mList) do
		local act = (info.id == Cfg.mode)
		tw(mBtns[info.id], d, {
			BackgroundColor3 = act and th.dark or Color3.fromRGB(20, 20, 28),
			TextColor3 = act and th.g1 or Color3.fromRGB(140, 140, 158)
		})
	end
end
table.insert(themeCallbacks, function(_, d) syncModeUI(d <= 0.02) end)

for idx, info in ipairs(mList) do
	local b = Instance.new("TextButton", mFrame)
	b.Size = UDim2.new(1/3, -4, 1, -6)
	b.Position = UDim2.new((idx - 1) / 3, idx == 1 and 3 or 2, 0, 3)
	b.AutoButtonColor, b.BorderSizePixel = false, 0
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 11, info.txt
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	mBtns[info.id] = b
	b.MouseButton1Click:Connect(function()
		Cfg.mode = info.id
		syncModeUI(false)
		saveConfig()
	end)
end

-- Кнопка мгновенного ответа с градиентом
local actBtn = Instance.new("TextButton", pMain)
actBtn.Size, actBtn.Position, actBtn.AutoButtonColor = UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 308), false
actBtn.BackgroundColor3, actBtn.BorderSizePixel = Color3.fromRGB(255, 255, 255), 0
actBtn.Font, actBtn.TextSize = Enum.Font.GothamBold, 13
actBtn.Text = "⚡ Ответить мгновенно"
Instance.new("UICorner", actBtn).CornerRadius = UDim.new(0, 10)
addGrad(actBtn, "accent", 0, true)
regColor(actBtn, "TextColor3", "text")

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

-- === ВКЛАДКА 2: ВИЗУАЛ (ТОЛЬКО НАСТРОЙКИ ВНЕШНЕГО ВИДА) ===
local pCfg = pages.cfg

local thBox = Instance.new("Frame", pCfg)
thBox.Size, thBox.Position = UDim2.new(1, 0, 0, 172), UDim2.fromOffset(0, 0)
thBox.BackgroundColor3, thBox.BackgroundTransparency, thBox.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.15, 0
Instance.new("UICorner", thBox).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", thBox).Color = Color3.fromRGB(40, 40, 52)

local thTitle = Instance.new("TextLabel", thBox)
thTitle.Size, thTitle.Position, thTitle.BackgroundTransparency = UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 6), 1
thTitle.Font, thTitle.TextSize, thTitle.TextColor3 = Enum.Font.GothamBold, 10, Color3.fromRGB(155, 155, 176)
thTitle.TextXAlignment = Enum.TextXAlignment.Left

local thStrokes = {}
local function syncThemeCards()
	thTitle.Text = "ГРАДИЕНТНАЯ ТЕМА — " .. string.upper(curTheme().name)
	for id, stObj in pairs(thStrokes) do
		local act = (id == Cfg.theme)
		stObj.Thickness = act and 2.2 or 1
		stObj.Color = act and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(52, 52, 66)
		stObj.Transparency = act and 0 or 0.4
	end
end

for idx, id in ipairs(THEME_ORDER) do
	local info = THEMES[id]
	local col = (idx - 1) % 2
	local row = math.floor((idx - 1) / 2)

	local b = Instance.new("TextButton", thBox)
	b.Size = UDim2.fromOffset(132, 30)
	b.Position = UDim2.fromOffset(10 + col * 140, 28 + row * 35)
	b.BackgroundColor3, b.BorderSizePixel, b.AutoButtonColor = Color3.fromRGB(255, 255, 255), 0, false
	b.Font, b.TextSize, b.TextColor3 = Enum.Font.GothamBold, 11, info.text
	b.Text = info.name
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

	local g = Instance.new("UIGradient", b)
	g.Color = ColorSequence.new(info.g1, info.g2)
	g.Rotation = 15

	local stObj = Instance.new("UIStroke", b)
	stObj.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	thStrokes[id] = stObj

	b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundTransparency = 0.12 }) end)
	b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundTransparency = 0 }) end)
	b.MouseButton1Click:Connect(function()
		Cfg.theme = id
		applyTheme(false)
		syncThemeCards()
		saveConfig()
	end)
end

-- Прозрачность и Масштаб
makeStepper(pCfg, 0, 180, 143, 34, "Прозр", "%", function() return Cfg.bgAlpha end, function(d)
	Cfg.bgAlpha = math.clamp(Cfg.bgAlpha + d * 5, 0, 40)
	tw(f, 0.2, { BackgroundTransparency = Cfg.bgAlpha / 100 })
	saveConfig()
end)

makeStepper(pCfg, 149, 180, 143, 34, "Масш", "%", function() return Cfg.uiScale end, function(d)
	Cfg.uiScale = math.clamp(Cfg.uiScale + d * 5, 85, 115)
	tw(uScale, 0.2, { Scale = Cfg.uiScale / 100 })
	saveConfig()
end)

makeToggle(pCfg, 0, 222, nil, 34, "Переливание градиента", Cfg.animGrad, function(on)
	Cfg.animGrad = on
	if not on then
		for _, item in ipairs(animGrads) do
			if item.grad and item.grad.Parent then item.grad.Rotation = item.base end
		end
	end
end)

makeToggle(pCfg, 0, 262, nil, 34, "Свечение и пульсация", Cfg.glow, function(on)
	Cfg.glow = on
	tw(fs, 0.2, { Transparency = on and 0.25 or 0.72 })
	if not on then tw(dotGlow, 0.2, { BackgroundTransparency = 1 }) end
end)

makeToggle(pCfg, 0, 302, nil, 34, "Показывать ввод в поле", Cfg.show, function(on)
	Cfg.show = on
end)

-- === ВКЛАДКА 3: СЛОВАРЬ (БЕЗ ДОБАВЛЕНИЯ СВОИХ СЛОВ) ===
local pDict = pages.dict

local statValLbls = {}
local STAT_DEFS = { { id = "total", title = "В БАЗЕ" }, { id = "learned", title = "ВЫУЧЕНО" }, { id = "bad", title = "В БАНЕ" } }
for idx, info in ipairs(STAT_DEFS) do
	local card = Instance.new("Frame", pDict)
	card.Size = UDim2.new(1/3, -6, 0, 60)
	card.Position = UDim2.new((idx - 1) / 3, idx == 1 and 0 or 4, 0, 0)
	card.BackgroundColor3, card.BackgroundTransparency, card.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.15, 0
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
	Instance.new("UIStroke", card).Color = Color3.fromRGB(40, 40, 52)

	local vl = Instance.new("TextLabel", card)
	vl.Size, vl.Position, vl.BackgroundTransparency = UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 8), 1
	vl.Font, vl.TextSize, vl.Text = Enum.Font.GothamBold, 16, "0"
	regColor(vl, "TextColor3", "g1")
	statValLbls[info.id] = vl

	local tl = Instance.new("TextLabel", card)
	tl.Size, tl.Position, tl.BackgroundTransparency = UDim2.new(1, 0, 0, 16), UDim2.fromOffset(0, 37), 1
	tl.Font, tl.TextSize, tl.TextColor3 = Enum.Font.GothamBold, 9, Color3.fromRGB(145, 145, 166)
	tl.Text = info.title
end

local wordInput = Instance.new("TextBox", pDict)
wordInput.Size, wordInput.Position = UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 70)
wordInput.BackgroundColor3, wordInput.BackgroundTransparency, wordInput.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.12, 0
wordInput.Font, wordInput.TextSize = Enum.Font.GothamMedium, 12
wordInput.TextColor3, wordInput.PlaceholderColor3 = Color3.fromRGB(246, 246, 254), Color3.fromRGB(120, 120, 138)
wordInput.PlaceholderText = "Введи слово для чёрного списка..."
wordInput.Text, wordInput.ClearTextOnFocus = "", false
Instance.new("UICorner", wordInput).CornerRadius = UDim.new(0, 9)
Instance.new("UIStroke", wordInput).Color = Color3.fromRGB(46, 46, 58)

local function makeDictBtn(y, txt, isAccent)
	local b = Instance.new("TextButton", pDict)
	b.Size, b.Position, b.AutoButtonColor = UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, y), false
	b.BorderSizePixel = 0
	b.Font, b.TextSize, b.Text = Enum.Font.GothamBold, 12, txt
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
	if isAccent then
		b.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		addGrad(b, "accent", 0, false)
		regColor(b, "TextColor3", "text")
		b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundTransparency = 0.14 }) end)
		b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundTransparency = 0 }) end)
	else
		b.BackgroundColor3, b.BackgroundTransparency = Color3.fromRGB(24, 24, 34), 0.12
		b.TextColor3 = Color3.fromRGB(224, 224, 238)
		Instance.new("UIStroke", b).Color = Color3.fromRGB(44, 44, 56)
		b.MouseEnter:Connect(function() tw(b, 0.14, { BackgroundColor3 = curTheme().dark, TextColor3 = Color3.fromRGB(255, 255, 255) }) end)
		b.MouseLeave:Connect(function() tw(b, 0.14, { BackgroundColor3 = Color3.fromRGB(24, 24, 34), TextColor3 = Color3.fromRGB(224, 224, 238) }) end)
	end
	return b
end

local banBtn = makeDictBtn(116, "× Добавить в чёрный список", true)
local banLastBtn = makeDictBtn(160, "Забанить последнее слово", false)
local clrBadBtn = makeDictBtn(204, "Очистить чёрный список", false)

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
infoCard.Size, infoCard.Position = UDim2.new(1, 0, 0, 82), UDim2.fromOffset(0, 252)
infoCard.BackgroundColor3, infoCard.BackgroundTransparency, infoCard.BorderSizePixel = Color3.fromRGB(20, 20, 28), 0.25, 0
Instance.new("UICorner", infoCard).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", infoCard).Color = Color3.fromRGB(38, 38, 50)

local hintLbl = Instance.new("TextLabel", infoCard)
hintLbl.Size, hintLbl.Position, hintLbl.BackgroundTransparency = UDim2.new(1, -20, 1, -16), UDim2.fromOffset(10, 8), 1
hintLbl.Font, hintLbl.TextSize, hintLbl.TextColor3 = Enum.Font.GothamMedium, 10, Color3.fromRGB(150, 150, 170)
hintLbl.LineHeight = 1.25
hintLbl.TextWrapped, hintLbl.TextXAlignment, hintLbl.TextYAlignment = true, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
hintLbl.Text = "Самообучение работает автоматически: в getman_learned.txt попадают только слова, принятые сервером во время игры. Отклонённые слова автоматически заносятся в getman_bad.txt."

-- Применение стартовых состояний UI
fs.Transparency = Cfg.glow and 0.25 or 0.72
syncPrioUI()
syncThemeCards()
applyTheme(true)
switchTab("main")

-- Скрытие/показ окна на K
local shown = true
local function toggleVisible()
	shown = not shown
	local baseScale = Cfg.uiScale / 100
	if shown then
		f.Visible = true
		tw(uScale, 0.28, { Scale = baseScale }, Enum.EasingStyle.Back)
	else
		pOverlay.Visible = false
		tw(uScale, 0.18, { Scale = baseScale * 0.86 }, Enum.EasingStyle.Quad)
		task.delay(0.18, function() if not shown and f and f.Parent then f.Visible = false end end)
	end
end
kBadge.MouseButton1Click:Connect(toggleVisible)

bind(UIS.InputBegan, function(i, g)
	if alive() and not g and i.KeyCode == Enum.KeyCode.K then
		toggleVisible()
	end
end)

-- Основной игровой цикл + плавное вращение градиентов
local gradAngle = 0
bind(Run.Heartbeat, function(dt)
	if not alive() then return end

	if Cfg.animGrad and shown and not minimized then
		gradAngle = (gradAngle + dt * 50) % 360
		for _, item in ipairs(animGrads) do
			if item.grad and item.grad.Parent then
				item.grad.Rotation = (item.base + gradAngle) % 360
			end
		end
	end

	if not (Cfg.solve and Dict.ok) or (os.clock() - G.at) > 25 then return end
	if G.phase == "choosing" and G.chr == G.you and G.ch and Cfg.choose then
		local k = tostring(G.tid)..":"..tostring(G.rnd)
		if S.cKey ~= k then
			S.cKey = k
			local c = ruLow(tostring(G.ch[1] or ""))
			if Cfg.prio ~= "" then
				for _, chLet in ipairs(G.ch) do
					if ruLow(tostring(chLet)) == Cfg.prio then c = Cfg.prio break end
				end
			end
			task.delay(rnd(0.7, 1.4), function()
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

-- Цикл обновления интерфейса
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
		if Cfg.glow and Cfg.solve and Dict.ok then
			tw(dotGlow, 0.4, { Size = pulse and UDim2.fromOffset(16, 16) or UDim2.fromOffset(10, 10), BackgroundTransparency = pulse and 0.68 or 0.88 })
		else
			tw(dotGlow, 0.25, { BackgroundTransparency = 1 })
		end

		statValLbls.total.Text = tostring(Dict.total)
		statValLbls.learned.Text = tostring(#Dict.learned)
		statValLbls.bad.Text = tostring(#Dict.badList)

		if Dict.ok and lastVer ~= S.ver then
			lastVer = S.ver
			local cands = (G.let ~= "") and pickCandidates(G.let, 3) or {}
			for i = 1, 3 do
				candWords[i] = cands[i]
				candBtns[i].Text = cands[i] or "—"
			end
		end

		task.wait(0.25)
	end
end)
