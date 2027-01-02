local Test, Equal, Load = ...
Test("release short stays with its series and its host",function()
	local lib,other = Load(),Load()
	assert(not lib.ReleaseFilmLabel("2.4.0"))
	lib.releaseFilm={version="2.4.0"}
	Equal(lib.ReleaseFilmLabel("2.4.5","enGB"),"Watch video")
	Equal(lib.ReleaseFilmLabel("2.4.0-beta.1","frFR"),"Voir la vidéo")
	assert(not lib.ReleaseFilmLabel("2.40.0") and not other.ReleaseFilmLabel("2.4.0"))
end)

Test("film skips missed effects, never repeats a cue or redraws an idle tick",function()
	local lib=Load()
	local drawn,cues,ended={},{},false
	local tick=lib.NewFilmClock({duration=2,fps=30,cues={{0,"start"},{.2,"skip"},{1,"end"}}},
		function(t) drawn[#drawn+1]=t end, function(key) cues[#cues+1]=key end, function() ended=true end)
	tick(0);tick(.01);tick(.99)
	Equal(#drawn,2); Equal(table.concat(cues,","),"start,end")
	tick(2); assert(ended); Equal(drawn[3],59/30)
end)

Test("film plays only on request and removes its driver on hide, pause and completion",function()
	local objects,buttons,sounds={}, {}, 0
	local function noop() end
	local function create(kind)
		local f={ shown=true }
		function f:SetVertexColor(...) self.tint={...} end
		function f:SetTextColor(...) self.ink={...} end
		function f:SetColorTexture(...) self.fill={...} end
		function f:SetScript(key,value) self[key]=value end
		function f:Show() self.shown=true end
		function f:Hide() if self.shown then self.shown=false; if self.OnHide then self:OnHide() end end end
		function f:IsShown() return self.shown end
		function f:GetFrameLevel() return 10 end
		function f:GetWidth() return 1200 end
		function f:GetHeight() return 800 end
		function f:GetEffectiveScale() return 1 end
		function f:GetStringWidth() return 60 end
		function f:CreateTexture() return create("texture") end
		function f:CreateFontString() return create("font") end
		setmetatable(f,{__index=function(_,k) if k:find("^Set") or k=="RegisterForDrag" or k=="EnableMouse" or k=="Enable" or k=="Disable" then return noop end end})
		objects[#objects+1]=f
		if kind=="Button" then buttons[#buttons+1]=f end
		return f
	end
	local parent=create("parent")
	local lib=Load({CreateFrame=create,UIParent=parent,PlaySoundFile=function() sounds=sounds+1 end})
	lib.releaseFilm={version="1.1.0",cues={{0,"bell"}},captions={enUS={a="Hello"}},fps=30,duration=1,
		width=256,height=256,atlas={image={0,0,16,16}},scene=function(draw,text)
			draw("image",10,10);text("a",50,50,20,200,"FFFFFF")
		end}
	assert(not lib.PlayReleaseFilm(parent,"1.0.3"))
	Equal(#objects,1)
	local ok, player=lib.PlayReleaseFilm(parent,"1.1.0")
	assert(ok and player)
	local shell,controls,stage=player.frame,player.shell,player.stage
	assert(stage.OnUpdate); Equal(sounds,1)
	local default = controls.progress.fill
	assert(default[3]>default[1] and controls.slices[1].tint[1]<.2)
	local before, running = #objects, stage.OnUpdate
	local accent={.84,.61,.37}
	lib.SetVideoSkin({accent=accent,text={.91,.90,.88},frame={.22,.14,.19}})
	Equal(controls.slices[1].tint[1],.22)
	Equal(controls.play.glyph.tint[1],.91)
	Equal(controls.caption.ink[3],.88)
	Equal(controls.hintText.ink[1],.91)
	Equal(controls.progress.fill[1],.84)
	accent[1]=0
	local poster=create("texture")
	lib.BindVideoColor(poster,"accent")
	Equal(poster.tint[1],.84)
	local other = Load()
	local separate=create("texture")
	other.BindVideoColor(separate,"accent")
	Equal(separate.tint[1],default[1])
	lib.SetVideoSkin()
	Equal(poster.tint[1],default[1])
	Equal(controls.progress.fill[1],default[1])
	Equal(stage.OnUpdate,running)
	Equal(#objects,before+2)
	Equal(sounds,1)
	controls.play:OnClick();assert(not stage.OnUpdate)
	controls.play:OnClick();stage:OnUpdate(2);assert(not stage.OnUpdate)
	controls.mute:OnClick();controls.replay:OnClick();assert(stage.OnUpdate); Equal(sounds,1)
	local count=#objects
	shell:OnHide();assert(not stage.OnUpdate and not shell:IsShown())
	lib.PlayReleaseFilm(parent,"1.1.2");Equal(#objects,count)
	lib.CloseReleaseFilm();assert(not stage.OnUpdate and not shell:IsShown())
	local original=lib.releaseFilm
	lib.releaseFilm={version=original.version,cues=original.cues,captions=original.captions,
		fps=30,duration=4,joins={2,4,4},width=256,height=256,hasSubtitles=true,
		atlas=original.atlas,scene=original.scene}
	ok,player=lib.PlayReleaseFilm(parent,"1.1.2")
	controls,stage=player.shell,player.stage
	Equal(sounds,2);stage:OnUpdate(1.55)
	controls.play:OnClick();controls.play:OnClick()
	Equal(sounds,3);stage:OnUpdate(.9);Equal(sounds,3)
	stage:OnUpdate(.11);Equal(sounds,4)
	controls.mute:OnClick();stage:OnUpdate(.5)
	controls.mute:OnClick();stage:OnUpdate(.5);Equal(sounds,5)
	controls.replay:OnClick();Equal(sounds,6)
	stage:OnUpdate(4);Equal(sounds,6)
	assert(not stage.OnUpdate)
	controls.slider:OnMouseDown("LeftButton")
	controls.slider:OnValueChanged(2.75,true)
	controls.slider:OnMouseUp("LeftButton")
	assert(not stage.OnUpdate and not stage.ended)
	Equal(stage.position,2.75)
	controls.play:OnClick(); Equal(stage.position,2)
	controls.slider:OnMouseDown("LeftButton")
	assert(not stage.OnUpdate and stage.scrubbing)
	controls.slider:OnValueChanged(1.5,true)
	controls.slider:OnMouseUp("LeftButton")
	assert(stage.OnUpdate and not stage.scrubbing)
	controls.subtitles:OnClick(); assert(not stage.subtitlesEnabled)
	controls.close:OnClick(); assert(not stage.OnUpdate and not player.frame:IsShown())
end)

Test("patch notes show a silent clickable poster above the article",function()
	local objects, played = {}, 0
	local function frame(kind)
		local f={kind=kind}
		objects[#objects+1]=f
		function f:SetScript(key,fn) self[key]=fn end
		function f:SetTexture(path) self.path=path end
		function f:SetTexCoord(...) self.coords={...} end
		function f:SetSize(w,h) self.width,self.height=w,h end
		function f:SetText(text) self.text=text end
		function f:CreateTexture() return frame("Texture") end
		function f:CreateFontString() return frame("FontString") end
		setmetatable(f,{__index=function(_,key) if key:match("^Set") then return function() end end end})
		return f
	end
	local lib=Load({CreateFrame=frame,PlaySoundFile=function() error("unexpected sound") end})
	local owner={}
	lib.UsePatchNotes(owner,{discordURL="https://discord.gg/test"})
	assert(not owner:CreateReleaseFilmPoster())
	lib.releaseFilm={width=1024,height=1024,duration=65,atlas={art={0,256,512,288}},
		scene=function(draw,text,t)
			Equal(t,0)
			draw("art",480,270,961,541)
			text("title")
		end}
	local b=owner:CreateReleaseFilmPoster({},480,"media\\","play.tga",function() played=played+1 end)
	Equal(b.height,270)
	Equal(objects[2].path,"media\\ReleaseFilm\\Art.tga")
	Equal(objects[2].coords[3],.25)
	Equal(objects[4].path,"play.tga")
	Equal(objects[6].text,"1:05")
	assert(not b.OnUpdate)
	Equal(played,0)
	b:OnClick()
	Equal(played,1)
end)

Test("tiled reels gate sound on sheets, change tracks together and release only their own handles", function()
	local ready, now, calls, stopped, volume, cc = false, 0, {}, {}
	local function create()
		local f = {}
		f.CreateTexture, f.CreateFontString = create, create
		function f:GetFrameLevel() return 4 end
		function f:IsObjectLoaded() return ready end
		function f:GetStringWidth() return 20 end
		function f:GetStringHeight() return 10 end
		function f:SetScript(k,v) self[k] = v end
		function f:SetText(v) self.text = v end
		function f:Show() self.shown = true end
		function f:Hide() self.shown = false end
		return setmetatable(f, {__index=function(_, k) if k:match("^Set") or k=="ClearAllPoints" then return function() end end end})
	end
	local api = {
		GetTime=function() return now end,
		PlayAudioFile=function(path) calls[#calls+1]=path; return true,#calls end,
		StopAudioFile=function(id) stopped[#stopped+1]=id end,
	}
	local reel = {
		picture={width=20,height=20,fps=2,frames=8,cell=4,tiles="ABAAAABBAA",images={"ABABAAB"},
			timeline={{0,0,{1,0,0,1,1}},{2,0},{4,0,{1,2,3,2,2}}},
			roles={enUS={1},frFR={1}},pages={{"Sprite",2,2}},localePages={enUS={1},frFR={1}}},
		captions={enUS={{0,2,"Hello"}},frFR={{0,2,"Salut"}}},
		audio={prefixes={enUS="a-",frFR="b-"},duration=4,levels=2,ticksPerSecond=2,maxClipTicks=2},
	}
	local p = Load().NewTiledVideoPlayer({create=create,media="Host\\",audioAPI=api,locale="deDE",
		onVolume=function(v) volume=v end,onSubtitles=function(v) cc=v end},reel)
	local stage = p:CreateStage({})
	local regions = stage.picture.slots[1].active
	Equal(stage.captionLabel.text,"Hello")
	p:Play(); stage.advance()
	Equal(#calls,0)
	ready=true; stage.advance()
	Equal(calls[1],"Host\\CommercialAudio\\enUS\\a-2-CommercialScore.ogg")
	p:SetFilmLocale("frFR"); stage.advance()
	Equal(stopped[1],1); Equal(stage.captionLabel.text,"Salut")
	Equal(calls[2],"Host\\CommercialAudio\\frFR\\b-2-CommercialScore.ogg")
	p:Seek(1.4); stage.advance()
	assert(not stage.picture.slots[1].shown)
	Equal(calls[3],"Host\\CommercialAudio\\frFR\\b-2-003.ogg")
	now=.5; stage.advance()
	assert(stage.picture.slots[1].shown and regions==stage.picture.slots[1].active)
	Equal(calls[4],"Host\\CommercialAudio\\frFR\\b-2-004.ogg")
	p:Volume(0); p:Subtitles(false); p:Stop()
	Equal(volume,0); Equal(cc,false); Equal(#stopped,4)
	assert(not stage.OnUpdate and not stage.captionBand.shown)
end)

Test("new account intro requires the host's own reel and empty account and character data",function()
	local media={questTogetherReel=function() end,chocolateBarsReel=function() end}
	assert(not Load(nil,media,"NoPoizen").NewAccountIntro())
	assert(not Load(nil,{},"QuestTogether").NewAccountIntro())
	for _,id in ipairs({"QuestTogether","chocolatebars"}) do
		local lib=Load(nil,media,id)
		lib.releaseFilm={version="1.2.0"}
		assert(not lib.NewAccountIntro({version=1},{}))
		assert(not lib.NewAccountIntro({global={welcomeSetupComplete=false}}))
		assert(not lib.NewAccountIntro({appearanceWelcomePending=true}))
		assert(not lib.NewAccountIntro(nil,{welcomed=true}))
		assert(not lib.NewAccountIntro("bad"))
		Equal(lib.NewAccountIntro({},{}).id,id)
		local ticket=lib.NewAccountIntro()
		local calls,closed=0,0
		lib.PortfolioCinema=function(_,env)
			return function(key)
				Equal(key,id)
				calls=calls+1
				return {frame={IsVisible=function() return true end,Hide=env.introClosed}}
			end
		end
		local function start() return ticket:Start({},function() closed=closed+1 end) end
		assert(start() and start())
		ticket:Close()
		ticket:Close()
		assert(not start())
		Equal(calls,1)
		Equal(closed,1)
		local failed=lib.NewAccountIntro()
		lib.PortfolioCinema=function() return function() error("media") end,function() end end
		assert(not failed:Start({}) and not failed:Start({}))
	end
end)
