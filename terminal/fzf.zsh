# CookOS Precision Forge. Keep history, project and zoxide pickers full-width.
# Colors live in a file because a running tmux server remembers old variables.
export FZF_DEFAULT_OPTS_FILE="${${(%):-%x}:A:h}/forge/fzfrc"
unset FZF_DEFAULT_OPTS
export BAT_THEME=ansi
export COOK_PREVIEW="${${(%):-%x}:A:h:h}/bin/cook-preview"
typeset -a cook_preview_opts
cook_preview_opts=(--preview-window='right,52%,border-left,<90(down,48%,border-top)' --bind='ctrl-/:toggle-preview')
export FZF_CTRL_T_OPTS="--prompt='Files › ' --preview='\"\$COOK_PREVIEW\" {}' ${cook_preview_opts[*]}"
export FZF_ALT_C_OPTS="--prompt='Folders › ' --preview='\"\$COOK_PREVIEW\" {}' ${cook_preview_opts[*]}"
export FZF_CTRL_R_OPTS="--prompt='History › '"
source <(fzf --zsh)
