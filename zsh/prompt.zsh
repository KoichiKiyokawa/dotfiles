_dotfiles_update_prompt() {
    emulate -L zsh
    local directory=$PWD branch git_status entry repo_root ahead behind tracking
    local -a components
    local -A changes
    local -i visible_components=3

    if git_status=$(command git --no-optional-locks status --porcelain=v2 --branch \
        --show-stash --ahead-behind --untracked-files=normal --renames 2>/dev/null); then
        for entry in "${(@f)git_status}"; do
            case $entry in
                ('# branch.head (detached)') branch=HEAD ;;
                ('# branch.head '*) branch=${entry#\# branch.head } ;;
                ('# branch.ab '*)
                    ahead=${${entry#\# branch.ab +}%% *}
                    behind=${entry##* -}
                    ;;
                ('# stash '*) changes[stashed]='$' ;;
                ('u '*) changes[conflicted]='=' ;;
                ('? '*) changes[untracked]='?' ;;
                ([12]' '*)
                    # Porcelain v2 puts the index and worktree statuses in columns 3 and 4.
                    case ${entry[3]} in
                        (A|M|C) changes[staged]='+' ;;
                        (D) changes[deleted]='✘' ;;
                        (R) changes[renamed]='»' ;;
                    esac
                    case ${entry[4]} in
                        (A|M) changes[modified]='!' ;;
                        (D) changes[deleted]='✘' ;;
                        (R) changes[renamed]='»' ;;
                    esac
                    ;;
            esac
        done

        if [[ -n $ahead && $ahead != 0 ]]; then
            tracking="⇡$ahead"
        fi
        if [[ -n $behind && $behind != 0 ]]; then
            tracking+="⇣$behind"
            [[ $ahead == 0 ]] || tracking="⇕$tracking"
        fi

        if repo_root=$(command git rev-parse --show-toplevel 2>/dev/null); then
            if [[ ${PWD:A} == "$repo_root" ]]; then
                visible_components=1
            elif [[ ${PWD:h:A} == "$repo_root" ]]; then
                visible_components=2
            fi
        fi
    fi

    if [[ $directory == "$HOME" || $directory == "$HOME/"* ]]; then
        directory="~${directory#"$HOME"}"
    fi
    components=(${(s:/:)directory})
    if (( $#components > visible_components )); then
        directory="…/${(j:/:)components[-visible_components,-1]}"
    fi
    directory="${directory//Documents/󰈙 }"
    directory="${directory//Downloads/ }"
    directory="${directory//Music/ }"
    directory="${directory//Pictures/ }"
    directory=${directory//[[:cntrl:]]/?}

    _dotfiles_prompt=$'\n'"%K{#769ff0}%F{#a3aed2}%F{#e3e5e5} ${directory//\%/%%} "
    _dotfiles_prompt+="%K{#394260}%F{#769ff0}"
    if [[ -n $branch ]]; then
        _dotfiles_prompt+="  ${branch//\%/%%} "
        local markers="${changes[conflicted]}${changes[stashed]}${changes[deleted]}${changes[renamed]}${changes[modified]}${changes[staged]}${changes[untracked]}$tracking"
        [[ -z $markers ]] || _dotfiles_prompt+="$markers "
    fi
    if [[ ${(t)AWS_PROFILE} == *-export* ]]; then
        local profile=${AWS_PROFILE//[[:cntrl:]]/?}
        _dotfiles_prompt+="%K{#212736} 🅰  ${profile//\%/%%} "
    fi
    _dotfiles_prompt+="%k%F{#394260}%f"
}

VIRTUAL_ENV_DISABLE_PROMPT=1
setopt promptsubst
PROMPT='${_dotfiles_prompt}'
RPROMPT=''
PROMPT2='%F{8}∙%f '
autoload -Uz add-zsh-hook
add-zsh-hook precmd _dotfiles_update_prompt
