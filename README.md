# Pi-Home-Server

> Raspberry Pi 기반 Linux 홈 서버 인프라 구축 및 운영
>
> **운영 기간**: 2026.03 ~ 현재 · **운영 상태**: 24시간 상시 운영

Raspberry Pi 위에 Linux 기반 서버 인프라를 직접 설계·구축하고 Docker 기반 서비스 운영, 네트워크 구성, 스토리지 관리, 모니터링 자동화 및 장애 대응을 수행하며 운영 환경에서 요구되는 인프라 관리 경험을 확보했습니다.

---

## 🏗 Architecture

```mermaid
graph TD
    Internet["🌐 External Network"] -->|Port Forwarding| Router["🏠 Gateway / Router"]
    Router -->|Static Private IP| RPI["🖥️ Raspberry Pi 400"]

    subgraph Docker["🐳 Docker Containers"]
        NPM["NPM<br/>(Reverse Proxy)"]
        Nextcloud["Nextcloud<br/>(File Server)"]
        Jellyfin["Jellyfin<br/>(Media Streaming)"]
        Kuma["Uptime Kuma<br/>(Monitoring)"]
        Portainer["Portainer<br/>(Container Mgmt)"]
    end

    RPI --> Docker
    RPI --> AdGuard["AdGuard Home<br/>(Local DNS · Bare-metal)"]
    NPM --> Nextcloud
    LAN["📱 LAN Devices"] -->|DNS Query| AdGuard
    AdGuard -->|Filtered Query| ExtDNS["🌐 External DNS"]
```

> Gateway DNS를 AdGuard Home으로 변경하여 내부망 전체 DNS 쿼리를 중앙에서 제어합니다.

---

## 🎯 Project Overview

| 항목 | 내용 |
| --- | --- |
| Hardware | Raspberry Pi 400 |
| OS | Raspberry Pi OS (Debian) |
| Container | Docker / Docker Compose |
| Network | TCP/IP, DNS, NAT, Reverse Proxy |
| Security | ufw, Firewall Policy |
| Storage | ext4, fstab, USB Storage, UUID Mount |
| Monitoring | Uptime Kuma, Netdata, Homarr |
| Automation | Bash, Python, systemd |

---

## 🔧 주요 구현

### 1. Docker 기반 서비스 운영

- Docker Compose 기반 멀티 컨테이너 환경 구성
- Portainer를 통한 컨테이너 상태 관리
- Nginx Proxy Manager 기반 Reverse Proxy 구성
- 서비스별 도메인 라우팅 환경 구축

**운영 서비스:**
- AdGuard Home (Local DNS · Bare-metal) — Pi-hole에서 전환
- NPM (Reverse Proxy · Container)
- Nextcloud (File Service · Container)
- Jellyfin (Media Service · Container)
- Uptime Kuma (Monitoring · Container)
- Homarr (Dashboard · Container)

### 2. 네트워크 환경 구성

- Static IP 기반 서버 주소 고정
- 공유기 Port Forwarding 구성
- ufw 기반 인바운드 접근 제어
- DNS Query 중앙화 및 트래픽 모니터링

**구현:**
- Gateway DNS를 자체 DNS 서버로 변경하여 내부망 DNS 쿼리 중앙화
- Pi-hole 운영 후 AdGuard Home으로 전환 (DNS 필터링 정책 운영)
- Reverse Proxy 기반 서비스 접근 구조 구성

### 3. 운영 자동화 및 모니터링

서비스 장애 감지를 위해 상태 확인 및 알림 자동화 구현

**구성:**
- Netdata → 시스템 Metric 수집
- Uptime Kuma → 서비스 Health Check
- Homarr → 서비스 통합 대시보드
- Telegram Bot → 상태 조회 및 장애 알림
- systemd → 부팅 자동 실행 및 장애 복구

**스크립트:**

| 파일 | 역할 |
| --- | --- |
| `pi_status.sh` | 서버 상태 출력 |
| `pi_alert.sh` | 임계값 기반 장애 감지 |
| `pi_bot.py` | Telegram 상태 조회 |

---

## 🔥 Troubleshooting

### 1. CGNAT 환경 외부 접속 장애

**증상**
- Port Forwarding 설정 후 외부 접속 불가

**원인 분석**
1. 공유기 WAN IP 확인
2. ISP 구간에서 사설 IP(172.30.x.x) 할당 확인
3. 상위 NAT 구조로 인해 외부 접근 불가 판단

**해결**
- ISP 공인 IP 할당 후 공유기 WAN이 Public IP를 직접 할당받도록 변경하여 외부 접근 정상화

### 2. USB Storage I/O 오류

**증상**
- ext4 파일시스템 read-only 전환
- `Input/output error` 발생

**분석**
```bash
dmesg | grep -i "error\|uas\|usb"
smartctl -a /dev/sda
```
- 디스크 하드웨어 정상 확인
- JMicron USB Adapter와 UAS Driver 호환성 문제 확인

**해결**
```
/boot/cmdline.txt
usb-storage.quirks=152d:0583:u
```
- 적용 후 UAS 비활성화 및 안정화

### 3. Nextcloud 성능 개선

**문제**
- SQLite 환경에서 파일 목록 및 동기화 지연

**원인**
- SQLite 단일 Write Lock 구조로 동시 요청 처리 한계

**해결**
- MariaDB Migration 수행
- 응답 성능 개선

### 4. 파일시스템 포맷 충돌 (NTFS ↔ ext4)

**증상**
- Jellyfin·Nextcloud 컨테이너에서 외장 스토리지 접근 시 권한 오류

**원인**
- NTFS는 Linux 권한 체계(uid/gid)를 네이티브로 지원하지 않아 컨테이너 사용자 권한 매핑 실패

**해결 과정**
1. 포맷 유지를 위해 NTFS `umask=000` 마운트 옵션으로 임시 운영
2. 권한 구조의 근본적 한계 확인
3. 데이터 백업 → ext4 재포맷 → 서비스 재구성

### 5. 부팅 시퀀스 안정화 (Mount · Service Dependency)

**증상**
- 재부팅 시 외장 스토리지 미마운트로 서비스 기동 실패
- 부팅 직후 Telegram Bot 서비스 반복 종료·재시작

**원인**
- `/etc/fstab` 미등록 — 수동 마운트 의존 구조
- 네트워크 연결 전 서비스 실행으로 Telegram API 호출 실패

**해결**
- UUID 기반 fstab 등록으로 부팅 시 자동 마운트
- `After=network-online.target` / `Wants=network-online.target` 및 `RestartSec=10` 적용으로 재시작 루프 방지

---

## 📌 개선 진행

### Monitoring Stack 분리

현재 Raspberry Pi 내부에서 서비스와 모니터링이 함께 운영되는 구조로,
Host 장애 발생 시 Monitoring까지 영향을 받는 SPOF가 존재합니다.
운영 환경에서는 장애 감지 시스템 자체의 가용성도 중요하다는 점을 확인하고 개선 방향을 도출했습니다.

```
Raspberry Pi
 ├ Docker
 ├ Service
 └ Monitoring   ← Host 장애 시 동반 중단
```

**개선 방향:**
- Monitoring Stack을 별도 Cloud Instance(AWS EC2)로 분리
- 서비스 장애와 Host 장애를 독립적으로 감지하는 구조 설계
