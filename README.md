# MaizePlan

**Salem Al-Ahmad · UMID: [redacted for privacy]**  
EECS 449 — Individual personal planner

MaizePlan is a single-user coursework and personal-deadline planner. It helps a busy student decide what to work on with limited time rather than simply maintaining an endless to-do list.

## What it does

- Add, edit, and complete assignments or other personal tasks with a category, due date, estimated effort, and priority.
- View overdue work, outstanding minutes, and overall progress on the web.
- Generate a **deadline-first study queue** for 30, 60, 120, or 180 minutes. Earlier deadlines take priority; identical dates favor the higher-priority task. A task is included only if its full estimate fits the remaining budget. Larger tasks are skipped instead of overflowing the available time.
- Quick-add, refresh, complete, or reopen tasks on a mobile screen.
- Manage the same tasks using a terminal-based Jac CLI.

The planner does not require an AI service, a paid API key, or a cloud account. It uses deterministic scheduling so a student can understand why each task was selected.

## Requirements

- Jac **0.40.4**, the current release used for development. The course's earlier 0.37 guide is useful conceptually, but app configuration and CLI commands have evolved. Use this exact version for these instructions.
- macOS (Apple Silicon) or Linux (x86_64/ARM64), including Ubuntu under WSL2. The current Jac installer supplies its runtime and Bun. Internet access is required for the first setup and embedded PostgreSQL provisioning.
- A browser. For native mobile, Expo Go on a real phone or an Android/iOS emulator; iOS simulator builds require macOS/Xcode.
- Optional Python 3 and Playwright for the smoke-test scripts.

Install Jac from its official installer:

```bash
curl -fsSL https://jaclang.org/install.sh | bash -s -- --version 0.40.4
jac --version
```

Adjust your PATH if the installer asks you to.

## Run the web app and server

From the repository root:

```bash
jac install
jac run
```

Open **http://127.0.0.1:8000**. The first run can take longer while Jac prepares its embedded database and web dependencies. API documentation is at `/docs`.

Enter a task title, course, date, effort in minutes and priority, then select **Add to planner**. Use the study queue's duration buttons to choose a session length. Click the round task control to complete or reopen it, or use Edit to update its details. Refresh reloads the shared plan.

If port 8000 is already occupied, stop the other development server or configure a new port. When changing the port, update the CLI URL and mobile server address to match.

## Mobile app

MaizePlan has a distinct native Jac MobUI screen using React Native primitives rather than simply embedding the desktop webpage.

### Browser preview of mobile interface

Build the mobile web projection:

```bash
jac build --platform web mobile
```

Jac can serve it in development mode with:

```bash
jac run --dev --platform web mobile
```

Use the printed address. If you have the main web server running separately, enter its base address in **Connect to web planner** (e.g. `http://127.0.0.1:8000`, no `/api/planner`). This directs requests to that same server rather than the mobile dev server. Browser apps on different ports may require the local development server to allow the preview origin; if blocked by CORS, test the mobile projection on its own dev server or use the native device.

### Real phone / emulator

For the same running web server to be reachable by a phone on a **trusted local network**, start the server on the machine's LAN interface:

```bash
jac run --host 0.0.0.0 --port 8000
```

In another terminal from this same checkout:

```bash
jac run --dev mobile
```

The mobile dev command sets up Expo/Metro on first run and prints a QR code. Scan it with Expo Go on the phone, or launch the available simulator from the dev menu. Follow any Jac toolchain prompts for your platform.

On the mobile screen, enter the **web server's LAN base URL** such as `http://192.168.1.10:8000` (use your own computer's actual LAN address) and tap **Connect**. Add a task from the phone, then use Refresh on the desktop. Complete the same task in either client and refresh the other to see the change. The mobile quick-add intentionally defaults to 30 minutes and normal priority; edit those on the desktop.

Native build commands, if needed:

```bash
jac build --platform android mobile
# iOS simulator, macOS only:
jac build --platform ios mobile
```

For a packaged app outside development, the phone must know the running server URL and be able to reach it. Enter that URL in the app's connection panel. Native build/signing and device network permissions are platform-specific; no TestFlight or store distribution is included.

## CLI

Leave the web/server running and open a second terminal in the repository root:

```bash
jac run cli -- --help
jac run cli -- add "Finish project README" --course "EECS 449" --due 2026-12-20 --minutes 45 --priority 3
jac run cli -- list
jac run cli -- focus --minutes 90
jac run cli -- done TASK_ID
jac run cli -- list --all
jac run cli -- reopen TASK_ID
```

Replace `TASK_ID` with the ID printed by add/list. The example dates are illustrative and may be changed. The CLI uses the running Jac service through HTTP, not its own database.

If running on a different port, set `MAIZEPLAN_URL` to the service URL, including the route:

```bash
export MAIZEPLAN_URL=http://127.0.0.1:8001/api/planner
jac run cli -- list
```

## Architecture

```text
web/main.jac           ── typed Jac bridge ─┐
mobile/main.jac        ── typed Jac bridge ─┼── core/planner.jac ── persistent Task graph
cli/main.jac           ── JSON/HTTP RPC  ───┘
```

| Component | Responsibility |
|---|---|
| Server | Owns all task records, validation, completion, deadline ranking and study queue calculation. Persistent Task nodes attach to Jac's root; the server returns plain view objects. |
| Web | Default workspace app. Provides a planning dashboard, task editor, filter, progress and study queue. |
| Mobile | Separate MobUI app compiled for native React Native or mobile-web; quick actions and a configurable server address. |
| CLI | Jac entrypoint using the same public HTTP function endpoints for add, list, focus, done and reopen. |

The root `jac.toml` declares all four apps and sets web as the default. The web app colocates the planner service at `/api/planner`. Both visual clients use compiler-generated typed bridges to this service. The CLI uses the same documented HTTP paths. Mutable task data stays on the server, not in browser storage or CLI files. The completion endpoint accepts a target state instead of toggling, making retries safe.

## Verification

Run from a clean checkout with Jac installed:

```bash
jac install
jac check
jac test planner
jac build --as client web
jac build --platform web mobile
jac run
```

Then run the live HTTP smoke test from another terminal, optionally on a disposable checkout (creates one synthetic completed task):

```bash
python3 tests/live_smoke.py
```

Manually verify cross-interface persistence:
1. Add a task from the web, record its title and ID (using CLI list).
2. View it from the CLI and mobile app, using the same server address.
3. Complete from the mobile app; refresh the web and verify the status.
4. Reopen with the CLI; refresh both visual clients.
5. Stop the server and restart with `jac run`; verify the task and status persist.
6. Check an invalid date and an effort outside 5–720 minutes, an empty queue, and a budget that is too small for a task.

Optional mocked UI interaction test (requires Playwright/Chromium):
```bash
python3 -m pip install playwright
python3 -m playwright install chromium
python3 tests/ui_mock.py
```
This only checks client interactions against a mock response, not the actual database.

### Verification status of this source package

- Jac 0.40.4: installed and verified.
- `jac install`: dependency installation passed.
- `jac check`: all four app entrypoints passed.
- `jac test planner`: four pure logic tests passed. One graph CRUD test was blocked at its first persistent write by the environment's Unix-socket restriction.
- `jac build --as client web`: passed.
- `jac build --platform web mobile`: passed.
- `jac run cli -- --help`: passed.
- Live server startup: blocked here because embedded PostgreSQL cannot create a Unix-domain socket in this execution environment. Live API/CLI round trips and restart persistence are **not verified**.
- Mocked UI test: not run successfully here because the available Chromium wrapper has no browser binary and the official Playwright browser download was unavailable.
- Native device or simulator: not tested. Verify the native workflow before submission.

## Limitations and design decisions

This is a personal single-user local prototype. The anonymous planner endpoints intentionally share one guest graph, so the project has no login or per-user protection. Keep the default localhost server private; use LAN access only temporarily on a network you trust, do not publish on the open internet, and do not enter sensitive data. A production version would add authentication and account-scoped data.

Study scheduling uses estimated effort and deadline priority; it does not split long tasks automatically or integrate with Canvas/calendar services. The web and mobile clients refresh manually when another interface makes changes.

Source references: [Jac installation](https://jaclang.org/docs/latest/quick-guide/install), [mobile apps](https://jaclang.org/docs/v0.38/tutorials/fullstack/mobile), and the bundled `jac guide jac-apps`, `jac guide jac-sv-persistence`, and `jac guide jac-sv-endpoints` guides.
