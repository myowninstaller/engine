# Modifications

This repository is a modified copy of [bin456789/reinstall](https://github.com/bin456789/reinstall),
released under the GNU General Public License v3.0 (see [LICENSE](LICENSE)).
The original copyright stays with its authors.

## 2026-12-06

- Removed the GitHub Actions workflows in `.github/workflows`. They pin commits, run test
  installs and mirror files for the original project.
- `reinstall.sh`, `reinstall.bat`: helper files are fetched from this repository, pinned to one commit.
- `reinstall.sh`: curl checks TLS certificates. `--insecure` is kept only under Cygwin/MSYS on Windows.
- `reinstall.sh`: the Alpine kernel and initramfs are downloaded over HTTPS.
- `trans.sh`: the Intel network driver for 64-bit Windows 10/11 and Server 2016 to 2025 comes from a
  fixed Intel link (`Wired_driver_31.3_x64.zip`) and is checked by SHA-256, because Intel's download
  pages no longer work with the old lookup.

## 2026-12-23

- `reinstall.sh`: `--password-file` reads the password from a file, so it is not in the process list.
- `reinstall.sh`, `trans.sh`: `--report-config` posts progress to an address of your choice. The log page on
  port 80 is off while reports are on.
- `windows-report.bat`, `windows-report.ps1`: after Windows Setup, report that Windows is ready, download chosen
  files to the desktop and run the owner's own command.
