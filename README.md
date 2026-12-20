# apt

An apt repository for packages from fatlard1993's projects, kept on this repository's [packages](https://github.com/fatlard1993/apt/releases/tag/packages) release and signed with the key there.

On Debian, Ubuntu and their relatives:

```
sudo curl -fsSL --create-dirs -o /etc/apt/keyrings/fatlard1993.gpg https://github.com/fatlard1993/apt/releases/download/packages/fatlard1993.gpg
echo 'deb [signed-by=/etc/apt/keyrings/fatlard1993.gpg] https://github.com/fatlard1993/apt/releases/download/packages/ ./' | sudo tee /etc/apt/sources.list.d/fatlard1993.list
sudo apt update
```

Then install from it as from any other, for example `sudo apt install ender`, and `sudo apt upgrade` keeps it current.

The signing key's fingerprint is `DD21 F1BD F90E 7F70 9FB5 519C C33C 9B38 638A B5B4`.

## What it serves

The .deb files of the newest releases of each repository in [sources](sources), as [packages.txt](packages.txt) lists them. An hourly run of [update](.github/workflows/update.yml) adds new ones, rebuilds and signs the index, removes old ones, and installs every package from the published repository on Debian to check it.
