# Multi-Phase-PLL

A Cadence Virtuoso and Python workflow for characterizing the phase-noisy behavior of a multi-phase LC-VCO/PLL design. The project extracts the impulse sensitivity function (ISF), reconstructs it in the time domain, predicts thermal and flicker phase noise, and converts phase noise into rms timing jitter.

Supporting thesis and presentation material are included, along with Cadence SKILL scripts and a UMC65 nm inductor symbol.

## Highlights

- Extracts PSS/PXF ISF harmonic data in Cadence Virtuoso
- Reconstructs the ISF waveform from magnitude and phase Fourier coefficients
- Applies the Hajimiri-Lee phase-noise model
- Separates thermal and flicker noise contributions
- Computes accumulated and cycle-to-cycle jitter
- Produces publication-ready PDF and PNG plots
- Exports intermediate and final CSV data for reuse

## Analysis Pipeline

```text
Cadence PSS/PXF Simulation
        |
        v
02_extract_ISF.ocn  ---> isf_data1.csv
        |
        v
03_isf_reconstruction.py
        |
        v
isf_waveform.csv
        |
        v
04_phase_noise.py
        |
        v
phase_noise.csv + phase_noise.pdf
        |
        v
05_jitter.py
        |
        v
jitter_analysis.png/pdf
```

The scripts are designed to be run sequentially and expect their input files in the current working directory.





