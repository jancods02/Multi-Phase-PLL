"""
phase_noise.py
Predict phase noise L(Δf) from ISF and device noise parameters
Implements Hajimiri-Lee model: thermal + flicker contributions
"""

import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

# --- Load ISF ---
isf_df = pd.read_csv("isf_waveform.csv")
t = isf_df["t_s"].values
ISF = isf_df["ISF"].values
T0 = t[-1] - t[0]

# --- Oscillator and Device Parameters ---
f0 = 5e9                 # oscillation frequency
omega0 = 2 * np.pi * f0
Vamp = 0.663                 # oscillator swing amplitude (from PSS, V_H1)
q_max = None               # if known; if None, use capacitance approach

# Device noise parameters (update from PDK noise model or measurement)
# Thermal noise current spectral density: S_i = 4kT*gamma*gm
kT = 1.38e-23 * 300        # Boltzmann * temperature
gamma = 2.0 /3.0              # NMOS noise factor (short-channel: 2-3)
gm_avg = 7.461e-3              # average transconductance over period [A/V]

# Single-device thermal noise PSD [A^2/Hz]
Si_thermal = 4 * kT * gamma * gm_avg

# Flicker noise parameters (from PDK: Id^2 * KF / (Cox * W * L * f))
KF = 1e-24                 # flicker noise coefficient [A^2-s/F] - tech-specific
Cox = 8.6e-3               # gate oxide cap [F/m^2]
W = 30e-6                  # device width [m]
L = 65e-9                  # device length [m]
Id_avg = 1e-3              # average drain current [A]

# Flicker corner (1/f noise crosses thermal at this frequency)
f_corner = (KF * Id_avg) / (Cox * W * L * 4 * kT * gamma * gm_avg)
print(f"Flicker corner frequency: {f_corner/1e6:.2f} MHz")

# --- ISF Moments ---
if hasattr(np, "trapezoid"):
    _integrate = np.trapezoid
else:
    _integrate = np.trapz

ISF_rms = np.sqrt(_integrate(ISF**2, t) / T0)
ISF_dc = _integrate(ISF, t) / T0

print(f"ISF_rms = {ISF_rms:.4e} C^-1")
print(f"ISF_dc = {ISF_dc:.4e} C^-1")

# If q_max not known, estimate from Vamp and dominant capacitance
# q_max ~= C_tank * Vamp (for LC) or C_load * Vamp (for ring)
C_est = 100e-15                 # estimated dominant capacitance [F] - update!
q_max_est = C_est * Vamp
print(f"q_max estimate = {q_max_est:.4e} C (update C_est!)")

# --- Phase Noise vs Offset Frequency ---
delta_f = np.logspace(3, 9, 1000)       # 1 kHz to 1 GHz
delta_w = 2 * np.pi * delta_f

# Thermal phase noise (Hajimiri-Lee):
# L_thermal(Δω) = (ISF_rms^2 * Si_thermal) / (2 * q_max^2 * Δω^2)
PN_thermal = (ISF_rms**2 * Si_thermal) / (2 * q_max_est**2 * delta_w**2)

# Flicker phase noise (1/f upconversion via c0/2):
# L_flicker(Δω) = (ISF_dc^2 * KF * Id^2) /
#                 (q_max^2 * Cox * W * L * Δω^2) * (1/Δω)
# Simplified: scales as 1/Δω^3
Si_flicker_1Hz = KF * Id_avg**2 / (Cox * W * L)
PN_flicker = (ISF_dc**2 * Si_flicker_1Hz) / \
             (2 * q_max_est**2 * delta_w**2 * delta_f)

# --- Total phase noise ---
PN_total = PN_thermal + PN_flicker

# --- Convert to dBc/Hz ---
PN_thermal_db = 10 * np.log10(PN_thermal)
PN_flicker_db = 10 * np.log10(PN_flicker)
PN_total_db = 10 * np.log10(PN_total)

# --- Plot ---
fig, ax = plt.subplots(figsize=(10, 6))
ax.semilogx(delta_f, PN_thermal_db, "--", linewidth=1.5,
            label="Thermal (1/f²) contribution")
ax.semilogx(delta_f, PN_flicker_db, "--", linewidth=1.5,
            label="Flicker (1/f³) contribution")
ax.semilogx(delta_f, PN_total_db, "-", linewidth=2.0,
            label="Total phase noise")

# Annotation: 1/f² and 1/f³ slopes
ax.annotate("-20 dB/dec", xy=(1e6, PN_thermal_db[np.argmin(np.abs(delta_f-1e6))]),
            fontsize=9)
ax.annotate("-30 dB/dec", xy=(1e4, PN_flicker_db[np.argmin(np.abs(delta_f-1e4))]),
            fontsize=9)

ax.set_xlabel("Offset Frequency Δf [Hz]", fontsize=12)
ax.set_ylabel("Phase Noise L(Δf) [dBc/Hz]", fontsize=12)
ax.set_title(f"Predicted Phase Noise @ f0 = {f0/1e9:.2f} GHz", fontsize=13)
ax.legend(fontsize=10)
ax.grid(True, which="both", alpha=0.3)
ax.set_xlim([1e3, 1e9])
ax.set_ylim([-200, -50])

# Mark flicker corner
fc_idx = np.argmin(np.abs(delta_f - f_corner))
ax.axvline(f_corner, linewidth=1, linestyle=":")
ax.annotate(f"1/f corner\n{f_corner/1e6:.1f} MHz",
            xy=(f_corner, PN_total_db[fc_idx]),
            xytext=(f_corner*5, PN_total_db[fc_idx]+10),
            fontsize=8,
            arrowprops=dict(arrowstyle="->"))

plt.tight_layout()
plt.savefig("phase_noise.pdf", dpi=150, bbox_inches="tight")
plt.show()

# --- Key Phase Noise Numbers ---
for df_target in [1e4, 1e5, 1e6, 1e7, 1e8]:
    idx = np.argmin(np.abs(delta_f - df_target))
    print(f"  L({df_target/1e3:.0f} kHz) = {PN_total_db[idx]:.1f} dBc/Hz")

# Export phase noise data
pn_df = pd.DataFrame({
    "delta_f_Hz": delta_f,
    "PN_thermal_dBcHz": PN_thermal_db,
    "PN_flicker_dBcHz": PN_flicker_db,
    "PN_total_dBcHz": PN_total_db
})
pn_df.to_csv("phase_noise.csv", index=False)
