"""
isf_reconstruction.py
Reconstruct Γ(t) (ISF) from PXF-extracted Fourier coefficients
Based on: Hu, Siriburanon, Staszewski - TCAS-II 2019
"""

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from scipy.signal import savgol_filter

# --- 1. Load PXF Data ---
df = pd.read_csv("isf_data1.csv")
# Accept several possible column names produced by different tools
# k column
if "k" in df.columns:
    k_vals = df["k"].values.astype(int)
else:
    k_vals = df.iloc[:, 0].values.astype(int)

# magnitude / Fourier coefficient column
if "h_k" in df.columns:
    h_k = df["h_k"].values
elif "Gamma_k_dimensionless" in df.columns:
    h_k = df["Gamma_k_dimensionless"].values
elif "h_k_magnitude" in df.columns:
    h_k = df["h_k_magnitude"].values
else:
    raise KeyError("No recognized magnitude column found in isf_data.csv")

# phase column (prefer radians, convert from degrees if necessary)
if "theta_hk_rad" in df.columns:
    theta_h_k = df["theta_hk_rad"].values
elif "theta_hk_deg" in df.columns:
    theta_h_k = np.deg2rad(df["theta_hk_deg"].values)
else:
    # If phase is missing, assume zero phase
    theta_h_k = np.zeros_like(h_k)

# Oscillator parameters (update from PSS)
f0 = 5e9                 # Hz - oscillation frequency
T0 = 1.0 / f0
omega0 = 2 * np.pi * f0

# --- 2. Reconstruct ISF over one period ---
N_pts = 1000
t = np.linspace(0, T0, N_pts, endpoint=False)

# h_DS(t) = (1/2)*h0*cos(theta_h0)
#         + sum_{k=1}^{N} h_k*cos(k*w0*t + theta_hk)
# The DC term (k=0) uses (1/2)*h0 - note the factor of 1/2

h_DC = h_k[0]
phi_DC = theta_h_k[0]

# Determine sign of DC term (phi0 should be 0 or pi)
# Round to nearest 0 or pi
phi_DC_rounded = 0.0 if abs(phi_DC % np.pi) < 0.3 else np.pi

ISF = 0.5 * h_DC * np.cos(phi_DC_rounded) * np.ones(N_pts)

for idx in range(1, len(k_vals)):
    k = k_vals[idx]
    hk = h_k[idx]
    phk = theta_h_k[idx]
    ISF += hk * np.cos(k * omega0 * t + phk)

# --- 3. Normalize to get Γ(t) ---
# ISF as computed above is h_DS(t) in [C^-1] (non-normalized)
# Normalized ISF: Γ(t) = h_DS(t) / q_max
# If q_max is not known separately, work with h_DS directly for phase noise

# --- 4. Plot ---
fig, axes = plt.subplots(3, 1, figsize=(10, 10))
fig.suptitle("ISF Reconstruction from PXF Data", fontsize=14, fontweight="bold")

# (a) ISF waveform
t_ps = t * 1e12
axes[0].plot(t_ps, ISF, linewidth=1.8)
axes[0].axhline(0, linewidth=0.5, linestyle="--")
axes[0].set_xlabel("Time (ps)")
axes[0].set_ylabel("h_DS(t) [C^-1]")
axes[0].set_title("ISF - Time Domain")
axes[0].grid(True, alpha=0.3)

# (b) ISF Fourier spectrum
axes[1].stem(k_vals, h_k, basefmt=" ")
axes[1].set_xlabel("Harmonic Index k")
axes[1].set_ylabel("|h_k| [C^-1]")
axes[1].set_title("ISF Fourier Coefficients (magnitudes)")
axes[1].grid(True, alpha=0.3)

# (c) ISF phase spectrum
axes[2].stem(k_vals, np.degrees(theta_h_k), basefmt=" ")
axes[2].set_xlabel("Harmonic Index k")
axes[2].set_ylabel("Phase θ_h,k [deg]")
axes[2].set_title("ISF Fourier Phase")
axes[2].grid(True, alpha=0.3)

plt.tight_layout()
plt.savefig("isf_reconstruction.pdf", dpi=150, bbox_inches="tight")

# Save waveform CSV before showing the plot (plt.show() may block)
out_df = pd.DataFrame({"t_s": t, "ISF": ISF})
out_df.to_csv("isf_waveform.csv", index=False)
print("Saved: isf_reconstruction.pdf and isf_waveform.csv")

plt.show()

# --- 5. Compute ISF Statistics ---
ISF_rms = np.sqrt(np.mean(ISF**2))
ISF_dc = np.mean(ISF)
ISF_peak = np.max(np.abs(ISF))
ISF_c0 = 0.5 * h_DC * np.cos(phi_DC_rounded)   # DC Fourier term

print(f"\n{'='*50}")
print("ISF Statistics")
print(f"{'='*50}")
print(f"  ISF_rms (Γ_rms) = {ISF_rms:.4e} C^-1")
print(f"  ISF_dc (c0/2)   = {ISF_dc:.4e} C^-1")
print(f"  ISF_peak        = {ISF_peak:.4e} C^-1")
print(f"  h1 (fund. coeff.) = {h_k[1] if len(h_k)>1 else 0:.4e} C^-1")

# --- 6. Interpret ISF Shape ---
# ISF peak near zero-crossing -> expected for LC (healthy symmetry)
# ISF peak near mid-period -> ring oscillator or asymmetric LC
# Large c0/2 -> strong flicker upconversion (bad!)
# Spiky ISF (many harmonics significant) -> ring behavior

print(f"\n  ISF_dc / ISF_rms = {abs(ISF_dc/ISF_rms):.3f}")
print("  (ratio > 0.3 indicates significant flicker upconversion)")

# --- 7. Export reconstructed ISF for phase noise calculation ---
# (CSV already saved earlier to avoid blocking issues with plt.show())
print("\nISF waveform available in isf_waveform.csv")
