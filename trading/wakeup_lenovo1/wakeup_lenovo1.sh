#!/bin/bash

# 仅在上交所交易日通过 tools-shell 的 wakeup 工具唤醒 lenovo1。

set -euo pipefail

export TZ="Asia/Shanghai"

readonly CALENDAR_BASE_URL="http://192.168.0.203:18080/exchange/calendar"
readonly WAKEUP_BIN="/Users/jadyyang/code/repos/tools-shell/bin/wakeup"
readonly DEVICE_NAME="lenovo1"

target_date="$(/bin/date +%F)"
dry_run=false

usage() {
  echo "用法: $0 [--date YYYY-MM-DD] [--dry-run]"
}

log() {
  echo "$(/bin/date '+%F %T %Z') $*"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --date)
      [[ $# -ge 2 ]] || { usage >&2; exit 2; }
      target_date="$2"
      shift 2
      ;;
    --dry-run)
      dry_run=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
done

response="$(
  /usr/bin/curl \
    --fail \
    --silent \
    --show-error \
    --connect-timeout 3 \
    --max-time 10 \
    --retry 2 \
    --retry-delay 1 \
    "${CALENDAR_BASE_URL}/is-trading-day?date=${target_date}&exchange=SSE&format=YYYY-MM-DD"
)" || {
  log "错误: 无法查询 ${target_date} 是否为交易日，未发送 WOL。"
  exit 1
}

is_trading_day="$(
  printf '%s' "$response" | /usr/bin/jq -r --arg expected_date "$target_date" '
    if .date == $expected_date and (.is_trading_day | type) == "boolean" then
      .is_trading_day
    else
      error("交易日服务响应不完整或日期不匹配")
    end
  '
)" || {
  log "错误: 交易日服务返回无效响应，未发送 WOL。"
  exit 1
}

if [[ "$is_trading_day" != "true" && "$is_trading_day" != "false" ]]; then
  log "错误: 交易日服务返回非布尔交易日标记，未发送 WOL。"
  exit 1
fi

if [[ "$is_trading_day" == "false" ]]; then
  log "${target_date} 非交易日，跳过唤醒。"
  exit 0
fi

if [[ "$dry_run" == true ]]; then
  log "${target_date} 为交易日，dry-run：将执行 ${WAKEUP_BIN} ${DEVICE_NAME}。"
  exit 0
fi

[[ -x "$WAKEUP_BIN" ]] || {
  log "错误: 未找到可执行的 wakeup 工具：${WAKEUP_BIN}"
  exit 1
}

log "${target_date} 为交易日，正在唤醒 ${DEVICE_NAME}。"
"$WAKEUP_BIN" "$DEVICE_NAME"
log "已向 ${DEVICE_NAME} 发送 WOL。"
