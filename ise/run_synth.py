"""Синтез, розміщення, трасування й часовий аналіз UART в ISE 14.7: python run_synth.py [період_нс]"""
import os, re, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); X = r"C:\Xilinx\14.7\ISE_DS\ISE"; PART = "xc6slx9-2-tqg144"
T = sys.argv[1] if len(sys.argv) > 1 else "20"
W = os.path.join(H, "synth" if T == "20" else "synth_" + T); os.makedirs(W, exist_ok=True); os.chdir(W)
env = dict(os.environ, XILINX=X, PATH=rf"{X}\bin\nt64;{X}\lib\nt64;C:\Windows\System32;C:\Windows"); env.pop("NoDefaultCurrentDirectoryInExePath", None)
open("uart.prj", "w").write("".join(f'verilog work "../../src/{f}.v"\n' for f in ("baud_gen", "uart_tx", "uart_rx", "uart_top")))
open("uart.xst", "w").write(f"run\n-ifn uart.prj\n-ofn uart_top\n-ofmt NGC\n-p {PART}\n-top uart_top\n-opt_mode Speed\n-opt_level 1\n")
open("uart.ucf", "w").write(open("../uart_top.ucf", encoding="utf-8").read().split("\n", 1)[1].replace("20 ns", T + " ns"))
for a in (["xst", "-ifn", "uart.xst", "-ofn", "uart_top.syr"], ["ngdbuild", "-p", PART, "-uc", "uart.ucf", "uart_top.ngc", "uart_top.ngd"],
          ["map", "-p", PART, "-w", "-o", "uart_map.ncd", "uart_top.ngd", "uart_top.pcf"], ["par", "-w", "uart_map.ncd", "uart_top.ncd", "uart_top.pcf"],
          ["trce", "-v", "3", "-o", "uart_top.twr", "uart_top.ncd", "uart_top.pcf"]):
    r = subprocess.run([X + rf"\bin\nt64\{a[0]}.exe", *a[1:]], env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
    print(a[0], "код", r.returncode)
    if r.returncode: sys.exit(r.stdout[-2500:] + r.stderr[-800:])
