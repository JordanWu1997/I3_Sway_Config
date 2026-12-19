#!/usr/bin/env bash
set -o pipefail
# Install the i3 configuration and selected application groups.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NEW_CONFIG_DIR="$REPO_DIR/config"
INSTALL_PM=dnf
source "$REPO_DIR/installation/lib/common.sh"

PROFILE="$HOME/.profile"
case ${SHELL:-/bin/bash} in
    */zsh) SHELL_CONFIG="$HOME/.zshrc" ;;
    */fish) SHELL_CONFIG="$HOME/.config/fish/config.fish" ;;
    *) SHELL_CONFIG="$HOME/.bashrc" ;;
esac

install_preflight || exit 1

echo
printf '%s\n' '# ============= Section 1 - Environment ============= #'
echo "Profile variables will point to $REPO_DIR"
echo 'Add or update the managed profile and shell-loader blocks?'
select option_section1 in no yes; do
    case $option_section1 in
        yes)
            install_profile_block "$PROFILE"
            install_shell_profile_loader "$SHELL_CONFIG"
            echo "Profile setup updated: $PROFILE"
            break ;;
        no) break ;;
    esac
done

echo
printf '%s\n' '# ============= Section 2 - Configuration =========== #'
USER_CONFIG_LIST=(
    bumblebee-status cava conky dunst feh flashfocus glow htop
    i3 kitty Kvantum ncspot neofetch parcellite picom ranger rofi
    spotify-tui vis zathura mpv sioyek udiskie
    libinput-gestures.conf starship.toml
)
echo "How should configs be installed in $HOME/.config?"
select option in ignore link copy; do
    case $option in
        link|copy) install_config_entries "$option"; break ;;
        ignore) break ;;
    esac
done

# ----------------------------------------------------------------------------
# Section 3 - Script to install needed packages
# ----------------------------------------------------------------------------
# Packages needed for my i3 work environment

# Add RPM repositories
desc_RPM_repositories () {
    echo
    echo "RPM repositories including:"
    echo "-- rpmfusion: both free and non-free repositories"
    echo "-- rpmshere: rpmsphere repository"
    echo "Installation requires sudo permission"
}
add_RPM_repositories () {
    # Add free/non-free rpmfusion repository
    sudo dnf install -y \
        "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
        "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
    # TODO: Add rpmsphere repository
    #sudo dnf install -y rpmsphere-release
}

# Terminal packages
desc_terminal_packages () {
    echo
    echo "Terminal packages including:"
    echo "-- Terminal: kitty, gnome-terminal"
    echo "-- Shell: fish"
    echo "-- TUI tool: tmux, git, htop"
    echo "-- Complier: golang"
    echo "-- Package Manager (Python): pip"
    echo "-- Package Manager (Rust): cargo"
    echo "-- JSON processor: jq"
    echo "Installation requires sudo permission"
}
install_terminal_packages () {
    # Terminal emulator
    sudo dnf install -y kitty gnome-terminal
    # Shell
    sudo dnf install -y fish
    # TUI tool
    sudo dnf install -y tmux git htop
    # Complier: golang
    sudo dnf install -y golang
    # Package Manager (Rust): cargo
    sudo dnf install -y cargo
    # JSON processor
    sudo dnf install -y jq
    # Install pip with dnf if there is no one
    command -v pip || sudo dnf install -y python3-pip
}

# Input method packages
desc_input_method_packages () {
    echo
    echo "Input method packages including:"
    echo "-- Input method: ibus, ibus-chewing"
    echo "Installation requires sudo permission"
}
install_input_method_packages () {
    # Ibus input
    sudo dnf install -y ibus ibus-chewing
    # Add environment variable for ibus
    install_input_method_profile ibus
    echo "ibus environment variables are added to ${PROFILE} ..."
}

# X-compositor
desc_xcompositor_packages () {
    echo
    echo "Xcompositor packages including:"
    echo "-- Xcompositor: picom"
    echo "Installation requires sudo permission"
}
install_xcompositor_packages () {
    # TODO: jonaburg-fork is not complied successfully
    ## Picom [https://github.com/jonaburg/picom]
    #sudo dnf install -y meson gcc ninja-build cmake libev-devel xcb-util-devel \
                     #libX11-devel xcb-util-renderutil-devel xcb-util-image \
                     #xcb-util-image-devel xcb-util-renderutil-devel pixman-devel \
                     #uthash-devel libconfig-devel pcre-devel mesa-libGL-devel \
                     #dbus-devel libXext-devel
    #cd $HOME/Desktop
    #git clone https://github.com/jonaburg/picom.git
    #cd picom
    #git submodule update --init --recursive
    #meson --buildtype=release . build
    #sudo ninja -C build

    # For now, use fedora-fork
    sudo dnf install -y picom
}

# X-window tools
desc_xwindow_tool_packages () {
    echo
    echo "X-window tool packages including:"
    echo "-- Display manager: xrandr, arandr"
    echo "-- Window controller: wmctrl"
    echo "-- Screen: xbacklight, brightnessctl, redshift, i3lock, xss-lock, xcolor"
    echo "-- Mouse: imwheel, libinput, unclutter-xfixes, warpd, xzoom (magnifier)"
    echo "-- GTK settings: xsettingsd (live theme/cursor changes for GTK apps)"
    echo "-- Keyboard: xdotool, xset, numlockx, screenkey"
    echo "-- Screen recording: ffmpeg, slop, python3-tkinter, xdpyinfo, dbus-tools (ffmpeg needs RPM Fusion)"
    echo "-- System monitor: conky"
    echo "-- Touchpad: libinput-gestures"
    echo "Installation requires sudo permission"
}
install_xwindow_tool_packages () {
    # Display manager: xrandr, arandr
    sudo dnf install -y xrandr arandr
    # Window controller: wmctrl
    sudo dnf install -y wmctrl
    # Screen: xbacklight with brightnessctl fallback, redshift, i3lock, xss-lock
    sudo dnf install -y xbacklight brightnessctl redshift i3lock xss-lock
    # Screen: xcolor
    cargo install xcolor
    # Mouse: imwheel, libinput, unclutter-xfixes
    sudo dnf install -y imwheel libinput unclutter-xfixes
    # Mouse mode Shift+m magnifier: xzoom (own line: a missing package must not stop the others)
    sudo dnf install -y xzoom
    # GTK settings daemon (started by i3_startup.config, reloaded by i3_cursor_operator.sh)
    sudo dnf install -y xsettingsd
    # Keyboard: xdotool, xset, numlockx, screenkey
    sudo dnf install -y xdotool xset numlockx screenkey
    # X11 screen recording; ffmpeg with libx264 comes from RPM Fusion above.
    sudo dnf install -y ffmpeg slop python3-tkinter xdpyinfo util-linux libnotify dbus-tools
    # System monitor: conky
    sudo dnf install -y conky
    # Touchpad: libinput-gestures
    sudo dnf install -y wmctrl xdotool
    cd "$HOME/Desktop"
    git clone https://github.com/bulletmark/libinput-gestures.git
    cd libinput-gestures
    sudo ./libinput-gestures-setup install
    # libinput-gestures requires user to be in the group input
    sudo gpasswd -a "$USER" input
    # Mouse emulator: warpd
    cd "$HOME/Desktop"
    git clone https://github.com/rvaiya/warpd.git
    cd warpd
    make && sudo make install
}

# Audio tools
desc_audio_tool_packages () {
    echo
    echo "Audio tool packages including:"
    echo "-- Player controller: mpv-mpris"
    echo "-- Audio manager: pavucontrol, pulseaudio, pulsemixer, playerctl"
    echo "-- Audio visualizer: cava"
    echo "Installation requires sudo permission"
}
install_audio_tool_packages () {
    # Player controller: mpv-mpris
    sudo dnf install -y mpv-mpris
    # Audio managers
    sudo dnf install -y pavucontrol pulseaudio playerctl
    /usr/bin/python -m pip install pulsemixer --user
    # Audio visualizer: cava
    sudo dnf install -y cava
    # TODO: vis is not complied successfully
    ## Vis [https://github.com/dpayne/cli-visualizer]
    #sudo dnf install -y fftw-devel ncurses-devel pulseaudio-libs-devel cmake
    #cd $HOME/Desktop
    #git clone https://github.com/dpayne/cli-visualizer.git
    #cd cli-visualizer
    #sudo ./install.sh
}

# i3/i3-gap (i3-gap has been merged to i3 in i3 v4.22)
desc_i3_packages () {
    echo
    echo "i3 packages including:"
    #echo "-- i3 gap: fuhrmann/i3-gaps"
    echo "-- i3 window manager: i3"
    echo "-- i3 bar: bumblebee-status"
    echo "-- i3 tool: dunst, rofi, autotiling, flashfocus, i3-workspace-swap, i3-resurrect"
    echo "Installation requires sudo permission"
}
install_i3_packages () {
    ## i3-gap (i3-gap has been merged to i3 in i3 v4.22)
    #sudo dnf copr enable fuhrmann/i3-gaps
    #sudo dnf install -y i3-gaps
    sudo dnf install -y i3
    "$REPO_DIR/installation/install_i3_themed_session.sh"
    # i3 tools
    /usr/bin/python -m pip install autotiling flashfocus i3-workspace-swap i3-resurrect --user
    sudo dnf install -y dunst rofi
    # Bumblebee-status [https://github.com/tobi-wan-kenobi/bumblebee-status]
    /usr/bin/python -m pip install bumblebee-status==2.0.5 i3ipc utils --user
    sudo dnf install -y python-netifaces lm_sensors pulseaudio-utils python3-psutil
}

# Customization
desc_customization_packages () {
    echo
    echo "Customization packages including:"
    echo "-- Theme: arc-theme papirus-icon-theme"
    echo "-- GTK: gtk-chtheme lxappearance"
    echo "-- QT: qt-config qt5ct qt5-qtstyleplugins kvantum"
    echo "-- Wallpaper tool: feh variety pywal"
    echo "-- Font: Droid Sans Mono for Powerline Nerd Font"
    echo "-- Auto-theme: pywal"
    echo "Installation requires sudo permission"
}
install_customization_packages () {
    # Theme configurer and fonts
    sudo dnf install -y gtk-chtheme lxappearance
    sudo dnf install -y qt-config qt5ct qt5-qtstyleplugins kvantum
    sudo dnf install -y feh variety
    sudo dnf install -y arc-theme papirus-icon-theme
    # Font
    cd "$HOME/Desktop"
    mkdir -p "$HOME/.local/share/fonts"
    cd "$HOME/.local/share/fonts"
    curl -fLo \
        "Droid Sans Mono for Powerline Nerd Font Complete.otf" \
        "https://github.com/ryanoasis/nerd-fonts/raw/master/patched-fonts/DroidSansMono/complete/Droid%20Sans%20Mono%20Nerd%20Font%20Complete.otf"
    # Theme: pywal
    cd "$HOME/Desktop"
    git clone https://github.com/sonjiku/pywal.git
    cd pywal
    /usr/bin/python -m pip install . --user
}

# Editor tools
desc_editor_tool_packages () {
    echo
    echo "Editor tool packages including:"
    echo "-- Text editor: vim neovim"
    echo "-- Clipboard manager: parcellite"
    #echo "-- Markdown viewer: glow"
    echo "-- PDF viewer: zathura, okular"
    echo "Installation requires sudo permission"
}
install_editor_tool_packages () {
    # Text editor tools
    sudo dnf install -y vim neovim
    # Clipboard manager: parcellite
    sudo dnf install -y parcellite
    ## Glow [https://github.com/charmbracelet/glow]
    #cd $HOME/Desktop
    #git clone https://github.com/charmbracelet/glow.git
    #cd glow
    #sudo go build
    # Okular
    sudo dnf install -y okular
    # Zathura and pdf-plugins
    sudo dnf install -y zathura 'zathura-*'
    # Zathura-pywal [https://github.com/mlscarlson/zathura-pywal]
    cd "$HOME/Desktop"
    git clone https://github.com/mlscarlson/zathura-pywal.git
    cd zathura-pywal
    sudo make install
}

# Python tools
desc_python_tool_packages () {
    echo
    echo "Python tool packages including:"
    echo "-- pynvim: neovim python plugin"
    echo "-- ipdb: python debugger"
    echo "-- jedi: python autocompletion"
}
install_python_tool_packages () {
    /usr/bin/python -m pip install pynvim ipdb jedi --user
}

# Misc tools
desc_misc_tool_packages () {
    echo
    echo "Miscellaneous tool packages including:"
    echo "-- Gnome software: polkit-gnome, gnome-screenshot, nautilus"
    echo "-- File manager: ranger"
    echo "   -- File previewer: exiftool, mediainfo"
    echo "   -- Compressed file previewer: atool, untar, p7zip-plugins"
    echo "   -- HTML previewer: w3m, w3m-img"
    echo "   -- Image previewer: imagemagick, ueberzug, librsvg2-tools"
    echo "   -- Video previewer: ffmpegthumbnailer"
    echo "   -- PDF previewer: pdftotext pdftoppm"
    echo "   -- EPUB previewer: calibre"
    echo "   -- Text previewer: catdoc, pandoc"
    echo "   -- Font previewer: fontforge"
    echo "-- Bluetooth: blueman"
    echo "-- USB auto-mount: udiskie"
    echo "-- Network: NetworkManager, brave-browser, firefox"
    echo "-- Screenshot: flameshot, peek"
    echo "-- OCR Tool: tesseract, tesseract-langpak-eng, tesseract-langpack-chi_tra"
    echo "-- Magnifier: magnus"
    echo "Installation requires sudo permission"
}
install_misc_tool_packages () {
    # Gnome software
    sudo dnf install -y polkit-gnome gnome-screenshot nautilus
    # Bluetooth
    sudo dnf install -y blueman
    # USB/removable drive auto-mount
    sudo dnf install -y udiskie
    # Network
    sudo dnf install -y NetworkManager brave-browser firefox
    # Ranger [https://github.com/ranger/ranger]
    sudo dnf install -y ranger
    # File previewer
    sudo dnf install -y exiftool mediainfo
    # Compressed file previewer
    sudo dnf install -y atool unrar p7zip-plugins
    # HTML previewer, image preview engine
    sudo dnf install -y w3m w3m-img
    # Image previewer
    sudo dnf install -y imagemagick librsvg2-tools
    # Video previewer
    sudo dnf install -y ffmpegthumbnailer
    # PDF previewer
    sudo dnf install -y pdftotext pdftoppm
    # EPUB previewer
    sudo dnf install -y calibre
    # Text, Word, Excel previewer
    sudo dnf install -y catdoc pandoc
    # Font previewer
    sudo dnf install -y fontforge
    # Ueberzug
    sudo dnf install -y libXres-devel
    cd "$HOME/Desktop"
    git clone https://github.com/ueber-devel/ueberzug.git
    cd ueberzug
    git checkout 18.2.3
    pip install wheel
    /usr/bin/python setup.py install --user
    # Modeline Devicons
    cd "$HOME/Desktop"
    git clone \
        https://github.com/alexanderjeurissen/ranger_devicons.git \
        "$HOME/.config/ranger/plugins/ranger_devicons"
    git clone \
        https://github.com/cdump/ranger-devicons2 \
        "$HOME/.config/ranger/plugins/devicons2"
    # Screenshot and recording
    sudo dnf install -y flameshot peek
    # OCR Tool
    sudo dnf install -y tesseract tesseract-langpak-eng tesseract-langpack-chi_tra
    # Magnifier
    sudo dnf install -y python3-setproctitle
    cd "$HOME/Desktop"
    git clone https://github.com/stuartlangridge/magnus.git
    cd magnus
    sudo python setup.py install
}

PACKAGE_LIST=( terminal_packages \
               editor_tool_packages \
               input_method_packages \
               i3_packages \
               xcompositor_packages \
               xwindow_tool_packages \
               audio_tool_packages \
               customization_packages \
               python_tool_packages \
               misc_tool_packages \
             )

section3_greetings () {
    echo
    echo '# =============== Section 3 - Package Installation ================= #'
    echo '# This section is to install needed packages for working environment #'
    echo '# ================================================================== #'
    echo '# Package list:'
    for package in "${PACKAGE_LIST[@]}"; do
        echo "# -- ${package}"
    done
    echo
}

section3_greetings
echo "Do you want to install needed package for working environment ?"
select option_section3 in \
    'no' \
    'yes (one-by-one)' \
    'yes (all)'
do
    case ${option_section3} in
        'no')
            echo "Package installation is ignored ..."
            break
            ;;
        'yes (one-by-one)')
            # Add RPM repositories
            echo
            echo "Do you want to enable other RPM repositories ?"
            desc_RPM_repositories
            echo
            select option in \
                'no' \
                'yes'
            do
                case ${option} in \
                    'no')
                        echo "No RPM repository is enabled ..."
                        echo
                        break
                        ;;
                    'yes')
                        add_RPM_repositories
                        echo
                        break
                        ;;
                esac
            done
            # Install packages one-by-one
            for package in "${PACKAGE_LIST[@]}"; do
                echo "Do you want to install ${package} ?"
                "desc_${package}"
                echo
                select option in \
                    'no' \
                    'yes'
                do
                    case ${option} in
                        'no')
                            echo "${package} is ignored ..."
                            echo
                            break
                            ;;
                        'yes')
                            "install_${package}"
                            echo "${package} installation is done ..."
                            echo
                            break
                            ;;
                    esac
                done
            done
            break
            ;;
        'yes (all)')
            # Add RPM repositories
            echo
            echo "Do you want to enable other RPM repositories ?"
            echo
            desc_RPM_repositories
            select option in \
                'no' \
                'yes'
            do
                case ${option} in \
                    'no')
                        echo "No RPM repository is enabled ..."
                        echo
                        break
                        ;;
                    'yes')
                        add_RPM_repositories
                        echo
                        break
                        ;;
                esac
            done
            # Install all packages
            for package in "${PACKAGE_LIST[@]}"; do
                echo "${package}"
                "desc_${package}"
                echo
                "install_${package}"
            done
            echo "Package installation is done ..."
            break
            ;;
    esac
done

# ----------------------------------------------------------------------------
# Section 4 - End of my i3 environment installation
# ----------------------------------------------------------------------------
# End of environment installation. Note there are still some TODO things

section4_greetings () {
    echo
    echo '# ============== Section 4 - End of Installation ==================== #'
    echo '# This is the end of my i3 environment installation. Hope you like it #'
    echo '# =================================================================== #'
    echo
}

section4_greetings
# Set default picom
if [ ! -f "$HOME/.config/picom/picom.conf" ]; then
    "$REPO_DIR/config/i3/script/i3_default_valuechanger.sh" picom transparency
fi
# Set default flashfocus
if [ ! -f "$HOME/.config/flashfocus/flashfocus.yml" ]; then
    "$REPO_DIR/config/i3/script/i3_default_valuechanger.sh" flashfocus opaque
fi
# Set default conky
if [ ! -f "$HOME/.config/conky/conky_config_bindkey" ] \
    && [ -f "$HOME/.config/conky/conky_config_system" ]; then
    "$REPO_DIR/config/i3/script/i3_default_valuechanger.sh" conky_style minimal
fi

# Optional first-login setup and a concise dependency report.
install_post_setup
printf '%s\n' 'Log out and back in to load new profile, input-method, and group settings.'
