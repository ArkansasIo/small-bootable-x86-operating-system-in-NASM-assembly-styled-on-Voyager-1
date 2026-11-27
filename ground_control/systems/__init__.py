"""Simulated, separately maintained subsystem command handlers."""

from systems import aacs, ccs, fds, nav, rtg

HANDLERS = {
    "CCS": ccs,
    "FDS": fds,
    "AACS": aacs,
    "RTG": rtg,
    "NAV": nav,
}
