# Oven: t3os on The Kitchen

[t3os](https://github.com/pingdotgg/t3os) runs the main agent machine, Oven, a VM on the Kitchen. Projects and long agent runs go here. School and other hands-on work goes to [Stove](../HOUSE-RULES.md#the-machines).

The machine is **Oven** (`oven` in Proxmox, Tailscale and SSH). **t3os** is the system it runs. The Tailscale tag stays `tag:t3os`, because the access rules are built on it.

Started 2026-12-25 with Alpha Release 0.0.5. t3os changes daily, so read its README and `docs/security.md` again before repeating any of this.

## What we accept

- Agents have `sudo` with no password, so a tricked one can read every login on the VM and send it over the internet. The walls below do not stop that.
- No rollback or backup of its own, and no disk encryption. We use Proxmox snapshots and backups.
- First boot runs installers from other vendors' websites without checking them.

So: no email, banking, password manager or personal files on it. The GitHub token reaches every repo, so agents can read all of them and change any that has no rule (see below).

## Two walls

The VM sits on the home network and on the tailnet, and each needs its own wall.

| Wall | Stops Oven reaching | Set in |
| --- | --- | --- |
| Proxmox firewall on the VM | The home network: Proxmox, Pantry, Stove, the router | Kitchen |
| Tailscale tag `tag:t3os` | Every machine on the tailnet, except SSH to the Grill | Admin console |

## GPU jobs on the Grill

The one way through the walls. `cook grill run` works on Oven, into a sandboxed account of its own on the Grill.

**What a tricked agent can do with it:** run programs in that sandbox. So it can use the GPU, fill the disk and send what its own jobs hold to the internet. The sandbox is a Windows account, not a separate machine, so a Windows security flaw could let it out. Keep the Grill updated.

**What holds it in:**

| Where | What |
| --- | --- |
| Tailscale policy | `tag:t3os` reaches the Grill on TCP 22 and nothing else |
| Grill account `oven` | No admin rights. It cannot open your files, the files of `cook` or the folders made straight on a drive, such as `C:\tools`. Run `ssh.ps1` again after adding one |
| Low integrity ([low.cs](../grill/low.cs)) | Everything it starts can change nothing outside `C:\ProgramData\CookOS\oven`, the job lock and the hidden desktop below, whatever a folder's permissions say. This matters because game launchers leave their program folders open to every account |
| Hidden desktop ([desk.cs](../grill/desk.cs)) | Each SSH login gets a Windows desktop of its own that nobody sees. `desk.cs` lets its jobs open windows there, which Chrome needs even when headless. Your own desktop is in another session, out of reach |
| Network ([walls.cs](../grill/walls.cs) and Windows Firewall) | The internet over IPv4 only. Not the home network, the tailnet or anything listening on the Grill itself. GlazeWM listens there and takes a command that runs any program. So a job cannot use `localhost` |
| SSH | Only from Oven's Tailscale address, with no terminal and no port forwarding. Whatever it asks for starts through `desk.cs`, then `low.cs` |

Windows' own file sharing and ping run as the system and get past the network rules, so shares at home need their passwords.

After changing any of this, try it from Oven before trusting it: connect to `127.0.0.1:6123`, the router and the Mac, and write a file to `C:\ProgramData`. All four must fail. Then run the browser below, which must work.

**Setting it up:**

1. On Oven: `ssh-keygen -t ed25519 -N '' -C oven -f ~/.ssh/cook_grill_ed25519`, and add `Host grill` to `~/.ssh/config` with the Grill's name, `User oven` and that key. Copy the Grill's line from the Mac's `~/.ssh/known_hosts`.
2. On the Grill, as admin: `grill\ssh.ps1 -OvenKey '<the .pub line>' -OvenAddress <Oven's tailscale ip -4>`. After a change to these files, `cook update` there and then `grill\ssh.ps1` alone builds it all again with the same key.
3. In the Tailscale policy, add the grant, and change `tests` so that port is accepted and the rest still denied:

   ```json
   "grants": [ { "src": ["tag:t3os"], "dst": ["<the Grill's Tailscale IPv4>"], "ip": ["tcp:22"] } ]
   ```

The Proxmox firewall keeps Oven off the home network, so files travel through a Tailscale relay: fine for scripts and scenes, slow for large footage. The Pass shows that the Grill is taken, without the progress of Oven's job. To cut Oven off, remove the grant.

### Waking it

`cook grill run` on Oven wakes a sleeping Grill, once Oven has its hardware address: `cook wake --add grill <hardware address>`. `ipconfig /all` on the Grill shows it: use the port it is connected with.

The wake signal goes to every machine at home at once, on the address `255.255.255.255`. The Proxmox rules below only drop the home addresses themselves, so they should let it out without a new hole. **Not yet tried with the Grill asleep.** Nothing can come back that way: Oven still learns that the Grill is on over Tailscale. It cannot start a Grill that is shut down.

### A browser with a graphics card

Oven's own Chrome draws without one, so it cannot show how smooth a page is. Chrome on the Grill can. In a job folder of its own, not the repo:

1. Once, as a job: `npm init -y`, `npm i puppeteer-core @puppeteer/browsers`, then `npx @puppeteer/browsers install chrome@stable --path chrome`. It stays in the job's folder there until `cook grill clean`.
2. Start it from a Node script, as a job:

   ```js
   puppeteer.launch({ executablePath, pipe: true, userDataDir: path.resolve('profile'),
                      args: ['--no-sandbox', '--use-angle=d3d11', '--ignore-gpu-blocklist'] })
   ```

3. Jobs cannot use `localhost`. Send the built site along, open a made-up address such as `https://site.test/`, and answer its requests from disk with `page.setRequestInterception(true)`.

- **`--no-sandbox` is right here, and only here.** Chrome's sandbox cannot start inside the job's own. A page that breaks out of Chrome gets what every job there already has. So open only our own pages with it.
- `WEBGL_debug_renderer_info` should name the RTX 3060. If it says SwiftShader, the numbers mean nothing.
- There is no screen, so Chrome paces itself at 60 frames a second. Long frames are real, but it says nothing about 120 Hz screens, Safari or phones.

## Files from Pantry

Some projects need files too big for Git, such as film frames. Oven has no route to Pantry and must not get one: Pantry's backup of the Mac holds `.env` files and personal papers. The files are sent instead, from the Mac:

```sh
cook lend Developer/<project>
```

It copies that one folder from Pantry to the same path in Oven's home, and checks every file. The Mac passes it along without storing it, and Oven gets no key or address.

- Only single things inside `Developer` and `Media` can go. Files that look like secrets, `.git`, links and folders a command can rebuild stay behind.
- It never replaces anything on Oven. If Oven's copy has changed, move it aside there first.
- Pantry keeps the original. Changes made on Oven do not go back by themselves, and only the weekly VM backup holds them until you bring them back.
- To take it back: `ssh oven rm -r Developer/<project>`, after checking for changes worth keeping.

To bring back what changed on Oven, also from the Mac:

```sh
cook lend --back --dry-run Developer/<project>     # what would go
cook lend --back Developer/<project>
```

- It copies only new and changed files, and moves the ones they replace to `.versions` in Pantry. A file deleted on Oven stays in Pantry.
- If a file changed in Pantry too since it was lent, nothing is touched. Things lent before this existed have no record of that, so there Oven's version wins and the old one is in `.versions`.
- The Mac asks and Oven answers, so Oven still gets no key, address or way in. The Mac refuses anything outside that one folder, links, `.git` and files that look like secrets.
- What comes back was made by agents. Look at scripts before you run them on the Mac.

Lent so far: `Developer/hewillcook-film`, for the opening film of hewillcook.com.

## Steps

- [x] **Tailscale policy:** add `tag:t3os` under `tagOwners`, change the allow-all grant's source from `*` to `autogroup:member`, and add `tests` that deny `tag:t3os` every other machine.
- [x] **Installer:** build the ISO on Stove with `stick/build.sh`, with `T3CODE_CHANNEL=nightly` to match the Mac, `T3OS_INSTALL_PING=0` and no Wi-Fi password or Tailscale key. It still holds the SSH host key, so delete it after the install.
- [x] **Room:** Stove down to 8 GB (shut it down and start it again).
- [x] **VM:** `t3os`, 12 GB (ballooning minimum the same), 8 cores of type `host`, 150 GB on `local-lvm` with Discard, `vmbr0` with **Firewall** ticked.
- [x] **Firewall:** before first boot.
- [x] **First boot:** then `sudo tailscale up --operator="$USER" --advertise-tags=tag:t3os` and approve the link.
- [x] **Check both walls** from inside the VM. Then run `stick/desktop.sh t3os` from the Mac for the agent screens, and install `qemu-guest-agent`, which t3os does not include.
- [x] **Snapshot**, then its own weekly backup job to `freezer`.
- [x] **Sign in:** Claude, Codex, Antigravity, opencode, GitHub (fine-grained token), T3 Code. t3os has no Antigravity, so install it from `antigravity.google/cli/install.sh`, and link `~/.opencode/bin/opencode` into `~/.local/bin`. Never tick **Also link back** when linking computers.
- [x] **Skills and projects:** copy Stove's `~/.agents/skills` (with links from `~/.claude/skills`) and its Claude and Codex instructions, then clone repos into `~/Code` and `t3 project add` each. Nothing keeps the skills in sync.
- [ ] **Name:** `qm set <vmid> --name oven` in the Kitchen shell. In the VM, `sudo hostnamectl set-hostname oven`, change the old name in `/etc/hosts`, and `sudo tailscale set --hostname=oven`. On the Mac, rename the `t3os` SSH alias to `oven`. The steps above happened under the old name.
- [ ] **More room:** back up both. Stove gets `--memory 4096 --balloon 4096` and Oven `--memory 16384 --balloon 16384 --cores 12`, both with `qm set <vmid>`. Shut both down, then start them. A reboot from inside does not apply it.
- [ ] **20 GB:** after the [BIOS setting](stove-setup.md#later--give-the-kitchen-its-graphics-memory-back), `--memory 20480 --balloon 20480`.

## If Oven causes major problems

Shut Oven down, give Stove its memory (`--memory 16384 --balloon 16384`), and shut Stove down and start it. Projects then run there until Oven is fixed. Both do not fit at full size.

## Firewall

**Datacenter → Firewall → Options:** set **Input Policy** to `ACCEPT` first, then **Firewall** to `Yes`. With the default `DROP`, The Pass and the web page stop working over Tailscale.

Then in the Kitchen shell, with the VM's ID, the router's address and the home network filled in:

```sh
cat > /etc/pve/firewall/<vmid>.fw <<'EOF'
[OPTIONS]
enable: 1
dhcp: 1
policy_in: DROP
policy_out: ACCEPT

[RULES]
IN ACCEPT -p udp -dport 41641
IN SSH(ACCEPT) -source <home network>/24
OUT ACCEPT -dest <router> -p udp -dport 53
OUT ACCEPT -dest <router> -p tcp -dport 53
OUT DROP -dest 10.0.0.0/8
OUT DROP -dest 172.16.0.0/12
OUT DROP -dest 192.168.0.0/16
OUT DROP -dest 169.254.0.0/16
OUT DROP -dest ::/0
EOF
```

The last rule drops all IPv6, because other machines also have IPv6 addresses that change. The SSH rule is for setup: remove it once Tailscale works.

## GitHub

A fine-grained token on **all repositories**, with Contents, Pull requests and Issues read and write, and Actions read-only. New repos are covered without editing it. It has no **Administration**, so agents cannot create or delete repos (make the empty repo yourself), and no **Commit statuses** or **Workflows**.

`cookos` and `hewillcook.com` have a ruleset on the default branch: a change needs the check `approved` from GitHub Actions, and deletion and force pushes are refused. Other repos have no rule. The `usage-data` branch of `hewillcook.com` stays open, because the usage page publishes to it.

To merge on those two, click **Merge** on the pull request in The Pass, which approves it and merges it. On GitHub instead, open the pull request, click **Review deployments**, tick `approval`, **Approve and deploy**, then **Merge**. Nothing is deployed: GitHub only calls the button that. The check is the job in `.github/workflows/approve.yml`, which waits for the `approval` environment (required reviewer: the owner). A new commit needs a new approval. The token on t3os cannot approve, edit the environment or rule, or change workflow files.

To add another repo, create the `approval` environment with yourself as reviewer **first** (GitHub makes a missing one with no reviewer), then add the workflow and copy the ruleset.

## Cloudflare

`cook site` and `cook publish` work here with a limited key instead of a sign-in. [This link](https://dash.cloudflare.com/profile/api-tokens?permissionGroupKeys=%5B%7B%22key%22%3A%22workers_scripts%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22workers_routes%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22zone%22%2C%22type%22%3A%22read%22%7D%2C%7B%22key%22%3A%22dns%22%2C%22type%22%3A%22read%22%7D%5D&accountId=%2A&zoneId=all&name=t3os%20sites) opens Cloudflare with the right boxes filled in: Workers Scripts and Workers Routes to edit, Zone and DNS to read. Save it as `~/.config/cookos/cloudflare.env`, mode `600`:

```
CLOUDFLARE_API_TOKEN=<key>
CLOUDFLARE_ACCOUNT_ID=<account id>
```

- **It can** put up, change and delete any site in the account, hewillcook.com included. Those can be published again.
- **It cannot** read or change files in R2, email or DNS records directly. But a Worker can be connected to an R2 bucket without a separate permission, so someone who took over an agent could still reach Pantry's off-site backup that way. The files there are encrypted, so the danger is deletion, and Freezer holds the other copy.

**`cook publish` on Oven publishes only what is merged on `main`.** It downloads a fresh copy, builds it without the key in reach, uploads it and checks that the live home page is the new one. So the merge, which needs your approval, is also the approval to publish.

- That is a rule agents follow, not a wall: the key itself could replace the site with anything, as it says above.
- It stops if a blog post is online but not on `main`, because the Mac can publish a post it never pushed. Push it first.
- On the Mac, `cook publish` still publishes the checkout there as it is. Pull first, or it puts an older site back.

## Connected apps

A Claude or ChatGPT sign-in brings its connected apps with it, Gmail included. They are off here: `"disableClaudeAiConnectors": true` in `~/.claude/settings.json`, and `codex features disable apps`. Check with `claude mcp list` and `codex features list`.

## If something looks wrong

Shut the VM down in Proxmox. Then remove it from the Tailscale admin console and T3 Code, delete its GitHub token and its Cloudflare key, and sign it out of Claude, Codex, Antigravity and opencode.
