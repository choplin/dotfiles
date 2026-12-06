if [[ -n ${REX_BIN_DIR:-} ]]; then
    path=("$REX_BIN_DIR" "${path[@]}")
fi

if (( $+commands[rex] )); then
    zsh-defer -c 'source <(rex completion zsh)'
fi
