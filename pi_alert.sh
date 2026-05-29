#!/bin/bash
# Pi-Home-Server Alert Monitor
# .env에서 토큰 로드 후 실행: bash pi_alert.sh

# ── 설정 ─────────────────────────────────
ENV_FILE="$(dirname "$0")/.env"
if [ -f "$ENV_FILE" ]; then
    export $(grep -v '^#' "$ENV_FILE" | xargs)
fi

TELEGRAM_TOKEN="${TELEGRAM_TOKEN}"
TELEGRAM_CHAT_ID="${TELEGRAM_CHAT_ID}"

THRESHOLD_CPU=80
THRESHOLD_TEMP=70
THRESHOLD_DISK=90
THRESHOLD_MEM=90

SERVICES=("pihole-FTL" "jellyfin")

ALERT_FLAG_DIR="/tmp/pi_alert_flags"
mkdir -p "$ALERT_FLAG_DIR"

# ── 함수 ─────────────────────────────────
send_telegram() {
    local msg="$1"
    curl -s -X POST "https://api.telegram.org/bot${TELEGRAM_TOKEN}/sendMessage" \
        -d chat_id="${TELEGRAM_CHAT_ID}" \
        -d text="${msg}" \
        -d parse_mode="Markdown" > /dev/null
}

# 동일 알림 중복 방지: flag 파일 기반 cooldown (1시간)
should_alert() {
    local key="$1"
    local flag="$ALERT_FLAG_DIR/$key"
    if [ -f "$flag" ]; then
        local last=$(cat "$flag")
        local now=$(date +%s)
        if (( now - last < 3600 )); then
            return 1  # cooldown 중
        fi
    fi
    date +%s > "$flag"
    return 0
}

clear_flag() {
    rm -f "$ALERT_FLAG_DIR/$1"
}

HOSTNAME=$(hostname)
ALERTS=()

# ── CPU ──────────────────────────────────
CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1 | cut -d'.' -f1)
if [ "$CPU_USAGE" -ge "$THRESHOLD_CPU" ]; then
    if should_alert "cpu"; then
        ALERTS+=("⚠️ *CPU 과부하*: ${CPU_USAGE}% (임계값: ${THRESHOLD_CPU}%)")
    fi
else
    clear_flag "cpu"
fi

# ── 온도 ─────────────────────────────────
if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    TEMP=$(awk '{printf "%d", $1/1000}' /sys/class/thermal/thermal_zone0/temp)
    if [ "$TEMP" -ge "$THRESHOLD_TEMP" ]; then
        if should_alert "temp"; then
            ALERTS+=("🌡️ *CPU 과열*: ${TEMP}°C (임계값: ${THRESHOLD_TEMP}°C)")
        fi
    else
        clear_flag "temp"
    fi
fi

# ── 메모리 ───────────────────────────────
MEM_TOTAL=$(free -m | awk '/^Mem:/{print $2}')
MEM_USED=$(free -m | awk '/^Mem:/{print $3}')
MEM_PCT=$(awk "BEGIN {printf \"%d\", $MEM_USED/$MEM_TOTAL*100}")
if [ "$MEM_PCT" -ge "$THRESHOLD_MEM" ]; then
    if should_alert "mem"; then
        ALERTS+=("💾 *메모리 부족*: ${MEM_PCT}% (${MEM_USED}MB / ${MEM_TOTAL}MB)")
    fi
else
    clear_flag "mem"
fi

# ── 디스크 ───────────────────────────────
while IFS= read -r line; do
    PCT=$(echo "$line" | awk '{print $5}' | tr -d '%')
    MOUNT=$(echo "$line" | awk '{print $6}')
    if [ "$PCT" -ge "$THRESHOLD_DISK" ]; then
        KEY="disk_$(echo $MOUNT | tr '/' '_')"
        if should_alert "$KEY"; then
            ALERTS+=("💿 *디스크 부족* ($MOUNT): ${PCT}%")
        fi
    else
        clear_flag "disk_$(echo $MOUNT | tr '/' '_')"
    fi
done < <(df -h | awk 'NR>1 && /^\// {print}')

# ── 서비스 ───────────────────────────────
for svc in "${SERVICES[@]}"; do
    if ! systemctl is-active --quiet "$svc" 2>/dev/null; then
        KEY="svc_${svc}"
        if should_alert "$KEY"; then
            ALERTS+=("🔴 *서비스 중단*: \`${svc}\` 가 실행되지 않습니다")
        fi
    else
        clear_flag "svc_${svc}"
    fi
done

# ── 알림 전송 ─────────────────────────────
if [ ${#ALERTS[@]} -gt 0 ]; then
    MSG="🖥️ *[${HOSTNAME}] 서버 경고*"$'\n'"$(date '+%Y-%m-%d %H:%M:%S')"$'\n\n'
    for alert in "${ALERTS[@]}"; do
        MSG+="• ${alert}"$'\n'
    done
    send_telegram "$MSG"
    echo "$(date) ALERT sent: ${#ALERTS[@]} issue(s)"
else
    echo "$(date) OK - no issues"
fi