local settings = {
  calendarTime = "09:00",
  calendarEndpoint = "http://192.168.0.203:18080/exchange/calendar/is-trading-day",
  calendarTimeoutSeconds = 3,
  windowsApp = "/Applications/Windows App.app",
  workMinutes = 50,
  warningMinutes = 1,
  warningSeconds = 5,
  lowBatteryPercent = 30,
  highBatteryPercent = 80,
  speechEnabled = true,
  speechVoice = "Tingting",
  closeOnLock = {"汽水音乐"},
}

local reminder = require("reminder")
reminder.start(settings)
require("calendar").start(settings)
require("work_timer").start(settings, reminder)
require("battery_alerts").start(settings, reminder)
require("lock_apps").start(settings)
