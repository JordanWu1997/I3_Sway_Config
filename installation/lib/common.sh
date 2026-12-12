#!/usr/bin/env bash
# Shared, rerunnable setup for the i3 installers.

install_profile_block() {
    local target=$1 begin='# >>> I3_Sway_Config >>>' end='# <<< I3_Sway_Config <<<' tmp
    mkdir -p "$(dirname "$target")"
    touch "$target"
    tmp=$(mktemp)
    awk -v begin="$begin" -v end="$end" '
        $0 == begin {skip=1; next}
        $0 == end && skip {skip=0; next}
        !skip {print}
    ' "$target" > "$tmp"
    cat "$tmp" > "$target"
    rm -f "$tmp"
    {
        printf '\n%s\n' "$begin"
        printf 'export I3_SCRIPT=%q\n' "$REPO_DIR/config/i3/script"
        printf 'export WALLPAPERI3=%q\n' "$REPO_DIR/config/i3/share"
        printf 'case ":$PATH:" in *":$I3_SCRIPT:"*) ;; *) export PATH="$I3_SCRIPT:$PATH" ;; esac\n'
        sed '/^export I3_SCRIPT=/d; /^export WALLPAPERI3=/d; /^export PATH="\$I3_SCRIPT:\$PATH"/d; /^export GTK_IM_MODULE=/d; /^export XMODIFIER=/d; /^export DefaultIMModule=/d; /^export QT_IM_MODULE=/d; /^export GLFW_IM_MODULE=/d' \
            "$REPO_DIR/config/i3/share/default_profile"
        printf '%s\n' "$end"
    } >> "$target"
}

install_input_method_profile() {
    local method=$1 target=$HOME/.profile begin='# >>> I3_Sway_Config input method >>>' end='# <<< I3_Sway_Config input method <<<' tmp
    touch "$target"
    tmp=$(mktemp)
    awk -v begin="$begin" -v end="$end" '
        $0 == begin {skip=1; next}
        $0 == end && skip {skip=0; next}
        !skip {print}
    ' "$target" > "$tmp"
    cat "$tmp" > "$target"
    rm -f "$tmp"
    {
        printf '\n%s\n' "$begin"
        printf 'export GTK_IM_MODULE=%s\nexport QT_IM_MODULE=%s\nexport GLFW_IM_MODULE=%s\nexport XMODIFIER="@im=%s"\nexport DefaultIMModule=%s\n' \
            "$method" "$method" "$method" "$method" "$method"
        printf '%s\n' "$end"
    } >> "$target"
}

install_shell_profile_loader() {
    local target=$1 begin='# >>> I3_Sway_Config profile >>>' end='# <<< I3_Sway_Config profile <<<' tmp
    [[ $target == *.fish ]] && { echo 'Fish: ~/.profile is loaded by the login session; no shell syntax added to fish.'; return; }
    mkdir -p "$(dirname "$target")"
    touch "$target"
    if ! grep -Fqx "$begin" "$target" && {
        grep -Fqx 'source ~/.profile' "$target" ||
        grep -Fqx 'emulate sh -c ". ~/.profile"' "$target" ||
        grep -Fqx '[ -f "$HOME/.profile" ] && . "$HOME/.profile"' "$target"
    }; then
        echo "Profile loader already present in $target"
        return
    fi
    tmp=$(mktemp)
    awk -v begin="$begin" -v end="$end" '
        $0 == begin {skip=1; next}
        $0 == end && skip {skip=0; next}
        !skip {print}
    ' "$target" > "$tmp"
    cat "$tmp" > "$target"
    rm -f "$tmp"
    {
        printf '\n%s\n' "$begin"
        if [[ $target == *.zshrc ]]; then
            printf 'emulate sh -c ". ~/.profile"\n'
        else
            printf '[ -f "$HOME/.profile" ] && . "$HOME/.profile"\n'
        fi
        printf '%s\n' "$end"
    } >> "$target"
}

install_config_entries() {
    local mode=$1 source target name backup_dir=''
    mkdir -p "$HOME/.config"
    for name in "${USER_CONFIG_LIST[@]}"; do
        source="$REPO_DIR/config/$name"
        target="$HOME/.config/$name"
        [[ -e $source ]] || { echo "WARN: missing source $source"; continue; }
        if [[ $mode == link && -L $target && $(readlink -f -- "$target") == $(readlink -f -- "$source") ]]; then
            echo "Already linked: $target"
            continue
        fi
        if [[ $mode == copy && -e $target ]] && diff -qr -- "$source" "$target" >/dev/null 2>&1; then
            echo "Already copied: $target"
            continue
        fi
        if [[ -e $target || -L $target ]]; then
            [[ -n $backup_dir ]] || backup_dir=$(mktemp -d "$HOME/.config_backup_$(date +%Y%m%d_%H%M%S)_XXXXXX")
            mv -- "$target" "$backup_dir/$name"
        fi
        if [[ $mode == link ]]; then ln -s -- "$source" "$target"; else cp -a -- "$source" "$target"; fi
        echo "$mode: $target"
    done
    [[ -z $backup_dir ]] || echo "Previous configs: $backup_dir"
}

install_preflight() {
    local warn=0
    echo 'Preflight:'
    [[ -d $REPO_DIR/config/i3 ]] || { echo 'FAIL: i3 config missing'; return 1; }
    if ! command -v sudo >/dev/null; then
        echo 'WARN: sudo unavailable; package installation will fail'; warn=1
    elif ! sudo -n -v 2>/dev/null; then
        echo 'INFO: sudo will request your password when packages are installed'
    fi
    if command -v curl >/dev/null; then
        curl -Is --connect-timeout 3 --max-time 5 https://github.com >/dev/null 2>&1 || { echo 'WARN: internet unavailable; downloads may fail'; warn=1; }
    else
        echo 'WARN: curl unavailable; internet not checked'; warn=1
    fi
    (( warn == 0 )) && echo 'PASS: repository, sudo and internet checks' || true
}

install_dotfile_snippets() {
    local name source target backup_dir=''
    for name in gitconfig Xresources gtkrc-2.0 nanorc imwheelrc; do
        source="$REPO_DIR/dotfile/$name"
        target="$HOME/.$name"
        [[ -f $source ]] || continue
        [[ -L $target && $(readlink -f -- "$target") == $(readlink -f -- "$source") ]] && continue
        if [[ -e $target || -L $target ]]; then
            [[ -n $backup_dir ]] || backup_dir=$(mktemp -d "$HOME/.dotfile_backup_$(date +%Y%m%d_%H%M%S)_XXXXXX")
            mv -- "$target" "$backup_dir/$name"
        fi
        ln -s -- "$source" "$target"
        echo "Linked $target"
    done
    [[ -z $backup_dir ]] || echo "Previous dotfiles: $backup_dir"
}

install_health_check() {
    local c missing=() path
    echo 'Install health check:'
    for c in i3 rofi kitty dunst wal warpd; do
        command -v "$c" >/dev/null 2>&1 && echo "PASS: $c" || { echo "WARN: $c missing"; missing+=("$c"); }
    done
    [[ -e $HOME/.config/i3/config ]] && echo 'PASS: i3 config installed' || echo 'WARN: i3 config missing'
    if command -v fc-list >/dev/null 2>&1 && fc-list : family | grep -iq operator; then
        echo 'PASS: Operator font available'
    else
        echo 'WARN: Operator font unavailable (check installed fonts)'
    fi
    echo "Health summary: ${#missing[@]} core commands missing"
}

install_post_setup() {
    local answer method
    read -r -p 'Apply default wallpaper colors and dark GTK theme now? [y/N] ' answer
    if [[ $answer == [yY]* ]]; then
        if command -v wal >/dev/null 2>&1; then
            wal -n -s -t -q -i "$REPO_DIR/config/i3/share/default_wallpaper" || echo 'WARN: pywal setup failed'
        else echo 'WARN: pywal unavailable'; fi
        if command -v gsettings >/dev/null 2>&1; then
            gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true
            gsettings set org.gnome.desktop.interface gtk-theme Adwaita-dark 2>/dev/null || true
        fi
        command -v kvantummanager >/dev/null 2>&1 && kvantummanager --set 'KvArcDark#' || true
    fi
    read -r -p 'Set up Chewing input method? [i]Bus/[f]citx5/[N]o ' method
    case $method in
        i|I) sudo "$INSTALL_PM" install -y ibus ibus-chewing && { install_input_method_profile ibus; echo 'IBus installed; choose Chewing in ibus-setup'; } ;;
        f|F) sudo "$INSTALL_PM" install -y fcitx5 fcitx5-chewing && { install_input_method_profile fcitx; echo 'Fcitx5 installed; add Chewing in fcitx5-configtool'; } ;;
    esac
    read -r -p 'Link optional dotfile snippets with backup? [y/N] ' answer
    [[ $answer == [yY]* ]] && install_dotfile_snippets
    read -r -p 'Set up Flatpak/Flathub and install LocalSend? [y/N] ' answer
    if [[ $answer == [yY]* ]]; then
        if ! command -v flatpak >/dev/null 2>&1; then sudo "$INSTALL_PM" install -y flatpak; fi
        if command -v flatpak >/dev/null 2>&1; then
            flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo &&
                flatpak install --user -y flathub org.localsend.localsend_app ||
                echo 'WARN: Flatpak LocalSend setup did not finish'
        else echo 'WARN: flatpak unavailable'; fi
    fi
    install_health_check
}
