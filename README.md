# Tomcat Jobs on Kubernetes (Tomcat 9.0.112 + Java 8 + custom setenv.sh)

This repository contains a ready-to-run Kubernetes setup for launching Tomcat jobs with:

- Tomcat image: `tomcat:9.0.112-jdk8-temurin`
- Java 8 runtime
- custom `setenv.sh` mounted at the same path used by Tomcat startup:
  - `/usr/local/tomcat/bin/setenv.sh`
- WAR copied from host path on the control-plane node:
  - `/home/pavan/automation/k8s/tomcat1/cloudfuze.war`

## Files

- `k8s/namespace.yaml`
- `k8s/tomcat-jobs-configmap.yaml` (contains your custom `setenv.sh`)
- `k8s/tomcat-jobs-deployment.yaml`
- `k8s/tomcat-jobs-service.yaml`

## Do you need to build a custom Tomcat image?

Short answer:

- **No** for quick setup in your current environment (hostPath WAR + ConfigMap `setenv.sh`) - this repo is already configured for that.
- **Yes (recommended)** for production or multi-node clusters, because hostPath ties deployment to a specific node.

## Step-by-step deployment (current hostPath approach)

### 1) Verify WAR exists on control-plane node

Run on control-plane server:

```bash
ls -l /home/pavan/automation/k8s/tomcat1/cloudfuze.war
```

If needed:

```bash
mkdir -p /home/pavan/automation/k8s/tomcat1
cp /path/to/cloudfuze.war /home/pavan/automation/k8s/tomcat1/cloudfuze.war
chmod 644 /home/pavan/automation/k8s/tomcat1/cloudfuze.war
```

### 2) (Recommended) Verify control-plane node label

The deployment is pinned to control-plane using:

- `nodeSelector: node-role.kubernetes.io/control-plane: ""`
- tolerations for control-plane/master taints

Check labels:

```bash
kubectl get nodes --show-labels
```

If your cluster uses `master` label instead of `control-plane`, update `k8s/tomcat-jobs-deployment.yaml` node selector accordingly.

### 3) Apply Kubernetes manifests

From repo root:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/tomcat-jobs-configmap.yaml
kubectl apply -f k8s/tomcat-jobs-deployment.yaml
kubectl apply -f k8s/tomcat-jobs-service.yaml
```

### 4) Check rollout status

```bash
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
kubectl -n tomcat-jobs get pods -o wide
```

### 5) Verify custom `setenv.sh` is loaded

```bash
POD="$(kubectl -n tomcat-jobs get pods -l app=tomcat-jobs -o jsonpath='{.items[0].metadata.name}')"
kubectl -n tomcat-jobs logs "$POD" | rg "Using CATALINA_OPTS|Using JAVA_OPTS"
```

### 6) Verify Java and Tomcat versions

```bash
kubectl -n tomcat-jobs exec "$POD" -- java -version
kubectl -n tomcat-jobs exec "$POD" -- /usr/local/tomcat/bin/version.sh
```

Expected:

- Java 8 (`1.8.x`)
- Tomcat `9.0.112`

### 7) Access deployed WAR

WAR is copied as `cloudfuze.war`, so app context is `/cloudfuze`:

```bash
kubectl -n tomcat-jobs port-forward svc/tomcat-jobs 8080:8080
```

Open:

```text
http://127.0.0.1:8080/cloudfuze
```

## Update flow

### Update `setenv.sh`

```bash
kubectl apply -f k8s/tomcat-jobs-configmap.yaml
kubectl -n tomcat-jobs rollout restart deployment/tomcat-jobs
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

### Update WAR

```bash
cp /path/to/new-cloudfuze.war /home/pavan/automation/k8s/tomcat1/cloudfuze.war
chmod 644 /home/pavan/automation/k8s/tomcat1/cloudfuze.war
kubectl -n tomcat-jobs rollout restart deployment/tomcat-jobs
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

## Production recommendation (custom image approach)

For stable production deployments, build an image that already contains:

- Tomcat 9.0.112 + Java 8
- `cloudfuze.war`
- `setenv.sh`

Then deploy with standard `Deployment` (no `hostPath`, no control-plane pinning). This is more portable, supports scaling, and avoids node-specific failures.

## Cleanup

```bash
kubectl delete -f k8s/tomcat-jobs-service.yaml
kubectl delete -f k8s/tomcat-jobs-deployment.yaml
kubectl delete -f k8s/tomcat-jobs-configmap.yaml
kubectl delete -f k8s/namespace.yaml
```

## Security note

`setenv.sh` currently contains credentials in plain text. Move sensitive values to Kubernetes `Secret` objects for production use.
