# -*- coding: utf-8 -*-
"""reg_menu.py —— 注册 / 注销 .prt 右键菜单（用户级 HKCU，不动 ugs_router 关联）。

用法：
    python reg_menu.py            注册
    python reg_menu.py --uninstall 注销
    python reg_menu.py --show      查看当前注册状态

菜单项：
   - 转为 STEP (AP214)     静默转换，输出到 prt 同目录（CAM 可直接用）
   - 转为 IGES              静默转换，老 CAM 兼容
   - 用 Mayo 查看            原始扁平模型
   - 智能分组查看            语义装配树：外壳 / 门板 / 层板 / 框架 / 标准件

⚠️ 只写 HKCU\\Software\\Classes\\SystemFileAssociations\\.prt\\shell，
   不改 .prt 的默认打开方式，不动 UG 自己的路由（ugs_router）。
"""
import os
import sys
import winreg

import prt_config

HERE = os.path.dirname(os.path.abspath(__file__))
KEY = r"Software\Classes\SystemFileAssociations\.prt\shell"
SCRIPT = os.path.join(HERE, "prt2mayo.py")


def _pythonw():
    """挑一个能用的 pythonw.exe（无控制台窗口）。

    优先级：
      1. 包内 venv 的 pythonw（install.ps1 建的，最可靠）
      2. 当前解释器同目录的 pythonw（用 python 装的那套）
      3. PATH 上的 pythonw
      4. 兜底 sys.executable

    ⚠️ 不能只看 PATH —— 机器上可能存在多个 Python（IDE 内置的、
    长期不用已损坏的、版本过旧的），挑错会导致右键菜单点了没反应。
    """
    import shutil
    here = os.path.dirname(os.path.abspath(__file__))

    cands = [
        os.path.join(here, ".venv", "Scripts", "pythonw.exe"),
        os.path.join(os.path.dirname(sys.executable), "pythonw.exe"),
    ]
    for c in cands:
        if os.path.isfile(c):
            return c
    for name in ("pythonw", "python"):
        p = shutil.which(name)
        if p:
            return p
    return sys.executable


def _mayo_icon(cfg):
    m = cfg.get("mayo") or ""
    return (m + ",0") if m else ""


def build_verbs(cfg, python_exe=None, caps=None):
    """按能力矩阵生成右键动词。

    caps = prt_config.capabilities() dict。缺省时自动取。
    转换类只有「能转」才注册；查看/分组始终注册。
    """
    caps = caps or prt_config.capabilities(cfg)
    pyw = python_exe or _pythonw()
    icon = _mayo_icon(cfg)
    verbs = {
        "PrtMayoView": {
            "label": "用 Mayo 查看",
            "icon": icon,
            "cmd": f'"{pyw}" "{SCRIPT}" "%1"',
        },
        "PrtGroupedView": {
            "label": "智能分组查看 (外壳/内部一键隐藏)",
            "icon": icon,
            "cmd": f'"{pyw}" "{SCRIPT}" "%1" --semantic',
        },
    }
    if caps.get("convert"):
        verbs.update({
            "Prt2Step": {
                "label": "转为 STEP (AP214)",
                "icon": icon,
                "cmd": f'"{pyw}" "{SCRIPT}" "%1" --convert-only',
            },
            "Prt2Iges": {
                "label": "转为 IGES (老CAM兼容)",
                "icon": icon,
                "cmd": f'"{pyw}" "{SCRIPT}" "%1" --convert-only --to-iges',
            },
        })
    return verbs


# 中性格式的附加右键（不抢默认打开方式，只加菜单项）。
# 没装 NX 的人也能用：把 .stp/.igs 拖进来直接组语义树。
def build_step_verbs(python_exe=None):
    pyw = python_exe or _pythonw()
    return {
        "PrtStepGroupedView": {
            "label": "PRT-Preview 智能分组查看",
            "icon": "",
            "cmd": f'"{pyw}" "{SCRIPT}" "%1" --semantic',
        },
        "PrtStepView": {
            "label": "PRT-Preview 用 Mayo 查看",
            "icon": "",
            "cmd": f'"{pyw}" "{SCRIPT}" "%1"',
        },
    }


STEP_SHELL_KEYS = [
    r"Software\Classes\SystemFileAssociations\.stp\shell",
    r"Software\Classes\SystemFileAssociations\.step\shell",
    r"Software\Classes\SystemFileAssociations\.igs\shell",
    r"Software\Classes\SystemFileAssociations\.iges\shell",
    r"Software\Classes\SystemFileAssociations\.stl\shell",
]


def register_under(root_key, verbs):
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, root_key) as root:
        for name, v in verbs.items():
            k = winreg.CreateKey(root, name)
            winreg.SetValueEx(k, None, 0, winreg.REG_SZ, v["label"])
            if v["icon"]:
                winreg.SetValueEx(k, "Icon", 0, winreg.REG_SZ, v["icon"])
            with winreg.CreateKey(k, "command") as c:
                winreg.SetValueEx(c, None, 0, winreg.REG_SZ, v["cmd"])
            print("registered:", root_key + "\\" + name)


def register(verbs):
    register_under(KEY, verbs)


def unregister(verbs):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, KEY, 0, winreg.KEY_ALL_ACCESS) as root:
            for name in verbs:
                try:
                    winreg.DeleteKey(root, name + r"\command")
                except OSError:
                    pass
                try:
                    winreg.DeleteKey(root, name)
                    print("removed:", name)
                except OSError:
                    print("not found:", name)
    except FileNotFoundError:
        print("nothing to remove")


def show():
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, KEY) as root:
            i = 0
            while True:
                try:
                    sub = winreg.EnumKey(root, i); i += 1
                except OSError:
                    break
                with winreg.OpenKey(root, sub + r"\command") as c:
                    label = ""
                    with winreg.OpenKey(root, sub) as sk:
                        label = winreg.QueryValueEx(sk, None)[0]
                    print(f"  {label}\n     {winreg.QueryValueEx(c, None)[0]}")
    except FileNotFoundError:
        print("  (未注册)")


def main():
    cfg = prt_config.load()
    args = sys.argv[1:]
    mode = args[0].lower() if args else ""

    # --python <path>：由 install.ps1 指定确定可用的解释器
    python_exe = None
    if "--python" in args:
        i = args.index("--python")
        if i + 1 < len(args):
            python_exe = args[i + 1]

    include_step = any(a.lower() in ("--include-step", "/include-step") for a in args)

    caps = prt_config.capabilities(cfg)
    verbs = build_verbs(cfg, python_exe, caps)

    if mode in ("--uninstall", "/uninstall", "-u"):
        unregister(verbs)
        # 一并清掉中性格式的附加菜单（若存在）
        for sk in STEP_SHELL_KEYS:
            _unregister_under(sk, build_step_verbs(python_exe))
        return 0
    if mode in ("--show", "/show"):
        show()
        print("--- 中性格式(.stp/.igs/.stl)附加菜单 ---")
        for sk in STEP_SHELL_KEYS:
            try:
                with winreg.OpenKey(winreg.HKEY_CURRENT_USER, sk) as root:
                    i = 0
                    while True:
                        try:
                            sub = winreg.EnumKey(root, i); i += 1
                        except OSError:
                            break
                        print(" ", sk.split(chr(92))[-1], "/", sub)
            except FileNotFoundError:
                pass
        return 0

    backend = caps.get("mode") or "none"
    print("PRT-Preview 右键菜单注册")
    print("=" * 58)
    print("脚本  :", SCRIPT)
    print("解释器:", python_exe or _pythonw())
    print("Mayo  :", cfg.get("mayo") or "(未找到 —— 查看不可用)")
    print("后端  :", backend, "——", caps.get("detail") or "")
    print("=" * 58)
    register(verbs)
    if include_step:
        for sk in STEP_SHELL_KEYS:
            register_under(sk, build_step_verbs(python_exe))
        print("  (已同时注册 .stp/.step/.igs/.iges/.stl 的附加菜单，不抢默认打开方式)")
    print("=" * 58)
    show()
    print("提示：资源管理器需重启或按 F5 才能看到新菜单。")
    return 0


def _unregister_under(root_key, verbs):
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, root_key, 0,
                            winreg.KEY_ALL_ACCESS) as root:
            for name in verbs:
                try:
                    winreg.DeleteKey(root, name + r"\command")
                except OSError:
                    pass
                try:
                    winreg.DeleteKey(root, name)
                    print("removed:", root_key.split(chr(92))[-1] + "\\" + name)
                except OSError:
                    print("not found:", root_key.split(chr(92))[-1] + "\\" + name)
    except FileNotFoundError:
        print("nothing to remove under", root_key.split(chr(92))[-1])



if __name__ == "__main__":
    sys.exit(main())
