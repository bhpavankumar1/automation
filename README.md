# Nexus Repository Manager on Ubuntu (Clear Steps + Commands)

This guide installs **Sonatype Nexus Repository Manager OSS** on Ubuntu 22.04/24.04 and configures it as a systemd service.

## 1) Prerequisites

- Ubuntu server (22.04 or 24.04)
- At least 2 vCPU, 4 GB RAM (8 GB recommended for larger use)
- Sudo user access

Update OS and install required packages:

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y openjdk-17-jre-headless wget tar ufw
java -version
```

## 2) Create Nexus service user

```bash
sudo adduser --system --group --disabled-login nexus
```

## 3) Download and extract Nexus

```bash
cd /tmp
wget https://download.sonatype.com/nexus/3/latest-unix.tar.gz -O nexus.tar.gz

sudo tar -xzf nexus.tar.gz -C /opt
sudo mv /opt/nexus-3* /opt/nexus
sudo mkdir -p /opt/sonatype-work

sudo chown -R nexus:nexus /opt/nexus /opt/sonatype-work
rm -f nexus.tar.gz
```

## 4) Configure Nexus to run as nexus user

```bash
echo 'run_as_user="nexus"' | sudo tee /opt/nexus/bin/nexus.rc > /dev/null
```

Optional JVM memory tuning (safe starting point for small/medium server):

```bash
sudo sed -i 's/^-Xms.*/-Xms1024m/' /opt/nexus/bin/nexus.vmoptions
sudo sed -i 's/^-Xmx.*/-Xmx1024m/' /opt/nexus/bin/nexus.vmoptions
sudo sed -i 's/^-XX:MaxDirectMemorySize=.*/-XX:MaxDirectMemorySize=1024m/' /opt/nexus/bin/nexus.vmoptions
```

## 5) Create systemd service

```bash
sudo tee /etc/systemd/system/nexus.service > /dev/null << 'EOF'
[Unit]
Description=Nexus Repository Manager
After=network.target

[Service]
Type=forking
User=nexus
Group=nexus
LimitNOFILE=65536
ExecStart=/opt/nexus/bin/nexus start
ExecStop=/opt/nexus/bin/nexus stop
Restart=on-abort
TimeoutSec=600

[Install]
WantedBy=multi-user.target
EOF
```

Enable and start Nexus:

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now nexus
sudo systemctl status nexus --no-pager
```

## 6) Open firewall port (8081)

If UFW is enabled:

```bash
sudo ufw allow 8081/tcp
sudo ufw reload
```

## 7) Access Nexus Web UI

Open in browser:

```text
http://<SERVER_IP>:8081
```

Initial admin password:

```bash
sudo cat /opt/sonatype-work/nexus3/admin.password
```

First-time setup in UI:
1. Login with user `admin` and password from `admin.password`
2. Set a new admin password
3. Configure anonymous access (disable recommended)
4. Finish setup wizard

## 8) Basic post-install configuration (recommended)

In Nexus UI (`Settings`):

1. **Repositories**
   - Create hosted repos (for internal artifacts)
   - Create proxy repos (to cache Docker Hub, Maven Central, etc.)
   - Create group repos (single endpoint for clients)

2. **Security**
   - Create non-admin users and roles
   - Enable/disable anonymous access as required
   - Rotate credentials regularly

3. **Blob Stores**
   - Configure storage location and retention policies

4. **Cleanup Policies**
   - Create policies for old snapshots/tags and attach them to repos

## 9) Useful operations

Service management:

```bash
sudo systemctl restart nexus
sudo systemctl stop nexus
sudo systemctl start nexus
```

Check logs:

```bash
sudo journalctl -u nexus -f
```

Check listening port:

```bash
sudo ss -lntp | awk '$4 ~ /:8081$/'
```

## 10) Optional: Run behind Nginx reverse proxy

Install Nginx:

```bash
sudo apt install -y nginx
```

Create site config:

```bash
sudo tee /etc/nginx/sites-available/nexus > /dev/null << 'EOF'
server {
    listen 80;
    server_name nexus.example.com;

    client_max_body_size 2G;

    location / {
        proxy_pass http://127.0.0.1:8081;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
EOF
```

Enable and reload:

```bash
sudo ln -s /etc/nginx/sites-available/nexus /etc/nginx/sites-enabled/nexus
sudo nginx -t
sudo systemctl reload nginx
```

Then add TLS with Certbot if domain is public.

---

If Nexus does not start, check:
- Java version (`java -version` must be 17+)
- Ownership (`/opt/nexus` and `/opt/sonatype-work` owned by `nexus:nexus`)
- Logs (`sudo journalctl -u nexus -f`)
