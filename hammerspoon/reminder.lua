local M = {}
local speaker
local watcher
local locked = false

local function screenIsLocked()
  local session = hs.caffeinate.sessionProperties()
  return not session or session.CGSSessionScreenIsLocked == true
end

function M.start(settings)
  locked = screenIsLocked()
  if settings.speechEnabled then
    speaker = hs.speech.new(settings.speechVoice) or hs.speech.new()
  end

  local events = hs.caffeinate.watcher
  watcher = events.new(function(event)
    if event == events.screensDidLock or event == events.systemWillSleep then
      locked = true
      if speaker then speaker:stop() end
    elseif event == events.screensDidUnlock then
      locked = false
    end
  end):start()
end

function M.show(title, message)
  hs.notify.show(title, "", message)
  if speaker and not locked and not screenIsLocked() then
    speaker:stop()
    speaker:speak(message)
  end
end

return M
