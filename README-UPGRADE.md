# Upgrade Pack for `aws-f1-static-site` (homelab-friendly, $0 hosting)

This pack gives you quick, resume-worthy upgrades **without paid AWS**:

- Local **Nginx** container serving the static site with compression & caching
- **Caddyfile** for internal domain + TLS (self-signed via `tls internal`)
- **Security headers** (HSTS, CSP, etc.) added at the edge (Caddy)
- **robots.txt** and **sitemap.xml** (plus a small generator script)
- **Web App Manifest** and **favicons** for better previews/installability
- A tiny **docker-compose.local.yml** to run everything

## Drop-in instructions

From your repo root (the folder that contains `website/`):
```bash
unzip ~/Downloads/aws-f1-freeman-upgrade-pack.zip -d .
git add Makefile README-UPGRADE.md diagnose_f1_container.py caddy local_nginx tools docker-compose.local.yml website/sitemap.xml website/index.html terraform/main.tf website/robots.txt website/manifest.webmanifest website/favicon.svg website/favicon.ico website/favicons
git commit -m "feat: homelab upgrade — nginx + caddy, security headers, sitemap/robots, manifest & favicons"
```

## How to run locally (no AWS)
```bash
# 1) Start Nginx locally (serves ./website)
docker compose -f docker-compose.local.yml up -d

# Nginx listens on 8081; check it:
curl -I http://localhost:8081

# 2) (Optional) Start Caddy as the front door with TLS + headers
#    Update the domain in caddy/Caddyfile first (e.g., f1.pizza or f1.lab)
docker run --rm -it --network host -v "$PWD/caddy/Caddyfile:/etc/caddy/Caddyfile:ro" caddy:2

# Now browse https://f1.pizza (or https://localhost if you point the Caddyfile there)
```

## Sitemap / Robots
```bash
python3 tools/gen_sitemap.py --site-url "https://f1.pizza" --root website
git add website/sitemap.xml website/robots.txt
git commit -m "chore: refresh sitemap and robots"
```

## Optional: add these to <head> in website/index.html
The viewport, icon, and manifest tags are already there. Replace the existing `<title>`.
```html
<title>AWS F1 Static Site – Formula 1 Homelab</title>
<meta name="description" content="A Formula 1–themed static site hosted on my homelab, fronted by Caddy with strong security headers.">
<meta property="og:title" content="AWS F1 Static Site – Formula 1 Homelab">
<meta property="og:description" content="A Formula 1–themed static site running on my homelab.">
<meta property="og:type" content="website">
<meta property="og:url" content="https://f1.pizza/">
<meta property="og:image" content="https://f1.pizza/favicons/favicon-512.png">
<meta name="twitter:card" content="summary">
```
