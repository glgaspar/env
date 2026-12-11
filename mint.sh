#!/bin/bash
# Cinnamon desktop customization for Linux Mint. Run inside the desktop session.
# ./mint.sh shows a checklist; ./mint.sh theme panel ... runs those items; --choose only prints the picks (setup.sh uses it).
cd "$(dirname "$0")"

choose() {
    whiptail --title "$1" --separate-output --checklist "Space toggles, Enter confirms" \
        $(($(tput lines) - 4)) 100 $(($(tput lines) - 12)) "${@:2}" 3>&1 1>&2 2>&3
}
want() { grep -qx "$1" <<< "$selected"; }

items=(
    theme    "Theme: Mint-Y-Dark-Pink, Mint-Y-Pink icons, Bibata cursor" ON
    panel    "Single 20px autohiding top panel" ON
    alttab   "Alt-tab with icons and thumbnails, current workspace only" ON
    gestures "Touchpad gestures" ON
    power    "Never sleep, blank or lock; ignore closing the lid" ON
    numlock  "Numlock on at login" ON
    terminal "GNOME Terminal runs zsh" ON
    plank    "Plank dock" ON
    ccd      "Centered Cinnamon Dock extension" OFF
    conky    "Conky + config, started at login" ON
    grub     "Grub 10 second timeout" ON
)

if [[ "$1" == "--choose" ]]; then
    choose "Mint customizations" "${items[@]}"
    exit
fi
selected=$(printf '%s\n' "$@")
[[ -z "$selected" ]] && { selected=$(choose "Mint customizations" "${items[@]}") || exit 1; }

autostart() {
    mkdir -p ~/.config/autostart
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nTerminal=false\nX-GNOME-Autostart-enabled=true\nX-GNOME-Autostart-Delay=%s\n' "$1" "$2" "$3" > ~/.config/autostart/$1.desktop
}

if want theme; then
    for schema in org.cinnamon.desktop.interface org.gnome.desktop.interface; do
        gsettings set $schema gtk-theme 'Mint-Y-Dark-Pink'
        gsettings set $schema icon-theme 'Mint-Y-Pink'
        gsettings set $schema cursor-theme 'Bibata-Modern-Classic'
    done
    gsettings set org.cinnamon.theme name 'Mint-Y-Dark-Pink'
fi

if want panel; then
    gsettings set org.cinnamon panels-enabled "['1:0:top']"
    gsettings set org.cinnamon panels-height "['1:20']"
    gsettings set org.cinnamon panels-autohide "['1:true']"
    gsettings set org.cinnamon enabled-applets "['panel1:left:0:menu@cinnamon.org:0', 'panel1:left:1:separator@cinnamon.org:1', 'panel1:right:0:systray@cinnamon.org:3', 'panel1:right:1:xapp-status@cinnamon.org:4', 'panel1:right:2:notifications@cinnamon.org:5', 'panel1:right:3:removable-drives@cinnamon.org:7', 'panel1:right:4:keyboard@cinnamon.org:8', 'panel1:right:5:favorites@cinnamon.org:9', 'panel1:right:6:network@cinnamon.org:10', 'panel1:right:7:sound@cinnamon.org:11', 'panel1:right:8:power@cinnamon.org:12', 'panel1:right:9:cornerbar@cinnamon.org:14', 'panel1:center:0:calendar@cinnamon.org:15']"
    gsettings set org.cinnamon next-applet-id 16
fi

if want alttab; then
    gsettings set org.cinnamon alttab-switcher-style 'icons+thumbnails'
    gsettings set org.cinnamon alttab-switcher-show-all-workspaces false
fi

if want gestures; then
    while read -r key action; do
        gsettings set org.cinnamon.gestures "$key" "$action::end"
    done << 'EOF'
swipe-up-2 PUSH_TILE_UP
swipe-down-2 PUSH_TILE_DOWN
swipe-left-2 PUSH_TILE_LEFT
swipe-right-2 PUSH_TILE_RIGHT
swipe-up-3 TOGGLE_EXPO
swipe-down-3 TOGGLE_OVERVIEW
swipe-left-3 WORKSPACE_NEXT
swipe-right-3 WORKSPACE_PREVIOUS
swipe-up-4 VOLUME_UP
swipe-down-4 VOLUME_DOWN
swipe-left-4 WINDOW_WORKSPACE_PREVIOUS
swipe-right-4 WINDOW_WORKSPACE_NEXT
tap-3 MEDIA_PLAY_PAUSE
EOF
fi

if want power; then
    power=org.cinnamon.settings-daemon.plugins.power
    gsettings set $power lid-close-ac-action 'nothing'
    gsettings set $power lid-close-battery-action 'nothing'
    gsettings set $power sleep-display-ac 0
    gsettings set $power sleep-display-battery 0
    gsettings set $power sleep-inactive-ac-timeout 0
    gsettings set $power sleep-inactive-battery-timeout 0
    gsettings set org.cinnamon.desktop.session idle-delay 0
fi

if want numlock; then
    gsettings set org.cinnamon.desktop.peripherals.keyboard numlock-state true
fi

if want terminal; then
    profile=$(gsettings get org.gnome.Terminal.ProfilesList default | tr -d "'")
    path="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$profile/"
    gsettings set "$path" use-custom-command true
    gsettings set "$path" custom-command 'zsh'
fi

if want plank; then
    sudo apt install -y plank
    dock=net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
    launchers=~/.config/plank/dock1/launchers
    mkdir -p $launchers
    items=()
    # apps that aren't installed are skipped
    for app in nemo anydesk com.microsoft.VSCode brave-browser dbeaver-ce org.gnome.Terminal com.getpostman.Postman; do
        for dir in /usr/share/applications /var/lib/flatpak/exports/share/applications ~/.local/share/flatpak/exports/share/applications; do
            if [[ -f "$dir/$app.desktop" ]]; then
                printf '[PlankDockItemPreferences]\nLauncher=file://%s\n' "$dir/$app.desktop" > $launchers/$app.dockitem
                items+=("'$app.dockitem'")
                break
            fi
        done
    done
    gsettings set $dock dock-items "[$(IFS=,; echo "${items[*]}")]"
    gsettings set $dock alignment 'center'
    gsettings set $dock hide-mode 'dodge-maximized'
    gsettings set $dock icon-size 34
    gsettings set $dock theme 'Transparent'
    gsettings set $dock zoom-enabled true
    autostart plank plank 0
fi

if want ccd; then
    wget -qO /tmp/ccd.zip "https://cinnamon-spices.linuxmint.com/files/extensions/centered-cinnamon-dock@mostlynick3.zip"
    mkdir -p ~/.local/share/cinnamon/extensions
    unzip -q -o /tmp/ccd.zip -d ~/.local/share/cinnamon/extensions/
    rm /tmp/ccd.zip
    gsettings set org.cinnamon enabled-extensions "['centered-cinnamon-dock@mostlynick3']"
fi

if want conky; then
    sudo apt install -y conky-all
    # the config was made on the old laptop: one CPU line per core here, and this machine's network interfaces
    mkdir -p ~/.config/conky
    wired=$(ls /sys/class/net | grep -m1 '^en')
    wifi=$(ls /sys/class/net | grep -m1 '^wl')
    awk -v n="$(nproc)" '
        /^CPU[0-9]+ \$\{cpu/ { next }
        /CPU1 \$\{cpu cpu1\}/ { for (i = 1; i <= n; i++) print (i == 1 ? "$font${color White}" : "") "CPU" i " ${cpu cpu" i "}% ${cpubar cpu" i "}"; next }
        1' conky/conky.conf |
        sed -e "s/enp2s0/${wired:-enp2s0}/g" -e "s/wlp0s20f3/${wifi:-wlp0s20f3}/g" > ~/.config/conky/conky.conf
    autostart conky "conky --daemonize --pause=1" 15
fi

if want grub; then
    sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=10/' /etc/default/grub
    sudo update-grub
fi
