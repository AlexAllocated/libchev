-- SPDX-License-Identifier: MIT
-- Selection is temporary. Only the host can commit a bundle to a live profile.
local _, ns = ...
local Lib = assert(ns.LibChev)
local Chooser = {}
Chooser.__index = Chooser

function Lib.NewPresetChooser(policy)
	local byID = {}
	for i, entry in ipairs(policy.definitions) do
		assert(type(entry.id) == "string" and not byID[entry.id], "Invalid or duplicate preset")
		byID[entry.id] = i
	end
	assert(byID[policy.default], "Missing default preset")
	return setmetatable({ policy = policy, byID = byID }, Chooser)
end

-- Compare only managed settings. An explicit false (including an absent
-- option normalized to false by the host) is a meaningful part of a bundle.
function Chooser:Match()
	local p = self.policy
	for _, entry in ipairs(p.definitions) do
		local same = true
		for key, value in pairs(p.values(entry.id)) do
			if p.read(key) ~= value then same = false; break end
		end
		if same then return entry.id, entry.title end
	end
	return nil, p.custom
end

function Chooser:Begin(frame, profile)
	local p = self.policy
	local first = p.pending()
	frame.profile, frame.finishDefault, frame.expandedPreset = profile, nil, nil
	frame.selected = first and p.default or self:Match()
	if not frame.selected and not p.allowUnselected then frame.selected = p.default end
	return first
end

-- The host supplies styled buttons, optional details buttons and a layout
-- callback. Keep the preview on the card so reopening never builds it twice.
function Chooser:BindCards(frame, view)
	frame.cards = {}
	for i, entry in ipairs(self.policy.definitions) do
		local card = view.create(entry, i)
		card.id, card.baseTitle, card.summary = entry.id, entry.title, entry.description
		frame.cards[i] = card
		if view.preview then view.preview(card, entry) end
		card:SetScript("OnClick", function() self:Select(frame, i) end)
		if card.expand then
			card.expand:SetScript("OnClick", function()
				self:Expand(frame, i, frame.expandedPreset ~= card.id)
			end)
		end
	end
	frame.presetView = view
end

function Chooser:Select(frame, index)
	local card = frame.cards[index]
	if not card or not self.policy.ready(frame) then return false end
	frame.selected = card.id
	frame.presetView.layout()
	if frame.presetView.reveal then frame.presetView.reveal(card) end
	return true
end

function Chooser:Expand(frame, index, open)
	local card = frame.cards[index]
	if not card or not card.expand or not self.policy.ready(frame) then return false end
	frame.expandedPreset = open and card.id or nil
	frame.presetView.layout()
	if frame.presetView.details then frame.presetView.details(card) end
	return true
end

function Chooser:Navigate(frame, key)
	local index = self.byID[frame.selected] or 1
	local columns = self.policy.columns or 1
	if key == "UP" or key == "DOWN" then
		index = index + (key == "UP" and -columns or columns)
	elseif key == "LEFT" or key == "RIGHT" then
		if columns == 1 then return self:Expand(frame, index, key == "RIGHT") end
		index = index + (key == "LEFT" and -1 or 1)
	else return false end
	return self:Select(frame, math.max(1, math.min(#frame.cards, index)))
end

function Chooser:Apply(frame, future)
	local p = self.policy
	if not self.byID[frame.selected] or not p.ready(frame) then return false end
	return p.commit(frame.selected, future)
end

-- A deliberate first-run dismissal accepts the default. A later Cancel
-- discards the draft. Automatic hides (combat, logout) never call this.
function Chooser:Dismiss(frame)
	local p = self.policy
	if not p.pending() then return true end
	if not p.available() then frame.finishDefault = true; return false end
	return p.commit(p.default, true)
end

-- One attempt per host wake. No shared registry, timer or SavedVariables.
-- Return true to retire the wake, false to wait until the host allows setup.
function Chooser:Welcome(frame)
	local p = self.policy
	if not p.pending() then return true end
	if not p.available() then return false end
	if frame and frame.finishDefault then return p.commit(p.default, true) end
	return p.open()
end
