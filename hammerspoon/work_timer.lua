local M = {}
local watcher
local timers = {}
local active = false
local generation = 0
local settings
local reminder

local function cancel()
  generation = generation + 1
  active = false
  for _, timer in ipairs(timers) do
    timer:stop()
  end
  timers = {}
end

local function begin()
  if active then return end
  local duration = settings.workMinutes * 60
  local minuteWarning = settings.warningMinutes * 60
  local secondWarning = settings.warningSeconds
  active = true
  generation = generation + 1
  local thisGeneration = generation

  local function ifCurrent(fn)
    return function()
      if active and generation == thisGeneration then fn() end
    end
  end

  timers = {
    hs.timer.doAfter(duration - minuteWarning, ifCurrent(function()
      reminder.show("工作时间提醒", settings.warningMinutes .. " 分钟后锁屏")
    end)),
    hs.timer.doAfter(duration - secondWarning, ifCurrent(function()
      reminder.show("工作时间提醒", settings.warningSeconds .. " 秒后锁屏")
    end)),
    hs.timer.doAfter(duration, ifCurrent(function()
      cancel()
      hs.caffeinate.lockScreen()
    end)),
  }
end

function M.start(config, alerts)
  if watcher then return end
  settings = config
  reminder = alerts
  assert(settings.workMinutes * 60 > settings.warningMinutes * 60)
  assert(settings.warningMinutes * 60 > settings.warningSeconds)
  local events = hs.caffeinate.watcher
  watcher = events.new(function(event)
    if event == events.screensDidUnlock then
      begin()
    elseif event == events.screensDidLock or event == events.systemWillSleep then
      cancel()
    end
  end):start()
end

function M.stop()
  if watcher then watcher:stop() end
  watcher = nil
  cancel()
end

return M
