# Nexus Repository Manager - Installation and Configuration on Ubuntu

Clear step-by-step guide for installing and configuring Sonatype Nexus Repository Manager 3 on Ubuntu (20.04, 22.04, 24.04 LTS).

---

## Prerequisites

- Ubuntu 20.04 / 22.04 / 24.04 LTS
- Sudo/root privileges
- Minimum 4GB RAM (8GB recommended for production)
- 2GB+ free disk space

---

## Step 1: Update System and Install Java

Nexus requires Java 11 or 17. OpenJDK 17 is recommended.

```bash
# Update package lists
sudo apt update

# Install OpenJDK 17
sudo apt install openjdk-17-jdk -y

# Verify installation
java -version
```

---

## Step 2: Create Nexus User (Security Best Practice)

```bash
# Create nexus user with no login shell
sudo adduser --system --no-create-home nexus

# Or with home directory (alternative)
# sudo useradd -r -m -s /bin/bash nexus
```

---

## Step 3: Download and Extract Nexus

```bash
# Navigate to /opt
cd /opt

# Download latest Nexus 3 (check https://help.sonatype.com/repomanager3/product-information/download for current URL)
sudo wget https://download.sonatype.com/nexus/3/latest-unix.tar.gz

# Extract archive
sudo tar -xvzf latest-unix.tar.gz

# Rename to standard path (version number may vary - adjust based on extracted folder name)
sudo mv nexus-3* nexus

# Remove the downloaded archive
sudo rm latest-unix.tar.gz
```

---

## Step 4: Set Permissions

```bash
# Set ownership to nexus user
sudo chown -R nexus:nexus /opt/nexus
sudo chown -R nexus:nexus /opt/sonatype-work
```

---

## Step 5: Configure JVM Options (Optional but Recommended)

Edit memory settings based on your server resources:

```bash
sudo nano /opt/nexus/bin/nexus.vmoptions
```

Recommended settings for 4GB RAM server:

```
-Xms2703m
-Xmx2703m
-XX:MaxDirectMemorySize=2703m
-XX:+UnlockDiagnosticVMOptions
-XX:+UnlockExperimentalVMOptions
-XX:+LogVMOutput
-XX:LogFile=../sonatype-work/nexus3/log/jvm.log
-XX:-OmitStackTraceInFastThrow
-Djava.net.preferIPv4Stack=true
```

---

## Step 6: Configure Nexus to Run as nexus User

```bash
# Edit nexus.rc file
sudo nano /opt/nexus/bin/nexus.rc
```

Add or uncomment:

```
run_as_user="nexus"
```

---

## Step 7: Create Systemd Service

```bash
sudo nano /etc/systemd/system/nexus.service
```

Paste the following:

```ini
[Unit]
Description=Nexus Repository Manager
After=network.target

[Service]
Type=forking
LimitNOFILE=65536
User=nexus
Group=nexus
ExecStart=/opt/nexus/bin/nexus start
ExecStop=/opt/nexus/bin/nexus stop
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

---

## Step 8: Start and Enable Nexus

```bash
# Reload systemd
sudo systemctl daemon-reload

# Start Nexus
sudo systemctl start nexus

# Enable Nexus to start on boot
sudo systemctl enable nexus

# Check status
sudo systemctl status nexus
```

---

## Step 9: Access Nexus Web Interface

1. **Wait for startup** (first start can take 2-5 minutes)
2. **Access**: `http://YOUR_SERVER_IP:8081`
3. **Initial admin password** location:
   ```bash
   sudo cat /opt/sonatype-work/nexus3/admin.password
   ```
4. **Login** with username `admin` and the password from the file above
5. **Change password** when prompted (required on first login)
6. **Delete** the password file after first login (optional):
   ```bash
   sudo rm /opt/sonatype-work/nexus3/admin.password
   ```

---

## Step 10: Basic Configuration (Post-Install)

### Enable Anonymous Access (Optional)

- **Settings** → **Security** → **Anonymous Access** → Enable if needed for public repos

### Create Blob Store (if using custom storage)

- **Settings** → **Repository** → **Blob Stores** → **Create Blob Store**

### Create Repositories

Common repository types:

| Type | Purpose |
|------|---------|
| **maven2 (hosted)** | Internal Maven artifacts |
| **npm (hosted)** | Internal npm packages |
| **docker (hosted)** | Internal Docker images |
| **maven2 (proxy)** | Proxy Maven Central |
| **npm (proxy)** | Proxy npm registry |

**Settings** → **Repository** → **Repositories** → **Create repository**

---

## Firewall Configuration

```bash
# Allow port 8081 (Nexus HTTP)
sudo ufw allow 8081/tcp

# If using Docker registry (port 5000)
sudo ufw allow 5000/tcp

# Enable firewall (if not already)
sudo ufw enable
sudo ufw status
```

---

## Useful Commands

```bash
# View Nexus logs
sudo tail -f /opt/sonatype-work/nexus3/log/nexus.log

# Restart Nexus
sudo systemctl restart nexus

# Stop Nexus
sudo systemctl stop nexus

# Check if Nexus is listening
sudo ss -tlnp | grep 8081
```

---

## Alternative: Docker Installation

For quick setup using Docker:

```bash
# Create volume for persistence
docker volume create nexus-data

# Run Nexus container
docker run -d \
  --name nexus \
  -p 8081:8081 \
  -p 5000:5000 \
  -v nexus-data:/nexus-data \
  --restart unless-stopped \
  sonatype/nexus3

# Access at http://localhost:8081
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| **Port 8081 in use** | Change port in `/opt/nexus/etc/nexus-default.properties` (application-port) |
| **Out of memory** | Increase `-Xmx` in `nexus.vmoptions` |
| **Slow startup** | First start is slow; subsequent starts are faster |
| **Permission denied** | Ensure `nexus` user owns `/opt/nexus` and `/opt/sonatype-work` |
| **Cannot connect** | Check firewall: `sudo ufw status` |

---

## References

- [Sonatype Nexus Repository Documentation](https://help.sonatype.com/repomanager3)
- [Nexus System Requirements](https://help.sonatype.com/repomanager3/installation/system-requirements)
