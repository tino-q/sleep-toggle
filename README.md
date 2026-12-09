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

## Requirements

- macOS 13 or later.
- Apple command line tools with Swift (`xcode-select --install`).

## Install

1. Build the app:

   ```sh
   sh build.sh
   ```

   This creates `Sleep Toggle.app` in this folder, signed for local use.

2. Allow the two `pmset` commands without a password. `pmset` needs root, and the app uses `sudo -n`. The rule permits only these two exact commands for your user:

   ```sh
   sed "s/YOUR_USER/$(id -un)/" sleep-toggle.sudoers > /tmp/sleep-toggle.sudoers
   sudo visudo -cf /tmp/sleep-toggle.sudoers &&
   sudo install -m 0440 -o root -g wheel /tmp/sleep-toggle.sudoers /etc/sudoers.d/sleep-toggle
   rm /tmp/sleep-toggle.sudoers
   ```

   Any process that runs as your user can use this permission, but only for these two commands. To remove it, delete `/etc/sudoers.d/sleep-toggle`.

3. Open the app:

   ```sh
   open "Sleep Toggle.app"
   ```

4. Optional: open it at login:

   ```sh
   sed "s#APP_PATH#$PWD/Sleep Toggle.app#" launchagent.plist.template > ~/Library/LaunchAgents/io.github.tino-q.sleep-toggle.plist
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/io.github.tino-q.sleep-toggle.plist
   ```

   The agent only opens the app at login. It does not restart the app after you quit.

## Uninstall

```sh
launchctl bootout gui/$(id -u)/io.github.tino-q.sleep-toggle
rm ~/Library/LaunchAgents/io.github.tino-q.sleep-toggle.plist
sudo rm /etc/sudoers.d/sleep-toggle
sudo pmset -a disablesleep 0
```

Then delete this folder.

## License

MIT. See [LICENSE](LICENSE).
