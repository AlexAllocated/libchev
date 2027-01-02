-- SPDX-License-Identifier: MIT
-- Evergreen films use the standard player in a separate window. The host
-- owns its media, player cache and dismissal. No login or patch-note state.
local addon, host = ...
local Lib = host.LibChev
local base = "Interface\\AddOns\\"..addon.."\\Media\\"
Lib.portfolioMedia = base.."Portfolio\\"

local function audio()
	return {
		GetTime = function() return GetTime() end,
		PlayAudioFile = function(path)
			if PlaySoundFile and StopSound then return PlaySoundFile(path,"SFX") end
		end,
		StopAudioFile = function(handle) if StopSound then StopSound(handle,40) end end,
	}
end

-- The illustrated 30 Hz reel is a sequence of complete frames. A pose is
-- six base-90 pairs (atlas index, position, size, angle) and one alpha digit.
local function pair(a,b) return (a-35)*90+b-35 end
local function illustrated(opts)
	local reel = host.questTogetherReel()
	local path = opts.questPath or Lib.portfolioMedia.."QuestFilm\\"
	local api = opts.audio or audio()
	local sprites, layers = {}, {}
	local caption, backing, cue, handle, join
	local function sprite(canvas,i)
		local plane = math.floor((i-1)/16)
		if not layers[plane] then
			local layer = opts.create("Frame",canvas)
			layer:SetAllPoints(canvas)
			layer:SetFrameLevel(canvas:GetFrameLevel()+plane+1)
			layers[plane]=layer
		end
		local r = layers[plane]:CreateTexture(nil,"ARTWORK",nil,(i-1)%16-8)
		if r.SetSnapToPixelGrid then r:SetSnapToPixelGrid(false) end
		if r.SetTexelSnappingBias then r:SetTexelSnappingBias(0) end
		sprites[i]=r
		return r
	end
	local function quiet()
		if handle then api.StopAudioFile(handle) end
		handle,join=nil,nil
	end
	local function startAt(second)
		local name = second==0 and "Master" or "Join"..second
		local ok,id = api.PlayAudioFile(path..name..".ogg")
		handle = ok and id or nil
		join = second>0 and second+4-second%4 or nil
	end
	local driver = {stop=quiet}
	function driver.start(stage)
		if stage.muted then return stage.position end
		local second = math.floor(stage.position)
		startAt(second)
		return second
	end
	function driver.advance(stage,elapsed)
		local at = stage.position+elapsed
		if join and at>=join and at<stage.duration then startAt(math.floor(at)) end
		return at
	end
	function driver.volume(stage)
		if stage.muted then quiet() elseif stage.playing then join=math.ceil(stage.position) end
	end
	function driver.setup(stage)
		local band = opts.create("Frame",stage.canvas)
		stage.pictureTop=stage.canvas:GetFrameLevel()+6
		band:SetFrameLevel(stage.pictureTop)
		band:SetAllPoints(stage.canvas)
		caption=band:CreateFontString(nil,"OVERLAY","GameFontNormalLarge")
		caption:SetPoint("BOTTOM",band,"BOTTOM",0,7)
		if caption.SetFont and STANDARD_TEXT_FONT then caption:SetFont(STANDARD_TEXT_FONT,30,"") end
		caption:SetTextColor(1,1,1)
		caption:SetWordWrap(false)
		backing=band:CreateTexture(nil,"BACKGROUND")
		backing:SetColorTexture(.025,.018,.04,.92)
		backing:SetPoint("BOTTOM",band,"BOTTOM",0,1)
		backing:Hide()
	end
	function driver.captions(stage)
		local value
		if stage.subtitlesEnabled then
			for _,line in ipairs(reel.captions) do
				if line[1]>stage.position then break end
				if stage.position<line[2] then value=line[3]; break end
			end
		end
		if cue==value then return end
		cue=value
		caption:SetText(value or "")
		if value then backing:SetSize(caption:GetStringWidth()+32,43) end
		backing:SetShown(value~=nil)
	end
	function driver.draw(stage,n)
		local poses = reel.frames[n+1]
		local used = 0
		for i=1,#poses,13 do
			used=used+1
			local r = sprites[used] or sprite(stage.canvas,used)
			local a,b,c,d,e,f,g,h,j,k,l,m,v = poses:byte(i,i+12)
			local rect=reel.atlas[pair(a,b)+1]
			if r.rect~=rect then
				if not r.rect or r.rect[1]~=rect[1] then r:SetTexture(path.."Scene"..rect[1]..".blp") end
				r:SetTexCoord(rect[2],rect[3],rect[4],rect[5])
				r.rect,r.angle=rect,nil
			end
			r:SetPoint("CENTER",stage.canvas,"TOPLEFT",pair(c,d)/2-1024,1024-pair(e,f)/2)
			r:SetSize(pair(g,h)/2,pair(j,k)/2)
			local angle=pair(l,m)-1800
			if r.angle~=angle then r:SetRotation(angle*math.pi/1800); r.angle=angle end
			r:SetAlpha((v-35)/89)
			r:Show()
		end
		for i=used+1,#sprites do sprites[i]:Hide() end
	end
	return driver
end

local function playerFor(id,env)
	local options = {translate=Lib.VideoTranslator(env.locale),create=env.create,guard=env.guard}
	if id=="QuestTogether" then
		options.title="QuestTogether  -  Everybody Got the Quest?"
		options.width,options.height,options.fps,options.duration=1600,900,30,91
		options.sound,options.hasSubtitles,options.subtitles=true,true,false
		options.driver=illustrated(env)
		return Lib.NewVideoPlayer(options)
	end
	assert(id=="chocolatebars","Missing portfolio film")
	options.title="ChocolateBars"
	if env.chocolate then return env.chocolate(options) end
	options.media = Lib.portfolioMedia.."BarFilm\\"
	options.locale, options.audioAPI = env.locale, env.audio or audio()
	return Lib.NewTiledVideoPlayer(options, host.chocolateBarsReel())
end

function Lib.PortfolioCinema(parent,env)
	local cache, active = {}
	local function build(id)
		local player=playerFor(id,env)
		local window=env.newWindow and env.newWindow(parent) or env.create("Frame",parent)
		window:Hide()
		window:SetFrameStrata("FULLSCREEN_DIALOG")
		window:SetFrameLevel(parent:GetFrameLevel()+50)
		window:SetPoint("CENTER",env.screen,"CENTER")
		window:EnableMouse(true)
		window:SetClampedToScreen(true)
		window:SetMovable(true)
		window:RegisterForDrag("LeftButton")
		window:SetScript("OnDragStart",function() window:StartMoving() end)
		window:SetScript("OnDragStop",function() window:StopMovingOrSizing() end)
		local shell=player:Build(window)
		if env.introClosed then
			window.close=shell.close
			-- Only the first-run host advances to setup at the final frame.
			-- Ordinary portfolio and patch-note players keep their replay screen.
			local advance=player.stage.advance
			player.stage.advance=function(stage,elapsed)
				advance(stage,elapsed)
				if stage.ended then window:Hide() end
			end
		end
		local width=id=="QuestTogether" and 980 or 816
		window:SetSize(width,player:DefaultHeight(width))
		player:Fit(window:GetWidth(),window:GetHeight())
		if window.SetResizeBounds and window.StartSizing then
			local grip=env.create("Button",shell)
			grip:SetAllPoints(shell.gripArt)
			window:SetResizable(true)
			window:SetResizeBounds(480,player:DefaultHeight(480),1600,player:DefaultHeight(1600))
			grip:SetScript("OnMouseDown",function(_,key)
				if key=="LeftButton" then window:StartSizing("BOTTOMRIGHT") end
			end)
			grip:SetScript("OnMouseUp",function() window:StopMovingOrSizing() end)
			window:SetScript("OnSizeChanged",function(_,w,h) player:Fit(w,h) end)
		else shell.gripArt:Hide() end
		window:SetScript("OnHide",function()
			player:Stop()
			player.stage.scrubbing,player.stage.resumeAfterScrub=false,false
			if active==player then
				active=nil
				if env.introClosed then env.introClosed() end
			end
		end)
		return player
	end
	local function stop()
		if active then active.frame:Hide() end
	end
	local function play(id)
		stop()
		local screen=env.screen
		cache[id]=cache[id] or build(id)
		active=cache[id]
		local window=active.frame
		local scale=math.min(1,screen:GetWidth()*.94/window:GetWidth(),screen:GetHeight()*.94/window:GetHeight())
		window:SetScale(scale*screen:GetEffectiveScale()/parent:GetEffectiveScale())
		window:Show()
		window:Raise()
		active:Play()
		if env.present then env.present(window,active.shell) end
		return active
	end
	return play,stop
end

-- Capture eligibility before the host populates its normal saved variables.
-- A profile, character, version or unfinished preset is never an install marker.
-- Keep this ticket in the host's session only, never in its account table.
local function blank(saved)
	return saved==nil or (type(saved)=="table" and next(saved)==nil)
end

function Lib.NewAccountIntro(account,character)
	if not blank(account) or not blank(character) then return end
	local id
	if addon:lower()=="questtogether" and type(host.questTogetherReel)=="function" then id="QuestTogether"
	elseif addon:lower()=="chocolatebars" and type(host.chocolateBarsReel)=="function" then id="chocolatebars"
	else return end
	local intro={id=id}
	function intro:Close()
		if self.player then self.player.frame:Hide() end
	end
	function intro:Start(env,resume)
		if self.attempted then return self.player~=nil end
		self.attempted=true
		env.introClosed=function()
			if not self.player then return end
			self.player=nil
			resume()
		end
		local play,stop=Lib.PortfolioCinema(env.screen,env)
		local ok,result=pcall(play,id)
		if not ok then
			pcall(stop)
			return false,result
		end
		if not result.frame:IsVisible() then stop(); return false end
		self.player=result
		return true
	end
	return intro
end
