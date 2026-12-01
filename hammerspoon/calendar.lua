local M = {}

local schedule
local settings

local function isWeekday()
  local day = tonumber(os.date("%w"))
  return day >= 1 and day <= 5
end

local function openWindowsApp()
  if not hs.application.launchOrFocus(settings.windowsApp) then
    hs.notify.show("交易日启动失败", "", "无法打开 Windows App")
  end
end

local function run()
  local hour, minute = settings.calendarTime:match("^(%d%d):(%d%d)$")
  local date = os.date("*t")
  local scheduled = os.time({year=date.year, month=date.month, day=date.day,
    hour=tonumber(hour), min=tonumber(minute), sec=0})
  local offset = os.difftime(os.time(), scheduled)
  -- doAt can fire up to one second early.
  if offset == -1 then
    hs.timer.doAfter(1, run)
    return
  end
  -- Skip a timer delayed by sleep or a late callback.
  if offset < 0 or offset > 5 then return end

  local today = os.date("%Y-%m-%d")
  local finished = false
  local timeout

  local function decide(isTradingDay, usedFallback)
    if finished then return end
    finished = true
    if timeout then timeout:stop() end
    if usedFallback then
      print("exchange-calendar unavailable; using weekday fallback for " .. today)
    end
    if isTradingDay then openWindowsApp() end
  end

  timeout = hs.timer.doAfter(settings.calendarTimeoutSeconds, function()
    decide(isWeekday(), true)
  end)

  local url = settings.calendarEndpoint .. "?date=" .. today .. "&exchange=SSE"
  hs.http.asyncGet(url, nil, function(status, body)
    if finished then return end
    if status == 200 then
      local ok, result = pcall(hs.json.decode, body)
      if ok and type(result) == "table"
          and result.date == today
          and type(result.is_trading_day) == "boolean" then
        decide(result.is_trading_day, false)
        return
      end
    end
    decide(isWeekday(), true)
  end)
end

function M.start(config)
  if schedule then return end
  settings = config
  assert(settings.calendarTime:match("^%d%d:%d%d$"))
  schedule = hs.timer.doAt(settings.calendarTime, "1d", run)
end

return M
