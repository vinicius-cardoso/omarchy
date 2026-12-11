# Omarchy

My customizations for [Omarchy](https://omarchy.org/).

## Layout

```
plugins/   Omarchy shell plugins (bar widgets), one folder per plugin id
install.sh copies the plugins into ~/.config/omarchy/plugins and puts them on the bar
```

More folders (themes, Hyprland bindings, hooks) will go next to `plugins/` as they appear.

## Install

```bash
git clone https://github.com/vinicius-cardoso/omarchy.git
cd omarchy
./install.sh                            # every plugin
./install.sh vinicius-cardoso.sysmon    # just one
./install.sh --remove vinicius-cardoso.sysmon
```

Omarchy does not load symlinked plugins, so the script copies them. Run it again after a change to update the installed copy.

## Plugins

### System Monitor (`vinicius-cardoso.sysmon`)

![The widget in the bar](plugins/vinicius-cardoso.sysmon/bar.png)

<img src="plugins/vinicius-cardoso.sysmon/card.png" alt="The detail card opened from the bar" width="304">

CPU and GPU temperature in the bar. **Left-click** opens a card with:

- **CPU**: usage, temperature, average clock, fastest core against its rated max, RAM used
- **GPU**: usage, temperature, core and memory clock, power draw against its limit, VRAM, fan

**Right-click** opens btop. A temperature turns to the theme's urgent color at 85 °C (CPU) or 83 °C (GPU).

It reads `/proc/stat`, `/proc/meminfo`, the CPU's hwmon sensor (`k10temp`, `zenpower` or `coretemp`) and `cpufreq`, and `nvidia-smi` for the GPU, so the GPU half needs an NVIDIA card. It polls every 3 seconds (every second while the card is open) and stops while the screen is locked.

Strings are in English and Portuguese and follow Omarchy's language setting.
