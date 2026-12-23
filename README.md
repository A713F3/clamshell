<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.svg">
    <img src="docs/logo-light.svg" width="100" alt="Clamshell logo">
  </picture>
</p>

<h1 align="center">Clamshell</h1>

Use your MacBook with the lid closed, even on battery. A small macOS menu bar app that also turns off the built-in display while a monitor is connected. Works with DisplayLink.

## Install

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/A713F3/clamshell.git
cd clamshell
./install.sh
```

This builds the app into `~/Applications`. It asks for your password once, to add a sudoers rule (`/etc/sudoers.d/clamshell`) that allows only `pmset -a disablesleep 0` and `1`.

To remove everything, run `./uninstall.sh`.

## Usage

Click the shell icon and choose **Start Clamshell**. You can also toggle **Turn off built-in display** and **Prevent sleep** separately.

Unplug the monitor and the built-in display comes back. Clamshell stops by itself below 10% battery, or after 2 hours with the lid closed and no monitor.

> [!WARNING]
> Your Mac stays awake with the lid closed. Stop Clamshell before putting it in a bag, or it can overheat.

## Troubleshooting

- **Built-in display stays dark after stopping:** keep Clamshell running, then close and reopen the lid. If that does not help, restart your Mac.
- **Mac won't sleep:** run `sudo pmset -a disablesleep 0`.

## Compatibility

Tested on a 13-inch Apple Silicon MacBook running macOS 26, with two monitors over DisplayLink. Other setups are untested.

The display is turned off with an undocumented macOS API, so a system update may break it. Sidecar and AirPlay displays may count as monitors.

## License

[MIT](LICENSE)
