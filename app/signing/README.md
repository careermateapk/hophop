# Pilot signing key

`hophop-pilot.jks` signs the APKs built by GitHub Actions, so each new APK
installs as an update over the previous one. The password is in `password.txt`.

SHA-1 (needed for the Google login Android client):
`E8:5B:8E:5B:18:A4:39:E8:BD:DC:97:76:AA:27:CD:BE:92:7D:1C:9B`

This key is only for testing. Before publishing on the Play Store, create a new
upload key that is NOT stored in this repository and enrol in Play App Signing,
then add Play's app-signing SHA-1 to the Google login Android client too.
