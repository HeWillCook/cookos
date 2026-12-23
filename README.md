# CookOS

Will Cook’s personal computing setup. Start on one Mac, add remote machines as they come online.

## First five minutes

Run `./bin/cook doctor` from this checkout. It prints the paths to Git, SSH, tmux, Tailscale and T3. These are the tools we expect on the Mac. Only a POSIX shell and standard system utilities are needed to run the check.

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

## Which machine does what?

| Name | Role | State at bootstrap |
| --- | --- | --- |
| The Counter | MacBook, daily interface | Local checks available |
| The Kitchen | Physical Proxmox host | Planned |
| Stove | Ubuntu development guest | Planned first remote target |
| Oven | Public hosting guest | Planned |
| Pantry | Private storage | Deferred |
| The Grill | Windows gaming PC with an NVIDIA GPU and two screens, only sometimes on | Set up, see [The Grill](#the-grill) |

[HOUSE-RULES.md](HOUSE-RULES.md) explains where projects, schoolwork, notes and archives live, and how they sync and get backed up.

These names describe roles. We have not renamed any computer. Brain stays independent. The existing vault named The Kitchen is unrelated.

## Next small extension

Once Stove exists, verify its SSH host key from the guest console and test `ssh stove` directly. Only then add `cook dev` as a shortcut. Keep usernames, addresses and identity files in local SSH configuration. Give host administration a separate login. A development checkout should never require a host admin key.

Keep shared scripts and reviewed templates here. Leave credentials, live dotfiles, private notes, backups and application source in their own locations. The ignore file only catches some mistakes. Review staged changes before pushing. GitHub stores committed versions. Updating a checkout is an explicit operation on each machine.

## The Counter workspaces

Run `cook workspaces` on this Mac to start AeroSpace with [the CookOS configuration](counter/aerospace.toml) or reload it in place. Launching AeroSpace directly can load the old home configuration and intercept ordinary Command shortcuts. Login startup stays off. Quit from the AeroSpace menu to stop managing windows.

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
| 5 | School | Pages, Numbers, Excel |
| 6 | Communication | Mail, Outlook, Calendar, Messages, Slack, Zoom |
| 7 | Research | ChatGPT |
| 8 | Media | Spotify, Music, Steam |
| 9 | Miscellaneous | Activity Monitor and restored Finder, Preview and TextEdit windows |

Workspace 9 starts in accordion layout so only one stacked window takes most of the screen. Other workspaces tile side by side up to 2 windows and automatically switch to a 2×2 (two-column) grid when a 3rd or 4th tiled window joins, via [bin/cook-grid](bin/cook-grid). Run `cook grid` anytime to re-balance the focused workspace into a 2×2 grid. Accordion workspaces, floating windows, fullscreen windows, and manual tile moves (`Caps Lock + Shift + H/J/K/L`) are preserved. New Finder, Preview and TextEdit windows stay where you open them. Empty workspaces are available without launching any apps.

### Workspace Bar & CookOS Control Center

With AeroSpace running, use `cook bar` to compile and open the native macOS menu bar indicator ([WorkspaceBar.swift](counter/WorkspaceBar.swift), [ControlCenter.swift](counter/ControlCenter.swift), [ShortcutHUD.swift](counter/ShortcutHUD.swift), [VoiceRecorder.swift](counter/VoiceRecorder.swift)). The red block slides to the workspace you switch to. Click the menu bar indicator to open the **CookOS Control Center**. It draws all nine workspaces as small floor plans ([FloorPlan.swift](counter/FloorPlan.swift)), with each window where it sits on screen. A small arrow marks an expanded window, and floating windows sit in the corner. Hidden workspaces use their real window sizes and the positions from your last visit. Below are one line of health (disk, memory, and any machine that is offline), voice notes, and quick launchers. **Options** holds the menu bar styles, the pane outline, voice formats, recordings, and Quit. Press **Caps Lock + V** anywhere to start recording a raw voice message, then tap **Esc** (or quick-tap **Caps Lock** / **Caps Lock + V**) to finish — the audio file is saved to `~/Documents/Voice2File/` and copied to your clipboard ready to `⌘V` directly into T3 Code. Press **Caps Lock + /** anywhere to open the shortcut keyboard, a US MacBook Air layout with the keys you can press lit up. Hold Caps Lock, Option or Control, or press Control + A or Space, to switch layers. Press or point at a key to read what it does (`Esc` or click outside to dismiss). It does not launch at login.

The wallpaper is [Chip City](counter/Chip-City.png), a circuit-board city with the HeWillCook mark on the processor. The Grill uses [a 16:9 version](counter/Chip-City-Wide.png), and its bar is see-through like the menu bar here. Chip City is one of 14 in [brand/wallpapers/gallery](brand/wallpapers/gallery), and [the scripts that made them](brand/wallpapers/src/README.md) can render any of them again. The lossless originals are in Pantry under `Media/Wallpapers/CookOS`, or in `~/Documents/To Pantry` until Pantry is running. [Stepped Steel](counter/Stepped-Steel.png) and [Mocha Hills](counter/Mocha-Hills.png) are the earlier wallpapers. To switch back to stock macOS, choose Big Sur Graphic in System Settings → Wallpaper. System Settings → Menu Bar controls the visible icons. The original setup showed Siri, Spotlight, Bluetooth, DisplayLink Manager, ChatGPT, Raycast, T3 Code (Nightly) and Zen, with Focus always visible and clock seconds enabled.


If tiling stops, run `cook workspaces`, then `cook bar`. On this Mac, suppressing AeroSpace’s own menu item caused it to quit on launch. The launcher restores its visibility flag when needed and checks for a live connection. Leave the AeroSpace switch alone in Menu Bar settings. Stats shows CPU, memory and disk usage percentages in three mini widgets.

## The Pass

`cook pass` opens a Mac window with every job and machine in it. The first run builds the app into `~/Applications`, so Raycast and Spotlight find it too. It is also in the Control Center.

The window is the kitchen at night. Each `cook grill run` hangs a ticket on the rail: how far along it is, when it should be ready, and the newest frame of a render. The heat lamps are on while something cooks, and a finished ticket is stamped. When a failed one is out of sight, a red button names it. Click a ticket to read what the job printed, open its folder or stop it. Work on the Grill that did not come through `cook grill run` gets a plain ticket without progress.

The lit strip on the counter has one reading for each machine. Click one to go to its station:

| Station | Shows |
| --- | --- |
| The Grill | GPU use for the last ten minutes, video memory, heat, power, CPU, memory, disk and what is running. The coals glow and spark with the GPU |
| The Kitchen | Each Proxmox VM, running tasks, failed tasks, the last good backup and storage. Unlit until it is set up |
| The Counter | Disk, memory, load, battery, terminal sessions and projects that are saved only on this Mac |
| Sous | How much of each AI limit is used, from [usage-dash](https://github.com/HeWillCook/ai-usage-dashboard), and open pull requests |

While a job runs, its progress is in the menu bar (Command-drag it to the right of `«` if it is folded away), and a notification says when it ends. Both need the app open, but its window can be closed. With the window hidden it asks no machine anything, and while the Grill looks like it is running a game it asks only once a minute.

To connect the Kitchen, run `cook pass kitchen` once Proxmox is up. It prints the commands that make a read-only token, checks the certificate with you, and keeps the token in Keychain. `cook pass kitchen --forget` undoes that.

[bin/cook-pass](bin/cook-pass) collects everything and `cook pass --json` prints it. The app is in [counter/pass](counter/pass). Its backdrop is a Blender scene of its own, [scene.py](counter/pass/art/scene.py), and the station pictures are close-ups of [the kitchen wallpaper](brand/wallpapers/gallery/01-the-kitchen.webp) after dark. Both are rendered on the Grill. Job records and logs are in `~/.local/state/cookos/jobs`, newest 40 only.

## The Grill

The Windows PC runs the same theme, keys and commands. Its files are in [grill](grill), and it reuses the Mac's Neovim, Yazi, Starship, Lazygit, eza and btop settings.

| Counter | Grill |
| --- | --- |
| AeroSpace | GlazeWM |
| Workspace Bar, Control Center, shortcut keyboard | CookBar, a native bar in [grill/bar](grill/bar) |
| Ghostty, zsh, tmux | Windows Terminal, PowerShell 7, psmux |
| Stats | The CPU, GPU, MEM and SSD numbers in CookBar |
| Zen, Raycast, Obsidian, T3 Code | The same apps |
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

## Project sessions

Run `cook project` in Ghostty to search the folders directly under `~/Developer` and any other active CookOS project sessions on this machine. Press Enter to open one or Escape to cancel. Inside tmux, **Option + P** opens the picker from any pane once a project has started. The binding is installed only if the key is free. The picker requires fzf and a recent tmux with popup support.

For a folder elsewhere, run `cook project .` at its root or pass its path. A new project starts with one shell. The status line shows the host and session name. Returning resumes the same windows and processes. Session identity follows the directory, so two checkouts named alike get separate sessions. Closing the last shell ends a session. Detaching leaves it running until it exits or the host restarts.

### When Stove is available

Keep coursework and native Mac work on The Counter. For remote work, open a separate Ghostty tab outside local tmux, connect to Stove over SSH, and run the same picker there after installing CookOS, tmux and fzf. This keeps one tmux layer per tab. A project on Stove uses Stove's filesystem and processes. There is no automatic file transfer. To resume after a disconnect, reconnect and pick the same folder. Test this with synthetic data before relying on it for long jobs.

## Terminal navigation

| Shortcut | Inside tmux |
| --- | --- |
| Option + P | Pick a project |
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

Each script sets `PATH` explicitly because Raycast runs commands outside your login shell. Future remote targets like Stove can be added as one more script in the same folder.

## Pantry

[bin/cook-pantry](bin/cook-pantry) keeps The Counter small. Pantry can be any folder this Mac can reach, such as a mounted share. Set it once with `cook pantry /Volumes/<share>/Library`.

| Command | What it does |
| --- | --- |
| `cook counter` | Lists what is out in `~/Developer` and `~/School`, and whether it is saved anywhere else |
| `cook find [words]` | Searches Pantry, even offline. Enter copies the choice to its usual place |
| `cook get <path>` | Copies one Pantry path here without the picker |
| `cook store <path>` | Copies to Pantry, checks every file, then moves the local copy to the Trash |

`cook store` skips folders a command can rebuild, unless they are committed. It refuses repos with linked worktrees and stops if both copies changed. Add `--dry-run` to preview, `--keep` to leave the local copy, or `--as <path>` to rename on the way in. Run the tests with `python3 tests/test_pantry.py`.

## Machines that are sometimes on

The Grill is lit only when it is needed, so nothing in CookOS may depend on it. List it once on the Mac, using the name `tailscale status` shows and the hardware address of its Ethernet port:

```sh
cook wake --add <name> <hardware address>
```

After that, `cook wake` sends the wake signal and waits up to a minute for the machine to answer. The list lives in `~/.config/cookos/sometimes`, outside Git. `cook status` shows a listed machine as "off until needed", and the Control Center stops reporting it as offline.

Put the PC to **sleep** when you finish. Waking it after a shutdown is not set up. The Mac has to be on the same network, because the signal does not travel over Tailscale. Run the tests with `python3 tests/test_wake.py`.

## GPU jobs on the Grill

From a project folder on the Mac, `cook grill run <command>` sends the folder to the Grill, runs the command on its GPU and brings back what the command made. Blender, ffmpeg and uv are installed there.

```sh
cook grill                                                  # is the GPU on and free?
cook grill run blender -b scene.blend -o //out/ -a -- --cycles-device OPTIX
cook grill run --wait ffmpeg -i in.mov -c:v hevc_nvenc out.mp4
```

`cook grill` reports the reserved job's folder when available. A run reserves the Grill before sending files and holds it through the return transfer. By default a run refuses if another job holds the Grill, a compute process is active, or GPU memory use suggests a game. Add `--wait` to retry until the Grill is free, including after a temporary connection failure. `--force` overrides the GPU activity and memory checks and still requires a reservation.

`.git`, `node_modules` and virtual environments are not sent. Run `cook wake` first if the PC is asleep. `cook grill clean` deletes the folder's copy there.

`cook setup` on the Mac also adds a rule to the global Claude, Codex and Gemini (Antigravity) instructions, so agents in every project send GPU work to the Grill and use the Mac only when the Grill is off, busy or unsuitable.

[grill/ssh.ps1](grill/ssh.ps1) sets up the PC, run as administrator. It accepts one key, only over Tailscale, and only for `cook`, a Windows account without admin rights that cannot open your files. `-Undo` removes it. The key and address live in `~/.ssh` on the Mac. Run the tests with `python3 tests/test_grill.py`.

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

[sous/COOKOS.md](sous/COOKOS.md) is the concise operating manual for AI coding agents working inside CookOS — covering the machine map, mirrored folder conventions (`~/Developer` and `~/School`), non-interactive CLI commands (`cook status --json`, `cook doctor`, `cook setup --check`), and security boundaries.
