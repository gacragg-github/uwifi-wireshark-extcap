# uwifi-wireshark-extcap

Wireshark extcap interfaces for USB Wi-Fi adapters on macOS and Windows, built on
[userspace-wifi](https://github.com/kismetwireless/userspace-wifi) (`uwifi`).
Each USB adapter that `uwifi` supports appears as its own capture interface in
Wireshark, with a per-adapter channel dropdown, so you can capture 802.11
monitor-mode traffic from the Wireshark start page without a terminal.

## What it does

- Lists every adapter shown by `uwifi list` as a separate Wireshark interface
  (for example `mt7921-0`, `mt7925-0`), labelled with its driver, USB ID and speed.
- Builds each adapter's channel dropdown from `uwifi info`, so an adapter only
  offers bands and widths it reports: 20MHz channels, 40/80/160MHz combinations,
  and hop presets across 2.4, 5 and 6GHz.
- Accepts any channel list in `uwifi` notation in a custom field.
- Has a reload button that re-reads an adapter's supported channels.
- Streams radiotap pcap data from `uwifi` into Wireshark. Select several
  adapters at once to capture on different channels in one session, and separate
  them with `frame.interface_name`.

## Requirements

- macOS and Wireshark 4.x. Developed on an Intel MacBook Pro (macOS 26,
  Wireshark 4.6) and also run on an Apple M2 MacBook (macOS 27.2). Linux has not
  been tested. For Windows, see [Windows](#windows); the steps below are for macOS.
- Python 3 (included with the macOS command line tools).
- `uwifi`, built and working (next section).
- A USB Wi-Fi adapter supported by `uwifi`. Tested through this extcap with
  mt7921u, mt7925u, mt76x2u and rtw8814au adapters. 160MHz capture was verified
  on 5GHz and 6GHz with an mt7925u (receive only).
- Root access may or may not be needed, depending on the machine. Step 1 shows how
  to check yours, and step 2 sets `USE_SUDO` to match.

## 1. Install uwifi

Source: https://github.com/kismetwireless/userspace-wifi
Project page: https://kismetwireless.net/userspace-wifi/

```bash
# dependencies (Homebrew)
brew install libusb pkg-config
brew install zstd xz          # optional: compressed firmware support

git clone https://github.com/kismetwireless/userspace-wifi.git
cd userspace-wifi
make
sudo make install
```

Check that it works before going further. Try without `sudo` first:

```bash
uwifi list                    # your adapters should appear
uwifi info -d 0               # bands, channels, widths
uwifi capture -d 0 -c 6 -w - 2>/dev/null | tshark -r - -c 10
```

If `tshark` prints 802.11 frames, you are ready, and you will not need `sudo`. If
`info` or `capture` fails with a USB access or permission error, run them again
with `sudo` in front. If that works, your machine needs root, so follow the
sudoers steps in section 2. In a zsh window opened before the install, run
`rehash` so the shell finds the new command.

The examples below are written without `sudo`. If your machine needs root, add
`sudo` in front of each one.

## 2. Install the extcap

Ask Wireshark where its personal extcap folder is. It varies between installs.

```bash
tshark -G folders | grep -i extcap
```

Use the "Personal Extcap path" line, then:

```bash
git clone https://github.com/gacragg-github/uwifi-wireshark-extcap.git
cd uwifi-wireshark-extcap

mkdir -p "<personal extcap path>"
cp uwifi_extcap "<personal extcap path>/"
chmod +x "<personal extcap path>/uwifi_extcap"
python3 -m py_compile "<personal extcap path>/uwifi_extcap" && echo "syntax ok"
```

If `command -v uwifi` is not `/usr/local/bin/uwifi`, change the `UWIFI` line near
the top of the installed `uwifi_extcap` to match.

To set a regulatory country, change the `COUNTRY` line near the top (for example
`COUNTRY = "DE"`). The extcap passes it to `uwifi info` and `uwifi capture` as
`-C`; set it to `""` to pass none. Some drivers depend on it: rtw89 adapters
(RTL8912AU/RTL8922AU, with a `uwifi` build that includes rtw89) disable every 6GHz
channel until a country is set. It is a setting in the script rather than a field
in the capture dialog because the channel list is built when you press reload, and
Wireshark does not pass other dialog values then. After changing it, press the
reload button (or run `uwifi_extcap --refresh`) so the channel list is rebuilt.

**If `uwifi` worked without `sudo` in step 1**, nothing more is needed here. The
script runs `uwifi` without `sudo` by default (`USE_SUDO = False`). Skip the
sudoers rule below and go on to building the channel cache.

**If `uwifi` needs root**, set `USE_SUDO = True` near the top of the installed
`uwifi_extcap` and install a sudoers rule, so
the extcap can run `uwifi` as root without a password prompt. Read the Security
section first. The rule is one line (also in `sudoers.example`), with your
username and the path from `command -v uwifi`:

```
yourusername ALL=(root) NOPASSWD: /usr/local/bin/uwifi
```

Build it, check the syntax with `visudo -c`, then install it:

```bash
echo "$(whoami) ALL=(root) NOPASSWD: $(command -v uwifi)" > /tmp/uwifi.sudoers
cat /tmp/uwifi.sudoers
sudo visudo -cf /tmp/uwifi.sudoers
sudo install -m 440 -o root -g wheel /tmp/uwifi.sudoers /etc/sudoers.d/uwifi
```

Or edit it in place with `sudo visudo -f /etc/sudoers.d/uwifi`, which checks the
syntax when you save.

Confirm it works without a password (`sudo -k` clears any cached credentials, and
`-n` makes `sudo` fail instead of prompting):

```bash
sudo -k
sudo -n uwifi list
```

On managed Macs, a privilege-management tool (for example BeyondTrust/Avecto) can
add its own password prompt to `sudo` and ignore `NOPASSWD`, so this test still
asks for a password. The sudoers rule cannot work around that. If `uwifi` works
without `sudo` on that machine, keep `USE_SUDO = False`. If it does not, ask the
machine's administrators for an exception for `uwifi`.

Build the channel cache once, then refresh Wireshark:

```bash
"<personal extcap path>/uwifi_extcap" --refresh
```

In Wireshark choose **Capture → Refresh Interfaces**. On a Mac laptop, F5 is Fn+F5.

## 3. Use it

1. Open Wireshark. Your adapters appear on the capture start page as
   "uwifi <name> (<driver> <usb id>, <speed>)".
2. Click the gear icon next to an adapter. Pick a channel from the dropdown, or
   type a channel list in the custom field (it overrides the dropdown).

   <img src="docs/images/extcap-config.png" alt="Wireshark capture options for a uwifi adapter: channel dropdown with reload button, custom channels field, and the uwifi interfaces listed below" width="600">

   The dropdown lists only the bands and widths the adapter reports:

   <img src="docs/images/extcap-dropdown.png" alt="The channel dropdown opened on an mt7925u, showing 6GHz 20, 80 and 160MHz channel entries" width="600">

3. Start the capture. To use several adapters, select them together
   (Cmd-click) and put each on a different channel.
4. The reload button next to the channel list re-reads that adapter's supported
   channels. Use it when no capture is running on the adapter.

The dropdown's 160MHz entries are labelled by block, for example
"5GHz ch 36  160MHz (VHT160, 36-64)", and use the first channel of the block as
the primary. To keep your AP's own channel as the primary, use the custom field
(for example `44VHT160` or `6g:101HE160`).

Useful display filters:

```
frame.interface_name == "mt7925-0"
wlan.fc.type_subtype != 0x08          # hide beacons
wlan.addr == aa:bb:cc:dd:ee:ff        # follow one device
```

## 4. Examples

### List adapters

`uwifi list` works without `sudo`. The index is what `-d` takes, and the interface
name (for example `mt7925-0`) is what appears in Wireshark.

```
$ uwifi list
index interface    driver     usb id     usb path     speed
0     mt7921-0     mt7921u    0e8d:7961  0-4.3.1.3    5Gbps
1     mt7925-0     mt7925u    0846:9072  0-4.3.2      5Gbps
2     mt7921-1     mt7921u    0e8d:7961  0-4.3.4      5Gbps
3     mt7921-2     mt7921u    0e8d:7961  0-4.4        5Gbps
4     rtw8814a-0   rtw8814au  0bda:8813  20-4.3.2.1.1.4 480Mbps
```

Indexes can change when adapters are replugged. The extcap looks adapters up by
interface name each time you capture.

### Show what an adapter supports

`uwifi info` loads firmware, and on some machines needs `sudo` (see
[step 1](#1-install-uwifi)). The `Widths:` lines are what the
extcap uses to build each adapter's dropdown, so an adapter without `160MHz`
there gets no 160MHz entries. The MAC address below is masked.

<details>
<summary><code>uwifi info -d 1</code> (mt7925u)</summary>

```
$ uwifi info -d 1
Opening adapter 1 and loading firmware...
Adapter:   Wireless_Device (0846:9072) on USB 0-4.3.2 at 5Gbps, driver mt7925u
MAC:       00:11:22:33:44:55
Firmware:  ____000000-20260813113118
Antennas:  tx 0x3 rx 0x3

2.4GHz band: 14 channels (14 enabled)
  Channels:
      1      2      3      4      5      6      7      8      9     10     11     12
     13     14
  Legacy rates: 1 2 5.5 11 6 9 12 18 24 36 48 54 Mbps
  HT:        2 streams, MCS 0-15, 40MHz, SGI40, LDPC, RX STBC
  HE:        2 streams, MCS 0-11
  Widths:    20MHz 40MHz

5GHz band: 28 channels (28 enabled)
  Channels:
     36     40     44     48     52     56     60     64    100    104    108    112
    116    120    124    128    132    136    140    144    149    153    157    161
    165    169    173    177
  Legacy rates: 6 9 12 18 24 36 48 54 Mbps
  HT:        2 streams, MCS 0-15, 40MHz, SGI40, LDPC, RX STBC
  VHT:       2 streams, MCS 0-9, 160MHz, SGI80, LDPC
  HE:        2 streams, MCS 0-11
  Widths:    20MHz 40MHz 80MHz 160MHz

6GHz band: 59 channels (59 enabled)
  Channels:
      1      5      9     13     17     21     25     29     33     37     41     45
     49     53     57     61     65     69     73     77     81     85     89     93
     97    101    105    109    113    117    121    125    129    133    137    141
    145    149    153    157    161    165    169    173    177    181    185    189
    193    197    201    205    209    213    217    221    225    229    233
  Legacy rates: 6 9 12 18 24 36 48 54 Mbps
  HE:        2 streams, MCS 0-11
  Widths:    20MHz 40MHz 80MHz 160MHz
```

</details>

To see only the widths on every adapter:

```bash
for i in 0 1 2 3 4; do echo "== $i"; uwifi info -d $i | grep -E 'GHz band|Widths'; done
```

### Capture to the screen with tshark (no Wireshark GUI)

`uwifi capture -w -` writes a radiotap pcap stream to stdout. Its status text goes
to stderr, so discard stderr when piping.

```bash
uwifi capture -d 1 -c 6g:101HE160 -w - 2>/dev/null | tshark -r - -c 10
```

Illustrative output (yours will differ):

```
    1   0.000000  aa:bb:cc:dd:ee:01 → Broadcast    802.11  408 Beacon frame, SN=3486, FN=0, Flags=........, BI=100, SSID="ExampleNet"
    2   0.000301  aa:bb:cc:dd:ee:01 → Broadcast    802.11  402 Beacon frame, SN=3487, FN=0, Flags=........, BI=100, SSID="ExampleNet"
    3   0.037213  11:22:33:44:55:66 → aa:bb:cc:dd:ee:01  802.11  60 Request-to-send, Flags=........C
    4   0.037400  11:22:33:44:55:66 → aa:bb:cc:dd:ee:01  802.11  56 Clear-to-send, Flags=........C
```

Other useful forms:

```bash
# stop after 20 seconds and save a file
uwifi capture -d 1 -c 44VHT160 -w /tmp/ch44.pcap -T 20

# frame-type breakdown of a capture
tshark -r /tmp/ch44.pcap -T fields -e wlan.fc.type_subtype 2>/dev/null | sort | uniq -c | sort -rn
```

macOS's built-in `tcpdump` could not read this stream in testing ("unknown file
format"), while tshark could, so use tshark or Wireshark to read it.

### Choose a channel and width

The number is the primary channel and the suffix sets the width. 6GHz specs need
the `6g:` prefix. A checkmark means the spec was run on real hardware while writing
this README (the 160MHz ones on an mt7925u). The others follow the syntax in
`uwifi capture --help` and the `uwifi` source, but were not individually run.

| Band | Width | `-c` spec | Run |
|------|-------|-----------|-----|
| 2.4GHz | 20MHz | `6` | ✓ |
| 2.4GHz | 40MHz | `1HT40+` or `11HT40-` | |
| 5GHz | 20MHz | `44` | ✓ |
| 5GHz | 40MHz | `36HT40+` | |
| 5GHz | 80MHz | `44VHT80` | ✓ |
| 5GHz | 160MHz | `44VHT160` | ✓ |
| 6GHz | 20MHz | `6g:101` | ✓ |
| 6GHz | 80MHz | `6g:101HE80` | ✓ |
| 6GHz | 160MHz | `6g:101HE160` (primary 101) | ✓ |
| 6GHz | 160MHz | `6g:97HE160` (primary 97) | ✓ |

For example:

```bash
uwifi capture -d 1 -c 6       -w - 2>/dev/null | tshark -r - -c 5   # 2.4GHz ch 6
uwifi capture -d 1 -c 44VHT80  -w - 2>/dev/null | tshark -r - -c 5   # 5GHz 80MHz
uwifi capture -d 1 -c 6g:101HE160 -w - 2>/dev/null | tshark -r - -c 5   # 6GHz 160MHz
```

### Hop across channels

```bash
# a list of channels
uwifi capture -d 0 -c 1,6,11,36VHT80 -T 60 -w /tmp/hop.pcap

# every channel in selected bands at selected widths, 250 ms per channel
uwifi capture -d 1 -b 2,5 -W 20,40,80 -t 250 -T 60 -w /tmp/hop.pcap

# 6GHz at 160MHz only (hopping with 160MHz is untested)
uwifi capture -d 1 -b 6 -W 160 -T 60 -w /tmp/hop160.pcap
```

### Use the extcap from the command line

Check that Wireshark sees the interfaces:

```bash
tshark -D | grep -i uwifi
```

Run the script the way Wireshark does, to see its output:

```bash
"<personal extcap path>/uwifi_extcap" --extcap-interfaces
"<personal extcap path>/uwifi_extcap" --extcap-config --extcap-interface mt7925-0
```

You can also drive a capture by hand through a named pipe. With `USE_SUDO = True`,
the sudoers rule must be installed first. This method was not run while writing this README.

```bash
mkfifo /tmp/uwifi.fifo
tshark -r /tmp/uwifi.fifo -c 10 &
"<personal extcap path>/uwifi_extcap" --capture --extcap-interface mt7925-0 \
    --fifo /tmp/uwifi.fifo --preset 6g:101HE160
```

### Use the extcap in Wireshark

1. Capture → Refresh Interfaces (Fn+F5 on a Mac laptop).
2. Click the gear next to `uwifi mt7925-0 (...)`.
3. Pick "6GHz ch 97  160MHz (HE160, 97-125)" from the dropdown, or type
   `6g:101HE160` in the custom field to keep channel 101 as the primary.
4. Start. To capture on two adapters at once, select both and give each a different
   channel, then filter with `frame.interface_name == "mt7925-0"`.

## Windows

This section is complete on its own: follow it instead of steps 1 and 2 above. Tested on
two Windows 11 PCs with Wireshark 4.6 and three adapters: mt7921u (ALFA AWUS036AXML),
mt7925u and mt76x2u. Capture on 2.4, 5 and 6GHz up to 80MHz, all three adapters at once,
Start/Stop in Wireshark, and repeated captures without replugging. Realtek adapters have not
been tried on Windows yet.

The same `uwifi_extcap` script is used. `uwifi_extcap.bat` starts it, because Wireshark on
Windows runs only `.exe` and `.bat` extcaps.

### W0. Requirements

- Windows 10 or 11, 64-bit.
- [Wireshark](https://www.wireshark.org/download.html) 4.x.
- [Python 3](https://www.python.org/downloads/windows/). In the installer, tick
  **Add python.exe to PATH**. Check in a new PowerShell window: `py -3 --version` or
  `python --version`. (A `python` that opens the Microsoft Store is Windows' placeholder,
  not Python.)
- Administrator rights once, for the two driver installs in W2.
- A USB Wi-Fi adapter supported by `uwifi`.

Run every command below in **PowerShell** unless it says otherwise.

### W1. Get uwifi

Either use a prebuilt bundle or build it. Both end with this layout:

```
%LOCALAPPDATA%\Programs\uwifi\
    uwifi.exe
    msys-2.0.dll  msys-gcc_s-seh-1.dll  cygusb-1.0.dll
    firmware\
```

**Prebuilt.** Download the ZIP from the
[userspace-wifi releases page](https://github.com/gacragg-github/userspace-wifi/releases/latest)
(its top folder is `uwifi`) and extract it. In PowerShell:

```powershell
$zip = "$HOME\Downloads\uwifi-windows-x64-windows-v1.0.zip"
Invoke-WebRequest https://github.com/gacragg-github/userspace-wifi/releases/download/windows-v1.0/uwifi-windows-x64-windows-v1.0.zip -OutFile $zip
Expand-Archive $zip "$env:LOCALAPPDATA\Programs" -Force
Get-ChildItem "$env:LOCALAPPDATA\Programs\uwifi" -Recurse | Unblock-File
Get-ChildItem "$env:LOCALAPPDATA\Programs\uwifi"
```

**Build.** Follow steps 1 to 4 of the Windows section of the
[userspace-wifi fork README](https://github.com/gacragg-github/userspace-wifi#windows)
(install MSYS2, build libusb, build uwifi, install). Step 4 copies everything to the
location above.

### W2. Drivers (administrator, once per adapter model)

1. **WinUSB.** Plug in the adapter. Download [Zadig](https://zadig.akeo.ie) and run it
   (it asks for administrator rights). Tick **Options > List All Devices** and pick the
   adapter in the dropdown. The **USB ID** boxes under it must show the adapter's vendor
   and product ID (W3's `uwifi.exe list` prints it, for example `0e8d:7961`). A combined
   Wi-Fi + Bluetooth adapter shows a third box, the interface number: pick the Wi-Fi
   interface. For the AWUS036AXML that is `0E8D 7961 03`; `00` is Bluetooth, leave it.
   Choose **WinUSB** to the right of the arrow and click **Replace Driver**.
   Programs that used the old driver (CommView, for example) no longer see that adapter.
   To undo it, uninstall the device in Device Manager (tick "delete the driver" if offered)
   and replug.
2. **UsbDk.** Download `UsbDk_1.0.22_x64.msi` from
   <https://github.com/daynix/UsbDk/releases> and run it. USB devices (keyboard, mouse,
   network adapters) may disconnect for a moment; reboot if it asks. Without UsbDk an
   MT7921/MT7925 adapter captures only once per plug-in.
3. **Unplug the adapter and plug it back in.**

### W3. Check uwifi

Use PowerShell or cmd, not Git Bash or an MSYS2 shell. Those carry their own copy of the
MSYS runtime, which conflicts with `uwifi.exe`'s: it then exits silently, and environment
variables such as `UWIFI_USB_DEBUG` don't reach it.

```powershell
$uwifi = "$env:LOCALAPPDATA\Programs\uwifi"
$env:UWIFI_USB_DEBUG = 1
& "$uwifi\uwifi.exe" list
& "$uwifi\uwifi.exe" -F "$uwifi\firmware" -C US info -d 0
& "$uwifi\uwifi.exe" -F "$uwifi\firmware" -C US capture -d 0 -c 6 -T 10 -w "$env:TEMP\t1.pcap"
& "$uwifi\uwifi.exe" -F "$uwifi\firmware" -C US capture -d 0 -c 6 -T 10 -w "$env:TEMP\t2.pcap"
```

- `list` prints `usb: Windows backend UsbDk` and your adapter. `WinUSB` there means UsbDk
  isn't in use.
- `info` loads the firmware and lists bands, channels and widths. `-F` is optional:
  uwifi also looks in the `firmware` folder beside `uwifi.exe`.
- Each capture ends by itself after 10 seconds with a `total: N frames` line. The second
  shows that the adapter reopens without a replug.
- Replace `US` with your country code. Some drivers (rtw89) leave 6GHz off without one.
- With several adapters, pass `-d` the adapter's USB path from `list` (for example
  `-d 35-1`) or its interface name (`-d mt7925-0`), not the index. When one adapter is
  released, Windows re-enumerates it, and for a moment the indexes of the others shift.
  The extcap does this itself.

Stop a capture with `-T` or Ctrl+C, not by killing `uwifi.exe`: that skips the adapter's
shutdown, and the next open may fail once.

### W4. Install the extcap

Find the personal extcap folder (usually `%APPDATA%\Wireshark\extcap`):

```powershell
& "$env:ProgramFiles\Wireshark\tshark.exe" -G folders | Select-String extcap
```

Download this repository and copy the two files there (change `$ext` if
your personal extcap path differs):

```powershell
$zip = "$env:TEMP\uwifi-extcap.zip"
Invoke-WebRequest https://github.com/gacragg-github/uwifi-wireshark-extcap/archive/refs/heads/main.zip -OutFile $zip
Expand-Archive $zip "$env:TEMP\uwifi-extcap" -Force
$src = "$env:TEMP\uwifi-extcap\uwifi-wireshark-extcap-main"
$ext = "$env:APPDATA\Wireshark\extcap"
New-Item -ItemType Directory -Force $ext | Out-Null
Copy-Item "$src\uwifi_extcap", "$src\uwifi_extcap.bat" $ext -Force
Get-ChildItem $ext\uwifi_extcap* | Unblock-File
```

The script finds `uwifi.exe` and its firmware in `%LOCALAPPDATA%\Programs\uwifi`. To use
another location, or a country other than `US`, edit `UWIFI` or `COUNTRY` near the top of
`$ext\uwifi_extcap`. `USE_SUDO` is ignored on Windows.

Check it, then build the channel cache:

```powershell
& "$ext\uwifi_extcap.bat" --extcap-interfaces
& "$ext\uwifi_extcap.bat" --refresh
```

The first prints an `interface {value=mt7921-0}...` line per adapter. The second prints
the channel count per band.

### W5. Use it

Start Wireshark, or choose **Capture > Refresh Interfaces** if it is already open. Each
adapter appears as "uwifi <name> (<driver> <usb id>, <speed>)". Continue with
[3. Use it](#3-use-it).

For 40/80/160MHz, prefer the **Custom channels** field with the AP's own primary channel
(for example `6g:5HE80` or `44VHT80`); see Limitations.

From tshark, the dialog options are preferences named after the interface, with `-`
replaced by `_`:

```powershell
& "$env:ProgramFiles\Wireshark\tshark.exe" -i mt7921-0 -o "extcap.mt7921_0.custom:6g:5HE80" -a duration:20 -w "$env:TEMP\6g.pcapng"
```

On Windows the extcap relays `uwifi`'s pcap output into Wireshark's pipe. When a capture
stops, `uwifi` sees its output close and shuts the adapter down, so the next capture
starts cleanly.

### W6. Windows troubleshooting

The extcap log is `%LOCALAPPDATA%\uwifi_extcap\uwifi_extcap.log`. It holds each capture's
`uwifi` command line and `uwifi`'s output.

| Symptom | Cause and fix |
|---|---|
| No uwifi interface in Wireshark | Run `& "$ext\uwifi_extcap.bat" --extcap-interfaces`. An error about Python means Python isn't on the PATH (W0). No `interface` lines means `uwifi.exe` wasn't found (check `UWIFI`) or lists no adapter (W3). Then Capture > Refresh Interfaces. |
| Channel list shows only "2.4GHz ch 6" and "Hop 2.4+5GHz" | The channel cache is empty. Run `--refresh` (W4) or press the reload button in the dialog. |
| `probe failed: -2` | The Wi-Fi interface isn't bound to WinUSB. Redo the Zadig step on the right interface. |
| `usb: Windows backend WinUSB` | UsbDk isn't installed or didn't load. Install it, reboot, replug. |
| `probe failed: -5`, `timed out`, or `could not reclaim interface ... Access denied` | A previous session didn't shut the adapter down. Try again once; if it persists, replug. If it happens every second time, UsbDk isn't in use. |
| `uwifi.exe` prints nothing and exits | Started from Git Bash or an MSYS2 shell. Use PowerShell or cmd. |
| `failed to load firmware` or `firmware ... not found` | `-F` doesn't point at `%LOCALAPPDATA%\Programs\uwifi\firmware`. If you built uwifi, check for firmware files of only a few bytes: those are unresolved symlinks (redo step 4 of the uwifi build). |

More `uwifi`-side items are in the
[userspace-wifi fork's Windows troubleshooting table](https://github.com/gacragg-github/userspace-wifi#troubleshooting).

## Files and commands

| Item | Purpose |
|------|---------|
| `uwifi_extcap --refresh` | Rebuild the channel cache for all adapters from a terminal (`uwifi_extcap.bat --refresh` on Windows) |
| `~/.cache/uwifi_extcap.json` | Cached adapter and channel data (`%LOCALAPPDATA%\uwifi_extcap\cache.json` on Windows) |
| `/tmp/uwifi_extcap.log` | Errors from `uwifi`, written during captures and refreshes (`%LOCALAPPDATA%\uwifi_extcap\uwifi_extcap.log` on Windows) |

`uwifi` prints a per-channel statistics table (frames, bad FCS, legacy/HT/VHT/HE
counts) to stderr. The extcap saves it in the log.

## Troubleshooting

- **Interfaces do not appear.** Run `uwifi_extcap --extcap-interfaces` and
  `tshark -D`. A Python traceback means the script is broken. Mixed tabs and spaces
  after editing are a common cause, and `python3 -m py_compile` catches them. Confirm
  the script is in the folder reported by `tshark -G folders`.
- **Fewer adapters than expected.** Compare with `uwifi list`. An adapter held by
  another process (a running Kismet, for example) or a USB hub problem can hide it.
- **Dropdown shows only a few channels.** Run `uwifi_extcap --refresh` or press the
  reload button. With `USE_SUDO = True`, both need the sudoers rule. With
  `USE_SUDO = False`, check that `uwifi info -d N` works without `sudo`.
- **No 6GHz entries.** Check `uwifi -C US info -d N | grep 6GHz` (with your
  country). If 6GHz channels are enabled there but not without `-C`, set `COUNTRY`
  in the script and reload.
- **No 160MHz entries.** The adapter does not report `160MHz`. Check with
  `uwifi info -d N | grep Widths`, then reload.
- **A capture starts but shows no packets.** Read `/tmp/uwifi_extcap.log`. Typical
  causes are a sudoers path that does not match `command -v uwifi`, an adapter held
  by another process, or a replugged device.
- **Reload fails during a capture.** `uwifi info` cannot open an adapter that is in
  use. Stop the capture on it first.
- **Adapter names change.** `mt7921-0`, `-1` and `-2` come from enumeration order and
  can shift when devices are replugged. Captures look the adapter up by name each time.
- **Lua errors on startup.** These come from plugins in your personal Wireshark
  plugins folder and are unrelated to this extcap.

## Security

With `USE_SUDO = True`, this tool runs `uwifi` as root through `sudo`, so
Wireshark can start captures without a password prompt. Read this before
installing the sudoers rule. With `USE_SUDO = False` (the default), nothing runs
as root and the rule is not needed. Keep that setting whenever `uwifi` works
without `sudo`.

**What the rule allows.** `NOPASSWD` for `uwifi` lets any process running as your
user run `uwifi` as root with any arguments. `uwifi capture -w <path>` writes files,
and options such as `-F` change which firmware directory root loads from. A
compromised account, or any program you run, could use the rule for root-level file
writes. Treat the rule as giving that user root.

**Protect the binary.** A passwordless rule on a binary that your user can replace is
a direct privilege escalation. On Intel Macs with Homebrew, `/usr/local/bin` is often
owned by your user. Check:

```bash
ls -ld /usr/local/bin
ls -l "$(command -v uwifi)"
```

If the directory is user-writable, install `uwifi` under a root-owned path (every
directory in the path owned by root and not writable by others) and point the
sudoers rule at that copy.

**Reduce the exposure.**

- A small root-owned wrapper that accepts only the arguments this extcap needs, and
  is the only thing allowed in sudoers, would be safer. This repository does not
  ship one yet.
- Do not rely on wildcard argument patterns in sudoers to restrict what `uwifi` can
  do. They match more than they appear to.
- Install the rule only on machines you control, and remove it when done:
  `sudo rm /etc/sudoers.d/uwifi`.
- The log in `/tmp` is readable by other local users.

**Use it lawfully.** Monitor-mode capture can collect other people's traffic and
metadata. Capture only where you are authorized to, and follow local regulations.
`uwifi inject` transmits frames and is not used by this extcap.

## Limitations

- 320MHz entries are untested. `uwifi` parses `EHT320`, but none of the tested
  adapters report 320MHz.
- The dropdown offers 40MHz only on 2.4GHz and 5GHz. 6GHz 40MHz is not generated;
  use the custom field if your adapter and `uwifi` support it.
- Hop mode with 160MHz in the width list is untested.
- 5GHz 40/80/160MHz and 6GHz 80/160MHz blocks come from standard channel plans and the
  channels the adapter reports, not from per-chip probing. `uwifi info -p` probes what
  actually tunes.
- 160MHz was verified only on the mt7925u, and only for receive.
- Comparisons between adapters and widths so far used sequential captures, not
  simultaneous ones.
- Wide dropdown entries use the first channel of the block as the primary. A receiver
  tuned that way can miss the legacy frames (beacons) an AP sends on another primary
  channel in the block. In one Windows test, `6g:1HE80` caught 3 frames where `6g:5HE80`,
  the AP's primary, caught 142 beacons. Use the custom field with the AP's primary.
- Windows was tested with mt7921u, mt7925u and mt76x2u adapters and Wireshark 4.6 only.

## Disclaimer

This software is provided as is, without warranty of any kind. Use it at your own
risk. The authors are not responsible for any damage, data loss, or legal issue
arising from its use, including running `uwifi` with root privileges and capturing
network traffic. You are responsible for making sure your use is authorized and lawful.

## Credits

Built on userspace-wifi from the Kismet project. This repository contains no
userspace-wifi code.

## License

Licensed under the GNU General Public License, version 2 or (at your option) any
later version (GPL-2.0-or-later), the same license family as Kismet. See
[LICENSE](LICENSE).