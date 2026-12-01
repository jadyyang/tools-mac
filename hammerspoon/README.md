# Hammerspoon

这里面是 [Hammerspoon](https://www.hammerspoon.org/) 中使用的脚本。

在 Mac 上把本目录的 `.lua` 文件复制到 `~/.hammerspoon/`，然后在 Hammerspoon 菜单中选择 Reload Config。修改阈值、时间、语音和锁屏关闭的应用时，编辑 `init.lua` 中对应脚本的 `start({...})` 参数。

`work_timer.lua` 在锁屏或系统睡眠后取消当前计时。交易日定时器和电池状态监听器继续等待事件；它们不会持续轮询。锁屏时会停止语音播报，锁屏期间的新提醒只进入通知中心。
