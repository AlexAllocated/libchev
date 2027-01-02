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

-- Portfolio. The host owns the outer dialog and the lifetime of the player.
-- These dimensions are in UI units. Fit the whole window to the host screen.
Lib.portfolioWidth, Lib.portfolioHeight = 890, 528
local ink, soft, rule = {1,.975,.92}, {.77,.82,.88}, {.21,.255,.32}
local paper, rail = {.087,.111,.154}, {.058,.076,.109}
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
local function label(parent, size, color, text, align)
	local r = parent:CreateFontString(nil,"OVERLAY",size >= 18 and "GameFontNormalLarge" or "GameFontHighlight")
	if r.GetFont and r.SetFont then
		local file = r:GetFont()
		if file then r:SetFont(file,size,"") end
	end
	r:SetJustifyH(align or "LEFT")
	r:SetJustifyV("MIDDLE")
	r:SetTextColor(unpack(color))
	r:SetWordWrap(true)
	if r.SetSpacing then r:SetSpacing(size >= 15 and 4 or 2) end
	if text then r:SetText(text) end
	return r
end
local function paragraph(r, parent, value, x, y, w, minimum)
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
	r:SetSize(w,0)
	r:SetText(value)
	local h = math.max(minimum, math.ceil(r:GetStringHeight() or minimum)+4)
	r:SetHeight(h)
	return y+h
end
local function button(create, parent, x, y, w, h, action)
	local b = place(create("Button",parent),parent,x,y,w,h)
	b:SetScript("OnClick",action)
	local hover = fill(b,{1,1,1,.085},"HIGHLIGHT")
	hover:SetBlendMode("ADD")
	return b
end

-- Any number of projects. Keep the picker separate from the article scroll,
-- and keep navigation and link selection visible even at the last paragraph.
function Lib.CreateAddonPortfolio(parent, opts)
	local create = opts.create
	local entries, here = Lib.Portfolio(opts.locale)
	local root = place(create("Frame",parent),parent,opts.x,opts.y,Lib.portfolioWidth,Lib.portfolioHeight)
	local self = {root=root, entries=entries, buttons={}, rows={}, first=1}
	local function allowed()
		return root:IsVisible() and Lib.CanMutateOwnedRegion(root) and (not opts.canEdit or opts.canEdit())
	end
	fill(root,paper)
	line(root,0,0,232,528,rail)
	line(root,232,0,1,528,rule)
	local initial
	for i, item in ipairs(entries) do
		if item.id ~= opts.host and not initial then initial=i end
		local b = button(create,root,12,0,208,88,function() self:Select(i) end)
		self.buttons[i] = b
		b.bg = fill(b,rail)
		b.marker = line(b,0,0,3,88,item.color)
		b.icon = place(image(b),b,11,24,40,40)
		b.icon:SetTexture(opts.media..item.id..".tga")
		b.title = place(label(b,17,ink,item.title),b,59,7,147,24)
		b.tag = place(label(b,13,soft,item.tag),b,59,31,147,32)
		b.status = place(label(b,12,item.color,item.id==opts.host and here or opts.loaded),b,59,63,147,19)
	end
	local function pager(x, text, delta)
		local b = button(create,root,x,479,52,32,function() self:Page(delta) end)
		fill(b,rule)
		place(label(b,18,ink,text,"CENTER"),b,0,0,52,32)
		return b
	end
	self.prev, self.next = pager(12,"<",-1), pager(168,">",1)
	self.count = place(label(root,14,soft,nil,"CENTER"),root,68,479,96,32)
	local capacity = #entries > 5 and 4 or 5
	function self:Page(delta)
		self.first = math.max(1, math.min(#entries-capacity+1,self.first+delta))
		for i,b in ipairs(self.buttons) do
			local slot = i-self.first
			b:SetShown(slot >= 0 and slot < capacity)
			if slot >= 0 and slot < capacity then place(b,root,12,15+slot*100,208,88) end
		end
		self.prev:SetShown(self.first>1)
		self.next:SetShown(self.first+capacity<=#entries)
		self.count:SetShown(#entries>capacity)
		self.count:SetText(self.first.."–"..math.min(self.first+capacity-1,#entries).." / "..#entries)
	end
	if #entries>capacity then
		root:EnableMouseWheel(true)
		root:SetScript("OnMouseWheel",function(_,d) self:Page(-d) end)
	end
	self.title = place(label(root,26,ink),root,258,11,360,43)
	self.command = place(label(root,15,soft,nil,"RIGHT"),root,622,12,240,42)
	line(root,256,64,608,1,rule)
	local view = place(create("ScrollFrame",root),root,257,77,591,376)
	local body = create("Frame",view)
	self.view,self.body = view,body
	body:SetSize(591,376)
	view:SetScrollChild(body)
	local bar = place(create("Slider",root),root,855,79,20,372)
	self.bar = bar
	bar:SetOrientation("VERTICAL")
	bar:SetValueStep(1)
	line(bar,9,0,2,372,rule)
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
		bar:SetValue(math.max(0,math.min(self.limit,(bar:GetValue() or 0)-d*58)))
	end
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel",wheel)
	bar:EnableMouseWheel(true)
	bar:SetScript("OnMouseWheel",wheel)
	self.watch = button(create,body,0,0,304,171,function()
		if not self.current.poster or not allowed() then return end
		self:ClearFocus()
		opts.play(self.current.id)
	end)
	local watch = self.watch
	watch:EnableMouseWheel(true)
	watch:SetScript("OnMouseWheel",wheel)
	fill(watch,{.025,.03,.04})
	self.poster = image(watch)
	self.poster:SetAllPoints(watch)
	-- A dark strip gives the play glyph and duration a predictable contrast
	-- independently of the chosen frame. The entire picture is clickable.
	self.shade = watch:CreateTexture(nil,"ARTWORK",nil,1)
	self.shade:SetColorTexture(.01,.017,.028,.91)
	local play = watch:CreateTexture(nil,"ARTWORK",nil,2)
	play:SetTexture(Lib.videoChrome)
	play:SetTexCoord(0,68/256,186/256,254/256)
	play:SetSize(25,25)
	play:SetPoint("BOTTOMLEFT",watch,"BOTTOMLEFT",7,5)
	self.playLabel = label(watch,15,ink,Lib.VideoTranslator(opts.locale)("Play"))
	self.duration = label(watch,14,ink,nil,"RIGHT")
	self.art = image(body)
	self.kicker = label(body,16,soft)
	self.lead = label(body,18,ink)
	self.divider = line(body,0,0,589,1,rule)
	line(root,256,466,608,1,rule)
	local link = place(create("EditBox",root),root,256,480,382,34)
	self.link = link
	link:SetAutoFocus(false)
	link:SetFontObject("GameFontHighlight")
	if link.GetFont and link.SetFont then
		local file = link:GetFont()
		if file then link:SetFont(file,12,"") end
	end
	link:SetTextColor(unpack(ink))
	link:SetJustifyH("CENTER")
	link:SetTextInsets(5,5,1,1)
	fill(link,rail)
	self.copy = button(create,root,648,477,216,40,function() self:SelectLink() end)
	self.copy.bg = fill(self.copy,rule)
	self.copy.caption = place(label(self.copy,14,rail,opts.copy,"CENTER"),self.copy,4,0,208,40)
	self.hint = place(label(root,12,soft,opts.hint,"CENTER"),root,643,471,226,54)
	self.hint:Hide()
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
	local function article(item)
		local w,h = 146,146
		local movie = item.poster ~= nil
		watch:SetShown(movie)
		self.art:SetShown(not movie)
		if movie then
			h = item.ratio>1.5 and 171 or 198
			w = math.floor(h*item.ratio)
			place(watch,body,0,3,w,h)
			self.poster:SetTexture(opts.media..item.poster..".tga")
			place(self.shade,watch,0,h-35,w,35)
			place(self.playLabel,watch,39,h-35,w-105,35)
			place(self.duration,watch,w-66,h-35,54,35)
			self.duration:SetText(item.duration)
		else
			place(self.art,body,0,3,w,h)
			self.art:SetTexture(opts.media..item.id..".tga")
		end
		local x = w+22
		self.kicker:SetTextColor(unpack(item.color))
		local y = paragraph(self.kicker,body,item.tag,x,5,584-x,24)
		y = paragraph(self.lead,body,item.lead,x,y+7,584-x,26)
		y = math.max(h+3,y)+18
		place(self.divider,body,0,y,589,1)
		y = y+18
		for i,section in ipairs(item.rows) do
			local row = self.rows[i]
			if not row then
				local tag = create("Frame",body)
				fill(tag,rail)
				local number = place(label(tag,14,item.color,("%02d"):format(i),"CENTER"),tag,0,0,32,32)
				row = {tag=tag,number=number,title=label(body,17,ink),text=label(body,15,soft)}
				self.rows[i] = row
			end
			row.tag:Show()
			row.number:SetTextColor(unpack(item.color))
			place(row.tag,body,1,y+2,32,32)
			row.title:Show()
			row.title:SetTextColor(unpack(item.color))
			row.text:Show()
			y = paragraph(row.title,body,section.title,46,y,536,22)
			y = paragraph(row.text,body,section.text,46,y+3,536,20)+17
		end
		for i=#item.rows+1,#self.rows do
			local r=self.rows[i]
			r.tag:Hide(); r.title:Hide(); r.text:Hide()
		end
		body:SetHeight(math.max(376,y))
		self.limit = math.max(0,y-376)
		bar:SetMinMaxValues(0,math.max(1,self.limit))
		bar:SetShown(self.limit>0)
		bar:SetValue(0)
		view:SetVerticalScroll(0)
	end
	function self:Select(index)
		local item = self.entries[index]
		if not item then return false end
		self:ClearFocus()
		if self.current ~= item and self.current then opts.stop() end
		self.current, self.index = item,index
		if index<self.first or index>=self.first+capacity then self.first=index end
		self:Page(0)
		for i,b in ipairs(self.buttons) do
			local active = index==i
			b.marker:SetShown(active)
			b.bg:SetColorTexture(unpack(active and rule or rail))
			b.title:SetTextColor(unpack(active and item.color or ink))
		end
		self.title:SetText(item.title)
		self.command:SetText(item.command)
		self.link:SetText(item.url)
		self.copy.bg:SetColorTexture(unpack(item.color))
		article(item)
		return true
	end
	function self:Refresh(index)
		for i,item in ipairs(self.entries) do
			local ok, loaded = pcall(opts.isLoaded,item.id)
			self.buttons[i].status:SetShown(item.id==opts.host or (ok and Lib.CanAccess(loaded) and loaded==true))
		end
		return self:Select(index or self.index or initial or 1)
	end
	function self:Suspend()
		self:ClearFocus()
		opts.stop()
	end
	local owner = opts.window or root
	owner:SetScript("OnHide",function() self:Suspend() end)
	return self
end

-- Standalone hosts use the same reading surface as managed windows.
function Lib.NewPortfolioWindow(parent, opts)
	local frame = opts.window or opts.create("Frame",parent)
	frame:Hide()
	frame:SetSize(894,586)
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetToplevel(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:SetPoint("CENTER",parent,"CENTER")
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart",function() if not opts.canEdit or opts.canEdit() then frame:StartMoving() end end)
	frame:SetScript("OnDragStop",function() frame:StopMovingOrSizing() end)
	fill(frame,rule)
	line(frame,2,2,890,54,rail)
	place(label(frame,20,ink,opts.title),frame,22,4,730,49)
	local close = button(opts.create,frame,772,10,108,38,function() frame:Hide() end)
	place(label(close,15,soft,Lib.VideoTranslator(opts.locale)("Close"),"CENTER"),close,0,0,108,38)
	opts.window,opts.x,opts.y=frame,2,56
	frame.card=Lib.CreateAddonPortfolio(frame,opts)
	function frame:Open(index)
		if index and not self.card.entries[index] then return false end
		self:SetScale(math.min(1,parent:GetWidth()*.95/894,parent:GetHeight()*.95/586))
		self:Show()
		self:Raise()
		return self.card:Refresh(index)
	end
	return frame
end
