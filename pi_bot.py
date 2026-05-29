#!/usr/bin/env python3
# Pi-Home-Server Telegram Bot
# 명령어: /status → 서버 상태 반환
# 실행: python3 /home/rkb429/pi_bot.py

import os
import subprocess
import time
import requests
from pathlib import Path

# ── 설정 ─────────────────────────────────
ENV_FILE = Path(__file__).parent / ".env"
if ENV_FILE.exists():
    for line in ENV_FILE.read_text().splitlines():
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            os.environ.setdefault(k.strip(), v.strip())

TOKEN = os.environ["TELEGRAM_TOKEN"]
CHAT_ID = os.environ["TELEGRAM_CHAT_ID"]
SERVICES = ["pihole-FTL", "jellyfin"]
API = f"https://api.telegram.org/bot{TOKEN}"

# ── 상태 수집 ─────────────────────────────
def get_status() -> str:
    lines = [f"🖥️ *Pi Status* — `{time.strftime('%Y-%m-%d %H:%M:%S')}`\n"]

    # CPU
    cpu = subprocess.getoutput("top -bn1 | grep 'Cpu(s)' | awk '{print $2}' | cut -d'%' -f1")
    temp_raw = Path("/sys/class/thermal/thermal_zone0/temp")
    temp = f"{int(temp_raw.read_text()) / 1000:.1f}°C" if temp_raw.exists() else "N/A"
    lines.append(f"*CPU*: {cpu}%  |  🌡️ {temp}")

    # Memory
    mem = subprocess.getoutput("free -m | awk '/^Mem:/{printf \"%s / %s MB (%.0f%%)\", $3, $2, $3/$2*100}'")
    lines.append(f"*MEM*: {mem}")

    # Disk
    disk = subprocess.getoutput("df -h | awk 'NR>1 && /^\\//{printf \"%s %s/%s(%s)\\n\", $6, $3, $2, $5}'")
    lines.append(f"*Disk*:\n```\n{disk.strip()}\n```")

    # Services
    svc_lines = []
    for svc in SERVICES:
        result = subprocess.run(["systemctl", "is-active", svc], capture_output=True, text=True)
        icon = "🟢" if result.stdout.strip() == "active" else "🔴"
        svc_lines.append(f"{icon} {svc}")
    lines.append("*Services*: " + "  ".join(svc_lines))

    # Network
    ip = subprocess.getoutput("ip -o addr show | awk '!/lo/{print $2\": \"$4}' | tr '\n' '  '")
    inet = "✅ 연결됨" if subprocess.call(["ping", "-c1", "-W2", "8.8.8.8"],
                                          stdout=subprocess.DEVNULL,
                                          stderr=subprocess.DEVNULL) == 0 else "❌ 끊김"
    lines.append(f"*Net*: {ip}")
    lines.append(f"*Internet*: {inet}")

    return "\n".join(lines)

# ── Telegram API ──────────────────────────
def send(chat_id: str, text: str):
    requests.post(f"{API}/sendMessage", json={
        "chat_id": chat_id,
        "text": text,
        "parse_mode": "Markdown"
    }, timeout=10)

def get_updates(offset: int) -> list:
    try:
        r = requests.get(f"{API}/getUpdates", params={"offset": offset, "timeout": 30}, timeout=35)
        return r.json().get("result", [])
    except Exception:
        return []

# ── Main loop ────────────────────────────
def main():
    print(f"[{time.strftime('%Y-%m-%d %H:%M:%S')}] Bot started")
    offset = 0
    while True:
        updates = get_updates(offset)
        for update in updates:
            offset = update["update_id"] + 1
            msg = update.get("message", {})
            chat_id = str(msg.get("chat", {}).get("id", ""))
            text = msg.get("text", "").strip()

            # CHAT_ID 화이트리스트 (본인만 허용)
            if chat_id != CHAT_ID:
                continue

            if text in ("/status", "/상태"):
                send(chat_id, get_status())

if __name__ == "__main__":
    main()