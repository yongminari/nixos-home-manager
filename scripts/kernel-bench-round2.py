"""Run one independent boot of the ai-x1-pro benchmark. No root required."""
import json
import os
import platform
import re
import statistics as st
import subprocess as sp
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/benchmarks/ai-x1-pro/round2"
TOOLS = {
    "hackbench": "srg59ifsj22xwa6d8w701c430ggspvfl-rt-tests-2.11",
    "stress-ng": "231farf09bb81qjjgk30409lzfdak6j9-stress-ng-0.22.03",
    "fio": "226lnyd2hn1mgh1r4qr46ywd89dj2gq4-fio-3.42",
    "iperf3": "ws4dy0pr8v5jm2dwa4g08pgxawqhljn5-iperf-3.21",
    "zstd": "9h0z4i7nc4vqzd70mxlb10l8ax4l444c-zstd-1.6.0-bin",
}
TESTS = ["hackbench", "cpu", "vm", "read", "tcp", "zstd"]
CPU = Path("/sys/devices/system/cpu")
FREQ = [CPU / f"cpu{i}/cpufreq" for i in range(24)]


def tool(name):
    return f"/nix/store/{TOOLS[name]}/bin/{name}"


def run(name, *args):
    return sp.check_output([tool(name), *map(str, args)], text=True,
                           stderr=sp.STDOUT, timeout=90)


def measure(name, file, warm):
    seconds = 2 if warm else 6
    if name == "hackbench":
        output = run(name, "-g", 4, "-l", 15000 if warm else 60000)
        return float(re.search(r"Time: ([\d.]+)", output)[1])
    if name in ("cpu", "vm"):
        args = (["--cpu", 24, "--cpu-method", "int64"] if name == "cpu" else
                ["--vm", 4, "--vm-bytes", "1G", "--vm-method", "write64"])
        output = run("stress-ng", *args, "-t", seconds, "--metrics-brief")
        line = next(s for s in output.splitlines() if f"] {name} " in s and "metrc:" in s)
        return float(line.split()[-2])
    if name == "read":
        output = run("fio", "--name=read", f"--filename={file}", "--readonly",
                     "--rw=randread", "--direct=1", "--ioengine=io_uring", "--iodepth=16",
                     "--bs=4k", "--time_based", f"--runtime={seconds}", "--output-format=json")
        job = json.loads(output)["jobs"][0]
        if job["error"]:
            raise RuntimeError(job["error"])
        return job["read"]["iops"]
    if name == "tcp":
        with sp.Popen([tool("iperf3"), "-s", "-1", "-B", "127.0.0.1", "-p", "45321"],
                      stdout=sp.DEVNULL) as server:
            try:
                time.sleep(0.3)
                if server.poll() is not None:
                    raise RuntimeError("iperf3 server failed")
                output = run("iperf3", "-c", "127.0.0.1", "-p", 45321, "-J", "-t", seconds)
                return json.loads(output)["end"]["sum_received"]["bits_per_second"] / 1e9
            finally:
                server.terminate()
    output = run("zstd", "-b3", "-T4", "-i1" if warm else "-i3")
    return float(re.findall(r"\(x[\d.]+\),\s*([\d.]+) MB/s", output)[-1])


def report():
    units = ["초 ↓", "ops/s ↑", "ops/s ↑", "IOPS ↑", "Gbit/s ↑", "MB/s ↑"]
    versions = ("7.3.9", "7.4.0")
    records = {}
    lines = ["# 2차 측정 결과", "",
             "각 커널의 최근 완료 기록을 비교한다. 예열 후 5회에서 최솟값과 최댓값을 하나씩 뺀 3회 평균으로 비교한다. "
             "중앙값과 표본 표준편차(SD)는 전체 5회 기준이다. 양수는 7.4.0의 처리량 증가를 뜻한다.", "",
             "| 항목 | 7.3.9 (절사평균 / 중앙값 / SD) | 7.4.0 (절사평균 / 중앙값 / SD) | 처리량 변화 |",
             "| --- | ---: | ---: | ---: |"]
    notes = []
    for kernel in versions:
        paths = sorted(OUT.glob(f"{kernel}-*.json"))
        if not paths:
            continue
        path = paths[-1]
        data = json.loads(path.read_text())
        if data["tools"] != TOOLS or data["kernel"] != kernel:
            raise ValueError(path)
        rows = [r for r in data["samples"] if r["round"]]
        if [(r["round"], r["test"]) for r in rows] != [
                (i, name) for i in range(1, 6) for name in TESTS]:
            raise ValueError(f"Incomplete samples in {path}")
        records[kernel] = rows
        temps = [r["end_c"] for r in rows]
        notes.append(f"- [{kernel} 원자료]({path.name}) · {data['date']} · "
                     f"항목 종료 시 CPU 온도 {min(temps):.1f}–{max(temps):.1f} °C")
    for name, unit in zip(TESTS, units):
        cells = [f"{name} ({unit})"]
        means = []
        for kernel in versions:
            if kernel not in records:
                cells.append("미측정")
                continue
            values = [r["value"] for r in records[kernel] if r["test"] == name]
            means.append(st.mean(sorted(values)[1:-1]))
            cells.append(f"{means[-1]:,.3f} / {st.median(values):,.3f} / {st.stdev(values):,.3f}")
        delta = "—"
        if len(means) == 2:
            old, new = means
            ratio = old / new if name == "hackbench" else new / old
            delta = f"{100 * (ratio - 1):+.2f}%"
        lines.append("| " + " | ".join(cells + [delta]) + " |")
    lines.extend(["", *notes, "", "SD는 같은 부팅 안에서의 변동만 나타낸다. "
                  "세대별 패키지와 부팅 조건도 달라질 수 있다. [측정 방법](README.md)", ""])
    (OUT / "results.md").write_text("\n".join(lines))


def main():
    os.environ["LC_ALL"] = "C"
    kernel = platform.release()
    if (platform.node() != "ai-x1-pro" or kernel not in ("7.3.9", "7.4.0")
            or os.sched_getaffinity(0) != set(range(24))):
        raise SystemExit("Expected ai-x1-pro with CPUs 0-23 and kernel 7.3.9 or 7.4.0")
    for p in FREQ:
        for attr in ("scaling_governor", "energy_performance_preference"):
            if (p / attr).read_text().strip() != "performance":
                raise SystemExit(f"Expected performance on {p}/{attr}")
    for name in TOOLS:
        if not Path(tool(name)).exists():
            sp.run(["nix-store", "--realise", "/nix/store/" + TOOLS[name]], check=True)
    sensor = next(p.parent / "temp1_input" for p in Path("/sys/class/hwmon").glob("*/name")
                  if p.read_text().strip() == "k10temp")
    start = datetime.now().astimezone()
    path = OUT / f"{kernel}-{start:%Y%m%d-%H%M%S}.json"
    data = dict(kernel=kernel, date=start.isoformat(), tools=TOOLS,
                system=Path("/run/booted-system").resolve().name,
                governor="performance", epp="performance", load=os.getloadavg(),
                samples=[])
    with tempfile.TemporaryDirectory(dir=ROOT) as tmp:
        file = Path(tmp) / "test.bin"
        run("fio", "--name=prepare", f"--filename={file}", "--size=512M",
            "--rw=write", "--bs=1M", "--direct=1", "--end_fsync=1")
        for i in range(6):
            for name in TESTS:
                print(i, name, flush=True)
                value = measure(name, file, i == 0)
                if not value > 0:
                    raise ValueError(value)
                print(value, flush=True)
                data["samples"].append(dict(round=i, test=name, value=value,
                    end_c=int(sensor.read_text()) / 1000,
                    end_mean_mhz=round(st.mean(int((p / "cpuinfo_avg_freq").read_text())
                                              for p in FREQ) / 1000, 1)))
                backup = path.with_suffix(".partial")
                backup.write_text(json.dumps(data, indent=2) + "\n")
    backup.rename(path)
    print(path)


if __name__ == "__main__":
    if sys.argv[1:] == []:
        main()
    elif sys.argv[1:] != ["--report"]:
        raise SystemExit("Usage: kernel-bench-round2.py [--report]")
    report()
