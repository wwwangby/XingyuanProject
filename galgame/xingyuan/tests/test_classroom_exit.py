import pygame

from game_state import GameState
from scenes.classroom_scene import ClassroomScene
from scenes.explore_scene import ExploreScene
from scenes.minigame_scene import MinigameScene
from map_runtime import MapWorld
from content_manager import ContentManager


def test_classroom_scene_has_exit_zone_and_player():
    state = GameState()
    scene = ClassroomScene(state)

    assert hasattr(scene, 'player')
    assert hasattr(scene, 'exit_rect')
    assert isinstance(scene.exit_rect, pygame.Rect)
    assert scene.exit_rect.width > 0 and scene.exit_rect.height > 0


def test_science_building_has_usable_entrance_and_room():
    state = GameState()
    scene = ExploreScene(state)

    science = next(building for building in scene.buildings if building["id"] == "science_building")
    entrance = pygame.Rect(science["entrance"])
    assert any(trigger.building_id == "science_building" for trigger in scene.triggers)
    assert not any(entrance.colliderect(wall) for wall in scene.building_walls)

    room = ClassroomScene(state, building_id="science_building")
    assert room.building_name == "实验楼"
    assert room.courtyard_rect.size == (0, 0)


def test_building_exit_position_is_outside_entrance():
    state = GameState()
    room = ClassroomScene(state, building_id="science_building")
    room.game_state.player_pos = room.return_position
    state.explore_initialized = True
    scene = ExploreScene(state)

    assert scene.player.rect.topleft == room.return_position
    assert not scene.player.rect.colliderect(pygame.Rect(90, 180, 180, 150))


def test_dodge_minigame_is_available():
    scene = MinigameScene(GameState(), minigame_id="dodge")

    assert scene.minigame_id == "dodge"
    assert scene.dodge_player.width > 0


def test_map_world_supports_large_map_and_building_score():
    state = GameState()
    content = ContentManager()
    world = MapWorld(content.load_map_config())
    assert world.world_size == (1600, 1000)
    assert world.collision_boxes
    assert world.interactors

    assert state.add_map_score("science_building", 20)
    assert not state.add_map_score("science_building", 20)
    assert state.total_score == 20
