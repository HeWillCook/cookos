# q follows the last directory. Q leaves the shell in its original folder.
function y() {
    local target cwd_file
    cwd_file=$(mktemp "${TMPDIR:-/tmp}/cook-yazi.XXXXXXXX") || return 1
    {
        command yazi "$@" --cwd-file="$cwd_file" || return $?
        target=$(<"$cwd_file")
        if [[ -n "$target" && "$target" != "$PWD" && -d "$target" ]]; then
            builtin cd -- "$target"
        fi
    } always {
        command rm -f -- "$cwd_file"
    }
}
