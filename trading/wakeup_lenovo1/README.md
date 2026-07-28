# 交易日唤醒 lenovo1

此配置部署在 **macmini1**，不部署在日常使用的 MacBook。macmini1 每天 08:20（Asia/Shanghai）查询 exchange-calendar；仅当上交所（SSE）交易日时，才调用本机 `tools-shell` 的 `wakeup lenovo1` 发送 Wake-on-LAN 包。

```text
macmini1 LaunchDaemon (08:20)
  → exchange-calendar /is-trading-day
  → 调用失败：每 60 秒重试，最多调用 40 次
  → 每连续失败 5 次发送一封报警邮件
  → 交易日：tools-shell/bin/wakeup lenovo1
  → Windows 自动登录
  → QMT 登录后自动启动
```

HTTP 请求失败、超时、非 2xx、响应格式错误或日期不匹配都计为一次失败。连续失败 40 次后，脚本以非零状态退出，**不会发送 WOL**。

## Windows 前置条件

- BIOS、网卡和 Windows 电源管理已启用 Wake-on-LAN。
- Windows 使用 QMT 所在的同一用户自动登录；Windows Hello PIN 可以保留，但自动登录使用账户密码。
- QMT 已配置为该用户登录后自动启动。
- BitLocker 不能配置预启动 PIN。当前机器使用 TPM 保护器；若改为 TPM + PIN，WOL 后会停在 BitLocker 解锁界面，自动化失效。

本仓库不保存 Windows 账户密码、BitLocker 恢复密钥或其他凭据。

## macmini1 前置条件

固定使用以下路径，以匹配 plist 和脚本中的绝对路径：

```text
/Users/jadyyang/code/repos/tools-mac
/Users/jadyyang/code/repos/tools-shell
```

安装 WOL 依赖：

```bash
/opt/homebrew/bin/brew install wakeonlan
```

确认 macmini1 不会自动睡眠：

```bash
pmset -g custom
```

交流电源配置应显示 `sleep 0`。若系统重装后不是该值，执行：

```bash
sudo pmset -a sleep 0
```

确认日历服务可访问：

```bash
/usr/bin/curl --fail --silent --show-error \
  'http://192.168.0.203:18080/exchange/calendar/_health'
```

若日历服务入口变更，更新 `wakeup_lenovo1.sh` 中的 `CALENDAR_BASE_URL`。

## 报警邮件配置

邮件配置保存在脚本同目录的 `.env` 中。该文件包含 SMTP 授权码，已被同目录的 `.gitignore` 忽略，不应提交到 Git。

首次部署时：

```bash
cd /Users/jadyyang/code/repos/tools-mac/trading/wakeup_lenovo1
cp .env.example .env
chmod 600 .env
```

然后在 `.env` 中配置：

```text
SENDER_EMAIL="发件邮箱"
SENDER_EMAIL_PWD="SMTP 授权码"
SMTP_SERVER="SMTP 服务器"
SMTP_PORT="465"
RECEIVER_EMAIL="收件邮箱"
```

每连续失败 5 次会尝试发送一封报警邮件，即第 5、10、15……40 次失败时发送。报警邮件发送失败不会中断接口重试，但会写入错误日志。

## 安装或重装

以下命令必须在 **macmini1** 上执行。

```bash
cd /Users/jadyyang/code/repos/tools-mac
chmod +x trading/wakeup_lenovo1/wakeup_lenovo1.sh
chmod 600 trading/wakeup_lenovo1/.env

sudo install -o root -g wheel -m 644 \
  trading/wakeup_lenovo1/me.jadyyang.wakeup_lenovo1.plist \
  /Library/LaunchDaemons/me.jadyyang.wakeup_lenovo1.plist

sudo launchctl bootstrap system \
  /Library/LaunchDaemons/me.jadyyang.wakeup_lenovo1.plist
```

这是 `LaunchDaemon`，因此不依赖 macOS 图形登录会话；但 plist 指定脚本实际以 `jadyyang` 用户运行，不以 root 执行用户目录中的代码。plist 显式提供 `/opt/homebrew/bin` PATH，供 `tools-shell/bin/wakeup` 找到 `wakeonlan`。

## 验证

先只验证日历判断，不发送 WOL：

```bash
cd /Users/jadyyang/code/repos/tools-mac
./trading/wakeup_lenovo1/wakeup_lenovo1.sh --date 2026-07-10 --dry-run
./trading/wakeup_lenovo1/wakeup_lenovo1.sh --date 2026-07-11 --dry-run
sudo launchctl print system/me.jadyyang.wakeup_lenovo1
```

预期第一条显示“为交易日”，第二条显示“非交易日”，最后一条显示 daemon 详情。不要用 `launchctl kickstart` 做验证：在交易日它会立即唤醒 Windows。需实际验证 WOL 时，先关闭 Windows，再手工运行不带 `--dry-run` 的脚本。

## 日常运维

日志位于：

```text
/Users/jadyyang/Library/Logs/me.jadyyang.wakeup_lenovo1.log
/Users/jadyyang/Library/Logs/me.jadyyang.wakeup_lenovo1.error.log
```

更新 plist 后重新加载：

```bash
sudo launchctl bootout system/me.jadyyang.wakeup_lenovo1
sudo install -o root -g wheel -m 644 \
  trading/wakeup_lenovo1/me.jadyyang.wakeup_lenovo1.plist \
  /Library/LaunchDaemons/me.jadyyang.wakeup_lenovo1.plist
sudo launchctl bootstrap system \
  /Library/LaunchDaemons/me.jadyyang.wakeup_lenovo1.plist
```

卸载：

```bash
sudo launchctl bootout system/me.jadyyang.wakeup_lenovo1
sudo rm /Library/LaunchDaemons/me.jadyyang.wakeup_lenovo1.plist
```
