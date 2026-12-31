"""
jitter.py
Convert phase noise to time-domain jitter (cycle-to-cycle and accumulated)
"""

import matplotlib
matplotlib.use("Agg")

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

# --- Load Phase Noise ---
pn_df = pd.read_csv("phase_noise.csv")
delta_f = pn_df["delta_f_Hz"].values
PN_dBcHz = pn_df["PN_total_dBcHz"].values
PN_lin = 10**(PN_dBcHz / 10)       # convert dBc/Hz -> linear [rad^2/Hz]

f0 = 5e9                         # oscillation frequency
T0 = 1.0 / f0

# --- RMS Phase Jitter (total integrated) ---
# σ_phi^2 = 2 * ∫ L(Δf) dΔf [rad^2]
# This is the standard double-sideband phase-noise integration used to convert
# the measured L(Δf) to rms phase jitter.
#
# IMPORTANT: the integration must use the linearized phase-noise values, not the
# dBc/Hz values directly.
# NumPy 2.x uses np.trapezoid; older versions use np.trapz.
if hasattr(np, "trapezoid"):
    _integrate = np.trapezoid
else:
    _integrate = np.trapz

sigma2_phi = 2 * _integrate(PN_lin, delta_f)
sigma_phi = np.sqrt(sigma2_phi)    # rad_rms

# Convert to time: σ_t = σ_phi / ω0
sigma_t_rms = sigma_phi / (2 * np.pi * f0)

print(f"\n{'='*50}")
print("Jitter Summary")
print(f"{'='*50}")
print(f"  sigma_phi (total rms phase jitter) = {np.degrees(sigma_phi):.4f} deg_rms")
print(f"  sigma_t (time jitter)              = {sigma_t_rms*1e12:.4f} ps_rms")
print(f"  sigma_t / T0                    = {sigma_t_rms/T0*100:.4f} %")

# --- Jitter vs Integration Bandwidth ---
f_int_max_values = np.logspace(4, 9, 200)    # integrate from 1 kHz to f_int_max
jitter_rms = []

for f_max in f_int_max_values:
    mask = delta_f <= f_max
    sigma2 = 2 * _integrate(PN_lin[mask], delta_f[mask])
    jitter_rms.append(np.sqrt(sigma2) / (2 * np.pi * f0) * 1e12)  # ps

fig, axes = plt.subplots(1, 2, figsize=(12, 5))

# Plot 1: Jitter vs integration bandwidth
axes[0].semilogx(f_int_max_values, jitter_rms, linewidth=2)
axes[0].set_xlabel("Integration Bandwidth [Hz]")
axes[0].set_ylabel("Accumulated RMS Jitter [ps]")
axes[0].set_title("Jitter vs Integration Bandwidth")
axes[0].grid(True, which="both", alpha=0.3)
axes[0].axvline(f0/100, linestyle="--", linewidth=1)
axes[0].annotate("f0/100", xy=(f0/100, max(jitter_rms)*0.7), fontsize=9)

# --- Cycle-to-Cycle Jitter ---
# This is only a rough estimate of adjacent-cycle timing noise based on the rms
# timing jitter of the oscillator. A more exact cycle-to-cycle metric requires
# the actual period-to-period correlation model.
J_cc = np.sqrt(2) * sigma_t_rms * 1e12       # ps

# Plot 2: phase noise with key metrics annotated
axes[1].semilogx(delta_f, PN_dBcHz, linewidth=2)
axes[1].set_xlabel("Offset Frequency [Hz]")
axes[1].set_ylabel("Phase Noise [dBc/Hz]")
axes[1].set_title("Phase Noise with Jitter Reference")
axes[1].grid(True, which="both", alpha=0.3)
axes[1].fill_between(
    delta_f, PN_dBcHz, -220,
    where=(delta_f >= 1e4) & (delta_f <= f0/2),
    alpha=0.15, label="Integration region"
)
axes[1].legend()

plt.tight_layout()
plt.savefig("jitter_analysis.png", dpi=150, bbox_inches="tight")
print("Saved jitter plot: jitter_analysis.png")
try:
    plt.savefig("jitter_analysis.pdf", dpi=150, bbox_inches="tight")
except ImportError as error:
    print(f"PDF export skipped: {error}")
else:
    print("Saved jitter plot: jitter_analysis.pdf")
plt.close(fig)

print(f"\n  RMS Jitter (1kHz-1GHz BW) = {jitter_rms[-1]:.4f} ps_rms")
print(f"  Cycle-to-cycle jitter      = {J_cc:.4f} ps_rms")
print(f"  Period jitter / T0         = {sigma_t_rms/T0*100:.4f} %")
