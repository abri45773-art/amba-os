# ~/.bash_aliases - alias praktis untuk kerja sehari-hari
# Lihat daftar lengkap: alias

# --- Navigasi & file ---------------------------------------------------
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias c='clear'
alias h='history'
alias reload='source ~/.bashrc'
alias path='echo -e ${PATH//:/\\n}'
alias df='df -h'
alias free='free -h'
alias ports='ss -tulpn'

# ls dengan ikon & warna (memakai eza kalau terpasang)
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -l --icons --group-directories-first --git'
    alias la='eza -la --icons --group-directories-first --git'
    alias lt='eza --tree --level=2 --icons'
    alias l='eza --icons --group-directories-first'
else
    alias ls='ls --color=auto'
    alias ll='ls -lh'
    alias la='ls -lah'
    alias lt='ls -R'
fi

# --- Pencarian ---------------------------------------------------------
alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'
alias rg='rg --smart-case'

# --- Git (singkatan) ---------------------------------------------------
alias gs='git status'
alias ga='git add'
alias gaa='git add -A'
alias gc='git commit -m'
alias gp='git push'
alias gl='git log --oneline --graph --decorate -20'
alias gd='git diff'
alias gco='git checkout'
alias gb='git branch'
alias gst='git stash'

# --- Sistem & paket ----------------------------------------------------
alias update='ambaos-update'
alias install='sudo pacman -S'
alias search='pacman -Ss'
alias remove='sudo pacman -Rns'
alias clean='sudo paccache -rk2 && sudo pacman -Sc --noconfirm'
alias info='ambaos-info'
alias doctor='ambaos-doctor'
alias welcome='ambaos-welcome'

# --- Jaringan ----------------------------------------------------------
alias myip='curl -s https://ifconfig.me; echo'
alias ping='ping -c 4'
alias serve='python3 -m http.server 8000'

# --- Pengembangan ------------------------------------------------------
alias py='python3'
alias venv='python3 -m venv .venv && source .venv/bin/activate'
alias act='source .venv/bin/activate'
alias mkdir='mkdir -p'
alias t='tmux new -A -s main'
alias top='btop'
