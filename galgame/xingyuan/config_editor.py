# config_editor.py — 星缘配置编辑器（适配新协议）
"""
功能：
1. 地图编辑器：按底图（可用图片或 world_size 纯色）绘制 collision_boxes / triggers；
   支持填写 id / label / active / repeatable / actions（JSON 数组）。
2. 对话编辑器：加载章节 JSON，编辑 start_node、next、每个节点 speaker/text/portrait/background/bgm/cg/options/on_enter。
3. 保存地图 JSON 到 data/maps/<id>.json，章节到 data/chapters/<id>.json，并自动在 registry.json 补齐。
启动：
    python config_editor.py [map_id_or_json_path]
"""
import copy
import json
import os
import sys
import tkinter as tk
from tkinter import filedialog, messagebox, simpledialog, ttk

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data")
REG_PATH = os.path.join(DATA_DIR, "registry.json")
MAP_DIR = os.path.join(DATA_DIR, "maps")
CHAPTER_DIR = os.path.join(DATA_DIR, "chapters")
os.makedirs(MAP_DIR, exist_ok=True)
os.makedirs(CHAPTER_DIR, exist_ok=True)


def load_json(path):
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def dump_json(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)


class JsonEditor(tk.Tk):
    def __init__(self, initial=None):
        super().__init__()
        self.title("星缘配置编辑器（新协议）")
        self.geometry("1200x780")
        self.minsize(1000, 640)
        self.current_map_id = None
        self.map_data = None
        self.map_path = None
        self.current_chapter = None
        self.chapter_path = None
        self.map_dirty = False
        self.chapter_dirty = False
        self.zoom = 1.35
        self._style()
        self._build_ui()
        # 让回调里的异常弹出来，而不是被 tkinter 静默吞掉
        self.report_callback_exception = self._report_callback_exception
        self.protocol("WM_DELETE_WINDOW", self._on_close)
        # 初始化：如果给了 map id 或路径就加载
        if initial:
            self._try_init(initial)
        else:
            # 默认加载 campus_main
            p = os.path.join(MAP_DIR, "campus_main.json")
            if os.path.exists(p):
                self.load_map(p)
        self.refresh_registry_hint()

    # ---------- 样式 ----------
    def _style(self):
        style = ttk.Style(self)
        try: style.theme_use("clam")
        except tk.TclError: pass
        style.configure("Title.TLabel", font=("Microsoft YaHei UI", 16, "bold"))
        style.configure("Section.TLabel", font=("Microsoft YaHei UI", 11, "bold"))
        style.configure("Action.TButton", padding=(10, 6))

    def _mark_map_dirty(self, *_args):
        self.map_dirty = True

    def _mark_chapter_dirty(self, *_args):
        self.chapter_dirty = True

    def _build_ui(self):
        header = ttk.Frame(self, padding=(16, 12))
        header.pack(fill="x")
        ttk.Label(header, text="星缘配置编辑器", style="Title.TLabel").pack(side="left")
        ttk.Label(header, text="地图 JSON / 章节 JSON / registry.json 协同编辑",
                  foreground="#687080").pack(side="left", padx=16)

        self.reg_hint = ttk.Label(header, text="注册表：未读取", foreground="#0078d4")
        self.reg_hint.pack(side="right")

        nb = ttk.Notebook(self)
        nb.pack(fill="both", expand=True, padx=12, pady=(0, 12))
        self.map_tab = ttk.Frame(nb, padding=12)
        self.chapter_tab = ttk.Frame(nb, padding=12)
        nb.add(self.map_tab, text="地图协议编辑")
        nb.add(self.chapter_tab, text="章节协议编辑")
        self._build_map_tab()
        self._build_chapter_tab()

    # =====================================================
    # 地图 Tab
    # =====================================================
    def _build_map_tab(self):
        bar = ttk.Frame(self.map_tab)
        bar.pack(fill="x", pady=(0, 10))
        ttk.Button(bar, text="选择并加载地图", command=self.choose_map).pack(side="left")
        ttk.Button(bar, text="新建地图", command=self.new_map).pack(side="left", padx=6)
        ttk.Button(bar, text="保存", style="Action.TButton", command=self.save_map).pack(side="left", padx=8)
        ttk.Button(bar, text="另存为…", command=self.save_map_as).pack(side="left")
        ttk.Button(bar, text="刷新 registry 提示", command=self.refresh_registry_hint).pack(side="right")

        body = ttk.Panedwindow(self.map_tab, orient="horizontal")
        body.pack(fill="both", expand=True)

        # 左：地图基础字段 & 画布
        left = ttk.Frame(body)
        body.add(left, weight=5)

        meta = ttk.LabelFrame(left, text="地图基础信息", padding=10)
        meta.pack(fill="x")
        self.map_meta = {}
        rows = [("地图 ID","campus_main"),("地图名称","示例地图"),("地图层级","主地图 · 第一层")]
        for i,(k,default) in enumerate(rows):
            ttk.Label(meta, text=k).grid(row=i, column=0, sticky="w", pady=2)
            v = tk.StringVar(value=default)
            e = ttk.Entry(meta, textvariable=v)
            e.grid(row=i, column=1, sticky="we", padx=6)
            e.bind("<KeyRelease>", self._mark_map_dirty)
            meta.columnconfigure(1, weight=1)
            self.map_meta[{"地图 ID": "id", "地图名称": "name", "地图层级": "layer"}[k]] = v
        # spawn / world_size / bg_color
        extra = [("出生点 spawn","[600, 900]"),("地图尺寸 world_size","[2400, 1600]"),
                 ("背景颜色 background_color","[50, 150, 50]"),("背景图片 background_image","")]
        for i,(k,default) in enumerate(extra, start=len(rows)):
            ttk.Label(meta, text=k).grid(row=i, column=0, sticky="w", pady=2)
            v = tk.StringVar(value=default)
            e = ttk.Entry(meta, textvariable=v)
            e.grid(row=i, column=1, sticky="we", padx=6)
            e.bind("<KeyRelease>", self._mark_map_dirty)
            self.map_meta[k.split()[-1]] = v
        ttk.Button(meta, text="选择背景图片…", command=lambda: self._pick_bg_path()).grid(row=len(rows)+len(extra)-1, column=2, padx=4)

        mode = ttk.LabelFrame(left, text="画布工具（左键按当前模式绘制，右键选择已有框）", padding=6)
        mode.pack(fill="x", pady=(10, 6))
        self.draw_mode = tk.StringVar(value="col")
        ttk.Radiobutton(mode, text="碰撞箱", value="col", variable=self.draw_mode,
                command=lambda: self._set_draw_mode("col")).pack(side="left")
        ttk.Radiobutton(mode, text="触发器", value="trig", variable=self.draw_mode,
                command=lambda: self._set_draw_mode("trig")).pack(side="left", padx=(12, 18))
        ttk.Button(mode, text="放大 +", command=self.zoom_in).pack(side="left")
        ttk.Button(mode, text="缩小 -", command=self.zoom_out).pack(side="left", padx=5)
        ttk.Button(mode, text="重置 100%", command=lambda: self.set_zoom(1.0)).pack(side="left")
        self.zoom_hint = tk.StringVar(value="当前缩放：135%")
        ttk.Label(mode, textvariable=self.zoom_hint, foreground="#687080").pack(side="left", padx=12)
        ttk.Label(mode, text="红色=碰撞箱", foreground="#d62728").pack(side="left", padx=6)
        ttk.Label(mode, text="蓝色=触发器", foreground="#087fbe").pack(side="left", padx=6)

        canvas_frame = ttk.LabelFrame(left, text="底图（拖拽新建；右键已有框可选中编辑）", padding=6)
        canvas_frame.pack(fill="both", expand=True)
        self.canvas = tk.Canvas(canvas_frame, bg="#333", highlightthickness=0, scrollregion=(0,0,2400,1600))
        hb = ttk.Scrollbar(canvas_frame, orient="horizontal", command=self.canvas.xview)
        vb = ttk.Scrollbar(canvas_frame, orient="vertical", command=self.canvas.yview)
        self.canvas.configure(xscrollcommand=hb.set, yscrollcommand=vb.set)
        hb.pack(side="bottom", fill="x"); vb.pack(side="right", fill="y")
        self.canvas.pack(side="left", fill="both", expand=True)
        self._draw_state = None   # ("col"|"trig", x1,y1)
        self._bg_photo = None
        self.canvas.bind("<ButtonPress-1>", self._canvas_press1)
        self.canvas.bind("<B1-Motion>", self._canvas_drag)
        self.canvas.bind("<ButtonRelease-1>", self._canvas_release1)
        self.canvas.bind("<ButtonPress-3>", self._canvas_press3)
        self.canvas.bind("<MouseWheel>", self._on_canvas_mousewheel)
        self.canvas.bind("<Button-4>", self._on_canvas_mousewheel)
        self.canvas.bind("<Button-5>", self._on_canvas_mousewheel)
        ttk.Button(left, text="重绘底图画布", command=self.redraw_canvas).pack(anchor="w", pady=4)

        # 右：collision / trigger 列表与表单（可滚动，避免小窗口下表单被截断）
        right = ttk.Frame(body)
        body.add(right, weight=3)
        # 右侧用 Canvas + 滚动条包裹，确保所有表单都可见
        self._right_canvas = tk.Canvas(right, highlightthickness=0)
        right_vb = ttk.Scrollbar(right, orient="vertical", command=self._right_canvas.yview)
        self._right_canvas.configure(yscrollcommand=right_vb.set)
        right_vb.pack(side="right", fill="y")
        self._right_canvas.pack(side="left", fill="both", expand=True)
        right_inner = ttk.Frame(self._right_canvas)
        self._right_win = self._right_canvas.create_window((0, 0), window=right_inner, anchor="nw")
        right_inner.bind("<Configure>",
            lambda e: self._right_canvas.configure(scrollregion=self._right_canvas.bbox("all")))
        # 让内部框架宽度跟随画布，表单才能横向撑满
        self._right_canvas.bind("<Configure>",
            lambda e: self._right_canvas.itemconfig(self._right_win, width=e.width))
        # 鼠标滚轮滚动右侧面板
        def _on_mwheel(ev):
            self._right_canvas.yview_scroll(int(-ev.delta / 120), "units")
        self._right_canvas.bind("<MouseWheel>", _on_mwheel)

        cf = ttk.LabelFrame(right_inner, text="碰撞箱（地图不可通行区域）", padding=8)
        cf.pack(fill="x")
        self.col_list = tk.Listbox(cf, height=6, exportselection=False)
        self.col_list.pack(side="left", fill="both", expand=True)
        self.col_list.bind("<<ListboxSelect>>", self.load_col_form)
        cbar = ttk.Frame(cf)
        cbar.pack(side="left", padx=(8, 0), fill="y")
        ttk.Button(cbar, text="新增", command=self.add_col).pack(fill="x")
        ttk.Button(cbar, text="删除", command=self.del_col).pack(fill="x", pady=4)
        self.col_form = ttk.LabelFrame(right_inner, text="编辑选中的碰撞箱（坐标与尺寸）", padding=8)
        self.col_form.pack(fill="x", pady=(8,0))
        self.col_vars = {}
        for i, (k, label) in enumerate((("x", "X 坐标"), ("y", "Y 坐标"),
                                        ("w", "宽度"), ("h", "高度"))):
            ttk.Label(self.col_form, text=label).grid(row=0, column=i*2, padx=2, pady=2)
            v = tk.StringVar()
            e = ttk.Entry(self.col_form, textvariable=v, width=8)
            e.grid(row=0, column=i*2+1, padx=2, pady=2)
            e.bind("<Return>", lambda ev: self.apply_col_form())
            self.col_vars[k] = v
        ttk.Button(self.col_form, text="应用碰撞箱修改", command=self.apply_col_form).grid(row=1, column=0, columnspan=8, pady=4)

        tf = ttk.LabelFrame(right_inner, text="触发器（区域交互事件）", padding=8)
        tf.pack(fill="x", pady=(10,0))
        self.trig_list = tk.Listbox(tf, height=6, exportselection=False)
        self.trig_list.pack(side="left", fill="both", expand=True)
        self.trig_list.bind("<<ListboxSelect>>", self.load_trig_form)
        tbar = ttk.Frame(tf)
        tbar.pack(side="left", padx=(8,0), fill="y")
        ttk.Button(tbar, text="新增", command=self.add_trig).pack(fill="x")
        ttk.Button(tbar, text="删除", command=self.del_trig).pack(fill="x", pady=4)

        tform = ttk.LabelFrame(right_inner, text="编辑选中的触发器", padding=8)
        tform.pack(fill="x", pady=(10,0))
        self.trig_vars = {}
        for row, (k, width, label) in enumerate([("id",32,"触发器 ID"),("label",32,"显示名称"),
                                                  ("rect_x",8,"X"),("rect_y",8,"Y"),
                                                  ("rect_w",8,"宽度"),("rect_h",8,"高度")]):
            col = 0 if row<4 else 2*(row-4)
            ttk.Label(tform, text=label).grid(row=row if row<4 else 4, column=col, sticky="w", padx=4, pady=3)
            v = tk.StringVar()
            e = ttk.Entry(tform, textvariable=v, width=width if width else 10)
            e.grid(row=row if row<4 else 4, column=col+1, sticky="w", padx=2, pady=3)
            self.trig_vars[k] = v
        # kind：普通触发器 / NPC 角色
        ttk.Label(tform, text="类型").grid(row=5, column=0, sticky="w", padx=4, pady=3)
        self.trig_kind = tk.StringVar(value="trigger")
        kind_box = ttk.Combobox(tform, textvariable=self.trig_kind, width=12, state="readonly",
                                values=["trigger", "npc"])
        kind_box.grid(row=5, column=1, sticky="w", padx=2, pady=3)
        # active / repeatable
        self.trig_active = tk.BooleanVar(value=True)
        self.trig_repeat = tk.BooleanVar(value=False)
        ttk.Checkbutton(tform, text="启用（可交互）", variable=self.trig_active).grid(row=5, column=2, sticky="w", columnspan=2)
        ttk.Checkbutton(tform, text="允许重复触发", variable=self.trig_repeat).grid(row=5, column=4, sticky="w", columnspan=2)
        ttk.Label(tform, text="动作 actions（JSON 数组）").grid(row=6, column=0, sticky="nw", pady=4)
        self.trig_actions = tk.Text(tform, width=56, height=6)
        self.trig_actions.grid(row=6, column=1, columnspan=5, pady=4, sticky="we")
        tform.columnconfigure(1, weight=1)
        ttk.Button(tform, text="应用触发器修改", command=self.apply_trig_form).grid(row=7, column=0, columnspan=6, pady=4)

    # ---------- 地图：加载 ----------
    def _try_init(self, arg):
        if arg.startswith("map:"): arg = arg[4:]
        # 先按路径
        if os.path.exists(arg):
            self.load_map(arg); return
        # 按 id 在 maps/ 下找
        p1 = os.path.join(MAP_DIR, arg + ".json")
        if os.path.exists(p1):
            self.load_map(p1); return
        # registry maps 查 file 字段
        if os.path.exists(REG_PATH):
            try:
                for m in load_json(REG_PATH).get("maps", []):
                    if m.get("id") == arg:
                        rel = m.get("file","")
                        p2 = os.path.join(DATA_DIR, rel)
                        if os.path.exists(p2):
                            self.load_map(p2); return
            except Exception: pass
        messagebox.showwarning("未找到", f"无法定位地图：{arg}")

    def choose_map(self):
        p = filedialog.askopenfilename(title="选择地图 JSON",
                  filetypes=[("JSON","*.json")], initialdir=MAP_DIR)
        if p: self.load_map(p)

    def new_map(self):
        self.map_data = {
            "id": "new_map", "name": "新地图", "layer": "新地图 · 一层",
            "world_size": [1280, 720], "spawn": [100, 100],
            "background_color": [50, 120, 180],
            "background_rects": [], "decorations": [],
            "collision_boxes": [], "buildings": [], "triggers": []
        }
        self.map_path = None
        self.current_map_id = None
        self.map_dirty = True
        self.map_meta["id"].set("new_map")
        self.map_meta["name"].set("新地图")
        self.map_meta["layer"].set("新地图 · 一层")
        self.map_meta["spawn"].set("[100, 100]")
        self.map_meta["world_size"].set("[1280, 720]")
        self.map_meta["background_color"].set("[50,120,180]")
        self.map_meta["background_image"].set("")
        self.refresh_map_lists()
        self.redraw_canvas()

    def load_map(self, path):
        try:
            data = load_json(path)
        except Exception as e:
            messagebox.showerror("读取失败", f"{path}\n{e}"); return
        self.map_data = data
        self.map_path = path
        self.map_dirty = False
        self.current_map_id = data.get("id") or os.path.splitext(os.path.basename(path))[0]
        self.map_meta["id"].set(str(data.get("id", "")))
        self.map_meta["name"].set(str(data.get("name", "")))
        self.map_meta["layer"].set(str(data.get("layer", "")))
        self.map_meta["spawn"].set(json.dumps(data.get("spawn", [0,0])))
        self.map_meta["world_size"].set(json.dumps(data.get("world_size", [1280,720])))
        self.map_meta["background_color"].set(json.dumps(data.get("background_color", [50,120,180])))
        self.map_meta["background_image"].set(str(data.get("background_image", "")))
        self.refresh_map_lists()
        self.redraw_canvas()

    def refresh_map_lists(self):
        self.col_list.delete(0, "end")
        for i, box in enumerate(self.map_data.get("collision_boxes") or []):
            self.col_list.insert("end", f"{i} {tuple(box)}")
        self.trig_list.delete(0, "end")
        for t in self.map_data.get("triggers") or []:
            st = "✓" if t.get("active") else "✗"
            kind_tag = "👤" if (t.get("kind") or "trigger").lower() == "npc" else "⬚"
            self.trig_list.insert("end", f"{st} {kind_tag} {t.get('id')} [{t.get('label','')}] rect={tuple(t.get('rect',[]))}")

    # ---------- 地图：保存 ----------
    def save_map_as(self):
        p = filedialog.asksaveasfilename(title="另存地图 JSON",
            defaultextension=".json", initialfile=(self.map_meta["id"].get() or "map")+".json",
            initialdir=MAP_DIR, filetypes=[("JSON","*.json")])
        if p: self.map_path = p; self.save_map()

    def _collect_map_meta(self):
        def parse_list(s, length=None, fallback=None):
            try:
                v = json.loads(s)
                if isinstance(v, list):
                    if length is None or len(v)==length: return v
            except Exception: pass
            return fallback
        self.map_data["id"] = self.map_meta["id"].get().strip() or self.map_data.get("id") or "new_map"
        self.map_data["name"] = self.map_meta["name"].get().strip()
        self.map_data["layer"] = self.map_meta["layer"].get().strip()
        self.map_data["spawn"] = parse_list(self.map_meta["spawn"].get(), 2, self.map_data.get("spawn", [0,0]))
        self.map_data["world_size"] = parse_list(self.map_meta["world_size"].get(), 2, self.map_data.get("world_size", [1280,720]))
        self.map_data["background_color"] = parse_list(self.map_meta["background_color"].get(), 3, self.map_data.get("background_color", [50,120,180]))
        self.map_data["background_image"] = self.map_meta["background_image"].get().strip()

    def save_map(self):
        if self.map_data is None:
            messagebox.showwarning("无数据", "先加载或新建地图"); return
        if self.col_list.curselection():
            if not self._apply_col_form(show_error=True): return
        if self.trig_list.curselection():
            if not self._apply_trig_form(show_error=True): return
        self._collect_map_meta()
        if not self.map_path:
            self.map_path = os.path.join(MAP_DIR, self.map_data["id"] + ".json")
        dump_json(self.map_path, self.map_data)
        self.map_dirty = False
        self.current_map_id = self.map_data["id"]
        self.refresh_registry_hint(auto_add_map=True)
        messagebox.showinfo("已保存", f"地图已保存：\n{self.map_path}\n\nregistry 已同步（若缺失已补齐）。")

    # ---------- 画布绘制 ----------
    def redraw_canvas(self):
        self.canvas.delete("all")
        if self.map_data is None: return
        self._collect_map_meta()
        w,h = self.map_data.get("world_size") or [1280,720]
        screen_w = int(w * self.zoom)
        screen_h = int(h * self.zoom)
        self.canvas.configure(scrollregion=(0,0,screen_w,screen_h))
        # 底图 or 纯色
        bg_img = self.map_meta["background_image"].get()
        if bg_img and os.path.exists(bg_img):
            try:
                from PIL import Image, ImageTk
                img = Image.open(bg_img)
                # 只在视图层放大，不修改底层地图数据
                img = img.resize((screen_w, screen_h), Image.LANCZOS)
                self._bg_photo = ImageTk.PhotoImage(img)
                self.canvas.create_image(0,0, anchor="nw", image=self._bg_photo)
            except Exception as e:
                messagebox.showwarning("底图加载失败", f"{bg_img}\n{e}")
                self._fill_bg_color(screen_w, screen_h)
        else:
            self._fill_bg_color(screen_w, screen_h)
        # 栅格（TILE）
        tile = 32
        for x in range(0, screen_w, int(tile * self.zoom)):
            self.canvas.create_line(x,0,x,screen_h, fill="grey30")
        for y in range(0, screen_h, int(tile * self.zoom)):
            self.canvas.create_line(0,y,screen_w,y, fill="grey30")
        # 碰撞箱
        for i, b in enumerate(self.map_data.get("collision_boxes") or []):
            x,y,bw,bh = b
            sx1, sy1 = x * self.zoom, y * self.zoom
            sx2, sy2 = (x + bw) * self.zoom, (y + bh) * self.zoom
            self.canvas.create_rectangle(sx1,sy1,sx2,sy2, outline="#d62728", width=3,
                                         dash=(4,2), tags=("collision", f"collision:{i}"))
        # 触发器
        for i, t in enumerate(self.map_data.get("triggers") or []):
            x,y,bw,bh = t.get("rect", [0,0,0,0])
            sx1, sy1 = x * self.zoom, y * self.zoom
            sx2, sy2 = (x + bw) * self.zoom, (y + bh) * self.zoom
            color = "#087fbe" if t.get("active") else "#7f8c8d"
            kind = (t.get("kind") or "trigger").lower()
            if kind == "npc":
                # 角色：用圆形表示（后期可替换为图片），上方显示名字
                cx = (sx1 + sx2) / 2
                cy = (sy1 + sy2) / 2
                r = max(8, min(sx2 - sx1, sy2 - sy1) / 2)
                fill_color = "#e74c3c" if t.get("active") else "#95a5a6"
                self.canvas.create_oval(cx - r, cy - r, cx + r, cy + r,
                                        outline=color, width=2, fill=fill_color,
                                        tags=("trigger", f"trigger:{i}"))
                # 角色头顶文字：名字（label），无 label 则用 id
                name = t.get("label") or t.get("id", "")
                self.canvas.create_text(cx, cy - r - 10, anchor="s", text=name,
                                        fill=color, font=("Microsoft YaHei", 10, "bold"),
                                        tags=("trigger", f"trigger:{i}"))
                # 圆内显示名字首字或简短标识
                short = (t.get("label") or t.get("id") or "")[:1]
                if short:
                    self.canvas.create_text(cx, cy, anchor="center", text=short,
                                            fill="white", font=("Microsoft YaHei", 12, "bold"),
                                            tags=("trigger", f"trigger:{i}"))
            else:
                # 普通触发器：矩形
                self.canvas.create_rectangle(sx1,sy1,sx2,sy2, outline=color, width=2,
                                             tags=("trigger", f"trigger:{i}"))
                self.canvas.create_text(sx1+4, sy1+4, anchor="nw", text=f"{t.get('id')}\n{t.get('label','')}",
                                        fill=color, tags=("trigger", f"trigger:{i}"))
        # spawn
        sx, sy = self.map_data.get("spawn", [0,0])
        self.canvas.create_oval(sx*self.zoom-8, sy*self.zoom-8, sx*self.zoom+8, sy*self.zoom+8,
                                fill="#ffd700", outline="black")

    def _fill_bg_color(self, w, h):
        try:
            r,g,b = self.map_data.get("background_color", [50,120,180])
            color = f"#{int(r):02x}{int(g):02x}{int(b):02x}"
        except Exception: color="#4f8bd6"
        self.canvas.create_rectangle(0,0,w,h, fill=color, outline="")

    def _world_to_screen(self, x, y):
        return x * self.zoom, y * self.zoom

    def _screen_to_world(self, x, y):
        return x / self.zoom, y / self.zoom

    def zoom_in(self):
        self.set_zoom(min(self.zoom * 1.25, 2.5))

    def zoom_out(self):
        self.set_zoom(max(self.zoom / 1.25, 0.6))

    def set_zoom(self, value):
        self.zoom = max(0.6, min(float(value), 2.5))
        self.zoom_hint.set(f"当前缩放：{round(self.zoom * 100)}%")
        self.redraw_canvas()

    def _on_canvas_mousewheel(self, event):
        if not hasattr(event, "delta"):
            delta = -1 if getattr(event, "num", 4) == 5 else 1
        else:
            delta = event.delta
        factor = 1.15 if delta > 0 else 1/1.15
        self.set_zoom(self.zoom * factor)

    def _canvas_press1(self, ev):
        if not self.map_data:
            messagebox.showwarning("未加载地图", "请先点击「加载地图」或新建地图，再在画布上拖拽。", parent=self)
            return
        sx, sy = self.canvas.canvasx(ev.x), self.canvas.canvasy(ev.y)
        x, y = self._screen_to_world(sx, sy)
        self._draw_state = (self.draw_mode.get(), int(x), int(y))
        self._rubber = self.canvas.create_rectangle(sx,sy,sx,sy, outline="yellow", dash=(2,2))

    def _canvas_press3(self, ev):
        sx, sy = self.canvas.canvasx(ev.x), self.canvas.canvasy(ev.y)
        self._select_canvas_item(sx, sy)

    def _set_draw_mode(self, mode):
        self.draw_mode.set(mode)

    def _select_canvas_item(self, x, y):
        """优先选择碰撞箱，再选择触发器；避免被覆盖层挡住可编辑对象。"""
        items = self.canvas.find_overlapping(x, y, x, y)
        for item in reversed(items):
            tags = self.canvas.gettags(item)
            collision_index = None
            trigger_index = None
            for tag in tags:
                kind, sep, index = tag.partition(":")
                if sep and kind == "collision":
                    collision_index = int(index)
                elif sep and kind == "trigger":
                    trigger_index = int(index)
            if collision_index is not None:
                self.col_list.selection_clear(0, "end")
                self.col_list.selection_set(collision_index)
                self.col_list.see(collision_index)
                self.load_col_form()
                return True
            if trigger_index is not None:
                self.trig_list.selection_clear(0, "end")
                self.trig_list.selection_set(trigger_index)
                self.trig_list.see(trigger_index)
                self.load_trig_form()
                return True
        return False

    def _canvas_drag(self, ev):
        if not self._draw_state: return
        sx2, sy2 = self.canvas.canvasx(ev.x), self.canvas.canvasy(ev.y)
        _,x1,y1 = self._draw_state
        self.canvas.coords(self._rubber, x1 * self.zoom, y1 * self.zoom, sx2, sy2)

    def _canvas_release1(self, ev):
        if not self._draw_state: return
        try:
            mode, x1, y1 = self._draw_state
            sx2, sy2 = self.canvas.canvasx(ev.x), self.canvas.canvasy(ev.y)
            x2, y2 = self._screen_to_world(sx2, sy2)
            self._draw_state = None
            if hasattr(self, "_rubber"): self.canvas.delete(self._rubber)
            x = min(x1,x2); y = min(y1,y2); bw = abs(x2-x1); bh = abs(y2-y1)
            if bw < 3 or bh < 3: return
            if mode == "col":
                self.map_data.setdefault("collision_boxes", []).append([int(x), int(y), int(bw), int(bh)])
            else:
                tid = self._prompt_new_trigger_id()
                if tid is None: return  # 用户取消
                self.map_data.setdefault("triggers", []).append({
                    "id": tid, "rect": [int(x), int(y), int(bw), int(bh)], "label": tid, "kind": "trigger",
                    "active": True, "repeatable": False, "actions": []
                })
            self.map_dirty = True
            self.refresh_map_lists(); self.redraw_canvas()
            if mode == "col":
                self.col_list.selection_set(self.col_list.size() - 1)
                self.load_col_form()
            else:
                self.trig_list.selection_set(self.trig_list.size() - 1)
                self.load_trig_form()
        except Exception as e:
            import traceback
            traceback.print_exc()
            messagebox.showerror("创建失败", f"{type(e).__name__}: {e}", parent=self)

    # ---------- 碰撞箱表单 ----------
    def add_col(self):
        boxes = self.map_data.setdefault("collision_boxes", [])
        boxes.append([100, 100, 64, 64])
        self.refresh_map_lists(); self.redraw_canvas()
        index = len(boxes) - 1
        self.col_list.selection_set(index); self.col_list.see(index); self.load_col_form()

    def load_col_form(self, ev=None):
        sel = self.col_list.curselection()
        if not sel: return
        i = sel[0]
        x,y,w,h = self.map_data["collision_boxes"][i]
        for k,v in zip(("x","y","w","h"),(x,y,w,h)): self.col_vars[k].set(str(v))

    def apply_col_form(self):
        self._apply_col_form(show_error=True)

    def _apply_col_form(self, show_error=False):
        sel = self.col_list.curselection()
        if not sel: return True
        i = sel[0]
        try:
            vals = [int(self.col_vars[k].get()) for k in ("x","y","w","h")]
        except Exception:
            if show_error: messagebox.showerror("格式错误", "碰撞箱的 X、Y、宽度、高度必须是整数")
            return False
        if vals[2] <= 0 or vals[3] <= 0:
            if show_error: messagebox.showerror("格式错误", "碰撞箱的宽度和高度必须大于 0")
            return False
        self.map_data["collision_boxes"][i] = vals
        self.map_dirty = True
        self.refresh_map_lists(); self.redraw_canvas()
        self.col_list.selection_set(i); self.col_list.see(i); self.load_col_form()
        return True

    def del_col(self):
        sel = self.col_list.curselection()
        if not sel: return
        if not messagebox.askyesno("确认删除", "确定删除选中的碰撞箱吗？"): return
        del self.map_data["collision_boxes"][sel[0]]
        self.map_dirty = True
        self.refresh_map_lists(); self.redraw_canvas()

    # ---------- 触发器表单 ----------
    def _prompt_new_trigger_id(self, existing=None):
        """弹出对话框让用户输入触发器 ID；不填或取消时返回 None（取消创建）。
        existing 传当前触发器列表，用于查重。"""
        existing = existing if existing is not None else self.map_data.get("triggers", [])
        used = {t.get("id") for t in existing}
        while True:
            tid = simpledialog.askstring(
                "新触发器 ID",
                "请输入触发器 ID（如 npc_librarian / door_classroom_101 / stairs_to_2f）：",
                parent=self,
            )
            if tid is None:
                return None  # 用户点了取消
            tid = tid.strip()
            if not tid:
                messagebox.showerror("ID 不能为空", "请输入一个非空 ID，或点取消放弃创建。", parent=self)
                continue
            if tid in used:
                messagebox.showerror("ID 已存在", f"已存在 ID：{tid}\n请换一个。", parent=self)
                continue
            return tid

    def add_trig(self):
        triggers = self.map_data.setdefault("triggers", [])
        tid = self._prompt_new_trigger_id(existing=triggers)
        if tid is None: return  # 用户取消
        triggers.append({
            "id": tid, "rect": [100, 100, 96, 64], "label": tid, "kind": "trigger",
            "active": True, "repeatable": False, "actions": []
        })
        self.map_dirty = True
        self.refresh_map_lists(); self.redraw_canvas()
        index = len(triggers) - 1
        self.trig_list.selection_set(index); self.trig_list.see(index); self.load_trig_form()

    def load_trig_form(self, ev=None):
        sel = self.trig_list.curselection()
        if not sel: return
        t = self.map_data["triggers"][sel[0]]
        self.trig_vars["id"].set(t.get("id",""))
        self.trig_vars["label"].set(t.get("label",""))
        r = t.get("rect",[0,0,0,0])
        for k,v in zip(("rect_x","rect_y","rect_w","rect_h"), r): self.trig_vars[k].set(str(v))
        self.trig_kind.set(t.get("kind", "trigger"))
        self.trig_active.set(bool(t.get("active")))
        self.trig_repeat.set(bool(t.get("repeatable")))
        self.trig_actions.delete("1.0","end")
        self.trig_actions.insert("1.0", json.dumps(t.get("actions",[]), ensure_ascii=False, indent=2))

    def apply_trig_form(self):
        self._apply_trig_form(show_error=True)

    def _apply_trig_form(self, show_error=False):
        sel = self.trig_list.curselection()
        if not sel: return True
        t = self.map_data["triggers"][sel[0]]
        tid = self.trig_vars["id"].get().strip()
        if not tid:
            if show_error: messagebox.showerror("格式错误", "触发器 ID 不能为空")
            return False
        if any(i != sel[0] and other.get("id") == tid
               for i, other in enumerate(self.map_data.get("triggers") or [])):
            if show_error: messagebox.showerror("格式错误", f"触发器 ID 已存在：{tid}")
            return False
        t["id"] = tid
        t["label"] = self.trig_vars["label"].get().strip()
        try:
            rect = [int(self.trig_vars[k].get()) for k in ("rect_x","rect_y","rect_w","rect_h")]
        except Exception:
            if show_error: messagebox.showerror("格式错误", "触发器 X、Y、宽度、高度必须是整数")
            return False
        if rect[2] <= 0 or rect[3] <= 0:
            if show_error: messagebox.showerror("格式错误", "触发器宽度和高度必须大于 0")
            return False
        t["rect"] = rect
        t["kind"] = self.trig_kind.get() or "trigger"
        t["active"] = bool(self.trig_active.get())
        t["repeatable"] = bool(self.trig_repeat.get())
        s = self.trig_actions.get("1.0","end").strip()
        try:
            t["actions"] = json.loads(s) if s else []
            if not isinstance(t["actions"], list):
                raise ValueError("必须是数组")
        except Exception:
            if show_error: messagebox.showerror("格式错误", "动作必须是合法的 JSON 数组")
            return False
        self.map_dirty = True
        self.refresh_map_lists(); self.redraw_canvas()
        self.trig_list.selection_set(sel[0]); self.trig_list.see(sel[0]); self.load_trig_form()
        return True

    def del_trig(self):
        sel = self.trig_list.curselection()
        if not sel: return
        if not messagebox.askyesno("确认删除", "确定删除选中的触发器吗？"): return
        del self.map_data["triggers"][sel[0]]
        self.map_dirty = True
        self.refresh_map_lists(); self.redraw_canvas()

    def _pick_bg_path(self):
        p = filedialog.askopenfilename(title="选择底图",
              filetypes=[("Images","*.png *.jpg *.jpeg *.bmp *.gif")])
        if p:
            self.map_meta["background_image"].set(p)
            self.map_dirty = True
            self.redraw_canvas()

    # =====================================================
    # 章节 Tab
    # =====================================================
    def _build_chapter_tab(self):
        bar = ttk.Frame(self.chapter_tab)
        bar.pack(fill="x", pady=(0,8))
        ttk.Button(bar, text="加载章节", command=self.choose_chapter).pack(side="left")
        ttk.Button(bar, text="新建章节", command=self.new_chapter).pack(side="left", padx=6)
        ttk.Button(bar, text="保存", style="Action.TButton", command=self.save_chapter).pack(side="left", padx=8)
        ttk.Button(bar, text="另存为…", command=self.save_chapter_as).pack(side="left")

        panes = ttk.Panedwindow(self.chapter_tab, orient="horizontal")
        panes.pack(fill="both", expand=True)
        left = ttk.Frame(panes); panes.add(left, weight=2)
        right = ttk.Frame(panes); panes.add(right, weight=5)

        # 左：章节基础信息 + 节点列表
        meta = ttk.LabelFrame(left, text="章节基础信息", padding=8)
        meta.pack(fill="x")
        self.ch_meta = {}
        for k in ("id","title","start_node","next","return_to"):
            ttk.Label(meta, text=k).pack(anchor="w")
            v = tk.StringVar()
            entry = ttk.Entry(meta, textvariable=v)
            entry.pack(fill="x", pady=(0,4))
            entry.bind("<KeyRelease>", self._mark_chapter_dirty)
            self.ch_meta[k] = v

        box = ttk.LabelFrame(left, text="节点 nodes（InternalID）", padding=8)
        box.pack(fill="both", expand=True, pady=(8,0))
        self.node_list = tk.Listbox(box, exportselection=False)
        self.node_list.pack(side="left", fill="both", expand=True)
        self.node_list.bind("<<ListboxSelect>>", self.load_node_form)
        bbar = ttk.Frame(box)
        bbar.pack(side="left", padx=(6,0), fill="y")
        ttk.Button(bbar, text="新增", command=self.add_node).pack(fill="x")
        ttk.Button(bbar, text="删除", command=self.del_node).pack(fill="x", pady=4)
        ttk.Button(bbar, text="复制为选项专用节点", command=self.clone_as_choice).pack(fill="x")

        # 右：节点表单
        self.node_form = ttk.LabelFrame(right, text="节点编辑", padding=10)
        self.node_form.pack(fill="both", expand=True)
        self.node_vars = {}
        fields = [("speaker",24), ("portrait",24), ("background",24),
                  ("bgm",24), ("cg",24), ("next",24)]
        for row, (k, w) in enumerate(fields):
            ttk.Label(self.node_form, text=k).grid(row=row, column=0, sticky="w", padx=4, pady=4)
            v = tk.StringVar()
            ttk.Entry(self.node_form, textvariable=v, width=w).grid(row=row, column=1, sticky="w", padx=4)
            self.node_vars[k] = v
        ttk.Label(self.node_form, text="text").grid(row=len(fields), column=0, sticky="nw", padx=4, pady=4)
        self.node_text = tk.Text(self.node_form, width=72, height=5)
        self.node_text.grid(row=len(fields), column=1, sticky="we", pady=4)
        self.node_form.columnconfigure(1, weight=1)

        ttk.Label(self.node_form, text="on_enter (JSON action 数组)").grid(row=len(fields)+1, column=0, sticky="nw")
        self.node_onenter = tk.Text(self.node_form, width=72, height=5)
        self.node_onenter.grid(row=len(fields)+1, column=1, sticky="we", pady=4)

        opts = ttk.LabelFrame(self.node_form, text="options（数组：{text, next, effects(JSON)}；选项节点 next 留空）", padding=8)
        opts.grid(row=len(fields)+2, column=0, columnspan=2, sticky="we", pady=8)
        self.node_options = tk.Text(opts, width=96, height=8)
        self.node_options.pack(fill="both", expand=True)
        tip = (
            '示例：\n'
            '[ {"text":"选项一","next":"n5a","effects":[{"type":"stat","op":"add","stat":"wisdom","value":3}]},\n'
            '  {"text":"选项二","next":"n5b","effects":[{"type":"flag","key":"prologue_route","value":"friendly"}]} ]'
        )
        ttk.Label(opts, text=tip, foreground="#777").pack(anchor="w", pady=(6,0))

        btns = ttk.Frame(self.node_form)
        btns.grid(row=len(fields)+3, column=0, columnspan=2, pady=(8,0))
        ttk.Button(btns, text="应用节点修改", style="Action.TButton", command=self.apply_node_form).pack(side="left", padx=4)
        ttk.Label(btns, text="（保存章节时会验证 next/start_node 引用有效性）", foreground="#666").pack(side="left", padx=8)

    def choose_chapter(self):
        p = filedialog.askopenfilename(title="加载章节 JSON",
            initialdir=CHAPTER_DIR, filetypes=[("JSON","*.json")])
        if p: self.load_chapter(p)

    def new_chapter(self):
        self.current_chapter = {
            "id": "new_chapter", "title": "新章节", "start_node": "n1",
            "next": None, "return_to": "map",
            "nodes": {"n1": {"speaker": "旁白", "text": "（新章节的第一句话。）", "next": None}}
        }
        self.chapter_path = None
        self.chapter_dirty = True
        self._fill_ch_meta()
        self.refresh_node_list()
        self.node_list.select_set(0)
        self.load_node_form()

    def load_chapter(self, path):
        try:
            data = load_json(path)
        except Exception as e:
            messagebox.showerror("读取失败", f"{path}\n{e}"); return
        self.current_chapter = data
        self.chapter_path = path
        self.chapter_dirty = False
        self._fill_ch_meta()
        self.refresh_node_list()

    def _fill_ch_meta(self):
        for k in ("id","title","start_node","return_to"):
            self.ch_meta[k].set(str(self.current_chapter.get(k) or ""))
        nxt = self.current_chapter.get("next")
        self.ch_meta["next"].set(str(nxt) if nxt is not None else "")

    def refresh_node_list(self):
        self.node_list.delete(0, "end")
        nodes = self.current_chapter.get("nodes") or {}
        for nid in nodes.keys():
            self.node_list.insert("end", nid)

    def load_node_form(self, ev=None):
        sel = self.node_list.curselection()
        if not sel: return
        nid = self.node_list.get(sel[0])
        node = self.current_chapter["nodes"].get(nid, {})
        for k in ("speaker","portrait","background","bgm","cg","next"):
            self.node_vars[k].set(str(node.get(k) or ""))
        self.node_text.delete("1.0","end")
        self.node_text.insert("1.0", node.get("text", ""))
        self.node_onenter.delete("1.0","end")
        self.node_onenter.insert("1.0", json.dumps(node.get("on_enter") or [], ensure_ascii=False, indent=2))
        self.node_options.delete("1.0","end")
        self.node_options.insert("1.0", json.dumps(node.get("options") or [], ensure_ascii=False, indent=2))
        self._cur_node = nid

    def apply_node_form(self):
        if not getattr(self, "_cur_node", None): return
        nid = self._cur_node
        node = self.current_chapter["nodes"].setdefault(nid, {})
        for k in ("speaker","portrait","background","bgm","cg"):
            node[k] = self.node_vars[k].get() or None
        nxt = self.node_vars["next"].get().strip()
        node["next"] = nxt if nxt else None
        node["text"] = self.node_text.get("1.0","end").rstrip()
        s = self.node_onenter.get("1.0","end").strip()
        try: node["on_enter"] = json.loads(s) if s else []
        except Exception: messagebox.showerror("on_enter 必须是 JSON 数组", s); return
        s = self.node_options.get("1.0","end").strip()
        try: node["options"] = json.loads(s) if s else []
        except Exception: messagebox.showerror("options 必须是 JSON 数组", s); return
        self.chapter_dirty = True

    def add_node(self):
        i = 1
        while f"n{i}" in (self.current_chapter.get("nodes") or {}): i += 1
        nid = f"n{i}"
        self.current_chapter.setdefault("nodes", {})[nid] = {"speaker":"旁白","text":"（新节点。）","next":None}
        self.chapter_dirty = True
        self.refresh_node_list()
        self.node_list.selection_clear(0,"end")
        idx = list(self.current_chapter["nodes"].keys()).index(nid)
        self.node_list.selection_set(idx)
        self.load_node_form()

    def del_node(self):
        sel = self.node_list.curselection()
        if not sel: return
        nid = self.node_list.get(sel[0])
        if len(self.current_chapter.get("nodes") or {}) <= 1:
            messagebox.showwarning("不可删", "至少保留一个节点"); return
        if messagebox.askyesno("确认删除", f"删除节点 {nid}？"):
            del self.current_chapter["nodes"][nid]
            self.chapter_dirty = True
            self.refresh_node_list()

    def clone_as_choice(self):
        sel = self.node_list.curselection()
        if not sel: return
        nid = self.node_list.get(sel[0])
        src = self.current_chapter["nodes"].get(nid) or {}
        newid = nid + "_choice"
        i = 1
        while newid in self.current_chapter["nodes"]:
            newid = f"{nid}_choice{i}"
            i += 1
        self.current_chapter["nodes"][newid] = copy.deepcopy({**src, "next": None})
        self.chapter_dirty = True
        self.refresh_node_list()

    def save_chapter_as(self):
        p = filedialog.asksaveasfilename(title="另存章节",
            defaultextension=".json", initialfile=(self.ch_meta["id"].get() or "chapter")+".json",
            initialdir=CHAPTER_DIR, filetypes=[("JSON","*.json")])
        if p: self.chapter_path = p; self.save_chapter()

    def save_chapter(self):
        if not self.current_chapter:
            messagebox.showwarning("无数据","先加载或新建章节"); return
        for k in ("id","title","start_node","return_to"):
            self.current_chapter[k] = self.ch_meta[k].get().strip() or self.current_chapter.get(k)
        nxt = self.ch_meta["next"].get().strip()
        self.current_chapter["next"] = nxt if nxt else None
        # 校验
        start = self.current_chapter.get("start_node")
        nodes = self.current_chapter.get("nodes") or {}
        if start not in nodes:
            messagebox.showerror("校验失败", f"start_node={start} 不在 nodes 里"); return
        for nid, node in nodes.items():
            if isinstance(node.get("next"), str) and node["next"] and node["next"] not in nodes:
                messagebox.showerror("校验失败", f"节点 {nid} 的 next={node['next']} 不存在"); return
            for opt in node.get("options") or []:
                if isinstance(opt.get("next"), str) and opt["next"] and opt["next"] not in nodes:
                    messagebox.showerror("校验失败", f"节点 {nid} 的选项 next={opt['next']} 不存在"); return
        if not self.chapter_path:
            self.chapter_path = os.path.join(CHAPTER_DIR, self.current_chapter["id"] + ".json")
        dump_json(self.chapter_path, self.current_chapter)
        self.chapter_dirty = False
        self.refresh_registry_hint(auto_add_chapter=True)
        messagebox.showinfo("已保存", f"章节已保存：\n{self.chapter_path}\nregistry 已同步。")

    def _report_callback_exception(self, exc, val, tb):
        """tkinter 回调异常统一处理：打印到控制台并弹窗，避免静默失败。"""
        import traceback
        tb_str = "".join(traceback.format_exception(exc, val, tb))
        print(tb_str, file=sys.stderr)
        try:
            messagebox.showerror("内部错误",
                f"{exc.__name__}: {val}\n\n详细堆栈已打印到控制台，请把控制台内容发给开发者。",
                parent=self)
        except Exception:
            pass

    def _on_close(self):
        pending = []
        if self.map_dirty:
            pending.append("地图")
        if self.chapter_dirty:
            pending.append("章节")
        if pending:
            answer = messagebox.askyesnocancel(
                "退出前保存",
                f"{'、'.join(pending)}有未保存的修改，是否保存后退出？"
            )
            if answer is None:
                return
            if answer:
                if self.map_dirty and self.map_data:
                    self.save_map()
                if self.chapter_dirty and self.current_chapter:
                    self.save_chapter()
        self.destroy()

    # ---------- registry ----------
    def refresh_registry_hint(self, auto_add_map=False, auto_add_chapter=False):
        if not os.path.exists(REG_PATH):
            dump_json(REG_PATH, {"maps":[],"chapters":[],"minigames":[]})
        try:
            reg = load_json(REG_PATH)
            changed = False
            if auto_add_map and self.map_data:
                mid = self.map_data.get("id")
                if mid and not any(m.get("id") == mid for m in reg.get("maps", [])):
                    rel = os.path.relpath(self.map_path, DATA_DIR).replace("\\", "/")
                    reg.setdefault("maps", []).append({"id": mid, "file": rel})
                    changed = True
            if auto_add_chapter and self.current_chapter:
                cid = self.current_chapter.get("id")
                if cid and not any(c.get("id") == cid for c in reg.get("chapters", [])):
                    rel = os.path.relpath(self.chapter_path, DATA_DIR).replace("\\", "/")
                    ch = {"id": cid, "file": rel}
                    if self.current_chapter.get("next"): ch["next"] = self.current_chapter["next"]
                    if self.current_chapter.get("return_to"): ch["return_to"] = self.current_chapter["return_to"]
                    reg.setdefault("chapters", []).append(ch)
                    changed = True
            if changed: dump_json(REG_PATH, reg)
            maps = len(reg.get("maps", [])); chs = len(reg.get("chapters", []))
            self.reg_hint.configure(text=f"注册表：地图 {maps} 个，章节 {chs} 个")
        except Exception as e:
            self.reg_hint.configure(text=f"注册表读取失败：{e}")


if __name__ == "__main__":
    initial = sys.argv[1] if len(sys.argv) > 1 else None
    JsonEditor(initial).mainloop()
