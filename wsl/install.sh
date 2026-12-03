#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} == --help ]]; then
    echo 'Usage: bash install.sh (run as a regular user inside WSL 2 Ubuntu 22.04 x86_64)'
    exit 0
fi
if (( $# != 0 || EUID == 0 )); then
    echo 'Run as your regular WSL user. The script calls sudo for apt.' >&2
    exit 2
fi

. /etc/os-release
if [[ $ID != ubuntu || $VERSION_ID != 22.04 || $(uname -m) != x86_64 || $(uname -r) != *WSL2* ]]; then
    echo 'This installer requires Windows WSL 2 with Ubuntu 22.04 x86_64.' >&2
    exit 2
fi

sudo apt-get update
sudo apt-get install -y --no-remove ca-certificates curl software-properties-common
sudo add-apt-repository -y universe

if ! dpkg-query -W -f='${db:Status-Abbrev}' ros2-apt-source 2>/dev/null | grep -q '^ii'; then
    if sudo grep -rsEq 'packages\.ros\.org/ros2/ubuntu' /etc/apt/sources.list /etc/apt/sources.list.d; then
        echo 'An existing ROS apt source was found. Migrate it to ros2-apt-source first to avoid conflicting signing keys.' >&2
        exit 1
    fi
    download_dir=$(mktemp -d)
    trap 'rm -rf -- "$download_dir"' EXIT
    release_url=$(curl -fsSL -o /dev/null -w '%{url_effective}' \
        https://github.com/ros-infrastructure/ros-apt-source/releases/latest)
    release=${release_url##*/}
    if [[ ! "$release" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "Unexpected ros2-apt-source release: $release" >&2
        exit 1
    fi
    curl -fsSL -o "$download_dir/ros2-apt-source.deb" \
        "https://github.com/ros-infrastructure/ros-apt-source/releases/download/$release/ros2-apt-source_$release.jammy_all.deb"
    sudo dpkg -i "$download_dir/ros2-apt-source.deb"
fi

sudo apt-get update
sudo apt-get install -y --no-remove --only-upgrade systemd udev
sudo apt-get install -y --no-remove \
    build-essential cmake pkg-config gdb git rsync zsh tmux vim unzip \
    terminator ffmpeg mesa-utils tesseract-ocr tesseract-ocr-kor \
    libboost-all-dev libeigen3-dev libopencv-dev libpcl-dev \
    ros-dev-tools ros-humble-desktop ros-humble-gtsam ros-humble-pcl-ros \
    ros-humble-rviz-2d-overlay-msgs ros-humble-rviz-2d-overlay-plugins \
    ros-humble-sophus ros-humble-xacro

if [[ ! -f /etc/ros/rosdep/sources.list.d/20-default.list ]]; then
    sudo rosdep init
fi
rosdep update --rosdistro humble
echo 'ROS 2 Humble is ready. Open a clean Bash shell and run: source /opt/ros/humble/setup.bash'
