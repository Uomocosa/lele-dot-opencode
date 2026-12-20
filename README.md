# lele-dot-opencode

My opencode config and skills, plus the Pi config (`pi/`). Clone it to `~/.config/opencode`.

## Pi, on a new PC

After installing Pi, link its config (this replaces Pi's own `settings.json` and `models.json`):

```bash
mkdir -p ~/.pi/agent && ln -sf ~/.config/opencode/pi/{settings,models}.json ~/.pi/agent/
```

Then log in to Pi. Its login file (`auth.json`) stays out of this repo.
