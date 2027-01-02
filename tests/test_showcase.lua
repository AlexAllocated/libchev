local Test, Equal, Load = ...
local function fixture(lib, id)
	local state = {}
	local function noop() end
	local function region()
		return {
			IsForbidden = function() return false end,
			IsProtected = function() return state.protected == true end,
			IsVisible = function() return not state.hidden end,
			SetScript = function(self, name, fn) self[name] = fn end,
			SetFocus = function(self) self.focused = true end,
			ClearFocus = function(self) self.focused = false end,
			HighlightText = function(self) self.selected = self.text end,
			SetText = function(self, text) self.text = text end,
			SetShown = function(self, value) self.shown = value end,
			SetPoint = function(self, _, _, _, x, y) self.x, self.y = x, -y end,
			SetSize = function(self, w, h) self.width, self.height = w, h end,
			ClearAllPoints = noop, SetTexture = noop, SetTexCoord = noop, SetJustifyH = noop, SetAutoFocus = noop,
		}
	end
	local card = lib.CreateAddonShowcase({ CreateTexture = region }, {
		id = id, link = region(), icon = "local", loaded = "Loaded", subtitle = "About", hint = "Select",
		features = { {"a","one"}, {"b","two"}, {"c","three"} },
		label = function(_, text) local t = region(); t:SetText(text); return t end,
		isLoaded = function(key) state.query = key; if state.failed then error("unavailable") end; return state.loaded end,
		canEdit = function() return not state.blocked end,
	})
	return card, state
end

Test("addon showcases are isolated and accept only fixed project links", function()
	local lib = Load()
	local a, b = fixture(lib, "QuestTogether"), fixture(Load(), "chocolatebars")
	Equal(a.title.text, "QuestTogether")
	Equal(b.title.text, "ChocolateBars")
	Equal(a.link.text, "https://www.curseforge.com/wow/addons/questtogether")
	Equal(b.link.text, "https://www.curseforge.com/wow/addons/chocolatebars")
	assert(not pcall(lib.AddonURL, "https://example.org"))
	assert(a:SelectLink() and a.link.selected == a.link.text and not b.link.focused)
	local saved = a.link.text
	a.link.text = "pasted"
	a.link:OnTextChanged(true)
	Equal(a.link.text, saved)
	a.link:OnEscapePressed()
	assert(not a.link.focused)
end)
Test("showcase refresh is passive and tolerates unreadable or missing addon status", function()
	local secret = {}
	local card, s = fixture(Load({ issecretvalue = function(v) return v == secret end }), "chocolatebars")
	Equal(s.query, nil)
	for _, value in ipairs({ true, false, secret }) do
		s.loaded = value
		card:Refresh()
		Equal(s.query, "chocolatebars")
		Equal(card.status.shown, value == true)
	end
	s.failed = true
	card:Refresh()
	assert(not card.status.shown and not card.link.focused)
	for _, key in ipairs({ "protected", "blocked", "hidden" }) do
		s[key] = true
		assert(not card:SelectLink() and not card.link.focused)
		s[key] = false
	end
end)
Test("showcase rows fit a compact editor and a wide dialog on repeated layout", function()
	local card = fixture(Load(), "QuestTogether")
	for _, width in ipairs({442, 564, 442}) do
		Equal(card:Layout(16, 54, width), 283)
		local bottom = card.subtitle.y + card.subtitle.height
		for _, row in ipairs(card.rows) do
			assert(row.text.y >= bottom and row.text.x + row.text.width == width + 16)
			bottom = row.text.y + row.text.height
		end
		assert(card.link.y >= bottom and card.hint.y >= card.link.y + card.link.height)
		Equal(card.hint.y + card.hint.height, 54 + 283)
	end
end)

Test("all portfolio articles have the same facts, project identity and media across locales", function()
	local lib=Load()
	local base=lib.Portfolio("enUS")
	for _,locale in ipairs({"enUS","deDE","frFR","esES","esMX","itIT","koKR","zhTW","zhCN","ruRU","ptBR"}) do
		local catalog, here, browse = lib.Portfolio(locale)
		assert(#catalog==3 and here and browse)
		for i,row in ipairs(catalog) do
			Equal(row.id,base[i].id)
			Equal(row.url,lib.AddonURL(row.id))
			assert(#row.rows==5 and row.lead and row.tag)
			assert((row.poster and row.duration and row.ratio) or row.id=="NoPoizen")
			for n,section in ipairs(row.rows) do
				assert(section.title and section.text and section.icon)
				if locale~="enUS" then assert(section.text~=base[i].rows[n].text) end
			end
		end
	end
	base[1].rows[1].title = "edited"
	assert(lib.Portfolio("enUS")[1].rows[1].title ~= "edited")
end)
