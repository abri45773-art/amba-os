# ~/.bashrc - konfigurasi bash untuk AmbaOS
# Jangan menaruh apa pun sebelum baris "interactive" di bawah ini,
# karena file ini juga dibaca oleh shell non-interaktif.

[[ $- != *i* ]] && return

# --- Riwayat perintah -------------------------------------------------
HISTSIZE=20000
HISTFILESIZE=40000
HISTCONTROL=ignoreboth:erasedups
HISTTIMEFORMAT='%F %T '
shopt -s histappend
shopt -s checkwinsize
shopt -s cdspell
shopt -s dirspell
shopt -s globstar

# --- Penyelesaian tab (bash-completion) -------------------------------
if [[ -r /usr/share/bash-completion/bash_completion ]]; then
    # shellcheck disable=SC1091
    . /usr/share/bash-completion/bash_completion
fi

# --- Alias -------------------------------------------------------------
if [[ -f ~/.bash_aliases ]]; then
    # shellcheck disable=SC1091
    . ~/.bash_aliases
fi

# --- Prompt berwarna + status git -------------------------------------
# Contoh:  budi@laptop:~/Projects/web (main) $
__ambaos_git_branch() {
    command -v git >/dev/null 2>&1 || return
    local branch
    branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null) || return
    printf ' (%s)' "$branch"
}

if [[ $EUID -eq 0 ]]; then
    PS1='\[\e[1;31m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\[\e[0;32m\]$(__ambaos_git_branch)\[\e[0m\]# '
else
    PS1='\[\e[1;32m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\[\e[0;33m\]$(__ambaos_git_branch)\[\e[0m\]\$ '
fi

# --- Lain-lain ---------------------------------------------------------
export EDITOR=nano
export VISUAL=nano
export PAGER=less
export LESS='-FRX'
export MANPAGER='less -R'
# Jumlah kolom untuk `man`
export MANWIDTH=100
