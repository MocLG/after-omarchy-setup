#!/bin/bash

echo "Make sure that you know your sudo(root) password as script will not be able to work without it, make sure to enter it when prompted."
echo "Due to recent library issue with yay on omarchy, script will (re)install the latest version of yay, which fixes the issue."
echo "Script will begin in 5s..."
sleep 5
mkdir ~/yay_update && cd ~/yay_update
git clone https://aur.archlinux.org/yay.git && cd yay
makepkg -si


if ! command -v zsh &>/dev/null; then
    yay -S --noconfirm --needed zsh
fi

yay -S --noconfirm --needed asdf-vm

if ! command -v asdf &>/dev/null; then
    echo "asdf is not installed."
    exit 1
fi

# Install nodejs build dependencies
yay -S --noconfirm --needed base-devel openssl zlib

# Install nodejs plugin for asdf if not already installed
if ! asdf plugin list | grep -q nodejs; then
    asdf plugin add nodejs https://github.com/asdf-vm/asdf-nodejs.git
fi

# Install latest LTS nodejs if no nodejs version is installed
if ! asdf list nodejs &>/dev/null || [ -z "$(asdf list nodejs 2>/dev/null)" ]; then
    asdf install nodejs latest:20
    asdf set -u nodejs latest:20
fi

if ! command -v asdf &>/dev/null; then
    echo "asdf is not installed."
    exit 1
fi

# Install Ruby build dependencies
echo "Installing Ruby build dependencies..."
yay -S --noconfirm --needed base-devel gcc make openssl readline zlib libyaml libffi

# Install ruby plugin for asdf if not already installed
if ! asdf plugin list | grep -q ruby; then
    asdf plugin add ruby https://github.com/asdf-vm/asdf-ruby.git
fi

# Install latest stable Ruby if no ruby version is installed
if ! asdf list ruby &>/dev/null || [ -z "$(asdf list ruby 2>/dev/null)" ]; then
    echo "Installing Ruby..."
    asdf install ruby latest
    asdf set -u ruby latest
fi

echo "Ruby installation complete!"

echo "Installing PostgreSQL..."
yay -S --noconfirm --needed postgresql

# Check if data directory already exists and is initialized
if [ ! -d "/var/lib/postgres/data" ] || [ -z "$(ls -A /var/lib/postgres/data 2>/dev/null)" ]; then
    echo "Initializing PostgreSQL database..."
    sudo -u postgres initdb -D /var/lib/postgres/data --locale=C.UTF-8 --encoding=UTF8 --data-checksums
else
    echo "PostgreSQL data directory already initialized, skipping..."
fi

# Start and enable PostgreSQL service
echo "Starting PostgreSQL service..."
sudo systemctl start postgresql
sudo systemctl enable postgresql

# Wait for PostgreSQL to be ready
sleep 2

# Create a database user matching the current user if it doesn't exist
echo "Setting up PostgreSQL user..."
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_user WHERE usename='$USER'" | grep -q 1; then
    sudo -u postgres createuser --interactive -d "$USER"
    echo "Created PostgreSQL user: $USER"
else
    echo "PostgreSQL user $USER already exists"
fi

# Create a default database for the user if it doesn't exist
if ! sudo -u postgres psql -lqt | cut -d \| -f 1 | grep -qw "$USER"; then
    createdb "$USER"
    echo "Created default database: $USER"
else
    echo "Database $USER already exists"
fi

echo "PostgreSQL installation and setup complete!"
echo "You can now connect to PostgreSQL using: psql"

yay -S --noconfirm --needed ghostty

set -e

# Install tmux
yay -S --noconfirm --needed tmux

# Check if tmux is installed
if ! command -v tmux &>/dev/null; then
  echo "tmux installation failed."
  exit 1
fi

TPM_DIR="$HOME/.tmux/plugins/tpm"

# Check if TPM is already installed
if [ -d "$TPM_DIR" ]; then
  echo "TPM is already installed in $TPM_DIR"
else
  echo "Installing Tmux Plugin Manager (TPM)..."
  git clone https://github.com/tmux-plugins/tpm $TPM_DIR
fi

echo "TPM installed successfully!"

set +e

yay -S --noconfirm --needed stow

RIGINAL_DIR=$(pwd)
#Using my personal favorite dotfiles by typecraft-dev, however we will be using my fork with several fixes
REPO_URL="https://github.com/MocLG/dotfiles"
REPO_NAME="dotfiles"

is_stow_installed() {
  pacman -Qi "stow" &> /dev/null
}

if ! is_stow_installed; then
  echo "Install stow first"
  exit 1
fi

cd ~

# Check if the repository already exists
if [ -d "$REPO_NAME" ]; then
  echo "Repository '$REPO_NAME' already exists. Skipping clone"
else
  git clone "$REPO_URL"
fi

# Check if the clone was successful
if [ $? -eq 0 ]; then
  echo "removing old configs"
  rm -rf ~/.config/nvim ~/.config/starship.toml ~/.local/share/nvim/ ~/.cache/nvim/ ~/.config/ghostty/config

  cd "$REPO_NAME"
  stow zshrc
  stow ghostty
  stow tmux
  stow nvim
  stow starship
else
  echo "Failed to clone the repository."
  exit 1
fi

set -e

HYPRLAND_CONFIG="$HOME/.config/hypr/hyprland.conf"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OVERRIDES_CONFIG="$SCRIPT_DIR/hyprland-overrides.conf"
SOURCE_LINE="source = $OVERRIDES_CONFIG"

# Check if hyprland config exists
if [ ! -f "$HYPRLAND_CONFIG" ]; then
    echo "Hyprland config not found at $HYPRLAND_CONFIG"
    echo "Please install hyprland first"
    exit 1
fi

# Check if overrides config exists
if [ ! -f "$OVERRIDES_CONFIG" ]; then
    echo "Overrides config not found at $OVERRIDES_CONFIG"
    exit 1
fi

# Check if source line already exists in hyprland.conf
if grep -Fxq "$SOURCE_LINE" "$HYPRLAND_CONFIG"; then
    echo "Source line already exists in $HYPRLAND_CONFIG"
else
    echo "Adding source line to $HYPRLAND_CONFIG"
    echo "" >> "$HYPRLAND_CONFIG"
    echo "$SOURCE_LINE" >> "$HYPRLAND_CONFIG"
    echo "Source line added successfully"
fi

echo "Hyprland overrides setup complete!"

set +e

if ! command -v zsh &>/dev/null; then
    echo "Zsh is not installed."
    exit 1
fi

# Get the path to zsh
ZSH_PATH=$(which zsh)

# Check if zsh is already the default shell
if [ "$SHELL" = "$ZSH_PATH" ]; then
    echo "Zsh is already your default shell."
    exit 0
fi

# Add zsh to /etc/shells if not already there
if ! grep -q "^$ZSH_PATH$" /etc/shells; then
    echo "$ZSH_PATH" | sudo tee -a /etc/shells >/dev/null
fi

# Change the default shell to zsh
chsh -s "$ZSH_PATH"

echo "Default shell changed to zsh. Please log out and log back in for the change to take effect."
