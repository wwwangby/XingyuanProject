# main.py — 星缘游戏主程序
"""
主程序流程：
    1. OpeningScene（开场动画：厂牌+提示 渐显→渐隐）
    2. TitleScene（标题）：
        - 右侧按钮：新游戏 / 读档 / 设置 / 退出
        - 按任意键：若有最新档就读 latest.json；否则进入 chapter:prologue（序章）
        - 新游戏：reset_for_new_game → 序章 → 结束后自动进入 campus_main
        - 读档：恢复 realtime，按 current_scene 跳回 map/chapter/minigame
    3. 主游戏循环按 BaseScene.next_scene 切换；overlay_* 场景从任意模块都可唤起。
    4. 每次场景切换后，立即更新 SaveManager.latest（“最新档”）以便标题“按任意键继续”。
"""
from __future__ import annotations
import argparse
import sys
import pygame
from settings import SCREEN_WIDTH, SCREEN_HEIGHT, FPS
from game_state import GameState
from content_manager import ContentManager, ContentError
from save_manager import SaveManager, SettingsStore
from scenes.overlays import (
    OpeningScene, TitleScene, OverlaySave, OverlayLoad, OverlaySettings,
)
from scenes.explore_scene import ExploreScene
from scenes.dialogue_scene import DialogueScene
from scenes.minigame_scene import MinigameScene
from scenes.classroom_scene import ClassroomScene


class Game:
    def __init__(self, content_root=None, skip_opening=False):
        pygame.init()
        try:
            pygame.mixer.pre_init(44100, -16, 2, 512)
            pygame.mixer.init()
        except pygame.error:
            pass
        self.screen = pygame.display.set_mode((SCREEN_WIDTH, SCREEN_HEIGHT))
        pygame.display.set_caption("星缘 · XINGYUAN")
        self.clock = pygame.time.Clock()
        self.running = True

        # 全局依赖
        self.content = ContentManager(content_root)
        try:
            self.content.load_registry()
        except ContentError as error:
            pygame.quit()
            raise RuntimeError(str(error)) from error
        self.game_state = GameState()
        self.save_manager = SaveManager()
        self.settings_store = SettingsStore()
        self.global_ctx = {
            "content": self.content,
            "save_manager": self.save_manager,
            "settings_store": self.settings_store,
        }

        # 起始场景：开场 → 标题
        if skip_opening:
            self.current_scene = TitleScene(
                self.game_state,
                global_ctx=self.global_ctx,
                save_manager=self.save_manager,
                settings_store=self.settings_store,
            )
        else:
            self.current_scene = OpeningScene(self.game_state, global_ctx=self.global_ctx)

        self.last_save_seconds = 0
        self.frame_counter = 0

    # -------------- 主循环 --------------
    def run(self):
        while self.running:
            elapsed_seconds = self.clock.tick(FPS) / 1000.0
            if isinstance(self.current_scene, (ExploreScene, ClassroomScene)):
                self.game_state.advance_game_time(elapsed_seconds)

            events = pygame.event.get()
            for event in events:
                if event.type == pygame.QUIT:
                    self._handle_quit()
                    break
            self.current_scene.handle_events(events)
            if self.current_scene.quit_requested:
                self._handle_quit()
                break
            self.current_scene.update()
            self.current_scene.draw(self.screen)
            pygame.display.flip()

            if self.current_scene.next_scene:
                self._switch_scene()

            # 每 600 帧（约 10 秒）保存一次 latest
            self.frame_counter += 1
            if self.frame_counter % 600 == 0:
                self._save_latest()

        pygame.quit()
        sys.exit()

    # -------------- 场景调度 --------------
    def _switch_scene(self):
        scene_name, kwargs = self.current_scene.next_scene
        self.current_scene.next_scene = None
        scene = self._make_scene(scene_name, kwargs)
        if scene is None:
            return
        self.current_scene = scene
        # 切完场景后更新 latest（保留实时信息）
        self._save_latest()

    def _make_scene(self, scene_name, kwargs):
        # 保证内容加载器与全局上下文被传入
        kwargs.setdefault("content", self.content)
        kwargs.setdefault("global_ctx", self.global_ctx)
        if scene_name == "opening":
            return OpeningScene(self.game_state, global_ctx=kwargs["global_ctx"])
        if scene_name == "title":
            return TitleScene(self.game_state, global_ctx=kwargs["global_ctx"],
                              save_manager=self.save_manager,
                              settings_store=self.settings_store)
        if scene_name == "map":
            kwargs.setdefault("map_id", "campus_main")
            # 兼容：若旧建筑 ID（main_building/science_building）没对应地图 JSON，
            # 自动由旧 map_config 的 building 升成室内地图
            return ExploreScene(self.game_state, **kwargs)
        if scene_name == "chapter":
            return DialogueScene(self.game_state, **kwargs)
        if scene_name == "minigame":
            return MinigameScene(self.game_state, **kwargs)
        if scene_name == "classroom":
            kwargs.setdefault("building_id", kwargs.pop("map_id", "classroom_main"))
            return ClassroomScene(self.game_state, **kwargs)
        if scene_name == "overlay_save":
            from_scene = kwargs.get("from_scene") or self.game_state.current_scene
            return OverlaySave(self.game_state, global_ctx=kwargs["global_ctx"],
                               save_manager=self.save_manager, from_scene=from_scene)
        if scene_name == "overlay_load":
            from_scene = kwargs.get("from_scene") or self.game_state.current_scene
            return OverlayLoad(self.game_state, global_ctx=kwargs["global_ctx"],
                               save_manager=self.save_manager, from_scene=from_scene)
        if scene_name == "overlay_settings":
            from_scene = kwargs.get("from_scene") or self.game_state.current_scene
            return OverlaySettings(self.game_state, global_ctx=kwargs["global_ctx"],
                                   settings_store=self.settings_store, from_scene=from_scene)
        # 未知：退回标题
        return TitleScene(self.game_state, global_ctx=kwargs["global_ctx"],
                          save_manager=self.save_manager,
                          settings_store=self.settings_store)

    # -------------- 最新档 --------------
    def _save_latest(self):
        # 跳过纯标题/开场状态，避免把空状态写进去
        cur = self.game_state.current_scene
        if cur in ("title", None) and not self.game_state.initialized:
            return
        realtime = self.game_state.snapshot_realtime()
        snap = {
            "summary": f"{cur} · {self.game_state.current_map_id or ''}",
            "realtime": realtime,
            "progress": {
                "chapter": realtime.get("chapter_progress", {}),
                "flags": realtime.get("flags", {}),
            }
        }
        self.save_manager.save_latest(snap)

    # -------------- 退出 --------------
    def _handle_quit(self):
        # 退出前写一次 latest + 保存设置
        try:
            self._save_latest()
            self.settings_store.save()
        except Exception:
            pass
        self.running = False


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="运行 星缘 游戏")
    parser.add_argument("--content", help="外部内容包目录（含 registry.json / maps/ / chapters/ / assets/）")
    parser.add_argument("--skip-opening", action="store_true", help="跳过开场动画")
    args = parser.parse_args()
    game = Game(args.content, skip_opening=args.skip_opening)
    game.run()
