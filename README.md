# Pearlfall

Clear five reefs on a single growing pegboard. Each reef starts with four pearls and a new score target. A peg pays once per dive and gains a dot for later dives (up to four). The final bay multiplies your haul. Choose a relic after each of the first four reefs.

Aim with the mouse and click to drop, or use the arrow keys and Space. During a dive, click either half or press A or D to spend a tide push. Choose relics with 1-3 or the mouse. Press M for sound and R after a run to restart.

Open project.godot in Godot 4.7.2 or run Pearlfall.exe on Windows x64. Rebuild with godot --headless --export-release Windows Pearlfall.exe from this folder. The binary is excluded from Git.

Run godot --headless -- --test for a seeded balance simulation. It drops pearls at random, never pushes, and takes the first offered relic. The reference counts for 100 runs are 96, 77, 47, 29 and 18 clears across the five reefs.
