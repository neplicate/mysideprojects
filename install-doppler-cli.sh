# GnuPG is required for binary signature verification
brew install gnupg

# Using curl
curl -Ls --tlsv1.2 --proto "=https" --retry 3 https://cli.doppler.com/install.sh | sudo sh

# Using wget
wget -t 3 -qO- https://cli.doppler.com/install.sh | sudo sh

# Using brew (not recommended as auto-update is not supported)
brew install dopplerhq/cli/doppler
