# Spool Bar Plugin (`wrene.spool`)

Companion Omarchy bar widget for [Spool](https://github.com/wrene/spool): shows live printer state (ready, printing, paused, offline, or low-toner/error alert), loaded paper size, live CMYK toner levels (via IPP, SNMP, or Dell/HBPL USB IEEE 1284 `STS:`), active job count, and a one-click **Open Spool** launcher.

## Install

```bash
omarchy plugin add https://github.com/wrene/spool-plugin --enable
omarchy bar put wrene.spool --section right
```

## Interactions

- **Left-click:** open the status & CMYK toner popup card
- **Right-click:** launch Spool directly

## License

MIT
