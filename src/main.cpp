// Memory Lock Puzzle Box - ESP32 firmware
#include <Arduino.h>
#include <ESP32Servo.h>

#ifndef OFFLINE_MODE
#include <WiFi.h>
#include <Firebase_ESP_Client.h>
#include "secrets.h"
#endif

// ---------- pins (see the pin map) ----------
const int BTN[4]  = {32, 33, 25, 26};   // red, green, blue, yellow
const int LED[4]  = {23, 22, 21, 19};   // red, green, blue, yellow
const int LIFE[2] = {16, 17};
const int BUZZER = 27, LATCH_PIN = 18, DIAL_PIN = 13, REED = 14;

const int LOCKED_ANGLE = 0, OPEN_ANGLE = 90;
const int WEIGHT[4] = {8, 4, 2, 1};     // binary value of each color

// Game settings. The app can change these in /box/settings.
unsigned long roundMs       = 180000;   // 3 minutes
unsigned long hintPenaltyMs = 20000;    // 20 s per hint

enum State { IDLE, STAGE_SIMON, STAGE_BINARY, STAGE_COMBO, WON, LOST };
State state = IDLE;

Servo latch, dial;

int lives = 2;
unsigned long startMs = 0;
unsigned long endMs = 0;                // set when a round is won or lost
int combo[4] = {2, 0, 3, 1};            // replaced by the game master's combo
bool dialShowsTimer = true;
String shownLeds = "";                  // what the app mirrors: Simon colors or 4 binary bits
int step = 0;                           // Simon round or binary question
int pressCount = 0;                     // green presses so far in the binary stage
bool countChanged = false;              // the app has not seen pressCount yet
unsigned long countAtMs = 0;
unsigned long pressStartMs = 0;         // when the box started waiting for a press
unsigned long pressLimitMs = 0;         // how long it waits; 0 = not waiting
bool pressShared = true;                // the app has seen the current wait
volatile bool cmdStart = false, cmdUnlock = false, cmdReset = false, cmdHint = false, cmdQuit = false;

#ifndef OFFLINE_MODE
FirebaseData fbdo, stream;
FirebaseAuth auth;
FirebaseConfig config;
String player = "guest";
#endif

// ---------- small helpers ----------
bool playing() { return state == STAGE_SIMON || state == STAGE_BINARY || state == STAGE_COMBO; }
unsigned long elapsedMs() { return (playing() ? millis() : endMs) - startMs; }
bool timeUp()  { return millis() - startMs >= roundMs; }
void beep(int ms) { digitalWrite(BUZZER, HIGH); delay(ms); digitalWrite(BUZZER, LOW); }
void allLeds(bool on) { for (int i = 0; i < 4; i++) digitalWrite(LED[i], on); }
void showLives() { for (int i = 0; i < 2; i++) digitalWrite(LIFE[i], i < lives); }
void lockBox()   { latch.write(LOCKED_ANGLE); }

int secondsLeft() {
  if (state == IDLE) return roundMs / 1000;
  unsigned long used = min(roundMs, elapsedMs());
  return (roundMs - used) / 1000;
}

long pressLeftMs() {                    // time left for the current press, 0 = not waiting
  if (!pressLimitMs || !playing()) return 0;
  unsigned long used = millis() - pressStartMs;
  if (used >= pressLimitMs) return 0;
  return min(pressLimitMs - used, roundMs - min(roundMs, elapsedMs()));
}

const char* stateName() {
  switch (state) {
    case IDLE: return "idle";           case STAGE_SIMON: return "simon";
    case STAGE_BINARY: return "binary"; case STAGE_COMBO: return "combo";
    case WON: return "won";             default: return "lost";
  }
}

// ---------- cloud sync (shared) ----------
#ifndef OFFLINE_MODE
void pushState() {
  if (!Firebase.ready()) return;
  FirebaseJson j;
  j.set("state", stateName());
  j.set("lives", lives);
  j.set("timeLeft", secondsLeft());
  j.set("lidClosed", digitalRead(REED) == LOW);
  j.set("player", player);
  j.set("step", step);
  j.set("leds", shownLeds);
  j.set("count", pressCount);
  j.set("pressLeft", (int)pressLeftMs());   // the app counts this down
  j.set("lastSeen/.sv", "timestamp");   // the app uses this to show online/offline
  if (!Firebase.RTDB.updateNode(&fbdo, "/box/status", &j))
    Serial.printf("Status update failed: %s\n", fbdo.errorReason().c_str());
}

void onCommand(FirebaseStream data) {   // runs when the app writes a command
  String a = data.stringData();
  if (a == "start") cmdStart = true;
  else if (a == "unlock") cmdUnlock = true;
  else if (a == "reset") cmdReset = true;
  else if (a == "hint") cmdHint = true;
  else if (a == "quit") cmdQuit = true;
}
void onTimeout(bool timedOut) {}
void clearCommand() { Firebase.RTDB.setString(&fbdo, "/box/command/action", "none"); }

int readSetting(const char* path, int fallback, int lowest, int highest) {
  if (!Firebase.RTDB.getInt(&fbdo, path)) return fallback;
  return constrain(fbdo.intData(), lowest, highest);
}

void loadRoundSettings() {
  if (Firebase.RTDB.getString(&fbdo, "/box/secret/combo")) {   // players cannot read this
    String c = fbdo.stringData();                   // e.g. "2031"
    for (int i = 0; i < 4 && i < (int)c.length(); i++) combo[i] = constrain(c[i] - '0', 0, 3);
  }
  roundMs       = readSetting("/box/settings/roundSeconds", 180, 30, 900) * 1000UL;
  hintPenaltyMs = readSetting("/box/settings/hintPenalty", 20, 0, 120) * 1000UL;
  if (Firebase.RTDB.getString(&fbdo, "/box/command/player")) player = fbdo.stringData();
}

void uploadScore() {
  FirebaseJson s;
  s.set("player", player);
  s.set("seconds", (int)(elapsedMs() / 1000));      // includes hint penalties
  s.set("livesLeft", lives);
  s.set("at/.sv", "timestamp");                     // for the "today" filter
  if (!Firebase.RTDB.pushJSON(&fbdo, "/leaderboard", &s))
    Serial.printf("Score upload failed: %s\n", fbdo.errorReason().c_str());
}

bool canResolve() {
  IPAddress ip;
  for (int i = 0; i < 3; i++) {
    if (WiFi.hostByName("identitytoolkit.googleapis.com", ip)) return true;
    delay(1000);
  }
  return false;
}

// Some networks (and sometimes the simulator) hand out a DNS server that does not answer.
void checkDns() {
  Serial.printf("IP %s, DNS %s\n", WiFi.localIP().toString().c_str(), WiFi.dnsIP().toString().c_str());
  if (canResolve()) return;
  Serial.println("DNS lookup failed, switching to public DNS");
  WiFi.config(WiFi.localIP(), WiFi.gatewayIP(), WiFi.subnetMask(),
              IPAddress(8, 8, 8, 8), IPAddress(1, 1, 1, 1));
  if (!canResolve()) Serial.println("Still no DNS: this network cannot reach the internet");
}

const char* wifiReason(wl_status_t s) {
  switch (s) {
    case WL_NO_SSID_AVAIL:  return "network not found (check the name, and that it is 2.4 GHz)";
    case WL_CONNECT_FAILED: return "connection refused (check the password)";
    case WL_CONNECTION_LOST: return "connection lost";
    case WL_DISCONNECTED:   return "no answer (wrong password, or the network is too far)";
    default:                return "unknown";
  }
}

volatile uint8_t lastWifiReason = 0;    // why the network dropped us, from the Wi-Fi driver

const char* securityName(wifi_auth_mode_t m) {
  switch (m) {
    case WIFI_AUTH_OPEN:          return "open";
    case WIFI_AUTH_WPA2_PSK:      return "WPA2";
    case WIFI_AUTH_WPA_WPA2_PSK:  return "WPA/WPA2";
    case WIFI_AUTH_WPA3_PSK:      return "WPA3 only";
    case WIFI_AUTH_WPA2_WPA3_PSK: return "WPA2/WPA3";
    case WIFI_AUTH_WPA2_ENTERPRISE: return "enterprise login";
    default:                      return "other";
  }
}

void listNetworks() {
  Serial.println("Networks this board can see:");
  int n = WiFi.scanNetworks();
  if (n <= 0) Serial.println("  none (move closer, or use a 2.4 GHz network)");
  for (int i = 0; i < n; i++)
    Serial.printf("  \"%s\"  signal %d dBm  %s\n", WiFi.SSID(i).c_str(), WiFi.RSSI(i),
                  securityName(WiFi.encryptionType(i)));
  WiFi.scanDelete();
}

void connectWiFi() {
  WiFi.mode(WIFI_STA);
  WiFi.onEvent([](arduino_event_id_t, arduino_event_info_t info) {
    lastWifiReason = info.wifi_sta_disconnected.reason;
  }, ARDUINO_EVENT_WIFI_STA_DISCONNECTED);
  while (true) {
    lastWifiReason = 0;
    Serial.printf("Connecting to Wi-Fi \"%s\"", WIFI_SSID);
    WiFi.begin(WIFI_SSID, WIFI_PASS);
    unsigned long t0 = millis();
    while (WiFi.status() != WL_CONNECTED && millis() - t0 < 20000) { delay(500); Serial.print("."); }
    if (WiFi.status() == WL_CONNECTED) { Serial.println(" connected"); return; }
    Serial.printf(" failed: %s\n", wifiReason(WiFi.status()));
    if (lastWifiReason)
      Serial.printf("Driver reason %u: %s\n", lastWifiReason,
                    WiFi.disconnectReasonName((wifi_err_reason_t)lastWifiReason));
    WiFi.disconnect();
    listNetworks();
    Serial.println("Retrying in 5 s. Fix WIFI_SSID / WIFI_PASS in src/secrets.h if needed.");
    delay(5000);
  }
}

void connectCloud() {
  connectWiFi();
  checkDns();

  config.api_key = API_KEY;
  config.database_url = DB_URL;
  auth.user.email = BOX_EMAIL;                      // the box has its own account
  auth.user.password = BOX_PASSWORD;
  Firebase.begin(&config, &auth);
  Firebase.reconnectWiFi(true);
  unsigned long t0 = millis();
  while (!Firebase.ready()) {
    delay(100);
    if (millis() - t0 < 15000) continue;
    Serial.printf("Firebase sign-in failed: %s (retrying)\n",
                  config.signer.tokens.error.message.c_str());
    checkDns();
    Firebase.begin(&config, &auth);
    t0 = millis();
  }
  Serial.println("Signed in to Firebase");

  clearCommand();                                   // drop any command left from before a reboot
  if (!Firebase.RTDB.beginStream(&stream, "/box/command/action"))
    Serial.printf("Command stream failed: %s\n", stream.errorReason().c_str());
  Firebase.RTDB.setStreamCallback(&stream, onCommand, onTimeout);
}
#else
void pushState() { Serial.printf("state=%s lives=%d timeLeft=%d\n", stateName(), lives, secondsLeft()); }
void clearCommand() {}
void loadRoundSettings() {}
void uploadScore() { Serial.printf("Win in %lu s\n", elapsedMs() / 1000); }
void connectCloud() { Serial.println("Offline mode: press the green button to start."); }
#endif

void syncTick() {                       // refresh the app every 2 s
#ifndef OFFLINE_MODE
  static unsigned long last = 0;
  if (millis() - last > 2000) { last = millis(); pushState(); }
#endif
}

// ---------- timer gauge (Member B + C) ----------
void updateDial() {                     // 180 deg = full time, 0 deg = time's up
  if (!dialShowsTimer || !playing()) return;
  unsigned long left = timeUp() ? 0 : roundMs - (millis() - startMs);
  dial.write(map(left, 0, roundMs, 0, 180));
}

void handleCommands();                  // defined below

// ---------- input (Member A) ----------
// Buttons are watched by their own task, so a press is kept even while the
// game is busy beeping or talking to Firebase.
const char* COLOR_NAME[4] = {"red", "green", "blue", "yellow"};
QueueHandle_t buttonQueue;

void buttonTask(void*) {
  bool down[4] = {false, false, false, false};
  int changed[4] = {0, 0, 0, 0};
  for (;;) {
    for (int i = 0; i < 4; i++) {
      bool now = digitalRead(BTN[i]) == LOW;
      if (now == down[i]) { changed[i] = 0; continue; }
      if (++changed[i] < 5) continue;               // debounce: steady for 25 ms
      down[i] = now; changed[i] = 0;
      if (now) xQueueSend(buttonQueue, &i, 0);      // one entry per press
    }
    vTaskDelay(pdMS_TO_TICKS(5));
  }
}

void startButtons() {
  buttonQueue = xQueueCreate(16, sizeof(int));
  xTaskCreatePinnedToCore(buttonTask, "buttons", 2048, nullptr, 3, nullptr, 1);
}

void flushButtons() { xQueueReset(buttonQueue); }   // forget presses made while watching

int waitForButton(unsigned long t0, unsigned long timeoutMs) {
  for (;;) {
    handleCommands();
    if (!playing()) return -1;
    int i;
    if (xQueueReceive(buttonQueue, &i, 0) == pdTRUE) {
      Serial.printf("Button: %s\n", COLOR_NAME[i]);
      digitalWrite(LED[i], HIGH); beep(60); delay(60);
      digitalWrite(LED[i], LOW);
      return i;
    }
    if (timeUp() || millis() - t0 >= timeoutMs) return -1;
    updateDial();
    // Send the new count once tapping pauses, and the press timer once the
    // player hesitates (quick presses send nothing, so the buttons never lag).
    bool countDue = countChanged && millis() - countAtMs > 400;
    bool timerDue = !pressShared && millis() - t0 > 1000;
    if (countDue || timerDue) { countChanged = false; pressShared = true; pushState(); }
    syncTick();
    delay(1);
  }
}

int readButton(unsigned long timeoutMs) {   // 0-3 = button, -1 = timeout or stopped
  pressStartMs = millis(); pressLimitMs = timeoutMs; pressShared = false;
  int b = waitForButton(pressStartMs, timeoutMs);
  pressLimitMs = 0;                         // not waiting any more
  return b;
}

// Between rounds a held button lights its LED, to check the wiring.
void buttonTest() {
  for (int i = 0; i < 4; i++) digitalWrite(LED[i], digitalRead(BTN[i]) == LOW);
  int i;
  while (xQueueReceive(buttonQueue, &i, 0) == pdTRUE)
    Serial.printf("Button test: %s pressed\n", COLOR_NAME[i]);
}

// Runs at power-on: every LED lights once, in order.
void selfTest() {
  Serial.println("LED test: red, green, blue, yellow, life 1, life 2");
  allLeds(false);
  digitalWrite(LIFE[0], LOW); digitalWrite(LIFE[1], LOW);
  for (int i = 0; i < 6; i++) {
    int pin = i < 4 ? LED[i] : LIFE[i - 4];
    digitalWrite(pin, HIGH); delay(500); digitalWrite(pin, LOW);
  }
  beep(100);
}

// ---------- Stage 1: Simon Says (Member A) ----------
bool playSimon() {
  int seq[5];
  delay(600);
  for (int round = 1; round <= 5; round++) {
    seq[round - 1] = random(4);
    step = round; shownLeds = "";
    for (int i = 0; i < round; i++) shownLeds += String(seq[i]);
    pushState();                                    // sent before the flashes, not during input
    for (int i = 0; i < round; i++) {               // show the sequence
      digitalWrite(LED[seq[i]], HIGH); delay(400);
      digitalWrite(LED[seq[i]], LOW);  delay(200);
    }
    flushButtons();
    for (int i = 0; i < round; i++) {               // player repeats it
      if (readButton(5000) != seq[i]) return false;
    }
    delay(500);
  }
  return true;
}

// ---------- Stage 2: Binary Code (Member A) ----------
bool playBinary() {
  for (int q = 0; q < 3; q++) {
    int n = random(1, 10);                          // 1..9
    pressCount = 0; countChanged = false;
    step = q + 1; shownLeds = "";
    for (int b = 0; b < 4; b++) shownLeds += String((n >> (3 - b)) & 1);
    pushState();
    flushButtons();
    while (true) {
      for (int b = 0; b < 4; b++) digitalWrite(LED[b], (n >> (3 - b)) & 1);
      int b = readButton(15000);
      if (b == -1) { allLeds(false); return false; }
      if (b == 1) {                                 // green = count
        pressCount++; countChanged = true; countAtMs = millis();
        Serial.printf("Green presses: %d\n", pressCount);
      }
      if (b == 3) break;                            // yellow = submit
    }
    allLeds(false);
    countChanged = false;
    Serial.printf("Submitted %d: %s\n", pressCount, pressCount == n ? "correct" : "wrong");
    if (pressCount != n) return false;
    beep(80); delay(300);
  }
  return true;
}

// ---------- Stage 3: Secret Combo (Member B) ----------
bool playCombo() {
  dialShowsTimer = false;
  step = 0; shownLeds = "";                         // never send the combo clues to the app
  pushState();
  for (int i = 0; i < 4; i++) {                     // dial shows each clue number
    dial.write(WEIGHT[combo[i]] * 20);              // 0-9 printed across 0-180 degrees
    delay(1500);
  }
  dialShowsTimer = true;
  flushButtons();
  for (int i = 0; i < 4; i++) {
    if (readButton(10000) != combo[i]) return false;
  }
  return true;
}

// ---------- game flow (shared) ----------
void startGame() {
  loadRoundSettings();
  lockBox();
  lives = 2; showLives();
  startMs = millis();
  state = STAGE_SIMON;
  step = 0; shownLeds = ""; pressCount = 0; countChanged = false;
  dialShowsTimer = true;
  updateDial();
  beep(300);                                        // one long "go" beep
  pushState();
}

void nextStage(State s) { state = s; step = 0; shownLeds = ""; pressCount = 0;beep(80); delay(80); beep(80); pushState(); }

void lose() {
  endMs = millis();
  state = LOST; lives = 0; showLives(); allLeds(false);
  dialShowsTimer = true;
  beep(1000);
  pushState();
}

void loseLife() {                                   // Member C
  lives--; showLives();
  beep(150); delay(70); beep(150); delay(70); beep(150);   // three fast "wrong" buzzes
  delay(150);                                       // gap before the fail buzz on the last life
  if (lives <= 0) lose(); else pushState();
}

void failStage() {
  if (!playing()) return;                           // stopped by the app
  if (timeUp()) lose(); else loseLife();
}

void unlockBox() {                                  // Member B: latch + victory show
  latch.write(OPEN_ANGLE);
  for (int k = 0; k < 3; k++)
    for (int i = 0; i < 4; i++) { allLeds(false); digitalWrite(LED[i], HIGH); beep(70); delay(80); }
  allLeds(false);
}

void win() {
  if (!playing()) return;
  endMs = millis();
  state = WON;
  unlockBox();
  uploadScore();
  pushState();
}

void resetGame() {
  state = IDLE; lives = 2; showLives(); allLeds(false);
  dial.write(0);
  if (digitalRead(REED) == LOW) lockBox();          // only lock a closed lid
  pushState();
}

void handleCommands() {
  if (cmdStart)  { cmdStart = false;  clearCommand(); if (!playing()) startGame(); }
  if (cmdUnlock) { cmdUnlock = false; clearCommand(); latch.write(OPEN_ANGLE); state = IDLE; allLeds(false); pushState(); }
  if (cmdReset)  { cmdReset = false;  clearCommand(); resetGame(); }
  if (cmdHint)   { cmdHint = false;   clearCommand();
                   if (playing()) { startMs -= hintPenaltyMs; beep(150); pushState(); } }
  if (cmdQuit)   { cmdQuit = false;   clearCommand();
                   if (playing()) { Serial.println("Player quit the round"); lose(); } }
}

// ---------- setup and loop ----------
void setup() {
  Serial.begin(115200);
  for (int i = 0; i < 4; i++) { pinMode(BTN[i], INPUT_PULLUP); pinMode(LED[i], OUTPUT); }
  for (int i = 0; i < 2; i++) pinMode(LIFE[i], OUTPUT);
  pinMode(BUZZER, OUTPUT);
  pinMode(REED, INPUT_PULLUP);

  latch.setPeriodHertz(50); latch.attach(LATCH_PIN, 500, 2400);
  dial.setPeriodHertz(50);  dial.attach(DIAL_PIN, 500, 2400);
  lockBox(); dial.write(0);
  selfTest();
  showLives();
  startButtons();
  randomSeed(esp_random());

  connectCloud();
  pushState();
}

void loop() {
#ifdef OFFLINE_MODE
  if (!playing() && digitalRead(BTN[1]) == LOW) {
    while (digitalRead(BTN[1]) == LOW) delay(5);
    delay(30);
    cmdStart = true;
  }
#endif
  handleCommands();
  switch (state) {
    case STAGE_SIMON:  if (playSimon())  { if (playing()) nextStage(STAGE_BINARY); } else failStage(); break;
    case STAGE_BINARY: if (playBinary()) { if (playing()) nextStage(STAGE_COMBO); }  else failStage(); break;
    case STAGE_COMBO:  if (playCombo())  win();                                      else failStage(); break;
    default: buttonTest(); syncTick(); delay(5); break;  // IDLE, WON, LOST: wait for the app
  }
}
