# The fork

This repository is Marlon154's fork of [go-vikunja/app](https://github.com/go-vikunja/app), for a server that runs the `prod` branch of [Marlon154/vikunja](https://github.com/Marlon154/vikunja). Everything outside `docs/fork/` and `branding/fork/` is upstream's documentation and describes upstream's app and releases.

## Branches

| Branch | Holds |
|---|---|
| `main` | Exactly upstream's `main`, always. No commit of the fork, only fast-forwards |
| `prod` | What runs on the phone: `main` plus the fork's changes. Every push builds a signed APK |
| `feature/…`, `fix/…` for the fork | Start from `prod`, go into `prod` |
| `fix/…` meant for upstream | Start from `main`, so they carry nothing of the fork; then also go into `prod` |

### Bringing upstream's changes in

```bash
git fetch upstream main
git switch main && git merge --ff-only FETCH_HEAD && git push origin main
git switch prod && git merge main        # then the checks below, then push
```

- `--ff-only` fails when `main` has a commit of its own. Move that commit to `prod`; never force-push.
- `app/test/app/app_identity_test.dart` fails when a merge brings the official app's sign-in scheme back in.
- Never push upstream's tags, and never create a `v*` tag here: they start upstream's release and contract workflows. A tag of the fork is called `prod-…`.

Checks before a push to `prod`: `tool/ci/checks.sh`, and the tests of what changed. The workflow runs the rest.

## The build

`.github/workflows/fork-apk.yaml` runs on every push to `prod`: upstream's whole CI, an unsigned APK, and then, only when the tests pass, a job that signs it. The APK is at the bottom of the run's page (Actions → Fork APK), kept for 90 days, not zipped, for 64-bit ARM phones.

- **No collision with upstream's releases.** `release.yaml` starts from `v*` tags only, and its jobs run only in go-vikunja/app. The fork has its own workflow, its own application ID and its own key, and publishes nothing to a store or to dl.vikunja.io.
- **The version code is the workflow's run number.** Renaming the workflow file restarts it at 1, and Android refuses an update with a lower number.
- **The key meets no build code.** Flutter, the plugins and their build hooks run in the job `build`, which gets no secret; the job `sign` runs only Android's signing tool. Upstream splits its release the same way.
- No crash reports: the build has no Sentry DSN, so the app doesn't offer them.
- The repository is public, so anyone signed in to GitHub can download the APKs.

### The signing key

Android installs an update only when the same key signed it. A lost key means uninstalling the app, which drops changes that were not sent yet, so keep a copy of the key and its password outside GitHub. Create it on your own computer:

```bash
keytool -genkeypair -keystore fork.jks -alias fork -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Tasks"
base64 < fork.jks | tr -d '\n'
```

Then under Settings → Secrets and variables → Actions, two repository secrets:

- `FORK_KEYSTORE_BASE64`: what the second command prints
- `FORK_KEY_PROPERTIES`: three lines, with the same password twice

  ```properties
  storePassword=…
  keyAlias=fork
  keyPassword=…
  ```

  A backslash in the password has to be written twice.

Until both exist, the job `sign` fails and says so; the other jobs still show whether the commit is good.

## What differs from upstream

| What | Where | Why |
|---|---|---|
| Application ID `io.github.marlon154.tasks` | `app/android/app/build.gradle.kts` | Installs beside the official app. The namespace, the Kotlin packages and the channel names stay upstream's, which keeps merges small |
| Scheme `vikunja-marlon154.tasks` for sign-in, task links and widget links | `oauth_client.dart`, the manifest, `TaskLinkActivity.kt`, `WidgetLinks.kt`, and iOS | With the official app's scheme, Android would ask which app finishes a sign-in. The server accepts any scheme that starts with `vikunja-` |
| Name "Tasks", a white check mark on green | the manifest, `vikunja_app.dart`, `res/`, `app/assets/branding/`, drawn by `branding/fork/build_icons.py` | [NOTICE.md](../../NOTICE.md): a fork that distributes builds uses its own name and logo |
| Calendar repeats such as Mon, Wed, Fri are shown, kept and removable, not editable yet | `calendar_repeat.dart`, `locked_repeat_section.dart`, `task_draft.dart` | [Calendar repeats](#calendar-repeats) |
| A new start date moves the end date along, and an end before the start is refused | `task_draft.dart`, `date_field.dart`, `shift_wall_clock.dart` | One deadline, one plan: the same rule as in the fork's web app. From `fix/start-moves-end` and `fix/end-before-start`, both based on `main`, so that upstream could take them |
| The app knows the fork's server by `fork_features` in `/info` | `server_info.dart`, `capability.dart`, `server_capabilities.dart` | An upstream server's `/api/v2` refuses fields it does not know, and the app then gives the change up. So a screen that sends one asks for its capability first |
| Database version 1000 | `app_database.dart` | [The database](#the-database) |
| The workflow "Fork APK" | `fork-apk.yaml`, `tool/ci/fork_apk.sh`, `tool/ci/test_fork_apk.py` | [The build](#the-build) |

Left as upstream has them:

- **Texts in the app say "Vikunja"**, for example "Unlock Vikunja". Changing them would touch every language file that upstream's Crowdin rewrites.
- **The device scripts** `tool/e2e/`, `tool/tls_e2e.py`, `tool/store_screenshots.sh` and `tool/ci/store_capture.sh` look for `io.vikunja.app` on the device. They need the fork's ID before they can test its build.
- **iOS** keeps upstream's name, icons and bundle IDs. The fork doesn't build it.

### Calendar repeats

The fork's server sends a repeat twice: exactly (`repeat_unit`, `repeat_interval`, `repeat_weekdays`, `repeat_from_completion`) and as the closest `repeat_after` and `repeat_mode`, for clients that know only those. Upstream's app reads only the second. "Mon, Wed, Fri" arrives there as "every day", and a change in the repeat section sends "every day" back, which the server takes as the new rule.

So the app keeps the exact rule in `Task.calendarRepeat` and shows it. Where the two don't say the same (`CalendarRepeat.fitsRepeatFields`), the edit page offers only to remove the repeat, and `TaskDraft.diff` never sends another repeat for such a task, whatever a screen does. A server without calendar repeats sends no `repeat_unit`, and nothing changes there.

### The database

The fork's schema versions start at 1000, upstream's are small numbers. Had the fork taken 5, a phone already on 5 would skip upstream's own step 5 when it comes. When a merge brings a new upstream version, raise the fork's number by one: every step adds only what is missing, so running them again is safe.

A new column of a task needs a full sync, because a normal one brings only tasks that changed: the step deletes `last_full_sync_at`.

### Texts

Texts that only the fork needs have keys starting with `fork…` and stand at the end of `app_en.arb` and `app_de.arb`, away from the ones Crowdin rewrites. A text that upstream could take too has a normal key, English on its branch and German here, because upstream takes German only from Crowdin.
