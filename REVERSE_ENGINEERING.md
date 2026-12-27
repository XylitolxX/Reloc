# iOS 27.3.1 Location Pipeline Research

This worktree is for evidence-led compatibility research. Do not patch private system services or assume that an app-level retry can override locationd policy.

## Current hypothesis (not yet proven)

Reloc's iAP2/NMEA transport can be healthy while Core Location either:
1. accepts accessory provenance but emits a stale/dead-reckoned fix;
2. receives a fix but filters or delays it;
3. switches/fuses internal GNSS, Wi-Fi, and cellular inputs;
4. is not receiving the expected NMEA sentence set/timing.

Apple documents that Core Location can use GPS, Wi-Fi, Bluetooth, cellular, and other sensors, and that accessory-produced fixes are surfaced through `CLLocationSourceInformation.isProducedByAccessory`. Neither API documents the internal screening algorithm. Therefore `isProducedByAccessory == true` is provenance evidence, not proof that every new NMEA epoch was adopted.

## Research phases

### A. Preserve exact build identity

Record:
- iPhone product type (from Settings/device inventory, not guessed)
- iOS version and build number
- Reloc commit SHA and app version/build
- test start/end timestamps with timezone
- network state (Wi-Fi association, cellular state, VPN/Surge mode)
- whether Location Services or Airplane Mode changed

Do not compare runs unless these are recorded.

### B. Obtain matching firmware artifacts

Use the exact iOS 27.3.1 IPSW for the device product type. Do not substitute a nearby beta or a different iPhone model. Verify the IPSW manifest/build before extracting anything.

Install the research CLI:
```sh
brew install blacktop/tap/ipsw
ipsw version
ipsw download ipsw --help
```

After confirming the exact device identifier and IPSW availability:
```sh
ipsw download ipsw --device <PRODUCT_TYPE> --version 27.3.1
ipsw info <DOWNLOADED_IPSW>
ipsw extract --dyld <DOWNLOADED_IPSW>
```

Then inspect the extracted dyld cache:
```sh
ipsw dyld info <DYLD_SHARED_CACHE>
ipsw dyld extract <DYLD_SHARED_CACHE> locationd --objc -o extracted
ipsw dyld extract <DYLD_SHARED_CACHE> CoreLocation --objc -o extracted
```

The actual image names and extraction support vary by firmware. Use `ipsw dyld list` / `ipsw dyld --help` from the installed version if a name is not found. Preserve hashes and tool versions with all outputs.

### C. Runtime evidence from a reproducible test

A sysdiagnose is the primary evidence source for system-side behavior. Reproduce one controlled failure, note the exact local timestamp, and trigger sysdiagnose immediately afterward. On iPhone, Apple documents the button sequence as pressing and releasing both volume buttons plus the side button; wait for collection to finish, then export the sysdiagnose from Settings > Privacy & Security > Analytics & Improvements > Analytics Data to the Mac.

On the Mac, archive the original unmodified sysdiagnose and record its SHA-256 before extracting:
```sh
shasum -a 256 ~/Downloads/sysdiagnose_*.tar.gz
mkdir -p ~/Reloc-Research/sysdiagnose
tar -xzf <SYS DIAGNOSE ARCHIVE> -C ~/Reloc-Research/sysdiagnose
```

Search extracted logs for relevant process/subsystem names and test timestamp:
```sh
rg -n -i 'locationd|accessoryd|NMEA|CoreLocation|CLNmea|gpsd|iAP2|CarPlay|gs-loc' ~/Reloc-Research/sysdiagnose
```

Treat private log strings as observations, not stable API contracts. Redact personal coordinates, identifiers, Wi-Fi names, phone numbers, and account data before sharing.

### D. Binary analysis

Only analyze binaries from the exact matching IPSW and keep the original files untouched. Start with metadata, strings, ObjC metadata, symbols, imports, and call references before disassembly. Compare 27.3.1 with a known-good firmware only when both exact IPSWs are available. Record every symbol/string address with the binary UUID and firmware build; offsets are not portable across builds.

Do not infer a bypass from a symbol name. A useful finding must connect a call path or logged decision to the observed stale/frozen coordinate.

## Controlled experiment matrix

Run only one variable change per test:
1. Baseline: Wi-Fi + cellular on, Location Services on.
2. Wi-Fi off in Settings, cellular on, Location Services on.
3. Wi-Fi on, cellular off (if practical), Location Services on.
4. Same network state, stop/restart the accessory session only.
5. Repeat baseline after a clean reboot.

For every run, record NMEA sentence timestamps/checksums, iAP2 request/ACK timestamps, Core Location callback timestamps, coordinate delta, horizontal/vertical accuracy, source flags, and network path. Avoid changing Location Services and Airplane Mode together in the same experiment because that confounds the cause.

## Decision rule

- If NMEA epochs stop before Core Location changes: investigate accessory protocol/session.
- If NMEA continues and Core Location emits accessory=true but the coordinate/measurement timestamp freezes or accuracy inflates: investigate the system's accessory-to-location pipeline using sysdiagnose and matching binaries.
- If Core Location changes to accessory=false: investigate source handoff/fusion and device sensor/network inputs.
- If Core Location is correct but Maps/Siri is wrong: investigate the consuming app/service separately.

## Safety and scope

This repository change adds research procedure only. It does not claim to bypass Apple's private location screening, alter locationd, or guarantee remote-coordinate acceptance. Keep tests on devices and accounts you own or are authorized to analyze.
