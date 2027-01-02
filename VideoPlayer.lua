-- SPDX-License-Identifier: MIT
-- One player per presentation. Drivers own their renderer and audio format.
-- The player owns the transport, timing, widgets and active OnUpdate lifetime.
local addonName, ns = ...
local Lib = ns.LibChev
local Player = {}
Player.__index = Player
local atlas = "Interface\\AddOns\\" .. addonName .. "\\Libs\\libchev\\VideoChrome.blp"
Lib.videoChrome = atlas
local rim, header, footer = 10, 28, 39
local trackLeft = 88

-- The promo can use its host's existing catalog. Other consumers get the same hints.
local words = {
	deDE = {"Abspielen", "Pause", "Erneut abspielen", "Stummschalten", "Ton einschalten", "Schließen", "Untertitel einblenden", "Untertitel ausblenden", "Spulposition ändern", "Lautstärke"},
	esES = {"Reproducir", "Pausa", "Volver a reproducir", "Silenciar", "Activar sonido", "Cerrar", "Mostrar subtítulos", "Ocultar subtítulos", "Ir a un momento", "Volumen"},
	esMX = {"Reproducir", "Pausa", "Volver a reproducir", "Silenciar", "Activar sonido", "Cerrar", "Mostrar subtítulos", "Ocultar subtítulos", "Ir a un momento", "Volumen"},
	frFR = {"Lire", "Pause", "Revoir", "Couper le son", "Rétablir le son", "Fermer", "Afficher les sous-titres", "Masquer les sous-titres", "Choisir un moment", "Volume"},
	itIT = {"Riproduci", "Pausa", "Riproduci di nuovo", "Disattiva audio", "Attiva audio", "Chiudi", "Mostra i sottotitoli", "Nascondi i sottotitoli", "Vai a un punto", "Volume"},
	koKR = {"재생", "일시 정지", "다시 재생", "음소거", "음소거 해제", "닫기", "자막 표시", "자막 숨기기", "재생 위치 이동", "음량"},
	ptBR = {"Reproduzir", "Pausar", "Reproduzir novamente", "Silenciar", "Ativar som", "Fechar", "Mostrar legendas", "Ocultar legendas", "Ir para um momento", "Volume"},
	ruRU = {"Воспроизвести", "Пауза", "Смотреть заново", "Выключить звук", "Включить звук", "Закрыть", "Показать субтитры", "Скрыть субтитры", "Перемотать", "Громкость"},
	zhCN = {"播放", "暂停", "重新播放", "静音", "取消静音", "关闭", "显示字幕", "隐藏字幕", "跳转到指定位置", "音量"},
	zhTW = {"播放", "暫停", "重新播放", "靜音", "取消靜音", "關閉", "顯示字幕", "隱藏字幕", "跳至指定時間", "音量"},
}
local wordIndex = {}
for i, key in ipairs({"Play", "Pause", "Replay", "Mute", "Unmute", "Close", "Show subtitles", "Hide subtitles", "Seek", "Volume"}) do
	wordIndex[key] = i
end
function Lib.VideoTranslator(locale)
	local labels = words[locale]
	return function(key) return labels and labels[wordIndex[key]] or key end
end

-- Private to this embed. Only chrome is bound, never a film's own artwork.
local defaults = {
	frame = {.115, .145, .19}, button = {.245, .30, .38}, text = {.96, .975, 1},
	muted = {.76, .81, .89}, accent = {.42, .82, 1}, track = {.32, .37, .45},
}
local colors = defaults
local bindings = setmetatable({}, {__mode="k"})

local function paint(region, binding)
	local rgb = colors[binding.role]
	local ui, method = binding.ui, binding.method
	if ui then
		ui:CallOwnedUI(region, method, rgb[1], rgb[2], rgb[3])
	else
		region[method](region, rgb[1], rgb[2], rgb[3])
	end
end

-- A host can also bind its own footer labels or custom launch controls.
function Lib.BindVideoColor(region, role, method, ui)
	assert(defaults[role], "Unknown video skin role")
	local binding = {role=role, method=method or "SetVertexColor", ui=ui}
	bindings[region] = binding
	paint(region, binding)
end

-- Supply a complete or partial RGB palette. Nil restores the standard skin.
function Lib.SetVideoSkin(skin)
	local palette = {}
	for role, fallback in pairs(defaults) do
		local value = skin and skin[role] or fallback
		for i = 1, 3 do
			assert(type(value[i])=="number" and value[i]>=0 and value[i]<=1, "Invalid video skin "..role)
		end
		palette[role] = {value[1], value[2], value[3]}
	end
	colors = palette
	for region, binding in pairs(bindings) do paint(region, binding) end
end

function Lib.NewVideoPlayer(options)
	local levels = options.volumeLevels or 1
	assert(levels > 0 and options.width > 0 and options.height > 0, "Invalid video dimensions or volume levels")
	return setmetatable({options = options, driver = options.driver, step = 100 / levels,
		actionRow = options.footerHeight or 0, trackRight = levels > 1 and 254 or 182}, Player)
end

-- Managed windows can supply their own creation, ownership and navigation policy.
function Player:call(object, method, ...)
	local ui = self.options.ui
	if ui then return ui:CallOwnedUI(object, method, ...) end
	return object[method](object, ...)
end

function Player:allowed(object, dismiss)
	local ui = self.options.ui
	return not ui or ui:CanMutateOwnedUI(object, dismiss)
end

function Player:number(value)
	local ui = self.options.ui
	if ui then return ui:SafeToNumber(value) end
	return tonumber(value)
end

function Player:create(kind, parent, template)
	if self.options.create then return self.options.create(kind, parent, template) end
	return CreateFrame(kind, nil, parent, template)
end

function Player:guard(frame, control)
	if self.options.guard then self.options.guard(frame, control) end
end

local function sync(stage)
	if stage.syncControls then stage.syncControls() end
end

local function volume(value, step)
	return math.max(0, math.min(100, math.floor(value / step + .5) * step))
end

function Player:Position(seconds, force)
	local stage = self.stage
	stage.position = math.min(stage.duration, math.max(0, seconds))
	stage.ended = stage.position >= stage.duration
	local frame = math.min((self.options.frames or math.ceil(stage.duration * self.options.fps)) - 1,
		math.floor(stage.position * self.options.fps + .000001))
	if force or frame ~= stage.filmFrame then
		self.driver.draw(stage, frame)
		stage.filmFrame = frame
	end
	if self.driver.captions then self.driver.captions(stage) end
end

function Player:Stop()
	local stage = self.stage
	self.driver.stop(stage)
	stage.startedAt, stage.playing = nil, false
	if self:allowed(stage, true) then stage:SetScript("OnUpdate", nil) end
end

function Player:Start(replay)
	local stage = self.stage
	stage.playing, stage.startedAt = true, nil
	local snap = self.driver.start(stage, replay)
	if snap then self:Position(snap) end
	self:call(stage, "SetScript", "OnUpdate", stage.advance)
	sync(stage)
end

function Player:CreateStage(parent)
	local o = self.options
	local stage = self:create("Button", parent)
	self.stage, stage.videoPlayer = stage, self
	self:call(stage, "SetClipsChildren", true)
	local canvas = self:create("Frame", stage)
	self:call(canvas, "SetPoint", "TOPLEFT", stage, "TOPLEFT", 0, 0)
	self:call(canvas, "SetSize", o.width, o.height)
	stage.canvas, stage.duration, stage.position = canvas, o.duration, 0
	stage.subtitlesEnabled = o.subtitles ~= false
	stage.volume = volume(o.volume or 100, self.step)
	stage.muted = stage.volume == 0
	self.driver.setup(stage)
	stage.pictureTop = stage.pictureTop or self:call(canvas, "GetFrameLevel")
	self:call(stage, "SetScript", "OnHide", function()
		self:Stop()
		stage.scrubbing, stage.resumeAfterScrub = false, false
	end)
	self:Position(0)
	self:call(stage, "SetScript", "OnClick", function()
		if stage.ended and self:allowed(stage) then self:Play() end
	end)
	stage.advance = function(_, elapsed)
		if not stage.playing then return end
		if not self:allowed(canvas) then self:Stop(); return end
		local at = self.driver.advance(stage, elapsed)
		if at == nil then return end -- waiting for a texture or the sound handle
		self:Position(at)
		if stage.ended then self:Stop() end
		-- The final still may outlast the picture timeline. Keep the seek bar
		-- moving at the source frame rate until the audio finishes.
		local tick = math.floor(stage.position * o.fps)
		if stage.ended or stage.controlTick ~= tick then
			stage.controlTick = tick
			sync(stage)
		end
		if stage.ended and o.onFinished then o.onFinished() end
	end
	return stage
end

function Player:Cue()
	self:Stop()
	self.stage.scrubbing, self.stage.resumeAfterScrub = false, false
	self:Position(0)
	sync(self.stage)
end

function Player:Play()
	self:Cue()
	self:Start(true)
end

function Player:Toggle()
	local stage = self.stage
	if stage.scrubbing then return end
	if stage.playing then
		if self.driver.pausePosition then self:Position(self.driver.pausePosition(stage)) end
		self:Stop()
		sync(stage)
	elseif stage.ended then self:Play()
	else self:Start() end
end

function Player:Seek(seconds)
	local playing = self.stage.playing
	self:Stop()
	self:Position(seconds)
	if playing and not self.stage.ended then self:Start() else sync(self.stage) end
end

function Player:Scrub(active)
	local stage = self.stage
	if active then
		if stage.scrubbing then return end
		stage.resumeAfterScrub = stage.playing
		if stage.playing then self:Toggle() end
		stage.scrubbing = true
	else
		if not stage.scrubbing then return end
		stage.scrubbing = false
		if stage.resumeAfterScrub and not stage.ended then self:Start() end
		stage.resumeAfterScrub = false
	end
	sync(stage)
end

function Player:Subtitles(enabled)
	self.stage.subtitlesEnabled = enabled
	if self.driver.subtitles then self.driver.subtitles(self.stage, enabled) end
	self:Position(self.stage.position, true)
	sync(self.stage)
end

function Player:Volume(value)
	local stage = self.stage
	local level = volume(self:number(value) or self.options.volume or 100, self.step)
	if level == stage.volume then return end
	if level == 0 then stage.lastAudibleVolume = stage.volume end
	stage.volume, stage.muted = level, level == 0
	self.driver.volume(stage, level)
	sync(stage)
end

function Player:Mute()
	self:Volume(self.stage.muted and (self.stage.lastAudibleVolume or self.options.unmute or 100) or 0)
end

local function timestamp(seconds)
	return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

local function crop(player, texture, left, top, right, bottom)
	player:call(texture, "SetTexCoord", left / 256, right / 256, top / 256, bottom / 256)
end

local function art(player, parent, layer, role, left, top, right, bottom)
	local texture = player:call(parent, "CreateTexture", nil, layer)
	player:call(texture, "SetTexture", atlas)
	Lib.BindVideoColor(texture, role, "SetVertexColor", player.options.ui)
	crop(player, texture, left, top, right, bottom)
	return texture
end

local function solid(player, parent, layer, role, alpha)
	local texture = player:call(parent, "CreateTexture", nil, layer)
	Lib.BindVideoColor(texture, role, "SetColorTexture", player.options.ui)
	if alpha then player:call(texture, "SetAlpha", alpha) end
	return texture
end

local function glyph(player, button, cell)
	if button.cell ~= cell then
		button.cell = cell
		crop(player, button.glyph, cell, 117, cell + 24, 141)
	end
end

local function hint(player, shell, control, title)
	local function show()
		if not player:allowed(shell) then return end
		local label = title()
		player:call(shell.hintText, "SetText", label)
		local width = player:number(player:call(shell.hintText, "GetStringWidth")) or 48
		player:call(shell.hint, "SetSize", width + 16, 22)
		player:call(shell.hint, "ClearAllPoints")
		if control == shell.close then
			player:call(shell.hint, "SetPoint", "TOPRIGHT", control, "BOTTOMRIGHT", 0, -2)
		elseif control == shell.mute or control == shell.volume or control == shell.subtitles then
			player:call(shell.hint, "SetPoint", "BOTTOMRIGHT", control, "TOPRIGHT", 0, 3)
		else
			player:call(shell.hint, "SetPoint", "BOTTOMLEFT", control, "TOPLEFT", 0, 3)
		end
		shell.hintOwner = control
		player:call(shell.hint, "Show")
	end
	player:call(control, "SetScript", "OnEnter", show)
	player:call(control, "SetScript", "OnLeave", function()
		if shell.hintOwner == control and player:allowed(shell.hint, true) then
			shell.hintOwner = nil
			shell.hint:Hide()
		end
	end)
	control.refreshHint = show
end

local function button(player, frame, shell, cell, raised, width, height, action, dismiss, parent)
	local control = player:create("Button", parent or shell.transport)
	player:call(control, "SetSize", width, height)
	local wide = raised == "footer"
	local normalY, pressedY, faceWidth = wide and 40 or 2, wide and 74 or 2, wide and 86 or 33
	if raised then
		for _, face in ipairs({{"SetNormalTexture", 168, normalY}, {"SetPushedTexture", wide and 168 or 208, pressedY}}) do
			local texture = art(player, control, "BACKGROUND", "button", face[2], face[3], face[2] + faceWidth, face[3] + 30)
			player:call(texture, "SetAllPoints", control)
			player:call(control, face[1], texture)
		end
	end
	local hover = art(player, control, "ARTWORK", "accent", 168, normalY, 168 + faceWidth, normalY + 30)
	player:call(hover, "SetAllPoints", control)
	player:call(hover, "SetAlpha", .19)
	player:call(control, "SetHighlightTexture", hover, "ADD")
	if cell then
		control.glyph = art(player, control, "OVERLAY", "text", cell, 117, cell + 24, 141)
		player:call(control.glyph, "SetSize", 20, 20)
		player:call(control.glyph, "SetPoint", "CENTER", control, "CENTER", 0, 0)
	end
	player:call(control, "SetScript", "OnClick", function()
		if player:allowed(frame, dismiss) and player:allowed(control, dismiss) then
			action()
			if shell.hintOwner == control and control.refreshHint then control.refreshHint() end
		end
	end)
	player:guard(frame, control)
	return control
end

-- The wide button has a 72-pixel face inside the 86-pixel texture.
local function footerWidth(textWidth)
	return math.max(90, math.ceil((textWidth + 10) * 86 / 72))
end

local function footerButton(player, frame, shell, text, action, dismiss)
	local control = button(player, frame, shell, nil, "footer", 90, 30, action, dismiss, shell)
	control.label = player:call(control, "CreateFontString", nil, "OVERLAY", "GameFontHighlight")
	player:call(control.label, "SetPoint", "CENTER", control, "CENTER", 0, 1)
	Lib.BindVideoColor(control.label, "text", "SetTextColor", player.options.ui)
	player:call(control.label, "SetWordWrap", false)
	player:call(control.label, "SetText", text)
	local textWidth = player:number(player:call(control.label, "GetStringWidth")) or 60
	player:call(control, "SetWidth", footerWidth(textWidth))
	return control
end

function Player:Build(frame)
	local options, actionRow, volumeStep = self.options, self.actionRow, self.step
	local L = options.translate or Lib.VideoTranslator(options.locale)
	self.frame = frame
	local shell = self:create("Frame", frame)
	self:call(shell, "SetAllPoints", frame)
	shell.slices = {}
	local x, y = {0, 10, 150, 160}, {0, 28, 65, 104}
	for row = 1, 3 do
		for col = 1, 3 do
			shell.slices[#shell.slices + 1] = art(self, shell, "BACKGROUND", "frame", x[col], y[row], x[col+1], y[row+1])
		end
	end
	shell.caption = self:call(shell, "CreateFontString", nil, "OVERLAY", "GameFontNormal")
	self:call(shell.caption, "SetText", options.title)
	Lib.BindVideoColor(shell.caption, "text", "SetTextColor", options.ui)
	self:call(shell.caption, "SetWordWrap", false)
	self:call(shell.caption, "SetPoint", "TOP", shell, "TOP", 0, -7)
	local grip = art(self, shell, "OVERLAY", "muted", 150, 117, 174, 141)
	shell.gripArt = grip
	self:call(grip, "SetSize", 20, 20)
	self:call(grip, "SetPoint", "BOTTOMRIGHT", shell, "BOTTOMRIGHT", -4, 4)

	local stage = self:CreateStage(shell)
	self:call(stage, "SetPoint", "CENTER", shell, "CENTER", 0, (footer - header) / 2)
	self.shell = shell
	shell.transport = self:create("Frame", shell)
	self:call(shell.transport, "SetAllPoints", shell)
	self:call(shell.transport, "Hide")
	shell.poster = self:create("Frame", shell)
	self:call(shell.poster, "SetAllPoints", stage)
	self:call(shell.poster, "SetFrameLevel", stage.pictureTop + 2)
	local shade = solid(self, shell.poster, "BACKGROUND", "frame", .08)
	self:call(shade, "SetAllPoints", shell.poster)
	shell.launch = self:create("Button", shell.poster)
	self:call(shell.launch, "SetPoint", "CENTER", shell.poster, "CENTER", 0, 0)
	for _, face in ipairs({{"SetNormalTexture", 0}, {"SetPushedTexture", 72}, {"SetHighlightTexture", 0}}) do
		local texture = art(self, shell.launch, "ARTWORK", "accent", face[2], 186, face[2] + 68, 254)
		self:call(texture, "SetAllPoints", shell.launch)
		if face[1] == "SetHighlightTexture" then
			self:call(texture, "SetAlpha", .23)
			self:call(shell.launch, face[1], texture, "ADD")
		else
			self:call(shell.launch, face[1], texture)
		end
	end
	self:call(shell.launch, "SetScript", "OnClick", function()
		if self:allowed(shell.launch) and shell.showPoster and self:Poster(false) then
			self:Play()
		end
	end)
	self:guard(frame, shell.launch)
	local function dismiss()
		if options.dismiss then options.dismiss(frame) else self:call(frame, "Hide") end
	end
	shell.close = button(self, frame, shell, 125, true, 29, 25, dismiss, true, shell)
	self:call(shell.close, "SetPoint", "TOPRIGHT", shell, "TOPRIGHT", -6, -2)
	if options.makeFooter then options.makeFooter(frame, shell, function(text, action, dismissible)
		return footerButton(self, frame, shell, text, action, dismissible)
	end) end
	local rule = solid(self, shell.transport, "BORDER", "track", .65)
	self:call(rule, "SetPoint", "BOTTOMLEFT", shell, "BOTTOMLEFT", 13, actionRow + 2)
	self:call(rule, "SetPoint", "BOTTOMRIGHT", shell, "BOTTOMRIGHT", -13, actionRow + 2)
	self:call(rule, "SetHeight", 1)
	shell.play = button(self, frame, shell, 0, true, 35, 30, function() self:Toggle() end)
	self:call(shell.play, "SetPoint", "BOTTOMLEFT", shell, "BOTTOMLEFT", 12, actionRow + 5)
	shell.replay = button(self, frame, shell, 50, false, 30, 28, function() self:Play() end)
	self:call(shell.replay, "SetPoint", "BOTTOMLEFT", shell, "BOTTOMLEFT", 51, actionRow + 6)
	shell.mute = button(self, frame, shell, 75, false, 30, 28, function() self:Mute() end)
	local subtitles = button(self, frame, shell, nil, true, 32, 26, function()
		self:Subtitles(not stage.subtitlesEnabled)
	end)
	shell.subtitles = subtitles
	self:call(subtitles, "SetPoint", "RIGHT", shell.mute, "LEFT", -3, 0)
	local cc = self:call(subtitles, "CreateFontString", nil, "OVERLAY", "GameFontHighlightSmall")
	self:call(cc, "SetPoint", "CENTER", subtitles, "CENTER", 0, 1)
	self:call(cc, "SetText", "CC")
	Lib.BindVideoColor(cc, "text", "SetTextColor", options.ui)
	local ccUnderline = solid(self, subtitles, "OVERLAY", "accent")
	self:call(ccUnderline, "SetSize", 16, 2)
	self:call(ccUnderline, "SetPoint", "BOTTOM", subtitles, "BOTTOM", 0, 5)
	shell.time = self:call(shell.transport, "CreateFontString", nil, "OVERLAY", "GameFontHighlightSmall")
	self:call(shell.time, "SetPoint", "RIGHT", subtitles, "LEFT", -8, 0)
	Lib.BindVideoColor(shell.time, "muted", "SetTextColor", options.ui)

	local function audioSlider(maximum, step)
		local control = self:create("Slider", shell.transport)
		self:call(control, "EnableMouse", true)
		self:call(control, "SetOrientation", "HORIZONTAL")
		self:call(control, "SetHeight", 24)
		self:call(control, "SetMinMaxValues", 0, maximum)
		self:call(control, "SetValueStep", step)
		local track = solid(self, control, "BACKGROUND", "track")
		self:call(track, "SetPoint", "LEFT", control, "LEFT", 7, 0)
		self:call(track, "SetPoint", "RIGHT", control, "RIGHT", -7, 0)
		self:call(track, "SetHeight", 5)
		local thumb = art(self, control, "OVERLAY", "accent", 98, 157, 114, 173)
		self:call(thumb, "SetSize", 16, 16)
		self:call(control, "SetThumbTexture", thumb)
		return control, track
	end
	local volume
	if volumeStep < 100 then
		volume = audioSlider(100, volumeStep)
		shell.volume = volume
		self:call(volume, "SetObeyStepOnDrag", true)
		self:call(volume, "SetWidth", 70)
		self:call(volume, "SetPoint", "BOTTOMRIGHT", shell, "BOTTOMRIGHT", -18, actionRow + 8)
		self:call(shell.mute, "SetPoint", "RIGHT", volume, "LEFT", -2, 0)
		self:call(volume, "SetScript", "OnValueChanged", function(_, value, userInput)
			if userInput == false or shell.syncing or not self:allowed(stage) then return end
			self:Volume(value)
			if shell.hintOwner == volume then volume.refreshHint() end
		end)
	else
		self:call(shell.mute, "SetPoint", "BOTTOMRIGHT", shell, "BOTTOMRIGHT", -14, actionRow + 6)
	end
	if options.sound == false then self:call(shell.mute, "Hide") end
	if not options.hasSubtitles then self:call(subtitles, "Hide") end
	local slider, track = audioSlider(stage.duration, .05)
	shell.slider = slider
	self:call(slider, "SetPoint", "BOTTOMLEFT", shell, "BOTTOMLEFT", trackLeft, actionRow + 8)
	shell.progress = solid(self, slider, "BORDER", "accent")
	self:call(shell.progress, "SetPoint", "LEFT", track, "LEFT", 0, 0)
	self:call(shell.progress, "SetHeight", 3)
	self:call(slider, "SetScript", "OnValueChanged", function(_, value, userInput)
		if userInput == false or shell.syncing or not self:allowed(stage) then return end
		local seconds = self:number(value)
		if seconds then self:Seek(seconds) end
	end)
	for event, active in pairs({OnMouseDown = true, OnMouseUp = false}) do
		self:call(slider, "SetScript", event, function(_, mouse)
			if mouse == "LeftButton" and self:allowed(stage) then
				self:Scrub(active)
			end
		end)
	end
	shell.hint = self:create("Frame", shell)
	self:call(shell.hint, "SetFrameLevel", stage.pictureTop + 4)
	local paper = solid(self, shell.hint, "BACKGROUND", "frame", .98)
	self:call(paper, "SetAllPoints", shell.hint)
	shell.hintText = self:call(shell.hint, "CreateFontString", nil, "OVERLAY", "GameFontHighlightSmall")
	Lib.BindVideoColor(shell.hintText, "text", "SetTextColor", options.ui)
	self:call(shell.hintText, "SetPoint", "CENTER", shell.hint)
	self:call(shell.hint, "Hide")
	hint(self, shell, shell.play, function() return stage.playing and L("Pause") or L("Play") end)
	hint(self, shell, shell.replay, function() return L("Replay") end)
	hint(self, shell, shell.mute, function() return stage.muted and L("Unmute") or L("Mute") end)
	hint(self, shell, subtitles, function() return stage.subtitlesEnabled and L("Hide subtitles") or L("Show subtitles") end)
	hint(self, shell, shell.close, function() return L("Close") end)
	hint(self, shell, slider, function() return L("Seek") end)
	if volume then hint(self, shell, volume, function() return L("Volume") .. "  " .. stage.volume .. "%" end) end
	self:call(shell, "SetScript", "OnHide", function()
		shell.hintOwner = nil
		if self:allowed(shell.hint, true) then shell.hint:Hide() end
	end)
	stage.syncControls = function()
		glyph(self, shell.play, stage.playing and 25 or 0)
		glyph(self, shell.mute, stage.muted and 100 or 75)
		if shell.lastSubtitles ~= stage.subtitlesEnabled then
			shell.lastSubtitles = stage.subtitlesEnabled
			self:call(ccUnderline, stage.subtitlesEnabled and "Show" or "Hide")
		end
		if volume and shell.lastVolume ~= stage.volume then
			shell.lastVolume, shell.syncing = stage.volume, true
			self:call(volume, "SetValue", stage.volume)
			shell.syncing = false
		end
		if shell.lastPosition == stage.position then return end
		shell.lastPosition = stage.position
		shell.syncing = true
		self:call(slider, "SetValue", stage.position)
		shell.syncing = false
		local fraction = stage.position / stage.duration
		self:call(shell.progress, "SetWidth", math.max(.01, (shell.trackWidth or 1) * fraction))
		local second = math.floor(stage.position)
		if shell.lastSecond ~= second then
			shell.lastSecond = second
			self:call(shell.time, "SetText", timestamp(second) .. "  /  " .. timestamp(stage.duration))
		end
	end
	if not options.poster then self:Poster(false) end
	return shell, stage
end

function Player:Poster(visible)
	local shell, frame, o = self.shell, self.frame, self.options
	if visible and o.onPoster then o.onPoster(shell) end
	if shell.showPoster == visible then return true end
	local show = visible and shell.poster or shell.transport
	local hide = visible and shell.transport or shell.poster
	local focus = visible and shell.launch or shell.play
	self:call(show, "Show")
	if o.beforeHide and not o.beforeHide(hide, focus) then
		self:call(show, "Hide")
		return false
	end
	shell.showPoster, shell.hintOwner = visible, nil
	self:call(shell.hint, "Hide")
	self:call(hide, "Hide")
	if shell.widthFit and shell.heightFit then self:Fit(shell.widthFit, shell.heightFit) end
	if o.onSwitch then o.onSwitch(frame, focus) end
	return true
end

function Player:Fit(width, height)
	local o, shell, stage, actionRow = self.options, self.shell, self.stage, self.actionRow
	local page = o.page and o.page()
	if shell.widthFit == width and shell.heightFit == height and shell.fittedPoster == shell.showPoster and shell.fittedPage == page then return end
	shell.widthFit, shell.heightFit, shell.fittedPoster = width, height, shell.showPoster
	shell.fittedPage = page
	if o.fitFooter then o.fitFooter(shell, page, width, footerWidth) end
	local lowerRim = actionRow + (shell.showPoster and rim or footer)
	local x = {0, rim, width - rim, width}
	local y = {0, header, height - lowerRim, height}
	for row = 1, 3 do
		for col = 1, 3 do
			local texture = shell.slices[(row - 1) * 3 + col]
			self:call(texture, "SetPoint", "TOPLEFT", shell, "TOPLEFT", x[col], -y[row])
			self:call(texture, "SetSize", math.max(1, x[col+1] - x[col]), math.max(1, y[row+1] - y[row]))
		end
	end
	self:call(shell.caption, "SetWidth", math.max(1, width - 88))
	local sliderWidth = math.max(16, width - trackLeft - self.trackRight)
	self:call(shell.slider, "SetWidth", sliderWidth)
	shell.trackWidth, shell.lastPosition = sliderWidth - 14, nil
	stage.syncControls()
	local scale = math.min((width - rim * 2) / self.options.width, (height - header - lowerRim) / self.options.height)
	local gripSize = shell.showPoster and 11 or 20
	local gripInset = shell.showPoster and 2 or 4
	self:call(shell.gripArt, "SetSize", gripSize, gripSize)
	self:call(shell.gripArt, "SetPoint", "BOTTOMRIGHT", shell, "BOTTOMRIGHT", -gripInset, gripInset)
	self:call(stage, "SetPoint", "CENTER", shell, "CENTER", 0, (lowerRim - header) / 2)
	local launchSize = math.min(118, math.max(72, self.options.height * scale * .21))
	self:call(shell.launch, "SetSize", launchSize, launchSize)
	if scale > 0 then
		self:call(stage, "SetSize", self.options.width * scale, self.options.height * scale)
		self:call(stage.canvas, "SetScale", scale)
	end
end

function Player:DefaultWidth(maxHeight, poster, preferredWidth)
	local trim = header + (poster and rim or footer) + self.actionRow
	return math.min(preferredWidth or 960, (maxHeight - trim) * self.options.width / self.options.height + 2 * rim)
end

function Player:DefaultHeight(width, poster)
	return (width - 2 * rim) * self.options.height / self.options.width + header + (poster and rim or footer) + self.actionRow
end
