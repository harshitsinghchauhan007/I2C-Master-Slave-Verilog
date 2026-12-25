# I2C Master-Slave Communication Using Verilog

## Overview

This project implements an I2C (Inter-Integrated Circuit) Master and Slave using Verilog HDL.

The design follows the NXP I2C-bus specification and supports Standard-mode communication at 100 kHz. The Master and Slave are implemented as separate RTL modules and verified together through simulation using a Verilog testbench.

## Features

- I2C Master and Slave implemented in Verilog HDL.
- Standard-mode communication (100 kHz).
- 7-bit slave addressing.
- Master write and read operations.
- ACK/NACK response handling.
- START and STOP condition generation.
- Open-drain SDA and SCL interface.
- Integrated Master-Slave simulation.

## Tools Used

- Verilog HDL
- Xilinx Vivado 2019.1
- Behavioral Simulation

## Project Structure

```text
I2C-Master-Slave-Verilog/
├── RTL/
│   ├── i2c_master.v
│   └── i2c_slave.v
├── Testbench/
│   └── i2c_master_tb.v
├── Simulation/
│   └── i2c_waveform.png
├── Documentation/
└── README.md
```

## Verification

The integrated Master-Slave design was tested using the following scenarios:

| Test | Description | Result |
|---|---|---|
| 1 | Write operation | PASS |
| 2 | Read operation | PASS |
| 3 | Wrong slave address | PASS (NACK detected) |

### Simulation Results

The design was verified through behavioral simulation in Vivado.

See the waveform screenshot in the `Simulation` directory.

## Reference

NXP Semiconductors – UM10204, I2C-bus specification and user manual.
