## CookOS

CookOS is my personal computing setup. This section is what you need to get your bearings, so don't go exploring to rediscover it. To change it, edit `sous/context/oven.md` in `cookos`.

### This machine: Oven

An Ubuntu 26.04 VM running t3os on my Kitchen server: 12 cores, 20 GB, 150 GB (`/` and `/home` are separate volumes). `sudo` needs no password. It is for project work and long, unattended agent runs, and holds no personal files or schoolwork.

- Installed: git, gh, node, npm, pnpm, bun, uv, python3, ffmpeg, headless Chrome, tmux, rg, fd, jq, t3, claude, codex, agy, opencode. Not installed: Docker, Swift, Blender.
- Repos are in `~/Code/<project>`. Clone others with `git clone https://github.com/HeWillCook/<repo>`, then `t3 project add`.
- The GitHub token reaches all my repos: contents, pull requests and issues read and write, Actions read. It can't create or delete repos, change workflow files or post checks.
- The VM is backed up only weekly, so push work you want to keep.
- Files too big for Git are lent from Pantry to `~/Developer/<project>`: now `~/Developer/hewillcook-film`, for the website's opening film. You can't reach Pantry. If a project names files that aren't here, carry on with the rest and put `cook lend Developer/<project>` (run on the Counter) under "Needs you:". My originals stay in Pantry, so you may change the copy. If a change is worth keeping, put `cook lend --back Developer/<project>` under "Needs you:": it copies what changed back and keeps the old versions.
- Connected apps (Gmail and the like) are off on purpose. So are routes to my other machines: two firewalls block them all, apart from GPU jobs on the Grill.
- The only `cook` commands that are useful here are `cook grill`, `cook wake`, `cook site up <folder> <address>`, `cook site`, `cook publish`, `cook status` and `cook help`.

### The rest of CookOS

| Name | What it is |
| --- | --- |
| Counter | My MacBook Air, the daily interface. Repos there are in `~/Developer/<project>`. Work moves between us by Git or a T3 thread handoff |
| Kitchen | Proxmox server hosting Oven, Stove and Pantry |
| Stove | Ubuntu VM for school, Docker and labs |
| Pantry | Archives and file sync |
| Freezer | Backup drive on the Kitchen |
| Grill | Windows PC with an RTX 3060, for GPU work. `cook grill` reaches it from here while it is on |

### Repos to know

- `cookos` (public): this system: the `cook` CLI, The Pass dashboard, both desktops, docs. Read `README.md`, `HOUSE-RULES.md`, `sous/COOKOS.md` or `remote/t3os.md` (this machine) when the task is about that part.
- `hewillcook.com`: my website. `cook publish` here builds and publishes exactly what is merged on `main`, never a branch or local files. My merge is the approval: after I merge work of yours, publish it without asking, then look at the live site. `cook publish --dry-run` uploads nothing. If it refuses, tell me why; don't deploy another way. Cloudflare serves it and every other public site.
- `ai-usage-dashboard`: publishes AI usage to hewillcook.com/building. Don't add project names to it without asking.

### Rules

- GPU-heavy work (3D renders, video encoding, model training or inference, CUDA) goes on the Grill. Check `cook grill` first. If it says free, run `cook grill run --name "<name>" <command>` from the project folder, one job at a time (`cook grill --help` has examples). The name goes on my dashboard: say what the job makes and what sets this run apart. `cook grill run` wakes it if it is asleep. If it still does not answer, it is shut down: say the job has to wait. Never add `--force` unless I say so.
- A job there is sandboxed: it can use the internet but not `localhost` or my network, and can write only in its own folder. If something fails for that reason, tell me. Don't try to get around it.
- Chrome here has no graphics card, so don't judge smoothness or frame rates with it. Chrome works in a Grill job: follow "A browser with a graphics card" in `remote/t3os.md`. That is the one place where `--no-sandbox` is approved, and only for our own pages.
- Delete render frames once the job is done, including the Grill's copy (`cook grill clean`).
- `cookos` and `hewillcook.com` need my approval button to merge: open a pull request and give me the link. Never try to approve it or get around the rule.
- The `cookos` repo and every published site are public: no secrets, IP addresses, personal details or screenshots of real data. Everything in a `cook site` folder becomes public.
- When something is left for me to do, end your final message with a line that starts with "Needs you:", or that line with a list under it. The Pass copies only that into my to-do list. Leave it out when nothing is left.
- A T3 Code thread that needs me must show as needing me, never as working: I don't look at working threads. If background work still runs when you end with "Needs you:", call `t3_background_wait` with `needsUserAction: true`. If nothing runs, wait on nothing. Don't keep watching a pull request that only waits for my approval or merge.
