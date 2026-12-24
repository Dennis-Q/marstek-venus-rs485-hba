#!/usr/bin/env bash
# Home Battery Assistant — install / update script
#
# Usage (from your Home Assistant /config directory):
#   bash <(curl -fsSL https://raw.githubusercontent.com/Dennis-Q/marstek-venus-rs485-hba/main/install.sh)
#
# To install a specific version:
#   HBA_VERSION=v4.10.1-r2 bash <(curl -fsSL https://raw.githubusercontent.com/Dennis-Q/marstek-venus-rs485-hba/main/install.sh)
#
# To install from a branch (e.g. dev):
#   HBA_BRANCH=dev bash <(curl -fsSL https://raw.githubusercontent.com/Dennis-Q/marstek-venus-rs485-hba/main/install.sh)
# The script hands over to the install.sh of the version/branch being installed, so
# its file list always matches. (Installers from r21 and older lack this — to install
# dev with them, fetch dev's install.sh instead of main's.)
#
# Tip: use the SSH add-on (community) to get a terminal on your HA instance.

set -euo pipefail

REPO="Dennis-Q/marstek-venus-rs485-hba"
VERSION="${HBA_VERSION:-}"
BRANCH="${HBA_BRANCH:-}"
CONFIG_DIR="$(pwd)"

# ── Colour / output helpers ───────────────────────────────────────────────────

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RESET='\033[0m'
ok()   { echo -e "  ${GREEN}✓${RESET} $*"; }
warn() { echo -e "  ${YELLOW}⚠${RESET}  $*"; }
say()  { echo "    $*"; }
hr()   { echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"; }
ask()  { local _a; read -rp "  ? $* [y/N] " _a; [[ "${_a,,}" == "y" ]]; }

# ── Sanity checks ─────────────────────────────────────────────────────────────

if ! command -v curl &>/dev/null; then
    echo "ERROR: curl is required but not found. Install it and retry."
    exit 1
fi

if [ ! -f "${CONFIG_DIR}/configuration.yaml" ]; then
    echo "ERROR: configuration.yaml not found in $(pwd)."
    echo "Run this script from your Home Assistant config directory (/config)."
    exit 1
fi

# ── Version / branch resolution ───────────────────────────────────────────────

# Resolve a branch to its latest commit: sets COMMIT_SHA, COMMIT_DATE, COMMIT_MSG.
# Plain curl/grep/sed (no jq or python on a stock HA SSH add-on). Returns non-zero
# when the GitHub API is unreachable or rate-limited. grep reads a here-string, not a
# pipe: with pipefail, grep -m1 stopping early on a large response (a merge commit
# with a big diff, 100+ KB) gave printf SIGPIPE and failed the whole lookup.
resolve_commit() {
    local json
    json=$(curl -fsSL -H "Accept: application/vnd.github+json" \
           "https://api.github.com/repos/${REPO}/commits/$1" 2>/dev/null) || return 1
    COMMIT_SHA=$(grep -m1 -o '"sha": *"[0-9a-f]\{40\}"' <<<"$json" \
                 | grep -o '[0-9a-f]\{40\}') || return 1
    COMMIT_DATE=$(grep -m1 -o '"date": *"[^"]*"' <<<"$json" | cut -d'"' -f4 | cut -c1-10)
    COMMIT_MSG=$(grep -m1 -o '"message": *"\([^"\\]\|\\.\)*"' <<<"$json" \
                 | sed -e 's/^"message": *"//' -e 's/"$//' -e 's/\\n.*//' -e 's/\\"/"/g')
    [ -n "$COMMIT_SHA" ]
}

COMMIT_LINE=""
if [ -n "$BRANCH" ]; then
    REF_NAME="$BRANCH"
else
    if [ -z "$VERSION" ]; then
        LATEST=$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
                 | grep '"tag_name"' | cut -d'"' -f4 2>/dev/null || true)
        if [ -n "$LATEST" ]; then
            VERSION="$LATEST"
        else
            VERSION="main"
            warn "No releases found — installing from main branch."
            echo ""
        fi
    fi
    REF_NAME="$VERSION"
fi

# Only a release tag (v<hbc-version>-r<n>) identifies a build by itself. Anything
# else -- HBA_BRANCH, HBA_VERSION=dev / main / a commit hash, or the main fallback --
# is resolved to the commit it points at.
if [ -z "$BRANCH" ] && [[ "$VERSION" =~ ^v[0-9] ]]; then
    BASE_URL="https://raw.githubusercontent.com/${REPO}/${VERSION}"
    DISPLAY_REF="version : ${VERSION}"
elif [ -n "${HBA_INSTALLER_SHA:-}" ] || resolve_commit "$REF_NAME"; then
    # Handed over by the installer that started this run: use the commit it resolved. A
    # second lookup can fail (GitHub API rate limit) or find a newer commit, and then the
    # files would come from another commit than this installer.
    if [ -n "${HBA_INSTALLER_SHA:-}" ]; then
        COMMIT_SHA="$HBA_INSTALLER_SHA"
        COMMIT_DATE="${HBA_INSTALLER_DATE:-}"
        COMMIT_MSG="${HBA_INSTALLER_MSG:-}"
    fi
    # Not a release: show which commit this is, and download every file from that
    # exact commit. Fetching by branch name can mix commits within one run, because
    # raw.githubusercontent.com caches each branch file for a few minutes.
    BASE_URL="https://raw.githubusercontent.com/${REPO}/${COMMIT_SHA}"
    DISPLAY_REF="branch  : ${REF_NAME} @ ${COMMIT_SHA:0:7} (${COMMIT_DATE})"
    COMMIT_LINE="commit  : ${COMMIT_MSG}"
else
    BASE_URL="https://raw.githubusercontent.com/${REPO}/${REF_NAME}"
    DISPLAY_REF="branch  : ${REF_NAME} (latest commit unknown — offline, API rate limit or unknown branch)"
fi

# ── Run the installer that belongs to the target ──────────────────────────────
# The usage line always fetches install.sh from main, but the file list must match
# the version being installed: main's r21 installer aborted half-way on dev because
# it still listed hba_strategy_dynamic_v2.yaml, which dev had renamed. So fetch
# install.sh from the exact commit/tag being installed and run that instead.
# HBA_INSTALLER_SELF stops the hand-off from repeating; targets older than this
# change simply run their own script.
if [ -z "${HBA_INSTALLER_SELF:-}" ]; then
    _self=$(mktemp)
    if curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 60 \
            "${BASE_URL}/install.sh" -o "$_self" 2>/dev/null && [ -s "$_self" ]; then
        export HBA_INSTALLER_SELF=1
        export HBA_INSTALLER_TMP="$_self"
        [ -n "$BRANCH" ] && export HBA_BRANCH="$BRANCH"
        [ -z "$BRANCH" ] && export HBA_VERSION="$VERSION"
        if [ -n "${COMMIT_SHA:-}" ]; then
            export HBA_INSTALLER_SHA="$COMMIT_SHA"
            export HBA_INSTALLER_DATE="${COMMIT_DATE:-}"
            export HBA_INSTALLER_MSG="${COMMIT_MSG:-}"
        fi
        exec bash "$_self"
    fi
    rm -f "$_self"
    warn "Could not fetch the installer of ${REF_NAME}; continuing with this one."
    echo ""
fi
# The temporary copy this run was started from (see above): bash has read it by now
[ -n "${HBA_INSTALLER_TMP:-}" ] && rm -f "$HBA_INSTALLER_TMP"

if [ -n "$BRANCH" ] || ! [[ "$VERSION" =~ ^v[0-9] ]]; then
    warn "Installing '${REF_NAME}', not a release — this may be unstable."
    echo ""
fi

# ── Download helper ───────────────────────────────────────────────────────────
# Nothing is written into the configuration until every file has been downloaded and
# checked. A download that fails halfway (network, GitHub) used to stop the script with
# some files new and the rest old -- and HBA's files only work as one set -- or left a
# file cut off in the middle. download() fetches into a staging folder inside the config
# directory (same disk, so putting a file in place is a rename); install_staged moves
# them all at the end. Any failure before that leaves the installation as it was.

STAGE="${CONFIG_DIR}/.hba_install.$$"
STAGED=()
INSTALLED=false
mkdir -p "$STAGE"

cleanup() {
    rm -rf "$STAGE"
    if [ "$INSTALLED" = false ]; then
        echo ""
        warn "Installation stopped before any file was changed. Your HBA files are as they were."
    fi
}
trap cleanup EXIT

download() {
    local src="$1" dst="$2" tmp
    tmp="${STAGE}/$(printf '%s' "${dst#"${CONFIG_DIR}/"}" | tr '/' '_')"
    if ! curl -fsSL --retry 3 --retry-delay 2 --connect-timeout 15 --max-time 120 \
            "${BASE_URL}/${src}" -o "$tmp"; then
        echo "ERROR: could not download ${src}."
        return 1
    fi
    # Complete? Every HBA file is text that ends with a line break.
    if [ ! -s "$tmp" ] || [ -n "$(tail -c1 "$tmp")" ]; then
        echo "ERROR: ${src} arrived empty or cut off."
        return 1
    fi
    STAGED+=("${tmp}|${dst}")
}

install_staged() {
    local pair
    for pair in "${STAGED[@]}"; do
        mv -f "${pair%%|*}" "${pair#*|}"
    done
    INSTALLED=true
}

# ── Header ────────────────────────────────────────────────────────────────────

echo ""
hr
echo "  Home Battery Assistant — installer"
echo "  ${DISPLAY_REF}"
[ -n "$COMMIT_LINE" ] && echo "  ${COMMIT_LINE}"
echo "  Target  : ${CONFIG_DIR}"
hr
echo ""

# ── Create directories ────────────────────────────────────────────────────────

mkdir -p "${CONFIG_DIR}/packages/hba"
mkdir -p "${CONFIG_DIR}/lovelace"

# ── Core HBA files — always overwrite ────────────────────────────────────────
# Safe to overwrite on every update; no user-editable content in these files.

echo "Downloading (nothing is changed until all files are in):"

CORE_FILES=(
    packages/hba/hba_helpers.yaml
    packages/hba/hba_strategies_core.yaml
    packages/hba/hba_strategy_charge_pv.yaml
    packages/hba/hba_strategy_charge_sell.yaml
    packages/hba/hba_strategy_dynamic.yaml
    packages/hba/hba_strategy_planned.yaml
    packages/hba/hba_strategy_others.yaml
    packages/hba/hba_strategy_self_consumption.yaml
    packages/hba/hba_strategy_timed.yaml
    packages/hba/hba_notifications.yaml
    packages/hba/hba_presence.yaml
    packages/hba/hba_savings.yaml
    lovelace/battery_assistant.yaml
)

for f in "${CORE_FILES[@]}"; do
    download "$f" "${CONFIG_DIR}/${f}"
    ok "$f"
done

# HBC-based dashboard (optional — only shown once registered in configuration.yaml, see README
# "HBC-based dashboard"): the HBA dashboard until 2026-12-09, kept for users switching from HBC.
download "lovelace/battery_assistant_hbc.yaml" "${CONFIG_DIR}/lovelace/battery_assistant_hbc.yaml"
ok "lovelace/battery_assistant_hbc.yaml  (HBC-based dashboard, optional)"

# HBA dev dashboard with levels and help (README "HBA dev dashboard"), with the helpers it needs. Only when
# installing the dev branch, or when it is already there: a release does not add a preview, but keeps an existing
# copy up to date (user 2026-12-24: copied by hand it stayed behind, without the Savings graphs and new settings).
if [ "$REF_NAME" = "dev" ] || [ -f "${CONFIG_DIR}/lovelace/hba_dev.yaml" ]; then
    download "lovelace/hba_dev.yaml" "${CONFIG_DIR}/lovelace/hba_dev.yaml"
    ok "lovelace/hba_dev.yaml  (HBA dev dashboard with levels, optional)"
    download "packages/hba/hba_dev_dashboard.yaml" "${CONFIG_DIR}/packages/hba/hba_dev_dashboard.yaml"
    ok "packages/hba/hba_dev_dashboard.yaml  (its level and help settings)"
fi

echo ""

# ── HBC coexistence file ──────────────────────────────────────────────────────
# Only needed while Home Battery Control (HBC) is or was installed (user 2026-12-08: a
# production install kept getting it after HBC was removed, with its leftover warnings).
# HBC found in the places its install guide uses -> install / update without asking:
#   - packages/house_battery_control.yaml or packages/house_battery_control_config.yaml
#     (HBC docs/01-getting-started.md: both go in packages/);
#   - HBC's Node-RED flows: house_battery_control entities in the Node-RED add-on's
#     flows.json (/addon_configs/a0d7b954_nodered/ now, /config/node-red/ on older add-ons).
# Not found -> ask, unless packages/hba/.no_hbc exists (written when the answer is no).
# Removing the file waits until all downloads are in (see "Put the downloaded files in place").

COEX="packages/hba/hba_hbc_coexistence.yaml"
NO_HBC="packages/hba/.no_hbc"
COEX_REMOVE=false
COEX_MARK=false
COEX_UNMARK=false
HBC_FOUND=""
for _f in packages/house_battery_control.yaml packages/house_battery_control_config.yaml; do
    if [ -f "${CONFIG_DIR}/${_f}" ]; then
        HBC_FOUND="$_f"
        break
    fi
done
if [ -z "$HBC_FOUND" ]; then
    for _f in /addon_configs/a0d7b954_nodered/flows.json "${CONFIG_DIR}/node-red/flows.json"; do
        if [ -f "$_f" ] && grep -q "house_battery_control" "$_f"; then
            HBC_FOUND="$_f"
            break
        fi
    done
fi

if [ -n "$HBC_FOUND" ]; then
    download "$COEX" "${CONFIG_DIR}/${COEX}"
    ok "${COEX}  (HBC found: ${HBC_FOUND})"
    if [ -f "${CONFIG_DIR}/${NO_HBC}" ]; then COEX_UNMARK=true; fi
elif [ -f "${CONFIG_DIR}/${NO_HBC}" ]; then
    if [ -f "${CONFIG_DIR}/${COEX}" ]; then
        COEX_REMOVE=true
    else
        say "HBC coexistence file skipped (${NO_HBC} exists)."
    fi
elif [ -f "${CONFIG_DIR}/${COEX}" ]; then
    say "HBC not found in packages/ or in Node-RED's flows.json."
    if ask "Remove the HBC coexistence file? (keep it if HBC is installed somewhere else)"; then
        COEX_REMOVE=true
        COEX_MARK=true
    else
        download "$COEX" "${CONFIG_DIR}/${COEX}"
        ok "${COEX} (updated)"
    fi
elif ask "Install HBC coexistence file? (only needed if you have or previously had Home Battery Control / Node-RED)"; then
    download "$COEX" "${CONFIG_DIR}/${COEX}"
    ok "${COEX}"
else
    COEX_MARK=true
fi
echo ""

# ── hba_config.yaml — first install only ─────────────────────────────────────
# Contains the user's P1 sensor definition. Never overwritten after initial
# install to avoid losing their configuration.

CONFIG_PKG="packages/hba/hba_config.yaml"
if [ ! -f "${CONFIG_DIR}/${CONFIG_PKG}" ]; then
    download "$CONFIG_PKG" "${CONFIG_DIR}/${CONFIG_PKG}"
    ok "${CONFIG_PKG} (created)"
    warn "Edit packages/hba/hba_config.yaml to define your P1 meter sensor."
    echo ""
else
    say "packages/hba/hba_config.yaml already exists — skipped (your config is preserved)."
    echo ""
fi

# ── hba_config.yaml.example — always refreshed ───────────────────────────────
# The user's hba_config.yaml is never overwritten, so it never gets new examples
# (e.g. the ADVANCED per-phase sensors). Keep the latest template next to it as
# .example: HA only loads *.yaml from packages/, so this file is never loaded.

download "$CONFIG_PKG" "${CONFIG_DIR}/${CONFIG_PKG}.example"
ok "${CONFIG_PKG}.example (latest examples to copy from — not loaded by HA)"
echo ""

# ── Marstek battery files — ask if none found ─────────────────────────────────
# If the user already has marstek files (with their IPs set), skip entirely.
# On a fresh install, offer to download them and prompt for battery count.

MARSTEK_FOUND=false
for _f in "${CONFIG_DIR}"/packages/hba/marstek_m*.yaml; do
    [ -f "$_f" ] && MARSTEK_FOUND=true && break
done

if [ "$MARSTEK_FOUND" = false ]; then
    echo "Marstek battery files:"
    say "No marstek_m*.yaml files found in packages/hba/."
    echo ""
    if ask "Download Marstek Modbus TCP files?"; then
        BAT_COUNT=0
        while [ "$BAT_COUNT" -lt 1 ] || [ "$BAT_COUNT" -gt 6 ]; do
            read -rp "  ? How many batteries do you have? (1–6): " BAT_COUNT
            BAT_COUNT=$(echo "$BAT_COUNT" | tr -d '[:space:]')
        done
        echo ""
        for n in $(seq 1 "$BAT_COUNT"); do
            download "packages/hba/marstek_m${n}_modbus_tcp.yaml" \
                     "${CONFIG_DIR}/packages/hba/marstek_m${n}_modbus_tcp.yaml"
            ok "packages/hba/marstek_m${n}_modbus_tcp.yaml"
        done
        echo ""
        warn "Edit each packages/hba/marstek_m*.yaml and replace the IP placeholder with your battery's IP."
        echo ""
    fi
else
    say "Marstek files already present — skipped."
    echo ""
fi

# ── Put the downloaded files in place ─────────────────────────────────────────

install_staged
ok "${#STAGED[@]} files installed"

# HBC coexistence: the decision made above, now that nothing can stop the install.
if [ "$COEX_UNMARK" = true ]; then
    rm -f "${CONFIG_DIR}/${NO_HBC}"
    say "Removed ${NO_HBC}: HBC is installed again."
fi
if [ "$COEX_MARK" = true ]; then
    : > "${CONFIG_DIR}/${NO_HBC}"
    say "Wrote ${NO_HBC}: the installer will not ask about HBC again (delete it to be asked)."
fi
if [ "$COEX_REMOVE" = true ]; then
    mv -f "${CONFIG_DIR}/${COEX}" "${CONFIG_DIR}/${COEX}.removed"
    ok "${COEX} moved to ${COEX}.removed (HA only loads *.yaml)"
    say "After the restart, remove what shows as 'not provided' in Settings > Entities: search"
    say "hba_hbc, hba_take_control, hba_yield_to_hbc and conflict_guard."
fi

# ── Obsolete files — removed on update ───────────────────────────────────────
# Files a previous HBA version shipped that no longer exist. Left on disk they
# would keep loading. hba_strategy_dynamic_v2.yaml (renamed to
# hba_strategy_dynamic.yaml in r22, which also replaced the old Dynamic v1 file
# of that name) would define sensor.hba_energy_prices_data a second time.
# hba_labs_presence.yaml was renamed to hba_presence.yaml in r28 (entity IDs without "labs", user 2026-11-25);
# both files loaded together would define the presence helpers twice.
# hba_price_outlook.yaml was on dev builds only (2026-12-13 .. 12-19) and was dropped: a season simulation on
# prod prices gave it ~EUR 0-4 a winter (user 2026-12-19). Left behind it would keep running every night.

OBSOLETE_FILES=(
    packages/hba/hba_strategy_dynamic_v2.yaml
    packages/hba/hba_labs_presence.yaml
    packages/hba/hba_price_outlook.yaml
)

for f in "${OBSOLETE_FILES[@]}"; do
    if [ -f "${CONFIG_DIR}/${f}" ]; then
        rm -f "${CONFIG_DIR}/${f}"
        ok "$f (obsolete — removed)"
    fi
done

echo ""

# ── Battery files: still up to date? ──────────────────────────────────────────
# Battery files hold the user's IP address, so the installer never overwrites them --
# and fixes made to them never arrive (a hub timeout of 5 s instead of 20 s: a battery
# that drops out holds up the others 4x shorter; 24 slow registers polled every 5 min
# instead of every 30 s). This only looks and warns; it changes no battery file.
#   - HBA's own files (packages/hba/marstek_mN_modbus_tcp.yaml): compared with this
#     version, host and port lines aside. Different -> the new version is put next to
#     it as <file>.new (HA only loads *.yaml), to copy the IP address into.
#   - Other Marstek Modbus files anywhere under packages/ (fonske's originals, as HBC
#     users have them): checked for the two settings above.
#   - Two files with the same name under packages/: HA keeps only one of them, and
#     which one is not obvious (an old copy in a subfolder replaced the new file on a
#     production install, 2026-11-11).

echo "Battery files:"
BAT_WARN=false
while IFS= read -r _f; do
    grep -q "forcible_charge" "$_f" 2>/dev/null || continue
    grep -q "^modbus:" "$_f" 2>/dev/null || continue
    _rel="${_f#"${CONFIG_DIR}/"}"
    if [[ "$_rel" =~ ^packages/hba/marstek_m[1-6]_modbus_tcp\.yaml$ ]]; then
        _ref="${STAGE}/ref_$(basename "$_rel")"
        if curl -fsSL --retry 2 --connect-timeout 15 --max-time 60 "${BASE_URL}/${_rel}" -o "$_ref" 2>/dev/null \
                && [ -s "$_ref" ]; then
            if cmp -s <(grep -vE '^[[:space:]]*(host|port):' "$_f") \
                      <(grep -vE '^[[:space:]]*(host|port):' "$_ref"); then
                rm -f "${_f}.new"
            else
                cp "$_ref" "${_f}.new"
                BAT_WARN=true
                warn "${_rel} is not the version of this release."
                say "The new one is next to it as $(basename "$_rel").new: put your battery's IP"
                say "address (host:) in it, rename it over the old file, restart Home Assistant."
            fi
        fi
    else
        _issues=""
        _t=$(grep -m1 -E '^[[:space:]]*timeout:' "$_f" | grep -oE '[0-9]+' | head -n1 || true)
        if [ -n "$_t" ] && [ "$_t" -gt 5 ]; then
            _issues="timeout: ${_t} (HBA's files use 5: a battery that drops out holds up the others much shorter)"
        fi
        _slow=$(grep -cE '^[[:space:]]*scan_interval:[[:space:]]*300' "$_f" || true)
        if [ "${_slow:-0}" -lt 20 ]; then
            [ -n "$_issues" ] && _issues="${_issues}; "
            _issues="${_issues}cell voltages and counters polled every 30 s (HBA's files: every 5 min, so commands wait less)"
        fi
        if [ -n "$_issues" ]; then
            BAT_WARN=true
            warn "${_rel} is a Marstek battery file that is not HBA's current one:"
            say "${_issues}."
            say "It works, but see README → Marstek battery files for what HBA's files change."
        fi
    fi
done < <(find "${CONFIG_DIR}/packages" -type f -name '*.yaml' 2>/dev/null | sort)

_dups=$(find "${CONFIG_DIR}/packages" -type f \( -name 'hba_*.yaml' -o -name 'marstek_*.yaml' \) 2>/dev/null \
        | sed 's|.*/||' | sort | uniq -d)
for _b in $_dups; do
    BAT_WARN=true
    warn "More than one file named ${_b} under packages/ — Home Assistant loads only one of them:"
    find "${CONFIG_DIR}/packages" -type f -name "$_b" | sed "s|^${CONFIG_DIR}/|      |"
    say "Remove the old copy, or rename it so it no longer ends in .yaml."
done
[ "$BAT_WARN" = false ] && ok "battery files are up to date"
echo ""

# ── configuration.yaml checks ─────────────────────────────────────────────────

CONF="${CONFIG_DIR}/configuration.yaml"
NEEDS_ACTION=false

if ! grep -q "include_dir_named packages" "$CONF" 2>/dev/null; then
    warn "Packages directory not included in configuration.yaml. Add:"
    echo ""
    echo "homeassistant:"
    echo "  packages: !include_dir_named packages"
    echo ""
    NEEDS_ACTION=true
fi

if ! grep -q "home-battery-assistant" "$CONF" 2>/dev/null; then
    warn "Dashboard not registered in configuration.yaml. Add:"
    echo ""
    echo "lovelace:"
    echo "  dashboards:"
    echo "    home-battery-assistant:"
    echo "      mode: yaml"
    echo "      title: Home Battery Assistant"
    echo "      icon: mdi:home-battery"
    echo "      filename: lovelace/battery_assistant.yaml"
    echo ""
    NEEDS_ACTION=true
fi

if ! grep -qE "^\s*- modbus" "$CONF" 2>/dev/null; then
    warn "Modbus domain not excluded from logbook in configuration.yaml."
    say "HBA writes ~280 000 Modbus register entries/day — without this the logbook"
    say "is flooded with internal battery control calls."
    echo ""
    echo "logbook:"
    echo "  exclude:"
    echo "    domains:"
    echo "      - modbus"
    echo ""
    say "Skip this if you have other Modbus integrations whose service calls"
    say "you want to keep visible in the logbook."
    echo ""
    NEEDS_ACTION=true
fi

# The preview dashboard became the HBA dashboard on 2026-12-09 (user): an old copy is no longer
# updated. Only a reminder; the file and its registration are the user's to remove.
if [ -f "${CONFIG_DIR}/lovelace/battery_assistant_preview.yaml" ]; then
    warn "The HBA preview dashboard is still installed but no longer updated:"
    say "lovelace/battery_assistant_preview.yaml (usually /hba-preview/). Its content is now the"
    say "Home Battery Assistant dashboard. Remove its 'lovelace: dashboards:' entry from"
    say "configuration.yaml and delete the file when you no longer need it."
    echo ""
fi

# ── Done ──────────────────────────────────────────────────────────────────────

hr
echo "  Installed ${DISPLAY_REF#* : }"
echo ""
echo "  Done! Next steps:"
echo ""
if [ "$NEEDS_ACTION" = true ]; then
echo "  1. Update configuration.yaml (see warnings above)"
echo "  2. Edit packages/hba/hba_config.yaml — define your P1 meter sensor"
echo "  3. Edit packages/hba/marstek_m*.yaml — set your battery IP addresses"
echo "  4. Restart Home Assistant"
echo "  5. Open the Home Battery Assistant dashboard and run onboarding"
else
echo "  1. Edit packages/hba/hba_config.yaml if you changed your P1 sensor setup"
echo "     (new examples, e.g. for advanced features: packages/hba/hba_config.yaml.example)"
echo "  2. Restart Home Assistant (or reload YAML)"
echo "  3. Check Advanced Settings on the dashboard — new features added in this"
echo "     release have individual 'Apply section defaults' buttons to initialize"
echo "     their settings without touching the rest of your configuration"
fi
echo ""
hr
echo ""
