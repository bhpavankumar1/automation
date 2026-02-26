# Tomcat Jobs on Kubernetes (Tomcat 9.0.112 + Java 8 + Nexus)

This repo supports two deployment modes:

1. **Nexus image-based (recommended)**  
   Build image with WAR, push to Nexus, pods pull image from Nexus.
2. **HostPath WAR-based (quick setup)**  
   Pod reads WAR from control-plane host path.

For your case (`https://cfnexus.cloudfuze.com`), use the **Nexus image-based flow**.

---

## Files

- `docker/tomcat-jobs/Dockerfile` (Tomcat 9.0.112 + Java 8 image build)
- `scripts/build-push-nexus.sh` (build and push image to Nexus)
- `k8s/namespace.yaml`
- `k8s/tomcat-jobs-configmap.yaml` (custom `setenv.sh`)
- `k8s/tomcat-jobs-deployment-image.yaml` (pull image from Nexus)
- `k8s/tomcat-jobs-service.yaml`
- `k8s/tomcat-jobs-deployment.yaml` (legacy hostPath approach)

---

## A) Nexus image-based deployment (recommended)

### 1) Nexus prerequisites

Create/confirm a Docker hosted repo in Nexus (example: `docker-hosted`) and note the Docker endpoint.

Common endpoint styles:

- `cfnexus.cloudfuze.com:8083`
- `cfnexus.cloudfuze.com` (if reverse proxy is configured for Docker)

You need:

- Nexus Docker endpoint
- Nexus repo name
- Nexus username/password

### 2) Build and push image to Nexus

WAR location on your server:

- `/home/pavan/automation/k8s/tomcat1/cloudfuze.war`

Run from repo root:

```bash
export NEXUS_REGISTRY="cfnexus.cloudfuze.com:8083"
export NEXUS_REPOSITORY="docker-hosted"
export NEXUS_USERNAME="your_nexus_user"
export NEXUS_PASSWORD="your_nexus_password"
export WAR_SOURCE="/home/pavan/automation/k8s/tomcat1/cloudfuze.war"
export IMAGE_NAME="cloudfuze-tomcat-jobs"
export IMAGE_TAG="9.0.112-jdk8-v1"

./scripts/build-push-nexus.sh
```

The script prints the final pushed image name:

`$NEXUS_REGISTRY/$NEXUS_REPOSITORY/$IMAGE_NAME:$IMAGE_TAG`

### 3) Create namespace + image pull secret

```bash
kubectl apply -f k8s/namespace.yaml

kubectl -n tomcat-jobs create secret docker-registry nexus-regcred \
  --docker-server="$NEXUS_REGISTRY" \
  --docker-username="$NEXUS_USERNAME" \
  --docker-password="$NEXUS_PASSWORD" \
  --docker-email="devops@cloudfuze.com" \
  --dry-run=client -o yaml | kubectl apply -f -
```

### 4) Deploy app from Nexus image

```bash
kubectl apply -f k8s/tomcat-jobs-configmap.yaml
kubectl apply -f k8s/tomcat-jobs-service.yaml
kubectl apply -f k8s/tomcat-jobs-deployment-image.yaml
```

Set the exact image tag you pushed:

```bash
IMAGE="$NEXUS_REGISTRY/$NEXUS_REPOSITORY/$IMAGE_NAME:$IMAGE_TAG"
kubectl -n tomcat-jobs set image deployment/tomcat-jobs tomcat="$IMAGE"
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

### 5) Verify app + versions

```bash
POD="$(kubectl -n tomcat-jobs get pods -l app=tomcat-jobs -o jsonpath='{.items[0].metadata.name}')"
kubectl -n tomcat-jobs exec "$POD" -- java -version
kubectl -n tomcat-jobs exec "$POD" -- /usr/local/tomcat/bin/version.sh
kubectl -n tomcat-jobs logs "$POD" | egrep "Using CATALINA_OPTS|Using JAVA_OPTS"
```

Access app:

```bash
kubectl -n tomcat-jobs port-forward svc/tomcat-jobs 8080:8080
```

Open: `http://127.0.0.1:8080/cloudfuze`

---

## B) How to update customized `setenv.sh` without rebuilding image

Your `setenv.sh` stays in ConfigMap (`k8s/tomcat-jobs-configmap.yaml`), so image rebuild is **not needed** for JVM/app option changes.

1. Edit `k8s/tomcat-jobs-configmap.yaml`
2. Apply and restart:

```bash
kubectl apply -f k8s/tomcat-jobs-configmap.yaml
kubectl -n tomcat-jobs rollout restart deployment/tomcat-jobs
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

Why restart? `setenv.sh` is read during Tomcat startup.

---

## C) How to update WAR in Nexus flow

When WAR changes:

1. Build/push new image tag
2. Update deployment image

```bash
export IMAGE_TAG="9.0.112-jdk8-v2"
./scripts/build-push-nexus.sh

IMAGE="$NEXUS_REGISTRY/$NEXUS_REPOSITORY/$IMAGE_NAME:$IMAGE_TAG"
kubectl -n tomcat-jobs set image deployment/tomcat-jobs tomcat="$IMAGE"
kubectl -n tomcat-jobs rollout status deployment/tomcat-jobs
```

---

## D) Quick fallback: hostPath WAR approach

If Nexus path is not ready yet, use:

- `k8s/tomcat-jobs-deployment.yaml`

This uses host WAR:

- `/home/pavan/automation/k8s/tomcat1/cloudfuze.war`

and pins pod to control-plane.

---

## Cleanup

```bash
kubectl delete -f k8s/tomcat-jobs-service.yaml
kubectl delete -f k8s/tomcat-jobs-deployment-image.yaml --ignore-not-found=true
kubectl delete -f k8s/tomcat-jobs-deployment.yaml --ignore-not-found=true
kubectl delete -f k8s/tomcat-jobs-configmap.yaml
kubectl delete -f k8s/namespace.yaml
```

## Security note

`setenv.sh` currently contains credentials in plain text. Move sensitive values to Kubernetes `Secret` objects for production use.
