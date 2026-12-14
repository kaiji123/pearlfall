# Pearlfall

Restore eight reefs by scoring points and lighting rings. Launch Pearlfall.exe on Windows x64 or open project.godot in Godot 4.7.2.

## Play

Click Dive in or press Enter. Aim with the mouse and click to drop, or use the arrow keys and Space. During a dive, click either half or press A or D to spend a push. Press Escape to pause and M for sound.

Each peg pays once per dive and gains a dot for later dives (up to four). Stars boost your multiplier. Gold adds points and teal pegs restore pushes. Land in a bay to multiply the haul again. After each reef, choose one of three relics with the mouse or keys 1-3.

## Voyage

1. Sunlit Shelf teaches peg growth.
2. Amber Cove has a roaming triple bay marked by a gold sparkle.
3. The Narrows introduces reversing currents.
4. Lantern Garden requires two distinct glowing rings.
5. Moon Drift shifts alternating rows.
6. Riptide combines drifting pegs and currents.
7. Crown Trench requires three rings and features the roaming bay.
8. Heart of the Sea combines all three hazards and bonuses with four required rings.

The game saves locally after each settled dive and relic choice. Restarting after a loss restores the level checkpoint with one extra pearl per retry, capped at two extras. After victory, select New voyage for a fresh board.

## Development

Build with godot --headless --export-release Windows Pearlfall.exe in this folder. The binary is excluded from Git.

Run godot --headless -- --test to simulate 50 random voyages without steering or retries, then test campaign completion, input, retry and save recovery with a temporary file. Append --quick to skip the random voyages.
