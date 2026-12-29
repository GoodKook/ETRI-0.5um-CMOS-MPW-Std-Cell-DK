/*
  tetris_game_system_U8G2_IRQ.ino
  for SH1106(1.3")
    Using Universal 8bit Graphics Library (https://github.com/olikraus/u8g2/)

  MyChip-on-MyDesk
  https://groups.google.com/g/mychip-on-mydesk
*/

#include <Arduino.h>
#include <U8g2lib.h>
#include <Wire.h> // Hardware I2C

#ifdef PWM_PI_PICO
U8G2_SSD1306_128X64_NONAME_F_HW_I2C u8g2(U8G2_R0, /* reset=*/ U8X8_PIN_NONE);
#else
U8G2_SH1106_128X64_NONAME_1_HW_I2C u8g2(U8G2_R0, /* reset=*/ U8X8_PIN_NONE);
#endif

#define SCREEN_WIDTH  128
#define SCREEN_HEIGHT 64
#define SCREEN_W_BYTE (SCREEN_WIDTH/8)  // 16
unsigned char TableBMP[SCREEN_W_BYTE*SCREEN_HEIGHT];

#include "MyGames_pin_mapping.h"

// PWM for Clock generator -----------------------
#define _PWM_LOGLEVEL_    3
#include "RP2040_PWM.h"
RP2040_PWM* PWM_Instance; //creates pwm instance
float frequency = 50000; //  Freq
float dutyCycle = 50;     //  Duty in %

void u8g2_prepare(void)
{
    u8g2.setFont(u8g2_font_6x10_tf);
    u8g2.setFontRefHeightExtendedText();
    u8g2.setDrawColor(1);
    u8g2.setFontPosTop();
    u8g2.setFontDirection(0);
}

//---------------------------------------------------------------
int cnt_p_tick = 0;
int nFrame = 0;
int nTry = 0;

void setup(void)
{
  // Pin Mode setup --------------------------------------
  pinMode(PIN_CLK, OUTPUT);
  pinMode(PIN_RST_N, OUTPUT);
  pinMode(PIN_BTN_UP, OUTPUT);
  pinMode(PIN_BTN_DOWN, OUTPUT);
  pinMode(PIN_BTN_LEFT, OUTPUT);
  pinMode(PIN_BTN_RIGHT, OUTPUT);

  pinMode(PIN_V_SYNC, INPUT_PULLDOWN);
  pinMode(PIN_PIXEL_DATA, INPUT_PULLDOWN);
  pinMode(PIN_GAME_OVER, INPUT_PULLDOWN);
  pinMode(PIN_CLEARED_LINES_0, INPUT_PULLDOWN);
  pinMode(PIN_CLEARED_LINES_1, INPUT_PULLDOWN);
  pinMode(PIN_CLEARED_LINES_2, INPUT_PULLDOWN);
  pinMode(PIN_UPDATE_SCORE, INPUT_PULLDOWN);
  pinMode(PIN_CLK_O, INPUT_PULLDOWN);

  // Initial value -----------------------------------------
  digitalWrite(PIN_CLK, LOW);
  digitalWrite(PIN_RST_N, LOW);  // Reset
  digitalWrite(PIN_BTN_UP, LOW);
  digitalWrite(PIN_BTN_DOWN, LOW);
  digitalWrite(PIN_BTN_LEFT, LOW);
  digitalWrite(PIN_BTN_RIGHT, LOW);
  
  // OLED Driver -------------------------------------------
  u8g2.begin();

  u8g2.firstPage();  
  do {
    u8g2_prepare();
    u8g2.drawStr(0, 0, "MyChip-on-MyDesk");
    u8g2.drawStr(0,12, "MyChip Games");
    u8g2.drawStr(0,24, "Tertris 7-Types");
    u8g2.drawStr(0,36, ">> Press Start Button");
  } while( u8g2.nextPage() );

  // Serial Port --------------------------------------------
  pinMode(LED_BUILTIN, OUTPUT);
  Serial.begin(UART_BPS);
  while (!Serial)
  {
    digitalWrite(LED_BUILTIN, HIGH);
    delay(1000);
    digitalWrite(LED_BUILTIN, LOW);
    delay(1000);
  }

  // PWM for Clock generator----------------------------
  PWM_Instance = new RP2040_PWM(PIN_CLK, frequency, dutyCycle);

  // Attach the interrupt to the pin
  attachInterrupt(digitalPinToInterrupt(PIN_CLK_O), handlerCLK_O, RISING);

  digitalWrite(PIN_RST_N, HIGH); // Release Reset
}

void loop(void)
{
  PWM_Instance->setPWM(PIN_CLK, frequency, dutyCycle);
  int rxData = 0;

  while(true)
  {
    if (Serial.available())
    {
      rxData = Serial.read();

// Emulation Transactor -------------------------------
// DUT's input bitmap                DUT's output bitmap
//      +---+-+-+-+-+-+-+                +-+-+-----+-+-+-+
//  [0] |7 6|5|4|3|2|1|0|            [0] |7|6|5 4 3|2|1|0|
//      +---+-+-+-+-+-+-+                +-+-+-----+-+-+-+
//           | | | | | |                  | |   |   | | |
//           | | | | | +---btn_right      | |   |   | | +---pixel_data
//           | | | | +---btn_left         | |   |   | +---v_sync
//           | | | +---btn_down           | |   |   +---game_over
//           | | +---btn_up               | |   +---cleared_lines[2:0]
//           | +---rst_n                  | +---update_score
//           +---clk                      +---clk_o
//
      digitalWrite(PIN_RST_N,     (rxData & 0x10)? HIGH : LOW);
      digitalWrite(PIN_BTN_UP,    (rxData & 0x08)? HIGH : LOW);
      digitalWrite(PIN_BTN_DOWN,  (rxData & 0x04)? HIGH : LOW);
      digitalWrite(PIN_BTN_LEFT,  (rxData & 0x02)? HIGH : LOW);
      digitalWrite(PIN_BTN_RIGHT, (rxData & 0x01)? HIGH : LOW);
    }
  }
}

// Interrupt Handlers -----------------------------------------------------
bool bUpdateBuffer = false;
uint16_t cnt = 0, score = 0;
bool game_over = false;

void handlerCLK_O(void)
{
  bool pixel_data   = digitalRead(PIN_PIXEL_DATA)? true:false;
  bool v_sync       = digitalRead(PIN_V_SYNC)? true:false;
  int8_t cleared_lines = (digitalRead(PIN_CLEARED_LINES_2)? 0x04:0x00)|
                         (digitalRead(PIN_CLEARED_LINES_1)? 0x02:0x00)|
                         (digitalRead(PIN_CLEARED_LINES_0)? 0x01:0x00);
  bool update_score = digitalRead(PIN_UPDATE_SCORE)? true:false;

  if (v_sync)
  {
    cnt = 0;
    game_over = digitalRead(PIN_GAME_OVER)? true:false;
    bUpdateBuffer = true;
  }

  if (update_score)
  {
    if (cleared_lines)
      score += (uint16_t)cleared_lines * 100;
    else
      score += 10;
  }

  uint16_t lcd_x = cnt%SCREEN_WIDTH;
  uint16_t lcd_y = cnt/SCREEN_WIDTH;

  uint16_t  address = (lcd_y*SCREEN_W_BYTE)+lcd_x/8;
  if(!(lcd_x%8))  TableBMP[address] = 0x00;

  if (pixel_data) // Pixel On
    TableBMP[address] |= (uint8_t)(0x80>>(lcd_x%8));
  else            // Pixel Off
    TableBMP[address] &= ~(0x80>>(lcd_x%8));
  cnt++;
}

//--------------------------------------------------------------------
// Multi-Core:
void setup1(void)
{
}

char szBuff[16];
void loop1()
{
  //static uint16_t nLine = 0;

  if (bUpdateBuffer)
  {
    //psce.disp_print(0, nLine, (char*)"Draw BMP");
    //nLine += 8;

    u8g2.clearBuffer();
    u8g2.setBitmapMode(false);  // Solid
    u8g2.drawBitmap(0, 0, SCREEN_WIDTH/8, SCREEN_HEIGHT, TableBMP); // 8-pixels per a byte

    u8g2.setFontMode(1);      // 1 = 투명 배경
    u8g2.setDrawColor(1);     // 1 = 켜짐(흰색), 0 = 꺼짐(검은색), 2 = 반전(XOR)
    u8g2.setFont(u8g2_font_6x10_tr);
  
    snprintf(szBuff, sizeof(szBuff), "Score:%05d", score);
    u8g2.drawStr(54, 45, szBuff);

    if (game_over)
      u8g2.drawStr(54, 55, "Game Over");

    u8g2.sendBuffer();

    bUpdateBuffer = false;
  }
}
