# Terminal (Precision Forge)

CookOS uses one locked terminal theme everywhere—**Precision Forge** ([forge/](forge))—across The Counter (macOS), Stove (Ubuntu), and The Grill (Windows).

## How the layers fit together

- **Ghostty** (Mac only): loads [forge/ghostty.conf](forge/ghostty.conf) (19 pt Hack Nerd Font Mono) and [tmux/ghostty.conf](../tmux/ghostty.conf).
- **Starship** (every host): loads [forge/starship.toml](forge/starship.toml). Local prompts show a Cool Steel directory, Electric Cobalt Git branch, and Cool Steel chevron (Swiss Scarlet `✗` with exit code on failure). Over SSH (`stove`, `pantry`, `oven`), the prompt adds a Frost Cyan arrow and underlined short hostname.
- **tmux** (every host): loads [forge/tmux.conf](forge/tmux.conf) plus [tmux/navigation.conf](../tmux/navigation.conf), [tmux/projects.conf](../tmux/projects.conf), and [tmux/lazygit.conf](../tmux/lazygit.conf). `counter` gets a Swiss Scarlet badge; remote hosts get Electric Cobalt.
- **Tools**: [forge/lazygit.yml](forge/lazygit.yml), [forge/eza-theme.yml](forge/eza-theme.yml), [forge/fzfrc](forge/fzfrc), [btop.conf](btop.conf) + [forge/btop.theme](forge/btop.theme), [yazi/](yazi), and [nvim/](nvim).
- **Welcome animation**: new shells start clean; run `cook intro` ([forge/welcome](forge/welcome)) to replay it manually.

Run `cook setup` to link everything idempotently, or `cook setup --check` to verify without changing files.
