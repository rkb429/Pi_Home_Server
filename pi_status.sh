#!/bin/bash
# Pi-Home-Server Status Check
# Usage: bash pi_status.sh

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m'

SERVICES=("pihole-FTL" "jellyfin")

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}       Raspberry Pi Status Report       ${NC}"
echo -e "${CYAN}========================================${NC}"
echo -e "  $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# ── CPU ──────────────────────────────────
echo -e "${CYAN}[ CPU ]${NC}"

CPU_USAGE=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
echo -e "  사용률   : ${CPU_USAGE}%"

if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    TEMP=$(awk '{printf "%.1f", $1/1000}' /sys/class/thermal/thermal_zone0/temp)
    if (( $(echo "$TEMP > 70" | bc -l) )); then
        echo -e "  온도     : ${RED}${TEMP}°C ⚠ 과열${NC}"
    elif (( $(echo "$TEMP > 55" | bc -l) )); then
        echo -e "  온도     : ${YELLOW}${TEMP}°C${NC}"
    else
        echo -e "  온도     : ${GREEN}${TEMP}°C${NC}"
    fi
else
    echo -e "  온도     : 측정 불가"
fi
echo ""

# ── Memory ───────────────────────────────
echo -e "${CYAN}[ Memory ]${NC}"
MEM_TOTAL=$(free -m | awk '/^Mem:/{print $2}')
MEM_USED=$(free -m | awk '/^Mem:/{print $3}')
MEM_PCT=$(awk "BEGIN {printf \"%.1f\", $MEM_USED/$MEM_TOTAL*100}")
echo -e "  사용량   : ${MEM_USED}MB / ${MEM_TOTAL}MB (${MEM_PCT}%)"
echo ""

# ── Disk ─────────────────────────────────
echo -e "${CYAN}[ Disk ]${NC}"
df -h | awk 'NR==1 || /^\// {printf "  %-20s %6s / %-6s (%s)\n", $6, $3, $2, $5}' | while IFS= read -r line; do
    PCT=$(echo "$line" | grep -oP '\d+(?=%)' | tail -1)
    if [ -n "$PCT" ] && [ "$PCT" -ge 90 ]; then
        echo -e "${RED}$line ⚠${NC}"
    elif [ -n "$PCT" ] && [ "$PCT" -ge 75 ]; then
        echo -e "${YELLOW}$line${NC}"
    else
        echo -e "${GREEN}$line${NC}"
    fi
done
echo ""

# ── Services ─────────────────────────────
echo -e "${CYAN}[ Services ]${NC}"
for svc in "${SERVICES[@]}"; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        echo -e "  ${GREEN}●${NC} $svc : running"
    else
        echo -e "  ${RED}●${NC} $svc : ${RED}stopped ⚠${NC}"
    fi
done
echo ""

# ── Network ──────────────────────────────
echo -e "${CYAN}[ Network ]${NC}"
ip -o addr show | awk '!/^[0-9]+: lo/ {printf "  %-10s %s\n", $2, $4}' | while IFS= read -r line; do
    echo -e "  ${line:2}"
done

GATEWAY=$(ip route | awk '/default/{print $3; exit}')
echo -e "  Gateway  : ${GATEWAY}"

if ping -c 1 -W 2 8.8.8.8 &>/dev/null; then
    echo -e "  Internet : ${GREEN}연결됨${NC}"
else
    echo -e "  Internet : ${RED}연결 안 됨 ⚠${NC}"
fi

echo ""
echo -e "${CYAN}========================================${NC}"