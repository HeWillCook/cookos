# Kitchen Bring-Up Runbook (The Beelink)

The single, end-to-end checklist for bringing **The Kitchen** (Beelink Proxmox host), **Stove** (Ubuntu dev + T3 agent VM), **Pantry** (Syncthing + archive VM), **Freezer** (1 TB backup SSD), and later **Oven** (isolated public host) online.

Every step is tagged so you know who does what:
- **`[You]`** — physical machine, BIOS, Proxmox UI, passwords, or approving a host fingerprint.
- **`[Agent]`** — commands a T3 Code agent on The Counter (or Stove once linked) can run or verify with you.

> **Start a helper thread tomorrow with this prompt:**
> `Read remote/stove-setup.md, HOUSE-RULES.md, and sous/COOKOS.md. We are bringing up The Kitchen and Stove today. Guide me one step at a time starting at Phase 1, run any [Agent] checks you can from here, and tell me the exact command or UI click for every [You] step.`

---

## Locked Architecture at a Glance

Everything below matches [HOUSE-RULES.md](../HOUSE-RULES.md) and [sous/COOKOS.md](../sous/COOKOS.md). Keep these exact Tailscale hostnames so `ssh`, `cook status`, and **The Pass** (`cook pass kitchen`) all line up automatically.

| Machine | Tailscale host | OS | RAM | Disk | Boot order | Backup schedule |
| --- | --- | --- | --- | --- | --- | --- |
| **The Kitchen** | `kitchen` | Proxmox VE (LVM-Thin on 1 TB NVMe) | 32 GB host | 1 TB NVMe | Host | — |
| **Pantry** | `pantry` | Ubuntu 24.04 LTS Server (headless) | 4 GB | 300 GB | `1` | Nightly → Freezer (own job) + off-site |
| **Stove** | `stove` | Ubuntu 24.04 LTS Server (headless) | 16 GB | 200 GB | `2` | Weekly → Freezer (own job) |
| **Oven** *(later)* | *(isolated)* | Ubuntu 24.04 LTS Server (headless) | 4 GB | 40 GB | `3` | Weekly → Freezer (own job) |
| **Freezer** | *(USB on Kitchen)* | Proxmox backup storage | — | 1 TB SSD | — | Holds VM backups + Pantry copies |

That leaves ~8 GB RAM and 350+ GB NVMe free for Proxmox, snapshots, and throwaway lab VMs.

### Non-negotiable rules
1. **LVM-Thin, not ZFS** on the single 1 TB NVMe (saves RAM and prevents unnecessary consumer SSD wear while keeping instant VM snapshots).
2. **One Proxmox backup job per VM** (not one combined job for multiple VMs)—Proxmox only tags single-VM backup tasks with the VMID, which is what **The Pass** reads to show each VM's last good backup.
3. **Keep `/bin/bash` as Stove's login shell** (borrowed from `t3os`)—AI agents hit far fewer quoting/newline failures in Bash than Zsh. Launch `zsh` inside interactive `tmux` only if you want it for yourself.
4. **Separate keys & least privilege**—`cook_kitchen_ed25519` (passphrase NOT in Keychain) is only for Proxmox admin; never copy it onto Stove, Pantry, or Oven.
5. **Keep secrets off Git**—real Tailscale addresses, usernames, tokens, and private keys stay in `~/.ssh/`, macOS Keychain, and `~/.config/cookos/`.

---

## Phase 0 — Local Prep on The Counter *(5 min)*

1. **`[Agent]`** Verify your Mac keys and SSH config slot exist:
   ```sh
   ls -la ~/.ssh/cook_*_ed25519* ~/.ssh/config.d/cookos.conf
   cook doctor
   ```
   - Expected keys: `cook_stove_ed25519` (Keychain passphrase), `cook_kitchen_ed25519` (manual passphrase, NOT in Keychain).
   - If you also want a dedicated key for Pantry now:
     ```sh
     ssh-keygen -t ed25519 -f ~/.ssh/cook_pantry_ed25519 -C "cook-pantry"
     ```
2. **`[You]`** Flash a USB stick with the **Proxmox VE** ISO (BalenaEtcher or `dd`), and download the **Ubuntu 24.04 LTS Server** ISO (you will upload it to Proxmox right after install).

---

## Phase 1 — The Kitchen (Beelink + Proxmox VE + Freezer + The Pass) *(30–45 min)*

### 1.1 BIOS & Proxmox install `[You]`
1. Plug in Ethernet, monitor, keyboard, and the Proxmox USB stick.
2. In BIOS:
   - Enable **Restore on AC Power Loss → Power On** (auto-recovers after power blinks).
   - Confirm CPU virtualization (`VT-x` / `AMD-V`) is enabled.
3. Install **Proxmox VE** onto the 1 TB internal NVMe using default **ext4 / LVM-Thin** (`local` + `local-lvm`). Set hostname to `kitchen` (e.g., `kitchen.home.arpa`), static LAN IP (or DHCP reservation on your router), and a strong root password stored in your password manager.
4. Unplug the USB stick and reboot. Open `https://<kitchen-lan-ip>:8006` in Zen on The Counter.

> **No network on a Beelink that last ran Windows?** If the port lights are on but the router never answers (the installer shows `192.168.100.2`, or `ip -s link show nic0` counts every packet as missed), shut down, unplug the power for 30 seconds and start again.

### 1.2 Repositories, SSH key, and Tailscale `[You]`
In the Proxmox Web UI (**Node `kitchen` → Updates → Repositories**):
1. Disable `pve-enterprise` (and `ceph` enterprise if present).
2. Add `pve-no-subscription`.
3. In the Proxmox Shell (`kitchen` → **Shell**):
   ```sh
   apt update && apt full-upgrade -y
   ```
4. Add `~/.ssh/cook_kitchen_ed25519.pub` to `/root/.ssh/authorized_keys`, verify key login, then set `PasswordAuthentication no` in `/etc/ssh/sshd_config.d/99-cookos.conf` and run `systemctl reload ssh`.
5. Install Tailscale on Proxmox (`curl -fsSL https://tailscale.com/install.sh | sh && tailscale up --hostname=kitchen`).
6. Record Proxmox's SSH host key fingerprint from the local console:
   ```sh
   ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
   ```

### 1.3 Attach Freezer (1 TB backup drive) `[You]`
1. Plug the separate 1 TB drive (**Freezer**, ours is a hard drive) into a fast USB port on the Beelink.
2. In Proxmox UI: **Node `kitchen` → Disks → Directory → Create: Directory** on the Freezer drive (ext4, name `freezer`), then under **Datacenter → Storage → `freezer` → Edit**, set **Content** to `VZDump backup file`.
3. Never pass Freezer into Stove or Oven.

### 1.4 Connect The Counter & The Pass `[You]` + `[Agent]`
1. **`[You]`** Copy [ssh-config.example](ssh-config.example) blocks into `~/.ssh/config.d/cookos.conf` and fill in `Host kitchen`.
2. **`[You]`** Test `ssh kitchen` in a fresh Ghostty tab. Confirm the fingerprint matches step 1.2.6 before typing `yes`, and confirm it prompts for your Kitchen passphrase.
3. **`[You]`** Connect **The Pass** to Proxmox (read-only `PVEAuditor` token stored in macOS Keychain):
   ```sh
   cook pass kitchen
   ```
   Follow its prompts—it prints the exact 4 commands (`pveum` + `openssl x509`) to run in the Kitchen console, pins the certificate, and verifies the token.
4. **`[Agent]`** Confirm The Pass sees The Kitchen:
   ```sh
   cook pass --json kitchen
   ```

---

## Phase 2 — Stove (Ubuntu 24.04 LTS + CookOS + Headless T3 Code) *(30–45 min)*

### 2.1 Create the `stove` VM `[You]`
Upload the **Ubuntu 24.04 LTS Server** ISO to `local` in Proxmox (**`local` → ISO Images → Upload**), then create VM `stove` with these exact hardware settings (reuse the same disk/agent pattern for Pantry and Oven):

| Setting | Value | Why |
| --- | --- | --- |
| CPU | `host` (4–8 cores) | Full x86_64 instructions (AVX, etc.) for builds & Docker |
| Memory | `16384` MiB (**Ballooning Device** on, **Minimum memory** the same) | RAM stays fixed, and Proxmox still sees how much is really in use |
| SCSI Controller | `VirtIO SCSI single` | Required for proper TRIM and per-disk IO threads |
| Hard Disk | `200` GiB on `local-lvm`, **Discard** ✓, **SSD emulation** ✓, **IO thread** ✓ | Lets `fstrim` return deleted worktree/Docker space to LVM-Thin |
| Options → QEMU Guest Agent | **Enabled** (freeze FS on backup ✓) | Clean shutdowns, crash-consistent backups, IP reporting |
| Options → Start at boot | **Yes**, Start/Shutdown order `2` | Recovers cleanly after Pantry (`1`) on power loss |
| Display / Desktop | Default console only (no desktop installed) | Headless VM; T3 runs headless Chromium on demand |

During the Ubuntu Server installer:
- Hostname: `stove`
- Non-root username (e.g. `will`); keep default login shell **`/bin/bash`** (do **not** `chsh` to `zsh`).
- Check **Install OpenSSH server**.
- Under storage, **untick “Set up this disk as an LVM group”**. With it on, Ubuntu uses only part of the disk. The same goes for Pantry and Oven.

### 2.2 Lock down SSH & join Tailscale `[You]`
In the Stove VM console:
1. Add `~/.ssh/cook_stove_ed25519.pub` to `~/.ssh/authorized_keys` (`chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys`).
2. Disable SSH password and root logins:
   ```sh
   printf 'PasswordAuthentication no\nPermitRootLogin no\n' | sudo tee /etc/ssh/sshd_config.d/00-cookos.conf
   sudo systemctl reload ssh
   sudo sshd -T | grep -E '^(passwordauthentication|permitrootlogin) '   # both must say no
   ```
   The name must sort before Ubuntu's `50-cloud-init.conf`, which allows passwords. SSH keeps the first value it reads.
3. Install Tailscale:
   ```sh
   curl -fsSL https://tailscale.com/install.sh | sh
   sudo tailscale up --hostname=stove
   ```
4. Print Stove's SSH host key fingerprint:
   ```sh
   ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
   ```
5. On The Counter, uncomment `Host stove` in `~/.ssh/config.d/cookos.conf`, run `ssh stove` in a fresh Ghostty tab (outside local tmux), and verify the fingerprint before typing `yes`.

### 2.3 Bootstrap & tune CookOS on Stove `[You]` or `[Agent]`
Ubuntu does not know Ghostty's terminal type, so teach it once from The Counter:
```sh
TERMINFO=/Applications/Ghostty.app/Contents/Resources/terminfo infocmp -x xterm-ghostty | ssh stove 'tic -x -'
```

Once `ssh stove` works, run inside Stove:
```sh
mkdir -p ~/Developer ~/School
git clone https://github.com/HeWillCook/cookos.git ~/Developer/cookos
cd ~/Developer/cookos
sudo apt update && grep -vE '^\s*(#|$)' remote/apt-packages.txt | xargs sudo apt install -y
sudo ./remote/stove-tune.sh
./bin/cook setup
export PATH="$HOME/.local/bin:$PATH"
cook doctor
sudo ./remote/stove-tune.sh --check
```

What [stove-tune.sh](stove-tune.sh) configures:
- **File watchers & sockets** (`/etc/sysctl.d/99-cookos-stove.conf`): `fs.inotify.max_user_watches=524288`, `max_user_instances=8192`, `vm.page-cluster=0`, `net.core.somaxconn=1024`.
- **Compressed RAM swap (`zram`)**: half of RAM with `zstd` (`priority 100`) to absorb build/agent spikes without NVMe thrashing.
- **Anti-freeze OOM guard (`earlyoom`)**: kills runaway builds/agents at `<5%` RAM / `<10%` swap while protecting `systemd`, `sshd`, `tailscaled`, `t3`, `tmux`, and Docker.
- **Proxmox & SSD hygiene**: enables `qemu-guest-agent` and weekly `fstrim.timer`.
- **No surprise overnight reboots**: keeps security patches on while disabling `Unattended-Upgrade::Automatic-Reboot`.
- **Systemd linger & Bash check**: enables `loginctl enable-linger` for your user and verifies your login shell is `/bin/bash`. (If you personally want `zsh` when SSHing into `tmux`, add `set -g default-command /usr/bin/zsh` to `~/.tmux.conf` instead of running `chsh`.)

Optional interactive CLI tools on Stove (official installers):
- `gh` (GitHub CLI), `uv` (Python), `starship`, `yazi`, `lazygit`, `neovim`, and Node/pnpm/bun as needed.
- Always keep `~/.local/bin` on `PATH` in `~/.profile` (already ensured by `cook setup`) so non-interactive agent calls and `t3` find every tool.

### 2.4 Install headless T3 Code & link to The Counter `[You]`
Inside Stove (as your non-root user):
```sh
curl -fsSL https://t3.codes/install.sh | sh
sudo "$(command -v t3)" browser setup --base-dir "$HOME/.t3"   # headless Chromium sandbox, libraries, fonts (sudo can't find t3 by name)
t3 service install             # installs & starts the persistent systemd --user service
t3 service status
```
The first `t3 browser setup` may run before T3 has downloaded Chrome, and then installs only fonts. If an agent's first browser use reports missing libraries, run that setup line again.

1. Install and sign into your coding agent CLIs inside `bash -lc` so `t3` finds them on `PATH`: `claude`, `codex`, `gh`, Antigravity (`agy`) and `opencode` (link `~/.opencode/bin/opencode` into `~/.local/bin`).
2. Pair Stove with T3 Code on The Counter:
   ```sh
   t3 up
   # Or headless email pairing:
   # t3 connect --for you@example.com
   ```
3. Pin any service environment overrides (such as extra `PATH` entries or `T3CODE_PORT`) in `~/.t3/service.env`, then run `t3 service restart`.

### 2.5 Docker Engine & firewall on Stove `[You]` or `[Agent]`
1. Install official **Docker Engine** (native x86_64 for GT classes and dev containers) and add yourself to the `docker` group (`sudo usermod -aG docker "$USER"`), then re-run:
   ```sh
   sudo ./remote/stove-tune.sh
   ```
   That writes `/etc/docker/daemon.json` with log rotation (`max-size: 10m`, `max-file: 3`) so containers cannot fill the 200 GB disk.
2. Access Stove web apps or Jupyter notebooks from Zen on The Counter via `http://stove:<port>` over Tailscale.
3. Optional host firewall (`ufw`): allow SSH and dev ports only on `tailscale0` (plus your LAN interface if needed).

### 2.6 Schedule Stove's weekly backup on Proxmox `[You]`
In Proxmox UI (**Datacenter → Backup → Add**):
- Storage: `freezer` | Schedule: **Weekly** (e.g., Sunday `03:00`) | Mode: `Snapshot` | Selection: **only `stove`** (its own job so The Pass tracks it!).
- On the **Retention** tab set **Keep Weekly** to `4` (nightly jobs: also **Keep Daily** `7`), so old backups cannot fill Freezer.
- Click **Run now**, then restore it to a spare VM ID with **Unique** ticked, disconnect its network before starting it, and delete it once it reaches the login prompt.

---

## Phase 3 — Pantry (Syncthing Hub, Archives & Daily Backups) *(30–45 min)*

You can do this right after Phase 2 or on day 2—the house rules are already built for it.

### 3.1 Create the `pantry` VM `[You]`
Same Proxmox hardware pattern as Stove, with Pantry's sizes:
- **RAM:** `4096` MiB | **Disk:** `300` GiB on `local-lvm` (`VirtIO SCSI single`, **Discard**, **SSD emulation**, **IO thread**)
- **QEMU Guest Agent:** Enabled | **Start at boot:** Yes, order **`1`**
- **OS:** Ubuntu 24.04 LTS Server (headless), hostname `pantry`, key-only SSH (`cook_pantry_ed25519`), Tailscale (`sudo tailscale up --hostname=pantry`).
- Install `qemu-guest-agent` and enable `fstrim.timer` (or run `sudo ./remote/stove-tune.sh --user <you>` after cloning CookOS).

### 3.2 Create the Pantry folder layout `[You]` or `[Agent]`
Matches [HOUSE-RULES.md](../HOUSE-RULES.md#the-layout) exactly (`Library` and `Sync` stay separate so a Syncthing deletion never wipes an archive):
```sh
mkdir -p ~/Pantry/Library/School ~/Pantry/Library/Developer ~/Pantry/Library/Media
mkdir -p ~/Pantry/Sync/School ~/Pantry/Sync/Brain-raw
mkdir -p ~/Pantry/Backups/Counter ~/Pantry/Services
```

### 3.3 Wire up `cook pantry` (SMB share over Tailscale) `[You]` + `[Agent]`
1. **`[You]`** Install Samba (`sudo apt install -y samba`) on Pantry, create a Samba password (`sudo smbpasswd -a "$USER"`), and share `~/Pantry/Library` on Tailscale only: `interfaces = 127.0.0.1/8 <pantry tailscale ip>/24` with `bind interfaces only = yes`. Samba skips `tailscale0` by name, and rejects a `/32`. Make `smbd` start after `tailscaled`, then check that port 445 answers on `pantry` and not on its home network address.
2. **`[You]`** On The Counter, mount `smb://pantry/Library` in Finder (it appears at `/Volumes/Library` or `/Volumes/Pantry`), then register it once:
   ```sh
   cook pantry /Volumes/Library
   cook pantry --ssh pantry:Pantry/Library   # Pantry checks its own copies, so they are not fetched back
   cook pantry
   ```
3. **`[Agent]`** Preview archiving what has been waiting in `~/Documents/To Pantry` (never archive without checking first):
   ```sh
   cook store --dry-run ~/Documents/To\ Pantry
   ```

### 3.4 Syncthing & Backups `[You]`
1. **Syncthing:** install Syncthing on Pantry (always-on hub), The Counter, and Stove over Tailscale to sync `~/School/<term>` (and `~/Brain/raw` between Counter & Pantry). Add `code` / `**/code` to Syncthing ignore patterns **on every machine** because Git handles `code/` repos.
2. **Nightly Pantry backup to Freezer:** in Proxmox UI (**Datacenter → Backup → Add**), create a **dedicated nightly job for `pantry` only** → `freezer` (`Snapshot` mode).
3. **Nightly encrypted off-site backup to Cloudflare R2:** [pantry-offsite.sh](pantry-offsite.sh) uses `restic` for `Library/`, `Sync/` and `Backups/`.
   - Turn on R2, create the bucket `cookos-pantry`, and make an **Object Read & Write** token for that bucket only.
   - On Pantry, `sudo apt install -y restic`. In `~/.config/cookos/` (mode `600`) write `offsite.env` with `RESTIC_REPOSITORY=s3:https://<account id>.r2.cloudflarestorage.com/cookos-pantry`, `AWS_DEFAULT_REGION=auto`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `RESTIC_PASSWORD_FILE`, and the password file itself. Keep the password in your password manager and a second place: without it the copy cannot be opened.
   - Copy the script to `~/.local/bin/`, and [cook-offsite.service](cook-offsite.service) and [cook-offsite.timer](cook-offsite.timer) to `~/.config/systemd/user/`. Run `pantry-offsite.sh init` once, then `sudo loginctl enable-linger "$USER"` and `systemctl --user enable --now cook-offsite.timer`.
   - Restore a file to check it: `pantry-offsite.sh restore latest --target /tmp/check --include <path>`. The Pass warns when no night has succeeded for 36 hours. It reads this over `ssh pantry` from The Counter, so that alias must connect without asking for a passphrase.
   - Set Pantry's time zone (`sudo timedatectl set-timezone America/New_York`), or 03:30 means UTC.

---

## Phase 4 — Oven (Public Hosting — When Ready)

Do this only when you are ready to host public sites/apps (`hewillcook.com` via Astro/Hugo + Caddy + Cloudflare Tunnel):
- **RAM:** `4096` MiB | **Disk:** `40` GiB (`VirtIO SCSI single`, **Discard**, **SSD emulation**, **IO thread**), **QEMU Guest Agent** enabled, boot order **`3`**.
- **Strict isolation (enforcing [HOUSE-RULES.md](../HOUSE-RULES.md)):**
  - Enable Proxmox **Datacenter Firewall** and **Oven VM Firewall**; add outbound DROP rules from Oven to your LAN subnet, Tailnet (`100.64.0.0/10`), Stove, Pantry, and Proxmox `:8006`.
  - Do **not** join Oven to your private Tailnet or copy personal files/keys onto it. Oven deploys code only from GitHub.
  - Give Oven its own **weekly Proxmox backup job** → `freezer`.

> **Bonus (Proxmox template):** Once you have a clean Ubuntu 24.04 LTS VM configured, convert a spare copy into a Proxmox **Template** so throwaway lab VMs—or testing `t3os` if it ships publicly later—clone in under a minute.

---

## Phase 5 — Verification & Resilience Tests *(before classes start Jan 11)*

Use synthetic data only until every check passes:

- [ ] **`[You]` Lid close / sleep:** start a loop in `tmux` on Stove, close The Counter's lid for a few minutes, wake it, run `ssh stove`, and confirm the `tmux` session is still running.
- [ ] **`[You]` Hotspot switch:** switch The Counter from Wi-Fi to your phone hotspot, reconnect over Tailscale, and reattach cleanly.
- [ ] **`[Agent]` T3 remote link + browser:** run a small synthetic task on Stove from T3 Code on The Counter (pointing the agent at [sous/COOKOS.md](../sous/COOKOS.md)) and verify headless browser capture works.
- [ ] **`[You]` Clean reboot recovery:** click **Reboot** on Stove in Proxmox UI (confirms QEMU Guest Agent works), wait ~30s, and confirm Tailscale + `t3 service` come back automatically without SSHing in.
- [ ] **`[Agent]` The Pass & status:** run `cook status` on both Counter and Stove, open `cook pass` on The Counter, and confirm **Kitchen** shows every VM, storage pool, and individual backup timestamp.
- [ ] **`[You]` Restore test:** run one manual Proxmox backup to **Freezer** and confirm a file/VM restores cleanly—per House Rules, a backup counts only after a restore succeeds.

From The Counter, `cook dev` (or **Cook: Stove** in Raycast) then opens a project session on Stove.

---

## Later — Give the Kitchen its graphics memory back
The built-in graphics reserves 4 GB (`journalctl -k | grep -i vram` in the Kitchen console), which a headless Proxmox host does not use. Lowering it gives the VMs about 3.5 GB more, and matters before t3os.
- Shut the Kitchen down from Proxmox, then in the BIOS set **UMA Frame Buffer Size** to `512M` (usually under **Advanced**). Needs a monitor and keyboard.
- Raise it again if a VM is ever given the graphics chip.

## Later — Make it safer to rely on
In this order:
- [ ] **`[You]` Recovery without the Kitchen:** the restic password is in the password manager and one other place, and the R2 bucket can be reached from another machine.
- [ ] **`[Agent]` Disk health:** The Pass warns when Freezer or the internal drive reports trouble. Proxmox has the readings.
- [ ] **`[Agent]` Limit what Stove reaches:** Tailscale rules so agents there cannot reach Proxmox or other machines they do not need. Do this before t3os.
- [ ] **`[Agent]` Restore test every month:** Pantry restores a few files from the off-site copy, and The Pass warns if that fails.
- [ ] **`[Agent]` `cook update`:** pull CookOS on every machine and rebuild The Pass in one command.

## Later — Try t3os in its own VM

Only after every Phase 5 check passes. [t3os](https://github.com/pingdotgg/t3os) is an early alpha (0.0.4 on 2026-12-25) that gives agents full control, so try it beside Stove, not in place of it.
- Follow its "Try it in a virtual machine" steps: **8 GB** RAM, 4 cores, **64 GB** or more, bridged network (`vmbr0`). Never run its USB installer on the Beelink itself, which erases the disk.
- Use synthetic projects only, and keep the Kitchen key and personal files off it.
- With Oven running too, there may not be 8 GB free. Check before starting it.

## Later — Configure the agent environment

Global instructions, skills, memory and MCP servers will likely change with the new system. Stove starts with a copy of The Counter's skills and instructions from 2026-12-25, minus Mac-only lines. Nothing keeps the two in sync.
- Decide what each machine's instructions should say (GPU jobs, Cloudflare, subagents, council).
- Pick one home for skills that every machine installs from, and commit the ones that exist only on The Counter.
- Set up MCP servers and connectors on Stove.
