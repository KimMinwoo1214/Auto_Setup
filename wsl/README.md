# Ubuntu 22.04에서 WSL 2로 이전

Windows에서 문서 작업을 하고, Windows용 VS Code의 WSL 확장으로 WSL 안의 ROS 2 프로젝트를 열어 개발한다. 팀 프로젝트 README는 Ubuntu 22.04 x86_64와 ROS 2 Humble의 WSL 2 사용을 명시한다. `rosbag`을 재생하는 오프라인 LIO-SAM 실험도 먼저 WSL에서 확인한다. 소스와 빌드 디렉터리는 WSL의 `~/`에 두고, Windows 문서와 이전용 백업은 Windows 드라이브나 외장 SSD에 둔다. [VS Code에서 WSL 사용](https://learn.microsoft.com/en-us/windows/wsl/tutorials/wsl-vscode), [WSL 파일시스템 성능](https://learn.microsoft.com/en-us/windows/dev-environment/wsl-interop)

실시간 Livox UDP 수신, USB 센서, 외부 ROS 장비와의 DDS 검색, RViz의 대용량 포인트클라우드 표시가 중요하면 기존 Ubuntu를 실장비 검증에 계속 쓸 수 있다. 네이티브 Ubuntu는 USB·네트워크 인터페이스와 GPU 드라이버를 직접 사용한다. WSL에서는 USB를 `usbipd-win`으로 연결하고, Windows 11의 미러 네트워킹을 쓸 경우에도 Windows 방화벽과 실제 UDP 수신을 확인한다. RViz는 WSLg에서 열어 확인한다. [WSL USB 연결](https://learn.microsoft.com/en-us/windows/wsl/connect-usb), [WSL 네트워킹](https://learn.microsoft.com/en-us/windows/wsl/networking), [WSLg](https://learn.microsoft.com/en-us/windows/wsl/tutorials/gui-apps)

## 1. Ubuntu에서 백업 준비

`../wsl-backups/core-*` 중 가장 최근 폴더의 `core.tar.gz`와 `SHA256SUMS`를 사용한다. 이후 수정분을 포함하려면 Zotero와 편집기를 닫고 아래 명령으로 새 백업을 만든다.

```bash
cd ~/auto_setup
bash wsl/backup.sh core
```

- `core.tar.gz`에는 `ASW`, `ros2_ws`와 관련 프로젝트, Git 이력과 현재 파일, 문서, Obsidian, Zotero가 포함된다. 지정된 워크스페이스의 재생성 가능한 `build/`, `install/`, `log/`는 제외한다. `lio_ws`는 GitHub의 `mw` 브랜치에서 복원한다.
- 백업 안의 `wsl-migration/config/`에는 Zsh, Bash, tmux, Git, VS Code 사용자 설정과 일부 Codex 설정·규칙·스킬·메모리가 들어 있다. `wsl-migration/conda/`에는 `humble`, `auto_sensor_practice` 등 Miniconda 환경의 YAML이 들어 있다. APT 패키지 버전과 SLAM 의존성 경로는 `wsl-migration/`에서 확인한다.
- 백업 코드는 홈 최상위의 SSH 키, Git 자격증명, AWS 및 Codex 로그인 파일, Codex 세션 DB를 수집하지 않는다. WSL에서 필요한 서비스에는 새로 로그인한다. 백업에 개인 문서와 설정이 포함되므로 외장 SSD에 보관하거나 클라우드 업로드 전에 백업을 암호화한다. 예를 들어 백업 폴더 안에서 `gpg --symmetric --cipher-algo AES256 core.tar.gz`를 실행하면 `core.tar.gz.gpg`가 생성된다. 복원할 때 `gpg --output core.tar.gz --decrypt core.tar.gz.gpg`를 실행하고 체크섬을 확인한다.

데이터셋은 이미 만들어 둔 백업을 사용한다. 기존 LIO 실험 결과는 이전용 백업에서 제외한다. 외장 SSD의 `wsl-transfer/`에 `wsl/`과 최신 `core-*` 폴더만 복사한다.

## 2. Windows에 WSL 설치

관리자 PowerShell에서 설치한다. 설치 후 처음 Ubuntu를 열 때 사용자 이름은 `kmw`로 지정한다. 설정과 ROS 스크립트 일부가 `/home/kmw`를 참조한다.

```powershell
wsl --install -d Ubuntu-22.04
wsl --list --verbose
```

이미 설치된 경우 `wsl --list --verbose`에서 배포판 이름과 `VERSION`이 `2`인지 확인한다. Windows용 VS Code에 WSL 확장을 설치한 뒤 WSL 프로젝트에서 `code .`으로 연다. [WSL 설치 명령](https://learn.microsoft.com/en-us/windows/wsl/basic-commands)

## 3. WSL에서 가져오기

WSL Bash에서 다음 예시의 `/mnt/e`와 백업 폴더 이름을 실제 값으로 바꾼다. 아래의 `core-*` 폴더와 `wsl/`은 같은 상위 폴더에 복사했다고 가정한다.

```bash
backup='/mnt/e/wsl-transfer/core-YYYYMMDD-HHMMSS'
(
  cd "$backup" && sha256sum -c SHA256SUMS
) && mkdir -m 700 ~/wsl-restore && \
  tar -xzf "$backup/core.tar.gz" -C ~/wsl-restore --no-same-owner

bash /mnt/e/wsl-transfer/wsl/install.sh
```

체크섬이 맞으면 임시 폴더에 압축을 푼다. 기존 `~/wsl-restore`가 있으면 새 이름을 사용한다. 검증한 뒤 프로젝트를 홈으로 옮긴다. 아래 예시에서 `mv -nT`는 대상 경로가 이미 있으면 건너뛴다. 건너뛴 프로젝트와 나머지 자료는 `~/wsl-restore`에 있다. 두 버전이 있으면 변경 내용을 비교한다.

```bash
for project in ASW ros2_ws Pangolin; do
  mv -nT "$HOME/wsl-restore/$project" "$HOME/$project"
done

git clone --branch mw https://github.com/KimMinwoo1214/LIO_WS.git "$HOME/lio_ws"
```

`~/wsl-restore/wsl-migration/config/`의 설정은 필요한 파일을 골라 복원한다. `.bashrc`, `.zshrc`, `.zshenv`, Codex의 `config.toml`에는 설치 경로와 외부 도구 설정이 있으므로 기존 설정과 비교한다. Codex는 WSL에 설치하고 로그인한 뒤 개인 규칙이나 설정을 병합한다. Obsidian과 Zotero를 Windows에서 쓸 경우, 보관함을 Windows 쪽에 복사한 뒤 앱에서 해당 위치를 열고 DB·첨부 파일을 확인한다.

Miniconda는 [공식 Linux 설치 절차](https://www.anaconda.com/docs/getting-started/miniconda/install)에 따라 `~/miniconda3`에 설치한다. 복원할 환경 이름을 골라 생성한다. YAML의 `pip` 섹션에 로컬 경로가 생긴 경우 해당 프로젝트를 복원한 경로로 수정한다. ROS C++ 프로젝트는 Conda 환경이 활성화되지 않은 셸에서 빌드한다.

```bash
~/miniconda3/bin/conda env create -f ~/wsl-restore/wsl-migration/conda/humble.yml
~/miniconda3/bin/conda env create -f ~/wsl-restore/wsl-migration/conda/auto_sensor_practice.yml
```

오프라인 실험이 필요해지면 기존 데이터셋 백업에서 사용할 rosbag만 꺼낸다. `/home/kmw/dataset`을 참조하는 실행 스크립트에는 실제 데이터 경로를 지정하거나 원래 폴더 구조를 맞춘다.

## 4. ROS 2 작업 확인

**ASW 팀 프로젝트**의 `colcon build`와 `colcon test`를 확인한다. WSLg에서 `rviz2` 실행과 `launch.sh`의 Terminator 창 네 개가 열리는지도 확인한다.

```bash
source /opt/ros/humble/setup.bash
cd ~/ASW/2026_AutomotiveSoftware_Final_Project_6
git status --short --branch
rosdep install --from-paths src --ignore-src --rosdistro humble -r -y
colcon build
colcon test && colcon test-result --verbose
./launch.sh
```

**LIO-SAM**은 새 Bash 셸에서 먼저 필요한 패키지만 빌드한다. `ros2 bag info`에서 실제 쓸 bag이 열리는지 확인하고, bag 재생 후 LiDAR·IMU 토픽과 RViz의 맵 출력을 확인한다. 현재 Ubuntu 빌드는 Humble 경로의 GTSAM을 사용한다.

```bash
source /opt/ros/humble/setup.bash
cd ~/lio_ws
colcon build --symlink-install --packages-select novatel_oem7_msgs lio_sam
source install/setup.bash
ros2 pkg prefix lio_sam
```

`livox_ros_driver2`와 `orbslam3`까지 빌드할 경우 별도 의존성을 설치한다. 기존 Ubuntu의 Livox SDK2는 `/usr/local`에 설치되어 있다. WSL에서는 [Livox SDK2 소스](https://github.com/Livox-SDK/Livox-SDK2)의 빌드 안내를 따른다. Pangolin 소스는 백업에 들어 있다. ORB-SLAM3 본체는 현재 홈의 `/home/kmw/ORB_SLAM3`에서 발견되지 않았다. `~/lio_ws/src/orbslam3_ros2/README.md`에 연결된 ORB-SLAM3 소스를 빌드하고, 래퍼의 `CMakeModules/FindORB_SLAM3.cmake` 경로가 실제 설치 위치와 일치하는지 확인한다.

ORB-SLAM3를 실행할 때는 저장소에 포함된 압축 어휘 파일을 푼다.

```bash
cd ~/lio_ws/src/orbslam3_ros2/vocabulary
tar -xzf ORBvoc.txt.tar.gz
```

팀 프로젝트와 오프라인 bag 재생이 통과하고, 필요한 센서 연결까지 실제로 확인한 뒤 기존 Ubuntu를 계속 둘지 결정한다. WSL 작업 환경이 안정되면 PowerShell에서 Windows 쪽에 `wsl --export Ubuntu-22.04 <백업경로.tar>`로 배포판 백업을 만들 수 있다. [WSL 내보내기와 가져오기](https://learn.microsoft.com/en-us/windows/wsl/basic-commands#export-a-distribution)
