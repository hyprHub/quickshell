HyprHub Rofi Themes (Win + R va Win + V)

O'rnatish (backup bilan):
  mkdir -p ~/.config/rofi/themes ~/.local/bin
  [ -f ~/.config/rofi/themes/grid.rasi ] && cp ~/.config/rofi/themes/grid.rasi ~/.config/rofi/themes/grid.rasi.bak
  [ -f ~/.config/rofi/themes/clipboard.rasi ] && cp ~/.config/rofi/themes/clipboard.rasi ~/.config/rofi/themes/clipboard.rasi.bak
  [ -f ~/.local/bin/clipboard-menu ] && cp ~/.local/bin/clipboard-menu ~/.local/bin/clipboard-menu.bak

  cp themes/grid.rasi ~/.config/rofi/themes/grid.rasi
  cp themes/clipboard.rasi ~/.config/rofi/themes/clipboard.rasi
  cp bin/clipboard-menu ~/.local/bin/clipboard-menu
  chmod +x ~/.local/bin/clipboard-menu

hyprland.lua bilan mosligi:
  Win + R -> rofi -show drun -theme ~/.config/rofi/themes/grid.rasi
  Win + V -> ~/.local/bin/clipboard-menu
