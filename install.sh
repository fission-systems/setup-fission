#!/usr/bin/env bash
# Installs a Fission release for the current runner. Called by action.yml.
set -euo pipefail

repo="fission-systems/Fission"
version="${SETUP_FISSION_VERSION:-latest}"

api_latest() {
  local auth=()
  if [ -n "${SETUP_FISSION_TOKEN:-}" ]; then
    auth=(-H "Authorization: Bearer ${SETUP_FISSION_TOKEN}")
  fi
  curl -fsSL --retry 3 ${auth[@]+"${auth[@]}"} -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/${repo}/releases/latest" |
    sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1
}

if [ "$version" = "latest" ]; then
  version="$(api_latest)"
  [ -n "$version" ] || { echo "::error::could not resolve the latest Fission release"; exit 1; }
fi
case "$version" in
  *[!A-Za-z0-9._-]*) echo "::error::version '$version' has characters a release tag cannot have"; exit 1 ;;
  v[0-9]*) ;;
  *) echo "::error::version must be a release tag such as v0.8.0, or latest (got '$version')"; exit 1 ;;
esac

case "${SETUP_FISSION_OS}/${SETUP_FISSION_ARCH}" in
  Linux/X64)   target="x86_64-unknown-linux-gnu";  ext="tar.gz" ;;
  Linux/ARM64) target="aarch64-unknown-linux-gnu"; ext="tar.gz" ;;
  macOS/ARM64) target="aarch64-apple-darwin";      ext="tar.gz" ;;
  macOS/X64)   target="x86_64-apple-darwin";       ext="tar.gz" ;;
  Windows/X64) target="x86_64-pc-windows-msvc";    ext="zip" ;;
  *) echo "::error::Fission publishes no build for ${SETUP_FISSION_OS} ${SETUP_FISSION_ARCH}"; exit 1 ;;
esac

asset="fission-${target}.${ext}"
url="https://github.com/${repo}/releases/download/${version}/${asset}"
work="${RUNNER_TEMP:?}/setup-fission"
rm -rf "$work"
mkdir -p "$work"

echo "Downloading ${asset} (${version})"
curl -fsSL --retry 3 -o "${work}/${asset}" "$url"
curl -fsSL --retry 3 -o "${work}/${asset}.sha256" "${url}.sha256"

want="$(awk '{print $1}' "${work}/${asset}.sha256" | tr 'A-F' 'a-f')"
if command -v sha256sum >/dev/null 2>&1; then
  got="$(sha256sum < "${work}/${asset}" | awk '{print $1}')"
else
  got="$(shasum -a 256 < "${work}/${asset}" | awk '{print $1}')"
fi
if [ -z "$want" ] || [ "$want" != "$got" ]; then
  echo "::error::SHA-256 mismatch for ${asset}: release says '${want}', download is '${got}'"
  exit 1
fi
echo "SHA-256 ok: ${got}"

dest="${RUNNER_TOOL_CACHE:-$RUNNER_TEMP}/fission/${version#v}/${SETUP_FISSION_ARCH}"
rm -rf "$dest"
mkdir -p "$dest"
if [ "$ext" = "zip" ]; then
  pwsh -NoProfile -NonInteractive -Command \
    "Expand-Archive -LiteralPath '$(cygpath -w "${work}/${asset}")' -DestinationPath '$(cygpath -w "$dest")' -Force"
  bin="$(cygpath -w "${dest}/fission-${target}/bin")"
  exe="${dest}/fission-${target}/bin/fission_cli.exe"
else
  tar -xzf "${work}/${asset}" -C "$dest"
  bin="${dest}/fission-${target}/bin"
  exe="${bin}/fission_cli"
fi
[ -f "$exe" ] || { echo "::error::fission_cli not found in ${asset}"; exit 1; }

echo "$bin" >> "$GITHUB_PATH"
{
  echo "version=${version}"
  echo "path=${bin}"
} >> "$GITHUB_OUTPUT"
"$exe" --version
