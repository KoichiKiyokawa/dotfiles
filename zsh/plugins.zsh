_dotfiles_package_scripts() {
    case $service in
        (yarn) (( CURRENT == 2 )) || return 1 ;;
        (bun) [[ $CURRENT == 3 && $words[2] == run ]] || return 1 ;;
    esac

    local directory=$PWD
    while [[ ! -f "$directory/package.json" && $directory != / ]]; do
        directory=${directory:h}
    done

    local -a scripts
    scripts=("${(@f)$(command jq -r '(.scripts // {}) | keys[]' "$directory/package.json" 2>/dev/null)}")
    (( $#scripts )) || return 1
    compadd -a scripts
}

() {
    local plugins_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"
    local plugin missing

    autoload -Uz compinit
    compinit
    zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[-_./]=**' 'l:|=* r:|=*'
    if (( $+commands[pnpm] )); then
        source <(command pnpm completion zsh 2>/dev/null)
    fi
    (( $+_comps[yarn] )) || compdef _dotfiles_package_scripts yarn
    (( $+_comps[bun] )) || compdef _dotfiles_package_scripts bun

    local -a scripts=(
        "$plugins_dir/zsh-abbr/zsh-abbr.plugin.zsh"
        "$plugins_dir/zsh-autosuggestions/zsh-autosuggestions.plugin.zsh"
        "$plugins_dir/zsh-z/zsh-z.plugin.zsh"
        "$plugins_dir/ni.zsh/ni.plugin.zsh"
        "$DOTFILES_ROOT/zsh/alias.zsh"
    )
    if [[ -r "$DOTFILES_ROOT/zsh/local.zsh" ]]; then
        scripts+=("$DOTFILES_ROOT/zsh/local.zsh")
    fi
    scripts+=("$plugins_dir/zsh-syntax-highlighting/zsh-syntax-highlighting.plugin.zsh")

    for plugin in "${scripts[@]}"; do
        if [[ -r "$plugin" ]]; then
            source "$plugin"
        else
            missing=1
        fi
    done

    if [[ -n $missing ]]; then
        print -u2 'Some zsh plugins are missing. Run mise bootstrap repos apply.'
    fi
}
