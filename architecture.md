<img width="1156" height="732" alt="image" src="https://github.com/user-attachments/assets/37974427-cd9a-49db-ad25-ebd075ef9a17" /># 系統架構

[返回首頁](../README.md)

## 系統概覽
![Uploading image.png…]()


```text
                  UART：38400、8N1
  VB 電腦介面  <-------------------->  FPGA
                                          |
         按鈕 --------------------------> |
         類比輸入 --> FPGA 內部 XADC ---> |
                                          +--> LED
                                          +--> 七段顯示器
                                          +--> VGA 螢幕
```

- **VB 電腦端**：提供 COM 埠連線、模式選擇、控制畫面與監測資料顯示。
- **UART**：電腦送出模式與控制資料；ADC Monitor 模式下 FPGA 會回傳量測資料。
- **FPGA**：接收及解析資料，控制板上輸入／輸出，產生遊戲與待機 VGA 畫面。

## FPGA 模式

頂層為 [uart_demo.v](../uart_demo.v)。重置後處於 IDLE，可收到模式指令並進入 LED_TEST、SEG_TEST、CPU Monitor、ADC Monitor、Game1 或 Game2。

```text
IDLE --模式指令--> 對應功能模式
  ^                      |
  +----- 0xF0 或 0x00 ---+
```

`0xF0` 和 `0x00` 都使 FPGA 回到 IDLE；差別在於 VB 端分別維持或關閉序列埠。模式詳細指令見 [UART 協定](uart-protocol.md)。

## VB 操作流程

VB 的狀態流程由視窗切換與事件處理實現：

```text
Form1：選擇 COM 埠及鮑率
  └─ 連線成功 → Form2：選擇模式
                  └─ 傳送模式指令 → 功能視窗
                       ├─ 返回／關閉視窗 → 傳送 0xF0 → Form2
                       └─ 中斷連線 → 傳送 0x00、關閉序列埠 → Form1
```

在 Form2 也可中斷連線。成功寫入序列埠只代表資料已交給電腦端傳送，目前沒有 FPGA 確認回覆。

## 主要模組

| 模組 | 用途 |
| --- | --- |
| [uart_demo.v](../uart_demo.v) | 頂層、模式切換與 LED／七段效果控制 |
| [rx_top.v](../rx_top.v) | UART 接收 |
| [cpu_monitor.v](../cpu_monitor.v) | CPU 資料解析、顯示選擇與按鈕消抖 |
| [adc_monitor.v](../adc_monitor.v) | XADC 取樣、UART 傳送與 LED 級距 |
| [game1_tetris.v](../game1_tetris.v)、[game1_display.v](../game1_display.v) | 俄羅斯方塊邏輯與繪圖 |
| [game2_pacman.v](../game2_pacman.v)、[game2_display.v](../game2_display.v) | 吃豆人邏輯與繪圖 |
| [vga_standby.v](../vga_standby.v) | VGA 時序、DVD 待機與遊戲畫面輸出 |
| [Seg_Display.v](../Seg_Display.v) | 七段顯示器掃描及顯示效果 |

實際硬體腳位以 [EGo1.xdc](../EGo1.xdc) 與開發板文件為準。
