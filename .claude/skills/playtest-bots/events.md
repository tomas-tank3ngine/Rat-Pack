# Playtest log events

One JSON object per line. Every line has `t` (seconds since the game started: real seconds for testers, game
seconds for bots, which speed time up) and `e` (the event name). The code is the source of truth; list the events
it writes with:

```
grep -rho 'CMLog.Event("[a-z_]*"' Assets/_Scripts
```

Files: `%USERPROFILE%\AppData\LocalLow\Rat Pack\CheeseMonger\playtests\` — `playtest_<ID>.jsonl` from players,
`autoplay_<ID>.jsonl` from bots. One file per game ("Play again" starts a new one). Games played by the Unity test
runner log to a temp folder instead, never here.

## Game events (players and bots)

| Event | Fields | When |
|---|---|---|
| header | build, session, date, os, screen, unity, platform, autoplay; bots add bot_profile, bot_speed, bot_seed, bot_games, bot_minutes | first line |
| round_start | round, rats, patience, stars | a round's rats are queued |
| rat_arrive | rat, flavour, want_grams, want_slices, patience | the rat reached the counter and the order shows |
| view | to (`counter`, `cheese1`, `cheese2`, `cheese3`) | camera view changed |
| cut | cheese, flavour, slices, grams, want_grams (0 with no rat), left_in_wheel | a piece was cut |
| cut_refused | reason (`no_wheel`, `piece_on_scale`, `no_customer`, `empty_wheel`) | a cut was attempted and refused |
| bin | cheese, slices | a piece was binned (by the player, or thrown out at round or game end) |
| serve | rat, cheese, flavour_match, grams, want_grams, error_pct, rating, star_delta, stars, patience_left | a rat was served; stars are after the serve |
| timeout | rat, want_grams, stars | a rat ran out of patience; stars after the penalty |
| round_end | round, served, perfect, timed_out, wasted, stars | a round finished (the last one too, just before game_end) |
| game_end | won, rounds_played, served, perfect, timed_out, wasted, stars, play_time | won after the last round, or lost at zero stars |
| quit | round, stars, play_time | left mid-game: app quit or "Main menu" |
| snapshot | round, stars, queue, patience (current rat's, -1 if none), view | every 10 s of log time |

Notes:
- `rating` is one of Perfect, Good, OK, Bad, Terrible; `perfect` counts are Perfect serves.
- `wasted` and `bin` are in slices (10 g each today).
- There is no `tip` field: the game has no tips yet (RatController's tipMin / tipMax are unused).

## Bot-only events

| Event | Fields | Meaning |
|---|---|---|
| autoplay_start | profile, speed, seed, games, game | a bot game began (after the header) |
| autoplay_decision | rat, want_slices, chose_cheese, right_flavour, fallback, intended_slices, error | what the bot meant to do; `fallback` = the right cheese ran out so it used another |
| autoplay_fail | what (`stuck`, `no_wheel`, `cut_refused`) | **the bot**, not the game, needs looking at before the run is trusted (`no_wheel` = every wheel empty, which is a game finding if it happens) |
| autoplay_result | reason (`won`, `lost`, `time_cap`, `stuck`), game | how the bot's game ended; after time_cap or stuck the run stops and there is no game_end |
