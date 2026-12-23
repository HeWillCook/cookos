# Friday Bring-Up: The Kitchen and Stove

Checklist for connecting **The Counter** (MacBook) to **The Kitchen** (Beelink Proxmox host) and **Stove** (Ubuntu dev VM) over Tailscale. Keep real addresses, usernames, and private keys off Git.

## 1. Local prep on The Counter (already done)

- Dedicated Ed25519 keys in `~/.ssh/`:
  - `cook_stove_ed25519` — Stove daily dev (passphrase saved in macOS Keychain)
  - `cook_kitchen_ed25519` — Kitchen Proxmox admin (manual passphrase, not in Keychain)
- Local config slot at `~/.ssh/config.d/cookos.conf` (included from `~/.ssh/config`).

## 2. On The Kitchen (Proxmox)

1. Install Proxmox VE on the Beelink and confirm local console access.
2. Add the contents of `~/.ssh/cook_kitchen_ed25519.pub` to the Proxmox admin user's `~/.ssh/authorized_keys`.
3. Install Tailscale on Proxmox (or access via subnet/tailnet) and note its Tailscale name/IP.
4. Record Proxmox's SSH host key fingerprint from the local console:
   ```sh
   ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
   ```

## 3. Create Stove (Ubuntu dev guest)

1. Provision an Ubuntu LTS VM in Proxmox (named `stove`) with 16 GB of memory, a 200 GB disk and a non-root user. [HOUSE-RULES.md](../HOUSE-RULES.md#the-machines) has the sizes for every VM.
2. Add the contents of `~/.ssh/cook_stove_ed25519.pub` to `~/.ssh/authorized_keys` for that user and disable SSH password authentication once key login works.
3. Install Tailscale inside Stove (`tailscale up`) and note its Tailscale name/IP.
4. Record Stove's SSH host key fingerprint from the VM console:
   ```sh
   ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
   ```

## 4. Connect from The Counter

1. Uncomment and fill in the `Host stove` and `Host kitchen` blocks in `~/.ssh/config.d/cookos.conf` (not in this repo).
2. Test `ssh stove` directly in a fresh Ghostty tab (outside local tmux). Verify the prompted fingerprint matches step 3.4 before typing `yes`.
3. Test `ssh kitchen` separately and confirm it prompts for your Kitchen passphrase.

## 5. Show the Kitchen in The Pass

On The Counter, run `cook pass kitchen` and follow it. It prints what to run on the Kitchen's console to make a token that can look but not change anything.

## 6. Bootstrap CookOS on Stove

```sh
git clone https://github.com/HeWillCook/cookos.git ~/Developer/cookos
cd ~/Developer/cookos
sudo apt update && grep -vE '^\s*(#|$)' remote/apt-packages.txt | xargs sudo apt install -y
./bin/cook setup
export PATH="$HOME/.local/bin:$PATH"
cook doctor
```

## 7. School, Docker, and visual GUIs on Stove (optional right after base bring-up)

- **Docker Engine (native x86_64 for GT classes):** install Docker Engine on Stove and add your user to the `docker` group. Access running web apps or Jupyter notebooks from Zen on your MacBook via `http://stove:<port>` over Tailscale.
- **Syncthing (offline-first school files):** install Syncthing on The Counter, Stove and Pantry over Tailscale to mirror `~/School` while keeping full offline copies on your MacBook. Pantry is the always-on hub. Ignore every `code/` folder on each machine, because Git handles those.
- **The Pass web GUIs (in Zen on Workspace 2):**
  - **Proxmox Web UI** (`https://kitchen:8006`) for VM snapshots before risky agent experiments.
  - **Beszel** for lightweight CPU/RAM/disk/container graphs across Kitchen + Stove.
  - **Homepage** as a single Precision Forge start page linking Proxmox, Beszel, Stove services, and Pantry.

## 8. Resilience tests (before school Jan 11)

Use synthetic data only until all three checks pass:
- **Lid close / sleep:** start a long-running task inside tmux on Stove, close the MacBook lid for a few minutes, wake it, reconnect with `ssh stove`, and confirm the tmux session is still running.
- **Hotspot switch:** switch the MacBook from Wi-Fi to your phone hotspot, reconnect over Tailscale, and reattach cleanly.
- **T3 remote link:** connect T3 Code to Stove over SSH and run a small synthetic test task (pointing agents at [sous/COOKOS.md](../sous/COOKOS.md)).

Only after `ssh stove` is verified, add `cook dev` as a shortcut in [bin/cook](../bin/cook) and a `Cook: Stove` script in [counter/raycast](../counter/raycast).
