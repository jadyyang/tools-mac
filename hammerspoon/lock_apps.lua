local M = {}
local watcher

function M.start(settings)
  if watcher then return end
  local events = hs.caffeinate.watcher
  watcher = events.new(function(event)
    if event == events.screensDidLock
        or event == events.screensDidSleep
        or event == events.systemWillSleep then
      for _, name in ipairs(settings.closeOnLock) do
        local app = hs.application.find(name)
        if app then app:kill() end
      end
    end
  end):start()
end

return M
