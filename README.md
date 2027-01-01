# BraveKitty

A brave cat takes over the city and the park: scare ducks, play with the dog, get petted,
collect fish and stay out of the way of cars and the cat catcher. 3D game for Android,
in German and English, made with [Godot 4.8](https://godotengine.org).

**Download:** the latest APK is on the [releases page](https://github.com/PT-WP/Brave-Kitty/releases).

## Run from source
Open the folder in Godot 4.8 and press F5.
Keys: WASD / arrows walk, Space jumps, E scratches, Q bites, T / G pee and poop, right mouse button looks around.

Visible texts are written in German in the code, the English ones are in `scripts/autoload/translations.gd`.

## Releases
Every push to `main` builds a signed APK and publishes it as a release (`.github/workflows/release.yml`).
The version comes from `config/version` in `project.godot`; if it was released before, the last number goes up by itself.

The workflow needs two repository secrets (Settings > Secrets and variables > Actions):

| Secret | Content |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the release keystore, `base64 -w0 release.keystore` (key alias `bravekitty`) |
| `ANDROID_KEYSTORE_PASSWORD` | its password |

Keep a backup of the keystore: updates only install over a version signed with the same key.

Developed by Paul Treubrodt.

## Licence
Code and own assets: [MIT](LICENSE). Third-party content is listed in [CREDITS.md](assets/models/CREDITS.md).
The company names and logos shown on two shops belong to their owners and are **not** covered by the MIT licence.
