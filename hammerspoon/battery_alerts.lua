local M = {}
local watcher
local lowWasDue = false
local highWasDue = false
local settings
local reminder

local function check()
  local percentage = hs.battery.percentage()
  local charging = hs.battery.isCharging()
  if percentage == nil or charging == nil then return end

  local lowDue = percentage < settings.lowBatteryPercent and not charging
  local highDue = percentage >= settings.highBatteryPercent and charging

  if lowDue and not lowWasDue then
    reminder.show("Mac 电量低", "电量低于 " .. settings.lowBatteryPercent .. "%，请充电")
  end
  if highDue and not highWasDue then
    reminder.show("Mac 停止充电提醒", "电量已达 " .. settings.highBatteryPercent .. "%，可以结束充电")
  end

  lowWasDue = lowDue
  highWasDue = highDue
end

function M.start(config, alerts)
  if watcher then return end
  settings = config
  reminder = alerts
  watcher = hs.battery.watcher.new(check):start()
  check()
end

function M.stop()
  if watcher then watcher:stop() end
  watcher = nil
end

return M
