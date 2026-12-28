local Test, Equal, Load = ...
local function fixture(lib)
	local s = { pending = true, changed = false, blocked = false, profile = {} }
	local bundles = { a = { value = false }, b = { value = 2 } }
	local picker = lib.NewPresetChooser({
		definitions = {{ id="a", title="A" }, { id="b", title="B" }}, default="a", custom="Custom",
		values = function(id) return bundles[id] end, read = function() return s.changed end,
		pending = function() return s.pending end, available = function() return not s.blocked end,
		open = function() s.opened = true; return true end,
		ready = function(f) return f.profile == s.profile and not s.blocked end,
		commit = function(id) s.pending = false; s.changed = bundles[id].value; return true end,
	})
	local f = {}
	local function button() return { SetScript = function(self, name, cb) self[name] = cb end } end
	picker:BindCards(f, { create = function() local b = button(); b.expand = button(); return b end,
		preview = function(b, d) b.preview = d.title end, layout = function() end })
	picker:Begin(f, s.profile)
	return picker, f, s
end
Test("preset drafts, details and commits are local to the active profile", function()
	local lib = Load()
	local a, f, s = fixture(lib)
	local b, g = fixture(lib)
	Equal(f.cards[2].preview, "B")
	f.cards[2].expand.OnClick()
	Equal(f.expandedPreset, "b"); Equal(f.selected, "a")
	a:Navigate(f, "DOWN")
	Equal(f.selected, "b"); Equal(g.selected, "a"); Equal(a:Match(), "a")
	s.blocked = true
	assert(not a:Apply(f)); s.blocked = false
	assert(a:Apply(f)); Equal(a:Match(), "b"); Equal(b:Match(), "a")
	f.cards[1].OnClick(); assert(a:Dismiss(f)); Equal(a:Match(), "b")
	s.changed = 3
	local id, title = a:Match()
	assert(not id); Equal(title, "Custom")
	s.profile = {}; assert(not a:Apply(f))
end)
Test("preset welcome waits, honors an explicit dismissal and retires stale wakes", function()
	local a, f, s = fixture(Load())
	s.blocked = true; assert(not a:Welcome(f)); assert(not s.opened)
	s.blocked = false; assert(a:Welcome(f) and s.opened)
	s.blocked = true; f.selected = "b"
	assert(not a:Dismiss(f) and f.finishDefault and s.pending)
	s.blocked = false; s.opened = false
	assert(a:Welcome(f) and not s.pending and not s.changed)
	assert(a:Welcome(f) and not s.opened)
end)
