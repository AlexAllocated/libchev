-- SPDX-License-Identifier: MIT
-- Tiled commercial format. One player owns one canvas, its immutable atlas
-- bindings and its audio clock. Only the reel and media directory vary by host.
local _, host = ...
local Lib = host.LibChev
local unpack = unpack or table.unpack
local View = {}
View.__index = View

local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local digits = {}
for i = 1, 64 do digits[alphabet:byte(i)] = i - 1 end
local function pair(s, i)
	return digits[s:byte(i)] * 64 + digits[s:byte(i + 1)]
end

-- Ten characters per tile: sheet, u, v, width, height, left and top inset.
-- Precompute the center relative to the sprite, so animation only rotates
-- and stretches existing pieces. Empty cells have index zero.
function View:image(id)
	if self.images[id] then return self.images[id] end
	local data = self.data
	local source, tiles = data.images[id], data.tiles
	local width, height = pair(source, 1), pair(source, 3)
	local parts = {width=width, height=height}
	local columns = math.ceil(width / data.cell)
	for i = 5, #source, 3 do
		local n = 64 * pair(source, i) + digits[source:byte(i+2)]
		if n > 0 then
			local tile = self.tiles[n]
			if not tile then
				local offset = n * 10 - 9
				local page = pair(tiles, offset)
				local u, v = pair(tiles, offset+2), pair(tiles, offset+4)
				local w, h, x, y = tiles:byte(offset+6, offset+9)
				local sheet = data.pages[page]
				tile = {page=page, width=digits[w], height=digits[h], x=digits[x], y=digits[y],
					left=u/sheet[2], right=(u+digits[w])/sheet[2],
					top=v/sheet[3], bottom=(v+digits[h])/sheet[3]}
				self.tiles[n] = tile
			end
			local cell = (i-5)/3
			parts[#parts+1] = {tile=tile,
				x=cell%columns * data.cell + tile.x + (tile.width-width)/2,
				y=math.floor(cell/columns) * data.cell + tile.y + (tile.height-height)/2}
		end
	end
	self.images[id] = parts
	return parts
end

function View:texture(parent, name, layer)
	local p = self.player
	local region = p:call(parent, "CreateTexture", nil, layer, nil, 0)
	if region.SetSnapToPixelGrid then p:call(region, "SetSnapToPixelGrid", false) end
	if region.SetTexelSnappingBias then p:call(region, "SetTexelSnappingBias", 0) end
	if region.SetBlockingLoadsRequested then p:call(region, "SetBlockingLoadsRequested", true) end
	p:call(region, "SetTexture", self.directory .. name .. ".blp")
	return region
end

-- Each slot has a separate pool per sheet and mask. Keep a high-water mark
-- and release just the surplus when a new image needs fewer tiles.
function View:piece(slot, tile, masked)
	local key = masked and -tile.page or tile.page
	local pool = slot.pools[key]
	if not pool then
		pool = {used=0}
		slot.pools[key] = pool
	end
	local n = pool.used+1
	pool.used = n
	if not pool[n] then
		local r = self:texture(slot.frame, self.data.pages[tile.page][1], "ARTWORK")
		if masked then self.player:call(r, "AddMaskTexture", slot.mask) end
		pool[n] = {region=r}
	end
	local piece = pool[n]
	if not slot.active[piece.region] then
		slot.active[piece.region] = true
		self.player:call(piece.region, "Show")
	end
	return piece
end

local function place(p, frame, piece, chunk, aspect, angle, cos, sin, r, g, b)
	local t, region = chunk.tile, piece.region
	local dy = chunk.y * aspect
	local x, y = cos*chunk.x + sin*dy, sin*chunk.x - cos*dy
	if piece.x ~= x or piece.y ~= y then
		p:call(region, "SetPoint", "CENTER", frame, "CENTER", x, y)
		piece.x, piece.y = x, y
	end
	local h = t.height*aspect
	if piece.w ~= t.width or piece.h ~= h then
		p:call(region, "SetSize", t.width, h)
		piece.w, piece.h = t.width, h
	end
	if piece.tile ~= t then
		p:call(region, "SetTexCoord", t.left, t.right, t.top, t.bottom)
		if angle ~= 0 then piece.angle = nil end
		piece.tile = t
	end
	if piece.angle ~= angle then
		p:call(region, "SetRotation", angle)
		piece.angle = angle
	end
	if piece.r ~= r or piece.g ~= g or piece.b ~= b then
		p:call(region, "SetVertexColor", r, g, b)
		piece.r, piece.g, piece.b = r, g, b
	end
end

function View:drawSprite(index, op, masked, edge)
	local p, slot = self.player, self.slots[index]
	if not slot then
		local frame = p:create("Frame", self.canvas)
		p:call(frame, "SetSize", 1, 1)
		p:call(frame, "SetFrameLevel", self.level+index)
		slot = {frame=frame, active={}, pools={}}
		self.slots[index] = slot
	end
	local role, x, y, w, h, angle, opacity, r, g, b = unpack(op)
	local id = self.roles[role]
	local image, frame = self:image(id), slot.frame
	local scale = w/image.width
	local aspect = h/(image.height*scale)
	x, y = (x+w/2)/scale, -(y+h/2)/scale
	angle, opacity = angle or 0, opacity or 1
	r, g, b = r or 1, g or 1, b or 1
	if not slot.shown then p:call(frame, "Show") end
	if scale ~= slot.scale then p:call(frame, "SetScale", scale) end
	if x ~= slot.x or y ~= slot.y then p:call(frame, "SetPoint", "CENTER", self.canvas, "TOPLEFT", x, y) end
	if opacity ~= slot.alpha then p:call(frame, "SetAlpha", opacity) end
	slot.shown, slot.scale, slot.x, slot.y, slot.alpha = true, scale, x, y, opacity
	if masked then
		if not slot.mask then
			slot.mask = p:call(frame, "CreateMaskTexture", nil, "ARTWORK")
			p:call(slot.mask, "SetTexture", self.directory.."TearMask.blp", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			p:call(slot.mask, "SetSize", 2304, 720)
		end
		p:call(slot.mask, "SetPoint", "TOPLEFT", self.canvas, "TOPLEFT", edge-1250, 0)
	end
	if id == slot.id and masked == slot.masked and angle == slot.angle and aspect == slot.aspect
		and r == slot.r and g == slot.g and b == slot.b then return end
	slot.id, slot.masked, slot.angle, slot.aspect = id, masked, angle, aspect
	slot.r, slot.g, slot.b = r, g, b
	local cos, sin = math.cos(angle), math.sin(angle)
	for _, pool in pairs(slot.pools) do pool.previous, pool.used = pool.used, 0 end
	for _, chunk in ipairs(image) do
		place(p, frame, self:piece(slot, chunk.tile, masked), chunk, aspect, angle, cos, sin, r, g, b)
	end
	for _, pool in pairs(slot.pools) do
		for n = pool.used+1, pool.previous or 0 do
			local region = pool[n].region
			p:call(region, "Hide")
			slot.active[region] = nil
		end
	end
end

function View:draw(frame)
	local seq, at = self.data.timeline, self.cursor
	if at and frame >= seq[at][1] then
		if not seq[at+1] or frame < seq[at+1][1] then return end
		at = at+1
		if seq[at+1] and frame >= seq[at+1][1] then at = nil end
	else
		at = nil
	end
	if not at then
		local lo, hi = 1, #seq+1
		while hi-lo > 1 do
			local m = math.floor((hi+lo)/2)
			if seq[m][1] > frame then hi = m else lo = m end
		end
		at = lo
	end
	self.cursor = at
	local shot, p = seq[at], self.player
	local edge = shot[2]
	for j = 3, #shot do self:drawSprite(j-2, shot[j], j == 4 and edge ~= 0, edge) end
	for j = #shot-1, #self.slots do
		local slot = self.slots[j]
		if slot.shown then p:call(slot.frame, "Hide"); slot.shown = false end
	end
	if edge ~= 0 then p:call(self.edge, "SetPoint", "TOPLEFT", self.canvas, "TOPLEFT", edge-1250, 0) end
	if self.wiping ~= (edge ~= 0) then
		self.wiping = edge ~= 0
		p:call(self.edge, self.wiping and "Show" or "Hide")
	end
end

local function captions(stage)
	local p, band, label = stage.videoPlayer, stage.captionBand, stage.captionLabel
	if not stage.subtitlesEnabled or not stage.captionTrack then return end
	local t = stage.position
	-- Leave the on-screen spell instructions uncovered.
	local above = t >= 8.85 and t < 18.25
	if stage.captionAbove ~= above then
		local side = above and "TOP" or "BOTTOM"
		p:call(band, "ClearAllPoints")
		p:call(band, "SetPoint", side, stage.canvas, side, 0, above and -10 or 12)
		stage.captionAbove = above
	end
	if stage.captionFrom and t >= stage.captionFrom and t < stage.captionUntil then return end
	stage.captionFrom, stage.captionUntil = 0, stage.duration+1
	for _, line in ipairs(stage.captionTrack) do
		if t < line[1] then stage.captionUntil = line[1]; break end
		if t < line[2] then
			stage.captionFrom, stage.captionUntil = line[1], line[2]
			p:call(label, "SetWidth", 0)
			p:call(label, "SetText", line[3])
			local width = math.min(540, 2+math.ceil(p:number(p:call(label, "GetStringWidth")) or 540))
			p:call(label, "SetWidth", width)
			p:call(band, "SetSize", width+20, 10+(p:number(p:call(label, "GetStringHeight")) or 36))
			p:call(band, "Show")
			return
		end
		stage.captionFrom = line[2]
	end
	p:call(band, "Hide")
end

local function resetCaption(stage)
	stage.captionFrom = nil
	stage.videoPlayer:call(stage.captionBand, "Hide")
end

local function setup(stage, data, media)
	local p, canvas = stage.videoPlayer, stage.canvas
	local view = setmetatable({player=p, data=data, directory=media.."Regional\\", canvas=canvas,
		level=p:call(canvas, "GetFrameLevel"), slots={}, images={}, tiles={}, loaders={}}, View)
	stage.picture, stage.pictureTop = view, view.level+12
	local fx = p:create("Frame", canvas)
	p:call(fx, "SetAllPoints", canvas)
	p:call(fx, "SetFrameLevel", stage.pictureTop)
	view.edge = view:texture(fx, "TearEdge", "ARTWORK")
	p:call(view.edge, "SetSize", 2304, 720)
	local scan = p:call(fx, "CreateTexture", nil, "OVERLAY", nil, 1)
	p:call(scan, "SetTexture", media.."CableScanlines.blp")
	p:call(scan, "SetAllPoints", canvas)
	p:call(scan, "SetTexCoord", 0, 1, 0, data.height/1024)
	local band = p:create("Frame", canvas)
	p:call(band, "SetFrameLevel", stage.pictureTop+1)
	p:call(band, "SetScale", 1.5)
	local bg = p:call(band, "CreateTexture", nil, "BACKGROUND")
	p:call(bg, "SetAllPoints", band)
	p:call(bg, "SetColorTexture", 0, 0, 0, .86)
	local label = p:call(band, "CreateFontString", nil, "OVERLAY", "GameFontHighlightLarge")
	p:call(label, "SetWordWrap", true)
	p:call(label, "SetJustifyH", "CENTER")
	p:call(label, "SetPoint", "CENTER", band, "CENTER")
	stage.captionBand, stage.captionLabel = band, label
end

local function selectTrack(stage, reel, media, locale)
	local view, p = stage.picture, stage.videoPlayer
	local data = view.data
	if not (data.roles[locale] and data.localePages[locale] and reel.audio.prefixes[locale]) then locale = "enUS" end
	if view.locale == locale then return end
	view.locale, view.cursor, view.roles, view.pages = locale, nil, data.roles[locale], data.localePages[locale]
	stage.pictureReady = false
	for _, index in ipairs(view.pages) do
		if not view.loaders[index] then
			local loader = view:texture(view.canvas, data.pages[index][1], "BACKGROUND")
			view.loaders[index] = loader
			p:call(loader, "SetPoint", "TOPLEFT", view.canvas, "TOPLEFT")
			p:call(loader, "SetSize", 1, 1)
			p:call(loader, "SetAlpha", 0)
		end
	end
	stage.audioPrefix = media.."CommercialAudio\\"..locale.."\\"..reel.audio.prefixes[locale]
	stage.captionTrack = reel.captions[locale]
	resetCaption(stage)
	p:Position(stage.position, true)
end

local function loaded(stage)
	if stage.pictureReady then return true end
	local view = stage.picture
	for _, index in ipairs(view.pages) do
		local sheet = view.loaders[index]
		if sheet.IsObjectLoaded and not view.player:call(sheet, "IsObjectLoaded") then return false end
	end
	stage.pictureReady = true
	return true
end

function Lib.NewTiledVideoPlayer(options, reel)
	local data, audio, api = reel.picture, reel.audio, options.audioAPI
	local clock, rate = api.GetPreciseTime or api.GetTime, audio.ticksPerSecond
	local last = math.ceil(audio.duration * rate)-1
	local driver = {captions=captions}
	options.driver, options.width, options.height = driver, data.width, data.height
	options.fps, options.frames, options.duration = data.fps, data.frames, audio.duration
	options.hasSubtitles, options.volumeLevels = true, audio.levels
	local player = Lib.NewVideoPlayer(options)

	function driver.setup(stage)
		setup(stage, data, options.media)
		selectTrack(stage, reel, options.media, options.locale)
	end
	function driver.draw(stage, frame) stage.picture:draw(frame) end
	function driver.subtitles(stage, enabled)
		resetCaption(stage)
		if options.onSubtitles then options.onSubtitles(enabled) end
	end
	function driver.stop(stage)
		if stage.soundHandle then api.StopAudioFile(stage.soundHandle) end
		stage.soundHandle, stage.audioWaitSince, stage.lastAudioPoll, stage.audioTick = nil, nil, nil, nil
	end
	function driver.pausePosition(stage)
		return stage.startedAt and clock()-stage.startedAt or stage.position
	end
	function driver.start(stage)
		if stage.muted then return end
		stage.audioTick = math.min(last, math.floor(stage.position*rate+.5))
		return stage.audioTick/rate
	end
	function driver.volume(stage, level)
		if options.onVolume then options.onVolume(level) end
		if stage.muted then
			driver.stop(stage)
		elseif stage.playing then
			stage.audioTick = math.ceil(math.max(0, driver.pausePosition(stage))*rate-.000001)
		end
	end

	-- Tick zero plays a single uninterrupted mix. Seeks join at the nearest
	-- tick and chain successively longer aligned clips until the end.
	function driver.advance(stage)
		if not loaded(stage) then return end
		local now = clock()
		if stage.audioWaitSince then
			if api.IsAudioFilePlaying(stage.soundHandle) == false and now-stage.audioWaitSince < 1 then
				stage.lastAudioPoll = now
				return stage.position
			end
			stage.startedAt = (stage.lastAudioPoll or stage.audioWaitSince)-stage.position
			stage.audioWaitSince, stage.lastAudioPoll = nil, nil
		end
		stage.startedAt = stage.startedAt or now-stage.position
		local t = math.max(0, now-stage.startedAt)
		if not stage.audioTick or t >= audio.duration then return t end
		local tick = math.min(last, math.floor(t*rate+.000001))
		if tick < stage.audioTick then return t end
		driver.stop(stage)
		local clip = tick == 0 and "CommercialScore" or string.format("%03d", tick)
		local path = stage.audioPrefix..math.floor(stage.volume/player.step+.5).."-"..clip..".ogg"
		local ok, handle = api.PlayAudioFile(path)
		if not ok then return t end
		local start = clock()
		stage.soundHandle, stage.startedAt = handle, start-tick/rate
		if handle and api.IsAudioFilePlaying and api.IsAudioFilePlaying(handle) == false then
			stage.audioWaitSince, stage.startedAt = start, nil
		end
		if tick > 0 then
			local length = 1
			while length*2 <= audio.maxClipTicks and tick%(length*2) == 0 do length = length*2 end
			stage.audioTick = tick+length
		end
		return tick/rate
	end

	function player:SetFilmLocale(locale)
		local stage = self.stage
		local playing = stage.playing
		if playing then self:Stop() end
		selectTrack(stage, reel, options.media, locale)
		if playing then self:Start() end
	end
	return player
end
