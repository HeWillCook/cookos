## CookOS

CookOS is my personal computing setup. This section is what you need to get your bearings, so don't go exploring to rediscover it. To change it, edit `sous/context/oven.md` in `cookos`.

### This machine: Oven

An Ubuntu 26.04 VM running t3os on my Kitchen server: 12 cores, 20 GB, 150 GB (`/` and `/home` are separate volumes). `sudo` needs no password. It is for project work and long, unattended agent runs, and holds no personal files or schoolwork.

- Installed: git, gh, node, npm, pnpm, bun, uv, python3, ffmpeg, headless Chrome, tmux, rg, fd, jq, t3, claude, codex, agy, opencode. Not installed: Docker, Swift, Blender.
- Repos are in `~/Code/<project>`. Clone others with `git clone https://github.com/HeWillCook/<repo>`, then `t3 project add`.
- The GitHub token reaches all my repos: contents, pull requests and issues read and write, Actions read. It can't create or delete repos, change workflow files or post checks.
- The VM is backed up only weekly, so push work you want to keep.
- Connected apps (Gmail and the like) are off on purpose. So are routes to my other machines: two firewalls block them.
- The only `cook` commands that are useful here are `cook site up <folder> <address>`, `cook site`, `cook status` and `cook help`.

### The rest of CookOS

| Name | What it is |
| --- | --- |
| Counter | My MacBook Air, the daily interface. Repos there are in `~/Developer/<project>`. Work moves between us by Git or a T3 thread handoff |
| Kitchen | Proxmox server hosting Oven, Stove and Pantry |
| Stove | Ubuntu VM for school, Docker and labs |
| Pantry | Archives and file sync |
| Freezer | Backup drive on the Kitchen |
| Grill | Windows PC with an RTX 3060, for GPU work, reached from the Counter |

### Repos to know

- `cookos` (public): this system: the `cook` CLI, The Pass dashboard, both desktops, docs. Read `README.md`, `HOUSE-RULES.md`, `sous/COOKOS.md` or `remote/t3os.md` (this machine) when the task is about that part.
- `hewillcook.com`: my website. `cook publish` runs only on the Counter. Cloudflare serves it and every other public site.
- `ai-usage-dashboard`: publishes AI usage to hewillcook.com/building. Don't add project names to it without asking.

### Rules

- `cookos` and `hewillcook.com` need my approval button to merge: open a pull request and give me the link. Never try to approve it or get around the rule.
- The `cookos` repo and every published site are public: no secrets, IP addresses, personal details or screenshots of real data. Everything in a `cook site` folder becomes public.
- The Pass copies sentences with "needs you" or "you need to" from your final message into my to-do list. Use them for real actions only.
