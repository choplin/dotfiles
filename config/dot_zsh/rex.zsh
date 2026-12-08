if [[ -n ${REX_BIN_DIR:-} ]]; then
    path=("$REX_BIN_DIR" "${path[@]}")
fi

if (( $+commands[rex] )); then
    zsh-defer -c 'source <(rex completion zsh)'
fi

# Export REX_REMOTE_CLIENT if a remote client is attached to this session when the
# shell starts. Deferred until after the first prompt, which zsh-defer then redraws.
# Checked only once; run `exec zsh` to refresh.
# A client connected over SSH reaches the server through a local Unix socket;
# its peer process is sshd or a descendant of it.
_rex_detect_remote_client() {
    unset REX_REMOTE_CLIENT

    local clients transport pid ppid comm
    clients=$(rex --autostart=false --timeout 1s client ls -s "$REX_BLOCK" --json 2>/dev/null |
        jq -r '.clients[] | select((.session_ids // []) | length > 0)
            | "\(.principal.transport) \(.principal.pid // 0)"' 2>/dev/null)
    [[ -n $clients ]] || return 0

    local -A parents comms
    while read -r pid ppid comm; do
        parents[$pid]=$ppid
        comms[$pid]=$comm
    done < <(ps -A -o pid= -o ppid= -o comm=)

    while read -r transport pid; do
        if [[ $transport != unix ]]; then
            export REX_REMOTE_CLIENT=1
            return 0
        fi
        while (( ${pid:-0} > 1 )); do
            if [[ ${comms[$pid]:-} == *sshd* ]]; then
                export REX_REMOTE_CLIENT=1
                return 0
            fi
            pid=${parents[$pid]:-0}
        done
    done <<< "$clients"
}

if [[ -n ${REX_BLOCK:-} ]] && (( $+commands[rex] && $+commands[jq] )); then
    zsh-defer _rex_detect_remote_client
fi
