# Sleep Toggle

A tiny macOS menu bar app to switch between **sleep allowed** and **sleep blocked** (always on) with one click.

![Sleep Toggle menu in the macOS menu bar](docs/screenshot.png)

It runs `pmset -a disablesleep`, so it blocks sleep even when the lid is closed. One Swift file, no dependencies.

- Coffee cup icon: sleep blocked (`pmset -a disablesleep 1`).
- Bed icon: sleep allowed (`pmset -a disablesleep 0`).
- Hover over the icon to see the current mode.
- Click the icon and choose **Block sleep** or **Allow sleep**.
- **Allow sleep and quit** allows sleep before the app closes. If that fails, the app stays open.

The app reads the real setting every five seconds and when you open its menu, so changes made in Terminal show up too.
**Sleep allowed** means only that this setting allows sleep. Other apps can still prevent sleep.
Force Quit, a crash or a forced shutdown cannot run the quit action, so sleep can stay blocked. Check with `pmset -g | grep SleepDisabled`.

## Download

1. Download `Sleep-Toggle.zip` from the [latest release](https://github.com/tino-q/sleep-toggle/releases/latest) and unzip it.
2. Move **Sleep Toggle.app** to your Applications folder.
3. Open it. The app is not notarized by Apple, so macOS blocks it the first time:
   - Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to the Sleep Toggle message. Then open the app again.
   - Or run this once in Terminal: `xattr -dr com.apple.quarantine "/Applications/Sleep Toggle.app"`
4. The first time you switch the mode, the app asks for your administrator password once. It adds a rule in `/etc/sudoers.d/sleep-toggle` that lets your user run only `pmset -a disablesleep 0` and `pmset -a disablesleep 1` without a password.

Works on macOS 13 or later, on Apple Silicon and Intel Macs.

### Open at login

Add the app in **System Settings → General → Login Items**.

## Build from source

Requires Apple command line tools with Swift (`xcode-select --install`).

```sh
sh build.sh
open "Sleep Toggle.app"
```

`build.sh` creates a universal app in this folder, signed for local use.

### Manual setup (optional)

The app sets up the sudoers rule itself. To do it by hand instead:

```sh
sed "s/YOUR_USER/$(id -un)/" sleep-toggle.sudoers > /tmp/sleep-toggle.sudoers
sudo visudo -cf /tmp/sleep-toggle.sudoers &&
sudo install -m 0440 -o root -g wheel /tmp/sleep-toggle.sudoers /etc/sudoers.d/sleep-toggle
rm /tmp/sleep-toggle.sudoers
```

Any process that runs as your user can use this permission, but only for these two commands.

To open a source build at login with a LaunchAgent instead of Login Items:

```sh
sed "s#APP_PATH#$PWD/Sleep Toggle.app#" launchagent.plist.template > ~/Library/LaunchAgents/io.github.tino-q.sleep-toggle.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/io.github.tino-q.sleep-toggle.plist
```

## Uninstall

```sh
sudo rm /etc/sudoers.d/sleep-toggle
sudo pmset -a disablesleep 0
```

Then delete the app. If you used the LaunchAgent, also run `launchctl bootout gui/$(id -u)/io.github.tino-q.sleep-toggle` and delete `~/Library/LaunchAgents/io.github.tino-q.sleep-toggle.plist`.

## License

MIT. See [LICENSE](LICENSE).
