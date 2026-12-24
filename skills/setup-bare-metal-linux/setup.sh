#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: bash setup.sh [check]
       bash setup.sh git REPO_ROOT NAME EMAIL
       bash setup.sh screen
       bash setup.sh cuda-exec TOOLKIT_DIR COMMAND [ARG...]

check      Inspect installed tools, NVIDIA driver, and CUDA toolkits; no writes.
git        Set the supplied identity in the named repository, not globally.
screen     Install the bundled ~/.screenrc only if it does not exist.
cuda-exec  Run one command with an existing CUDA toolkit; no profile changes.
EOF
}

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

check() {
    local tool path toolkit
    uname -smr
    if [[ -r /etc/os-release ]]; then
        sed -n '/^PRETTY_NAME=/p' /etc/os-release
    fi
    for tool in git python3 conda screen vim emacs nvidia-smi nvcc; do
        if path=$(command -v "$tool"); then
            printf '%s: %s\n' "$tool" "$path"
        else
            printf '%s: not on PATH\n' "$tool"
        fi
    done
    if command -v nvidia-smi >/dev/null; then
        if ! nvidia-smi --query-gpu=name,driver_version --format=csv,noheader; then
            printf 'NVIDIA driver check failed; GPU setup is not verified.\n' >&2
        fi
    fi
    for toolkit in /usr/local/cuda /usr/local/cuda-*; do
        if [[ -x "$toolkit/bin/nvcc" ]]; then
            printf 'CUDA toolkit: %s\n' "$toolkit"
        fi
    done
}

if [[ "${1:-}" == -h || "${1:-}" == --help ]]; then
    usage
    exit 0
fi
[[ "$(uname -s)" == Linux ]] || fail 'run this skill on the target Linux host'

case "${1:-check}" in
    check)
        (( $# <= 1 )) || fail 'check takes no arguments'
        check
        ;;
    git)
        (( $# == 4 )) || fail 'git requires REPO_ROOT NAME EMAIL'
        (( EUID != 0 )) || fail 'run git as the target user, not root'
        [[ -n "${3//[[:space:]]/}" && -n "${4//[[:space:]]/}" ]] || fail 'provide both a name and an email'
        command -v git >/dev/null || fail 'git is not installed'
        prefix=$(git -C "$2" rev-parse --show-prefix) || fail 'provide the root of an existing Git worktree'
        [[ -z "$prefix" && "$(git -C "$2" rev-parse --is-inside-work-tree)" == true ]] ||
            fail 'provide the root of an existing Git worktree'
        git -C "$2" config --local --replace-all -- user.name "$3"
        git -C "$2" config --local --replace-all -- user.email "$4"
        printf 'Git identity set in %s (local only).\n' "$2"
        ;;
    screen)
        (( $# == 1 )) || fail 'screen takes no arguments'
        (( EUID != 0 )) || fail 'run screen as the target user, not root'
        skill_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
        source_file="$skill_dir/config/screenrc"
        target="$HOME/.screenrc"
        [[ -f "$source_file" ]] || fail "missing bundled configuration: $source_file"
        if [[ -f "$target" && ! -L "$target" ]] && cmp -s -- "$source_file" "$target"; then
            printf '%s already matches the bundled configuration.\n' "$target"
        elif [[ -e "$target" || -L "$target" ]]; then
            fail "$target exists; review the difference before replacing it"
        else
            (set -o noclobber; cat -- "$source_file" > "$target")
            printf 'Installed %s\n' "$target"
        fi
        ;;
    cuda-exec)
        (( $# >= 3 )) || fail 'cuda-exec requires TOOLKIT_DIR COMMAND [ARG...]'
        [[ "$2" == /* && -x "$2/bin/nvcc" && -d "$2/lib64" ]] ||
            fail 'provide an absolute CUDA toolkit path with bin/nvcc and lib64'
        export CUDA_HOME="$2" CUDA_ROOT="$2"
        export PATH="$CUDA_HOME/bin:$PATH"
        export LD_LIBRARY_PATH="$CUDA_HOME/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        shift 2
        exec "$@"
        ;;
    *)
        usage >&2
        fail "unknown command: $1"
        ;;
esac
