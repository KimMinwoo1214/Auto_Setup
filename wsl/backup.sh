#!/usr/bin/env bash
set -euo pipefail
umask 077

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
mode=${1:-}
case "$mode" in
    core|dataset) ;;
    *) echo "Usage: bash $0 {core|dataset} [output-directory]" >&2; exit 2 ;;
esac
if (( $# > 2 )); then
    echo "Usage: bash $0 {core|dataset} [output-directory]" >&2
    exit 2
fi

home_dir=$(realpath -- "$HOME")
output_root=$(realpath -m -- "${2:-$script_dir/../wsl-backups}")
if [[ "$mode" == core ]]; then
    candidates=(ASW ros2_ws Pangolin ORB_SLAM3 Livox-SDK2 ROS2_Study
        automotive_software_practice git sensor Summer_Intership Documents Desktop
        my_obsidian Zotero orbslam_quick_start.sh run_orbslam_arena.sh)
    archive=core.tar.gz
else
    candidates=(dataset)
    archive=dataset.tar
fi

paths=()
for path in "${candidates[@]}"; do
    if [[ -e "$home_dir/$path" || -L "$home_dir/$path" ]]; then
        if [[ "$output_root/" == "$home_dir/$path/"* ]]; then
            echo "Backup output cannot be inside $home_dir/$path" >&2
            exit 2
        fi
        paths+=("$path")
    fi
done
if (( ${#paths[@]} == 0 )); then
    echo "No $mode backup sources found in $home_dir" >&2
    exit 1
fi

mkdir -p -- "$output_root"
work=$(mktemp -d -- "$output_root/.${mode}.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
destination="$output_root/$mode-$(date +%Y%m%d-%H%M%S)"
echo "Creating $mode backup in $output_root" >&2

if [[ "$mode" == core ]]; then
    metadata="$work/wsl-migration"
    mkdir -p -- "$metadata/config" "$metadata/conda"
    (
        cd -- "$home_dir"
        for path in .bashrc .zshrc .zshenv .profile .tmux.conf .gitconfig .gitignore_global \
            .inputrc .condarc .fzf.bash .fzf.zsh .oh-my-zsh .config/lvim .config/terminator \
            .config/Code/User/settings.json .config/Code/User/keybindings.json \
            .config/Code/User/snippets .config/git/ignore .agents/skills \
            .codex/config.toml .codex/AGENTS.md .codex/rules .codex/skills \
            .codex/memories/MEMORY.md .codex/memories/memory_summary.md \
            .codex/memories/extensions .codex/memories/rollout_summaries; do
            if [[ -e "$path" || -L "$path" ]]; then
                cp -a --parents -- "$path" "$metadata/config/"
            fi
        done
    )
    # Remove generated Oh My Zsh data from the staged copy only.
    if [[ -d "$metadata/config/.oh-my-zsh" && ! -L "$metadata/config/.oh-my-zsh" ]]; then
        rm -rf -- "$metadata/config/.oh-my-zsh/cache" "$metadata/config/.oh-my-zsh/log"
    fi

    {
        date -Is
        uname -m
        sed -n '/^PRETTY_NAME=/p' /etc/os-release
    } > "$metadata/source-system.txt"
    printf '%s\n' "${paths[@]}" > "$metadata/included-paths.txt"
    dpkg-query -W -f='${db:Status-Abbrev}\t${binary:Package}\t${Version}\n' |
        awk '$1 == "ii" {print $2 "\t" $3}' > "$metadata/apt-installed.tsv"
    apt-mark showmanual > "$metadata/apt-manual.txt"
    {
        for cache in "$home_dir"/lio_ws/build/*/CMakeCache.txt; do
            [[ -f "$cache" ]] || continue
            awk '/^(GTSAM_DIR|Pangolin_DIR|Sophus_DIR|ORB_SLAM3_LIBRARY|LIVOX_LIDAR_SDK_LIBRARY|LIVOX_LIDAR_SDK_INCLUDE_DIR):/ {print FILENAME ": " $0}' "$cache"
        done
        find /usr/local/include /usr/local/lib -maxdepth 4 \
            \( -iname '*livox*' -o -iname '*Pangolin*' -o -iname '*ORB_SLAM3*' \) -print 2>/dev/null || true
    } > "$metadata/slam-dependencies.txt"

    conda="$home_dir/miniconda3/bin/conda"
    if [[ -x "$conda" ]]; then
        for prefix in "$home_dir"/miniconda3/envs/*; do
            [[ -d "$prefix/conda-meta" ]] || continue
            env_name=${prefix##*/}
            CONDA_NO_PLUGINS=true "$conda" env export --prefix "$prefix" |
                sed '/^prefix: /d' > "$metadata/conda/$env_name.yml"
        done
    fi

    excludes=()
    for workspace in ros2_ws ASW/2026_AutomotiveSoftware_Final_Project_6 \
        ASW/JumpOver ASW/final-project/ros_ws ASW/automotive_software_mini_hackathon; do
        excludes+=("--exclude=$workspace/build" "--exclude=$workspace/install" "--exclude=$workspace/log")
    done
    excludes+=(--exclude=Pangolin/build --exclude=Documents/Pangolin/build)
    tar -czf "$work/$archive" "${excludes[@]}" \
        -C "$home_dir" "${paths[@]}" -C "$work" wsl-migration
else
    tar -cf "$work/$archive" --sparse -C "$home_dir" dataset
fi

(
    cd -- "$work"
    tar -tf "$archive" >/dev/null
    sha256sum -- "$archive" > SHA256SUMS
)
if [[ "$mode" == core ]]; then
    rm -rf -- "$metadata"
fi
mv -T --no-clobber -- "$work" "$destination"
if [[ -d "$work" ]]; then
    echo "Backup name already exists: $destination" >&2
    exit 1
fi
trap - EXIT
printf 'Backup complete: %s\n' "$destination"
