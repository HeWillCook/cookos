# CookOS

Will Cook’s personal computing setup. Start on one Mac, add remote machines as they come online.

## First five minutes

Run `./bin/cook doctor` from this checkout. It prints the paths to Git, SSH, tmux, Tailscale and T3. These are the tools we expect on the Mac. Only a POSIX shell and standard system utilities are needed to run the check.

Open [bin/cook](bin/cook) alongside the output. Read from the bottom up.

1. The shell passes the first word after `cook` as `$1`. The `case` block chooses a function. With no argument you get help.
2. `doctor` loops over the tools. For each one, `command -v` asks the shell where it would find it. No login or network connection is attempted.
3. Run `echo $?` immediately afterward. A zero means every tool was found, one means something was missing, and two means the command was used incorrectly.

## Install on a new Mac

Clone this private repo using your own GitHub access. Run the following from the checkout after reviewing the script. The link command will fail if the name is taken.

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

These names describe roles. We have not renamed any computer. Brain stays independent. The existing vault named The Kitchen is unrelated.

## Next small extension

Once Stove exists, verify its SSH host key from the guest console and test `ssh stove` directly. Only then add `cook dev` as a shortcut. Keep usernames, addresses and identity files in local SSH configuration. Give host administration a separate login. A development checkout should never require a host admin key.

Keep shared scripts and reviewed templates here. Leave credentials, live dotfiles, private notes, backups and application source in their own locations. The ignore file only catches some mistakes. Review staged changes before pushing. GitHub stores committed versions. Updating a checkout is an explicit operation on each machine.
