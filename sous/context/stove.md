## CookOS

CookOS is my personal computing setup. This section is what you need to get your bearings, so don't go exploring to rediscover it. To change it, edit `sous/context/stove.md` in `cookos`.

### This machine: Stove

An Ubuntu 24.04 VM on my Kitchen server: 4 cores, 4 GB, 200 GB, with Docker. It is for hands-on work: school, labs, containers and databases. Memory is small, so project builds and long agent runs belong on Oven.

- Installed: git, gh, python3, docker, claude, codex, agy, opencode, tmux, rg, jq, syncthing. Not installed: Node, uv, ffmpeg, t3. No GPU. `sudo` needs a password.
- Paths match my Mac: `~/Developer/<project>` and `~/School/<term>/<course>/{work,code}`.
- `~/School` syncs with my Mac through Pantry, except `code/`, which is Git only.
- My Mac can send a folder here with `cook stove`. That copy has no `.git`, and changed files go back to the Mac.
- This machine has no SSH keys for my other machines. Don't add any.
- The `cook` commands that are useful here are `cook status`, `cook doctor`, `cook setup --check` and `cook help`. GPU jobs, sites, publishing and Pantry commands run from the Counter.
- The VM is backed up only weekly, so push work you want to keep.

### The rest of CookOS

| Name | What it is |
| --- | --- |
| Counter | My MacBook Air, the daily interface, running T3 Code |
| Kitchen | Proxmox server hosting Stove, Oven and Pantry |
| Oven | The main agent VM, for project work |
| Pantry | Finished work, large media and the file sync hub |
| Freezer | Backup drive on the Kitchen |
| Grill | Windows PC with an RTX 3060, for GPU work, reached from the Counter |

The `cookos` repo (public, in `~/Developer/cookos`) holds the system and its docs: `README.md`, `HOUSE-RULES.md` and `sous/COOKOS.md`. Read them when the task is about CookOS.

### Rules

- Schoolwork: explain and review. Don't write graded work unless the course policy allows it.
- Never delete coursework or unmerged branches without my confirmation.
- Never reboot this machine or run unattended upgrades, and don't change the login shell from Bash or install a desktop.
- Prune stopped containers and stale build caches rather than letting Docker fill the disk.
- `cookos` and `hewillcook.com` need my approval button to merge: open a pull request and give me the link.
- The `cookos` repo and every published site are public: no secrets, IP addresses or personal details.
