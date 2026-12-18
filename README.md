# 🚀 NixOS + Home Manager (Unified Flake)

**yongminari**의 선언적(Declarative) 시스템 및 개인 환경 설정 저장소입니다.  
기존의 개별적인 NixOS 설정과 Home Manager 설정을 하나로 통합하여, **설치부터 앱 설정까지 한 번에** 복구할 수 있는 구조로 관리합니다.

## ✨ Features

- **🪟 Window Manager:** **Niri** (Scroll-based tiling compositor) - 현대적이고 매끄러운 사용자 경험.
- **⚡ Shell:** **Zsh** (Main), **Nushell (Experimental)**, **Bash** - **Starship** 테마 적용.
- **🛠️ Modern Core Utils:** `ls` → `eza`, `cat` → `bat`, `find` → `fd`, `grep` → `ripgrep`, `ps` → `procs`.
- **🚀 Advanced CLI Tools:** `gh` (GitHub), `podman-tui`, `xh` (HTTP), `sd` (sed replacement), `gping` (Visual Ping), `comma` (Run without install), `nix-tree`.
- **💻 Terminal:** **Kitty** (Default), **Ghostty** (SSH integration / GPU effects).
- **📝 Editor:** **Neovim** (Lua-based modular config).
  - **Enhanced:** Neovim 0.11 support, `git-conflict-nvim`, and refined LSP visuals.
- **🚀 Desktop Shell:** **Noctalia Shell** (Integrated Bar, Launcher, & Notifications).
- **🔒 Security:** **sops-nix** (Secret management) & **OpenSSH Server** included.
- **🌐 Network:** **WireGuard** (wg-quick with manual toggle).
- **🎨 Global Theme:** **Ayu Dark** (Local) / **Ayu Mirage** (Remote) - Unified aesthetics.

---

## 🔐 Secret Management & VPN

민감한 정보는 `sops-nix`로 안전하게 관리하며, VPN은 필요할 때만 수동으로 켭니다.

- **비밀 관리 가이드**: [docs/secrets-guide.md](docs/secrets-guide.md) 를 참고하세요.
- **WireGuard 제어**:
  - `vpn-on`: VPN 연결
  - `vpn-off`: VPN 해제
  - `vpn-stat`: 상태 확인

---

## 📂 Directory Structure

```text
nixos-home-manager/
├── flake.nix              # NixOS와 Home Manager 통합 엔트리포인트
├── home.nix               # 모든 호스트의 공통 사용자 설정
├── hosts/
│   └── <hostname>/        # 시스템·하드웨어 설정 및 home.nix의 화면·노트북 설정
├── modules/
│   ├── core/              # 공통 NixOS, 셸, 테마, 컨테이너 기반 설정
│   ├── desktop/           # Niri, 터미널, 데스크톱 앱
│   ├── dev/               # 개발 도구와 Neovim
│   ├── hardware/          # 장치별 하드웨어 모듈
│   └── services/          # Noctalia, WireGuard, 호스트별 서비스
├── checks/                # 생성된 설정·초기화·셸 스크립트 검증
├── scripts/               # 사용자 도구 업데이트 및 초기화 스크립트
└── docs/                  # 운영 및 장치별 참고 문서
```

---

## 🚀 Installation & Adding New Host

새로운 컴퓨터에 NixOS를 설치하거나, 기존 프로젝트에 새로운 기기를 추가하는 방법입니다.

### 1. 저장소 클론 (새 기기 기준)
```bash
git clone <YOUR_REPO_URL> ~/nixos-home-manager
cd ~/nixos-home-manager
```

### 2. 새로운 호스트 추가 절차
1.  **폴더 생성:** `hosts/` 폴더 아래에 원하는 호스트 이름으로 폴더를 만듭니다.
    ```bash
    mkdir -p hosts/<new-hostname>
    ```
2.  **하드웨어 설정 복사:** 해당 기기에서 생성된 파일을 복사해옵니다.
    ```bash
    cp /etc/nixos/hardware-configuration.nix ./hosts/<new-hostname>/
    ```
3.  **설정 파일 생성:** 기존 호스트의 `configuration.nix`와 `home.nix`를 복사한 뒤 호스트 이름, 하드웨어, 화면 배치, `local.desktop.isLaptop`을 수정합니다. 회사 CA는 필요한 경우에만 `modules/core/company-ca.nix`를 임포트합니다.
4.  **Flake 등록:** `flake.nix`의 `hostNames` 목록에 새 호스트 이름을 추가합니다.

### 3. 시스템 적용 (첫 빌드 시)
Flake를 사용하여 시스템 엔진과 모든 유저 설정을 한 번에 적용합니다.
```bash
# Git에 파일을 먼저 등록해야 Flake가 인식합니다.
git add .
sudo nixos-rebuild switch --flake .#<hostname>
```

---
## 검증 및 복구

- `nix flake check --no-update-lock-file`: 두 호스트의 NixOS·독립 Home Manager 평가, 생성된 Niri 설정, 터치패드 초기화·상태 보존, 셸 스크립트를 검사합니다.
- `nh home build .` / `nh os build .`: 현재 호스트의 실제 빌드를 검증합니다. 설정을 적용하지 않습니다.
- 사용자 변경과 시스템 변경의 적용·롤백 범위: [docs/nh.md](docs/nh.md)
- 새 설치에서의 비밀키·데이터 복구: [docs/secrets-guide.md](docs/secrets-guide.md)

## 🛠️ Management Guide

이 프로젝트는 더 나은 사용자 경험을 위해 **`nh` (Nix Helper)**를 사용합니다. 
> ⚠️ **주의:** `nh`는 이 설정을 통해 처음으로 시스템을 빌드한 이후부터 사용 가능합니다. 최초 설치 시에는 아래의 **표준 명령어**를 사용하세요.

### 1. 설정 변경 적용 (Switch)

| 대상 | nh 명령어 (권장) | 표준 명령어 (Native) |
| :--- | :--- | :--- |
| **전체 (시스템+유저)** | `ns` | `sudo nixos-rebuild switch --flake ~/nixos-home-manager#<hostname>` |
| **유저 전용** | `hms` | `home-manager switch --flake ~/nixos-home-manager#yongminari@<hostname>` |

- `nh`는 빌드 시 `nix-output-monitor`를 통한 시각적 로그를 제공하며, `hms`와 `ns`는 현재 사용자의 홈에서 저장소 경로를 계산하여 직접 전달합니다.
- `nh home switch`는 `yongminari@<현재 hostname>` 출력을 선택하므로 `ns`에 포함된 Home Manager와 동일한 호스트 정보를 사용합니다.

### 2. 패키지 업데이트 및 청소

| 작업 | nh 명령어 | 표준 명령어 (Native) |
| :--- | :--- | :--- |
| **입력 소스 갱신** | - | `nix flake update` |
| **시스템 업데이트** | `nh os switch` | `sudo nixos-rebuild switch --flake .#<hostname>` |
| **오래된 세대 청소** | `nh clean all` | `nix-collect-garbage -d` |

상세한 `nh` 사용법은 [docs/nh.md](docs/nh.md)를 참고하세요.

### 3. Distrobox 공용 홈 사용

Distrobox는 기본값대로 호스트의 홈 디렉터리를 공유합니다. 따라서 별도 `--home` 없이 컨테이너를 생성하고, 호스트와 컨테이너에서 같은 작업공간을 사용합니다.

```bash
distrobox create --name <name> --image <image>
distrobox enter <name>
cd ~/Workspace/nx_ws
```

Nixpkgs의 Distrobox 패키지는 `/nix`도 자동으로 마운트하므로 Home Manager가 제공하는 Zsh, Bash, Nushell, Starship, Zellij, Neovim 설정을 호스트와 동일하게 사용합니다. 별도의 컨테이너용 셸 프로필이나 컨테이너 이름별 설정은 관리하지 않습니다.

### 4. Android 개발 및 AI 테스트

두 호스트에서 `hms` 적용 후 다시 로그인합니다. [공통 모듈](modules/dev/android.nix)이 JDK 21, Android SDK 36, Build Tools 35.0.0·36.0.0, ADB와 Google APIs x86_64 이미지를 제공합니다. SDK는 읽기 전용입니다. 프로젝트의 `compileSdk`나 Build Tools 요구 사항이 다르면 모듈에서 조정합니다. Gradle은 앱 저장소에 포함된 `./gradlew`를 사용합니다.

1. 실물 폰의 USB·무선 ADB 연결을 해제합니다. 한 터미널에서 `android-avd`를 실행해 둡니다. 첫 실행 시 가상 기기를 생성하고 이후에는 데이터를 재사용합니다.
2. 다른 터미널에서 앱 저장소로 이동해 테스트합니다. `adb devices`에 `emulator-5554`만 있고 부팅 상태가 `1`이면 기기 테스트를 실행합니다. `connectedDebugAndroidTest`는 연결된 여러 기기에서 실행될 수 있습니다.

```bash
./gradlew testDebugUnitTest
adb devices
adb -s emulator-5554 shell getprop sys.boot_completed
./gradlew connectedDebugAndroidTest
adb -s emulator-5554 exec-out screencap -p > screen.png
adb -s emulator-5554 emu kill
```

실물 폰에 설치할 때는 USB 디버깅을 허용한 뒤 `adb devices`에서 일련번호를 확인합니다. 아래 예시는 기본 app 모듈 기준입니다.

```bash
./gradlew :app:assembleDebug
adb -s "폰_일련번호" install -r app/build/outputs/apk/debug/app-debug.apk
```

---

후속 구현 분리 계획과 데모 제작 항목은 [TODO](docs/TODO.md)에서 관리합니다.

## 🖥️ Desktop Quick Start

모든 호스트는 창 열기 먼지 효과, 하단 중앙으로 접히는 종이 지니 닫기, 리사이즈 스프링,
모니터 전환 ripple과 워크스페이스 배경 왜곡을 공통으로 사용합니다.
`Super + Q`는 대상 창을 플로팅으로 전환해 축소·중앙 이동한 뒤, 같은 작업공간에 남은 타일 창으로 포커스를 넘기고 원래 창을 닫습니다. 이미 플로팅인 창은 전환과 축소·이동을 생략합니다.
닫기 애니메이션 중에도 `Super + Q`로 다음 창을 닫을 수 있습니다.
호스트별 효과 변경은 `local.desktop` 옵션에서 재정의할 수 있습니다.

### ⌨️ Keybindings (Niri)
| Shortcut | Action |
| :--- | :--- |
| **`Super + Enter`** | Kitty 터미널 실행 |
| **`Super + Space`** | Noctalia 앱 런처 실행 |
| **`Super + N`** | Noctalia 알림 및 컨트롤 센터 토글 |
| **`Super + Shift + W`** | Wallhaven 무작위 배경화면 가져오기 (`fetch-wallhaven`) |
| **`Super + Q`** | 현재 창 닫기 |
| **`Super + 1~9`** | 워크스페이스 이동 |
| **`Super + Ctrl + H`** | 왼쪽 모니터 활성화/비활성화 |
| **`Super + Ctrl + L`** | 오른쪽 모니터 활성화/비활성화 |
| **`Shift + Print`** | 영역 캡처 및 편집 (**Swappy**) |
| **`Print`** | 전체 화면 캡처 및 편집 (**Swappy**) |

### 🛠️ Git TUI (GitUI)
- 기본 `Shift + Tab`과 `Tab` 대신 **`Ctrl + h`**로 이전 탭, **`Ctrl + l`**로 다음 탭에 이동합니다. Zellij 안에서는 **`1`~`5`**로 탭을 직접 선택할 수 있습니다. `Ctrl + h`를 GitUI에 전달하려면 `Ctrl + Shift + h`로 Zellij 잠금 모드를 켭니다. 같은 키로 잠금을 풉니다.
- Stashes 탭에서 **`l`**(소문자 L)로 상세 내용을 봅니다. `Shift + S`는 선택한 커밋을 체크아웃하므로 주의하세요.
- 작업 트리 목록에서 **`Shift + D`**를 누르면 선택한 항목의 변경을 폐기할지 묻습니다. Status 탭의 파일 목록에서 **`Shift + U`**는 마지막 커밋을 취소할지 묻습니다.
- 스테이징 목록에서 선택한 항목을 해제하려면 **`Enter`**를 누릅니다.
- **`?`**: 도움말 열기

### 🇰🇷 한글 입력 (Fcitx5)

- 모든 NixOS 호스트에서 영어(US)와 Hangul 두벌식, `Shift+Space` 전환을 사용합니다.
- Fcitx5는 XDG 자동 시작으로 한 번만 실행하며, Niri에는 별도 실행 명령을 추가하지 않습니다.
- GTK/Qt 입력기 변수를 전역으로 강제하지 않고 네이티브 Wayland 입력 프로토콜을 사용합니다. XWayland 앱에는 `XMODIFIERS=@im=fcitx`가 제공됩니다.
- Obsidian은 Nixpkgs 래퍼가 Wayland IME와 text-input-v3 옵션을 자동으로 적용합니다.
- 적용: 각 호스트에서 `ns` 실행 후 로그아웃/로그인합니다. OS 환경 변수 변경이 포함되어 `hms`만으로는 전체 적용되지 않습니다.
- 확인: GTK 앱, Qt 앱, Chrome/Obsidian, Noctalia 런처에서 `Shift+Space`로 한글 조합·삭제·확정을 확인합니다. Chromium/Electron 앱은 버전과 실행 백엔드에 따라 별도 IME 옵션이 필요할 수 있습니다.

---

**Note:** 이 저장소는 `yongminari`의 개인 선호도에 최적화되어 있습니다. 재사용 시 `hosts/<hostname>/configuration.nix`의 호스트 이름 및 계정명을 확인하세요.
