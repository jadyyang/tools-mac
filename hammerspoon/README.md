# Hammerspoon

这里面是 [Hammerspoon](https://www.hammerspoon.org/) 中使用的脚本：
- `calendar.lua`: 在交易日开盘前打开 Windows App，避免忘了启动相关QMT脚本
- `work_timer.lua`： 每隔50分钟，强制锁屏，休息下
- `battery_alerts.lua`： 电量低和充电满提醒
- `lock_apps.lua`： 锁屏时，自动关闭一些不必要的软件（音乐软件）

**使用方式**

在 Mac 上把本目录的 `.lua` 文件复制到 `~/.hammerspoon/`，然后在 Hammerspoon 菜单中选择 Reload Config。修改阈值、时间、语音和锁屏关闭的应用时，编辑 `init.lua` 中对应脚本的 `start({...})` 参数。
