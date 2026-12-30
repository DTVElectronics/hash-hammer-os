# Monitor on HDMI

Plug a monitor or TV into the miner's HDMI port (micro HDMI on the Radxa Zero 3E): the
page `/tv` of the miner's own web page appears full screen. Nothing to set up. With a
USB mouse or keyboard a person can also open the whole dashboard there. Pull the cable
and the browser stops. The front panel is not touched by any of this.

## How it works

| Part | Does |
|---|---|
| `71-hash-hammer-tv.rules` (udev) | at every message about a screen: run the check |
| `hash-hammer-tv-check.service` | monitor connected: start the browser; none: stop it. Also at each start of the web page program |
| `hash-hammer-tv.service`, `hh-tv` | waits for the web page, looks whether `/tv` exists, starts cog |
| cog, WPE WebKit | the browser: draws with the GPU straight on the screen (DRM/KMS). No desktop |

Nothing asks in a loop; without a monitor no program of this runs.

- **After an update of the programs** the web page program restarts, and the browser
  with it: it shows the new page.
- **No `/tv` in the installed programs:** the web page answers 200 for unknown
  addresses too, so `hh-tv` looks for `<meta name="hh-page" content="tv">` in the page.
  Without it the service ends and HDMI stays dark.
- **Crash, or a page that does not load:** the browser starts again after 3 seconds,
  later up to 2 minutes.
- **Picture size:** what the monitor prefers, but at most 1920x1080 at 60 Hz.
- **Two ways to the screen:** cog can hand the pictures of the engine straight to the
  screen (`modeset`), or draw them once more with the GPU (`gles`). We need `gles`: the
  GPU writes compressed pictures (AFBC), and of the planes of the RK3566 only the
  Cluster plane shows those, not the one for the page. With `modeset` the monitor shows
  garbage. The emulator cannot show this fault, because no GPU draws there.

## Mouse and keyboard

Plug them in at any time. The pointer shows while the mouse moves and goes away 5 seconds
later. The page itself goes back to `/tv` when nobody touches anything for a while.

- The layout of the keyboard is US. The library below cog has no setting for it.
- While the browser runs, it alone gets the keys. The text console behind the front panel
  gets none, so Ctrl+Alt+Del does not restart the miner then.
- **Pairing** is the same as in any other browser: with the button on the miner. This
  browser has no rights of its own. What the page stores is in
  `/var/lib/private/hash-hammer-tv`, for this program and root only, and stays over a
  restart and a system update. To forget it: stop the service and delete that folder.
  Whoever stands at the monitor after pairing can change settings, as with a paired
  phone.
- Not possible here: choosing a file (restore a backup, update from a file), downloads,
  typing on a touch screen (there is no keyboard on the screen).

cog 0.18.5 could not do this on our board. Two patches in `recipes-browser/cog/files`:
the display driver of the RK3566 has no plane for a pointer, and cog then ignored the
mouse, and it crashed at every stop; and it had no way to stay on one site.

## It must never disturb mining

`CPUWeight=idle`: the browser gets processor time only when nobody else wants any. It
may use 800 MB of memory at most and is the first program to go when memory runs out.
Huge pages are off for it (`COG_NO_HUGE_PAGES`): that saved 160 MB in the emulator.
Its cache is in memory (48 MB at most); only what the page stores goes to the card.

Measured on a miner that was mining (2026-12-30, EDID override, no monitor); the hashrate did not change:

| Page | Processor, of one core | Memory |
|---|---|---|
| `/tv` | 4.5 % | 218 MB |
| the miner | 17.7 % | 266 MB |
| settings | 10.7 % | 253 MB |

The page was there 1 second after the start of the browser. The emulator needs far more,
because the processor draws there: up to 900 MB. Raise `MemoryMax` there for a test.

## Safety

The browser runs under a user of its own that exists only while it runs. It gets the
screen, the GPU, mouse and keyboard, and connections to this miner (127.0.0.1), nothing
else: no front panel, no network, no settings, logs or keys. It opens no address outside
of the miner's web page, no `file://`, no downloads, and has no developer tools.

WebKit has a sandbox of its own (bubblewrap) for each page. It is **off** and not in the
image: it protects a person's other pages and files from a hostile page. Here there is
one site, ours, and nothing else to reach; the limits above hold for all parts of the
browser. It would also need the right to make namespaces, which the service does
without. Turn it on before the browser ever shows a page from somewhere else.

## Security updates of WebKit

The engine is the part of the system with the most known security holes: there were 8
security notes in 2026, about one every 6 weeks, and fixes come only for the newest
stable series (2.54 now, a new one every half year). Nothing here updates it by itself:
**a miner gets a new WebKit only with a new system update file.** What makes that bearable
is the section above: a hole can only be used by what our own page shows. That includes
text from outside (pool messages, names of other miners).

To build a new version:

1. Look at <https://wpewebkit.org/release/> and <https://wpewebkit.org/security/>.
2. Put the version and its sha256 into
   `recipes-browser/wpewebkit/wpewebkit_%.bbappend`. For a new series (2.56) also move the
   `meta-webkit` pin in `layers/clone-all.sh`.
3. `./build.sh hash-hammer-update`, look at a monitor, give out the update.

Do this with every system release, and at least every three months.

**What will need work later:** cog and the libraries `libwpe` and `wpebackend-fdo` are
called legacy by their makers. They still get releases when needed, but new series of
WebKit draw on the screen by themselves. That way is already built into our engine
(`wpe-platform-drm`). It needs a small program of our own in place of cog, and a fix for
the pointer there, because it knows cursor planes only.

## Look for a fault

```bash
systemctl status hash-hammer-tv hash-hammer-tv-check
sudo journalctl -b -u hash-hammer-tv -u hash-hammer-tv-check
grep . /sys/class/drm/card*-*/status        # connected?
sudo systemctl stop hash-hammer-tv          # off until the next plug or restart
sudo systemctl mask --now hash-hammer-tv    # off for good; unmask brings it back
```

Pretend that the cable is pulled, and plugged in again:

```bash
echo off    | sudo tee /sys/class/drm/card*-HDMI-A-1/status
sudo udevadm trigger --action=change --subsystem-match=drm
echo detect | sudo tee /sys/class/drm/card*-HDMI-A-1/status
sudo udevadm trigger --action=change --subsystem-match=drm
```

## Test without a monitor

On a miner: write the EDID of any monitor (its 128 or 256 bytes) into
`/sys/kernel/debug/dri/<n>/HDMI-A-1/edid_override`, then `echo on` into the `status` file
above and send the message with `udevadm trigger`. The browser starts as if a monitor
were there. `/sys/kernel/debug/dri/<n>/state` shows the planes: the page, and the pointer
(64x64, AR24) while the mouse moves. Whether the picture is right can only be seen in the
buffer that is shown: look at the content, because a wrong format gives no error message.
Take both back afterwards (`echo reset` into `edid_override`, `echo detect` into `status`)
or restart.

In the emulator the pointer can be tested with `vkms` (`enable_overlay=1 enable_cursor=0`)
and `COG_PLATFORM_DRM_CURSOR=overlay` for the service.
