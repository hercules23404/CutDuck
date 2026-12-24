# Security

## Reporting a problem

Please report it privately with
[Report a vulnerability](https://github.com/hercules23404/CutDuck/security/advisories/new),
not in a public issue. Only the latest version gets fixes.

## What CutDuck can and can't do

- It hears the sound of CapCut and of the music apps it lowers, only to measure and
  replay it. Sound stays in memory for a moment and is never saved.
- It has no networking code, collects nothing and has no third-party dependencies.
- It saves only its own settings, and your player's volume while the music is lowered.
- It runs as you, without administrator rights, and with Apple's hardened runtime.
- It isn't sandboxed, because it has to see which app a sound comes from.

## Checking a download

Releases are built by GitHub from the public code, not on anyone's own computer. With the
[GitHub CLI](https://cli.github.com) you can confirm that:

```bash
gh attestation verify CutDuck.zip --repo hercules23404/CutDuck
```
