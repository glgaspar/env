#!/bin/bash

ask() { read -p "$1 (y/n) " answer; [[ "$answer" == "y" ]]; }

pkg() {
    if [[ "$os" == "d" ]]; then
        sudo apt install -y "$@"
    else
        sudo pacman -S --needed --noconfirm "$@"
    fi
}

aur() {
    git clone "https://aur.archlinux.org/$1.git" "/tmp/$1"
    (cd "/tmp/$1" && makepkg -sri --noconfirm)
    rm -rf "/tmp/$1"
}

flatpak_install() {
    pkg flatpak
    sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    sudo flatpak install -y flathub "$1"
}

deb_install() {
    wget -qO /tmp/pkg.deb "$1"
    sudo apt install -y /tmp/pkg.deb
    rm -f /tmp/pkg.deb
}

echo "Select type of Linux: "
echo "Arch (a)"
echo "Debian (d)"
read os

if [[ "$os" == "d" ]];then
    echo "Debian selected!"
    echo "Starting installation..."

    sudo apt update
    sudo apt upgrade
    sudo apt install -y zsh git tmux fontconfig wget unzip curl

    echo "Installing latest Go..."
    GO_VERSION=$(curl -s "https://go.dev/VERSION?m=text" | head -n 1 | tr -d '\r')
    wget -qO /tmp/go.tar.gz "https://go.dev/dl/${GO_VERSION}.linux-amd64.tar.gz"
    sudo rm -rf /usr/local/go
    sudo tar -C /usr/local -xzf /tmp/go.tar.gz
    sudo ln -sf /usr/local/go/bin/go /usr/local/bin/go
    sudo ln -sf /usr/local/go/bin/gofmt /usr/local/bin/gofmt
    rm -f /tmp/go.tar.gz

    curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash -
    sudo apt install -y nodejs
    sudo bash ./docker_debian.sh
    deb_install 'https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64'
    sudo apt install ruby-full

elif [[ "$os" == "a" ]];then
    echo "Arch selected!"
    echo "Starting installation..."

    sudo pacman -Syu --noconfirm
    sudo pacman -S --needed --noconfirm base-devel git zsh tmux ruby ghostty fontconfig wget unzip nodejs-lts-krypton npm go

    echo "Installing Docker Desktop from AUR..."
    aur docker-desktop
    aur visual-studio-code-bin
else
    echo "You chose poorly..."
    exit 1
fi

sudo systemctl start docker.service
sudo systemctl enable docker.service
sudo usermod -aG docker $USER

# terminal setup

echo "Changing default shell to zsh"
sudo usermod -s $(which zsh) $USER

echo "Installing Hack Nerd Font for colorls icons"
rm -f ~/.local/share/fonts/*Hack*.ttf
wget -qO /tmp/Hack.zip "https://github.com/ryanoasis/nerd-fonts/releases/download/v2.3.3/Hack.zip"
unzip -q -o /tmp/Hack.zip -d ~/.local/share/fonts/
rm /tmp/Hack.zip
fc-cache -f

sh -c "$(wget https://raw.github.com/ohmyzsh/ohmyzsh/master/tools/install.sh -O -)" #oh my zsh
# zsh plugins
git clone https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-syntax-highlighting.git ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k

sudo gem install colorls

mkdir -p ~/.local/bin
cat << 'EOF' > ~/.local/bin/lst
#!/bin/zsh
colorls --sd -a --tree=5 "$@"
EOF
chmod +x ~/.local/bin/lst
ln -sf ~/.local/bin/lst ~/.local/bin/tree

git clone https://github.com/ThePrimeagen/tmux-sessionizer.git
mv -f tmux-sessionizer ~/tmux-sessionizer
cp -f .zshrc ~/.zshrc

if ask "Oh My Tmux?"; then
    curl -fsSL "https://github.com/gpakosz/.tmux/raw/refs/heads/master/install.sh#$(date +%s)" | bash
    mkdir -p ~/.config/tmux
    cp -f .tmux.conf.local ~/.config/tmux/tmux.conf.local
    cp -f .tmux.conf.local ~/.tmux.conf.local
fi

if ask "Are you using Grub?"; then
    git clone https://github.com/vinceliuice/grub2-themes.git
    cd grub2-themes
    sudo ./install.sh -b -t tela vimix
    cd ..
    rm -rf grub2-themes
fi

if ask "Do you want to install the latest version of Neovim?"; then
    pkg neovim
fi

if ask "Do you want to install the latest version of JUI?"; then
    go install github.com/glgaspar/jui@latest
    sudo install ~/go/bin/jui /usr/local/bin/
fi

if ask "Do you want to install the latest version of Lazygit?"; then
    if [[ "$os" == "d" ]]; then
        LAZYGIT_VERSION=$(curl -s "https://api.github.com/repos/jesseduffield/lazygit/releases/latest" | \grep -Po '"tag_name": *"v\K[^"]*')
        curl -Lo lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
        tar xf lazygit.tar.gz lazygit
        sudo install lazygit /usr/local/bin/
        rm lazygit.tar.gz lazygit
    else
        pkg lazygit
    fi
fi

if ask "Do you want to install the latest version of Lazysql?"; then
    if [[ "$os" == "d" ]]; then
        go install github.com/jorgerojas26/lazysql@latest
        sudo install ~/go/bin/lazysql /usr/local/bin/
    else
        pkg lazysql
    fi
fi

if ask "Do you want to install btop (System Monitor)?"; then
    pkg btop
fi

if ask "Do you want to install k9s (Kubernetes TUI)?"; then
    if [[ "$os" == "d" ]]; then
        go install github.com/derailed/k9s@latest
        sudo install ~/go/bin/k9s /usr/local/bin/
    else
        pkg k9s
    fi
fi

if ask "Do you want to install superfile (Terminal File Manager)?"; then
    if [[ "$os" == "d" ]]; then
        SPF_VERSION=$(curl -s "https://api.github.com/repos/yorukot/superfile/releases/latest" | grep -Po '"tag_name": *"v\K[^"]*')
        curl -Lo superfile.tar.gz "https://github.com/yorukot/superfile/releases/download/v${SPF_VERSION}/superfile-linux-v${SPF_VERSION}-amd64.tar.gz"
        tar xf superfile.tar.gz ./dist/superfile-linux-v${SPF_VERSION}-amd64/spf
        sudo install ./dist/superfile-linux-v${SPF_VERSION}-amd64/spf /usr/local/bin/
        sudo ln -sf /usr/local/bin/spf /usr/local/bin/superfile
        rm -rf superfile.tar.gz ./dist
    else
        pkg superfile
        sudo ln -sf /usr/bin/spf /usr/local/bin/superfile 2>/dev/null || true
    fi

    # Apply superfile configuration and morgan-codes theme
    if [[ -d "./superfile" ]]; then
        mkdir -p ~/.config/superfile/theme
        cp -r ./superfile/* ~/.config/superfile/
    fi
fi

if ask "Set global git name and email?"; then
    read -p "Name: " git_name
    read -p "Email: " git_email
    git config --global user.name "$git_name"
    git config --global user.email "$git_email"
fi

if ask "Do you want to install the GitHub CLI (gh) and log in?"; then
    if [[ "$os" == "d" ]]; then pkg gh; else pkg github-cli; fi
    gh auth login
    gh auth setup-git
fi

if ask "Do you want to install fzf, ripgrep and xclip?"; then
    pkg fzf ripgrep xclip
fi

if ask "Do you want to install Go dev tools (air, dlv, gopls, staticcheck, grpcurl)?"; then
    go install github.com/air-verse/air@latest
    go install github.com/go-delve/delve/cmd/dlv@latest
    go install golang.org/x/tools/gopls@latest
    go install honnef.co/go/tools/cmd/staticcheck@latest
    go install github.com/fullstorydev/grpcurl/cmd/grpcurl@latest
fi

if ask "Do you want to install kubectl?"; then
    curl -Lo /tmp/kubectl "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
    sudo install /tmp/kubectl /usr/local/bin/
    rm /tmp/kubectl
fi

if ask "Do you want to install Ansible and sshpass?"; then
    pkg ansible sshpass
fi

if ask "Do you want to install DBeaver CE?"; then
    if [[ "$os" == "d" ]]; then
        deb_install https://dbeaver.io/files/dbeaver-ce_latest_amd64.deb
    else
        pkg dbeaver
    fi
fi

if ask "Do you want to install the MSSQL ODBC driver and tools (sqlcmd)?"; then
    if [[ "$os" == "d" ]]; then
        # Mint keeps the Ubuntu version it is based on in upstream-release
        UBUNTU_VERSION=$(. /etc/upstream-release/lsb-release 2>/dev/null && echo "$DISTRIB_RELEASE" || (. /etc/os-release && echo "$VERSION_ID"))
        deb_install "https://packages.microsoft.com/config/ubuntu/${UBUNTU_VERSION}/packages-microsoft-prod.deb"
        sudo apt update
        sudo ACCEPT_EULA=Y apt install -y msodbcsql17 mssql-tools unixodbc-dev
    else
        pkg unixodbc
        aur msodbcsql17
        aur mssql-tools
    fi
fi

if ask "Do you want to install Brave?"; then
    if [[ "$os" == "d" ]]; then
        sudo curl -fsSLo /usr/share/keyrings/brave-browser-archive-keyring.gpg https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg
        sudo curl -fsSLo /etc/apt/sources.list.d/brave-browser-release.sources https://brave-browser-apt-release.s3.brave.com/brave-browser.sources
        sudo apt update
        pkg brave-browser
    else
        aur brave-bin
    fi
fi

if ask "Do you want to install AnyDesk?"; then
    if [[ "$os" == "d" ]]; then
        sudo install -m 0755 -d /etc/apt/keyrings
        sudo curl -fsSLo /etc/apt/keyrings/keys.anydesk.com.asc https://keys.anydesk.com/repos/DEB-GPG-KEY
        echo "deb [signed-by=/etc/apt/keyrings/keys.anydesk.com.asc] https://deb.anydesk.com all main" | sudo tee /etc/apt/sources.list.d/anydesk-stable.list > /dev/null
        sudo apt update
        pkg anydesk
    else
        aur anydesk-bin
    fi
fi

if ask "Do you want to install Teams for Linux (flatpak)?"; then
    flatpak_install com.github.IsmaelMartinez.teams_for_linux
fi

if ask "Do you want to install Remmina (flatpak)?"; then
    flatpak_install org.remmina.Remmina
fi

if ask "Do you want to install Obsidian?"; then
    if [[ "$os" == "d" ]]; then
        deb_install "$(curl -s https://api.github.com/repos/obsidianmd/obsidian-releases/releases/latest | grep -Po '"browser_download_url": *"\K[^"]*amd64\.deb')"
    else
        pkg obsidian
    fi
fi

if ask "Do you want to install Syncthing (runs as a user service)?"; then
    pkg syncthing
    systemctl --user enable --now syncthing.service
fi

if ask "Do you want to install Tailscale and log in?"; then
    curl -fsSL https://tailscale.com/install.sh | sh
    sudo systemctl enable --now tailscaled
    sudo tailscale up
fi

if grep -q '^ID=linuxmint' /etc/os-release && ask "I see you're running Mint, want to customize it?"; then
    bash ./mint.sh
fi

echo "Installation complete! Please restart your terminal to apply changes."
