# Nation Game

A short strategy roguelike. You lead a nation through five ages, place buildings
on a grid in real time, choose from cards, and try to survive the crisis at the
end of each age. A full run takes about 35 minutes at normal speed.

This is a first playable version, with plain shapes for art, no sound and no saving.

## Play it

1. Install the standard build of [Godot 4.8](https://godotengine.org/download) (not the .NET one).
2. Open Godot, choose **Import**, and pick `project.godot` in this folder.
3. Press **F5**.

| Control | What it does |
| --- | --- |
| Click a building at the bottom, or 1 to 9 | Choose what to build |
| Click a tile | Place it, or select a building already there |
| Right click or Esc | Stop placing |
| Space | Pause (you can still build) |
| Tab | Change speed |
| 1 to 5, or click | Choose a card |

## The three kinds of cards

- **Culture**, at the start of each age. It lasts for that age and has an upside and
  a downside. Afterwards it leaves a small permanent tradition.
- **Investments**, 3 to 5 times during each age. Small boosts to what you make or build.
- **Turning points**, between ages. They change the rules for the rest of the run,
  most unlock a new building, and some close off others.

## Change it

Almost everything you would want to tweak is in
[`scripts/game_data.gd`](scripts/game_data.gd), with notes on what each number means.

| To change | Edit |
| --- | --- |
| Number and length of ages | `AGES` |
| Overall difficulty | `CRISIS_STRENGTH` (0.8 is easier, 1.2 is harder) |
| What a building costs or makes | `BUILDINGS` |
| Cards | `CULTURES`, `INVESTMENTS`, `TURNING_POINTS` |

To add a card, copy an existing one, give it a new key, and use effects listed in
`EFFECT_KEYS`.

## How the code is laid out

- `scripts/game_data.gd`: all the numbers and cards
- `scripts/simulation.gd`: the rules, with no graphics
- `scripts/map_generator.gd`: random maps
- `scripts/main.gd`: connects the rules to the screen
- `scripts/ui/`: everything you see. `look.gd` holds the colours and shapes
- `scenes/main.tscn`: the one scene, which lays out the parts of the screen
- `tests/`: checks for the rules, and computer players that test the difficulty

## Tests

You don't need these to play. From this folder, with Godot on your PATH:

```
godot --headless --import
godot --headless --script tests/run_tests.gd
```
