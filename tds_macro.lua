-- Макрос ввода для executor с поддержкой виртуальных клавиш и мыши.
-- F6 — запись / остановка записи, F7 — воспроизведение, F8 — остановка.
-- F9 — сохранить, F10 — загрузить. Запись хранится в tds_macro.json.
local input = game:GetService("UserInputService")
local http = game:GetService("HttpService")
local players = game:GetService("Players")
local coreGui = game:GetService("CoreGui")

if getgenv().TDSInputMacro then
    getgenv().TDSInputMacro.cleanup()
end

local connections = {}
local events = {}
local recording = false
local playing = false
local generation = 0
local startTime = 0
local held = {}
local filename = "tds_macro.json"
local gui = Instance.new("ScreenGui")
gui.Name = "TDSInputMacro"
gui.ResetOnSpawn = false
gui.Parent = coreGui
local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(430, 62)
label.Position = UDim2.new(0, 15, 0.5, -31)
label.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
label.TextColor3 = Color3.new(1, 1, 1)
label.TextSize = 15
label.TextWrapped = true
label.Parent = gui
local function status(message)
    label.Text = message .. "\nF6 запись | F7 запуск | F8 стоп | F9 сохранить | F10 загрузить"
end
local function connect(signal, fn)
    table.insert(connections, signal:Connect(fn))
end
local controls = {F6 = true, F7 = true, F8 = true, F9 = true, F10 = true}
local function stop()
    recording = false
    playing = false
    generation += 1
    for key, kind in pairs(held) do
        pcall(function()
            if kind == "key" and keyrelease then keyrelease(key)
            elseif kind == "left" and mouse1release then mouse1release()
            elseif kind == "right" and mouse2release then mouse2release() end
        end)
    end
    table.clear(held)
end
local function append(obj, down)
    local kind, key
    if obj.UserInputType == Enum.UserInputType.Keyboard then
        kind = "key"
        key = obj.KeyCode.Name
        if controls[key] or obj.KeyCode == Enum.KeyCode.Unknown then return end
    elseif obj.UserInputType == Enum.UserInputType.MouseButton1 then kind = "left"
    elseif obj.UserInputType == Enum.UserInputType.MouseButton2 then kind = "right"
    else return end
    local camera = workspace.CurrentCamera
    if not camera then return end
    local size = camera.ViewportSize
    local pos = input:GetMouseLocation()
    table.insert(events, {t = os.clock() - startTime, kind = kind, key = key,
        down = down, x = pos.X / size.X, y = pos.Y / size.Y})
end
local function play()
    stop()
    if #events == 0 then status("Нет записи") return end
    if not keypress or not keyrelease or not mousemoveabs or not mouse1press or not mouse1release or not mouse2press or not mouse2release then
        status("Executor не поддерживает необходимые функции ввода") return
    end
    playing = true
    local id = generation
    local started = os.clock()
    status("Воспроизведение: " .. #events .. " событий")
    task.spawn(function()
        for _, event in ipairs(events) do
            while playing and generation == id and os.clock() - started < event.t do task.wait() end
            if not playing or generation ~= id then return end
            local ok, err = pcall(function()
                if event.kind == "key" then
                    local enum = Enum.KeyCode[event.key]
                    assert(enum, "Неизвестная клавиша")
                    if event.down then keypress(enum.Value) held[enum.Value] = "key"
                    else keyrelease(enum.Value) held[enum.Value] = nil end
                else
                    local size = workspace.CurrentCamera.ViewportSize
                    mousemoveabs(math.floor(event.x * size.X), math.floor(event.y * size.Y))
                    if event.kind == "left" then
                        if event.down then mouse1press() held.left = "left" else mouse1release() held.left = nil end
                    elseif event.kind == "right" then
                        if event.down then mouse2press() held.right = "right" else mouse2release() held.right = nil end
                    end
                end
            end)
            if not ok then stop() status("Ошибка: " .. tostring(err)) return end
        end
        stop()
        status("Воспроизведение завершено")
    end)
end
connect(input.InputBegan, function(obj, processed)
    if obj.UserInputType == Enum.UserInputType.Keyboard and controls[obj.KeyCode.Name] then
        if input:GetFocusedTextBox() then return end
        local name = obj.KeyCode.Name
        if name == "F6" then
            if recording then stop() status("Записано событий: " .. #events)
            else stop() events = {} startTime = os.clock() recording = true status("Идёт запись") end
        elseif name == "F7" then play()
        elseif name == "F8" then stop() status("Остановлено")
        elseif name == "F9" then
            if not writefile then status("Сохранение недоступно") return end
            local ok, err = pcall(function() writefile(filename, http:JSONEncode({version = 1, events = events})) end)
            status(ok and "Сохранено: " .. filename or "Ошибка сохранения: " .. tostring(err))
        elseif name == "F10" then
            if not readfile then status("Загрузка недоступна") return end
            local ok, data = pcall(function() return http:JSONDecode(readfile(filename)) end)
            if ok and type(data) == "table" and data.version == 1 and type(data.events) == "table" then
                stop() events = data.events status("Загружено событий: " .. #events)
            else status("Не удалось загрузить запись") end
        end
        return
    end
    if recording and not input:GetFocusedTextBox() then append(obj, true) end
end)
connect(input.InputEnded, function(obj)
    if recording and not input:GetFocusedTextBox() then append(obj, false) end
end)
getgenv().TDSInputMacro = {cleanup = function()
    stop()
    for _, connection in ipairs(connections) do connection:Disconnect() end
    gui:Destroy()
end}
status("Готово")
