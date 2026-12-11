from game_state import GameState
from ui_theme import day_night_tint


def test_game_clock_advances_one_game_hour_per_real_minute():
    state = GameState()

    state.advance_game_time(60)

    assert state.game_time_minutes == 9 * 60
    assert state.game_time_second_progress == 0


def test_game_clock_wraps_after_one_day_and_keeps_fractional_progress():
    state = GameState()
    state.game_time_minutes = 23 * 60 + 59
    state.advance_game_time(1.5)

    assert state.game_time_minutes == 0
    assert state.game_time_second_progress == 0.5


def test_game_clock_is_saved_and_restored():
    state = GameState()
    state.game_time_minutes = 19 * 60 + 30
    state.game_time_second_progress = 0.25

    restored = GameState()
    restored.restore_realtime(state.snapshot_realtime())

    assert restored.game_time_minutes == 19 * 60 + 30
    assert restored.game_time_second_progress == 0.25


def test_legacy_save_defaults_to_start_time_and_new_game_resets_clock():
    state = GameState()
    state.game_time_minutes = 22 * 60
    state.restore_realtime({"current_scene": "map"})

    assert state.game_time_minutes == 8 * 60

    state.game_time_minutes = 22 * 60
    state.reset_for_new_game()
    assert state.game_time_minutes == 8 * 60


def test_day_night_tint_changes_smoothly_and_returns_to_day():
    dawn = day_night_tint(6 * 60)
    noon = day_night_tint(12 * 60)
    night = day_night_tint(0)

    assert dawn[3] > noon[3]
    assert night[3] > noon[3]
    assert day_night_tint(24 * 60) == night
