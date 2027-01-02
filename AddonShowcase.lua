-- SPDX-License-Identifier: MIT
-- An optional, on-demand settings card. All regions belong to the host. No
-- registry, loading the featured addon, SavedVariables or chat/link handlers.
local _, ns = ...
local Lib = assert(ns.LibChev)
local listings = {
	chocolatebars = { title = "ChocolateBars", command = "/chocolatebars", slug = "chocolatebars" },
	QuestTogether = { title = "QuestTogether", command = "/questtogether pql", slug = "questtogether" },
}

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
