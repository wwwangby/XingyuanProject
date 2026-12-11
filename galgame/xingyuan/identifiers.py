"""公开标识符和内部标识符的统一约定。"""


class Ids:
    TITLE = "title"
    INTRO = "intro"
    EXPLORE = "explore"
    CLASSROOM = "classroom"
    DIALOGUE = "dialogue"
    MINIGAME = "minigame"


def make_task_id(value):
    """把外部任务标识转成稳定的字符串，兼容旧版 event 字段。"""
    return str(value or "task:unnamed").strip()


def make_file_id(path):
    """返回不带扩展名的内容文件标识。"""
    return path.rsplit("/", 1)[-1].rsplit("\\", 1)[-1].rsplit(".", 1)[0]
