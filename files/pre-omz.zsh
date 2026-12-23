# gnome-setup: se carga justo antes de oh-my-zsh.sh
typeset -U plugins
plugins+=(git sudo extract colored-man-pages command-not-found copypath dirhistory)
(( $+commands[docker] ))  && plugins+=(docker docker-compose)
(( $+commands[eza] ))     && plugins+=(eza)
(( $+commands[fzf] ))     && plugins+=(fzf)
(( $+commands[zoxide] ))  && plugins+=(zoxide)
fpath+=("$ZSH/custom/plugins/zsh-completions/src")
# El orden importa: fzf-tab, luego sugerencias y al final el coloreado
(( $+commands[fzf] ))     && plugins+=(fzf-tab)
plugins+=(zsh-autosuggestions fast-syntax-highlighting)

zstyle ':omz:plugins:eza' 'icons' yes
zstyle ':omz:plugins:eza' 'dirs-first' yes
zstyle ':omz:plugins:eza' 'git-status' yes
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=40
