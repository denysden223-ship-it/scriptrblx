-- Client-side prototype. Not tested in XENO or against the live game.
local Players = game:GetService('Players')
local pg = Players.LocalPlayer:WaitForChild('PlayerGui')
if pg:FindFirstChild('UsernameMarketMenu') then
    warn('Menu already open; stop the previous instance first.')
    return
end
local gui = Instance.new('ScreenGui')
gui.Name = 'UsernameMarketMenu'
gui.ResetOnSpawn = false
gui.Parent = pg
local panel = Instance.new('Frame')
panel.Size = UDim2.fromOffset(350, 420)
panel.Position = UDim2.new(0.5, -175, 0.5, -210)
panel.BackgroundColor3 = Color3.fromRGB(24, 27, 35)
panel.Parent = gui
local corner = Instance.new('UICorner', panel)
corner.CornerRadius = UDim.new(0, 12)
local function widget(class, text, y, h)
    local w = Instance.new(class)
    w.Size = UDim2.new(1, -28, 0, h)
    w.Position = UDim2.fromOffset(14, y)
    w.BackgroundColor3 = Color3.fromRGB(40, 44, 56)
    w.TextColor3 = Color3.fromRGB(240, 240, 245)
    w.Font = Enum.Font.Gotham
    w.TextSize = 14
    w.Text = text
    w.Parent = panel
    Instance.new('UICorner', w).CornerRadius = UDim.new(0, 7)
    return w
end
local title = widget('TextLabel', 'USERNAME MARKET — прототип', 12, 30)
title.BackgroundTransparency = 1
local priceLabel = widget('TextLabel', 'Максимальная цена за лот', 48, 24)
priceLabel.BackgroundTransparency = 1
local priceBox = widget('TextBox', '150M', 76, 34)
priceBox.ClearTextOnFocus = false
local budgetLabel = widget('TextLabel', 'Общий бюджет запуска', 114, 24)
budgetLabel.BackgroundTransparency = 1
local budgetBox = widget('TextBox', '500M', 142, 34)
budgetBox.ClearTextOnFocus = false
local rarityNames = {'Все', 'Uncommon', 'Rare', 'Epic', 'Legendary', 'Mythic'}
local rarityIndex = 1
local rarityButton = widget('TextButton', 'Редкость: Все', 186, 34)
local auto = false
local modeButton = widget('TextButton', 'Режим: только отслеживание', 230, 34)
local startButton = widget('TextButton', 'Запустить', 274, 34)
local status = widget('TextLabel', 'Открой рынок. Покупка не подтверждается автоматически.', 316, 60)
status.TextWrapped = true
status.TextSize = 12
status.BackgroundTransparency = 1
local closeButton = widget('TextButton', 'Закрыть и остановить', 382, 26)
local running, closed = false, false
local maxPrice, budget, reserved = 0, 0, 0
local tracked, connections = {}, {}
local function plain(s)
    return tostring(s):gsub('<[^>]->', ''):gsub('^%s+', ''):gsub('%s+$', '')
end
local function amount(s)
    local raw = plain(s):upper():gsub('^%$', ''):gsub('%s+', '')
    local suffix = raw:match('[KMBT]$') or ''
    local n = raw:gsub('[KMBT]$', '')
    if suffix == '' then n = n:gsub('[,.]', '') else n = n:gsub(',', '.') end
    if not n:match('^%d+%.?%d*$') then return nil end
    n = tonumber(n)
    local f = {[''] = 1, K = 1e3, M = 1e6, B = 1e9, T = 1e12}
    if not n then return nil end
    local result = n * f[suffix]
    if result ~= result or result == math.huge or result <= 0 then return nil end
    return result
end
local function visible(o)
    local n = o
    while n and n ~= pg do
        if n:IsA('GuiObject') and not n.Visible then return false end
        if n:IsA('ScreenGui') and not n.Enabled then return false end
        n = n.Parent
    end
    return o:IsDescendantOf(pg)
end
local function isBuy(o)
    return o:IsA('TextButton') and plain(o.Text):upper() == 'BUY'
end
local function valueField(o, root)
    local n = o
    while n and n ~= root do
        if n.Name:upper():find('VALUE', 1, true) then return true end
        n = n.Parent
    end
    return false
end
local function readCard(button)
    local root = button.Parent
    for _ = 1, 3 do
        if not root or root == pg then return nil end
        local objects = root:GetDescendants()
        if #objects > 100 then return nil end
        local count, prices = 0, {}
        local foundRarities = {}
        for _, o in ipairs(objects) do
            if visible(o) then
                if isBuy(o) then count = count + 1 end
                if o:IsA('TextLabel') or o:IsA('TextButton') then
                    local t = plain(o.Text)
                    if t:match('^%$%s*[%d%.,%s]+[kKmMbBtT]?%s*$') and not valueField(o, root) then
                        local p = amount(t)
                        if p then prices[#prices + 1] = p end
                    end
                    for i = 2, #rarityNames do
                        if t:lower() == rarityNames[i]:lower() then
                            foundRarities[rarityNames[i]] = true
                        end
                    end
                end
            end
        end
        if count > 1 then return nil end
        if count == 1 and #prices == 1 then
            return prices[1], foundRarities
        end
        root = root.Parent
    end
    return nil
end
local function press(button)
    if type(getconnections) ~= 'function' or type(firesignal) ~= 'function' then
        return false, 'Исполнитель не предоставляет getconnections/firesignal'
    end
    for _, signal in ipairs({button.Activated, button.MouseButton1Click}) do
        local ok, handlers = pcall(getconnections, signal)
        if ok and type(handlers) == 'table' and #handlers > 0 then
            return pcall(firesignal, signal)
        end
    end
    return false, 'Обработчик BUY не найден'
end
local function stop(text)
    running = false
    startButton.Text = 'Запустить'
    status.Text = text
end
local function check(button)
    local state = tracked[button]
    if not running or not state or state.attempted or not isBuy(button) or not visible(button) then return end
    local cost, rarities = readCard(button)
    if not cost or cost > maxPrice then return end
    local selected = rarityNames[rarityIndex]
    if selected ~= 'Все' and not rarities[selected] then return end
    if reserved + cost > budget then return end
    status.Text = 'Подходящий лот: ' .. tostring(cost) .. '. Результат покупки ещё неизвестен.'
    if not auto then return end
    if not visible(button) or not isBuy(button) or readCard(button) ~= cost then return end
    state.attempted = true
    reserved = reserved + cost
    -- Stop BEFORE dispatch: never send another request with an unknown result.
    stop('Отправляется одна попытка BUY...')
    local ok, err = press(button)
    if not closed then
        if ok then
            status.Text = 'Сигнал BUY отправлен. Проверь подтверждение и результат вручную. Это НЕ подтверждение покупки.'
        else
            status.Text = 'Попытка остановлена: ' .. tostring(err)
        end
    end
end
local function connect(signal, callback)
    local c = signal:Connect(callback)
    connections[#connections + 1] = c
end
local function track(o)
    if not o:IsA('TextButton') or o:IsDescendantOf(gui) or tracked[o] then return end
    tracked[o] = {}
    connect(o:GetPropertyChangedSignal('Text'), function() if running then task.defer(check, o) end end)
    connect(o:GetPropertyChangedSignal('Visible'), function() if running then task.defer(check, o) end end)
    connect(o.Destroying, function() tracked[o] = nil end)
    if running then task.defer(check, o) end
end
connect(rarityButton.MouseButton1Click, function()
    if running then return end
    rarityIndex = rarityIndex % #rarityNames + 1
    rarityButton.Text = 'Редкость: ' .. rarityNames[rarityIndex]
end)
connect(modeButton.MouseButton1Click, function()
    if running then return end
    auto = not auto
    modeButton.Text = auto and 'Режим: одна попытка BUY' or 'Режим: только отслеживание'
end)
connect(startButton.MouseButton1Click, function()
    if running then stop('Остановлено'); return end
    local p, b = amount(priceBox.Text), amount(budgetBox.Text)
    if not p or not b then status.Text = 'Некорректная сумма. Примеры: 150M, 1B, 2.5B'; return end
    if reserved >= b then status.Text = 'Бюджет зарезервирован предыдущей попыткой. Сначала проверь её результат.'; return end
    maxPrice, budget = p, b
    running = true
    startButton.Text = 'Остановить'
    status.Text = 'Отслеживание. Проверяются и уже видимые лоты. Неоднозначные цены пропускаются.'
end)
connect(closeButton.MouseButton1Click, function()
    closed, running = true, false
    for _, c in ipairs(connections) do c:Disconnect() end
    gui:Destroy()
end)
connect(pg.DescendantAdded, track)
for _, o in ipairs(pg:GetDescendants()) do track(o) end
-- Bounded by tracked buttons; no repeated full PlayerGui scan.
task.spawn(function()
    while not closed do
        if running then
            for button in pairs(tracked) do
                local ok, err = pcall(check, button)
                if not ok then stop('Ошибка чтения интерфейса: ' .. tostring(err)); break end
                if not running then break end
            end
        end
        task.wait(0.25)
    end
end)
