# Deploying this fork to TestFlight

The **TestFlight** workflow archives the Apple TV app on a GitHub macOS runner, signs it with an App Store Connect
API key, and uploads it. It runs on every push to `main`, on the 1st of each month, and from
**Actions** > **TestFlight** > **Run workflow**.

| | |
|---|---|
| Bundle ID | `com.colemanoei.swiftfin` |
| Team | `R35MH2L54T` |
| Platform | tvOS |
| Runner | `xcode-27` image, Xcode 27.0 |

## One-time setup

1. **App record.** App Store Connect > **Apps** > **+** > **New App**: platform **tvOS**, bundle ID
   `com.colemanoei.swiftfin` (register it under Certificates, Identifiers & Profiles if it is not listed), a name no
   other App Store app uses, a language and a SKU.
2. **Testers.** In the app's **TestFlight** tab, make an internal testing group and add the people who should get
   builds. Internal testers must be users on the App Store Connect team.
3. **API key.** It needs **Admin** access. An existing team key can be reused.
4. **Secrets.**

   ```bash
   gh secret set ASC_KEY_ID -R ColemanO/Swiftfin
   ```

   ```bash
   gh secret set ASC_ISSUER_ID -R ColemanO/Swiftfin
   ```

   ```bash
   base64 < AuthKey_XXXXXXXXXX.p8 | tr -d '\n' | gh secret set ASC_KEY_P8_BASE64 -R ColemanO/Swiftfin
   ```

5. **Actions.** A new fork has workflows switched off: open the **Actions** tab and enable them. The monthly schedule
   has to be enabled there too, and GitHub switches schedules off after 60 days without a commit.

## Checking changes locally

This archives unsigned and uploads nothing:

```bash
ASC_LATEST_BUILD_NUMBER=0 scripts/testflight-upload.sh --archive-only
```

## When a run fails

Download the `xcodebuild-logs` artifact from the run (kept 7 days).

| Symptom | Fix |
|---|---|
| `Cloud signing permission error`, or `No profiles for ... were found` | The API key is not Admin. |
| `no app with bundle ID ... in App Store Connect` | Create the app record (step 1). |
| `... is not on this runner image` | Set `XCODE_APP` in the workflow to one of the printed Xcodes. |
| Upload rejected as a duplicate build | Wait until the last upload shows in TestFlight, then run again. |
| A certificate limit is reached | Delete old Development certificates in the developer portal. |

Anyone who can push a branch can change the workflow and run it with the secrets, so give write access only to people
you would trust with an Admin key.
