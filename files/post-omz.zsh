# gnome-setup: lo carga Oh My Zsh automáticamente
HISTSIZE=100000
SAVEHIST=100000
setopt HIST_IGNORE_DUPS HIST_FIND_NO_DUPS HIST_REDUCE_BLANKS HIST_IGNORE_SPACE

# En Ubuntu bat y fd se instalan con otro nombre
(( $+commands[batcat] )) && alias bat='batcat' && alias cat='batcat --paging=never --style=plain'
(( $+commands[fdfind] )) && alias fd='fdfind' && export FZF_DEFAULT_COMMAND='fdfind --type f --hidden --exclude .git'
export FZF_DEFAULT_OPTS='--height=45% --layout=reverse --border=rounded --info=inline'

# Tab abre un menú con búsqueda; al completar cd se ve el contenido de la carpeta
zstyle ':completion:*' menu no
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':fzf-tab:complete:(cd|z):*' fzf-preview 'eza -1 --icons=always --color=always $realpath'
