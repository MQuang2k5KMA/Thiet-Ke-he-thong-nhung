#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xil_exception.h"
#include "xintc.h"
#include "xstatus.h"

//==================================================
// DEBOUNCE IP
//==================================================
#define DEBOUNCE_BASEADDR XPAR_DEBOUNCE_IP_0_S_AXI_BASEADDR

#define REG_CONTROL  0x00
#define REG_STATE    0x04
#define REG_PRESS    0x08
#define REG_RELEASE  0x0C

//==================================================
// AXI INTERRUPT CONTROLLER
//==================================================
#define INTC_DEVICE_ID XPAR_INTC_0_DEVICE_ID

// Ten macro chinh xac lay tu xparameters.h
#define DEBOUNCE_INTR_ID XPAR_INTC_0_DEBOUNCE_IP_0_VEC_ID

//==================================================
// GLOBAL VARIABLES
//==================================================
XIntc InterruptController;

volatile u32 g_press_event = 0;
volatile u32 g_release_event = 0;
volatile u32 g_state = 0;
volatile u32 g_total_count = 0;
volatile u32 g_btn_count[4] = {0, 0, 0, 0};

//==================================================
// HAM HIEN THI TEN NUT
//==================================================

void print_button(u32 value, char *message)
{
    int i;

    for (i = 0; i < 4; i++)
    {
        if (value & (1U << i))
        {
            xil_printf("BTN%d %s\r\n", i, message);
        }
    }
}

//==================================================
// INTERRUPT SERVICE ROUTINE
//==================================================

void debounce_isr(void *CallbackRef)
{
    u32 press;
    u32 release;
    int i;

    (void)CallbackRef;

    // Doc cac co su kien
    press = Xil_In32(DEBOUNCE_BASEADDR + REG_PRESS) & 0x0F;

    release = Xil_In32(DEBOUNCE_BASEADDR + REG_RELEASE) & 0x0F;

    // Luu su kien PRESS
    if (press != 0)
    {
        g_press_event |= press;

        // Dem tung nut PRESS; mot ISR co the bao nhieu nut cung luc.
        g_total_count += ((press >> 0) & 1U)
                       + ((press >> 1) & 1U)
                       + ((press >> 2) & 1U)
                       + ((press >> 3) & 1U);

        for (i = 0; i < 4; i++)
        {
            if (press & (1U << i))
            {
                g_btn_count[i]++;
            }
        }

        // Xoa co PRESS bang W1C
        Xil_Out32(DEBOUNCE_BASEADDR + REG_PRESS, press);
    }

    // Luu su kien RELEASE
    if (release != 0)
    {
        g_release_event |= release;

        // Xoa co RELEASE bang W1C
        Xil_Out32(DEBOUNCE_BASEADDR + REG_RELEASE, release);
    }

    // Cap nhat trang thai hien tai
    g_state = Xil_In32(DEBOUNCE_BASEADDR + REG_STATE) & 0x0F;
}

//==================================================
// KHOI TAO INTERRUPT
//==================================================

int interrupt_init(void)
{
    int status;

    // Khoi tao AXI Interrupt Controller
    status = XIntc_Initialize(
        &InterruptController,
        INTC_DEVICE_ID
    );

    if (status != XST_SUCCESS)
        return XST_FAILURE;

    // Dang ky ISR
    status = XIntc_Connect(
        &InterruptController,
        DEBOUNCE_INTR_ID,
        (XInterruptHandler)debounce_isr,
        NULL
    );

    if (status != XST_SUCCESS)
        return XST_FAILURE;

    // Bat AXI Interrupt Controller
    status = XIntc_Start(
        &InterruptController,
        XIN_REAL_MODE
    );

    if (status != XST_SUCCESS)
        return XST_FAILURE;

    // Cho phep nguon ngat cua Debounce IP
    XIntc_Enable(
        &InterruptController,
        DEBOUNCE_INTR_ID
    );

    // Dang ky interrupt handler cho MicroBlaze
    Xil_ExceptionInit();

    Xil_ExceptionRegisterHandler(
        XIL_EXCEPTION_ID_INT,
        (Xil_ExceptionHandler)XIntc_InterruptHandler,
        &InterruptController
    );

    // Cho phep MicroBlaze nhan interrupt
    Xil_ExceptionEnable();

    return XST_SUCCESS;
}

//==================================================
// MAIN
//==================================================

int main(void)
{
    int status;
    u32 press;
    u32 release;
    u32 state;
    u32 total_count;
    u32 btn_count[4];
    int i;

    xil_printf("\r\n");
    xil_printf("================================\r\n");
    xil_printf("     DEBOUNCE INTERRUPT TEST\r\n");
    xil_printf("         ARTY A7-35T\r\n");
    xil_printf("================================\r\n");

    // Tat debounce va IRQ trong luc khoi tao
    Xil_Out32(DEBOUNCE_BASEADDR + REG_CONTROL, 0x00);

    status = interrupt_init();

    if (status != XST_SUCCESS)
    {
        xil_printf("Interrupt initialization FAILED!\r\n");
        return XST_FAILURE;
    }

    // Xoa cac co pending cu neu co
    Xil_Out32(DEBOUNCE_BASEADDR + REG_PRESS, 0x0F);
    Xil_Out32(DEBOUNCE_BASEADDR + REG_RELEASE, 0x0F);

    // Enable debounce va IRQ
    Xil_Out32(DEBOUNCE_BASEADDR + REG_CONTROL, 0x03);

    xil_printf("Interrupt initialization SUCCESS!\r\n");
    xil_printf("Debounce enabled: 20ms\r\n");
    xil_printf("Waiting for button events...\r\n");

    while (1)
    {
        // Lay va xoa cac su kien da duoc ISR ghi nhan
        // Tam khoa ngat de tranh tranh chap khi doc bien
        Xil_ExceptionDisable();

        press = g_press_event;
        release = g_release_event;
        state = g_state;
        total_count = g_total_count;
        for (i = 0; i < 4; i++)
        {
            btn_count[i] = g_btn_count[i];
        }

        g_press_event = 0;
        g_release_event = 0;

        Xil_ExceptionEnable();

        // Xu ly su kien PRESS
        if (press != 0)
        {
            xil_printf("\r\n[PRESS EVENT]\r\n");

            print_button(press, "PRESSED");

            xil_printf("STATE = %lu\r\n",
                       (unsigned long)state);
            xil_printf("TOTAL PRESS COUNT = %lu\r\n",
                       (unsigned long)total_count);
            for (i = 0; i < 4; i++)
            {
                xil_printf("BTN%d PRESS COUNT = %lu\r\n",
                           i, (unsigned long)btn_count[i]);
            }
        }

        // Xu ly su kien RELEASE
        if (release != 0)
        {
            xil_printf("\r\n[RELEASE EVENT]\r\n");

            print_button(release, "RELEASED");

            xil_printf("STATE = %lu\r\n",
                       (unsigned long)state);
        }
    }

    return 0;
}



