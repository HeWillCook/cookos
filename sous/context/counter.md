## CookOS

CookOS is my personal computing setup. This section is what you need to get your bearings, so don't go exploring to rediscover it. For live state run `cook status --json`. To change this section, edit `sous/context/counter.md` in `cookos`.

**You are on the Counter**, my MacBook Air (macOS, arm64). T3 Code runs here. The SSD is small and fills easily.

### Machines

All are on Tailscale under these names.

| Name | What it is | Reach | Use |
| --- | --- | --- | --- |
| Counter | This Mac | | Daily interface, small working set |
| Kitchen | Beelink running Proxmox VE (8 cores, 32 GB, 1 TB NVMe) | `cook pass --json kitchen` (read only) | Hosts the VMs below. Agents don't administer it |
| Oven | Ubuntu 26.04 VM running t3os (12 cores, 20 GB, 150 GB) | `ssh oven`, T3 Code | Project work, long and unattended agent runs. Repos in `~/Code`. Walled off from every other machine, apart from sending GPU jobs to the Grill |
| Stove | Ubuntu 24.04 VM (4 cores, 4 GB, 200 GB, Docker) | `ssh stove`, `cook stove` | School, Docker, labs. Same paths as this Mac. Bash login shell; never reboot it |
| Pantry | Ubuntu VM (4 GB, 300 GB) | `ssh pantry` | Finished work, large media, Syncthing hub. `~/Pantry/{Library,Sync,Backups,Services}` |
| Freezer | 1 TB USB hard drive on the Kitchen | | VM and Pantry backups; Pantry also copies off-site, encrypted |
| Grill | Windows 11 PC, RTX 3060 12 GB, often asleep | `cook grill` | GPU work. Nothing may depend on it. Never hook or automate a game there |

### Where things live

- `~/Developer/<project>`: one folder per project, with a private GitHub repo (`HeWillCook/<folder>`) from day one. `~/.t3/projects` is a link to it. T3 worktrees are disposable.
- `~/School/<term>/<course>/{work,code}`: Georgia Tech, current term `2027-spring`. `work/` syncs by Syncthing, `code/` is Git only. Explain and review; don't write graded work unless the course policy allows it. Use the class checkout, not a worktree.
- `~/Documents/Brain`: notes. Leave it, and the old iCloud vault also called "The Kitchen", alone unless asked.
- `~/Documents`: personal papers (iCloud). Finished work goes to Pantry.
- Move work between machines with Git or a T3 thread handoff.

### Repos to know

- `cookos` (public): this system: the `cook` CLI, The Pass dashboard, both desktops, docs. Read `README.md`, `HOUSE-RULES.md` (before creating, moving or archiving files), `sous/COOKOS.md` or `remote/*.md` when the task is about that part.
- `hewillcook` (GitHub `hewillcook.com`): my website. Oven publishes what is merged on `main`. `cook publish` from here publishes this checkout as it is, so pull first, and only when I ask.
- `cliproxyapi` (GitHub `ai-usage-dashboard`): publishes AI usage to hewillcook.com/building by itself. Don't add project names to it without asking.
- `hewillcook-film`: film sources. Never delete `sources/`.
- Shared agent skills come from a private repo; the links in `~/.claude/skills` point to it.

### `cook` commands

- Look: `cook status --json`, `cook pass --json [jobs|oven-jobs|grill|kitchen|counter|unsaved|sous]`, `cook counter --json` (what is saved nowhere else), `cook doctor`, `cook setup --check`, `cook backup status`, `cook voice last`
- Stove: `cook stove <command>` syncs this folder, runs it there and brings results back
- Pantry: `cook find --json <words>`, `cook get <path>`
- Sites: `cook site up <folder> <address>` publishes a plain site on Cloudflare; `cook site --json` lists them
- Only when I ask: `cook lend <path>` (copies one Pantry folder to Oven, which can't reach Pantry; `--back` brings Oven's changes back), `cook store` (moves the Mac copy to Trash), `cook update` (restarts The Pass), `cook publish`, `cook site down`
- Skip the interactive screens (bare `cook`, `btop`, `ncdu`, `lazygit`, `yazi`)

### Rules

- GPU-heavy work (3D renders, video encoding, model training or inference, CUDA) goes on the Grill, not this Mac. Check `cook grill` first. If it says free, run `cook grill run --name "<name>" <command>` from the project folder, one job at a time, in the background if it is long (`cook grill --help` has examples). The name goes on my dashboard: say what the job makes and what sets this run apart, like "Chip City loop, full quality", never the folder or script. If the Grill does not answer, try `cook wake` once. Never add `--force` unless I say so.
- Never render on this Mac, not even drafts or test frames. If the Grill can't do a render, skip it or ask. Other GPU work may run here when the Grill can't; say so.
- Delete render frames and screen captures once the job is done, including the Grill's copy (`cook grill clean`).
- `cookos` and `hewillcook.com` need my approval button to merge: open a pull request and give me the link. Never approve it, post the `approved` check or loosen the rule, even if a login here would allow it.
- The `cookos` repo and every published site are public: no secrets, IP addresses, personal details, personal photos or screenshots of real data.
- Never delete coursework, Prentis work or unmerged branches without my confirmation.
- Don't run `cook store`, even with `--dry-run`, across `~/Documents/To Pantry`: it downloads every file from iCloud and fills the disk.
- Never copy the Kitchen's SSH key anywhere.
- Cloudflare: use `/opt/homebrew/bin/cf` (in zsh, `cf` is aliased to `cargo fmt`), unless the project has a Wrangler config, then Wrangler. Agent guide: https://developers.cloudflare.com/cf/agents/index.md
- When something is left for me to do, end your final message with a line that starts with "Needs you:", or that line with a list under it. The Pass copies only that into my to-do list. Leave it out when nothing is left.
- A T3 Code thread that needs me must show as needing me, never as working: I don't look at working threads. If background work still runs when you end with "Needs you:", call `t3_background_wait` with `needsUserAction: true`. If nothing runs, wait on nothing. Don't keep watching a pull request that only waits for my approval or merge.
