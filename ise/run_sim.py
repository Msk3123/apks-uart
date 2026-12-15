"""Симуляція UART в ISim (ISE 14.7): python run_sim.py [папка_сирців]
На Windows 11 fuse не завершує лінкування (падає collect2 старого MinGW), тому останню команду
виконуємо тут самі, з ld замість collect2. Встановлений Xilinx не змінюється."""
import glob, os, shutil, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); X = r"C:\Xilinx\14.7\ISE_DS\ISE"; G = X + r"\gnu\MinGW\5.0.0\nt"
SRC = os.path.abspath(sys.argv[1]) if sys.argv[1:] and not sys.argv[1].startswith("-") else os.path.join(H, "..", "src")
W = os.path.join(H, "sim"); FIX = os.path.join(H, "gccfix"); os.makedirs(W, exist_ok=True); os.makedirs(FIX, exist_ok=True)
shutil.copy(G + r"\bin\ld.exe", FIX + r"\collect2.exe")
env = dict(os.environ, XILINX=X, PATH=rf"{X}\bin\nt;{X}\lib\nt;{G}\bin;C:\Windows\System32;C:\Windows"); env.pop("NoDefaultCurrentDirectoryInExePath", None)
os.chdir(W)
files = [os.path.join(SRC, f) for f in ("baud_gen.v", "uart_tx.v", "uart_rx.v", "uart_top.v")] + [os.path.join(H, "..", "tb", "tb_uart.v"), X + r"\verilog\src\glbl.v"]
open("uart.prj", "w").write("".join('verilog work "%s"\n' % os.path.relpath(f, W).replace("\\", "/") if f[:1] == W[:1] else 'verilog work "%s"\n' % f.replace("\\", "/") for f in files))
open("run.tcl", "w").write("wave log -r /tb_uart\nrun 1700 us\nquit\n" if "--wdb" in sys.argv else "run all\nquit\n")   # --wdb: лише запис для вікна ISim
run = lambda a, **k: subprocess.run(a, env=env, stdin=subprocess.DEVNULL, capture_output=True, **k)
r = run([X + r"\bin\nt\fuse.exe", "-prj", "uart.prj", "-o", "tb_uart.exe", "work.tb_uart", "work.glbl"])
out = r.stdout.decode("utf-8", "replace") + r.stderr.decode("utf-8", "replace")
if "Compiling module tb_uart" not in out or any("ERROR" in l and "Failed to link" not in l for l in out.splitlines()): sys.exit(out)
K = "isim/tb_uart.exe.sim/tb_uart.exe"
r = run([G + r"\bin\gcc.exe", "-B" + FIX.replace("\\", "/") + "/", "-Wl,--large-address-aware,--stack,157286400", "-o", K, *glob.glob("isim/tb_uart.exe.sim/work/*.nt.obj"), X + r"\lib\nt\libhsimengine.dll"])
if r.returncode: sys.exit(r.stderr.decode("utf-8", "replace"))
r = run([X + r"\bin\nt\unwrapped\isimtcl.exe", "-exe", K, "-tclbatch", "run.tcl"], timeout=120)
log = r.stdout.decode("utf-8", "replace").replace("\r\n", "\n"); open("sim.log", "w", encoding="utf-8").write(log); sys.stdout.reconfigure(encoding="utf-8"); print(log)
sys.exit(0 if "TEST PASSED" in log else 1)
