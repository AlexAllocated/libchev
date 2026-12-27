-- SPDX-License-Identifier: MIT
-- Private to the embedding addon. Controllers supply translated view models and
-- own domain checks, network consent, lifetime and any saved settings.
local _, ns = ...
local unpack = unpack or table.unpack
local Lib = assert(ns.LibChev)
local function Keys(t)
	local result = {}
	for k in pairs(t) do result[#result + 1] = k end
	table.sort(result)
	return result
end
function Lib.DiagnosticValue(v, allowed)
	if not Lib.CanAccess(v) then return "inaccessible" end
	if type(v) == "number" and v == v and math.abs(v) < 1e12 then
		return v == math.floor(v) and tostring(v) or string.format("%.3f", v)
	end
	if type(v) == "boolean" or (type(v) == "string" and allowed and allowed[v] == true) then return tostring(v) end
	return "unknown"
end

-- Keys must be developer-owned constants. Never accept foreign keys as labels.
function Lib.CaptureDiagnosticChecks(owner, checks, encode)
	local result = {}
	for key, check in pairs(checks) do
		local out = {}
		local ok = pcall(function()
			check(owner, out)
			for field, value in pairs(out) do result[field] = encode(field, value) end
		end)
		if not ok then result["fault." .. key] = "true" end
	end
	return result
end

function Lib.NewSupportReport(header, footer)
	local lines, bytes, omitted = {}, 0, 0
	local function Line(value, limit)
		if type(value) ~= "string" or value:find("[%c]") or bytes + #value + 1 > math.min(limit or 32600, 32600) then
			omitted = omitted + 1
			return
		end
		lines[#lines + 1], bytes = value, bytes + #value + 1
	end
	local function Section(prefix, data, previous, limit)
		for _, key in ipairs(Keys(data)) do
			if not previous or previous[key] ~= data[key] then Line(prefix .. key .. "=" .. data[key], limit) end
		end
	end
	Line(header)
	return {
		line = Line, section = Section,
		finish = function()
			local endLine = "omitted=" .. omitted .. "\n"
			return table.concat(lines, "\n") .. "\n" .. endLine .. footer .. " lines=" .. (#lines + 2)
				.. " bytesBeforeEnd=" .. (bytes + #endLine)
		end,
	}
end

function Lib.DiagnosticProgress(checks)
	local done = 0
	for _, c in ipairs(checks) do
		if c.status ~= "pending" and c.status ~= "running" then done = done + 1 end
	end
	return done, #checks
end

-- All pages share a scroll area, stable control pool and footer. No global UI,
-- chat fallback, clipboard access or native event registration.
function Lib.NewDiagnosticWizard(policy)
	local controller = {}
	local function Allowed(f)
		return policy.allowed(f) == true
	end
	local function Create(kind, parent, template)
		return policy.createFrame(kind, nil, parent, template)
	end
	local function Label(parent, font)
		local text = parent:CreateFontString(nil, "OVERLAY", font)
		text:SetJustifyH("LEFT")
		text:SetWordWrap(true)
		return text
	end
	local function Height(text)
		return math.max(16, math.ceil(text:GetStringHeight()))
	end
	local function MakeWindow()
		local f = policy.createWindow()
		if not f or not Allowed(f) then return end
		f.rows, f.actions = {}, {}
		f.close = Create("Button", f, "UIPanelCloseButton")
		f.close:SetPoint("TOPRIGHT", -18, -9)
		f.close:SetScript("OnClick", policy.close)
		f.head = Label(f, "GameFontNormalLarge")
		f.body = Label(f, "GameFontHighlight")
		f.track = f:CreateTexture(nil, "ARTWORK")
		f.fill = f:CreateTexture(nil, "OVERLAY")
		f.scroll = Create("ScrollFrame", f)
		f.content = Create("Frame", f.scroll)
		f.scroll:SetScrollChild(f.content)
		local function Scroll(value)
			if not Allowed(f) then return end
			f.offset = math.max(0, math.min(f.maximum or 0, value))
			f.scroll:SetVerticalScroll(f.offset)
			if policy.syncScroll then policy.syncScroll(f, f.offset) end
		end
		f.scrollTo = Scroll
		if policy.scrollBar then policy.scrollBar(f, Scroll) end
		f.scroll:EnableMouseWheel(true)
		f.scroll:SetScript("OnMouseWheel", function(_, delta) Scroll((f.offset or 0) - delta * 42) end)
		f.box = Create("EditBox", f.content)
		f.box:SetMultiLine(true)
		f.box:SetAutoFocus(false)
		f.box:SetMaxLetters(0)
		f.box:SetFontObject("ChatFontNormal")
		f.box:SetPoint("TOPLEFT", 6, -4)
		f.box:SetScript("OnEscapePressed", function(box) box:ClearFocus() end)
		f.box:SetScript("OnTextChanged", function(box, input)
			if input and Allowed(f) then box:SetText(f.copyText or ""); box:HighlightText() end
		end)
		f.box:Hide()
		for i = 1, 3 do
			local b = Create("Button", f, "UIPanelButtonTemplate")
			b:SetScript("OnClick", function()
				if Allowed(f) and b.action and f:IsShown() then b.action() end
			end)
			f.actions[i] = b
		end
		if policy.guard then policy.guard(f, f.actions) end
		return f
	end
	local function Ink(label, rgb, light)
		label:SetTextColor(unpack(rgb))
		label:SetShadowColor(0, 0, 0, light and 0 or .75)
	end
	local function Shade(r, over)
		local v = r.light and 1 or 0
		r.fill:SetColorTexture(v, v, v, over and .34 or r.selected and .20 or .075)
	end
	local function Row(f, i)
		if f.rows[i] then return f.rows[i] end
		local r = Create("Button", f.content)
		r.fill = r:CreateTexture(nil, "BACKGROUND")
		r.fill:SetAllPoints()
		r.rim = r:CreateTexture(nil, "BORDER")
		r.rim:SetPoint("TOPLEFT")
		r.rim:SetPoint("BOTTOMLEFT")
		r.rim:SetWidth(3)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetPoint("LEFT", 13, 0)
		r.title = Label(r, "GameFontNormal")
		r.info = Label(r, "GameFontHighlightSmall")
		r.shine = r:CreateTexture(nil, "HIGHLIGHT")
		-- Highlight the edge, keeping the highlight layer off the text.
		r.shine:SetPoint("TOPRIGHT")
		r.shine:SetPoint("BOTTOMRIGHT")
		r.shine:SetWidth(4)
		r:SetHighlightTexture(r.shine)
		r:SetScript("OnClick", function()
			if Allowed(f) and r.action and f:IsShown() and r:IsShown() then r.action() end
		end)
		r:SetScript("OnEnter", function()
			if not Allowed(f) then return end
			r.over = true
			Shade(r, true)
			local y = f.scroll:GetVerticalScroll()
			if r.top < y then f.scrollTo(r.top)
			elseif r.top + r:GetHeight() > y + f.scroll:GetHeight() then
				f.scrollTo(r.top + r:GetHeight() - f.scroll:GetHeight())
			end
		end)
		r:SetScript("OnLeave", function()
			r.over = nil
			if Allowed(f) then Shade(r, false) end
		end)
		if policy.guard then policy.guard(f, {r}) end
		f.rows[i] = r
		return r
	end
	local function LayoutRow(f, i, item, width, left, y, theme)
		local r = Row(f, i)
		local color = theme[item.tone] or theme.body
		local size = item.icon and 32 or 0
		r.action, r.top = item.action, y
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", f.content, "TOPLEFT", left, -y)
		r.light, r.selected = theme.light, item.selected
		Shade(r, r.over)
		r.shine:SetColorTexture(color[1], color[2], color[3], 1)
		r.rim:SetColorTexture(color[1], color[2], color[3], item.selected and 1 or .46)
		if item.icon then
			r.icon:SetTexture(item.icon)
			r.icon:SetSize(size, size)
			r.icon:SetTexCoord(.07, .93, .07, .93)
			r.icon:Show()
		else r.icon:Hide() end
		r.title:SetPoint("TOPLEFT", size > 0 and 56 or 14, -10)
		Ink(r.title, color, theme.light)
		r.title:SetWidth(width - (size > 0 and 70 or 30))
		r.title:SetText(item.title)
		local h = Height(r.title) + 20
		if item.info and item.info ~= "" then
			r.info:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
			r.info:SetWidth(r.title:GetWidth())
			Ink(r.info, theme.body, theme.light)
			r.info:SetText(item.info)
			r.info:Show()
			h = h + Height(r.info) + 4
		else r.info:Hide() end
		r:SetSize(width, math.max(size + 16, h))
		r:Show()
		return r
	end
	function controller:Show(page)
		if not Allowed(self.window) then return false end
		local f = self.window or MakeWindow()
		if not f then return false end
		self.window = f
		local theme, width = policy.theme(), f.contentWidth
		local reset = page.id ~= f.page or not f:IsShown()
		f.page = page.id
		f.head:SetPoint("TOPLEFT", f.contentInset, -f.contentTop)
		f.head:SetWidth(width)
		Ink(f.head, theme.heading, theme.light)
		f.head:SetText(page.title)
		f.body:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -7)
		f.body:SetWidth(width)
		Ink(f.body, theme.body, theme.light)
		f.body:SetText(page.body)
		local y = f.contentTop + Height(f.head) + Height(f.body) + 24
		if page.progress then
			f.track:SetPoint("TOPLEFT", f.contentInset, -y)
			f.track:SetSize(width, 5)
			local base = theme.light and 1 or 0
			f.track:SetColorTexture(base, base, base, .32)
			f.fill:SetPoint("TOPLEFT", f.track)
			f.fill:SetSize(math.max(1, width * page.progress), 5)
			f.fill:SetColorTexture(unpack(theme.success))
			f.track:Show()
			f.fill:SetShown(page.progress > 0)
			y = y + 18
		else f.track:Hide(); f.fill:Hide() end
		local w = width - 22
		f.scroll:SetPoint("TOPLEFT", f.contentInset, -y)
		local actions = page.actions
		local bottom = f.contentBottom
		f.scroll:SetSize(w, math.max(78, f:GetHeight() - y - bottom - 48))
		if f.scrollBar then f.scrollBar:SetHeight(f.scroll:GetHeight()) end
		local height, columns = 0, page.columns or 1
		local rw = (w - (columns - 1) * 10) / columns
		for i = 1, #page.rows, columns do
			local h = 0
			for n = i, math.min(i + columns - 1, #page.rows) do
				local r = LayoutRow(f, n, page.rows[n], rw, (n - i) * (rw + 10), height, theme)
				h = math.max(h, r:GetHeight())
			end
			for n = i, math.min(i + columns - 1, #page.rows) do f.rows[n]:SetHeight(h) end
			height = height + h + 7
		end
		for i = #page.rows + 1, #f.rows do f.rows[i].action = nil; f.rows[i]:Hide() end
		if page.report then
			f.copyText = page.report
			f.box:SetWidth(w - 16)
			Ink(f.box, theme.body, theme.light)
			f.box:SetText(page.report)
			f.box:Show()
			height = math.max(f.scroll:GetHeight(), f.box:GetHeight() + 12)
		else
			if f.copyText then f.box:ClearFocus(); f.box:SetText(""); f.copyText = nil end
			f.box:Hide()
		end
		f.content:SetSize(w, math.max(1, height))
		f.maximum = math.max(0, height - f.scroll:GetHeight())
		f.scrollTo(reset and 0 or f.offset or 0)
		local aw = math.min(260, (width - 10 * (#actions - 1)) / #actions)
		for i, b in ipairs(f.actions) do
			local spec = actions[i]
			b.action = spec and spec.action
			if spec then
				b:SetSize(aw, 30)
				b:SetPoint("BOTTOMRIGHT", -f.contentInset - (#actions - i) * (aw + 10), bottom)
				b:SetText(spec.title)
				b:SetEnabled(spec.enabled ~= false)
				b:Show()
			else b:Hide() end
		end
		if policy.fit then policy.fit(f) end
		f:Show()
		if reset then f:Raise() end
		if policy.present then policy.present(f, page, reset) end
		if page.report then f.box:SetFocus(); f.box:HighlightText() end
		return true
	end
	return controller
end
