# FPGA UART 多功能互動系統

本專題結合 FPGA 與 Visual Basic Windows Forms 介面，透過 UART 進行資料傳輸，整合硬體控制、電腦資訊監測、類比訊號監測及 VGA 遊戲。

## 功能

| 模式 | 功能 |
| --- | --- |
| LED_TEST | 控制八顆 LED，以及調整另一組跑馬燈的速度與方向 |
| SEG_TEST | 輸入四位十六進位數字，並提供七段顯示器流水及倒數效果 |
| CPU Monitor | 顯示 CPU 與系統資訊，透過實體按鈕選擇七段顯示的項目 |
| ADC Monitor | 讀取類比訊號，於電腦顯示數值與顏色變化，並以 LED 顯示級距 |
| Game1 | 使用實體按鈕操作俄羅斯方塊 |
| Game2 | 使用實體方向鍵操作吃豆人 |

非遊戲模式的 VGA 畫面顯示 DVD 彈跳待機動畫。

## 系統需求

- FPGA：專案設定為 `xc7a35tcsg324-1`，使用 100 MHz 時脈及 [EGo1.xdc](EGo1.xdc) 的腳位配置。
- 螢幕及連接線：支援 VGA 輸入。
- FPGA 開發工具：Vivado；目前專案使用 Vivado 2024.2。
- 電腦端：64 位元 Windows、.NET Framework 4.7.2 或更新版本，以及序列埠驅動程式。
- VB 建置工具：Visual Studio、.NET 桌面開發工具、.NET Framework 4.7.2 targeting pack，以及專案所需 NuGet 套件。
- CPU 監測依賴 LibreHardwareMonitor 與 Windows 管理資訊；部分資料可能受硬體、權限或系統環境影響而無法讀取。

## 快速開始

1. 在 Vivado 開啟 [Final_project_PL.xpr](Final_project_PL.xpr)，確認頂層為 `uart_demo`、器件與腳位符合實際開發板。
2. 重新執行 synthesis、implementation 和 Generate Bitstream，檢查時序與 DRC，再將產生的 bitstream 燒錄至 FPGA。
3. 建置或執行 VB 程式，連接 FPGA 的 UART，選擇正確 COM 埠及 **38400** 鮑率。
4. 在模式選擇畫面選擇功能；詳細步驟請參考[操作指南](docs/user-guide.md)。

> UART 設定為 38400、8N1；完整格式見 [UART 協定]([docs/uart-protocol.md](https://github.com/davidfathers119/-FPGA-UART-/blob/main/uart-protocol.md))。連接 ADC 類比訊號前，請先確認開發板接法及允許電壓。

## 文件

- [系統架構與狀態流程](docs/architecture.md)
- [UART 通訊協定](docs/uart-protocol.md)
- [功能與操作指南](docs/user-guide.md)

## 目前專案位置

本文件位於 FPGA 專案資料夾，與 [uart_demo.v](uart_demo.v)、[Final_project_PL.xpr](Final_project_PL.xpr) 同層。VB 專案目前位於同一上層目錄下的 `Final_project/Final_project/`，不在此 FPGA 資料夾內。

若要將完整系統放進同一個 GitHub repository，請一併納入 VB 專案原始碼、資源檔與套件設定；搬移後需確認 Vivado 和 Visual Studio 的相對路徑及 NuGet 還原是否正常。不要只上傳此 FPGA 資料夾後，宣稱 repository 已包含 VB 程式。

## 驗證狀態

目前已執行功能模擬與 Vivado 時序檢查；Game2 及整合系統仍需在實際開發板上確認。生成的 bitstream 只對應當次建置的來源與約束，修改後應重新建置。

## 第三方素材與授權

Game2 的迷宮與角色圖案改編自 Pacman-on-FPGA，原作者與 MIT 授權條款見 [GAME2_LICENSE.txt](GAME2_LICENSE.txt)。其他外部專案、套件及素材在公開或散布前，也應分別確認授權與保留必要聲明；Game2 的授權不代表整個系統已採用相同授權。
