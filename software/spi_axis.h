#ifndef SPI_AXIS_H
#define SPI_AXIS_H

#include <stddef.h>
#include <stdint.h>

#define SPI_AXIS_MAX_BYTES 32U

typedef enum {
    SPI_AXIS_OK,
    SPI_AXIS_CONFIG_ERROR,
    SPI_AXIS_BAD_LENGTH,
    SPI_AXIS_FIFO_ERROR,
    SPI_AXIS_TIMEOUT
} SpiAxisStatus;

SpiAxisStatus spi_axis_init(void);
SpiAxisStatus spi_axis_send(const uint8_t *bytes, size_t length);

#endif
