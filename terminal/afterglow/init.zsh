# Only new interactive terminals. Project entry is handled by tmux separately.
if [[ -o interactive && -t 1 && -z $TMUX && -z $COOK_WELCOMED && ( -n $SSH_CONNECTION || $TERM_PROGRAM == ghostty ) ]]; then
  export COOK_WELCOMED=1
  "${${(%):-%x}:A:h}/welcome"
fi
