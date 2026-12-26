# CookOS

Will Cook’s personal computing setup. Start on one Mac, add remote machines as they come online.

## First five minutes

Run `./bin/cook doctor` from this checkout. It prints the paths to Git, SSH, tmux, Tailscale and T3. These are the tools we expect on the Mac. On Stove, which does not run T3 Code, it skips T3. Only a POSIX shell and standard system utilities are needed to run the check.

Open [bin/cook](bin/cook) alongside the output. Read from the bottom up.

1. The shell passes the first word after `cook` as `$1`. The `case` block chooses a function. With no argument you get help.
2. `doctor` loops over the tools. For each one, `command -v` asks the shell where it would find it. No login or network connection is attempted.
3. Run `echo $?` immediately afterward. A zero means every tool was found, one means something was missing, and two means the command was used incorrectly.

## Install on a new Mac

Clone this repo, then run the following from the checkout after reviewing the script. The link command will fail if the name is taken.

```sh
mkdir -p "$HOME/.local/bin"
ln -s "$PWD/bin/cook" "$HOME/.local/bin/cook"
command -v cook
cook doctor
```

Your shell must include `$HOME/.local/bin` in PATH. The link points at this checkout, so edits take effect immediately. Moving the folder breaks the link. Inspect it with `ls -l ~/.local/bin/cook`. To uninstall, confirm the target and run `unlink ~/.local/bin/cook`. The checkout stays intact.

## Updating

`cook update` pulls CookOS on this Mac, links new settings, and rebuilds The Pass and the Workspace Bar if they changed. Then it pulls the checkouts on Stove, Oven and Pantry over SSH, and says what happened on each. On the Mac, Stove and Oven it also rewrites the CookOS section of the [agent instructions](#what-agents-are-told). `cook update --here` does only this machine.

- **Merging a CookOS pull request in The Pass runs it for you.** The Pass restarts itself if it changed. What went wrong is under "Worth a look", and the log is `~/Library/Logs/cook-update.log`. After a merge on GitHub, run it yourself.
- It only moves `main` forward. A checkout on another branch, or with changes in the way, is left alone and named.
- A machine that is off is skipped.
- A setting that differs from CookOS is named, never replaced. The CookOS section of the agent instructions is the exception.
- The Grill updates itself: run `cook update` there. It restarts CookOS if it was running.
- It does not touch Pantry's own copy of [pantry-offsite.sh](remote/pantry-offsite.sh), t3os itself, or any other software.

## Which machine does what?

| Name | Role | State |
| --- | --- | --- |
| The Counter | MacBook, daily interface | Active |
| The Kitchen | Beelink Proxmox VE host (32 GB RAM, 1 TB NVMe) | Active — see [remote/stove-setup.md](remote/stove-setup.md) |
| Oven | Main agent VM, running t3os, for projects (16 GB, 150 GB) | Active, see [remote/t3os.md](remote/t3os.md) |
| Stove | Headless Ubuntu 24.04 LTS VM for school, Docker and other hands-on work (4 GB, 200 GB) | Active |
| Pantry | Private storage, Syncthing hub & archives VM (4 GB, 300 GB) | Active |
| Freezer | Separate 1 TB backup drive attached to The Kitchen | Active |
| The Grill | Windows gaming PC with an NVIDIA GPU and two screens, only sometimes on | Active — see [The Grill](#the-grill) |

[HOUSE-RULES.md](HOUSE-RULES.md) explains where projects, schoolwork, notes and archives live, and how they sync and get backed up. [remote/stove-setup.md](remote/stove-setup.md) is the step-by-step bring-up runbook for The Kitchen, Stove, Pantry and Freezer.

These names describe roles. We have not renamed any computer. Brain stays independent. The existing vault named The Kitchen is unrelated.

## Working on Stove

From inside any project folder on your Mac, run **`cook stove`** (or press **`Option + S`** inside tmux) to rsync your current working files to Stove (skipping `.git` and OS-specific dependencies like `node_modules`/`.venv`/`target` so Stove's Linux deps stay intact) and open a clean, non-nested Ghostty window attached to Stove's tmux session for that folder.

To run a single command on Stove without leaving your Mac terminal, run **`cook stove <command>`** (such as `cook stove pytest` or `cook stove make test`) — it syncs your current files, streams live output from Stove, and brings any newly created or modified files right back. Run **`cook stove pull`** if you created files in an interactive Stove session and want them back locally.

`cook dev` remains available to jump straight into a project already on Stove by name. The tmux session stays on Stove when the Mac sleeps or changes networks. Keep usernames, addresses and identity files in local SSH configuration. Give host administration a separate login. A development checkout should never require a host admin key.

Keep shared scripts and reviewed templates here. Leave credentials, live dotfiles, private notes, backups and application source in their own locations. The ignore file only catches some mistakes. Review staged changes before pushing. GitHub stores committed versions. `cook update` brings every machine's checkout up to date. See [Updating](#updating).

## The Counter workspaces

Run `cook start` on this Mac to start or reload both AeroSpace ([the CookOS configuration](counter/aerospace.toml)) and the Workspace Bar together (or run `cook workspaces` and `cook bar` separately). Launching AeroSpace directly can load the old home configuration and intercept ordinary Command shortcuts. Login startup stays off. Quit from the AeroSpace menu to stop managing windows.

The launcher expects one extracted AeroSpace release under `local/tiling.*/AeroSpace-v*/` with the app and its matching CLI. The local trial uses v0.22.2-Beta. The release is outside Git. In Raycast, set Caps Lock to Hyper with Include Shift off and Quick Press set to Escape.

| Hold Caps Lock and press | Action |
| --- | --- |
| 1–9 | Visit a workspace |
| Shift + 1–9 | Send the focused window there |
| Space | Return to the previous workspace |
| H, J, K, L | Focus left, down, up, right |
| Shift + H, J, K, L | Move the window in that direction |
| F | Expand the window or restore the split |
| A | Bring a floating window into the layout, or toggle between tiles and a stack |
| Tab | Cycle through windows on this workspace |
| V | Start recording a voice note (tap `Esc` or `Caps Lock` to save & copy to clipboard) |
| / | Show the shortcut keyboard |

New windows get a home when AeroSpace detects them. Move any individual window to another workspace for the session. For example, send a browser window to 1 with Caps Lock + Shift + 1, then press Caps Lock + 1 to see it beside T3. Exit macOS native fullscreen first if a window stays in its own Space.

| Number | Purpose | Default apps |
| --- | --- | --- |
| 1 | Development | T3 |
| 2 | Web | Zen, Chrome |
| 3 | Terminal | Ghostty, Terminal |
| 4 | Knowledge | Obsidian, Notes |
| 5 | School | The Pass, Pages, Numbers, Excel |
| 6 | Communication | Mail, Outlook, Calendar, Messages, Slack, Zoom |
| 7 | Research | ChatGPT |
| 8 | Media | Spotify, Music, Steam |
| 9 | Miscellaneous | Activity Monitor and restored Finder, Preview and TextEdit windows |

Workspace 9 starts in accordion layout so only one stacked window takes most of the screen. Other workspaces tile side by side up to 2 windows and automatically switch to a 2×2 (two-column) grid when a 3rd or 4th tiled window joins, via [bin/cook-grid](bin/cook-grid). Run `cook grid` anytime to re-balance the focused workspace into a 2×2 grid. Accordion workspaces, floating windows, fullscreen windows, and manual tile moves (`Caps Lock + Shift + H/J/K/L`) are preserved. New Finder, Preview and TextEdit windows stay where you open them. Empty workspaces are available without launching any apps.

### Workspace Bar & CookOS Control Center

With AeroSpace running, use `cook bar` to compile and open the native macOS menu bar indicator ([WorkspaceBar.swift](counter/WorkspaceBar.swift), [ControlCenter.swift](counter/ControlCenter.swift), [ShortcutHUD.swift](counter/ShortcutHUD.swift), [VoiceRecorder.swift](counter/VoiceRecorder.swift)). The red block slides to the workspace you switch to. Click the menu bar indicator to open the **CookOS Control Center**. It draws all nine workspaces as small floor plans ([FloorPlan.swift](counter/FloorPlan.swift)), with each window where it sits on screen. A small arrow marks an expanded window, and floating windows sit in the corner. Hidden workspaces use their real window sizes and the positions from your last visit. Below are one line of health (disk, memory, and any machine that is offline), voice notes, and quick launchers. **Options** holds the menu bar styles, the pane outline, voice formats, recordings, and Quit. Press **Caps Lock + V** anywhere to start recording a raw voice message, then tap **Esc** (or quick-tap **Caps Lock** / **Caps Lock + V**) to finish — the audio file is saved to `~/Documents/Voice2File/` and copied to your clipboard ready to `⌘V` directly into T3 Code. Press **Caps Lock + /** anywhere to open the shortcut keyboard, a US MacBook Air layout with the keys you can press lit up. Hold Caps Lock, Option or Control, or press Control + A or Space, to switch layers. Press or point at a key to read what it does (`Esc` or click outside to dismiss). It does not launch at login.

The wallpaper is [Chip City](counter/Chip-City.png), a circuit-board city with the HeWillCook mark on the processor. The Grill uses [a 16:9 version](counter/Chip-City-Wide.png), and its bar is see-through like the menu bar here. All 14 wallpaper scenes can be re-rendered anytime from [brand/wallpapers/src](brand/wallpapers/src/README.md). The lossless originals live in Pantry under `Media/Wallpapers/CookOS`, or in `~/Documents/To Pantry` until Pantry is running. To switch back to stock macOS, choose Big Sur Graphic in System Settings → Wallpaper. System Settings → Menu Bar controls the visible icons. The original setup showed Siri, Spotlight, Bluetooth, DisplayLink Manager, ChatGPT, Raycast, T3 Code (Nightly) and Zen, with Focus always visible and clock seconds enabled.


If tiling stops, run `cook workspaces`, then `cook bar`. On this Mac, suppressing AeroSpace’s own menu item caused it to quit on launch. The launcher restores its visibility flag when needed and checks for a live connection. Leave the AeroSpace switch alone in Menu Bar settings. Stats shows CPU, memory and disk usage percentages in three mini widgets.

## The Pass

`cook pass` opens a Mac window with every job and machine in it. The first run builds the app into `~/Applications`, so Raycast and Spotlight find it too. It is also in the Control Center.

The window has a page for each part. The top line summarizes the current page. Each tab shows its status. Click a tab, or press Command-1 to Command-8. The window opens on **Home**. Grill and Pantry each have a **Details** button. The Pantry graph measures the VM’s network traffic over the last hour, including other transfers. The progress bar and byte count follow the individual transfer.

- **Pantry transfers.** Follow stores and restores from the first scan through copying. The bar and counts describe the current stage. Recent shows recorded results from the last day. The Pass also recognizes direct copies such as `rsync` between the Mac and Pantry while they run. It shows their direction and elapsed time. Only CookOS transfers report file counts and a confirmed result.
- **GPU and CPU.** See what the Grill is doing, running Proxmox tasks, and programs using at least half a CPU core. Home checks the Mac every five seconds and samples Stove, Oven, Pantry and the Grill over SSH every 15 seconds. A VM total can appear when individual processes are unavailable. Kitchen's host reading includes its VMs.
- **Agents.** See who is working. Open Agents for finished threads and a chart of active threads in five-minute intervals.
- **The running job.** Only while something runs or waits, here and on the Grill's page. The newest frame of a render, the moment a video has got to, or the loss of a model in training. Beside it: how far it is, about when it should be done, how fast it goes, where it saves, which agent sent it and what it printed last. The time comes from the job's own progress. Without any, the job is expected to take as long as the same command and script did last time, and it says so. A job that stops getting further, runs past its estimate or has not been heard of says that instead of a time. The jobs that wait for the Grill are next to it, with when each should start.
- **Needs you.** Questions and approval requests stay visible. Expand the list for more failures, reviews and tasks that agents left for you. "Worth a look" has machines with a problem, what is wrong on the tailnet, pull requests that need work, AI limits with 20% or less left, and anything that could not be checked. A failure goes away when you dismiss it or when the very same job works later: the same command, with the same scripts. When a job of the same name worked later with changed scripts, it moves to "Worth a look". The same command under another name does not count as a retry.
- **Left for you.** Part of that list, in the agent's own words. An agent hands you something by ending with a line that starts with "Needs you:", or a list under it, and nothing else is picked up. Agents on every machine are told so in their instructions. Tick each when it is done. It stays for 30 days or until you tick it or archive the thread, also when the agent goes on. Once you write in that thread it may be settled, so then it is only kept on the Agents page. Undo takes back the last tick or dismissal.

| Page | Shows |
| --- | --- |
| Agents | Search threads by title, project, model or group and filter by machine. Select a thread for its question, latest action, last message, tasks and jobs. Expand **Activity history** for the last day of threads and two weeks of hours and tokens. |
| Pulls | Review a pull request’s description, checks, comments, commits and diff. **Merge** stays visible with the reason when it’s unavailable. **Approve & merge** handles the approval gate. Home offers **Review** first if there are no checks or approvals. New commits must load before you can merge. Open pull requests that aren’t drafts are read ahead, also with the window closed, so they open with their diff and **Merge** ready. The Pass checks GitHub every 5 seconds on Home and Pulls, every 15 seconds on other pages and every 30 seconds in the background. Command-R refreshes Pulls immediately. |
| Grill | Whether it takes a job now, by the same checks as `cook grill run`, with GPU, heat and power for up to two hours, what is on its GPU, and video memory, memory, disk and CPU as bars. Below, the last 40 finished jobs of this Mac and of Oven: what each made, in yellow when it was replaced or deleted since, who sent it, when and how long it took |
| Kitchen | One thin plate until it is set up. After that, each Proxmox VM with the last good backup of just that VM, how full the disk inside it is and Pantry's off-site copy, then the last 24 hours of CPU, memory and network from Proxmox's own history. The health and wear of each drive, how full each storage is, when each backup job runs next and how much it keeps, and what Proxmox did lately. Above all that, how far each `cook store` has got and how it ended |
| Counter | This Mac: load and memory, disk, battery and terminal sessions. The apps that take the most processor and memory now, what takes the most disk, every project with no other copy on a Git remote or in the Pantry, the riskiest first, and the newest commits in Developer and School, also in agents' worktrees. Both lists include Oven's `~/Code` |
| Tailnet | Every device on your tailnet, as this Mac sees it: its address, whether it is on, whether the connection is direct or relayed, how long a ping takes, what went each way and when its sign-in ends. What this Mac serves with `tailscale serve`, whether any of it is open to the internet, and whether a newer Tailscale is out |
| Sous | Dials show short-term AI limits. Expand **All limits and forecasts** for longer windows, usage rates and predicted exhaustion times. Then tokens of the last 30 days by model, by project and by machine (this Mac and the Oven), and the limits hit lately. Claude's limits are the last ones Claude Code was told, and the rest comes from [usage-dash](https://github.com/HeWillCook/ai-usage-dashboard). `~` marks a limit that is an estimate or over 10 minutes old, with the age of the old ones below the list, and one whose window has started again since says "Unknown" |

The disk count on the Counter page covers a fixed list of folders: your code, T3 Code's data, caches and apps. It leaves out Desktop, Documents, Downloads, photos and other apps' data, so macOS never has to ask for them. It runs at most every half hour.

Color says two things. **Words, warnings and the bars at the edge say how something is:** orange is running, yellow needs a look, red failed, green is fine, and blue is something to click. **Symbols and graphs say who or what it is.** An agent has the logo of its model's maker (Claude, OpenAI, Gemini, DeepSeek), beside the icon and color its thread's group has in T3 Code's sidebar. A job has a symbol for its kind: rendered frames, pictures, a 3D model, video, training, sound or a script. Each AI limit has its maker's color until it runs low, and pull requests have GitHub's colors. The parts of the page have the [CookOS palette](brand/IDENTITY.md) on their symbol, their top edge and a little in their metal: scarlet, cobalt, violet and steel, and orange for the Grill.

**A part lights up when something works there**, and goes dark again after. The Grill goes from a dark ember to bright orange with the load of its GPU, the Counter follows its processor load, and the Kitchen will do the same. Agents get brighter with each one at work, and the logo of a working agent is lit until it has been quiet for three minutes. "Needs you" is brightest when an agent asks something or something failed. A light goes along the top edge while something runs, unless Reduce Motion is on in macOS.

The frame around each processor shows what the machine does, or what is wrong with it. Whether it takes work and whether it is healthy are separate words. Choose 15 minutes, an hour or two hours on Grill and Counter. Expand Kitchen history for the last day. A measure keeps one color, and its bar turns yellow when it needs a look. All graphs share one clock that ends now. Above the Grill's graphs is a lane with every job as long as it ran, in the color of its kind or red if it failed. Click one to open it. A gap in a line means nobody was looking, and pointing at a graph shows that moment on all of them.

Click any job to see what it made or why it failed, read what it printed, show its results in Finder, or stop it. Its files are listed with what became of them, because a later job often writes over them. Work on the Grill that did not come through `cook grill run` shows too, without progress. An old answer never passes for a new one: when a machine or a source stops answering, its plate says how old the last answer is.

While a job runs, its progress is in the menu bar (Command-drag it to the right of `«` if it is folded away), and a notification says when it ends. Click it for the job, or choose Show results. Both need the app open, but its window can be closed. With the window hidden it leaves the Grill alone unless a job runs there, and while the Grill looks like it is running a game the GPU check slows to once a minute.

The tailnet needs no setting up: it all comes from the `tailscale` command on this Mac, which only looks. It adds to "Needs you" when a server drops off for more than three minutes, a sign-in ends within 30 days, something is opened to the internet with Funnel, a device appears that was not there at the first look, or Tailscale here is off or reports a problem. A server is a Linux machine with no tag that `cook wake` does not list as sometimes on, so a sleeping Grill, a phone or a trial VM stays quiet. Dismiss a new device once you know it. The first look is kept in `~/.local/state/cookos/tailnet.json`.

Oven is read over SSH, by piping The Pass's own scripts to `python3` there, so nothing is installed on it. If it does not answer, that is named above the agents.

- **Agents.** Its threads, what they left for you and their activity history, beside this Mac's.
- **Grill jobs.** Those its agents sent, tagged Oven, with the running one, the history, failures, notifications and the menu bar. Stop, the file list and the newest frame work from here. Their files stay on Oven, so nothing opens in Finder. The ends of their logs and their pictures are copied to `~/.local/state/cookos/jobs/oven`, so they stay readable while Oven is off. Each machine keeps its own line for the Grill, so when jobs from both wait, The Pass does not say which goes first.
- **Projects.** The Counter page also lists what is only on Oven, and its newest commits, from `~/Code`.

To connect the Kitchen, run `cook pass kitchen` once Proxmox is up. It prints the commands that make a read-only token, checks the certificate with you, and keeps the token in Keychain. `cook pass kitchen --forget` undoes that.

[bin/cook-pass](bin/cook-pass) collects everything and `cook pass --json` prints it. `cook pass pr <url>` prints one pull request with its diff, checks and comments. The app is in [counter/pass](counter/pass). The metal, chips and screws are Blender renders from [these scenes](counter/pass/art/src), cut up by [cut.py](counter/pass/art/cut.py). The font is [Archivo](counter/pass/fonts/OFL.txt). Where the logos and icons come from is in [marks](counter/pass/marks/README.md). It reads the agents from T3 Code's own database, which can change without notice. If it does, that list says so and the rest keeps working. Job records and logs are in `~/.local/state/cookos/jobs`, the newest 40 and all from the last two hours, what agents left for you is in `left.json` (`left-oven.json` for Oven), and the readings behind the graphs, the AI limits' too, are in `history` beside it.

## The Grill

The Windows PC runs the same theme, keys and commands. Its files are in [grill](grill), and it reuses the Mac's Neovim, Yazi, Starship, Lazygit, eza and btop settings.

| Counter | Grill |
| --- | --- |
| AeroSpace | GlazeWM |
| Workspace Bar, Control Center, shortcut keyboard | CookBar, a native bar in [grill/bar](grill/bar) |
| Ghostty, zsh, tmux | Windows Terminal, PowerShell 7, psmux |
| Stats | The CPU, GPU, MEM and SSD numbers in CookBar |
| Zen, Raycast, Obsidian | The same apps |
| ncdu, btop | WizTree, btop4win |

Open **CookOS** from Raycast or the Start menu, or run `cook start`. **Stop CookOS** or `cook stop` returns to plain Windows. It never starts at login. The Caps Lock keys above work the same, and Alt stands in for Option.

### Two screens

Workspaces 1, 3, 4, 5 and 9 live on the main screen. 2, 6, 7 and 8 live on the right one. Any number key jumps to the right screen by itself and the pointer follows. Each screen has its own bar, and the red block marks the one you are on.

| Hold Caps Lock and press | Action |
| --- | --- |
| O | Go to the other screen |
| Shift + O | Send the window to the other screen and follow it |
| S | Swap what the two screens show |

### CPU, GPU, memory and SSD

Click **CPU**, **GPU**, **MEM** or **SSD** in the bar for a breakdown like the ones Stats shows on the Mac: what makes up the number, the last three minutes, details, and the apps using the most. Point at a chart to read a moment. Click the number again, click elsewhere or press `Esc` to close it. The per-app read and write speeds are what Windows counts for each app, which includes files served from memory.

GPU readings, temperature included, come from the library in NVIDIA's own driver. There is no CPU or SSD temperature, because reading those on Windows takes another driver or admin rights. The readings are in [Meter.cs](grill/bar/Meter.cs) and [Graphics.cs](grill/bar/Graphics.cs), and the panels are in [Breakdown.cs](grill/bar/Breakdown.cs).

### Games

CookBar checks for games and anti-cheat programs about once a second. When it finds one it closes itself, GlazeWM and Raycast, so nothing of CookOS is running while you play. `cook start` refuses until the game is closed. It installs no drivers and puts nothing inside other programs. The game list is in [Games.cs](grill/bar/Games.cs). There is a second or two of overlap at launch, and a game installed outside the usual Steam, Epic, Xbox and Riot folders can be missed. Run `cook stop` first when in doubt.

Caps Lock is remapped to F24 by Windows itself through the Scancode Map in [admin.ps1](grill/admin.ps1), so it is not a normal Caps Lock anywhere, games included.

### Install and undo

From PowerShell 7 in the checkout, run `grill\cook.ps1 setup`. Windows asks once for permission, for the Caps Lock change and two installs. Restart afterward. `cook setup --check` verifies it and `cook setup --undo` puts the earlier settings back. The profile and links point at this checkout, so keep it on a branch that has the `grill` folder.

## Backing up The Counter

`cook backup` copies what this Mac would lose to Pantry's `Backups/Counter`: `~/Developer` with its Git history and uncommitted work, `~/School`, Brain and a short list of settings, listed at the top of [bin/cook-backup](bin/cook-backup). Dependencies, build output, browser profiles and T3 worktrees stay out. So do private SSH keys and Codex and Claude sign-in files. `.env` files in projects do go, so treat Pantry as holding secrets. It reaches Pantry over `ssh pantry`, and `cook backup --dry-run` lists what would be sent.

Turn the daily run on from `~/Developer/cookos` with `cook backup on`. It looks every hour and copies once a day, and waits while `cook store` runs. The Pass warns when two days pass without a finished backup. The log is `~/Library/Logs/cook-backup.log`. `cook backup off` stops it.

It is a mirror, so a file deleted here leaves it on the next run. To get back the newest copy:

```sh
rsync -a pantry:Pantry/Backups/Counter/Developer/<project>/ ~/Downloads/<project>/
```

An older version comes from Pantry's nightly off-site copy, which keeps 7 days, 4 weeks and 6 months. On Pantry, `pantry-offsite.sh snapshots` lists them and `pantry-offsite.sh restore <snapshot> --target /tmp/back --include <path>` brings one back.

## Keeping The Counter lean

`cook clean` clears what this Mac can lose, and saves what it can't:

- **Finished worktrees.** A clean, merged T3 worktree goes after 3 idle days, with its local branch.
- **Unfinished worktrees.** After 14 idle days, uncommitted work is saved in the project as `refs/archive/wip/<branch>`, and then the worktree goes. The branch stays until it is merged, and nothing is pushed. List what was saved with `git for-each-ref refs/archive`, and get it back with `git branch <name> refs/archive/wip/<branch>`. This is only for projects in `~/Developer`: an unfinished worktree of coursework stays.
- **Files Git ignores.** Anything no command rebuilds, such as `.env`, moves to `~/Developer/.kept/<date>/` first, unless the project's own folder has the same file. `cook backup` copies `.kept` too. Look through it now and then, because nothing empties it.
- **Bloat.** `node_modules`, `.next`, `dist`, `.venv` and `target` in projects idle for 14 days, package caches, and `Voice2File` clips older than 30 days, which go to the Trash.

If something cannot be saved, its worktree stays and is named. `~/Downloads`, `~/Desktop`, `~/School` and Brain are never touched.

Run `cook clean --dry-run` to preview, `cook clean` to sweep now, or `cook clean on` from `~/Developer/cookos` to run it automatically once a week (`~/Library/Logs/cook-clean.log`). Run the tests with `python3 tests/test_clean.py`.

## Project & Pantry TUI

Run **`cook`** (or **`cook project`**, or press **Option + P** inside tmux) to open the Precision Forge Project & Pantry TUI. It shows every project grouped by **Personal** (`~/Developer`), **School** (`~/School/<term>`), active **Stove** sessions, and archived **Pantry** projects, along with active tmux session/window counts (`● 2w`), Git state, and disk free space.

- **Type** to filter immediately; **`↑`/`↓`** (or **`^J`/`^K`**) to move.
- **`Enter`** — open the project here *(restores automatically if archived in Pantry; opens a clean Ghostty window if only on Stove)*.
- **`^E`** — open the project directly in **Neovim** inside its tmux session.
- **`^S`** — rsync your current files to **Stove** and open a clean, non-nested Ghostty window there *(or press **Option + S** from any pane)*.
- **`^X`** — close the highlighted project’s active tmux session.
- **`^N`** — create a new **Personal** project (`~/Developer/<name>` + private GitHub repo + T3 Code), **School class** (`work/` + `code/`), **School repo**, or clone a Git URL *(also available directly as **`cook new`**)*.
- **`^A`** — archive the highlighted project to **Pantry** (with a confirm card; press `k` to keep a local copy).
- **`^O`** — open the highlighted folder (or Pantry, on the Pantry tab) in Finder.
- **`Tab`** — switch to the **Pantry** tab to see everything on your Mac sorted largest-first alongside everything archived in Pantry (`cook pantry` opens straight on this tab).

For a folder elsewhere, run `cook project .` at its root or pass its path. The status line shows the host and session name (**Swiss Scarlet** on Counter, **Electric Cobalt** on Stove). Returning resumes the same windows and processes. Session identity follows the directory, so two checkouts named alike get separate sessions. Closing the last shell ends a session. Detaching leaves it running until it exits or the host restarts.

## Terminal navigation

| Shortcut | Inside tmux |
| --- | --- |
| Option + P | Open the Project & Pantry TUI |
| Option + S | Sync & open this project on Stove in a clean window |
| Option + T | New tmux window in the current directory |
| Option + 1–9 | Jump directly to tmux window 1–9 |
| Option + Left / Right | Previous / next tmux window |
| Option + D | Split left and right |
| Option + Shift + D | Split top and bottom |
| Option + F | Zoom the active pane or restore the layout |
| Ctrl + H / J / K / L | Move left / down / up / right |
| Ctrl + A, then D | Detach and leave the session running |
| Ctrl + A twice | Pass Ctrl + A to the shell |

In Neovim normal mode, movement goes through editor splits first, then tmux. At the outer edge it stops. In a single shell pane, the four Ctrl shortcuts retain their usual shell behavior. Option + D and Option + F take precedence over shell word editing inside tmux. Ghostty sends distinct modified arrows so Option + Right cannot be confused with Option + F.

On another machine, source [navigation.conf](tmux/navigation.conf) and [projects.conf](tmux/projects.conf) from the tmux config. Link [cook-navigation.lua](tmux/cook-navigation.lua) into the host's Neovim `after/plugin` directory. The [Ghostty include](tmux/ghostty.conf) lives on the Mac and requires Option as Alt. Reload Ghostty with Command + Shift + comma after changing it.

### Closing panes and windows

At an empty shell prompt, Ctrl + D exits the shell. The pane closes, and the tmux window closes if that was its last pane. Ctrl + A then X asks to kill the current pane. Ctrl + A then & asks to kill the entire window with all its panes. Save work before confirming either kill. Ctrl + A then D detaches and leaves the session running.

### Active pane outline

On The Counter, Workspace Bar draws a click-through Electric Cobalt outline around the active pane in a split Ghostty window. It glides from pane to pane, and jumps when you change tmux windows. Reduce Motion in macOS turns off this movement and the sliding workspace block. Turn the outline off under **Options** in the Control Center. Zooming, opening the Lazygit or project popup, returning to a single pane or leaving Ghostty hides the outline. Run `cook bar` if Workspace Bar is closed.

The Mac loads [outline.conf](tmux/outline.conf) after the theme. These local tmux hooks notify [PaneOutline.swift](counter/PaneOutline.swift) when the layout or focus changes. It uses the current single-display Ghostty layout with 18 pt horizontal and 14 pt vertical padding, a hidden title bar and one bottom status row. It skips incompatible grid sizes. This outline does not follow a remote tmux server over SSH.

## Yazi on The Counter

Run `y` in a new zsh shell, or give it a folder or file such as `y ~/Downloads`. The left column shows the parent, the center shows the current folder and the right previews the highlighted item.

| Keys | Action |
| --- | --- |
| h / j / k / l | Parent / down / up / enter directory |
| Enter | Open the selected file. Text files use Neovim. |
| f / s / S | Filter here / search filenames below here / search contents |
| . | Toggle hidden files |
| g p / g o / g d | Go to Developer / CookOS / Downloads |
| q / Q | Return to the shell in the browsed folder / keep the starting folder |
| ~ | Show help |

The [zsh function](terminal/yazi.zsh) uses a temporary file for the final directory. The [Yazi settings](terminal/yazi) are linked into the Mac's config directory. The [tmux include](tmux/yazi.conf) enables graphics passthrough for visible panes and allows sequences up to 100 MiB. Leave it on The Counter unless remote previews are needed.

### Files and the Mac clipboard

Inside Yazi, use Space to select several items or simply hover over one. Press `y` to copy or `x` to cut, navigate to the destination, then press `p`. Use `Y` to cancel the pending operation. Use `a` to create a file (end the name with `/` for a directory), `r` to rename and `d` to move to Trash. Uppercase `D` deletes permanently and uppercase `P` forces overwrite.

Press `c` to see clipboard actions. Type the two keys in sequence.

| Keys | Result |
| --- | --- |
| c c / c f | Copy the full path / just the filename as text |
| c y | Copy file references for Finder |
| c i | Copy one image as pixels for pasting into chat |
| c p | Copy Mac files into the open directory or save clipboard pixels as a timestamped PNG |

The last three actions run locally on macOS. Link [the plugin](terminal/yazi/plugins/cook-clipboard.yazi) into `~/.config/yazi/plugins/` under the same name. Keep `cook` on PATH. On first use, `cook clipboard` builds [the Swift helper](counter/Clipboard.swift) with swiftc under `local/`. Paste leaves originals in place and refuses existing names. In a remote shell, use Yazi's own operations on that host.

## Shell search and Neovim

New zsh shells load [fzf](terminal/fzf.zsh) once. Ctrl+R recalls a command, Ctrl+T inserts a path and Option+C jumps into a directory. Ctrl+/ toggles the [preview](bin/cook-preview) in the file and folder pickers. Text previews show up to 160 lines, folders show entries, and binary files show metadata. Use Yazi for image previews. Use `z cookos` or `zi` for familiar destinations. Option+N and Option+J are retired.

The Mac links its Neovim config to [terminal/nvim](terminal/nvim). Start `nvim` at a project root. Press Space and pause to see the menu. Each sequence below starts in normal mode.

| Task | Keys |
| --- | --- |
| Reveal the current file in Neo-tree or close the focused tree | Space j |
| Search files, project text, or the word under the cursor | Space sf or ff / sg or fg / sw |
| List open buffers or diagnostics | Space Space / Space sd |
| Pin a file, manage pins, jump to a pin | Space a / e / 1–4 |
| Previous or next buffer, save | Shift+H / Shift+L / Ctrl+S |
| Accept a suggestion, move through suggestions | Enter / Ctrl+N and Ctrl+P |
| Describe the error on this line, jump between errors | Space cd / ]d and [d |
| Review changed files, preview a hunk, diff against HEAD | Space gs / gp / gd |
| Next or previous unstaged change | ]h / [h |
| Definition, rename, code action | gd / Space cr / Space ca |
| Format explicitly, build C# | Space cf / cb |
| Breakpoint, run, step over, stop | Space b / dc / do / dq |

When focus returns, the editor checks for changes on disk and skips modified buffers. Save edits before giving T3 the same file. Formatting is manual. The [editor setup](terminal/nvim/init.lua) uses existing lazy.nvim plugins, Mason executables, installed parsers and an optional dotnet Roslyn server. On another machine provision those dependencies first. Missing plugins are not installed on startup. The [key mappings](terminal/nvim/lua/cookkeys.lua) use Telescope with the native fzf extension, Harpoon, Gitsigns and DAP. Keep [the split navigation link](terminal/nvim/after/plugin/cook-navigation.lua) relative to the checkout.

## Git review

Press **Option+G** in tmux to open Lazygit for the focused pane's working directory. Press `q` to return. Outside a repository the shortcut shows a message. In tmux this replaces zsh's Meta-g binding. The [popup](tmux/lazygit.conf) is loaded by the Mac's tmux config. The default Lazygit config links to the [Precision Forge theme](terminal/forge/lazygit.yml). The popup and standalone launches share that theme.

## Storage explorer

Run `cook storage` to inspect disk usage in your home folder with `ncdu`, or pass a specific directory such as `cook storage ~/.t3`. Sizes use base-10 units (GB/MB) to match macOS, scans stay on one filesystem, and on macOS iCloud (`Library/Mobile Documents`) and cloud sync folders (`Library/CloudStorage`) are skipped unless you target them directly.

Browsing is read-only by default so you cannot delete files by accident. Press `b` to open a shell in the highlighted directory, or pass `cook storage --delete [folder]` when you explicitly want `ncdu`'s `d` key enabled.

| Key | Action |
| --- | --- |
| `j` / `k` or arrows | Move up and down |
| `Enter` / `l` | Open the selected folder |
| `h` / `Left` | Go up to the parent folder |
| `s` / `n` / `C` | Sort by size / name / item count |
| `a` | Toggle actual disk usage vs. apparent size |
| `i` | Show details for the selected item |
| `b` | Open a shell in the current folder |
| `?` / `q` | Help / quit |

The [storage wrapper](bin/cook-storage) works on both macOS (`ncdu` 2.x) and Ubuntu (`ncdu` 1.x or 2.x), adding `--exclude-kernfs` on Linux.

## Raycast command center

The [Raycast script commands](counter/raycast) expose CookOS from Raycast without needing to open a terminal first. Register the folder once in Raycast (`Cmd+,` → **Script Commands** in the sidebar → add `~/Developer/cookos/counter/raycast`), then type `cook` in Raycast to see all commands:

| Command | Action |
| --- | --- |
| Cook: Project `[name]` | Jump into a project session in Ghostty + tmux, or open the picker |
| Cook: Stove `[name]` | The same on Stove, over SSH (`cook dev`) |
| Cook: Files `[folder]` | Open Yazi in Ghostty (defaults to `~`) |
| Cook: Git | Open Lazygit for the active Ghostty pane's repository |
| Cook: Storage `[folder]` | Open `cook storage` in Ghostty (defaults to `~`) |
| Cook: Workspaces | Start or reload AeroSpace and Workspace Bar |
| Cook: Voice | Start or stop a voice note and copy the audio file to clipboard |
| Cook: Counter | Show what is out on this Mac |
| Cook: Find in Pantry `[words]` | Open `cook find` in Ghostty |
| Cook: Keys | Show `cook keys` shortcuts inside Raycast |
| Cook: Wake `[machine]` | Wake a machine that is only sometimes on |
| Cook: Grill | Show whether the Grill's GPU is on and free |
| Cook: Doctor | Check CookOS tools, free disk space, and active tmux sessions |

Each script sets `PATH` explicitly because Raycast runs commands outside your login shell.

## Pantry

[bin/cook-pantry](bin/cook-pantry) keeps The Counter small without making you think about where things live. Set it once with `cook pantry /Volumes/<share>/Library` (and optionally `cook pantry --url smb://pantry/Library` so CookOS auto-connects the share whenever it is unmounted, plus `cook pantry --ssh <host>:<folder>` so Pantry checks copies from its own disk).

| Command | What it does |
| --- | --- |
| `cook store [path]` | Put something away in Pantry and move the Mac copy to Trash (with no path, opens a picker of everything on your Mac sorted by size) |
| `cook find [words]` | Searches Pantry, even offline. Enter copies the choice back where it belongs |
| `Option + P` | Archived `Developer` and `School` projects in Pantry appear as `[pantry]` — press Enter to restore and open them in one step |
| `cook pantry open` | Opens Pantry directly in Finder (auto-connecting if needed) |
| `cook counter` | Lists what is out in `~/Developer` and `~/School`, and whether it is saved anywhere else |
| `cook get <path>` | Copies one Pantry path here without the picker |
| `cook lend <path>` | Copies one Pantry path to Oven, which [has no access of its own](remote/t3os.md#files-from-pantry). `--back` copies what changed there back, and keeps the old versions |

`cook store` skips folders a command can rebuild, unless they are committed. It refuses repos with linked worktrees and stops if both copies changed. Add `--dry-run` to preview, `--keep` to leave the local copy, or `--as <path>` to rename on the way in. Run the tests with `python3 tests/test_pantry.py`.

## Putting a site online

`cook site up <folder> <address>` puts a folder online at any address under a domain in the Cloudflare account, and running it again updates the site. `cook site` lists what is up, and `cook site down <address>` removes one.

```sh
cook site up ~/Developer/party/dist party.hewillcook.com
```

Or tell an agent on The Counter to put a site at an address. Everything in the folder becomes public, so it stops if it finds keys, `.env` files or family history files. It also refuses an address that something else already uses. It needs Node.js and one `npx cf auth login`. Another domain works once it is added at [dash.cloudflare.com](https://dash.cloudflare.com).

## Machines that are sometimes on

The Grill is lit only when it is needed, so nothing in CookOS may depend on it. List it once on the Mac, using the name `tailscale status` shows and the hardware address of the network port it is connected with, Ethernet or Wi-Fi:

```sh
cook wake --add <name> <hardware address>
```

After that, `cook wake` sends the wake signal and waits up to a minute for the machine to answer. The list lives in `~/.config/cookos/sometimes`, outside Git. `cook status` shows a listed machine as "off until needed", and the Control Center stops reporting it as offline.

Put the PC to **sleep** when you finish. Waking it after a shutdown is not set up. The machine that sends it has to be on the same network, because the signal does not travel over Tailscale. Oven is, and [has its own list](remote/t3os.md#waking-it). Run the tests with `python3 tests/test_wake.py`.

## GPU jobs on the Grill

From a project folder on the Mac or Oven, `cook grill run --name "<name>" <command>` sends the folder to the Grill, runs the command on its GPU and brings back what the command made. Blender, ffmpeg and uv are installed there.

```sh
cook grill                                                  # is the GPU on and free?
cook grill run --name "Chip City loop, full quality" blender -b scene.blend -o //out/ -a -- --cycles-device OPTIX
cook grill run --wait --name "Portfolio promo, video export" ffmpeg -i in.mov -c:v hevc_nvenc out.mp4
```

The name is what The Pass shows. You can leave it out in a terminal, which uses the folder's name. Agents cannot: they get the [naming rules](sous/COOKOS.md#naming-jobs) instead.

`cook grill` reports the reserved job's folder when available. A run reserves the Grill before sending files and holds it through the return transfer. By default a run refuses if another job holds the Grill, a compute process is active, or GPU memory use suggests a game. Add `--wait` to retry until the Grill is free, including after a temporary connection failure. Waiting jobs go in the order they were sent, and The Pass lists them. A new job never goes before one that waits, unless it has `--force`. `--force` overrides the GPU activity and memory checks and still requires a reservation.

`.git`, `node_modules` and virtual environments are not sent. If the Grill is asleep and registered with `cook wake --add`, `cook grill run` automatically wakes it before running (pass `--no-wake` to skip). `cook grill clean` deletes the folder's copy there.

Agents in every project are told to send GPU work to the Grill, and never to render on the Mac. See [What agents are told](#what-agents-are-told).

[grill/ssh.ps1](grill/ssh.ps1) sets up the PC, run as administrator. It accepts the Counter's key for `cook` and Oven's for `oven`, only over Tailscale. Both are Windows accounts without admin rights that cannot open your files, and `oven` is held in further, as [remote/t3os.md](remote/t3os.md#gpu-jobs-on-the-grill) says. `-Undo` removes it. The key and address live in `~/.ssh` on the Mac. Run the tests with `python3 tests/test_grill.py`.

## Remote prep (The Kitchen and Stove)

Live SSH addresses, usernames, and private keys stay in `~/.ssh/` on each machine and never enter Git. Use [remote/ssh-config.example](remote/ssh-config.example) as the template for local `~/.ssh/config.d/cookos.conf` and follow [remote/stove-setup.md](remote/stove-setup.md) when bringing Proxmox (`kitchen`) and Ubuntu (`stove`) online over Tailscale.

## Reproducibility and recovery

- **The Counter (macOS):** install the curated CLI tools, apps, and font with `brew bundle --file=counter/Brewfile` using [counter/Brewfile](counter/Brewfile), then run `./bin/cook setup`.
- **Stove (Ubuntu):** install base packages from [remote/apt-packages.txt](remote/apt-packages.txt), then run `./bin/cook setup`.
- **Verify anytime:** run `cook setup --check` to see which symlinks and config includes are in sync without modifying any file. Existing differing files are backed up with a `.cookos-backup.<timestamp>` suffix before linking.

## The Pass (monitoring)

- **`cook status`** (and **Cook: Status** in Raycast) prints a fast, read-only health snapshot on both macOS and Ubuntu: uptime, load average, free disk, memory availability, Tailscale machines, and active tmux sessions. Bars show how full the disk and memory are. Yellow and red mark what needs attention, at the same disk limits as the Control Center. Color turns off when the output goes to a file or `NO_COLOR` is set. Pass **`cook status --json`** for machine-readable output. As **The Kitchen** and **Stove** join Tailscale, they appear here automatically.
- **`btop`** provides a live interactive CPU, memory, disk, network, and process dashboard in Ghostty or over SSH on Stove. `cook setup` links [terminal/btop.conf](terminal/btop.conf) and the [Precision Forge btop theme](terminal/forge/btop.theme) with transparent background and Vim keys (`j`/`k`, `q` to quit).

## Sous (agent interface)

### What agents are told

The Counter, Oven and Stove each have a short text in [sous/context](sous/context) that tells agents which machine they are on, what the others are for and what not to do. `cook setup` and `cook update` write it into the global instructions of Claude (which opencode also reads), Codex and Gemini (Antigravity), between two `cookos` marker lines. Change the text here, not there: edits between the markers are replaced, and everything outside them is left alone. `cook setup --check` says if a copy is out of date. Run the tests with `python3 tests/test_context.py`.

[sous/COOKOS.md](sous/COOKOS.md) is the concise operating manual for AI coding agents working inside CookOS — covering the machine map, mirrored folder conventions (`~/Developer` and `~/School`), non-interactive CLI commands (`cook status --json`, `cook doctor`, `cook setup --check`), and security boundaries.
