#!/bin/bash

# ---
# Script to FreeUP Disk Space on Linux Systems
# Author: Enderson Menezes
# Date: 2024-02-16
# Inspired by: https://github.com/jlumbroso/free-disk-space
# ---

# Variables
# PRINCIPAL_DIR: String
# TESTING: Boolean (true or false)
# ANDROID_FILES: Boolean (true or false)
# DOTNET_FILES: Boolean (true or false)
# HASKELL_FILES: Boolean (true or false)
# TOOL_CACHE: Boolean (true or false)
# SWAP_STORAGE: Boolean (true or false)
# PACKAGES: String (separated by space)
# REMOVE_ONE_COMMAND: Boolean (true or false)
# REMOVE_FOLDERS: String (separated by space)
# RM_CMD: String (rm or rmz)
# RMZ_VERSION: String (default: 3.2.1)
# RMZ_SHA256: String (optional; required for unpinned rmz versions)
# STRICT: Boolean (default: false)

# Environment Variables
# AGENT_TOOLSDIRECTORY: String
# GITHUB_REF: String

# End the run if rmz setup prevents cleanup. Strict mode makes the failure visible to CI.
function exit_rmz_setup() {
    printf '%s\n' "$1"
    if [[ "${STRICT}" == "true" ]]; then
        exit 1
    fi
    exit 0
}

# Validate Variables
STRICT="${STRICT:-false}"
if [[ "${STRICT}" != "true" && "${STRICT}" != "false" ]]; then
    echo "Variable STRICT must be either 'true' or 'false'"
    exit 1
fi
if [[ -z "${PRINCIPAL_DIR}" ]]; then
    echo "Variable PRINCIPAL_DIR is not set"
    exit 0
fi
if [[ -z "${TESTING}" ]]; then
    TESTING="false"
fi
if [[ ${TESTING} == "true" ]]; then
    echo "Testing Mode"
    echo "We are running on GitHub Branch: ${GITHUB_REF}"
fi
if [[ -z "${ANDROID_FILES}" ]]; then
    echo "Variable ANDROID_FILES is not set"
    exit 0
fi
if [[ -z "${DOTNET_FILES}" ]]; then
    echo "Variable DOTNET_FILES is not set"
    exit 0
fi
if [[ -z "${HASKELL_FILES}" ]]; then
    echo "Variable HASKELL_FILES is not set"
    exit 0
fi
if [[ -z "${TOOL_CACHE}" ]]; then
    echo "Variable TOOL_CACHE is not set"
    exit 0
fi
if [[ -z "${SWAP_STORAGE}" ]]; then
    echo "Variable SWAP_STORAGE is not set"
    exit 0
fi
if [[ -z "${PACKAGES}" ]]; then
    echo "Variable PACKAGES is not set"
    exit 0
fi
if [[ ${PACKAGES} != "false" ]]; then
    if [[ ${PACKAGES} != *" "* ]]; then
        echo "Variable PACKAGES is not a list of strings"
        exit 0
    fi
fi
if [[ -z "${REMOVE_ONE_COMMAND}" ]]; then
    echo "Variable REMOVE_ONE_COMMAND is not set"
    exit 0
fi
if [[ -z "${REMOVE_FOLDERS}" ]]; then
    echo "Variable REMOVE_FOLDERS is not set"
    exit 0
fi
if [[ -z "${RM_CMD}" ]]; then
    echo "Variable RM_CMD is not set"
    exit 0
fi
if [[ "${RM_CMD}" != "rm" && "${RM_CMD}" != "rmz" ]]; then
    echo "Variable RM_CMD must be either 'rm' or 'rmz'"
    exit 0
fi
if [[ "${RM_CMD}" == "rmz" ]]; then
    if [[ -z "${RMZ_VERSION}" ]]; then
        exit_rmz_setup "Variable RMZ_VERSION is required when RM_CMD=rmz"
    fi
    if ! [[ "${RMZ_VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        exit_rmz_setup "RMZ_VERSION must be a semantic version like X.Y.Z (got: ${RMZ_VERSION})"
    fi
fi

# Validate Environment Variables
if [[ -z "${AGENT_TOOLSDIRECTORY}" ]]; then
    echo "Variable AGENT_TOOLSDIRECTORY is not set"
    exit 0
fi

# Validate Automatic Variables
if [[ -z "${GITHUB_REF}" ]]; then
    echo "Variable GITHUB_REF is not set"
fi

# Global Variables
TOTAL_RECOVERED_SPACE=0

# Package removals must never block CI: no interactive debconf prompts,
# no stdin reads, and a hard timeout per apt-get call
export DEBIAN_FRONTEND=noninteractive

# Verify Needed Packages

# Verify BC
COMMAND_BC=$(command -v bc)
if ! [[ -x "${COMMAND_BC}" ]]; then
    echo 'bc is not installed.'
    exit 0
fi

# Keep bc available during package removal without modifying the workspace.
if ! BC_TEMP_DIR=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/free-disk-space.XXXXXX"); then
    echo 'Failed to create a temporary directory for bc.'
    exit 1
fi
trap 'rm -rf "${BC_TEMP_DIR}" || true' EXIT
MY_BC="${BC_TEMP_DIR}/bc"
if ! cp "${COMMAND_BC}" "${MY_BC}"; then
    echo 'Failed to copy bc to the temporary directory.'
    exit 1
fi

# Setup rmz if needed
if [[ "${RM_CMD}" == "rmz" ]]; then
    echo "Installing rmz"
    arch="$(uname -m)"
    case "${arch}" in
        x86_64|amd64) ASSET="x86_64-unknown-linux-gnu-rmz" ;;
        aarch64|arm64) ASSET="aarch64-unknown-linux-gnu-rmz" ;;
        *) exit_rmz_setup "Unsupported arch: ${arch}" ;;
    esac

    EXPECTED_RMZ_SHA256="${RMZ_SHA256:-}"
    if [[ -z "${EXPECTED_RMZ_SHA256}" ]]; then
        case "${RMZ_VERSION}:${ASSET}" in
            3.2.1:x86_64-unknown-linux-gnu-rmz)
                EXPECTED_RMZ_SHA256="e2c2c07e731d9422dfe3f14e17e010c6dd5f7a4ad54a9c9bcd141cb8a5ec4fb1"
                ;;
            3.2.1:aarch64-unknown-linux-gnu-rmz)
                EXPECTED_RMZ_SHA256="62059f80a71715d6c4197c0729f157a9c1bbe537a5bdfa830397c47b3ae1ed74"
                ;;
            3.2.0:x86_64-unknown-linux-gnu-rmz)
                EXPECTED_RMZ_SHA256="7dc19b56caeab9611b578355bbc58c791d1830177651817dec339e0e926286ce"
                ;;
            3.2.0:aarch64-unknown-linux-gnu-rmz)
                EXPECTED_RMZ_SHA256="49f6aaddf00ac3e4ae2a7928d1d651ea708b0bedd577a94d08ece44414cf3a36"
                ;;
            *)
                exit_rmz_setup "RMZ_SHA256 is required for unpinned rmz version ${RMZ_VERSION} (${ASSET})"
                ;;
        esac
    fi
    if ! [[ "${EXPECTED_RMZ_SHA256}" =~ ^[0-9a-fA-F]{64}$ ]]; then
        exit_rmz_setup "RMZ_SHA256 must be exactly 64 hexadecimal characters"
    fi

    RMZ_RELEASE_URL="https://github.com/SUPERCILEX/fuc/releases/download/${RMZ_VERSION}/${ASSET}"

    # Download to a temporary file first so curl failures are detected, then install atomically
    if ! tmpfile=$(mktemp); then
        exit_rmz_setup "Failed to create a temporary file for the rmz download"
    fi
    # GitHub release downloads can return HTTP 618, which requires --retry-all-errors.
    # Leave time to start the last retry after two timeouts, including some slack for Retry-After.
    if ! curl -fsSL --retry 2 --retry-all-errors --retry-max-time 45 --max-time 15 \
        -o "${tmpfile}" "${RMZ_RELEASE_URL}"; then
        rm -f "${tmpfile}"
        exit_rmz_setup "Failed to download rmz from ${RMZ_RELEASE_URL}"
    fi
    if ! printf '%s  %s\n' "${EXPECTED_RMZ_SHA256}" "${tmpfile}" | sha256sum -c -; then
        rm -f "${tmpfile}"
        exit_rmz_setup "rmz checksum verification failed; refusing installation"
    fi
    RMZ_INSTALL_STATUS=0
    sudo install -m 0755 "${tmpfile}" /usr/local/bin/rmz || RMZ_INSTALL_STATUS=$?
    rm -f "${tmpfile}"
    # Best-effort mode can continue with an existing rmz executable if installation fails.
    if [[ "${RMZ_INSTALL_STATUS}" -ne 0 && "${STRICT}" == "true" ]]; then
        exit_rmz_setup "Failed to install rmz"
    fi

    # Verify rmz is present and executable (same style as bc check)
    COMMAND_RMZ=$(command -v rmz || true)
    if ! [[ -x "${COMMAND_RMZ}" ]]; then
        exit_rmz_setup "rmz is not installed or not executable."
    fi
fi

# If testing mode is enabled, run_rm will echo the commands (see run_rm definition).

# Functions

function apt_get() {
    # apt-get wrapper: bounded by timeout, never reads from stdin, output stays visible
    # so a stuck removal is diagnosable in CI logs instead of hanging silently
    timeout 600 sudo apt-get "$@" < /dev/null
}

function run_rm() {
    # RM wrapper: use RM_CMD to run either rm or rmz. In testing mode the command is echoed.
    if [[ "${TESTING:-false}" == "true" ]]; then
        if [[ "${RM_CMD}" == "rmz" ]]; then
            echo rmz "$@"
        else
            echo rm -r "$@"
        fi
        return 0
    fi

    if [[ "${RM_CMD}" == "rmz" ]]; then
        sudo rmz "$@"
    else
        sudo rm -r "$@"
    fi
}

function verify_free_disk_space(){
    FREE_SPACE_TMP=$(df -B1 "${PRINCIPAL_DIR}")
    echo "${FREE_SPACE_TMP}" | awk 'NR==2 {print $4}'
}

function convert_bytes_to_mb(){
    echo "scale=2; $1 / 1024 / 1024" | "${MY_BC}"
}

function verify_free_space_in_mb(){
    DATA_TO_CONVERT=$(verify_free_disk_space)
    convert_bytes_to_mb "${DATA_TO_CONVERT}"
}

function update_and_echo_free_space(){
    IS_AFTER_OR_BEFORE=$1
    if [[ "${IS_AFTER_OR_BEFORE}" == "before" ]]; then
        SPACE_BEFORE=$(verify_free_space_in_mb)
        LINUX_TIMESTAMP_BEFORE=$(date +%s)
    else
        SPACE_AFTER=$(verify_free_space_in_mb)
        LINUX_TIMESTAMP_AFTER=$(date +%s)
        FREEUP_SPACE=$(echo "scale=2; ${SPACE_AFTER} - ${SPACE_BEFORE}" | "${MY_BC}")
        echo "FreeUp Space: ${FREEUP_SPACE} MB"
        echo "Time Elapsed: $((LINUX_TIMESTAMP_AFTER - LINUX_TIMESTAMP_BEFORE)) seconds"
        TOTAL_RECOVERED_SPACE=$(echo "scale=2; ${TOTAL_RECOVERED_SPACE} + ${FREEUP_SPACE}" | "${MY_BC}")
    fi
}

function remove_android_library_folder(){
    echo "🤖 Removing Android Folder"
    update_and_echo_free_space "before"
    
    # Remove Android SDK directories (common locations)
    run_rm -f /usr/local/lib/android || true
    run_rm -f /opt/android || true
    run_rm -f /usr/local/android-sdk || true
    run_rm -f /home/runner/Android || true
    
    # Remove Android packages if they exist
    ANDROID_PACKAGES=$(dpkg -l | grep -E "^ii.*(android|adb)" | awk '{print $2}' | tr '\n' ' ' || true)
    if [[ -n "${ANDROID_PACKAGES}" ]]; then
        echo "Removing Android packages: ${ANDROID_PACKAGES}"
        # shellcheck disable=SC2086
        apt_get remove -y ${ANDROID_PACKAGES} --fix-missing || true
        apt_get autoremove -y || true
        apt_get clean || true
    fi
    
    update_and_echo_free_space "after"
    echo "-"
}

function remove_dot_net_library_folder(){
    echo "📄 Removing .NET Folder"
    update_and_echo_free_space "before"
    
    # Remove .NET installation directories
    run_rm -f /usr/share/dotnet || true
    
    # Remove .NET documentation directories
    run_rm -f /usr/share/doc/dotnet-* || true
    
    # Remove .NET packages if they exist
    DOTNET_PACKAGES=$(dpkg -l | grep -E "^ii.*dotnet" | awk '{print $2}' | tr '\n' ' ' || true)
    if [[ -n "${DOTNET_PACKAGES}" ]]; then
        echo "Removing .NET packages: ${DOTNET_PACKAGES}"
        # shellcheck disable=SC2086
        apt_get remove -y ${DOTNET_PACKAGES} --fix-missing || true
        apt_get autoremove -y || true
        apt_get clean || true
    fi
    
    update_and_echo_free_space "after"
    echo "-"
}

function remove_haskell_library_folder(){
    echo "📄 Removing Haskell Folder"
    update_and_echo_free_space "before"
    
    # Remove Haskell directories
    run_rm -f /opt/ghc || true
    run_rm -f /usr/local/.ghcup || true
    run_rm -f /opt/cabal || true
    run_rm -f /home/runner/.ghcup || true
    run_rm -f /home/runner/.cabal || true
    
    # Remove Haskell packages if they exist
    HASKELL_PACKAGES=$(dpkg -l | grep -E "^ii.*(ghc|haskell|cabal)" | awk '{print $2}' | tr '\n' ' ' || true)
    if [[ -n "${HASKELL_PACKAGES}" ]]; then
        echo "Removing Haskell packages: ${HASKELL_PACKAGES}"
        # shellcheck disable=SC2086
        apt_get remove -y ${HASKELL_PACKAGES} --fix-missing || true
        apt_get autoremove -y || true
        apt_get clean || true
    fi
    
    update_and_echo_free_space "after"
    echo "-"
}

function remove_package(){
    PACKAGE_NAME=$1
    echo "📦 Removing ${PACKAGE_NAME}"
    update_and_echo_free_space "before"
    apt_get remove -y "${PACKAGE_NAME}" --fix-missing || true
    update_and_echo_free_space "after"
    echo "-"
}

function remove_multi_packages_one_command(){
    PACKAGES_TO_REMOVE=$1
    echo "📦 Removing ${PACKAGES_TO_REMOVE}"
    update_and_echo_free_space "before"
    # Unquoted on purpose: apt-get resolves the glob patterns itself
    # shellcheck disable=SC2086
    apt_get remove -y ${PACKAGES_TO_REMOVE} --fix-missing || true
    update_and_echo_free_space "after"
    echo "-"
}

function remove_tool_cache(){
    echo "🧹 Removing Tool Cache"
    update_and_echo_free_space "before"
    run_rm -f "${AGENT_TOOLSDIRECTORY}" || true
    update_and_echo_free_space "after"
    echo "-"
}

function get_active_swap_files(){
    local PROC_SWAPS_FILE="${1:-/proc/swaps}"
    awk 'NR > 1 && $2 == "file" {print $1}' "${PROC_SWAPS_FILE}"
}

function remove_swap_storage(){
    # eye emoji see swap
    echo "👁️‍🗨️ See Swap"
    free -h
    echo "🧹 Removing Swap Storage"
    local ACTIVE_SWAP_FILES
    ACTIVE_SWAP_FILES=$(get_active_swap_files "${PROC_SWAPS_FILE:-/proc/swaps}") || true
    local SWAP_FILE
    while IFS= read -r SWAP_FILE; do
        [[ -z "${SWAP_FILE}" ]] && continue
        if sudo swapoff "${SWAP_FILE}"; then
            run_rm -f "${SWAP_FILE}" || true
        else
            echo "::warning::Could not disable swap file ${SWAP_FILE}; leaving it in place"
        fi
    done <<< "${ACTIVE_SWAP_FILES}"
    echo "🧹 Removed Swap Storage"
    free -h
    echo "-"
}

function get_active_runner_runtime_paths(){
    # Prints the canonical paths of the Node.js runtimes referenced by the
    # runner's cached externals links; prints nothing when the layout does not
    # exist (e.g. runners without cached externals).
    local RUNNER_HOME_DIR="${RUNNER_HOME:-/home/runner/actions-runner}"
    local RUNTIME_PATH
    for RUNTIME_PATH in "${RUNNER_HOME_DIR}"/cached/*/externals/node*; do
        if [[ -e "${RUNTIME_PATH}" ]]; then
            realpath "${RUNTIME_PATH}" 2>/dev/null || true
        fi
    done
}

function is_active_runner_runtime_path(){
    # Returns 0 when the candidate overlaps an active runner runtime (it is the
    # runtime, contains it, or is contained by it), 1 otherwise.
    local CANDIDATE
    if ! CANDIDATE=$(realpath "$1" 2>/dev/null); then
        CANDIDATE="$1"
    fi
    local RUNTIME_PATHS
    RUNTIME_PATHS=$(get_active_runner_runtime_paths) || true
    local RUNTIME_PATH
    while IFS= read -r RUNTIME_PATH; do
        [[ -z "${RUNTIME_PATH}" ]] && continue
        if [[ "${CANDIDATE}" == "/" || "${CANDIDATE}" == "${RUNTIME_PATH}" || "${CANDIDATE}" == "${RUNTIME_PATH}"/* || "${RUNTIME_PATH}" == "${CANDIDATE}"/* ]]; then
            return 0
        fi
    done <<< "${RUNTIME_PATHS}"
    return 1
}

function remove_folder(){
    FOLDER=$1
    echo "📁 Removing ${FOLDER}"
    run_rm -f "${FOLDER}" || true
}

function remove_folders(){
    # Removes a space-separated list of folders, measuring freed space once for
    # the whole phase (per-folder df measurements would race under parallelism).
    # Paths overlapping the active runner runtime are skipped with a warning.
    FOLDERS_TO_REMOVE=$1
    echo "📁 Removing folders: ${FOLDERS_TO_REMOVE}"
    update_and_echo_free_space "before"
    SAFE_FOLDERS_TO_REMOVE=()
    # Unquoted on purpose: shell word-splitting and glob expansion apply here.
    # shellcheck disable=SC2086
    for FOLDER in ${FOLDERS_TO_REMOVE}; do
        if is_active_runner_runtime_path "${FOLDER}"; then
            echo "::warning::Skipping ${FOLDER}: it overlaps the active GitHub Actions Node.js runtime"
        else
            SAFE_FOLDERS_TO_REMOVE+=("${FOLDER}")
        fi
    done
    if [[ "${RM_CMD}" == "rm" && "${TESTING}" != "true" ]]; then
        # One rm per folder, up to nproc workers. rmz is skipped here: it already
        # parallelizes internally, so concurrent rmz processes would oversubscribe.
        if [[ ${#SAFE_FOLDERS_TO_REMOVE[@]} -gt 0 ]]; then
            printf '%s\n' "${SAFE_FOLDERS_TO_REMOVE[@]}" | xargs -n1 -P "$(nproc)" sudo rm -rf || true
        fi
    else
        for FOLDER in "${SAFE_FOLDERS_TO_REMOVE[@]}"; do
            remove_folder "${FOLDER}"
        done
    fi
    update_and_echo_free_space "after"
    echo "-"
}

# Remove Libraries
if [[ ${ANDROID_FILES} == "true" ]]; then
    remove_android_library_folder
fi
if [[ ${DOTNET_FILES} == "true" ]]; then
    remove_dot_net_library_folder
fi
if [[ ${HASKELL_FILES} == "true" ]]; then
    remove_haskell_library_folder
fi
if [[ ${PACKAGES} != "false" ]]; then
    if [[ ${REMOVE_ONE_COMMAND} == "true" ]]; then
        remove_multi_packages_one_command "${PACKAGES}"
    else
        for PACKAGE in ${PACKAGES}; do
            remove_package "${PACKAGE}"
        done
    fi
    # Single autoremove/clean pass for the whole packages phase instead of one per
    # package: each autoremove re-resolves the full dependency tree
    echo "📦 Running final autoremove and clean"
    update_and_echo_free_space "before"
    apt_get autoremove -y || true
    apt_get clean || true
    update_and_echo_free_space "after"
    echo "-"
fi
if [[ ${TOOL_CACHE} == "true" ]]; then
    remove_tool_cache
fi
if [[ ${SWAP_STORAGE} == "true" ]]; then
    remove_swap_storage
fi
if [[ ${REMOVE_FOLDERS} != "false" ]]; then
    remove_folders "${REMOVE_FOLDERS}"
fi
echo "Total Recovered Space: ${TOTAL_RECOVERED_SPACE} MB"
