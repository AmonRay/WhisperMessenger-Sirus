local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local DropdownSkin = ns.MessengerWindowDropdownSkin or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSkin")
local NativeDropdown = ns.MessengerWindowNativeDropdown or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.NativeDropdown")
local DropdownSwap = ns.MessengerWindowDropdownSwap or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSwap")
local DropdownOptionRow = ns.MessengerWindowDropdownOptionRow or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownOptionRow")

local DropdownPlacement = ns.MessengerWindowDropdownPlacement or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownPlacement")

local DropdownSelector = {}

local DEFAULT_BUTTON_HEIGHT = 26
local DEFAULT_MENU_HEIGHT = 156

-- On 3.3.5a a frame inside the settings scroll child is drawn together with
-- that scroll frame, whatever strata it asks for, so the open list sat under
-- the rows below it and they showed through. While it is open the list hangs
-- off the screen root at the top dialog strata (like the game's own dropdown
-- lists), at the window's scale, and a screen-wide catcher right under it
-- closes it on a click or a wheel turn anywhere else.
DropdownSelector.OPEN_STRATA = "FULLSCREEN_DIALOG"
DropdownSelector.OPEN_LEVEL = 100

-- Screen root the open list hangs off; nil where there is none (tests).
local function screenRoot()
  local root = rawget(_G, "UIParent")
  if type(root) == "table" and type(root.GetEffectiveScale) == "function" then
    return root
  end
  return nil
end

local function stack(frame, strata, level)
  if frame.SetFrameStrata then
    frame:SetFrameStrata(strata)
  end
  if frame.SetFrameLevel then
    frame:SetFrameLevel(level)
  end
end

-- Scale that makes a frame on `root` as big on screen as `anchor`.
local function scaleFor(anchor, root)
  local anchorScale = anchor.GetEffectiveScale and anchor:GetEffectiveScale() or 1
  local rootScale = root:GetEffectiveScale()
  if type(anchorScale) ~= "number" or type(rootScale) ~= "number" or anchorScale <= 0 or rootScale <= 0 then
    return 1
  end
  return anchorScale / rootScale
end

local function createCatcher(factory, root, onClose)
  local catcher = factory.CreateFrame("Button", nil, root)
  catcher:SetAllPoints(root)
  catcher:EnableMouse(true)
  if catcher.RegisterForClicks then
    catcher:RegisterForClicks("AnyUp")
  end
  if catcher.EnableMouseWheel then
    catcher:EnableMouseWheel(true)
  end
  catcher:SetScript("OnClick", onClose)
  catcher:SetScript("OnMouseWheel", onClose)
  catcher:Hide()
  return catcher
end

-- Every menu of WM's own built (either look), so the controller's B can
-- close an open one.
local menus = setmetatable({}, { __mode = "k" })
-- Open or close: the controller re-scans, so the D-pad reaches new options.
local onMenuToggled
local function menuToggled()
  if onMenuToggled then
    onMenuToggled()
  end
end

local function buildOwn(factory, parent, options)
  local liftMenu, dropMenu
  local labelText = options.labelText
  local optionsList = type(options.optionsList) == "table" and options.optionsList or {}
  local getOptions = options.getOptions
  local fallbackKey = options.fallbackKey
  local initial = options.initial
  local colors = options.colors or {}
  local onChange = options.onChange
  local onHover = options.onHover or function(_) end
  local rowWidth = options.rowWidth or 280
  local labelSpacing = options.labelSpacing or 6
  local buttonHeight = options.buttonHeight or DEFAULT_BUTTON_HEIGHT
  local menuHeight = options.menuHeight or DEFAULT_MENU_HEIGHT
  local rowHeight = buttonHeight + 20

  local palette = DropdownSkin.Palette(Theme.COLORS, colors)

  local row = factory.CreateFrame("Frame", nil, parent)
  row:SetSize(rowWidth, rowHeight)

  local labelFs = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.icon_label)
  labelFs:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  labelFs:SetText(labelText)
  UIHelpers.setTextColor(labelFs, Theme.COLORS.text_primary)

  local button = factory.CreateFrame("Button", nil, row)
  button:SetPoint("TOPLEFT", labelFs, "BOTTOMLEFT", 0, -labelSpacing)
  button:SetSize(rowWidth, buttonHeight)

  -- DropdownSkin anchors the label clear of the chevron.
  local buttonLabel = button:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  buttonLabel:SetJustifyH("LEFT")
  button.label = buttonLabel
  local skin = DropdownSkin.Attach(button, buttonLabel)

  local menu, content, menuSkin = DropdownSkin.CreateMenu(factory, row, button, rowWidth, buttonHeight)
  menus[menu] = true
  row._wmDropdownMenu = menu
  if menu.SetFrameStrata then
    menu:SetFrameStrata("DIALOG")
  end
  local function onMenuShownOrHidden()
    DropdownSkin.SyncPanel(menu, menuSkin)
    menuToggled()
  end
  menu:SetScript("OnShow", onMenuShownOrHidden)
  menu:SetScript("OnHide", function()
    onMenuShownOrHidden()
    dropMenu()
    onHover(nil)
  end)

  local optionButtons = {}
  local buttonPool = {}
  -- `requested` is the saved key, kept even while the list lacks it (a
  -- SharedMedia sound whose addon has not registered yet); `selected` is
  -- the option it resolves to now.
  local requested = initial
  local selected = initial
  local buttonHovered = false

  local function mergePalette(nextColors)
    if type(nextColors) ~= "table" then
      return
    end
    for key in pairs(palette) do
      palette[key] = nextColors[key] or palette[key]
    end
  end

  local function paintClosedButton()
    DropdownSkin.Paint(skin, buttonLabel, buttonHovered)
  end

  local function paintMenu()
    DropdownSkin.PaintMenu(menuSkin, palette)
    if not menuSkin.native and menuSkin.bg then
      local bg = palette.bg or { 0.05, 0.06, 0.08, 1 }
      UIHelpers.applyColorTexture(menuSkin.bg, { bg[1], bg[2], bg[3], 1 })
    end
  end

  local function repaintOptions()
    DropdownOptionRow.RepaintAll(optionButtons, palette, selected)
  end

  local function updateSelection(key)
    requested = key
    local option = NativeDropdown.ResolveOption(optionsList, key, fallbackKey)
    selected = option and option.key or fallbackKey
    buttonLabel:SetText(option and option.label or "")
    repaintOptions()
  end

  local function getSelected()
    return selected
  end

  local function pickOption(key)
    updateSelection(key)
    if onChange then
      onChange(key)
    end
    menu:Hide()
  end

  local function createOptionButton()
    local optionButton = DropdownOptionRow.Create(factory, content, palette, getSelected, pickOption, menuSkin.native, onHover)
    buttonPool[#buttonPool + 1] = optionButton
    return optionButton
  end
  local catcher = nil

  -- On 3.3.5a the open list must leave the settings scroll child (see the
  -- helpers above); dropMenu puts it back under its row.
  function liftMenu()
    local root = screenRoot()
    if root == nil or type(menu.SetParent) ~= "function" then
      return
    end
    if menu:GetParent() ~= root then
      menu:SetParent(root)
    end
    if menu.SetScale then
      menu:SetScale(scaleFor(button, root))
    end
    local level = DropdownSelector.OPEN_LEVEL
    stack(menu, DropdownSelector.OPEN_STRATA, level)
    stack(content, DropdownSelector.OPEN_STRATA, level + 1)
    for _, optionButton in ipairs(buttonPool) do
      stack(optionButton, DropdownSelector.OPEN_STRATA, level + 2)
    end
    catcher = catcher or createCatcher(factory, root, function()
      menu:Hide()
    end)
    stack(catcher, DropdownSelector.OPEN_STRATA, level - 1)
    catcher:Show()
  end

  function dropMenu()
    if catcher then
      catcher:Hide()
    end
    if type(menu.SetParent) ~= "function" or menu:GetParent() == row then
      return
    end
    menu:SetParent(row)
    if menu.SetScale then
      menu:SetScale(1)
    end
  end

  local function listHeight()
    return math.min(menuHeight, math.max(1, #optionButtons) * buttonHeight)
  end

  -- Under the Native look the menu is menuSkin.inset narrower on each side
  -- (the tooltip panel's border around it), so the panel stays as wide as
  -- the button; the visible rows and scroll range match the modern look.
  local function layoutOptions()
    local listWidth = rowWidth - 2 * menuSkin.inset
    local contentHeight = #optionButtons * buttonHeight
    local popupHeight = listHeight()

    for i, optionButton in ipairs(optionButtons) do
      optionButton:ClearAllPoints()
      if i == 1 then
        optionButton:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
      else
        optionButton:SetPoint("TOPLEFT", optionButtons[i - 1], "BOTTOMLEFT", 0, 0)
      end
      optionButton:SetSize(listWidth, buttonHeight)
    end

    menu:SetSize(listWidth, popupHeight)
    content:SetSize(listWidth, math.max(contentHeight, popupHeight))
    if menu.UpdateScrollChildRect then
      menu:UpdateScrollChildRect()
    end
    DropdownSkin.ScrollRows(menu, optionButtons, buttonHeight, math.min(menu:GetVerticalScroll(), menu:GetVerticalScrollRange()))
  end

  local function setOptionsList(nextOptions)
    if type(nextOptions) ~= "table" then
      return
    end

    optionsList = nextOptions
    DropdownOptionRow.FillList(optionButtons, buttonPool, optionsList, createOptionButton)
    layoutOptions()
    updateSelection(requested)
  end

  DropdownSkin.FollowScroll(menu, optionButtons, buttonHeight)
  menu:SetScript("OnMouseWheel", function(_, delta)
    local nextOffset = menu:GetVerticalScroll() - delta * buttonHeight
    local scrollRange = menu:GetVerticalScrollRange()
    DropdownSkin.ScrollRows(menu, optionButtons, buttonHeight, math.max(0, math.min(scrollRange, nextOffset)))
  end)

  button:SetScript("OnClick", function()
    if menu:IsShown() then
      menu:Hide()
      return
    end

    if type(getOptions) == "function" then
      local refreshed = getOptions()
      if type(refreshed) == "table" then
        setOptionsList(refreshed)
      end
    end
    DropdownPlacement.Place(menu, button, menuSkin.inset, buttonHeight, listHeight())
    DropdownSkin.ScrollToSelected(menu, optionButtons, buttonHeight, selected)
    DropdownSkin.RaiseMenu(menu, menuSkin)
    liftMenu()
    menu:Show()
  end)
  button:SetScript("OnEnter", function()
    buttonHovered = true
    paintClosedButton()
  end)
  button:SetScript("OnLeave", function()
    buttonHovered = false
    paintClosedButton()
  end)

  if parent and parent.GetScript and parent.SetScript then
    local parentOnHide = parent:GetScript("OnHide")
    parent:SetScript("OnHide", function(...)
      if parentOnHide then
        parentOnHide(...)
      end
      menu:Hide()
      -- The menu is already invisible here, so WoW fires no OnHide for it:
      -- sync the native panel by hand.
      DropdownSkin.SyncPanel(menu, menuSkin)
      onHover(nil)
    end)
  end

  setOptionsList(optionsList)
  paintClosedButton()
  paintMenu()

  return {
    row = row,
    label = labelFs,
    button = button,
    setSelected = updateSelection,
    setOptionsList = setOptionsList,
    setWidth = function(nextWidth)
      if type(nextWidth) ~= "number" or nextWidth <= 0 then
        return
      end
      rowWidth = nextWidth
      row:SetSize(rowWidth, rowHeight)
      button:SetSize(rowWidth, buttonHeight)
      layoutOptions()
    end,
    applyTheme = function(activeTheme, nextColors)
      if type(activeTheme) == "table" and type(activeTheme.COLORS) == "table" then
        UIHelpers.setTextColor(labelFs, activeTheme.COLORS.text_primary)
        if type(nextColors) ~= "table" then
          nextColors = DropdownSkin.Palette(activeTheme.COLORS)
        end
      end
      mergePalette(nextColors)
      paintClosedButton()
      repaintOptions()
      paintMenu()
    end,
  },
    menu
end

function DropdownSelector.Create(factory, parent, options)
  options = options or {}
  if DropdownSwap.Applies() then
    return DropdownSwap.Create(factory, parent, options, buildOwn)
  end
  local native = NativeDropdown.Create(factory, parent, options)
  if native then
    return native
  end
  return (buildOwn(factory, parent, options))
end

-- Hides every open menu of WM's own (the game's dropdown menu closes
-- itself); true when one was open.
function DropdownSelector.HideShownMenu()
  local hidden = false
  for menu in pairs(menus) do
    if menu:IsShown() then
      menu:Hide()
      hidden = true
    end
  end
  return hidden
end

-- True while a menu of WM's own is open.
function DropdownSelector.IsMenuShown()
  for menu in pairs(menus) do
    if menu:IsShown() then
      return true
    end
  end
  return false
end

function DropdownSelector.SetMenuToggledHook(fn)
  onMenuToggled = fn
end

ns.MessengerWindowDropdownSelector = DropdownSelector
return DropdownSelector
