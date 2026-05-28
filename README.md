# Pi_Home_Server
Raspberry Pi 및 Linux 기반 홈 서버
# Pi-Home-Server
> Raspberry Pi 기반 Linux 홈 서버 인프라 구축 및 운영

물리적 하드웨어(Raspberry Pi) 위에 Linux 기반 서버 인프라를 직접 설계·구축·운영하는 프로젝트. 단순 설치를 넘어 네트워크 트래픽 제어 및 외부 연동 인프라 구조 이해를 목표로 함.

---

## 🗺️ Network Architecture

```mermaid
graph TD
    Internet["🌐 External Network"] -->|Port Forwarding| Router["🏠 Gateway / Router"]
    Router -->|Static Private IP| RPI["🖥️ Raspberry Pi 400"]
    RPI --> Pihole["Pi-hole\n(Local DNS / Ad Block)"]
    RPI --> Jellyfin["Jellyfin\n(Media Streaming)"]
    LAN["📱 LAN Devices"] -->|DNS Query| Pihole
```

---

## 🛠️ Tech Stack

![Raspberry Pi](https://img.shields.io/badge/-Raspberry%20Pi-C51A4A?logo=Raspberry-Pi&logoColor=white)
![Linux](https://img.shields.io/badge/-Linux-FCC624?logo=linux&logoColor=black)
![Pi-hole](https://img.shields.io/badge/-Pi--hole-96060C?logo=pi-hole&logoColor=white)
![Jellyfin](https://img.shields.io/badge/-Jellyfin-00A4DC?logo=jellyfin&logoColor=white)

| 분류 | 내용 |
|---|---|
| OS | Raspberry Pi OS (Debian 기반) |
| Networking | TCP/IP, DNS, Port Forwarding, Static IP |
| Services | Pi-hole (DNS Sinkhole), Jellyfin (Media Server) |

---

## 🚀 주요 구현 내용

### 1. Linux 서버 환경 구축
- OS 이미징부터 SSH 원격 접속 환경 구성 및 CLI 기반 운영
- DHCP 환경에서 Static IP 할당으로 서버 네트워크 식별자 고정
- APT 패키지 관리, 프로세스 모니터링, 디스크 용량 관리 등 시스템 운영

### 2. Pi-hole — 로컬 DNS 기반 트래픽 제어
- Gateway DNS를 Pi-hole로 변경하여 내부망 전체 DNS 쿼리 중앙화
- 광고·트래킹 도메인 Blocklist/Allowlist 정책 설정으로 아웃바운드 트래픽 필터링
- DNS 쿼리 로그 실시간 모니터링으로 네트워크 트래픽 가시성 확보

### 3. Jellyfin — 미디어 서버 외부 연동
- 공유기 포트 포워딩 + ufw 인바운드 정책 설정으로 외부망 접근 구현
- 스트리밍 부하 시 CPU/MEM/대역폭 리소스 모니터링

---

## 💡 Troubleshooting

**CGNAT 외부 접속 불가**
- 증상: 포트 포워딩 설정 후에도 외부 접속 실패
- 원인: ISP 레벨 CGNAT으로 인한 공인 IP 미할당 확인
- 해결: 외부 IP 매핑 상태 재분석 후 네트워크 경로 재구성
