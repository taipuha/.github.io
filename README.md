# Screen Stream

Windows .NET 8 WinForms server streams JPEG frames over TCP port 5050 to the Android Compose client. Connect over one Wi-Fi network or directly through Android USB tethering (RNDIS): connect the cable, enable USB tethering on the phone, then use the RNDIS address shown by the Windows server. The server listens on all local interfaces. Frames use a four-byte big-endian length followed by JPEG bytes (maximum 8 MiB). The server captures displays with GDI and windows with `PrintWindow`; the Android client reconnects with exponential backoff.

This traffic is not encrypted. Use a trusted local connection. No router port forwarding is required.

Builds run in GitHub Actions (`.github/workflows/build.yml`). Use workflow dispatch to build both apps and publish the two-file GitHub Release. No wrapper or prebuilt binaries are committed.
