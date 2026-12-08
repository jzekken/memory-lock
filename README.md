# Student Details
* **University Name**: Cebu Institute of Technology - University

# Project Title

* Memory Lock Puzzle Box (CPE461 Embedded Systems capstone)

# Problem Statement

* An escape-room box needs a lock that opens only after the player solves puzzles, and a game master needs to see progress and control the box remotely.

# Objectives

* Run a three-stage LED-and-button puzzle on an ESP32 and unlock a servo latch on success.
* Share the live game state with a mobile app through Firebase Realtime Database.
* Let the app start rounds, sell hints, set the secret combo, force unlock, reset, and keep a leaderboard.

# Key Features

| Feature | Hardware | App screens |
|---|---|---|
| Puzzle Engine | 4 buttons, 4 color LEDs | Live Game, Victory / Game Over |
| Lock and Dial System | Latch servo, dial servo, reed switch | Game Master |
| Hints, Timer and Scoring | 2 life LEDs, buzzer | Title / Player Select, Hint Shop, Leaderboard |

# How to Play

Goal: clear 3 stages before the time runs out. You have 2 lives; a wrong or late press costs one and restarts the stage. The app's **How to Play** screen has the same rules.

1. **Simon Says:** watch the flashes, then press the same colors in order. 5 rounds.
2. **Binary Code:** add the numbers of the lit LEDs (red 8, green 4, blue 2, yellow 1). Press green that many times, then yellow. 3 answers.
3. **Secret Combo:** remember the 4 numbers on the dial, then press their colors in order.

# Pin Map

| Part | GPIO |
|---|---|
| Buttons: red, green, blue, yellow | 32, 33, 25, 26 |
| LEDs: red, green, blue, yellow | 23, 22, 21, 19 |
| Life LEDs | 16, 17 |
| Buzzer (through 1 kΩ and a 2N2222) | 27 |
| Latch servo / dial servo | 18 / 13 |
| Reed switch (closed lid = LOW) | 14 |

Servos take 5 V from the supply rail with a 1000 µF capacitor, and every part shares one ground. See the hardware design document for full wiring and the enclosure build.

# Schematic Diagram

![Schematic](images/schematic.png)

# Breadboard Wiring

![Breadboard](images/breadboard.png)

# Project Layout

| Path | Contents |
|---|---|
| `src/main.cpp` | ESP32 firmware |
| `src/secrets.h` | Your Wi-Fi and Firebase values (git-ignored; copy of `secrets.example.h`) |
| `diagram.json`, `wokwi.toml` | Simulated circuit |
| `app/` | Flutter companion app |

# How to Run

## 1. Firmware without the cloud

Build with PlatformIO: `pio run -e offline`. In `wokwi.toml`, change `esp32dev` to `offline` in both paths, then start the Wokwi simulator. Press the green button (keyboard `2`) to start a round. Keys `1` to `4` are red, green, blue, yellow. The slide switch stands in for the reed switch. The simulated buzzer only clicks; the real active buzzer beeps.

## 2. Firebase

1. Create a Firebase project and add a Realtime Database (Singapore region).
2. Under Authentication, turn on **Anonymous** sign-in.
3. Under Authentication, also turn on **Email/Password**. Add one user for each developer and one for the box.
4. In the Realtime Database data, add `admins/<UID> = true` for each developer and `boxDevice/<UID> = true` for the box (boolean values).
5. Paste [database.rules.json](database.rules.json) into the database **Rules** tab and publish.
6. Put the web API key, database URL and the box account's email and password in `src/secrets.h`. On a real board, set your Wi-Fi name and password too.
7. Build with `pio run -e esp32dev`, and set `wokwi.toml` back to `esp32dev` if simulating.

## 3. App

Copy `app/lib/config.example.dart` to `app/lib/config.dart` (git-ignored) and `src/secrets.example.h` to `src/secrets.h`. Put your Firebase values in `config.dart`, then:

```
cd app
flutter run
```

Until those values are filled in, the app runs in **demo mode** with a pretend box. The Game Master panel (lock icon) needs a developer account; in demo mode any login works.

# Firebase Data

| Path | Written by | Contents |
|---|---|---|
| `/box/status` | ESP32 | state, lives, timeLeft, lidClosed, player, step, count, leds, pressLeft (ms left for the current press, 0 = not waiting), lastSeen |
| `/box/command` | App | action (`start`, `hint`, `quit`, `unlock`, `reset`; ESP32 sets it to `none`), player |
| `/box/settings` | App (developers) | roundSeconds, hintPenalty |
| `/box/secret` | App (developers) | combo (digits 0-3 = red, green, blue, yellow); only developers and the box can read it |
| `/admins`, `/boxDevice` | Firebase console | account UIDs set to `true` |
| `/leaderboard` | ESP32 | player, seconds, livesLeft, at |
| `/players` | App | name, avatar, wins, best |

# Changes From the Design Document Sample

* Round time and hint penalty are read from `/box/settings` at the start of each round.
* Wins carry a timestamp, so the "Today" leaderboard filter works.
* The box reports `lastSeen`, so the app can show online or offline.
* `step` and `leds` let the Live Game screen mirror the Simon and Binary stages. The Stage 3 combo is never sent in the status.
* A command left in the database from before a reboot is cleared at startup.
* An `offline` build runs the game without Wi-Fi or Firebase.

# Communication Flow

* App → `/box/command` → ESP32 (stream) → game action
* ESP32 → `/box/status` and `/leaderboard` → App screens

# Still To Do

- [ ] Play all three stages in Wokwi
- [ ] Test with a real Firebase project (firmware and app)
- [ ] Run the app on an Android phone
- [ ] Add button blips and a victory jingle to the app
- [ ] Add wiring and screenshot images to this file
- [ ] Bench test the parts, then build the box
