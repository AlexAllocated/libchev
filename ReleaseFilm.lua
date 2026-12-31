-- SPDX-License-Identifier: MIT
-- A single current short, explicitly played from patch notes. The offline
-- renderer calls this same timeline. No event frame exists until Play.
local addon, ns = ...
local Lib = ns.LibChev
local labels = {
	enUS = "Watch video",
	deDE = "Video ansehen",
	esES = "Ver vídeo",
	frFR = "Voir la vidéo",
	itIT = "Guarda il video",
	koKR = "영상 보기",
	ptBR = "Ver vídeo",
	ruRU = "Смотреть видео",
	zhCN = "观看视频",
	zhTW = "觀看影片",
}
labels.esMX = "Ver video"

local function series(version)
	return type(version) == "string" and version:match("^(%d+%.%d+)%.%d+")
end

function Lib.ReleaseFilmLabel(version, locale)
	local film = Lib.releaseFilm
	if film and series(film.version) and series(version) == series(film.version) then
		return labels[locale] or labels.enUS
	end
end

-- Fixed time steps make previews, skipped frames and replay deterministic.
-- Effect cues are edge-triggered and never burst to catch up after a stall.
function Lib.NewFilmClock(film, draw, cue, finish, offset, skipInitial)
	local index, tick, elapsed = 1, -1, offset or 0
	while film.cues[index] and (film.cues[index][1] < elapsed or (skipInitial and film.cues[index][1] == elapsed)) do
		index = index + 1
	end
	local function advance(delta)
		elapsed = math.min(film.duration, elapsed + delta)
		local frame = math.min(film.duration * film.fps - 1, math.floor(elapsed * film.fps))
		if draw and frame ~= tick then
			draw(frame / film.fps)
			tick = frame
		end
		while film.cues[index] and film.cues[index][1] <= elapsed do
			local event = film.cues[index]
			if elapsed - event[1] < .25 then cue(event[2]) end
			index = index + 1
		end
		if finish and elapsed >= film.duration then finish() end
		return elapsed
	end
	return advance
end

-- Release films provide a sprite renderer and a master/join audio driver.
-- The same VideoPlayer owns controls, seeking and cleanup for other formats.
local media = "Interface\\AddOns\\" .. addon .. "\\Media\\ReleaseFilm\\"
local active
local function renderer(film, locale)
	local words = film.captions[locale] or film.captions.enUS
	local canvas
	local sprites, lines, sx, tx = {}, {}, 0, 0
	local function sprite(name, x, y, w, h, alpha)
		sx = sx + 1
		local image = sprites[sx]
		if not image then
			image = canvas:CreateTexture(nil,"ARTWORK")
			image:SetTexture(media .. "Art.tga")
			sprites[sx] = image
		end
		local rect = film.atlas[name]
		if image.filmRect ~= rect then
			local u,v = rect[1],rect[2]
			image:SetTexCoord(u/film.width,(u+rect[3])/film.width,v/film.height,(v+rect[4])/film.height)
			image.filmRect = rect
		end
		image:SetSize(w or rect[3], h or rect[4])
		image:SetPoint("CENTER",canvas,"TOPLEFT",x,-y)
		image:SetAlpha(alpha or 1)
		image:Show()
	end
	local function caption(key, x, y, size, width, color, alpha)
		tx = tx + 1
		local line = lines[tx]
		if not line then
			line = canvas:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
			line:SetWordWrap(false)
			line:SetShadowOffset(0,0)
			lines[tx] = line
		end
		if line.key ~= key or line.size ~= size or line.limit ~= width then
			line:SetFont(STANDARD_TEXT_FONT, size, "")
			line:SetText(words[key])
			local measured = line:GetStringWidth()
			if measured > width then line:SetFont(STANDARD_TEXT_FONT, size*width/measured, "") end
			line.key, line.size, line.limit = key, size, width
		end
		line:SetTextColor(tonumber(color:sub(1,2),16)/255,tonumber(color:sub(3,4),16)/255,tonumber(color:sub(5,6),16)/255,alpha or 1)
		line:SetPoint("CENTER",canvas,"TOPLEFT",x,-y)
		line:Show()
	end

	local driver = {}
	function driver.setup(stage)
		canvas = stage.canvas
	end
	function driver.draw(stage, frame)
		sx, tx = 0, 0
		film.scene(sprite, caption, frame / film.fps, stage.subtitlesEnabled)
		for i = sx+1, #sprites do sprites[i]:Hide() end
		for i = tx+1, #lines do lines[i]:Hide() end
	end

	local handles, tick, nextJoin = {}
	local function quiet()
		for i = #handles, 1, -1 do
			if StopSound then StopSound(handles[i], 80) end
			handles[i] = nil
		end
		nextJoin = nil
	end
	local function cue(name)
		if not PlaySoundFile then return end
		local ok, handle = PlaySoundFile(media .. name .. ".ogg", "SFX")
		if ok and handle then handles[#handles+1] = handle end
	end
	function driver.stop()
		quiet()
		tick = nil
	end
	function driver.volume(stage)
		if stage.muted then
			quiet()
		elseif film.joins and stage.playing then
			nextJoin = math.max(1, math.ceil(stage.position))
		end
	end
	function driver.advance(stage, delta)
		local position = tick(delta or 0)
		if nextJoin and position >= nextJoin and position < film.duration then
			local at = math.floor(position)
			cue("Join" .. at)
			nextJoin = film.joins[at]
		end
		return position
	end
	function driver.start(stage, replay)
		local at = stage.position
		if film.joins and not stage.muted then
			-- Resume at the beginning of the interrupted second. The full master
			-- is a cue at zero. Later starts use only the bounded join clips.
			at = math.floor(at)
			if at > 0 then nextJoin = at end
		end
		tick = Lib.NewFilmClock(film, nil, function(name)
			if not stage.muted then cue(name) end
		end, nil, at, not film.joins and not replay)
		return driver.advance(stage, 0)
	end
	return driver
end

local function build(parent, film, locale)
	local window = CreateFrame("Frame", nil, parent)
	window:Hide()
	window:SetFrameStrata("FULLSCREEN_DIALOG")
	window:SetFrameLevel(parent:GetFrameLevel() + 50)
	window:SetPoint("CENTER", UIParent, "CENTER")
	window:EnableMouse(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function() window:StartMoving() end)
	window:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local p = Lib.NewVideoPlayer({
		title = addon .. " " .. film.version, width = 960, height = 540,
		duration = film.duration, fps = film.fps, sound = #film.cues > 0,
		hasSubtitles = film.hasSubtitles, translate = Lib.VideoTranslator(locale),
		driver = renderer(film, locale), dismiss = function() window:Hide() end,
	})
	p.parent, p.film, p.locale = parent, film, locale
	local shell, stage = p:Build(window)
	local width, height = 980, p:DefaultHeight(980)
	window:SetSize(width, height)
	p:Fit(width, height)
	if window.SetResizeBounds and window.StartSizing then
		local grip = CreateFrame("Button", nil, shell)
		grip:SetAllPoints(shell.gripArt)
		window:SetResizable(true)
		window:SetResizeBounds(480, p:DefaultHeight(480), 1600, p:DefaultHeight(1600))
		grip:SetScript("OnMouseDown", function(_, button)
			if button == "LeftButton" then window:StartSizing("BOTTOMRIGHT") end
		end)
		grip:SetScript("OnMouseUp", function() window:StopMovingOrSizing() end)
		window:SetScript("OnSizeChanged", function(_, w, h) p:Fit(w, h) end)
	else
		shell.gripArt:Hide()
	end
	window:SetScript("OnHide", function()
		p:Stop()
		stage.scrubbing, stage.resumeAfterScrub = false, false
		if window:IsShown() then window:Hide() end
	end)
	return p
end

function Lib.PlayReleaseFilm(parent, version, locale)
	if not Lib.ReleaseFilmLabel(version, locale) then return false end
	if not active or active.parent ~= parent or active.film ~= Lib.releaseFilm or active.locale ~= locale then
		if active then active.frame:Hide() end
		active = build(parent, Lib.releaseFilm, locale)
	end
	local window = active.frame
	window:SetScale(math.min(1, UIParent:GetWidth()*.94/window:GetWidth(), UIParent:GetHeight()*.94/window:GetHeight())
		* UIParent:GetEffectiveScale()/parent:GetEffectiveScale())
	window:Show()
	active:Play()
	return true, active
end

function Lib.CloseReleaseFilm()
	if active then active.frame:Hide() end
end
