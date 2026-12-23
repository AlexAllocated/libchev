local Test, Equal, Load = ...
local function Fixture(lib, name)
	local owner = { account = {}, pending = {}, printed = {}, enabled = true }
	local catalog = { {id = "a", text = "One"}, {id = "b", text = "Two"}, {id = "c", text = "Three", feature = "third"} }
	lib.UseTips(owner, {
		icon = name, label = function() return "Tip:" end, catalog = function() return catalog end,
		active = function(self) return not self.offline end,
		startup = function(self) return self.enabled end,
		store = function(self) return self.account end,
		capabilities = function(self) return self.caps end,
		post = function(self, message)
			if self.busy then return false end
			self.printed[#self.printed+1] = message
			return true
		end,
		random = function(self, n) return self.chooseLast and n or 1 end,
		schedule = function(self, state, callback, delay)
			if self.noTimer then return false end
			self.pending[#self.pending+1] = {run = callback, delay = delay, state = state}
			return true
		end,
	})
	return owner
end

Test("local tip decks keep separate icons, histories and eligibility", function()
	local lib = Load()
	local a, b = Fixture(lib, "Bar"), Fixture(lib, "Scroll")
	assert(a:ShowHint() and a:ShowHint())
	Equal(a.account.hintPool.last, "b")
	assert(not b.account.hintPool and b:ShowHint())
	Equal(b.account.hintPool.last, "a")
	Equal(a.printed[1], "|TBar:14:14:0:0|t |cffffd100Tip:|r |cfffff2ccOne|r")
	Equal(b.printed[1], "|TScroll:14:14:0:0|t |cffffd100Tip:|r |cfffff2ccOne|r")
	a.caps = {third = true}
	assert(a:ShowHint())
	Equal(a.account.hintPool.last, "c")
	a.chooseLast = true
	assert(a:ShowHint())
	Equal(a.account.hintPool.last, "b")
	assert(not a:HandleHintActionLink("open") and not a:ParseHintActionLink("unknown:open"))
end)

Test("startup tips retry only failed posts, respect opt-out and keep manual draws", function()
	local a = Fixture(Load(), "Icon")
	a.noTimer = true
	assert(not a:ScheduleStartupHint() and not a.startupHintState)
	a.noTimer, a.busy = false, true
	assert(a:ScheduleStartupHint() and not a:ScheduleStartupHint())
	Equal(a.pending[1].delay, 0)
	for n = 1, 3 do
		Equal(a.pending[n].state, a.startupHintState)
		a.pending[n].run()
	end
	Equal(#a.pending, 3)
	Equal(a.pending[3].delay, 2)
	assert(not a.account.hintPool)
	local b = Fixture(Load(), "OtherIcon")
	assert(b:ScheduleStartupHint())
	b.enabled = false
	b.pending[1].run()
	assert(not b.account.hintPool and b:ShowHint())
	Equal(#b.printed, 1)
end)
