#include "spi_axis.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xstatus.h"
#include "xuartps.h"

static const uint8_t test_pattern[] = {0xA5, 0x3C, 0x42, 0x96};
static XUartPs uart;

static int init_uart(void)
{
    XUartPs_Config *config = XUartPs_LookupConfig(XPAR_PS7_UART_0_DEVICE_ID);
    XUartPsFormat format = {
        115200U, XUARTPS_FORMAT_8_BITS, XUARTPS_FORMAT_NO_PARITY,
        XUARTPS_FORMAT_1_STOP_BIT
    };

    if (config == NULL ||
        XUartPs_CfgInitialize(&uart, config, config->BaseAddress) != XST_SUCCESS) {
        return XST_FAILURE;
    }
    return XUartPs_SetDataFormat(&uart, &format);
}

/* Devuelve la longitud, o -1 después de consumir una línea inválida. */
static int read_line(uint8_t *line, size_t capacity)
{
    static int skip_lf;
    size_t length = 0U;
    int invalid = 0;

    for (;;) {
        uint8_t ch;
        if (XUartPs_Recv(&uart, &ch, 1U) == 0U) {
            continue;
        }
        if (skip_lf && ch == '\n') {
            skip_lf = 0;
            continue;
        }
        skip_lf = (ch == '\r');
        if (ch == '\r' || ch == '\n') {
            xil_printf("\r\n");
            return invalid ? -1 : (int)length;
        }
        if (ch < 0x20U || ch > 0x7EU || length == capacity) {
            invalid = 1;
        } else {
            line[length++] = ch;
            XUartPs_SendByte(uart.Config.BaseAddress, ch);
        }
    }
}

static int hex_digit(uint8_t ch)
{
    if (ch >= '0' && ch <= '9') {
        return ch - '0';
    }
    if (ch >= 'A' && ch <= 'F') {
        return ch - 'A' + 10;
    }
    if (ch >= 'a' && ch <= 'f') {
        return ch - 'a' + 10;
    }
    return -1;
}

static int send_bytes(const uint8_t *bytes, size_t length)
{
    SpiAxisStatus status = spi_axis_send(bytes, length);
    if (status != SPI_AXIS_OK) {
        xil_printf("FIFO TX error %d\r\n", (int)status);
        return XST_FAILURE;
    }
    xil_printf("AXIS TX complete (%d bytes); verify SPI with ILA.\r\n", (int)length);
    return XST_SUCCESS;
}

int main(void)
{
    uint8_t line[SPI_AXIS_MAX_BYTES];

    if (init_uart() != XST_SUCCESS) {
        return XST_FAILURE;
    }
    if (spi_axis_init() != SPI_AXIS_OK) {
        xil_printf("FIFO initialization error.\r\n");
        return XST_FAILURE;
    }
    xil_printf("Startup test: A5 3C 42 96\r\n");
    if (send_bytes(test_pattern, sizeof(test_pattern)) != XST_SUCCESS) {
        return XST_FAILURE;
    }

    for (;;) {
        int length;
        xil_printf("\r\nAXIS TO SPI - FINAL PROJECT\r\n\r\n"
                   "1. Run automatic transmission test\r\n"
                   "2. Send hexadecimal byte\r\n"
                   "3. Send ASCII string\r\n> ");
        length = read_line(line, 1U);
        if (length != 1) {
            xil_printf("Select 1, 2 or 3.\r\n");
            continue;
        }
        switch (line[0]) {
        case '1':
            if (send_bytes(test_pattern, sizeof(test_pattern)) != XST_SUCCESS) {
                return XST_FAILURE;
            }
            break;
        case '2': {
            int high, low;
            uint8_t value;
            xil_printf("Two hexadecimal digits: ");
            length = read_line(line, 2U);
            high = length == 2 ? hex_digit(line[0]) : -1;
            low = length == 2 ? hex_digit(line[1]) : -1;
            if (high < 0 || low < 0) {
                xil_printf("Expected exactly two hexadecimal digits.\r\n");
                break;
            }
            value = (uint8_t)(16 * high + low);
            if (send_bytes(&value, 1U) != XST_SUCCESS) {
                return XST_FAILURE;
            }
            break;
        }
        case '3':
            xil_printf("ASCII string (1-32 characters): ");
            length = read_line(line, sizeof(line));
            if (length <= 0) {
                xil_printf("Expected 1-32 printable ASCII characters.\r\n");
                break;
            }
            if (send_bytes(line, (size_t)length) != XST_SUCCESS) {
                return XST_FAILURE;
            }
            break;
        default:
            xil_printf("Select 1, 2 or 3.\r\n");
            break;
        }
    }
}
