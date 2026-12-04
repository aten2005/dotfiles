#!/bin/bash

if [ "$EUID" -ne 0 ]
 then echo "Please run as root!"
 exit
fi

sudo dnf -y install \
	git \
	curl \
	zsh \
	&& dnf clean all

#Set zsh as the default shell
sudo chsh $USER

#Install ohmyzsh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

#Install powerlevel10k
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k

#Install zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-autosuggestions ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions

cd ~/dotfiles/

rm -rf ~/.zshrc
cp ./.zshrc ~/.zshrc

rm -rf ~/.p10k.zsh
cp ./.p10k.zsh ~/.p10k.zsh

rm -rf ~/.oh-my-zsh
cp -r ./.oh-my-zsh ~/.oh-my-zsh/

rm -rf ~/.wezterm.lua
cp ./.wezterm.lua ~/.wezterm.lua

#Desktop: mango compositor + quickshell bar/launcher
#The script runs as root, so link configs into the invoking user's home instead of root's.
DESKTOP_USER="${SUDO_USER:-$USER}"
DESKTOP_HOME=$(getent passwd "$DESKTOP_USER" | cut -d: -f6)
DOTFILES="$DESKTOP_HOME/dotfiles"

#mangowm is packaged in the Terra repo, everything else in Fedora's own repos
if ! rpm -q terra-release >/dev/null 2>&1; then
	dnf -y install --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release
fi

dnf -y install \
	mangowm \
	quickshell \
	cliphist \
	wl-clipboard \
	grim \
	slurp \
	swaybg \
	kanshi \
	kitty \
	nautilus \
	tuned-ppd \
	file

#Bar fonts: JetBrainsMono Nerd Font (text); lucide.ttf (icons) loads from the quickshell config itself
sudo -u "$DESKTOP_USER" mkdir -p "$DESKTOP_HOME/.local/share/fonts"
sudo -u "$DESKTOP_USER" cp "$DOTFILES/JetBrains-Mono-Nerd-Font-Complete.ttf" "$DESKTOP_HOME/.local/share/fonts/"
sudo -u "$DESKTOP_USER" fc-cache -f

#Symlink so edits in either place land in the repo; back up any existing real config first
for app in mango quickshell kanshi; do
	target="$DESKTOP_HOME/.config/$app"
	if [ -e "$target" ] && [ ! -L "$target" ]; then
		mv "$target" "$target.bak.$(date +%s)"
	fi
	sudo -u "$DESKTOP_USER" mkdir -p "$DESKTOP_HOME/.config"
	sudo -u "$DESKTOP_USER" ln -sfn "$DOTFILES/$app" "$target"
done

echo "Installed successfully!!"
exit
