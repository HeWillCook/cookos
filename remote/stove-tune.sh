#!/bin/sh
# Idempotent Ubuntu LTS tuning for Stove (headless agent & build VM on Proxmox).
# Review before running:
#   sudo ./remote/stove-tune.sh --check
#   sudo ./remote/stove-tune.sh
set -eu

mode=apply
target_user=${SUDO_USER:-${USER:-}}

usage() {
    cat <<'EOF'
Usage: sudo ./remote/stove-tune.sh [--check] [--user <name>]

Apply CookOS kernel, memory, TRIM, Proxmox guest, Docker log, and linger
settings on Stove (Ubuntu LTS).

Options:
  --check        Report what would change without modifying the system
  --user <name>  User to enable systemd linger for (defaults to $SUDO_USER)
  -h, --help     Show this help
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --check)
            mode=check
            shift
            ;;
        --user)
            shift
            [ "$#" -gt 0 ] || { usage >&2; exit 2; }
            target_user=$1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'Unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [ "$(uname -s)" != Linux ]; then
    printf 'stove-tune.sh is for Ubuntu Linux (Stove), not %s.\n' "$(uname -s)" >&2
    exit 1
fi

if [ "$mode" = apply ] && [ "$(id -u)" -ne 0 ]; then
    printf 'Run with sudo: sudo %s\n' "$0" >&2
    exit 1
fi

issues=0

write_managed() {
    dest=$1
    label=$2
    content=$3

    if [ -f "$dest" ] && printf '%s\n' "$content" | cmp -s - "$dest"; then
        printf '  ok       %-24s %s\n' "$label" "$dest"
        return 0
    fi

    if [ "$mode" = check ]; then
        printf '  pending  %-24s %s\n' "$label" "$dest"
        issues=1
        return 0
    fi

    mkdir -p "$(dirname "$dest")"
    printf '%s\n' "$content" >"$dest"
    printf '  updated  %-24s %s\n' "$label" "$dest"
}

ensure_service() {
    unit=$1
    label=$2

    if ! command -v systemctl >/dev/null 2>&1; then
        printf '  skip     %-24s (no systemctl)\n' "$label"
        return 0
    fi

    if ! systemctl list-unit-files "$unit" >/dev/null 2>&1 || \
       ! systemctl list-unit-files "$unit" | grep -Fq "$unit"; then
        printf '  missing  %-24s %s (install package first)\n' "$label" "$unit"
        issues=1
        return 0
    fi

    if systemctl is-enabled "$unit" >/dev/null 2>&1 && systemctl is-active "$unit" >/dev/null 2>&1; then
        printf '  ok       %-24s %s\n' "$label" "$unit"
        return 0
    fi

    if [ "$mode" = check ]; then
        printf '  pending  %-24s %s\n' "$label" "$unit"
        issues=1
        return 0
    fi

    systemctl enable --now "$unit" >/dev/null
    printf '  enabled  %-24s %s\n' "$label" "$unit"
}

printf 'CookOS  /  Stove tune (%s)\n\n' "$mode"

# 1. File watch limits for parallel agents/worktrees/dev servers + zram paging
sysctl_content='# CookOS Stove tuning (parallel coding agents, dev servers, zram)
fs.inotify.max_user_watches = 524288
fs.inotify.max_user_instances = 8192
vm.page-cluster = 0
net.core.somaxconn = 1024'

write_managed "/etc/sysctl.d/99-cookos-stove.conf" "sysctl limits" "$sysctl_content"
if [ "$mode" = apply ]; then
    sysctl --system >/dev/null
fi

# 2. Compressed in-RAM swap (absorbs build/agent spikes without NVMe thrashing)
zram_content='[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100'

write_managed "/etc/systemd/zram-generator.conf" "zram swap" "$zram_content"
if [ "$mode" = apply ] && command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
    if systemctl list-unit-files 'systemd-zram-setup@.service' 2>/dev/null | grep -Fq systemd-zram-setup; then
        systemctl start systemd-zram-setup@zram0.service 2>/dev/null || true
    fi
fi

# 3. Early OOM killer so a runaway build/agent never freezes SSH or T3
earlyoom_content='# CookOS Stove: kill runaway builds/agents before the kernel locks up SSH
EARLYOOM_ARGS="-r 3600 -m 5 -s 10 --avoid '\''(systemd|sshd|tailscaled|t3|tmux|dockerd|containerd)'\''"'

write_managed "/etc/default/earlyoom" "earlyoom config" "$earlyoom_content"
ensure_service "earlyoom.service" "earlyoom service"
if [ "$mode" = apply ] && systemctl is-active earlyoom.service >/dev/null 2>&1; then
    systemctl restart earlyoom.service
fi

# 4. Proxmox guest agent (clean shutdowns + fsfreeze backups) and SSD TRIM
ensure_service "qemu-guest-agent.service" "qemu guest agent"
ensure_service "fstrim.timer" "weekly fstrim"

# 5. Security updates stay on, but never reboot mid-run overnight
apt_no_reboot='// CookOS Stove: never auto-reboot an active dev/agent VM overnight
Unattended-Upgrade::Automatic-Reboot "false";'

write_managed "/etc/apt/apt.conf.d/51cookos-no-auto-reboot" "no auto-reboot" "$apt_no_reboot"

# 6. Docker log rotation (prevent chatty containers from filling the 200 GB disk)
docker_cfg="/etc/docker/daemon.json"
docker_content='{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}'

if command -v docker >/dev/null 2>&1 || [ -d /etc/docker ]; then
    if [ -f "$docker_cfg" ] && ! printf '%s\n' "$docker_content" | cmp -s - "$docker_cfg"; then
        if grep -Fq '"max-size"' "$docker_cfg"; then
            printf '  ok       %-24s %s (custom config has log limits)\n' "docker log limits" "$docker_cfg"
        else
            printf '  manual   %-24s %s exists without max-size; merge log-opts manually\n' "docker log limits" "$docker_cfg"
            issues=1
        fi
    else
        write_managed "$docker_cfg" "docker log limits" "$docker_content"
        if [ "$mode" = apply ] && systemctl is-active docker.service >/dev/null 2>&1; then
            systemctl reload-or-restart docker.service
        fi
    fi
else
    printf '  skip     %-24s (docker not installed yet)\n' "docker log limits"
fi

# 7. Systemd user linger so t3 service starts on boot and survives SSH logout
if [ -n "$target_user" ] && [ "$target_user" != root ] && command -v loginctl >/dev/null 2>&1; then
    linger_state=$(loginctl show-user "$target_user" -p Linger --value 2>/dev/null || echo "no")
    if [ "$linger_state" = yes ]; then
        printf '  ok       %-24s %s\n' "systemd linger" "$target_user"
    elif [ "$mode" = check ]; then
        printf '  pending  %-24s %s\n' "systemd linger" "$target_user"
        issues=1
    else
        loginctl enable-linger "$target_user"
        printf '  enabled  %-24s %s\n' "systemd linger" "$target_user"
    fi
else
    printf '  skip     %-24s (pass --user <name> for a non-root user)\n' "systemd linger"
fi

# 8. Login shell check (from t3os: keep /bin/bash for reliable agent tool calls)
if [ -n "$target_user" ] && [ "$target_user" != root ]; then
    login_shell=$(getent passwd "$target_user" | cut -d: -f7 || true)
    if [ "$login_shell" = /bin/bash ] || [ "$login_shell" = /usr/bin/bash ]; then
        printf '  ok       %-24s %s (%s)\n' "login shell" "$target_user" "$login_shell"
    else
        printf '  warn     %-24s %s is %s (keep /bin/bash so agents avoid Zsh quirks)\n' "login shell" "$target_user" "${login_shell:-unknown}"
        issues=1
    fi
fi

if [ "$mode" = check ]; then
    if [ "$issues" -eq 0 ]; then
        printf '\nAll Stove tuning checks passed.\n'
    else
        printf '\nRun `sudo ./remote/stove-tune.sh` to apply pending items.\n'
    fi
    exit "$issues"
fi

printf '\nDone. Verify with: sudo ./remote/stove-tune.sh --check\n'
