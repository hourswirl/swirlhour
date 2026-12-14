# Signed Android build (GitHub Actions)

Swirl Hour's release APK and AAB are built and signed by GitHub Actions, never
on a local machine. The workflow is `.github/workflows/android-release.yml`.

- **Runs on:** every push (any branch) and on demand (`workflow_dispatch`).
- **Toolchain:** Java 17 (Temurin), Flutter **3.47.9** stable, pinned to the
  version the game is tested with locally. Bump it on purpose only, together
  with the `android/` Gradle settings for that Flutter version.
- **Signing:** release mode only. The keystore is decoded from a GitHub Secret
  into `android/app/uniqueprint-upload.jks`, the workflow writes
  `android/key.properties`, and both are deleted in an `if: always()` step
  before the job ends. Secret values are passed through environment variables
  and are never printed.
- **Outputs (artifacts):** `swirl-hour-release-aab` (upload this to Play
  Console) and `swirl-hour-release-apk` (for testing on a phone).

`android/app/build.gradle.kts` reads `android/key.properties` when it exists
and signs the release build with it. Without that file (a plain local
checkout) a local `flutter run --release` falls back to debug keys; CI always
provides the real keystore.

## 1. Create the upload keystore (once, ever)

Do this **only if Swirl Hour has no upload keystore yet**. Google Play accepts
updates only when they are signed with the original upload key, so never
generate a second one after the first build has been uploaded.

Requirement: a JDK on your PATH (it provides `keytool`). Check with
`keytool -help`.

Windows (PowerShell):

```powershell
powershell -ExecutionPolicy Bypass -File scripts\generate_keystore.ps1
```

macOS / Linux / Git Bash:

```bash
bash scripts/generate_keystore.sh
```

The script asks only for the company details that go into the certificate
(publisher name, organisational unit, organisation, city, state, two-letter
country code), then a key alias (for example `uniqueprint-upload`), a
validity in days (10000 or more) and the two passwords. **It does not read
your username, machine name, IP address, location or any other system or
personal data, and it auto-fills nothing**; every certificate field comes
only from what you type.

It writes two files next to the script, both git-ignored:

- `scripts/uniqueprint-upload.jks`: the keystore;
- `scripts/uniqueprint-keystore-base64.txt`: the same keystore as one line
  of base64, for the GitHub Secret.

Store the `.jks` file and both passwords somewhere safe and offline (for
example a password manager plus an encrypted backup). If they are lost, the
game can no longer be updated under the same upload key without a key reset
through Play Console.

## 2. Add the GitHub Secrets

The workflow reads exactly these four repository secrets:

| Secret | Value |
|---|---|
| `UNIQUEPRINT_KEYSTORE_BASE64` | contents of `scripts/uniqueprint-keystore-base64.txt` |
| `UNIQUEPRINT_STORE_PASSWORD` | the keystore (store) password |
| `UNIQUEPRINT_KEY_ALIAS` | the key alias you chose |
| `UNIQUEPRINT_KEY_PASSWORD` | the key password |

Run these yourself from the project folder, with the GitHub CLI logged in to
the account that owns the game's repository. Replace `<owner>/<repo>` and the
`<...>` values; keep the real values out of any file and out of chat.

PowerShell:

```powershell
gh secret set UNIQUEPRINT_KEYSTORE_BASE64 -R <owner>/<repo> -b (Get-Content scripts\uniqueprint-keystore-base64.txt -Raw)
gh secret set UNIQUEPRINT_STORE_PASSWORD  -R <owner>/<repo> -b "<store password>"
gh secret set UNIQUEPRINT_KEY_ALIAS       -R <owner>/<repo> -b "<key alias>"
gh secret set UNIQUEPRINT_KEY_PASSWORD    -R <owner>/<repo> -b "<key password>"
```

Bash:

```bash
gh secret set UNIQUEPRINT_KEYSTORE_BASE64 -R <owner>/<repo> < scripts/uniqueprint-keystore-base64.txt
gh secret set UNIQUEPRINT_STORE_PASSWORD  -R <owner>/<repo> -b '<store password>'
gh secret set UNIQUEPRINT_KEY_ALIAS       -R <owner>/<repo> -b '<key alias>'
gh secret set UNIQUEPRINT_KEY_PASSWORD    -R <owner>/<repo> -b '<key password>'
```

Tip: running `gh secret set NAME -R <owner>/<repo>` with no `-b` prompts for
the value, so a password never lands in your shell history.

Check the names (values are never shown):

```bash
gh secret list -R <owner>/<repo>
```

Alternatively add them in the browser: repository **Settings → Secrets and
variables → Actions → New repository secret**.

## 3. Trigger a build

- **Push** any commit to any branch; the workflow starts automatically.
- **Manual run:** on GitHub open **Actions → Android Release Build → Run
  workflow**, or from the command line:

  ```bash
  gh workflow run android-release.yml -R <owner>/<repo>
  gh run watch -R <owner>/<repo>
  ```

When the run is green, download the artifacts from the run's summary page or
with:

```bash
gh run download -R <owner>/<repo> -n swirl-hour-release-aab
gh run download -R <owner>/<repo> -n swirl-hour-release-apk
```

If the run fails at "Decode keystore from secret" with "Missing secret", one
of the four secrets above is missing or misnamed.

## 4. Releasing an update

Raise `version:` in `pubspec.yaml` (for example `1.0.0+1` → `1.0.1+2`; the
number after `+` is the Play `versionCode` and must go up every upload). Keep
the same keystore and secrets, push, and upload the new AAB.

## Never commit

`*.jks`, `*.keystore`, `*base64*.txt`, `android/key.properties`,
`android/local.properties` and `store/`. The keystore and key.properties
patterns are in `.gitignore`; check `git status` before every commit anyway.
