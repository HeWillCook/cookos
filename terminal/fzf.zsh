# CookOS Precision Forge. Keep history, project and zoxide pickers full-width.
export FZF_DEFAULT_OPTS="
--color=bg:#101215,fg:#d4dce6,hl:#68c7e8,bg+:#232830,fg+:#f1f3f5,hl+:#4f8dff
--color=info:#8d97a6,prompt:#e84438,pointer:#4f8dff,marker:#e84438
--color=spinner:#68c7e8,header:#9bb4ce,border:#2d343e,preview-border:#2d343e
--layout=reverse --border=rounded --height=48%
"
export COOK_PREVIEW="${${(%):-%x}:A:h:h}/bin/cook-preview"
typeset -a cook_preview_opts
cook_preview_opts=(--preview-window='right,52%,border-left,<90(down,48%,border-top)' --bind='ctrl-/:toggle-preview')
export FZF_CTRL_T_OPTS="--prompt='Files › ' --preview='\"\$COOK_PREVIEW\" {}' ${cook_preview_opts[*]}"
export FZF_ALT_C_OPTS="--prompt='Folders › ' --preview='\"\$COOK_PREVIEW\" {}' ${cook_preview_opts[*]}"
export FZF_CTRL_R_OPTS="--prompt='History › '"
source <(fzf --zsh)
