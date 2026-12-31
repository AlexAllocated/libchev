-- SPDX-License-Identifier: MIT
-- A single current short, explicitly played from patch notes. The offline
-- renderer calls this same timeline. No event frame exists until Play.
local addon, ns = ...
local Lib = ns.LibChev
local labels = {
	enUS = {"Watch video", "Pause", "Play", "Replay", "Mute", "Sound", "Close"},
	deDE = {"Video ansehen", "Pause", "Weiter", "Nochmal", "Stumm", "Ton", "Schließen"},
	esES = {"Ver vídeo", "Pausa", "Seguir", "Repetir", "Silenciar", "Sonido", "Cerrar"},
	frFR = {"Voir la vidéo", "Pause", "Lecture", "Revoir", "Couper le son", "Son", "Fermer"},
	itIT = {"Guarda il video", "Pausa", "Riprendi", "Rivedi", "Silenzia", "Audio", "Chiudi"},
	koKR = {"영상 보기", "일시 정지", "재생", "다시 보기", "음소거", "소리", "닫기"},
	ptBR = {"Ver vídeo", "Pausar", "Reproduzir", "Rever", "Silenciar", "Som", "Fechar"},
	ruRU = {"Смотреть видео", "Пауза", "Продолжить", "Повторить", "Без звука", "Звук", "Закрыть"},
	zhCN = {"观看视频", "暂停", "播放", "重播", "静音", "声音", "关闭"},
	zhTW = {"觀看影片", "暫停", "播放", "重播", "靜音", "聲音", "關閉"},
}
labels.esMX = {"Ver video", "Pausa", "Seguir", "Repetir", "Silenciar", "Sonido", "Cerrar"}

local function series(version)
	return type(version) == "string" and version:match("^(%d+%.%d+)%.%d+")
end

function Lib.ReleaseFilmLabel(version, locale)
	local film = Lib.releaseFilm
	if film and series(film.version) and series(version) == series(film.version) then
		return (labels[locale] or labels.enUS)[1]
	end
end

-- Fixed time steps make previews, skipped frames and replay deterministic.
-- Effect cues are edge-triggered and never burst to catch up after a stall.
function Lib.NewFilmClock(film, draw, cue, finish)
	local index, tick, elapsed = 1, -1, 0
	local function advance(delta)
		elapsed = math.min(film.duration, elapsed + delta)
		local frame = math.min(film.duration * film.fps - 1, math.floor(elapsed * film.fps))
		if frame ~= tick then
			draw(frame / film.fps)
			tick = frame
		end
		while film.cues[index] and film.cues[index][1] <= elapsed do
			local event = film.cues[index]
			if elapsed - event[1] < .25 then cue(event[2]) end
			index = index + 1
		end
		if elapsed >= film.duration then finish() end
		return elapsed
	end
	return advance
end

local media = "Interface\\AddOns\\" .. addon .. "\\Media\\ReleaseFilm\\"
local player
local function build(parent, film, locale, ui)
	local shell = CreateFrame("Frame", nil, parent)
	shell:Hide()
	shell:SetFrameStrata("FULLSCREEN_DIALOG")
	shell:SetFrameLevel(parent:GetFrameLevel() + 50)
	shell:SetSize(960, 606)
	shell:SetPoint("CENTER", UIParent, "CENTER")
	shell:EnableMouse(true)
	local bg = shell:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(.04,.036,.065,1)
	local stage = CreateFrame("Frame", nil, shell)
	stage:SetSize(960,540)
	stage:SetPoint("TOP")
	stage:SetClipsChildren(true)
	local progress = shell:CreateTexture(nil, "ARTWORK")
	progress:SetColorTexture(1,.76,.29,1)
	progress:SetPoint("TOPLEFT",0,-540)
	progress:SetHeight(4)
	local words = film.captions[locale] or film.captions.enUS
	local sprites, lines, sx, tx = {}, {}, 0, 0
	local function sprite(name, x, y, w, h, alpha)
		sx = sx + 1
		local image = sprites[sx]
		if not image then
			image = stage:CreateTexture(nil,"ARTWORK")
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
		image:SetPoint("CENTER",stage,"TOPLEFT",x,-y)
		image:SetAlpha(alpha or 1)
		image:Show()
	end
	local function caption(key, x, y, size, width, color, alpha)
		tx = tx + 1
		local line = lines[tx]
		if not line then
			line = stage:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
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
		line:SetPoint("CENTER",stage,"TOPLEFT",x,-y)
		line:Show()
	end
	local function draw(t)
		sx,tx = 0,0
		film.scene(sprite,caption,t)
		for i=sx+1,#sprites do sprites[i]:Hide() end
		for i=tx+1,#lines do lines[i]:Hide() end
	end
	local function button(x, title)
		local control = CreateFrame("Button", nil, shell, "UIPanelButtonTemplate")
		control:SetPoint("BOTTOMLEFT", x, 10)
		control:SetSize(210,40)
		control:SetText(title)
		return control
	end
	local pause, replay, sound, close = button(14,ui[2]), button(254,ui[4]), button(494,ui[5]), button(736,ui[7])
	local advance, running, finished, muted
	local handles = {}
	local function quiet()
		for i=#handles,1,-1 do
			if StopSound then StopSound(handles[i],80) end
			handles[i] = nil
		end
	end
	local function cue(name)
		if muted or not PlaySoundFile then return end
		local ok, id = PlaySoundFile(media .. name .. ".ogg","SFX")
		if ok and id then handles[#handles+1] = id end
	end
	-- The master is uninterrupted on a normal play. WoW cannot seek an Ogg,
	-- so after pause or mute use the compiler's bounded set of re-entry clips.
	local position, nextJoin
	local function update(_,delta)
		position = advance(delta)
		if nextJoin and position >= nextJoin and position < film.duration and not muted then
			local at = math.floor(position)
			cue("Join"..at)
			nextJoin = film.joins[at]
		end
		progress:SetWidth(math.max(1,960*position/film.duration))
	end
	local function play(active)
		running = active
		shell:SetScript("OnUpdate",active and update or nil)
		pause:SetText(active and ui[2] or ui[3])
		if not active then quiet() end
	end
	local function finish()
		finished = true
		play(false)
		pause:Disable()
	end
	local function start()
		quiet()
		finished, nextJoin = false, nil
		pause:Enable()
		advance = Lib.NewFilmClock(film, draw, cue, finish)
		shell:SetScale(math.min(1, UIParent:GetWidth()*.94/960, UIParent:GetHeight()*.94/606)
			* UIParent:GetEffectiveScale()/parent:GetEffectiveScale())
		shell:Show()
		play(true)
		update(nil,0)
	end
	pause:SetScript("OnClick",function()
		if finished then return end
		play(not running)
		if running and film.joins then
			-- Replay from the beginning of the interrupted second. A player
			-- pausing during a voice line should never miss the end of it.
			local at = math.floor(position)
			nextJoin = at > 0 and at or nil
			advance = Lib.NewFilmClock(film, draw, cue, finish)
			update(nil,at)
		end
	end)
	replay:SetScript("OnClick",start)
	sound:SetShown(#film.cues > 0)
	sound:SetScript("OnClick",function()
		muted = not muted
		if muted then
			quiet()
			nextJoin = nil
		elseif film.joins and running then
			nextJoin = math.max(1, math.ceil(position))
		end
		sound:SetText(muted and ui[6] or ui[5])
	end)
	close:SetScript("OnClick",function() shell:Hide() end)
	shell:SetScript("OnHide",function()
		play(false)
		if shell:IsShown() then shell:Hide() end
	end)
	return {parent=parent, frame=shell, start=start, controls={pause,replay,sound,close}}
end

function Lib.PlayReleaseFilm(parent, version, locale)
	if not Lib.ReleaseFilmLabel(version, locale) then return false end
	if not player or player.parent ~= parent then
		if player then player.frame:Hide() end
		player = build(parent, Lib.releaseFilm, locale, labels[locale] or labels.enUS)
	end
	player.start()
	return true
end

function Lib.CloseReleaseFilm()
	if player then player.frame:Hide() end
end
