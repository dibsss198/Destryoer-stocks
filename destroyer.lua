local http = require("socket.http")
local json = require("dkjson")

---------------------------------------------------
-- STATE
---------------------------------------------------
local symbol = ""
local prices = {}

local result = "Waiting..."
local score = 0

-- trading system
local balance = 10000
local position = 0
local entry_price = 0
local last_trade_time = 0
local cooldown = 5 -- seconds

local trades = {}
local wins = 0
local losses = 0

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

    return json.decode(response)
end

---------------------------------------------------
-- EXTRACT PRICES
---------------------------------------------------
local function extract_prices(data)
    local p = {}
    local series = data["Time Series (5min)"]
    if not series then return nil end

    for _, c in pairs(series) do
        local close = tonumber(c["4. close"])
        if close then table.insert(p, close) end
    end

    table.sort(p)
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
    local sum = 0

    for i = 1, period do sum = sum + prices[i] end
    local e = sum / period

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
        local sum = 0
        for i = 1, period do sum = sum + p[i] end
        local e = sum / period

        for i = period + 1, #p do
            e = (p[i] - e) * mult + e
        end

        return e
    end

    return ema_local(prices, 12) - ema_local(prices, 26)
end

---------------------------------------------------
-- POSITION SYSTEM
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

    if profit > 0 then wins = wins + 1 else losses = losses + 1 end

    table.insert(trades, profit)

    position = 0
    last_trade_time = os.time()
end

---------------------------------------------------
-- ANALYZE (WEIGHTED + COOLDOWN)
---------------------------------------------------
local function analyze()
    local data = fetch_stock_data(symbol)
    if not data then
        result = "Data fetch failed"
        return
    end

    prices = extract_prices(data)
    if not prices then
        result = "No price data"
        return
    end

    local price = prices[#prices]

    local sma10 = sma(prices, 10)
    local sma30 = sma(prices, 30)
    local ema10 = ema(prices, 10)
    local r = rsi(prices, 14)
    local m = macd(prices)

    ---------------------------------------------------
    -- WEIGHTED SCORE SYSTEM
    ---------------------------------------------------
    score = 0

    if sma10 and sma30 then
        if sma10 > sma30 then score = score + 1.2 else score = score - 1.2 end
    end

    if ema10 and sma30 then
        if ema10 > sma30 then score = score + 1.0 else score = score - 1.0 end
    end

    if r then
        if r < 30 then score = score + 0.8
        elseif r > 70 then score = score - 0.8 end
    end

    if m then
        if m > 0 then score = score + 1.5 else score = score - 1.5 end
    end

    ---------------------------------------------------
    -- COOLDOWN (ANTI OVERTRADING)
    ---------------------------------------------------
    if os.time() - last_trade_time < cooldown then
        result = "Cooldown active - no trade executed"
        return
    end

    ---------------------------------------------------
    -- TRADING LOGIC
    ---------------------------------------------------
    if score >= 2 and position == 0 then
        open_position(price)
        result = "BUY EXECUTED at " .. price

    elseif score <= -2 and position == 1 then
        close_position(price)
        result = "SELL EXECUTED at " .. price

    else
        result = "NO TRADE"
    end
end

---------------------------------------------------
-- INPUT
---------------------------------------------------
function love.textinput(t)
    symbol = symbol .. t
end

function love.keypressed(key)
    if key == "backspace" then
        symbol = symbol:sub(1, -2)
    end

    if key == "return" then
        analyze()
    end
end

---------------------------------------------------
-- DRAW UI
---------------------------------------------------
function love.draw()
    love.graphics.setBackgroundColor(0.05, 0.05, 0.08)
    love.graphics.setColor(1, 1, 1)

    love.graphics.print("STOCK PREDICTOR SIMULATOR", 20, 20)

    love.graphics.print("Symbol: " .. symbol, 20, 60)

    love.graphics.print("Result: " .. result, 20, 100)

    love.graphics.print("Score: " .. tostring(score), 20, 140)

    love.graphics.print("Balance: " .. balance, 20, 180)

    love.graphics.print("Position: " .. position, 20, 200)

    love.graphics.print("Wins: " .. wins .. " Losses: " .. losses, 20, 220)

    love.graphics.print("Trades: " .. #trades, 20, 240)

    love.graphics.print("Press ENTER to analyze", 20, 300)

    love.graphics.print("Credits: dibsss198 (github.com/dibsss198)", 20, 450)
end