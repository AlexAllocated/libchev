local Test, Equal, Load = ...
local unpack = unpack or table.unpack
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
				assert(section.title and section.text)
				if locale~="enUS" then assert(section.text~=base[i].rows[n].text) end
			end
		end
	end
	base[1].rows[1].title = "edited"
	assert(lib.Portfolio("enUS")[1].rows[1].title ~= "edited")
end)

-- Exercise full screen geometry with owned mock regions. Width-dependent
-- font measurements model wrapping, including long localized paragraphs.
local function browser(lib,locale,noClip)
	local state = {stops=0,created=0}
	local function noop() end
	local methods = {}
	local function create(kind,parent)
		state.created=state.created+1
		return setmetatable({kind=kind,parent=parent,scripts={},shown=true},{__index=methods})
	end
	function methods:CreateTexture() return create("Texture",self) end
	function methods:CreateFontString() return create("FontString",self) end
	function methods:SetScript(name,fn) self.scripts[name]=fn end
	function methods:SetPoint(_,anchor,_,x,y) self.anchor,self.x,self.y=anchor,x,-y end
	function methods:SetHeight(h) self.h=h end
	function methods:GetFrameLevel() return self.level or 1 end
	function methods:SetFrameLevel(level) self.level=level end
	if not noClip then
		function methods:SetClipsChildren(v) self.clips=v end
	end
	function methods:SetAllPoints(target) self.all=target end
	function methods:SetScale(scale) self.scale=scale end
	function methods:SetSize(w,h) self.w,self.h=w,h end
	function methods:GetWidth() return self.w end
	function methods:GetHeight() return self.h end
	function methods:GetFont() return "font" end
	function methods:SetFont(_,size) self.font=size end
	function methods:SetText(text) self.text=text end
	function methods:GetStringHeight()
		local _,count=self.text:gsub("[^\128-\191]","")
		return math.ceil(count*self.font*.58/self.w)*(self.font+4)
	end
	function methods:SetShown(v) self.shown=v end
	function methods:SetAlpha(a) self.alpha=a end
	function methods:IsShown() return self.shown end
	function methods:Show()
		if self.shown then return end
		self.shown=true
		if self.scripts.OnShow then self.scripts.OnShow() end
	end
	function methods:Hide()
		if not self.shown then return end
		self.shown=false
		if self.scripts.OnHide then self.scripts.OnHide() end
	end
	function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function methods:SetValue(n) self.value=n end
	function methods:GetValue() return self.value end
	function methods:SetVerticalScroll(n) self.offset=n end
	for name in ("IsForbidden IsProtected"):gmatch("%S+") do methods[name]=function() return false end end
	for name in ("SetFrameStrata SetToplevel EnableMouse SetVertexColor SetColorTexture ClearAllPoints SetJustifyH SetJustifyV SetWordWrap SetTextColor SetBlendMode SetTexture SetTexCoord EnableMouseWheel SetOrientation SetValueStep SetThumbTexture SetScrollChild SetAutoFocus SetFontObject SetTextInsets SetMinMaxValues Raise ClearFocus"):gmatch("%S+") do methods[name]=noop end
	local screen=create("Frame")
	screen:SetSize(1440,900)
	local window=create("Frame",screen)
	state.escape=create("Frame",window)
	local f=lib.NewPortfolioWindow(screen,{
		window=window,escape=state.escape,
		reduceMotion=function() return state.reduce end,
		canEdit=function() return not state.restricted end,
		host="QuestTogether", locale=locale, title="Portfolio", media="", copy="Copy", loaded="Loaded", hint="Ctrl+C",
		create=create, isLoaded=function() return false end,
		play=function(id) state.playing=id end,
		stop=function() state.stops=state.stops+1;state.playing=nil end,
	})
	assert(f.all==screen and not f.scripts.OnUpdate and not f.scripts.OnDragStart)
	assert(f:Open())
	return f,screen,state
end

Test("fullscreen portfolio measures every article within the available screen and reuses controls", function()
	for _,locale in ipairs({"enUS","deDE","frFR","esES","esMX","itIT","koKR","zhTW","zhCN","ruRU","ptBR"}) do
		local f,screen,state=browser(Load(),locale)
		local c,created=f.card,state.created
		Equal(c.index,2)
		assert(c.buttons[1].status.shown and c.buttons[1].status.text=="Loaded")
		assert(not c.buttons[2].status.shown and c.buttons[2].tag.shown)
		for _,size in ipairs({{1024,768},{1366,768},{1920,1080},{3440,1440},{3840,2160},{800,600}}) do
			screen:SetSize(unpack(size))
			f.scripts.OnSizeChanged(f,unpack(size))
			for i,item in ipairs(c.entries) do
				assert(c:Select(i))
				local g=c.layout
				assert(math.abs(c.root.w*c.root.scale-size[1])<g.scale+.01)
				assert(math.abs(c.root.h*c.root.scale-size[2])<g.scale+.01)
				assert(c.buttons[i].marker.shown and c.buttons[i].shown)
				assert(c.watch.shown==(item.poster~=nil) and c.art.shown~=c.watch.shown)
				local media=c.watch.shown and c.watch or c.art
				assert(c.lead.y+c.lead.h<=media.y and media.y+media.h<=g.h-g.band)
				assert(media.x>=g.x and media.x+media.w<=g.reader)
				if item.poster then assert(math.abs(c.poster.w-c.poster.h*item.ratio)<1) end
				local bottom=0
				for _,row in ipairs(c.rows) do
					assert(row.title.y>=bottom and row.title.y+row.title.h<=row.text.y)
					bottom=row.text.y+row.text.h
				end
				assert(bottom<=c.body.h and c.view.h+c.limit==c.body.h)
				assert(c.link.x+c.link.w<=c.copy.x and c.copy.x+c.copy.w<=g.w)
				Equal(c.bar.shown,c.limit>0)
			end
		end
		Equal(state.created,created)
	end
end)

Test("fullscreen portfolio resizes without restarting a film or discarding the reader position", function()
	local f,screen,state=browser(Load(),"enUS")
	local c=f.card
	c.watch.scripts.OnClick()
	Equal(state.playing,"chocolatebars")
	c.entries[2].rows[1].text=string.rep("word ",500)
	c:Select(2)
	assert(c.limit>0)
	c.bar:SetValue(72)
	screen:SetSize(1200,700)
	f.scripts.OnSizeChanged(f,1200,700)
	Equal(c.view.offset,72)
	Equal(state.stops,0)
	c:Select(3)
	Equal(c.view.offset,0)
	Equal(state.stops,1)
	assert(not state.playing and not c.watch.shown)
	f.close.scripts.OnClick()
	assert(not f:IsVisible())
	screen:SetSize(1800,960)
	assert(f:Open() and c.index==3 and c.width==1800)
end)

Test("portfolio reveals a full-sized reader, resizes during the split and closes via Escape",function()
	local f,screen,state=browser(Load(),"enUS")
	local c=f.card
	local root,clip,edges=c.root,c.viewport,c.edges
	local function tick(t) root.scripts.OnUpdate(root,t) end
	assert(root.parent==clip and root.anchor==f and root.y==0)
	assert(state.escape.shown and edges.shown and edges.alpha==0 and clip.clips and clip.alpha==0)
	local created,w,h=state.created,root.w,root.h
	tick(.0525)
	assert(edges.w>0 and edges.w<c.width and edges.alpha==1 and clip.alpha==0)
	tick(.0525)
	assert(edges.w==c.width and clip.h==1)
	tick(.09)
	assert(clip.h>1 and clip.h<c.height and edges.h==clip.h and clip.alpha==1)
	assert(root.y==0 and root.w==w and root.h==h)
	local gap=clip.h/c.height
	screen:SetSize(1920,1080)
	f.scripts.OnSizeChanged(f,1920,1080)
	assert(edges.w==1920 and clip.w==1920 and math.abs(clip.h/1080-gap)<.0001)
	tick(.12)
	assert(edges.shown and edges.alpha>0 and edges.alpha<1 and clip.h>1000)
	tick(.035)
	assert(clip.h==1080 and not clip.clips and not edges.shown and not root.scripts.OnUpdate)
	assert(f:Open(1) and c.index==1 and not root.scripts.OnUpdate)
	c.watch.scripts.OnClick()
	Equal(state.playing,"QuestTogether")
	state.escape:Hide()
	assert(f.shown and not state.playing and c.closing and edges.shown and clip.clips)
	local stopped=state.stops
	c.watch.scripts.OnClick()
	assert(not state.playing and not c:Select(2))
	tick(.11)
	assert(clip.h>1 and clip.h<1080 and edges.h==clip.h and edges.alpha==1 and edges.shown)
	f.close.scripts.OnClick()
	tick(.08)
	assert(clip.alpha==0 and edges.w<1920 and edges.w>1 and f.shown)
	tick(.03)
	assert(not root.scripts.OnUpdate and not f.shown and clip.alpha==1 and not edges.shown)
	Equal(state.stops,stopped)
	assert(f:Open() and state.escape.shown)
	tick(.5)
	assert(not root.scripts.OnUpdate and clip.alpha==1 and not clip.clips)
	Equal(state.created,created)
end)

Test("portfolio reverses during either phase and cancels cleanly on forced hide and restrictions",function()
	local f,_,state=browser(Load(),"enUS")
	local c=f.card
	local root,clip,edges=c.root,c.viewport,c.edges
	local function tick(t) root.scripts.OnUpdate(root,t) end
	tick(.05)
	f.close.scripts.OnClick()
	tick(.01)
	local span=edges.w
	assert(span<c.width and f:Open() and edges.w==span)
	tick(.16)
	assert(edges.w==c.width and clip.h>1)
	f.close.scripts.OnClick()
	tick(.025)
	local partial=clip.h
	assert(partial>1 and partial<c.height and edges.h==partial)
	assert(f:Open() and clip.h==partial and edges.h==partial)
	tick(.05)
	assert(clip.h>partial and root.y==0)
	tick(.35)
	assert(f.shown and clip.h==c.height and not root.scripts.OnUpdate)
	f.close.scripts.OnClick()
	f:Hide()
	assert(not root.scripts.OnUpdate and not state.escape.shown and not c.closing and not edges.shown)
	assert(f:Open())
	state.restricted=true
	tick(.01)
	assert(clip.alpha==1 and not clip.clips and not root.scripts.OnUpdate)
	f.close.scripts.OnClick()
	assert(not f.shown)
	state.restricted=false
	state.reduce=true
	assert(f:Open() and clip.alpha==1 and root.y==0 and not root.scripts.OnUpdate)
	state.escape:Hide()
	assert(not f.shown and not root.scripts.OnUpdate)
	local fallback=browser(Load(),"enUS",true)
	assert(not fallback.card.root.scripts.OnUpdate and fallback.card.viewport.alpha==1)
	fallback.close.scripts.OnClick()
	assert(not fallback.shown)
end)

Test("portfolio aperture advances once per frame at the same speed and never scales the content",function()
	for _,fps in ipairs({15,30,60,144,240}) do
		local f,_,state=browser(Load(),"enUS")
		local c=f.card
		local root,clip,edges=c.root,c.viewport,c.edges
		local w,h,scale,created=root.w,root.h,root.scale,state.created
		for _,duration in ipairs({.35,.22}) do
			local opening=duration==.35
			if not opening then f.close.scripts.OnClick() end
			local ticks,previous=0,clip.h
			while root.scripts.OnUpdate do
				ticks=ticks+1
				assert(ticks<=math.ceil(duration*fps))
				root.scripts.OnUpdate(root,1/fps)
				assert(root.w==w and root.h==h and root.scale==scale and root.y==0)
				if f.shown then
					assert((opening and clip.h>=previous) or (not opening and clip.h<=previous))
					previous=clip.h
				end
			end
			assert(ticks==math.ceil(duration*fps) and f.shown==opening)
			assert(not edges.shown and not clip.clips and state.created==created)
		end
	end
end)

Test("portfolio follows Blizzard motion-sickness preferences without polling",function()
	local calls=0
	local f=browser(Load({GetCVarBool=function(key)
		calls=calls+1
		return key=="CameraReduceUnexpectedMovement"
	end}),"enUS")
	assert(f.shown and not f.card.root.scripts.OnUpdate)
	Equal(calls,2)
	f.close.scripts.OnClick()
	assert(not f.shown and not f.card.root.scripts.OnUpdate)
	local restricted=browser(Load({GetCVarBool=function() error("restricted") end}),"enUS")
	assert(not restricted.card.root.scripts.OnUpdate)
end)
