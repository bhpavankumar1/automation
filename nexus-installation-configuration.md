# Sonatype Nexus Repository Manager — Installation & Configuration on Ubuntu

This guide covers the end-to-end process of installing and configuring **Sonatype Nexus Repository Manager 3** on an Ubuntu server.

---

## Table of Contents

1. [Prerequisites](#1-prerequisites)
2. [Install Java (OpenJDK 8)](#2-install-java-openjdk-8)
3. [Create a Nexus Service User](#3-create-a-nexus-service-user)
4. [Download and Install Nexus](#4-download-and-install-nexus)
5. [Configure Nexus to Run as the nexus User](#5-configure-nexus-to-run-as-the-nexus-user)
6. [Create a systemd Service for Nexus](#6-create-a-systemd-service-for-nexus)
7. [Start Nexus and Verify](#7-start-nexus-and-verify)
8. [Access the Nexus Web UI](#8-access-the-nexus-web-ui)
9. [Initial Admin Login](#9-initial-admin-login)
10. [Post-Installation Configuration](#10-post-installation-configuration)
    - [Change Admin Password](#change-admin-password)
    - [Configure Anonymous Access](#configure-anonymous-access)
    - [Create Repositories](#create-repositories)
    - [Configure Blob Stores](#configure-blob-stores)
    - [Configure Cleanup Policies](#configure-cleanup-policies)
11. [Firewall Configuration](#11-firewall-configuration)
12. [Reverse Proxy with Nginx (Optional)](#12-reverse-proxy-with-nginx-optional)
13. [Backup and Maintenance](#13-backup-and-maintenance)
14. [Troubleshooting](#14-troubleshooting)

---

## 1. Prerequisites

| Requirement | Minimum |
|---|---|
| OS | Ubuntu 20.04 / 22.04 / 24.04 LTS |
| CPU | 4 cores |
| RAM | 8 GB (4 GB absolute minimum) |
| Disk | 50 GB+ (depends on artifact volume) |
| Java | OpenJDK 8 |
| Network | Port 8081 open (default Nexus port) |

Update the system before starting:

```bash
sudo apt update && sudo apt upgrade -y
```

---

## 2. Install Java (OpenJDK 8)

Nexus 3 requires **Java 8**. Install it with:

```bash
sudo apt install openjdk-8-jdk -y
```

Verify the installation:

```bash
java -version
```

Expected output (version numbers may vary):

```
openjdk version "1.8.0_xxx"
```

If multiple Java versions are installed, set Java 8 as the default:

```bash
sudo update-alternatives --config java
```

---

## 3. Create a Nexus Service User

Run Nexus under a dedicated non-root user for security:

```bash
sudo useradd -r -m -U -d /opt/nexus -s /bin/false nexus
```

| Flag | Purpose |
|---|---|
| `-r` | System account |
| `-m` | Create home directory |
| `-U` | Create a group with the same name |
| `-d /opt/nexus` | Home directory |
| `-s /bin/false` | No interactive shell |

---

## 4. Download and Install Nexus

Download the latest Nexus 3 archive:

```bash
cd /opt
sudo wget https://download.sonatype.com/nexus/3/latest-unix.tar.gz
```

Extract the archive:

```bash
sudo tar -xzf latest-unix.tar.gz
```

This creates two directories (version numbers will differ):

```
/opt/nexus-3.x.x-xx/    # Application binaries
/opt/sonatype-work/      # Data directory (repositories, config, logs)
```

Create a symlink for easier management:

```bash
sudo ln -s /opt/nexus-3.* /opt/nexus-latest
```

Set ownership to the `nexus` user:

```bash
sudo chown -R nexus:nexus /opt/nexus-latest
sudo chown -R nexus:nexus /opt/nexus-3.*
sudo chown -R nexus:nexus /opt/sonatype-work
```

Clean up the downloaded archive:

```bash
sudo rm -f /opt/latest-unix.tar.gz
```

---

## 5. Configure Nexus to Run as the nexus User

Edit the Nexus run-as-user configuration:

```bash
sudo vim /opt/nexus-latest/bin/nexus.rc
```

Set the content to:

```
run_as_user="nexus"
```

### JVM Memory Settings (optional but recommended)

Edit the JVM options file:

```bash
sudo vim /opt/nexus-latest/bin/nexus.vmoptions
```

Adjust heap memory according to your server resources. For a server with 8 GB RAM:

```
-Xms1024m
-Xmx1024m
-XX:MaxDirectMemorySize=1024m
```

For a server with 16 GB RAM:

```
-Xms2703m
-Xmx2703m
-XX:MaxDirectMemorySize=2703m
```

---

## 6. Create a systemd Service for Nexus

Create a systemd unit file:

```bash
sudo vim /etc/systemd/system/nexus.service
```

Add the following content:

```ini
[Unit]
Description=Sonatype Nexus Repository Manager
After=network.target

[Service]
Type=forking
LimitNOFILE=65536
ExecStart=/opt/nexus-latest/bin/nexus start
ExecStop=/opt/nexus-latest/bin/nexus stop
User=nexus
Group=nexus
Restart=on-abort
TimeoutSec=600

[Install]
WantedBy=multi-user.target
```

Reload systemd, enable and start Nexus:

```bash
sudo systemctl daemon-reload
sudo systemctl enable nexus
sudo systemctl start nexus
```

---

## 7. Start Nexus and Verify

Check the service status:

```bash
sudo systemctl status nexus
```

Nexus takes 2–4 minutes to fully start. Monitor the log:

```bash
tail -f /opt/sonatype-work/nexus3/log/nexus.log
```

Wait until you see a line like:

```
Started Sonatype Nexus OSS 3.x.x-xx
```

Verify that Nexus is listening on port 8081:

```bash
ss -tlnp | grep 8081
```

Expected output:

```
LISTEN  0  50  *:8081  *:*  users:(("java",...))
```

---

## 8. Access the Nexus Web UI

Open a browser and navigate to:

```
http://<your-server-ip>:8081
```

You should see the Nexus Repository Manager welcome page.

---

## 9. Initial Admin Login

Retrieve the auto-generated admin password:

```bash
sudo cat /opt/sonatype-work/nexus3/admin.password
```

Log in with:

| Field | Value |
|---|---|
| Username | `admin` |
| Password | *(contents of admin.password)* |

After the first login, the setup wizard will prompt you to:

1. Change the admin password
2. Configure anonymous access

The `admin.password` file is automatically deleted after the first login.

---

## 10. Post-Installation Configuration

### Change Admin Password

1. Click the **gear icon** (Server Administration) in the top navigation bar.
2. Go to **Security → Users → admin**.
3. Click **Change password**.
4. Set a strong password and save.

### Configure Anonymous Access

Control whether unauthenticated users can browse and pull artifacts:

1. Go to **Server Administration → Security → Anonymous Access**.
2. Toggle **Allow anonymous users to access the server**.
3. Save.

### Create Repositories

Nexus supports three repository types:

| Type | Purpose |
|---|---|
| **Hosted** | Store your own artifacts |
| **Proxy** | Cache artifacts from remote repositories (e.g., Maven Central, npm registry) |
| **Group** | Combine hosted + proxy repos behind a single URL |

#### Example: Create a Maven Proxy Repository

1. Go to **Server Administration → Repositories → Create Repository**.
2. Select **maven2 (proxy)**.
3. Configure:
   - **Name:** `maven-central-proxy`
   - **Remote storage:** `https://repo1.maven.org/maven2/`
   - **Blob store:** `default`
4. Save.

#### Example: Create a Docker Hosted Repository

1. Go to **Repositories → Create Repository → docker (hosted)**.
2. Configure:
   - **Name:** `docker-hosted`
   - **HTTP port:** `8083` (for Docker client push/pull)
   - **Enable Docker V1 API:** No (leave unchecked)
   - **Blob store:** `default`
3. Save.

#### Example: Create an npm Proxy Repository

1. Go to **Repositories → Create Repository → npm (proxy)**.
2. Configure:
   - **Name:** `npm-proxy`
   - **Remote storage:** `https://registry.npmjs.org`
   - **Blob store:** `default`
3. Save.

### Configure Blob Stores

Blob stores define where Nexus physically stores binary data.

1. Go to **Server Administration → Blob Stores → Create Blob Store**.
2. Select **File**.
3. Set:
   - **Name:** `artifacts-store`
   - **Path:** `/opt/sonatype-work/nexus3/blobs/artifacts-store`
4. Save.

### Configure Cleanup Policies

Prevent the disk from filling up with stale artifacts:

1. Go to **Server Administration → Cleanup Policies → Create Cleanup Policy**.
2. Configure:
   - **Name:** `cleanup-old-releases`
   - **Format:** Maven2 (or the relevant format)
   - **Criteria:** Component age — older than 90 days (adjust as needed)
3. Save.
4. Associate the cleanup policy with a repository under its **Cleanup** settings.

---

## 11. Firewall Configuration

If UFW (Uncomplicated Firewall) is enabled, allow the Nexus port:

```bash
sudo ufw allow 8081/tcp
```

If you configured a Docker hosted repository on port 8083:

```bash
sudo ufw allow 8083/tcp
```

Verify:

```bash
sudo ufw status
```

---

## 12. Reverse Proxy with Nginx (Optional)

For production environments, place Nexus behind Nginx with TLS.

### Install Nginx

```bash
sudo apt install nginx -y
```

### Create Nginx Configuration

```bash
sudo vim /etc/nginx/sites-available/nexus
```

Add the following (replace `nexus.example.com` with your domain):

```nginx
server {
    listen 80;
    server_name nexus.example.com;

    location / {
        proxy_pass http://127.0.0.1:8081/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        client_max_body_size 1G;
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
    }
}
```

Enable the site and restart Nginx:

```bash
sudo ln -s /etc/nginx/sites-available/nexus /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl restart nginx
```

### Add TLS with Let's Encrypt (recommended for production)

```bash
sudo apt install certbot python3-certbot-nginx -y
sudo certbot --nginx -d nexus.example.com
```

Follow the prompts to obtain and install the certificate. Certbot configures auto-renewal automatically.

---

## 13. Backup and Maintenance

### Backup Strategy

The critical data directory is:

```
/opt/sonatype-work/nexus3/
```

Back up the following:

| Path | Contains |
|---|---|
| `sonatype-work/nexus3/db/` | OrientDB databases (config, component, security) |
| `sonatype-work/nexus3/blobs/` | Artifact binary data |
| `sonatype-work/nexus3/etc/` | Custom configuration files |

### Create a Backup Task in Nexus

1. Go to **Server Administration → System → Tasks → Create Task**.
2. Select **Admin - Export databases for backup**.
3. Configure the schedule (e.g., daily at 02:00).
4. Set the backup directory (e.g., `/opt/nexus-backup/`).
5. Save.

### Filesystem-Level Backup Script

```bash
#!/bin/bash
BACKUP_DIR="/opt/nexus-backup/$(date +%Y%m%d)"
mkdir -p "$BACKUP_DIR"

sudo systemctl stop nexus
sudo tar -czf "$BACKUP_DIR/nexus-data.tar.gz" /opt/sonatype-work/nexus3/
sudo systemctl start nexus

find /opt/nexus-backup/ -type d -mtime +7 -exec rm -rf {} +
echo "Backup completed: $BACKUP_DIR/nexus-data.tar.gz"
```

### Upgrading Nexus

1. Stop Nexus: `sudo systemctl stop nexus`
2. Back up `/opt/sonatype-work/nexus3/`
3. Download the new version to `/opt/`
4. Extract and update the symlink:

```bash
cd /opt
sudo wget https://download.sonatype.com/nexus/3/latest-unix.tar.gz
sudo tar -xzf latest-unix.tar.gz
sudo rm /opt/nexus-latest
sudo ln -s /opt/nexus-3.<new-version> /opt/nexus-latest
sudo chown -R nexus:nexus /opt/nexus-latest /opt/nexus-3.<new-version>
```

5. Copy the `nexus.rc` and `nexus.vmoptions` customizations to the new version.
6. Start Nexus: `sudo systemctl start nexus`

---

## 14. Troubleshooting

### Nexus fails to start

Check the log for errors:

```bash
journalctl -u nexus --no-pager -n 100
tail -100 /opt/sonatype-work/nexus3/log/nexus.log
```

### Common issues

| Symptom | Likely Cause | Fix |
|---|---|---|
| `java.lang.OutOfMemoryError` | Insufficient heap memory | Increase `-Xms` / `-Xmx` in `nexus.vmoptions` |
| Port 8081 already in use | Another service on 8081 | Change port in `nexus-default.properties` or stop the conflicting service |
| Permission denied errors | Wrong file ownership | `sudo chown -R nexus:nexus /opt/nexus-latest /opt/sonatype-work` |
| Cannot connect from browser | Firewall blocking 8081 | `sudo ufw allow 8081/tcp` |
| Slow startup (>10 min) | Low disk I/O or memory | Check `free -h` and `iostat`; increase resources |

### Change the Default Port

Edit the properties file:

```bash
sudo vim /opt/sonatype-work/nexus3/etc/nexus-default.properties
```

Change:

```properties
application-port=8081
```

to your desired port, then restart:

```bash
sudo systemctl restart nexus
```

### Reset Admin Password

If you lose the admin password after initial setup:

1. Stop Nexus: `sudo systemctl stop nexus`
2. Delete the security database to reset to defaults:

```bash
sudo rm -rf /opt/sonatype-work/nexus3/db/security
```

3. Start Nexus: `sudo systemctl start nexus`
4. The `admin.password` file will be regenerated in `/opt/sonatype-work/nexus3/`.

---

## Quick Reference — Command Summary

```bash
# System update
sudo apt update && sudo apt upgrade -y

# Install Java 8
sudo apt install openjdk-8-jdk -y

# Create nexus user
sudo useradd -r -m -U -d /opt/nexus -s /bin/false nexus

# Download & extract Nexus
cd /opt
sudo wget https://download.sonatype.com/nexus/3/latest-unix.tar.gz
sudo tar -xzf latest-unix.tar.gz
sudo ln -s /opt/nexus-3.* /opt/nexus-latest

# Set ownership
sudo chown -R nexus:nexus /opt/nexus-latest /opt/nexus-3.* /opt/sonatype-work

# Configure run-as user
echo 'run_as_user="nexus"' | sudo tee /opt/nexus-latest/bin/nexus.rc

# Enable and start service
sudo systemctl daemon-reload
sudo systemctl enable nexus
sudo systemctl start nexus

# Check status
sudo systemctl status nexus

# Get initial admin password
sudo cat /opt/sonatype-work/nexus3/admin.password

# Open firewall
sudo ufw allow 8081/tcp
```
