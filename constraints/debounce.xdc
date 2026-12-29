
## =====================================================
## DEBOUNCE IP - ARTY A7-35T
## 4 PUSH BUTTONS
## =====================================================

## BTN0 -> btn_raw[0]
set_property -dict { PACKAGE_PIN D9 IOSTANDARD LVCMOS33 } [get_ports {btn_raw_0[0]}]

## BTN1 -> btn_raw[1]
set_property -dict { PACKAGE_PIN C9 IOSTANDARD LVCMOS33 } [get_ports {btn_raw_0[1]}]

## BTN2 -> btn_raw[2]
set_property -dict { PACKAGE_PIN B9 IOSTANDARD LVCMOS33 } [get_ports {btn_raw_0[2]}]

## BTN3 -> btn_raw[3]
set_property -dict { PACKAGE_PIN B8 IOSTANDARD LVCMOS33 } [get_ports {btn_raw_0[3]}]
