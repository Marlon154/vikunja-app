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

Checks before a push to `prod`: `tool/ci/checks.sh`, `tool/ci/store_capture.sh test` after a change to a screen, and the tests of what changed. The workflow runs the rest.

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
| Calendar repeats such as Mon, Wed, Fri can be shown, set and removed | `calendar_repeat.dart`, `calendar_repeat_editor.dart`, `calendar_repeat_section.dart`, `locked_repeat_section.dart`, `task_draft.dart` | [Calendar repeats](#calendar-repeats) |
| A task has a duration beside its dates | `planned_duration.dart`, `duration_field.dart`, `task_draft.dart` | [Durations](#durations) |
| Account settings for the work days, for subtasks of repeating tasks, and for the time of dates without one | `account_settings_sections.dart`, `work_days_dialog.dart` | The first two only exist on the fork's server and show when it sends them. The third works with any server |
| A new start date moves the end date along, and an end before the start is refused | `task_draft.dart`, `date_field.dart`, `shift_wall_clock.dart` | One deadline, one plan: the same rule as in the fork's web app. From `fix/start-moves-end` and `fix/end-before-start`, both based on `main`, so that upstream could take them |
| A planned task is listed on the day of its plan, and moving it moves the plan along | `task_day.dart`, `move_task.dart`, `due_date_groups.dart`, `upcoming_selection.dart`, `move_dates.dart`, `plan_text.dart`, `widget_snapshot_builder.dart` | [Planned tasks](#planned-tasks) |
| The Overview puts tasks that wait for another one last and names it. After a done, the notice offers the task that waited for it | `task_waiting.dart`, `next_task.dart`, `task_summary.dart`, `task_write_feedback.dart` | [Waiting tasks](#waiting-tasks) |
| The Overview opens on Focus, which lists the tasks by what matters most now, and compares the work left today with the working hours | `importance.dart`, `day_load.dart`, `due_date_groups.dart`, `overview_screen.dart`, `choice_bar.dart`, `planner_settings.dart` | [Focus](#focus) |
| Upcoming and a project's planner view show the tasks on the hours of a day or of three. Tasks move by dragging, and the day plan offers a free time for those without one | `features/planner/`, `planner_day.dart`, `task_schedule.dart`, `upcoming_screen.dart`, `project_view_kinds.dart`, `new_task_sheet.dart` | [Planner](#planner) |
| Quick add reads German besides English, repeats by the calendar, durations, and the user's own prefixes | `vikunja_logic/lib/src/quick_add/fork/`, `quick_add_grammar.dart`, `quick_add_choices.dart`, `quick_add_syntax_provider.dart`, `quick_add_help_sheet.dart`, `account_settings_sections.dart` | [Quick add](#quick-add) |
| A list of open tasks leaves the done subtasks out too, and an open task below one is a row of its own | `project_list_model.dart` | As the fork's server answers the web. It works with any server, as the device builds the list; upstream's web app shows the done ones. "Show done" brings them back |
| Rows and cards count a task's subtasks, and a card can hide those in its column | `task_meta.dart`, `board_subtasks.dart`, `board_card.dart`, `project_board.dart` | As in the fork's web app. The board and the project's first list view share what is collapsed |
| A task about a page has a button that opens it, on its row, its card and its page. The button names the site | `task_web_link.dart`, `task_link_button.dart` | As in the fork's web app. On the task's page, a link to another task of the same server opens in the app |
| A card on the board can be completed there, and a done one is grey and struck through | `board_card.dart`, `project_board.dart` | As in the fork's web app. A board whose columns are filters can complete tasks too, an archived project's can't |
| A project's row says how many of its tasks are done, with a bar | `project_row.dart`, `tasks_dao.dart` | The device counts its own tasks, so it works offline and with any server. The app doesn't use the route `/projects/progress` of the fork's server. Not in the app: the Tomorrow card and the list of tasks done today |
| Timers start and stop on the Overview, in a project's menu and on a task's page | `features/time_tracking/`, `time_entries_port.dart`, `timer_target.dart`, `quick_timer.dart` | [Timers](#timers) |
| A task shows its places and opens them in the map app. Places have pages of their own, and "Near me" lists the open tasks for where the user is | `features/places/`, `place_repository.dart`, `coordinates.dart`, `nearby.dart` | [Places](#places) |
| On Android the app may ask for the location | the manifest, `PositionChannel.kt`, `device_position.dart`, `check_exported_components.py` | [Places](#places). Upstream's store texts say that the app has no such permission: true for its app, not for this one |
| The project menu opens the integrations on the web | `web_settings_pages.dart`, `project_tasks_screen.dart` | They need an access token of GitHub or Gitea, which the app doesn't handle. Shown when the server sends `integrations_enabled` and the user may write |
| Filters know `duration`, `repeat_unit` and `places` | `filter_nodes.dart`, `filterable_task.dart`, `filter_syntax.dart` | The first two are evaluated on the device. For `places` the app asks the server, because the device doesn't know every task's places |
| The app knows the fork's server by `fork_features` in `/info` | `server_info.dart`, `capability.dart`, `server_capabilities.dart` | An upstream server's `/api/v2` refuses fields it does not know, and the app then gives the change up. So a screen that sends one asks for its capability first |
| Database version 1002 | `app_database.dart` | [The database](#the-database) |
| The workflow "Fork APK" | `fork-apk.yaml`, `tool/ci/fork_apk.sh`, `tool/ci/test_fork_apk.py` | [The build](#the-build) |

Left as upstream has them:

- **Texts in the app say "Vikunja"**, for example "Unlock Vikunja". Changing them would touch every language file that upstream's Crowdin rewrites.
- **The device scripts** `tool/e2e/`, `tool/tls_e2e.py`, `tool/store_screenshots.sh` and `tool/ci/store_capture.sh` look for `io.vikunja.app` on the device. They need the fork's ID before they can test its build.
- **iOS** keeps upstream's name, icons and bundle IDs. The fork doesn't build it.

### Calendar repeats

The fork's server sends a repeat twice: exactly (`repeat_unit`, `repeat_interval`, `repeat_weekdays`, `repeat_from_completion`) and as the closest `repeat_after` and `repeat_mode`, for clients that know only those. Upstream's app reads only the second. "Mon, Wed, Fri" arrives there as "every day", and a change in the repeat section sends "every day" back, which the server takes as the new rule.

So the app keeps the exact rule in `Task.calendarRepeat` and shows it.

- **On a server that lists `calendar_repeats`** the edit page has the full editor (`CalendarRepeatSection`). A change always carries the whole rule, together with its approximation: the queue holds both, and the API client sends the rule if the server takes it, else only the approximation. Removing a repeat goes through the old fields (`repeat_after` and `repeat_mode` 0), which every server understands.
- **On any other server** nothing changes. If a task still has a rule the old fields can't express (`CalendarRepeat.fitsRepeatFields`), the edit page offers only to remove it, and `TaskDraft.diff` never sends another repeat for that task.
- The server never sets `repeat_subtasks` back to "as in the settings". So the editor offers that choice only while it still applies.

### Durations

`Task.duration` follows the fork's web app: start plus duration is the end. A new duration moves the end of a planned slot, or gives a start time an end. Moving the end of a slot changes the duration. A task without a time of day keeps a duration on its own. The field is sent only to a server that lists `task_duration`.

### Planned tasks

A task has one deadline (`due_date`) and one plan (`start_date` to `end_date`). `TaskDay` decides where the Overview, Upcoming and the home screen widgets list it, once each:

1. On its deadline's day or under "Overdue", if the deadline has passed.
2. Under today, if the plan is over and the task isn't done.
3. On the day of its plan. A plan of several days is listed today while it runs.
4. On the day of its deadline.

Only a passed deadline makes a task overdue, and one without a time holds until its day is over (`Task.overdueFrom`). The server stores such a date as 00:00 or 23:59, so both mean the whole day, as on the web. Upstream's app calls a task due today at 00:00 overdue all day. The home screen widgets get the moment as `overdueAt`.

Moving a task to another day (`moveTask`) moves both dates by the same number of days and keeps the times of day. Undo puts both back. Reminders relative to a date follow on the server.

### Waiting tasks

A task waits for the open tasks it is blocked by or follows. Only the Overview sorts by this: lists and boards have an order of their own.

A task's relations come without relations of their own. So before the notice after a done says "Next: …", the app loads the task that waited and checks that it waits for nothing else.

### Focus

The Overview has two orders, "Focus" and "By date". The app remembers the last choice per account on the device. "By date" is upstream's list. Focus works with any server.

| Rank | Task | Section |
|---|---|---|
| 1 | Priority "Do now" | Needs you now |
| 2 | The deadline has passed | Needs you now |
| 3 | Due today, planned today, or planned for a day that has passed | Needs you now |
| 4 | Due tomorrow or the day after | Coming up |
| 5 | Priority "Urgent" | Coming up |
| 6 | Due within a week | Coming up |
| 7 | The rest | Later |

Within a rank the higher priority comes first, and no priority counts as medium. Then the earlier deadline, or the planned start of a task without one, then the newer task. Tasks that wait for another one have a section of their own at the end. The row itself says why a task is where it is: its priority, its deadline and its plan.

The order is the one of the web's Focus, with two differences that follow from [Planned tasks](#planned-tasks): a missed plan doesn't make a task overdue, and a plan for the whole day counts as planned today. `focus_order.json` holds lists with the order the web gives them.

The line below the greeting adds up the durations of the tasks left for today. It compares them with the working hours still to come, which come from the web's planner settings (`frontend_settings.planner`) and the account's work days. The app reads the planner settings and offers no way to change them.

### Planner

Upcoming has three layouts: List, Day and 3 days. List is upstream's. The app remembers the last choice per account on the device. The days work with any server, because a plan is a task's start and end date.

- **On the hours** stand the tasks with a start and an end time, side by side where they overlap. What is due on the day and what is planned for the whole day stand above the hours.
- **A tap** opens a task. A tap on empty time adds a task there, and the button for a new task takes the next free time of the working hours.
- **Hold and move** a task to give it another time, or its lower edge to give it another length. Hold and let go for the same steps as a list. Screen readers offer them as actions of the task.
- **A deadline never moves.** Planning writes the start, the end and, on a server that lists `task_duration`, the duration. Reminders relative to the start or the end follow. Every change has an Undo. When a plan ends after the deadline, the notice says so and offers to move the deadline too.
- **The day plan** lists the open tasks without a time, in the order of [Focus](#focus). It offers each the next free time that is long enough and says how much of the working hours is planned. A tap plans the task, and so does holding it and moving it to the hours. It is a part of the page and no sheet, because Flutter ends a drag when a page or sheet opens or closes.
- **Working hours, steps, the length of a task without a duration and whether done tasks show** come from the web's planner settings (`frontend_settings.planner`). The app reads them and offers no way to change them.

On a server that lists `planner_views`, every project has a view of the kind `planner`, which the app shows the same way. Upstream's app drops views of a kind it doesn't know. The app can also create such a view there, and the account settings offer it as the default view. A saved filter stays a plain list, as in upstream's app.

**Not in the app:** the web's week and month, and the time that tasks of other projects take in a project's planner (`planner_show_busy`). The app leaves that setting of a view as it is.

### Quick add

A title is read as in the fork's web app: "Post jeden Mo und Do um 9 Uhr für 30 min" gets a repeat, a due date and a duration.

- **German works on every server.** Without `task_duration` a duration stays in the title. Without `calendar_repeats` a repeat becomes the plain one that says the same ("jeden Montag" is every week, from the next Monday on), and one that has none, such as "jeden Mo und Do", stays in the title.
- **Upstream's grammar** applies where it reads the same: in English only, on a server without `calendar_repeats`.
- **The settings are the web's** (`quick_add_magic_languages`, `quick_add_magic_date_order`, `quick_add_magic_prefixes`). The languages and the order of "7/12" can be chosen in the account settings. The own prefixes can only be turned on and off there, the characters are chosen on the web.
- **Without a choice** the languages are English, the app's and the account's. So a phone in English still reads German for an account that uses the web app in German. The order of "7/12" is the one people use in the app's region.
- **German comes first**, then English. English dates still go through upstream's `date_parser.dart`, with everything the fork's parser has already judged hidden from it. So upstream's fixes there keep working.
- **A day without a time gets the default time** of the account, as everywhere in the app. A repeat on weekdays starts on the next of them, also when the title only names a time or another day.
- **Not read**: relations (`unter:`, `nach:`) and places. They stay in the title.

The fork's parser is written from the web app's behaviour, not from its code, which has another licence. `web_lines_test.dart` holds the web's own test lines.

### Places

Places belong to one user of the fork's server. A place has a name and any number of locations, each with an address and a radius. Everyone who can see a task sees the names of its places. Only the owner can read where they are, so for someone else's place the app says that it doesn't know.

- **Stored on the phone:** the names on the tasks, which come with the sync, and the user's own places as last read. So a map opens without a connection.
- **Online only:** creating, changing and deleting a place, and putting one on a task. Nothing waits in the queue, and what fails says so.
- **"Near me" compares on the phone.** The position is read once when the page opens and once per refresh, never in the background. It is neither stored nor sent. The first time, the page says so before Android asks.
- **The position leaves the phone in one case:** the user takes it as a location of a place and saves that.
- **An address is searched only when the user taps the search**, because the server passes the text on to its map service. Coordinates and links from OpenStreetMap or Google Maps are read on the phone. A server without a map service gets only that field.
- **Android's own `LocationManager`** answers, so it works without Google's services. iOS has no code for it: there the app shows no "Near me".

### Timers

The server's time tracking, as far as a tap goes: start a timer, see how long it has run, stop it. Shown when the server
has time tracking, and never to a link-share guest.

- The Overview has the user's quick timers. They come from the web's settings; until they are changed there, they are
  Code and Read. A timer that is none of them, such as one on a task, shows before them while it runs.
  Where there is room, they stand in one row with the choice between Focus and By date.
- A project's menu opens its timers: its own first, then those for any project. The time goes to the project.
- A task's page starts a timer on the task. A card on the board shows the timer only while it runs. A done task gets no
  new timer, but a running one can be stopped.
- The server has one running timer per user. Starting another ends it.
- The start is the server's time, so a wrong clock on the phone changes what the app shows, not what is booked.
- Online only: nothing is queued, since a start that arrives later would book the wrong time. The app asks for the
  running timer when it opens and after each sync, so one started on the web can take until the next sync to show.

Not in the app: the list of time entries, editing them, "Start again", and changing the quick timers.

### The database

The fork's schema versions start at 1000, upstream's are small numbers. Had the fork taken 5, a phone already on 5 would skip upstream's own step 5 when it comes. When a merge brings a new upstream version, raise the fork's number by one: every step adds only what is missing, so running them again is safe.

| Version | Adds |
|---|---|
| 1000 | The calendar repeat of a task |
| 1001 | The duration of a task |
| 1002 | The places of a task |

A new column of a task needs a full sync, because a normal one brings only tasks that changed: the step deletes `last_full_sync_at`.

### Testing against the fork's server

`packages/vikunja_api/test/contract/fork_contract_test.dart` checks what the app expects from the fork's server. Build the server from the fork's `prod`, start it on port 34527, then:

```bash
cd packages/vikunja_api
VIKUNJA_CONTRACT=1 VIKUNJA_CONTRACT_FORK=1 flutter test --tags contract test/contract/fork_contract_test.dart
```

CI doesn't run it: its contract tests use upstream's released servers.

### Texts

Texts that only the fork needs have keys starting with `fork…` and stand at the end of `app_en.arb` and `app_de.arb`, away from the ones Crowdin rewrites. A text that upstream could take too has a normal key, English on its branch and German here, because upstream takes German only from Crowdin.
