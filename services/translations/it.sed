# Italian labels for the configuration files that cannot choose a language by themselves (PipeWire and
# WirePlumber configuration has no translation mechanism). Apply when installing, for example:
#   sed -f translations/it.sed mac-mic.conf > ~/.config/pipewire/mac-mic.conf
# The programs (mac-speakers, …) pick their labels from the session's locale and need none of this.
s/node\.description = "Internal microphone (noise reduction)"/node.description = "Microfono interno (riduzione rumore)"/
s/node\.description = "Microphone" }/node.description = "Microfono" }/
s/device\.description = "External display" device\.nick = "External display"/device.description = "Schermo esterno" device.nick = "Schermo esterno"/
