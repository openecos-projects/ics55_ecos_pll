# ICS55 ECOS PLL

This repository provides the public integration views for the `PLL_TOP` hard macro in the ICS55 55 nm process.

Version: `PLL_V02p2`

License: to be determined.

## Package contents

```text
README.md
verilog/PLL_TOP.behavioral.v
verilog/PLL_TOP.blackbox.v
lef/PLL_TOP.lef
cdl/PLL_TOP.cdl
lib/PLL_TOP_min.lib
lib/PLL_TOP_typ.lib
lib/PLL_TOP_max.lib
```

Use the behavioral Verilog model for functional simulation, the blackbox model for synthesis and netlist elaboration, LEF for placement and routing, and Liberty for cell and pin information.

For layout versus schematic (LVS) checks, use [`cdl/PLL_TOP.cdl`](cdl/PLL_TOP.cdl) as the reference netlist. When instantiating the PLL in CDL, follow the pin order in `.SUBCKT PLL_TOP`, which differs from the Verilog port order.

The three Liberty files describe these operating conditions:

| File | Condition | Voltage | Temperature |
| --- | --- | ---: | ---: |
| `PLL_TOP_min.lib` | `ics55_min` | 1.32 V | -40 C |
| `PLL_TOP_typ.lib` | `ics55_typ` | 1.20 V | 25 C |
| `PLL_TOP_max.lib` | `ics55_max` | 1.08 V | 125 C |

These Liberty views contain cell and pin data but no timing arcs. They are therefore insufficient for OpenROAD `sizer` or signoff timing; those flows need a characterized PLL timing model and generated-clock constraints.

## Interface

The blackbox Verilog and LEF use the following interface names and directions.

| Signal(s) | Direction | Meaning |
| --- | --- | --- |
| `AVDD` / `AVSS` | `inout` | Analog supply / analog ground |
| `DVDD` / `DVSS` | `inout` | Core digital supply / core digital ground |
| `DVDD_DRV` / `DVSS_DRV` | `inout` | Clock-output driver supply / driver ground |
| `REFCLK` | `input` | Reference clock, 5 MHz to 40 MHz |
| `EN` | `input` | Enables the PLL |
| `BP` | `input` | Selects PLL mode (`0`) or bypass mode (`1`) |
| `N[7:0]` | `input` | Feedback divider setting; use values greater than 16 |
| `SELECT` | `input` | Selects feedback division by 1 or 2 |
| `OD[1:0]` | `input` | Output division: 1, 2, 4, or 8 |
| `CKOUT1` / `CKOUT2` | `output` | Main clock outputs |
| `CKTST` | `output` | Test/monitor clock output |

The supply ranges for `AVDD`, `DVDD`, and `DVDD_DRV` are 1.08 V to 1.32 V. `AVSS`, `DVSS`, and `DVSS_DRV` are ground connections at 0 V. The package does not define whether the three ground nets may be tied together; make that choice in the chip-level power plan rather than inferring it from the names.

## Physical integration

The LEF defines a 200 um by 120 um macro. In the default `R0` orientation:

- `REFCLK`, `N[7:0]`, `OD[1:0]`, `SELECT`, `BP`, and `EN` are on the south edge.
- `CKOUT1`, `CKOUT2`, and `CKTST` are on the east edge.
- Supply and ground shapes are `INOUT` pins on MET5.

Use the LEF pin rectangles as the macro-side access points. In this view, signal access rectangles are 0.21 um wide by 0.50 um high on MET2/MET3, adjacent south-edge control and bus pins use a 0.51 um pitch, and the MET5 supply strips are 4 um wide. These are macro pin geometries; the LEF does not set the width or spacing of metal routed outside the macro or the spacing of top-level IO pads. Use the matching PDK routing rules for those values.

Place the macro where its supply connections and `REFCLK` route are short. Keep it away from high-drive or noisy I/O. Placing the macro at the chip edge is reasonable when it simplifies supply-pad access. Keep-out distance comes from the chip integration plan and PDK rules.

## Configuration and frequency

Set the supply connections and configuration pins before asserting `EN`:

1. Connect `AVDD/AVSS`, `DVDD/DVSS`, and `DVDD_DRV/DVSS_DRV`.
2. Apply a `REFCLK` from 5 MHz to 40 MHz.
3. Set `N`, `SELECT`, `OD`, and `BP`.
4. Assert `EN` and allow 15 us typical startup time.

The frequency relationships are:

```text
KSELECT = (SELECT == 0) ? 1 : 2
DOUT    = 1, 2, 4, 8 for OD = 00, 01, 10, 11
FVCO    = FREFCLK * N * KSELECT
```

In PLL mode (`BP=0`), `CKOUT1` and `CKOUT2` run at `FVCO/DOUT`. In bypass mode (`BP=1`), the behavioral model passes `REFCLK` to both main outputs. `CKTST` runs at `FVCO/64` in the model.

## Specifications

| Item | Value |
| --- | --- |
| Supply voltage | 1.08 V to 1.32 V (1.20 V nominal) |
| Junction temperature | -40 C to 125 C (25 C nominal) |
| VCO range | 500 MHz to 1200 MHz |
| Feedback divider | `N` = 17 to 255 |
| Output dividers | 1, 2, 4, 8 |
| Startup time | 15 us typical |
| Operating current | 1500 uA typical |
| Period jitter | 30 ps typical |
| Duty cycle | 45% to 55% (50% typical) |
| Macro size | 200 um x 120 um |

This `PLL_TOP` version has been fabricated as part of an SoC and operated successfully during board bring-up.

The repository name follows the [open-pdks IP naming convention](https://github.com/fossi-foundation/open-pdks#ip-naming-conventions): `ics55_ecos_pll`. `PLL_TOP` is the stable top-level cell name shared by the Verilog, LEF, CDL, and Liberty views.

For another ICS55 package using the same view-oriented layout, see [ICsprout 55 IO](https://github.com/openecos-projects/icsprout55-pdk/tree/main/IP/IO/ICsprout_55LLULP1233_IO_251013).
