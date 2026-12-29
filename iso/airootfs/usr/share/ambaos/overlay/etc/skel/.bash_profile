# ~/.bash_profile - dijalankan saat login (tty / SSH)
if [[ -f ~/.bashrc ]]; then
    # shellcheck disable=SC1091
    . ~/.bashrc
fi
