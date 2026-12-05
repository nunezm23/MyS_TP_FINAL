#include "spi_axis.h"
#include "xllfifo.h"
#include "xparameters.h"
#include "xstatus.h"

#define POLL_LIMIT 1000000U

static XLlFifo fifo;

SpiAxisStatus spi_axis_init(void)
{
    XLlFifo_Config *config = XLlFfio_LookupConfig(XPAR_AXI_FIFO_0_DEVICE_ID);

    if (config == NULL ||
        XLlFifo_CfgInitialize(&fifo, config, config->BaseAddress) != XST_SUCCESS) {
        return SPI_AXIS_CONFIG_ERROR;
    }
    XLlFifo_IntDisable(&fifo, XLLF_INT_ALL_MASK);
    XLlFifo_IntClear(&fifo, XLLF_INT_ALL_MASK);
    return SPI_AXIS_OK;
}

SpiAxisStatus spi_axis_send(const uint8_t *bytes, size_t length)
{
    unsigned int poll;
    size_t index;

    if (length == 0U || length > SPI_AXIS_MAX_BYTES) {
        return SPI_AXIS_BAD_LENGTH;
    }
    XLlFifo_IntClear(&fifo, XLLF_INT_TC_MASK);
    for (poll = 0; poll < POLL_LIMIT; ++poll) {
        if ((XLlFifo_Status(&fifo) & XLLF_INT_TXERROR_MASK) != 0U) {
            return SPI_AXIS_FIFO_ERROR;
        }
        if (XLlFifo_iTxVacancy(&fifo) >= length) {
            break;
        }
    }
    if (poll == POLL_LIMIT) {
        return SPI_AXIS_TIMEOUT;
    }

    for (index = 0; index < length; ++index) {
        XLlFifo_TxPutWord(&fifo, (u32)bytes[index]);
    }
    /* TLR cuenta bytes de FIFO, cuatro por cada byte SPI. */
    XLlFifo_iTxSetLen(&fifo, (u32)(4U * length));

    for (poll = 0; poll < POLL_LIMIT; ++poll) {
        u32 status = XLlFifo_Status(&fifo);
        if ((status & XLLF_INT_TXERROR_MASK) != 0U) {
            return SPI_AXIS_FIFO_ERROR;
        }
        if ((status & XLLF_INT_TC_MASK) != 0U) {
            XLlFifo_IntClear(&fifo, XLLF_INT_TC_MASK);
            return SPI_AXIS_OK;
        }
    }
    return SPI_AXIS_TIMEOUT;
}
