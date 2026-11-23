#!/bin/bash
set -e

# Create new version branch and update files
# Usage: ./scripts/new-version.sh 8.0.2
# Deve ser executado a partir da main, com a arvore sem alteracoes rastreadas.
# Fixa no Dockerfile o digest do manifest linux/arm64 e o commit da tag oficial.

if [ -z "$1" ]; then
  echo "Usage: $0 <version>"
  echo "Example: $0 8.0.2"
  exit 1
fi

# Always run from repo root
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

VERSION=$1

if ! [[ "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "❌ Versao invalida: ${VERSION} (esperado X.Y.Z)"
  exit 1
fi

# --- Validacoes antes de qualquer alteracao ---
CURRENT_BRANCH="$(git branch --show-current)"
if [ "${CURRENT_BRANCH}" != "main" ]; then
  echo "❌ Execute a partir da main (branch atual: ${CURRENT_BRANCH:-detached})."
  exit 1
fi

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  echo "❌ Ha alteracoes rastreadas pendentes. Faca commit ou stash antes."
  exit 1
fi

if git show-ref --verify --quiet "refs/heads/${VERSION}"; then
  echo "❌ A branch ${VERSION} ja existe localmente."
  exit 1
fi

for cmd in curl jq git; do
  command -v "$cmd" >/dev/null || { echo "❌ Dependencia ausente: $cmd"; exit 1; }
done

# --- Digest do manifest linux/arm64 da imagem oficial ---
echo "🔎 Obtendo digest linux/arm64 de rocketchat/rocket.chat:${VERSION}..."
TOKEN="$(curl -fsS "https://auth.docker.io/token?service=registry.docker.io&scope=repository:rocketchat/rocket.chat:pull" | jq -r '.token // empty')" || TOKEN=""
if [ -z "${TOKEN}" ]; then
  echo "❌ Nao foi possivel obter token do registry."
  exit 1
fi

MANIFEST="$(curl -fsS \
  -H "Authorization: Bearer ${TOKEN}" \
  -H "Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json" \
  "https://registry-1.docker.io/v2/rocketchat/rocket.chat/manifests/${VERSION}")" || MANIFEST=""
DIGEST="$(printf '%s' "${MANIFEST}" | jq -r '[.manifests[]? | select(.platform.os=="linux" and .platform.architecture=="arm64")][0].digest // empty' 2>/dev/null)" || DIGEST=""
if ! [[ "${DIGEST}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
  echo "❌ Nao foi possivel obter o digest linux/arm64 da imagem rocketchat/rocket.chat:${VERSION}."
  echo "   Confira se a versao existe e tem imagem arm64 no Docker Hub."
  exit 1
fi

# --- Commit da tag no GitHub (prefere a linha ^{} de tags anotadas) ---
echo "🔎 Obtendo commit da tag ${VERSION} no GitHub..."
REFS="$(git ls-remote https://github.com/RocketChat/Rocket.Chat "refs/tags/${VERSION}" "refs/tags/${VERSION}^{}")" || REFS=""
COMMIT="$(printf '%s\n' "${REFS}" | awk '/\^\{\}$/ {print $1; exit}')"
[ -n "${COMMIT}" ] || COMMIT="$(printf '%s\n' "${REFS}" | awk 'NF {print $1; exit}')"
if ! [[ "${COMMIT}" =~ ^[0-9a-f]{40}$ ]]; then
  echo "❌ Nao foi possivel obter o commit da tag ${VERSION} em RocketChat/Rocket.Chat."
  exit 1
fi

echo "🔄 Creating new version ${VERSION}..."
echo "   digest: ${DIGEST}"
echo "   commit: ${COMMIT}"

git checkout -b "${VERSION}"

sed -i "s/^ARG RC_VERSION=.*/ARG RC_VERSION=${VERSION}/" Dockerfile
sed -i "s/^ARG OFFICIAL_DIGEST=.*/ARG OFFICIAL_DIGEST=@${DIGEST}/" Dockerfile
sed -i "s/^ARG RC_COMMIT=.*/ARG RC_COMMIT=${COMMIT}/" Dockerfile
sed -i "s/RC\.[0-9]\+\.[0-9]\+\.[0-9]\+-arm64/RC.${VERSION}-arm64/g" README.md

git add Dockerfile README.md
git commit -m "Update to Rocket.Chat ${VERSION}"

echo "✅ Version ${VERSION} ready!"
echo "📤 Push with: git push origin ${VERSION}"
