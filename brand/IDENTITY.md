# Will Cook / HeWillCook / CookOS — Final Brand Specification

Locked visual and professional identity system uniting **Will Cook** (author & engineer), **HeWillCook** (public domain & handle), and **CookOS** (personal computing & self-hosted infrastructure).

---

## 1. Brand Architecture

| Layer | Name | Role |
| --- | --- | --- |
| **Person** | **Will Cook** | Resumes, essay bylines, email display name, LinkedIn, conference bios |
| **Public Handle & Home** | **HeWillCook** / `hewillcook.com` | Primary domain, GitHub (`github.com/HeWillCook`), social handle (`@HeWillCook`), email domain |
| **Systems & Infrastructure** | **CookOS** | Daily Mac (`The Counter`), Proxmox (`The Kitchen`), Ubuntu dev (`Stove`), public web host (`Oven`), storage (`Pantry`), monitoring (`The Pass`), agent interface (`Sous`) |

---

## 2. Locked Mark Suite (`D3.0 Layered Cuff`)

Sharp `WC` cutout chef hat with two crown pleat notches, a thin Cool Steel trim seam, and a split Swiss Scarlet + Electric Cobalt pilot cuff:

- **Primary App / Avatar Mark (Dark):** [brand/logos/hewillcook-mark.svg](logos/hewillcook-mark.svg)
- **Transparent / Favicon Mark:** [brand/logos/hewillcook-mark-bare.svg](logos/hewillcook-mark-bare.svg)
- **Light Paper / Resume Mark:** [brand/logos/hewillcook-mark-light.svg](logos/hewillcook-mark-light.svg)
- **Single-Ink Monochrome Mark:** [brand/logos/hewillcook-mark-mono.svg](logos/hewillcook-mark-mono.svg)
- **Horizontal Lockup (`HeWillCook`):** [brand/logos/hewillcook-lockup.svg](logos/hewillcook-lockup.svg)

---

## 3. Locked Wallpaper & Production Export Kit

- **Wallpaper (`2880×1864`, Chip City):** [counter/Chip-City.png](../counter/Chip-City.png), made by [s_city.py](wallpapers/src/s_city.py). [counter/Chip-City-Wide.png](../counter/Chip-City-Wide.png) (`2880×1620`) is the same render cropped for the Grill's screens. All 14 render scripts live in [wallpapers/src](wallpapers/src) so any alternate can be re-rendered on demand.
- **Banner and share card background (C3 Stepped Steel Terraces):** [brand/wallpapers/stepped-steel-terraces.svg](wallpapers/stepped-steel-terraces.svg) (regenerates banners, icons, and an optional 4K Stepped Steel render via `export-brand-kit.swift`)
- **Interactive Multi-Use-Case Lookbook:** [brand/showcase.html](showcase.html)
- **Regenerate the production exports and Stepped Steel anytime:** `swift brand/scripts/export-brand-kit.swift`. Chip City has [its own scripts](wallpapers/src/README.md).
- **Production Exports (`brand/exports/`):**
  - Favicons & app icons: `favicon.ico` (`16/32/48px`), `favicon-16.png`, `favicon-32.png`, `apple-touch-icon.png` (`180×180`), `icon-192.png`, `icon-512.png`, `email-mark-128.png`
  - Avatars: `avatar-dark-1024.png`, `avatar-light-1024.png`
  - Banners (C3 Stepped Steel Terraces): `banner-linkedin-1584x396.png`, `banner-x-1500x500.png`, `banner-github-1280x320.png`
  - OpenGraph share card (C3 Stepped Steel Terraces): `og-default-1200x630.png`
- **Drop-in Templates (`brand/templates/`):**
  - HTML email signature: [brand/templates/email-signature.html](templates/email-signature.html)
  - GitHub profile README: [brand/templates/github-profile-README.md](templates/github-profile-README.md)

---

## 4. Locked Palette: Precision Forge (70 / 20 / 10)

| Tier | Token | Hex | Role |
| --- | --- | --- | --- |
| **Base (70%)** | Soot | `#101215` | Canvas, terminal, Neovim editor, wallpaper base |
| **Base (70%)** | Carbon | `#181B20` | Elevated cards, Control Center, Neo-tree, tmux bar |
| **Base (70%)** | Raised / Line | `#232830` / `#2D343E` | Active panels, subtle dividers, borders |
| **Base (70%)** | Chalk / Ash | `#F1F3F5` / `#8D97A6` | Primary ink, logo dome / muted copy |
| **Brand Duo (20%)** | **Swiss Scarlet** | `#E84438` | Primary heat, Counter badge, cursor, active workspace, cuff lead |
| **Brand Duo (20%)** | **Cool Steel** | `#9BB4CE` | Brushed stainless structure, paths, strings, Kitchen host, cuff seam |
| **Semantic Trio (10%)** | **Electric Cobalt** | `#4F8DFF` | Functions, Stove badge, links, active pane outline, split pilot tab |
| **Semantic Trio (10%)** | **Frost Cyan** | `#68C7E8` | Types, Oven badge, active tmux window, live status |
| **Semantic Trio (10%)** | **Muted Violet** | `#9B8AFF` | Code keywords, Pantry badge, secondary writing tags |
| **Status Pair** | **Patina** | `#5FC295` | Added lines, passing checks, clean repositories, executables |
| **Status Pair** | **Brass** | `#F0B84A` | Changed lines, warnings, low disk space |

In terminals and the editor, Scarlet marks errors and deletions. Patina and Brass are for status only, never decoration.

---

## 5. Typography

- **Display / Headings:** `Space Grotesk` (700 / 600, `-0.025em` tracking)
- **Long-Form Essays:** `Newsreader` (400 / italic, generous line-height for effortless reading)
- **UI Body:** `Plus Jakarta Sans` (400 / 500 / 600)
- **Code & System Metadata:** `JetBrains Mono` (or `Hack Nerd Font Mono` in Ghostty)

---

## 6. Professional Domain, Email & Hosting Blueprint

- **Domain:** Register `hewillcook.com` via Cloudflare Registrar or Porkbun (optional `301` redirect from `willcook.dev`).
- **Website & Blog (Oven):** Plain Markdown essays + RSS compiled via **Astro** or **Hugo**, served from **Oven** with **Caddy** behind a **Cloudflare Tunnel**.
- **Business Email:** Custom-domain email on **Fastmail** or **Migadu** with **SPF, DKIM, and DMARC** configured in DNS (never self-host outbound SMTP from a residential IP):
  - `will@hewillcook.com` — primary correspondence (`Will Cook`)
  - `hello@hewillcook.com` — blog footer & public inquiries
  - `ops@hewillcook.com` — registrar, SSL, Proxmox, and Oven alerts
