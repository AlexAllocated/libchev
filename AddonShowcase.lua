-- SPDX-License-Identifier: MIT
-- An optional, on-demand settings card. All regions belong to the host. No
-- registry, loading the featured addon, SavedVariables or chat/link handlers.
local _, ns = ...
local Lib = assert(ns.LibChev)
local unpack = unpack or table.unpack
local listings = {
	NoPoizen = { title = "NoPoizen", command = "/nopoizen", slug = "nopoizen" },
	chocolatebars = { title = "ChocolateBars", command = "/chocolatebars", slug = "chocolatebars" },
	QuestTogether = { title = "QuestTogether", command = "/questtogether pql", slug = "questtogether" },
}

function Lib.AddonListing(id)
	local entry = assert(listings[id], "Unknown addon listing")
	return {title=entry.title, command=entry.command}
end

function Lib.AddonURL(id)
	local entry = assert(listings[id], "Unknown addon listing")
	return "https://www.curseforge.com/wow/addons/" .. entry.slug
end

-- Hosts provide local artwork, translated copy and styled controls. The card
-- owns positioning inside its rectangle, including the single-line URL field.
function Lib.CreateAddonShowcase(parent, options)
	local entry = assert(listings[options.id], "Unknown addon listing")
	local link, url = options.link, Lib.AddonURL(options.id)
	local card = { link = link, rows = {} }
	local function image(path, size)
		local t = parent:CreateTexture(nil, "ARTWORK")
		t:SetTexture(path)
		t:SetSize(size, size)
		return t
	end
	card.icon = image(options.icon, 62)
	card.title = options.label("title", entry.title)
	card.status = options.label("status", options.loaded .. "  ·  " .. entry.command)
	card.status:SetJustifyH("RIGHT")
	card.subtitle = options.label("subtitle", options.subtitle)
	for i, feature in ipairs(options.features) do
		local icon = image(feature[1], 28)
		icon:SetTexCoord(.07, .93, .07, .93)
		card.rows[i] = { icon = icon, text = options.label("body", feature[2]) }
	end
	card.hint = options.label("hint", options.hint)
	card.hint:SetJustifyH("CENTER")

	local function place(region, x, y, width, height)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
		if width then region:SetSize(width, height) end
	end
	-- Re-read on presentation only. An unavailable API or a disabled addon
	-- makes no claim about installation and never hides the listing.
	function card:Refresh()
		local ok, loaded = pcall(options.isLoaded, options.id)
		self.status:SetShown(ok and Lib.CanAccess(loaded) and loaded == true)
	end
	function card:Layout(x, y, width)
		local start = y
		place(self.icon, x, y, nil)
		place(self.title, x + 76, y, 170, 28)
		place(self.status, x + 246, y, width - 246, 28)
		place(self.subtitle, x + 76, y + 28, width - 76, 36)
		y = y + 74
		for _, row in ipairs(self.rows) do
			place(row.icon, x + 6, y + 9)
			place(row.text, x + 48, y, width - 48, 46)
			y = y + 46
		end
		place(link, x, y + 12, width, 32)
		place(self.hint, x, y + 46, width, 25)
		return y + 71 - start
	end

	local function canEdit()
		return Lib.CanMutateOwnedRegion(link) and link:IsVisible()
			and (not options.canEdit or options.canEdit())
	end
	local function highlight()
		if canEdit() then link:HighlightText() end
	end
	function card:SelectLink()
		if not canEdit() then return false end
		link:SetFocus()
		link:HighlightText()
		return true
	end
	function card:ClearFocus()
		if Lib.CanMutateOwnedRegion(link) then link:ClearFocus() end
	end
	link:SetAutoFocus(false)
	link:SetText(url)
	link:SetScript("OnMouseUp", highlight)
	link:SetScript("OnEditFocusGained", highlight)
	link:SetScript("OnEscapePressed", function() card:ClearFocus() end)
	link:SetScript("OnEnterPressed", function() card:ClearFocus() end)
	link:SetScript("OnTextChanged", function(_, typed)
		if Lib.CanAccess(typed) and typed == true and Lib.CanMutateOwnedRegion(link) then
			link:SetText(url)
			highlight()
		end
	end)
	return card
end

-- Default dimensions for consumers embedding the reader in an existing panel.
Lib.portfolioWidth, Lib.portfolioHeight = 890, 528
local ink, soft, rule = {.99,.98,.95}, {.79,.83,.88}, {.19,.222,.275}
local paper, rail = {.066,.084,.12}, {.038,.051,.078}
local function place(r, parent, x, y, w, h)
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	r:SetSize(w, h)
	return r
end
local function fill(parent, color, layer)
	local t = parent:CreateTexture(nil,layer or "BACKGROUND")
	t:SetAllPoints(parent)
	t:SetColorTexture(unpack(color))
	return t
end
local function line(parent, x, y, w, h, color)
	local t = parent:CreateTexture(nil,"BORDER")
	t:SetColorTexture(unpack(color))
	return place(t,parent,x,y,w,h)
end
local function image(parent)
	local t = parent:CreateTexture(nil,"ARTWORK")
	if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
	if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
	return t
end
local function fontSize(r,size)
	if r.GetFont and r.SetFont then
		local file = r:GetFont()
		if file then r:SetFont(file,size,"") end
	end
end
local function label(parent, size, color, text, align)
	local r = parent:CreateFontString(nil,"OVERLAY",size >= 18 and "GameFontNormalLarge" or "GameFontHighlight")
	fontSize(r,size)
	r:SetJustifyH(align or "LEFT")
	r:SetJustifyV("MIDDLE")
	r:SetTextColor(unpack(color))
	r:SetWordWrap(true)
	if r.SetSpacing then r:SetSpacing(size >= 15 and 4 or 2) end
	if text then r:SetText(text) end
	return r
end
local function measure(r, value, w, minimum)
	r:SetSize(w,0)
	r:SetText(value)
	return math.max(minimum, math.ceil(r:GetStringHeight() or minimum)+4)
end
local function button(create, parent, x, y, w, h, action)
	local b = place(create("Button",parent),parent,x,y,w,h)
	b:SetScript("OnClick",action)
	local hover = fill(b,{1,1,1,.085},"HIGHLIGHT")
	hover:SetBlendMode("ADD")
	return b
end

-- Use the parent's UI units, independent of physical resolution. Scale the
-- reader, never UIParent or the player. Bound line length on ultrawide displays.
local floor, min, max = math.floor, math.min, math.max
local function geometry(width, height, preference)
	local scale = min(width/1080, height/650, preference * max(1,min(width/1500,height/940)))
	local w,h = floor(width/scale),floor(height/scale)
	local span = min(1430, floor(w*.91))
	local side = floor((w-span)/2)
	local band = min(94, floor(h*.10))
	local gap = floor(span*.06)
	local left = floor(span*.45)
	local pad = min(42,floor(h*.037))
	return {
		scale=scale, w=w, h=h, x=side, span=span, band=band,
		left=left, right=span-left-gap, reader=side+left+gap,
		y=band+pad, height=h-2*(band+pad),
	}
end

local function navigation(self,opts)
	local root, create = self.root, opts.create
	local header = line(root,0,0,1,1,rail)
	local ruleTop = line(root,0,0,1,1,rule)
	self.heading = label(root,20,ink,opts.title)
	self.close = button(create,root,0,0,1,1,function()
		if self.Exit then self:Exit() elseif opts.dismiss then opts.dismiss() else (opts.window or root):Hide() end
	end)
	local close = label(self.close,16,ink,Lib.VideoTranslator(opts.locale)("Close"),"CENTER")
	for i, item in ipairs(self.entries) do
		if item.id ~= opts.host and not self.initial then self.initial=i end
		local b = button(create,root,0,0,1,1,function() self:Select(i) end)
		self.buttons[i] = b
		b.bg = fill(b,paper)
		b.marker = line(b,0,0,1,3,item.color)
		b.icon = image(b)
		b.icon:SetTexture(opts.media..item.id..".tga")
		b.title = label(b,17,ink,item.title)
		b.status = label(b,13,item.color,opts.loaded)
		b.tag = label(b,13,soft,item.tag)
	end
	local function arrow(text, delta)
		local b = button(create,root,0,0,36,40,function() self:Page(delta) end)
		place(label(b,20,ink,text,"CENTER"),b,0,0,36,40)
		return b
	end
	self.prev, self.next = arrow("<",-1), arrow(">",1)
	function self:Page(delta)
		local g = self.layout
		self.first = max(1,min(#self.entries-self.capacity+1,self.first+delta))
		for i,b in ipairs(self.buttons) do
			local slot = i-self.first
			local visible = slot>=0 and slot<self.capacity
			b:SetShown(visible)
			if visible then
				local w,h = self.tabWidth,g.band
				local y = floor(h/2)
				place(b,root,self.tabStart+slot*w,0,w,h)
				place(b.icon,b,14,y-19,38,38)
				place(b.title,b,62,y-23,w-68,25)
				place(b.tag,b,62,y+2,w-68,21)
				place(b.status,b,62,y+2,w-68,21)
				place(b.marker,b,0,h-3,w,3)
			end
		end
		self.prev:SetShown(self.first>1)
		self.next:SetShown(self.first+self.capacity<=#self.entries)
	end
	local function page(_,d) self:Page(-d) end
	function self:LayoutNavigation(g)
		place(header,root,0,0,g.w,g.band)
		place(ruleTop,root,0,g.band,g.w,1)
		place(self.heading,root,g.x,0,235,g.band)
		place(self.close,root,g.x+g.span-110,floor((g.band-44)/2),110,44)
		place(close,self.close,0,0,110,44)
		local available = g.span-360
		local paged = #self.entries*202>available
		if paged then available=available-84 end
		self.capacity = min(#self.entries,max(1,floor(available/202)))
		self.tabWidth = min(238,floor(available/self.capacity))
		local tabs = self.tabWidth*self.capacity
		self.tabStart = g.x+240+floor((g.span-360-tabs)/2)
		place(self.prev,root,self.tabStart-40,floor((g.band-40)/2),36,40)
		place(self.next,root,self.tabStart+tabs+4,floor((g.band-40)/2),36,40)
		for _,b in ipairs(self.buttons) do
			b:EnableMouseWheel(paged)
			b:SetScript("OnMouseWheel",paged and page or nil)
		end
		if self.index and (self.index<self.first or self.index>=self.first+self.capacity) then
			self.first = self.index
		end
		self:Page(0)
	end
end

-- The project, its movie and the copy action remain available while reading
-- long translations. No reparenting, player restart or new widgets on resize.
local function overview(self,opts,allowed)
	local root = self.root
	local wash = root:CreateTexture(nil,"BACKGROUND",nil,1)
	local dash = line(root,0,0,1,2,ink)
	self.kicker = label(root,18,ink)
	self.title = label(root,48,ink)
	self.lead = label(root,21,soft)
	self.art = image(root)
	local watch = button(opts.create,root,0,0,1,1,function()
		if not self.current.poster or not allowed() then return end
		self:ClearFocus()
		opts.play(self.current.id)
	end)
	self.watch = watch
	fill(watch,rail)
	self.poster = image(watch)
	local play = image(watch)
	play:SetTexture(Lib.videoChrome)
	Lib.BindVideoColor(play,"accent")
	play:SetTexCoord(0,68/256,186/256,254/256)
	self.playLabel = label(watch,17,ink,Lib.VideoTranslator(opts.locale)("Play"))
	self.duration = label(watch,16,soft,nil,"RIGHT")
	function self:LayoutOverview(g,item)
		local color = item.color
		place(wash,root,0,g.band+1,g.reader,g.h-2*g.band-2)
		if wash.SetGradient and CreateColor then
			wash:SetColorTexture(1,1,1)
			wash:SetGradient("HORIZONTAL",CreateColor(color[1],color[2],color[3],.085),CreateColor(1,1,1,0))
		end
		dash:SetColorTexture(unpack(color))
		self.kicker:SetTextColor(unpack(color))
		self.playLabel:SetTextColor(unpack(color))
		local lead = measure(self.lead,item.lead,g.left,30)
		local title = measure(self.title,item.title,g.left,60)
		local intro = 34+title+10+lead
		local gap = min(34,floor(g.height*.05))
		local movie = item.poster~=nil
		local ratio = item.ratio or 1
		local bar = movie and 46 or 0
		local height = min(floor(g.left/ratio),max(1,g.height-intro-gap-bar),movie and 410 or 302)
		local width = floor(height*ratio+.5)
		local y = g.y+floor((g.height-intro-gap-height-bar)/2)
		place(dash,root,g.x,y+13,32,2)
		place(self.kicker,root,g.x+44,y,g.left-44,28)
		self.kicker:SetText(item.tag)
		place(self.title,root,g.x,y+34,g.left,title)
		place(self.lead,root,g.x,y+44+title,g.left,lead)
		local top = y+intro+gap
		local x = g.x+floor((g.left-width)/2)
		watch:SetShown(movie)
		self.art:SetShown(not movie)
		if movie then
			place(watch,root,x,top,width,height+bar)
			place(self.poster,watch,0,0,width,height)
			self.poster:SetTexture(opts.media..item.poster..".tga")
			place(play,watch,10,height+6,34,34)
			place(self.playLabel,watch,55,height,width-138,bar)
			place(self.duration,watch,width-78,height,60,bar)
			self.duration:SetText(item.duration)
		else
			place(self.art,root,x,top,width,height)
			self.art:SetTexture(opts.media..item.id..".tga")
		end
	end
end

local function reader(self,opts)
	local root, create = self.root,opts.create
	local view = create("ScrollFrame",root)
	local body = create("Frame",view)
	self.view,self.body = view,body
	body:SetSize(1,1)
	view:SetScrollChild(body)
	local bar = create("Slider",root)
	self.bar = bar
	bar:SetOrientation("VERTICAL")
	bar:SetValueStep(1)
	local track = line(bar,0,0,2,1,rule)
	local thumb = image(bar)
	thumb:SetColorTexture(.67,.73,.82,1)
	thumb:SetSize(7,46)
	bar:SetThumbTexture(thumb)
	bar:SetScript("OnValueChanged",function(_,n)
		if not self.syncing then view:SetVerticalScroll(n) end
	end)
	view:SetScript("OnVerticalScroll",function(_,n)
		self.syncing = true
		bar:SetValue(n)
		self.syncing = nil
	end)
	local function wheel(_,d)
		bar:SetValue(max(0,min(self.limit,(bar:GetValue() or 0)-d*58)))
	end
	for _,region in ipairs({root,view,bar,self.watch}) do
		region:EnableMouseWheel(true)
		region:SetScript("OnMouseWheel",wheel)
	end
	local function makeRow(i)
		local tag = create("Frame",body)
		local number = place(label(tag,16,soft,("%02d"):format(i),"CENTER"),tag,0,0,36,30)
		local row = {tag=tag, number=number, title=label(body,21,ink), text=label(body,17,soft),
			divider=line(body,0,0,1,1,rule)}
		self.rows[i] = row
		return row
	end
	function self:LayoutReader(g,item,reset)
		local count, total = #item.rows,0
		local compact = g.height<620
		local indent = 55
		local width = g.right-indent-2
		local scroll = reset and 0 or (bar:GetValue() or 0)
		place(view,root,g.reader,g.y,g.right,g.height)
		place(bar,root,g.reader+g.right+10,g.y,20,g.height)
		place(track,bar,9,0,2,g.height)
		for i,section in ipairs(item.rows) do
			local row = self.rows[i] or makeRow(i)
			fontSize(row.title,compact and 19 or 21)
			fontSize(row.text,compact and 16 or 17)
			row.headHeight = measure(row.title,section.title,width,compact and 26 or 30)
			row.textHeight = measure(row.text,section.text,width,24)
			total = total+row.headHeight+6+row.textHeight
		end
		-- First measure the localized paragraphs, then distribute any spare
		-- space. A short article never leaves an enormous gap between lines.
		local gap = max(compact and 17 or 24,min(56,floor((g.height-total)/max(1,count-1))))
		local height = total+gap*(count-1)
		local y = max(0,floor((g.height-height)/2))
		for i,row in ipairs(self.rows) do
			local shown = i<=count
			row.tag:SetShown(shown)
			row.title:SetShown(shown)
			row.text:SetShown(shown)
			row.divider:SetShown(i<count)
			if shown then
				row.number:SetTextColor(unpack(item.color))
				place(row.tag,body,0,y,36,30)
				place(row.title,body,indent,y,width,row.headHeight)
				y = y+row.headHeight+6
				place(row.text,body,indent,y,width,row.textHeight)
				y = y+row.textHeight
				place(row.divider,body,indent,y+floor(gap/2),width,1)
				y = y+gap
			end
		end
		body:SetSize(g.right,max(g.height,height))
		self.limit = max(0,height-g.height)
		bar:SetMinMaxValues(0,max(1,self.limit))
		thumb:SetSize(7,max(46,min(g.height-32,floor(g.height*g.height/max(height,g.height)))))
		bar:SetShown(self.limit>0)
		bar:SetValue(min(scroll,self.limit))
		view:SetVerticalScroll(min(scroll,self.limit))
	end
end

local function actions(self,opts,allowed)
	local root, create = self.root,opts.create
	local footer = line(root,0,0,1,1,rail)
	local edge = line(root,0,0,1,1,rule)
	self.command = label(root,18,ink)
	local link = create("EditBox",root)
	self.link = link
	link:SetAutoFocus(false)
	link:SetFontObject("GameFontHighlight")
	if link.GetFont and link.SetFont then
		local file = link:GetFont()
		if file then link:SetFont(file,14,"") end
	end
	link:SetTextColor(unpack(ink))
	link:SetJustifyH("CENTER")
	link:SetTextInsets(5,5,1,1)
	fill(link,paper)
	self.copy = button(create,root,0,0,1,1,function() self:SelectLink() end)
	self.copy.bg = fill(self.copy,rule)
	self.copy.caption = label(self.copy,15,rail,opts.copy,"CENTER")
	self.hint = label(root,13,soft,opts.hint,"CENTER")
	self.hint:Hide()
	function self:LayoutActions(g)
		local y = g.h-g.band
		local middle = y+floor(g.band/2)
		local w = min(490,g.span-542)
		local x = g.x+g.span-278
		place(footer,root,0,y,g.w,g.band)
		place(edge,root,0,y,g.w,1)
		place(self.command,root,g.x,y,g.span-w-298,g.band)
		place(link,root,x-w-12,middle-22,w,44)
		place(self.copy,root,x,middle-22,278,44)
		place(self.copy.caption,self.copy,6,0,266,44)
		place(self.hint,root,x,middle-32,278,64)
	end
	function self:ClearFocus()
		if Lib.CanMutateOwnedRegion(link) then link:ClearFocus() end
	end
	function self:SelectLink()
		if not allowed() or not Lib.CanMutateOwnedRegion(link) then return false end
		link:SetFocus()
		link:HighlightText()
		return true
	end
	link:SetScript("OnEditFocusGained",function()
		link:HighlightText()
		self.hint:Show()
		self.copy:Hide()
	end)
	link:SetScript("OnMouseUp",function() if allowed() then link:HighlightText() end end)
	link:SetScript("OnEditFocusLost",function() self.hint:Hide(); self.copy:Show() end)
	local function clear() self:ClearFocus() end
	link:SetScript("OnEscapePressed",clear)
	link:SetScript("OnEnterPressed",clear)
	link:SetScript("OnTextChanged",function(_,typed)
		if Lib.CanAccess(typed) and typed==true and allowed() then
			link:SetText(self.current.url)
			link:HighlightText()
		end
	end)
end

function Lib.CreateAddonPortfolio(parent, opts, viewport)
	local entries = Lib.Portfolio(opts.locale)
	local root = opts.create("Frame",viewport or parent)
	local self = {root=root, entries=entries, buttons={}, rows={}, first=1, limit=0}
	local function allowed()
		return not self.closing and root:IsVisible() and Lib.CanMutateOwnedRegion(root) and (not opts.canEdit or opts.canEdit())
	end
	fill(root,paper)
	navigation(self,opts)
	overview(self,opts,allowed)
	reader(self,opts)
	actions(self,opts,allowed)

	function self:Layout(width,height)
		if not Lib.CanAccess(width) or not Lib.CanAccess(height) or type(width)~="number" or type(height)~="number"
			or width<=0 or height<=0 then return false end
		local preference = opts.scale and opts.scale() or 1
		if self.width==width and self.height==height and self.preference==preference then return true end
		self.width,self.height,self.preference = width,height,preference
		local g = geometry(width,height,preference)
		self.layout = g
		root:SetScale(g.scale)
		place(root,parent,(opts.x or 0)/g.scale,(opts.y or 0)/g.scale,g.w,g.h)
		if self.LayoutReveal then self:LayoutReveal() end
		self:LayoutNavigation(g)
		self:LayoutActions(g)
		if self.current then
			self:LayoutOverview(g,self.current)
			self:LayoutReader(g,self.current,false)
		end
		return true
	end
	function self:Select(index)
		local item = self.entries[index]
		if self.closing or not item then return false end
		self:ClearFocus()
		if self.current ~= item and self.current then opts.stop() end
		self.current, self.index = item,index
		if index<self.first or index>=self.first+self.capacity then self.first=index end
		self:Page(0)
		for i,b in ipairs(self.buttons) do
			local active = index==i
			b.marker:SetShown(active)
			b.bg:SetShown(active)
			b.title:SetTextColor(unpack(active and item.color or ink))
		end
		self.command:SetText(item.command)
		self.command:SetTextColor(unpack(item.color))
		self.link:SetText(item.url)
		self.copy.bg:SetColorTexture(unpack(item.color))
		self:LayoutOverview(self.layout,item)
		self:LayoutReader(self.layout,item,true)
		return true
	end
	function self:Refresh(index)
		for i,item in ipairs(self.entries) do
			local ok, loaded = pcall(opts.isLoaded,item.id)
			local status = item.id==opts.host or (ok and Lib.CanAccess(loaded) and loaded==true)
			self.buttons[i].status:SetShown(status)
			self.buttons[i].tag:SetShown(not status)
		end
		return self:Select(index or self.index or self.initial or 1)
	end
	function self:Suspend()
		self:ClearFocus()
		opts.stop()
	end
	local owner = opts.window or root
	owner:SetScript("OnHide",function()
		if self.Hidden then self:Hidden() else self:Suspend() end
	end)
	self:Layout(opts.width or Lib.portfolioWidth,opts.height or Lib.portfolioHeight)
	return self
end

-- Sample the client's motion-sickness preference only at transition boundaries.
-- Hosts can additionally opt out with their own accessibility settings.
local function instant(opts)
	if opts.reduceMotion and opts.reduceMotion() then return true end
	if opts.canEdit and not opts.canEdit() then return true end
	if type(GetCVarBool)=="function" then
		local ok,reduce = pcall(GetCVarBool,"CameraReduceUnexpectedMovement")
		if not ok or not Lib.CanAccess(reduce) then return true end
		if reduce then
			local read,center = pcall(GetCVarBool,"CameraKeepCharacterCentered")
			return not read or not Lib.CanAccess(center) or not center
		end
	end
	return false
end

-- Two edges share one centered frame. Each has a warm bevel, a narrow
-- highlight and a soft falloff on both sides. No textures are loaded on disk.
local function goldEdges(frame,create)
	local edges = create("Frame",frame)
	edges:SetPoint("CENTER",frame,"CENTER",0,0)
	edges:SetFrameLevel(frame:GetFrameLevel()+8)
	edges:Hide()
	local function strip(side,height,offset,r,g,b,a)
		local t=image(edges)
		t:SetPoint("LEFT",edges,side.."LEFT",0,offset)
		t:SetPoint("RIGHT",edges,side.."RIGHT",0,offset)
		t:SetHeight(height)
		t:SetColorTexture(r,g,b,a)
		return t
	end
	for _,side in ipairs({"TOP","BOTTOM"}) do
		for sign=-1,1,2 do
			local glow=strip(side,12,sign*6,1,.53,.12,.09)
			if glow.SetGradient and CreateColor then
				local clear,lit=CreateColor(1,.46,.06,0),CreateColor(1,.62,.16,.32)
				glow:SetColorTexture(1,1,1,1)
				if sign==1 then glow:SetGradient("VERTICAL",lit,clear)
				else glow:SetGradient("VERTICAL",clear,lit) end
			end
		end
		strip(side,3,0,1,.65,.18,.72)
		strip(side,1.25,0,1,.94,.68,1)
	end
	return edges
end

-- Keep the reader anchored to the full screen. Only its clipping parent and
-- the gold edges change size. Both directions traverse the same curve, so a
-- reversal starts at the exact visible position even during the line draw.
local function transitions(frame,card,opts,viewport)
	local root,escape,dismiss = card.root,opts.escape,opts.dismiss
	local shade=fill(frame,{.02,.028,.052})
	local edges=goldEdges(frame,opts.create)
	card.viewport,card.edges=viewport,edges
	local position=1
	local function immediate()
		return not viewport.SetClipsChildren or instant(opts)
	end
	function card:LayoutReveal()
		local w,h=self.width,self.height
		if position==1 and not self.closing then
			viewport:SetSize(w,h)
			viewport:SetAlpha(1)
			edges:Hide()
			shade:Hide()
			return
		end
		-- Draw the line for 105 ms, then ease the two halves apart over 245 ms.
		local draw=min(1,position/.30)
		local t=max(0,(position-.30)/.70)
		local gap=h*(1-(1-t)^3*(1+3*t))
		local span=w*draw*(2-draw)
		viewport:SetSize(w,max(1,gap))
		viewport:SetAlpha(min(1,gap))
		edges:SetSize(max(1,span),max(1.25,gap))
		edges:SetAlpha(min(1,position/.09,(1-position)/.25))
		shade:SetAlpha(.62*min(1,position/.22))
	end
	local function reset()
		root:SetScript("OnUpdate",nil)
		position,card.closing=1,nil
		if viewport.SetClipsChildren then viewport:SetClipsChildren(false) end
		card:LayoutReveal()
	end
	local function hide()
		root:SetScript("OnUpdate",nil)
		if dismiss then dismiss() else frame:Hide() end
	end
	local function advance(_,delta)
		if opts.canEdit and not opts.canEdit() then
			if card.closing then hide() else reset() end
			return
		end
		position=position+delta/(card.closing and -.22 or .35)
		if position<=.000001 and card.closing then hide()
		elseif position>=.999999 and not card.closing then reset()
		else card:LayoutReveal() end
	end
	local function start()
		viewport:SetClipsChildren(true)
		edges:Show()
		shade:Show()
		card:LayoutReveal()
		root:SetScript("OnUpdate",advance)
	end
	function card:Enter()
		if immediate() then reset(); return end
		if not self.closing then position=0 end
		self.closing=nil
		start()
	end
	function card:Exit()
		if self.closing or not frame:IsVisible() then return end
		if position==0 or immediate() then hide(); return end
		self.closing=true
		self:Suspend()
		start()
	end
	function card:Hidden()
		if escape then escape:Hide() end
		if not self.closing then self:Suspend() end
		reset()
	end
	reset()
	if escape then
		-- CloseSpecialWindows hides its registered frame synchronously. A
		-- separate owned child lets the window finish fading without a key hook.
		escape:Hide()
		escape:SetScript("OnHide",function()
			if not escape:IsShown() and frame:IsVisible() then card:Exit() end
		end)
		frame:SetScript("OnShow",function() escape:Show() end)
	end
end

-- A full-screen child follows UIParent through resolution and UI scale changes.
-- Hosts keep their own escape bindings, combat policy and player lifetime.
function Lib.NewPortfolioWindow(parent, opts)
	local frame = opts.window or opts.create("Frame",parent)
	frame:Hide()
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetAllPoints(parent)
	local viewport=opts.create("Frame",frame)
	viewport:SetPoint("CENTER",frame,"CENTER",0,0)
	fill(viewport,paper)
	opts.window,opts.width,opts.height=frame,parent:GetWidth(),parent:GetHeight()
	local card = Lib.CreateAddonPortfolio(frame,opts,viewport)
	transitions(frame,card,opts,viewport)
	frame.card, frame.title, frame.copy, frame.close = card,card.heading,card.copy,card.close
	function frame:LayoutManagedWindow()
		return card:Layout(parent:GetWidth(),parent:GetHeight())
	end
	frame:SetScript("OnSizeChanged",function(_,w,h)
		if frame:IsVisible() and (not opts.canEdit or opts.canEdit()) then card:Layout(w,h) end
	end)
	function frame:Open(index)
		if index and not card.entries[index] then return false end
		if not self:LayoutManagedWindow() then return false end
		if not self:IsVisible() or card.closing then card:Enter() end
		self:Show()
		if opts.escape then opts.escape:Show() end
		self:Raise()
		return card:Refresh(index)
	end
	return frame
end
