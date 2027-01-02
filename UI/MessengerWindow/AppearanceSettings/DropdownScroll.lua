local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")

local DropdownScroll = {}
local GUTTER, MIN_THUMB = 12, 16

function DropdownScroll.Attach(factory, menu, content, optionButtons, buttonHeight)
  local scroll = {}
  local bar = factory.CreateFrame("Slider", nil, menu)
  menu.scrollBar = bar
  bar:SetOrientation("VERTICAL")
  bar:SetWidth(GUTTER)
  bar:SetPoint("TOPRIGHT", menu, "TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", 0, 0)
  bar:SetValueStep(1)
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetAllPoints(bar)
  local thumb = bar:CreateTexture(nil, "ARTWORK")
  thumb:SetSize(Theme.LAYOUT.SCROLLBAR_WIDTH_HOVER, MIN_THUMB)
  bar:SetThumbTexture(thumb)

  function scroll.Paint()
    UIHelpers.applyColorTexture(track, Theme.COLORS.scrollbar)
    UIHelpers.applyColorTexture(thumb, Theme.COLORS.text_secondary)
  end
  scroll.Paint()

  local function syncThumb()
    local offset = menu:GetVerticalScroll()
    if bar:GetValue() ~= offset then
      bar:SetValue(offset)
    end
  end

  bar:SetScript("OnValueChanged", function(_, value)
    if menu:GetVerticalScroll() ~= value then
      menu:SetVerticalScroll(value)
    end
  end)
  menu:SetScript("OnVerticalScroll", syncThumb)

  function scroll.Layout(rowWidth, menuHeight)
    local contentHeight = #optionButtons * buttonHeight
    local popupHeight = math.min(menuHeight, math.max(buttonHeight, contentHeight))

    local overflow = contentHeight > popupHeight
    local width = rowWidth - (overflow and GUTTER or 0)
    for i, optionButton in ipairs(optionButtons) do
      optionButton:ClearAllPoints()
      if i == 1 then
        optionButton:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
      else
        optionButton:SetPoint("TOPLEFT", optionButtons[i - 1], "BOTTOMLEFT", 0, 0)
      end
      optionButton:SetSize(width, buttonHeight)
    end

    menu:SetSize(rowWidth, popupHeight)
    content:SetSize(width, math.max(contentHeight, popupHeight))
    if menu.UpdateScrollChildRect then
      menu:UpdateScrollChildRect()
    end
    local range = math.max(0, contentHeight - popupHeight)
    bar:SetMinMaxValues(0, range)
    if overflow then
      thumb:SetHeight(math.min(popupHeight, math.max(MIN_THUMB, popupHeight * popupHeight / contentHeight)))
      bar:Show()
    else
      bar:Hide()
    end
    menu:SetVerticalScroll(math.min(menu:GetVerticalScroll(), range))
    syncThumb()
  end

  -- Opens at the top unless the selected row sits below the first page;
  -- then the selected row leads the view (clamped at the bottom).
  function scroll.ToSelected(selected)
    local offset = 0
    for i, optionButton in ipairs(optionButtons) do
      if optionButton._key == selected and not optionButton._header then
        local rowTop = (i - 1) * buttonHeight
        if rowTop + buttonHeight > menu:GetHeight() then
          offset = math.min(rowTop, menu:GetVerticalScrollRange())
        end
        break
      end
    end
    menu:SetVerticalScroll(offset)
  end

  menu:SetScript("OnMouseWheel", function(_, delta)
    local nextOffset = menu:GetVerticalScroll() - delta * buttonHeight
    local scrollRange = menu:GetVerticalScrollRange()
    menu:SetVerticalScroll(math.max(0, math.min(scrollRange, nextOffset)))
  end)

  return scroll
end

ns.MessengerWindowDropdownScroll = DropdownScroll
return DropdownScroll
