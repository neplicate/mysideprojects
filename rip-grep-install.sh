# Save it
mkdir -p ~/.local/bin
sudo chmod +x ~/.local/bin/rgx
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
exec bash
