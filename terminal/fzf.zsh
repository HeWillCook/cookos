# CookOS Ultramarine. Keep history, project and zoxide pickers full-width.
export FZF_DEFAULT_OPTS="
--color=bg:#101127,fg:#ced3ef,hl:#a0d1ff,bg+:#30365a,fg+:#e3e6ff,hl+:#a0d1ff
--color=info:#949bbd,prompt:#a2acff,pointer:#a0d1ff,marker:#a2acff
--color=spinner:#a0d1ff,header:#949bbd,border:#59649b,preview-border:#59649b
--layout=reverse --border=rounded --height=48%
"
export COOK_PREVIEW="${${(%):-%x}:A:h:h}/bin/cook-preview"
typeset -a cook_preview_opts
cook_preview_opts=(--preview-window='right,52%,border-left,<90(down,48%,border-top)' --bind='ctrl-/:toggle-preview')
export FZF_CTRL_T_OPTS="--prompt='Files › ' --preview='\"\$COOK_PREVIEW\" {}' ${cook_preview_opts[*]}"
export FZF_ALT_C_OPTS="--prompt='Folders › ' --preview='\"\$COOK_PREVIEW\" {}' ${cook_preview_opts[*]}"
export FZF_CTRL_R_OPTS="--prompt='History › '"
source <(fzf --zsh)
