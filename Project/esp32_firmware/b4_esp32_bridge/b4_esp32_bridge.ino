// b4_esp32_bridge.ino
// Group B4 retro console: Wi-Fi bridge on the Pmod ESP32 (Iko)
// handhelds <-> Wi-Fi (UDP port 4210) <-> ESP32 <-> UART <-> Nexys A7 (MicroBlaze)
// Packets as in Packet_Format_v1, the same frame on Wi-Fi and on the UART.

#include <WiFi.h>
#include <WiFiUdp.h>

// our own Wi-Fi network (demo only)
const char *WIFI_NAME = "B4-Console";
const char *WIFI_PASS = "qwerty12345";
const uint16_t UDP_PORT = 4210;
const IPAddress AP_IP(192, 168, 4, 1);   // fixed address of the ESP32, handhelds send here
const IPAddress AP_MASK(255, 255, 255, 0);

// UART to the board, Pmod J1 top row: pin 2 -> IO16 (we receive), pin 3 <- IO17 (we send)
const int BOARD_RX_PIN = 16;
const int BOARD_TX_PIN = 17;
const long BAUD = 115200;

const int LED_PIN = 12;              // LD0 on the Pmod, on while a handheld is connected
const unsigned long GONE_MS = 2000;  // a handheld is gone after 2 s without a packet

// packet format
const uint8_t START = 0xA5;
enum { INPUT_PKT = 1, STATE_PKT = 2, HELLO_PKT = 3, WELCOME_PKT = 4, PLAYERS_PKT = 5 };
const int MAX_PAYLOAD = 47;
const int MAX_FRAME = MAX_PAYLOAD + 4;   // 51 bytes

struct Handheld {
  bool used;
  IPAddress ip;
  uint16_t port;
  unsigned long lastSeen;
};
Handheld players[2];   // slot 0 = player 1, slot 1 = player 2

WiFiUDP udp;
HardwareSerial board(2);   // UART2 of the ESP32 goes to the Nexys

uint8_t rxBuf[128];   // bytes from the board that are not used yet
int rxCount = 0;


// ---------- packet helpers ----------

// is this length allowed for this type? (Packet_Format_v1)
bool lengthOk(uint8_t type, uint8_t len) {
  switch (type) {
    case INPUT_PKT:   return len == 5;
    case STATE_PKT:   return len >= 17 && len <= MAX_PAYLOAD && (len - 17) % 5 == 0;
    case HELLO_PKT:   return len <= 16;
    case WELCOME_PKT: return len == 1;
    case PLAYERS_PKT: return len == 1;
  }
  return false;   // unknown type
}

// XOR of type, length and all payload bytes
uint8_t checksumOf(const uint8_t *frame, uint8_t len) {
  uint8_t sum = 0;
  for (int i = 1; i < 3 + len; i++) sum ^= frame[i];
  return sum;
}

// builds a frame, returns how many bytes it has
int makeFrame(uint8_t type, const uint8_t *payload, uint8_t len, uint8_t *frame) {
  frame[0] = START;
  frame[1] = type;
  frame[2] = len;
  memcpy(frame + 3, payload, len);
  frame[3 + len] = checksumOf(frame, len);
  return len + 4;
}

// is this one complete, correct frame? (on Wi-Fi every datagram is one frame)
bool frameOk(const uint8_t *frame, int n) {
  if (n < 4 || frame[0] != START) return false;
  uint8_t type = frame[1], len = frame[2];
  if (!lengthOk(type, len) || n != len + 4) return false;
  return frame[3 + len] == checksumOf(frame, len);
}


// ---------- players ----------

int findPlayer(IPAddress ip, uint16_t port) {
  for (int i = 0; i < 2; i++)
    if (players[i].used && players[i].ip == ip && players[i].port == port) return i;
  return -1;
}

// tells the board who is connected: bit 0 = player 1, bit 1 = player 2
void sendPlayers() {
  uint8_t mask = 0;
  for (int i = 0; i < 2; i++)
    if (players[i].used) mask |= 1 << i;
  uint8_t frame[5];
  int n = makeFrame(PLAYERS_PKT, &mask, 1, frame);
  board.write(frame, n);
  digitalWrite(LED_PIN, mask ? HIGH : LOW);
  Serial.printf("PLAYERS -> board: P1 %s, P2 %s\n", (mask & 1) ? "on" : "off", (mask & 2) ? "on" : "off");
}

void sendWelcome(int slot) {
  uint8_t number = slot + 1;
  uint8_t frame[5];
  int n = makeFrame(WELCOME_PKT, &number, 1, frame);
  udp.beginPacket(players[slot].ip, players[slot].port);
  udp.write(frame, n);
  udp.endPacket();
}

// frees the slot of a handheld that went quiet
void checkTimeouts() {
  bool changed = false;
  for (int i = 0; i < 2; i++) {
    if (players[i].used && millis() - players[i].lastSeen > GONE_MS) {
      players[i].used = false;
      changed = true;
      Serial.printf("P%d timed out\n", i + 1);
    }
  }
  if (changed) sendPlayers();
}


// ---------- Wi-Fi side: handhelds -> board ----------

void handleWifi() {
  while (udp.parsePacket() > 0) {   // there can be several datagrams waiting
    uint8_t frame[MAX_FRAME + 1];
    int n = udp.read(frame, sizeof(frame));
    if (!frameOk(frame, n)) continue;   // broken or wrong size: drop it

    IPAddress ip = udp.remoteIP();
    uint16_t port = udp.remotePort();
    int slot = findPlayer(ip, port);
    uint8_t type = frame[1];

    if (type == HELLO_PKT) {
      if (slot < 0) {   // new handheld: give it the first free slot
        for (int i = 0; i < 2 && slot < 0; i++)
          if (!players[i].used) slot = i;
        if (slot < 0) continue;   // already 2 players, ignore it
        players[slot].used = true;
        players[slot].ip = ip;
        players[slot].port = port;
        players[slot].lastSeen = millis();
        Serial.printf("P%d joined: %.*s (%s)\n", slot + 1, (int)frame[2], (const char *)(frame + 3), ip.toString().c_str());
        sendPlayers();
      }
      players[slot].lastSeen = millis();
      sendWelcome(slot);   // answer every HELLO, the app repeats it until it gets one
    }
    else if (type == INPUT_PKT && slot >= 0) {
      players[slot].lastSeen = millis();
      frame[3] = slot + 1;                 // the ESP32 decides the player number
      frame[8] = checksumOf(frame, 5);     // fix the checksum after that change
      board.write(frame, 9);
    }
    // anything else from Wi-Fi is not meant for us
  }
}


// ---------- board side: board -> handhelds ----------

void dropBytes(int n) {
  memmove(rxBuf, rxBuf + n, rxCount - n);
  rxCount -= n;
}

void sendToHandhelds(const uint8_t *frame, int n) {
  for (int i = 0; i < 2; i++) {
    if (!players[i].used) continue;
    udp.beginPacket(players[i].ip, players[i].port);
    udp.write(frame, n);
    udp.endPacket();
  }
}

void handleBoard() {
  while (board.available()) {
    if (rxCount == (int)sizeof(rxBuf)) dropBytes(1);   // never overflow
    rxBuf[rxCount++] = board.read();
  }

  // a 0xA5 alone means nothing: type, length and checksum must fit too.
  // if not, drop only the first byte and look for the next 0xA5
  while (rxCount > 0) {
    if (rxBuf[0] != START) { dropBytes(1); continue; }
    if (rxCount < 3) break;                              // wait for type and length
    uint8_t type = rxBuf[1], len = rxBuf[2];
    if (!lengthOk(type, len)) { dropBytes(1); continue; }
    if (rxCount < len + 4) break;                        // wait for the rest
    if (rxBuf[3 + len] != checksumOf(rxBuf, len)) { dropBytes(1); continue; }

    if (type == STATE_PKT) sendToHandhelds(rxBuf, len + 4);
    dropBytes(len + 4);
  }
}


// ---------- start and main loop ----------

void setup() {
  Serial.begin(115200);   // UART0 = J2 header: debug text to the PC through the Pmod USBUART
  board.begin(BAUD, SERIAL_8N1, BOARD_RX_PIN, BOARD_TX_PIN);
  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);

  WiFi.mode(WIFI_AP);
  WiFi.softAPConfig(AP_IP, AP_IP, AP_MASK);   // set 192.168.4.1 ourselves, not just rely on the default
  WiFi.softAP(WIFI_NAME, WIFI_PASS);
  udp.begin(UDP_PORT);

  Serial.printf("B4 bridge ready: Wi-Fi %s, IP %s, UDP port %d\n",
                WIFI_NAME, WiFi.softAPIP().toString().c_str(), UDP_PORT);
  sendPlayers();   // tell the board that nobody is connected yet
}

void loop() {
  handleWifi();
  handleBoard();
  checkTimeouts();
}
