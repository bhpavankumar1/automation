# Tomcat Jobs on Kubernetes (Java 8 + host WAR + setenv.sh)

This repository contains a ready-to-run Kubernetes setup for launching Tomcat jobs with:

- Java 8 (`tomcat:8.5-jdk8-temurin`)
- your provided `setenv.sh` loaded into `CATALINA_BASE/bin/setenv.sh`
- WAR file mounted from host node storage

## Files

- `k8s/namespace.yaml`
- `k8s/tomcat-jobs-configmap.yaml` (contains `setenv.sh`)
- `k8s/tomcat-jobs-deployment.yaml` (mounts host WAR + starts Tomcat)
- `k8s/tomcat-jobs-service.yaml`

## 1) Put WAR on Kubernetes node host

The deployment expects:

- host directory: `/data/tomcat-jobs`
- WAR file name: `apijob.war`

Run on the Kubernetes node where the pod will run:

```bash
sudo mkdir -p /data/tomcat-jobs
sudo cp /path/on/host/your-file.war /data/tomcat-jobs/apijob.war
sudo chmod 644 /data/tomcat-jobs/apijob.war
```

If your path or file name is different, update `k8s/tomcat-jobs-deployment.yaml`:

- `/data/tomcat-jobs` (hostPath)
- `/host-war/apijob.war` (init container copy source)

## 2) Deploy to Kubernetes

From this repo root:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/tomcat-jobs-configmap.yaml
kubectl apply -f k8s/tomcat-jobs-deployment.yaml
kubectl apply -f k8s/tomcat-jobs-service.yaml
```

## 3) Verify pod startup

```bash
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
kubectl -n tomcat-jobs get pods -o wide
```

Check Tomcat logs (`setenv.sh` prints CATALINA_OPTS and JAVA_OPTS):

```bash
POD="$(kubectl -n tomcat-jobs get pods -l app=tomcat-jobs -o jsonpath='{.items[0].metadata.name}')"
kubectl -n tomcat-jobs logs -f "$POD"
```

Confirm Java version inside container:

```bash
kubectl -n tomcat-jobs exec "$POD" -- java -version
```

Expected output should include Java 8 (`1.8.x`).

## 4) Access the application

Port-forward service to your local machine:

```bash
kubectl -n tomcat-jobs port-forward svc/tomcat-jobs 8080:8080
```

Then open:

```text
http://127.0.0.1:8080/
```

## 5) Update flow

### Update `setenv.sh`

1. Edit `k8s/tomcat-jobs-configmap.yaml`
2. Apply and restart:

```bash
kubectl apply -f k8s/tomcat-jobs-configmap.yaml
kubectl -n tomcat-jobs rollout restart deployment/tomcat-jobs
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

### Update WAR

1. Replace host WAR file:

```bash
sudo cp /path/on/host/new-file.war /data/tomcat-jobs/apijob.war
```

2. Restart deployment:

```bash
kubectl -n tomcat-jobs rollout restart deployment/tomcat-jobs
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

## 6) Cleanup

```bash
kubectl delete -f k8s/tomcat-jobs-service.yaml
kubectl delete -f k8s/tomcat-jobs-deployment.yaml
kubectl delete -f k8s/tomcat-jobs-configmap.yaml
kubectl delete -f k8s/namespace.yaml
```

## Important note

Your provided `setenv.sh` includes credentials in plain text. For production, move secrets to Kubernetes `Secret` objects and reference them via environment variables.
