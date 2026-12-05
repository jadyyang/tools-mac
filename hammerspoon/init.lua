require("reminder").start({
  enabled = true,
  voice = "Tingting",
})

require("calendar").start({
  time = "09:00",
  endpoint = "http://192.168.0.203:18080/exchange/calendar/is-trading-day",
  timeoutSeconds = 3,
  app = "/Applications/Windows App.app",
})

require("work_timer").start({
  minutes = 50,
  warningMinutes = 1,
  warningSeconds = 5,
})

require("battery_alerts").start({
  lowPercent = 30,
  highPercent = 80,
})

require("lock_apps").start({
  apps = {"汽水音乐", "QQ音乐"},
})
