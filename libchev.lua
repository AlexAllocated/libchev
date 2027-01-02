-- SPDX-License-Identifier: MIT
-- Private embedding: every addon receives its own library through its loader
-- namespace. No global registry, Blizzard mutation, hooks, events or saved data.
local _, namespace = ...
local LibChev = { VERSION = "1.17.0", API_VERSION = 1 }
local unpackValues = unpack or table.unpack
local secret = type(issecretvalue) == "function" and issecretvalue or nil
local accessible = type(canaccessvalue) == "function" and canaccessvalue or nil
local accessibleTable = type(canaccesstable) == "function" and canaccesstable or nil
local stackTrace = type(debugstack) == "function" and debugstack or nil

function LibChev.CanAccess(value)
	if accessible then
		local ok, allowed = pcall(accessible, value)
		if not ok or allowed ~= true then
			return false
		end
	end
	if secret then
		local ok, hidden = pcall(secret, value)
		if not ok or hidden ~= false then
			return false
		end
	end
	return true
end

-- WoW moves pending commands into uppercase lookup tables when parsing chat.
-- Inspect both stages without importing lists, calling handlers or scanning _G.
local function HasPendingCommand(env, list, command)
	if not list then return false end
	for key in pairs(list) do
		if LibChev.CanAccess(key) and type(key) == "string" then
			local prefix = "SLASH_" .. key
			local i = 1
			while true do
				local alias = rawget(env, prefix .. i)
				if not LibChev.CanAccess(alias) then return true end
				if type(alias) ~= "string" then break end
				if alias:upper() == command then return true end
				i = i + 1
			end
		end
	end
	return false
end

local function SlashAliasFree(env, command)
	if env.IsSecureCmd and env.IsSecureCmd(command) then return false end
	if env.hash_SlashCmdList and env.hash_SlashCmdList[command] then return false end
	if env.hash_ChatTypeInfoList and env.hash_ChatTypeInfoList[command] then return false end
	if env.hash_EmoteTokenList and env.hash_EmoteTokenList[command] then return false end
	return not HasPendingCommand(env, env.SlashCmdList, command)
		and not HasPendingCommand(env, env.ChatTypeInfo, command)
end

function LibChev.IsSlashAliasAvailable(alias, env)
	if not LibChev.CanAccess(alias) or type(alias) ~= "string" or not alias:match("^/%S+$") then
		return false
	end
	local ok, free = pcall(SlashAliasFree, env or _G, alias:upper())
	return ok and free == true
end

-- No foreign __tostring, recursive dumps, table traversal or secret coercion.
function LibChev.Text(value, fallback)
	if not LibChev.CanAccess(value) then
		return fallback or "<inaccessible>"
	end
	local kind = type(value)
	if kind == "string" then
		return value
	end
	if kind == "number" or kind == "boolean" then
		return tostring(value)
	end
	if kind == "nil" then
		return fallback or "nil"
	end
	return fallback or ("<" .. kind .. ">")
end

-- Translation policies and source keys belong to the embedding addon. The
-- callback receives one plain string; failed/foreign responses retain English.
function LibChev.Translate(policy, text)
	if not LibChev.CanAccess(text) or type(text) ~= "string" then
		return ""
	end
	local translate = policy and policy.translate
	if LibChev.CanAccess(translate) and type(translate) == "function" then
		local ok, translated = pcall(translate, text)
		if ok and LibChev.CanAccess(translated) and type(translated) == "string" then
			return translated
		end
	end
	return text
end

function LibChev.TranslateFormat(policy, format, ...)
	local count, arguments = select("#", ...), {}
	for index = 1, count do
		local value = select(index, ...)
		if not LibChev.CanAccess(value) then
			value = "<inaccessible>"
		elseif type(value) ~= "string" and type(value) ~= "number" then
			value = LibChev.Text(value, "<inaccessible>")
		end
		arguments[index] = value
	end
	local translated = LibChev.Translate(policy, format)
	local ok, text = pcall(string.format, translated, unpackValues(arguments, 1, count))
	if ok then
		return text
	end
	local fallback = LibChev.Text(format, "")
	ok, text = pcall(string.format, fallback, unpackValues(arguments, 1, count))
	return ok and text or fallback
end

function LibChev.Number(value)
	if not LibChev.CanAccess(value) or type(value) ~= "number" then
		return nil
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

-- Only for regions CREATED AND OWNED by the caller. This does not establish
-- ownership or grant permission to modify arbitrary Blizzard frames.
function LibChev.CanMutateOwnedRegion(region)
	if not LibChev.CanAccess(region) then
		return false
	end
	local kind = type(region)
	if kind ~= "table" and kind ~= "userdata" then
		return false
	end
	if kind == "table" and accessibleTable then
		local ok, allowed = pcall(accessibleTable, region)
		if not ok or allowed ~= true then
			return false
		end
	end
	for _, name in ipairs({ "IsForbidden", "IsProtected" }) do
		local read, method = pcall(function()
			return region[name]
		end)
		if not read or not LibChev.CanAccess(method) or type(method) ~= "function" then
			return false
		end
		local ok, result = pcall(method, region)
		if not ok or not LibChev.CanAccess(result) or result ~= false then
			return false
		end
	end
	return true
end

-- Dismissal is narrower than refresh/layout: only callers owning the region
-- may use this for Hide/ClearFocus. Unknown policy still fails closed.
function LibChev.CanDismissOwnedRegion(region, policy)
	local ok, restricted = pcall(policy.restricted)
	if
		not ok
		or not LibChev.CanAccess(restricted)
		or type(restricted) ~= "boolean"
		or not LibChev.CanMutateOwnedRegion(region)
	then
		return false
	end
	local checked, allowed = pcall(policy.canMutate, region)
	return checked and LibChev.CanAccess(allowed) and allowed == true
end

function LibChev.ReadEnvironment(api)
	local environment = {}
	if type(api.GetBuildInfo) == "function" then
		local ok, version, build, _, interface = pcall(api.GetBuildInfo)
		if ok then
			environment.version = LibChev.Text(version, "unknown")
			environment.build = LibChev.Text(build, "unknown")
			environment.interface = LibChev.Text(interface, "unknown")
		end
	end
	if type(api.GetLocale) == "function" then
		local ok, locale = pcall(api.GetLocale)
		if ok then
			environment.locale = LibChev.Text(locale, "unknown")
		end
	end
	return environment
end

local function Limit(value, default, maximum)
	return math.max(1, math.min(maximum, math.floor(LibChev.Number(value) or default)))
end

function LibChev.Category(value, fallback)
	if not LibChev.CanAccess(value) or type(value) ~= "string" then
		return fallback or "DEBUG"
	end
	local normalized = value:sub(1, 64):match("^%s*(.-)%s*$"):upper():gsub("%s+", "_"):gsub("[^%w_%-]", "")
	return normalized ~= "" and normalized or (fallback or "DEBUG")
end

function LibChev.NewLog()
	return { entries = {}, sequence = 0, dropped = 0, chars = 0 }
end

-- Dense, bounded entries intentionally support existing addon filter/view code.
-- Store, limits and entries are PRIVATE owned tables, never foreign API results.
function LibChev.AppendLog(store, text, category, elapsed, limits)
	limits = limits or {}
	local maxLines = Limit(limits.maxLines, 1000, 10000)
	local maxChars = Limit(limits.maxChars, 200000, 2000000)
	local maxEntry = math.min(maxChars, Limit(limits.maxEntry, 4096, 16384))
	text = LibChev.Text(text):sub(1, maxEntry)
	store.sequence = store.sequence + 1
	local entry = {
		text = text,
		category = LibChev.Category(category),
		elapsed = LibChev.Number(elapsed),
		sequence = store.sequence,
	}
	store.entries[#store.entries + 1] = entry
	store.chars = store.chars + #text
	while #store.entries > maxLines or store.chars + math.max(0, #store.entries - 1) > maxChars do
		local removed = table.remove(store.entries, 1)
		store.chars = store.chars - #removed.text
		store.dropped = store.dropped + 1
	end
	return entry
end

function LibChev.FormatEntry(entry)
	local elapsed = LibChev.Number(entry.elapsed)
	local time = elapsed and string.format("%.3f ", elapsed) or ""
	return "["
		.. LibChev.Category(entry.category)
		.. "] ["
		.. time
		.. "#"
		.. LibChev.Text(entry.sequence)
		.. "] "
		.. LibChev.Text(entry.text)
end

function LibChev.NewCounters()
	return { counts = {}, size = 0 }
end

function LibChev.Count(store, reason, maxReasons, maxCount)
	if not LibChev.CanAccess(reason) or type(reason) ~= "string" or #reason > 48 or not reason:match("^[%w_%-]+$") then
		return nil
	end
	if store.counts[reason] == nil then
		if store.size >= Limit(maxReasons, 24, 1000) then
			return nil
		end
		store.size = store.size + 1
	end
	local count = math.min(Limit(maxCount, 99999, 1000000000), (store.counts[reason] or 0) + 1)
	store.counts[reason] = count
	return count
end

function LibChev.CounterSnapshot(store)
	local result = {}
	for reason, count in pairs(store.counts) do
		result[#result + 1] = { reason = reason, count = count }
	end
	table.sort(result, function(a, b)
		return a.reason < b.reason
	end)
	return result
end

function LibChev.NewReport(maxChars)
	local report = { lines = {}, chars = 0, limit = Limit(maxChars, 32768, 2000000), truncated = false }
	function report:Add(label, value)
		if self.truncated then
			return false
		end
		local line = LibChev.Text(label):sub(1, 128) .. "=" .. LibChev.Text(value, "unknown"):sub(1, 4096)
		local remaining = self.limit - self.chars - (#self.lines > 0 and 1 or 0)
		if #line > remaining then
			-- Reserve room for an explicit marker inside the overall bound.
			local marker = "[truncated]"
			line = remaining >= #marker and (line:sub(1, remaining - #marker) .. marker)
				or marker:sub(1, math.max(0, remaining))
			self.truncated = true
		end
		if remaining <= 0 then
			return false
		end
		self.chars = self.chars + #line + (#self.lines > 0 and 1 or 0)
		self.lines[#self.lines + 1] = line
		return not self.truncated
	end
	function report:Text()
		return table.concat(self.lines, "\n")
	end
	return report
end

function LibChev.DiagnosticReport(addon, version, environment)
	local report = LibChev.NewReport()
	report:Add("addon", addon)
	report:Add("version", version)
	report:Add("library", "libchev " .. LibChev.VERSION)
	for _, key in ipairs({ "version", "build", "interface", "locale" }) do
		report:Add("client." .. key, environment[key])
	end
	return report
end

-- An error boundary contains failures, NOT taint. onError belongs to the caller;
-- it is itself isolated and never installed as a global error handler.
function LibChev.GuardCall(callback, onError, ...)
	local args, count = { ... }, select("#", ...)
	return xpcall(function()
		return callback(unpackValues(args, 1, count))
	end, function(err)
		local detail = LibChev.Text(err):sub(1, 1200)
		if stackTrace then
			local ok, stack = pcall(stackTrace, 2, 12, 12)
			if ok then
				detail = detail .. "\n" .. LibChev.Text(stack):sub(1, 4096)
			end
		end
		if onError then
			pcall(onError, detail)
		end
		return detail
	end)
end

-- State helpers accept OWNED tables/keys only. They never inspect Blizzard data.
function LibChev.WeakKeys()
	return setmetatable({}, { __mode = "k" })
end

function LibChev.Advance(owner, key)
	owner[key] = (owner[key] or 0) + 1
	return owner[key]
end

-- Capture multiple independent lifetimes (e.g. request AND loading/enable cycle).
-- A stale callback cannot become valid again when a newer request completes.
function LibChev.Fence(owner, keys, callback)
	local captured = {}
	for index, key in ipairs(keys) do
		captured[index] = { key, owner[key] }
	end
	return function(...)
		for _, pair in ipairs(captured) do
			if owner[pair[1]] ~= pair[2] then
				return
			end
		end
		return callback(...)
	end
end

function LibChev.NewWorkState()
	return { entries = {}, generations = {} }
end

local function WorkKey(workClass, key)
	-- Owned primitive keys only. Preserve full double precision; tostring can
	-- alias adjacent numeric keys on Lua 5.1/5.2.
	assert(type(workClass) == "string" and #workClass > 0, "workClass must be an owned nonempty string")
	local kind = type(key)
	assert(kind == "nil" or kind == "string" or kind == "boolean" or kind == "number", "key must be an owned primitive")
	local keyText
	if kind == "number" then
		assert(LibChev.Number(key), "key must be finite")
		keyText = key == 0 and "0" or string.format("%.17g", key)
	else
		keyText = LibChev.Text(key, "global")
	end
	return #workClass .. ":" .. workClass .. ":" .. kind .. ":" .. keyText
end
LibChev.WorkKey = WorkKey

-- Policy is an owned adapter: getState, enabled, blocked, delay, defaultDelay,
-- invoke. No library code guesses whether a Blizzard operation is safe.
function LibChev.ScheduleWork(policy, workClass, key, callback, delay, reason)
	if type(callback) ~= "function" then
		return false
	end
	local state, workKey = policy.getState(), WorkKey(workClass, key)
	local generation = LibChev.Advance(state.generations, workKey)
	local entry = {
		workClass = workClass,
		key = key,
		callback = callback,
		delaySeconds = delay,
		reason = reason,
		generation = generation,
		delayElapsed = false,
	}
	state.entries[workKey] = entry
	local function run()
		if policy.getState() ~= state or state.entries[workKey] ~= entry then
			return
		end
		-- Only the injected timer can make delayed work due. Restriction-release
		-- flushes must not consume a still-pending debounce/settling timer.
		entry.delayElapsed = true
		if not policy.enabled() or policy.blocked(workClass) then
			return
		end
		state.entries[workKey], state.generations[workKey] = nil, nil
		policy.invoke(workClass, key, reason, callback)
	end
	local seconds = math.max(0, LibChev.Number(delay) or (policy.defaultDelay and policy.defaultDelay(workClass)) or 0)
	if seconds == 0 or not policy.delay then
		run()
	else
		policy.delay(seconds, run)
	end
	return true
end

function LibChev.RunOrDeferWork(policy, workClass, key, callback, delay, reason)
	if type(callback) ~= "function" then
		return false
	end
	if (not policy.enabled() and not policy.allowImmediateWhenDisabled) or policy.blocked(workClass) then
		LibChev.ScheduleWork(policy, workClass, key, callback, delay, reason)
		return false
	end
	local state, workKey = policy.getState(), WorkKey(workClass, key)
	state.entries[workKey], state.generations[workKey] = nil, nil
	policy.invoke(workClass, key, reason, callback)
	return true
end

function LibChev.FlushWork(policy, reason)
	local state = policy.getState()
	if not policy.enabled() then
		return false
	end
	local pending = {}
	for key, entry in pairs(state.entries) do
		pending[#pending + 1] = { key, entry }
	end
	for _, pair in ipairs(pending) do
		if policy.getState() ~= state or not policy.enabled() then
			break
		end
		local key, entry = pair[1], pair[2]
		if state.entries[key] == entry and entry.delayElapsed then
			LibChev.ScheduleWork(policy, entry.workClass, entry.key, entry.callback, 0, reason or entry.reason)
		end
	end
	return true
end

function LibChev.AssertEqual(actual, expected, message)
	if actual ~= expected then
		error(
			(message or "values differ") .. ": expected " .. LibChev.Text(expected) .. ", got " .. LibChev.Text(actual),
			2
		)
	end
end

-- Cases are private {name, run} records. Fixtures/mocks are supplied by each
-- addon; this runner never snapshots or patches globals or live addon state.
-- Teardown runs even after setup/body failure. Registration is snapshotted.
function LibChev.NewTestRun(cases, options)
	local settings = {}
	for key, value in pairs(options or {}) do
		settings[key] = value
	end
	local pending, result =
		{}, { total = 0, passed = 0, failed = 0, skipped = 0, completed = 0, failures = {}, status = "running" }
	local snapshot = {}
	for index, registered in ipairs(cases) do
		local case = {}
		for key, value in pairs(registered) do
			case[key] = value
		end
		case.run = case.run or case.fn
		snapshot[index] = case
	end
	for _, case in ipairs(snapshot) do
		if not settings.include or settings.include(case) then
			pending[#pending + 1] = case
		else
			result.skipped = result.skipped + 1
		end
	end
	result.total = #pending
	local runner = { result = result }
	local index, stepping = 0, false
	function runner:Step()
		if stepping or result.status ~= "running" then
			return false, result
		end
		if index == #pending then
			result.status = "complete"
			return false, result
		end
		stepping = true
		index = index + 1
		local case = pending[settings.reverse and (#pending - index + 1) or index]
		local fixture
		local ok, err = LibChev.GuardCall(function()
			if settings.setup then
				fixture = settings.setup(case)
			end
			if settings.run then
				settings.run(case.run, fixture)
			else
				case.run(fixture)
			end
		end)
		if settings.teardown then
			local clean, cleanupError = LibChev.GuardCall(settings.teardown, nil, fixture, case)
			if not clean then
				err = ok and cleanupError or (err .. "\nTeardown: " .. cleanupError)
				ok = false
			end
		end
		if ok then
			result.passed = result.passed + 1
		else
			result.failed = result.failed + 1
			local failure = { name = LibChev.Text(case.name), error = err }
			result.failures[#result.failures + 1] = failure
			if settings.onFailure then
				pcall(settings.onFailure, failure)
			end
		end
		result.completed = result.completed + 1
		stepping = false
		if index == #pending and result.status == "running" then
			result.status = "complete"
		end
		return true, result
	end
	function runner:Cancel()
		if result.status ~= "running" then
			return false
		end
		result.status = "cancelled"
		result.cancelled = result.total - index
		return true
	end
	return runner
end

function LibChev.RunTests(cases, options)
	local runner = LibChev.NewTestRun(cases, options)
	while runner:Step() do
	end
	local result = runner.result
	return result
end

function LibChev.TestSummary(result, policy)
	return LibChev.TranslateFormat(
		policy,
		"Test summary: %d passed, %d failed (%d total).",
		result.passed,
		result.failed,
		result.total
	)
end

-- The consumer owns all configuration, link registration and UI policies.
-- Only a primitive link string crosses into this controller from the client.
function LibChev.NewWelcomeController(policy)
	local controller = {}
	local destinations = {
		{ key = "curseforge", label = "CurseForge", url = policy.curseforgeURL },
		{ key = "github", label = "GitHub", url = policy.githubURL },
	}
	local function PlainText(value, fallback)
		return (LibChev.Text(value, fallback):gsub("|", "||"))
	end
	function controller:HandleLink(link)
		if not LibChev.CanAccess(link) or type(link) ~= "string" then
			return false
		end
		for _, destination in ipairs(destinations) do
			if link == policy.linkType .. ":" .. destination.key then
				local ui = policy.ui
				local ok, shown = pcall(LibChev.OpenReportWindow, self, destination.url, {
					parent = ui.parent,
					createFrame = ui.createFrame,
					restricted = ui.restricted,
					canMutate = ui.canMutate,
					title = LibChev.TranslateFormat(policy, "%s Feedback", policy.addonName),
					translate = policy.translate,
					copyLink = true,
				})
				if not ok or shown ~= true then
					pcall(policy.print, LibChev.TranslateFormat(policy, "Feedback: %s", destination.url))
				end
				return true
			end
		end
		return false
	end
	function controller:Announce()
		if self.announced then
			return false
		end
		if not self.linksRegistered then
			local ok, registered = pcall(policy.registerLink, policy.linkType, function(link)
				self:HandleLink(link)
				-- The public link dispatcher treats nil as handled. No foreign
				-- linkData/context tables or global response constants are needed.
			end)
			self.linksRegistered = ok and registered == true
		end
		local labels = {}
		for index, destination in ipairs(destinations) do
			labels[index] = self.linksRegistered
					and ("|cff71d5ff|H" .. policy.linkType .. ":" .. destination.key .. "|h[" .. destination.label .. "]|h|r")
				or (destination.label .. " (" .. destination.url .. ")")
		end
		local ok, version = pcall(policy.getVersion)
		version = ok and PlainText(version, LibChev.Translate(policy, "unknown"))
			or LibChev.Translate(policy, "unknown")
		if version == "" then
			version = LibChev.Translate(policy, "unknown")
		end
		local message = LibChev.TranslateFormat(
			policy,
			"v%s loaded! Now supports %s. Type %s for settings. If you run into any issues, please leave feedback on %s or %s.",
			version,
			policy.clients,
			policy.command,
			labels[1],
			labels[2]
		)
		local printed = pcall(policy.print, message)
		self.announced = printed
		return printed
	end
	return controller
end

-- Chat tips use the consumer's own catalog, account store and chat destination.
-- Keep all mutable state on the calling instance, including for inherited test fixtures.
local Tips = {}

function LibChev.UseTips(owner, policy)
	assert(type(policy.icon) == "string" and policy.icon ~= "", "Tip icon required")
	for _, key in ipairs({ "catalog", "label", "store", "post", "active", "startup", "schedule" }) do
		assert(type(policy[key]) == "function", "Missing tip adapter: " .. key)
	end
	if policy.actions then
		assert(policy.linkType:match("^[a-z_]+$") and #policy.linkType <= 30, "Invalid tip link type")
		assert(type(policy.canOpen) == "function", "Tip navigation requires an availability check")
	end
	owner.tipPolicy = policy
	owner.GetHintCatalog = policy.catalog
	for name, method in pairs(Tips) do owner[name] = method end
end

local function TipCapabilities(owner)
	local read = owner.tipPolicy.capabilities
	local caps = read and read(owner)
	return type(caps) == "table" and caps or {}
end

local function TipAction(owner, id)
	local p = owner.tipPolicy
	if not p.actions or not LibChev.CanAccess(id) or (p.canAccess and not p.canAccess(owner, id)) then return end
	if type(id) == "string" and #id <= 32 and id:match("^[a-z_]+$") then return p.actions[id] end
end

function Tips:GetHintActionInfo(id)
	local action = TipAction(self, id)
	if not action or (action.feature and TipCapabilities(self)[action.feature] ~= true) then return nil end
	local tooltip = self.tipPolicy.tooltip
	return { id = id, label = action.label(self), tooltip = tooltip and tooltip(self) }
end

function Tips:ParseHintActionLink(link)
	local p = self.tipPolicy
	if not p.actions or not LibChev.CanAccess(link) or (p.canAccess and not p.canAccess(self, link))
		or type(link) ~= "string" or #link > 64 then return nil end
	local id = link:match("^" .. p.linkType .. ":([a-z_]+)$")
	return TipAction(self, id) and id or nil
end

function Tips:HandleHintActionLink(id)
	local p = self.tipPolicy
	local action = TipAction(self, id)
	if not action or not self:GetHintActionInfo(id) or not p.active(self) or not p.canOpen(self) then return false end
	local ok, opened = pcall(action.run, self)
	if not ok and p.onError then p.onError(self, opened) end
	return ok and opened ~= false
end

function Tips:FormatHint(text, label)
	local p = self.tipPolicy
	return "|T" .. p.icon .. ":14:14:0:0|t |cffffd100" .. (label or p.label(self)) .. "|r |cfffff2cc" .. text .. "|r"
end

function Tips:FormatHintEntry(hint)
	local text = self:FormatHint(hint.text)
	for _, id in ipairs(hint.actions or {}) do
		local action = self:GetHintActionInfo(id)
		if action then
			text = text .. " |cffffd100|H" .. self.tipPolicy.linkType .. ":" .. action.id .. "|h[" .. action.label .. "]|h|r"
		end
	end
	return text
end

function Tips:ShowHint()
	local p = self.tipPolicy
	if not p.active(self) then return false end
	local global = p.store(self)
	if type(global) ~= "table" then return false end
	local capabilities = TipCapabilities(self)
	local previous = type(global.hintPool) == "table" and global.hintPool or {}
	local seenBefore = type(previous.seen) == "table" and previous.seen or {}
	local seen, eligible, remaining = {}, {}, {}
	local last
	for _, hint in ipairs(self:GetHintCatalog()) do
		-- Iterate our bounded catalog, not potentially corrupt saved data.
		if seenBefore[hint.id] == true then
			seen[hint.id] = true
		end
		if previous.last == hint.id then
			last = hint.id
		end
		if (not hint.feature or capabilities[hint.feature] == true) and (not hint.menu or capabilities.menu == true) then
			eligible[#eligible + 1] = hint
			if not seen[hint.id] then
				remaining[#remaining + 1] = hint
			end
		end
	end
	if #eligible == 0 then
		return false
	end
	if #remaining == 0 then
		seen = {}
		for _, hint in ipairs(eligible) do
			-- Avoid the same tip on both sides of a refill. The previous tip
			-- remains unseen and can be drawn later in this new cycle.
			if #eligible == 1 or hint.id ~= last then
				remaining[#remaining + 1] = hint
			end
		end
	end
	local index
	if p.random then index = LibChev.Number(p.random(self, #remaining)) else index = math.random(#remaining) end
	if not index or index % 1 ~= 0 or index < 1 or index > #remaining then
		index = 1
	end
	local hint = remaining[index]
	if not p.post(self, self:FormatHintEntry(hint)) then
		return false
	end
	-- Drawing uniformly from unseen IDs is a shuffled hat, without storing a
	-- second order list. Only successfully printed tips consume a draw.
	seen[hint.id] = true
	global.hintPool = { seen = seen, last = hint.id }
	return true
end

function Tips:ScheduleStartupHint()
	local p = self.tipPolicy
	if rawget(self, "startupHintState") or not p.active(self) or not p.startup(self) then return false end
	local state = { attempts = 0 }
	self.startupHintState = state
	local function PrintWhenReady()
		if rawget(self, "startupHintState") ~= state or state.shown or not p.active(self) or not p.startup(self) then return end
		state.attempts = state.attempts + 1
		state.shown = self:ShowHint()
		if not state.shown and state.attempts < 3 then p.schedule(self, state, PrintWhenReady, 2) end
	end
	local queued = p.schedule(self, state, PrintWhenReady, 0)
	if not queued then self.startupHintState = nil end
	return queued
end

-- Each addon supplies its own account store, release content, restrictions and skin.
-- Installing the manager creates no frames and registers no global events.
local PatchNotes = {}

function LibChev.UsePatchNotes(owner, policy)
	assert(policy.discordURL == nil or (type(policy.discordURL) == "string"
		and policy.discordURL:match("^https://discord%.gg/[%w%-]+$")), "Invalid Discord invite")
	owner.patchNotesPolicy = policy
	for name, method in pairs(PatchNotes) do owner[name] = method end
end

local function noteNumber(value)
	if not LibChev.CanAccess(value) then return nil end
	if type(value) == "string" then value = tonumber(value) end
	return LibChev.Number(value)
end

function PatchNotes:OpenDiscordSupport()
	local policy = self.patchNotesPolicy
	if not policy.discordURL or not policy.canOpenDiscord(self) then return false end
	local ok, shown = pcall(self.RenderDiscordSupportLink, self, policy.discordURL)
	if not ok or shown ~= true then
		policy.discordFallback(self, policy.discordURL)
		return false
	end
	return true
end

-- Both skins draw their own button; the click always uses its owner's invite.
function PatchNotes:CreatePatchNotesDiscordButton(createButton, afterOpen)
	if not self.patchNotesPolicy.discordURL then return nil end
	return createButton(function()
		if self:OpenDiscordSupport() and afterOpen then afterOpen() end
	end)
end

-- The poster lives in the host's scroll content. Read only the opening
-- composition. Never start a clock, play sound or draw the subtitle track.
function PatchNotes:CreateReleaseFilmPoster(parent, width, media, playIcon, launch, button)
	local film = (self.LibChev or LibChev).releaseFilm
	if not film then return end
	local atlas = film.atlas or {}
	local rect = atlas.poster
	if not rect and film.scene then
		film.scene(function(key, x, y, w, h)
			if not rect and w and h and w >= 960 and h >= 540 then rect = atlas[key] end
		end, function() end, 0)
	end
	button = button or CreateFrame("Button", nil, parent)
	local picture = button:CreateTexture(nil, "BACKGROUND")
	picture:SetAllPoints()
	if rect then
		local x, y, w, h = unpackValues(rect)
		picture:SetTexture(media .. "ReleaseFilm\\Art.tga")
		picture:SetTexCoord(x / film.width, (x+w) / film.width, y / film.height, (y+h) / film.height)
	else
		picture:SetColorTexture(.08, .06, .1, 1)
	end
	local shade = button:CreateTexture(nil, "BORDER")
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 1)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	icon:SetTexture(playIcon or LibChev.videoChrome)
	if not playIcon then LibChev.BindVideoColor(icon, "accent") end
	local size
	local function state(scale, darkness, pressed)
		if not playIcon then
			local left = pressed and 72 or 0
			icon:SetTexCoord(left / 256, (left+68) / 256, 186 / 256, 254 / 256)
		end
		icon:SetSize(size * scale, size * scale)
		shade:SetAlpha(darkness)
	end
	local function normal() state(1, .12) end
	local function hover() state(1.08, .03) end
	button:SetScript("OnEnter", hover)
	button:SetScript("OnLeave", normal)
	button:SetScript("OnMouseDown", function() state(.94, .2, true) end)
	button:SetScript("OnMouseUp", function(self) if self:IsMouseOver() then hover() else normal() end end)
	button:SetScript("OnHide", normal)
	if launch then button:SetScript("OnClick", launch) end
	function button:FitFilmPoster(w)
		local h = math.floor(w * 9 / 16 + .5)
		self:SetSize(w, h)
		size = math.min(92, h * .26)
		normal()
		return h
	end
	button:FitFilmPoster(width)
	if film.duration then
		local badge = button:CreateTexture(nil, "ARTWORK")
		badge:SetSize(52, 23)
		badge:SetPoint("BOTTOMRIGHT", -7, 7)
		badge:SetColorTexture(.03, .02, .04, .86)
		local time = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		time:SetPoint("CENTER", badge, "CENTER")
		time:SetText(string.format("%d:%02d", math.floor(film.duration / 60), math.floor(film.duration % 60)))
	end
	return button
end

function PatchNotes:GetReleaseNotesSeries(version)
	local text = LibChev.Text(version, ""):match("^%s*(.-)%s*$")
	local major, minor, patch, suffix = text:match("^(%d+)%.(%d+)%.(%d+)(.*)$")
	if not major or (suffix ~= "" and not suffix:match("^%-alpha%.%d+$") and not suffix:match("^%-beta%.%d+$")) then
		return nil
	end
	major, minor, patch = noteNumber(major), noteNumber(minor), noteNumber(patch)
	if not major or not minor or not patch then
		return nil
	end
	return major, minor, patch, suffix
end

function PatchNotes:ShouldShowReleaseNotes(version, announcementID)
	if self.patchNotesPolicy.setupPending and self.patchNotesPolicy.setupPending(self) then return false end
	local global = self.patchNotesPolicy.account(self)
	if type(global) ~= "table" then
		return false
	end
	local major, minor = self:GetReleaseNotesSeries(version)
	if not major then
		return false
	end
	if announcementID then
		return not (global.seenLoginAnnouncements and global.seenLoginAnnouncements[announcementID])
	end
	if rawget(self, "loginPromoPresented") or self.patchNotesPolicy.automatic(self) == false then return false end
	local seenMajor, seenMinor = self:GetReleaseNotesSeries(global.releaseNotesSeenVersion)
	return not seenMajor or major > seenMajor or (major == seenMajor and minor > seenMinor)
end

function PatchNotes:GetCurrentReleaseNotes()
	local version = self:GetAddonVersion()
	local notes = self.patchNotesPolicy.current(self)
	local translated = self.releaseNotesByLocale and self.releaseNotesByLocale[self.patchNotesPolicy.locale(self)]
	if translated and notes and translated.version == notes.version then notes = translated end
	-- Silent patches keep the latest published guide available without inventing
	-- a new history entry or relabeling older notes as the current patch.
	if type(notes) == "table" and notes.version == version and notes.welcome == ""
		and type(notes.sections) == "table" and #notes.sections == 0 then
		local locale = self.patchNotesPolicy.locale(self) or "enUS"
		for _, entry in ipairs(rawget(self, "releaseNotesHistory") or {}) do
			local archived = type(entry.locales) == "table" and (entry.locales[locale] or entry.locales.enUS)
			if type(archived) == "table" and archived.version == entry.version
				and self:GetReleaseNotesSeries(entry.version) and type(archived.welcome) == "string"
				and archived.welcome ~= "" and type(archived.sections) == "table" and #archived.sections > 0 then
				return archived, entry.version
			end
		end
	end
	if
		not self:GetReleaseNotesSeries(version)
		or type(notes) ~= "table"
		or notes.version ~= version
		or type(notes.welcome) ~= "string"
		or notes.welcome == ""
		or type(notes.sections) ~= "table"
		or #notes.sections == 0
	then
		return nil
	end
	return notes, version
end

function PatchNotes:GetReleaseNotesCatalog(notes, version)
	local dates = rawget(self, "releaseNotesDates") or {}
	local entries = { { notes = notes, version = version, date = dates[version] } }
	local locale = self.patchNotesPolicy.locale(self) or "enUS"
	if locale == "enGB" then locale = "enUS" end
	local seen = { [version] = true }
	for _, entry in ipairs(rawget(self, "releaseNotesHistory") or {}) do
		local archived = type(entry.locales) == "table" and (entry.locales[locale] or entry.locales.enUS)
		if type(archived) == "table" and self:GetReleaseNotesSeries(entry.version)
			and not seen[entry.version] and archived.version == entry.version then
			entries[#entries + 1] = {
				notes = archived, version = entry.version, date = entry.date,
				englishOnly = locale ~= "enUS" and not entry.locales[locale],
			}
			seen[entry.version] = true
		end
	end
	-- Navigate by major/minor series. Within a page, read the original feature
	-- release first, followed by each patch in version order.
	table.sort(entries, function(a, b)
		local am, an, ap, as = self:GetReleaseNotesSeries(a.version)
		local bm, bn, bp, bs = self:GetReleaseNotesSeries(b.version)
		if am ~= bm then return am > bm end
		if an ~= bn then return an > bn end
		if ap ~= bp then return ap > bp end
		local function Stage(suffix)
			if suffix == "" then return 3, 0 end
			return suffix:find("beta", 1, true) and 2 or 1, tonumber(suffix:match("%d+$")) or 0
		end
		local ar, av = Stage(as)
		local br, bv = Stage(bs)
		return ar > br or (ar == br and av > bv)
	end)
	local pages, bySeries = {}, {}
	for _, entry in ipairs(entries) do
		local major, minor = self:GetReleaseNotesSeries(entry.version)
		local key = major .. "." .. minor
		local page = bySeries[key]
		if not page then
			page = { version = entry.version, releases = {} }
			bySeries[key], pages[#pages + 1] = page, page
		end
		table.insert(page.releases, 1, entry)
	end
	for _, page in ipairs(pages) do
		local first = page.releases[1]
		page.notes, page.date, page.englishOnly = first.notes, first.date, first.englishOnly
		page.displayVersion = first.version == page.version and page.version
			or first.version .. " - " .. page.version
	end
	return pages
end

function PatchNotes:ShowReleaseNotesPage(index, history)
	local browser = rawget(self, "releaseNotesBrowser")
	index = noteNumber(index)
	if not browser or not index or index ~= math.floor(index) or not browser.entries[index]
		or not self:CanPresentReleaseNotes() then return false end
	local oldIndex, oldHistory = browser.index, browser.history
	browser.index, browser.history = index, history == true
	local entry = browser.entries[index]
	local ok, shown = pcall(self.RenderReleaseNotesWindow, self, entry.notes, entry.version, false)
	if not ok or shown ~= true then
		browser.index, browser.history = oldIndex, oldHistory
		return false
	end
	-- Browsing history never acknowledges an upgrade or changes startup state.
	return true
end

function PatchNotes:CreateReleaseNotesWakeFrame()
	-- No foreign parent or hooks. The short-lived listener also works while
	-- runtime announcements are disabled or UIParent is temporarily hidden.
	return CreateFrame("Frame")
end

function PatchNotes:StopReleaseNotesWakeup()
	self.pendingReleaseNotes = nil
	local frame = rawget(self, "releaseNotesWakeFrame")
	if frame and LibChev.CanMutateOwnedRegion(frame) then
		frame:SetScript("OnUpdate", nil)
		frame:UnregisterAllEvents()
	end
end

function PatchNotes:PresentReleaseNotes(notes, version, automatic, preview)
	if not notes or not self:CanPresentReleaseNotes() then
		if not automatic then
			self.patchNotesPolicy.warning(self, "restricted")
		end
		return false
	end
	local global = self.patchNotesPolicy.account(self)
	local seenMajor, seenMinor = self:GetReleaseNotesSeries(global and global.releaseNotesSeenVersion)
	local previousBrowser = rawget(self, "releaseNotesBrowser")
	self.releaseNotesBrowser = nil
	if not notes.announcement then
		self.releaseNotesBrowser = { entries = self:GetReleaseNotesCatalog(notes, version), index = 1, history = false }
	end
	-- Contain a partial installation or a failed UI build without breaking login.
	-- The renderer guards native access itself; pcall is not a taint barrier.
	local entry = self.releaseNotesBrowser and self.releaseNotesBrowser.entries[1]
	local ok, shown = pcall(self.RenderReleaseNotesWindow, self, entry and entry.notes or notes,
		entry and entry.version or version, seenMajor == nil)
	if not ok or shown ~= true then
		self.releaseNotesBrowser = previousBrowser
		if not automatic then
			self.patchNotesPolicy.warning(self, "render")
		end
		return false
	end
	local major, minor = self:GetReleaseNotesSeries(version)
	if not preview and global and notes.announcementID then
		global.seenLoginAnnouncements = global.seenLoginAnnouncements or {}
		global.seenLoginAnnouncements[notes.announcementID] = true
		self.loginPromoPresented = true
	elseif not preview and global and major and (not seenMajor or major > seenMajor or (major == seenMajor and minor >= seenMinor)) then
		-- Record only a successfully visible window; never lower the remembered
		-- release series on a downgrade, or repeat for another character/profile.
		global.releaseNotesSeenVersion = version
	end
	self.releaseNotesAutomatic = automatic == true
	if not preview then self:StopReleaseNotesWakeup() end
	if self.patchNotesPolicy.onPresented then self.patchNotesPolicy.onPresented(self, notes, automatic) end
	return true
end

function PatchNotes:OpenReleaseNotes(automatic)
	local notes, version
	if automatic then notes, version = self:GetLoginReleaseContent()
	else notes, version = self:GetCurrentReleaseNotes() end
	return self:PresentReleaseNotes(notes, version, automatic, false)
end

function PatchNotes:TryPendingReleaseNotes()
	local pending = rawget(self, "pendingReleaseNotes")
	if not pending then
		return false
	end
	local notes, version = self:GetLoginReleaseContent()
	local samePromo = notes and notes.announcementID and notes.announcementID == pending.announcementID
	if self.isLoggingOut or not notes or (version ~= pending.version and not samePromo)
		or not self:ShouldShowReleaseNotes(version, notes.announcementID) then
		self:StopReleaseNotesWakeup()
		return false
	end
	if not self:CanPresentReleaseNotes() then
		return false
	end
	-- Poll only for presentation eligibility, not failed render attempts. A
	-- failed build may retry on a release event or an explicit user request.
	local frame = rawget(self, "releaseNotesWakeFrame")
	if frame and LibChev.CanMutateOwnedRegion(frame) then
		frame:SetScript("OnUpdate", nil)
	end
	return self:OpenReleaseNotes(true)
end

function PatchNotes:InitializeReleaseNotes()
	local notes, version = self:GetLoginReleaseContent()
	if not self.hasLoggedIn or not notes or not self:ShouldShowReleaseNotes(version, notes.announcementID) then
		self:StopReleaseNotesWakeup()
		return false
	end
	local frame = rawget(self, "releaseNotesWakeFrame")
	if not frame then
		frame = self:CreateReleaseNotesWakeFrame()
		self.releaseNotesWakeFrame = frame
	end
	if not LibChev.CanMutateOwnedRegion(frame) then
		return false
	end
	local pending = { version = version, announcementID = notes.announcementID, elapsed = 0 }
	self.pendingReleaseNotes = pending
	frame:SetScript("OnEvent", function()
		self:TryPendingReleaseNotes()
	end)
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED" }) do
		pcall(frame.RegisterEvent, frame, event)
	end
	frame:SetScript("OnUpdate", function(_, elapsed)
		if rawget(self, "pendingReleaseNotes") ~= pending then
			return
		end
		pending.elapsed = pending.elapsed + math.max(0, noteNumber(elapsed) or 0)
		if pending.elapsed >= 0.5 then
			pending.elapsed = 0
			self:TryPendingReleaseNotes()
		end
	end)
	return self:TryPendingReleaseNotes()
end

if type(namespace) == "table" then
	namespace.LibChev = LibChev
end
return LibChev
