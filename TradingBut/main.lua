package.path = package.path .. ";./libs/?.lua;./libs/?/init.lua"

local http = require("socket.http")
local json = require("dkjson")

---------------------------------------------------
-- STATE
---------------------------------------------------
local input_symbol = ""
local active_symbol = "AAPL"

local prices = {}
local chart_prices = {}
local max_chart = 100

local result = "Waiting..."
local score = 0

local balance = 10000
local position = 0
local entry_price = 0
local last_trade_time = 0
local cooldown = 5

local wins = 0
local losses = 0
local trades = {}
local signal_history = {}

---------------------------------------------------
-- AI WEIGHTS
---------------------------------------------------
local weights = {
    sma = 1.0,
    ema = 1.0,
    rsi = 1.0,
    macd = 1.0
}

---------------------------------------------------
-- FETCH DATA
---------------------------------------------------
local function fetch_stock_data(symbol)
    local api_key = "YOUR_API_KEY"

    local url = string.format(
        "https://www.alphavantage.co/query?function=TIME_SERIES_INTRADAY&symbol=%s&interval=5min&apikey=%s",
        symbol,
        api_key
    )

    local response = http.request(url)
    if not response then return nil end

    local data = json.decode(response)
    if not data then return nil end

    return data
end

---------------------------------------------------
-- FIXED: EXTRACT PRICES (CHRONOLOGICAL ORDER)
---------------------------------------------------
local function extract_prices(data)
    local series = data["Time Series (5min)"]
    if not series then return nil end

    local timestamps = {}
    for time, _ in pairs(series) do
        table.insert(timestamps, time)
    end

    table.sort(timestamps) -- chronological order

    local p = {}
    for _, time in ipairs(timestamps) do
        local close = tonumber(series[time]["4. close"])
        if close then
            table.insert(p, close)
        end
    end

    return p
end

---------------------------------------------------
-- INDICATORS
---------------------------------------------------
local function sma(prices, period)
    if #prices < period then return nil end

    local sum = 0
    for i = #prices - period + 1, #prices do
        sum = sum + prices[i]
    end

    return sum / period
end

local function ema(prices, period)
    if #prices < period then return nil end

    local mult = 2 / (period + 1)
    local e = 0

    for i = 1, period do
        e = e + prices[i]
    end
    e = e / period

    for i = period + 1, #prices do
        e = (prices[i] - e) * mult + e
    end

    return e
end

local function rsi(prices, period)
    if #prices < period + 1 then return nil end

    local gain, loss = 0, 0

    for i = 2, period + 1 do
        local d = prices[i] - prices[i - 1]
        if d > 0 then gain = gain + d else loss = loss + math.abs(d) end
    end

    if loss == 0 then return 100 end

    local rs = (gain / period) / (loss / period)
    return 100 - (100 / (1 + rs))
end

local function macd(prices)
    if #prices < 26 then return nil end

    local function ema_local(p, period)
        local mult = 2 / (period + 1)
        local e = 0

        for i = 1, period do
            e = e + p[i]
        end
        e = e / period

        for i = period + 1, #p do
            e = (p[i] - e) * mult + e
        end

        return e
    end

    return ema_local(prices, 12) - ema_local(prices, 26)
end

---------------------------------------------------
-- WEIGHT UPDATE
---------------------------------------------------
local function update_weights(success)
    local lr = 0.05

    for k in pairs(weights) do
        if success then
            weights[k] = weights[k] + lr
        else
            weights[k] = weights[k] - lr
        end

        weights[k] = math.max(0.2, math.min(3, weights[k]))
    end
end

---------------------------------------------------
-- TRADING
---------------------------------------------------
local function open_position(price)
    position = 1
    entry_price = price
    last_trade_time = os.time()
end

local function close_position(price)
    if position == 0 then return end

    local profit = price - entry_price
    balance = balance + profit

    local success = profit > 0
    if success then wins = wins + 1 else losses = losses + 1 end

    table.insert(trades, profit)
    table.insert(signal_history, {price = price, profit = profit})

    update_weights(success)

    position = 0
    last_trade_time = os.time()
end

---------------------------------------------------
-- ANALYZE
---------------------------------------------------
local function analyze()
    local data = fetch_stock_data(active_symbol)
    if not data then
        result = "Fetch failed"
        return
    end

    prices = extract_prices(data)
    if not prices or #prices < 30 then
        result = "No/insufficient data"
        return
    end

    chart_prices = prices
    while #chart_prices > max_chart do
        table.remove(chart_prices, 1)
    end

    local price = prices[#prices]

    local sma10 = sma(prices, 10)
    local sma30 = sma(prices, 30)
    local ema10 = ema(prices, 10)
    local r = rsi(prices, 14)
    local m = macd(prices)

    score = 0

    if sma10 and sma30 then
        score = score + (sma10 > sma30 and weights.sma or -weights.sma)
    end

    if ema10 and sma30 then
        score = score + (ema10 > sma30 and weights.ema or -weights.ema)
    end

    if r then
        if r < 30 then score = score + weights.rsi end
        if r > 70 then score = score - weights.rsi end
    end

    if m then
        score = score + (m > 0 and weights.macd or -weights.macd)
    end

    if os.time() - last_trade_time < cooldown then
        result = "Cooldown active"
        return
    end

    if score >= 2 and position == 0 then
        open_position(price)
        result = "BUY @ " .. price

    elseif score <= -2 and position == 1 then
        close_position(price)
        result = "SELL @ " .. price

    else
        result = "NO TRADE"
    end
end

---------------------------------------------------
-- INPUT
---------------------------------------------------
function love.textinput(t)
    input_symbol = input_symbol .. t
end

function love.keypressed(key)
    if key == "backspace" then
        input_symbol = input_symbol:sub(1, -2)
    end

    if key == "return" then
        if input_symbol ~= "" then
            active_symbol = input_symbol
        end
        analyze()
    end

    if key == "1" then active_symbol = "AAPL" end
    if key == "2" then active_symbol = "TSLA" end
    if key == "3" then active_symbol = "NVDA" end
end

---------------------------------------------------
-- DRAW
---------------------------------------------------
function love.draw()
    love.graphics.setBackgroundColor(0.05, 0.05, 0.08)
    love.graphics.setColor(1, 1, 1)

    love.graphics.print("AI STOCK TRADING SYSTEM", 20, 20)
    love.graphics.print("Active: " .. active_symbol, 20, 60)
    love.graphics.print("Input: " .. input_symbol, 20, 80)

    love.graphics.print("Result: " .. result, 20, 120)
    love.graphics.print("Score: " .. score, 20, 160)

    love.graphics.print("Balance: " .. balance, 20, 200)
    love.graphics.print("Position: " .. position, 20, 220)

    love.graphics.print("Wins: " .. wins .. " Losses: " .. losses, 20, 240)

    ---------------------------------------------------
    -- CHART
    ---------------------------------------------------
    local x, y = 20, 520
    local w, h = 700, 200

    love.graphics.print("PRICE CHART", x, y - 20)

    if #chart_prices > 2 then
        local min = math.huge
        local max = -math.huge

        for _, v in ipairs(chart_prices) do
            if v < min then min = v end
            if v > max then max = v end
        end

        local range = max - min
        if range == 0 then range = 1 end

        for i = 1, #chart_prices - 1 do
            local x1 = x + (i / #chart_prices) * w
            local x2 = x + ((i + 1) / #chart_prices) * w

            local y1 = y + h - ((chart_prices[i] - min) / range) * h
            local y2 = y + h - ((chart_prices[i + 1] - min) / range) * h

            love.graphics.line(x1, y1, x2, y2)
        end
    end

    love.graphics.print("Credits: dibsss198", 20, 460)
end