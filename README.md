# Debounce IP cho MicroBlaze và AXI4-Lite

Thiết kế custom IP lọc dội và phát hiện sự kiện nhấn/thả trên 4 nút nhấn. IP đồng bộ hóa tín hiệu, chốt cờ sự kiện, giao tiếp AXI4-Lite và phát IRQ. Ứng dụng Vitis trên MicroBlaze đọc cờ, xóa cờ và hiển thị kết quả qua UART.

## Nội dung

`rtl/`: mã VHDL của lõi debounce.

`ip_repo/`: custom IP, AXI wrapper và driver cho Vivado IP Catalog.

`constraints/`: gán chân 4 nút nhấn trên Arty A7-35T.

`testbench/`: testbench VHDL và AXI VIP.

`vitis/`: ứng dụng MicroBlaze và linker script.

`bao_cao/`: [báo cáo PDF](Debounce_ip/bao_cao/BcaoTKHTN_Debounce_ip.pdf).

Video và ảnh thực nghiệm: [Google Drive](https://drive.google.com/drive/folders/18Ul3ZYk_osjvnoTe2svskf6zS5DKgQMM). Mã nguồn: [GitHub](https://github.com/MQuang2k5KMA/Thiet-Ke-he-thong-nhung).

## Thanh ghi IP

Địa chỉ cơ sở do Vivado cấp phát và được lấy từ `xparameters.h`. Các bit `[3:0]` tương ứng 4 nút nhấn.

| Offset | Thanh ghi | Chức năng |
|---:|---|---|
| `0x00` | `CONTROL` | Bit 0 bật debounce, bit 1 cho phép IRQ. |
| `0x04` | `STATE` | Đọc trạng thái ổn định. |
| `0x08` | `PRESS` | Đọc/xóa cờ nhấn, ghi 1 để xóa. |
| `0x0C` | `RELEASE` | Đọc/xóa cờ thả, ghi 1 để xóa. |

`C_DEBOUNCE_CYCLES` mặc định là `2 000 000`, tương đương khoảng 20 ms với clock 100 MHz.

## Chạy trên kit

Thêm `Debounce_ip/ip_repo` vào Vivado IP Repository, đưa IP vào block design, kết nối AXI, clock, reset, `btn_raw[3:0]` và `irq` tới AXI Interrupt Controller. Thêm file XDC, tạo bitstream, export XSA và tạo application Vitis từ `vitis/helloworld.c`.

Chân nút nhấn: `btn_raw[0] = D9`, `btn_raw[1] = C9`, `btn_raw[2] = B9`, `btn_raw[3] = B8`. Mở UART theo cấu hình platform, thường là 115200 baud, 8N1.

## Kết quả

Custom IP đã được đóng gói cho Vivado IP Catalog. Testbench kiểm tra lọc dội, nhấn/thả, chốt/xóa cờ, giao tiếp AXI và IRQ. Ứng dụng Vitis xử lý sự kiện bằng interrupt và in trạng thái lên UART.

Phiên bản hiện tại có 4 kênh, chưa phải thiết kế 8 kênh với các thanh ghi `RISE_EN`, `FALL_EN`, `FLAGS`, `CLEAR`, `INPUT`. Repository chưa kèm script build, bitstream, XSA hoặc báo cáo timing/DRC cụ thể.
