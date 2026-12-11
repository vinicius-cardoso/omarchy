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

Omarchy does not load symlinked plugins, so the script copies them. Run it again after a change to update the installed copy. The running shell keeps the code it first loaded for a plugin, so when an installed plugin changed the script restarts the shell (`omarchy restart shell`).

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

### Claude Usage (`vinicius-cardoso.claude`)

<img src="plugins/vinicius-cardoso.claude/card.png" alt="The Claude Usage card opened from the bar" width="302">

Claude plan usage in the bar: `󰙴 28% · 15%  󰆍 3` is the 5-hour session, the week, and the Claude Code sessions running. **Left-click** opens a card with:

- the 5-hour and weekly meters, each with how long until it resets and the reset time
- today's prompts and tokens
- every running Claude Code session: its folder and how long it has been open

**Right-click** asks Omarchy to refresh the limits. A meter turns to the urgent color at 80%.

It makes no network requests and never reads your Claude credentials. The limits come from `~/.local/state/omarchy/agents/usage/claude.json`, which Omarchy's own **Agents** widget (`omarchy.agents`) keeps fresh, so keep that widget on the bar. Sessions are `claude` processes attached to a terminal.

### Bitcoin (`vinicius-cardoso.btc`)

<img src="plugins/vinicius-cardoso.btc/card.png" alt="The Bitcoin card opened from the bar" width="301">

BTC/USD price and 24h change in the bar. **Left-click** opens a card with:

- the price, its 24h range and volume
- the change over 1 day, 1 week, 1 month, 3 months, the year so far, 1 year and 5 years, next to the price back then
- the 50-day, 200-day and 200-week moving averages and how far the price is from each
- the all-time high, how far below it the price is, the 52-week range, and sats per dollar

**Right-click** refreshes. Gains are green and losses red: the theme's accent and red when they really are green and red, otherwise a plain green or red (some themes make every color, red included, a shade of one hue).

**Network:** it calls Kraken's public market data API (`https://api.kraken.com/0/public/`, no account or key): the price every minute and the history every 30 minutes, only while the bar is on screen and the session is unlocked. Requests time out after 10 seconds and responses over 2 MB are refused. To stop it, take the widget off the bar with `./install.sh --remove vinicius-cardoso.btc`.
