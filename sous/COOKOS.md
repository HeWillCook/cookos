# Sous — Agent Guide to CookOS

Short operating manual for AI coding agents (**Sous**) working in Will Cook's CookOS environment. Keep this accurate as machines come online, along with the shorter texts in [context](context) that agents on each machine load in every project.

Read [HOUSE-RULES.md](../HOUSE-RULES.md) before creating, moving or archiving files. It decides where everything lives. When bringing up or troubleshooting **The Kitchen**, **Stove**, **Pantry**, or **Freezer**, follow [remote/stove-setup.md](../remote/stove-setup.md) and [remote/stove-tune.sh](../remote/stove-tune.sh).

## Machine map

| Name | Role | Architecture | What belongs here |
| --- | --- | --- | --- |
| **The Counter** | MacBook Air (daily UI) | macOS arm64 | T3 Code, Zen, Ghostty, native Mac apps (Prentis), offline coursework |
| **The Kitchen** | Beelink Proxmox VE host | Linux x86_64 | Hypervisor only. Separate admin key (`cook_kitchen_ed25519`). Agents do **not** administer Proxmox directly. |
| **Oven** | Main agent VM, running t3os | Linux x86_64 | Project work: builds, heavy agent worktrees, overnight runs. Repos live in `~/Code`. No personal files, and it cannot reach the other machines, except to send GPU jobs to the Grill. See [remote/t3os.md](../remote/t3os.md) |
| **Stove** | The user's hands-on Linux machine | Linux x86_64 | School (such as xv6), Docker, databases and labs. Same paths as The Counter, and `~/School` syncs through Pantry. 4 GB of memory, so keep project work and overnight runs on Oven |
| **Pantry** | Private storage | Linux x86_64 | Archives, large media, private services, and the always-on Syncthing hub for `~/School` |
| **Freezer** | Backups | Proxmox / off-box | Backups of Pantry and the VMs on a separate 1 TB SSD, plus an encrypted off-site copy |
| **The Grill** | Gaming PC with the same desktop as The Counter, only sometimes on | Windows 11 x86_64, NVIDIA RTX 3060 (12 GB) | Zen, Windows Terminal, games, GPU experiments and Windows testing. Code lives in `~/projects`. Run `cook` from PowerShell 7. Nothing here may hook, inject into or automate a game. Never the only copy of anything, and nothing may depend on it being on |

Unrelated projects/vaults: **Brain** and the old iCloud vault named **The Kitchen** are separate — leave them untouched unless explicitly asked.

## Folder conventions

Mirror the same paths on both The Counter and Stove:

- `~/Developer/<project>` — active code checkouts (including `~/Developer/cookos`)
- `~/School/<term>/<course>` — `work/` for assignments (synced via Syncthing once Pantry is online) and `code/` for class repos (Git only). Slides, readings and notes belong in Brain.
- `~/.ssh/config.d/` — local-only SSH host configs (never commit to Git)

## Non-interactive CLI contract for agents

Prefer non-blocking `cook` commands instead of interactive TUIs (`ncdu`, `btop`, `lazygit`, `yazi`):

- `cook status --json` — host, OS/arch, uptime, load, disk free/percent, memory, Tailscale peers, and active tmux sessions. A peer with `sometimes_on: true` is allowed to be offline
- `cook stove <command>` — sync the current local folder to Stove via `rsync`, run `<command>` there, and bring newly created or modified files back (`cook stove` with no command opens an interactive Stove session)
- `cook wake [name]` — wake a sometimes-on machine from the same network. Exits 1 if it does not answer within about a minute
- `cook grill run --name "<name>" <command>` — run GPU work from the current folder on the Grill and bring the results back (auto-wakes the Grill if asleep and registered in `~/.config/cookos/sometimes`). See [Naming jobs](#naming-jobs). Check `cook grill` first. Use `--wait` when asked to wait for a busy Grill. Never add `--force` unless the user says so, because a game may be running. Each run still needs a reservation. On the Grill itself, run the command directly
- `cook pass --json [part]` — what The Pass shows: `jobs` (progress, time left and result of recent Grill jobs), `grill`, `kitchen` (Proxmox VMs), `counter`, `unsaved` or `sous`. Never run `cook pass stop` on a job you did not start
- `cook update` — pull CookOS on every machine and rebuild The Pass. Run it only when the user asks, because it restarts The Pass
- `cook doctor` — verify core tool availability (`git`, `ssh`, `tmux`, `tailscale`, and `t3` except on Stove)
- `cook setup --check` — verify all CookOS config symlinks and includes without modifying files
- `cook counter --json` — what is on this machine, with `safe: false` for anything not saved elsewhere
- `cook find --json <words>` and `cook get <path>` — search Pantry, then copy one path here
- `cook lend <path>` — copy one thing from Pantry's `Developer` or `Media` to Oven, which cannot reach Pantry. `cook lend --back <path>` brings what changed there back into Pantry and keeps the old versions (`--dry-run` lists it). Run either only when the user asks. See [Files from Pantry](../remote/t3os.md#files-from-pantry)
- `cook store --dry-run <path>` — preview archiving. Never run `cook store` without `--dry-run` unless the user asked for that item to be put away
- `cook backup status` — when The Counter was last copied to Pantry. `cook backup` copies it now
- `cook clean --dry-run [--json]` — preview what goes: finished worktrees after 3 idle days, unfinished ones after 14 (work saved to `refs/archive/`, ignored files to `~/Developer/.kept`), dependencies in idle repos, package caches. `cook clean on` runs it weekly
- `cook site up <folder> <address>` — put a site online. See [Putting a site online](#putting-a-site-online). `cook site --json` lists what is up
- `cook voice last` — print the absolute path of the most recent recorded voice note in `~/Documents/Voice2File`

## Hygiene and safety rules

1. **Clean up merged worktrees.** When finishing a branch in a Git worktree, remove redundant clean worktrees after merge so SSD space does not silently balloon.
2. **Projects go on Oven, school goes on Stove.** Heavy project builds and long agent runs belong on Oven. Class containers and x86_64 class toolchains belong on Stove. Either is better than filling The Counter's 256 GB SSD.
3. **Keep Stove Bash-first and headless.** Never `chsh` Stove's login shell away from `/bin/bash`, and never install a full desktop environment on Stove. Put `PATH` updates in `~/.profile` / `~/.bashrc`, not only `~/.zshrc`.
4. **Watch Stove's 200 GB disk and 4 GB of memory.** Remove stopped containers and prune stale Docker build caches rather than letting `/var/lib/docker` grow unchecked, and never reboot Stove or run unattended system upgrades that could interrupt active sessions or containers.
5. **GPU work goes on the Grill by default.** From The Counter or Oven, send renders, video encoding, model training and inference there with `cook grill run --name "<name>"`. If it does not answer, try `cook wake` once. Never render on The Counter, not even a test frame: skip the render or ask. Other GPU work may run there when the Grill is off, busy or cannot do it, if you say so. Oven has no GPU, so there, say that the job has to wait.
6. **Never commit secrets or machine-specific addresses.** No API keys, SSH private keys, Tailscale IPs, or personal usernames inside `HeWillCook/cookos`.
7. **Preserve least privilege.** Day-to-day dev uses `cook_stove_ed25519`. Never copy or request `cook_kitchen_ed25519` onto Stove.
8. **Keep school and Prentis safe.** Never delete coursework files, Prentis work, or unmerged branches without explicit confirmation.

## Putting a site online

When the user asks for a site at an address, that is permission to publish that folder there. No repo, server or DNS work is needed.

1. Build the site if it has a build step. The folder to publish is the one with the finished `index.html`.
2. Run `cook site up <folder> <address>`, such as `cook site up dist party.hewillcook.com`. Add `--spa` if the app does its own routing. Run the same command again to update it.
3. Open the address and look at it, then give the user the link. A new address can take a few minutes.

- **No address given?** Use a short name under `hewillcook.com`, and say which one you picked.
- **It says the address is in use:** pick another one or ask. Never remove a DNS record or a Worker to make room.
- **Everything in the folder becomes public.** Never publish personal details about the user or their family unless they are encrypted, as the `family-tree` repo does. There is no password option for other sites.
- **It only does plain files.** If the site needs to save data or run code, say so before building it.
- **Oven has a limited Cloudflare key** that only `cook site` and `cook publish` use. Do not read it, use it for anything else, or sign in to Cloudflare there.
- **On a machine that is not signed in,** finish and check the site, push it, and give the user the exact command to run on The Counter.
- Run `cook site down <address>` only when the user asked for that site to come down. `hewillcook.com` itself goes up with `cook publish`, never with this. On Oven that publishes what is merged on `main`, and nothing else.

## Naming jobs

The Pass, its notifications and the menu bar show the name, usually to someone who has not seen the chat it came from. `cook grill run` refuses a job from an agent without a good one.

- Say **what it makes**, then **what sets this run apart**: `Chip City loop, full quality`. The program and the machine are already shown.
- Use 2 to 8 words, at most 48 characters, in sentence case.
- Never use the folder, the script, the command, a job number or a date. `machine`, `full.bat` and `render v2 final` say nothing.
- Say when it is only a test: `Chip City loop, 3 test frames`.
- Give the same job the same name each time.

| Instead of | Write |
| --- | --- |
| `machine` | `Egg in a pan loop, 180 frames` |
| `t1.bat` | `Egg in a pan loop, 1 test frame` |
| `promo` | `Portfolio promo, video export` |
| `train` | `Train tiny-chef, 2,000 steps` |
