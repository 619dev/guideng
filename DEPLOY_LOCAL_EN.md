# Guideng Local Deployment Guide

This guide explains how to deploy Guideng on your own server: run the backend with Docker Compose, install Nginx on the host as a reverse proxy, and issue an HTTPS certificate for your domain.

Recommended layout:

- `server`: started by Docker Compose and exposed on host port `8080`.
- `client`: not started by Docker Compose for this local deployment flow. You can deploy it separately as a static site, package it into a mobile app shell, or host it through another web service.
- `nginx`: installed on the host and reverse proxies `/api/` and `/health` to `127.0.0.1:8080`.
- `HTTPS`: issued with Certbot.

[中文部署指南](DEPLOY_LOCAL.md)

## 1. Prepare the Server

Install:

- Docker
- Docker Compose
- Nginx
- Certbot

On Debian/Ubuntu:

```bash
sudo apt update
sudo apt install -y nginx certbot python3-certbot-nginx
```

Install Docker from the official Docker documentation. After installation, verify the commands:

```bash
docker --version
docker compose version
nginx -v
certbot --version
```

## 2. Prepare the Project Directory

Place the project on the server, for example:

```bash
cd /opt
sudo git clone <your-repo-url> guideng
cd /opt/guideng
```

If you are not using Git, upload the whole project directory to the server.

## 3. Edit Docker Compose

For this local deployment flow, delete the `client` section from `docker-compose.yml` and keep both the `server` and `mysql` services.

Remove a section similar to this:

```yaml
  client:
    image: facilisvelox/guideng-client:latest
    pull_policy: always
    ports:
      - "3000:80"
    depends_on:
      - server
```

After removal, `docker-compose.yml` should look similar to this:

```yaml
services:
  server:
    image: facilisvelox/guideng-server:latest
    pull_policy: always
    environment:
      GUIDENG_TOKEN: ${GUIDENG_TOKEN:-}
      GUIDENG_ADMIN_PASSWORD: ${GUIDENG_ADMIN_PASSWORD:-}
      GUIDENG_ADMIN_PATH: ${GUIDENG_ADMIN_PATH:-/admin}
      GUIDENG_BIND: 0.0.0.0:8080
      GUIDENG_DATABASE_URL: mysql://guideng:guideng@mysql:3306/guideng
      GUIDENG_LOG_PATH: /data/guideng.log
      GUIDENG_CORS_ORIGINS: ${GUIDENG_CORS_ORIGINS:-*}
      GUIDENG_AMAP_WEB_JS_API_KEY: ${GUIDENG_AMAP_WEB_JS_API_KEY:-}
      GUIDENG_AMAP_WEB_JS_SECURITY_CODE: ${GUIDENG_AMAP_WEB_JS_SECURITY_CODE:-}
      GUIDENG_AMAP_ANDROID_KEY: ${GUIDENG_AMAP_ANDROID_KEY:-}
      GUIDENG_AMAP_IOS_KEY: ${GUIDENG_AMAP_IOS_KEY:-}
    volumes:
      - guideng-data:/data
    ports:
      - "8080:8080"
    depends_on:
      mysql:
        condition: service_healthy

  mysql:
    image: mysql:8.4
    environment:
      MYSQL_DATABASE: guideng
      MYSQL_USER: guideng
      MYSQL_PASSWORD: guideng
      MYSQL_ROOT_PASSWORD: ${GUIDENG_MYSQL_ROOT_PASSWORD:-change-this-root-password}
    volumes:
      - guideng-mysql:/var/lib/mysql
      - ./server/init.sql:/docker-entrypoint-initdb.d/001-guideng.sql:ro
    healthcheck:
      test: ["CMD-SHELL", "mysql -h 127.0.0.1 -uguideng -pguideng guideng -e 'SELECT 1 FROM devices LIMIT 1' --silent"]
      interval: 5s
      timeout: 5s
      retries: 20

volumes:
  guideng-data:
  guideng-mysql:
```

## 4. Set the Token and Admin Console

It is recommended to set a fixed token manually:

```bash
export GUIDENG_TOKEN='replace-with-a-long-random-token'
```

If `GUIDENG_TOKEN` is not set, the server generates a 128-character random token on startup and writes it to the log. In Docker, the log path defaults to `/data/guideng.log` inside the data volume.

For the admin console, set a strong password and a hard-to-guess path:

```bash
export GUIDENG_ADMIN_PASSWORD='replace-with-a-strong-admin-password'
export GUIDENG_ADMIN_PATH='/admin-your-random-path'
```

If `GUIDENG_ADMIN_PASSWORD` is not set, the server generates an admin password and writes it to the log. `GUIDENG_ADMIN_PATH` defaults to `/admin`.

View startup logs:

```bash
docker compose logs server
```

You can also enter the container and inspect `/data/guideng.log`.

## 5. Start the Backend

```bash
docker compose up -d
```

Check container status:

```bash
docker compose ps
```

Check the backend health endpoint:

```bash
curl http://127.0.0.1:8080/health
```

Expected response:

```json
{"name":"guideng","ok":true}
```

## 6. Configure Host Nginx Reverse Proxy

The project root includes `nginx.conf`. If you want to use it as the main Nginx configuration:

```bash
sudo cp nginx.conf /etc/nginx/nginx.conf
sudo nginx -t
sudo systemctl reload nginx
```

The recommended approach is to create a site file instead, so you do not overwrite the system Nginx main config.

Create a site file:

```bash
sudo nano /etc/nginx/sites-available/guideng.conf
```

Paste the following config and replace `example.com` with your domain:

```nginx
server {
  listen 80;
  server_name example.com;

  client_max_body_size 2m;

  location /health {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  }

  location /api/ {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  }

  location /admin-your-random-path {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  }
}
```

If you use the default admin path `/admin`, change `location /admin-your-random-path` to `location /admin`. If you set another `GUIDENG_ADMIN_PATH`, the Nginx path must match it.

Enable the site:

```bash
sudo ln -s /etc/nginx/sites-available/guideng.conf /etc/nginx/sites-enabled/guideng.conf
sudo nginx -t
sudo systemctl reload nginx
```

Test the reverse proxy:

```bash
curl http://example.com/health
```

## 7. Configure DNS

In your domain provider dashboard, add a DNS record:

- Type: `A`
- Host: for example `guideng` or `@`
- Value: your server public IPv4 address

If your server has IPv6, you can also add:

- Type: `AAAA`
- Value: your server public IPv6 address

After DNS propagation, verify:

```bash
ping example.com
```

Or:

```bash
dig example.com
```

## 8. Issue an HTTPS Certificate

Mobile browsers usually require HTTPS to grant location permission, so HTTPS is recommended for production use.

Use Certbot to issue a certificate and update Nginx automatically:

```bash
sudo certbot --nginx -d example.com
```

For a subdomain:

```bash
sudo certbot --nginx -d guideng.example.com
```

Follow the prompts, enter your email, accept the terms, and choose whether to redirect HTTP to HTTPS. Enabling redirect is recommended.

After issuance, test:

```bash
curl https://example.com/health
```

Check automatic renewal:

```bash
sudo certbot renew --dry-run
```

## 9. Configure the Client

When logging in from the client, use:

- Server URL: `https://example.com`
- Token: your `GUIDENG_TOKEN`, or the token generated by the server and written to the log

The login page only asks for the server URL and token, and requires accepting the privacy rules and license agreement.

If the web client is deployed on another domain, set `GUIDENG_CORS_ORIGINS` to the client origin:

```bash
GUIDENG_CORS_ORIGINS=https://app.example.com docker compose up -d
```

For multiple origins, separate them with commas:

```bash
GUIDENG_CORS_ORIGINS=https://app.example.com,https://www.example.com docker compose up -d
```

## 10. Use the Admin Console

The admin console URL is:

```text
https://example.com/admin-your-random-path
```

If you use the default path, it is `https://example.com/admin`. The password is `GUIDENG_ADMIN_PASSWORD`; if you did not set it manually, copy the generated admin password from the server log.

The admin console supports Chinese and English. Click the `English` / `中文` button in the upper right, or open:

```text
https://example.com/admin-your-random-path?lang=zh
https://example.com/admin-your-random-path?lang=en
```

The admin console can view devices, delete location records, delete devices, manually clean up inactive devices, and configure automatic cleanup by day count. Saving an empty automatic cleanup value disables automatic cleanup.

## 11. Common Maintenance Commands

View logs:

```bash
docker compose logs -f server
```

Restart the backend:

```bash
docker compose restart server
```

Pull and update:

```bash
docker compose pull server
docker compose up -d
```

Back up MySQL data (the output file is written to the current directory):

```bash
docker compose exec -T mysql mysqldump -uguideng -pguideng --single-transaction guideng > guideng.sql
```

Stop the service before restoring data:

```bash
docker compose down
```

## 12. Security Notes

- Do not use an empty token as a long-term setup. If you leave it empty, copy the generated token from the server log.
- Do not share the token with anyone who should not access location data.
- Set a strong admin password and change `GUIDENG_ADMIN_PATH` to a hard-to-guess path.
- Expose only Nginx ports `80` and `443` publicly. Avoid exposing `8080` directly.
- Back up the MySQL database regularly with `mysqldump` and protect the backup files.
- If a device cannot get location permission, check whether you are using HTTPS first.
