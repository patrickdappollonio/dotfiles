#!/bin/bash

# Guard for recursive loop
[ -n "$__BASH_PROFILE_SOURCED" ] && return
__BASH_PROFILE_SOURCED=1

# Find if it's macOS, Linux, or WSL that we are running
[ "$(uname -s)" = "Darwin" ] && IS_MAC_OS=true
[ "$(uname -s)" = "Linux" ] && IS_LINUX_OS=true
grep -qEi "(Microsoft|WSL)" /proc/version &>/dev/null && IS_WSL=true

# Set environment variables depending on what operating
# system we're running
if [ "$IS_MAC_OS" = true ]; then
    export VERSION="MacOS"
    export CODENAME="Darwin"
    export BASH_SILENCE_DEPRECATION_WARNING=1
fi

if [ "$IS_LINUX_OS" = true ]; then
    # shellcheck disable=SC1091
    source /etc/os-release
    export VERSION=$ID
    export CODENAME=${VERSION_ID//./}
fi

# Add PS1 and improve history
PROMPT_COMMAND=__prompt_command
__prompt_command() {
    code="$?"
    PS1="\[\e[00;33m\]\u@\h\[\e[0m\]\[\e[00;37m\] \[\e[0m\]\[\e[01;36m\][\W]\$(git branch 2> /dev/null | sed -e '/^[^*]/d' -e 's/* \(.*\)/ (\1)/')\[\e[0m\]\[\e[00;36m\]\[\e[0m\]\[\e[00;37m\] \[\e[0m\]"

    if [ -n "$KUBECONFIG" ]; then
        kkf=$(basename "$KUBECONFIG")
        PS1+="\[\e[97;44m\] \[\e[97m\]${kkf//.yml/} \[\e[0m\] \[\e[0m\] "
    fi

    PS1+="\n"

    local icon="$"
    if [ "$USER" == "root" ]; then
        icon="#"
    fi

    if [ $code != 0 ]; then
        PS1+="\[\e[0;31m\]$icon\[\e[0m\] "
    else
        PS1+="\[\e[0;32m\]$icon\[\e[0m\] "
    fi
}

# Diverse aliases for my common tasks
if [ "$IS_LINUX_OS" = true ]; then
    alias ll='ls -lha --color=auto'
    alias pbcopy='xsel --clipboard --input'
    alias pbpaste='xsel --clipboard --output'
fi

if [ "$IS_MAC_OS" = true ]; then
    alias ll='ls -lhaG'
fi

alias l='ll'
alias ..='cd ..'
alias ...='cd ../..'

# Golang aliases
alias goi='go install'
alias gob='go build'
alias got='go test -json -cover -count=1 ./... | tparse -all'
alias goti='go test -json -cover -count=1 -tags integration ./... | tparse -all'
alias gots='go test -short -json -cover -count=1 ./... | tparse -all'
alias gg='go get -u'
alias ggi='go get -u -insecure'
alias gobs='CGO_ENABLED=0 go build -a -tags netgo -trimpath -ldflags "-s -w -extldflags '\''-static'\''" .'

# Disable Homebrew's environment hints
export HOMEBREW_NO_ENV_HINTS="true"

# Configure Go's $GOPATH directory
if [ -z "$GOPATH" ]; then
    export GOPATH="$HOME/Golang"
fi

# Array of paths to add to PATH
declare -a paths_to_add=(
    "$GOPATH/bin"                                # Go binaries
    "$HOME/.cargo/bin"                           # Rust binaries
    "$HOME/.dotfiles/bin"                        # Custom binaries
    "/opt/homebrew/bin"                          # Homebrew binaries
    "$HOME/.krew/bin"                            # Krew binaries
    "$HOME/.local/bin"                           # Local binaries
    "$HOME/.yarn/bin"                            # Yarn binaries
    "/Applications/Alacritty.app/Contents/MacOS" # Alacritty
    "$HOME/.foundry/bin"                         # Foundry binaries
    "/home/linuxbrew/.linuxbrew/bin"             # LinuxBrew (note the username)
    "/home/linuxbrew/.linuxbrew/opt/rustup/bin"  # LinuxBrew Rust
)

# Add existing directories to PATH, avoiding duplicates
for dir in "${paths_to_add[@]}"; do
    if [ -d "$dir" ] && [[ ":$PATH:" != *":$dir:"* ]]; then
        export PATH="$PATH:$dir"
    fi
done

# Set NVM_DIR and create array of files to source
export NVM_DIR="$HOME/.nvm"

# Array of files to source if they exist
declare -a files_to_source=(
    "$HOME/.bashrc"             # Default bash variables
    "$HOME/.config/environment" # Custom environment variables
    "$HOME/.cargo/env"          # Rust environment variables
    "$NVM_DIR/nvm.sh"           # NVM environment variables
    "$NVM_DIR/bash_completion"  # NVM bash completions
)

# Source files if they exist
for file in "${files_to_source[@]}"; do
    if [ -f "$file" ]; then
        # shellcheck disable=SC1090
        source "$file"
    fi
done

# MKDir and CD
function mkcd() {
    mkdir -p "$1" && cd "$1" || return
}

# Set Neovim as the default editor on Linux and macOS
if command -v nvim &>/dev/null; then
    export VISUAL="nvim"
    export EDITOR="$VISUAL"
    alias vim='nvim'
else
    export VISUAL="vim"
    export EDITOR="$VISUAL"
fi

# Golang project switch, requires `find-project`: github.com/patrickdappollonio/find-project
function gs() {
    if ! command -v find-project &>/dev/null; then
        echo "Install find-project first by running: go install github.com/patrickdappollonio/find-project@latest"
        return 1
    fi

    cd "$(find-project "$1")" || return
}

# Download projects by cloning them, requires `gc-rust`: github.com/patrickdappollonio/gc-rust
function gc() {
    if ! command -v gc-rust &>/dev/null; then
        echo "Install gc-rust first from github.com/patrickdappollonio/gc-rust"
        return 1
    fi

    cd "$(gc-rust "$@")" || return
}

# Shell-level git subcommands, for things git aliases can't do (like cd).
# `git foo ...` calls the function `__git_shell_foo` with the remaining
# arguments if one is defined; otherwise it runs the real git. To add one,
# define `__git_shell_<name>` below. Inside a handler, use `command git` to
# reach the real git (and your .gitconfig aliases) without recursing.
#
# Example: `git root` jumps to the top of the current repo or worktree.
#
#   function __git_shell_root() {
#       cd "$(command git rev-parse --show-toplevel)" || return
#   }
#
# A handler fully owns its subcommand; to keep git's own behavior for the
# cases it doesn't handle, end with `command git <name> "$@"`.
function git() {
    if [[ $# -gt 0 ]] && declare -F "__git_shell_$1" >/dev/null; then
        local sub="$1"
        shift
        "__git_shell_$sub" "$@"
        return
    fi
    command git "$@"
}

# `git co <branch>`: cd into the worktree when that branch is already checked
# out in another worktree; otherwise fall back to the `co` alias.
function __git_shell_co() {
    if [[ $# -eq 1 && "$1" != -* ]]; then
        local target="refs/heads/$1" here path="" line wt=""
        here="$(command git rev-parse --show-toplevel 2>/dev/null)"
        while IFS= read -r line; do
            case "$line" in
                "worktree "*) wt="${line#worktree }" ;;
                "branch $target") path="$wt"; break ;;
            esac
        done < <(command git worktree list --porcelain 2>/dev/null)

        if [[ -n "$path" && "$path" != "$here" ]]; then
            cd "$path" && echo "Switched to worktree for '$1': $path"
            return
        fi
    fi
    command git co "$@"
}

# Alias cat to bat if it's installed
if command -v bat &>/dev/null; then
    alias cat='bat --style=numbers,changes,grid --paging=never'
fi

############################################################################
#                        KUBERNETES CONFIGURATIONS
############################################################################

# Automatically set kubeconfig env var
function change-k8() {
    local kube_dir="$HOME/.kube"
    local files=()

    while IFS= read -r -d '' file; do
        files+=("$(basename "$file")")
    done < <(find "$kube_dir" -type f -name '*.yml' -print0)

    if [ "${#files[@]}" -eq 0 ]; then
        echo "No kubeconfig files found in $kube_dir"
        return 1
    fi

    echo "kubectl: select a kubeconfig file"
    PS3="Use number to select a file or 'stop' to cancel: "

    select filename in "${files[@]}"; do
        if [[ "$REPLY" == "stop" ]]; then
            break
        fi

        if [[ -z "$filename" ]]; then
            echo "'$REPLY' is not a valid number"
            continue
        fi

        echo "kubectl config set to: $filename"
        export KUBECONFIG="$kube_dir/$filename"

        break
    done
}

# Patch kubectl
function kubectl() {
    # check if we have a kubeconfig file AND the kubeconfig env var is not set
    if [ -z "$KUBECONFIG" ] && [ -f "$HOME/.kube/config" ]; then
        export KUBECONFIG="$HOME/.kube/config"
    fi

    if [ -z "$KUBECONFIG" ]; then
        change-k8
    fi

    if [ ! -f "$KUBECONFIG" ]; then
        echo "kubectl: file in \$KUBECONFIG does not exist: $KUBECONFIG"
        export KUBECONFIG=""
        return 1
    fi

    command kubectl "${@}"
}

# Enable kubectl autocompletion if kubectl is installed
if command -v kubectl &>/dev/null; then
    # shellcheck disable=SC1090
    source <(command kubectl completion bash)
fi

# Configure debug pod
function dp() {
    local namespace="${1:-default}"
    if ! kubectl get ns "$namespace" >/dev/null 2>&1; then
        echo "Error: Namespace '$namespace' does not exist." >&2
        return 1
    fi

    # Create the pod via a YAML manifest from stdin
    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: debug-pod
  namespace: ${namespace}
spec:
  containers:
  - name: debug
    image: ghcr.io/patrickdappollonio/alpine-utils:latest
    command: ["/usr/local/bin/pause"]
  restartPolicy: OnFailure
EOF

    # Wait until the pod is ready
    kubectl wait --for=condition=Ready pod/debug-pod --namespace="$namespace"

    # Exec into the pod (change /bin/bash to /bin/sh if needed)
    kubectl exec -it debug-pod --namespace="$namespace" -- /bin/bash

    # After exiting the shell, delete the pod
    kubectl delete pod debug-pod --namespace="$namespace"
}

# Shorthand for terraform
alias tf='terraform'

# Create a temporary directory and cd into it
function td() {
    dir="${GOPATH}/src/github.com/patrickdappollonio/temp-$(date +%Y%m%d%H%M%S)"
    mkdir -p "$dir" && cd "$dir" || return
}

# Delete all temp folders
function cleantd() {
    find "${GOPATH}/src/github.com/patrickdappollonio/" -maxdepth 1 -name "temp-*" -type d -not -path '*/\.*' -exec rm -rf {} +
}

# Swap to neovim, since I keep forgetting to do so
if [ -x "$(command -v nvim)" ]; then
    alias vim=nvim
fi

# Enable the use of my "single" script for tmux
alias single="bash ~/.dotfiles/single.sh"

# Fix WSL interop on a long-lived tmux session
function wsl_interop() {
    for socket in /run/WSL/*; do
        if ss -elx | grep -q "$socket"; then
            export WSL_INTEROP=$socket
        else
            rm "$socket" 2>/dev/null
        fi
    done

    if [[ -z $WSL_INTEROP ]]; then
        echo -e "\033[31mNo working WSL_INTEROP socket found!\033[0m"
    fi
}

# Add a fix for WSL interop in VSCode from the terminal
if [ "$IS_WSL" = true ]; then
    function code() {
        wsl_interop
        command code "$@"
    }
fi

# Configure SSH agent: prefer one the session already provides (e.g. the
# systemd user socket), fall back to the saved one, then start our own
function setup_ssh_agent {
    local ssh_env="$HOME/.ssh/agent-environment"

    # ssh-add -l exits 2 only when no agent answers
    function _ssh_agent_reachable {
        ssh-add -l >/dev/null 2>&1
        [ $? -ne 2 ]
    }

    if ! _ssh_agent_reachable; then
        # shellcheck disable=SC1090
        [ -f "$ssh_env" ] && source "$ssh_env" >/dev/null

        if ! _ssh_agent_reachable; then
            (
                umask 077
                ssh-agent >"$ssh_env"
            ) 2>/dev/null
            # shellcheck disable=SC1090
            source "$ssh_env" >/dev/null
        fi
    fi

    # Load the default keys once per agent
    ssh-add -l >/dev/null 2>&1 || ssh-add -q

    unset -f _ssh_agent_reachable
}

setup_ssh_agent
unset -f setup_ssh_agent

. "$HOME/.cargo/env"

