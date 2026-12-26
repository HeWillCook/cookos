# House Rules

Where everything lives in CookOS, and why. People and agents both follow this.

**Status:** agreed in December 2026. Projects live in `~/Developer` now. Brain is still in `~/Documents`, and finished work waits in `~/Documents/To Pantry`. Nothing here is permission to move or delete files.

## The idea

Place things by how they behave, then by subject. An essay, a repo and a video need different syncing and backup, even when they belong to the same class.

1. **Everything has one home.** Any other copy is only a copy.
2. **Each folder syncs one way.** Git, Syncthing and iCloud never manage the same files.
3. **Machines are replaceable. Data is not.**
4. **Things end.** Finished work leaves the workspace.
5. **Public never touches private.**

## The homes

| Home | What it holds | How it syncs |
| --- | --- | --- |
| `~/Developer/<project>` | Things I'm building | GitHub |
| `~/School/<term>/<course>` | Things I have to turn in | Syncthing; Git for `code/` |
| `~/Brain` | Things I've learned | GitHub for notes; Syncthing for `raw/` |
| `~/Documents` | Personal and official papers | iCloud |
| `~/Downloads`, `~/Desktop` | Things I haven't sorted | Nothing; cleared weekly |
| Pantry | Finished work and large media | Backed up to Freezer and off-site |

Apps that manage their own library, such as Photos, keep it. T3 worktrees, dependencies and build output are disposable: they are never synced, archived or backed up.

## The layout

```text
The Counter (Mac)                     a small working set
~/
├── Developer/                        one folder per project, no subfolders
│   ├── cookos/
│   └── <project>/
├── School/
│   └── 2027-spring/                  only the current term
│       └── <course>/
│           ├── work/
│           └── code/
├── Brain/
│   ├── raw/                          slides, readings, originals
│   ├── wiki/                         notes
│   ├── planner/
│   └── daily/
├── Documents/                        iCloud
│   ├── Career/
│   ├── Records/                      transcripts, forms, IDs, contracts
│   ├── Church/
│   └── Voice2File/                   apps may keep a folder here
└── Downloads/                        inbox
    └── From Pantry/                  borrowed media

Stove                                 same paths, only what it is working on
~/
├── Developer/
└── School/2027-spring/

Pantry                                everything finished
├── Library/                          what `cook find` searches
│   ├── School/2026-fall/<course>/
│   ├── Developer/<old project>/
│   └── Media/                        recordings, screenshots, music
├── Sync/                             live Syncthing copies, never the archive
│   ├── School/
│   └── Brain-raw/
├── Backups/Counter/
└── Services/<service>/

Freezer                               copies of Pantry and the VMs
```

Terms are `YYYY-spring`, `YYYY-summer` or `YYYY-fall`. Courses look like `CS-3210`. If a folder needs many levels, search for things instead.

## Where does this go?

Take the first yes.

1. Can a command rebuild it? **Nowhere.** Don't sync it or back it up.
2. Is it finished, or a large recording? **Pantry**
3. Do I turn it in for a class? **School**, even if it's code.
4. Am I building it? **Developer**
5. Is it a note, or a source I'm learning from? **Brain**
6. Is it a personal or official paper? **Documents**

Church, clubs and jobs follow the same rules: papers in Documents, large media in Pantry, software in Developer. If something fits nowhere twice, change these rules instead of making a junk folder.

## Developer

- Every project gets a private GitHub repo on its first day. Unpushed work exists on one machine.
- The folder name matches the repo name.
- The Counter and Stove each have their own clone. Git moves work between them.
- Local databases and `.env` files are not in Git. Keep secrets in a password manager, and back up any local data that matters.

## School

```text
~/School/2027-spring/<course>/
  work/     assignments, drafts and what was submitted
  code/     class repos
```

- Syncthing skips every `code/` folder. That ignore rule must be set on each machine, because Syncthing doesn't sync its ignore file.
- Slides and readings go in `~/Brain/raw/school/<course>`. Notes go in `~/Brain/wiki/school/<course>`.
- Agents explain and review. They don't write graded work unless the course policy allows it.
- Those rules live in `~/School`. T3 worktrees sit outside it and won't pick them up, so work in class checkouts directly.
- When a term ends, its folder moves to Pantry.

## The machines

The Beelink has 32 GB of memory, a 1 TB internal drive (LVM-Thin) and a separate 1 TB SSD for backups. Follow [remote/stove-setup.md](remote/stove-setup.md) to bring up The Kitchen, Stove, Pantry and Freezer.

| Machine | Job | Memory | Virtual cores | Disk | If it dies |
| --- | --- | --- | --- | --- | --- |
| **Oven** | Projects, and agents working by themselves. Runs t3os. See [remote/t3os.md](remote/t3os.md) | 16 GB, then 20 GB | 12 | 150 GB | Rebuild it, then clone again |
| **Stove** | Hands-on work the Mac shouldn't have to hold: school, Docker, labs | 4 GB | 4 | 200 GB | Rebuild it, then clone again |
| **Pantry** | Files, archives and private services | 4 GB | 2 | 300 GB | Restore from Freezer or off-site |

**Project work goes to Oven. Hands-on work goes to Stove.** On Oven, agents have full control and can reach nothing else at home, apart from [sending GPU jobs to the Grill](remote/t3os.md#gpu-jobs-on-the-grill). Stove can reach Pantry, so school files sync there even while the Mac sleeps, and a bad day on Oven cannot touch homework. If a class needs heavier containers, give Stove 8 GB for the term and Oven 4 GB less. The Pass treats a VM with **Start at boot** off as off on purpose.

- **Memory** is reserved for a VM while it runs. The built-in graphics hold back 4 GB until the [BIOS setting](remote/stove-setup.md#later--give-the-kitchen-its-graphics-memory-back) is lowered, so about 28 GB can be used until then. That setting is what takes Oven from 16 to 20 GB. Leave 2 to 3 GB for Proxmox.
- **Cores** are shared. The chip has 8 cores and 16 threads, and an idle VM leaves its share to the others. Pantry gets twice the usual priority (`qm set <vmid> --cpuunits 200`), so agents cannot slow down files and backups.
- **Disks** start small, because growing a virtual disk is easy and shrinking one isn't.

- **Oven** keeps repos in `~/Code` and holds no personal files or schoolwork.
- **Stove** uses the same `~/Developer` and `~/School` paths as the Mac, and syncs `~/School` through Pantry.
- **Pantry** is the always-on Syncthing hub.
- **Public sites** run on Cloudflare, not at home. `cook site up <folder> <address>` puts one online. See [Public sites](#public-sites).
- **Risky labs** get a throwaway VM with no access to the others.

## Public sites

Nothing at home is open to the internet. Cloudflare serves every public site, so there is no server to patch and a power cut here takes nothing down.

- **Plain sites** (HTML, or the output folder of a build) go up with `cook site up <folder> <address>`. The address can be any name under a domain in the Cloudflare account.
- **hewillcook.com** has its own setup and goes up with `cook publish`: from Oven what is merged on `main`, from the Mac its checkout as it is.
- **Everything in the folder becomes public.** Personal data goes up only if it is encrypted first, as the family tree is.
- **Something that must run all the time,** such as a bot or a game server, does not fit there. If one is ever worth hosting at home, give it a new 1 GB VM that cannot reach the other machines.

## Crossing between machines

Pantry's Library is a library, and the Counter holds what is checked out. Paths match on both sides, so nobody picks a destination.

| To | Use |
| --- | --- |
| Find something in Pantry and bring it here | `cook find <words>`, then Enter |
| Put something away | `cook store <path>` |
| See what is out, and what is saved elsewhere | `cook counter` |
| Continue work on Stove | `cook stove`, or push and pull |
| Continue a project on Oven | T3 thread handoff, or push and pull |
| Give Oven files too big for Git | `cook lend <path>` |
| Bring its changes to them back to Pantry | `cook lend --back <path>` |

- `cook store` copies, checks every file, then moves the Mac copy to the Trash. Empty the Trash after the next backup.
- It stops when both copies changed. Replaced files are kept in Pantry's `.versions`.
- Projects are never copied to Stove. Git carries the changes.
- `Library` and `Sync` stay separate, because a deletion spreads through Syncthing. An archive inside a synced folder would be deleted along with the Mac copy.

## Backups

Syncing is not backup: a deletion syncs too.

| Copy | Where | Protects against |
| --- | --- | --- |
| 1 | The working copy | Nothing |
| 2 | **Freezer**, the 1 TB SSD | Mistakes, or a dead internal drive |
| 3 | **Off-site**, encrypted | Theft, fire, or losing the whole box |

- **The Counter to Pantry, daily:** Developer, School, Brain and app settings, including uncommitted work. `cook backup` does it.
- **Pantry to Freezer, nightly.** Stove and Oven get weekly VM backups. Give each VM its own Proxmox backup job so The Pass tracks every VM's last good backup individually.
- **Pantry to off-site, nightly:** only what can't be replaced.
- Freezer connects to the Proxmox host. Stove and Oven never see it.
- The off-site password also lives somewhere other than these machines. Without it, the backup can't be opened.
- A backup counts once a file has been restored from it. Test one each term.

**An original can be deleted only after both backup copies have been checked.**

## The rhythm

- **New project:** start it in T3, in Developer, with a GitHub repo.
- **New class:** make the course folder and clone its repo into `code/`.
- **Weekly, in the Sunday review:** empty Downloads and Desktop. Run `cook counter`, commit or push anything marked •, and store what is finished.
- **End of term:** `cook store` the term, check the backups, then start clean.
