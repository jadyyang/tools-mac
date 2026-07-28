#!/bin/bash

# 仅在上交所交易日通过 tools-shell 的 wakeup 工具唤醒 lenovo1。

set -euo pipefail

export TZ="Asia/Shanghai"

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly ENV_FILE="${SCRIPT_DIR}/.env"

if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

readonly CALENDAR_BASE_URL="${CALENDAR_BASE_URL:-http://192.168.0.203:18080/exchange/calendar}"
readonly WAKEUP_BIN="/Users/jadyyang/code/repos/tools-shell/bin/wakeup"
readonly DEVICE_NAME="lenovo1"
readonly API_MAX_ATTEMPTS="${API_MAX_ATTEMPTS:-40}"
readonly API_RETRY_DELAY_SECONDS="${API_RETRY_DELAY_SECONDS:-60}"
readonly ALERT_EVERY_FAILURES="${ALERT_EVERY_FAILURES:-5}"
readonly SMTP_PORT="${SMTP_PORT:-465}"

target_date="$(/bin/date +%F)"
dry_run=false

usage() {
  echo "用法: $0 [--date YYYY-MM-DD] [--dry-run]"
}

log() {
  echo "$(/bin/date '+%F %T %Z') $*"
}

validate_non_negative_integer() {
  local name="$1"
  local value="$2"

  [[ "$value" =~ ^[0-9]+$ ]] || {
    log "错误: ${name} 必须是非负整数，当前值为：${value}" >&2
    exit 2
  }
}

send_alert_email() {
  local failure_count="$1"
  local failure_reason="$2"
  local required_name
  local mail_file
  local hostname

  for required_name in SENDER_EMAIL SENDER_EMAIL_PWD SMTP_SERVER RECEIVER_EMAIL; do
    [[ -n "${!required_name:-}" ]] || {
      log "错误: ${ENV_FILE} 缺少 ${required_name}，无法发送报警邮件。" >&2
      return 1
    }
  done

  hostname="$(/bin/hostname)"
  mail_file="$(/usr/bin/mktemp "${TMPDIR:-/tmp}/wakeup_lenovo1_mail.XXXXXX")" || {
    log "错误: 无法创建报警邮件临时文件。" >&2
    return 1
  }
  /bin/chmod 600 "$mail_file"

  {
    printf 'From: %s\r\n' "$SENDER_EMAIL"
    printf 'To: %s\r\n' "$RECEIVER_EMAIL"
    printf 'Subject: [wakeup_lenovo1] API failed %s times on %s\r\n' "$failure_count" "$target_date"
    printf 'Content-Type: text/plain; charset=UTF-8\r\n'
    printf '\r\n'
    printf '主机：%s\r\n' "$hostname"
    printf '设备：%s\r\n' "$DEVICE_NAME"
    printf '日期：%s\r\n' "$target_date"
    printf '连续失败次数：%s/%s\r\n' "$failure_count" "$API_MAX_ATTEMPTS"
    printf '接口：%s/is-trading-day\r\n' "$CALENDAR_BASE_URL"
    printf '失败原因：%s\r\n' "$failure_reason"
  } > "$mail_file"

  if /usr/bin/curl \
    --config - \
    --fail \
    --silent \
    --show-error \
    --connect-timeout 10 \
    --max-time 30 \
    --url "smtps://${SMTP_SERVER}:${SMTP_PORT}" \
    --ssl-reqd \
    --mail-from "$SENDER_EMAIL" \
    --mail-rcpt "$RECEIVER_EMAIL" \
    --upload-file "$mail_file" <<EOF
user = "${SENDER_EMAIL}:${SENDER_EMAIL_PWD}"
EOF
  then
    /bin/rm -f "$mail_file"
    return 0
  fi

  /bin/rm -f "$mail_file"
  return 1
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

validate_non_negative_integer "API_MAX_ATTEMPTS" "$API_MAX_ATTEMPTS"
validate_non_negative_integer "API_RETRY_DELAY_SECONDS" "$API_RETRY_DELAY_SECONDS"
validate_non_negative_integer "ALERT_EVERY_FAILURES" "$ALERT_EVERY_FAILURES"
validate_non_negative_integer "SMTP_PORT" "$SMTP_PORT"

(( API_MAX_ATTEMPTS > 0 )) || {
  log "错误: API_MAX_ATTEMPTS 必须大于 0。" >&2
  exit 2
}
(( ALERT_EVERY_FAILURES > 0 )) || {
  log "错误: ALERT_EVERY_FAILURES 必须大于 0。" >&2
  exit 2
}
(( SMTP_PORT > 0 && SMTP_PORT <= 65535 )) || {
  log "错误: SMTP_PORT 必须在 1 到 65535 之间。" >&2
  exit 2
}

attempt=1
response=""
is_trading_day=""

while (( attempt <= API_MAX_ATTEMPTS )); do
  failure_reason=""

  if response="$(
    /usr/bin/curl \
      --fail \
      --silent \
      --show-error \
      --connect-timeout 3 \
      --max-time 10 \
      "${CALENDAR_BASE_URL}/is-trading-day?date=${target_date}&exchange=SSE&format=YYYY-MM-DD" \
      2>&1
  )"; then
    if is_trading_day="$(
      printf '%s' "$response" | /usr/bin/jq -r --arg expected_date "$target_date" '
        if .date == $expected_date and (.is_trading_day | type) == "boolean" then
          .is_trading_day
        else
          error("交易日服务响应不完整或日期不匹配")
        end
      ' 2>&1
    )"; then
      break
    fi

    failure_reason="交易日服务返回无效响应：${is_trading_day}"
  else
    failure_reason="无法调用交易日服务：${response}"
  fi

  failure_reason="${failure_reason//$'\n'/ }"
  failure_reason="${failure_reason:0:500}"
  log "错误: 查询 ${target_date} 是否为交易日失败（${attempt}/${API_MAX_ATTEMPTS}）：${failure_reason}"

  if (( attempt % ALERT_EVERY_FAILURES == 0 )); then
    if send_alert_email "$attempt" "$failure_reason"; then
      log "已发送第 ${attempt} 次连续失败报警邮件。"
    else
      log "错误: 第 ${attempt} 次连续失败报警邮件发送失败。" >&2
    fi
  fi

  if (( attempt == API_MAX_ATTEMPTS )); then
    log "错误: 交易日服务连续失败 ${API_MAX_ATTEMPTS} 次，未发送 WOL。"
    exit 1
  fi

  log "${API_RETRY_DELAY_SECONDS} 秒后重试交易日服务。"
  /bin/sleep "$API_RETRY_DELAY_SECONDS"
  ((attempt += 1))
done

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
