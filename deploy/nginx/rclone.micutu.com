# nginx vhost for rclone.micutu.com — Rclone VPS informational site
# Install: /etc/nginx/sites-available/rclone.micutu.com
#          symlinked from /etc/nginx/sites-enabled/rclone.micutu.com
# Needs:   snippets/security-headers-rclone.conf (this repo)
#          snippets/block-dotfiles.conf, conf.d/cloudflare-origin-guard.conf
#          ($from_cloudflare_origin), conf.d/cloudflare-realip.conf (host-wide)
#
# Traffic: Cloudflare edge -> cloudflared (catch-all ingress) ->
#          https://127.0.0.1:443 -> this server block (selected by Host).
#          No dedicated port and no tunnel rule are needed.
#
# Routing is an allowlist: only the files below are served; every other path
# is a 404 with the custom page, so dotfiles, backups or stray files placed in
# the web root can never be exposed by accident.
#
# Cache policy
#   /, /privacy, /terms/   no-cache (revalidate with ETag), no-transform
#   /assets/*, favicon     1 week (bump ?v= in the HTML when they change)
#   robots.txt, sitemap    1 hour

server {
    listen 443 ssl;
    listen [::]:443 ssl;
    http2 on;
    server_name rclone.micutu.com;

    include snippets/block-dotfiles.conf;

    # Only Cloudflare (and the local tunnel) may reach this origin.
    set $rclone_origin_allowed $from_cloudflare_origin;
    # Responses with an explicit body bypass error_page, so these stay short
    # plain text instead of nginx's stock pages.
    if ($rclone_origin_allowed = 0) {
        return 403 "Forbidden\n";
    }
    # Static site: nothing but GET/HEAD.
    if ($request_method !~ ^(GET|HEAD)$) {
        return 405 "Method Not Allowed\n";
    }

    root /var/www/rclone.micutu.com;
    default_type text/plain;
    autoindex off;
    charset utf-8;
    charset_types text/css text/plain text/xml application/javascript image/svg+xml;
    client_max_body_size 1k;
    # Dotfile denials (snippets/block-dotfiles.conf) look like any missing page.
    error_page 403 =404 /404.html;
    error_page 404 /404.html;
    log_not_found off;

    access_log /var/log/nginx/rclone.micutu.com.access.log combined_private;
    access_log /var/log/nginx/vhost-access.log vhost_extended;
    error_log  /var/log/nginx/rclone.micutu.com.error.log warn;

    gzip on;
    gzip_vary on;
    gzip_min_length 512;
    gzip_types text/css application/javascript image/svg+xml application/xml text/plain;

    location = / {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "no-cache, no-transform" always;
        try_files /index.html =404;
    }
    location = /privacy {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "no-cache, no-transform" always;
        try_files /privacy.html =404;
    }
    location = /terms/ {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "no-cache, no-transform" always;
        try_files /terms.html =404;
    }

    # Canonical URLs only.
    location = /index.html        { return 301 /; }
    location = /privacy.html      { return 301 /privacy; }
    location = /privacy/          { return 301 /privacy; }
    location = /terms             { return 301 /terms/; }
    location = /terms.html        { return 301 /terms/; }
    location = /terms/index.html  { return 301 /terms/; }

    location = /404.html {
        internal;
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "no-cache, no-transform" always;
    }

    location ^~ /assets/ {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "public, max-age=604800, no-transform" always;
        try_files $uri =404;
    }
    location = /favicon.svg {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "public, max-age=604800, no-transform" always;
    }
    location = /robots.txt {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "public, max-age=3600" always;
    }
    location = /sitemap.xml {
        include snippets/security-headers-rclone.conf;
        add_header Cache-Control "public, max-age=3600" always;
    }

    # Everything else does not exist.
    location / {
        return 404;
    }

    # Responses produced at server level (403/405 above) get the headers too.
    include snippets/security-headers-rclone.conf;
    add_header Allow "GET, HEAD" always;

    ssl_certificate     /etc/letsencrypt/live/rclone.micutu.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/rclone.micutu.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_session_cache shared:rclone_tls:1m;
    ssl_session_timeout 1d;
    ssl_session_tickets off;
}

server {
    listen 80;
    listen [::]:80;
    server_name rclone.micutu.com;

    # Certificate renewal (certbot --webroot); the tunnel sends ACME paths to :80.
    location ^~ /.well-known/acme-challenge/ {
        root /var/www/letsencrypt;
        default_type "text/plain";
        try_files $uri =404;
    }

    location / {
        return 301 https://$host$request_uri;
    }
}
