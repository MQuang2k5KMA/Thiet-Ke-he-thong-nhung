# Debounce IP cho MicroBlaze và AXI4-Lite

Custom IP lọc dội phím cho 4 nút nhấn trên kit Arty A7-35T. IP đồng bộ hóa tín hiệu đầu vào bằng hai flip-flop, chờ tín hiệu ổn định trong một khoảng thời gian cấu hình bằng generic, phát hiện sự kiện nhấn/thả, chốt cờ sự kiện và cung cấp giao tiếp AXI4-Lite cho phần mềm.

Ứng dụng Vitis đi kèm sử dụng MicroBlaze và AXI Interrupt Controller để nhận sự kiện từ IP, đọc trạng thái/cờ qua thanh ghi, xóa cờ theo cơ chế ghi-1-để-xóa và in kết quả lên terminal UART.

> **Phạm vi của phiên bản hiện tại:** mã nguồn trong repository triển khai **4 kênh `btn_raw[3:0]`** với các thanh ghi `CONTROL`, `STATE`, `PRESS` và `RELEASE`. Đây chưa phải phiên bản 8 kênh có các thanh ghi `RISE_EN`, `FALL_EN`, `FLAGS`, `CLEAR`, `INPUT`.

## Liên kết

- Repository: [MQuang2k5KMA/Thiet-Ke-he-thong-nhung](https://github.com/MQuang2k5KMA/Thiet-Ke-he-thong-nhung)
- Báo cáo PDF trong project: [`Debounce_ip/bao_cao/BcaoTKHTN_Debounce_ip.pdf`](Debounce_ip/bao_cao/BcaoTKHTN_Debounce_ip.pdf)
- Video và ảnh thực nghiệm: [Google Drive](https://drive.google.com/drive/folders/18Ul3ZYk_osjvnoTe2svskf6zS5DKgQMM)

## Chức năng

- Nhận 4 tín hiệu nút nhấn `btn_raw[3:0]`.
- Đồng bộ hóa đầu vào bằng mạch synchronizer hai tầng.
- Lọc dội độc lập cho từng kênh bằng bộ đếm.
- Phát hiện trạng thái ổn định và hai loại sự kiện:
  - `PRESS`: chuyển từ `0` sang `1`.
  - `RELEASE`: chuyển từ `1` về `0`.
- Chốt cờ `PRESS` và `RELEASE` cho đến khi phần mềm xóa.
- Xóa cờ theo cơ chế **W1C** (*write one to clear*).
- Phát tín hiệu `irq` mức cao khi cho phép IRQ và còn ít nhất một cờ sự kiện đang chốt.
- Điều khiển IP và đọc trạng thái qua AXI4-Lite 32-bit.
- Ứng dụng MicroBlaze xử lý sự kiện bằng interrupt service routine, đếm số lần nhấn và hiển thị thông tin trên UART.

## Cấu trúc thư mục

```text
.
├── README.md
└── Debounce_ip/
    ├── rtl/
    │   └── debounce_ip.vhd
    ├── ip_repo/
    │   └── debounce_ip_1_0/
    │       ├── component.xml
    │       ├── src/debounce_ip.vhd
    │       ├── hdl/debounce_ip_v1_0.vhd
    │       ├── hdl/debounce_ip_v1_0_S_AXI.vhd
    │       ├── bd/bd.tcl
    │       ├── xgui/debounce_ip_v1_0.tcl
    │       ├── drivers/debounce_ip_v1_0/
    │       └── example_designs/
    │           ├── bfm_design/
    │           └── debug_hw_design/
    ├── constraints/
    │   └── debounce.xdc
    ├── testbench/
    │   ├── debounce_core_tb.vhd
    │   └── debounce_vip_tb.sv
    ├── vitis/
    │   ├── helloworld.c
    │   ├── platform.c
    │   ├── platform.h
    │   ├── platform_config.h
    │   └── lscript.ld
    ├── block_design/
    └── bao_cao/
        └── BcaoTKHTN_Debounce_ip.pdf
```

### Ý nghĩa các thư mục

| Thư mục | Nội dung |
|---|---|
| `rtl/` | Mã VHDL của lõi `debounce_core`, gồm synchronizer, bộ đếm lọc dội, trạng thái ổn định và các xung sự kiện. |
| `ip_repo/` | Custom IP đã đóng gói cho Vivado IP Catalog, AXI wrapper, driver, metadata và các thiết kế ví dụ. |
| `constraints/` | Ràng buộc chân cho 4 nút nhấn trên Arty A7-35T. |
| `testbench/` | Testbench VHDL cho lõi lọc dội và testbench SystemVerilog dùng AXI VIP. |
| `vitis/` | Mã ứng dụng MicroBlaze, mã khởi tạo platform và linker script. |
| `bao_cao/` | Báo cáo PDF của project. |
| `block_design/` | Thư mục dành cho block design; phiên bản hiện tại không kèm file block design hoàn chỉnh. |

## Kiến trúc hoạt động

```text
btn_raw[3:0]
     │
     ▼
  2-FF synchronizer
     │
     ▼
 Bộ đếm lọc dội cho từng kênh
     │
     ├── btn_state[3:0]
     ├── press_pulse[3:0]   ──┐
     └── release_pulse[3:0] ─┤
                              ▼
                    Thanh ghi cờ PRESS/RELEASE
                              │
                    AXI4-Lite và tín hiệu irq
```

Khi `CONTROL.ENABLE = 0`, bộ đếm được đặt lại và trạng thái ổn định được xóa về `0`. Khi bật lại, mỗi đầu vào phải giữ giá trị mới đủ số chu kỳ `DEBOUNCE_CYCLES` thì IP mới chấp nhận thay đổi và tạo sự kiện tương ứng.

Generic mặc định:

```text
C_DEBOUNCE_CYCLES = 2 000 000
```

Với clock 100 MHz, giá trị này tương đương khoảng 20 ms. Thời gian thực tế phụ thuộc vào tần số clock kết nối vào `s_axi_aclk`.

## Bản đồ thanh ghi AXI4-Lite

Địa chỉ cơ sở được Vivado Address Editor cấp phát khi tạo block design. Mã Vitis không hard-code địa chỉ mà lấy từ macro được sinh trong `xparameters.h`:

```c
#define DEBOUNCE_BASEADDR XPAR_DEBOUNCE_IP_0_S_AXI_BASEADDR
```

Testbench AXI hiện tại dùng địa chỉ mẫu `0xC0000000`. Vì vậy cần kiểm tra lại địa chỉ trong Address Editor và `xparameters.h` sau mỗi lần tạo hardware platform; không nên mặc định dùng `0x40000000` nếu project chưa được cấp phát địa chỉ đó.

| Offset | Thanh ghi | Quyền | Mô tả |
|---:|---|:---:|---|
| `0x00` | `CONTROL` | RW | Bit `0`: `ENABLE`; bit `1`: `IRQ_EN`; các bit còn lại bằng `0`. |
| `0x04` | `STATE` | RO | `STATE[3:0]` là trạng thái đã lọc dội của 4 nút nhấn. |
| `0x08` | `PRESS` | RW1C | Cờ nhấn của từng kênh. Ghi `1` vào bit tương ứng để xóa cờ. |
| `0x0C` | `RELEASE` | RW1C | Cờ thả của từng kênh. Ghi `1` vào bit tương ứng để xóa cờ. |

Các bit `[3:0]` tương ứng với `btn_raw[3:0]`. Những bit cao hơn không được sử dụng cho trạng thái và cờ sự kiện.

### Ví dụ thao tác thanh ghi

```c
/* Bật debounce và cho phép IRQ */
Xil_Out32(DEBOUNCE_BASEADDR + 0x00, 0x00000003);

/* Đọc trạng thái ổn định */
u32 state = Xil_In32(DEBOUNCE_BASEADDR + 0x04) & 0x0F;

/* Đọc cờ nhấn và cờ thả */
u32 press   = Xil_In32(DEBOUNCE_BASEADDR + 0x08) & 0x0F;
u32 release = Xil_In32(DEBOUNCE_BASEADDR + 0x0C) & 0x0F;

/* Xóa cờ nhấn của BTN0 và BTN1 */
Xil_Out32(DEBOUNCE_BASEADDR + 0x08, 0x00000003);
```

Khi có sự kiện mới, phần cứng OR xung sự kiện vào cờ đang chốt. Vì vậy cờ không bị mất nếu phần mềm chưa đọc ngay sau thời điểm phát sinh sự kiện.

## Chân phần cứng

File [`Debounce_ip/constraints/debounce.xdc`](Debounce_ip/constraints/debounce.xdc) hiện ràng buộc 4 đầu vào như sau:

| Tín hiệu | Chân Arty A7-35T | I/O standard |
|---|---|---|
| `btn_raw[0]` | `D9` | `LVCMOS33` |
| `btn_raw[1]` | `C9` | `LVCMOS33` |
| `btn_raw[2]` | `B9` | `LVCMOS33` |
| `btn_raw[3]` | `B8` | `LVCMOS33` |

XDC hiện tại chỉ chứa ràng buộc cho 4 nút nhấn. Ràng buộc clock, LED hoặc các cổng top-level khác phải được bổ sung theo block design/top-level wrapper thực tế của hệ thống.

## Tạo và sử dụng IP trong Vivado

1. Tạo project cho đúng board FPGA, ví dụ Arty A7-35T.
2. Thêm `Debounce_ip/ip_repo` vào **Project Settings → IP → Repository**.
3. Chọn **Update IP Catalog** và kiểm tra IP `user:debounce_ip:1.0` xuất hiện trong catalog.
4. Tạo block design và thêm instance `debounce_ip`.
5. Kết nối:
   - `S_AXI` tới AXI interconnect/AXI SmartConnect.
   - `s_axi_aclk` tới clock hệ thống.
   - `s_axi_aresetn` tới reset AXI active-low.
   - `btn_raw[3:0]` tới bốn đầu vào nút nhấn.
   - `irq` tới AXI Interrupt Controller nếu sử dụng chương trình Vitis hiện tại.
6. Chạy **Validate Design**, gán địa chỉ trong **Address Editor**, thêm file XDC và tổng hợp/implementation.
7. Sinh bitstream và export hardware platform/XSA.

> Repository có các Tcl example trong `ip_repo/debounce_ip_1_0/example_designs/` cho thiết kế debug bằng `JTAG AXI` và thiết kế mô phỏng bằng `AXI VIP`. Repository hiện không chứa `scripts/build.tcl` hoặc `scripts/build_vitis.py`; quy trình tạo project và workspace cần thực hiện thủ công hoặc viết thêm script theo hệ thống cụ thể.

## Ứng dụng Vitis/MicroBlaze

File [`Debounce_ip/vitis/helloworld.c`](Debounce_ip/vitis/helloworld.c) thực hiện các bước chính:

1. Tắt IP trong lúc khởi tạo.
2. Khởi tạo `XIntc` và đăng ký `debounce_isr`.
3. Xóa các cờ `PRESS`/`RELEASE` đang chờ.
4. Bật debounce và nguồn IRQ bằng cách ghi `CONTROL = 0x03`.
5. Trong ISR:
   - đọc `PRESS`, `RELEASE`;
   - lưu sự kiện vào biến phần mềm;
   - cập nhật `STATE`;
   - ghi lại giá trị cờ để xóa theo W1C.
6. Trong vòng lặp chính, in sự kiện `PRESS`/`RELEASE`, trạng thái hiện tại và số lần nhấn lên UART.

### Yêu cầu phần cứng cho chương trình

- MicroBlaze.
- AXI interconnect kết nối MicroBlaze với IP.
- AXI Interrupt Controller có vector cho `debounce_ip`.
- UART được cấu hình làm STDOUT của BSP.
- `xparameters.h` phải chứa các macro tương ứng với instance trong block design, đặc biệt là:
  - `XPAR_DEBOUNCE_IP_0_S_AXI_BASEADDR`;
  - `XPAR_INTC_0_DEVICE_ID`;
  - `XPAR_INTC_0_DEBOUNCE_IP_0_VEC_ID`.

> Nếu `irq` chưa được nối tới AXI Interrupt Controller hoặc tên instance khác với các macro mà mã C đang dùng, cần sửa `helloworld.c` hoặc cấu hình lại block design trước khi build.

### UART

Tốc độ UART được quyết định bởi cấu hình peripheral/BSP. Với cấu hình UART thường dùng cho MicroBlaze, mở terminal theo thông số của platform, thường là **115200 baud, 8 data bits, no parity, 1 stop bit (8N1)**. File `platform.c` có nhánh cấu hình riêng cho `STDOUT_IS_16550`, vì vậy cần dùng đúng tốc độ đã khai báo trong hardware platform.

## Kiểm thử

### Testbench lõi VHDL

[`Debounce_ip/testbench/debounce_core_tb.vhd`](Debounce_ip/testbench/debounce_core_tb.vhd) kiểm tra:

- reset và trạng thái ban đầu;
- một xung dội ngắn của BTN0 không tạo trạng thái/cờ giả;
- nhấn và thả ổn định BTN0;
- nhấn/thả đồng thời BTN1–BTN3;
- tắt `enable` sẽ xóa trạng thái và không để lại xung sự kiện.

Testbench dùng `DEBOUNCE_CYCLES = 5` để rút ngắn thời gian mô phỏng và có các `assert`/thông báo `PASS` cho từng nhóm kiểm tra.

### Testbench AXI VIP

[`Debounce_ip/testbench/debounce_vip_tb.sv`](Debounce_ip/testbench/debounce_vip_tb.sv) kiểm tra giao tiếp AXI và logic IP theo các nhóm:

- ghi/đọc `CONTROL`;
- đọc trạng thái ban đầu;
- phát hiện nhấn BTN0 và kiểm tra cờ `PRESS`;
- xóa cờ `PRESS` bằng W1C;
- phát hiện thả BTN0 và kiểm tra cờ `RELEASE`;
- xóa cờ `RELEASE` bằng W1C;
- kiểm tra `irq` khi bật/tắt `IRQ_EN`.

Testbench này sử dụng các package/wrapper được Vivado sinh ra cho AXI VIP, nên cần chạy trong project Vivado đã tạo block design tương ứng; file `.sv` không phải testbench độc lập có thể biên dịch ngoài project đó.

### Ví dụ trình tự sự kiện

Với một kênh, trình tự tín hiệu có thể là:

```text
0 → 1 → 0
```

Sau mỗi lần tín hiệu giữ ổn định đủ thời gian lọc dội:

- `0 → 1` tạo xung nội bộ `press_pulse` và chốt bit `PRESS` tương ứng;
- `1 → 0` tạo xung nội bộ `release_pulse` và chốt bit `RELEASE` tương ứng;
- phần mềm đọc rồi ghi `1` vào bit tương ứng để xóa cờ.

## Kết quả và giới hạn hiện tại

- Lõi lọc dội, wrapper AXI4-Lite, thanh ghi cờ W1C và ngõ `irq` đã được triển khai trong mã nguồn.
- Custom IP có `component.xml`, driver và các Tcl example để đưa vào Vivado IP Catalog.
- Testbench VHDL bao phủ lọc dội, nhấn/thả, sự kiện đồng thời và trạng thái disable.
- Testbench AXI VIP bao phủ đọc/ghi thanh ghi, cờ sự kiện, W1C và enable IRQ.
- Ứng dụng Vitis hiện xử lý bằng interrupt, không phải polling thuần túy.
- Thiết kế hiện có 4 kênh đầu vào; muốn mở rộng lên 8 kênh cần thay đổi độ rộng `btn_raw`, synchronizer, bộ đếm, thanh ghi trạng thái/cờ, AXI wrapper, XDC và phần mềm.
- Địa chỉ base không cố định trong HDL; phải lấy từ Address Editor hoặc `xparameters.h` của platform được sinh.
- Workspace hiện không kèm log build Vivado, báo cáo timing/DRC, bitstream, XSA hoặc project Vitis hoàn chỉnh. Do đó README không khẳng định một giá trị WNS/WHS hay trạng thái DRC cụ thể cho một lần build.

## Bản quyền và ghi công

Project sử dụng các file mẫu/khung AXI và platform do Xilinx cung cấp trong IP packager/Vitis. Các file mã nguồn tự phát triển của project nằm trong thư mục `Debounce_ip/`.
