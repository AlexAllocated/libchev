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
		setmetatable(f,{__index=function(_,k) if k:find("^Set") or k=="EnableMouse" or k=="Enable" or k=="Disable" then return noop end end})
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
	assert(lib.PlayReleaseFilm(parent,"1.1.0"))
	local shell=objects[2]
	assert(shell.OnUpdate); Equal(sounds,1)
	buttons[1]:OnClick();assert(not shell.OnUpdate)
	buttons[1]:OnClick();shell:OnUpdate(2);assert(not shell.OnUpdate)
	buttons[3]:OnClick();buttons[2]:OnClick();assert(shell.OnUpdate); Equal(sounds,1)
	local count=#objects
	shell:OnHide();assert(not shell.OnUpdate and not shell:IsShown())
	lib.PlayReleaseFilm(parent,"1.1.2");Equal(#objects,count)
	lib.CloseReleaseFilm();assert(not shell.OnUpdate and not shell:IsShown())
	lib.releaseFilm.joins={2,4,4}
	lib.releaseFilm.duration=4
	buttons[3]:OnClick()
	lib.PlayReleaseFilm(parent,"1.1.2")
	Equal(sounds,2);shell:OnUpdate(1.55)
	buttons[1]:OnClick();buttons[1]:OnClick()
	Equal(sounds,3);shell:OnUpdate(.9);Equal(sounds,3)
	shell:OnUpdate(.11);Equal(sounds,4)
	buttons[3]:OnClick();shell:OnUpdate(.5)
	buttons[3]:OnClick();shell:OnUpdate(.5);Equal(sounds,5)
	buttons[2]:OnClick();Equal(sounds,6)
	shell:OnUpdate(4);Equal(sounds,6)
	assert(not shell.OnUpdate)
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
