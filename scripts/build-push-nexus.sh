#!/usr/bin/env bash
set -euo pipefail

# Required inputs.
: "${NEXUS_REGISTRY:?Set NEXUS_REGISTRY, e.g. cfnexus.cloudfuze.com:8083}"
: "${NEXUS_REPOSITORY:?Set NEXUS_REPOSITORY, e.g. docker-hosted}"
: "${NEXUS_USERNAME:?Set NEXUS_USERNAME}"
: "${NEXUS_PASSWORD:?Set NEXUS_PASSWORD}"

# Optional inputs.
WAR_SOURCE="${WAR_SOURCE:-/home/pavan/automation/k8s/tomcat1/cloudfuze.war}"
IMAGE_NAME="${IMAGE_NAME:-cloudfuze-tomcat-jobs}"
IMAGE_TAG="${IMAGE_TAG:-$(date +%Y%m%d%H%M%S)}"

if [[ ! -f "${WAR_SOURCE}" ]]; then
  echo "WAR file not found: ${WAR_SOURCE}" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DOCKERFILE_PATH="${REPO_ROOT}/docker/tomcat-jobs/Dockerfile"
BUILD_CONTEXT="$(dirname "${WAR_SOURCE}")"
WAR_FILE="$(basename "${WAR_SOURCE}")"
IMAGE="${NEXUS_REGISTRY}/${NEXUS_REPOSITORY}/${IMAGE_NAME}:${IMAGE_TAG}"

echo "Dockerfile : ${DOCKERFILE_PATH}"
echo "WAR source : ${WAR_SOURCE}"
echo "Image      : ${IMAGE}"

printf '%s' "${NEXUS_PASSWORD}" | docker login "${NEXUS_REGISTRY}" -u "${NEXUS_USERNAME}" --password-stdin
docker build --pull -f "${DOCKERFILE_PATH}" --build-arg "WAR_FILE=${WAR_FILE}" -t "${IMAGE}" "${BUILD_CONTEXT}"
docker push "${IMAGE}"

echo ""
echo "Pushed image:"
echo "${IMAGE}"
