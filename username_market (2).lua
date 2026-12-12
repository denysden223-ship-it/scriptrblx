-- Username Market v2. Runtime compatibility with Roblox/XENO is NOT verified.
local Players = game:GetService('Players')
local UIS = game:GetService('UserInputService')
local pg = Players.LocalPlayer:WaitForChild('PlayerGui')
local previous = pg:FindFirstChild('UsernameMarketMenu')
if previous then
    local shutdown = previous:FindFirstChild('Shutdown')
    if shutdown and shutdown:IsA('BindableEvent') then shutdown:Fire() else
        warn('Close the old menu before running v2.'); return
    end
end
local gui = Instance.new('ScreenGui')
gui.Name = 'UsernameMarketMenu'
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = pg
local shutdown = Instance.new('BindableEvent', gui)
shutdown.Name = 'Shutdown'
local links, tracked, attempted = {}, {}, {}
local running, closed, busy = false, false, false
local reserved, maxPrice, budget = 0, 0, 0
local auto = false
local function connect(signal, fn)
    local c = signal:Connect(fn); links[#links + 1] = c; return c
end
local function plain(s)
    return tostring(s):gsub('<[^>]->', ''):gsub('\194\160', ' '):gsub('^%s+', ''):gsub('%s+$', '')
end
local function parseAmount(s)
    s = plain(s):upper():gsub('^%$', ''):gsub('%s+', '')
    local suffix = s:match('[KMBT]$') or ''
    local n = s:gsub('[KMBT]$', '')
    if suffix ~= '' then
        n = n:gsub(',', '.')
        if not n:match('^%d+%.?%d*$') then return nil end
    else
        if n:find('[,.]') then
            local sep = n:find(',', 1, true) and ',' or '.'
            if sep == ',' and n:find('.', 1, true) then return nil end
            local first = true
            for part in (n .. sep):gmatch('(.-)' .. (sep == '.' and '%.' or ',') ) do
                if first then
                    if not part:match('^%d%d?%d?$') then return nil end
                    first = false
                elseif not part:match('^%d%d%d$') then return nil end
            end
            n = n:gsub('[,.]', '')
        end
        if not n:match('^%d+$') then return nil end
    end
    local factors = {[''] = 1, K = 1e3, M = 1e6, B = 1e9, T = 1e12}
    local number = tonumber(n)
    if not number then return nil end
    local result = number * factors[suffix]
    if result <= 0 or result ~= result or result == math.huge then return nil end
    return result
end
local function fmt(n)
    for _, pair in ipairs({{'T',1e12},{'B',1e9},{'M',1e6},{'K',1e3}}) do
        if n >= pair[2] then return string.format('%.3g%s', n / pair[2], pair[1]) end
    end
    return string.format('%.0f', n)
end
local colors = {bg=Color3.fromRGB(17,20,30), field=Color3.fromRGB(32,38,54), text=Color3.fromRGB(231,237,248), muted=Color3.fromRGB(150,166,192), accent=Color3.fromRGB(87,111,241)}
local panel = Instance.new('Frame', gui)
panel.Size = UDim2.fromOffset(450, 600)
panel.Position = UDim2.new(1, -470, 0, 35)
panel.BackgroundColor3 = colors.bg
Instance.new('UICorner', panel).CornerRadius = UDim.new(0, 14)
local stroke = Instance.new('UIStroke', panel)
stroke.Color = Color3.fromRGB(65,77,108)
local scale = Instance.new('UIScale', panel)
local function resize()
    local camera = workspace.CurrentCamera
    if camera then scale.Scale = math.min(1, (camera.ViewportSize.Y-30)/600, (camera.ViewportSize.X-30)/450) end
end
resize()
local function element(class, text, x, y, w, h)
    local e = Instance.new(class, panel)
    e.Position = UDim2.fromOffset(x,y); e.Size = UDim2.fromOffset(w,h)
    e.BackgroundColor3 = colors.field; e.BorderSizePixel = 0
    e.Text = text; e.TextColor3 = colors.text; e.Font = Enum.Font.Gotham; e.TextSize = 14
    Instance.new('UICorner', e).CornerRadius = UDim.new(0,8)
    return e
end
local function label(text,x,y,w,h)
    local e=element('TextLabel',text,x,y,w,h); e.BackgroundTransparency=1
    e.TextXAlignment=Enum.TextXAlignment.Left; return e
end
local header=label('USERNAME MARKET',20,12,310,32)
header.Font=Enum.Font.GothamBold; header.TextSize=20
label('v2 / контроль цены и подтверждения',20,43,400,22).TextColor3=colors.muted
local close=element('TextButton','X',394,14,36,30)
local units={'','K','M','B','T'}
local function amountRow(title,y,initial,unitIndex)
    label(title,20,y,400,24)
    local box=element('TextBox',initial,20,y+28,312,38)
    box.ClearTextOnFocus=false
    local unit=element('TextButton',units[unitIndex]=='' and 'ед.' or units[unitIndex],342,y+28,88,38)
    local row={box=box,index=unitIndex}
    connect(unit.MouseButton1Click,function()
        if running or busy then return end
        row.index=row.index % #units + 1
        unit.Text=units[row.index]=='' and 'ед.' or units[row.index]
    end)
    function row:get()
        local t=plain(box.Text):upper()
        if t:match('[KMBT]$') then return parseAmount(t) end
        return parseAmount(t..units[self.index])
    end
    function row:set(n,i)
        if running or busy then return end
        box.Text=tostring(n); self.index=i
        unit.Text=units[i]=='' and 'ед.' or units[i]
    end
    return row
end
local priceRow=amountRow('МАКСИМАЛЬНАЯ ЦЕНА ЗА ИМЯ',78,'1.2',3)
local budgetRow=amountRow('ОБЩИЙ БЮДЖЕТ',155,'5',3)
for i,preset in ipairs({{1,3,'1M'},{5,3,'5M'},{100,3,'100M'},{1,4,'1B'}}) do
    local b=element('TextButton',preset[3],20+(i-1)*105,226,95,28)
    connect(b.MouseButton1Click,function() budgetRow:set(preset[1],preset[2]) end)
end
label('РЕДКОСТИ — несколько одновременно',20,267,410,24)
local names={'Uncommon','Rare','Epic','Legendary','Mythic'}
local selected={}; local rarityButtons={}
for i,name in ipairs(names) do
    selected[name]=true
    local b=element('TextButton',name,20+(i-1)*83,299,78,32)
    b.TextSize=11; b.BackgroundColor3=colors.accent; rarityButtons[name]=b
    connect(b.MouseButton1Click,function()
        if running or busy then return end
        selected[name]=not selected[name]
        b.BackgroundColor3=selected[name] and colors.accent or colors.field
    end)
end
local mode=element('TextButton','Режим: наблюдение — без покупок',20,345,410,36)
local stats=label('BUY: 0 | Лотов: 0 | Резерв: 0',20,389,410,25)
stats.TextSize=12; stats.TextColor3=colors.muted
local status=label('Открой рынок, затем нажми «Запустить».',20,422,410,80)
status.TextWrapped=true; status.TextYAlignment=Enum.TextYAlignment.Top
local start=element('TextButton','Запустить',20,516,255,42)
start.BackgroundColor3=colors.accent
local reset=element('TextButton','Сверка / сброс',285,516,145,42)
reset.TextSize=12
label('Сброс — только после ручной проверки покупки.',20,567,410,20).TextSize=11
local function stop(message)
    running=false; start.Text='Запустить'; status.Text=message
end
local function cleanup()
    closed=true; running=false
    for _,c in ipairs(links) do c:Disconnect() end
    gui:Destroy()
end
connect(shutdown.Event,cleanup)
connect(close.MouseButton1Click,function() panel.Visible=false end)
local dragging, dragOrigin, panelOrigin
header.Active=true
connect(header.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 then
        dragging=true; dragOrigin=input.Position; panelOrigin=panel.Position
    end
end)
-- Roblox does not expose MouseButton4 as a standard UserInputType.
-- F6 is the supported fallback; map Mouse4 to F6 in mouse software.
connect(UIS.InputBegan,function(input,processed)
    if closed or processed or UIS:GetFocusedTextBox() then return end
    if input.KeyCode==Enum.KeyCode.F6 then
        panel.Visible=not panel.Visible
        dragging=false
    end
end)
connect(UIS.InputEnded,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
end)
connect(UIS.InputChanged,function(input)
    if dragging and input.UserInputType==Enum.UserInputType.MouseMovement then
        local d=input.Position-dragOrigin
        panel.Position=UDim2.new(panelOrigin.X.Scale,panelOrigin.X.Offset+d.X,panelOrigin.Y.Scale,panelOrigin.Y.Offset+d.Y)
    end
end)
connect(mode.MouseButton1Click,function()
    if running or busy then return end
    auto=not auto
    mode.Text=auto and 'Режим: BUY + проверка + второй клик' or 'Режим: наблюдение — без покупок'
end)
connect(reset.MouseButton1Click,function()
    if running or busy then status.Text='Сначала останови отслеживание.'; return end
    reserved=0
    status.Text='Резерв сброшен вручную. Уже обработанные лоты не повторяются.'
end)
-- ENGINE
local function visible(o)
    local n=o
    while n and n~=pg do
        if n:IsA('GuiObject') and not n.Visible then return false end
        if n:IsA('ScreenGui') and not n.Enabled then return false end
        n=n.Parent
    end
    return o:IsDescendantOf(pg) and not o:IsDescendantOf(gui)
end
local function textOf(o)
    if o:IsA('TextLabel') or o:IsA('TextButton') then return plain(o.Text) end
    return ''
end
local function buttonText(b)
    local own=textOf(b)
    if own~='' then return own end
    local parts={}
    for _,o in ipairs(b:GetDescendants()) do
        local t=textOf(o)
        if t~='' and visible(o) then parts[#parts+1]=t end
    end
    return table.concat(parts,' ')
end
local function buyText(t)
    return t:upper():match('^BUY%s*$') or t:upper():match('^BUY%s+%$')
end
local function isBuy(o)
    return o:IsA('GuiButton') and visible(o) and buyText(buttonText(o))
end
local function excluded(o,root)
    local n=o
    while n and n~=root do
        local name=n.Name:upper()
        if name:find('VALUE',1,true) or name:find('BALANCE',1,true) then return true end
        n=n.Parent
    end
    return false
end
local function readCard(button)
    local root=button.Parent
    for _=1,6 do
        if not root or root==pg or root==gui or root:IsA('ScreenGui') then break end
        local objects=root:GetDescendants()
        if #objects>600 then break end
        local buttons=0
        local usernames,rarities,prices={},{},{}
        for _,o in ipairs(objects) do
            if visible(o) then
                if isBuy(o) then buttons=buttons+1 end
                local t=textOf(o)
                if t~='' then
                    local username=t:match('^(@[%w_%.]+)$')
                    if username then usernames[username]=true end
                    local upper=t:upper()
                    for _,name in ipairs(names) do
                        if upper:match('%f[%a]'..name:upper()..'%f[%A]') then rarities[name]=true end
                    end
                    if not upper:find('VALUE',1,true) and not excluded(o,root) then
                        local raw=t:match('^%$%s*([%d%.,%s]+[KkMmBbTt]?)%s*$')
                        if raw then
                            local cost=parseAmount(raw)
                            if cost then
                                local score=1
                                if o.Name:upper():find('PRICE',1,true) or o.Name:upper():find('COST',1,true) then score=4 end
                                local color=o.TextColor3
                                if color.R>0.75 and color.G>0.55 and color.B<0.5 then score=math.max(score,3) end
                                prices[#prices+1]={cost=cost,score=score}
                            end
                        end
                    end
                end
            end
        end
        if buttons>1 then return nil,'Контейнер включает несколько BUY' end
        local username,ucount=nil,0
        for name in pairs(usernames) do username=name; ucount=ucount+1 end
        if ucount==1 and #prices>0 then
            local best,score,ambiguous=nil,0,false
            for _,p in ipairs(prices) do
                if p.score>score then best=p.cost; score=p.score; ambiguous=false
                elseif p.score==score and p.cost~=best then ambiguous=true end
            end
            if best and not ambiguous then
                return {username=username,price=best,rarities=rarities,root=root,key=username..'|'..string.format('%.0f',best)}
            end
        end
        root=root.Parent
    end
    return nil,'Не найдены однозначные имя и цена'
end
local function dispatch(button)
    if type(getconnections)~='function' or type(firesignal)~='function' then
        return false,'Нет getconnections/firesignal'
    end
    for _,signal in ipairs({button.Activated,button.MouseButton1Click}) do
        local ok,handlers=pcall(getconnections,signal)
        if ok and type(handlers)=='table' and #handlers>0 then return pcall(firesignal,signal) end
    end
    return false,'Обработчик нажатия недоступен'
end
local function matchesRarity(card)
    local all=true
    for _,name in ipairs(names) do if not selected[name] then all=false end end
    if all then return true end
    for name in pairs(card.rarities) do if selected[name] then return true end end
    return false
end
local function sameCard(old,new)
    return new and old.root==new.root and old.username==new.username and old.price==new.price
end
local function purchase(button,card)
    busy=true
    attempted[card.key]=true
    reserved=reserved+card.price
    local initialText=buttonText(button)
    status.Text='Шаг 1: '..card.username..' / '..fmt(card.price)
    local ok,err=dispatch(button)
    if not ok then
        busy=false; stop('Не удалось нажать BUY: '..tostring(err)); return
    end
    local confirmed=false
    local deadline=os.clock()+1.2
    while not closed and running and os.clock()<deadline do
        task.wait(0.05)
        if not visible(button) then break end
        local now,why=readCard(button)
        if not sameCard(card,now) then break end
        local t=buttonText(button)
        local upper=t:upper()
        local explicit=upper:find('CONFIRM',1,true) or upper:find('ПОДТВЕРД',1,true)
        local raw=t:match('%$%s*([%d%.,]+[KkMmBbTt]?)')
        local secondPrice=raw and parseAmount(raw)
        local changed=t~=initialText
        if changed and (explicit or buyText(t)) and (not raw or secondPrice==card.price) then
            confirmed=true; break
        end
    end
    if closed then busy=false; return end
    if not running then busy=false; status.Text='Остановлено после первого клика. Проверь рынок вручную.'; return end
    if not confirmed or not sameCard(card,readCard(button)) then
        busy=false; stop('Второй шаг не распознан или лот изменился. Повторный клик отменён; проверь результат вручную.'); return
    end
    status.Text='Шаг 2: подтверждение '..card.username
    local secondOk,secondErr=dispatch(button)
    busy=false
    if secondOk then
        stop('Два сигнала отправлены для '..card.username..'. Покупка НЕ подтверждена сервером. Проверь инвентарь и сумму вручную.')
    else
        stop('Второй клик не выполнен: '..tostring(secondErr)..'. Проверь результат вручную.')
    end
end
local function track(o)
    if o:IsA('GuiButton') and not o:IsDescendantOf(gui) then tracked[o]=true end
end
connect(pg.DescendantAdded,function(o)
    track(o)
end)
connect(pg.DescendantRemoving,function(o) tracked[o]=nil end)
for _,o in ipairs(pg:GetDescendants()) do track(o) end
connect(start.MouseButton1Click,function()
    if running then stop('Остановлено. Уже отправленный запрос может завершиться.'); return end
    if busy then return end
    local p,b=priceRow:get(),budgetRow:get()
    if not p or not b then status.Text='Некорректная сумма: введи 1.2 и выбери M, либо введи 1.2M.'; return end
    local any=false
    for _,yes in pairs(selected) do if yes then any=true end end
    if not any then status.Text='Выбери хотя бы одну редкость.'; return end
    if reserved>=b then status.Text='Бюджет зарезервирован. Сначала проверь предыдущую попытку.'; return end
    maxPrice,budget=p,b; running=true; start.Text='Остановить'
    status.Text='Проверяются новые и уже видимые лоты. VALUE исключается. Не закрывай рынок.'
end)
task.spawn(function()
    while not closed do
        if running and not busy then
            local buys,cards,reason,eligible=0,0,nil,nil
            for button in pairs(tracked) do
                if isBuy(button) then
                    buys=buys+1
                    local ok,card,why=pcall(readCard,button)
                    if ok and card then
                        cards=cards+1
                        if not attempted[card.key] and card.price<=maxPrice and reserved+card.price<=budget and matchesRarity(card) then
                            if not eligible or card.price<eligible.card.price then eligible={button=button,card=card} end
                        end
                    elseif ok then reason=why else reason=tostring(card) end
                end
            end
            if not closed then stats.Text='BUY: '..buys..' | Лотов: '..cards..' | Резерв: '..fmt(reserved) end
            if eligible then
                status.Text='Найдено '..eligible.card.username..' за '..fmt(eligible.card.price)
                if auto then
                    local fresh=readCard(eligible.button)
                    if sameCard(eligible.card,fresh) and running then
                        local ok,err=pcall(purchase,eligible.button,eligible.card)
                        if not ok and not closed then busy=false; stop('Ошибка попытки: '..tostring(err)..'. Проверь результат вручную.') end
                    end
                end
            elseif cards==0 then
                status.Text=buys==0 and 'BUY не найден: открой рынок. Возможно, интерфейс находится вне PlayerGui.' or 'BUY найден, карточка не распознана: '..tostring(reason)
            else
                status.Text='Лоты распознаны, но не подходят по цене, редкости или бюджету.'
            end
        end
        task.wait(0.15)
    end
end)
