# Translations of labels in configuration files

The programs choose the language of what they show from the session's locale. PipeWire and WirePlumber
configuration files cannot: the device labels in them are fixed text, in English in this repository.

Each file here is a `sed` script that puts the labels of one language in place when a configuration file is
installed:

```sh
sed -f translations/it.sed microphone/mac-mic.conf > ~/.config/pipewire/mac-mic.conf
```

| File | Language |
| --- | --- |
| `it.sed` | Italian |
