# Terminal skins

Open [the interactive comparison](preview.html) alongside the Counter wallpaper. The examples illustrate future SSH sessions, editor colors and sample output. These files do not configure Neovim, change command output, rename machines, start SSH or alter your key bindings.

Each folder contains a coordinated Ghostty include, Starship prompt and tmux style. Afterglow has a soft two-line prompt. Graphite keeps each prompt on one line. Relay separates directory and branch with colored segments.

## Try a prompt

From the CookOS checkout, run `STARSHIP_CONFIG="$PWD/terminal/afterglow/starship.toml" starship prompt` to print a sample. Replace `afterglow` with `graphite` or `relay`. For a temporary interactive shell use `STARSHIP_CONFIG="$PWD/terminal/afterglow/starship.toml" zsh -i` and type `exit` to return.

## How the layers fit together

- Ghostty stays on the Mac. Its include is designed to follow the existing base configuration. The presets use Hack Nerd Font Mono. Ghostty's opacity and blur depend on the desktop behind the window.
- Starship runs in the shell on each host. It shows the directory and Git context. A red prompt marks a nonzero exit. SSH adds the actual hostname. Afterglow and Relay show durations over two seconds.
- tmux owns the session name, host label, window list and zoom state. Set the session option `tmux set-option @cook_host counter` before sourcing a skin's tmux.conf in the target session. Omit that option to use the short hostname. Graphite and Relay are scoped to the selected session and window. Afterglow and Ultramarine set server defaults.

## Ultramarine on The Counter

Ghostty loads the 19 pt [Ultramarine include](ultramarine/ghostty.conf). Starship uses a copy of [the prompt](ultramarine/starship.toml) and tmux loads [the status bar](ultramarine/tmux.conf). New shells and projects start without a logo. The earlier animation remains available manually through `cook intro`.

Local prompts start with the directory. On a host with this preset installed, an interactive SSH prompt adds an outward arrow and an underlined short hostname before the directory. The hostname comes from the destination. Stove remains a simulated example in [the palette preview](palette-preview.html).
