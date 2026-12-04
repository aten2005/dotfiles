#!/usr/bin/env bash
# Set up this machine from mise/config.toml. Run as your normal user from the
# dotfiles checkout; mise calls sudo itself when a step needs it.
#
#   ./install.sh                       everything
#   ./install.sh --dry-run             show what would change
#   ./install.sh --only dotfiles,tools a subset (see `mise bootstrap --help`)
#   ./install.sh -E nvidia --save-env  include the NVIDIA driver, and remember that
#
# Any arguments go straight to `mise bootstrap`.

set -euo pipefail

[[ $EUID -ne 0 ]] || { echo "run as your normal user, not root" >&2; exit 1; }
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v mise >/dev/null; then
	# mise is packaged in Terra; this is Terra's documented bootstrap.
	rpm -q terra-release >/dev/null || sudo dnf install -y --nogpgcheck \
		--repofrompath "terra,https://repos.fyralabs.com/terra$(rpm -E %fedora)" terra-release
	sudo dnf install -y mise
fi

# mise reads its global config from ~/.config/mise, so point that at the repo.
config="$HOME/.config/mise"
if [[ "$(readlink -f "$config")" != "$DOTFILES/mise" ]]; then
	if [[ -e "$config" || -L "$config" ]]; then
		backup="$config.bak.$(date +%Y%m%d%H%M%S)"
		echo "moving existing $config to $backup"
		mv "$config" "$backup"
	fi
	mkdir -p "$(dirname "$config")"
	ln -s "$DOTFILES/mise" "$config"
fi

exec mise bootstrap "$@"
