# Rclone VPS — Minimal OAuth Application Website

Public-facing informational website and privacy policy for the **Rclone VPS** Google Drive OAuth 2.0 application, supporting personal, client-side encrypted backups managed by `rclone`.

- **Homepage:** `https://rclone.micutu.com/`
- **Privacy Policy:** `https://rclone.micutu.com/privacy`
- **Terms of Service:** `https://rclone.micutu.com/terms/`
- **Authorized Domain:** `micutu.com`

---

## 1. Project Purpose

This website satisfies Google Cloud OAuth verification and compliance guidelines by providing:
1. A legitimate, publicly accessible homepage explaining the personal, non-commercial nature of the integration.
2. An accurate, comprehensive privacy policy documenting data access scopes (`https://www.googleapis.com/auth/drive`), local token storage on the VPS, client-side encryption via `rclone crypt`, retention, deletion, and the mandatory Google API Services User Data Policy / Limited Use disclosure statement.
3. Strict isolation from the private backup workflows, VPS configuration files, and existing production services.

---

## 2. Technology Stack

- **Markup & Styling:** Semantic HTML5, modern CSS3 (custom properties, system fonts, dark/light theme support, responsive grid/flexbox layouts, `prefers-reduced-motion` compliance).
- **Client Scripting:** Minimal vanilla JavaScript (~1 KB) for the optional theme toggle with `localStorage` persistence. The site remains fully functional with JavaScript disabled.
- **Assets:** Inline and vector SVGs only. Zero external CDNs, fonts, or third-party trackers.
- **Web Server:** Existing system NGINX instance (`/etc/nginx`).
- **Transport / Edge:** Cloudflare Edge + locally managed Cloudflare Tunnel (`cloudflared`).

---

## 3. Project Structure

```text
rclone/
├── README.md                                  # Project and operational documentation
├── site/                                      # Static site source files
│   ├── index.html                             # Homepage (Hero, About, Privacy & Security, Footer)
│   ├── privacy.html                           # Full Privacy Policy with Limited Use disclosure
│   ├── terms.html                             # Terms of Service (usage scope, disclaimers, liability)
│   ├── 404.html                               # Minimal, hardened 404 error page
│   ├── robots.txt                             # Crawler directives (allows all, links sitemap)
│   ├── sitemap.xml                            # XML sitemap covering /, /privacy, and /terms/
│   ├── favicon.svg                            # Vector site icon
│   └── assets/
│       ├── style.css                          # Unified stylesheet (dark/light themes)
│       └── theme.js                           # Vanilla JS theme switcher
├── deploy/
│   └── nginx/
│       ├── rclone.micutu.com                  # NGINX virtual host configuration
│       └── security-headers-rclone.conf       # Dedicated strict security headers & CSP
└── scripts/
    └── deploy.sh                              # Idempotent static file deployment script
```

---

## 4. Deployment Architecture

```
Internet (Visitor / Google Reviewer)
               │
               ▼  HTTPS (443)
       Cloudflare Edge (*.micutu.com)
               │
               ▼  Encrypted Tunnel
       cloudflared client (Host loopback)
               │
               ▼  Catch-all loopback transit (https://127.0.0.1:443)
        Local NGINX Service
        ├── Cloudflare Origin Guard check ($from_cloudflare_origin)
        ├── Server block matching Host: rclone.micutu.com
        └── Root: /var/www/rclone.micutu.com (0755, root:root)
```

- **Cloudflare Tunnel:** The host runs `cloudflared` using a local configuration (`/etc/cloudflared/config.yml`). The tunnel's default ingress rule forwards traffic to `https://127.0.0.1:443`, allowing NGINX to route dynamically by the `Host` header. No tunnel modification or daemon restart is required.
- **NGINX Virtual Host:** `/etc/nginx/sites-available/rclone.micutu.com` (symlinked into `sites-enabled/`).
- **Security Headers:** `/etc/nginx/snippets/security-headers-rclone.conf` enforces strict Content-Security-Policy (`default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; frame-ancestors 'none'`), HSTS, X-Content-Type-Options, X-Frame-Options, and referrer policy.
- **Origin Guard:** Direct requests to the VPS public IP attempting to bypass Cloudflare edge are blocked (`403 Forbidden`).
- **TLS Certificate:** Let's Encrypt certificate obtained via Certbot webroot mode (`/etc/letsencrypt/live/rclone.micutu.com/`). Automatic renewals are handled by the systemd `certbot.timer` with the existing deploy hook reloading NGINX.

---

## 5. Operations & Updates

### Deploying File Changes

The repository `site/` folder is the single source of truth. To push static content changes to the live web root:

```bash
./scripts/deploy.sh
```

This synchronizes `site/` to `/var/www/rclone.micutu.com/` using `rsync`, setting ownership to `root:root` with directory permissions `0755` and file permissions `0644`. Because files are static, NGINX does not require a reload for HTML, CSS, or JS changes.

### Updating the Homepage

Edit `site/index.html` and run `./scripts/deploy.sh`. If modifying asset links, bump the cache-busting query parameter (e.g. `?v=YYYYMMDD`).

### Updating the Privacy Policy

1. Edit `site/privacy.html`.
2. Update the `<time datetime="YYYY-MM-DD">` element in the "Last updated" section.
3. Ensure the mandatory Google API Services Limited Use disclosure statement in Section 8 remains intact.
4. Run `./scripts/deploy.sh`.

### Updating the Terms of Service

1. Edit `site/terms.html`.
2. Update the `<time datetime="YYYY-MM-DD">` element in the "Last updated" section.
3. Run `./scripts/deploy.sh`.

### Updating NGINX Configuration

If updating `deploy/nginx/rclone.micutu.com` or `deploy/nginx/security-headers-rclone.conf`:

```bash
sudo cp deploy/nginx/security-headers-rclone.conf /etc/nginx/snippets/security-headers-rclone.conf
sudo cp deploy/nginx/rclone.micutu.com /etc/nginx/sites-available/rclone.micutu.com
sudo nginx -t
sudo systemctl reload nginx
```

---

## 6. Validation & Testing

Verify that the site and routes respond as expected:

```bash
# Verify homepage
curl -sI https://rclone.micutu.com/ | grep -E 'HTTP/|content-type|content-security-policy'

# Verify privacy policy
curl -sI https://rclone.micutu.com/privacy | grep -E 'HTTP/|content-type'

# Verify terms of service and canonical redirect
curl -sI https://rclone.micutu.com/terms/ | grep -E 'HTTP/|content-type'
curl -sI https://rclone.micutu.com/terms | grep -E 'HTTP/|location'

# Verify redirects and 404 handling
curl -sI https://rclone.micutu.com/index.html | grep -E 'HTTP/|location'
curl -sI https://rclone.micutu.com/nonexistent | grep 'HTTP/'

# Verify HTTP to HTTPS redirect
curl -sI http://rclone.micutu.com/ | grep -E 'HTTP/|location'

# Verify origin guard (should return 403 when hitting public IP directly)
curl -sk --resolve rclone.micutu.com:443:185.254.97.77 https://rclone.micutu.com/
```

To run the automated browser test suite (verifying zero accessibility violations, dark/light theme switching, and zero console errors):

```bash
node /home/micu/.gemini/antigravity-cli/brain/1348eba6-ecfd-468e-ad74-48753643bcc9/scratch/browser-check.js
```

---

## 7. Rollback Procedure

To roll back the deployment without affecting any other site:

1. **Disable the NGINX vhost:**
   ```bash
   sudo rm -f /etc/nginx/sites-enabled/rclone.micutu.com
   sudo nginx -t
   sudo systemctl reload nginx
   ```
   *(Traffic for `rclone.micutu.com` will immediately fall back to the default catch-all redirect to `https://micutu.com/`)*

2. **Clean up configuration and files (optional):**
   ```bash
   sudo rm -f /etc/nginx/sites-available/rclone.micutu.com
   sudo rm -f /etc/nginx/snippets/security-headers-rclone.conf
   sudo rm -rf /var/www/rclone.micutu.com
   ```

---

## 8. Remaining Manual Google OAuth Steps

The website is live and ready for Google OAuth submission. The following steps must be completed in the [Google Cloud Console](https://console.cloud.google.com/apis/credentials/consent):

1. **Authorized Domains:** Ensure `micutu.com` is listed under **Authorized domains** (verified in Google Search Console).
2. **App Information:**
   - **App name:** `Rclone VPS`
   - **User support email:** Choose your authorized email address.
   - **Application home page:** `https://rclone.micutu.com/`
   - **Application privacy policy link:** `https://rclone.micutu.com/privacy`
   - **Application terms of service link:** `https://rclone.micutu.com/terms/`
3. **Developer Contact Information:** Enter your contact email.
4. **Scopes:** For personal rclone backups requiring full access, select `https://www.googleapis.com/auth/drive`.
5. **Publishing Status / Verification:**
   - For strictly personal use under 100 test users, keep the app in **Testing** mode (or unverified External mode) and approve the access consent on your account. Note that tokens in testing mode expire every 7 days.
   - If submitting for formal verification, Google Trust & Safety will inspect `https://rclone.micutu.com/` and `https://rclone.micutu.com/privacy`, specifically checking domain ownership, clear app description, and the Limited Use disclosure.
