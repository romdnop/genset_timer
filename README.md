# About

A simple device to shut off fuel hour meter in case the engine is not running.

| Feature         | Behavior                                                |
| --------------- | ------------------------------------------------------- |
| GPIO Inputs     | SR1, SR2, TB1                                           |
| GPIO Output     | RL1 (relay)                                             |
| Software timers | SRS_COUNT, RELAY_COUNT, TB1_COUNT                       |
| Periodic Tick   | ~1 second                                               |
| Startup Check   | SR1/SR2 sensors; relay turned on                        |
| Work Mode       | Enabled when TB1 condition met                          |
| Fault Condition | Sensor timeout or relay timeout → RL1 off, loop forever |
| Interrupt       | Timer0 overflow → decrements TIMER_COUNT                |

# Compilation

MPLAB IDE 8.92 is recommended, can be used together with WinXP virtual machine.

# Other

From some of the MCUs there were OSCAL values backed up in the original project, although, not quite sure how important this information is: 0x3434 and 0x3444
